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

   (* A TURN THE LINK DISCARDED, told to whoever made the link. Called ON THE
     LINK'S OWN THREAD: the receiver marshals, and must hold no pointer to the
     link or its owner, because either may be freed before the main thread
     runs. aHeading and aTurnId are what QueueTurn was given. *)
   TRT21TurnDroppedProc = procedure(aHeading: integer; aTurnId: int64);

   (* One queued turn: the bytes, and what the caller said they were. *)
   TRT21Turn = record
      Frame: TBytes;
      Expires: QWord;
      Heading: integer;
      TurnId: int64;
   end;

   { TCP connect and reads run here. A turn is consumed once and never retried
     after a socket failure. The newest queued bearing replaces an older one. }
   TRT21TCPLink = class(TThread)
   private
      FHost: string;
      FPort: word;
      FWake: TEvent;
      FLock: TCriticalSection;
      FPending: TRT21Turn;
      FOnDropped: TRT21TurnDroppedProc;
      (* Guarded by the unit's gLinkLock, with the hold count. *)
      FOwnsSlot: boolean;
      function ClaimSlot: boolean;
      procedure YieldSlot;
      function TakePending(var aTurn: TRT21Turn): boolean;
      function PendingExpiry(out aExpires: QWord): boolean;
      procedure DropTurn(const aTurn: TRT21Turn; const aReason: string);
   protected
      procedure Execute; override;
   public
      (* aOnDropped is given here, not set later, because the thread starts
        inside the constructor. *)
      constructor Create(const aHost: string; aPort: word;
                         aOnDropped: TRT21TurnDroppedProc = nil);
      destructor Destroy; override;
      (* A turn with no heading to report (-1). The driver's send signature. *)
      procedure QueueFrame(const aFrame: TBytes);
      (* A turn that, if discarded, is reported with this heading and id. *)
      procedure QueueTurn(const aFrame: TBytes; aHeading: integer; aTurnId: int64);
   end;

(* THE RT-21 TAKES ONE TCP CLIENT AT A TIME, so anything else that wants to
  connect (Find) holds the links first. HoldRT21Links asks every live link to
  close its own socket and waits, bounded, until they have; no link connects
  again until the matching ResumeRT21Links. A turn queued during the hold is
  kept and sent on resume if it has not expired; one that expires while the
  hold lasts is dropped AT its expiry, and reported then. Calls nest. Call both from the
  same worker thread, never from a link. Returns True when a link had a
  connection to give up. *)
function HoldRT21Links: boolean;
procedure ResumeRT21Links;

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
   (* Longer than one connect plus the three identity replies. *)
   RT21_RELEASE_WAIT_MS = 4000;

var
   logger: TLogLogger;
   gLinkLock: TCriticalSection;
   gLinks: TList;
   gHolds: integer = 0;

function AnyLinkOwnsSlot: boolean;
var
   i: integer;
begin
   Result := False;
   gLinkLock.Acquire;
   try
      for i := 0 to gLinks.Count - 1 do
         begin
         if TRT21TCPLink(gLinks[i]).FOwnsSlot then
            begin
            Result := True;
            end;
         end;
   finally
      gLinkLock.Release;
   end;
end;

procedure WakeLinks;
var
   i: integer;
begin
   gLinkLock.Acquire;
   try
      for i := 0 to gLinks.Count - 1 do
         begin
         TRT21TCPLink(gLinks[i]).FWake.SetEvent;
         end;
   finally
      gLinkLock.Release;
   end;
end;

function LinksAreHeld: boolean;
begin
   gLinkLock.Acquire;
   try
      Result := gHolds > 0;
   finally
      gLinkLock.Release;
   end;
end;

function HoldRT21Links: boolean;
var
   deadline: QWord;
begin
   gLinkLock.Acquire;
   try
      Inc(gHolds);
   finally
      gLinkLock.Release;
   end;
   Result := AnyLinkOwnsSlot;
   WakeLinks;
   deadline := GetTickCount64 + RT21_RELEASE_WAIT_MS;
   while AnyLinkOwnsSlot and (GetTickCount64 < deadline) do
      begin
      Sleep(10);
      end;
   if AnyLinkOwnsSlot then
      begin
      logger.Warn('[RT-21] a live link did not release its connection in %d ms',
         [RT21_RELEASE_WAIT_MS]);
      end;
end;

procedure ResumeRT21Links;
begin
   gLinkLock.Acquire;
   try
      if gHolds > 0 then
         begin
         Dec(gHolds);
         end;
   finally
      gLinkLock.Release;
   end;
   WakeLinks;
end;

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

constructor TRT21TCPLink.Create(const aHost: string; aPort: word;
                                aOnDropped: TRT21TurnDroppedProc);
begin
   inherited Create(True);
   FHost := aHost;
   FPort := aPort;
   FOnDropped := aOnDropped;
   FWake := TEvent.Create(nil, False, False, '');
   FLock := TCriticalSection.Create;
   gLinkLock.Acquire;
   try
      gLinks.Add(Self);
   finally
      gLinkLock.Release;
   end;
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
   (* The thread has ended. A turn still queued is discarded with the link --
     the rotator was reconfigured or the program is closing -- so it is
     logged, and nobody is told: there is no one left to issue it again to. *)
   if Length(FPending.Frame) > 0 then
      begin
      logger.Info('[RT-21] %s:%d turn to %d degrees discarded: the link was closed',
         [FHost, FPort, FPending.Heading]);
      end;
   (* Off the list before the event goes: WakeLinks signals it. *)
   gLinkLock.Acquire;
   try
      gLinks.Remove(Self);
   finally
      gLinkLock.Release;
   end;
   FWake.Free;
   FLock.Free;
end;

function TRT21TCPLink.ClaimSlot: boolean;
begin
   gLinkLock.Acquire;
   try
      Result := gHolds = 0;
      if Result then
         begin
         FOwnsSlot := True;
         end;
   finally
      gLinkLock.Release;
   end;
end;

procedure TRT21TCPLink.YieldSlot;
begin
   gLinkLock.Acquire;
   try
      FOwnsSlot := False;
   finally
      gLinkLock.Release;
   end;
end;

procedure TRT21TCPLink.QueueFrame(const aFrame: TBytes);
begin
   QueueTurn(aFrame, -1, 0);
end;

procedure TRT21TCPLink.QueueTurn(const aFrame: TBytes; aHeading: integer; aTurnId: int64);
begin
   FLock.Acquire;
   try
      (* A newer turn REPLACES a queued one: the operator wants the beam where
        they last pointed it, so the older bearing was superseded, not lost,
        and nobody is told to issue it again. *)
      if Length(FPending.Frame) > 0 then
         begin
         logger.Debug('[RT-21] %s:%d queued turn to %d degrees replaced by %d',
            [FHost, FPort, FPending.Heading, aHeading]);
         end;
      FPending.Frame := Copy(aFrame);
      FPending.Expires := GetTickCount64 + RT21_MOVE_EXPIRY_MS;
      FPending.Heading := aHeading;
      FPending.TurnId := aTurnId;
      logger.Debug('[RT-21] %s:%d turn to %d degrees queued', [FHost, FPort, aHeading]);
   finally
      FLock.Release;
   end;
   FWake.SetEvent;
end;

(* Moves the queued turn into aTurn. False, and aTurn untouched, when there is
  none. *)
function TRT21TCPLink.TakePending(var aTurn: TRT21Turn): boolean;
begin
   FLock.Acquire;
   try
      Result := Length(FPending.Frame) > 0;
      if Result then
         begin
         aTurn := FPending;
         FPending.Frame := nil;
         end;
   finally
      FLock.Release;
   end;
end;

function TRT21TCPLink.PendingExpiry(out aExpires: QWord): boolean;
begin
   FLock.Acquire;
   try
      Result := Length(FPending.Frame) > 0;
      aExpires := FPending.Expires;
   finally
      FLock.Release;
   end;
end;

(* EVERY DISCARDED TURN COMES THROUGH HERE: one log line, and the owner told.
  The turn is gone -- nothing re-queues it -- so after a reconnect the
  controller is never sent an old bearing. *)
procedure TRT21TCPLink.DropTurn(const aTurn: TRT21Turn; const aReason: string);
begin
   logger.Warn('[RT-21] %s:%d turn to %d degrees was not sent: %s',
      [FHost, FPort, aTurn.Heading, aReason]);
   if Assigned(FOnDropped) then
      begin
      FOnDropped(aTurn.Heading, aTurn.TurnId);
      end;
end;

procedure TRT21TCPLink.Execute;
var
   connection: TRT21TCPConnection;
   turn, newer: TRT21Turn;
   firmware: string;
   quietUntil, nextMove, nowMs, heldExpiry: QWord;
   waitMs: cardinal;
begin
   connection := nil;
   quietUntil := 0;
   nextMove := 0;
   waitMs := INFINITE;
   try
      while not Terminated do
         begin
         FWake.WaitFor(waitMs);
         waitMs := INFINITE;
         // Meridian spaces motion commands. A newer turn can replace the
         // pending one during the wait, and closing wakes it immediately.
         nowMs := GetTickCount64;
         while (not Terminated) and (nowMs < nextMove) and (not LinksAreHeld) do
            begin
            FWake.WaitFor(cardinal(nextMove - nowMs));
            nowMs := GetTickCount64;
            end;
         if Terminated then
            begin
            Break;
            end;
         (* This thread owns the socket, so it is the one that closes it. A
           deliberate release arms no reconnect backoff and leaves the pending
           turn where it is. *)
         if not ClaimSlot then
            begin
            FreeAndNil(connection);
            YieldSlot;
            (* HELD, because a Find is running. A queued turn waits for the
              hold to end, but not past its expiry: it is dropped AT its
              expiry, so the operator hears of it while the Find still runs
              rather than whenever it ends. Until then, wake at that time. *)
            if PendingExpiry(heldExpiry) then
               begin
               nowMs := GetTickCount64;
               if nowMs >= heldExpiry then
                  begin
                  if TakePending(turn) then
                     begin
                     DropTurn(turn, 'it expired while another connection held the controller');
                     end;
                  end
               else
                  begin
                  waitMs := cardinal(heldExpiry - nowMs);
                  end;
               end;
            Continue;
            end;
         if not TakePending(turn) then
            begin
            if connection = nil then
               begin
               YieldSlot;
               end;
            Continue;
            end;
         if (GetTickCount64 >= turn.Expires) or (GetTickCount64 < quietUntil) then
            begin
            if GetTickCount64 >= turn.Expires then
               begin
               DropTurn(turn, 'it expired before the link could send it');
               end
            else
               begin
               DropTurn(turn, 'the link is waiting to reconnect after a failure');
               end;
            if connection = nil then
               begin
               YieldSlot;
               end;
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
            if TakePending(newer) then
               begin
               logger.Debug('[RT-21] %s:%d turn to %d degrees replaced by %d during the check',
                  [FHost, FPort, turn.Heading, newer.Heading]);
               turn := newer;
               end;
            if Terminated then
               begin
               logger.Info('[RT-21] %s:%d turn to %d degrees discarded: the link was closed',
                  [FHost, FPort, turn.Heading]);
               end
            else if GetTickCount64 < turn.Expires then
               begin
               connection.WriteFrame(turn.Frame);
               (* Written to the socket; the controller does not answer it. *)
               logger.Info('[RT-21] %s:%d turn to %d degrees sent: %s',
                  [FHost, FPort, turn.Heading,
                   Trim(StringOf(turn.Frame))]);
               nextMove :=GetTickCount64 + RT21_MOVE_GAP_MS;
               end
            else
               begin
               DropTurn(turn, 'it expired while the controller was being checked');
               end;
         except
            on E: Exception do
               begin
               FreeAndNil(connection);
               YieldSlot;
               quietUntil := GetTickCount64 + RT21_RECONNECT_QUIET_MS;
               (* The turn is consumed: it is never retried after a socket
                 failure, so a reconnect cannot replay it. *)
               DropTurn(turn, 'the connection failed (' + E.Message + ')');
               end;
         end;
         end;
   finally
      connection.Free;
      YieldSlot;
   end;
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog');
   gLinkLock := TCriticalSection.Create;
   gLinks := TList.Create;

finalization
   gLinks.Free;
   gLinkLock.Free;

end.
