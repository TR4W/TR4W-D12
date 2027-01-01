"""Tests for gen_us_county_table.  Run: python tools/adif-counties/test_gen_us_county_table.py"""

import unittest
from unittest import mock

import gen_us_county_table as gen

TEXT = """
                 ALASKA (AK) (02)
013* Aleutians East           185  North Slope

                 MINNESOTA (MN) (27)
001  Aitkin         077  Lake of the    O47  St. Louis
003* Anoka               Woods          049  Mclntosh
Anoka was described in 1 line of notes.
"""


class GeneratorTests(unittest.TestCase):

   def test_rows_notes_and_scanning_faults(self):
      with mock.patch.object(gen, 'EXPECTED', {'MN': 5}), \
           mock.patch.object(gen, 'CORRECTIONS', [('MN', 'Mclntosh', 'McIntosh')]), \
           mock.patch.object(gen, 'LATER', [('MN', "New's")]):
         counties = gen.parse(TEXT)
         gen.correct(counties)
         self.assertEqual(gen.rows_of(counties),
                          [('MN', 'Aitkin'), ('MN', 'Anoka'), ('MN', 'Lake of the Woods'),
                           ('MN', 'McIntosh'), ('MN', "New's"), ('MN', 'St. Louis')])

   def test_a_missing_row_is_an_error(self):
      with mock.patch.object(gen, 'EXPECTED', {'MN': 6}), \
           mock.patch.object(gen, 'CORRECTIONS', []), \
           mock.patch.object(gen, 'LATER', []):
         with self.assertRaises(ValueError):
            gen.correct(gen.parse(TEXT))

   def test_names_that_compare_equal_are_an_error(self):
      with self.assertRaises(ValueError):
         gen.rows_of({'MN': ['De Kalb', 'DeKalb']})

   def test_an_apostrophe_is_doubled_for_pascal(self):
      self.assertIn("Name: 'St. Mary''s')", gen.render([('MD', "St. Mary's")]))


if __name__ == '__main__':
   unittest.main()
