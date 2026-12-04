unit uTestElecraftBandReport;
{$I ..\..\src\tr4w.inc}

(*
  ISSUE #412: THE ELECRAFT BN REPORT, AND THE BN THE PROGRAM SENDS.

  On 2026-11-30 a K4 on its 30m band setting, tuned to 12,918.510 kHz, made
  TR4W send BN;BN$;MD;MD$;DT;DT$;FA;FB;IF;IF$;FP;FP$; 38,710 times in 29
  seconds while the band display flipped 20m/30m.  BN04 wrote 30m, FA and IF
  wrote 20m from the frequency, and the BN arm re-queried whenever the two
  disagreed -- and the re-query asked for both again.

  What is pinned here, with no transport (the probes write the wire down):
  - BN re-queries once per CHANGE of the number, per VFO, and never on a
    repeat -- the storm sequence sends exactly one re-query;
  - BN writes no band: the band is the frequency's, on either VFO;
  - BN$ is VFO B's report and touches nothing of VFO A;
  - a new link forgets the last link's BN, so its first BN re-queries;
  - a fresh radio's connect-time replies settle, and VFO B gets its band from
    the FB the re-query asks for;
  - SetBand sends the Elecraft BN code for every band, on both drivers -- the
    K4 used to send Ord(band), one band off.

  And two follow-ups:
  - an IF$ reply writes nothing.  The K4 reference gives IF no '$' form and
    the K4 answers IF$ with a plain IF for VFO A; the old code routed an IF$
    by its payload's VFO field, so one would have overwritten VFO A, RIT,
    XIT and split.  The K4 no longer asks IF$;
  - a serial REOPEN is a new link too: it does not go through Connect, and
    the first BN after it used to find the old value and ask for nothing.
    Likewise the K4's TX-test clock: a reopen forgets TX inhibit, and the
    first poll after it now asks TS; rather than waiting up to 5 s.
*)

interface

uses
   uTR4WTestFramework, uFactoryRadioBase;

type
   TElecraftBandReportTests = class(TTestCase)
   protected
      procedure Test_K4_StormSequence_OneRequery_BandFromFrequency;
      procedure Test_Serial_StormSequence_OneRequery_BandFromFrequency;
      procedure Test_K4_BNDollar_DoesNotTouchVFOA;
      procedure Test_K4_EachVFOTrackedSeparately;
      procedure Test_K4_NewLink_FirstBNRequeries;
      procedure Test_K4_FreshRadio_ConnectRepliesSettle;
      procedure Test_K4_SetBand_SendsTheElecraftCode;
      procedure Test_Serial_SetBand_SendsTheElecraftCode;
      procedure CheckDollarIFWouldMoveA;
      procedure PlayIFDollar(r: TFactoryRadioBase);
      procedure Test_K4_IFDollar_WritesNothing;
      procedure Test_Serial_IFDollar_WritesNothing;
      procedure Test_K4_AsksNoIFDollar;
      procedure Test_K4_AsksNoXTDollar;
      procedure Test_OnOff_AcceptsOnlyZeroAndOne;
      procedure PlayXITReports(r: TFactoryRadioBase);
      procedure Test_K4_XTQuestion_ChangesNoXIT;
      procedure Test_Serial_XTQuestion_ChangesNoXIT;
      procedure Test_Serial_Reopen_FirstBNRequeries;
      procedure Test_K4Serial_Reopen_FirstBNRequeries;
      procedure Test_K4Serial_Reopen_AsksTXTestAtOnce;
      procedure Test_K4Network_PollAsksNoTXTest;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, StrUtils, VC, uRadioBand, uRadioElecraftK4,
   uRadioElecraftSerial, uRadioElecraftBase, uElecraftIF, uSerialPort;

type
   (* The shipped K4, with the wire written down instead of sent. *)
   TK4BandProbe = class(TK4Radio)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      procedure UseImpossiblePort;
   end;

   (* The shipped K3/KX3 base, likewise. *)
   TSerialBandProbe = class(TElecraftSerial)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      procedure UseImpossiblePort;
   end;

