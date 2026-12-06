unit uIndyLink;
{$I ..\tr4w.inc}

(* TWO RULES FOR AN INDY TCP CLIENT THAT MORE THAN ONE THREAD TOUCHES.

  Both come from the 2026-10-25 network-radio hang (commit a4866344) and its
  follow-up, and every Indy link in the program -- the radios, the DX cluster,
  the external loggers -- follows them through this one unit, so the rule
  cannot drift between copies.

  1. ASK "IS IT OPEN" WITHOUT READING THE SOCKET: IndyLinkIsOpen.

     TIdTCPConnection.Connected, and TIdIOHandlerStack.Connected beneath it,
     READ: ReadFromSource(False, 0, False) is a zero-timeout select followed by
     a blocking recv into the InputBuffer.  The link's reading thread reads the
     same socket with no lock, so a Connected from any other thread either
     blocks for ever in recv (the reader took the bytes first -- the band-map
     tune hang) or moves the reader's bytes into the buffer.  A bare Disconnect
     probes Connected too; call Disconnect(False).  IndyLinkIsOpen reads fields
     only, none of which reads, selects or checks for disconnect.

     Only the link's own reading thread may call Connected.

  2. GIVE THE CLIENT AN IOHANDLER IT OWNS, BEFORE ITS FIRST CONNECT:
     IndyLinkOwnHandler.

     Left to itself, TIdTCPClientCustom.Connect makes an IMPLICIT handler and
     marks it ManagedIOHandler (include/Core/IdTCPClient.pas:288-290); when the
     connect FAILS its except arm sets IOHandler := nil (:338-342), which FREES
     it (IdTCPConnection.pas, SetIOHandler).  Another thread holding
     IOHandler (a sender, a status probe, the reading thread) is left
     holding freed memory.  TIdIOHandler.Open also sets Opened BEFORE the
     socket connects (IdIOHandler.pas:866), so IndyLinkIsOpen answers True for
     the whole connect timeout, and a sender can be inside WriteLn on the very
     handler the failure is about to free.

     An explicitly assigned handler is NOT managed (SetIOHandler clears the
     flag): a failed Connect only Closes it and the pointer is stable for the
     client's life, so the race is gone rather than narrowed.  Reuse across
     connects is not new -- a link that came up and dropped has always
     reconnected on the same handler, since Disconnect only Closes.  The client
     component owns it, so freeing the client frees it.

  Pinned by test/unit/uTestRadioSocketNoRead, uTestClusterSocketNoRead and
  uTestExternalLoggerSocket. *)

interface

uses
   IdTCPConnection, IdTCPClient, IdComponent;

const
   (* The connect timeout for a persistent Indy link, in MILLISECONDS (Indy's
     ConnectTimeout is milliseconds -- the external logger passed 10 and gave
     up after 10 ms).  5000 is what TFactoryRadioBase.Connect uses, raised from
     the same mistake on 2026-05-31.  The radio base still carries its own
     literal; repoint it here when that file is next open. *)
   INDY_LINK_CONNECT_TIMEOUT_MS = 5000;

(* True when the link is open, from fields only -- never Connected.  False for
  a nil client, a client with no handler yet, or a handler that is not
  socket-based -- and False WHILE A CONNECT IS STILL IN PROGRESS, for a
  handler IndyLinkOwnHandler made (issue 425).  Indy sets Opened and allocates
  the socket before the connect finishes, so without that a sender was told the
  link was open and, on Linux, its write waited out the connect timeout. *)
function IndyLinkIsOpen(conn: TIdTCPConnection): boolean;

