program bench_winkeyer;

(* DOES A WINKEYER STAY WITH US THROUGH TR4W'S OWN SERIAL TRANSPORT?

  A WinKeyer 3 stopped answering TR4W after its speed pot was turned (NY4I,
  2026-12-24) and never did for a script that sent the same bytes. This sends
  them through uSerialPort.TSerialPort, read and written as uWinKey's reader
  thread does it, with nothing else of TR4W running.

  Usage:  bench_winkeyer COM20

  IT KEYS THE RADIO on the keyer's port 1: put the radio in its transmit test
  mode. Each round sends a message, asks for the pot to be turned, and sends the
  message again. The result is also written to bench_winkeyer.txt beside this. *)

{$I ..\..\src\tr4w.inc}

uses
   SysUtils,
   Classes,
{$IFDEF WINDOWS}
   Windows,   (* Beep *)
{$ENDIF}
   uSerialPort;

const
   MESSAGE_TEXT: AnsiString = 'CQ|POTA NY4I NY4I ';

type
   TRound = record
      Name: string;
      ReadSize: integer;       (* bytes asked for in one read *)
      ReadTimeoutMs: integer;
   end;

const
   ROUNDS: array[1..3] of TRound = (
      (Name: 'as TR4W reads: 16 bytes, 10 ms';  ReadSize: 16; ReadTimeoutMs: 10),
      (Name: 'one byte at a time, 10 ms';       ReadSize: 1;  ReadTimeoutMs: 10),
      (Name: '16 bytes, 100 ms';                ReadSize: 16; ReadTimeoutMs: 100));

var
   gPort: TSerialPort;
   gLines: TStringList;
   gRound: TRound;

procedure Say(const aText: string);
begin
   WriteLn(aText);
   gLines.Add(AnsiString(FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + aText));
end;

procedure Send(const aBytes: array of byte);
var
   bytes: TBytes;
   i: integer;
begin
   SetLength(bytes, Length(aBytes));
   for i := 0 to High(aBytes) do
      begin
      bytes[i] := aBytes[i];
      end;
   gPort.WriteBytes(bytes);
end;

function Hex(const aBytes: TBytes): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aBytes) do
      begin
      Result := Result + IntToHex(aBytes[i], 2) + ' ';
      end;
   if Result = '' then
      begin
      Result := '(nothing)';
      end;
end;

(* Everything heard in aMs, or until the keyer has finished a message. aBusy
  tells whether it reported busy. *)
function Listen(aMs: integer; aUntilDone: boolean; out aBusy: boolean): TBytes;
var
   started: QWord;
   got: TBytes;
   i: integer;
   done: boolean;
begin
   Result := nil;
   aBusy := False;
   done := False;
   started := SysUtils.GetTickCount64;
   while (not done) and (SysUtils.GetTickCount64 - started < QWord(aMs)) do
      begin
      got := gPort.ReadBytes(gRound.ReadSize);
      for i := 0 to High(got) do
         begin
         SetLength(Result, Length(Result) + 1);
         Result[High(Result)] := got[i];
         if (got[i] and $C4) = $C4 then
            begin
            aBusy := True;
            end
         else if aUntilDone and aBusy and ((got[i] and $C4) = $C0) then
            begin
            done := True;
            end;
         end;
      if aUntilDone and (not aBusy) and (SysUtils.GetTickCount64 - started > 3000) then
         begin
         done := True;
         end;
      end;
end;

(* One byte in each write, as wkSendNextByteFromHostBuffer sends it. *)
function SendMessage: boolean;
var
   i: integer;
begin
   for i := 1 to Length(MESSAGE_TEXT) do
      begin
      Send([Ord(MESSAGE_TEXT[i])]);
      end;
   Say('   reply: ' + Hex(Listen(30000, True, Result)));
end;

procedure Signal(aPitch, aMs: integer);
begin
{$IFDEF WINDOWS}
   Windows.Beep(aPitch, aMs);
{$ENDIF}
end;

procedure OpenKeyer(const aPort: string);
var
   got: TBytes;
begin
   gPort := TSerialPort.Create(aPort);
   gPort.OpenRaw(1200, 8, 1, 0, False, True);
   gPort.ReadTimeoutMs := 250;
   Sleep(200);
   Send([$13]);
   Send([$13]);
   Send([$13]);
   Send([$00, $04]);
   Send([$55]);
   got := gPort.ReadBytes(1);
   if (Length(got) <> 1) or (got[0] <> $55) then
      begin
      raise Exception.Create('no answer to the echo test');
      end;
   Send([$00, $02]);
   Say('   keyer version ' + Hex(gPort.ReadBytes(1)));
   gPort.ReadTimeoutMs := gRound.ReadTimeoutMs;
   Send([$00, $0A]);
   Send([$0F, $85, 0, 0, $32, 0, 0, 10, 40, 0, 0, $12, $32, $32, 6, $FF]);
   Send([$07]);
   Send([$01, $01]);
   Send([$09, $07]);
   Send([$0A]);
   Send([$13]);
   Send([$13]);
   Send([$13]);
   Send([$0A]);
end;

function RunRound(const aPort: string): string;
var
   ignored, first, second: boolean;
begin
   gPort := nil;
   try
      try
         OpenKeyer(aPort);
         Listen(700, False, ignored);
         Say('   first message');
         first := SendMessage;
         Say('   TURN THE POT NOW');
         Signal(1200, 250);
         Say('   pot: ' + Hex(Listen(6000, False, ignored)));
         Signal(500, 400);
         Say('   stop turning');
         Listen(1500, False, ignored);
         Say('   second message');
         second := SendMessage;
         if not first then
            begin
            Result := 'SILENT from the start';
            end
         else if second then
            begin
            Result := 'ok';
            end
         else
            begin
            Result := 'SILENT after the pot';
            end;
         if not (first and second) then
            begin
            Say('   port: ' + gPort.DriverState);
            Send([$15]);
            Say('   status asked: ' + Hex(Listen(600, False, ignored)));
            Send([$00, $04, $55]);
            Say('   echo test:    ' + Hex(Listen(600, False, ignored)));
            end;
         Send([$0A, $00, $03]);
         Sleep(100);
      except
         on E: Exception do
            begin
            Result := 'failed: ' + string(E.Message);
            end;
      end;
   finally
      FreeAndNil(gPort);
   end;
end;

var
   i: integer;
   summary: string;
   outcome: string;

begin
   if ParamCount < 1 then
      begin
      WriteLn('Usage: bench_winkeyer <port>   (it keys the radio; close TR4W first)');
      Halt(2);
      end;
   gLines := TStringList.Create;
   try
      WriteLn('It keys radio 1: put the radio in its transmit test mode.');
      WriteLn('HIGH beep: turn the speed pot. LOW beep: stop. Leave it at a medium speed.');
      Write('Press Enter to start ');
      ReadLn;
      summary := '';
      for i := Low(ROUNDS) to High(ROUNDS) do
         begin
         gRound := ROUNDS[i];
         Say('ROUND ' + IntToStr(i) + '  ' + gRound.Name);
         outcome := RunRound(string(ParamStr(1)));
         Say('   ' + outcome);
         summary := summary + IntToStr(i) + '  ' + gRound.Name + ':  ' + outcome + sLineBreak;
         Sleep(800);
         end;
      Say('SUMMARY' + sLineBreak + summary);
      gLines.SaveToFile(ExtractFilePath(ParamStr(0)) + 'bench_winkeyer.txt');
   finally
      gLines.Free;
   end;
end.
