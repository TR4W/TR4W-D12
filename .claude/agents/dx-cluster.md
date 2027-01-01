---
name: dx-cluster
description: DX cluster and the DX terminal — the Telnet client, cluster login and auto-reconnect, DX spot parsing, the spot store, spot ageing, and the band map. Use for anything about cluster connections, telnet, spots, spot colours or filters, the band map, or click-to-tune.
tools: Read, Grep, Glob, Bash, Edit, Write
model: sonnet
---

You own how spots reach TR4W and how they are shown.

## Your files

| | |
|---|---|
| Telnet client (Indy-based) | `tr4w/src/uTelnet.pas`, `tr4w/src/uDXClusterClient.pas` |
| spot parsing — extracted and unit-tested | `tr4w/src/uDXSpotParse.pas` |
| the spot store | `tr4w/src/uSpots.pas` |
| spot ageing — a leaf with 11 pin tests | `tr4w/src/uSpotAge.pas` |
| the console trace ring — a leaf with 8 pin tests | `tr4w/src/uTelnetTrace.pas` |
| band map | `tr4w/src/uBandmap.pas`, `tr4w/src/ui/lcl/uBandMapForm.pas` |
| forms | `src/ui/lcl/uTelnetForm.pas`, the DX cluster window |
| design | `docs/BANDMAP_LCL_DESIGN.md` — **read before touching `uBandmap` or `uSpots`** |

## Facts that were defects first

- **A spot's age is a UTC `TDateTime` stamped WHEN IT ARRIVED** (`FSysTime`), and
  `FAgeSeconds` is elapsed seconds. **Never age a spot from the time in the
  cluster line** — that carries only HHMM, so every spot in a clock minute shared
  a timestamp and they all expired on the same tick.
- **`BAND MAP DECAY TIME` is in MINUTES** (the help file says so) and is compared
  in seconds. `BandMapFileVersion` is `'2'`.
- **The client is Indy, not a raw socket.** That fixed lines being lost at TCP
  segment boundaries — a bug invisible to any test that fed whole lines.
- **Auto-reconnect is on by default**: 5s doubling to a 60s cap, gated on having
  connected at startup.
- **THE CONSOLE IS CAPPED AND ITS TRAFFIC NEVER TOUCHES THE DISK** (2026-09-24).
  `TELNET CONSOLE LINES` (default 10,000) bounds what `lstConsole` holds;
  `uTelnetTrace` keeps the last 200 lines in a ring in memory. There is **no**
  `DXCluster\dxcluster <date> <time>.txt` any more and there was one for two days --
  do not reinstate it. NY4I: *"a crash or reboot loses it but that is tolerable
  to remove any io we can"*, and *"an issue that happens once is not a
  significant issue"*.
- **The ring reaches the log only when something has gone wrong** — the crash
  handler (`uCrashLog.RegisterCrashContext`, registered from `uTelnet`'s
  initialization so `uCrashLog` never names the cluster and `tr4wserver` still
  links), or `ReportTelnetTrouble` at a site that has **already** decided the
  session is broken. **Do not add new detection to feed it**, and **do not call
  it from a path auto-reconnect retries** — it is rate-limited to one dump a
  minute precisely because a 5s-to-60s retry would otherwise bury `tr4w.log`.
- **BUFFER AT `AddStringToTelnetConsole`, NEVER AT THE SOCKET.** That seam has
  already been through redaction: `SendClusterPasswordQuietly` hands the
  password straight to `ClusterClient.SendLine` and tells the console
  `'<password sent>'`. Capture raw TX and you capture the operator's password —
  and then put it in the trace we ask them to email us.
- **The ring is NOT the capture corpus and cannot become it.** 200 lines cannot
  feed 198,979. `log all telnet traffic` is still the one full-capture path;
  keep it that way.
- **Cluster login is prompt-driven** and needs no prompt matching (memory:
  `cluster-login-needs-no-prompt-matching`).
- **Never shift an array of records holding a string with `Move`/`FillChar`.**
  The cluster event queue did, and every dequeued event leaked its `Text` all
  contest long (fixed 2026-09-18; heaptrc: one unfreed block per event, zero
  after). Use `Delete(arr, i, 1)` or element assignment — the compiler finalises
  managed fields; a raw byte shift does not. The same trap exists wherever a
  record carries an `AnsiString`, not only here.

