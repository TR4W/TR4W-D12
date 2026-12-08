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
unit uPstRotatorUdp;
{$I ..\tr4w.inc}

(*
   WHERE PSTROTATOR POINTS, asked over UDP.

   PstRotator's UDP interface (measured 2026-12-06, see the memory note
   pstrotator-heading-readback-protocol): a query <PST>AZ?</PST> sent to its UDP
   port is answered to THAT PORT + 1 with 'AZ:47' and a carriage return.  The
   reply's source address is the PC's own address, not necessarily the one the
   query was sent to, so a reply is never filtered by who sent it.  It does not
   broadcast a position by itself.

   SO THE LINK BINDS PORT + 1 AND LISTENS, which is why this is a thread and not
   a send: a send-only socket never hears the answer.  The thread owns the
   socket from creation to destruction -- the main thread only asks for a
   reading (RequestHeading, a flag) and reads the last one (LatestHeading, a
   lock) -- so no UDP I/O runs on the main thread.

   WHAT IT DOES NOT DO.  It does not turn the antenna (that is
   SendPSTRotorCommand's job, through the QSO dispatcher), and it does not
   parse: the driver's ParseHeadingReply does, so what counts as a reading is
   stated once, in the driver, and tested without a socket.

   Pinned by test/unit/uTestPstRotatorUdp (a fake PstRotator on loopback).
*)

interface

uses
   Classes, SysUtils, SyncObjs;

