unit uTestRotatorPresets;
{$I ..\..\src\tr4w.inc}

(* A LABEL FOR EACH ROTATOR PRESET -- issue 462: what a button says
  (uRotatorPreset) and the window that edits them (uRotatorPresetsForm). *)

interface

uses
   uTR4WTestFramework,
   uRotatorPresetsForm;

type
   TRotatorPresetTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FForm: TfrmRotatorPresets;
      (* One for each character, so that a room is a count of characters. *)
      function CharacterCount(const aText: string): integer;
      procedure CheckFit(const aLabel, aValue: string; aRoom: integer;
                         const aExpected, aWhat: string);
      procedure CheckNothingCut(const aWhat: string);

      procedure Test_TheText;
      procedure Test_TheLabelIsShortenedNotTheValue;
      procedure Test_AnOlderFileHasNoLabels;
      procedure Test_TheWindowGivesBackWhatWasTyped;
      procedure Test_NothingTypedIsNoChange;
      procedure Test_ALabelNeedsAValue;
      procedure Test_TheKeysAndTheLayout;
      procedure CheckButtons(const aWhat: string);
      procedure Test_TheButtonsOfTheRotatorWindow;
   end;

implementation

uses
   Classes, SysUtils, Forms, Controls, StdCtrls,
   uRotatorPreset,
   uRotatorForm,
   uLCLFormHelpers,      (* TextWidthInFont *)
   uSettingsModel,
   uAppStrings,
   uTestMessageBoxes,    (* OnTestBox *)
   uTestShowOffScreen;

var
   GHeard: string;

procedure HearBox(const aMessage: string);
begin
   GHeard := aMessage;
end;

function TRotatorPresetTests.CharacterCount(const aText: string): integer;
begin
   Result := Length(aText);
end;

procedure TRotatorPresetTests.CheckFit(const aLabel, aValue: string; aRoom: integer;
                                       const aExpected, aWhat: string);
begin
   CheckEquals(aExpected, PresetTextToFit(aLabel, aValue, aRoom, CharacterCount), aWhat);
end;

procedure TRotatorPresetTests.Test_TheText;
begin
   BeginTest('A preset shows its label and value, or the value alone');
   CheckEquals('Australia (VK)', PresetText('Australia', 'VK'), 'both');
   CheckEquals('VK', PresetText('', 'VK'), 'no label, no parentheses');
   CheckEquals('', PresetText('Australia', ''), 'a label alone is no preset');
   CheckEquals('', PresetText('', ''), 'an empty slot');
end;

procedure TRotatorPresetTests.Test_TheLabelIsShortenedNotTheValue;
var
   room: integer;
   text: string;
