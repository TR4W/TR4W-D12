(* WHEN TO COMPARE THE COMPUTER'S CLOCK WITH AN NTP SERVER AGAIN -- issue 416.

  The check itself is uSynTime's; this unit only says when. A leaf: no clock is
  read here, the caller passes both.

    every hour                        CLOCK_CHECK_INTERVAL_MS
    every 5 minutes while it is off   so the warning stays until it is set
    at once, when the clock JUMPED    the time of day moved differently from the
                                      computer's own running counter

  The jump needs no network to see, and it is the case the issue is about:
  something sets the clock in the middle of a contest. A clock that is being
  steered gently gains or loses far less than CLOCK_JUMP_MS in a second.

  ONE CHECK AT A TIME, AND NO JUMP IS LOST. A check takes seconds on its own
  thread. A jump seen meanwhile is kept, and the next check starts as soon as
  CheckFinished is called: the one under way may have read the old time.

  MAIN THREAD ONLY. The check's thread hands its answer over; it never touches
  this object. *)
unit uClockWatch;

{$I tr4w.inc}

interface

const
   CLOCK_CHECK_INTERVAL_MS = 60 * 60 * 1000;
   CLOCK_RECHECK_WHILE_OFF_MS = 5 * 60 * 1000;
   CLOCK_JUMP_MS = 2000;

type
   TClockWatch = class
   private
      FStarted:     boolean;
      FLastTickMs:  Int64;
      FLastUtc:     TDateTime;
      FLastCheckMs: Int64;
      FChecking:    boolean;
      FJumped:      boolean;
      FClockIsOff:  boolean;
   public
      (* Called about once a second. True when a check is to start now; the
        caller starts it, and the watch waits for CheckFinished. The first
        call only starts the watch: the check at start-up is its own. aTickMs
        never goes back (GetTickCount64). *)
      function Due(aTickMs: Int64; aUtc: TDateTime): boolean;
      (* A check that Due did not ask for, the one at start-up, has started. *)
      procedure CheckStarted;
      (* The check is over. aAnswered False: no time server answered, and what
        was known of the clock stands. *)
      procedure CheckFinished(aAnswered, aClockIsOff: boolean);
   end;

implementation

procedure TClockWatch.CheckStarted;
begin
   FChecking := True;
end;

procedure TClockWatch.CheckFinished(aAnswered, aClockIsOff: boolean);
begin
   FChecking := False;
   if aAnswered then
      begin
      FClockIsOff := aClockIsOff;
      end;
end;

function TClockWatch.Due(aTickMs: Int64; aUtc: TDateTime): boolean;
var
   interval, moved: Int64;
begin
   Result := False;
   if not FStarted then
      begin
      FStarted := True;
      FLastCheckMs := aTickMs;
      end
   else
      begin
      interval := CLOCK_CHECK_INTERVAL_MS;
      if FClockIsOff then
         begin
         interval := CLOCK_RECHECK_WHILE_OFF_MS;
         end;
      moved := Round((aUtc - FLastUtc) * 24 * 60 * 60 * 1000);
      if Abs(moved - (aTickMs - FLastTickMs)) > CLOCK_JUMP_MS then
         begin
         FJumped := True;
         end;
      Result := (not FChecking) and
                (FJumped or (aTickMs - FLastCheckMs >= interval));
      end;
   FLastTickMs := aTickMs;
   FLastUtc := aUtc;
   if Result then
      begin
      FJumped := False;
      FChecking := True;
      FLastCheckMs := aTickMs;
      end;
end;

end.
