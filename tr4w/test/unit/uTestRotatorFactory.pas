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
      procedure Test_AntennaOffsetShapesTheTurn;
      procedure Test_N1MMRotorMessages;
      procedure Test_HeadingWithinBeam;
      procedure Test_RT21TurnDroppedNoticeWording;
      procedure Test_RT21DropDuringFindIsShownAndNotReplayed;
      procedure Test_RT21DisconnectRecoversWithoutReplay;
      function StartTCPRotator(const aStore: TRadioConfigStore; aPort: word): TRotatorDefinition;
      function WaitForDrops(aCount: integer): boolean;
      function PumpUntilHeading(aHeading: integer): boolean;
      function FramesSeen: string;
      procedure Test_ActiveRotatorEndpointKey;
      function AddTCPRotator(const aStore: TRadioConfigStore; const aName: string;
                             aPort: word): TRotatorDefinition;
      procedure AddAntennaFor(const aStore: TRadioConfigStore;
                              const aRotator: TRotatorDefinition; const aName, aBands: string);
      procedure Test_ABandWithNoAntennaTurnsNothing;
      procedure Test_NoAntennasTurnsTheFirstOnEveryBand;
      procedure Test_SharedBandWarning;
      procedure Test_LegacyRotatorTypeTcpStillLoads;
      function ExpectMove(const aFrame: string): boolean;
      procedure Test_YaesuMatchesTheLegacyFormat;
      procedure Test_OrionMatchesTheLegacyFormat;
      procedure Test_DCU1SendsTargetAndStartTogether;
      procedure Test_AlfaSpidFrameIsThirteenBytes;
      procedure Test_AlfaSpidAddsThreeSixtyLikeTheLegacyCode;
      procedure Test_PSTRotatorIsTextAndNotSerial;
      procedure Test_AzimuthIsNormalisedOnce;
      procedure Test_RotatorHeadingNumbersAndPaths;
      procedure Test_RotatorHeadingPrefixes;
      procedure Test_SerialProfiles;
      procedure CheckSerialProfile(const aId: string; aBaud: integer; aBits: byte);
      procedure Test_UnknownRotatorIsNilNotAnException;
      procedure Test_StopIsRefusedWhenNotSupported;
      procedure Test_StopAndQueryFrames;
      procedure Test_HeadingParsers;
      procedure Test_PrefillRule;
      procedure Test_RT21TCPPollAndStop;
      procedure Test_RT21MissedHeadingReplies;
      procedure CheckBytes(const aExpected: RawByteString; const aActual: TBytes;
                           const aWhat: string);
      procedure CheckReply(const aId: string; const aReply: RawByteString;
                           aHeading: integer; const aWhat: string);
   private
      FRT21Move: TEvent;
      FRT21MoveFrame: string;
      FRT21Identity: string;
      FRT21Status: string;
      FRT21Connects: LongInt;
      FRT21Stops: LongInt;
      FRT21Silent: LongInt;
      FRT21Extra: LongInt;
      FRT21Queries: LongInt;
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
   LogGrid,
   uCTYDAT,
   uRotatorControl,
   LogStuff,         // N1MMRotorTurnMessage and friends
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

(* A DIPOLE MOUNTED 90 DEGREES OFF (NY4I, 2026-12-06).  Asked to point at 100 on 40 m,
  the rotator is sent 10, and the beam is reported at 100; on 20 m, whose antenna has
  no offset, 100 is sent as 100. *)
procedure TRotatorFactoryTests.Test_AntennaOffsetShapesTheTurn;
var
   server: TIdTCPServer;
   store: TRadioConfigStore;
   rot: TRotatorDefinition;
   dipole, yagi: TAntennaDefinition;
   savedType: string;
