unit uClockChange;

(* WHAT CHANGED ON THE UTC CLOCK SINCE THE LAST TICK (issue 413).

  The one-second tick used to run its per-minute work only on a tick that read
  second 0, and its hourly work only when that tick also read minute 0. The
  1000 ms timer is not tied to the clock, so a tick can land on second 59 and
  then second 1, and the minute's work -- the HH:MM clock, the date, band map
  ageing, the hourly reset, reminders -- was simply skipped. A Mac showed the
  previous day's date at 01:56 UTC that way. The same test also let the work
  run TWICE when two calls landed inside second 0 (the timer, or the tight
  loops in logsubs2 that call the tick themselves).

  So the question is asked the other way round: not "is this second 0" but
  "is this a different minute (or hour) from the one the last tick saw". A
  gap of any length, a step backwards, or a new day with the same hour number
  is ONE change, reported once; another call inside the same minute is none.

  THE KEY IS PLAIN ARITHMETIC ON THE FIELDS, NEVER EncodeDate. The hand-log
  clock can be all zeros (it is not read from the system in that mode), and
  EncodeDate raises on a zero month. The key is not a count of minutes -- it
  has gaps between months -- but only equality is asked of it, and every
  (year, month, day, hour, minute) has its own key, and every (year, month,
  day, hour) its own key div 60.

  NO LCL, NO GLOBALS. logwind keeps the previous key; uTestClockChange pins
  the rules. *)

{$I tr4w.inc}

interface

type
   TClockChange  = (ccMinute, ccHour);
   TClockChanges = set of TClockChange;

const
   (* The previous key before the first tick. Comparing against it reports
     nothing, so starting the program does not count as a change. *)
   NO_CLOCK_MINUTE = -1;

(* One key per clock minute. Month is taken as 0..12 and day as 0..31, so a
  zeroed clock has a key too. *)
function ClockMinuteKey(const aYear, aMonth, aDay, aHour, aMinute: word): Int64;

(* What changed between the minute keyed aPreviousKey and the one keyed
  aCurrentKey. [] when aPreviousKey is NO_CLOCK_MINUTE (the first tick) or the
  two are the same minute. A different minute is ccMinute; a different
  (year, month, day, hour) is ccHour as well, whichever way the clock moved. *)
function ClockChangesSince(const aPreviousKey, aCurrentKey: Int64): TClockChanges;

implementation

function ClockMinuteKey(const aYear, aMonth, aDay, aHour, aMinute: word): Int64;
begin
   Result := ((((Int64(aYear) * 13 + aMonth) * 32 + aDay) * 24 + aHour) * 60) + aMinute;
end;

function ClockChangesSince(const aPreviousKey, aCurrentKey: Int64): TClockChanges;
begin
   Result := [];

   if (aPreviousKey = NO_CLOCK_MINUTE) or
      (aPreviousKey = aCurrentKey) then
      begin
      Exit;
      end;

   Include(Result, ccMinute);

   if (aPreviousKey div 60) <> (aCurrentKey div 60) then
      begin
      Include(Result, ccHour);
      end;
end;

end.
