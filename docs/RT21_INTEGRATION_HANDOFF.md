# Green Heron RT-21 integration handoff

Prepared December 2, 2026 for the agent continuing the RT-21 work on `main`.
Commit `582068c93` integrated the original rotator WIP. The discovery fix, cursor
feedback, logging, and regression coverage are working-tree changes based on
`fdaab793f`. NY4I is taking the next operator test on the physical controller.

## Build and test entry points

- Rebuild with `pwsh -NoLogo -NoProfile -File tr4w/build/Build-App.ps1` from the
  repository root. The standard Windows output is
  `build-out/app-x86_64-win64/tr4w_fpc.exe`. Use `tr4w/target` as the working directory
  so the executable reads the station data and writes the normal log there.
  [Rebuild log](../build-out/rt21-handoff-build.log)
- The side-by-side `tr4w/target/tr4w-rt21-test.exe` contains the binary used for the latest
  Windows GUI smoke. Run one TR4W instance against the station directory at a time.
- Filter the station log for `[RT-21]`. INFO records the search and its outcome,
  DEBUG records the scan size and the identifying reply, and TRACE records each
  probe, transmitted query, bounded reply in hex, and timeout or connection error.
  TCP turn exceptions use the same file logger.

```powershell
Get-Content -LiteralPath .\tr4w\target\tr4w.log -Tail 500 |
   Select-String -SimpleMatch '[RT-21]'
```

## Discovery failure and fix

The station controller at `192.168.73.201:6555` accepted a TCP connection and
returned `38.0;` for `BI1;`. It stayed silent on repeated `R11;` firmware queries.
Its `R21;` status reply was `01 30 00 3E 33 38 2E 30 3B` in hex, which carries the
heading and an idle status byte. Requiring a firmware reply made discovery reject
this controller. TCP turn setup used the same requirement. The updated read-only
probe confirmed the same endpoint in 641 ms. Physical movement is a separate bench check.
[Live probe log](../build-out/rt21-find-live.log)

- `TRT21TCPConnection.Identify` is shared by discovery and TCP turn setup. It
  checks `BI1;`, then `R11;`, and uses `R21;` as the fallback. The fallback checks the
  RT-21 status prefix and a valid heading, so a bare heading still needs a matching
  firmware reply. Firmware stays empty when status confirms the controller.
  [TCP transport](../tr4w/src/rotatorFactory/uRT21TCP.pas) · [Reply parser](../tr4w/src/rotatorFactory/uRT21Protocol.pas)
- Find tries an entered host first. With the host blank, it starts with eligible
  local IPv4 addresses, capped at a `/24` per interface. It probes ports 6555 and
  6665 plus a supplied custom port. The LAN scan has a 14-second budget for starting
  probes, with time for probes already in flight to finish.
  [Discovery](../tr4w/src/rotatorFactory/uRT21Discovery.pas)
- Preferences and the Setup Wizard share the Find button and native wait cursor.
  The cursor clears on completion, Cancel, or leaving the form. Confirmation
  displays the model name when the firmware version is unavailable.
  [Find UI](../tr4w/src/ui/lcl/uRT21FindDialog.pas)

## Verification completed

- Windows x64 application build passed. The unit suite passed **684,206 assertions
  with zero failures**. The rotator tests cover firmware identification, status
  fallback, rejection of a plain heading as identity, and repeated turns over one
  loopback connection. [Unit log](../build-out/rt21-find-final-tests.log) ·
  [Rotator tests](../tr4w/test/unit/uTestRotatorFactory.pas)
- The Windows Setup Wizard smoke used only loopback controllers. It verified that
  the native wait cursor appeared, cleared on Cancel, and cleared before the
  successful confirmation. The app log recorded the fallback at DEBUG and discovery
  success at INFO. [GUI summary](../build-out/rt21-gui-smoke/rt21-20261203T020745/summary.json)

## Remaining integration work

None in code. The physical bench checks below remain.

## Closed on the rotator-notice branch

- **Show when a TCP turn is dropped.** Every discarded turn passes through
  `TRT21TCPLink.DropTurn`: one Warn line (`[RT-21] host:port turn to N degrees was
  not sent: <reason>`) and the owner's callback. The cases are: expired before it
  could be sent, inside the reconnect backoff, expired while the controller was
  checked, a failed connection, and expired while a Find holds the link. A held turn
  is now dropped AT its expiry, so the operator hears of it during the Find. A
  turn REPLACED by a newer one is not a drop (Debug line only), and one discarded
  because the link is closing is logged at Info with no notice. The callback runs
  on the link thread. `uRotatorControl.RotatorTurnDropped` packs the heading and a
  turn id into one `PtrInt` for `uMainThread.RunOnMainThread`, so the queued call
  holds no pointer to a rotator or link. On the main thread, the notice line shows
  `SRotatorTurnNotSent` ("Rotator turn to N degrees was not sent. Issue the turn
  again.", in every catalogue). `RotatorBeamHeading` drops to -1 only when the
  dropped turn is still that rotator's newest (`TLiveRotator.LastTurnId`), so an
  older drop never clears a newer turn. Finalization sets `GClosed` before freeing
  the links, which stops new hand-overs and makes an already-queued one do
  nothing. A dropped turn is never re-queued, so a reconnect cannot replay it.
  Tests: `Test_RT21DropDuringFindIsShownAndNotReplayed` and
  `Test_RT21DisconnectRecoversWithoutReplay` (the loopback fixture hangs up on a
  connected link), plus the wording pin. It has not been seen on a screen; that
  check is item 2 below.

## Closed on the rt21-followup branch

- **Find with a one-client controller.** The RT-21 accepts one TCP connection at a
  time. `FindRT21` holds every live link while it runs: each worker closes its own
  socket, arms no backoff, and sends a still-unexpired queued turn afterwards. A
  loopback fixture that closes a second client covers first setup and rediscovery.
- **Unrelated Preferences saves.** `ConfigureRotators` keeps the live rotator when
  the driver and the settings its transport uses are unchanged, so the connection,
  queued turn and last heading survive. Preferences validates the active TCP
  endpoint only when it was edited or newly selected since load. The key function is
  unit tested; the form wiring has no automated test. The radio side's
  `TAppliedRadioSnapshot` holds radio and keyer definitions by slot, so it was not
  reused: here the live rotator itself is the record of what was applied.
- **Legacy `ROTATOR TYPE`.** TCP drivers are no longer offered. A file that already
  holds `RT21 TCP` loads it unchanged; with an empty rotator library the turn logs
  the missing host and port.

## Physical bench checks

1. With other TCP clients disconnected, try **Find RT-21** with a blank address and
   with the exact host and port. Check cancellation and the wait cursor. Accept the
   result, save it as the active rotator, and verify that the endpoint persists.
2. Use the normal TR4W turn command and confirm the heading on the controller. Check
   repeated TCP turns, rediscovery after a turn (the controller must free its one
   connection within the 250 ms Find allows; this is not measured), and recovery
   after a power cycle.
   Verify that a previous turn does not replay after reconnect. With the controller
   unplugged from the LAN, issue a turn: the main window's notice line should read
   "Rotator turn to N degrees was not sent. Issue the turn again." Record firmware if
   it can be read locally and save the relevant `[RT-21]` log lines.
3. Select **Green Heron RT-21 (Serial)** and verify turns at the controller's configured
   4800 and 9600 baud settings. Check unplug and replug, and a controller power cycle
   while the COM adapter remains connected. Update the native serial instructions
   and record the actual hardware results in the [rotator bench status](ROTATOR_BENCH_STATUS.md).

The current feature sends whole-degree turns. Stop and live azimuth readback are
separate features.
