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

(* A DROP-DOWN THAT CAN BE SEARCHED -- issues 519 and 516.

  TSearchPopup IS THE LIST under a box: about eight rows, a vertical scroll bar
  only, a long row shortened and shown whole in its hint. New Contest's park
  box uses it by itself (uParkListFrame).

  TSearchBox IS THE DROP-DOWN: a box, an arrow button and that list. FreeText
  False: the value is one of the list's, typing only narrows it, and leaving
  without a choice puts the old value back. FreeText True: any text is a value
  and the list only offers.

  WHY NOT A TCOMBOBOX that is filtered as one types: each widget set opens,
  closes and completes its own drop-down in its own way (Windows writes the
  nearest item over the typed text when an open list is closed), so the caret
  and the text could not be promised on any of them. Everything here is the
  LCL's own: GroupedEdit's box and button, and a grid drawn by the LCL.

  THE LIST IS A CHILD OF THE FORM, not a window: nothing is activated, no
  focus moves, and it is the pattern of Preferences' search results. It is
  therefore as tall as the form allows, and opens upwards where that has more
  room. FOCUS NEVER LEAVES THE BOX; the keys move the highlighted row.

  A LEAF but for uSearchMatch and uAppStrings: build/lintlfm and build/lfmload
  link it to resolve TSearchBox. *)
unit uSearchBox;

{$MODE Delphi}
{$MODESWITCH UnicodeStrings}

interface

uses
   Classes, Types, Controls, StdCtrls, ExtCtrls, Grids, EditBtn, Forms,
   uSearchMatch;   (* TSearchRows, MatchingRows *)

