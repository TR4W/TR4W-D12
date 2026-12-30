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
unit uTestLiveSettings;
{$I ..\..\src\tr4w.inc}

(* ISSUE 487 -- A SETTING COPIED INTO LIVE STATE AT START-UP.

  Each test changes the SETTING by the route the program uses and then looks
  at its CONSUMER: the log grid's columns, the values the CW code sends with.
  The effects are installed as uProgramMain installs them. *)

interface

uses
   uTR4WTestFramework;

type
   TLiveSettingsTests = class(TTestCase)
   protected
      procedure Test_QtcEnableAddsAndRemovesTheLogColumn;
      procedure Test_ACwValueStatedByTheLogReachesTheSession;
      procedure Test_TheYcccBoxIsLeftAloneBeforeStartUpOpensIt;
      procedure Test_AlertColorIsUsedFromTheFileAndWhenItChanges;
      procedure Test_NewContestHasTheStoredAlertColor;
      procedure Test_AutoQsoNumberDecrementRedrawsTheNumber;
      procedure Test_EveryEffectHasASettingThatReportsAChange;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   TypInfo,
   Classes,
   Forms,
   Tree,                 (* CodeSpeed; first, so the units below win a shared name *)
   VC,
   LogK1EA,              (* StereoPinState *)
   LogRadio,             (* Radio1 *)
   uJSON,
   uTR4WConfigFile,      (* StartupAlertColor, SaveSettings *)
   uMainForm,            (* MainElement *)
   uTestMainFormHarness, (* EnsureTestMainForm *)
   LogWind,              (* CWEnabled *)
   MainUnit,             (* SetColumnsWidth, LogRowTextFor *)
   PostUnit,             (* Contest *)
   utils_text,           (* CharBufferText / SetCharBuffer *)
   uADIF,                (* InitContestExchangeForParse *)
   uCFG,                 (* ClearContestCFGCommands *)
   uContestRegistry,     (* ContestHandleOf *)
   uLogGrid,
   uLogStore,
   uSettingsEffects,
   uSettingsModel,
   uYCCCSO2R,            (* YCCCSwitchingWanted *)
   uTestLatestContest,   (* MakeTestContestLog / ScrubTestLog *)
   uTestSettingValueWidth; (* SeedRows *)

type
   (* Everything InstallSettingsEffects and these tests can move. *)
   TSavedLive = record
      OnChanged: TSettingChanged;
      Speed: integer;
      Enabled: boolean;
      Stereo: boolean;
   end;

function SaveLive: TSavedLive;
begin
   Result.OnChanged := Settings.OnChanged;
   Result.Speed := CodeSpeed;
   Result.Enabled := CWEnabled;
   Result.Stereo := StereoPinState;
end;

procedure RestoreLive(const aSaved: TSavedLive);
begin
   (* The gate shut again, as before start-up finished: the other suites run
     with no live effect. *)
   InstallTokenEffects;
   Settings.OnChanged := aSaved.OnChanged;
   CodeSpeed := aSaved.Speed;
   CWEnabled := aSaved.Enabled;
   StereoPinState := aSaved.Stereo;
end;

(* The cell a received QTC writes in the QTC column. *)
function QtcCell: string;
var
   qtc: ContestExchange;
   row: TLogRowText;
begin
   InitContestExchangeForParse(qtc);
   qtc.ceRecordKind := rkQTCR;
   qtc.Callsign := 'DL1ABC';
   qtc.Band := Band20;
   qtc.Mode := CW;
   qtc.NumberSent := 7;
   LogRowTextFor(qtc, row);
   Result := string(row[logColQTC]);
end;

procedure TLiveSettingsTests.Test_QtcEnableAddsAndRemovesTheLogColumn;
var
   saved: TSavedLive;
   savedContest: TContestHandle;
   savedQtc, savedStated: boolean;
   savedColumns: array[LogColumnsType] of TLogColumnsInfo;
   c: LogColumnsType;
   form: TForm;
   grid: TLogGrid;
   without: integer;
