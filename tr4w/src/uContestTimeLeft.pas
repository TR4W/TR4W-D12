unit uContestTimeLeft;

(* HOW MUCH OF A CONTEST IS LEFT -- issue 243.

  A LEAF, as uSpotAge is. Two layers, both pinned by uTestContestTimeLeft
  rather than judged on a bench:

    - THE ARITHMETIC: three UTC instants in, a phase and a whole number of
      seconds out (ContestPhaseAt, ContestSecondsLeft, FormatTimeLeft).
    - THE DECISION (DecideContestTimeLeft and the three readers of its answer:
      ContestTimeLeftText, ContestTimeLeftWarning, ContestTimeLeftHint): a
      contest class's schedule string (TContestBase.Schedule, uContestSchedule's
      grammar) and "now" in; what the main window's CONTEST TIME LEFT panel
      shows, which warning colour it wears and its tooltip out.
      MainUnit.RefreshContestTimeLeft is the only caller and does nothing but
      hand the answers to the panel, writing only what changed.

  NY4I'S RULINGS (issue 243, 2026-11-22 and 2026-12-04, widened 2026-12-16):

    - EVERY CLAUSE MUST STATE ITS TIME, AND SEVERAL ARE ALLOWED. A schedule
      whose clauses ALL state their time ('at HH:MM UTC for N h') counts
      down; with several clauses the period shown is the one running, else
      the next, of any clause (CWT's four weekly hours; a QSO party's two
      sessions). '' (not stated), 'unscheduled', a schedule that does not
      parse, and a schedule with ANY date-only clause (no stated start time
      -- its midnight is the parser's, not the sponsor's) show nothing. "If a
      contest's times changed, leave its start and stop blank": the class
      states '' and this shows nothing. UNTIL 2026-12-16 SEVERAL CLAUSES
      SHOWED NOTHING, which is why CWT had no countdown in a session (NY4I
      asked why; "yes on the multi-clause").
    - WHILE IT RUNS: '<time> left'.
    - BEFORE IT: 'Starts in <time>', ONLY in the 24 hours before the start
      (start - 24 h inclusive, to the start exclusive).
    - FOR ONE HOUR FROM THE END INSTANT: 'Contest over' (end inclusive, end +
      1 h exclusive), then nothing.
    - OTHERWISE NOTHING: more than an hour after the end, or more than 24 h
      before the start.

  THE TIME (FormatTimeLeft), from WHOLE SECONDS, never days:
      1 hour or more            '36h 31min'  (minutes rounded UP, two digits)
      10 minutes to under 1 h   '42min'      (rounded UP)
      under 10 minutes          '9:59'       (M:SS, changes every second)
    The tier is chosen AFTER rounding up, so 3541 s reads '1h 00min' and
    600 s reads '10min'; 599 s reads '9:59'. h and min are the international
    symbols and are not translated.

  THE WARNING (ContestTimeLeftWarning), WHILE RUNNING ONLY, from the raw
  seconds: amber under 1 hour, red under 10 minutes. So from 3541 s to 3599 s
  the panel reads '1h 00min left' in amber: there IS less than an hour left,
  and the text has rounded up. Every other time the operator's own element
  colours apply (MainUnit maps the level to colours; this unit knows none).

  THE TOOLTIP (ContestTimeLeftHint): the exact UTC instant of the next
  boundary -- 'Starts 2100Z Sat' before the start, 'Ends 0300Z Mon' while it
  runs, '' otherwise. THE REAL INSTANT, NOT A FRIENDLIER ONE: a contest that
  ends at 0000Z Monday reads 'Ends 0000Z Mon', because that is the instant
  the countdown reaches, not '2359Z Sun' (which would be a minute early).

  WHICH DATE THE PERIOD IS RESOLVED AGAINST: THE CLOCK, uSpotAge.UTCNow --
  never the log's dates and never the hand-log clock. The countdown is about
  the contest on the air now. uContestSchedule.TryNextSchedulePeriod answers
  the clause's FIRST period (in time order, every anchor kind) whose END is
  after the instant asked about. It is asked about now minus one hour, so a
  period that ended within the hour is still answered (and reads 'Contest
  over'); otherwise the answer is the period running now or the next one.
  The one-hour edges are decided in whole seconds since the end, never by
  the resolver's floating-point compare; a period found that ended an hour
  or more ago (the compare and the rounding disagree by under a second) is
  answered again from now.

  THE LOG'S OWN DATES PLAY NO PART (NY4I, 2026-12-04). A rule that blanked a
  log whose earliest QSO was from an earlier year would also have blanked a
  January contest holding a December test QSO.

  UTC ONLY. The sponsor's UTC is the contest's definition; the local clock
  zone never enters. *)

