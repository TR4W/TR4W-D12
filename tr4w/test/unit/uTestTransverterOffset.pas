unit uTestTransverterOffset;
{$I ..\..\src\tr4w.inc}
{
  THE TRANSVERTER OFFSET, both directions.

  NY4I runs a 10m-to-2m transverter: the radio reads 28.000 MHz, the QSO happened
  on 144.000, and the log must say 144. The offset is 116000000 Hz.

  WHY THIS IS TESTED RATHER THAN BENCHED. The feature existed for years and was
  documented (in the Czech help, as "transpozicni kmitocet"), then stopped working
  silently when the radio factory replaced the legacy per-model pollers: the
  offset was applied inside the frequency decoders that were deleted, so the
  setting survived while its implementation did not. Nobody noticed, because a
  setting that persists and edits looks exactly like a setting that works.

  Bench proof needs a transverter. These need only arithmetic, and they pin the
  two things its owner would otherwise discover the hard way -- that the BAND
  follows the offset, and that the send path SUBTRACTS it.
}

interface

uses
   SysUtils, uTR4WTestFramework, uFactoryRadioBase, uRadioRegistry, uRadioBand, VC;

type
   TTransverterOffsetTests = class(TTestCase)
   protected
      procedure Test_NoOffsetChangesNothing;
      procedure Test_ReportedFrequencyIsOffset;
      procedure Test_BandFollowsTheOffset;
      procedure Test_ZeroFrequencyIsNotOffset;
      procedure Test_RoundTripThroughTheRadio;
      procedure Test_EveryOffsetTheEditorTakesIsApplied;
      procedure Test_TheRadioIsToldItsOwnFrequency;
      procedure Test_ASplitSpotNeedsBothFrequencies;
      procedure Test_ARefusedTypedSplitChangesNothing;
      procedure Test_ARefusedBandMapStepKeepsTheCall;
      procedure Test_CoverageAndBandAreAskedThroughTheOffset;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes, Forms, StdCtrls,
   LogRadio,
   uRadioConfigApply, uRadioConfigStore, uRadioEditForm,
   uAppStrings, uBandmap, uSettingsModel, uSpots,
   LogStuff, LogWind,        (* OpMode, NextBandMapEntryInactive, OnDeckCall *)
   uSpotAge,                 (* UTCNow *)
   MainUnit,                 (* TransmitOnTypedFrequency, InSplit *)
   uMainForm,                (* EntryText, TR4WCallEdit *)
   uTestMainFormHarness;

