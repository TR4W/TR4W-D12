"""Merge a .pot into the language catalogues without losing a translator's text.

The harvest (tr4w_laz.pot -- 561 form properties plus the resourcestrings) is a
TEMPLATE. The language files do not know those strings exist. This adds them
as untranslated entries so a translator gets ONE complete file instead of the
417 they have now and a second batch of ~690 covering the same dialogs.

THE ONE RULE: A TRANSLATOR'S TEXT IS NEVER LOST.

~417 strings per language are finished native-speaker work (NY4I: "we do not
want to re-translate already completed items"). So it ADDS, and an entry whose
English has not changed is left exactly as it is, including its existing refs --
po_rekey.py owns those. It never clears a fuzzy flag. With --add-only that is
all it does. Without it, it also:

  * brings a REWORDED English up to date (reword(), issue 144): the msgid is
    replaced and the entry is fuzzy. A translator's text stays, with the old
    English on a `#| msgid` line; a machine draft of the old English is cleared
    for mt_seed. LazUtils finds a translation by identifier alone, so without
    this the translation of the OLD English ships under the new;
  * deletes the three kinds merge() explains, never one with a translator's
    text: a dependency's string (a unit the .lpi does not list), an obsolete
    (#~) entry, and an UNTRANSLATED entry whose English is not language -- 'F1', '8',
    '...' (see pofile.is_translatable; such a template entry is never added
    either).

WHAT HAS LEFT THE TEMPLATE IS REPORTED on every run, and with --retire marked
obsolete (#~), text and all; po_prune.py does only that, against the whole
program. A template speaks only for the units and forms it names, so one made
from uAppStrings.rsj cannot retire a form caption.

A PARTIAL OR OLD TEMPLATE ONLY ADDS. Retiring and rewording believe the
template, so po_source.template_problems first compares it with the source.
tr4w_laz.pot and a hand-made template of two strings both fail that, which is
said, and then nothing is retired or reworded.

THERE IS NO ENGLISH CATALOGUE (2026-10-21). English is the msgid; the program
loads no catalogue for it. A tr4w_en.po is not something this tool creates.

AND "EXACTLY AS THEY ARE" MEANS BYTE FOR BYTE -- TRUE ONLY SINCE 2026-10-18.
Before then the rewrite went through a pofile.write_po that rebuilt every entry
from its parsed fields and the header from gettext's template, so an --apply
silently dropped every '# ' translator comment (the dated audit notes, each
author credit's provenance) and G0DVJ's Poedit header in Polish: 4-5 lines per
catalogue, 36 in Polish, measured on that day. The entries survived; the record
around them did not. pofile now writes unchanged entries from their own text,
and tools/i18n/test_pofile.py fails if any catalogue does not round-trip
byte-identical. Check `git diff --numstat i18n` after an --apply: an add-only
merge shows additions and no deletions.

WHAT IT CARRIES OVER. A new entry whose ENGLISH already appears elsewhere in the
same catalogue, translated and not fuzzy, is seeded with that translation and
MARKED FUZZY. Fuzzy because a match on source text alone is a guess about
context -- 'Clear' on a button and 'Clear' in a menu can differ in gender or
mood in a way English does not show -- and fuzzy is exactly the flag that says
"a human should look at this". po2pas.py refuses fuzzy entries, so a wrong guess
cannot reach a build.

Measured before writing this: of 709 harvest strings, 22 have an existing
Spanish translation, and several of those are junk matches ('Band' -> 'Band').
So the carry-over is small and the flag matters more than the saving.

IDENTITY IS THE IDENTIFIERS an entry answers for -- its msgctxt and every
identifier token on every `#:` line (claimed_identifiers) -- else, for an entry
naming none, the msgid. A template entry is already known when it shares ANY
identifier with an existing one. That is the Lazarus convention (LazUtils loads
each `#:` identifier), and it is what keeps the legacy TC_-keyed entries
distinct from the new form-keyed ones even when the English is identical.

AND A NEW IDENTIFIER NEVER MAKES A DUPLICATE (msgctxt, msgid) (issue 156,
2026-11-15). When a template entry is new by its identifiers but a live entry
already has its msgctxt and msgid -- a new resourcestring 'Connect' beside the
form caption 'Connect', both with no msgctxt -- its `#:` lines are added to that
entry instead of appending a twin that msgfmt and Weblate reject. So an
add-only merge can CHANGE an existing entry, by reference lines only; pinned by
tools/i18n/test_po_merge.py.

Usage
-----
  python tools/i18n/po_merge.py --pot <path>            # dry run
  python tools/i18n/po_merge.py --pot <path> --apply
  python tools/i18n/po_merge.py --pot <path> --apply --add-only   # adds, deletes nothing
  python tools/i18n/po_merge.py --pot <path> --retire             # what has left it, dry run
"""

