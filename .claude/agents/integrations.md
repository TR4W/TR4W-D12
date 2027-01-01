---
name: integrations
description: Third-party program integration — the DIGITAL INTERFACES (WSJT-X over UDP, MMTTY for RTTY, and fldigi — RTTY run on a real fldigi 2027-01-01, see the fldigi agent) and the external logger factory (DXKeeper, ACLog, HRD). Use for digital-mode interop, decode handling, colorization hints, QSO hand-off to another logger, or anything about an out-of-process companion program.
tools: Read, Grep, Glob, Bash, Edit, Write
model: sonnet
---

You own TR4W's links to other programs on the operator's desk.

## Your files

| | |
|---|---|
| WSJT-X — UDP | `tr4w/src/uWSJTX.pas` |
| MMTTY — RTTY | `tr4w/src/uMMTTY.pas`, `uMmttyEngine.pas`, `uMmttyProtocol.pas` (pure), `uMmttyLink.pas` (window + shared memory) (the MMTTY window `uMMTTYForm` was deleted 2026-12-14; text shows in the Digital window) |
| fldigi — PSK31 and other keyboard modes | NOT BUILT; research in `docs/FLDIGI_CONTROL_RESEARCH.md`, owned by the `fldigi` agent until a design is approved |

**The digital interfaces are one family (NY4I, 2026-12-12).** MMTTY drives a Windows program with
`SendMessage`; WSJT-X and fldigi are socket clients. They share no base class or registry today. Do
not add one speculatively: compare the three on the same checklist (transport, send, receive, mode,
link state, who owns the radio) in the fldigi research file, and propose a shared seam only if the
needs line up.
| external logger factory | `uExternalLoggerFactory.pas` |
| abstract base | `uExternalLoggerBase.pas` (`TExternalLoggerBase`) |
| implementation | `uExternalLogger.pas` (~~`uExternalLoggerManager.pas`~~ was never linked; deleted 2026-10-16) |
| outbound delivery of a QSO | `uQsoDispatcher.pas` (thread, queue, message) and `uQsoSinks.pas` (UDP, external logger, HamScore sinks) |

Globals: `wsjtx` in `uWSJTX`, `externalLogger: TExternalLoggerService` in `uExternalLoggerService`
(not in `MainUnit` since issue 585).

## WSJT-X

UDP; sends colorization hints, receives decodes and QSOs. Enabled with
`WSJT-X ENABLED = TRUE`.

**EVERY WSJT-X OPTION IS OFF BY DEFAULT (NY4I, 2026-11-25: most operators never
use it).** `TWsjtxSettings.Create`: Enabled, SendHighlights, RadioControlEnabled
and the N1MM listener False; port 2237 and the multicast text are values. A
`tr4w.json` that states a key keeps it (the whole object is written at exit);
one with no `Wsjtx` section reads off -- pinned by
`uTestSettingsFreshInstall.Test_AFileThatStatesWSJTXKeepsIt`. **The server
object is created at EVERY start** (`uProgramMain`, beside the TCI server) and
started only when enabled.

**`TWSJTXServer.ApplySettings` IS HOW A SAVED WSJT-X SETTING REACHES THE RUNNING
SERVER (issue 487, 2026-12-23)**: on/off, port, multicast group, highlights.
Called ONCE per Save, by `TPrefsForm.SaveStore` and the setup wizard. Until then
this file said `uSettingsEffects` did it; its three arms never ran, because the
`Wsjtx` setters raise no change, and they must not start to: a Save writes on/off,
port and group one after another, and the server should open once.
- The UDP socket is reopened only when the port or group changed or it is not
  open. `CloseUDP` waits for the listener thread, so there is never a second one.
- Queued messages survive a port change (a logged QSO is not lost); only `Stop`
  drains and detaches.
- **The port goes on `Bindings[0].Port`, not `DefaultPort`**: Indy copies
  `DefaultPort` into a binding when it is ADDED, so the old `SetUDPPort` would
  have reopened the old port.
- A port that cannot be opened: status line and log, `Running` False, no fall
  back to the old port; the next Save tries again.
- **RADIO CONTROL still needs a restart**: `tcpServ` is made in `Create`.
- `ListenAddress` is for the tests (loopback); '' = all interfaces.
Pinned in `uTestWSJTXThreading` on system-given ports, never 2237. The
setup wizard's WSJT-X page opens SWITCHED ON when the operator ticks the item
(`ChecklistChange`; the rest shows what is stored), and an unticked item
writes nothing. PostUnit's FT8 report conversion calls `WSJTXSnrToRST`, not
the server object.

The UDP thread **does not write the entry fields** — that separation was a fix,
not an accident. Highlighting had two separate defects before it worked reliably;
dupe and new-multiplier colouring in the decode list is the visible contract.

**The UDP handler runs on Indy's listener thread** (`ThreadedEvent := true`), so
anything it does that reads the dupe sheet, the multiplier structures or
`ActiveContest` is a data race with the main thread -- `ActiveContest` can free
and rebuild the contest object on EVERY call. Fixed 2026-10-14 for the CQ decode:
the listener parses and copies; `PostCQDecode` queues a job of VALUES through
`Application.QueueAsyncCall` (FIFO, not `TThread.Queue`, which purges a thread's
entries when it is destroyed), and `EvaluateCQDecode` -- which refuses off the
main thread -- does the dupe/mult test and sends the `HighlightCall` reply.
The test is `LOGEDIT.ClassifyWorkingCall` (issue 460, 2026-12-13), SHARED with the
Digital window: dupe wins, a dupe only where the contest's `MarksDupes` (so Internet
Sprint and Youth Championship RF no longer highlight dupes), mults only where
`DoingAnyMults`, the grid as a domestic mult last.
`Stop` detaches queued jobs from the server; a detached job is popped and dropped.
`HighlightCall`'s `SendBuffer` is thread-neutral (the binding is fixed when the
server goes Active), so the reply was never the problem.

**All four UDP messages that touch program state are handed off now** (same day):
CQ decode, STATUS, CLEAR and LOGGED ADIF -- `PostCQDecode` / `PostStatus` /
`PostClear` / `PostLoggedADIF` copy values into ONE FIFO, and the matching
`Evaluate*` runs on the main thread and refuses elsewhere (`OffMainThread`).
`EvaluateLoggedADIF` is the one that LOGS A QSO, and it reads the record with
`MainUnit.ParseSessionADIFRecord`, NOT `ParseADIFRecord` (2026-11-20): WSJT-X
writes its OVERLAY's `CONTEST_ID` (the Delaware QSO Party's FT8 arrives as
`ARRL-FIELD-DAY`), and the file import's reader takes the record's contest from
it -- Field Day's class interpreted the QSO and `uLogStore.AppendQSOOnce` (now
`AppendLiveQSOsOnce`, via `TLogRepository.AppendBatch`'s per-row `SetContest`)
rewrote the log's contest row to Field Day. Pinned by
`uTestContestDelawareQP.Test_DelawareWSJTXFieldDayRecordStaysDelaware`.
Do not add a second queue:
the one order is what keeps a QSO's LOGGED message beside the STATUS and decodes
around it, and the entry-field work an evaluation starts is queued behind it.
**A logged QSO is never dropped:** `Stop` (main thread, listener already down)
evaluates every pending LOGGED job in FIFO order before it detaches; pending
STATUS/CLEAR/CQ jobs are dropped as transient. `tr4w_ShutDown` calls
`wsjtx.Stop` before `LogStoreClose`, so the log is still open. A `LOST QSO` ERROR
with the ADIF text is the last resort only (a LOGGED job surviving to
finalization, a Stop off the main thread, or a failure while logging). The heartbeat and close arms only set
`WSJTXState`, which is what a network thread is for.

**The TCP command handler is still off the main thread, on purpose.** It is
request/response against WSJT-X's ~1 s deadline and CmdTX/CmdRX are PTT, so
queuing is wrong for it; it reads the radio status record unsynchronised and
writes `Settings.Ptt.ViaCommands`. That belongs to the radio-status snapshot work.

**`destructor Destroy;` without `override` is a WARNING, not an error, and `Free`
never reaches it.** `TWSJTXServer`'s did not, so `FreeAndNil(wsjtx)` leaked the
sockets until 2026-10-14. Check the keyword on any destructor you add.

## WSJT-X and the call / exchange windows (2026-11-25; UNBENCHED, tests written and unrun)

**The call WSJT-X put in the window was being cleared by AUTO S&P (evidence, not proof).** tr4w.log
2026-11-25 06:00-06:08Z: `Clearing main call window` every ~30 s, 5-9 ms after a TX-starting STATUS
(06:01:04.842 TX=True, clear 04.851; 30.129 / 30.134) and ~0.9 s after TX ends (13.693 -> 14.576).
The radio was a K4 (`[Band/Mode] K4D-278`), `AutoSap` is on at 500 Hz (settings), and
`uRadioPolling.ProcessFilteredStatus` queues `RunSwitchToSearchAndPounce` for any VFO move of 500..10000 Hz
that is not near the last commanded QSY; that job runs `InitializeQSO`, which clears the call AND the exchange
and logs only "Clearing main call window" (the exchange clear logs nothing). WSJT-X's Fake It / split moves the
dial by about that much at TX start and back after TX. The fit is circumstantial: no log line named the caller
(the callers were silent) and the dial is not in WSJT-X's STATUS (`f=7074000` throughout). **Fix:** the UDP
listener stamps `WSJTXState.NoteDriving` on every STATUS with TXEnabled or Transmitting
(`uWSJTXState`, 60 s window `WSJTX_DRIVING_WINDOW_MS`); the polling thread skips the S&P switch while
`WSJTXState.Driving`. Behaviour without WSJT-X is unchanged. A deliberate tune of 500+ Hz while Enable Tx is on
no longer leaves CQ mode for 60 s. **Logging added:** `tCleareCallWindow(aReason)` (default '') names its caller
at the debug level at the sites that were silent (InitializeQSO, Escape, QSO logged, dupe, the two band map
sites) and `RunSwitchToSearchAndPounce` logs `[AutoSAP] leaving CQ`; the suppressed case logs `[AutoSAP] dial
moved ... call kept`. If the clears continue, the log names the caller.

**THE CALL WSJT-X LOGGED IS NOT PUT BACK, BY ANY BRANCH (2026-11-25, evidence tr4w.log 07:47: LoggedADIF .147, clear .150, the next STATUS re-put KA1MXL .326, then `KA1MXL is a DUPE` every 30 s).** This supersedes the 90 s guard
described below: after `EvaluateLoggedADIF` logs, `FLoggedCall` holds the call and BOTH the first-put and the restore
refuse it (`uWSJTXExchangeText.WSJTXIsTheLoggedCall` / `WSJTXShouldRestoreCall`, pure) while WSJT-X's STATUS DX call is
still that call. It ends when the STATUS DX call CHANGES (another call or none; top of `EvaluateStatus`), on a WSJT-X
Clear (`ReadyForNextQSO`), or by the escape: an addressed decode from that call that OPENS a QSO (`WSJTXOpensANewQso`: a
grid, plain report or class; never `R-18`/`R 3A ENY`, which a station repeats when it missed our RR73), checked in
`EvaluateDecode` before its call-window test. NO TIMER (the stale DX call lasted minutes). Limitation: a re-work of the
same call whose first message is an R-report, or one the operator starts from WSJT-X without a decode, does not
auto-fill until WSJT-X's DX call changes; the operator types the call. The dupe flag stops with the put (nothing is in
the window). `FLoggedTick` is now log-only; `WSJTX_RESTORE_GUARD_MS` is unused. UNBENCHED; tests written, unrun.

**EvaluateStatus puts the call back.** With the SAME call still transmitted to and the call window EMPTY, the call
is put back unless (a) `EscapeDeletedCallEntry` is that call (Escape, and every logging path, leave it there), or
(b) WSJT-X logged that call in the last 90 s (`FLoggedCall` / `FLoggedTick`). The first-put branch (call changed
or `sCallSentToWindow` empty) is untouched, so it still re-puts a just-logged call on the next TX STATUS; only the
restore is guarded. The old "was not equal" debug line was wrong and now reads "is already the call put in the
window".

**A decode from the station being worked fills the exchange window** (`uWSJTXExchangeText`, a leaf; the 5th job
kind `wmAddressedDecode`, letter `D`, in the same FIFO). The listener forwards a non-CQ decode only when its
SECOND word is the last STATUS's DX call (`FLastStatusDXCall`, listener-owned); `EvaluateDecode` (main thread)
requires the call window to hold that call, parses with the operator's call (`NY4I F6HUK -15`, `R-18`, `JN06`,
Field Day `R 3A ENY`; RR73 / RRR / 73 carry nothing), ACCUMULATES the parts for this QSO (`FRxParts`: the grid
comes first, the report next) and composes text from the class's own field list
(`ContestReceivedExchangeFields`). **The report is `WSJTXSnrToRST(snr)` (-15 -> 519), not the dB**: typed entry
(`tree.ValidRST`) reads digits only, '-15' cannot be typed. The logged QSO still keeps -15 from the ADIF. **Only
what parses back:** RST+QTH gives `519 JN06`, class+section `3A ENY`, grid-only `JN06`; a class that lists a
field WSJT-X cannot supply (serial, name, county ...) gets NOTHING, because the typed parsers are positional;
the one exception is RST+name+QTH (General QSO), which gets the report alone (its typed form reads a second word
as the NAME; the grid arrives with the logged record). The text is written only when the exchange window is
empty or still holds the text WSJT-X wrote (`FWrittenExchange`), never twice the same, and everything is
forgotten when the DX call changes, the QSO is logged or WSJT-X says Clear (`ForgetReceivedExchange`);
`QueueClearCallAndFocus` clears the text after the logged QSO. The text is a convenience: if the operator
presses Enter on it the typed path logs a QSO beside the one WSJT-X logs (a dupe, flagged, never refused).
Pinned (unrun) in `uTestWSJTXExchangeText` and the `D` letter in `uTestWSJTXThreading`. No user-visible
resourcestring was added.

