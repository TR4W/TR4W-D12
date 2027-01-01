"""Import one public log per country and compare TR4W's score with the claimed one.

WHY: the contest matrix and the export tests all work from one station, so
nothing checked what TR4W does for a station in another country. A log made
under a Moroccan call was scored as a US station's (issue 604). NY4I,
2027-01-01: "perhaps pick 50 unique countries and import those into a log and
compare claimed score. If it is off, we can check if perhaps the user's
software was not a well used one."

A CLAIMED SCORE IS ANOTHER PROGRAM'S ANSWER, not the sponsor's: a difference is
a question to look into, never a verdict. The well-used contest loggers come
first when a country has more than one log, and the report names the program.

WHERE THINGS GO: build-out/claimed-scores/, which is gitignored. These are other
operators' logs: never commit them, and name no station in code, commits or issues.

   python tools/public-logs/compare_claimed_scores.py --contest CQ-WW-SSB --from <folder of .log files>
   python tools/public-logs/compare_claimed_scores.py --contest CQ-WW-CW --url https://cqww.com/publiclogs/2026cw/
   python tools/public-logs/compare_claimed_scores.py --contest CQ-WPX-CW --url https://cqwpx.com/publiclogs/2026cw/

With --url it reads the index page once, picks the calls by country first, and
then downloads only those, one at a time with a pause. A file already downloaded
is not asked for again.

Each log is imported by the built program itself (/IMPORT), in a private folder
with its own settings, so the operator's settings and logs are not touched.
"""

import argparse
import collections
import concurrent.futures
import csv
import glob
import html
import os
import re
import shutil
import sqlite3
import subprocess
import time
import urllib.parse
import urllib.request

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
TARGET = os.path.join(REPO, 'tr4w', 'target')
BUILT_EXE = os.path.join(REPO, 'build-out', 'app-x86_64-win64', 'tr4w_fpc.exe')
OUT_ROOT = os.path.join(REPO, 'build-out', 'claimed-scores')
USER_AGENT = 'TR4W-reference-fetch/1.0 (https://github.com/TR4W/TR4W-D12)'
PAUSE_SECONDS = 1.5
IMPORT_TIMEOUT_SECONDS = 300
TRIES_PER_COUNTRY = 3

# The contest loggers many stations use, and that score while the contest runs.
WELL_USED = re.compile(r'N1MM|DXLOG|WIN-?TEST|QARTEST|WRITELOG|TR4W|SKOOKUM|UCXLOG|CTESTWIN|^SD ', re.I)

BANDS = [(1800, 2000, '160m'), (3500, 4000, '80m'), (7000, 7300, '40m'),
         (14000, 14350, '20m'), (21000, 21450, '15m'), (28000, 29700, '10m')]


class CountryFile:
   """The calls and prefixes of cty.dat: enough to spread the sample over countries."""

   def __init__(self, path):
      self.exact = {}
      self.prefixes = {}
      text = open(path, encoding='latin-1').read()
      for entity in text.split(';'):
         fields = entity.split(':')
         if len(fields) < 9:
            continue
         primary = fields[7].strip().lstrip('*')
         for alias in fields[8].split(','):
            alias = re.sub(r'[(\[<{~].*', '', alias.strip())
            if alias.startswith('='):
               self.exact[alias[1:]] = primary
            elif alias:
               self.prefixes[alias] = primary

   def country(self, call):
      call = call.upper()
      if call in self.exact:
         return self.exact[call]
      if '/' in call:
         parts = [p for p in call.split('/') if p not in ('P', 'M', 'QRP', 'A') and not p.isdigit()]
         call = min(parts, key=len) if parts else call
      for size in range(len(call), 0, -1):
         if call[:size] in self.prefixes:
            return self.prefixes[call[:size]]
      return None


class CabrilloLog:
   def __init__(self, path):
      self.path = path
      self.head = {}
      self.qsos = []
      self.unreadable = 0
      for line in open(path, encoding='latin-1'):
         tag, _, rest = line.partition(':')
         tag = tag.strip().upper()
         if tag == 'QSO':
            self.add_qso(rest.split())
         elif tag and tag not in self.head:
            self.head[tag] = rest.strip()
      self.call = self.head.get('CALLSIGN', '').upper()
      digits = re.sub(r'\D', '', self.head.get('CLAIMED-SCORE', ''))
      self.claimed = int(digits) if digits else 0
      self.software = self.head.get('CREATED-BY', '') or 'not named'

   def add_qso(self, words):
      # freq mode date time mycall rst exch call rst exch [transmitter]
      if len(words) < 10 or not words[0].isdigit():
         self.unreadable += 1
         return
      khz = int(words[0])
      band = next((name for low, high, name in BANDS if low <= khz <= high), None)
      if band is None:
         self.unreadable += 1
         return
      self.qsos.append(dict(khz=khz, band=band, date=words[2].replace('-', ''),
                            time=words[3], mycall=words[4], rst_sent=words[5], sent=words[6],
                            call=words[7], rst_rcvd=words[8], rcvd=words[9]))

   def comparable(self, least, most):
      """An all-band entry with a claimed score, of a workable size."""
      band = self.head.get('CATEGORY-BAND', 'ALL').upper()
      return (self.claimed > 0 and self.call and band in ('ALL', '') and
              self.unreadable == 0 and least <= len(self.qsos) <= most)


