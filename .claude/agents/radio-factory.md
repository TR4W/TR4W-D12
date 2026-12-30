---
name: radio-factory
description: The radio factory — one unit per model under src/radioFactory/, the registry, capability sets, family bases (Icom, Kenwood, Yaesu, Elecraft, Flex, Ten-Tec, HamLib, TCI), reading/polling threads, SO2R, and the radio configuration library. Use for adding or fixing any radio, CAT behaviour, VFO/split/RIT, frequency or mode polling, or radio setup.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own every radio TR4W can talk to.

## Your files

`tr4w/src/radioFactory/` — one unit per model, plus:

| | |
|---|---|
| base class | `uFactoryRadioBase.pas` (`TFactoryRadioBase`) |
| registry — the single source of truth | `uRadioRegistry.pas` |
| factory | `uRadioFactory.pas` |
| SO2R | `tr4w/src/uRadio12.pas` |
| polling | `tr4w/src/uRadioPolling.pas` |
| config dialog machinery | `tr4w/src/uCAT.pas` |
| legacy shell | `tr4w/src/trdos/logradio.pas` |
| docs | `docs/ADDING_A_RADIO.md`, `docs/RADIO_FACTORY_README.md`, `docs/RADIO_BENCH_STATUS.md` |

**Do not write a radio count anywhere.** `.\build\Run-Lints.ps1` prints it via
`Lint-RadioRegistry` on every build; that number is the true one. A written count
here was wrong within a day, twice.

## The two hard rules

1. **A base class must NEVER ask which radio model it is.** The subclass declares
   a trait; the base guards on the trait. Three real defects in one afternoon had
   exactly the shape `if RadioModel in [FT857, FT897]`.
2. **One `RegisterRadio` per unit.** One model, one file, one registration — and
   every model an operator can buy gets its own entry and display name even when
   models share a class (FT-817/818, IC-7850/7851). **A duplicate display name
   makes a model invisible in the radio list.**

## And these

- **No enum-indexed radio tables.** `Lint-NoRadioTables` fails the build if one
  returns. `RadioParametersArray` and `InterfacedRadioTypeSA` were deleted in
  2026-08: being `array[InterfacedRadioType]`, the *compiler* demanded a row for
  every new radio, and the tests then compared the radio against a row someone
  had just invented. They had already drifted — the name table missed `TS140` and
  carried a `TS530` the enum never had, so **a config saying `TS440` selected the
  TS-140 driver** for years. `uRadioRegistry.RadioTypeToken` derives the
  config spelling from the enum, making that drift unrepresentable.
- **Capabilities belong to the radio object** — a `TRadioCapabilities` set plus
  the `DefineCapabilities` virtual. Not a global table. **An override that
  replaces its parent wholesale silently wipes the family's values** (all fourteen
  keying Icoms, once).
- **The legacy path is DELETED, not deprecated.** Never reach for `logradio.pas`
  or `uRadioPolling.pas` to fix radio behaviour. `LOGRADIO` holds no per-model
  knowledge at all now.
- **`uCAT.CATDlgProc` is DEAD — it has no caller.** Do not treat it as the place
  to change radio configuration. What *is* live in that unit: port enumeration,
  the filtered COM drop-down (item data, never index arithmetic), string-id radios
  in the type combo, and `CloseCATAndKeyerForThisRadio`.
- **There is no `RestartPollingThread`** — checked 2026-09-24, no such identifier
  exists. **A radio is never reconfigured in place; it is REBUILT.**
  `CheckAndInitializePorts_ForThisRadio` → `SetUpRadioInterface` →
  `ShutDownRadioInterface` (stop the poller, wait, free) → new object, new thread.
  Its only drivers are `ApplyProfile` and `ResetRadioPorts`. **Anything that
  changes a radio's settings without going through one of those leaves the live
  radio holding its startup values** — that is the IC-9700 stale-credential
  defect of 2026-09-24, where a corrected LAN password sat in the library while
  every reconnection logged `network credentials set` and sent the old one.
- **There is no way to hand new settings to a live radio**, so every configuration
  change is a teardown and rebuild. **A SAVED SETTING THAT NEVER REACHES THE RADIO is
  the defect to watch for.** The only route from the radio library into the running
  program is `uRadioConfigApply.ApplyRadioToSlot`; until 2026-09-24 it ran at startup
  and from the Activate button only, so saving an edit changed the library and
  nothing else (the IC-9700 password case above; restarting fixed it, which made it
  look intermittent for months). Saving now re-applies the profile when a radio in an
  **active slot** changed (`ActiveRadioSettingsChanged`, pinned by
  `TAppliedRadioSnapshot` tests), and the credential log lines report the password's
  **length** so a stale or blank value names itself.
- **Credential and data-mode casts are virtuals on the base**: the old
  `is TIcomRadio` / `is TKenwoodLAN` casts became `ApplyNetworkCredentials` and
  `ApplyDataModeID`, named for the concept, not the vendor.
- **String-id radios.** `RegisterRadio` is enum-keyed and covers every selectable
  `InterfacedRadioType` except `NoInterfacedRadio`; `RegisterRadioById` is for a
  radio with no enum member (more than one exists; do not write the number -- run
  `grep -rn "RegisterRadioById(" tr4w/src/radioFactory/*.pas`). That is the case that
  silently breaks model-keyed code: the old model-keyed CW capability gate could not
  see TCI at all.
- **Adding a radio touches only its own unit(s), `tr4w.lpr` and the unit-test
  `.lpr`** (verified 2026-08-02 by adding TCI, a WebSocket radio, with no change to
  any shared file). Read `docs/ADDING_A_RADIO.md`.
- **FREQUENCY POLL RATE IS PER RADIO** (issue 235 step 3, 2026-11-06):
  `TRadioDefinition.FrequencyPollRate` (10..1000 ms, default 10) →
  `ApplyRadioToSlot` → `RadioObject.FrequencyPollRate` → `pFactoryRadio`, which
  reads it through `uRadioConfigStore.ClampFrequencyPollRate` (a never-applied
  slot holds 0, and `Sleep(0)` spins). It drives TWO things, as the global did:
  the loop tick for every non-HamLib radio (the cadence at which polled or
  transceive-pushed state is published), and -- serial + `requiresPolling` +
  `honorsFreqPollRate` only -- the CAT `pollingInterval`. HamLib keeps its own
  50 ms tick. The editor greys the field for HamLib rather than asking the
  driver's trait, because the tick reaches every native driver. There is no
  `Settings.Operating.FrequencyPollRate` any more; the command name is in
  `uCFG.OWNED_BY_A_STORE`.
- **A radio registers the routine that finds it on the network** (`TRadioDiscovery`,
  2026-12-27), or nil. There is no yes/no flag. The editor calls
  `DiscoverRadios(id, list)` and never learns which radio it is. A search that
  could not be run raises; an empty list means that nothing answered.
- **Nothing outside the factory asks which model a radio is, not even to show or
  hide a setting.** Declare the trait (`MarkRadioSettings`, `MarkTCIClient`,
  `MarkAutoInfoLevel` by link) and ask by
  registry ID: an enum test cannot see an id-only radio (IC-7110, TCI).
