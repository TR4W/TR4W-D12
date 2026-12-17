unit uTestContestTimeLeft;

(* THE TIME LEFT IN A CONTEST -- issue 243, uContestTimeLeft.

  Every boundary is pinned: before the start, exactly at it, during, one
  second before the end, exactly at it, after it, and a window that is not
  known. The window used is ARRL Sweepstakes CW's shape -- 2100Z Saturday to
  0300Z Monday, 30 hours on the calendar -- so the hours are pinned NOT to
  turn into days.

  THE FORMAT (NY4I, 2026-12-04): whole seconds in; '36h 31min' from an hour,
  '42min' from ten minutes, 'M:SS' below; minutes rounded UP and the tier
  chosen after rounding (599 s, 600 s, 3540 s, 3541 s, 3600 s pinned).

  THE DECISION (DecideContestTimeLeft, NY4I's rulings of 2026-11-22 and
  2026-12-04) is pinned from schedule STRINGS, through uContestSchedule's own
  resolver: running on day two, exactly the start, exactly the end, the
  24-hour lead-in on both sides, 'Contest over' for one hour from the end
  (annual and weekly), several clauses and no timed clause. The warning
  level and the tooltip are pinned at their edges. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestTimeLeftTests = class(TTestCase)
   protected
      procedure Test_ANoWindowIsItsOwnPhaseAndShowsNothingLeft;
      procedure Test_BeforeTheStartCountsDownToTheStart;
      procedure Test_AtTheStartTheContestIsRunning;
      procedure Test_DuringTheContestCountsDownToTheEnd;
      procedure Test_ThePartSecondLeftRoundsUp;
      procedure Test_AtTheEndTheContestHasEnded;
      procedure Test_AfterTheEndNothingIsLeft;
      (* THE FORMAT. *)
      procedure Test_TheTiersChangeAfterRoundingUp;
      procedure Test_HoursDoNotTurnIntoDays;
      (* THE DECISION -- what the main window's panel shows. *)
      procedure Test_RunningOnDayTwoCountsDownTheContainingPeriod;
      procedure Test_ExactlyAtTheStartTheWholePeriodIsLeft;
      procedure Test_TheLastTenMinutesCountInSeconds;
      procedure Test_ContestOverForOneHourFromTheEnd;
      procedure Test_StartsInOnlyInTheLast24Hours;
      procedure Test_SeveralTimedPeriodsCountDown;
      procedure Test_NoTimedPeriodShowsNothing;
      procedure Test_AWeeklyClauseCountsDownEachOccurrence;
      (* THE WARNING COLOUR LEVEL AND THE TOOLTIP. *)
      procedure Test_TheWarningIsAmberUnderAnHourAndRedUnderTenMinutes;
      procedure Test_TheWarningIsForARunningContestOnly;
      procedure Test_TheTooltipNamesTheExactUTCInstant;
      (* SHOW CONTEST TIME LEFT (Settings.MainWindow.ShowContestTimeLeft). *)
      procedure Test_TheSettingDefaultsOnAndAnswersItsName;
      procedure Test_ThePanelShowsOnlyWhenTheSettingAndTheContestAgree;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, DateUtils,
   uContestSchedule,   (* TScheduleClause *)
   uSettingsModel,     (* TR4WSettings -- SHOW CONTEST TIME LEFT *)
   uContestTimeLeft;

(* 2026-11-07 2100Z to 2026-11-09 0300Z: 30 hours. *)
function SSStart: TDateTime;
begin
   Result := EncodeDateTime(2026, 11, 7, 21, 0, 0, 0);
end;

function SSEnd: TDateTime;
begin
   Result := EncodeDateTime(2026, 11, 9, 3, 0, 0, 0);
end;

procedure TContestTimeLeftTests.Test_ANoWindowIsItsOwnPhaseAndShowsNothingLeft;
var
   now_: TDateTime;
begin
   BeginTest('ANoWindowIsItsOwnPhaseAndShowsNothingLeft');
   now_ := EncodeDateTime(2026, 11, 8, 12, 0, 0, 0);

   Check(ContestPhaseAt(now_, 0, 0) = cpNoWindow, 'no start and no end');
   Check(ContestPhaseAt(now_, 0, SSEnd) = cpNoWindow, 'no start');
   Check(ContestPhaseAt(now_, SSStart, 0) = cpNoWindow, 'no end');
   Check(ContestPhaseAt(now_, SSEnd, SSStart) = cpNoWindow, 'an end before the start');
   Check(ContestPhaseAt(now_, SSStart, SSStart) = cpNoWindow, 'an end equal to the start');
   CheckEquals(0, ContestSecondsLeft(now_, 0, 0), 'no window: nothing left');
end;

procedure TContestTimeLeftTests.Test_BeforeTheStartCountsDownToTheStart;
var
   now_: TDateTime;
begin
   BeginTest('BeforeTheStartCountsDownToTheStart');
   now_ := EncodeDateTime(2026, 11, 7, 19, 30, 0, 0);

   Check(ContestPhaseAt(now_, SSStart, SSEnd) = cpNotStarted, 'before 2100Z: not started');
   CheckEquals(90 * 60, ContestSecondsLeft(now_, SSStart, SSEnd), '1 h 30 min to the start');
   CheckEquals('1h 30min', FormatTimeLeft(ContestSecondsLeft(now_, SSStart, SSEnd)),
               'formatted');
end;

procedure TContestTimeLeftTests.Test_AtTheStartTheContestIsRunning;
begin
   BeginTest('AtTheStartTheContestIsRunning');
   Check(ContestPhaseAt(SSStart, SSStart, SSEnd) = cpRunning, 'the start instant is inside');
   CheckEquals(30 * 3600, ContestSecondsLeft(SSStart, SSStart, SSEnd),
               'at the start, the whole 30 hours are left');
end;

procedure TContestTimeLeftTests.Test_DuringTheContestCountsDownToTheEnd;
var
   now_: TDateTime;
begin
   BeginTest('DuringTheContestCountsDownToTheEnd');
   now_ := EncodeDateTime(2026, 11, 8, 23, 15, 0, 0);

   Check(ContestPhaseAt(now_, SSStart, SSEnd) = cpRunning, 'Sunday 2315Z: running');
   CheckEquals((3 * 60 + 45) * 60, ContestSecondsLeft(now_, SSStart, SSEnd), '3 h 45 min left');
   CheckEquals('3h 45min', FormatTimeLeft(ContestSecondsLeft(now_, SSStart, SSEnd)),
               'formatted');
end;

procedure TContestTimeLeftTests.Test_ThePartSecondLeftRoundsUp;
var
   now_: TDateTime;
begin
   BeginTest('ThePartSecondLeftRoundsUp');
   now_ := IncSecond(SSEnd, -1);
   Check(ContestPhaseAt(now_, SSStart, SSEnd) = cpRunning, 'one second before the end: running');
   CheckEquals(1, ContestSecondsLeft(now_, SSStart, SSEnd), 'one second left');
   CheckEquals('0:01', FormatTimeLeft(ContestSecondsLeft(now_, SSStart, SSEnd)), 'reads 0:01');

   now_ := IncMilliSecond(SSEnd, -400);
   Check(ContestPhaseAt(now_, SSStart, SSEnd) = cpRunning, '0.4 s before the end: running');
   CheckEquals(1, ContestSecondsLeft(now_, SSStart, SSEnd),
               'under half a second left still reads one second, never 0:00 while running');

   now_ := IncMilliSecond(SSStart, -400);
   CheckEquals(1, ContestSecondsLeft(now_, SSStart, SSEnd),
               'under half a second to the start reads one second too');
end;

procedure TContestTimeLeftTests.Test_AtTheEndTheContestHasEnded;
begin
   BeginTest('AtTheEndTheContestHasEnded');
   Check(ContestPhaseAt(SSEnd, SSStart, SSEnd) = cpEnded, 'the end instant is outside');
   CheckEquals(0, ContestSecondsLeft(SSEnd, SSStart, SSEnd), 'nothing left at the end');
end;

procedure TContestTimeLeftTests.Test_AfterTheEndNothingIsLeft;
var
   now_: TDateTime;
begin
   BeginTest('AfterTheEndNothingIsLeft');
   now_ := EncodeDateTime(2026, 11, 9, 4, 0, 0, 0);
   Check(ContestPhaseAt(now_, SSStart, SSEnd) = cpEnded, 'an hour after: ended');
   CheckEquals(0, ContestSecondsLeft(now_, SSStart, SSEnd), 'nothing left after the end');
   CheckEquals('0:00', FormatTimeLeft(-5), 'a negative count formats as 0:00');
end;

procedure TContestTimeLeftTests.Test_TheTiersChangeAfterRoundingUp;
begin
   BeginTest('TheTiersChangeAfterRoundingUp');
   CheckEquals('0:01', FormatTimeLeft(1), 'one second');
   CheckEquals('0:59', FormatTimeLeft(59), 'under a minute');
   CheckEquals('1:00', FormatTimeLeft(60), 'one minute');
   CheckEquals('9:59', FormatTimeLeft(599), '599 s is the last M:SS');
   CheckEquals('10min', FormatTimeLeft(600), '600 s is the first whole-minute reading');
   CheckEquals('11min', FormatTimeLeft(601), 'a part minute rounds up');
   CheckEquals('42min', FormatTimeLeft(41 * 60 + 1), '41 min 1 s reads 42min');
   CheckEquals('59min', FormatTimeLeft(3540), '3540 s is 59 whole minutes');
   CheckEquals('1h 00min', FormatTimeLeft(3541), '3541 s rounds up to 60 minutes: an hour');
   CheckEquals('1h 00min', FormatTimeLeft(3600), 'exactly an hour');
   CheckEquals('1h 01min', FormatTimeLeft(3601), 'an hour and a second rounds up');
   CheckEquals('5h 07min', FormatTimeLeft(5 * 3600 + 7 * 60), 'minutes are two digits');
   CheckEquals('36h 31min', FormatTimeLeft(36 * 3600 + 30 * 60 + 1), '36 h 30 min 1 s');
end;

procedure TContestTimeLeftTests.Test_HoursDoNotTurnIntoDays;
var
   now_: TDateTime;
begin
   BeginTest('HoursDoNotTurnIntoDays');
   now_ := EncodeDateTime(2026, 11, 7, 21, 55, 0, 0);
   CheckEquals('29h 05min', FormatTimeLeft(ContestSecondsLeft(now_, SSStart, SSEnd)),
               'the hours run past 24, never days');
   CheckEquals('168h 00min', FormatTimeLeft(7 * 24 * 3600), 'a week is 168 hours');
end;

(* ---------------------------------------------------------------------------
  THE DECISION. CQ WW CW's own schedule string: in 2026 its last full weekend
  of November is Saturday 28 - Sunday 29, so the period is 2026-11-28 0000Z
  to 2026-11-30 0000Z. *)
const
   CQWW_CW = 'last full weekend of November at 00:00 UTC for 48h';

function At(const aYear, aMonth, aDay, aHour, aMinute: word): TDateTime;
begin
   Result := EncodeDateTime(aYear, aMonth, aDay, aHour, aMinute, 0, 0);
end;

procedure TContestTimeLeftTests.Test_RunningOnDayTwoCountsDownTheContainingPeriod;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
begin
   BeginTest('RunningOnDayTwoCountsDownTheContainingPeriod');
   (* SUNDAY NOON: the anchor (Saturday) is yesterday, and the resolver must
     still answer THIS period, not next year's. *)
   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 29, 12, 0), seconds, instant);
   Check(show = ctlTimeLeft, 'Sunday 1200Z: running');
   CheckEquals(12 * 3600, seconds, '12 hours left');
   CheckEquals('12h 00min left', ContestTimeLeftText(show, seconds), 'the text');
   Check(SameDateTime(instant, At(2026, 11, 30, 0, 0)), 'the instant is the end');
end;

procedure TContestTimeLeftTests.Test_ExactlyAtTheStartTheWholePeriodIsLeft;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
begin
   BeginTest('ExactlyAtTheStartTheWholePeriodIsLeft');
   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 28, 0, 0), seconds, instant);
   Check(show = ctlTimeLeft, 'the start instant is inside');
   CheckEquals(48 * 3600, seconds, 'all 48 hours are left');
   CheckEquals('48h 00min left', ContestTimeLeftText(show, seconds), 'hours, never days');

   show := DecideContestTimeLeft(CQWW_CW, IncSecond(At(2026, 11, 28, 0, 0), -1), seconds,
                                 instant);
   Check(show = ctlStartsIn, 'one second before the start');
   CheckEquals(1, seconds, 'one second');
   CheckEquals('Starts in 0:01', ContestTimeLeftText(show, seconds), 'the text');
   Check(SameDateTime(instant, At(2026, 11, 28, 0, 0)), 'the instant is the start');
