(* THE BAND MAP'S "TUNE INACTIVE RADIO TO <CALL>" ITEM AND THE SWITCH BESIDE IT
  (issue 544, NY4I 2026-12-23).

  The item tunes the inactive radio to the spot the menu opened on, once; the
  switch (QSY INACTIVE RADIO) decides what a double-click tunes. Both go
  through uBandmap.TuneInactiveRadioToSpot. What is pinned:

    - the item's gray cases, and its captions (no preposition at the end);
    - the in-band lockout rule, which refuses BEFORE anything else moves;
    - the tune itself, with the switch on and off, BAND MAP SO2R DISPLAY on,
      and the same band on both radios: the inactive radio is commanded, the
      active radio's frequency, the call and exchange fields and both settings
      are not touched. No radio is connected: a radio object with no driver
      records the frequency it was commanded and sends nothing.

  NOT here: a live lockout (it needs a radio with a driver, and so a link). *)
unit uTestBandMapTuneInactive;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TBandMapTuneInactiveTests = class(TTestCase)
   private
      procedure Test_TheItemIsGrayUnlessEveryConditionHolds;
      procedure Test_TheCaptionsEndInNoPreposition;
      procedure Test_TheLockoutRefusesOntoTheOtherRadiosBand;
      procedure Test_TheLockoutLetsARadioStayWhereItIs;
      procedure Test_ANamedTuneIsTheInactiveRadiosWhateverTheSwitchSays;
      procedure Test_TheItemTunesTheInactiveRadioAndNothingElse;
      procedure Test_TheDoubleClickWithTheSwitchOnTunesTheInactiveRadio;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   StdCtrls,          (* TEdit *)
   VC,
   LogRadio,
   LogStuff,
   LogWind,           (* OpMode *)
   MainUnit,
   uMainForm,         (* EntryText, SetEntryText, TR4WExchangeEdit *)
   uBandmap,
   uAppStrings,
   uSettingsModel,
   uTestMainFormHarness;

(* A CW spot on 20 meters, enough for the tune. *)
function MakeSpot(const aCall: string; aFrequency: integer): TSpotRecord;
begin
   Result := Default(TSpotRecord);
   Result.FFrequency := aFrequency;
   Result.FCall := aCall;
   Result.FBand := Band20;
   Result.FMode := CW;
end;

procedure TBandMapTuneInactiveTests.Test_TheItemIsGrayUnlessEveryConditionHolds;
begin
   BeginTest('BandMapTuneInactive: gray without two radio mode, a frequency on both radios, a spot, or with a marker');
   CheckTrue(InactiveTuneItemEnabled(True, True, True, False), 'all conditions hold');
   CheckFalse(InactiveTuneItemEnabled(False, True, True, False), 'two radio mode off');
   CheckFalse(InactiveTuneItemEnabled(True, False, True, False),
              'a radio without a frequency, as the double-click tests');
   CheckFalse(InactiveTuneItemEnabled(True, True, False, False), 'no spot chosen');
   CheckFalse(InactiveTuneItemEnabled(True, True, True, True),
              'a CQ or NEW marker is not a station');
end;

procedure TBandMapTuneInactiveTests.Test_TheCaptionsEndInNoPreposition;
var
   caption: string;
begin
   BeginTest('BandMapTuneInactive: the three captions');
   caption := Format(SBandMapTuneInactive, ['KA5QMA']);
   CheckEquals('Tune inactive radio to KA5QMA', caption, 'the item names the call');
   CheckEquals('Tune inactive radio to the selected spot', SBandMapTuneInactiveNoSpot,
               'with no call to name');
   CheckEquals('Double-click tunes the inactive radio', SBandMapDoubleClickInactive,
               'the switch says what it does');
   CheckFalse((Copy(SBandMapTuneInactiveNoSpot, Length(SBandMapTuneInactiveNoSpot) - 1, 2) = 'to'),
              'no sentence ends with a preposition');
end;

procedure TBandMapTuneInactiveTests.Test_TheLockoutRefusesOntoTheOtherRadiosBand;
begin
   BeginTest('BandMapTuneInactive: the lockout refuses a tune onto the band the other radio holds');
   (* The inactive radio is on 40 m, the active one on 20 m, the spot on 20 m. *)
   CheckTrue(InBandLockoutRefuses(True, True, Band40, Band20, Band20, Band20),
             'inactive radio onto the active radio''s band');
   (* Not held (lockout off, or the other radio not connected): never refuses. *)
   CheckFalse(InBandLockoutRefuses(False, True, Band40, Band20, Band20, Band20),
              'lockout not in force');
   (* A spot on a band neither radio holds. *)
   CheckFalse(InBandLockoutRefuses(True, True, Band40, Band20, Band15, Band20),
              'a third band is free');
   (* The active radio's own tune is asked against the inactive radio's band. *)
   CheckEquals('Not tuned: radio 2 would move to 40 m, where radio 1 is. In Band Lockout is on.',
               InBandLockoutText(2, Band40), 'and what the operator is told');
   CheckEquals('Not tuned: radio 1 would move to 222, where radio 2 is. In Band Lockout is on.',
               InBandLockoutText(1, Band222), 'a band that is not named in meters');
   CheckTrue(InBandLockoutRefuses(True, False, Band40, Band20, Band40, Band40),
             'active radio onto the inactive radio''s band');
