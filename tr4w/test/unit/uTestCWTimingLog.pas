unit uTestCWTimingLog;
{$I ..\..\src\tr4w.inc}
(* THE CW TIMING LOG (uCWTimingLog, setting CW TIMING LOG), 2026-12-15.

  The builders are pure over the recorded arrays, so these tests feed them
  synthetic ticks with an IDENTITY converter (a tick is a microsecond) and
  pin every derived column, the statistics, the empty run, the idle fallback
  and the overflow. The setting is pinned as off by default, owned under its
  derived name, and surviving a JSON save and load.

  What is NOT here: the element path itself (it needs a keying thread and a
  port) -- that, and whether the numbers mean anything on a real adapter, is
  bench work (docs/BENCH_QUEUE.md). *)

interface

uses
   Classes,
   SysUtils,
   uTR4WTestFramework,
   uJSON,
   uSettingsModel,
   uCWTimingLog;

type
   TCWTimingLogTests = class(TTestCase)
   protected
      procedure Test_MsTextIsLocaleFreeAndSigned;
      procedure Test_CsvRowsFromSyntheticTicks;
      procedure Test_IdleGapUsesTheSleepInstead;
      procedure Test_SummaryStatistics;
      procedure Test_EmptyRunWritesNothing;
      procedure Test_OverflowStopsRecordingAndIsFlagged;
      procedure Test_FileName;
      procedure Test_SettingIsOffByDefaultAndRoundTrips;
      procedure Test_FilesThisRunAreTheOnesNoted;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   CRLF = #13#10;

(* A tick is a microsecond, so the expected values can be read off the input. *)
function IdentityMicros(const aTicks: Int64): Int64;
begin
   Result := aTicks;
end;

(* Three elements, every time chosen so each column is distinct:
    0 down 20 wpm 60 ms  before 0       after 100     slept 60150
    1 up   20 wpm 60 ms  before 60150   after 60200   slept 120250
    2 down 20 wpm 180 ms before 120250  after 120400  slept 300500 (last)
  aIdleBeforeLast marks element 2 as following an idle wait. *)
procedure FillThree(aRun: TCWTimingRun; aIdleBeforeLast: boolean);
begin
   aRun.Clear;
   (* Weight, Farnsworth, CT spacing and dit/dah ratio differ per row too:
     1.0 / off / off / 3, 1.2 / off / on / 4, 0.8 / 25 / off / 5. *)
   aRun.Add(True, 20, 60, 1.0, 0, False, 3, 0, 100, 60150);
   aRun.Add(False, 20, 60, 1.2, 0, True, 4, 60150, 60200, 120250);
   if aIdleBeforeLast then
      begin
      aRun.NoteIdle;
      end;
   aRun.Add(True, 20, 180, 0.8, 25, False, 5, 120250, 120400, 300500);
end;

procedure TCWTimingLogTests.Test_MsTextIsLocaleFreeAndSigned;
begin
   CheckEquals('0.000', CWTimingMsText(0), 'zero');
   CheckEquals('0.005', CWTimingMsText(5), 'five microseconds, padded');
   CheckEquals('60.100', CWTimingMsText(60100), 'a dit and a bit');
   CheckEquals('-1.500', CWTimingMsText(-1500), 'a short element is negative');
   CheckEquals('-0.050', CWTimingMsText(-50), 'negative below a millisecond keeps its sign');
end;

procedure TCWTimingLogTests.Test_CsvRowsFromSyntheticTicks;
var
   run: TCWTimingRun;
begin
   run := TCWTimingRun.Create;
   try
      FillThree(run, False);
      (* actual = next after - this after; the last element: slept - after.
        error = actual - requested; call = after - before; sleep = slept - after. *)
      CheckEquals(CW_TIMING_CSV_HEADER + CRLF +
                  '0,down,20,60,60.100,0.100,0.100,60.050,1.000,0,0,3' + CRLF +
                  '1,up,20,60,60.200,0.200,0.050,60.050,1.200,0,1,4' + CRLF +
                  '2,down,20,180,180.100,0.100,0.150,180.100,0.800,25,0,5' + CRLF,
                  CWTimingCsv(run, IdentityMicros),
                  'every column of every row, CRLF after each');
      CheckEquals('index,kind,wpm,requested_ms,actual_ms,error_ms,call_ms,sleep_ms,weight,farnsworth_wpm,ct_spacing,dit_dah_ratio',
                  CW_TIMING_CSV_HEADER, 'the header names the columns');
   finally
      run.Free;
   end;
