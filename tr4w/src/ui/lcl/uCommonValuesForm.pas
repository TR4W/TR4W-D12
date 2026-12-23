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
unit uCommonValuesForm;
{$I ..\..\tr4w.inc}

(*
  VIEW / EDIT LOG > CHANGE COMMON VALUES (NY4I, 2026-12-03: "a button that
  reads change Common Values and then ask which one such as operator").

  ONE VALUE ON CONTACTS ALREADY LOGGED: which value (Operator first, the
  station values the bulk engine may correct next), what the logged contacts
  hold now, which contacts to change (those holding one old value; "every
  contact" for a station value, never for Operator), and the new value (a
  drop-down where the choices are known). It does NOT change what the next
  contact sends; the dialog says so in one line.

  NO RULE LIVES HERE. The choices, the refusals and the filter are
  uContestValues' (unit tested); the plan, the confirmation (count and
  backup, Cancel the default), the backup, the transaction and the announce
  are uContestValuesForm.RunLoggedValueCorrections, the same routine the
  contest values window's correction step runs. Modal. Every caption is
  assigned here; the .lfm says '(assigned at run time)'.
*)

interface

uses
   Classes, SysUtils, Forms, Controls, StdCtrls, Graphics,
   uSearchBox,
   uStationFactRecord,  (* TLoggedValueKey *)
   uLogRepository;      (* TLoggedValueTally *)

