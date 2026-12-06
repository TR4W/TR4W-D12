unit uTestRadioSocketNoRead;
{$I ..\..\src\tr4w.inc}

(*
  PINS ONE RULE: ONLY THE READING THREAD READS A NETWORK RADIO'S SOCKET.

  The defect (2026-10-25, NY4I, Elecraft K4 on the network at AI5).  A band-map
  double-click hung the main thread for good.  The process dump's stack, top
  first:

     ws2_32!recv
     TIdIOHandler.ReadFromSource
     TIdIOHandlerStack.Connected        <- Indy's "are we connected" READS
     TIdTCPConnection.Connected
     TFactoryRadioBase.SendToRadio      <- was: else if socket.Connected then
     TK4Radio.SetFrequency
     ... uBandmap.TuneRadioToSpot / TfrmBandMap.SpotsDblClick

  TIdIOHandlerStack.Connected calls ReadFromSource(False, 0, False): a
  zero-timeout select and then a BLOCKING recv.  The radio's reading thread
  reads the same socket concurrently.  When the select said "readable" and the
  reading thread took the bytes first, the main thread's recv waited for more,
  for ever.  Rare, and data-timing dependent.

  WHY THESE TESTS DO NOT RACE TWO THREADS.  The race needs the reading thread to
  win a window a few microseconds wide; a test that tried to provoke it would be
  flaky in both directions.  So they pin the INVARIANT instead, and the
  invariant is directly observable: there is NO reading thread here (the probe
  connects the socket without OnConnected, which is what starts one), the
  fixture server sends a line first, and the test waits until those bytes are
  sitting in the kernel buffer.  Anything that then reads the socket moves them
  into Indy's InputBuffer.  So "InputBuffer still empty after SendToRadio" is
  exactly "SendToRadio did not read" -- deterministic, no sleeps on the
  assertion.

  Run against the pre-fix SendToRadio / SocketIsConnected (both called
  socket.Connected) the two *_DoesNotReadTheSocket tests FAIL: the greeting is
  found in the InputBuffer.  The other two pin the not-connected half: sending
  then writes nothing and raises nothing.

  ISSUE #99 -- WHAT A NETWORK K4 SENDS AROUND CONNECT, on the same fixture
  server, which records every line the radio writes:
  - Test_SpanAskedAfterConnect_WhenSpectrumStartedFirst: the panadapter is
    started BEFORE the CAT link, as it is when it reopens at startup.  The
    span question must reach the radio exactly once, when the link comes up.
    It used to be sent from StartSpectrum, met a closed link and was dropped.
  - Test_SpanAskedAgainOnReconnect: a second link-up asks again.
  - Test_StopAndUnkey_NotConnected_LogNoError: StopCW and Receive on a radio
    with no link are no-ops -- nothing to stop -- and log no ERROR.  StopCW
    is what PTTOff reaches through StopSendingCW at startup.

  ISSUE #97 -- TX TEST MODE on the same fixture:
  - Test_TXTestAskedOnConnect_AndOnReconnect: TS; is asked at every link-up.
  - Test_TXTestSplitAcrossReads_IsParsed: through the REAL reading thread, a
    TS reply cut in two by the network and mixed with other replies still
    raises and clears the condition.  The parsing without a socket is pinned
    in uTestTXInhibit.

  K4 DISPLAY STATE (stages 1-2, 2026-11-02) on the same fixture:
  - Test_DisplayStateAskedOnConnect_ReadsOnly: K4_DISPLAY_QUERIES is asked on
    a line of its own at every link-up, and NO '#' command sent across both
    link-ups carries a value.  The parsing is pinned in uTestK4DisplayReport.
*)

interface

uses
   SysUtils, Classes, SyncObjs, IdTCPServer, IdContext, IdGlobal, IdIOHandler,
   IdComponent, uIndyLink,
   Log4D, uTestLogCapture,
   uTR4WTestFramework, uFactoryRadioBase, uRadioElecraftK4,
   uK4DisplayReport;   // K4_DISPLAY_QUERIES