type
   (* The driver's parser: consumes aBuffer, True when it held a reading.  A
     method of object so the link needs no knowledge of the driver class. *)
   TPstReplyParser = function(var aBuffer: RawByteString;
                              out aHeading: integer): boolean of object;

   TPstRotatorUdpLink = class(TThread)
   private
      FHost: string;
      FSendPort: word;
      FQuery: RawByteString;
      FParse: TPstReplyParser;
      FWake: TEvent;              // ends the retry wait early on a stop
      FLock: TCriticalSection;
      FAsk: boolean;              // guarded by FLock
      FHeading: integer;          // guarded by FLock; -1 = none
      FHeadingTick: QWord;
      procedure StoreHeading(aHeading: integer);
      function TakeAsk: boolean;
   protected
      procedure Execute; override;
   public
      (* aSendPort is PstRotator's port; the link listens on aSendPort + 1. *)
      constructor Create(const aHost: string; aSendPort: word;
                         const aQuery: RawByteString; aParse: TPstReplyParser);
      destructor Destroy; override;
      (* Ask for one reading.  Never blocks; asking again before it is sent adds
        nothing. *)
      procedure RequestHeading;
      (* The last heading and when it arrived (GetTickCount64).  False when none
        has arrived yet. *)
      function LatestHeading(out aHeading: integer; out aTick: QWord): boolean;
   end;

(* Whether this endpoint can be listened on: a host, and a port whose successor
  is a port. *)
function PstRotatorUdpEndpointIsValid(const aHost: string; aSendPort: integer): boolean;

implementation

uses
   IdUDPClient, IdGlobal, Log4D;

const
   PST_LISTEN_SLICE_MS = 150;     // how long one wait for a datagram lasts
   PST_BIND_RETRY_MS = 5000;      // between tries when the port is taken
   (* Indy's ReceiveBuffer reads AT MOST Length(buffer) bytes and a datagram
     longer than that is refused with Socket Error 10040.  A reading is a
     handful of bytes; this is room for any sane reply. *)
   PST_RECEIVE_BYTES = 512;

var
   logger: TLogLogger;

function PstRotatorUdpEndpointIsValid(const aHost: string; aSendPort: integer): boolean;
begin
   Result := (Trim(aHost) <> '') and (aSendPort >= 1) and (aSendPort <= 65534);
end;

constructor TPstRotatorUdpLink.Create(const aHost: string; aSendPort: word;
                                      const aQuery: RawByteString;
                                      aParse: TPstReplyParser);
begin
   inherited Create(True);
   FHost := aHost;
   FSendPort := aSendPort;
   FQuery := aQuery;
   FParse := aParse;
   FWake := TEvent.Create(nil, False, False, '');
   FLock := TCriticalSection.Create;
   FHeading := -1;
   FreeOnTerminate := False;
   Start;
end;

(* STOP AND JOIN FIRST, THEN FREE WHAT THE THREAD USES (the order issue #105
  settled for the Icom send thread).  inherited Destroy terminates and joins;
  the thread frees its own socket before it ends. *)
destructor TPstRotatorUdpLink.Destroy;
begin
   Terminate;
   if FWake <> nil then
      begin
      FWake.SetEvent;
      end;
   inherited Destroy;
   FLock.Free;
   FWake.Free;
end;

procedure TPstRotatorUdpLink.RequestHeading;
begin
   FLock.Acquire;
   try
      FAsk := True;
   finally
      FLock.Release;
   end;
end;

function TPstRotatorUdpLink.TakeAsk: boolean;
begin
   FLock.Acquire;
   try
      Result := FAsk;
      FAsk := False;
   finally
      FLock.Release;
   end;
end;

procedure TPstRotatorUdpLink.StoreHeading(aHeading: integer);
begin
   FLock.Acquire;
   try
      FHeading := aHeading;
      FHeadingTick := GetTickCount64;
   finally
      FLock.Release;
   end;
end;

function TPstRotatorUdpLink.LatestHeading(out aHeading: integer; out aTick: QWord): boolean;
begin
   FLock.Acquire;
   try
      aHeading := FHeading;
      aTick := FHeadingTick;
      Result := FHeading >= 0;
   finally
      FLock.Release;
   end;
end;

procedure TPstRotatorUdpLink.Execute;
var
   client: TIdUDPClient;
   buffer: TIdBytes;
   received, heading, oldLength, i: integer;
   pending: RawByteString;
   reported: boolean;
begin
   reported := False;
   while not Terminated do
      begin
      client := TIdUDPClient.Create(nil);
      try
         try
            client.Host := AnsiString(FHost);   // Indy's Host is an AnsiString here
            client.Port := FSendPort;
            // PstRotator answers to its own port + 1, from wherever it likes.
            client.BoundPort := FSendPort + 1;
            client.ReceiveTimeout := PST_LISTEN_SLICE_MS;
            pending := '';
            logger.Debug('[PstRotatorUdp] socket ready: sending to %s:%d, listening on %d',
                         [FHost, FSendPort, FSendPort + 1]);
            while not Terminated do
               begin
               if TakeAsk then
                  begin
                  client.Send(AnsiString(FQuery));   // an ASCII query, byte for byte
                  end;
               SetLength(buffer, PST_RECEIVE_BYTES);
               received := client.ReceiveBuffer(buffer, PST_LISTEN_SLICE_MS);
               if received > 0 then
                  begin
                  // A datagram is a whole message; the terminator makes sure the
                  // line parser sees it as one even when the sender left it off.
                  // A loop, not Move: Count-LiveMove gates new Move calls.
                  oldLength := Length(pending);
                  SetLength(pending, oldLength + received + 1);
                  for i := 0 to received - 1 do
                     begin
                     pending[oldLength + 1 + i] := AnsiChar(buffer[i]);
                     end;
                  pending[oldLength + received + 1] := #13;
                  if FParse(pending, heading) then
                     begin
                     StoreHeading(heading);
                     end
                  else
                     begin
                     logger.Trace('[PstRotatorUdp] heard %d bytes that are not a heading', [received]);
                     end;
                  end;
               end;
         except
            on E: Exception do
               begin
               (* A port another program holds, or an ICMP port-unreachable that
                 Windows reports as a reset on the next read.  The log hears of it
                 once and the retries stay quiet: PstRotator being closed is an
                 ordinary state. *)
               if not reported then
                  begin
                  logger.Warn('[PstRotatorUdp] %s:%d (listening on %d): %s: %s',
                              [FHost, FSendPort, FSendPort + 1, E.ClassName, E.Message]);
                  reported := True;
                  end;
            end;
         end;
      finally
         client.Free;
      end;
      if not Terminated then
         begin
         FWake.WaitFor(PST_BIND_RETRY_MS);
         end;
      end;
end;

initialization
   logger := TLogLogger.GetLogger('uPstRotatorUdp');

end.
