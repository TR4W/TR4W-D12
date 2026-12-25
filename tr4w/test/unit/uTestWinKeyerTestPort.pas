unit uTestWinKeyerTestPort;
{$I ..\..\src\tr4w.inc}

(* THE WINKEYER'S TEST-ONLY TCP PORT (uWinKeyerTestPort), against a server on this
  computer. No serial port is opened. What is pinned: the bytes are exact, a quiet
  line costs one read timeout, the other end's close reads as an unplugged adapter
  and not as a closed port, a second open works, and a bad number opens nothing. *)

interface

uses
   SysUtils, IdTCPServer, IdContext, IdGlobal,
   uTR4WTestFramework, uSerialPort, uWinKeyerTestPort, uWinKeyerPorts, uYCCCKeyerPort;

type
   TWinKeyerTestPortTests = class(TTestCase)
   private
      FServer: TIdTCPServer;
      procedure ServerExecute(aContext: TIdContext);
      function StartServer(aPort: Word): Word;
      procedure StopServer;
   protected
      procedure Test_NoSwitchMakesTheSerialPort;
      procedure Test_ABadNumberMakesNoPort;
      procedure Test_BytesAreExactAndNoMoreThanAsked;
      procedure Test_AQuietLineReadsNothing;
      procedure Test_TheOtherEndClosingReadsAsUnplugged;
      procedure Test_NobodyListeningIsAFailedOpen;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   HANG_UP = $FF;     (* the fixture server closes when it reads this *)

(* Sends every byte back, and hangs up when told. *)
procedure TWinKeyerTestPortTests.ServerExecute(aContext: TIdContext);
var
   got: TIdBytes;
begin
   got := nil;
   aContext.Connection.IOHandler.ReadBytes(got, 1, False);
   if got[0] = HANG_UP then
      begin
      aContext.Connection.Disconnect;
      Exit;
      end;
   aContext.Connection.IOHandler.Write(got);
end;

function TWinKeyerTestPortTests.StartServer(aPort: Word): Word;
begin
   FServer := TIdTCPServer.Create(nil);
   FServer.OnExecute := ServerExecute;
   with FServer.Bindings.Add do
      begin
      IP := '127.0.0.1';
      Port := aPort;          (* 0: any free one *)
      end;
   FServer.Active := True;
   Result := FServer.Bindings[0].Port;
end;

procedure TWinKeyerTestPortTests.StopServer;
begin
   if FServer <> nil then
      begin
      FServer.Active := False;
      FreeAndNil(FServer);
      end;
end;

(* Reads until aCount bytes came or two seconds passed, never more than aMax at once. *)
function ReadUntil(const aPort: TSerialPort; aCount, aMax: integer): string;
var
   part: TBytes;
   i, got: integer;
   started: QWord;
begin
   Result := '';
   got := 0;
   started := GetTickCount64;
   while (got < aCount) and (GetTickCount64 - started < 2000) do
      begin
      part := aPort.ReadBytes(aMax);
      if Length(part) > aMax then
         begin
         Result := 'more than asked for';
         Exit;
         end;
      for i := 0 to High(part) do
         begin
         Result := Result + string(IntToHex(part[i], 2));
         end;
      Inc(got, Length(part));
      end;
end;

procedure TWinKeyerTestPortTests.Test_NoSwitchMakesTheSerialPort;
var
   port: TSerialPort;
   reason: string;
begin
   BeginTest('Test_NoSwitchMakesTheSerialPort');
   port := NewWinKeyerPort('COM250', ['a.db', '--lang', 'es'], reason);
   try
      CheckTrue((port <> nil) and (port.ClassType = TSerialPort), 'the serial port, as ever');
      CheckEquals('COM250', port.PortName, 'on the configured name');
   finally
      port.Free;
   end;
   port := NewWinKeyerPort('COM250', ['a.db', '--winkeyer-test-port', '8088'], reason);
   try
      CheckTrue(port is TWinKeyerTestPort, 'the switch: the test port');
      CheckEquals(8088, TWinKeyerTestPort(port).TcpPort, 'on the number given');
      CheckEquals('COM250', port.PortName, 'under the configured name');
      CheckFalse(port.IsOpen, 'not opened');
   finally
      port.Free;
   end;
   port := NewWinKeyerPort('YCCC SO2R BOX', ['a.db'], reason);
   try
      CheckTrue(port is TYCCCKeyerPort, 'the YCCC box, by its name');
      CheckFalse(port.IsOpen, 'not opened either');
   finally
      port.Free;
   end;
end;

procedure TWinKeyerTestPortTests.Test_ABadNumberMakesNoPort;
const
   BAD: array[0..4] of string = ('', '0', '65536', '-1', 'COM20');
var
   port: TSerialPort;
   reason: string;
   i: integer;
begin
   BeginTest('Test_ABadNumberMakesNoPort');
   for i := Low(BAD) to High(BAD) do
      begin
      port := NewWinKeyerPort('COM250', ['--winkeyer-test-port=' + BAD[i]], reason);
      CheckTrue(port = nil, 'no port, and above all not the real one, for "' + BAD[i] + '"');
      CheckTrue(Pos('--winkeyer-test-port', reason) > 0, 'the reason names the switch: ' + reason);
      port.Free;
      end;