type
   (* A real TK4Radio, so SetFrequency and SendToRadio are the shipped code.
     It reaches the protected socket through the same door any descendant
     has.  It never starts a reading thread -- see the unit header. *)
   TSocketNoReadProbe = class(TK4Radio)
   public
      procedure AttachWithoutReader(const AHost: string; APort: Integer);
      procedure HangUpLocally;
      function  BufferedInbound: Integer;
      function  WaitInboundArrived(AMs: Integer): Boolean;
      function  Handler: TIdIOHandler;
      procedure WatchConnect(AOnStatus: TIdStatusEvent);
      function  HandlerIsManaged: Boolean;
      procedure ConnectThroughRadio(const AHost: string; APort: Integer);
      procedure ConnectWithReader(const AHost: string; APort: Integer);
      function  RadioLogger: TLogLogger;
   end;

   TRadioSocketNoReadTests = class(TTestCase)
   private
      FServer:   TIdTCPServer;
      FLock:     TCriticalSection;
      FReceived: TStringList;      // lines the fixture server heard (server thread)
      FHangUp:   Boolean;          // set by a test: the server closes its end
      FDuringProbe:  TSocketNoReadProbe;   // asked about from inside its connect
      FSawConnecting: Boolean;
      FOpenWhileConnecting: Boolean;
      procedure ConnectStatus(ASender: TObject; const AStatus: TIdStatus;
                              const AStatusText: AnsiString);
      procedure ServerConnect(AContext: TIdContext);
      procedure ServerExecute(AContext: TIdContext);
      function  StartServer: Word;
      procedure StopServer;
      function  ClosedLoopbackPort: Word;
      function  ReceivedCount: Integer;
      function  CountReceived(const ALine: string): Integer;
      function  WaitForReceived(const ALine: string; ATimeoutMs: Integer): Boolean;
      function  WaitForCount(const ALine: string; ACount, ATimeoutMs: Integer): Boolean;
      procedure PushFromRadio(const AText: string);
   protected
      procedure Test_SendToRadio_DoesNotReadTheSocket;
      procedure Test_IsConnected_DoesNotReadTheSocket;
      procedure Test_SendToRadio_NotConnected_WritesNothingAndDoesNotRaise;
      procedure Test_SendToRadio_AfterPeerHangsUp_DoesNotRaise;
      procedure Test_FailedConnect_KeepsTheSameIOHandler;
      procedure Test_ConnectAfterFailedConnect_ReusesTheHandler;
      procedure Test_LinkReadsClosedWhileStillConnecting;
      procedure Test_SpanAskedAfterConnect_WhenSpectrumStartedFirst;
      procedure Test_SpanAskedAgainOnReconnect;
      procedure Test_StopAndUnkey_NotConnected_LogNoError;
      procedure Test_TXTestAskedOnConnect_AndOnReconnect;
      procedure Test_TXTestSplitAcrossReads_IsParsed;
      procedure Test_DisplayStateAskedOnConnect_ReadsOnly;
   public
      procedure RunAllTests; override;
   end;

implementation

(* RELEASE A PROBE.  This called probe.Destroy directly until the base
  destructor was `overload; Virtual;` -- a slot that hid TObject.Destroy, so
  Free ran no radio destructor and every connected probe leaked its
  TIdTCPClient, IOHandler and binding.  The destructor is `override` now
  (pinned by uTestRadioDestructors), so it is an ordinary FreeAndNil. *)
procedure ReleaseProbe(var probe: TSocketNoReadProbe);
begin
   FreeAndNil(probe);
end;

const
   (* What the fixture "radio" says first, unprompted -- an AI5 push.  Its only
     job is to be sitting unread on the socket when SendToRadio runs. *)
   GREETING = 'FA00014000000;';
   TUNE_HZ  = 14208700;
   TUNE_CMD = 'FA00014208700;';

(* ---- probe ---------------------------------------------------------------- *)