def adif_field(name, value):
   return '<%s:%d>%s ' % (name, len(value), value)


def write_adif(log, contest, path):
   zones = contest.startswith('CQ-WW')
   mode = 'CW' if contest.endswith('CW') else 'SSB'
   with open(path, 'w', encoding='ascii', errors='replace', newline='\r\n') as out:
      out.write('Made from a public Cabrillo log\n<ADIF_VER:5>3.1.8 <EOH>\n')
      for q in log.qsos:
         record = [('CALL', q['call']), ('STATION_CALLSIGN', log.call), ('BAND', q['band']),
                   ('FREQ', '%.3f' % (q['khz'] / 1000)), ('MODE', mode),
                   ('QSO_DATE', q['date']), ('TIME_ON', q['time']),
                   ('RST_SENT', q['rst_sent']), ('RST_RCVD', q['rst_rcvd']),
                   ('CONTEST_ID', contest)]
         if zones:
            # Our own zone is left out on purpose: TR4W must work it out from the call.
            record += [('CQZ', q['rcvd'])]
         else:
            record += [('SRX', q['rcvd']), ('STX', q['sent'])]
         out.write(''.join(adif_field(*f) for f in record) + '<EOR>\n')


def fetch(url):
   time.sleep(PAUSE_SECONDS)
   request = urllib.request.Request(url, headers={'User-Agent': USER_AGENT})
   with urllib.request.urlopen(request, timeout=30) as response:
      return response.read().decode('latin-1')


def pick_local(folder, countries, wanted, least, most):
   by_country = collections.defaultdict(list)
   for path in sorted(glob.glob(os.path.join(folder, '*.log'))):
      log = CabrilloLog(path)
      country = countries.country(log.call)
      if country and log.comparable(least, most):
         by_country[country].append(log)
   picked = []
   for country, logs in by_country.items():
      # A well-used logger first, then the larger log: it meets more cases.
      logs.sort(key=lambda g: (not WELL_USED.search(g.software), -len(g.qsos)))
      picked.append((country, logs[0]))
   picked.sort(key=lambda p: (not WELL_USED.search(p[1].software), -len(p[1].qsos)))
   return picked[:wanted]