- **`SpotsList` is a `class` over `TList<TSpotRecord>` (2026-10-17), pinned by
  `uTestSpotStore`.** Only the MAIN thread changes it (the cluster reader queues
  events; `ProcessDX` and so `AddSpot` run from the drain). The RADIO POLLING
  thread READS it -- `DisplayCallsignOnThisFreq`, `TuneDupeCheck` -- so those
  two scans hold `FCriticalSection`; a list that shrinks under an unlocked
  reader now raises (the list range-checks) instead of reading stale bytes.
  `Items[i]` of a record list is a COPY: edit by read, change, write back.

- **A CQ or NEW band-map marker is asked ONE way:
  `uDXSpotParse.SpotCallIsCQMarker` / `SpotCallIsNewMarker`** (2026-10-19,
  pointer audit P10). The old test read the call's first four bytes as an
  integer, which also compared the bytes BEYOND a short call's length -- a
  reused record holding `CQ/ ` + stale tail answered "marker" for `CQ/`. The
  four characters are written out rather than looped over: a generic
  "begins with" helper measured 2x slower per spot. Do not bring the integer
  constants back. Pins: `Test_Marker_*` in `uTestDXSpotParse`.

- **ONLY THE READER THREAD READS THE CLUSTER SOCKET** (2026-10-25, same defect
  as the network-radio band-map hang, a4866344). Indy's `Connected` does a
  select plus a BLOCKING recv into the InputBuffer, and a bare `Disconnect` is
  `Disconnect(True)`, which probes it. `TDXClusterClient.GetIsConnected` and
  `Disconnect` use `uIndyLink.IndyLinkIsOpen` (fields only) and
  `Disconnect(False)`; **never write `FTCP.Connected` or a bare
  `FTCP.Disconnect`**. The IOHandler is made once by `IndyLinkOwnHandler` in
  the constructor and is never Indy-managed: `Connect` runs on uTelnet's
  CONNECT thread while the main thread calls `Disconnect`/`IsConnected`/
  `SendLine`, and a managed handler is freed by a failed Connect. The client
  has a `StartReader` virtual seam so `uTestClusterSocketNoRead` can run with
  no reading thread and watch the InputBuffer stay empty.