procedure TSocketNoReadProbe.AttachWithoutReader(const AHost: string; APort: Integer);
begin
   (* OnConnected is what creates the reading thread.  Without it the test's
     own thread is the only party that could read -- so any read is the
     code under test's. *)
   socket.OnConnected := nil;
   socket.Host := AHost;
   socket.Port := APort;
   socket.ConnectTimeout := 3000;
   socket.Connect;
end;

procedure TSocketNoReadProbe.HangUpLocally;
begin
   socket.Disconnect(False);
end;

function TSocketNoReadProbe.BufferedInbound: Integer;
begin
   Result := 0;

   if socket.IOHandler <> nil then
      begin
      Result := socket.IOHandler.InputBuffer.Size;
      end;
end;

(* Readable is a select and nothing else (TIdIOHandlerStack.Readable ->
  Binding.Readable) -- it waits for the bytes WITHOUT taking them. *)
function TSocketNoReadProbe.WaitInboundArrived(AMs: Integer): Boolean;
begin
   Result := (socket.IOHandler <> nil) and socket.IOHandler.Readable(AMs);
end;

function TSocketNoReadProbe.Handler: TIdIOHandler;
begin
   Result := socket.IOHandler;
end;

(* The handler is made by the first real Connect, so make it the same way here
  and hand it the test's own status event. *)
procedure TSocketNoReadProbe.WatchConnect(AOnStatus: TIdStatusEvent);
begin
   IndyLinkOwnHandler(socket, AOnStatus);
end;

function TSocketNoReadProbe.HandlerIsManaged: Boolean;
begin
   Result := socket.ManagedIOHandler;
end;

(* The SHIPPED connect path -- TK4Radio.Connect into TFactoryRadioBase.Connect
  into Indy -- with OnConnected removed so a success starts no reading thread.
  On failure the base's own except arm logs and swallows, as in production. *)
procedure TSocketNoReadProbe.ConnectThroughRadio(const AHost: string; APort: Integer);
begin
   socket.OnConnected := nil;
   radioAddress := AHost;
   radioPort := APort;
   Connect;
end;

(* The shipped connect path WITH OnConnected left in place, so a success starts
  the radio's real reading thread -- for the tests that need bytes from the
  "radio" parsed exactly as production parses them. *)
procedure TSocketNoReadProbe.ConnectWithReader(const AHost: string; APort: Integer);
begin
   radioAddress := AHost;
   radioPort := APort;
   Connect;
end;

function TSocketNoReadProbe.RadioLogger: TLogLogger;
begin
   Result := logger;
end;

(* ---- fixture server (its own threads) ------------------------------------- *)

(* Indy reports hsConnecting from inside ConnectClient, after the socket is
  allocated and before it connects -- the window a sender fell into. *)
procedure TRadioSocketNoReadTests.ConnectStatus(ASender: TObject;
   const AStatus: TIdStatus; const AStatusText: AnsiString);
begin
   if AStatus = hsConnecting then
      begin
      FSawConnecting := True;
      FOpenWhileConnecting := FDuringProbe.LinkIsOpen;
      end;
end;

(* ISSUE 425. The link read as open for the whole of a connect, so a command
  sent then waited out the connect timeout on the sender's thread. *)
procedure TRadioSocketNoReadTests.Test_LinkReadsClosedWhileStillConnecting;
var
   probe: TSocketNoReadProbe;
   port: Word;
begin
   BeginTest('A link reads as closed while its connect is still in progress');

   port := StartServer;
   probe := TSocketNoReadProbe.Create;
   try
      FDuringProbe := probe;
      FSawConnecting := False;
      FOpenWhileConnecting := True;
      probe.WatchConnect(ConnectStatus);

      probe.AttachWithoutReader('127.0.0.1', port);

      CheckTrue(FSawConnecting, 'Indy reported the connect in progress');
      CheckFalse(FOpenWhileConnecting, 'the link is not open while connecting');
      CheckTrue(probe.LinkIsOpen, 'the link is open once the connect has finished');

      probe.HangUpLocally;
      CheckFalse(probe.LinkIsOpen, 'the link is closed after a disconnect');

      (* The same handler is reused: the answer must start again from closed. *)
      FOpenWhileConnecting := True;
      probe.AttachWithoutReader('127.0.0.1', port);
      CheckFalse(FOpenWhileConnecting, 'not open while reconnecting either');
      probe.HangUpLocally;
   finally
      FDuringProbe := nil;
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.ServerConnect(AContext: TIdContext);
begin
   AContext.Connection.IOHandler.Write(GREETING, IndyTextEncoding_8Bit);
end;

procedure TRadioSocketNoReadTests.ServerExecute(AContext: TIdContext);
var
   line: string;
begin
   if FHangUp then
      begin
      AContext.Connection.Disconnect;
      Exit;
      end;

   line := AContext.Connection.IOHandler.ReadLn(LF, 100, -1, IndyTextEncoding_8Bit);

   if AContext.Connection.IOHandler.ReadLnTimedout then
      begin
      Exit;
      end;

   FLock.Enter;
   try
      FReceived.Add(Trim(line));
   finally
      FLock.Leave;
   end;
end;

function TRadioSocketNoReadTests.StartServer: Word;
begin
   FHangUp := False;
   FReceived.Clear;

   FServer := TIdTCPServer.Create(nil);
   FServer.OnConnect := ServerConnect;
   FServer.OnExecute := ServerExecute;

   with FServer.Bindings.Add do
      begin
      IP := '127.0.0.1';
      Port := 0;          // ephemeral: never collides with a real service
      end;

   FServer.Active := True;
   Result := FServer.Bindings[0].Port;
end;

procedure TRadioSocketNoReadTests.StopServer;
begin
   if FServer <> nil then
      begin
      FServer.Active := False;
      FreeAndNil(FServer);
      end;
end;

(* A loopback port nothing listens on: bind an ephemeral one, then let it go.
  A connect to it is refused, which is Indy's failed-connect path. *)
function TRadioSocketNoReadTests.ClosedLoopbackPort: Word;
begin
   Result := StartServer;
   StopServer;
end;

function TRadioSocketNoReadTests.ReceivedCount: Integer;
begin
   FLock.Enter;
   try
      Result := FReceived.Count;
   finally
      FLock.Leave;
   end;
end;

function TRadioSocketNoReadTests.CountReceived(const ALine: string): Integer;
var
   i: Integer;
begin
   Result := 0;
   FLock.Enter;
   try
      for i := 0 to FReceived.Count - 1 do
         begin
         if FReceived[i] = ALine then
            begin
            Inc(Result);
            end;
         end;
   finally
      FLock.Leave;
   end;
end;

function TRadioSocketNoReadTests.WaitForReceived(const ALine: string; ATimeoutMs: Integer): Boolean;
begin
   Result := WaitForCount(ALine, 1, ATimeoutMs);
end;

(* True once the server has heard ALine at least ACount times. *)
function TRadioSocketNoReadTests.WaitForCount(const ALine: string; ACount, ATimeoutMs: Integer): Boolean;
var
   waited: Integer;
begin
   waited := 0;
   Result := False;

   while (not Result) and (waited <= ATimeoutMs) do
      begin
      Result := CountReceived(ALine) >= ACount;

      if not Result then
         begin
         Sleep(20);
         Inc(waited, 20);
         end;
      end;
end;

(* The "radio" sends AText, exactly those bytes and no terminator added, on the
  one connection the fixture server holds. *)
procedure TRadioSocketNoReadTests.PushFromRadio(const AText: string);
var
   list: TIdContextList;
begin
   list := FServer.Contexts.LockList;
   try
      if list.Count > 0 then
         begin
         TIdContext(list.Items[0]).Connection.IOHandler.Write(AText, IndyTextEncoding_8Bit);
         end;
   finally
      FServer.Contexts.UnlockList;
   end;
end;

(* ---- tests ------------------------------------------------------------------ *)

procedure TRadioSocketNoReadTests.Test_SendToRadio_DoesNotReadTheSocket;
var
   probe: TSocketNoReadProbe;
begin
   BeginTest('SendToRadio on a connected network radio does not read the socket');

   probe := TSocketNoReadProbe.Create;
   try
      probe.AttachWithoutReader('127.0.0.1', StartServer);

      CheckTrue(probe.WaitInboundArrived(3000),
                'precondition: the radio''s unsolicited line is waiting on the socket');
      CheckEquals(0, probe.BufferedInbound,
                  'precondition: nothing has read it yet');

      (* The exact call the hung stack made. *)
      probe.SetFrequency(TUNE_HZ, nrVFOA, rmCW);

      CheckEquals(0, probe.BufferedInbound,
                  'SendToRadio READ the socket -- Indy''s Connected does a recv, and ' +
                  'off the reading thread that recv can block for ever (2026-10-25 hang)');
      CheckTrue(WaitForReceived(TUNE_CMD, 3000),
                'the frequency command still reached the radio');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.Test_IsConnected_DoesNotReadTheSocket;
var
   probe: TSocketNoReadProbe;
begin
   BeginTest('IsConnected on a connected network radio does not read the socket');

   probe := TSocketNoReadProbe.Create;
   try
      probe.AttachWithoutReader('127.0.0.1', StartServer);

      CheckTrue(probe.WaitInboundArrived(3000),
                'precondition: the radio''s unsolicited line is waiting on the socket');

      (* The polling thread and LOGRADIO (main thread) both ask this. *)
      CheckTrue(probe.IsConnected, 'an open socket reports connected');

      CheckEquals(0, probe.BufferedInbound,
                  'IsConnected READ the socket -- it is called off the reading thread');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.Test_SendToRadio_NotConnected_WritesNothingAndDoesNotRaise;
var
   neverConnected: TSocketNoReadProbe;
   closed: TSocketNoReadProbe;
   heardBefore: Integer;
begin
   BeginTest('SendToRadio with no connection writes nothing and raises nothing');

   (* A radio switched off at startup: the IOHandler exists but was never opened. *)
   neverConnected := TSocketNoReadProbe.Create;
   try
      CheckFalse(neverConnected.IsConnected, 'a never-connected radio is not connected');
      try
         neverConnected.SendToRadio(TUNE_CMD);
         CheckTrue(True, 'no exception from a never-connected send');
      except
         on E: Exception do
            begin
            CheckTrue(False, 'a never-connected send raised ' + E.ClassName + ': ' + E.Message);
            end;
      end;
   finally
      ReleaseProbe(neverConnected);
   end;

   (* A link we closed ourselves. *)
   closed := TSocketNoReadProbe.Create;
   try
      closed.AttachWithoutReader('127.0.0.1', StartServer);
      (* The greeting proves the server finished setting the connection up;
        stopping it mid-setup can hang Indy's shutdown for ever (IdScheduler
        TerminateAllYarns has no timeout). *)
      CheckTrue(closed.WaitInboundArrived(3000),
                'precondition: the server has finished setting up the connection');
      closed.HangUpLocally;

      CheckFalse(closed.IsConnected, 'a closed link is not connected');

      heardBefore := ReceivedCount;
      try
         closed.SendToRadio(TUNE_CMD);
         CheckTrue(True, 'no exception from a send on a closed link');
      except
         on E: Exception do
            begin
            CheckTrue(False, 'a send on a closed link raised ' + E.ClassName + ': ' + E.Message);
            end;
      end;

      CheckFalse(WaitForReceived(TUNE_CMD, 300), 'nothing was written on a closed link');
      CheckEquals(heardBefore, ReceivedCount, 'the server heard nothing new');
   finally
      ReleaseProbe(closed);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.Test_SendToRadio_AfterPeerHangsUp_DoesNotRaise;
var
   probe: TSocketNoReadProbe;
   i: Integer;
begin
   BeginTest('SendToRadio after the radio hangs up raises nothing');

   (* With no reading thread nobody has READ the close, so the field check
     still says open and the write is attempted -- the gap the reading thread
     closes in production by setting Disconnecting.  A write into a dead
     socket raises inside Indy; SendToRadio must contain it. *)
   probe := TSocketNoReadProbe.Create;
   try
      probe.AttachWithoutReader('127.0.0.1', StartServer);
      (* Set up fully before the hang-up, for the same reason as above. *)
      CheckTrue(probe.WaitInboundArrived(3000),
                'precondition: the server has finished setting up the connection');
      FHangUp := True;
      Sleep(300);       // let the server thread act on it

      try
         for i := 1 to 3 do
            begin
            probe.SendToRadio(TUNE_CMD);
            Sleep(50);
            end;
         CheckTrue(True, 'no exception from sends into a hung-up link');
      except
         on E: Exception do
            begin
            CheckTrue(False, 'a send into a hung-up link raised ' + E.ClassName + ': ' + E.Message);
            end;
      end;
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

(* THE IOHANDLER OUTLIVES A FAILED CONNECT.

  Indy's implicit handler is ManagedIOHandler, and TIdTCPClientCustom.Connect
  FREES it when the connect fails (IdTCPClient.pas:338-342).  The polling thread
  runs that Connect unlocked while the main thread's SendToRadio and the reading
  thread dereference socket.IOHandler -- a use-after-free on every failed
  reconnect of a switched-off radio.

  As with the no-read tests, this pins the lifetime INVARIANT rather than racing
  threads for the freed pointer: after a refused connect a handler still exists,
  it is not managed, and a second refused connect leaves the SAME instance in
  place.  Against the old base the first check fails -- the failure nilled and
  freed the handler (verified: run before the fix, both new tests FAIL). *)
procedure TRadioSocketNoReadTests.Test_FailedConnect_KeepsTheSameIOHandler;
var
   probe: TSocketNoReadProbe;
   before: TIdIOHandler;
   closedPort: Word;
begin
   BeginTest('A failed connect does not free or replace the radio''s IOHandler');

   closedPort := ClosedLoopbackPort;

   probe := TSocketNoReadProbe.Create;
   try
      probe.ConnectThroughRadio('127.0.0.1', closedPort);
      CheckFalse(probe.IsConnected, 'precondition: the connect was refused');

      before := probe.Handler;
      CheckTrue(before <> nil,
                'a failed Connect freed the IOHandler -- another thread holding ' +
                'socket.IOHandler would dereference freed memory');
      CheckFalse(probe.HandlerIsManaged,
                 'the IOHandler is not Indy-managed (a managed one is freed by a failed Connect)');

      probe.ConnectThroughRadio('127.0.0.1', closedPort);
      CheckTrue(probe.Handler = before, 'a second failed Connect kept the same IOHandler');
      CheckFalse(probe.HandlerIsManaged, 'still not managed after two failed connects');
   finally
      ReleaseProbe(probe);
   end;
end;

(* Reusing the handler is the behaviour change, so pin that it WORKS: refused
  once, then a live server, and the link comes up on the same instance and
  carries a command. *)
procedure TRadioSocketNoReadTests.Test_ConnectAfterFailedConnect_ReusesTheHandler;
var
   probe: TSocketNoReadProbe;
   before: TIdIOHandler;
   closedPort: Word;
begin
   BeginTest('A connect after a failed connect comes up on the same IOHandler');

   closedPort := ClosedLoopbackPort;

   probe := TSocketNoReadProbe.Create;
   try
      probe.ConnectThroughRadio('127.0.0.1', closedPort);
      CheckFalse(probe.IsConnected, 'precondition: the first connect was refused');
      before := probe.Handler;
      CheckTrue(before <> nil, 'precondition: the refused connect left a handler');

      probe.ConnectThroughRadio('127.0.0.1', StartServer);
      CheckTrue(probe.IsConnected, 'the reconnect came up');
      CheckTrue(probe.Handler = before, 'on the handler the failed connect left behind');

      probe.SendToRadio(TUNE_CMD);
      CheckTrue(WaitForReceived(TUNE_CMD, 3000), 'and it carries a command');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

(* ---- issue #99: what a network K4 sends around connect ------------------- *)

const
   SPAN_QUERY = '#SPN;';

procedure TRadioSocketNoReadTests.Test_SpanAskedAfterConnect_WhenSpectrumStartedFirst;
var
   probe: TSocketNoReadProbe;
   port: Word;
begin
   BeginTest('K4: the span is asked for once the CAT link connects, when the panadapter started first');

   probe := TSocketNoReadProbe.Create;
   try
      port := StartServer;
      probe.radioAddress := '127.0.0.1';
      probe.radioPort := port;

      (* The startup order of 2026-10-25: the panadapter reopens -- its own
        socket, CAT port + 1, which nothing serves here -- before the CAT link
        is up. *)
      probe.StartSpectrum;
      CheckEquals(0, ReceivedCount, 'precondition: no CAT link yet, so nothing has reached the radio');

      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the CAT link came up');

      CheckTrue(WaitForReceived(SPAN_QUERY, 3000),
                'the span question never reached the radio -- it must be asked when the CAT ' +
                'link comes up, not when the spectrum starts (issue #99)');
      Sleep(200);    // room for a duplicate to arrive, if there were one
      CheckEquals(1, CountReceived(SPAN_QUERY), 'asked exactly once per link-up');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.Test_SpanAskedAgainOnReconnect;
var
   probe: TSocketNoReadProbe;
   port: Word;
begin
   BeginTest('K4: the span is asked for again on every reconnect');

   probe := TSocketNoReadProbe.Create;
   try
      port := StartServer;
      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(WaitForReceived(SPAN_QUERY, 3000), 'precondition: the first link-up asked');

      (* The polling thread's reconnect is exactly this call: Connect again on
        the same radio object. *)
      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the second link came up');

      CheckTrue(WaitForCount(SPAN_QUERY, 2, 3000),
                'a reconnect did not ask for the span again -- a K4 that was restarted may ' +
                'have a different span, and it does not push it unprompted');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.Test_StopAndUnkey_NotConnected_LogNoError;
var
   probe: TSocketNoReadProbe;
   capture: TCaptureAppender;
   keep: ILogAppender;
   lg: TLogLogger;
   savedLevel: TLogLevel;
begin
   BeginTest('K4: StopCW and Receive with no link write nothing and log no error');

   probe := TSocketNoReadProbe.Create;
   capture := TCaptureAppender.Create('capture');
   keep := capture;
   lg := probe.RadioLogger;
   savedLevel := lg.Level;
   (* ERROR and above only: a debug line saying "nothing to stop" is allowed. *)
   lg.Level := Log4D.Error;
   lg.AddAppender(keep);
   try
      try
         (* What PTTOff reaches at startup through StopSendingCW, and the unkey
           PTT-via-CAT sends. *)
         probe.StopCW;
         probe.Receive;
         CheckTrue(True, 'no exception');
      except
         on E: Exception do
            begin
            CheckTrue(False, 'StopCW/Receive with no link raised ' + E.ClassName + ': ' + E.Message);
            end;
      end;

      CheckEquals(0, capture.Lines.Count,
                  'a stop or unkey on a radio with no link logged at ERROR -- there is nothing ' +
                  'to stop, so it is a no-op (issue #99): ' + capture.Lines.Text);
   finally
      lg.RemoveAppender(keep);
      lg.Level := savedLevel;
      ReleaseProbe(probe);
   end;
end;

(* ---- issue #97: TX test mode on a network K4 ------------------------------ *)

const
   TX_TEST_QUERY = 'TS;';

(* Whether the K4 PUSHES TS under auto-info is unverified, so it is ASKED at
  every link-up, beside the span question -- and a link-up is where the base
  forgets the last session's answer, so asking anywhere later leaves a gap. *)
procedure TRadioSocketNoReadTests.Test_TXTestAskedOnConnect_AndOnReconnect;
var
   probe: TSocketNoReadProbe;
   port: Word;
begin
   BeginTest('K4: TX test mode (TS;) is asked once the CAT link connects, and again on reconnect');

   probe := TSocketNoReadProbe.Create;
   try
      port := StartServer;
      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the CAT link came up');

      CheckTrue(WaitForReceived(TX_TEST_QUERY, 3000),
                'TS; never reached the radio -- whether it pushes TX test mode is ' +
                'unverified, so the link-up must ask (issue #97)');
      Sleep(200);    // room for a duplicate to arrive, if there were one
      CheckEquals(1, CountReceived(TX_TEST_QUERY), 'asked exactly once per link-up');

      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the second link came up');
      CheckTrue(WaitForCount(TX_TEST_QUERY, 2, 3000),
                'a reconnect did not ask again -- the radio may have entered or left ' +
                'test mode while the link was down');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

(* ---- K4 display state: what the radio's display is set to ----------------- *)

(* The display settings are ASKED at every link-up, on a line of their own
  beside #SPN;, and the line is READS ONLY.  A value on any of them would be a
  set: a client #REF freezes AutoRef (QK4 quirks section 13) and '#AR0;' resets
  it.  So besides "it was asked, each time", this asserts that NO line the
  radio heard across both link-ups carries a #REF, #REF$ or #AR value. *)
procedure TRadioSocketNoReadTests.Test_DisplayStateAskedOnConnect_ReadsOnly;
var
   probe: TSocketNoReadProbe;
   port: Word;
   i, j, k: Integer;
   line, sets: string;
   parts: TStringList;
begin
   BeginTest('K4: the display settings are asked at every link-up, and only asked');

   probe := TSocketNoReadProbe.Create;
   parts := TStringList.Create;
   try
      port := StartServer;
      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the CAT link came up');

      CheckTrue(WaitForReceived(K4_DISPLAY_QUERIES, 3000),
                'the display queries never reached the radio');
      Sleep(200);    // room for a duplicate to arrive, if there were one
      CheckEquals(1, CountReceived(K4_DISPLAY_QUERIES), 'asked exactly once per link-up');
      CheckEquals(1, CountReceived(SPAN_QUERY),
                  'and #SPN; is still a line of its own, asked once');

      probe.ConnectThroughRadio('127.0.0.1', port);
      CheckTrue(probe.IsConnected, 'precondition: the second link came up');
      CheckTrue(WaitForCount(K4_DISPLAY_QUERIES, 2, 3000),
                'a reconnect did not ask again -- the operator may have changed the ' +
                'display while the link was down');

      (* Every command on every line, split on ';'. *)
      sets := '';
      parts.Delimiter := ';';
      parts.StrictDelimiter := True;
      FLock.Enter;
      try
         for i := 0 to FReceived.Count - 1 do
            begin
            parts.DelimitedText := FReceived[i];

            for j := 0 to parts.Count - 1 do
               begin
               line := parts[j];

               (* A '#' command is a READ only when nothing follows its head
                 -- '#', letters, an optional '$'.  Every '#' TR4W sends at
                 connect is a read (#SPN; included), so there is no exception
                 list: anything after the head is a value, and a value sets. *)
               if (Length(line) > 0) and (line[1] = '#') then
                  begin
                  k := 2;

                  while (k <= Length(line)) and
                        (((line[k] >= 'A') and (line[k] <= 'Z')) or
                         ((line[k] >= 'a') and (line[k] <= 'z'))) do
                     begin
                     Inc(k);
                     end;

                  if (k <= Length(line)) and (line[k] = '$') then
                     begin
                     Inc(k);
                     end;

                  if k <= Length(line) then
                     begin
                     sets := sets + '[' + line + '] ';
                     end;
                  end;
               end;
            end;
      finally
         FLock.Leave;
      end;

      CheckEquals('', sets, 'TR4W sent a ''#'' command with a value at connect -- that SETS the ' +
                  'radio (a #REF value freezes AutoRef, #AR0 resets it)');
   finally
      parts.Free;
      ReleaseProbe(probe);
      StopServer;
   end;
end;

(* Through the REAL reading thread: the TS reply is cut in two by the network,
  and each half arrives beside other replies.  The thread joins it on the ';'
  terminator before the driver ever sees it, which is the whole claim. *)
function WaitInhibited(probe: TSocketNoReadProbe; AWant: Boolean; ATimeoutMs: Integer): Boolean;
var
   waited: Integer;
   reason: TTXInhibitReason;
begin
   waited := 0;
   Result := probe.ReadTXInhibit(reason) = AWant;

   while (not Result) and (waited <= ATimeoutMs) do
      begin
      Sleep(20);
      Inc(waited, 20);
      Result := probe.ReadTXInhibit(reason) = AWant;
      end;
end;

function WaitGreetingParsed(probe: TSocketNoReadProbe; ATimeoutMs: Integer): Boolean;
var
   waited: Integer;
begin
   waited := 0;
   Result := probe.frequency[nrVFOA] = 14000000;    (* GREETING's FA *)

   while (not Result) and (waited <= ATimeoutMs) do
      begin
      Sleep(20);
      Inc(waited, 20);
      Result := probe.frequency[nrVFOA] = 14000000;
      end;
end;

(* WAIT FOR A FREQUENCY THE READER HAS NOT PARSED YET.

  The stream in the split-read test is "FA..;TS1;FB..;" and TX inhibit is set
  the moment TS1 is parsed, which is BEFORE the FB behind it. Reading the VFO
  B frequency as soon as WaitInhibited returns therefore raced the reading
  thread: it passed when the machine was idle and failed when a build was
  running beside it (Expected 7100000 but got 0). *)
function WaitVFOBParsed(probe: TSocketNoReadProbe; AExpected: Integer;
                         ATimeoutMs: Integer): Boolean;
var
   waited: Integer;
begin
   waited := 0;
   Result := probe.frequency[nrVFOB] = AExpected;

   while (not Result) and (waited <= ATimeoutMs) do
      begin
      Sleep(20);
      Inc(waited, 20);
      Result := probe.frequency[nrVFOB] = AExpected;
      end;
end;

procedure TRadioSocketNoReadTests.Test_TXTestSplitAcrossReads_IsParsed;
var
   probe: TSocketNoReadProbe;
   reason: TTXInhibitReason;
begin
   BeginTest('K4: a TS reply split across reads and mixed with others is parsed');

   probe := TSocketNoReadProbe.Create;
   try
      probe.ConnectWithReader('127.0.0.1', StartServer);
      CheckTrue(probe.IsConnected, 'precondition: the CAT link came up');
      CheckFalse(probe.ReadTXInhibit(reason), 'precondition: not inhibited');

      (* The server's greeting is written from ITS thread and can land after
        Connect returns -- interleaved with the first push, it would cut the
        stream somewhere this test did not choose.  Wait until the reader has
        parsed it. *)
      CheckTrue(WaitGreetingParsed(probe, 3000),
                'precondition: the reading thread parsed the server''s greeting');

      PushFromRadio('FA00014100000;T');
      Sleep(150);                       (* the halves really are two reads *)
      CheckFalse(probe.ReadTXInhibit(reason), 'half a TS reply raises nothing');
      PushFromRadio('S1;FB00007100000;');

      CheckTrue(WaitInhibited(probe, True, 3000),
                'TS1, split as "T" + "S1;" between other replies, never raised TX inhibited');
      probe.ReadTXInhibit(reason);
      CheckEquals('TX test mode', string(reason), 'with the radio''s words');
      CheckEquals(14100000, probe.frequency[nrVFOA], 'the FA before it was parsed');
      CheckTrue(WaitVFOBParsed(probe, 7100000, 3000), 'and the FB after it');

      PushFromRadio('RX;FA00014200000;TS');
      Sleep(150);
      PushFromRadio('0;');
      CheckTrue(WaitInhibited(probe, False, 3000),
                'TS0, split as "TS" + "0;", never cleared TX inhibited');
   finally
      ReleaseProbe(probe);
      StopServer;
   end;
end;

procedure TRadioSocketNoReadTests.RunAllTests;
begin
   FLock := TCriticalSection.Create;
   FReceived := TStringList.Create;
   try
      Test_SendToRadio_DoesNotReadTheSocket;
      Test_IsConnected_DoesNotReadTheSocket;
      Test_SendToRadio_NotConnected_WritesNothingAndDoesNotRaise;
      Test_SendToRadio_AfterPeerHangsUp_DoesNotRaise;
      Test_FailedConnect_KeepsTheSameIOHandler;
      Test_ConnectAfterFailedConnect_ReusesTheHandler;
      Test_LinkReadsClosedWhileStillConnecting;
      Test_SpanAskedAfterConnect_WhenSpectrumStartedFirst;
      Test_SpanAskedAgainOnReconnect;
      Test_StopAndUnkey_NotConnected_LogNoError;
      Test_TXTestAskedOnConnect_AndOnReconnect;
      Test_TXTestSplitAcrossReads_IsParsed;
      Test_DisplayStateAskedOnConnect_ReadsOnly;
   finally
      StopServer;
      FReceived.Free;
      FLock.Free;
   end;
end;

end.