type
   { The driver-facing VFO state is PROTECTED, which is right -- nothing outside
     the radio should be writing a VFO. A local descendant reaches it for the
     test rather than opening the production class up for a test's convenience. }
   TRadioAccess = class(TFactoryRadioBase);

const
   { NY4I's own setup: a 28 MHz IF on a 144 MHz band. }
   OFFSET_10M_TO_2M = 116000000;
   RADIO_READS      =  28200000;   // what the rig reports
   REALLY_ON        = 144200000;   // where the QSO actually is

{ Any registered model will do: the offset lives on TFactoryRadioBase, so this is
  deliberately NOT per-model behaviour and the test should not imply it is. }
function MakeRadio: TFactoryRadioBase;
begin
   Result := uRadioRegistry.CreateInstance(K3);
end;

procedure TTransverterOffsetTests.Test_NoOffsetChangesNothing;
var
   r: TFactoryRadioBase;
begin
   // EVERY radio without a transverter is this case, so it is the one that must
   // not regress. With no offset the driver's own answers are returned untouched.
   BeginTest('no offset: frequency and band are the driver''s own answers');
   r := MakeRadio;
   CheckTrue(r <> nil, 'K3 must be registered');
   try
      TRadioAccess(r).vfo[nrVFOA].frequency := RADIO_READS;
      TRadioAccess(r).vfo[nrVFOA].band      := FreqToRadioBand(RADIO_READS);

      CheckEquals(RADIO_READS, r.frequency[nrVFOA], 'frequency must be unchanged');
      CheckTrue(r.band[nrVFOA] = FreqToRadioBand(RADIO_READS),
                'band must be the driver''s stored band');
   finally
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.Test_ReportedFrequencyIsOffset;
var
   r: TFactoryRadioBase;
begin
   BeginTest('28.2 MHz through a 116 MHz offset reads as 144.2');
   r := MakeRadio;
   try
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      TRadioAccess(r).vfo[nrVFOA].frequency := RADIO_READS;

      CheckEquals(REALLY_ON, r.frequency[nrVFOA],
                  'the reported frequency must be radio + offset');
   finally
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.Test_BandFollowsTheOffset;
var
   r: TFactoryRadioBase;
begin
   // THE ONE THAT MATTERS MOST. ActiveBand comes straight from this
   // (uRadioPolling: ActiveBand := rig.FilteredStatus.Band), so if the band did
   // not follow, a 2m QSO would be logged and SUBMITTED as 10 metres -- right
   // frequency, wrong band, in the Cabrillo.
   BeginTest('the band follows the offset, not the radio''s own reading');
   r := MakeRadio;
   try
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      TRadioAccess(r).vfo[nrVFOA].frequency := RADIO_READS;
      TRadioAccess(r).vfo[nrVFOA].band      := FreqToRadioBand(RADIO_READS);

      CheckTrue(r.band[nrVFOA] = FreqToRadioBand(REALLY_ON),
                'band must be derived from the OFFSET frequency');
      CheckFalse(r.band[nrVFOA] = FreqToRadioBand(RADIO_READS),
                 'band must NOT be the radio''s own 10m answer');
   finally
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.Test_ZeroFrequencyIsNotOffset;
var
   r: TFactoryRadioBase;
begin
   // Zero means "nothing known yet" -- a radio that has not answered, or a VFO B
   // that does not exist. Offsetting it would turn an unknown into a confident
   // 116 MHz and put a band on it, so a disconnected radio would look as though
   // it were sitting on 2 metres.
   BeginTest('zero is not a frequency and is not offset');
   r := MakeRadio;
   try
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      TRadioAccess(r).vfo[nrVFOB].frequency := 0;

      CheckEquals(0, r.frequency[nrVFOB], 'an unknown frequency must stay zero');
   finally
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.Test_RoundTripThroughTheRadio;
var
   r: TFactoryRadioBase;
   sent: integer;
begin
   // The loop a band map click makes: TR4W means 144.2, the radio is told 28.2,
   // and reading it back gives 144.2 again. The subtraction itself lives in
   // LOGRADIO -- the only two SetFrequency call sites in the program -- so this
   // pins the arithmetic it must perform, and changing one half without the
   // other fails here.
   BeginTest('click 144.2 -> radio tunes 28.2 -> TR4W reads 144.2');
   r := MakeRadio;
   try
      r.FrequencyOffset := OFFSET_10M_TO_2M;

      sent := REALLY_ON - r.FrequencyOffset;
      CheckEquals(RADIO_READS, sent, 'the radio must be told its own frequency');

      TRadioAccess(r).vfo[nrVFOA].frequency := sent;
      CheckEquals(REALLY_ON, r.frequency[nrVFOA], 'the round trip must close');
   finally
      r.Free;
   end;
end;

(* ISSUE 345: the editor saved 116000000 and the profile refused it, so a real
  transverter did nothing. Both ask TransverterOffsetInRange now. The form is
  the real one, streamed and never shown; the slot is Radio1, put back. *)
procedure TTransverterOffsetTests.Test_EveryOffsetTheEditorTakesIsApplied;
const
   ACCEPTED: array[0..6] of string = ('116000000', '-116000000', '65536', '-1',
                                      '0', '2000000000', '-2000000000');
   REFUSED: array[0..5] of string = ('2000000001', '-2000000001', '99999999999',
                                     '116,000,000', '116.5', 'abc');
var
   def: TRadioDefinition;
   form: TRadioEditForm;
   host: TForm;
   err: string;
   s: string;
   saved: longint;
begin
   BeginTest('Test_EveryOffsetTheEditorTakesIsApplied');
   saved := Radio1.FrequencyAdder;
   def := TRadioDefinition.Create;
   form := nil;
   host := nil;
   try
      def.Name := 'test radio';
      def.RegistryId := 'K3';
      def.ControlPort := 'COM3';
      def.BaudRate := 38400;
      if Application <> nil then
         begin
         Application.Initialize;
         end;
      host := TForm.CreateNew(nil);
      form := TRadioEditForm.Create(nil);
      form.EditRadioIn(def, host);

      for s in ACCEPTED do
         begin
         form.edtFreqOffset.Text := AnsiString(s);
         CheckTrue(form.SaveToRadio(err), s + ': the editor takes it: ' + err);
         CheckEquals(StrToInt(s), def.FrequencyAdder, s + ': the definition');
         Radio1.FrequencyAdder := 7;
         CheckTrue(ApplyJSONOwnedRadioKey(1, 'FREQUENCY ADDER', s, False), s + ': applied');
         CheckEquals(StrToInt(s), Radio1.FrequencyAdder, s + ': the slot');
         end;

      def.FrequencyAdder := 5;
      for s in REFUSED do
         begin
         form.edtFreqOffset.Text := AnsiString(s);
         CheckFalse(form.SaveToRadio(err), s + ': the editor refuses it');
         CheckTrue(Pos('2000000000', err) > 0, s + ': and names the range');
         CheckEquals(5, def.FrequencyAdder, s + ': the saved offset is kept');
         Radio1.FrequencyAdder := 7;
         CheckFalse(ApplyJSONOwnedRadioKey(1, 'FREQUENCY ADDER', s, False), s + ': not applied');
         CheckEquals(7, Radio1.FrequencyAdder, s + ': the slot is kept');
         end;

      form.edtFreqOffset.Text := '';
      CheckTrue(form.SaveToRadio(err), 'empty is no transverter');
      CheckEquals(0, def.FrequencyAdder, 'and is stored as 0');
   finally
      Radio1.FrequencyAdder := saved;
      form.Free;
      host.Free;
      def.Free;
   end;
end;

type
   (* What the radio is told. *)
   TToldRadio = class(TRadioAccess)
   public
      told: LongInt;
      calls: integer;
      splits: integer;
      procedure SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode); override;
      procedure Split(splitOn: boolean); override;
   end;

procedure TToldRadio.SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode);
begin
   told := freq;
   Inc(calls);