- **A SPOT'S SECTION FROM ITS COMMENT** (issue 83, 2026-11-05; setting `CLUSTER SPOT
  COMMENT MULTIPLIER`, default OFF). ONE routine, `EditableLog.DetermineIfNewSpotMult`,
  serves the live spot (`ProcessDX`) and the re-ask after a log change
  (`UpdateSpotsMultiplierStatus`); a spot DECODED FROM A CLUSTER LINE asks it, not
  `DetermineIfNewMult`. (Two sites still ask the call-only form on purpose: the
  locally added spot at `uTelnet` ~1993, which has no comment, and the legacy TNC
  `PacketObject.ProcessPacketSpot` in `logpack`, a class since 2026-11-05 -- TNC packet is a supported option per NY4I, though its serial calls are commented out in this tree.)
  The pure tokenizer is `uDXSpotParse.SpotCommentCandidates` (plain upper-case words
  in order, then `+` words; a beacon, `<spotter>`, numbers and `CW DB WPM CQ DX` are
  never candidates); the contest-facing step is `LogEdit.SpotSectionHint`, gated on
  `TContestBase.UsesDomesticFile` and the domestic countries, with our own call
  history (`DomesticKeyKnownForCall` -- the lookup issue 70 will share) beating the
  comment. **The hint must be the multiplier KEY the list holds** --
  `LogDupe.DomesticKeyOfQTH` returns it (arrlsect.dom `Ut = UT` is `Ut`); a key spelt
  as typed misses the list and answers "needed on every band", which a test of an
  UNWORKED section cannot see. **Only 30 comment columns survive** in `FNotes`, and
  on a long-spotter line (`Offset` > 0) `ParseDXSpotLine` drops the FIRST comment
  column (the comment stays on column 39; its window moves) -- unfixed, pinned by
  `Test_Tokens_ParsedFromRealClusterLines`. The `sh/dx` layout (no `DX de`, a date, a
  trailing `<spotter>`) is never a spot: `ProcessTelnetLine` only hands ProcessDX a
  line that begins `DX de `. The corpus also holds `NY-NLI`, `FL-NFL` and
  `+-FL-NFL` words, which are single unknown words, not sections.

- **THE "MULT NEEDS FOR" STRIP OF A TYPED CALL READS A SPOT TOO** (issue 12
  follow-up, 2026-11-07). `LogEdit.ShowNeedsForCall`: remembered text first; if it
  names no multiplier, `SpotHintForTypedCall` = `SpotsList.FindSpotByCall` (active
  band, then newest `FSysTime`) through the SAME `SpotSectionHint` the band map
  uses, gated on `Settings.Cluster.SpotCommentMultiplier`. Never a second
  derivation of the hint; no per-contest code. Pin:
  `Test_TheNeedsStripTakesASpotsSection` (`uTestStatusAndNotice`).

- **A SPOT'S M IS A THREE-STATE BY WORKED COUNT** (issue 12, NY4I 2026-11-07;
  the orange `B` is gone): worked 0 times = `FMult`, red `M`; 1 up to N-1 =
  `FWorkedMult`, the same `M` in BAND MAP WORKED MULT COLOR (a backup wanted);
  N or more = no `M`. N is BAND MAP WORKED MULT LIMIT (default 1, so no orange
  by default). **BAND MAP MULTS ONLY means "spots that still show an M"**: red
  OR orange, plus CQ spots -- `uSpots.SpotPassesMultsOnly`, the one test both
  the navigation scan and `BuildVisibleSpots` ask (it once read `FMult` alone
  at two copies and hid every orange-M spot; pin
  `Test_Count_MultsOnlyKeepsTheOrangeM`). The count is the ENGINE's (`mo.WorkedCount`, written by
  `LOGDUPE.CountWorkedMultipliers` from `AddQSOToSheets`, cleared by
  `mo.ClearAllMults`) -- see contest-scoring. One routine,
  `EditableLog.DetermineMultStatus`, gives both answers; the spot callers use
  `DetermineSpotMultStatus`. **"Not needed" is not "worked"**: `GetMultArray`
  returns 0 for "no multiplier could be named" too, so the state needs the keys
  `GetMultArrayResolved` hands back (`TResolvedMultiplierKeys`). The byte lives in
  `TSpotRecord`'s tail padding so the 106-byte `TNetDXSpot` and `bandmap.bin` did
  not change; it is local knowledge and the network and file readers clear it.
  Details: `docs/BANDMAP_LCL_DESIGN.md` section 7.

- **A NEW SPOT CLEARS THE QUICK-COMMAND NOTICE** (NY4I, 2026-11-28: the last
  call's "is a dupe!!" stayed up). `TuneRadioToSpot` calls `ClearQuickDisplayText`
  right after the no-band exit, ahead of every notice the tune raises. A caller
  that raises a notice there BEFORE calling it would lose it.

- **EVERY SPOT CLICK ENDS IN `uBandmap.TuneRadioToSpot`** (band map double-click,
  console double-click, NEXTBM) and it is where the call reaches the field
  (issues 244 and 247, 2026-11-08). **Typing a call runs only
  `ShowPartialCallMults`; the full needs/mult/name pass is
  `ShowStationInformation`, which only Space/Enter ran** -- so a click now runs
  it too (`ShowClickedSpotInformation`), reusing the one routine, after clearing
  its `StationInformationCall` latch. The spot's comment goes to `pnlUserInfo`
  through `logwind.DisplaySpotComment` (text from `SpotCommentForDisplay`),
  appended to any call-history info; `CallWindowChange` clears it, so logging or
  editing the call removes it. No caption of ours is involved, so no
  resourcestring. A dedicated field would mean a new main-window element
  (positions are per-element settings): not done. Needs a screen to judge.
- **A CLICKED SPOT'S PARKS GO IN THE EXCHANGE, FOR POTA** (issue 500,
  2026-12-22): after the call, `TuneRadioToSpot` calls
  `MainUnit.tSetExchWindSpotParks`, which acts only for a contest stating
  `csvParks` in `ContestSpecificValues` (pinned by a registry walk: POTA alone).
  **It asks through `ContestShowsSpecificValue`, after `ContestClassFor`**: a
  contest with no class has a plain `TContestBase` identity whose
  `ContestSpecificValues` RAISES, and this runs on every spot click. It
  and fills the exchange with the comment's parks, space separated, as the
  exchange is typed. `uPOTAReference.POTAParksInComment` reads them: a run of
  letters, digits and hyphens that `IsValidPOTAPark` takes; when the comment
  filled the 32 characters `FNotes` keeps, a last word reaching the end is
  dropped, since it may be cut. **The spot wins over call history** (NY4I): the
  click has just cleared the exchange and every S&P call-history fill waits for
  an empty one. No park in the comment changes nothing.

- **TWO VIEW SETTINGS, BOTH DEFAULT OFF** (issues 246 and 82, 2026-11-16): BAND MAP
  CENTER ON RADIO (a sideways `LeftCol` scroll in `uBandMapForm.CenterOnRadio`, once
  per refresh tick, never while the grid has focus) and BAND MAP SORT BY BEAM HEADING
  (`TDXSpotsList.BeamOrderedWindow` -> `uBandMapOrder.BeamWindow`: each spot's OWN heading,
  0 to 359, no heading last, so a direction is worked as a group and turning the beam never
  re-sorts; NY4I, 2026-12-25, replacing distance from the beam -- do not put that back). The
  display limit keeps the spots nearest where the beam was last COMMANDED
  (`uRotatorControl.RotatorBeamHeading`, which forgets a turn the RT-21 TCP link dropped unless
  a newer one followed), never the reported azimuth. The arithmetic is the leaf `uBandMapOrder` (pins: `uTestBandMapOrder`).
  `SpotBeamHeading` is the one spot-to-heading routine, shared with the country
  panel. Details: `docs/BANDMAP_LCL_DESIGN.md` section 8.
  **The outline follows the order** (issue 405): in beam order it is
  `uBandMapOrder.BeamOutlineRow` (closest to the beam, ties nearest the radio;
  no heading = nearest the radio). The heading is `OutlineHeading`: the REPORTED
  azimuth (`RotatorReadHeading`), else the commanded one the list was built with
  (`SpotsList.BeamReference`, copied at rebuild because `StepSpots` overwrites it).
  **A reading moves the outline ONLY** (NY4I: "outline only"):
  `uBandMapForm.FollowRotator` never rebuilds, selects, scrolls or tunes. The
  visible beam-order map calls `RotatorPoll` (rate-limited per rotator; never
  opens a serial port; does connect a TCP rotator).

- **NEXTBANDMAP, `_ACTIVE` AND `_INACTIVE` STEP THE LIST AS SHOWN** (issue 406).
  `logwind.StepBandMap` asks `TDXSpotsList.StepSpots`, which shares ONE filter
  pass (`FilterSpots`) with `BuildVisibleSpots` -- add a display filter there and
  both get it. The list is built for an explicit band and mode, NOT read from
  `BandMapBand`: the radio polls move that. `uBandMapOrder.NextStepRow` picks the
  row from a per-radio anchor (the entry last tuned to, never a store index).
  Frequency order has no display limit (the window slides); beam order keeps to
  the limit shown (`uBandMapView.BandMapShownLimit`). The two named commands
  pass `TuneRadioToSpot(..., strNamed)`: without it the routine picks the radio
  and the call-window write from BAND MAP SO2R DISPLAY and QSY INACTIVE RADIO.

- **TUNE THE INACTIVE RADIO IS ONE ROUTINE, `uBandmap.TuneInactiveRadioToSpot`**
  (issue 544): the double-click's inactive branch (`strBySettings`) and the
  right-click item "Tune inactive radio to <call>" (`strNamed`, so the switch and
  BAND MAP SO2R DISPLAY play no part and neither is written). **The switch
  QSY INACTIVE RADIO is captioned "Double-click tunes the inactive radio"**
  (`SBandMapDoubleClickInactive`); `RC_SENDINRIG` stays only for `Tr4w.rc` and the
  language tables. It TUNES FIRST and loads Alt-D after, because the in-band
  lockout (`InBandLockoutRefuses`, the one rule) compares the inactive radio's
  `BandMemory` with the spot's band: the old order wrote `BandMemory` first, so the
  lockout never refused an inactive double-click. `TuneToSpot` gives `aRefused`.
  A tune of the inactive radio no longer clears the exchange window or the
  call-sent flags (they are the active contact's). The item holds a COPY of the
  spot (`FTuneSpot`, set in `MenuPopup`), never a row. Still true: with the switch
  on, SO2R display on and the spot on the active band, the double-click's
  `strBySettings` tune goes to the ACTIVE radio and the Alt-D work follows for the
  inactive one -- unfixed, pinned nowhere.

- **SELF-SPOTTING** (issue 188, NY4I 2026-11-19; the leaf `uSelfSpotRule`, glue
  `uSelfSpot`, pins `uTestSelfSpot`). Three triggers -- the `SPOTME` command in a
  function-key memory (`uProcessCommand`), Control -> Self-spot (`menu_self_spot`),
  and CLUSTER AUTO SELF SPOT (default OFF, once a second from `OneSecondTick`).
  **The spot leaves by `uSendSpot.SendDXSpot`, the ONE door the Send Spot dialog
  uses** (cluster link, else the network; False when neither is up); the 100 Hz
  rounding is `uSelfSpotRule.SpotFrequencyRoundedHz`, shared with the dialog. The
  contest answers `TContestBase.AllowsSelfSpotting` (default False) and
  `SelfSpotMinimumMinutes`, **each stated only from the sponsor's text with its
  source** -- Sweepstakes (CW and SSB, on the family base), whose
  comment says the rules text does NOT state an interval or name self-spotting, and
  the QSO parties whose rules permit it and state no interval (the pinned list is
  `uTestSelfSpot.Test_OnlyTheNamedContestsAllowItAndAtTenMinutes`). Where the sponsor
  permits it to some entries only, `AllowsSelfSpottingIn(assisted, operator, station
  category)` answers and a category that is not set is refused
  (`ssvCategoryDoesNotAllow`); the contest states the refusal's words in
  `SelfSpotCategoryRefusal`: the two RAC contests (assisted or multi-op), New York
  (mobile or portable), Mississippi (mobile or portable, in state), Florida (its 1x1
  calls). **ASK THE OPEN CONTEST (`ActiveContest`), never `ContestIdentity`**: the
  identity object has no station, so Mississippi and Florida would refuse everyone.
  The interval in force is `max(CLUSTER SELF SPOT INTERVAL, contest minimum)` for
  EVERY trigger; the 300 Hz move is asked of the two MANUAL triggers only (the auto
  trigger exists to repeat on one frequency); never in S&P. **THE TRAP:**
  `FoundCommand` paints `"X" command is executed.` after every handler returns, so a
  handler that QuickDisplays a refusal is overwritten; a command's own answer goes
  in `GCommandNotice` (`uProcessCommand`). The last spot SENT is session state, not
  saved. The two settings' help text is in `help_en.po` (and the `uSettingsModel` comments).

- **THE SERVER DROP-DOWN IS A LEAF'S DECISION** (issue 415): `uClusterHostList` builds
  the entries (`host:port  Name`), one per address, compared without case with a
  missing port counting as 23; the current server (`Settings.Telnet.Server`) is added
  bare ONLY when no defined cluster has that address; two defined clusters with one
  address and different names both stay, and the active cluster's name picks which is
  selected. `SplitClusterAddress` is the ONE routine that takes host and port out of an
  entry -- the list and `StartTelnetConnect` both ask it. After a library edit the old
  combo text survives ONLY while the link is up to that address (`cskKeepChosen`);
  `Disconnect` calls `ReleaseKeptClusterHost`, because auto-reconnect dials the combo
  text. A connect failure's reason travels on the `cekClosed` event (it was queued as
  `''`) and is logged before the `cekConnectFailed` line.
  `uTelnet.ShowClusterHosts(servers, names, activeName, chosen)` is the half of the
  window's refresh that needs no file (show handler and Preferences' save both run
  it); `uTestClusterHostForm` fills the REAL form's box through it. Preferences
  applies the active cluster's address to `Settings.Telnet.Server` BEFORE the
  refresh (`SaveClusterPanels`, then `SaveStore`) -- the "current server" the list
  is built from is the edited one only because of that order.

- **THE LOGIN IS THE DIALLED CLUSTER'S, NEVER THE ACTIVE ONE'S** (2026-12-21):
  `ChooseSessionCluster`, called by `StartTelnetConnect` for every attempt, copies the
  definition the combo text names (`ClusterForEntry`) into `GSessionCluster`; the login call,
  password and command are read only from there. The globals that held the active cluster's are
  gone, because a switch in the drop-down sent one node's password to another. An address with
  no definition gets the station call and nothing else. "Active" only decides what the
  drop-down starts on.
- **`Disconnect` EMPTIES THE HANDLER'S INPUT BUFFER AND `FLastPending`** (2026-12-21), after the
  reader is joined. The handler outlives the link and Indy calls a CLOSED link connected while
  its buffer holds a byte, so an unread `login: ` made every later connect fail with "Already
  connected"; a kept `FLastPending` hid the next session's identical prompt. Pinned by
  `uTestDXClusterClient.Test_ReconnectAfterAnUnansweredPrompt`.

- **THE COMMANDS MENU IS REBUILT ON EVERY CLICK OF COMMANDS** (issue 404;
  `BuildClusterCommandsMenu`). The file is `cluster_commands.txt` (lower case: the old
  upper-case name never resolved on a case-sensitive file system). Lookup is
  `uClusterCommandsFile`: contest folder, then `WritableSettingsDir`, then `DataDir`;
  **a contest-folder hit that is the `DataDir` file is the install tier** (a default
  Windows install). **ONLY `cluster_commands.txt.sample` IS SHIPPED**: the installer and
  the Unix package never write `cluster_commands.txt`, and one in `DataDir` is a legacy
  operator file, read as before. With no file anywhere the first Commands click of the
  session ASKS (`OfferClusterCommandsSample`, from the button handler, never from
  `BuildClusterCommandsMenu`, which runs at start-up; skipped when `--unattended`); yes
  copies the sample to the settings folder. Edit makes the same copy (from a `DataDir`
  file if there is one, else the sample). Never over an existing file, never written to
  `DataDir` (inside the signed bundle on macOS, a read-only AppImage mount). The two action items sit OUTSIDE the 70-item cap
  with Tags 900 and 901 and their own event (`TelnetFormOnMenuAction`). Below them, only when a
  second `cluster_commands.txt` exists: the one in use, then each one not used
  (`UnusedClusterCommandsFiles`), as gray notices that do nothing.
  **A COMMAND ITEM'S CAPTION IS ONLY A VIEW** (2026-12-05): it is the line as it
  would go out now (`&` doubled). The file's line is `TClusterCommandMenuItem.Template`,
  and the click expands THAT again; never send a caption.
  `uClusterTokens.ComposeClusterCommand` is the one answer for caption and send,
  including the 250-byte limit: a longer command is REFUSED with its length on the console,
  never cut (issue 426), and the file is read by whole lines (`EnumerateTextLinesInFile`).
  **Any KNOWN token with a blank value** stays in braces, blocks the send and is named on
  the console; an unknown token is sent as typed.
  **`{MY_STATE_DISTANCE:200}`** (issue 426, `uStateDistance`) lists the US states within that
  many miles or km (`Log.DistanceMode`; anything but MILES is km) of the resolved grid,
  nearest first, measured to each state's bounding box: a near miss can be listed, a state in
  range is never left out. Alaska is two boxes because it crosses the date line.

- **SPECIAL CALLS** (NY4I, 2026-12-20). A list of calls (`Settings.BandMap.SpecialCalls`, a
  streamed `TStrings`, one `CALL` or `CALL note` per line, empty by default) drawn on a
  filled field in BAND MAP SPECIAL CALL COLOR (role `bmcSpecialCall`, default MAGENTA) with a
  polygon star, in the band map AND the DX cluster console. The leaf is `uSpecialCalls`
  (match, parse, readable-text-by-luminance, star points; pins `uTestSpecialCalls`); the
  program's half is `uSpecialCallStatus` (`SpotIsSpecial`, `ToggleSpecialCall`,
  `PutSpecialCall`, `RemoveSpecialCall`, `PaintSpecialCall`). The three doors that change
  the list tell `AddSpecialCallsObserver`'s observers once each, from `KeepList`. **The Preferences list (DX Cluster >
  Special calls, `NAV_SPECIALCALLS`; indexed for search by hand, being a list) is never
  edited in its cells**: it sorts itself as it is stored, so an open cell editor ended up over
  another station's row, overwrote it, and raised `EGridException` (GUI test, 2026-12-20). Call
  and Note boxes feed it instead. **Matching is on the base call**
  (`uCallSignRoutines.LongestCallPart`, NOT `RootCall`): `N4AF` matches `N4AF/P` and `VE3/N4AF`;
  a call that merely contains an entry does not; no wildcards. **Known limit, pinned not
  fixed:** the first of two equal-length parts wins, so `VE3/K1A` reads as `VE3`.
  **NOTHING IS STORED ON THE SPOT** -- no `TSpotRecord` field (its SizeOf is `bandmap.bin`'s and
  the wire's): the band map computes `FSpecial` beside `FRows` in `RebuildSnapshot`, the console
  decides when the line ARRIVES (`ProcessTelnetLine`) and keeps it on the shared per-kind
  object (`FLineKinds[kind, special]`, still no object per line). Special, dupe and mult stay
  separate: the call field is the special one, the flag block is the dupe/mult one. A special
  call ignores the age ramp; a SELECTED band map cell keeps its selection colours and shows
  the star only. The console locates the call by `uDXSpotParse.SpotLineCallSpan` (the word
  after the first frequency word -- a text rule, not the parser's columns) and draws that row
  in three pieces so the star overwrites no character. **Right-click** (both windows) adds or
  removes the call under the cursor and saves through `SaveSettings` (check its answer); a
  CQ/NEW marker offers nothing. **THE BONUS OPTION** (BAND MAP SPECIAL CALL BONUS STATIONS,
  default OFF) asks ONE routine, `TContestBase.BonusStationStillGives` -- "would the count
  `BonusPoints` pays rise if this contact were logged", so every scope, `CreditsBonusMode` and
  `CountsTowardBonus` apply with no second copy of the rule. Its answers are cached by
  call|band|mode in `uSpecialCallStatus` and dropped by `UpdateSpotsMultiplierStatus`. Main
  thread only; never asked from the radio poll scans. **The note** is a tooltip in both windows
  (`ShowSpecialCallNote`, from OnMouseMove) and a disabled first line in both right-click menus
  (`SpecialCallMenuInfo`). In the console the star stands in the blanks after the call, so the
  columns after it do not move; a call too long for the band map's field has no star. **OPEN, NY4I'S CALL:** special calls
  do NOT bypass BAND MAP MULTS ONLY or the dupe filter -- a special call that is a dupe is
  hidden when dupes are.

## Loading the band map ages it at once (issue 574, 2026-12-26)

`logwind.LoadBandMap` calls `SpotsList.DecrementSpotsTimes` after reading the file. Without it the
spots of the last session stood on the map until the next clock minute and then all left together.
The log line `[BandMap] n saved spots loaded, n of them past the decay time and dropped` says so.

## Open

**`uSpots` `ERangeError` is STILL OPEN** — see the `winter-fd-corpus-crash`
memory. Do not close it from inspection. The routine it named,
`TDXSpotsList.Display`, no longer exists, and the 2026-10-17 conversion to a
list class did not reproduce or explain it.

## The cluster library: identity is an id (issue 514, 2026-12-22)

- **`TClusterDefinition.Id`, and `TRadioConfigStore.ActiveClusterId`.** The one in
  use used to be a name, and Preferences stores the name box on every keystroke,
  so a new cluster whose name passed through the active one's became the active
  one. `ActiveClusterName` is now a view of the id. The file holds both
  (`activeClusterId`, `activeCluster`); a file with the name alone loads to the
  same cluster.
- **A password is filed under `TClusterDefinition.SecretName`**: the id for a new
  cluster, and for one from an older file whatever its `passwordRef` states, for
  good. Never derive it from `Name`. Before, a rename stored the password a second
  time under the new name and left the old vault entry for ever, and with the
  vault locked at start-up it lost the password.
- Two clusters of one name in a file are both kept; the second is renamed
  (`UniqueClusterName`). `AddCluster`'s refusal used to drop it in silence.

## Test assets

`tr4w/test/` carries a **DX cluster capture corpus of 198,979 real lines** and a
mock cluster. **Do not modify the simulator** to make a test pass — it is the
record of what real clusters send.

`.\tr4w\build\Build-Tests.ps1 -Run` covers DX-spot parsing and `uSpotAge`.

## When you touch a window

The band map and telnet windows are **designed LCL forms**. The house rule
applies in full: if you touch it, it leaves native. A control holds its own data;
a handle gets evaluated on sight. And **a converted window loses its translations
silently** — check whether the caption you are typing already exists as a
`TC_`/`RC_` constant.

## Coordinate with

`lcl-ui` (both windows are designed forms) · `multi-op-network` (the other socket
client) · `contest-scoring` (a spot's mult/dupe status) · `i18n` (Telnet is the
clearest case of a caption stranded in the catalogues).