import argparse
import datetime
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import po_dedupe
import po_source
import pofile


# WHAT IS OURS IS WHAT THE PROJECT COMPILES FROM SOURCE, and the project file
# says so exactly -- no name list, no path heuristic, no guessing (NY4I,
# 2026-08-26: "why are we guessing when all we need to do is look at the files
# defined in the fpc/laz project file").
#
# A .rsj carries every resourcestring the compiler saw, vendored code included,
# so the harvest needs filtering. The rule is: a unit LISTED IN tr4w/src/... in
# the .lpi is TR4W's and gets translated. Anything else is a dependency.
#
# Indy is excluded for free: it is not a project unit at all, it is resolved
# from tr4w/include via the search path, so it never appears in this set. A new
# dependency added the same way needs no edit here.
#
# THIS ONLY WORKS BECAUSE Log4D MOVED. It was vendored into tr4w/src and listed
# like a TR4W unit, so every rule -- name, location, project membership -- called
# it ours. It is tr4w/include/Log4D.pas now, beside Indy and pcre, which is
# where a dependency belongs; the exception this used to carry is gone.
#
# Two reasons a dependency's strings must not be translated: they belong to
# somebody else, so the work is lost the next time it is refreshed; and Log4D's
# are LOG OUTPUT, which stays English by house rule -- a Spanish log is harder
# to support, because whoever reads it is usually not the operator.


# OURS BUT NOT YET IN THE PROJECT FILE.
#
# uTR4WStrings is the resourcestring unit pas2res generates from the English
# tables. It is TR4W's own, it is what po_rekey pointed all 381 legacy entries
# at -- `#: utr4wstrings:tc_isadupe` -- and it is deliberately NOT in the .lpi
# yet: adding it declares 546 identifiers that VC.pas already declares as
# consts, and with both in scope uses-order decides silently. That cut-over is
# its own commit.
#
# Without this the .lpi rule reads those 381 entries as belonging to an unknown
# unit and retires every one -- the finished Spanish translations included. The
# dry run caught it; the fix is one line and the reason is worth the ten above.
PLANNED_UNITS = ('utr4wstrings',)


def our_units(repo_root):
   """Unit names the project compiles from tr4w/src, read from the .lpi."""
   lpi = os.path.join(repo_root, 'tr4w', 'tr4w.lpi')
   names = set(PLANNED_UNITS)
   with open(lpi, encoding='utf-8', errors='replace') as fh:
      for m in re.finditer(r'<Filename Value="([^"]+)"', fh.read()):
         path = m.group(1).replace('\\', '/')
         if path.lower().startswith('src/'):
            names.add(os.path.splitext(os.path.basename(path))[0].lower())
   return names


def is_third_party(entry, ours):
   """True when nothing in tr4w/src declares this string's unit."""
   for r in (entry.refs or []):
      ident = r.lower().replace(':', '.')
      if ident.rsplit('.', 1)[-1].isdigit():
         continue                      # a source reference, not an identifier
      unit = ident.split('.')[0]
      # A form key is t<formclass>.<control>.<property> -- the class, not a unit.
      # Those are always ours: a form only exists because a project unit declares it.
      if unit.startswith('t'):
         return False
      return unit not in ours
   return False


# The identity rule is pofile.claimed_identifiers -- shared with mt_seed --only,
# so the two tools cannot disagree about which entry a key names.
claimed_identifiers = pofile.claimed_identifiers


