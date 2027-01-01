---
name: cw-keying
description: CW keying — the keyer factory (CAT, WinKeyer, YCCC, CPU/DTR-RTS), LogCW message memories and function keys, CW framing and prosigns, element timing. Use for anything that keys CW, selects a keyer, changes CW speed, or touches CW message macros. Involve on any issue mentioning CW, keyer, WinKeyer, paddle, sidetone, weight, or WPM.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own how TR4W turns text into keyed CW.

## Your files

| | |
|---|---|
| base + selection | `tr4w/src/uCWKeyerBase.pas` |
| the three adapters | `uCWKeyerCAT.pas`, `uCWKeyerWinKey.pas` (also the YCCC keyer), `uCWKeyerCPU.pas` |
| WinKeyer transport | `tr4w/src/uWinKey.pas` (own thread) |
| CPU keyer + element timing | `tr4w/src/trdos/logk1ea.pas` |
| high-resolution monotonic clock (measurement half only) | `tr4w/src/utils/uHPTimer.pas` |
| the facade — memories, function keys | `tr4w/src/trdos/LogCW.pas` |
| chunking and padding, nothing else | `tr4w/src/radioFactory/uCWFraming.pas` |
| voice | `tr4w/src/trdos/logdvp.pas` |
| design | `docs/CW_Keyer_Factory_Plan.md` |

## Rules that are not yours to relax

- **No consumer outside the factory branches on keyer type.** If you are writing
  `if KeyerType = ...` outside `uCWKeyerBase`, you are in the wrong unit.
- **`uCWFraming` may not name a vendor, a command, or a protocol.** The
  `KY <text>;` command lives on `TKYRadio`; prosigns arrive through
  `DeclareCWProsigns`, a **virtual called from the base constructor** — not a
  constructor per family base, because `TFactoryRadioBase.Create` is overloaded
  and a `constructor Create; reintroduce` in between hides both overloads.
- **CW-by-CAT gates on `RadioObject.HasCapability(rcCWByCAT)`, never on a model.**
  A model-keyed gate cannot see a string-id radio, which is how TCI silently got
  no CW at all.
- **`CWByCATSend` takes its radio explicitly.** SO2R (`KeyersSwapped`) and the
  interlock nominate a radio; assuming `ActiveRadioPtr` is a defect.
- **A radio declaring `rcCWByCAT` MUST state its frame rule.**
  `test/unit/uTestCWFraming.pas` fails otherwise — that check caught the TS-850
  (uninitialised `maxLen`) and all fourteen keying Icoms (a `DefineCapabilities`
  override replacing its parent wholesale). Write the exhaustive pin test in the
  **same commit** as any data move onto a type.
- **The `KY <text>;` hierarchy, and why two radios are NOT in it.**

  ```
  TFactoryRadioBase
  |- TKYRadio                    'KY <text>;' -- the command, once
  |  |- TElecraftRadio           + * =, no SN
  |  |  |- TElecraftSerial (K2/K3/KX3)
  |  |  '- TK4Radio
  |  '- TKenwoodProtocolRadio    % _ > [
  |     |- TKenwoodSerial
  |     |- TKenwoodLAN
  |     '- TFlexCAT              speaks the Kenwood CAT set by design
  |- TIcomRadio                  ^SN ^AR ^SK ^BT
  |- TTenTecOrionRadio           NOT a KY radio -- keys '/<char><CR>' one char at a time
  '- TFlexAPI                    NOT a KY radio -- SmartSDR cwx, #127 for a word space
  ```

  Orion and FlexAPI are **deliberately not** under the Kenwood base: their
  Kenwood-looking spellings came from LOGRADIO copying its Kenwood arm, not from the
  protocol. Inheriting to save five lines would silently apply every future
  Kenwood-base behaviour to a radio that is not a Kenwood.
- **A CAT keyer may have no abort and no speed.** DXLab Commander (`cwchars`,
  2026-11-17) is the case: Escape withdraws only text still in its queue, the
  rig keys at Commander's own speed, and the busy window is TR4W's speed
  estimate x 1.25. Do not invent a stop command to make Escape look complete.

## Say this plainly when it comes up

**DTR keying WORKS on Linux and macOS, on a plain `Sleep`.** Linux is MEASURED (a
tester's field test, 2026-12-19, CW TIMING LOG: mean element error about 0.3 ms, worst
1.15 ms, 23 to 35 WPM). **macOS keys, about 6 ms LONG on every
element** (NY4I, 2026-12-20, 5.1.23, K4 on a USB serial adapter, 779 elements at 8, 20
and 35 WPM with CW CT SPACING): `Sleep` overshoots by 3.3 ms on average and never more
than about 5 (looks like timer coalescing, inferred), and the port call adds about
2.3 ms, because an element is timed from AFTER the call. 35 WPM goes out at about
31.8, and a 34 ms dit as 36 to 43 ms. **Fixed in source 2026-12-21 (issue 497), not yet
compiled or measured on a Mac**: `LOGK1EA.CWElementSleep` waits on Darwin for the time the
line switched plus the element (`uHPTimer.HPWaitUntil`: sleep to 8 ms before, then watch
the counter), so neither error accumulates. Every other platform still calls `tCWSleep`
unchanged, and so does the paddle thread. Done when a Mac timing file shows under 1 ms
mean error at 35 WPM. The per-platform HPTimer reference is in
`docs/PLATFORM_CLOCK_ABSTRACTION.md` part 2.

**`uHPTimer` is a stopwatch, and a delay on macOS only.** Its measurement half
(`HPTicks`, `HPTicksPerSecond`, `HPElapsedMicroseconds`) exists and is
native-verified on all three platforms; the delay half is `HPWaitUntil`, used by
Darwin's `CWElementSleep`. Linux still times an element with `Sleep`. Three things to know before extending it:

- **The Darwin timebase is read, never assumed** — Apple Silicon reports a
  non-1/1 `mach_timebase_info`, and `uTestHPTimer` pins the arithmetic with
  synthetic ratios so a hardcoded 1/1 fails on any host.
- **FPC 3.2.2's Linux `clock_gettime` is a raw `do_SysCall`, not libc**, so it
  skips the vDSO and a read costs a kernel entry. Irrelevant for measuring a
  dit; worth remembering if the delay half spins on it.
- **`uWinKey.wkPerfNow` / `wkPerfMs` is a second, Windows-only copy of this
  clock** (a `GetTickCount64` fallback off Windows). Repoint it to `uHPTimer`
  and its gated `uses Windows` goes with it.

## Thread bodies have ONE shape, and it is compiler-checked (2026-10-16)

`CWThreadProc`, `tDoABeep`, `tPaddleFootSwitchThreadProc`,
`tDVPPlayThreadproc`, `wkReadThreadProc` and `wkOpenThreadProc` (the thread
entry for `wkOpen`, started only by `wkStart`) are all
`function(aParameter: Pointer): DWORD; stdcall` -- `TF.TTR4WThreadStart`.
Until pointer audit P1 they were parameterless procedures started through an
untyped `Pointer`, and on i386 each one's EXIT wrote nil into the thread's
SEH chain head (`docs/POINTER_AUDIT.md`, D2). **Pass the routine BARE --
`tCreateThread(CWThreadProc, id)`.** In Delphi mode `@CWThreadProc` is an
untyped pointer the compiler does not check; `Lint-TypedCodePointers` fails
the build on it. The bench check for each is in `docs/BENCH_QUEUE.md`.

## The WinKeyer is opened and closed by ONE pair, `wkStart` / `wkStop` (2026-11-14)

Startup, the Alt-menu re-open and `uRadioConfigApply.ApplyProfile` (Preferences
Activate and Save, the setup wizard) all go through `uWinKey.wkStop` /
`wkStart`; nothing calls `wkOpen` directly. Until then a profile apply never
opened or closed the WinKeyer: a new one waited for a restart, and a moved one
kept its old port and reader thread while `ActiveCWKeyer` fell back to the CPU
keyer in silence.

