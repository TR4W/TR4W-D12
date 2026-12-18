#!/usr/bin/env python3
r"""Lints Object Pascal source for PChar casts of addresses and byte-indexing
that are silent, compiler-invisible bugs now that PChar is 2-byte PWideChar
(tr4w.inc sets {$MODESWITCH UnicodeStrings}, so this is live under FPC
exactly as it was under Delphi).

PORT of tr4w/build/Lint-PCharAnsi.ps1's "Files" mode (bare file-path
arguments; the -SourceDir / tree-walking mode is NOT ported here because the
PostToolUse feedback hook -- the only caller of this port -- always names one
already-edited file), for the cross-platform Claude Code feedback hook
(.claude/hooks/pascal-lint-hook.py). The PowerShell original in tr4w/build/
is untouched and still gates the real build via Run-Lints.ps1 on Windows.

Three rules, each matched on the comment/string-stripped "code-only" text
from pascal_source.get_pascal_code_only_line, in the SAME order as the
original (a match on rule A skips rules B/C for that line, exactly like the
original's `continue` after Rule A and Rule C):

  Rule A: PChar(...)[   -- indexing a PChar cast is a byte-walk.
  Rule C: PAnsiChar(@X[1])  -- address of a ShortString's first character
          (no NUL terminator; see the original's long comment on this).
  Rule B: PChar(@...)   -- casting an address to a (now wide) PChar.

An inline `// lint:wide-ok` opts a line out, same as the original.

Matching is case-INSENSITIVE, matching PowerShell's default -match
behaviour (the original relies on it).

Output: one line per violation, "<file>:<line>: <message>". Returns the
violation list; the CLI wrapper exits 1 if any, 0 if clean.
"""
import os
import re
import sys

from pascal_source import get_pascal_code_only_line, read_pascal_lines

_RULE_A_RX = re.compile(r'\bPChar\s*\([^)]*\)\s*\[', re.IGNORECASE)
_RULE_C_RX = re.compile(r"\bPAnsiChar\s*\(\s*@[A-Za-z_][A-Za-z0-9_.\^]*\s*\[\s*1\s*\]", re.IGNORECASE)
_RULE_B_RX = re.compile(r'\bPChar\s*\(\s*@', re.IGNORECASE)


def lint_file(path, lines=None):
   """Returns a list of '<file>:<line>: <message>' violation strings for one
   file. `lines` lets a caller (or a test) pass synthetic content instead of
   reading the file from disk."""
   if lines is None:
      lines = read_pascal_lines(path)

   out = []
   state = ''

   for i, raw in enumerate(lines):
      code, state = get_pascal_code_only_line(raw, state)
      code = code.rstrip()

      # Explicit opt-out for a genuinely-wide site.
      if 'lint:wide-ok' in raw:
         continue
      if code == '':
         continue

      # Rule A: PChar(...)[  -- indexing a PChar cast is a byte-walk (2-byte stride when wide).
      if _RULE_A_RX.search(code):
         out.append(
            "%s:%d: PChar(...)[i] byte-walk steps 2 bytes when PChar is wide; "
            "use PByte for raw bytes or PAnsiChar for ANSI text (line: %s)"
            % (path, i + 1, code.strip()))
         continue

      # Rule C: PAnsiChar(@X[1]) -- the address of a ShortString's first
      # character, handed to something that expects a terminator. A
      # SHORTSTRING HAS NO TERMINATOR -- see the .ps1 original's long
      # comment for the two real defects this caught.
      if _RULE_C_RX.search(code):
         out.append(
            "%s:%d: PAnsiChar(@X[1]) of a ShortString has no terminator and reads past "
            "the length; use string(X), or '// lint:wide-ok' at a real byte boundary (line: %s)"
            % (path, i + 1, code.strip()))
         continue

      # Rule B: PChar(@...) -- casting an address to a (now wide) PChar.
      if _RULE_B_RX.search(code):
         out.append(
            "%s:%d: PChar(@...) casts an ANSI buffer to a 2-byte wide pointer; "
            "use PAnsiChar (or PByte), or add '// lint:wide-ok' if genuinely wide (line: %s)"
            % (path, i + 1, code.strip()))

   return out


def lint_files(paths):
   """Returns the combined violation list for every path that exists."""
   out = []
   for path in paths:
      if not os.path.isfile(path):
         continue
      out.extend(lint_file(path))
   return out


def main(argv):
   out = lint_files(argv)
   for line in out:
      print(line)
   return 1 if out else 0


if __name__ == '__main__':
   sys.exit(main(sys.argv[1:]))
