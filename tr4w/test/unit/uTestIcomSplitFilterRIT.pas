unit uTestIcomSplitFilterRIT;
{$I ..\..\src\tr4w.inc}

(*
  AN ICOM IN SPLIT, ITS FILTER, AND THE SHIFT KEYS (NY4I on an IC-7110,
  2026-12-27). The frames are the ones the radio sent and accepted that day.

    - key-down in split pushes the TRANSMIT VFO's mode and frequency with
      nothing to say so; VFO A must keep its own;
    - the operator's filter choice goes out with every mode set, and reaches
      the driver from the stored radio definition. Every link of that chain
      looked right while a global integer named Icom_Filter_Width hid the list
      of legal values, so 1, 2 and 3 were all refused;
    - RIT has a sign byte, and without it a negative offset went positive;
    - the Shift keys step the VFO 20 Hz and RIT 10 Hz.

  NO TRANSPORT: the probe records what the driver emits.
*)

interface

uses
   SysUtils, uTR4WTestFramework, uFactoryRadioBase, uRadioIcom7110, uRadioIcom7100,
   uRadioIcom9700, uRadioBand,
   LogRadio;

type
   TIcomSplitFilterRITTests = class(TTestCase)
   protected
      procedure Test_SplitKeyDownLeavesVFOAsMode;
      procedure Test_SplitKeyDownLeavesVFOAsFrequency;
      procedure Test_AModePushOutOfSplitIsVFOAs;
      procedure Test_SubReceiverNeverReachesTheVFOs;
      procedure Test_OnlyAFrameForTR4WIsAnAnswer;
      procedure Test_SatelliteModeSetsNothing;
      procedure Test_FirstFrameSaysSatelliteModeIsOn;
      procedure Test_ARefusedVFOCommandAsksForSatelliteMode;
      procedure Test_VFOAIsSetOnMainByName;
      procedure Test_TheFilterChoiceGoesWithTheMode;
      procedure Test_EveryStoredFilterChoiceReachesTheRadio;
      procedure Test_RITCarriesItsSign;
      procedure Test_ShiftKeysStepTheVFO;
      procedure Test_ShiftKeysStepRIT;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uRadioConfigApply;   (* ApplyJSONOwnedRadioKey *)

type
   TIcom7110Probe = class(TIcom7110Radio)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      (* A frame from the radio, to everyone as a push is. *)
      procedure Push(const aBody: string);
      (* A frame from the radio to one address. *)
      procedure PushTo(aAddress: Byte; const aBody: string);
      procedure PushFrom(aSource, aAddress: Byte; const aBody: string);
      function Answers: boolean;
   end;

   (* Takes a pushed frequency straight into the active VFO out of split. *)
   TIcom7100Probe = class(TIcom7100Radio)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      procedure Push(const aBody: string);
   end;

   TIcom9700Probe = class(TIcom9700Radio)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      procedure Answer(const aBody: string);
   end;

(* One Char per byte, by codepoint -- see uTestTenTecModeSet.CivBytes. *)
function CivBytes(const a: array of Byte): string;
var
   i: Integer;
begin
   Result := '';
   for i := Low(a) to High(a) do
      begin
      Result := Result + Char(a[i]);
      end;
end;

procedure TIcom7110Probe.SendToRadio(s: string);
begin
   sent := sent + s;
end;

procedure TIcom7110Probe.Push(const aBody: string);
begin
   ProcessMsg(CivBytes([$FE, $FE, $00, $BA]) + aBody + CivBytes([$FD]));
end;

procedure TIcom7110Probe.PushTo(aAddress: Byte; const aBody: string);
begin
   PushFrom($BA, aAddress, aBody);
end;

procedure TIcom7110Probe.PushFrom(aSource, aAddress: Byte; const aBody: string);
begin
   ProcessMsg(CivBytes([$FE, $FE, aAddress, aSource]) + aBody + CivBytes([$FD]));
end;

procedure TIcom9700Probe.SendToRadio(s: string);
begin
   sent := sent + s;
   (* An NG names no command: WriteNow records the one it refuses. The port is
     closed, so nothing goes anywhere. *)
   WriteNow(s);
end;

