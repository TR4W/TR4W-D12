"""What the program's own source says about a catalogue identifier (issue 144).

WHY THIS EXISTS. Adding a string to a catalogue is harmless when the template is
out of date. Retiring one, or replacing its English, is not: a template that
simply misses a string makes that string look removed, and an old template makes
the CURRENT English look like the reworded one. tr4w_laz.pot, which only the
Lazarus IDE writes, was wrong in both ways on 2026-12-29 (1,455 identifiers
short, 18 with other English). So po_merge and po_prune ask the source
before they believe a template: `template_problems` lists every point on which
the two disagree, and one is enough to refuse.

WHAT IT READS.
  * Every .pas under tr4w/src, comments stripped: `name = 'text'` declarations.
    That covers a resourcestring in any unit. It is asked two questions only --
    is this name declared, and does the English have the same letters -- so it
    needs no Pascal parser; the compiler's .rsj is still the authority on the
    text itself.
  * Every designed form, through lfm_harvest.

`legacy_texts` is here too: the translations of the legacy language tables, by
which a tool tells a translator's text from a machine draft.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lfm_harvest
import pas2res
import pasconsts
import pofile


# `name = <string expression>;`, read token by token from the '=': a quoted
# run, a #nnn character, a name such as sLineBreak, or the + between them. A
# scan and not one regex: nested repeats over a whole unit do not finish.
_DECLARED_NAME = re.compile(r"(\w+)\s*=(?!=)")
_TOKEN = re.compile(
   r"\s*(?:'(?P<literal>(?:[^'\n]|'')*)'|(?P<code>#\$?[0-9A-Fa-f]+)|(?P<name>[A-Za-z_]\w*)|(?P<plus>\+)|(?P<end>;))")
_LINE_BREAK_NAMES = {"slinebreak", "lineending"}


# The unit pas2res generates; an entry keyed 'TC_NAME' belongs to it.
LEGACY_UNIT = "utr4wstrings"


def qualified(identifier):
   """An identifier with its unit. The legacy entries are keyed by the bare
   constant name (msgctxt "TC_ISADUPE"), which is utr4wstrings.tc_isadupe."""
   if "." in identifier:
      return identifier
   return "%s.%s" % (LEGACY_UNIT, identifier)


def unit_of(identifier):
   """The unit, or the form class, an identifier belongs to."""
   return qualified(identifier).split(".", 1)[0]


def _letters(text):
   """The letters and digits only, so that how a line break, a quote or a
   control character is written cannot make two copies of one text differ."""
   return "".join(ch for ch in text if ch.isalnum())


def _string_letters(text, pos):
   """The string expression at `pos`: (is it one, its letters or None when it
   names another constant)."""
   literals = []
   is_string = False
   names_another = False
   while True:
      token = _TOKEN.match(text, pos)
      if token is None:
         return False, None
      pos = token.end()
      if token.lastgroup == "end":
         return is_string, None if names_another else _letters("".join(literals))
      if token.lastgroup == "literal":
         is_string = True
         literals.append(token.group("literal"))
      elif token.lastgroup == "code":
         is_string = True
      elif token.lastgroup == "name":
         names_another = (names_another
                          or token.group("name").lower() not in _LINE_BREAK_NAMES)


def _declarations(text):
   """{name, lower case: letters of its text, or None when the text names
   another constant and cannot be read from here}."""
   text = pas2res.strip_pascal_comments(text)
   found = {}
   for match in _DECLARED_NAME.finditer(text):
      is_string, letters = _string_letters(text, match.end())
      if is_string:
         found.setdefault(match.group(1).lower(), letters)
   return found


class Source:
   """The strings the source declares, read once and asked by identifier."""

   def __init__(self, src):
      self._paths = {}                     # unit, lower case -> path
      self._units = {}                     # unit -> _declarations, when read
      for folder, subfolders, names in os.walk(src):
         # The IDE's copies of old forms and units; never compiled.
         subfolders[:] = [d for d in subfolders if d.lower() != "backup"]
         for name in names:
            unit, extension = os.path.splitext(name)
            if extension.lower() == ".pas":
               self._paths.setdefault(unit.lower(), os.path.join(folder, name))
      files, _stale = lfm_harvest.form_files(src)
      strings, _placeholders = lfm_harvest.harvest(files)
      self.forms = {ident: text for ident, text, _form in strings}

   def _text_of(self, unit):
      path = self._paths.get(unit)
      if path is None:
         return ""
      with open(path, encoding="utf-8-sig", errors="replace") as fh:
         return fh.read()

   def _unit(self, unit):
      if unit not in self._units:
         self._units[unit] = _declarations(self._text_of(unit))
      return self._units[unit]

   def declares(self, identifier):
      """Does a form or a unit hold this identifier today?"""
      if identifier in self.forms:
         return True
      unit, name = qualified(identifier).split(".", 1)
      return name in self._unit(unit)

   def agrees(self, identifier, english):
      """Does the source give this identifier this English? True as well when
      the source text cannot be read from here."""
      if identifier in self.forms:
         return pofile.same_english(self.forms[identifier], english)
      unit, name = qualified(identifier).split(".", 1)
      letters = self._unit(unit).get(name)
      return letters is None or letters == _letters(english)


def template_english(template):
   """{identifier: English} for every identifier a template names."""
   english = {}
   for entry in template:
      for identifier in pofile.claimed_identifiers(entry):
         english.setdefault(qualified(identifier), entry.source)
   return english


def template_problems(english, source, covers, claimed):
   """Every identifier on which a template and the source disagree, as
   (identifier, what is wrong). Empty means the template can be believed.

   english  -- template_english()
   covers   -- covers(identifier): does the template speak for its unit?
   claimed  -- the identifiers the catalogues hold."""
   problems = []
   for identifier in sorted(english):
      if not source.declares(identifier):
         problems.append((identifier, "in the template, not in the source"))
      elif not source.agrees(identifier, english[identifier]):
         problems.append((identifier, "the source has other English"))
   for identifier in sorted(claimed):
      if (identifier not in english and covers(identifier)
            and source.declares(identifier)):
         problems.append((identifier, "in the source, not in the template"))
   return problems


def legacy_texts(code, lang_dir=None):
   """The translations in a language's legacy table, tr4w_consts_<lang>.pas:
   what a translator typed, before any machine draft existed. Empty for a
   language that never had one. `code` is the catalogue's ('de', 'pt_BR')."""
   lang_dir = lang_dir or pasconsts.repo_paths()["lang"]
   for lang, path in pasconsts.find_lang_files(lang_dir).items():
      if pasconsts.LANG_CODES.get(lang) == code:
         declarations = pasconsts.parse_lang_file(path)[0]
         return frozenset(d.value for d in declarations if d.value.strip())
   return frozenset()
