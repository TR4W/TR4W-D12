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

(* VIEW / EDIT LOG -- the whole contest log, in a window.

  REPLACES A HAND-BUILT WIN32 DIALOG. uLogEdit created its list with
  CreateEditableLog -- a raw CreateWindowExW -- inside a CreateModalDialog
  template, and filled it by walking the whole log and calling
  tAddContestExchangeToLog once per QSO. On a contest-sized log that is
  thousands of LVM_INSERTITEM messages before the window appears.

  THE SAME GRID THE MAIN WINDOW USES. This form held its own virtual list, its
  own 512-row cache, its own column builder and its own colour rules, and the
  main window held a second copy of each. They had already drifted -- this one
  grew a working double-click while the main one still counted rows in a
  widget. One TLogGrid (uLogGrid) is both, so a fix to how the log looks or
  scrolls lands in both windows or in neither.

  THE ROW TEXT COMES FROM THE ONE PLACE THAT KNOWS IT. MainUnit.LogRowTextFor
  runs the same 360 lines tAddContestExchangeToLog always ran -- every
  condition, every special case -- and returns the columns as text instead of
  writing them into a control. There is no second formatter to drift. *)
unit uLogEditForm;

{$mode objfpc}{$H+}

interface

uses
   uQsoRecording,   (* TRecordingKind *)
   Classes, SysUtils, Forms, Controls, Graphics, LCLType,
   ExtCtrls, StdCtrls,   (* TPanel, TButton -- the Change Common Values row *)
   uLogGrid,
   VC, uLogSource, MainUnit, uAppLogger;

const
   (* The name this window's bounds are stored under, in the same layout store
     every other window uses. *)
   LAYOUT_NAME = 'ViewEditLog';

type
   TfrmLogEdit = class(TForm)
      (* "Change Common Values..." (NY4I, 2026-12-03): one value changed on
        the contacts already logged -- uCommonValuesForm. *)
      pnlButtons: TPanel;
      btnCommonValues: TButton;
      lblStatus: TLabel;   (* what came of Play recording *)
      procedure btnCommonValuesClick(Sender: TObject);
      procedure FormCreate(Sender: TObject);
      procedure FormShow(Sender: TObject);
      procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure FormKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
   private
      FGrid: TLogGrid;
      FOpen: boolean;

      (* Restored ONCE, before the first show -- see ShowLogEditForm. *)
      FBoundsRestored: boolean;

      procedure GridFetchRows(Sender: TObject; const aFirstIndex: Int64;
                              var aRows: array of TLogGridRow);
      procedure GridDblClick(Sender: TObject);
      procedure GridPlayRecording(Sender: TObject; const aKind: TRecordingKind);
      function  GridOffersOriginalRecording(Sender: TObject): boolean;
      procedure SayRecording(const aText: UnicodeString);
      procedure ReloadFromLog;
   end;

(* THE LIVE BOUNDS, WITHOUT WAITING FOR THE WINDOW TO CLOSE.

  Saving on close alone means an operator who moves the window and then quits
  with it open saves nothing. Riding SaveTR4WPOSFILE gives this window the
  5-second autosave and the save-at-exit backstop, the same route the
  panadapters and the Search window take.

  Does nothing when the window has never been opened, so a session that never
  used it does not write a row for it. *)
procedure SaveLogEditLayout;

(* Opens it modally over the main window. *)
procedure ShowLogEditForm;

implementation

{$R *.lfm}

uses
   uEditQSO,
   uPlayRecording,    (* PlayRecordingOfRecord *)
   uContestRegistry,  (* StoredQSOIsXQSO -- a row greys an X-QSO, Q98 S1 *)
   uLCLFormHelpers,   (* SaveFormBounds / TryRestoreFormBounds *)
   uAppStrings,       (* SLogEditCommonValuesButton *)
   uCommonValuesForm, (* ShowCommonValues *)
   uMainForm;   (* was TR4WMainForm, the owner -- ShowModalOverWin32Parent owns it now; drop after a build proves name resolution does not depend on it *)

var
   frmLogEdit: TfrmLogEdit = nil;