end;

procedure TWinKeyerTestPortTests.Test_BytesAreExactAndNoMoreThanAsked;
var
   port: TWinKeyerTestPort;
begin
   BeginTest('Test_BytesAreExactAndNoMoreThanAsked');
   port := TWinKeyerTestPort.Create('COM250', StartServer(0));
   try
      port.OpenRaw(1200, 8, 1, 0, False, True);
      CheckTrue(port.IsOpen and port.IsPresent, 'open, and there');
      port.WriteBytes(TBytes.Create($00, $04, $55, $80, $C0, $0D, $0A, $1F));
      CheckEquals('00', ReadUntil(port, 1, 1), 'one asked for: one');
      CheckEquals('045580C00D0A1F', ReadUntil(port, 7, 3), 'the rest, unchanged, zero and high bytes too');
      port.WriteBytes(TBytes.Create($41));
      CheckEquals('41', ReadUntil(port, 1, 16), 'before the close');

      port.WriteBytes(TBytes.Create($42));
      Sleep(50);
      port.Close;
      CheckFalse(port.IsOpen or port.IsPresent, 'closed');
      port.OpenRaw(1200, 8, 1, 0, False, True);
      port.WriteBytes(TBytes.Create($43));
      CheckEquals('43', ReadUntil(port, 1, 16), 'opened again: nothing left over from before');
   finally
      port.Free;
      StopServer;
   end;
end;

procedure TWinKeyerTestPortTests.Test_AQuietLineReadsNothing;
var
   port: TWinKeyerTestPort;
   started: QWord;
begin
   BeginTest('Test_AQuietLineReadsNothing');
   port := TWinKeyerTestPort.Create('COM250', StartServer(0));
   try
      port.OpenRaw(1200, 8, 1, 0);
      port.ReadTimeoutMs := 100;
      started := GetTickCount64;
      CheckEquals(0, Length(port.ReadBytes(1)), 'nothing came');
      CheckTrue(GetTickCount64 - started >= 60, 'it waited: a reader must not spin');
      CheckTrue(GetTickCount64 - started < 1500, 'and did not hang');
      CheckTrue(port.IsPresent, 'quiet is not gone');
   finally
      port.Free;
      StopServer;
   end;
end;

procedure TWinKeyerTestPortTests.Test_TheOtherEndClosingReadsAsUnplugged;
var
   port: TWinKeyerTestPort;
   tcpPort: Word;
   started: QWord;
   raised: boolean;
begin
   BeginTest('Test_TheOtherEndClosingReadsAsUnplugged');
   tcpPort := StartServer(0);
   port := TWinKeyerTestPort.Create('COM250', tcpPort);
   try
      port.OpenRaw(1200, 8, 1, 0);
      port.WriteBytes(TBytes.Create(HANG_UP));
      started := GetTickCount64;
      while port.IsPresent and (GetTickCount64 - started < 2000) do
         begin
         port.ReadBytes(16);
         end;
      CheckFalse(port.IsPresent, 'gone');
      CheckTrue(port.IsOpen, 'and still open, as a serial port is until TR4W closes it');

      port.ReadTimeoutMs := 100;
      started := GetTickCount64;
      CheckEquals(0, Length(port.ReadBytes(16)), 'reads nothing');
      CheckTrue(GetTickCount64 - started >= 60, 'and still waits');

      raised := False;
      try
         port.WriteBytes(TBytes.Create($41));
      except
         on E: ESerialError do
            begin
            raised := True;
            end;
      end;
      CheckTrue(raised, 'a write fails');

      port.Close;
      port.OpenRaw(1200, 8, 1, 0);
      port.WriteBytes(TBytes.Create($41));
      CheckEquals('41', ReadUntil(port, 1, 16), 'opened again when the other end is back');
   finally
      port.Free;
      StopServer;
   end;
end;

procedure TWinKeyerTestPortTests.Test_NobodyListeningIsAFailedOpen;
var
   port: TWinKeyerTestPort;
   tcpPort: Word;
   said: string;
begin
   BeginTest('Test_NobodyListeningIsAFailedOpen');
   tcpPort := StartServer(0);
   StopServer;
   port := TWinKeyerTestPort.Create('COM250', tcpPort);
   try
      said := '';
      try
         port.OpenRaw(1200, 8, 1, 0);
      except
         on E: ESerialError do
            begin
            said := string(E.Message);
            end;
      end;
      CheckTrue(Pos('no WinKeyer test program answers', said) > 0, 'said why: ' + said);
      CheckFalse(port.IsOpen or port.IsPresent, 'not open');
   finally
      port.Free;
   end;
end;

procedure TWinKeyerTestPortTests.RunAllTests;
begin
   Test_NoSwitchMakesTheSerialPort;
   Test_ABadNumberMakesNoPort;
   Test_BytesAreExactAndNoMoreThanAsked;
   Test_AQuietLineReadsNothing;
   Test_TheOtherEndClosingReadsAsUnplugged;
   Test_NobodyListeningIsAFailedOpen;
end;

end.
