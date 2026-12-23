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
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   Forms,
   Tree,                 (* CodeSpeed; first, so the units below win a shared name *)
   VC,
   LogK1EA,              (* StereoPinState *)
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

procedure TLiveSettingsTests.RunAllTests;
begin
   Test_QtcEnableAddsAndRemovesTheLogColumn;
   Test_ACwValueStatedByTheLogReachesTheSession;
end;

end.