end;

procedure TContestTimeLeftTests.Test_TheLastTenMinutesCountInSeconds;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
   endUTC: TDateTime;
begin
   BeginTest('TheLastTenMinutesCountInSeconds');
   endUTC := At(2026, 11, 30, 0, 0);
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, -599), seconds, instant);
   Check(show = ctlTimeLeft, '599 s before the end: running');
   CheckEquals('9:59 left', ContestTimeLeftText(show, seconds), 'M:SS');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, -600), seconds, instant);
   CheckEquals('10min left', ContestTimeLeftText(show, seconds), '600 s: whole minutes');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, -3541), seconds, instant);
   CheckEquals('1h 00min left', ContestTimeLeftText(show, seconds), '3541 s: an hour');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, -1), seconds, instant);
   CheckEquals('0:01 left', ContestTimeLeftText(show, seconds), 'one second: never 0:00');
end;

procedure TContestTimeLeftTests.Test_ContestOverForOneHourFromTheEnd;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
   endUTC: TDateTime;
begin
   BeginTest('ContestOverForOneHourFromTheEnd');
   endUTC := At(2026, 11, 30, 0, 0);

   (* THE END INSTANT IS 'Contest over' -- never '0:00 left'. *)
   show := DecideContestTimeLeft(CQWW_CW, endUTC, seconds, instant);
   Check(show = ctlOver, 'at the end');
   CheckEquals(0, seconds, 'no seconds when over');
   CheckEquals('Contest over', ContestTimeLeftText(show, seconds), 'the text');
   Check(SameDateTime(instant, endUTC), 'the instant is the end');
   CheckEquals('', ContestTimeLeftHint(show, instant), 'no tooltip when over');

   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, 1), seconds, instant);
   Check(show = ctlOver, 'a second after the end');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, 3599), seconds, instant);
   Check(show = ctlOver, '59:59 after the end: still over');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, 3600), seconds, instant);
   Check(show = ctlNothing, 'exactly an hour after the end: blank');
   CheckEquals('', ContestTimeLeftText(show, seconds), 'nothing is the empty text');
   CheckEquals(0, seconds, 'and no seconds');
   show := DecideContestTimeLeft(CQWW_CW, IncSecond(endUTC, 3601), seconds, instant);
   Check(show = ctlNothing, 'past the hour: blank');
   Check(DecideContestTimeLeft(CQWW_CW, At(2026, 12, 4, 15, 0), seconds, instant) = ctlNothing,
         'days after the end');
