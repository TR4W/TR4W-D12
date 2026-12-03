unit uTestRotatorFactory;
{$I ..\..\src\tr4w.inc}

{
  The rotator factory, pinned against the code it replaces.

  WHY THESE ARE BYTE COMPARISONS.  This is a port, not a rewrite: LOGSTUFF's
  `case ActiveRotatorType of` produced specific bytes for each rotator, and the
  factory has to produce exactly those.  "Behaviour preserving" is a claim to be
  CHECKED -- the radio factory's RIT swap looked obviously equivalent and was
  not, and only comparing both directions caught it -- so every frame here is
  asserted against the legacy format spelled out again in the test.

  The legacy formats, from LOGSTUFF.RotorControl:

      OrionRotator     '#%03u'#$D
      DCU1Rotator      'AP1%03u;AM1;'
      YaesuRotator     'M%03u'#$D
      AlfaSpidRotator  'W%03u0'#01, heading+360, then 13 bytes with
                       [11]=$2F and [12]=$20
      PSTRotator       handled before the case -- UDP, azimuth as text

  A driver needs no port to test: the base takes a send closure, so the frames
  are captured in a buffer.  That is the point of the abstract transport, and it
  is why a bench is not needed to know the bytes are right.
}

interface

uses
   SysUtils, SyncObjs, IdContext, uRadioConfigStore, uTR4WTestFramework;

type
   TRotatorFactoryTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      function Frame(const aId: string; const aAzimuth: integer): TBytes;
      function FrameText(const aId: string; const aAzimuth: integer): string;

      procedure Test_AllRotatorsAreRegistered;
      procedure Test_RotatorTypeCommandUsesRegistry;
      procedure Test_RCFMoveFrames;
      procedure Test_RT21MoveAndReplies;
      procedure Test_RT21TCPProbeAndTurn;
      procedure Test_RT21FindWithOneClientController;
      procedure Test_ReconfigureKeepsAnUnchangedRotator;
      procedure Test_RT21TurnDroppedNoticeWording;
      procedure Test_RT21DropDuringFindIsShownAndNotReplayed;
      procedure Test_RT21DisconnectRecoversWithoutReplay;
      function StartTCPRotator(const aStore: TRadioConfigStore; aPort: word): TRotatorDefinition;
      function WaitForDrops(aCount: integer): boolean;
      function PumpUntilHeading(aHeading: integer): boolean;
      function FramesSeen: string;
      procedure Test_ActiveRotatorEndpointKey;
      procedure Test_LegacyRotatorTypeTcpStillLoads;
      function ExpectMove(const aFrame: string): boolean;
      procedure Test_YaesuMatchesTheLegacyFormat;
      procedure Test_OrionMatchesTheLegacyFormat;
      procedure Test_DCU1SendsTargetAndStartTogether;
      procedure Test_AlfaSpidFrameIsThirteenBytes;
      procedure Test_AlfaSpidAddsThreeSixtyLikeTheLegacyCode;
      procedure Test_PSTRotatorIsTextAndNotSerial;
      procedure Test_AzimuthIsNormalisedOnce;
      procedure Test_SerialProfiles;
      procedure CheckSerialProfile(const aId: string; aBaud: integer; aBits: byte);
      procedure Test_UnknownRotatorIsNilNotAnException;
      procedure Test_StopIsRefusedWhenNotSupported;
   private
      FRT21Move: TEvent;
      FRT21MoveFrame: string;
      FRT21Identity: string;
      FRT21Status: string;
      FRT21Connects: LongInt;
      (* Every motion frame the fixture received, '|'-separated, when
        FRT21Lock is assigned; and a request to hang up on the next command. *)
      FRT21Lock: TCriticalSection;
      FRT21Frames: string;
      FRT21HangUp: LongInt;
      procedure RT21Connected(aContext: TIdContext);
      procedure RT21Exchange(aContext: TIdContext);
   end;

implementation

uses
   IdGlobal,
   IdTCPServer,
   uRT21Protocol,
   uRT21Discovery,
   uRT21TCP,
   uSettingsModel,
   uJSON,
   Forms,          (* Application.ProcessMessages -- runs a queued drop notice *)
   uRotatorControl,
   uRotatorBase,
   uRotatorRegistry,
   uRotatorYaesu,
   uRotatorOrion,
   uRotatorDCU1,
   uRotatorAlfaSpid,
   uRotatorPSTRotator;

