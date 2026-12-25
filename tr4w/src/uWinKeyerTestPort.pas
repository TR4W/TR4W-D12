unit uWinKeyerTestPort;
{$I tr4w.inc}

(* A WINKEYER PORT THAT IS A TCP CONNECTION, FOR TESTS ONLY (NY4I, 2026-12-25).

  tools/winkey_peer answers as a WinKeyer 3 does, from recordings of a real one.
  Linux and macOS can give it a pseudo-terminal; Windows has none, and a virtual
  COM pair needs a driver on every test machine. So TR4W can be started with

     --winkeyer-test-port 8088

  and the WinKeyer, and nothing else, then talks to that port on THIS computer.
  Radios, rotators and the CPU keyer never see this class.

  THE COMMAND LINE ONLY: never a setting, so that no operator can leave it on.
  A number that is no port is REFUSED, and the real port is not opened instead:
  a test must not key a transmitter because of a typing error.

  WHAT IT DOES NOT TEST: the serial driver, the list of ports, and a USB adapter
  that is pulled out. Those need the keyer itself (issue 565).

  IT BEHAVES AS AN UNPLUGGED ADAPTER DOES WHEN THE OTHER END CLOSES: the port
  stays open and reads nothing, a write fails, and IsPresent is False. uWinKey's
  reader then closes it and tries again, by the code a real port goes through. *)

interface

uses
   SysUtils,
   LCLType,         (* DWORD, as OpenRaw declares it off Windows *)
   IdTCPClient,
   uSerialPort;

type
   TWinKeyerTestPort = class(TSerialPort)
   private
      FClient:  TIdTCPClient;
      FTcpPort: Word;
      FOpen:    Boolean;
      FGone:    Boolean;   (* the other end closed, or the connection failed *)
   protected
      function GetIsOpen: Boolean; override;
   public
      constructor Create(const aPortName: string; aTcpPort: Word);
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
      property TcpPort: Word read FTcpPort;
   end;

(* THE WINKEYER'S PORT OBJECT, not opened: the serial port, or the test one when
  aArgs asks for it. nil, with aReason, when aArgs asks and names no port. *)
function NewWinKeyerPort(const aPortName: string;
                         const aArgs: array of string;
                         out aReason: string): TSerialPort;

implementation

uses
   IdGlobal,
   uIndyLink,       (* the IOHandler rule *)
   uStartupArgs,
   utils_text;      (* ValChecked, UnicodeFormat *)

const
   TEST_HOST = '127.0.0.1';
   CONNECT_TIMEOUT_MS = 1000;

function NewWinKeyerPort(const aPortName: string;
                         const aArgs: array of string;
                         out aReason: string): TSerialPort;
var
   value: string;
   tcpPort: Word;
   code: integer;
begin
   Result := nil;
   aReason := '';
   if not WinKeyerTestPortOf(aArgs, value) then
      begin
      Result := TSerialPort.Create(aPortName);
      Exit;
      end;

   tcpPort := 0;
   ValChecked(value, tcpPort, code);
   if (code <> 0) or (tcpPort = 0) then
      begin
      aReason := UnicodeFormat('%s needs a port number from 1 to 65535, not "%s"',
                               [SWITCH_WINKEYER_TEST_PORT, value]);
      Exit;
      end;
   Result := TWinKeyerTestPort.Create(aPortName, tcpPort);
end;

{ TWinKeyerTestPort }

constructor TWinKeyerTestPort.Create(const aPortName: string; aTcpPort: Word);
begin
   inherited Create(aPortName);
   FTcpPort := aTcpPort;
   FClient := TIdTCPClient.Create(nil);
   FClient.Host := TEST_HOST;
   FClient.Port := aTcpPort;
   FClient.ConnectTimeout := CONNECT_TIMEOUT_MS;
   FClient.UseNagle := False;
   IndyLinkOwnHandler(FClient, nil);
