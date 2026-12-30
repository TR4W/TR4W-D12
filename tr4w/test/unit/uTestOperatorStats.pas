unit uTestOperatorStats;
{$I ..\..\src\tr4w.inc}

(* CONTACTS PER OPERATOR AND THE STATISTICS WINDOW (issue 184). *)

interface

uses
   SysUtils, Classes, DateUtils, Forms, uTR4WTestFramework,
   VC, utils_text, uOperatorList, uOperatorStats, uStatisticsForm, uAppStrings,
   uLogBinaryFile,       (* UnixUTCToQSOTime *)
   uSpotAge,             (* UTCNow *)
   LogStuff,             (* Sheet *)
   MainUnit,             (* ParseADIFRecord *)
   uSettingsModel,
   uTestAutomaticXQSO,   (* SourceText *)
   uTestShowOffScreen;

type
   TOperatorStatsTests = class(TTestCase)
   protected
      procedure Test_CountsTheLogAndTheLastHour;
      procedure Test_OnlyContactsCount;
      procedure Test_ContactsLeaveTheLastHour;
      procedure Test_AWrongDateIsNotThisHour;
      procedure Test_ClearEmptiesBoth;
      procedure Test_EmptiedWithTheTotals;
      procedure Test_TheLoaderAndTheLiveEntryFeedIt;
      procedure Test_TheWindowSlot;
      procedure Test_TheWindowShowsTheOperators;
      procedure Test_AnImportedContactHasAnOperator;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   NOW_UTC = 46000.5;

function QsoAt(const aOperator: string; const aWhen: TDateTime): ContestExchange;
begin
   Result := Default(ContestExchange);
   SetCharBuffer(Result.ceOperator, aOperator);
   Result.ceRecordKind := rkQSO;
   Result.Band := Band20;
   Result.Mode := CW;
   Result.tSysTime := UnixUTCToQSOTime(DateTimeToUnix(aWhen));
end;

procedure AddQsos(const aStats: TOperatorStats; const aOperator: string;
                  const aCount, aMinutesAgo: integer);
var
   i: integer;
begin
   for i := 1 to aCount do
      begin
      aStats.AddRecord(QsoAt(aOperator, IncMinute(NOW_UTC, -aMinutesAgo)), NOW_UTC);
      end;
end;

function LastHourOf(const aStats: TOperatorStats; const aOperator: string;
                    const aNow: TDateTime): integer;
var
   tally: TOperatorTally;
begin
   tally := TOperatorTally.Create;
   try
      aStats.CountLastHour(aNow, tally);
      Result := tally.ContactsOf(aOperator);
   finally
      tally.Free;
   end;
end;

procedure TOperatorStatsTests.Test_CountsTheLogAndTheLastHour;
var
   stats: TOperatorStats;
begin
   BeginTest('Test_CountsTheLogAndTheLastHour');
   stats := TOperatorStats.Create;
   try
      AddQsos(stats, 'W1AW', 3, 90);
      AddQsos(stats, 'NY4I', 2, 10);
      AddQsos(stats, 'ny4i', 3, 59);
      AddQsos(stats, 'NY4I', 1, 61);
      CheckEquals('NY4I W1AW', stats.All.ListText(' '), 'most contacts first');
      CheckEquals(6, stats.All.ContactsOf('NY4I'), 'NY4I, the log');
      CheckEquals(5, LastHourOf(stats, 'NY4I', NOW_UTC), 'NY4I, the last hour');
      CheckEquals(3, stats.All.ContactsOf('W1AW'), 'W1AW, the log');
      CheckEquals(0, LastHourOf(stats, 'W1AW', NOW_UTC), 'W1AW, the last hour');
   finally
      stats.Free;
   end;
end;