type
   TfrmCommonValues = class(TForm)
      lblWhich: TLabel;
      cboWhich: TSearchBox;
      lblLogged: TLabel;
      lblLoggedValues: TLabel;
      lblHolding: TLabel;
      cboHolding: TSearchBox;
      lblNew: TLabel;
      cboNew: TSearchBox;
      lblProblem: TLabel;
      lblNote: TLabel;
      btnChange: TButton;
      btnCancel: TButton;
      procedure FormDestroy(Sender: TObject);
      procedure cboWhichChange(Sender: TObject);
      procedure btnChangeClick(Sender: TObject);
   private
      (* The value each cboWhich row names, in its order -- the typed field
         this view owns beside the combo's text. *)
      FKeys: array of TLoggedValueKey;
      (* What the logged contacts hold for the chosen value; owned. *)
      FTally: TLoggedValueTally;
      FChanged: integer;
      procedure FillWhich;
      function ChosenKey: TLoggedValueKey;
   public
      procedure Prepare;
      property Changed: integer read FChanged;
   end;

(* Open the dialog, modal. Refused with a message while the log is read-only
  or unusable. Answers how many logged contacts were changed (0 when none).
  Main thread. *)
function ShowCommonValues: integer;

implementation

{$R *.lfm}

uses
   Dialogs,
   uDrawnColors,        (* RoleColor -- light or dark, issue 408 *)
   utils_text,          (* LclText, UnicodeFormat, CharBufferText *)
   uAppStrings,
   uSettingsModel,      (* Settings, TStationFact *)
   uContestRegistry,    (* ContestIdentity *)
   uContestValues,      (* the rules *)
   uContestValuesForm,  (* RunLoggedValueCorrections -- the shared run *)
   uLogStore,           (* LogStoreTallyLoggedValues, the log's state *)
   uLCLFormHelpers,     (* OwnFormByMainWindow *)
   VC,                  (* CurrentOperator *)
   PostUnit;            (* Contest *)

function ShowCommonValues: integer;
var
   f: TfrmCommonValues;
begin
   Result := 0;
   if LogStoreIsReadOnly then
      begin
      ShowMessage(LclText(SStationCorrectionReadOnly));
      Exit;
      end;
   if not LogStoreIsUsable then
      begin
      ShowMessage(LclText(SStationCorrectionFailed));
      Exit;
      end;
   f := TfrmCommonValues.Create(nil);
   try
      OwnFormByMainWindow(f);
      f.Prepare;
      f.ShowModal;
      Result := f.Changed;
   finally
      f.Free;
   end;
end;

procedure TfrmCommonValues.FormDestroy(Sender: TObject);
begin
   FTally.Free;
   FTally := nil;
end;

procedure TfrmCommonValues.Prepare;
begin
   Caption := SCommonValuesTitle;
   lblWhich.Caption := SCommonValuesWhich;
   lblLogged.Caption := SCommonValuesLogged;
   lblHolding.Caption := SCommonValuesHolding;
   lblNew.Caption := SCommonValuesNew;
   btnChange.Caption := SCommonValuesChange;
   btnCancel.Caption := SContestValuesCancel;
   FillWhich;
   cboWhichChange(nil);
   ActiveControl := cboWhich;
end;

procedure TfrmCommonValues.FillWhich;
var
   fact: TStationFact;
   key: TLoggedValueKey;
begin
   (* Operator first: it is the common case (NY4I). Then every station value
      the bulk engine may correct (RowIsCorrectable). *)
   cboWhich.Items.Clear;
   SetLength(FKeys, 0);
   key.IsOperator := True;
   key.Fact := Low(TStationFact);
   SetLength(FKeys, 1);
   FKeys[0] := key;
   cboWhich.Items.Add(LclText(SContestValuesOperator));
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      key.IsOperator := False;
      key.Fact := fact;
      if RowIsCorrectable(key) then
         begin
         SetLength(FKeys, Length(FKeys) + 1);
         FKeys[High(FKeys)] := key;
         cboWhich.Items.Add(LclText(StationFactCaption(fact)));
         end;
      end;
   cboWhich.ItemIndex := 0;
end;

function TfrmCommonValues.ChosenKey: TLoggedValueKey;
var
   i: integer;
begin
   i := cboWhich.ItemIndex;
   if (i < 0) or (i > High(FKeys)) then
      begin
      i := 0;
      end;
   Result := FKeys[i];
end;

procedure TfrmCommonValues.cboWhichChange(Sender: TObject);
var
   key: TLoggedValueKey;
   sentNow: string;
   index: integer;
begin
   key := ChosenKey;
   FTally.Free;
   FTally := LogStoreTallyLoggedValues(key);
   lblLoggedValues.Caption := LclText(LoggedValuesText(FTally));

   (* The contacts to change: by default those holding what is sent now
      (ruling Q7), never every contact for Operator (Q8). *)
   LoggedValueFilterChoices(key, FTally, cboHolding.Items);
   if key.IsOperator then
      begin
      sentNow := CharBufferText(CurrentOperator);
      end
   else
      begin
      sentNow := Settings.My.Resolved(key.Fact);
      end;
   index := DefaultOldFilterIndex(FTally, key, sentNow);
   if (index >= 0) and (not key.IsOperator) then
      begin
      index := index + 1;
      end;
   cboHolding.ItemIndex := index;

   cboNew.Text := '';
   if key.IsOperator then
      begin
      cboNew.Items.Clear;
      lblNote.Caption := LclText(SCommonValuesOperatorNote);
      end
   else
      begin
      StationFactChoices(key.Fact, cboNew.Items);
      lblNote.Caption := LclText(SCommonValuesNote);
      end;
   lblProblem.Font.Color := RoleColor(crErrorText);
   lblProblem.Caption := '';
end;

procedure TfrmCommonValues.btnChangeClick(Sender: TObject);
var
   key: TLoggedValueKey;
   items: TLoggedValueCorrections;
   newText, problem: string;
   changed: integer;
begin
   key := ChosenKey;
   SetLength(items, 1);
   items[0].Value := key;
   items[0].FromIndex := 0;
   if not LoggedValueFilterOf(key, FTally, UTF8Decode(cboHolding.Text),
                              items[0].OldFilterOn, items[0].OldText) then
      begin
      lblProblem.Caption := LclText(UnicodeFormat(SContestValuesProblem,
                                    [SCommonValuesHolding, SContestValuesColOnlyHolding]));
      Exit;
      end;

   newText := Trim(UTF8Decode(cboNew.Text));
   if newText = '' then
      begin
      problem := SStationCorrectionEmptyValue;
      end
   else if key.IsOperator then
      begin
      newText := UpperCase(newText);
      problem := OperatorCallProblem(newText);
      end
   else
      begin
      problem := StationFactBulkProblem(key.Fact, newText);
      if problem = '' then
         begin
         problem := ContestValueProblem(ContestIdentity(Contest), key.Fact, newText);
         end;
      end;
   if problem <> '' then
      begin
      lblProblem.Caption := LclText(problem);
      Exit;
      end;
   lblProblem.Caption := '';
   items[0].NewText := UTF8Encode(newText);

   (* The plan, the confirmation (count, backup first, Cancel the default),
      the change and the announce: one routine, shared. *)
   if RunLoggedValueCorrections(items, changed) then
      begin
      FChanged := changed;
      ModalResult := mrOk;
      end;
end;

end.
