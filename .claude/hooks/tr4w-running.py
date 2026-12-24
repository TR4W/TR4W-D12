#!/usr/bin/env python3
r"""IS TR4W RUNNING? THE MACHINE ANSWERS, NOT NY4I.

WHY THIS EXISTS. NY4I, 2026-12-24, asked once more when he would be "away from
the PC with TR4W closed": "all you have to do is check if it is running rather
than make an assumption." It was in the notes, and it was asked again anyway. A
note has to be remembered; this does not.

TWO EVENTS, ONE FILE:

  UserPromptSubmit  puts the answer in front of the agent with every message.
  Stop              refuses to end a turn whose last message asks him whether,
                    or when, TR4W is closed, WHILE IT IS NOT RUNNING. The reason
                    tells the agent to go ahead.

It says nothing about "are you done testing?": after "no tests until I am done"
only he can answer that, and no process can.

It never refuses while TR4W runs (then asking him to close it is right), nor twice
in a row (stop_hook_active), nor when it cannot tell: a broken guard must not hold
up a session.

tr4w_fpc is the program his toolbar starts. tr4w is the copy in tr4w/target that
the test runners start, so it may be the agent's own.
"""
import json
import os
import re
import subprocess
import sys

NAMES = ('tr4w_fpc', 'tr4w')

# A sentence that ends in a question mark and is about TR4W being closed, or him
# being away so that something can run.
QUESTION = re.compile(r'[^.?!\n]*\?')
ABOUT_CLOSED = re.compile(
   r'\btr4w\b[^?]*\b(?:closed?|closing|shut|running|open|exit(?:ed)?|quit)\b'
   r'|\b(?:closed?|closing|shut|exit|quit)\b[^?]*\btr4w\b'
   r'|\baway from (?:the|your) (?:pc|computer|desk)\b', re.IGNORECASE)
# The same, put as a request: "tell me when TR4W is closed".
REQUEST = re.compile(
   r'\b(?:tell me|let me know|say)\b[^.?!\n]*(?:\bwhen\b|\bonce\b|\bif\b)[^.?!\n]*'
   r'(?:\btr4w\b[^.?!\n]*\bclosed?\b|\bclosed?\b[^.?!\n]*\btr4w\b|\baway\b)', re.IGNORECASE)


def running():
   """The TR4W programs running here, or None when that cannot be told."""
   fake = os.environ.get('TR4W_RUNNING_FOR_TEST')
   if fake is not None:
      return [n for n in fake.split(',') if n]
   try:
      if os.name == 'nt':
         out = subprocess.run(['tasklist', '/FO', 'CSV', '/NH'], capture_output=True,
                              timeout=6).stdout.decode('utf-8', 'replace').lower()
         return [n for n in NAMES if '"%s.exe"' % n in out]
      out = subprocess.run(['ps', '-A', '-o', 'comm='], capture_output=True,
                           timeout=6).stdout.decode('utf-8', 'replace').lower()
      seen = {os.path.basename(line.strip()) for line in out.splitlines()}
      return [n for n in NAMES if n in seen]
   except Exception:
      return None


def asks_about_tr4w(text):
   # What is quoted is not asked: his own words and code are taken out first.
   text = re.sub(r'```.*?```|`[^`\n]*`|"[^"\n]*"|\u201c[^\u201d\n]*\u201d', ' ', text, flags=re.DOTALL)
   text = re.sub(r'^\s*>.*$', ' ', text, flags=re.MULTILINE)
   return (any(ABOUT_CLOSED.search(q) for q in QUESTION.findall(text))
           or REQUEST.search(text) is not None)


def last_message(data):
   text = data.get('last_assistant_message')
   if isinstance(text, str):
      return text
   path = data.get('transcript_path') or ''
   last = ''
   with open(path, encoding='utf-8', errors='replace') as f:
      for line in f:
         try:
            entry = json.loads(line)
         except ValueError:
            continue
         if entry.get('type') != 'assistant':
            continue
         parts = (entry.get('message') or {}).get('content') or []
         words = [p.get('text', '') for p in parts if isinstance(p, dict) and p.get('type') == 'text']
         if words:
            last = '\n'.join(words)
   return last


def main():
   try:
      data = json.load(sys.stdin)
      event = data.get('hook_event_name')
      if event == 'UserPromptSubmit':
         now = running()
         if now is None:
            return 0
         if now:
            print('TR4W check, just made: RUNNING (%s). tr4w_fpc is the one NY4I starts; tr4w may '
                  'be a test run of yours. Look again before a build or a test run.' % ', '.join(now))
         else:
            print('TR4W check, just made: NOT running on this PC. Do not ask whether or when it is '
                  'closed: look again right before a build or a test run, and go ahead.')
         return 0

      if event != 'Stop' or data.get('stop_hook_active'):
         return 0
      if not asks_about_tr4w(last_message(data)):
         return 0
      now = running()
      if now is None or now:
         return 0
      print(json.dumps({
         'decision': 'block',
         'reason': 'You asked NY4I whether or when TR4W is closed. TR4W IS NOT RUNNING: this hook just '
                   'looked. He has said many times to check and not to ask. If the work was approved, '
                   'start it now and tell him so, unless he told you to wait; if not, ask only for the approval, without a word '
                   'about TR4W being closed or him being away.',
      }))
   except Exception:
      return 0
   return 0


if __name__ == '__main__':
   sys.exit(main())
