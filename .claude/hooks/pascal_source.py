#!/usr/bin/env python3
r"""Reading Pascal source the way the COMPILER sees it -- comments and string
literals blanked to spaces (never deleted, so column/line positions survive),
directives kept live.

PORT of tr4w/build/PascalSource.psm1's per-line state machine
(Get-PascalCodeOnlyLine), for the cross-platform Claude Code feedback hooks
under .claude/hooks/ (the PostToolUse Pascal-style warn, NOT the PowerShell
build-gating lint suite in tr4w/build/ -- that stays Windows-only and is out
of scope here; see CLAUDE.md).

ONE IMPLEMENTATION, EVERY PLATFORM (NY4I, 2026-12-18): this file is run
identically on Windows, macOS and Linux. There is no PowerShell fallback and
no platform branch in the logic -- only the interpreter name used to launch
it (python vs python3) differs by OS, in .claude/settings.json.

Three things this must not get wrong (carried over from the .psm1 header):
  * `{$IFDEF}` / `(*$...*)` are DIRECTIVES, not comments -- the code they
    guard is live and must still be seen.
  * a brace inside a string literal ('{') opens nothing.
  * `//` inside a string literal ('http://...') comments out nothing.

State is a plain string: '' (not in a comment), '{' (inside a { } comment),
or '(*' (inside a (* *) comment). Carry it across lines the same way the
PowerShell [ref] parameter does -- call get_pascal_code_only_line once per
line, in order, threading the returned state into the next call.
"""


def get_pascal_code_only_line(line, state):
   """Returns (code_only_line, new_state).

   Mirrors PascalSource.psm1's Get-PascalCodeOnlyLine character for
   character: inside a block comment every character is replaced with a
   single space (so columns line up); a block-comment close consumes two
   characters ('*' + ')' or the lone '}') and contributes matching padding.
   """
   out = []
   i = 0
   n = len(line)
   in_str = False

   while i < n:
      c = line[i]
      c2 = line[i + 1] if i + 1 < n else '\0'

      if state == '{':
         if c == '}':
            state = ''
         out.append(' ')
         i += 1
         continue

      if state == '(*':
         if c == '*' and c2 == ')':
            state = ''
            out.append('  ')
            i += 2
         else:
            out.append(' ')
            i += 1
         continue

      if in_str:
         if c == "'":
            in_str = False
         out.append(c)
         i += 1
         continue

      if c == "'":
         in_str = True
         out.append(c)
         i += 1
         continue

      if c == '/' and c2 == '/':
         break   # rest of the line is a line comment

      if c == '{':
         if c2 == '$':
            out.append(c)   # directive: live code, keep it character by character
            i += 1
            continue
         state = '{'
         out.append(' ')
         i += 1
         continue

      if c == '(' and c2 == '*':
         if i + 2 < n and line[i + 2] == '$':
            out.append(c)   # directive: live code
            i += 1
            continue
         state = '(*'
         out.append('  ')
         i += 2
         continue

      out.append(c)
      i += 1

   return ''.join(out), state


def get_pascal_code_only_lines(lines):
   """A whole file (list of raw lines, no line terminators) as a list of
   code-only lines, threading block-comment state across the whole file."""
   state = ''
   result = []
   for line in lines:
      code, state = get_pascal_code_only_line(line, state)
      result.append(code)
   return result


def read_pascal_lines(path):
   """Reads a Pascal source file as a list of lines with no line terminators,
   tolerant of a UTF-8 BOM (src/lang/*.pas is BOM'd on purpose -- see
   CLAUDE.md) and of bytes that are not valid UTF-8 (replaced, never a
   crash: this hook must never wedge a Claude Code session)."""
   with open(path, 'r', encoding='utf-8-sig', errors='replace', newline='') as f:
      text = f.read()
   return text.splitlines()


# ---------------------------------------------------------------------------
# Self-test -- the same fixtures as PascalSource.psm1's Invoke-PascalSourceSelfTest,
# translated. Run directly: `python3 pascal_source.py`.
# ---------------------------------------------------------------------------

def _self_test_cases():
   return [
      ('plain code survives',
       ['x := 1;'],
       ['x := 1;']),

      ('trailing // is removed',
       ['x := 1; // set it'],
       ['x := 1; ']),

      # THE BUG THE .psm1 MODULE WAS BORN FROM. Every character of a
      # multi-line brace comment must go, not every other one.
      ('multi-line brace comment is fully blanked',
       ['{ Okay, we have this and', '  assume it to be so. }', 'begin'],
       ['', '', 'begin']),

      ('multi-line (* *) comment is fully blanked',
       ['(* first', '   second *) begin'],
       ['', '             begin']),

      ('brace directive is kept',
       ['{$IFDEF FPC}'],
       ['{$IFDEF FPC}']),

      ('brace inside a string literal opens nothing',
       ["s := '{';", 'asm'],
       ["s := '{';", 'asm']),

      ("// inside a string comments out nothing",
       ["u := 'http://x';"],
       ["u := 'http://x';"]),
   ]


def run_self_test():
   failed = 0
   for name, src, expected in _self_test_cases():
      exp_trim = [l.rstrip() for l in expected]
      got = [l.rstrip() for l in get_pascal_code_only_lines(src)]
      ok = got == exp_trim
      if ok:
         print('PARSER ok   %s' % name)
      else:
         failed += 1
         print('PARSER FAIL %s' % name)
         print('   expected : %s' % ' | '.join(exp_trim))
         print('   got      : %s' % ' | '.join(got))
   return failed


if __name__ == '__main__':
   import sys
   sys.exit(1 if run_self_test() else 0)