{$I tr4w.inc}

interface

uses
   uContestSchedule;   (* TScheduleClause, the parser and the resolver *)

type
   TContestPhase = (
      cpNoWindow,     (* no start, no end, or an end not after the start *)
      cpNotStarted,   (* now is before the start *)
      cpRunning,      (* start <= now < end *)
      cpEnded);       (* now is at or after the end *)

(* Which side of the window aNowUTC is on. A zero (or negative) start or end
  is "not known", as an unset TDateTime is. *)
function ContestPhaseAt(const aNowUTC, aStartUTC, aEndUTC: TDateTime): TContestPhase;

(* Whole seconds to the next boundary: to the END while running, to the START
  before it, 0 otherwise. At least 1 while running or before the start, so
  the panel never reads 0:00 while there is still time; it is blank (or
  'Contest over') at the end. *)
function ContestSecondsLeft(const aNowUTC, aStartUTC, aEndUTC: TDateTime): integer;

(* aSeconds in the panel's three tiers -- see the unit note. Digits and the
  international symbols h and min only, so nothing here is translated.
  Zero or negative reads '0:00'. *)
function FormatTimeLeft(const aSeconds: integer): string;

const
   (* THE LEAD-IN: 'Starts in' shows only this close to the start. *)
   CONTEST_LEAD_IN_MINUTES = 24 * 60;
   (* 'Contest over' shows for this long from the end instant. *)
   CONTEST_OVER_SECONDS = 60 * 60;
   (* Below this the time reads M:SS (and the warning is red). *)
   CONTEST_SECONDS_TIER_BELOW = 10 * 60;
   (* Below this, while running, the warning is amber. *)
   CONTEST_AMBER_BELOW_SECONDS = 60 * 60;

