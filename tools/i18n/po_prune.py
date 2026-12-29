"""Mark obsolete every catalogue entry whose string has left the program.

A .po drifts from the code. A resourcestring is deleted, a control goes from a
form, and the entry stays behind, still offered to a translator. This marks it
`#~`, the way gettext does: the text stays in the file, Poedit hides it, the
build skips it, and nothing is deleted.

ONE RULE, SHARED WITH po_merge (issue 144). po_merge.retire_gone decides what is
gone; this only gives it the WHOLE program as its template -- every
resourcestring the compiler listed (.rsj) and every designed form's text -- so
a unit or a form that was deleted altogether is seen too. Before 2026-12-29 this
tool decided from the TC_/RC_ names alone and would have marked 2,168 live
entries obsolete.

IT REFUSES A HARVEST THAT DOES NOT MATCH THE SOURCE (exit 2, nothing written):
a .rsj from an older build, or one unit's .rsj missing, would make live strings
look removed. po_source.template_problems finds that by asking the source.
Build the program first, then point --rsj-dir at that build's output.

Usage
-----
  python tools/i18n/po_prune.py --rsj-dir build-out/app-x86_64-win64            # dry run
  python tools/i18n/po_prune.py --rsj-dir build-out/app-x86_64-win64 --apply
"""

import argparse
import datetime
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import po_coverage
import po_merge
import po_source
import pofile


def prune(path, english, today, apply_changes):
   """Retire one catalogue's gone strings. Returns po_merge.Changes."""
   entries = pofile.read_po(path)
   changes = po_merge.Changes()
   code = po_merge.catalogue_code(path)
   po_merge.retire_gone(entries, english, lambda identifier: True, today,
                        po_source.legacy_texts(code), changes)
   if apply_changes and (changes.retired or changes.unnamed):
      pofile.write_po(path, entries, code)
   return changes


def main(argv=None):
   # Catalogue text goes to the console, whose codepage may lack a character.
   for stream in (sys.stdout, sys.stderr):
      stream.reconfigure(encoding="utf-8", errors="replace")

   ap = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
   ap.add_argument("--rsj-dir", required=True,
                   help="the output directory of a build of this source, holding <unit>.rsj")
   ap.add_argument("--apply", action="store_true", help="write the files")
   ap.add_argument("--dir", default=None, help="the i18n directory")
   args = ap.parse_args(argv)

   repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
   files = po_merge.catalogue_files(args.dir or os.path.join(repo, "i18n"))
   source = po_source.Source(os.path.join(repo, "tr4w", "src"))
   english, units = po_coverage.resourcestrings(args.rsj_dir, po_merge.our_units(repo))
   if not files or not units or not source.forms:
      print("po_prune: REFUSED -- %d catalogue(s), %d .rsj file(s) in %s, %d form string(s)"
            % (len(files), len(units), args.rsj_dir, len(source.forms)))
      return 2
   english.update(source.forms)

   problems = po_source.template_problems(english, source, lambda identifier: True,
                                          po_merge.claimed_in(files))
   if problems:
      print("po_prune: REFUSED -- the .rsj files in %s differ from the source in %d place(s):"
            % (args.rsj_dir, len(problems)))
      po_merge.print_problems(problems)
      print("  Build the program, then run this again. Nothing was written.")
      return 2

   today = datetime.date.today().isoformat()
   all_changes = {}
   for path in files:
      name = os.path.basename(path)
      changes = all_changes[name] = prune(path, english, today, args.apply)
      print("  %-16s %3d obsolete, %3d name(s) taken off a live entry"
            % (name, len(changes.retired), sum(len(n) for n, _ in changes.unnamed)))
   po_merge.report(all_changes, marked=True, add_only=True)
   if not args.apply:
      print("\nDry run -- nothing written. Re-run with --apply.")
   return 0


if __name__ == "__main__":
   sys.exit(main())