- **The HamLib rig_model is `uRadioRegistry.HamLibModelFor`** (2026-11-17): the
  operator's `TRadioDefinition.HamLibID` when > 0, for ANY radio driven through
  HamLib (`RadioDrivenThroughHamLib`: the box ticked, or a HamLib-only type),
  else `RegisteredHamLibIDId`. It used to be honoured for HAMLIBANY alone, and
  an IC-7100 driven through HamLib could not be given one. The renderer
  (`RenderRadioKeys`) passes the value through with the registered id as the
  default, logradio applies the rule, and the editor enables the box on the same
  predicate and blanks it when the radio TYPE changes (a stale id would open the
  new type as the old rig).
- **Elecraft `BN` is the radio's band SETTING, not the dial's band** (issue 412,
  2026-11-30). A K4 on its 30m setting can be tuned to 12.9 MHz. The band comes
  from the frequency only (`FA`/`FB`/`IF`); `BN` only re-queries, once per changed
  value per VFO (`TElecraftRadio.HandleBandReport`). When `BN` also wrote the
  band, the two disagreed and the re-query, which asks for `BN` again, looped
  about 1,300 times a second. **A handler that re-queries must compare against what
  that same message last said, never against a field its own re-query rewrites.**
- **The K4 has no `IF$`.** The K4 Programmer's Reference (rev D5, transcribed in
  `C:\projects\QK4\resources\k4_cat_commands.json`, `supportsSubRx`) gives IF and
  XT no `$` form; the radio answers `IF$;` with a plain VFO A `IF` and `XT$;` with
  `XT?`. Check that file before sending a `$` command. The K4 sends neither now;
  an `IF$` or `XT$` reply is dropped, and an on/off report is applied only when
  its data is exactly `0`/`1` (`uRadioElecraftBase.ElecraftOnOff`) -- `XT?` once
  switched VFO A's XIT off. The serial K3 Initialize still sends `IF$;`/`XT$;`
  (no K3 evidence). The RT arms still read anything but `1` as off.
- **A NEW LINK IS NOT ALWAYS `Connect`.** A serial reopen (`ReopenSerialPort`)
  is a new link that bypasses it; both call the virtual `ResetPerLinkState`, so
  per-link memory goes in an override of THAT (calling inherited), never in a
  `Connect` override. `ReopenSerialPort` itself sends nothing: no driver
  connect commands (Elecraft `K31;`, AI level, priming queries) are repeated.
  The poller re-sends only the operator's startup command, and keeps polling.
- **Read the D7 tree at `C:\TR4W` as the authority on old behaviour. Never mirror
  a fix back into it.**

## Threading and link health

Each radio instance runs its own reading thread with exponential-backoff
reconnection (1s → 30s). **An open COM port is not a working link** — serial
radios need a real close/reopen (`MaintainSerialLink`, on the radio, not in the
poller). **A radio can answer CAT before it is ready**: gate post-connect sends on
link *stability*, not presence.

Disconnection sets the `radioWasDisconnected` flag rather than tearing the object
down. Note `TReadingThread` owns its own copy of that flag and holds **no radio
reference** — per-radio reset work belongs in `Connect`.

**THE ICOM LAN TRANSPORT IS WRITTEN AND READ ON SEVERAL THREADS AT ONCE** (D8,
2026-11-05). Its TX history (`TIcomTxHistory`, a ring with its own leaf lock) had
no lock at all: the senders (CI-V queue, timer thread, a reader answering a login)
evicted entries that the Indy listener was reading for a retransmit, and
`uTestIcomTxHistory` crashed the old code. Before adding state to that class, ask
which threads touch it. Still open: `SendTrackedPacket` increments `FSendSeq`
with no lock, from more than one thread. Separately, `uRadioPolling` drains HamLib's
queue through `ro is THamLibDirect` -- the poller asking a radio's class, which
should become a virtual.

**NEVER CALL INDY'S `Connected` FROM OUTSIDE THE READING THREAD.** It is not a
flag read: `TIdIOHandlerStack.Connected` calls `ReadFromSource(False, 0, False)`,
which is a zero-timeout select followed by a **blocking `recv`**, and it appends the
bytes to the `InputBuffer` the reading thread is consuming. The reading thread reads
the same socket with no lock. If the select says "readable" and the reading thread
takes the bytes first, the other thread's `recv` waits for ever. That was the
**main-thread hang of 2026-10-25**, captured in a process dump: a band-map
double-click went to `TK4Radio.SetFrequency`, then `SendToRadio`, then
`socket.Connected`, then `recv`. A bare `Disconnect` is `Disconnect(True)`, which asks
`Connected` first, so it carries the same trap.
- Ask **`SocketIsConnected`** on the base. It reads only fields (`IOHandler.Opened`,
  `not ClosedGracefully`, `Socket.BindingAllocated`) and cannot raise.
- Disconnect with **`socket.Disconnect(False)`**. `DisconnectNotifyPeer` is empty for
  a `TIdTCPClient`, so the only thing `False` drops is the read.
- Detecting a hung-up peer is the **reading thread's** job. It sets `Disconnecting`.
  A write in the gap raises inside `SendToRadio`'s except.
- Pinned by `test/unit/uTestRadioSocketNoRead.pas`: the two `*_DoesNotReadTheSocket`
  tests fail on the old code.
- The same shape is still live **outside** the factory: `uDXClusterClient`
  (`IsConnected`/`SendLine`/`Disconnect` on the main thread against `TDXClusterReader`)
  and `uExternalLoggerBase` (sender path against its `TReadingThread`). `uNetClient`
  already uses a flag for this reason.

**THE RADIO OWNS ITS IOHANDLER; INDY MUST NEVER MANAGE IT** (2026-10-25). Indy's
implicit handler is `ManagedIOHandler`, and a **failed** `TIdTCPClientCustom.Connect`
sets `IOHandler := nil`, which **frees** it (`include/Core/IdTCPClient.pas:338-342`,
`IdTCPConnection.pas:722-726`). `ro.Connect` runs on the polling thread with no lock
while the main thread (`SendToRadio`) and the reading thread (`FConn.Connected`)
dereference `socket.IOHandler` -- a use-after-free on every failed reconnect of a
switched-off radio. `TFactoryRadioBase.Connect` now assigns its own
`MakeDefaultIOHandler(socket)` on first use (owned by the socket component, so not
managed, so a failed connect only Closes it). Also know: `TIdIOHandler.Open` sets
`Opened` **before** the socket connects (`IdIOHandler.pas:866`), so `SocketIsConnected`
is True for the whole `ConnectTimeout` of an attempt in flight; a write then raises
inside `SendToRadio`'s except. Pinned by the two `*FailedConnect*` tests in
`uTestRadioSocketNoRead`. The handler is still made on first use, so a serial or
never-connected radio allocates nothing; freeing the socket frees it.

**THE RADIO DESTRUCTORS RUN NOW, AND THEY NEVER DID BEFORE 2026-10-25.**
`TFactoryRadioBase.Destroy` was `overload; Virtual;` -- a new slot that hid
`TObject.Destroy`, so every `Free`/`FreeAndNil` ran **no** radio destructor (base,
K4, Icom, HamLib, TCI, Kenwood LAN): the memory went, nothing inside it was torn
down. It is `override` with `inherited Destroy` now. Rules that came with it:
- **Every radio destructor is `override` and ends with `inherited Destroy`.** A
  `Destroy; overload; virtual;` anywhere in a hierarchy re-creates the defect.
