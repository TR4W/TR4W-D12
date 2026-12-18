#!/usr/bin/env python3
r"""Lints Object Pascal source for if/for/while/with bodies that are missing
the required begin/end block (per CLAUDE.md's coding standard).

PORT of tr4w/build/Lint-PascalBeginEnd.ps1, for the cross-platform Claude Code
PostToolUse feedback hook (.claude/hooks/pascal-lint-hook.py). This is NOT the
PowerShell build-gating lint of the same name in tr4w/build/ -- that script is
untouched and still runs from Run-Lints.ps1 on Windows only. This port exists
so the Edit/Write/MultiEdit feedback hook can warn on every platform.

Deliberately conservative, exactly as the original:
  * Only end-of-line `then`/`do` are checked -- single-line forms like
    `if X then Exit;` are not flagged.
  * `else` bodies are not checked.
  * Bodies that are `begin`, `Exit`, `Continue`, or `Break` are allowed.

Matching is case-INSENSITIVE throughout, matching PowerShell's default
-match/-notmatch behaviour, which the original relies on (Pascal keywords
appear in mixed case all over this tree).

Block-comment handling here is DELIBERATELY the same simplified one the
original uses (tracks only a `{ }` block across lines; a multi-line `(* *)`
comment is NOT tracked the same way -- only a same-line `(* ... *)` is
stripped). That is a known narrowness of the original, carried over exactly
rather than "fixed", so the port's output matches line for line.

Output: one line per violation, "<file>:<line>: <message>".  Returns the
list of violation strings; the CLI wrapper exits 1 if any, 0 if clean -- the
same convention as the PowerShell original.
"""
import re
import sys

from pascal_source import read_pascal_lines

_SKIP_BEGIN_RX = re.compile(r'^begin\b', re.IGNORECASE)
_SKIP_WORD_RX = re.compile(r'^(Exit|Continue|Break)\b', re.IGNORECASE)
_INLINE_BEGIN_RX = re.compile(r'\b(then|do)\s+begin\b', re.IGNORECASE)
_ENDS_THEN_DO_RX = re.compile(r'(^|\s)(then|do)$', re.IGNORECASE)
_TRAILING_LINE_COMMENT_RX = re.compile(r'//.*$')
_TRAILING_BRACE_COMMENT_RX = re.compile(r'\{[^}]*\}\s*$')
_TRAILING_PAREN_COMMENT_RX = re.compile(r'\(\*.*?\*\)\s*$')
_OPEN_UNCLOSED_BRACE_RX = re.compile(r'\{[^}]*\}')
_DIRECTIVE_BRACE_RX = re.compile(r'\{\$')


def _is_skippable_body(body):
   """A body that legitimately needs no begin/end on its own line."""
   if _SKIP_BEGIN_RX.match(body):
      return True
   if _SKIP_WORD_RX.match(body):
      return True
   return False


def lint_file(path, lines=None):
   """Returns a list of '<file>:<line>: <message>' violation strings for one
   file. `lines` lets a caller (or a test) pass synthetic content instead of
   reading the file from disk."""
   if lines is None:
      lines = read_pascal_lines(path)

   out = []
   in_block = False

   for i in range(len(lines)):
      raw = lines[i]

      if in_block:
         if '}' in raw:
            in_block = False
         continue

      # Opens a block and does not close it on the same line. {$IFDEF} is a
      # directive, not a comment, and must not start one.
      if ('{' in raw) and not _OPEN_UNCLOSED_BRACE_RX.search(raw) and \
         not _DIRECTIVE_BRACE_RX.search(raw):
         in_block = True
         continue

      # Strip trailing comments, then trim.
      code = raw
      code = _TRAILING_LINE_COMMENT_RX.sub('', code)
      code = _TRAILING_BRACE_COMMENT_RX.sub('', code)
      code = _TRAILING_PAREN_COMMENT_RX.sub('', code)
      code = code.rstrip()

      # Rule #2: `begin` inline after then/do -- it must be on its own line.
      if _INLINE_BEGIN_RX.search(code):
         out.append("%s:%d: 'begin' must be on its own line, not inline after then/do (line: %s)"
                     % (path, i + 1, code.strip()))

      # Rule #1: body introducer at end of line?
      if not _ENDS_THEN_DO_RX.search(code):
         continue

      # Find the next non-blank, non-comment line (the body).
      j = i + 1
      while j < len(lines):
         t = lines[j].strip()
         if t == '' or t.startswith('//') or t.startswith('{') or t.startswith('(*'):
            j += 1
            continue
         break
      if j >= len(lines):
         continue

      body = lines[j].strip()
      if not _is_skippable_body(body):
         out.append("%s:%d: if/for/while body not wrapped in begin/end (next line: '%s')"
                     % (path, i + 1, body))

   return out


def lint_files(paths):
   """Returns the combined violation list for every path that exists."""
   out = []
   for path in paths:
      try:
         import os
         if not os.path.isfile(path):
            continue
      except OSError:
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