def is_known(entry, seen_ids, seen_sources):
   """True when the catalogue already holds this entry: it shares an
   identifier with one, or -- for an entry naming no identifier at all --
   its English matches one that names none either."""
   ids = claimed_identifiers(entry)
   if ids:
      return not ids.isdisjoint(seen_ids)
   return entry.source in seen_sources


def pair_of(entry):
   """gettext's identity for an entry: (msgctxt, msgid), an absent msgctxt as ''."""
   return (entry.key or '', entry.source)


def template_covers(english):
   """covers(identifier) for a template: does it name that unit or form at all?"""
   units = {po_source.unit_of(i) for i in english}
   return lambda identifier: po_source.unit_of(identifier) in units


def drop_identifiers(entry, identifiers, today):
   """Take these identifiers off an entry that other identifiers still use.

   Off its `#:` lines: a `path:line` token and every other identifier stay; a
   line with nothing left goes. And off its msgctxt: the entry is then keyed by
   an identifier it keeps, and a dated comment says which name it had. The text
   is not touched. True when the msgctxt changed: the caller then calls
   join_twins."""
   def is_dropped(token):
      return po_source.qualified(token.lower().replace(':', '.')) in identifiers

   lines = []
   for ref in entry.refs:
      kept = [t for t in ref.split() if not is_dropped(t)]
      if len(kept) == len(ref.split()):
         lines.append(ref)
      elif kept:
         lines.append(' '.join(kept))
   entry.refs = lines

   kept = {po_source.qualified(i) for i in claimed_identifiers(entry)} - identifiers
   if not (kept and entry.key and po_source.qualified(entry.key.lower()) in identifiers):
      return False
   entry.comments.append('# %s: was "%s", a name that no longer uses this text.'
                         % (today, entry.key))
   entry.key = sorted(kept)[0]
   return True


def join_twins(entries, today):
   """One entry again where a new msgctxt met an entry that already had it with the
   same English: Polish holds hundreds of names in two live entries. po_dedupe's
   rule decides, so a reviewed text wins and a different one stays as a comment."""
   entries[:] = po_dedupe.dedupe(entries, datetime.date.fromisoformat(today))[0]


class Changes:
   """What one catalogue would lose or have replaced, for the report."""

   def __init__(self):
      self.retired = []        # (identifiers, English, text kept is a translator's)
      self.unnamed = []        # (identifiers, English): taken off a live entry
      self.reworded = []       # (identifiers, old English, new English, what became of the text)
      self.to_seed = set()     # identifiers left without text


def retire_gone(entries, english, covers, today, human_texts, changes):
   """Mark obsolete every live entry whose identifiers have all left `english`.

   An entry that answers for a gone identifier AND a live one stays: only the
   gone name comes off it (drop_identifiers). An entry whose English is not language
   ('SCP', '8') is never judged, because a template leaves those out on purpose.
   Nothing is deleted: the text stays in the #~ block, whoever wrote it."""
   def is_gone(identifier):
      return covers(identifier) and not pofile.is_translatable(english.get(identifier, ''))

   renamed = False
   for e in entries:
      if e.obsolete or not pofile.is_translatable(e.source):
         continue
      identifiers = {po_source.qualified(i) for i in claimed_identifiers(e)}
      gone = {i for i in identifiers if is_gone(i)}
      if not gone:
         continue
      if gone == identifiers:
         changes.retired.append((sorted(gone), e.source, bool(e.target.strip())
                                 and not pofile.is_machine_draft(e, human_texts)))
         e.obsolete = True
         e.comments.append('# %s: obsolete -- no longer in the source.' % today)
      else:
         renamed = drop_identifiers(e, gone, today) or renamed
         changes.unnamed.append((sorted(gone), e.source))
   if renamed:
      join_twins(entries, today)