procedure ShowLogEditForm;
begin
   if frmLogEdit = nil then
      begin
      frmLogEdit := TfrmLogEdit.Create(Application);
      end;

   (* MODAL, SO OWNED BY THE MAIN WINDOW -- and ShowModalOverWin32Parent below
     does that, as it does for every modal (OwnFormByMainWindow). Unowned, a
     switch to another program and back left this window behind the main
     one, still modal and invisible (NY4I, 2026-09-03). The hand-written
     PopupParent that stood here duplicated the helper and is gone
     (issue #1, 2026-10-29). *)

   (* BOUNDS BEFORE THE WINDOW IS SHOWN, AND ONLY THE FIRST TIME.

     BEFORE, because the LCL applies the form's Position rule as it shows the
     window -- restoring any later is overwritten a moment afterwards and the
     window opens centred every time, which is exactly what the Search window
     did until 2026-09-04.

     ONLY THE FIRST TIME, because reopening must not drag the window back to
     where it was when TR4W started; the operator has moved it since and the
     close has already written that. *)
   if not frmLogEdit.FBoundsRestored then
      begin
      frmLogEdit.FBoundsRestored := True;
      TryRestoreFormBounds(frmLogEdit, LAYOUT_NAME);
      end;

   ShowModalOverWin32Parent(frmLogEdit);
end;

procedure SaveLogEditLayout;
begin
   if frmLogEdit = nil then
      begin
      Exit;
      end;

   SaveFormBounds(frmLogEdit, LAYOUT_NAME, WindowIsOpen(frmLogEdit));
end;

procedure TfrmLogEdit.btnCommonValuesClick(Sender: TObject);
begin
   (* The dialog says how many changed; the grid shows them. *)
   if ShowCommonValues > 0 then
      begin
      ReloadFromLog;
      end;
end;

procedure TfrmLogEdit.FormCreate(Sender: TObject);
begin
   FOpen := False;
   btnCommonValues.Caption := SLogEditCommonValuesButton;

   (* IN CODE RATHER THAN IN THE .lfm, because TLogGrid is not a registered
     design-time component and a .lfm naming a class the streaming loader
     cannot resolve fails at the FIRST bad property with the window half
     built. Everything else about this form is designed. *)
   FGrid := TLogGrid.Create(Self);
   FGrid.Parent     := Self;
   FGrid.Align      := alClient;
   (* @ ON BOTH: this unit is {$mode objfpc}, where a method reference needs
     the address operator. uMainForm is {$MODE Delphi} and assigns the same
     kind of handler without one -- the two forms are not inconsistent, their
     compiler modes are. *)
   (* FITTED AND STRETCHED, not the declared widths. This is a window the
     operator resizes, and declared widths leave a band of empty grid down the
     right-hand side of a wide one. The MAIN window log keeps the declared
     widths -- its layout is what an operator has been reading for years. *)
   FGrid.Sizing := lgsFitAndFill;
   FGrid.OnFetchRows := @GridFetchRows;
   FGrid.OnDblClick := @GridDblClick;
   FGrid.OnPlayRecording := @GridPlayRecording;
   FGrid.OnOffersOriginalRecording := @GridOffersOriginalRecording;
   (* Its column widths are kept per user under the window's own name, in the
     'columns' section rather than 'windows' (issue 234). *)
   FGrid.LayoutName := LAYOUT_NAME;
   FGrid.BuildColumns;
end;

(* HELD OPEN FOR THE LIFE OF THE WINDOW. The grid asks per painted row, so
  opening and closing the source per row would reopen the database thousands of
  times while the operator scrolls. *)
procedure TfrmLogEdit.FormShow(Sender: TObject);
begin
   FOpen := LogSourceOpen;
   ReloadFromLog;
   lblStatus.Caption := '';

   (* WHERE IT OPENED. A restored position can only be checked against the
     stored one if the window says where it ended up -- without this, "the
     position did not save" and "the position did not restore" look identical
     and have different causes. *)
   if logger <> nil then
      begin
      logger.Info('[LogEdit] window opened at (%d,%d) %dx%d',
                  [Left, Top, Width, Height]);
      end;
end;

procedure TfrmLogEdit.ReloadFromLog;
begin
   FGrid.Reload;
   if FOpen then
      begin
      FGrid.RecordCount := LogSourceRecordCount;
      end
   else
      begin
      FGrid.RecordCount := 0;
      end;
end;

procedure TfrmLogEdit.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   if FOpen then
      begin
      LogSourceClose;
      FOpen := False;
      end;

   (* Where it was, so it comes back there -- and any column dragged in it. *)
   SaveFormBounds(Self, LAYOUT_NAME, True);
   FlushColumnWidths;

   CloseAction := caHide;
end;

(* ESCAPE CLOSES IT.

  A Win32 DialogBox did this for free and a TForm does not -- Lint-FormDefaults
  exists because that difference is invisible until an operator is stuck in a
  window with no keyboard way out. There is no Cancel button to carry it, so
  the form takes the key itself through KeyPreview. *)
procedure TfrmLogEdit.FormKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if (Key = VK_ESCAPE) and (Shift = []) then
      begin
      Key := 0;
      Close;
      end;
end;

(* ONE ROW, ON DEMAND.

  LogSourceReadAtIndex is documented as independent of any sequential read in
  progress, which is what makes it safe to call from a paint.

  X-QSO AND DELETED ROWS ARE VISIBLY DIFFERENT, and the grid draws that
  difference from these two flags. The main window used to do it through
  NM_CUSTOMDRAW, reading a flag smuggled into the row's per-item lParam by
  SetRowXQSOFlag, and neither this window nor Log Search had that arm -- so an
  X-QSO looked identical to a claimed QSO in both, which is the defect NY4I hit
  on 2026-09-02. A row that knows its own record needs no smuggling. *)
procedure TfrmLogEdit.GridFetchRows(Sender: TObject;
                                    const aFirstIndex: Int64;
                                    var aRows: array of TLogGridRow);
var
   qsos: array of ContestExchange;
   got:  integer;
   i:    integer;
begin
   (* THE SAME SELF-HEALING CHECK THE MAIN LOG MAKES: FOpen records that THIS
     FORM opened the source, which is not the same fact as the source being
     open. The QSO editor this window launches closes it. *)
   if not LogSourceIsOpen then
      begin
      if not LogSourceOpen then
         begin
         Exit;
         end;
      end;

   SetLength(qsos, Length(aRows));
   got := LogSourceReadRange(aFirstIndex, qsos);

   for i := 0 to got - 1 do
      begin
      LogRowTextFor(qsos[i], aRows[Low(aRows) + i].Text);
      aRows[Low(aRows) + i].Deleted := qsos[i].ceQSO_Deleted;
      aRows[Low(aRows) + i].XQSO    := StoredQSOIsXQSO(qsos[i]);
      aRows[Low(aRows) + i].IsNote  := qsos[i].ceRecordKind = rkNote;
      aRows[Low(aRows) + i].Valid   := True;
      end;
end;

procedure TfrmLogEdit.GridPlayRecording(Sender: TObject; const aKind: TRecordingKind);
begin
   PlayRecordingOfRecord(FGrid.SelectedRecord, aKind, @SayRecording);
end;

function TfrmLogEdit.GridOffersOriginalRecording(Sender: TObject): boolean;
begin
   Result := OffersOriginalRecording(FGrid.SelectedRecord);
end;

procedure TfrmLogEdit.SayRecording(const aText: UnicodeString);
begin
   lblStatus.Caption := UTF8Encode(aText);
end;

procedure TfrmLogEdit.GridDblClick(Sender: TObject);
var
   rec: Int64;
begin
   rec := FGrid.SelectedRecord;
   if (rec < 0) or (not FOpen) then
      begin
      Exit;
      end;

   (* THE GRID ANSWERS IN RECORDS, NOT ROWS. This window lists the whole log in
     order, so the two happen to coincide here -- but they did not in the main
     window, and asking the control for a row index is what produced the
     row/record mismatch NY4I hit. There is one definition of that mapping now
     and it is TLogGrid.SelectedRecord. *)
   IndexOfItemInLogForEdit := rec;

   (* The editor reads and writes the log itself, so the source is closed
     around it rather than left open under a window that is about to change
     the record underneath us. *)
   LogSourceClose;
   FOpen := False;
   try
      OpenEditQSOWindow;
   finally
      FOpen := LogSourceOpen;
      ReloadFromLog;
   end;
end;

end.