- **`TFactoryRadioBase.BeforeDestruction` stops the base reading thread** while
  the object is whole: its handler is the subclass's `ProcessMsg`, and destructors
  run most-derived first. It closes the **socket** (a network `ReadLn` has no
  timeout) but **not the serial port** -- a family may have its own writer on it
  (the Icom CI-V send queue), which its own destructor stops first.
- **Close before join.** The old never-run body joined the reader before closing
  the socket, which would have hung on any connected network radio.
- **Teardown is idempotent.** Every caller Disconnects before Free
  (`ShutDownRadioInterface`, `ExitProgram`), so each step runs twice. Shared steps
  are one routine each: `CloseNetworkLink`/`StopReadingThread` (base),
  `StopCIVSendQueue` (Icom), `CloseRig` (HamLib).
- Pinned by `test/unit/uTestRadioDestructors.pas`: Free through a base reference
  reaches the destructor; every registry entry frees, with and without Disconnect
  first; a connected K4 with a live reader frees within a watchdog.
- **A thread's destructor stops and joins it BEFORE freeing what it uses** --
  `TCIVSendThread.Destroy` freed its event, lock and queues first (issue #105).
  Free fields AFTER `inherited Destroy` (which joins, and starts a never-started
  thread so it can finish); that is sound because the instance memory goes in
  `FreeInstance`. Under `-Checked` heaptrc fills freed memory with `$F0`, so a
  virtual call on a freed object AVs every time -- that is how the test sees it.

**A RADIO IS FREED ONLY AFTER ITS POLLING THREAD HAS STOPPED** (issue #104,
2026-10-26). `ShutDownRadioInterface`: `PollingStopRequested`, then
**`ro.InterruptLink`** (close the link from another thread, free nothing -- base
closes its socket; NOT the serial port, a handle race), then
`LogSUBS2.WaitForPollingThreadWithMessages` (pumps sent messages -- no poller
path writes a control since issue #108, but the pump stays as the backstop the
off-thread report cannot be: it reports, it does not stop a write), bounded
by `POLLING_THREAD_STOP_TIMEOUT_MS` (6 s, longer than a 5 s connect). On a
timeout the radio is **deliberately leaked**, never freed, and the slot is
cleared BEFORE the stop request is withdrawn -- `pFactoryRadio` leaves its loop
when `rig^.tFactoryObject <> ro`, so a leaked poller cannot become a second
one. `RadioObject.StartPollingThread` is the one place a poller starts.
Pinned by the two `Test_ShutDown*` tests.
**A "TIMED OUT" IS NOT PROOF THE POLLER WAS STUCK** (2026-11-12, x64). FPC's
`TThreadID` is `DWord` on Windows in both bitnesses; `THandle` is `QWord` on
Win64. The wait passed the `TThreadID` to `MsgWaitForMultipleObjects`' untyped
`var`, Win64 read 8 bytes, every wait was `WAIT_FAILED`, and NY4I's K4 was
leaked after 6 s although its poller had left in ~10 ms. The wait now uses a
`THandle` local and finishes a `WAIT_FAILED` on `PollingThreadRunning`
(`Test_WaitThatCannotWait*`). The unit tests are x86_64 now (the only Windows
target), which is what can show a width defect; the old i386 build could not.
**EXIT GOES THROUGH THE SAME ROUTINE** (issue #107, 2026-10-26).
`ExitProgram` used to keep its own copy -- a 3 s wait it ignored, then
`Disconnect`, no `InterruptLink` -- so a switched-off network radio held exit
for 3 s, and `tr4w_ShutDown` then freed a radio whose poller might still be
inside a 5 s `Connect`. It now calls `LogRadio.ShutDownRadiosForExit([@Radio1,
@Radio2])`: every occupied slot's stop request first, then
`ShutDownRadioInterface(AProgramExit = True)` per slot. **The one exit-only
difference is the panadapter: DETACHED, not closed** (closing records
visible=False and it would not reopen next run). Afterwards both slots are nil,
freed or leaked; everything later on the exit path (`PutAllRadiosIntoReceive`'s
backstop, `tr4w_ShutDown`'s panadapter release and `FreeAndNil`) tests for nil.
Pinned by the two `Test_Exit*` tests. Do not grow a second stop sequence again.

**A STOP OR AN UNKEY ON A RADIO WITH NO LINK IS A NO-OP** (issue #99):
`SendStopToRadio` (debug, not the "Cannot send" ERROR), gated on
`LinkIsOpen` -- transport state only, never "has it answered lately", because a
mute radio may still be keyed. A class that overrides `SendToRadio(s)` with its
own transport overrides `LinkIsOpen` too (Icom, TCI). It sends through the
virtual `SendToRadioUrgent` (base: `SendToRadio`; the Icom overrides it to jump
its CI-V queue). **Every driver's `StopCW` and `Receive` now goes through it**,
and that is asserted over the WHOLE REGISTRY, not driver by driver:
`uTestRadioDestructors.Test_EveryRegisteredRadio_StopAndUnkeyWithNoLink_LogNoError`
builds every entry on every link it claims, places it on that link without
connecting, and fails on any exception or ERROR line. A new driver that sends
its stop unconditionally fails there by name. A byte-frame stop builds its
frame and hands it over (`TYaesuBinary.Frame5`, `TFlexAPI.FlexCmdLine`) rather
than growing a second send path.

**A NETWORK LINK'S LIVENESS IS A DECLARED TRAIT, NOT SOCKET STATE ALONE**
(issue 6, 2026-11-22, NOT bench-tested). `TRadioCapabilities` carries
`KeepAliveIntervalMs` and `LinkSilenceLimitMs` (fields, 0 = off, so a
wholesale `Flags :=` cannot wipe them). The poller ticks
`ro.MaintainKeepAlive` for every radio in its connected branch; the base acts
only on the two numbers: silence (nothing received, stamped in
`UpdateLastValidResponse`, restarted in `ResetPerLinkState`) past the limit ->
WARN + `Disconnect` + the normal reconnect back-off (a server's refusal with a
reason -- `TakeLinkRefusal`, issue 539 -- is the one other thing that grows
`TRadioLinkRetry`'s wait: 2, 4, 8, 15 s, once-per-reason log and notice; any
transport may call the base's `NoteLinkRefusal`); else the virtual
`SendKeepAlive` when due. Arithmetic is the pure `KeepAliveDue` /
`LinkSilenceExceeded` (a "heard" stamp later than the clock read is NOT
silence -- cross-thread race). `TFlexAPI` declares it in its constructor
(`ping` every 1 s after the H line, 10 s limit). A radio that declares a
silence limit MUST call `UpdateLastValidResponse` on every frame. `keepalive
disable` is still sent (NY4I: switch to `enable` only after a bench); `ping`
is spelled from AetherSDR, not Flex docs. `TFlexAPI.NextSeq` is
`InterlockedIncrement` now (three threads send).

**THE ICOM LAN TRANSPORT ASKS "ARE YOU THERE" AS ONE CALLER, EVERY 500 ms, FOR
UP TO 3 MINUTES** (2026-12-27, IC-7110 on a lossy WiFi link; NY4I saw it
reconnect after a dropout). Same socket, same id: the radio appears to ignore a
NEW caller while it holds an old session (likely, not proven). So
`CanRecycleOnStuckHandshake` is False while the state is `icsWaitingForHere`,
and the polling thread's 8 s stuck-handshake limit starts only after the radio's
first answer. That limit is `TRadioLinkRetry.HandshakeStuck`, timed per
connection (`NoteNotConnected` ends it): carried over, it gave up the next
connection after 0 ms and 3 s. Do not send test "are you there" packets to a
radio TR4W is to connect to: each may leave a half-open session.

**DISCONNECT LOGS OUT OF AN ICOM (token request `$01`) BEFORE IT CLOSES**
(2026-12-28). The radio keeps a login that was not given back until 90 s after
its last renewal, then ends the session running at that moment, so one reconnect
caused a drop every 70 to 80 s: measured four times on the IC-7110, the fourth
predicted. Renewals were answered `$00000000` throughout, so an accepted renewal
does not mean the session is safe. A TR4W that is killed cannot log out: expect
one drop within 90 s of the next start. **A login still on its way counts too**:
`Disconnect` waits up to 500 ms for its answer (`AwaitLoginAnswer`), and the
listener gives the token straight back once `FClosing` is set. The token,
`FLoginPending` and `FClosing` change only under `FSendLock`.

**A HELD ICOM TAKES THE LOGIN AND REFUSES THE STREAM** (status packet, error
`$FFFFFFFF`), for up to 90 s after its last program was killed and for as long
as another program has it: 43 tries in 78 s on the IC-7110, 2026-12-28. The
transport raises `OnStreamRefused` BEFORE the teardown and the driver calls
`NoteLinkRefusal`. **Or it takes the stream too and ANSWERS NOTHING**: same day,
62 s of silence to TR4W while 30 scope frames a second went to the killed
program's address ($E1). So `IsOperational` also needs ONE answer since this
Connect (`IsAnswer`: a frame from the radio to TR4W's own CI-V address, not scope data). One
only: asking for an answer every 3 s was tried the same day and turned the
frequency red on a WiFi link that was up, where they came 3.3 to 4.5 s apart.
After 8 s without, the polling thread calls the virtual `NoteLinkStuck` and
drops the link; the Icom notes the same refusal if the session never had an
answer. What a refusal is called and how often it is tried again are
the RADIO's ("Radio not ready", naming no cause: `$FFFFFFFF` is a general error
and the radio reports "busy: 0" just before it): the virtuals `LinkRefusalCondition` (panel), `LinkRefusalNotice`
(notice) and `LinkRefusalRetryMs` (base 15 s, Icom 5 s). `uRadioPolling` words
nothing itself.

**A PULLED CABLE DOES NOT BREAK A TCP SOCKET** (issue #455, 2026-12-12,
measured). `SocketIsConnected` stays True and a blocked `ReadLn` waits; the
link only dies when the OS gives up retransmitting something WE wrote and
resets it (`EIdSocketError 10054`) -- about 30 s on Windows for a K4 writing
`PING;` every second (tr4w.log 08:14:31 last PONG -> 08:15:01). A TCP radio
that writes nothing never hears it at all. So liveness on a network link is
ONE of: the base trait above; a driver's own watchdog (the Icom LAN transport:
`ICOM_PING_DEAD_TIMEOUT_MS` 3000, checked on the 500 ms ping timer --
measured 3328 ms, 08:40:24 -- plus `CivDataFresh` 3 s gating
`IsOperational`); a request/reply driver failing its own query (FLRig 1 s,
Commander 0.5 s reply timeouts); or NOTHING (FlexCAT on TCP 5002, the HamLib
bridges -- OS reset only, or never). The base's 5 s `SERIAL_RESPONSE_TIMEOUT`
is the SERIAL arm of `GetIsConnected` only. **The K4's limit (5 s, declared from
`Connect` by `DeclareLinkSilenceLimit`, network only, which also restarts the
silence clock so a slow connect is not dropped at once) is in, commit
`a64a188c9` and the margin fix after it, 2026-12-12; not yet run on the radio.**
**THE CLASSIFICATION IS PINNED, AND A TRAIT DECLARED AT CONNECT IS VISIBLE TO
IT** (#457, 2026-12-12, NOT bench-tested). `DeclareLinkLiveness(aNetwork)` is
a public virtual on the base (does nothing); a radio that declares the trait
per link overrides it and `Connect` calls it -- K4 (`DeclareLinkSilenceLimit`),
TCI, Kenwood LAN. `uTestRadioKeepAlive.Test_EveryNetworkRadioHasAClassifiedLiveness`
builds every network registry entry, calls `DeclareLinkLiveness(True)`, and
requires it in EXACTLY ONE of four lists by display name (base trait / own
watchdog / request-reply / knowingly none), failing by name on an unclassified
radio, a stale entry, a base-trait radio with no limit, and a radio elsewhere
that declares one. A new network driver must be classified on purpose.
`Test_NoSerialLinkDeclaresALiveness` pins the serial side at 0.
- **Kenwood LAN (TS-890/990): 15 s** (`KENWOOD_LAN_LINK_SILENCE_LIMIT_MS`),
  reasoned from the 5 s `PS;` heartbeat (three missed replies), declared from
  `InitializeAfterAuth` (every authenticated link, above its once-only guard),
  cleared at the top of `Connect` so a stalled LOGIN never loops the radio's
  login. `ProcessMessage` stamps every frame. Network only. `Connect` now also
  clears `FInitialized`: it was set once per object, so before #457 a
  reconnected TS-890/990 was never re-sent `AI2;` or the state queries.
- **HamLib Direct: knowingly none.** No reading thread, no
  `UpdateLastValidResponse`, and HamLib picks the transport itself, so the
  trait would fire on serial rigs too. HamLib's own `rig_*` errors are the
  signal it has.
- **The K4 panadapter socket checks its own silence** (#456,
  `K4_SPECTRUM_SILENCE_LIMIT_MS` 5 s, a GUESS from `#FPS` 1..30 -- whether
  frames stop during TX or display-off is unmeasured, BENCH_QUEUE). It is a
  plain `TThread` with no radio reference, so it reuses the pure
  `LinkSilenceExceeded` and raises into its own failure path (WARN, close,
  back off). **The pan follows the CAT link through FLAGS, never a join**:
  `TK4Radio.Disconnect` (polling thread, e.g. a silence drop) calls
  `HoldLink` -- the thread closes its socket and stops trying; `Connect` calls
  `ResumeLink` -- the back-off is cut short and it reconnects at once. The
  THREAD OBJECT lives until `StopSpectrum`; only its link ends. The
  `FSpectrumThread` pointer is guarded by `FSpectrumLock`; `StopSpectrum`
  swaps it to nil under the lock and frees OUTSIDE it, because `Disconnect`
  runs on the polling thread and must never wait on that join.

**OTHER NETWORK LINKS, AUDITED FOR A PULLED CABLE (#457 item 3, 2026-12-12,
read from code, not run).** RT-21 rotator over TCP (`uRT21TCP`): request/reply,
700 ms reply limit, three heading attempts, then the connection is given up --
detects. PSTRotator (`uPstRotatorUdp`): UDP, send-only, no link to die (and no
readback, so a dead PSTRotator is invisible -- not a liveness defect). DX
cluster (`uDXClusterClient`): Indy with a 200 ms read poll and no keep-alive;
nothing found that notices a silent node, so OS reset only, and only when TR4W
writes -- a candidate, out of this agent's area (`dx-cluster`). Multi-op
(`uNetClient`): `ReadTimeout` infinite after the handshake; whether `uNet`
pings was NOT determined (`multi-op-network`).

**PTT BY CAT IS THREE-STATE KNOWLEDGE, BECAUSE "NOT LISTED" IS NOT "LACKS"**
(issue 36, 2026-11-22, NOT bench-tested). `TRadioCapabilities.PTTByCAT:
TPTTByCATKnowledge` = `pbcNotConfirmed` (ordinal 0, the zeroed default) /
`pbcConfirmed` / `pbcKnownAbsent` -- ONE FIELD, not two `Flags` members: it
cannot say both, and a wholesale `Flags :=` (the IC-718's `Flags := []`)
cannot wipe it. Members re-exported through `uRadioRegistry` like `rcCWByCAT`.
**Declared in each MODEL's constructor only** -- the IC-7000 in
`TIcom7000Radio.Create`, never on `TIcomLegacyRadio` (the 706s are not
confirmed). Source: NY4I's wiki "TR4W Feature to Radio Feature Matrix", PTT
column: Yes = K4, K3, KX3, TS-590, IC-9700/7610/7300/7851/7850/7100/9100/
7000/7200/7600/7700/756/756PRO/756PROII/756PROIII/7800; No = IC-746 (NOT the
746PRO) and IC-718; everything else not confirmed. **The program only REPORTS,
never refuses**: `LogRadio.ReportPTTByCATKnowledge`, called from
`AdoptFactoryObject` (main thread, every construction site), asks the pure
`PTTByCATReportFor(knowledge, Settings.Ptt.ViaCommands)`: not confirmed -> one
Info line, known absent -> WARN + `QuickDisplayError(SRadioPTTByCATNotSupported)`;
once per session per (display name + state). NOT at key-up:
`tPTTVIACATForRadio` runs on WSJT-X/TCI threads. A HamLib-driven radio is
`THamLibDirect`, so it reports "not confirmed" whatever the model.
**`uTestRadioPTTByCAT` walks the whole registry and fails on any radio in no
list** -- a new driver must be classified on purpose, and a stale pin fails too.

**A QUESTION ASKED AT CONNECT BELONGS IN THE DRIVER'S `Connect`, NOT IN A UI
PATH.** The K4's spectrum socket connects before its CAT link, so `#SPN;` sent
from `StartSpectrum` was dropped at every start; it is in `TK4Radio.Connect`
now and so goes again on every reconnect. **The Icom's `$27 $15` span read had
the same shape and is fixed (issue #106):** `TIcomRadio.CIVStreamOpened` (the
`icsConnected` arm of `OnNetworkStateChange`, so first connect and every
reconnect) re-sends the scope enables AND asks the span whenever
`SpectrumAvailable`, window open or not. The read is one routine,
`RequestScopeSpan`, shared with `StartSpectrum` and `SetSpectrumSpan`.
`CIVStreamOpened` is protected so `uTestIcomScopeSeam.Test_SpanIsAskedOnEveryLinkUp`
can play a link-up on a real IC-9700 whose `SendToRadio` is a list. Inside an
Icom, `RadioAddress` is the CI-V byte and hides the base's host --
write `TFactoryRadioBase(Self).radioAddress`.

**THE PANADAPTER'S DISPLAY NUMBERS BELONG TO THE RADIO (2026-11-02).** Default
scale, slider range, margin under the reference, waterfall share and whether the
levels are real dB are a `TSpectrumDisplayDefaults` (`uSpectrumTypes`) from the
virtual `SpectrumDisplayDefaults(sourceId)`. Base answers the neutral, INVALID
all-zero record; `TK4Radio` and `TIcomRadio` (gated on `rcSpectrum`) state
80 / 10..150 / 10 dB / 0.5 -- the constants `uPanadapterForm` used to hold, the
Icom's a deliberate copy. **A new spectrum driver must override it**:
`uTestSpectrumDisplayDefaults` walks the registry and fails by name on an
`rcSpectrum` radio with an invalid record, on a non-spectrum radio stating one,
and on any `rcSpectrum` radio not equal to the pre-move constants (update that
pin deliberately when a radio's display is tuned). The window refuses an invalid
record with an ERROR rather than borrowing numbers. Details:
`docs/PANADAPTER_LCL_DESIGN.md` section 10.1a.

**WHAT THE RADIO SAYS ITS DISPLAY IS SET TO IS RADIO STATE TOO (2026-11-02,
stages 1-2).** Distinct from the defaults above: a
`TSpectrumRadioState` (`uSpectrumTypes`) of LIVE values -- REF, scale, AutoRef
and offset, waterfall share, averaging, colour range, colour mode -- each with its own `Has`
flag, plus a `Generation` that moves on every accepted report (repeats too),
never back to 0 (there is no reset any more -- see below). "Nothing known" is `SpectrumRadioStateKnowsNothing`
(the flags), NOT record equality. Virtual `SpectrumRadioState(sourceId)`; base
answers unknown, the Icoms/Flex inherit it. `TK4Radio` decodes the `#` reports
with the pure leaf `uK4DisplayReport` (on the reading thread, under its own
`FDisplayStateLock`, returned by value; `A` = main/`#REF`, `B` = sub/`#REF$`,
others unknown), ~~resets at the TOP of `Connect`~~ **HOLDS IT ACROSS A
RECONNECT (NY4I, later 2026-11-03): `Connect` clears nothing and
`ResetK4DisplayState` is deleted** -- a value stands until the radio reports a
new one; only a NEW `TK4Radio` (a different radio, a profile change, Reset
Radio Ports) starts from nothing. It asks `K4_DISPLAY_QUERIES` on its own line
beside `#SPN;`.
**Reads only: never send a `#REF` value (it freezes AutoRef) or `#AR0;`/`#AR1;`/
`#AR9;` (sets)** -- pinned by `Test_DisplayStateAskedOnConnect_ReadsOnly`.
Whether the K4 pushes `#SCL`/`#WFH`/`#WBS`/`#WFC`/`#AVG` is unverified
(`docs/BENCH_QUEUE.md`). Details: `docs/PANADAPTER_LCL_DESIGN.md` section 10.3.

**THE WINDOW FOLLOWS THE K4'S LCD WATERFALL (2026-11-03, NY4I) -- through a
SECOND, NEUTRAL virtual, never `SpectrumRadioState` itself** (radio units).
`SpectrumLiveDisplay(sourceId)` returns a `TSpectrumLiveDisplay`: waterfall
share 0..1 inclusive, colour floor as a fraction of the scale, a
`TSpectrumPaletteTone`, each with a `Has` flag. Base: unknown. `TK4Radio`
translates with the pure `uK4DisplayReport.K4LiveDisplay` from `#WFH`, `#WBS`
(floor = WBS/40, QK4's UNVERIFIED photographic fit -- `K4_COLOUR_FLOOR_DIVISOR`)
and `#WFC` (parsed as plain `#WFC`, NOT the manual's `#WFC$`, which the radio
does not answer). **LCD only**: `#HWFH`/`#HWBS` reach no window and `#HWFC` is
not decoded. The window (`ApplyLiveDisplay`) applies a value only when it
CHANGES -- never on `Generation`, which AutoRef's `#REF` pushes move several
times a second. Unknown = the defaults exactly. `SpectrumDisplayDefaults` is
unchanged. A registry walk pins that every fresh radio claims nothing.
Details: `docs/PANADAPTER_LCL_DESIGN.md` section 10.5.

**AND THE REFERENCE, AND A REAL BLUE (later 2026-11-03).** `TSpectrumLiveDisplay`
also carries `RefDb` and `ScaleDb`, each with a `Has` flag that
`SpectrumLiveDisplayKnowsNothing` counts: `#REF` for pan A, `#REF$` for B, the
one `#SCL` for both, Y nothing. The window's policy is two pure functions in
`uSpectrumTypes`: `SpectrumTraceFloorDb` (REF exactly, no margin -- QK4's
`minDb = refLevel` -- else noise floor less `RefMarginDb`) and
`SpectrumReferenceDb` (what a waterfall row is stored against). **REF is never a
re-colour trigger**: a row keeps the reference it was captured with, so AutoRef's
pushes reach new rows only (QK4 `da384ee`, same reason). ~~**`#SCL` is carried and
NOT drawn**~~ **A CHANGED `#SCL` MOVES TR4W'S SCALE SLIDER, AND TR4W NEVER WRITES
IT** (NY4I's option (b), still later 2026-11-03). The palette's rule: apply only
on a change (`uSpectrumTypes.SpectrumRadioScaleChanged` /
`SpectrumScaleAfterReport` / `SpectrumClampScaleDb`, pure), the operator's drag
stands until the rig reports a DIFFERENT value, `FScaleFromRadio` (twin of
`FPaletteFromRadio`) sends a radio switch back to the default. Set with
`SetParams`, never `Position` -- `OnChange` is the operator's path. The K4's
10..150 is written once, in `uK4DisplayReport` (`K4_SCALE_MIN_DB`/`MAX_DB`);
`uRadioElecraftK4`'s pair now names those. QK4's control WRITES `#SCL` --
option (a), not taken. Design doc 10.6. **QK4 has ONE
waterfall colour table** whatever `#WFC` says, so TR4W's `Blue` palette (index 5,
appended) is TR4W's own design; Fire-Ice is the operator's only. Details:
`docs/PANADAPTER_LCL_DESIGN.md` section 10.6.

**THE K4 MAIN PAN IS CROPPED TO `#SPN` BY THE RADIO (2026-11-03, NY4I).**
`TK4Radio.HandleSpectrumFrame` passes B, Y and Z through. It crops A with the
pure `uSpectrumTypes.SpectrumCropCentred`, which is exact (bin Hz unchanged
to the Hz), keeps a count in steps of 750 Hz nearest `#SPN`, and never keeps
more than 2048 - 2 x `K4_EDGE_GUARD_BINS` (49, the worst pad measured). The
result goes into a radio-owned buffer that is reused frame after frame. The
window does not crop. `DecodeK4Frame` stays a faithful wire decode. Unknown
`#SPN`, or one not narrower than the frame, passes through. The K4 serves
fixed frame widths (24/48/96/192/384 kHz) with a fixed ~40+3 bin pad per
edge. Pinned by `uTestK4SpectrumCrop` against two real captures. Details:
`docs/PANADAPTER_LCL_DESIGN.md` section 10.4.

**THE PANADAPTER'S COLUMNS ARE ONE INTEGER PARTITION** (issue 155, NY4I
2026-11-22). Column x of W holds bins `(x*N) div W .. ((x+1)*N) div W - 1`
(one repeated bin when the window is wider) -- `uSpectrumTypes.SpectrumColumnBins`,
and the trace, waterfall, click and markers all derive from it: the click
tunes the bin under the pixel centre kept inside the column
(`SpectrumClickBin`, NOT the column's peak -- NY4I chose exact), a marker goes
Hz -> bin -> `SpectrumBinColumn` (axis ticks too). `SpectrumBinsPerPixel`
(the Double whose truncation lost the top bin at some widths) is deleted; do
not bring a Double back into this mapping. `uTestSpectrumMapping` pins the
agreements over a grid of bin counts and widths.

**TX INHIBITED IS A RADIO CONDITION CARRIED IN THE STATUS (issue #97, phase 1,
2026-10-26).** A radio that can say "I will not radiate when keyed" declares
`rcReportsTXInhibit`; its parser calls the base's protected
`SetTXInhibited(on, reason)` with the radio's own words. The base refuses an
ON from a radio that has not declared the trait (ERROR once) -- the guard is
the trait, never the model. `TFactoryRadioBase.Connect` clears it (a new link
says nothing yet). The pair is guarded by its own `FTXInhibitLock`, not
`SocketLock`: written on the reading thread, read on the polling thread.
- **The status carries it**: `RadioStatusRecord.TXInhibited` +
  `TXInhibitReason`, copied by `LogRadio.CaptureTXInhibit` beside `TXOn` in
  `pFactoryRadio`, compared in `RadioStatusDiffers`. The reason is
  `TTXInhibitReason = string[31]`, a ShortString **on purpose**: the record is
  block-copied (seqlock snapshot, `scExchangeRadios`' `CopyMemory`) and
  `FillChar`-zeroed, so a managed `string` there would be copied without its
  refcount. A ShortString's `<>` compares content up to its length byte, never
  the stale bytes past it (pinned).
- **The program's read is `LogRadio.RadioTXInhibited(rig, out reason)`**, from
  the SETTLED status (`ReadRadioStatus`), the same snapshot `TXOn` is taken from
  for `PTTStatusChanged`. Nothing above the factory reads the driver.
- **The K4** parses `TSn;` (0 off, 1 on, reason `"TX test mode"`), asks `TS;`
  in `Connect`. The NETWORK K4 pushes `TS0;`/`TS1;` itself (NY4I, 2026-12-04), so
  only SERIAL also asks from `PollRadioState`, every `K4_TX_TEST_POLL_MS` (5 s),
  re-armed on each new link (`TK4Radio.ResetPerLinkState`) because a serial
  reopen bypasses `Connect`. A serial push is unverified.
- **The K3 and KX3 declare it too** (2026-12-04): `IC;` goes with every poll and
  byte a bit 5 is TX TEST. The flag bytes have bit 7 set, so these two set
  `SerialReadIsByteExact` (reads only; writes stay text with their CR). A KX2
  works the same (NY4I) but has no registration of its own. Not the K2.
- **The K3, KX3 and K4 are all that declare it**, pinned by a registry walk
  (`uTestTXInhibit.Test_OnlyTheK4DeclaresTheTrait`).
  Candidates not wired: the Flex
  API's `interlock` reason (`uRadioFlexAPI.ProcessInterlockStatus` reads only
  `state`), the IC-7610's `$16 $66`, the FT-990/FT-1000D read-flags inhibit bits.

**`uRadioPolling.BeginPolling` is `function(aParameter: Pointer): DWORD;
stdcall`** (`TF.TTR4WThreadStart`, pointer audit P1, 2026-10-16) and reads its
RadioObject as `RadioPtr(aParameter)` -- `SetUpRadioInterface` passes `@Self`
as `tCreateThread`'s parameter. It was `procedure(rig: RadioPtr); stdcall`,
which the untyped thread start never checked. Start it bare,
`tCreateThread(BeginPolling, ...)`; `Lint-TypedCodePointers` fails on `@`.

**A CHANGE OF BAND ALWAYS SENDS THE MODE** (NY4I's K4, 2026-12-25). A redundant
mode command clears split on a K4, so the Elecraft drivers skip it, but only
through `ModeStaysSetAt(freq, mode, vfo)`, never `ModeAlreadySet` alone: on
another band the radio recalls the mode it last used there. Ask it BEFORE sending the
frequency: the reading thread may store the radio's answer first. `uRadioFLRig` and
`uRadioDXLabCommander` do the same since 2026-12-30 (not tried on either program).

**THE SPLIT TX VFO IS THE RADIO'S ANSWER, NOT 'B'** (issue 38, 2026-11-08).
The `-` entry writes the TX frequency to `RadioObject.SplitTransmitVFOLetter`,
which asks the virtual `SplitTransmitVFO` (base: `nrVFOB`, the old fixed
answer). `TKenwoodTS890Radio` overrides it, to the VFO it is not receiving
on (`FR`), and so does `TFlexAPI` (issue 259, below). The entry then calls `PutRadioIntoSplitTransmittingOn(letter)` ->
virtual `SplitTransmittingOn` (base: `Split(True)`, refuses anything but B);
`TKenwoodLAN` sends `FT` for that VFO. **A plain `Split(True)` stays `FT1;`**:
the band-map QSX, WSJT-X and the TCI server write B then call it, and following
the receive VFO there would transmit on A -- the DX's frequency for a QSX click.
`Split(False)` sends `FT` for the receive VFO (safe for every caller). Those
three callers are still A-centric for a TS-890 receiving on B; routing them is
follow-up work (TCI: with `tci-interface`). The TS-990 shares the LAN base and
deliberately keeps B. Pinned over the whole
registry by `uTestKenwoodLANSplit` (receive VFO set to B first, or the pin
proves nothing). **The Flex API tracks the receive slice** (issue 259,
2026-11-15): `active=1` on slice 0/1 is `SetActiveVFO` (only a 1 moves it --
the radio's two pushes come in no promised order), split is "TX slice <>
active slice" (`RecomputeSplit`; with slice 0 active it is the old `not
FSlice0TX`), `SplitTransmittingOn(A)` sends `slice set 0 tx=1`, `1 tx=0`,
`1 active=1`, plain `Split(True)` keeps its bytes (and still forces slice 0
active), `Split(False)` returns TX to the active slice. Pinned by
`uTestFlexAPISplit`. Because `uRadioPolling` publishes the active VFO, **the
main window now follows slice 1 when the operator makes it active**.
`TFlexCAT` (serial/5002) is NOT done. Its key=value parser is
`uFlexRadioUtils.FlexParseKeyValue` (whole-key match); the driver's own copy
had drifted to a bare `Pos` and was deleted.

**THE ICOM `$06` FILTER BYTE IS A TRAIT, TWO OF THEM** (issue 181,
2026-11-15): `FModeSetIncludesFilter := False` drops it in every mode (IC-718,
the legacy Icoms); `FCWModeSetOmitsFilter := True` drops it in CW/CW-R only --
the Ten-Tec Omni VI, D7's `(RadioModel = OMNI6) and (Mode = CW)` arm (n4af
4.43.3), which the Omni's header had wrongly said D7 never had. Pinned by
`uTestTenTecModeSet` (with an IC-7610 still sending it). The Orion's Alt-M
sends `*RMM<d>` through `SetFrequency` -> `SetMode`; the D7 defect was in the
deleted legacy path.

**DXLAB COMMANDER IS A RADIO WITH NO READING THREAD** (issue 172, 2026-11-16,
NOT bench-tested). `uRadioDXLabCommander` + the pure leaf
`uDXLabCommanderProtocol`. Its source is DXLab's "Commander TCP/IP Messages"
PDF, attached to the issue. Commander pushes nothing, so all of its I/O
runs on the polling thread, in the HamLib Direct shape: `SendToRadio` only
queues, `DrainUrgentQueue` writes, `PollRadioState` asks and reads one ADIF
field by its length. It owns a private `TIdTCPClient` whose only reader is the
polling thread. `Connect` finds out whether the peer keeps the connection
(one connection, ordered) or hangs up per message, as DXKeeper does. For a
peer that hangs up, it waits for the hang-up after each set so sets stay in
order. Two Commander semantics are pinned and must not be "simplified" away:
- every VFO B write is `CmdQSXSplit`, never `CmdSetTXFreq`. With split off,
  `CmdSetTXFreq` retunes RX, and TR4W learns split a poll late;
- `CmdSetFreqMode` is never sent, because it resets split.

The queue is emptied on `Connect`/`Disconnect`, so a stale `CmdTX` cannot key
the rig on reconnect.

**It keys CW by CAT** (2026-11-17): `rcCWByCAT`, `CWIsFactoryOwned` True, one
`cwchars` per message (`CommanderCWCharsMessage` -- the parameters field is the
RAW text, not a sub-field), queued like every set. The document has no speed,
no stop, no prosigns and no length limit, so: no `rcCWSpeedSync`; `StopCW`
withdraws only a `cwchars` still queued (`DiscardQueuedCommand`) and logs that
the rest is keyed to the end -- never invent an abort; prosigns undeclared
(literal); `CWFrameRule(0, False, 1.25)`. In SO2R, `EnsureSoleTransmitter`
cannot silence a Commander radio mid-message.

**FLRIG IS A NATIVE XML-RPC RADIO NOW, NOT A HAMLIB BRIDGE** (issue 5,
2026-11-22, NOT bench-tested). `uRadioFLRig` + the pure leaf `uFLRigXmlRpc`
took over the `FLRIG` enum registration (so profiles keyed `FLRIG` load it),
display name "FLRig (XML-RPC)", `[rlNetwork]`, port 12345, HamLib id 4 kept so
"Drive through HamLib" still reaches the bridge. The Commander shape, copied
not shared: no reading thread, a private `TIdHTTP` only the polling thread
touches (own IOHandler via `IndyLinkOwnHandler`, which now takes
`TIdTCPClientCustom`), sets queued, un-key owed across a dropped link. Method
names were read from the `flrig.exe` 2.0.12 string table, types from Hamlib's
`rigs/dummy/flrig.c` -- verify there before adding one. Mode names come from
`rig.get_modes`; the table only says what a name means. NOT declared:
`rcCWByCAT` (`cwio_*` is FLRig's own DTR/RTS keyer), keep-alive, PTT
confirmed. `rig.get_AB` is logged, not followed. `uTestRegistryTaxonomy`
carries FLRIG as a known divergence from the retired HamLib-only set.

**`RegisterRadioById`'s id must be a quoted LITERAL.** `Lint-RadioRegistry`
silently skips a call with fewer than two literals. A constant id once hid
this radio from the count and from the duplicate-name check.

**THE SERIAL TERMINATOR IS PER RADIO** (2026-12-19). `WriteNow`'s ASCII serial
arm writes `SerialWireText(s)` = `s + SerialCommandTerminator`: default `#13`,
`''` for `TYaesuSerial`. MEASURED on an FT-891 (field test, 2026-12-19): a CR
draws `?;`, then the radio silently DISCARDS THE NEXT COMMAND if it arrives
inside menu 05-07 CAT TOT (eaten at 100 ms at TOT 1000, at 2 s at TOT 3000;
TOT 10 is not a full cure); without the CR every command was answered. Kenwood, Elecraft and Flex serial are UNCHANGED and were
bench-run with the CR; the Orion still sends two (its own plus the base's).
Network writes stay on `bAddTermination`, a separate field on purpose
(`TKenwoodLAN` clears it, yet the TS-890/990 are serial too). The TX trace's
`Hex:[ ]` is now the WIRE bytes, terminator included; `( )` shows the bare
command. `uTestSerialTerminator` walks the registry: every ASCII serial radio
is in exactly one terminator list. A Yaesu ASCII connect prime is the virtual
`ConnectPrimeText` (FT-891: its poll text, no `FT;`). `SerialCommandTerminator`
is a read-only property; a driver's constructor sets `FSerialCommandTerminator`.
`SerialLinkIsOpen`, `WriteSerialText` and `WriteSerialBytes` are protected
virtuals ONLY as test seams (the probes in `uTestSerialTerminator` drive
`WriteNow` itself with no port); no driver overrides them.

## Before any "behaviour-preserving" swap

Prove equivalence **in both directions**, and expect the first check to say no.
Replacing `IcomRadiosThatSupportRIT` with `HasCapability(rcReadRIT)` looked
trivial, but no Icom *model* unit declares `rcReadRIT` — it is set once on the
family base — so the naive substitution would have disabled RIT clear for every
Icom. It was made only after comparing both sets and getting 13 vs 13 with an
empty difference.

## Oracles

```powershell
.\tr4w\build\Build-Tests.ps1 -Run     # CI-V, Kenwood, Yaesu ASCII/binary, Elecraft IF, Flex, HamLib IDs, registry taxonomy, capability pinning
.\build\Run-Lints.ps1                 # Lint-RadioRegistry, Lint-NoRadioTables, Lint-PollRadioState
```

**ASK THE RADIO BEFORE YOU ARGUE FROM THE CODE.**
`tr4w/test/bench/bench_icombands.lpr` connects a networked Icom and prints which
bands it says it has, raw payloads and decode both. It is read-only, it tears
its session down cleanly, and it takes credentials only from the command line.
It settled "can a radio enumerate its own bands" in eight seconds after code
reading could not, and in the same run exposed a false `$1E`-unsupported log
line that no compiler, lint, test or corpus could have seen — that class of
defect needs a radio that answers. Reach for it (or write its sibling) rather
than a throwaway. `bench_icomscope` is the same idea for the bandscope, but it
DOES touch the radio. **`FullBuild.ps1` builds both** (through `Build-Bench.ps1`,
after the unit tests), so a driver change that breaks them fails the build.

`tools/radiosim` **proves things about TR4W, not about radios** — when a driver
and the simulator disagree, suspect the simulator first.
`C:\Users\toms\projects\Hamlib` (`rigs/` backends, *not* `simulators/`) is the
independent reference.

**Bench status is the honest gate: one verified rig per protocol family.**
Verified under Delphi: Elecraft serial/network, Kenwood serial, Icom serial, Flex
CAT, Yaesu binary. Re-confirmed under FPC: K4, K3S, FT-1000MP. **Icom LAN: the
link is proven on TWO models only** -- IC-7760 and IC-9700, a 7 h 52 m soak under
FPC on 2026-09-27 (transport as of `38fd77b5`; changed since, not re-soaked); CW,
PTT and split over LAN, and every other LAN Icom, are not. **Unproven: Yaesu
ASCII, HamLib.** Keep `docs/RADIO_BENCH_STATUS.md` current.

## Coordinate with

`cw-keying` (the `TKYRadio` hierarchy, `rcCWByCAT`) · `tci-interface` ·
`serial-port-io` (transports, port identity) · `settings-config` (the radio
library, define-many/activate-one).

## An Icom in split, its filter, and the Shift keys (IC-7110, measured 2026-12-27)

- **Key-down in split pushes the TRANSMIT VFO's mode and frequency** (`$01`, `$00`), and neither push names a
  VFO. `PushNamesNoVFO` (split on, `$25`/`$26` supported) takes such a push as a hint only and asks
  both VFOs by name; `$26 00` answers rightly all the while. Written into VFO A, it showed A in B's mode during
  every message. Measured on the 7110 only: the 7610, 7760 and 7100 share the code and are unmeasured.
- **MAIN AND SUB ARE RECEIVERS, NOT VFO A AND B** (IC-7110 and IC-9700: `FMainBandProcessingOnly`). Each has its
  own A and B; `$25`/`$26` reach MAIN's pair only, and every command that names no receiver means the SELECTED one.
  Selecting SUB pushes its mode and frequency, which put FM on a 20 m CW frequency. The 7110 transmits on MAIN with
  SUB selected (NY4I, 2026-12-28), so SUB is ignored: a push only prompts the questions to MAIN, and VFO A is set
  with `$25 00` / `$26 00`. The 9700's transmit side is not measured. In
  its SATELLITE MODE `$25`/`$26` are refused (its guide), so the 9700 asks `$16 5A` first on a link and
  with each poll, and `VFOsAddressable` is False until the answer is OFF: the `Query*` and `Set*` routines send
  nothing, both VFOs read as unknown, `uRadioPolling.ForgetReportedModes` drops the last mode (a contact's EXTENDED
  mode comes from the radio status), an inactive radio keeps its band and mode memory, and `uRadioPolling` clears `LastDisplayedFreq`, which is what a contact is
  LOGGED with and which a report of 0 leaves alone. A refused `$25`/`$26` asks `$16 5A` at once (`CommandRefused`, after any refusal but its own), which beat the poll by 0.8 s on a 9700.
  Band and mode in the main window stay the last ones until the operator changes them, which the poller leaves alone. A mode of
  `NoMode` means "cannot say", so the CW-by-CAT end and flush tests take it like CW. What `$05`/`$06` tune then has
  not been tried. On the 7610 and 7760 the code takes SUB AS
  VFO B; not checked against their guides.
- **A radio names no window unit** (issue 585, held by `Lint-Layers`). To warn the operator a driver calls
  `WarnOperator`; `uProgramMain` hands its receiver to `SetRadioWarning`, and that shows the box. It is called
  from the reading thread. Still to move: `QuickDisplayError` in the IC-9700 and TCI, `Tree` in HamLib.
- **THE TRANSVERTER OFFSET IS ADDED IN ONE PLACE AND TAKEN OFF IN ONE PLACE** (issue 345): a driver's `vfo[]` and
  `OwnFrequency` are the RADIO's frequency, `frequency[]`, `band[]` and `CoversFrequency` are ON THE AIR, and
  `RadioObject.SetRadioFreq` subtracts it. A driver that asks whether its own frequency is covered calls
  `CoversOwnFrequency`. The editor, the profile and the import ask `TransverterOffsetInRange`.
- **The filter is the operator's**: `ICOM FILTER BYTE` -> `tIcomFilterWidth` -> `AdoptFactoryObject` ->
  `ApplyFilterNumber` -> `FFilterNumber`, sent with every `$06` and `$26` mode set, in every mode. 0 is FIL1.
- **The name clash that hid it.** A global integer in `logradio` had the same name as uCFG's list of legal
  values, and an integer passed as an open array compiles as a list of one. So only 0 was legal, and the log
  said "not one of its allowed values" for 1, 2 and 3. Read `tr4w.log` for `NOT applied` before the driver.
- **RIT carries a sign byte** (`$21 00 lo hi sign`); without it a negative offset goes positive. All RIT and XIT
  writes go through `SendRITOffset`.
- Shift keys: 20 Hz a step for the VFO, 10 Hz for RIT, one frame a step. Pins: `uTestIcomSplitFilterRIT`.