end;

procedure TCWTimingLogTests.Test_IdleGapUsesTheSleepInstead;
var
   run: TCWTimingRun;
   csv: string;
begin
   run := TCWTimingRun.Create;
   try
      FillThree(run, True);
      csv := CWTimingCsv(run, IdentityMicros);
      (* Element 1 is followed by an idle wait: its actual is its own sleep
        (120250 - 60200), not the gap to element 2. *)
      CheckTrue(Pos(CRLF + '1,up,20,60,60.050,0.050,0.050,60.050,1.200,0,1,4' + CRLF, csv) > 0,
                'the element before an idle wait is timed by its sleep: ' + csv);
      CheckTrue(Pos(CRLF + '0,down,20,60,60.100,0.100,0.100,60.050,1.000,0,0,3' + CRLF, csv) > 0,
                'an element not before an idle wait is unchanged');
   finally
      run.Free;
   end;
end;

procedure TCWTimingLogTests.Test_SummaryStatistics;
var
   run: TCWTimingRun;
   summary: string;
begin
   run := TCWTimingRun.Create;
   try
      FillThree(run, False);
      summary := CWTimingSummaryText(run, IdentityMicros, 'K4', 'DTR=CW RTS=PTT, CW on DTR',
                                     'file x.csv');
      CheckTrue(Pos('[Keyer] CW timing on K4 (DTR=CW RTS=PTT, CW on DTR): ', summary) = 1,
                'names the radio and the lines: ' + summary);
      CheckTrue(Pos('2 key-down, 1 key-up elements', summary) > 0, 'counts: ' + summary);
      (* key-down errors 100, 100 us; calls 100, 150 us: mean 125, population sd 25. *)
      CheckTrue(Pos('key-down error ms min 0.100 mean 0.100 max 0.100 sd 0.000, ' +
                    'call ms min 0.100 mean 0.125 max 0.150 sd 0.025', summary) > 0,
                'key-down statistics: ' + summary);
      CheckTrue(Pos('key-up error ms min 0.200 mean 0.200 max 0.200 sd 0.000, ' +
                    'call ms min 0.050 mean 0.050 max 0.050 sd 0.000', summary) > 0,
                'key-up statistics: ' + summary);
      CheckTrue(Pos('RECORDING STOPPED', summary) = 0, 'no overflow note when none happened');
      CheckTrue(Pos('; file x.csv', summary) > 0, 'ends with where the file went');
   finally
      run.Free;
   end;
end;

procedure TCWTimingLogTests.Test_EmptyRunWritesNothing;
var
   run: TCWTimingRun;
begin
   run := TCWTimingRun.Create;
   try
      run.Clear;
      CheckEquals('', CWTimingCsv(run, IdentityMicros), 'an empty run has no CSV, so no file');
      CheckEquals('', CWTimingSummaryText(run, IdentityMicros, 'K4', 'lines', 'file'),
                  'and no summary line');
      CheckEquals('', CWTimingCsv(nil, IdentityMicros), 'nor does no recorder');

      (* Clear really empties a used recorder. *)
      FillThree(run, False);
      run.Clear;
      CheckEquals(0, run.Count, 'Clear empties it');
      CheckEquals('', CWTimingCsv(run, IdentityMicros), 'a cleared run is empty');
   finally
      run.Free;
   end;
end;

procedure TCWTimingLogTests.Test_OverflowStopsRecordingAndIsFlagged;
var
   run: TCWTimingRun;
   i: integer;
   summary: string;
