# tools/

An index of what lives here, so finding a tool doesn't mean reading 70+ files
or re-writing one that already exists. One line per item; read the file's own
header/docstring for the authoritative detail -- this index can drift, the
header can't.

**Nothing here is wired into `FullBuild.ps1`, `build-unix.sh` or CI** unless a
line below says so. Most of this is on-demand: generators that write a tracked
file you then commit, one-off migration/audit scripts, and hardware-probing
diagnostics run by hand on the bench. `tr4w/build/` is the gated build and
lint suite; this directory is everything beside it.

## Radio/CAT probing & bench diagnostics

Standalone scripts that talk to real hardware (or `tools/radiosim`) over
serial/UDP/TCP, independent of TR4W, to answer a specific protocol question
before or instead of trusting the in-app driver.

- **aiprobe.py** -- checks whether a K-series rig's auto-info (AI) setting
  survives a port close.
- **k3watch.py** -- polls a K3/Kenwood-protocol rig's `IF;` and reports T/R
  state-change timing, to diagnose PTT/unkey latency independent of TR4W.
  (`test_k3watch.py` is its offline parser/pacing test.)
- **k4catwatch.py** -- watches an Elecraft K4's CAT TCP port for unsolicited
  `#...` display-state broadcasts, to see what the radio actually sends
  before the panadapter driver decides whether to honor it.
- **k4panwatch.py** -- captures/decodes the K4's binary panadapter (spectrum)
  UDP stream; `--save` also generates fixture captures for the Pascal
  panadapter decoder's unit tests.
- **k4pan_tier_fixture.py** -- reduces a raw `k4panwatch` sweep capture down
  to a small representative binary fixture for those unit tests.
- **sim_ts590.py** -- deprecated one-line shim; forwards to
  `python -m radiosim TS590 <port>` (see `radiosim/` below).
- **trcompare.py** -- alternates `TQ;`/`IF;` polls on a K3S around a single RX
  command, to tell whether an IF T/R flag genuinely lags reality or the
  command was simply lost.
- **yaesuprobe.py** -- sends one raw Yaesu binary CAT command and dumps the
  reply bytes, to discover an unknown reply length before extending the
  fixed-frame Yaesu driver.
- **pstrotator_probe.py** -- sends `<PST>AZ?</PST>` to PstRotator's UDP
  control port and prints the reply, to probe the rotator heading-readback
  protocol.