(* uOperatorList's rule: not a note, not a deleted QSO; an X-QSO is one. *)
procedure TOperatorStatsTests.Test_OnlyContactsCount;
var
   stats: TOperatorStats;
   qso: ContestExchange;
begin
   BeginTest('Test_OnlyContactsCount');
   stats := TOperatorStats.Create;
   try
      qso := QsoAt('NY4I', NOW_UTC);
      qso.ceRecordKind := rkNote;
      stats.AddRecord(qso, NOW_UTC);
      qso := QsoAt('NY4I', NOW_UTC);
      qso.ceQSO_Deleted := True;
      stats.AddRecord(qso, NOW_UTC);
      stats.AddRecord(QsoAt('', NOW_UTC), NOW_UTC);
      CheckEquals(0, stats.All.OperatorCount, 'nobody yet');
      CheckEquals(0, LastHourOf(stats, 'NY4I', NOW_UTC), 'nor in the last hour');
      qso := QsoAt('NY4I', NOW_UTC);
      qso.ceXQSO := True;
      stats.AddRecord(qso, NOW_UTC);
      CheckEquals(1, stats.All.ContactsOf('NY4I'), 'an X-QSO is a contact');
      CheckEquals(1, LastHourOf(stats, 'NY4I', NOW_UTC), 'in the last hour too');
   finally
      stats.Free;
   end;
end;

(* Without a new QSO: the clock alone takes them out. *)
procedure TOperatorStatsTests.Test_ContactsLeaveTheLastHour;
var
   stats: TOperatorStats;
begin
   BeginTest('Test_ContactsLeaveTheLastHour');
   stats := TOperatorStats.Create;
   try
      AddQsos(stats, 'NY4I', 2, 50);
      AddQsos(stats, 'NY4I', 1, 5);
      CheckEquals(3, LastHourOf(stats, 'NY4I', NOW_UTC), 'now');
      CheckEquals(1, LastHourOf(stats, 'NY4I', IncMinute(NOW_UTC, 15)), '15 minutes later');
      CheckEquals(0, LastHourOf(stats, 'NY4I', IncMinute(NOW_UTC, 60)), 'an hour later');
      CheckEquals(3, stats.All.ContactsOf('NY4I'), 'the log keeps them');
   finally
      stats.Free;
   end;
end;

procedure TOperatorStatsTests.Test_AWrongDateIsNotThisHour;
var
   stats: TOperatorStats;
begin
   BeginTest('Test_AWrongDateIsNotThisHour');
   stats := TOperatorStats.Create;
   try
      AddQsos(stats, 'NY4I', 1, -2);
      CheckEquals(1, LastHourOf(stats, 'NY4I', NOW_UTC), 'a clock 2 minutes ahead');
      stats.AddRecord(QsoAt('NY4I', IncYear(NOW_UTC, 1)), NOW_UTC);
      CheckEquals(1, LastHourOf(stats, 'NY4I', NOW_UTC), 'a date a year ahead');
      CheckEquals(2, stats.All.ContactsOf('NY4I'), 'both are in the log');
   finally
      stats.Free;
   end;
end;

procedure TOperatorStatsTests.Test_ClearEmptiesBoth;
var
   stats: TOperatorStats;
begin
   BeginTest('Test_ClearEmptiesBoth');
   stats := TOperatorStats.Create;
   try
      AddQsos(stats, 'NY4I', 2, 5);
      stats.Clear;
      CheckEquals(0, stats.All.OperatorCount, 'the log');
      CheckEquals(0, LastHourOf(stats, 'NY4I', NOW_UTC), 'the last hour');
      AddQsos(stats, 'W1AW', 1, 5);
      CheckEquals('W1AW', stats.All.ListText(' '), 'and it starts again');
   finally
      stats.Free;
   end;
end;

(* The loader empties the totals and reads the log again: counted twice otherwise. *)
procedure TOperatorStatsTests.Test_EmptiedWithTheTotals;
begin
   BeginTest('Test_EmptiedWithTheTotals');
   LogOperatorStats.Clear;
   CountOperatorOf(QsoAt('NY4I', UTCNow));
   CheckEquals(1, LogOperatorStats.All.ContactsOf('NY4I'), 'counted');
   CheckEquals(1, LastHourOf(LogOperatorStats, 'NY4I', UTCNow), 'in the last hour');
   Sheet.DisposeOfMemoryAndZeroTotals;
   CheckEquals(0, LogOperatorStats.All.OperatorCount, 'emptied with the totals');
end;

(* No unit test can run LoadinLog or LogContact (uTestContestById says why), so the two
  calls are read in the source: each before the test that leaves an X-QSO out. *)
procedure TOperatorStatsTests.Test_TheLoaderAndTheLiveEntryFeedIt;
var
   text, body: string;
   start, stop: integer;
begin
   BeginTest('Test_TheLoaderAndTheLiveEntryFeedIt');
   text := SourceText('MainUnit.pas');
   start := Pos('procedure LoadinLog;' + sLineBreak + 'label', text);
   CheckTrue(start > 0, 'the loader is found');
   body := Copy(text, start, MaxInt);
   start := Pos('CountOperatorOf(TempRXData);', body);
   stop := Pos('if StoredQSOCountsTowardTotals(TempRXData) then', body);
   CheckTrue((start > 0) and (start < stop), 'the loader counts every record');

   text := SourceText('trdos/logsubs2.pas');
   start := Pos('procedure LiveQSORelease(', text);
   CheckTrue(start > 0, 'the release of a logged QSO is found');
   body := Copy(text, start, MaxInt);
   start := Pos('CountOperatorOf(RXData);', body);
   stop := Pos('counted := QSOCountsTowardTotals(contestRules, RXData);', body);
   CheckTrue((start > 0) and (start < stop), 'a QSO just logged is counted');

   start := Pos('LogStoreStampOperator(RXData);', text);
   CheckTrue(start > 0, 'a QSO made here is given its operator');
   CheckTrue(start < Pos('aLeg.Packet := RXData;', text), 'before the network packet');
   CheckTrue(start < Pos('aLeg.Message := BuildLoggedQso(RXData,', text), 'and the loggers');
   CheckEquals(0, Pos('RXData.ceOperator := CurrentOperator', text), 'and by nothing else');
end;

procedure TOperatorStatsTests.Test_TheWindowSlot;
begin
   BeginTest('Test_TheWindowSlot');
   CheckEquals(10199 + Ord(tw_STATISTICSWINDOW_INDEX), menu_windows_statistics, 'menu id');
   CheckEquals('Statistics', WindowNames[tw_STATISTICSWINDOW_INDEX], 'saved-position key');
   CheckTrue(tw_STATISTICSWINDOW_INDEX <= LastManagedWindow, 'restored and saved');
end;

procedure TOperatorStatsTests.Test_TheWindowShowsTheOperators;
var
   form: TfrmStatistics;
   stats: TOperatorStats;

   function RowText(const aRow: integer): string;
   begin
      Result := string(form.grdOperators.Cells[STATS_COL_OPERATOR, aRow]) + ' ' +
                string(form.grdOperators.Cells[STATS_COL_QSOS, aRow]) + ' ' +
                string(form.grdOperators.Cells[STATS_COL_LAST_HOUR, aRow]);
   end;

begin
   BeginTest('Test_TheWindowShowsTheOperators');
   (* Before the first window: it registers the window classes. *)
   Application.Initialize;
   form := TfrmStatistics.Create(nil);
   stats := TOperatorStats.Create;
   try
      ShowOffScreen(form);
      (* The timer shows the open log's own; this test shows its sample. *)
      form.tmrRefresh.Enabled := False;
      form.ShowOperators(stats, NOW_UTC);
      CheckEquals(1, form.grdOperators.RowCount, 'an empty log: the headings alone');
      CheckEquals('Statistics', string(form.Caption), 'the title');
      CheckEquals('Operators', string(form.tabOperators.Caption), 'the tab');
      CheckEquals('Operator', string(form.grdOperators.Columns[STATS_COL_OPERATOR].Title.Caption), 'the name');
      CheckEquals('QSOs', string(form.grdOperators.Columns[STATS_COL_QSOS].Title.Caption), 'the log');
      CheckEquals('Last 60 min', string(form.grdOperators.Columns[STATS_COL_LAST_HOUR].Title.Caption), 'the last hour');

      AddQsos(stats, 'W1AW', 2, 90);
      AddQsos(stats, 'NY4I', 1, 10);
      form.ShowOperators(stats, NOW_UTC);
      CheckEquals(3, form.grdOperators.RowCount, 'two operators');
      CheckEquals('W1AW 2 0', RowText(1), 'the first');
      CheckEquals('NY4I 1 1', RowText(2), 'the second');

      AddQsos(stats, 'NY4I', 2, 5);
      form.ShowOperators(stats, NOW_UTC);
      CheckEquals('NY4I 3 3', RowText(1), 'NY4I passes W1AW');
      CheckEquals('W1AW 2 0', RowText(2), 'who is second now');

      stats.Clear;
      AddQsos(stats, 'W1AW', 1, 5);
      form.ShowOperators(stats, NOW_UTC);
      CheckEquals(2, form.grdOperators.RowCount, 'a row goes with its operator');
      CheckEquals('W1AW 1 1', RowText(1), 'the one left');
      CheckTrue(form.grdOperators.GridWidth <= form.grdOperators.ClientWidth, 'the columns fit');
   finally
      stats.Free;
      form.Free;
   end;
end;

(* Issue 184, NY4I: "If an ADIF import is done, but there is no operator, we take the
  station callsign as the operator." *)
procedure TOperatorStatsTests.Test_AnImportedContactHasAnOperator;
const
   RECORD_TEXT = '<CALL:5>K1ABC<BAND:3>20m<MODE:2>CW<QSO_DATE:8>20261201<TIME_ON:6>120000';
var
   oldOperator: OperatorType;
   oldCall: string;
   rx: ContestExchange;

   function OperatorOf(const aTags: string): string;
   begin
      rx.Clear;
      CheckTrue(ParseADIFRecord(RECORD_TEXT + aTags + '<EOR>', rx), 'the record is read');
      Result := CharBufferText(rx.ceOperator);
   end;

begin
   BeginTest('Test_AnImportedContactHasAnOperator');
   oldOperator := CurrentOperator;
   oldCall := Settings.My.Call;
   try
      Settings.My.Call := 'NY4I';
      SetCharBuffer(CurrentOperator, 'N1MM');
      CheckEquals('W1AW', OperatorOf('<OPERATOR:4>W1AW<STATION_CALLSIGN:5>W1AW4'), 'the one it names');
      CheckEquals('W4ABC', OperatorOf('<STATION_CALLSIGN:5>W4ABC'), 'none: its own station');
      CheckEquals('NY4I', OperatorOf(''), 'nor a station: ours, not who is logged in');

      rx.Clear;
      CheckTrue(ParseSessionADIFRecord(RECORD_TEXT + '<EOR>', rx), 'a WSJT-X contact');
      CheckEquals('N1MM', CharBufferText(rx.ceOperator), 'made now: who is logged in');
   finally
      CurrentOperator := oldOperator;
      Settings.My.Call := oldCall;
   end;
end;

procedure TOperatorStatsTests.RunAllTests;
begin
   Test_CountsTheLogAndTheLastHour;
   Test_OnlyContactsCount;
   Test_ContactsLeaveTheLastHour;
   Test_AWrongDateIsNotThisHour;
   Test_ClearEmptiesBoth;
   Test_EmptiedWithTheTotals;
   Test_TheLoaderAndTheLiveEntryFeedIt;
   Test_TheWindowSlot;
   Test_TheWindowShowsTheOperators;
   Test_AnImportedContactHasAnOperator;
end;

end.