end;

procedure TToldRadio.Split(splitOn: boolean);
begin
   Inc(splits);
end;

(* Codex on issue 345: a refused VFO B kept its old frequency, and split was
   turned on over it. *)
procedure TTransverterOffsetTests.Test_ASplitSpotNeedsBothFrequencies;
var
   r: TToldRadio;
   savedFactory: TFactoryRadioBase;
   savedCommanded: integer;
   savedDisplay, savedQsy, savedLockout: boolean;
   spot: TSpotRecord;
   refused: boolean;
begin
   BeginTest('Test_ASplitSpotNeedsBothFrequencies');
   CheckEquals(0, SpotTransmitFrequency(0, 25), 'no QSX is no split, whatever the offset');
   CheckEquals(0, SpotTransmitFrequency(20, -29), 'nor is a sum below zero');
   CheckEquals(14199971, SpotTransmitFrequency(14200000, -29), 'the offset moves the transmitter');

   savedFactory := Radio1.tFactoryObject;
   savedCommanded := Radio1.tCommandedQSYFreq;
   savedDisplay := Settings.BandMap.So2rDisplay;
   savedQsy := Settings.So2r.QsyInactiveRadio;
   savedLockout := Settings.So2r.InBandLockout;
   r := TToldRadio.Create(nil);
   try
      Radio1.tFactoryObject := r;
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      CheckFalse(Radio1.RefusesFrequency(SpotTransmitFrequency(OFFSET_10M_TO_2M + 10, 0)),
                 'just reachable');
      CheckTrue(Radio1.RefusesFrequency(SpotTransmitFrequency(OFFSET_10M_TO_2M + 10, -29)),
                'and not with the random offset');

      Settings.BandMap.So2rDisplay := False;
      Settings.So2r.InBandLockout := False;
      spot := Default(TSpotRecord);
      spot.FCall := 'W1AW';
      spot.FFrequency := REALLY_ON;
      spot.FQSXFrequency := 14025000;
      CheckFalse(TuneToSpot(spot, RadioOne, strNamed, refused), 'no call is placed');
      CheckTrue(refused, 'the caller is told');
      CheckEquals(0, r.calls, 'neither VFO moved');
      CheckEquals(0, r.splits, 'and split was not touched');
   finally
      Radio1.tFactoryObject := savedFactory;
      Radio1.tCommandedQSYFreq := savedCommanded;
      Settings.BandMap.So2rDisplay := savedDisplay;
      Settings.So2r.QsyInactiveRadio := savedQsy;
      Settings.So2r.InBandLockout := savedLockout;
      r.Free;
   end;
