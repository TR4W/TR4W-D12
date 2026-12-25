unit uYCCCKeyerPort;
{$I tr4w.inc}

(* THE YCCC KEYER: the CW keyer inside a YCCC SO2R box, on the port of a WinKeyer
  (NY4I, issue 547: "why treat it any different since the only thing different is how
  we access it").

  uWinKey speaks WinKeyer to a TSerialPort. This one is no serial port: what is written
  to it is read as WinKeyer commands and sent to the box as the box's own, and what the
  box says is handed back as a WinKeyer would have said it. So the speed pot, Ignore
  speed pot, sending as one types, a message cut short, the gray cell and the
  reconnect are uWinKey's, for both keyers, and there is no second copy of them.

  The box is not a WinKeyer and no program of its maker has to run. Its protocol is
  docs/protocol/SO2R_Box_notes; what it answered on NY4I's bench on 2026-12-25 is in
  .claude/agents/cw-keying.md.

  WHAT THE BOX HAS NOT, AND IS TOLD NOTHING OF: a sidetone, a dit/dah ratio, a
  switchpoint, a first extension, bug mode. The keyer editor greys the settings.

  THE TEXT WAITS HERE. The box holds one character ahead; the next is given to it when
  it says that it has started one. A speed change or a PTT inside the text waits its
  turn with it.

  THREADS: written to by uWinKey's threads and the main one, told things by the box's
  reading thread. FLock guards everything; FHeard tells ReadBytes that there is an
  answer. The lock is never held while uYCCCSO2R opens or closes. *)

interface

uses
   SysUtils,
   SyncObjs,
   LCLType,         (* DWORD, as OpenRaw declares it off Windows *)
   uSerialPort;

type
   TYCCCKeyerPort = class(TSerialPort)
   private
      FLock:  SyncObjs.TCriticalSection;
      FHeard: SyncObjs.TEvent;
      FOut:   TBytes;          (* answers not yet read *)

      FOpen:  Boolean;

      (* The command being read. *)
      FAdmin:    Boolean;
      FCommand:  integer;      (* -1: none *)
      FNeeded:   integer;
      FArgs:     TBytes;

      (* The text, and what waits its turn in it: a character, or $100 + a buffered
        speed, or $200 + PTT. *)
      FText:     array of Word;
      FTextHead: integer;
      FBoxFree:  Boolean;      (* the box takes a character *)
      FInBox:    integer;      (* characters it has and has not ended *)
      FLastSent: Byte;
      FBusy:     Boolean;
      FTuning:   Boolean;

      FEcho:         Boolean;
      FPotRules:     Boolean;  (* the pot sets the speed *)
      FSpeed:        integer;
      FPotSpeed:     integer;
      FPotMinimum:   integer;
      FSwitches:     Byte;
      FKeyerPTT:     Boolean;

      (* What the box said of its settings as it was opened, by command. *)
      FAsked:        array[Byte] of Boolean;
      FSaid:         array[Byte] of Byte;

      procedure FeedByte(const aByte: Byte);
      procedure RunCommand;
      procedure RunAdminCommand;
      procedure LoadSettings;
      procedure ApplyMode(const aMode: Byte);
      procedure ApplyWeight(const aPercent: Byte);
      procedure ApplySpeed(const aSpeed: integer);
      procedure ApplyPotRange(const aMinimum, aRange: Byte);
      procedure ApplyPins(const aPins: Byte);
      procedure SetIfDifferent(const aCommand, aValue: Byte);
      procedure Wait(const aItem: Word);
      procedure SendWaiting;
      procedure ForgetText;
      procedure EndIfDone;
      procedure CutShort;
      procedure Say(const aByte: Byte);
      procedure SayPot;
      function  TransmitSwitchRefuses(out aRadio: integer): Boolean;
      function  WaitUntilAnswered(const aCommand: Byte): Boolean;
   protected
      function GetIsOpen: Boolean; override;
      (* THE BOX, for a test to stand in for. *)
      function  OpenTheBox(out aReason: string): Boolean; virtual;
      procedure CloseTheBox; virtual;
      procedure Tell(const aCommand, aValue: Byte); virtual;
      procedure TransmitOn(const aRadio: integer); virtual;
      function  TransmitsOn: integer; virtual;
      procedure PTT(const aOn: Boolean); virtual;
      procedure Refused(const aSwitchedTo: integer); virtual;
      (* What the box says, on its reading thread. *)
      procedure Heard(aCommand, aValue: Byte);
   public
      constructor Create(const aPortName: string);
      destructor Destroy; override;
      (* The line settings are accepted and mean nothing here. *)
      procedure OpenRaw(
         ABaudRate: DWORD;
         ADataBits: Byte;
         AStopBits: Byte;
         AParity: Byte;
         ARts: Boolean = False;
         ADtr: Boolean = False
      ); override;
      procedure Close; override;
      procedure SetDTR(aOn: Boolean); override;
      procedure SetRTS(aOn: Boolean); override;
      procedure WriteBytes(const Data: TBytes); override;
      function ReadBytes(MaxLen: Integer): TBytes; override;
      function DriverState: string; override;
      function IsPresent: Boolean; override;
   end;

const
   (* What it answers to HOST OPEN. A WinKeyer 2: from version 30 on uWinKey reads a
     sidetone out of the keyer's memory, and the box has neither. Never shown. *)
   YCCC_KEYER_VERSION = 23;

implementation

uses
   uYCCCSO2R,
   uAppStrings,     (* SYCCCTransmitSwitch *)
   utils_text,      (* UnicodeFormat *)
   Log4D,
   LogWind;         (* QuickDisplay *)

const
   ANSWER_LIMIT_MS = 1000;

   (* WinKeyer's status bytes, as a real one sent them (WK1 mode). *)
   WK_IDLE        = $C0;
   WK_BUSY        = $C4;
   WK_INTERRUPTED = $C6;
   WK_POT         = $80;
   WK_POT_MASK    = $3F;

   WK_MODE_CT_SPACING  = $01;
   WK_MODE_AUTOSPACE   = $02;
   WK_MODE_ECHO        = $04;
   WK_MODE_SWAP        = $08;
   WK_PIN_PTT          = $01;
   WK_PIN_KEY_PORT_2   = $08;

   (* The box's keyer configuration, $12. *)
   BOX_TYPE_MASK       = $07;
   BOX_TYPE_ULTIMATIC  = $01;
   BOX_REVERSE         = $08;
   BOX_SEVEN_DIT_SPACE = $10;
   BOX_TIMING_A        = $20;
   BOX_PTT_WITH_CW     = $80;

   (* $16. *)
   BOX_TUNE_OFF = $01;
   BOX_TUNE_ON  = $02;
   BOX_POT_OFF  = $04;
   BOX_POT_ON   = $08;

   WAITING_SPEED = $100;
   WAITING_PTT   = $200;

   NO_COMMAND = -1;

   (* HOW MANY BYTES FOLLOW EACH COMMAND, 00 to 1F and after 00: K1EL's list. Every one
     is counted, also those that do nothing here, or what follows would be read as
     text. *)
   ARGUMENTS: array[$00..$1F] of Byte =
      (1, 1, 1, 1, 2, 3, 1, 0, 0, 1, 0, 1, 1, 1, 1, 15,
       1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 2, 1, 1, 0, 0);

var
   logger: TLogLogger;

constructor TYCCCKeyerPort.Create(const aPortName: string);
begin
   inherited Create(aPortName);
   FLock := SyncObjs.TCriticalSection.Create;
   FHeard := SyncObjs.TEvent.Create(nil, True, False, '');
   FCommand := NO_COMMAND;
   FPotMinimum := 10;
end;

destructor TYCCCKeyerPort.Destroy;
begin
   Close;
   inherited Destroy;      (* calls Close again: nothing is open by then *)
   FreeAndNil(FHeard);
   FreeAndNil(FLock);
end;

{ ---- the box ------------------------------------------------------------- }

function TYCCCKeyerPort.OpenTheBox(out aReason: string): Boolean;
begin
   YCCCReportTo(Heard);
   Result := YCCCOpenForKeyer(aReason);
   if not Result then
      begin
      YCCCReportTo(nil);
      end;
end;

procedure TYCCCKeyerPort.CloseTheBox;
begin
   YCCCCloseForKeyer;
end;

procedure TYCCCKeyerPort.Tell(const aCommand, aValue: Byte);
begin
   YCCCSendCmd(aCommand, aValue);
end;

procedure TYCCCKeyerPort.TransmitOn(const aRadio: integer);
begin
   YCCCSetTransmitRadio(aRadio);
end;

function TYCCCKeyerPort.TransmitsOn: integer;
begin
   Result := YCCCTxRadio;
end;

procedure TYCCCKeyerPort.PTT(const aOn: Boolean);
begin
   YCCCSetPTT(aOn);
end;

procedure TYCCCKeyerPort.Refused(const aSwitchedTo: integer);
begin
   logger.Warn('[YCCC keyer] CW not sent: the TX switch on the box selects radio %d', [aSwitchedTo]);
   QuickDisplay(UnicodeFormat(SYCCCTransmitSwitch, [aSwitchedTo]));
end;

{ ---- open and close ------------------------------------------------------ }

function TYCCCKeyerPort.GetIsOpen: Boolean;
begin
   Result := FOpen;
end;

function TYCCCKeyerPort.WaitUntilAnswered(const aCommand: Byte): Boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   while (not FAsked[aCommand]) and (GetTickCount64 - started < ANSWER_LIMIT_MS) do
      begin
      Sleep(5);
      end;
   Result := FAsked[aCommand];
end;

procedure TYCCCKeyerPort.OpenRaw(ABaudRate: DWORD; ADataBits: Byte; AStopBits: Byte;
                                 AParity: Byte; ARts: Boolean; ADtr: Boolean);
const
   (* The last one asked is the one waited for. *)
   ASK: array[0..7] of Byte = (YCCC_KEYER_CONFIG, YCCC_KEYER_CONFIG2, YCCC_KEYER_WEIGHT,
                               YCCC_POT_SPEED, YCCC_POT_MINIMUM, YCCC_POT_MAXIMUM,
                               YCCC_SWITCHES, YCCC_KEYER_STATUS);
var
   reason: string;
   one: Byte;
begin
   if FOpen then
      begin
      Exit;
      end;
   FLock.Enter;
   try
      for one := Low(FAsked) to High(FAsked) do
         begin
         FAsked[one] := False;
         end;
      FOut := nil;
      FHeard.ResetEvent;
      FCommand := NO_COMMAND;
      FNeeded := 0;
      FArgs := nil;
      FAdmin := False;
      ForgetText;
      FBusy := False;
      FTuning := False;
      FKeyerPTT := False;
      FPotRules := False;
      FEcho := True;
      FSpeed := 0;
   finally
      FLock.Leave;
   end;

   if not OpenTheBox(reason) then
      begin
      raise ESerialError.Create(AnsiString(reason));
      end;
   for one in ASK do
      begin
      Tell(YCCC_QUERY, one);
      end;
   if not WaitUntilAnswered(YCCC_KEYER_STATUS) then
      begin
      CloseTheBox;
      raise ESerialError.Create('the YCCC SO2R box does not answer');
      end;
   (* The box only reports its pot; TR4W sets the speed, as with a WinKeyer. *)
   Tell(YCCC_KEYER_CONTROL, BOX_POT_OFF);
   FOpen := True;
end;

(* THE BOX IS LEFT TO ITSELF AGAIN: it may be used with no computer. *)
procedure TYCCCKeyerPort.Close;
begin
   if not FOpen then
      begin
      Exit;
      end;
   FLock.Enter;
   try
      if FBusy or FTuning then
         begin
         Tell(YCCC_KEYER_ABORT, 0);
         end;
      ForgetText;
      FBusy := False;
      FTuning := False;
      Tell(YCCC_POT_MINIMUM, FSaid[YCCC_POT_MINIMUM]);
      Tell(YCCC_POT_MAXIMUM, FSaid[YCCC_POT_MAXIMUM]);
      Tell(YCCC_KEYER_CONTROL, BOX_POT_ON);
      FOpen := False;
   finally
      FLock.Leave;
   end;
   CloseTheBox;
end;

procedure TYCCCKeyerPort.SetDTR(aOn: Boolean);
begin
   (* The box has no lines. *)
end;

procedure TYCCCKeyerPort.SetRTS(aOn: Boolean);
begin
   (* As SetDTR. *)
end;

function TYCCCKeyerPort.IsPresent: Boolean;
begin
   Result := FOpen and (not YCCCBoxIsGone);
end;

function TYCCCKeyerPort.DriverState: string;
begin
   if IsPresent then
      begin
      Result := UnicodeFormat('YCCC SO2R box connected, %d character(s) waiting',
                              [Length(FText) - FTextHead]);
      end
   else
      begin
      Result := 'YCCC SO2R box not connected';
      end;
end;

{ ---- answers, as a WinKeyer gives them ------------------------------------ }

procedure TYCCCKeyerPort.Say(const aByte: Byte);
begin
   SetLength(FOut, Length(FOut) + 1);
   FOut[High(FOut)] := aByte;
   FHeard.SetEvent;
end;

(* Six bits, counted from the minimum TR4W gave. *)
procedure TYCCCKeyerPort.SayPot;
var
   step: integer;
begin
   step := FPotSpeed - FPotMinimum;
   if step < 0 then
      begin
      step := 0;
      end;
   if step > WK_POT_MASK then
      begin
      step := WK_POT_MASK;
      end;
   Say(Byte(WK_POT or step));
end;

function TYCCCKeyerPort.ReadBytes(MaxLen: Integer): TBytes;
var
   count: integer;
begin
   Result := nil;
   if not FOpen then
      begin
      raise ESerialError.Create('Serial port not open');
      end;
   if (MaxLen <= 0) or (FHeard.WaitFor(ReadTimeoutMs) <> wrSignaled) then
      begin
      Exit;
      end;
   FLock.Enter;
   try
      count := Length(FOut);
      if count > MaxLen then
         begin
         count := MaxLen;
         end;
      Result := Copy(FOut, 0, count);
      FOut := Copy(FOut, count, MaxInt);
      if Length(FOut) = 0 then
         begin
         FHeard.ResetEvent;
         end;
   finally
      FLock.Leave;
   end;
end;

{ ---- the text -------------------------------------------------------------- }

procedure TYCCCKeyerPort.ForgetText;
begin
   FText := nil;
   FTextHead := 0;
   FInBox := 0;
   FBoxFree := True;
end;

procedure TYCCCKeyerPort.Wait(const aItem: Word);
begin
   if FTextHead = Length(FText) then
      begin
      FText := nil;
      FTextHead := 0;
      end;
   SetLength(FText, Length(FText) + 1);
   FText[High(FText)] := aItem;
end;

(* THE BOX SENDS NOTHING WHILE ITS TX SWITCH NAMES THE OTHER RADIO. *)
function TYCCCKeyerPort.TransmitSwitchRefuses(out aRadio: integer): Boolean;
begin
   aRadio := FSwitches and $03;      (* 1, 2, or 0: auto *)
   Result := (aRadio in [1, 2]) and (aRadio <> TransmitsOn);
end;

procedure TYCCCKeyerPort.SendWaiting;
var
   item: Word;
   delta, forced: integer;
begin
   while FBoxFree and (FTextHead < Length(FText)) do
      begin
      item := FText[FTextHead];
      Inc(FTextHead);
      if item >= WAITING_PTT then
         begin
         PTT(item <> WAITING_PTT);
         end
      else if item >= WAITING_SPEED then
         begin
         (* Told as a difference, which the box applies after what it already has. *)
         delta := (item - WAITING_SPEED) - FSpeed;
         Tell(YCCC_KEYER_DELTA, Byte(delta and $FF));
         end
      else
         begin
         if (not FBusy) and TransmitSwitchRefuses(forced) then
            begin
            ForgetText;
            Say(WK_BUSY);      (* so that nothing waits for an end that never comes *)
            Say(WK_IDLE);
            Refused(forced);
            Exit;
            end;
         if not FBusy then
            begin
            FBusy := True;
            Say(WK_BUSY);
            end;
         FBoxFree := False;
         FLastSent := Byte(item);
         Inc(FInBox);
         Tell(YCCC_KEYER_CHAR, FLastSent);
         end;
      end;
end;

procedure TYCCCKeyerPort.EndIfDone;
begin
   if FBusy and (not FTuning) and (FInBox = 0) and (FTextHead = Length(FText)) then
      begin
      FBusy := False;
      Say(WK_IDLE);
      end;
end;

(* The box stopped by itself: the paddle, or its TX switch. *)
procedure TYCCCKeyerPort.CutShort;
begin
   ForgetText;
   if FBusy then
      begin
      FBusy := False;
      Say(WK_INTERRUPTED);
      Say(WK_IDLE);
      end;
end;

{ ---- what the box says ------------------------------------------------------ }

procedure TYCCCKeyerPort.Heard(aCommand, aValue: Byte);
const
   STATUS_SUCCESS   = 0;
   STATUS_BAD_VALUE = 1;
   STATUS_BUSY      = 2;
   EVENT_END_CHAR   = 1;
   EVENT_IDLE       = 2;
   EVENT_PADDLE     = 4;
   ABORT_BY_OTHERS  = $06;      (* the paddle, or another transmitter *)
begin
   FLock.Enter;
   try
      if not FAsked[aCommand] then
         begin
         FSaid[aCommand] := aValue;      (* the first answer: what it was before TR4W *)
         end;
      FAsked[aCommand] := True;

      case aCommand of
         YCCC_SWITCHES:
            begin
            FSwitches := aValue;
            end;
         YCCC_POT_SPEED:
            begin
            FPotSpeed := aValue;
            if FOpen then
               begin
               if FPotRules then
                  begin
                  ApplySpeed(aValue);
                  end;
               SayPot;
               end;
            end;
         YCCC_KEYER_CHAR:
            begin
            if (aValue = STATUS_BAD_VALUE) and (FInBox > 0) then
               begin
               (* No such character: the next one. *)
               Dec(FInBox);
               FBoxFree := True;
               SendWaiting;
               EndIfDone;
               end
            else if (aValue = STATUS_BUSY) and (FInBox > 0) then
               begin
               (* Not taken: again when it starts the one it has. *)
               Dec(FInBox);
               if FTextHead > 0 then
                  begin
                  Dec(FTextHead);
                  FText[FTextHead] := FLastSent;
                  end;
               end;
            end;
         YCCC_KEYER_OVERWRITE:
            begin
            if (aValue = STATUS_SUCCESS) and (FInBox > 0) then
               begin
               (* The character it had not started is taken back. *)
               Dec(FInBox);
               FBoxFree := True;
               SendWaiting;
               EndIfDone;
               end;
            end;
         YCCC_SENDING_CHAR:
            begin
            if FBusy then
               begin
               if FEcho then
                  begin
                  Say(aValue and $7F);
                  end;
               FBoxFree := True;
               SendWaiting;
               end;
            end;
         YCCC_KEYER_EVENT:
            begin
            case aValue of
               EVENT_END_CHAR:
                  begin
                  if FInBox > 0 then
                     begin
                     Dec(FInBox);
                     end;
                  end;
               EVENT_IDLE:
                  begin
                  EndIfDone;
                  end;
               EVENT_PADDLE:
                  begin
                  (* Stopped as Escape stops it: NY4I found the paddle slower than that
                    (2026-12-25). The box took it in 2 ms and the paddle went on; whether
                    it is heard sooner waits for a radio (BENCH_QUEUE). *)
                  if FBusy then
                     begin
                     Tell(YCCC_KEYER_ABORT, 0);
                     end;
                  CutShort;
                  end;
            end;
            end;
         YCCC_KEYER_ABORT:
            begin
            if (aValue and ABORT_BY_OTHERS) <> 0 then
               begin
               CutShort;
               end;
            end;
         YCCC_KEYER_CONTROL:
            begin
            (* It ends a tune after 30 seconds, or at the paddle. *)
            if FTuning and ((aValue and BOX_TUNE_OFF) <> 0) then
               begin
               FTuning := False;
               FBusy := False;
               Say(WK_IDLE);
               end;
            end;
      end;
   finally
      FLock.Leave;
   end;
end;

{ ---- the settings ----------------------------------------------------------- }

(* THE BOX KEEPS $12 AND $54 WHEN IT IS TURNED OFF, in a memory that wears: written
  only when they say something else. *)
procedure TYCCCKeyerPort.SetIfDifferent(const aCommand, aValue: Byte);
begin
   if FSaid[aCommand] = aValue then
      begin
      Exit;
      end;
   logger.Info('[YCCC keyer] setting $%s of the box from $%s to $%s',
               [IntToHex(aCommand, 2), IntToHex(FSaid[aCommand], 2), IntToHex(aValue, 2)]);
   FSaid[aCommand] := aValue;
   Tell(aCommand, aValue);
end;

procedure TYCCCKeyerPort.ApplyMode(const aMode: Byte);
var
   config: Byte;
begin
   FEcho := (aMode and WK_MODE_ECHO) <> 0;
   config := FSaid[YCCC_KEYER_CONFIG] and
             (not (BOX_TYPE_MASK or BOX_REVERSE or BOX_SEVEN_DIT_SPACE or BOX_TIMING_A));
   case (aMode shr 4) and $03 of
      1:
         begin
         config := config or BOX_TIMING_A;            (* iambic A *)
         end;
      2:
         begin
         config := config or BOX_TYPE_ULTIMATIC;
         end;
      3:
         begin
         logger.Warn('[YCCC keyer] the box has no bug mode: iambic B is used');
         end;
   end;
   if (aMode and WK_MODE_SWAP) <> 0 then
      begin
      config := config or BOX_REVERSE;
      end;
   if (aMode and WK_MODE_CT_SPACING) = 0 then
      begin
      config := config or BOX_SEVEN_DIT_SPACE;
      end;
   SetIfDifferent(YCCC_KEYER_CONFIG, config);
   SetIfDifferent(YCCC_KEYER_CONFIG2, Ord((aMode and WK_MODE_AUTOSPACE) <> 0));
end;

(* A WinKeyer's 50 percent is the box's 128. *)
procedure TYCCCKeyerPort.ApplyWeight(const aPercent: Byte);
var
   weight: integer;
begin
   weight := aPercent * 256 div 100;
   if weight > 255 then
      begin
      weight := 255;
      end;
   SetIfDifferent(YCCC_KEYER_WEIGHT, Byte(weight));
end;

procedure TYCCCKeyerPort.ApplySpeed(const aSpeed: integer);
begin
   FSpeed := aSpeed;
   if FSpeed < 2 then
      begin
      FSpeed := 2;
      end;
   if FSpeed > 99 then
      begin
      FSpeed := 99;
      end;
   Tell(YCCC_KEYER_SPEED, Byte(FSpeed));
   Tell(YCCC_KEYER_DELTA, 0);
end;

procedure TYCCCKeyerPort.ApplyPotRange(const aMinimum, aRange: Byte);
var
   most: integer;
begin
   FPotMinimum := aMinimum;
   most := aMinimum + aRange;
   if most > 99 then
      begin
      most := 99;
      end;
   Tell(YCCC_POT_MINIMUM, aMinimum);
   Tell(YCCC_POT_MAXIMUM, Byte(most));
   Tell(YCCC_QUERY, YCCC_POT_SPEED);      (* where the knob is in the new range *)
end;

(* WHICH RADIO, AND PTT WITH THE CW. The PTT bit is switched on and never off: TR4W
  clears it for phone, where no CW is sent, and the box keeps it in the memory that
  wears. *)
procedure TYCCCKeyerPort.ApplyPins(const aPins: Byte);
begin
   if (aPins and WK_PIN_KEY_PORT_2) <> 0 then
      begin
      TransmitOn(2);
      end
   else
      begin
      TransmitOn(1);
      end;
   if ((aPins and WK_PIN_PTT) <> 0) and (not FKeyerPTT) then
      begin
      FKeyerPTT := True;
      SetIfDifferent(YCCC_KEYER_CONFIG, FSaid[YCCC_KEYER_CONFIG] or BOX_PTT_WITH_CW);
      end;
end;

function TensOfMs(const aValue: Byte): Byte;
begin
   Result := 255;
   if aValue < 26 then
      begin
      Result := Byte(aValue * 10);
      end;
end;

(* LOAD DEFAULTS: uWinKey.wkValueListBytes, without its command byte. *)
procedure TYCCCKeyerPort.LoadSettings;
var
   compensation: Byte;
begin
   ApplyMode(FArgs[0]);
   ApplyWeight(FArgs[3]);
   Tell(YCCC_PTT_BEFORE, TensOfMs(FArgs[4]));
   Tell(YCCC_PTT_AFTER, TensOfMs(FArgs[5]));
   ApplyPotRange(FArgs[6], FArgs[7]);
   compensation := FArgs[9];
   if compensation > 63 then
      begin
      compensation := 63;
      end;
   Tell(YCCC_COMPENSATION_1, compensation);
   Tell(YCCC_COMPENSATION_2, compensation);
   FPotRules := FArgs[1] = 0;
   if FPotRules then
      begin
      ApplySpeed(FPotSpeed);
      end
   else
      begin
      ApplySpeed(FArgs[1]);
      end;
   ApplyPins(FArgs[13]);
end;

{ ---- the commands uWinKey writes ---------------------------------------------- }

procedure TYCCCKeyerPort.RunAdminCommand;
begin
   case FCommand of
      $02:
         begin
         Say(YCCC_KEYER_VERSION);      (* host open *)
         end;
      $04:
         begin
         Say(FArgs[0]);                (* echo test *)
         end;
   end;
end;

procedure TYCCCKeyerPort.RunCommand;
begin
   case FCommand of
      $02:
         begin
         FPotRules := FArgs[0] = 0;
         if FPotRules then
            begin
            ApplySpeed(FPotSpeed);
            end
         else
            begin
            ApplySpeed(FArgs[0]);
            end;
         end;
      $03:
         begin
         ApplyWeight(FArgs[0]);
         end;
      $04:
         begin
         Tell(YCCC_PTT_BEFORE, TensOfMs(FArgs[0]));
         Tell(YCCC_PTT_AFTER, TensOfMs(FArgs[1]));
         end;
      $05:
         begin
         ApplyPotRange(FArgs[0], FArgs[1]);
         end;
      $07:
         begin
         SayPot;
         end;
      $08:
         begin
         if FTextHead < Length(FText) then
            begin
            SetLength(FText, Length(FText) - 1);
            end
         else if not FBoxFree then
            begin
            (* The box has it and has not started it; too late is no harm. *)
            Tell(YCCC_KEYER_OVERWRITE, 0);
            end;
         end;
      $09:
         begin
         ApplyPins(FArgs[0]);
         end;
      $0A:
         begin
         if FBusy then
            begin
            Tell(YCCC_KEYER_ABORT, 0);
            ForgetText;
            FBusy := False;
            FTuning := False;
            Say(WK_IDLE);
            end;
         end;
      $0B:
         begin
         FTuning := FArgs[0] <> 0;
         FBusy := FTuning;
         if FTuning then
            begin
            Tell(YCCC_KEYER_CONTROL, BOX_TUNE_ON or BOX_POT_OFF);
            Say(WK_BUSY);
            end
         else
            begin
            Tell(YCCC_KEYER_CONTROL, BOX_TUNE_OFF or BOX_POT_OFF);
            Say(WK_IDLE);
            end;
         end;
      $0E:
         begin
         ApplyMode(FArgs[0]);
         end;
      $0F:
         begin
         LoadSettings;
         end;
      $15:
         begin
         if FBusy then
            begin
            Say(WK_BUSY);
            end
         else
            begin
            Say(WK_IDLE);
            end;
         end;
      $18:
         begin
         Wait(WAITING_PTT + Ord(FArgs[0] <> 0));
         end;
      $1C:
         begin
         Wait(WAITING_SPEED + FArgs[0]);
         end;
   end;
end;

procedure TYCCCKeyerPort.FeedByte(const aByte: Byte);
begin
   if FCommand = NO_COMMAND then
      begin
      if FAdmin then
         begin
         FCommand := aByte;
         FNeeded := Ord(aByte in [$00, $04]);      (* calibrate, echo test *)
         end
      else if aByte = $00 then
         begin
         FAdmin := True;
         Exit;
         end
      else if aByte > High(ARGUMENTS) then
         begin
         if aByte = Ord('|') then
            begin
            Exit;      (* half a space: the box has nothing so short *)
            end;
         Wait(aByte);
         Exit;
         end
      else
         begin
         FCommand := aByte;
         FNeeded := ARGUMENTS[aByte];
         end;
      FArgs := nil;
      end
   else
      begin
      SetLength(FArgs, Length(FArgs) + 1);
      FArgs[High(FArgs)] := aByte;
      end;

   if Length(FArgs) < FNeeded then
      begin
      Exit;
      end;
   if FAdmin then
      begin
      RunAdminCommand;
      end
   else
      begin
      RunCommand;
      end;
   FCommand := NO_COMMAND;
   FAdmin := False;
end;

procedure TYCCCKeyerPort.WriteBytes(const Data: TBytes);
var
   one: Byte;
begin
   if not IsPresent then
      begin
      raise ESerialError.Create('The YCCC SO2R box is not connected');
      end;
   FLock.Enter;
   try
      for one in Data do
         begin
         FeedByte(one);
         end;
      SendWaiting;
   finally
      FLock.Leave;
   end;
end;

initialization
   logger := TLogLogger.GetLogger('uYCCCKeyerPort');

end.