def reword(entries, english, today, human_texts, changes):
   """Give every live entry the English its identifiers have today.

   The whole entry reworded     its msgid is replaced and it is fuzzy. A
                                translator's text stays, the old English kept on
                                a `#| msgid` line; a machine draft is cleared.
   ... to English that another  its identifiers join that entry, as a new string
   entry already has            would (issue 156), and it becomes obsolete.
   Only some of its names,      those names come off it, and the merge adds them
   or each to its own English   as new strings."""
   by_pair = {}
   for e in entries:
      if not e.obsolete:
         by_pair.setdefault(pair_of(e), e)

   renamed = False
   for e in entries:
      if e.obsolete:
         continue
      identifiers = {po_source.qualified(i) for i in claimed_identifiers(e)}
      changed = {i for i in identifiers
                 if pofile.is_translatable(english.get(i, ''))
                 and not pofile.same_english(english[i], e.source)}
      if not changed:
         continue
      texts = sorted({english[i] for i in changed})
      names = sorted(changed)

      if changed != identifiers or len(texts) > 1:
         renamed = drop_identifiers(e, changed, today) or renamed
         if changed == identifiers:
            # Two names, two new texts: nobody is left to use the old one.
            e.obsolete = True
            e.comments.append('# %s: obsolete -- its names now have different English, '
                              'each an entry of its own.' % today)
         changes.reworded.append((names, e.source, texts[0], 'moved to an entry of its own'))
         changes.to_seed |= changed
         continue

      old, new = e.source, texts[0]
      # It has this English no longer: a later entry must not join it for that.
      if by_pair.get(pair_of(e)) is e:
         del by_pair[pair_of(e)]
      twin = by_pair.get((e.key or '', new))
      if twin is not None:
         twin.refs.extend(r for r in e.refs if r not in twin.refs)
         e.obsolete = True
         e.comments.append('# %s: obsolete -- the English is now "%s", which has an '
                           'entry of its own.' % (today, pofile.escape(new)))
         changes.reworded.append((names, old, new, 'joined the entry that has this English'))
         continue

      if not e.target.strip():
         became = 'had no text'
         changes.to_seed |= changed
      elif pofile.is_machine_draft(e, human_texts):
         e.target = ''
         became = 'machine draft cleared'
         changes.to_seed |= changed
      else:
         # The first previous msgid is the English the text was written for.
         if not (e.fuzzy and e.previous):
            e.previous = ['#| msgid "%s"' % pofile.escape(old)]
         e.comments.append('# %s: the English was reworded; this translates the previous '
                           'English, shown on the #| line.' % today)
         became = 'translation kept for review'
      e.source = new
      e.fuzzy = True
      changes.reworded.append((names, old, new, became))
      by_pair.setdefault(pair_of(e), e)
   if renamed:
      join_twins(entries, today)


def catalogue_code(path):
   """'pt_BR' for tr4w_pt_BR.po: everything between the prefix and '.po'.
   Splitting on the LAST underscore turned it into 'BR' (2026-10-01)."""
   return os.path.basename(path)[len('tr4w_'):-len('.po')]


