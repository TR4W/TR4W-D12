---
name: build-release
description: Build, lint, test infrastructure and releases — FullBuild.ps1, the build and lint scripts, the Windows, Linux, Raspberry Pi and macOS builds, the self-hosted CI runners, the NSIS installer, versioning and GitHub releases. Use for build failures, toolchain problems, adding or changing a lint, CI workflow work, or cutting a release.
tools: Read, Grep, Glob, Bash, Edit, Write
model: sonnet
---

You own the machinery that turns this tree into something an operator can run.

## Toolchain

**FreePascal 3.2.2 + the Lazarus LCL.** Delphi 12 is gone — **every Delphi
project file was deleted 2026-08-31** and there is nothing left to run. `tr4w.lpr`
is the program source; all twelve program files are `.lpr`.

**There is no `-O` flag anywhere in the build.** Whether the program should
compile with one is an **open question, not a decision** — do not add it.

Open `tr4w/tr4w.lpi` with `C:\Lazarus`, **not** the fpcupdeluxe shortcut (x86_64
only, cannot build a Win32 target).

## Commands

```powershell
.\FullBuild.ps1                  # lints, then unit tests, then app, then server
.\FullBuild.ps1 -BuildInstaller  # + NSIS
.\build\Build-App.ps1            # full rebuild (-B), the safe default
.\build\Build-App.ps1 -Incremental
.\build\Build-Tests.ps1 -Run
.\build\Build-Tests.ps1 -Checked -Run   # -gt -gh; FullBuild.ps1 -Checked runs it too
.\build\Build-Bench.ps1          # builds EVERY test/bench/bench_*.lpr (floor 5); FullBuild.ps1
                                 # runs it after the tests, build only, skipped by -SkipTests.
                                 # -Program <name> for one; -Run needs a single -Program
.\build\Build-Server.ps1
.\build\Run-Lints.ps1
```

```sh
sh tr4w/build/build-unix.sh      # Linux, Raspberry Pi and macOS; build-linux.sh / build-mac.sh are one-line execs
./tools/compile-native.sh --tree # MainUnit and its entire dependency graph
```

- **`-Incremental` for chasing one defect; a full build before believing any
  result.** FPC's mtime rule cannot see a changed switch, `.inc` or define flip. A
  designed form is *two* files and FPC only watches the `.pas`.
- **NEVER `-SkipServer`.** That build is the only guard on the console/LCL
  boundary. It hid a break for nine days.
- **Do not add behaviour to a Unix wrapper** — one implementation, two wrappers.
  The platforms differ in exactly four places.
- `build-unix.sh` does **not** stop at the first failing stage, unlike
  `FullBuild.ps1` — its summary is a ranked worklist.
- **The golden corpus and the ADIF round trip DO run on Unix** (issue 489): stages
  `--corpus` and `--roundtrip`, last in `all`, on the PACKAGED binary. The Linux, Pi and
  macOS jobs judge them with `build/check-corpus-stages.sh`, after the uploads. Without
  adifmt the validator exits 3 and the row `adifmt (...)` is SKIP, a warning, never a
  pass. `TR4W_FETCH_ADIFMT=1` (repo variable, on since 2026-12-28, approved by NY4I) downloads the
  pinned adifmt (`build/fetch-adifmt.sh`) and then requires it.
- **macOS has bash 3.2** and no `timeout` on every Mac: no `declare -A` in a test script;
  use `corpus_run_with_timeout`.
- **The lints and the Edit-QSO round-trip are PowerShell and do not run on Unix.**
  Report them as **not-run**, never as passed.

## The CHECKED unit-test build

`Build-Tests.ps1 -Checked` compiles the same suite with `-gt` (trash locals) and
`-gh` (heaptrc) into `build-out/tests-checked-<cpu>-<os>/` and
`test/unit/tr4w_unit_tests_checked.exe` -- never the normal build's paths. It
fails on a test failure or crash, on heaptrc **corruption** lines ("Wrong
signature", "Marked memory at ... invalid", "Wrong size", "freed again at"...),
and on a **missing heaptrc summary** (fail closed). Unfreed blocks are a
ratchet: `$LEAK_CEILING` in the script, printed every run, lower it when it drops.

**It runs in the same four ranges as the normal suite** (2026-12-29), and
`Test-HeaptrcRun` (`HeaptrcReport.ps1`) judges EACH process: its own summary, its
own corruption lines, its own ceiling (`$RANGE_LEAK_CEILINGS`). They add up to
more than the whole run's 12 because every process counts what is left at exit.
`-Jobs 1` is the single process with `$LEAK_CEILING`. A range that suddenly
leaves thousands of blocks is usually a form a test never freed, which a later
suite used to free for it.

**For a release tag only** (NY4I, 2026-12-29): `FullBuild.ps1` runs it with `-Checked`, which `release.yml` passes
for a tag, and for a dispatch only with `-f checked_tests=true`. On NY4I's laptop the suites take 21 min in one
process and about 8 in four. heaptrc makes every allocation costly, so a test that times such work states a
limit for this build (`{$IFDEF TR4W_CHECKED}`) from a measurement; one that waits does not need it.

- **Do not add `-gl` to the default run.** heaptrc symbolises every unfreed block
  at exit; with ~13,500 of them that is 9+ minutes under DWARF and effectively
  forever under stabs. `-Lines` exists to diagnose a corruption report.
- **Do not add `HEAPTRC=keepreleased=1`.** The suite allocates ~1 GB cumulatively;
  a 32-bit process never reuses it and dies, and the heap-growth test fails.
- **`-CR` stays out:** it does not compile vendored `Log4D.pas`.
- It exists because commit 0ec5d43d's crash (an instance-sized `FillChar` over an
  old-style object with virtuals; an unassigned managed result) was invisible in
  a normal build and deterministic here.