type
   // The wire, captured. An OBJECT rather than an anonymous method over a
   // global: TRotatorSendProc is a method pointer now, and a probe object is
   // what the production side does too (TLiveRotator.SendBytes). One fewer
   // difference between how the test drives a driver and how the program does.
   TWireProbe = class
   public
      bytes: TBytes;
      procedure Send(const aBytes: TBytes);
   end;

procedure TWireProbe.Send(const aBytes: TBytes);
begin
   bytes := aBytes;
end;

function TRotatorFactoryTests.Frame(const aId: string; const aAzimuth: integer): TBytes;
var
   r: TRotatorBase;
   probe: TWireProbe;
begin
   probe := TWireProbe.Create;
   try
   r := CreateRotator(aId, probe.Send);
   try
      if r <> nil then
         begin
         r.TurnTo(aAzimuth);
         end;
   finally
      r.Free;
   end;
      Result := probe.bytes;
   finally
      probe.Free;
   end;
end;

function TRotatorFactoryTests.FrameText(const aId: string; const aAzimuth: integer): string;
var
   b: TBytes;
   i: integer;
begin
   Result := '';
   b := Frame(aId, aAzimuth);
   for i := 0 to High(b) do
      begin
      Result := Result + Char(b[i]);
      end;
end;

procedure TRotatorFactoryTests.Test_AllRotatorsAreRegistered;
begin
   BeginTest('all rotator drivers self-register');
   // THE ONE HAZARD OF SELF-REGISTRATION: a unit dropped from the project link
   // registers nothing and fails SILENTLY -- the rotator is simply not offered,
   // and nobody notices until an operator who owns one goes looking.  Asserting
   // the count is what turns that into a failing build, and it is the same
   // guard uRadioRegistry carries.
   CheckEquals(10, RegisteredCount, 'rotator driver count');
   CheckTrue(IsRegistered('YAESU'),      'Yaesu');
   CheckTrue(IsRegistered('ORION'),      'Orion');
   CheckTrue(IsRegistered('DCU1'),       'DCU-1');
   CheckTrue(IsRegistered('ALFA SPID'),  'Alfa SPID');
   CheckTrue(IsRegistered('PSTROTATOR'), 'PstRotator');
   CheckTrue(IsRegistered('GS232AB'), 'GS-232A/B');
   CheckTrue(IsRegistered('RC2800'), 'RC2800');
   CheckTrue(IsRegistered('BG030'), 'BG030');
   CheckTrue(IsRegistered('RT21'), 'RT-21 serial');
   CheckTrue(IsRegistered('RT21 TCP'), 'RT-21 TCP');

   CheckEquals('Alfa SPID', RotatorDisplayName('ALFA SPID'), 'display name');
end;

procedure TRotatorFactoryTests.Test_RotatorTypeCommandUsesRegistry;
var
   ids, values: TArray<string>;
   i, count, baud: integer;
begin
   BeginTest('ROTATOR TYPE accepts NONE and the registered IDs');
   ids := RegisteredRotatorIds;
   values := Settings.AllowedValuesForCommand('ROTATOR TYPE');
   CheckEquals('NONE', values[0], 'legacy disable token');
   count := 1;
   for i := 0 to High(ids) do
      begin
      (* The legacy setting has nowhere to take a TCP endpoint from. *)
      if RotatorTransportFor(ids[i], baud) <> rotTCP then
         begin
         CheckEquals(ids[i], values[count], 'registry ID in settings');
         Inc(count);
         end;
      end;
   CheckEquals(count, Length(values), 'settings vocabulary count');
   CheckTrue(IsRegistered('RT21 TCP'), 'the TCP driver stays in the registry');
end;

procedure TRotatorFactoryTests.Test_LegacyRotatorTypeTcpStillLoads;
var
   written, read: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('a settings file holding ROTATOR TYPE RT21 TCP loads unchanged');
   written := TR4WSettings.Create;
   read := TR4WSettings.Create;
   try
      written.Rotator.RotatorType := 'RT21 TCP';
      obj := written.ToJSON;
      try
         read.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals('RT21 TCP', read.Rotator.RotatorType, 'no other driver is selected');
   finally
      read.Free;
      written.Free;
   end;
end;

function TRotatorFactoryTests.ExpectMove(const aFrame: string): boolean;
begin
   Result := (FRT21Move.WaitFor(6000) = wrSignaled) and (FRT21MoveFrame = aFrame);
end;

procedure TRotatorFactoryTests.Test_RT21FindWithOneClientController;
var
   server: TIdTCPServer;
   port: word;
   link: TRT21TCPLink;
   driver: TRotatorBase;
   found: TRT21Found;