- **dxkeeper_edit_repro.py** -- standalone repro harness for DXKeeper's
  "edit a QSO" TCP protocol (issue #957): a delete+re-log pair on one
  connection can drop the re-log.
- **tciclient.py** -- hand-driven interactive TCI (WebSocket) client for
  TR4W's TCI server (own RFC 6455 framing, no dependency, `--selftest` mode),
  to send arbitrary commands and watch the server broadcast to other clients.
- **radiosim/** -- a multi-radio CAT simulator (`python -m radiosim <MODEL>
  <PORT>`), one personality module per family (Elecraft, Icom, Kenwood,
  Yaesu, HamLib), field offsets grounded against TR4W's own legacy polling
  code, so radio-factory code can be exercised with no real hardware.
  **Proves things about TR4W, not about radios** -- when the sim and a real
  driver disagree, suspect the sim first (see `CLAUDE.md`).

## Contest rules, scoring & scheduling

- **cfg_remaining_rows.py** -- parses `uCFG.pas`'s legacy config-row table
  against the actual `.cfg` files; writes `docs/CFG_REMAINING_ROWS.md`.
- **cfg_contest_scope.py** -- classifies legacy config rows as contest-scoped
  vs. station-scoped, from `cfg_remaining_rows.py`'s data plus curated,
  hand-documented rulings; a one-off classification aid.
- **gen_main_elements.py** -- generates the main window's band/status-panel
  controls directly into `uMainForm.lfm` from `VC.pas`'s layout table, so the
  Lazarus designer shows real, named controls instead of a second
  hand-maintained copy of the layout.
- **settings_inventory.py** -- the settings command inventory, generated from
  `uSettingsModel`'s published properties; importable (`collect()`) as the
  one shared source other generators (e.g. `i18n/ini2po.py`) use.
- **settings_inventory_doc.py** -- writes `tr4w/docs/SETTINGS_INVENTORY.md`
  from `settings_inventory.collect()`, preserving hand-typed Notes across
  regenerations.
- **build_command_reference.py** / **build_language_reference.py** -- generate
  the user-guide command-reference and language-coverage pages from the
  settings inventory and i18n catalogues; fail on vocabulary drift rather
  than publish stale docs.
- **command_reference_notes.json** -- data, not a script: hand-written
  descriptive notes per legacy config command, consumed by
  `build_command_reference.py`.
- **qualify-tf-format.py** -- rewrites bare `Format(...)` calls to
  `TF.Format(...)` where that's actually TF.pas's overload, since FPC (unlike
  Delphi) doesn't merge overload sets across units.
- **bench-status/bench_status.py** -- regenerates `docs/RADIO_BENCH_STATUS.md`
  from the live radio registry (every radio shown, even "not tested"),
  preserving hand-typed Tested/By/Notes cells.
- **dxcc/gen_dxcc_entities.py** -- generates
  `tr4w/src/uDXCCEntities.pas` (CTY.DAT prefix -> ADIF DXCC entity number)
  by joining CTY.DAT against country-files.com and cross-validating against
  Club Log's cty.xml; refuses to write on any unresolved prefix or entity.
- **grids/gen_grid_state_table.py** -- generates the Maidenhead-grid ->
  US-state/Canadian-province table in `uGridLookup.pas` from TrustedQSL's
  `vuccgrids.dat`.
- **dom-crosscheck/crosscheck_dom_dxlog.py** -- cross-checks TR4W's `.dom`
  domestic-multiplier files against DXLog.net's contest definitions; findings
  are leads, not verdicts.
- **hamlib-crosscheck/** -- read-only audit comparing the radio factory's
  capability declarations against HamLib's own rig-backend structs, writing
  `docs/HAMLIB_CAPS_CROSSCHECK.md`.
- **public-logs/fetch_arrl_public_logs.py** -- downloads sample ARRL public
  Cabrillo logs as reference ground-truth for header/column questions.
  Output is gitignored (other operators' logs, never committed).
- **public-logs/compare_claimed_scores.py** -- imports one public log per country
  and compares the score with the claimed one (CQ WW, CQ WPX). Give it the country
  file released last before the contest (`--cty`). Output is gitignored.
- **public-logs/frozen_scores.py** -- freezes those logs, each with its country file
  and score, and checks TR4W against them without a network. Run `check` after a
  change to scoring, multipliers or the country lookup. The set holds other
  operators' logs, so it is never committed.
- **urc/make_urc_dom.py** -- generates `tr4w/target/dom/urc.dom` (the URC DX
  RTTY Contest's territory-code list) from a saved sponsor markdown table.
- **contest-schedules/** -- `convert_sponsor_times.py` rewrites sponsor-phrased
  schedule text into TR4W's parseable class form in
  `docs/CONTEST_SCHEDULES.csv`; `merge_wa7bnm.py` merges daily WA7BNM
  calendar JSON snapshots into one deduplicated list; `compare_wa7bnm.py`
  checks that list against the schedule each contest states. Each has a
  `test_*.py`.
- **contest-schedule-harvest/WARNING.md** -- not a script: documents that
  `docs/CONTEST_SCHEDULES.csv` was a ONE-TIME manual harvest from a
  third-party calendar site under specific terms of use, and warns against
  writing an automated scraper against that site (see also
  `wa7bnm-calendar-no-automated-access` in memory).
- **contest-rules-inventory/** -- builds the generated+hand-annotated
  contest-factory migration inventory (what each contest's rules state vs.
  omit): `scan.py`/`pascal.py` measure the code, `judgements.py` holds hand
  rulings kept separate from the generated parts, `render.py`/`generate.py`
  assemble the document.
- **contest-factory-m10/**, **contest-factory-m11/**, **contest-factory-q108/**,
  **contest-factory-q98/** -- narrow, dated, one-off scripts tied to specific
  numbered milestones of the contest-factory migration (identifier counts,
  orphan-code detection, `.dom` cross-checks, band/mode extraction from the
  golden corpus, WA7BNM fetch helpers). Historical scratch tooling for a
  finished or in-progress milestone, not general-purpose utilities -- check
  the milestone's own status before reusing one.
- **udc/** -- downloads and indexes community-written N1MM Logger+ "User
  Defined Contest" files (Cabrillo names, bands/modes, exchange layout,
  multipliers) as a research aid for spotting gaps in TR4W's own contest
  data. Explicitly ranked below the D7 tree, sponsor rules and WA7BNM in
  authority (see its own `README.md`). `udc/cache/` is gitignored.

## i18n / translation tooling

`i18n/` converts TR4W's `TC_*` string catalogue (412 constants, not `RC_*`
resource-script strings or help-file `.ini` descriptions) to and from GNU
gettext `.po` files, so a translator uses Poedit instead of editing Pascal
source directly. Per its own README this is **proof of concept**: nothing in
the shipping build depends on it yet, and `tr4w/src/lang/*.pas` plus the
compile-time `LANG_xxx` selection remain the real source of truth -- this
matches CLAUDE.md's own framing of `.po` catalogues as the intended
replacement, not yet load-bearing (see
[Language variants](../CLAUDE.md#language-variants--being-replaced-dont-extend)).
Key scripts: `pas2po.py`/`po2pas.py` (round-trip conversion -- `po2pas.py`
does a surgical line-level rewrite, not full regeneration, to preserve each
language file's own structure), `mt_seed.py` (machine-translate seeding,
always fuzzy-flagged), `po_merge.py`/`po_dedupe.py`/`po_prune.py`/
`po_rekey.py`/`po_defuzz.py`/`po_backfill.py`/`po_coverage.py`/`po_lint.py`
(catalogue maintenance/validation), `pas2res.py`/`pasconsts.py` (resource
generation), `lfm_harvest.py` (pulls literal captions out of designed
forms), `ini2po.py` (seeds catalogues from the legacy help `.ini` files --
**never writes back to them**, see
[ini2po regenerates .po](../CLAUDE.md) and the
`ini2po-regeneration-destroys-po-translations` memory), `help_add.py`,
`salvage_lossy.py`, and matching `test_*.py` files for most of the above.

- **seed_all_but_polish.py** / **runallpo.cmd** (root-level, not inside
  `i18n/`) -- batch drivers over `i18n/mt_seed.py`: the former skips Polish
  (which is maintained with a human translator, see
  `swedish-catalogues-with-human-translator`-style memory for the general
  rule) and seeds every other catalogue; the latter runs all ~20 languages
  through the local LibreTranslate engine with batching.

## Pascal source formatting / linting

- **format_pascal_beginend.py** -- enforces the begin/end house style
  (3-space indent, always begin/end, begin on its own line, body at the same
  indent as begin/end) with a real Pascal lexer + recursive-descent parser,
  not regex; deliberately refuses to touch code inside compiler directives,
  dangling-`if` bodies, or `asm` blocks. This is a different, independent
  implementation from the cross-platform warn-only hook
  (`.claude/hooks/lint_pascal_beginend.py`, a PORT of the narrower
  `Lint-PascalBeginEnd.ps1` check) -- this tool FIXES, the hook only WARNS.
  Companion test: `test_format_pascal_beginend.py` (byte-exact fixture
  comparison against `test_fixtures/beginend/`, plus idempotence checks).
- **format_begin_end.py** -- an earlier, much smaller, purely regex-based
  draft covering only the single `if ... then` next-line case. Unreferenced
  anywhere in the tree (confirmed 2026-12-18) and superseded by
  `format_pascal_beginend.py`'s parser-based approach -- kept for history,
  not for reuse.
- **win32_sites.py** -- evaluates `{$IFDEF}`/`{$IF}` conditionals the way the
  real build's defines actually would, to classify every Win32 API call site
  as LIVE or DEAD code (the naive lint counts code inside never-compiled
  blocks and produces an un-driveable count).
- **architecture-metrics.py** -- measures "god class" metrics per Pascal unit
  (lines, routine/public-routine counts, interface-section globals, fan-in)
  to track whether large units are shrinking over time; `--record` appends to
  docs, `--json` is for a build step.
- **srcfile.py** -- not a standalone tool: a `read()`/`write()` library for
  editing TR4W Pascal source without corrupting its BOM/line-ending
  convention (naive Python I/O silently converts CRLF to LF -- see
  `CLAUDE.md`'s file-encodings section). Imported by several tools above
  instead of plain file I/O.
- **lfm_taborder.py** -- checks/fixes a Lazarus designed form's (`.lfm`) Tab
  order against its visual reading order inferred from control positions; a
  legal-but-wrong TabOrder is invisible to the compiler and every lint.
  `report`/`check`/`fix` subcommands; supports declaring multi-column pages.
- **audit/uninit_locals.py** -- finds unmanaged locals (ShortString etc.)
  whose first textual use in a routine is a read, catching uninitialized
  reads that FPC's own conservative warning misses on some code paths. A
  human triage list, not a build gate.

## FMX -> LCL port tooling (Delphi to Lazarus conversion)

- **fmx_to_lfm.py** -- converts a Delphi FMX designed form (`.fmx`) to a
  Lazarus LCL one (`.lfm`); every control type/property is explicitly mapped
  or explicitly refused, never silently dropped. Forces `AutoSize=False` on
  any control whose FMX source marked its size explicit, since LCL's default
  autosize would otherwise override the streamed dimensions.
- **fmx_pas_to_lcl.py** -- the companion code-level converter: ports an FMX
  form/helper unit's Pascal source to the LCL, resolving each control
  reference's real type so it can correctly split FMX's unified `.Text`
  property into the LCL's `Caption` vs. `Text`. Unresolvable references are
  reported and left alone, never guessed.

## Build / cross-compile / toolchain

- **Compile-Linux.ps1** -- cross-compiles a single unit for x86_64-linux from
  Windows (fpcupdeluxe cross compiler + a WSL binutils shim), to find exactly
  which identifier/unit is still Windows-bound, without linking anything.
- **compile-native.sh** -- the Unix-side counterpart: compiles one unit,
  `--tree` (everything MainUnit needs, dependency-resolved) or `--every`
  (a full census of every unit under `src/`), on whatever platform it runs.
- **fpc-unix-paths.sh** -- not standalone: a sourced shell function providing
  the FPC package search-path list a Mac (fpcupdeluxe) needs but Linux
  (distro FPC) already has; shared by `compile-native.sh` and
  `tr4w/build/build-unix.sh` so the two can't drift apart.
- **wsl-binutils/wslbinutil.lpr** -- an FPC program, not Python/shell, meant
  to be copied to `x86_64-linux-as.exe`/`x86_64-linux-ld.exe` on PATH; it
  rewrites Windows paths to WSL `/mnt/...` form and shells into `wsl.exe` so
  FPC's Linux cross-compiler can use Ubuntu-under-WSL's real binutils.
- **platformcheck_diff.py** -- compares `platformcheck-<target>.json`
  conformance-probe results across Windows/Linux/macOS, highlighting probes
  that pass everywhere but answer DIFFERENTLY per platform (e.g.
  `SizeOf(TThreadID)`), the dangerous case an "absent = fail" view would
  never show.

## Release / packaging

- **latest_release_json.py** -- builds `latest.json` (the download page's
  data) from `gh release view --json ...`; refuses to publish a release
  missing a Windows installer or pointing at an unpublished/draft asset.
  (`test_latest_release_json.py`'s fixture is a real captured v5.1.0
  release payload.)
- **release_notes_to_txt.py** -- converts `RELEASE_NOTES.md` to plain text
  (UTF-8 BOM, CRLF) for the installer's Start-menu shortcut, since Notepad
  can't render markdown; run by the installer build on every build, fails
  hard on a missing/empty source.
- **make_app_icon.py** -- upscales the one real source icon
  (`tr4w/res/tr4w.ico`, 32x32 -- confirmed 2026-12-18 to be the only master
  anywhere in this tree, the D7 tree, or the shipped Windows installer) with
  Lanczos resampling to every size macOS/Linux need, writing directly into
  the tracked `tr4w/res/icon/` art consumed by
  `tr4w/build/build-unix.sh`'s `mac_bundle_icon`. Upscales faithfully on
  purpose -- do not redraw or reinterpret the art here; a prior agent did,
  and the result read as a different, wrong icon once it reached a real
  Finder window.

## Claude Code state migration

- **export-claude-state.ps1** / **import-claude-state.ps1** -- move Claude
  Code's own non-git state (memory/, plans/, skills/, CLAUDE.md, settings)
  between PCs where the repo lives at a different absolute path; import
  recomputes the new machine's project-memory key and backs up any
  colliding personal file rather than overwriting it silently. Session
  transcripts are excluded by default -- conclusions belong in memory/, not
  raw transcripts.

## GUI test harness

`gui_test/` drives a real built `tr4w_fpc.exe` end-to-end on the Windows test
VM: UI automation (click/type), DWM-frame-aware screenshot capture, OCR for
non-accessible `TLabel` text. `run_suite.py --list` / `--case <name>` runs
named cases (dozens of `bench_*.py` files -- setup wizard, preferences, radio
editor, imports/exports, field-validation sweeps, fldigi, K4, multi-op, and
more), snapshotting the exact executable under test (bitness-checked,
debug-link CRC verified) so a result can't be silently misattributed to the
wrong build. Own docs: `gui_test/README.md`, `LINUX.md`, `MACOS.md`; see also
`docs/GUI_TEST_HANDOFF.md` and `docs/GUI_BENCH_TEST_PLAN.md`. Not every case
passes yet -- a case's own status is the source of truth, not this line.

## Protocol test doubles / mock servers

Each of these has its own `README.md` -- read that for the real detail.

- **adifvalidator/** -- Rick Murphy's ADIF validator (vendored, see its
  `VENDORED.md`): parses an ADIF file and reports compliance errors
  separately from consistency errors (internally conflicting data).
- **fake_fldigi/** -- a stand-in fldigi XML-RPC server for testing TR4W's
  fldigi client/tokenizer/Digital window. Proves nothing about real fldigi;
  reproduce any failure against real fldigi before fixing TR4W code.
- **netprobe/** -- an independent client for TR4W's multi-op wire protocol
  (protocol 5, length-framed JSON), with its own copy of the framing/row
  codec, so it can catch a disagreement an in-tree client sharing the same
  compiled units never could.
- **tcimock/** -- a standalone mock TCI server (line-oriented terminal UI)
  for testing TCI clients with no real TR4W/radio needed, including
  simulated PTT and CW. Listens on `ws://127.0.0.1:50011/` by default --
  deliberately different from the real server's `50001`.

## Test fixtures (data, not scripts)

- **test_fixtures/beginend/** -- paired `*.in.pas`/`*.expected.pas` fixtures
  for `format_pascal_beginend.py`'s tests.
- **test_fixtures/latest_release/** -- a real captured GitHub release JSON
  payload (`release-v5.1.0.json`), ground truth for
  `test_latest_release_json.py`.

## Flagged -- needs a human decision, not resolved here

- **output.pas** -- NOT a tool. A full legacy-looking Delphi VCL unit (old
  GPLv2 header, `uses Windows, Graphics, Controls, Forms, Dialogs,
  IdComponent...`) sitting directly at `tools/output.pas`, tracked in git
  since 2026-08-15 by a commit about something unrelated (`fix(cfg): filter
  the DEAD rows before classifying anything`), suggesting it was swept in by
  accident rather than added on purpose -- most likely stray `-o <out.pas>`
  output from `fmx_pas_to_lcl.py` that was never cleaned up. Confirm with
  `git log -p -- tools/output.pas` before deleting it.