end;

procedure TContestTimeLeftTests.Test_StartsInOnlyInTheLast24Hours;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
begin
   BeginTest('StartsInOnlyInTheLast24Hours');
   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 27, 0, 0), seconds, instant);
   Check(show = ctlStartsIn, 'exactly 24 hours before: the lead-in has begun');
   CheckEquals(24 * 3600, seconds, '24 hours to the start');
   CheckEquals('Starts in 24h 00min', ContestTimeLeftText(show, seconds), 'the text');

   show := DecideContestTimeLeft(CQWW_CW, IncSecond(At(2026, 11, 27, 0, 0), -1), seconds,
                                 instant);
   Check(show = ctlNothing, 'one second more than 24 hours before: nothing');
   CheckEquals(0, seconds, 'and no seconds');

   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 27, 18, 30), seconds, instant);
   Check(show = ctlStartsIn, 'Friday 1830Z');
   CheckEquals('Starts in 5h 30min', ContestTimeLeftText(show, seconds), 'the text');

   show := DecideContestTimeLeft(CQWW_CW, IncSecond(At(2026, 11, 28, 0, 0), -599), seconds,
                                 instant);
   CheckEquals('Starts in 9:59', ContestTimeLeftText(show, seconds), 'M:SS before a start');

   Check(DecideContestTimeLeft(CQWW_CW, At(2026, 11, 1, 12, 0), seconds, instant) = ctlNothing,
         'weeks before: nothing');
