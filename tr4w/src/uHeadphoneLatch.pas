(* THE HEADPHONES OF THE YCCC BOX WHILE THE COMPUTER TRANSMITS (NY4I, 2026-12-29).

  Latch and Split Stereo ask which radio is transmitting. As the manual of the box has it,
  only what the COMPUTER sends counts: a CW, voice or digital message, and not the paddle,
  the microphone or the footswitch, which come to TR4W as PTT and look the same there. So
  this asks the senders of messages and not the PTT.

  A sender says that it begins. Nothing says for all of them that a message is over, so
  while one is on its way a timer asks. It does not run at any other time. *)
unit uHeadphoneLatch;
{$I tr4w.inc}

interface

uses
   LogRadio;      (* RadioPtr *)

(* The computer is about to send on aRadio. Any thread, never blocks, and may be called
  again for every piece of one message. *)
procedure NoteMessageStarting(const aRadio: RadioPtr);

(* Is a message over? aQuiet: milliseconds since it was last seen being sent, or since it
  began when it was never seen. *)
function MessageIsOver(const aSeen: boolean; const aQuiet: QWord): boolean;

implementation

uses
   SysUtils,
   ExtCtrls,           (* TTimer *)
   LogK1EA,            (* DVPOn *)
   LogCW,              (* CWStillBeingSent, DigitalMessageBusy *)
   uMainThreadWork,
   uSettingsModel,
   uYCCCSO2R;

const
   LOOK_MS = 50;
   (* A keyer needs a moment to say that it is busy. *)
   NEVER_SEEN_MS = 1000;

type
   (* TTimer wants a method. *)
   TMessageWatch = class(TObject)
   public
      procedure Look(Sender: TObject);
   end;

var
   GTimer: TTimer = nil;
   GWatch: TMessageWatch = nil;
   GRadio: LongInt = 0;       (* 1 or 2 while a message is on its way *)
   GSeen: boolean = False;    (* main thread, as the next *)
   GLastSent: QWord = 0;      (* when it was last seen being sent, or began *)

function MessageIsOver(const aSeen: boolean; const aQuiet: QWord): boolean;
begin
   if aSeen then
      begin
      Result := aQuiet > 0;
      end
   else
      begin
      Result := aQuiet >= NEVER_SEEN_MS;
      end;
end;

procedure TMessageWatch.Look(Sender: TObject);
begin
   if CWStillBeingSent or DVPOn or DigitalMessageBusy then
      begin
      GSeen := True;
      GLastSent := GetTickCount64;
      end
   else if MessageIsOver(GSeen, GetTickCount64 - GLastSent) then
      begin
      GTimer.Enabled := False;
      InterlockedExchange(GRadio, 0);
      YCCCComputerTransmits(0);
      end;
end;

(* mtHeadphoneLatch, on the main thread. *)
procedure WatchTheMessage;
begin
   if GTimer = nil then
      begin
      GWatch := TMessageWatch.Create;
      GTimer := TTimer.Create(nil);
      GTimer.Enabled := False;
      GTimer.Interval := LOOK_MS;
      GTimer.OnTimer := GWatch.Look;
      end;
   GSeen := False;
   GLastSent := GetTickCount64;
   GTimer.Enabled := True;
end;

procedure NoteMessageStarting(const aRadio: RadioPtr);
var
   radio: LongInt;
begin
   if (aRadio = nil)               or
      (not YCCCSwitchingWanted)    or
      not (Settings.Yccc.HeadphoneLatch or Settings.Yccc.SplitStereo) then
      begin
      Exit;
      end;
   radio := 1;
   if aRadio = @Radio2 then
      begin
      radio := 2;
      end;
   (* ONCE A MESSAGE: what the operator chooses to hear during it stays. *)
   if InterlockedExchange(GRadio, radio) <> radio then
      begin
      YCCCComputerTransmits(radio);
      end;
   RequestMainThreadJob(mtHeadphoneLatch);
end;

initialization
   RegisterMainThreadJob(mtHeadphoneLatch, @WatchTheMessage);

finalization
   (* The timer before the object that its OnTimer names. *)
   FreeAndNil(GTimer);
   FreeAndNil(GWatch);

end.
