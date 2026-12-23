{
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
 Public License along with TR4W in GPL_License.TXT.
 If not, ref: http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uImportMessagesForm;
{$I ..\..\tr4w.inc}

(* THE IMPORT PREVIEW (issue #429, NY4I 2026-12-07): what an old .cfg would
  import, and the operator's choice of it.

  One grid row per item of a uMessageImport plan -- a memory, an other
  message, or a message line that cannot be taken -- with a check box. What
  the file would store sits beside what is STORED NOW, and the Status column
  says new / replaces / same, or why a line cannot be imported. Every item
  that can be imported starts ticked; one that cannot is unticked, greyed and
  stays so. Nothing is written here: the form only sets each item's
  Selected, and the caller applies after Import selected.

  CANCEL IS THE DEFAULT AND HAS THE FOCUS (Default, Cancel, ActiveControl):
  a stray Enter or Esc cancels. Import selected is disabled while nothing is
  ticked.

  THE ROW'S ITEM IS A TYPED FIELD THE FORM OWNS (FRows), not Objects[]; the
  plan owns the items. Captions come from uAppStrings in HandleShow; the
  .lfm holds placeholders. *)

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Grids, Graphics,
  uMessageImport;

type
  TfrmImportMessages = class(TForm)
    lblIntro: TLabel;
    grdItems: TStringGrid;
    lblCount: TLabel;
    btnSelectAll: TButton;
    btnSelectNone: TButton;
    btnImport: TButton;
    btnCancel: TButton;
    procedure HandleShow(Sender: TObject);
    procedure grdItemsCheckboxToggled(Sender: TObject; aCol, aRow: integer;
                                      aState: TCheckboxState);
    procedure grdItemsPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                    aState: TGridDrawState);
    procedure btnSelectAllClick(Sender: TObject);
    procedure btnSelectNoneClick(Sender: TObject);
  private
    FPlan: TMessageImportPlan;
    FFileName: string;
    (* FRows[r - 1] is grid row r's item. *)
    FRows: array of TImportItem;
    procedure FillGrid;
    procedure ShowSelection;
    function RowItem(aRow: integer): TImportItem;
  end;

(* SHOW THE PREVIEW of aPlan, read from aFileName: True when the operator
  pressed Import selected with at least one item ticked. Each item's
  Selected says what was ticked. Writes nothing. *)
function ShowImportMessagesPreview(aPlan: TMessageImportPlan;
                                   const aFileName: string): boolean;

implementation

{$R *.lfm}

uses
  uDrawingDark,      (* QuietText *)
  uLCLFormHelpers,   (* ShowModalOverWin32Parent *)
  uAppStrings,       (* SImport* *)
  utils_text,        (* LclText *)
  MainUnit,          (* logger *)
  Log4D;

const
  COL_IMPORT     = 0;
  COL_STATUS     = 1;
  COL_GROUP      = 2;
  COL_KEY        = 3;
  COL_NEWTEXT    = 4;
  COL_NEWCAPTION = 5;
  COL_CURRENT    = 6;
  CHECKED   = '1';
  UNCHECKED = '0';

procedure TfrmImportMessages.HandleShow(Sender: TObject);
begin
   Caption := LclText(UnicodeFormat(SImportPreviewTitle, [ExtractFileName(FFileName)]));
   (* A .cfg "defines" messages, a prior log "holds" them (issue #461). *)
   lblIntro.Caption := LclText(ImportPreviewIntroText(FPlan.Source));
   grdItems.Columns[COL_IMPORT].Title.Caption := LclText(SImportColImport);
   grdItems.Columns[COL_STATUS].Title.Caption := LclText(SImportColStatus);
   grdItems.Columns[COL_GROUP].Title.Caption := LclText(SImportColGroup);
   grdItems.Columns[COL_KEY].Title.Caption := LclText(SImportColKey);
   grdItems.Columns[COL_NEWTEXT].Title.Caption := LclText(SImportColNewText);
   grdItems.Columns[COL_NEWCAPTION].Title.Caption := LclText(SImportColNewCaption);
   grdItems.Columns[COL_CURRENT].Title.Caption := LclText(SImportColCurrent);
   btnSelectAll.Caption := LclText(SImportSelectAll);
   btnSelectNone.Caption := LclText(SImportSelectNone);
   btnImport.Caption := LclText(SImportSelected);
   btnCancel.Caption := LclText(SImportCancel);
   FillGrid;
   ShowSelection;
   (* CANCEL HAS THE FOCUS, so Enter cancels as well as Esc. *)
   ActiveControl := btnCancel;
end;

procedure TfrmImportMessages.FillGrid;
var
   i: integer;
   item: TImportItem;
begin
   SetLength(FRows, FPlan.ItemCount);
   grdItems.RowCount := grdItems.FixedRows + FPlan.ItemCount;
   for i := 0 to FPlan.ItemCount - 1 do
      begin
      item := FPlan.Item(i);
      FRows[i] := item;
      if item.CanImport and item.Selected then
         begin
         grdItems.Cells[COL_IMPORT, i + 1] := CHECKED;
         end
      else
         begin
         grdItems.Cells[COL_IMPORT, i + 1] := UNCHECKED;
         end;
      grdItems.Cells[COL_STATUS, i + 1] := LclText(ImportItemStatusText(item));
      grdItems.Cells[COL_GROUP, i + 1] := LclText(ImportItemGroupText(item));
      grdItems.Cells[COL_KEY, i + 1] := LclText(ImportItemKeyText(item));
      (* Already ASCII or UTF-8 bytes: the escaped spelling, or a setting's
        text in UTF-8. *)
      grdItems.Cells[COL_NEWTEXT, i + 1] := ImportItemNewText(item);
      grdItems.Cells[COL_NEWCAPTION, i + 1] := ImportItemNewCaption(item);
      grdItems.Cells[COL_CURRENT, i + 1] := ImportItemCurrentText(item);
      end;
end;

function TfrmImportMessages.RowItem(aRow: integer): TImportItem;
begin
   Result := nil;
   if (aRow >= grdItems.FixedRows) and (aRow - grdItems.FixedRows < Length(FRows)) then
      begin
      Result := FRows[aRow - grdItems.FixedRows];
      end;
end;

procedure TfrmImportMessages.ShowSelection;
begin
   lblCount.Caption := LclText(UnicodeFormat(SImportSelectionCount,
                                             [FPlan.SelectedCount, FPlan.MessageCount]));
   btnImport.Enabled := FPlan.SelectedCount > 0;
end;

procedure TfrmImportMessages.grdItemsCheckboxToggled(Sender: TObject; aCol, aRow: integer;
                                                     aState: TCheckboxState);
var
   item: TImportItem;
begin
   item := RowItem(aRow);
   if (aCol <> COL_IMPORT) or (item = nil) then
      begin
      Exit;
      end;
   if not item.CanImport then
      begin
      (* A line that cannot be imported stays unticked. *)
      grdItems.Cells[COL_IMPORT, aRow] := UNCHECKED;
      item.Selected := False;
      end
   else
      begin
      item.Selected := aState = cbChecked;
      end;
   ShowSelection;
end;

procedure TfrmImportMessages.grdItemsPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                                   aState: TGridDrawState);
var
   item: TImportItem;
begin
   item := RowItem(aRow);
   if (item <> nil) and (not item.CanImport) then
      begin
      grdItems.Canvas.Font.Color := QuietText;
      end;
end;

procedure TfrmImportMessages.btnSelectAllClick(Sender: TObject);
var
   r: integer;
   item: TImportItem;
begin
   FPlan.SelectAll(True);
   for r := grdItems.FixedRows to grdItems.RowCount - 1 do
      begin
      item := RowItem(r);
      if (item <> nil) and item.Selected then
         begin
         grdItems.Cells[COL_IMPORT, r] := CHECKED;
         end;
      end;
   ShowSelection;
end;

procedure TfrmImportMessages.btnSelectNoneClick(Sender: TObject);
var
   r: integer;
begin
   FPlan.SelectAll(False);
   for r := grdItems.FixedRows to grdItems.RowCount - 1 do
      begin
      grdItems.Cells[COL_IMPORT, r] := UNCHECKED;
      end;
   ShowSelection;
end;

function ShowImportMessagesPreview(aPlan: TMessageImportPlan;
                                   const aFileName: string): boolean;
var
   form: TfrmImportMessages;
begin
   Result := False;
   form := TfrmImportMessages.Create(Application);
   try
      form.FPlan := aPlan;
      form.FFileName := aFileName;
      Result := (ShowModalOverWin32Parent(form) = mrOK) and
                (aPlan.SelectedCount > 0);
   finally
      form.Free;
   end;
end;

end.
