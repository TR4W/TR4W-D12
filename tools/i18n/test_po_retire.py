"""Retiring a removed string, and rewording a changed one, lose nothing (issue 144).

Run:  python tools/i18n/test_po_retire.py        (exit 0 = pass)

WHAT IT PINS
  * one removed resourcestring retires exactly that key in every real catalogue
    (on copies) and changes no other line;
  * a template speaks only for the units and forms it names;
  * a plain merge keeps an obsolete entry that holds a translator's text;
  * a reworded English replaces the msgid: a translation is kept with `#| msgid`,
    a machine draft is cleared, and --add-only only reports it;
  * a template that does not match the source is told from one that does.
"""

import difflib
import glob
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import po_merge    # noqa: E402
import po_prune    # noqa: E402
import po_source   # noqa: E402
import pofile      # noqa: E402

I18N = os.path.join(HERE, '..', '..', 'i18n')
TODAY = '2026-12-29'
OURS = {'uappstrings', 'usettingscaptions', 'utr4wstrings'}

HEADER = ('msgid ""\n'
          'msgstr ""\n'
          '"Content-Type: text/plain; charset=UTF-8\\n"\n')


def entry(refs, source, target, fuzzy=False, key='', comments=(), obsolete=False):
   return pofile.Entry(key, source, target, fuzzy, refs=list(refs),
                       comments=list(comments), obsolete=obsolete)


class Scratch(unittest.TestCase):

   def setUp(self):
      self.dir = tempfile.mkdtemp(prefix='po_retire_test_')

   def tearDown(self):
      shutil.rmtree(self.dir)

   def catalogue(self, entries, name='tr4w_fr.po'):
      path = os.path.join(self.dir, name)
      with open(path, 'wb') as fh:
         fh.write(HEADER.replace('\n', '\r\n').encode('utf-8'))
         fh.write(b'\r\n#: tfrmfirst.caption\r\nmsgid "First"\r\nmsgstr "Premier"\r\n')
      pofile.write_po(path, pofile.read_po(path) + list(entries), 'fr')
      return path

   def merge(self, path, template, **options):
      changes = po_merge.Changes()
      po_merge.merge(path, template, OURS, True, changes=changes, today=TODAY, **options)
      return pofile.read_po(path), changes

   def text(self, path):
      with open(path, encoding='utf-8', newline='') as fh:
         return fh.read()


def named(entries, identifier):
   return [e for e in entries if identifier in pofile.claimed_identifiers(e)]


class OneRemovedString(Scratch):
   """The issue's own test, on copies of the real catalogues."""

   def test_it_retires_that_key_in_every_file_and_touches_nothing_else(self):
      gone = 'uappstrings.sincompleteinstallhint'
      files = sorted(glob.glob(os.path.join(I18N, 'tr4w_*.po')))
      self.assertGreaterEqual(len(files), 21)
      for original in files:
         path = os.path.join(self.dir, os.path.basename(original))
         shutil.copyfile(original, path)
         english = po_source.template_english(
            e for e in pofile.read_po(path) if not e.obsolete)
         self.assertIn(gone, english, original)
         del english[gone]

         changes = po_prune.prune(path, english, TODAY, True)
         self.assertEqual([row[0] for row in changes.retired], [[gone]], original)
         self.assertEqual(changes.unnamed, [], original)

         for line in difflib.ndiff(self.text(original).splitlines(),
                                   self.text(path).splitlines()):
            if line.startswith('+ '):
               self.assertRegex(line, r'^\+ (#~ (msgctxt |msgid |msgstr )?"|# %s: obsolete)'
                                % TODAY, original)
            elif line.startswith('- '):
               self.assertRegex(line, r'^- (msgctxt |msgid |msgstr )?"', original)
         self.assertEqual(
            [e.target for e in named(pofile.read_po(path), gone)],
            [e.target for e in named(pofile.read_po(original), gone)], original)

         again = self.text(path)
         self.assertEqual(po_prune.prune(path, english, TODAY, True).retired, [])
         self.assertEqual(self.text(path), again)

   def test_a_dry_run_writes_nothing(self):
      path = self.catalogue([entry(['uappstrings.sgone'], 'Gone', 'Parti')])
      before = self.text(path)
      changes = po_prune.prune(path, {'tfrmfirst.caption': 'First'}, TODAY, False)
      self.assertEqual(len(changes.retired), 1)
      self.assertEqual(self.text(path), before)


