unit uTestSerialUnplug;
{$I ..\..\src\tr4w.inc}

(*
  A PORT THAT IS UNPLUGGED DOES NOT HOLD ITS READER (issue 565).

  LINUX ONLY: a pseudo-terminal stands for the port. Closing its far end does to a read what
  pulling a USB adapter does: always ready, and nothing there. The read never returned, so
  TR4W never asked whether the WinKeyer was still connected.
*)

interface

uses
   SysUtils, uTR4WTestFramework;

type
   TSerialUnplugTests = class(TTestCase)
   protected
      {$IFDEF LINUX}
      procedure Test_AReadReturnsAfterTheFarEndIsGone;
      {$ENDIF}
   public
      procedure RunAllTests; override;
   end;

implementation

{$IFDEF LINUX}
uses
   BaseUnix, uSerialPort;

procedure TSerialUnplugTests.Test_AReadReturnsAfterTheFarEndIsGone;
const
   TIOCSPTLCK = $40045431;   (* unlock the other end *)
   TIOCGPTN   = $80045430;   (* its number under /dev/pts *)
   TIMEOUT_MS = 50;
var
   far, value: cint;
   port: TSerialPort;
   got: TBytes;
   started, took: QWord;
   text: AnsiString;
begin
   BeginTest('a read returns after the adapter is unplugged');
   far := fpOpen('/dev/ptmx', O_RDWR or O_NOCTTY);
   CheckTrue(far >= 0, 'a pseudo-terminal');
   if far < 0 then
      begin
      Exit;
      end;
   value := 0;
   CheckTrue(fpIoctl(far, TIOCSPTLCK, @value) = 0, 'unlocked');
   CheckTrue(fpIoctl(far, TIOCGPTN, @value) = 0, 'numbered');
   port := TSerialPort.Create('/dev/pts/' + IntToStr(value));
   try
      port.OpenRaw(9600, 8, 1, 0, False, False);
      port.ReadTimeoutMs := TIMEOUT_MS;
      text := 'FA00014025000;';
      fpWrite(far, text[1], Length(text));
      got := port.ReadBytes(256);
      CheckEquals(Length(text), Length(got), 'what the far end sent');
      started := GetTickCount64;
      got := port.ReadBytes(256);
      took := GetTickCount64 - started;
      CheckEquals(0, Length(got), 'nothing sent, nothing read');
      CheckTrue(took >= TIMEOUT_MS - 5, 'and it waited');

      fpClose(far);
      started := GetTickCount64;
      got := port.ReadBytes(256);
      took := GetTickCount64 - started;
      CheckEquals(0, Length(got), 'unplugged: nothing');
      CheckTrue((took >= TIMEOUT_MS - 5) and (took < 1000),
                'it waited its time and returned: ' + IntToStr(took) + ' ms');
   finally
      port.Free;
   end;
end;
{$ENDIF}

procedure TSerialUnplugTests.RunAllTests;
begin
   {$IFDEF LINUX}
   Test_AReadReturnsAfterTheFarEndIsGone;
   {$ENDIF}
end;

end.