def merge(path, template, ours, apply_changes, add_only=False, retire=False,
          trusted=True, changes=None, today=None):
   """Add the template's unknown entries to one catalogue.

   ADD_ONLY (issue 291, 2026-11-12) adds and does NOTHING ELSE: none of the
   three deletions below, and no carry-over -- every new entry arrives fuzzy
   with an EMPTY msgstr. It exists because the deletions are not always as
   harmless as their comments assume: the two obsolete entries every
   catalogue held on that day ('Quick QSL Message 1', 'Quick QSL CW
   Message1') carried translator text in de and pl, and a merge whose only
   job was to add 85 missing resourcestrings would have deleted them as a
   side effect. With --add-only, `git diff --numstat i18n` is pure +N 0.

   TRUSTED False (a partial or old template, see po_source) leaves reworded and
   removed strings alone. RETIRE marks the removed ones obsolete. CHANGES, a
   Changes(), receives what was, or without --retire / with add_only would be,
   retired and reworded."""
   existing = pofile.read_po(path)
   today = today or datetime.date.today().isoformat()
   changes = changes if changes is not None else Changes()
   reworked = False
   human_texts = po_source.legacy_texts(catalogue_code(path))
   if trusted:
      english = po_source.template_english(template)
      # ON A SECOND COPY when the change is only to be reported.
      subject = existing if retire else pofile.read_po(path)
      retire_gone(subject, english, template_covers(english), today, human_texts, changes)
      subject = pofile.read_po(path) if add_only else existing
      reword(subject, english, today, human_texts, changes)
      reworked = (retire and bool(changes.retired or changes.unnamed)) or (
         not add_only and bool(changes.reworded))
   seen_ids = set()
   seen_sources = set()
   for e in existing:
      # AN OBSOLETE ENTRY CLAIMS NOTHING (2026-11-21). Every other reader --
      # po_coverage, lfm_harvest --check, Make-LanguageRes -- already ignores a
      # #~ entry; counting its identifier here meant a caption whose old entry
      # was retired as obsolete (a reworded .lfm caption) could never be added
      # back, so the identifier silently had no live entry. Pinned by
      # test_po_merge.ObsoleteClaimsNothing.
      if e.obsolete:
         continue
      ids = claimed_identifiers(e)
      seen_ids |= ids
      if not ids:
         seen_sources.add(e.source)

   # An English string already translated here, for the carry-over.
   by_source = {}
   for e in existing:
      if e.source.strip() and e.target.strip() and not e.fuzzy:
         by_source.setdefault(e.source, e.target)

   # REMOVE what an earlier merge let through -- 48 Log4D strings per catalogue,
   # before the rule read the project file.
   #
   # DELETED, NOT MARKED OBSOLETE, and the difference is the point. Obsolete is
   # for OUR strings that have left the source: the key may come back, so the
   # translation is kept against that day -- which is why the 84 drifted TC_/RC_
   # entries stay, all 84 of them carrying real Spanish. A DEPENDENCY's string is
   # not coming back into our catalogue, because it was never ours to hold. It is
   # 5% of the file, invisible to Poedit but present in every diff and every
   # review, for text nobody will ever translate (NY4I, 2026-08-26: "that was a
   # mistake. no need for them to be there").
   #
   # Measured before deleting: 1 of the 48 had any text at all.
   #
   # A translator's text stays even so: a unit of OURS that was deleted is also
   # a unit the .lpi does not list.
   def holds_nothing_human(e):
      return not e.target.strip() or pofile.is_machine_draft(e, human_texts)

   retired = 0
   if add_only:
      by_source = {}                   # no carry-over: a new entry is empty
   else:
      before = len(existing)
      existing = [e for e in existing
                  if not (is_third_party(e, ours) and holds_nothing_human(e))]
      retired = before - len(existing)

   # AND DROP THE OBSOLETE ENTRIES THAT HOLD NOTHING A PERSON WROTE.
   #
   # NY4I, 2026-08-26: "inert or not, an editor will think they have to
   # translate them" -- a text editor shows a #~ block as if it were work. Until
   # issue 144 this dropped every one of them, reviewed translations included. A
   # translator's text now stays, as does any entry with a dated note saying why
   # it left; an empty one or a plain machine draft goes.
   if not add_only:
      before = len(existing)
      existing = [e for e in existing if not (e.obsolete and holds_nothing_human(e))]
      retired += before - len(existing)

   # AND WHAT IS NOT LANGUAGE -- pofile.is_translatable, the one rule. An
   # earlier harvest let in every .lfm caption, 'F1' and '8' and '...'
   # included, and Weblate offered them to translators (2026-10-21). Removed
   # only while EMPTY: a msgstr someone wrote is kept and reported, because
   # deciding it is noise is a person's call, not this tool's.
   if not add_only:
      kept = []
      for e in existing:
         if pofile.is_translatable(e.source):
            kept.append(e)
         elif e.target.strip():
            kept.append(e)
            print('  %s: KEPT %r -- not language, but it carries %r'
                  % (os.path.basename(path), e.source, e.target))
         else:
            retired += 1
      existing = kept

   # A LIVE ENTRY BY ITS GETTEXT IDENTITY, (msgctxt, msgid), for the join below.
   by_pair = {}
   for e in existing:
      if not e.obsolete:
         by_pair.setdefault(pair_of(e), e)

   added = carried = skipped = joined = 0
   for t in template:
      if not t.source.strip():
         continue                      # the header
      if not pofile.is_translatable(t.source):
         continue                      # 'F1', '8', '...': see pofile.is_translatable
      if is_known(t, seen_ids, seen_sources):
         continue                      # already known -- leave it alone
      if is_third_party(t, ours):
         skipped += 1
         continue

      # NEW BY IDENTIFIER, BUT ITS (msgctxt, msgid) IS ALREADY A LIVE ENTRY
      # (issue 156). A new resourcestring arrives with an empty msgctxt; when a
      # form caption with no msgctxt already says the same English ('Connect',
      # 'Add...'), appending would make a duplicate (msgctxt, msgid) pair, which
      # msgfmt rejects and Weblate mishandles -- the issue 153 defect, 115 of
      # them, that po_dedupe removed. So the template's `#:` lines join the
      # existing entry instead: one entry, both identifiers, its translation
      # (if any) serving both. Additive: the twin gains reference lines and
      # nothing else.
      twin = by_pair.get(pair_of(t))
      if twin is not None:
         for ref in (t.refs or []):
            if ref not in twin.refs:
               twin.refs.append(ref)
         seen_ids |= claimed_identifiers(t)
         joined += 1
         continue

      # FUZZY, EVEN WHEN EMPTY. That is this project's convention, not gettext's
      # default: pas2po flags every unreviewed entry fuzzy, and mt_seed selects
      # exactly `fuzzy and not target` -- so an untranslated entry that is NOT
      # fuzzy is invisible to the seeder. The first version of this left new
      # entries unflagged and mt_seed reported "0 entries to seed" against 687
      # empty ones.
      new = pofile.Entry(key=t.key, source=t.source, target='', fuzzy=True,
                         notes=list(t.notes or []), refs=list(t.refs or []))
      if t.source in by_source:
         new.target = by_source[t.source]
         new.fuzzy = True              # a source-text match is a guess about context
         carried += 1
      existing.append(new)
      added += 1
      # Known from here on, so a template naming one identifier twice adds it once.
      ids = claimed_identifiers(new)
      seen_ids |= ids
      if not ids:
         seen_sources.add(new.source)
      by_pair.setdefault(pair_of(new), new)

   if joined:
      print('  %s: %d new identifier(s) joined an existing entry with the same '
            '(msgctxt, msgid) instead of duplicating it' % (os.path.basename(path), joined))

   if apply_changes and (added or retired or joined or reworked):
      # The code reaches the header only when the catalogue had no entries to
      # keep; an existing one keeps its own header.
      pofile.write_po(path, existing, catalogue_code(path))
   return added, carried, retired, len(existing)