class RetireRules(Scratch):

   TEMPLATE = [entry(['uappstrings.skept'], 'Kept', '')]

   def test_a_template_speaks_only_for_its_own_units(self):
      path = self.catalogue([entry(['uappstrings.skept'], 'Kept', 'Garde'),
                             entry(['uappstrings.sgone'], 'Gone', 'Parti'),
                             entry(['usettingscaptions.rs_other'], 'Other', 'Autre')])
      entries, _ = self.merge(path, self.TEMPLATE, retire=True)
      self.assertEqual([e.source for e in entries if e.obsolete], ['Gone'])

   def test_without_retire_it_is_only_reported(self):
      path = self.catalogue([entry(['uappstrings.skept'], 'Kept', 'Garde'),
                             entry(['uappstrings.sgone'], 'Gone', 'Parti')])
      before = self.text(path)
      _, changes = self.merge(path, self.TEMPLATE)
      self.assertEqual(changes.retired, [(['uappstrings.sgone'], 'Gone', True)])
      self.assertEqual(self.text(path), before)

   def test_a_removed_msgctxt_leaves_its_text_on_the_name_that_stays(self):
      path = self.catalogue([entry(['tfrma.btn.caption'], 'Exit', 'Quitter',
                                   key='uappstrings.sgone')])
      entries, changes = self.merge(path, self.TEMPLATE, retire=True)
      left, = named(entries, 'tfrma.btn.caption')
      self.assertEqual((left.key, left.obsolete, left.target, left.fuzzy),
                       ('tfrma.btn.caption', False, 'Quitter', False))
      self.assertEqual(named(entries, 'uappstrings.sgone'), [])
      self.assertIn('uappstrings.sgone', left.comments[-1])
      self.assertEqual(changes.unnamed, [(['uappstrings.sgone'], 'Exit')])
      again = self.text(path)
      self.merge(path, self.TEMPLATE, retire=True)
      self.assertEqual(self.text(path), again)

   def test_a_removed_msgctxt_joins_the_entry_that_already_has_the_name(self):
      path = self.catalogue([
         entry(['tfrma.btn.caption'], 'Exit', 'Sortie', fuzzy=True, key='tfrma.btn.caption'),
         entry(['tfrma.btn.caption'], 'Exit', 'Quitter', key='uappstrings.sgone')])
      entries, _ = self.merge(path, self.TEMPLATE, retire=True)
      left, = named(entries, 'tfrma.btn.caption')
      self.assertEqual((left.target, left.fuzzy), ('Quitter', False))
      self.assertTrue(any('Sortie' in c for c in left.comments))

   def test_a_shared_entry_loses_only_the_name_that_left(self):
      path = self.catalogue([entry(['tfrma.btn.caption uappstrings.sgone src/a.pas:12'],
                                   'Exit', 'Quitter')])
      entries, _ = self.merge(path, self.TEMPLATE, retire=True)
      left = named(entries, 'tfrma.btn.caption')[0]
      self.assertEqual((left.obsolete, left.target), (False, 'Quitter'))
      self.assertEqual(left.refs, ['tfrma.btn.caption src/a.pas:12'])

   def test_a_legacy_key_is_judged_as_its_unit(self):
      path = self.catalogue([entry(['utr4wstrings:tc_old'], 'Old', 'Vieux', key='TC_OLD'),
                             entry([], 'New', 'Nouveau', key='TC_NEW')])
      entries, _ = self.merge(path, [entry(['utr4wstrings.tc_new'], 'New', '')], retire=True)
      self.assertEqual([e.key for e in entries if e.obsolete], ['TC_OLD'])

   def test_an_entry_that_is_not_language_is_left_to_a_person(self):
      path = self.catalogue([entry(['uappstrings.sscp'], 'SCP', 'SCP-fr')])
      entries, changes = self.merge(path, self.TEMPLATE, retire=True)
      self.assertEqual(changes.retired, [])
      self.assertFalse(named(entries, 'uappstrings.sscp')[0].obsolete)

   def test_a_multi_line_text_is_commented_out_whole_and_reads_back(self):
      path = self.catalogue([entry(['uappstrings.sgone'], 'One\nTwo', 'Un\nDeux')])
      self.merge(path, self.TEMPLATE, retire=True)
      block = self.text(path).split('uappstrings.sgone\r\n')[1].split('\r\n\r\n')[0]
      for line in block.split('\r\n'):
         self.assertTrue(line.startswith('#~ '), line)
      back = named(pofile.read_po(path), 'uappstrings.sgone')[0]
      self.assertEqual((back.source, back.target, back.obsolete), ('One\nTwo', 'Un\nDeux', True))


