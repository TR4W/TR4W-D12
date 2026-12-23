unit uTestUnsavedChanges;
{$I ..\..\src\tr4w.inc}

(*
  Unit tests for the one unsaved-changes question every editing dialog asks
  (uLCLFormHelpers.MayCloseWithChanges) and the control signature that answers
  "has anything changed?" (ControlValuesSignature). NY4I, 2026-12-04: a dialog
  must not lose changed work on Escape, Cancel or the X without asking, and
  must not ask when nothing changed.

  THE QUESTION IS ANSWERED BY A STUB FOR THE WHOLE TEST BINARY. This unit's
  initialization installs it, so a form a test closes can never open a real
  modal and hang the run; a test that cares sets the answer and reads the
  count.
*)

interface

uses
   uSearchBox,
   uTestSearchBox,        (* TypeInSearchBox *)
   SysUtils, Classes, Controls, StdCtrls, ExtCtrls, Grids, Forms,
   uTR4WTestFramework, uLCLFormHelpers;

type
   TUnsavedChangesTests = class(TTestCase)
   protected
      procedure Test_NothingChangedClosesWithoutAsking;
      procedure Test_KeepOpenRefusesTheClose;
      procedure Test_DiscardClosesAndDiscards;
      procedure Test_SaveClosesOnlyWhenTheSaveSucceeds;
      procedure Test_SignatureIsStableAndSeesEveryKindOfInput;
      procedure Test_ASearchIsNoChange;
      procedure Test_SignatureReadsAnOpenCellEditorOnce;
   public
      procedure RunAllTests; override;
   end;

var
   (* What the stub answers, and how many times it was asked. *)
   StubAnswer: TUnsavedChangesAnswer = ucaDiscard;
   StubAskCount: integer = 0;

implementation

type
   (* The save and discard a dialog would pass, counted. *)
   TProbe = class
      SaveResult: boolean;
      SaveCount: integer;
      DiscardCount: integer;
      function Save: boolean;
      procedure Discard;
   end;

function TProbe.Save: boolean;
begin
   Inc(SaveCount);
   Result := SaveResult;
end;

procedure TProbe.Discard;
begin
   Inc(DiscardCount);
end;

function StubQuestion(const aTitle: TCaption): TUnsavedChangesAnswer;
begin
   Inc(StubAskCount);
   Result := StubAnswer;
end;

procedure TUnsavedChangesTests.Test_NothingChangedClosesWithoutAsking;
var
   probe: TProbe;
begin
   probe := TProbe.Create;
   try
      StubAskCount := 0;
      StubAnswer := ucaKeepOpen;
      CheckTrue(MayCloseWithChanges(False, 'Dialog', probe.Save, probe.Discard),
                'an untouched dialog closes');
      CheckEquals(0, StubAskCount, 'an untouched dialog is not asked about');
      CheckEquals(0, probe.SaveCount, 'nothing is saved');
      CheckEquals(0, probe.DiscardCount, 'nothing is discarded');
   finally
      probe.Free;
   end;
end;

procedure TUnsavedChangesTests.Test_KeepOpenRefusesTheClose;
var
   probe: TProbe;
begin
   probe := TProbe.Create;
   try
      StubAskCount := 0;
      StubAnswer := ucaKeepOpen;
      CheckFalse(MayCloseWithChanges(True, 'Dialog', probe.Save, probe.Discard),
                 'Cancel in the question keeps the dialog open');
      CheckEquals(1, StubAskCount, 'asked once');
      CheckEquals(0, probe.SaveCount, 'Cancel saves nothing');
      CheckEquals(0, probe.DiscardCount, 'Cancel discards nothing');
   finally
      probe.Free;
   end;
end;

procedure TUnsavedChangesTests.Test_DiscardClosesAndDiscards;
var
   probe: TProbe;
begin
   probe := TProbe.Create;
   try
      StubAskCount := 0;
      StubAnswer := ucaDiscard;
      CheckTrue(MayCloseWithChanges(True, 'Dialog', probe.Save, probe.Discard),
                'No closes');
      CheckEquals(1, probe.DiscardCount, 'No discards');
      CheckEquals(0, probe.SaveCount, 'No saves nothing');
      (* A dialog with nothing to undo passes no discard. *)
      CheckTrue(MayCloseWithChanges(True, 'Dialog', probe.Save, nil),
                'No closes with no discard routine');
   finally
      probe.Free;
      StubAnswer := ucaDiscard;
   end;
end;

procedure TUnsavedChangesTests.Test_SaveClosesOnlyWhenTheSaveSucceeds;
var
   probe: TProbe;
begin
   probe := TProbe.Create;
   try
      StubAnswer := ucaSave;
      probe.SaveResult := True;
      CheckTrue(MayCloseWithChanges(True, 'Dialog', probe.Save, probe.Discard),
                'a save that succeeds closes');
      probe.SaveResult := False;
      CheckFalse(MayCloseWithChanges(True, 'Dialog', probe.Save, probe.Discard),
                 'a refused save keeps the dialog open with the work in it');
      CheckEquals(2, probe.SaveCount, 'Yes saves each time');
      CheckEquals(0, probe.DiscardCount, 'Yes never discards');
   finally
      probe.Free;
      StubAnswer := ucaDiscard;
   end;
