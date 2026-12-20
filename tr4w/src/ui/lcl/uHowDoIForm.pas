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
unit uHowDoIForm;
{$I ..\..\tr4w.inc}

(*
  HELP -> HOW DO I...? (issue 396, stage 4): type a question, read which key
  runs the command and where it is on the menu.

  THIS RENDERS uHowDoI AND NOTHING ELSE. The search, the rows and what they
  cover are that unit's, unit tested there; this puts the answer in a grid.

  THE GRID HOLDS THE ANSWER. Each keystroke in the box replaces the rows'
  Cells -- caption, key, menu path -- and the grid repaints itself. No
  owner-draw, no array beside it, no Invalidate.

  IT RUNS NOTHING. There is no double-click, no Enter action and no button for
  a row: the menu holds Clear Log, and an answer is not a button. A row says
  where the command is; the operator goes there.

  MODAL, on purpose. A modal form never reaches the main window's shortcuts
  (TApplication.IsShortcut) and uAppInputHooks stands down for one, so PgUp
  typed here moves the caret instead of changing the CW speed.

  The settings are searched in Preferences (uPrefsSearch); keys and menu
  commands are searched here. Neither box searches the other's rows.
*)

interface

uses
   Classes, Forms, Controls, StdCtrls, Grids,
   uHowDoI;

type
   TfrmHowDoI = class(TForm)
      lblQuestion: TLabel;
      edtQuestion: TEdit;
      grdResults: TStringGrid;
      lblStatus: TLabel;
      btnClose: TButton;
      procedure edtQuestionChange(Sender: TObject);
   private
      FIndex: THowDoIIndex;   (* not owned: the caller frees it *)
      procedure AssignCaptions;
      procedure ShowResults;
   public
      (* Captions, the grid's columns and the first (empty) answer, searching
        aIndex from now on. The index is the caller's and must outlive the
        form. Public for uTestHowDoI, which drives the streamed form. *)
      procedure Prepare(const aIndex: THowDoIIndex);
   end;

(* Open the window, modal, with every menu command indexed as it is now. *)
procedure ShowHowDoI;

implementation

{$R *.lfm}

uses
   SysUtils,            (* Trim *)
   uAppStrings,
   uPrefsSearch,       (* PrefsLocalRelatedGroups *)
   utils_text,         (* LclText -- a grid cell is UTF-8 *)
   uLCLFormHelpers;     (* OwnFormByMainWindow, FillGridFromColumn *)

const
   COL_COMMAND = 0;
   COL_KEY     = 1;
   COL_MENU    = 2;

   (* The menu column takes what the window's width leaves; this is its floor. *)
   MENU_COLUMN_MIN_96 = 120;

procedure ShowHowDoI;
var
   f: TfrmHowDoI;
   index: THowDoIIndex;
begin
   (* Built per opening, from the captions the menu carries NOW -- after a
     language change, too. Under two hundred rows. *)
   index := THowDoIIndex.CreateFromMenu;
   try
      f := TfrmHowDoI.Create(nil);
      try
         OwnFormByMainWindow(f);
         f.Prepare(index);
         f.ActiveControl := f.edtQuestion;
         f.ShowModal;
      finally
         f.Free;
      end;
   finally
      index.Free;
   end;
end;

procedure TfrmHowDoI.Prepare(const aIndex: THowDoIIndex);
begin
   FIndex := aIndex;
   AssignCaptions;
   FillGridFromColumn(grdResults, COL_MENU, Scale96ToForm(MENU_COLUMN_MIN_96));
   ShowResults;
end;

procedure TfrmHowDoI.AssignCaptions;
begin
   (* EVERY CAPTION IS ASSIGNED HERE; the .lfm says '(assigned at run time)'.
     The title is the menu row's own text. *)
   Caption                              := SMenuHowDoI;
   lblQuestion.Caption                  := SHowDoIQuestion;
   grdResults.Columns[COL_COMMAND].Title.Caption := SHowDoIColumnCommand;
   grdResults.Columns[COL_KEY].Title.Caption     := SHowDoIColumnKey;
   grdResults.Columns[COL_MENU].Title.Caption    := SHowDoIColumnMenu;
   btnClose.Caption                     := SHowDoIClose;
end;

procedure TfrmHowDoI.ShowResults;
var
   rows: THowDoIRowArray;
   i: integer;
begin
   if FIndex = nil then
      begin
      Exit;
      end;

   rows := FIndex.Search(string(edtQuestion.Text),
                         SPrefsSearchFillerWords, PrefsLocalRelatedGroups);

   grdResults.BeginUpdate;
   try
      grdResults.RowCount := grdResults.FixedRows + Length(rows);
      for i := 0 to High(rows) do
         begin
         grdResults.Cells[COL_COMMAND, grdResults.FixedRows + i] := LclText(rows[i].Caption);
         grdResults.Cells[COL_KEY, grdResults.FixedRows + i]     := LclText(rows[i].Keys);
         grdResults.Cells[COL_MENU, grdResults.FixedRows + i]    := LclText(rows[i].MenuPath);
         end;
   finally
      grdResults.EndUpdate;
   end;

   (* An empty box shows what the window is for; a question with no answer
     says what this window cannot see. *)
   if (Length(rows) = 0) and (Trim(edtQuestion.Text) <> '') then
      begin
      lblStatus.Caption := SHowDoINoMatch;
      end
   else
      begin
      lblStatus.Caption := SHowDoIHint;
      end;
end;

procedure TfrmHowDoI.edtQuestionChange(Sender: TObject);
begin
   ShowResults;
end;

end.
