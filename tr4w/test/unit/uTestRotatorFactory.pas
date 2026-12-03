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
   SysUtils, SyncObjs, IdContext, uTR4WTestFramework;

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
   i: integer;
begin
   BeginTest('ROTATOR TYPE accepts NONE and the registered IDs');
   ids := RegisteredRotatorIds;
   values := Settings.AllowedValuesForCommand('ROTATOR TYPE');
   CheckEquals(Length(ids) + 1, Length(values), 'settings vocabulary count');
   CheckEquals('NONE', values[0], 'legacy disable token');
   for i := 0 to High(ids) do
      begin
      CheckEquals(ids[i], values[i + 1], 'registry ID in settings');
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
      found := FindRT21('127.0.0.1', port, nil);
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
