"""A fixed set of public logs, each with its country file and known score, to test TR4W's rules against.

WHY: the contest matrix freezes what TR4W itself answered. These scores come from
OTHER programs, so a log that agrees proves the rules, not only that they did not
move. NY4I, 2027-01-01: "we can freeze these logs for import and old cty.dat files
for a static comparison test ... that will test current rules versus those known values".

THE COUNTRY FILE IS FROZEN WITH THE LOG. A call is often listed for one contest
weekend only, so a newer file scores an old log differently and the test would fail
for no fault of the program. freeze tries each file it is given and keeps the one
with which TR4W reproduces the claimed score.

TWO KINDS OF ENTRY, and check treats them differently in its message, never in its result:
   proven    TR4W's score IS the claimed score. A change is a fault in TR4W.
   recorded  it is not, and TR4W's own score is kept. A change must be explained;
             the message says whether it moved towards the claimed score.

NOT IN THE REPOSITORY: these are other operators' logs. The set lives in a folder
given on the command line, and no station is named in code, commits or issues.

   python tools/public-logs/frozen_scores.py freeze <set> --contest CQ-WW-CW --cty <file> [--cty <file> ...]
   python tools/public-logs/frozen_scores.py check <set>

freeze takes the logs of the last compare_claimed_scores.py run of that contest. The
first --cty is the one used when no file reproduces the claimed score. check needs no
network; exit 0 when every score is the frozen one, 1 when any is not.
"""

import argparse
import concurrent.futures
import csv
import hashlib
import json
import os
import shutil
import sys

import compare_claimed_scores as compare

MANIFEST = 'manifest.json'
RUN_ROOT = os.path.join(compare.OUT_ROOT, 'frozen-runs')
SCORE_FIELDS = ['qsos', 'dupes', 'points', 'mults', 'score']


def read_manifest(folder):
   path = os.path.join(folder, MANIFEST)
   if not os.path.exists(path):
      return []
   with open(path, encoding='utf-8') as f:
      return json.load(f)


def file_hash(path):
   with open(path, 'rb') as f:
      return hashlib.sha256(f.read()).hexdigest()


def score_logs(jobs, workers):
   """jobs: (log path, contest, country file). One answer for each, in the same order."""
   shutil.rmtree(RUN_ROOT, ignore_errors=True)
   os.makedirs(RUN_ROOT)
   # One copy for the whole run: a build that finishes meanwhile must not change it.
   exe = os.path.join(RUN_ROOT, 'tr4w_cmp.exe')
   shutil.copy2(compare.BUILT_EXE, exe)
   with concurrent.futures.ThreadPoolExecutor(workers) as pool:
      running = [pool.submit(compare.import_one, RUN_ROOT, exe, cty, number, '', compare.CabrilloLog(path), contest)
                 for number, (path, contest, cty) in enumerate(jobs, 1)]
      return [job.result() for job in running]


def logs_of_last_run(contest):
   """The logs the comparison used: each run folder's import file came from one of them."""
   with open(os.path.join(compare.OUT_ROOT, contest, 'report.csv'), encoding='utf-8') as f:
      return [row for row in csv.DictReader(f) if not row['problem']]


def find_log(call, folders):
   names = {call.replace('/', mark).lower() + '.log' for mark in '-_'}
   for folder in folders:
      for name in os.listdir(folder):
         if name.lower() in names:
            return os.path.join(folder, name)
   # A portable call is often filed under another name: then the log itself says whose it is.
   for folder in folders:
      for name in os.listdir(folder):
         if name.lower().endswith('.log') and compare.CabrilloLog(os.path.join(folder, name)).call == call.upper():
            return os.path.join(folder, name)
   return None