**GENERAL QSO ON A DIGITAL QSO GETS `-08 FN41` (2026-11-25, NY4I).** `WSJTXExchangeForMode(fields, parts, aDigital, text)`
(`EvaluateDecode` passes `ActiveMode = Digital`; `WSJTXExchangeFromParts` is the non-digital wrapper): for the
RST+Name+QTH shape (read from the declared fields) the text is the report AS WSJT-X SENT IT with its sign
(`WSJTXFormatDBReport`: -8 -> `-08`, 3 -> `+03`) then the grid, accumulated; off digital it is the converted report
alone as before. The typed side is `logstuff.ReadWSJTXTypedExchange` (see contest-scoring.md). Every other class shape
is unchanged. A WSJT-X dB report is `uWSJTXReport.WSJTXReadDBReport` (-30..+50).

## Enter-driven messages in Digital use the DIGITAL set (issue 464, 2026-12-13; UNBENCHED)

`uOtherMessages` is the ONE selection of the eight "other" templates (call-ok-now, CQ exchange and its
name-known variant, QSL, QSO before, quick QSL, repeat S&P exchange, S&P exchange) by kind and mode.
`OtherMessageToSend(kind, ActiveMode)`: Digital reads `Settings.Messages.*Digital` (8 new properties,
`CQ DIG EXCHANGE` ... aliases, default empty, contest-scoped like the CW/SSB ones) and an EMPTY one falls back to the
CW text (never for the name-known variant); every other mode gets the CW text exactly as before. Phone has its own
arms that still read Ssb directly. Contest defaults come from `TContestBase.DescribeDigitalMessages` (separate from
DescribeSession, so CW set-up is untouched), helper `uDigitalContestMessages.StateDigitalMessages(session, tag,
report, pieces, labels)`, which composes and DOUBLES every shape itself (NY4I 2026-12-14, the AA4LR/N1MM model:
CQ `CQ tag \ \ CQ`, S&P exchange `@ 599 EXCH EXCH \`, run exchange `599 EXCH EXCH @` (the call goes first as
its own message), QSL `@ TU \ CQ`, repeat requests doubled, **NO `DE` in any text**, 599 once). ONLY a contest
that can be worked in a digital mode states it (NY4I): the Roundup, CQ WPX RTTY, NAQP RTTY, NA Sprint RTTY, CQ WW
RTTY, URC, WRT, Russian WW Digital, Makrothen, Winter Field Day -- the exact set is
`uTestDigitalMessages464.Test_OnlyDigitalContestsStateDigitalMessages`. They are APPLIED by
`FCONTEST.ApplyContestDigitalMessages` at the foot of FoundContest AND at the end of both branches of
`uLogStore.RestoreDigitalMessageBank` (the restore wipes the Digital row, so set-up alone is lost). The writers skip a
latched key, so edited=1 rows survive and an unedited row follows a changed class default. `SendDigitalSPCall`
(logsubs1) is Enter's and F1's S&P call, the Digital exchange F1 or the old hard-coded line when empty, DE ENABLE
honoured. Framing: no `^`, no `>`, literal spaces, a leading CR LF on primary messages (bench item: fldigi and MMTTY).

## One path turns another program's ADIF into a logged QSO: `uInboundQso` (issue 45, 2026-11-22)

`ParseInboundADIF` (clear, `MainUnit.ParseSessionADIFRecord`, locate the call, DX QTH / prefix) and
`LogParsedInboundQso` (`CheckParsedInboundQso`: band / frequency defaults, **mode**, `ParametersOkay`
in its PRE-PARSED mode; then `LogContact`, the missing-field notice, the entry-field reset) are what
`uWSJTX.EvaluateLoggedADIF` and the N1MM listener both call -- NY4I: a data-source-agnostic parser,
one path, a future REST POST makes a third caller. **THE RECORD'S FIELDS ARE THE QSO (NY4I, 2026-11-25):** no ExchString is made from the QTH and
no typed-exchange parser runs (`ParametersOkay(..., aPreParsed = True)` skips the blank exit, the
on-deck / corrected call, the sent RST from text, the QTHString wipe, `ProcessExchange` and the
ExchString overwrite; the checks, band/mode/frequency, serial, report defaults for 0, country, DX QTH /
prefix and points still run). Before it a General QSO grid logged as the Name and RST_RCVD -12 as 599.
The import's resolved `DomesticQTH` stands (it was overwritten with the raw QTHString). A record that
lacks a field the contest needs is LOGGED and ONE status line names it
(`uExchangeHint.ContestMissingFieldsHint`, `SInboundLoggedWithout`; none for a contest that accepts a
blank exchange); a WSJT-X grid comment shown after it replaces it on screen. A field only inside
SRX_STRING (a contest whose `ApplyADIFImport` does not read it into its field) is no longer read: the
fix is that class's import, never a re-parse. `DeriveStateFromWSJTXGrid` writes DomesticQTH and
DomMultQTH from its own lookup. Pinned by `uTestInboundADIFRecord`. The
reader behind them is the file import's (`MainUnit.ReadADIFRecord`); only the tail differs.
Facts that bite: **never `ParseADIFRecord`** (the overlay's `CONTEST_ID` rewrites the log's contest);
WSJT-X's own work sits BETWEEN the two calls (operator-mismatch warning, `DeriveStateFromWSJTXGrid`)
and `sCallSentToWindow := ''` after; the unit **clears the entry fields** after a logged QSO (a
JTAlert-logged QSO wipes what the operator is typing -- the existing WSJT-X behaviour, now shared);
`InboundQsoMode`: the parsed mode, **Digital + `eData` with a Warn when the record's mode is unknown**
(WSJT-X used to pass `Digital` always; it only differs for a non-digital record); a dupe is logged
and flagged, never refused (NY4I: a refusal over UDP only hides a problem).

## The N1MM log listener: JTDX (TCP 52001), JTAlert / WSJT-X (UDP 2333) (issue 45, 2026-11-22)

`uN1MMLogEnvelope` is the framing (pure), `uN1MMLogListener` owns the two Indy servers.
**What the senders send (their source, read 2026-12-28, issue 493):** UDP 2333 from WSJT-X and JTDX is a
BARE ADIF record ending in `<eor>`, no envelope; TCP 52001 from JTDX is the `<command:3>Log <parameters:n>`
envelope, its count in characters, not bytes. A datagram may be either; TCP must be the envelope. Not
established: what JTAlert sends. With the native path (2237) on as well, one QSO arrives twice: the second
is logged and flagged as a dupe.
**OFF by default** (`ENABLE N1MM LOG LISTENER`, `Settings.Wsjtx.N1mmListenerEnabled`), bound to
`N1MM LISTEN ADDRESS` (`N1mmListenAddress`, default 127.0.0.1; a LAN address is an explicit choice).
Both live in the WSJT-X settings group because the WSJT-X / JTDX Preferences page edits them (placed
block, `uPrefsForm.PrefsPlacements`). **Applied once per Preferences Save (issue 528,
2026-12-23)**: `TPrefsForm.SaveStore` calls `N1MMLogListenerApply` ->
`TN1MMLogListener.ApplySettings`, as WSJT-X does, and never from a setter. Until
then it waited for a restart. The setup wizard edits neither setting. Each transport is opened
only when it is not open, so one whose port was taken is tried again at the next Save.
`UdpPort` / `TcpPort` are for the tests. Apply which does nothing when the enabled state and bound address are unchanged
(every Preferences save re-applies every setting and must not drop a sender); the object is created by
`N1MMLogListenerStartup` (`uProgramMain`, after the window) and freed by `N1MMLogListenerShutdown`
(`tr4w_ShutDown`, before the log closes). The handlers run on Indy threads and only copy: ADIF text on
a locked list, one `Application.QueueAsyncCall` per record, `Evaluate` on the main thread. `Stop`
(main thread, sockets down) logs every pending record -- **a QSO is never dropped**; the last resort is
a `LOST QSO` error with the ADIF. Receive-only (nothing is written back). UDP: one datagram is ONE
envelope; **two envelopes or two records in one datagram are refused and logged** (the stage-1 rule,
pinned in `uTestN1MMLogListener`). A bind failure goes to the log and `QuickDisplay`, never a dialog,
and the other transport still runs. `ReuseSocket` is left off on purpose (an N1MM already on 2333
reports a bind error). **Firewall:** nothing in code; a loopback bind raises no Windows prompt, a LAN
bind does, and anything on the LAN can then log QSOs into the contest -- say so in the manual. Never
run against a live contest log without a copy.

## The local UDP score (`dynamicresults`)

`logsubs2.BuildScoreUDPXml` / `PostScoreToUDP` feed N1MM-style listeners and WRTC's
local aggregators. **It is never suppressed by a contest's score-posting permission**
(NY4I, Q109: *"dynamicresults is perfectly fine for wrtc. That was its original
purpose"*) -- only the ONLINE builder (`uGetScores.BuildDynamicResultsXml`) and
HamScore ask the contest. The mode loop runs `CW to Both`: the ALL rows carry
qso/mult/point, and WRTC's HQ/country labels appear only there. Each `total` row is
its own mode's bands summed. Pinned in `uTestUDPDatagrams`.

**`<contestnr>` (contactinfo, contactreplace, contactdelete, lookupinfo) is
`uContestRegistry.ContestBroadcastNumber`, the only place** (Q108 S4,
2026-10-17): the legacy number for a legacy contest -- pinned, it did not move
-- else `256 + CRC32(the id) mod (2^31 - 256)`. N1MM's appendix defines it as
*"a unique number assigned to this contest instance in this database"*: local
to a log, no range, never a shared contest code, so any stable per-contest
number serves. Never write `Ord(...)` of a contest there again.

**A logged QSO's UDP record reads the RECORD, never the radio** (2026-10-25, NY4I).
`BuildUDPContact` sends `RXData.Frequency` (stored at log time) as rxfreq AND txfreq for
contactinfo and contactreplace; split TX is not recorded, so there is no separate TX
value. Band default only when the record's frequency is 0. A whole-log resend once put
the radio's frequency on 53 QSOs across four bands. Only `lookupinfo` (the call being
typed NOW) reads the live radio. `<operator>` is `RXData.ceOperator`. Pinned in
`uTestUDPContactXml`.

## `lookupinfo` goes out when the call is ACCEPTED (issue 573, 2026-12-26)

N1MM sends it on Space, which moves to the exchange; in TR4W that is Enter, or F1 in S&P (NY4I).
`MainUnit.BroadcastLookupForAcceptedCall` is called there and by Space, and sends ONE per attempt at a
call, because qsorder starts the recording at the latest one: `LookupSentForCall` holds the call until
the call window is emptied. A spot click always sends.

## Play recording asks qsorder, in the background (issue 575, 2026-12-26)

`uQsoRecording` (the question, the answer, the words) and `ui/lcl/uPlayRecording` (the act).
`GET http://127.0.0.1:<QSORDER PORT>/api/qso?id=&time=&call=`; `id` is the QSO's `<ID>` in
`contactinfo`. TR4W keeps no file name: qsorder may rename the file. Only an existing `.mp3` is
opened, and never while either radio transmits or CW is being sent; that is checked again when the
answer comes, up to 30 s later. Same computer only. Rows that share an id share a recording.

**A menu asks `TShortRecordings.Look`, never qsorder itself.** Not known is an answer: Play original
recording is hidden only when qsorder has said there is no short version, or there is no qsorder. One
question is out at a time, however often menus open; a late answer is kept for the next opening.

## A WSJT-X grid names a state only when it lies in ONE (issue 52, 2026-11-22)

`uGridLookup` holds the ARRL's `vuccgrids.dat` (v1.6, from TrustedQSL) COMPILED IN as a
generated include (1844 grids; BSD-style ARRL licence, notice in the unit header and
`docs/THIRD_PARTY_NOTICES.md`; regenerate with `tools/grids/gen_grid_state_table.py`; NY4I: grids
and state borders do not change). It replaced a table converted from WSJT-X's `grid.dat`. The
WSJT-X path has no call, so it asks the conservative `StateOfGrid` (one subdivision across all
entities: CN88 is ambiguous here); the ADIF export asks the per-entity `StateOfGridForEntity`.
The file lists edge-touching subdivisions, so more grids are ambiguous than in WSJT-X's file. A unique grid names its
state; **a multi-state grid infers NOTHING** (the file's order is not "mostly the first")
and the candidates are worded `possible states for EN61 are IL, IN and MI`
(`PossibleStatesComment`). `EvaluateLoggedADIF` calls `DeriveStateFromWSJTXGrid` before
`ParametersOkay`: it fills `QTHString` only when it is empty, the contest "takes a state"
(`WSJTXContestTakesAStateFromGrid`: domestic multiplier from a domestic file, not the
ARRL section list, exchange not itself a grid -- no contest declares "my QTH is a state",
so this is built from what they do declare) AND the contest's own table knows the state
(`DomesticQTHAndKeyOf`). The ambiguous-grid text goes to `QuickDisplay` and the log
because **a QSO has no comment field**. The grid is read from the raw ADIF text
(`ContestExchange` carries none). Pinned in `uTestGridLookup`. Not built: the ARRL-section
variant the issue mentions. The text is an English literal, not a resourcestring yet.

## MMTTY

**A launch that fails says why (issue 449, 2026-12-21).** `RunConsoleProgramAndWait`
returns the system's error number and text. The number is read off the end of
TProcess's own message (`LaunchErrorCode`), not from `GetLastOSError`, which may
have changed by then. 225 and 226 are Windows' antivirus answers. Off Windows
the child exists before the system refuses the file, so there is no error to read.

**MMTTY is out-of-process** — started through `uPlatformProcess.StartOwnedProgram`
(`uDigitalProgramLaunch`), not loaded as a DLL. That matters for one reason worth
stating: **it does not block the 64-bit work.**

**MMTTY REMOTE MODE (2026-12-17; UNBENCHED, nothing compiled by the agent that wrote it).**
Spec: `docs/Using the MMTTY Engine with your programs.md` (the original, wins) and
`docs/DigitalEnginesInterfaces/MMTTY/MMTTY Remote Engine Spec.md`. Three units, one seam:
`uMmttyProtocol` (PURE: both message enums, `TMMTTYShared`, the handshake as a state machine
`TMmttyHandshake`, the snapshot copy `MmttyCaptureShared`, the lParam / pair packers, `-h`),
`uMmttyLink` (the ONLY Windows part: the window, the registered message, the mapping, the
10 s clock, RXM_EXIT) and `uMMTTY` (the dispatch into the engine hooks). The engine seam is
still `TDigitalEngine`; **do NOT add the `uRttyEngine` / `CreateRttyEngine` the agent prompt in
`docs/DigitalEnginesInterfaces/MMTTY/` orders -- it would be a second seam.** Facts that bite:
- **The window is LCL `AllocateHWnd`** (a parentless hidden TOP-LEVEL window, so it receives
  `HWND_BROADCAST`; never `HWND_MESSAGE`, which does not). No hand-rolled window class. The remaining
  raw calls are `RegisterWindowMessage`, `PostMessage` / `PostThreadMessage` to a FOREIGN window,
  `GetWindowThreadProcessId`, `SetTimer` and the mapping calls; each has its reason in the unit header.
- **ORDER: window, then mapping, then launch with `-h<hex>`** (low 32 bits of the handle). The reply to
  `TXM_HANDLE` is `RXM_HANDLE` with OUR window, sent EVERY time (the original's sample line says
  TXM_HANDLE; its table and the D7 tree say RXM_HANDLE). An lParam is masked to 32 bits.
- **Shared memory is untrusted:** `ERROR_ALREADY_EXISTS` means another program's block -- never zeroed or
  read, the link runs without it; strings are bounded scans; `smpFreq` 0 never divides; the mapped pointer
  is never handed out (a snapshot is taken under a critical section on `TXM_LEVEL`, flags read first, copy
  once, clear a flag only for an array taken); unmap only after the process has exited.
- **PTT ownership is the setting DIGITAL MMTTY OWNS PTT PORT** (default OFF: TR4W keys PTT from
  `TXM_PTTEVENT` through `MmttyPttChangedHook` and tells MMTTY `comName = 'NONE'`; ON: comName empty, MMTTY
  keys its own port, TR4W keys nothing). **`'NONE'` is a TODO(verify)**: the original defines only the empty
  name; its one code sample (an older, smaller layout) uses `NONE`. A change while MMTTY runs is `MmttyLinkUpdatePorts`
  (rewrite + `RXM_UPDATECOM`, wired in `uSettingsEffects`).
- **`RXM_EXIT` cannot cover a hard kill of TR4W** (Task Manager, a crash that skips finalization): no code
  runs, MMTTY stays up. Every orderly path sends it (`StopDigitalProgramIfOwned`, `ExitProgram`, the link's
  finalization); `PostThreadMessage` is the fallback when MMTTY's window never reached us. A process TR4W did not
  start is never terminated. `RXM_ENBSHARED` (29) is INFERRED, not in the original's enum.
- **The engine extras** (profiles, panel, setup, suspend, TX delay, PTT timer, mark / shift / baud) are
  `TDigitalEngine` virtuals behind `Capabilities`; ask `HasCapability`, never "is it MMTTY".
- The RESO / LPF halves are REVERSED between the RXM and TXM directions in the original; kept as two
  separate packers with a TODO(verify).
- Tests: `uTestMmttyProtocol`. Bench: `tr4w/test/bench/bench_mmtty.lpr` (receive only; do not run it
  without the radio safe -- MMTTY may open its PTT port). Open items: `docs/BENCH_QUEUE.md`, "MMTTY remote mode".

The `MMTTYMODE` compile-time switch was **deleted 2026-08-18** (NY4I: *"the
boolean controls it now"*). It had been `True` for the life of this tree, so all
20 of its `{$IF}` blocks always compiled and one `{$IF NOT MMTTYMODE}` block never
did. Do not reintroduce a compile-time gate here.

**An address handed to the RichEdit is `LPARAM(@...)`, never `integer(@...)`**
(pointer audit P2, 2026-10-16). Three `SendMessage` sites in `uMMTTY` and
`uMMTTYForm` used `integer`, which is exact on i386 and, with the x86_64
image based at `$100000000`, would have handed RichEdit half the address of
`MMTTY.mmttyCF` / `mmttyTwoBytes`. `Lint-PointerTruncation` fails the build on
the integer form. RTTY text display has no automated oracle -- it is in
`docs/BENCH_QUEUE.md`.

## The QSO dispatcher -- ONE thread delivers to every outside program (2026-10-24)

**A LOGGED QSO'S MESSAGE IS POSTED ONLY AFTER THE LOG COMMITS IT (issue 347,
plan commit 4, 2026-11-22).** `PostLoggedQso` is gone: `LogContact`'s Prepare
calls `BuildLoggedQso` (`BuildQsoEvent` + no post; same inputs, read at the
same point, so the UDP text, the command-queue logger's command and the
HamScore body are the bytes they were), and Release posts it with
`QsoDispatcher.Post` after the write. A refused QSO's message is freed unposted
(the leg owns it until Release lets go of it just before the post; `Post` owns
it on every branch). A peer's QSO (`BROADCAST ALL QSOS`, HamScore) waits for
the commit too. `PostQsoEvent` (edits, deletes, Alt-Y) is unchanged:
`BuildQsoEvent` + `Post`. Durable loggers were already commit-gated.

**Why:** two QSOs in CQ WW SSB froze the main thread 2.7 s each (tr4w.log
`Milliseconds to send UDP...` = 2702 / 2680; the others 2-6 ms). External logger and
HamScore were off, so the UDP broadcast ran inline on the Enter key to a destination
named by HOST NAME. Indy resolves it on every send. The DNS cause is an inference (DNS
client log was off); the fix does not depend on it.

**UDP destinations resolve per send through the platform resolver (issue 148,
2026-10-28):** `LogCfg.SendUDPPayload` calls `uHostResolve.ResolveHostForConnect`
before `gUdpLock` and hands Indy the address (Windows: unchanged). Deliberately
UNCACHED (NY4I: staleness over UDP is silent; the OS resolvers already cache with
real TTLs). A failure raises and the broadcaster's per-destination containment logs
it and moves on. The lookup is inside the timed region, so the slow-send warning
still counts it.

**Shape (NY4I):** the main thread builds an immutable `TQsoMessage` and `Post`s it,
nothing more. `TQsoDispatcher` (own thread, bounded FIFO) fans each message to the
`TQsoSink`s in order: UDP, external logger, HamScore. A sink that is slow (> 250 ms, Warn
naming the sink; the broadcaster also names address:port) or raises is contained.

- **A message holds RESULTS, not state.** Whatever reads live state (Settings, contest,
  radio status, CTY, operator) is read by the BUILDER on the main thread and stored as
  text: `logsubs2.PostQsoEvent` / `PostLoggedQso`, `HamScorePrepareInfo/Delete`,
  `TExternalLogger.PrepareOp`. Those reads are NOT thread-safe (the contest object can
  be freed and rebuilt on any call) -- do not move a Prepare onto the dispatcher thread.
  The sinks' `Wants`/`Deliver` read only their own locked configuration
  (`UDPBroadcaster`'s swap-under-lock `Configure`) or hand a finished value to a queue
  (`SubmitOp`, `HamScoreSubmit`).
- **`UDPBroadcaster.SendNow` / `SendDirect` BLOCK and are for the dispatcher thread
  only.** It was `Send` and the rename is the guard: every old inline call stopped
  compiling. UDP from anywhere else goes `QsoDispatcher.PostUDP` / `PostUDPDirect`
  (score, radio -- from the poll thread --, rotor, lookup, PstRotator).
- **The Indy `udp` client is not shared:** `LogCfg.SendUDPPayload` holds a lock. The
  Test button (`TestDestination`) stays SYNCHRONOUS on purpose -- an operator asking
  "does this work", expecting the answer in the dialog -- and so waits behind a send in
  progress; it is not on the logging path.
- **Queue:** `QueueLimit` 256 counts DROPPABLE messages only (lookup, score, radio,
  rotor): at the limit the oldest droppable goes. A QSO-bearing message (new, edited,
  deleted) is NEVER dropped and Post never refuses it -- the full-log UDP resend and the
  HamScore resync post thousands; they grow the queue (~0.5-2 KB each). Drops are logged
  once per episode (ends when the queue empties). Order is global FIFO, so a stalled
  destination delays the ones behind it -- the price of one thread; the Warn names the
  destination if it ever matters.
- **Shutdown:** `ExitProgram` calls `QsoDispatcher.Shutdown(1000)` BEFORE freeing `udp`;
  `externalLogger` and the HamScore uploader are freed later and must outlive it. False
  means a sink is stuck: do not free what it uses.
- **Not a sink:** multi-op `SendRecordToServer` (multi-op-network; ordering and serial
  lockout).
- **HamScore re-send is the ONLY path to `<deletelog>`, and it asks (2026-10-29).**
  `MainUnit.HamScoreResyncWithConfirmation` (Tools menu AND the status window's
  button) shows a `QuestionDlg`: Re-send only / Delete and re-send / Cancel (default
  and Escape). Only "Delete and re-send" calls `HamScoreResyncFromScratch`. The
  button used to queue the `<deletelog>` alone, no prompt and no re-upload. NOT
  KNOWN: what the real server does with a re-sent QSO (replace or duplicate) --
  the code only shows the original `<ID>` is sent, and the comment at
  `HamScoreOnEdit` says the server tells new from edit by ID-already-seen;
  no RTC spec is in the repo. `QuestionDlg` custom captions must be ansi strings
  (`LclText`), never a UnicodeString, or its parser raises.
- **The HamScore window's text is `SHamScore...` in `uAppStrings` (issue 42,
  2026-12-29)**; the uploader decides from the server's `"Status"`, never from a shown
  text. Those are translated FORMAT strings used on the worker thread, and a bad one
  raises, so `DoCycle` puts the QSOs back in the queue before it words the status.
  Pinned with replaced resource strings in `uTestHamScoreStatus`.
- **Their own threads stay:** the external logger's `TSenderThread` does connect-per-
  command with retry/backoff; the HamScore uploader batches on a 2-minute cycle with
  retry. Neither exists merely to get off the main thread.
- Tests: `uTestQsoDispatcher` (stub sinks), `uTestUDPBroadcaster`, `uTestUDPDatagrams`
  (runs the dispatcher `Synchronous`).

## External loggers

| type | status |
|---|---|
| `lt_DXKeeper` | Complete |
| `ACLOG` (provider, `uACLogExternalLogger`) | Complete for NEW contacts (2026-11-08, issue 33): durable, Cloudlog shape; no edit or delete exists in the AC Log API |
| `lt_HRD` | **Incomplete** — the factory logs a warning on creation |

`lt_ACLog` and `lt_WRL` stay in `ExternalLoggerType` only as the legacy single-logger
setting's TOKENS (settings vocabulary, `uExternalLoggerMigration`); nothing delivers through
them, and `LogQSOToACLog` is deleted. DXKeeper (the old `TExternalLogger`) runs its own
`TReadingThread` / `TSenderThread` pair; the durable providers run a delivery worker.

**ACLog (issue 33, 2026-11-08; `docs/EXTERNAL_LOGGERS_DESIGN.md` "ACLog").** AC Log is the TCP
server (enable "TCP API Enabled", default port 1100). One connection per contact:
`<CMD><ADDADIFRECORD><VALUE>` ADIF `</VALUE></CMD>` CR LF, then a bare CR LF. Facts that
bite: **a CR LF anywhere in the line ends the command**, and `EmitADIFContact` ends its
record with one, so `ACLogAddFrame` drops the trailing pair and turns inner ones into
spaces; **no reply is documented, so a written command is a HAND-OFF** (`doConfirmed`,
marker `aclog:added`), never an acknowledgement (Edit QSO's delivery window words it "handed off (not
confirmed)": `RegisterExternalLogger`'s `aHandOffOnly`, set by ACLog and DXKeeper, read by
`uDeliveryStatusForm.DeliveryStateText`; a pending row with a code reads "retrying (code)"); connect failure is `doRetry` 60 s not paused
(AC Log closed), a failure after the connection was up is `doUncertain` paused; edit and
delete of a delivered contact fail visibly (`ACLOG_EDIT_UNSUPPORTED` /
`ACLOG_DELETE_UNSUPPORTED`). `ADDADIFRECORD` bypasses scoring and the dupe sheet, so this
targets AC Log, not the N3FJP contest programs. A provider may register a default port
(`RegisterExternalLogger`'s last argument; ACLog 1100, DXKeeper 52001) and the editor and
`SeedExternalLoggers` honour it. Pinned in `uTestACLog` (loopback TCP server, exact bytes).
Never run against a live AC Log.

**The Preferences External Logger page edits DEFINITIONS in its grid (issue 220,
2026-11-05; `docs/EXTERNAL_LOGGERS_DESIGN.md` is authoritative).** `uExternalLoggerGrid`
is the view over the Preferences working copy of `TExternalLoggerConfig`; the order
rules live in the config class, not the grid. Facts that are easy to get wrong:
**Order and Send new QSOs are one fact** (membership of `ActiveIds`; a dash is an
inactive logger, not a bug). **`ActiveIds` order IS the delivery order**, so every
reorder path (drag, Move up/down) must end in `ApplyOrder`. **The LCL starts a row drag
only from a FIXED column** (`gzFixedRows` in `grids.pas`), so Order is the fixed column;
a drag fires `OnColRowMoved` after the cells have moved, and the grid then re-maps its
own selected row, so a `Row :=` assigned inside the handler is applied twice (the
selection is put right in a queued call). The hidden Id column carries identity because
a dragged row carries its cells. `Definitions` is an owning `TObjectList`: reorder with
`Exchange`, never `Move`. **The Enabled column (issue 226, 2026-11-06) is that same
flag as a real LCL checkbox column** (`cbsCheckboxColumn`, cells `'1'`/`'0'`, no
`goEditing`): the click is the grid's own, on mouse RELEASE on the cell it was pressed on
(toggling regroups rows), and Space; a refused activation must `Refresh` or the box stays
ticked. It changes the Preferences working copy only; **Save applies it LIVE (issue 233,
2026-11-06)** -- `uExternalLoggerFactory.ApplyExternalLoggerConfiguration` from `SaveStore`:
`TExternalLoggers.ApplyConfiguration` (main thread) flips each service's flag and rebuilds the
delivery order (`FOrder`, ids, never indices), then `LogStoreStartExternalDelivery` starts a
just-enabled durable worker. **THE SET OF SERVICES CHANGES LIVE (issue 511, 2026-12-22), under
one invariant: a service, once added, lives until the composite is destroyed; Save adds and
RETIRES, it never frees or replaces.** The dispatcher thread reads ONE immutable table
(`TServiceTable`: id to service) swapped by reference under `FTableLock`; it lists every service
ever added, retired included, and superseded tables wait in `FOldTables` until `Destroy`
(never lock-free dynamic-array swapping: FPC cannot do that safely). `TExternalLoggers.Builder`
is the factory seam (tests install a stub); a changed destination builds a service under the
new `DeliveryId` and RETIRES the old entry (off, stops capturing, leaves `FOrder`, queue parked,
never sent to the new destination); a destination that RETURNS revives its entry (one service per
id, or two workers could share a durable queue); an added definition is built, a removed one
retired; a build that fails is remembered and shown ("Not sending: ...", `NotStartedReason`),
never a plain "On". Everything else (`FActive`, `FOrder`, which entries capture) is main-thread
only. Rule: off always applies, on only for a service that is not stale. **Stale** = its `SettingsStamp`
(provider + every field it reads, secrets hashed, Name/LogbookName out; NOT `DeliveryId`)
differs from the saved one AND it could not take the change. **A durable service takes it IN
PLACE (issue 393, 2026-11-28)** when the `DeliveryId` is the same (key, certificate box, Allow
insecure): `RefreshSettings` -> `ReadDefinition` (the ONE place a provider reads its
definition, used by its constructor too: **a new provider field goes there, never in the
constructor**) + `TakeCommonSettings` + `RetireWorker` + clear `FPaused`/`FReported`/
`FLocalNotice`/notice throttle (what a restart clears), and the composite moves `FStamps`.
Refused when `CredentialOf(definition)` is '' (ACLog returns its placeholder): that is what an
UNREADABLE vault secret looks like and must never replace a working key; a really cleared key
therefore waits for a restart, and SAYS so (`KeptReason` = `KEPT_KEY_EMPTY`, state
`elsOldSettings`, "Still using the old key"; `KeptOldReason` is the virtual that names it).
DXKeeper reads only address, port and name, so its `RefreshSettings` just takes the common
settings (a changed address/port is a new id and a new service); a REMOVED definition is
retired. Resync is disabled with the reason as the button's hint when the state cannot run it
(`ResyncUnavailableText`). `ApplyConfiguration`'s count is what Preferences says in a
`ShowMessage`, once per Save, from `ApplyNow` (not `SaveStore`, which Activate calls twice).
**`RetireWorker` is the one retirement** (SetActive off, watchdog, resync resume, refresh): the
worker is asked to stop and parked in `FStalled` (never joined on the main thread; the
in-flight delivery settles first), and `WatchdogTick` starts the replacement only if still
enabled -- no second worker beside a retiring one (a starting worker recovers every in-flight
row as interrupted). `DELIVERY_STALLED` is reported only when the WATCHDOG parked it
(`FGaveUp`). A worker holds COPIES of its key and settings; its only references back are the
`OnNotice` and `Watch.OnGiveUp` callbacks. **A worker that STOPPED on a failure of its own
(`DELIVERY_STOPPED`) is started again by the next logged QSO** (issue 311,
`RestartWorkerStoppedByAFailure`, from `AfterLogCommit`): a worker keeps one connection for its
life, and a log whose drive went away and came back leaves that connection dead, so before this
uploads stopped until a restart. Not a PAUSED worker (its code is not `DELIVERY_STOPPED`; a
restart would repeat the refusal every QSO), not a running one, not while one is parked in
`FStalled`. A permanent failure stops each new worker once per QSO, logged each time. Pinned in
`uTestExternalLoggers.LiveApplyTests`. Contacts logged while off are not backfilled. DXKeeper's in-memory queue keeps
draining after a switch-off. Pinned in `uTestExternalLoggers` (`RefreshInPlaceTests`, and
`LiveApplyTests`, including a dispatcher held open mid-delivery while Save applies). **The Connection column** is
`DeriveExternalLoggerState(enabled, known, snapshot, counts)` in `uExternalLoggerService`:
`StateSnapshot(deliveryId)` on the composite (keyed by DELIVERY id, so an edited
destination reads "not running"), the worker's `FillSnapshot` (locked `FStatusLock` fields:
busy, last outcome and code, halted -- never `TakeNotice`, which consumes the notice the
owner shows), `TDurableExternalLogger.FillSnapshot` (capture paused, setup required,
stalled), DXKeeper's queue depth. Main thread only. Old failed/uncertain rows are counts
in the text, not a Failed row. A CA-bundle-missing delivery is a RETRY, not a pause
(`ApplyNothingSent`); auth policy and URL refused halt the worker. The 5 s timer rewrites
State cells only (hidden ordinal column feeds `OnPrepareCanvas`; the selected row keeps the
theme colours). Removal leaves the vault and queued deliveries alone (design
doc). The single-definition editor is `uExternalLoggersForm`; the shared OK checks are
`ExternalLoggerConfigAcceptable`. The real drag, the popup and the modal editor are
bench-only (BENCH_QUEUE).

**A PROVIDER DECLARES ITS EDITOR ROWS; THE EDITOR NAMES NO PROVIDER (issue 227,
2026-11-06).** The `lcf*` flag set is gone. `RegisterExternalLogger(id, name, ctor,
declarer)`: the declarer fills a `TLoggerFieldList` (`AddText/AddPort/AddSecret/
AddChoice`, and since issue 256 `AddCheck` / `AddVerifyServer` for a yes/no box), built afresh on every `CreateFields` because captions are resourcestrings
(a copy made at registration is never translated). `ExternalLoggerDefinitionError`
reads the same list: required text, port range, and a choice needs its value AND
`Account`; a secret is never required (a locked vault leaves it empty and the logger
must still start), and neither is a check box (either answer is valid). A registration is a class owned by the registry. Facts that bite:
**A QSO LOGGED WITH NO RADIO FREQUENCY NO LONGER FAILS WRL'S REQUIRED `FREQ`** (2026-11-24): `uADIF.EmitADIFRecord` writes the band's default for the mode (`uBandFrequency`) with `APP_TR4W_FREQ_ASSUMED=Y`, and every ADIF-built payload (WRL, Club Log, QRZ, Cloudlog, DXKeeper, ACLog) carries it. A band with no default still takes the existing "no frequency" path. The UDP `BuildUDPContact` has its own band default and is separate.
**WRL's account id and logbook id are never fields.** The logbook is a CHOICE
(`LF_LOGBOOK` with `LF_LOGBOOK_NAME` beside it); the loader (`LoadWRLLogbookChoices`,
over `uWRLClient.WRLReadAccountId/WRLReadLogbooks`) runs
on a worker thread on a private copy of the definition and derives `Account` from the
key's uid. **The editor writes that account only when the operator picks or the key
changes** -- a hand-typed or migrated account is part of `DestinationFingerprint`, so
refreshing a list must not move the queue. `LogbookName` is display only and OUT of the
fingerprint (pinned with a literal `DeliveryId`). **There is no WRL setup dialog and
no provider setup action in the EDITOR (issue 231, NY4I)**; the editor's own
load/Refresh validates the key. Do not restore `uWRLSetupForm` or `WRLSetupAction`.
**A logbook is created from the logger row's right-click "Create logbook..." (issue 358,
2026-11-22, NY4I posted the API on the issue):** `TWRLClient.CreateLogbook` is back, a NEW
shape (`POST /v1/logbooks`, body `name` + `defaultCallSign` only, id from `data.id`,
errors branched on `error.code`), pure decode `WRLDecodeCreateLogbook`, off-main-thread
through `StartWRLCreateLogbook` (a ticket polled by the grid's timer, `uUrlTest`'s shape).
An unreadable 2xx, a 5xx or a lost answer is UNCERTAIN: never retried, the operator is told
to look at the WRL site first (a second POST may make a second logbook). The id is stored in
the Preferences WORKING COPY (`Logbook`, `LogbookName`, `Account` when empty); Logbook is in
the fingerprint and stamp, so a replaced logbook asks first and, at Save, a NEW service
takes it while the old one is retired with its queue parked (issue 511). The default name is `uWRLLogbookSuggest`. Never run against the real
service by an agent (BENCH_QUEUE). A provider declaring more than `EXTERNAL_LOGGER_MAX_FIELDS` rows fails a test. Pinned
in `uTestExternalLoggerFields`.

