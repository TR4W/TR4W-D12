unit uTestCwSessionValues;
{$I ..\..\src\tr4w.inc}
(* ISSUE 487 -- A SAVED CW SETTING REACHES THE CODE THAT USES IT.

  Config.CWTone, Config.CWEnable, CodeSpeed and StereoPinState were copies of
  Settings.Cw made once at startup, so a value saved later in Preferences did
  not arrive until a restart. Decision (option 2 of the issue): CW TONE is
  read directly (LogCW.CWToneNow); CW ENABLE, CODE SPEED and STEREO PIN HIGH
  keep a SESSION value that a CHANGE of the setting pushes into
  (uSettingsEffects), and a session change is never written back.

  Here: each setter raises its change by the path uSettingsEffects matches;
  the tone is read at once and a monitor mute leaves the setting alone; a
  saved stereo state reaches the session and the stereo key does not reach
  the setting; CW SPEED SYNC refuses a speed outside CODE SPEED's range.
  The CW ENABLE and CODE SPEED pushes are in uTestCWKeyer, beside the keyer
  spies they need. *)

interface

uses
   (* LogSubs2 FIRST: a later unit wins a name clash, so this big TRDOS unit
     can shadow nothing the tests below name. *)
   LogSubs2,
   SysUtils,
   uTR4WTestFramework,
   uSettingsModel,
   uYCCCSO2R,   (* ycccActive -- kept False, so no box is told *)
   LogK1EA,     (* StereoPinState -- the session value *)
   LogCW;       (* CWToneNow, CWMonitorMuted *)

type
   TCwSessionValueTests = class(TTestCase)
   protected
      procedure Test_EachPushedSettingRaisesItsPath;
      procedure Test_TheToneIsReadAtOnceAndAMuteIsTheSessions;
      procedure Test_ASavedStereoStateReachesTheSessionAndTheKeyDoesNotSave;
      procedure Test_SpeedSyncRefusesASpeedOutsideCodeSpeedsRange;
   public
      procedure RunAllTests; override;
   end;

implementation

var
   GChangedPaths: string = '';

procedure CaptureChange(const aPath: string);
begin
   GChangedPaths := GChangedPaths + aPath + ';';
end;

procedure TCwSessionValueTests.Test_EachPushedSettingRaisesItsPath;
var
   s: TR4WSettings;
begin
   BeginTest('Test_EachPushedSettingRaisesItsPath');
   s := TR4WSettings.Create;
   try
      s.OnChanged := @CaptureChange;

      (* THE PATHS uSettingsEffects MATCHES: Cw.Enable, Cw.CodeSpeed,
        Cw.StereoPinHigh. A setter that raised nothing would leave the push
        unwired with every other test still green. *)
      GChangedPaths := '';
      s.Cw.Enable := not s.Cw.Enable;
      CheckEquals('Cw.Enable;', GChangedPaths, 'CW ENABLE raises its change');

      GChangedPaths := '';
      s.Cw.CodeSpeed := 31;
      CheckEquals('Cw.CodeSpeed;', GChangedPaths, 'CODE SPEED raises its change');

      GChangedPaths := '';
      s.Cw.CodeSpeed := 31;
      CheckEquals('', GChangedPaths, 'the same speed is not a change');

      GChangedPaths := '';
      s.Cw.StereoPinHigh := not s.Cw.StereoPinHigh;
      CheckEquals('Cw.StereoPinHigh;', GChangedPaths,
                  'STEREO PIN HIGH raises its change');
   finally
      s.OnChanged := nil;
      s.Free;
      GChangedPaths := '';
   end;
end;

procedure TCwSessionValueTests.Test_TheToneIsReadAtOnceAndAMuteIsTheSessions;
var
   savedTone: TCwTone;
   savedMuted: boolean;
begin
   BeginTest('Test_TheToneIsReadAtOnceAndAMuteIsTheSessions');
   savedTone := Settings.Cw.Tone;
   savedMuted := CWMonitorMuted;
   try
      CWMonitorMuted := False;
      Settings.Cw.Tone := 650;
      CheckEquals(650, CWToneNow, 'a saved CW TONE is what the next message is queued with');

      Settings.Cw.Tone := 820;
      CheckEquals(820, CWToneNow, 'and a second change too -- there is no copy');

      CWMonitorMuted := True;
      CheckEquals(0, CWToneNow, 'the monitor mute queues tone 0');
      CheckEquals(820, Settings.Cw.Tone, 'and never writes the setting');

      CWMonitorMuted := False;
      CheckEquals(820, CWToneNow, 'unmuting returns to the saved tone');
   finally
      Settings.Cw.Tone := savedTone;
      CWMonitorMuted := savedMuted;
   end;
end;

procedure TCwSessionValueTests.Test_ASavedStereoStateReachesTheSessionAndTheKeyDoesNotSave;
var
   savedHigh, savedState, savedYccc: boolean;
begin
   BeginTest('Test_ASavedStereoStateReachesTheSessionAndTheKeyDoesNotSave');
   savedHigh := Settings.Cw.StereoPinHigh;
   savedState := StereoPinState;
   savedYccc := ycccActive;
   try
      ycccActive := False;
      StereoPinState := False;

      (* THE PUSH uSettingsEffects MAKES on a change of STEREO PIN HIGH. *)
      Settings.Cw.StereoPinHigh := True;
      SetStereoPinState(Settings.Cw.StereoPinHigh);
      CheckTrue(StereoPinState, 'a saved STEREO PIN HIGH reaches the session at once');

      (* THE STEREO KEY is a session change. *)
      ToggleStereoPin;
      CheckFalse(StereoPinState, 'the stereo key flips the session value');
      CheckTrue(Settings.Cw.StereoPinHigh, 'and does not write the setting');
   finally
      Settings.Cw.StereoPinHigh := savedHigh;
      StereoPinState := savedState;
      ycccActive := savedYccc;
   end;
end;

procedure TCwSessionValueTests.Test_SpeedSyncRefusesASpeedOutsideCodeSpeedsRange;
begin
   BeginTest('Test_SpeedSyncRefusesASpeedOutsideCodeSpeedsRange');
   CheckFalse(CwCodeSpeedIsUsable(-1), 'a negative speed is refused');
   CheckFalse(CwCodeSpeedIsUsable(0), '0 is "no speed reported"');
   CheckTrue(CwCodeSpeedIsUsable(1), '1 WPM is in range');
   CheckTrue(CwCodeSpeedIsUsable(High(TCwCodeSpeed)), 'the top of CODE SPEED is in range');
   CheckFalse(CwCodeSpeedIsUsable(High(TCwCodeSpeed) + 1), 'one above it is refused');
   CheckFalse(CwCodeSpeedIsUsable(255), 'a corrupt byte is refused');
end;

procedure TCwSessionValueTests.RunAllTests;
begin
   Test_EachPushedSettingRaisesItsPath;
   Test_TheToneIsReadAtOnceAndAMuteIsTheSessions;
   Test_ASavedStereoStateReachesTheSessionAndTheKeyDoesNotSave;
   Test_SpeedSyncRefusesASpeedOutsideCodeSpeedsRange;
end;

end.
