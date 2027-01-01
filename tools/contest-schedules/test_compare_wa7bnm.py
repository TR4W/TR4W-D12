"""Tests for compare_wa7bnm.py. Run: python tools/contest-schedules/test_compare_wa7bnm.py"""
import datetime
import unittest

import compare_wa7bnm as c

D = datetime.date
T = datetime.datetime


def event(start, finish):
   return {'start': start, 'finish': finish, 'first_seen': '20261220', 'last_seen': '20261231'}


class StatedPeriods(unittest.TestCase):
   def starts(self, schedule, first, last):
      return [p[0] for p in c.stated_periods(schedule, first, last)
              if first <= p[0].date() <= last]

   def test_the_forms(self):
      january = (D(2027, 1, 1), D(2027, 1, 31))
      self.assertEqual([T(2027, 1, 1, 17)], self.starts('01-01 at 17:00 UTC for 1h', *january))
      self.assertEqual([T(2027, 1, 2, 18)],
                       self.starts('the Saturday before 01-09 at 18:00 UTC for 6h', *january))
      self.assertEqual(5, len(self.starts('every Friday at 02:30 UTC for 30m', *january)))
      self.assertEqual([T(2027, 1, 30)], self.starts('last full weekend of January', *january))
      self.assertEqual([T(2027, 1, 3, 14)],
                       self.starts('1st full weekend of January +1d at 14:00 UTC for 2h', *january))

   def test_a_month_without_a_fifth(self):
      self.assertEqual([], self.starts('5th Monday of January', D(2027, 1, 1), D(2027, 1, 31)))


class Compare(unittest.TestCase):
   def run_one(self, schedule):
      classes = {'tbase': {'schedule': '', 'id': '0'},
                 'tone': {'parent': 'tbase', 'id': '7', 'registered': True}}
      if schedule is not None:
         classes['tone']['schedule'] = schedule
      events = {'7': {'name': 'One', 'events': [event('2027-01-01T17:00:00', '2027-01-01T17:59:00')]}}
      return c.compare(classes, events)

   def test_agrees_when_the_files_give_the_last_minute(self):
      self.assertEqual((1, []), self.run_one('01-01 at 17:00 UTC for 1h'))

   def test_says_what_is_wrong(self):
      self.assertTrue(self.run_one('01-02 at 17:00 UTC for 1h')[1][0].startswith('DIFFERENT'))
      self.assertTrue(self.run_one('unscheduled')[1][0].startswith('UNSCHEDULED'))
      self.assertTrue(self.run_one(None)[1][0].startswith('MISSING'))


class TheSource(unittest.TestCase):
   def test_every_schedule_in_the_tree_is_understood(self):
      classes = c.read_contests(c.FACTORY)
      registered = [n for n in classes if classes[n].get('registered')]
      self.assertGreater(len(registered), 200)
      for name in registered:
         schedule = c.inherited(classes, name, 'schedule')
         if schedule not in ('', 'unscheduled'):
            self.assertTrue(c.stated_periods(schedule, D(2026, 1, 1), D(2027, 12, 31)), name)


if __name__ == '__main__':
   unittest.main()