end;

(* The - key, once the frequency is typed. *)
procedure TTransverterOffsetTests.Test_ARefusedTypedSplitChangesNothing;
var
   r: TToldRadio;
   savedFactory: TFactoryRadioBase;
   savedCommanded, savedSplitFreq, savedCursor: integer;
   savedInSplit: boolean;
begin
   BeginTest('Test_ARefusedTypedSplitChangesNothing');
   savedFactory := Radio1.tFactoryObject;
   savedCommanded := Radio1.tCommandedQSYFreq;
   savedInSplit := InSplit;
   savedSplitFreq := SplitFreq;
   savedCursor := BandMapCursorFrequency;
   r := TToldRadio.Create(nil);
   try
      Radio1.tFactoryObject := r;
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      InSplit := False;
      SplitFreq := 0;
      BandMapCursorFrequency := REALLY_ON;

      TransmitOnTypedFrequency(14025000);
      CheckEquals(0, r.calls, 'no VFO moved');
      CheckEquals(0, r.splits, 'split was not touched');
      CheckFalse(InSplit, 'nor is TR4W in split');
      CheckEquals(0, SplitFreq, 'no transmit frequency is shown');
      CheckEquals(REALLY_ON, BandMapCursorFrequency, 'and the band map stays');

      CheckEquals(14025000, CompleteTypedFrequency(25000, Band20), '025 on 20 meters');
      CheckEquals(3525000, CompleteTypedFrequency(525000, Band80), '525 on 80');
      CheckEquals(1825000, CompleteTypedFrequency(825000, Band160), '825 on 160');
      CheckEquals(10105000, CompleteTypedFrequency(105000, Band30), '105 on 30');
      CheckEquals(7030000, CompleteTypedFrequency(7030000, Band20), 'a whole frequency stays');
      CheckEquals(-1, CompleteTypedFrequency(-1, Band20), 'and so does Esc');

      TransmitOnTypedFrequency(REALLY_ON);
      CheckEquals(1, r.calls, 'one it can reach is sent');
      CheckEquals(RADIO_READS, r.told, 'through the offset');
      CheckEquals(1, r.splits, 'and split goes on');
      CheckTrue(InSplit, 'which TR4W keeps for a radio that does not report it');
   finally
      Radio1.tFactoryObject := savedFactory;
      Radio1.tCommandedQSYFreq := savedCommanded;
      InSplit := savedInSplit;
      SplitFreq := savedSplitFreq;
      BandMapCursorFrequency := savedCursor;
      r.Free;
   end;
end;

