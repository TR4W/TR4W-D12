(* POTA'S LOG GRID: BOTH SIGNAL REPORTS, THE STATE AND THE PARKS -- issue 506
  (NY4I, 2026-12-22): "POTA log grid should show QTH and Park and signal
  report since in POTA operators do tend to give different signal reports."

  Three log columns were added for it (VC.LogColumnsType): RST S and RST R
  (ContestExchange.RSTSent / .RSTReceived, beside the call) and State
  (ContestExchange.DomesticQTH, before the QTH column, which POTA heads Park).
  Pinned here:

    - the columns themselves: their place in the enum (the grid shows columns
      in enum order), their COLUMN WIDTH tokens, their headings, and that no
      contest shows them unless it says so;
    - POTA states all four, and NO OTHER contest states any of the three new
      ones, at any roster station (a registry walk; the exhaustive per-contest
      pin is uTestLogColumnsStated's fixture);
    - what the grid SHOWS for an exchange typed through the REAL parser,
      LOGSTUFF.ProcessRSTAndPOTAPark, and the real row builder,
      MainUnit.LogRowTextFor -- NY4I's own case (a hunter at no park who gave
      a state) included;
    - an imported hunter's state, AS FOUND: TContestPOTA.ApplyADIFImport
      writes it into QTHString as well as DomesticQTH, so it shows under Park
      too. Reported on the issue, not changed here.

  THE PARSER'S REPORTS ARE SHOWN AS IT STORES THEM (NY4I, 2026-12-22): a
  report typed alone is RSTReceived, as in every other contest; 'sent/received'
  ('559/549', '559/', '/549') sets RSTSent too (pinned also by
  uTestReceivedParks). The grid does not reinterpret them. *)