begin
   run := TCWTimingRun.Create;
   try
      run.Clear;
      for i := 0 to CW_TIMING_CAPACITY - 1 do
         begin
         run.Add(Odd(i), 25, 48, 1.0, 0, False, 3, i * 100000, i * 100000 + 10, i * 100000 + 48010);
         end;
      CheckFalse(run.Overflowed, 'exactly full is not an overflow');
      run.Add(True, 25, 48, 1.0, 0, False, 3, 0, 0, 0);
      CheckTrue(run.Overflowed, 'one more is');
      CheckEquals(CW_TIMING_CAPACITY, run.Count, 'and it was not stored');
      summary := CWTimingSummaryText(run, IdentityMicros, 'K4', 'lines', 'file');
      CheckTrue(Pos('RECORDING STOPPED at ' + IntToStr(CW_TIMING_CAPACITY), summary) > 0,
                'the summary says the file is incomplete: ' + summary);
      run.Clear;
      CheckFalse(run.Overflowed, 'a new run starts without the flag');
   finally
      run.Free;
   end;
end;

procedure TCWTimingLogTests.Test_FileName;
var
   utc: TDateTime;
begin
   utc := EncodeDate(2026, 12, 5) + EncodeTime(3, 4, 5, 678);
   CheckEquals('cwtiming-20261205-030405.csv', CWTimingFileName(utc, 1),
               'UTC, zero-padded, seconds');
   CheckEquals('cwtiming-20261205-030405-2.csv', CWTimingFileName(utc, 2),
               'a second run in the same second');
end;

procedure TCWTimingLogTests.Test_SettingIsOffByDefaultAndRoundTrips;
var
   a: TR4WSettings;
   b: TR4WSettings;
   obj: TJSONObject;
   value: string;
begin
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      CheckFalse(a.Cw.TimingLog, 'CW TIMING LOG is off by default');
      CheckTrue(a.OwnsCommand('CW TIMING LOG'), 'its name derives from Cw.TimingLog');
      CheckTrue(a.TrySetByCommand('CW TIMING LOG', 'TRUE'), 'set by command');
      CheckTrue(a.Cw.TimingLog, 'the property took it');
      CheckTrue(a.TryGetByCommand('CW TIMING LOG', value), 'read by command');
      CheckEquals('TRUE', value, 'and renders as TRUE');

      obj := a.ToJSON;
      try
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckTrue(b.Cw.TimingLog, 'on survives a save and a load');
   finally
      b.Free;
      a.Free;
   end;
end;

(* THE SUPPORT ZIP BUNDLES THE FILES THIS RUN WROTE, so the list holds exactly
  the paths noted, once each, in the order written, and what a caller gets is
  a copy it may free or change. Another file in the directory is never in it
  because nothing ever noted it. *)
procedure TCWTimingLogTests.Test_FilesThisRunAreTheOnesNoted;
var
   first: TStringList;
   second: TStringList;
begin
   ForgetCWTimingFiles;
   first := CWTimingFilesThisRun;
   try
      CheckEquals(0, first.Count, 'nothing noted: nothing to bundle');
   finally
      first.Free;
   end;

   NoteCWTimingFileWritten('C:\logs\cwtiming-20261215-201745.csv');
   NoteCWTimingFileWritten('C:\logs\cwtiming-20261215-201758.csv');
   NoteCWTimingFileWritten('C:\logs\cwtiming-20261215-201745.csv');
   NoteCWTimingFileWritten('');

   first := CWTimingFilesThisRun;
   try
      CheckEquals(2, first.Count, 'a path is held once and a blank one not at all');
      CheckEquals('C:\logs\cwtiming-20261215-201745.csv', first[0], 'in the order written');
      CheckEquals('C:\logs\cwtiming-20261215-201758.csv', first[1], 'second written, second held');

      first.Add('C:\elsewhere\not-ours.csv');
      first.Delete(0);
      second := CWTimingFilesThisRun;
      try
         CheckEquals(2, second.Count, 'the caller changed its copy, not the list');
         CheckEquals('C:\logs\cwtiming-20261215-201745.csv', second[0], 'the list still has the first');
      finally
         second.Free;
      end;
   finally
      first.Free;
   end;
   ForgetCWTimingFiles;
end;

procedure TCWTimingLogTests.RunAllTests;
begin
   Test_MsTextIsLocaleFreeAndSigned;
   Test_CsvRowsFromSyntheticTicks;
   Test_IdleGapUsesTheSleepInstead;
   Test_SummaryStatistics;
   Test_EmptyRunWritesNothing;
   Test_OverflowStopsRecordingAndIsFlagged;
   Test_FileName;
   Test_SettingIsOffByDefaultAndRoundTrips;
   Test_FilesThisRunAreTheOnesNoted;
end;

end.
