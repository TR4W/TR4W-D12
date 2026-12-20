"""The Preferences search word lists in every catalogue.

Run:  python tools/i18n/test_search_words.py        (exit 0 = pass)

WHAT THEY ARE. uAppStrings.SPrefsSearchFillerWords and the
SPrefsSearchGroup strings are WORD LISTS read by uPrefsSearch, not
sentences (docs/TRANSLATOR_GUIDE.md, "Search words"). A translation ADDS its
words to the English ones.

WHAT IS PINNED, per catalogue, on any msgstr that is not empty:
  * every one of them is single words separated by spaces -- no sentence
    punctuation (a machine draft that came back as a sentence is not a list);
  * the filler entry carries '# mt-seed: skip' (a machine-translated stop list
    can make a real word unsearchable, so it is never seeded);
  * NO FILLER WORD IS A WHOLE SETTING CAPTION in that language (or in
    English): a filler word is dropped from every question, so one that IS a
    setting's name would hide it from a question that names it.
"""

import glob
import os
import re
import sys
import unicodedata
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import pofile  # noqa: E402
import mt_seed  # noqa: E402

CATALOGUES = sorted(glob.glob(os.path.join(REPO, "i18n", "tr4w_*.po")))

FILLER = "uappstrings.sprefssearchfillerwords"
GROUP_PREFIX = "uappstrings.sprefssearchgroup"
CAPTION_PREFIX = "usettingscaptions."

# A word: letters, digits and combining marks, with an inner hyphen or
# apostrophe allowed ('cw-kode'); the search splits those itself.
_WORD = re.compile(r"^[^\W_]+(?:[-'][^\W_]+)*$")


def fold(text):
   """Lower case, accents gone -- near enough to uPrefsSearch.SearchFold for
   a whole-word comparison."""
   text = unicodedata.normalize("NFKD", text.casefold())
   return "".join(ch for ch in text if not unicodedata.combining(ch)).strip()


def identifiers(entry):
   return [r.strip() for r in entry.refs]


def live(path):
   return [e for e in pofile.read_po(path) if not e.obsolete]


def search_entries(entries):
   """(identifier, entry) for the filler and every group entry."""
   out = []
   for e in entries:
      for ident in identifiers(e):
         if ident == FILLER or ident.startswith(GROUP_PREFIX):
            out.append((ident, e))
   return out


def captions(entries):
   """Every setting caption, English and translated, folded."""
   found = set()
   for e in entries:
      if any(i.startswith(CAPTION_PREFIX) for i in identifiers(e)):
         found.add(fold(e.source))
         if e.target.strip():
            found.add(fold(e.target))
   return found


class SearchWords(unittest.TestCase):

   def test_catalogues_exist(self):
      self.assertTrue(CATALOGUES)

   def test_every_list_is_single_words(self):
      bad = []
      for path in CATALOGUES:
         for ident, e in search_entries(live(path)):
            for text in (e.source, e.target):
               for word in text.split():
                  if not _WORD.match(word):
                     bad.append("%s %s: %r in %r" % (os.path.basename(path), ident, word, text))
      self.assertEqual(bad, [])

   def test_the_filler_list_is_never_seeded(self):
      missing = []
      for path in CATALOGUES:
         fillers = [e for i, e in search_entries(live(path)) if i == FILLER]
         if len(fillers) != 1 or not mt_seed.marked_skip(fillers[0]):
            missing.append(os.path.basename(path))
      self.assertEqual(missing, [])

   def test_no_filler_word_is_a_setting_caption(self):
      bad = []
      for path in CATALOGUES:
         entries = live(path)
         names = captions(entries)
         for ident, e in search_entries(entries):
            if ident != FILLER:
               continue
            for word in (e.source + " " + e.target).split():
               if fold(word) in names:
                  bad.append("%s: filler word %r is a whole setting caption"
                             % (os.path.basename(path), word))
      self.assertEqual(bad, [])

   def test_the_check_would_see_one(self):
      # The caption rule finds what it is for: 'Weight' is a caption.
      names = captions(live(CATALOGUES[0]))
      self.assertIn("weight", names)


if __name__ == "__main__":
   unittest.main()
