unit uTestIcomTeardown;
{$I ..\..\src\tr4w.inc}

(*
  PINS THE ICOM NETWORK TRANSPORT'S TEARDOWN OWNERSHIP INVARIANT:

      A DISCONNECT THAT ORIGINATES ON AN INDY LISTENER THREAD MUST STILL
      COMPLETE -- SOCKETS FREED, LISTENER THREADS JOINED, THE RADIO TOLD.

  WHY IT TAKES A FAKE RADIO RATHER THAN A MOCK.  The defect this pins is not a
  wrong value, it is WHICH THREAD runs a routine, and that fact comes from
  TIdUDPServer.ThreadedEvent plus the OnUDPRead assignment in CreateSockets.
  Nothing reachable from outside the unit can stand in for it: the handlers, the
  sockets and the request flag are all private.  So the test brings up a real
  TIdUDPServer on the loopback interface, lets the transport handshake with it,
  and then does the one thing the radio does that used to wedge TR4W -- it sends
  an unsolicited $0005 Disconnect.

  Loopback ONLY, deliberately.  Windows Firewall does not filter the loopback
  interface, so this needs no rule and cannot raise a prompt on a CI runner.

  WHAT THE ASSERTIONS ACTUALLY PROVE, AND WHY THEY ARE IN THIS ORDER.

    * icsDisconnected is set at the END of Disconnect, AFTER DestroySockets
      returns.  So observing it proves the whole teardown ran, not merely that
      somebody assigned a state -- which matters here more than anywhere,
      because "the state says Disconnected while a bound socket and a live
      listener thread are still running" IS the 2026-09-24 IC-9700 defect.

    * the fake radio must RECEIVE a $0005 from the transport.  That send sits
      past Disconnect's resource guard, so receiving it proves the guard let the
      teardown through.  Over the whole 2026-09-24 bench log there were 14
      Disconnect calls and exactly ONE $0005: the radio went on servicing
      sessions TR4W had abandoned and refused the next handshake for ~90 s.

  HOW IT FAILS AGAINST THE DEFECT.  With the teardown performed inline on the
  listener thread, Socket.Active := False joins that listener -- from the
  listener -- so Disconnect never returns, the state is never set, and this test
  fails on its timeout.  It does NOT hang the suite: a transport that is wedged
  cannot be freed either, so the timeout path deliberately LEAKS it rather than
  blocking the run in a destructor for ever.  Said out loud because leaking in a
  test is normally wrong.

  WHAT IS NOT COVERED.  The destructor's answer to an outstanding request -- a
  reader thread asking for teardown after the timer thread has been joined and
  freed -- cannot be provoked from outside the unit: the window is inside
  Destroy.  That path is argued in the comment on Disconnect in the destructor
  and is what Lint-IcomTeardownOwner exists to keep honest.
*)

interface

uses
   Classes,
   SysUtils,
   SyncObjs,
   IdUDPServer,
   IdUDPBase,
   IdSocketHandle,
   IdGlobal,
   uTR4WTestFramework,
   uIcomNetworkTypes,
   uIcomNetworkTransport;

type
   (* A RADIO THAT ANSWERS ONLY WHEN THE TEST TELLS IT TO.

     It holds no protocol state of its own.  Everything it records is written on
     its own Indy listener thread and read on the test's thread, so a lock
     covers all of it -- including the peer address, which is a managed string
     and therefore not safe to assign across threads unguarded. *)
   TFakeIcomRadio = class(TObject)
   private
      FServer:       TIdUDPServer;
      FLock:         TCriticalSection;
      FPeerIP:       string;
      FPeerPort:     Word;
      FTransportId:  LongWord;
      FAYTs:         Integer;
      FCallers:      Integer;     (* how many different port and id pairs asked *)
      FDisconnects:  Integer;
      FGoodbyes:     string;      (* token requests by number, D for a disconnect *)
      procedure DoRead(AThread: TIdUDPListenerThread; const AData: TIdBytes;
                       ABinding: TIdSocketHandle);
      procedure SendBytes(const aBytes: TIdBytes);
      procedure SendControl(PktType: Word; SentID, RcvdID: LongWord);
      function  TransportId: LongWord;
   public
      constructor Create;
      destructor Destroy; override;
      function  Port: Word;
      function  AreYouTheres: Integer;
      function  Callers: Integer;
      function  DisconnectsReceived: Integer;
      function  Goodbyes: string;
      procedure ReplyIAmHere;
      procedure ReplyReady;
      procedure AcceptLogin;
      procedure RefuseStream;
      procedure SendDisconnect;
   end;

   TIcomTeardownTests = class(TTestCase)
   protected
      procedure Test_RadioDisconnectTearsTheTransportDown;
      procedure Test_FreeWithoutConnectingIsClean;
      procedure Test_OneCallerGoesOnAskingUntilAnswered;
      procedure Test_ARadioStillBeingAskedIsNotStuck;
      procedure Test_DisconnectLogsOutFirst;
      procedure Test_ALoginAnsweredWhileClosingIsGivenBack;
      procedure Test_ARefusedStreamIsReported;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,                    (* InterfacedRadioType *)
   uFactoryRadioBase,
   uRadioIcomBase,
   uRadioRegistry;

