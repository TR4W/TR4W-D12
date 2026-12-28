unit uNetClient;

{
  THE MULTI-OP LINK TO TR4WSERVER, OVER INDY.

  One class, one job: hold a TCP connection to TR4WServer and hand the bytes
  that arrive to whoever asked.  It knows the HANDSHAKE, because that is part of
  establishing the link, and nothing else about the protocol -- the packet
  framing and every message arm stay in uNet.

  WHAT THIS REPLACES.  uNet drove a raw Winsock socket and asked Windows to tell
  it about socket events by POSTING A WINDOW MESSAGE:

      WSAAsyncSelect(NetSocket, tr4w_WindowsArray[tw_NETWINDOW_INDEX].WndHandle,
                     WM_SOCK_NET, FD_READ or FD_CLOSE);

  So the network window was not merely a VIEW of the connection -- it WAS the
  socket's event delivery mechanism, and the dialog procedure called recv().
  That is why the window could not become a form while the transport stood.

  WHY INDY RATHER THAN A DIFFERENT WINDOW.  The decision was already taken and
  applied four times in this tree -- network radios, the DX cluster, the
  external loggers and everything HTTP.  The DX cluster is the exact precedent:
  it used to be a raw `TelnetSock` and is now TDXClusterClient, and this class
  is deliberately the same shape so there is one pattern to learn.

  THREADING.  OnData and OnDisconnected fire on the READER THREAD.  Marshal
  before touching anything the UI or the log owns; uNet does.

  BYTES, NOT LINES.  The DX cluster speaks text and reads with ReadLn.  This
  protocol is binary records with CRC32, so the reader hands over whatever has
  arrived and lets uNet's framing decide where messages end.  It deliberately
  does NOT try to deliver whole messages: that is uNetFraming's job and it
  already handles a short tail.
}

{$I tr4w.inc}

interface

uses
   Classes, SysUtils, IdTCPClient, IdGlobal, IdException, IdExceptionCore,
   IdStack,
   IdStackConsts,   { Id_IPPROTO_TCP, Id_TCP_NODELAY }
   uNetSendQueue;