procedure TIcom9700Probe.Answer(const aBody: string);
begin
   ProcessMsg(CivBytes([$FE, $FE, $E0, $A2]) + aBody + CivBytes([$FD]));
end;

function TIcom7110Probe.Answers: boolean;
begin
   Result := HasAnswered;
end;

procedure TIcom7100Probe.SendToRadio(s: string);
begin
   sent := sent + s;
end;

procedure TIcom7100Probe.Push(const aBody: string);
begin
   ProcessMsg(CivBytes([$FE, $FE, $00, $88]) + aBody + CivBytes([$FD]));
end;

procedure TIcomSplitFilterRITTests.Test_SplitKeyDownLeavesVFOAsMode;
var
   r: TIcom7110Probe;
begin
   BeginTest('IC-7110 in split: the transmit VFO''s mode does not land in VFO A');
   r := TIcom7110Probe.Create;
   try
      r.Push(CivBytes([$0F, $01]));             (* split on *)
      r.Push(CivBytes([$26, $00, $03, $00, $02]));
      r.Push(CivBytes([$26, $01, $01, $00, $02]));
      CheckTrue(r.IsSplitEnabled, 'split is on');
      CheckTrue(r.mode[nrVFOA] = rmCW, 'A starts in CW');
      r.sent := '';

      r.Push(CivBytes([$01, $01, $01]));        (* PTT on: VFO B's USB *)
      CheckTrue(r.mode[nrVFOA] = rmCW, 'A is still CW');
      CheckTrue(r.mode[nrVFOB] = rmUSB, 'B is still USB');
      CheckTrue(Pos(CivBytes([$26, $00, $FD]), r.sent) > 0, 'A is asked for by name');
      CheckTrue(Pos(CivBytes([$26, $01, $FD]), r.sent) > 0, 'and B');
      CheckEquals(0, Pos(CivBytes([$1A, $06, $FD]), r.sent),
                  'no $1A $06, whose answer names no VFO either');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_SplitKeyDownLeavesVFOAsFrequency;
var
   r: TIcom7100Probe;
begin
   BeginTest('An Icom that takes a pushed frequency directly does not in split');
   r := TIcom7100Probe.Create;
   try
      r.Push(CivBytes([$00, $00, $00, $24, $07, $00]));
      CheckEquals(7240000, Integer(r.vfo[nrVFOA].Frequency), 'out of split the push is VFO A''s');
      r.Push(CivBytes([$0F, $01]));
      r.sent := '';
      r.Push(CivBytes([$00, $00, $00, $10, $14, $00]));
      CheckEquals(7240000, Integer(r.vfo[nrVFOA].Frequency), 'in split VFO A keeps its own');
      CheckTrue(Pos(CivBytes([$25, $00, $FD]), r.sent) > 0, 'and is asked for by name');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_AModePushOutOfSplitIsVFOAs;
var
   r: TIcom7100Probe;
begin
   BeginTest('One receiver, out of split: a mode push still sets VFO A at once');
   r := TIcom7100Probe.Create;
   try
      r.Push(CivBytes([$0F, $00]));
      r.Push(CivBytes([$01, $03, $02]));
      CheckTrue(r.mode[nrVFOA] = rmCW, 'CW');
   finally
      r.Free;
   end;
end;

(* The frames of 2026-12-28 05:18Z to 05:19Z: MAIN on 14.095.09 CW with
  14.096.09 USB-D beside it, SUB selected on 146.520 FM and then 144.462.5. *)
procedure TIcomSplitFilterRITTests.Test_SubReceiverNeverReachesTheVFOs;
var
   r: TIcom7110Probe;

   procedure MainAnswers;
   begin
      r.Push(CivBytes([$26, $00, $03, $00, $03]));
      r.Push(CivBytes([$26, $01, $01, $01, $01]));
      r.Push(CivBytes([$25, $00, $90, $50, $09, $14, $00]));
      r.Push(CivBytes([$25, $01, $90, $60, $09, $14, $00]));
   end;

   procedure CheckMain(const aWhen: string);
   begin
      CheckTrue(r.mode[nrVFOA] = rmCW, aWhen + ': VFO A is CW');
      CheckEquals(14095090, Integer(r.vfo[nrVFOA].Frequency), aWhen + ': VFO A');
      CheckTrue(r.mode[nrVFOB] = rmData, aWhen + ': VFO B is data');
      CheckEquals(14096090, Integer(r.vfo[nrVFOB].Frequency), aWhen + ': VFO B');
   end;

begin
   BeginTest('IC-7110: selecting or changing SUB leaves MAIN''s VFO A and B alone');
   r := TIcom7110Probe.Create;
   try
      r.Push(CivBytes([$0F, $00]));
      MainAnswers;
      CheckMain('at the start');
      r.sent := '';

      r.Push(CivBytes([$01, $05, $01]));                   (* SUB selected: FM *)
      r.Push(CivBytes([$00, $00, $00, $52, $46, $01]));    (* 146.520 *)
      CheckMain('SUB on 146.520 FM');
      CheckTrue(Pos(CivBytes([$26, $00, $FD]), r.sent) > 0, 'MAIN''s mode is asked for');
      CheckTrue(Pos(CivBytes([$25, $00, $FD]), r.sent) > 0, 'and its frequency');
      CheckEquals(0, Pos(CivBytes([$1A, $06, $FD]), r.sent), 'not the selected receiver''s data mode');
      MainAnswers;

      r.Push(CivBytes([$01, $01, $01]));                   (* 144.462.5 USB *)
      r.Push(CivBytes([$00, $00, $25, $46, $44, $01]));
      r.Push(CivBytes([$1A, $06, $00, $00]));
      CheckMain('SUB on 144.462.5 USB');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_VFOAIsSetOnMainByName;
var
   r: TIcom7110Probe;
   one: TIcom7100Probe;
begin
   BeginTest('IC-7110: VFO A is set with $25 $00 and $26 $00; a one-receiver Icom keeps $05 and $06');
   r := TIcom7110Probe.Create;
   try
      r.SetFrequency(14025000, nrVFOA, rmCW);
      CheckTrue(Pos(CivBytes([$25, $00, $00, $50, $02, $14, $00, $FD]), r.sent) > 0, 'frequency');
      CheckTrue(Pos(CivBytes([$26, $00, $03, $00, $01, $FD]), r.sent) > 0, 'mode');
      CheckEquals(0, Pos(CivBytes([$E0, $05]), r.sent), 'no $05');
      CheckEquals(0, Pos(CivBytes([$E0, $06]), r.sent), 'no $06');
      r.sent := '';
      r.SetMode(rmData, nrVFOA);
      CheckTrue(Pos(CivBytes([$26, $00, $01, $01, $01, $FD]), r.sent) > 0, 'data mode in the same frame');
   finally
      r.Free;
   end;

   one := TIcom7100Probe.Create;
   try
      one.SetFrequency(14025000, nrVFOA, rmCW);
      CheckTrue(Pos(CivBytes([$05, $00, $50, $02, $14, $00, $FD]), one.sent) > 0, 'IC-7100: $05');
      CheckTrue(Pos(CivBytes([$06, $03, $01, $FD]), one.sent) > 0, 'IC-7100: $06');
   finally
      one.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_TheFilterChoiceGoesWithTheMode;
var
   r: TIcom7110Probe;
begin
   BeginTest('The filter choice is sent with the mode, to either VFO');
   r := TIcom7110Probe.Create;
   try
      r.SetMode(rmCW, nrVFOA);
      CheckTrue(Pos(CivBytes([$26, $00, $03, $00, $01, $FD]), r.sent) > 0, 'no choice: FIL1, as before');
      r.ApplyFilterNumber(0);
      r.sent := '';
      r.SetMode(rmCW, nrVFOA);
      CheckTrue(Pos(CivBytes([$26, $00, $03, $00, $01, $FD]), r.sent) > 0, '0 is no choice');

      r.ApplyFilterNumber(3);
      r.sent := '';
      r.SetMode(rmCW, nrVFOA);
      CheckTrue(Pos(CivBytes([$26, $00, $03, $00, $03, $FD]), r.sent) > 0, 'VFO A: FIL3');
      r.sent := '';
      r.SetMode(rmUSB, nrVFOB);
      CheckTrue(Pos(CivBytes([$26, $01, $01, $00, $03, $FD]), r.sent) > 0, 'VFO B: FIL3');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_EveryStoredFilterChoiceReachesTheRadio;
var
   saved: integer;
   i: integer;
begin
   BeginTest('Every legal ICOM FILTER BYTE is accepted from the stored radio');
   saved := Radio1.tIcomFilterWidth;
   try
      for i := 0 to 3 do
         begin
         Radio1.tIcomFilterWidth := -1;
         CheckTrue(ApplyJSONOwnedRadioKey(1, 'ICOM FILTER BYTE', IntToStr(i), False),
                   IntToStr(i) + ' is accepted');
         CheckEquals(i, Radio1.tIcomFilterWidth, IntToStr(i) + ' is on the radio');
         end;
      CheckFalse(ApplyJSONOwnedRadioKey(1, 'ICOM FILTER BYTE', '4', False), '4 is refused');
   finally
      Radio1.tIcomFilterWidth := saved;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_RITCarriesItsSign;
var
   r: TIcom7110Probe;
begin
   BeginTest('RIT and XIT offsets end in their sign byte');
   r := TIcom7110Probe.Create;
   try
      r.SetRITFreq(nrVFOA, 120);
      CheckTrue(Pos(CivBytes([$21, $00, $20, $01, $00, $FD]), r.sent) > 0, '+120');
      r.sent := '';
      r.SetRITFreq(nrVFOA, -120);
      CheckTrue(Pos(CivBytes([$21, $00, $20, $01, $01, $FD]), r.sent) > 0, '-120');
      r.sent := '';
      r.RITClear(nrVFOA);
      CheckTrue(Pos(CivBytes([$21, $00, $00, $00, $00, $FD]), r.sent) > 0, 'clear');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_ShiftKeysStepTheVFO;
var
   r: TIcom7110Probe;
begin
   BeginTest('VFOBumpUp / VFOBumpDown: 20 Hz a step, one frame a step');
   r := TIcom7110Probe.Create;
   try
      r.VFOBumpUp(nrVFOA);
      CheckEquals('', r.sent, 'nothing before the frequency is known');
      r.vfo[nrVFOA].Frequency := 7240000;
      r.VFOBumpUp(nrVFOA);
      r.VFOBumpUp(nrVFOA);
      CheckTrue(r.sent = CivBytes([$FE, $FE, $BA, $E0, $25, $00, $20, $00, $24, $07, $00, $FD,
                                   $FE, $FE, $BA, $E0, $25, $00, $40, $00, $24, $07, $00, $FD]),
                'two steps are two frames, the second from the first');
      r.VFOBumpDown(nrVFOA);
      CheckEquals(7240020, Integer(r.vfo[nrVFOA].Frequency), 'and down again');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.Test_ShiftKeysStepRIT;
var
   r: TIcom7110Probe;
begin
   BeginTest('RITBumpUp / RITBumpDown: 10 Hz from the reported offset, through zero');
   r := TIcom7110Probe.Create;
   try
      r.Push(CivBytes([$21, $00, $10, $00, $00]));
      r.sent := '';
      r.RITBumpDown;
      CheckTrue(Pos(CivBytes([$21, $00, $00, $00, $00, $FD]), r.sent) > 0, '10 to 0');
      r.RITBumpDown;
      CheckTrue(Pos(CivBytes([$21, $00, $10, $00, $01, $FD]), r.sent) > 0, '0 to -10');
      r.Push(CivBytes([$21, $00, $95, $99, $00]));
      r.sent := '';
      r.RITBumpUp;
      CheckEquals('', r.sent, 'not past the four digits the radio takes');
   finally
      r.Free;
   end;
end;

(* The IC-7110 of 2026-12-28 sent a killed program's scope for 62 s and answered
  TR4W nothing, and TR4W called that connected. *)
procedure TIcomSplitFilterRITTests.Test_OnlyAFrameForTR4WIsAnAnswer;
var
   r: TIcom7110Probe;
begin
   BeginTest('Icom: only a frame sent to TR4W''s own address is an answer');
   r := TIcom7110Probe.Create;
   try
      CheckFalse(r.Answers, 'nothing heard yet');
      r.PushTo($E1, CivBytes([$27, $00, $00, $01, $01]));
      CheckFalse(r.Answers, 'another program''s scope');
      r.PushTo($E1, CivBytes([$0F, $00]));
      CheckFalse(r.Answers, 'another program''s answer');
      r.Push(CivBytes([$0F, $00]));
      CheckFalse(r.Answers, 'a push to everyone');
      r.PushTo($BA, CivBytes([$0F, $00]));
      CheckFalse(r.Answers, 'an echo of our own command');
      r.PushTo($E0, CivBytes([$27, $00, $00, $01, $01]));
      CheckFalse(r.Answers, 'a scope frame, whoever it is for');
      r.PushFrom($94, $E0, CivBytes([$0F, $00]));
      CheckFalse(r.Answers, 'another radio''s answer');
      r.PushTo($E0, CivBytes([$0F, $00]));
      CheckTrue(r.Answers, 'an answer to TR4W');
   finally
      r.Free;
   end;
end;

(* The radio refuses $25 and $26 in satellite mode, and TR4W does not know the
  mode until the radio says. Until it says OFF nothing is asked, set or shown. *)
procedure TIcomSplitFilterRITTests.Test_SatelliteModeSetsNothing;
var
   r: TIcom9700Probe;

   procedure CheckNothingGoes(const aWhen: string);
   begin
      r.sent := '';
      r.SetFrequency(144250000, nrVFOA, rmCW);
      r.SetFrequency(144260000, nrVFOB, rmNone);
      r.SetMode(rmCW, nrVFOA);
      r.VFOBumpUp(nrVFOA);
      r.QueryVFOAFrequency;
      r.QueryVFOBFrequency;
      r.QueryVFOAMode;
      r.QueryVFOBMode;
      r.QueryMode;
      r.Answer(CivBytes([$00, $00, $00, $25, $44, $01]));   (* dial moved *)
      r.Answer(CivBytes([$01, $01, $01]));                  (* mode changed *)
      r.Answer(CivBytes([$04, $01, $01]));
      CheckEquals(0, Pos(CivBytes([$E0, $25]), r.sent), aWhen + ': no $25');
      CheckEquals(0, Pos(CivBytes([$E0, $26]), r.sent), aWhen + ': no $26');
      CheckEquals(0, Pos(CivBytes([$E0, $05]), r.sent), aWhen + ': no $05');
      CheckEquals(0, Pos(CivBytes([$E0, $06]), r.sent), aWhen + ': no $06');
      CheckEquals(0, r.vfo[nrVFOA].Frequency, aWhen + ': A unknown');
      CheckEquals(0, r.vfo[nrVFOB].Frequency, aWhen + ': B unknown');
      CheckTrue(r.vfo[nrVFOA].Band = rbNone, aWhen + ': no band');
      CheckTrue(r.vfo[nrVFOA].Mode = rmNone, aWhen + ': no mode');
   end;

begin
   BeginTest('IC-9700: no VFO is asked, set or shown until satellite mode is known to be off');
   r := TIcom9700Probe.Create;
   try
      r.QueryActiveVFO;
      CheckEquals(CivBytes([$FE, $FE, $A2, $E0, $16, $5A, $FD]), r.sent, 'the first question');
      CheckNothingGoes('not known yet');

      (* Connected with it on already. *)
      r.Answer(CivBytes([$16, $5A, $01]));
      CheckNothingGoes('on');

      r.sent := '';
      r.Answer(CivBytes([$16, $5A, $00]));
      CheckTrue(Pos(CivBytes([$25, $00, $FD]), r.sent) > 0, 'off: A''s frequency is asked');
      CheckTrue(Pos(CivBytes([$26, $00, $FD]), r.sent) > 0, 'and its mode');
      CheckTrue(Pos(CivBytes([$25, $01, $FD]), r.sent) > 0, 'B''s frequency');
      CheckTrue(Pos(CivBytes([$26, $01, $FD]), r.sent) > 0, 'and its mode');
      r.Answer(CivBytes([$25, $00, $00, $00, $20, $44, $01]));
      r.Answer(CivBytes([$26, $00, $01, $00, $01]));
      CheckEquals(144200000, r.vfo[nrVFOA].Frequency, 'read');
      r.SetFrequency(144210000, nrVFOA, rmNone);
      CheckEquals(144210000, r.vfo[nrVFOA].Frequency, 'and set');

      r.sent := '';
      r.PollRadioState;
      CheckTrue(Pos(CivBytes([$16, $5A, $FD]), r.sent) > 0, 'each poll asks again');
      r.Answer(CivBytes([$16, $5A, $01]));
      CheckNothingGoes('turned on while connected');
   finally
      r.Free;
   end;
end;

(* The radio's first frame starts four VFO queries, and that frame may be the
  very answer that says satellite mode is on. *)
procedure TIcomSplitFilterRITTests.Test_FirstFrameSaysSatelliteModeIsOn;
var
   r: TIcom9700Probe;
begin
   BeginTest('IC-9700: the first frame says satellite mode is on');
   r := TIcom9700Probe.Create;
   try
      r.Answer(CivBytes([$16, $5A, $01]));
      CheckEquals(0, Pos(CivBytes([$E0, $25]), r.sent), 'no $25');
      CheckEquals(0, Pos(CivBytes([$E0, $26]), r.sent), 'no $26');
   finally
      r.Free;
   end;
end;

(* What an IC-9700 did when satellite mode came on (NY4I, 2026-12-28): it pushed
  a frequency and refused the questions that followed, 0.8 s before the next
  poll. A refusal for another reason must change nothing and not start a loop. *)
procedure TIcomSplitFilterRITTests.Test_ARefusedVFOCommandAsksForSatelliteMode;
var
   r: TIcom9700Probe;
begin
   BeginTest('IC-9700: a refused VFO command asks for satellite mode at once');
   r := TIcom9700Probe.Create;
   try
      r.Answer(CivBytes([$16, $5A, $00]));
      r.Answer(CivBytes([$25, $00, $00, $00, $20, $44, $01]));
      CheckEquals(144200000, r.vfo[nrVFOA].Frequency, 'read');

      r.QueryVFOAFrequency;
      r.sent := '';
      r.Answer(CivBytes([$FA]));
      CheckEquals(CivBytes([$FE, $FE, $A2, $E0, $16, $5A, $FD]), r.sent, 'asked, once');
      r.sent := '';
      r.Answer(CivBytes([$16, $5A, $00]));
      CheckEquals('', r.sent, 'still off: nothing more is sent');
      CheckEquals(144200000, r.vfo[nrVFOA].Frequency, 'and nothing is forgotten');

      r.QueryVFOAFrequency;
      r.Answer(CivBytes([$FA]));
      r.Answer(CivBytes([$16, $5A, $01]));
      CheckEquals(0, r.vfo[nrVFOA].Frequency, 'on: the old frequency is gone');

      r.QueryRITState;
      r.sent := '';
      r.Answer(CivBytes([$FA]));
      CheckEquals(CivBytes([$FE, $FE, $A2, $E0, $16, $5A, $FD]), r.sent, 'a late refusal is asked about too');
      r.sent := '';
      r.Answer(CivBytes([$FA]));
      CheckEquals('', r.sent, 'the question itself refused asks nothing: no loop');
   finally
      r.Free;
   end;
end;

procedure TIcomSplitFilterRITTests.RunAllTests;
begin
   Test_SatelliteModeSetsNothing;
   Test_FirstFrameSaysSatelliteModeIsOn;
   Test_ARefusedVFOCommandAsksForSatelliteMode;
   Test_OnlyAFrameForTR4WIsAnAnswer;
   Test_SplitKeyDownLeavesVFOAsMode;
   Test_SplitKeyDownLeavesVFOAsFrequency;
   Test_AModePushOutOfSplitIsVFOAs;
   Test_SubReceiverNeverReachesTheVFOs;
   Test_VFOAIsSetOnMainByName;
   Test_TheFilterChoiceGoesWithTheMode;
   Test_EveryStoredFilterChoiceReachesTheRadio;
   Test_RITCarriesItsSign;
   Test_ShiftKeysStepTheVFO;
   Test_ShiftKeysStepRIT;
end;

end.
