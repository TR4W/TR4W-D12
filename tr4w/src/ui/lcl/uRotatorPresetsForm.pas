unit uRotatorPresetsForm;

{$I ..\..\tr4w.inc}

(* EDIT PRESETS of the rotator window: a label and a value for each of the eight
  presets (issue 462).

  IT SAVES NOTHING. OK hands both lists back to the rotator window.

  A LABEL WITHOUT A VALUE IS REFUSED. Its button could turn nothing, and a value
  the operator forgot would show only as a gray button later.

  The rows are one panel with ChildSizing and the window takes its size from it,
  so a longer caption or a larger font needs no arithmetic here. Main thread.
  Modal. *)

interface

uses
   Classes, Forms, Controls, StdCtrls, ExtCtrls,
   uRotatorPreset;   (* ROTATOR_PRESET_COUNT *)

type
   TfrmRotatorPresets = class(TForm)
      pnlRows: TPanel;
      lblNumberColumn: TLabel;
      lblLabelColumn: TLabel;
      lblValueColumn: TLabel;
      lblPreset1: TLabel;
      edtLabel1: TEdit;
      edtValue1: TEdit;
      lblPreset2: TLabel;
      edtLabel2: TEdit;
      edtValue2: TEdit;
      lblPreset3: TLabel;
      edtLabel3: TEdit;
      edtValue3: TEdit;
      lblPreset4: TLabel;
      edtLabel4: TEdit;
      edtValue4: TEdit;
      lblPreset5: TLabel;
      edtLabel5: TEdit;
      edtValue5: TEdit;
      lblPreset6: TLabel;
      edtLabel6: TEdit;
      edtValue6: TEdit;
      lblPreset7: TLabel;
      edtLabel7: TEdit;
      edtValue7: TEdit;
      lblPreset8: TLabel;
      edtLabel8: TEdit;
      edtValue8: TEdit;
      pnlButtons: TPanel;
      btnOK: TButton;
      btnCancel: TButton;
      procedure FormCreate(Sender: TObject);
      procedure FormCloseQuery(Sender: TObject; var CanClose: boolean);
      procedure btnOKClick(Sender: TObject);
   private
      FLabels: array[1..ROTATOR_PRESET_COUNT] of TEdit;
      FValues: array[1..ROTATOR_PRESET_COUNT] of TEdit;
      (* The boxes as they were filled, to know whether anything was typed. *)
      FShown: AnsiString;
      function SaveForClose: boolean;
   public
      procedure LoadPresets(const aLabels, aValues: TStrings);
      (* Writes every slot of both lists. False where nothing differs. *)
      function StorePresets(const aLabels, aValues: TStrings): boolean;
      (* The first thing that is wrong and the box to correct, or ''. *)
      function FirstProblem(out aBox: TEdit): string;

      function LabelBox(aSlot: integer): TEdit;
      function ValueBox(aSlot: integer): TEdit;
   end;

(* Opens the window over the two lists and waits. True: both were rewritten and
  something in them changed. *)
function EditRotatorPresets(const aLabels, aValues: TStrings): boolean;

implementation

{$R *.lfm}

uses
   SysUtils, Dialogs,
   uAppStrings,
   uLCLFormHelpers,    (* ShowModalOverWin32Parent, MayCloseWithChanges *)
   uRotatorControl,    (* ResolveRotatorHeading *)
   uSettingsModel,     (* Settings.My.ResolvedGrid *)
   utils_text;         (* LclText, UnicodeFormat *)

function EditRotatorPresets(const aLabels, aValues: TStrings): boolean;
var
   f: TfrmRotatorPresets;
begin
   f := TfrmRotatorPresets.Create(nil);
   try
      f.LoadPresets(aLabels, aValues);
      Result := (ShowModalOverWin32Parent(f) = mrOk) and f.StorePresets(aLabels, aValues);
   finally
      f.Free;
   end;
end;

procedure TfrmRotatorPresets.FormCreate(Sender: TObject);
var
   rows: array[1..ROTATOR_PRESET_COUNT] of TLabel;
   i: integer;