def freeze(args):
   folders = args.logs or [os.path.join(compare.OUT_ROOT, args.contest, 'downloaded')]
   paths = []
   for row in logs_of_last_run(args.contest):
      path = find_log(row['call'], folders)
      if path is None:
         print('no log file found for one entry of the report (%s): left out' % row['country'])
      else:
         paths.append(path)

   answers = {}
   waiting = list(paths)
   for cty in args.cty:
      # A log that already reproduces its claimed score needs no further country file.
      found = score_logs([(path, args.contest, cty) for path in waiting], args.workers)
      left = []
      for path, answer in zip(waiting, found):
         if answer['problem']:
            sys.exit('import failed (%s): nothing was frozen' % answer['problem'])
         proven = answer['score'] == answer['claimed']
         if proven or path not in answers:
            answers[path] = (cty, proven, answer)
         if not proven:
            left.append(path)
      waiting = left
      print('%s: %d logs still differ' % (os.path.basename(os.path.dirname(cty)) or cty, len(left)), flush=True)

   entries = [e for e in read_manifest(args.set) if e['contest'] != args.contest]
   os.makedirs(os.path.join(args.set, 'cty'), exist_ok=True)
   os.makedirs(os.path.join(args.set, args.contest), exist_ok=True)
   for path, (cty, proven, answer) in answers.items():
      cty_name = 'cty/%s.dat' % file_hash(cty)[:12]
      log_name = '%s/%s' % (args.contest, os.path.basename(path))
      shutil.copy2(cty, os.path.join(args.set, cty_name))
      shutil.copy2(path, os.path.join(args.set, log_name))
      entry = dict(contest=args.contest, log=log_name, log_hash=file_hash(path), cty=cty_name,
                   cty_hash=file_hash(cty), software=answer['software'], claimed=answer['claimed'], proven=proven)
      entry.update({name: answer[name] for name in SCORE_FIELDS})
      entries.append(entry)
   entries.sort(key=lambda e: (e['contest'], e['log']))
   with open(os.path.join(args.set, MANIFEST), 'w', encoding='utf-8', newline='\n') as f:
      json.dump(entries, f, indent=1)
   count = sum(1 for e in entries if e['contest'] == args.contest and e['proven'])
   print('%s: %d logs frozen, %d with the claimed score' % (args.contest, len(answers), count))
   return 0


def check(args):
   entries = read_manifest(args.set)
   if not entries:
      sys.exit('no frozen logs in ' + args.set)
   for e in entries:
      for name, value in ((e['log'], e['log_hash']), (e['cty'], e['cty_hash'])):
         if file_hash(os.path.join(args.set, name)) != value:
            sys.exit('a frozen file was changed: ' + name)
   answers = score_logs([(os.path.join(args.set, e['log']), e['contest'], os.path.join(args.set, e['cty']))
                         for e in entries], args.workers)
   failed = 0
   for e, answer in zip(entries, answers):
      if answer['problem']:
         failed += 1
         print('FAIL %s: %s' % (e['log'], answer['problem']))
         continue
      moved = ['%s %s -> %s' % (name, e[name], answer[name]) for name in SCORE_FIELDS if answer[name] != e[name]]
      if not moved:
         continue
      failed += 1
      if e['proven']:
         note = 'it had the claimed score'
      elif abs(answer['score'] - e['claimed']) < abs(e['score'] - e['claimed']):
         note = 'closer to the claimed %d' % e['claimed']
      else:
         note = 'not closer to the claimed %d' % e['claimed']
      print('FAIL %s: %s (%s)' % (e['log'], ', '.join(moved), note))
   print('%d logs, %d of them proven by the claimed score: %d changed' %
         (len(entries), sum(1 for e in entries if e['proven']), failed))
   return 1 if failed else 0


def main():
   ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
   sub = ap.add_subparsers(dest='action', required=True)
   f = sub.add_parser('freeze')
   f.add_argument('set')
   f.add_argument('--contest', required=True)
   f.add_argument('--cty', action='append', required=True)
   f.add_argument('--logs', action='append', help='folder of the .log files; default: where they were downloaded')
   c = sub.add_parser('check')
   c.add_argument('set')
   for p in (f, c):
      p.add_argument('--workers', type=int, default=4)
   args = ap.parse_args()
   return freeze(args) if args.action == 'freeze' else check(args)


if __name__ == '__main__':
   sys.exit(main())