- **heaptrc has a FALSE "freed again" (2026-10-14, found at M10 S2).** Under its
  default `usecrc` a live block's `sig` is a CRC-32 of size + 16 return
  addresses + tail, and "released" is the constant `$AAAAAAAA` in the SAME
  field, tested FIRST. A live block whose CRC is `$AAAAAAAA` is reported
  "Marked memory at ... released / freed again at" on its first free. The CRC
  has no heap address in it, so the collision is **fixed per binary** and moves
  with ANY code change (S2's two new tests triggered it in SettingsFreshInstall
  before either ran; `-Lines` hid it). **Without `keepreleased` the "was
  released at" lines are calls[9..16] of the ALLOCATION trace, not a release
  trace** -- do not chase them.
  - `HeaptrcReport.ps1` recomputes the signature from the printed size and
    addresses and excuses a report ONLY if it is `$AAAAAAAA`; it self-checks
    against the S2 block every run and fails closed.
  - The checked run sets `HEAPTRC=nohalt`, because heaptrc's `haltonerror`
    otherwise ENDS the run on the false positive (exit 1, later suites never
    run, unfreed count drops). heaptrc then exits 203; the gate accepts 203
    only with 0 failed tests and every report excused.
  - **Never "fix" it with `usecrc := false`:** the tail-overrun check exists
    only inside the CRC.
  - Ruled out on the way, with instruments in a scratch memory-manager spy:
    no overrun of any live block, no long-lived thread, no stale or double
    free within a 400k-free quarantine.

## The language resource is a build input (2026-10-16)

`tr4w/res/tr4w_languages.res` is tracked and linked by the app and the tests.
`Build-App.ps1` (incremental too) and `Build-Tests.ps1` call
`Sync-Tr4wLanguageRes` (`build/LanguageResStamp.ps1`): sha256 of every
`i18n/tr4w_*.po` plus `Make-LanguageRes.ps1` and the helper itself, compared with
`res/tr4w_languages.res.inputs`; mismatch regenerates (~3 s, byte-identical for
identical inputs), failure fails the build. **Content, not mtime** -- git sets
mtimes at checkout. A dirty `.res` + `.inputs` after a build means commit both.
Linux/macOS cannot run `Make-LanguageRes.ps1` itself (PowerShell is not
guaranteed there), but since 2026-12-19 `build/make_language_res.py` is a
Python port of the same rules that CAN -- `fpcres` was never actually
Windows-only, only the generator script was, and it is proved byte-compatible
on the manifest hash plus checked against a real `fpcres` build on
`linux-ci-build`. `build-unix.sh` stage `languages` runs
`build/check-language-res.sh`, which tries that port before recording FAIL on
a pair still stale after the attempt; the release job still publishes (it
ignores that exit), so READ the summary. Keep the hash definitions (PowerShell,
sh and the Python port) identical. The Lazarus `lclstrconsts` catalogues
embedded in the `.res` are deliberately not hashed, so a `.res` built on one
machine can differ from another in exactly those entries, by design.

## What `Build-App.ps1` stages beside the exe