(* A step of the inactive radio puts the on-deck call in the call window, unless the
   radio was not moved. *)
procedure TTransverterOffsetTests.Test_ARefusedBandMapStepKeepsTheCall;
var
   r: TToldRadio;
   savedFactory: TFactoryRadioBase;
   savedCommanded: integer;
   savedBand: BandType;
   savedMode: ModeType;
   savedDisplay, savedLockout: boolean;
   savedDeck: CallString;
   savedOpMode: OpModeType;
   savedEdit: TEdit;

   procedure OneSpot(const aCall: CallString; aFrequency: integer; aBand: BandType);
   var
      spot: TSpotRecord;
   begin
      SpotsList.Clear;
      spot := Default(TSpotRecord);
      spot.FCall := aCall;
      spot.FFrequency := aFrequency;
      spot.FBand := aBand;
      spot.FMode := CW;
      spot.FSysTime := UTCNow;
      SpotsList.AddSpot(spot, False);
      Radio2.BandMemory := aBand;
      Radio2.ModeMemory := CW;
   end;

begin
   BeginTest('Test_ARefusedBandMapStepKeepsTheCall');
   savedFactory := Radio2.tFactoryObject;
   savedCommanded := Radio2.tCommandedQSYFreq;
   savedBand := Radio2.BandMemory;
   savedMode := Radio2.ModeMemory;
   savedDisplay := Settings.BandMap.So2rDisplay;
   savedLockout := Settings.So2r.InBandLockout;
   savedDeck := OnDeckCall;
   savedOpMode := OpMode;
   EnsureTestMainForm;
   r := TToldRadio.Create(nil);
   (* The form's own call box has no window here: see uTestBandMapTuneInactive. *)
   savedEdit := TR4WCallEdit;
   TR4WMainForm.HandleNeeded;
   TR4WCallEdit := TEdit.Create(nil);
   TR4WCallEdit.Parent := TR4WMainForm;
   TR4WCallEdit.HandleNeeded;
   try
      Radio2.tFactoryObject := r;
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      Settings.BandMap.So2rDisplay := False;
      Settings.So2r.InBandLockout := False;
      OnDeckCall := 'K2TTT';
      SetEntryText(TR4WCallEdit, 'K1T');
      CheckEquals('K1T', EntryText(TR4WCallEdit), 'a call is being typed');

      OneSpot('W1AW', 14025000, Band20);
      NextBandMapEntryInactive;
      CheckEquals(0, r.calls, 'the radio is not moved');
      CheckEquals('K1T', EntryText(TR4WCallEdit), 'and the call stays');

      (* The next spot of the same band, with no transverter in the way. *)
      r.FrequencyOffset := 0;
      OneSpot('W2AW', 14026000, Band20);
      NextBandMapEntryInactive;
      CheckEquals(14026000, r.told, 'one it can reach is tuned');
      CheckEquals('K2TTT', EntryText(TR4WCallEdit), 'and the on-deck call goes in');
   finally
      SpotsList.Clear;
      Radio2.tFactoryObject := savedFactory;
      Radio2.tCommandedQSYFreq := savedCommanded;
      Radio2.BandMemory := savedBand;
      Radio2.ModeMemory := savedMode;
      Settings.BandMap.So2rDisplay := savedDisplay;
      Settings.So2r.InBandLockout := savedLockout;
      OnDeckCall := savedDeck;
      OpMode := savedOpMode;
      r.Free;
      TR4WCallEdit.Free;
      TR4WCallEdit := savedEdit;
      ReleaseTestMainForm;
   end;
end;

procedure TTransverterOffsetTests.Test_TheRadioIsToldItsOwnFrequency;
var
   r: TToldRadio;
   savedFactory: TFactoryRadioBase;
   savedCommanded: integer;
begin
   BeginTest('Test_TheRadioIsToldItsOwnFrequency');
   savedFactory := Radio1.tFactoryObject;
   savedCommanded := Radio1.tCommandedQSYFreq;
   r := TToldRadio.Create(nil);
   try
      Radio1.tFactoryObject := r;
      r.FrequencyOffset := OFFSET_10M_TO_2M;
      Radio1.SetRadioFreq(REALLY_ON, CW, 'A');
      CheckEquals(RADIO_READS, r.told, '144.2 on the air is 28.2 on the radio');

      (* A 20 m spot: the radio cannot be there, and a negative frequency must
         not be sent. Nothing is recorded as commanded either. *)
      r.calls := 0;
      Radio1.SetRadioFreq(14025000, CW, 'A');
      CheckEquals(0, r.calls, '14.025 is refused, not sent as a negative number');
      CheckEquals(REALLY_ON, Radio1.tCommandedQSYFreq, 'and is not the commanded frequency');
      CheckTrue(Radio1.RefusesFrequency(14025000), 'a caller can ask first');
      CheckFalse(Radio1.RefusesFrequency(REALLY_ON), '2 m is not refused');
      CheckFalse(Radio1.RefusesFrequency(0), 'no frequency is no refusal');

      r.FrequencyOffset := -OFFSET_10M_TO_2M;
      Radio1.SetRadioFreq(RADIO_READS, CW, 'A');
      CheckEquals(REALLY_ON, r.told, 'a negative offset: the radio is above the band');
   finally
      Radio1.tFactoryObject := savedFactory;
      Radio1.tCommandedQSYFreq := savedCommanded;
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.Test_CoverageAndBandAreAskedThroughTheOffset;
var
   r: TFactoryRadioBase;
begin
   BeginTest('Test_CoverageAndBandAreAskedThroughTheOffset');
   r := MakeRadio;
   try
      TRadioAccess(r).ClearCoverage;
      TRadioAccess(r).AddCoverageRange(28000000, 29700000);
      CheckTrue(r.CoversFrequency(RADIO_READS), 'no offset: 28.2 is covered');
      CheckFalse(r.CoversFrequency(REALLY_ON), 'no offset: 144.2 is not');

      r.FrequencyOffset := OFFSET_10M_TO_2M;
      CheckTrue(r.CoversFrequency(REALLY_ON), 'through the transverter 144.2 is covered');
      CheckFalse(r.CoversFrequency(RADIO_READS), 'and 28.2 cannot be reached');

      TRadioAccess(r).ClearCoverage;
      CheckFalse(r.CoversFrequency(RADIO_READS), 'the same with no coverage stated');

      TRadioAccess(r).vfo[nrVFOB].frequency := 0;
      CheckTrue(r.band[nrVFOB] = rbNone, 'an unknown frequency has no band, not 160 m');
      r.FrequencyOffset := -OFFSET_10M_TO_2M;
      TRadioAccess(r).vfo[nrVFOB].frequency := RADIO_READS;
      CheckEquals(0, r.frequency[nrVFOB], 'a sum below zero is unknown');
      r.FrequencyOffset := TRANSVERTER_OFFSET_MAX;
      TRadioAccess(r).vfo[nrVFOB].frequency := 440000000;
      CheckEquals(0, r.frequency[nrVFOB], 'a sum too large for a LongInt is unknown');
   finally
      r.Free;
   end;
end;

procedure TTransverterOffsetTests.RunAllTests;
begin
   Test_NoOffsetChangesNothing;
   Test_ReportedFrequencyIsOffset;
   Test_BandFollowsTheOffset;
   Test_ZeroFrequencyIsNotOffset;
   Test_RoundTripThroughTheRadio;
   Test_EveryOffsetTheEditorTakesIsApplied;
   Test_TheRadioIsToldItsOwnFrequency;
   Test_ASplitSpotNeedsBothFrequencies;
   Test_ARefusedTypedSplitChangesNothing;
   Test_ARefusedBandMapStepKeepsTheCall;
   Test_CoverageAndBandAreAskedThroughTheOffset;
end;

end.
