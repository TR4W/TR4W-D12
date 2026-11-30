unit uSystemWatch;

(* HAS THE DISPLAY LAYOUT CHANGED?

  A question Windows used to answer by sending the main window a message --
  WM_DISPLAYCHANGE -- which is why TR4W had a window procedure subclassed in
  front of its LCL form to catch it. It has no cross-platform equivalent, and
  NY4I named the alternative on 2026-09-06: "unless there is an alternative
  cross platform way, a timer to check both time and screen info?"

  So it is POLLED. The helper is self-seeding: the first call records the
  current state and answers False, and every later call compares and answers
  once per change.

  WHY POLLING IS HONEST HERE RATHER THAN A DOWNGRADE. The event is rare and
  need not be handled to the millisecond -- a monitor being unplugged is
  noticed within one tick. Against that, a window message needs a window, a
  handle, a procedure subclassed in front of the LCL's own, and an allow-list
  entry saying TR4W claims it; that machinery is the thing that does not port.

  THE CLOCK HALF (SystemClockJumped, the WM_TIMECHANGE replacement) WAS DELETED
  for issue 413. It compared Now with GetTickCount64, which in the FPC 3.2.2
  Unix RTL is monotonic only on Linux and FreeBSD, so on macOS it could not see
  a jump. Nothing needs to: the one-second tick paints the clock from a fresh
  reading on every call and runs its minute and hour work when the reading's
  minute or hour differs from the last one (uClockChange). *)

{$I ..\..\tr4w.inc}

interface

{ True ONCE, on the tick after the screen geometry or monitor count changed.
  Self-seeding: the first call answers False. }
function DisplayLayoutChanged: boolean;

(* RE-READ THE DISPLAY COLOUR DEPTH into tEightBitsPerPixel.

  There is no LCL equivalent, and exactly one reader: uGradient collapses a
  gradient to a flat fill on an 8-bit display. Windows-only INSIDE, so the
  caller needs no conditional -- elsewhere the startup value stands, which on
  any platform that is not Windows means the False it was initialised to. *)
procedure RefreshColourDepth;

implementation

uses
   Forms,     { Screen }
{$IFDEF WINDOWS}
   LCLIntf,    { GetDC / GetDeviceCaps / ReleaseDC -- see RefreshColourDepth.
                 The LCL declares all three, and BITSPIXEL is in LCLType, so
                 each widget set answers for its own screen. }
   LCLType,
{$ENDIF}
   VC;         { tEightBitsPerPixel }

var
   GHaveLayout: boolean = False;
   GLastWidth:  integer = 0;
   GLastHeight: integer = 0;
   GLastCount:  integer = 0;

procedure RefreshColourDepth;
{$IFDEF WINDOWS}
var
   dc: HDC;
{$ENDIF}
begin
{$IFDEF WINDOWS}
   dc := LCLIntf.GetDC(0);
   if dc <> 0 then
      begin
      try
         tEightBitsPerPixel := LCLIntf.GetDeviceCaps(dc, BITSPIXEL) <= 8;
      finally
         LCLIntf.ReleaseDC(0, dc);
      end;
      end;
{$ENDIF}
end;

function DisplayLayoutChanged: boolean;
var
   w, h, n: integer;
begin
   Result := False;

   (* Screen, not GetSystemMetrics: the LCL keeps these for every widget set,
     and MonitorCount is what catches a display being added or removed at the
     same overall desktop size. *)
   w := Screen.Width;
   h := Screen.Height;
   n := Screen.MonitorCount;

   if not GHaveLayout then
      begin
      GHaveLayout := True;
      GLastWidth  := w;
      GLastHeight := h;
      GLastCount  := n;
      Exit;
      end;

   Result := (w <> GLastWidth) or (h <> GLastHeight) or (n <> GLastCount);

   GLastWidth  := w;
   GLastHeight := h;
   GLastCount  := n;
end;

end.