end;

procedure TContestTimeLeftTests.Test_SeveralTimedPeriodsCountDown;
const
   (* A QSO party's two sessions. NY4I ruled them OUT on 2026-11-22 and IN on
     2026-12-16 (CWT showed no countdown in a session). *)
   TWO_SESSIONS = '4th Saturday of April at 16:00 UTC for 10h; ' +
                  '4th Saturday of April +1d at 12:00 UTC for 10h';
   (* CWT's schedule, character for character (uContestCWOps.GetSchedule). *)
   CWT_FOUR_HOURS = 'every Wednesday at 13:00 UTC for 1h; ' +
                    'every Wednesday at 19:00 UTC for 1h; ' +
                    'every Thursday at 03:00 UTC for 1h; ' +
                    'every Thursday at 07:00 UTC for 1h';
   (* One timed clause and one date-only clause: the date-only one spoils it. *)
   MIXED = 'every Wednesday at 13:00 UTC for 1h; 4th Saturday of April';
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
   schedule: TContestSchedule;
begin
   BeginTest('SeveralTimedPeriodsCountDown');
   (* 2026: the 4th Saturday of April is the 25th. Inside the first session. *)
   show := DecideContestTimeLeft(TWO_SESSIONS, At(2026, 4, 25, 18, 0), seconds, instant);
   Check(show = ctlTimeLeft, 'inside the first session of a two-session schedule');
   CheckEquals(8 * 3600, seconds, 'eight hours to its end');
   show := DecideContestTimeLeft(TWO_SESSIONS, At(2026, 4, 25, 10, 0), seconds, instant);
   Check(show = ctlStartsIn, 'six hours before it');
   CheckEquals(6 * 3600, seconds, 'six hours to its start');

   (* CWT. 2026-12-16 is a Wednesday. *)
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 16, 13, 20), seconds, instant);
   Check(show = ctlTimeLeft, 'CWT 1300z session running');
   CheckEquals('40min left', ContestTimeLeftText(show, seconds), 'CWT 1300z text');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 16, 18, 0), seconds, instant);
   Check(show = ctlStartsIn, 'between the sessions: the next one');
   CheckEquals('Starts in 1h 00min', ContestTimeLeftText(show, seconds),
               'the 1900z session starts in an hour');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 16, 19, 30), seconds, instant);
   Check(show = ctlTimeLeft, 'CWT 1900z session running');
   CheckEquals('30min left', ContestTimeLeftText(show, seconds), 'CWT 1900z text');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 16, 20, 30), seconds, instant);
   Check(show = ctlOver, 'half an hour after the 1900z session: over');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 16, 22, 0), seconds, instant);
   Check(show = ctlStartsIn, 'two hours after: Thursday 0300z is within 24 hours');
   CheckEquals('Starts in 5h 00min', ContestTimeLeftText(show, seconds), 'Thursday 0300z');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 17, 3, 30), seconds, instant);
   Check(show = ctlTimeLeft, 'CWT 0300z session running');
   show := DecideContestTimeLeft(CWT_FOUR_HOURS, At(2026, 12, 17, 7, 59), seconds, instant);
   Check(show = ctlTimeLeft, 'the last minute of the 0700z session');
   CheckEquals(60, seconds, 'one minute left');

   CheckTrue(TryTimedSchedule(TWO_SESSIONS, schedule), 'two timed clauses count down');
   CheckEquals(2, Length(schedule.Clauses), 'both clauses are returned');
   CheckTrue(TryTimedSchedule(CWT_FOUR_HOURS, schedule), 'CWT counts down');
   CheckEquals(4, Length(schedule.Clauses), 'all four clauses');
   CheckTrue(TryTimedSchedule(CQWW_CW, schedule), 'CQ WW CW is one timed period');
   CheckFalse(TryTimedSchedule(MIXED, schedule), 'one date-only clause spoils it');
   Check(DecideContestTimeLeft(MIXED, At(2026, 12, 16, 13, 20), seconds, instant) = ctlNothing,
         'and shows nothing');