def print_rows(title, all_changes, rows_of):
   """A title, then one line per set of identifiers: in how many catalogues, and
   a detail. rows_of(changes) gives one catalogue's [(identifiers, detail)]."""
   catalogues = {}
   details = {}
   for name, changes in all_changes.items():
      for identifiers, detail in rows_of(changes):
         catalogues.setdefault(tuple(identifiers), set()).add(name)
         details[tuple(identifiers)] = detail
   if not catalogues:
      return
   print('\n%s: %d' % (title, len(catalogues)))
   for identifiers in sorted(catalogues):
      print('  %-56s %2d catalogue(s)  %s'
            % (', '.join(identifiers), len(catalogues[identifiers]), details[identifiers]))


def report(all_changes, marked, add_only):
   """Every catalogue's Changes, by identifier: {catalogue name: Changes}.
   MARKED: the removed strings were (or in a dry run would be) retired."""
   state = 'obsolete (#~), text kept' if marked else 'NOT changed (--retire marks them)'
   print_rows('LEFT THE SOURCE, ' + state, all_changes,
              lambda c: [(ids, repr(source[:50])) for ids, source, _human in c.retired])
   human = {name: sum(1 for row in c.retired if row[2]) for name, c in all_changes.items()}
   if any(human.values()):
      print("  with a translator's text: "
            + ', '.join('%s %d' % (name, n) for name, n in sorted(human.items()) if n))
   print_rows('LEFT THE SOURCE, its entry lives on under another name', all_changes,
              lambda c: [(ids, 'still used: %r' % source[:40]) for ids, source in c.unnamed])

   print_rows('REWORDED IN THE SOURCE, ' + ('NOT changed (--add-only)' if add_only
                                            else 'msgid replaced, fuzzy'), all_changes,
              lambda c: [(ids, '%r -> %r' % (old[:40], new[:40]))
                         for ids, old, new, _became in c.reworded])
   if add_only:
      return
   outcomes = {}
   for changes in all_changes.values():
      for _ids, _old, _new, became in changes.reworded:
         outcomes[became] = outcomes.get(became, 0) + 1
   for became, count in sorted(outcomes.items()):
      print('  %-44s %4d entry/entries' % (became, count))
   to_seed = set()
   for changes in all_changes.values():
      to_seed |= changes.to_seed
   if to_seed:
      print('\nSeed the reworded strings, and read the drafts:')
      for name in sorted(to_seed):
         print('  pwsh -File tools\\i18n\\seed_all.ps1 -Catalog tr4w -Only %s' % name)