const
   FAKE_TOKEN    = $27249F6F;
   FAKE_RADIO_ID = $A1B2C3D4;   (* any non-zero id; the transport only echoes it *)

// ============================================================================
// TFakeIcomRadio
// ============================================================================

constructor TFakeIcomRadio.Create;
var
   binding: TIdSocketHandle;
begin
   inherited Create;

   FLock := TCriticalSection.Create;

   FServer := TIdUDPServer.Create(nil);
   FServer.ThreadedEvent := True;
   FServer.OnUDPRead := DoRead;

   binding := FServer.Bindings.Add;
   binding.IP := '127.0.0.1';
   binding.Port := 0;             (* the OS picks one; we read it back below *)

   FServer.Active := True;
end;

destructor TFakeIcomRadio.Destroy;
begin
   if FServer <> nil then
      begin
      try
         FServer.Active := False;
      except
         (* A fake radio failing to shut down must not mask the test result. *)
      end;
      FreeAndNil(FServer);
      end;

   FreeAndNil(FLock);
   inherited Destroy;
end;

function TFakeIcomRadio.Port: Word;
begin
   Result := FServer.Bindings[0].Port;
end;

procedure TFakeIcomRadio.DoRead(AThread: TIdUDPListenerThread;
                                const AData: TIdBytes; ABinding: TIdSocketHandle);
var
   pkt: TControlPacket;
   token: TTokenPacket;
begin
   if Length(AData) < SizeOf(TControlPacket) then
      begin
      Exit;
      end;

   Move(AData[0], pkt, SizeOf(TControlPacket));

   FLock.Enter;
   try
      if (pkt.PktType = ICOM_PKT_ARE_YOU_THERE) then
         begin
         Inc(FAYTs);
         if (ABinding.PeerPort <> FPeerPort) or (pkt.SentID <> FTransportId) then
            begin
            Inc(FCallers);
            end;
         end;

      FPeerIP   := ABinding.PeerIP;
      FPeerPort := ABinding.PeerPort;

      case pkt.PktType of
        ICOM_PKT_ARE_YOU_THERE:
           begin
           FTransportId := pkt.SentID;
           end;
        ICOM_PKT_DISCONNECT:
           begin
           Inc(FDisconnects);
           FGoodbyes := FGoodbyes + 'D';
           end;
        ICOM_PKT_DATA:
           begin
           if Length(AData) = SizeOf(TTokenPacket) then
              begin
              Move(AData[0], token, SizeOf(token));
              if token.Token = FAKE_TOKEN then
                 begin
                 FGoodbyes := FGoodbyes + IntToStr(token.RequestType);
                 end;
              end;
           end;
      end;
   finally
      FLock.Leave;
   end;
end;

function TFakeIcomRadio.AreYouTheres: Integer;
begin
   FLock.Enter;
   try
      Result := FAYTs;
   finally
      FLock.Leave;
   end;
end;

function TFakeIcomRadio.Callers: Integer;
begin
   FLock.Enter;
   try
      Result := FCallers;
   finally
      FLock.Leave;
   end;
end;

