#!/usr/bin/env python3
r"""Tests for .githooks/commit-msg, the hook that strips the Claude-Session trailer.

TR4W/TR4W-D12 is a PUBLIC repository and that trailer links a private transcript.
Runs the REAL hook with `sh`, the way git does, handing it a message FILE (never a
pipe or the terminal, so the test cannot hang).

   python .claude/hooks/test-commit-msg-hook.py

Exit 0 when every case behaves, 1 otherwise. Fails closed: it also fails if the
table below holds fewer cases than the floor, so an emptied list cannot pass.
"""
import os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
HOOK = os.path.join(HERE, '..', '..', '.githooks', 'commit-msg')

TRAILER = 'Claude-Session: https://claude.ai/code/session_TESTONLY'
CO = 'Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>'

# (name, message in, message expected out)
CASES = [
   ('no trailer is left alone',
    'subject\n\nbody\n\n' + CO + '\n',
    'subject\n\nbody\n\n' + CO + '\n'),
   ('trailer at the end is removed, Co-Authored-By kept',
    'subject\n\n' + CO + '\n' + TRAILER + '\n',
    'subject\n\n' + CO + '\n'),
   ('two trailers are both removed',
    'subject\n\n' + TRAILER + '\n' + TRAILER + '\n',
    'subject\n\n'),
   ('trailer is only matched at the start of a line',
    'subject\n\nthe word Claude-Session: appears mid-line\n',
    'subject\n\nthe word Claude-Session: appears mid-line\n'),
]
FLOOR = 4


def run_hook(text):
   fd, path = tempfile.mkstemp(suffix='.msg')
   try:
      with os.fdopen(fd, 'w', newline='\n') as f:
         f.write(text)
      result = subprocess.run(['sh', HOOK, path], stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=30)
      with open(path, 'r', newline='') as f:
         out = f.read()
      return result.returncode, out, result.stderr
   finally:
      os.remove(path)
      if os.path.exists(path + '.stripped'):
         os.remove(path + '.stripped')


def main():
   failures = 0
   if len(CASES) < FLOOR:
      print('FAIL: fewer than %d cases' % FLOOR)
      return 1
   if not os.path.isfile(HOOK):
      print('FAIL: hook not found: ' + HOOK)
      return 1
   for name, before, expected in CASES:
      code, after, err = run_hook(before)
      ok = (code == 0 and after == expected)
      print(('PASS  ' if ok else 'FAIL  ') + name)
      if not ok:
         failures += 1
         print('   exit=%d\n   expected=%r\n   got     =%r' % (code, expected, after))
   # The hook must say what it removed, so the change is never silent.
   code, after, err = run_hook('s\n\n' + TRAILER + '\n')
   ok = ('removed 1 Claude-Session' in err)
   print(('PASS  ' if ok else 'FAIL  ') + 'it reports what it removed on stderr')
   if not ok:
      failures += 1
   print('%d failure(s)' % failures)
   return 1 if failures else 0


if __name__ == '__main__':
   sys.exit(main())