end;

procedure TUnsavedChangesTests.Test_ASearchIsNoChange;
var
   form: TForm;
   box: TSearchBox;
   clean: AnsiString;
begin
   BeginTest('Test_ASearchIsNoChange');
   Application.Initialize;
   form := TForm.CreateNew(nil);
   try
      box := TSearchBox.Create(form);
      box.Parent := form;
      box.Items.Add('one');
      box.Items.Add('two');
      box.ItemIndex := 0;
      clean := ControlValuesSignature(form);
      TypeInSearchBox(box, 'tw');
      LeaveSearchBox(box);
      CheckTrue(clean = ControlValuesSignature(form), 'searched and left, nothing changed');
      box.ItemIndex := 1;
      CheckFalse(clean = ControlValuesSignature(form), 'a choice is seen');
   finally
      form.Free;
   end;
end;

procedure TUnsavedChangesTests.Test_SignatureIsStableAndSeesEveryKindOfInput;
var
   form: TForm;
   panel: TPanel;
   edit: TEdit;
   combo: TComboBox;
   check: TCheckBox;
   grid: TStringGrid;
   clean: AnsiString;
begin
   form := TForm.CreateNew(nil);
   try
      panel := TPanel.Create(form);
      panel.Parent := form;
      edit := TEdit.Create(form);
      edit.Parent := panel;            (* nested: the walk goes down *)
      edit.Text := 'NY4I';
      combo := TComboBox.Create(form);
      combo.Parent := form;
      combo.Items.Add('one');
      combo.Items.Add('two');
      combo.ItemIndex := 0;
      check := TCheckBox.Create(form);
      check.Parent := form;
      grid := TStringGrid.Create(form);
      grid.Parent := form;
      grid.ColCount := 2;
      grid.RowCount := 2;
      grid.Cells[1, 1] := '1800';

      clean := ControlValuesSignature(form);
      CheckTrue(clean = ControlValuesSignature(form), 'read twice, the same');

      edit.Text := 'K4';
      CheckFalse(clean = ControlValuesSignature(form), 'an edit is seen');
      edit.Text := 'NY4I';
      CheckTrue(clean = ControlValuesSignature(form), 'typed back, unchanged');

      combo.ItemIndex := 1;
      CheckFalse(clean = ControlValuesSignature(form), 'a drop-down is seen');
      combo.ItemIndex := 0;

      check.Checked := True;
      CheckFalse(clean = ControlValuesSignature(form), 'a check box is seen');
      check.Checked := False;

      grid.Cells[1, 1] := '1810';
      CheckFalse(clean = ControlValuesSignature(form), 'a grid cell is seen');
      grid.Cells[1, 1] := '1800';
      CheckTrue(clean = ControlValuesSignature(form), 'all put back, unchanged');

      CheckTrue(ControlValuesSignature(nil) = '', 'no root, no signature');
   finally
      form.Free;
   end;
end;

(* An open cell editor is the grid's CHILD. Read as its cell and not walked
  again, opening a cell without typing changes nothing. *)
procedure TUnsavedChangesTests.Test_SignatureReadsAnOpenCellEditorOnce;
var
   form: TForm;
   grid: TStringGrid;
   clean: AnsiString;
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   form := TForm.CreateNew(nil);
   try
      form.SetBounds(-10000, -10000, 320, 240);
      grid := TStringGrid.Create(form);
      grid.Parent := form;
      grid.Options := grid.Options + [goEditing];
      grid.ColCount := 2;
      grid.RowCount := 2;
      grid.Cells[1, 1] := '1800';
      clean := ControlValuesSignature(form);

      form.Show;
      Application.ProcessMessages;
      grid.Col := 1;
      grid.Row := 1;
      grid.EditorMode := True;
      CheckTrue(clean = ControlValuesSignature(form),
                'opening a cell is not a change');
      if grid.Editor is TCustomEdit then
         begin
         TCustomEdit(grid.Editor).Text := '1810';
         CheckFalse(clean = ControlValuesSignature(form),
                    'text typed in an open cell is a change before it is committed');
         end;
      grid.EditorMode := False;
      form.Hide;
   finally
      form.Free;
   end;
end;

procedure TUnsavedChangesTests.RunAllTests;
begin
   Test_NothingChangedClosesWithoutAsking;
   Test_KeepOpenRefusesTheClose;
   Test_DiscardClosesAndDiscards;
   Test_SaveClosesOnlyWhenTheSaveSucceeds;
   Test_SignatureIsStableAndSeesEveryKindOfInput;
   Test_ASearchIsNoChange;
   Test_SignatureReadsAnOpenCellEditorOnce;
end;

initialization
   (* NO REAL QUESTION IN THE TEST BINARY: see the unit header. *)
   UnsavedChangesQuestion := StubQuestion;

end.
