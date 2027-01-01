"""Tests for gen_adif_county_table.  Run: python tools/adif-counties/test_gen_adif_county_table.py"""

import unittest

import gen_adif_county_table as gen


def entry(name, code, dxcc, deleted=False):
   text = ('\t%s = SecondaryAdministrativeSubdivisionEnum{\n'
           '\t\tEnumerationName:                    "Secondary_Administrative_Subdivision",\n'
           '\t\tCode:                               "%s",\n'
           '\t\tDxccEntityCode:                     "%s",\n') % (name, code, dxcc)
   if deleted:
      text += '\t\tDeleted:                            "true",\n'
   return text + '\t}\n'


def source(entries, names):
   return ('// ADIF specification version 3.1.8 Released 2026-10-12T10:15:25Z\n'
           'var (\n' + ''.join(entries) + ')\n'
           'var SecondaryAdministrativeSubdivisionEnumeration = Enumeration{\n'
           '\tProperties: []string{\n\t\t"Code",\n\t},\n'
           '\tValues: []EnumValue{\n' +
           ''.join('\t\t%s,\n' % name for name in names) +
           '\t},\n}\n')


class GeneratorTests(unittest.TestCase):

   def test_rows_are_sorted_by_entity_then_upper_cased_code(self):
      text = source([entry('C', 'HI,Maui', '110'),
                     entry('B', 'AK,nome', '6', deleted=True),
                     entry('A', 'AK,Juneau', '6')], ['C', 'B', 'A'])
      self.assertEqual(gen.parse(text),
                       [(6, 'AK,Juneau', False), (6, 'AK,nome', True), (110, 'HI,Maui', False)])
      self.assertEqual(gen.spec_version(text), '3.1.8')
      self.assertEqual(gen.entity_counts(gen.parse(text)), {6: 2, 110: 1})

   def test_an_entry_the_parser_misses_is_an_error(self):
      text = source([entry('A', 'AK,Nome', '6')], ['A', 'B'])
      with self.assertRaises(ValueError):
         gen.parse(text)

   def test_a_code_listed_twice_is_an_error(self):
      text = source([entry('A', 'AK,Nome', '6'), entry('B', 'AK,NOME', '6')], ['A', 'B'])
      with self.assertRaises(ValueError):
         gen.parse(text)

   def test_a_code_outside_ascii_is_an_error(self):
      text = source([entry('A', 'AK,N\u00f6me', '6')], ['A'])
      with self.assertRaises(ValueError):
         gen.parse(text)

   def test_output_is_crlf_ascii_with_quotes_doubled(self):
      text = gen.render([(6, "AK,O'Brien", False)], '3.1.8', 'v0.0.0')
      self.assertIn("Code: 'AK,O''Brien')\r\n      );\r\n", text)
      self.assertNotIn('\n', text.replace('\r\n', ''))
      self.assertIn('array[0..0]', text)

   def test_the_version_comes_from_the_module_directory(self):
      self.assertEqual(gen.adifmt_version('x/adif-multitool@v0.1.23/adif/spec/enumerations.go'),
                       'v0.1.23')
      self.assertIsNone(gen.adifmt_version('enumerations.go'))


if __name__ == '__main__':
   unittest.main()
