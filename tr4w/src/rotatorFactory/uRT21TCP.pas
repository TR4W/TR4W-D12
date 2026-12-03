{
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.
 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uRT21TCP;
{$I ..\tr4w.inc}

interface

uses
   Classes, SysUtils, SyncObjs, IdTCPClient;

type
   TRT21ReplyKind = (rt21Heading, rt21FirmwareReply, rt21Status);

   { The caller owns the connection and uses it from one thread. }
   TRT21TCPConnection = class
   private
      FClient: TIdTCPClient;
      function ReadReply(aKind: TRT21ReplyKind; aTimeoutMs: integer): string;
      function QueryReply(const aCommand: RawByteString; aKind: TRT21ReplyKind;
                          aTimeoutMs: integer): string;
   public
      constructor Create(const aHost: string; aPort: word; aConnectMs: integer);
      destructor Destroy; override;
      procedure Connect;
      function QueryHeading(aTimeoutMs: integer): boolean;
      function Identify(aTimeoutMs: integer; out aFirmware: string): boolean;
      procedure WriteFrame(const aFrame: TBytes);
   end;

   { TCP connect and reads run here. A turn is consumed once and never retried
     after a socket failure. The newest queued bearing replaces an older one. }
   TRT21TCPLink = class(TThread)
   private
      FHost: string;
      FPort: word;
      FWake: TEvent;
      FLock: TCriticalSection;
      FPending: TBytes;
      FExpires: QWord;
      procedure TakePending(var aFrame: TBytes; var aExpires: QWord);
   protected
      procedure Execute; override;
   public
      constructor Create(const aHost: string; aPort: word);
      destructor Destroy; override;
      procedure QueueFrame(const aFrame: TBytes);
   end;

implementation

uses
   IdGlobal, IdIOHandler, uIndyLink, uRT21Protocol, Log4D;

const
   RT21_REPLY_LIMIT = 128;
   RT21_LINK_CONNECT_MS = 1000;
   RT21_LINK_REPLY_MS = 700;
   RT21_RECONNECT_QUIET_MS = 2000;
   RT21_MOVE_EXPIRY_MS = 3000;
   RT21_MOVE_GAP_MS = 500;

var
   logger: TLogLogger;

constructor TRT21TCPConnection.Create(const aHost: string; aPort: word; aConnectMs: integer);
begin
   inherited Create;
   FClient := TIdTCPClient.Create(nil);
   FClient.Host := UTF8Encode(aHost);
   FClient.Port := aPort;
   FClient.ConnectTimeout := aConnectMs;
   IndyLinkOwnHandler(FClient, nil);
end;

destructor TRT21TCPConnection.Destroy;
begin
   FClient.Free;
   inherited Destroy;
end;

procedure TRT21TCPConnection.Connect;
begin
   FClient.Connect;
end;

function TRT21TCPConnection.ReadReply(aKind: TRT21ReplyKind; aTimeoutMs: integer): string;
var
   io: TIdIOHandler;
   frame, body: RawByteString;
   used: integer;
   deadline, nowMs: QWord;
   ch: AnsiChar;
begin
   Result := '';
   io := FClient.IOHandler;
   SetLength(frame, RT21_REPLY_LIMIT);
   used := 0;
   deadline := GetTickCount64 + QWord(aTimeoutMs);
   repeat
      nowMs := GetTickCount64;
      if nowMs >= deadline then
         begin
         Exit;
         end;
      if (io.InputBuffer.Size = 0) and
         (not io.CheckForDataOnSource(integer(deadline - nowMs))) then
         begin
         Exit;
         end;
      ch := AnsiChar(io.ReadByte);
      if (ch = ';') or (ch = #13) or (ch = #10) then
         begin
         if (used > 0) and (used <= RT21_REPLY_LIMIT) then
            begin
            body := Copy(frame, 1, used);
            if logger.IsTraceEnabled then
               begin
               logger.Trace('[RT-21] %s:%d RX %s', [FClient.Host, FClient.Port,
                  ToHex(RawToBytes(body[1], used))]);
               end;
            case aKind of
               rt21Heading:
                  begin
                  if RT21IsHeading(body) then
                     begin
                     Result := 'OK';
                     end;
                  end;
               rt21FirmwareReply:
                  begin
                  if ch = ';' then
                     begin
                     Result := RT21Firmware(body);
                     end;
                  end;
               rt21Status:
                  begin
                  if (ch = ';') and RT21IsStatus(body) then
                     begin
                     Result := 'OK';
                     end;
                  end;
               end;
            if Result <> '' then
               begin
               Exit;
               end;
            end;
         used := 0;
         end
      else if used <= RT21_REPLY_LIMIT then
         begin
         Inc(used);
         if used <= RT21_REPLY_LIMIT then
            begin
            frame[used] := ch;
            end;
         end;
   until False;
end;

function TRT21TCPConnection.QueryReply(const aCommand: RawByteString; aKind: TRT21ReplyKind;
                                      aTimeoutMs: integer): string;
begin
   logger.Trace('[RT-21] %s:%d TX %s', [FClient.Host, FClient.Port, aCommand]);
   FClient.IOHandler.Write(AnsiString(aCommand), IndyTextEncoding_ASCII);
   Result := ReadReply(aKind, aTimeoutMs);
   if Result = '' then
      begin
      logger.Trace('[RT-21] %s:%d no matching reply to %s in %d ms',
         [FClient.Host, FClient.Port, aCommand, aTimeoutMs]);
      end;
end;

function TRT21TCPConnection.QueryHeading(aTimeoutMs: integer): boolean;
begin
   Result := QueryReply(RT21_QUERY_HEADING, rt21Heading, aTimeoutMs) <> '';
end;

function TRT21TCPConnection.Identify(aTimeoutMs: integer; out aFirmware: string): boolean;
begin
   aFirmware := '';
   if not QueryHeading(aTimeoutMs) then
      begin
      Exit(False);
      end;
   aFirmware := QueryReply(RT21_QUERY_VERSION, rt21FirmwareReply, aTimeoutMs);
   if aFirmware <> '' then
      begin
      logger.Debug('[RT-21] %s:%d confirmed by firmware reply: %s',
         [FClient.Host, FClient.Port, aFirmware]);
      Exit(True);
      end;

   // Some LAN controllers answer heading and status but do not report a version.
   Result := QueryReply(RT21_QUERY_STATUS, rt21Status, aTimeoutMs) <> '';
   if Result then
      begin
      logger.Debug('[RT-21] %s:%d confirmed by status reply (no RT-21 firmware reply)',
         [FClient.Host, FClient.Port]);
      end;
end;

procedure TRT21TCPConnection.WriteFrame(const aFrame: TBytes);
begin
   if Length(aFrame) <> 0 then
      begin
      FClient.IOHandler.Write(RawToBytes(aFrame[0], Length(aFrame)));
      end;
end;

constructor TRT21TCPLink.Create(const aHost: string; aPort: word);
begin
   inherited Create(True);
   FHost := aHost;
   FPort := aPort;
   FWake := TEvent.Create(nil, False, False, '');
   FLock := TCriticalSection.Create;
   Start;
end;

destructor TRT21TCPLink.Destroy;
begin
   Terminate;
   if FWake <> nil then
      begin
      FWake.SetEvent;
      end;
   inherited Destroy;
   FWake.Free;
   FLock.Free;
end;

procedure TRT21TCPLink.QueueFrame(const aFrame: TBytes);
begin
   FLock.Acquire;
   try
      FPending := Copy(aFrame);
      FExpires := GetTickCount64 + RT21_MOVE_EXPIRY_MS;
   finally
      FLock.Release;
   end;
   FWake.SetEvent;
end;

procedure TRT21TCPLink.TakePending(var aFrame: TBytes; var aExpires: QWord);
begin
   FLock.Acquire;
   try
      if Length(FPending) > 0 then
         begin
         aFrame := FPending;
         aExpires := FExpires;
         FPending := nil;
         end;
   finally
      FLock.Release;
   end;
end;

procedure TRT21TCPLink.Execute;
var
   connection: TRT21TCPConnection;
   frame: TBytes;
   firmware: string;
   expires, quietUntil, nextMove, nowMs: QWord;
begin
   connection := nil;
   frame := nil;
   expires := 0;
   quietUntil := 0;
   nextMove := 0;
   try
      while not Terminated do
         begin
         FWake.WaitFor(INFINITE);
         // Meridian spaces motion commands. A newer turn can replace the
         // pending one during the wait, and closing wakes it immediately.
         nowMs := GetTickCount64;
         while (not Terminated) and (nowMs < nextMove) do
            begin
            FWake.WaitFor(cardinal(nextMove - nowMs));
            nowMs := GetTickCount64;
            end;
         if Terminated then
            begin
            Break;
            end;
         frame := nil;
         TakePending(frame, expires);
         if (Length(frame) = 0) or (GetTickCount64 >= expires) or
            (GetTickCount64 < quietUntil) then
            begin
            Continue;
            end;

         try
            if connection = nil then
               begin
               connection := TRT21TCPConnection.Create(FHost, FPort, RT21_LINK_CONNECT_MS);
               connection.Connect;
               if not connection.Identify(RT21_LINK_REPLY_MS, firmware) then
                  begin
                  raise Exception.Create('Controller did not identify as an RT-21');
                  end;
               end
            else if not connection.QueryHeading(RT21_LINK_REPLY_MS) then
               begin
               raise Exception.Create('No heading reply from the RT-21');
               end;

            // Use any newer turn queued while the controller was being checked.
            TakePending(frame, expires);
            if (not Terminated) and (GetTickCount64 < expires) then
               begin
               connection.WriteFrame(frame);
               nextMove := GetTickCount64 + RT21_MOVE_GAP_MS;
               end;
         except
            on E: Exception do
               begin
               FreeAndNil(connection);
               quietUntil := GetTickCount64 + RT21_RECONNECT_QUIET_MS;
               logger.Warn('[RT-21] %s:%d turn failed: %s', [FHost, FPort, E.Message]);
               end;
         end;
         end;
   finally
      connection.Free;
   end;
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog');

end.
