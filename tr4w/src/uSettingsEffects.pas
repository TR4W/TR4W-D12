(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)
unit uSettingsEffects;
{$I tr4w.inc}

(*
  WHAT HAS TO HAPPEN ON SCREEN WHEN A SETTING CHANGES.

  ------------------------------------------------------------------------
  THIS UNIT IS THE REPLACEMENT FOR crP
  ------------------------------------------------------------------------

  Thirty CFGCA rows carry `crP`, an index into CommandsProcArray, and uCFG's
  own note is blunt about what it is for: the handler is "the ONLY thing that
  repaints for a changed setting".  Without it a setting takes effect at the
  next restart -- AUTO SEND CHARACTER COUNT is the worked example, where the
  arrow beside the call sign field appeared only after one (NY4I, 2026-08-21).

  NY4I, 2026-09-11: *"a property setter can do the side effect, which is better
  than a hook index."*  That is the design, and this unit is the other half of
  it: TSettingsGroup's setters RAISE the change, and this subscribes.

  ------------------------------------------------------------------------
  WHY THIS IS NOT JUST CommandsProcArray WEARING A HAT
  ------------------------------------------------------------------------

  The objection is fair on its face -- a table of settings to side effects has
  been replaced by a routine that branches on settings and does side effects.
  Three things are genuinely different, and each was a real defect class:

  1. IT CANNOT POINT AT THE WRONG HANDLER.  `crP: 1` and `crA: 23` are integers
     typed by hand into a 508-row table, and a wrong one compiles.  That has
     happened: EXTERNAL LOGGER ENABLED carried crA: 23, the WSJT-X
     colorization hook.  A path is a string derived from the property itself.

  2. IT FIRES HOWEVER THE VALUE WAS SET.  The crP handler ran only when
     CheckCommand applied the row, so a config file repainted and a menu
     toggle did not -- which is exactly why the band map form grew its own
     ToggleAndRepaint helper, hand-writing the repaint the table would have
     done.  Two spellings of one rule, and they can disagree.  A setter has
     one.

  3. IT IS ONE PLACE, AND IT NAMES WHAT IT DOES.  `crP: 1` is a number whose
     meaning is in another file.

  ------------------------------------------------------------------------
  THE RULE FOR ADDING TO IT
  ------------------------------------------------------------------------

  MATCH A GROUP, NOT A SETTING, wherever the whole group shares one effect.
  All eight band map filters redraw the band map, so the arm below tests the
  prefix and there are no eight cases to keep in step with eight properties.
  Reach for an exact path only where one setting in a group genuinely differs.

  THE SETTER MUST REPORT THE CHANGE, or the arm is dead and nothing says so:
  uTestLiveSettings reads this unit and fails on one that does not.

  AND NOTHING HERE MAY ASSUME ITS WINDOW EXISTS.  Every seam this unit calls is
  a procedure variable that is nil until the form opens, so a setting changed
  with the band map closed is a no-op rather than a fault.  That is not
  defensive coding: config load happens before any window is created.
*)

interface

(* SUBSCRIBE TO THE TOKEN SETTINGS, BEFORE ANY CONFIG IS READ.

  The fourteen ckList commands that left CFGCA are stored as tokens, and the
  ordinal the contest engine reads is assigned when the token is SET -- which
  is exactly when the row was applied, and no other time.

  IT CANNOT WAIT FOR InstallSettingsEffects, which is called AFTER every config
  read so that a load does not raise hundreds of repaints. A token read from a
  contest .cfg would then be stored and never applied: the corpus showed that
  as "unhandled ActiveExchange 0 (contest \"\")" across all 24 sets.

  The repaint arms stay quiet until InstallSettingsEffects flips the gate;
  this shuts it, which only a test that ran InstallSettingsEffects needs. *)
procedure InstallTokenEffects;

(* Subscribe to the settings model.  Called once, from the startup sequence in
  uProgramMain, AFTER the settings are loaded -- assigning it earlier would
  repaint for every value the load assigns, against windows that do not exist
  yet. *)
procedure InstallSettingsEffects;

(* THE YCCC BOX STARTS SWITCHING RADIOS if YCCC SO2R ENABLE is on, and from here on
  follows the setting. Once, late in the start-up. Before it a change opens nothing,
  so a unit test that ticks the box in Preferences leaves the real one alone. *)
procedure StartYcccSwitching;

(* VC'S AlertColor FROM ITS SPELLING; one that is not in the palette, or is
  blank, changes nothing. The effect of ALERT COLOR, and what start-up calls
  with the stored value before New Contest opens, when there are no settings
  yet (uTR4WConfigFile.StartupAlertColor). *)
procedure ApplyAlertColorToken(const aToken: string);

