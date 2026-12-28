unit uTestTCIRefusal;
{$I ..\..\src\tr4w.inc}

(* A SERVER THAT ACCEPTS THE CONNECTION AND CLOSES IT WITH A REASON (issue 539).

  A TCI server without a radio session answers the WebSocket handshake with 101
  and at once sends a close frame, code 1008, text "no active session". TR4W
  used to drop the reason, log "connected" every second and try again every
  second. These cases pin the road the reason now travels:

     close frame -> WSParseClosePayload -> TWebSocketClient.OnPeerClose
        -> TTCIRadio -> TFactoryRadioBase.TakeLinkRefusal
        -> TRadioLinkRetry (once per reason, a growing wait)
        -> LinkRefusalNotice (the text the operator reads)

  NO TEST HERE SLEEPS FOR A SET TIME. Everything on a socket is waited for with
  a deadline (the loopback suite's pattern): a slow machine takes longer, it
  does not fail. The server is TR4W's own WebSocket server on loopback, in a
  port range of its own. Nothing here touches a real TCI server. *)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uWebSocketFraming, uWebSocketClient,
   uWebSocketServer, uRadioLinkRetry, uRadioTCI;

type
   TTCIRefusalTests = class(TTestCase)
   private
      FServer:        TWebSocketServer;
      FPort:          integer;
      FRefuseCode:    integer;      // what the server's greeter does on open
      FRefuseText:    string;
      FGreeting:      string;       // text sent on open instead of a close
      FLastSession:   TWSServerSession;
      FClient:        TWebSocketClient;
      FClientCode:    integer;
      FClientText:    string;
      FClientEvents:  integer;
      FClientDropped: integer;

      procedure ServerOpened(Session: TWSServerSession);
      function  StartServer: boolean;
      procedure StopServer;
      procedure ClientPeerClose(Code: integer; const Text: string);
      procedure ClientDropped;
      function  WaitForClientEvents(Want: integer): boolean;
      function  WaitForNoLink(r: TTCIRadio): boolean;
      function  WaitForReady(r: TTCIRadio): boolean;
      function  WaitForRefusal(r: TTCIRadio; out Reason: string): boolean;
   protected
      (* the payload parser *)
      procedure Test_CloseParser_Empty;
      procedure Test_CloseParser_OneByte;
      procedure Test_CloseParser_CodeOnly;
      procedure Test_CloseParser_CodeAndText;
      procedure Test_CloseParser_BadUtf8;
      procedure Test_CloseParser_TooLong;
      procedure Test_CloseParser_ControlCharactersAreDropped;
      (* the WebSocket client keeps what it was told *)
      procedure Test_ClientKeepsCodeAndText;
      procedure Test_ClientSimpleDropHasNoReason;
      (* the radio *)
      procedure Test_RefusedAtConnectIsReported;
      procedure Test_RefusalWithNoTextNamesTheCode;
      procedure Test_ReasonIsTakenOnce;
      procedure Test_DroppedMidSessionIsNotARefusal;
      procedure Test_ConnectedIsSaidOnlyWhenTheServerTalks;
      (* the retry object *)
      procedure Test_WaitGrowsToTheCeiling;
      procedure Test_ReasonReportedOncePerDistinctReason;
      procedure Test_ChangedReasonReportsTheEndedOne;
      procedure Test_LinkUpResetsTheWaitAndEndsTheRun;
      procedure Test_NormalDropRetriesAtOneSecond;
      procedure Test_RefusalNeverLowersTheAuthWait;
      (* what the operator reads *)
      procedure Test_NoticeNamesTheRadioAndTheServersText;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   PORT_FIRST = 55781;
   PORT_LAST  = 55790;
   WAIT_MS    = 10000;
   INITIAL_MS = 1000;
   MAX_MS     = 30000;
   AUTH_MS    = 60000;
   REFUSED_MS = 15000;

type
   (* A TTCIRadio that can say what it has heard, with no radio behind it. *)
   TRefusalProbe = class(TTCIRadio)
   public
      function HeardServer: boolean;
      procedure PeerClosed(Code: integer; const Text: string);
      procedure BecomeReady;
   end;

function TRefusalProbe.HeardServer: boolean;
begin
   Result := FHeardServer;
end;

procedure TRefusalProbe.PeerClosed(Code: integer; const Text: string);
begin
   WSPeerClose(Code, Text);
end;

procedure TRefusalProbe.BecomeReady;
begin
   WSText('ready;');
end;

function NewRetry: TRadioLinkRetry;
begin
   Result := TRadioLinkRetry.Create(INITIAL_MS, MAX_MS, AUTH_MS, REFUSED_MS);
end;

function Payload(const Bytes: array of Byte): TBytes;
var
   i: integer;
begin
   SetLength(Result, Length(Bytes));
   for i := 0 to High(Bytes) do
      begin
      Result[i] := Bytes[i];
      end;
end;

function PayloadOf(Code: integer; const Text: string): TBytes;
var
   t: TBytes;
   i: integer;
begin
   t := WSStringToUtf8Bytes(Text);
   SetLength(Result, 2 + Length(t));
   Result[0] := (Code shr 8) and $FF;
   Result[1] := Code and $FF;
   for i := 0 to High(t) do
      begin
      Result[2 + i] := t[i];
      end;
end;

{ ------------------------------------------------------------ plumbing ----- }

procedure TTCIRefusalTests.ServerOpened(Session: TWSServerSession);
begin
   FLastSession := Session;
   if FRefuseCode <> 0 then
      begin
      Session.CloseWithReason(FRefuseCode, FRefuseText);
      end
   else if FGreeting <> '' then
      begin
      Session.SendText(FGreeting);
      end;
end;

function TTCIRefusalTests.StartServer: boolean;
var
   p: integer;
begin
   FRefuseCode := 0;
   FRefuseText := '';
   FGreeting := '';
   FLastSession := nil;
   FServer := TWebSocketServer.Create;
   FServer.OnSessionOpened := ServerOpened;
   Result := False;
   for p := PORT_FIRST to PORT_LAST do
      begin
      if FServer.Start(p, False) then
         begin
         FPort := p;
         Result := True;
         Exit;
         end;
      end;
end;

procedure TTCIRefusalTests.StopServer;
begin
   if Assigned(FServer) then
      begin
      FServer.Stop;
      FreeAndNil(FServer);
      end;
end;

procedure TTCIRefusalTests.ClientPeerClose(Code: integer; const Text: string);
begin
   FClientCode := Code;
   FClientText := Text;
   Inc(FClientEvents);
end;

procedure TTCIRefusalTests.ClientDropped;
begin
   Inc(FClientDropped);
end;

function TTCIRefusalTests.WaitForClientEvents(Want: integer): boolean;
var
   deadline: QWord;
begin
   deadline := GetTickCount64 + WAIT_MS;
   while (GetTickCount64 < deadline) and (FClientDropped < Want) do
      begin
      Sleep(10);
      end;
   Result := FClientDropped >= Want;
end;

function TTCIRefusalTests.WaitForNoLink(r: TTCIRadio): boolean;
var
   deadline: QWord;
begin
   deadline := GetTickCount64 + WAIT_MS;
   while (GetTickCount64 < deadline) and r.IsConnected do
      begin
      Sleep(10);
      end;
   Result := not r.IsConnected;
end;

function TTCIRefusalTests.WaitForReady(r: TTCIRadio): boolean;
var
   deadline: QWord;
begin
   deadline := GetTickCount64 + WAIT_MS;
   while (GetTickCount64 < deadline) and (not r.IsOperational) do
      begin
      Sleep(10);
      end;
   Result := r.IsOperational;
end;

(* The reason is stored before the link is dropped, so once the link is down it
  is there; this still polls, because "down" is seen from another thread. *)
function TTCIRefusalTests.WaitForRefusal(r: TTCIRadio; out Reason: string): boolean;
var
   deadline: QWord;
begin
   Reason := '';
   deadline := GetTickCount64 + WAIT_MS;
   while (GetTickCount64 < deadline) and (Reason = '') do
      begin
      Reason := r.TakeLinkRefusal;
      if Reason = '' then
         begin
         Sleep(10);
         end;
      end;
   Result := Reason <> '';
end;

{ --------------------------------------------------------- the parser ------ }

procedure TTCIRefusalTests.Test_CloseParser_Empty;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_Empty');
   CheckFalse(WSParseClosePayload(nil, code, text), 'an empty payload carries no code');
   CheckEquals(0, code, 'code 0');
   CheckEquals('', text, 'no text');
end;

procedure TTCIRefusalTests.Test_CloseParser_OneByte;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_OneByte');
   CheckFalse(WSParseClosePayload(Payload([$03]), code, text), 'one byte is not a code');
   CheckEquals(0, code, 'code 0');
   CheckEquals('', text, 'no text');
end;

procedure TTCIRefusalTests.Test_CloseParser_CodeOnly;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_CodeOnly');
   CheckTrue(WSParseClosePayload(Payload([$03, $F0]), code, text), 'two bytes are a code');
   CheckEquals(1008, code, 'big-endian 1008');
   CheckEquals('', text, 'and no text');
end;

procedure TTCIRefusalTests.Test_CloseParser_CodeAndText;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_CodeAndText');
   CheckTrue(WSParseClosePayload(PayloadOf(1008, 'no active session'), code, text), 'parsed');
   CheckEquals(1008, code, 'the code');
   CheckEquals('no active session', text, 'the server''s own text, as sent');
end;

procedure TTCIRefusalTests.Test_CloseParser_BadUtf8;
var
   code: integer;
   text: string;
   i:    integer;
begin
   BeginTest('Test_CloseParser_BadUtf8');
   CheckTrue(WSParseClosePayload(Payload([$03, $F0, $FF, $FE, $80, Ord('o'), Ord('k')]), code, text),
             'bad UTF-8 does not stop the code being read');
   CheckEquals(1008, code, 'the code');
   CheckTrue(Pos('ok', text) > 0, 'the valid part survives');
   for i := 1 to Length(text) do
      begin
      CheckTrue((Ord(text[i]) >= 32) and (Ord(text[i]) <> 127), 'no control character in the result');
      end;
end;

procedure TTCIRefusalTests.Test_CloseParser_TooLong;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_TooLong');
   CheckTrue(WSParseClosePayload(PayloadOf(1008, StringOfChar('a', 5000)), code, text), 'parsed');
   CheckEquals(WS_CLOSE_TEXT_MAX, Length(text), 'the text is cut to the cap');
end;

procedure TTCIRefusalTests.Test_CloseParser_ControlCharactersAreDropped;
var
   code: integer;
   text: string;
begin
   BeginTest('Test_CloseParser_ControlCharactersAreDropped');
   CheckTrue(WSParseClosePayload(PayloadOf(1008, 'a' + #10 + 'b' + #0 + 'c' + #27 + '[0m'), code, text), 'parsed');
   CheckEquals('abc[0m', text, 'newline, NUL and ESC are gone; the rest is plain text');
end;

{ ---------------------------------------------------- the client ----------- }

procedure TTCIRefusalTests.Test_ClientKeepsCodeAndText;
begin
   BeginTest('Test_ClientKeepsCodeAndText');
   if not StartServer then
      begin
      Check(False, 'no free loopback port in the test range');
      Exit;
      end;
   FRefuseCode := 1008;
   FRefuseText := 'no active session';
   FClientEvents := 0;
   FClientDropped := 0;
   FClient := TWebSocketClient.Create;
   try
      FClient.OnPeerClose := ClientPeerClose;
      FClient.OnDisconnected := ClientDropped;
      CheckTrue(FClient.Connect('127.0.0.1', FPort), 'the handshake itself succeeds');
      CheckTrue(WaitForClientEvents(1), 'the link is dropped');
      CheckTrue(FClient.PeerClosed, 'the client knows the peer closed it');
      CheckEquals(1008, FClient.CloseCode, 'the code kept');
      CheckEquals('no active session', FClient.CloseText, 'the text kept');
      CheckEquals(1, FClientEvents, 'OnPeerClose fired once');
      CheckEquals(1008, FClientCode, 'with the code');
      CheckEquals('no active session', FClientText, 'and the text');
      CheckEquals(1, FClientDropped, 'OnDisconnected fired exactly once, after it');
   finally
      FClient.OnPeerClose := nil;
      FClient.OnDisconnected := nil;
      FreeAndNil(FClient);
      StopServer;
   end;
end;

procedure TTCIRefusalTests.Test_ClientSimpleDropHasNoReason;
begin
   BeginTest('Test_ClientSimpleDropHasNoReason');
   if not StartServer then
      begin
      Check(False, 'no free loopback port in the test range');
      Exit;
      end;
   FClientEvents := 0;
   FClientDropped := 0;
   FClient := TWebSocketClient.Create;
   try
      FClient.OnPeerClose := ClientPeerClose;
      FClient.OnDisconnected := ClientDropped;
      CheckTrue(FClient.Connect('127.0.0.1', FPort), 'connected');
      (* The server stops without a close frame of its own choosing: a link
        that simply drops. *)
      StopServer;
      CheckTrue(WaitForClientEvents(1), 'the drop is noticed');
      CheckEquals(0, FClientEvents, 'no peer-close event for a plain drop');
      CheckEquals(0, FClient.CloseCode, 'no code');
      CheckEquals('', FClient.CloseText, 'no text');
   finally
      FClient.OnPeerClose := nil;
      FClient.OnDisconnected := nil;
      FreeAndNil(FClient);
      StopServer;
   end;
end;

{ ---------------------------------------------------- the radio ------------ }

procedure TTCIRefusalTests.Test_RefusedAtConnectIsReported;
var
   r:      TRefusalProbe;
   reason: string;
begin
   BeginTest('Test_RefusedAtConnectIsReported');
   if not StartServer then
      begin
      Check(False, 'no free loopback port in the test range');
      Exit;
      end;
   FRefuseCode := 1008;
   FRefuseText := 'no active session';
   r := TRefusalProbe.Create;
   try
      r.radioAddress := '127.0.0.1';
      r.radioPort := FPort;
      CheckEquals(0, r.Connect, 'the socket opens: the server answered 101');
      CheckTrue(WaitForNoLink(r), 'and the server then closes it');
      CheckTrue(WaitForRefusal(r, reason), 'the radio holds the reason');
      CheckEquals('no active session', reason, 'the server''s text, as sent');
      CheckFalse(r.IsOperational, 'never operational');
      CheckFalse(r.HeardServer, 'the server never spoke, so "connected" was never said');
   finally
      r.Disconnect;
      r.Free;
      StopServer;
   end;
end;

procedure TTCIRefusalTests.Test_RefusalWithNoTextNamesTheCode;
var
   r: TRefusalProbe;
begin
   BeginTest('Test_RefusalWithNoTextNamesTheCode');
   r := TRefusalProbe.Create;
   try
      r.PeerClosed(1008, '');
      CheckEquals('code 1008', r.TakeLinkRefusal, 'the code stands in for missing text');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_ReasonIsTakenOnce;
var
   r: TRefusalProbe;
begin
   BeginTest('Test_ReasonIsTakenOnce');
   r := TRefusalProbe.Create;
   try
      CheckEquals('', r.TakeLinkRefusal, 'nothing before a close');
      r.PeerClosed(1008, 'no active session');
      CheckEquals('no active session', r.TakeLinkRefusal, 'the reason');
      CheckEquals('', r.TakeLinkRefusal, 'and then it is cleared');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_DroppedMidSessionIsNotARefusal;
var
   r: TRefusalProbe;
begin
   BeginTest('Test_DroppedMidSessionIsNotARefusal');
   r := TRefusalProbe.Create;
   try
      r.BecomeReady;
      r.PeerClosed(1001, 'going away');
      CheckEquals('', r.TakeLinkRefusal, 'a close after ready; is an ordinary end, not a refusal');
   finally
      r.Free;
   end;
   (* And over a real socket, so the order of events is the real one. *)
   if not StartServer then
      begin
      Check(False, 'no free loopback port in the test range');
      Exit;
      end;
   FGreeting := 'ready;';
   r := TRefusalProbe.Create;
   try
      r.radioAddress := '127.0.0.1';
      r.radioPort := FPort;
      CheckEquals(0, r.Connect, 'connected');
      CheckTrue(WaitForReady(r), 'the server said ready;');
      FLastSession.CloseWithReason(1001, 'going away');
      CheckTrue(WaitForNoLink(r), 'the server closes the good session');
      CheckEquals('', r.TakeLinkRefusal, 'no refusal is recorded');
   finally
      r.Disconnect;
      r.Free;
      StopServer;
   end;
end;

procedure TTCIRefusalTests.Test_ConnectedIsSaidOnlyWhenTheServerTalks;
var
   r: TRefusalProbe;
begin
   BeginTest('Test_ConnectedIsSaidOnlyWhenTheServerTalks');
   r := TRefusalProbe.Create;
   try
      CheckFalse(r.HeardServer, 'a new radio has heard nothing');
      r.PeerClosed(1008, 'no active session');
      CheckFalse(r.HeardServer, 'a close frame is not the server talking');
      r.BecomeReady;
      CheckTrue(r.HeardServer, 'the first command is');
   finally
      r.Free;
   end;
end;

{ ---------------------------------------------------- the retry object ----- }

procedure TTCIRefusalTests.Test_WaitGrowsToTheCeiling;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
begin
   BeginTest('Test_WaitGrowsToTheCeiling');
   r := NewRetry;
   try
      CheckEquals(1000, r.DelayMs, 'starts at one second');
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(2000, r.DelayMs, 'doubles');
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(4000, r.DelayMs, 'doubles');
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(8000, r.DelayMs, 'doubles');
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(15000, r.DelayMs, 'stops at the ceiling');
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(15000, r.DelayMs, 'and stays there');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_ReasonReportedOncePerDistinctReason;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
   i:      integer;
begin
   BeginTest('Test_ReasonReportedOncePerDistinctReason');
   r := NewRetry;
   try
      CheckTrue(r.NoteRefused('no active session', endedR, endedN), 'the first is reported');
      CheckEquals(0, endedN, 'nothing ended before it');
      for i := 2 to 20 do
         begin
         CheckFalse(r.NoteRefused('no active session', endedR, endedN), 'a repeat is not reported');
         end;
      CheckEquals(20, r.RefusalTries, 'twenty tries counted');
      CheckEquals('no active session', r.RefusalReason, 'the reason standing');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_ChangedReasonReportsTheEndedOne;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
begin
   BeginTest('Test_ChangedReasonReportsTheEndedOne');
   r := NewRetry;
   try
      r.NoteRefused('no active session', endedR, endedN);
      r.NoteRefused('no active session', endedR, endedN);
      r.NoteRefused('no active session', endedR, endedN);
      CheckTrue(r.NoteRefused('server busy', endedR, endedN), 'a different reason is reported');
      CheckEquals('no active session', endedR, 'with the one it replaced');
      CheckEquals(3, endedN, 'and how many tries that one refused');
      CheckEquals(1, r.RefusalTries, 'the new run starts at one');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_LinkUpResetsTheWaitAndEndsTheRun;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
begin
   BeginTest('Test_LinkUpResetsTheWaitAndEndsTheRun');
   r := NewRetry;
   try
      r.NoteRefused('no active session', endedR, endedN);
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(4000, r.DelayMs, 'grown');
      CheckEquals(2, r.RefusalTries, 'two tries refused, readable before link up');
      r.NoteLinkUp;
      CheckEquals(1000, r.DelayMs, 'a good session puts the wait back to one second');
      CheckEquals(0, r.RefusalTries, 'the run has ended');
      CheckEquals('', r.RefusalReason, 'no reason stands');
      CheckTrue(r.NoteRefused('no active session', endedR, endedN), 'the same reason later is reported afresh');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_NormalDropRetriesAtOneSecond;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
begin
   BeginTest('Test_NormalDropRetriesAtOneSecond');
   r := NewRetry;
   try
      r.NoteRefused('no active session', endedR, endedN);
      r.NoteRefused('no active session', endedR, endedN);
      r.NoteLinkUp;
      r.NoteLinkDropped;
      CheckEquals(1000, r.DelayMs, 'a drop in the middle of a session retries at one second');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.Test_RefusalNeverLowersTheAuthWait;
var
   r:      TRadioLinkRetry;
   endedR: string;
   endedN: integer;
begin
   BeginTest('Test_RefusalNeverLowersTheAuthWait');
   r := NewRetry;
   try
      r.NoteAuthRejected;
      r.NoteRefused('no active session', endedR, endedN);
      CheckEquals(AUTH_MS, r.DelayMs, 'a refusal does not shorten a password wait');
   finally
      r.Free;
   end;
end;

{ ---------------------------------------------------- what the operator sees }

procedure TTCIRefusalTests.Test_NoticeNamesTheRadioAndTheServersText;
var
   r: TRadioLinkRetry;
   tci: TTCIRadio;
begin
   BeginTest('Test_NoticeNamesTheRadioAndTheServersText');
   tci := TTCIRadio.Create;
   try
      CheckEquals('the server closed the connection: no active session',
                  tci.LinkRefusalNotice('no active session'),
                  'the server''s text, as sent');
      CheckEquals('Closed by server', tci.LinkRefusalCondition, 'the panel');
      CheckEquals(15000, tci.LinkRefusalRetryMs, 'the longest wait');
   finally
      tci.Free;
   end;
   (* "Goes away when the link works": the panel is cleared by
     ClearRadioLinkFailure at link up, which is gated on the retry object's
     run ending. The run ending is what is asserted here. *)
   r := NewRetry;
   try
      r.NoteLinkUp;
      CheckEquals(0, r.RefusalTries, 'no refusal stands after a good session');
   finally
      r.Free;
   end;
end;

procedure TTCIRefusalTests.RunAllTests;
begin
   Test_CloseParser_Empty;
   Test_CloseParser_OneByte;
   Test_CloseParser_CodeOnly;
   Test_CloseParser_CodeAndText;
   Test_CloseParser_BadUtf8;
   Test_CloseParser_TooLong;
   Test_CloseParser_ControlCharactersAreDropped;
   Test_ClientKeepsCodeAndText;
   Test_ClientSimpleDropHasNoReason;
   Test_RefusedAtConnectIsReported;
   Test_RefusalWithNoTextNamesTheCode;
   Test_ReasonIsTakenOnce;
   Test_DroppedMidSessionIsNotARefusal;
   Test_ConnectedIsSaidOnlyWhenTheServerTalks;
   Test_WaitGrowsToTheCeiling;
   Test_ReasonReportedOncePerDistinctReason;
   Test_ChangedReasonReportsTheEndedOne;
   Test_LinkUpResetsTheWaitAndEndsTheRun;
   Test_NormalDropRetriesAtOneSecond;
   Test_RefusalNeverLowersTheAuthWait;
   Test_NoticeNamesTheRadioAndTheServersText;
end;

end.