**THE EDITOR'S ROWS ARE ANCHORED LEFT AND TOP ONLY, AND THE EYE ANCHORS TO ITS EDIT
(issue 231).** `BuildRow` creates each row panel at its default 170 wide and Align
stretches it to 670; a control with `akRight` moved by the whole 500, so the key's eye
sat over its box (measured gap -500) and the Logbook drop-down's arrow and Refresh were
pushed out of the row. `uPasswordReveal` now anchors the button's sides to its EDIT
(`AnchorSideLeft` at the edit's right, top and bottom to the edit's), not to the
parent, so it follows whatever the edit does. A test that streams a form and never
shows it cannot see this: `uTestPasswordRevealLayout` SHOWS the editor and the input
prompt off screen and measures. The row captions and heights are 96-dpi pixels,
unmeasured at 150%.

**Only the reading thread may call Indy's `Connected`** (2026-10-25, after the
network-radio hang a4866344): it does a select plus a BLOCKING recv, so from any other
thread it can hang for ever or steal the reader's bytes. A bare `Disconnect` is
`Disconnect(True)` and asks `Connected` first. Everywhere else: `IndyLinkIsOpen`
(`uIndyLink`, fields only) and `Disconnect(False)`; give the client an IOHandler it
owns (`uIndyLink.IndyLinkOwnHandler`) because Indy frees a managed one on a failed
Connect. **DXKeeper never uses the persistent `socket`**: `TExternalLogger.DeliverCommand`
opens a local client per command on the sender thread (its sole owner, no reader), so
`client.Connected` there is legal -- keep it that way. Nothing calls the base
`Connect`/`SendToLogger`/`IsConnected` in production today (ACLog/HRD are stubs and
`LookupCallsign` has no caller); the rule is for the day they do. Pinned in
`uTestExternalLoggerSocket`.