begin
   BeginTest('QTC ENABLE changed while the log is open adds and removes its column');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   saved := SaveLive;
   savedContest := Contest;
   savedQtc := Settings.Qtc.Enable;
   savedStated := Settings.CommandIsStated('QTC ENABLE');
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      savedColumns[c] := ColumnsArray[c];
      end;
   form := TForm.CreateNew(nil);
   try
      (* AS START-UP: the settings loaded, the effects on, the columns decided,
        the window built. *)
      Contest := ContestHandleOf(CQWWCW);
      Settings.Qtc.Enable := False;
      InstallSettingsEffects;
      SetColumnsWidth;
      grid := TLogGrid.Create(form);
      grid.Parent := form;
      grid.BuildColumns;
      without := grid.ColCount;

      CheckTrue(Settings.TrySetByCommand('QTC ENABLE', 'TRUE'), 'the setting took');
      CheckEquals(without + 1, grid.ColCount, 'on: the open log has one more column');
      CheckTrue(Pos('0007', QtcCell) = 1, 'and a QTC''s number is written into it: "' + QtcCell + '"');

      CheckTrue(Settings.TrySetByCommand('QTC ENABLE', 'FALSE'), 'and took again');
      CheckEquals(without, grid.ColCount, 'off: the column is gone');
   finally
      form.Free;
      RestoreLive(saved);
      Settings.Qtc.Enable := savedQtc;
      Settings.SetCommandStated('QTC ENABLE', savedStated);
      Contest := savedContest;
      for c := Low(LogColumnsType) to High(LogColumnsType) do
         begin
         ColumnsArray[c] := savedColumns[c];
         end;
   end;
end;

function NoContestSetUp(const aContestId: ShortString): boolean;
begin
   Result := True;
end;

(* THE ORDER OF uProgramMain: the settings load, ReadInConfigFile copies the
  three CW values into the session, the contest log replays the rows its .cfg
  stated, and only then are the effects switched on. *)
procedure TLiveSettingsTests.Test_ACwValueStatedByTheLogReachesTheSession;
var
   saved: TSavedLive;
   fn, savedLogName: string;
   savedSilent: boolean;
   savedSpeed: TCwCodeSpeed;
   savedEnable, savedHigh: boolean;
begin
   BeginTest('CODE SPEED, CW ENABLE and STEREO PIN HIGH replayed from a log reach the session');
   saved := SaveLive;
   savedSilent := tSilentExport;
   savedLogName := CharBufferText(TR4W_LOG_FILENAME);
   savedSpeed := Settings.Cw.CodeSpeed;
   savedEnable := Settings.Cw.Enable;
   savedHigh := Settings.Cw.StereoPinHigh;
   fn := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_live487_' +
         IntToStr(GetProcessID) + '.db';
   ScrubTestLog(fn);
   try
      InstallTokenEffects;
      Settings.Cw.CodeSpeed := 25;
      Settings.Cw.Enable := True;
      Settings.Cw.StereoPinHigh := False;
      CodeSpeed := Settings.Cw.CodeSpeed;
      CWEnabled := Settings.Cw.Enable;
      StereoPinState := Settings.Cw.StereoPinHigh;

      MakeTestContestLog(fn, ContestHandleOf(CQWWCW), '');
      SeedRows(fn, ['CODE SPEED', '31', 'CW ENABLE', 'FALSE', 'STEREO PIN HIGH', 'TRUE']);
      tSilentExport := True;
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, ChangeFileExt(fn, '.trw'));
      tSilentExport := False;
      LogStoreApplyContestConfigWith(@NoContestSetUp);
      CheckTrue(LogStoreIsUsable, 'the store opened the log');
      CheckEquals(31, Settings.Cw.CodeSpeed, 'the log''s CODE SPEED is in force');

      (* THE GAP ITSELF: the replay came after the copy and before the
        effects, so it has not reached what CW is sent with. *)
      CheckEquals(25, CodeSpeed, 'the replay alone leaves the session at the old speed');
      CheckTrue(CWEnabled, 'and the old gate');
      CheckFalse(StereoPinState, 'and the old stereo state');

      InstallSettingsEffects;

      CheckEquals(31, CodeSpeed, 'the speed CW is sent at is the log''s');
      CheckFalse(CWEnabled, 'the gate every CW message passes is the log''s');
      CheckTrue(StereoPinState, 'and so is the stereo state');

      (* AND ONLY ONCE: a session change after start-up is the operator's. *)
      CodeSpeed := 28;
      CheckEquals(31, Settings.Cw.CodeSpeed, 'a speed key does not write the setting');
   finally
      tSilentExport := True;
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, savedLogName);
      tSilentExport := savedSilent;
      Settings.OnChanged := nil;
      ClearContestCFGCommands;
      Settings.Cw.CodeSpeed := savedSpeed;
      Settings.Cw.Enable := savedEnable;
      Settings.Cw.StereoPinHigh := savedHigh;
      RestoreLive(saved);
      ScrubTestLog(fn);
   end;
end;

(* ISSUE 528. The consumer is a radio that is not connected: the main window
  writes its name in the Alert Color. *)
