{
 Copyright Larry Tyree, N6TR, 2011,2012,2013,2014,2015.

 This file is part of TR4W    (TRDOS)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W.  If not, see
 <http: www.gnu.org/licenses/>.
 }
unit LogEdit;
{$I ..\tr4w.inc}

{ This unit contains the object EditableLog.  }

{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,   // Config -- migrated settings
  SysUtils,
  utils_text,
  uCallSignRoutines,
  uCTYDAT,
  uMults,
  uCallsigns,
  Tree,
  TF, uWarningBox,
  VC,
  (* Messages: named, used nowhere (2026-09-08). *)
  LogWind,
  LogDupe,
  LogStuff,
  ZoneCont,
  //Country9,
  LogCW,
  LOGDVP,
  LogDom,
  LogK1EA,
  LogGrid,
  LogNet,
  LogSCP,
  LogRadio,
  (* LCLType, not Windows: this unit took exactly three things from it --
    SW_SHOWNORMAL, SW_HIDE and SW_HIDE again -- and LCLType declares all of
    them for every widget set. Measured by removing the import and reading
    the compiler, not by grepping: wsprintfBuffer LOOKS Win32 and is TR4W s
    own buffer. *)
  LCLType,
  uTR4WStrings,
  (* TContestBase -- SetPrefix's contest parameter (M11 S4). An interface
    leaf over VC and uSettingsModel; it was in the implementation uses. *)
  uContestBase;

const
  MULT_DX = 1;
  MULT_PREFIX = 2;
  MULT_ZONE = 4;
  MULT_DOM = 8;
type
  (* THE MULTIPLIERS A CALL WAS RESOLVED TO by the need hint -- issue 12, so
    the spot's worked count is read on the very keys the hint looked up
    rather than by a second resolver. Kinds is empty when no multiplier
    could be named. A value handed out of GetMultArrayResolved and read at
    once: an interface parameter, nothing keeps one. Domestic is already
    DomesticMultiplierCountKey's text. *)
  TResolvedMultiplierKeys = record
    Kinds: TMultiplierKinds;
    Domestic: string;
    DXCountry: integer;
    Prefix: string;
    Zone: integer;
  end;

  EditableLog = class
    //    LogEntries: LogEntryArray;

    (* THE CHECK MADE BEFORE THE EXCHANGE EXISTS. aExtMode is what the caller
      knows of the submode: WSJT-X states it, a typed call and a spot do not.
      It matters only to a contest that credits two contacts in one dupe slot
      (TContestBase.DupeGroupBeforeExchange, issue 268). *)
    function CallIsADupe(var Call: CallString; Band: BandType; Mode: ModeType;
      aExtMode: ExtendedModeType = eNoMode): boolean;
    (* IS THIS LOGGED QSO A DUPE? -- the question LogContact (live and a
      peer's QSO) and the rescore ask of a QSO whose exchange is known, Q118.
      The contest's DupeKeyQualifier, read from the record, decides the key:
      '' is CallIsADupe on the call as logged, exactly as before; a text is
      the call PLUS that text, on QualifiedDupes (the New York QSO Party's
      received county). Asked of ContestIdentity(Contest) -- see
      TContestBase.DupeKeyQualifier.

      A CHECK MADE BEFORE THE EXCHANGE EXISTS (the call window, AUTO DUPE,
      the inactive radio) asks CallIsADupe, the call alone, as it always
      has: a call worked from one county shows DUPE until the QSO with the
      new county is logged (NY4I, 2026-10-18, narrowing Q118 -- "a
      reasonable compromise"). *)
    function QSOIsADupe(const aRX: ContestExchange): boolean;
    //    procedure CancelOutMultsThatAreInEditableWindow(var Exchange: ContestExchange);
    //    function CallIsInEditableLog(Call: CallString; Band: BandType; Mode: ModeType): boolean;

    procedure CreateModeSpecificDomesticMultiplierInfo(DomQTH: Str20; Mode:
      ModeType; var OutputString: integer {Str160});

    function GetMultArray(Call: CallString; Mode: ModeType; TempMult: Str10):
      Cardinal;

    (* GetMultArray AND "DID IT RESOLVE A MULTIPLIER AT ALL" (issue 12). A zero
       result means two different things -- the multiplier is worked on every
       band, or the call has none we can name (unknown country, an unlisted
       section) -- and only the first is a WORKED multiplier. aKeys names
       every country, zone, prefix or domestic key found for the call (its
       Kinds is empty when none was), so the caller can ask how many times
       each is worked (mo.WorkedCount). GetMultArray is this routine with
       the keys thrown away. *)
    function GetMultArrayResolved(Call: CallString; Mode: ModeType;
      TempMult: Str10; out aKeys: TResolvedMultiplierKeys): Cardinal;

    procedure CreateModeSpecificMultiplierInfo(
      Call: CallString;
      TempMult: Str10;
      Mode: ModeType;
      var OutputString: Cardinal {Str160});

    procedure CreateModeSpecificQSOInfo(Call: CallString;
      Mode: ModeType;
      var OutputString: integer);

    procedure DeleteLastLogEntry;

    procedure DetermineIfNewDomesticMult(DomesticMult: Str20;
      Band: BandType;
      Mode: ModeType;
      var MultString: integer);

    (* SectionHint is the domestic multiplier KEY to use in place of the
       contest's own answer for the call (GetMultArray's TempMult); '' leaves
       it as it was. *)
    function DetermineIfNewMult(Call: CallString; Band: BandType; Mode:
      ModeType; const SectionHint: string = ''): boolean;

    (* A CLUSTER SPOT'S MULTIPLIER STATUS -- the ONE routine the live spot
       (uTelnet.ProcessDX) and the re-ask after a log change
       (TDXSpotsList.UpdateSpotsMultiplierStatus) both call, so the two cannot
       disagree. With CLUSTER SPOT COMMENT MULTIPLIER off it is
       DetermineIfNewMult on the call, band and mode alone. *)
    function DetermineIfNewSpotMult(const Spot: TSpotRecord): boolean;

    (* THE THREE-WAY ANSWER BEHIND THE BAND MAP'S M (issue 12, NY4I
       2026-11-07): NEEDED (worked 0 times on this band/mode: the red M),
       aWorked = A BACKUP WANTED (worked at least once but fewer than BAND MAP
       WORKED MULT LIMIT times: the orange M), or neither (worked that many
       times or more, or no multiplier could be named: no M). The count is
       the sheet's (mo.WorkedCount), keyed as the sheet keys the bits; a
       call that resolves to more than one multiplier (CQ WW's country and
       zone) is a backup when its LEAST-worked one is. It is the routine
       DetermineIfNewMult and DetermineIfNewSpotMult are derived from, so the
       three cannot disagree. aSectionHint is DetermineIfNewMult's. Read-only:
       it changes no multiplier sheet. *)
    procedure DetermineMultStatus(Call: CallString; Band: BandType;
      Mode: ModeType; const aSectionHint: string; out aNeeded, aWorked: boolean);

    (* DetermineMultStatus' aWorked -- a backup wanted -- alone. The call
       itself is not asked about: the caller says dupe. *)
    function DetermineIfWorkedMult(Call: CallString; Band: BandType; Mode:
      ModeType; const SectionHint: string = ''): boolean;

    (* A cluster spot's status, the way DetermineIfNewSpotMult reads its
       comment: ONE routine for the live spot and the re-ask after a log
       change. aWorked is never True when aNeeded is. *)
    procedure DetermineSpotMultStatus(const Spot: TSpotRecord; out aNeeded,
      aWorked: boolean);

    procedure DisplayGridMap(Band: BandType; Mode: ModeType);

    procedure DisplayVisibleDupeSheet(Band: BandType; Mode: ModeType);

    procedure DoPossibleCalls(Call: CallString);

    procedure EditLog;
    function EditableLogIsEmpty: boolean;

    //  function GetInitialExchangeFromEditableLog(Call: CallString): Str40;

    procedure SetMultStatus(Call: CallString; TempMult: Str10);

    //    procedure IncrementQSOPointsWithContentsOfEditableWindow(var QPoints: LONGINT);
//      procedure IncrementQSOTotalsWithContentsOfEditableWindow(var QSOTotals: QSOTotalArray);
    //    procedure IncrementMultTotalsWithContentsOfEditableWindow(var MTotals: MultTotalArrayType);
    //    function IsNotFoundInEditableWindow(ActiveGrid: Str10; Band: BandType; Mode: ModeType): boolean;

    function LastEntry(InMyLog: boolean; let: LastEntryType): CallString;
    // aBack: 1 is the newest QSO. See the implementation.
    function LastName(aBack: integer): Str20;

    //    procedure GeneratePartialCallList(InputCall: CallString;      Band: BandType;      Mode: ModeType;      var PossCallList: PossibleCallRecord);

        //    function NumberNamesSentInEditableLog: integer;

        //    function PushLogEntry(NewEntry: str80): str80;
    procedure ProcessMultipliers(var RXData: ContestExchange);
    procedure PutLogEntryIntoSheet(var LogEntry: string {Str80});

    //    procedure SetUpEditableLog;
    procedure ShowDomesticMultiplierStatus(DomesticQTH: Str10); // Gav 4.44.8
    procedure ShowMultiplierStatus(const Call: CallString);
    procedure ShowRemainingMultipliers;
    procedure ShowRemMultsInWindow(Window: WindowsType; rmt:
      RemainingMultiplierType);
    //    procedure ShowRemainingMultipliers2;
    procedure ShowQSOStatus(const Call: CallString); overload;
    procedure ShowQSOStatus(Call: string); overload;
    //    procedure SuperCheckPartial(Call: CallString; Automatic: boolean; Radio: RadioType); {KK1L: 6.73 Added Radio for SO2R}
    function SuperCheckPartial(Call: CallString; Automatic: boolean; Radio:
      RadioPtr {RadioType}): boolean; {KK1L: 6.73 Added Radio for SO2R}
    //    procedure UpdateTempLogFile;
  end;

var
  VisibleLog: EditableLog;
  LastSCPCall: CallString;

  QTotals: QSOTotalArray;
  //  MTotals                               : MultTotalArrayType;

  OriginalTextMode: integer;
  {
    RemainingMults                        : RemainingMultList;
    RemainingMultsDX                      : RemainingMultListPointer;
    RemainingMultsDOM                     : RemainingMultListPointer;
    RemainingMultsZone                    : RemainingMultListPointer;
  }

procedure AddQTCToQTCBuffer(var QTCBuffer: LogEntryArray; QTCString: Str80;
  Message: integer);

//procedure BandDown;
//procedure BandUp;
procedure BandDownOrUp(Direction: DirectionType);
procedure GoToBand(NewBand: BandType);
procedure CleanUpDisplay;
function DetermineQTCNumberAndQuanity(InputString: Str80; var QTCNumber:
  integer; var Quantity: integer): boolean;
function InitialExchangeEntry(Call: CallString): string;
procedure MoveGridMap(Key: Char);
function QuickEditResponseWithPartials(Prompt: Str80; MaxInputLength: integer):
  Str80;
procedure Send88Message;
procedure ShowStationInformation(const Call: CallString);
(* THE TWO NEEDS STRIPS FOR ONE CALL -- "QSO needs for" and "Mult needs for",
  from the dupe sheet and the multiplier sheet as they stand NOW. The needs
  half of ShowStationInformation, lifted so LogContact can ask it again after
  a QSO has changed those sheets (issue #100). It has no "already shown"
  latch: every call recomputes. *)
procedure ShowNeedsForCall(const Call: CallString);

(* THE MULTIPLIER KEY OF THE SECTION OR STATE THE PROGRAM ALREADY KNOWS FOR A
  CALL, '' when it knows none: the initial exchange INITIAL.EX, a call history
  file or a QSO already in the log holds for the station (CallsignsList; which
  of them is SpotSectionHint's question, not this one's), read as the
  contest reads a remembered exchange (DomStringParse) and resolved through
  the contest's domestic file to the key the multiplier list holds. ONE
  lookup, for the cluster spot's hint (SpotSectionHint). Issue 70, the same
  question for a mult that is not a section (EUHFC's YEAR), reads the same
  remembered exchange through the class's TContestBase.ZoneMultiplierFromCall
  (GetMultArrayResolved), not through this. A text the file does not know is
  no answer. *)
function DomesticKeyKnownForCall(const Call: CallString): string;

(* THE SECTION OR STATE A CLUSTER SPOT IS THOUGHT TO BE IN -- issue 83. The
  multiplier key to hand DetermineIfNewMult, or '' for "no opinion" (today's
  behaviour). Asked only of a contest that looks its domestic QTH up in its
  domestic file (TContestBase.UsesDomesticFile -- the class's own statement),
  and of a station in the contest's domestic countries when it names any.

  PRECEDENCE: (a) what the LOG or INITIAL.EX knows of the call
  (DomesticKeyKnownForCall), even where the comment disagrees; else (b) the
  first UPPER CASE word of the comment that the domestic file knows; else (c)
  a `+` word the same way; else (d) a CALL HISTORY FILE's entry for the call
  -- below the comment, because the file may be stale and the comment is
  typed now (NY4I, 2026-11-07). A
  beacon, a spotter and the words every skimmer comment carries are never a
  candidate -- see uDXSpotParse.SpotCommentCandidates. *)
function SpotSectionHint(const Call: CallString; const Comment: AnsiString): string;

function TotalContacts: integer;
function NextSerialToSend: integer;  { Issue #954: next serial to send = highest sent + 1 }
procedure UpdateMaxSerialSent(Band: BandType; SerialNum: integer);  { Issue #954 }
function TotalCWContacts: integer;
function TotalPhoneContacts: integer;
function TotalScore: LONGINT;
(* THE SCORE THE CABRILLO FILE CLAIMS -- issue 86: TotalScore for every
  contest but IN7QPNE at an entrant inside one of its parties. See
  TContestBase.ClaimedScore. *)
function ClaimedScore: LONGINT;
(* THE PARTS OF THE SCORE -- issue 86: aParts is emptied, then filled by the
  session's contest; empty for a contest scored as one. Main thread only. *)
procedure GatherScoreParts(aParts: TScoreParts);
procedure SetPrefix(var RData: ContestExchange); overload;
(* The same, asking aContest -- ActiveContest(Contest), already fetched by a
  caller that asks it something else for the same QSO (M11 S4). *)
procedure SetPrefix(aContest: TContestBase; var RData: ContestExchange); overload;
(* THE QSO'S DX QTH AND PREFIX, FROM ONE CONTEST LOOKUP -- M11 S4. What the
  QSO entry paths did as two steps (GetDXQTH when the contest counts DX
  multipliers, SetPrefix when it counts prefixes), each step fetching the
  contest for itself. *)
procedure SetDXQTHAndPrefix(var RData: ContestExchange);
(* A LOGGED QSO, ADDED TO THE DUPE SHEETS -- Q118. The ONE writer for the
  three places a QSO reaches the sheets: LogContact, the log loader and the
  rescore. Always CallsignsList.AddCallsign (the station's QSO count, the
  partials, the call-only dupe the call window shows), with aJustAddToList as each caller
  passed it; and, where the contest's DupeKeyQualifier answers a text and
  the QSO marks dupes (not aJustAddToList), QualifiedDupes too -- the sheet
  EditableLog.QSOIsADupe reads. THE MODE IS THE RECORD'S, IN ITS DUPE SLOT
  (uSortedStringList.DupeSlot, FM in Phone's), taken HERE so the three
  callers cannot record different slots -- LogContact and the loader
  remapped FM themselves and the rescore did not. *)
procedure AddQSOToDupeSheets(const aRX: ContestExchange; aJustAddToList: boolean);
(* Does the active contest have a prefix multiplier at this station? M11 S3. *)
function DoingPrefixMults: boolean;
(* Does the active contest have a DX multiplier at this station? M11 S4. *)
function DoingDXMults: boolean;
(* Does the active contest have a zone multiplier at this station? M11 S5. *)
function DoingZoneMults: boolean;
(* Does the active contest have a domestic multiplier at this station? M11
  S6. *)
function DoingDomesticMults: boolean;
(* Does aContest count any multiplier at all at this station? M11 S4. *)
function DoingAnyMults(aContest: TContestHandle): boolean;

type
   (* What a received call would be if worked now: see ClassifyWorkingCall. *)
   TCallWorkClass = (cwcNone, cwcDupe, cwcNewMult, cwcNewDomesticMult);

(* THE ONE "DUPE OR NEW MULTIPLIER?" HINT for a call seen on the air (issue
  460): the WSJT-X decode colouring (uWSJTX.EvaluateCQDecode) and the Digital
  window (uDigitalForm) both ask it, so the two cannot disagree.  A dupe wins
  over a multiplier.  A dupe is marked only where the contest marks dupes
  (TContestBase.MarksDupes; otherwise the call goes on to the multiplier
  test).  Multipliers are asked only where the contest counts any
  (DoingAnyMults): first the call's own (DetermineIfNewMult), then, given a
  grid, the grid as a domestic multiplier.  MAIN THREAD ONLY: it reads the
  dupe sheet, the multiplier structures and the active contest. *)
function ClassifyWorkingCall(const aCall: CallString; aBand: BandType;
                             aMode: ModeType; const aGrid: string;
                             aExtMode: ExtendedModeType = eNoMode): TCallWorkClass;
//procedure UpdateTotals_old;

implementation

uses
   uSortedStringList,   (* DupeSlot -- AddQSOToDupeSheets (Q118 with P8) *)
   uWindowTable,   { tr4w_WindowsArray, tWindowsExist -- moved out of VC/TF }
  uMainForm,   { the exchange field, named -- wh[] round 3 }
  uMainGrids,  { the QSO-need and mult-need band strips }
   (* Which store a log READ comes from -- step B4.  See uLogSource. *)
   uLogSource,
   uAppPaths,        // DataFileTierOf -- the lookup trace names the call history tier
   uSettingsModel,   // Settings.PossibleCall.Enable
   uDXSpotParse,     // SpotCommentCandidates, SpotNotesText -- the spot hint (issue 83)

  //OZCHR,
  uNet,
  uMaster,
  PostUnit,
  //  LOGMENU,
  uTotal,
  LOGSUBS2,
  uRemMults,
  uRemMultsForm,   { the five multiplier windows are forms -- wh[] conversion }
  uRemMultWorkState,   (* a cell's count and backup state -- issue 357 *)
  uBandmap,
  uSpots,           (* SpotsList.FindSpotByCall -- the strip reads a spot's comment *)
  (* THE FINAL SCORE -- M6: the totals and the contest that combines them
     (uContestBase, in the interface uses since M11 S4), and OnMainThread for
     the worker threads that read the score. *)
  (* ActiveContest -- SetPrefix asks the contest its prefix key (M11 S3). *)
  uContestFactory,
  (* ContestIdentity -- the multiplier hint asks the session's contest which
     domestic multiplier a call implies, and which bands it uses (M8). *)
  uContestRegistry,
  uMissingSubmode,   (* FillMissingSubmode *)
  uScoreTotals,
  (* ContestSession -- the initial exchange set-up resolved (M10 S9a). *)
  uContestSession,
  uCrashLog,
  MainUnit, uAppLogger; {KK1L: 6.71 attempt to get POST to compile. Moved here from INTERFACE section. Was not there in original}

var
  SCPScreenFull: boolean;

function TotalCWContacts: integer;

var
  Band: BandType;
  Total: integer;
  TempQSOTotals: QSOTotalArray;

begin
  TempQSOTotals := QSOTotals;

  //  VisibleLog.IncrementQSOTotalsWithContentsOfEditableWindow(TempQSOTotals);

  Total := 0;

  for Band := Band160 to Band10 do
     begin
     Total := Total + TempQSOTotals[Band, CW];
     end;

  TotalCWContacts := Total;
end;

function TotalPhoneContacts: integer;

var
  Band: BandType;
  Total: integer;
  TempQSOTotals: QSOTotalArray;

begin
  TempQSOTotals := QSOTotals;

  //  VisibleLog.IncrementQSOTotalsWithContentsOfEditableWindow(TempQSOTotals);

  Total := 0;

  for Band := Band160 to Band10 do
     begin
     Total := Total + TempQSOTotals[Band, Phone];
     end;

  TotalPhoneContacts := Total;
end;

procedure Send88Message;

begin
  if SeventyThreeMessageSent then
     begin
     Exit;
     end;

  SendStringAndStop(UTF8Encode('88 ' + Settings.My.Call + ' TEST'));
end;

procedure CleanUpDisplay;
var
  w: TMainWindowElement;
begin
  DisplayBandMode(ActiveBand, ActiveMode, False);

  for w := Low(TMainWindowElement) to High(TMainWindowElement) do
    if TWindows[w].mweI = 1 then
       begin
       (* By element -- a loop, see MainUnit's. *)
       SetElementText(w, '');
       end;
  {
    Windows.SetWindowTextA(w h[mweCountryName], nil);
    Windows.SetWindowTextA(w h[mweBeamHeading], nil);
    Windows.SetWindowTextA(w h[mweLocator], nil);
    Windows.SetWindowTextA(w h[mweName], nil);
    Windows.SetWindowTextA(w h[mweUserInfo], nil);
    Windows.SetWindowTextA(w h[mweLocalTime], nil);
  }
  DisplayNamePercentage;

end;

function TotalContacts: integer;
begin

  if ServerSerialNumber <> 0 then
     begin
     Result := ServerSerialNumber - 1;
     Exit;
     end;

  if Settings.Contest.QsoNumberByBand then
     begin
     Result := QSOTotals[ActiveBand, Both];
     logger.debug('In TotalContacts, (QSONumberByBand is true) returning ' + IntToStr(Result));
     end
  else
     begin
     Result := QSOTotals[AllBands, Both];
     logger.debug('In TotalContacts, (QSONumberByBand is false so AllBands) returning ' + IntToStr(Result));
     end;

end;

// Issue #954.  Record that SerialNum was sent on Band, keeping the per-band and
// whole-station (AllBands) high-water marks.  Ignores values that are not real
// contest serials: non-positive / unset numbers and the ADIF import sentinel
// ($FFFF = uADIF.SENTINEL_WORD), which is stamped on imported QSOs that carried
// no sent-serial field.  No real contest serial comes anywhere near 65535, so
// this filter is unambiguous and a single bad import can never poison the
// high-water mark.  Called from the two places QSOTotals is built (LoadinLog and
// the live add); isolated as its own procedure so the long callers don't inline
// the global's address (Delphi 7 codegen).
procedure UpdateMaxSerialSent(Band: BandType; SerialNum: integer);
begin
   if (SerialNum <= 0) or (SerialNum >= $FFFF) then
      begin
      Exit;
      end;
   if SerialNum > MaxSerialSent[Band] then
      begin
      MaxSerialSent[Band] := SerialNum;
      end;
   if SerialNum > MaxSerialSent[AllBands] then
      begin
      MaxSerialSent[AllBands] := SerialNum;
      end;
end;

// Issue #954.  The next serial to send is one past the HIGHEST serial we have
// actually sent (max NumberSent in the log), NOT a QSO count.  Counting QSOs
// (the historical TotalContacts + 1) silently drops the number whenever a QSO
// stops counting -- X-QSO, or a deleted mid-log QSO -- and then re-issues a
// serial already sent on the air.  Tracking the high-water mark is monotonic
// across both cases.  Networked operation is unchanged: it still uses the
// server-assigned serial.
function NextSerialToSend: integer;
begin
   if ServerSerialNumber <> 0 then
      begin
      Result := ServerSerialNumber;  // == old (ServerSerialNumber - 1) + 1
      Exit;
      end;

   if Settings.Contest.QsoNumberByBand then
      begin
      Result := MaxSerialSent[ActiveBand] + 1
      end
   else
      begin
      Result := MaxSerialSent[AllBands] + 1;
      end;
end;

// Shared display refresh after the active band changes.  Both the Alt-B
// band step (BandDownOrUp) and the WSJT-X "follow the dial frequency"
// path (GoToBand) use this so the two stay in sync.
procedure RefreshAfterBandChange;
begin
  if Settings.Qso.ByBand then
     begin
     CallsignsList.DisplayDupeSheet(ActiveRadioPtr);
     end;
  if Settings.Mult.ByBand then
     begin
     VisibleLog.ShowRemainingMultipliers;
     end;
  BandMapBand := ActiveBand;
  // ShowSpotInfo stood here.  DisplayBandMap now goes through the band map
  // form, whose refresh updates its own status bar -- the second call was
  // asking a window to do what it had just done.
  DisplayBandMap;
  if Settings.Contest.QsoNumberByBand then
     begin
     DisplayNextQSONumber;
     end;
end;

// Jump straight to a specific band (e.g. WSJT-X dial frequency when no
// radio is defined), mirroring the Alt-B band-change refresh and the same
// multi-band gate.  Mode is intentionally left unchanged for now.
procedure GoToBand(NewBand: BandType);
begin
  if (NewBand = NoBand) or (NewBand = ActiveBand) then
     begin
     Exit;
     end;
  if (not Settings.Contest.MultipleBands) and (TotalContacts <> 0) then
     begin
     // Same gate as BandDownOrUp, and the same reason for saying so out loud.
     QuickDisplay(TC_BANDCHANGEDISABLED);
     Exit;
     end;
  PutRadioOutOfSplit(ActiveRadio); // n4af 4.46.5
  ActiveBand := NewBand;
  // Repaint the band indicator + totals-row highlight (UpdateRadio=False:
  // there is no radio to tune).  This is the same call uRadioPolling makes
  // from its worker thread when a connected radio changes band.
  DisplayBandMode(ActiveBand, ActiveMode, False);
  RefreshAfterBandChange;
end;

{ A REFUSAL THE OPERATOR CAN SEE.

  This gate is deliberate -- a single-band contest does not change band once
  there are QSOs in the log -- but it used to be SILENT, and both the Band
  Up/Band Down menu items and Alt-B/Alt-V land here, so the key did nothing and
  said nothing.  NY4I lost a testing session to it on 2026-08-24: MULTIPLE BANDS
  was FALSE in settings\tr4w.json with three QSOs logged, and the only way to
  find that out was to read the config.

  Prefer a reported refusal to a silent one -- the same rule that fixed the
  WinKeyer that failed to open and downgraded without a word. }
procedure BandDownOrUp(Direction: DirectionType);
begin

  if (not Settings.Contest.MultipleBands) and (TotalContacts <> 0) then
     begin
     QuickDisplay(TC_BANDCHANGEDISABLED);
     Exit;
     end;

  begin
     if CommandUseInactiveRadio then
       //KK1L: 6.73 Band change on inactive radio via command
        begin
        PutRadioOutOfSplit(InactiveRadio); // n4af 4.46.5
        // Pass the radio whose band is being changed: the coverage filter in
        // BandChange must ask THAT radio what it can transmit on, not whichever
        // one happens to be active.
        BandChange(InActiveRadioPtr.BandMemory {BandMemory[InactiveRadio]},
          Direction, InActiveRadioPtr);
        end
     else
        begin
        PutRadioOutOfSplit(ActiveRadio); // n4af 4.46.5
        BandChange(ActiveBand, Direction);
        RefreshAfterBandChange;
        end;
     end;
end;


(* The qualified sheet's key for a group of modes. #3: no received QTH, tour or
  rover's place can spell it (DupeKeyQualifier's separators are #1 and #2). *)
function DupeGroupKey(const aGroup: string): string;
begin
  Result := #3 + aGroup;
end;

function EditableLog.CallIsADupe(var Call: CallString; Band: BandType; Mode:
  ModeType; aExtMode: ExtendedModeType): boolean;

var
  Index: integer;
  group: string;
begin
  CallIsADupe := False;
  if Call = '' then
     begin
     Exit;
     end;

  (* A ROVER IS NEVER A DUPE where the multiplier is the grid square --
    the contest says so (TContestBase.HasGridSquareMultiplier, M11 S6 part
    1); it asked `ContestSession.DomesticMult = GridSquares`. THE ROVER
    TEST GOES FIRST: both are pure, and the rescore asks this for every QSO,
    so the contest is fetched only for a rover's call. *)
  if RoverCall(Call) and ContestHasGridSquareMultiplier(ActiveContest(Contest)) then
     begin
     Exit;
     end;

  group := ContestDupeGroupBeforeExchange(ContestIdentity(Contest), Mode, aExtMode);
  if group <> '' then
     begin
     Result := QualifiedDupes.QSOIsDupe(string(Call), DupeGroupKey(group), Band, Mode);
     Exit;
     end;

  (* THE BAND AND MODE GO THROUGH AS THEY ARE -- M8. This routine used to turn
     them into the dupe sheet's keys (Both, AllBands) first, a copy of what
     CallsignIsDupe does again on entry, so the second copy changed nothing --
     and the first hid the REAL band from the off-band question CallsignIsDupe
     now asks (design 7.4). One copy remains, there. *)
  Result := CallsignsList.CallsignIsDupe(Call, Band, Mode, Index);
end;

function EditableLog.QSOIsADupe(const aRX: ContestExchange): boolean;
var
  call: CallString;
  qualifier: string;
begin
  call := aRX.Callsign;
  qualifier := ContestDupeKeyQualifier(ContestIdentity(Contest), aRX);
  if qualifier = '' then
     begin
     Result := CallIsADupe(call, aRX.Band, aRX.Mode, aRX.ExtMode);
     Exit;
     end;
  (* THE CALL AND WHAT IT SENT, OR THE TOUR IT WAS WORKED IN. No grid-rover
    exit: a contest whose key is qualified is a state QSO party (Q118) or a
    contest with tours (the Popov Youth Cup, Q136), never a grid-square
    contest. *)
  Result := (call <> '') and
            QualifiedDupes.QSOIsDupe(string(call), qualifier, aRX.Band, aRX.Mode);
end;

procedure AddQSOToDupeSheets(const aRX: ContestExchange; aJustAddToList: boolean);
var
  qualifier: string;
  group: string;
  slot: ModeType;
begin
  slot := DupeSlot(aRX.Mode);
  CallsignsList.AddCallsign(aRX.Callsign, slot, aRX.Band, aJustAddToList);
  if aJustAddToList then
     begin
     Exit;
     end;
  (* THE PRIOR CONTACT'S ZONE -- issue 213. The three callers add QSOs in log
    order, so the entry ends holding the most recently logged zone; a QSO
    with no zone (0, or 255 for none) leaves an earlier one standing.
    GetMultArray asks it before the call's CTY.DAT zone. *)
  if (aRX.Zone > 0) and (aRX.Zone <= ZoneMultArraySize) then
     begin
     CallsignsList.SetLoggedZone(string(aRX.Callsign), aRX.Zone);
     end;
  qualifier := ContestDupeKeyQualifier(ContestIdentity(Contest), aRX);
  if qualifier <> '' then
     begin
     QualifiedDupes.AddQSO(string(aRX.Callsign), qualifier, slot, aRX.Band);
     end;
  group := ContestDupeGroupBeforeExchange(ContestIdentity(Contest), aRX.Mode, aRX.ExtMode);
  if group <> '' then
     begin
     QualifiedDupes.AddQSO(string(aRX.Callsign), DupeGroupKey(group), slot, aRX.Band);
     end;
end;

{
function EditableLog.IsNotFoundInEditableWindow(ActiveGrid: Str10; Band: BandType; Mode: ModeType): boolean;

var
  Entry                                 : integer;
  MultString                            : string; //Str20;

begin
  for Entry := 1 to NumberEditableLines do
    if (Band = GetLogEntryBand(LogEntries[Entry])) or not Settings.Mult.ByBand then
      if (Mode = GetLogEntryMode(LogEntries[Entry])) or not Settings.Mult.ByMode then
      begin
        MultString := UpperCase(Copy(LogEntries[Entry], LogEntryMultAddress, LogEntryMultWidth));
        GetRidOfPostcedingSpaces(MultString);

        if ActiveGrid = MultString then
        begin
          IsNotFoundInEditableWindow := False;
          Exit;
        end;
      end;

  IsNotFoundInEditableWindow := True;
end;
}

procedure MoveGridMap(Key: Char);

var
  g: string;

begin
  (* A LOCAL COPY, BECAUSE THE CENTRE IS A PROPERTY NOW. A property cannot be
    indexed, and it cannot be assigned one character at a time; reading it
    once and writing it once is also what makes this ONE change rather than
    four for anything listening.

    THE LENGTH GUARD IS NEW AND IS NOT BELT AND BRACES. The old global was a
    ShortString with no initialiser, so g[4] on an unset value read a byte
    past a fixed buffer -- harmless by accident. Against a native string that
    is a read past the end of a heap allocation, and this routine has no
    caller to have proved the value is set. *)
  g := Settings.GridMap.Center;

  if Length(g) < 4 then
     begin
     Exit;
     end;

  case Key of
    DownArrow:
      begin
        if g[4] <> '0' then
           begin
           g := Copy(g, 1, 3) + Chr(Ord(g[4]) - 1);
           end
        else
           begin
           g := g[1] + Chr(Ord(g[2]) - 1) + g[3] + '9';
           end;
      end;

    UpArrow: ;

    ControlLeftArrow:
      begin
        if g[3] <> '0' then
           begin
           g := Copy(g, 1, 2) + Chr(Ord(g[3]) - 1) + g[4];
           end
        else
           begin
           g := Chr(Ord(g[1]) - 1) + g[2] + '9' + g[4];
           end;
      end;

    ControlRightArrow:
      begin
        if g[3] <> '9' then
           begin
           g := Copy(g, 1, 2) + Chr(Ord(g[3]) + 1) + g[4];
           end
        else
           begin
           g := Chr(Ord(g[1]) + 1) + g[2] + '0' + g[4];
           end;
      end;
  end;

  Settings.GridMap.Center := g;
end;

procedure EditableLog.DisplayGridMap(Band: BandType; Mode: ModeType);

begin

end;

procedure EditableLog.DisplayVisibleDupeSheet(Band: BandType; Mode: ModeType);

begin
  //  CallsignsList.DisplayDupeSheet(Band, Mode);

end;

function EditableLog.EditableLogIsEmpty: boolean;

begin
  {
    EditableLogIsEmpty := False;

    for Entry := 1 to 5 do
      if GetLogEntryCall(VisibleLog.LogEntries[Entry]) <> '' then Exit;

    EditableLogIsEmpty := True;
   }
end;

procedure EditableLog.EditLog;

{ This procedure gets called when the operator wants to edit the log.
  Wordstar type cursor commands are supported.  The contents of the
  LogEntries array will be updated along with the display.  There is
  no checking for syntax or new mults.  When the entry goes from the
  editable log window to the LogFileName file, it will be looked at for
  proper syntax and possible new multipliers.  Also, dupes are checked
  at that time.                                                         }

begin
  //if VisibleDupesheetEnable then
//  SetUpEditableLog;
//  QuickDisplay('You are editing the logsheet.  Use escape to quit.');
//  EditWindowEditor(LogEntries, LogEntryCallAddress, NumberEditableLines, ChangesMade);
//  if ChangesMade then UpdateTempLogFile;
  //  if ActiveWindow <> QuickCommandWindow then RemoveWindow(QuickCommandWindow);
end;

procedure EditableLog.ProcessMultipliers(var RXData: ContestExchange);

{ This procedure will set the appropriate multiplier flags for a QSO
  that is ready to be put into the editable log.  It will check both the
  multiplier arrays in LogDupe and the contents of the editable log for
  previous occurances of multipliers.                                   }

begin
  if RXData.InhibitMults then
     begin
     logger.Error('ProcessMultipliers called while RXData.InhibitMults is set - Exiting...');
     Exit;
     end;
 
  Sheet.SetMultFlags(RXData);

  //  CancelOutMultsThatAreInEditableWindow(RXData);

  if MultiplierAlarm then
    if RXData.DomesticMult or RXData.DXMult or RXData.PrefixMult or
      RXData.ZoneMult then
       begin
       DoABeep(BeepCongrats);
       end;
end;

procedure EditableLog.PutLogEntryIntoSheet(var LogEntry: string {Str80});

{ This procedure will look at the log entry string passed to it and
  see if any multiplier flags need to be set.  It will not erase any
  that are there.  After adding any that need to be added, it will
  add it to the multiplier arrays and increment the totals.  The
  correct string is returned.  This procedure should only be used for
  entries that have been popped off the editable log stack as it does
  not look for any mults in the editable log.  Use the ProcessMultipliers
  procedure for new entries into the editable log.                        }

begin

end;

procedure EditableLog.DetermineIfNewDomesticMult(DomesticMult: Str20; Band:
  BandType; Mode: ModeType; var MultString: integer {Str80});

var
  TempRXData: ContestExchange;

begin
  MultString := 0;
  TempRXData.Clear;
  TempRXData.Band := Band;
  (* ALLBANDS IS A KEY, NOT A BAND -- M8. CreateModeSpecificDomesticMultiplier-
     Info asks with it when multipliers are not counted per band, meaning
     "needed anywhere". SetMultFlags asks the contest whether the QSO's band
     earns credit, and a contest that states its bands credits no AllBands --
     so for Idaho this hint said "not needed" for every county, always. The
     band such a hint is FOR is the one the operator is on, which is also the
     band NY4I's ruling turns on (design 7.4: off-band shows no need). Only
     the credit question sees it: with multipliers not counted per band,
     SetMultFlags keys the sheet on AllBands whatever the QSO's band. *)
  if (Band = AllBands) and (not Settings.Mult.ByBand) then
     begin
     TempRXData.Band := ActiveBand;
     end;
  TempRXData.Mode := Mode;
  FillMissingSubmode(ContestIdentity(Contest), TempRXData);
  TempRXData.QTHString := DomesticMult;

  if FoundDomesticQTH(TempRXData) then
     begin
     Sheet.SetMultFlags(TempRXData);
     if TempRXData.DomesticMult then
        begin
        MultString := 1; //TempRXData.DomMultQTH
        end;
     end;
end;

function EditableLog.DetermineIfNewMult(Call: CallString; Band: BandType; Mode:
  ModeType; const SectionHint: string = ''): boolean;

{ This procedure will try and determine the multiplier for the call passed
  to it.  If something can be figured out, and it appears to be a new
  multiplier for the band/mode specified, it will be returned in the
  mult string.  Otherwise, a null string will be returned.  }

var
  Needed: boolean;
  Worked: boolean;
begin
  DetermineMultStatus(Call, Band, Mode, SectionHint, Needed, Worked);
  Result := Needed;
end;

function EditableLog.DetermineIfWorkedMult(Call: CallString; Band: BandType;
  Mode: ModeType; const SectionHint: string = ''): boolean;
var
  Needed: boolean;
begin
  DetermineMultStatus(Call, Band, Mode, SectionHint, Needed, Result);
end;

procedure EditableLog.DetermineMultStatus(Call: CallString; Band: BandType;
  Mode: ModeType; const aSectionHint: string; out aNeeded, aWorked: boolean);

var
  OutputValue: Cardinal;
  Keys: TResolvedMultiplierKeys;
  TempMode: ModeType;
  TempBand: BandType;
  Least: integer;

  (* The least-worked count so far, with this kind's. *)
  procedure Consider(aCount: integer);
  begin
    if aCount < Least then
       begin
       Least := aCount;
       end;
  end;

begin
  aNeeded := False;
  aWorked := False;
  OutputValue := 0;
  if not Settings.Mult.ByMode then
     begin
     TempMode := Both
     end
  else
     begin
     TempMode := Mode;
     end;
  if not Settings.Mult.ByBand then
     begin
     TempBand := AllBands
     end
  else
     begin
     TempBand := Band;
     end;
  (* NO MULTIPLIER IS NEEDED ON A BAND THE CONTEST DOES NOT USE -- design 7.4,
     NY4I: "off-band should not impact need multiplier. It is really a
     one-off with no impact on the contest at all." Band is the real band the
     hint is for (the radio's, or a spot's), asked before it becomes the
     AllBands key of a contest whose multipliers are not counted per band.
     NOR IN A MODE IT DOES NOT CREDIT (Q98 S1): such a QSO is an X-QSO. *)
  if (not ContestCreditsBand(ContestIdentity(Contest), Band)) or
     (not ContestCreditsModeKey(ContestIdentity(Contest), Mode)) then
     begin
     Exit;
     end;

  OutputValue := GetMultArrayResolved(Call, TempMode, Str10(aSectionHint), Keys);
  aNeeded := (OutputValue and (1 shl Cardinal(TempBand))) <> 0;
  (* A zero from "no multiplier could be named" is neither needed nor a
     backup -- an empty Kinds is what tells it from "worked everywhere". *)
  if aNeeded or (Keys.Kinds = []) then
     begin
     Exit;
     end;

  (* A BACKUP IS WANTED WHILE THE LEAST-WORKED MULTIPLIER OF THE CALL IS
     WORKED AT LEAST ONCE AND FEWER THAN BAND MAP WORKED MULT LIMIT TIMES --
     issue 12. The keys are the sheet's (LOGDUPE.MultiplierSheetBand / Mode,
     on the spot's real band and mode), so the count and the bit above
     answer for the same cell. "At least once" also keeps a count that
     disagrees with the bit (a stored flag the counts never saw) from
     painting a multiplier the log does not hold. *)
  Least := MaxInt;
  if rmDomestic in Keys.Kinds then
     begin
     Consider(mo.WorkedCount(rmDomestic, Keys.Domestic,
                             MultiplierSheetBand(rmDomestic, Band), MultiplierSheetMode(Mode)));
     end;
  if rmDX in Keys.Kinds then
     begin
     Consider(mo.WorkedCount(rmDX, IntToStr(Keys.DXCountry),
                             MultiplierSheetBand(rmDX, Band), MultiplierSheetMode(Mode)));
     end;
  if rmPrefix in Keys.Kinds then
     begin
     Consider(mo.WorkedCount(rmPrefix, Keys.Prefix,
                             MultiplierSheetBand(rmPrefix, Band), MultiplierSheetMode(Mode)));
     end;
  if rmZone in Keys.Kinds then
     begin
     Consider(mo.WorkedCount(rmZone, IntToStr(Keys.Zone),
                             MultiplierSheetBand(rmZone, Band), MultiplierSheetMode(Mode)));
     end;

  aWorked := (Least >= 1) and (Least < Settings.BandMap.WorkedMultLimit);
end;

procedure EditableLog.DetermineSpotMultStatus(const Spot: TSpotRecord;
  out aNeeded, aWorked: boolean);
begin
  if Settings.Cluster.SpotCommentMultiplier then
     begin
     DetermineMultStatus(Spot.FCall, Spot.FBand, Spot.FMode,
                         SpotSectionHint(Spot.FCall, SpotNotesText(Spot)),
                         aNeeded, aWorked);
     end
  else
     begin
     DetermineMultStatus(Spot.FCall, Spot.FBand, Spot.FMode, '', aNeeded, aWorked);
     end;
end;

function EditableLog.DetermineIfNewSpotMult(const Spot: TSpotRecord): boolean;
var
  Worked: boolean;
begin
  DetermineSpotMultStatus(Spot, Result, Worked);
end;

procedure EditableLog.CreateModeSpecificDomesticMultiplierInfo(DomQTH: Str20;
  Mode: ModeType; var OutputString: integer {Str160});

var
  Band: BandType;
  Mult: integer;
begin
  OutputString := 0;

  //  if Mode <> Both then    OutputString := OutputString + ModeString[Mode] + ': ';

  if Settings.Mult.ByBand then
     begin
     if ActiveBand <= Band10 then
        begin
        Band := Band160
        end
     else
        begin
        Band := Band6;
        end;
     end
  else
     begin
     Band := AllBands;
     end;

  while True do
     begin
     DetermineIfNewDomesticMult(DomQTH, Band, Mode, Mult);
     if Mult <> 0 then

        begin
        OutputString := OutputString or (1 shl integer(Band))
        end
     else
        begin
        OutputString := OutputString and not (1 shl integer(Band));
        end;
    
     case Band of
       AllBands: Exit;
       Band160: Band := Band80;
       Band80: Band := Band40;
       Band40: Band := Band20;
       Band20: Band := Band15;
       Band15: Band := Band10;
       Band10: Exit;

       Band6: Band := Band2;
       Band2: Band := Band222;
       Band222: Band := Band432;
       Band432: Band := Band902;
       Band902: Band := Band1296;
       Band1296: Exit;
       //      Band1296: Band := Band2304;
       //     Band2304: Band := Band3456;
       //      Band3456: Band := Band5760;
       //      Band5760: Band := Band10G;
       //      Band10G: Band := Band24G;
       //      Band24G: Band := BandLight;
       //      BandLight: Exit;
     end;
     end;
end;

(* THE "needs for <call>" CAPTION, BUILT IN ONE PLACE.

  IT WAS BUILT IN FOUR, AND TWO OF THEM PRINTED THE WRONG CALLSIGN. The two
  taking a CallPtr did this:

      TF.Format(wsprintfBuffer, PAnsiChar(LclText(TC_MULTNEEDSFOR)),
                PAnsiChar(integer(Call) + 1));

  -- a pointer to a ShortString's CHARACTERS. A ShortString carries its length
  in byte 0 and has NO TERMINATOR, so a printf-alike reads past the end until
  it meets a zero byte that belongs to something else. What follows in that
  buffer is the tail of whatever longer value was there before.

  NY4I, Linux Mint 2026-09-09, with a screenshot: he had worked WA2NYC, then
  typed N6T, and the header read

      Mult needs for N6TNYC :

  N6T overwrote the first three characters and NYC was left standing. The
  callsign shown was one that has never been on the air.

  NOT A LINUX DEFECT -- it has been true on every platform since the cast was
  written, and it appears only when a SHORTER call follows a longer one, which
  is why it survived so long. The commented-out inline assembly still sitting
  above one of the call sites is where the cast came from: it pushed the same
  address for a DOS printf, in an era when that was how a ShortString was
  passed.

  ONE FUNCTION, TAKING A string, AND NO POINTER OF ANY KIND. The conversion
  from ShortString happens at the call site by plain assignment, which is what
  CLAUDE.md's string rules ask for and which terminates correctly because there
  is nothing to terminate.

  LclText ON THE TEMPLATE ONLY. The template is translated and may carry
  non-ASCII; a callsign is ASCII by definition, so converting it would be
  ceremony. *)
function NeedsCaption(const aTemplate, aCall: string): AnsiString;
var
   utf8Template: AnsiString;
   utf8Call:     AnsiString;
begin
   (* FORMATTED FIRST, THEN CONVERTED ONCE, AND THE ORDER IS THE POINT.

     SysUtils.Format returns a UnicodeString here, and a caption is an
     AnsiString holding UTF-8. Assigning one to the other lets the compiler
     narrow it silently -- which is exactly what CLAUDE.md asks not to happen,
     and what the narrowing ceiling exists to keep visible. Doing it at four
     call sites instead of one would have cost four.

     LclText IS the explicit conversion: UTF-16 to UTF-8 loses nothing, and it
     says so where it happens rather than leaving the assignment to decide. *)
   utf8Template := AnsiString(LclText(aTemplate));
   utf8Call     := AnsiString(LclText(aCall));

   (* BOTH ARGUMENTS TYPED AnsiString so the AnsiString overload of Format is
     the one chosen. Formatting first and converting afterwards looks tidier
     and is wrong: Format would return a UnicodeString and LclText would take
     it as a narrowing parameter conversion, which is the very thing being
     avoided, moved one line inward where it is harder to see. *)
   Result := SysUtils.Format(utf8Template, [utf8Call]);
end;

procedure EditableLog.ShowDomesticMultiplierStatus(DomesticQTH: Str10);
  //Gav 4.44.8  New procedure to display Domestic Mult Status
var
  DomesticQTHtemp: string;
begin

  (* THE CONTEST SAYS WHETHER IT IS A MULTIPLIER (issue 209, NY4I
    2026-11-05) -- not an absolute length. `length(DomesticQTH) < 2` stood
    here from D7 (Gavin, 2016, 6961582d, no reason given; the WLI code it
    replaced had no length test) and hid every one-character key, such as
    SP DX's one-letter provinces. An empty text is still refused, by every
    contest. *)
  if not ContestIsValidDomesticMultiplier(ActiveContest(Contest), string(DomesticQTH)) then
     begin
     logger.warn('ShowDomesticMultiplierStatus: "%s" is not a domestic multiplier of this contest   Exiting...',[DomesticQTH]);
     Exit;
     end;
  (* THE HEADER SHOWS THE MULTIPLIER UPPER-CASED (issue 207): 'UT', 'WCF',
    'VE3' for the keys the list spells 'Ut', 'WcF', 'vE3' -- what an
    operator types and reads. DISPLAY ONLY: SetMultStatus below is handed
    DomesticQTH exactly as it came, the key as the multiplier list spells it. *)
  DomesticQTHtemp := UpperCase(string(DomesticQTH));

  logger.debug('[ShowDomesticMultiplierStatus] MultNeedsHeader field set to %s',[DomesticQTHtemp]);
  TR4WMainForm.pnlMultNeedsHeader.Caption :=
     NeedsCaption(TC_MULTNEEDSFOR, DomesticQTHtemp);
  SetMultStatus('', DomesticQTH);
  logger.debug('[ShowDomesticMultiplierStatus] MultStatus set to DomesticQTH of %s',[DomesticQTH]);
end;

(* A CallString, NOT A CallPtr -- 2026-09-09.

  NY4I, on finding PAnsiChar(integer(Call) + 1) two routines away: "I am not a
  fan of this. Why are we doing this type of access with a call that should be
  a string?"

  CallPtr is `^CallString` and it is DOS heritage: passing the address avoided
  copying the string on a 16-bit machine, where that mattered. It buys nothing
  now, and it cost a real defect -- the cast above pointed at a ShortString's
  characters, which have no terminator, so a printf read on into the previous
  callsign and the header named a station that had never been on the air.

  THE PARAMETER IS READ-ONLY IN ALL FOUR ROUTINES, so const says what is true
  and the caller stops writing an @.

  WHY NOT AnsiString, WHICH IS THE REAL DESTINATION. Because these bodies hand
  the value to a dozen TRDOS routines that take ShortStrings, and widening only
  the parameter would convert on the way in and narrow again at every one of
  them -- a pile of narrowing warnings for no change in behaviour, in the units
  where ShortString is still the currency. The pointer is the part that was
  indefensible; the string type is a separate migration with its own ceiling to
  move. *)
procedure EditableLog.ShowMultiplierStatus(const Call: CallString);
begin
  if length(Call) < 2 then
     begin
     logger.warn('ShowMultiplierStatus called with Call length < 2 %s   Exiting...',[Call]);
     Exit;
     end;
  (* THE DELETED ASSEMBLY THAT USED TO STAND HERE IS WHERE THE DEFECT CAME
    FROM -- it pushed `Call + 1`, the address of a ShortString's first
    character, for a DOS printf. The Pascal cast that replaced it kept the
    address and lost nothing else, including the fact that there is no
    terminator at the other end. See NeedsCaption -- and the pointer itself is
    gone now, see the note on this routine's header. *)
  logger.debug('[ShowMultiplierStatus] MultNeedsHeader field set to %s',[Call]);
  TR4WMainForm.pnlMultNeedsHeader.Caption :=
     NeedsCaption(TC_MULTNEEDSFOR, string(Call));
  SetMultStatus(Call, '');
end;

(* THE ENGINE'S TWO ANSWERS A CONTEST'S DomesticMultiplierFromCall MAY ASK
  FOR -- see uContestBase.TMultiplierHintLookups. Each is exactly the call the
  `case Contest of` arm made before M8. *)
function EngineInitialExchangeOf(const aCall: string): string;
begin
  Result := CallsignsList.GetIniitialExchange(aCall);
end;

function EngineGridOfCall(const aCall: string): string;
var
  id: DXMultiplierString;
begin
  Result := ctyGetGrid(aCall, id);
end;

(* CTY.DAT's country ID for a call, '' when CTY.DAT does not know it -- Q50
  (2026-10-15): "is this a Russian station" is asked of the country. *)
function EngineCountryOfCall(const aCall: string): string;
begin
  Result := ctyGetCountryID(aCall);
end;

function EditableLog.GetMultArray(Call: CallString; Mode: ModeType; TempMult:
  Str10): Cardinal;
var
  Keys: TResolvedMultiplierKeys;
begin
  Result := GetMultArrayResolved(Call, Mode, TempMult, Keys);
end;

function EditableLog.GetMultArrayResolved(Call: CallString; Mode: ModeType;
  TempMult: Str10; out aKeys: TResolvedMultiplierKeys): Cardinal;
var
  TempCardinal: Cardinal;
  TempRXData: ContestExchange;
  Index: integer;
  TempDomMult: Str10;
  hintLookups: TMultiplierHintLookups;
  Zone: Byte;
  (* ONE ActiveContest FOR THE WHOLE HINT -- M11 S4. It rebuilds the station
    on every call; this routine asked it twice through DoingPrefixMults and
    again through SetPrefix, and GetDXQTH now needs it too. *)
  contestRules: TContestBase;
  (* Asked once: a station test can allocate (ALRS's oblast). M11 S4 part 2. *)
  countsDX: boolean;
  (* Asked once of the contest in hand, as countsDX is -- M11 S5 part 2. *)
  countsZones: boolean;
  (* The zone list the contest's zone multiplier counts -- M11 S5. *)
  zoneList: TZoneMultiplierZones;
  (* A zone the contest numbers itself, from its own hint -- issue 70. *)
  ownZone: integer;
begin
  Result := 0;
  aKeys := Default(TResolvedMultiplierKeys);
  if Mode = FM then Mode := Phone;   // FM shares the Phone slot (DX/Zone arrays are CW..NoMode)
  contestRules := ActiveContest(Contest);
  (* THE ENGINE'S LOOKUPS A CONTEST'S HINT MAY ASK -- the zone hint of a
    contest that numbers its own zones (issue 70) and the domestic one. *)
  hintLookups.InitialExchangeOf := @EngineInitialExchangeOf;
  hintLookups.GridOfCall := @EngineGridOfCall;
  hintLookups.CountryOfCall := @EngineCountryOfCall;
  countsDX := ContestHasDXMultiplier(contestRules);
  countsZones := ContestHasZoneMultiplier(contestRules);

  if countsDX or countsZones or
     ContestHasPrefixMultiplier(contestRules) then
     begin
     TempRXData.Clear;
     ctyLocateCall(Call, TempRXData.QTH);
     if TempRXData.QTH.Country = UNKNOWN_COUNTRY then
        begin
        Exit;
        end;
     end;

  if countsDX then
     begin
     TempRXData.DXQTH := '';
     TempRXData.Callsign := Call;
     GetDXQTH(contestRules, TempRXData);
     if TempRXData.DXQTH <> '' then
        begin
        Include(aKeys.Kinds, rmDX);
        aKeys.DXCountry := TempRXData.QTH.Country;

        TempCardinal := $FFFFFFFF xor
          mo.DXMultsArray[TempRXData.QTH.Country][Mode];
        Result := TempCardinal or Result;

        if DXCCMultByBand = dmbbAllBand then
          if mo.DXMultsArray[TempRXData.QTH.Country][Mode] > 0 then
             begin
             Result := 0;
             end;

        end;
     end;

  (* A STATION THAT SENDS NO ZONE NEEDS NO ZONE -- NY4I, 2026-12-15: the
    Croatian's 9A calls send a county, so CTY.DAT's zone is no multiplier of
    theirs (TContestBase.ReceivedExchangeCarriesZoneFrom; every other contest
    answers True). TempRXData.QTH was located above, as countsZones is set. *)
  if countsZones and
     ContestReceivedExchangeCarriesZoneFrom(contestRules,
                                            string(TempRXData.QTH.CountryID)) then
     begin
     (* WHICH ZONE LIST, ASKED OF THE CONTEST ALREADY IN HAND -- M11 S5. It
       was `ContestSession.ZoneMult in [CQZones, ITUZones]`; a contest that
       numbers its own zones answers its own hint (issue 70, below). *)
     zoneList := ContestZoneMultiplierZones(contestRules);
     if zoneList in [zmzCQZones, zmzITUZones] then
        begin

        (* A PRIOR CONTACT'S ZONE TRUMPS THE CALL'S -- issue 213, NY4I
          2026-11-05 (bench: IARU HF, W1AW logged in zone 7, CTY.DAT's 8).
          The most recently logged one; the call's CTY.DAT zone when the
          call has none. One place: the needs strip, the call-window MULT
          flag and the spot hint (DetermineIfNewMult) all come here. *)
        Zone := CallsignsList.GetLoggedZone(string(Call));
        if Zone = 0 then
           begin
           if zoneList = zmzCQZones then
              begin
              Zone := ctyGetCQZone(Call)
              end
           else
              begin
              Zone := ctyGetITUZone(Call);
              end;
           end;

        TempCardinal := $FFFFFFFF xor
          mo.ZoneMultsArray[{TempRXData.QTH.}Zone][Mode];
        Result := TempCardinal or Result;
        if Zone <> 0 then
           begin
           Include(aKeys.Kinds, rmZone);
           aKeys.Zone := Zone;
           end;
        end
     else if contestRules.ZoneMultiplierFromCall(string(Call), hintLookups, ownZone) and
             (ownZone >= 0) and (ownZone <= ZoneMultArraySize) then
        begin
        (* A ZONE THE CONTEST NUMBERS ITSELF -- issue 70 (HB9RB): CTY.DAT
          cannot name it, the class can from what the program remembers for
          the call (the European HF Championship's year licensed). No answer,
          no opinion, as before. 0 IS A ZONE HERE (year 00), so it is
          included, unlike the CTY branch's "no zone". *)
        TempCardinal := $FFFFFFFF xor mo.ZoneMultsArray[ownZone][Mode];
        Result := TempCardinal or Result;
        Include(aKeys.Kinds, rmZone);
        aKeys.Zone := ownZone;
        end;
     end;

  if ContestHasPrefixMultiplier(contestRules) then
     begin
     TempRXData.Callsign := Call;
     SetPrefix(contestRules, TempRXData);
     if TempRXData.Prefix <> '' then
        begin
        Include(aKeys.Kinds, rmPrefix);
        aKeys.Prefix := string(TempRXData.Prefix);
        if mo.PrfList.FindMult(TempRXData.Prefix, Index) then
           begin
           TempCardinal := $FFFFFFFF xor mo.PrfList.Dupes[Index][Mode];
             //1000000000000000000000
           Result := TempCardinal or Result;
           end
        else
           begin
           Result := $FFFFFFFF or Result;
           end;
        end;
     end;

  (* The contest this hint already holds (M11 S6 part 2). *)
  if ContestHasDomesticMultiplier(contestRules) then
     begin

     TempDomMult := '';
     if TempMult <> '' then
        begin
        TempDomMult := TempMult
        end
     else
        begin
        (* WHICH DOMESTIC MULTIPLIER THE CALL IMPLIES IS THE CONTEST'S RULE --
           M8. The `case Contest of` that stood here (the Russian DX contest
           and the RF Championships, the Ural Cup, RDA, YO DX) is each
           contest's DomesticMultiplierFromCall now. Assigned to a Str10, as
           the arms did, so a longer answer is cut where it always was.
           hintLookups is filled at the head. *)
        TempDomMult := ShortString(ContestIdentity(Contest).DomesticMultiplierFromCall(string(Call),
                                                                                       hintLookups));
        end;

     if TempDomMult <> '' then
        begin
        Include(aKeys.Kinds, rmDomestic);
        aKeys.Domestic := DomesticMultiplierCountKey(contestRules, string(TempDomMult));
        if mo.DomList.FindMult(TempDomMult, Index) then
           begin
           if DomesticMultByBand = dmbbAllBand then
             if mo.DomList.Dupes[Index][Mode] > 0 then
                begin
                Exit;
                end;

           TempCardinal := $FFFFFFFF xor mo.DomList.Dupes[Index][Mode];
           Result := TempCardinal or Result;

           end
        else
           begin
           Result := $FFFFFFFF or Result;
           end;
        end;
     end;
end;

procedure EditableLog.CreateModeSpecificMultiplierInfo(Call: CallString;
  TempMult: Str10; Mode: ModeType; var OutputString: Cardinal {Str160});
var
  nCmndShow: integer;
  //  QTH                                   : QTHRecord;

begin

  (* NO BAND THE CONTEST DOES NOT USE IS SHOWN NEEDING A MULTIPLIER -- design
     7.4, M8. The per-band strip reads these bits. *)
  OutputString := CreditedBands(ContestIdentity(Contest), GetMultArray(Call, Mode, TempMult));

  if Settings.Mult.ByMode and (Mode <> ActiveMode) then
     begin
     Exit;
     end;

  nCmndShow := SW_HIDE;

  (* AND NO "NEW MULTIPLIER" WHILE THE OPERATOR IS ON SUCH A BAND -- the
     AllBands bit below is kept by CreditedBands, so it is asked here. *)
  if (not ContestCreditsBand(ContestIdentity(Contest), ActiveBand)) or
     (not ContestCreditsModeKey(ContestIdentity(Contest), ActiveMode)) then
     begin
     DispalayNewMult(nCmndShow);
     Exit;
     end;

  if Settings.Mult.ByBand then
     begin
     if (OutputString and (1 shl integer(ActiveBand))) <> 0 then
        begin
        nCmndShow := SW_SHOWNORMAL;
        end;
     end
  else
    {//    nCmndShow := integer(OutputString = 0);} if (OutputString and (1 shl
      integer(AllBands))) <> 0 then
       begin
       nCmndShow := SW_SHOWNORMAL;
       end;

  DispalayNewMult(nCmndShow);
end;



procedure EditableLog.SetMultStatus(Call: CallString; TempMult: Str10);
var
  OutputValue: Cardinal;
  Band: BandType;
begin
   logger.debug('[SetMultStatus] Entered with call = %s and TempMult = %s',[Call, TempMult]);
  if NumberDifferentMults = 0 then
     begin
     logger.debug('[SetMultStatus] Exiting early because NumberDifferentMults = 0');
     Exit;
     end;

  if Settings.Mult.ByMode then
     begin
     CreateModeSpecificMultiplierInfo(Call, TempMult, CW, OutputValue);
     SetMultNeedBands(CW, OutputValue);

     CreateModeSpecificMultiplierInfo(Call, TempMult, Phone, OutputValue);
     SetMultNeedBands(Phone, OutputValue);

     end
  else
     begin
     CreateModeSpecificMultiplierInfo(Call, TempMult, Both, OutputValue);

     if not Settings.Mult.ByBand then
        begin
        OutputValue := SpreadAllBandsNeed(ContestIdentity(Contest), OutputValue);
        end;

     SetMultNeedBands(Both, OutputValue);

     end;
end;

procedure EditableLog.CreateModeSpecificQSOInfo(Call: CallString; Mode:
  ModeType; var OutputString: integer);

var
  Band: BandType;

begin
  //  if Mode <> Both then    OutputString := OutputString + ModeString[Mode] + ': ';
  OutputString := 0;
  if Settings.Qso.ByBand then
     begin
     if ActiveBand <= Band10 then
        begin
        Band := Band160
        end
     else
        begin
        Band := Band6;
        end;
     end
  else
     begin
     Band := AllBands;
     end;

  while True do
     begin
     if not VisibleLog.CallIsADupe(Call, Band, Mode)
       {or CallIsInEditableLog(Call, Band, Mode)} then

        begin
        OutputString := OutputString or (1 shl integer(Band))
        end
     else
        begin
        OutputString := OutputString and not (1 shl integer(Band));
        end;

     {
        begin
          if Band <= Band10 then
            OutputString := OutputString + '   '
          else
            if (Band = Band6) or (Band = Band2) then
              OutputString := OutputString + '  '
            else
              OutputString := OutputString + '    ';
        end
        else

          if Band <= Band10 then
            OutputString := OutputString + BandStringsArray[Band]
          else
            if Band = Band6 then
              OutputString := OutputString + '6 '
            else
              if Band = Band2 then
                OutputString := OutputString + '2 '
              else
                OutputString := OutputString + BandStringsArray[Band] + ' ';
    }
     (* Break, not Exit: the band filter below runs on every path. *)
     case Band of
       AllBands: Break;
       Band160: Band := Band80;
       Band80: Band := Band40;
       Band40: Band := Band20;
       Band20: Band := Band15;
       Band15: Band := Band10;
       Band10: Break;

       Band6: Band := Band2;
       Band2: Band := Band222;
       Band222: Band := Band432;
       Band432: Band := Band902;
       Band902: Band := Band1296;
       Band1296: Break;
       {
            Band1296: Band := Band2304;
            Band2304: Band := Band3456;
            Band3456: Band := Band5760;
            Band5760: Band := Band10G;
            Band10G: Band := Band24G;
            Band24G: Band := BandLight;
            BandLight: Exit;
      }
     end;
     end;

  (* NO BAND THE CONTEST DOES NOT USE IS SHOWN NEEDING A QSO -- the QSO
     strip's half of what CreateModeSpecificMultiplierInfo has done for the
     Mult strip since M8. An off-band QSO is never put on the dupe sheet, so
     CallIsADupe answers "not a dupe" on such a band FOREVER, and the strip
     listed 160 and 80 for every call in the Florida QSO Party (NY4I,
     2026-11-07). The same rule, asked the same way: CreditedBands, which
     keeps the AllBands key. The strip renders this mask verbatim
     (uMainGrids.SetNeedBands), so an uncredited band is an empty cell in its
     own column. *)
  OutputString := integer(CreditedBands(ContestIdentity(Contest), Cardinal(OutputString)));

  (* A QSO COUNTED ONCE, NOT ONCE PER BAND, was asked of AllBands alone, which
     the strip does not draw: in ARRL 10 "QSO needs" stayed empty for a mode
     the station had not been worked on (NY4I, 2026-12-04). *)
  if not Settings.Qso.ByBand then
     begin
     OutputString := integer(SpreadAllBandsNeed(ContestIdentity(Contest), Cardinal(OutputString)));
     end;
end;

procedure EditableLog.ShowQSOStatus(Call: string);
var
  OutputString: integer;
  Band: BandType;
begin
  logger.debug('[ShowQSOStatus] Called with call of [%s]',[Call]);
  if length(Call) < 3 then
     begin
     Exit;
     end;

  TR4WMainForm.pnlQSONeedsHeader.Caption := NeedsCaption(TC_QSONEEDSFOR, Call);

  if Settings.Qso.ByMode then
     begin
     CreateModeSpecificQSOInfo(Call, CW, OutputString);
     SetQSONeedBands(CW, OutputString);

     CreateModeSpecificQSOInfo(Call, Phone, OutputString);
     SetQSONeedBands(Phone, OutputString);

     end
  else
     begin
     CreateModeSpecificQSOInfo(Call, Both, OutputString);
     SetQSONeedBands(Both, OutputString);
     end;


end;

procedure EditableLog.ShowQSOStatus(const Call: CallString);

{ This procedure will display the QSO status for the call specified.
  It will look at any dupe sheets it can find in memory.              }

var
  OutputString: integer;
  Band: BandType;
begin

  if length(Call) < 3 then
     begin
     Exit;
     end;

  TR4WMainForm.pnlQSONeedsHeader.Caption :=
     NeedsCaption(TC_QSONEEDSFOR, string(Call));

  if Settings.Qso.ByMode then
     begin
     CreateModeSpecificQSOInfo(Call, CW, OutputString);
     SetQSONeedBands(CW, OutputString);

     CreateModeSpecificQSOInfo(Call, Phone, OutputString);
     SetQSONeedBands(Phone, OutputString);

     end
  else
     begin
     CreateModeSpecificQSOInfo(Call, Both, OutputString);
     SetQSONeedBands(Both, OutputString);
     end;

end;

procedure EditableLog.DoPossibleCalls(Call: CallString);
var
  TempIndex: integer;
begin

  PossibleCallList.NumberPossibleCalls := 0;
  PossibleCallList.CursorPosition := 0;

  (* CLEARED FIRST, BEFORE ANY EXIT, AND THAT IS THE WHOLE FIX.

    ClearPossibleCalls used to sit BELOW two early exits -- one for the
    feature being off, one for "this callsign matched nothing". So the strip
    was emptied only on the path that was about to REFILL it, and the case it
    actually matters for could not reach it: type a call with matches, then
    type one without, and the display keeps the previous callsigns until
    something else happens to overwrite them.

    It became visible the moment the strip learned to hide itself. The control
    is shown by AddPossibleCall and hidden by ClearPossibleCalls, so a clear
    that never runs is a strip that never hides -- NY4I, 2026-09-09, still
    seeing a scroll-bar-shaped band under the log after the fix that was
    supposed to remove it, on a binary that was byte-identical to the one that
    contained it.

    THE SAME SHAPE AS THE CONTEST-CONFIG BUG EARLIER TODAY: a reset placed
    above the work it prepares for, but below the exits that skip that work.
    A RESET BELONGS WITH THE THING IT PREPARES FOR, and there is exactly one
    correct place for it -- first. *)
  ClearPossibleCalls;

  if not Settings.PossibleCall.Enable then
     begin
     Exit;
     end;
  CD.GeneratePossibleCallList(Call);
  //  Sheet.MakePossibleCallList(Call, PossibleCallList);
  if PossibleCallList.NumberPossibleCalls = 0 then
     begin
     Exit;
     end;

  (* THE CALLSIGN GOES INTO THE CONTROL.

    It used to add an EMPTY row and leave the text here, for a paint handler
    in another unit to find by item position. See
    uMainForm.lstPossibleCallPrepareCanvas for the four defects that followed
    from a control that held no data. *)
  for TempIndex := 0 to PossibleCallList.NumberPossibleCalls - 1 do
     begin
     AddPossibleCall(string(PossibleCallList.List[TempIndex].Call),
                     PossibleCallList.List[TempIndex].Dupe);
     end;
  SelectPossibleCall(0);

  (* A CELL THAT CHANGES INVALIDATES ITSELF, so the forced repaint that used
    to be here is gone. It existed because every row held the same empty
    string, so the control could not tell its content had moved -- which is
    the defect NY4I reported on 2026-08-24 as "scp updated the first time but
    subsequent calls did not change from the prior values". *)
  //  FlagDupesInPossibleCallList(ActiveBand, ActiveMode, PossibleCallList);
  //  DisplayPossibleCalls{(PossibleCallList)};
end;

(* FILLS ONE REMAINING-MULTIPLIER WINDOW.

  EACH CELL IS RESOLVED HERE, AS IT IS ADDED (issue 216, decision A): its
  text and whether it has been worked come from
  uRemMults.ResolveRemainingMult and go into the window's grid, whose Cells
  then hold the text. The window shows the multiplier state AS OF THIS CALL,
  so every change to that state must be followed by
  VisibleLog.ShowRemainingMultipliers. Audited 2026-11-19, the changes and
  the call that follows each:
    * a QSO logged here, by the network, or from WSJT-X -- UpdateWindows
      (MainUnit.ReturnInSAPOpMode's log path, uNet NET_QSOINFO, uWSJTX);
    * a rescore, Edit QSO, a peer's edit or delete, the server-log catch-up
      and the startup load -- all LoadinLog, which ends in UpdateWindows;
    * a band or mode change -- RefreshAfterBandChange, logsubs2.ToggleModes,
      uRadioPolling.RunBandModeDisplay, logsubs1.SwapRadios;
    * the display mode, the domestic-name setting and the window's type --
      the settings' setters (uSettingsEffects) and logsubs2.SwapMultDisplay;
    * BAND MAP WORKED MULT LIMIT and COLOR, which decide and colour a cell's
      backup state (issue 357) -- their setters (uSettingsEffects).
  A cell that is stale is a missing call on that list, never a repaint.

  FOUR LABELS AND FOUR GOTOs ARE GONE, and the substitution is exact rather than
  tidy.  Each arm read

      if Settings.RemainingMults.DisplayMode = HiLight then goto AddX;
      if <still needed> then begin AddX: Add; end;

  which says: add it if we are highlighting, otherwise add it only if it is
  still needed.  That is `if HiLight or <still needed>`, one condition, same
  set of entries.  The goto existed to jump INTO the other branch's body, which
  is the shape that makes a filter hard to read. *)
procedure EditableLog.ShowRemMultsInWindow(Window: WindowsType; rmt:
  RemainingMultiplierType);
var
  i: integer;
  frm: TfrmRemMults;
  TempMultBand: BandType;
  HiLighting: boolean;
  zonesFromZero: boolean;
  (* The active contest, asked once per rebuild for the domestic count key
     (issue 357), never once per cell. *)
  contestRules: TContestBase;

  procedure Add(const aIndex: integer);
  var
    cellText: string;
    worked: boolean;
    workedCount: integer;
  begin
    (* The pair, as the pair: the window's cell is (kind, index) -- see
      TfrmRemMults.AddMult. It used to be packed into two 16-bit halves of
      one PtrInt here (pointer audit P9, item 5.1).

      HOW MANY TIMES, AND WHETHER A BACKUP IS WANTED (issue 357): the count
      goes after the name from the second working ('Oh 2'), and a multiplier
      worked fewer than BAND MAP WORKED MULT LIMIT times is the band map's
      orange -- uRemMultWorkState's rule, read from the same sheet cell. *)
    ResolveRemainingMult(rmt, aIndex, contestRules, cellText, worked, workedCount);
    frm.AddMult(rmt, aIndex,
                RemainingMultCellText(cellText, worked, workedCount),
                worked,
                RemainingMultWorkState(worked, workedCount,
                                       Settings.BandMap.WorkedMultLimit) = rwsBackupWanted);
  end;

begin
  if rmt = rmNoRemMultDisplay then
     begin
     Exit;
     end;
  if not tWindowsExist(Window) then
     begin
     Exit;
     end;

  frm := RemMultsForm(Window);
  if frm = nil then
     begin
     Exit;
     end;

  SetRemMultsColumnWidth;       // 4.71.2      // 4.83.0

  frm.Mults.BeginRebuild;

  if Settings.RemainingMults.DisplayMode = NoRemainingMults then
     begin
     // Emptied and repainted -- the old code did the same with LB_RESETCONTENT
     // followed by an InvalidateRect.
     frm.Mults.EndRebuild;
     Exit;
     end;

  HiLighting := Settings.RemainingMults.DisplayMode = HiLight;
  contestRules := ActiveContest(Contest);

  case rmt of

    rmDomestic:
      begin
        TempMultBand := GetAddMultBand(DomesticMultByBand, MultBand);
        for i := 0 to mo.DomList.Count - 1 do
           begin
           if HiLighting                                                   or
              (not mo.DomList.StringIsDupeByIndex(i, TempMultBand, MultMode)) then
              begin
              Add(i);
              end;
           end;
      end;

    rmPrefix:
      begin
        for i := 0 to mo.PrfList.Count - 1 do
           begin
           if HiLighting                                                or
              (not mo.PrfList.StringIsDupeByIndex(i, MultBand, MultMode)) then
              begin
              Add(i);
              end;
           end;
      end;

    rmZone:
      begin
        if MaxNumberOfZones <> 0 then
           begin
           (* Asked once, before the walk: the contest says whether it
             numbers its zones from zero (the European HF Championship and
             KVP, whose zone is the year licensed). It was
             `ContestSession.ZoneMult = EUHFCYear`, inside the loop -- M11 S5. *)
           zonesFromZero := ContestNumbersZonesFromZero(ActiveContest(Contest));
           (* The walk is the sheet's (issue 267): it asked zone i and listed
             zone i - 1 for the zero-based contests, so erase mode hid each
             year by the NEXT year's cell. *)
           for i in mo.RemainingZoneIndices(MaxNumberOfZones, zonesFromZero,
                                            HiLighting, MultBand, MultMode) do
              begin
              Add(i);
              end;
           end;
      end;

    rmDX:
      begin
        TempMultBand := GetAddMultBand(DXCCMultByBand, MultBand);
        for i := 0 to CTY.ctyNumberCountries - 1 do
           begin
           if CTY.ctyTable[i].VisibleInRM <> 2 then
              begin
              Continue;
              end;
           if HiLighting                                or
              mo.IsDXMult(i, TempMultBand, MultMode)    then
              begin
              Add(i);
              end;
           end;
      end;

  end;

  frm.Mults.EndRebuild;
end;

procedure EditableLog.ShowRemainingMultipliers;
begin

  if ActiveBand = NoBand then
     begin
     Exit;
     end;
  ShowRemMultsInWindow(tw_REMMULTSWINDOW_INDEX, RemainingMultDisplay);
  ShowRemMultsInWindow(tw_STATIONS_RM_DX, rmDX);
  ShowRemMultsInWindow(tw_STATIONS_RM_ZONE, rmZone);
  ShowRemMultsInWindow(tw_STATIONS_RM_DOM, rmDomestic);
  ShowRemMultsInWindow(tw_STATIONS_RM_PREFIX, rmPrefix);
end;

procedure EditableLog.DeleteLastLogEntry;

begin
end;

(* THE NAME FROM A RECENT QSO -- READ FROM THE LOG, NOT FROM THE WIDGET.

  THIS WAS THE LAST PLACE THE LISTVIEW WAS THE MODEL. It asked the control for
  the text of a cell, which meant the QSO data a CW message sends existed, at
  that moment, only as characters in a Win32 widget. That is what blocks the
  editable log from becoming an LCL virtual list: a TListView's TListItems would
  be EMPTY while the control was full, so this call would return nothing and no
  compiler would say a word. (The other such read, in LastEntry, was repointed
  at B4 and its old body is still commented out below it.)

  aBack IS AN OFFSET FROM THE NEWEST QSO, which is what LogSourceReadFromEnd
  takes: 1 is the newest. The single caller is Ctrl-W in LogSend, which wants
  "the last name logged" and passes 1.

  IT WAS A ROW until 2026-11-21. The old list view showed the last ROW COUNT
  records with the newest at the bottom, Ctrl-W passed row 4, and this read
  (ROW COUNT - 4) back from the end -- the newest QSO only while ROW COUNT was
  5. At 12 rows it sent the EIGHTH-newest QSO's name (read from the code, not
  observed). ROW COUNT is retired and the caller now says what it means.

  ONE EARLIER BEHAVIOUR CHANGE, AND IT WAS A FIX. With fewer QSOs than rows
  the widget filled from row 0 upward, so row 4 was EMPTY and Ctrl-W sent
  nothing at all -- silently, on the first four QSOs of every contest. Reading
  the log gives the newest QSO's name instead. Anyone who wants the old
  behaviour back wants a bug back.

  A LOG-BACKED READ CAN FAIL, and an empty Str20 is the right answer when it
  does -- the caller appends the result to a CW buffer, where '' sends nothing.
  That is exactly what the widget returned when the row was empty. *)
function EditableLog.LastName(aBack: integer): Str20;
var
  rec: ContestExchange;
begin
  Result := '';

  if not LogSourceOpen then
     begin
     Exit;
     end;

  try
     (* LogSourceReadFromEnd is independent of any sequential read in progress,
       so this cannot disturb a cursor another caller has open. *)
     if LogSourceReadFromEnd(aBack, rec) then
        begin
        Result := rec.Name;
        end;
  finally
     LogSourceClose;
  end;
end;

function EditableLog.LastEntry(InMyLog: boolean; let: LastEntryType):
  CallString;
var
  Offset: integer;
  records: Cardinal;
label
  ExitLabel;
begin
  FillChar(Result, SizeOf(Result), 0);
  if not LogSourceOpen then
     begin
     Exit;
     end;
  (* A RECORD COUNT, AND THE LOOP BOUND CHANGED WITH IT -- deliberately, and it
    is not an off-by-one.

    This was `GetFileSize div SizeOf(ContestExchange)`, which counts the HEADER
    as a record: it returns N + 1, so `1 to records - 1` walked 1..N and did
    reach every QSO. It was right only because SizeOfTLogHeader and
    SizeOf(ContestExchange) are BOTH 376 bytes. Nothing requires that, and one
    field added to TLogHeader would have silently dropped the oldest QSO from
    every reverse scan -- with no error, just a slightly wrong answer.

    LogSourceRecordCount returns N, so the bound becomes `1 to records`, which
    walks the same 1..N. Same records, stated rather than coincidental. *)
  records := LogSourceRecordCount;

  for Offset := 1 to records do
     begin
     if not LogSourceReadFromEnd(Offset, TempRXData) then
        begin
        goto ExitLabel;
        end;
     if InMyLog then
       if TempRXData.ceComputerID <> Settings.Computer.Id then
          begin
          Continue;
          end;
     if TempRXData.ceRecordKind <> rkQSO then
        begin
        Continue;
        end;
     if TempRXData.ceQSO_Deleted then
        begin
        Continue;
        end;
     if TempRXData.ceQSO_Deleted then
        begin
        Continue;
        end;

     case let of
       letCallsign:
         Result := TempRXData.Callsign;
       letQTHString:
         Result := TempRXData.QTHString;
     end;

     if IsAGoodCall(Result) then
        begin
        Break
        end
     else
        begin
        FillChar(Result, SizeOf(Result), 0);
        end;
     end;
  ExitLabel:
  LogSourceClose;
end;

{
function EditableLog.NumberNamesSentInEditableLog: integer;

var
  NumberNamesSent, Entry                : integer;

begin
  NumberNamesSent := 0;
  for Entry := 1 to NumberEditableLines do
    if Copy(LogEntries[Entry], LogEntryNameSentAddress, 1) = '*' then
      inc(NumberNamesSent);
  NumberNamesSentInEditableLog := NumberNamesSent;
end;
}

{ ONE PARTIAL MATCH INTO THE SCP WINDOW.

  Was LB_ADDSTRING followed by LB_SETITEMDATA carrying the dupe flag, into a
  list box the owner-draw then read back with LB_GETTEXT and LB_GETITEMDATA
  because it had no other way to know what it was painting.  The window keeps
  the pair itself now; MasterAddCall returns False when it is full, which is
  what the ItemsInMasterListBox / MaxItemsInMasterListBox pair was counting. }
procedure DisplaySCPCall(Call: CallString; Radio: RadioPtr {RadioType});
  {KK1L: 6.73 Added Radio to allow SO2R SCP}
begin
  if not MasterWindowOpen then
     begin
     Exit;
     end;

  MasterAddCall(string(Call),
                VisibleLog.CallIsADupe(Call, ActiveBand, ActiveMode));
end;



{procedure}function EditableLog.SuperCheckPartial(Call: CallString; Automatic:
  boolean; Radio: RadioPtr {RadioType}): boolean;
{KK1L: 6.73 Added Radio to allow SO2R SCP}

label
  NotAPartialCall, RememberNotAPartialCall;

var
  CallCD: CallString;

begin
  Result := False;
  if CD.SCPDisabledByApplication then
     begin
     Exit;
     end;
  if Call = LastSCPCall then
     begin
     Exit;
     end;
  (* A CONTEST THAT FORBIDS SUPER CHECK PARTIAL GETS NONE -- M9a. This was
    `Contest = WRTC`. *)
  if not (oaSuperCheckPartial in ContestIdentity(Contest).PermittedOperatingAids) then
     begin
     Exit;
     end;
  LastSCPCall := Call;

  SCPScreenFull := False;

  if Call = '' then
     begin
     //    if {VisibleDupesheetEnable and} not SuperDupeSheet then
                 {DisplayVisibleDupesheet (ActiveBand, ActiveMode)}
 //    CallsignsList.DisplayDupeSheet(Radio.BandMemory { BandMemory[Radio]}, Radio.ModeMemory { ModeMemory[Radio]}); {KK1L: 6.73 suppory SO2R SCP}
     //    else
     //      if not EditableLogDisplayed then        DisplayEditableLog(LogEntries);

     Exit;
     end;

  if Automatic then
     begin
     if length(Call) < Settings.Scp.MinimumLetters then
        begin
        LastSCPCall := '';
        Exit;
        end
     end
  else if length(Call) < 2 then
     begin
     LastSCPCall := '';
     Exit;
     end;

  if not CD.PartialCallSetup(Call) then
     begin
     Exit;
     end;

  //  EditableLogDisplayed := False;
    //  SaveSetAndClearActiveWindow(EditableLogWindow);

  GridSquareListShown := False;
  if not MasterWindowOpen then
     begin
     Exit;
     end;
  repeat
    CD.GetNextPartialCall(CallCD);
    if CallCD <> '' then
       begin
       DisplaySCPCall(CallCD, Radio); //KK1L: 6.73 Fixed proc to for SO2R
       end;
    if CallCD = Call then
       begin
       Result := True;
       end;
    //WLI        IF SCPScreenFull THEN Break;
  until (CallCD = '');

  // ONE REPAINT FOR THE WHOLE REBUILD.  The list box repainted per LB_ADDSTRING
  // and nobody chose that; a grid drawing from a model outside itself has to be
  // told when the model moved.  Same lesson as the possible-call list.
  MasterCallsUpdated;
end;

(* EditableLog.ShowMissingMultiplierReport(h: HWND) was removed 2026-09-05 --
  it had zero callers anywhere in the tree (a full-tree case-insensitive
  search found only its own declaration and this implementation) and its
  body was raw Win32: tCreateStaticWindow (CreateWindowEx of SS_* static
  controls) laid out by hand under a caller-supplied HWND, finished with
  Windows.SetWindowTextA(h, ...). Nothing on the LCL side is affected --
  there was no live caller to repoint. If a "missing multiplier report"
  window is wanted again, it should be a designed LCL form, not a caller
  that hands this routine a raw HWND to draw into. *)

function QuickEditResponseWithPartials(Prompt: Str80; MaxInputLength: integer):
  Str80;

var
  InputString: Str80;
  Key: Char;
  CWBeingSentAtStart: boolean;

begin
  CWBeingSentAtStart := CWStillBeingSent;

  //  SaveSetAndClearActiveWindow(QuickCommandWindow);

  DoABeep(PromptBeep);

  Write(Prompt);

  InputString := '';

  { If Settings.AltD.BufferEnable - then the initial entry will be either from
    the left over entry from before - or from the bandmap. }

  if (Settings.AltD.BufferEnable) and (Settings.So2r.TwoRadioMode) then
     begin
     if DupeInfoCall <> '' then
        begin
        InputString := DupeInfoCall
        end
     else
        begin
        InputString := DupeInfoCallPrompt;
        end;

     Write(InputString);
       {KK1L: 6.73 Display existing call (from band map) if there.}
     end
  else if K5KA.ModeEnabled then
     begin
     InputString := AutoAltDWindowString
     end
  else
     begin
     InputString := '';
     end;

  if InputString <> '' then
     begin
     Write(InputString);
     end;

  repeat
    repeat
      if K5KA.ModeEnabled and CWBeingSentAtStart then
        if not CWStillBeingSent then
           begin
           AutoAltDWindowString := InputString;
           QuickEditResponseWithPartials := '';
           //          RemoveAndRestorePreviousWindow;
           Exit;
           end;

    until NewKeyPressed;

    Key := UpCase(NewReadKey);

    case Key of
      EscapeKey:
        if InputString = '' then
           begin
           QuickEditResponseWithPartials := EscapeKey;
           //          RemoveAndRestorePreviousWindow;
           Exit;
           end
        else
           begin
           {WLI             GoToXY (WhereX - Length (InputString), WhereY);
                              ClrEol;
                             }InputString := '';
           end;

      BackSpace:
        begin
          if length(InputString) > 0 then
             begin
             InputString[0] := AnsiChar(length(InputString) - 1);
             {                    GoToXY (WhereX - 1, WhereY);
                                ClrEol;
            }
             if Settings.Scp.MinimumLetters > 0 then {KK1L: 6.73 Adds SCP to ALT-D entry}
                begin
                VisibleLog.SuperCheckPartial(InputString, True, InActiveRadioPtr);
                end;
                 {KK1L: 6.73 Added InactiveRadio}

             end;
        end;

      CarriageReturn:
        begin
          QuickEditResponseWithPartials := InputString;
          //          RemoveAndRestorePreviousWindow;
          Exit;
        end;

      SpaceBar:
        if K5KA.ModeEnabled and CWBeingSentAtStart then
           begin
           QuickEditResponseWithPartials := InputString;
           //          RemoveAndRestorePreviousWindow;
           Exit;
           end;

      NullKey:
        begin
        end;

    else
      if ((Key >= '0') and (Key <= '9')) or
        ((Key >= 'A') and (Key <= 'Z')) or
        (Key = '/') then
         begin
         {KK1L: 6.73 Overwrites band map callsign.}

         if (InputString = DupeInfoCallPrompt) or (InputString =
           DupeInfoCallPrompt) then
            begin
            {                           GoToXY (WhereX - Length (InputString), WhereY);
                                     ClrEol;
                                    }InputString := '';
            end;
         Write(Key);
         InputString := InputString + Key;

         if Settings.Scp.MinimumLetters > 0 then {KK1L: 6.73 Adds SCP to ALT-D entry}
            begin
            VisibleLog.SuperCheckPartial(InputString, True, InActiveRadioPtr);
            end;
             {KK1L: 6.73 Added InactiveRadio}

         end;

      if length(InputString) = MaxInputLength then
         begin
         QuickEditResponseWithPartials := InputString;
         //        RemoveAndRestorePreviousWindow;
         Exit;
         end;

    end; { of case }

  until False;
end;

function DomesticKeyKnownForCall(const Call: CallString): string;
var
  history: string;
  hint: string;
  key: string;
begin
  Result := '';
  history := CallsignsList.GetIniitialExchange(string(Call));
  if history = '' then
     begin
     Exit;
     end;
  (* THE HEADER'S OWN ROUTINE (issue 207): the key it gives is final. It is
    NOT mapped again -- a key is not always one of its own aliases
    (michigan_cty.dom's 'Presq = PRES'), and a second lookup lost it. *)
  if DomesticMultiplierOfRememberedExchange(Str14(history), hint, key) then
     begin
     Result := key;
     end;
end;

function SpotSectionHint(const Call: CallString; const Comment: AnsiString): string;
var
  candidates: TSpotCommentCandidates;
  key: string;
  i: integer;
  fromHistoryFile: boolean;
begin
  Result := '';
  if not ContestUsesDomesticFile(ActiveContest(Contest)) then
     begin
     Exit;
     end;
  (* A BEACON HAS NO SECTION OF OURS -- NY4I, 2026-11-05 -- and that includes
    one the call history or the log holds an entry for (W6WX is both the
    NCDXF beacon on 14100 and a contest station). Asked before anything. *)
  if SpotCommentIsABeacon(Comment) then
     begin
     Exit;
     end;
  (* A DX STATION IN A CONTEST WITH DOMESTIC COUNTRIES (ARRL 10 and 160, Field
    Day, the QSO parties' own lists -- ContestSetUpStatesDomesticCountries)
    sends no section, and a word of its comment is not one. An EMPTY list is a
    contest that states none (a DX contest) and is not asked about. *)
  if (DomesticCountries.Count > 0) and (not DomesticCountryCall(Call)) then
     begin
     Exit;
     end;
  (* THE ORDER (NY4I, 2026-11-07): (1) what the LOG or INITIAL.EX remembers
    for the call; (2) a section in the spot's comment -- typed by a spotter
    now, so it outranks (3) a CALL HISTORY FILE's entry, which may be years
    old; (4) no opinion. *)
  fromHistoryFile := CallsignsList.InitialExchangeIsFromCallHistory(string(Call));
  if not fromHistoryFile then
     begin
     Result := DomesticKeyKnownForCall(Call);
     if Result <> '' then
        begin
        Exit;
        end;
     end;
  SpotCommentCandidates(Comment, candidates);
  for i := Low(candidates) to High(candidates) do
     begin
     if DomesticKeyOfQTH(string(candidates[i]), key) and (key <> '') then
        begin
        Result := key;
        Exit;
        end;
     end;
  if fromHistoryFile then
     begin
     Result := DomesticKeyKnownForCall(Call);
     end;
end;

(* THE SECTION A CLUSTER SPOT FOR A TYPED CALL CARRIES (issue 12 follow-up,
  NY4I): the same answer the band map gives that spot -- SpotSectionHint, which
  itself lets the log and INITIAL.EX beat the comment and the comment beat a
  call history file -- gated on the
  same setting as DetermineSpotMultStatus, so the strip and the band map agree
  and switching the setting off removes both. '' when there is no spot, no
  hint or the setting is off. Main thread (the spot store's only writer). *)
function SpotHintForTypedCall(const Call: CallString): string;
var
  Spot: TSpotRecord;
begin
  Result := '';
  if not Settings.Cluster.SpotCommentMultiplier then
     begin
     Exit;
     end;
  if (SpotsList <> nil) and SpotsList.FindSpotByCall(Call, ActiveBand, Spot) then
     begin
     Result := SpotSectionHint(Spot.FCall, SpotNotesText(Spot));
     end;
end;

procedure ShowNeedsForCall(const Call: CallString);
var
  TempString: ShortString;
  TempExchange: Str14;
  ParsedTempExchange: Str14;
  SpotHint: string;
begin
  (* Gav 4.44.8: uses the initial exchange and the previous QSO's domestic
    QTH to show the domestic multiplier status -- not for General QSO, a log
    (TContestBase.ShowsContestStatus, M9b). *)
  if not ContestIdentity(Contest).ShowsContestStatus then
     begin
     Exit;
     end;

  if DoingDomesticMults then
     begin
     TempString := Call;
     if TempString <> '' then
        begin
        TempExchange := CallsignsList.GetIniitialExchange(TempString);
        ParsedTempExchange := '';
        if TempExchange <> '' then
           begin
           ParsedTempExchange := DomStringParse(TempExchange);
           end;
        (* A CALL HISTORY FILE'S ENTRY YIELDS TO A SPOT COMMENT (NY4I,
          2026-11-07): the spot's answer is SpotSectionHint's, which itself
          ranks the comment above the file and falls back to the file. *)
        SpotHint := '';
        if (ParsedTempExchange <> '') and
           CallsignsList.InitialExchangeIsFromCallHistory(string(TempString)) then
           begin
           SpotHint := SpotHintForTypedCall(Call);
           end;
        if SpotHint <> '' then
           begin
           VisibleLog.ShowDomesticMultiplierStatus(Str10(SpotHint));
           end
        else if ParsedTempExchange <> '' then
           begin
           (* WHAT THE LOG OR INITIAL.EX REMEMBERS ALWAYS WINS over a spot. *)
           VisibleLog.ShowDomesticMultiplierStatus(ParsedTempExchange);
           end
        else
           begin
           (* NOTHING REMEMBERED, OR NO MULTIPLIER IN IT (issue 207): a
             cluster spot's comment may still name the section, as it does on
             the band map. Otherwise the call's own status -- not the
             previous call's header left on screen (Sweepstakes '18'). *)
           SpotHint := SpotHintForTypedCall(Call);
           if SpotHint <> '' then
              begin
              VisibleLog.ShowDomesticMultiplierStatus(Str10(SpotHint));
              end
           else
              begin
              VisibleLog.ShowMultiplierStatus(Call);
              end;
           end;
        VisibleLog.ShowQSOStatus(Call);
        end;
     end
  else
     begin
     VisibleLog.ShowMultiplierStatus(Call);
     VisibleLog.ShowQSOStatus(Call);
     end;
end;

(* THE LOOKUP TRACE -- ONE DEBUG LINE PER SOURCE THAT SUPPLIED SOMETHING for a
  call the operator has just typed, and one when nothing did, so tr4w.log can
  answer "where did that name / section come from". Called once per NEW call
  (ShowStationInformation's latch), never per keystroke. It reads exactly what
  the entry window reads and changes nothing:

    the exchange   TCallsignsList.ExchangeLayerOf -- the lookup order the
                   window uses: this contest's log, else INITIAL.EX, else the
                   call history file (a call history entry the log outranks is
                   named too, as not used);
    name, QTH ...  CD.GetEntry -- the TRMASTER.DTA record.

  Skipped when DEBUG is off: nothing below is worth its cost otherwise. *)
procedure LogLookupSources(const Call: CallString);
var
   lookupCall: CallString;
   data: DataBaseEntryRecord;
   exchange: string;
   history: string;
   what: string;
   source: string;
   historyPath: string;
   nameText: string;
   qsos: Byte;
   layer: TExchangeLayer;
   foundSomething: boolean;
begin
   if not logger.IsDebugEnabled then
      begin
      Exit;
      end;

   foundSomething := False;
   lookupCall := ShortString(RootCall(string(Call)));

   historyPath := LoadedCallHistoryPath;
   if historyPath = '' then
      begin
      historyPath := 'the call history file';
      end
   else
      begin
      historyPath := 'call history ' + historyPath + ' (' + DataFileTierOf(historyPath) + ')';
      end;

   layer := CallsignsList.ExchangeLayerOf(string(Call), exchange, qsos, history);
   case layer of
      xlLog:
         begin
         source := 'this contest''s log (' + IntToStr(qsos) + ' QSO(s) already with the call)';
         end;
      xlInitialEx:
         begin
         source := 'INITIAL.EX (' + Settings.Contest.InitialExchangeFilename + ')';
         end;
      xlCallHistory:
         begin
         source := historyPath;
         end;
   else
      source := '';
   end;

   if layer <> xlNone then
      begin
      foundSomething := True;
      what := '';
      LookupAddField(what, 'exchange', exchange);
      logger.Debug(LookupLogLine(string(Call), what, source));
      if (layer in [xlLog, xlInitialEx]) and (history <> '') and (history <> exchange) then
         begin
         what := '';
         LookupAddField(what, 'exchange', history);
         logger.Debug(LookupLogLine(string(Call), what,
                                    historyPath + ' -- NOT used, outranked by ' + source));
         end;
      end;

   if CD.GetEntry(lookupCall, data) then
      begin
      nameText := LowerCase(string(data.mName));
      if nameText <> '' then
         begin
         nameText[1] := UpCase(nameText[1]);
         end;
      what := '';
      LookupAddField(what, 'name', nameText);
      LookupAddField(what, 'QTH', string(data.QTH));
      LookupAddField(what, 'section', string(data.Section));
      LookupAddField(what, 'check', string(data.Check));
      LookupAddField(what, 'grid', string(data.Grid));
      LookupAddField(what, 'CQ zone', string(data.CQZone));
      LookupAddField(what, 'ITU zone', string(data.ITUZone));
      LookupAddField(what, 'FOC number', string(data.FOC));
      LookupAddField(what, 'Ten-Ten', string(data.TENTEN));
      LookupAddField(what, 'previous call', string(data.OldCall));
      if what <> '' then
         begin
         foundSomething := True;
         logger.Debug(LookupLogLine(string(lookupCall), what,
                                    'TRMASTER.DTA (' + CharBufferText(CD.ActiveFilename) + ')'));
         end;
      end;

   if not foundSomething then
      begin
      logger.Debug(LookupNothingLine(string(Call)));
      end;

   (* THE LINES ABOVE SAY WHAT IS KNOWN; the contest may refuse to use it. *)
   if not ContestIdentity(Contest).ExchangeMayBePrefilledFromOutside then
      begin
      logger.Debug('[Lookup] this contest does not let outside sources fill the exchange');
      end;
   if not ContestIdentity(Contest).ExchangeMayBePrefilledFromThisLog then
      begin
      logger.Debug('[Lookup] this contest does not let an earlier contact fill the exchange');
      end;
end;

procedure ShowStationInformation(const Call: CallString);
begin
  { Took next line out in 6.27.  What if you are working the same guy
    on a different band?  I put it back in in 6.72 - and clared
    StationInformationCall when logging a QSO }
  (* THAT CLEAR MOVED, AND THE POST-LOG REFRESH WENT WITH IT (issue #100). D7
    e569269f (4.91.1, 2020) moved the reset from the head of LogContact to
    the end of TryLogContact, so the post-log call TryLogContact made here
    met this latch and did nothing from then on -- the needs strips kept the
    bands they showed before the QSO. LogContact now asks ShowNeedsForCall
    itself; this latch still stops the rest of this routine repeating. *)

  if Call = StationInformationCall then   // This is a flag to show we have been here before ny4i
     begin
     logger.debug('[ShowStationInformation] Exiting early because Call^ = StationInformationCall (%s)',[StationInformationCall]);
     Exit;
     end;

  logger.debug('>>> Entering ShowStationInformation with call of %s',[Call]);
  StationInformationCall := Call;

  //  if Copy(Call, 1, 3) = 'CQ-' then Exit;

  LogLookupSources(Call);

  ShowName(Call);

  if Settings.Qtc.Enable then
     begin
     DisplayQTCNumber(NumberQTCsThisStation(StandardCallFormat(Call, False)));
     end;

  ShowNeedsForCall(Call);

  DisplayUserInfo(Call);
  DisplayBeamHeading(Call, '');
  DisplayCountryName(Call);

end;

function DetermineQTCNumberAndQuanity(InputString: Str80;
  var QTCNumber: integer;
  var Quantity: integer): boolean;

var
  Result1: integer;
  QTCNumberString, NumberMessagesString: Str80;

begin
  DetermineQTCNumberAndQuanity := False;
  if InputString = '' then
     begin
     Exit;
     end;
  QTCNumberString := PrecedingString(InputString, '/');
  NumberMessagesString := PostcedingString(InputString, '/');

  if (QTCNumberString = '') or (NumberMessagesString = '') then
     begin
     DoABeep(Beepsingle);
     showwarning(TC_QTCPROCESSTERMINATED);
     Exit;
     end;

  ValChecked(QTCNumberString, QTCNumber, Result1);

  if Result1 <> 0 then
     begin
     DoABeep(Warning);
     showwarning(TC_QTCNUMBERILLEGALCHARACTERS);
     Exit;
     end;

  ValChecked(NumberMessagesString, Quantity, Result1);

  if Result1 <> 0 then
     begin
     DoABeep(Warning);
     showwarning(TC_NUMBERMESSAGESILLEGALCHARACTERS);
     Exit;
     end;

  if (Quantity < 1) or (Quantity > 10) then
     begin
     DoABeep(Warning);
     showwarning(TC_QTCPROCESSTERMINATEDINVALIDNUMBERM);
     Exit;
     end;

  DetermineQTCNumberAndQuanity := True;
end;

procedure AddQTCToQTCBuffer(var QTCBuffer: LogEntryArray; QTCString: Str80;
  Message: integer);

{ This procedure will add the indicated string to the proper message
  number of the QTCBuffer specified.  It will also display it in the
  proper place of the EditableLogWindow.                     }

begin
  GridSquareListShown := False;

  //  SaveAndSetActiveWindow(EditableLogWindow);

  case Message of
    1:
      begin
        QTCBuffer[1] := ' 1: ' + QTCString;
        {           GoToXY (1, 1);
                   ClrEol;
                   Write (QTCBuffer [1]);
                  }
      end;

    2:
      begin
        QTCBuffer[2] := ' 2: ' + QTCString;
        {           GoToXY (1, 2);
                   ClrEol;
                   Write (QTCBuffer [2]);
                  }
      end;

    3:
      begin
        QTCBuffer[3] := ' 3: ' + QTCString;
        {           GoToXY (1, 3);
                   ClrEol;
                   Write (QTCBuffer [3]);
                  }
      end;

    4:
      begin
        QTCBuffer[4] := ' 4: ' + QTCString;
        {           GoToXY (1, 4);
                   ClrEol;
                   Write (QTCBuffer [4]);
                  }
      end;

    5:
      begin
        QTCBuffer[5] := ' 5: ' + QTCString;
        {           GoToXY (1, 5);
                   ClrEol;
                   Write (QTCBuffer [5]);
                  }
      end;

    6:
      begin
        while length(QTCBuffer[1]) < 40 do
           begin
           QTCBuffer[1] := QTCBuffer[1] + ' ';
           end;
        QTCBuffer[1] := QTCBuffer[1] + ' 6: ' + QTCString;
        {           GoToXY (1, 1);
                   ClrEol;
                   Write (QTCBuffer [1]);
                  }
      end;

    7:
      begin
        while length(QTCBuffer[2]) < 40 do
           begin
           QTCBuffer[2] := QTCBuffer[2] + ' ';
           end;
        QTCBuffer[2] := QTCBuffer[2] + ' 7: ' + QTCString;
        {           GoToXY (1, 2);
                   ClrEol;
                   Write (QTCBuffer [2]);
                  }
      end;

    8:
      begin
        while length(QTCBuffer[3]) < 40 do
           begin
           QTCBuffer[3] := QTCBuffer[3] + ' ';
           end;
        QTCBuffer[3] := QTCBuffer[3] + ' 8: ' + QTCString;
        {           GoToXY (1, 3);
                   ClrEol;
                   Write (QTCBuffer [3]);
                  }
      end;

    9:
      begin
        while length(QTCBuffer[4]) < 40 do
           begin
           QTCBuffer[4] := QTCBuffer[4] + ' ';
           end;
        QTCBuffer[4] := QTCBuffer[4] + ' 9: ' + QTCString;
        {           GoToXY (1, 4);
                   ClrEol;
                   Write (QTCBuffer [4]);
                  }
      end;

    10:
      begin
        while length(QTCBuffer[5]) < 40 do
           begin
           QTCBuffer[5] := QTCBuffer[5] + ' ';
           end;
        QTCBuffer[5] := QTCBuffer[5] + '10: ' + QTCString;
        {           GoToXY (1, 5);
                   ClrEol;
                   Write (QTCBuffer [5]);
                  }
      end;

  end;
  //  RestorePreviousWindow;
end;

(* WHAT THE CONTEST LETS THE WINDOW OFFER FOR A CALL THE LIST REMEMBERS. *)
function RememberedExchangeToPrefill(const Call: CallString): string;
begin
  Result := CallsignsList.ExchangeToPrefill(
     string(Call),
     ContestIdentity(Contest).ExchangeMayBePrefilledFromOutside,
     ContestIdentity(Contest).ExchangeMayBePrefilledFromThisLog);
end;

(* THE CONTEST'S OWN ANSWER FROM THE CALL AND ITS CTY.DAT COUNTRY -- Q50, ruled
  2026-10-15: a Russian oblast, a QSO party's DX prefix. '' for every other
  contest and call, and for a contest that does not let CTY.DAT fill the
  exchange. The call goes as typed. ContestIdentity: the rule needs no station. *)
function PrefillFromCall(const Call: CallString): string;
begin
  if (not ContestIdentity(Contest).ExchangeMayBePrefilledFromCountryFile) or
     (not ContestIdentity(Contest).InitialExchangeFromCall(string(Call),
                                                           ctyGetCountryID(string(Call)),
                                                           Result))        then
     begin
     Result := '';
     end;
end;

function InitialExchangeEntry(Call: CallString): string;

{ This function will give you an initial exchange window entry if it
  thinks it knows what the guy will send.                            }

var
  CharPosition, Zone {, Result1}: integer;
  TestString: ShortString;
  StandardCall, Command: Str20;
  Exchange: Str80;
  CustomString, TempString: ShortString;
  TempExchange: ContestExchange;
  data: DataBaseEntryRecord;
  TempZone: Byte;
  heading : Integer;
  (* The zone a call-history entry offers -- InitialZoneFromCallHistory. *)
  historyZone: ShortString;
  (* The contest lets CTY.DAT fill the exchange. *)
  fromCountryFile: boolean;
begin
  {TR6.74 - Removed any manipulation of IntialExchangePutUp from this
   routine.  It is up to whomever calls it to decide if they want to
   change the state of that variable. }

  { InitialExchangePutUp := False; }
  InitialExchangeEntry := ' ';
  if not IsAGoodCall(Call) then
     begin
     Exit;
     end;

  //  TempString := VisibleLog.GetInitialExchangeFromEditableLog(Call);

  { THE LINE ABOVE IS THE ONLY THING THAT EVER SET TempString, and it is
    commented out -- so the test below read an uninitialised local
    ShortString. Its length byte is whatever the stack held, so the window
    filled with binary garbage, and worse: non-empty garbage made both this
    test and the "if TempString = ''" below FALSE, which skipped the
    callsigns-list lookup AND the computed exchange. The garbage then went
    straight to the operator as the initial exchange.

    Inherited from D7, where the same line is commented out (C:\TR4W
    logedit.pas:2302). It rarely bit under Delphi because that stack was
    usually zero there; FPC's is not, which is the same way the dangling
    PChar in the Cabrillo writer surfaced. }
  TempString := '';

    if ((TempString = '') and (not Settings.InitialExchange.Reverse)) then
       begin
       TempString := ShortString(RememberedExchangeToPrefill(Call));
       end;

  (* EVERYTHING BELOW ASKS AN OUTSIDE SOURCE, so a contest that refuses them
    stops here, whatever INITIAL EXCHANGE SOURCE says. What the contest itself
    reads from the call and CTY.DAT is a question of its own. *)
  fromCountryFile := ContestIdentity(Contest).ExchangeMayBePrefilledFromCountryFile;
  if (TempString = '') and
     (not ContestIdentity(Contest).ExchangeMayBePrefilledFromOutside) then
     begin
     if not Settings.InitialExchange.Reverse then
        begin
        InitialExchangeEntry := ' ' + PrefillFromCall(Call);
        end;
     Exit;
     end;
  //  GetInitialExchange(Call);

  //  if ActiveExchange = RSTPrefectureExchange then TempString := Copy(TempString, 2, 10);

  if TempString = '' then
     begin
     StandardCall := StandardCallFormat(Call, True);

     case ContestSession.InitialExchange of

       CustomInitialExchange:
         begin
           Exchange := '';

           CustomString :=
              ShortString(Settings.Contest.CustomInitialExchangeString);

           while CustomString <> '' do
              begin
              Command := RemoveFirstString(CustomString);

              if Command = 'CQZONE' then
                if CD.GetEntry(Call, data) and (data.CQZone <> '') then
                   begin
                   Exchange := Exchange + data.CQZone + ' '
                   end
                else
                   begin
                   Zone := ctyGetCQZone(Call);

                   if fromCountryFile and (Zone > 0) then
                      begin
                      Str(Zone, TempString);
                      Exchange := Exchange + TempString + ' ';
                      end;
                   end;

              if Command = 'ITUZONE' then
                if CD.GetEntry(Call, data) and (data.ITUZone <> '') then
                   begin
                   Exchange := Exchange + data.ITUZone + ' '
                   end
                else
                   begin
                   Zone := ctyGetITUZone(Call);

                   if fromCountryFile and (Zone > 0) then
                      begin
                      Str(Zone, TempString);
                      Exchange := Exchange + TempString + ' ';
                      end;
                   end;

              if Command = 'NAME' then
                if CD.GetEntry(StandardCall, data) and (data.mName <> '') then
                   begin
                   Exchange := Exchange + data.mName + ' ';
                   end;

              if Command = 'QTH' then
                if CD.GetEntry(Call, data) and (data.QTH <> '') then
                   begin
                   Exchange := Exchange + data.QTH + ' ';
                   end;

              if Command = 'SECTION' then
                if CD.GetEntry(Call, data) and (data.Section <> '') then
                   begin
                   Exchange := Exchange + data.Section + ' ';
                   end;

              if Command = 'USER1' then
                if CD.GetEntry(Call, data) and (data.User1 <> '') then
                   begin
                   Exchange := Exchange + data.User1 ; // hh
                   end;

              if Command = 'USER2' then
                if CD.GetEntry(Call, data) and (data.User2 <> '') then
                   begin
                   Exchange := Exchange + data.User2 + ' ';
                   end;

              if Command = 'USER3' then
                if CD.GetEntry(Call, data) and (data.User3 <> '') then
                   begin
                   Exchange := Exchange + data.User3 + ' ';
                   end;

              if Command = 'USER4' then
                if CD.GetEntry(Call, data) and (data.User4 <> '') then
                   begin
                   Exchange := Exchange + data.User4 + ' ';
                   end;

              if Command = 'USER5' then
                if CD.GetEntry(Call, data) and (data.User5 <> '') then
                   begin
                   Exchange := Exchange + data.User5 + ' ';
                   end;

              if Command = 'GRID' then
                if CD.GetEntry(Call, data) and (data.Grid <> '') then
                   begin
                   Exchange := Exchange + data.Grid + ' ';

                   if (Settings.My.ResolvedGrid <> '') and LooksLikeAGrid(data.Grid) then
                      begin
                      //                  SaveSetAndClearActiveWindow(BeamHeadingWindow);
                      Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, data.Grid));
                      //                  Write(data.Grid, ' at ', Heading, '?');
                                                //                  RestorePreviousWindow;
                      end;
                   end;

              if Command = 'FOC' then
                if CD.GetEntry(StandardCall, data) and (data.FOC <> '') then
                   begin
                   Exchange := Exchange + data.FOC + ' ';
                   end;

              if Command = 'CHECK' then
                if CD.GetEntry(Call, data) and (data.Check <> '') then
                   begin
                   Exchange := Exchange + data.Check + ' ';
                   end;

              if Command = 'OLDCALL' then
                if CD.GetEntry(Call, data) and (data.OldCall <> '') then
                   begin
                   Exchange := Exchange + data.OldCall + ' ';
                   end;

              if Command = 'TENTEN' then
                if CD.GetEntry(Call, data) and (data.TENTEN <> '') then
                   begin
                   Exchange := Exchange + data.TENTEN + ' ';
                   end;

              end;
           if Exchange <> '' then
              begin
              getridofpostcedingspaces(Exchange);    // 4.123.9
              InitialExchangeEntry := '' + Exchange + ' '; // Issue151
              end
             else
                begin
                InitialExchangeEntry := RememberedExchangeToPrefill(Call);
                end;
           CheckAndSetInitialExchangeCursorPos;
           //          if Settings.Contest.InitialExchangeOverwrite then Windows.SendMessage(ExchangeWindowHandle, EM_SETSEL, 0, -1);
           //                                      InitialExchangePutUp := True; {KK1L: 6.70 For custom typing any character overwrites the whole exchange.}
           Exit;
         end;

       ZoneInitialExchange:
         begin
           if LegacyContestOf(Contest) in [OZCR_O, OZCR_Z] then
              begin
              //        if length(Call) = 3 then if Call[1] = 'R' then {if Call[2] in ['0'..'1'] then} Exit;
              if Call[1] = 'R' then
                if Call[2] in ['3'] then
                  if Call[3] in ['0'..'9'] then
                     begin
                     Exit;
                     end;
              end;

           if ContestSession.Exchange = RSTZoneOrDomesticQTH then
             if DomesticCountryCall(Call) then
                begin
                Result := '';
                Exit;
                end;

           (* A STATION THAT SENDS NO ZONE IS OFFERED NONE -- NY4I,
             2026-12-15 (bench: the Croatian DX contest pre-filled 9A4DS with
             '28', CTY.DAT's ITU zone; a Croatian station sends a county).
             The contest's answer for the call's CTY country, before the call
             history and CTY.DAT are asked. Every other contest answers True
             (pinned), so for them this arm is unchanged. Not the domestic
             country list: 9A on it would cost a DX entrant the 9A country
             multiplier (GetDXQTH). *)
           if not ContestReceivedExchangeCarriesZoneFrom(ActiveContest(Contest),
                                                         ctyGetCountryID(string(Call))) then
              begin
              Result := '';
              Exit;
              end;

           if LegacyContestOf(Contest) in [RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB] then
              begin
              Result := '';
              Command := GetOblast(Call);
              case Command[1] of
                '1', '2': Result := '1';
                '3', '4', '6': Result := '2';
                '9':
                  begin
                    case Command[2] of

                      'A', 'B', 'C', 'D', 'F', 'G', 'L', 'Q', 'R', 'S', 'T', 'W',
                        'X': Result := '3';
                      'H', 'J', 'K', 'M', 'O', 'U', 'Y', 'Z': Result := '4';
                    end;
                  end;

                '0':
                  begin
                    case Command[2] of

                      'A', 'W', 'Y': Result := '4';
                      'B', 'H', 'O', 'S', 'T', 'U', 'V': Result := '5';
                      'J', 'C', 'D', 'F', 'Q', 'L': Result := '6';
                      'I', 'K', 'X', 'Z': Result := '7';
                    end;
                  end;

              end;
              Exit;
              end;

           if CD.GetEntry(Call, data) then
              begin
              (* WHICH ZONE THE ENTRY OFFERS -- M11 S5: the contest's zone
                list, through InitialZoneFromCallHistory (the old rule, exactly
                -- it read `ContestSession.ZoneMult = ITUZones`). The ' ' in
                front is KK1L's (6.73, "K9PG forgets to add it").

                The ACTIVE contest, like every other zone reader (M11 S5 part
                2). Part 1 asked ContestIdentity here because an
                ActiveContest call between two call-history lookups moved
                the stack residue LOGSCP.BestTwoLetters read for a call
                containing 'JA' (plan F22); BestTwoLetters zeroes its array
                since a8186905, so nothing here depends on what ran between
                lookups. The answer is the same either way -- "ITU or not"
                depends on no entrant for any contest, pinned in
                uTestZoneMultiplier.Test_TheITUQuestionDependsOnNoStation.
                Once per initial exchange that TRMASTER answers, not per
                row. *)
              if InitialZoneFromCallHistory(
                    ContestZoneMultiplierZones(ActiveContest(Contest)),
                    data.CQZone, data.ITUZone, historyZone) then
                 begin
                 InitialExchangeEntry := ' ' + historyZone;
                 Exit;
                 end;
              end;

           //ctyLocateCall(Call, TempQTH);
           //if TempQTH.Zone > 0 then Str(TempQTH.Zone, TempString);
           { ctyGetZone reports failure with TWO different values, and they
             mean different things: DUMMYZONE (255) when the call could not be
             located at all, and 0 when it WAS located but no zone could be
             resolved for the active zone mode -- uctydat.pas initialises
             Result to 0 and falls back to it.  Guarding on DUMMYZONE alone let
             the 0 through, and Str() then wrote a literal "0" into the
             operator's exchange window as though it were a real zone
             (reported by NY4I against CQP, 2026-08-31).

             Note the guard needs BOTH tests, not just "> 0": DUMMYZONE is 255,
             so a "> 0" test on its own would print 255 for a call that could
             not be located.  Every other zone call site in this tree tests
             only "> 0" -- including two in the CustomInitialExchange arm of
             this same function -- so they carry that inverse gap. Left alone
             here deliberately: that is a separate defect on display paths this
             change is not about. }

           TempZone := ctyGetZone(Call);

           if fromCountryFile          and
              (TempZone <> DUMMYZONE)  and
              (TempZone <> 0)          then
              begin
              Str(TempZone, TempString);
              end;
           GetRidOfPrecedingSpaces(TempString);

           { A DebugFlag fallback that substituted a hardcoded '40' for an
             unresolved zone used to sit here.  It was removed (NY4I,
             2026-08-31): DebugFlag is set by the DEBUG and TRACE command-line
             parameters, which are in routine use, so this injected a fake zone
             into a live operator field rather than into anything diagnostic.
             An unresolved zone now yields an empty initial exchange in every
             build, which is what the rest of the tree already does. }

           { InitialExchangePutUp := TempString <> ''; }
         end;

       NameInitialExchange:
         begin
           TempString := CD.GetName(StandardCall);
           if TempString <> '' then
              begin
              TempString := TempString + ' ';
              end;
         end;

       NameQTHInitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            if data.mName <> '' then
               begin
               TempString := data.mName + ' ';
               end;
            if data.QTH <> '' then
               begin
               TempString := TempString + data.QTH + ' ';
               end;
            end;

       CheckSectionInitialExchange:
         if CD.GetEntry(Call, data) then
           if (data.Check <> '') and (data.Section <> '') then
              begin
              TempString := data.Check + data.Section + ' ';
              end;

       SectionInitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            if data.Section <> '' then
               begin
               TempString := data.Section + ' '
               end
            else
               begin
               TempString := GetVEInitialExchange(Call);
               end;
            end
         else
            begin
          
            TempString := GetVEInitialExchange(Call);
            end;

       QTHInitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            if data.QTH <> '' then
               begin
               TempString := data.QTH + ' '
               end
            else
               begin
               TempString := GetVEInitialExchange(Call);
               end;
            end
         else
            begin
            TempString := GetVEInitialExchange(Call);
            end;

       GridInitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.Grid;

            if (Settings.My.ResolvedGrid <> '') and LooksLikeAGrid(data.Grid) then
               begin
               //            SaveSetAndClearActiveWindow(BeamHeadingWindow);
               Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, data.Grid));
               //            Write(data.Grid, ' at ', Heading, '?');
                                 //            RestorePreviousWindow;
               end;
            end;

       FOCInitialExchange:
         if CD.GetEntry(StandardCall, data) then
            begin
            TempString := data.FOC;
            end;

       User1InitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.User1;
            end;

       User2InitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.User2;
            end;

       User3InitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.User3;
            end;

       User4InitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.User4;
            end;

       User5InitialExchange:
         if CD.GetEntry(Call, data) then
            begin
            TempString := data.User5;
            end;

     end; { if case }

     (* THE CONTEST'S OWN ANSWER FROM THE CALL, WHEN NOTHING ELSE GAVE ONE. *)
     if TempString = '' then
        begin
        TempString := ShortString(PrefillFromCall(Call));
        end;
     if Settings.InitialExchange.Reverse then
        begin
        TempString := ShortString(RememberedExchangeToPrefill(Call));
        end
       else
          begin
          InitialExchangeEntry := ' ' + TempString;
          end;

       {KK1L: 6.73 Added ' '. K9PG forgets to add it when cursor at start.}

     {        IF Settings.Contest.InitialExchangeOverwrite THEN
                InitialExchangePutUp := True; {KK1L: 6.73 Typing any character overwrites the whole exchange.}

     end
  else
     begin
     GetRidOfPrecedingSpaces(TempString); //n4af 4.31.7
     GetRidOfPostcedingSpaces(TempString);

     if (ContestSession.Exchange = QSONumberDomesticOrDXQTHExchange) or
       (ContestSession.Exchange = RSTAndFOCNumberExchange) or
       (ContestSession.Exchange = QSONumberDomesticQTHExchange) or
       (ContestSession.Exchange = QSONumberAndGridSquare) or
       (ContestSession.Exchange = RSTAndQSONumberOrDomesticQTHExchange) or
       (ContestSession.Exchange = RSTDomesticOrDXQTHExchange) or
       (ContestSession.Exchange = RSTDomesticQTHExchange) or
       (ContestSession.Exchange = RSTDomesticQTHOrQSONumberExchange) or
       (ContestSession.Exchange = RSTQSONumberAndDomesticQTHExchange) or
       (ContestSession.Exchange = QSONumberAndPossibleDomesticQTHExchange) or {KK1L: 6.73}
     (ContestSession.Exchange = RSTQSONumberAndPossibleDomesticQTHExchange) then
        begin
        for CharPosition := 1 to length(TempString) do
          if Copy(TempString, CharPosition, 1) = ' ' then
             begin
             TempString[CharPosition] := '/';
             end;
        end;

     {ua4wli 3.01}
     if ContestSession.Exchange = RSTZoneOrDomesticQTH then
       if DomesticCountryCall(Call) then
          begin
          TempString := RemoveLastString(TempString);
          end;
     if ContestSession.Exchange = QSONumberPrecedenceCheckDomesticQTHEXchange then
       // n4af 4.43.2
       if length(GetFirstString(TempString)) = 1 then // 4.43.2
         if StringIsAllNumbers(GetFirstString(TempString)) then // 4.43.2
            begin
            TempString := '0' + TempString; // 4.43.2
            end;

     {KK1L: 6.68 For IARU there was a problem with intial exchanges read from the log.}
     {           Both the zone and country are log entries, but only the zone is in the}
     {           exchange. This confused the parser. Only the first string (zone) is needed.}

     if (ContestSession.InitialExchange = ZoneInitialExchange) or (LegacyContestOf(Contest) = IARU) then
       {KK1L: 6.71 The init exchange bug came back when I changed the Initital exchange default}
       {           for IARU and WRTC!! Added the second line above.}
        begin
        TempString := RemoveFirstString(TempString);
        end;

     {KK1L: 6.73 Typing any character overwrites the whole exchange. Tree
     decided this was a good thing even for rover calls and moved it here }

  {       IF Settings.Contest.InitialExchangeOverwrite THEN InitialExchangePutUp := True;  }

     if ContestIdentity(Contest).PrefillJoinsTypedText(string(TempString)) then
        begin
        (* NO BLANK AHEAD: what is typed at the start joins the first word --
           issue 518, Sweepstakes' serial and precedence. *)
        InitialExchangeEntry := TempString + ' ';
        end
     else if not RoverCall(Call) then
        begin
        InitialExchangeEntry := ' ' + TempString + ' ';
          {KK1L: 6.73 Added ' '. K9PG forgets to add it.}
        end
     else
        begin
        InitialExchangeEntry := TempString;
          {KK1L: 6.73 Per Tree to fix VHF rover problem.}

        {           InitialExchangePutUp := True; }
        end;
     //         curspos := length(Result);
 //    Frm.ExchangeWindow . SetFocus;
   if not ie_check then
      begin
      tExchangeWindowSetFocus;
      end;

     if Settings.Contest.InitialExchangeOverwrite then
        begin
        SetEntrySel(TR4WExchangeEdit, 0, -1);     //hh
        InitialExchangePutUp := ExchangeWindowString <> '';
        end;

     end;

 while TempString <> '' do
    begin
    { was FirstString before 6.43 }

    TestString := RemoveLastString(TempString);

    if (Settings.My.ResolvedGrid <> '') and LooksLikeAGrid(TestString) then
       begin
       //      SaveSetAndClearActiveWindow(BeamHeadingWindow);
       Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, TestString));
       //               Write(TestString, ' ', Heading, '?');
       TestString := TestString + ' ' + IntToStr(Heading) + '*';
       {               if Settings.Log.DistanceMode <> NoDistanceDisplay then
                        begin
                           Distance := GetDisplayDistanceBetweenGrids(Settings.My.ResolvedGrid, TestString);

                           if Settings.Log.DistanceMode = DistanceMiles then
                              begin
                                 Distance := round(Distance / 1.6);
      //                           Write(' ', Distance, 'm');
                     TestString := TestString + ' ' + IntToStr(Distance) + 'm';
                              end
                           else
       //                       Write(' ', Distance, 'km');
                      TestString := TestString + ' ' + IntToStr(Distance) + 'km';
                           Frm.BeamHeadingWindow . Caption := TestString;
                        end;
      }
                      //      RestorePreviousWindow;

       end;

    if DoingDomesticMults then // Gav 4.44.8    Uncommented this section
      if not StringIsAllNumbersOrSpaces(TestString) then
         begin
         TempExchange.QTHString := TestString;

         if FoundDomesticQTH(TempExchange) then
            begin
            VisibleLog.ShowDomesticMultiplierStatus(TempExchange.DomesticQTH);
            Exit;
            end;
         end
      else if ContestSession.Exchange = RSTPrefectureExchange then
         begin
         TempExchange.QTHString := 'p' + RemoveFirstString(TempString);
         logger.debug('Calling FoundDomesticQTH from InitialExchangeEntry');
         if FoundDomesticQTH(TempExchange) then
            begin
            VisibleLog.ShowDomesticMultiplierStatus(TempExchange.DomesticQTH);
            end;
         Exit;
         end;

    end;

  //{WLI}

end;

(* THE ONE SCORE -- M6, 2026-10-02 (docs/CONTEST_OWNERSHIP_DESIGN.md 5, 7.7).

  EVERY READER OF THE SCORE READS THIS: the score display (LOGWIND), the
  summary sheet and the Cabrillo CLAIMED-SCORE (POSTUNIT), the XML score
  report (LOGSUBS2), and the two score-posting clients (uGetScores, uHamScore).

  THE FORMULA AND THE BONUSES ARE THE CONTEST'S. This gathers the totals the
  program holds (uScoreTotals.GatherScoreTotals) and asks the session's
  contest for its final score -- TContestBase.FinalScore, the sponsor's
  formula plus the bonuses, over a read-only view of the log. Until M6 the
  formulas stood here: the Field Days, WAE's weighted multipliers, the
  Russian cups' points-plus-N-per-multiplier (read through
  ActiveQSOPointMethod, so an operator's QSO POINT METHOD line reached them in
  any contest), the Ukraine Championship, the Ural Cup and Missouri's
  bonuses. Each is its contest's class now.

  NO CONTEST IS NAMED HERE. The last was RSGB 1.8 MHz's "points times one",
  which is its class's formula since 2026-10-14 (design 7.13, Q33).

  OFF THE MAIN THREAD, THE LAST SCORE THE MAIN THREAD COMPUTED. The
  score-posting clients build their reports on worker threads. The final
  score reads the log through the store's one SQLite connection and the
  contest object ActiveContest owns, neither of which is safe to share; the
  main thread recomputes the score after every logged QSO (the score
  display), so the value they get is the one on the screen. A longint is read
  and written whole on every platform this builds for. *)
var
  LastMainThreadTotalScore: LONGINT = 0;

function TotalScore: LONGINT;
var
  totals: TScoreTotals;
begin
  if not OnMainThread then
     begin
     Result := LastMainThreadTotalScore;
     Exit;
     end;

  GatherScoreTotals(Contest, totals);
  Result := ContestFinalScore(Contest, totals);

  LastMainThreadTotalScore := Result;
end;

(* OFF THE MAIN THREAD, TotalScore's last value -- the same reason as
  TotalScore's. Both readers (the Cabrillo export and the summary sheet) run
  on the main thread. *)
function ClaimedScore: LONGINT;
var
  totals: TScoreTotals;
begin
  if not OnMainThread then
     begin
     Result := TotalScore;
     Exit;
     end;

  GatherScoreTotals(Contest, totals);
  Result := ContestClaimedScore(Contest, totals);
end;

procedure GatherScoreParts(aParts: TScoreParts);
var
  totals: TScoreTotals;
begin
  aParts.Clear;
  if not OnMainThread then
     begin
     Exit;
     end;

  GatherScoreTotals(Contest, totals);
  DescribeContestScoreParts(Contest, totals, aParts);
end;

(* THE PREFIX MULTIPLIER KEY IS THE CONTEST'S -- M11 S3, 2026-10-14.
  This was `case ContestSession.PrefixMult of`, an enum choosing the
  computation for the contest. Each prefix contest states its own rule in
  TContestBase.PrefixMultiplierKey now (the shared computations are
  uPrefixMultiplierKey), and the arms are gone; the GAGARINCUP callsign
  list went to its class with them.

  ONE ActiveContest PER QSO: it rebuilds the station on every call, so it
  is fetched here once and never per helper. A False answer leaves the
  QSO's prefix as it was, exactly as an arm that did not match did. *)
procedure SetPrefix(var RData: ContestExchange);
begin
  SetPrefix(ActiveContest(Contest), RData);
end;

procedure SetPrefix(aContest: TContestBase; var RData: ContestExchange);
var
  key: PrefixMultiplierString;
begin
  if ContestPrefixMultiplierKey(aContest, RData, key) then
     begin
     RData.Prefix := key;
     end;
end;

(* THE QSO'S DX QTH AND PREFIX -- M11 S4, 2026-10-14. The two steps every
  QSO entry path took (ParametersOkay's two exits, the WSJT-X logged-ADIF
  path), unchanged in order and in their tests, with the contest fetched
  ONCE: GetDXQTH now asks the contest for the DX key, and asking
  ActiveContest a second time for the prefix would rebuild the station
  twice per QSO. Whether to take the DX step is the contest's answer
  (HasDXMultiplier) since M11 S4 part 2, asked of the same object. *)
procedure SetDXQTHAndPrefix(var RData: ContestExchange);
var
  contestRules: TContestBase;
begin
  contestRules := ActiveContest(Contest);

  (* CLEARED FIRST: GetDXQTH and SetPrefix write only when there IS a key, and
    the entry record still holds the last one parsed. A refused DL exchange
    gave the next W5 a DL multiplier. *)
  if ContestHasDXMultiplier(contestRules) then
     begin
     RData.DXQTH := '';
     GetDXQTH(contestRules, RData);
     end;

  if ContestHasPrefixMultiplier(contestRules) then
     begin
     RData.Prefix := '';
     SetPrefix(contestRules, RData);
     end;
end;

(* DOES THE ACTIVE CONTEST HAVE A PREFIX MULTIPLIER AT THIS STATION? -- M11 S3
  part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S3, F20).

  This was ContestSession.DoingPrefixMults, `PrefixMult <> NoPrefixMults`
  over the kind FoundContest resolved once at set-up. The kind is deleted;
  the contest answers (TContestBase.HasPrefixMultiplier), against the
  station ActiveContest hands it on every call -- the station SetPrefix's
  key reads, so whether a prefix is set and what it is set to follow the
  same MY CALL (F20, closed).

  Every reader that asks with no contest object in hand asks here, so the
  question has one spelling outside the factory. A reader that already
  holds ActiveContest's object (LOGDUPE.SetMultFlags) asks
  ContestHasPrefixMultiplier on it instead of fetching it twice. *)
function DoingPrefixMults: boolean;
begin
   Result := ContestHasPrefixMultiplier(ActiveContest(Contest));
end;

(* DOES THE ACTIVE CONTEST HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4
  part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S4, F21).

  This was ContestSession.DoingDXMults, `DXMult <> NoDXMults` over the kind
  FoundContest resolved once at set-up. The kind is deleted; the contest
  answers (TContestBase.HasDXMultiplier), against the station ActiveContest
  hands it on every call -- the station GetDXQTH's key reads, so whether a
  DX QTH is set and what it is set to follow the same MY CALL (F21, closed).

  For a reader with no contest object in hand, as DoingPrefixMults is. A
  reader that already holds ActiveContest's object (SetMultFlags, the
  rescore, SetDXQTHAndPrefix, GetMultArray, FillVisibleBytes) asks
  ContestHasDXMultiplier on it instead of fetching it again. *)
function DoingDXMults: boolean;
begin
   Result := ContestHasDXMultiplier(ActiveContest(Contest));
end;

(* DOES THE ACTIVE CONTEST HAVE A ZONE MULTIPLIER AT THIS STATION? -- M11 S5
  part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S5).

  This was ContestSession.DoingZoneMults, `ZoneMult <> NoZoneMults` over the
  kind FoundContest resolved once at set-up. The kind is deleted; the
  contest answers (TContestBase.HasZoneMultiplier), against the station
  ActiveContest hands it on every call -- the station its zone count and
  zone list read, so all three follow the same MY CALL.

  For a reader with no contest object in hand, as DoingDXMults is. A reader
  that already holds ActiveContest's object (SetMultFlags, the rescore,
  GetMultArray, SetUpRemainingMultiplierArrays) asks
  ContestHasZoneMultiplier on it instead of fetching it again. *)
function DoingZoneMults: boolean;
begin
   Result := ContestHasZoneMultiplier(ActiveContest(Contest));
end;

(* DOES THE ACTIVE CONTEST HAVE A DOMESTIC MULTIPLIER AT THIS STATION? -- M11
  S6 part 2, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S6, F23).

  This was ContestSession.DoingDomesticMults, `DomesticMult <>
  NoDomesticMults` over the kind FoundContest resolved once at set-up. The
  kind is deleted; the contest answers (TContestBase.HasDomesticMultiplier),
  against the station ActiveContest hands it on every call -- the station its
  domestic rules read, so all of them follow the same MY CALL.

  For a reader with no contest object in hand, as DoingZoneMults is. A reader
  that already holds ActiveContest's object (SetMultFlags, LogContact,
  GetDomQTH, the Cabrillo writer, the ADIF import) asks
  ContestHasDomesticMultiplier on it instead of fetching it again. *)
function DoingDomesticMults: boolean;
begin
   Result := ContestHasDomesticMultiplier(ActiveContest(Contest));
end;

(* DOES aContest COUNT ANY MULTIPLIER AT ALL AT THIS STATION? -- M11 S4 part
  2, 2026-10-14. The four Doing* answers OR-ed, all four the contest's own
  since M11 S6 part 2 (the domestic one was the session's kind until then).

  ONE STATEMENT FOR TWO READERS that had each spelled it: the final score's
  "counts multipliers" (uScoreTotals.GatherScoreTotals) and the WSJT-X decode
  gate (uWSJTX). The contest is fetched ONCE for its four answers --
  ActiveContest rebuilds the station on every call. A domestic contest now
  pays that fetch here, where the session's field answered before; every DX,
  prefix and zone contest already did. *)
function DoingAnyMults(aContest: TContestHandle): boolean;
var
   contestRules: TContestBase;
begin
   contestRules := ActiveContest(aContest);
   Result := ContestHasDomesticMultiplier(contestRules) or
             ContestHasDXMultiplier(contestRules)       or
             ContestHasPrefixMultiplier(contestRules)   or
             ContestHasZoneMultiplier(contestRules);
end;

function ClassifyWorkingCall(const aCall: CallString; aBand: BandType;
                             aMode: ModeType; const aGrid: string;
                             aExtMode: ExtendedModeType): TCallWorkClass;
var
   call:     CallString;   (* CallIsADupe takes a var parameter *)
   domestic: integer;
begin
   Result := cwcNone;
   if VisibleLog = nil then
      begin
      Exit;
      end;
   call := aCall;

   if ContestIdentity(Contest).MarksDupes and
      VisibleLog.CallIsADupe(call, aBand, aMode, aExtMode) then
      begin
      Result := cwcDupe;
      Exit;
      end;

   (* A contest that counts no multiplier (ARRL-DIGI, CQ-WPX-DIGI score on QSO
     count) would answer False below anyway; skipping is cheaper and keeps
     the log free of multiplier lookups that cannot matter. *)
   if not DoingAnyMults(Contest) then
      begin
      Exit;
      end;

   if VisibleLog.DetermineIfNewMult(call, aBand, aMode) then
      begin
      Result := cwcNewMult;
      Exit;
      end;

   (* The grid's first two characters are the domestic key (the routine reads
     only those). *)
   if aGrid <> '' then
      begin
      domestic := 0;
      VisibleLog.DetermineIfNewDomesticMult(aGrid, aBand, aMode, domestic);
      if domestic = 1 then
         begin
         Result := cwcNewDomesticMult;
         end;
      end;
end;

(* EditableLog WAS AN OLD-STYLE object HELD BY VALUE; it is a class now
  (Issue 89, audit 6.3). It has no data fields of its own -- its 28 methods
  read the log source and the contest -- so nothing it held was lost. Created
  here and freed in finalization. *)
initialization
   VisibleLog := EditableLog.Create;

finalization
   VisibleLog.Free;
   VisibleLog := nil;

end.
