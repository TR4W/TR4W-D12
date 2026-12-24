#!/usr/bin/env python3
"""Tests for tr4w-running.py. Run: python .claude/hooks/test-tr4w-running.py"""
import json
import os
import subprocess
import sys

HOOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tr4w-running.py')
failed = 0


def run(data, running):
   env = dict(os.environ)
   env.pop('TR4W_RUNNING_FOR_TEST', None)
   if running is not None:
      env['TR4W_RUNNING_FOR_TEST'] = running
   r = subprocess.run([sys.executable, HOOK], input=json.dumps(data).encode('utf-8'),
                      capture_output=True, env=env, timeout=20)
   assert r.returncode == 0, r.stderr
   return r.stdout.decode('utf-8', 'replace')


def check(what, got, want):
   global failed
   if got != want:
      failed += 1
      print('FAIL', what, '- got', got, 'wanted', want)


def blocks(text, running='', **more):
   out = run(dict({'hook_event_name': 'Stop', 'last_assistant_message': text}, **more), running)
   return '"block"' in out


# What was really asked, each of them while TR4W was closed.
ASKED = [
   'When will you be away from the PC with TR4W closed, so I can run the contest matrix?',
   'Meanwhile, tell me when you\'ll be away from the PC with TR4W closed, so I can run the contest matrix.',
   'Is TR4W closed?',
   'Can you close TR4W so I can build?',
   'Let me know once TR4W is closed.',
]
for text in ASKED:
   check('asked: ' + text[:50], blocks(text), True)
   check('but it runs: ' + text[:50], blocks(text, 'tr4w_fpc'), False)
   check('only once: ' + text[:50], blocks(text, stop_hook_active=True), False)

# What may be said.
for text in [
      'Shall I push those 23 commits to `main` on GitHub?',
      'TR4W is closed, so I started the contest matrix.',
      'The matrix needs about 17 minutes. Shall I accept the new records?',
      'You asked: "When will you be away from the PC with TR4W closed?"',
      '> Is TR4W closed?\nIt was, and the build is done.',
      'Restart TR4W to see it. Does the box look right?',
      'You asked me to wait. Are you done testing?',
      'After a restart the open log takes the new exchange.',
]:
   check('allowed: ' + text[:50], blocks(text), False)

check('told: closed', 'NOT running' in run({'hook_event_name': 'UserPromptSubmit', 'prompt': 'x'}, ''), True)
check('told: running', 'RUNNING (tr4w_fpc)' in run({'hook_event_name': 'UserPromptSubmit'}, 'tr4w_fpc'), True)
check('the real check answers', 'TR4W check' in run({'hook_event_name': 'UserPromptSubmit'}, None), True)
check('another event says nothing', run({'hook_event_name': 'PreToolUse'}, ''), '')

print('FAILED %d' % failed if failed else 'all passed')
sys.exit(1 if failed else 0)