(* ReplayContestStatements IS GONE (M10 S2, 2026-10-14). It replayed the
  seven contest tokens an operator had stated -- QSO POINT METHOD, EXCHANGE
  RECEIVED, the four multipliers and INITIAL EXCHANGE -- after set-up. Those
  settings are retired (uCFG.RETIRED_COMMANDS, NY4I's Q4 ruling): the
  contest's class decides them, so there is nothing left to replay. *)

implementation

uses
   SysUtils,
   (* FIRST ON PURPOSE (issue 487): a later unit in this list wins a name
     clash, so these two big TRDOS units can shadow nothing the arms below
     already call. They are here for ApplySavedCWEnable, ApplySavedCodeSpeed
     and SetStereoPinState only. *)
   LogCW,
   uDupesheet,     (* ClearAltD *)
   LogSubs1,       (* SwapActiveRadio *)
   LogK1EA,        (* ActiveRadio *)
   uYCCCSO2R,      (* YCCCHeadphoneRulesChanged, YCCCOpen *)
   LogSubs2,
   LogCfg,         (* StartCWSessionFromSettings *)
   uSettingsModel,
   FContest,       // RecalculateMyCountryContinentAndZoneNew
   VC,             (* the token spelling tables -- the contest engine
                     owns these, the settings hold the token, and this is
                     where one becomes the other *)
   uContestBase,   (* ContestCountryMode -- the CONTEST arm's country
                     list, the contest's answer since M11 S4 *)
   uContestFactory, (* ActiveContest -- the same *)
   uOpenLogExchange, (* HoldOrReleaseStation *)
   LogDupe,        // SingleBand
   uCTYDAT,        (* CTY.ctyCountryMode -- which country list CTY.DAT
                     resolves against, set by the CONTEST arm *)
   PostUnit,       // Contest -- the active contest (a registry handle)
   uContestNames,  (* TryContestFromName -- the CONTEST arm's resolver *)
   uAppLogger,     (* logger *)
   LogWind,        (* Settings.My.Call -- the callsign the derivation starts
                     from; DispalayLogGridLines; DisplayInsertMode *)
                   // DisplayInsertMode, the INS/OVR panel;
                   // DisplayCodeSpeed, which is also the DVK's state panel;
                   // and UpadateAutoSend
   LogEdit,        (* VisibleLog.ShowRemainingMultipliers -- was
                     CommandsProcArray[2] *)
   LogStuff,       // AutoQSLCount -- the countdown this interval re-seeds
   uStations,      // SetStationsCallsignMask -- was CommandsProcArray[12]
   uRemMults,      // UpdateRemainingMultsWindows -- was CommandsProcArray[9]
   uNet,           // SetComputerName -- announce the name to the other position
   uBandMapView,   // BandMapRefresh -- the band map's own view seam
   uColumnHeaders, (* ApplyColumnHeadersToOpenWindows -- NO COLUMN HEADER;
                     RebuildLogColumnsInOpenWindows -- QTC ENABLE *)
   uMacAppearance, // ApplyMacAppearance -- light or dark windows on macOS
   MainUnit,       // SetColumnsWidth, ApplyMinitourSetting and the like
   uBackupCopyService, (* BackupCopyDestinationChanged -- the new folder is
                         probed *)
   uMmttyLink,     (* MmttyLinkUpdatePorts -- DIGITAL MMTTY OWNS PTT PORT *)
   uDigitalEngineSelect; (* ApplyDigitalEngineSetting -- DIGITAL ENGINE *)

const
   (* The property path prefix that names a group.  Spelled once, here, and
     compared with the dot attached so a future group called 'BandMapExtra'
     cannot match it by accident. *)
   BAND_MAP = 'BandMap.';

   (* HF / VHF / WARC.  These reach the band map too -- two of the three
     carried the same crP: 1 -- but they are not display filters, so they are
     their own group and get their own arm rather than being folded in. *)
   BANDS = 'Bands.';

   (* AN EXACT PATH, NOT A GROUP, and the header above says when to reach
     for one: where a single setting in a group genuinely differs. QSY
     INACTIVE RADIO carried crP:1, the band map redraw; the other six SO2R
     settings repaint nothing, so matching the group would repaint for all
     of them. *)
   QSY_INACTIVE_RADIO = 'So2r.QsyInactiveRadio';

   (* TWO RADIO MODE GOING OFF ON RADIO 2 (issue 538): Alt-R is refused with the
     mode off, so the operator could not leave. Radio 1 becomes active, however
     the mode went off. *)
   TWO_RADIO_MODE = 'So2r.TwoRadioMode';

   (* THE DERIVED STATION FACTS. Country, continent and zone are computed
     from the callsign unless the operator has stated one, and changing any
     of them has to re-run that -- which is what AdditionalProcsArray slots 8
     (MY COUNTRY) and 21 (MY ZONE) did.

     STARTUP DOES NOT NEED THIS and deliberately does not get it: this unit
     is installed after every config file is read, and FCONTEST's own
     SetUpContest calls the same routine once the contest is known. What is
     left for here is the case the hook index could never cover properly --
     a value changed from Preferences, mid-session. *)
   MY_GROUP   = 'My.';
   MY_COUNTRY = 'My.Country';
   MY_ZONE    = 'My.Zone';

   (* THE CALLSIGN IS WHAT THE OTHER THREE ARE DERIVED FROM, so changing it
     re-runs the same derivation. That was AdditionalProcsArray slot 14. *)
   MY_CALL    = 'My.Call';

   (* THE TWO crP REDRAWS THAT CAME WITH THE VC.pas SETTINGS.

     Both are exact paths and both are single settings in their group, so
     there is nothing to match a prefix against: their groups hold one
     property each.

     NEITHER ASSUMES ITS WINDOW EXISTS. SetStationsCallsignMask returns
     immediately when the Stations form is nil, and SetRemMultsColumnWidth
     -- which UpdateRemainingMultsWindows calls -- asks RemMultsForm for the
     form and does nothing when it gets nil. *)
   STATIONS_CALLSIGNS_MASK = 'Stations.CallsignsMask';
   CONTEST_NAME            = 'Contest.Name';
   BAND                    = 'Contest.Band';
   CONTEST_TOKEN           = 'Contest.ContestToken';
   INITIAL_EXCHANGE_CURSOR_POS = 'Contest.InitialExchangeCursorPos';
   (* Issue 391: FCONTEST applies it over the contest's choice. *)
   INITIAL_EXCHANGE_SOURCE = 'Contest.InitialExchangeSource';
   (* Issue 460: uDigitalEngineSelect installs the engine it names. *)
   DIGITAL_ENGINE          = 'Digital.SelectedEngine';
   (* The fldigi engine reads these when it is BUILT, so a change after the
     engine exists (the file loads Engine first) rebuilds it. *)
   DIGITAL_FLDIGI_HOST     = 'Digital.FldigiHost';
   DIGITAL_FLDIGI_PORT     = 'Digital.FldigiPort';
   (* 2026-12-17: MMTTY reads its port names from the shared memory; a change
     while it runs is written there and announced with RXM_UPDATECOM. *)
   DIGITAL_MMTTY_OWNS_PTT  = 'Digital.MmttyOwnsPttPort';
   MODE                = 'Contest.Mode';
   MY_CONTINENT            = 'Contest.MyContinent';
   QSL_MODE                = 'Contest.QslMode';
   SINGLE_BAND_SCORE       = 'Contest.SingleBandScore';
   ALERT_COLOR             = 'MainWindow.AlertColor';
   SHOW_DOMESTIC_NAME      = 'RemainingMults.ShowDomesticName';
   REMAINING_MULT_DISPLAY  = 'RemainingMults.DisplayMode';
   (* BAND MAP WORKED MULT LIMIT and COLOR reach the remaining-multiplier
     windows too (issue 357): a cell's backup state is stored at the rebuild
     and drawn in that colour. *)
   BAND_MAP_WORKED_MULT_LIMIT = 'BandMap.WorkedMultLimit';
   BAND_MAP_WORKED_MULT_COLOR = 'BandMap.WorkedMultColor';
   (* INSERT OR OVERWRITE, shown on a panel of the main window. crP: 8,
     DisplayInsertMode.

     THIS ARM IS WHY THE Alt-MENU TOGGLE USED TO GO THE LONG WAY ROUND. The
     hook ran only when CheckCommand applied the row, so MainUnit's menu item
     called InvertBooleanCommand -- a scan of CFGCA for the row whose address
     matched the global -- purely to get the panel repainted. The setter
     raises the change however the value arrives, so that routine is gone. *)
   INSERT_MODE = 'CallWindow.InsertMode';

   (* THIS POSITION'S NAME, which the other positions display. crP: 6,
     SetComputerName, which sends a station-status packet. It is a no-op on a
     station with no network link, which is every single-operator one. *)
   COMPUTER_NAME = 'Computer.Name';

   (* THE WSJT-X SERVER HAS NO ARM HERE (issue 487). Three stood here and none
     ever ran: the group's setters raise nothing. They must not start to --
     a Save writes on/off, port and group one after another, and each would open a
     socket. Preferences and the setup wizard call TWSJTXServer.ApplySettings
     once, when they save. *)

   (* NOR HAS THE N1MM LOG LISTENER, for the same reason (issue 528): Preferences
     calls N1MMLogListenerApply when it saves. *)

   (* THE LOG GRID'S LINES, crP: 3. An exact path: NO BORDER and NO CAPTION
     are read when a window is BUILT, so matching the group would call a
     redraw for settings that have no run-time effect at all. *)
   SHOW_GRIDLINES = 'MainWindow.ShowGridlines';

   (* THE HEADING ROW OF THE LOG GRIDS AND OF THE NETWORK AND STATIONS
     LISTS (issue 352). Read when each is built, and re-applied here to
     whatever is open, so the change shows without a restart. *)
   NO_COLUMN_HEADER = 'MainWindow.NoColumnHeader';

   (* THE CONTEST TIME LEFT PANEL (issue 243). Hidden or shown again on Save,
     without a restart; whether the contest counts down at all was decided
     once at set-up and is not re-read here. *)
   SHOW_CONTEST_TIME_LEFT = 'MainWindow.ShowContestTimeLeft';

   (* LIGHT OR DARK WINDOWS ON macOS (issue 408), at once on Save. Nothing
     happens on Windows or Linux. *)
   MAC_APPEARANCE = 'Display.MacAppearance';

   (* THE MINITOUR ROW (issue 484): shown or hidden, the quick-command panel
     narrowed or widened, and the bar's scale set, as the duration changes --
     from Preferences, a peer or the log's stored rows. *)
   MINITOUR_DURATION = 'Contest.MinitourDuration';

   (* ISSUE 487: A SAVED CW VALUE REACHES THE SESSION. These three have a
     SESSION value the operator changes on purpose (Alt-K, the speed keys,
     CW SPEED SYNC, the stereo key) and which is never saved; a CHANGE of the
     setting -- Preferences, Alt-P, a .cfg read mid-session -- is pushed into
     it here. The startup values are LogCfg's copies, made before this gate
     opens. CW TONE needs no arm: LogCW.CWToneNow reads the setting. *)
   CW_ENABLE          = 'Cw.Enable';
   CW_CODE_SPEED      = 'Cw.CodeSpeed';
   CW_STEREO_PIN_HIGH = 'Cw.StereoPinHigh';
   YCCC_SO2R_ENABLE   = 'Yccc.So2rEnable';
   YCCC_HEADPHONE_LATCH = 'Yccc.HeadphoneLatch';
   YCCC_SPLIT_STEREO  = 'Yccc.SplitStereo';

   (* THE LOG'S QTC COLUMN follows this one, and not the contest (issue 487). *)
   QTC_ENABLE = 'Qtc.Enable';

   (* THE CALL HISTORY FILE, read again when either setting changes while the
     contest runs: turning USE CALL HISTORY FILE on takes effect at once, with
     no restart. *)
   USE_CALL_HISTORY_FILE = 'Contest.UseCallHistoryFile';
   CALL_HISTORY_FILENAME = 'Contest.CallHistoryFilename';

   (* THE NEXT SERIAL NUMBER ON SCREEN, crP: 5. The panel shows what will
     be sent, and whether an abandoned QSO gives its number back changes
     that -- so the display has to follow the setting rather than wait
     for the next QSO. *)
   AUTO_QSO_NUMBER_DECREMENT = 'Operating.AutoQsoNumberDecrement';

   (* The code-speed panel doubles as the DVK's state in phone mode --
     'DVK ON', 'DVK OFF', or 'DVK Dis.' when the keyer is switched off. *)
   DVK_ENABLE = 'Dvk.Enable';

   (* AutoSendEnable is DERIVED from the count and is also toggled from the
     keyboard, so the derivation has to run whenever the count changes. *)
   AUTO_SEND_CHARACTER_COUNT = 'Cw.AutoSendCharacterCount';

   (* AutoQSLCount is the live countdown; this is what it reloads from, so
     changing it re-seeds the counter. *)
   AUTO_QSL_INTERVAL = 'Message.AutoQslInterval';

   (* BACKUP DESTINATION: a new folder is probed at once, off the main thread,
     and the old folder's state is dropped (issue #98 step 2). Startup does not
     need this -- uProgramMain starts the copier with the loaded value. *)
   BACKUP_DESTINATION = 'Log.BackupDestination';


var
   GYcccStarted: boolean = False;

procedure ApplyYcccSwitching;
begin
   if (not GYcccStarted) or (Settings.Yccc.So2rEnable = YCCCSwitchingWanted) then
      begin
      Exit;
      end;
   if not Settings.Yccc.So2rEnable then
      begin
      YCCCCloseForSwitching;
      Exit;
      end;
   logger.Info('Opening YCCC SO2R box');
   if not YCCCOpen then
      begin
      logger.Warn('YCCC SO2R box not found or failed to open');
      end;
   (* Radio 2 may be active already. Also when the box is not there: one that comes
     later is told this. It opens with stereo off, whatever STEREO PIN HIGH says
     (issue 487). *)
   YCCCSetActiveRadio(Integer(ActiveRadio));
   SetStereoPinState(StereoPinState);
end;

procedure StartYcccSwitching;
begin
   GYcccStarted := True;
   ApplyYcccSwitching;
end;

function InGroup(const aPath, aPrefix: string): boolean;
begin
   (* Case-insensitive: a path is built from Pascal identifiers, and Pascal
     does not distinguish their case.

     UnicodeSameText, NOT SameText.  This unit compiles with String =
     UnicodeString and SysUtils.SameText takes AnsiString, so the plain name
     narrows BOTH arguments at the call -- two of the conversions the build
     counts, for a comparison of two ASCII identifiers that can never lose a
     character.  Harmless here and still worth spelling correctly: the ceiling
     is a ratchet, and a conversion admitted because "this one is fine" is how
     it stops meaning anything. *)
   Result := UnicodeSameText(Copy(aPath, 1, Length(aPrefix)), aPrefix);
end;



var
   (* FALSE until InstallSettingsEffects runs, which is after every config read
     and before the windows are built. The TOKEN arms do not look at it -- they
     must run during the load, where the rows used to. *)
   GEffectsLive: boolean = False;
(* ONE TOKEN, ONE TABLE, ONE INDEX -- the ckList arm of CheckCommand, lifted.

  It was written for the four multiplier modes, which retired at M10 S2; the
  token arms that remain are separate enums with separate spelling tables,
  so the only thing they share is the RULE: find the token in the table and
  assign its index. Writing it once per arm would be that many chances to
  differ.

  STRINGS THROUGHOUT, NOT A Pointer AND A LENGTH. The first version of this
  took `aTable: Pointer` and called TF.GetValueFromArray, because the tables
  were still PAnsiChar -- NY4I asked why, and the answer was that I had
  bridged instead of converting. The tables are string arrays now: an open
  array carries its own bounds, so the aHigh parameter is gone too, and a
  wrong length can no longer walk off the end.

  THE TARGET IS STILL A Byte POINTER, and that one is real: the four globals
  are four DIFFERENT enum types, so there is no single typed reference that
  can name them all. It is the ordinal that is assigned, exactly as
  ListParamArray's lpVar did. *)
procedure ApplyMultiplierToken(const aToken: string;
                               const aTable: array of string;
                               const aTarget: PByte);
var
   i: integer;
   token: string;
begin
   token := Trim(aToken);
   if token = '' then
      begin
      Exit;
      end;

   for i := 0 to High(aTable) do
      begin
      if UnicodeSameText(aTable[i], token) then
         begin
         (* UNKNOWN LEAVES THE VALUE ALONE, which is why this assigns inside
           the match rather than after the loop: a token the table does not
           have must not become some other multiplier mode and silently
           rescore the contest. *)
         aTarget^ := Byte(i);
         Exit;
         end;
      end;
end;

procedure ApplyAlertColorToken(const aToken: string);
var
   i: tr4wColors;
begin
   for i := Low(tr4wColorsSA) to High(tr4wColorsSA) do
      begin
      if UnicodeSameText(tr4wColorsSA[i], Trim(aToken)) then
         begin
         AlertColor := i;
         Break;
         end;
      end;
end;

(* THE TOKEN ARMS -- the half of SettingChanged that turns a token into the
  ordinal the engine reads, and that must run during a config load.

  ITS OWN PROCEDURE SINCE M2 (2026-10-01), when contest set-up replayed a
  stated contest token through exactly this code. That replay went with the
  seven retired contest settings at M10 S2; the split is kept because it
  still separates the arms that must run during a config load from the
  repaints gated on GEffectsLive. *)
procedure ApplyTokenSetting(const aPath: string);
var
   chosen: TContestHandle;   // the CONTEST arm's answer
begin
   (* THE TEN ckList TOKENS, each assigning the ordinal its row assigned.
     ApplyMultiplierToken is named for the four it was written for; what it
     does is the ckList arm -- find the token, assign the index -- and that is
     the same rule for all fourteen. *)
   if UnicodeSameText(aPath, BAND) then
      begin
      ApplyMultiplierToken(Settings.Contest.Band, BandStringsArrayWithOutSpaces,
                           @ActiveBand);
      end;

   if UnicodeSameText(aPath, CONTEST_TOKEN) then
      begin
      (* THE CONTEST IS RESOLVED BY THE ONE RESOLVER OF A CONTEST NAME, NOT
        BY ITS POSITION IN ContestTypeSA (Q108 S2, design 8.2u). This was
        ApplyMultiplierToken over ContestTypeSA, writing the matched index
        through PByte(@Contest) -- an untyped write the compiler could not
        check, and a lookup that a contest registered by id alone could
        never match, so choosing one would silently NOT select it.
        TryContestFromName matches a current id exactly as that loop did
        (trimmed, case-insensitive), and a legacy name as well.
        UNKNOWN STILL LEAVES Contest ALONE, as the loop did. *)
      if TryContestFromName(Settings.Contest.ContestToken, chosen) then
         begin
         Contest := chosen;
         end;
      (* AND THE CONTEST IS SET UP. This was the row's crA: 1 hook, F_CONTEST,
        and it is not a repaint: FoundContest chooses the exchange, the
        multipliers, the domestic file and the scoring for the whole contest.
        Dropping it left ActiveExchange at zero and the Cabrillo writer
        emitting ERROR markers -- the corpus caught it within one run.

        FoundContest TAKES THE SPELLING, not the ordinal, exactly as the hook
        passed it the config line's own CMD. *)
      FoundContest(ShortString(AnsiString(Settings.Contest.ContestToken)));

      (* F_CONTEST called F_DX_MULTIPLIER straight after, because choosing a
        contest chooses a DX multiplier mode and CTY.DAT has to be told which
        country list that means.

        THE ONLY COPY NOW, AND IT MUST STAY (M10 S2). The DX MULTIPLIER arm
        that repeated these lines retired with the setting; this one is a
        contest SET-UP rule -- the class's DX multiplier, as FoundContest just
        resolved it into the session, chooses the country list (plan F5).

        THE CONTEST ANSWERS IT (M11 S4, 2026-10-14). This was
        `ContestSession.DXMult in [the six ARRL kinds]`, the session's DX
        kind read after FoundContest had resolved it; it is the class's
        TContestBase.CountryMode now, which asks the station the same
        CurrentStation snapshot FoundContest handed DescribeSession (MY CALL's
        country was derived at FoundContest's head, before either). Still
        here, straight after FoundContest -- its only live caller -- so the
        order is unchanged. *)
      CTY.ctyCountryMode := ContestCountryMode(ActiveContest(Contest));

      (* THE OTHER STATIONS ARE TOLD WHICH CONTEST THIS ONE IS ON NOW (network
        protocol 2). THIS ARM IS EVERY WAY THE CONTEST CHANGES -- the CONTEST
        setting from Preferences, a config or a new log's database, and a
        peer's CONTEST command -- and it holds the only live call of
        FoundContest. Last, after the set-up above, so the announcement names
        the contest the station is really on. Nothing happens unless a link is
        up. *)
      NetContestChanged;
      end;

   if UnicodeSameText(aPath, INITIAL_EXCHANGE_CURSOR_POS) then
      begin
      ApplyMultiplierToken(Settings.Contest.InitialExchangeCursorPos, IECursorPosTypeStringArray,
                           @InitialExchangeCursorPos);
      end;

   (* INITIAL EXCHANGE SOURCE -- issue 391. ABOVE THE GEffectsLive GATE: the
     contest log replays its stored rows AFTER the CONTEST set-up, so the
     override must reach the session during the load, not only from
     Preferences. FCONTEST is the one place it is applied. *)
   if UnicodeSameText(aPath, INITIAL_EXCHANGE_SOURCE) then
      begin
      ApplyInitialExchangeSource;
      end;

   (* DIGITAL ENGINE -- issue 460. ABOVE THE GATE: it touches no window, and
     the startup load must select the engine the file names. *)
   if UnicodeSameText(aPath, DIGITAL_ENGINE)      or
      UnicodeSameText(aPath, DIGITAL_FLDIGI_HOST) or
      UnicodeSameText(aPath, DIGITAL_FLDIGI_PORT) then
      begin
      ApplyDigitalEngineSetting;
      end;

   (* DIGITAL MMTTY OWNS PTT PORT.  Nothing is linked yet at start-up (the
     update then returns False and the launch writes the ports itself); with
     MMTTY running it rewrites comName / RadioName and sends RXM_UPDATECOM. *)
   if UnicodeSameText(aPath, DIGITAL_MMTTY_OWNS_PTT) then
      begin
      MmttyLinkUpdatePorts(Settings.Digital.MmttyOwnsPttPort);
      end;

   if UnicodeSameText(aPath, MODE) then
      begin
      ApplyMultiplierToken(Settings.Contest.Mode, ModeStringArray,
                           @ActiveMode);
      end;

   if UnicodeSameText(aPath, MY_CONTINENT) then
      begin
      (* MyContinentIsSet says that a continent was STATED, which is what stops
        RecalculateMyCountryContinentAndZone from deriving one. NONE and ''
        state nothing (issue 604): a stated continent goes back to the
        callsign's, as the country and the zone do (issues 533, 530); one that
        was derived stays. *)
      if (Trim(Settings.Contest.MyContinent) = '') or
         UnicodeSameText(Trim(Settings.Contest.MyContinent),
                         ContinentTypeSA[UnknownContinent]) then
         begin
         if MyContinentIsSet then
            begin
            MyContinentIsSet := False;
            MyContinent := UnknownContinent;
            end;
         end
      else
         begin
         ApplyMultiplierToken(Settings.Contest.MyContinent, ContinentTypeSA,
                              @MyContinent);
         MyContinentIsSet := True;
         end;
      end;

   if UnicodeSameText(aPath, QSL_MODE) then
      begin
      ApplyMultiplierToken(Settings.Contest.QslMode, ParameterOkayModeTypeStringArray,
                           @ParameterOkayMode);
      end;

   if UnicodeSameText(aPath, SINGLE_BAND_SCORE) then
      begin
      ApplyMultiplierToken(Settings.Contest.SingleBandScore, BandStringsArrayWithOutSpaces,
                           @SingleBand);
      end;

   (* THE ALERT COLOUR, token -> ordinal. Same shape as the token arms
     above: the setting holds the operator-facing spelling, VC keeps the enum,
     and this is the one place that joins them. Sits with the token arms, ABOVE
     the GEffectsLive gate, because it must apply during a config read -- the
     colour is wanted before anything is drawn. *)
   if UnicodeSameText(aPath, ALERT_COLOR) then
      begin
      ApplyAlertColorToken(Settings.MainWindow.AlertColor);
      end;
end;

procedure SettingChanged(const aPath: string);
begin
   ApplyTokenSetting(aPath);

   (* EVERYTHING BELOW REPAINTS, RECALCULATES OR TOUCHES A WINDOW, and none of
     it can run during the config load: the windows do not exist yet and the
     load assigns hundreds of values. The token arms above are the exception
     and deliberately sit before this gate. *)
   if not GEffectsLive then
      begin
      Exit;
      end;

   if UnicodeSameText(aPath, TWO_RADIO_MODE) then
      begin
      if (not Settings.So2r.TwoRadioMode) and (ActiveRadio = RadioTwo) then
         begin
         SwapActiveRadio;
         end;
      (* With radio 1 active already, the last message may still have been one
        for radio 2 (issue 546): with one radio nothing is keyed there. *)
      if not Settings.So2r.TwoRadioMode then
         begin
         ReturnKeyersToActiveRadio;
         (* AND THE CALL WAITING FOR THE OTHER RADIO GOES, box and all: the
           space bar would still have swapped radios to it. *)
         if (DupeInfoCall <> '') or (DupeInfoCallWindowState <> diNone) then
            begin
            tClearDupeInfoCall;
            ClearAltD;
            end;
         end;
      Exit;
      end;

   if UnicodeSameText(aPath, MY_COUNTRY) or UnicodeSameText(aPath, MY_ZONE)
      or UnicodeSameText(aPath, MY_CALL)
      or (UnicodeSameText(aPath, MY_CONTINENT) and (not MyContinentIsSet)) then
      begin
      (* The routine reads the WasSet flags itself, so a stated value is
        looked up and an unstated one is derived. Passing the callsign is
        what it needs to derive FROM. *)
      RecalculateMyCountryContinentAndZoneNew(UTF8Encode(Settings.My.Call));
      end;

   (* The open log goes on with the exchange it was opened with (issues 535 and
     592), whichever of the station's values changed. After the country and the
     continent are what they will be. *)
   if (Pos(MY_GROUP, aPath) = 1) or UnicodeSameText(aPath, MY_CONTINENT) then
      begin
      HoldOrReleaseStation;
      end;


   if UnicodeSameText(aPath, CONTEST_NAME) then
      begin
      (* THE TITLE IS BUILT FROM THE NAME, so a changed name leaves a stale
        title.  This was CFGCA's crA hook F_CONTEST_NAME, which fired only
        when a CONFIG LINE set the name -- so a contest loaded any other way
        kept whatever title was there.  A setter runs however it was set. *)
      SetContestTitle;
      end;

   if UnicodeSameText(aPath, STATIONS_CALLSIGNS_MASK) then
      begin
      (* THE FILTER CHANGED, so the list on screen no longer matches it.
        This was CommandsProcArray[12], and it rebuilds the column from the
        callsigns the program holds rather than re-reading anything. *)
      SetStationsCallsignMask;
      end;

   if UnicodeSameText(aPath, REMAINING_MULT_DISPLAY) then
      begin
      (* WHETHER A WORKED MULTIPLIER IS ERASED OR HIGHLIGHTED changes what
        those windows hold, not just how wide they are. This was
        CommandsProcArray[2].

        THROUGH THE INSTANCE. That table holds
        `@EditableLog.ShowRemainingMultipliers` -- the address of a method on
        an old-style object TYPE, with no instance -- and every other caller
        in the tree says VisibleLog, which is the one instance there is. *)
      VisibleLog.ShowRemainingMultipliers;
      end;

   if UnicodeSameText(aPath, BAND_MAP_WORKED_MULT_LIMIT) or
      UnicodeSameText(aPath, BAND_MAP_WORKED_MULT_COLOR) then
      begin
      (* WHICH CELLS WANT A BACKUP, AND THEIR COLOUR (issue 357). The state
        is decided at the rebuild, and the rebuild's EndUpdate repaints the
        grid, so one rebuild answers both. The band map's own redraw is the
        BAND_MAP group arm below. *)
      VisibleLog.ShowRemainingMultipliers;
      end;

   if UnicodeSameText(aPath, ALERT_COLOR) then
      begin
      (* THE ALERT COLOUR ON SCREEN NOW (2026-11-26, the Preferences Colors
        page offers it). The token arm above set VC's ordinal; the sweep
        repaints the elements that read it -- a disconnected radio's name and
        frequency and an inhibited PTT box. The entry status panel reads it at
        each show (uMainForm.ShowEntryStatus). *)
      RefreshMainWindowElementColors;
      end;

   if UnicodeSameText(aPath, SHOW_DOMESTIC_NAME) then
      begin
      (* A COLUMN WIDTH, not a caption: showing the domestic multiplier's
        name needs the wider prefix column. This was CommandsProcArray[9]. *)
      UpdateRemainingMultsWindows;
      end;

   if UnicodeSameText(aPath, INSERT_MODE) then
      begin
      DisplayInsertMode;
      end;

   if UnicodeSameText(aPath, AUTO_QSL_INTERVAL) then
      begin
      (* This was F_AUTO_QSL_INTERVAL, crA: 6. *)
      AutoQSLCount := Settings.Message.AutoQslInterval;
      end;

   if UnicodeSameText(aPath, AUTO_SEND_CHARACTER_COUNT) then
      begin
      (* This was CommandsProcArray[4]. *)
      UpadateAutoSend;
      end;

   if UnicodeSameText(aPath, DVK_ENABLE) then
      begin
      (* This was CommandsProcArray[7], and the panel it repaints is the one
        that shows the code speed on CW and the DVK's state on phone. The
        routine guards on the main window itself, the way DisplayInsertMode
        does -- a setting can be applied before any window exists. *)
      DisplayCodeSpeed;
      end;

   if UnicodeSameText(aPath, COMPUTER_NAME) then
      begin
      SetComputerName;
      end;

   if UnicodeSameText(aPath, BACKUP_DESTINATION) then
      begin
      BackupCopyDestinationChanged;
      end;

   if UnicodeSameText(aPath, QTC_ENABLE) then
      begin
      SetColumnsWidth;
      RebuildLogColumnsInOpenWindows;
      end;

   if UnicodeSameText(aPath, AUTO_QSO_NUMBER_DECREMENT) then
      begin
      DisplayNextQSONumber;
      end;

   if UnicodeSameText(aPath, SHOW_GRIDLINES) then
      begin
      (* DispalayLogGridLines reads the property itself, which is why the
        call takes no argument; it no longer touches the log's height
        (2026-11-21). It is
        safe before any window exists: the grid accessor it reaches is a
        no-op while the form is nil. *)
      DispalayLogGridLines;
      end;

   if UnicodeSameText(aPath, NO_COLUMN_HEADER) then
      begin
      (* Every TLogGrid on an open form and the two list views; a window not
        built yet reads the setting when it is. *)
      ApplyColumnHeadersToOpenWindows;
      end;

   if UnicodeSameText(aPath, MAC_APPEARANCE) then
      begin
      ApplyMacAppearance(Settings.Display.MacAppearance);
      end;

   if UnicodeSameText(aPath, SHOW_CONTEST_TIME_LEFT) then
      begin
      (* MainUnit's: a ShowElement and one refresh, no log read, and safe
        before the window or the contest exists. *)
      ApplyContestTimeLeftSetting;
      end;

   if UnicodeSameText(aPath, CW_ENABLE) then
      begin
      ApplySavedCWEnable;
      end;

   if UnicodeSameText(aPath, CW_CODE_SPEED) then
      begin
      ApplySavedCodeSpeed;
      end;

   if UnicodeSameText(aPath, CW_STEREO_PIN_HIGH) then
      begin
      SetStereoPinState(Settings.Cw.StereoPinHigh);
      end;

   if UnicodeSameText(aPath, MINITOUR_DURATION) then
      begin
      (* MainUnit's: safe before the window exists, and it never clears a
        sheet -- only the minute tick starts a tour. *)
      ApplyMinitourSetting;
      end;

   if UnicodeSameText(aPath, USE_CALL_HISTORY_FILE) or
      UnicodeSameText(aPath, CALL_HISTORY_FILENAME) then
      begin
      (* A no-op until the contest's own open has loaded the file, and off the
        main thread. *)
      ReloadCallHistoryIfOpen;
      end;

   if UnicodeSameText(aPath, YCCC_SO2R_ENABLE) then
      begin
      ApplyYcccSwitching;
      end;

   if UnicodeSameText(aPath, YCCC_HEADPHONE_LATCH) or
      UnicodeSameText(aPath, YCCC_SPLIT_STEREO) then
      begin
      YCCCHeadphoneRulesChanged;
      end;

   if InGroup(aPath, BAND_MAP) or InGroup(aPath, BANDS)
      or UnicodeSameText(aPath, QSY_INACTIVE_RADIO) then
      begin
      (* A VIEW change: the filter moved, the list of spots did not.  The form
        coalesces these, so calling it per property is not per-frame work even
        when a whole group is assigned at once. *)
      if Assigned(BandMapRefresh) then
         begin
         BandMapRefresh;
         end;
      end;
end;


procedure InstallTokenEffects;
begin
   (* The same handler; what changes is the gate. *)
   GEffectsLive := False;
   (* Nothing would let a held value go from here on. *)
   ForgetOpenLogExchange;
   Settings.OnChanged := @SettingChanged;
end;

procedure InstallSettingsEffects;
begin
   Settings.OnChanged := @SettingChanged;
   (* ISSUE 487: ReadInConfigFile copied the three CW values into the session,
     and then the contest log replayed its own CODE SPEED, CW ENABLE or STEREO
     PIN HIGH while the arms below the gate were still off. Copied again as the
     gate opens, so no change falls between the copy and the push. *)
   StartCWSessionFromSettings;
   (* FROM HERE THE REPAINT ARMS RUN TOO. *)
   GEffectsLive := True;
end;

end.