**ONE CONNECT AT A TIME, AND RECONNECTION IS THE READER'S JOB (2026-10-26, #102).** Every
connect goes through `ConnectGuarded` (`FConnectLock`): it returns at once if
`IndyLinkIsOpen`, and refuses (-4) a non-reader caller while a reading thread exists. The
reader reconnects through `ReconnectFromReader` (same lock, RAISES so its back-off still
sees the exception). `DoSocketConnect` is the single protected seam where the socket's
`Connect` is called -- a test counts attempts there. The timeout is
`uIndyLink.INDY_LINK_CONNECT_TIMEOUT_MS` (5000; Indy's `ConnectTimeout` is MILLISECONDS --
it was 10). `TFactoryRadioBase.Connect` still has its own literal 5000. Not pinned: the
reader-exists refusal (needs a live reading thread against a peer that stays up).
`TExternalLogger.LookupCallsign`'s DXKeeper arm called ITSELF until #101; it queues through
`QueueSingleCommand` like every DXKeeper command (never the persistent socket), and the
unsupported types return -1 -- assign `Result` on every path (`-gt`). Pinned in
`uTestExternalLoggerLookup` (a recording `DeliverCommand`).

**`TExternalLoggerBase.Destroy` was `overload; virtual`, hiding `TObject.Destroy`**, so
`FreeAndNil(externalLogger)` ran no destructor: no `ShutdownDrain`, queued QSOs lost at
exit unreported. It is `override` since 2026-10-25.