class PlainApplyKeepsTranslations(Scratch):

   def test_only_an_obsolete_entry_with_no_human_text_is_deleted(self):
      path = self.catalogue([
         entry(['uappstrings.sa'], 'Reviewed', 'Relu', obsolete=True),
         entry(['uappstrings.sb'], 'Noted', 'Brouillon', fuzzy=True, obsolete=True,
               comments=['# 2026-12-20: obsolete -- the caption is set in code.']),
         entry(['uappstrings.sc'], 'Draft', 'Ebauche', fuzzy=True, obsolete=True),
         entry(['uappstrings.sd'], 'Empty', '', fuzzy=True, obsolete=True)])
      entries, _ = self.merge(path, [entry(['uappstrings.snew'], 'New', '')])
      self.assertEqual([e.source for e in entries if e.obsolete], ['Reviewed', 'Noted'])

   def test_a_unit_the_project_no_longer_lists_keeps_its_translations(self):
      path = self.catalogue([entry(['ugone.sa'], 'Reviewed', 'Relu'),
                             entry(['log4d.sb'], 'Draft', 'Ebauche', fuzzy=True)])
      entries, _ = self.merge(path, [entry(['uappstrings.snew'], 'New', '')])
      self.assertEqual([e.source for e in entries], ['First', 'Reviewed', 'New'])

   def test_the_legacy_table_marks_a_translators_text(self):
      draft = entry(['utr4wstrings.tc_x'], 'Text', 'Texte', fuzzy=True)
      self.assertTrue(pofile.is_machine_draft(draft))
      self.assertFalse(pofile.is_machine_draft(draft, {'Texte'}))
      self.assertGreater(len(po_source.legacy_texts('de')), 300)
      self.assertEqual(po_source.legacy_texts('it'), frozenset())


class Reworded(Scratch):

   def reworded(self, entries, template, **options):
      return self.merge(self.catalogue(entries), template, **options)

   def test_a_translation_is_kept_with_the_old_english(self):
      entries, _ = self.reworded([entry(['uappstrings.sx'], 'Old text', 'Vieux texte')],
                                 [entry(['uappstrings.sx'], 'New text', '')])
      e = named(entries, 'uappstrings.sx')
      self.assertEqual(len(e), 1)
      self.assertEqual((e[0].source, e[0].target, e[0].fuzzy), ('New text', 'Vieux texte', True))
      self.assertEqual(e[0].previous, ['#| msgid "Old text"'])

   def test_a_second_rewording_keeps_the_english_that_was_translated(self):
      path = self.catalogue([entry(['uappstrings.sx'], 'First', 'Texte')])
      self.merge(path, [entry(['uappstrings.sx'], 'Second', '')])
      entries, _ = self.merge(path, [entry(['uappstrings.sx'], 'Third', '')])
      e = named(entries, 'uappstrings.sx')[0]
      self.assertEqual((e.source, e.target, e.previous),
                       ('Third', 'Texte', ['#| msgid "First"']))

   def test_a_machine_draft_is_cleared_to_be_seeded_again(self):
      entries, changes = self.reworded(
         [entry(['uappstrings.sx'], 'Old text', 'Ebauche', fuzzy=True)],
         [entry(['uappstrings.sx'], 'New text', '')])
      e = named(entries, 'uappstrings.sx')[0]
      self.assertEqual((e.source, e.target, e.fuzzy, e.previous), ('New text', '', True, []))
      self.assertEqual(changes.to_seed, {'uappstrings.sx'})

   def test_add_only_reports_it_and_changes_nothing(self):
      path = self.catalogue([entry(['uappstrings.sx'], 'Old text', 'Texte')])
      before = self.text(path)
      _, changes = self.merge(path, [entry(['uappstrings.sx'], 'New text', '')], add_only=True)
      self.assertEqual(len(changes.reworded), 1)
      self.assertEqual(self.text(path), before)

   def test_a_template_that_is_not_trusted_changes_nothing(self):
      path = self.catalogue([entry(['uappstrings.sx'], 'Current', 'Actuel')])
      before = self.text(path)
      _, changes = self.merge(path, [entry(['uappstrings.sx'], 'Old', '')], trusted=False)
      self.assertEqual(changes.reworded, [])
      self.assertEqual(self.text(path), before)

   def test_a_line_break_spelled_another_way_is_not_a_rewording(self):
      _, changes = self.reworded([entry(['uappstrings.sx'], 'One\rTwo', 'Un\rDeux')],
                                 [entry(['uappstrings.sx'], 'One\r\nTwo', '')])
      self.assertEqual(changes.reworded, [])

   def test_one_name_of_a_shared_entry_moves_to_its_own(self):
      entries, _ = self.reworded(
         [entry(['tfrma.btn.caption', 'uappstrings.sx'], 'Connect', 'Connecter')],
         [entry(['uappstrings.sx'], 'Connect now', '')])
      old = named(entries, 'tfrma.btn.caption')[0]
      new = named(entries, 'uappstrings.sx')
      self.assertEqual((old.source, old.target, old.refs),
                       ('Connect', 'Connecter', ['tfrma.btn.caption']))
      self.assertEqual([(e.source, e.target) for e in new], [('Connect now', '')])

   def test_two_names_with_two_new_texts_each_get_an_entry(self):
      entries, _ = self.reworded(
         [entry(['uappstrings.sx', 'uappstrings.sy'], 'Old', 'Vieux')],
         [entry(['uappstrings.sx'], 'New x', ''), entry(['uappstrings.sy'], 'New y', '')])
      self.assertEqual([(e.source, e.target) for e in entries if e.obsolete], [('Old', 'Vieux')])
      self.assertEqual([e.source for e in entries if not e.obsolete], ['First', 'New x', 'New y'])

   def test_it_joins_the_entry_that_has_the_new_english(self):
      entries, _ = self.reworded(
         [entry(['uappstrings.sx'], 'Old text', 'Vieux'),
          entry(['tfrma.btn.caption'], 'Close', 'Fermer')],
         [entry(['uappstrings.sx'], 'Close', '')])
      live = [e for e in named(entries, 'uappstrings.sx') if not e.obsolete]
      self.assertEqual([(e.source, e.target) for e in live], [('Close', 'Fermer')])
      gone = [e for e in entries if e.obsolete]
      self.assertEqual([(e.source, e.target) for e in gone], [('Old text', 'Vieux')])

   def test_a_reworded_msgctxt_moves_and_the_other_name_keeps_the_text(self):
      entries, changes = self.reworded(
         [entry(['tfrma.btn.caption'], 'Old', 'Vieux', key='uappstrings.sx')],
         [entry(['uappstrings.sx'], 'New', '')])
      kept, = named(entries, 'tfrma.btn.caption')
      self.assertEqual((kept.key, kept.source, kept.target, kept.fuzzy),
                       ('tfrma.btn.caption', 'Old', 'Vieux', False))
      moved, = named(entries, 'uappstrings.sx')
      self.assertEqual((moved.source, moved.target), ('New', ''))
      self.assertIn('uappstrings.sx', changes.to_seed)


