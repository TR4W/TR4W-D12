unit uTestTwoRadioBand;

(* WHEN MAY THE OTHER RADIO'S BAND HOLD THE OPERATOR BACK (NY4I, 2026-11-28).
  Radio 2 was switched off and two radio mode unticked, and Alt-B still went
  from 40 m to 15 m. Skip active band and in-band lockout both ask
  logstuff.OtherRadioBand. A live radio needs a driver and a link, so what is
  pinned here is the rule and the two ways there is no radio to ask. *)

{$I tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TTwoRadioBandTests = class(TTestCase)
   private
      procedure Test_TheRule;
      procedure Test_ARadioThatIsNotThereHoldsNoBand;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,
   LogRadio,
   LogStuff,
   uFactoryRadioBase,
   uSettingsModel;

procedure TTwoRadioBandTests.Test_TheRule;
begin
   BeginTest('TwoRadioBand: off without two radio mode, and nothing held by an absent radio');
   CheckTrue(OtherRadioBandState(False, False) = obOff, 'mode off, no radio');
   CheckTrue(OtherRadioBandState(False, True) = obOff,
             'mode off: not applied even with the radio there');
   CheckTrue(OtherRadioBandState(True, False) = obNotConnected,
             'mode on, radio gone: every band, and a warning');
   CheckTrue(OtherRadioBandState(True, True) = obHeld, 'mode on, radio there');
end;

procedure TTwoRadioBandTests.Test_ARadioThatIsNotThereHoldsNoBand;
var
   savedMode: boolean;
   savedDriver: TFactoryRadioBase;
   savedBand, band: BandType;
begin
   BeginTest('TwoRadioBand: a band remembered for a radio with no link holds nothing');
   savedMode := Settings.So2r.TwoRadioMode;
   savedBand := Radio2.BandMemory;
   savedDriver := Radio2.tFactoryObject;
   try
      Radio2.tFactoryObject := nil;
      (* What the log restores from the last run. *)
      Radio2.BandMemory := Band20;
      CheckFalse(RadioIsLive(@Radio2), 'no driver is not live');

      Settings.So2r.TwoRadioMode := False;
      CheckTrue(OtherRadioBand(@Radio1, band) = obOff, 'two radio mode off');
      CheckTrue(band = NoBand, 'and no band given');

      Settings.So2r.TwoRadioMode := True;
      CheckTrue(OtherRadioBand(@Radio1, band) = obNotConnected,
                'two radio mode on, radio 2 absent');
      CheckTrue(band = NoBand, 'its remembered 20 m is not given');
   finally
      Settings.So2r.TwoRadioMode := savedMode;
      Radio2.BandMemory := savedBand;
      Radio2.tFactoryObject := savedDriver;
   end;
end;

procedure TTwoRadioBandTests.RunAllTests;
begin
   Test_TheRule;
   Test_ARadioThatIsNotThereHoldsNoBand;
end;

end.