type
   TSearchPopupChoose = procedure(aSender: TObject; aRow: integer) of object;

   TSearchPopup = class(TComponent)
   private
      FBox: TWinControl;
      FPanel: TPanel;
      FGrid: TStringGrid;
      FNote: TLabel;
      FRow: integer;
      FMayHaveNone: boolean;
      FOnChoose: TSearchPopupChoose;
      FOnLeave: TNotifyEvent;
      procedure Build;
      procedure Place;
      procedure SetRow(aRow: integer);
      procedure SetNote(const aNote: TCaption);
      function  VisibleRows: integer;
      procedure ChooseLater(aData: PtrInt);
      procedure GridMouseUp(Sender: TObject; Button: TMouseButton;
                            Shift: TShiftState; X, Y: Integer);
      procedure GridPrepareCanvas(Sender: TObject; aCol, aRow: Integer;
                                  aState: TGridDrawState);
      procedure GridExit(Sender: TObject);
   public
      (* Under aBox, which owns it and keeps the focus. *)
      constructor CreateFor(aBox: TWinControl);
      destructor Destroy; override;
      (* aRow is highlighted, -1 for none. Closed when there is neither a row
        nor a note. *)
      procedure ShowRows(aRows: TStrings; const aNote: TCaption; aRow: integer);
      (* Row keeps its value, for a button pressed after the list closed. *)
      procedure Close;
      function  IsOpen: boolean;
      (* A widget set gave the list the focus after all. *)
      function  HasFocus: boolean;
      (* Up, Down, Page Up and Page Down move the row; True when it was one. *)
      function  MoveKey(var Key: Word; Shift: TShiftState): boolean;

      property Row: integer read FRow write SetRow;
      property Note: TCaption write SetNote;
      (* Up from the first row leaves none highlighted. *)
      property MayHaveNone: boolean read FMayHaveNone write FMayHaveNone;
      property Panel: TPanel read FPanel;
      property Grid: TStringGrid read FGrid;
      (* A row was clicked. *)
      property OnChoose: TSearchPopupChoose read FOnChoose write FOnChoose;
      (* The focus left the list for somewhere else than the box. *)
      property OnLeave: TNotifyEvent read FOnLeave write FOnLeave;
   end;

   TSearchBox = class(TCustomEditButton)
   private
      FItems: TStringList;
      (* The value of each item, index for index; '' for one added by its text
        alone. *)
      FValues: array of string;
      FItemIndex: integer;
      FFreeText: boolean;
      FPopup: TSearchPopup;
      (* The item of each row of the open list. *)
      FShown: TSearchRows;
      FMoved: boolean;       (* the operator moved the highlighted row *)
      FNarrowed: boolean;    (* the list shows what was typed, not everything *)
      FWriting: boolean;     (* the box is being written, not typed into *)
      procedure SetFreeText(aValue: boolean);
      procedure SetItemIndex(aIndex: integer);
      function  GetItems: TStrings;
      procedure WriteBox(const aText: TCaption);
      procedure PopupChoose(aSender: TObject; aRow: integer);
      procedure PopupLeave(Sender: TObject);
      procedure Leave;
   protected
      procedure EditChange; override;
      procedure EditKeyDown(var Key: Word; Shift: TShiftState); override;
      procedure EditExit; override;
      procedure ButtonClick; override;
      procedure RealSetText(const aValue: TCaption); override;
      procedure SetEnabled(aValue: boolean); override;
      procedure InitializeWnd; override;
   public
      constructor Create(aOwner: TComponent); override;
      destructor Destroy; override;
      procedure ClearItems;
      procedure AddItem(const aText: TCaption; const aValue: string);
      (* The value of the chosen item; '' for none. *)
      function  Value: string;
      (* None, for a value that is no item's. *)
      procedure SelectValue(const aValue: string);
      (* All of them, or those that contain what is typed. *)
      procedure OpenList(aAll: boolean);
      procedure ChooseRow(aRow: integer);
      property  Popup: TSearchPopup read FPopup;
      property  Shown: TSearchRows read FShown;
      property  Items: TStrings read GetItems;
      (* The item chosen, -1 for none. Of no meaning with FreeText. *)
      property  ItemIndex: integer read FItemIndex write SetItemIndex;
   published
      property FreeText: boolean read FFreeText write SetFreeText default False;
      property Anchors;
      property AutoSize;
      property BorderSpacing;
      property Color;
      property Constraints;
      property Enabled;
      property Font;
      property ParentFont;
      property ParentShowHint;
      property ShowHint;
      property TabOrder;
      property TabStop;
      property TextHint;
      property Visible;
      (* A value was chosen, or with FreeText typed. Never for one the program
        writes. *)
      property OnChange;
      property OnEnter;
      property OnExit;
   end;

implementation

uses
   SysUtils, Math, Graphics,
   LCLType,        (* VK_ *)
   uAppStrings;    (* SSearchList* *)

const
   ROWS_SHOWN     = 8;
   ROW_PAD_96     = 4;
   CELL_PAD_96    = 10;
   SCROLL_BAR_96  = 20;   (* kept free at the right of the rows *)
   FORM_MARGIN_96 = 6;
   ARROW          = #$25BE;

(* ------------------------------------------------------------- the list -- *)

constructor TSearchPopup.CreateFor(aBox: TWinControl);
begin
   inherited Create(aBox);
   FBox := aBox;
   FRow := -1;
end;

destructor TSearchPopup.Destroy;
begin
   Application.RemoveAsyncCalls(Self);
   inherited Destroy;
end;

(* The first time it is opened, and again if the box now stands in another form
  (the setup wizard hosts the radio editor's panel). *)
procedure TSearchPopup.Build;
var
   host: TCustomForm;
begin
   host := GetParentForm(FBox);
   if FPanel = nil then
      begin
      FPanel := TPanel.Create(Self);
      FPanel.Visible     := False;
      FPanel.TabStop     := False;
      FPanel.BevelOuter  := bvNone;
      FPanel.BorderStyle := bsSingle;
      FPanel.ParentColor := False;
      FPanel.Color       := clWindow;

      FNote := TLabel.Create(FPanel);
      FNote.Parent     := FPanel;
      FNote.Align      := alBottom;
      FNote.WordWrap   := True;
      FNote.BorderSpacing.Around := 3;
      FNote.Font.Color := clGrayText;
      FNote.Visible    := False;

      FGrid := TStringGrid.Create(FPanel);
      FGrid.Parent       := FPanel;
      FGrid.Align        := alClient;
      FGrid.BorderStyle  := bsNone;
      (* A click must not take the focus from the box. *)
      FGrid.TabStop      := False;
      FGrid.ControlStyle := FGrid.ControlStyle + [csNoFocus];
      FGrid.FixedCols    := 0;
      FGrid.FixedRows    := 0;
      FGrid.ColCount     := 1;
      FGrid.RowCount     := 0;
      FGrid.Options      := [goThumbTracking, goCellEllipsis, goTruncCellHints];
      FGrid.ShowHint     := True;
      FGrid.FocusRectVisible := False;
      FGrid.MouseWheelOption := mwGrid;
      FGrid.ScrollBars   := ssAutoVertical;
      FGrid.OnMouseUp       := GridMouseUp;
      FGrid.OnPrepareCanvas := GridPrepareCanvas;
      FGrid.OnExit          := GridExit;
      end;
   if FPanel.Parent <> host then
      begin
      FPanel.Parent := host;
      end;
   FPanel.Font := FBox.Font;
   FNote.Font.Color := clGrayText;
end;

procedure TSearchPopup.ShowRows(aRows: TStrings; const aNote: TCaption; aRow: integer);
var
   i: integer;
begin
   if (aRows.Count = 0) and (aNote = '') then
      begin
      FRow := -1;
      Close;
      Exit;
      end;

   if GetParentForm(FBox) = nil then
      begin
      (* In no window yet: nothing to show it on. *)
      Exit;
      end;
   Build;
   FGrid.BeginUpdate;
   try
      FGrid.RowCount := aRows.Count;
      for i := 0 to aRows.Count - 1 do
         begin
         FGrid.Cells[0, i] := aRows[i];
         end;
   finally
      FGrid.EndUpdate;
   end;
   FGrid.Visible := aRows.Count > 0;
   FNote.Caption := aNote;
   FNote.Visible := aNote <> '';

   FPanel.Visible := True;
   FPanel.BringToFront;
   Place;
   if aRows.Count > 0 then
      begin
      FGrid.TopRow := 0;
      end;
   FRow := -1;
   SetRow(aRow);
end;

procedure TSearchPopup.SetNote(const aNote: TCaption);
begin
   if not IsOpen then
      begin
      Exit;
      end;
   FNote.Caption := aNote;
   FNote.Visible := aNote <> '';
   Place;
end;

(* UNDER THE BOX, or over it where that has more room, never past the form. *)
procedure TSearchPopup.Place;
var
   host: TCustomForm;
   canvas: TControlCanvas;
   origin: TPoint;
   i, rowH, frame, noteH, rows, left, top, width, height, below, above, widest: integer;
begin
   host := TCustomForm(FPanel.Parent);

   widest := 0;
   canvas := TControlCanvas.Create;
   try
      canvas.Control := FGrid;
      canvas.Font := FPanel.Font;
      rowH := canvas.TextHeight('Wg') + host.Scale96ToForm(ROW_PAD_96);
      for i := 0 to FGrid.RowCount - 1 do
         begin
         widest := Max(widest, canvas.TextWidth(FGrid.Cells[0, i]));
         end;
   finally
      canvas.Free;
   end;
   if FGrid.DefaultRowHeight <> rowH then
      begin
      FGrid.DefaultRowHeight := rowH;
      end;

   frame := host.Scale96ToForm(4);
   if FPanel.HandleAllocated and (FPanel.Height > FPanel.ClientHeight) then
      begin
      frame := FPanel.Height - FPanel.ClientHeight;
      end;

   (* An edit's client area starts inside its border. *)
   origin := host.ScreenToClient(FBox.ClientToScreen(Point(0, 0)));
   left := origin.X - ((FBox.Width - FBox.ClientWidth) div 2);
   top  := origin.Y - ((FBox.Height - FBox.ClientHeight) div 2);

   width := Max(FBox.Width,
                Min(widest + host.Scale96ToForm(CELL_PAD_96 + SCROLL_BAR_96) + frame,
                    host.ClientWidth - left - host.Scale96ToForm(FORM_MARGIN_96)));
   FPanel.Width := width;

   noteH := 0;
   if FNote.Visible then
      begin
      (* Two lines at most: a translation may wrap. *)
      noteH := (rowH * (1 + Min(1, FNote.Canvas.TextWidth(FNote.Caption) div
                                   Max(1, width - frame - host.Scale96ToForm(8))))) +
               host.Scale96ToForm(4);
      end;

   rows  := Min(FGrid.RowCount, ROWS_SHOWN);
   below := host.ClientHeight - (top + FBox.Height) - 2;
   above := top - 2;
   height := frame + (rows * rowH) + 2 + noteH;
   if (height > below) and (above > below) then
      begin
      rows   := Min(rows, Max(1, (above - frame - noteH - 2) div rowH));
      height := frame + (rows * rowH) + 2 + noteH;
      top    := top - height;
      end
   else
      begin
      rows   := Min(rows, Max(1, (below - frame - noteH - 2) div rowH));
      height := frame + (rows * rowH) + 2 + noteH;
      top    := top + FBox.Height;
      end;
   FPanel.SetBounds(left, top, width, height);

   (* THE ONE COLUMN, short of the scroll bar only when there is one. *)
   if FGrid.RowCount > rows then
      begin
      width := width - host.Scale96ToForm(SCROLL_BAR_96);
      end;
   FGrid.ColWidths[0] := Max(1, width - frame);
end;

function TSearchPopup.VisibleRows: integer;
begin
   Result := Max(1, FGrid.ClientHeight div Max(1, FGrid.DefaultRowHeight));
end;

procedure TSearchPopup.SetRow(aRow: integer);
begin
   if FGrid = nil then
      begin
      FRow := -1;
      Exit;
      end;
   FRow := EnsureRange(aRow, -1, FGrid.RowCount - 1);
   if FRow >= 0 then
      begin
      if FRow < FGrid.TopRow then
         begin
         FGrid.TopRow := FRow;
         end
      else if FRow >= FGrid.TopRow + VisibleRows then
         begin
         FGrid.TopRow := FRow - VisibleRows + 1;
         end;
      end;
   (* The highlight is OnPrepareCanvas' and not the grid's own selection, which
     cannot be "none". *)
   FGrid.Invalidate;
end;

procedure TSearchPopup.Close;
begin
   if IsOpen then
      begin
      FPanel.Visible := False;
      (* No rows left behind: a form that compares its controls' values
        (ControlValuesSignature) must find it as it was. *)
      FGrid.RowCount := 0;
      end;
end;

function TSearchPopup.IsOpen: boolean;
begin
   Result := (FPanel <> nil) and FPanel.Visible;
end;

function TSearchPopup.HasFocus: boolean;
begin
   Result := IsOpen and (TCustomForm(FPanel.Parent).ActiveControl = FGrid);
end;

function TSearchPopup.MoveKey(var Key: Word; Shift: TShiftState): boolean;
var
   target, least: integer;
begin
   Result := False;
   if (not IsOpen) or (FGrid.RowCount = 0) or (Shift <> []) then
      begin
      Exit;
      end;
   case Key of
      VK_DOWN:
         begin
         target := FRow + 1;
         end;
      VK_UP:
         begin
         target := FRow - 1;
         end;
      VK_NEXT:
         begin
         target := FRow + VisibleRows - 1;
         end;
      VK_PRIOR:
         begin
         target := Max(0, FRow - VisibleRows + 1);
         end;
   else
      begin
      Exit;
      end;
   end;
   least := 0;
   if FMayHaveNone then
      begin
      least := -1;
      end;
   SetRow(EnsureRange(target, least, FGrid.RowCount - 1));
   Key := 0;
   Result := True;
end;

procedure TSearchPopup.GridMouseUp(Sender: TObject; Button: TMouseButton;
                                   Shift: TShiftState; X, Y: Integer);
var
   col, row: Longint;
begin
   (* Inside the rows: a release over the scroll bar is not a choice. *)
   if (Button <> mbLeft) or (X < 0) or (Y < 0) or
      (X >= FGrid.ClientWidth) or (Y >= FGrid.ClientHeight) then
      begin
      Exit;
      end;
   FGrid.MouseToCell(X, Y, col, row);
   if (row >= 0) and (row < FGrid.RowCount) then
      begin
      (* After this event: the choice closes the list and empties the grid,
        which is still working through its own mouse button. *)
      Application.QueueAsyncCall(ChooseLater, row);
      end;
end;

procedure TSearchPopup.ChooseLater(aData: PtrInt);
begin
   if IsOpen and Assigned(FOnChoose) then
      begin
      FOnChoose(Self, integer(aData));
      end;
end;

procedure TSearchPopup.GridPrepareCanvas(Sender: TObject; aCol, aRow: Integer;
                                         aState: TGridDrawState);
begin
   if aRow = FRow then
      begin
      FGrid.Canvas.Brush.Color := clHighlight;
      FGrid.Canvas.Font.Color  := clHighlightText;
      end
   else
      begin
      FGrid.Canvas.Brush.Color := clWindow;
      FGrid.Canvas.Font.Color  := clWindowText;
      end;
end;

procedure TSearchPopup.GridExit(Sender: TObject);
begin
   if Assigned(FOnLeave) and (not FBox.Focused) then
      begin
      FOnLeave(Self);
      end;
end;

(* ------------------------------------------------------------ the box -- *)

constructor TSearchBox.Create(aOwner: TComponent);
begin
   FItems := TStringList.Create;
   FItemIndex := -1;
   inherited Create(aOwner);
   ButtonCaption := UTF8Encode(ARROW);
   Spacing := 0;
   TextHint := SSearchListHint;
   FPopup := TSearchPopup.CreateFor(Self);
   FPopup.OnChoose := PopupChoose;
   FPopup.OnLeave  := PopupLeave;
end;

destructor TSearchBox.Destroy;
begin
   inherited Destroy;
   FreeAndNil(FItems);
end;

(* What names this box names the edit that has the focus. *)
procedure TSearchBox.InitializeWnd;
begin
   inherited InitializeWnd;
   BaseEditor.AccessibleName        := AccessibleName;
   BaseEditor.AccessibleDescription := AccessibleDescription;
end;

(* The LCL disables the frame only, and its parts keep looking enabled. *)
procedure TSearchBox.SetEnabled(aValue: boolean);
begin
   inherited SetEnabled(aValue);
   if BaseEditor <> nil then
      begin
      BaseEditor.Enabled := aValue;
      Button.Enabled := aValue;
      end;
end;

procedure TSearchBox.SetFreeText(aValue: boolean);
begin
   FFreeText := aValue;
   FPopup.MayHaveNone := aValue;
end;

function TSearchBox.GetItems: TStrings;
begin
   Result := FItems;
end;

procedure TSearchBox.WriteBox(const aText: TCaption);
begin
   if Text <> aText then
      begin
      Text := aText;
      end;
end;

procedure TSearchBox.RealSetText(const aValue: TCaption);
begin
   FWriting := True;
   try
      inherited RealSetText(aValue);
   finally
      FWriting := False;
   end;
end;

procedure TSearchBox.ClearItems;
begin
   FPopup.Close;
   FItems.Clear;
   SetLength(FValues, 0);
   if not FFreeText then
      begin
      SetItemIndex(-1);
      end;
end;

procedure TSearchBox.AddItem(const aText: TCaption; const aValue: string);
begin
   FItems.Add(aText);
   SetLength(FValues, FItems.Count);
   FValues[FItems.Count - 1] := aValue;
end;

procedure TSearchBox.SetItemIndex(aIndex: integer);
begin
   if (aIndex < 0) or (aIndex >= FItems.Count) then
      begin
      FItemIndex := -1;
      WriteBox('');
      end
   else
      begin
      FItemIndex := aIndex;
      WriteBox(FItems[aIndex]);
      end;
end;

function TSearchBox.Value: string;
begin
   Result := '';
   if (FItemIndex >= 0) and (FItemIndex <= High(FValues)) then
      begin
      Result := FValues[FItemIndex];
      end;
end;

procedure TSearchBox.SelectValue(const aValue: string);
var
   i, found: integer;
begin
   found := -1;
   for i := 0 to High(FValues) do
      begin
      if (found < 0) and UnicodeSameText(FValues[i], aValue) then
         begin
         found := i;
         end;
      end;
   SetItemIndex(found);
end;

procedure TSearchBox.OpenList(aAll: boolean);
var
   rows: TStringList;
   typed: string;
   note: TCaption;
   i, row: integer;
begin
   typed := UTF8Decode(Text);
   FNarrowed := (not aAll) and (SearchKey(typed) <> '');
   if FNarrowed then
      begin
      FShown := MatchingRows(FItems, typed);
      end
   else
      begin
      FShown := MatchingRows(FItems, '');
      end;
   FMoved := False;

   row := -1;
   rows := TStringList.Create;
   try
      for i := 0 to High(FShown) do
         begin
         rows.Add(FItems[FShown[i]]);
         if (FFreeText and (rows[i] = Text)) or
            ((not FFreeText) and (FShown[i] = FItemIndex)) then
            begin
            row := i;
            end;
         end;
      if (row < 0) and (not FFreeText) and FNarrowed then
         begin
         row := 0;
         end;

      note := '';
      if rows.Count = 0 then
         begin
         if FFreeText then
            begin
            note := SSearchListNoneFree;
            end
         else
            begin
            note := SSearchListNone;
            end;
         end;
      FPopup.ShowRows(rows, note, row);
   finally
      rows.Free;
   end;
end;

procedure TSearchBox.ChooseRow(aRow: integer);
begin
   if (aRow < 0) or (aRow > High(FShown)) then
      begin
      Exit;
      end;
   aRow := FShown[aRow];
   FPopup.Close;
   SetItemIndex(aRow);
   if FFreeText then
      begin
      SelStart := Length(UTF8Decode(Text));
      end
   else
      begin
      SelectAll;
      end;
   inherited EditChange;
end;

procedure TSearchBox.PopupChoose(aSender: TObject; aRow: integer);
begin
   ChooseRow(aRow);
   if CanSetFocus then
      begin
      SetFocus;
      end;
end;

procedure TSearchBox.EditChange;
begin
   if FWriting then
      begin
      Exit;
      end;
   OpenList(False);
   if FFreeText then
      begin
      inherited EditChange;
      end;
end;

procedure TSearchBox.ButtonClick;
begin
   if FPopup.IsOpen then
      begin
      FPopup.Close;
      Exit;
      end;
   if CanSetFocus and (not Focused) then
      begin
      SetFocus;
      end;
   OpenList(True);
end;

procedure TSearchBox.EditKeyDown(var Key: Word; Shift: TShiftState);
begin
   if not FPopup.IsOpen then
      begin
      if ((Key = VK_DOWN) and (Shift * [ssCtrl, ssShift] = [])) or
         ((Key = VK_F4) and (Shift = [])) then
         begin
         OpenList(True);
         Key := 0;
         end;
      inherited EditKeyDown(Key, Shift);
      Exit;
      end;

   if FPopup.MoveKey(Key, Shift) then
      begin
      FMoved := True;
      end
   else if Key = VK_ESCAPE then
      begin
      Key := 0;
      Leave;
      if not FFreeText then
         begin
         SelectAll;
         end;
      end
   else if Key = VK_RETURN then
      begin
      Key := 0;
      if FPopup.Row >= 0 then
         begin
         ChooseRow(FPopup.Row);
         end
      else if FFreeText then
         begin
         FPopup.Close;
         end;
      end
   (* TAB TAKES A ROW only when it is clear which one is meant: the operator
     moved to it, or it is the only one left. The key goes on to move the
     focus. *)
   else if (Key = VK_TAB) and (FPopup.Row >= 0) and
           (FMoved or (FNarrowed and (Length(FShown) = 1))) then
      begin
      ChooseRow(FPopup.Row);
      end;
   inherited EditKeyDown(Key, Shift);
end;

(* CLOSED WITHOUT A CHOICE: the value is what it was. *)
procedure TSearchBox.Leave;
begin
   FPopup.Close;
   if not FFreeText then
      begin
      SetItemIndex(FItemIndex);
      end;
end;

procedure TSearchBox.PopupLeave(Sender: TObject);
begin
   Leave;
end;

procedure TSearchBox.EditExit;
begin
   if FPopup.HasFocus then
      begin
      (* The click that took it is about to choose a row. *)
      Exit;
      end;
   Leave;
   inherited EditExit;
end;

end.