procedure TLiveSettingsTests.Test_AlertColorIsUsedFromTheFileAndWhenItChanges;
var
   saved: TSavedLive;
   savedToken: string;
   savedColor: tr4wColors;
   savedDown: boolean;
   root, group: TJSONObject;
begin
   BeginTest('ALERT COLOR is used from the settings file, and at once when it changes');
   saved := SaveLive;
   savedToken := Settings.MainWindow.AlertColor;
   savedColor := AlertColor;
   savedDown := Radio1.RadioDisconnected;
   root := TJSONObject.Create;
   try
      EnsureTestMainForm;
      Radio1.RadioDisconnected := True;

      (* AS START-UP: subscribed, then the file is read, then the window. *)
      InstallTokenEffects;
      group := TJSONObject.Create;
      root.AddPair('MainWindow', group);
      group.AddPair('AlertColor', tr4wColorsSA[trBlue]);
      Settings.FromJSON(root);
      CheckEquals(tr4wColorsSA[trBlue], Settings.MainWindow.AlertColor, 'the file''s color loaded');
      RefreshMainWindowElementColors;
      CheckEquals(tr4wColorsArray[trBlue], MainElement(mweRadioOne).Font.Color,
                  'and the main window draws with it');

      InstallSettingsEffects;
      CheckTrue(Settings.TrySetByCommand('ALERT COLOR', tr4wColorsSA[trYellow]), 'changed');
      CheckEquals(tr4wColorsArray[trYellow], MainElement(mweRadioOne).Font.Color,
                  'the window is redrawn in the new color at once');
   finally
      root.Free;
      RestoreLive(saved);
      Settings.MainWindow.AlertColor := savedToken;
      AlertColor := savedColor;
      Radio1.RadioDisconnected := savedDown;
      ReleaseTestMainForm;
   end;
end;