class SourceCheck(Scratch):
   """Which template may be believed."""

   UNIT = ("unit uAppStrings;\n"
           "interface\n"
           "resourcestring\n"
           "   (* SCommented = 'not a string'; *)\n"
           "   SPlain  = 'It''s plain';\n"
           "   SBroken = 'One' + sLineBreak +\n"
           "             'Two'#13#10'Three';\n"
           "   SJoined = 'One' + SPlain;\n"
           "implementation\n"
           "end.\n")
   FORM = ("object frmA: TfrmA\n"
           "  Caption = 'Window'\n"
           "end\n")

   def setUp(self):
      super().setUp()
      for name, text in (('uAppStrings.pas', self.UNIT), ('uAForm.lfm', self.FORM)):
         with open(os.path.join(self.dir, name), 'w', encoding='utf-8') as fh:
            fh.write(text)
      self.source = po_source.Source(self.dir)
      self.good = {'uappstrings.splain': "It's plain",
                   'uappstrings.sbroken': 'One\nTwo\nThree',
                   'uappstrings.sjoined': "OneIt's plain",
                   'tfrma.caption': 'Window'}

   def problems(self, english, claimed=()):
      return po_source.template_problems(english, self.source, lambda i: True, claimed)

   def test_a_true_harvest_has_no_problem(self):
      self.assertEqual(self.problems(self.good, self.good), [])

   def test_a_name_in_a_comment_is_not_declared(self):
      self.assertFalse(self.source.declares('uappstrings.scommented'))

   def test_old_english_is_a_problem(self):
      for name in ('uappstrings.splain', 'uappstrings.sbroken', 'tfrma.caption'):
         self.assertEqual([p[0] for p in self.problems(dict(self.good, **{name: 'Older'}))],
                          [name])

   def test_a_live_string_that_is_missing_is_a_problem(self):
      partial = {i: t for i, t in self.good.items() if i != 'uappstrings.splain'}
      self.assertEqual([p[0] for p in self.problems(partial, self.good)], ['uappstrings.splain'])

   def test_a_removed_string_is_no_problem_until_the_template_has_it(self):
      self.assertEqual(self.problems(self.good, ['uappstrings.sgone']), [])
      self.assertEqual(len(self.problems(dict(self.good, **{'uappstrings.sgone': 'Gone'}))), 1)


if __name__ == '__main__':
   unittest.main()