end;

procedure TContestTimeLeftTests.Test_NoTimedPeriodShowsNothing;
var
   seconds: integer;
   instant: TDateTime;
   schedule: TContestSchedule;
begin
   BeginTest('NoTimedPeriodShowsNothing');
   Check(DecideContestTimeLeft('', At(2026, 11, 29, 12, 0), seconds, instant) = ctlNothing,
         'not stated');
   Check(DecideContestTimeLeft('unscheduled', At(2026, 11, 29, 12, 0), seconds,
                               instant) = ctlNothing, 'unscheduled');
   Check(DecideContestTimeLeft('not a schedule at all', At(2026, 11, 29, 12, 0),
                               seconds, instant) = ctlNothing, 'a schedule that does not parse');
   (* A DATE-ONLY CLAUSE: the whole UTC day is the parser's, not a stated
     start time. 2026-04-25 is that Saturday. *)
   Check(DecideContestTimeLeft('4th Saturday of April', At(2026, 4, 25, 12, 0),
                               seconds, instant) = ctlNothing, 'a date-only clause');
   CheckFalse(TryTimedSchedule('', schedule), 'not stated: no panel');
   CheckFalse(TryTimedSchedule('unscheduled', schedule), 'unscheduled: no panel');
   CheckFalse(TryTimedSchedule('4th Saturday of April', schedule), 'date-only: no panel');