(* Make the client's IOHandler if it has none.  aOnStatus is forwarded because
  Indy hands OnStatus only to an implicit handler (IdTCPClient.pas:293); nil
  leaves it unset.  Does nothing when a handler already exists, so it is safe
  to call before every Connect.  Takes TIdTCPClientCustom so an HTTP client
  (TIdHTTP descends from it, not from TIdTCPClient) gets the same protection
  -- the FLRig driver's link. *)
procedure IndyLinkOwnHandler(client: TIdTCPClientCustom; aOnStatus: TIdStatusEvent);

(* CUT SHORT A CONNECT THAT IS STILL IN FLIGHT, from any thread.

  Indy runs the handshake on a helper thread and the connecting thread waits
  out ConnectTimeout (INDY_LINK_CONNECT_TIMEOUT_MS).  Closing the socket
  handle fails the handshake, the helper ends, and the waiting loop (which
  tests it every 125 ms) raises at once instead of at the timeout -- the
  same Close Indy's own timeout path makes.  TIdSocketHandle.CloseSocket
  takes the handle's own lock, which is why it may be called from a thread
  that is not the connecting one.  Does nothing when no socket has been
  allocated yet or the link is already open (use Disconnect(False) for
  that), so it is safe to call whenever; the connect then ends at its
  timeout, as it always did. *)
procedure IndyLinkAbortConnect(conn: TIdTCPConnection);

implementation

uses
   IdIOHandler, IdIOHandlerSocket, IdIOHandlerStack;

type
   (* Indy's own handler, plus the one fact it does not keep: whether the
     connect has FINISHED.  A single Boolean, written by the connecting thread
     and read by senders. *)
   TIndyLinkIOHandler = class(TIdIOHandlerStack)
   private
      FConnectDone: boolean;
   protected
      procedure ConnectClient; override;
   public
      procedure Close; override;
      property ConnectDone: boolean read FConnectDone;
   end;

procedure TIndyLinkIOHandler.ConnectClient;
begin
   FConnectDone := False;
   inherited ConnectClient;   (* raises when the connect fails or times out *)
   FConnectDone := True;
end;

procedure TIndyLinkIOHandler.Close;
begin
   FConnectDone := False;
   inherited Close;
end;

function IndyLinkIsOpen(conn: TIdTCPConnection): boolean;
var
   io: TIdIOHandler;
   sockHandler: TIdIOHandlerSocket;
begin
   Result := False;

   if conn = nil then
      begin
      Exit;
      end;

   io := conn.IOHandler;
   if io = nil then
      begin
      Exit;      // never connected: IndyLinkOwnHandler makes it on first use
      end;

   sockHandler := conn.Socket;   // nil when the IOHandler is not socket-based
   if sockHandler = nil then
      begin
      Exit;
      end;

   Result := io.Opened and
             (not io.ClosedGracefully) and
             sockHandler.BindingAllocated;

   if Result and (io is TIndyLinkIOHandler) then
      begin
      Result := TIndyLinkIOHandler(io).ConnectDone;
      end;
end;

procedure IndyLinkAbortConnect(conn: TIdTCPConnection);
var
   sockHandler: TIdIOHandlerSocket;
begin
   if (conn = nil) or (conn.IOHandler = nil) then
      begin
      Exit;
      end;

   sockHandler := conn.Socket;
   if (sockHandler = nil) or (not sockHandler.BindingAllocated) or (sockHandler.Binding = nil) then
      begin
      Exit;
      end;

   sockHandler.Binding.CloseSocket;
end;

procedure IndyLinkOwnHandler(client: TIdTCPClientCustom; aOnStatus: TIdStatusEvent);
var
   ownedHandler: TIdIOHandler;
begin
   if (client = nil) or (client.IOHandler <> nil) then
      begin
      Exit;
      end;

   (* Built in a local and published last: SetIOHandler assigns FSocket before
     FIOHandler, so a reader that sees the handler also sees its Socket. *)
   ownedHandler := TIndyLinkIOHandler.Create(client);
   if Assigned(aOnStatus) then
      begin
      ownedHandler.OnStatus := aOnStatus;
      end;
   client.IOHandler := ownedHandler;
end;

end.