def pick_remote(url, cache, countries, wanted, least, most):
   os.makedirs(cache, exist_ok=True)
   index = os.path.join(cache, '_index.html')
   if not os.path.exists(index):
      open(index, 'w', encoding='latin-1').write(fetch(url))
   names = re.findall(r'href=["\']?([^"\'> ]+\.log)', open(index, encoding='latin-1').read(), re.I)
   by_country = collections.defaultdict(list)
   for name in names:
      base = os.path.basename(html.unescape(name))
      if not re.fullmatch(r'[A-Za-z0-9_\-]+\.log', base):
         continue
      country = countries.country(base[:-4].replace('-', '/').replace('_', '/'))
      if country:
         by_country[country].append((base, html.unescape(name)))
   print('%d logs listed, %d countries' % (len(names), len(by_country)))
   picked = []
   # The countries with the most logs first, so that one try usually finds a usable log.
   for country, entries in sorted(by_country.items(), key=lambda c: (-len(c[1]), c[0])):
      if len(picked) >= wanted:
         break
      step = max(1, len(entries) // TRIES_PER_COUNTRY)
      for base, link in entries[::step][:TRIES_PER_COUNTRY]:
         path = os.path.join(cache, base)
         if not os.path.exists(path):
            open(path, 'w', encoding='latin-1', newline='').write(fetch(urllib.parse.urljoin(url, link)))
         log = CabrilloLog(path)
         if log.comparable(least, most) and WELL_USED.search(log.software):
            picked.append((country, log))
            break
   return picked


def make_run_folder(folder, exe, country_file):
   shutil.rmtree(folder, ignore_errors=True)
   os.makedirs(folder)
   shutil.copy2(exe, os.path.join(folder, 'tr4w_cmp.exe'))
   for path in glob.glob(os.path.join(TARGET, '*.dll')):
      shutil.copy2(path, folder)
   shutil.copy2(country_file, os.path.join(folder, 'cty.dat'))
   shutil.copytree(os.path.join(TARGET, 'dom'), os.path.join(folder, 'dom'))


def score_of(database, contest):
   c = sqlite3.connect('file:' + database.replace('\\', '/') + '?mode=ro', uri=True)
   try:
      mults = 'sum(mult_zone)+sum(mult_dx)' if contest.startswith('CQ-WW') else 'sum(mult_prefix)'
      count, dupes, points, multipliers = c.execute(
         'select count(*), sum(is_dupe), sum(qso_points), ' + mults + ' from qso').fetchone()
      mine = c.execute('select my_country, my_continent, my_cq_zone from qso limit 1').fetchone()
   finally:
      c.close()
   return dict(qsos=count, dupes=dupes, points=points, mults=multipliers,
               score=points * multipliers, my_country=mine[0], my_continent=mine[1], my_zone=mine[2])


def import_one(run_root, exe, country_file, number, country, log, contest):
   folder = os.path.join(run_root, '%02d' % number)
   make_run_folder(folder, exe, country_file)
   write_adif(log, contest, os.path.join(folder, 'in.adi'))
   with open(os.path.join(folder, 'log.cfg'), 'w', encoding='ascii', newline='\r\n') as cfg:
      cfg.write('[COMMANDS]\nMY CALL=%s\nCATEGORY-BAND=ALL\nCONTEST=%s\n' % (log.call, contest))
   answer = dict(number=number, country=country, call=log.call, software=log.software,
                 claimed=log.claimed, in_file=len(log.qsos), problem='')
   try:
      done = subprocess.run([os.path.join(folder, 'tr4w_cmp.exe'), os.path.join(folder, 'log.cfg'),
                             '/IMPORT', os.path.join(folder, 'in.adi'),
                             '--settings', os.path.join(folder, 'settings', 'tr4w.json'), '--unattended'],
                            cwd=folder, timeout=IMPORT_TIMEOUT_SECONDS, stdin=subprocess.DEVNULL)
   except subprocess.TimeoutExpired:
      answer['problem'] = 'timed out'
      return answer
   databases = glob.glob(os.path.join(folder, '**', '*.db'), recursive=True)
   if done.returncode != 0 or len(databases) != 1:
      answer['problem'] = 'exit %d, %d databases' % (done.returncode, len(databases))
      return answer
   answer.update(score_of(databases[0], contest))
   # The program copy is large; the database, the import file and the log stay for a look.
   for path in glob.glob(os.path.join(folder, '*.dll')) + [os.path.join(folder, 'tr4w_cmp.exe')]:
      os.remove(path)
   return answer


def main():
   ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
   ap.add_argument('--contest', required=True, choices=['CQ-WW-CW', 'CQ-WW-SSB', 'CQ-WPX-CW', 'CQ-WPX-SSB'])
   ap.add_argument('--from', dest='folder')
   ap.add_argument('--url')
   ap.add_argument('--countries', type=int, default=50)
   ap.add_argument('--least', type=int, default=150)
   ap.add_argument('--most', type=int, default=4000)
   ap.add_argument('--workers', type=int, default=4)
   ap.add_argument('--cty', default=os.path.join(TARGET, 'cty.dat'),
                   help='the country file of the contest date: a newer one has dropped the special calls')
   args = ap.parse_args()
   if bool(args.folder) == bool(args.url):
      ap.error('give --from or --url')

   countries = CountryFile(args.cty)
   out = os.path.join(OUT_ROOT, args.contest)
   if args.folder:
      picked = pick_local(args.folder, countries, args.countries, args.least, args.most)
   else:
      picked = pick_remote(args.url, os.path.join(out, 'downloaded'), countries,
                           args.countries, args.least, args.most)
   print('%d countries picked' % len(picked), flush=True)

   run_root = os.path.join(out, 'runs')
   # One copy for the whole run: a build that finishes meanwhile must not change it.
   exe = os.path.join(out, 'tr4w_cmp.exe')
   shutil.copy2(BUILT_EXE, exe)
   with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
      jobs = [pool.submit(import_one, run_root, exe, args.cty, i, c, g, args.contest) for i, (c, g) in enumerate(picked, 1)]
      answers = [j.result() for j in jobs]

   columns = ['number', 'country', 'call', 'software', 'claimed', 'score', 'difference', 'percent', 'in_file',
              'qsos', 'dupes', 'points', 'mults', 'my_country', 'my_continent', 'my_zone', 'problem']
   for a in answers:
      if not a['problem']:
         a['difference'] = a['score'] - a['claimed']
         a['percent'] = round(100.0 * a['difference'] / a['claimed'], 2)
   answers.sort(key=lambda a: (not a['problem'], -abs(a.get('percent', 0))))
   report = os.path.join(out, 'report.csv')
   with open(report, 'w', encoding='utf-8', newline='') as f:
      writer = csv.DictWriter(f, columns, restval='')
      writer.writeheader()
      writer.writerows(answers)
   for a in answers:
      print('%2d %-5s %-4s %-3s %9d %9s %8s%%  q%5s d%4s p%6s m%4s  %-26s %s' % (
         a['number'], a['country'], a.get('my_country', ''), a.get('my_continent', ''), a['claimed'],
         a.get('score', ''), a.get('percent', ''), a.get('qsos', ''), a.get('dupes', ''), a.get('points', ''),
         a.get('mults', ''), a['software'][:26], a['problem']))
   exact = sum(1 for a in answers if a.get('difference') == 0)
   close = sum(1 for a in answers if a.get('difference') not in (0, None) and abs(a['percent']) <= 1)
   failed = sum(1 for a in answers if a['problem'])
   print('\n%d logs: %d exact, %d within 1%%, %d further off, %d not imported' %
         (len(answers), exact, close, len(answers) - exact - close - failed, failed))
   print('report: ' + report)


if __name__ == '__main__':
   main()