function TFakeIcomRadio.DisconnectsReceived: Integer;
begin
   FLock.Enter;
   try
      Result := FDisconnects;
   finally
      FLock.Leave;
   end;
end;

function TFakeIcomRadio.Goodbyes: string;
begin
   FLock.Enter;
   try
      Result := FGoodbyes;
   finally
      FLock.Leave;
   end;
end;

function TFakeIcomRadio.TransportId: LongWord;
begin
   FLock.Enter;
   try
      Result := FTransportId;
   finally
      FLock.Leave;
   end;
end;

procedure TFakeIcomRadio.SendBytes(const aBytes: TIdBytes);
var
   host: string;
   port: Word;
begin
   FLock.Enter;
   try
      host := FPeerIP;
      port := FPeerPort;
   finally
      FLock.Leave;
   end;

   if (host = '') or (port = 0) then
      begin
      Exit;
      end;

   FServer.SendBuffer(host, port, aBytes);
end;

(* ONE SEND PATH, so the replies cannot drift in how they are framed. *)
procedure TFakeIcomRadio.SendControl(PktType: Word; SentID, RcvdID: LongWord);
var
   pkt: TControlPacket;
begin
   FillChar(pkt, SizeOf(pkt), 0);
   pkt.Len     := SizeOf(TControlPacket);
   pkt.PktType := PktType;
   pkt.Seq     := 0;
   pkt.SentID  := SentID;
   pkt.RcvdID  := RcvdID;

   SendBytes(RawToBytes(pkt, SizeOf(pkt)));
end;

procedure TFakeIcomRadio.ReplyIAmHere;
begin
   SendControl(ICOM_PKT_I_AM_HERE, FAKE_RADIO_ID, TransportId);
end;

procedure TFakeIcomRadio.ReplyReady;
begin
   SendControl(ICOM_PKT_ARE_YOU_READY, FAKE_RADIO_ID, TransportId);
end;

procedure TFakeIcomRadio.AcceptLogin;
var
   pkt: TLoginResponsePacket;
begin
   FillChar(pkt, SizeOf(pkt), 0);
   pkt.Len     := SizeOf(TLoginResponsePacket);
   pkt.PktType := ICOM_PKT_DATA;
   pkt.SentID  := FAKE_RADIO_ID;
   pkt.RcvdID  := TransportId;
   pkt.Token   := FAKE_TOKEN;
   SendBytes(RawToBytes(pkt, SizeOf(pkt)));
end;

procedure TFakeIcomRadio.SendDisconnect;
begin
   SendControl(ICOM_PKT_DISCONNECT, FAKE_RADIO_ID, 0);
end;

(* What a radio that is held by another session sends after the login: its
  capabilities, then a status with an error in place of the CI-V port. *)
procedure TFakeIcomRadio.RefuseStream;
var
   caps:   TCapabilitiesPacket;
   status: TStatusPacket;
begin
   caps := Default(TCapabilitiesPacket);
   caps.Len     := SizeOf(TCapabilitiesPacket);
   caps.PktType := ICOM_PKT_DATA;
   SendBytes(RawToBytes(caps, SizeOf(caps)));

   status := Default(TStatusPacket);
   status.Len     := SizeOf(TStatusPacket);
   status.PktType := ICOM_PKT_DATA;
   status.Error   := $FFFFFFFF;
   SendBytes(RawToBytes(status, SizeOf(status)));
end;

// ============================================================================
// The tests
// ============================================================================

(* Polling rather than an event, because what is being waited for is a state a
  BACKGROUND thread reaches; there is no event to wait on and inventing one
  would mean adding production API for a test. *)
function WaitForState(transport: TIcomNetworkTransport;
                      wanted: TIcomConnectionState;
                      timeoutMs: integer): Boolean;
var
   waited: integer;
begin
   waited := 0;
   while (transport.State <> wanted) and (waited < timeoutMs) do
      begin
      Sleep(10);
      Inc(waited, 10);
      end;

   Result := transport.State = wanted;
end;

function WaitForAYT(radio: TFakeIcomRadio; timeoutMs: integer;
                    aHowMany: integer = 1): Boolean;
var
   waited: integer;