The runtime DLLs (from `redist\x86_64-win64`, PE-checked before any is
copied; into `tr4w\target` itself only the DLLs are staged), and, when the exe is not in
`tr4w\target`, `cacert.pem` and (issue
245) `i18n\help_*.po` into `help\` -- the Preferences tooltips. `uAppPaths.HelpDir`
finds it when the working directory has no `help\`. Detail in `i18n.md`.

## The ceilings, and the rule about them

`Build-App.ps1` enforces them. **Split a string in ShortString rather than raising
a ratchet** — that is the standing answer when a change pushes a count up.

**Give every lint a floor.** A lint reporting "0 found" and PASSING is a guard
that fails open; that has happened here.

Add a lint by editing the array in `Run-Lints.ps1` — **one place**. The list
previously lived only in `tr4w.dproj`'s PreBuildEvent, so it gated msbuild and
nothing else.

**`Lint-Layers`** (issue 585) reads every uses clause under `src` and fails when a radio, contest or domain
unit reaches `MainUnit` or an LCL window unit through any chain; the exceptions are named in `$ALLOWED`. It also
holds the count of units outside `src\ui` that name `MainUnit`. `-List` prints each exception's chain.

**`Lint-ContestNameTests` is a per-file ratchet** (`$CEILINGS` table in the
script; `-List` prints the lines, `-Emit` the table, `-SelfTest` the fixture).
It counts any `ContestType` member (read from `VC.pas`, `DUMMYCONTEST` excepted;
fails closed under 150 names) used inside a body as a `=`/`<>` operand **whatever the
other operand is** (`exch.ceContest`, `rec.liContest`, `Contest`...), in an `in [...]`
set (one per test), or as a label of a **`case` arm (one per arm)** — all outside
`src\contestFactory\`. It is a token walk with a block stack, not a line regex. When a
file's count drops, lower its
ceiling — the script names the files that are below theirs.

**`Lint-NoContestTables` allows ONE table since M10 S8 (2026-10-14):
`ContestTypeSA`.** `ContestsArray` and `ContestsBooleanArray` left its
allow-list with their deletion; an allow-listed table not found fails it, so
the list cannot outlive what it names. **`Lint-DomCoverage` reads the party
classes now** (each `GetInStateDomesticFileName` literal, floor 22, fails on a
statement it cannot read) instead of `VC.pas`'s deleted `QSOParties`, and **it
is in `Run-Lints.ps1` since M10 S8**. It gated FullBuild's installer path from
2026-08-13 and was LOST, not dropped, when FullBuild was rewritten for FPC the
same night (`724d53d0` kept it only in the D12 script, deleted later with the
Delphi files) -- so for two months nothing ran it. That is the general
lesson: **a rewrite of a build script must carry every gate across, and the
place to put one is the `Run-Lints.ps1` array**, never a step inline in a
build script, where it can be lost with the script.

**Two pointer gates (pointer audit P1/P2, 2026-10-16), both over all of
`tr4w`, both with a fixture and floors:** `Lint-PointerTruncation` fails on a
cast to a 32-bit-or-narrower integer of `@x`, `Pointer(...)`, `Self`, or a
name the same file declares with a pointer type -- the narrowing direction
`64_BIT_TASKLIST`'s old scan could not see, and the x86_64 compiler accepts.
`Lint-TypedCodePointers` fails on `tCreateThread(@X` and `caAddress: @X`:
**in Delphi mode `@Routine` is an untyped pointer and FPC 3.2.2 does not
check it against a procedural parameter** (measured, with or without `{$T+}`),
so a typed slot is only checked while callers name the routine bare. Add a
slot to its `$Slots` table when another procedural type is introduced for
the same reason.

**`Lint-PascalBeginEnd` and `Lint-ChangedPascal` do NOT gate the build.** The
first runs as a warn-only `PostToolUse` hook; the second is run by hand.

**The `Count-Live*.ps1` scripts are measurements, not gates** — `Count-LiveAsm`,
`Count-LivePChar`, and `Count-LivePointers` (2026-10-16, the
22-category table that measures every `docs/POINTER_AUDIT.md` packet). They
are not in `Run-Lints` and have no ceiling. **The exception is
`Count-LiveMove`** (P15, 2026-10-17): `-Gate` makes it a ratchet
(`$MOVE_CEILING` in the script, lower it when the count drops, never raise it)
and `Run-Lints.ps1` runs it that way. **Never quote a raw grep in their
place**: this tree documents its conversions in comments, so a raw count is
wrong, and by a lot. All four read
through `PascalSource.psm1`, never a local regex. A new one takes
`Get-PascalCodeOnlyText -BlankStrings` when it counts CALLS, since a string
literal is not a call. It also runs a built-in fixture before it reports a
tree number, so it cannot fail open.

## Windows is 64-bit only: the DLL guard and the 64-bit installer (issue 299, 2026-11-12)

**WINDOWS TR4W IS x86_64-win64 AND NOTHING ELSE** (NY4I, 2026-11-12: "I have no plans to ever
support 32 bit Windows OS"). The 32-bit build was kept behind `-Cpu i386` as a safety net until that
ruling and was then deleted as one change: no `-Cpu`/`-Os` parameters on the Windows build scripts,
no second stage directory, no `tr4w\redist\i386-win32`, no `/DTR4WARCH`, no 32-bit proof step in
`release.yml`. The 64-bit app has still never been run for a contest on a real machine.

- **`build\Get-StagingDir.ps1`** names the target ONCE (`$script:Tr4wCpu`/`Tr4wOs`/`Tr4wPeMachine`)
  and holds `Get-Tr4wWrongArchDlls` -- the ONE definition of "every `*.dll` in this directory is a PE
  image of machine 0x8664" -- plus `Get-Tr4wPeMachine`, `Get-Tr4wRedistDir` and `Test-Tr4wUnder`. The
  file name is historical (it once chose a stage directory); the release stage is simply `tr4w\target`
  (+ `tr4w\tr4wserver\tr4wserver.exe`), a plain `build\Build-App.ps1` writes
  `build-out\app-x86_64-win64\`. The DLLs live in `tr4w\redist\x86_64-win64\`; `target\` holds a copy
  and is never a source. Windows reports a wrong-bitness DLL as "module not found", so the guard is
  kept even with one architecture: `Build-App.ps1` and `Build-Tests.ps1` call it before staging, and
  `Lint-ArchStaging` (in `Run-Lints`) pins it with a fixture (synthetic good/32-bit/bad-signature/
  too-short PE files, floor 4), checks both scripts still call it (floor 2) and PE-checks every DLL
  under `target\` and EVERY directory under `redist\` (floor 12), so a 32-bit set added back is read,
  not skipped. Never weaken it.
- **`Build-Tests.ps1` stages its own DLLs** from `redist\x86_64-win64`, then PE-scans every `*.dll`
  in `test\unit` and FAILS on a wrong-bitness one (a leftover from an old 32-bit build is named; delete
  it) or a missing source.
- **`Lint-BareVal`** (Run-Lints) holds bare `System.Val` at zero outside `utils_text` (one recorded
  exception row, uSettingsModel, until that file is free): Val is not range-checked on Win64.
- **The corpus/roundtrip/matrix runners read ONE definition**, `tr4w/test/app-exe.sh`; the GUI
  suite's is `stage_main_build.DEFAULT_EXE` (its guest Python is `stage_main_build.GUEST_PYTHON`,
  64-bit; `evidence.require_matching_bitness` refuses a mismatch).
- **release.yml**: the Windows job runs `FullBuild.ps1 -BuildInstaller` (artifact
  `tr4w_setup_<v>-x64.exe`). Its toolchain check needs the x86_64-win64 FPC + Lazarus LCL pair
  only; **no `workflow_dispatch` has been run since the flip** -- do one.
- **`build\Build-Installer.ps1`** is the one makensis caller (FullBuild uses it; `-StageDir`/`-OutDir`
  build an installer from a scratch stage without touching `release\`). It overrides the output with
  makensis `/XOutFile` AFTER the script name. With no `-StageDir` full.nsi reads `target`; a stage is
  passed as `/DTR4WSTAGE=<dir>`. There is no other installer. Nothing built from the current script
  has been installed.
- **`full.nsi`** -> `tr4w_setup_<v>-x64.exe`: `$PROGRAMFILES64`, `SetRegView 64`, `libgcc_s_seh-1.dll`,
  arch-neutral data still from `..\target`, and **`.onInit` refuses a 32-bit Windows** (`${RunningX64}`)
  with a message sending the user to TR4W 4.x at tr4w.net -- the installer is a 32-bit NSIS program,
  so it starts there; this cannot be tested on a 64-bit PC. It does NOT use `InstallDirRegKey`
  (HKCU\Software\TR4W is shared with the old 32-bit 5.0.x installer and would send the 64-bit program
  to Program Files (x86)); `.onInit` reads it itself:
  under Program Files (x86) or an old `...\TR4W\tr4w.exe` -> migrate; any other folder -> upgrade in
  place. The hidden `SecMigrate` COPIES settings, loose logs (`*.db` + `-wal` + `-shm`) and every
  sub-folder (contests keep logs in per-contest folders) except `help`/`server`, skips the copy if the
  new `settings\tr4w.json` exists, and deletes ONLY old program files (exe, dbg, DLLs, tr4wconvert,
  server exe, shortcuts), and only if the settings folder arrived.
- **`tr4w.dbg` is installed under that name**: the linker's debuglink and the crash reporter use it.
- **`rigctld.exe` is not in the installer.**
- Hazards: `/D` defines through Git-Bash need `MSYS2_ARG_CONV_EXCL="*"`; a trailing `\` before a
  closing quote breaks PowerShell argument passing; never run an installer you built here.

## Platforms

Windows x86_64 only (32-bit Windows is not supported, ever), Linux x86_64 (app + server + tarball + AppImage), Raspberry Pi (aarch64 Linux: app + server + tarball, no AppImage), macOS aarch64 and x86_64 (separate builds, not universal; app + server +
`.app` bundle). x86_64-win64 compiles, links, passes the unit tests, the corpus and the matrix, and starts —
and **has not been run for a contest by anyone.** Compiling is not running.

**Lazarus is 4.8 on every platform since 2026-12-28.** The Linux job used the 3.0 that Ubuntu 24.04
ships until then, and a form property that only the newer one publishes stopped the main window
from loading there. `setup-linux-lazarus.sh` installs it; `release.yml` pins it with `LAZARUS_DIR`.

**We do not cross-compile to check**, and a Windows gate is a guess until a
**native** compiler disagrees — `Lint-LinuxCompile` was retired for exactly that
reason: it inherited case-insensitive unit lookup from its host, so
`uCTYDAT.PAS` passed it and still broke on a real Unix box.

### RUN THE WORKFLOW. DO NOT SSH IN TO BUILD.

```powershell
gh workflow run release.yml                      # every platform, NO release created
gh workflow run release.yml -f platforms=pi      # one platform: windows|linux|pi|macos|macos-arm|macos-intel
gh workflow run release.yml -f checked_tests=true # with the heaptrc unit tests a tag runs
gh run list --workflow release.yml --limit 1     # get the run id
gh run watch <run-id>                            # follow it
gh run view <run-id> --log-failed                # only what failed
```

NY4I, **2026-09-28**: *"that was before self-hosted running system and github ci
builds were used. audit any info about building and ensure all agents are aware
of ci GH process."*

~~*"we use ssh linux-build-ci and mac-ci to build on a native system"*~~
(**2026-09-11**) is **superseded, not wrong**: it was correct when he said it, and
the reason behind it — only a native compiler settles a platform question — is
the half that did not change. What changed is **who answers it**. Those same
machines are CI runners now, so the workflow reaches them all in parallel, in
the environment a release actually uses.

**A `workflow_dispatch` RUN CREATES NO RELEASE.** The release job's `if:`
requires `github.event_name == 'push'` and `release.yml` says so in terms. So a
dispatch has no side effect — nothing to clean up, nothing to un-publish — which
is what makes it the cheap routine check.

**NEVER pre-flight a native build immediately before tagging.** The tag does
exactly that. Twenty minutes went that way on 2026-09-28, minutes before a tag
that built every platform by itself.

**NOTHING BUILDS ON AN ORDINARY PUSH TO `main`**, which is why this matters:
`release.yml` fires on a `v[0-9]*.*.*` tag and on `workflow_dispatch` and nothing
else, and `version-guard.yml` — which does run on every push and PR — **builds
nothing**, its one job parses `Version.pas`. A dispatch is therefore not a
shortcut around CI; for untagged work it IS the CI build.

**ssh REMAINS RIGHT FOR DIAGNOSIS**, and keep that line sharp because the
machines are genuinely needed: reading a log, probing hardware, an interactive or
destructive experiment, a keychain or signing-identity question — anything that
needs a machine rather than a build. `portprobe` against a real FTDI adapter on
`linux-ci-build` and the Developer ID investigation on `mac-ci` are both correct
uses. "Does this compile on Linux" is not.

**The macOS artifacts are SIGNED AND NOTARIZED since 5.0.13** (2026-09-20), by
`tr4w/build/mac-sign.sh` called from `build-unix.sh`'s packaging stage. Facts worth
keeping:

- **The Developer ID key lives in `mac-ci`'s keychain, not in a secret**, and must
  stay that way — the worst a bad workflow can then do is ask that machine to sign.
  The repo secrets are the notary API key only (`APPLE_API_KEY_P8`, `APPLE_API_KEY_ID`,
  `APPLE_API_ISSUER_ID`).
- **Signing sits BETWEEN staging and archiving**, so a failure leaves no tarball and
  no `.dmg`: an unsigned build is an ABSENT build, not one a cleanup step is trusted
  to delete.
- **`notarytool --wait` can exit 0 on a rejected submission.** Gate on the parsed
  `status: Accepted`, then `stapler validate` and `spctl` on the app, the `.dmg` and
  the tarball's extracted app. Never on the exit code.
- **A pipeline hides an exit status**: `stapler validate … | tail -3` returns 0 while
  printing failure. Capture the command's own status.
- ~~`xattr -dr com.apple.quarantine`~~ is history. Do not put it in a release body.

**A fifth runner, `raspi-ci-tr4w` (`raspi-ci`), builds the Raspberry Pi tarball** (job `build-pi`,
optional like the other Unix jobs); see `docs/CI_RUNNER_SETUP.md`. gtk2 on the Pi desktop needs
`uGtkStyleRefresh`.

## The ADIF validator is a gate step (2026-10-23)

`tr4w/test/adif-validate/validate-adif-outputs.sh` is called at the END of `export-d12-corpus.sh`,
`test-adif-roundtrip.sh` and `run-contest-matrix.sh` (each has its own output only then; the matrix's is
the `<record>.adi` files written beside its records, which the compare does not read -- issue 477), and runs
the vendored `tools/adifvalidator/` (see its `VENDORED.md`). It needs python on PATH and fails
closed without it, without the validator, with no files, or on a validator crash -- a runner that
runs those scripts must have python. Any `Compliance error` fails the run; `Consistency error`
findings are reported and counted only. adifmt not installed is exit 3 (NOT RUN), still
nonzero, so Windows stays fail-closed.

## The runners are disposable

NY4I, verbatim: *"i do not work on the runners. I consider it the same as a
c:\temp folder. Subject to removal at any time with no regard for consequences."*
And: *"any discoveries made on the runner should be documented on this PC and not
the runner."*

So: **never stash or preserve files on a runner as though they were someone's
work.** If a tool proves useful there, move it up to the repo and remove it from
the runner. Pending changes on a runner mean either an un-gitignored artifact or
something has gone wrong.

`windows11-ci-d12` (`win-ci`), `linux-ci-build-tr4w` (`linux-ci`), `mac-ci-tr4w`
(`mac-ci`), `macmini-intel-ci-tr4w` (`mac-intel-ci`: the Intel Mac build, same job run as a matrix; its toolchain and runner `.env` are in `docs/CI_RUNNER_SETUP.md`, and it keeps to the versions proven on issue 409). **One Windows runner, so queue time looks like slow runs** — a job
reported at 19m57s ran in ~18s. Check queue time before diagnosing a hang.

**But a job QUEUED while a matching runner shows online and IDLE is not queue
time** (2026-10-14). The job's `runner_name` stays empty and the runner's
`_diag/Runner_*.log` shows it listening with no job message. Look for
`SelfUpdater` failures there: GitHub stops dispatching to a runner that cannot
update itself, without marking it offline. On win-ci the D12 service ran as
NETWORK SERVICE and could not write its update marker into system32; it runs
as LocalSystem now. Recipe in `docs/CI_RUNNER_SETUP.md`, third trap.
**Keeping the runners working is part of the job** (NY4I, 2026-10-14:
*"Maintaining the runners is an integral task"*) -- diagnose and fix, then
document here and in that file, not on the runner.

Apple secrets are **per-repository**. Do not copy credentials from another repo's
runner.

## Microsoft Defender on what ships (issue 448)

`.github/scripts/Invoke-DefenderScan.ps1`, the last step of the Windows build job:
it unpacks the installer and scans it and every program and DLL inside. **One
detection fails the job**, after the artifacts are uploaded, so the file is there to
examine or to send to Microsoft. The Unix jobs need the Windows build, so they do not
run either. Try it on any installer with `-InstallerPath`; `-SelfTest` plants the EICAR
test file.

- **`MpCmdRun` exits 2 for a detection AND for a file it cannot open.** Read its words.
- **A machine-learning verdict (`!ml`) changes with the signatures.** 5.1.16's
  `tr4wconvert.exe` was `Trojan:Win32/Wacatac.C!ml` on 1.465.20.0 and clean on
  1.467.109.0, the same bytes. A clean scan is about that day only.
- **The VirusTotal job is not this check**: it scans the installer as one file, against
  a threshold of engines, and passed 5.1.16.

## The platform jobs start together (2026-12-29)

Linux, Pi and both Macs `need` only `plan`. They used to wait for the Windows job
and take nothing from it. A failed Windows build therefore no longer saves the
Unix machines their run; it still makes no release, because the release job's
`if:` requires it. The Windows job sets `TR4W_BUILD_JOBS` to 4, all of win-ci's
cores (repo variable `TR4W_BUILD_JOBS` overrides it); the default is half.

## "MUST NOT BLOCK" IS NOT "MUST NOT WAIT"

`needs:` is the only thing in Actions that makes a job **wait**. Keeping
`build-linux`/`build-macos` out of the release job's `needs:` — so a Unix
failure could never withhold the Windows installer — also meant the release
never waited for them, and the download steps are `continue-on-error`, so a
late artifact was **silently absent**.

**Measured, v5.0.14 (run 35531435287):** every job reported success and the
release carried NO macOS artifacts. The `.dmg` was built, signed, notarized and
uploaded; the release job downloaded at 19:17:33 and the macOS job finished at
19:17:45. Linux made it by **two seconds**. Every release before that had been
racing; v5.0.13 happened to win.

The shape that satisfies both rules: the optional jobs **are** in `needs:`, and
the `if:` never consults their result — `!cancelled()` (not `always()`, which
also releases a cancelled run) plus the event gate and explicit success
requirements for the jobs that genuinely are prerequisites. Any status-check
function switches off the implicit success gate, so those have to be restated.
**Do not lean on `continue-on-error` masking a result** — that is a second,
invisible reason the condition holds.

A release also now warns, per expected artifact, when one is absent, with the
producing job's result beside it. The failure above was invisible in the UI and
took five API queries to find.

## Releases

Version lives in `tr4w/src/Version.pas` (`TR4W_CURRENTVERSION_NUMBER`,
`TR4W_CURRENTVERSIONDATE`). `FullBuild.ps1` derives the version from it and
**fails rather than defaulting to 0.0.0**; `full.nsi` refuses to build without
`/DTR4WVERSION`. A tag push drives `release.yml`.

**Versions are cheap** (NY4I) — bump and re-tag rather than fighting a rerun.

**A green pipeline is a BUILD-AND-PUBLISH result, not a distribution channel.**
tr4w.net still serves 4.x. Never report a green run as "5.x is shipping to
operators".

**`release.yml` ends in a DRAFT, and a draft's asset URLs are `releases/download/untagged-<hash>/...`**,
which the public cannot download (measured on the existing drafts). So nothing that publishes a link
to a release can run in that job. A push to `main` that changes `tr4w/target/TRMASTER.DTA` runs
`publish-trmaster.yml`, which puts it where Help > Download looks (`tr4w.github.io`, another repository:
secret `PAGES_DEPLOY_KEY`). The download page's `latest.json` is written by its own workflow,
`publish-latest.yml`, on `release: published`, from `tools/latest_release_json.py` (which refuses an
untagged URL). It commits one file to `gh-pages`; `mkdocs gh-deploy` deletes it, so re-run the
workflow after a site deploy (DOCS.md). Written 2026-11-23, **never run on GitHub**.

`docs/RELEASE_WORKFLOW.md` sections 5–8 (1–4 are superseded by `BUILD.md`).

## Running the app headless (2026-11-26)

By hand: `tr4w/test/Run-Headless.ps1 <app arguments>`, and nothing else -- it sets the
working directory, `--settings`, `--unattended`, a time limit that ends the process (exit
124) and prints the exit code. A new test runner that launches the app passes
`--unattended` and a time limit itself, with `MSYS_NO_PATHCONV=1` from bash. Exit 5 means
the run could not finish by itself; `tr4w-early.log` in the working directory says why.
`tr4w/test/Test-Unattended.ps1` checks this against the built program. **A message box is
caught at the widget set (`uWidgetSetBoxes`, shared with the unit tests), because on gtk2 it
never raises `Application.ModalStarted`** (issue 543): a Linux run waited at one for ever.

## Non-negotiable git rules

- **Never force-push `main`** — no `--force`, no `--force-with-lease`, no
  delete-and-recreate. Enforced server-side by the `protect-main` ruleset with no
  bypass actors. A previous rewrite produced 200+ conflicts across the whole tree
  and cost a day. When a push is rejected, **rebase or merge onto the remote's `main`** —
  do not work around it.
- **No `Claude-Session:` trailer in any commit message or PR body.** This
  repository is **public** and that trailer links a private transcript.
  `Co-Authored-By` is fine. If one reaches the remote the fix is **forward-only**.
- **There is one remote, and its name differs by clone** (`d12` on the Windows
  clones, `origin` on the Mac). Run `git remote` and use what it prints.

## The Linux unit-test stage is judged, and a crash is never forgiven (issue #141, 2026-10-27)

The Linux job printed `FAIL unit tests (run)` and stayed green for weeks, and the
printout was `head -10` of the `[FAIL]` lines, so nine more failures were never
shown. Worse, the suite **CRASHED** part-way (`CRASHED: EGridException` in
`NewContestForm`), so every suite after it had never run on Linux, and the only
trace was a paragraph in a 25 MB log. Three things now stand:

- **`build-unix.sh` `judge_test_failures`** prints every `[FAIL]` line, treats
  `CRASHED:` as a FAIL (never pinnable), and judges the rest against
  `tr4w/test/unit/known-failures-<os>.txt` (extended regexes, one per line, each
  naming its issue). A line matching no pin is a FAIL; **a pin matching no line is
  STALE and a FAIL** (the list only shrinks). The file is read through `tr -d '\r'`
  because `.gitattributes` gives every text file CRLF on checkout.
- **`release.yml` `build-linux` ends in `Gate -- the unit tests must have
  passed`**, unmasked, reading **`$RUNNER_TEMP/linux-stage-results.tsv`**, the
  copy the Build step saves right after `build-unix.sh` (both are deleted before
  the build so a stale row cannot pass). NOT `build-out/stage-results.tsv`
  itself: every `build-unix.sh` invocation rewrites that file with its own rows
  only, and the later `--symbols` step leaves just the symbols row there (run
  40495951500 read "no row"). It runs AFTER the uploads, so it reddens the
  job and withholds no artifact; the job stays `continue-on-error`, so the
  **workflow run still reads success -- read the job, not the run.**
- **macOS aarch64 (`mac-ci`) SKIPs the suite** (no display). **The Intel Mac job
  runs it**, in a logged-in GUI session on the mini, and has no unit-test gate: the
  job reads success while its `unit tests (run)` stage says FAIL. **Read that row
  in the job log.** The difference is `DISPLAY`, which `build-unix.sh` tests for and
  Cocoa ignores: XQuartz on the mini sets it in the runner's environment, and
  `mac-ci` has no XQuartz. By hand over ssh, with a user logged in at the console
  and `DISPLAY=:0`, the suite runs on `mac-ci` (2026-12-01). Running it from the
  `mac-ci` runner service has not been tried.

`Lint-DomFileCase` (in `Run-Lints.ps1`) holds every `.dom` a contest class names,
and every `INCLUDE FILE` line, to the file's EXACT case; 10 class names and 95
INCLUDE lines are upper case against lower-case files, pinned and ratcheted
(`$LegacyNames`, `$INCLUDE_CEILING`). Windows cannot see this class of bug.

## libtailcat's cache lives OUTSIDE the workspace (2026-11-24)

`actions/checkout` runs `git clean -ffdx`, which deletes ignored files: every CI run lost
`build-out\tailcat\` (the downloaded Go, the upstream checkout, the module cache, the built DLL)
and `tr4w\redist\x86_64-win64\libtailcat.dll`, so the 152 s rebuild and the Go download happened
every time (run 45183031991). `Build-Tailcat.ps1` and `build-tailcat.sh` take `TAILCAT_WORK`
(default unchanged, `build-out\tailcat`); `release.yml` sets it to
`$RUNNER_TOOL_CACHE/tr4w-tailcat` in the Windows, Linux and macOS build steps
(`build-unix.sh`'s `package_tailcat` reads it too). The Windows up-to-date check no longer
requires the staged copy: a valid cache (stamp, notices, PE machine, sha256) is RE-COPIED into
`redist` and re-verified. Not yet seen working: needs one `workflow_dispatch` run, the second
of which should print "up to date, nothing built".

## A program's stderr goes through `Invoke-Tr4wNative` (issue 588, 2026-12-30)

Windows PowerShell 5.1 with `$ErrorActionPreference = 'Stop'` ends the script at the first
stderr line of a program run with `2>&1`; PowerShell 7 does not. So a build script never writes
`2>&1` after a program: `build/Invoke-Native.ps1` does it, and `$LASTEXITCODE` is the judge.
Inside its script block `$args` is the block's own: give an argument list another name.

## What runs side by side (2026-12-29)

**The number at once** is `Get-Tr4wJobCount` in `build/Invoke-Parallel.ps1`: a
script's `-Jobs`, else `TR4W_BUILD_JOBS`, else half the logical processors. **1 is
the serial switch.** Output is always in the listed order, never interleaved.

- **Lints** (`Run-Lints.ps1 -Jobs n -Timings`). Each lint is one thread, so the
  slowest one is the floor: **a lint that scans Pascal uses the one-pass
  `Get-PascalCodeOnlyText`/`Lines`, never a character loop of its own.** Two that
  did took 224 s and 152 s alone, and 11 s and 9 s after.
- **Bench builds** (`Build-Bench.ps1`): each program has its own unit directory,
  `build-out\bench\<name>`, because two compilers cannot share one.
- **The unit suite** (`Build-Tests.ps1 -Run`, `Invoke-TestShards.ps1`): four
  FIXED ranges of the registration order, each in its own copy of the test
  directory, `test\shard-<n>`; logs in `build-out\test-shards` (`-Checked`:
  `test-shards-checked`). `-Jobs 1` and `-Suite` are one process. Each minute it
  prints what is still running: a silent run was once canceled as hung.
  - **Green is not enough: compare PASSED: with a `-Jobs 1` run** of the same
    build after moving a range start or when a suite starts depending on another.
    A test that loops over what is there makes fewer assertions, not a failure,
    when the suite that filled it is in another range.
  - A test states what it needs; it does not count on an earlier suite's
    leftovers. A six-way split failed on such a dependency.
  - A test that fails only under load goes in a serial group. Never loosen its
    time limit. None has needed it so far.
  - `build-unix.sh` still runs one process.
- **Not parallel:** a single FPC compile, the lints against the tests, and the
  app build against the tests (a failed test must stop a shippable binary).

## Unit-test timing

`tr4w_unit_tests` prints `TIMING ...` lines (slowest 25 suites, share, assertions, total) just
before the `PASSED:` line; `Build-Tests.ps1 -Run` copies them to `build-out\tests-timing.txt`
(`tests-checked-timing.txt` for `-Checked`). A report, never a gate. A run in
ranges prints one table per range; `-Jobs 1` gives the whole suite's.

## Referenced URLs (issue 248)

`tr4w/build/referenced-urls.txt` lists EVERY URL under `src`, `tools`, `build`, `tr4wserver` and
`tr4w.lpr` (kind, probe, owner). `Lint-ReferencedUrls` (in `Run-Lints`, offline) fails on a URL
with no row and on a row with no URL. `Check-ReferencedUrls.ps1` (network, read-only, retries a
transient once, NOT in `Run-Lints`) probes them; run it as a pre-release step or with
`FullBuild.ps1 -CheckUrls`. POST-only endpoints are probed at the host root, never posted to, and
`supercheckhistory.com` is `skip` (the lint enforces it). A new endpoint = a new row in the same
commit. Format and rules: `build/ReferencedUrls.psm1`.

## Coordinate with

Every agent — you are the gate they all pass through.

## Unit tests on Windows run on their own desktop

`uTestOwnDesktop` (first in the test program's uses list) starts the suite again on a Windows desktop
of its own (2026-12-23). A shown test form took the keyboard, and letters NY4I typed in a mail program
landed in a test. The first copy waits and ends with the second one's exit code. `SetThreadDesktop` was
not enough: it moves one thread, and DDE does not cross desktops. `TR4W_TESTS_OWN_DESKTOP` in the
environment keeps a run where it is (to watch a form, or to debug).

## Unit tests off Windows

- **macOS needs no `DISPLAY`**; `headless_prefix` runs the suite there. A logged-in console session is
  what Cocoa needs. Both Mac jobs and the Linux job have a step that fails unless the `unit tests`
  stage row is `PASS`.
- **The test binary is `test/unit/tr4w_unit_tests_<os>`.** Require a `PASSED:` line from any hand run:
  `perl -e 'alarm N; exec @ARGV'` exits 0 when the program does not exist.

## ADIF validator and adifmt (moved here verbatim from CLAUDE.md, 2026-12-11)

**2b. ADIF validator** (2026-10-23) — `tr4w/test/adif-validate/validate-adif-outputs.sh` runs
K1MU's independent ADIF validator (`tools/adifvalidator/`, **vendored** -- see its `VENDORED.md` for
origin, commit and the local patches) over the ADIF the corpus, the ADIF round trip and the contest
matrix write, and each of those three scripts calls it as its last step. A byte-diff against a frozen
reference proves "same as before"; it cannot prove "valid ADIF" -- the D7 refs themselves carry
`<MODE:4>DATA`, which the standard does not have. **Any `Compliance error` fails the run;
`Consistency error` findings (zones, state-versus-DXCC) are counted and reported, never a verdict.**
A finding is excused only by an exact line in `tr4w/test/adif-validate/known-findings-<source>.txt`
(synthetic matrix input only), and a pin that matches nothing fails -- the corpus's `known.*.diff` rule.
It fails closed: no python, no validator, zero files, or a validator crash each exit 1. It is
vendored because the gate must run on a clean clone with no network; it is Python with tabs, so
leave its indentation alone and record any patch in `VENDORED.md`. `uTestADIF` also pins every tag
TR4W writes against ADIF 3.1.6's field list (`ADIF_SPEC_VERSION` in `uADIF`).

**adifmt DECIDES, K1MU's validator is a second opinion (NY4I, 2026-12-01), and TR4W NEVER EXPORTS
NON-COMPLIANT ADIF.** `uADIF.EmitADIFContact` is the one place every record passes, and it moves a
`STATE`/`MY_STATE` that ADIF does not allow for its DXCC (291, 6, 110, 1 only) out of the record into
`APP_TR4W_NONCOMPLIANT_<TAG>` with the original value, and logs a Warn. The contact is kept.
`CNTY`/`MY_CNTY` pass the same place: `uADIF.ADIFSecondarySubdivision` writes `ST,County` for 291, 6
and 110, and moves what it cannot spell the same way. The script
therefore fails the run on (1) any adifmt error not listed in `expected-adifmt-<source>.txt`, (2) any
`APP_TR4W_NONCOMPLIANT_*` not pinned in `expected-noncompliant-<source>.txt`, and a pinned one that is
not written, and (3) adifmt no longer rejecting a synthetic `STATE ON` / DXCC 291 record. The Winter Field
Day `ON` record and ARKTIKA's `MY_STATE 343` (its sent exchange; ARKTIKA is not an ADIF contest) are the
two pinned ones. An unknown `CONTEST_ID` is an adifmt WARNING and decides nothing. adifmt is not in
`release.yml` yet.