(* NEW CONTEST OPENS BEFORE THE SETTINGS ARE LOADED, so start-up reads this one
  value out of the file first. That the window draws its refusal in VC's
  AlertColor is uTestParkListFrame's. *)
procedure TLiveSettingsTests.Test_NewContestHasTheStoredAlertColor;
var
   stored: TR4WSettings;
   savedColor: tr4wColors;
   fn: string;
begin
   BeginTest('the stored ALERT COLOR is in force before the settings are loaded');
   savedColor := AlertColor;
   fn := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_alert528_' +
         IntToStr(GetProcessID) + '.json';
   stored := TR4WSettings.Create;
   try
      AlertColor := trAlert;
      CheckEquals('', StartupAlertColor(fn), 'no file, a first run');
      ApplyAlertColorToken(StartupAlertColor(fn));
      CheckTrue(AlertColor = trAlert, 'keeps the default');

      stored.MainWindow.AlertColor := tr4wColorsSA[trBlue];
      CheckTrue(SaveSettings(fn, stored), 'a settings file with another color');
      ApplyAlertColorToken(StartupAlertColor(fn));
      CheckTrue(AlertColor = trBlue, 'and that is the color');

      ApplyAlertColorToken('NO SUCH COLOR');
      CheckTrue(AlertColor = trBlue, 'an unknown one changes nothing');
   finally
      stored.Free;
      AlertColor := savedColor;
      SysUtils.DeleteFile(fn);
   end;
end;

procedure TLiveSettingsTests.Test_AutoQsoNumberDecrementRedrawsTheNumber;
var
   saved: TSavedLive;
   savedOn: boolean;

   function Shown: string;
   begin
      Result := string(TR4WMainForm.pnlQSONumber.Caption);
   end;

begin
   BeginTest('AUTO QSO NUMBER DECREMENT marks the number on screen at once');
   saved := SaveLive;
   savedOn := Settings.Operating.AutoQsoNumberDecrement;
   try
      EnsureTestMainForm;
      Settings.Operating.AutoQsoNumberDecrement := False;
      DisplayNextQSONumber;
      InstallSettingsEffects;
      CheckTrue(Pos('*', Shown) = 0, 'off: no mark, "' + Shown + '"');

      CheckTrue(Settings.TrySetByCommand('AUTO QSO NUMBER DECREMENT', 'TRUE'), 'turned on');
      CheckTrue(Pos('*', Shown) = 1, 'the number has its star: "' + Shown + '"');
      CheckTrue(Settings.TrySetByCommand('AUTO QSO NUMBER DECREMENT', 'FALSE'), 'turned off');
      CheckTrue(Pos('*', Shown) = 0, 'and loses it: "' + Shown + '"');
   finally
      RestoreLive(saved);
      Settings.Operating.AutoQsoNumberDecrement := savedOn;
      ReleaseTestMainForm;
   end;
end;

(* ------------------------------------------------------------ THE GUARD ---

  AN ARM OF uSettingsEffects RUNS ONLY WHEN THE SETTING IT NAMES REPORTS A
  CHANGE, and nothing else in the tree said so when one did not: the compiler
  sees a string, and the setting saves and reads back correctly. Eight arms were
  dead that way (issues 487 and 528).

  The settings are read out of the unit's own source, so a new arm is checked
  without anybody remembering this test. *)

const
   (* The BandMap arm serves a group. These members report nothing, and may:
     reading them is enough. All but the last are read as the map is drawn, and
     Preferences asks for that at each Save
     (uTestPrefsPages.Test_ASaveRedrawsTheBandMap); the last is read when the
     operator tunes to a spot. *)
   GROUP_MEMBERS_THAT_REPORT_NOTHING: array[0..15] of string =
      (
      'BandMap.SelectionColor', 'BandMap.DupeColor', 'BandMap.MultColor',
      'BandMap.ActiveBandColor', 'BandMap.OtherBandColor',
      'BandMap.VfoMarkerColor', 'BandMap.SpecialCallColor',
      'BandMap.SpecialCallBonusStations', 'BandMap.DecayTime',
      'BandMap.GuardBand', 'BandMap.ItemHeight', 'BandMap.ItemWidth',
      'BandMap.Size', 'BandMap.ClickGoesToExchange',
      (* Neither is a value an open log uses: the station has no park of its own, and
        the main callsign only fills in the New Contest dialog. *)
      'My.Park', 'My.MainCallsign'
      );

var
   GReported: string = '';

procedure NoteReported(const aPath: string);
begin
   GReported := GReported + aPath + ';';
end;

(* The quoted texts of a Pascal source, comments left out. *)
procedure CollectLiterals(const aSource: string; aInto: TStrings);
var
   i, start: integer;
begin
   i := 1;
   while i <= Length(aSource) do
      begin
      if Copy(aSource, i, 2) = '(*' then
         begin
         while (i <= Length(aSource)) and (Copy(aSource, i, 2) <> '*)') do
            begin
            Inc(i);
            end;
         Inc(i, 2);
         end
      else if aSource[i] = '{' then
         begin
         while (i <= Length(aSource)) and (aSource[i] <> '}') do
            begin
            Inc(i);
            end;
         Inc(i);
         end
      else if Copy(aSource, i, 2) = '//' then
         begin
         while (i <= Length(aSource)) and (aSource[i] <> #10) do
            begin
            Inc(i);
            end;
         end
      else if aSource[i] = '''' then
         begin
         start := i + 1;
         Inc(i);
         while (i <= Length(aSource)) and (aSource[i] <> '''') do
            begin
            Inc(i);
            end;
         aInto.Add(AnsiString(Copy(aSource, start, i - start)));
         Inc(i);
         end
      else
         begin
         Inc(i);
         end;
      end;
end;

function GroupOf(aSettings: TR4WSettings; const aName: string): TObject;
var
   info: PPropInfo;
begin
   Result := nil;
   info := GetPropInfo(aSettings, AnsiString(aName));
   if (info <> nil) and (info^.PropType^.Kind = tkClass) then
      begin
      Result := GetObjectProp(aSettings, info);
      end;
end;

(* '' when a new value on aPath is reported, else what is wrong. *)
function WhyNotReported(aSettings: TR4WSettings; const aPath: string): string;
var
   group: TObject;
   info: PPropInfo;
   data: PTypeData;
   dot, now: integer;
begin
   Result := '';
   dot := Pos('.', aPath);
   info := nil;
   group := GroupOf(aSettings, Copy(aPath, 1, dot - 1));
   if group <> nil then
      begin
      info := GetPropInfo(group, AnsiString(Copy(aPath, dot + 1, MaxInt)));
      end;
   if info = nil then
      begin
      Result := 'there is no such setting';
      Exit;
      end;

   GReported := '';
   case info^.PropType^.Kind of
      tkBool:
         begin
         SetOrdProp(group, info, 1 - GetOrdProp(group, info));
         end;
      tkInteger, tkEnumeration, tkChar, tkWChar, tkUChar:
         begin
         data := GetTypeData(info^.PropType);
         now := GetOrdProp(group, info);
         if now < data^.MaxValue then
            begin
            SetOrdProp(group, info, now + 1);
            end
         else
            begin
            SetOrdProp(group, info, now - 1);
            end;
         end;
      tkString, tkLString, tkAString, tkUString, tkWString:
         begin
         SetUnicodeStrProp(group, info, GetUnicodeStrProp(group, info) + '1');
         end;
      else
         begin
         Result := 'this test cannot change a setting of its type';
         Exit;
         end;
   end;

   if Pos(SysUtils.UpperCase(aPath) + ';', SysUtils.UpperCase(GReported)) = 0 then
      begin
      Result := 'its setter reports no change, so the effect never runs';
      end;
end;

function MayReportNothing(const aPath: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(GROUP_MEMBERS_THAT_REPORT_NOTHING) to High(GROUP_MEMBERS_THAT_REPORT_NOTHING) do
      begin
      if UnicodeSameText(GROUP_MEMBERS_THAT_REPORT_NOTHING[i], aPath) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TLiveSettingsTests.Test_EveryEffectHasASettingThatReportsAChange;
const
   (* Far below today's count: a source this cannot read must not pass. *)
   FEWEST_PATHS = 30;
var
   s: TR4WSettings;
   literals, lines: TStringList;
   source, text, path, why: string;
   props: PPropList;
   i, p, count, paths, groups, dot: integer;
begin
   BeginTest('every effect names a setting that reports its change');
   source := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..'
                            + PathDelim + 'src' + PathDelim + 'uSettingsEffects.pas');
   s := TR4WSettings.Create;
   literals := TStringList.Create;
   lines := TStringList.Create;
   try
      s.OnChanged := @NoteReported;
      lines.LoadFromFile(AnsiString(source));
      CollectLiterals(string(lines.Text), literals);
      paths := 0;
      groups := 0;
      for i := 0 to literals.Count - 1 do
         begin
         text := string(literals[i]);
         dot := Pos('.', text);
         if (dot < 2) or (Pos(' ', text) > 0) then
            begin
            Continue;
            end;

         if dot < Length(text) then
            begin
            Inc(paths);
            why := WhyNotReported(s, text);
            CheckEquals('', why, text);
            Continue;
            end;

         (* 'BandMap.' -- an arm for every member of the group. *)
         Inc(groups);
         text := Copy(text, 1, dot - 1);
         CheckTrue(GroupOf(s, text) <> nil, text + ' is a group of settings');
         count := GetPropList(GroupOf(s, text).ClassInfo, props);
         try
            for p := 0 to count - 1 do
               begin
               path := text + '.' + string(props^[p]^.Name);
               if props^[p]^.PropType^.Kind = tkClass then
                  begin
                  Continue;
                  end;
               why := WhyNotReported(s, path);
               if MayReportNothing(path) then
                  begin
                  CheckTrue(why <> '', path + ' reports its change now: take it off the list');
                  end
               else
                  begin
                  CheckEquals('', why, path);
                  end;
               end;
         finally
            FreeMem(props);
         end;
         end;
      CheckTrue(paths >= FEWEST_PATHS, 'the effects were read: ' + IntToStr(paths));
      CheckEquals(3, groups, 'and all three groups');
   finally
      lines.Free;
      literals.Free;
      s.Free;
      GReported := '';
   end;
end;

(* YCCC SO2R ENABLE opens the box when it is changed, but only after start-up has
  asked for it: this binary must never open the one on the bench. *)
procedure TLiveSettingsTests.Test_TheYcccBoxIsLeftAloneBeforeStartUpOpensIt;
var
   saved: TSavedLive;
   savedEnable: boolean;
begin
   BeginTest('YCCC SO2R ENABLE opens no box before start-up does');
   saved := SaveLive;
   savedEnable := Settings.Yccc.So2rEnable;
   try
      Settings.Yccc.So2rEnable := False;
      InstallSettingsEffects;
      Settings.Yccc.So2rEnable := True;
      CheckFalse(YCCCSwitchingWanted, 'nothing asked for the box');
   finally
      Settings.Yccc.So2rEnable := savedEnable;
      RestoreLive(saved);
   end;
end;

procedure TLiveSettingsTests.RunAllTests;
begin
   Test_QtcEnableAddsAndRemovesTheLogColumn;
   Test_ACwValueStatedByTheLogReachesTheSession;
   Test_TheYcccBoxIsLeftAloneBeforeStartUpOpensIt;
   Test_AlertColorIsUsedFromTheFileAndWhenItChanges;
   Test_NewContestHasTheStoredAlertColor;
   Test_AutoQsoNumberDecrementRedrawsTheNumber;
   Test_EveryEffectHasASettingThatReportsAChange;
end;

end.