const
   K4_REQUERY     = 'BN;BN$;MD;MD$;DT;DT$;FA;FB;IF;FP;FP$;';
   SERIAL_REQUERY = 'BN;BN$;MD;MD$;DT;DT$;FA;FB;IF;FP;FP$;';

   (* A device no machine has, so ReopenSerialPort runs its whole attempt --
     close, reset, open -- and the open fails without touching real hardware.
     The successful-open branch is therefore NOT exercised here. *)
{$IFDEF WINDOWS}
   IMPOSSIBLE_PORT = '\\.\TR4W_TEST_NO_SUCH_DEVICE';
{$ELSE}
   IMPOSSIBLE_PORT = '/dev/tr4w-test-no-such-device';
{$ENDIF}

   (* A plain IF as the K4 sent it on 2026-11-30 (VFO A, 20m CW, nothing on). *)
   PLAIN_IF  = 'IF00014005000     +000000 0003000001 ';
   (* An IF$ that, routed by its own 'v' field (0 = A), would set A to 7.025
     MHz with RIT on at +500 Hz and split on -- every value different. *)
   DOLLAR_IF = 'IF$00007025000     +050010 0002001001 ';

   (* The frequency in the issue's log: inside the 20m range FreqToRadioBand
     uses (11..15 MHz), with the radio's band setting on 30m (BN04). *)
   STORM_FA = 'FA00012918510';
   STORM_IF = 'IF00012918510     -000000 0003000001 ';

procedure TK4BandProbe.SendToRadio(s: string);
begin
   sent := sent + s;
end;

procedure TSerialBandProbe.SendToRadio(s: string);
begin
   sent := sent + s;
end;

(* A serial port object for ReopenSerialPort to close and reopen.  The radio's
  destructor frees it. *)
procedure TK4BandProbe.UseImpossiblePort;
begin
   Self.serialPort := Serial1;
   Self.serialPortObj := TSerialPort.Create(IMPOSSIBLE_PORT);
end;

procedure TSerialBandProbe.UseImpossiblePort;
begin
   Self.serialPort := Serial1;
   Self.serialPortObj := TSerialPort.Create(IMPOSSIBLE_PORT);
end;

(* How many times aNeedle appears in aHay, not overlapping. *)
function CountOf(const aNeedle, aHay: string): integer;
var
   p: integer;
begin
   Result := 0;
   p := PosEx(aNeedle, aHay, 1);
   while p > 0 do
      begin
      Inc(Result);
      p := PosEx(aNeedle, aHay, p + Length(aNeedle));
      end;
end;

(* The BN code the Elecraft manuals give, written out here independently of
  the driver's table: '' for a band BN cannot name. *)
function ExpectedBN(band: TRadioBand): string;
begin
   case band of
      rb160m: Result := 'BN00;';
      rb80m:  Result := 'BN01;';
      rb60m:  Result := 'BN02;';
      rb40m:  Result := 'BN03;';
      rb30m:  Result := 'BN04;';
      rb20m:  Result := 'BN05;';
      rb17m:  Result := 'BN06;';
      rb15m:  Result := 'BN07;';
      rb12m:  Result := 'BN08;';
      rb10m:  Result := 'BN09;';
      rb6m:   Result := 'BN10;';
   else
      begin
      Result := '';
      end;
   end;
end;

(* The issue's sequence, played many times: the radio says BN04 while the
  dial is at 12.918510 MHz, and answers every re-query with the same.  The
  caller has already settled VFO B's BN, so only VFO A's report is new.
  No IF$: that has its own tests below. *)
procedure PlayStorm(r: TFactoryRadioBase);
var
   i: integer;
begin
   for i := 1 to 100 do
      begin
      r.ProcessMsg('BN04');
      r.ProcessMsg('BN$05');
      r.ProcessMsg(STORM_FA);
      r.ProcessMsg(STORM_IF);
      end;
end;

procedure TElecraftBandReportTests.Test_K4_StormSequence_OneRequery_BandFromFrequency;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: BN04 at 12.918510 MHz, repeated -- one re-query, band from the frequency');
   r := TK4BandProbe.Create;
   try
      (* The first message runs Initialize; settle VFO B's BN; then count. *)
      r.ProcessMsg('BN$05');
      r.sent := '';

      PlayStorm(r);
      CheckEquals(1, CountOf(K4_REQUERY, r.sent),
                  'a repeated BN04 must re-query ONCE -- the 2026-11-30 log has 38,710');
      CheckEquals(12918510, r.frequency[nrVFOA], 'precondition: the FA was parsed');
      CheckTrue(r.band[nrVFOA] = rb20m,
                'the band is the frequency''s (12.9 MHz = 20m), not BN''s 30m');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_Serial_StormSequence_OneRequery_BandFromFrequency;
var
   r: TSerialBandProbe;
begin
   BeginTest('K3/KX3: the same sequence -- one re-query, band from the frequency');
   r := TSerialBandProbe.Create;
   try
      r.ProcessMsg('BN$05');
      r.sent := '';

      PlayStorm(r);
      CheckEquals(1, CountOf(SERIAL_REQUERY, r.sent),
                  'a repeated BN04 must re-query ONCE on the serial driver too');
      CheckEquals(0, CountOf('IF$', r.sent),
                  'the serial re-query carries no IF$ -- that is the K4''s');
      CheckTrue(r.band[nrVFOA] = rb20m,
                'the band is the frequency''s (12.9 MHz = 20m), not BN''s 30m');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_K4_BNDollar_DoesNotTouchVFOA;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: BN$ is VFO B''s report and writes nothing of VFO A');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('FA00014025000');
      r.ProcessMsg('FB00007025000');
      CheckTrue(r.band[nrVFOA] = rb20m, 'precondition: A on 20m from FA');
      CheckTrue(r.band[nrVFOB] = rb40m, 'precondition: B on 40m from FB');

      r.ProcessMsg('BN$04');
      CheckTrue(r.band[nrVFOA] = rb20m, 'BN$04 must not write VFO A''s band (it used to)');
      CheckTrue(r.band[nrVFOB] = rb40m, 'and writes no band on B either: FB says 40m');
      CheckEquals(14025000, r.frequency[nrVFOA], 'nor A''s frequency');

      r.ProcessMsg('BN09');
      CheckTrue(r.band[nrVFOA] = rb20m, 'BN writes no band on A: FA says 20m');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_K4_EachVFOTrackedSeparately;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: BN and BN$ each remember their own last value');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('FA00014025000');
      r.sent := '';

      r.ProcessMsg('BN05');
      CheckEquals(1, CountOf(K4_REQUERY, r.sent), 'A''s first BN re-queries');
      r.ProcessMsg('BN$05');
      CheckEquals(2, CountOf(K4_REQUERY, r.sent),
                  'B''s first BN$ re-queries too, although A said the same number');
      r.ProcessMsg('BN05');
      r.ProcessMsg('BN$05');
      CheckEquals(2, CountOf(K4_REQUERY, r.sent), 'repeats re-query nothing');

      r.ProcessMsg('BN$03');
      CheckEquals(3, CountOf(K4_REQUERY, r.sent), 'B''s setting moved: one re-query');
      r.ProcessMsg('BN05');
      CheckEquals(3, CountOf(K4_REQUERY, r.sent), 'A''s did not: nothing');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_K4_NewLink_FirstBNRequeries;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: a new link forgets the last link''s BN -- its first BN re-queries');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('FA00014025000');
      r.sent := '';

      r.ProcessMsg('BN05');
      r.ProcessMsg('BN05');
      CheckEquals(1, CountOf(K4_REQUERY, r.sent), 'precondition: one re-query on this link');

      (* No address: the attempt goes nowhere, but it is a new link. *)
      r.Connect;
      r.ProcessMsg('BN05');
      CheckEquals(2, CountOf(K4_REQUERY, r.sent),
                  'the same BN on a NEW link must re-query: the remembered value ' +
                  'belongs to the old one');
   finally
      r.Free;
   end;
end;

(* A fresh K4, as Initialize leaves it: BN and BN$ arrive, each re-queries
  once, and the answers to the re-query settle -- no third one, however often
  they are repeated.  VFO B's band then comes from FB, which only the
  re-query asks for (Connect and Initialize never ask FB). *)
procedure TElecraftBandReportTests.Test_K4_FreshRadio_ConnectRepliesSettle;
var
   r: TK4BandProbe;
   i: integer;
begin
   BeginTest('K4: a fresh radio''s replies settle after one re-query per VFO');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('BN04');
      r.ProcessMsg('BN$05');
      CheckEquals(2, CountOf(K4_REQUERY, r.sent), 'one re-query per VFO''s first report');

      for i := 1 to 20 do
         begin
         r.ProcessMsg('BN04');
         r.ProcessMsg('BN$05');
         r.ProcessMsg('MD3');
         r.ProcessMsg('MD$3');
         r.ProcessMsg(STORM_FA);
         r.ProcessMsg('FB00014025000');
         r.ProcessMsg(STORM_IF);
         end;
      CheckEquals(2, CountOf(K4_REQUERY, r.sent), 'the answers re-query nothing');
      CheckTrue(r.band[nrVFOA] = rb20m, 'A: band from FA/IF');
      CheckTrue(r.band[nrVFOB] = rb20m, 'B: band from FB, with no BN$ write');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_K4_SetBand_SendsTheElecraftCode;
var
   r: TK4BandProbe;
   b: TRadioBand;
begin
   BeginTest('K4: SetBand sends the Elecraft BN code for every band (not Ord(band))');
   r := TK4BandProbe.Create;
   try
      for b := Low(TRadioBand) to High(TRadioBand) do
         begin
         r.sent := '';
         r.SetBand(b, nrVFOA);
         CheckEquals(ExpectedBN(b), r.sent, Format('band ordinal %d', [Ord(b)]));
         end;
      r.sent := '';
      r.SetBand(rb30m, nrVFOA);
      CheckTrue(r.sent <> 'BN 5;', '"BN 5;" was the defect: the K4''s 20m, for 30m');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_Serial_SetBand_SendsTheElecraftCode;
var
   r: TSerialBandProbe;
   b: TRadioBand;
begin
   BeginTest('K3/KX3: SetBand sends the Elecraft BN code for every band');
   r := TSerialBandProbe.Create;
   try
      for b := Low(TRadioBand) to High(TRadioBand) do
         begin
         r.sent := '';
         r.SetBand(b, nrVFOA);
         CheckEquals(ExpectedBN(b), r.sent, Format('band ordinal %d', [Ord(b)]));
         end;
   finally
      r.Free;
   end;
end;

(* The IF$ payload is a VALID IF that names VFO A, so a driver routing it by
  its own 'v' field -- the old code -- would have applied all of it to A.
  Checked here, so the tests below cannot pass by the payload being junk. *)
procedure TElecraftBandReportTests.CheckDollarIFWouldMoveA;
var
   info: TElecraftIF;
begin
   CheckTrue(ParseElecraftIF(Copy(DOLLAR_IF, 4, MaxInt), info) = ifeNone,
               'precondition: the IF$ payload decodes');
   CheckEquals(7025000, info.FrequencyHz, 'precondition: 7.025 MHz');
   CheckFalse(info.RXVFOIsB, 'precondition: it names VFO A');
   CheckTrue(info.RITOn and info.SplitOn, 'precondition: RIT and split on');
end;

(* Apply PLAIN_IF and an FB, then an IF$: nothing of either VFO may move. *)
procedure TElecraftBandReportTests.PlayIFDollar(r: TFactoryRadioBase);
begin
   r.ProcessMsg(PLAIN_IF);
   r.ProcessMsg('FB00014030000');
   CheckEquals(14005000, r.frequency[nrVFOA], 'precondition: A from the plain IF');
   CheckFalse(r.IsSplitEnabled, 'precondition: split off');

   r.ProcessMsg(DOLLAR_IF);
   CheckEquals(14005000, r.frequency[nrVFOA], 'IF$ must not write VFO A''s frequency');
   CheckEquals(14030000, r.frequency[nrVFOB], 'nor VFO B''s');
   CheckTrue(r.mode[nrVFOA] = rmCW, 'nor A''s mode (the IF$ says USB)');
   CheckEquals(0, r.RITOffset[nrVFOA], 'nor the RIT offset');
   CheckFalse(r.IsSplitEnabled, 'nor split');
end;

procedure TElecraftBandReportTests.Test_K4_IFDollar_WritesNothing;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: an IF$ reply writes nothing (IF has no VFO B form)');
   CheckDollarIFWouldMoveA;
   r := TK4BandProbe.Create;
   try
      PlayIFDollar(r);
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_Serial_IFDollar_WritesNothing;
var
   r: TSerialBandProbe;
begin
   BeginTest('K3/KX3: an IF$ reply writes nothing');
   CheckDollarIFWouldMoveA;
   r := TSerialBandProbe.Create;
   try
      PlayIFDollar(r);
   finally
      r.Free;
   end;
end;

(* The K4 reference (rev D5, as QK4 transcribes it) lists IF as 'IF;' with no
  sub-receiver form, and the 2026-11-30 log shows IF$ answered by a second
  plain IF.  Not on connect, not in the re-query. *)
procedure TElecraftBandReportTests.Test_K4_AsksNoIFDollar;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: IF$ is never asked (Initialize, re-query)');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('BN05');      (* the first message runs Initialize, then re-queries *)
      CheckTrue(Pos('IF;', r.sent) > 0, 'precondition: IF is asked');
      CheckEquals(0, CountOf('IF$', r.sent), 'IF$ is not');
   finally
      r.Free;
   end;
end;

(* XT likewise has no '$' form in the reference, and the K4 answered every
  XT$; in the 2026-11-30 log with 'XT?'. *)
procedure TElecraftBandReportTests.Test_K4_AsksNoXTDollar;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: XT$ is never asked (Initialize, re-query)');
   r := TK4BandProbe.Create;
   try
      r.ProcessMsg('BN05');
      CheckTrue(Pos('XT;', r.sent) > 0, 'precondition: XT is asked');
      CheckTrue(Pos('RT$;', r.sent) > 0, 'precondition: RT$ (a real $ form) still is');
      CheckEquals(0, CountOf('XT$', r.sent), 'XT$ is not');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_OnOff_AcceptsOnlyZeroAndOne;
var
   isOn: boolean;
begin
   BeginTest('ElecraftOnOff: only a plain 0 or 1 is an on/off report');
   isOn := True;
   CheckTrue(ElecraftOnOff('0', isOn) and (not isOn), '0 is off');
   CheckTrue(ElecraftOnOff('1', isOn) and isOn, '1 is on');
   CheckFalse(ElecraftOnOff('?', isOn), '''?'' (an unaccepted command) is not off');
   CheckTrue(isOn, 'and leaves the value alone');
   CheckFalse(ElecraftOnOff('', isOn), 'empty');
   CheckFalse(ElecraftOnOff('10', isOn), 'two characters');
   CheckFalse(ElecraftOnOff(' 1', isOn), 'a leading space');
end;

(* XT1 sets A's XIT; then 'XT?' (the K4's answer to XT$;) and a valid-looking
  'XT$0' must change neither VFO; then XT0 still clears it. *)
procedure TElecraftBandReportTests.PlayXITReports(r: TFactoryRadioBase);
var
   bBefore: boolean;
begin
   r.ProcessMsg('XT1');
   CheckTrue(r.IsXITOn[nrVFOA], 'precondition: XT1 sets A''s XIT');
   bBefore := r.IsXITOn[nrVFOB];

   r.ProcessMsg('XT?');
   CheckTrue(r.IsXITOn[nrVFOA], '''XT?'' must not switch A''s XIT off (it used to)');
   CheckTrue(r.IsXITOn[nrVFOB] = bBefore, '''XT?'' must not change B''s');

   r.ProcessMsg('XT$0');
   CheckTrue(r.IsXITOn[nrVFOA], 'an XT$ reply must not change A''s XIT');
   CheckTrue(r.IsXITOn[nrVFOB] = bBefore, 'nor B''s: XT has no VFO B form');

   r.ProcessMsg('XT0');
   CheckFalse(r.IsXITOn[nrVFOA], 'a plain XT0 still clears it');
end;

procedure TElecraftBandReportTests.Test_K4_XTQuestion_ChangesNoXIT;
var
   r: TK4BandProbe;
begin
   BeginTest('K4: XT? and XT$ replies change no XIT state');
   r := TK4BandProbe.Create;
   try
      PlayXITReports(r);
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_Serial_XTQuestion_ChangesNoXIT;
var
   r: TSerialBandProbe;
begin
   BeginTest('K3/KX3: XT? and XT$ replies change no XIT state');
   r := TSerialBandProbe.Create;
   try
      PlayXITReports(r);
   finally
      r.Free;
   end;
end;

(* BN05 twice on one link (one re-query), then a serial reopen, then BN05: the
  reopen is a new link, so the same BN must re-query again. *)
procedure TElecraftBandReportTests.Test_Serial_Reopen_FirstBNRequeries;
var
   r: TSerialBandProbe;
begin
   BeginTest('K3/KX3: a serial reopen is a new link -- its first BN re-queries');
   r := TSerialBandProbe.Create;
   try
      r.UseImpossiblePort;
      r.ProcessMsg('FA00014025000');
      r.sent := '';
      r.ProcessMsg('BN05');
      r.ProcessMsg('BN05');
      CheckEquals(1, CountOf(SERIAL_REQUERY, r.sent), 'precondition: one re-query on this link');

      CheckFalse(r.ReopenSerialPort, 'precondition: the impossible port does not open');
      r.ProcessMsg('BN05');
      CheckEquals(2, CountOf(SERIAL_REQUERY, r.sent),
                  'the same BN after a REOPEN must re-query: the reopen does not ' +
                  'go through Connect, and used to keep the old link''s value');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.Test_K4Serial_Reopen_FirstBNRequeries;
var
   r: TK4BandProbe;
begin
   BeginTest('K4 on serial: a reopen is a new link -- its first BN re-queries');
   r := TK4BandProbe.Create;
   try
      r.UseImpossiblePort;
      r.ProcessMsg('FA00014025000');
      r.sent := '';
      r.ProcessMsg('BN05');
      r.ProcessMsg('BN05');
      CheckEquals(1, CountOf(K4_REQUERY, r.sent), 'precondition: one re-query on this link');

      CheckFalse(r.ReopenSerialPort, 'precondition: the impossible port does not open');
      r.ProcessMsg('BN05');
      CheckEquals(2, CountOf(K4_REQUERY, r.sent), 'the same BN after a REOPEN must re-query');
   finally
      r.Free;
   end;
end;

(* A poll asks TS; then the 5 s clock holds the next one back.  A serial
  reopen forgets TX inhibit (base) and must re-arm that clock, so the very
  next poll asks again -- as Connect does by asking directly. *)
procedure TElecraftBandReportTests.Test_K4Serial_Reopen_AsksTXTestAtOnce;
var
   r: TK4BandProbe;
begin
   BeginTest('K4 on serial: the first poll after a reopen asks TS; at once');
   r := TK4BandProbe.Create;
   try
      r.UseImpossiblePort;
      r.PollRadioState;
      CheckEquals(1, CountOf('TS;', r.sent), 'precondition: the first poll asks TS;');
      r.sent := '';
      r.PollRadioState;
      CheckEquals(0, CountOf('TS;', r.sent), 'precondition: the clock holds the next one back');

      CheckFalse(r.ReopenSerialPort, 'precondition: the impossible port does not open');
      r.sent := '';
      r.PollRadioState;
      CheckEquals(1, CountOf('TS;', r.sent),
                  'the first poll after a REOPEN must ask TS;: the reopen forgot ' +
                  'TX inhibit, and used to wait up to 5 s to ask again');
   finally
      r.Free;
   end;
end;

(* The network K4 is on AI5 and pushes TS itself (NY4I, 2026-12-04). *)
procedure TElecraftBandReportTests.Test_K4Network_PollAsksNoTXTest;
var
   r: TK4BandProbe;
begin
   BeginTest('K4 on the network: the poll asks no TS;');
   r := TK4BandProbe.Create;
   try
      r.PollRadioState;
      CheckEquals(1, CountOf('PING;', r.sent), 'precondition: this is the network poll');
      CheckEquals(0, CountOf('TS;', r.sent), 'the network poll must not ask TS;');
   finally
      r.Free;
   end;
end;

procedure TElecraftBandReportTests.RunAllTests;
begin
   Test_K4Network_PollAsksNoTXTest;
   Test_K4_StormSequence_OneRequery_BandFromFrequency;
   Test_Serial_StormSequence_OneRequery_BandFromFrequency;
   Test_K4_BNDollar_DoesNotTouchVFOA;
   Test_K4_EachVFOTrackedSeparately;
   Test_K4_NewLink_FirstBNRequeries;
   Test_K4_FreshRadio_ConnectRepliesSettle;
   Test_K4_SetBand_SendsTheElecraftCode;
   Test_Serial_SetBand_SendsTheElecraftCode;
   Test_K4_IFDollar_WritesNothing;
   Test_Serial_IFDollar_WritesNothing;
   Test_K4_AsksNoIFDollar;
   Test_K4_AsksNoXTDollar;
   Test_OnOff_AcceptsOnlyZeroAndOne;
   Test_K4_XTQuestion_ChangesNoXIT;
   Test_Serial_XTQuestion_ChangesNoXIT;
   Test_Serial_Reopen_FirstBNRequeries;
   Test_K4Serial_Reopen_FirstBNRequeries;
   Test_K4Serial_Reopen_AsksTXTestAtOnce;
end;

end.