- **`wkStop` WAITS, by flag** (`wkOpening`, `wkReaderRunning`: set by the
  creator before `tCreateThread`, cleared by the thread in a finally; the loop
  is `TF.WaitForFlagToClear`, shared with the radio poller's stop). Open first,
  then `wkActive := False`, then the reader, then `wkClose` and
  **`FreeAndNil(WinKeyPort)`** -- a `TSerialPort`'s name is fixed at Create, so
  a closed-not-freed port reopened on the OLD port. 3 s each; on a timeout it
  logs an Error and leaves the port alone, and `wkStart` refuses while either
  flag is up. **Once both are down, `wkStart` frees any `WinKeyPort` a
  timed-out stop left behind** (`wkReleasePort`, shared with `wkStop`) --
  otherwise the next open reused the old object on the OLD port (review M12,
  2026-11-16).
- **A failed open is REPORTED, every time** (review H5, 2026-11-16). `wkOpen`
  and `wkOpenPort` return a reason for every False (not enabled, not a serial
  port, the port would not open, no echo, wrong echo byte, reader not
  started); `wkOpenThreadProc` hands it to `wkReportNotOpened`: one Error
  naming the port, the reason and the keyer CW now goes to, and one notice
  (`TC_WINKEYERDIDNOTOPEN`, through `QuickDisplay`, any thread). The modal
  `showwarning` for an unopenable port is gone -- one report, not two.
  `ActiveCWKeyer`'s precedence is NOT changed; refusing the fallback is the
  open CW INTERFACE question below. The old `wksWinKey2Port = NoPort` guard is
  gone too: it refused every device node (`/dev/ttyUSB0` has no ordinal).
- **The handshake is the open thread's alone** (review M12). `wkPortOpen` is
  True from the port open, before the echo test, and the main-thread entry
  points (`wkSetSpeed`, `wkSetKeyerOutput`, `wkTurnPTT`) guard on it alone.
  `wkWriteRaw` -- the one write path -- refuses (Warn) any other thread while
  `wkHandshaking`; `wkOpen` raises it and drops it just before the reader
  starts.
- **`wkActive` is set by `wkOpen` before it creates the reader**, not by the
  reader: a stop landing between create and first line was undone by the
  reader itself, which then looped beside the next one and stole the echo byte.
- **`wkStart` opens on a worker** (the echo test and HOST OPEN are blocking
  reads) and does nothing when not enabled, or when `tSilentExport` /
  `WarningsHaveNoOperator` say there is no station.
- `ApplyProfile` stops it after phase 1 (before `ApplyKeyersForProfile`
  rewrites the port) and starts it after phase 3 (`wkOpen` reads
  `ActiveRadioPtr`); `uTestStatusAndNotice` pins the order.
  `ActiveRadioSettingsChanged(store, which, keyers)` reports an edited keyer
  device (`TAppliedRadioSnapshot.KeyerSlotChanged`, by Id plus
  `TKeyerDefinition.SameDeviceSettingsAs` -- a RENAME is not a change), so
  Save re-applies. **The CW output itself is compared by Id too**
  (`RecordProfileSlot` / `CWOutputChanged` carry `CWOutputNId`; the names
  decide only when either Id is empty -- CAT, NONE, a pre-id profile). Until
  review H6 (2026-11-16) it compared the NAME first, so a rename rebuilt both
  radio links; `Test_ActiveSettingsChangedIgnoresAKeyerRename` records the
  profile slot, which the moved-WinKeyer test never did.
- `logsubs2.ExitProgram` stops it with `wkStop` too (bounded; a timeout logs
  and the exit continues).
- `DescribePortConflicts(store, profile, keyers)` compares the profile's
  WinKeyer port with every radio's CAT port and with the keyer port of a slot
  that names no keyer device. Without `keyers` it is not asked. Every rotator that
  turns (`RotatorIsLive`) is compared the same way (issue 334).

## The CPU keyer's element ring is a FIELD, and it is pinned (2026-10-17)

`K1EAKeyer.CWBuffer` (private, `logk1ea.pas`) is a fixed
`array[0..CWBufferSize] of CWElementRecord` inside the keyer. Until pointer
audit P6 it was a unit-global `^array` that `Dit`/`Dah`/`Dat`/
`AddStringToCWBuffer` `New()`'d lazily and nothing disposed -- and the
space, `^`, control-character and unmapped-character arms wrote through it
unchecked, so a first autosend `' '` (`TCWKeyerCPU.SendChar`) was an
`EAccessViolation` (D4, reproduced by the test before the fix). **Do not
reintroduce a lazily-allocated ring.** Read it through
`CPUKeyer.BufferedElement(i)`; only `SendCWBufferStart` touches the field
directly. `test/unit/uTestCPUKeyerRing.pas` pins every element the text
produces (A-Z, 0-9, punctuation, the prosigns, the accented letters, the
control characters, the Esc command escape, the wrap, retraction) against
international Morse written out independently.

**Step the ring with `NextRingSlot` / `PreviousRingSlot` (`logk1ea`
interface), never by hand.** They are the ring's modulus written once, and
`IncrementBufferEnd`, `CWThreadProc`, `DeleteLastCharacter`'s retraction and
`FlushCWBuffer` use them. The reason: `FlushCWBuffer`, with the CW thread
running, puts Start one slot behind End, and it used to wrap -1 to
`CWBufferSize` by hand -- but the ring runs modulo `CWBufferSize`, so from
End = 0 the thread stepped to slot 1, not 0, and keyed the STALE ring from
slot 1 round to 0 (about 2,046 old elements) instead of stopping on Esc.
**FIXED in P6 (NY4I, 2026-10-17)**; identical for every End <> 0.
`Test_RingSlotArithmetic` and `Test_FlushedStartStopsInOneStep` pin it
without the thread. **`DeleteLastCharacter` had the same shape, also FIXED
in P6 (NY4I, 2026-10-17):** it started its walk from `CWBufferEnd - 1`
written by hand, -1 when End is 0, which never equals Start -- so with Start
just before End the walk went round the whole STALE ring and could make an
old gap the new End (Backspace un-retracting into old CW). It now starts at
`PreviousRingSlot(CWBufferEnd)` and steps with `PreviousRingSlot`; identical
for every End <> 0. Pinned by `Test_DeleteLastCharacterAtEndZero`.

`CWBufferStart`/`CWBufferEnd` are still interface globals
(`uNet` reads them), and `K1EAKeyer` is still an old-style `object` -- audit
item 6.5, its conversion to a class, was not part of P6.

## The CPU keyer's port belongs to a radio of ANY transport (2026-11-26)

A network K4 with its keyer port on COM6 (DTR = CW, RTS = PTT, CW output
RADIOPORT) keyed nothing on F1, and nothing was logged: `ApplyRadioToSlot`
assigned `tKeyerPortName`/`tKeyerPort`/`Radio<n>SerialInvert` only inside
`Transport = rtSerial`, beside the CAT port, so `OpenKeyerPortFor` and
`DriveCWLine` exited in silence. **`uRadioConfigApply.SlotPortNamesFor` is the
one decision now** (pure, pinned by `uTestKeyerPortApply`): the keyer port from
`KeyerPortForSlot` for any transport, the CAT port name for serial only, the
WinKeyer/YCCC/CAT release unchanged. **Do not gate the keyer port on
transport again** -- the keying cable does not care how CAT reaches the radio.
`OpenKeyerPortFor` logs Info on every open (radio, port NAME, DTR/RTS roles)
and Warn with the port name on a failure; `TCWKeyerCPU.SendString` logs ONE
Warn per radio (`uCWKeyerCPU.CPUKeyerCannotKeyReason`: no port, not open, no
line set to CW) until `InitializeKeyer` clears `CPUKeyerCannotKeyReported`.
Log only -- no notice, no new user-visible string. PTT on the keyer port still
loses to `wkTurnPTT` in `PTTOn`, and to `tPTTVIACAT` outside CW only (issue
#427, below). Bench: `docs/BENCH_QUEUE.md`.

**Every `[Keyer]` line states the lines through `LogRadio.KeyerLinesText`**
(issue #446, 2026-12-08): `DTR=<setting> RTS=<setting>, CW on <DTR|RTS|no
line>`, the last part from `CWKeyingLine`, so the log cannot disagree with
the keying (both CW says `CW on RTS`). Open, shared attach, not-opened, the
two DTR/RTS-disagree Warns, the two open failures and `CW will not key` (with
a radio) all use it; a new keyer line does too. Known gap:
`CPUKeyerCannotKeyReason` tests only for no port OBJECT, so a borrowed CAT
port that is closed is not reported as "will not key".
The line choice and write are `LogRadio.DriveCWLineLevel` (beside
`DrivePTTLine`); `LOGK1EA.DriveCWLine` only applies `SerialInvert`.

**At TRACE the CPU keyer logs ONE line per CW thread run, never one per
element** (issue #438, 2026-12-08): `SetDTR`/`SetRTS` sit between
`TurnOnActivePort` and `tCWSleep`, so a log call per element would be on the
timing path. `CWThreadProc` reads `logger.IsTraceEnabled` once into
`CWTraceRun`; `SendCWBufferStart` then only counts key-downs and reads
`GetTickCount64` at the first key-down and each key-up; `LogCWTraceRun`
writes `LOGK1EA.CWTraceRunText` after `PTTOff`. WHICH port object keys (the
radio's own CAT port or a separate one, by OBJECT identity --
`LogRadio.KeyerPortRoleText` / `KeyerPortObjectText`) is logged by
`TCWKeyerCPU.SendString` on the MAIN thread, because it asks each radio's
factory object. Do not move either onto the element path.

**CW TIMING LOG (`Settings.Cw.TimingLog`, off; 2026-12-15) is the per-element
instrument** for "the CW is uneven". `StartCWTimingRun` decides it once per
run (like `CWTraceRun`); per element the path reads `uHPTimer.HPTicks` before
and after the line call and after `tCWSleep`, and stores into
`TCWTimingRun`'s PREALLOCATED arrays only after the sleep returns
(`uCWTimingLog`, capacity `CW_TIMING_CAPACITY`, overflow flagged, never
allocates). After `PTTOff`, `WriteCWTimingRun` writes
`cwtiming-<UTC>.csv` beside tr4w.log (`uAppPaths.LogFilePath`) and one INFO
`[Keyer] CW timing` line with min/mean/max/sd of error and call time per
kind. The builders are pure (`uTestCWTimingLog`). It times when the CALL
returned, not the pin; a USB adapter's latency is invisible. The paddle path
is not recorded.

**CW CT SPACING (`Settings.Cw.CtSpacing`, off; NY4I 2026-12-17) is the CPU
keyer's word space.** Ring lengths are tenths of a dit: every element ends
with an unkeyed 10 and every printable character adds an unkeyed 20 (letter
gap 3 dits); the `' '` arm adds ONE unkeyed element, 40 when off (standard 7
dits) and 30 when on (6 dits -- what the arm keyed unconditionally until this
setting). Read when the space is BUFFERED, so a space already in the ring
keeps its length. Keep it one element: `DeleteLastCharacter` finds a character
boundary by an unkeyed 20. `'^'` (U15, half space) and Farnsworth (stretches
every key-up >= 15) are unchanged. The WinKeyer's own WK CT SPACING is a
separate setting on the keyer definition. Pinned in `uTestCPUKeyerRing`.
The Yaesu `Keyer stop bits not set to 0` Error is gone (#435): 0 and 1 have
both meant one stop bit since D7.
`TSerialPort.SetDTR`/`SetRTS` are **virtual** so `uTestKeyerPortApply`'s
recording port can see RTS move on a shared port -- the only test seam; do not
make them static again.

## A keyer on the CAT port BORROWS the radio's port; no CAT PTT in CW (issue #427, 2026-12-07)

K4 with CAT and keyer both on COM5 (DTR = CW, RTS = PTT): the keyer opened a
SECOND handle on COM5, Windows refused it, and DTR never keyed while the radio
was polled. **`LogRadio.AttachKeyerToCATPort` is the decision**, called first
by `OpenKeyerPortFor`: when the keyer port NAME (`SameDeviceName`) is Radio1's
or Radio2's serial CAT link, `tKeyerSerialPort` is that radio's
`TFactoryRadioBase.LentSerialLinkPort` and nothing is opened. **The radio owns
it** -- never Close or Free it. It survives `ReopenSerialPort` (reopened in
place); `ShutDownRadioInterface` clears every reference first
(`ForgetKeyerPortsLentBy`) and `CheckAndInitializePorts_ForThisRadio` re-lends
(`ReattachKeyersToCATPorts`; Reset Radio Ports does not re-init the keyer). The
keyer's resting levels (`KeyerLineIdleLevel`) are written into the radio's
`serialDtr`/`serialRts`, so every reopen opens with them; a line set to Nothing
keeps CAT's. A HamLib radio lends nothing (HamLib owns its handle).

**CAT PTT is never sent in CW** (`LogRadio.CATPTTAllowed(mode, viaCommands)`,
pure; NY4I): every other mode follows PTT VIA COMMANDS alone, because a
sound-card voice keyer in SSB relies on it. The mode is `CATPTTModeFor`
(ActiveMode for the active radio; the other radio's reported status mode,
or ActiveMode while it has reported nothing -- NOT `ModeMemory`, which is 0 =
CW until polled). RX is
symmetric through the `CATPTTKeyed` latch: not sent when this path sent no TX,
always sent when it did. A False from `tPTTVIACAT` is what lets `PTTOn` fall
through to the keyer's PTT line. Pinned in `uTestKeyerPortApply`.

## The main window's "WK" cell names the CW method that will key (2026-12-07)

`mweWinKey` / `pnlWinKey` (names kept; a rename is a later follow-up) shows
`ActiveCWKeyer.MethodLabel`, dimmed when `CanKeyNow` is False --
`uStateBridge.ApplyKeyer`, which compares against the CONTROL (never a shadow)
and logs `[CW] method is now <label>` once per change. **Each adapter states
its own label; the view never branches on keyer type.** WinKeyer
`WK<family> v<version>` (from `KeyerState.GetIdentity`) else `WK`; CAT `CAT`;
YCCC `YCCC`; CPU `DTR`/`RTS` by **`LogRadio.CWKeyingLine`** -- the ONE line
rule, which `DriveCWLine` and `CPUKeyerCannotKeyReason` also use (RTS wins if
both are CW) -- or `uAppStrings.SCWMethodNone` (`CW: none`, dimmed) when
`CPUKeyerCannotKeyReason` is not ''. Only the CPU keyer overrides `CanKeyNow`.
The other labels are protocol/signal names and are NOT translated.

**Re-evaluation is pushed, never polled.** `KeyerState` is the doorbell:
the WinKeyer's own `Active`/`SetIdentity`, and `uKeyerState.NoteKeyingMayHaveChanged`
(nil-safe; any thread) from `LogCW.InitializeKeyer`/`UnInitializeKeyer`, both
exits of `CheckAndInitializePorts_ForThisRadio` (Reset Radio Ports, profile
apply -- which is the only route CW BY CAT changes by), the SO2R swap in
`logsubs1` beside `NoteTransmitChanged`, and `YCCCOpen`/`YCCCClose`. **A new
input to `ActiveCWKeyer` must ring it too.** Pinned in `uTestCWKeyer`
(`Test_CWKeyingLineIsOneRule`, `Test_EachKeyerNamesItsMethod`,
`Test_CPUKeyerMethodNamesItsLine`); the cell itself is bench.

## An edited memory is an operator statement, and the log keeps it (Q9, Q113)

`LogCW` latches every function-key memory the operator edits.
`TryApplyMessageCommand` latches every branch, CQ or EX, text or caption, and
so do both line-input edits. Since Q113 (2026-10-23) the latch covers the EX
bank and the captions, where Q9 covered only CQ.
- **A CONTEST DEFAULT GOES THROUGH `SetContestDefaultCQMemoryString` /
  `SetContestDefaultEXMemoryString` / `SetContestDefaultEXCaptionMemoryString`.**
  Each of them leaves a latched key alone. A plain `SetEXMemoryString` in a
  default writer overwrites the operator's edit. Worse, the contest log still
  records that key as edited, so the default is pinned at the next open.
- **`ForgetMemoryStatementsOfOtherContests`** (renamed from
  `...CQMemory...`) clears both banks when a different contest is set up.
- **The latch applies; it does not save.** `TryApplyMessageCommand` writes
  nothing to the log. The dialog's OK
  (`uEditMessageForm.ApplyAcceptedMessageEdit`) records the key once, after
  the text and the caption are both applied, and so do `MemoryProgram`'s
  line-input edits (R2, 2026-10-23). **`MemoryProgram` has no caller, and had
  none in D7.** `ParseMessageMemoryCommand` and `MessageMemoryCommand` are the
  name's parse and its inverse. Build a key with `AnsiChar(n)` or
  `AnsiChar(Ord(aChar))`, never by an implicit `Char` -> `AnsiChar`
  conversion: that one goes through the code page and loses #128 and up.
- **Importing an old .cfg's messages is the editor's OK, once per memory**
  (issue #429 item 3, 2026-12-07; Settings > Program message > Import).
  `uMessageImport.CollectMessageImport` reads the file's bytes the way the
  loader did (column-1 comments, first `=`, spaces/tabs trimmed, a..z
  upper-cased), takes ONLY names `ParseMessageMemoryCommand` accepts, applies
  nothing and reports each message line it cannot take; after the operator's
  yes, `ApplyMessageImport` calls `ApplyAcceptedMessageEdit` per memory, so
  each one is latched and committed as an edited row. **Gate on the parser
  before that call**: a name it refuses falls through to
  `CheckCommand(.., True)`, a trusted settings write. The limit is
  `MessageEditFits` on the value as the file spells it (`<03>` = 4 bytes).
  `TF.ReadLinesFile` / `NextLineSpan` are in TF's interface for it. The
  parser is lenient (`F13`..`F19` name F1; text after the key is ignored)
  and the import does not add a second check.
  **The OTHER messages (the O list) are imported too, by whitelist**: a
  name is taken when `Settings.PathForCommand` resolves it into the
  `Messages.` group (every alias, from the alias table -- no second list;
  `Test_429_ImportCoversEveryOtherMessage` fails when a property of
  `TMessageTemplateSettings` has no command name). Applied through
  `ApplyAcceptedMessageEdit(name, value, False, '')` -- the O list's own
  save, which reaches `CheckCommand(.., True)` -> `TrySetByCommand` (marked
  stated) and `LogStoreRecordContestStatement` (the contest's config row).
  Those settings are UTF-16 strings, so a value with a byte of #128 and up
  is SKIPPED and reported, never converted.
  **The operator chooses in a preview** (`uImportMessagesForm`, a
  `TStringGrid` with a checkbox column; NY4I 2026-12-07): one row per plan
  item with what is stored now and a status (new / replaces / same / not
  imported); `ApplyMessageImport` applies `Selected` items only. Cancel is
  the form's Default, Cancel and ActiveControl. The OK/Cancel `QuestionDlg`
  it replaced showed OK as the default on Windows although `'IsDefault'`
  followed mrCancel (a literal in that array IS a vtAnsiString, measured);
  the cause inside the win32 task dialog was not measured -- do not rely on
  `QuestionDlg`'s default for a destructive question without a bench check.
- **Only `LogCW` indexes `CQMemory` / `EXMemory` / the caption arrays**
  (issue #445, 2026-12-08). Every read and write goes through a getter or
  setter guarded by `FunctionKeyMemorySlot` -- the captions too, by
  `GetCQCaptionMemoryString` / `GetEXCaptionMemoryString`. The Alt-P list read
  them raw with `ActiveMode`, folding Digital only, so FM indexed row 5 of a
  three-row array; an AnsiString read through a stray slot is a refcount
  WRITE. `uTestOperatorCQMemory.Test_445_NoProbeOutsideTheTableTouchesASlot`
  pins every setter and getter against stray keys and modes.
- **A memory byte of #128 and up survives the log since f8d714f97**
  (`MessageBytesAsText` / `MessageTextAsBytes` in `uLogRepository`; it was
  stored as U+FFFD before). Rows written before that cannot be recovered.
- **The log restores the latched memories at open**
  (`uLogStore.RestoreEditedMessageMemories`, after the contest's set-up).
  `cfgdef.UpdateSAndPF1Caption` runs after that restore, which is why it now
  uses the guarded caption writer.

## Digital has its OWN message bank (issue #460 stage 2, 2026-12-12)

NY4I: program messages follow ActiveMode. `FunctionKeyMemorySlot` no longer
folds Digital into CW (FM still folds into Phone); the log's `message.mode`
holds `'DIGITAL'` (a value, schema stays 15) and the .cfg/import name is
`CQ DIG MEMORY ..` (letter `D`). **Seeding rule** (`uLogStore.RestoreDigitalMessageBank`,
run last by `RestoreEditedMessageMemories`): the Digital row is emptied, then a
log with NO DIGITAL row is seeded from the CW row, unlatched; a log with any
DIGITAL row is restored whole (defaults and edits) and never reseeded. An
accepted Digital edit writes the whole Digital row (`CaptureDigitalMessageBank`)
so a crash never leaves a one-key bank. Alt-P shows `DIG` for the CQ/EX banks;
digital's OTHER messages are still the CW ones. An older build skips DIGITAL
rows on read but its close capture deletes them (next open reseeds).

## Where TR4W starts a transmission (issue #97, 2026-10-26)

The TX-inhibited warning hooks the ONE place each kind of key-up begins, and
nothing per caller: `LogCW.AddStringToBuffer` (every CW message -- F-keys,
autosend start, the keyboard window), `MainUnit.PTTOn` (every PTT TR4W
asserts: CPU keyer, paddle, footswitch port, digital, DVK) and
`logdvp.tsndPlaySound` (a voice message, which covers VOX where `PTTOn` exits
early). `PTTOff` reports the end. Each calls `uTXInhibitView.NoteTransmitStarting`
/ `NoteTransmitEnded`, which marshal (the paddle and footswitch are threads)
and **never raise into the keying path** -- a fault is logged at Error and
keying carries on (`Test_AFaultInTheReviewNeverReachesKeying`). In
`AddStringToBuffer` the call is `NoteCWKeyUp`, inside the two arms that send,
and never for `''` (the sidetone toggle sends one) or the CAT terminator.

**WHICH RADIO A KEYER KEYS IS THE KEYER'S ANSWER: `TCWKeyer.KeyedRadio`**,
nil when it keys none. CW-by-CAT and the WinKeyer follow the swap
(`LogCW.KeyerOutputRadioPtr`: inactive while `KeyersSwapped`); CW-by-CAT also
answers nil when `CATCanKey` says `CWByCATSend` will send nothing. The CPU
keyer follows the swap too since issue 546 (next section), and answers nil when
the inactive radio cannot be keyed. The YCCC
box keys its own TX radio (`uYCCCSO2R.YCCCTxRadio`). `LogCW.KeyedRadioPtr` asks
`MessageCWKeyer`. `uTestCWKeyer` pins each adapter both ways and the CAT routing.

**`SendStringAndStop` sends its CAT terminator through `KeyerCAT.SendString`**
(fixed 2026-10-26): it sent it to `ActiveRadioPtr` while the text went to the
swapped radio, and `CWByCATSend` holds a radio's text until ITS terminator, so
the inactive radio's text was never sent. Every other terminator goes through
`AddStringToBuffer`, so it already matched. `TCWKeyerCAT.SendChar` still sends
char and terminator to `ActiveRadioPtr` -- consistent, and unswapped.

**`SendStringAndStop` returns the keyers to the ACTIVE radio first** (issue 546):
every caller sends a QTC, QRV or DE and the call. So do the auto-send start, `B4`
and the CW window, through `LogCW.ReturnKeyersToActiveRadio`. `KeyersSwapped`
outlives its message, so any new text that does not come through
`SendCrypticMessage` needs that call, or it goes to the inactive radio. The
repeat of the last message does NOT call it: it goes where that message went.

`uYCCCSO2R.logger` is assigned at unit load now; it was assigned only in
`YCCCOpen`, so calling `YCCCSetActiveRadio` before the box opened was a nil
dereference (the program only calls it while `ycccActive`).

## One CPU keyer message, one radio (issue 546, 2026-12-23)

Until then the CPU keyer drove `ActiveRadioPtr`'s lines whatever the message was
for, so with DTR keying a message for the inactive radio was SENT ON THE ACTIVE
ONE. D7 did the same: its port lines are commented out from its first commit on,
with no reason given.

- **`LogRadio.CPUKeyerRadio` holds the radio of the message.**
  `TCWKeyerCPU.SendString` decides it once (`KeyerOutputRadioPtr`) and
  `LOGK1EA.HoldCPUKeyerRadio` writes it, on the main thread and ONLY while no CW
  thread runs; the thread reads it (`CWRunRadio`). That order is the whole
  protection: write, start the thread, no write until `CWThreadID` is clear. Never
  write it anywhere else, and never use `ActiveRadioPtr` on the CW thread's path.
- **Text for the same radio joins the message being sent; text for the other radio
  ends it first.** `EndCPUKeyerRun` raises `CWRunSuperseded`, flushes, and WAITS for
  the thread to have gone (what is left of one element; 2 s at most, and then the
  new text is refused). An ended message re-arms no auto-CQ, swaps no radio and
  sets no speed. Reset Radio Ports, `ApplyProfile`, `ExitProgram` and
  `UnInitializeKeyer` call it too.
- **Key and PTT go together.** `MainUnit.PTTOnFor` / `PTTOffFor(radio)`: the active
  radio takes `PTTOn` / `PTTOff` unchanged; the other one its keyer's PTT line only,
  never a CAT TX. The thread's end releases the key line and then that radio's PTT;
  a fault while keying ends the message by the same road.
- **A radio that cannot be keyed is refused, never replaced by the active one**
  (`CPUKeyerRefusalReason`, `uCWKeyerBase.RefuseCWForRadio`: a Warn and one notice
  per message). For the ACTIVE radio nothing is refused: the thread runs and keys
  nothing, as before.
- **Two kinds of keyer in one station**: see "The radio of the message decides the
  keyer" (issue 550). An adapter handed text for a radio it cannot key still refuses.
- **The invert flag is the keyed radio's** (`RadioKeyingIsInverted`). The one global
  that held the last radio's flag is gone.
- **Not changed, and the same mistake**: the YCCC box (a message for the inactive
  radio is keyed on the box's TX radio), voice messages and digital (`PTTOn` /
  `PTTOff` are the active radio's).
- Pinned by `uTestCPUKeyerTwoRadios`: the shipped thread on two recording ports
  (`TSerialPort.GetIsOpen` is virtual for it), with a check that no two radios were
  ever on at once.

## The radio of the message decides the keyer (issue 550, 2026-12-24)

An open WinKeyer keyed BOTH radios whatever the profile said, and `ActiveCWKeyer` chose
for the inactive radio by the active one. NY4I: "make that work as it logically should
... CWByCAT factors in here as well".

- **`uCWKeyerBase.CWKeyerFor(radio)`** is the precedence, asked of ONE radio: its CW BY
  CAT, the WinKeyer if `uWinKey.wkKeysRadio` (the profile's CW output of that slot,
  `ApplyKeyersForProfile` -> `SetWinKeyerRadios`; both without a profile), YCCC, CPU.
  `ActiveCWKeyer` is it for the active radio (typed text, the method cell);
  **`MessageCWKeyer` is it for `KeyerOutputRadioPtr`, and everything that SENDS or asks
  about a message uses that one**: `AddStringToBuffer`, `KeyedRadioPtr`,
  `CWStillBeingSent` (which asks the active keyer too when it is another one).
- **The CAT terminator** goes by `LogCW.MessageGoesByCAT`, never by the parameterless
  `IsCWByCATActive`: that one is the ACTIVE radio's, and the other radio's text would
  stay in its buffer.
- **PTT**: `PTTOn` and `PTTOffByPresentState` ask `wkKeysRadio` before `wkTurnPTT`. An
  open WinKeyer took PTT for a radio it does not key.
- **Speed**: `SetSpeed` syncs the KEYED radio, and `SetUpToSendOn*Radio` sets
  `KeyersSwapped` BEFORE it. A swap to a radio with CW SPEED SYNC gives the keyers its
  speed too (`SetSpeedOfKeyers`); they kept the other radio's. The WinKeyer ignores the
  speed of a radio it does not key.
- **`wkMarkBusyRadio`** marks the radio on the selected key port as transmitting and
  unmarks the same one; it marked `ActiveRadioPtr`.
- **Key ports**: `TKeyerDefinition.WKRadio1KeyPort` / `WKRadio2KeyPort` (1 and 2 unless
  stated; anything else in the file reads as the default) -> `wkPinConfigurationByte`.
- Tried by NY4I on two K4s: WinKeyer with DTR, CAT with DTR. Pinned for all nine pairs
  by `Test_TheRadioOfTheMessageDecidesTheKeyer`.

## The WinKeyer's pot, and a keyer that does not answer (issue 551, 2026-12-24)

- **The pot sets the speed IN THE KEYER** (speed 0 in the value list, and `02 00` after a
  speed set by hand). `wkPotInControl` / `wkPotSpeed`: a `wkSetSpeed` of what the pot
  already gives sends nothing. TR4W answered every reading with a fixed speed.
- **`wkMINWPM` + `wkWPMRANGE` are what the keyer is told AND how its byte is read**; six
  bits, so the range may not pass 63. It was told 2 + 99 and read with 10.
- **100 ms without CW after a clear** (`wkHoldCWUntil`), waited for by the reader thread.
- **No busy status and no echo within 2 s of CW sent to an idle keyer** is said on the
  notice line, and the log gets `TSerialPort.DriverState`, a status request and the echo
  test: a keyer that restarted answers only the echo (`$55`).
- **NO SIDETONE CHOSEN MEANS THE KEYER'S OWN** (NY4I, 2026-12-24). The editor showed
  the first row, 4000 Hz, for an empty setting and OK saved it; it shows "Keyer's own
  setting", with the value once TR4W has read it. `uWinKey.wkReadOwnSidetone` runs once per port and start, on the
  open thread, for a WinKeyer 3 only: `Get Values` (00 07) answers 0 there, so the
  memory dump (00 0C) is read with the host closed. Its layout is NOT in K1EL's
  datasheet; it is off a firmware 31 keyer by WK Console (288 bytes, byte 2 =
  62500 / Hz, bit 7 of byte 14 = second user). Read
  correctly on NY4I's keyer, 2026-12-24.
- **THE KEYER SPEAKS UNASKED, ALSO DURING THE OPEN** (NY4I's bench, 2026-12-24). A pot byte
  ($80..$BF) or status byte ($C0..$FF) may come before the echo and before the version:
  read either through `wkReadAnswer`, never with a bare `wkRead(1)`. Save followed by
  Activate opens the keyer twice in a row, which is how it was found.
- **A WINKEYER THAT IS SET UP AND NOT OPEN SHOWS A GREY "WK"** in the CW cell
  (`TCWKeyerCPU.MethodLabel`). One that is unplugged is noticed by `TSerialPort.IsPresent`,
  once a second on the reader thread (`wkCheckPortIsPresent`; a read of a missing adapter looks
  like a quiet line), and `wkPortLost` closes it.
  `wkKeepConnected` (main thread, `OneSecondTick`) opens it when it is back: every two seconds
  while the port is missing, five times when the port opens and does not answer. It acts only
  between `wkStart` and `wkStop`. The reader still wakes every 10 ms (issue 565). The Test button is issue 564.
- **EDITING A KEYER NEVER OPENS IT.** The editor shows the stored values and what an earlier
  open read. The first Sidetone line stores ''. Two entries may share a port; two WinKeyers
  in one PROFILE are refused at Save (`DescribeTwoWinKeyers`).
- **TEXT SENT AS IT IS TYPED IS NOT PADDED (2026-12-25).** `CWFrame.pad` fills a KY command with
  spaces and a K4 keys the run as ONE space (its `TB` count shows it), so auto-send went out as
  "W1A W ". `CWByCATSend` drops the pad while `tAutoSendMode` is on; the next message then starts
  with the space the pad used to give (`CWByCATWordIsOpen`). `EnableCWBYCATTimer` ADDS to what the
  radio still has to send. Only the K4 is measured; K3, Kenwood and Flex CAT share the rule.
- **A NUMBER LEFT EMPTY IS THE KEYER'S OWN (issue 564).** `WK_FROM_KEYER` in the definition;
  `wksTimingsStated` holds what the operator chose. `wkReadOwnSettings` reads the rest from a
  WinKeyer 3's memory (host closed, one dump), `WK_STANDARD_TIMINGS` stand in where it was not
  read or holds a number the keyer cannot be set to. The editor shows them in gray italics
  (`TextHint`) and the box stays empty, so nothing is stored for having been shown. Its Test
  button is what opens a keyer that is not in use (`uWinKeyerCheck`, a thread); one in use by
  TR4W is reported, not opened. Test and open CLAIM the port under one lock (`wkBeginTest`,
  `wkClaimOpen`); an open refused by a test comes later, from `wkKeepConnected`. What was read
  is kept per port and stored in one step (`wkRememberOwn`): both threads may be reading.
- **THE SILENCE ITSELF IS NOT EXPLAINED.** A WK3 stopped answering after a pot turn, with
  no byte sent between the good message and the lost one, then never again. The same bytes
  worked from two scripts and through `TSerialPort` (`bench_winkeyer`). Do not call it
  fixed. In the failed runs the pot's readings were jittery.

## A WinKeyer that is a test program (2026-12-25)

`--winkeyer-test-port <number>` connects the WinKeyer, and nothing else, to `tools/winkey_peer` on this
computer: `uWinKeyerTestPort.TWinKeyerTestPort`, a `TSerialPort` descendant made by `NewWinKeyerPort`, the one
place `uWinKey` gets its port object. The command line ONLY, never a setting. A bad number opens NOTHING: it
must not fall back to the real port. When the peer closes, the port stays open and reads nothing and
`IsPresent` is False, exactly as an unplugged adapter, so `wkPortLost` and `wkKeepConnected` run unchanged.
It proves nothing about the serial driver or a USB adapter. A relaunch (Open Log) carries the switch.
**`uTestWinKeyerEmulator` runs the emulator in every unit-test run**, on every platform: the test starts it on a
free port and drives `wkOpen`, the reader thread, `KeyerWinKey` and the lost port. No Python: SKIPPED, and a
failure on a build server (`CI` is set). GUI case: `keyer-peer`.

## What raised PTT is what drops it (issue 547, 2026-12-23)

`PTTOff` chose how to drop PTT from the settings, the mode and the active radio of
THAT moment. With one of them changed since `PTTOn`, what had raised it stayed on,
with one radio too: the keyer's PTT line after the radio's mode left CW with PTT VIA
COMMANDS on (the RX went out instead), after PTT ENABLE was switched off or CW BY CAT
on; a CAT TX after PTT VIA COMMANDS was switched off; and, with no change at all, a
voice message's CAT TX on a radio whose CW goes by CAT, where `PTTOff` only ends the CW.

- **The records**: `RadioObject.PTTHeldLine` / `PTTHeldPort` (written only by
  `LogRadio.DrivePTTLine`), `PTTHeldByCAT` and `PTTRaisedHere` (written by
  `MainUnit.PTTOn`), and `GPTTHeldByWinKeyer`. `DrivePTTLine(False)` drops the recorded
  line; the settings name it only when nothing is recorded.
- **`PTTOff` = what it always did, then `UndoHeldPTT`** in a finally, on the active radio
  and on the other one if `PTTOn` was for it. In the ordinary case nothing is left to
  undo. It sends no RX for a PTT that is up on the line.
- **An RX that is owed is never refused**: `tPTTVIACATForRadio(.., False)` with
  `CATPTTKeyed` set skips the settings tests. `tPTTVIACAT` (TXON/TXOFF, WSJT-X)
  remembers its radio, so a swap in between does not leave it on. `PTTOff` does NOT
  use that memory: it must not end another program's transmission on the other radio.
- **The key line the same way**: `KeyCWLine` / `ReleaseCWLine` keep the line, the port and
  the level that is key-up (`CWHeld...`).
- **All of these stand under `GHeldLinesLock`** (the CW thread and the main thread both
  drive them). Never write a PTT or CW line around these routines.
- **`ReleaseHeldLinesOn(port)` before a port is freed or forgotten** --
  `ForgetKeyerPortsLentBy`, `ReleaseKeyerPort` and `UnInitializeKeyer` do. A new place
  that frees one must too: the record holds the object.
- Escape stops a message the CPU keyer is sending whatever `ActiveMode` has become.
- Pinned by `uTestCPUKeyerTwoRadios.Test_547_*`; `Test_547_OrdinaryPTTIsAsBefore` is the
  half that passed before the change as well.

Autosend characters after the first (`ActiveCWKeyer.SendChar`) and PTT raised
directly through `tPTTVIACATForRadio` (WSJT-X, the TCI server, `TXON`) are NOT
hooked; the radio's own TX report (trigger 2) covers them.

## A speed change or a message end seen on a thread is drawn on the main thread (issue #108, 2026-10-26)

`CodeSpeed` is live shared state and is still set where the change is seen --
the radio poller's CW SPEED SYNC, the WinKeyer speed pot (`SetSpeed`). The
**readout** is not: `DisplayCodeSpeed` assigns `pnlCodeSpeed.Caption` and
stores `SpeedMemory`, so a thread requests `uMainThreadWork.mtCodeSpeedDisplay`
(registered by LOGWIND) and never calls it. **The CW-by-CAT end of message
seen by the poller** sets `CWByCAT_Sending := False` there and requests
`mtCWByCATMessageEnded` (uRadioPolling): on the main thread it stops the busy
timer of any radio no longer sending, then `ReturnInCQOpMode` (auto-call
terminate) and `BackToInactiveRadioAfterQSO` + `tStartAutoCQ`, in the order
the poller used. `tStartAutoCQ` enables an LCL TTimer, which from the poller
was a Win32 timer owned by a thread with no message loop.
`TEventHandlers.OnTimerTick` initialises `callInactive` now (it was read
uninitialised when the tick found nothing sending).

**The keying threads do none of that UI work either (issue #132,
2026-11-04).** Each sets state and requests ITS OWN job, which runs the moved
statements in that thread's original order -- the orders differ, and they
matter: `SwapRadios` (inside `BackToInactiveRadioAfterQSO`) calls
`TryKillAutoCQ`, so auto-CQ-then-swap is not swap-then-auto-CQ. Do not merge
them into `mtCWByCATMessageEnded`.

| thread | job | runs, in order |
|---|---|---|
| `CWThreadProc` end | `mtCWMessageEnded` (LOGK1EA) | `tStartAutoCQ`, `BackToInactiveRadioAfterQSO` |
| `CWThreadProc`, auto call terminate | `mtCWAutoCallTerminate` (LOGK1EA) | `ReturnInCQOpMode` |
| `wkReadThreadProc`, busy bit drops | `mtWinKeyerSendEnded` (uWinKey) | `AutoCallTerminateIsDue` ? `ReturnInCQOpMode` : `tStartAutoCQ`; then `BackToInactiveRadioAfterQSO` |
| `tDVPPlayThreadproc` end | `mtDVPMessageEnded` (LOGDVP) | `tStartAutoCQ`, `DisplayCodeSpeed`, `BackToInactiveRadioAfterQSO` |
| digital engine `OnMessageDone(True)` (already main thread) | `LogCW.DigitalMessageEndedJob` (issue #460 stage 6) | `tStartAutoCQ`, `BackToInactiveRadioAfterQSO`; nothing for a failed/aborted message or while `IsBusy` (a chained one queued). The ONE handler is bound by the slot (`uDigitalEngine.SetDigitalMessageDoneHandler`) to every installed engine. Escape in Digital is `LogCW.StopDigitalMessageOnEscape` (busy engine -> `Abort`). MMTTY's done is its PTT drop (`uMMTTY.MmttyTXEndedHook`), but nothing dispatches MMTTY's window message today, so it never fires |

- **Each end job is requested as the thread's LAST statement**, after
  `ClearThread` (and LOGDVP's `FillChar`). A CQ that the swap sends must find
  no thread running, or it lands in a ring the exiting thread drops.
- **`tStartAutoCallTerminate` is now `AutoCallTerminateIsDue`, a predicate
  only.** The CW thread asks it, requests `mtCWAutoCallTerminate`, and stays
  alive with PTT up while `CWAutoCallTerminatePending` (the keep-alive loop's
  third term): `ReturnInCQOpMode` clears `tAutoSendMode` BEFORE it appends
  the exchange, so without the wait the thread could exit between the two.
  The flag has three states (none / asked / running): the job sets running on
  entry and none after `ReturnInCQOpMode` returns. **The 2 s deadline covers
  "asked, not yet started" ONLY** (then it logs an Error and stops waiting,
  so a job that never runs cannot hold PTT). A deadline on a running job
  would reopen the very gap: the keep-alive reaches the flag only once
  `tAutoSendMode` is False, i.e. inside `ReturnInCQOpMode`.
  The call-to-exchange gap is now one main-loop turn plus up to 10 ms.
- **DVP draws `DisplayCodeSpeed` inside its own job, not via
  `mtCodeSpeedDisplay`**: it stores `ActiveRadioPtr.SpeedMemory`, and the swap
  after it changes `ActiveRadioPtr`.
- Both `AttachThreadInput` calls those paths made are gone (the WinKeyer
  reader's was never undone). The paddle/foot-switch thread's remains, in
  `tFootSwitchProcedure`, which has no caller.
- **`uAppTimers` reports a timer started or stopped off the main thread**
  (`ReportOffMainThread`, never raises). On Windows a TTimer enabled from a
  thread is a `SetTimer` owned by that thread, so **the auto-CQ repeat armed by
  the CW thread or the WinKeyer reader could not fire** -- moving it to the
  main thread may make auto-CQ repeat where the previous 5.x build did not.
- Pinned by `uTestStatusAndNotice`: the shipped CW thread and DVK playback body
  run to their end with no off-thread report and the timer armed only after the
  drain; a comment-stripped source guard covers the WinKeyer reader and the
  auto call terminate. All fail on the pre-#132 code. Bench: `docs/BENCH_QUEUE.md`.

## Auto-send keys TEXT, not call-window commands (issue 258, 2026-11-11)

While auto-send runs, `CallWindowKeyDownProc` keys each keystroke through
`ActiveCWKeyer.SendChar` -- its ONE caller. What may be keyed is decided there,
once, by `MainUnit.AutoSendKeysCallWindowKey`: not the start-sending-now key
and not the three POSSIBLE CALL keys (read from `Settings.PossibleCall`, never
the literals ',' '.' ';'). **Do not add a filter to an adapter**: the keyer
factory does not know what a possible-call key is. D7 keyed them (a departure,
bench item in `docs/BENCH_QUEUE.md`). Why they had to go: the call field
refuses them (`KeyboardCallsignChar`), so the keyed call differed from the
screen, and each keyer did something different -- CPU keys period/comma and a
bare gap for ';', a WinKeyer keys period/comma/AA (WK3 datasheet Table 14),
**a ';' ENDS a `KY <text>;` command early**, and TCI's server strips it.
Still keyed, open for a ruling: every other character the field refuses
(QUICK QSL KEY 1/2 '\' '=' among them), and `QuestionMarkChar`/`SlashMarkChar`
reach the field substituted but the keyer RAW.

## Open, and decided

**Open (NY4I — design, not refactor):** `ActiveCWKeyer`'s precedence chain
CAT → WinKeyer → YCCC → CPU is an *artifact of the original if/else ordering*,
not a decision. An explicit `CW INTERFACE` setting would make it a lookup,
delete `WarnIfKeyerConfigsConflict`, and turn today's WinKeyer-failed-to-open
downgrade into a refusal. (Since review H5, 2026-11-16, the downgrade is no
longer silent -- a log Error and a notice say it happened -- but CW still
falls through to the next keyer.) TR4QT is the likely reference.

**Phone S&P Enter with the DVK off runs only the COMMANDS of the phone S&P F1
message** (`logsubs1.SendPhoneSPCall`, issue 66), so `{PLAYMESSAGE_ACTIVE=1}`
goes out and a recording's name plays nothing. Never `SendFunctionKeyMessage`
there: it clears `SwitchNext`/`Switch`/`InactiveRigCallingCQ` (review M10).
The two-radio S&P call sends the same message. That F1 is editable in Alt-P on
phone only (`uAltP.ExchangeKeyIsSetElsewhere`).

**Decided — Alt-K / `TOGGLECW` / `CWENABLETOGGLE` toggle the VOICE KEYER
outside CW mode** (issue 23, NY4I option A, 2026-11-22). All three go through
`LogCW.ToggleCW`: `ActiveMode = CW` toggles CW through `SetCWState`; every
other mode (Phone, Digital, FM) flips `Settings.Dvk.Enable`, as in D7. Kept for
muscle memory; do not split it into a `TOGGLEDVK` without a new ruling. The
Alt-K menu caption follows the mode -- `uMenu.ToggleKeyerMenuCaption` (pure,
same `= CW` test; change both together), applied by
`RefreshToggleKeyerMenuCaption` from `LOGWIND.DisplayBandMode`, pinned by
`uTestMenuShortcuts.Test_AltKCaptionFollowsTheMode`. The call-window `CWON` /
`CWOFF` are CW-only and call `SetCWState` (issue 324). Known lag: the SO2R
Ctrl-A path (`logsubs1`) changes `ActiveMode` without `DisplayBandMode`, so the
caption can trail while sending on the inactive radio.

**Decided — do not re-propose:** Yaesu CW-by-CAT is out of scope. Yaesu's
`KY <n>;` plays a preset memory slot, not free text, so it cannot serve contest CW.

**Gone:** LPT keying, removed 2026-09-13. The YCCC box keeps its capabilities
(OTRSP switching and stereo); only the parallel transport went. Band-decoder
output lapses until OTRSP AUX is wired.

## The YCCC box, run for the first time on 64-bit (NY4I's box, 2026-12-25)

- **No 64-bit build before this found a box**: `YCCCFindDevice` gave Windows the 32-bit structure sizes. A
  compile-time check holds them now, and a search that fails is an Error in the log.
- NY4I confirmed RX2, and the box answered stereo and RX2 (`OTRSP=RX2`, `OTRSP=STEREO`). CW by the box from TR4W is NOT run yet.
- The box answers each command with the same two bytes (`30 xx`, `11 xx`, `12 xx`), a character with `13 00`,
  then `1D <char>` as it starts, `17 01` at its end and `17 02` when idle; an abort with `15 01`, `17 02`.
  `0A`..`0D` are its debug reports and are ignored. The protocol is the designer's notes,
  `docs/protocol/SO2R_Box_notes` (NY4I's copy, not tracked). **`12` (keyer configuration) is stored by the box:**
  TR4W wrote 0 to it at every start until this day. Read it, and write only what differs. HID only: it shows no COM port and no WinKeyer.

## The YCCC keyer is a WinKeyer on another port (NY4I, issue 547, 2026-12-25)

- **One set of behavior**: `uYCCCKeyerPort.TYCCCKeyerPort` is a `TSerialPort` that reads uWinKey's bytes, tells the
  box in its own commands and answers as a WinKeyer. Pot, Ignore speed pot, auto-send, clear, gray cell and
  reconnect are uWinKey's. **Never add a YCCC branch to uWinKey**, except for what the operator READS: it is
  called "YCCC keyer" (`wkIsYCCC`), and the cell says YCCC.
- **`uWinKeyerPorts.NewWinKeyerPort` is the one place that picks the connection.** Expected in January 2027: an SO2R
  box with a WinKeyer on a TCP socket. That is one more line there.
- `uYCCCSO2R` owns the one USB connection, for switching and for the keyer, exclusively. The box is closed
  when neither uses it. A box that comes back brings the switching with it if there is a keyer to reopen it;
  with switching alone a thread in `uYCCCSO2R` looks every 3 s (`LookAgainProc`). It stands aside while the keyer
  uses the box: the keyer must see that the box was gone.
- **YCCC SO2R ENABLE works at once, both ways** (2026-12-29; it used to wait for a restart, and with the keyer on the
  box the window said Connected while a green arrow did nothing). `uSettingsEffects.StartYcccSwitching` starts it, late in
  the start-up, and the setting is followed from then on. Nothing before that opens the box, so a unit test never does.
- **A box that is not there is still told** (`YCCCSwitchingWanted`): the state is kept and sent when it opens.
  PTT is not kept.
- `OTRSP` and a radio swap say that the box is missing, **only with YCCC SO2R ENABLE on**: other stations split
  their audio another way (NY4I, 2026-12-28).
- **The YCCC SO2R box window** (`uYCCCBoxForm`) shows what the box DOES: a front switch off AUTO overrides TR4W.
  Its red arrows swap the radios; they never move the transmitter alone, which would log on the wrong radio.
  INHIBIT there is `YCCCSwitchRefuses`, the same rule the keyer port asks: the TX switch is on the radio TR4W did
  not select, so the box refuses its CW and PTT. The box sends no such message; TR4W works it out from `$32`.
- **The headphones (NY4I tried them on the box, 2026-12-29).** `$31` holds the mode (bits 0-2) and blend (bit 3),
  `$33` the amount: the box keeps those, so `YCCCSetHeadphones` writes only what differs and leaves the other bits alone.
- **Latch and Split Stereo have no box command**: TR4W does them (`Settings.Yccc`). `YCCCStateToSend` makes the byte for
  the box out of the one that was asked for, latch first. Only a changed TRANSMIT radio stops the box's CW, so
  moving the headphones during a message is safe. A radio chosen by hand has the last word for that message.
- **`uHeadphoneLatch` says when a message begins and ends**, and any new way to send one calls `NoteMessageStarting`.
- **Receive is not the end of a CW-by-CAT message** (issue 590): a K4 with break-in goes to receive between the words,
  2.2 s into a CQ of 11.6. `uCWMessageEnd` has the rule, `uRadioPolling.LookAtCWByCATMessage` applies it on the main
  thread, and it is the ONE end of a message that the radio was seen sending: receive counts once the text should have
  gone out (`CWByCATTextEnd`) or after two word spaces. A radio that never reports transmit is still ended by the timer.
- `ElementLength` holds the three dits after a character, so a space adds four, not seven.
- The stored type YCCC is read as port `YCCC SO2R BOX`. `uCWKeyerYCCC` and `KeyerYCCC` are gone.
- Its TX switch not on AUTO: CW for the other radio is refused aloud. Making TR4W's active radio follow
  the switches is NY4I's to decide.

## There is no YCCC box off Windows (issue #141, 2026-10-27)

`uYCCCSO2R`'s non-Windows arm has no HID: `YCCCSetActiveRadio` does nothing and
`YCCCTxRadio` is documented as 1, so `KeyerYCCC.KeyedRadio` is radio 1 on Linux and
macOS whatever it was told. `Test_EachKeyerStatesTheRadioItKeys` asked for radio 2
and failed there; its YCCC half is `{$IFDEF WINDOWS}` now and the other arm pins the
documented 1. Not a product defect: the box is never opened off Windows, so the
chain never selects it.

## Oracle

`.\tr4w\build\Build-Tests.ps1 -Run` covers CW framing and keyer logic, and
the CPU keyer's text-to-element translation (`uTestCPUKeyerRing`). Actual
keying is bench-only — no oracle in this repo proves a rig keys.

**The WinKeyer's wire bytes are pinned without a keyer** (`uTestWinKeyWire`,
P12, 2026-10-18). `wkWriteRaw` takes `const aBytes: array of Byte`; an admin
command is a `TwkAdminCommand` (exactly two bytes, so the D12-era
"every command went out as CALIBRATE" width bug cannot recur); and the
LOAD DEFAULTS value list goes out through `wkValueListBytes`, one wire byte
per field — **not** as the packed record's memory, which had made the
record's field order the wire format by accident. Adding or reordering a
`TwkValueList` field no longer changes what the keyer receives; changing
`wkValueListBytes` does, and the test says so.

## `$` and `%` key the TYPED name first (2026-12-03)

`$` (salutation + name) and `%` (name) key `uMessageText.NameToSend`: the name
the exchange window parses to (`logstuff.ExchangeWindowName`, the QSO not yet
logged), else `CD.GetName`; CLUB is no name. `ExchangeWindowName` is the ONE
reader for `|`, `$` and `%` -- it runs `ProcessExchange` on a scratch record
and puts `ExchangeErrorMessage`/`ExchangeErrorToken` back. **It is still a
real parse.** Gating (`Settings.SayHi.Enable`, rate cutoff) is unchanged.
With Say Hi OFF, sending says so ONCE per message on the notice line
(`QuickDisplay`, `SMessageNameNotSentSayHiOff`); saving one says so in a box
(`uEditMessageForm.WarnIfSavedMessageNameNeedsSayHi`, after the save, never
for a Phone/FM bank). "Uses a name" is `MessageUsesNameToken`: text parts
only -- `{$SPEED+}`, a `%` in an argument, an old bookend body and the
character after Ctrl-[ do not count. Only `LogSend.SendCrypticCWString`
expands them (CW and Digital); DVP does not. `logsubs1.AddOnCQExchange` still
picks the NAME KNOWN exchange from `CD.GetName` alone.

## Brace words in a message, and the rover's call (NY4I, 2026-11-20)

**ONE GRAMMAR: `src/uMessageText.pas`** (a leaf, pinned by
`uTestMessageText`). **NY4I's rule: `{` stands for `<03>` and `}` for
`<04>`, nothing more.** A body is any text but a brace and runs exactly as
`<03>BODY<04>` runs (`{SPEED+}`, `{ALT-D}`, `{SRS=PB1;}`). Each row says what it does
(`caMeaning`, issue 380), shown beside the name in the List of Commands. The name (up to the
first `=`) matches in any case, the rest is verbatim. A leading `$` is the
inactive radio, the old Ctrl-A (`{$SPEED+}`). A body is a TOKEN (`ROVERCALL`,
`ROVERQTH`, `MY_DXCC_PREFIX`), a COMMAND (every `sCommandsArray` row -- commands ONLY since issue 561; what the picker shows
beside them is `MESSAGE_CODES`, text with no routine, untranslated -- registered by
`uProcessCommand`'s initialization -- the old lookup -- plus `QSY` and
`SPEED` + digits or `+`/`-`), or UNKNOWN. **A `{` with no body is still the
cryptic worked call** (`{}`, unclosed, the first `{` of `{{X}}`); the cryptic
characters are text to the parser and `SendCrypticCWString` keys them as
before.

- `FoundCommand` (called first by `SendCrypticMessage`, every mode) runs every
  command -- brace or old `<03>..<04>` -- IN ORDER, BEFORE any text is keyed
  (where bookends always ran), takes out unknown words with a notice
  (`SMessageUnknownWordSkipped`) and leaves tokens for the `'{'` arm, which
  keys them in place and skips (never keys) any other word.
- The chain test in `SendFunctionKeyMessage` is `MessageChainsOrCommands`: a
  Ctrl-D OR a brace command -- a command message has never flushed CW.
- `SetCQMemoryString` / `SetEXMemoryString` convert `<03>X<04>` to `{X}` on
  load (`UpgradeMessageBookends`, byte for byte, a leading Ctrl-A becoming
  `$`); only an unknown name, or a body holding a brace or another control
  character, stays old.
- The Alt-P editor refuses an unknown word; the picker inserts `{NAME}`.
- **`{INACTIVE}` = the leading Ctrl-A, `{INACTIVE_SWAP}` = the leading Ctrl-B**
  (issue 545, 2026-12-23). A kind of their own (`mwRadio`), not a command and not
  a token. `FoundCommand` puts the BYTE back; `logsubs1.SendCrypticMessage`'s
  loop stays the only code that acts on it. They count only at the start, which
  is what is left once commands are taken out (`TMessagePart.Leading`); after
  text the editor refuses, and a send skips the word and says so. A raw Ctrl-A
  or Ctrl-B after text is still handed to the keyer as a character: the
  WinKeyer drops it, CW by CAT puts it in the text sent to the radio.
- **On load a leading Ctrl-A/Ctrl-B becomes the word** (`UpgradeOldMessageCodes`,
  the one call for `LogCW` and `uMessageImport`) unless the message would pass
  160 bytes, what a `Str160` send keeps; then the byte stays and the log says so.
- **Two radio mode OFF refuses a message for the inactive radio** (NY4I,
  2026-12-23; 4.x sent it on the active one). `MessageNeedsTwoRadioMode` is
  asked in `SendFunctionKeyMessage` before the flush and the swap flags, and in
  `SendCrypticMessage` before `FoundCommand`, so no command runs.
  `AutoCQTick` and `RunAutoCQ` ask it too: a refused message arms no next tick,
  and the window would say it repeats for ever. NOT covered: a caller that
  flushes, or sets `ExchangeHasBeenSent`, before or after its own
  `SendCrypticMessage` (S&P F2, Enter) with a refused text in the exchange.
- **THE CPU KEYER DOES NOT FOLLOW `{INACTIVE}`**: it keys `ActiveRadioPtr`'s
  line, swapped or not. CW by CAT and the WinKeyer do follow it.
- `\` keys the PLAIN `Settings.My.Call`, always. `{ROVERCALL}` keys
  `uRoverState.RovingCall` (NY4I/KOH while roving), and so do the S&P space
  bar, `DEPlusMyCall`, `Send_DE` and `logsubs2.ProcessExchangeFunctionKey`.
  Never change `Settings.My.Call` itself for a rover.
- `&` and `{ROVERQTH}` key `FCONTEST.SentPlaceNow`.
- `{MY_DXCC_PREFIX}` keys `FCONTEST.MyDXCCPrefix`, MY COUNTRY without CTY.DAT's
  tail (NY4I, 2026-12-23, issue 481). A DX entrant's default messages hold it in
  the QSO parties that ask for the prefix, so **a reader of a CQ exchange
  memory that is not the CW sender must write it out**
  (`uMessageText.ExpandMessageToken`; `uExchangeBuilder` does).
- **`{EXCHANGE}` keys what the contest states (issue 577)**: `PostUnit.
  SessionSentExchangeMessageText` writes `TSentExchange.MessageText` into the message
  BEFORE the loop, with the serial as `#`, our call as `\` and the time as `,`, so
  cut numbers and leading zeros stay the `#` arm's. While roving it holds the place sent now.
  Tools > Sent Exchange changes what it sends (issue 594); `uMessagePreview` writes a
  message out as it goes on the air, for the editor and the tooltips.
- **Enter on `K6?` in CQ** keys the call alone while `SEND PARTIAL CALL ONLY` is on (issue 595,
  default off): `MainUnit.EnterSendsPartialCallOnly`. The call does not count as sent, so the next
  Enter is a first one. Auto-send has keyed it already, so nothing is keyed twice.
- `{MY_CALL}`, `{MY_STATE}`, `{MY_CNTY}`, `{MY_POWER}`, `{MY_SECTION}`, `{MY_CLASS}`, `{MY_NAME}`, `{MY_GRID}`,
  `{MY_ZONE}`, `{MY_CHECK}`, `{MY_PRECEDENCE}`, `{MY_PARK}` key one value of ours
  (`PostUnit.StationWordText`). `{MY_STATE}` is always our state and
  `{MY_CNTY}` our county, '' outside the QSO party of our own state (issue 561): there
  MY STATE holds the county, and `OurStateAndCounty` takes the two apart; `&` is the place sent.
  A new word goes in `uMessageText.MESSAGE_PLAIN_TOKENS`, there and in `MESSAGE_CODES`.
  One with no value sends nothing and says so on the notice line.
- **A contest's default message is EXCHANGE_MESSAGE** wherever a DX entrant sends something
  else than a serial, and for a contest that writes none (`WriteStatedExchange`, LogCfg).
  The RSGB RoLo keeps `(`: it asks `PostUnit.SessionQTHPassedOn`, the locator just received (issue 35).
- Phone (DVP) runs commands but does not expand tokens.

## Coordinate with

`radio-factory` (capabilities, the `TKYRadio` hierarchy) · `tci-interface`
(`cw_macros`) · `serial-port-io` (a WinKeyer owns its own port, distinct from
the CPU keyer's port).

## Periodic test: what Enter sends and logs (CW, CQ and S&P)

Not a per-build gate. NY4I (2026-12-10): "a good periodic test especially when we
change CW or the qso sequencing" -- so run or offer it after any change to CW
keying or messages, Enter/Escape/Space/Tab handling, or exchange prefill.

No radio: `tools/gui_test/k4_sim.py` is a K4 on 127.0.0.1 that records every KY.

```
python tools/gui_test/run_suite.py --exe build-out/app-x86_64-win64/tr4w_fpc.exe --data-root tr4w/target --k4-settings tools/gui_test/fixtures/tr4w-k4sim.json --case arrl10-k4cq --case arrl10-k4sp --case arrl10-k4b --case arrl10-k4c
```

The cases only OBSERVE. Judge each send and each logged row against what the
mode and the contest require, written down before reading the run. Results and
method: `docs/ENTER_BEHAVIOUR_MAP.md`; open design: issue #451.

## CW by CAT in split, with the transmit VFO not in CW (2026-12-27)

An IC-7110 sends nothing then, and tells nobody: it looked like CW by CAT was broken. `CWByCATSend` now says so
in the quick display (`SplitCWWarning`, pure, pinned in `uTestCWKeyer`) and STILL sends, because some radios key
CW from another mode. A mode the radio never reported is not judged.