end;

procedure TContestTimeLeftTests.Test_AWeeklyClauseCountsDownEachOccurrence;
const
   WEEKLY = 'every Wednesday at 13:00 UTC for 1h';
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
begin
   BeginTest('AWeeklyClauseCountsDownEachOccurrence');
   (* ONE CLAUSE IS ONE PERIOD, by the ruling's letter: 2026-12-02 is a
     Wednesday. *)
   show := DecideContestTimeLeft(WEEKLY, At(2026, 12, 2, 13, 20), seconds, instant);
   Check(show = ctlTimeLeft, 'running');
   CheckEquals(40 * 60, seconds, '40 minutes left');
   CheckEquals('40min left', ContestTimeLeftText(show, seconds), 'the text');
   (* THE RESOLVER IS ASKED ABOUT NOW MINUS AN HOUR: a weekly period that
     ended within the hour is found, though the next is a week away. *)
   show := DecideContestTimeLeft(WEEKLY, At(2026, 12, 2, 14, 0), seconds, instant);
   Check(show = ctlOver, 'at its end: over');
   show := DecideContestTimeLeft(WEEKLY, At(2026, 12, 2, 14, 59), seconds, instant);
   Check(show = ctlOver, '59 minutes after its end: still over');
   show := DecideContestTimeLeft(WEEKLY, At(2026, 12, 2, 15, 0), seconds, instant);
   Check(show = ctlNothing, 'an hour after its end: next week''s is more than 24 hours away');
   show := DecideContestTimeLeft(WEEKLY, At(2026, 12, 8, 13, 0), seconds, instant);
   Check(show = ctlStartsIn, 'the day before the next: the lead-in');
end;

procedure TContestTimeLeftTests.Test_TheWarningIsAmberUnderAnHourAndRedUnderTenMinutes;
begin
   BeginTest('TheWarningIsAmberUnderAnHourAndRedUnderTenMinutes');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 30 * 3600) = ctwNone, 'hours left: own colours');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 3600) = ctwNone, 'exactly an hour: own colours');
   (* 3541..3599 s read '1h 00min' (rounded up) and ARE under an hour: amber. *)
   Check(ContestTimeLeftWarning(ctlTimeLeft, 3599) = ctwAmber, '3599 s: amber');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 3541) = ctwAmber, '3541 s: amber');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 600) = ctwAmber, '600 s: still amber');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 599) = ctwRed, '599 s: red');
   Check(ContestTimeLeftWarning(ctlTimeLeft, 1) = ctwRed, 'one second: red');
end;

procedure TContestTimeLeftTests.Test_TheWarningIsForARunningContestOnly;
begin
   BeginTest('TheWarningIsForARunningContestOnly');
   Check(ContestTimeLeftWarning(ctlStartsIn, 30) = ctwNone, 'about to start: own colours');
   Check(ContestTimeLeftWarning(ctlStartsIn, 1800) = ctwNone, 'half an hour to start');
   Check(ContestTimeLeftWarning(ctlOver, 0) = ctwNone, 'over: own colours');
   Check(ContestTimeLeftWarning(ctlNothing, 0) = ctwNone, 'blank: own colours');
end;

procedure TContestTimeLeftTests.Test_TheTooltipNamesTheExactUTCInstant;
var
   seconds: integer;
   instant: TDateTime;
   show: TContestTimeLeftShow;
