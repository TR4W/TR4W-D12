#!/usr/bin/env python3
r"""Compare the merged WA7BNM events with the schedule each TR4W contest states.

WHEN. About once a month, after merge_wa7bnm.py:

   python tools/contest-schedules/merge_wa7bnm.py <folder> --out <events.json>
   python tools/contest-schedules/compare_wa7bnm.py <events.json>

WHAT IT REPORTS, matching on the WA7BNM id (GetWA7BNMId):
   MISSING       the contest states no schedule, and the files give its dates
   DIFFERENT     the contest's periods are not the ones in the files
   UNSCHEDULED   the contest says 'unscheduled', and the files list it
   STILL MISSING contests with no schedule that the files do not list

IT IS A CHECKER, NOT A SOURCE. It changes nothing. A difference is a question for
the sponsor's own rules, and one dated event is not a yearly rule.

IT READS THE PASCAL SOURCE AS TEXT (src/contestFactory), so it needs no build. It
understands a GetSchedule or GetWA7BNMId that returns literals, which is how every
contest states them, and it takes an inherited answer from the parent class.
The schedule grammar is uContestSchedule's; that unit is the authority.

Nothing is fetched. The events file stays out of the repository.
"""
import argparse
import calendar
import datetime
import glob
import json
import os
import re
import sys

FACTORY = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       '..', '..', 'tr4w', 'src', 'contestFactory')

MONTHS = {name.lower(): n for n, name in enumerate(calendar.month_name) if name}
WEEKDAYS = {name.lower(): n for n, name in enumerate(calendar.day_name)}
ORDINALS = {'1st': 1, '2nd': 2, '3rd': 3, '4th': 4, '5th': 5, 'first': 1, 'second': 2,
            'third': 3, 'fourth': 4, 'fifth': 5, 'last': -1}
DAY = datetime.timedelta(days=1)

CLAUSE = re.compile(r'\s*(.*?)(?:\s*\+\s*(\d+)d)?'
                    r'(?:\s+at\s+(\d\d):(\d\d)\s+UTC\s+for\s+(\d+)([hm]))?\s*$', re.I)


def nth_day(year, month, ordinal, weekday, full_weekend):
   """The day asked for, as a list; empty when the month has no such day."""
   last = calendar.monthrange(year, month)[1]
   days = [datetime.date(year, month, d) for d in range(1, last + 1)]
   days = [d for d in days
           if d.weekday() == weekday and (not full_weekend or d.day < last)]
   index = ordinal - 1 if ordinal > 0 else -1
   return days[index:index + 1] if ordinal > 0 else days[-1:]


def anchor_days(anchor, first, last):
   """Every date the anchor names from first to last, and somewhat around them."""
   anchor = anchor.strip().lower()
   moved = re.match(r'(?:the )?(\w+) before (?:the )?(.*)', anchor)
   if moved:
      back = WEEKDAYS[moved[1]]
      return [d - DAY * (((d.weekday() - back - 1) % 7) + 1)
              for d in anchor_days(moved[2], first, last)]

   days = [first + DAY * n for n in range((last - first).days + 1)]
   if anchor == 'every day':
      return days
   if re.match(r'\d{4}-\d\d-\d\d$', anchor):
      return [datetime.date.fromisoformat(anchor)]
   if re.match(r'\d\d-\d\d$', anchor):
      return [d for d in days if d.strftime('%m-%d') == anchor]
   weekly = re.match(r'every (\w+)$', anchor)
   if weekly:
      return [d for d in days if d.weekday() == WEEKDAYS[weekly[1]]]

   form = re.match(r'(\w+) (full weekend|\w+) (?:of|in) (every month|\w+)$', anchor)
   if not form:
      raise ValueError('unknown anchor "%s"' % anchor)
   full = form[2] == 'full weekend'
   weekday = WEEKDAYS['saturday'] if full else WEEKDAYS[form[2]]
   result = []
   for year, month in sorted({(d.year, d.month) for d in days}):
      if form[3] == 'every month' or MONTHS[form[3]] == month:
         result += nth_day(year, month, ORDINALS[form[1]], weekday, full)
   return result


def stated_periods(schedule, first, last):
   """The (start, end) periods a schedule string gives around first..last."""
   periods = set()
   for clause in schedule.split(';'):
      part = CLAUSE.match(clause)
      for day in anchor_days(part[1], first - DAY * 10, last + DAY * 10):
         start = datetime.datetime(day.year, day.month, day.day) + DAY * int(part[2] or 0)
         length = DAY
         if part[3]:
            start += datetime.timedelta(hours=int(part[3]), minutes=int(part[4]))
            minutes = int(part[5]) * (60 if part[6].lower() == 'h' else 1)
            length = datetime.timedelta(minutes=minutes)
         periods.add((start, start + length))
   return sorted(periods)


