#!/usr/bin/env python3
r"""Tests for the Python port of the Pascal PostToolUse feedback-hook chain:
pascal_source.py, lint_pascal_beginend.py, lint_pchar_ansi.py and
pascal-lint-hook.py.

This chain is NOT run live against the real PowerShell originals here: this
is a Mac with no PowerShell. The cases below are taken by hand, line for
line, from tr4w/build/Lint-PascalBeginEnd.ps1, tr4w/build/Lint-PCharAnsi.ps1
and tr4w/build/PascalSource.psm1's own fixtures and doc comments -- so a
case failing here is evidence of a REAL divergence from the documented
PowerShell behaviour, not a guess. Genuine live-Windows equivalence is
unverified; see the report that shipped alongside this file.

   python3 .claude/hooks/test-pascal-lint-hook.py

Exit 0 when every case behaves, 1 otherwise.
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import lint_pascal_beginend as beginend   # noqa: E402
import lint_pchar_ansi as pchar           # noqa: E402
import pascal_source                      # noqa: E402

HOOK = os.path.join(HERE, 'pascal-lint-hook.py')


def check(name, got, expect_truthy, failures):
   ok = bool(got) == bool(expect_truthy)
   if not ok:
      failures.append('FAIL %s: got %r' % (name, got))
   return ok


def test_beginend(failures):
   # Clean: if/then wrapped in begin/end, 3-space indent.
   clean = [
      '   if SomeCondition then',
      '      begin',
      '      DoSomething;',
      '      end;',
   ]
   check('beginend clean', beginend.lint_file('x.pas', clean), False, failures)

   # Violation: body not wrapped.
   bad = [
      '   if SomeCondition then',
      '      DoSomething;',
   ]
   v = beginend.lint_file('x.pas', bad)
   check('beginend unwrapped body is flagged', v, True, failures)
   if v and not v[0].startswith('x.pas:1: '):
      failures.append('FAIL beginend line number wrong: %r' % v[0])

   # Allowed bodies: begin / Exit / Continue / Break, any case.
   for word in ['begin', 'Begin', 'Exit;', 'exit;', 'Continue;', 'BREAK;']:
      lines = ['   if X then', '      ' + word]
      v = beginend.lint_file('x.pas', lines)
      check('beginend allows body %r' % word, v, False, failures)

   # Inline begin after then/do must be flagged.
   v = beginend.lint_file('x.pas', ['   if X then begin'])
   check('beginend inline begin after then is flagged', v, True, failures)
   v = beginend.lint_file('x.pas', ['   for I := 0 to 9 do begin'])
   check('beginend inline begin after do is flagged', v, True, failures)

   # Single-line if X then Exit; is NOT flagged (does not end the line in then/do).
   v = beginend.lint_file('x.pas', ['   if X then Exit;'])
   check('beginend single-line if-then-Exit not flagged', v, False, failures)

   # do/then case-insensitive at end of line.
   v = beginend.lint_file('x.pas', ['   if X then', '      DoIt;'])
   check('beginend lowercase then still flags unwrapped body', v, True, failures)
   v = beginend.lint_file('x.pas', ['   if X THEN', '      DoIt;'])
   check('beginend uppercase THEN still flags unwrapped body', v, True, failures)

   # A multi-line { } header before code must not misfire -- the exact bug
   # PascalSource.psm1's header describes (a prose line ending in "then").
   header_bug = [
      '{ Something, something, and then',
      '  this is how it works. }',
      'begin',
   ]
   v = beginend.lint_file('x.pas', header_bug)
   check('beginend does not fire on a block-comment header ending in "then"', v, False, failures)

   # A directive {$IFDEF ...} must NOT start a block comment.
   directive = [
      '{$IFDEF FPC}',
      '   if X then',
      '      DoIt;',
      '{$ENDIF}',
   ]
   v = beginend.lint_file('x.pas', directive)
   check('beginend still flags inside a directive guard', v, True, failures)


def test_pchar(failures):
   clean = ["s := PAnsiChar(someAnsiString);"]
   check('pchar clean PAnsiChar is not flagged', pchar.lint_file('x.pas', clean), False, failures)

   v = pchar.lint_file('x.pas', ['p := PChar(@buf);'])
   check('pchar PChar(@...) is flagged (Rule B)', v, True, failures)

   v = pchar.lint_file('x.pas', ['c := PChar(buf)[2];'])
   check('pchar PChar(...)[i] is flagged (Rule A)', v, True, failures)

   v = pchar.lint_file('x.pas', ['p := PAnsiChar(@RadioName[1]);'])
   check('pchar PAnsiChar(@X[1]) is flagged (Rule C)', v, True, failures)

   # [0] is a byte-array idiom, not the ShortString [1] idiom -- not Rule C.
   v = pchar.lint_file('x.pas', ['p := PAnsiChar(@buf[0]);'])
   check('pchar PAnsiChar(@X[0]) is NOT Rule C', v, False, failures)

   # Opt-out comment suppresses every rule on that line.
   v = pchar.lint_file('x.pas', ['p := PChar(@buf); // lint:wide-ok'])
   check('pchar lint:wide-ok opts out', v, False, failures)

   # A brace inside a string literal must not start a comment that then
   # blanks real code on the next line (the bug PascalSource.psm1 exists to
   # prevent -- Count-LiveAsm's phantom asm blocks).
   lines = ["s := '{';", "p := PChar(@buf);"]
   v = pchar.lint_file('x.pas', lines)
   check('pchar sees code after a brace-in-string line', v, True, failures)
   if v and not v[0].startswith('x.pas:2: '):
      failures.append('FAIL pchar line number after brace-in-string wrong: %r' % v[0])

   # The commented-out-code false positive this lint was explicitly built to
   # avoid: a multi-line { } block containing what looks like a violation.
   commented = [
      '{ old code:',
      '  p := PChar(@buf);',
      '}',
      'x := 1;',
   ]
   v = pchar.lint_file('x.pas', commented)
   check('pchar does not fire inside a multi-line comment', v, False, failures)

   # A directive {$...} is live code, not a comment -- PChar inside one must
   # still be seen (none of the rules reference PChar here, so this merely
   # confirms the block-comment state machine does not swallow it).
   directive = ['{$IFDEF FPC}', 'p := PChar(@buf);', '{$ENDIF}']
   v = pchar.lint_file('x.pas', directive)
   check('pchar still flags inside a directive guard', v, True, failures)


def test_pascal_source(failures):
   check('pascal_source self-test', pascal_source.run_self_test() == 0, True, failures)


def test_hook_plumbing(failures):
   """The orchestrator's own filtering/plumbing, via its run() function
   directly (no subprocess needed for these -- they all return before any
   git call)."""
   sys.path.insert(0, HERE)
   import importlib.util
   spec = importlib.util.spec_from_file_location('pascal_lint_hook', HOOK)
   hook = importlib.util.module_from_spec(spec)
   spec.loader.exec_module(hook)

   # Garbage stdin must not crash and must exit 0.
   code, err = hook.run('not json')
   check('hook: garbage stdin -> exit 0', code == 0, True, failures)

   # Empty stdin.
   code, err = hook.run('')
   check('hook: empty stdin -> exit 0', code == 0, True, failures)

   # No file_path.
   code, err = hook.run('{"tool_input": {}}')
   check('hook: missing file_path -> exit 0', code == 0, True, failures)

   # A .cs file (wrong extension) is skipped outright.
   code, err = hook.run('{"tool_input": {"file_path": "/tmp/whatever.cs"}}')
   check('hook: non-Pascal extension -> exit 0', code == 0, True, failures)

   # A .pas file NOT under tr4w/src is skipped.
   code, err = hook.run('{"tool_input": {"file_path": "/tmp/include/foo.pas"}}')
   check('hook: .pas outside tr4w/src -> exit 0', code == 0, True, failures)

   # A backup file (trailing ~) is skipped.
   code, err = hook.run('{"tool_input": {"file_path": "/tmp/tr4w/src/postunit.pas~"}}')
   check('hook: backup file -> exit 0', code == 0, True, failures)

   # include/ is skipped even under tr4w/src in spelling.
   code, err = hook.run('{"tool_input": {"file_path": "/x/tr4w/include/Foo.pas"}}')
   check('hook: include/ path -> exit 0', code == 0, True, failures)

   # A nonexistent file (passes the name filter, fails the isfile check).
   code, err = hook.run('{"tool_input": {"file_path": "/x/tr4w/src/DoesNotExist.pas"}}')
   check('hook: nonexistent file -> exit 0', code == 0, True, failures)

   # Backslash-separated Windows-style path, same filtering outcome as the
   # forward-slash form -- this is the whole point of normalizing before
   # filtering. Still nonexistent, so still exit 0, but exercises the
   # backslash branch of the normalizer instead of short-circuiting earlier
   # on a different rule.
   code, err = hook.run('{"tool_input": {"file_path": "C:\\\\x\\\\tr4w\\\\src\\\\DoesNotExist.pas"}}')
   check('hook: backslash path normalizes and is still filtered', code == 0, True, failures)


def test_hook_end_to_end_subprocess(failures):
   """Runs the real hook as a subprocess against a REAL tracked file in this
   checkout with a deliberately bad edit, proving the whole chain -- JSON
   stdin, worktree lookup, git diff scoping, both linters, exit code -- end
   to end, the same way Claude Code's hook spawner actually invokes it."""
   import json
   import tempfile

   repo_root = subprocess.run(['git', 'rev-parse', '--show-toplevel'], cwd=HERE,
                               capture_output=True, text=True).stdout.strip()
   if not repo_root:
      failures.append('FAIL end-to-end: could not resolve repo root')
      return

   target_dir = os.path.join(repo_root, 'tr4w', 'src')
   if not os.path.isdir(target_dir):
      failures.append('FAIL end-to-end: tr4w/src not found at %r' % target_dir)
      return

   # A throwaway, UNTRACKED .pas file under tr4w/src with one begin/end
   # violation -- untracked means "report everything", so no diff-scoping
   # subtlety is needed to prove the end-to-end exit code.
   fd, path = tempfile.mkstemp(suffix='.pas', dir=target_dir, prefix='zz_hooktest_')
   os.close(fd)
   try:
      with open(path, 'w') as f:
         f.write('unit zzHookTest;\n\ninterface\n\nimplementation\n\n'
                 'procedure Bad;\nbegin\n   if True then\n      WriteLn(1);\n'
                 'end;\n\nend.\n')

      payload = json.dumps({'tool_input': {'file_path': path}})
      r = subprocess.run([sys.executable, HOOK], input=payload,
                          capture_output=True, text=True, timeout=30)
      check('end-to-end: bad untracked file -> exit 2', r.returncode == 2, True, failures)
      check('end-to-end: reports the violation', 'begin/end' in r.stderr, True, failures)

      # Now a clean untracked file: exit 0, nothing on stderr.
      with open(path, 'w') as f:
         f.write('unit zzHookTest;\n\ninterface\n\nimplementation\n\n'
                 'procedure Good;\nbegin\n   if True then\n      begin\n'
                 '      WriteLn(1);\n      end;\nend;\n\nend.\n')
      r = subprocess.run([sys.executable, HOOK], input=payload,
                          capture_output=True, text=True, timeout=30)
      check('end-to-end: clean untracked file -> exit 0', r.returncode == 0, True, failures)
      check('end-to-end: clean file prints nothing to stderr', r.stderr.strip() == '', True, failures)
   finally:
      os.unlink(path)


def main():
   failures = []
   test_pascal_source(failures)
   test_beginend(failures)
   test_pchar(failures)
   test_hook_plumbing(failures)
   test_hook_end_to_end_subprocess(failures)

   for f in failures:
      print(f)
   print('%d failure(s)' % len(failures))
   return 1 if failures else 0


if __name__ == '__main__':
   sys.exit(main())
