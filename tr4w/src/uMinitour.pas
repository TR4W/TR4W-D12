unit uMinitour;

(* THE MINITOUR -- a contest cut into tours of a few minutes, each one a fresh
  dupe sheet (MINITEST: 12 tours of 10 minutes an hour; issue 484).

  MINITOUR DURATION is 0, meaning "no minitour", or 5..60 minutes. D7's row said
  "integer from 5 to 60"; 0 is the value the program has always used for off.
  1..4 are not durations anybody runs, and the setting's subrange (0..60,
  uSettingsModel.TTourDuration) cannot say that, so the allowed list here is
  registered as the setting's vocabulary: it is the offer in Preferences AND the
  refusal for every channel that sets the value by name (Preferences, a .cfg,
  a peer, the log's own stored rows).

  THE ROW ON SCREEN (MainUnit.ApplyMinitourSetting, uMainForm's tour bar): D7's
  rule, unchanged -- the tour's minute is the UTC minute mod the duration, the
  bar is filled that fraction of its width, and the readout says
  "New tour <minute>/<duration>". Minute 0 is a tour's start: D7 put the bar in
  marquee mode for that minute, and so does this (MinitourMarqueeLeft).

  NO LCL: MainUnit and uMainForm hand the numbers in. uTestMinitourDuration
  pins every rule. *)

{$I tr4w.inc}

interface

uses
   SysUtils;   (* TArray -- FPC declares it in SysUtils, not System *)

const
   MINITOUR_OFF          = 0;
   MINITOUR_MIN_MINUTES  = 5;
   MINITOUR_MAX_MINUTES  = 60;

(* 0, or MINITOUR_MIN_MINUTES..MINITOUR_MAX_MINUTES. *)
function MinitourDurationAllowed(const aMinutes: integer): boolean;

(* The allowed values as text, '0' first and then '5'..'60': the setting's
  registered vocabulary. *)
function MinitourDurationValues: TArray<string>;

(* Whether the tour row is on the main window at all. *)
function MinitourRowShown(const aDuration: integer): boolean;

(* The minute within the tour, 0..aDuration-1. 0 when there is no minitour (or
  for a minute that is out of 0..59, which a UTC clock never gives). *)
function MinitourPosition(const aUTCMinute, aDuration: integer): integer;

(* Whether this minute starts a tour: the dupe sheet is cleared (when DUPE
  SHEET AUTO RESET is on) and the bar runs its marquee for the minute. *)
function MinitourStarts(const aPosition: integer): boolean;

(* The filled width of a bar aBarWidth wide at aPosition of aDuration, in
  whole pixels, never below 0 or past aBarWidth. 0 for no minitour. *)
function MinitourFillWidth(const aBarWidth, aPosition, aDuration: integer): integer;

(* THE MARQUEE: a block one quarter of the bar wide sweeping left to right.
  Its width, and its Left after aTick steps -- from fully off the left edge to
  fully off the right edge, then round again. The bar's own client area clips
  whatever lies outside it. *)
function MinitourMarqueeBlockWidth(const aBarWidth: integer): integer;
function MinitourMarqueeLeft(const aTick, aBarWidth: integer): integer;

implementation

function MinitourDurationAllowed(const aMinutes: integer): boolean;
begin
   Result := (aMinutes = MINITOUR_OFF) or
             ((aMinutes >= MINITOUR_MIN_MINUTES) and (aMinutes <= MINITOUR_MAX_MINUTES));
end;

function MinitourDurationValues: TArray<string>;
var
   minutes, n: integer;
begin
   SetLength(Result, 1 + MINITOUR_MAX_MINUTES - MINITOUR_MIN_MINUTES + 1);
   Result[0] := IntToStr(MINITOUR_OFF);
   n := 1;
   for minutes := MINITOUR_MIN_MINUTES to MINITOUR_MAX_MINUTES do
      begin
      Result[n] := IntToStr(minutes);
      inc(n);
      end;
end;

function MinitourRowShown(const aDuration: integer): boolean;
begin
   Result := aDuration <> MINITOUR_OFF;
end;

function MinitourPosition(const aUTCMinute, aDuration: integer): integer;
begin
   if (aDuration <= 0) or (aUTCMinute < 0) then
      begin
      Result := 0;
      Exit;
      end;
   Result := aUTCMinute mod aDuration;
end;

function MinitourStarts(const aPosition: integer): boolean;
begin
   Result := aPosition = 0;
end;

function MinitourFillWidth(const aBarWidth, aPosition, aDuration: integer): integer;
begin
   if (aDuration <= 0) or (aBarWidth <= 0) or (aPosition <= 0) then
      begin
      Result := 0;
      Exit;
      end;
   if aPosition >= aDuration then
      begin
      Result := aBarWidth;
      Exit;
      end;
   Result := (aBarWidth * aPosition) div aDuration;
end;

function MinitourMarqueeBlockWidth(const aBarWidth: integer): integer;
begin
   Result := aBarWidth div 4;
   if Result < 1 then
      begin
      Result := 1;
      end;
end;

function MinitourMarqueeLeft(const aTick, aBarWidth: integer): integer;
var
   block, step, travel: integer;
begin
   block := MinitourMarqueeBlockWidth(aBarWidth);
   (* ABOUT TWO SECONDS A SWEEP at the bar's usual width and a 100 ms tick:
     twenty steps across the bar plus the block. *)
   step := aBarWidth div 20;
   if step < 1 then
      begin
      step := 1;
      end;
   travel := aBarWidth + block;
   if travel < 1 then
      begin
      travel := 1;
      end;
   Result := ((Abs(aTick) * step) mod travel) - block;
end;

end.