**This is the OLDER factory shape** — a `case` in one class function
(`TExternalLoggerFactory.CreateLogger`) raising
`EExternalLoggerFactoryException`, not the radio factory's self-registration
registry. **If it grows, move it toward the registry pattern rather than extending
the `case`.** That is the standing instruction, not a suggestion.

Note `TReadingThread` here owns its own `radioWasDisconnected` flag and holds no
radio reference — do not reach for a radio from inside it.

**A worker that notifies its owner by callback dispatches it UNDER the lock that
`ForgetOwner`/detach takes (WRL, peer review R1, 2026-11-04).** A stalled worker is not
joined at close, so it outlives its owner; copying the callback and calling it after
releasing the lock leaves a call in flight that detach cannot revoke. The callback only
queues work (`Application.QueueAsyncCall`), never waits on the main thread (detach may be
holding the main thread at that very lock) and never re-enters `TakeNotice`.
`RemoveAsyncCalls` runs only AFTER detach has returned. Pinned by
`TWRLDeliveryTests.TestNoticeForgetOwner`; rule also at the head of `uWRLWorker.pas`.

**The HamScore score tick publishes only from a successful read (R2, 2026-11-04).**
`CalculateTotals` returns False WITHOUT raising when the log source will not open, after
zeroing the totals; building XML from them posts a zero score. `uScoreBreakdown.RebuildScoreXml`
(seams for the read and the build) decides; a failed read keeps the last XML, leaves the dirty flag set, and warns once per
streak. A successful read of an empty log still publishes zeros.

**Tools > Correct Station Facts (issue 223, 2026-11-22) is an EDIT of every
changed row, to every destination.** The durable loggers (Club Log, WRL, ...)
are captured INSIDE the store's one transaction
(`uLogStore.LogStoreCorrectStationFacts` calls `CaptureSavedQso(rowId, False)`
per row of ours, exactly as `UpdateQSOAtIndex` does), so their replacement is
atomic with the change. After the commit and `RescoreLog`,
`uEditQSO.AnnounceStationCorrection` posts `PostQsoEvent(qmEdited, ...)` per
row (UDP replace, HamScore, a non-durable logger such as DXKeeper; never for an
X-QSO). A peer's (`assumed`) row is not delivered from this station. A large
log is one replacement per row: the confirmation shows the count.

## Mode names on the wire (2026-10-23)

**Never send `VC.ExtendedModeStringArray` to another program** -- `DATA`,
`CW-R`, `FM-N`, `D-STAR`, `NoMode` are TR4W's own spellings. Two answers, one
each:

- **ADIF text** (export, the DXKeeper external log): `uADIF.ResolveADIFModeSubmode`.
- **N1MM-format XML** (the UDP contact broadcast, RadioInfo):
  `uN1MMMode.N1MMModeName` -- N1MM's name where it has one, else ADIF's;
  generic data is RTTY; SSB is USB/LSB by frequency (60 m USB).

Both are `array[ExtendedModeType]` tables, so a new mode fails to compile until
it has a row. Pinned in `uTestN1MMMode` and `uTestUDPContactXml`.

## Gone — do not restore