type
   { Raw bytes as they arrived.  Fires on the READER THREAD. }
   { A PLAIN procedure type, not `of object`: uNet handles these with
     unit-level routines and has no object to hang them on. }
   TNetDataEvent = procedure(const aData: TIdBytes);

   { Text for the log; fires on the reader thread when the link drops. }
   TNetErrorEvent = procedure(const aText: string);

   TNetClient = class;

   { Blocking reads live here so no caller's thread ever blocks.  The thread
     owns NOTHING: it reads and raises events, and the client owns the socket. }
   TNetReader = class(TThread)
   private
      FOwner: TNetClient;
   protected
      procedure Execute; override;
   public
      constructor Create(AOwner: TNetClient);
   end;

   TNetClient = class
   private
      FTCP:      TIdTCPClient;
      FReader:   TNetReader;
      FStopping: boolean;
      (* IS THE LINK UP -- ANSWERED HERE, NEVER BY ASKING INDY.

        FTCP.Connected LOOKS like a read-only question and is not. It calls
        TIdIOHandler.Connected, which calls CheckForDisconnect, which calls
        Close and frees the binding. Asking it from the main thread while the
        reader thread is inside a read destroys the handler under the reader:
        an access violation on the reader thread, the link reported lost, and
        five seconds later a reconnect that does it again (NY4I, 2026-09-06).

        Fifteen call sites ask NetIsConnected, one of them a five-second timer,
        so the question must be free of side effects. A boolean written by the
        three places that know -- a completed handshake, the reader's exit,
        Disconnect -- is that. Its word-sized write is atomic; a reader can be
        at most one tick stale, and a send on a link that has just dropped
        raises and is caught, which is what the code already does. *)
      FConnected: boolean;
      FOnData:         TNetDataEvent;
      FOnDisconnected: TNetErrorEvent;
      (* THE ONE WRITER (2026-10-24).  Every outbound packet goes through this
        queue and its thread, never through the caller's: see uNetSendQueue.
        WriteToSocket is the only place after the handshake that touches
        IOHandler.Write. *)
      FSendQueue: TNetSendQueue;
      function GetIsConnected: boolean;
      function WriteToSocket(const aBytes: TBytes): boolean;
      procedure CutStalledLink;
      function GetOnPacketLost: TNetLostEvent;
      procedure SetOnPacketLost(const aValue: TNetLostEvent);
      function GetOnPacketWritten: TNetWrittenEvent;
      procedure SetOnPacketWritten(const aValue: TNetWrittenEvent);
   public
      constructor Create;
      (* A CLIENT WITH NO SOCKET, FOR THE UNIT TESTS AND ONLY THEM: its link reads
        as up and every packet goes to aWriter instead of the network, through
        the same queue and the same writer thread a real link uses. That is what
        lets a test watch a QSO go posted, then written or lost, and the flags
        that follow, without a server. The program never calls it. *)
      constructor CreateWithWriter(const aWriter: TNetWriteFunc);
      destructor Destroy; override;

      { Blocking connect INCLUDING the password handshake, because a socket
        that has not been acknowledged is not a usable link.

        Returns False and reports the reason through aError rather than raising:
        every caller wants the message, and an exception crossing back out of
        here would land on the connect thread.

        aWrongPassword distinguishes the server's 'PASS' rejection from every
        other failure, which the caller shows differently. }
      function Connect(const aHost: string; const aPort: word;
                       const aPassword: AnsiString;
                       out aError: string;
                       out aWrongPassword: boolean): boolean;

      { Safe when not connected, and safe from the UI thread while the reader is
        blocked in a read -- disconnecting the IOHandler is what unblocks it. }
      procedure Disconnect;

      (* Byte-exact, and it NEVER BLOCKS ON THE NETWORK: the bytes are copied now
        -- so the packet is the state of this moment -- and a writer thread
        sends them later, in the order they were posted.  Returns the count
        POSTED, or 0 when there is no link (nothing was queued).  A write that
        fails afterwards is reported through OnPacketLost, not here.  aKind
        names the packet in the log.  aTag rides with it and comes back through
        OnPacketWritten or OnPacketLost: uNet puts a QSO's identity there. *)
      function Send(const aKind: string; var aBuf; const aLen: integer;
                    const aTag: Int64 = 0): integer;

      property IsConnected: boolean read GetIsConnected;

      (* A packet's write FAILED.  Fires on the WRITER THREAD. *)
      property OnPacketLost: TNetLostEvent read GetOnPacketLost write SetOnPacketLost;

      (* A packet's bytes were handed to the socket.  Fires on the WRITER
        THREAD.  Not proof the server read them. *)
      property OnPacketWritten: TNetWrittenEvent read GetOnPacketWritten
                                                 write SetOnPacketWritten;

      { BOTH FIRE ON THE READER THREAD. }
      property OnData: TNetDataEvent read FOnData write FOnData;
      property OnDisconnected: TNetErrorEvent read FOnDisconnected write FOnDisconnected;
   end;

(*
  THE SERVER PASSWORD AS THE SERVER READS IT: TEN BYTES, always.

  ONE COPY, BECAUSE THERE WERE ABOUT TO BE TWO. The log-synchronise client
  built the same field for itself as `ServerPassword[1]` plus ten bytes --
  ten bytes taken from a ShortString's first character. That worked only
  because the password WAS a ShortString; the moment it became a native
  string those ten bytes would have been UTF-16 and the server would have
  rejected every login, with nothing in either program saying why.

  REPRODUCED BYTE FOR BYTE rather than improved to Length(): the far end is a
  shipped program that reads exactly ten, and this is a wire format.
*)
function ServerPasswordOnWire(const aPassword: AnsiString): TIdBytes;

(* IS THIS EXCEPTION THE OTHER END, OR THE NETWORK, ENDING THE LINK -- AN
  ORDINARY EVENT AND NOT A FAULT IN TR4W? The server closing the connection,
  a reset, a timeout. NY4I, 2026-11-24: "if ANYONE sees CRASH in a log, they
  think bad things happened". The reader thread used to hand every one of these
  to LogCaughtException, so a server that closes an idle connection every five
  minutes put a [CRASH] record with a backtrace in tr4w.log each time, and the
  backtrace's symbol lookup held the reconnect back by seconds. These are one
  plain line now; a fault inside TR4W keeps the [CRASH] record. *)
function IsOrdinaryLinkClose(aException: Exception): boolean;

implementation

uses
   MainUnit, uAppLogger,    // logger
   uCrashLog;   // LogCaughtException -- a fault here names itself

function IsOrdinaryLinkClose(aException: Exception): boolean;
begin
   Result := (aException is EIdConnClosedGracefully) or
             (aException is EIdSocketError) or
             (aException is EIdReadTimeout) or
             (aException is EIdClosedSocket);
end;

function ServerPasswordOnWire(const aPassword: AnsiString): TIdBytes;
begin
   SetLength(Result, 10);
   FillChar(Result[0], 10, 0);
   if Length(aPassword) > 0 then
      begin
      if Length(aPassword) < 10 then
         begin
         Move(aPassword[1], Result[0], Length(aPassword));
         end
      else
         begin
         Move(aPassword[1], Result[0], 10);
         end;
      end;
end;


const
   { How long a read waits before looking at Terminated again.  The same reason
     TDXClusterClient has one: without a timeout an idle link would never notice
     it had been asked to stop. }
   READ_POLL_MS = 250;

   { The server's answers to the password, as they arrive on the wire.  These
     were bare magic numbers compared against an integer in uNet
     ($53534150 and $57345254); spelled here so the next reader does not have to
     decode ASCII by hand. }
   ACK_OK   = $57345254;   // 'TR4W'
   ACK_PASS = $53534150;   // 'PASS' -- the password was refused

   HANDSHAKE_TIMEOUT_MS = 5000;

   (* A single write that has been in flight this long is a link that has
     stopped accepting bytes (a send buffer that never drains).  The reader,
     which wakes every READ_POLL_MS, cuts the socket: the write fails, the
     reader sees the drop, and the ordinary reconnect takes over.  Without this
     an Indy write has no timeout at all. *)
   WRITE_STALL_LIMIT_MS = 8000;

   (* How long Disconnect lets queued packets go out on a LIVE link, and then how
     long it waits for a write it has had to cut loose.  Both only ever cost
     time when the link is already stalled. *)
   SEND_DRAIN_MS = 250;
   SEND_CUT_WAIT_MS = 750;

{ ------------------------------------------------------------ TNetReader -- }

constructor TNetReader.Create(AOwner: TNetClient);
begin
   FOwner := AOwner;
   FreeOnTerminate := False;
   inherited Create(False);
end;

procedure TNetReader.Execute;
var
   data: TIdBytes;
   available: integer;
   closeText: string;
begin
   closeText := 'Network connection closed';
   try
      while not Terminated do
         begin
         try
            // The writer is a different thread; this is its watchdog.
            if FOwner.FSendQueue.WriteStalledMs > WRITE_STALL_LIMIT_MS then
               begin
               logger.Error('[NetClient] a write to TR4WServer has been blocked for %d ms; cutting the link',
                            [Integer(FOwner.FSendQueue.WriteStalledMs)]);
               FOwner.CutStalledLink;
               end;

            // Wait for something to arrive, then take ALL of it.  The framing
            // in uNet copes with a short tail, so there is no reason to try to
            // deliver whole messages from here.
            FOwner.FTCP.IOHandler.CheckForDataOnSource(READ_POLL_MS);
            FOwner.FTCP.IOHandler.CheckForDisconnect(True, True);

            available := FOwner.FTCP.IOHandler.InputBuffer.Size;
            if available <= 0 then
               begin
               Continue;
               end;

            SetLength(data, 0);
            FOwner.FTCP.IOHandler.ReadBytes(data, available, False);

            if Assigned(FOwner.FOnData) and (Length(data) > 0) then
               begin
               FOwner.FOnData(data);
               end;
         except
            // A Disconnect from another thread closes the IOHandler under us.
            // That is an orderly stop, not a failure worth reporting.
            on E: Exception do
               begin
               if not FOwner.FStopping then
                  begin
                  closeText := E.ClassName + ': ' + E.Message;

                  (* WHERE, NOT JUST WHAT.

                    This logged E.Message alone, and for the defect that made
                    the link reconnect for ever that string was "Access
                    violation" -- naming no unit, no routine and no object,
                    and equally consistent with two completely different
                    causes. It cost a round trip to NY4I to tell them apart.

                    LogCaughtException writes the class, the message and a
                    backtrace, so a fault on this thread identifies itself the
                    first time it happens. It is the RTL-only half of the
                    crash reporter and links without a widget set. *)
                  if IsOrdinaryLinkClose(E) then
                     begin
                     (* The other end or the network ended the link: say so
                       once, plainly. The owner's handler reports the loss and
                       reconnects; no backtrace, no [CRASH]. *)
                     logger.Info('[NetClient] the link to TR4WServer was closed (%s)',
                                 [closeText]);
                     end
                  else
                     begin
                     LogCaughtException('TNetReader.Execute', E);
                     end;
                  end;
               Break;
               end;
            end;
         end;
   finally
      { DOWN BEFORE ANYONE IS TOLD. The handler runs QuickDisplay and the
        reconnect logic, and both ask IsConnected; if the flag were still set
        they would read a link that no longer has a reader behind it. }
      FOwner.FConnected := False;

      if (not FOwner.FStopping) and Assigned(FOwner.FOnDisconnected) then
         begin
         FOwner.FOnDisconnected(closeText);
         end;
   end;
end;

{ ------------------------------------------------------------ TNetClient -- }

constructor TNetClient.Create;
begin
   inherited Create;
   FTCP := TIdTCPClient.Create(nil);
   FSendQueue := TNetSendQueue.Create(WriteToSocket);
end;

constructor TNetClient.CreateWithWriter(const aWriter: TNetWriteFunc);
begin
   inherited Create;
   FTCP := TIdTCPClient.Create(nil);
   FSendQueue := TNetSendQueue.Create(aWriter);
   FConnected := True;
end;

destructor TNetClient.Destroy;
begin
   Disconnect;
   (* THE WRITER STOPS BEFORE THE SOCKET IS FREED, and the wait is bounded.
     Disconnect has already cut a stuck write loose, so this normally returns at
     once; if the thread is somehow still inside Indy, leaking the socket and
     the queue beats freeing memory a live thread is using (the process is
     exiting). *)
   if FSendQueue.Shutdown(SEND_CUT_WAIT_MS) then
      begin
      FreeAndNil(FSendQueue);
      FreeAndNil(FTCP);
      end
   else
      begin
      logger.Error('[NetClient] the writer thread did not stop; leaving the socket allocated');
      end;
   inherited Destroy;
end;

function TNetClient.GetOnPacketLost: TNetLostEvent;
begin
   Result := FSendQueue.OnLost;
end;

procedure TNetClient.SetOnPacketLost(const aValue: TNetLostEvent);
begin
   FSendQueue.OnLost := aValue;
end;

function TNetClient.GetOnPacketWritten: TNetWrittenEvent;
begin
   Result := FSendQueue.OnWritten;
end;

procedure TNetClient.SetOnPacketWritten(const aValue: TNetWrittenEvent);
begin
   FSendQueue.OnWritten := aValue;
end;

(* RUNS ON THE WRITER THREAD.  The old Send, minus the copying (Post already
  did that on the caller's thread).  A link that is down is a failed write, as
  it was: Send returned 0 and the caller treated the packet as unsent. *)
function TNetClient.WriteToSocket(const aBytes: TBytes): boolean;
begin
   Result := False;
   if (Length(aBytes) = 0) or (not FConnected) then
      begin
      Exit;
      end;
   FTCP.IOHandler.Write(TIdBytes(aBytes));
   Result := True;
end;

(* ON THE READER THREAD.  Closing a socket from another thread is the standard
  way to make a blocked send return; the writer then sees an error and the
  reader's next read raises, which is the ordinary "link lost" path.  Wrapped
  because the handle may already be gone. *)
procedure TNetClient.CutStalledLink;
begin
   try
      FTCP.Socket.Binding.CloseSocket;
   except
      on E: Exception do
         begin
         logger.Debug('[NetClient] CutStalledLink: %s', [E.Message]);
         end;
   end;
end;

function TNetClient.GetIsConnected: boolean;
begin
   { The flag, not FTCP.Connected -- see the field. }
   Result := FConnected;
end;

function TNetClient.Connect(const aHost: string; const aPort: word;
                            const aPassword: AnsiString;
                            out aError: string;
                            out aWrongPassword: boolean): boolean;
var
   ack: longword;
   pass: TIdBytes;
begin
   Result := False;
   aError := '';
   aWrongPassword := False;

   Disconnect;
   FStopping := False;

   try
      FTCP.Host := aHost;
      FTCP.Port := aPort;
      FTCP.ConnectTimeout := HANDSHAKE_TIMEOUT_MS;
      FTCP.ReadTimeout := HANDSHAKE_TIMEOUT_MS;
      FTCP.Connect;
   except
      on E: Exception do
         begin
         aError := E.Message;
         Exit;
         end;
      end;

   try
      // NAGLE OFF, as the Winsock path did with TCP_NODELAY.  This protocol
      // sends small records and waits for them; coalescing adds latency to
      // every one.
      FTCP.Socket.Binding.SetSockOpt(Id_IPPROTO_TCP, Id_TCP_NODELAY, 1);

      FTCP.IOHandler.Write(ServerPasswordOnWire(aPassword));

      // The Sleep(200) that used to sit here is gone: it was waiting for an
      // answer that a blocking read waits for properly.
      ack := 0;
      FTCP.IOHandler.ReadBytes(pass, SizeOf(ack), False);
      if Length(pass) >= SizeOf(ack) then
         begin
         Move(pass[0], ack, SizeOf(ack));
         end;

      if ack = ACK_PASS then
         begin
         aWrongPassword := True;
         aError := 'the server refused the password';
         Disconnect;
         Exit;
         end;

      if ack <> ACK_OK then
         begin
         aError := SysUtils.Format('unexpected server greeting ($%.8x)', [ack]);
         Disconnect;
         Exit;
         end;
   except
      on E: Exception do
         begin
         aError := E.Message;
         Disconnect;
         Exit;
         end;
      end;

   // The handshake is done, so reads from here on are the protocol's.  No
   // timeout: the reader polls with CheckForDataOnSource instead.
   FTCP.ReadTimeout := IdTimeoutInfinite;

   (* THE LINK IS UP ONLY NOW. A socket the server has not acknowledged is not
     a usable link, which is why the handshake is inside Connect. Set before
     the reader starts, so the reader cannot clear it before it is set. *)
   FConnected := True;

   FReader := TNetReader.Create(Self);
   Result := True;
end;

(* THE READER STOPS FIRST, AND THEN THE SOCKET CLOSES.

  It used to be the other way round -- close the IOHandler to unblock a reader
  sitting in a read -- and that is the same cross-thread teardown that made the
  status poll fatal: two threads closing and using one handler.

  It is not needed. The reader polls with a 250 ms timeout and tests Terminated
  every time round, so it stops on its own within a quarter of a second without
  anyone reaching into its handler. Waiting for it first buys the invariant
  worth having: WHILE THE READER EXISTS IT IS THE ONLY THING THAT TOUCHES THE
  IOHANDLER FOR READING, and once it is gone the close is unopposed.

  WaitFor cannot deadlock here. Both reader callbacks -- OnData and
  OnDisconnected -- marshal with Application.QueueAsyncCall, which posts and
  returns; neither is a Synchronize waiting on the thread being blocked. *)
procedure TNetClient.Disconnect;
var
   wasUp: boolean;
begin
   FStopping := True;
   wasUp := FConnected;

   (* THE WRITER FIRST, BOUNDED.  On a live link, packets already posted get
     SEND_DRAIN_MS to go out (a QSO logged a moment before the operator quit
     should arrive).  Then the link is marked down, so anything still queued
     fails fast instead of writing to a closing socket -- those are reported as
     lost, once each, by the queue.  A write that is STILL in flight is stuck
     in the socket: close it from here to make the write return, and wait a
     bounded time for it.  Only then does the reader stop and the IOHandler
     close, so the writer never uses a freed handler. *)
   if wasUp then
      begin
      FSendQueue.WaitIdle(SEND_DRAIN_MS);
      end;
   FConnected := False;
   if not FSendQueue.WaitIdle(0) then
      begin
      logger.Warn('[NetClient] Disconnect: a write is still pending; closing the socket to release it');
      CutStalledLink;
      if not FSendQueue.WaitIdle(SEND_CUT_WAIT_MS) then
         begin
         logger.Error('[NetClient] Disconnect: the writer is still busy %d ms after the link was cut',
                      [SEND_CUT_WAIT_MS]);
         end;
      end;

   if FReader <> nil then
      begin
      FReader.Terminate;
      FReader.WaitFor;
      FreeAndNil(FReader);
      end;

   try
      if FTCP <> nil then
         begin
         { Unconditional: Indy's Disconnect copes with a link that is already
           down, and the FTCP.Connected that used to guard it is the very call
           this change exists to stop making. }
         FTCP.Disconnect;
         if FTCP.IOHandler <> nil then
            begin
            FTCP.IOHandler.CloseGracefully;
            end;
         end;
   except
      on E: Exception do
         begin
         logger.Debug('[NetClient] Disconnect: %s', [E.Message]);
         end;
      end;
end;

function TNetClient.Send(const aKind: string; var aBuf; const aLen: integer;
                         const aTag: Int64 = 0): integer;
var
   bytes: TBytes;
begin
   Result := 0;
   if (aLen <= 0) or (not IsConnected) then
      begin
      Exit;
      end;

   SetLength(bytes, aLen);
   Move(aBuf, bytes[0], aLen);
   if FSendQueue.Post(aKind, bytes, aTag) then
      begin
      Result := aLen;
      end;
end;

end.
