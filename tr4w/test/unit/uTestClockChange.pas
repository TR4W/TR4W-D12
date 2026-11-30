unit uTestClockChange;

(* WHAT CHANGED ON THE UTC CLOCK SINCE THE LAST TICK -- uClockChange (issue 413).

  The main window's date stayed on the previous day because the minute and
  hour work ran only on a tick that read second 0. These pin the replacement:
  a change of minute or hour is reported once, however the tick lands, and
  never for a second call inside the same minute.

  - a tick that skips second 0 still sees the new minute;
  - a long gap over midnight is one minute change and one hour change;
  - repeated calls inside one minute report nothing;
  - the same hour number on the next day is an hour change;
  - the clock stepping backwards is a change;
  - the first tick reports nothing, so starting the program is not a change;
  - a zeroed clock (hand-log mode before any time is set) has a key and does
    not raise. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClockChangeTests = class(TTestCase)
   protected
      procedure Test_ATickThatMissesSecondZeroStillSeesTheNewMinute;
      procedure Test_ALongGapOverMidnightIsOneMinuteAndOneHourChange;
      procedure Test_RepeatedCallsInOneMinuteReportNothing;
      procedure Test_TheSameHourOnTheNextDayIsAnHourChange;
      procedure Test_AStepBackwardsIsAChange;
      procedure Test_TheFirstTickReportsNothing;
      procedure Test_AMinuteInsideTheHourIsNotAnHourChange;
      procedure Test_AZeroedClockHasAKey;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uClockChange;

procedure TClockChangeTests.Test_ATickThatMissesSecondZeroStillSeesTheNewMinute;
var
   before, after: Int64;
begin
   BeginTest('Test_ATickThatMissesSecondZeroStillSeesTheNewMinute');
   (* The tick before read 14:29:59 and this one 14:30:01. Only the minute is
     in the key, so the second the tick landed on cannot matter. *)
   before := ClockMinuteKey(2026, 11, 30, 14, 29);
   after  := ClockMinuteKey(2026, 11, 30, 14, 30);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute],
             '14:29 to 14:30 is a new minute and not a new hour');
end;

procedure TClockChangeTests.Test_ALongGapOverMidnightIsOneMinuteAndOneHourChange;
var
   before, after: Int64;
begin
   BeginTest('Test_ALongGapOverMidnightIsOneMinuteAndOneHourChange');
   (* The issue's own case: a Mac asleep, or a tick that never came, from
     23:58 on the 29th to 01:56 on the 30th. *)
   before := ClockMinuteKey(2026, 11, 29, 23, 58);
   after  := ClockMinuteKey(2026, 11, 30, 1, 56);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             'a gap over midnight is reported as one minute and one hour change');

   (* And over a month end. *)
   before := ClockMinuteKey(2026, 11, 30, 23, 59);
   after  := ClockMinuteKey(2026, 12, 1, 0, 0);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             '30 Nov 23:59 to 1 Dec 00:00 is a new minute and a new hour');
end;

procedure TClockChangeTests.Test_RepeatedCallsInOneMinuteReportNothing;
var
   key: Int64;
begin
   BeginTest('Test_RepeatedCallsInOneMinuteReportNothing');
   (* The timer and the logsubs2 loops both call the tick; two calls inside
     one minute must not run the minute's work twice. *)
   key := ClockMinuteKey(2026, 11, 30, 14, 30);
   CheckTrue(ClockChangesSince(key, key) = [],
             'a second call in the same minute reports nothing');
end;

procedure TClockChangeTests.Test_TheSameHourOnTheNextDayIsAnHourChange;
var
   before, after: Int64;
begin
   BeginTest('Test_TheSameHourOnTheNextDayIsAnHourChange');
   before := ClockMinuteKey(2026, 11, 29, 13, 5);
   after  := ClockMinuteKey(2026, 11, 30, 13, 5);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             '13:05 one day to 13:05 the next is an hour change');

   before := ClockMinuteKey(2026, 11, 30, 13, 5);
   after  := ClockMinuteKey(2026, 11, 30, 14, 5);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             '13:05 to 14:05 (same minute number) is an hour change');
end;

procedure TClockChangeTests.Test_AStepBackwardsIsAChange;
var
   before, after: Int64;
begin
   BeginTest('Test_AStepBackwardsIsAChange');
   before := ClockMinuteKey(2026, 11, 30, 14, 30);
   after  := ClockMinuteKey(2026, 11, 30, 14, 10);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute],
             'a step back inside the hour is a minute change');

   before := ClockMinuteKey(2026, 11, 30, 14, 5);
   after  := ClockMinuteKey(2026, 11, 30, 13, 55);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             'a step back into the previous hour is an hour change');

   before := ClockMinuteKey(2026, 11, 30, 0, 1);
   after  := ClockMinuteKey(2026, 11, 29, 23, 59);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             'a step back over midnight is an hour change');
end;

procedure TClockChangeTests.Test_TheFirstTickReportsNothing;
begin
   BeginTest('Test_TheFirstTickReportsNothing');
   CheckTrue(ClockChangesSince(NO_CLOCK_MINUTE,
                               ClockMinuteKey(2026, 11, 30, 0, 0)) = [],
             'the first tick, even at 00:00, reports no change');
end;

procedure TClockChangeTests.Test_AMinuteInsideTheHourIsNotAnHourChange;
var
   before, after: Int64;
begin
   BeginTest('Test_AMinuteInsideTheHourIsNotAnHourChange');
   before := ClockMinuteKey(2026, 11, 30, 13, 5);
   after  := ClockMinuteKey(2026, 11, 30, 13, 59);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute],
             '13:05 to 13:59 stays in the hour');

   before := ClockMinuteKey(2026, 11, 30, 13, 59);
   after  := ClockMinuteKey(2026, 11, 30, 14, 0);
   CheckTrue(ClockChangesSince(before, after) = [ccMinute, ccHour],
             '13:59 to 14:00 is a new hour');
end;

procedure TClockChangeTests.Test_AZeroedClockHasAKey;
var
   zero: Int64;
begin
   BeginTest('Test_AZeroedClockHasAKey');
   zero := ClockMinuteKey(0, 0, 0, 0, 0);
   CheckTrue(zero <> NO_CLOCK_MINUTE,
             'a zeroed clock is not mistaken for "no tick yet"');
   CheckTrue(ClockChangesSince(zero, ClockMinuteKey(2026, 11, 30, 0, 0)) =
                [ccMinute, ccHour],
             'leaving a zeroed clock is a change');
end;

procedure TClockChangeTests.RunAllTests;
begin
   Test_ATickThatMissesSecondZeroStillSeesTheNewMinute;
   Test_ALongGapOverMidnightIsOneMinuteAndOneHourChange;
   Test_RepeatedCallsInOneMinuteReportNothing;
   Test_TheSameHourOnTheNextDayIsAnHourChange;
   Test_AStepBackwardsIsAChange;
   Test_TheFirstTickReportsNothing;
   Test_AMinuteInsideTheHourIsNotAnHourChange;
   Test_AZeroedClockHasAKey;
end;

end.
