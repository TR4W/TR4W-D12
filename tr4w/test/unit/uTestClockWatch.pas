(* uClockWatch: when the computer's clock is compared with an NTP server again
  (issue 416). *)
unit uTestClockWatch;

{$I tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClockWatchTests = class(TTestCase)
   private
      procedure Test_EveryHourAndNotBefore;
      procedure Test_MoreOftenWhileTheClockIsOff;
      procedure Test_AJumpIsCheckedAtOnce;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uClockWatch;

const
   SECOND_MS = 1000;
   START_MS = 5000000;

function UtcAt(aMs: Int64): TDateTime;
begin
   Result := 46388 + aMs / (24 * 60 * 60 * 1000);
end;

(* Runs the watch for aSeconds from aTickMs, once a second, and counts. *)
function ChecksIn(aWatch: TClockWatch; var aTickMs: Int64; aSeconds: integer;
                  aOff: boolean; aClockErrorMs: Int64): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 1 to aSeconds do
      begin
      aTickMs := aTickMs + SECOND_MS;
      if aWatch.Due(aTickMs, UtcAt(aTickMs + aClockErrorMs), aOff) then
         begin
         Inc(Result);
         end;
      end;
end;

procedure TClockWatchTests.Test_EveryHourAndNotBefore;
var
   watch: TClockWatch;
   tick: Int64;
begin
   BeginTest('CLOCK: a check every hour, none at the start');
   watch := TClockWatch.Create;
   try
      tick := START_MS;
      CheckFalse(watch.Due(tick, UtcAt(tick), False), 'the start-up check is its own');
      CheckEquals(0, ChecksIn(watch, tick, 3599, False, 0), 'none before the hour');
      CheckEquals(1, ChecksIn(watch, tick, 1, False, 0), 'one on the hour');
      CheckEquals(2, ChecksIn(watch, tick, 7200, False, 0), 'two in the next two hours');
   finally
      watch.Free;
   end;
end;

procedure TClockWatchTests.Test_MoreOftenWhileTheClockIsOff;
var
   watch: TClockWatch;
   tick: Int64;
begin
   BeginTest('CLOCK: every five minutes while it is off');
   watch := TClockWatch.Create;
   try
      tick := START_MS;
      watch.Due(tick, UtcAt(tick), True);
      CheckEquals(0, ChecksIn(watch, tick, 299, True, 0), 'none before five minutes');
      CheckEquals(12, ChecksIn(watch, tick, 3600, True, 0), 'twelve in an hour');
   finally
      watch.Free;
   end;
end;

procedure TClockWatchTests.Test_AJumpIsCheckedAtOnce;
var
   watch: TClockWatch;
   tick: Int64;
begin
   BeginTest('CLOCK: a clock that is set, either way, is checked at once and once');
   watch := TClockWatch.Create;
   try
      tick := START_MS;
      watch.Due(tick, UtcAt(tick), False);
      CheckEquals(0, ChecksIn(watch, tick, 60, False, 0), 'steady');
      CheckEquals(0, ChecksIn(watch, tick, 60, False, 1500), 'a small correction is not a jump');
      CheckEquals(1, ChecksIn(watch, tick, 60, False, 3600000), 'an hour forward: one check');
      CheckEquals(1, ChecksIn(watch, tick, 60, False, -90000), 'back again: one check');

      (* The timer did not run for ten minutes, as behind a stalled desktop:
        both moved alike, so the clock did not jump. *)
      tick := tick + 600 * SECOND_MS;
      CheckFalse(watch.Due(tick, UtcAt(tick - 90000), False), 'a late tick is not a jump');
   finally
      watch.Free;
   end;
end;

procedure TClockWatchTests.RunAllTests;
begin
   Test_EveryHourAndNotBefore;
   Test_MoreOftenWhileTheClockIsOff;
   Test_AJumpIsCheckedAtOnce;
end;

end.