begin
   BeginTest('TheTooltipNamesTheExactUTCInstant');
   (* 2026-11-07 is a Saturday. *)
   CheckEquals('2100Z Sat', FormatUTCDayTime(SSStart), 'the SS start');
   CheckEquals('0300Z Mon', FormatUTCDayTime(SSEnd), 'the SS end');
   (* A HAIR BEFORE MIDNIGHT IS MIDNIGHT: the end of a 0000Z contest is the
     next day's 0000Z, never 2359Z of the day before. *)
   CheckEquals('0000Z Mon', FormatUTCDayTime(At(2026, 11, 30, 0, 0) - 1.0E-9),
               'floating-point residue below midnight');
   CheckEquals('2359Z Sun', FormatUTCDayTime(EncodeDateTime(2026, 11, 29, 23, 59, 29, 0)),
               'a time inside the minute keeps its minute');

   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 29, 12, 0), seconds, instant);
   CheckEquals('Ends 0000Z Mon', ContestTimeLeftHint(show, instant),
               'running: the real end instant, 0000Z Monday');
   show := DecideContestTimeLeft(CQWW_CW, At(2026, 11, 27, 18, 30), seconds, instant);
   CheckEquals('Starts 0000Z Sat', ContestTimeLeftHint(show, instant), 'before: the start');
   CheckEquals('', ContestTimeLeftHint(ctlNothing, 0), 'blank: no tooltip');
end;

(* DEFAULT ON (NY4I), and the flat name an operator types reaches the property
  in both directions. A private object, so the program's Settings is not
  touched. *)
procedure TContestTimeLeftTests.Test_TheSettingDefaultsOnAndAnswersItsName;
var
   s: TR4WSettings;
   value: string;
begin
   BeginTest('TheSettingDefaultsOnAndAnswersItsName');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.MainWindow.ShowContestTimeLeft, 'a fresh object shows the panel');
      CheckTrue(s.OwnsCommand('SHOW CONTEST TIME LEFT'), 'the flat name is owned');
      CheckTrue(s.TrySetByCommand('SHOW CONTEST TIME LEFT', 'FALSE'), 'FALSE is accepted');
      CheckFalse(s.MainWindow.ShowContestTimeLeft, 'and turns it off');
      CheckTrue(s.TryGetByCommand('SHOW CONTEST TIME LEFT', value), 'it reads back');
      CheckTrue(UnicodeSameText(value, 'FALSE'), 'as FALSE, read "' + value + '"');
      CheckTrue(s.TrySetByCommand('SHOW CONTEST TIME LEFT', 'TRUE'), 'TRUE is accepted');
      CheckTrue(s.MainWindow.ShowContestTimeLeft, 'and turns it back on');
   finally
      s.Free;
   end;
end;

(* THE SHOW/HIDE RULE: off hides the panel whatever the contest; on shows it
  only for a contest that counts down -- what it did before the setting. *)
procedure TContestTimeLeftTests.Test_ThePanelShowsOnlyWhenTheSettingAndTheContestAgree;
begin
   BeginTest('ThePanelShowsOnlyWhenTheSettingAndTheContestAgree');
   CheckTrue(ContestTimeLeftPanelShown(True, True), 'on, and the contest counts down');
   CheckFalse(ContestTimeLeftPanelShown(True, False), 'on, but the contest does not');
   CheckFalse(ContestTimeLeftPanelShown(False, True), 'off hides a counting contest');
   CheckFalse(ContestTimeLeftPanelShown(False, False), 'off, and nothing to count');
end;

procedure TContestTimeLeftTests.RunAllTests;
begin
   Test_ANoWindowIsItsOwnPhaseAndShowsNothingLeft;
   Test_BeforeTheStartCountsDownToTheStart;
   Test_AtTheStartTheContestIsRunning;
   Test_DuringTheContestCountsDownToTheEnd;
   Test_ThePartSecondLeftRoundsUp;
   Test_AtTheEndTheContestHasEnded;
   Test_AfterTheEndNothingIsLeft;
   Test_TheTiersChangeAfterRoundingUp;
   Test_HoursDoNotTurnIntoDays;
   Test_RunningOnDayTwoCountsDownTheContainingPeriod;
   Test_ExactlyAtTheStartTheWholePeriodIsLeft;
   Test_TheLastTenMinutesCountInSeconds;
   Test_ContestOverForOneHourFromTheEnd;
   Test_StartsInOnlyInTheLast24Hours;
   Test_SeveralTimedPeriodsCountDown;
   Test_NoTimedPeriodShowsNothing;
   Test_AWeeklyClauseCountsDownEachOccurrence;
   Test_TheWarningIsAmberUnderAnHourAndRedUnderTenMinutes;
   Test_TheWarningIsForARunningContestOnly;
   Test_TheTooltipNamesTheExactUTCInstant;
   Test_TheSettingDefaultsOnAndAnswersItsName;
   Test_ThePanelShowsOnlyWhenTheSettingAndTheContestAgree;
end;

end.