begin
   waited := 0;
   while (radio.AreYouTheres < aHowMany) and (waited < timeoutMs) do
      begin
      Sleep(10);
      Inc(waited, 10);
      end;

   Result := radio.AreYouTheres >= aHowMany;
end;

procedure TIcomTeardownTests.Test_RadioDisconnectTearsTheTransportDown;
var
   radio:     TFakeIcomRadio;
   transport: TIcomNetworkTransport;
   tornDown:  Boolean;
begin
   BeginTest('Test_RadioDisconnectTearsTheTransportDown');

   radio     := nil;
   transport := nil;
   tornDown  := False;
   try
      radio := TFakeIcomRadio.Create;

      transport := TIcomNetworkTransport.Create;
      transport.Connect('127.0.0.1', radio.Port, 'tr4wtest', 'tr4wtest');

      Check(WaitForAYT(radio, 3000),
            'the transport never sent Are You There to the fake radio -- ' +
            'loopback UDP is not working, so this test can prove nothing');

      (* Answering carries the session id the transport needs before it will
        send a disconnect of its own, which is the second assertion below. *)
      radio.ReplyIAmHere;
      Check(WaitForState(transport, icsWaitingForReady, 3000),
            'the transport did not accept I Am Here; the fake handshake is ' +
            'wrong, not the teardown');

      (* THE DEFECT, EXACTLY AS THE RADIO PRODUCES IT.  This arrives on the
        control socket's Indy listener thread. *)
      radio.SendDisconnect;

      tornDown := WaitForState(transport, icsDisconnected, 5000);
      Check(tornDown,
            'a $0005 Disconnect from the radio did not tear the transport ' +
            'down within 5 s.  icsDisconnected is set after DestroySockets ' +
            'returns, so this means the teardown never completed -- the ' +
            'classic cause is performing it on the listener thread, which ' +
            'joins itself while holding FLifecycleLock');

      Check(radio.DisconnectsReceived > 0,
            'the transport never told the radio it was leaving.  The $0005 ' +
            'send sits past Disconnect''s resource guard, so this is the ' +
            'guard refusing a teardown that still owned a socket');
   finally
      (* A WEDGED TRANSPORT IS DELIBERATELY LEAKED.  Freeing it calls
        Disconnect, which would block on the very lock the wedge is holding,
        and a test suite that hangs reports nothing at all.  The assertions
        above have already failed by this point. *)
      if tornDown then
         begin
         FreeAndNil(transport);
         end;

      FreeAndNil(radio);
   end;
end;

(* CLOSING THE CONNECTION DOES NOT END THE LOGIN. An IC-7110 kept the login 90 s
  and then ended the session that had taken its place (2026-12-28), so the
  token goes back (request 1) before the disconnect, and only once. *)
procedure TIcomTeardownTests.Test_DisconnectLogsOutFirst;
var
   radio:     TFakeIcomRadio;
   transport: TIcomNetworkTransport;
   waited:    integer;
begin
   BeginTest('Test_DisconnectLogsOutFirst');

   transport := nil;
   radio := TFakeIcomRadio.Create;
   try
      transport := TIcomNetworkTransport.Create;
      transport.Connect('127.0.0.1', radio.Port, 'tr4wtest', 'tr4wtest');
      Check(WaitForAYT(radio, 3000), 'the radio is called');
      radio.ReplyIAmHere;
      Check(WaitForState(transport, icsWaitingForReady, 3000), 'I Am Here is accepted');
      radio.ReplyReady;
      Check(WaitForState(transport, icsWaitingForLogin, 3000), 'the login is sent');
      radio.AcceptLogin;
      Check(WaitForState(transport, icsAuthenticated, 3000), 'the login is accepted');

      transport.Disconnect;
      transport.Disconnect;
      waited := 0;
      while (Pos('D', radio.Goodbyes) = 0) and (waited < 3000) do
         begin
         Sleep(10);
         Inc(waited, 10);
         end;
      CheckEquals('21D', radio.Goodbyes, 'accept the token, give it back, disconnect');
   finally
      FreeAndNil(transport);
      FreeAndNil(radio);
   end;
end;

(* The radio's answer to the login, 100 ms after Disconnect was called. *)
type
   TLateLogin = class(TThread)
   private
      FRadio: TFakeIcomRadio;
   protected
      procedure Execute; override;
   public
      constructor Create(aRadio: TFakeIcomRadio);
   end;

constructor TLateLogin.Create(aRadio: TFakeIcomRadio);
begin
   FRadio := aRadio;
   inherited Create(False);
end;

procedure TLateLogin.Execute;
begin
   Sleep(100);
   FRadio.AcceptLogin;
end;

(* The login is sent, Disconnect begins, and only then does the radio accept.
  The token must be given back, never acknowledged, and before the goodbye. *)
procedure TIcomTeardownTests.Test_ALoginAnsweredWhileClosingIsGivenBack;
var
   radio:     TFakeIcomRadio;
   transport: TIcomNetworkTransport;
   late:      TLateLogin;
   waited:    integer;
begin
   BeginTest('Test_ALoginAnsweredWhileClosingIsGivenBack');

   transport := nil;
   late := nil;
   radio := TFakeIcomRadio.Create;
   try
      transport := TIcomNetworkTransport.Create;
      transport.Connect('127.0.0.1', radio.Port, 'tr4wtest', 'tr4wtest');
      Check(WaitForAYT(radio, 3000), 'the radio is called');
      radio.ReplyIAmHere;
      Check(WaitForState(transport, icsWaitingForReady, 3000), 'I Am Here is accepted');
      radio.ReplyReady;
      Check(WaitForState(transport, icsWaitingForLogin, 3000), 'the login is sent');

      late := TLateLogin.Create(radio);
      transport.Disconnect;
      waited := 0;
      while (Pos('D', radio.Goodbyes) = 0) and (waited < 3000) do
         begin
         Sleep(10);
         Inc(waited, 10);
         end;
      CheckEquals('1D', radio.Goodbyes, 'give the token back, disconnect');
   finally
      if late <> nil then
         begin
         late.WaitFor;
         end;
      FreeAndNil(late);
      FreeAndNil(transport);
      FreeAndNil(radio);
   end;
end;

(* The cheap half of the same lifetime: a transport that never connected owns a
  running timer thread and nothing else, and must still destruct.  This is what
  breaks first if the timer thread ever stops being joined before the sockets
  it can touch are freed. *)
procedure TIcomTeardownTests.Test_FreeWithoutConnectingIsClean;
var
   transport: TIcomNetworkTransport;
begin
   BeginTest('Test_FreeWithoutConnectingIsClean');

   transport := TIcomNetworkTransport.Create;
   try
      Check(transport.State = icsDisconnected,
            'a fresh transport should report Disconnected');

      (* Idempotent on resources: there are none, so this must return at once. *)
      transport.Disconnect;
      Check(transport.State = icsDisconnected,
            'Disconnect on a fresh transport changed its state');
   finally
      FreeAndNil(transport);
   end;

   Check(True, 'the transport destructed without blocking');
end;

(* A RADIO THAT DOES NOT ANSWER AT ONCE IS ASKED AGAIN BY THE SAME CALLER, AT
  AN EVEN PACE. An IC-7110 on WiFi appears to ignore a new caller while it
  still holds an old session (2026-12-28), so the socket and the id must stay
  the same until it answers. Five calls take 2 s now; with the doubling wait
  that stood here the fifth came after 7.5 s. *)
procedure TIcomTeardownTests.Test_OneCallerGoesOnAskingUntilAnswered;
var
   radio:     TFakeIcomRadio;
   transport: TIcomNetworkTransport;
begin
   BeginTest('Test_OneCallerGoesOnAskingUntilAnswered');

   transport := nil;
   radio := TFakeIcomRadio.Create;
   try
      transport := TIcomNetworkTransport.Create;
      transport.Connect('127.0.0.1', radio.Port, 'tr4wtest', 'tr4wtest');

      Check(WaitForAYT(radio, 5000, 5), 'five calls within 5 s, evenly spaced');
      CheckEquals(1, radio.Callers, 'all from one port with one id');
      Check(transport.State = icsWaitingForHere, 'and it is still waiting');

      radio.ReplyIAmHere;
      Check(WaitForState(transport, icsWaitingForReady, 3000),
            'an answer to a later call is taken as an answer to the first');
   finally
      FreeAndNil(transport);
      FreeAndNil(radio);
   end;
end;

(* The polling thread drops a connection whose handshake stands still. Not
  while the transport is still asking: the drop would make it a new caller. *)
procedure TIcomTeardownTests.Test_ARadioStillBeingAskedIsNotStuck;
var
   fake: TFakeIcomRadio;
   ro:   TFactoryRadioBase;
begin
   BeginTest('Test_ARadioStillBeingAskedIsNotStuck');

   ro := nil;
   fake := TFakeIcomRadio.Create;
   try
      ro := uRadioRegistry.CreateInstanceForLink(IC7610, rlNetwork);
      Check(ro is TIcomRadio, 'an IC-7610 on the network');
      ro.radioAddress := '127.0.0.1';
      ro.radioPort := fake.Port;
      ro.ApplyNetworkCredentials('tr4wtest', 'tr4wtest');

      ro.Connect;
      Check(WaitForAYT(fake, 3000), 'it asks');
      CheckFalse(ro.CanRecycleOnStuckHandshake, 'still asking: leave it alone');

      fake.ReplyIAmHere;
      Check(WaitForState(TIcomRadio(ro).NetworkTransport, icsWaitingForReady, 3000),
            'the radio answered');
      Check(ro.CanRecycleOnStuckHandshake, 'after an answer, one that stands still is dropped');
   finally
      if ro <> nil then
         begin
         ro.Disconnect;
         end;
      FreeAndNil(ro);
      FreeAndNil(fake);
   end;
end;

(* A radio that takes the login and refuses the stream is not merely gone: the
  operator is told, and it is asked again every 5 s at most. *)
procedure TIcomTeardownTests.Test_ARefusedStreamIsReported;
var
   fake:      TFakeIcomRadio;
   ro:        TFactoryRadioBase;
   transport: TIcomNetworkTransport;
begin
   BeginTest('Test_ARefusedStreamIsReported');

   ro := nil;
   fake := TFakeIcomRadio.Create;
   try
      ro := uRadioRegistry.CreateInstanceForLink(IC7610, rlNetwork);
      ro.radioAddress := '127.0.0.1';
      ro.radioPort := fake.Port;
      ro.ApplyNetworkCredentials('tr4wtest', 'tr4wtest');

      ro.Connect;
      transport := TIcomRadio(ro).NetworkTransport;
      Check(WaitForAYT(fake, 3000), 'it asks');
      fake.ReplyIAmHere;
      Check(WaitForState(transport, icsWaitingForReady, 3000), 'answered');
      fake.ReplyReady;
      Check(WaitForState(transport, icsWaitingForLogin, 3000), 'the login is sent');
      fake.AcceptLogin;
      Check(WaitForState(transport, icsAuthenticated, 3000), 'the login is accepted');
      CheckEquals('', ro.TakeLinkRefusal, 'nothing is refused yet');

      fake.RefuseStream;
      Check(WaitForState(transport, icsDisconnected, 5000), 'the try is over');
      Check(ro.TakeLinkRefusal <> '', 'and it is a refusal');
      CheckEquals('', ro.TakeLinkRefusal, 'told once');
      CheckEquals('Radio not ready', ro.LinkRefusalCondition, 'the panel');
      Check(Pos('may be using it', ro.LinkRefusalNotice('')) > 0, 'the notice names no certain cause');
      CheckEquals(5000, ro.LinkRefusalRetryMs, 'the longest wait between tries');
   finally
      if ro <> nil then
         begin
         ro.Disconnect;
         end;
      FreeAndNil(ro);
      FreeAndNil(fake);
   end;
end;

procedure TIcomTeardownTests.RunAllTests;
begin
   Test_FreeWithoutConnectingIsClean;
   Test_OneCallerGoesOnAskingUntilAnswered;
   Test_ARadioStillBeingAskedIsNotStuck;
   Test_RadioDisconnectTearsTheTransportDown;
   Test_DisconnectLogsOutFirst;
   Test_ALoginAnsweredWhileClosingIsGivenBack;
   Test_ARefusedStreamIsReported;
end;

initialization
   RegisterSuite(TIcomTeardownTests.Create('IcomTeardown'));

end.