unit uTestPOTALogColumns;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TPOTALogColumnsTests = class(TTestCase)
   private
      procedure Test_TheReportAndStateColumns;
      procedure Test_POTAStatesTheReportsTheStateAndTheParks;
      procedure Test_NoOtherContestShowsTheNewColumns;
      procedure Test_OnlyPOTAHasNoQSOPoints;
      procedure Test_TheGridShowsWhatWasTyped;
      procedure Test_ANoneReportIsABlankCell;
      procedure Test_AnImportedHunterAsFound;
      procedure Test_AParkThenAHunterThroughTheEngine;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uAppStrings,         (* first, so every unit below wins a shared name *)
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,    (* ContestIdentity, ContestHandleOf *)
   uADIF,               (* TADIFRecordTemps, InitADIFRecordTemps,
                           InitContestExchangeForParse, NeutralADIFImportSession *)
   uReceivedParks,      (* ReceivedParkList *)
   LogWind,             (* ActiveMode -- a report is read for the mode *)
   LogStuff,            (* ProcessRSTAndPOTAPark, DefaultRST *)
   MainUnit,            (* LogRowTextFor -- the log grid's row text *)
   (* STATIONS, DumpStation, TDumpStation -- the roster the fixture uses. *)
   uTestLogColumnsDump,
   (* ContestsToWalk, NewContestLike, HandleOf, IsLegacyContest, ContestWho. *)
   uTestRegisteredContests,
   (* Enter, SetUpSession, RestoreSession -- ParametersOkay as live entry runs it. *)
   uTestEngineEntry;

const
   (* THE THREE COLUMNS ISSUE 506 ADDED. *)
   NEW_COLUMNS: TLogColumnSet = [logColRSTSent, logColRSTReceived, logColState];

   (* Log grid positions no real column uses, so each cell under test is read
      back from exactly one place. *)
   SENT_PROBE_POS     = 240;
   RECEIVED_PROBE_POS = 241;
   STATE_PROBE_POS    = 242;
   PARK_PROBE_POS     = 243;

type
   (* The four POTA cells of one row. *)
   TPOTACells = record
      Sent:     string;
      Received: string;
      State:    string;
      Park:     string;
   end;

(* THE FOUR CELLS LogRowTextFor writes for aQso, with the four columns on. *)
function POTACells(const aQso: ContestExchange): TPOTACells;
var
   saved: array[0..3] of TLogColumnsInfo;
   row: TLogRowText;
begin
   saved[0] := ColumnsArray[logColRSTSent];
   saved[1] := ColumnsArray[logColRSTReceived];
   saved[2] := ColumnsArray[logColState];
   saved[3] := ColumnsArray[logColQTH];
   try
      ColumnsArray[logColRSTSent].Enable := True;
      ColumnsArray[logColRSTSent].pos := SENT_PROBE_POS;
      ColumnsArray[logColRSTReceived].Enable := True;
      ColumnsArray[logColRSTReceived].pos := RECEIVED_PROBE_POS;
      ColumnsArray[logColState].Enable := True;
      ColumnsArray[logColState].pos := STATE_PROBE_POS;
      ColumnsArray[logColQTH].Enable := True;
      ColumnsArray[logColQTH].pos := PARK_PROBE_POS;
      LogRowTextFor(aQso, row);
      Result.Sent := row[logColRSTSent];
      Result.Received := row[logColRSTReceived];
      Result.State := row[logColState];
      Result.Park := row[logColQTH];
   finally
      ColumnsArray[logColRSTSent] := saved[0];
      ColumnsArray[logColRSTReceived] := saved[1];
      ColumnsArray[logColState] := saved[2];
      ColumnsArray[logColQTH] := saved[3];
   end;
end;

(* A POTA QSO on phone, the way live entry starts one. *)
function POTAQSO: ContestExchange;
begin
   InitContestExchangeForParse(Result);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := ContestHandleOf(POTA);
   Result.Callsign := 'NY4I';
   Result.Band := Band20;
   Result.Mode := Phone;
   Result.ExtMode := eSSB;
   Result.Frequency := 14286000;
   Result.tSysTime.qtYear := 26;
   Result.tSysTime.qtMonth := 12;
   Result.tSysTime.qtDay := 22;
   Result.tSysTime.qtHour := 15;
   Result.NumberSent := -1;
end;

(* aText through the real POTA parser, on phone, with the default report the
   engine gives phone (MainUnit.ParametersOkay sets it before the parse). *)
function Typed(const aText: string): ContestExchange;
var
   hadMode: ModeType;
   hadDefault: Word;
begin
   Result := POTAQSO;
   hadMode := ActiveMode;
   hadDefault := DefaultRST;
   ActiveMode := Phone;
   DefaultRST := 59;
   try
      if not ProcessRSTAndPOTAPark(ShortString(aText), Result) then
         begin
         raise Exception.Create('the POTA parser refused ' + aText);
         end;
   finally
      ActiveMode := hadMode;
      DefaultRST := hadDefault;
   end;
end;

(* -------------------------------------------------------------------------- *)

(* THE COLUMNS: in the enum where the grid shows them -- the reports right
   after the call, the state right before the parks -- with tokens that are
   the COLUMN WIDTH keys and headings from the catalogue. Neither is shown by
   every contest. *)
procedure TPOTALogColumnsTests.Test_TheReportAndStateColumns;
begin
   BeginTest('Test_TheReportAndStateColumns');
   CheckTrue(Succ(logColCallsign) = logColRSTSent, 'RST S follows the call');
   CheckTrue(Succ(logColRSTSent) = logColRSTReceived, 'RST R follows RST S');
   CheckTrue(Succ(logColRSTReceived) = logColQTC, 'and QTC follows RST R, unshifted');
   CheckTrue(Succ(logColClass) = logColState, 'State follows Cl.');
   CheckTrue(Succ(logColState) = logColQTH, 'and the QTH (Park) column follows State');

   CheckEquals('RSTS', ColumnCanonicalName[logColRSTSent], 'RST S''s COLUMN WIDTH token');
   CheckEquals('RSTR', ColumnCanonicalName[logColRSTReceived], 'RST R''s COLUMN WIDTH token');
   CheckEquals('STATE', ColumnCanonicalName[logColState], 'State''s COLUMN WIDTH token');
   CheckEquals('QTC', ColumnCanonicalName[Succ(logColRSTReceived)], 'QTC keeps its token');
   CheckEquals('QTH', ColumnCanonicalName[Succ(logColState)], 'QTH keeps its token');

   CheckEquals('RST S', SLogColumnRSTSent, 'the RST S heading');
   CheckEquals('RST R', SLogColumnRSTReceived, 'the RST R heading');
   CheckEquals('State', SLogColumnState, 'the State heading');

   CheckTrue(NEW_COLUMNS * LOG_COLUMNS_ALWAYS_SHOWN = [],
             'none of the three is shown by every contest');
   CheckFalse(ColumnsArray[logColRSTSent].Enable or
              ColumnsArray[logColRSTReceived].Enable or
              ColumnsArray[logColState].Enable,
              'VC starts all three hidden');
end;

(* POTA STATES ALL FOUR: both reports, the state and the parks. *)
procedure TPOTALogColumnsTests.Test_POTAStatesTheReportsTheStateAndTheParks;
var
   columns: TLogColumnSet;
begin
   BeginTest('Test_POTAStatesTheReportsTheStateAndTheParks');
   columns := ContestIdentity(POTA).LogColumns;
   CheckTrue(logColRSTSent in columns, 'POTA shows the report sent');
   CheckTrue(logColRSTReceived in columns, 'POTA shows the report received');
   CheckTrue(logColState in columns, 'POTA shows the state the station gave');
   CheckTrue(logColQTH in columns, 'POTA shows the parks');
   CheckEquals(SLogColumnPark, ContestIdentity(POTA).QTHColumnHeading,
               'the parks column is still headed Park');
end;

(* NO OTHER CONTEST SHOWS ANY OF THE THREE, at any roster station. *)
procedure TPOTALogColumnsTests.Test_NoOtherContestShowsTheNewColumns;
var
   contests: TContestIdentityList;
   k: integer;
   s: TDumpStation;
   obj: TContestBase;
   shown: TLogColumnSet;
   sawPOTA: boolean;
begin
   BeginTest('Test_NoOtherContestShowsTheNewColumns');
   contests := ContestsToWalk;
   sawPOTA := False;
   for k := 0 to High(contests) do
      begin
      if IsLegacyContest(contests[k], POTA) then
         begin
         sawPOTA := True;
         Continue;
         end;
      for s := Low(TDumpStation) to High(TDumpStation) do
         begin
         obj := NewContestLike(contests[k], DumpStation(s, HandleOf(contests[k])));
         try
            shown := obj.LogColumns * NEW_COLUMNS;
         finally
            obj.Free;
         end;
         CheckTrue(shown = [], ContestWho(contests[k]) + ' at ' + STATIONS[s].Call +
                   ' shows none of RST S, RST R and State');
         end;
      end;
   CheckTrue(sawPOTA, 'the walk reached POTA');
end;

(* POTA IS THE ONLY CONTEST WITH NO QSO POINTS (NY4I, 2026-12-22: "POTA does
   not have points so we need a contest class option to not show points").
   TContestBase.HasQSOPoints answers True by a documented default; this walk
   is the pin that names every contest relying on it -- all but POTA. And the
   grid's Pts column follows it exactly, at every roster station, through
   ContestLogColumns, the one place the columns are composed. No contest (nil)
   shows Pts. *)
procedure TPOTALogColumnsTests.Test_OnlyPOTAHasNoQSOPoints;
var
   contests: TContestIdentityList;
   k: integer;
   s: TDumpStation;
   obj: TContestBase;
   isPOTA: boolean;
   sawPOTA: boolean;
begin
   BeginTest('Test_OnlyPOTAHasNoQSOPoints');
   contests := ContestsToWalk;
   sawPOTA := False;
   for k := 0 to High(contests) do
      begin
      isPOTA := IsLegacyContest(contests[k], POTA);
      if isPOTA then
         begin
         sawPOTA := True;
         end;
      CheckTrue(contests[k].HasQSOPoints = (not isPOTA),
                ContestWho(contests[k]) + ' has QSO points unless it is POTA');
      for s := Low(TDumpStation) to High(TDumpStation) do
         begin
         obj := NewContestLike(contests[k], DumpStation(s, HandleOf(contests[k])));
         try
            CheckTrue(obj.HasQSOPoints = (logColPoints in ContestLogColumns(obj)),
                      ContestWho(contests[k]) + ' at ' + STATIONS[s].Call +
                      ' shows Pts exactly when it has QSO points');
         finally
            obj.Free;
         end;
         end;
      end;
   CheckTrue(sawPOTA, 'the walk reached POTA');
   CheckTrue(logColPoints in ContestLogColumns(nil), 'no contest (nil) shows Pts');
end;

(* WHAT IS TYPED IS WHAT THE GRID SHOWS, through the real parser and the real
   row builder. *)
procedure TPOTALogColumnsTests.Test_TheGridShowsWhatWasTyped;
var
   cells: TPOTACells;
   qso: ContestExchange;
begin
   BeginTest('Test_TheGridShowsWhatWasTyped');

   (* NY4I's case: a hunter at no park who gave a report and his state. *)
   qso := Typed('57 OH');
   cells := POTACells(qso);
   CheckEquals('59', cells.Sent, 'no park: the default report sent');
   CheckEquals('57', cells.Received, 'no park: the report typed is the one received');
   CheckEquals('OH', cells.State, 'no park: the state he gave');
   CheckEquals('', cells.Park, 'no park: the Park cell is empty');

   (* An activator: a report and a park. *)
   qso := Typed('57 US-1880');
   cells := POTACells(qso);
   CheckEquals('57', cells.Received, 'a park: the report received');
   CheckEquals('', cells.State, 'a park and no state: the State cell is empty');
   CheckEquals('US-1880', cells.Park, 'a park: the park');

   (* Two reports, a two-fer and a state. *)
   qso := Typed('57/55 US-0663 US-1234 FL');
   cells := POTACells(qso);
   CheckEquals('57', cells.Sent, 'sent/received: the first is RST S');
   CheckEquals('55', cells.Received, 'and the second RST R');
   CheckEquals('FL', cells.State, 'the state beside the parks');
   CheckEquals('US-0663,US-1234', cells.Park, 'both parks');
   CheckEquals('US-0663,US-1234', ReceivedParkList(qso), 'one record holds both');
end;

(* A REPORT OF 0 IS NONE: a blank cell, as for every other number column. *)
procedure TPOTALogColumnsTests.Test_ANoneReportIsABlankCell;
var
   qso: ContestExchange;
   cells: TPOTACells;
begin
   BeginTest('Test_ANoneReportIsABlankCell');
   qso := POTAQSO;
   qso.RSTSent := 0;
   qso.RSTReceived := 0;
   qso.DomesticQTH := '';
   cells := POTACells(qso);
   CheckEquals('', cells.Sent, '0 sent: blank');
   CheckEquals('', cells.Received, '0 received: blank');
   CheckEquals('', cells.State, 'no state: blank');

   qso.RSTSent := 599;
   qso.RSTReceived := 579;
   cells := POTACells(qso);
   CheckEquals('599', cells.Sent, 'a CW report sent, as recorded');
   CheckEquals('579', cells.Received, 'a CW report received, as recorded');
end;

(* AN IMPORTED HUNTER'S STATE, AS FOUND: ApplyADIFImport writes a STATE into
   QTHString AND DomesticQTH, so it shows in the State column and, as before
   this issue, in the Park column too. Pinned so a change to it is seen. *)
procedure TPOTALogColumnsTests.Test_AnImportedHunterAsFound;
var
   t: TADIFRecordTemps;
   qso: ContestExchange;
   cells: TPOTACells;
begin
   BeginTest('Test_AnImportedHunterAsFound');
   InitADIFRecordTemps(t);
   t.State := 'OH';
   qso := POTAQSO;
   ContestIdentity(POTA).ApplyADIFImport(t, NeutralADIFImportSession, qso);
   cells := POTACells(qso);
   CheckEquals('OH', cells.State, 'an imported state is in the State column');
   CheckEquals('OH', cells.Park, 'AS FOUND: and in the Park column too');
end;

(* NY4I'S SEQUENCE THROUGH THE ENGINE (MainUnit.ParametersOkay, which sets the
   reports around the parse): an activator in a park, then a hunter in no park
   who gave his state. The second row shows the state and NO park. *)
procedure TPOTALogColumnsTests.Test_AParkThenAHunterThroughTheEngine;
var
   rx: ContestExchange;
   cells: TPOTACells;
begin
   BeginTest('Test_AParkThenAHunterThroughTheEngine');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      rx := Default(ContestExchange);
      (* SetUpSession is CW, where a report is three digits. *)
      CheckTrue(Enter('NY4I', '579 US-1880', rx), 'a park');
      cells := POTACells(rx);
      CheckEquals('579', cells.Received, 'the park row: the report typed is the one received');
      CheckEquals('', cells.State, 'the park row: no state');
      CheckEquals('US-1880', cells.Park, 'the park row: the park');

      rx := Default(ContestExchange);
      CheckTrue(Enter('NY4I', '559 OH', rx), 'then a hunter in no park');
      cells := POTACells(rx);
      CheckEquals('559', cells.Received, 'the hunter row: the report typed is the one received');
      CheckTrue(cells.Sent <> '', 'the hunter row: a report sent (the default)');
      CheckEquals('OH', cells.State, 'the hunter row: his state');
      CheckEquals('', cells.Park, 'the hunter row: no park');
   finally
      RestoreSession;
   end;
end;

procedure TPOTALogColumnsTests.RunAllTests;
begin
   Test_TheReportAndStateColumns;
   Test_POTAStatesTheReportsTheStateAndTheParks;
   Test_NoOtherContestShowsTheNewColumns;
   Test_OnlyPOTAHasNoQSOPoints;
   Test_TheGridShowsWhatWasTyped;
   Test_ANoneReportIsABlankCell;
   Test_AnImportedHunterAsFound;
   Test_AParkThenAHunterThroughTheEngine;
end;

end.