begin
   rows[1] := lblPreset1;
   FLabels[1] := edtLabel1;
   FValues[1] := edtValue1;
   rows[2] := lblPreset2;
   FLabels[2] := edtLabel2;
   FValues[2] := edtValue2;
   rows[3] := lblPreset3;
   FLabels[3] := edtLabel3;
   FValues[3] := edtValue3;
   rows[4] := lblPreset4;
   FLabels[4] := edtLabel4;
   FValues[4] := edtValue4;
   rows[5] := lblPreset5;
   FLabels[5] := edtLabel5;
   FValues[5] := edtValue5;
   rows[6] := lblPreset6;
   FLabels[6] := edtLabel6;
   FValues[6] := edtValue6;
   rows[7] := lblPreset7;
   FLabels[7] := edtLabel7;
   FValues[7] := edtValue7;
   rows[8] := lblPreset8;
   FLabels[8] := edtLabel8;
   FValues[8] := edtValue8;

   Caption := SRotatorPresetsTitle;
   lblLabelColumn.Caption := SRotatorPresetLabelColumn;
   lblValueColumn.Caption := SContestValuesColValue;
   btnOK.Caption := SContestValuesOK;
   btnCancel.Caption := SContestValuesCancel;
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      rows[i].Caption := Format(SRotatorPreset, [i]);
      FLabels[i].AccessibleName := rows[i].Caption + ' ' + lblLabelColumn.Caption;
      FValues[i].AccessibleName := rows[i].Caption + ' ' + lblValueColumn.Caption;
      end;
   PutDefaultButtonLast(btnOK, btnCancel);
   FShown := ControlValuesSignature(Self);
end;

function TfrmRotatorPresets.LabelBox(aSlot: integer): TEdit;
begin
   Result := FLabels[aSlot];
end;

function TfrmRotatorPresets.ValueBox(aSlot: integer): TEdit;
begin
   Result := FValues[aSlot];
end;

procedure TfrmRotatorPresets.LoadPresets(const aLabels, aValues: TStrings);
var
   i: integer;
begin
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      FLabels[i].Text := LclText(PresetSlot(aLabels, i));
      FValues[i].Text := LclText(PresetSlot(aValues, i));
      end;
   FShown := ControlValuesSignature(Self);
end;

function TfrmRotatorPresets.StorePresets(const aLabels, aValues: TStrings): boolean;
var
   labels, values: array[1..ROTATOR_PRESET_COUNT] of string;
   i: integer;
begin
   Result := False;
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      labels[i] := Trim(UTF8Decode(FLabels[i].Text));
      values[i] := UpperCase(Trim(UTF8Decode(FValues[i].Text)));
      if (labels[i] <> PresetSlot(aLabels, i)) or (values[i] <> PresetSlot(aValues, i)) then
         begin
         Result := True;
         end;
      end;
   if not Result then
      begin
      Exit;
      end;

   aLabels.Clear;
   aValues.Clear;
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      aLabels.Add(LclText(labels[i]));
      aValues.Add(LclText(values[i]));
      end;
end;

function TfrmRotatorPresets.FirstProblem(out aBox: TEdit): string;
var
   i, heading: integer;
   value: string;
begin
   Result := '';
   aBox := nil;
   for i := 1 to ROTATOR_PRESET_COUNT do
      begin
      value := Trim(UTF8Decode(FValues[i].Text));
      if value = '' then
         begin
         if Trim(UTF8Decode(FLabels[i].Text)) <> '' then
            begin
            Result := UnicodeFormat(SRotatorLabelNeedsValue, [i]);
            end;
         end
      else if ResolveRotatorHeading(value, Settings.My.ResolvedGrid, heading) = rdsInvalid then
         begin
         Result := UnicodeFormat(SRotatorInvalidPreset, [i]);
         end;
      if Result <> '' then
         begin
         aBox := FValues[i];
         Exit;
         end;
      end;
end;

procedure TfrmRotatorPresets.btnOKClick(Sender: TObject);
var
   problem: string;
   box: TEdit;
begin
   problem := FirstProblem(box);
   if problem <> '' then
      begin
      MessageDlg(LclText(problem), mtWarning, [mbOK], 0);
      ActiveControl := box;
      Exit;
      end;
   ModalResult := mrOk;
end;

function TfrmRotatorPresets.SaveForClose: boolean;
begin
   ModalResult := mrNone;
   btnOKClick(nil);
   Result := ModalResult = mrOk;
end;

(* Escape, Cancel and the X ask when something was typed, as every window does
  (NY4I, 2026-12-04). *)
procedure TfrmRotatorPresets.FormCloseQuery(Sender: TObject; var CanClose: boolean);
begin
   CanClose := (ModalResult = mrOk) or
               MayCloseWithChanges(ControlValuesSignature(Self) <> FShown, Caption,
                                   SaveForClose, nil);
end;

end.