begin
   BeginTest('an antenna offset is taken off the turn and added back to the beam');
   FRT21Move := TEvent.Create(nil, False, False, '');
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   FRT21Connects := 0;
   savedType := Settings.Rotator.RotatorType;
   Settings.Rotator.RotatorType := 'NONE';
   server := TIdTCPServer.Create(nil);
   server.Bindings.Add.IP := '127.0.0.1';
   server.OnConnect := RT21Connected;
   server.OnExecute := RT21Exchange;
   server.Active := True;
   store := TRadioConfigStore.Create;
   try
      dipole := TAntennaDefinition.Create;
      dipole.Name := '40 dipole';
      dipole.Bands := '40';
      dipole.OffsetDegrees := 90;
      yagi := TAntennaDefinition.Create;
      yagi.Name := 'Yagi';
      yagi.Bands := '20 15';
      store.AddAntenna(dipole);
      store.AddAntenna(yagi);

      rot := TRotatorDefinition.Create;
      rot.Name := 'Tower';
      rot.RotatorId := 'RT21 TCP';
      rot.IPAddress := '127.0.0.1';
      rot.TCPPort := server.Bindings[0].Port;
      store.AddRotator(rot);
      store.SetRotatorTurnsAntenna(rot, dipole.Id, True);
      store.SetRotatorTurnsAntenna(rot, yagi.Id, True);

      ConfigureRotators(store);
      TurnRotator(100, '40');
      CheckTrue(ExpectMove('AP1010.0'#13), '100 on 40 m is sent as 10');
      CheckEquals(100, RotatorBeamHeading('40'), 'and the beam is reported at 100');

      TurnRotator(100, '20');
      CheckTrue(ExpectMove('AP1100.0'#13), 'the yagi has no offset');
      CheckEquals(100, RotatorBeamHeading('20'), 'so its beam is the rotator');

      TurnRotator(30, '40');
      CheckTrue(ExpectMove('AP1300.0'#13), '30 on 40 m wraps: 30 less 90 is 300');

      store.SetRotatorTurnsAntenna(rot, yagi.Id, False);
      CheckFalse(store.RotatorTurnsAntenna(rot, yagi.Id), 'an antenna can be taken off');
      store.DeleteAntenna(store.IndexOfAntenna('40 dipole'));
      CheckEquals('', rot.AntennaIds, 'deleting an antenna takes it off its rotator');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      server.Free;
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_N1MMRotorMessages;
begin
   BeginTest('the N1MM rotor messages close every element and carry the band');
   CheckEquals('<N1MMRotor><rotor>rotor name</rotor><goazi>306</goazi><offset>0.0</offset>' +
               '<bidirectional>0</bidirectional><freqband>1.8</freqband></N1MMRotor>',
               string(N1MMRotorTurnMessage(306, '160', 'rotor name')), 'a turn');
   CheckEquals('<N1MMRotor><rotor>PSTRotator &amp; Co</rotor><goazi>5</goazi><offset>0.0</offset>' +
               '<bidirectional>0</bidirectional><freqband>14</freqband></N1MMRotor>',
               string(N1MMRotorTurnMessage(5, '20', 'PSTRotator & Co')), 'the rotator''s own name, escaped');
   CheckEquals('rotor name', RotatorBroadcastName('20'), 'no rotator live');
   CheckEquals('<N1MMRotor><stop><rotor>rotor name</rotor><freqband>21</freqband></stop></N1MMRotor>',
               string(N1MMRotorStopMessage('15', 'rotor name')), 'a stop');
   CheckEquals('14', string(N1MMFreqBand('20')), '20 m');
   CheckEquals('50', string(N1MMFreqBand('6')), '6 m');
   CheckEquals('', string(N1MMFreqBand('')), 'no band');
end;

procedure TRotatorFactoryTests.Test_HeadingWithinBeam;
begin
   BeginTest('a beam is within half its width either side, across north too');
   CheckTrue(HeadingWithinBeam(90, 100, 30), '10 off, 15 each side');
   CheckTrue(HeadingWithinBeam(90, 105, 30), 'exactly on the edge');
   CheckFalse(HeadingWithinBeam(90, 106, 30), 'just outside');
   CheckTrue(HeadingWithinBeam(355, 5, 30), 'across north');
   CheckFalse(HeadingWithinBeam(180, 0, 90), 'opposite');
   CheckFalse(HeadingWithinBeam(90, 90, 0), 'no width stated: never skipped');
   CheckFalse(HeadingWithinBeam(-1, 90, 60), 'unknown current heading');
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
   ant: TAntennaDefinition;
   saved: string;
begin
   BeginTest('only an edited endpoint, or a rotator that starts turning, changes the key');
   store := TRadioConfigStore.Create;
   try
      CheckEquals('', LiveRotatorEndpointKey(store), 'no rotator');
      rot := TRotatorDefinition.Create;
      rot.Name := 'Bad';
      rot.RotatorId := 'RT21 TCP';
      store.AddRotator(rot);
      saved := LiveRotatorEndpointKey(store);
      CheckTrue(saved <> '', 'no antennas at all: the first rotator is live');

      rot.Name := 'Still bad';
      rot.Bands := '20';
      CheckTrue(saved = LiveRotatorEndpointKey(store), 'name and bands are not the endpoint');
      rot.IPAddress := 'rotator.local';
      CheckTrue(saved <> LiveRotatorEndpointKey(store), 'an edited host');

      saved := LiveRotatorEndpointKey(store);
      rot := TRotatorDefinition.Create;
      rot.Name := 'Other';
      rot.RotatorId := 'RT21 TCP';
      rot.IPAddress := 'other.local';
      store.AddRotator(rot);
      CheckTrue(saved = LiveRotatorEndpointKey(store), 'a second rotator with no antenna does not turn');
      ant := TAntennaDefinition.Create;
      ant.Name := 'Yagi';
      store.AddAntenna(ant);
      store.AssignAntennaToRotator(ant.Id, rot);
      CheckTrue(saved <> LiveRotatorEndpointKey(store), 'it turns once it has an antenna');
      CheckEquals(0, Pos('rotator.local', LiveRotatorEndpointKey(store)),
                  'and the first, which turns none now, no longer counts');
   finally
      store.Free;
   end;
end;

(* A ROTATOR ON THE LOOPBACK RT-21 FIXTURE, not yet made live. *)
function TRotatorFactoryTests.AddTCPRotator(const aStore: TRadioConfigStore;
   const aName: string; aPort: word): TRotatorDefinition;
begin
   Result := TRotatorDefinition.Create;
   Result.Name := aName;
   Result.RotatorId := 'RT21 TCP';
   Result.IPAddress := '127.0.0.1';
   Result.TCPPort := aPort;
   aStore.AddRotator(Result);
end;

(* AN ANTENNA SERVING aBands, turned by aRotator. *)
procedure TRotatorFactoryTests.AddAntennaFor(const aStore: TRadioConfigStore;
   const aRotator: TRotatorDefinition; const aName, aBands: string);
var
   ant: TAntennaDefinition;
begin
   ant := TAntennaDefinition.Create;
   ant.Name := aName;
   ant.Bands := aBands;
   aStore.AddAntenna(ant);
   aStore.AssignAntennaToRotator(ant.Id, aRotator);
end;

(* A BAND NO ANTENNA SERVES TURNS NOTHING (NY4I, 2026-12-07) -- no frame reaches
  the controller -- but the rotator window's chosen rotator still turns on it. *)
procedure TRotatorFactoryTests.Test_ABandWithNoAntennaTurnsNothing;
var
   server: TIdTCPServer;
   store: TRadioConfigStore;
   rot: TRotatorDefinition;
   savedType: string;
begin
   BeginTest('a band no antenna serves turns nothing; a chosen rotator still turns');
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
      rot := AddTCPRotator(store, 'Tower', server.Bindings[0].Port);
      AddAntennaFor(store, rot, 'Yagi', '20 15 10');
      ConfigureRotators(store);
      CheckEquals(1, LiveRotatorCount, 'the rotator with an antenna is live');

      TurnRotator(100, '40');
      CheckEquals('', RotatorNamesFor('40'), 'nothing serves 40 m');
      CheckEquals(-1, RotatorBeamHeading('40'), 'and nothing was told to turn');
      CheckEquals('No antenna defined for 40 m - rotator not turned', RotatorNoAntennaNotice('40'),
                  'the notice says why');

      TurnRotator(55, '40', 'tower');
      CheckTrue(ExpectMove('AP1055.0'#13), 'the chosen rotator turns on 40 m, at no offset');
      CheckEquals('AP1055.0'#13'|', FramesSeen, 'and the 40 m turn by band sent nothing at all');
      CheckEquals(55, RotatorBeamHeading('40', 'Tower'), 'the chosen rotator''s beam');

      TurnRotator(30, '20');
      CheckTrue(ExpectMove('AP1030.0'#13), 'a band its antenna serves turns it by band');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      server.Free;
      FreeAndNil(FRT21Lock);
      FRT21Move.Free;
   end;
end;

(* NO ANTENNAS AT ALL: the first rotator turns every band, and only it. *)
procedure TRotatorFactoryTests.Test_NoAntennasTurnsTheFirstOnEveryBand;
var
   server: TIdTCPServer;
   store: TRadioConfigStore;
   savedType: string;
begin
   BeginTest('with no antennas defined, the first rotator turns on every band');
   FRT21Move := TEvent.Create(nil, False, False, '');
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
      AddTCPRotator(store, 'Tower', server.Bindings[0].Port);
      AddTCPRotator(store, 'Spare', 1);
      ConfigureRotators(store);
      CheckEquals(1, LiveRotatorCount, 'only the first is live');
      CheckEquals('Tower', LiveRotatorName(0), 'and it is the first');

      TurnRotator(40, '40');
      CheckTrue(ExpectMove('AP1040.0'#13), '40 m turns it');
      TurnRotator(160, '160');
      CheckTrue(ExpectMove('AP1160.0'#13), 'and so does 160 m');
      CheckEquals('Tower', RotatorNamesFor('6'), 'every band names it');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
      store.Free;
      server.Free;
      FRT21Move.Free;
   end;
end;

(* TWO RADIOS, ONE ROTATOR (NY4I, 2026-12-07).  The check is given the other radio's
  band, so no radio is needed. *)
procedure TRotatorFactoryTests.Test_SharedBandWarning;
var
   store: TRadioConfigStore;
   first, second: TRotatorDefinition;
   savedType: string;
begin
   BeginTest('a turn that also moves the other radio''s beam is named');
   savedType := Settings.Rotator.RotatorType;
   Settings.Rotator.RotatorType := 'NONE';
   store := TRadioConfigStore.Create;
   try
      (* Port 1: never connected, nothing here turns. *)
      first := AddTCPRotator(store, 'RT21-First', 1);
      second := AddTCPRotator(store, 'RT21-Second', 1);
      second.IPAddress := '127.0.0.2';
      AddAntennaFor(store, first, 'Yagi', '20 15 10');
      AddAntennaFor(store, second, 'Dipole', '40');
      ConfigureRotators(store);
      CheckEquals(2, LiveRotatorCount, 'both live');

      CheckEquals('Radio 2 is on 15 m, which RT21-First also turns - this turn moves its beam',
                  RotatorSharedBandWarningFor('20', '15', 2), 'radio 2 on a band the same rotator turns');
      CheckEquals('', RotatorSharedBandWarningFor('20', '40', 2), 'another rotator''s band');
      CheckEquals('', RotatorSharedBandWarningFor('20', '20', 1), 'the same band');
      CheckEquals('', RotatorSharedBandWarningFor('20', '', 2), 'the other radio''s band unknown');
      CheckEquals('', RotatorSharedBandWarningFor('40', '15', 2), 'the 40 m rotator does not turn 15');
      CheckEquals('Radio 1 is on 10 m, which RT21-First also turns - this turn moves its beam',
                  RotatorSharedBandWarningFor('40', '10', 1, 'rt21-first'),
                  'a chosen rotator is checked, whatever the band');
      CheckEquals('', RotatorSharedBandWarningFor('20', '15', 2, 'RT21-Second'),
                  'a chosen rotator that does not turn the other band');
   finally
      ConfigureRotators(nil);
      Settings.Rotator.RotatorType := savedType;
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
   // A bare ';' is the RT-21 stop. A read that timed out is empty too, so
   // only one that consumed the terminator counts.
   if (command = '') and (not aContext.Connection.IOHandler.ReadLnTimedout) then
      begin
      InterlockedIncrement(FRT21Stops);
      end;
   if command = 'BI1' then
      begin
      InterlockedIncrement(FRT21Queries);
      if InterlockedCompareExchange(FRT21Silent, 0, 0) > 0 then
         begin
         InterlockedDecrement(FRT21Silent);
         Exit;
         end;
      aContext.Connection.IOHandler.Write('BI1;38.', IndyTextEncoding_ASCII);
      Sleep(10);
      aContext.Connection.IOHandler.Write('0;', IndyTextEncoding_ASCII);
      if InterlockedExchange(FRT21Extra, 0) <> 0 then
         begin
         (* A second, late answer nobody asked for. *)
         Sleep(100);
         aContext.Connection.IOHandler.Write('99.0;', IndyTextEncoding_ASCII);
         end;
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

procedure TRotatorFactoryTests.Test_RotatorHeadingNumbersAndPaths;
const
   invalid: array[0..5] of string = ('', '-1', '361', '99999999999', '90.5', '0x5A');
var
   heading, i: integer;
begin
   BeginTest('numeric rotator destinations use whole degrees and wrap at north');
   CheckEquals(Ord(rdsReady), Ord(ResolveRotatorHeading('0', '', heading)), 'north needs no station grid');
   CheckEquals(0, heading, 'north');
   CheckEquals(Ord(rdsReady), Ord(ResolveRotatorHeading(' 359 ', '', heading)), 'trim surrounding spaces');
   CheckEquals(359, heading, 'last degree before north');
   CheckEquals(Ord(rdsReady), Ord(ResolveRotatorHeading('360', '', heading)), '360 is accepted');
   CheckEquals(0, heading, '360 is sent as north');

   for i := Low(invalid) to High(invalid) do
      begin
      heading := 90;
      CheckEquals(Ord(rdsInvalid), Ord(ResolveRotatorHeading(invalid[i], '', heading)),
                  'reject numeric input ' + QuotedStr(invalid[i]));
      CheckEquals(-1, heading, 'discard the previous heading');
      end;

   CheckEquals(359, RotatorPathHeading(359, False), 'short path keeps the heading');
   CheckEquals(180, RotatorPathHeading(0, True), 'long path at north');
   CheckEquals(0, RotatorPathHeading(180, True), 'long path wraps to north');
   CheckEquals(179, RotatorPathHeading(359, True), 'long path wraps past north');
end;

procedure TRotatorFactoryTests.Test_RotatorHeadingPrefixes;
const
   stationGrid = 'EM17';
   destinations: array[0..5] of string = (' k4 ', 'K6', 'W1', 'K4ABC', 'VE3', 'JA1');
   destinationGrids: array[0..5] of string = ('EM73', 'DM06', 'FN48', 'EM73', 'FN04', 'PM95');
var
   savedCountryData: CTYInterface;
   ctyPath: string;
   heading, i: integer;
begin
   BeginTest('rotator prefixes and calls use the existing country and district grids');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   savedCountryData := CTY;
   try
      CTY := Default(CTYInterface);
      if not ctyLoadInCountryFile(ctyPath, False, False, True) then
         begin
         CheckTrue(False, 'could not load ' + ctyPath);
         Exit;
         end;

      for i := Low(destinations) to High(destinations) do
         begin
         CheckEquals(Ord(rdsReady), Ord(ResolveRotatorHeading(destinations[i], stationGrid, heading)),
                     'resolve ' + destinations[i]);
         CheckEquals(GetBeamHeading(stationGrid, destinationGrids[i]) mod 360, heading,
                     'expected district grid for ' + destinations[i]);
         end;

      heading := 90;
      CheckEquals(Ord(rdsInvalid), Ord(ResolveRotatorHeading('QQ9', stationGrid, heading)), 'unknown prefix');
      CheckEquals(-1, heading, 'unknown prefix clears the previous heading');
      heading := 90;
      CheckEquals(Ord(rdsInvalid), Ord(ResolveRotatorHeading('K4?', stationGrid, heading)), 'embedded punctuation');
      CheckEquals(-1, heading, 'malformed input clears the previous heading');
      heading := 90;
      CheckEquals(Ord(rdsNeedsGrid), Ord(ResolveRotatorHeading('K4', '', heading)), 'a prefix requires a station grid');
      CheckEquals(-1, heading, 'empty station grid clears the previous heading');
      heading := 90;
      CheckEquals(Ord(rdsNeedsGrid), Ord(ResolveRotatorHeading('K4', 'ZZ99', heading)), 'malformed station grid');
      CheckEquals(-1, heading, 'malformed station grid clears the previous heading');
   finally
      CTY := savedCountryData;
   end;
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
   r := CreateRotator('ORION', probe.Send);
   try
      CheckFalse(r.Supports(rcStop), 'no stop capability declared');
      CheckFalse(r.Supports(rcReadAzimuth), 'nor readback');
      r.Stop;
      CheckTrue(probe.bytes = nil, 'and nothing was sent');

      CheckTrue(r.Supports(rcTurn), 'every rotator turns, without declaring it');
   finally
      r.Free;
      probe.Free;
   end;
end;

procedure TRotatorFactoryTests.CheckBytes(const aExpected: RawByteString;
   const aActual: TBytes; const aWhat: string);
var
   i: integer;
   same: boolean;
begin
   same := Length(aExpected) = Length(aActual);
   if same then
      begin
      for i := 0 to High(aActual) do
         begin
         if Ord(aExpected[i + 1]) <> aActual[i] then
            begin
            same := False;
            end;
         end;
      end;
   CheckTrue(same, aWhat);
end;

(* The reply split at every byte, with garbage in front: nothing may be read
  from a partial reply unless it is a shorter complete one, and the whole must
  give the heading.  aHeading -1 means it must never be accepted. *)
procedure TRotatorFactoryTests.CheckReply(const aId: string; const aReply: RawByteString;
   aHeading: integer; const aWhat: string);
var
   r: TRotatorBase;
   probe: TWireProbe;
   buffer: RawByteString;
   split, heading, got: integer;
begin
   probe := TWireProbe.Create;
   r := CreateRotator(aId, probe.Send);
   try
      for split := 0 to Length(aReply) do
         begin
         got := -1;
         buffer := Copy(aReply, 1, split);
         if r.ParseHeadingReply(buffer, heading) then
            begin
            got := heading;
            end;
         buffer := buffer + Copy(aReply, split + 1, Length(aReply));
         if r.ParseHeadingReply(buffer, heading) then
            begin
            got := heading;
            end;
         CheckEquals(aHeading, got, aId + ' ' + aWhat);
         end;
   finally
      r.Free;
      probe.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_StopAndQueryFrames;
const
   ZEROS: RawByteString = #0#0#0#0#0#0#0#0#0#0;

   procedure One(const aId: string; const aStop, aQuery: RawByteString);
   var
      r: TRotatorBase;
      probe: TWireProbe;
   begin
      probe := TWireProbe.Create;
      probe.bytes := nil;
      r := CreateRotator(aId, probe.Send);
      try
         r.Stop;
         CheckBytes(aStop, probe.bytes, aId + ' stop bytes');
         CheckBytes(aQuery, r.HeadingQuery, aId + ' query bytes');
         CheckTrue((aStop <> '') = r.Supports(rcStop), aId + ' stop capability');
         CheckTrue((aQuery <> '') = r.Supports(rcReadAzimuth), aId + ' read capability');
      finally
         r.Free;
         probe.Free;
      end;
   end;

begin
   BeginTest('Stop and heading query bytes, per driver');
   One('RT21', ';', 'BI1;');
   One('RT21 TCP', ';', 'BI1;');
   One('DCU1', 'AS1;', '');
   One('YAESU', 'S'#13, 'C2'#13);
   One('GS232AB', 'S'#13, 'C2'#13);
   One('ALFA SPID', 'W' + ZEROS + #$0F#$20, 'W' + ZEROS + #$1F#$20);
   One('RC2800', 'A'#13'S'#13, 'A'#13);
   One('BG030', #10'A11H'#13, #10'A11O'#13);
   One('ORION', '', '');
   One('PSTROTATOR', '<PST><STOP>1</STOP></PST>', '<PST>AZ?</PST>');
end;

procedure TRotatorFactoryTests.Test_HeadingParsers;
begin
   BeginTest('Heading replies: split anywhere, garbage and command echoes');
   CheckReply('RT21', ' 38.0;', 38, 'padded tenths');
   CheckReply('RT21', 'xx;131.6;', 132, 'garbage then a rounded heading');
   CheckReply('RT21', 'B'#1'359.8;', 0, 'echo, SOH, rounds to north');
   CheckReply('RT21', 'AP1090.0'#13';', -1, 'our own turn echoed');
   CheckReply('RT21', '999.0;', -1, 'out of range');
   CheckReply('GS232AB', '+0090+0000'#13#10, 90, 'GS-232A');
   CheckReply('GS232AB', 'AZ=007   EL=000'#13#10, 7, 'GS-232B');
   CheckReply('YAESU', '?>'#13#10'AZ=450'#13, 90, 'overlap travel');
   CheckReply('YAESU', 'M090'#13'AZ=9x'#13, -1, 'echo and a damaged reply');
   CheckReply('ALFA SPID', 'W'#4#5#0' ', 90, 'Rot1Prog 450 - 360');
   CheckReply('ALFA SPID', 'zzWqW'#3#6#0' ', 0, 'resynchronises');
   CheckReply('ALFA SPID', 'W4500'#1#0#0#0#0#0'/ ', -1, 'the turn command echoed');
   CheckReply('RC2800', 'A P=  98.1 S=9 MV'#13, 98, 'moving form');
   CheckReply('RC2800', 'A=43.7 S=9 M'#13#10, 43, 'short form');
   CheckReply('RC2800', 'A'#13'A90'#13'E P= 10.0 S=9 S'#13'A ERR=05'#13, -1,
      'echoes, elevation and errors');
   CheckReply('BG030', #10'A11W247R'#13, 247, 'turning');
   CheckReply('BG030', 'junk'#13#10'A11W005H'#13, 5, 'stopped, after noise');
   CheckReply('BG030', #10'A11W090'#13, -1, 'our own turn echoed');
   CheckReply('PSTROTATOR', 'AZ:47'#13, 47, 'PstRotator, as measured');
   CheckReply('PSTROTATOR', 'AZ:047'#13#10, 47, 'leading zero');
   CheckReply('PSTROTATOR', 'AZ:47.4'#13, 47, 'decimals round down');
   CheckReply('PSTROTATOR', 'AZ:47.5'#13, 48, 'and up');
   CheckReply('PSTROTATOR', 'AZ:359.6'#13, 0, 'rounds to north');
   CheckReply('PSTROTATOR', 'AZ:360'#13, 0, '360 is north');
   CheckReply('PSTROTATOR', 'AZ:361'#13, -1, 'out of range');
   CheckReply('PSTROTATOR', 'EL:12'#13, -1, 'elevation is not an azimuth');
   CheckReply('PSTROTATOR', 'AZ:'#13, -1, 'no number');
   CheckReply('PSTROTATOR', 'AZ:4x'#13, -1, 'a damaged reply');
   CheckReply('PSTROTATOR', 'EL:12'#13'AZ:90'#13, 90, 'an azimuth after other lines');
end;

procedure TRotatorFactoryTests.Test_PrefillRule;
var
   state: TRotatorPrefill;
   box: string;

   procedure Step(const aCall: string; aEditing: boolean; const aExpected, aWhat: string);
   var
      next: string;
   begin
      if RotatorPrefillDestination(state, aCall, box, aEditing, next) then
         begin
         box := next;
         end;
      CheckEquals(aExpected, box, aWhat);
   end;

begin
   BeginTest('Rotator destination pre-fill from the call window');
   state := Default(TRotatorPrefill);
   box := '';
   Step('K4', False, 'K4', 'a call entered before the window opens fills it');
   Step('K4ABC', False, 'K4ABC', 'and follows the typing');
   Step('', False, '', 'clearing the call clears the auto-fill');
   Step('14025', False, '', 'a frequency is not a destination');
   Step('VE3', False, 'VE3', 'next call');
   box := '270';
   Step('VE3XX', False, '270', 'operator text is kept');
   Step('', False, '270', 'and survives the call being cleared');
   box := '';
   Step('G4', True, '', 'nothing while presets are being edited');
   Step('G4', False, 'G4', 'applied afterwards');
   box := '';
   Step('G4', False, '', 'an operator who empties the box is left alone');

   (* A PRESET IS REPLACEABLE: it left the next call out of the box. *)
   box := '045';
   RotatorPrefillPresetShown(state, box);
   Step('G4', False, '045', 'the same call leaves the preset showing');
   Step('DL1', False, 'DL1', 'the next call replaces it');
   box := '090';
   RotatorPrefillPresetShown(state, box);
   Step('', False, '', 'clearing the call clears a preset too');
end;

procedure TRotatorFactoryTests.Test_RT21TCPPollAndStop;
var
   server: TIdTCPServer;
   link: TRT21TCPLink;
   heading, i: integer;
   tick: QWord;
begin
   BeginTest('RT-21 TCP link reads the heading and sends a bare stop');
   FRT21Connects := 0;
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   FRT21Move := TEvent.Create(nil, False, False, '');
   server := TIdTCPServer.Create(nil);
   try
      server.Bindings.Add.IP := '127.0.0.1';
      server.OnExecute := RT21Exchange;
      server.Active := True;
      link := TRT21TCPLink.Create('127.0.0.1', server.Bindings[0].Port);
      try
         CheckFalse(link.LatestHeading(heading, tick), 'nothing before a read');
         link.RequestHeading;
         for i := 1 to 400 do
            begin
            if link.LatestHeading(heading, tick) then
               begin
               Break;
               end;
            Sleep(10);
            end;
         CheckTrue(link.LatestHeading(heading, tick), 'a reading arrived');
         CheckEquals(38, heading, 'the controller''s own heading');
         FRT21Stops := 0;
         CheckFalse(link.QueueStop(TBytes.Create(Ord(';'))), 'no turn to cancel');
         for i := 1 to 400 do
            begin
            if InterlockedCompareExchange(FRT21Stops, 0, 0) > 0 then
               begin
               Break;
               end;
            Sleep(10);
            end;
         CheckEquals(1, InterlockedCompareExchange(FRT21Stops, 0, 0), 'one bare ; on the wire');
      finally
         link.Free;
      end;
   finally
      server.Free;
      FRT21Move.Free;
   end;
end;

procedure TRotatorFactoryTests.Test_RT21MissedHeadingReplies;
var
   server: TIdTCPServer;
   link: TRT21TCPLink;
   heading, i: integer;
   tick, lastTick, started: QWord;

   (* A reading newer than lastTick, within aMs. *)
   function NewReading(aMs: integer): boolean;
   var
      until_: QWord;
   begin
      until_ := GetTickCount64 + QWord(aMs);
      repeat
         Result := link.LatestHeading(heading, tick) and (tick <> lastTick);
         if not Result then
            begin
            Sleep(10);
            end;
      until Result or (GetTickCount64 >= until_);
      if Result then
         begin
         lastTick := tick;
         end;
   end;

begin
   BeginTest('RT-21 retries a missed heading reply on the same connection');
   FRT21Connects := 0;
   FRT21Silent := 0;
   FRT21Extra := 0;
   FRT21Stops := 0;
   FRT21Identity := 'RT-21 4.13.2';
   FRT21Status := '38.0;';
   server := TIdTCPServer.Create(nil);
   try
      server.Bindings.Add.IP := '127.0.0.1';
      server.OnConnect := RT21Connected;
      server.OnExecute := RT21Exchange;
      server.Active := True;
      link := TRT21TCPLink.Create('127.0.0.1', server.Bindings[0].Port);
      try
         lastTick := 0;
         link.RequestHeading;
         CheckTrue(NewReading(4000), 'first reading');

         (* Armed only now: on a new connection the identity replies would
           swallow the extra one. *)
         FRT21Extra := 1;
         link.RequestHeading;
         CheckTrue(NewReading(4000), 'the reading that leaves a late one behind');

         (* Let the unasked '99.0' arrive and wait in the socket. *)
         Sleep(300);
         link.RequestHeading;
         CheckTrue(NewReading(4000), 'second reading');
         CheckEquals(38, heading, 'the late bytes were discarded, not read');

         FRT21Silent := 2;
         link.RequestHeading;
         CheckTrue(NewReading(5000), 'the third attempt answered');
         CheckEquals(1, InterlockedCompareExchange(FRT21Connects, 0, 0),
                     'two missed replies kept the connection');

         (* A Stop asked for while a reply is missing does not wait out the
           retries (three of them are 2.1 s). *)
         FRT21Queries := 0;
         FRT21Silent := 3;
         link.RequestHeading;
         for i := 1 to 400 do
            begin
            if InterlockedCompareExchange(FRT21Queries, 0, 0) > 0 then
               begin
               Break;
               end;
            Sleep(5);
            end;
         started := GetTickCount64;
         link.QueueStop(TBytes.Create(Ord(';')));
         for i := 1 to 400 do
            begin
            if InterlockedCompareExchange(FRT21Stops, 0, 0) > 0 then
               begin
               Break;
               end;
            Sleep(5);
            end;
         CheckEquals(1, InterlockedCompareExchange(FRT21Stops, 0, 0), 'the stop arrived');
         CheckTrue(GetTickCount64 - started < 1500, 'before the retries would have ended');
         CheckEquals(1, InterlockedCompareExchange(FRT21Connects, 0, 0),
                     'on the same connection');

         FRT21Silent := 3;
         link.RequestHeading;
         for i := 1 to 500 do
            begin
            if not link.LatestHeading(heading, tick) then
               begin
               Break;
               end;
            Sleep(10);
            end;
         CheckFalse(link.LatestHeading(heading, tick), 'three misses give the connection up');
      finally
         link.Free;
         FRT21Silent := 0;
      end;
   finally
      server.Free;
   end;
end;

procedure TRotatorFactoryTests.RunAllTests;
begin
   Test_StopAndQueryFrames;
   Test_HeadingParsers;
   Test_PrefillRule;
   Test_RT21TCPPollAndStop;
   Test_RT21MissedHeadingReplies;
   Test_AllRotatorsAreRegistered;
   Test_RotatorTypeCommandUsesRegistry;
   Test_RCFMoveFrames;
   Test_RT21MoveAndReplies;
   Test_RT21TCPProbeAndTurn;
   Test_RT21FindWithOneClientController;
   Test_ReconfigureKeepsAnUnchangedRotator;
   Test_AntennaOffsetShapesTheTurn;
   Test_N1MMRotorMessages;
   Test_HeadingWithinBeam;
   Test_RT21TurnDroppedNoticeWording;
   Test_RT21DropDuringFindIsShownAndNotReplayed;
   Test_RT21DisconnectRecoversWithoutReplay;
   Test_ActiveRotatorEndpointKey;
   Test_ABandWithNoAntennaTurnsNothing;
   Test_NoAntennasTurnsTheFirstOnEveryBand;
   Test_SharedBandWarning;
   Test_LegacyRotatorTypeTcpStillLoads;
   Test_YaesuMatchesTheLegacyFormat;
   Test_OrionMatchesTheLegacyFormat;
   Test_DCU1SendsTargetAndStartTogether;
   Test_AlfaSpidFrameIsThirteenBytes;
   Test_AlfaSpidAddsThreeSixtyLikeTheLegacyCode;
   Test_PSTRotatorIsTextAndNotSerial;
   Test_AzimuthIsNormalisedOnce;
   Test_RotatorHeadingNumbersAndPaths;
   Test_RotatorHeadingPrefixes;
   Test_SerialProfiles;
   Test_UnknownRotatorIsNilNotAnException;
   Test_StopIsRefusedWhenNotSupported;
end;

end.
