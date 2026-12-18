#!/usr/bin/env python3
r"""Claude Code PostToolUse hook: after an Edit/Write/MultiEdit, run the
committed Pascal style linters (ported to Python) on the file that was just
edited, but report ONLY violations on lines that were actually changed this
session -- i.e. the uncommitted diff vs HEAD (or the whole file if it is
brand-new / untracked). Pre-existing legacy violations in a file you merely
touched are NOT reported.

ONE IMPLEMENTATION, EVERY PLATFORM (NY4I, 2026-12-18): this script is pure
Python and runs IDENTICALLY on Windows, macOS and Linux -- there is no
PowerShell fallback and no OS branch anywhere in this file's logic. Only the
interpreter NAME used to launch it (python vs python3) differs by OS, in
.claude/settings.json, matching the pattern already used there for the
other PostToolUse/PreToolUse hooks.

This REPLACES pascal-lint-hook.ps1 (deleted the same day), which required
PowerShell end to end and therefore did nothing at all off Windows -- it is
NOT a port of, or a replacement for, the PowerShell build-gating lint suite
in tr4w/build/ run by Run-Lints.ps1. That suite stays PowerShell/
Windows-only, as CLAUDE.md already documents ("The lints and the Edit-QSO
round-trip are PowerShell and do not run there... reported as not-run,
never as passed"). This hook is a much smaller, separate thing: a warn-only
style check that runs after every edit, and it is now genuinely
cross-platform.

Linters run (both Python ports, loaded from the edited file's OWN worktree
so this hook is portable across linked worktrees -- the D7 tree, the D12
tree, any agent worktree under .claude/worktrees/ -- same reason the
original PowerShell hook resolved its two .ps1 linters that way):
  * lint_pascal_beginend.py (always) -- begin/end coding standard,
    a faithful port of tr4w/build/Lint-PascalBeginEnd.ps1.
  * lint_pchar_ansi.py -- D12 PChar(@...) / byte-walk hazards,
    a faithful port of tr4w/build/Lint-PCharAnsi.ps1's "Files" mode.

"Warn" mode: it never blocks the tool (the edit already happened); exit 2
just feeds the findings back to Claude as feedback to fix. Any plumbing
error exits 0 so the hook can never wedge the session.

Scope: *.pas under tr4w/src and any *.lpr/*.dpr; skips include/ (vendored
Indy etc.) and *~ backups -- the same filter the original applied, restated
here with forward-slash-normalized, case-insensitive substring checks so it
reads identically whether tool_input.file_path arrives with backslashes
(Windows) or forward slashes (macOS/Linux).
"""
import json
import os
import re
import subprocess
import sys


def _git(args, cwd):
   """Runs git, returns (returncode, stdout_text). Never raises -- a missing
   git or a non-repo directory is just "can't scope this", not a crash."""
   try:
      r = subprocess.run(['git'] + args, cwd=cwd, capture_output=True,
                          text=True, timeout=15)
      return r.returncode, r.stdout
   except Exception:
      return 1, ''


def _worktree_root(file_dir):
   code, out = _git(['rev-parse', '--show-toplevel'], file_dir)
   if code != 0:
      return None
   root = out.strip()
   return root or None


def _is_tracked(file_dir, file_path):
   code, _ = _git(['ls-files', '--error-unmatch', '--', file_path], file_dir)
   return code == 0


_HUNK_RX = re.compile(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@')


def _changed_line_set(file_dir, file_path):
   """The set of line numbers, in the file's CURRENT content, that the
   uncommitted diff against HEAD touches (added or modified)."""
   code, out = _git(['diff', '-U0', 'HEAD', '--', file_path], file_dir)
   changed = set()
   if code != 0:
      return changed
   for line in out.splitlines():
      m = _HUNK_RX.match(line)
      if not m:
         continue
      start = int(m.group(1))
      count = int(m.group(2)) if m.group(2) else 1
      for k in range(count):
         changed.add(start + k)
   return changed


_VIOLATION_LINE_RX = re.compile(r':(\d+): ')


def _load_linters(wt_root):
   """Imports the two Python linter ports from the edited file's OWN
   worktree (portability across linked worktrees), not necessarily from
   this script's own directory. Returns (lint_pascal_beginend,
   lint_pchar_ansi) or (None, None) on any failure."""
   hooks_dir = os.path.join(wt_root.replace('/', os.sep), '.claude', 'hooks')
   if hooks_dir not in sys.path:
      sys.path.insert(0, hooks_dir)
   try:
      import lint_pascal_beginend
      import lint_pchar_ansi
      return lint_pascal_beginend, lint_pchar_ansi
   except Exception:
      return None, None


def run(stdin_text):
   """The whole hook, as a pure function of its stdin text -- returns
   (exit_code, stderr_text). Separated from main() so a test can call it
   directly without a subprocess."""
   if not stdin_text or not stdin_text.strip():
      return 0, ''

   try:
      payload = json.loads(stdin_text)
      file_path = payload.get('tool_input', {}).get('file_path')
   except Exception:
      return 0, ''

   if not file_path or not isinstance(file_path, str) or not file_path.strip():
      return 0, ''

   # Normalize separators for FILTERING only -- every subprocess call below
   # uses the ORIGINAL file_path, in whatever form Claude Code supplied it.
   norm = file_path.replace('\\', '/').lower()

   if norm.endswith('~'):
      return 0, ''   # editor backup (e.g. postunit.pas~)
   if '/include/' in norm:
      return 0, ''   # bundled Indy / third-party

   is_pas = norm.endswith('.pas')
   is_dpr = norm.endswith('.lpr') or norm.endswith('.dpr')
   if not (is_pas or is_dpr):
      return 0, ''
   if is_pas and '/tr4w/src/' not in norm:
      return 0, ''
   if not os.path.isfile(file_path):
      return 0, ''

   file_dir = os.path.dirname(file_path) or '.'
   wt_root = _worktree_root(file_dir)
   if not wt_root:
      return 0, ''

   lint_beginend, lint_pchar = _load_linters(wt_root)
   if lint_beginend is None:
      return 0, ''

   out = []
   out.extend(lint_beginend.lint_file(file_path))
   out.extend(lint_pchar.lint_file(file_path))

   if not out:
      return 0, ''   # clean

   if not _is_tracked(file_dir, file_path):
      # Brand-new / untracked file: every line is new -> report all.
      report = out
   else:
      # Tracked: keep only violations on lines changed vs HEAD (this
      # session's diff).
      changed = _changed_line_set(file_dir, file_path)
      report = []
      for o in out:
         m = _VIOLATION_LINE_RX.search(o)
         if m and int(m.group(1)) in changed:
            report.append(o)

   if not report:
      return 0, ''

   lines = ['Pascal lint found issues on lines you just changed:']
   lines.extend('  ' + l for l in report)
   lines.append(
      "Fix these before continuing.  begin/end: wrap each if/for/while body "
      "(3-space, begin on its own line).  PChar(@...) / PChar(...)[i]: use "
      "PAnsiChar for ANSI text or PByte for raw byte walks (or add "
      "'// lint:wide-ok' if genuinely wide).")
   return 2, '\n'.join(lines) + '\n'


def main():
   try:
      stdin_text = sys.stdin.read()
   except Exception:
      return 0
   try:
      code, err = run(stdin_text)
   except Exception:
      return 0   # never block on hook-plumbing problems
   if err:
      sys.stderr.write(err)
   return code


if __name__ == '__main__':
   sys.exit(main())
