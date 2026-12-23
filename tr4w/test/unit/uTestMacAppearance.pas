unit uTestMacAppearance;
{$I ..\..\src\tr4w.inc}

(* DISPLAY MAC APPEARANCE -- issue 408 step 1. The setting, its early read and
  where Preferences shows it. What AppKit does with it needs a Mac. *)

interface

uses
   uTR4WTestFramework;

type
   TMacAppearanceTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_LightUnlessStated;
      procedure Test_OnlyTheThreeValues;
      procedure Test_KeptInTheSettingsFile;
      procedure Test_TheEarlyRead;
      procedure Test_ARowOnlyOnAMac;
   end;

implementation

uses
   SysUtils, uJSON, uSettingsModel, uSettingsRegistry, uSettingsDeclarations,
   uTR4WConfigFile, uMacAppearance, uPrefsForm;

const
   COMMAND = 'DISPLAY MAC APPEARANCE';

procedure TMacAppearanceTests.Test_LightUnlessStated;
var
   s: TR4WSettings;
   v: string;
begin
   BeginTest('Test_LightUnlessStated');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.Display.MacAppearance = maLight, 'Light by default (NY4I)');
      CheckTrue(s.TryGetByCommand(COMMAND, v), 'the command reads');
      CheckEquals('LIGHT', v, 'and says so');
      CheckTrue(s.CommandIsStationOnly(COMMAND), 'the station''s: no contest file sets it');
   finally
      s.Free;
   end;
end;

procedure TMacAppearanceTests.Test_OnlyTheThreeValues;
var
   s: TR4WSettings;
begin
   BeginTest('Test_OnlyTheThreeValues');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.TrySetByCommand(COMMAND, 'DARK'), 'DARK');
      CheckTrue(s.Display.MacAppearance = maDark, 'is dark');
      CheckTrue(s.TrySetByCommand(COMMAND, 'SYSTEM'), 'SYSTEM');
      CheckTrue(s.Display.MacAppearance = maSystem, 'follows the Mac');
      CheckTrue(s.TrySetByCommand(COMMAND, 'LIGHT'), 'LIGHT');
      CheckTrue(s.Display.MacAppearance = maLight, 'is light');
      CheckTrue(s.TrySetByCommand(COMMAND, 'DARK'), 'dark again');
      CheckFalse(s.TrySetByCommand(COMMAND, 'PURPLE'), 'an unknown value is refused');
      CheckTrue(s.Display.MacAppearance = maDark, 'and changes nothing');
      CheckEquals(3, Length(s.AllowedValuesForCommand(COMMAND)), 'three are offered');
   finally
      s.Free;
   end;
end;

procedure TMacAppearanceTests.Test_KeptInTheSettingsFile;
var
   a, b: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('Test_KeptInTheSettingsFile');
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      a.Display.MacAppearance := maDark;
      obj := a.ToJSON;
      try
         CheckEquals('maDark', obj.FindPath('Display.MacAppearance').AsString,
                     'where StartupMacAppearance looks for it');
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckTrue(b.Display.MacAppearance = maDark, 'and read back');
   finally
      b.Free;
      a.Free;
   end;
end;

procedure TMacAppearanceTests.Test_TheEarlyRead;
var
   path: string;

   function Read(const aText: string): TMacAppearance;
   var
      f: TextFile;
   begin
      AssignFile(f, path);
      Rewrite(f);
      try
         Write(f, aText);
      finally
         CloseFile(f);
      end;
      Result := StartupMacAppearance(path);
   end;

begin
   BeginTest('Test_TheEarlyRead');
   path := IncludeTrailingPathDelimiter(GetTempDir) +
           'tr4w-macappearance-' + IntToStr(Random(1000000000)) + '.json';
   CheckTrue(StartupMacAppearance(path) = maLight, 'no file, a first run: Light');
   try
      CheckTrue(Read('{"settings":{"Display":{"MacAppearance":"maDark"}}}') = maDark, 'Dark');
      CheckTrue(Read('{"settings":{"Display":{"MacAppearance":"maSystem"}}}') = maSystem, 'System');
      CheckTrue(Read('{"settings":{"Display":{"Language":"de"}}}') = maLight,
                'a file from before the setting: Light');
      CheckTrue(Read('{"settings":{"Display":{"MacAppearance":"maPurple"}}}') = maLight,
                'a value this build does not know: Light');
      CheckTrue(Read('{"settings": {"Display": ') = maLight, 'a broken file: Light');
   finally
      SysUtils.DeleteFile(path);
      SysUtils.DeleteFile(path + '.bad');
   end;
end;

procedure TMacAppearanceTests.Test_ARowOnlyOnAMac;
var
   s: TSettingBase;
begin
   BeginTest('Test_ARowOnlyOnAMac');
   DeclareAllSettings;
   s := FindSetting('appearance.macAppearance');
   CheckTrue(s <> nil, 'registered everywhere');
   if s <> nil then
      begin
      CheckEquals('Light', s.CaptionForValue('LIGHT'), 'its values are worded');
      CheckEquals('Dark', s.CaptionForValue('DARK'), 'Dark');
      CheckEquals('System', s.CaptionForValue('SYSTEM'), 'System');
      CheckFalse(s.NeedsRestart, 'a change applies at once');
      end;
   {$IFDEF DARWIN}
   CheckTrue(MacAppearanceOffered, 'offered here');
   CheckEquals(NAV_APPEARANCE, integer(PrefsPlacements.PageOf('appearance.macAppearance')),
               'on the Appearance page');
   {$ELSE}
   CheckFalse(MacAppearanceOffered, 'it does nothing here');
   CheckEquals(NAV_NONE, integer(PrefsPlacements.PageOf('appearance.macAppearance')),
               'so Preferences has no row for it');
   (* And does nothing when asked. *)
   ApplyMacAppearance(maDark);
   {$ENDIF}
end;

procedure TMacAppearanceTests.RunAllTests;
begin
   Test_LightUnlessStated;
   Test_OnlyTheThreeValues;
   Test_KeptInTheSettingsFile;
   Test_TheEarlyRead;
   Test_ARowOnlyOnAMac;
end;

end.
