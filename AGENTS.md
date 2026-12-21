# AGENTS.md

TR4W is an amateur radio contest logger written in Free Pascal and the Lazarus LCL. It builds for
Windows (64-bit only), Linux (x86_64), Raspberry Pi (64-bit ARM Linux) and macOS (Apple silicon and
Intel, as separate builds). The repository is public.

**This file is deliberately short.** The full guide is [`CLAUDE.md`](CLAUDE.md), and it applies to every
agent. Do not copy its text here: two full guides drift apart. This file holds the rules that must
never be missed, and says where to read the rest.

## Read before you work

`CLAUDE.md` is long. List its headings first (`rg -n "^#{2,3} " CLAUDE.md`), then read the sections
that cover the task. Always read these before editing code:

- *IF YOU TOUCH IT, IT LEAVES NATIVE*
- *Important Conventions* (style, comments, encodings, strings)
- *Critical Notes for AI Assistants*

Then read the notes for each area the task touches, in `.claude/agents/`. They are plain Markdown and
hold the traps no compiler or lint can catch. More than one usually applies.

| Area | File in `.claude/agents/` |
| --- | --- |
| Radios and CAT control | `radio-factory.md` |
| CW keying | `cw-keying.md` |
| TCI | `tci-interface.md` |
| Serial ports | `serial-port-io.md` |
| Contest classes | `contest-factory.md` |
| Scoring, dupes, multipliers, exchange parsing | `contest-scoring.md` |
| ADIF, Cabrillo, CTY.DAT, TRMASTER | `file-formats.md` |
| SQLite log and schema | `log-database.md` |
| DX cluster and band map | `dx-cluster.md` |
| Multi-op server and network | `multi-op-network.md` |
| WSJT-X, MMTTY, external loggers | `integrations.md` |
| fldigi | `fldigi.md` |
| Settings | `settings-config.md` |
| Forms, windows, colors | `lcl-ui.md` |
| Translations | `i18n.md` |
| Builds, lints, CI, releases | `build-release.md` |
| Automated GUI tests | `gui-test.md` |

When you change something one of those files describes, correct that file in the same change.

## Git

- **Commit and push only when the owner asks.**
- **Never force-push or rewrite `main`.** Other clones share it. If a push is rejected, rebase or merge.
- The remote is named `d12`. There is no `origin`.
- Stage files by name. Other agents may have uncommitted work in the tree: never revert, stash, tidy or
  commit changes you did not make.
- No secrets, private addresses, machine paths, or testers' names and callsigns in code, docs, commits
  or issues.
- `Closes #12`, `Fixes #12` and even `not fixed: #12` close the issue. Write `Open: issue 12`.

## Building and testing

The PowerShell build scripts are for Windows. Linux, Raspberry Pi and macOS share one shell script.

| | Windows | Linux, Raspberry Pi, macOS |
| --- | --- | --- |
| Everything | `tr4w/FullBuild.ps1` (ask first) | `sh tr4w/build/build-unix.sh` |
| App only | `tr4w/build/Build-App.ps1` | `sh tr4w/build/build-unix.sh --app` |
| Unit tests | `tr4w/build/Build-Tests.ps1 -Run` | `sh tr4w/build/build-unix.sh --tests` |
| Quick compile check | `tr4w/build/Build-App.ps1 -Incremental` | `./tools/compile-native.sh --tree` |
| Lints | `tr4w/build/Run-Lints.ps1` | do not run there: report them as not run |

- `build-unix.sh` reads the processor from `uname -m`, so a Pi needs no flag. It goes on after a failed
  stage: read the summary at the end. `build-linux.sh` and `build-mac.sh` only call it.
- **To check another platform, use CI, not a hand build over ssh:**
  `gh workflow run release.yml -f platforms=pi` (or `all`, `windows`, `linux`, `macos`, `macos-arm`,
  `macos-intel`). It builds what is pushed to GitHub, not your local changes, and creates no release.
  Read each job's result: the run can say success when a Linux, Pi or macOS job failed.
- **Ask before running `tr4w/FullBuild.ps1` or the contest matrix** (`run-contest-matrix.sh`,
  `freeze-contest-matrix.sh`). They are slow and run on request only.
- Everything else is free to run, once per batch of work, and so is the export comparison,
  `tr4w/test/corpus/export-d12-corpus.sh`.
- Never run two builds at once, and do not build while TR4W is running. Ask the owner to close it.
- On Windows, run the program headless only through `tr4w/test/Run-Headless.ps1`.
- Never delete anything under `tr4w/target/`: it holds the owner's logs and settings.
- Never regenerate the corpus reference files (`ref.adi`, `ref.cbr`).
- Report results as they are. If a check failed or was not run, say so.

## Shell

- No heredocs, and no command that waits on standard input. Write a script to a file and run the file.
- Give `rg` an explicit path.

## Code style

- **Three spaces per indent, in every language, Python included. Never tabs.**
- **CRLF line endings** in source files. A plain `sed -i` or a Python text-mode rewrite destroys them:
  edit through `tools/srcfile.py` or your edit tool.
- Files in `tr4w/src/lang/` are UTF-8 with a BOM and must stay that way.
- Pascal file names end in lowercase `.pas`.
- **Block comments use `(* *)`, never `{ }`.** Do not write `COUNT(*)` inside one: it ends the comment.
- Always use `begin`/`end`, even for one statement. `begin` goes on its own line, and the code sits at the
  same level as `begin`. No single-line `if`.

```pascal
   if SomeCondition then
      begin
      DoSomething;
      end
   else
      begin
      DoAlternative;
      end;
```

- Use Free Pascal and LCL classes, not Win32 calls. A raw platform call, a `PChar`, or a new DLL binding
  needs its reason in a comment beside it.
- Prefer a class to a record. Do not duplicate a routine: extend or lift the existing one.
- Text the operator sees is a `resourcestring`. Lines written to `tr4w.log` stay in English.
- Log times are UTC and come from `src/uLogTime.pas`.

## How to work

- **Check, do not assume.** Read the code, log or data file before stating a fact, and label a guess as a
  guess.
- Answer a question with an answer. It is not a request to edit.
- Present the plan and wait for approval before a major change.
- Keep changes small, and fix the cause at the right layer.
- Each contest states its own rules in its class. Never add a silent default, and never test a contest's
  or a radio's identity in shared code.
- The Delphi 7 source tree is the reference for old behavior. Never edit it.
