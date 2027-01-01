# TR4W Change Log

**This is a developer-level document with far more technical detail than is needed for most users of TR4W.** While you are welcome to read it for the internals of how it all works, if you are just interested in the changes that may affect how you use TR4W, the RELEASE NOTES may be of more value to you. You can find those [here](/RELEASE_NOTES.md).

> TRLOG 4 Windows — Free Amateur Radio Contest Logging Application  
> Repository: [github.com/TR4W/TR4W](https://github.com/TR4W/TR4W)  
> Generated: 2026-03-19

## Contributors

| Call | GitHub | Commits (as of 2026-12-29) |
|--------|--------|---------|
| N4AF — Howie Hoyt | [@n4af](https://github.com/n4af) | 346 |
| NY4I — Tom Schaefer | [@ny4i](https://github.com/ny4i) | 4,499 |
| GM0GAV — Gavin Taylor | [@gm0gav](https://github.com/gm0gav) | 12 |
| K0TI — Dan | [@Dan-K0TI](https://github.com/Dan-K0TI) | 10 |
| Vojtěch Šádek | [@vksadek](https://github.com/vksadek) | 1 |
| Dmitriy Gulyaev UA4WLI | | (Original Author of Win32 Port / Pre-GitHub)|
| N6TR - Tree | [@n6tr](https://github.com/n6tr) | (Original TRLOG (DOS) Author) |

Various contributors along the way

---

<!-- D12-CHANGELOG-BASELINE: 51fd7b6d -->

<!--
The marker above is what /update-changes reads to decide what is already
documented: only commits AFTER that sha are in scope. It lives HERE, near the
top, because that is where the tooling looks for it -- the prose explaining the
D7 boundary now sits immediately above the 4.x history itself, where its claim
is true.
-->

## Unreleased

<!--
In-arrears versioning: new developer-facing entries accumulate here as commits/PRs
land; the version number is assigned later, when a release is cut. To cut a release:
rename this "## Unreleased" to "### X.X.X (YYYY-MM-DD) — HANDLE", move it under the
appropriate month group below, and bump tr4w/src/Version.pas to match.
-->

### 5.1.31 (2027-01-01) - NY4I

#### Scoring (`src/trdos/`, `uCallSignRoutines.pas`, `uCallStation.pas`) — Issues #601, #604, #606, #378

- A dupe never takes a multiplier. MM/W1AW is portable; a zone outside the contest's range is no
  multiplier; a WPX prefix needs no country.
- **`uCallStation`** decides the country, zones and continent of a log under another country's
  callsign, for New Contest, `/IMPORT` and File > Import.
- **`SentYearCountsAsWorked`** and `LOGDUPE.SentMultiplierNewOnSheet`: KVP rule VI.
- `tools/public-logs/frozen_scores.py` scores a fixed set of public logs again. The logs are not
  in the repository.

#### Contests (`src/contestFactory/`) — Issues #359, #166, #378, #388, #597, #342

- New classes for the Commonwealth Contest and the UKSMG Summer Es. A contest can state its own EDI file.
- WAE states who may exchange QTCs. County names come from the FIPS 6-4 list.

#### Logs (`uADIFRecords.pas`, `uLogRestore.pas`, `uRestoreChoice.pas`) — Issues #600, #242, #340, #21, #327

- **`SplitADIFRecords`** cuts an ADIF file by its tags, for both import paths.
- **Restore**: all or nothing. An older schema is upgraded on a copy; the identity is read from the file.
- `LogStoreTellPeers` sends one intercom line when a log stops being saved and one when it is saved again.
- Cabrillo header values are stored in the log.

#### User interface (`src/ui/lcl/`) — Issues #594, #595, #596, #599, #605, #278, #462, #1, #340

- `AskForNoFocusWhenShown`: on X11 a window refuses the keyboard while it opens.
- The Stations grid asks for the rows it shows. `ApplyAccessibleName` names the boxes in Preferences.

#### Digital, cluster, clock — Issues #464, #426, #416, #496

- fldigi messages go out as one transmission for each keypress.
- `{MY_STATE_DISTANCE}`; a command over the limit is refused.
- The clock watch runs hourly and when the wall clock jumps against the monotonic one.

### 5.1.30 (2026-12-30) - NY4I

#### Serial ports on Linux (`uPortAddress.pas`, `ComPortEnumerator.pas`, `uSerialPort.pas`) — Issue #565

- **The store holds the permanent name** (`/dev/serial/by-id/...`). `SavedDeviceName`,
  `EffectiveDeviceName` and `ShownDeviceName` answer three questions; `KeepPermanentPortNames`
  converts saved nodes at start-up.
- **`TSerialPort.UnixReadTimeout`** replaces FPC's `SerReadTimeout`, which never returned on Linux
  once the adapter was gone. Pinned by `uTestSerialUnplug` with a pseudo-terminal.

#### Start-up and user interface (`uProgramMain.pas`, `src/ui/lcl/`) — Issues #380, #585, #592

- `InstallCompleteOrAccepted` runs before the wizard; `MissingInstallParts` includes `cacert.pem`.
  `TCallbookRecord.Failed` tells a failed lookup from an unknown call.
- `TSearchBox.DoEnter` takes no focus while its page is hidden (gtk2).
- **`uShiftKeys`** tells left Shift from right on each platform; AppKit answers on macOS.
- The default button stands last on macOS and GTK; button icons follow the desktop's setting.
- `uLCLCoexist` is `uLCLApplication`. `Lint-Layers` keeps radio, contest and domain units away from
  the windows.
- A setting the open contest depends on is held until the restart.

#### Radios and messages — Issues #66, #334, #561, #569

- K4: the RIT offset is worked out and sent as `RO`; `RU;` and `RD;` do nothing with RIT off.
- Voice memories: Kenwood over the network sends `PB01;` and `PB1<n>5;`; HamLib uses
  `rig_send_voice_mem`. The phone S&P call can be one.
- `{MY_CNTY}`, `{MY_POWER}`; `{MY_STATE}` is always the state. FLRig and DXLab Commander send the
  mode on a change of band. The port warning covers rotators.

#### Contests — Issues #52, #268, #376, #389, #471

- Vermont: the contest states its dupe group by mode; no lookup fills the exchange.
- LZ DX: multipliers for an LZ entrant. WAE: a QTC series is activity.
- What each contest registered by its id writes of an exchange is pinned.

#### Log and network — Issues #184, #336, #453, #536, #586

- The operator is filled in before a contact is sent anywhere, and on import. A new check lists
  contacts without one.
- QRZ: `LOGID` or `LOGIDS`, and a sentence for each refusal.
- A row with an unknown band or mode is refused by the log's writers and counted for the operator.

#### Build — Issues #531, #588

- Every redirected program goes through `Invoke-Tr4wNative` (Windows PowerShell 5.1).
- TRMASTER build: HamDB names only calls outside the US and Canada.

### 5.1.29 (2026-12-29) - NY4I

5.1.28 was tagged and its draft release was not published.

#### YCCC box and TRMASTER.DTA, since 5.1.28 — Issues #531, #591

- `So2rEnable` has a setter effect: `StartYcccSwitching` and `ApplyYcccSwitching` open and close
  the box without a restart. `TSearchBox.OnOpening` refills the keyer editor's port list.
- `TRMasterFileDate` reads the `VERyyyymmdd` call. An older download waits (`tmdOlder`) until the
  operator answers. `uTRMasterDownloadResult` is a leaf, for unit initialization order.
- TRMASTER build: names from HamDB for calls QRZ has none for, and the Marconi Club members (User3).
- `publish-trmaster.yml` puts a pushed `TRMASTER.DTA` on `tr4w.github.io`.
- `release.yml` builds every platform at once. Lints, bench builds and the unit tests run side by
  side, and the checked tests run in four processes.

#### Sent exchange stated by the contest class (`uContestBase.pas`, `src/contestFactory/`) — Issues #577, #567

- **`DescribeSentExchange`** is the one statement of what we send. The log, UDP, HamScore, the
  main window, the default messages (`{EXCHANGE}`) and `STX_STRING` read it. `uADIFExchange` is gone.
- `DescribeWorkedStation`: what a contact tells beyond the words sent; POTA's state from its parks.
- Prefill of the received exchange is the contest's choice; Makrothen refuses it.
- The everyday state is no longer sent where a contest asks for a serial or a code.

#### Edit QSO and submodes (`uEditQSOForm.pas`) — Issues #571, #580, #582

- The received exchange is corrected as text and read by the contest's parser. What it reads
  differently moves; a value corrected by hand stands.
- The edit is announced after the rescore, from the row as stored. A rescore that cannot read the
  whole log writes nothing.
- A contact with no submode takes it from the program's mode. Unknown digital modes are listed
  before an ADIF or Cabrillo export.

#### Icom (`src/radioFactory/`) — Issue #345

- Network: one caller goes on asking "are you there"; a token is given back on disconnect; a
  refused or silent session is "Radio not ready", through the refusal mechanism of issue 539.
- Split: both VFOs are asked by name. `ICOM FILTER BYTE` and a negative RIT are sent correctly.
- IC-7110 and IC-9700: MAIN only (`FMainBandProcessingOnly`). IC-9700: satellite mode ($16 $5A)
  is unknown, on or off, and no frequency is used until it is off.
- **`TRadioDiscovery`**: a radio registers its own search, and the editor asks for declared traits.
- `TransverterOffsetInRange`, asked by the editor and the profile. A frequency the transverter
  cannot reach is refused before anything else changes.

#### CW (`LogCW.pas`, `uWinKey.pas`, `uYCCCKeyerPort.pas`) — Issues #547, #564, #565, #569, #590

- **The YCCC keyer** is a WinKeyer on another port: `uYCCCKeyerPort` is a `TSerialPort`. The box is
  found on Win64 (two structure sizes were the 32-bit ones). `uWinKeyerPorts` decides the port.
- YCCC box: found when plugged in, status window, headphone modes, Latch, Split Stereo, `OTRSP=`.
- CW by CAT: receive ends a message once its text should have gone out, or after two word spaces.
- Elecraft: the mode is sent whenever the band changes, decided before the frequency is sent.
- Keyer editor: Test, and the keyer's own numbers in gray. `--winkeyer-test-port` connects the
  emulator in `tools/winkey_peer`.

#### Contests — Issues #22, #35, #133, #268, #287, #320, #331, #335, #466, #469, #473, #540

- **New**: BARTG Sprint75 and Sprint PSK63, on the base of the January Sprint.
- **`WholeLogMultiplierCount`**: Vermont's FT8 grids and the counties a mobile activated.
  `ReportedMultTotals` gives the totals window, the summary sheet, the 3830 report and score
  posting the multipliers of the score.
- Station category reaches scoring: Oklahoma, Missouri, Tennessee, Louisiana. Open: Wisconsin and
  South Carolina.
- `MY BRANCH NUMBER` (Jock White); an old log's MY ZONE is moved on open.
- RSGB RoLo: a passed-on locator, 80 m only. CQ 160: one base for CW and SSB; an import keeps
  the zone of a DX station.
- CQMM, Idaho, New England and IARU HF follow their rules. South American WW reads `599 NA`.
- `RefuseExchangeWord`: the caret goes after the refused word.
- `ImportSkipsRefusedRecord`: ARRL 10 leaves out a bad /MM record and reports it.
- Self-spotting is asked of the open contest.

#### ADIF, UDP, band map — Issues #493, #541, #573, #574, #575, #576, #578

- Import of a county line makes the rows it was (`uCountyLegs`); a bad list leaves one QSO.
- `CREATED_TIMESTAMP` is UTC. A bare ADIF record on UDP 2333 is accepted.
- `lookupinfo` is sent on Enter, F1 and Space, once for each call. New `QSORDER PORT`.
- Band map: sorted by each spot's own heading; old spots dropped on load.
- PARTIAL CALL ENABLE and WILDCARD PARTIALS are retired; nothing read them.

#### Windows, network, storage — Issues #42, #184, #381, #536, #542, #568, #583, #584, #585

- A message box is raised last on return to TR4W (Windows). F1 shows the whole help of a setting.
- Statistics window: QSOs and last 60 minutes by operator.
- A backlog is sent by key, 128 rows to a statement, in slices of about 30 ms. A contact from
  another station redraws the log, and a network message is handled once.
- SQLite is loaded once and stays loaded: a race at the first connection.
- `logger`, `wsjtx`, `externalLogger` and the warning box left `MainUnit` and `TF`.
- gtk2: Enter and Esc in the call box; the entry field takes a function key.

#### Build and tests — Issues #144, #390, #474, #489, #543

- Linux builds with Lazarus 4.8. The corpus, the ADIF round trip and adifmt run on Linux, the Pi
  and macOS. `FullBuild.ps1 -Checked` runs the unit tests under heaptrc for a tag only.
- `Build-Tests.ps1 -Suite` runs named suites. `--unattended` ends at a message box on gtk2.
- 317 export cases from sponsor rules. All 216 contest matrix records and the 13 rescore baselines
  are frozen again.
- `po_prune` and `po_merge` retire a removed string and keep every translator's text.

### 5.1.27 (2026-12-24) - NY4I

5.1.24 to 5.1.26 were tagged and their draft releases were not published.

#### Two radios: who is keyed (`uCWKeyerBase.pas`, `uCWKeyerCPU.pas`, `LogCW.pas`, `logk1ea.pas`) — Issues #538, #544 to #547, #549, #550, #552

- **`CWKeyerFor(radio)`** chooses the keyer from the radio's own CW output in the station
  profile (CAT, WinKeyer, YCCC, CPU). `ActiveCWKeyer` answered for the active radio and an open
  WinKeyer keyed both.
- **CPU keyer**: a message carries the radio it is for, from its first element to its last. One
  ring, one owner; the other radio's lines are down before it starts.
- **PTT** is dropped by the method that raised it, on the radio it was raised on, whatever the
  mode or the settings have become.
- **`{INACTIVE}`, `{INACTIVE_SWAP}`** (`uMessageText.pas`) stand for `<01>` and `<02>`;
  `UpgradeOldMessageCodes` rewrites stored messages. With two radio mode off they are refused.
- **`SO2R enabled`** of the profile in use and TWO RADIO MODE are one value.
- **Band map**: "Tune inactive radio to <call>"; In Band Lockout is asked there too.
- **TX boxes** (`uTXInhibitView.pas`) follow the keyed radio's `tPTTStatus`.

#### WinKeyer (`uWinKey.pas`, `uKeyerEditForm.pas`) — Issues #550, #551, #560

- Key port per radio. The speed pot is left in control with speed 0; minimum 10, range 40.
- A keyer that reports nothing within two seconds of CW is reported and asked for its status.
- **Sidetone**: an unset one is shown empty; `SelectByTag`'s first-row fallback showed and saved
  4000. For a WinKeyer 3 it is read from the memory dump (00 0C), once per port and start:
  complete dumps only (256 or 288 bytes), retried after a failure, kept under a lock. The list's
  first line has the value '' (`SKeyerOwnSidetone`). `TKeyerDefinition.Create` turns it on.
- **`wkReadAnswer`** passes over pot ($80..$BF) and status ($C0..$FF) bytes while the open waits
  for the echo and the version. A pot byte was taken for a wrong echo.
- **`TCWKeyerCPU.MethodLabel`** names a WinKeyer that is set up and not open, as it does a
  keyer port that is not open.
- **`TSerialPort.IsPresent`** (`ClearCommError` on Windows; the device node and `TIOCMGET` on Linux, the Raspberry
  Pi and macOS) is asked once a
  second by the reader thread. Two misses close the port, and
  `wkKeepConnected` (`OneSecondTick`) tries to open it every two seconds. `wkAnswers` greys the cell of a keyer
  that said nothing about its CW.
- `DescribePortUsers` (port list notes), `DescribeTwoWinKeyers` (refused at Save; shown at start).

#### QSO parties (`uContestStateQSOPartyBase.pas` and the parties) — Issues #481, #555 to #559, #562

- **`TDXExchangeRule`**: each party states what a DX station sends. The prefix is taken from the
  call; `{MY_DXCC_PREFIX}` is a message token.
- **Default exchange in every party**: Virginia, Pennsylvania and Idaho had none, nor Texas in
  state. `CanonicalFromCQTemplate` then stored the received text as the sent one. A registry walk
  pins it.
- **`ReturnInSAPOpMode`**: a loop that parsed a county line again and again is gone, with
  the hang it caused.
- **`TExchangeSetNoted.WriteRSTLocation`** was missing: a DX station's Texas log raised
  `EAbstractError`.
- **`TContestBase.ApplyADIFImport`** stores the QTH of a place found in the exchange, in a state
  party. CNTY had nothing to look up.
- **ADIF import** locates the call before the contest reads the record. A DX station's own prefix
  is asked of no state table, at import or export: 'G' was Georgia.
- The start-up check does not ask for MY STATE of a DX entrant that sends a prefix or DX.

#### Other contests — Issues #188, #391, #509, #513, #518, #535, #553, #562

- **ARRL RTTY Roundup import** stores what typed entry stores: the state is looked up and counts.
- **A refused exchange always has a reason** (`ExchangeErrorMessage`), walked over the registry.
- **`HoldOpenLogStation`**: while a changed callsign, country or continent would choose another
  exchange, the open log's rules go on with the station it was opened with. A QSO records the
  station as it is (`StationInSettings`).
- Field Day: the section is found first. Sweepstakes: the remembered exchange leaves room for the
  serial. `SendsSectionNotState` for Sweepstakes and the Field Days.

#### POTA (`uContestPOTA.pas`, `uParkPickerForm.pas`) — Issues #510, #512, #515, #516, #524

- MY PARK is a contest's fact only. A park saved for the station is ignored and logged.
- `TfrmParkPicker` opens from This contest's values. A park the list does not hold is a caution.

#### Preferences — Issues #487, #511, #519, #525, #528 to #530, #532, #533, #537

- `TPrefsForm` writes nothing before Save; Cancel restores. Refused values are named on every page.
- `TSearchBox` replaces the pick-from-a-list combo boxes.
- Settings copied into globals at start-up now apply at Save. The YCCC box is given the stereo
  state when it opens.
- Station: the CQ and the ITU zone are the station's own; a cleared country is the callsign's.

#### Dark mode (`uDrawingDark.pas`, `uMainForm.pas`) — Issue #408

- macOS: `NSAppearance` by setting, Light by default. gtk2: the theme's own colors decide.

#### Links and logging — Issues #252, #520, #523, #539, #548, #563

- DXLab Commander: all DDE work is on its own thread.
- TCI client: the server's close reason is kept and shown, and the retry slows. TCI server: the
  watchdog puts both radios in receive.
- External loggers: Resync works while a logger is switched off.
- `tr4w.log` can be cleared while TR4W runs.
- **`ParseCTYRSS`** finds the CTY.DAT post by its title. It read the first post only.

#### Build and tests — Issues #458, #477

- `Build-App.ps1` and `FullBuild.ps1` stop with exit code 3 when TR4W is open.
- The contest matrix records no export text; 117 records frozen again, no points changed.
- GUI suite: cases for Preferences, the parks, the parties, the open log, the keyer's settings and
  real ADIF imports, with approved reference pictures.
- The unit suite runs on macOS again; a message box fails its test and never waits.

### 5.1.26 (2026-12-22) - NY4I

5.1.25 built on every platform but its draft release was not published, so that this could
go out with it.

#### POTA state in ADIF (`uContestPOTA.pas`)

- **Export**: `EmitADIFExchangeFields` writes `STATE` from `DomesticQTH`, where the parser
  keeps a typed state, with a park or without one. It read `ExchString`, and stopped before
  `STATE` for a contact with a park. An ARRL section is not a state and is not written.
- **Import**: `ApplyADIFImport` keeps `STATE` beside a park. It was read only without one.
- **`uTestWRLDelivery`** uses `ADIFContactForExternal`, the record the WRL logger is given.

### 5.1.25 (2026-12-22) - NY4I

5.1.24 was tagged but its draft release was never published: the Linux and Raspberry Pi
jobs failed the unit-test gate (see the layout test below).

#### POTA: reports, repeat location, grid (`logstuff.pas`, `uReceivedParks.pas`, `uContestPOTA.pas`) — Issues #505, #506, #507

- **Reports**: `ProcessRSTAndPOTAPark` stores a report typed alone in `RSTReceived` (it was
  `RSTSent`). `IsReportPairWord` reads `559/549`, `559/` and `/549` as sent/received; two
  plain reports are refused (`SPOTATwoReports`).
- **Ctrl-T**: `logsubs2.tAddQSOsToLog` stores the last logged contact's parks and state
  (`RepeatedLocationText`, `SetLastLoggedLocation`) once the record has committed. The parks
  were stored while an exchange was parsed and never cleared.
- **Log columns**: `logColRSTSent`, `logColRSTReceived` and `logColState`, stated by POTA
  alone.
- **`TContestBase.HasQSOPoints`**: True by default, False for POTA, pinned over the whole
  registry; `ContestLogColumns` drops `logColPoints` where it is False. Scoring is unchanged.
- **Parks worked**: `uParksWorked.TParksWorked` counts distinct parks per band; `uTotal`
  shows the row where `OffersParkTools` is True. `US-4562@US-CA` counts as `US-4562`.
- **The reminder** is `mweParkReminder`; its right edge is `uMainLayout.TotalsGridRight`.

#### On-deck call (`trdos/logwind.pas`) — Issue #505

- **`IsOnDeckCallWord`**: a `/` word of digits only is not an on-deck call.
  `LookForOnDeckCall` runs before any contest reads the exchange and removed POTA's `/549`.

#### Passing the mic (`uOperatorSwap.pas`, `MainUnit.pas`) — Issue #508

- **Swap operator** (`menu_swap_operator`, Ctrl+O) logs in `GPreviousOperator`. Login, OPON,
  a click on `pnlCurrentOperator` and Swap share `PromptOperatorLogin`.

#### Sent exchange above the call field (`uSentExchangeDisplay.pas`)

- **`OnAirCWReportText`** shows the report as keyed (5NN) on CW. It replaces only the report
  word, so a serial number of 599 stays. Logged and exported values are unchanged.

#### World Radio League (`uWRLContact.pas`, `uWRLClient.pas`, `uExternalLoggerActions.pas`)

- **Activities**: references go without `@location`; `state` is the ADIF `STATE`, else the
  one state every located park names (`SharedStateOfPOTAReferences`); at most 7 per side,
  with an operator notice for the rest. The ADIF record is unchanged.
- **`--wrl-api <url>`**: replaces the API address for one run, command line only, for a mock
  server. It is logged as a warning and shown in the WRL status. A key is still sent over
  https only. File > Open Log passes it on.
- **`bench_wrl`** runs the real WRL client against a mock server; `docs/WRL_API.md` is new.

#### Zones (`trdos/logstuff.pas`)

- `ProcessRSTAndZoneExchange` logs why it refused a zone. A registry-walk test pins that
  every contest looks up the zones it counts.

#### Tests

- **`uTestParkListFrame`** measured a form that was never shown, so its children were never
  aligned: it passed on Windows and failed on gtk2. It shows the form off screen now, and
  an empty State row slot in `uParkListFrame` is hidden instead of 0 high (#501).

### 5.1.24 (2026-12-22) - NY4I

#### Language resource (`tr4w/build/`) — Linux and macOS can now regenerate it

- **`make_language_res.py`**: a Python port of `Make-LanguageRes.ps1`'s trimming,
  fuzzy-flag and `\r`-escape rules, calling the same `fpcres` the Windows generator
  does. `fpcres` was never actually Windows-only -- it ships with every FPC install,
  including the ones already on `linux-ci-build` and `mac-ci` -- only the PowerShell
  generator script was. Proved byte-compatible with `LanguageResStamp.ps1`'s manifest
  hashing (all 23 existing hash lines matched exactly) and checked end to end against
  a real `fpcres` build on `linux-ci-build`: all 21 `TR4W_<LANG>` catalogue entries came
  out identical to the currently-shipping Windows-built `.res`. The one remaining,
  pre-existing difference is the LCL's own `lclstrconsts.<lang>.po` catalogues, which
  were already deliberately excluded from the stamp because they belong to whichever
  Lazarus install the generator finds, not to this repository.
- **`check-language-res.sh`** now tries `make_language_res.py` before reporting a stale
  `.res` as a failure, instead of only ever refusing to ship one. A failed attempt (no
  `python3` or `fpcres` on the machine, or the result still not current) falls through
  to the same STALE report it always gave.
- **`LanguageResStamp.ps1`**'s manifest adds `make_language_res.py` as a third hashed
  input, alongside the two `.ps1` files, so a change to any of the three generators
  invalidates the stamp the same way.

#### POTA (`src/uPOTAActivation.pas`, `src/uPOTAReference.pas`, `src/contestFactory/uContestPOTA.pas`, `src/ui/lcl/uParkListFrame.pas`, `src/ui/lcl/uNewContestForm.pas`, `src/uNewContest.pas`, `src/domain/uLogNaming.pas`) — Issues #398, #399, #400, #500, #501, #502, #503

- **Park list in New Contest** (#398): the free-text MY PARK box is replaced by a searchable park
  list frame (search by name or reference, multi-add, park names shown; an invalid reference is
  named and refused). `Lint-FormDefaults` now checks frames as well as forms. GUI cases
  `bench_parks398.py` and `bench_specialcalls.py` added. (`42ac9809a`)
- **One record per contact** (#399): an n-fer is one row, one QSO, one point and one ADIF record
  listing every park, instead of a row per park; an older log holding per-park rows still exports
  one record. No database change. The exchange parser no longer uses `ParseArray`, which wrote past
  its buffers on five or more words. The park list is also used for My Park in Preferences, and a
  new activation starts with no parks chosen. (`dca31ba29`)
- **Activation state, located parks, Park column** (#400): New Contest asks for the activator's
  state when the parks do not settle it (stored with that log, never the station's). Export writes
  `MY_STATE`, and `MY_POTA_REF` as `US-4562@US-CA` for a multi-state park (`MY_SIG_INFO` stays
  plain); the `@` form is accepted on import and as a typed worked park, and `@` is never treated
  as part of a callsign (Enter had taken `US-4562@US-OR` as a corrected call). One-time offer to
  download the park list. The QTH column is headed Park, two parks wide, wrapping. The unit-test
  program now records its main thread before any suite (a queued notice was re-queuing forever
  without it). (`9e5ac57c0`)
- **Unlisted park needs a stated state** (#400): with a listed and an unlisted park together, the
  listed park's state is no longer filled in; `MY_STATE` is written only when stated, and a state
  TR4W filled in is cleared when another park makes it uncertain. (`946d4b71b`)
- **Park/state conflict refused** (#502): `uPOTAActivation.ParkStateConflict(parks, state)` returns
  '' or a sentence naming the park and its state. New Contest's OK rule and Preferences > Station
  Save both refuse on it; re-evaluated on every add/remove. It never judges an unlisted or
  unlocated park, a non-US/Canada park, or a value that is not a state code (MY STATE may be a
  county elsewhere). `Test_AParkNotInTheStateIsRefused`; `Test_NewContestShowsTheListForAnActivator`
  now expects the refusal. One new string in all 21 catalogs. (`36f2d5795`)
- **Spot click fills the parks** (#500): `uPOTAReference.POTAParksInComment` extracts valid park
  references from a spot comment (upper case, ordered, de-duplicated; a last word reaching the end
  of a full 32-character `FNotes` is dropped as possibly cut). `MainUnit.tSetExchWindSpotParks`
  fills the exchange from `uBandmap.TuneRadioToSpot`, only for a contest stating `csvParks`
  (asked via `ContestShowsSpecificValue` after `ContestClassFor`, since a class-less contest's
  `TContestBase` identity raises). The spot wins over call history. `Test_ParksInASpotComment`,
  `Test_OnlyPOTARecordsTheParksAStationIsIn`. (`4bcae0fa1`)
- **Log name carries the parks** (#503): new `TContestBase.LogNameDetail(aMyPark)` (base adds
  nothing, pinned by `Test_OnlyPOTAAddsADetailToItsLogName`); POTA returns every park, upper case,
  joined with `_`, e.g. `POTA 2026-12-22 US-3791_US-1880 NY4I.db`; a hunter keeps the plain name.
  `uLogNaming.ContestLogFileName` gains a five-argument overload that is now the one
  implementation; `uNewContest.SaveNewContest` names the log in one call. Numbering a taken name
  (#276) unchanged and tested. (`283a1d603`)
- **State row under the parks** (#501): in New Contest the "State you are in" row now stands
  directly under the chosen parks, beside the note asking for it, instead of below the park search
  and its matches; it takes no room while hidden. `uParkListFrame` gains `pnlRowSlot`;
  `uNewContestForm` adds `PutRowUnderParks`, `SyncRowSlot` and `ReleaseSlotRow`.

#### Received member number (`src/contestFactory/uContestCWOps.pas`, `uContestFOCMarathon.pas`, `uContestMarconiClubQP.pas`, `uContestBase.pas`, `src/domain/uLogMemberNumberMove.pas`, `src/ui/lcl/uEditQSOForm.pas`) — Issue #486

- **Edit QSO captions and Club member box**: the Ten Ten Number box is captioned Member number
  (from the catalog); a Club member check box (`rcvd_is_club_member`, schema 17) is loaded and saved
  before `CalculateQSOPoints`, because PCC scores it. Seven machine drafts corrected by hand.
  (`1fc6fba26`)
- **One field for the number**: CWT, Marconi Day and FOC Marathon put the received member number in
  `rcvd_member_no` (`ContestExchange.TenTenNum`) instead of QTH / Power / a byte-sized Age copy. No
  schema or protocol change. Cabrillo and ADIF byte-identical (diffed against a matrix baseline);
  ADIF import restores the number from `SRX_STRING`. One-time data step `uLogMemberNumberMove`
  moves it from `rcvd_qth`/`rcvd_power` after a verified backup, marked in `session_state` in the
  same transaction, never marking rows dirty, refusing to run if the backup fails. Mem # column for
  CWT, FOC Marathon and Ten-Ten (replaces FOC#). 0 and >65534 refused for CWT and Marconi; leading
  zeros not kept. A row from an older build on a multi-op net is not moved. (`bef96ef61`)
- **Contest matrix re-frozen** (all 216 records): the FOC import fixture rows moved
  power -> tenten in every record; CWOPS and FOC_MARATHON parse/import rows moved; CWOPS also picks
  up the 2026-12-17 CWT ADIF change (`b160a8cc3`) whose record had never been re-frozen. No
  Cabrillo QSO:/CONTEST: or ADIF record line moved. (`bf1628f3b`)
- **Contest-specific boxes stated per contest**: new `TContestBase.ContestSpecificValues` (the base
  raises; no default). Edit QSO's Contest Specific group shows only what the QSO's contest states
  (Member number: CWT, FOC Marathon, Marconi Day, Ten-Ten; Club member: PCC; Region: ARRL 10 Meter)
  and hides when none; save never reads a hidden box. Registry walk plus
  `contest-specific-stated.txt` fixture. (`82ebaf6d5`)

#### Contest rules (`src/contestFactory/uContestCroatian.pas`, `uContestUBACW.pas`, `uContestUBASSB.pas`, `uContestColoradoQP.pas`, `uContestVirginiaQP.pas` and others, `target/dom/`)

- **Croatian (9A) DX, 2026 rules**: DXCC and WAE countries are multipliers for every entrant per
  band and mode; 23:00-04:59 UTC QSOs gain 2 points for everyone; a 9A station is 10 (160/80/40) or
  6 (20/15/10) points to a European entrant too; 160-10 m CW/SSB only, others X-QSO. `croat.dom`
  county codes upper case. A real 145-QSO log went from 38827 to 65268, matching a separate count.
  CROATIAN matrix re-frozen. (`e3e89d6ef`)
- **UBA DX CW and SSB, 2027 rules**: Belgian sections are multipliers once per band, only from a
  Belgian station (XXX never); `UBACountry` compares case-insensitively so Mount Athos (`SV/a`) is
  EU, SY dropped; Russia and Belarus are X-QSO at 0 points; 80/40/20/15/10 m and the contest's own
  mode only; CW running on the last Saturday of February. Matrix re-frozen. Open: WAE areas still
  counted as countries. (`f54813c71`)
- **Colorado QSO Party, 2026 rules**: exchange is RST + county/state/province/DX (was a name);
  entry, default messages, ADIF, Cabrillo, log columns and New Contest prompts follow; 80-2 m
  CW/phone, others X-QSO; `colorado.dom` maps DC to Maryland and the county file is read first
  (CON, MIN). Self-spotting allowed with a 10-minute interval of our own. Matrix re-frozen. Open:
  Mobile/Portable bonus, #133. (`d202daaa2`)
- **Self-spotting**: Virginia, Minnesota, Ontario and Atlantic Canada QSO parties state their
  sponsors' current rule (allowed); 2027 Virginia rules saved. (`09c587940`)
- **Rules documents**: UBA DX 2027 and Colorado QSO Party 2026 text saved under
  `docs/ContestRules`. (`8458e2219`)
- **Zone-mode registry walk**: `Test_ZoneModeIsCQOrITUForEveryContest` checks that a CQ-zone
  multiplier goes with CQ zone mode and an ITU-zone multiplier with ITU zone mode, for every
  registered contest. None fails. (`fef2e9cef`)

#### CW and Digital (`src/trdos/LogCW.pas`, `LogSend.pas`, `logsubs1.pas`, `logsubs2.pas`, `src/uSettingsEffects.pas`, `src/uConfigValues.pas`, `src/ui/lcl/uDigitalForm.pas`) — Issues #487, #463

- **Saved CW settings reach the session** (#487): `Config.CWTone` and `Config.CWEnable` deleted;
  readers call `LogCW.CWToneNow` (the setting, or 0 while muted). Saved changes to CW ENABLE, CODE
  SPEED and STEREO PIN are pushed by `ApplySavedCWEnable` (through `SetCWState`),
  `ApplySavedCodeSpeed` (`SetSpeed`) and `SetStereoPinState`, from `TCwSettings` setters via
  `uSettingsEffects`, only on a change and after start-up loading. In-session changes (Alt-K, speed
  keys, CW SPEED SYNC, sidetone toggle) stay session values. CW SPEED SYNC refuses readings outside
  1..99 (`CwCodeSpeedIsUsable`). New `uTestCwSessionValues`. Open: the QTC column and WSJT-X
  broadcast port are still start-up copies. (`03dbdb964`)
- **Ctrl+= in Digital** (#463): `LastDigitalMessage`/`LastMessageForMode`; `EndCWCapture` files the
  capture under the active mode and the Digital send is bracketed by `BeginCWCapture`/`EndCWCapture`.
  `RepeatLastCWMessage` replays the mode's own text; the Digital window handles Ctrl+= itself.
  Not run against a real fldigi. (`e645a33a2`)

#### Radio control (`src/radioFactory/uFactoryRadioBase.pas`, `uRadioYaesuASCII.pas`, `uRadioYaesuFT891.pas`)

- **No trailing CR for Yaesu ASCII**: new read-only `SerialCommandTerminator` (default CR) and
  `SerialWireText`; `WriteNow` builds the wire text once and traces the bytes actually written.
  `TYaesuSerial` sets the terminator empty for all 13 Yaesu ASCII models (a lone CR drew `?;` and the
  radio discarded the next command inside its CAT TOT window). FT-891 connect prime is `IF;OI;ST;TX;`
  and it logs `EX0506`-`EX0508` (CAT RATE/TOT/RTS) once per link. Kenwood, Elecraft, Flex and Orion
  unchanged. New `uTestSerialTerminator`. Not yet run on a real radio. (`e9c9b70d6`)

#### Band map, cluster and special calls (`src/uSpots.pas`, `src/uTelnet.pas`, `src/trdos/logwind.pas`, `src/ui/lcl/uBandMapForm.pas`) — Issues #494, #495

- **Special calls**: an operator list of calls with optional notes; a matching spot is drawn on a
  colored field with a star in the band map and cluster window; added/removed by right-click or
  in Preferences (Call and Note boxes over a read-only list); a setting marks a contest's bonus
  stations while they still have a bonus. Also fixed: a Preferences setting changed and changed back
  was ignored (compared with the value read when the window was built). (`4b27326e0`)
- **Special calls, band map, cluster follow-ups**: note shown on hover and in the right-click menu;
  an empty band map says why; the cluster login call follows the cluster chosen in the list.
  (`dca31ba29`)
- **Dupe flag follows the open log** (#495): `UpdateSpotsMultiplierStatus` now sets each spot's
  dupe flag from `CallIsADupe` before every map build, so a spot saved in `bandmap.bin` under
  another log no longer carries a stale flag. Test `uTestSpotCommentMultiplier` updated to take its
  dupe from the log. (`980400b77`, `68a6fa5c8`)
- **CALL WINDOW SHOW ALL SPOTS implemented**: `ProcessDX`/`ProcessSHDX` store a dupe spot when the
  setting is on (never shared with the network); the band map, NEXTBANDMAP and counts already
  filter on the dupe flag. English help updated. (`08af845aa`)
- **NEXTBANDMAP after a double-click** (#494): `NoteBandMapTune` records a hand-tuned spot as the
  radio's remembered entry; the list key moves to `StepListKey`. (`aa8f96a7b`)

#### Window placement (`src/ui/lcl/uLCLFormHelpers.pas`, `src/uWindowSnap.pas`, `src/MainUnit.pas`) — Issues #492, #465, #483

- **One clamp helper**: `FitFormToWorkArea` is the one place a form is clamped (frame measured,
  on-monitor windows left alone, no top overhang, `CapWindowSizeToWorkArea` + `MakeFullyVisible`);
  called from `CentreOverMainWindow`, `TryRestoreFormBounds`, the band plan restore,
  `OpenTR4WWindow` and Edit QSO's `HandleShow`. (`b88ffc89d`)
- **1-pixel Function keys regression**: the frame is measured only from a visible form within a
  believable range (`FrameReadingIsBelievable`); a window that fits is only moved; a shrink has a
  floor; an implausible saved size (`SavedWindowSizeIsPlausible`) is ignored and repaired on the
  next save. GUI drivers `bench_win492.py`/`bench_win492b.py`. (`9a8677e59`)
- **Saved-layout check through the LCL**: `EnsureRectOnScreen` and `RectIsOnScreen` use
  `Screen.MonitorFromRect(R, mdNearest).WorkareaRect`; the user32 imports, the off-Windows stubs
  (which always answered "cannot validate") and `TTR4WMonitorInfo` are deleted. (`35d2fb1f7`)
- **Relocated-window flip-flop**: `uWindowSnap.RelocatedWindowSaveRect` decides whether the operator
  moved a relocated window; `BoundsMatch` moved into `uWindowSnap`; `TRelocInfo.PlacedRect`. Six new
  tests. (`e7d60d498`)

#### Log grid and Edit QSO (`src/ui/lcl/uLogGrid.pas`, `src/uEditQSO.pas`) — Issue #475

- **Newest QSO shown whole**: `TLogGrid.CreateWnd` scrolls to the newest row after creation; new
  `ApplyRowHeight` keeps following the end; new `uTestLogGridFollowsEnd`. (`1933bbfa0`)
- **Cocoa follow-up**: `CreateWnd` records that the view is following and `DoOnResize` re-measures
  (`VisualChange`) before scrolling, because the Cocoa client shrinks after creation. (`315ad9ae6`)
- **Every number box written on load** (#475): Number Rcvd, Age, Check, Zone, Prefecture and Ten
  Ten are written on every load of the reused form (new `EditQSOOptionalNumberText`), so an
  untouched save cannot copy the previous QSO's number. GUI case `edit-qso-475`.
  (`eb93bb780`, `49ccc1be8`)

#### Log store, backups and full disk (`src/uLogStore.pas`, `src/domain/uLogBackup.pas`, `uBackupCopier.pas`, `src/utils/uFileText.pas`, `utils_file.pas`, `src/uProgramMain.pas`) — Issues #311, #313, #504

- **Headless run on an unopenable log** (#313): `LogStoreFailureReason` keeps the cause; startup
  asks it right after opening the log, and every headless mode exits 2 naming the file and cause in
  `tr4w.log` and `tr4w-early.log`; an operator start with no callsign no longer adds a wrong "No
  callsign specified!!". `Run-Headless.ps1` prints the early-log lines of a failed run. New
  `Test-ExportLogWillNotOpen.ps1` (14 checks). (`76b40aea3`)
- **Partial report writes** (#313): `utils_file.LimitReportWritesForTests` simulates a short write;
  `uTestPostUnitReports` proves each of the seven reports keeps the earlier file. The score server's
  answer now goes through `OpenReportFile`/`CloseReportFile`. (`af7024cbc`)
- **Failed backup, one line** (#311): `TLogBackup.Failure` / `BackupFailureOfLogError` classify the
  cause (SQLITE_FULL, OS error, other); `ShowPeriodicBackupOutcome` shows
  `BackupCopyFailedText(folder, reason)`; the full report still goes to `tr4w.log`. (`3a79f2080`)
- **Settings on a full disk** (#311): `uFileText.WriteAllTextUTF8` writes `<file>.new` through the
  checked report file (`.partial`, every write checked, flushed, then put in place); a failure
  deletes the partial and keeps the OS's words. Narrowing ceiling 1117 -> 1116. (`e68ed5fe4`)
- **Settings-not-saved message** (#311): `SPrefsSettingsNotSaved` puts File, Folder and cause on
  separate lines; both refused-save paths use `SettingsNotSavedText`. Added to all 21 catalogs.
  GUI `input_ui.overflowing_lines` measures each line of a window's text against its control.
  (`e70fe7723`, `b3a74bc8e`)
- **Backup destination** (#311): a fourth verification check, "Backup destination can be written",
  using the shared `uBackupCopier.ProbeBackupFolder`; `TBackupCopier.Recheck` on every Preferences
  save with the folder unchanged; `FailingWith` lets `BackupDoneText` say the copy failed and will
  retry. Three new strings; Count-LiveWrites ceiling 32 -> 31. Agent note updated.
  (`88422099f`, `1f4a79bc2`)
- **Live log reconnect** (#311): after a write error `LogStoreTryRecoverWrites` reopens the file
  (`ReopenForWriting`, proven by `CheckWritable`) instead of probing the dead connection;
  `lrcUnavailable` when the log folder is gone ("Log unavailable"); the entry panel shows two
  measured short lines; Last Contest shows the full path, middle-shortened;
  `SetErrorMode(SEM_FAILCRITICALERRORS)` at startup on Windows; a WRL/Club Log worker stopped by
  its own failure is restarted by the next QSO. Four new strings. (`e55ec1374`)
- **Backup snapshot flushed** (#504): `TLogBackup.Run` flushes the verified `.new` snapshot
  (`FlushStaged` -> `FlushFileToStorage` -> `utils_file.FlushToStorage`) before publishing; a failed
  flush publishes nothing. `FlushToStorage` is the one flush (the copier's `FlushOrRaise` is gone).
  On macOS it tries `F_FULLFSYNC` then plain `fsync`, and logs once a session which ran.
  (`270380ff4`, `fba9140cc`)
- **macOS build fixes** (#311, #504): `LCLType` placed before `Windows` in `uProgramMain` for
  `IDYES`; one `uTestLatestContest.SetTestFileReadOnly` helper (FpChmod on Unix) replaces the
  `FileSetAttr` call that did nothing there; the stale language manifest committed. Bench queue item
  for the Mac flush run. (`e2b2c1f27`, `3823a87a5`)
- **Full-disk GUI case** (#311): `bench_full_disk.py` runs the log, exports, settings, backup and
  `tr4w.log` on a 96 MB virtual disk, fills it, tries each save, frees space and retries; the
  cleanup checks ownership of everything before changing anything. (`62d42393d`, `3347a105f`)
- **No exception dialog in unit tests** (#311): `InstallUnattendedExceptionHandler` assigns
  `Application.OnException` (a class method, nothing freed under it), so an event-handler exception
  is written and counted and fails the run with exit 1 instead of waiting on the LCL's box.
  (`24cc5dcda`, `794e2a69e`)

#### External loggers (`src/uWRLLogSwitch.pas`, `src/uExternalLoggerFactory.pas`)

- **WRL upload off on a log switch**: at start-up the opened log is compared with the last
  session's (`latestConfigFile`); if different and a WRL definition is active, every WRL definition
  is turned off and saved, and one message tells the operator to select this contest's logbook and
  Resync. First run adopts silently; headless export skips it; other providers untouched. New leaf
  `uWRLLogSwitch` (`WrlShouldTurnOff`). (`0872735d0`)

#### Preferences search (`src/uPrefsSearch.pas`, `src/ui/lcl/uPrefsForm.pas`)

- **One ranker**: `TPrefsSearchIndex` holds the one ranking with a real tie-break (all words in
  caption and command, more name words, shorter caption, folded caption, insertion order);
  `SearchFold` folds accents, Greek tonos, Cyrillic yo and punctuation. The overlay is a native
  panel with a string grid (caption plus tree path, no cap of 12). Related words split into seven
  translatable groups. Help added for six commands. `Test_EverySettingIsFoundByItsOwnWords` walks
  every setting; narrowing ceiling 1127 -> 1120. (`e07f4b60e`)

#### Settings, ini retirement and help (`src/uCabrilloHeader.pas`, `src/uSettingsConvert.pas`, `src/uRadioConfigApply.pas`, `tools/build_command_reference.py`)

- **Remaining tr4w.ini reads retired**: `uCabrilloHeader` no longer seeds from the ini;
  `uSettingsConvert.CarryExportHeaders` carries the ini's Cabrillo header sections once, only where
  the store's are empty. `Lint-IniUsage` allows only `uRadioConfigApply` and fails on an allow-list
  entry that excuses nothing. Narrowing ceiling 1128 -> 1127. (`a0e9073c1`)
- **Debug line dropped**: the 54 per-start "is csJSON -- Preferences owns it" lines in
  `ApplyRadioToSlot` are gone. (`538f19959`)
- **commands_help_*.ini removed**: the seven files are deleted from the tree and installer; help
  lives only in the `.po` catalogs; `ini2po.py` kept with small fixtures; dead
  `TR4W_COMM_HELP_FILENAME` removed. (`3cbe8bdb3`)
- **Reference pages regenerated**: "Historical help default" lines gone; 21 missing settings now
  have sections; contests 213 -> 216. (`f4468a5a9`)
- **First-run conversion error** (#449): the launch returns the system's error number and words;
  the operator is told whether the file is absent, antivirus stopped it (225/226) or the system
  refused it; `LaunchErrorText` fills in the program name for 193 and 216. (`cf91495ff`)
- **File viewer**: Edit > Copy file path (`SFileViewCopyPath`). (`772f1194d`)

#### Display and diagnostics (`src/ui/lcl/uMainForm.pas`, `src/utils/uPlatformFonts.pas`, `src/uLogStore.pas`) — Issue #482

- **Row-fit logging** (#482): `ReportMainRowFit` logs, after every layout, whether the
  possible-calls and warnings rows fit their text. Logging only. (`cf6f5405e`)
- **Private font dropped**: `LUCONSZ.TTF` (never shipped) and its install/uninstall code are gone;
  the entry fields use `uPlatformFonts.MonospaceFontName`. (`95e719fac`)
- **Exchange-id log line in English**: the `tr4w.log` line is English in every language; the
  on-screen report stays localized. (`c8b68e4de`)

#### macOS (`src/uProgramMain.pas`, `src/ui/lcl/uMacMenuBar.pas`, `src/trdos/logk1ea.pas`, `src/ComPortEnumerator.pas`) — Issues #497, #498

- **Quit through ExitProgram** (#498): Cmd-Q, the Quit menu item and any other end of the message
  loop run `ExitProgram`; a late crash record names the image base. (`462f1fe53`)
- **CW element deadline** (#497): a macOS element ends at a deadline counted from the line change.
  Windows and Linux unchanged. Not yet measured on a Mac. (`462f1fe53`)
- **Serial names**: the open list is as wide as its longest name, the radio editor box is wider,
  and a macOS port no longer repeats its own name. (`462f1fe53`)

#### Translations (`i18n/`, `tr4w/build/Refresh-Catalogues.ps1`)

- **Italian review**: `tr4w_it.po` takes 2390 reviewed entries (fuzzy 2397 -> 27), `help_it.po`
  all 536. Hard-coded English made translatable: three menu items, Verification Check names (now
  read through a name function at run time), and the `uLogStore` integrity, exchange-id and
  lock-state reports as whole resourcestrings. (`edaa99ca2`)
- **Catalog refresh only adds**: `Refresh-Catalogues.ps1` passes `--add-only`; `tr4w_laz.pot`
  drops three stale placeholder captions. (`b76850bae`)

#### Build, CI and docs (`.github/workflows/release.yml`, `.github/scripts/`, `tr4w/test/corpus/`)

- **Microsoft Defender scan** (#448): the Windows release build unpacks the installer and scans
  every program and DLL; one detection, an incomplete scan or a missing program fails the job; an
  EICAR self-test runs first. (`8577fe914`)
- **Corpus work logs moved**: the ADIF round trip and four other corpus scripts keep their work log
  in `build-out/headless-work` (one function in `corpus-lib.sh`), since exports now go in
  `exports/`. Windows CI limit raised to 90 minutes. (`41c0ab162`)
- **gitignore**: macOS Finder and filesystem metadata files. (`0472549ed`, `db70edfef`)
- **Guides and docs**: the operator guide describes the JTDX/JTAlert listener by what it does and
  fixes the call history section (`276f6a44c`, `7f2a5183f`); DTR keying on Linux and macOS
  documented with measured timing (`36a453e6b`, `d16af15c2`); new `AGENTS.md`, and every guide names
  the Raspberry Pi and Mac builds (`d2cdf3261`).
- **Contest matrix, POTA re-frozen**: the release run had 215 identical and 1 differing (POTA): every
  POTA record lost `MY_STATE` and nothing else, which is #400's rule (written only when the
  activation's state was stated or the parks settle it). (`180078c53`)
- **GUI harness**: `stage_main_build.py` stages any `--exe` as `tr4w_fpc.exe` (the name the guest
  launches) and takes the help catalogs from `i18n/help_*.po`, as the installer does -- a
  `target/tr4w.exe` run staged no `help/`, so every tooltip read empty and the `radio` case failed on
  the app's behalf. `bench_fldigi.py` writes `Digital.SelectedEngine`, the property's name since
  2026-12-13; with the old `Engine` key the `fldigi-rx` case built no engine at all.

### 5.1.23 (2026-12-18) - NY4I

Includes everything under 5.1.22, 5.1.21 and 5.1.20 below; none of the three is moved. 5.1.22's
catalogue fixes (both of them) only touched entries whose `msgstr` was empty, but `tr4w/res/tr4w_languages.res`
is a COMPILED resource built from the `.po` files by Windows-hosted `fpcres`
(`tr4w/build/Make-LanguageRes.ps1`) and committed to the tree; nothing on Linux or macOS can
regenerate it, only `tr4w/build/check-language-res.sh` can check it against
`tr4w_languages.res.inputs`'s recorded hashes. The committed `.res` was never rebuilt after either
5.1.22 fix, so the `v5.1.22` build failed `check-language-res` on Linux and both macOS runners
(Windows did not notice, because `LanguageResStamp.ps1`'s `Sync-Tr4wLanguageRes` regenerates its
own copy in-place at build time and never commits it back) -- and because that check is
`continue-on-error` by `release.yml`'s own documented design, a draft release for `v5.1.22` was
still created, carrying Linux/macOS artifacts built against the stale resource. Regenerated here
by running `Sync-Tr4wLanguageRes` against the `windows11-ci` runner's live checkout
(`actions-runner-v334`) and committing the result: the compiled `.res` came out byte-identical
(both fixes only touched empty/untranslated entries, so nothing the resource embeds actually
changed), so only `tr4w_languages.res.inputs` (the 21 recorded hashes) needed updating.
`check-language-res.sh` now reports current.

### 5.1.22 (2026-12-18) - NY4I

Includes everything under 5.1.21 and 5.1.20 below; both tags were built and failed, and neither is
moved. 5.1.21 fixed the missing-entry failure but left `Lint-LFMCatalogue`'s OTHER check still
over its ceiling: `tprefsform.lblmmttyhint.caption`'s English changed again in the same MMTTY
commit (`"...MMTTY.EXE or fldigi...the MMTTY window opens."` -> `"...MMTTY (Windows) or
fldigi...the Digital window opens."`), on top of an earlier rewording already carried as a `#|`
comment, pushing the reworded-caption count to 10 against `$REWORDED_CEILING = 9`. Fixed per
`docs/I18N_TOOLS.md`'s "A REWORDED caption" procedure: rewrote the `msgid` in place across all 21
catalogues (a one-off script using `pofile.read_po`/`write_po`, matched by the entry's `#:` ref,
verified against the exact old text first) -- safe here because every one of the 21 `msgstr`s was
still empty, so no translation was lost. `lfm_harvest.py --check` now reports exactly 9, matching
the ceiling.

### 5.1.21 (2026-12-18) - NY4I

Includes everything under 5.1.20 below; the `v5.1.20` tag was built and failed one lint
(`Lint-LFMCatalogue`: `tprefsform.lblmmttyheading.caption` "Digital interface", added by the
MMTTY remote-engine link commit below, had no entry in any of the 21 `.po` catalogues). Fixed with
the lint's own documented additive fix (`tools/i18n/lfm_harvest.py` + `po_merge.py --add-only`,
never `pas2po`); no release was ever created for `v5.1.20`, so it is not moved.

### 5.1.20 (2026-12-18) - NY4I

#### CW keying (`src/trdos/logk1ea.pas`, CW timing CSV) — Issue #487 open

- **Weight/Farnsworth read live**: `Config.Weight`/Farnsworth enable/speed now read `Settings.Cw`
  directly instead of a copy filled once at startup; the CW control codes that nudge them now
  change the setting itself, per NY4I's ruling. (`c6965eb07`)
- **CT Spacing**: new `Settings.Cw.CtSpacing` (Preferences > CW Settings > Speed and characters).
  The CPU/DTR keyer's word space is 7 dits unless set, giving WinKeyer's 6-dit CT spacing. Four
  ring pins moved U30->U40; new pins for the setting, its default and the command round trip.
  (`7f73457be`)
- **CW timing CSV**: `weight`, `farnsworth_wpm`, `ct_spacing`, `dit_dah_ratio` columns added across
  two commits, so a weighted element, a Farnsworth gap or a 6-dit word space can be read from the
  log without guessing the setting. (`c6965eb07`, `86212337e`)
- **Main window CW cell**: a keyer port that is configured but will not open now shows its CW line
  (DTR or RTS) greyed, instead of "CW: none". (`c6965eb07`)
- **Support zip**: files are read through `TFixedSizeFileStream`, which reports the size a file had
  when opened and never reads past it — fixes a corrupted zip entry when `tr4w.log` grows while
  Help > Send support files is zipping it. (`86212337e`)

#### Contests (`src/contestFactory/uContestCWT.pas`, `uContestBase.pas`, `uLogNaming.pas`, `uContestTimeLeft.pas`)

- **CWT ADIF**: new virtual `ADIFReceivedQTHFields` on `TContestBase`; CWT writes
  `APP_TR4W_CWOPS_MEMBER` for a member number or `STATE` for a US state/Canadian province instead of
  the QTH tag (ADIF's QTH is a city). Import reads the slot back from the last word of SRX_STRING
  when no QTH tag is present. `docs/ADIF_318_SPECIFICATION.md` added (converted from adif.org). Open:
  Age is a byte, so a CWT member number above 255 wraps on import (not fixed here). (`b160a8cc3`)
- **CWT totals grid label**: multiplier row reads "Calls", not "Prefixes" (scoring unchanged — the
  class already counted the worked call as the multiplier, just had no caption for it).
  (`b5d644ff8`)
- **Multi-session log naming**: new `TContestBase.LogNameSessionStart` (base answers False: one log
  per date). CWT and CW Open answer True, named for the session the log is for (the one running, one
  that began within the hour, else the next). `uLogNaming` gains a four-argument form;
  `uContestTimeLeft.TryNextSessionStart` reuses the time-left schedule parser. Fixes CWT's second
  same-day session being offered as "... 2.db". (`f41ad5138`)
- **Multi-clause time left** (issue #243): counts down to the earliest-ending period of a schedule
  with several timed clauses (CWT's four weekly one-hour sessions); one date-only clause still shows
  nothing. (`01298f681`)
- **Minitour row restored**: hidden in the `.lfm` and gated on a window handle since the 5.x rewrite.
  New `uMinitour` (pure arithmetic, tested); `ApplyMinitourSetting` places and sizes it; new
  MINITOUR DURATION setting (0 or 5..60). Issue #484 open (needs a real-window check; BENCH_QUEUE
  items added). (`01298f681`)
- **Display logging** (issues #482, #483 open): screen size, monitors, work areas and scaling logged
  at Info at startup and on layout change; every form's placement logged as shown, at Warn when
  outside its monitor's work area. Logging only, no behavior change. (`01298f681`)
- **Call history live reload**: USE CALL HISTORY FILE / CALL HISTORY FILENAME changes re-read the
  file immediately, no restart; after a download with the setting off, the program asks whether to
  turn it on. Per-contest `CallHistoryDownloadTurnsItOn` (Marconi-only) removed — every contest asks
  the same question now. New resourcestring added to all 21 catalogues (fuzzy, untranslated).
  (`01298f681`)
- **Band map**: right-click "Delete" item now reads "Delete selected spot (CALL)". (`d84440ea7`)
- **BENCH_QUEUE**: call-history-download item confirmed fixed in a real window by NY4I; removed.
  (`88933e151`)

#### Cabrillo — Issue #476

- END-OF-LOG: written with no trailing space, matching the Marconi team's reference (D7 wrote a
  space). Footer line only; the golden-master corpus compares QSO records only and neither sees nor
  pins this line. (`fd0873a81`)

#### Digital / MMTTY (new `uMmttyProtocol.pas`, `uMmttyLink.pas`)

- **MMTTY remote-engine link**: full RXM_/TXM_ message set, the 21716-byte shared block, the
  handshake state machine (TR4W answers MMTTY's registered window message for the first time), the
  `-h` launch argument. New setting DIGITAL MMTTY OWNS PTT PORT (default off). `TDigitalEngine`
  gains declared capabilities; `TMmttyEngine` states eight of them. `bench_mmtty` (receive-only
  probe) built, not run against a real MMTTY; eleven bench items added to BENCH_QUEUE. Open: marks/
  shift/baud, profiles, panel, TX delay, PTT timer and suspend are unit-tested with no UI yet; no
  sender for RXM_ENBSHARED. (`37db2d8d5`)
- **Foreign-MMTTY detection**: a Toolhelp snapshot (JwaTlHelp32, read-only) finds an MMTTY process
  TR4W did not start before launching its own; found, it reports the conflict (one Warn log line
  naming the pid, one operator message, Digital window status line) and leaves the foreign copy
  running rather than starting a second one. New `DigitalLaunchDecision` outcome
  `dlForeignMmttyRunning` (pure, pinned). Digital window's text-pane tooltip removed (sat over the
  text on every pointer-enter; status line already shows the same click help). Open: matching is by
  file name only. (`0c33991ae`)
- **MMTTY link logging**: handshake steps (TXM_THREAD/TXM_HANDLE/TXM_START), every TXM_PTTEVENT and
  RXM_PTT with its meaning, and the RXM_EXIT quit route, logged at INFO (DEBUG for a repeat or
  out-of-order message). No per-character logging; no behavior change. (`13a226762`)

#### Serial / process handling

- **Non-inheritable handles**: `TSerialPort.OpenOverlapped` now opens the port non-inheritable
  (FPC's `SerOpen` passed it inheritable); every `TProcess` launch now sets `InheritHandles := False`.
  Fixes Notepad++ (opened via "Open in text editor") holding a copy of TR4W's COM port handle after
  TR4W exits, refusing every later open ("error 5: Access is denied") until Notepad++ closes. Open:
  the Unix open path is unchanged (no FD_CLOEXEC yet, proposed for `OpenRaw`); ShellExecute launches
  not checked. (`24fcb1e40`)

#### Preferences / UI (`uSettingsModelBinding.pas`, `uEditingKeys.pas`)

- **Refused entry keeps the dialog open**: `SaveStore` now returns False after showing the message,
  so OK leaves Preferences open and focuses the first refused field
  (`TSettingBindings.FirstRefusedControl`). (`63b2e0041`)
- **Message boxes stay in front** (Windows only, justified in code): the activation raise now
  re-raises a visible native `#32770` dialog after bringing the main window up, since `ShowMessage`
  is not an LCL form and was not counted as modal. (`63b2e0041`)
- **Keyboard ownership**: new `uEditingKeys.FormClassOwnsTheKeyboard` — while Preferences or the
  radio editor has focus, no accelerator reaches the main window (fixes Enter in the Preferences
  search box sending CW's F1 message); operating windows keep theirs. (`63b2e0041`)
- **Radio list is a Preferences-search row** (issue #485): "poll", "keyer port", "DTR" and "RTS" now
  find Hardware > Radios, landing on the list with Edit... opening the radio editor. (`7f73457be`)

#### macOS (`build-unix.sh`, `uDigitalProgramLaunch.pas`, `uMainForm.pas`/`MainUnit.pas`, `tools/make_app_icon.py`)

- **Digital-program shutdown on quit**: a finalization-section backstop in `uDigitalProgramLaunch.pas`
  (same pattern as `uLogStore.pas`) guarantees fldigi/MMTTY are stopped regardless of quit path,
  because Cocoa's `-[NSApplication terminate:]` (ordinary Cmd-Q / "Quit TR4W") bypasses `ExitProgram`
  entirely; `OnQueryEndSession` wired too for the separate logout/shutdown AppleEvent path.
  (`b32db35ec`)
- **File > Exit hidden on macOS** (Apple HIG — "Quit TR4W" already lives in the application menu);
  Windows and Linux keep the row. (`b32db35ec`)
- Preferences no longer loses focus to the main window on app reactivation; New Contest dialog and
  Digital/MMTTY launch picked up earlier bundle-path-resolution and focus fixes
  (`uNewContest.pas`, `uPlatformProcess.pas`). (`b32db35ec`)
- `build-unix.sh` ad-hoc-signs the whole app bundle even without `TR4W_MAC_SIGN`, fixing
  `codesign --verify` failing ("code has no resources but signature indicates they must be present")
  on unsigned developer builds that previously only signed individual dylibs/frameworks.
  (`b32db35ec`)
- `tools/make_app_icon.py` rewritten to upscale the real `tr4w/res/tr4w.ico` (the only master found
  anywhere, confirmed by an exhaustive search) instead of a prior agent's invented redesign;
  `tr4w/res/icon/tr4w_*.png` regenerated and the script now writes directly to that tracked location.
  (`b32db35ec`)
- **Local dev install**: `stage_package` now calls `install_dev_bundle`, copying the finished bundle
  to a fixed `~/Applications/TR4W Dev.app` via `ditto` (named to avoid colliding with an installed
  `/Applications/TR4W.app`'s bundle identifier). Local builds only — skipped under `GITHUB_ACTIONS`
  or `TR4W_DEV_INSTALL=0`; never fails the stage; does not isolate settings/logs from an installed
  copy (documented in the function's own comment). (`33697e975`)
- **Root cause of "malformed method list atom" found and fixed**: FPC 3.2.2 on arm64 targets macOS
  11.0 by default (`clang -target arm64-apple-macosx11.0.0`) unless told otherwise, and the
  Objective-C method lists it emits for that target are what the linker rejects — not the linker
  choice or toolchain selection, both investigated and ruled out first (`673c49aac`, corrected in
  `bad77028d`). `fpc_darwin_link_flags` now passes `-WM10.15`; the LCL must be built with the same
  flag (an fpcupdeluxe LCL already is). `docs/CI_RUNNER_SETUP.md` rewritten from the measured grid.
  Issue #488 open (a newer FPC/Lazarus may remove the need). (`673c49aac`, `bad77028d`)

#### Build / CI (`.github/workflows/release.yml`)

- **Per-platform dispatch**: new `platforms` workflow_dispatch input (all/windows/linux/pi/macos/
  macos-arm/macos-intel); a new `plan` job reads the version from `Version.pas` and decides which
  platform jobs run, so a platform job no longer needs the Windows build to have run (a *failed*
  Windows build still stops the Unix builds). A tag push ignores the input and builds everything; a
  dispatch still creates no release. (`95f53bafc`)

#### Cross-platform tooling (`.claude/hooks/`, `tr4w/test/corpus/`)

- **Hooks ported to pure Python**: python/python3 selection is now OS-gated (`$OS=Windows_NT`) in
  every `.claude/settings.json` hook command; the PostToolUse Pascal-style-feedback hook (previously
  shelling out to PowerShell, a no-op off Windows) is replaced by one pure-Python implementation
  (`pascal_source.py`, `lint_pascal_beginend.py`, `lint_pchar_ansi.py`, `pascal-lint-hook.py`) run
  the same way on every platform; `pascal-lint-hook.ps1` deleted. (`f07bf59b2`)
- **Headless /EXPORT exit code**: `EnsureCountryFile` now writes a guarded stderr line and every
  headless-job call site `Halt(2)`s when `tSilentExport` is set and the country file can't load,
  instead of silently halting with exit 0 — matching the `/IMPORTLOG`/`/RESCORE` convention. Verified
  with a real subprocess run against a bundle missing cty.dat (exit 2) and an unmodified bundle
  (exit 0, unchanged artifacts). (`f07bf59b2`)
- **Golden-master corpus runs on macOS**: `app-exe.sh`, `corpus-lib.sh`, `export-d12-corpus.sh`,
  `run-golden-diff.sh` resolve the app exe, the Python interpreter and `cygpath` (or its absence) by
  OS instead of assuming Windows; Windows branches unchanged (confirmed by diff). First macOS run:
  12 passed, 0 failed, 14 known-divergence (all pre-existing, pinned), adifmt validation passed, no
  new divergence. Linux arm untested — issue #489. (`f07bf59b2`)

#### Repository hygiene

- `.gitignore`: agent worktrees (`.worktrees/`, `.worktree-backups/`), `agent-session.jsonl` (carries
  account/org ids), a planning tool's scratch state (`craft.json`, `feed.json`, `usage.json`,
  `inbox/`, `capture/`, `investigation.cany/`), `__pycache__/`, `*.db-shm`/`*.db-wal` — none were
  tracked (`git ls-files -ci --exclude-standard` checked). (`c89947471`)
- **Claude-Session trailer stripper installed in every clone**: `.githooks/commit-msg` already
  strips the trailer (this repo is public), but `core.hooksPath` is per-clone config; a tracked
  `SessionStart` hook in `.claude/settings.json` now sets it when unset (never overrides an existing
  value). `.claude/hooks/test-commit-msg-hook.py` added (run by hand, not yet wired into
  `Run-Lints.ps1`). Measured gap: the Mac Studio clone had no `hooksPath` set, so `f07bf59b2` and
  `b32db35ec` both went out carrying the trailer; those 18 pre-existing trailers on `main` stay — the
  `protect-main` ruleset rejects the history rewrite that would remove them. (`14e3c919e`)
- `tools/README.md` added: index of 70+ scripts and fixture directories, grouped by category (radio/
  CAT probes, contest rules and scoring, i18n, Pascal formatting/linting, FMX->LCL port tooling,
  build/toolchain, release packaging, GUI test harness, mock servers, test fixtures). Flags
  `tools/output.pas` as apparently stray and `format_begin_end.py` as an unreferenced, superseded
  early draft, without acting on either. (`8d262c357`)
- Stale "fldigi: research stage, nothing built" documentation (`CLAUDE.md`,
  `.claude/agents/fldigi.md`, `.claude/agents/integrations.md`) and three stale code comments
  (`uFldigiXmlRpc.pas`, `uDigitalProgramLaunch.pas`, `tr4wserial.pas`) corrected to the real
  built-but-never-run-on-a-real-fldigi status, including a verified citation for `fldigi.terminate`
  (`xmlrpc.cxx:4202`, fldigi 4.2.13). `docs/PLATFORM_CLOCK_ABSTRACTION.md` corrected: the CW-timing
  measurement half is built (`uHPTimer.pas`, the CW TIMING LOG feature); only the delay half
  (`HPSleepMicroseconds`) is still open. `docs/RBN_SELF_SPOT_ALERT_IDEA.md` added (design
  exploration, not scheduled). (`5222718ec`)

### 5.1.19 (2026-12-16) - NY4I

Includes everything under 5.1.18 below; the `v5.1.18` tag was built and left as a draft release, never published, and is not moved.

- **Test fix (`uTestLogBinaryFile`):** `TestSameBytesComparesBytesNotText` wrote `sReserved[31]`, past the end of `string[29]` (the club-member flag took a byte in 5.1.18), into the record's tail padding. aarch64 places that padding differently, so the macOS (aarch64) and Raspberry Pi gates each failed 1 of about 721,000 tests in the 5.1.18 run, while Windows and x86 passed. It now writes `sReserved[29]`. No product code changed. Commit `66feb5850`.

### 5.1.18 (2026-12-16) - NY4I

Covers everything since the 5.1.17 tag. The 5.1.17 section below is repeated in RELEASE_NOTES.md,
because 5.1.16 is the last release marked Latest.

#### Upgrading: log schema 17 and multi-op protocol 9 (`uLogSchema`, `uLogDatabase`, `uLogRepository`, `uQsoColumns`, `uNetHello`, `uServerWireStore`, `uADIF`, `VC`)

- Log schema **16** (ARRL 10 /MM region, `qso.region`) and **17** (`qso.rcvd_is_club_member`).
  5.1.16 refuses a log upgraded here. `docs/LOG_SCHEMA.md` is current.
- Multi-op protocol **8** (region on the wire) then **9** (`rcvd_is_club_member`): 93 wire columns;
  `NET_PROTOCOL_VERSION` 9; `uServerWireStore` 4. `test/wire/columns.json` and `golden_vectors.json`
  regenerated with `make_vectors.py`; `tools/netprobe` speaks 9. **TR4WServerPy (separate repo) is
  still on protocol 7 and needs protocol 9 and two trailing numeric columns.**
- `ContestExchange.RcvdIsClubMember: Boolean` takes a byte of `sReserved` (string[30] to [29]); the
  record stays 376 bytes, field offset 343. ADIF tag `APP_TR4W_RCVD_IS_CLUB_MEMBER`.

#### CW keying on a polled CAT port (`uSerialPort`, issue 427)

- **Cause:** the port was a synchronous Windows handle, which runs one operation at a time. The
  radio thread's pending 10 ms read made the keyer's `EscapeCommFunction` (DTR/RTS) on the same handle
  wait for the read to time out. Measured on a K4 on COM5 (CAT and Keyer DTR = CW on one port, polling
  at 10 ms, 28 WPM): DTR call 3.7 to 6.5 ms mean, up to 20 ms; key-down and key-up error 4 to 6 ms mean.
- **Fix:** on Windows `TSerialPort.OpenRaw` opens the device `FILE_FLAG_OVERLAPPED`; `ReadBytes` and
  `WriteBytes` go through `WinReadTimeout` / `WinWrite` (overlapped calls that wait on their own event),
  one lock per direction so `Close` waits for an operation in flight. Other platforms keep `SerOpen`,
  `SerReadTimeout` and `SerWrite`. `tr4wserial` stays a verbatim FPC copy.
- **After:** DTR call 0.18 to 0.21 ms, error about 0.5 ms mean, equal to a keyer alone on the port.
  IC-9700 on COM7: DTR call 0.2 ms, error 0.5 ms; CAT polls and parses on both.
- **Not `SyncObjs.TEvent`:** its `Handle` is a pointer to the RTL's own record, not a Windows handle;
  with it every write failed ("Short write"). The event is a plain `CreateEvent`.
- The Win32 platform baseline rises: `serial.CommAPI` 4 to 6 (`GetCommTimeouts` / `SetCommTimeouts`,
  which `tr4wserial` cannot set without its own synchronous read) and `thread.Event` 17 to 18.
- No unit test (an overlapped serial port needs hardware); `docs/BENCH_QUEUE.md` lists the FT-857D, a
  WinKeyer, Kenwood, Yaesu and HamLib radios and an unplug test.
- Earlier in the cycle: the CPU keyer follows the program's speed and opens its port low
  (`LogK1EA`); `CW TIMING LOG` writes one `cwtiming-<UTC>.csv` per run (`uCWTimingLog`).

#### RTTY and the digital interface (`uContestBase`, `uContestARRLRTTYRoundup`, `uContestBARTG*`, `uContestURCDXRTTY`, `uContestWRT`, `uContestCQWWRTTY`, `uContestKansasQP`, `uContestRusWWDigi`; issue 460, 464)

- New `DigitalSubmodeIsRTTY(aExtMode)`: RTTY, reversed RTTY and a data mode with no submode
  (`RTTY_UNRECORDED_SUBMODE = [eNoMode]`, which was always RTTY here). `eData` is for FT8 and the like.
  Used by Roundup, BARTG RTTY and Sprint, URC DX RTTY, WRT, CQ WW RTTY, Kansas QP and Rus WW Digi.
  `DigitalSubmodeAllowed` is unchanged (QSO parties still accept `eData*`).
- `CabrilloModeCreditedRTTYAsRY` and a `CabrilloModeString` override write **RY** in Roundup, both BARTG
  contests and URC DX RTTY (sponsor samples at `docs/ContestRules/URC/rules.md:137-138`).
- ARRL RTTY Roundup: `UsesBand` 80/40/20/15/10 m, `UsesMode` Digital plus the predicate; CW, phone and
  FT8 QSOs are X-QSOs. 'ARRL-RTTY' left the two states-its-rules ratchet lists.
- Digital messages: engine seam, DIGITAL bank and settings, fldigi client and engine, contest-aware
  RTTY defaults (Enter in Digital uses them), N1MM-style shapes with the exchange doubled and no DE; the
  Digital window (tokenizer, native window, click glue, boxed received exchange, program colours), and
  `Digital.SelectedEngine`. A digital message no longer goes to the CW-by-CAT keyer.
- Not done: **issue 479** (live RTTY via AFSK in DATA-U/USB logs as eData/Phone; on hold). The shared
  engine's 30-minute off-time boundary and the 24-of-30-hour cap have no seam.

#### New contests (`uContestBARTGRTTY`, `uContestBARTGSprint`)

- BARTG HF RTTY and the BARTG January Sprint, added by string id (WA7BNM 309 and 230); HF time keyed
  live and required on receive. Matrix records frozen.

#### Contest rulings from the received-QTH audit (issue 467)

- **CWT** (`uContestCWOps`): own `ParseReceivedExchange` with `CWTDXPrefix`, `IsCWTLocation`,
  `IsCWTMemberNumber`. Member number or name plus location (US state, DC, AK, HI, Canadian province or
  territory, or the call's own CTY id); a DX name-only entry logs the call's prefix; member number plus
  location, a bad location, a third word and a W/VE/KH6/KL name-only entry are refused. Two possible
  locations read name first (`AL MA` is AL in MA). Three new resourcestrings in 21 catalogues. The
  general `ResolveExchangeAmbiguity` design is **issue 480** (log it anyway, X-QSO until resolved).
- **PCC** (`uContestPCC`, `uDomesticKey`): the club member's mark is the new flag; cut numbers (`5NN`,
  `TT7`) via `CWCutNumberDigits` / `CWNumbersAsDigits` (one copy of the T/O, A, U, E, N table, also used
  by `LookForCutNumbers`); a cut serial with the mark glued on (`TT7M`) is refused. A separate `/M` word
  is not supported: `LookForOnDeckCall` takes any word starting with `/` first, in every contest.
  Not done: the Edit QSO checkbox and a grid column (the grid still appends M to the number cell).
- **Gagarin Cup** (`uContestGagarinCup`, `uMults`, `logdupe`, `logsubs2`, `postunit`): new
  `TContestBase.MultiplierWeight` / `ContestMultiplierWeight`; CG (R3HP) and CV (U4MIR) weigh 2;
  `ParseReceivedExchange` refuses CG from another call and CV from another call; portable R3HP/P is
  refused; the ITU zone check uses 90, not 75. Measured: R3HP CG, UK3EDE zone 23 and U4MIR CV on
  10 m CW score 60. Not done: totals row still says "Prefixes"; the remaining-multipliers window has no
  weighted count.
- **DARC 10 M**: counts the domestic countries for every entrant (`cfCountsDomesticCountries`), as the
  sponsor's line 26 says. **WAG, DARC Christmas, Arktika Spring** (same cut-number fix), **LABRE**,
  **New England QP** (CTCAP/CTGBR counties), **Virginia QP** (`TypedLocationWord`: a prefix or state typed
  for a DX call is refused; the engine replaces a DX call's typed word with its country id, so the old
  `QTHString = 'DX'` test could never be true; the same blind spot in the state-party base is
  **issue 481**), **ARRL DX** (power word), **RDAC** (`rda.dom`, the award's list), **TOEC** (inactive),
  **Kansas QP** and **Rus WW Digi** follow their sponsors' texts. Tests: `uTestReceivedWordRulings`,
  `uTestGagarinCup`, `uTestPCCClubMember`, `uTestContestCWOps`, `uTestDARCExchange`,
  `uTestRDAExchange`.
- Matrix: 14 records re-frozen (see the commit `e0a8e6334`).

#### Other contest work since 5.1.17

- ARRL 10 Meter: a /MM station sends its ITU region and the region is a multiplier; the region has its
  own Edit QSO 'Contest Specific' frame and a REG grid column; ADIF import; Prefix no longer holds R3;
  'Regions' on the totals row (`uContestARRL10`, schema 16).
- Distance contests on one sphere with the centre of the square: WW Digi points by the sponsor's rule
  (4-character squares), a WSJT-X QSO with no grid is ZZ00 and imported grids score; Stew Perry power
  factor on the final score; Tesla (the sponsor's 3600-4800 km tier is a typo for 3601-4800); European
  VHF by the IARU Region 1 rule (truncated km + 1, the dead European distance routine removed);
  Makrothen by its rules (6378.16 km, rounded down, CQ word MAK).
- Croatian DX: ITU zones, a 9A call starts with a blank exchange and offers no zone need.
- Marconi Day Cabrillo 3.0 fixed columns, `CATEGORY-TRANSMITTER: ONE`, a blank EMAIL makes the export
  wait; `docs` has the knowledge-transfer document for D7.
- Every contest states its log grid columns and its category mode; the base has no answer
  . A WRT state check uses `naqp.dom` and counts no multiplier.
- A test that every contest with a QTH refuses an invalid one (`uTestInvalidQTHRefused`), and an audit
  CSV and summary (`docs/CONTEST_QTH_REFUSAL_AUDIT.md`, regenerate rather than edit).

#### Cabrillo, ADIF, callsigns (`uADIF`)

- A header tag with no value is not written; every written grid is in capitals (Cabrillo
  `GRID-LOCATOR`, ADIF `GRIDSQUARE` and `MY_GRIDSQUARE`, the scoreboard `<grid6>`).
- RI1F and RI1AN calls are no longer folded into Russia. R1FJ still resolves to Russia (the cty.dat alias list lacks it).

#### Usability, network and tooling

- Help > Send support files: zips the log, settings, CW timing files and a safe copy of the database,
  and opens an email that gives the zip's complete path.
- A modal dialog is capped to the work area and slid fully on screen (issue 465). **Issue 483**: the
  export dialogs still open off-screen on one laptop. **Issue 482**: header fonts and clipped rows.
- Preferences: radios, station profiles and the cluster server list are sorted. **Issue 485**: the
  Preferences search does not find the radio editor's settings (Poll this radio, poll rate, keyer port).
- A K4 network link drops after 5 s of silence; a pulled TCI cable is noticed in about 10 s (issue 455).
- Program messages: import from an earlier contest log (issue 461, part 1).
- The SCP strip loses its default sunken frame; the Digital window wraps at the pane width.
- Swedish catalogue merged from the translator's file (SM6FPC): 2,245 entries taken, 41 kept machine
  text where he left English fuzzy, 20 not taken (lost accelerators, line breaks, two pasted-over
  strings); `TC_TRANSLATION_AUTHOR` credits him. New contest messages are fuzzy in all 21 catalogues.
- Matrix: BARTG-RTTY and BARTG-SPRINT frozen; 13 records re-frozen; FISTS, QCWA, QCWA_GOLDEN, WWDIGI
  re-frozen with their causes; `docs/BENCH_QUEUE.md` gains the serial-port items.

#### Known and open

- A PrefsLayout unit check failed 55 assertions once in a full build and did not repeat; cause not found.
- The Gagarin totals row and weighted remaining-multipliers window; the PCC Edit QSO checkbox and grid
  column; issues 479, 480, 481, 482, 483, 484 (minitour), 485.

### 5.1.17 (2026-12-11) - NY4I

#### Marconi Day and club member numbers (`uContestMarconiClubQP`, `uQsoMyFacts`, `uLogSchema`, `uLogRepository`, `uContestBase`)

- New `TContestMarconiClubQP` (MCD-QSO-PARTY): `[RST] MCnnn`, the member number carried in
  `QTHString`, member list as the call history source, `GetPrefixColumnHeading` ('Mem #').
- Log schema **15**: `qso.my_member_no` (not on the wire; network protocol stays 7). 5.1.16 refuses
  an upgraded log. `SaveWireRow` stamps this station's number on received rows.
- `sfMemberNo` / `MY MEMBER NO`; sent and stored only when stated for the contest
  (`SessionMemberNoSent`). PCC and Arktika Spring use it; ADIF `MY_SIG` for PCC/ARKTIKA/MARCONICLUB.

#### ARRL 10 (`uContestARRL10`, `logedit`)

- `ParseReceivedExchange` override refuses a number for a domestic (W/VE/XE) station, except /MM, /AM
  and VE0 (`TC_IMPROPERDOMESITCQTH`). 21 parse lines for W1AW in the frozen matrix record change.
- `SetDXQTHAndPrefix` clears `RData.DXQTH` / `Prefix` first, so a refused entry leaves no phantom mult.

#### Enter and CW (`MainUnit`, `LogSend`, `logstuff`, `uCallsigns`)

- `ExchangePrefilledFor`, `ReplacedStalePrefill`, `ExchangePrefillIsStale` (blank prefill counts as
  stale): a corrected call refills in CQ and S&P (issue 451 groundwork).
- `~` gated like `%`; new shared `NameOnAirFor`: no name, no greeting.
- `TCallsignsList.ExchangeOf`: an own-stated entry whose text is empty falls back to the call
  history exchange. Reverses the pinned "empty logged exchange wins" rule in `uTestLiveDataSwap`.

#### Settings and tests

- `uFileText.WriteAllTextUTF8` refuses a read-only target; `uProgramMain.OfferToMakeSettingsWritable`.
- GUI test: simulated K4 (`k4_sim.py`), Enter-behaviour and ARRL 10 cases, `docs/ENTER_BEHAVIOUR_MAP.md`.
- Matrix: `MCD-QSO-PARTY.matrix` frozen; `ARRL-10.matrix` re-frozen.

### 5.1.16 (2026-12-09) - NY4I

#### First-run conversion (`uLegacyIniLocations`, `uFirstRunConvert`, `uSetupWizardForm`, `uLegacyIniPrompt`, `uProgramMain`) - Issues #440, #442, #447

- New `uLegacyIniLocations` (candidate 4.x folders, picker start folder); `LegacyConversionArguments`
  reused for a picked file. Dialog answer is `integer` (`TModalResult` is not visible in that unit).
- `TRadioConfigStore.SeedFromLegacyIni` now runs at start-up before the ini-removal prompt (#443),
  not only when Preferences opens with no tr4w.json. `uLegacyIniPrompt` fails closed.
- The wizard logs its report one line per entry (`StringReplace` on `sLineBreak`).

#### Radio validation (`uRadioConnectionCheck`, `uRadioRegistry.RegisteredSerialFrame`, `uRadioEditForm`) - Issues #437, #440

- `uRadioConnectionCheck` validates a library radio against the registry; start-up names a bad
  radio and Preferences refuses to save while one is present.

#### Serial ports (`uSerialPort`, `uSerialDiagnosis`, `uPortHolder`, `logk1ea`) - Issues #434, #435, #438, #439, #446

- Windows open errors carry the Win32 number and text; `PortHolderDescription` (main thread only,
  open ports only) names the holder; `RotatorHoldingSerialPort`. Stop-bits error removed.
- `CWKeyingLine` / `KeyerLinesText` log the keying line (RTS wins if both); `SetDTR`/`SetRTS` are
  virtual; TRACE logs line changes. `FCWSpeedUnsupportedReported` makes the unsupported-speed
  warning once per link (`FirstCWSpeedUnsupportedThisLink`).

#### `.cfg` load (`LogCfg`, `uMessageImport`, `uFunctionKeys`, `uAltP`, `uLogStore`) - Issues #444, #445

- D7 function-key memory lines (`CQ/EX CW MEMORY Fn=`, CONTROLFn, ALTFn, CAPTION) are not settings;
  they raise one summary notice (`TakeConfigLoadNotice`) instead of a modal per line.
- Memory arrays are guarded by `FunctionKeyMemorySlot`; caption reads use guarded getters. The
  access violation's root cause is unproven (guard plus one out-of-range caption read fixed).

#### Catalogues and CI (`i18n/*.po`, `publish-latest.yml`)

- 17 new strings drafted (fuzzy) in all catalogues; corrected ko/ja/it/el/mn/ro Settings, Tools and
  Radio captions; `tr4w_languages.res` rebuilt.
- `publish-latest.yml` triggers on `released`, so promoting a pre-release publishes `latest.json`.

### 5.1.15 (2026-12-08) - NY4I

#### CW method cell (`uStateBridge`, `uCWKeyerBase`, `logradio`, `uKeyerState`) - Issue #429

- `TCWKeyer` gained virtual `MethodLabel` and `CanKeyNow`; `ApplyKeyer` shows WK%d v%d, DTR, RTS, CAT
  or `SCWMethodNone`. `CWKeyingLine` (cklNone/cklDTR/cklRTS) is shared with `DriveCWLine` and
  `CPUKeyerCannotKeyReason`. Re-evaluated on radio, keyer, SO2R and YCCC changes.
- CAT and CPU keyer may share one serial port (#427); CAT PTT is never raised in CW; keypad plays
  the Ctrl bank memories.

#### Program messages (`uLogRepository`, `uMessageImport`, `uImportMessagesForm`, `uProgramMessageForm`) - Issues #429, #432

- **Bytes 128 and up survive the log**: `SaveMessage` bound with `AsString` went through UTF-8 and
  wrote U+FFFD. `MessageBytesAsText` / `MessageTextAsBytes` write one char per byte; no schema change.
- **CFG import**: `CollectMessageImport` builds a plan from the whole file first, `ApplyMessageImport`
  writes only ticked rows through `ApplyAcceptedMessageEdit` (the Alt-P route, `edited=1`). "Other
  messages" are taken by whitelist from `TMessageTemplateSettings` with a pin test. 255-byte limit via
  `MessageEditFits`. Preview is a `TStringGrid` with a checkbox column, Cancel default.

#### Rotators (`uRotatorControl`, `uPstRotatorUdp`, `uRadioConfigStore`, `uctydat`)

- Antennas library, band-keyed rotators, selector in the rotator window, PSTRotator `AZ?` readback;
  `GetNumber` on the standard call for portable heading.

#### Radio (`uIndyLink`, radio send path) - Issue #425 (stages 1-3)

- Radio writes moved off the UI thread; in-flight connect aborted on exit.

#### macOS (`uFactoryRadioBase`)

- `QueueWrite` compares thread ids as `PtrUInt`; `GetCurrentThreadId` is a LongInt and `MainThreadID` a TThreadID on macOS.

#### Languages (`i18n`)

- 28 new `SImport*` strings, `SCWMethodNone`, antenna and rotator strings in all 21 catalogues;
  six wrong entries corrected (sv/ko/uk/ru/zh_CN/fi).

### 5.1.13 (2026-12-05) - NY4I

#### Raspberry Pi (`uGtkStyleRefresh`, `uOpenSSLLoader`, `uLatestContest`, `uLogRestore`)

- Builds with FPC 3.2.3 and Lazarus 4.8 on aarch64: OpenSSL loader API, comparer parameter
  modifiers, a qualified `TCloseAction`.
- gtk2: `ReleaseAllStyles` when a cached LCL style no longer matches its widget (stale `PGtkStyle`,
  access violation in `gdk_gc_get_values`). A workaround for an LCL defect.
- `uPrefsForm.lfm`: `Font.Height` on the four coloured DX Cluster labels.

#### Network links (`uIndyLink`) - Issue #425 (first part)

- `IndyLinkIsOpen` is False until the connect has finished. Indy sets `Opened` before connecting, so
  a write blocked until the connect timeout (Linux) or failed with 10057 (Windows).

#### DX cluster, band map, rotator (`uClusterTokens`, `uTelnetForm`, `uRotatorControl`) - Issues #404, #405

- Commands menu shows filled-in `{TOKEN}` values; a known token with no value blocks the send.
- Only `cluster_commands.txt.sample` ships.
- Beam-order outline follows the reported, then commanded, heading; a preset is replaceable.

#### Main window and installer - Issues #243, #422

- Contest time left field; minimise and restore of all windows; Open Log foreground permission.
- The installer carries the libtailcat licence notices.

#### Build and CI (`release.yml`, `latest_release_json.py`)

- New `build-pi` job on a Raspberry Pi runner (label `raspi-ci`); the download page lists Intel Mac
  and Raspberry Pi.
- Contest matrix re-frozen; `expected-noncompliant-matrix.txt` added.

### 5.1.12 (2026-12-04) - NY4I

#### Contests (`uContestSACCW`, `uContestSACSSB`, `uContestBase`, `logstuff`)

- SAC overrides `CreditsWorkedStation` (False for UA, UA2, UA9, EU). The `ParseReceivedExchange`
  override and the `AbandonEntry` session service are removed.
- `SNewContestStateProvinceLabel`; new text for `SNewContestBoxInNorthAmerica`.

#### macOS (`uLCLFormHelpers`, `uAppPaths`)

- `TCocoaGridRefill`: Cocoa hides a grid's bar despite `ssVertical`; refill on `LM_SIZE`.
- The program folder is made absolute at startup (relative `ParamStr(0)`).

#### Build and CI (`build-unix.sh`, `release.yml`)

- The unit tests run on macOS without `DISPLAY`; both Mac jobs gate on the `unit tests` stage.

### 5.1.11 (2026-12-04) - NY4I

#### Rotator (`uRotatorForm`, `uRotatorControl`, `rotatorFactory`)

- **Rotator window**: designed form, proportional scaling with a minimum size.
- **Readback and stop** per driver where a source defines them; DCU-1 stops only, Orion and PstRotator
  have neither. See `docs/ROTATOR_BENCH_STATUS.md`.
- **RT-21 TCP**: a missed heading reply is retried twice on the same connection, late bytes discarded.
  This includes the check made before a turn.

#### Radio (`radioFactory`, `uRadioState`, `uTXInhibitView`) -- Issue #412

- `TRadioState.TXInhibited` drives INH while idle. K3/KX3 TX TEST is read from `IC;`, byte-exact.
- `IF$;` removed from the Elecraft serial init; a networked K4 asks `TS;` on connect only.

#### Needs and prompts (`logedit`, `uContestBase`, `uContestARRL10`)

- `SpreadAllBandsNeed` expands an AllBands-only need for both needs strips.
- `SNewContestBoxInNorthAmerica` for ARRL 10.

#### Configuration and dialogs

- `DuplicateRadio` / `DuplicateKeyer` give new ids; shared ids are repaired on load (`uDefinitionId`).
- `MayCloseWithChanges` (`uLCLFormHelpers`) guards editors and Preferences; the Setup Wizard asks
  before discarding.

#### Platforms (`ComPortEnumerator`, `uSerialPort`, `uStartupArgs`, build scripts) -- Issue #423

- Named serial ports off Windows.
- `IsSwitchArgument` no longer treats an absolute Unix path as a switch.
- The Linux tarball and AppImage ship the pinned HamLib (`build-hamlib.sh`).

### 5.1.10 (2026-12-03) - NY4I

#### Correcting logged contacts (`uContestValues`, `uContestValuesForm`, `uCommonValuesForm`, `uLogStore`) -- Issues #241, #401, #418

- **One engine for several values**: one verified backup, one transaction, an old-value filter, Operator on this station's own rows.
- **Two windows over it**: This Contest's Values, and View / Edit Log > Change Common Values. `uCorrectStationFactsDialog` is deleted.
- **Station facts**: every command name of a fact is recorded together.

#### Exports (`uADIF`, `logstuff`) -- Issue #397

- `CNTY` / `MY_CNTY` are `ST,County`, each word capitalized; a `STATE` invalid for its DXCC is not written as one.
- General QSO reads the exchange by each word's shape; QSL AND LOG looks the call up before parsing.
- A multi-park POTA activation shows and exports every park.

#### RT-21 (`rotatorFactory/uRT21*`)

- Discovery, one-client handling, a notice for a turn not sent, turn logging.

#### Multi-op -- Issue #407

- Protocol 7: a QSO or edit is marked sent only when the server confirms it.

#### Other -- Issues #391, #392, #396, #403, #404, #412, #413

- How do I window and plain-question Preferences search; per-contest INITIAL EXCHANGE SOURCE; keyring time limits;
  band map stepping; cluster commands file; Elecraft BN loop; main window clock; Intel Mac build; .TRW import checks.

### 5.1.9 (2026-11-28) - NY4I

#### Log grid scrolling (`uLogGrid`)

- **`TLogGrid.Paint` erased the partly visible row**: it filled below the last whole row that fits even with
  more records below, and `TCustomGrid.ScrollBy`'s blit carried the blank up the grid. It fills only below
  `CellRect(0, RowCount - 1).Bottom` now. Reproduced and retested on the Windows test VM; gtk2 not rechecked.

#### Spots and score posting (`uBandmap`, `uGetScores`, `uPostScoresForm`)

- `TuneRadioToSpot` calls `ClearQuickDisplayText` after the no-band exit.
- `ScorePostTimedOut`: no status and the 30 s reply limit passed reads "Timeout". The limit is unchanged.
- `RunPOSTGetScoresThread` returns False while a post is in flight, and Post now says so.

#### External loggers (`uExternalDeliveryClient`, `uClubLogClient`, other delivery clients)

- `KeepServerMessage` / `ServerMessageText`: a delivery that did not succeed ends its log line with
  `; server said: ...`, credentials masked, one line, 1000 characters.
- Club Log: a 422 to a POST no longer pauses the destination.

#### Program message titles and contest search (`uAltP`, `uAltPForm`, `uEditMessageForm`, `uContestChoices`) — Issues #394, #395

- `MessageWindowTitle` names the message set and mode.
- The search also matches `ContestId`, and reads a hyphen as a space.

### 5.1.8 (2026-11-28) - NY4I

#### Linux screen scaling (`uLCLCoexist`, `uMainLayout`, `MainUnit`, `uNewContestForm`, `uPrefsForm`, `uRadioEditForm`, `uSetupWizardForm`)

- `Application.Scaled` on Linux only. A form is scaled at the end of `AfterConstruction`, so sizing from
  measured text moved into overrides there; rows placed later go through `Scale96ToForm`.
- `FirstRunScale`, `FirstRunKeysPlacement`; the first-start block no longer hard-codes scale 17.
- `build-unix.sh` packages `trcluster.dat`.

#### Linux keyring time limit (`uKeychainLinux`) — Issue #392

- Every libsecret `_sync` call gets a `GCancellable` that `TKeyringDeadline` cancels after 30 s. The result
  is `ksUnavailable`, and later calls in the session answer at once.

#### External loggers apply new settings in place (`uExternalLoggers`, `uDurableExternalLogger`, providers, `uPrefsForm`) — Issue #393

- Same `DeliveryId`, different `SettingsStamp`: `RefreshSettings` re-reads the definition
  (`ReadDefinition`, also the constructor's path) and retires the worker (`RetireWorker`); the watchdog
  starts the next. An empty credential is refused. A new definition, a changed destination and DXKeeper
  still wait for a restart, and `ApplyNow` says so in a message.

#### Startup command help (`i18n/help_*.po`) — Issue #346

- Reworded; translations kept and marked fuzzy.

#### Two radio rules (`logstuff`, `uBandmap`, `uPrefsForm`)

- `OtherRadioBand`: the other radio holds a band only in two radio mode and while connected, read from
  `FilteredStatus`, never `BandMemory` (restored from the log). QSY inactive, SO2R band map display and
  wait-for-strength are gated on two radio mode.

#### External delivery logging (`uExternalDeliveryWorker`, `uExternalDeliveryClient`, `uHTTPDownload`)

- `DeliveryResultLine` per attempt; the POST status number at DEBUG and nothing else received; a Club Log
  test-mode reply raises `SClubLogTestModeNotice`.

#### REF exchange (`logstuff`) — Issue #332

- The parser calls `ParseArray2`; a French department is the last word. `ParseArray2` stops at 23
  characters a word. More than two words are refused. Matrix records re-frozen: REF-CW, REF-SSB,
  CALIFORNIA_QSO_PARTY, PA_QSO_PARTY, VAQP, RSGB-160.

#### Export fixes: CA, PA, VA ADIF order; DARC XMAS and RSGB 160 sent exchange (`contestFactory`)

- `ADIFSentQSONumberThenState`; California, Pennsylvania and Virginia use it. Ural Cup and the Ukraine
  Championship keep the state-first helper.
- `TContestBase.SendOnlyAStateStatedForThisContest` is that rule; the 18 "domestic QTH or serial" contests
  (D7's exchange types) call it, as XMAS, RSGB 160 and IARU do. ARRL 10 and the RTTY Roundup must not.
- XMAS and RSGB 160 `DescribeSession` send nothing in MY STATE's place unless it was stated for the
  contest (the IARU rule). RSGB 160 writes `--` for no district in Cabrillo only.

### 5.1.7 (2026-11-27) - NY4I

#### IARU HF and ARRL Digital sent exchanges (`contestFactory`)

- IARU's `DescribeSession` sends nothing in MY STATE's place unless MY STATE was stated for the contest (new `TStationContext.MyStateStatedForContest`). Its writers and `CQExchangeDefault` all read the session's sent state, so the station's everyday state had replaced the ITU zone.
- ARRL Digital cuts the sent grid to four characters in the Cabrillo column and `STX_STRING`.
- Arktika Spring is inactive (NY4I).

#### QSO party DX exchange and ADIF strings (`contestFactory`, `uADIF`)

- `TContestStateQSOPartyBase` holds the DX station rule: a party states `TDXExchangeRule` (`GetDXExchangeRule`; base checks nothing). The base then refuses (live entry only, `SExchangeDXSendsPrefix`), prefills (`InitialExchangeFromCall`) and offers `CabrilloReceivedLoggedLocation`. `DXStationPrefix` cuts CTY.DAT's `/x` tail; any key of the session's domestic table is accepted from any call; maritime mobiles, unknown countries, imports and edits are not checked.
- Blank received columns fixed: an export writing `aCtx.HisQTH` for a DX station writes nothing (Florida, Idaho, Nebraska, West Virginia; New England and the 7QP write `DX`).
- `CabrilloReceivedRSTDomesticQTHOrDXQTH` wrote the call's DXQTH over what was typed; the parties with a DX rule no longer call it directly. It is unchanged, so ARRL 160 is too.
- Arizona, Tennessee, Texas and the Salmon Run: a DX entrant's sent column and `STX_STRING` are its prefix.
- `ResolveSRXString` doubled a report typed alone (`59 59`); it stays doubled only when the parse took the number as a serial, zone or age. ALL JA `STX_STRING` carries the report; Wisconsin's two strings carry none.
- The export test checks ADIF too, and can expect a refusal.

#### ARRL Sweepstakes ADIF received exchange (`uContestARRLSSBase`)

- Sweepstakes `SRX_STRING` is built from the record (serial, precedence, check, section) when the record
  has typed text (`TContestARRLSSBase.FormatADIFReceivedExchange`); a record with none gains no tag.

#### ARRL DX sent power (`uContestARRLDXBase`, `uNewContest`, `uStationFieldCheck`)

- `MY POWER` is a second name of `MY POWER CLASS` (same per-QSO column, no schema or wire change). The DX
  side's `DescribeSession` sends it as `SentState` (else nothing, unless MY STATE was stated for the
  contest), and its writers prefer the QSO's power over its state.
- The received Cabrillo column follows the side: `Power` for a W/VE entrant, the logged state otherwise.
  It wrote `Power` for both, so a DX entrant's column was blank.
- `TNewContestPrompts.MyCountry`; the dialog asks again when the call changes the rows.
- The power's value rule takes any short power or abbreviation; the ALL JA's H/M/L/P moved to
  `TContestBase.StationFactProblem`, asked by Edit QSO and the bulk correction.

, `/ENTERQSO`) — Issue #390

- A new log, one contact entered as Enter does, and the whole Cabrillo `QSO:` line checked against the sponsor's exchange. It found both defects above.

### 5.1.6 (2026-11-26) - NY4I

#### ALL JA Cabrillo columns (`uContestAllJA`) — Issue #361

- Both columns now start with the RST, with the power letter joined to the prefecture (Q1). The old layout read DXLog's `SENT` and `RCVD1` as something other than the two reports. `Test_TheALLJALineIsJARLsSample` is written from JARL's sample line; the previous pins had been taken from the program's output.

### 5.1.5 (2026-11-26) - NY4I

#### Report in the default exchange messages (`contestFactory`, `trdos/fcontest`)

- New virtual `TContestBase.DefaultSignalReport`: `5NN`, overridden to `599` by CQ WW RTTY, CQ WPX RTTY, ARRL RTTY Roundup, UR-DX RTTY and Russian WW Digi. The zone, state and serial writers and the session's serial memories take it from the contest; each had its own literal (`599` for zone, `5NN` for the others). Nothing is converted at send time. A contest with CW and RTTY has one report, because Digital mode sends the CW memories.

#### WAE QTCs (`uQTCSeries`, `uQTCS`, `uQTCR`, `trdos/logwae`, `uLogStore`, `uLogRepository`) — Issue #385

- **Sent marks**: marking scanned the `.TRW`, which nothing writes; it is now `LogStoreMarkSentInQTC` by row id, and the unused `.TRW` file routines are removed.
- A series records the transferred count; X-QSOs, zero-point QSOs, the receiving station and our own call are excluded; a deleted QTC row counts nowhere (one predicate, `QTCRecordCounts`); the series number is the highest ever logged; a series and its marks commit in one transaction.

#### `ContestExchange` (`VC`, `uLogBinaryFile`) — Issue #386

- Stays a record: a variant-part compile guard keeps it free of managed fields, `Clear` and `SameBytes` replace whole-record `FillChar`/`CompareMem`, and `Lint-ContestExchangeBytes` gates byte operations. The log store owns the server-dirty flag.
- The `.TRW` reader has its own frozen `TTrwRecordV17` and converter, so the record's size is free. It requires header `v1.7` **and** a whole number of 376-byte records (`lbWrongVersion`); size alone let an older log through.

#### Unattended runs (`uStartupArgs`, `ui/lcl/uUnattendedGuard`, `uProgramMain`)

- `--unattended` exits 5 when the command line names no headless job, or when a modal window is about to open (`Application.AddOnModalBeginHandler`). `/IMPORTLOG` is on the headless list, and `--unattended`, `--settings` and `--lang` no longer move positional arguments. `test/Run-Headless.ps1` adds a time limit; `test/Test-Unattended.ps1` checks the built program.

### 5.1.4 (2026-11-26) - NY4I

#### Keyer port (`uRadioConfigApply`, `trdos/logk1ea`, `uCWKeyerCPU`)

- `ApplyRadioToSlot` copied the keyer port only for `rtSerial`, so a network radio's `keyerOutputPort` was cleared and `OpenKeyerPortFor` / `DriveCWLine` exited silently. `SlotPortNamesFor` gives every transport its keyer port through `KeyerPortForSlot`; the CAT port name stays serial-only.
- A successful open is logged, a failed one names radio and port, and `WarnIfCPUKeyerCannotKey` (pure `CPUKeyerCannotKeyReason`) warns once per radio until the keyer is initialised again. Open: sharing one port between CAT and keying (issue 384).

#### Preferences (`ui/lcl/uPrefsForm`, `uSettingsEffects`)

- `NewGeneratedBlock` copied `aParent.ClientWidth` before the hidden page had been aligned (150 px class default, since `ed88a6b7e`), putting every control at x=330 outside the block; it now anchors to both parent edges. `uTestPrefsLayout` shows the form and checks each placed page.
- Network hints are AutoSize with the rows hung from them; `MakeDesignedPagesScroll` re-points anchors aimed at the page panel to its scroll box (the LCL drops an anchor to a non-sibling).
- CW output combos anchor to the group and set `ItemWidth` to the longest item. `appearance.alertColor` is placed on the Colors page and repaints the main window on Save.

#### Retired names (`uCFG`)

- `PADDLE PORT`, `SERIAL PORT DEBUG` and `STEREO CONTROL PIN` join `RETIRED_COMMANDS`; `PADDLE PORT` left `MIGRATED_COMMANDS`. `docs/D7_SETTINGS_PARITY.md` audits every D7-settable option.

### 5.1.3 (2026-11-25) - NY4I

#### WSJT-X (`uWSJTX`, `uWSJTXState`, `uWSJTXExchangeText`, `uWSJTXReport`, `uInboundQso`, `uRadioPolling`, `logstuff`, `MainUnit`, `uSettingsModel`, `ui/lcl/uSetupWizardForm`)

- **Defaults**: `TWsjtxSettings` Enabled and SendHighlights default False; the server object is created at every start (it binds nothing until Start), so the wizard or Preferences takes effect without a restart; the wizard writes only changed fields.
- **Inbound ADIF keeps its fields**: `ParametersOkay(..., aPreParsed)` skips every text-reading step; `uInboundQso.CheckParsedInboundQso` is the check half; `ContestMissingFieldsHint` and `TContestBase.ReceivedFieldsHeld` (shared with `EmitADIFReceivedFields`) give the non-modal notice.
- **AUTO S&P**: `WSJTXState.Driving` (`WSJTX_DRIVING_WINDOW_MS` = 60000) stops `ProcessFilteredStatus` queuing `mtSwitchToSearchAndPounce` while WSJT-X drives. `tCleareCallWindow(aReason)` logs its caller. The attribution to AUTO S&P is probable, not proven.
- **Logged call**: `FLoggedCall` blocks the first-put and restore branches of `EvaluateStatus` until the Status DX call changes, a Clear arrives, or the same station sends an opening message (`WSJTXOpensANewQso`: a grid or a plain report, not `R-nn`/RR73/73).
- **Exchange fill**: `uWSJTXExchangeText` maps an addressed decode to the contest's declared received fields (`wmAddressedDecode`, a fifth job kind on the one FIFO; written only into an empty window or WSJT-X's own earlier text). `logstuff.ReadWSJTXTypedExchange` gives digital General QSO a signed dB report and a grid.

#### ADIF STATE from the received grid (`uGridLookup`, `uGridStateTable.inc`, `uADIF`, `uContestBase`, `uContestPOTA`, `tools/grids`)

- `ADIFStateOfGridSquare` / `uGridLookup.StateOfGridForEntity`: STATE and DXCC only when the grid reaches exactly one subdivision of the call's own DXCC entity and ADIF allows it for that entity; one place (`TContestBase.ADIFWorkedStationState`), so the file and every external logger agree; overriding classes stay authoritative.
- The table is generated from the ARRL's `vuccgrids.dat` 1.6 by `tools/grids/gen_grid_state_table.py` (1844 grids; NF and PQ written as NL and QC; notice in `docs/THIRD_PARTY_NOTICES.md`). It replaces WSJT-X's `grid.dat` as converted for issue 52, which named one state for 126 grids that touch two. `arrl_digi`'s `known.adi.diff` regenerated.

#### DXKeeper (`uExternalLogger`, `uExternalLoggerActions`, `uExternalLoggerStatusModel`, `uExternalDelivery`, `ui/lcl/uExternalLoggerResendUI`, `ui/lcl/uExternalLoggersStatusForm`)

- `DeliveryFailureReasonText` words for the three DXKeeper failure codes; `TDeliveryCounts.LastFailedCode` puts the reason in the Connection column; a throttled non-modal notice names host and port.
- `TExternalLogger.ResendQsos`: failed rows only, rebuilt with `BuildDXKeeperLogMessage`, one attempt each (`SingleAttempt`) on the logger's sender thread; `ResendHandOffQsos` is the dialog. The Resync button's caption and hint follow the selection. 15 new strings.

#### Contests (`contestFactory/uContestOZCRZ`)

- `TContestOZCRZ` scores its same-zone point from `ScoringMyITUZone` (issue 225, NY4I 2026-11-25).

### 5.1.2 (2026-11-24) - NY4I

#### Cloudlog / Wavelog (`uCloudlogClient`, `uCloudlogExternalLogger`, `uExternalLoggerRegistry`, `uExternalLoggerActions`, `ui/lcl/uExternalLoggersForm`, `utils/uHTTPDownload`)

- **Station finder**: `TLoggerFieldDescriptor.Finder` puts a **Find...** button on the plain-text Station profile row; one `GET <base>/api/station_info/<key>` (`TCloudlogClient.ReadStations`, `CloudlogParseStations`) off the main thread on the editor's unsaved address, key, Allow insecure and certificate boxes; `InputCombo` pick list; failures are one sentence each in the field status line.
- **Number and name**: the box shows `StationChoiceText(id, name)`; `SplitStationChoiceText` stores the number in `Logbook` (sent, in the fingerprint) and the name in the display-only `LogbookName` (in neither `DestinationFingerprint` nor `SettingsStamp`). `TLoggerChoices.Add` takes an optional plain name.
- **Key in a URL path** never reaches a log line: `EncodeUrlSegment`, `ScrubSecret` masks the raw and encoded forms, `THttpRequest.FinalURL` is scrubbed.
- **Plain words**: `CloudlogReasonText` maps every `CLOUDLOG_*` code (404 -> `/index.php`); `CloudlogUnauthorizedCode(body)` splits a 401 by the server's `reason` into `CLOUDLOG_STATION_NOT_OWNED`, `CLOUDLOG_CALLSIGN_MISMATCH`, `CLOUDLOG_KEY_REJECTED`; the pause log line names the reason (`DeliveryNoticeText`).
- **Allow insecure**: per-definition `allowInsecure` (in `SettingsStamp`, not `DestinationFingerprint`), `<PROVIDER>_INSECURE_URL_REFUSED`, an editor note for an `http://` address, one throttled `QuickDisplay` line; `CloudlogProfileLooksWrong` advises when the profile is not a number.

#### External loggers window (`ui/lcl/uExternalLoggersStatusForm`, `uExternalLoggerStatusModel`, `uExternalLoggerResendUI`, `MainUnit`, `VC`, `uMenu`)

- Windows > External loggers (window slot after HamScore, menu id 10220): `ExternalLoggerStateText` and `QueryExternalLoggerState` are shared with Preferences; Resync's confirmation, summary and preflight are lifted into `uExternalLoggerResendUI`; Edit / add... opens Preferences at the External Logger page (`ShowPreferencesAtExternalLogger`).

#### Multi-op (`uComputerID`, `tr4wserverUnit`, `uServerNet`, `uNet`, `uNetLink`, `uNetClient`, TR4WServerPy `tr4wserver.py`)

- **Computer ID takeover**: `IsSameStation` and `JudgeTakeover` (`uComputerID`): same non-empty peer address and no disagreeing host name, HELLO version or contest -> the stale session is dropped (`uServerNet.DropStaleClient`) and the claim accepted; `ID_TAKEOVER_FLAP_WINDOW_MS` = 30000 refuses a second takeover of a letter. The same rule is in TR4WServerPy (`_claim_computer_id`, `_same_station`).
- **Client fallback**: `uNet.HandleComputerIdRefused` / `uNetLink.JudgeIdRefusal`: quiet retry for `ID_RETRY_WINDOW_MS` = 60000, one `QuickDisplay` line, the dialog only after that.
- **`IsOrdinaryLinkClose`** (`uNetClient`): `EIdConnClosedGracefully`, `EIdSocketError`, `EIdReadTimeout`, `EIdClosedSocket` on the reader thread log one Info line instead of `LogCaughtException`'s `[CRASH]` record and its multi-second symbol lookup.

### 5.1.1 (2026-11-24) - NY4I

#### ALL JA (`contestFactory/uContestAllJA`, `trdos/logstuff`, `trdos/logdupe`, `uADIF`, `target/dom/allja.dom`) - issue #361

- **Received power class in `Power`** (`rcvd_power`), exported as `APP_TR4W_RCVD_POWER_CLASS`; it rode in the `Precedence` slot and ADIF `PRECEDENCE` before. `AllJAReceivedPowerClass` is the one reader (Cabrillo, ADIF, remembered exchange) with `Precedence` as the fallback for older logs.
- **Parser on a copy**: `ProcessRSTAllJAPrefectureAndPrecedenceExchange` writes the QSO only on acceptance, refuses with `ExchangeErrorMessage` (prefecture or power), stores the received `Prefecture`; the always-true `Precedence <> ''` test is gone. `48 A` (good prefecture, bad letter) names the power.
- **`allja.dom`** lists exactly 02..48 and 101..114 (49, 50, 115..118 were D7 leftovers counted as multipliers).
- **ADIF STATE**: `ADIFPrefectureCode` (01..47, regions 101..114 -> 01, 48 -> `O`, else omitted) for `STATE` (`ADIFWorkedStationState`) and `MY_STATE`.
- Matrix: ALL_JA re-frozen (received power tag and column).

#### External delivery (`uDurableExternalLogger`, `uExternalDelivery`, `uExternalLoggerActions`, `uWRLClient`, `uLogStore`, `ui/lcl/uDeliveryStatusForm`, `ui/lcl/uExternalLoggerGrid`)

- **Not-deliverable QSO**: any exception from the payload builder records a `failed` row with a reason code (`NotDeliverableCode`: `MISSING_FREQUENCY`, `MISSING_MODE`, `MISSING_TIME`, `MISSING_STATION_CALL`, else `QSO_NOT_DELIVERABLE`); no pause, no gap marker; throttled non-modal `QuickDisplay`. Storage failures still pause.
- **Delivery status window** lists every configured logger (`WithUnlistedLoggers`, `UnsentReasonToken`); DXKeeper and ACLog rows read "handed off (not confirmed)" (`HandOffOnly`, `LogStoreRecordExternalHandOff`).
- **Resync** column in the grid; `ResendQsos` creates rowless QSOs, requeues failed rows from current data, never creates a QSO with a row, and clears the gap marker.
- **WRL `DUPLICATE_CONTACT`** = `doConfirmed` with the remote id marker `wrl:duplicate`; edits and deletes of a marker contact are confirmed no-ops.
- **DXKeeper** `externallog` payload is `PostUnit.ADIFContactForExternal` (the export's record); the hand-built builder is gone; facts are captured whenever an external logger is wired (`logsubs2`, `uLogStore.CaptureMyFactsNow`).
- **Band-default `FREQ`** in `EmitADIFRecord` with `APP_TR4W_FREQ_ASSUMED`; `TFreqMemoryType`/`DefaultFreqMemory` moved to `domain/uBandFrequency`. Five corpus ADIF sets re-pinned (`known.adi.diff`; winter_fd's round-trip pin).

#### Layout and i18n (`ui/lcl/uLCLFormHelpers`, `uPrefsForm`, `uSetupWizardForm`, `uRadioEditForm`, `uEmbeddedTranslations`, `i18n/*.po`)

- `FitCaptionColumn`/`ChildrenRightEdge`; `GrowWithinRoom` moved from `uNewContestForm`; `FitNavWidth`; Preferences tree captions are `SPrefsNav*` resourcestrings.
- A loose `languages\<code>\tr4w.po` logs a WARN with its date and shows one startup notice (`SLanguageFileOverrides`); `Sweep-TextFit.ps1` removes what it installs.
- Catalogues: 224 Spanish and 46 German entries corrected, 140 wrong-sense Port/Serial entries in 16 other languages, all new msgids seeded.

#### Build, gates and tooling

- The unit-test runner prints per-suite timing; `libtailcat` cache moved outside the workspace (`TAILCAT_WORK`).
- The command hook asks only before the contest matrix; tests, lints, corpus and the ADIF checks are free (CLAUDE.md).
- `TRMASTER.DTA` downloads from `TR4W_DATA_SITE` first, `tr4w.net` as the fallback.
- gui_test: the ALL JA case and the 17-box station-field reader.

### 5.1.0 (2026-11-22) - NY4I

#### Read this before upgrading: multi-op protocol 5 (issues #300, #341)

**Protocol 5 is incompatible with every earlier version.** All stations and the server must be on 5.1.0 /
the new TR4WServerPy. `JudgeProtocol` refuses an older station with a readable message. The server's log
moved from `SERVERLOG.TRW` to `SERVERLOG.tr4wsrv` (SQLite); the old file is left untouched and is NOT
imported. QSOs travel as named columns with a checksum (JSON); catch-up downloads what a station missed and
pushes only QSOs logged at that station; the catch-up notice states the whole count. Also see the
multiplier-window changes under UI below (worked mult cell, backup-wanted cell, per-mult count, vertical
grid line, colour setting moved to Appearance > Colors).

#### Wire format and server store (`uWireQso`, `uQsoColumns`, `uServerWireStore`, `uNetFraming`, `uNetCatchUp`, `tr4wserverUnit`, `uServerNet`) - issues #300, #341

- **Stage W1**: `uQsoColumns` (moved out of `uLogRepository`, whose implementation reaches the contest
  registry and cannot link into the server) holds `QSO_TABLE_COLUMNS` beside `TQsoColumn`: 96 table columns,
  89 on the wire, pinned to the `CREATE TABLE` by a test. `TLogRepository.ReadWireValues` reads a committed
  row by id. `uWireQso` is a leaf: canonical UTF-8 byte-length stream, CRC-32 record checksum, JSON
  encode/decode (defaults omitted, NUL stripped, no required-field list on the wire; the client enforces it
  at logging). Station facts are not sent: the wire is the record's columns by name, carried as an event
  (parity with the record).
- **Stage W2**: `uServerWireStore` holds the server log as the wire's columns by name: a `meta` table plus
  `qso(seq, 89 wire columns)`, WAL, `synchronous FULL`, `application_id` `'TR4S'`, extension `.tr4wsrv`,
  identity = guid, insert skips a held identity, update-newest, one-transaction hold/release, clear,
  clear-flags, snapshot `ReadAll`, and refusal of any file that is not exactly this schema (design 13.6).
  `Get-SearchPaths` no longer withholds sqlite/fcl-db from the Server target; the installer must ship
  `sqlite3.dll` beside `tr4wserver.exe` (not checked).
- **Stage W3a/W3b/W5** (branch `wire-protocol-5`, merged): `uNetFraming` ids 1041/1051/1057 carry a 4-byte
  length (live cap 60000), receive buffers 131072 (`TF.NetBuffer`), an oversize declaration is its own walk
  result, the old 1040/1050/1055 are unknown ids. HELLO stays 70 bytes, protocol 5. Every send posts from
  the committed row (`ReadWireValues` -> `BuildWireMessage`) through the existing `TNetSendQueue`. A bad row
  is dropped and logged with the link kept; a peer's row is stored with the sender's guid and every wire
  column verbatim (`my_*` and `my_source` included, replacing ruling D for wire rows); a held guid is
  ignored; an edit for an unheld guid is stored as new. `SaveWireRow` / `UpdateWireRow` are one dynamic
  statement from `QsoWireColumns`.
- **Catch-up**: header frame then framed rows (cap 131072). The contest is compared once; download is
  insert-only by guid after a dated backup, in one transaction; push and restock send only rows logged here
  whose guid the server lacks; imports (0/0) are never owed. Notice text states the whole count
  (`c209d77d7`).
- **Removed**: `uServerQsoIndex`, `TNetQSOInformation`, the retired id constants, the 376-byte image types,
  their dead catch-up code, `uServerLogStore` and its tests. The Pascal `tr4wserver` stores through
  `TServerWireStore` and backs up before Clear-all.
- **Bench and netprobe**: `tools/netprobe` compares both servers' databases row by row on protocol 5 (the
  byte oracle is gone). A wire-format metrics bench (binary vs JSON full vs JSON omit-blanks vs TLV, with
  checksum; Pi 400 and Pi 5 numbers, independent Python receiver) fed the decision; design 13.7 records the
  W3+W5 contract and the 2026-11-22 rulings. Earlier groundwork: design note 341 and the P0 sync-stream byte
  oracle / P1 store seam.
- **Version report**: issue 120 item 4: `uNetHello.JudgeAppVersion` reports a peer on another build once per
  (station, version) per link (Error line + notice `SPeerOnAnotherVersion`); the server logs one Error per
  differing HELLO. Nothing is refused on version; `JudgeProtocol` alone decides.
- **Shared settings** (issue #315): `SHARED_WITH_PEERS` is NY4I's list (contest-wide settings added;
  `CONTEST`, `MY CONTINENT`, `INITIAL EXCHANGE CURSOR POS`, `CONNECTION COMMAND` and 13 dead names removed).
  `uNet`'s `NET_PARAMETER` arm ignores `BAND`, `MODE`, `CODE SPEED`, `CW TONE`, `WEIGHT`, `FARNSWORTH *` from
  a peer (`CommandIsOnePositionsOwn`). No re-send on link-up.

#### Log durability and commit-before-publish (`uLogRepository`, `uLogStore`, `MainUnit`, `uLogBackup`) - issues #347, #348, #349, #350, #351

- **Commit before publish, commits 1-7**: batch row ids and hook, one live append path, sequencing leaf;
  `LogContact` builds the multi-op packet and dispatcher message before the write and posts them after the
  commit (a refused save posts nothing and frees the held message); one Enter is one transaction for
  county-line, multi-park and rover legs, with a session rebuild from the log on refusal; a refused peer QSO
  is reported; notes and QTC records are sent only after their commit. Release checks are in
  `docs/BENCH_QUEUE.md`.
- **Issue 349**: the store's update procedures return a committed outcome; a refused Edit QSO / Alt-Y keeps
  its window and shows the reason; peer update, dispatcher events and delete/restore wait for the commit.
- **Issue 350**: periodic backup runs on one worker with its own read-only connection, requests coalesced;
  pre-clear and pre-upgrade backups stay synchronous. `bench_enter_latency`, 20,000 QSOs: inline backup added
  101 ms (max 107) to the triggering Enter; hand-over costs 0.005 ms. `Build-Bench.ps1` no longer reports a
  failed build as built.
- **Issue 351**: startup logs journal mode, synchronous and SQLite version with warnings; the periodic
  backup also fires when the last success is 30 minutes old and a failure no longer resets the count; a
  startup full disk reopens the log read-only and "free space, press Enter" recovers.
- **Backup before migration** (NY4I ruling 2026-11-19): `TLogDatabase.BeforeMigration`; `Open` peeks the
  file before WAL touches the header; `BackUpLogBeforeUpgrade` writes `<log> before schema <from> to <to>.db`
  (never overwrites); a refusing hook refuses the open leaving the file byte-identical.
  `uTestLogMigrationBackup` (7 tests) over the real schema-10 fixture.
- **Restore engine** (issue #242 stage 1): `ListRestoreCandidates` / `RestoreLogFromBackup`; no UI yet
  (stage 2 open).
- **Tools > Correct Station Facts** (issue #223, closes it): whitelist of `my_*` facts changed in one
  transaction after a synchronous verified backup, rows marked edited and re-sent as edits, then rescore;
  new backup kind listed by the restore engine.
- **Log schema 11** (issue #94): the sixteen never-written qso columns are removed. **Schema 12**
  (issues #133, #87): each QSO keeps the place a rover sent it from; `my_county` is its real county.
  **Schema 13**: `my_sent_unit`, an in-state party QSO keeps the host state, and the call is assembled from
  its parts. Migrations follow the version stamp's one-transaction pattern.

#### UI (`ui/lcl`, `uMainLayout`, `uBandMapForm`, `uSpots`)

- **Main window layout** (plan e0-e6): one re-runnable `LayOutMainWindow` over a pure `uMainLayout`;
  container bands (`pnlTopBand`, `pnlNeedsBlock`, `pnlBottomBand`, alClient log) replace anchors captured
  from absolute coordinates; resizable in width and height; `ScaleForClient` picks the text scale from the
  client width (WS_MAX now 43); the bottom band stretches; log cell padding grows with the font.
  `gen_main_elements.py` emits the nested tree. `ROW COUNT` and `WINDOW SIZE` retired (first-run scale is
  `WS_FIRST_RUN`; `RETIRED_COMMANDS` grows). Appearance leaf: font picker, "Main window text size" spin box.
- **Remaining-multipliers windows** (issue #216 decision A, #357): text written into `Cells` at the rebuild;
  flat colours from a pure, contrast-checked style function; the worked count from the second working;
  worked cell is black with white text, unworked plain, backup-wanted orange (the `BAND MAP WORKED MULT
  COLOR` role); vertical grid lines only. `BAND MAP WORKED MULT COLOR` moved to Appearance > Colors with a
  tooltip naming the three windows it colours (22 help catalogues, translations kept fuzzy). Super Check
  Partial and the dupe sheet are `TStringGrid`s that hold their calls in `Cells`.
- **Not-saved panel**: a persistent high-contrast "QSO not saved" panel in the bottom-band cells, driven only
  by the save result and log health. Sent exchange above the call field (#355, closes it).
- **Log grid and band strip**: bold calls, right-aligned numbers, soft vertical rules, shared measuring font;
  flat band strip with a derived 1 px line (`FlatRule := False` undoes it); radio window "Active" label.
  Grid focus rectangle is set in code (Linux LCL 3.0 cannot stream it).
- **Band map**: colour roles on the Colors page (issue #59: `Settings.BandMap` `SelectionColor`, `DupeColor`,
  `MultColor`, `ActiveBandColor`, `OtherBandColor`, `VfoMarkerColor`; `BandMapRoleColor`; new swatches
  `SILVER` and `HIGHLIGHT` appended to `tr4wColorsSA`); issue #65: nearest-spot outline and VFO-marker role
  decided after the band colour; display limit is a ceiling (`BuildVisibleSpots` `aLimit`); right-click Text
  size and `BAND MAP SIZE` -4..12; minimum size; independent of the main scale (the follow-the-scale
  commit `adb130e69` was reverted); follows the radio's band and mode together (K4 reports frequency before
  mode); Next no longer scans past the list (#202a); optional `BAND MAP CLICK GOES TO EXCHANGE` (#185).
- **Panadapter** (#155): trace, click and markers share one integer bin partition.
- **Tooltips and headers**: every input control is wired to help text (`Lint-ControlHints` counts the
  unhinted; `uTestCommandHelp` pins zero registered settings without English help); `NO COLUMN HEADER`
  (`uColumnHeaders`, `uLogGrid.ShowHeader`) and `SHOW GRIDLINES` apply live through setters (issue #352,
  bench check open); `uAltDragMove` moves a borderless tool window (Alt+drag, pure LCL via `WindowProc`).
- **Retired settings**: `COUNTRY INFORMATION FILE`, `SHOW ALL SERIAL PORTS` removed; `LPT1-3 BASE ADDRESS`,
  `RELAY`, `STEREO`, `USE CONTROL PORT`, the TAIL END commands (#60) and the ERMAK switch (#74) retired.
- **Commands and rover**: `CheckCommandInCallsignWindow` takes the command as a string; Tools > Commands
  passes each item's word through `menu_cmd_*` ids (VC.pas 10030..10044), retiring the positional
  `AnsiIndexText` list (issue #87 step 0). `uRoverState` / `uRoverForm` / ROVER panel (#133, #87).
  `uCategoryWindow.CategoryOpeningWindow` chooses dupe sheet or band map at contest open (#201).
- **Preferences**: `edtMainCallsign` is a designed Station row with a windowed `TInputCaption` (#278).
- **Misc**: Alt-K caption follows the mode (#23); both modes' multipliers share one totals cell (#55);
  grid-to-state lookup with a 695-entry compiled table (#52); `QSL AND LOG` writes the typed text into
  `ExchString`, accepted or refused (#274 item 7; the text is stored as `exchange_received`).

#### Messages, self-spot and integrations

- **Message brace words**: `{body}` replaces the `<03>`..`<04>` bookends (any text but a brace, run through
  the old lookup in `uMessageText`); a leading `$` is the inactive radio (the old Ctrl-A);
  `UpgradeMessageBookends` converts Ctrl-A, `SPEED+/-` and `ALT-D` bookends; `{ROVERCALL}` / `{ROVERQTH}`.
  `{PASS station-or-band}`, `{LASTPASSEDFREQ}` (issue #71; `{PASSMSG}` still needs a wire message).
- **Self-spot** (issue #188): `uSelfSpotRule`/`uSelfSpot` gather inputs and send through
  `uSendSpot.SendDXSpot`; `SPOTME` row in `uProcessCommand`'s table with a `GCommandNotice` shown after the
  "executed" line; Control > Self-spot (`menu_self_spot` 10518); `Cluster.AutoSelfSpot` (default off) and
  `Cluster.SelfSpotInterval` (1..240, default 10) from `OneSecondTick`.
- **FLRig native driver** (#5, closes it): XML-RPC over Indy HTTP, port 12345, replaces the HamLib bridge
  entry; **N1MM-style listener** (#45, closes it): UDP 2333 / TCP 52001, off by default, 127.0.0.1, through
  the shared `uInboundQso` that WSJT-X uses.
- **PTT by CAT knowledge** (#36, closes it): radios declare confirmed / known absent / not confirmed; pin
  test classifies every registered radio. **Flex keep-alive** (#6): 1 s ping, 10 s silent link dropped.
- **WSJT-X**: `MainUnit.ParseSessionADIFRecord` no longer reads `CONTEST_ID` from a WSJT-X QSO (a Field Day
  overlay record rewrote the log's contest row). FT2 appended as a submode after JTTY (#88, #122).
- **HTTP**: a POST is never followed across a redirect (#255): `THttpWireRequest.MayFollowRedirects` is
  False for POST; reported as `hfPostRedirected`. Club Log, WRL and Cloudlog opt in per request with
  `THttpRequest.RepostOnRedirect` (301/302/307/308, max 3; refuses 303, https to http, other host/port,
  credentials in the address); pure `uHttpTransport.DecideRepost` serves both transports.
- **External loggers**: Resend (undelivered / all) and Open web site actions; WRL logbook creation (#358,
  closes it); issues #356 and #357 stay open with bench items.

#### Contest factory and scoring

- **New contests**: `RUS-WW-DIGI` (#93, closes it) and `WRT` (#25, closes it), registered by id.
  **RU3AX Memorial** rebuilt to the 2025 rules (#57, closes it); Russian territory helpers moved to
  `uRussianTerritories`. **Winter Field Day 2027 v3**: bands, modes, score = QSO points
  (`CombineWithMultipliers`).
- **State QSO party audit against sponsor rules** (issue #88; NY4I rulings 2026-11-19 and 2026-11-20): AL,
  AZ, BC, CA, DE, FL, IN, IA, KS, LA, MI, MO, NJ, NY, NC, OH, OK, PA, Salmon Run, TN, TX, VA, WI, 7QP. New
  helpers `FT_SUBMODES`, `EVERY_SUBMODE`, `TExtendedModeSet`, `DigitalSubmodeAllowed` in `uContestBase`
  (a class states its allowed digital submodes; anything else is an automatic X-QSO). Matrix records
  re-frozen only for the contests moved on purpose.
- **Illinois** (#119): a county QSO no longer also earns IL; ADIF import reports an unmatched `CONTEST_ID`.
  **Vermont** (#270, #272): club-station multiplier from `vtqp_club_stations.txt` (`YEAR` line, notice on a
  stale file); `TContestBase.DistinctAdditionalExport*` sends the FT modes to `<log>-ft.adi`.
- **Rover and county work** (#133, #87, #338): `RoverBoundaryLegs`, the dupe key carries the place sent from,
  MY CALL while roving, one Cabrillo per activation (Hawaii), the unsplit Cabrillo header is the base call,
  county names from the party's own county file, `MergeLinkedADIFContacts` / `LinkedCountyTags` write one
  ADIF record per contact (`USACA_COUNTIES`), the Cabrillo received QTH names no contest (LABRE literal;
  `PostUnit`'s three contest arms deleted).
- **Other**: EUHFC and KVP year multiplier from the received-year field (#298 stage 4, #281); RSGB 1.8 once
  per mode (#58a); county line across parties refused (#85, closes it); `IRTS.DOM` rewritten (#208, closes
  it); `ENFORCE VALID CALLSIGN` (#180, closes it); SH/DX decoded (#69, closes it); New Contest box names
  what is sent, ARRL 10 takes CMX (#167); ADIF 3.1.8 JTTY as MFSK/JTTY (#120); `CATEGORY-STATION` is the
  contest's.

#### Data, call history and paths

- **In-place reload**: TRMASTER snapshot (`TTRMasterSnapshot`, no open handle; `LoadTRMasterSnapshot`
  checks bounds, `InstallTRMasterSnapshot`, `CD.ReplaceTRMasterFile`) and call history
  (`TCallHistorySnapshot`, `ReplaceCallHistory`, own `HistoryExchange` layer) swap on the main thread;
  a failing file changes nothing.
- **Call history downloads**: ARRL DX, ARRL 160/RTTY/Digital, CWOps, NA Sprint, WFD, many state QSO parties
  and more name their site files; a partial row prefills what it has; Minnesota and Colorado stated.
  `lookup_build.py --deploy`, data host constants in one place (`https://tr4w.github.io`), and
  `Version.TR4W_WEBSITE` as the one website constant.
- **Read-only install folder** (#165): `uAppPaths` probes the program folder once; refused -> settings, log,
  contest, backups and downloads move to `%APPDATA%\TR4W` (`ChooseWritableRoot`, `StationStateDir`); a
  refused settings save is reported and its callers check it; `Count-LiveWrites` ratchet 40.
- **Lookup diagnostics**: `[Lookup]` debug lines name where a call's name, QTH and exchange came from;
  startup logs data locations, tiers, redirect state and elevation.
- **Installer**: `RELEASE_NOTES.txt` shipped via `tools/release_notes_to_txt.py`; dead history shortcut
  replaced.

#### Build, gates and tooling

- **Ratchets**: narrowing ceiling now 1166 and `Count-LiveMove` 417; `a5196bda9` corrupted three ceiling
  lines through an `sd` replacement and `bad8fa6d2` fixed them. Keychain registry frees its backends at exit
  (checked leak ceiling 57 -> 54). LFM lint helpers register `TCheckListBox`. `uMainWindowProc` use order
  restored (LogSCP / LogDupe after MainUnit).
- **Hooks** (not user-visible): `aba0eb3ac` makes tests, lints and the corpus ask before they run while
  compiling the product stays free; the FullBuild ask hook accepts an untracked
  `.claude/fullbuild-preapproved` file.
- **i18n**: help catalogues seeded for 15 languages via LibreTranslate (fuzzy), `seed_all.ps1`,
  `help_add.py`; machine drafts for empty entries in cs, de, el, es, fi, fr.
- **Docs**: plans for #225 (zone fields), #300/#241 (contest values window), logging review, Florida and
  other sponsor documents under `docs/ContestRules`, bench-queue items.
- Version 5.0.45 was never shipped and is folded into this release.

### Wizard WSJT-X page, K4 discovery addresses (5.0.44) - NY4I

#### Setup wizard WSJT-X page (`ui/lcl/uSetupWizardForm`, `uSetupWizard`, `uAppStrings`) - issue #334

- **All five `Settings.Wsjtx` properties** are on the page: `Enabled`, `BroadcastPort`, and the new `SendHighlights`, `RadioControlEnabled` and `MulticastGroup` (advanced). Load reads the stored values through `StationCommandValue`; `SetupWsjtxChanges(loaded, shown)` (no LCL dependency, unit-tested) decides what changed and `CommitWSJTX` writes each through `ApplyAndStoreCommand`, the Preferences path. The four besides the switch are written only while the switch is on. `Wsjtx.Enabled`'s default is untouched.
- **Restart line** for Tools-menu runs only (switching on, port, radio control, replacing a multicast group); never at startup, since `RunSetupWizardAtStartup` runs before `TWSJTXServer.Create`. The Commander note reads `COMMANDER_DEFAULT_PORT` (52002).
- **Layout** follows the 2026-11-19 gtk2 rule (rows chained with `AnchorSideTop`, auto-sized wrapped labels); `TestShownWSJTXPageFitsItsNotes` shows the form and measures each note.
- 9 resourcestrings added additively to the 21 catalogues (3 joined the Preferences captions).
- **Open**: `lblDXLabInfo` in Preferences says the Commander interface runs whenever WSJT-X support runs, but the listener also needs `RadioControlEnabled` at startup; `uWSJTX` binds a literal 52002 beside the constant.

#### K4 discovery (`uK4Discovery`, `uCAT`, `ui/lcl/uRadioEditForm`)

- **Defect**: a K4 Zero with Wi-Fi and Ethernet both up replies `k4z:0:192.168.73.159 192.168.73.110:199` (one address per adapter). `ParseResponse` took the whole third field as one address, so the Found drop-down held one item and the IP field both addresses.
- **Fix**: `ParseResponse` splits the field (space, comma or semicolon) into `IPAddress` plus `OtherAddresses`; `PreferSender` lists the datagram's own source address first; `AddressCount`/`AddressAt`/`FoundEntry` build one `'<address>=<address> (<hostname>)'` entry per address (K4 only), and the editor puts only the part before `=` in the IP field. `uTestK4Discovery` pins it with the two real replies.

### Log schema 10: stored X-QSO rule result; Linux logger-editor layout (5.0.43) - NY4I

#### Stored rule-derived X-QSO (`domain/uLogSchema`, `uLogRepository`, `uLogStore`, `contestFactory/uContestRegistry`, `VC`, `uCabrillo`, `uADIF`, `trdos/postunit`, `uEditQSO`) - docs/LOG_SCHEMA.md

- **`qso.is_off_contest`** (`INTEGER NOT NULL DEFAULT 0`) is the contest's band/mode/host rule result, a stored derived value like `qso_points`; the operator's `is_xqso` stays separate. `ContestExchange.ceOffContest` sits at offset 330, carved from `sReserved` (43 to 42 bytes): the record stays 376 bytes, the QSO packet 384 and the `SERVERLOG.TRW` stride 376, and older records and packets read False.
- **One writer**: `StampOffContest` (`uContestRegistry`); readers use `StoredQSOIsXQSO` (`ceXQSO or ceOffContest`). The rule is evaluated only where the value is set: `LogContact`, every insert (`LogStoreAppendQSO`, `LogStoreAppendQSOs` via `TLogQsoList.StampEach`: import, catch-up, QTC), a peer's edit, `tUpdateLog` (rescore), Edit QSO save, the server-log row, and a one-shot backfill.
- **Migration**: schema 9 to 10 adds the column in one commit and writes `offContestBackfillPending`; `LogStoreApplyContestConfigWith` stamps existing rows once (the schema 8/9 pattern, since the domain layer cannot see the contest factory). An older build refuses a schema 10 log.
- **`Lint-XQSOReads`** fences both the stored fields and the rule judges (`QSOIsOffContest`, `QSOIsXQSO`, `LoggedQSOIsXQSO`, `QSOCountsTowardTotals`, `StampOffContest`).
- **Edit QSO**: the box shows `StoredQSOIsXQSO`, greyed when only the rule says so; save never writes the rule result into `ceXQSO`.
- **Open** (LOG_SCHEMA.md 2a): `CountsTowardBonus`, the undelete post and `MultiplierKindsCredited` inside the replay still judge at read time.

#### Linux gtk2 layout (`ui/lcl/uExternalLoggersForm.lfm`/`.pas`)

- **Root cause**: blocks below the provider rows were anchored `[akTop, akLeft, akRight]` to `pnlContent`, whose client area is transient during `OnShow` on gtk2 (706x476 for a 710x480 panel), so the LCL snapped `SetBounds` back to the design Tops on the first layout; 71 `ExternalLoggerEditorLayout` and 1 `SetupWizardForm` tests failed on Linux only.
- **Fix**: each block takes its top from the block above (`AnchorSideTop` `asrBottom`, `BorderSpacing.Top`) and its sides from `pnlFields`; `FitLayout` sets the scaled gap each pass.

### Read-only log on a full disk, JTTY, new QSO parties, Sweepstakes modes (5.0.42) - NY4I

#### Full disk: the log goes read-only, keeps the entry, recovers (`domain/uLogDatabase`, `uLogStore`, `trdos/logsubs2`, `MainUnit`, `uEditQSO`, `ui/lcl/uEditQSOForm`)

- **Root cause of the old behaviour**: `Disable` freed the repository on the first failed write, so `LogSourceOpen` failed and the double-click handler exited silently; `LogContact` was a procedure, so `TryLogContact` cleared the entry windows and `ClearQuickDisplayText` erased the refusal line.
- **`uLogDatabase`**: `BEGIN`/`COMMIT`/`ROLLBACK` re-raise as `ESQLDatabaseError` with SQLite's extended code (a full disk at COMMIT was a plain `EDatabaseError`, code 0). `SQLiteWriteFailure` classifies `SQLITE_FULL` and write I/O errors; corruption, busy and constraints are unchanged.
- **`uLogStore`**: a write failure rolls back and sets `GReadOnly` with a cause instead of disabling; one modal per log (`GWriteFailureNoticeShown`). `LogStoreTryRecoverWrites` runs one probe (a 4096-byte `zeroblob` row under `session_state`, deleted, committed) on the next save and clears read-only when it commits. A locked-at-open read-only log never recovers. `LOG_DISK_FULL_FREE_MB = 10` and `DiskFullPlace` build the "free 10 MB on D:" text.
- **`LogContact` is a function**: refuses an own-station QSO before `PostLoggedQso`/`SendRecordToServer` when the log is read-only; `TryLogContact` sets `QSOSaveRefused`, clears the pending park/county queues and exits without touching the windows or the status line. Edit QSO and Alt-Y refuse before posting.
- **Known gaps**: a full disk at startup still disables the store; the first failure is still discovered after the network post (issue 340); WAL-file reuse can let a probe succeed while a large commit still fails.

#### Backup failure message (`domain/uBackupCopier`, `uBackupCopyService`)

- **`TBackupFileOps.CopyFile`/`WriteFile`** write the target with `FileCreate`/`FileWrite`/`FileFlush` and raise `EOSError` with the OS code (`TStream` turned a full volume into "Stream write error" and lost it). `TBackupCopyFailure` maps codes to disk full, folder missing, access denied, other. The status line never carries exception text; `tr4w.log` keeps it.
- Four resourcestrings replace `SBackupCopyFailed` (`SBackupCopyFailedDiskFull`/`FolderMissing`/`NoAccess`/`Other`).

#### JTTY and the contest classes (`VC`, `uADIF`, `uN1MMMode`, `uWSJTXReport`, `contestFactory/*`)

- **`eJTTY`** appended to `ExtendedModeType` (the ordinal is stored in `.TRW`, the multi-op packet and Edit QSO). ADIF 3.1.6 has no JTTY submode, so export is `MODE MFSK` plus `APP_TR4W_SUBMODE=JTTY`; WSJT-X's `SUBMODE JTTY` imports. An older multi-op peer receiving extended mode 28 reads past its mode tables (needs a protocol guard).
- **New classes**: Illinois, Louisiana, Mississippi, South Dakota, Canadian Prairies, Atlantic Canada, with `.dom` data and tests; multi-province host base (`uDomFileKeys`); `CabrilloOverlayCategories` seam on the contest base (`uCbrSum.OverlayValuesWith`, `uCabrilloSummaryForm.FillOverlayItems`).
- **Sweepstakes (`uContestARRLSSCW`/`SSSSB`)**: `UsesMode` states CW / Phone (rule 2.4), so off-mode QSOs are automatic X-QSOs. The frozen D7 corpus log has one CW QSO (N0TST): pinned in `known.cbr.diff`/`known.adi.diff` (CLAIMED-SCORE 30192 to 30044). Matrix re-frozen for SS-CW, SS-SSB and IA-QSO-PARTY; AC, CP, IL, LA, MS, SD frozen for the first time.

#### Setup wizard (`uSetupWizard`, `ui/lcl/uSetupWizardForm`, `uExternalLoggersForm`)

- External logger, Rotator and WSJT-X pages, each unticked by default and in the plan only when ticked; secrets stay in memory until Create, then go to the OS keychain.

### Per-QSO station facts, contest schedules, Commander CW, backlog sweeps (5.0.41) - NY4I

#### Per-QSO station facts, log schema 9 (`domain/uLogSchema`, `domain/uQsoMyFacts`, `uLogRepository`, `uLogStore`, `uStationFactRecord`, `uStationFactChange`, `uEditQSO`, `ui/lcl/uEditQSOForm`, `ui/lcl/uPrefsForm`, `contestFactory/uContestBase`)

- **Six more `my_*` columns**: `my_name`, `my_fd_class`, `my_check`, `my_prec`, `my_postal_code`, `my_foc_number` join the grid, section and zone already kept per QSO (schema 8 added `year_sent`). Ruling: all MY_ values are written to the QSO record. A never-captured row (`my_source` NULL) still reads the session; a captured-but-empty value means unknown and never borrows today's value.
- **Why**: a precedence corrected after logging rewrote every earlier QSO's sent exchange, because `MyStationExchangeOfQSO` reconstructed those six from the session. It now overlays them from the row.
- **Migration**: `LOG_STATION_FACTS_BACKFILL_KEY` stamps existing rows once. An older build refuses a schema 9 log, so back up first.
- **`uStationFactRecord`** states, per `TStationFact`, whether the fact is in the QSO record; **`uStationFactChange`** is the generalised "Station default only / Also this contest" scope rule (the licence-year unit now delegates to it).
- **Edit QSO** shows and edits the six (`MyFactsAfterEdit`); Preferences asks the scope question for every contest-used fact and offers `CorrectSentStationValue` for logged QSOs. The Station page loads the open contest's resolved values (`TStationFactsShown`) and notes differences from the station defaults.
- **Not done**: ADIF export does not write `MY_NAME`/`MY_POSTAL_CODE` (it would re-freeze the matrix); `BuildSentExchangeTextOf` and the `ScoreQSO` rescore still read live values; imported rows are not corrected by "Also this contest" for facts with no ADIF tag.

#### Contest schedules (`contestFactory/uContest*`, `docs/CONTEST_SCHEDULES.csv`, `uContestSchedule`, `uNewContestForm`) - Q99

- **`GetSchedule`** is stated by about 35 more contest classes (ARRL 10, ARRL Digital, Winter Field Day, ARRL Jan VHF, CQ WW SSB, CQ VHF, NAQP CW/RTTY, Oklahoma QP, Mini 40/80, Region 1 Field Day and others); inactive contests state `unscheduled`. `SCHEDULE_NOT_YET_STATED` in `uTestContestSchedule` shrank from 65 to 32.
- **New Contest** puts the date and time hint on every row, not only under "Upcoming contests first".
- **Open**: ARRL 160's `first full weekend of December` is a day late (needs a `-1d` form); ARRL RTTY Roundup and Kids Day use `1st Saturday of January`, wrong for 2028.

#### DXLab Commander: CW by CAT (`radioFactory/uRadioDXLabCommander`, `uDXLabCommanderProtocol`)

- Declares `rcCWByCAT` with `CWFrameRule(0, False, 1.25)` and `CWIsFactoryOwned`; text goes out as `<command:7>cwchars` through the polling thread's urgent queue (`CommanderCWCharsMessage`). The document has no abort, so `StopCW` withdraws unsent text only. Bench-unverified.

#### Fixes and sweeps since 5.0.40

- **Taskbar**: a startup window gives the program a taskbar button, so the pinned icon shows running and a click activates it.
- **Preferences Station page**: every field is checked against its own format on focus loss and at Save; typing leaves Save enabled again; captions name all inputs for screen readers (issue 278).
- **Setup wizard**: first-run station, radio, WinKeyer and DX cluster pages in one window (`--wizard`).
- **Settings persistence**: band-map toggles save, a contest's values never reach `tr4w.json`, and a band-map toggle of a contest-stated setting also changes the station value.
- **QSO parties and parsers**: Alabama, New Jersey, West Virginia, Arkansas and Kentucky QSO parties; one QSO credits a county and its host state (issue 317); a known-invalid domestic QTH is refused with a message; Phone refuses a 3-digit RST.
- **Backlog sweeps** (issues 145, 151, 167, 172, 175, 177, 246, 267, 275, 287, 296, 310, 313-315, 318, 323-326, 328-330): shutdown order (`Interfaces` first), export write failures, PTT-via-CAT recursion, CWOFF/CWON, DXLab Commander radio, QRZ logbook, band map centre and beam sort, HamLib 4.7.2, per-QSO second multiplier.
- **Network protocol 4**: a QSO packet carries the licence year its station sent, and a peer's row stores it (issue 300).
- **Tooling**: native Linux/Mac GUI persistence tests, the stdin hook looks through `timeout`, `winpty` and `setsid` (issue 289), graphify removed.
- **Contest matrix**: `POTA.matrix` refrozen; it already differed on a clean 8ba2df19 build (RST received keeps its 599 default instead of taking the age or zone).

### Year first licensed, Win64 as the only Windows target, Tailcat link, online-URL work - NY4I

#### Year first licensed (`uLogSchema`, `uContestExchange`, `uContestBase`, `uSettingsModel`, `fcontest`) - Issue #298

- **Standard field `qso.rcvd_year`** (schema 7); `ContestExchange.RcvdYear` / `RcvdYearKnown`; NET_PROTOCOL_VERSION 3. EUHFC and KVP read the year with their own parser (not the zone parser), accept a 2-digit year, a 4-digit year or years licensed, and a call or spot is a new multiplier when the remembered exchange holds its year.
- **`MY LICENSE YEAR`** (`Settings.My.LicenseYear`, `ResolvedLicenseYear`, `SentLicenseYearText`): the sent year is its own setting; `AdoptLegacyLicenseYear` moves a contest-stated MY ZONE of 1-4 digits on open. `SessionMyCQZone` ignores the contest; `MyZoneIsAStationZone` derives from the year kind. Stage 4 (multiplier sheet counting the year) is not done.

#### Win64 (`build/Get-StagingDir.ps1`, `Lint-ArchStaging`, `full.nsi`, `logsubs2`, `uHamLibDirect`, `utils_text`) - Issue #299

- **x86_64-win64 only**: the build scripts take no `-Cpu`/`-Os`; the 32-bit DLL set (`redist/i386-win32`) is deleted; `Lint-ArchStaging` PE-checks every DLL under `target` and `redist`; the installer is 64-bit (`tr4w_setup_<v>-x64.exe`), refuses a 32-bit Windows, and migrates a 32-bit 5.0.x install.
- **6-second exit**: `WaitForPollingThreadWithMessages` passed a `DWord` `TThreadID` where `MsgWaitForMultipleObjects` reads a `QWord` `THandle`; now a correctly sized handle (`WaitForPollingThreadFlag`).
- **HamLib resolution**: `LocateHamLib` looks beside the exe (`PrivateLibraryDir`), then the data directory, cwd and PATH, and skips a wrong-bitness DLL by its PE header.
- **`Val` is not range-checked on Win64** (`ValSInt` is Int64): `utils_text.ValChecked` overloads, 86 call sites in 21 units, `Lint-BareVal` fails the build on a bare `Val(`. `StrToInt`/`StrToIntDef`/`TryStrToInt` have the same hole and are not wrapped yet.

#### Tailcat tunnel (`uNet`, `uGetServerLog`, `uPrefsForm`, `uSettingsModel`, `build/Build-Tailcat.ps1`, `build-tailcat.sh`, `tailcat.pin`, `build-unix.sh`, `release.yml`) - Issue #293

- **Use Tailcat** box and a Tailcat address row (stored as a secret); the library is loaded from `PrivateLibraryDir` only when ticked.
- **`libtailcat` is built, not committed**: one pin file (upstream commit and Go version), a script per platform. The Windows CI job builds it with a sha256-checked Go toolchain and the Qt MinGW gcc, and the installer ships it with `libtailcat-NOTICES.txt` (`/nonfatal`).
- **Linux and macOS**: `build-unix.sh`'s package stage calls `package_tailcat`: beside the binary on Linux (the AppImage copies the stage, so it carries it), `Contents/Frameworks` on macOS before `mac-sign.sh` (install name, ad-hoc re-sign, no non-OS dependency paths, minimum macOS printed). A failed build fails the stage; `TR4W_SKIP_TAILCAT=1` is the developer-only way out. Those two jobs get 60 minutes.
- `referenced-urls.txt` lists the Go download; the Windows job timeout is 60 min; `FullBuild.ps1` prints a banner with clock and elapsed time for each phase.

#### Contests and exchanges (`contestFactory`, `logstuff`)

- **New**: Vermont QSO Party (`VT-QSO-PARTY`, 2027 rules) and New Hampshire QSO Party (`NH-QSO-PARTY`, 2026 rules).
- **ARRL sections**: a typed alias scores, counts and exports as its canonical section; aliases accepted on import and in the hand-offs; DXKeeper gets `ARRL_SECT` only where the contest states a section; ARRL 10 states its band (10 m).
- **CQ WW RTTY** parser accepts 599, asks the class for the zone, refuses with a message; CQ zone limit; CW Open counts calls not zones and a refused exchange names what is missing; a word before the number is the QTH only when the contest lists it.
- **Cabrillo**: a zero-padded serial column is as wide as the log's highest serial (min 3). Mult strip "Both:" only beside a split QSO strip (#243, part). Pins only: Clear Mult Sheet (#164), IOTA needs, multi-county serial, Florida/Michigan rescore baselines.

#### Radio, CW and WSJT-X

- **Connect radios at startup** belongs to the profile and startup obeys it. CW auto-send no longer keys the possible-call keys. SNR-to-RST covers FT4, FST4, FST4W.
- Preferences: WinKeyer and YCCC get their own pages under Hardware and search finds them; a saved value is no longer cut to 255 characters; tooltip catalogues are found beside the program.
- **Band map**: `BAND MAP FILTER OUT DIGITAL` (default off). A spot click runs the needs check at once and shows the comment.
- A taken log name gets the next free number (no false overwrite prompt); six host-area strings reach the catalogues.

#### HTTP and online destinations (`uHttp*`, `uHamScore`, `uSettingsModel`, `build/ReferencedUrls.psm1`) - Issues #224, #248, #250

- WinHTTP transport (#224 S2), selected by a setting, default generic. Per-destination "verify the server's certificate" (the global setting stays master).
- Score posting default `https://contestonlinescore.com/post/` and HamScore `https://hamscore.com/postxml/`; a saved old default is migrated once. Test button beside each URL (200 is success, anything else shown).
- **Inventory of every referenced URL** (#248): `referenced-urls.txt`, offline `Lint-ReferencedUrls` (gates the build), pre-release `Check-ReferencedUrls`; the WA7BNM Contest Calendar is never contacted (`skip`).
- External loggers: a delivery notice no longer opens a modal box; WRL carries the contest exchange in the contact's notes.

### CW Speed Sync and SO2R Enabled were never saved to tr4w.json - NY4I

#### Profile persistence and apply (`uRadioConfigStore`, `uRadioConfigApply`, `ui/lcl/uPrefsForm`) — RTC 2026

- **`ProfileToJSON` / `LoadFromJSON`**: write and read `speedSync1`, `speedSync2` and
  `so2rEnabled`. Only the retired ini path stored them, so a tick in Preferences was lost
  at the next start. A file without the keys is seeded from the slot radio's `cwSpeedSync`
  (SO2R from two configured slots), as `SeedFromLegacyIni` does; a key that is present wins.
  Those were the only three `TStationProfile` fields the JSON path dropped.
- **`TAppliedRadioSnapshot`** records each slot's profile speed sync and CW output
  (`RecordProfileSlot`, written beside `RecordSlot` in `ApplyRadioToSlot`) and answers
  `SpeedSyncChanged` / `CWOutputChanged`.
- **`ActiveRadioSettingsChanged`** now also reports a changed CW output (a full `ApplyProfile`:
  the keyer is rebuilt). **`ApplyActiveSpeedSync`** (new) puts a changed speed-sync flag on the
  running radio through `ApplyJSONOwnedRadioKey` with no teardown; `uPrefsForm.ApplyNow` calls
  it when no full re-apply was due.
- The radio definition still has its own `cwSpeedSync` (`TRadioDefinition.CWSpeedSync`); the
  profile's copy is the one rendered and edited. Retiring the definition's field is left open.

### Online scoring: the dynamicresults breakdown counted each multiplier four times - NY4I

#### Breakdown rows (`uScoreBreakdown`, `uGetScores`) — RTC 2026

- **One row set**: `BuildDynamicResultsXml` wrote every (band, mode) slot the multiplier sheet
  keeps, so 8 grids on 20 m CW were posted as 20/CW, 20/ALL, total/CW and total/ALL; the scorer
  reported 16 raw multipliers (20/CW + 20/ALL). `uScoreBreakdown.BuildBreakdownXml` now emits
  DXLog's shape, which the scorer accepts for the same contest: one `mode="ALL"` row per band
  worked (qso, point and each mult type, read from the `Both` slot so a grid worked on 20 m CW and
  20 m phone is one on 20 m), then one `total`/`ALL` summary. No per-mode rows. A band with no
  QSOs posts nothing (DXLog also posts zero bands; the spec does not require them).
  The totals are a parameter, so `uTestScoreBreakdown` drives it without a session.
- **Labels from the contest**: the private `RTCMultStr` table is gone; the `type=` label is
  `TContestBase.ScorePostingMultiplierType`, the hook the UDP score builder already used.
  The base now returns `gridsquare` for `rmDomestic` when `HasGridSquareMultiplier` (RTC, the
  ARRL VHF contests), so the UDP builder's labels change for those contests too.
- **The UDP score uses the same rows** (Q109 revisited, 2026-11-02, `logsubs2.BuildScoreUDPXml`):
  its own mode loop is gone. It calls `uGetScores.GatherBreakdownTotals` (the one copy of the
  global-to-totals gather, now public) and `BuildBreakdownXml`, which takes optional per-row
  prefix and suffix so the UDP layout (a tab-indented row per line) is kept. The per-real-mode
  rows, the band `ALL`-plus-mode duplicates and the total per mode are gone from the UDP stream;
  WRTC keeps its HQ and country rows on every band row and the total; a kind the log has none of
  is no longer posted as zero. `uTestUDPDatagrams` edited deliberately, plus a grid-contest test.
- **Points were never posted, and the worker read live state**: `BuildDynamicResultsXml` ran on
  the HamScore worker and read `QSOPointTotals` (filled only by `PostUnit.CalculateTotals`, which
  re-reads the log and which the UDP path alone called), `mo.MTotals` and the score from a second
  thread. The score is now built on the MAIN thread (`uHamScore.HamScoreScoreTick`, called from
  `OneSecondTick`: `CalculateTotals` then `BuildDynamicResultsXml`) and handed to the uploader as a
  finished string (`SetScoreXml`, under the queue lock); `BuildPayload` only reads it.
  `uScoreBreakdown.ScoreRebuildDue` decides when: a logged, edited or deleted QSO rebuilds at the
  next tick if 5 s have passed since the last rebuild (a burst coalesces), and 30 s without a
  change rebuilds anyway. So a post can lag a QSO by at most about 6 s, and the timestamp is at
  most 30 s old. The scoreboard poster's own thread (`CreateConnectionAndSendReportToGetScores`)
  still calls `BuildDynamicResultsXml` off the main thread and is unchanged.

### Network protocol 2: HELLO, and every contest travels the multi-op link - NY4I

**The multi-op wire changed; a 4.x (D7) station never joins a 5.x network.** A
5.x client and server speak *protocol 2*, and refuse anything else with a message.

- **`NET_HELLO_ID` (1150), 70 bytes, is the first message after the password**
  (`src/uNetHello.pas`): protocol version, computer id, program version, and the
  **contest id string**. The server refuses a link whose first message is anything
  else (a 4.x station's COMPUTERID), answers with its own HELLO, stores each
  station's HELLO, tells a newcomer everyone else's and relays a change. A
  different protocol version gets `SM_PROTOCOL_MISMATCH` (8330) and the client
  tells the operator which end to update. A server that closes the link without
  answering is reported as probably older (`SNetNoHelloAnswer`).
- **Every contest works on the network, including those registered by id.**
  Stations agree on the contest by its ID, not by the one-byte handle (which
  is assigned at the registry seal and differs between builds). A received QSO is
  judged by what its SENDER announced, and an accepted record is stamped with the
  receiver's own contest handle. `ContestCanUseMultiOp`, `MultiOpRefusalText`,
  `SContestNotOnMultiOp`, `NetCarriesContest` and `PeerContestRefusal` are gone.
- **`TNetQSOInformation.qiSenderID`** (was a reserved byte) names the station
  that sent the packet.
- **`tr4wserver`** (`tr4wserverUnit`, `uServerNet`): HELLO gate, protocol
  judgement, per-slot HELLO store and relay; `SetComputerID` returns whether the
  id was accepted; a refused connection is closed by its own thread
  (`DropRequested`).
- **Resourcestrings:** `SContestNotOnMultiOp` removed; `SNetServerProtocolOlder`,
  `SNetServerProtocolNewer` and `SNetNoHelloAnswer` added (`uAppStrings`).
- **`tools/netprobe`** gained a `hello` case (good HELLO, no HELLO, wrong
  version, contest id relayed, duplicate id) and sends HELLO first; TR4WServerPy
  (separate repository) passes the same cases.

### Periodic backup counts QSOs logged, not the log total (`src/domain/uLogBackup.pas`, `src/trdos/logstuff.pas`, `logsubs2.pas`) - NY4I

- **Cause:** `LogContact` backed up when `QSOTotals[AllBands, Both] mod BackupFrequency = 0`. That total counts only QSOs that count toward totals, and it is rebuilt on rescore or reload. A QSO later marked X-QSO or deleted dropped the total, so the next record crossed the multiple again and fired a second backup. The log showed backups at 5 and 6 records.
- **Fix:** `PeriodicBackupDue(var aLoggedSinceBackup; aFrequency)` in `uLogBackup` is a pure rule: add one, due when the count reaches the frequency, and frequency 0 never fires. The counter `QsosLoggedSinceBackup` is private to `logstuff`. `CountQsoTowardPeriodicBackup`, called from `logsubs2.LogContact`, advances it. Only `BackupLogNow` resets it, including after a failed backup, so the periodic path and the Backup Log menu share one reset.
- Every record `LogContact` writes counts (X-QSOs, dupes, peer QSOs); notes do not. The count starts at 0 each session, and rescore and reload cannot touch it.
- **Tests:** `TPeriodicBackupDueTests` in `uTestLogBackup`.

### WRL setup form loads logbooks on open and clears them on a bad key (`src/ui/lcl/uWRLSetupForm.pas`) - NY4I

- **`LoadStoredKey`** runs when the form opens and calls `StartTask('', True)`. The `aQuiet` parameter and `FQuiet` field keep the automatic load from raising an error dialog.
- **`ClearBooks`** runs on any failed validation and when the key text is edited, so the destination list cannot outlive the key that produced it.

### macOS and Linux secret stores (`src/uKeychainMac.pas`, `src/uKeychainLinux.pas`, `src/uKeychain.pas`, `src/uProgramMain.pas`) - NY4I

- **`uKeychainMac`:** Security.framework SecItem, generic password, service `TR4W/v1`, in the login keychain. CoreFoundation comes from FPC's `MacOSAll`; only the four SecItem functions and nine `kSec*` keys are declared by hand, with `{$MODESWITCH CVAR}`.
- **`uKeychainLinux`:** libsecret loaded through `dynlibs` on first use, with the non-varargs `secret_password_storev_sync`, `lookupv_sync` and `clearv_sync`. The attribute table is a GHashTable built from `libglib-2.0.so.0`. Library names are in one const block, so a missing library is a reported status and not a link error.
- **`uKeychain`:** new status `ksLocked` and `ReportKeychainDetail`. A missing library, no secret service or a locked vault is reported, with no weaker storage and no plaintext fallback. `SetKeychainNotice` is wired in `uProgramMain` to the `TR4WDebugLog.Keychain` logger at Warn, and `ReportConfigurationSources` logs `secret store : <name> (available/UNAVAILABLE)`.
- **A secret that could not be read this session is not deleted by an empty save:** `uKeychain` keeps a main-thread-only list of names whose read failed with anything other than not-found (`GUnreadable`, upper-cased). `StoreSecret(name, '')` for a marked name keeps the entry, logs a notice and answers True, so `uRadioConfigStore` keeps the `<Member>Ref`. A successful read or a new non-empty value clears the mark, and `ForgetSecret` still always deletes. A backend that reports a locked read as not-found gets no protection; whether the Linux dismissed-unlock prompt does that is unmeasured. Tests use `TReadLockedKeychain` in `uTestKeychain`, and `uTestRadioConfigStore` has an end-to-end case.
- **Build:** the new units are in `tr4w.lpr` but not in `tr4w_unit_tests.lpr`. An in-memory test vault already existed, and three tests were added in `uTestKeychain`. The two `Count-LiveMove` sites the new units introduced were removed instead of raising the ceiling (a copy loop in `TMacKeychain.ReadSecret`, `Default(TSecretSchema)` in `InitSchema`).

### New Contest: the left pane lays out with Align (`src/ui/lcl/uNewContestForm.pas`, `.lfm`, `test/unit/uTestNewContestForm.pas`) - NY4I

- **Cause:** with no Last Contest, `LayoutLatestButton` wrote `btnBrowse.Top` and `grdFiles.Height` after `SizeFileGrid` had widened the group and before the form was shown. A real bounds change makes the LCL re-base a control's anchors against the parent's current client size (`UpdateAnchorRules`, `UpdateBaseBounds`), so the akLeft+akRight pair kept 276 px inside a ~640 px group. With a Last Contest the first write was identical, so nothing re-based.
- **Fix:** `grdFiles` is `alClient` and `btnBrowse` and `btnLatest` are `alBottom`, with the spacing as `BorderSpacing` and `gbExisting.ChildSizing.LeftRightSpacing`. `LayoutLatestButton` now sets only the caption and height. `ShowLatest` puts the button below Browse before showing it again. The LCL takes the larger of two facing gaps, so the gap under Browse with no Last Contest is 14 px, not the designed 16.
- **Test:** `Test_TheLeftPaneFillsTheGrownGroup` shows the form and checks both paths. It failed on the old code with "Expected 662 but got 276".

### Status strip font fitted to its panels (`src/ui/lcl/uMainForm.pas`, `src/MainUnit.pas`, `test/unit/known-failures-linux.txt`) - Issue #142

- **Cause:** `sbStatus` had no font, so it painted in the system UI font (Segoe UI 9 pt on Windows, DejaVu Sans 14 px on the Linux runner). The same text was 163-187 px on Windows and 218-246 px on Linux against 187 px of room per panel, and nine `StatusAndNotice` tests failed there. `TStatusPanel` has no AutoSize and no font of its own, so the strip font is the only native lever.
- **Fix:** `ApplyStatusStripFont(aBar, aStripWidth)` sets the window's face (`Settings.Font.Face`) from 9 pt down a pixel at a time until the widest of the four connection messages, for DX Cluster and Network, fits `aStripWidth div PanelCount - 8`. The floor is 8 px. It runs from a `Loaded` override and from `MakeMainWindowResizeable`. On Windows it picks Arial 11 px (167 px, against 187 for the old Segoe UI 9).
- **`MainWindowScale` and `MainWindowLayoutWidth`** in `MainUnit` now hold the window-width formula, because `Loaded` runs before `SetWindowSize` in the test binary.
- Both Linux pins are deleted, so the gate needs 0 known failures. This is unverified on Linux until the next CI run.

### Contest settings, call history, band map and bug batch - NY4I

#### Preferences navigation (`ui/lcl/uPrefsForm`, `uAppStrings`, `i18n/*.po`) — 01f61e7c

- **Eight leaf pages under Contest**: `NAV_CONTESTQTC`=40 to `NAV_CONTESTRULES`=47, placed through `TPrefsPlacements.Place` and built by `BuildPlacedSection`; `BuildGeneratedSection(NAV_CONTEST, ['contest.'])` skips placed keys. Tags are appended, never renumbered. `CheckEveryInventoriedSettingHasOneEditor` still holds.
- **`TPrefsOverviewLink` / `ShowParentOverview`**: a heading with no page (External Software) lists its children as buttons. The intro sentence is English text in `tvNavChange`, not yet a resourcestring.
- **Browse buttons** (`TPrefsFileBrowseButton`) for `CALL HISTORY FILENAME` and `INITIAL EXCHANGE FILENAME`; `BrowseForProgram` became `BrowseForFile`. New `SPrefsBrowse` and five `SPrefsNav*` strings, fuzzy entries in each catalogue.

#### Call history (`uCallHistory`, `uCallHistoryDownload`, `utils/uHTTPDownload`, `TContestBase`)

- **N1MM-format reader** (`!!Order!!`, comma or semicolon, BOM, size limits); feeds the initial-exchange store only when a call has no exchange yet. `TContestBase.CallHistoryFields` and `CallHistoryFileName` are data-driven; ARRL Sweepstakes answers CK and Sect, default `SSCW.txt` / `SSSSB.txt`.
- **Manual download** from supercheckhistory.com (Help menu): `DownloadFileConditional` with `If-None-Match` / `If-Modified-Since`, a `.meta` sidecar trusted only while the size matches, validation (HTML, empty, under 200 bytes, over 20 MB, under 20 rows, under 50 percent usable, under 50 percent of the old file) before an atomic replace. Never per QSO or on a timer.

#### Spots and band map (`uSpots`, `uMults`, `logdupe`, `logsubs2`) — Issue #12

- **Worked-mult count**: `uMults.CountWorked` / `WorkedCount` written only in `LOGDUPE.CountWorkedMultipliers` (called from `AddQSOToSheets`, so reload and rescore rebuild it). New setting `BAND MAP WORKED MULT LIMIT` (1..9, default 1). Replaces the interim orange B.
- **`SpotPassesMultsOnly`**: `FMult or FWorkedMult or FCQ`, shared by navigation and `BuildVisibleSpots`.
- **Needs strip**: `ShowNeedsForCall` asks `TDXSpotsList.FindSpotByCall` for a section hint when nothing is remembered.
- **`tCreateAndAddNewSpot`** returns without adding when a spot on that call and frequency exists (`AddSpot` keys on frequency, so the first Enter replaced the cluster spot).
- **QSO needs strip and totals headers** filter through `uContestBase.CreditedBands`.

#### ADIF and category mode (`uADIF`, `uSettingsModel`) — Issues #14, #37

- **`ADIFWorkedStationDXCC`** (lifted from `uContestPOTA`) written after STATE in the common block; POTA, Field Day and Winter Field Day call it. Florida and Michigan corpus pins regenerated; 30 QSO-party matrix records re-frozen (each differs only by the added DXCC tag).
- **`tCategoryModeSA`** now `('CW','DIGI','RTTY',...)` to match the enum; nothing stored by ordinal.

#### Bug batch (`trdos/logdupe`, `uDXLabPathfinder`, `uTR4WTestFramework`) — Issues #210, #212, #48, #28

- ALL JA: `Precedence=#0` returns QTH alone (no NUL in the prefill); `ALL_JA.matrix` re-frozen.
- PathFinder: `tCleareExchangeWindow` is queued to the main thread (`QueueClearExchangeField`) and run first.
- `UniqueTempFileName(prefix)` (process id) used by the tests that shared temp names.
- `Test_ASharedSerialAdvancesTheNextByOne` pins the shared-serial rule.

#### Radio (`radioFactory/uFactoryRadioBase`, `uRadioKenwoodLAN`, `uRadioKenwoodTS890`, `logradio`, `uRadioIcomLAN`) — Issues #38, #214, #215

- **`SplitTransmitVFO` / `SplitTransmittingOn`** virtuals on `TFactoryRadioBase` (default VFO B, bytes unchanged for every other radio); the TS-890 answers the VFO it is not receiving on and `TKenwoodLAN` sends `FT0;` / `FT1;` accordingly. `Split(True)` still sends `FT1;` for the band map, WSJT-X and TCI. Needs a TS-890 bench.
- **Icom LAN**: `SendTrackedPacket` and the sibling senders take their sequence numbers under `FSendLock`; `DrainUrgentQueue` is a virtual, so the poller no longer casts to `THamLibDirect`.

#### External logging (`uCloudlogExternalLogger`, `uCloudlogClient`, `uExternalDeliveryClient`) — Issue #204

- Provider `CLOUDLOG` (one API for Cloudlog and Wavelog): `POST <site>/api/qso`, key in the body. A 201 is checked against the one record sent; edit and delete of a delivered contact settle as `CLOUDLOG_EDIT_UNSUPPORTED` / `CLOUDLOG_DELETE_UNSUPPORTED`. `ApplyRateLimited` lifted into `uExternalDeliveryClient`; Club Log calls it.

#### External logging (`uACLogClient`, `uACLogExternalLogger`, `uExternalLoggerRegistry`, `uExternalLoggerMigration`) — Issue #33

- Provider `ACLOG` on the durable path (Cloudlog shape). `TACLogClient` opens one TCP connection per job, sends `<CMD><ADDADIFRECORD><VALUE>…</VALUE></CMD>` + CRLF and the closing bare CRLF; the record's trailing CRLF is dropped and inner CR/LF become spaces. No reply is documented, so a fully written command is `doConfirmed` with marker `aclog:added` (a hand-off, as DXKeeper). Unreachable: `doRetry` 60 s (`ACLOG_NOT_REACHABLE`); failure after connect: `doUncertain`, paused (`ACLOG_SEND_REQUIRES_REVIEW`); edit or delete of a delivered contact: `ACLOG_EDIT_UNSUPPORTED` / `ACLOG_DELETE_UNSUPPORTED`.
- **`TExternalLoggerRegistration.DefaultPort`** (new optional `aDefaultPort`): ACLog 1100, DXKeeper 52001; `uExternalLoggersForm` moves a port still at the old provider's default when the provider changes. The legacy `EXTERNAL LOGGER = ACLOG` token migrates to an `ACLOG` definition. `LogQSOToACLog` deleted; `lt_ACLog` stays as settings vocabulary.
- Log4OM (#203) needs no provider: it takes the standard UDP contact broadcast (tested by NY4I); `contactreplace` handling is untested.

#### Platform and data (`uLCLFormHelpers`, `tools/trmaster`) — Issue #239

- `SelectListViewRow` owns the list-view selection write (fixes lost selections on gtk2).
- `trmaster_build.py` gates every name source through `valid_name` / `accept_name`; new `check_dta_names.py` (the shipped DTA holds 1368 invalid names of 64018).

---

## 5.0.x — November 2026

### 5.0.37 (2026-11-07) - NY4I

#### External loggers: ordered definitions, Club Log, grid editor (`uExternalLoggerConfig`, `uExternalLoggers`, `uClubLogClient`, `uDurableExternalLogger`, `uExternalDeliveryWorker`, `ui/lcl/uExternalLoggersForm`, `uExternalLoggerGrid`) — Issues #220, #226, #227, #231, #232, #233

- **Ordered definitions and Club Log REST delivery** (`81482493`): external loggers are named definitions with an ordered active list in the settings JSON, built through `uExternalLoggerRegistry`. The process-wide `externalLogger` is a composite (`uExternalLoggers`). Club Log (`uClubLogClient`, `uClubLogExternalLogger`) and WRL share the durable capture and worker code (`uDurableExternalLogger`, `uExternalDeliveryWorker`); DXKeeper registers through the same registry.
- **The Preferences grid is the editor** (#220): `uExternalLoggerGrid` adds an Add button, a popup (Edit, Send new QSOs, Move up/down, Remove), double-click and row dragging through the LCL's `goRowMoving` (Order is the fixed column; a hidden Id column keeps row identity). `TExternalLoggerConfig` gains `ActivePosition`, `SetActive`, `DisplayOrder`, `ApplyOrder`, `RemoveDefinition`, `NewDefinitionName`. The separate list dialog is gone; `uExternalLoggersForm` edits ONE definition. Editing no longer moves a logger to the end of the delivery order.
- **Enabled checkbox and Connection column** (#226): the "Send new QSOs" Yes/No column is now the Enabled column (`cbsCheckboxColumn`), one flag, membership of the active list. `uExternalLoggerService` adds `TExternalLoggerState` (Disabled, RestartNeeded, Idle, Sending, Retrying, Paused, Failed), `TExternalLoggerSnapshot` and the pure `DeriveExternalLoggerState`. The worker keeps busy/last outcome/halted under its own `FStatusLock` and `FillSnapshot` reads them without `TakeNotice`. A 5 s timer re-reads the State cells only while the page shows. Old failed or uncertain rows read "Idle (n uncertain, m failed)" and do not make a row Failed.
- **Each provider declares the rows it needs** (#227): the `lcf*` flag set is gone; `RegisterExternalLogger` takes a declarer that fills a `TLoggerFieldList` of `TLoggerFieldDescriptor` (key, caption, kind text/port/secret/choice, required, loader). WRL shows a key and a logbook NAME (`LogbookName` in the definition, display only, not in `DestinationFingerprint`); the list loads on a worker thread. `ExternalLoggerDefinitionError` reads the same declaration. The identity-pages-pagination sequence moved to `uWRLClient` (`WRLReadAccountId`, `WRLReadLogbooks`).
- **WRL setup dialog removed** (#231): TR4W no longer creates WRL logbooks. `uWRLSetupForm`, the setup-action machinery and `TWRLClient.CreateLogbook` are deleted. The reveal eye sat 500 px off its box because row panels are created at 170 px wide and then aligned wider, so right-anchored controls moved; rows are now left/top anchored and `uPasswordReveal` anchors the button to its edit.
- **Layout from measured sizes** (#232): `TExternalLoggersForm.FitLayout` (OnShow and after a provider change) replaces fixed 96-dpi constants, in the Edit QSO pattern. `ControlPreferredSize`, `DROPDOWN_CHROME_96` and `TextHeightInFont` moved to `uLCLFormHelpers`. The note text is `SLoggerEditorNote` (it said "restart" after #233 made that untrue). `uTestExternalLoggerEditorLayout` runs every provider at the default font, 14 pt and 144 ppi.
- **Enabled and order apply on Save, no restart** (#233): the set of services is fixed for the session (start-up builds one per saved definition; an inactive one owns no worker), so the dispatcher reads a list that never changes. `TExternalLoggers.ApplyConfiguration` (main thread) flips each switch and the order. Off always applies (no new handoffs, queued work stays); on applies only when `SettingsStamp` is unchanged, else the row reads "Restart TR4W to apply". Tested against the real `TQsoDispatcher` held inside a `SubmitOp`.
- **Peer review R1/R2**: `TWRLWorker.Notice` now runs the owner callback under `FNoticeLock`, so `ForgetOwner` waits for a call in flight and none starts after it returns. `RebuildScoreXml` (`uScoreBreakdown`) publishes only after a successful `CalculateTotals`, keeps the last XML and retries on a later tick; `CalculateTotals` closes its source in a `finally`.

#### HTTP transport seam, TLS trust and HTTP logging (`uHTTPDownload`, `uHttpTransport`, `uHttpTransportGeneric`, `uTLSTrust`, `uExternalDeliveryClient`) — Issues #221, #224, #229

- **Transport seam** (#224 S1a, `f671eed6`): `uHttpTransport` holds the contract (failure kinds, wire request/result, abstract `TPlatformHttpTransport`, `NothingSent`, a locked self-registering registry that logs `[HTTP] transport: generic`). `uHttpTransportGeneric` takes the `TFPHTTPClient` + OpenSSL path out of `uHTTPDownload`. Public names are unchanged; `RunTransport` is the one place that decides verify-or-not. Two kinds added: `hfTlsLibraryFault`, `hfVerificationUnavailable`. Found and pinned: the Get verbs follow a redirect although only 200 is allowed (`Test_AGetStillFollowsARedirect`). Design in `docs/HTTP_TRANSPORT_DESIGN.md` (staged S0-S5; WinHTTP, NSURLSession, Linux CA tiers).
- **Club Log and WRL classify by `NothingSent`** (#224 S1b): a deliberate, pinned change. One classifier, `uExternalDeliveryClient.ApplyNothingSent`. Three refusals that sent nothing no longer fall to `doUncertain`: verification unavailable (retry, 300 s), the bearer gate (retry and pause, `*_AUTH_POLICY`, now logged), plaintext or scheme-less URL (failed and pause, `*_URL_REFUSED`). A failure that may have been sent keeps its old answer. `uTestNothingSent` failed 46 checks before the change.
- **TLS trust** (#221 stopgap): `uTLSTrust.TrustBundlePath` is the one resolver (data directory, then the program's folder via the new `uAppPaths.BesideProgramFilePath`). `THttpRequest.TrustBundleMissing` and `TlsUnavailable` mark proven pre-request failures; both clients map them to `doRetry`, 300 s (`CLUBLOG_CA_BUNDLE_MISSING`, `WRL_TLS_UNAVAILABLE`, ...) and raise one operator notice per service per session (`SCaBundleMissingNotice` through `OperatorNotice`). `EnsureOpenSSL` is locked and retries a failed load after 30 s on Windows. HamScore now says "Not sent: cacert.pem not found (looked in: ...)". `Build-App.ps1` stages `cacert.pem` beside the build-out exe. The OS trust store is left to #224.
- **HTTP logging** (#229): every `[Download]` tag is `[HTTP]`; the three HTTP-layer loggers are `TR4WDebugLog.HTTP`. `MaskSecret` returns a fixed `********`; `ScrubSecret` works on raw and URL-encoded forms (`UnicodeStringReplace`, because `SysUtils.StringReplace` narrows in FPC 3.2.2). `RunTransport` writes one DEBUG line with the request sent (method, URL, headers, body, both secrets starred). Nothing received is ever logged. Existing log searches for `[Download]` stop matching. Tests: `uTestHttpSecrets`.
- **Wording**: CrashLog startup lines no longer say unhandled/exception; the radio reader says "link closed during read" for our own close.

#### Sweepstakes exchange parsing (`uExchangeTokens`, `TContestARRLSSBase`, `ParametersOkay`) — Issue #174

- **Rulings of 2026-11-04** (a long sequence of commits settled on this): a number touching a precedence letter (43M, M43, U12, A99, A99CT, U12WCF) is always the serial; the check is always exactly two digits and no path reads another width as one (`123A9CT` no longer reads check `9C`). "A99CT 5" and "A99CT 123" are refused with "Check must be two digits (5)". Two fields (`NumberFromBareWord`, `BadCheck`) replace the earlier serial-elsewhere mechanism.
- **Ambiguity**: `SweepstakesSerialIsAmbiguous` is true only for a standalone precedence with two bare two-digit numbers, or a check-then-section word followed by a bare two-digit number ("A 99CT 32"). The entry is refused with "Ambiguous exchange - enter 43M or 31M to resolve". In base order (serial, precedence, call, check, section) "43 M W1AW 31CT" and "32 A 99CT" log. `ProcessSweepstakesEntry` returns the kind of word it read, and the word cutting is one shared routine.
- **Missing parts say so**: `SExchangeNoCheck` ("Missing check (two digits)") and `SExchangeNoSection`, after no precedence and a mal-sent check. Message text only.
- **`TContestBase.RefusesCallFromExchangeWord`** (base: never), asked by `ParametersOkay` of the word the CALLSIGN UPDATE correction would take as the call, before it is taken. Sweepstakes refuses an exchange-shaped word whose letters are a section ("A99CT"). The seam is in `ParametersOkay`, so TRDOS is untouched; documented in `ADDING_A_CONTEST.md`.
- **Tests**: `uTestExchangeWordOrder` runs 638 orderings of 25 token sets (4,508 entries) against an independent reference model with 14 hand pins: 0 disagreements. The contest matrix was re-frozen for `ARRL-SS-CW` and `ARRL-SS-SSB` twice ("SS grammar rulings 2026-11-04", "SS missing check/section messages 2026-11-04"); only `err=` changed.
- **"Mult needs for" header** (#207): after a logged QSO the header read "18 UT" (check + section) because the remembered exchange was handed whole to `DomesticMultiplierHint`. `TContestARRLSSBase.DomesticMultiplierHint` now answers the section as `ScanSweepstakesExchange` reads it. Stored `domestic_mult` was always the section, so no rescore is needed.
- **NAQP and shared parsers** (#169, #170): name-first remains the rule; QTH-first is tried only for a domestic call, exactly two words, the second letters only and the first in the domestic file ("FL TOM", "DE TOM" now parse; "DE CA", "AL WI" keep the old reading). It is the engine parser, so SST and the Colorado, Locust and Minnesota QSO parties get it. NA Sprint already parsed; four shapes pinned (`uTestExchangeWordOrder`, `uTestContestParse`).

#### Mult needs header, needs strip and spot-comment multipliers (`LOGDUPE`, `LOGEDIT`, `LOGSTUFF`, `uCallsigns`, `uDXSpotParse`, `uContestBase`) — Issues #83, #207, #209, #213

- **Header names the multiplier key** (#207, `7bc6b28c`): `LOGDUPE.DomesticMultiplierOfRememberedExchange` maps the contest's hint through the domestic table (whole hint, else the LAST word that maps, else the hint unchanged). Measured first: 58 of 98 domestic-file contests showed a header that was not the QSO's multiplier. `DomStringParse` returns the key as the list spells it; `ShowDomesticMultiplierStatus` upper-cases it for display only. `Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest` walks all 98 contests and 12,956 aliases.
- **A bare field names the call** (#209): when the remembered exchange maps to nothing, the header names the call unless `TContestBase.UnmappedHintIsTheMultiplier` is true (`TContestYOTA` answers true; its age is its multiplier). IARU HF and WRTC hint '' for a zone-only text (`uDomesticKey.IsZoneNumberOnly`), so a remembered "8 " is no longer an HQ.
- **The contest decides what is a multiplier, not a length**: `TContestBase.IsValidDomesticMultiplier` replaces the two-character guard in `ShowDomesticMultiplierStatus` (a D7 leftover with no stated reason); a grid contest still needs two characters. MWC's needs strip asks the class (`MWCMultiplierFromCall`), and that letter now reaches every `DetermineIfNewMult` caller. MWC's letter still reaches no live header: two gates recorded on #209 (the `LogContact` `RXData.DomesticQTH <> ''` gate and logsubs2's `length(WindowString) < 2`) are untouched.
- **Prior contact's zone trumps the call's zone** (#213): `TCallsignEntry.LoggedZone` (most recently logged zone for a call), written only by `AddQSOToDupeSheets` so live, reload and rescore agree, read first in `GetMultArray`. Reaches the 14 CQ/ITU-zone contest classes (CQ WW, IARU HF, JIDX, CW Open, ...).
- **DX cluster spot section** (#83): new setting `CLUSTER SPOT COMMENT MULTIPLIER` (default off). A spot whose comment names a section or state the domestic file knows is coloured as a needed multiplier. Precedence: call history or log, else the first UPPER CASE comment word the file knows, else a `+NC` word, else no hint. `SpotCommentIsABeacon` is asked first (NCDXF, BEACON, BCN), even before call history. One shared `EditableLog.DetermineIfNewSpotMult`; `LogDupe.DomesticKeyOfQTH` returns the key as the list holds it. Tests: `uTestSpotCommentMultiplier`; 5000 hints cost about 31 ms.
- **`mo.dom` deleted**: a D7 leftover nothing loads (checked against every contest class, the matrix, `.dom` includes, `full.nsi`). Missouri QSO Party uses `missouri.dom`/`missouri_cty.dom`, unchanged.

#### IARU and ITU-zone contests (`uContestIARU`, `uContestBase`, `uContestFactory`, `PostUnit`) — Issues #222, #225

- **Same-zone point is the QSO's own ITU zone** (#222): `TContestIARU.CalculateQSOPoints` compared the received zone with `Station.MyZone`, which carries a stated CQ zone, so MY ZONE 5 scored W1AW 3 points instead of 1. It now reads `TContestBase.ScoringMyITUZone`: the QSO's recorded `my_itu_zone` (0 is unknown and never filled from live settings), else the new `TStationContext.MyITUZone` service. One answer, `uContestFactory.SessionMyITUZone`, replaces three copies of that rule (the service, `uLogStore.LogStoreCurrentMyFacts`, `PostUnit.ZoneSentForThisContest`). `uTestIARUScoring` failed 4 checks on the old code.
- **BSCI and what an ITU contest sends** (#225): `TContestBSCI` scores its same-zone point against MY ITU ZONE (WA7BNM ref 470, DXLog `BSCC.txt`). `ZoneTextSent` (`uContestBase`) sends the session's ITU zone when known, else the MY ZONE text; `SetUpRSTMyZoneExchange` takes the zone text as a parameter and no longer overwrites the CQ, S&P and F3-F5 messages with the CQ zone. IARU, OZCR-Z, OZCR-O and LZDX defaults use `SentZoneText`. OZCR-Z is NOT switched (no sponsor text in the tree); pinned by `Test_OZCRZStillComparesTheStatedMyZone`.
- **Other contest changes**: Minnesota QSO Party 2027 sponsor rules (#193): CW 3, Phone 2, other 0; multipliers once per mode (`cfMultByMode`); HF excluding WARC, CW and Phone only; in-state counties map to `Mn` with 65 per-mode multipliers and a "1 DX" domestic key; `uTestContestMinnesotaQP` (10 tests). The contest matrix record was re-frozen "MNQP 2027 rules". WSJT-X FST4 and FST4W are named modes (#173): `eFST4`, `eFST4W` appended to `ExtendedModeType`, ADIF export writes `MFSK/FST4` and `MFSK/FST4W`, and the vendored ADIF validator gained a marked patch recorded in `VENDORED.md`.

#### Open Log, New Contest, startup and focus (`MainUnit`, `uNewContest`, `uOpenLogRelaunch`, `uNewContestHostArea`, `uProgramMain`, `uMainForm`) — Issues #217, #218, #219, #228

- **File > Open Log... relaunches** (#218 S0): `MainUnit.OpenAnotherLog` refuses while a radio is keyed or CW is being sent (checked before and after), then `RequestRelaunch` and `ExitProgram(False)`. `tr4w_ShutDown.StartRequestedRelaunch` starts the child after `LogStoreClose` and before the logger is freed. The child gets `--wait-for-instance=<pid>`; `uProgramMain.WaitForRelaunchingInstance` retries the single-instance mutex for up to 10 s. `uOpenLogRelaunch` (no LCL) holds the refusal, argument building (`--settings` and `--lang` carried; headless switches dropped), and the one-shot request.
- **The child inherits no handles; an AppImage starts itself**: `TProcess` inherits handles by default, so the child would have kept every open socket. `uPlatformProcess.RunProgramIndependent` starts with `InheritHandles` False (`Launch` takes the flag, default True). `RelaunchExecutable` starts `$APPIMAGE` when set, since `ParamStr(0)` is under a temporary mount.
- **The startup New Contest dialog replaces the file picker** (#228): `uNewContest.RunNewContestDialog(mode, openContest, out file)` writes no global; `ShowNewContest` wraps it. `TfrmNewContest.Mode` (`ncmStartup`/`ncmSwitchContest`) only retitles. `uOpenLogRelaunch.PlanOpenLog` decides in order: Cancel, already open, new contest, `.db` or `.cfg`, refused. A NEW CONTEST IS NOT CREATED IN THE RUNNING PROCESS: its queued choices go to a hand-off file (`uNewContestCommands.SaveNewContestChoices`, in `uAppPaths.WritableSettingsDir`) and the child loads it through `--new-contest-from=<file>` (`NewContestHandOffFailed`). Last Contest is hidden when it names the open contest. `uDialogs.OpenFileDlg` gains a string overload with an initial directory.
- **New Contest host area** (#217): a QSO party asks "I am in <area>", then a county list. `TContestBase.DescribeNewContestHostArea(out TNewContestHostArea)` states the row, area, host states and county file; ticked, the row is MY COUNTY (a `csDropDownList` of the county file's keys); unticked, MY STATE must be a US state, province or DX. British Columbia, Ontario, Quebec and IN7QPNE state False with reasons. The 7QP carries `HostStates` (its eight, from `SEVENQP_COUNTY_STATES`). New leaf `uNewContestHostArea`; `uTestNewContestHostArea` (449 checks, with a registry walk).
- **Startup flashing** (#219): `OpenTR4WWindow` gains `aTakeFocusBack` (False from the tool-window restore: one activation per window, not two). The activation raiser (`TActivationRaiser`, `uMainForm`) is armed by `ArmActivationRaiser`, the last statement of `RestoreToolWindows`, in a `finally`, so a window that raises while opening cannot leave it unarmed for the session. Coming back to TR4W raises every visible tool window and then the main window (LCL calls only, no HWND; `uTestActivationRaise`).
- **Headless**: `SaveConfig` returns without writing when `tSilentExport` is set; `StartExternalLoggerFromSettings` had been rewriting the corpus's tracked `tr4w.json` on every `/EXPORT`. `ReportSymbolState` logs the executable's full path at startup.
- **Removed**: "Synchronize time on all computers" (a permissions issue: one station set every other's clock): the Net-menu row, Ctrl+Alt+T, `SendTimeSyncToNet`, `dmTimeSyn`, `sAllowTimeSynchronizing`, `TNetTimeSync` and three strings. `NET_TIMESYN_ID` (1070) and its 20-byte frame stay as a recognised no-op, because the framing has no length prefix and an unknown id wedges the link; the protocol version was not bumped. `netprobe --case time` rewritten.

#### Preferences rework, tooltips and tab order (`ui/lcl/uPrefsForm`, `uCommandHelp`, `uPrefsPlacements`) — Issues #235, #216

- **The More settings page is retired** (#235): all 71 former keys plus the band plan Edit... action sit on a task page (new leaves: Operating > Entry and dupe checking, Operating > Messages, Band Map > Window and tuning, DX Cluster > Spots and console, Appearance > Log display, Contest > Printed log, CW Settings > Speed and characters, and a top-level Files and updates). Stored keys and command names are unchanged. One UI-owned `TPrefsPlacements` table drives construction; a second home for a key is refused and building logs an Error for any setting without exactly one control. `NAV_MORE` (tag 30) deleted. `uTestPrefsPlacement` builds the real window.
- **FREQUENCY POLL RATE is per radio** (#235 step 3): a field of the radio definition (10..1000 ms, default 10) on the radio editor's Advanced tab. `uRadioPolling` reads it for the serial poll interval and the loop sleep (HamLib keeps 50 ms); every radio is seeded once from the old global; a `.cfg` or ini line is accepted and not applied; Save re-applies via `TAppliedRadioSnapshot.SameAs`. `ClampFrequencyPollRate` guards unreached slots. `ADDING_A_SETTING.md` gains a worked example.
- **Each setting's help text is its tooltip**: new leaf unit `uCommandHelp` reads `help/help_<code>.po` (own reader: LazUtils `TPOFile` drops entries with no `#:` line), falling back language, region-less language, English; `ll_RR` first so `help_pt_BR.po` and `help_zh_CN.po` resolve on Linux. 13 tests, including a pin that every registered setting has help or is in `KNOWN_HELP_GAPS`.
- **Tab order**: `TabOrder` follows reading order on every Preferences page and six other forms (UDP destination editor, Server log, Radio editor, Radio panel, Edit QSO). `Lint-TabOrder` (`tools/lfm_taborder.py`, ratchet `build/lint-taborder.txt`) fails a form whose order disagrees with its layout; the main window remains in the ratchet.
- **QUICK QSL**: one row for one setting (`QuickQslCw1` has three names, each had been registered as its own row). A test pins that no two registered settings share a property path (`PathForCommand` made public).
- **Restart audit**: WSJT-X BROADCAST PORT now binds the saved port (it always bound 2237); BAND MAP SIZE font reapplied in `LayOutGrid`; BAND MAP ITEM HEIGHT/WIDTH/SIZE no longer flagged restart; `COLUMN DUPESHEET COLOR` and `RADIO TCP SERVER PORT` retired (an old line is accepted and ignored; the empty `TRadioServerSettings` class goes). Restart captions state only what waits.
- **A combo row's identity lives in the row** (#216 stage A and B): the shadow tag list (`TComboTags`, `TagsOf`, `SyncedTags`) is gone; the tag is a `TItemTag` in the row's own `Objects[]` slot, owned by the control. Five raw clears were repointed to `ClearComboItems`. The `TListView` first-selection loss is traced to the LCL (`customlistview.inc`, `SetSelection`) and pinned in `uTestAltPRows`, not worked around. Telnet console and `TFlowGrid` left open.

#### Grids, Edit QSO and Search Log (`uColumnWidthStore`, `uLogGrid`, `uEditQSOForm`, `uLogSearch`) — Issues #226, #230, #232, #234, #237

- **Columns fill their frame, headers drag, widths are remembered** (#234): a `columns` section in `settings/tr4w.json` beside `windows` (grid, column token, width at 96 dpi) through `uColumnWidthStore`, covering B4 list, View/Edit Log, Search, Server log, External logger and Colours. The main log keeps per-contest widths in the contest database; its `COLUMN WIDTH` rows had been rejected as "an action, not a setting" because they went through `CFGCommandValueAsString` first. `TLogGrid` fills the full client width and re-fits after a drag. `FillGridFromColumn` is one helper for External logger and Colours. Dead `MainUnit.SaveColumnWidthToConfig` and `VC.ColumnWidthOverride` deleted.
- **A permanent vertical scrollbar** (`39b8e813`): `grids.pas` runs the column fill BEFORE the automatic vertical bar changes `ClientWidth` and `WMSize` returns early while `gfUpdatingScrollbar` is set, so a 17 px gap or clipped column could appear (five CI failures). `FillGridFromColumn` sets `ssVertical` first, as `TLogGrid` already did.
- **Edit QSO from measured widths** (#237, macOS): the Band/Mode combos and date picker are AutoSize and cocoa clamps a read-only drop-down to 38 px, so `MinWidth` is what holds. `uEditQSOForm.FitLayout` sizes the main fields (16 x 5) and the station group (2 x 8) from widest label, longest item plus a chrome allowance and preferred size. `TextWidthInFont`/`WidestText` lifted into `uLCLFormHelpers`. Also a real bug: `LoadQSOIntoEditForm` added every band and mode on EVERY open, so reopening listed them repeatedly and Save could write an out-of-range band. `FillBandAndModeLists` clears first.
- **Search Log** (#230): `CouldBePartOfACall` (call characters, at least one letter and one digit) gates the seed, `SearchSeedFor` picks the call entry or the last escaped call; the Callsign box uses `TextHint` (`SLogSearchCallHint`). With an empty box the Band/Mode/Operator lists come from `TLogSearchFacets` / `ReadLogFacets` (read once per open, `InvalidateLogFacets` after a logged or edited QSO, never per keystroke). A blank operator and `NoMode` are no longer listed.

#### K4 panadapter and display state (`uSpectrumTypes`, `uK4DisplayReport`, `uPanadapterForm`, `TK4Radio`) — QK4 handoff

- **One pixel/bin/Hz mapping** (`01cefa14`): `SpectrumBinsPerPixel`, `SpectrumColumnBins`, `SpectrumColumnHz`, `SpectrumHzToPixel` (no LCL) replace four inline copies. A probe over 15,994,100 columns found 0 differences from the old trace arithmetic; `FreqAtPixel` now uses the trace's Double bins-per-pixel. `uTestSpectrumMapping` (12 tests, 167 checks).
- **The radio owns its display defaults**: `TSpectrumDisplayDefaults` and a virtual `SpectrumDisplayDefaults(source)` on `TFactoryRadioBase`; the base returns a deliberately invalid record, the K4 and the Icom family (gated on `rcSpectrum`) return the old values; the .lfm scale slider no longer holds the K4's numbers. `SpectrumScaleNeedsReset` is a pure decision.
- **The K4 parses and holds its display state**: `uK4DisplayReport` (`#REF`, `#REF$`, `#SCL`, `#WFH`, `#HWFH`, `#WBS`, `#AVG`, `#FPS`, `#AR`, plain `#WFC`), hand-written number parsing because `StrToIntDef` takes `$` as hex. `TSpectrumRadioState` carries a known flag per field and a `Generation` counter. Reads at link-up only; TR4W never writes a value (`uTestRadioSocketNoRead` unedited).
- **Crop pan A to `#SPN`** (`8c002eaf`): K4 frames carry about 40 pad bins plus 2-3 roll-off bins per end, which drew as a flat line and a dark waterfall stub. `SpectrumCropCentred` crops in 750 Hz steps; `K4_EDGE_GUARD_BINS = 49`. `uTestK4SpectrumCrop` (884 assertions, fixture `k4pan-tiers-sample.bin`). The 2026-08-25 "render the full 192 kHz" decision is marked reversed for the K4.
- **Follows the LCD** (`c9a38283`, `483b35bb`, `f4584e87`): the window follows `#WFH`, `#WBS`, `#WFC` and ignores the external-monitor `#HWFH/#HWBS/#HWFC`, through `TSpectrumLiveDisplay` and a virtual `SpectrumLiveDisplay`. New Blue palette (index 5, `PALETTE_BLUE`). The trace bottom is the rig's `#REF` when stated; a row keeps the reference it was captured with. `#SCL` moves the scale slider (`SpectrumRadioScaleChanged`, `SpectrumClampScaleDb`, `SpectrumScaleAfterReport`) and TR4W never writes it. `TK4Radio.Connect` no longer clears display state on reconnect.

#### Pointer audit (issue #89: P9, P13, P16, class-not-record conversions) — `docs/POINTER_AUDIT.md`

- **P13 (New/Dispose and TList-of-pointer removed)**: `postunit` report arrays became module arrays (2.4); the WAE QTC table `QTCDataArray` is a module array (2.5; the disagreement between `LogCfg` and `EnsureQTCDataArray` caused the 2026-09-01 access violation); the K4, Flex and Icom discovery units return dynamic value arrays (2.7); `THamLibDirect.FUrgentQueue` is a `THLCommands` array (2.8).
- **Icom LAN TX history was a live race** (D8): `TIcomTxHistory` is now a fixed ring of `TSeqBufEntry` under a leaf `TCriticalSection`. The old two TLists of New'd records were written from several sender threads and read by the Indy listener with no lock; a threaded test crashed the old code ("List index (500) out of bounds"). Never seen on the bench because the capture held no retransmit request; a lossy-link soak is queued. Seen, not changed: `FSendSeq` is incremented outside any lock.
- **P9 (`Objects[]` and `Pointer(key + 1)` removed)**: Alt-P rows are `TAltPItem` with a typed `Key` (via `OnCreateItemClass`); Search Log filter rows use typed `FBandRows`/`FModeRows` arrays; DX cluster console lines point at one form-owned `TConsoleLineKind` per kind; the three `TFlowGrid` windows carry typed cells the grid owns (`TDupeSheetCell`, `TMasterCell`, `TRemainingMult`), and its PtrInt API (`AddItem`, `TagAt`, `OwnsCells`) is gone. The faded fill of a worked multiplier uses `Canvas.GradientFill`, not `uGradient.GradientRect(Canvas.Handle, ...)`.
- **P16, 5.5, 5.6**: `TF.TEnumLinesFunc` is `procedure(var aLine: ShortString)` (9 call sites, 8 callbacks; the uncalled `uTelnet.EmunTRCLUSTERDAT` deleted); `ShowEditMessage(const aRow: integer)`; `ApplyLoadedParks(aParks: TStringList)`.
- **Class, not old-style object** (6.2, 6.3, 6.4, 6.6): `DupeAndMultSheet`, `EditableLog`, `CallDatabase` and `PacketObject` are classes created in `initialization` and freed in `finalization`. `PacketObject` was kept, not deleted (TNC over serial is a supported option). `C6-object-type` in `src` went 6 to 2.
- **Tests first**: `uTestPostUnitReports`, `uTestQTCCounts`, `uTestIcomTxHistory`, `uTestAltPRows`, `uTestLogSearchFilters`, `uTestTelnetConsoleKinds`, `uTestFlowGridCells`, `uTestEnumerateLines`, `uTestLogPack`, each green on the old shape and unchanged after. `Count-LiveMove` ceiling 437 to 430; narrowing ceiling 1210 to 1191 over the release.
#### CW thread, WinKeyer reader and DVK no longer touch the UI (`uMainThreadWork`, `uAppTimers`, `LogCW`, `uWinKey`) — Issue #132

- The CW thread, WinKeyer reader and DVK playback did UI and `TTimer` work directly (`tStartAutoCQ`, `BackToInactiveRadioAfterQSO`, `AttachThreadInput` + `ReturnInCQOpMode`). They now request four coalesced main-thread jobs in `uMainThreadWork`: `mtCWMessageEnded`, `mtCWAutoCallTerminate`, `mtWinKeyerSendEnded`, `mtDVPMessageEnded`, each as the thread's last statement. `AttachThreadInput` is deleted.
- **AUTO CALL TERMINATE** is the risky move: `ReturnInCQOpMode` clears `tAutoSendMode` before appending the exchange, so the thread waits on `CWAutoCallTerminatePending` (a 2 s deadline only while the job has not started) rather than drop PTT early.
- **Behaviour change, measured**: the LCL's Win32 `CreateTimer` is `SetTimer(0, 0, ...)`, a timer owned by the calling thread, so an auto-CQ timer armed by those threads could never fire; auto-CQ may now repeat. `uAppTimers` logs a timer started or stopped off the main thread (Error, never raised). Three new tests give 11 failures against the pre-change units. Bench checks are the top section of `BENCH_QUEUE.md`.
- **Related**: DVK volume and recording menu items open `ms-settings:sound` through `OpenSoundSettings` (`uPlatformProcess`) instead of the missing `SNDVOL32.EXE` (#171; hidden off Windows).

#### Corpus fixtures, contest matrix and re-freezes (`tr4w/test/corpus`, `corpus-lib.sh`) — Issues #195, #206

- **Matrix runs with an empty vault** (#195): `/MATRIX` installs the in-memory test vault; the real Windows Credential Manager had been writing the WRL API key and HamScore password into every record as setting lines. `matrix_check_no_credentials` fails any record carrying a key containing the whole word KEY, PASSWORD, SECRET or TOKEN (KEYER does not match), prints names never values.
- **Corpus scripts read the corpus's own settings** (#206): `test-contest-factory.sh`, `freeze-rescore-baseline.sh`, `test-rescore.sh`, `test-cfg-not-needed.sh`, `test-store-recovery.sh` and `import-set.sh` pass the tracked fixture through `corpus_settings_win`. `freeze-rescore-baseline.sh` no longer passes the deleted `/NOFACTORY`. `corpus_fixture_guard_start/_check` (sha256) fails a run that dirties the fixture.
- **Fixture holds the station grid only**: `settings.My` carries `EL88` and nothing else (a headless `--settings` run reads only the `settings` section, which is why every factory-gate Cabrillo lacked `GRID-LOCATOR`). State, Zone and Name stay out, measured one at a time (README "The settings fixture").
- **Re-freeze `iaru_hf_2026_ny4i` and `general_qso_2026_w1aw4`**: their baselines held the developer's MY STATE, MY ZONE and MY NAME. iaru_hf CLAIMED-SCORE 16 to 12 and sent `59 FL` to `59 8`; general_qso `59 TOM FL` to `59`. Per-set reasons in `REFREEZE_NOTES.md`. Factory gate: 13 identical (was 1). Matrix re-frozen for Minnesota and the two SS records.
- **Test hygiene**: `ClearScoreTotals` replaces three repeated `FillChar` clears in the UDP datagram test; a `TBackupCopier.RunWorker` CI flake fixed by clearing the busy flag after the outbox delete and the reports, in a `finally` (`WaitUntilSettled` is a test hook only).

#### i18n, Weblate and catalogue cleanup (`tools/i18n`, `i18n/*.po`, `tr4w_languages.res`) — Issues #153, #158

- **115 duplicate entries removed** from the tr4w catalogues (#153): `po_dedupe.py` keys on (msgctxt, msgid); `msgfmt -c` passes all 21 files. Survivor rule: has text, then reviewed, then `uappstrings.*`, then `unit:identifier`; no reviewed entry became fuzzy.
- **Invariant names**: `pofile.INVARIANT_NAMES` is the one list of terms never offered for translation (`po_backfill`'s copy is gone); 388 entries removed, plus four reviewed ones (mn/ro `SCP`, pl `X-QSO` and `SH/50`). `mt_seed` takes the accelerator `&` out before sending and drops a draft that fails the new check; `po_lint` reports two `&` in one translation. `mt_seed --only <identifier>` added.
- **Dead strings and the generated unit**: `TC_M`, `TC_S`, `TC_MS`, `TC_MODIFIED`, `TC_TIMEDIFF` and `TC_DIFVERSION` removed from the lang tables, `tr4w_laz.pot` and all catalogues; the 11 hand-added `SEditQSOMy*` strings moved to `uAppStrings`, so `uTR4WStrings.pas` is `pas2res` output again (a second run is byte identical). The time-sync strings went with that feature. Issue #158 stays open for 30 invariant captions.
- **Lost line breaks** (`d2bf7a3a`): LazUtils' `.po` reader (`lazutf8.pas:1044`) decodes only `\t`, `\n`, `\"` and `\\`, so `\r` in eleven `TC_` messages became an "r". `Make-LanguageRes` now rewrites `\r\n` and `\r` to `\n` in the shipped copy only and fails if a `\r` escape survives; `po_lint` and `mt_seed` treat CR, LF, CRLF and LFCR as one class. `Test_ALineBreakSurvivesTheEmbeddedCatalogue` failed 326 times against the old `.res`.
- **Help catalogues**: `ini2po.py` merges instead of rebuilding (the old behaviour would have wiped 552 machine drafts and defuzzed 25 entries); the ini files are read-only; new `help_<code>.po` for da, el, fi, ja, ko, mn, pt, pt_BR, sr, sv, zh_CN; `mt_seed --catalog help` masks command names. `full.nsi` installs `help\*.po`.
- **Weblate**: Spanish and Portuguese (Brazil) merged (PRs 154, 157 superseded, 161, 162); `tr4w_languages.res` and `.inputs` regenerated after each merge because the stamp must match. Restart captions merged into all 21 catalogues; new resourcestrings from this release were added fuzzy (additions only; `po_lint` 395 before and after).
- **Mnemonics added then removed**: `uMnemonics` (`AssignMnemonics`, stage 1), `uMnemonicsLCL` (capability gate, stage 2) and Alt+letter on every main-menu submenu (stage 3) were built and then reverted (`30e15bc4`, NY4I does not want `&` mnemonics, only the Alt+K ShortCut keystrokes). Kept: `DisplayedText` (now in `uCaptionText`, strips a CJK `(&X)` group and `&`), the shared `MainUnit.RadioWindowTitle`, and the `uQTCSendForm` `&&` width fix. The decision is recorded in `ACCELERATOR_SHORTCUT_PLAN.md`.

#### Window focus and housekeeping

- **Main window above tool windows**: every tool window is owned by the LCL's hidden application window and Windows raises an owner's windows as a group, so the ownerless main form was left behind. `TActivationRaiser` raises tool windows then the main window on each switch INTO TR4W; nothing while a modal is up; a one-second echo guard stops gtk2 treating its own raise as an arrival (`uTestActivationRaise`). Cost: clicking a tool window from another program brings the main window over it for that first click.
- **Lint-NulTerminators** and the hand-written NUL terminators: eight places wrote `#0` one past the end of a `ShortString` (`ParametersOkay`, `PutCallToCallWindow`, `logdom`, `LogCfg` x2, `uStations`, `uTelnet`, `uEditMessage.DeleteEscapeChars`); each was read before deletion.

---

## 5.0.x — October 2026

### 5.0.33 (2026-10-24) - NY4I

#### Clear Log backs up first and leaves the `.TRW` alone (`src/MainUnit.pas`, `src/uLogStore.pas`)

- **`LogStoreBackupBeforeClear`** takes a verified `LogStoreBackup` snapshot to
  `<log> before clear yyyy-mm-dd hhnnssZ.db` (name rule: the pure
  `LogStoreClearBackupFileName`). A failed backup aborts the clear with an Error
  line, a quick display and a modal warning.
- **D7's `ReplaceLogByServerLog(False)` and the `.TRW`-to-`.imported` rename are
  removed from `ClearLog`.** With no `.TRW`, the D7 copy failed for all 1000
  `LOGBACKUP_nnn` slots. A `.TRW` is imported only when the `.db` is absent, so a
  clear, which keeps the `.db`, never needed either.
- **`[ClearLog]` started / backed up / finished lines** time each step (backup,
  clear, restart reset, reload, stations, station status).
- **`TLogStoreBackup.SnapshotTo` commits before `VACUUM INTO`.** sqldb leaves a
  read's transaction open, and SQLite refuses VACUUM inside one, so the periodic
  BACKUP LOG had been failing. It refuses while a batch is in progress.

#### Empty domestic list reported only when the set-up claims one (`src/trdos/zonecont.pas`, `src/trdos/fcontest.pas`)

- `FoundContest` records `ContestSetUpStatesDomesticCountries` (a US QSO party, or
  `DescribeSession`'s `DomesticCountryCount > 0`) through
  `TDomesticCountryList.RecordContestSetUp`. `ClaimEmptyReport` stays silent while
  the set-up stated none, and `Create`/`Clear` reset it. Reached in CQ WW through
  the band map's need-multiplier pass after a clear.

### 5.0.32 (2026-10-23) - NY4I

#### NEQP tests follow `.dom` includes themselves (`test/unit/uTestContestNewEnglandQP.pas`)

- 5.0.31's Linux job timed out at 45 minutes, blocked in `gtk_dialog_run` on the
  queued "could not find this file" warning for an `INCLUDE FILE` that resolved
  under the test directory. The test now splits each shipped `.dom` at its
  includes and reads every segment through the real `ReadDomQTHFile`, raising on a
  missing file instead of letting `UnableToFindFileMessage` queue a modal.

### 5.0.31 (2026-10-23) - NY4I

**The contest factory reaches `main`** (versions 5.0.27-5.0.30 were untagged test
builds). Design: `docs/CONTEST_OWNERSHIP_DESIGN.md`; staged plan:
`docs/CONTEST_FACTORY_M10_PLAN.md`; procedure: `docs/ADDING_A_CONTEST.md`
(rewritten checklist-first, 1310 to 625 lines). Every stage was gated by the
contest matrix (`test/contest-matrix/`, M0), which freezes every registered
contest's parse, score, totals and export. A record was re-frozen only with the
reason stated.

#### Migration M0-M11 (`src/contestFactory/`, `src/trdos/logstuff.pas`, `fcontest.pas`, `logedit.pas`, `postunit.pas`, `src/uADIF.pas`, `src/MainUnit.pas`)

- **M1** identity (ADIF `CONTEST_ID`, Cabrillo `CONTEST:`, friendly, WA7BNM and
  QRZ.RU ids) through `ContestIdentity`. Seven hand-written fallbacks collapse into
  the class getters. **M2** the log stores only what the operator stated; setup
  reads the class. **M3** `ScoreQSO` is the one scoring entry; `TContestFixedPoints`
  retires. **M4** each contest formats its own export; `FormatsExchange` is gone.
- **M5a** `ApplyADIFImport` per contest after a contest-blind general pass
  (`TADIFRecordTemps`), so tag order no longer matters. **M5b**
  `ParseReceivedExchange` per contest; invalid stations are refused.
- **M6** `FinalScore` over `TScoreTotals` / `TLoggedQSOView`, with the NC, Salmon
  Run and Idaho bonuses. **M7** `DescribeSession` for all; 79 classless contests
  gain classes. **M8** multiplier rules are declared; an off-band QSO touches no
  dupe or need-mult. **M9** displays and reports ask the contest; the New Contest
  list shows display names.
- **M10 S0-S9** `ContestsArray`, `ContestsBooleanArray`, `QSOParties`, LOGSTUFF's
  legacy scoring case and `QSOPointMethod` are deleted. `Lint-NoContestTables`
  gates it. The seven contest-rule settings join `RETIRED_COMMANDS`. A contest
  session object holds the multiplier and exchange kinds.
- **M11** the four multiplier-kind enums (`PrefixMultType`, `DXMultType`,
  `ZoneMultType`, `DomesticMultType`) are deleted; each class states its keys,
  received-field list, ADIF sent exchange, Cabrillo columns and parser.
- **Q108** a contest registers by string id (`RegisterContestById`); the
  `ContestType` enum is frozen (`Lint-FrozenContestNumbers`); a contest is a
  one-byte handle in memory; adding one moves no hand-maintained count. A by-id
  contest is refused on multi-op (`ContestCanUseMultiOp`), and its UDP
  `<contestnr>` is derived.
- **Q98** `UsesBand` / `UsesMode` on every class (no inherited default).
  `QSOIsXQSO` = the operator's flag OR the contest's band/mode rule, derived and
  never stored.
- `Lint-ContestNameTests`: shared code may not grow a contest-name test.
  `docs/CONTEST_RULES_OUTSIDE_FACTORY.md` is generated by
  `tools/contest-rules-inventory/generate.py`.

#### Contests added or re-modelled (`src/contestFactory/`, `target/dom/`)

- New: Georgia QP (by id), Delaware QP, Nebraska QP (rare-grid bonus from each
  QSO's recorded grid), URC DX RTTY, IN7QPNE (a composite over four component
  instances, routed by the worked county's party), Idaho QP, POTA, UA4W
  Championship (`MyCQZone`), RSGB 1.8 MHz.
- Current rules: NEQP (`NEWEQP`; `NEQP` is a permanent read alias), Salmon Run,
  New York, Missouri peak-hour bonus, Russian DX 2027, RADIO-YOC phone only, RTC
  2026 (once per band per mode; serial 0 refused through the new
  `LoggedQSORefusal`), CQ WW CW `ZoneInitialExchange`, `MinimumOffTimeMinutes`
  (CQ WW 60), VHF and Stew Perry require the grid (Q115), night rules read
  `tSysTime`, Idaho dormant-county table by `LogContestYear`.
- Names: ADIF 3.1.7 ids with `FormerADIFContestIds` on import; AADX-CW/SSB;
  NRAU-CW/SSB; Q53's 24 display names. Retired from the list (enum, spelling and
  class kept): FISTS, QCWA Golden, WWL, XMAS, Locust.
- Data: `brazil.dom` codes are the multiplier (RN/RS split; GO, FN, HQ added), EU
  DX, New England's 68 state-first keys, `prov12.dom` shipped. `full.nsi` ships
  `target\dom\*.*` by wildcard.
- `RefuseDomesticQTH`: one routine, the historical stem plus one reason, the full
  sentence in `tr4w.log`.

#### The log (`src/uLogStore.pas`, `uLogRepository.pas`, `uLogSchema.pas`, `uLogSource.pas`)

- **Schema 3**: nine `my_*` columns. Each QSO records our station at log time;
  import reads and export writes MY_ tags; stored QSOs score from their own grid
  (about a dozen distance contests rescored from today's grid before); peers'
  QSOs store no invented sent exchange. **Schema 4**: `message.edited`, so
  Alt-P edits survive a restart (Q113).
- Staged `.TRW` migration (`<log>.db.importing`, published by rename only when
  complete and with no sidecars); all-or-nothing ADIF import; no-mint rescore.
- A write waits for its commit (prepared statements had run in autocommit after
  any Commit); survive SQLite's own rollback.
- Reads resolve columns by position (`TQsoColumn`; FPC's `FieldByName` was a
  linear upper-casing scan, about 190 us/row) and skip sqldb's per-Open index
  probe. Rescore is one cursor and one transaction.
- CATEGORY-ASSISTED/-BAND/-MODE/-OPERATOR are one config row each (Q61). An
  append always inserts; the rebuilt-from-`.TRW` branches are gone.

#### ADIF and Cabrillo (`src/uADIF.pas`, `src/uCabrillo.pas`, `src/trdos/postunit.pas`)

- **ADIF 3.1.6 MODE/SUBMODE** through one complete table (`ADIFModePairs`), so a
  new mode fails to compile. `tools/adifvalidator/` (K1MU, vendored) gates the
  corpus, the round trip and the matrix; any Compliance error fails.
- `EmitADIFReceivedFields`: the class decides which exchange fields export (8.2w).
- F25/F27: five contests' `STX_STRING` was "Error generating my exchange"; export
  errors are reported, not swallowed. POTA DXCC from the worked callsign
  (generated `uDXCCEntities`).
- TR4W re-imports its own export; a POTA park in `SIG_INFO` only imports.

#### Integrations and networking (`src/uWSJTX.pas`, `src/trdos/logsubs2.pas`, `src/uNet.pas`, `src/uExternalLogger.pas`)

- WSJT-X CQ, STATUS, CLEAR and LOGGED handling moves to the main thread; the
  listener read the dupe and multiplier sheets the main thread mutates.
- N1MM contact XML `<mycall>` restored (a blanket rename had rewritten the
  literal); `uTestUDPContactXml` pins the tags. The score XML sends the ALL rows
  and per-mode totals (Q109).
- UDP, N1MM RadioInfo and the DXKeeper link use `ResolveADIFModeSubmode`.
- `PeerRecordInOurContest`: a peer's QSO from another contest is refused and logged (Q110).

#### Pointer audit #89 (`src/trdos/LOGK1EA.pas`, `logscp.pas`, `src/uSpots.pas`, `src/uDXSpotParse.pas`, `src/trdos/zonecont.pas`)

- The CPU keyer's element ring is a field (nil write and leak gone; Esc and
  Backspace no longer wrap into stale CW). SCP cells, the spot store, the sorted
  list, the multiplier object, the callsign list and the domestic country list
  are classes. Typed CQ/NEW markers replace an integer pun that misread a reused
  record. Untyped buffers become open arrays (the framer no longer reads past a
  short buffer). Thread starts are typed; 64-bit truncation is gone. The
  Move/FillChar counter gates at 466.
- F22: `BestTwoLetters` read an unwritten slot, so a TRMASTER "JA" lookup depended
  on the previous call. F6: the DOK hint returned stack residue.

#### Radio and UI (`src/trdos/logradio.pas`, `src/uRadioConfigStore.pas`, `src/ui/lcl/uNewContestForm.pas`)

- `ShutDownRadioInterface` clears the slot's status.
  `TCIRadioUsingServerPort` names the TCI radio that already holds the server's
  port.
- New Contest: a search `TEdit` over a plain `TListBox` (inactive contests
  hidden); the Last Contest button reads `uLogFileFacts` / `uLatestContest`; the
  log list is a grid; the title has a single writer again.

#### Build, test and i18n (`build/`, `test/`, `i18n/`, `tools/i18n/`)

- Checked unit-test gate (`-gt` + heaptrc, `Build-Tests.ps1 -Checked`). It found
  `FillChar(x, SizeOf(x))` on a virtual old-style object (`SizeOf` goes through the
  VMT).
- `block-stdin-readers.py` blocks heredocs and a bare `cat`. Corpus scripts no
  longer delete `target/*.LOG`. Lints skip worktrees. The macOS
  bundle step fails loudly, and release jobs gate the language `.res` (#90). The
  CI runner service runs as LocalSystem.
- The build regenerates `tr4w_languages.res`; `pofile` round-trips losslessly;
  `po_merge` stops duplicating; no English catalogue; strings missing from every
  catalogue merged and machine-seeded as fuzzy. Two reviewed Spanish typos fixed
  with approval (Q130).

---

## 5.0.x — September 2026

### 5.0.26 (2026-09-28) - NY4I

#### macOS icon (`build/build-unix.sh`, `res/`)

- A `.icns` is built at sizes Finder renders, and `CFBundleIconFile` is set. There
  had been no `.icns` at all, so Finder showed the generic placeholder while the
  Dock used the LCL's run-time icon.

#### A status panel names its subsystem (`src/uPanelUpdate.pas`)

- `StatusSubsystemName` supplies `RC_TELNET` / `RC_NETWORK` ("DX Cluster",
  "Network") to the existing prefixes, measured in pixels: the longest string
  fills the 187 usable pixels exactly.

### 5.0.25 (2026-09-28) - NY4I

#### A step may only withhold its own artifacts (`.github/workflows/release.yml`)

- `TR4W_PKG_IDENTITY` was unset, so the `.pkg` stage failed and took all four good
  macOS artifacts with it. The identity follows `TR4W_SIGN_IDENTITY`'s pattern.
- A CLAUDE.md audit of nineteen claims, the worst a dead reason that
  `FullBuild.ps1` printed to the operator.

### 5.0.24 (2026-09-28) - NY4I

#### Log level follows rate, not importance (`src/uIcomNetworkTransport.pas`)

- **Per-packet is TRACE.** `SEND ENTER`/`SEND EXIT` fired on every UDP send. Every
  other `Debug` line in the unit is a lifecycle event -- handshake step, state
  transition, disconnect stage, timer retry -- so the two were the outliers. The test
  is recorded at the site: could it fire more than once a second in normal operation?
  Then it is `Trace`.
- **`Sent token renewal` is DEBUG.** Its partner `Sent token ack` already was, so the
  pair disagreed -- and the renewal is the single line an Icom LAN soak exists to see.
- **Re-soak closed** in `docs/RADIO_BENCH_STATUS.md`: 7 h 52 m, two logins, one
  unchanged token each, zero `CI-V data timeout`, two transport instance ids for the
  whole run. Proven by the ABSENCE of re-logins against a ~90.6 s session expiry,
  which is stronger evidence than a log line: a line can be wrong, a surviving
  session cannot.

#### Symbols ship, and a gate proves they survive packaging (`.github/workflows/release.yml`, `build/check-symbols.sh`, `build/build-unix.sh`, `build/full.nsi`, `FullBuild.ps1`)

- **`tr4w-<version>.dbg` is a standalone release asset**, versioned because a `.dbg`
  resolves addresses for exactly one binary.
- **The release audit fails on a missing REQUIRED artifact.** The win-ci ones are
  required; the Unix ones stay optional, per the 2026-09-17 ruling that a Unix
  failure must not withhold the installer.
- **`check-symbols.sh` runs on the shipped container** -- extracted tarball, unpacked
  AppImage, `.dmg` mounted at an explicit mountpoint because `hdiutil` left to itself
  appends a counter and a guessed path is a check that silently reads the wrong file.
  Every test compares a count to a stated floor; a missing tool or an unreadable
  binary FAILS rather than passing quietly. Proven to fail nine ways.
- The CI step re-runs it **without `|| true`**, because `release.yml` invokes
  `build-unix.sh` with it and a stage failing inside that invocation is invisible.
- Four stale size numbers corrected; one was wrong by 2.6x.

#### A `.dSYM` cannot help an FPC 3.2.2 backtrace on Darwin (`build/build-unix.sh`, `build/check-symbols.sh`, `build/mac-sign.sh`)

- **Measured, with a control.** `-gl -gw2` with a UUID-matched `.dSYM` beside the
  binary still prints bare addresses; so does `-gs`. The same program on Linux names
  the unit and the line, which is what proves the probe sound and Darwin the
  difference.
- **Cause, from the RTL rather than by inference.** `exeinfo.pp` registers
  `OpenMachO32PPC`/`FindSectionMachO32PPC` for every Darwin target -- a 32-bit
  PowerPC reader, on aarch64, that answers only for `.stab` and `.stabstr`. It does
  not check the magic: it reads a 28-byte header and returns true unconditionally, so
  it never reports failure, it silently finds nothing.
- **RETRACTION.** An earlier claim in this file's 5.0.23 work -- that
  `exeinfo.pp:1735` opens `<exe>.dSYM` and matches by UUID -- was read from a
  different FPC checkout that happens to sit on mac-ci. The RTL this build uses
  contains zero occurrences of `dSYM`. Retracted in place in
  `docs/INSTALLER_DESIGN.md` rather than deleted.
- **`-gw2` stays**, for a different reason than its comment claimed: without it there
  is no DWARF in the `.o` files for `dsymutil` to collect, so it is what keeps a
  macOS crash resolvable by US.
- **A latent defect in `mac-sign.sh`, found while looking at something else.** Its
  ambiguity check counted matching LINES. Safe today only because `-p codesigning`
  returns one row -- but the day a second keychain in the search list reaches the
  same certificate, one identity counts as two and signing dies over a certificate
  that is not ambiguous. It counts distinct fingerprints now; genuine ambiguity
  still fails.

#### macOS symbols ship beside the release, UUID-matched to the shipped binary (`.github/workflows/release.yml`, `build/build-unix.sh`, `build/check-symbols.sh`)

- **Not in the bundle.** The composite SHA-256 of all 151 files in `TR4W.app` is
  identical before and after; `codesign --verify`, `spctl` and `stapler validate`
  all still return 0. Staged in `build-out/symbols/`, deliberately outside `dist/`,
  which is what the tarball, AppImage payload and disk image are rolled from.
- **`codesign` does not alter `LC_UUID`** -- measured, same UUID before and after
  while the byte size changes. That is what lets a `.dSYM` built from the linked
  binary be verified against the SHIPPED one.
- **25 MB compressed, not 92**: 66 MB -> 18 MB and 26 MB -> 7 MB, about 3.7:1.
  `.zip` via `ditto`, not `tar.gz` -- within 300 bytes on 18 MB, so size cannot
  decide it; Finder expands a `.zip` on double-click and `ditto` is already this
  tree's ruled-on tool for bundles.
- **`symbols-<version>-<arch>.txt`** maps each binary to UUID and architecture and
  carries the `atos` recipe. Match by UUID, never by version: `atos` given the wrong
  `.dSYM` does not refuse, it resolves every address against the wrong build.
- **A mismatched `.dSYM` is discarded, not published** -- no zip, no manifest row,
  exit 1, while the other binary's good symbols still publish. The comparison is
  `check-symbols.sh`'s own, factored onto one `uuid_match()` so the two callers
  cannot drift.
- `tr4wserver` gets one too: signed, shipped beside the bundle, 207 `N_OSO` entries,
  and crash logging it lacked before the `uCrashLog` split.

#### The installer is designed, not built (`docs/INSTALLER_DESIGN.md`)

- **The installer decides about the machine and the payload; the setup wizard decides
  about the station.** An installer may not write `tr4w.json`, a contest `.cfg` or
  `tr4w.ini`, nor ask anything the wizard's Station page owns -- a callsign collected
  at install time would satisfy the wizard's "`MyCall` empty" gate and a new station
  would never see it.
- **Optional symbols -- installer.** 54.7% of the Windows install is `tr4w.dbg`.
- **Language -- recommended for the wizard.** Every catalogue is compiled into the
  binary ("5.0 MB for twenty-two languages"), so an install-time choice selects
  nothing and saves nothing.
- **Data-file download -- argued against**: the app already downloads a country file
  and names the reason on failure, and an installer would re-derive the tier rule and
  the platform-specific writable path per platform.
- **Disk space -- withdrawn** (NY4I). `pkgbuild` computes `installKBytes` from the
  payload anyway, so there is no hand-maintained number to go stale.
- **Prior art is left open** with eight questions for a survey of other macOS ham
  packages -- including one nobody had raised: a `.pkg` has no uninstaller while NSIS
  ships one, and nothing decides what a macOS uninstall does with the directory
  holding the log database, the settings and the downloaded country file.

#### A signed macOS `.pkg` beside the `.dmg` (`build/mac-sign.sh`, `release.yml`)

- `pkgbuild` + `productbuild --distribution`, signed with Developer ID Installer,
  notarized and stapled through the `.dmg`'s helpers with `-t install`.

#### A crash report names its build, and the reporter writes at all (`src/uCrashLog.pas`, `tr4wserver/`, `build/Lint-CrashLogInstalled.ps1`)

- The Mach-O UUID is logged for matching against `symbols-<version>-<arch>.txt`.
- `InstallCrashLog` sets its own subtree's level: Log4D's root defaulted to Error,
  so no `[CRASH]` line had ever been written. `tr4wserver` installs
  `InstallCrashLogLCL`, and `Lint-CrashLogInstalled` asserts every shipping
  program does.

### 5.0.23 (2026-09-26) - NY4I

#### A status panel states the condition, and a view reads it when it opens (`src/uPanelUpdate.pas`, `ui/lcl/uMainForm.pas`, `uRadioPanelForm.pas`, `uAppStrings.pas`, `VC.pas`, `uNet.pas`, `uTelnet.pas`, `trdos/logradio.pas`)

Two bench reports against `62e6781b`, and they are the same defect twice: a fact the
program held that the screen did not.

- **The panels were never failing to GROW.** `MinWidth = MaxWidth = Width`
  (`MainUnit:4538`) pins the main window, so the `.lfm`'s 200/200/200/206 summed to
  the DESIGN-TIME 806 while the running client width is `ws*46` -- a font
  measurement, **782 at ws=17 and 828 at ws=18**. The panels fell short of the right
  edge or ran past it, and which one depended on the font. `LayOutStatusPanels`
  shares `sbStatus.Width` between them with the remainder on the last, driven from
  the bar's own `OnResize` (it is `alBottom`, so the LCL resizes it whenever the
  client width changes) **and** called once at the end of
  `MakeMainWindowResizeable`, because a layout width that happens to equal 806 fires
  no resize at all and would leave the hand-typed widths standing.
- **A view that is only ever PUSHED to shows nothing if it was not open when the
  event fired** -- the same shape `62e6781b` fixed. A status is a CONDITION, so a
  view reads the current state when it opens: `RadioPanelStatusText` reads
  `uPanelUpdate.CurrentStatusText`, the SAME coalescing cache the writer writes and
  `ClearRadioLinkFailure` interrogates. No second copy of the fact and no field on
  the form -- that is the `LinkFailureShown` mistake deleted the day before. **It had
  to be the STATUS cache and not the panel-text one**: with Radio 2's window closed
  `tRadioPanelSlot` is 0, so not one panel update had ever been posted for it.
- **`SetRadioStatus` is the only writer of a radio's condition**: one fact, two
  renderings -- the strip gets `<name>: <condition>`, the radio panel's label gets
  the condition upper-cased with the prefix stripped. A status with no prefix renders
  empty, which is how the split warning stays off that 100-px label; it does not
  belong there anyway, since the panel already shows split as an indicator.
- **The bounded-status RULE is now written beside `TStatusOwner`**, with both bench
  reports quoted, because the next person adding a writer is the one who would format
  a path or a port into 195 pixels. `Auth failed` is the CONDITION and `check
  credentials` is an INSTRUCTION: the remedy and the particulars belong to the notice
  channel and to the window that owns them, so **a host name never reaches a panel**
  -- no truncation, no ellipsis, no clipping.
- The beep from `62e6781b` survives and now gates the notice too, both inside
  `PostStatusText`'s coalescing return, so a radio retrying every 60 s beeps once and
  raises one notice. The five radio SET-UP failures are deliberately unconditional:
  all are reached from set-up, so they run once per operator action, and suppressing
  the second would mean pressing Reset Radio Ports twice answered only the first time.
- **i18n**: no translated constant was re-typed and none lost a placeholder.
  `TC_CONNECTEDTO` and its siblings are PREFIXES with a trailing space, not format
  strings, so both panels still use them verbatim and concatenate a different noun.
  `TC_NETWORK` still formats the network window's caption with the real address; only
  the panel stopped using it, and the telnet console still names the host. **Two new
  translatable strings** rather than hardcoded text -- `SStatusHost` and
  `SStatusServer`, one word each, in `uAppStrings` because `uTR4WStrings` is
  generated. **`TC_SPLIT_WARN` is LEFT AT THE LIMIT and the call site says so**: 34
  characters against roughly 32 that fit, so its trailing `!!!` may clip. Shortening
  a translated constant means inventing a new one, which is NY4I's call and not a
  thing to do inside a held release.
- Checked and deliberately not changed: the network window cannot miss a transition
  (opening it CAUSES the connect), the cluster window has no secondary status label,
  and the radio panel's VFO and mode fields are pushed on every poll -- so a panel
  opened while a radio is connected fills within one poll, and Radio 2's blank VFOs
  are correct because it is not connected. **The link status is the one fact with no
  poll behind it**, which is why it alone needed the read-on-open. That reasoning is
  in the code so nobody "fixes" the VFOs later.
- The narrowing count reached **1340** first, from a direct `Caption` assignment;
  routing it through `PanelTextToForm` removed the conversion and left one routine
  writing that label, back to the 1339 ceiling. `Lint-CaptionFit` still 159.

#### Status is a condition and belongs to its owner; a notice is an event and expires (`src/MainUnit.pas`, `uPanelUpdate.pas`, `VC.pas`, `ui/lcl/uMainForm.lfm`, `uAppTimers.pas`, `tools/gen_main_elements.py`, `build/Lint-FormOverlap.ps1`)

One caption carried both, so every subsystem could overwrite every other one and a
30-second timer wiped the lot. NY4I: *"It should clear when the precipitating event
clears when used for status rather than items like invalid domestic QTH."*

- STATUS goes to a new `TStatusBar`, one panel per owner -- Radio 1, Radio 2,
  Cluster, Network. **`TStatusOwner`'s declaration order IS the strip's
  left-to-right order**, so there is no table to keep in step and no way to address
  the wrong panel; a strip with fewer panels than owners reports at Error and DROPS
  rather than writing over a neighbour. Yesterday's defect -- a message set by one
  path and cleared by another -- is now unrepresentable.
- `RadioObject.LinkFailureShown`, added the night before, is **DELETED** with the
  shared caption: the panel IS the state. `ClearRadioLinkFailure` answers from
  `PostStatusText`'s own coalescing cache under its own lock rather than from a
  boolean beside a control.
- NOTICE stays on `pnlQuickCommand` and KEEPS its timer, one-shot, restarted by each
  new notice. **The timer was never the bug** -- arming it from a polling thread
  was, since `WM_TIMER` goes to the calling thread's queue. Notices are
  operator-caused and main-thread by nature, so a form-owned `TTimer` works and
  always would have. Four that could never be wiped now are.
- **The flash is deleted.** Its phase 0 was `EnableElement(mweQuickCommand, False)`
  -- `Enabled` is a SEMANTIC property and greying is a side effect of it, not a
  styling mechanism -- and it then waited on that same dead timer, so the panel
  stayed grey until a main-thread message completed a flash. `uFlasher` STAYS: two
  other legitimate users, and it replaced four hand-rolled `Sleep`-loop threads.
- **The form had to grow in TWO places for two reasons.** 117 controls, not one
  using `Align`, so `TWinControl.AlignControls` positions `alNone` children from the
  FULL `ParentClientHeight` and an `alBottom` sibling covers them rather than
  pushing them up. And the `.lfm` height is not what sizes the running window --
  `MakeMainWindowResizeable` overwrites `ClientHeight` at startup, so editing only
  the `.lfm` gives a correct designer and a strip sitting on the quick-command row.
  Runtime adds `MainStatusBarHeight` READ FROM THE CONTROL, because a status bar's
  height is the widget set's business and differs on gtk2 and Cocoa; design time
  adds `STATUS_BAR_HEIGHT` in `gen_main_elements`. A short saved height from 5.0.23
  clamps up against the new `MinHeight`.
- Marshalling is `Application.QueueAsyncCall`, **NOT `TThread.Queue`**: `Queue`
  stamps an entry with the calling thread's id and `TThread.Destroy` purges by it,
  so a radio polling thread -- destroyed and recreated on every reconnect -- would
  delete its own pending write at exactly the moment a link-failure message matters.
  A test posts from a thread that then EXITS and asserts the panel still receives
  it, so swapping the mechanism fails it.
- Eleven call sites moved to status; **three cluster transitions were added that had
  never reached the main window at all**. ~105 sites stayed notices and needed no
  change. One deletion: `uNet`'s lost-connection `QuickDisplay`, a second spelling
  of what `ShowConnectionStatus` now HOLDS on the Network panel.
- **`Lint-FormOverlap` could not parse a collection property** and failed loudly on
  the first one in this tree: `item ... end` is not an `object` block, but its `end`
  handler popped the control stack, so `sbStatus` and then the form were popped and
  later properties landed on whatever was left -- 35 phantom overlaps, 20 against
  the form itself, which it had measured as 200x393 from a panel's `Width`. Two new
  self-test fixtures.
- Three more found on the way, none of them behaviour changes in the shipping
  program: `BindMainElements` left `GElements` pointing at a freed form's panels
  when there was no form; `OnMainThread` returns False for every caller in a program
  that never calls `InstallCrashLog`, and `ReportOffMainThread` stays silent about
  it; and `ShowConnectionStatus` assigns `TR4WNetworkForm.Caption` directly from
  `ConnectThread`.
- **Recorded rather than hidden**: Radio N has ONE panel, so the split warning and a
  link failure contend for it, and the split warning is edge-triggered. Strictly
  better than a banner any of ~120 notices wiped within 30 seconds, but it is a
  contention that did not exist before.

#### A radio is not "connected" until it is OPERATIONAL (`src/uRadioPolling.pas`, `src/uRadioLinkRetry.pas`, `src/trdos/logradio.pas`)

NY4I on the bench: a bad password on the IC-7760, corrected, Reset Radio Ports --
and the radio connected while the banner and the Radio 1 panel both still read
`Auth failed - check credentials`. He went to debug a working link.

**The shared cause**: the polling loop's "connected" was `ro.IsConnected`, which
`TIcomRadio` deliberately makes true for ANY non-Disconnected transport state so the
loop will not re-dial mid-handshake. The up-transition therefore fired at
`WaitingForHere`, BEFORE the login packet was sent -- the whole inversion inside one
millisecond of log: `Radio connected - querying initial freq/mode/state`, `IC7760
connected after an earlier authentication failure`, `Sent login packet`,
`Authentication failed`.

- The seam is `ro.IsOperational`, which already existed and already means "ready for
  business" on every radio that overrides it -- Icom is `icsConnected` plus a fresh
  CI-V stream, Flex is slice 0 valid, TCI is the server's ready burst -- and
  `TFactoryRadioBase` returns True unconditionally, so a serial radio is operational
  the moment it is connected and nothing changes for it. No new capability, no new
  virtual, and no base class asking which radio it is.
- **The back-off had three clobbers and the third is the one that mattered.** The
  announced 60 s was usually never applied AT ALL, because
  `if Assigned(ro) and ro.AuthFailed` read False: `GetAuthFailed` proxies
  `FNetworkTransport.AuthFailed`, and the connected branch's reaction to a rejection
  calls `ro.Disconnect`, which `FreeAndNil`s that transport. **The fact "this attempt
  was rejected" was stored in the object that reacting to the rejection destroys.**
  Measured: eight logins in nine seconds against a radio that holds a session ~90 s.
- `TRadioLinkRetry` (a new leaf, no dependencies) owns the policy and LATCHES the
  rejection so it survives the freed transport. It never sleeps and never reads a
  clock -- the caller keeps the sliced wait, which is what keeps it interruptible --
  and the warn line formats `retry.DelayMs`, so the announced interval is the waited
  one by construction.
- **The message had to outlive the polling thread**, which is what actually produced
  the screenshot: `authFailureReported` was a LOCAL of `pFactoryRadio`, and a radio
  is never reconfigured in place, it is REBUILT -- so correcting the password started
  a new thread with a fresh local and the successful login found nothing to clear.
  (Superseded the next day by the status strip above, which makes the panel the
  state.)
- The failure text is also handed to `PostElementText`, because `QuickDisplay` writes
  the caption directly and bypasses `uPanelUpdate`'s last-written cache -- without
  that, the SECOND failure-and-recovery cycle in a session would find the cache
  already holding `''` and coalesce the clear away.
- **Recorded, not fixed**: the same LCL `TTimer` trap that hid the Icom transport's
  six dead timers is in the banner -- `QuickDisplay` arms a 30 s auto-clear with
  `StartAppTimer`, and armed from a polling thread it can never fire. The honest fix
  is marshalling `QuickDisplay` itself, a shared UI seam, and it needs a ruling on
  whether a failure banner should auto-clear at all. Also recorded: a **Kenwood LAN**
  auth rejection is invisible to this loop -- `uRadioKenwoodLAN` sets
  `FAuthState := ksAuthFailed` but does not override `GetAuthFailed`, so there is no
  message, no back-off and no report. Code fact; Kenwood LAN is bench-unproven.

#### The Icom LAN transport's six timers had NEVER fired (`src/uIcomNetworkTransport.pas`, `uIcomNetworkTypes.pas`)

They were LCL `TTimer`s created on an Indy UDP reader thread, and the Win32 `TTimer`
is `SetTimer(0, 0, ...)`: `WM_TIMER` is posted to the CALLING thread's queue and a
reader thread has no message pump. Measured over 663 s and 60,719 packets: 0
self-initiated pings (our count equalled the radio's exactly, so we only ever
replied), 0 idle keepalives against 6,295 from the radio, 0 token renewals against
a 60 s interval. The radio expires a session ~90.6 s after login (13 events, sigma
~0.25 s) and stops answering CI-V; recovery takes 12.3 s, so the previous session's
expiry killed the next one -- the whole of the observed ~103 s cycle.

- `TIcomTimerThread`, one owned `TThread` ticking every 50 ms against the six
  deadlines. Same `ICOM_TIMER_*` ids, so no protocol call site changed. Handlers run
  OUTSIDE the deadline lock because they send and may disconnect, and both the tick
  and each handler are exception-guarded -- a dead timer thread presents as the
  radio dropping us a minute later, which is the failure being fixed. The unit no
  longer needs `ExtCtrls` or a widget set.
- The probe that confirmed the diagnosis on the bench is NOT kept: renewal driven
  off the radio's inbound pings is the wrong shape, and two mechanisms doing one job
  drift.

#### `Disconnect` was idempotent on STATE, so a rejected login leaked its socket (`src/uIcomNetworkTransport.pas`)

`HandleLoginResponse` cannot call `Disconnect` -- it runs on the control socket's own
Indy listener thread and `Disconnect` frees that `TIdUDPServer` -- so it set
`FAuthFailed`, stopped the timers and set the state, leaving teardown to the polling
thread. That thread then hit `if FState = icsDisconnected then Exit` and freed
nothing; the destructor's guard was the same wrong test. Every rejected login leaked
a bound UDP socket and a live listener thread pointing at freed memory: ports 58522,
58524 and 58526 created within 2.1 s with exactly ONE `DestroySockets` after them,
a thread logging 88 ms past its object's free, and `FMyId` read out of reused heap.

- Idempotent on RESOURCES; `Destroy` and `Connect` call it unconditionally. Every
  line carries an instance id (`[IcomTransport#3:IC-9700]`) because `FRadioName` is
  empty until capabilities arrive, which is exactly when several transports exist.
- It is also most of the orphaned-session problem: the disconnect packet only goes
  out when `Disconnect` actually runs, and after a rejected login `FRemoteId` IS set.
  Counted over one log: 14 calls, 2 early exits, ONE `$0005` ever sent.
- `FGUID` deleted -- declared, never assigned, read once, so the non-MAC branch sent
  sixteen zero bytes. It could not be filled either: the radio's `ConnInfo` arrives
  after our stream request, so there is nothing to echo when it is needed.

#### One owner tears an Icom session down, and `Lint-IcomTeardownOwner` keeps it that way (`src/uIcomNetworkTransport.pas`, `build/Lint-IcomTeardownOwner.ps1`)

`DestroySockets` does `Socket.Active := False`, which JOINS that server's listener
thread. `HandleControlResponse`'s `$0005` arm called `Disconnect` from that listener,
so the thread joined ITSELF with `FLifecycleLock` HELD -- not contended, so no lock
tuning reaches it. `HandleStatusPacket`'s `Error = $FFFFFFFF` arm was the same hazard
and no review had found it, which is why this is a lint and not two hand fixes:
which thread a routine runs on is not derivable from the text. It names the 13
reader-thread routines, blanks comments and string bodies through `PascalSource`,
fails on a bare `Disconnect` in any of them, and has a FLOOR so a rename cannot
quietly drop coverage.

- `FSessionRevoked` becomes `FTeardownRequested` + `FTeardownReason`, both under
  `FTimerLock` at every access -- a managed string assigned across threads is a torn
  refcount, which is heap corruption rather than a wrong message. `FTimerLock` stays
  a leaf, taken inside `FLifecycleLock` and never the reverse.
- After this NO reader thread takes `FLifecycleLock` at all.
- The test stands up a real `TIdUDPServer` on 127.0.0.1, handshakes and sends an
  unsolicited `$0005`, arriving on the real listener thread; it asserts
  `icsDisconnected`, set AFTER `DestroySockets` returns. Measured both ways: with the
  arm reverted the test FAILS rather than hanging.

#### A saved radio setting never reached the running radio (`src/uRadioConfigApply.pas`, `uRadioConfigStore.pas`, `uRadioPolling.pas`, `ui/lcl/uPrefsForm.pas`)

`ApplyRadioToSlot` is the only route from the radio library into the running program
and it had two callers: startup, and `ApplyProfile` behind Activate. Save/OK/Apply
call `ApplyNow(False)`, which returns first -- so the library held the new password
and `rig^.NetworkPassword` held the startup one, and `ApplyNetworkCredentials`
faithfully pushed the stale value and logged success.

- `ApplyRadioToSlot` records what it rendered (at the render, not at the call sites)
  and `ApplyNow` asks `ActiveRadioSettingsChanged`. Not a blanket re-apply: editing a
  radio you are not using restarts nothing.
- The credential log lines report the password's LENGTH. `0 chars` against one just
  typed names this defect outright; the value is never logged.
- Both auth arms in `pFactoryRadio` used to `Break` out of the polling thread; they
  report once and retry every 60 s. `FAuthFailed` is now cleared in `Connect` -- it
  was assigned in one place and cleared in none.

#### `TRadioBand` stopped at `rb70cm` (`src/radioFactory/uRadioBand.pas`, `MainUnit.pas`)

`FreqToRadioBand(1295196200)` gave `rbNone`, `GetTR4WBandFromNetworkBand` gave
`NoBand`, and `uRadioPolling`'s `NoBand` guard correctly refused to propagate a
sentinel -- so the display held 432 while the frequency read 1295.20640 MHz. Not a
display defect only: `MainUnit` assigns `CE.Band := ActiveBand`, so the QSO was
logged, duped and scored on 432. 222 MHz was quieter and worse -- it fell inside the
170..500 MHz window and reported 70 cm with no sentinel and no guard.

- `rb125cm`, `rb33cm`, `rb23cm` inserted in ascending order with windows, calling
  frequencies and `BandType` mappings. Nothing persists these ordinals; the only
  enum-indexed use is `TIcomRadio`'s band-memory array, which the compiler resizes.
- `MainUnit.GetTR4WBandFromNetworkBand` was a hand-maintained inverse of
  `uRadioBand.GetRadioBandFromBandType` in a unit no test can link, and the two had
  drifted the same way. It is `GetBandTypeFromRadioBand` beside its own inverse now.
  The old `else` arm logged and fell out with `Result` NEVER ASSIGNED.
- The test seam is the drift: `uTestRadioBand` walks every `FreqModeArray` entry at
  `frMin` and its midpoint and fails if the permissive classifier disagrees with the
  strict one. It fails on the pre-fix tree at the 222 MHz row.

#### The band plan is the radio's (`src/radioFactory/uRadioBand.pas`, `uFactoryRadioBase.pas`, `uRadioIcomBase.pas`, `uRadioIcom705.pas`, `uRadioIcom7110.pas`, `uRadioIcom9700.pas`)

Band stepping was a hand-typed `case currentBand of` in the Icom family base, copied
near-identically into the IC-705 and IC-7110 units where the only difference was one
skipped band -- three lists of what a radio has, free to disagree, all stopping at
70 cm. Measured on NY4I's IC-9700 over LAN: `$1E $00` answered a BCD count of 3 and
`$1E $01 <n>` returned 144-148, 430-450 and 1240-1300 MHz, while `$02` returned only
the current band's pair and NAKed every argument.

- `StepRadioBand`, `NextSupportedRadioBand`, `TFactoryRadioBase.NextSupportedBand`
  walk the enum and filter on the existing coverage table (empty = no opinion), so no
  class names a band and HF is unchanged.
- `DeclareCoverage` is the fallback for a model that cannot be asked; only the IC-705
  and IC-7110 use it, and their one fact each now reaches band-up/down too, because
  `logstuff.BandChange` asks `CoversFrequency`. The IC-9700 declares nothing.
- Second defect found by the measurement: `QueryBandEdgesOnce` sent a bare `$1E $01`
  probe knowing the rig would NAK it, and the NAK handler cannot tell a refused probe
  from a radio with no `$1E`. It set `FTXBandsUnsupported` and logged at INFO that the
  radio rejects `$1E`, 30 ms before that radio delivered all three of its bands. It
  survived on send-queue ordering alone. The frame is gone.

#### A menu item owns its keystroke (`src/uMenu.pas`, `uAccelerators.pas`, `uMainWindowProc.pas`, `MainUnit.pas`, `ui/lcl/uEditingKeys.pas`, `uAppInputHooks.pas`, `uMainForm.pas`)

The builder composed `'Band Up'#9'Alt+B'` and deliberately left `ShortCut` unset so
nothing would bind the key twice. The LCL's Win32 menus are always owner-drawn and
that path puts the caption through `DrawText` with `DT_EXPANDTABS` -- a tab STOP
chosen by the caption's own length -- while the right-aligned column is drawn from
`AMenuItem.ShortCut` and nothing else (`win32wsmenus.pp` 472, 584, 930, 1162). There is
no display-without-binding, so the column IS the binding.

- 74 of the 94 accelerator rows became a real `ShortCut`, then 79 once
  `TCustomForm.IsShortcut` was overridden, then 83. `AcceleratorRowBelongsToTheMenu`
  is the single rule both the builder and `uAppInputHooks` read, so one-owner-per-
  keystroke holds by construction. `uTestMenuShortcuts` pins the split, proves no
  keystroke is claimed twice, and round-trips every key/modifier through
  `ShortCutToKey`.
- **The third answer was `TCustomForm.IsShortcut`** (`forms.pp:721`), which is virtual
  and is the door `Application.OnShortCut` is fired from inside. Returning False
  WITHOUT calling inherited is exactly "skip the menu, let the control have it", so
  Ctrl+A/C/V carry shortcuts and still copy in a focused edit. `uEditingKeys` is the
  one place that answers "does the focused control need this keystroke", read by both
  the hook and the override, with the unconditional telnet arm AHEAD of
  `Settings.Operating.StandardEditKeys` (False by default) -- lifting the setting-
  gated predicate alone would have reopened Issue #23 silently.
- **Four unmodified keys joined the column** -- Pause, Ins, PgUp, PgDn -- each named
  with its reason in `UNMODIFIED_ROWS_A_MENU_ITEM_MAY_OWN`, a list of four beside the
  existing list of four rather than a relaxed guard. `IsAScrollingKeystroke` sits
  beside `IsAStandardEditingKeystroke` and both are answered by one predicate; the
  list box is the case that genuinely needs it, since a native Win32 list box answers
  PgUp in its own window procedure, AFTER the shortcut test.
- **Deleting the second owner was the real work**: `uMainWindowProc.EntryKeyDown`
  answered `VK_PRIOR`/`VK_NEXT` with `ProcessMenu` and neither arm set `Key := 0`, so
  the command would have fired TWICE per press.
- **Tab, Esc and backtick keep `scNone` and lose the hint**: Tab would stop moving
  focus in every modeless window, Esc would stop forms closing (`Lint-FormDefaults`
  asserts every form does), and the backtick is a PRINTABLE CHARACTER.
- `Alt+-` was `acInstall: false` because NOTHING bound it anywhere -- advertised and
  dead for years, recorded in the 2026-08-17 audit and closed here. It and Alt+X are
  named in `DISPLAY_ONLY_ROWS_A_MENU_ITEM_MAY_BIND`, a list of exactly two.
- Ten captions were showing their shortcut twice (Increment Time +1..+10, spelling
  `'+1'#9'Alt+1'` by hand). The inline-key mechanism is DELETED, not left inert, and
  the caption test builds the real menu and asserts no caption carries a tab.
- **gtk2 is NOT verified** -- accelerators there are native accel groups and the
  ordering relative to LCL key delivery was not read. Cocoa gives Cut/Copy/Paste to a
  focused `NSTextView` before the menu, so the LCL form is never asked.
- Corrected in passing: three comments claiming PgUp/PgDn are bound by "the MESSAGE
  LOOP, tr4w.lpr:1589-1590". That loop is gone; `tr4w.lpr` runs `Application.Run`.

#### The log is one file that is never rolled (`src/uProgramMain.pas`)

`TLogRollingFileAppender` was used with Log4D's own defaults -- 10 MB and ONE backup
-- which nothing overrode. Measured during the 2026-09-24 Icom LAN soak: the file
filled in 5.5 minutes, so the retained history was about ELEVEN MINUTES. A roll
RENAMES the live file, so an operator watching it in an editor silently loses the
run; it cost exactly that twice in one evening. `TLogFileAppender` instead, with
append passed explicitly. **The rate is the thing to watch, not the ceiling**:
~30 KB/s at TRACE is ~108 MB an hour and 42,423 of 43,000 lines in a measured segment
were the Icom transport logging every packet. Gating that behind its own switch is
the real fix and is not done here.

#### The converter is told which ini to read (`src/ui/lcl/uFirstRunConvert.pas`, `src/uLegacyConversionCheck.pas`)

The first-run offer launched `tr4wconvert --settings <destination>` and named the
detected ini nowhere, so the converter derived its INPUT from its OUTPUT
(`GIniFile := DefaultIniFile(GSettingsFile)`). The two agree in an ordinary install
and diverge under `--settings`, because the detected ini comes from
`SettingsFilePath` (which does NOT honour `--settings`) and the destination from
`TR4WConfigFileName` (which does). Measured with `--report-only`: an ini beside the
destination converts 2 settings, the same ini with the destination elsewhere converts
0 and prints "There is no old configuration to convert". `LegacyConversionArguments`
names both paths and re-derives neither. The review's second claim -- that a zero-
settings run could report success -- does not hold: `uFirstRunConvert` tests
`FileExists` on the destination, not the exit code.

#### `ShortString(s)` IS a conversion -- the Kenwood defect does not exist (`test/unit/uTestShortStringConversion.pas`, `CLAUDE.md`, `uLogStore.pas`, `uNewContestCommands.pas`)

CLAUDE.md stated categorically that the cast reinterprets the string's POINTER.
Measured against FPC 3.2.2 / i386-win32 in this tree's exact mode, the cast and the
plain assignment emit the SAME conversion and give byte-identical results across
ASCII, non-ASCII, over-length and narrow `string[N]`. **The only difference is a
warning, and it cuts the other way**: the assignment raises the narrowing warning and
the cast suppresses it, so "correcting" the two Kenwood lines would have RAISED a
ratcheted build gate while changing nothing. What really bit this tree was
misattributed: a `ShortString` has no NUL terminator, so `@s[1]` handed to a
`PAnsiChar` runs past the text -- a fact about the LAYOUT. Five tests pin the
semantics, the CLAUDE.md row is retracted and the two source comments repeating it
are corrected.

#### `bench_icombands` is kept (`test/bench/bench_icombands.lpr`, `docs/ICOM_BAND_ENUMERATION.md`)

Written to settle one question and deleted afterwards; it decided a design in eight
seconds that code reading could not, and it exposed the NAKed-probe defect above,
which no gate here can reach. READ-ONLY -- every frame it causes is a read. It
disconnects through a single exit path, because a networked Icom holds an abandoned
session to its own ~90 s expiry. Credentials come from argv and nowhere else. Nothing
builds it: `Build-Bench.ps1` is called by no gate and no workflow.

### 5.0.22 (2026-09-24) - NY4I

#### `asrLeft` is a CONSTANT, not an enum member, so Preferences would not construct (`src/ui/lcl/uPrefsForm.lfm`, `build/lintlfm/`)

`EReadError: Error reading btnOK.AnchorSideRight.Side: Invalid value for property`.
`controls.pp:216-217` declares `asrLeft = asrTop` and `asrRight = asrBottom` as
constants; an `.lfm` streams an enum BY NAME and there is no member called `asrLeft`,
so the loader rejected the value and the whole form failed. Three sites from
`5eca4b6e`'s autosize work, now `asrTop`/`asrBottom` -- the same ordinals under their
real member names.

**Why two green checks said it was fine.** `Lint-LFMProperties` value-checked only
UNDOTTED property lines (`Pos('.', ...) = 0`), so for `AnchorSideRight.Side` it
confirmed `TButton` publishes `AnchorSideRight` and looked at nothing else. The 41
dotted enum and set values in the tree had never been checked by anything. `lintlfm`
now follows a dotted name the way the loader does -- `GetPropInfo`, the sub-object's
class from the `tkClass` `PropType`, `GetPropInfo` again -- and value-checks the LAST
segment: 676 values becomes 717. A deeper segment that will not resolve is a MISS,
not a failure, because `DefineProperties` invents names RTTI does not carry and
`Items.Strings` is the live example.

### 5.0.21 (2026-09-24) - NY4I

#### A downloaded data file never overwrites the shipped one (`src/uAppPaths.pas`, `src/trdos/fcontest.pas`, `src/uProgramMain.pas`)

Alt-O wrote CTY.DAT over `tr4w/target/cty.dat` -- a TRACKED file, so every developer
who updated their country file had a permanently modified working tree. Gitignoring
it is the wrong answer: `full.nsi` packages that path and the golden corpus's output
depends on which country file is present. The WRITE LOCATION is the defect, and
`DataDir` is wrong on all three platforms for three different reasons -- the working
directory (which on a developer's machine is the repository), `Contents/Resources`
inside a signed notarized bundle, and a read-only AppImage mount.

- `DownloadedDataDir` is the settings directory: `target\settings\` on Windows,
  `~/Library/Application Support/TR4W` on macOS, `$XDG_CONFIG_HOME/tr4w` on Linux.
  One body, no new per-platform arms. `FCONTEST.SetUpFileNames` searches downloaded,
  then the contest directory, then shipped, and LOGS WHICH TIER ANSWERED. The
  download tier must be first: on Windows the contest and shipped directories ARE
  THE SAME directory.
- Second defect out of reading it: `CTYDownloadFinished` reloaded the name resolved
  at STARTUP, so on macOS it reported "downloaded... reloaded successfully" having
  reloaded the old bundle copy. On Windows it worked by coincidence.
- `EnsureCountryFile` (first run) was the one site the first commit could not take
  and follows in `5fdb254b`. TRMASTER.DTA and the POTA park list share the machinery.
- `tr4w/target/cty.dat` is updated to the current file (106,119 bytes against the
  tracked 102,208) -- it had been drifting because Alt-O wrote over it.

#### The DX cluster console is capped, and its session log becomes an in-memory ring (`src/uTelnet.pas`, `src/uTelnetTrace.pas`, `src/uCrashLog.pas`, `src/uSettingsModel.pas`)

Nothing trimmed `lstConsole.Items` and the only emptier was the Clear button, so a
contest-length session left six figures of rows in an `lbOwnerDrawVariable` list --
which asks `MeasureItem` once per row on every reload, making one settled resize
O(rows) of main-thread work. That is the cost under the macOS beachball; it is NOT
the crash, which was a use-after-free fixed in `6f6a8d92`.

- `TelnetConsoleTrim` caps what the window holds, at the add site, never from a paint
  or measure callback. Rows leave from the TOP, so trimming is suppressed while the
  window is frozen and the deferred trim runs on unfreeze; the selection is adjusted
  by the number of rows removed. `TELNET CONSOLE LINES`, default 10,000, range
  1000..100000 -- a published property plus one `RegisterModelSetting` line.
- **Then the file went entirely.** A reversal, two days after the session log was
  added, and NY4I absorbed the cost of it. `uTelnetTrace` holds the last 200 lines
  (~20 kB, short enough to paste into an email unedited), a leaf with no LCL and no
  logger, which is what makes its wrap arithmetic testable.
- It reaches the disk only when something has gone wrong: `uCrashLog` gains
  `RegisterCrashContext` / `WriteCrashContext` and `uTelnet` registers from its OWN
  initialization. THE ARROW HAS TO POINT THIS WAY -- `uCrashLog` links into
  `tr4wserver`, which has no LCL, and a `TF -> uCrashLog -> Forms` edge once dragged
  the widget set into a console program for nine days.
- The deliberate full-capture switch (`log all telnet traffic`) is untouched.

#### The log source is the database, and there is no longer a second one (`src/uLogSource.pas`, `src/uProgramMain.pas`)

`/EXPORTTRW` and `/EXPORTDB` were the only two assignments to `LogSourceKind` in the
tree, so removing the first left the variable with ONE REACHABLE STATE and made the
`else` arm of eleven `case` statements unreachable code that compiles clean -- there
is no compiler diagnostic for an unreachable case arm, only for a missing one. A
two-state variable with one reachable state is a comment that compiles, and a worse
one than prose. `TLogSourceKind`, `lsBinary`/`lsDatabase`, `LogSourceKind`,
`LogSourceDescription`, the eleven cases and the `/EXPORTDB` arm are gone;
`uLogSource` no longer uses `PostUnit` and `uProgramMain` no longer uses
`uLogSource`. **The import path is untouched** -- `uLogBinaryFile` and `uLogImport`
read a `.TRW` to BUILD a database, with six fixtures pinning it. Orphans were
established by a call-graph walk, not inspection.

#### The `.dmg` carries an Applications link (`tr4w/build/mac-dmg.sh`)

The conventional macOS layout, so installing is a drag. **The link must not go into
`$stage`**, because that is also the tarball's root and `deploy-mac.sh` extracts it
into `~/Applications` -- a tar member named `Applications` pointing outside the
archive is at best confusing. The image is built from a `ditto` copy of the stage
plus the link; `tar tzf` reports no `Applications` member. `ditto`, not `cp`, because
by that point the stage holds a SIGNED and STAPLED bundle and `ditto` preserves
extended attributes, ACLs and symlinks -- measured on `mac-ci` against the real
5.0.20 stage, mounted, with `stapler validate`, `codesign --verify --deep` and
`spctl --assess` all rc 0.

### 5.0.20 (2026-09-21) - NY4I

#### The macOS menu bar was never DRAWN, not never installed (`src/ui/lcl/uMacMenuBar.pas`, `uMainForm.pas`)

The LCL installs the main menu in exactly one place -- `TLCLWindowCallback.Activate`,
reached from `windowDidBecomeKey`. That is an EDGE. The main form was **already** the
key window when the 5.0.19 promotion ran, so `makeKeyAndOrderFront` changed nothing,
no edge was produced, and that fix was a no-op in precisely the case it was written
for.

Measured on `mac-ci` rather than reasoned: `NSApp.mainMenu items=10`, all ten TR4W
titles, `NSApp.active=True`, 300 ms after the window appeared and before any pointer
moved. A hover cannot install a menu -- nothing in this program is reached by the
pointer entering the system bar.

- `ForceMenuBarRedraw` detaches the main menu and re-attaches it, because AppKit
  rebuilds the bar when the main menu *changes* and re-attaching the same `NSMenu`
  through the LCL ends at `setMainMenu` with an identical object.
- **The original account was wrong about NY4I's machine**: his startup restores no
  tool window at all. What it does do, and what no test run reproduced, is pass
  through the modal New Contest dialog.
- **Unrelated, found and not fixed**: an absolute path argument on macOS is taken for
  a Windows-style switch (leading `/`), so the file is ignored. Relative paths work.

#### Caption fitting (`src/ui/lcl/uPrefsForm.lfm`, `build/Lint-CaptionFit.ps1`, `test/ui/textfit/`)

Measured on both platforms in the form's own font: "Save and close" is 77px on
Windows and **85px on macOS** -- in an 85px button, before a Cocoa push button insets
its title inside the bezel. Windows fitted, which is why it shipped. The form asks for
`Segoe UI`, which does not exist on macOS. Translations into that same box reach
115px (es), 147px (ru), **163px (de)**.

- The three buttons take `AutoSize` + `Constraints.MinWidth = 85`, chained
  right-to-left with `AnchorSideRight`. Verified by rebuilding the row in code and
  running it on Win32 and Cocoa in en/es/de/ru -- every right edge and both 10px gaps
  land where designed. Only visible Windows change is btnOK 85 -> 103.
- **`Lint-CaptionFit` is structural, not metric.** A Windows host cannot know Cocoa
  metrics -- that is the `Lint-LinuxCompile` failure mode. It fails a captioned
  button-like control carrying a fixed width with no `AutoSize` and no `Constraints`,
  which makes the defect unrepresentable rather than detected. Ratchet **159**; floors
  (0 `.lfm` files, or fewer than 100 parsed controls, fails); `-SelfTest` fixture
  covering all five arms. **Labels are excluded on purpose** -- 283 set
  `AutoSize = False` and most are right to.
- Inventory: **404 fixed-width captioned controls across 46 forms**, 72 in Preferences.
  One clips today in English on **both** platforms: `uServerLogForm.btnCreateNewLog`,
  98px box against 122px of text.
- `uTextFitAudit` (run-time, `--textfit`) is the complement: it measures the real
  window but only sees forms an operator has opened, so it reports nothing headless.

### 5.0.19 (2026-09-21) - NY4I

#### A failed serial open was not DETECTED at all off Windows (`src/uSerialPort.pas`)

`tr4wserial.pas` documents `SerOpen` as returning 0 on failure. Only the **Windows**
body makes that true -- it maps `INVALID_HANDLE_VALUE` onto zero itself. The Unix body
is `fpopen`, which returns **-1**. `OpenRaw` tested `FHandle = NO_PORT` with
`NO_PORT = 0`, so the test was false for every failed open: it proceeded to
`SerSetParams`, `SerSetDTR` and `SerFlushInput` on fd -1, all silently failing, and
returned a working-looking port. **A radio on a port the user cannot open came up
looking connected and never answered.** Same class as the `SerBreak mSec = 250` split.

#### Serial open diagnosis (`src/uSerialDiagnosis.pas`, new)

Called from `TSerialPort.OpenRaw`, the single serial open in the program (callers:
`uFactoryRadioBase` x2, `logk1ea`, `uWinKey`, `uRotatorControl`). No LCL, so the
server still links.

- **The owning group comes from `FpStat` on the node, never a hardcoded name** --
  `dialout` on Debian/Mint, `uucp` on Arch, and on macOS `/dev/cu.*` is `root:wheel`
  and world-writable. Membership is decided by `FpGetgroups`, authoritative and
  file-free; gid to name only formats the message.
- **It diagnoses on `EACCES`; it never pre-flights.** A pre-check can disagree with
  reality (ACLs, `udev`, container mounts) and would be a second source of truth.
- It refuses to blame the group when the mode bits already allow this user, and
  degrades to the gid *number* rather than a wrong name -- macOS does not keep
  ordinary accounts in `/etc/passwd`, and the first draft called the operator
  "uid 501".
- **FPC's `users` package is not installed on `mac-ci`** (verified: 60 packages,
  `rtl-extra` present, no `users`, no `grp.ppu`), so `getgrgid` would have traded a
  Linux convenience for a macOS build failure. `/etc/group` is read instead.
- 8 tests / 27 assertions pin the decision without a device.

**`docs/PORT_IDENTITY_PLAN.md` step 5 is NOT stale** and was deliberately left: every
Linux and macOS node gets `Addressable := False` (`PortNumber` is 0), so
`FillSerialPortCombo` tags it `PORT_NONE`/unsupported. Enumeration (step 2) works;
selection does not. The working path is a hand-edited `controlPort` in `tr4w.json`.

### 5.0.18 (2026-09-21) - NY4I

#### Unreviewed translations now ship (`build/Make-LanguageRes.ps1`)

**Two** gates withheld them, and opening one would have looked like it worked while
changing nothing: `Make-LanguageRes` never emitted a fuzzy block, and LazUtils refuses
one at run time (`translations.pas:1223` tests `Item.Flags`). The generator now emits
a fuzzy entry with its `#,` line stripped, so the embedded copy is indistinguishable
from an approved one and there is no flag left to refuse. No LazUtils edit, no
load-time special case.

- **The `.po` files are untouched** -- zero changes under `i18n/`. The marker is the
  record that a string is unreviewed and the translators' tools depend on it.
  `-ReviewedOnly` restores both gates and prints a banner on every run otherwise.
- 4,755 reviewed + **22,493 unreviewed**. Ten catalogues shipped 2-3 usable entries
  before and now ship ~1,272 each. Empty-`msgstr` fuzzies are still dropped.
- Cost: `tr4w_languages.res` **1.49 -> 5.05 MB**, on every binary on every platform.
- It also answered the "config items are not translated" report: 445 of 451
  Preferences strings existed in Spanish and were withheld. Not the
  469-captions-ship-English problem, and not a harvest gap. Cabrillo keywords
  (`CATEGORY-ASSISTED`, `SINGLE-OP`, `HIGH`) are in no catalogue and must stay English.

#### Cocoa discards a caption at a parenthesised accelerator (`src/uNewContest.pas`)

`TCocoaStringUtil.removeAcceleration` -- verified byte-identical on `mac-ci`'s own
toolchain -- discards everything from `(` when an `&` sits inside it, the macOS
convention for a CJK accelerator hint. Every `NSButton` title passes through it. The
caption was `'Latest config file (Alt+&A):' + CRLF + <path>`, so the title became
`Latest config file` and the path went with it. Win32 and GTK delete only the `&`.

- The parentheses go; `Alt+A` is unchanged (documented in `keyboard_shortcuts.md`).
- **A second Cocoa defect in the same caption** would have bitten the moment the first
  was fixed: `SetText` switches to the square bezel for text containing a line ending,
  but `allocButton` -- the path a caption takes when assigned before the handle
  exists -- does not, and a rounded `NSButton` is fixed-height. `ReassertLatestCaption`
  re-sends it once the handle exists, empty-then-real because `RealSetText`
  short-circuits an unchanged value.
- The stored value is an **absolute path and stays one**: Browse legitimately opens a
  contest from any directory, so this is a station-level pointer, not a contest-scoped
  setting, and the `DOMESTIC FILENAME` name-not-path rule does not transfer.

### 5.0.17 (2026-09-21) - NY4I

#### A use-after-free in the LCL's Cocoa list box (`src/ui/lcl/uTelnetForm.pas`)

`lstConsole.ItemHeight := n`, on every drag-settle, is not a property write:
`TCustomListBox.SetItemHeight` calls `RecreateWnd` unconditionally (and carries the
LCL's own `// TODO: remove RecreateWnd`). `FinalizeWnd` frees the strings object via
the base `FreeStrings`, **which the Cocoa list box does not override**, while
`TLCLListBoxCallback.strings` still points at it and the callback is still installed
on the NSTableView.

Freed Pascal memory on macOS returns as Cocoa data, often an NSString's UTF-16
buffer -- which is why the faulting PC was `$00730074006F0070`, i.e. `s` `t` `o` `p`.
The 5.0.15 `EBusError` is the same read landing misaligned; aarch64 faults where x86
absorbs it. **One defect, two reports.**

- `ApplyRowHeight` branches on the **control**, not the platform: an
  `lbOwnerDrawVariable` list is re-asked through an empty `BeginUpdate`/`EndUpdate`
  and never assigns `ItemHeight`. `Style` is set on Darwin only, in `HandleCreate`
  before the handle exists.
- **Measured with a probe now tracked at `test/tools/listboxprobe/`**: the font change
  replaces nothing on either widget set (killing the BeginUpdate-straddle theory),
  `ItemHeight` recreates on both, and 60 rescales of a 7,000-line list under gtk2 do
  **not** fault -- neither gtk2 nor Win32 keeps a second reference. Cocoa-only.
- The measurement also killed the naive fix: on Win32 a list box measures an item at
  insertion and never again, so making everyone owner-draw-variable would have traded
  a macOS crash for clipped text on Windows.
- **The `Objects[]` packing is NOT the cause** and was deliberately not "fixed" as
  consolation -- nothing dereferences it.
- Still open: `lstConsole.Items` is unbounded; only an explicit Clear empties it.

#### A crash report records where the image was loaded (`src/uCrashLog.pas`)

The macOS binary is PIE and slid, and the log recorded no base, so a frame could not
be resolved even in principle -- proven by parsing the published 5.0.16 Mach-O: un-slid
the image tops out near `0x101DC0000`, and the reported frame was above it.

- `dladdr` (`dli_fbase`/`dli_fname`/`dli_sname`) on Linux and macOS;
  `_dyld_get_image_vmaddr_slide` for the slide; `exeinfo.GetModuleByAddr` on Windows.
- **`GetModuleByAddr` CANNOT work on Darwin** -- `exeinfo.pp` delegates to a hook
  assigned only under `FIND_BASEADDR_ELF`, so it returns a nil base. Verified before
  use rather than trusted.
- The header carries the `atos` command line; frames gain `[image+$offset]`. Every
  path degrades to the old output plus an explicit "image base UNKNOWN" line -- a
  crash handler that faults is worse than one printing bare numbers.

### 5.0.16 (2026-09-21) - NY4I

#### macOS carries its own OpenSSL (`build/build-unix.sh`, `build/mac-sign.sh`, `src/utils/uOpenSSLLoader.pas`, `src/uAppPaths.pas`)

**Not Indy** -- TR4W's HTTPS has been `fphttpclient` + `opensslsockets` since
2026-09-09. FPC 3.2.2's Darwin loader composes `<name><version>.dylib` and only ever
tries `.1.1`, `.11`, `.10`, `.1.0.x`; `.3` is not in the list and plain `libssl.dylib`
is skipped. Apple ships no OpenSSL. So the loader searched Homebrew and MacPorts and
found neither. **`mac-ci` HAS Homebrew openssl@3**, which is why no build saw it.

- `Contents/Frameworks` carries `libssl.3`/`libcrypto.3`, install names rewritten to
  `@loader_path`, ad-hoc re-signed and verified; packaging fails the stage if there is
  no source, or if anything outside `/usr/lib`, `/System` or `@loader_path` survives.
- The loader looks there first and sets `DLLVersions` to the suffix of the file it
  located, so FPC asks for the real name. **The symlink farm is gone.**
- **`install_name_tool` invalidates a code signature, and on Apple Silicon that is a
  SIGKILL inside `dlopen`** -- exit 137, no output at all. The signed flow would have
  re-signed and hidden it; every unsigned developer build would have been an app that
  kills itself on first URL.
- Proven on `mac-ci` against TR4W's own units: 106,119 bytes of `cty.dat` fetched and
  verified against the shipped `cacert.pem`, with `DYLD_PRINT_LIBRARIES` showing zero
  Homebrew images. Hardened runtime and library validation pass with the real
  Developer ID; no `disable-library-validation`.
- `PrivateLibraryDir` was required, not cosmetic -- `Lint-AppPaths` fails a path
  composed outside `uAppPaths`.

#### Socket Error # 107 at shutdown (`src/radioFactory/uFactoryRadioBase.pas`)

`TIdIOHandlerStack.Connected` performs a real `ReadFromSource` and swallows only
`SHUTDOWN`, `CONNABORTED` and `CONNRESET`. `Id_WSAENOTCONN` is not in that list and
maps to C `ENOTCONN` -- **107 on Linux**, a different numeric space from Windows'
10057. `TIdTCPClientCustom` does not override `Connected`, so there is no client-level
mitigation.

- `SocketIsConnected` (protected, on the base -- one idiom for all registrations)
  answers False on any exception and reports at Debug. A probe that failed has already
  answered the question.
- **A second defect in the same routine**: `Disconnect` joined the reading thread
  *inside* the arm that closed the transport, so a network radio that never connected
  left its thread running while the object was torn down around it -- every platform,
  Windows included. The join is unconditional now.
- `WaitForPollingThreadWithMessages` did nothing off Windows and the recorded reason
  was stale. `WaitForThreadTerminate` is the wrong reach: FPC's Unix body is an
  **unbounded `pthread_join`** that ignores the timeout, trading a race for a hung
  exit. It is a bounded flag poll, and a wait that times out now says so.

#### Reveal a path in the file manager (`src/utils/uPlatformProcess.pas`, `MainUnit.pas`)

The menu arm built `explorer /select,` and handed it to a Windows-only launcher whose
off-Windows arm returns False and writes a warning nobody reads.
`RevealInFileManager` owns the gate: a directory goes through `LCLIntf.OpenDocument`,
a file is revealed where the platform has a verb (`explorer /select,`, `open -R`), and
Linux gets the containing folder because freedesktop has no reveal verb. Failure
raises a dialog naming the path.

- The `Pos` dot heuristic is gone -- it asked the *spelling* whether something was a
  file, so a contest directory named `CQWW.2026` was treated as one.
- **`TR4W_LOG_PATH_NAME` is the CONTEST directory**, not the log directory -- the
  Russian catalogue reads "open contest folder". The menu id is still
  `menu_log_file_properties`. Neither renamed.
- **`Invoke-MenuCommand.ps1` no longer drives the menu**: it posts `WM_COMMAND` with a
  TR4W id against an LCL `TMainMenu` whose ids are the widget set's. A green smoke run
  shows the process survived, not that a menu item works.

#### `[SaveRect]` was 85% of the log (`MainUnit.pas`)

21 Trace lines every 5 seconds, each reporting that nothing happened. Now: a closed
window is counted, an open one gets a line only when the rectangle differs, and the
summary repeats only when it differs from the last. A 50-second idle session went from
~210 lines to **1**; move a window and it is 2. **Level unchanged.**

**Reported, not fixed**: `[EnsureRect]`'s `GetMonitorInfo` is `external 'user32.dll'`
behind a Windows gate with an else-arm returning False unconditionally -- so off
Windows saved window positions are never validated against the actual screens.
`Screen.MonitorFromRect` is the portable replacement.

#### The DX cluster window (`src/ui/lcl/uTelnetForm.*`, `uPrefsForm.pas`)

- The form carried **no `Constraints`** and its seven toolbar buttons sat on hardcoded
  `Left` values ending at 732, so it could be dragged over its own buttons. They lay
  themselves out now (`alLeft` + `AutoSize`), and the minimum is **derived** from the
  laid-out strip after the run-time captions are assigned -- 495px on Cocoa, not the
  Windows design figure. Stated on the panel, not the form, so nothing has to know the
  frame width. A restored too-small rectangle heals: the restore precedes `OnShow`.
- **The stale "no DX clusters defined" prompt was a read-before-write**:
  `TelnetRefreshClusterList` re-reads the store from disk and Preferences called it
  from `CaptureProfileFields`, which always runs **before** `SaveStore` writes that
  file. Adding a first cluster left the prompt up until the window was reopened. One
  call moved; it also stops running on every keystroke.

#### Browse listed the wrong directory (`src/uNewContest.pas`)

`PrepareForm` listed `TR4W_PATH_NAME` = `uAppPaths.DataDir`, which on macOS is the
read-only `Contents/Resources` inside the bundle. The `.db` creation site in the same
file was fixed on 2026-09-10 with a comment reading *"ContestDir, NOT TR4W_PATH_NAME,
AND THAT IS THE WHOLE FIX FOR A CLASS OF BUG"*; the **listing** site was missed. On
Windows the two are the same directory, which is why it survived.

### 5.0.15 (2026-09-20) - NY4I

#### "Must not block" is not "must not wait" (`.github/workflows/release.yml`)

`needs:` is the only thing in Actions that makes a job **wait**. Keeping
`build-linux`/`build-macos` out of the release job's `needs:` -- so a Unix failure
could never withhold the Windows installer -- also meant the release never waited for
them, and the download steps are `continue-on-error`, so a late artifact was
**silently absent**.

Measured, v5.0.14 (run 35531435287): every job reported success and the release
carried **no macOS artifacts**. The `.dmg` was built, signed, notarized and uploaded;
the release job downloaded at 19:17:33 and the macOS job finished at 19:17:45. Linux
made it by two seconds. Every release before that had been racing.

The shape that satisfies both rules: the optional jobs **are** in `needs:`, and the
`if:` never consults their result -- `!cancelled()` (not `always()`, which also
releases a cancelled run) plus the event gate and explicit success requirements for
the genuine prerequisites. Any status-check function switches off the implicit success
gate, so those have to be restated. A release now also warns, per expected artifact,
when one is absent, with the producing job's result beside it.

### 5.0.14 (2026-09-20) - NY4I

#### The order settings arrive in is part of a contest's correctness (`src/uLogStore.pas`, `src/trdos/fcontest.pas`)

`ARRLDXCW`/`ARRLDXSSB` branch on `Settings.My.Country = 'K'` or `'VE'` to choose
between a power exchange and a domestic-QTH exchange. `LogStoreApplyContestConfig`
applied `CONTEST` first -- whose effect runs `FoundContest` -- and the config rows
after, unordered. So on a log opened from its `.db` the country was derived from an
**empty** `MY CALL`, and the exchange decision was taken from it. The re-derivation at
the foot of that routine fixes the country and **cannot retract the decision**.
`MY CALL` is hoisted ahead of `CONTEST`.

Bench symptom: ARRL DX SSB rejected `K` (a kilowatt) from an Italian station as an
"Improper domestic QTH".

Also: **a contest-scoped setting holds a NAME, never a resolved path.** Those rows are
captured into the contest `.db` and re-applied on every open, so a path pins a log to
one machine. `DOMESTIC FILENAME` held a full path and `FoundContest` APPENDED to it,
producing a doubled path; under an AppImage, whose mount point is new every launch, it
broke on the second run.

### 5.0.13 (2026-09-20) - NY4I

#### The mac toolchain must be one install (`tools/fpc-unix-paths.sh`)

`fpc_darwin_link_flags` now asks `xcrun --sdk macosx --show-sdk-path` first, falls
back, and **fails loudly** rather than guessing. The failure it fixes was the machine,
not the tree -- proven by rebuilding the v5.0.11 tag on the same box and getting the
same link error.

### 5.0.12 (2026-09-20) - NY4I

#### macOS signing and notarization (`build/mac-sign.sh`, `build/build-unix.sh`)

- **The Developer ID key lives in `mac-ci`'s keychain, not in a secret**, and must
  stay that way -- the worst a bad workflow can then do is ask that machine to sign.
  The repo secrets are the notary API key only.
- **Signing sits BETWEEN staging and archiving**, so a failure leaves no tarball and no
  `.dmg`: an unsigned build is an ABSENT build, not one a cleanup step is trusted to
  delete.
- **`notarytool --wait` can exit 0 on a rejected submission.** Gate on the parsed
  `status: Accepted`, then `stapler validate` and `spctl`. **A pipeline hides an exit
  status** -- `stapler validate` piped to `tail` returns 0 while printing failure.

#### AppImage (`build/build-appimage.sh`)

**Unversioned `.so` symlinks are required**: FPC's gtk2 binding `dlopen`s
`libgdk-x11-2.0.so`, and without the symlink the AppImage loaded the **host's** GTK
and hung. Note `ldd` is collected for the executable only and does not recurse into a
`dlopen`'d library, so **HamLib is absent from the AppImage entirely** and every
HamLib-backed radio is non-functional there.

#### Startup no longer reads `tr4w.ini` (`src/uProgramMain.pas`, `src/uCFG.pas`)

NY4I: *"calling `ReadInConfigFile(cfgINI)` that does nothing is pointless and should
be removed."* The call is gone and `cfgINI` is no longer a member of `TCFGType`. The
ini is the converter's input. There is deliberately **no in-program detector** telling
an operator to convert -- one was written and withdrawn the same day; that message
belongs to setup.

### 5.0.11 (2026-09-19) - NY4I

- One home for every station setting; Windows asks for the display language;
  verifying a backup no longer alters it.

### 5.0.10 (2026-09-19) - NY4I

- A Language setting in Preferences; macOS detects the user's language; every
  translated run no longer crashes at exit.

### 5.0.9 (2026-09-19) - NY4I

- Fresh-install settings: log level has one home, the settings object stops leaking,
  COMPUTER ID stored and cleared properly, the MP3 recorder retired.

### 5.0.8 (2026-09-19) - NY4I

- New Contest keeps the operator's callsign; four leaks and overruns fixed;
  `uHPTimer` and the `Move` counter.
- `LogStoreBackup`'s orchestration extracted into `uLogBackup` and pinned with 15
  tests; three dead DOS-era keyboard loops and the four helpers only they called
  deleted.

### 5.0.7 (2026-09-18) — NY4I

#### Reads of uninitialised locals — 14 of them (`src/trdos/`, `src/uADIFExchange.pas`)

Every one acted on a value off the stack. FPC reports them; nothing had acted
on the report. The population was **20**, not the 23 the audit claimed — that
figure added three unrelated warning classes together.

- **`logscp` gated a `halt` on a stack value, at three sites.** `sReadFile`
  returns a *boolean*, not a byte count, and the `BlockRead` that once set
  `BytesRead` is commented out two routines above — so whether TR4W shut
  itself down was decided by whatever occupied that slot. It asks `sReadFile`
  whether it worked now, and `BytesRead` is deleted.
- **`uADIFExchange`'s `contacts`, `pnr` and `PreviousQTHString` were globals
  moved to locals**, so the 61 exchange arms could move verbatim. A global is
  zero-initialised and a local is not — the extraction itself introduced the
  defect. `postunit`'s own `PreviousQTHString` had the same shape.
- `CfgCmd` handed `CheckCommand` two garbage ShortStrings; `logstuff` wrote
  garbage into the multi-message dedupe table (now deterministic, **not**
  correct — the N6TR parse is still commented out); `logsubs2` `Inc`'d
  `nMultCount` from the stack and then switched on the total; `logwind`
  carried a duplicate alarm test comparing two stack values whose only live
  effect was advancing the alarm schedule at random.

**Six warnings are left on purpose.** Three are in routines nothing calls —
`SendKeyboardInput`, `TimeAndDateSet`, `PacketMemoryRequest` — and three are
genuinely guarded by a flag set in the same branch.

#### An executed `.cfg` was never parsed (`src/trdos/CfgCmd.pas`)

`ProcessConfigInstruction` declared `ID` and `CMD` and handed them straight to
`CheckCommand` without ever putting anything in them, so **every line of a
config file run with ctrl-V or EXECUTE was ignored**. The split is
`EnmuCFGFile`'s, copied rather than invented, in ShortString to avoid two
narrowing conversions. The comment-marker test now skips the same four
characters the real reader skips.

#### CW speed sync is decided from the wire (`src/radioFactory/uFactoryRadioBase.pas`)

`rcCWSpeedSync` says a radio *accepts* a keyer-speed push; for a radio reached
through a server that is not the whole answer. The base now remembers the
speed it pushed and compares it with the speed the radio reports back — same
number it took, different number it did not — and stops after one log line.
`Connect` clears the latch, so a refusal is a fact about a session.

**Nothing knows which server it is talking to**, deliberately (NY4I). The
value is the only generic evidence: a server that reads a set as a get replies
under the *same name* carrying its own number.

#### `/RESCORE` could not fail (`src/uProgramMain.pas`)

It ended in an unconditional `Halt(0)`, so a headless rescore that met a
damaged or unwritable log disabled the store partway and still exited zero. It
checks `LogStoreIsUsable` and exits **2**, matching `/IMPORTLOG`.

#### The contest log is checked for writability on open (`src/domain/uLogDatabase.pas`)

`CheckWritable` runs from `EnsureOpen` beside the integrity check, fail-closed:
directory first (WAL needs `-wal`/`-shm` beside the file), then the read-only
attribute, then the file. A lock probe was tried first and is **measurably
wrong** — `BEGIN IMMEDIATE` succeeds on a read-only file and only a page write
raises — so it is a same-value `PRAGMA user_version` write. The test caught
that, not review.

Also fixed: `Disable`'s `ShowMessage` was unguarded, so a damaged log met in a
headless run opened a modal with no operator and **hung** the batch.

#### Dead code and tooling

- **The two-letter crunch is deleted** (`logdupe.pas`) — it ran on every
  keystroke and produced nothing anyone reads: the list it fills has its own
  declaration commented out, and all three callers discard the result. It also
  carried an empty loop over two uninitialised bounds, which the build emits
  because **there is no `-O` anywhere in this build**.
- `test/tools/portprobe` — prints what `TComPortEnumerator` reports. The
  enumerator's unit test is environment-independent by design, so it cannot
  answer "what does TR4W see on this adapter".
- `.gitignore`: a Unix executable has no extension, so `*.exe` matched none of
  the native test binaries.

### 5.0.6 (2026-09-17) — NY4I

#### CW over TCI — two defects, both silent on the air (`src/radioFactory/uRadioTCI.pas`)

- **The receiver index was missing from `cw_macros`** (`SendCW`). TR4W sent
  `cw_macros:<text>;` while the same unit quoted the grammar as
  `cw_macros:<trx>,<text>;` 745 lines above. Against a conforming server that
  produced zero KY commands, zero log lines and zero replies -- bench-verified
  against a real K4. AetherSDR tolerated the short form, which is why it
  survived. Now `cw_macros:0,<text>;`; 0 because TR4W drives receiver 0 only, a
  second receiver being a second radio slot rather than a second index.
- **No prosign grammar was declared**, so `CWProsign` returned `handled=False`
  and TR4W's single-character tokens reached the payload as literals. Measured:
  `^` keyed a literal colon (TCI escapes `:` as `^`, decoded first), `!` keyed
  **VE**, `+` and `=` were correct *by coincidence*, and `<` never reached the
  keyer at all -- it is the speed-down marker, so it split the message and keyed
  the remainder 5 WPM slower. Declared
  `CWProsigns(' ', '', '|AR|', '|SK|', '|BT|')`: the half space is a plain space
  (`^` is decoded before any prosign handling and has no escape), and SN is
  *consumed* as on Elecraft, since `|SN|` is absent from the K4 table and an
  unknown token keys its letters.
- **Payload escaping** -- `:`->`^`, `,`->`~`, `;`->`*`, or a comma ends the
  argument and truncates the message. One hand-written pass rather than
  `StringReplace`: this unit is `UnicodeString` via `tr4w.inc` and the selected
  `StringReplace` overload is `AnsiString`, so three calls converted in AND out
  -- six implicit conversions that broke the narrowing ceiling.
- **`<` and `>` are deliberately NOT stripped here.** Both are handled a layer
  up: `>` is `RITClear` and `SendCrypticMessage` (`logsubs1.pas:219`) deletes it
  before the keyer sees it; `<` is the SK token. A strip in the transport would
  be a second copy of a rule that already exists, and copies drift.
- Pins added in `uTestRadioTCI`; `uTestCWFraming`'s undeclared-grammar test
  retargeted onto a local `TFactoryRadioBase` stub, since it pins the
  BASE-CLASS default and was using TCI only because TCI happened to declare
  nothing.

#### Validators -- TRegExpr is wrong on aarch64 (`src/trdos/logstuff.pas`)

- **`IsValidGUID` and `IsValidPOTAPark` are hand-written character tests now.**
  FPC's TRegExpr 0.987 discards the bounds of a counted quantifier on a SIMPLE
  atom when built for aarch64-darwin: `/^a{2}$/` matched `a`, `aa` AND `aaa`;
  `/^\d{4,5}$/` matched `123` and `123456`. On a GROUP, `(ab){2}`, the same
  construct is correct -- which matches the engine's own
  `EmitSimpleBraces`/`EmitComplexBraces` fork, so it is an upstream defect.
  Measured on three targets, same engine version: i386-win32 and x86_64-win64
  pass every case, aarch64-darwin fails six.
- **It reached operators**: `IsValidPOTAPark` has four live callers and accepted
  `U-1234`, `USA-1234` and `US-123` on macOS; `IsValidGUID`, on the ADIF import
  path, rejected well-formed GUIDs. Fidelity was the rule -- the replacements
  accept exactly what the patterns accepted, INCLUDING the looseness (every
  hyphen and brace in a GUID is independently optional). Range comparisons
  rather than `in ['0'..'9']`, since this unit's `string` is `UnicodeString` and
  a `WideChar` against an `AnsiChar` set is the silent size mismatch this tree
  has paid for before. `uRegex` is kept for `bench_callsign.lpr`.

#### Unix builds -- two managers that only fail at run time (`tr4w.lpr`, `tr4wserver.lpr`, `tr4w_unit_tests.lpr`)

- **No program file linked `cwstring`, and `tr4wserver.lpr` linked neither
  `cwstring` nor `cthreads`.** On Unix these managers exist only if linked, and
  both fail at RUN time -- so every Windows oracle and every Unix COMPILE passes
  regardless. Found by running a probe on mac-ci: it printed one line and died
  with `ENoWideStringSupport`. `cthreads` must be first (initialization runs in
  uses order); both precede `Interfaces`, as Lazarus itself generates.

#### macOS and Linux in CI (`.github/workflows/release.yml`, `tr4w/build/build-unix.sh`)

- **`release.yml` gained `build-linux` and `build-macos`** on two self-hosted
  runners registered against this repo. Both are `continue-on-error` and
  deliberately ABSENT from the release job's `needs:` -- a Unix failure must not
  withhold the Windows installer (NY4I). `fail_on_unmatched_files` became
  `false` for that to hold: left `true`, a missing Unix tarball would have
  failed the release step and done it by the back door.
- **Linux runs its tests under `xvfb`.** The test binary links the LCL, so gtk2
  opens a display at startup and on a headless runner aborts with `cannot open
  display` BEFORE printing any tally -- which reads as a crash. Without it the
  stage reports an empty failure; with it, 88 suites and 14,777 assertions run.
- **macOS pins `FPC_HOME`/`LAZARUS_DIR`** to one install (unpinned,
  `build-unix.sh` can pair one install's compiler with another's LCL -- the
  mismatched-RTL failure that reports `Can't find unit LCLIntf` for a unit that
  is plainly there) and gets a preflight that fails with the REAL reason when
  the cocoa widgetset is missing, rather than dying later on `Can't find unit
  Interfaces`.
- **A DMG is produced beside the tarball** (`build-unix.sh`, Darwin arm). A
  notarization ticket staples to a disk image, not to a `.tar.gz`. The tarball
  stays because `deploy-mac.sh` installs from it; both are made from the same
  `$stage` so they cannot drift. `hdiutil` failing is reported, not fatal -- the
  tarball has already shipped by then.

#### Build tooling (`tools/gen_main_elements.py`, `tools/win32_sites.py`, `tr4w/build/Run-Lints.ps1`)

- **`gen_main_elements.py` hardcoded the repository root**, so
  `Lint-MainElements` read one machine's tree regardless of where it ran. On the
  CI runner that path does not exist, the regex matched zero rows, and all 48
  elements reported missing -- which failed the v5.0.4 release build. The lint
  had therefore never been able to pass on any machine but the one it was
  written on. It also failed as a FALSE NEGATIVE: checking a clean clone
  elsewhere reported "the .lfm is current" about a tree it never opened. Both
  paths derive from `__file__` now; `win32_sites.py` carried the same shape.
- **`Run-Lints` counted a lint that does not exist.** The failure summary printed
  `$failed of ($ran + $failed)`, and those counters overlap -- a lint that ran
  and then failed was counted twice, so 37 registered lints with one failure
  printed "1 of 38". Invisible on a green run, which is why it survived. Now
  `$lints.Count - $skipped`.
- **`Lint-BraceComments`** added: a `{$DIRECTIVE}` inside a `{ }` comment that
  closes on the same line now fails the build. Vendored Indy's brace-less idiom
  is deliberately allowed.
- **`Count-LivePChar.ps1`** added, mirroring `Count-LiveAsm.ps1`. A raw grep
  over-reports by ~10x (424 mentions against 44 live), because this tree
  documents its own pointer removal heavily. Deliberately not a lint and with no
  ceiling: every remaining mention is a foreign-API boundary, so zero is not the
  target.

#### Pointer and string removal (many units)

- **~40 commits** continuing the `PChar`/`PAnsiChar` elimination: spelling
  tables, config loaders, the Cabrillo writer, the server client table, the
  contest and QSO-party tables, `TF` helpers returning pointers into a shared
  buffer, and the deletion of `uAnsiStr`, `uCFormat`, `CharArrayToAnsi`,
  `CID_TWO_BYTES` and five unused `PAnsiChar` helpers. Live count is now **44 in
  `src`, 69 tree-wide**, all of them foreign-API declarations or calls into them.
- **Defects fixed along the way, not incidental**: a CTY.DAT reload writing past
  the end of the country table; `CheckCommand` writing a NUL into its caller's
  variable; a config line over 255 bytes overrunning a stack buffer; two buffer
  reads running past their end and six more reading through their bounds; five
  dialogs and eight download messages displaying one character because
  `PAnsiChar` is a cast rather than a conversion.
- **The binary plug-in subsystem is deleted** -- the log it sorted is SQLite now,
  and the DLL was never shipped by the installer.
- **The private-font gate moved into `uPlatformFonts`** -- `AddFontResourceW` was
  in `uProgramMain` and its matching `RemoveFontResourceW` in `logsubs2`, an
  acquire and release six hundred lines and one subsystem apart. A failed font
  load is now reported rather than discarded.

#### Preferences and the band plan editor — the editor had no way in

- **The band plan editor was unreachable from anywhere in the program**
  (`src/uCFG.pas`, `src/ui/lcl/uPrefsForm.pas`). Its only caller is
  `uOption.pas:746`, reached by activating a `ctFreqList` settings row -- and
  `79d4b6f0` ("empty Ctrl-J") flipped the only two such rows, `BAND MAP CUTOFF
  FREQUENCY` and `FREQUENCY MEMORY`, from `csOld` to `csOwned`, which the Ctrl-J
  list builder skips. Preferences showed them disabled, correctly (they are
  multi-valued `[BAND PLAN]` rows and a bound edit box could replace a whole band
  plan with one frequency). They now carry an **Edit...** button instead, still
  unbound, gated on a new `CFGCommandIsFreqList` -- a refinement of
  `CFGCommandIsList`, since both kinds stay unbound but only this one has an
  editor behind it. Bench finding F3.
- **The band plan dialog is resizable and readable** (`uBandPlanForm`). Column
  widths are measured from the text -- headings in `TitleFont`, data in `Font`,
  because the grid paints them in different fonts -- instead of a flat 110px that
  clipped `BAND MAP CUTOFF FREQUENCY`. That width becomes `Constraints.MinWidth`,
  so it is a floor rather than a fixed size; surplus width is spread across the
  three frequency columns on every resize, recomputed from the minimums so
  repeated drags cannot compound. Height is pinned to the row count: with eleven
  bands and no scrolling to do, extra height could only be empty grid.
- **Its position is remembered** under `"BandPlan"` in the `windows` section of
  `settings\tr4w.json` -- the same store the main window's own windows use, not a
  second mechanism. Saved on every close including Cancel; a rect that no longer
  intersects any monitor is refused and the dialog centres instead, since it is
  modal and restoring it off-screen would look like a hung application.

#### Dialog ownership — a modal could hide behind its own application

- **Every LCL dialog is now owned by the TR4W main window** (`uLCLFormHelpers`,
  and the nine dialogs that called `ShowModal` directly). `CreateTR4WMainForm`
  uses `TTR4WMainForm.CreateNew(nil)` because `Application.Run` is never called,
  so `Application.MainForm` is nil and dialogs were owned by the LCL's hidden
  Application window. The taskbar button belongs to the main form, so clicking it
  raised the main window and left the modal dialog behind it, with no way to
  reach it but hunting (NY4I, 2026-08-21). `OwnFormByMainWindow` sets
  `PopupParent`/`PopupMode`, which is the LCL's supported route to
  `GWL_HWNDPARENT` and survives a handle recreation.
- **Dialogs now centre over the main window.** `Position = poMainFormCenter`
  silently degrades to `poScreenCenter` when `Application.MainForm` is nil
  (`customform.inc:1265`), so no converted dialog has ever centred where it said
  it would. `CentreOverMainWindow` does it explicitly. `Application.MainForm` was
  deliberately NOT set: the LCL treats the main form closing as application
  shutdown, which is not a thing to change under a hand-rolled message loop
  without a bench run.
- **One door.** Both are applied inside `ShowModalOverWin32Parent`, and the nine
  dialogs that called `ShowModal` directly were repointed through it with parent
  0 -- AltD, AutoCQ, Beacons, CT1BOH, Log Compare, LPT, Program Message, Send
  Spot, Window Manager.

#### Preferences navigation — parents looked like leaves

- **Chevrons appear on the four sections that have children**
  (`uPrefsForm.lfm`). `tvoShowButtons` was set but `tvoShowRoot` was not, and
  `treeview.inc:5574` draws an expand sign on a TOP-LEVEL node only when
  `tvoShowRoot` is present -- so Hardware, Operating, CW Settings and External
  Software gave no sign they opened. `ApplyChevrons` had been emptied in the
  FMX->LCL conversion and now records why.
- **Clicking an already-selected parent toggles it** (`tvNavMouseDown`). The
  expand lives in `tvNavChange`, which fires only when the SELECTION changes, so
  a branch could be opened but not closed by the same click that opened it.
  Handled on mouse-DOWN, while `tvNav.Selected` still names the previous row;
  clicks on the expand sign itself are left to the tree.

#### Lint — `Lint-FormFields` accused correct code

- **A wrapped method declaration is no longer read as a field**
  (`build/Lint-FormFields.ps1`). Its field regex matched the continuation line of
  a two-line `procedure` declaration, reporting *published field 'Shift' has no
  component* -- the false positive this lint's own header calls "the worst kind",
  since it accuses correct code of the defect the lint exists to catch. Parameter
  lists are now stripped before field matching (Pascal parameter lists do not
  nest), with a `wrapped_method_declaration` fixture added; self-test 8/8.

#### Build hygiene — the Delphi DCU artifacts are gone from the working tree

- **All 3,601 `.dcu` files deleted (86.7 MB), including the entire per-language
  cache `tr4w\target\dcu-cache\<lang>\`** for the eight language variants
  (cze/esp/ger/mng/rom/rus/ser/ukr), plus the canonical ENG DCUs in
  `tr4w\src\`, the vendored Indy DCUs in `tr4w\include\`, and the unit-test and
  `tr4wserver` output. The empty `dcu-cache` directories went with them.
- **THIS DELETION DOES NOT APPEAR IN ANY COMMIT, which is the reason it is
  written down here.** Not one of the 3,601 was tracked -- every one was matched
  by `tr4w\src\.gitignore` or the root `.gitignore` -- so `git status` was
  byte-identical before and after. Without this entry there is nothing anywhere
  to explain where 86.7 MB of a working tree went.
- **Nothing needs them.** FPC cannot read a `.dcu` at all; it reads `.ppu`/`.o`
  from `build-out\`. A fresh clone contains none (they were never tracked) and
  still builds to a setup `.exe`, which is what `tr4w\build\Test-FreshClone.ps1`
  verifies -- so the build's independence from these files is proven by
  construction, not asserted. Every one was last written 2026-08-13, the day the
  toolchain moved to FPC, and a Delphi build is not reproducible on this tree in
  any case since the FMX twins were deleted on 2026-08-17.
- **The per-language cache mechanism itself is described under 4.147.19** (the
  DCC32 `/N` flag, the `.dcu-managed-by-fullbuild` marker). That machinery went
  with the language matrix on 2026-08-13; this removes the last artifacts it
  left behind.
- **No evidence was lost.** The one `.dcu` this project ever used as evidence --
  `uDocumentation.dcu`, which settled what `csNew`/`csOld` mean in `CFGCA`
  (`docs/CFG_COMMAND_TABLE.md`) -- has not been on disk since it was untracked
  long ago, and survives in git history in both repositories.

---

## The Delphi 7 (4.x) history starts here

**Everything below this point is the Delphi 7 (4.x) history, inherited when this
repository was branched.** It is kept because it is the accurate record of that
line, and it is not maintained here.

The 5.x rewrite -- the FreePascal/LCL port -- is **1,112 commits** and is
deliberately NOT backfilled into this file. Reconstructing it as changelog
entries would produce something nobody would read and nobody could verify.
Where that work IS described:

- `CLAUDE.md` -- the architecture and what changed, kept current
- `docs/` -- one document per subsystem, with the reasoning
- the git history itself, whose commit messages carry the detail

**The 5.x line is ABOVE**, from the baseline marker at the top of this file
forward -- one entry for developers here, one for operators in
`RELEASE_NOTES.md`, both in the same commit.

---

## 4.149.x — July 2026

### 4.149.00 (2026-07-02) — NY4I

#### Radio Control — Network Icom & K4 Serial

- **Network Icom liveness now keyed on CI-V data freshness** (`src/uRadioIcomBase.pas`, `src/uIcomNetworkTransport.pas`, `src/uIcomNetworkTypes.pas`) — Issue #1062 (PR #1063). A powered-off network Icom (reproduced on the IC-7760, CI-V over UDP) left the session in `icsConnected` forever because UDP is connectionless — no socket-close signal like the TCP-based K4. `GetIsOperational` (network path) now requires **both** `state = icsConnected` **and** a new `CivDataFresh` property (inbound CI-V seen within `ICOM_CIV_OPERATIONAL_TIMEOUT_MS = 3000`, ~6 missed `PollRadioState` cycles), evaluated on the reliable polling thread. Power-off now turns the freq display red and sets UDP `<IsConnected>false</IsConnected>` within a few seconds; recovery uses the existing stuck-handshake recycle. Mirrors the serial-radio approach from PR #1055.
- **K4 serial band now derived from frequency** (`src/uRadioElecraftK4.pas`) — PR #1067. On serial the K4 runs with AI off and `PollRadioState` polls only `IF;FB;`, so a `BN` (band-number) response arrives only once at connect — the band label froze at the startup band while frequency kept updating (e.g. 21.278 MHz still shown as `20SSB`). `TK4Radio` was the only modern radio class setting a VFO `.frequency` without also setting `.band`. `FreqToRadioBand(hz)` is now applied at each frequency-assignment site (`ParseIFCommand` active VFO, `FA`, `FB`), matching the Icom/Flex/TS-890 pattern; band is authoritative from frequency on both serial and network, independent of `BN`.

#### External Logger — DXKeeper (`src/uExternalLoggerBase.pas`, `src/uExternalLogger.pas`, `src/uEditQSO.pas`) — Issue #957 (PR #1064)

- **Off-thread outbound send queue, one connect-per-command.** DXKeeper's TCP service reads exactly one command per connection then closes the socket, discarding anything else buffered. TR4W's edit path sent `deleteqso` + re-log `externallog` back-to-back on one connection; they coalesced into a single TCP segment, so DXKeeper ran the delete and silently dropped the re-log — edits never arrived. Replaced the persistent-connection assumption with a `Log`/`Delete`/`Replace` queue drained by a dedicated `TSenderThread` (main thread only enqueues — no socket I/O on the UI thread); DXKeeper overrides `DeliverCommand` with connect-per-command.
- **Atomic QSO-edit replace.** `Replace` sends the re-log only if the delete succeeded (delete forced first — QSO identity is `CALL`+`QSO_DATE`+`TIME_ON`, unchanged by a mode edit); a half-done replace is logged loudly, never silent. `DeliverWithRetry` adds bounded interruptible-backoff retry; `ShutdownDrain` flushes on destroy and logs undelivered ops. The 2 s main-thread `Sleep` workaround in `uEditQSO.pas` is removed.

#### Contest Data — IARU HQ (`tr4w/target/dom/iaruhq.dom`) — PR #1066

- **IARU HQ multiplier list cross-checked against field `INITIAL.EX`.** Added 12 HQ abbreviations present in on-air data but missing from the DOM (arat, arukr, crac, erasd, frs, marp, sars, saru, shrak, svgrs, varc, vrona); removed 2 official spellings that conflict with the on-air form (`verona`→Curaçao sends VRONA; `aras`→Azerbaijan sends FRS) so each country resolves to a single multiplier. Net +12 / −2.

#### Tooling — TRMASTER builder (`tr4w/tools/trmaster/`) — PR #1068

- **Curated callsign-history name layer + QRZ club/org cache fix.** Offline `TRMASTER.DTA` builder only (nothing runs inside TR4W). Adds a curated on-air-name layer from N1MM-style history files (`ICWC-MST-*`, `K1USNSST-*`, `Names_VE2FK-*`) via new `--history-glob`/`--history-file`; name precedence is now CWops > FOC > history > seed > QRZ. QRZ club/org entries get `ttl=0` (never re-queried), derived retroactively from the stored `qname`.

---

## 4.148.x — June 2026

### 4.148.17 (2026-06-22) — NY4I

#### Window position restore is monitor-aware (`src/MainUnit.pas`) — Issue #739 (PR #1058, #1059)

- **Saved window positions are validated against the current monitor layout at startup.** New `EnsureRectOnScreen` tests each restored rect (`MonitorFromRect` + `GetMonitorInfo`, imported from `user32` since Delphi 7's `Windows` unit doesn't surface the multi-monitor API) against the nearest monitor's work area. A window saved on a monitor that's no longer present (laptop undocked, external display removed, resolution lowered) is clamped back on-screen, cascaded so several recovered windows fan out rather than stack.
- **Non-destructive to the saved layout.** A relocated window's original rect is remembered (`RelocState`); `FindAndSaveRectOfAllWindows` writes the original back on exit if the user didn't move it — so reconnecting the display restores the layout. A rescued window the user moves adopts its new position.
- **Windows on a monitor left of / above the primary now save.** The old `if temprect.Left >= 0` save guard silently dropped negative-coordinate positions; replaced with `not IsIconic(...)` so only minimized windows (the `-32000` sentinel) are skipped.
- **Diagnostics:** per-window `[SaveRect]`/`[EnsureRect]` logging with a window-name lookup — `RELOCATED` at INFO, the rest at TRACE, each gated by the matching `IsXEnabled` check.

#### Live re-validation of window positions on display change (`src/MainUnit.pas`, `tr4w.dpr`) — Issue #1060 (PR #1061)

- **Window positions are re-validated after a live monitor change, not just at startup.** The `WM_DISPLAYCHANGE` handler now calls a new `RevalidateOpenWindowsOnScreen` that walks the open, non-minimized windows and, symmetrically: rescues a window whose monitor vanished onto an active monitor; sends a previously-rescued, untouched window back to its original spot when that monitor returns; and adopts the new spot if the user moved a rescued window meanwhile. Every move uses `SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE`, so it never resizes, reorders, or steals focus. The startup visibility test was extracted into a shared `RectIsOnScreen` predicate used by both `EnsureRectOnScreen` and the re-validator. `RELOCATED`/`RESTORED` events log at INFO.

---

### 4.148.16 (2026-06-19) — NY4I

#### Radio Control: K3/KX3/K4 CW-by-CAT short messages (`src/trdos/logradio.pas`, `src/uRadioPolling.pas`) — PR #1057

- **Short CW-by-CAT messages (`?`, `AGN`) now key reliably on the K3/KX3/K4 over serial.** The radio accepts a short `KY` on its own, so the failure was poll/CW contention on the shared serial port — the `pKenwood2` `IF;` poll flood could step on the `KY` write. Added a per-radio serial critical section so a poll cycle and a CW write can't overlap, plus a poll-pause while a CW-by-CAT message is keying (`CWByCAT_Sending`); both gated on `CWByCAT` so non-CWByCAT / WinKeyer radios run the unchanged path. Short K3/KX3/K4 `KY` text is padded to `maxLen` (the radio trims trailing fill under P1=space) so a short message survives the keyer-abort, and CW elements are counted on the unpadded text so `tmrCWByCAT` isn't inflated. Added a hex dump in `WriteToCATPort` for the non-Icom path so control bytes (e.g. the K3 `Chr(4)` keyer-abort) are visible in traces.

#### WinKeyer: byte-level logging moved to TRACE (`src/uWinKey.pas`) — PR #1057

- **Per-byte WinKeyer data-exchange logs no longer flood DEBUG.** `wkSendByte`, `wkSendTwoBytes`, `wkSendAdminCommand`, `wkAddCharToHostBuffer`, and `wkSendNextByteFromHostBuffer` moved to TRACE; higher-level events (`[wkSend]` byte count, the message string, PTT status) stay at DEBUG.

#### Radio Control: serial-radio liveness indicator — PR #1055

- **The main-window frequency display turns red when a serial radio stops answering CAT** (~3 s timeout), and returns to normal when polling resumes — so a silent/disconnected serial rig is visible at a glance.

#### Dev tooling: Pascal begin/end linter (`tr4w/build/Lint-PascalBeginEnd.ps1`)

- **Added a dependency-free PowerShell linter** for the project `begin`/`end` standard (flags an `if`/`for`/`while` body missing its `begin`/`end`, and inline `then begin` / `do begin`). Exit 0 clean / 1 on violations; no effect on the application.

---

### 4.148.15 (2026-06-18) — NY4I

#### CW: resend key moved to Ctrl+= (`src/trdos/logsubs1.pas`, `src/MainUnit.pas`) — PR #1054

- **The "resend last CW message" key moved from `=` to `Ctrl+=`.** `=` collided with Quick QSL Key 2; resend is now `Ctrl+=` (`WM_KEYDOWN`, `VK_OEM_PLUS`), gated to CW mode in the call/exchange windows. Added diagnostic logging around the resend path.

---

### 4.148.14 (2026-06-14) — NY4I

#### ADIF Export (`src/trdos/postunit.pas`, `src/uADIF.pas`) — Issue #1050

- **Duplicate `STX_STRING` on Field Day / Winter Field Day removed**: the export tail emitted `STX_STRING` twice for FD/WFD — once from the general `GetMyExchangeForExport` path and again from an explicit `MyFDClass + ' ' + MySection` line. Both contests use `AE = ClassDomesticOrDXQTHExchange`, so the general emitter already produces the identical `"<class> <section>"`; the explicit copy was only meaningful while the general emitter returned its `'Error generating my exchange'` default (pre-#1049). Dropped the explicit emission; `ARRL_SECT` and `CLASS` retained.
- **`STATE` is now contest-dependent, not inferred from `QTHString`**: `uADIF.EmitADIFRecord` no longer emits `STATE` from a bare 2-char `QTHString` (which mislabeled section-based contests, e.g. ARRL section `EB` → `STATE=EB`). The body emits `STATE` only for single-state QSO parties via `GetStateForContest`; FD/WFD derive `STATE` from the section (`GetStateFromSection`) and emit `DXCC` (291 US / 1 VE) in the tail; POTA emits `DXCC` when the worked exchange is a US state. ARRL-section contests other than FD/WFD (Sweepstakes, ARRL-160) emit `ARRL_SECT` only (no `STATE`) pending the canonical-section fix in #1052.

---

### 4.148.13 (2026-06-14) — NY4I

#### ADIF Export (`src/trdos/postunit.pas`) — Issue #1049

- **`STX_STRING` was `"Error generating my exchange"` on every exported record.** The array-based `ExportToADIF` first reads every QSO into the `records` array via `ReadLogFile`, which overwrites the global `TempRXData` each iteration — so the loop leaves `TempRXData` pointing at the *last* record read (typically a deleted QSO at end of log). `ExportADIFToString` then calls the tail emitter `EmitContestSpecificTailForExport(rec)` per record, but the legacy `GetMyExchangeForExport` and its `GoodLookingQSO` guard read the global `TempRXData`, not `rec`. `GoodLookingQSO` therefore saw `ceQSO_Deleted = True` for every record, the `case ActiveExchange` was skipped, and `Result` stayed at its `'Error generating my exchange'` default. The same staleness would have made serial-number contests reuse the last QSO's sent serial. Fixed by assigning `TempRXData := rec` at the top of `EmitContestSpecificTailForExport`, restoring the "`TempRXData` is the current record" invariant the legacy helpers rely on. Deeper fix (passing `rec` into `GetMyExchangeForExport`) deferred to the Delphi-12 Cabrillo/exchange-formatter capstone.

#### Documentation (`docs/WHATS_NEW_4.148.md`, `RELEASE_NOTES.md`)

- **By-feature "What's New" view.** Added `docs/WHATS_NEW_4.148.md` — a consolidated view of the 4.148.x user-facing notes re-grouped by function (Radio Control, CW, Band Map, …), bullets copied verbatim from `RELEASE_NOTES.md`. Generated by a new local `monthly-changes` skill (lives in `.claude/`, gitignored, not tracked). Cross-linked from the 4.148.x header in `RELEASE_NOTES.md`. *(Superseded in 4.149.00: `monthly-changes` was rescoped to "since the last major release," so this file was folded into `docs/WHATS_NEW_4.149.md` — the 4.148.x + 4.149.x view — and removed.)*

---

### 4.148.12 (2026-06-14) — NY4I

#### Inline-asm removal: TF / radios / utils / server (`src/TF.pas`, `src/uStrSearch.pas`, `src/utils/utils_math.pas`, `src/utils/networkmessageutils.pas`, `src/uIntercom.pas`, `src/uCallsigns.pas`, `src/uCFG.pas`, `src/trdos/logradio.pas`, `src/MainUnit.pas`, `src/tr4wserverUnit.pas`) — Issue #997 (PR #1045)

- **Continued the inline-asm sweep beyond PostUnit.** Extracted TF's PChar search/upcase helpers into a dependency-light `uStrSearch` (`StrPos`/`StrComp` → `SysUtils`; the `?`-wildcard `StrPosPartial` and ASCII `strU` as pure Pascal) with 38 golden tests; `utils_math` `Tan`/`ArcTan2` → `Math`; `networkmessageutils` `SwapEndian32/16` and the `LOGRADIO` Yaesu BCD byte-swap → portable bit ops; `uIntercom` `wsprintf` → `TF.Format`; `uCFG` untyped-`Pointer` AdditionalProc call → typed call; the memory-mapped-log pointer arithmetic in `MainUnit`/`tr4wserverUnit` → explicit `Pointer(Cardinal(MapBase)+offset)`; removed the last live `asm nop`. `TF.ValExt`/`_Pow10` (RTL-internal float parse) flagged for the mirror clone. `docs/PHASE_INVENTORIES.md` Phase-3 table status-marked.

#### Cabrillo: fail loudly on an unhandled exchange (`src/uCabrilloExchange.pas`, `test/unit/uTestCabrilloExchange.pas`) — Issue #1043 (PR #1045)

- **`FormatCabrilloExchange` no longer writes a blank exchange silently.** Any `ActiveExchange` not in the `case` now logs (Log4D) and writes an `ERROR EXCHANGE NOT HANDLED` marker into both columns (returns `False`). Golden test added (`UnknownExchange`).

#### Contest defs: ARRL VHF exchange (`src/VC.pas`) — (PR #1045)

- **ARRL January/June/September VHF set to `RSTandorGridExchange`** so the Cabrillo exchange carries RST + grid.

#### CW enable/disable state desync (`src/trdos/LogCfg.pas`, `src/trdos/logwind.pas`) — (PR #1047)

- **`CW ENABLE` and the runtime CW gate are now kept in step.** Config wrote only `CWEnable`, while the transmit gate/toggle used `CWEnabled` and the speed display OR'd the two — so `CW ENABLE = FALSE` showed "WPM" yet sent nothing until two Alt-K toggles. `ReadInConfigFile` now mirrors `CWEnabled := CWEnable` after each config read; `DisplayCodeSpeed` reads the real gate.

#### Editable-log window: last row clipped (`src/MainUnit.pas`) — (PR #1046)

- **`CheckEditableWindowHeight` shrink-then-grow sizing.** The old shrink-only loop left the last loaded row clipped; it now grows to the smallest height where all `LinesInEditableLog` rows are fully visible (clean bottom border at every row count).

#### CW keyed in digital mode (`src/trdos/LogSend.pas`) — Issue #1040 (PR #1046)

- **`SendCrypticCWString` keys CW only for a real CW send (`ActiveMode = CW` and `CWEnabled`) or an MMTTY/RTTY send (`DigitalModeEnable = True`).** A digital mode with `DIGITAL MODE ENABLE = FALSE` (e.g. FT8/WSJT-X) no longer keys CW on DE/exchange/function keys.

#### Network connect-retry log spam (`src/uNet.pas`, `src/TF.pas`) — Issue #1041 (PR #1046)

- **Fixed the `nclsTrying`/`nclsFailed` ping-pong** that re-logged both lines every 5 s; the try/fail pair now logs once, then goes silent until the state changes. `tCreateThread` gained an optional `Quiet` flag; thread create/destroy log symmetrically.

#### Band map double-click vs AUTO S&P (`src/trdos/logradio.pas`, `src/uRadioPolling.pas`) — Issue #1048 / #795 (PR #1048)

- **A bandmap-commanded QSY no longer trips the #795 "tune the VFO → clear the entry" logic.** `SetRadioFreq` records the commanded VFO-A freq (`tCommandedQSYFreq`); the auto-S&P clear fires only when the radio lands far from it (a genuine manual dial turn). Latent since #795; only bit with `AUTO S&P ENABLE = TRUE`.

#### Build & docs — Issue #1031

- **`utils/TagIt.ps1` validates the committed `Version.pas` the tag will capture** (dirty / unpushed / `HEAD ≠ origin/master` guards). Added `docs/FORK_PROCESS.md` (Delphi-7 → TR4W-2026 mirror-clone runbook).

---

### 4.148.11 (2026-06-12) — NY4I

#### Radio factory: network port + discoverability (`src/uRadioFactory.pas`, `src/uCAT.pas`, `src/trdos/logradio.pas`) — Issue #1028 (PR #1030)

- **`uRadioFactory` is now the single source of truth for is-network-radio, default network port, and discoverability** (`ModelForInterfacedType`, `DefaultNetworkPort`, `IsNetworkModel`, `IsDiscoverable`; added `rmKenwoodTS990` reusing the TS-890 class). `uCAT` delegates port/discovery decisions to it; `ApplyDefaultNetworkPort` now replaces a stale different-model default (fixes IC-7760 :50001 → K4 :9200). `LOGRADIO.MapRadioModelToFactory` delegates to the factory.

#### Search & Pounce F1 caption (`src/trdos/cfgdef.pas`, `tr4w.dpr`) — Issue #1012

- **The S&P F1 ("send call") caption is recomputed after config load** (it was computed once in `SetConfigurationDefaultValues`, before config), so it shows "Call" instead of "DE+Call" when `DE ENABLE = FALSE`.

#### CW: replay the last-sent message (`src/trdos/LogCW.pas`, `src/trdos/logsubs1.pas`)

- **Capture the actually-sent (expanded) CW characters; `=` in the call window replays exactly what was last sent** (so post-log `@`/`#` macros don't re-expand to blanks).

#### QuickDisplay: clear stale exchange-error text (`src/MainUnit.pas`) — Issue #1030

- **A failed exchange validation (e.g. `TC_IMPROPERARRLFIELDDAYCLASS`) no longer keeps flashing after the QSO is corrected and logged.** `TryLogContact`'s successful-log path now calls `ClearQuickDisplayText`.

---

### 4.148.10 (2026-06-12) — NY4I

#### Cabrillo log writer: full inline-asm removal (`src/trdos/postunit.pas`) — Issue #998 (PRs #1013–#1025)

- **postunit.pas taken from ~170 inline x86 `asm` blocks to zero.** The dominant idiom (manual cdecl `wsprintf` varargs push + `asm add esp,N` cleanup) and the custom `Format(CABRILLO_*)` external-`wsprintfA` overloads were replaced with standard `SysUtils.Format`; the PChar exchange buffers (`CABRILLO_FIRST_PART`, `CABRILLO_BUFFER`, `CABRILLO_MYEX`/`CABRILLO_HISEX`) became Delphi strings. Done in 10 output-diff-validated sub-batches (report/export routines → Cabrillo header/assembly → all ~33 `case ActiveExchange` arms → QTC block → buffer→string cleanup). 64-bit / Delphi-12 prerequisite.
- **Two latent bugs fixed.** (a) *EDI export negative serial* — C `%03d` counts the sign in the field width (`-1`→`-01`) whereas Delphi `%.3d` pads digits (`-1`→`-001`); reproduced C semantics with `%.*d` + precision `3-Ord(v<0)`. (b) *CSV export out-of-guard write* — the per-QSO `sWriteFile` sat outside the `GoodLookingQSO` guard, re-emitting the stale buffer for skipped/deleted/non-QSO records; moved inside the guard.
- Removed a benign 8-byte stack over-pop in the EDI per-QSO block.

#### Capstone: testable exchange formatter (`src/uCabrilloExchange.pas`, `test/unit/uTestCabrilloExchange.pas`, `tr4w.dpr`) — Issue #998 (PR #1027)

- **Extracted the ~415-line `case ActiveExchange of` (MY-EXCH/HIS-EXCH column builder) out of `tGenerateLogPortionOfCabrilloFile`** into a dependency-light `uCabrilloExchange.FormatCabrilloExchange` (`VC` + `SysUtils` only), taking a `ContestExchange` + `TMyStationExchange` record + the derived RST/QTH strings + `var pnr`. PostUnit builds the record and calls it.
- **39 golden-line unit tests** pin every exchange arm + branch (894 tests total). Replaces per-contest manual Cabrillo diffing with the test harness.
- Added `uCabrilloExchange` + `uCabrilloFormat` to `tr4w.dpr` (IDE Project Manager + Find-in-Files coverage).

#### Inline-asm removal: small units (`src/uDistance.pas`, `uSpots.pas`, `uLogSearch.pas`, `uNewContest.pas`, `uEditQSO.pas`, `src/trdos/logwind.pas`) — Issue #997 (PR #1026)

- **Converted the clean `wsprintf`-push idiom to `Format` in 6 units** (every real asm block in each). `LOGWIND.DisplayTotalScore`'s `push eax` had relied on `Score := TotalScore` leaving the value in EAX — a fragile Delphi-7 codegen assumption 64-bit would break.

#### CW: single enable/disable state owner (`src/trdos/LogCW.pas`) — Issue #380 (PR #1000)

- **Routed `scENABLECW` / `scDISABLECW` / `ToggleCW` through one `SetCWState` owner** of both the `CWEnable` / `CWEnabled` flags.

#### Function keys: right-click to edit (`src/uFunctionKeys.pas`, `tr4w.dpr`) — Issues #1001, #1007 (PRs #1005, #1008)

- **Right-click a function key to edit that key's message** via a context menu (mode-aware CQ vs S&P). (#1001)
- **Ignore the function-key right-click while Alt or Ctrl is held** (avoids the spurious menu/flash). (#1007)

#### Send-from-keyboard dialog (`src/uSendKeyboard.pas`, `src/MainUnit.pas`) — Issue #1006 (PR #1009)

- **Fixed the duplicate / unclosable Send Keyboard Input dialog**; added an idle-close optimization (skip `FlushCWBuffer` when CW isn't being sent).

#### Exchange parse errors: cursor positioning (`src/trdos/logstuff.pas`, `src/MainUnit.pas`) — Issue #1010 (PR #1011)

- **On an exchange parse error, place the entry cursor after the offending token** (general pattern; FD class/section first).

#### Release: refresh TRCLUSTER.DAT (`tr4w/build/Invoke-Release.ps1`) — Issue #391 (PR #1002)

- **Monthly build downloads a fresh TRCLUSTER.DAT** from dxcluster.info and refreshes the repo copy; a fresh copy ships now.

#### Docs

- New Contest Dialog design investigation; Delphi-12 I18N (Translation Manager) migration notes.

---

### 4.148.7 (2026-06-08) — NY4I

#### Config: restore UPDATE RESTART FILE ENABLE (`src/uCFG.pas`, `src/trdos/logsubs2.pas`, `src/trdos/cfgdef.pas`) — Issue #950 (PR #996)

- **The command was a silent no-op in two independent layers, both fixed**: (1) the `CFGCA` entry was marked `crS: csRem` (retired tombstone), so `CheckCommand` (`uCFG.pas`) recognized it — no "invalid statement" warning — but `Exit`ed before applying it, leaving `UpdateRestartFileEnable` untouched; changed to `csOld`. (2) The per-QSO `if UpdateRestartFileEnable then Sheet.SaveRestartFile;` in `LogContact` (`logsubs2.pas`) was commented out; re-enabled. (The original live calls were lost in the 596-line accidental deletion in `43ce836`, 2020.)
- **Default restored to True**: `SetConfigurationDefaultValues` (`cfgdef.pas`) had `UpdateRestartFileEnable := True` commented out. The per-QSO restart-file save is now on by default; `UPDATE RESTART FILE ENABLE = FALSE` disables it. The save runs on the main thread via the single centralized `DupeAndMultSheet.SaveRestartFile`, so it cannot collide with itself and needs no write queue.
- **Documented `crS` / `CFGStatus`** above the `CFGCA` array: `csNew`/`csOld` = active (applied), `csRem` = retired (recognized but not applied + hidden from the Options dialog); flip `csRem→csOld` to re-activate.

#### Build: parallel language compile (`tr4w/FullBuild.ps1`) — PR #995

- **`-ParallelLanguages` switch**: compiles the per-language builds concurrently in isolated git worktrees instead of serially, reducing full-build wall-clock time.

#### CI: Claude review workflows (`.github/workflows/claude-code-review.yml`) — PR #993

- **Added the Claude GitHub Actions (#993), then removed the automatic on-every-PR review** (`claude-code-review.yml`) to keep it opt-in.

#### Docs: VCL-in-Win32 coexistence (`docs/VCL_WIN32_COEXISTENCE.md`) — PR #994

- **Captured the technique** for running Delphi VCL forms alongside the legacy raw-Win32 message loop (`Application.ShowMainForm := False`, `TForm.Create(nil)`, `IsDialogMessage` hook) as a reference for the Delphi 12/13 migration.

#### i18n: Spanish (`src/lang/tr4w_consts_esp.pas`) — PR #992

- **Spanish translation refinements** to `TC_`/`RC_` constants.

---

### 4.148.6 (2026-06-08) — NY4I

#### DX Cluster: clipboard keys, I/O threading rework, crash fix (`src/uTelnet.pas`, `tr4w.dpr`, `src/MainUnit.pas`, `src/utils/utils_net.pas`, `src/VC.pas`, `src/uCFG.pas`) — Issue #23 (PR #991)

- **Ctrl-V / clipboard keys in the command field**: the global accelerator table (Ctrl-V = Execute Config File, Ctrl-C = Clear Mult Sheet) consumed the standard clipboard/edit keys before the focused field saw them. New `TelnetWantsClipboardKey` (`MainUnit`) returns True for Ctrl-C/V/X/A/Z while focus is inside the telnet window; the main message loop (`tr4w.dpr`) skips `TranslateAccelerator` for those so the keystroke reaches the combobox edit via `DispatchMessage`. Scoped to the telnet window only.
- **All blocking network I/O moved to a dedicated thread**: `TelnetThreadProc` does connect + blocking `recv` and posts `WM_TELNET_MSG` (CONNECTED/CONNECT_FAILED/DATA/CLOSED) to the window; the main thread does all UI and `ProcessTelnetString` spot/bandmap work. Replaces the old inverted model (connect on a throwaway worker that touched UI; recv on the main thread via `WSAAsyncSelect`/`WM_SOCK`). Received bytes are marshaled as heap chunks (`New`/`Dispose`, `IsMultiThread` set). Thread joined (`WaitForSingleObject`+`CloseHandle`) on teardown; `TelnetStopRequested` bails a still-connecting thread on window close. Sustained ~32 spots/sec in testing with no UI stalls.
- **Stack-overrun crash fixed**: `WM_DRAWITEM` read each list item via `LB_GETTEXT` into a 128-byte `InfoBuffer`; a long line (a ~230-char WinSock error) overran the stack and corrupted an adjacent `AnsiString`, faulting in `_LStrClr`. `InfoBuffer` enlarged to 1024 and `AddStringToTelnetConsole` caps each item via `lstrcpyn`, bounding every `LB_GETTEXT` reader (also fixes a latent overrun in `SaveTelnetWindowSpots`). Restored the `TelnetBuffer[Len] := #0` terminator the refactor dropped.
- **`GetConnection` hardening** (`utils_net.pas`): sets the socket to `INVALID_SOCKET` on every failure path (no stale/double-closed handle for the 6 callers), checks `WSAStartup`/`socket()`, and preserves the real connect error across `closesocket` via `WSASetLastError` (a failed connect previously surfaced "The operation completed successfully").
- **`TELNET DEBUG` flag + connect UX**: new `TELNET DEBUG` config command (`uCFG`, `TR4W_TELNET_DEBUG` in `VC`) gating INFO logging of RX/TX/window writes and connect/disconnect; `TelnetConnectionError` always logs the WinSock code to the error log. Immediate Connect feedback (status line + Connect grays/Disconnect enables); connect/connected/disconnected/failed messages reuse `TC_CONNECTINGTO`/`TC_CONNECTEDTO`/`TC_DISCONNECTEDFROM`/`TC_FAILEDTOCONNECTTO`; `tstTR4W` status text recolored green→black; Freeze resets per connection. ENG consts: `TC_YOURNOTCONNECTEDTOTHEINTERNET` typo + translator email.

#### Rotator control: PSTRotator, long-path turn, TRACE logging (`src/trdos/logstuff.pas`, `src/trdos/logwind.pas`, `src/uCFG.pas`, `src/MainUnit.pas`) — Issues #732, #20, #989 (PR #990)

- **PSTRotator UDP rotator type** (#732): new `PSTRotator` value in `RotatorType`/`RotatorTypeSA` (`LOGWIND`). `RotorControl` routes `ActiveRotatorType = PSTRotator` to new `SendPSTRotorCommand`, which sends `<PST><AZIMUTH>nnn</AZIMUTH></PST>` over UDP via the shared Indy `udp` client to `PSTRotatorIPAddress`:`PSTRotatorUDPPort` (defaults 127.0.0.1:12000). N1MM broadcast and serial paths untouched. New config commands `PSTROTATOR IP ADDRESS` / `PSTROTATOR UDP PORT` (`CommandsArraySize` +2). Selecting the type is the enable; `ROTATOR TYPE = NONE` disables.
- **Alt-Ctrl-P long-path turn** (#20): Ctrl-P body extracted into `RedoPossibleCallsAndTurnRotor(longPath)` (`MainUnit`); Ctrl-P → `False` (short), new `menu_alt_ctrl_redoposscalls` (10428) → `True` ((heading + 180) mod 360). Accelerator added to all language `.res`.
- **TRACE logging of rotor commands** (#989): `logger.Trace` of the datagram/command + target in `SendPSTRotorCommand`, `SendUDPRotorCommand`, and the serial path of `RotorControl`.

#### Radio configuration dialog: real Reset, explicit Cancel (`src/uCAT.pas`) — PR #987

- **Reset is now a true form-only reset**: also clears IP ADDRESS, sets TCP PORT to 0 (in-range default; blank tripped the #968 "has no value" warning), sets KEYER RTS/DTR to OFF, and restores NAME to the per-radio default (Rig 1/Rig 2). OK stays enabled to commit the reset.
- **Close → Cancel + unapplied-change guard**: the Close button is relabeled "Cancel" at runtime via `CANCEL_WORD` (all languages, no resource edit). The title-bar X now prompts (`TC_SAVECHANGES`, Yes/No/Cancel) when the OK button is enabled (the dirty flag); Cancel/Escape discard immediately.

#### File preview: open in the default text editor (`src/MainUnit.pas`, `src/uFileView.pas`, `src/uMenu.pas`) — Issue #986 (PR #988)

- **Open previewed files in the system default `.txt` editor instead of Notepad**: new `OpenInDefaultTextEditor` resolves the executable registered for `.txt` via `AssocQueryStringA(ASSOCSTR_EXECUTABLE)` and launches it with `ShellExecute` (quoted path, `SW_SHOWNORMAL`), falling back to Notepad if no association resolves. Routes the file-preview window and the `history.txt` menu through it. Menu label `Open with &Notepad` → `Open in text &editor`.

#### CI: release job tag fetch (`.github/workflows/release.yml`) — PR #985

- **`fetch tags-only` in the release job**: the release checkout's `fetch-depth: 0` fetched every `refs/heads/*`; on the case-insensitive Windows runner, two branches differing only in case aborted the fetch and killed the release job (first hit on the v4.148.5 tag). Switched to the default shallow checkout plus an explicit `git fetch +refs/tags/*` with a large `--depth` — the notes step only needs tags + history for `git describe`, so no `refs/heads/*` are fetched and a case-only collision can't break a release again.

---

### 4.148.5 (2026-06-07) — NY4I

#### Cabrillo category compliance & dialog/export fixes (`src/VC.pas`, `src/trdos/postunit.pas`, `src/uCbrSum.pas`, `src/uNewContest.pas`) — Issue #976 (PR #982)

- **Category lists brought into spec**: `CATEGORY-TRANSMITTER` `'M/S'` → `'TWO'`; `CATEGORY-MODE` adds `FM` (`cmFM`/`'FM'`); `CATEGORY-TIME` adds `8-HOURS` (`NumberTimeCategories` 3→4); `CATEGORY-OVERLAY` drops `OVER-50`, adds `YOUTH`+`YL` (`NumberOverlayCategories` 5→6); `CATEGORY-STATION` adds `DISTRIBUTED / ROVER-LIMITED / ROVER-UNLIMITED / EXPLORER` → 11 types (`NumberStationCategories` 7→11). Each array's matching `Number*Categories` constant bumped in the same edit. The `cmDIGITAL`↔`'RTTY'` string swap and the Russian `ErmakOverlayCategory` list are deliberately left untouched (audited follow-up / gated behind `ErmakSpecification`).
- **Cabrillo Summary dialog** (`uCbrSum.pas`): `CATEGORY-STATION` is now a drop-down (`ctrList: True`) populated from the corrected `StationCategory`, with a string-based saved-value restore (`GetPrivateProfileString` → `CB_SELECTSTRING`) for `ctrSave` drop-downs outside the index-based restore range. `CATEGORY-TIME` and `CATEGORY-OVERLAY` now persist (`ctrSave: True`) — they previously had no program-variable backing, so their selection was never saved. **OK now auto-closes after export** (`goto ExitAndClose` after the callback), so a successful export no longer requires clicking Cancel; standalone "Edit Cabrillo Summary" behaviour is unchanged.
- **New Contest dialog** (`uNewContest.pas`): removed the dangling `CATEGORY-OVERLAY` label (`InitialCommandsSA2[3]` → `nil`) — it had a label but no control was ever created.
- **Safety**: categories persist by string value (`GetDlgItemText` → `WritePrivateProfileString`), not array index, so reordering/removing entries does not mis-map existing `.cfg` files.

#### WSJT-X dial-frequency band follow with no radio defined (`src/trdos/logedit.pas`, `src/uWSJTX.pas`) — Issue #978 (PR #980)

- **Follow WSJT-X band when no rig is interfaced**: in the `WSJTX_MESSAGETYPE_STATUSV` handler, when `ActiveRadioPtr.RadioModel = NoInterfacedRadio` **and** `ActiveRadioPtr.tNetObject = nil`, TR4W derives the band from the dial frequency (`GetBandMapBandModeFromFrequency`) and calls the new `GoToBand` on an actual band change. Same multi-band gate as Alt-B (`MULTIPLE BANDS` enabled or no QSOs yet); band only, mode unchanged. With any radio defined it does nothing.
- **Refactor (pure extraction)**: the Alt-B refresh sequence (dupe sheet, multipliers, band map, spot info, next-QSO-number) is extracted into `RefreshAfterBandChange`; new `GoToBand(NewBand)` jumps to a band then `DisplayBandMode(ActiveBand, ActiveMode, False)` (`UpdateRadio=False`, no rig to tune) + `RefreshAfterBandChange`. `BandDownOrUp` reuses `RefreshAfterBandChange` — Alt-B behaviour is unchanged. Runs on the WSJT-X UDP worker thread, consistent with the rest of that handler.

#### Contest rename: TESLA → HF-TESLA (`src/VC.pas`) — Issue #745 (PR #984)

- **`TESLA` contest renamed `HF-TESLA`** across `QSOPointMethodSA`, `ContestTypeSA`, and the `ContestInfo` table; populated `WA7BNM: 566`, `CABName: 'HF-TESLA'`, and `FriendlyName: 'TESLA Memorial HF CW Contest'`. Scoring (`TeslaQSOPointMethod`) and contest flags are unchanged.

#### Domestic-QTH exchange error message (`src/trdos/logstuff.pas`)

- **Clearer rejection text**: a failed domestic-QTH lookup in `ProcessClassAndDomesticOrDXQTHExchange` now shows `'Invalid ARRL Section'` instead of the generic (and misspelled) `TC_IMPROPERDOMESITCQTH` constant. Note: this hardcodes the English string, bypassing the i18n constant — to be folded back into the localized constant set during the i18n pass.

#### Release workflow (`.github/workflows/release.yml`) — PR #979

- **Auto-generated release notes scoped to the real previous tag**: the draft-release step no longer relies on `generate_release_notes: true` (which auto-detects the baseline via semver and skips `-all` prerelease-style tags, so `v4.148.4` diffed against `v4.148.2` and re-listed shipped work). It now resolves the previous tag by git ancestry (`git describe --tags --abbrev=0 <tag>^`), calls `releases/generate-notes` with an explicit `previous_tag_name`, and feeds the result via `body_path`. Requires `fetch-depth: 0`; PowerShell 5.1-safe (curl.exe + `ConvertFrom-Json` + BOM-less writes). Full end-to-end path exercises only on the next real tag push.

---

### 4.148.4 (2026-06-06) — NY4I

#### DX cluster command field substitution (`src/uTelnet.pas`) — Issue #973 (PR #974)

- **`{TOKEN}` substitution in `cluster_commands.txt`**: cluster command lines may embed `{TOKEN}` placeholders that expand to live program values when a command is chosen from the cluster window **Commands** popup. New `ExpandClusterTokens` / `ClusterTokenValue` / `NormalizeClusterToken` form one case-insensitive brace expander used by both the send path and the hover preview. Doubled braces are literal escapes (`{{` → `{`, `}}` → `}`); an unrecognized token is left verbatim so a typo is visible. Tokens: `MY_CALL`, `MY_STATE`, `MY_SECTION`, `MY_NAME`, `MY_GRID`, `MY_ZONE`, `MY_CHECK`, `MY_PREC`, `MY_CLASS`, `MY_PARK`, `MY_POSTALCODE`, `CALL` (current call-window entry), `DATE`, `TIME`, `BAND`, `FREQ`.
- **Expansion at send time**, not menu-build time: the popup stores the raw template, so values are evaluated fresh per send. The expanded string is capped at 250 chars so `SendViaTelnetSocket`'s CRLF append cannot overflow its 256-byte `wsprintfBuffer`.
- **Hover preview**: `TrackPopupMenu` has no native tooltips, so a create-once `TTF_TRACK` tracking tooltip is driven from a new `WM_MENUSELECT` handler in `TelnetWndDlgProc`; it previews the highlighted command's expanded value, re-asserting `HWND_TOPMOST` after each activation so it draws above the top-most menu, and hides on `WM_EXITMENULOOP`.

#### WSJT-X ADIF logging (`src/uADIF.pas`, `src/uWSJTX.pas`, `tr4w/test/unit/uTestADIF.pas`) — Issues #975, #977

- **`<EOH>` regression fix** (`uADIF.pas`): the single-record lexer `ParseADIFFieldsList` terminated on the first `<EOR>` **or** `<EOH>`, so a full ADI document (WSJT-X's "Logged ADIF" UDP message is `<adif_ver><programid><EOH><call…><EOR>`) parsed only the header and dropped the record — every WSJT-X-logged QSO silently failed to log. `<EOH>` now only ends the optional header and is skipped; only `<EOR>` (or end of input) terminates a record. Restores the pre-Issue-#887 behaviour and keeps `programid` (so `FromWSJTX` is set). Regression introduced 2026-05-11 by `dd471f2` + `417eada`. Replaced `Test_EOHTreatedSameAsEOR` with `Test_EOHSkipped_HeaderThenRecord` and `Test_EOHAlone_NotARecordTerminator` (817/817 unit tests pass).
- **Computer ID / S&P flag on logged QSOs** (`uWSJTX.pas`): the `LOGGEDADIFV` handler logs `TempRXData` but set `ceComputerID` / `ceSearchAndPounce` on `ReceivedData`, so WSJT-X QSOs logged with a blank `Id` column and an unset S&P flag; both are now set on `TempRXData` (the record actually logged).
- **Operator-mismatch warning** (`uWSJTX.pas`): when a WSJT-X record's `<operator>` differs from `CurrentOperator`, a non-modal `QuickDisplayError` banner + beep flags it (the QSO still logs as-is). Runs before the `ParametersOkay` gate so it fires for every parsed record; operators are trimmed and compared case-insensitively, so a blank or whitespace-only operator (`<operator:1> `) never false-flags.

---

### 4.148.3 (2026-06-05) — NY4I

#### Single/Two Radio Mode consolidation (`src/uCFG.pas`, `src/trdos/LogCfg.pas`, `src/trdos/logsubs1.pas`, `logsubs2.pas`, `logstuff.pas`, `logwind.pas`, `src/uBandmap.pas`, `src/trdos/JCtrl1.pas`, `JCTRL2.PAS`) — Issue #965 (PR #971)

- **`TWO RADIO MODE` is now the sole radio-mode setting** (TRUE = two-radio/SO2R, FALSE = single radio, the default); `SINGLE RADIO MODE` is retained only as a deprecated parse-alias so existing `.cfg` files still load. Removed the duplicate `SingleRadioMode` globals (declared in both `logstuff.pas` and `logwind.pas` — two separate variables, a latent write-vs-read mismatch) and re-pointed every reader to `not TwoRadioMode`.
- **`TWO RADIO MODE` wins per config file**: a new per-file `TwoRadioModeWasSet` flag (uCFG, reset in `LogCfg.ReadInConfigFile`) makes a trailing/leftover `SINGLE RADIO MODE` line inert; because the flag resets per file, a contest `.cfg` can still override the mode set by `tr4w.ini`. Added INFO logging of the per-file decision (a `[Config] Loading <file>` banner plus an applied/ignored `[RadioMode]` line) to make a user's mode conflict diagnosable from `tr4w.log`.
- **`#` accepted as a config comment character**: `EnmuCFGFile` and `RestoreCFGPasswordCase` now skip a column-1 `#` alongside `;` `[` `_` (both passes kept in sync); a `#` in column 1 previously produced an "invalid statement in config file" error.
- **i18n**: `TC_ALTRCOMMANDDISABLED` / `TC_ALTDCOMMANDDISABLED` reworded to reference `TWO RADIO MODE = TRUE` across all 11 language const files (config keyword kept English; edited byte-safely per codepage).

#### Network Radio Discovery — Elecraft K4 & Icom (`src/uK4Discovery.pas`, `src/uIcomNetworkDiscovery.pas`, `src/uIcomNetworkTypes.pas`, `src/uCAT.pas`, `src/uRadioPolling.pas`) — Issues #853, #968 (PRs #969, #970)

- **K4 network discovery**: new `uK4Discovery.pas` broadcasts `findk4` on UDP 9100 out every local interface (per-interface `BoundIP`), parses `k4:<call>:<ip>:<serial>` replies; an inline "Discover" button in the RADIO ONE/TWO dialog (`uCAT.pas`) fills the IP from the radio found.
- **Icom network discovery**: `uIcomNetworkDiscovery.DiscoverRadios` rewritten to broadcast the "Are You There" packet out every local interface (per-NIC bind via `GStack`, `IncUsage`/`DecUsage`, IP de-dup) so an Icom on any subnet is found, not just the default route; `uIcomNetworkTypes` adds `PDiscoveredRadio`; `uCAT.DiscoverNetworkRadios` dispatches the right engine. Tested on IC-7760.
- **Per-model default TCP ports**: `DefaultNetworkPortForRadio` is keyed per model, not CAT family (K4=9200, FLEX=4992, TS890=60000, TS990=50000, Icom=50001); `ApplyDefaultNetworkPort` fills the port field only when empty/0. `uRadioPolling` skips the connect attempt (logging once) when the IP is empty or the port is 0, ending the per-second "port = 0. result = -1" log flood.
- **Config parser blank-value tolerance**: `CheckCommand` leaves the variable at its default for a blank integer value (e.g. `RADIO ONE TCP PORT=`) with a clear non-fatal notice (new `TC_PARAMETERHASNOVALUE`, all 11 languages) instead of "Invalid statement"; a non-numeric value still fails validation.
- **Discover button polish**: bitmap resource 853 (magnifier) via `BS_BITMAP`/`BM_SETIMAGE` with `?` fallback; hover tooltip (`TC_TOOLTIP_DISCOVERY`) via the `CreateToolTip` helper (fixed `TTM_ADDTOOL` to the ANSI `$0400+4` variant — `+50` rendered the ANSI PChar as CJK); three discovery dialogs now i18n + radio-type-parameterized (`TC_DISCOVER_NOT_AVAILABLE` / `_NONE_FOUND` / `_MULTI_FOUND`).

#### Contest friendly names (`src/VC.pas`, `src/trdos/postunit.pas`) — PR #967

- **`TContestInfo.FriendlyName`**: new compiled-in human-friendly contest name (blank → fall back to `ContestTypeSA[ct]`); ~130 of 185 live entries filled via an offline WA7BNM cabnames join + hand-fill. Corrected 5 mis-shared WA7BNM ids (ARRL-VHF-JAN, YBDX, OK-OM SSB, BCQP, SST). `PostUnit.ContestFriendlyParens` shows it in parentheses on the summary-sheet `CONTEST:` line and the centered score-report title.
- **De-asm**: `WriteTitleBlockToSummarySheet`'s two inline-asm `wsprintf` arg-push blocks converted to plain Pascal; footer run/search counts now use the named `riQSOByOpMode[...]` fields instead of raw `[tRestartInfo+$4]` / `[+$8]` offsets.

#### Bandmap SO2R highlighting (`src/uBandmap.pas`) — Issue #960 — N4AF

- **Inactive-radio band highlight in two-radio mode**: when `TWO RADIO MODE = TRUE`, the bandmap highlights the *inactive* (S&P) radio's band and grays the run radio's band, restoring the pre-4.147 SO2R paradigm.

#### Test coverage & refactor (`src/uGridDistance.pas`, `src/uTestGridDistance.pas`, `src/uTestUtilsFile.pas`, `src/uTestADIFRegression.pas`) — PR #966

- **`uGridDistance.pas` (NEW)**: `RTCGridDistance`'s Haversine (Issue #902) extracted from trdos `LOGGRID` so it is unit-testable; `LOGGRID.RTCGridDistance` delegates (no duplicated math). New regression suites: grid-distance fixture (FN36→DM18 = 3664.72 km + symmetry/zero/short/case), `sWriteFileFromString` 255/256/257-byte round-trip (v4.147.04 overflow fix), and ADIF (CQZ import, MODE-less stays NoMode, `CONTEST_ID` fallback). 809 tests pass.

#### Build & repo hygiene (`tr4w/tr4w.dsm`, `.gitignore`, `tr4w/build/full.nsi`, docs, CI) — PR #964

- **Untrack `tr4w.dsm`**: the 9.7 MB Delphi IDE symbol file (swept into the issue-960 merge via `commit -a`) is `git rm --cached` with `*.dsm` added to `.gitignore`; `full.nsi`'s local-build `TR4WVERSION` fallback `4.148.beta` → `4.148.1` (CI passes `/DTR4WVERSION`, so installers are unaffected).
- **Repo URL update**: `n4af/TR4W` → `TR4W/TR4W` across docs, changelogs, and CI comments after the org transfer; fixed a `n4af/TR4QT` → `ny4i/TR4QT` typo.

---

### 4.148.1 (2026-06-02) — NY4I

#### Stop bundling inpout32.dll to clear AV false positive (`tr4w/build/full.nsi`, `tr4w/src/uIO.pas`, `tr4w/target/inpout32.dll`) — PR #963

- **Removed `inpout32.dll` from the installer and the repo**: its kernel port-I/O driver was the installer's only true-positive VirusTotal flag (`hacktool`/`vulndriver`, e.g. DrWeb `Tool.VulnDriver.32`) and the cause of Chrome Safe Browsing / SmartScreen download blocks on the unsigned installer. `inpout32` is used only for direct parallel-port (LPT) keying / relay / footswitch / paddle / band-output — never for serial/USB/network keying or CAT — and is loaded on demand in `uIO.DriverCreate` via `OpenLPT`, gated by `tGetPortType = ParallelInterface`, so non-LPT users never touch it. LPT users now supply `inpout32.dll` themselves (next to `tr4w.exe`).
- **`uIO` fail-safe when the DLL is absent**: `NoInpOut32Message` no longer `halt`s — it warns (with download + placement guidance) and returns, so a stale LPT port left in a config can't crash startup. `DriverCreate` attempts the load at most once (`inpout32LoadAttempted`) to avoid re-warning across the multiple `OpenLPT` calls. `GetPortByte`/`SetPortByte` are now nil-safe no-ops when the DLL is absent, protecting the LPT paths (stereo pin, band output, footswitch/paddle) that don't pre-check `DriverIsLoaded()`.

---

### 4.148.0 (2026-06-01) — NY4I

#### TS-890 LAN follow-ups: band/mode display, RIT/XIT offset, operating-VFO tracking, CW KY, VPN connect (`src/uRadioKenwoodTS890.pas`, `src/uNetRadioBase.pas`, `src/uRadioPolling.pas`, `tr4w.dpr`) — Issue #959

- **Band/mode now follow the radio**: `ParseFAOrFBResponse` derives `vfo[].band` from the reported frequency. Without it `FilteredStatus.Band` stayed `NoBand` and `ProcessFilteredStatus` skipped the `ActiveBand`/`ActiveMode`/`DisplayBandMode` update, so only the frequency tracked the radio (band-above-freq, band table, and mode did not; startup showed `NONSSB`).
- **RIT/XIT offset displayed**: new `ParseRFResponse` parses the offset from the unsolicited `RF` push (direction + 4-digit Hz) into `vfo[].RITOffset`, surfaced as `CurrentStatus.RITFreq` (on/off via `RT`/`XT` already worked).
- **Operating-VFO tracking**: new base `FActiveVFO` + `GetActiveVFO`/`SetActiveVFO` (default `nrVFOA`, default-preserving so K4/Icom/Flex/HamLib are unchanged); `pNetworkRadio`'s aggregate status and `VFOStatus` follow `GetActiveVFO` instead of a hardcoded `nrVFOA`. TS-890 drives it from `FR` (FR0=A, FR1=B), fixing the operating-relative `OM` mode mapping (A/B no longer swap per-VFO modes), the main window following the RX VFO, and the Radio 1 window active-VFO highlight.
- **CW `KY` pad-off**: split `TS890` out of the padded-Kenwood arm — variable-length `KY <space><text>;` instead of fixed 24-byte padding; corrects the 890 CW timer (it had counted the never-keyed padding). Other Kenwoods (480/570/590/950/990/2000) keep the fixed 24-byte P2.
- **VPN connect timeout**: `uNetRadioBase` `ConnectTimeout` 10 ms → 5000 ms; 10 ms only worked same-subnet and tripped "Connect timed out" on a VPN handshake (~95 ms). Runs on the reconnect thread, no UI block.
- **Project files**: added `uRadioKenwoodTS890` and `uBandLookup` to `tr4w.dpr`'s `uses`.

#### QSO Number popup typo (`src/MainUnit.pas`) — Issue #962

- **"QSO nuber" → "QSO number"**: corrected the hardcoded literal at `MainUnit.pas:3420` (Ctrl-/ → Additional Information → QSO Number popup; English literal, not a `TC_` resource).

#### Super Check Partial database refresh (`tr4w/target/TRMASTER.DTA`)

- **Regenerated `TRMASTER.DTA`** from the offline builder (SCP sources + CWops/FOC + QRZ name backfill).

#### Build & release tooling (`tr4w/build/Invoke-Release.ps1`, `utils/`, `tr4w/tools/trmaster/`)

- **`Invoke-Release.ps1` infinite-recursion fix**: the `function Git { & git … }` helper recursed into itself — PowerShell command resolution is case-insensitive and functions outrank executables, so a bare `& git` resolved back to the function → call-depth overflow that pegged a core and ballooned RSS before aborting. All call sites now invoke `git.exe`; a guard comment documents why.
- **Monthly-release wrapper + docs** (`utils/MonthlyBuild.cmd`, `docs/RELEASE_WORKFLOW.md`): `MonthlyBuild.cmd` wraps `Invoke-Release.ps1`; the workflow doc gained a TL;DR distinguishing the interim (`TagIt`) vs monthly (`MonthlyBuild`) paths.
- **`TagIt` hardening**: fast-forwards local master to origin and verifies the tag matches `Version.pas` before tagging/pushing, so an interim tag can't land on a stale pre-bump commit.
- **`utils/` reorg**: moved the build/tag helper scripts and added `BuildEnglishInstaller.cmd` under `utils/`.
- **TRMASTER builder progress** (#958): `build_trmaster.cmd` reports the QRZ name-cache size during backfill.

---

## 4.147.x — May 2026

### 4.147.25 (2026-05-31) — NY4I

#### Serial number derived from highest serial sent, not QSO count (`src/trdos/logedit.pas`, `logdupe.pas`, `logwind.pas`, `logsubs1.pas`, `logsubs2.pas`, `LogSend.pas`, `src/MainUnit.pas`, `src/uEditQSO.pas`) — Issues #954, #949

- **Serial no longer rolls backward on X-QSO / mid-log delete** (#954): the next serial was `TotalContacts + 1`, a count of *scoring* QSOs, so marking a QSO X-QSO (or deleting a mid-log QSO) dropped the count — the next serial reverted, was re-sent on the air via the `#` macro, and was re-stamped into `NumberSent` (a duplicate serial). New per-band high-water mark `MaxSerialSent` (`LOGDUPE`) tracks the largest `NumberSent` over non-deleted records **including X-QSO** (they consumed a number); new `NextSerialToSend` / `UpdateMaxSerialSent` (`LOGEDIT`) return `max + 1`, which only ever advances (`UpdateMaxSerialSent` ignores the `$FFFF` ADIF import sentinel and non-positive values). `LoadinLog` and the live add feed the mark; the next-number display (`DisplayNextQSONumber`), the `#` macro (CW + voice), the `NumberSent` stamp, and the CQ-spot labels all moved from `TotalContacts + 1` to `NextSerialToSend`. `TotalContacts`/`QSOTotals` are untouched, so the #750 score grid, status display, every-10 beep, and `AUTO QSO NUMBER DECREMENT` (F2 repeat) are unchanged; networked mode still uses `ServerSerialNumber`.
- **X-QSO no longer deletes the contact from the external log** (#949): `uEditQSO` marks X-QSO by sending a `contactdelete` to the score feeds (UDP + HamScore) while leaving the external logger (DXKeeper) alone — the contact stays logged externally but drops out of the contest score.

#### Kenwood TS-890 LAN handshake + CR/LF transport, band/RIT/XIT/TX fixes (`src/uRadioKenwoodTS890.pas`, `src/uNetRadioBase.pas`, `src/trdos/logradio.pas`, `src/trdos/logwind.pas`) — PR #951

- **Handshake**: the TS-890 LAN login does not send `##TI;`; the old path waited for it and hung after `##ID1;`. It now proceeds straight to authenticated (post-login `##VP;`/`##KN2;`/`##KN0;` + `AI2` init). The 5 s `PS;` keepalive is retained (the radio drops an idle LAN link after ~10 s).
- **CR/LF transport**: `TNetRadioBase.SendToRadio` appended CR/LF via `WriteLn`; the TS-890's CAT parser rejects the trailing bytes with `?;` once authenticated (the K4 tolerates them, which is why it never surfaced). New `bAddTermination` flag (default `True`; `TKenwoodTS890Radio` sets it `False` → bare `Write`), so every other radio's wire output stays byte-identical.
- **Band/mode**: `ModeTypeToNetMode` (`LOGRADIO`) had no `else`, so `Both`/`NoMode` produced an uninitialized result → intermittent `OM0D;` (USB-DATA) on band change; added `else Result := Low(TRadioMode)`. `SetRadioFreq` now guards freq ≤ 0, and `EffectiveBandFreq` (`LOGWIND`) falls back to `DefaultFreqMemory` for un-visited bands (was sending `FA00000000000;`).
- **RIT/XIT/Split/TX display**: per-radio parse handlers now call base setters `SetRITOn`/`SetXITOn`/`SetSplitOn`/`SetTransmitting` on `TNetRadioBase`, so toggles made on the radio (pushed via AI2) reach the main window.

#### Offline TRMASTER.DTA builder toolset + regenerated database (`tr4w/tools/trmaster/`, `tr4w/target/TRMASTER.DTA`) — PR #948

- **New offline toolset** (`tr4w/tools/trmaster`, Python) rebuilds the Super Check Partial database from public sources; `build_trmaster.cmd` orchestrates the seed + CWops + FOC + QRZ-name passes (a bare `trmaster_build.py` run yields 0 CWops/FOC).
- **Regenerated `TRMASTER.DTA`**: 53,281 calls.
- **QRZ name-lookup robustness**: a malformed QRZ XML response no longer aborts the whole name pass (treated as a cacheable miss); network/HTTP/timeout errors are separated from XML parse errors so only the latter are swallowed; added a progress heartbeat every 100 lookups.

#### Help INI: prune, document, and fill config-command descriptions (`tr4w/target/commands_help_eng.ini`) — PRs #952, #955

- **Prune + document** (#952): removed 90 dead `[SECTION]` blocks (nil-address, not-in-array, commented-out, unused-legacy) validated against the live CFGCA tables; kept 5 marked "PENDING RE-IMPLEMENTATION".
- **Description fills** (#955): filled 30 of the remaining 55 `TO BE COMPLETED` `DESCRIPTION`/`DEFAULT` placeholders.

#### CI: run VirusTotal scan under Windows PowerShell 5.1, not pwsh (`.github/workflows/release.yml`, `.github/scripts/Invoke-VirusTotalScan.ps1`) — PR #947

- The self-hosted `win-ci` runner (LocalSystem) only has Windows PowerShell 5.1 machine-wide; `shell: pwsh` failed with "pwsh: command not found". The VT scan step and script are now 5.1-safe (`curl.exe` upload, `ConvertFrom-Json`, BOM-less .NET writes).

#### Release tooling (`tr4w/build/Invoke-Release.ps1` — NEW)

- **New release orchestrator** (PowerShell 5.1): regenerate TRMASTER, download CTY.DAT (URL/UA/validation pulled from the app's Alt-O fetch path), bump `Version.pas`, local build, commit, and tag `v<ver>` to trigger CI. It *calls* `build_trmaster.cmd` rather than duplicating it.

---

### 4.147.24 (2026-05-29) — NY4I

#### Indy library layout cleanup (`tr4w/include/Indy`, `tr4w/tr4w.cfg`, `tr4w/tr4w.dof`, `tr4w/tr4wserver/tr4wserver.cfg`, `tr4w/tr4wserver/tr4wserver.dof`, `tr4w/BatchCompile.cmd`, `tr4w/test/CompileTest.{cmd,ps1}`, `tr4w/test/CompileRadioTester.{cmd,ps1}`, `tr4w/tr4wserver/BuildServer.ps1`, `tr4w/FullBuild.ps1`, `CLAUDE.md`) — PRs #943, #944, #945

- **Stray submodule gitlinks removed** (#943 + follow-up): three accidental gitlinks (mode `160000`) with no `.gitmodules` and target commits absent from the repo — `tr4w/include/Indy` (→ `c8220089`), `tr4w/src/rekor-cli` (→ `5ed77ae`), and `tr4w/src/root-signing` (→ `9f63f63`) — caused `actions/checkout` post-job cleanup (`git submodule foreach`) to fail with `fatal: No url found for submodule path …` (exit 128) on every tag build. The command aborts on the first offending path (`include/Indy` sorts first), so all three had to go. #943 removed `include/Indy`; the two leftover sigstore tool directories under `src/` were removed as a direct follow-up. None were referenced by the build (Indy resolves from `include\Core`, `include\System`, `include\Protocols`).
- **Stale IDE search paths fixed** (#944): `tr4w.cfg`/`.dof` and `tr4wserver.cfg`/`.dof` listed `-U/-O/-I/-R` and `SearchPath` entries under `include\Indy` (plus `\D7`, `\Lib`, and corrupt `include\Indy]\Lib\*` entries) that no longer exist. Repointed to the bundled Indy 10.6.3.3 tree at `include\Core; include\System; include\Protocols`. CI was unaffected (`FullBuild.ps1`/`BuildServer.ps1` pass correct paths via `/U /I`, overriding the `.cfg`), but Delphi-IDE builds read these files. The `.dof` `[HistoryLists]` MRU entries were intentionally left untouched.
- **Dev/test scripts depend on bundled Indy** (#945): `BatchCompile.cmd`, `test/CompileTest.{cmd,ps1}`, and `test/CompileRadioTester.{cmd,ps1}` hardcoded an external `C:\Indy\Lib\*` install; repointed to `C:\tr4w\tr4w\include\*`. `BuildServer.ps1`'s `$IndyRoot` default changed from `C:\Indy\Indy\Lib` to the bundled `…\tr4w\include` (derived from `$ProjectRoot`), matching `FullBuild.ps1` and the script's own header comment, so standalone server builds no longer need an external Indy. A stale `C:\Indy\Indy\Lib` path in a `FullBuild.ps1` comment was corrected.
- **Verified**: Delphi 7 IDE build of `tr4w.dpr` against the corrected paths compiles and links.

#### ESP VERSIONINFO LANGID (`tr4w/FullBuild.ps1`) — Issue #941, PR #946

- **ESP added to the VERSIONINFO `$langMap`**: `LangId = 0x0C0A` (Spanish — Spain, International/Modern sort, es-ES), `CodePage = 1252`. The 2026-05-28 ESP backfill added ESP to the build matrix (`$otherLangs`) but not the VERSIONINFO table, so per-language ESP builds printed `No VERSIONINFO LANGID mapping for 'ESP' -- defaulting to ENG` and tagged the exe's embedded version info as English (`0x0409`). Cosmetic metadata only — the UI was already Spanish via `-DLANG_ESP` + the ESP `.res`. Stale param-doc comment updated to list ESP.

---

### 4.147.23 (2026-05-29) — NY4I

#### CI: entire release pipeline on the self-hosted runner (`.github/workflows/release.yml`, `.github/scripts/Invoke-VirusTotalScan.ps1` (NEW), `.github/workflows/version-guard.yml` (NEW), `tr4w/FullBuild.ps1`) — PR #942

- **Whole pipeline self-hosted**: the `virustotal-scan` and `release` jobs (previously `ubuntu-latest`) now run on the `[self-hosted, win-ci]` runner alongside `build`. GitHub-hosted runners can't host Delphi 7, and keeping all jobs on one machine removes the cross-OS artifact hand-off. `release.yml` trimmed ~259 lines.
- **VT scan extracted** to `.github/scripts/Invoke-VirusTotalScan.ps1` (curl-based upload + poll), now shared by CI and the local `FullBuild.ps1` pre-flight — single source of truth.
- **New `version-guard.yml`**: a "Verify Version.pas is present and parseable" check on pushes/PRs, so a malformed or missing `TR4W_CURRENTVERSION_NUMBER` can't reach a release tag.

---

### 4.147.22 (2026-05-29) — NY4I / N4AF

#### Spanish (ESP) + cross-language CFG portability (`tr4w/src/lang/tr4w_consts_esp.pas`, `tr4w/target/commands_help_esp.ini` (NEW), `tr4w/src/VC.pas`, `tr4w/src/uCFG.pas`, `tr4w/src/MainUnit.pas`) — Issues #925, #937, #938, PR #939

- **ESP enabled end to end**: filled `tr4w_consts_esp.pas` and added the full `commands_help_esp.ini`, putting Spanish on par with the other shipped languages.
- **`ColumnCanonicalName` (`VC.pas`)**: language-neutral column names (`BAND`/`DATE`/`UTC`/…) for persisting `COLUMN WIDTH` settings in CFG files. CFGs were previously language-locked — one saved by an English build failed to load in a Spanish/Russian/etc. build because `ColumnsArray[].Text` is translated at compile time. The canonical names match the historical English values so existing CFGs keep parsing.
- **Missing language constants filled** across `tr4w_consts_*.pas` (issue #925), using per-codepage byte-level edits to preserve each file's ANSI encoding and CRLF endings.

---

### 4.147.21 (2026-05-29) — NY4I

#### HamScore RTC 3.0 (`src/uHamScore.pas`, `src/uCabrillo.pas` (NEW), `src/uGetScores.pas`, `src/VC.pas`, `src/uCFG.pas`, `src/uExchangeBuilder.pas`, `src/trdos/logsubs2.pas`, `test/hamscore_mock.py`) — Issues #920, #930, #931, #932, PR #935

- **RTC 3.0 protocol** (#920): payload wrapped in `<rtc>...</rtc>` with `<dynamicresults>` as a child; `<contactinfo>` blocks use the 3.0 schema (`<ID>` + `<CabrilloString>` + `<timestamp>`). `ExtractDescription` parses the new `Description` JSON field for CFM-with-warning and Error responses. Default `HamScoreURL` set to `http://scoredistributor.net/`.
- **`dynamicresults` payload completion** (#930): added `<ops>`, `<club>`, `<qth>` blocks (state/section/grid4/grid6/country/continent/zone), assisted/overlay category fields, and `<soft>` / `<version>` split. `ReadCabrilloSummaryField` pulls missing values from `tr4w.ini` `[REPORT]` so no new CFG entries needed for Club/Section/State. `cqzone` always uses `ctyGetCQZone(MyCall)` (`MyZone` global is contest-zone-mode dependent and unsafe here). New `MyITUZone` global + `MY ITU ZONE` CFG, because large countries span multiple ITU zones.
- **Per-contest gating** (#931): new `HAMSCORE SEND CONTACT INFO` CFG (Boolean) and `RTC_CAPABLE_BIT = 8` flag in `ContestsBooleanArray` (bumped from `Byte` to `Word` for bit 8). `ContactInfoUploadAllowed` gates uploads on both. 12 contests marked RTC-capable.
- **SST ADIF/CAB names** (#932): SST entry now `ADIFName:'K1USN-SST'; CABName:'K1USNSST'`.
- **`uCabrillo.pas` (NEW)**: single source of truth for single-QSO Cabrillo line rendering (`BuildSingleQsoCabrilloLine`). Eliminates the prior split between `PostUnit`'s final-log writer and `uExchangeBuilder`'s score-XML fallback that caused "edit didn't reach HamScore" bugs.
- **`uExchangeBuilder.pas`**: SST/NAQP family arm added so exchange edits flow to HamScore (previously fell through to raw `ExchString`).
- **`trdos/logsubs2.pas`**: `DeleteLastContact` (ALT-Y handler) now calls `HamScoreOnDelete`/`HamScoreOnLog` on the delete/restore branches — was silently skipping the hook.
- **`test/hamscore_mock.py`**: `--description` CLI flag for the 3.0 Description field; pretty-printer + highlights updated; checks for `<rtc>` wrapper presence; banner reminds operator to set `HAMSCORE SEND CONTACT INFO = TRUE`.

#### Build & Release Pipeline (`tr4w/FullBuild.ps1`, `.github/workflows/release.yml`, `tr4w/include/`)

- **UPX opt-in** (`-UseUpx` switch, default off): UPX compression removed from the default build. Prior VirusTotal scans flagged the SER installer with 8 detections (including Microsoft Defender); a no-UPX rebuild dropped this to 3. Trade-off: ~2.4 MB larger installer / ~1 MB larger on-disk EXE, in exchange for fewer AV false positives and one less third-party supply-chain dependency. CI does not pass `-UseUpx`; build locally with `-UseUpx` to restore.
- **VERSIONINFO PE resource** (`-DVERSIONINFO_RES`): per-language `tr4w_<LANG>.exe` now embeds a Win32 VERSIONINFO block (FileVersion / ProductVersion / language code) generated from `Version.pas` at build time. Right-click → Properties → Details shows language + version.
- **Indy bundled by default**: `FullBuild.ps1` defaults `IndyRoot` to in-repo `tr4w/include` (Indy 10.6.3.3) instead of requiring an external `C:\Indy` install. `INDY_ROOT` env var still honored.
- **NSIS pre-flight check**: verifies all required NSIS source files exist before installer build; clearer error than failing mid-package.
- **`release.yml` english-only path**: routed through `FullBuild.ps1 -BuildInstallers` instead of an ad-hoc inline build, so CI and local share one code path.
- **Post-build zip step removed**: NSIS installer is the only release artifact; the redundant `.zip` was unused downstream.
- **VT scan local skip**: when running in CI, the local pre-flight VirusTotal check now emits a single terse skip line.

#### Documentation (`docs/UPDATING_RUNTIME_DLLS.md`)

- **New `UPDATING_RUNTIME_DLLS.md`**: process for refreshing the bundled HamLib, OpenSSL, `inpout32.dll`, and `rigctld.exe` binaries.

---

### 4.147.19 (2026-05-26) — NY4I / N4AF

#### CI release-build workflow (`.github/workflows/release.yml`, `tr4w/FullBuild.ps1`, `tr4w/build/full.nsi`, `docs/RELEASE_WORKFLOW.md`) — PRs #923, #926, #927

- **New `.github/workflows/release.yml`**: self-hosted Windows runner builds on tag push (`v4.*.*`) or manual `workflow_dispatch`. Three-job pipeline: `build` → `virustotal-scan` (Ubuntu) → `release` (Ubuntu, tag-push only). Validates the tag matches `Version.pas` (strips trailing `-all`), verifies Delphi 7 / Indy / NSIS / UPX present, runs `FullBuild.ps1`, uploads installer artifact, scans via VirusTotal API v3 with `VT_MALICIOUS_THRESHOLD = 8`, creates a draft GitHub Release with installer + `virustotal-report.md` attached.
- **Tag suffix `-all`** (e.g. `v4.147.19-all`) and the `workflow_dispatch` `all_languages` checkbox switch to `FullBuild.ps1 -AllLanguages -BuildInstallers`, producing 8 installers (ENG + RUS/SER/MNG/CZE/ROM/GER/UKR).
- **`FullBuild.ps1` parameterized**: `-ProjectRoot`, `-Delphi7Bin`, `-IndyRoot`, `-NSISBin`, `-UpxBin`, `-AllLanguages`, `-BuildInstallers`. `$ProjectRoot` auto-derives from `$PSScriptRoot` so any clone path works (default `C:\TR4W` or `D:\newsrc\TR4W` -- zero config). Each toolchain param defaults via the corresponding env var.
- **Per-language DCU caching** (`tr4w\target\dcu-cache\<lang>\`): each `-DLANG_xxx` build writes `.dcu`s into a private cache via DCC32's `/N` flag so language iterations don't trample `src\*.dcu`. Canonical ENG DCUs live in `src\` (Delphi 7 IDE-compatible). First build of a given language uses `-B` so DCC32 doesn't read ENG DCUs from `src\`; subsequent iterations are ~5-10 sec incremental.
- **Marker file `tr4w\target\.dcu-managed-by-fullbuild`** distinguishes first run (clears `src\*.dcu` to migrate from prior script versions) from steady state (incremental compile, ~30 sec).
- **`Build.cmd`, `BuildAll.cmd`, `BuildAllInstallers.cmd`** thin wrappers added at repo root for the three common modes.
- **`build/full.nsi` `TR4WVERSION` macro** drives the full version string; CI passes `/DTR4WVERSION=<version>`.
- **`docs/RELEASE_WORKFLOW.md`** new end-to-end guide; supersedes `docs/LOCAL_BUILD.md` (removed).

#### VirusTotal scanning (`.github/workflows/release.yml`, `tr4w/FullBuild.ps1`, `tr4w/build/release/.gitignore`)

- **CI VirusTotal job**: scans each `tr4w_setup_*.exe` via VT API v3, uploads `virustotal-report.md` as a workflow artifact, blocks the release job if any installer hits `VT_MALICIOUS_THRESHOLD = 8` (raised from initial 4 to absorb the ~7 heuristic false positives the unsigned NSIS+UPX+`inpout32.dll` combination consistently trips). Secret name: `VIRUS_TOTAL_API_KEY`. `workflow_dispatch` input `skip_virustotal` available for emergencies.
- **Local pre-flight scan in `FullBuild.ps1`**: when `$env:VIRUS_TOTAL_API_KEY` is set and `-BuildInstallers` produced installers, `Invoke-VirusTotalScan` uploads each via `curl.exe` (PS 5.1 `Invoke-RestMethod` lacks `-Form`), polls `/analyses/{id}` up to 10 minutes, prints CLEAN/WARN/BLOCKED verdict + permalink. Informational only -- never fails the local build.
- **Three stale `tr4w_setup_4_32.*.exe` installers** from March 2025 removed from `tr4w/build/release/`; `tr4w_setup_*.exe` added to that directory's `.gitignore`.

#### RTC HamScore canonical exchange follow-up (`src/uExchangeBuilder.pas`, `tr4w/test/hamscore_mock.py`) — PR #929

- **`BuildSentExchangeText` RTC special case**: ignores the on-air `CQExchange` template and builds the canonical SentExchange directly from `RXData.NumberSent + MyGrid` (no RST). Per HamScore RTC organizer email 2026-05, the signal report is intentionally skipped in BOTH `SentExchange` and `RxExchange`. Operators whose `CQExchange` template included `5NN`/`599` for on-air keying previously leaked RST into the upload; this commit isolates the upload path from the template.
- **`BuildRxExchangeText` RTC case** reaffirmed at `serial + ' ' + qth` (no RST), with a comment noting the canonical form is intentionally RST-less.
- **`tr4w/test/hamscore_mock.py`**: pure-stdlib Python local stand-in for HamScore RTC server. Listens on `127.0.0.1:8765`, decodes Basic auth, pretty-prints XML (wraps TR4W's multi-element bodies in a synthetic root for `xml.dom.minidom`), URL-decodes N1MM-style form-encoded bodies, inline-highlights `SentExchange`/`RxExchange`/`Call`/etc., returns `{"Status":"CFM"}` (overridable via `--response CFM|OK|ResyncLog|Error`).

#### TS-890 LAN protocol + radio bug fixes (`src/uRadioKenwood.pas`, `src/uBandmap.pas`, `src/trdos/logradio.pas`) — PR #922

- **TS-890 LAN keepalive** every 5 seconds, wait for `##TI;` before init commands, parsing of `TB`/`FT`/`RT`/`XT` status responses. Fixes intermittent disconnects and missing band/mode updates over LAN.
- **`RadioObject.SendCW` uninitialized-locals fix**: `charProcessed` and `sendNow` were read before assignment; under Delphi 7 codegen this surfaced as silent failure to send CW via CAT on Kenwood and Elecraft radios (CW-by-CAT mode). Both initialized to `False` at function entry. Latent since CW-by-CAT was introduced.
- **`uBandmap.pas` `CurrentCursorPos` uninitialized fix**: variable was conditionally assigned then unconditionally read in the bandmap repaint path; initialized to `-1` so the no-cursor branch is taken deterministically.

#### `FullBuild.ps1` output zip step (`tr4w/FullBuild.ps1`) — PR #922

- After a successful build, `tr4w.exe` is zipped to `tr4w/target/dist/tr4w-<version>-<branch>-<timestamp>.zip` for off-site tester distribution. Branch name from `git rev-parse --abbrev-ref HEAD` (slash-safe). Disambiguates "two `tr4w.exe` attachments in the inbox" scenarios during whack-a-mole testing.

#### LANG constant derived from compiler flags (`src/VC.pas`, language constants files) — PR #924

- **`{$IFDEF LANG_RUS}` ... `{$ENDIF}`** dispatch in `src/VC.pas` derives the `LANG` const from the `-DLANG_xxx` compiler flag passed by `FullBuild.ps1` (or the IDE). Previously `LANG` was a hand-edited string constant requiring a manual swap before each per-language build; the factored form lets the same source tree compile every language from CI by varying only the compiler flag.
- **Per-language constants files**: missing translation strings restored where the Russian / Ukrainian files had commented-out or absent definitions (`TC_UPLOADEDSUCCESSFULLY`). Cyrillic strings preserved through byte-level edits to avoid CP1251 → UTF-8 round-trip corruption.
- **English-fallback strings** in non-English `*_consts_*.pas` files translated to their respective languages.

#### Submodule cleanup

- **Orphan submodule pointers** to `rekor-cli` and `root-signing` removed from the working tree. Eliminates `git status` noise on fresh clones.

#### Online-scoring spec gap analysis (issue tracker only)

- **Issue #930 opened**: catalogues gaps between TR4W's HamScore `dynamicresults` XML and the spec at <https://blog.contestonlinescore.com/online-scoring-xml-specification/>. Missing: `<ops>`, `<club>`, full `<qth>` block, `<class>` `assisted`/`overlay` attributes, per-band `<point>` totals, separate `<soft>`/`<version>` elements. Plus a Phase 3 plan to support ContestOnlineScore.com as a sibling endpoint. No code changes in this version; tracking only. Kept separate from issue #920 (RTC 3.0 protocol, effective 2026-06-01) so #930's incremental fixes can ship before the next RTC contest.

---

### 4.147.15 (2026-05-21) — NY4I

#### HamScore RTC payload TRACE log + canonical sent/rx exchanges (`src/uHamScore.pas`, `src/uExchangeBuilder.pas`, `src/trdos/logsubs2.pas`, `src/MainUnit.pas`, `tr4w.dpr`) — Issue #921 / PR #921

- **TRACE-level log of outgoing HamScore RTC POST** (URL, effective username, full XML payload) added in `THamScoreUploader.PostToServer`, guarded by `FLogger.IsTraceEnabled` so the payload is only stringified when trace logging is active.
- **New shared unit `src/uExchangeBuilder.pas`** exporting two plain-text builders (`BuildSentExchangeText`, `BuildRxExchangeText`) consumed by both the HamScore RTC POST and the N1MM-style UDP `ContactInfo` broadcast in `logsubs2.pas`. Eliminates the prior duplication where `<SentExchange>` echoed `RXData.ExchString` in both code paths.
- **`BuildSentExchangeText` rebuilds from the contest's `CQExchange` template** set in `LogCfg.pas` at contest start. Substitutes `#` → `NumberSent` and the CW shorthand `5NN` → `599` so scoring consumers see canonical numeric RST. Whitespace collapsed and trimmed. Empty template falls back to `RXData.ExchString`. Future work: per-contest "RTC exchange template" in the radio/contest factory.
- **`BuildRxExchangeText` dispatches on `RXData.ceContest`** and rebuilds from parsed `ContestExchange` fields in scoring-canonical order so the operator-typed order ("EL88 1234" vs "1234 EL88") no longer leaks into RTC/UDP submissions. Contests covered: `CQWPXCW`/`CQWPXSSB`/`DARCWAEDCCW` (`RST + serial`), `CQWWCW`/`CQWWSSB`/`IARU` (`RST + zone`), `CQ160CW` (`RST + QTHString`), `ARRLDXCW`/`ARRLDXSSB` (`RST + QTHString` US side or `RST + Power` DX side), `ALLASIANCW`/`ALLASIANSSB` (`RST + Age`), `CWOPS` / CWT (`Name + QTHString`), `CWOPEN` (`serial + Name`), `RTC` (`serial + QTHString` — no RST on air), `ARRLFIELDDAY`/`WINTERFIELDDAY` (`ceClass + QTHString`). Unknown contests fall back to `RXData.ExchString` (no regression).
- **Default RST inference**: `RSTReceivedString` returns `599` on `CW`/`Digital`, `59` on Phone/FM when `RXData.RSTReceived = 0` (operator accepted parser default).
- **`logsubs2.pas` UDP `BuildUDPContact`**: both `<SentExchange>` (previously `Trim(RxData.ExchString)`) and `<exchange1>` (previously a 2-case `ActiveExchange` switch falling back to `ExchString`) now route through the shared builders so HamScore RTC and N1MM-style UDP consumers see identical canonical strings.
- **`uHamScore.pas`** retains thin `BuildSentExchange` / `BuildRxExchange` wrappers that XML-escape the shared text helpers' output.

#### X-QSO "All" column regression in score grid (`src/MainUnit.pas`) — Issue #750 follow-up

- **`LoadinLog` was double-counting X-QSO records in `QSOTotals[AllBands, Both]`**. Every per-band/per-mode counter (`QSOTotals[Band, Mode]`, `QSOTotals[Band, Both]`, `QSOTotals[AllBands, Mode]`, `ContinentQSOCount`, `TimeSpentByBand`) was inside the `(ceQSO_Deleted = False) and (ceXQSO = False)` guard at lines 5498-5499, but the `inc(QSOTotals[AllBands, Both])` at line 5529 was outside it. Result: the score grid's "All" column counted X-QSO records while every per-band column correctly excluded them (e.g. 13 on 20m, 14 under "All" with one X-QSO). Increment moved inside the guard.

---

### 4.147.13 (2026-05-18) — NY4I

#### TR4WSERVER auto-sync log on reconnect (`src/uNet.pas`, `src/uCFG.pas`, `src/uGetServerLog.pas`, `tr4w.dpr`, `src/lang/*`) — Issue #912

- **New `SERVER AUTO SYNCHRONIZE LOG ON CONNECT` config flag** (Boolean, default `FALSE`). When `TRUE`, the "Difference in logs" modal that fires on every client reconnect during a multi-op contest is skipped and the server log is downloaded silently via the existing `RunSyncThread` worker.
- **Headless sync path**: `ProcessServerLogInfo` in `uNet.pas` dispatches to a new `HeadlessSyncMode` branch in `uGetServerLog.pas`. UI updates (status labels, progress bar, dialog close) are gated on `not HeadlessSyncMode` so the worker can run without a dialog HWND.
- **Thread-affinity fix for log replace**: `LoadinLog` touches ListView controls and must run on the thread that created them. Worker `PostMessage`s `WM_USER_HEADLESS_SYNC_REPLACE` to the main HWND; new handler in `tr4w.dpr`'s `WindowProc` invokes `LoadinLog` on the UI thread.
- **Safety gate**: auto-sync only triggers when the server's contest matches the client's (or server reports `DUMMYCONTEST`). Contest mismatch still falls through to the existing dialog so the wrong-server case warns the operator.
- **Operator feedback**: INFO log line plus transient `QuickDisplay` toast via new `TC_AUTOSYNCHRONIZINGLOG` constant, added to all 11 language files via byte-level insertion to preserve ANSI codepages + CRLF.
- **Design doc** committed as `docs/NETWORK_LOG_AUTO_SYNC.md`.

#### 3830 Score report + standalone Cabrillo Summary edit (`src/trdos/postunit.pas`, `src/uCbrSum.pas`, `src/uMenu.pas`, `src/MainUnit.pas`, `src/VC.pas`) — Issue #914

- **`ExportTo3830Scores` in `postunit.pas`** writes `<logname>_3830Score.txt` matching the 3830scores.com submission-form layout, then auto-previews in the default text editor. New menu entry `menu_3830scores = 10021` under File → Reports.
- **Adaptive table layout**: per-band rows always emit all 8 HF/VHF rows (160/80/40/20/15/10/6/2), with additional VHF/UHF rows appended only when non-zero. Mode columns (`CW Qs` / `Ph Qs` / `Dig Qs`) appear only for modes that have logged QSOs. `Ph` reads from `RawQSOTotals[band, Phone]`, which already folds FM via `LoadTotalCount`.
- **Mults columns adapt to contest type**: per-band Mults column appended iff `MultByBand = TRUE` (CQ-WW, CQ-160). Bottom summary emits per-mode lines (`CW Mults` / `Ph Mults` / `Dig Mults`) + total iff `MultByMode = TRUE` (FQP, NAQP); single `Mults: N` otherwise (CQ-WPX).
- **Metadata header silently reads `tr4w.ini [REPORT]` keys** (`_OPERATORS`, `_CATEGORY-OPERATOR`, `_CATEGORY-POWER`) — the same keys the Cabrillo Summary dialog writes. `Call Used` reads from `MyCall`. No dialog popup at report time.
- **New Tools → Edit Cabrillo Summary…** entry (`menu_edit_cabrillo_summary = 10022`) opens the existing Cabrillo Summary dialog standalone. Implementation reuses `OpenStationInformationWindow` with `lParam=0` so `CabrilloSummaryProc` is nil; `WM_COMMAND` case 1 in `uCbrSum.pas` handles the nil-callback branch by saving all `ctrSave=True` fields to `tr4w.ini [REPORT]` then closing (same path as ExitAndClose). Cabrillo file generation flow (`Ctrl+Alt+B`, non-nil callback → `CreateCabrilloFile`) unchanged. Surfaced because the 3830 report depends on those `[REPORT]` values and prior UI only let the operator set them at contest creation or next Cabrillo build.

#### New Contest / Open Config dialog label widths (`src/uNewContest.pas`) — Issue #915

- **CATEGORY-* labels were clipped**: `CATEGORY-OPERATOR` rendered as `ATEGORY-OPERATOR` (missing leading `C`), `CATEGORY-TRANSMITTER` as `EGORY-TRANSMITTER`. Fix: shrink left column (caption / contest listbox / Latest config button) from 280 → 250 px and reclaim 30 px for the right-side labels (`x: 300 → 270`, width `~148 → ~178` px). Right edge of label area (`x=448`) and dropdown/edit controls (`x=455`) unchanged. Listbox at 250 px still fits typical 25–30 char contest folder entries.

#### ADIF `CONTEST_ID` regression (`src/uADIF.pas`) — Issue #887 follow-up

- **`CONTEST_ID` emission was empty for 156 of TR4W's contests** (including all CQ-WW, CQ-WPX, ARRL-DX, etc.). Issue #887 extracted ADIF export from `PostUnit`/`MainUnit` into `uADIF.pas` but dropped the `ContestTypeSA[]` fallback that `logsubs2.pas:2782`, `uGetScores.pas:435`, and `uGetScores.pas:564` all still use: when `ContestsArray[ceContest].ADIFName` is empty, fall back to the parallel `ContestTypeSA[]` string (which IS the standard ADIF Contest_ID for the majors — `CQ-WPX-SSB`, `CQ-WW-CW`, `ARRL-DX-CW`, etc.). `EmitADIFField` silently suppresses empty values, so the field was missing entirely from exports. Single-line restore at `uADIF.pas:1294-1297` covers all 156 contests without per-contest data entry.

#### Build hygiene: `cty.dat` no longer re-included via gitignore negation (`.gitignore`)

- **Removed `!tr4w/target/cty.dat` negation** that re-included the file under the `tr4w/target/*` blanket ignore. `cty.dat` is rewritten by TR4W at runtime, so it always showed as modified in `git status` and `git add` was willing to stage those runtime edits. The file remains tracked in master (fresh clones still get a working country database); `git add tr4w/target/cty.dat` is now blocked, with `git add -f` as the documented escape if the master copy genuinely needs updating. Recommendation: `git update-index --skip-worktree tr4w/target/cty.dat` once per clone to silence `git status` noise.

---

### 4.147.12 (2026-05-16) — NY4I

#### TR4WSERVER disconnect UX (`src/uNet.pas`, `src/lang/*`) — Issue #910

- **Modal dialog replaced with non-blocking toast**: when the TR4WSERVER connection drops, `uNet.pas:252-260` no longer pops a `MessageBox` ("Connection to TR4WSERVER lost.") that blocked the call/exchange windows mid-contest. The notification is now a `QuickDisplay` toast in the status row. `showwarning(wsprintfBuffer)` → `QuickDisplay(wsprintfBuffer)`.
- **Network window title bar reflects state**: added `ShowConnectionStatus(TC_DISCONNECTEDFROM)` call alongside the toast so the title bar reads `Network : ** DISCONNECTED from LOCALHOST:1061` until reconnect. On reconnect, `ConnectThread` already calls `ShowConnectionStatus(TC_CONNECTEDTO)` which restores the normal title automatically.
- **Auto-reconnect was already in place** (`uNet.pas:229-246` WM_TIMER handler calls `TryConnectToNetwork` every `tNetStatusUpdateInterval` ms while `NetSocket = 0`); only the notification UX needed fixing.
- **New language constant `TC_DISCONNECTEDFROM`** added to all 11 language files (`tr4w_consts_*.pas`) via byte-level insertion to preserve original ANSI codepages and CRLF line endings. English: `'** DISCONNECTED from '`; conservative Latin-script translations for ger/pol/cze/ser/esp/rom; English fallback for rus/ukr/mng/chn (translations to follow).
- **Title-bar color limitation noted**: standard Win32 title bars cannot be colored without custom-painting the non-client area; ASCII `**` prefix + caps used as the visual cue instead. A colored status banner inside the dialog deferred as a future enhancement.

---

### 4.147.11 (2026-05-16) — NY4I

#### Bandmap inactive-radio guards (`uRadioPolling.pas`, `trdos/logwind.pas`, `uSpots.pas`) — Issue #908

- **SO2R gate at inactive-radio polling path (`uRadioPolling.pas:3138`)**: Gav-added "follow inactive radio when tuned" code was missing the `TwoRadioMode` gate that the older `logwind.pas:4933` legacy path already had. With `TWO RADIO MODE = FALSE`, an inactive radio's polling thread could still mutate `BandMapBand`/`BandMapMode`. Now gated on `TwoRadioMode`.
- **Sentinel-value guard at three sites**: `FilteredStatus.Band = NoBand` and `FilteredStatus.Mode = NoMode` are "haven't received from radio yet" sentinels. Three sites propagated them unconditionally into globals (`ActiveBand`/`ActiveMode`/`BandMapBand`/`BandMapMode`), blanking the bandmap on startup when an inactive Icom polling thread fired before its handshake completed. Guard added at `uRadioPolling.pas:3088` (active-radio polling), `uRadioPolling.pas:3138` (inactive-radio polling — confirmed culprit), and `logwind.pas:4933` (legacy LogWind path).
- **Diagnostic TRACE logging**: `[DisplayBandMap]` entry state, `[SpotsList.Display]` per-filter rejection breakdown (NextDup/Band/Mode/DupeFlag/CQ/WARC/MultsOnly/VHF) + listbox populate stats, `[ProcessFilteredStatus]` polling-thread state on each active-radio poll, `[BMWriter LOGWIND:4933 inactive-FS]` when the legacy LogWind path fires. TRACE-only — no behavior change at default log levels.

---

### 4.147.10 (2026-05-15) — NY4I

#### Icom network disconnect color, recovery, and detection speed (`uRadioIcomBase.pas`, `uNetRadioBase.pas`, `uRadioPolling.pas`, `uIcomNetworkTypes.pas`) — Issue #907

Three compounding defects in Icom network disconnect handling. Surfaced during IC-7760 testing: turn the radio off → ~15 s before magenta "radio lost" indicator appeared → ~1 s later the indicator switched back to normal color → never actually recovered when the radio was turned back on.

- **Alert color flashed back to normal during reconnect**: `TIcomRadio` did not override `GetIsOperational`, so it inherited the base default `True`. When the polling thread fired its 1-second-after-disconnect reconnect, the transport went `Disconnected → WaitingForHere`, the polling thread took the "connected" branch, and `uRadioPolling.pas:781` unconditionally cleared the alert. **Fix**: `TIcomRadio.GetIsOperational` now returns `True` only when `FNetworkTransport.State = icsConnected`; `uRadioPolling.pas:781` changed to `SetRadioAlertState(not ro.IsOperational)`.
- **No recovery from stuck handshake**: transport sends one `$0003` AYH packet on `Connect()` and sits in `WaitingForHere` forever if no `$0004` reply arrives — exactly what happens when `Connect()` fires while the radio is off. **Fix**: new stuck-handshake detector at top of `pNetworkRadio`'s connected branch — when `IsConnected = True && IsOperational = False` persists >8000 ms, force `Disconnect` so the next iteration re-fires `Connect()` with a fresh AYH. Gated on new virtual `TNetRadioBase.GetCanRecycleOnStuckHandshake` (default `False`); `TIcomRadio` overrides to `True` for network path. Flex (whose `IsOperational` tracks slice validity, not handshake state) and K4 / HamLib Direct (TCP-based) keep the default.
- **Disconnect detection took 15 seconds**: `ICOM_PING_DEAD_TIMEOUT_MS` was `15000` (150 missed 100 ms pings). **Fix**: lowered to `3000` (30 missed pings).

---

### 4.147.09 (2026-05-14) — NY4I / N4AF

#### HamScore RTC Realtime Upload (new `src/uHamScore.pas`, hooks across `logsubs2.pas`, `uEditQSO.pas`, `uCFG.pas`, `MainUnit.pas`, `tr4w.dpr`) — Issue #783

Worker-thread uploader that POSTs contest log data to hamscore.com every 2 minutes per the RTC v2.3.3-xml specification: `<dynamicresults>` plus zero or more `<contactinfo>` / `<contactreplace>` / `<contactdelete>` / `<deletelog>` containers per POST. HTTP Basic auth, callsign as username.

- **`THamScoreUploader` (TThread)**: waits on stop event + cycle event via `WaitForMultipleObjects(120000)`. Stop event terminates on shutdown; cycle event lets the UI's "Push Now" trigger an early cycle.
- **`TRTCContact`**: pre-renders the XML body on the main thread at enqueue time so the worker holds no live `ContestExchange` references.
- **Reliability per spec section 2.2**: snapshot of pending list taken under `TCriticalSection`; not-CFM responses (network error, HTTP non-2xx, server error, ResyncLog, unexpected) restore the snapshot to the head of the pending list for the next cycle. Only explicit `"Status":"CFM"` frees the contacts.
- **HTTP transport**: `TIdHTTP` + `TIdSSLIOHandlerSocketOpenSSL` (TLS 1.2). Connect 15s, read 30s.
- **Status parser**: `Pos()` lookup; recognises `CFM`/`OK`/`Error`/`ResyncLog`. No JSON dependency.
- **`<dynamicresults>` reuse**: extracted public `BuildDynamicResultsXml: AnsiString` from `uGetScores`; mirrors `MakePOSTRequestNew`'s schema but returns AnsiString without the `xml=` prefix or shared `GetScoresBuffer`. Existing 5-min scoreboard poster unchanged.
- **Hooks**: `LogContact` → `HamScoreOnLog`; `uEditQSO` → `HamScoreOnEdit` / `HamScoreOnDelete`. Cheap no-ops when uploader is nil.
- **Config**: `HAMSCORE ENABLE` (Boolean), `HAMSCORE URL` (default `https://hamscore.com/postxml/index.php`), `HAMSCORE USERNAME` (empty → MyCall), `HAMSCORE PASSWORD` (`ctPassword`).

#### HamScore Status Window (`src/uHamScore.pas` `HamScoreDlgProc`, `MainUnit.pas`, `uMenu.pas`, `VC.pas`) — Issue #783 Phase 4

- **`tw_HAMSCOREWINDOW_INDEX`** (slot 20, was `tw_Dummy10`). Menu id `menu_windows_hamscore = 10219` lines up with `OpenTR4WWindow`'s `CheckMenuItem(10199 + Ord(ID))` so the menu auto-checkmarks while open. Auto-mapper bound in `WM_COMMAND` extended from `menu_windows_dupesheet2` to `menu_windows_hamscore`.
- **Layout**: anchor-based via `HamScoreLayoutControls`. Top labels stretch full client width; status field is a multi-line read-only edit (`ES_MULTILINE | ES_READONLY | ES_AUTOVSCROLL | WS_VSCROLL`) that fills remaining space; buttons anchor bottom-left.
- **Anti-flicker resize**: suspends repainting (`WM_SETREDRAW=0`), moves all controls with `bRepaint=False`, then one `RedrawWindow(RDW_INVALIDATE | RDW_ERASE | RDW_ALLCHILDREN)`. Eliminates the ghost-text artifacts left by per-`MoveWindow` partial invalidation.
- **Min drag size**: `WM_GETMINMAXINFO` caps `ptMinTrackSize` at 410×270.
- **Diff-aware refresh**: `SetTextIfChanged` keeps the 1 Hz timer from resetting scroll position or text selection.
- **Push Now**: signals `FCycleEvent` so the worker wakes before the 2-min timer.
- **Visibility persists across restart**: `OpenOtherWindows` restore loop and `WndRect` default-init loop both extended from `tw_DUPESHEETWINDOW2_INDEX` to `tw_HAMSCOREWINDOW_INDEX`.

#### Resync Flow (`MainUnit.pas`, `src/trdos/logsubs2.pas`, `uMenu.pas`) — Issue #783 Phase 3

- New Tools-menu item `menu_hamscore_resync` (10609): enqueues `<deletelog>` via `HamScoreResyncFromScratch`, then iterates the binary log via new `SendFullLogToHamScore` (mirrors `SendFullLogToUDP`'s `OpenLogFile` / `ReadVersionBlock` / `ReadLogFile` / `GoodLookingQSO` pattern). Spec sections 1.7 + 2.4.

#### Password Masking in Settings Dialog (`src/uOption.pas`, `src/uInputQuery.pas`, `src/VC.pas`, `src/uCFG.pas`) — Issue #783

The Ctrl+J Settings listview was displaying every `ctPassword` field in the clear.

- **`ctPassword` rows mask as `'********'`** in the listview by default. Fixed length so the actual password length doesn't leak.
- **"Show passwords" checkbox** (`BS_AUTOCHECKBOX`) at x=560, y=472 — on the dialog itself, not the listview, so it stays visible regardless of scroll position. Per-session state, resets unchecked at every open.
- **`RefreshPasswordRows`** iterates the listview, finds `ctPassword` rows via `IndexArray + CFGCA[].crType`, rewrites each row's value-column text via `ListView_SetItemText`.
- **Edit dialog (double-click) honors the toggle**: when off, pre-fill is the mask AND the input edit gets `EM_SETPASSWORDCHAR(Ord('*'))` so new typing appears as `*`. OK with text equal to the mask → no change (the real password is preserved). Empty field → pre-fill empty regardless. New `tInputDialogPassword` flag in `VC.pas` joins the existing input-dialog flags.
- **After successful edit**: `ctPassword` rows refresh through `RefreshPasswordRows` so the row stays masked when the toggle is off (previously bypassed the mask via direct `ListView_SetItemText`).
- **`SERVER PASSWORD`** type fix in `uCFG.pas`: was `crType: ctString` instead of `ctPassword` — corrected so the masking applies. No other code touched the type.

---

### 4.147.08 (2026-05-14) — NY4I / N4AF

#### Generic Network Credentials (`src/uCFG.pas`, `src/uCAT.pas`, `src/trdos/logradio.pas`) — Issue #904

The Icom-prefixed network-credential config statements rebadged because the Kenwood TS-890 (Issue #436) also needs LAN credentials.

- **Storage rename**: `Radio*.IcomNetworkUsername` / `IcomNetworkPassword` → `Radio*.NetworkUsername` / `NetworkPassword` in `logradio.pas`. Three internal call sites in `SetUpRadioInterface` updated.
- **CFGCA**: new canonical `RADIO ONE/TWO NETWORK USERNAME/PASSWORD` statements; existing `RADIO ONE/TWO ICOM NETWORK USERNAME/PASSWORD` retained as backward-compat aliases at the same storage. `CommandsArraySize` delta bumped +4 → +8.
- **CAT dialog** (`uCAT.pas`): `UpdateIcomCredentialsVisibility` → `UpdateNetworkCredentialsVisibility`; labels "ICOM USERNAME/PASSWORD" → "NETWORK USERNAME/PASSWORD". On Save, writes the canonical name and deletes the legacy `ICOM NETWORK ...` key (`WritePrivateProfileString` with nil) so the .ini doesn't accumulate stale duplicates.

#### Kenwood TS-890 Native Control (new `src/uRadioKenwoodTS890.pas`, `src/trdos/logradio.pas`, `src/uRadioFactory.pas`, `src/uCAT.pas`) — Issue #436

The TS-890S was previously HamLib-only. Now native serial CAT and direct TCP/IP LAN control.

- **Native serial** (`logradio.pas`): `RadioParametersArray[TS890]` → `rt: rtKenwood`; default `BR4800`; `P:0` → `P:1` for polling. Dropped from `HamLibONLYRadios`; added to `KenwoodRadios`, `RadioSupportsCWByCAT`, `RadioSupportsCWSpeedSync`, `RadioSupportsPlayDVK`. Added to every Kenwood case statement that previously listed TS990 (~12 sites: RIT clear/bump, VFO up/down, CW send / KS / KY, memory keyer with `hiMem := 6`, AI/IF parsing in the polling code).
- **Native network** (new `TKenwoodTS890Radio` extending `TNetRadioBase`): Speaks Kenwood ASCII CAT over a TCP socket after a 3-step LAN auth handshake: `##CN;` → `##CN1;`, `##ID0<idLen:2><pwLen:2><id><pw>;` → `##ID1;`. Default port 60000.
- **Auth state machine**: `ksNone` → `ksWaitingForCN` → `ksWaitingForID` → `ksAuthenticated` (or `ksAuthFailed`). All CAT operations are no-ops until authenticated.
- **Post-auth init**: `AI2; FA; FB; OM0; OM1; KS; TB; FT; RT; XT; ID;`. `ID;` must return `ID024;` for TS-890S.
- **AI2 push** handles freq/mode updates; `requiresPolling := False`.
- **TS-890 OM mode map** per Kenwood PC Command Reference Rev 1: `1=LSB 2=USB 3=CW 4=FM 5=AM 6=FSK 7=CW-R 9=FSK-R A=PSK B=PSK-R C/D/E/F=LSB/USB/FM/AM-DATA`.
- **CW speed**: 4–60 wpm via `KSnnn;`.
- **RIT/XIT**: `RC;` clears, `RU<nnnnn>;` / `RD<nnnnn>;` sets a specific offset (silently capped at 9999). RIT and XIT share one offset.
- **Filter slots A/B/C** via `FL00/01/02`. `SetFilterHz` no-op (no Hz-based bandwidth-set CAT command picked).
- **Memory keyer** PB1..PB6.
- **`SetMode(mode, nrVFOB)` known limitation**: TS-890 OM SET ignores its P1 (VFO) byte per spec, so cross-VFO mode-set isn't possible with one command.
- **Factory wiring** (`uRadioFactory.pas`): new `rmKenwoodTS890`; `CreateRadioNetwork` case; `ModelToString`, `IsModelSupported`, `GetSupportedModels` updated. `MapRadioModelToFactory` (`logradio.pas`) routes `TS890` → `rmKenwoodTS890`. `SetUpRadioInterface` sets credentials before `Connect`.
- **CAT dialog** shows credential fields when the operator picks TS890 + TCP/IP port.

#### Dropdown Alphabetization (`src/VC.pas`, `src/trdos/logradio.pas`)

TS890, IC905, IC7300MK2 were each appended at the end of `InterfacedRadioType` — operators couldn't find TS890 in the Radio Type combo because it sat below the HamLib-only block. Pascal `case` matches enum members by name not ordinal, so moves don't break case statements.

- Moved `TS890` between `TS870` and `TS940` in the enum + parallel `InterfacedRadioTypeSA` and `RadioParametersArray`.
- Moved `IC905` between `IC781` and `IC910`.
- Moved `IC7300MK2` right after `IC7300`.
- **Cleanup**: removed `, IC905, IC7300MK2` tails from 12 sites that listed `IC78..IC9700, IC905, IC7300MK2` patterns. Now that the two members fall WITHIN the `IC78..IC9700` ordinal range, the explicit tails became "duplicate case label" compile errors.
- **Positive side effect**: `[IC78..IC9700, OMNI6]` patterns in `uProcessCommand.pas` and `uRadioPolling.pas` (which never had the tail) now correctly include IC905 and IC7300MK2.

#### Version.pas Build Unbreak (`src/Version.pas`)

- Closed an unterminated string literal introduced in commit `a334faa` (the "Issue #903 4.147.07" version bump): `'4.147.07+++…+++ ;` had an opening quote, a run of `+` characters, no closing quote before the semicolon. `FullBuild.ps1` failed at the unit-tests pre-gate. No version-number change.

---

### 4.147.07 (2026-05-14) — NY4I / N4AF

#### RTC Contest (`src/VC.pas`, `src/trdos/loggrid.pas`, `src/trdos/logstuff.pas`, `src/trdos/fcontest.pas`, `src/uNewContest.pas`) — Issue #902, PR #903

Real-Time Contest (RTC, contestonlinescore.com) — 4-hour mixed-mode (CW + SSB) HF event. Exchange: serial number + 4-character Maidenhead grid. Distance-based scoring via Haversine between grid centers.

- **Reuse over new infrastructure**: existing `RSTQSONumberAndGridSquareExchange` handles parsing, dupes, Cabrillo, and ADIF. Only contest definition and scoring needed code.
- **`VC.pas`**: `ContestType.RTC`, `RTCQSOPointMethod`, plus `ContestsArray` / `ContestTypeSA` / `ContestsBooleanArray` / `QSOPointMethodSA` rows. `AE: RSTQSONumberAndGridSquareExchange`, `DM: GridSquares`, `AIE: GridInitialExchange`, `CABName: 'RTC'`, `WA7BNM: 782`, `ciQB1 + ciQM0 + ciMB1 + ciMM0` (per-band dupes, per-band mults, mode-agnostic).
- **`loggrid.pas`**: new `RTCGridDistance` — pure Haversine between 4-char grid centers, R=6371 km. Verified against rules fixture `FN36 → DM18 = 3664.72 km` (exact). Existing `GetDistanceBetweenGrids` is Vincenty-style and `'LL'`-padded; numerically different, would push borderline QSOs into the wrong scoring tier.
- **`logstuff.pas`**: `RTCQSOPointMethod` case in `CalculateQSOPoints`. Tiers 1/2/3/4 points at <2000 / <4000 / <8000 / ≥8000 km. Out-of-rules QSOs (bands outside 40/20/15/10 or modes other than CW/Phone) score 0 and set `InhibitMults := True`.
- **`fcontest.pas`**: `RTC` init — `WARCBandsEnabled := False` (kills 30/17/12 at the band-switch level). CW function-key memories: `F3 = '# ' + MyGrid`, `F4 EX = 'NR # ' + MyGrid`, `F5 EX = '@ DE \ # ' + MyGrid`. RST is optional per rules and not transmitted by default. `MyGrid` substituted at FCONTEST init time (same idiom as `MyZone`).
- **`uNewContest.pas`**: RTC added to the 4-character-grid prompt branch.
- **Rule enforcement caveat**: TR4W has no per-band toggle (no `Band160Enable` etc.) and no per-mode disable. WARC is killed via the group toggle. 160 / 80 / digital modes are enforced only in the scoring branch — the operator can still tune and log there, but the QSO scores 0 and is excluded from mults.

#### UDP Wire-Format Bug Fixes (`src/trdos/logsubs2.pas`) — PR #903

- **`BandTypeToUDPContactBand[]` WARC labels were meter-band, not MHz**: other entries are MHz strings (`'1.8'`, `'3.5'`, `'7'`, `'14'`, `'21'`, `'28'`, `'50'`, ...), but the WARC slots had `'30'` / `'17'` / `'12'`. Consumers expecting `<band>18</band>` on 17m were silently dropping every WARC QSO. Fixed to `'10'` / `'18'` / `'24'`.
- **`<IsClaimedQso>` closing tag case-mismatch**: PR #901's X-QSO work emitted `<IsClaimedQso>...</IsClaimedQSO>` — strict XML parsers reject as malformed. Fixed to `</IsClaimedQso>` to match the opening tag.

#### `cMyGrid` Uninitialized-Memory Bug (`src/trdos/postunit.pas`) — PR #903

- **Cabrillo and ADIF writers leaked stack bytes after short grids**. Line 2349 had `TempGrid[7] := #0;` and line 4051 had `TempGrid[5] := #0;` — both assumed a fixed grid length. For a 4-char grid (e.g. `EL88`), line 2349 left bytes 5–6 holding uninitialized stack memory, which `wsprintf %-7s` then printed as non-printable characters. The mirror at line 4051 silently truncated 6-char grids.
- Fix: both sites now use `TempGrid[Length(MyGrid) + 1] := #0;` — terminator tracks the actual grid length. Works for 4-, 5-, and 6-char grids.
- **Latent for years**: every existing contest using `RSTQSONumberAndGridSquareExchange` (EUROPEAN VHF, TESLA, RF-VHF-FD, OZHCR-VHF) prompts for 6-char grids via `uNewContest.pas`. RTC is the first 4-char-grid consumer of that exchange type.

#### Developer Docs (`docs/ADDING_A_NEW_CONTEST.md`, `tr4w/test/udp_listen.py`) — PR #903

- New ~330-line guide distilled from the RTC work covering parallel-array alignment between `ContestsArray` / `ContestTypeSA` / etc., reusable exchange / scoring / multiplier types, the `cMyGrid` trap, the `GetDistanceBetweenGrids`-vs-Haversine trap, FCONTEST function-key idioms, and an end-to-end checklist.
- `tr4w/test/udp_listen.py` — 38-line port-12060 listener used during testing of the UDP wire-format fixes.

---

### 4.147.06 (2026-05-13) — NY4I / N4AF

#### X-QSO Support (`src/VC.pas`, `src/uEditQSO.pas`, `src/MainUnit.pas`, `src/trdos/logsubs2.pas`, `src/uADIF.pas`, `res/`) — Issue #750, PR #901

X-QSO records stay in the log for NIL protection of the worked station but contribute nothing to the score — no QSO count, no multipliers, no points, no presence in the dupe sheet.

- **Storage**: `ceXQSO: Boolean` in `ContestExchange`, freed from `sReserved` (record size unchanged; legacy logs read as `ceXQSO=False`).
- **Edit dialog**: X-QSO checkbox after S&P. `FLD_XQSO = 170` with Set/GetCheck handlers in `uEditQSO.pas`.
- **Visual indicator**: full row grayed in editable log view (mid-gray text via `NM_CUSTOMDRAW`).
- **Score/dupe/mult exclusion**: enforced at both rebuild paths — `tUpdateLog(actRescore)` and `LoadinLog`. X-QSO records have `QSOPoints` zeroed at rescore (DXLog.net convention — consistent visual `0` in Pts column). Toggle X-QSO off and a normal rescore restores points based on contest rules.
- **ADIF emit**: `APP_TR4W_CLAIMEDQSO` field (`1` normal, `0` X-QSO); TR4W-namespaced.
- **ADIF import**: recognizes `APP_TR4W_CLAIMEDQSO`, `APP_N1MM_CLAIMEDQSO`, `APP_DXLOG_XQSO` for cross-tool round-trip.
- **Cabrillo**: leading tag becomes `X-QSO:` instead of `QSO:`.
- **UDP**: `LogContactToUDP` reports `<IsClaimedQso>0</IsClaimedQso>` for X-QSO and skipped records.
- **Resource files**: X-QSO checkbox (resource ID 170) added to all 10 remaining language `.RES` files (`tr4w_rus`, `tr4w_ser`, `tr4w_esp`, `tr4w_mng`, `tr4w_pol`, `tr4w_cze`, `tr4w_rom`, `tr4w_chn`, `tr4w_ger`, `tr4w_ukr`).
- Tests: 632 unit tests pass; added `Test_RoundTrip_XQSO_Field`, `Test_Import_XQSO_N1MM_Convention`, `Test_Import_XQSO_DXLog_Convention`.

#### Column Auto-Fit Padding (`tr4w.dpr` `WindowProc`) — Issue #900, PR #901

- **Double-click column-divider auto-fit now pads width so content survives restart**: at the just-fits threshold the Win32 Header control picked a width a few pixels narrower than the cell-content area (the ListView cell layout adds an internal margin). Value displayed correctly in the current session but applying the same pixel value on restart triggered ellipsis truncation (e.g. `14046.00` → `14046...`).
- Second issue uncovered during testing: the OS's internal auto-fit during `HDN_DIVIDERDBLCLICK` does **not** generate an `HDN_ENDTRACK`, so a flag-based "set in DBLCLICK, save in ENDTRACK" approach silently dropped the save on double-click.
- Fix: intercept `HDN_DIVIDERDBLCLICK` directly in `WindowProc`. Run auto-fit via `LVSCW_AUTOSIZE_USEHEADER`, read resulting width, add `COLUMN_DOUBLECLICK_PAD_PX` (12 px), apply, `SaveColumnWidthToConfig`, return `Result := 1; Exit;` to suppress the OS's default auto-fit. Manual drag unchanged — `HDN_ENDTRACK` still saves dragged width exactly.

#### WSJT-X Mult-Check Gate (`src/uWSJTX.pas`) — PR #901

- **Skip multiplier lookups for QSO-count-only contests**: CQ-decode handler was calling `DetermineIfNewMult` / `DetermineIfNewDomesticMult` on every decode regardless of whether the active contest had any multiplier dimension. For ARRL-DIGI / CQ-WPX-DIGI / similar contests every `Doing*Mults` global is False so these lookups always returned False but produced confusing log lines like `[uWSJTX] Checking if grid FN is a multiplier`. Gate behind `DoingDomesticMults or DoingDXMults or DoingPrefixMults or DoingZoneMults`. Dupe handling unchanged.

---

### 4.147.05 (2026-05-12) — NY4I / N4AF

#### K4 Network Keep-Alive (`src/uRadioElecraftK4.pas`) — Issue #897, PR #899

- **PING/PONG keep-alive in network mode**: K4 servers (`k4remote.elecraft.com`, K4 in host mode) drop a client that sends nothing for 10 seconds. TR4W's K4 network mode uses AI5 — state changes pushed from radio to client — but the client itself sent nothing during operator idle periods. An operator who tuned once and then sat quietly for >10 s silently lost the connection.
- Fix: in network mode `Connect` sets `requiresPolling := True; pollingInterval := 1000`. `PollRadioState` branches on `serialPort` — serial sends `IF;FB;` (current behaviour, AI disabled), network sends `PING;`. `ProcessMessage` adds `'PO'` to its `AnsiIndexText` list with an explicit case 17 that logs the PONG response (rather than fall-through, so a future reader sees PONG is handled). PONG refreshes the inbound watchdog via the existing `UpdateLastValidResponse` at the top of `ProcessMessage`.

#### ADIF Export Bug Fixes (`src/uADIF.pas`, `src/trdos/postunit.pas`) — Issue #898, PR #899

- **`<SRX_STRING>` no longer prepends `59` for non-RST contests**: `ResolveSRXString` (added in PR #896) normalized `<SRX_STRING>` with an implied RST prefix so it would be symmetric with `<STX_STRING>` for state QSO parties. That assumption breaks for any contest whose exchange has no RST — ARRL Field Day, Winter Field Day, Sweepstakes (CW/SSB). FD export was emitting `<SRX_STRING:9>59 1D WCF` (bogus leading `59`). Fix: move `<SRX_STRING>` emission out of `uADIF.EmitADIFRecord` and into `PostUnit.EmitContestSpecificTailForExport` (the tail-emitter callback). Tail emitter decides shape: POTA → park-ref (existing branch unchanged); `ExchangeInformation.RST = True` → `ResolveSRXString` (state QPs / zone contests); `ExchangeInformation.RST = False` → `ExchString` as-is (FD, SS, Winter FD). `ResolveSRXString` promoted from private helper to public function in `uADIF`'s interface.
- **`<SRX>` / `<STX>` guard against unset-serial sentinels**: two "unset" sentinels were in use — `$FFFF` (65535, from `uADIF.InitContestExchangeForParse`) and `-1` (live-entry / binary-log paths). Prior guard was `<> $FFFF` only, dating from when these fields were `Word`. Fields are now signed `Integer`, so `-1` stays `-1`. For Field Day where SRX is unused and stays `-1`, `EmitADIFRecord` was producing `<SRX:5>000-1` (`IntToStr(-1) = '-1'` zero-padded to width 5). Fix: require value to be positive AND not the parse sentinel. Applied symmetrically to STX.

---

### 4.147.04 (2026-05-12) — NY4I / N4AF

#### ADIF Parser/Emitter Refactor (`src/uADIF.pas`, `src/MainUnit.pas`, `src/trdos/postunit.pas`) — Issue #887, PR #896

- **Extract ADIF code into `uADIF.pas`**: focused, dependency-light unit (deps: `SysUtils`, `StrUtils`, `Log4D`, `VC`, `utils_text`) with pure string-in / string-out entry points so the ADIF format logic can be exercised by unit tests without linking `MainUnit`.
- **Part 1 — field-list lexer**: `ParseADIFFieldsList` extracted with unit tests.
- **Part 2 — move `TADIF_Fields` enum and helpers** from `MainUnit`: `GetADIFBand`/`Mode`/`SubMode`, `ADIFDate`/`Time`, `GetContestByADIFName`, `IsValidGUID`, `InitContestExchangeForParse`.
- **Part 3 — field mapping + multi-record import**: `ApplyADIFFieldsToExchange`, `TADIFRecordTemps`, `ImportADIFFromString`.
- **Part 4a — export side + differential round-trip tests**: `EmitADIFField`, `EmitADIFHeader`, `EmitADIFRecord`, `ExportADIFToString`, `GetStateForContest`, `ResolveADIFModeSubmode`, `ResolveRoverCall`, `ResolveSRXString`, `FormatADIFFreq`, `PadInt`. 21 fixture tests + 6 differential round-trip tests.
- **Part 4b — refactor `PostUnit.ExportToADIF`**: reduces the function from ~600 lines to ~30 lines that builds an in-memory record array and hands it to `uADIF.ExportADIFToString` with a `TContestTailEmitter` callback for the contest-specific fields that require `MainUnit`/`trdos` globals (STX_STRING, CNTY, CQZ/ITUZ, STATION_CALLSIGN, MY_POTA_REF/SIG/SIG_INFO, ARRL_SECT, CLASS, GRIDSQUARE, IOTA, DOK, APP_TR4W_HQ).

#### Latent Bug Fixes Surfaced by ADIF Work

- **Stack-buffer overflow in `sWriteFileFromString`** (`src/utils/utils_file.pas`): the function copied its input into a fixed 256-byte stack buffer via `StrLCopy(buffer, ..., 255)` and then asked `WriteFile` to write `Length(sBuffer)` bytes from that buffer. Any input ≥ 256 chars caused `WriteFile` to read uninitialized stack data past the end of the local array. Latent for years because every legacy caller passed short fragments; the Part 4b refactor writes the whole ADIF document in one call and immediately tripped it. Fix: write the string contents directly with `WriteFile(hFile, PChar(sBuffer)^, Length(sBuffer), ...)` — no intermediate buffer, no truncation. Empty-string guard added to avoid dereferencing a nil PChar.
- **`ADIF_FIELD_NAMES` had `'CQ_Z'` instead of `'CQZ'`** (`src/uADIF.pas`): TR4W's own export emits `<CQZ:N>...` but the import-side lookup table used `'CQ_Z'`, so imported ADIF files silently never populated the CQ zone field for any QSO — silent data loss on import for every contest that uses CQ zones.
- **`ImportADIFFromString` left Mode = CW for parse-time-defaulted records** (`src/uADIF.pas`): `FillChar(rec, SizeOf(rec), 0)` zero-initialized the `ContestExchange` before parsing, which set `Mode := CW` (first enum value). Any imported QSO whose source ADIF lacked a `MODE` field silently became CW instead of being flagged. Fix: `InitContestExchangeForParse` helper sets `Mode := NoMode`, `ExtMode := eNoMode`, etc. explicitly.

#### ADIF Export Verifier — Test Infrastructure (`tr4w/test/logdump/`, `tr4w/test/python/`)

End-to-end test harness that cross-checks the `.ADI` produced by `File -> Export to ADIF` against the canonical binary log (`.TRW`).

- **`logdump.exe`** (`tr4w/test/logdump/logdump.dpr`): Delphi 7 console tool that reuses the canonical `ContestExchange` record from `VC.pas` and emits JSONL — no risk of layout drift between Pascal and a separate consumer. Applies the same `GoodLookingQSO` filter as `ExportToADIF`. Detects non-aligned `.TRW` files up front (`(fileSize - headerSize) mod recordSize` must be zero) and halts with a clear diagnostic before reading garbage. Matches the legacy `MainUnit.ReadLogFile` behaviour of treating a short trailing read as silent EOF.
- **`verify_adif_export.py`** (`tr4w/test/python/`): Python cross-checker. Runs `logdump.exe` to get canonical record values, parses the `.ADI` output, asserts per-record equivalence on `ContestExchange`-driven fields (CALL, BAND, MODE/SUBMODE, dates, RST, SRX/STX, FREQ, CONTEST_ID, APP_TR4W_ROVERCALL, OPERATOR, APP_TR4W_ID, NAME, RX_PWR, CHECK, TEN_TEN, QTH, STATE). Also runs a structural-cleanliness pass over the whole `.ADI` that catches non-printable bytes anywhere in the file — the check that would have caught the `sWriteFileFromString` overflow instantly, with byte offset and context window.
- **Phase 1 scope** deliberately excludes the contest-specific tail fields because they depend on `MainUnit`/`trdos` globals.

---

### 4.147.02 (2026-05-10) — NY4I / N4AF

#### State QSO Party Rover — Slash-in-Call (`src/MainUnit.pas`, `src/trdos/postunit.pas`, `src/trdos/logsubs2.pas`)

- **Rover call format (KG1S/MON)**: a state-QP rover call with a `/COUNTY` suffix is kept literally in the log (so Cabrillo and the on-screen log preserve it end-to-end); the county is pre-filled into the exchange at submit time.
- **Country lookup**: the slash-suffix is stripped before `ctyLocateCall` in import, live submit, and rescore paths so `/M` no longer mislabels a US rover as country=G.
- **ADIF round-trip**: export emits the bare call in `<CALL>` plus the full rover form in a TR4W-specific `<APP_TR4W_ROVERCALL>` field; import recognizes that field and restores the full form.
- **ADIF STATE**: contest→state map for 13 state QSO parties (CA/FL/MI/MN/MO/NC/OH/TX/WI/TN/CO/PA/IN); emits the contest's postal code when QTHString is a county, the 2-letter QTH otherwise, otherwise skipped. Replaces the prior MO-only special case.
- **ADIF CNTY**: emitted as `<CNTY:N>state,long-name` when `mo.DomList.FAltName` is populated for the worked county (CA, MO, OH, PA, WI, IL, TX, MI). FL/TN `_cty.dom` files lack `^Long` second fields, so CNTY is silently skipped for those.
- **County-line ops**: follow-up county records (multi-county Nfer Enter) are no longer flagged as dupes, do not emit the "is a dupe and will be logged with zero QSO points" banner / three-harmonic beep, and share the single transmitted serial number per CQ Magazine guidance for CQP. Implemented via `ceClearDupeSheet` honored at both `LogContact` and `tUpdateLog(actRescore)`.
- **ADIF SRX_STRING normalization**: `<SRX_STRING>` is normalized to include the implied RST (e.g. `599 HIL`) so it is symmetric with `STX_STRING` regardless of whether the operator typed the RST.

#### Multi-County / Multi-Park Nfer (`src/MainUnit.pas`) — Issues #885, #889

- **Single Enter = N QSOs**: one Enter press logs N QSOs for multi-county and multi-park entries.
- **Per-QSO SRX_STRING**: each follow-up record carries its own ADIF `<SRX_STRING>` (one ref per record), not the combined operator input.

#### ADIF Multiplier Repopulation (`src/MainUnit.pas`) — Issue #884

- **Import ADIF for state QPs**: after an import, multipliers (counties) are correctly repopulated for state QPs using the `RSTDomesticOrDXQTHExchange` style. Verified with CA QP and FL QP.

#### WinKeyer (`src/uWinKey.pas`)

- **WK3 hardware detection** — Issue #891: status field now reads `WK3 v31` for K1EL WinKeyer3. The binary `WK2 := version >= 20` check labeled anything ≥20 as "WK2"; now classified by K1EL firmware version (v<20 → WK1, v20-29 → WK2, v≥30 → WK3). Inline-asm `wsprintf` replaced with `Format`/`PChar`.
- **Port-open error fix**: `Winkeyer port COM5: xlk ,ÿñ"nS` garbage replaced with a readable Windows error message. Delphi 7 ABI mismatch — `SysErrorMessage(GetLastError)` returned its AnsiString via a hidden var-parameter (not eax), so the asm push'd random bytes into wsprintf. Now uses `SysUtils.Format`/`PChar`.

#### Networking

- **Active operator in network window** (`src/uNet.pas`, `src/VC.pas`, `src/MainUnit.pas`) — Issue #770: the network window shows the active operator name for each connected station.
- **uGetScores HTTPS** (`src/uGetScores.pas`) — Issue #26: raw WinSock2 POST replaced with `TIdHTTP` + TLS so secure score-site submissions work.
- **Connect-retry log filter** (`src/uNet.pas`): repeated retry messages are logged once per state change rather than once per retry.

#### Programmable Messages — Cmd Insert (`src/uMessagesList.pas`, `src/uEditMessage.pas`) — Issue #47

- **Double-click to insert at cursor**: in the message editor, double-clicking a command in the command list inserts the command text at the cursor position rather than replacing the field.

#### New Contest — Clean .TRW Overwrite (`src/uNewContest.pas`) — Issue #674

- **Delete .TRW on overwrite**: when creating a new contest that overwrites an existing one, the old `.TRW` file is deleted as part of the overwrite so stale log records do not bleed in.

#### Tests (`tr4w/test/unit/`)

- **utils_text unit tests**: tests for `StringIsAll*` and `StringWithFirstWordDeleted` added to `tr4w_unit_tests.dpr`.

#### Diagnostic Logging (`src/MainUnit.pas`)

- **`ctyLocateCallStripRover` trace**: ENTER/QP/suffix/EXIT lines at INFO so the country lookup behaviour for slashed calls is visible.
- **`actRescore` changed-record trace**: one INFO line per record when any of `CountryID`, `Prefix`, `DXQTH`, mult flags, `QSOPoints`, or `Dupe` changes during a rescore.

#### Known Follow-Ups

- **Issue #892** (next-station serial jumps by N after a multi-county / Nfer entry): TR4W conflates "log record count" with "next serial to transmit". Architectural fix needs a separate `NextSerialCounter`, out of scope for this release.

---

## 4.146.x — April 2026

### 4.146.14 (2026-04-17) — NY4I

#### POTA Exchange Parser — Free-Form with State/Section/Name Recognition (`src/trdos/logstuff.pas`, `src/trdos/logscp.pas`, `src/trdos/fcontest.pas`, `src/trdos/tree.pas`) — Issue #877

- **Free-form exchange**: POTA exchange is now always accepted — blocked saves are gone. Tokens are classified as US state/province (→ DomesticQTH), ARRL section, operator name (→ Name), or free-form notes (→ ExchString).
- **OperatorNameSet**: sorted list of ~1,300 operator names built from TRMASTER.DTA at contest load; binary search replaces the prior all-alpha character heuristic for name detection.
- **IsValidPOTAPark regex fix**: updated to require exactly a 2-letter prefix and 4–5 digit park number (e.g. `US-1234`, `K-0001`); rejects RST values and malformed refs.
- **LooksLikeAPOTAPark**: new helper in `tree.pas`; POTA added to `LooksLikeAGrid` exchange list so grid squares in POTA exchanges are recognised.

#### POTA ADIF Import/Export (`src/MainUnit.pas`, `src/trdos/postunit.pas`) — Issue #877

- **ADIF import**: new fields `SIG`, `SIG_INFO`, `POTA_REF`, `APP_N1MM_ID`, `APP_TR4W_ID` parsed on import. POTA import tries `POTA_REF` → `SIG_INFO` (when `SIG=POTA`) → `STATE` fallback.
- **ADIF export**: writes `MY_POTA_REF` alongside existing `MY_SIG`/`MY_SIG_INFO` for backward compatibility; conditionally writes `SIG`/`SIG_INFO`/`POTA_REF` only when QTHString is a valid park ref; writes `STATE` or `GRIDSQUARE` from ExchString when applicable; adds `APP_TR4W_ID` (QSO GUID) to all records.
- **IsValidGUID**: new function validates GUID format for APP_TR4W_ID/APP_N1MM_ID fields on import.

---

### 4.146.13 (2026-04-17) — NY4I

#### Yaesu FTX-1F/FTX-1R Radio Support (`src/trdos/logradio.pas`) — Issue #817

- **FTX-1F/FTX-1R serial CAT**: new polling procedure `pFTX1F` and parser `GetVFOInfoForYaesuFTX1` using the `rtYaesu4` protocol family. The FTX-1 IF response is 30 bytes (vs FTDX10's 28) due to a 5-byte P1 field, shifting all subsequent field positions. C4FM voice modes map to `Phone`/`eC4FM`. HamLib model 1051.

#### Log Version Guard (`src/MainUnit.pas`)

- **Newer-than-program log detection**: opening a log file whose version exceeds the program's `LOGVERSION` now shows a clear error dialog and halts cleanly, rather than offering a meaningless downgrade conversion.

---

### 4.146.12 (2026-04-16) — NY4I

#### Log Format v1.7 (`src/VC.pas`, `src/MainUnit.pas`, `src/TF.pas`, `src/trdos/logsubs2.pas`, `src/uEditQSO.pas`) — Issue #674, closes #768

- **QSO GUID field**: `ContestExchange` gains an `id` field (GUID string via `TF.GetGUID`) giving each QSO a unique identifier; `sReserved` adds expansion space and freezes the v1.6 layout as `ContestExchangev1_6`.
- **Log conversion**: `AskConvertLog` handles v1.5→v1.7 and v1.6→v1.7 with correct typed record reads and a prompt showing the source version. A read-only backup is created before any conversion begins.
- **UDP broadcast fix**: `uEditQSO` correctly sends delete-then-add when editing a QSO; `LogEditedContactToUDP` added to `logsubs2.pas`.

#### TR4WServer — Standalone Logging, Dependency Cleanup (`tr4wserver/src/tr4wserverUnit.pas`, `tr4wserver/tr4wserver.dpr`, `src/MainUnit.pas`)

- **Removed TF/MainUnit dependency**: TR4WServer no longer pulls in the full TR4W application via `TF → MainUnit`; replaced with a standalone `InitServerLogger` using Log4D directly.
- **Improved server logging**: received `ContestExchange` fields logged on each client message; bind/accept errors include the system error string.
- **BuildServer.ps1**: new PowerShell build script for TR4WServer, matching the `FullBuild.ps1` pattern.
- **Stale duplicate removed**: `tr4w/src/tr4wserverUnit.pas` caused the Delphi IDE to resolve the wrong unit via `.dof` SearchPath; removed to prevent build errors.
- **`{$DEFINE TR4WSERVER}` workaround removed**: the conditional guard in `MainUnit.pas` around `AskConvertLog` is no longer needed.

#### Windows Version Logging (`src/GetWinVersionInfo.pas`)

- **Windows 11 detection fix**: corrected `dwBuildNumber >= 22000` threshold; reads registry `DisplayVersion`/`UBR` so the debug log shows the full friendly string, e.g. `Windows 11 25H2 (Build 26200.5074)`.

#### Network Thread Observability (`src/uNet.pas`) — closes #768

- **Server address in log**: `TryConnectToNetwork` logs `host:port` on each connection attempt.
- **Thread exit confirmation**: `ConnectThread` logs its thread ID on exit, confirming cleanup and making thread lifecycle visible in the debug log.

---

### 4.146.11 (2026-04-14) — NY4I

#### CTY.DAT Auto-Update (`src/uCTYUpdate.pas`, `tr4w.dpr`, `src/uCFG.pas`, `src/MainUnit.pas`) — Issue #779

- **Background version check on startup**: TR4W fetches the country-files.com RSS feed on a background thread, extracts the latest `VER\d{8}` date from the first item description, and compares it to the installed file. A QuickDisplay hint appears when an update is available.
- **In-band version detection**: `GetInstalledCTYVersion` scans CTY.DAT line-by-line for the embedded `=VER\d{8}` marker so the comparison is always accurate against the actual installed file.
- **Alt+O download**: pressing Alt+O triggers an async download of the latest `cty.dat` directly to the program directory; the country table reloads automatically on completion without restarting.
- **Startup check toggle**: the version check can be disabled with `CTY UPDATE CHECK ON STARTUP = FALSE` in the config file.
- **Accelerator fix**: the Alt+O accelerator ID in all language `.RES` files was corrected from stale ID 10311 (`menu_alt_transfreq`) to 10603 (`menu_download_latest_cty_dat`).

---

### 4.146.10 (2026-04-14) — NY4I

#### WinKeyer — Trace Logging (`src/uWinKey.pas`, `src/trdos/LogCW.pas`) — Issue #871

- **Per-character trace logging**: added trace-level log lines to `wkSend`, `wkSendAdminCommand`, `wkSendByte`, `wkSendTwoBytes`, `wkAddCharToHostBuffer`, `wkAddCWMessageToInternalBuffer`, and `wkSendNextByteFromHostBuffer`. Each entry shows the printable character, decimal ordinal, and hex value to help pinpoint the source of an extra space in sent CW.

#### Band Map — Alt-D Residue Fix (`src/uBandmap.pas`) — Issue #872

- **Stale callsign bytes on double-click**: with QSY INACTIVE RADIO enabled, `DupeInfoCall` was assigned without zeroing the buffer first. `wsprintf` then read stale bytes from a previously longer callsign (e.g. DF9II displayed as DF9IIA3CNO). Fixed by calling `tClearDupeInfoCall` + `ClearAltD` before assignment, matching the established pattern in `uSpots.pas`.

---

### 4.146.7 / 4.146.8 (2026-04-13) — NY4I

#### Band Map Flicker (`src/uBandmap.pas`, `src/trdos/logsubs2.pas`, `src/trdos/logwind.pas`) — Issue #688

- **Coalesced refresh timer**: rapid spot arrivals and VFO changes now coalesce into a single `DisplayBandMap` call via a 250 ms `BandMapNeedsRefresh` flag instead of redrawing on every event.
- **WS_EX_COMPOSITED**: applied to the band map dialog so all children paint through DWM's back buffer, eliminating the top-to-bottom repaint sweep.
- **ValidateRect + RDW_NOERASE**: cancels the pending erase flash after `WM_SETREDRAW(True)` before owner-draw items fill their own backgrounds.
- **Spot deletion**: `DeleteSpotFromBandmap` now calls `DisplayBandMap` immediately after removing a spot; previously the deleted item stayed visible until the next spot arrival triggered a refresh.

#### Radio — K4 Serial Rate, K3 Shutdown, Icom VFO B (`src/uRadioPolling.pas`, `src/uRadioElecraftK4.pas`, `src/trdos/logsubs2.pas`, `src/uRadioIcomBase.pas`)

- **K4 serial poll rate**: `pollingInterval` now reads from `FreqPollRate` (`FREQUENCY POLL RATE` config, default 10 ms) instead of being hardcoded at 1000 ms — VFO update responsiveness now matches the K3.
- **K3/K4 clean shutdown**: `pKenwood2`/`pKenwoodNew` polling threads now check `PollingStopRequested` at the outer loop and inner byte-wait loop, exiting in ~20 ms on quit instead of timing out after 3000 ms.
- **Icom VFO B mode write**: replaced the old `$07 $01` / `$06` / `$07 $00` sequence with the `$26 $01` extended command on radios that support `FSupportsExtendedVFOBCommands` (e.g. IC-7760), matching the serial path in `logradio.pas`.

#### Cluster — False Split Fix (`src/uTelnet.pas`)

- **False split on UP substring**: tightened the `UP <n>` parser so it only fires when a space precedes `U` and a digit immediately follows `UP `, preventing spot comments like "Pup Emma" from being misread as a split frequency.

---

### 4.146.6 (2026-04-12) — NY4I

#### Column Width Fix on Startup (`src/MainUnit.pas`, `src/uCommctrl.pas`, `src/VC.pas`, `tr4w/tr4w.dpr`) — Issue #866

- **QTH/exchange columns too narrow on startup**: `EnsureListViewColumnVisible` was using `LVSCW_AUTOSIZE_USEHEADER`, which sizes to the header text width only (e.g. "QTH" = 3 chars), ignoring data. Changed to `LVSCW_AUTOSIZE` so columns fit their widest data value.
- **User-adjusted column widths**: added `ColumnAutoSize` flag and `ColumnWidthOverride` array to persist user-adjusted widths across sessions.

#### HamLib Direct Improvements (`src/uRadioHamLibDirect.pas`, `src/uHamLibDirect.pas`, `src/uRadioPolling.pas`, `src/uCAT.pas`, `src/uCFG.pas`)

- **WSJT-X minimal poll set**: adopted the 6-command poll cycle WSJT-X uses (VFO A freq/mode, PTT, split, VFO B) with no RIT/XIT in the fast heartbeat. RIT/XIT moved to a 5-second slow poll (`SendRITXITPoll`), eliminating `$07 $D0` front-panel menu interference on IC-7610/7760.
- **Async transceive callbacks**: registered via `rig_set_trn(RIG_TRN_RIG)` for fast front-panel response; heartbeat polling remains primary for serial backends.
- **Accurate RIT/XIT on/off state**: uses `rig_get_func(RIG_FUNC_RIT/XIT)` separately from offset values; fixes false "RIT active" display when IC-7610 stores a non-zero offset with RIT disabled.
- **HamLib trace logging**: `HAMLIB TRACE = TRUE` in config redirects HamLib internal debug to `hamlib_trace.log`.
- **HamLib warning in CAT dialog**: warns when HamLib is selected for a radio with native TR4W support, explaining the RIT/XIT limitation.

#### Added **KX3 support**: added KX3 between K3 and K4 (`logradio.pas`, `VC.pas`) — Kenwood protocol, 38400 baud, HamLib ID 2045.

---

### 4.146.5 (2026-04-11) — NY4I

#### POTA — Parks on the Air Full Feature Set (`src/trdos/fcontest.pas`, `src/trdos/logstuff.pas`, `src/MainUnit.pas`, `src/trdos/logsubs2.pas`) — Issue #864

- **Park name lookup**: downloads park name from the POTA API on exchange entry; name is displayed alongside the park reference in the QSO window.
- **Exchange normalization**: park references are normalized to canonical form (e.g. `K-1234`) before logging and export.
- **ADIF export**: normalized park reference written to `SRX_STRING` field.
- **QTH/RST fix**: QTH field was incorrectly showing RST value; now correctly populated from exchange.
- **Exchange acceptance fix**: exchange was not being accepted under certain conditions; also moved POTA menu to the Tools menu.
- **2fer/3fer/Nfer auto-log**: multiple park references can be entered in a single exchange; TR4W auto-logs one QSO per park.
- **Nfer label fix**: QuickDisplay now shows "3fer", "4fer" etc. dynamically based on actual park count — was always "2fer".
- **2nd operator repeat (Ctrl+T)**: new Commands menu item pre-fills the exchange with the last logged park references so a second operator can work the same activation without re-typing parks. Ctrl+T accelerator added to the resource table.
- **Stealth menu**: POTA menu items are hidden entirely (not just grayed) when the active contest is not POTA.

#### Radio — RIT and SO2R Fixes (`src/trdos/logradio.pas`, `src/uFlexRadio6000.pas`)

- **SO2R RIT routing**: `RITBumpUp`/`RITBumpDown` always routed to `Radio1.tNetObject` regardless of which radio was active; now correctly routes to the active radio.
- **FlexRadio RIT accumulation**: RIT offset was stuck after the first bump because Flex does not reliably echo `rit_freq` back; local offset now updated optimistically before sending the CAT command.

#### Miscellaneous

- **SaveLogFileToFloppy**: removed bogus `lstrcat` call, replaced inline assembly with clean Delphi.

---

### 4.146.4 (2026-04-09) — NY4I

#### Band Map — CTRL-END Focus Fix (`src/uBandmap.pas`, `src/MainUnit.pas`, `src/uMenu.pas`) — Issue #861

- **Fixed CTRL-END not moving cursor to band map on the second press.** Root cause: when the band map dialog is re-activated after losing focus, Win32's `DefDlgProc` fires a nested `SetFocus(BandMapListBox)` synchronously *inside* the outer `SetFocus` call from the CTRL-END handler. The outer `SetFocus` then sends `WM_KILLFOCUS` to the now-focused listbox, triggering `LBN_KILLFOCUS` → `KillFocus()` → `SetFocus(wh[mweCall])`, leaving focus on the call window. Fixed with a `BandMapSettingFocus` flag that causes `KillFocus` to exit early while CTRL-END is directing focus to the band map.
- **Restored Ctrl+End shortcut to move cursor to band map.** The `RC_CURSORINBM_HK` hotkey and its `menu_ctrl_cursorinbandmap` menu entry had been commented out since at least the initial 2014 commit with no documented reason. Re-enabled both. `T_MENU_ARRAY_SIZE` bumped from 175 to 176 to match.

#### POTA — Default CW Memories (`src/trdos/fcontest.pas`)

- Added default F1 (`CQ POTA \ \`) and F2 (`CQ POTA CQ POTA \ \ FD`) CW memories and a default QSL message (`73 \ EE`) for the POTA contest type.

---

### 4.146.3 (2026-04-08) — N4AF

#### Michigan QSO Party — DC Added as Multiplier (`target/dom/michigan.dom`, `target/dom/dc.dom`, `target/dom/s51.dom`) — Issue #862

- **Added District of Columbia (DC) as a multiplier for Michigan stations** in the Michigan QSO Party, effective for the April 18, 2026 event. `michigan.dom` updated to reference `S51.DOM`; `dc.dom` and `s51.dom` added to the installer.

#### YCCC SO2R — CW Speed (`src/trdos/LogCW.pas`)

- Disabled `YCCCSetSpeed` call in the CW speed change handler to prevent speed commands from being sent to the YCCC SO2R box during keyer operation.

---

### 4.146.2 (2026-04-07) — NY4I

#### YCCC SO2R Box — OTRSP RX Control and Overlapped I/O (`src/uYCCCSO2R.pas`, `src/trdos/logsubs2.pas`, `src/uProcessCommand.pas`) — Issue #61

- **Rewrote serial I/O to use overlapped (`FILE_FLAG_OVERLAPPED`) mode** so `WriteFile` never blocks the main UI thread. A dedicated write thread drains the command queue via `WaitForMultipleObjects`.
- **Added `YCCCSetStereo()` and `YCCCSetRxMode()`** for independent RX antenna control per the OTRSP protocol.
- **Hooked `ToggleStereoPin`** to call `YCCCSetStereo` for stereo/mono RX switching.
- **Added `OTRSPCommand` procedure** in `logsubs2.pas` handling the `OTRSP=RX1`, `RX2`, `RXA`, `RXI`, and `STEREO` function key messages.
- **Registered `OTRSP` command** and five display-only help entries in `uProcessCommand.pas` commands list.

---

### 4.146.1 (2026-04-06) — NY4I

#### FlexRadio 6000 — Split, Alert Color, and UI Fixes (`uFlexRadio6000.pas`, `uNetRadioBase.pas`, `uRadioPolling.pas`, `MainUnit.pas`, `VC.pas`, `uCFG.pas`, `uOption.pas`, `logradio.pas`, `tr4w.dpr`) — Issue #855

- **Fixed split indicator not clearing when SmartSDR closes slice 1.** Root cause: `in_use=0` push for slice 1 was not handled. Now clears split state and zeros VFO B frequency/band when slice 1 is deallocated.
- **Fixed VFO B showing VFO A's frequency when split is disabled.** When split was enabled externally from SmartSDR (`slice 0 tx=0` push), `FSlice0TX` was set to False. On subsequent split disable (`slice 1 tx=0`), only `FSlice1TX` was updated — leaving `FSlice0TX` stale and routing the `transmit freq=` push to VFO B. Fixed: when slice 1 loses TX, `FSlice0TX` is forced True (TX must be returning to slice 0).
- **Fixed VFO B frequency not preserved across split enable/disable.** `SetFrequency` for VFO B now always updates the internal VFO object first; if slice 1 doesn't exist yet, it exits early without sending. `Split(True)` applies the stored VFO B frequency when creating the new slice.
- **Added alert color when radio is disconnected or not operational.** The frequency and radio name windows change to the alert color when the radio is disconnected or when TCP is connected but no slices exist (SmartSDR running but no RX slice). `IsOperational` virtual property on `TNetRadioBase` allows `TFlexRadio6000` to distinguish these states. `RadioDisconnected` flag on `RadioObject` is set/cleared by the polling thread on state transitions only, avoiding redundant repaints.
- **Added ALERT COLOR to the colors configuration dialog** (`uOption.pas`, `uCFG.pas`, `VC.pas`). Defaults to red. Configurable via `ALERT COLOR = <color name>` in the `.cfg` file.
- **Fixed `-` key leaving a `-` in the call window after toggling split.** The `-` handler in `CallWindowKeyDownProc` fires on `WM_CHAR`. After the handler clears the call window, the same `WM_CHAR` event delivered the `-` to `KeyboardCallsignChar` which re-inserted it. Fixed with a `CallWindowCharConsumed` flag that causes `tr4w.dpr` to skip `KeyboardCallsignChar` for that message.
- **Fixed split warning (QuickDisplay) showing/hiding based on stale polling value.** `CallWindowChange` fired before `CurrentStatus.Split` was updated by the polling thread, causing the split warning to appear when turning split off and not appear when turning split on. Moved split warning display to `DisplayCurrentStatus` (`uRadioPolling.pas`), driven by confirmed state transitions (`PreviousStatus.Split` → `CurrentStatus.Split`). Removed the racy QD calls from `CallWindowChange`.

---

## 4.145.x — March 2026

### 4.145.5 (2026-03-22) — NY4I

#### Icom Network — VFO A/B Independent Display (`uRadioIcomBase.pas`, `uRadioPolling.pas`, `uNetRadioBase.pas`) — Issue #849

- **Fixed both VFOs showing wrong mode (DATA when plain USB/LSB was set).** Root cause: the `$26` (VFO B mode-only) response handler was reading `data[4]` (the filter byte, FIL1 = `$01`) as the data-mode flag instead of `data[3]` (the actual data-mode byte). The IC-7760 `$26` frame layout is `subCmd + mode + dataMode + filter`, not `subCmd + mode + filter + dataMode`. A filter value of FIL1 (`$01`) was being treated as "data mode D1 active", causing every mode on VFO B to display as DATA.
- **Fixed inactive VFO always queried as VFO B.** The `$01` (mode push) and `$04` (mode query) handlers always called `QueryVFOBMode` for the inactive VFO. When VFO B is the active/main VFO, the *inactive* VFO is A — the handler now picks `QueryVFOAMode` or `QueryVFOBMode` based on `FActiveVFO`.
- **Fixed `dataMode` field never updated in `$26` handler.** Handler set `vfo.Mode` but left `vfo.dataMode` stale, causing data-mode state to diverge from display mode. Now both fields are always updated together.
- **Added `FSupportsActiveVFOQuery` flag** to gate all `$07 $D2` (Main/Sub band selection) logic. Set `True` for IC-7600, IC-7610, IC-7760, IC-7850 (confirmed Main/Sub support); left `False` for IC-7300, IC-7300MK2, IC-705, IC-905, IC-7100 (VFO A/B only — no `$07 $D2`). IC-9700 deferred pending firmware polling workaround (issue #850).
- **`QueryVFOAMode` / `QueryVFOBMode` / `QueryActiveVFO`** virtual stubs added to `TNetRadioBase` (`uNetRadioBase.pas`) so the polling thread can call them without a concrete type reference.
- **Startup query order** in `uRadioPolling.pas`: `QueryActiveVFO` is now called first so `FActiveVFO` is known before VFO freq/mode queries begin.

#### Bug Fix — Obsolete HAMLIB Config Commands No Longer Show Blocking Dialog (`src/trdos/LogCfg.pas`)

Users who had `HAMLIB RIGCTLD PORT`, `HAMLIB RIGCTLD IP ADDRESS`, or `HAMLIB RIGCTLD RUN AT STARTUP` in their `.cfg` file (left over from when those parameters existed) were shown a blocking warning dialog at startup after those commands were removed in 4.145.4. These three commands are now silently ignored with a `WARN`-level log entry instead of a dialog.

---

### 4.145.4 (2026-03-21) — NY4I

#### Icom Network — Initial Frequency Display (`uRadioPolling.pas`, `uRadioIcomBase.pas`, `uIcomNetworkTransport.pas`, `uIcomNetworkTypes.pas`)

- Fixed frequency/mode display staying blank after connect. Root cause: the `OnInitialPollSeeding` WM_TIMER callback was registered on a thread that never pumps a Win32 message queue (the polling thread uses `Sleep()`), so it never fired. Replaced with direct queries (`QueryVFOAFrequency`, `QueryVFOBFrequency`, `QueryMode`, `PollRadioState`) issued by the polling thread the moment `IsConnected` first becomes true. The timer mechanism (`ICOM_TIMER_INITIAL_POLL`, `OnInitialPollSeeding`, `FOnInitialPoll`/`OnInitialPoll`) has been removed entirely.
- Frequency display is now blanked when the radio disconnects, so stale data is never shown.

#### HamLib — Remove Obsolete rigctld Configuration (`uCFG.pas`, `VC.pas`, `cfgdef.pas`, `tr4w.dpr`) — Issue #846

- Deleted `uRadioHamLib.pas` (the old rigctld-based `THamLib` class). All HamLib radio control now goes through `uRadioHamLibDirect.pas` (`THamLibDirect`) which links directly to `libhamlib-4.dll`. The file was already unreferenced — no factory, no polling thread, no `uses` clause pointed to it.
- Removed four obsolete config parameters: `HAMLIB PATH`, `HAMLIB RIGCTLD PORT`, `HAMLIB RIGCTLD IP ADDRESS`, `HAMLIB RIGCTLD RUN AT STARTUP`, along with their backing variables (`TR4W_HAMLIBPATH`, `TR4W_HAMLIBPORT`, `TR4W_HAMLIBIPADDRESS`, `TR4W_HAMLIBRUNRIGCTLD`) and defaults. `HAMLIB DEBUG` is retained as it applies to the DLL-based path.

---

### 4.145.3 (2026-03-19) — NY4I

#### Icom Network — CI-V Send Queue (`uRadioIcomBase.pas`)

- Introduced `TCIVSendThread` to serialize all outbound CI-V commands through a single thread with a 25 ms minimum inter-command delay. Prevents poll bursts and user actions from flooding the radio's CI-V input buffer (dropped commands, response corruption under load).
- Urgent queue (PTT, CW stop) is drained before normal queue entries.
- Normal queue depth capped at 50 entries as a safety backstop.

#### Icom Network — Dead-Radio Detection (`uIcomNetworkTransport.pas`, `uIcomNetworkTypes.pas`)

- Track timestamp of last inbound ping from the radio (`FLastPingReceived`).
- If fully connected and no ping received for 15 seconds, log a warning and disconnect; the polling thread then attempts to reconnect. This is the only reliable signal that a WiFi/network link has gone away (UDP is connectionless).

#### Bug Fixes

- **CW stop command for Icom network** — Was sending `$17 $01`; corrected to `$17 $FF` (closes issue on CWByCAT-ESC-fix branch). Updated in `uRadioIcomBase.pas` and all three Icom protocol docs.
- **GridFields multiplier tracking** (`uMults.pas`, `logdupe.pas`, `logstuff.pas`) — `IsDmMult` now accepts a `DomMultType` parameter. For GridFields contests the comparison truncates the query to the 2-char field prefix and prefix-matches against stored 4-char grid keys, so any grid in the same field is correctly recognized as already worked. Full 4-char key retained in storage for Cabrillo export.
- **WSJT-X band/freq logging** (`uWSJTX.pas`, `MainUnit.pas`, `VC.pas`) — Use band and frequency from the WSJT-X ADIF record when TR4W has no radio connected; fall back to radio frequency only when WSJT-X omits them (closes issue #822). `GENERALQSO` now uses grid square from any ADIF source (WSJT-X does not always include `PROGRAMID`). `ExchString` falls back to `QTHString` when ADIF leaves it empty. MO QSO Party: fixed `ciMM` multi-mode flag.
- **Missouri QSO Party dom files** — `missouri.dom` and `missouri_cty.dom` were on disk but excluded by a `.gitignore` rule for `tr4w/target/`; fixed rule so `dom/` negation takes effect.

#### Repository / Build

- Added missing `arizona.dom`, `arizona_cty.dom`, and `brazil.dom` to `target/dom/` (were present in installer but not in git; exposed by prior `.gitignore` fix for `target/dom`).
- Added `PerlRegEx.pas`, `pcre.pas`, and precompiled `pcre/*.obj` files to `include/` so the build is fully self-contained.
- Moved `RadioFactoryTester.dpr` and compile scripts into `tr4w/test/` alongside the unit-test sources.
- Suppressed `.claude/` dirs and `*.pcap`/`*.pcapng` captures from git status noise.

---

### 4.145.2 (2026-03-16) — IcomNetwork branch — NY4I

#### Icom Network Radio Control (Ethernet / WiFi)

Full CI-V over Ethernet/WiFi support for Icom radios using the Icom Remote Utility protocol. This replaces the previous HamLib/rigctld approach for network-connected Icom radios with a native Delphi implementation that matches the wfview reference.

**Supported radios:** IC-705, IC-7100, IC-7300, IC-7300 MK2, IC-7600, IC-7610, IC-7760, IC-7850, IC-905, IC-9700

**Protocol implementation (`uIcomNetworkTransport.pas`):**
- 7-state machine: Disconnected → WaitingForHere → WaitingForReady → WaitingForLogin → Authenticated → StreamRequested → Connected
- Authenticated session management with login retry on stale sessions
- TX buffer + retransmit response (responds to radio's retransmit requests)
- Idle keepalive on control socket every 100 ms (matches wfview)
- Local IP auto-detection via WinSock UDP connect + getsockname
- Auth failure detection with immediate feedback (red "AUTH FAILED" on radio status line, beep)
- Shutdown hang fix: `SafeFreeSocket` runs Indy `.Free` on background thread with 500 ms timeout to avoid Indy destructor deadlock

**CI-V state management (`uRadioIcomBase.pas`):**
- Startup query sequence after `$19` response: frequency, mode, TX status, RIT, XIT, split, VFO B
- Transceive push handling: `$00` (VFO A freq), `$01` (mode), `$1A $06` (data mode queried after mode push)
- Polling only for states the radio does not push: RIT/XIT (`$21`), split (`$0F`), TX status (`$1C $00`) — 1 s interval
- CW speed encode/decode: 6–48 WPM ↔ 0–255 linear ↔ 2-byte BCD
- CW watchdog: 2 s timeout triggers CivOpen re-handshake

**IC-7760 specifics (`uRadioIcom7760.pas`):**
- CI-V address `$B2`, controller address `$E1`
- VFO B via extended `$25`/`$26` commands with sub-command byte `$01`
- Shared RIT/XIT offset; `$21 $01`/`$21 $02` sub-commands for RIT/XIT on/off

**SO2R fixes:**
- Per-instance timer dispatch via `GWL_USERDATA` (replaced dangerous `GTransportInstance` global)
- Radio label (`"Rig 1 IC-7760"`) in all transport log messages

#### Bug Fixes

- **IC-705 BandUp skips 4m band** — IC-705 has no 70 MHz band; sending that frequency causes the radio to reject it and revert to 6m. `TIcom705Radio.ToggleBand` now cycles 6m → 2m directly.
- **Radio/CAT dialog (ID 66) — HamLib checkbox hidden** — When TCP/IP + Icom is selected, USERNAME/PASSWORD fields were dynamically inserted over the "Use HamLib" checkbox, making it impossible to disable HamLib. Fix: expand the CAT group box height and shift the HamLib checkbox, CW/PTT group box, and all controls below down 56 px at `WM_INITDIALOG`.
- **Data mode flicker** — Polling `$04` (mode) every second was overwriting the DIGI sub-mode state. Fix: mode arrives via `$01` transceive push only; `$1A $06` is queried after each `$01` push.
- **Log4D level inheritance** — Removed explicit `logger.Level := All` from all 12 Icom units; debug level now flows from root logger via `UpdateDebugLogLevel` in `uCFG.pas`.

#### New Units & Tests

- `uIcomCIV.pas` — BCD encode/decode helpers for CI-V frequency/value conversion
- `uRadioBand.pas` — `TRadioBand` enumeration and band-edge frequency constants
- `uRadioIcom7100.pas` — IC-7100 implementation (CI-V address `$88`)
- `test/unit/uTestIcomCIV.pas` — 32 CI-V BCD unit tests
- `test/unit/uTestRadioBand.pas` — band/frequency mapping tests
- `test/unit/uTR4WTestFramework.pas` — lightweight DUnit-compatible test framework

#### Documentation

- `docs/ICOM_NETWORK_PROTOCOL_GUIDE.md` — Icom remote utility protocol internals
- `docs/ICOM_NEW_RADIO_IMPLEMENTATION.md` — how to add a new Icom network radio
- `docs/tr4w-migration-strategy.md` — phased Delphi 7 → Delphi 12 migration plan with testing strategy and dialog migration tracks

---

### 4.145.1 (2026-03-04)
- **UI:** Main window rounded corners (issue #834) — N4AF

### Contest Support
- **Colorado QSO Party** rules and scoring (issue #831) — N4AF
- **Indiana QSO Party (INQP)** support (issue #832) — N4AF

### Build & Installer
- **Fix missing `libgcc_s_dw2-1.dll` runtime error** on clean Windows installs — NY4I  
  HamLib 4.7.0 was built with MinGW DWARF-2 exception handling but the installer shipped the SJLJ variant from an older HamLib version. Replaced `libgcc_s_sjlj-1.dll` with `libgcc_s_dw2-1.dll` from official HamLib 4.7.0 w32 release.
- **Add NSIS installer script** with HamLib DLLs included — NY4I

### Bug Fixes (issues #827, #828, #830)
- Various fixes merged by N4AF

---

## Radio Factory & Icom Support — January–February 2026

This was a major development effort (primarily NY4I) introducing a modern factory pattern for radio control, Icom CI-V support, HamLib Direct DLL integration, and comprehensive reconnection logic.

### Radio Factory Pattern (PR #827, December 2025 – February 2026)

**Architecture — Factory Pattern for Radio Creation**
- New `uRadioFactory.pas` — centralized factory class for creating radio instances by model type
- New `uRadioManager.pas` — manager class for multiple simultaneous radio instances (SO2R / multi-op)
- New `TestRadioFactory.pas` — test/demo program
- Support for Elecraft K4 (network and serial), Icom (CI-V), HamLib Generic, and HamLib Direct
- Documentation: `NETWORK_RADIO_FACTORY_ANALYSIS.md`, `RADIO_FACTORY_README.md`

**Icom Radio Support — IC-7300, IC-7610, IC-9700 (2026-01-05 through 2026-01-08)**
- New `TIcomRadioBase` with full CI-V protocol implementation
- Radio-specific classes for IC-7300, IC-7610, and IC-9700 with correct CI-V addresses
- Icom radios enabled in factory pattern for both network and serial connections
- **IC-9700 startup optimization:** reduced frequency display delay from 17 seconds to ~1.6 seconds (38400 baud) or essentially immediate (115200 baud) by sending an immediate poll on connection
- **Serial reconnection after power cycle:** keeps serial port open during reconnection, polls during disconnected state to wake Icom radios. IC-9700 reconnects ~16 seconds after power cycle

**HamLib Direct DLL Integration (2025-12-29 through 2026-02-23)**
- New `uHamLibDirect.pas` — complete HamLib 4.x DLL wrapper with direct `GetProcAddress` calls
- New `uRadioHamLibDirect.pas` — `THamLibDirect` radio class using direct DLL communication
- Replaces rigctld-based HamLib approach for better performance and reliability
- Supports 200+ radio models via direct DLL without requiring rigctld daemon
- HamLib version logged at startup
- **HamLib updated from 4.6.5 to 4.7.0** (32-bit DLLs for Delphi 7 compatibility)

**Serial Port Support for K4 via Factory (2026-01-05)**
- New `uSerialPort.pas` — Win32 serial port wrapper (`CreateFile`/`ReadFile`/`WriteFile`)
- Configurable baud rate, data bits, parity, stop bits; non-blocking 10ms timeouts
- `TNetRadioBase` extended with dual-mode (serial + network) support
- K4 serial connections now use the same modern code path as network connections

**Radio Class Refactoring (2026-01-05)**
- Eliminated K4-suffixed methods (`SetModeK4` → `SetMode`) by adding default VFO parameters to base class
- New `uRadioInterfaces.pas` with interface definitions (`IRadioBasic`, `IRadioFrequency`, `IRadioMode`, `IRadioDualVFO`, etc.) for future capability-based architecture
- Fixed `EAbstractError` crashes when connecting K4 via native TCP

**Crash Fix & Automatic Reconnection (2025-12-29 through 2026-02-23)**
- Prevent crash when radio disconnects by removing blocking locks from I/O operations
- Exponential backoff reconnection (1s initial → 30s max, 2x multiplier)
- Connection state tracking (`wasConnected`, `consecutiveFailures`)
- Exception handling for `EIdNotConnected`, `EIdConnClosedGracefully`, `EIdConnectTimeout`, `EIdSocketError`
- Threads persist through failures, auto-reconnect when radio/logger returns
- **Reset Radio Ports fix:** clean thread teardown and K4 reconnect state — serial disconnect now terminates reading thread before `Free`, releasing COM port

### External Logger Factory (2025-12-29)
- New `uExternalLoggerFactory.pas` — factory class for logger creation (DXKeeper, ACLog, HRD)
- New `uExternalLoggerManager.pas` — manages multiple logger instances with `ConnectAll`, `LogQSOToAll`, `DeleteQSOFromAll`
- Same reconnection logic applied to external loggers for consistency

### Repository Cleanup (February 2026)
- Moved documentation to `docs/` folder
- Removed tracked `.dcu` build artifacts from `bin/` and `res/bin/`
- Updated `.gitignore` for build logs, rotated log files, and build output
- Added missing `uDXLabPathfinder.pas` source file (was causing build failures)
- Removed duplicate HamLib DLLs from `lib/hamlib` (already tracked in `target/`)
- Untracked `tr4wserver.dsk`
- Updated `CLAUDE.md` project documentation

---

## 4.141.x — January–October 2025

### 4.141.1 (2025-02-04)
- Added `uSuperCheckPartial` source to the project (PR #812) — NY4I

### 4.141.0 (2025-01-03)
- Master release — N4AF

### Contest Online Scoreboard (COSB)
- **Fix COSB integration** — local `tr4w.ini` configuration per COSB docs (issue #825) — N4AF
- **Online scoreboard** support (issue #823) — N4AF

### Radio Info Fix (2025-03-11)
- Fixed `EntryWindow` handle in RadioInfo UDP message — was not set to a number, causing downstream issues for external programs (PR #815) — NY4I

### Bug Fixes
- **Ensure at least one space after MyCall** for consistent output formatting (issue #813, PR #814) — Vojtěch Šádek
- Radio polling improvements (issue #815) — N4AF

---

## 4.140.x — December 2024

### 4.140.7 (2024-12-30)
- Bug fixes (issue #811) — N4AF

### 4.140.6 (2024-12-26)
- Bug fix (issue #809) — N4AF

### 4.140.5 (2024-12-23)
- Fixes (minus issue #800) — N4AF

### 4.140.1 (2024-12-21)
- **9A DX** contest support (issue #805) — N4AF

### 4.140.0 (2024-12-04)
- December build — N4AF

### Changes
- **Added IC-7760** radio support, based on IC-7610 (PR #809) — NY4I
- **Changed DI mode to DG** for Winter Field Day — WFD team changed their parser to conform to standard Cabrillo mode for digital contacts (PR #811) — NY4I
- **Fixed CW speed** following Kenwoods and Elecraft (PR #804) — NY4I
- **Added IC-7760 code** and RegEx maintenance — moved code into includes to ensure TPerlRegEx compiles with same version as pcre library (PR #796) — NY4I

---

## 4.139.x — November 2024

### 4.139.1 (2024-11-25)
- **Removed autofill of zones via `cty.dat`** — N4AF
- QSY now properly deletes call + exchange windows (issue #795) — N4AF
- Entered frequency fails to clear on QSY — fix — N4AF

---

## 4.138.x — October–November 2024

### 4.138.5 (2024-11-01)
- New `trmaster` and `cty.dat` data files — N4AF

### 4.138.4 (2024-10-31)
- Fixes for issues #786, #787, #788 — N4AF

### Contest Support
- **WAG IE** (issue #785) — N4AF

---

## 4.137.x — August 2024

### 4.137.2 (2024-08-29)
- Updated `uSuperCheckPartialFileUpload.dcu` compiled with new Indy version (PR #782) — NY4I
- Added Indy10 library — NY4I

### 4.137.1 (2024-08-15)
- **Arizona QSO Party** Cabrillo name update — N4AF

### 4.137 (2024-08-11)
- August 2024 release — N4AF

---

## 4.136.x — June–August 2024

### 4.136.3 (2024-08-06)
- Fix for issue #458 — N4AF

### 4.136.2 (2024-07-23)
- **LABRE-DX** contest support — N4AF
- **Arizona QSO Party** updates — N4AF

### 4.136.1 (2024-07-23)
- **LABRE** contest support — N4AF

### 4.136.0 (2024-06-05)
- June release — N4AF

---

## 4.135.x — April–May 2024

### 4.135.4 (2024-05-16)
- Fix for issue #765 — N4AF
- **Fix ADIF SUBMODE** — `SUBMODE` could incorrectly be set where not applicable due to stale temporary strings in `PostUnit` `ExportADIF` (PR #764) — NY4I
- `uSpots.pas` update (PR #765) — NY4I

### 4.135.3 (2024-05-10)
- ADIF submode fix (issue #763) — N4AF

### 4.135.2 (2024-05-05)
- Update `IN7QPNE_CTY` — N4AF

### 4.135.1 (2024-05-02–03)
- Fix for issue #762 — N4AF

### 4.134.2 (2024-04-29)
- Fix for issue #761 — N4AF
- **Updates for FQP and other QSO Parties** — DX multipliers for FQP, added Cabrillo names where different from string name, fixed `PostScore` bug (PR #761) — NY4I

---

## 4.133.x — April 2024

### 4.133.2 (2024-04-09)
- Fix for issue #757 — N4AF

### 4.133.1 (2024-04-07)
- **SO2R display** fix (issue #754) — N4AF

---

## 4.132.x — March–April 2024

### 4.132.4 (2024-04-03)
- New `trmaster` + `cty.dat` — N4AF

### 4.132.3 (2024-04-03)
- Fix for issue #753 — N4AF
- **Properly filled out `ismultiplier` fields** — were previously set to 0 (PR #753) — NY4I

### 4.132.2 (2024-03-30)
- Fix for issue #746 — N4AF

### 4.132.1 (2024-03-13)
- **Allow two-letter POTA codes** (issue #744) — N4AF
- Updated RegEx to support two-letter park codes (PR #744) — NY4I

---

## 4.131.x — January–March 2024

### 4.131.13 (2024-03-06)
- Fix for issue #742 — N4AF
- **Fixed Reset Ports** for networked K4 — also other items (PR #742) — NY4I

### 4.131.11 (2024-02-26)
- **Implemented commands to delete a contact** — sends `DeleteQSO` record on delete, delete-then-re-add on change (issue #738, PR #738) — NY4I

### 4.131.10 (2024-02-24)
- **Make external logger selectable** — framework for DXKeeper, ACLog, HRD; DXKeeper working, others stubbed (issue #734, PR #734) — NY4I

### 4.131.9 (2024-02-21)
- Fix for issue #733 — N4AF

### 4.131.5 (2024-02-06)
- **DARC-10M** contest changes (issue #712) — N4AF
- **OKOM** contest changes (issue #711) — N4AF

### 4.131.4 (2024-02-06)
- **ADIF export of myexchange** — code was missing in `PostUnit` (issue #725, PR #725) — NY4I

### 4.131.3 (2024-02-05)
- Fix for issue #702 — N4AF
- **Fix score posted to online scoreboard and UDP** (PR #724) — NY4I

### 4.131.1 (2024-02-03)
- FOC Marathon import `foc_num` fails — fix — N4AF

### Bug Fixes
- **Fix UDP port binding conflicts** — port was bound even when `WSJTXEnabled` was `false`, conflicting with JTAlert (PR #729) — NY4I
- **Fix VFOBumpUp/Down for Flex** — Flex doesn't support `UP;`/`DN;` commands; now adds/subtracts 20 Hz directly (issue #727, PR #728) — NY4I
- **FOC and WFL N1MM import** fix (PR #723) — NY4I
- **Added X-EXCHANGE for Winter Field Day** (closes #698, PR #721) — NY4I
- **Fix UDP contact port** — copy-paste error where `BroadcastPortLookup` was overwriting `ContactPort` (fixes #715, PR #720) — NY4I
- **External logger start and UDP fix for Node-RED dashboard** (closes #707, PR #714) — NY4I
- **SO2R BM only loads ALT-D** (issue #733) — N4AF

---

## 4.130.x — January 2024

### 4.130.1 (2024-01-06)
- `uSpots` — stop dupe check on match — N4AF

### 4.130 (2024-01-03)
- January 2024 master release — N4AF

---

## 4.129.x — December 2023

### 4.129.2 (2023-12-17)
- **9ADX** multipliers set wrong — fix — N4AF

### 4.129.1 (2023-12-12)
- Added `croat.dom` to build — N4AF

---

## 4.127.x — September–October 2023

### 4.127.5 (2023-10-28)
- Fix for issue #704 — N4AF

### 4.127.3 (2023-10-15)
- Fix for issue #688 — N4AF
- **Fixed UDP band issue** — NY4I

### 4.127.2 (2023-10-09)
- **PA QSO Party** rules added — N4AF

### 4.127.1 (2023-10-08)
- Fix for issue #700 — N4AF

---

## 4.126.x — August–September 2023

### 4.126.8 (2023-09-23–29)
- Fix `uSpots` (issue #697) — N4AF
- Fix hesitation calling station — N4AF

### 4.126.7 (2023-09-21)
- Fix for issue #696 — N4AF

### 4.126.6 (2023-09-16)
- Fix for issue #695 — N4AF

### 4.126.5 (2023-09-15)
- Fix for issue #694 — N4AF

### 4.126.4 (2023-09-14)
- Fix for issue #693 — N4AF
- **Add Icom address to rigctld parameters** — CIV address was missing (PR #693) — NY4I

### 4.126.3 (2023-09-12)
- Fix for issue #690 — N4AF

### 4.126.2 (2023-09-08–12)
- Fix BWQP — N4AF
- Fix for issue #690 — N4AF

### 4.126.1 (2023-09-06)
- Fix for issue #689 — N4AF

---

## 4.125.x — August 2023

### HamLib Support (PR #684 — Major Feature)

This was a significant upgrade adding HamLib support to TR4W. HamLib is the ham radio control library used by WSJT-X and many other programs, enabling automatic support for radios that HamLib supports.

### 4.125.4 (2023-08-26)
- Fix for issue #259 — N4AF

### 4.125.3 (2023-08-25)
- HamLib pass 3 — handle debug log level better (PR #686) — NY4I
- Add required HamLib DLLs — NY4I

### 4.125.2 (2023-08-23)
- HamLib pass 2 — fixed radio enumeration, rigctld starts minimized (PR #684) — NY4I
- Add Ctrl-J HamLib English helps — N4AF

### 4.125.1 (2023-08-22)
- **HamLib support initial release** — N4AF, NY4I
- Install HamLib files in target directory — NY4I
- Added 5 HamLib-related CFG parameters — NY4I
- Full HamLib commands and `get_vfo_info` processing — NY4I
- Changes to close rigctld at shutdown — NY4I
- Fix Orion frequency and mode — NY4I
- Fix exception in `SendToRadio` — NY4I

### Bug Fix
- **Fix ALT-M on Yaesu radios** (PR #682) — NY4I
- **Fix Yaesu serial CW** (issue #678, PR #679) — NY4I

### 4.125 (2023-08) — YO-DX-HF
- **YO-DX-HF** contest support (issue #687) — N4AF

---

## 4.124.x — July 2023

### Fixes after Field Day
- Fix WSJT-X mode logged as Data/RTTY instead of FT8/FT4 (issue #658) — NY4I
- Fix PlayMessage issue — NY4I
- Network parameter send safeguards — prevent disrupting remote config (PR #672) — NY4I
- Added OPERATOR field to edit dialog — all language resource files updated (closes #601, PR #669) — NY4I
- Fixed format statement `%` → `%s` in `ExchangeWindowChange` (fixes #657, PR #665) — NY4I
- TCP server for WSJT-X radio control can be turned off — NY4I
- NAQP-RTTY import now sets STATE properly — NY4I
- Importing N1MM logs for various contest types — NY4I

---

## 4.123.x — May 2023

### POTA Support (PR #647)
- Fixed ADIF file for POTA — NY4I
- New `TF` format for 5 `PChar` parameters — NY4I
- Allow blank exchange for POTA (default RST, no park) — NY4I
- Changed directory name for POTA log — NY4I

### Czech Dialog Fix
- Restored missing TCP/IP options in Czech radio dialog (PR #650) — NY4I

---

## 4.122.x — March 2023

- Added Kenwood and Yaesu radio commands — NY4I
- Added commands to stop playing message on ESC (closes #640, #639, PR #642) — NY4I
- **Fixed WFD import** and SRS commands for network (closes #635, #637, PR #638) — NY4I

---

## 4.121.x — January 2023

- **Fix:** Close logfile after UDP command — was preventing subsequent contacts from saving (PR #634) — NY4I

---

## 4.120.x — December 2022

- Added M class and MX section for Mexico (PR #630) — NY4I
- Changed ADIF name to WFD — NY4I
- Fixed `LooksLikeAGrid` in TREE — NY4I

---

## 4.114.x — August 2022

- Fix for issue #614 (PR #615) — N4AF

---

## 4.111.x — May–June 2022

### UDP Port Improvements (PR #591)
- **Separate UDP ports** for App, Contact, Radio, and Score — NY4I

### Bug Fixes
- **Added grid-locator to Cabrillo header** (closes #599, PR #600) — NY4I
- Cleared Cabrillo exchange fields before each contact write — random data was appearing — NY4I
- Fixed ADIF parser for gridsquare in `MainUnit` (PR #598) — NY4I
- Added confirmation dialog after Cabrillo upload or on error (fixes #592, PR #593) — NY4I
- June `cty.dat` and `trmaster` update — N4AF

---

## Earlier History (2014–2022)

The repository was first committed on April 25, 2014 at version 4.30.3 by Howard Hoyt (N4AF). The project has been continuously developed since then, with NY4I (Tom Schaefer) joining as a major contributor. Over the project's life, it has grown from a basic contest logger to a full-featured application supporting dozens of contests, multiple radio protocols, HamLib integration, external loggers, WSJT-X digital mode integration, online scoreboards, and POTA/QSO Party support.

---

*This changelog was generated from the Git commit history of the [TR4W/TR4W](https://github.com/TR4W/TR4W) repository on March 19, 2026.*

---

## Pre-GitHub History (2009–2012) — UA4WLI

> The following release history predates the GitHub repository. It was recorded by
> Dmitriy Gulyaev (UA4WLI), the original author of TR4W, in `src/uHistory.pas`.
> Versions span 4.162 through 4.247, covering September 2009 through December 2012.

### 2012

#### 4.247 (December 8, 2012) — UA4WLI

- **Revised:** Corrected ARRLSECT.DOM file
- **Revised:** New rules of RADIO-160 contest
- **Added:** Support of YAESU FTDX3000 transceiver

#### 4.246 (July 21, 2012) — UA4WLI

- **Revised:** New ARRL Section for Canada in Sweepstakes and other ARRL contests
- **Fixed:** Problem with NAQP Cabrillo file

#### 4.245 (May 9, 2012) — UA4WLI

- **Added:** M (Multiplier) column in log show actual mults for QSO: x(DXCC), d(Domestic), z(Zone), p(Prefix)
- **Revised:** MMAA contest renamed to CQMM. Corrected score calculation
- **Added:** If LATEST CONFIG FILE is empty or file is not exist - button "Latest config file..." in "Open configuration file..." is not visible
- **Revised:** Updated ARI.DOM file
- **Added:** Support of ICOM IC7410 transceiver
- **Added:** After program startup: if value of MY GRID is empty then the program will ask to enter your grid locator
- **Added:** Prefill of exchange number in RDAC contest
- **Revised:** "DVP" function renamed to "DVK" (Digital Voice Keyer).
- **Added:** Added new command DVK LOCALIZED MESSAGES ENABLE.

#### 4.244 (February 25, 2012) — UA4WLI

- **Revised:** Corrected PMC.DOM file
- **Fixed:** Corrected UI of "New contest" window
- **Added:** Processing of RX_PWR ADIF tag
- **Added:** Import of frequency in kHz from ADIF file
- **Fixed:** Value of EXCHANGE RECEIVED for DARC-10M contest changed to RST QSO NUMBER AND POSSIBLE DOMESTIC QTH
- **Added:** Support of CQIR contest
- **Added:** Support of WWIH (WORLD WIDE IRON HAM) contest

#### 4.243 (January 4, 2012) — UA4WLI

- **Fixed:** Added HI identifier in HAWAII.DOM file
- **Fixed:** Added EWA identifier in ARRLSECT.DOM file
- **Fixed:** Truncating frequency in bandmap
- **Added:** Check of filling of LOCATION field in ARRL-10 contest
- **Fixed:** Exchange parsing in ARRL-FD contest
- **Revised:** Command BANDMAP ITEM HEIGHT renamed to BAND MAP ITEM HEIGHT
- **Revised:** Command BANDMAP ITEM WIDTH renamed to BAND MAP ITEM WIDTH
- **Revised:** Window "SP COUNTER" renamed to "S&P COUNTER""
- **Revised:** Default value of POSSIBLE CALL MODE changed to ALL
- **Added:** Support of ARRL-RTTY contest

### 2011

#### 4.241 (December 7, 2011) — UA4WLI

- **Fixed:** EXCHANGERADIOS function key command
- **Fixed:** MP3 PLAYER command
- **Revised:** "0" value in total window don`t displayed
- **Added:** New command MAIN CALLSIGN
- **Added:** Import from ADIF: handling of PRECEDENCE, CHECK, ARRL_SECT tags
- **Revised:** Values of SCORE POSTING URL and SCORE READING URL commands changed to http://cqcontest.ru
- **Fixed:** QSOB4.WAV message in phone mode
- **Fixed:** INITIAL EXCHANGE CURSOR POS = AT END. If INITIAL EXCHANGE OVERWRITE = TRUE then cursor always will be placed at the end of exchange window
- **Revised:** Changed windows names: "TEN MINUTS" > "TEN MINUTES", "LOCATOR" > "GRID LOCATOR"

#### 4.239 (October 9, 2011) — UA4WLI

- **Added:** Initial exchange in OZCHR-TEAMS contest
- **Fixed:** LEAVE CURSOR IN CALL WINDOW
- **Revised:** Support of RSGB-ROPOCO-CW and RSGB-ROPOCO-SSB contests (revision)
- **Fixed:** Drop-down commands list in "DX-cluster window"
- **Fixed:** "Tools" -> "Synchronize PC time" -> "Synchronize clock" : display error if program does not running with Administrator Privileges"
- **Fixed:** Country determination for RI1FJ and RI1MV callsigns
- **Fixed:** Score calculation in DARC-WAEDC
- **Fixed:** Drop-down list with addresses in "DX-Cluster" window
- **Added:** New menu item in bandmap popup-menu - "BAND MAP MULTS ONLY"
- **Fixed:** Multipliers calculation in CQ-M and OZCHR-TEAMS contests. Corrected r150s.dat file
- **Revised:** Renamed ARI contest to ARI-DX. Added MB multiplier to ari.dom
- **Revised:** ARRL-FD contest: corrected score calculation, score calculated without power multipliers; added export to cabrillo
- **Revised:** Support of MAKROTHEN-RTTY contest
- **Added:** QSO NUMBER BY BAND command

#### 4.236 (July 4, 2011) — UA4WLI

- **Added:** Added support of CWOPEN contest
- **Revised:** Corrected ARRLSECT.DOM file

#### 4.221 (May 24, 2011) — UA4WLI

- **Fixed:** Garbage in Alt-D callsign
- **Added:** Determination of new mult if MULT BY BAND = FALSE
- **Added:** Default value of INITIAL EXCHANGE for CWOPS contest is set to NAME QTH
- **Fixed:** BAND MAP CALL WINDOW ENABLE = TRUE will not work if callsign in CALLSIGN WINDOW is typed by operator or if spot`s callsign = MY CALL

#### 4.234 (March 8, 2011) — UA4WLI

- **Added:** New command QZB RANDOM OFFSET ENABLE ( default value = FALSE)
- **Fixed:** "Send spot" - sending spots only for "my log"
- **Added:** Support of NAQP-RTTY contest (MMTTY version)
- **Fixed:** No program interruption if RELAY CONTROL PORT = PADDLE PORT
- **Fixed:** Fixes for NAQP-RTTY
- **Added:** New command `MM_CLEAR_THE_TX_BUFFER`
- **Added:** New command `MM_SWITCH_TO_TX`
- **Added:** New command `MM_SWITCH_TO_RX_IMMEDIATELY`
- **Added:** New command `MM_SWITCH_TO_RX_ AFTER_THE_TRANSMISSION_IS_COMPLETED`
- **Fixed:** Alt+P->O in phone mode
- **Fixed:** Identification of russian oblast by callsign
- **Added:** Support of NA-SPRINT-RTTY (MMTTY version)
- **Added:** Auto CQ in RTTY mode

#### 4.233 (February 3, 2011) — UA4WLI

- **Fixed:** Fixes
- **Added:** Support of CQ-WPX-RTTY
- **Added:** Support of NAQP-RTTY contest (MMTTY version)
- **Fixed:** Corrected S48.DOM file
- **Fixed:** New multipliers determination in NAQP
- **Added:** Updated PMC.DOM file
- **Added:** Removed "VER" as an alias for Vermont in S48.DOM file
- **Added:** Identification of Guantanamo Bay (KG4) callsigns

### 2010

#### 4.231 (December 4, 2010) — UA4WLI

- **Fixed:** Default value of CALLSIGN UPDATE ENABLE for ARRL-SS-CW and ARRL-SS-SSB is set to TRUE
- **Added:** Enter a 2 or 3 digit number in the Call Window followed by a CTRL-P would cause the rotator to point in the direction in degrees indicated by the numbers
- **Added:** New multipliers file - ARRL10.DOM
- **Fixed:** Export to ADIF format for WAG and ARRL-SS contests
- **Fixed:** Support of "EXCHANGERADIOS" special command (`EXCHANGERADIOS`)
- **Added:** QSK keying if KEYER OUTPUT PORT = PARALLEL and PTT ENABLE = FALSE
- **Added:** Forming exchange string for contests with EXCHANGE RECEIVED=RST ZONE
- **Added:** Country definition of R*2 callsigns
- **Added:** DX Clutser: support of OL5Q skimmer (217.75.211.40:7300) spots format
- **Added:** Contests with EXCHANGE RECEIVED = QSO NUMBER NAME DOMESTIC OR DX QTH (US QSO parties): parsing of exchange strings like 222VE3
- **Added:** Export to ADIF in NAQP contest
- **Added:** Two radio dupe sheet windows
- **Added:** Improved manual input of frequency in callsign window
- **Added:** Changed polling logic for Kenwood`s rigs

#### 4.229 (August 24, 2010) — UA4WLI

- **Fixed:** DARC-WAEDC - corrected multipliers calculation for EU stations
- **Added:** RDAC and YODX contests - determination of domestic multiplier by callsign. Determination based on previous Qs data and initial.ex
- **Added:** Determination of domestic multiplier on the basis of exchange number
- **Fixed:** START SENDING NOW KEY function for callsigns with slash
- **Fixed:** Telnet/Bandmap window - reject of spots with frequency > 430 MHz
- **Added:** "Possible calls" function with using of (tr)master.dta
- **Added:** Support of ICOM IC-7200 transceiver
- **Added:** TR-LOG style of dupesheet window. Command COLUMN DUPESHEET ENABLE not processed
- **Added:** Display of multipliers in "Remaining mults" window in European HF Championship
- **Added:** Processing of MY ZONE command
- **Added:** Common (for all contests) function keys messages may be stored in ../TR4W/COMMONMESSAGES.INI file
- **Added:** Logging of BP100 callsign
- **Added:** usage of ADD DOMESTIC COUNTRY = CLEAR
- **Added:** ICOM RESPONSE TIMEOUT command not processed. Value of ICOM RESPONSE TIMEOUT determined by the program based on the value of RADIO ONE/TWO BAUD RATE
- **Added:** Support of OZHCR-VHF
- **Added:** Support of RAC CANADA DAY
- **Added:** MESSAGE ENABLE command
- **Added:** EUROPEAN VHF contest: for 9A paricipants points calculate according with Croatien VHF contest rules
- **Added:** PTT signal in FM mode
- **Added:** Updated IARUHQ.DOM file
- **Added:** defination of grid for UA/UA9 stations
- **Added:** "Initial exchange" function (initial.ex) enabled for WRTC contest
- **Added:** New special command - WK_RESET - resets the Winkeyer2 processor to the power up state. Example - CQ CW MEMORY CONTROLF4=`WK_RESET`
- **Added:** New special command - WK_SWAPTUNE - swap Winkeyer2 tune function
- **Added:** Default value of CUSTOM CARET changed to TRUE
- **Added:** Default value of DISTANCE MODE changed to KM

#### 4.220 (May 19, 2010) — UA4WLI

- **Fixed:** Definition of country for /MM callsigns
- **Fixed:** Logging of Sicily callsigns in ARI contest
- **Fixed:** MMAA contest - callsign overwrite if CALLSIGN UPDATE ENABLE=TRUE
- **Fixed:** Overwrite of user function keys messages by defaults
- **Fixed:** Points/multipliers calculation, default exchange number in WRTC contest
- **Fixed:** Default value of ICOM RESPONSE TIMEOUT increased to 60 ms
- **Revised:** Updated QSO POINT METHOD, MINNESOTA_CTY.DOM and MINNESOTA.DOM files for MINNESOTA QSO PARTY in accordance with new rules
- **Revised:** Usage of old "Tools" -> "Synchronize PC time" dialog window
- **Added:** Support of CWOPS contest

#### 4.219 (April 28, 2010) — UA4WLI

- **Fixed:** Crash on MP3 RECORDER SAMPLERATE command
- **Added:** Support of skimmers spots

#### 4.218 (April 19, 2010) — UA4WLI

- **Fixed:** Quality of the recorded MP3 files
- **Fixed:** Alt-K in phone mode
- **Fixed:** WK AUTOSPACE, WK CT SPACING, WK KEYER MODE, WK PADDLE SWAP
- **Fixed:** Usage of CQ SSB EXCHANGE and QUICK QSL SSB MESSAGE comands
- **Fixed:** IC781 mode polling
- **Fixed:** Orion polling
- **Fixed:** FT857, FT897 frequency setting
- **Revised:** GAGARIN CUP QSO points calculation
- **Added:** Support of "CI-V transcieve" mode
- **Added:** New special command - SENDMESSAGE. Equivalent of "Net" -> "Send message" menu item
- **Revised:** If SERIAL NUMBER LOCKOUT=1 in tr4wserver.exe settings then locked numbers will be displayed with the "L" suffix in "QSO NUMBER" window
- **Added:** New command - RADIO ONE/TWO ICOM FILTER BYTE. Values: 0 - disable filter width control; 1,2,3 - Wide, Normal, Narrow filters. Applicable only for ICOM`s rigs

#### 4.208 (March 14, 2010) — UA4WLI

- **Fixed:** Time synchronize
- **Fixed:** "Stations" window
- **Added:** Support of IC78 rig
- **Revised:** For ICOM`s users: If necessary program will ask to "Disable "CI-V Transceive" mode in your ICOM rig." (in most cases via rig menu). Refer to rig user manual for details

#### 4.207 (March 12, 2010) — UA4WLI

- **Fixed:** QSO edit
- **Fixed:** SHOW DOMESTIC MULTIPLIER NAME
- **Added:** New menu item - "Help" -> "Send bug report"
- **Added:** New special commands: CLEARDUPESHEET, CLEARMULTSHEET, BOOLSWAP=CTRL-J_BOOLEAN_COMMAND where CTRL-J_BOOLEAN_COMMAND - Ctrl-J boolean type command (i.e. BOOLSWAP=SHOW DOMESTIC MULTIPLIER NAME)

#### 4.206 (March 5, 2010) — UA4WLI

- **Fixed:** Creating new CFG file
- **Added:** New menu item - Tools -> WA7BNM
- **Added:** Auto CQ in phone mode
- **Added:** AUTO QSL INTERVAL in phone mode
- **Fixed:** Installation error
- **Fixed:** Cleaning of exchange window

#### 4.200 (February 27, 2010) — UA4WLI

- **Fixed:** Two radio mode with Winkeyer
- **Fixed:** Split mode in FT1000MP
- **Fixed:** FREQUENCY MEMORY for 160m
- **Fixed:** IC735 polling
- **Fixed:** Orion polling
- **Added:** Editable color/background of exchange window

#### 4.198 (February 14, 2010) — UA4WLI

- **Fixed:** Rewritted routines of determining of countries and multipliers

#### 4.197 (February 10, 2010) — UA4WLI

- **Added:** Editable BAND MAP CUTOFF FREQUENCY and FREQUENCY MEMORY commands

#### 4.196 (February 7, 2010) — UA4WLI

- **Added:** Use of own driver tr4wio.sys for access to parallel ports. DLPORTIO driver is no longer used
- **Fixed:** Missed STROBE signal (pin 1) at keying with parralel port
- **Added:** For observation of status of parallel port you may use tr4wlptmonitor.exe v.1.02 which is included in this release

#### 4.195 (February 2, 2010) — UA4WLI

- **Added:** Code optimization
- **Added:** New menus:
- **Added:** Usage of WK PTT line in phone mode
- **Added:** Support of K3 rig
- **Removed:** Command SERIAL PORT DEBUG is no longer supported. Use instead Portmon program.
- **Added:** Winkeyer settings stored as configuration commands in tr4w.ini file
- **Removed:** INPUT CONFIG FILE command is no longer processed
- **Fixed:** Import from ADIF file with tags in mixed case
- **Added:** Menu bar in file preview window

#### 4.192 (January 13, 2010) — UA4WLI

- **Fixed:** NO POLL DURING PTT usage
- **Removed:** Removed JST245 rig
- **Added:** New compressing method of executable file

#### 4.191 (January 11, 2010) — UA4WLI

- **Fixed:** AUTO QSO NUMBER DECREMENT usage
- **Fixed:** Multipliers calculation in BLACK SEA CUP
- **Fixed:** Truncation of the first character in CW mode
- **Added:** "Latest config file" button in start window
- **Added:** Added S48P14DC.DOM file in DOM directory
- **Fixed:** Display of TEN MINUTE RULE counter
- **Revised:** Off-time for calculation of "Operating Time" changed to 30 minutes
- **Revised:** Enabled "Help" -> "Check the latest version" menu item
- **Revised:** New appearance of "Summary" report
- **Revised:** Changed "CT1BOH info screen" window
- **Added:** Export of log to EDI format

### 2009

#### 4.187 (December 21, 2009) — UA4WLI

- **Fixed:** Loss of focus in callsign and exchange windows
- **Fixed:** Polling of FT450
- **Added:** Support of BLACK SEA CUP contest
- **Added:** Login function in networked mode - "Net" -> "Log in". Callsign of current operator displayed in log and in right bottom part of the main window

#### 4.186 (December 6, 2009) — UA4WLI

- **Added:** Support of TUNE ALT-D ENABLE command
- **Added:** "Send inactive rig to the frequency" in bandmap popup menu will tune the inactive radio to spot frequency and load the callsign into the Alt-D buffer
- **Added:** Support of DARC-10M, RADIO-MEMORY, REF-CW and REF-SSB contests
- **Added:** Support of IC-910H rig

#### 4.183 (December 4, 2009) — UA4WLI

- **Added:** Support of EXECUTE, LASTSPFREQ and LASTCQFREQ special commands
- **Added:** New menu item - Ctrl- -> Execute configuration file
- **Added:** Support of TAC (TOPS Activity Contest) contest
- **Added:** Colored spots in DX CLuster window: red color - new mult, gray color - dupe

#### 4.182 (November 26, 2009) — UA4WLI

- **Fixed:** BAND MAP CUTOFF FREQUENCY for 40m
- **Fixed:** PTT LOCKOUT with Winkeyer

#### 4.181 (November 24, 2009) — UA4WLI

- **Revised:** Network PTT lockout will work only for stations with PTT LOCKOUT=TRUE. Stations with PTT LOCKOUT=FALSE will not interfere to stations with PTT LOCKOUT=TRUE
- **Revised:** Corrected points calculation for LZLZ Qs in LZ DX contest
- **Added:** New command - DVP RECOREDER - defines a program that will be used for editing and playing audio files

#### 4.179 (November 11, 2009) — UA4WLI

- **Fixed:** Azimuth display
- **Fixed:** Dupes display in bandmap for spots coming from telnet cluster
- **Revised:** Default value of QSO BY MODE in ARRL-SS set to FALSE

#### 4.178 (November 8, 2009) — UA4WLI

- **Revised:** Leading zero for checks in Cabrillo file for ARRL-SS
- **Added:** Processing of WEIGHT command

#### 4.177 (November 3, 2009) — UA4WLI

- **Fixed:** Filling Exchange Window with previous exchanges in Ukrainian DX Contest
- **Fixed:** Serial number lockout when all client staions are in S&P mode
- **Revised:** Changed method of mode setting for Icom rigs (to fix problem with IC718)

#### 4.175 (October 31, 2009) — UA4WLI

- **Fixed:** Usage of CALLSIGN UPDATE ENABLE with more then one callsign in exchange window
- **Added:** Additional way to load in remaining mults list - use REMAININGMULTS.TXT in log path

#### 4.173 (October 29, 2009) — UA4WLI

- **Fixed:** Display of "MULT" indicator
- **Fixed:** Usage of "REMAINING MULTS" reserved keyword in cty.dat
- **Fixed:** Exhange parser in ARRL-SS contest
- **Fixed:** Zones definition for Asiatic Russia

#### 4.172 (October 29, 2009) — UA4WLI

- **Fixed:** Usage of SINGLE BAND SCORE command
- **Fixed:** Import from ADIF v.2

#### 4.169 (October 12, 2009) — UA4WLI

- **Fixed:** Winkeyer usage with old firmware

#### 4.168 (October 11, 2009) — UA4WLI

- **Fixed:** lame_enc.dll usage
- **Fixed:** Winkeyer - silence after sending n messages
- **Revised:** Changed appearance and location of new tour window in multi tours contests

#### 4.167 (October 2, 2009) — UA4WLI

- **Added:** New commands: RADIO ONE WIDE CW FILTER RADIO TWO WIDE CW FILTER Actuals for FT747GX, FT840, FT890, FT900, FT990, FT1000 rigs. Set width of CW filter

#### 4.162 (September 24, 2009) — UA4WLI

- **Revised:** Code optimization: cty.dat processing
- **Added:** Support of R9W-UW9WK-MEMORIAL contest