type
   (* WHAT THE PANEL SHOWS. *)
   TContestTimeLeftShow = (
      ctlNothing,     (* blank *)
      ctlStartsIn,    (* 'Starts in <time>', within the lead-in *)
      ctlTimeLeft,    (* '<time> left' while it runs *)
      ctlOver);       (* 'Contest over', for an hour from the end *)

   (* THE WARNING COLOUR LEVEL. ctwNone is the operator's own colours. *)
   TContestTimeLeftWarning = (
      ctwNone,
      ctwAmber,       (* running, under an hour left *)
      ctwRed);        (* running, under ten minutes left *)

(* WHETHER aScheduleText COUNTS DOWN AT ALL: it parses, is not 'unscheduled',
  and states one or more clauses, EVERY one of them TIMED. The panel is shown
  for such a contest only. aSchedule is the parsed schedule when True. *)
function TryTimedSchedule(const aScheduleText: string;
                          out aSchedule: TContestSchedule): boolean;

(* THE START OF THE SESSION A LOG MADE AT aNowUTC IS FOR: the one running, or
  one that began within the hour (a log is often made a little late), else the
  next. aScheduleText must be TIMED and parse (TryTimedSchedule); False
  otherwise, aStartUTC 0. Asked by contests that run several sessions in a day
  (the CWT, the CW Open), whose log name carries the start so two sessions of
  one date are not one name. *)
function TryNextSessionStart(const aScheduleText: string;
                             const aNowUTC: TDateTime;
                             out aStartUTC: TDateTime): boolean;

(* THE DECISION -- see the unit note. aSeconds is the time to show (0 for
  ctlNothing and ctlOver). aInstantUTC is the boundary the tooltip names: the
  start for ctlStartsIn, the end for ctlTimeLeft and ctlOver, 0 for
  ctlNothing. *)
function DecideContestTimeLeft(const aScheduleText: string;
                               const aNowUTC: TDateTime;
                               out aSeconds: integer;
                               out aInstantUTC: TDateTime): TContestTimeLeftShow;

(* THE TEXT FOR A DECISION: '' for ctlNothing. Words from uAppStrings. *)
function ContestTimeLeftText(const aShow: TContestTimeLeftShow;
                             const aSeconds: integer): string;

(* THE WARNING FOR A DECISION: amber or red while RUNNING only. *)
function ContestTimeLeftWarning(const aShow: TContestTimeLeftShow;
                                const aSeconds: integer): TContestTimeLeftWarning;

(* aInstantUTC as 'HHMMZ Ddd', rounded to the whole second first (so a
  floating-point 23:59:59.9999 is the next day's 0000Z). The day name is the
  translated TC_SUN..TC_SAT. *)
function FormatUTCDayTime(const aInstantUTC: TDateTime): string;

(* THE TOOLTIP FOR A DECISION: 'Starts <instant>' before the start, 'Ends
  <instant>' while running, '' otherwise. Words from uAppStrings. *)
function ContestTimeLeftHint(const aShow: TContestTimeLeftShow;
                             const aInstantUTC: TDateTime): string;

(* WHETHER THE PANEL IS SHOWN: the operator's SHOW CONTEST TIME LEFT
  (Settings.MainWindow.ShowContestTimeLeft) is on AND the open contest counts
  down (TryTimedSchedule). Off hides it whatever the contest. *)
function ContestTimeLeftPanelShown(const aSettingOn: boolean;
                                   const aContestCounts: boolean): boolean;

implementation

uses
   SysUtils,
   uTR4WStrings,   (* TC_SUN..TC_SAT, the translated short day names *)
   uAppStrings;

function WindowIsKnown(const aStartUTC, aEndUTC: TDateTime): boolean;
begin
   Result := (aStartUTC > 0) and (aEndUTC > aStartUTC);
end;

function ContestPhaseAt(const aNowUTC, aStartUTC, aEndUTC: TDateTime): TContestPhase;
begin
   if not WindowIsKnown(aStartUTC, aEndUTC) then
      begin
      Result := cpNoWindow;
      end
   else if aNowUTC < aStartUTC then
      begin
      Result := cpNotStarted;
      end
   else if aNowUTC < aEndUTC then
      begin
      Result := cpRunning;
      end
   else
      begin
      Result := cpEnded;
      end;
end;

(* Whole seconds from aFrom to aTo, rounded to the nearest second so a
  TDateTime's floating-point residue (a few microseconds either way) cannot
  turn an exact minute into one more. *)
function SecondsUntil(const aFrom, aTo: TDateTime): Int64;
begin
   Result := Round((aTo - aFrom) * SecsPerDay);
end;

const
   (* THE CEILING OF A COUNT: no contest and no lead-in comes near it (the
     schedule grammar caps a period at a week), and it keeps the rounding
     below (+ 59) clear of integer overflow for any window passed in. *)
   MAX_SECONDS_LEFT = 366 * 24 * 60 * 60;

(* At least 1, at most MAX_SECONDS_LEFT. *)
function ClampedSeconds(const aSeconds: Int64): integer;
begin
   if aSeconds < 1 then
      begin
      Result := 1;
      end
   else if aSeconds > MAX_SECONDS_LEFT then
      begin
      Result := MAX_SECONDS_LEFT;
      end
   else
      begin
      Result := integer(aSeconds);
      end;
end;

function CeilingMinutes(const aSeconds: integer): integer;
begin
   if aSeconds <= 0 then
      begin
      Result := 0;
      end
   else
      begin
      Result := (aSeconds + 59) div 60;
      end;
end;

function ContestSecondsLeft(const aNowUTC, aStartUTC, aEndUTC: TDateTime): integer;
begin
   (* At least one: under half a second rounds to 0, and a boundary still
     ahead must not read 0:00. *)
   case ContestPhaseAt(aNowUTC, aStartUTC, aEndUTC) of
      cpNotStarted:
         begin
         Result := ClampedSeconds(SecondsUntil(aNowUTC, aStartUTC));
         end;
      cpRunning:
         begin
         Result := ClampedSeconds(SecondsUntil(aNowUTC, aEndUTC));
         end;
   else
      begin
      Result := 0;
      end;
   end;
end;

function FormatTimeLeft(const aSeconds: integer): string;
var
   seconds: integer;
   minutes: integer;
begin
   seconds := aSeconds;
   if seconds < 0 then
      begin
      seconds := 0;
      end
   else if seconds > MAX_SECONDS_LEFT then
      begin
      seconds := MAX_SECONDS_LEFT;
      end;

   (* UnicodeFormat, not Format: FPC 3.2.2's SysUtils.Format and IntToStr are
     AnsiString, and this unit's strings are not. *)
   if seconds < CONTEST_SECONDS_TIER_BELOW then
      begin
      Result := UnicodeFormat('%d:%.2d', [seconds div 60, seconds mod 60]);
      Exit;
      end;

   (* THE TIER FROM THE ROUNDED-UP MINUTES: 3541 s is 60 min, so '1h 00min'. *)
   minutes := CeilingMinutes(seconds);
   if minutes >= 60 then
      begin
      Result := UnicodeFormat('%dh %.2dmin', [minutes div 60, minutes mod 60]);
      end
   else
      begin
      Result := UnicodeFormat('%dmin', [minutes]);
      end;
end;

function TryTimedSchedule(const aScheduleText: string;
                          out aSchedule: TContestSchedule): boolean;
var
   parseError: string;
   i: integer;
begin
   Result := False;
   aSchedule := Default(TContestSchedule);
   (* '' IS "NOT STATED" and is not a parse error worth anything here. *)
   if Trim(aScheduleText) = '' then
      begin
      Exit;
      end;
   if not TryParseContestSchedule(aScheduleText, aSchedule, parseError) then
      begin
      aSchedule := Default(TContestSchedule);
      Exit;
      end;
   if aSchedule.Unscheduled or (Length(aSchedule.Clauses) = 0) then
      begin
      aSchedule := Default(TContestSchedule);
      Exit;
      end;
   (* ONE DATE-ONLY CLAUSE SPOILS IT: its midnight is the parser's, not the
     sponsor's, so a countdown to it would state a time nobody published. *)
   for i := 0 to High(aSchedule.Clauses) do
      begin
      if not aSchedule.Clauses[i].HasWindow then
         begin
         aSchedule := Default(TContestSchedule);
         Exit;
         end;
      end;
   Result := True;
end;

(* THE PERIOD THAT MATTERS, OF EVERY CLAUSE: the one whose END comes first
  among those ending after aFromUTC (a clause's own answer is already its
  first such period). With one clause this is that clause's answer; with
  several (CWT's four weekly hours) it is the session running, else the next. *)
function TryEarliestPeriod(const aSchedule: TContestSchedule;
                           const aFromUTC: TDateTime;
                           out aStartUTC, aEndUTC: TDateTime): boolean;
var
   i: integer;
   startUTC, endUTC: TDateTime;
begin
   Result := False;
   aStartUTC := 0;
   aEndUTC := 0;
   for i := 0 to High(aSchedule.Clauses) do
      begin
      if TryNextSchedulePeriod(aSchedule.Clauses[i], aFromUTC, startUTC, endUTC) then
         begin
         if (not Result) or (endUTC < aEndUTC) then
            begin
            aStartUTC := startUTC;
            aEndUTC := endUTC;
            Result := True;
            end;
         end;
      end;
end;

function TryNextSessionStart(const aScheduleText: string;
                             const aNowUTC: TDateTime;
                             out aStartUTC: TDateTime): boolean;
var
   schedule: TContestSchedule;
   endUTC: TDateTime;
begin
   aStartUTC := 0;
   Result := TryTimedSchedule(aScheduleText, schedule) and
             TryEarliestPeriod(schedule, aNowUTC - 1 / 24, aStartUTC, endUTC);
   if not Result then
      begin
      aStartUTC := 0;
      end;
end;

function DecideContestTimeLeft(const aScheduleText: string;
                               const aNowUTC: TDateTime;
                               out aSeconds: integer;
                               out aInstantUTC: TDateTime): TContestTimeLeftShow;
var
   schedule: TContestSchedule;
   startUTC, endUTC: TDateTime;
   sinceEnd: Int64;
begin
   Result := ctlNothing;
   aSeconds := 0;
   aInstantUTC := 0;
   if not TryTimedSchedule(aScheduleText, schedule) then
      begin
      Exit;
      end;
   (* THE PERIOD THAT ENDED WITHIN THE HOUR, ELSE THE ONE RUNNING NOW, ELSE
     THE NEXT ONE, OF ANY CLAUSE: the earliest end after the instant asked
     about. *)
   if not TryEarliestPeriod(schedule, aNowUTC - CONTEST_OVER_SECONDS / SecsPerDay,
                            startUTC, endUTC) then
      begin
      Exit;
      end;

   if ContestPhaseAt(aNowUTC, startUTC, endUTC) = cpEnded then
      begin
      sinceEnd := SecondsUntil(endUTC, aNowUTC);
      if sinceEnd < CONTEST_OVER_SECONDS then
         begin
         Result := ctlOver;
         aInstantUTC := endUTC;
         Exit;
         end;
      (* AN HOUR OR MORE AGO by the whole seconds: ask again from now. *)
      if not TryEarliestPeriod(schedule, aNowUTC, startUTC, endUTC) then
         begin
         Exit;
         end;
      end;

   case ContestPhaseAt(aNowUTC, startUTC, endUTC) of
      cpRunning:
         begin
         Result := ctlTimeLeft;
         aSeconds := ContestSecondsLeft(aNowUTC, startUTC, endUTC);
         aInstantUTC := endUTC;
         end;
      cpNotStarted:
         begin
         (* WHOLE MINUTES, rounded up, compared as integers: no floating-point
           comparison at the 24-hour boundary. *)
         aSeconds := ContestSecondsLeft(aNowUTC, startUTC, endUTC);
         if CeilingMinutes(aSeconds) <= CONTEST_LEAD_IN_MINUTES then
            begin
            Result := ctlStartsIn;
            aInstantUTC := startUTC;
            end
         else
            begin
            aSeconds := 0;
            end;
         end;
      else
         begin
         (* cpNoWindow, or cpEnded on the second ask: the resolver answers a
           period whose end is after now, so neither is expected; blank is
           safe. *)
         end;
   end;
end;

function ContestTimeLeftText(const aShow: TContestTimeLeftShow;
                             const aSeconds: integer): string;
begin
   (* RESOURCESTRINGS ARE 8-BIT and this unit's strings are not, so the
     pattern is widened before UnicodeFormat (FPC 3.2.2's Format is
     AnsiString). *)
   case aShow of
      ctlStartsIn:
         begin
         Result := UnicodeFormat(string(SContestTimeStartsIn),
                                 [FormatTimeLeft(aSeconds)]);
         end;
      ctlTimeLeft:
         begin
         Result := UnicodeFormat(string(SContestTimeLeft),
                                 [FormatTimeLeft(aSeconds)]);
         end;
      ctlOver:
         begin
         Result := string(SContestTimeOver);
         end;
      else
         begin
         Result := '';
         end;
   end;
end;

function ContestTimeLeftWarning(const aShow: TContestTimeLeftShow;
                                const aSeconds: integer): TContestTimeLeftWarning;
begin
   Result := ctwNone;
   if aShow <> ctlTimeLeft then
      begin
      Exit;
      end;
   if aSeconds < CONTEST_SECONDS_TIER_BELOW then
      begin
      Result := ctwRed;
      end
   else if aSeconds < CONTEST_AMBER_BELOW_SECONDS then
      begin
      Result := ctwAmber;
      end;
end;

function ShortDayName(const aDayOfWeek: integer): string;
begin
   (* SysUtils.DayOfWeek: 1 is Sunday. *)
   case aDayOfWeek of
      1:
         begin
         Result := string(TC_SUN);
         end;
      2:
         begin
         Result := string(TC_MON);
         end;
      3:
         begin
         Result := string(TC_TUE);
         end;
      4:
         begin
         Result := string(TC_WED);
         end;
      5:
         begin
         Result := string(TC_THU);
         end;
      6:
         begin
         Result := string(TC_FRI);
         end;
      else
         begin
         Result := string(TC_SAT);
         end;
   end;
end;

function FormatUTCDayTime(const aInstantUTC: TDateTime): string;
var
   totalSeconds: Int64;
   days: Int64;
   secondOfDay: Int64;
   dayStart: TDateTime;
begin
   (* INTEGER ARITHMETIC AFTER ONE ROUNDING, so a value a hair before
     midnight cannot print as 2359Z of the day before, and a time of day
     never carries into 24:00. *)
   totalSeconds := Round(aInstantUTC * SecsPerDay);
   days := totalSeconds div SecsPerDay;
   secondOfDay := totalSeconds mod SecsPerDay;
   (* AN ASSIGNMENT, NOT A CAST: TDateTime(anInt64) may reinterpret the bits
     rather than convert the value. *)
   dayStart := days;
   Result := UnicodeFormat('%.2d%.2dZ %s',
                           [secondOfDay div 3600,
                            (secondOfDay mod 3600) div 60,
                            ShortDayName(DayOfWeek(dayStart))]);
end;

function ContestTimeLeftHint(const aShow: TContestTimeLeftShow;
                             const aInstantUTC: TDateTime): string;
begin
   case aShow of
      ctlStartsIn:
         begin
         Result := UnicodeFormat(string(SContestTimeStartsAtHint),
                                 [FormatUTCDayTime(aInstantUTC)]);
         end;
      ctlTimeLeft:
         begin
         Result := UnicodeFormat(string(SContestTimeEndsAtHint),
                                 [FormatUTCDayTime(aInstantUTC)]);
         end;
      else
         begin
         Result := '';
         end;
   end;
end;

function ContestTimeLeftPanelShown(const aSettingOn: boolean;
                                   const aContestCounts: boolean): boolean;
begin
   Result := aSettingOn and aContestCounts;
end;

end.