begin
   BeginTest('A long label is shortened and the value never is');
   CheckFit('Australia', 'VK', 14, 'Australia (VK)', 'just fits');
   CheckFit('Australia', 'VK', 13, 'Austral' + #$2026 + ' (VK)', 'one too wide');
   CheckFit('New Zealand', 'ZL', 10, 'New' + #$2026 + ' (ZL)', 'no space before the dots');
   CheckFit('Australia', 'VK', 7, 'A' + #$2026 + ' (VK)', 'one letter');
   CheckFit('Australia', 'VK', 6, 'VK', 'not one letter fits');
   CheckFit('Australia', 'VK', 0, 'VK', 'no room for the value either');
   CheckFit('', 'VP2E/NY4I', 3, 'VP2E/NY4I', 'a value alone is not cut');
   CheckFit('A', 'VK', 5, 'VK', 'a label of one letter cannot be shorter');
   (* U+1F43C is two code units: half of it is no character. *)
   CheckFit(#$D83D#$DC3C + 'panda', 'BY', 7, 'BY', 'no half of a pair');
   CheckFit(#$D83D#$DC3C + 'panda', 'BY', 8, #$D83D#$DC3C#$2026 + ' (BY)', 'the whole pair');

   for room := 7 to 40 do
      begin
      text := PresetTextToFit('Papua New Guinea and the Solomons', 'P29', room, CharacterCount);
      CheckTrue((Length(text) <= room) and (Pos('P29', text) > 0),
                'fits, with its value, in ' + IntToStr(room));
      end;
end;

procedure TRotatorPresetTests.Test_AnOlderFileHasNoLabels;
var
   list: TStringList;
begin
   BeginTest('A slot past the end of the list is empty');
   list := TStringList.Create;
   try
      CheckEquals('', PresetSlot(list, 1), 'no list yet');
      list.Add('VK');
      CheckEquals('VK', PresetSlot(list, 1), 'the slot that is there');
      CheckEquals('', PresetSlot(list, 2), 'past the end');
      CheckEquals('', PresetSlot(list, 0), 'before the first');
   finally
      list.Free;
   end;
end;

procedure TRotatorPresetTests.Test_TheWindowGivesBackWhatWasTyped;
var
   labels, values: TStringList;
begin
   BeginTest('The presets window gives back what was typed, slot by slot');
   labels := TStringList.Create;
   values := TStringList.Create;
   FForm := TfrmRotatorPresets.Create(nil);
   try
      values.Add('90');
      values.Add('');
      values.Add('K4');
      FForm.LoadPresets(labels, values);
      CheckEquals('K4', UTF8Decode(FForm.ValueBox(3).Text), 'an old file fills the values');
      CheckEquals('', UTF8Decode(FForm.LabelBox(3).Text), 'and has no labels');

      FForm.LabelBox(8).Text := UTF8Encode('  ' + #$00D6 + 'sterreich ');
      FForm.ValueBox(8).Text := ' oe ';
      CheckTrue(FForm.StorePresets(labels, values), 'something changed');
      CheckEquals(ROTATOR_PRESET_COUNT, labels.Count, 'every label slot');
      CheckEquals(ROTATOR_PRESET_COUNT, values.Count, 'every value slot');
      CheckEquals(#$00D6 + 'sterreich', PresetSlot(labels, 8), 'the label as typed, trimmed');
      CheckEquals('OE', PresetSlot(values, 8), 'the value in capitals, trimmed');
      CheckEquals('90', PresetSlot(values, 1), 'the other values stand');
      CheckEquals('', PresetSlot(values, 2), 'a skipped slot stays empty');
   finally
      FreeAndNil(FForm);
      values.Free;
      labels.Free;
   end;
end;

procedure TRotatorPresetTests.Test_NothingTypedIsNoChange;
var
   labels, values: TStringList;
begin
   BeginTest('OK with nothing changed rewrites nothing');
   labels := TStringList.Create;
   values := TStringList.Create;
   FForm := TfrmRotatorPresets.Create(nil);
   try
      values.Add('90');
      FForm.LoadPresets(labels, values);
      CheckFalse(FForm.StorePresets(labels, values), 'no change');
      CheckEquals(1, values.Count, 'the list is left alone');
      CheckEquals(0, labels.Count, 'and so are the labels');
      FForm.LabelBox(1).Text := 'East';
      CheckTrue(FForm.StorePresets(labels, values), 'a label alone is a change');
   finally
      FreeAndNil(FForm);
      values.Free;
      labels.Free;
   end;
end;

procedure TRotatorPresetTests.Test_ALabelNeedsAValue;
var
   box: TEdit;
   problem: string;
begin
   BeginTest('A label without a value is refused, naming the preset');
   FForm := TfrmRotatorPresets.Create(nil);
   try
      CheckEquals('', FForm.FirstProblem(box), 'all empty is fine');
      FForm.ValueBox(2).Text := '90';
      CheckEquals('', FForm.FirstProblem(box), 'a value without a label is fine');
      FForm.LabelBox(2).Text := 'East';
      CheckEquals('', FForm.FirstProblem(box), 'both are fine');

      FForm.LabelBox(5).Text := 'Australia';
      problem := FForm.FirstProblem(box);
      CheckEquals(UnicodeFormat(SRotatorLabelNeedsValue, [5]), problem, 'names preset 5');
      CheckTrue(box = FForm.ValueBox(5), 'the box that is missing its value');

      FForm.ValueBox(5).Text := '361';
      CheckEquals(UnicodeFormat(SRotatorInvalidPreset, [5]), FForm.FirstProblem(box),
                  'a value that is none');

      GHeard := '';
      OnTestBox := HearBox;
      try
         FForm.btnOKClick(nil);
      finally
         OnTestBox := nil;
      end;
      CheckEquals(UnicodeFormat(SRotatorInvalidPreset, [5]), GHeard, 'OK says it');
      CheckEquals(mrNone, FForm.ModalResult, 'and the window stays');

      FForm.ValueBox(5).Text := '270';
      FForm.btnOKClick(nil);
      CheckEquals(mrOk, FForm.ModalResult, 'corrected, it closes');
   finally
      FreeAndNil(FForm);
   end;
end;

(* No child reaches past its parent, and every box keeps its designed width. *)
procedure TRotatorPresetTests.CheckNothingCut(const aWhat: string);
var
   i: integer;
   control: TControl;
begin
   for i := 0 to FForm.pnlRows.ControlCount - 1 do
      begin
      control := FForm.pnlRows.Controls[i];
      CheckTrue((control.Left + control.Width <= FForm.pnlRows.ClientWidth) and
                (control.Top + control.Height <= FForm.pnlRows.ClientHeight),
                aWhat + UTF8Decode(control.Name) + ' is inside the rows');
      end;
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      CheckTrue(FForm.LabelBox(i).Left + FForm.LabelBox(i).Width <= FForm.ValueBox(i).Left,
                aWhat + 'value beside its label ' + IntToStr(i));
      CheckEquals(FForm.LabelBox(i).Top, FForm.ValueBox(i).Top, aWhat + 'one row ' + IntToStr(i));
      if i > 1 then
         begin
         CheckTrue(FForm.LabelBox(i).Top >= FForm.LabelBox(i - 1).Top + FForm.LabelBox(i - 1).Height,
                   aWhat + 'rows do not overlap ' + IntToStr(i));
         end;
      end;
   CheckTrue(FForm.pnlRows.Width <= FForm.ClientWidth, aWhat + 'the rows fit the window');
   CheckTrue(FForm.pnlButtons.Top >= FForm.pnlRows.Top + FForm.pnlRows.Height,
             aWhat + 'the buttons are under the rows');
   CheckTrue(FForm.pnlButtons.Top + FForm.pnlButtons.Height <= FForm.ClientHeight,
             aWhat + 'the buttons are in the window');
   CheckTrue((FForm.btnOK.Left >= 0) and
             (FForm.btnCancel.Left + FForm.btnCancel.Width <= FForm.pnlButtons.ClientWidth),
             aWhat + 'the buttons are whole');
end;

procedure TRotatorPresetTests.Test_TheKeysAndTheLayout;
var
   i: integer;
   next: TWinControl;
begin
   BeginTest('Tab goes label, value, label, and no font cuts the window');
   Application.Initialize;
   FForm := TfrmRotatorPresets.Create(nil);
   try
      ShowOffScreen(FForm);
      CheckNothingCut('default font: ');
      CheckTrue(FForm.btnOK.Default and FForm.btnCancel.Cancel, 'Enter is OK, Escape is Cancel');

      for i := 1 to ROTATOR_PRESET_COUNT do
         begin
         CheckEquals((i - 1) * 2, FForm.LabelBox(i).TabOrder, 'label ' + IntToStr(i));
         CheckEquals((i - 1) * 2 + 1, FForm.ValueBox(i).TabOrder, 'value ' + IntToStr(i));
         end;
      next := FForm.LabelBox(1);
      CheckTrue(FForm.ActiveControl = next, 'it opens in the first label');

      FForm.Font.Size := 14;
      Application.ProcessMessages;
      CheckNothingCut('14 points: ');
   finally
      FreeAndNil(FForm);
   end;
end;

procedure TRotatorPresetTests.CheckButtons(const aWhat: string);
var
   i: integer;
   button: TButton;
   shown: string;
begin
   for i := 0 to TR4WRotatorForm.pnlPresets.ControlCount - 1 do
      begin
      button := TButton(TR4WRotatorForm.pnlPresets.Controls[i]);
      CheckTrue(button.Left + button.Width <= TR4WRotatorForm.pnlPresets.ClientWidth,
                aWhat + 'inside the panel: ' + UTF8Decode(button.Name));
      CheckTrue(TextWidthInFont(button.Font, button.Caption) < button.Width,
                aWhat + 'text inside the button: ' + UTF8Decode(button.Name));
      end;

   CheckEquals('Australia (VK)', UTF8Decode(TR4WRotatorForm.btnPreset1.Caption), aWhat + 'both');
   CheckFalse(TR4WRotatorForm.btnPreset1.ShowHint, aWhat + 'nothing is hidden, so no hint');
   CheckEquals('K4', UTF8Decode(TR4WRotatorForm.btnPreset2.Caption), aWhat + 'no label');

   shown := UTF8Decode(TR4WRotatorForm.btnPreset3.Caption);
   CheckTrue((Pos(#$2026, shown) > 0) and (Pos(' (P29)', shown) > 0),
             aWhat + 'a long label is shortened before its value: ' + shown);
   CheckTrue(TR4WRotatorForm.btnPreset3.ShowHint, aWhat + 'and the hint says it all');
   CheckEquals('Papua New Guinea and every one of the Solomon Islands (P29)',
               UTF8Decode(TR4WRotatorForm.btnPreset3.Hint), aWhat + 'the whole text');

   CheckEquals('W1 && W2 (45)', UTF8Decode(TR4WRotatorForm.btnPreset4.Caption),
               aWhat + 'an ampersand is a letter');
   CheckEquals(Format(SRotatorPreset, [5]), TR4WRotatorForm.btnPreset5.Caption, aWhat + 'empty');
   CheckFalse(TR4WRotatorForm.btnPreset5.Enabled, aWhat + 'and it turns nothing');
end;

procedure TRotatorPresetTests.Test_TheButtonsOfTheRotatorWindow;
var
   oldLabels, oldValues: TStringList;
begin
   BeginTest('The rotator window shows label and value, and cuts no value');
   Application.Initialize;
   oldLabels := TStringList.Create;
   oldValues := TStringList.Create;
   try
      oldLabels.Assign(Settings.Rotator.PresetLabels);
      oldValues.Assign(Settings.Rotator.Presets);
      Settings.Rotator.PresetLabels.Text := 'Australia' + LineEnding + LineEnding +
         'Papua New Guinea and every one of the Solomon Islands' + LineEnding + 'W1 & W2';
      Settings.Rotator.Presets.Text := 'VK' + LineEnding + 'K4' + LineEnding +
         'P29' + LineEnding + '45';
      CreateTR4WRotatorWindow;
      try
         ShowOffScreen(TR4WRotatorForm);
      CheckButtons('as designed: ');
         TR4WRotatorForm.ClientWidth := (TR4WRotatorForm.ClientWidth * 3) div 2;
         TR4WRotatorForm.ClientHeight := (TR4WRotatorForm.ClientHeight * 3) div 2;
         Application.ProcessMessages;
      CheckButtons('larger: ');
      finally
         TR4WRotatorForm.Free;
      end;
   finally
      Settings.Rotator.PresetLabels.Assign(oldLabels);
      Settings.Rotator.Presets.Assign(oldValues);
      oldValues.Free;
      oldLabels.Free;
   end;
end;

procedure TRotatorPresetTests.RunAllTests;
begin
   Test_TheText;
   Test_TheLabelIsShortenedNotTheValue;
   Test_AnOlderFileHasNoLabels;
   Test_TheWindowGivesBackWhatWasTyped;
   Test_NothingTypedIsNoChange;
   Test_ALabelNeedsAValue;
   Test_TheKeysAndTheLayout;
   Test_TheButtonsOfTheRotatorWindow;
end;

end.