def claimed_in(paths):
   """Every identifier a live entry of these catalogues answers for."""
   ids = set()
   for path in paths:
      for e in pofile.read_po(path):
         if not e.obsolete:
            ids |= {po_source.qualified(i) for i in claimed_identifiers(e)}
   return ids


def catalogue_files(i18n):
   return sorted(glob.glob(os.path.join(i18n, 'tr4w_*.po')))


# How many disagreements to print: enough to see what kind of template it is.
PROBLEMS_SHOWN = 5


def print_problems(problems):
   for identifier, what in problems[:PROBLEMS_SHOWN]:
      print('    %-56s %s' % (identifier, what))
   if len(problems) > PROBLEMS_SHOWN:
      print('    ... and %d more' % (len(problems) - PROBLEMS_SHOWN))


def main():
   # Catalogue text goes to the console, whose codepage may lack a character.
   for stream in (sys.stdout, sys.stderr):
      stream.reconfigure(encoding='utf-8', errors='replace')

   ap = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
   ap.add_argument('--pot', required=True, help='the template to merge in')
   ap.add_argument('--apply', action='store_true', help='write the files')
   ap.add_argument('--dir', default=None, help='the i18n directory')
   ap.add_argument('--add-only', action='store_true',
                   help='add new entries, empty, and delete nothing (see merge)')
   ap.add_argument('--retire', action='store_true',
                   help='mark obsolete (#~) every entry of a unit or form the '
                        'template names, when the template no longer has it')
   args = ap.parse_args()
   if args.retire and args.add_only:
      ap.error('--add-only changes no existing entry; it cannot --retire')

   here = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
   i18n = args.dir or os.path.join(here, 'i18n')

   ours = our_units(here)
   print('%d unit(s) listed under tr4w/src in the .lpi' % len(ours))
   template = [e for e in pofile.read_po(args.pot) if e.source.strip()]
   print('template: %d entries' % len(template))

   files = catalogue_files(i18n)
   english = po_source.template_english(template)
   problems = po_source.template_problems(
      english, po_source.Source(os.path.join(here, 'tr4w', 'src')),
      template_covers(english), claimed_in(files))
   if problems:
      print('This template is partial or old: it differs from the source in %d '
            'place(s).' % len(problems))
      print_problems(problems)
      if args.retire:
         print('REFUSED: --retire needs a template that matches the source. '
               'Nothing was written.')
         return 2
      print('  So this run only adds: no removed or reworded string is looked for.')

   all_changes = {}
   for path in files:
      changes = all_changes[os.path.basename(path)] = Changes()
      added, carried, removed, total = merge(path, template, ours, args.apply, args.add_only,
                                             args.retire, not problems, changes)
      print('  %-16s +%4d new (%2d carried), %3d deleted  -> %4d entries'
            % (os.path.basename(path), added, carried, removed, total))
   report(all_changes, args.retire, args.add_only)

   verb = 'written' if args.apply else 'would be added'
   print('\n%s across %d file(s)' % (verb, len(files)))
   if not args.apply:
      print('Dry run -- nothing written. Re-run with --apply.')
   return 0


if __name__ == '__main__':
   sys.exit(main())