begin
   BeginTest('Find works against a one-client controller, before and after a turn');
   FRT21Move := TEvent.Create(nil, False, False, '');
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   server := TIdTCPServer.Create(nil);
   try
      server.Bindings.Add.IP := '127.0.0.1';
      (* Indy accepts the excess connection and closes it at once. *)
      server.MaxConnections := 1;
      server.OnExecute := RT21Exchange;
      server.Active := True;
      port := server.Bindings[0].Port;

      link := TRT21TCPLink.Create('127.0.0.1', port);
      driver := CreateRotator('RT21 TCP', link.QueueFrame);
      try
         (* aScanLan False throughout: a miss must never sweep the real LAN. *)
         found := FindRT21('127.0.0.1', port, nil, False);
         CheckEquals(port, found.Port, 'first setup: nothing holds the slot');
         Sleep(300);

         driver.TurnTo(7);
         CheckTrue(ExpectMove('AP1007.0'#13), 'the turn reached the controller');
         CheckEquals('', ProbeRT21('127.0.0.1', port).Host,
                     'the fixture refuses a second client while the link is connected');

         found := FindRT21('127.0.0.1', port, nil, False);
         CheckEquals(port, found.Port, 'rediscovery after a turn');
         Sleep(300);

         driver.TurnTo(12);
         CheckTrue(ExpectMove('AP1012.0'#13), 'the link reconnects with no backoff');

         (* A turn queued while held is sent on resume. *)
         HoldRT21Links;
         try
            driver.TurnTo(20);
            CheckTrue(FRT21Move.WaitFor(300) = wrTimeout, 'nothing is sent while held');
         finally
            ResumeRT21Links;
         end;
         CheckTrue(ExpectMove('AP1020.0'#13), 'the held turn survived the hold');
      finally
         driver.Free;
         link.Free;
      end;
   finally
      server.Free;
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_ReconfigureKeepsAnUnchangedRotator;
var
   first, second: TIdTCPServer;
   store: TRadioConfigStore;
   rot: TRotatorDefinition;
   savedType: string;

   function StartServer: TIdTCPServer;
   begin
      Result := TIdTCPServer.Create(nil);
      Result.Bindings.Add.IP := '127.0.0.1';
      Result.OnConnect := RT21Connected;
      Result.OnExecute := RT21Exchange;
      Result.Active := True;
   end;

begin
   BeginTest('reconfiguring an unchanged rotator keeps its link, turn and heading');
   FRT21Move := TEvent.Create(nil, False, False, '');
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   FRT21Connects := 0;
   savedType := Settings.Rotator.RotatorType;
   Settings.Rotator.RotatorType := 'NONE';
   first := StartServer;
   second := StartServer;
   store := TRadioConfigStore.Create;
   try
      rot := TRotatorDefinition.Create;
      rot.Name := 'Tower';
      rot.RotatorId := 'RT21 TCP';
      rot.IPAddress := '127.0.0.1';
      rot.TCPPort := first.Bindings[0].Port;
      store.AddRotator(rot);

      ConfigureRotators(store);
      TurnRotator(7, '');
      (* At once, so the turn is still queued or in flight. *)
      ConfigureRotators(store);
      CheckTrue(ExpectMove('AP1007.0'#13), 'the pending turn survived');
      CheckEquals(7, RotatorBeamHeading(''), 'the heading survived');

      rot.Name := 'Renamed';
      ConfigureRotators(store);
      TurnRotator(12, '');
      CheckTrue(ExpectMove('AP1012.0'#13), 'second turn');
      CheckEquals(1, InterlockedCompareExchange(FRT21Connects, 0, 0), 'same connection');

      rot.TCPPort := second.Bindings[0].Port;
      ConfigureRotators(store);
      CheckEquals(-1, RotatorBeamHeading(''), 'a changed endpoint is a new rotator');
      TurnRotator(20, '');
      CheckTrue(ExpectMove('AP1020.0'#13), 'turn on the new endpoint');
      CheckEquals(2, InterlockedCompareExchange(FRT21Connects, 0, 0), 'a new connection');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      second.Free;
      first.Free;
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_RT21TurnDroppedNoticeWording;
begin
   BeginTest('a dropped turn is announced in the approved words');
   CheckEquals('Rotator turn to 20 degrees was not sent. Issue the turn again.',
               RotatorTurnDroppedNotice(20), 'the notice text');
end;

(* One live RT-21 TCP rotator on the loopback fixture at aPort. *)
function TRotatorFactoryTests.StartTCPRotator(const aStore: TRadioConfigStore;
                                              aPort: word): TRotatorDefinition;
begin
   Result := TRotatorDefinition.Create;
   Result.Name := 'Tower';
   Result.RotatorId := 'RT21 TCP';
   Result.IPAddress := '127.0.0.1';
   Result.TCPPort := aPort;
   aStore.AddRotator(Result);
   ConfigureRotators(aStore);
end;

(* A bounded wait on the link having reported aCount drops in total. *)
function TRotatorFactoryTests.WaitForDrops(aCount: integer): boolean;
var
   deadline: QWord;
begin
   deadline := GetTickCount64 + 8000;
   while (RotatorTurnDropCount < aCount) and (GetTickCount64 < deadline) do
      begin
      Sleep(10);
      end;
   Result := RotatorTurnDropCount >= aCount;
end;

(* The drop's notice runs on the main thread -- this one -- through the LCL's
  async queue, so it is pumped, bounded, until the beam reads aHeading. *)
function TRotatorFactoryTests.PumpUntilHeading(aHeading: integer): boolean;
var
   deadline: QWord;
begin
   deadline := GetTickCount64 + 2000;
   repeat
      Application.ProcessMessages;
      Result := RotatorBeamHeading('') = aHeading;
      if not Result then
         begin
         Sleep(10);
         end;
   until Result or (GetTickCount64 >= deadline);
end;

function TRotatorFactoryTests.FramesSeen: string;
begin
   FRT21Lock.Acquire;
   try
      Result := FRT21Frames;
   finally
      FRT21Lock.Release;
   end;
end;

procedure TRotatorFactoryTests.Test_RT21DropDuringFindIsShownAndNotReplayed;
var
   server: TIdTCPServer;
   store: TRadioConfigStore;
   savedType: string;
   base: integer;
begin
   BeginTest('a turn that expires during a Find is reported, forgotten and never sent');
   Application.Initialize;
   FRT21Move := TEvent.Create(nil, False, False, '');
   FRT21Lock := TCriticalSection.Create;
   FRT21Frames := '';
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   savedType := Settings.Rotator.RotatorType;
   Settings.Rotator.RotatorType := 'NONE';
   server := TIdTCPServer.Create(nil);
   store := TRadioConfigStore.Create;
   try
      server.Bindings.Add.IP := '127.0.0.1';
      server.OnExecute := RT21Exchange;
      server.Active := True;
      StartTCPRotator(store, server.Bindings[0].Port);

      TurnRotator(7, '');
      CheckTrue(ExpectMove('AP1007.0'#13), 'the link is up');

      base := RotatorTurnDropCount;
      HoldRT21Links;
      try
         TurnRotator(20, '');
         CheckTrue(WaitForDrops(base + 1), 'the held turn is dropped at its expiry, during the Find');
         CheckEquals(20, RotatorBeamHeading(''), 'nothing changes until the main thread runs');
         CheckTrue(PumpUntilHeading(-1), 'the band map stops showing the dropped bearing');

         (* An older drop must not clear a newer turn. *)
         TurnRotator(30, '');
         CheckTrue(WaitForDrops(base + 2), 'the second held turn is dropped');
         TurnRotator(40, '');
         Application.ProcessMessages;
         CheckEquals(40, RotatorBeamHeading(''), 'the newer turn keeps its bearing');
      finally
         ResumeRT21Links;
      end;
      CheckTrue(ExpectMove('AP1040.0'#13), 'the live turn is sent after the Find');
      CheckEquals(0, Pos('AP1020', FramesSeen), 'the first dropped turn was never sent');
      CheckEquals(0, Pos('AP1030', FramesSeen), 'the second dropped turn was never sent');
      CheckEquals(40, RotatorBeamHeading(''), 'the sent turn is the beam');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      server.Free;
      FreeAndNil(FRT21Lock);
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_RT21DisconnectRecoversWithoutReplay;
var
   server: TIdTCPServer;
   store: TRadioConfigStore;
   savedType: string;
   base, heading: integer;
   deadline: QWord;
   sent: boolean;
begin
   BeginTest('a turn lost to a disconnect is reported, and recovery does not replay it');
   Application.Initialize;
   FRT21Move := TEvent.Create(nil, False, False, '');
   FRT21Lock := TCriticalSection.Create;
   FRT21Frames := '';
   FRT21HangUp := 0;
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   savedType := Settings.Rotator.RotatorType;
   Settings.Rotator.RotatorType := 'NONE';
   server := TIdTCPServer.Create(nil);
   store := TRadioConfigStore.Create;
   try
      server.Bindings.Add.IP := '127.0.0.1';
      server.OnExecute := RT21Exchange;
      server.Active := True;
      StartTCPRotator(store, server.Bindings[0].Port);

      TurnRotator(7, '');
      CheckTrue(ExpectMove('AP1007.0'#13), 'the link is up');

      (* The controller hangs up on the next command: the heading check. *)
      base := RotatorTurnDropCount;
      InterlockedExchange(FRT21HangUp, 1);
      TurnRotator(12, '');
      CheckTrue(WaitForDrops(base + 1), 'the turn lost to the disconnect is reported');
      CheckTrue(PumpUntilHeading(-1), 'and the band map forgets its bearing');

      (* Recovery: keep turning, bounded, until a turn is sent. Turns inside
        the reconnect backoff are dropped too, each with its own report. *)
      heading := 100;
      sent := False;
      deadline := GetTickCount64 + 8000;
      while (not sent) and (GetTickCount64 < deadline) do
         begin
         Inc(heading);
         TurnRotator(heading, '');
         sent := FRT21Move.WaitFor(400) = wrSignaled;
         end;
      CheckTrue(sent, 'the link reconnected');
      CheckEquals(Format('AP1%.3d.0'#13, [heading]), FRT21MoveFrame, 'the new turn is what was sent');
      CheckEquals(0, Pos('AP1012', FramesSeen), 'the lost turn was never replayed');
      CheckEquals(heading, RotatorBeamHeading(''), 'the sent turn is the beam');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      server.Free;
      FreeAndNil(FRT21Lock);
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_ActiveRotatorEndpointKey;
var
   store: TRadioConfigStore;
   rot: TRotatorDefinition;
   saved: string;
begin
   BeginTest('only an edited or newly selected endpoint changes the key');
   store := TRadioConfigStore.Create;
   try
      CheckEquals('', ActiveRotatorEndpointKey(store), 'no rotator');
      rot := TRotatorDefinition.Create;
      rot.Name := 'Bad';
      rot.RotatorId := 'RT21 TCP';
      store.AddRotator(rot);
      saved := ActiveRotatorEndpointKey(store);

      rot.Name := 'Still bad';
      rot.Bands := '20';
      CheckTrue(saved = ActiveRotatorEndpointKey(store), 'name and bands are not the endpoint');
      rot.IPAddress := 'rotator.local';
      CheckTrue(saved <> ActiveRotatorEndpointKey(store), 'an edited host');

      saved := ActiveRotatorEndpointKey(store);
      rot := TRotatorDefinition.Create;
      rot.Name := 'Other';
      rot.RotatorId := 'RT21 TCP';
      rot.IPAddress := 'rotator.local';
      store.AddRotator(rot);
      store.ActiveRotatorId := rot.Id;
      CheckTrue(saved <> ActiveRotatorEndpointKey(store), 'a newly selected rotator');
   finally
      store.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_RCFMoveFrames;
begin
   BeginTest('RCF rotator azimuth commands');
   CheckEquals('M005'#13, FrameText('GS232AB', 5), 'GS-232A/B padded azimuth');
   CheckEquals('A5'#13, FrameText('RC2800', 5), 'RC2800 unpadded azimuth');
   CheckEquals('A0'#13, FrameText('RC2800', 360), 'RC2800 wraps to north');
   CheckEquals(#10'A11W005'#13, FrameText('BG030', 5), 'BG030 address and delimiters');
   CheckEquals(#10'A11W359'#13, FrameText('BG030', -1), 'BG030 wraps negative azimuth');
end;

procedure TRotatorFactoryTests.Test_RT21MoveAndReplies;
var
   baud: integer;
begin
   BeginTest('RT-21 shared motion frame and captured reply bodies');
   CheckEquals('AP1007.0'#13';', FrameText('RT21', 7), 'serial immediate move');
   CheckEquals('AP1359.0'#13';', FrameText('RT21 TCP', -1), 'TCP uses the same encoder');
   CheckEquals(Ord(rotTCP), Ord(RotatorTransportFor('RT21 TCP', baud)), 'TCP registers separately');
   CheckSerialProfile('RT21', 4800, 8);
   CheckTrue(RT21IsHeading('131.9'), 'plain heading');
   CheckTrue(RT21IsHeading(#1'0'#0'>132.4'), 'binary idle status and heading');
   CheckTrue(RT21IsHeading(#1'0'#1'>122.6'), 'binary moving status and heading');
   CheckTrue(RT21IsStatus(#1'0'#0'>38.0'), 'captured status from the LAN controller');
   CheckFalse(RT21IsStatus('38.0'), 'a bare heading cannot replace firmware identification');
   CheckFalse(RT21IsStatus(#1'0'#0'>361.2'), 'status still requires a valid heading');
   CheckFalse(RT21IsHeading('BI1'), 'echo is not a heading');
   CheckFalse(RT21IsHeading('361.2'), 'invalid heading');
   CheckEquals('RT-21 4.13.2', RT21Firmware('1'#1'RT-21 4.13.2'), 'register echo and SOH');
   CheckEquals('', RT21Firmware(#1'DCU-1'), 'DCU-compatible reply alone is not identity');
end;

procedure TRotatorFactoryTests.RT21Connected(aContext: TIdContext);
begin
   InterlockedIncrement(FRT21Connects);
end;

procedure TRotatorFactoryTests.RT21Exchange(aContext: TIdContext);
var
   command: string;
begin
   command := aContext.Connection.IOHandler.ReadLn(';', 1000, 128, IndyTextEncoding_ASCII);
   if (command <> '') and (InterlockedExchange(FRT21HangUp, 0) <> 0) then
      begin
      (* The controller going away under a connected link. *)
      aContext.Connection.Disconnect;
      Exit;
      end;
   if command = 'BI1' then
      begin
      aContext.Connection.IOHandler.Write('BI1;38.', IndyTextEncoding_ASCII);
      Sleep(10);
      aContext.Connection.IOHandler.Write('0;', IndyTextEncoding_ASCII);
      end
   else if (command = 'R11') and (FRT21Identity <> '') then
      begin
      aContext.Connection.IOHandler.Write('R11;1'#1 + FRT21Identity + ';', IndyTextEncoding_ASCII);
      end
   else if command = 'R21' then
      begin
      aContext.Connection.IOHandler.Write(FRT21Status, IndyTextEncoding_ASCII);
      end
   else if Copy(command, 1, 3) = 'AP1' then
      begin
      FRT21MoveFrame := command;
      if FRT21Lock <> nil then
         begin
         FRT21Lock.Acquire;
         try
            FRT21Frames := FRT21Frames + command + '|';
         finally
            FRT21Lock.Release;
         end;
         end;
      FRT21Move.SetEvent;
      end;
end;

procedure TRotatorFactoryTests.Test_RT21TCPProbeAndTurn;
var
   server: TIdTCPServer;
   port: word;
   found: TRT21Found;
   link: TRT21TCPLink;
   driver: TRotatorBase;
   connectCount: integer;
begin
   BeginTest('RT-21 verifies identity and sends repeated turns on one TCP connection');
   FRT21Connects := 0;
   FRT21Move := TEvent.Create(nil, False, False, '');
   server := TIdTCPServer.Create(nil);
   try
      server.Bindings.Add.IP := '127.0.0.1';
      server.OnConnect := RT21Connected;
      server.OnExecute := RT21Exchange;
      server.Active := True;
      port := server.Bindings[0].Port;

      FRT21Identity := 'DCU-1';
      FRT21Status := '38.0;';
      found := ProbeRT21('127.0.0.1', port);
      CheckEquals('', found.Host, 'reject an unrelated controller after it reports a heading');
      FRT21Identity := 'RT-21 4.13.2';
      found := FindRT21('127.0.0.1', port, nil, False);
      CheckEquals('127.0.0.1', found.Host, 'probe found the loopback controller');
      CheckEquals(port, found.Port, 'probe preserves the configured TCP port');
      CheckEquals('RT-21 4.13.2', found.Firmware, 'probe ignored echo and extracted firmware');

      FRT21Identity := '';
      FRT21Status := #1'0'#0'>38.0;';
      found := ProbeRT21('127.0.0.1', port);
      CheckEquals('127.0.0.1', found.Host, 'probe accepts RT-21 status when firmware is silent');
      CheckEquals(port, found.Port, 'status detection preserves the configured TCP port');
      CheckEquals('', found.Firmware, 'status detection does not invent a firmware version');

      connectCount := InterlockedCompareExchange(FRT21Connects, 0, 0);
      link := TRT21TCPLink.Create('127.0.0.1', port);
      try
         driver := CreateRotator('RT21 TCP', link.QueueFrame);
         try
            driver.TurnTo(7);
            CheckTrue(FRT21Move.WaitFor(4000) = wrSignaled, 'first motion reached the wire');
            CheckEquals('AP1007.0'#13, FRT21MoveFrame, 'immediate move bytes inside semicolon framing');
            driver.TurnTo(12);
            CheckTrue(FRT21Move.WaitFor(4000) = wrSignaled, 'second motion reached the wire');
            CheckEquals('AP1012.0'#13, FRT21MoveFrame, 'second turn command');
            CheckEquals(connectCount + 1, InterlockedCompareExchange(FRT21Connects, 0, 0),
                        'one new connection for both turns');
         finally
            driver.Free;
         end;
      finally
         link.Free;
      end;
   finally
      server.Free;
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_YaesuMatchesTheLegacyFormat;
begin
   BeginTest('Yaesu: M + three digits + CR, exactly as the legacy format');
   CheckEquals('M090' + #$0D, FrameText('YAESU', 90),  'M%03u CR at 90');
   CheckEquals('M000' + #$0D, FrameText('YAESU', 0),   'zero padded at 0');
   CheckEquals('M359' + #$0D, FrameText('YAESU', 359), 'three digits at 359');
end;

procedure TRotatorFactoryTests.Test_OrionMatchesTheLegacyFormat;
begin
   BeginTest('Orion: # + three digits + CR, exactly as the legacy format');
   CheckEquals('#090' + #$0D, FrameText('ORION', 90),  '#%03u CR at 90');
   CheckEquals('#005' + #$0D, FrameText('ORION', 5),   'zero padded at 5');
end;

procedure TRotatorFactoryTests.Test_DCU1SendsTargetAndStartTogether;
var
   s: string;
begin
   BeginTest('DCU-1: target AND start in ONE frame');
   s := FrameText('DCU1', 90);
   CheckEquals('AP1090;AM1;', s, 'AP1%03u;AM1; at 90');

   // The half that matters operationally: AP1 sets a target, AM1 starts the
   // move.  Sending AP1 alone leaves the rotator holding a target it never
   // turns to, which on the bench looks exactly like a dead rotator.
   CheckTrue(Pos('AM1;', s) > 0, 'the start command is present');
end;

procedure TRotatorFactoryTests.Test_AlfaSpidFrameIsThirteenBytes;
var
   b: TBytes;
begin
   BeginTest('Alfa SPID: thirteen bytes, with the trailing 2F 20');
   b := Frame('ALFA SPID', 90);
   CheckEquals(13, Length(b), 'the legacy code forced the length to 13');

   CheckEquals(Ord('W'), b[0], 'starts with W');
   CheckEquals($01, b[5],  'azimuth resolution byte');
   CheckEquals($2F, b[11], 'byte 11 is 2F, as the legacy code patched it');
   CheckEquals($20, b[12], 'byte 12 is 20, as the legacy code patched it');

   // Elevation stays zero: the legacy path never wrote those bytes, and TR4W
   // drives azimuth only.  Filling them in would be a behaviour change dressed
   // as a tidy-up.
   CheckEquals(0, b[6],  'elevation digit 1 left zero');
   CheckEquals(0, b[9],  'elevation digit 4 left zero');
   CheckEquals(0, b[10], 'elevation resolution left zero');
end;

procedure TRotatorFactoryTests.Test_AlfaSpidAddsThreeSixtyLikeTheLegacyCode;
var
   b: TBytes;
begin
   BeginTest('Alfa SPID: azimuth carried as heading + 360');
   // inc(Heading, 360) in the legacy code.  A SPID convention -- the wire value
   // is never negative -- and it belongs to this driver rather than to TR4W,
   // which is why the base normalises to 0..359 and knows nothing about it.
   b := Frame('ALFA SPID', 90);
   CheckEquals(Ord('4'), b[1], '90 + 360 = 450, first digit');
   CheckEquals(Ord('5'), b[2], 'second digit');
   CheckEquals(Ord('0'), b[3], 'third digit');
   CheckEquals(Ord('0'), b[4], 'the literal 0 the legacy format appended');

   b := Frame('ALFA SPID', 0);
   CheckEquals(Ord('3'), b[1], '0 + 360 = 360');
   CheckEquals(Ord('6'), b[2], '');
   CheckEquals(Ord('0'), b[3], '');
end;

procedure TRotatorFactoryTests.Test_PSTRotatorIsTextAndNotSerial;
var
   r: TRotatorBase;
begin
   BeginTest('PstRotator: plain text, and it does NOT use a serial port');
   CheckEquals('090', FrameText('PSTROTATOR', 90), 'azimuth as text');

   // The legacy code returned early for this type because it has no port.  That
   // early return is now a property of the driver, so the port-opening path can
   // ask instead of knowing.
   r := CreateRotator('PSTROTATOR', nil);
   try
      CheckFalse(r.UsesSerialPort, 'PstRotator is UDP');
   finally
      r.Free;
   end;

   r := CreateRotator('YAESU', nil);
   try
      CheckTrue(r.UsesSerialPort, 'and the others are serial');
   finally
      r.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_AzimuthIsNormalisedOnce;
begin
   BeginTest('an out-of-range azimuth is normalised by the BASE, once');
   // A caller computing a bearing can easily produce 360 or a negative number.
   // Normalising in the base means no driver has to remember, and a frame the
   // rotator would reject cannot be built at all.
   CheckEquals('M000' + #$0D, FrameText('YAESU', 360),  '360 is 0');
   CheckEquals('M350' + #$0D, FrameText('YAESU', -10),  '-10 is 350');
   CheckEquals('M090' + #$0D, FrameText('YAESU', 450),  '450 is 90');

   // And the SPID +360 is applied to the NORMALISED value, not the raw one --
   // otherwise 450 would go out as 810.
   CheckEquals(Ord('4'), Frame('ALFA SPID', 450)[1], '450 normalises to 90, then +360');
end;

procedure TRotatorFactoryTests.CheckSerialProfile(const aId: string; aBaud: integer; aBits: byte);
var
   r: TRotatorBase;
begin
   r := CreateRotator(aId, nil);
   try
      CheckTrue(r.UsesSerialPort, aId + ' uses serial');
      CheckEquals(aBaud, r.PreferredBaudRate, aId + ' default baud');
      CheckEquals(aBits, r.SerialDataBits, aId + ' data bits');
   finally
      r.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_SerialProfiles;
begin
   BeginTest('rotator serial profiles come from the driver');
   CheckSerialProfile('YAESU', 1200, 8);
   CheckSerialProfile('GS232AB', 1200, 8);
   CheckSerialProfile('DCU1', 4800, 8);
   CheckSerialProfile('RC2800', 9600, 8);
   CheckSerialProfile('BG030', 0, 7);
end;

procedure TRotatorFactoryTests.Test_UnknownRotatorIsNilNotAnException;
var
   r: TRotatorBase;
begin
   BeginTest('an unknown rotator id returns nil rather than raising');
   // A legitimate answer: an ini naming a rotator this build does not have.
   // Raising would take out a startup path over a configuration problem the
   // caller can report perfectly well.
   r := CreateRotator('YAESU G-5500 MK VII', nil);
   CheckTrue(r = nil, 'unknown id is nil');
end;

procedure TRotatorFactoryTests.Test_StopIsRefusedWhenNotSupported;
var
   r: TRotatorBase;
   probe: TWireProbe;
begin
   BeginTest('Stop sends nothing when the driver does not declare rcStop');
   // The capability and the
   // StopFrame override go together; asserting that Stop is silent without the
   // capability is what stops a future driver declaring one and forgetting the
   // other -- an empty frame would otherwise be sent to a live rotator.
   probe := TWireProbe.Create;
   probe.bytes := nil;
   r := CreateRotator('YAESU', probe.Send);
   try
      CheckFalse(r.Supports(rcStop), 'no stop capability declared');
      r.Stop;
      CheckTrue(probe.bytes = nil, 'and nothing was sent');

      CheckTrue(r.Supports(rcTurn), 'every rotator turns, without declaring it');
   finally
      r.Free;
      probe.Free;
   end;
end;

procedure TRotatorFactoryTests.RunAllTests;
begin
   Test_AllRotatorsAreRegistered;
   Test_RotatorTypeCommandUsesRegistry;
   Test_RCFMoveFrames;
   Test_RT21MoveAndReplies;
   Test_RT21TCPProbeAndTurn;
   Test_RT21FindWithOneClientController;
   Test_ReconfigureKeepsAnUnchangedRotator;
   Test_RT21TurnDroppedNoticeWording;
   Test_RT21DropDuringFindIsShownAndNotReplayed;
   Test_RT21DisconnectRecoversWithoutReplay;
   Test_ActiveRotatorEndpointKey;
   Test_LegacyRotatorTypeTcpStillLoads;
   Test_YaesuMatchesTheLegacyFormat;
   Test_OrionMatchesTheLegacyFormat;
   Test_DCU1SendsTargetAndStartTogether;
   Test_AlfaSpidFrameIsThirteenBytes;
   Test_AlfaSpidAddsThreeSixtyLikeTheLegacyCode;
   Test_PSTRotatorIsTextAndNotSerial;
   Test_AzimuthIsNormalisedOnce;
   Test_SerialProfiles;
   Test_UnknownRotatorIsNilNotAnException;
   Test_StopIsRefusedWhenNotSupported;
end;

end.