def feed_periods(entry):
   """The events of one contest; a finish of :59 is the last minute, not the end."""
   periods = []
   for event in entry['events']:
      start = datetime.datetime.fromisoformat(event['start'])
      finish = datetime.datetime.fromisoformat(event['finish'])
      if finish.second == 59:
         finish += datetime.timedelta(seconds=1)
      elif finish.minute in (29, 59):
         finish += datetime.timedelta(minutes=1)
      periods.append((start, finish))
   return sorted(periods)


def read_contests(folder):
   """{class: {'parent', 'schedule', 'id', 'registered'}} from the Pascal source."""
   classes = {}

   def entry(name):
      return classes.setdefault(name.lower(), {})

   for path in glob.glob(os.path.join(folder, '*.pas')):
      with open(path, encoding='utf-8-sig', errors='replace') as f:
         text = re.sub(r'\(\*.*?\*\)', '', f.read(), flags=re.S)
      for m in re.finditer(r'(?im)^\s*(T\w+)\s*=\s*class\s*\(\s*(\w+)', text):
         entry(m[1])['parent'] = m[2].lower()
      for m in re.finditer(r'(?is)function (T\w+)\.GetSchedule\s*:\s*\w+;(.*?)\nend;', text):
         literals = re.findall(r"'((?:[^']|'')*)'", m[2])
         entry(m[1])['schedule'] = ''.join(literals).replace("''", "'")
      for m in re.finditer(r'(?is)function (T\w+)\.GetWA7BNMId\s*:\s*\w+;(.*?)\nend;', text):
         numbers = re.findall(r'Result\s*:=\s*(\d+)', m[2])
         entry(m[1])['id'] = numbers[0] if len(numbers) == 1 else '0'
      for m in re.finditer(r'(?im)^\s*RegisterContest(?:ById)?\((.*?)\);', text, flags=re.S):
         named = re.findall(r'\bT[A-Z]\w+', m[1])
         if named:
            entry(named[-1])['registered'] = True
   return classes


def inherited(classes, name, key):
   """The value the class states, or its nearest parent; '' when none does."""
   while name in classes:
      if key in classes[name]:
         return classes[name][key]
      name = classes[name].get('parent')
   return ''


def show(periods):
   text = ', '.join('%s-%s' % (a.strftime('%Y-%m-%d %H%M'), b.strftime('%H%M'))
                    for a, b in periods[:6])
   return text + (' ... %d in all' % len(periods) if len(periods) > 6 else '')


def compare(classes, events):
   """(number that agree, [report lines])."""
   seen = [e for c in events.values() for e in c['events']]
   # An event is listed about a week ahead, so the first and last days the files
   # cover in full run from the first file to the last one.
   first = datetime.datetime.strptime(min(e['first_seen'] for e in seen), '%Y%m%d') + DAY
   last = datetime.datetime.strptime(max(e['last_seen'] for e in seen), '%Y%m%d') + DAY * 6
   agree = 0
   lines = []
   for name in sorted(n for n in classes if classes[n].get('registered')):
      schedule = inherited(classes, name, 'schedule')
      number = inherited(classes, name, 'id')
      if number not in events:
         if schedule == '':
            lines.append('STILL MISSING  %s (id %s)' % (name, number))
         continue
      label = '%s (id %s, %s)' % (name, number, events[number]['name'])
      feed = feed_periods(events[number])
      if schedule == '':
         lines.append('MISSING        %s: %s' % (label, show(feed)))
      elif schedule.lower() == 'unscheduled':
         lines.append('UNSCHEDULED    %s: %s' % (label, show(feed)))
      else:
         ours = [p for p in stated_periods(schedule, first.date(), last.date())
                 if first <= p[0] < last]
         feed = [p for p in feed if first <= p[0] < last]
         if ours == feed:
            agree += 1
         else:
            lines.append('DIFFERENT      %s\n      files: %s\n      TR4W:  %s\n      states "%s"'
                         % (label, show(feed), show(ours), schedule))
   return agree, sorted(lines)


def main():
   parser = argparse.ArgumentParser(description='Compare WA7BNM events with TR4W schedules.')
   parser.add_argument('events', help='the file merge_wa7bnm.py wrote')
   args = parser.parse_args()
   with open(args.events, encoding='utf-8') as f:
      events = json.load(f)['contests']
   agree, lines = compare(read_contests(FACTORY), events)
   for line in lines:
      print(line)
   print('agree: %d' % agree)
   return 0


if __name__ == '__main__':
   sys.exit(main())