end;

procedure TBandMapTuneInactiveTests.Test_TheLockoutLetsARadioStayWhereItIs;
begin
   BeginTest('BandMapTuneInactive: same band on both radios is not a refusal');
   (* The inactive radio is ALREADY on 20 m, where the active one is: tuning it
     within the band moves nothing onto the other radio's band. *)
   CheckFalse(InBandLockoutRefuses(True, True, Band20, Band20, Band20, Band20),
              'already on the band');
end;

procedure TBandMapTuneInactiveTests.Test_ANamedTuneIsTheInactiveRadiosWhateverTheSwitchSays;
begin
   BeginTest('BandMapTuneInactive: a named tune asks the radio, not the switch');
   CheckTrue(SpotTuneIsForInactive(True, True, False, True), 'switch off, inactive radio named');
   CheckTrue(SpotTuneIsForInactive(True, True, False, False), 'two radio mode off does not change a named tune');
   CheckFalse(SpotTuneIsForInactive(True, False, True, True), 'switch on, active radio named');
end;

(* THE TUNE, with what it must leave alone. Radio 1 is the active radio and has
  no driver, so a command to it is only recorded. *)
procedure TBandMapTuneInactiveTests.Test_TheItemTunesTheInactiveRadioAndNothingElse;
var
   savedTwo, savedQsy, savedDisplay, savedLockout: boolean;
   savedF1, savedF2, savedCmd1, savedCmd2: integer;
   savedBand1, savedBand2: BandType;
   savedOpMode: OpModeType;
   savedExchange: string;
   savedEdit: TEdit;
   spot: TSpotRecord;
   tuned: boolean;
begin
   BeginTest('BandMapTuneInactive: the item with the switch off and SO2R display on, same band, tunes radio 2 only');
   EnsureTestMainForm;
   savedTwo := Settings.So2r.TwoRadioMode;
   savedQsy := Settings.So2r.QsyInactiveRadio;
   savedDisplay := Settings.BandMap.So2rDisplay;
   savedLockout := Settings.So2r.InBandLockout;
   savedF1 := Radio1.FilteredStatus.Freq;
   savedF2 := Radio2.FilteredStatus.Freq;
   savedCmd1 := Radio1.tCommandedQSYFreq;
   savedCmd2 := Radio2.tCommandedQSYFreq;
   savedBand1 := Radio1.BandMemory;
   savedBand2 := Radio2.BandMemory;
   savedOpMode := OpMode;
   (* The harness's form has no live exchange box; the one the program streams
     is not given a window. A box of this test's own, as uTestStatusAndNotice
     does. *)
   savedEdit := TR4WExchangeEdit;
   TR4WMainForm.HandleNeeded;
   TR4WExchangeEdit := TEdit.Create(nil);
   TR4WExchangeEdit.Parent := TR4WMainForm;
   TR4WExchangeEdit.HandleNeeded;
   savedExchange := EntryText(TR4WExchangeEdit);
   try
      Settings.So2r.TwoRadioMode := True;
      Settings.So2r.QsyInactiveRadio := False;
      Settings.BandMap.So2rDisplay := True;
      Settings.So2r.InBandLockout := False;
      Radio1.FilteredStatus.Freq := 14030000;
      Radio2.FilteredStatus.Freq := 14040000;
      Radio1.tCommandedQSYFreq := 14030000;
      Radio2.tCommandedQSYFreq := 0;
      Radio2.BandMemory := Band20;
      SetEntryText(TR4WExchangeEdit, '5NN 123');
      spot := MakeSpot('KA5QMA', 14025000);
      CheckEquals('5NN 123', EntryText(TR4WExchangeEdit), 'the exchange was typed');

      tuned :=TuneInactiveRadioToSpot(spot, strNamed);

      CheckTrue(tuned, 'not refused');
      CheckEquals(14025000, Radio2.tCommandedQSYFreq, 'the inactive radio was commanded to the spot');
      CheckEquals(14030000, Radio1.tCommandedQSYFreq, 'the active radio was not commanded');
      CheckEquals(14030000, Radio1.FilteredStatus.Freq, 'the active radio''s frequency is as it was');
      CheckFalse(Settings.So2r.QsyInactiveRadio, 'the switch is still off');
      CheckTrue(Settings.BandMap.So2rDisplay, 'BAND MAP SO2R DISPLAY is as it was');
      CheckEquals('5NN 123', EntryText(TR4WExchangeEdit), 'the exchange is as the operator typed it');
      CheckTrue(OpMode = CQOpMode, 'the operator stays in CQ');
   finally
      Settings.So2r.TwoRadioMode := savedTwo;
      Settings.So2r.QsyInactiveRadio := savedQsy;
      Settings.BandMap.So2rDisplay := savedDisplay;
      Settings.So2r.InBandLockout := savedLockout;
      Radio1.FilteredStatus.Freq := savedF1;
      Radio2.FilteredStatus.Freq := savedF2;
      Radio1.tCommandedQSYFreq := savedCmd1;
      Radio2.tCommandedQSYFreq := savedCmd2;
      Radio1.BandMemory := savedBand1;
      Radio2.BandMemory := savedBand2;
      SetEntryText(TR4WExchangeEdit, savedExchange);
      TR4WExchangeEdit.Free;
      TR4WExchangeEdit := savedEdit;
      OpMode := savedOpMode;
      ReleaseTestMainForm;
   end;
end;

procedure TBandMapTuneInactiveTests.Test_TheDoubleClickWithTheSwitchOnTunesTheInactiveRadio;
var
   savedTwo, savedQsy, savedDisplay: boolean;
   savedF1, savedF2, savedCmd1, savedCmd2: integer;
   savedBand2: BandType;
   savedOpMode: OpModeType;
   spot: TSpotRecord;
begin
   BeginTest('BandMapTuneInactive: the double-click branch, switch on, tunes radio 2 and leaves the switch on');
   EnsureTestMainForm;
   savedTwo := Settings.So2r.TwoRadioMode;
   savedQsy := Settings.So2r.QsyInactiveRadio;
   savedDisplay := Settings.BandMap.So2rDisplay;
   savedF1 := Radio1.FilteredStatus.Freq;
   savedF2 := Radio2.FilteredStatus.Freq;
   savedCmd1 := Radio1.tCommandedQSYFreq;
   savedCmd2 := Radio2.tCommandedQSYFreq;
   savedBand2 := Radio2.BandMemory;
   savedOpMode := OpMode;
   try
      Settings.So2r.TwoRadioMode := True;
      Settings.So2r.QsyInactiveRadio := True;
      Settings.BandMap.So2rDisplay := False;
      Radio1.FilteredStatus.Freq := 14030000;
      Radio2.FilteredStatus.Freq := 7030000;
      Radio1.tCommandedQSYFreq := 14030000;
      Radio2.tCommandedQSYFreq := 0;
      spot := MakeSpot('KA5QMA', 14025000);

      TuneInactiveRadioToSpot(spot, strBySettings);

      CheckEquals(14025000, Radio2.tCommandedQSYFreq, 'radio 2 commanded');
      CheckEquals(14030000, Radio1.tCommandedQSYFreq, 'radio 1 not commanded');
      CheckTrue(Settings.So2r.QsyInactiveRadio, 'the switch is still on');
      CheckTrue(Radio2.BandMemory = Band20, 'the inactive radio remembers the spot''s band');
   finally
      Settings.So2r.TwoRadioMode := savedTwo;
      Settings.So2r.QsyInactiveRadio := savedQsy;
      Settings.BandMap.So2rDisplay := savedDisplay;
      Radio1.FilteredStatus.Freq := savedF1;
      Radio2.FilteredStatus.Freq := savedF2;
      Radio1.tCommandedQSYFreq := savedCmd1;
      Radio2.tCommandedQSYFreq := savedCmd2;
      Radio2.BandMemory := savedBand2;
      OpMode := savedOpMode;
      ReleaseTestMainForm;
   end;
end;

procedure TBandMapTuneInactiveTests.RunAllTests;
begin
   Test_TheItemIsGrayUnlessEveryConditionHolds;
   Test_TheCaptionsEndInNoPreposition;
   Test_TheLockoutRefusesOntoTheOtherRadiosBand;
   Test_TheLockoutLetsARadioStayWhereItIs;
   Test_ANamedTuneIsTheInactiveRadiosWhateverTheSwitchSays;
   Test_TheItemTunesTheInactiveRadioAndNothingElse;
   Test_TheDoubleClickWithTheSwitchOnTunesTheInactiveRadio;
end;

end.