end;

destructor TWinKeyerTestPort.Destroy;
begin
   Close;
   FreeAndNil(FClient);
   inherited Destroy;      (* calls Close again: nothing is open by then *)
end;

function TWinKeyerTestPort.GetIsOpen: Boolean;
begin
   Result := FOpen;
end;

procedure TWinKeyerTestPort.OpenRaw(ABaudRate: DWORD; ADataBits: Byte; AStopBits: Byte;
                                    AParity: Byte; ARts: Boolean; ADtr: Boolean);
begin
   if FOpen then
      begin
      Exit;
      end;
   try
      FClient.Connect;
   except
      on E: Exception do
         begin
         raise ESerialError.Create(AnsiString(
            UnicodeFormat('no WinKeyer test program answers on port %d: %s',
                          [Integer(FTcpPort), string(E.Message)])));
         end;
   end;
   FGone := False;
   FOpen := True;
end;

procedure TWinKeyerTestPort.Close;
begin
   if not FOpen then
      begin
      Exit;
      end;
   FOpen := False;
   try
      FClient.Disconnect(False);
   except
      on E: Exception do
         begin
         FGone := True;    (* it was closed already, which is what was asked for *)
         end;
   end;
   FClient.IOHandler.InputBuffer.Clear;   (* nothing unread may answer the next open *)
end;

procedure TWinKeyerTestPort.SetDTR(aOn: Boolean);
begin
   (* A TCP connection has no lines. The inherited one would drive no handle. *)
end;

procedure TWinKeyerTestPort.SetRTS(aOn: Boolean);
begin
   (* As SetDTR. *)
end;

procedure TWinKeyerTestPort.WriteBytes(const Data: TBytes);
var
   wire: TIdBytes;
   i: integer;
begin
   if Length(Data) = 0 then
      begin
      Exit;
      end;
   if (not FOpen) or FGone then
      begin
      raise ESerialError.Create('The WinKeyer test program is not connected');
      end;
   wire := nil;
   SetLength(wire, Length(Data));
   for i := 0 to High(Data) do
      begin
      wire[i] := Data[i];
      end;
   FClient.IOHandler.Write(wire);
end;

function TWinKeyerTestPort.ReadBytes(MaxLen: Integer): TBytes;
var
   wire: TIdBytes;
   count, i: integer;
begin
   Result := nil;
   if not FOpen then
      begin
      raise ESerialError.Create('Serial port not open');
      end;
   if FGone then
      begin
      Sleep(ReadTimeoutMs);     (* a missing adapter reads as a quiet line *)
      Exit;
      end;

   try
      if FClient.IOHandler.InputBufferIsEmpty then
         begin
         FClient.IOHandler.CheckForDataOnSource(ReadTimeoutMs);
         end;
      count := FClient.IOHandler.InputBuffer.Size;
      if count = 0 then
         begin
         (* Fields only: no second read of the socket. *)
         FGone := not IndyLinkIsOpen(FClient);
         Exit;
         end;
      if count > MaxLen then
         begin
         count := MaxLen;
         end;
      wire := nil;
      FClient.IOHandler.ReadBytes(wire, count, False);
   except
      on E: Exception do
         begin
         FGone := True;         (* uWinKey logs it: IsPresent is False now *)
         Exit;
         end;
   end;

   SetLength(Result, Length(wire));
   for i := 0 to High(wire) do
      begin
      Result[i] := wire[i];
      end;
end;

function TWinKeyerTestPort.DriverState: string;
begin
   if IsPresent then
      begin
      Result := UnicodeFormat('test program on port %d, connected', [Integer(FTcpPort)]);
      end
   else
      begin
      Result := UnicodeFormat('test program on port %d, not connected', [Integer(FTcpPort)]);
      end;
end;

function TWinKeyerTestPort.IsPresent: Boolean;
begin
   Result := FOpen and (not FGone);
end;

end.