**MixW was deleted 2026-09-05** (NY4I: *"you can remove all traces of mixw. I
confused it with a different program"*). It was never working code: the whole unit
body sat inside `{$IFDEF MIXWMODE}`, a define that existed **nowhere** in the
tree, and defining it would not have helped — the var block was commented out and
`tw_MixWWINDOW_INDEX` was never declared. `SendMessageToMixW` compiled to an empty
procedure and its six live callers did nothing.

## The URL Test button: `uUrlTest` (issue 251, 2026-11-09)

Preferences > Online scoring tests the HamScore, score Posting and score Reading URLs. NY4I's
rules: **a 200 is success; anything else is DISPLAYED (status or reason), never judged** -- the
words are "Answered 200", "Answered 404", "No answer: ...", never invalid / bad / failed (a test
loops every `THttpFailure` for those words). Read-only: one GET through `THttpRequest` with
`AllowInsecure` (the real uploads allow http), redirects followed, no credentials, no body, the
text in the box (untrimmed, as a real upload sends it). **Not `HttpGetText`**: that treats any
non-200 as a failure. **Never show `FailReason`**: for a refused scheme it says "bad URL", and the
TLS ones are multi-line dialog text; `UrlTestText` (pure) picks one sentence per kind
(resourcestrings `SUrlTest*`) and appends `THttpRequest.ErrorDetail` (the transport's own words,
scrubbed of the request's credentials) in parentheses. `THttpWireResult.FinalURL` /
`THttpRequest.FinalURL`: set only when a followed redirect ended elsewhere (generic: `OnRedirect`,
resolving a relative Location itself; WinHTTP: `WINHTTP_OPTION_URL`, unbenched). The worker is a
`FreeOnTerminate` thread holding an `IUrlTestTicket`; nothing is joined. The distinct failure
sentences mostly cannot occur while redirects are followed (a transport claims "nothing sent" kinds
only with `FollowRedirects` False); `docs/HTTP_TRANSPORT_DESIGN.md` section 11 has the table of
what each transport is expected to say. Pinned in `uTestUrlTest` and `uTestHttpTransport`
(`FinalURL` over loopback, both transports).

## The score POSTING URL default, and a POST across a redirect (issue 253, 2026-11-09)

**A score post that gets no reply in time says "Timeout" (NY4I, 2026-11-28).**
`uGetScores.ScorePostTimedOut`: the generic transport reports a read that times out only as `hfOther`,
so the elapsed time against the request's `IOMs` decides. **The 30 s limit stays:** NY4I ruled a slow
reply is most likely the server's issue and the next post replaces a lost score, so no retry or longer
wait is to be built. (One replay that day was answered 200 after 135 s.)

`SCORE_POSTING_DEFAULT_URL` = `https://contestonlinescore.com/post/` (trailing slash; the server
answers 301 to it from `/post`). The former default `post.contestonlinescore.com` serves an
expired self-signed placeholder certificate and could never verify; a saved copy of exactly
`SCORE_POSTING_OLD_DEFAULT_URL` is moved once by `TScoreSettings.MigrateOldDefaultUrl` (called at
the end of `TR4WSettings.FromJSON`; published flag `PostingUrlDefaultMigrated`, command name
`SCORE POSTING URL DEFAULT MIGRATED`; the HamScore mechanism of issue 250). Any other saved value is
kept. **A POST IS NEVER REDIRECTED (issue 255, NY4I, 2026-11-19).** Measured earlier
(`Test_APostAcrossARedirect`), the transports disagreed: generic kept POST and body on
301/302/307/308, WinHTTP turned 301 and 302 into a body-less GET. NY4I: never follow a redirect on a
POST, report it, ask the user to file a GitHub issue. `THttpWireRequest.MayFollowRedirects` (False for
POST whatever `FollowRedirects` says) is asked by BOTH transports, so a POST's 3xx comes back as the
answer with `THttpWireResult.Location`; `THttpRequest.Send` turns it into `Failure = hfPostRedirected`
(`StatusCode` kept, `NothingSent` False, `FailReason` = `SPostRedirected` naming status and target and the
issues page) ONLY for a caller that asked to follow (`THttpPost`: score post, HamScore, SCP). **Club Log,
WRL and Cloudlog are the exception (NY4I, 2026-11-19): they set `THttpRequest.RepostOnRedirect`** and
`Send` repeats the same POST (body, headers) at the Location, decided by the pure
`uHttpTransport.DecideRepost`: 301/302/307/308 only, at most `REPOST_MAX_HOPS` (3), never 303 (the result
is at that address), never https to http, never another host or port (the key is in a header or, for
Cloudlog, the body), never an address with credentials; a refusal is `hfPostRedirected` with the 3xx
status kept (Club Log/WRL uncertain, Cloudlog `CLOUDLOG_REDIRECT`), and a repeat that fails before a byte
left is also made `hfPostRedirected` with status 0, never "nothing sent", so nothing retries it as unsent.
The loop is in `Send`, not a transport, so both transports match. Do not give another caller the flag
without asking. The score post shows the text in the
Get Scores status; HamScore and SCP carry it in their log / `errorResult`. GET redirects and the
https-to-http refusal are unchanged. `docs/HTTP_TRANSPORT_DESIGN.md` section 12.
Never point a posting URL at an address that redirects while WinHTTP can be the transport.

## What the HTTP layer logs, and TLS that cannot start (NY4I, 2026-11-05)

**The URL is logged; the secret never is.** `uHTTPDownload` writes method, URL, exception class
and message for every failed request, credentialed or not, and one DEBUG line per request (tag `[HTTP]`; method, URL, headers, body -- what we send, never what we receive)
(secrets are a fixed `********`: `POST <url> Authorization: Bearer ********`). The older rule -- log nothing about the URL
or exception of an authenticated request -- is gone. What replaced it is `ScrubSecret`: the
bearer token and the form password (raw and URL-encoded) are scrubbed out of ALL of it, because
a server's error text can echo what we sent. `MaskSecret` is the one mask. A new log line in that
layer for a credentialed request goes through them; `uTestHttpSecrets` captures the Log4D output
and fails if the fake token appears.

**TLS that cannot start is a proven pre-request failure.** `THttpRequest.TlsUnavailable` is set
when https was asked for and `EnsureOpenSSL` said no: no byte was sent. Club Log and WRL map it
to `doRetry` (`CLUBLOG_TLS_UNAVAILABLE` / `WRL_TLS_UNAVAILABLE`, 300 s), NOT `doUncertain`.
The diagnostic goes to the log once per distinct text. `EnsureOpenSSL` is locked (workers call
it) and on Windows retries a failed load after 30 s; Linux/macOS keep the first answer. The test
seam is `SetOpenSSLForcedUnavailable`.

**A missing or unreadable CA bundle is the same class (issue 221, 2026-11-05).**
`THttpRequest.TrustBundleMissing` is set when `ApplyTLSVerification` refused and
`uTLSTrust.TrustBundleUsable` is False (`TlsUnavailable` stays False; `Send` resets both at its
top). Club Log / WRL map it to `doRetry`, 300 s, `CLUBLOG_CA_BUNDLE_MISSING` /
`WRL_CA_BUNDLE_MISSING`, status 0. **Search order** (`TrustBundlePath`, the one resolver for the
existence check, the handshake's `CertCA.FileName` and the messages): the data directory
(`DataFilePath`, the working directory on Windows), then `uAppPaths.BesideProgramFilePath` (the
exe's folder; macOS Resources, which is the data directory already). First USABLE file wins
(exists and opens); which place answered is logged once (`[TLS] CA bundle: <path> (<tier>)`). The
"REFUSING" Error line is latched per distinct reason. **The operator is told once per service per
session:** the client puts `uTLSTrust.TrustBundleAlertText(service)` (resourcestring
`SCaBundleMissingNotice`; '' after the first) in `TExternalDeliveryResult.OperatorNotice`, the
worker passes it to `Notice`, and the owner shows it on the main thread through its
`QueueAsyncCall` path (`TDurableExternalLogger.ShowDeliveryNotice`, which shows one notice per
owner, `FReported`, through `QuickDisplay`: NON-MODAL, NY4I 2026-11-08, "no modal errors", after
an ACLOG_EDIT_UNSUPPORTED box interrupted a live contest). Nothing visible is touched from the worker. Seams:
`SetTrustBundleFolders`, `ResetTrustBundleLatches`. NOT done (issue 221 remainder / 224): an OS
trust-store fallback and a platform transport. The other HTTP callers (version check, CTY, POTA,
HamScore, SCP) only read `FailReason` and are unchanged.

**THE WIRE IS A TRANSPORT BEHIND `uHTTPDownload` (issue 224, S1a, 2026-11-05;
`docs/HTTP_TRANSPORT_DESIGN.md` is authoritative).** `uHTTPDownload` is the SHARED layer: verbs,
`THttpRequest`, scheme and bearer policy, the verify-or-not policy, ALL logging and scrubbing.
`uHttpTransport` is the contract (failure kinds, wire request/result, `NothingSent`, the
registry); `uHttpTransportGeneric` is the FPC `TFPHTTPClient` + OpenSSL + `uTLSTrust` path that
used to be written out in `uHTTPDownload`. Rules that are easy to break:

* **A transport never logs a URL, a header, a body or an exception message.** It returns them in
  the result; `uHTTPDownload.RunTransport` scrubs and logs (the once-per-reason latches live
  there). `Test_TransportErrorTextCannotReachALogOrTheOperator` pins it with a fake whose error
  text echoes the token.
* **`NothingSent(kind)` is the ONE place that says a failure proves no byte left.** The generic
  transport can prove only `hfTlsUnavailable`, `hfTrustUnavailable` and
  `hfVerificationUnavailable` (all before the connection); anything raised once the client is
  moving is `hfOther` / `hfTlsLibraryFault` / `hfResponseTooLarge`, "may have been sent". Do not
  promote an exception to a nothing-sent kind because it looks like a refusal.
* **Selection is by the SETTING, logged, and there is NO per-request fallback** (non-idempotent
  POSTs). `ActiveHttpTransport(aPolicy)`: `uHTTPDownload.TransportPolicy` reads
  `network.httpTransport` (`generic` default, `auto`, `platform`) and the registry, which knows no
  setting, maps it; blank or unknown is generic. It re-decides, and logs `[HTTP] transport: <id>
  (setting: <v>)` again, only when the policy VALUE changes (the startup CTY download runs before
  settings load, so "once" would have locked in the default). A failed request never re-decides.
  Tests that must not depend on a platform transport name `TGenericHttpTransport` or install a
  `TFakeHttpTransport` with `SetHttpTransportForTest`; `uTestTLSRefusal` and `uTestHttpSecrets`
  run against the default setting, which is generic. A registry test must take the REAL WinHTTP
  transport out (`HideRealPlatformTransports`): it is registered preferred in the test binary.
* **The Windows transport is `uHttpTransportWinHttp` (issue 224 S2, 2026-11-09; unbenched, NOT the
  default; S2b flips the default after the bench).** Static `winhttp` unit (NY4I's decision).
  Facts that bite: **never call `WinHttpSetTimes`** (the real export is `WinHttpSetTimeouts`; a
  static import of a missing name stops the program from starting); timeouts go through
  `WinHttpSetOption` and **WinHTTP rounds them UP to a multiple of about 4 s** (measured), and
  `WinHttpSendRequest` did not return until the server answered; so **every timeout is
  `hfIOTimedOut`**, and name, connect and certificate kinds are claimed "not sent" only when
  `FollowRedirects` is False. It builds Basic by hand, switches off cookies and auto-authentication,
  never enables decompression, and refuses https-to-http through WinHTTP's own redirect policy. The
  same contract suite runs against both transports (`uTestHttpTransport.RunContract`); TLS, proxy,
  connect timeout and the downgrade are BENCH_QUEUE items.
* `THttpRequest.TlsUnavailable` / `TrustBundleMissing` are properties over `Failure`, readable
  and writable (stubs assign them). `AcceptAnyStatus` and `HasBody` on the wire request exist to
  keep the Get verbs (`[200]` only, no body) and `Send` (any status, always a body stream, so
  `Content-Length: 0`) byte-identical to what they were.
* **Club Log and WRL classify by `NothingSent`, through ONE function:
  `uExternalDeliveryClient.ApplyNothingSent`** (S1b). Do not read `TlsUnavailable` /
  `TrustBundleMissing` in a client again. Table in the design doc (S1b as built): TLS, bundle and
  verification-unavailable are retry 300 s (`*_TLS_UNAVAILABLE`, `*_CA_BUNDLE_MISSING`,
  `*_VERIFICATION_UNAVAILABLE`); the bearer gate is a PAUSED retry (`*_AUTH_POLICY`); plaintext
  or no scheme is a PAUSED failure (`*_URL_REFUSED`); any other proved kind is `*_NOT_SENT`.
  **The CA-bundle `OperatorNotice` is raised for `hfTrustUnavailable` and no other kind**
  (`uTestNothingSent` loops every kind). A failure that may have been sent keeps its old
  answer (uncertain for a POST). Pinned in `uTestNothingSent`.
* The Get verbs FOLLOW redirects (pinned by `Test_AGetStillFollowsARedirect`). NY4I (2026-11-09):
  NO redirect policing in code (S1c not done; a separate pre-release URL-validity check is its own
  issue); WinHTTP's default policy already forbids https to http. No macOS transport exists yet (S3).

## Verify the server's certificate, per destination (issue 256, 2026-11-09)

**A certificate is verified only when the global master (`network.verifyServerCertificates`)
AND the destination's own choice are both ON -- decided in ONE place, `uHTTPDownload.VerifyWanted`.**
Global OFF verifies nothing, as before; global ON lets one destination opt out for itself. The choice
only LOWERS verification and is read only for an https URL (a plain http:// request ignores it, and
question 12's plain-http rule is untouched: nothing else was needed here). A request that cannot be
verified when it is wanted still fails closed. `docs/HTTP_TRANSPORT_DESIGN.md` section 13 has the table.
Facts that bite:

* **A caller sets `THttpRequest.VerifyServer` (default True) and `.Destination` (the log name);
  never a wire field.** `RunTransport` takes both and the three download verbs pass `True, ''`.
  The opt-out Warn names the destination and the (scrubbed) URL; the master's own line is separate.
  Do not copy the decision into a caller or a transport.
* **External loggers:** `TExternalLoggerDefinition.VerifyServer` (JSON `verifyServer`, written only
  when False, a MISSING value reads True -- unlike `legacyWRL`). It is in `SettingsStamp`, NOT in
  `DestinationFingerprint`/`DeliveryId` (a toggle must not park the queue; pinned with a literal id).
  A provider declares it with `aFields.AddVerifyServer` (an `lfkCheck` field; Club Log, WRL, Cloudlog;
  never DXKeeper or ACLog, which are TCP). `CreateExternalLogger` copies it to the service
  (`TExternalLoggerService.VerifyServer`), `TDurableExternalLogger.StartWorker` to the worker, the worker
  to its client, and every client calls `StampRequest(request)` right after `NewRequest`. **Service,
  worker and client store it INVERTED (`FUnverified`)**: a field starts at zero, so an object nobody
  configured verifies. `LoadWRLLogbookChoices` takes it from the work copy, so the editor's Refresh sees
  what a delivery will.
* **HamScore:** `Settings.Hamscore.VerifyServer` (`HAMSCORE VERIFY SERVER`) -> `THamScoreUploader.VerifyServer`,
  set where the uploader is built (`HamScoreInit`). `PostToServer` is `protected` so a test drives the real
  request without a thread.
* **The score board has ONE switch, `Settings.Score.VerifyServer` (`SCORE VERIFY SERVER`), and it governs the
  Posting URL** (`uGetScores.NewScorePostRequest`, which the thread and the test share). The Reading URL is
  opened in a browser, never fetched by TR4W, so its Test button asks the master alone.
* **Neither setting is in `uCFG.SHARED_WITH_PEERS`** (pinned): a position's security choice is not pushed.
* **The Test buttons** pass the row's box (`TUrlTester(..., aVerify: TCheckBox, aDestination)`), read at the
  click; a toggle blanks the stale result.
* **A for-in over an untyped literal array of strings truncates to the first element's width**
  (`['CLUBLOG', 'CLOUDLOG']` gave `CLOUDLO`). Use a typed `array of string` constant. A test found it.
* NOT built and for NY4I: ~~Q12's plain-http credential choice~~ (built for Cloudlog / Wavelog only, 2026-11-24, see "Plain http is said, not logged"); help text for the two settings (now written in
  `help_en.po`, AGENT WRITTEN until reviewed); an OS trust-store option; a per-destination choice for the download verbs (CTY, TRMASTER,
  POTA, call history, SCP, version check obey the master alone).

## Cloudlog / Wavelog provider (issue 204, 2026-11-07)

**Its failures are said in words (2026-11-24).** A Cloudlog served through index.php answered 404 and the operator saw only `CLOUDLOG_HTTP_404`. `uExternalLoggerActions.DeliveryFailureReasonText` (the ONE code-to-words mapper: Connection column, Edit QSO's "failed: ...", `uExternalDeliveryWorker`'s pause log line) now maps every `CLOUDLOG_*` code (resourcestrings `SLoggerWhyCloudlog*`; 404 says "end the address with /index.php"). The worker's pause line used to blame credentials for every pause; it now reads `Delivery paused (CODE): words`. A 401 is split by the body's JSON `reason` (`CloudlogUnauthorizedCode`): `CLOUDLOG_STATION_NOT_OWNED` / `CALLSIGN_MISMATCH` / `KEY_REJECTED`, else `CLOUDLOG_UNAUTHORIZED`. The Station profile is normally a station location's NUMBER; the editor shows an advice note (never a refusal) for a non-numeric value (`CloudlogProfileLooksWrong`). **The editor's "Find..." button (2026-11-24)** lists `GET <base>/api/station_info/<key>` as a pick list and puts the chosen `station_id` into the Station profile TEXT row (kept a text row: a choice row needs an Account Cloudlog definitions lack). The provider declares `TLoggerFieldDescriptor.Finder` (the choice `Loader`'s shape; a non-empty result is a SENTENCE, not a code); `TCloudlogClient.ReadStations` does the one GET on the editor's unsaved values, `CloudlogParseStations` / `CloudlogFindOutcomeText` are pure. **THE KEY IN THAT PATH IS MASKED BY VALUE, in the one place every request passes**: the request names it as `Password` (no Username) with `Sensitive`, so `THttpRequest.Send` scrubs it out of every URL and error text it logs, and `FinalURL` (scrubbed since this change); build the path with `uHTTPDownload.EncodeUrlSegment`, the encoding `ScrubSecret` also searches for, never another encoder. Refuse an empty key first (`ScrubSecret('')` masks nothing). Do not use the GET verbs (`HttpGetText`): they pass no secrets. Never `ApplyNothingSent` from the editor: it consumes the once-per-session CA-bundle notice. Pinned in `uTestCloudlog` (`Test_Find*`); unbenched against a real server (BENCH_QUEUE).

`uCloudlogClient` + `uCloudlogExternalLogger` (provider id `CLOUDLOG`, linked from
`uExternalLoggerFactory`'s uses clause like Club Log, not from a `.lpr`). Fields: address
(`LF_URL`), API key (secret), station profile id (`LF_LOGBOOK`); address and profile are in the
fingerprint. Facts read from the Wavelog and Cloudlog sources (Api.php, Logbook_model.php), never
run against a live server:

* **THE KEY IS IN THE JSON BODY, NOT A HEADER.** `BearerToken` is the wrong field (it makes an
  Authorization header and the bearer gate). The client sets `Password := key` with NO `Username`,
  plus `Sensitive`: `uHTTPDownload` scrubs Password from every log line (the `[HTTP]` DEBUG line
  carries the body) and the transport only sends basic auth when Username is set. Pinned in
  `uTestCloudlog` through the real `Send`.
* **A 201 does not prove an import.** Cloudlog answers 201 with `imported_count` 0 for a duplicate;
  Wavelog answers 400 `abort`. The count (`imported_count`, or `adif_count` + `adif_errors`) is
  checked against the ONE record sent; a refusal is `CLOUDLOG_IMPORT_REJECTED`, failed, NOT paused
  (one contact). 401 and 403 halt the worker (the worker's own rule). 200 `status:failed` is a
  malformed request: failed and paused. 429 is `ApplyRateLimited` (lifted from Club Log, now shared).
* **NO EDIT, NO DELETE.** Both servers dedupe on call + minute + band + mode + station, so a re-POST
  is refused or, with a changed key field, adds a second row. An edit or delete of a contact that
  was delivered settles `doFailed` (`CLOUDLOG_EDIT_UNSUPPORTED` / `CLOUDLOG_DELETE_UNSUPPORTED`),
  `Pause` False, `Status` 0, nothing sent. A contact never delivered is created (edit) or cancelled
  locally (delete). **This breaks CLAUDE.md section 7's "changes and deletes are required for every
  implemented provider"; it is NY4I's decision, not an agent's.** A confirmed create has no remote
  id, so the local marker `cloudlog:created` stands in (the outbox refuses a confirmed create with
  an empty one).
* **https by default; plain http only by the definition's own "Allow insecure (plain http)" box (NY4I,
  2026-11-24; HTTP_TRANSPORT_DESIGN question 12's "explicit per-definition choice with a visible
  warning").** The certificate choice is the other box, under the global master (issue 256).
  See the plain-http section below.
* Response cap is 256 KB: the 201 echoes the whole ADIF back.

## Plain http is said, not logged (NY4I, 2026-11-24; Cloudlog / Wavelog)

tr4w.log said `[HTTP] refusing plaintext http://... the caller must pass AAllowInsecure` and nothing
else reached the operator. **There was no external-logger "allow insecure" setting at all**:
`THttpRequest.AllowInsecure` was set only by the score post, HamScore and the URL test. Now:

* **`TExternalLoggerDefinition.AllowInsecure`** (JSON `allowInsecure`, written only when ticked, a
  missing value is False; field key `LF_ALLOW_INSECURE`, only an explicit `'1'` is True). Declared by
  Cloudlog only (`TLoggerFieldList.AddAllowInsecure`, caption `SAllowInsecureCaption`), so `EXTERNAL_LOGGER_MAX_FIELDS`
  is 5. **In `SettingsStamp` (appended only when ticked, so every other stamp is byte-identical) and
  NOT in `DestinationFingerprint`/`DeliveryId`** (ticking a box must not park the queue; pinned).
  **A running logger takes it at Save (issue 393). The fix sequence is tick, Save, Resync.**
* Plumbed worker -> client: `TCloudlogExternalLogger` -> `TCloudlogWorker.AllowInsecure` ->
  `TExternalDeliveryClient.AllowInsecure` (zero = False) -> `StampRequest` sets
  `THttpRequest.AllowInsecure`. Not a service property (only Cloudlog declares it).
* **The editor says it once, inline:** while the address is plain http (`uHTTPDownload.IsPlainHttpUrl`,
  the one test) and the box is clear, `lblVerifyNote` shows `SLoggerPlainHttpNotice` (unencrypted,
  use https, or tick Allow insecure). It is a state, not a pop-up, never blocks Save and is not an
  `ExternalLoggerDefinitionError`. The Allow insecure box stays enabled over http (the certificate box
  is disabled there, as before).
* **The refusal is said at delivery time.** `ApplyNothingSent` splits `hfPlaintextNotAllowed` from
  `hfBadScheme`: `<PREFIX>_INSECURE_URL_REFUSED` (doFailed, PAUSED, as `URL_REFUSED` was) plus
  `OperatorNotice := SLoggerPlainHttpRefusedNotice`, which rides the existing worker -> `QueueDeliveryNotice`
  -> `ShowDeliveryNotice` path (once per owner per session, non-modal `QuickDisplay`). **Do not call
  `QuickDisplay` from the worker; the not-deliverable throttle is main-thread, capture-time only.**
  `uExternalLoggerActions.DeliveryFailureReasonText` (pure) turns any `*INSECURE_URL_REFUSED` into
  `SLoggerWhyInsecure` ("plain http not allowed (tick Allow insecure or use https)"), tried after
  `NotDeliverableReasonText` (which keeps its "'' for a refusal" contract); the Connection column
  (`ExternalLoggerStateText`) and Edit QSO's window (`DeliveryStateText`, "failed: ...") both use it.
  Club Log, WRL and QRZ get the new code and notice too (their URLs are https in practice; they have
  no box). A bare `URL_REFUSED` (no scheme) stays as it was. Pinned in `uTestNothingSent`,
  `uTestCloudlog`, `uTestExternalLoggerActions`, `uTestExternalLoggerFields`. Unbenched: a real
  http Cloudlog / Wavelog (BENCH_QUEUE).

## WRL real-time upload belongs to ONE contest log (NY4I, 2026-12-20; UNBENCHED)

`uWRLLogSwitch` holds the rule (`WrlShouldTurnOff`: an active WRL, a recorded previous file, a current file, `IsSameLogFile` false) and the step (`TurnOffActiveWrl`). `StartExternalLoggerFromSettings` runs it from the loaded store: the previous contest file is the store's `LatestConfigFile` (still last session's there; `uProgramMain` records this start's only after the main window exists), the current one `TR4W_CFG_FILENAME`. NO new setting or store field. WRL ONLY; headless runs (`tSilentExport`) neither save nor speak; a first run adopts silently.
It saves the switched-off state, logs a `[WRL]` Warn, and `TakeWrlSwitchedOffNotice` makes `uProgramMain` show `SWrlSwitchedOffForNewLog` once through `ReportStartupWarning` (skipped when unattended). Re-enabling is the operator's act (pick the logbook, tick Enabled); queued QSOs are untouched and Resync sends what was missed.

## The WRL API address is ONE function; `--wrl-api` is a developer switch, command line ONLY (NY4I, 2026-12-22; UNBENCHED)

`uExternalLoggerActions.WRLApiBase` is the address every WRL request is built from (`TWRLClient.Request`); `WRL_API_DEFAULT_BASE` is the only copy of the real one. `--wrl-api <url>` / `--wrl-api=<url>` (`uStartupArgs.WrlApiOverrideOf`, dropped from `PositionalArguments`, carried by `uOpenLogRelaunch`) overrides it for a mock server: read ONCE in that unit's `initialization`, validated by `CheckSiteUrl` (reuse it, never a second check), one trailing `/` stripped, a bad value refused (Error log naming it, real address kept). NY4I: "I really do not want a user to be able to change that" -- so NEVER a setting, a Preferences field or anything in `tr4w.json`. Never invisible: `uProgramMain.ReportWrlApiOverride` logs a Warn, and the WRL row's state text names the address (`LoggerStateTextFor`, `SWRLApiOverrideNote`). **A mock must be https**: the shared layer refuses a bearer token on http (`hfAuthPolicy`); that gate was not loosened. Details: `docs/EXTERNAL_LOGGERS_DESIGN.md`.

## The External loggers window (NY4I, 2026-11-24)

A standalone non-modal tool window (Windows menu, `menu_windows_externalloggers` = 10220 = 10199 +
`tw_EXTLOGGERSWINDOW_INDEX`; position kept as `ExternalLoggers` in the layout store). Rows, state
and buttons are pure (`uExternalLoggerStatusModel`: `BuildLoggerStatusRows`, `ExternalLoggerStateText`
-- LIFTED out of the Preferences grid so both windows word a state once --, `ResyncPreflight`,
`LoggerStatusCanResync`); the form is `ui/lcl/uExternalLoggersStatusForm`. It reads the SAVED
configuration (the settings file, re-read when its time changes: the Preferences working copy's
unsaved edits carry other delivery ids) and the running program through
`uExternalLoggerGrid.QueryExternalLoggerState` (the Preferences page delegates to the same
function). Resync is `uExternalLoggerResendUI.ResyncLogger` / `ResendQsosDialog`, lifted from the
grid unchanged (one implementation); Edit / add opens Preferences on the External Logger page with
the selected row selected (`ShowPreferencesAtExternalLogger`), the page's grid being the editor.
Refreshes every 5 s while showing. No keyboard accelerator (HamScore has none either).

## Call history download -- supercheckhistory.com (2026-11-08)

`uCallHistoryDownload`. **MANUAL ONLY**: the one caller is Help > Download call history for
this contest (`menu_download_call_history`); no timer, no open-time check, no per-QSO path --
the site blocks hammering. A conditional GET (`uHTTPDownload.DownloadFileConditional`, which
streams to a path the CALLER names and never renames) with the ETag / Last-Modified kept in
`<file>.meta`; the sidecar is trusted only while the file's size matches what it recorded (a
hand-edited file sends no condition). The body is validated (not HTML, 200 B..20 MB, >= 20 rows,
>= 50 % of rows prefill, not under half the old file's rows) BEFORE one-step replace
(`ReplaceFileAtomic`: MoveFileEx on Windows, rename elsewhere); on any failure the old file and
sidecar are untouched and no `.tmp` stays. The thresholds are unattended defaults for NY4I to rule
on. The job (`TCallHistoryDownloadJob`) is built on the MAIN thread by
`uCallHistoryDownload.NewCallHistoryJob` (called from the `ProcessMenu` arm; the contest is not thread-safe); the worker gets plain
values; the in-flight flag is main-thread only. User-Agent is `TR4W/<version>`. Tests use only the
fake transport and an `https://*.invalid` base URL; the real fetch is a BENCH_QUEUE item.
Pinned in `uTestCallHistoryDownload` and `uTestHttpTransport`.

## SuperCheckPartial upload (2026-10-25)

`uSuperCheckPartialFileUpload`. **The signature is over BYTES:** `SCPSignature(secret,
fileBytes)` = SHA-256 of the secret's ASCII then the raw file bytes (`SHA256OfByteArrays`);
`SCPEncodeBase64` encodes the same array. `string` is UnicodeString here, so the old
`Move` of N file bytes into a `string` made garbage and the server answered 400. Read the
file once as `TBytes`; never route file content through a `string`. A failed POST keeps the
server's body (`EIdHTTPProtocolException.ErrorMessage`) in `errorResult` and `tr4w.log`.
Pinned in `uTestSCPUpload` against a hashlib digest. **The transport is `uHTTPDownload.THttpPost`
since 2026-10-26** (no Indy HTTP/SSL left; Indy is Base64 only). Certificate checking is
`ApplyTLSVerification`'s and fails closed. **TEST THE BYTES THAT ARE SENT, not just the values
signed:** production got HTTP 400 "key must be a string at line 1 column 2" because
`TStringStream.Create(<UnicodeString>)` is UTF-16LE in FPC 3.2.2 (`{` #0 `"` #0). `SCPRequestBody`
builds the text; `uHTTPDownload.CreateWireBodyStream` (a `TRawByteStringStream`, never a
`TStringStream`) is the one place a body becomes wire bytes. `THttpPost.Send` returns True for a
non-2xx (Post allows every status): `StatusCode` + `Response` carry the refusal, and
`SendFile` puts both in `errorResult`. Tests run a loopback HTTP fixture, no internet.
`TSCPUpload.Destroy` is `override` since 2026-10-26 (#103; it hid `TObject.Destroy`, so
`scp.Free` freed nothing). It frees http, sslOpts, indyLog. The logger-less constructor path
(`FLogger = nil`) builds an scp.log appender and `Configure`s it onto the GLOBAL root: the
field is an `ILogAppender` (Log4D appenders are ref-counted; a class field plus `Free`
freed an object the root still held) and the destructor `RemoveAppender`s it. The logger
itself is hierarchy-owned: never freed here.

## DXKeeper leaves a delivery record too (2026-11-24, NY4I: a TCP destination appears even with no status)

DXKeeper is an in-memory sender with no outbox, yet Edit QSO's "External loggers..." window lists it.
Shape (no schema change, no DB on the sender thread): `TExternalLoggers.PrepareMessage` copies
`(ceQSOID1, ceQSOID2)` onto `TQsoExternalDelivery` for a NEW or EDITED QSO only; `SubmitOpFor` (new
virtual, default = `SubmitOp`) carries the key and the delivery id into the op; the sender thread's
`TExternalLoggerBase.OpSettled` hook (overridden by `TExternalLogger`) hands a `TExternalHandOff` value to
the main thread by `Application.QueueAsyncCall`; the relay calls `uLogStore.LogStoreRecordExternalHandOff`,
which upserts ONE `external_delivery` row (state `synced` = written, or `failed` + `DXKEEPER_*` code) in its
own short transaction. The key is the session pair, NOT the guid, because the guid does not exist when the
message is built; `(0, 0)` and a key naming no row write nothing. **Never `pending`/`inflight`** for a
hand-off (a pending row feeds `ExternalDeliveryCounts` and Preferences would show "Sending" for ever). A
dropped op (shutdown, logger switched off) writes nothing. Pinned in `uTestWRLDelivery.TestHandOffRecords`.

**DXKeeper failures are said in words, and Resync re-sends the failed ones (2026-11-25, NY4I: "it should have been clearer that DXKeeper was not up").** `DeliveryFailureReasonText` (the one mapper) words `DXKEEPER_NOT_DELIVERED / REPLACE_NOT_SENT / REPLACE_HALF_DONE`; `DeliveryFailureBriefText` is the short form for the Connection cell, which now appends `: <reason>` from `TDeliveryCounts.LastFailedCode` (newest failed row). The unreachable notice is ONE throttled `QuickDisplay` from the hand-off relay on the main thread (never the sender thread). **Resync for DXKeeper** is `TExternalLogger.ResendQsos`: only `failed` rows with those codes, never `synced` ones (DXKeeper cannot say what it holds, a second send may duplicate); queued with `QueueSingleCommand/QueueReplace(..., aSingleAttempt=True)` so the sender thread makes ONE attempt per QSO; the confirmation for a `HandOffOnly` provider is `ResendHandOffQsos` (no "Resend all"). The result counts QSOs handed to the sender, not arrivals. Unbuilt: an automatic retry every minute. Not run: the unit tests added for it. The External loggers window's Resync button caption and hint follow the selected row (`UpdateButtons`).

## A duplicate at the destination is a delivery, not a failure (2026-11-24, NY4I: "no harm to a duplicate")

WRL answering a POST with `DUPLICATE_CONTACT` is `doConfirmed` with RemoteId `wrl:duplicate` (`WRL_DUPLICATE_MARKER`; WRL's error body names no contact id, none is guessed), the QRZ precedent. `TWRLClient.Deliver` settles an edit or delete of a marker contact as a confirmed no-op, nothing sent. Old `failed` / `DUPLICATE_CONTACT` rows have no remote id, so a Resync requeues them and they settle. Club Log `duplicate` was already success; Cloudlog cannot tell a duplicate from other refusals (stays `CLOUDLOG_IMPORT_REJECTED`). No QuickDisplay for a duplicate. Pinned in `uTestWRLDelivery.TestDuplicateContact`.

## One bad QSO never pauses a durable logger; Resync resumes one that paused (2026-11-24, NY4I)

A QSO logged with frequency 0 (no `FREQ` in its ADIF) made `uWRLContact` raise `EConvertError`
inside `TDurableExternalLogger.CaptureSavedQso`, which treated it as a STORAGE failure and paused
WRL for the session. Now `PayloadFor(..., out aPayload, out aCode)` separates the two: the builder
refusing the QSO records a `failed` delivery row (`TExternalDelivery.RecordNotDeliverable`; code from
the pure `NotDeliverableCode`, `MISSING_FREQUENCY` and friends; payload emptied so the corrected QSO's
`Enqueue` always requeues it), logs the MESSAGE at Warn, shows one throttled non-modal `QuickDisplay`
line (once a minute, with a count) and carries on; only an exception from the savepoint / `Enqueue` SQL
or the facts read still pauses (ClassName-only log, gap marker). **Do not catch broadly around the
`Enqueue`/`RecordNotDeliverable` writes**: a failure there is storage. **Edit QSO's External loggers
window lists every configured logger** (`WithUnlistedLoggers` + `UnsentReasonToken`: `not sent: paused
(review needed)`, `switched off`, `not running`, `setup incomplete`, `not queued for this QSO`), so a
logger with no row never reads as "never tried". **Resync = the Resend dialog, as a `Resync` button
column on each Preferences row** (one implementation, `ResendQsos`); it creates rowless QSOs, requeues
failed ones from the CURRENT QSO data, never creates a contact that has a row, and RESUMES a paused
logger (deletes the gap marker in its savepoint, clears the pause, retires the stopped worker so the
watchdog starts a new one). The grid's columns are now Order, Logger, Provider, Enabled, Resync,
State, Id, StateKind (`LOGGER_COL_*`); the hidden-column rules index from `LOGGER_COL_ID`. Pinned in
`uTestWRLDelivery.TestNotDeliverableQso` / `TestUnlistedLoggersAreListed`. UNBENCHED: the button
column's real click and look (LCL), and WRL's reply to a corrected, re-sent QSO.

## Resync while a logger is switched off (issue 520, 2026-12-22)

A one-off batch, never a switch-on (`docs/EXTERNAL_LOGGERS_DESIGN.md`, "Resync while a logger is switched
off"). Facts that bite: `FEnabled` stays False for the whole batch, so `CaptureSavedQso` (new contacts)
and `AfterLogCommit` (normal worker) still do nothing for the logger; the batch has its own flags
(`FBatchPending` / `FBatchRunning` / `FBatchStopCode`, memory only, cleared by `SetActive`,
`RefreshSettings`, `LogClosed`) and its own drain-only worker (`DrainOnly`), started by `AfterLogCommit`
after the commit and reaped by `WatchdogTick`. `ResendQsos` with `DryRun` writes nothing (no savepoint) and
`LogStoreResendToExternalLogger` rolls back instead of committing. The provider switch is
`ResyncsWhileOff` on the service (False for the base, DXKeeper and ACLog) and
`ExternalLoggerResyncsWhileOff` in the registry (not HandOffOnly); `ResyncPreflight` /
`ResyncUnavailableText` take it. The destination text in the confirmation is built from the definition's
fields, never from a provider name. The tests use a stub client and a temp log
(`uTestExternalLoggers.OffResyncTests`); the dialogs are bench-only.

## What an upload leaves in the log (2026-11-28)

A Club Log test key looked like success, with nothing in the log to say
otherwise. Now the worker writes one `DeliveryResultLine` per attempt, and
`THttpRequest.Send` logs a POST reply's **status number** at DEBUG. NY4I's
2026-11-05 ruling stands for the HTTP layer: it logs no body, header or
reason phrase (`uTestHttpSecrets`). **The exception is a delivery that did not
succeed (NY4I, 2026-11-28: "log the error messsge of the external loggers"):**
`DeliveryResultLine` ends with `; server said: ...`. A new delivery client calls
`KeepServerMessage(request, Result)` before it frees the request, and names
every secret it sends as the request's `BearerToken` or `Password`, which is
what gets masked. A test-mode reply
raises `SClubLogTestModeNotice` once per client. A changed key applies at Save
(issue 393). Rows delivered in test mode hold the local marker
`clublog:test-mode`: they are `synced`, so a new key does not send them; a later
edit POSTs them as new (no DELETE first) and a later delete sends nothing.

## A Club Log 422 fails one contact (2026-11-28, CQ WW)

One 422 paused Club Log for the session: `TClubLogClient.Request` starts with `Pause` True and its
refusal arm never cleared it. Club Log's REST pages: 422 means nothing is stored and the request must
be changed rather than repeated; 401/403 mean stop sending. **Only a 422 to a POST no longer pauses**
(404, 409 and a 422 to a DELETE are undocumented and still do; a replacement refused after its DELETE
still pauses). Club Log also
says repeated refused requests can get an address blocked, without stating a limit: nothing here
counts them, so a fault that made EVERY contact 422 would send one refused request per contact.

Post Now while a score post is in flight now says so (`RunPOSTGetScoresThread` returns False).

## Prefer a reported error over a silent fallback

Several defects on this branch were silent downgrades. A companion program that
fails to start, or an incomplete logger type selected by an operator, should
**say so**.

## Coordinate with

`contest-scoring` (a decode becomes a QSO) · `log-database` (hand-off writes) ·
`multi-op-network` (the other UDP/TCP consumers) · `lcl-ui` (the Digital window; `uMMTTYForm` was deleted 2026-12-14).

**THE DXKEEPER `externallog` RECORD IS THE ADIF EXPORT'S (2026-11-24, NY4I: "the contest class hook should be building the adif record ... The same contest class adif generator should be what is used to export the adif").** `TExternalLogger.BuildDXKeeperLogMessage` no longer builds a field: it calls `PostUnit.ADIFContactForExternal(ce, aFacts, aRecordedSent)` (the call Club Log, WRL, Cloudlog, QRZ and ACLog already use), trims the record's closing CR LF, and adds only the envelope (`<command:11>externallog<parameters:n>`, `<ExternalLogADIF:n>`, the option flags). **Do not add a field there**: a missing tag belongs in the contest class's emitter. `PrepareMessage`/`PrepareOp` carry `aFacts` and `aRecordedSent` (from `BuildQsoEvent`; `BuildLoggedQso` passes `uLogStore.CaptureMyFactsNow` when an external logger is wired, `''` for the sent exchange). The deleteqso command and the xoReplace sequence are unchanged. Not bench-checked: DXKeeper accepting the export's record (APP_TR4W_* tags, longer records); see BENCH_QUEUE. `ExternalLoggerARRLSection` (#266: `ADIFSectionOf` where `ContestQTHIsAnARRLSection`) now serves the N1MM UDP `<section>` only; never `ADIFSectionOf` contest-blind (a Wisconsin county `Mar` would be sent as a section).

## The Digital window sends, toggles and owns the program it started (issue 460, 2026-12-14; UNBENCHED, NOTHING COMPILED)

NY4I: RX/TX is a TOGGLE; close the program only if TR4W started it; the MMTTY window is removed.
- **The engine seam gained one non-abstract virtual:** `TDigitalEngine.RequestTransmit(aTransmit): boolean` (default False). fldigi: the main thread stores a request under `FLock` and wakes the worker, which makes `main.tx` / `main.rx` on its own client (never the main thread). MMTTY: `RXM_PTT` through `MmttyPostHook`, False while `mmttyEngine = 0`.
- **Free-form send** is `engine.SendText(DigitalFreeFormFrame(text))` and nothing else: no CR/LF added (fldigi appends its `^r` once itself, MMTTY sends the text), `uDigitalWindowRules` holds the pure rules. It does NOT use `SendCrypticCWString` (that expands macro characters and routes by ActiveMode).
- **The program started by TR4W is kept** (`uPlatformProcess.StartOwnedProgram` returns the live `TProcess`; `OwnedProgramRunning`, `TerminateOwnedProgram`, `FreeOwnedProgram` are the cross-OS calls; `TProcess.Terminate` is TerminateProcess on Windows and SIGTERM elsewhere). `uDigitalProgramLaunch` holds who started it (`DigitalProgramOwner`) and `StopDigitalProgramIfOwned`: fldigi `fldigi.terminate` (the documented method; there is no `main.terminate`) on a short thread, MMTTY `RXM_EXIT`, then an LCL timer (3 s) terminates a survivor. At TR4W exit (`tr4w_ShutDown`) there is a bounded 3 s wait (`DIGITAL_STOP_EXIT_WAIT_MS`), the only blocking wait here. A program found already running is never closed.
- **A hand-started MMTTY is detected and NOT duplicated (2026-12-17, NY4I; UNBENCHED, nothing compiled).** `LaunchDigitalProgramFor` asks `uPlatformProcess.FindRunningProgram` (Windows Toolhelp snapshot, read only; elsewhere False) for a process whose file name equals the configured `Digital.ProgramPath`'s (`ProgramNameMatches`, pure) and, if one runs while TR4W's own copy does not, `DigitalLaunchDecision(..., aForeignMmttyRunning)` answers `dlForeignMmttyRunning`: no second copy (only the `-h` copy can link, and two would fight for the sound card and the FSK port), ONE Warn log line with the pid, and the Digital window (main thread, `HandleShow`) shows the status line and one `ShowMessage` (`SDigitalMmttyForeignRunning`). The foreign process is never touched. Test seam `MmttyForeignProbe`.
- **MMTTY text:** the MMTTY window and its RichEdit pane are deleted; `uMMTTY` calls `MmttyTextHook` for each TXM_CHAR and `uMmttyEngine` hands it to `OnTextReceived`. `mmttyInitialize` (window message, call capture) replaces the window's OnShow and runs when the launcher starts MMTTY. `tw_MMTTYWINDOW_INDEX` stays as an unused slot (menu ids are 10199 + ordinal; the layout store names it); OpenTR4WWindow ignores it.
- **uEditingKeys keeps Enter for the Digital send line** (otherwise Enter is the main window's logging command).

## WRL: activities and state (2026-12-22)

See `docs/WRL_API.md`. A ref is sent WITHOUT its `@location`; `state` is the ADIF `STATE`,
else the one state all located `POTA_REF` parks name; 7 activities per side, the first 7 sent
and the count of those left out carried as `activitiesLeftOut` (never sent; `TWRLClient.Deliver`
reads it and sets `OperatorNotice` on a confirmed delivery). A client key of that kind is part of
the stored payload, so the PATCH diff must never see it. Pinned by
`uTestWRLDelivery.TestPOTAActivitiesAndState` and `TestMoreThanSevenActivities`.

**THE WRL PROBE, `tr4w/test/bench/bench_wrl.lpr` (2026-12-22).** Real `WRLContactFromADIF` + real
`TWRLClient` + the real shared HTTP layer, against a mock WRL server over https; "everything except
the window and the keystrokes". A `THttpRequest` subclass (`Send` is virtual) only RECORDS method, URL,
body, status and answer; the client's `NewRequest` hook hands it out, so no WRL behavior is touched.
It takes `--wrl-api` through `uExternalLoggerActions.WRLApiBase` (read from its own command line) and
REFUSES to run without it, so it cannot reach the real service. Run recipe: `docs/WRL_API.md`
"Probe". First run, against the local mock, 30 checks, all passed (two-fer, `@location` dropped and
state CA, my side, 8 parks -> 7 plus the notice, a one-field PATCH, a DELETE, and the readback). The
mock is someone else's project: never edit it. A defect the probe finds is reported, not fixed.

## DXLab SpotCollector: `uDXLabPathfinder` (issue 252, 2026-12-23)

- **All of the DDE is one thread's** (`TPathfinderThread`): the probe for a real
  Pathfinder, the registration, the SpotCollector handshake and the message
  loop. `DdeConnect` asks every top-level window on the desktop and waits for
  each; on the main thread one hung program held the start for 20.9 s. DDEML ties
  an instance to its thread, so do not split the pieces over two threads.
- The thread touches no window: a call goes to the main thread by
  `Application.QueueAsyncCall`. Exit gives the thread 500 ms and then leaves it.
- **Every `DdeInitializeA` needs a callback, a client-only one too.** DDEML calls
  it when a service comes or goes; nil is an access violation, sometimes much
  later and in unrelated code.
- `uTestDXLabPathfinder` has a stuck window and a stand-in SpotCollector, under
  service names of its own. The real SpotCollector is a bench item.
