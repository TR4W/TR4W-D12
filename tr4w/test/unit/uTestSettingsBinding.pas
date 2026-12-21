(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
 If not, ref:
 http://www.gnu.org/licenses/gpl-3.0.txt
 *)

(* A PREFERENCES FIELD AND ITS SETTING (uSettingsBinding): what counts as an
  edit. A field nobody touched is not written; one changed and changed back is
  written both times. *)
unit uTestSettingsBinding;

{$I tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TSettingsBindingTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FDir: string;
      FOldIni: string;
      FWas: string;
      function  Redirect: boolean;
      procedure Restore;
      procedure Test_AFieldChangedBackIsWritten;
      procedure Test_AnUntouchedFieldIsNotWritten;
   end;

implementation

uses
   SysUtils,
   StdCtrls,
   VC,                   (* TR4W_INI_FILENAME *)
   utils_text,           (* CharBufferText, SetCharBuffer *)
   uTR4WConfigFile,      (* TR4WConfigFileName *)
   uSettingsBinding,
   uSettingsModel;

const
   KEY = 'bandmap.specialCallColor';

(* A BINDING'S SAVE WRITES THE SETTINGS FILE, so it is pointed at a folder of
  this suite's own. False, and the check skipped, when that did not take: a
  --settings switch would win, and a real file would be written. *)
function TSettingsBindingTests.Redirect: boolean;
begin
   FDir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'tr4wbind_' +
           IntToStr(GetProcessID) + PathDelim;
   ForceDirectories(FDir);
   FOldIni := CharBufferText(TR4W_INI_FILENAME);
   SetCharBuffer(TR4W_INI_FILENAME, FDir + 'tr4w.ini');
   Result := Pos(FDir, TR4WConfigFileName) = 1;
   if not Result then
      begin
      CheckTrue(False, 'the settings file was not redirected (' +
                       TR4WConfigFileName + ')');
      SetCharBuffer(TR4W_INI_FILENAME, FOldIni);
      Exit;
      end;
   FWas := Settings.BandMap.SpecialCallColor;
end;

procedure TSettingsBindingTests.Restore;
begin
   Settings.BandMap.SpecialCallColor := FWas;
   DeleteFile(TR4WConfigFileName);
   SetCharBuffer(TR4W_INI_FILENAME, FOldIni);
   RemoveDir(FDir);
end;

procedure TSettingsBindingTests.Test_AFieldChangedBackIsWritten;
var
   bindings: TSettingBindings;
   box: TEdit;
   errors: string;
begin
   BeginTest('Test_AFieldChangedBackIsWritten');
   if not Redirect then
      begin
      Exit;
      end;
   bindings := TSettingBindings.Create;
   box := TEdit.Create(nil);
   try
      Settings.BandMap.SpecialCallColor := 'MAGENTA';
      bindings.Bind(box, KEY);
      bindings.LoadAll;
      CheckEquals('MAGENTA', string(box.Text), 'loaded');

      box.Text := 'BLACK';
      CheckTrue(bindings.SaveAll(errors), 'the change is taken');
      CheckEquals('BLACK', Settings.BandMap.SpecialCallColor, 'changed');

      box.Text := 'MAGENTA';
      CheckTrue(bindings.SaveAll(errors), 'and the change back');
      CheckEquals('MAGENTA', Settings.BandMap.SpecialCallColor, 'back to the first value');
   finally
      box.Free;
      bindings.Free;
      Restore;
   end;
end;

(* The rule RememberAccepted must not break: a setting that moved under an
  open window keeps its running value. *)
procedure TSettingsBindingTests.Test_AnUntouchedFieldIsNotWritten;
var
   bindings: TSettingBindings;
   box: TEdit;
   errors: string;
begin
   BeginTest('Test_AnUntouchedFieldIsNotWritten');
   if not Redirect then
      begin
      Exit;
      end;
   bindings := TSettingBindings.Create;
   box := TEdit.Create(nil);
   try
      Settings.BandMap.SpecialCallColor := 'MAGENTA';
      bindings.Bind(box, KEY);
      bindings.LoadAll;
      Settings.BandMap.SpecialCallColor := 'BLUE';
      CheckTrue(bindings.SaveAll(errors), 'nothing to refuse');
      CheckEquals('BLUE', Settings.BandMap.SpecialCallColor, 'the running value stands');

      box.Text := 'BLACK';
      bindings.SaveAll(errors);
      Settings.BandMap.SpecialCallColor := 'GREEN';
      bindings.SaveAll(errors);
      CheckEquals('GREEN', Settings.BandMap.SpecialCallColor,
                  'and so after an accepted edit');
   finally
      box.Free;
      bindings.Free;
      Restore;
   end;
end;

procedure TSettingsBindingTests.RunAllTests;
begin
   Test_AFieldChangedBackIsWritten;
   Test_AnUntouchedFieldIsNotWritten;
end;

end.
