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

  A HALF-TYPED SEARCH IS NEVER A VALUE. Without FreeText, Text, ItemIndex and
  Value answer the last real choice while a search is being typed, so nothing
  that reads the box then -- a save by keyboard, a timer, a Mac button that
  takes no focus -- can store a fragment. OnChange comes from a choice only.

  IT STANDS WHERE A TCOMBOBOX STOOD, so it answers to the same names: Items,
  ItemIndex, Text, Clear, OnChange, OnSelect. The value of a row lives IN the
  row (AddItem; issue 216), so a sort, a move or a delete takes it along.

  WHAT NAMES IT TO A SCREEN READER is EditName, for every box: the label whose
  FocusControl is this box, else the caption of the group box it stands in. The
  focus is in the edit INSIDE the box, so that is what is named. The LCL's
  AccessibleName reaches nobody today; on Windows an edit is named by the static
  window immediately above it, so the box holds one, a TInputCaption of no size.
  A box in no form is not named. (uTestSearchBox judges every form.)

  A LEAF but for uSearchMatch, uInputCaption and uAppStrings: build/lintlfm and
  build/lfmload link it to resolve TSearchBox. *)
unit uSearchBox;

{$MODE Delphi}
{$MODESWITCH UnicodeStrings}

interface

uses
   Classes, Types, Controls, StdCtrls, ExtCtrls, Grids, EditBtn, Forms,
   uInputCaption,  (* TInputCaption, CaptionOfLabelFor *)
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
      procedure UserInput(Sender: TObject; Msg: Cardinal);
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

   (* What a row stands for, when that is not its text. *)
   TSearchValue = class
      Text: string;
   end;

   (* The rows. It owns their values, and says when they are all gone. *)
   TSearchItems = class(TStringList)
   private
      FOnCleared: TNotifyEvent;
   public
      procedure Clear; override;
      (* The texts: a source's own objects are not the rows' values. *)
      procedure Assign(aSource: TPersistent); override;
   end;

   TSearchBox = class(TCustomEditButton)
   private
      FItems: TSearchItems;
      FItemIndex: integer;
      FOnSelect: TNotifyEvent;
      FOnOpening: TNotifyEvent;
      FFreeText: boolean;
      FPopup: TSearchPopup;
      (* The item of each row of the open list. *)
      FShown: TSearchRows;
      FMoved: boolean;       (* the operator moved the highlighted row *)
      FNarrowed: boolean;    (* the list shows what was typed, not everything *)
      FWriting: boolean;     (* the box is being written, not typed into *)
{$IFDEF WINDOWS}
      FEditCaption: TInputCaption;
{$ENDIF}
      procedure SetFreeText(aValue: boolean);
      procedure SetItemIndex(aIndex: integer);
      function  GetItems: TStrings;
      function  GetItemIndex: integer;
      procedure WriteBox(const aText: TCaption);
      function  EditName: TCaption;
      procedure NameTheEdit;
      procedure ItemsCleared(Sender: TObject);
      procedure PopupChoose(aSender: TObject; aRow: integer);
      procedure PopupLeave(Sender: TObject);
      procedure Leave;
   protected
      procedure EditChange; override;
      procedure EditKeyDown(var Key: Word; Shift: TShiftState); override;
      procedure EditEnter; override;
      procedure DoEnter; override;
      procedure EditExit; override;
      procedure ButtonClick; override;
      function  RealGetText: TCaption; override;
      procedure RealSetText(const aValue: TCaption); override;
      procedure SetEnabled(aValue: boolean); override;
      procedure InitializeWnd; override;
      procedure CalculatePreferredSize(var aWidth, aHeight: integer;
                                       aWithThemeSpace: boolean); override;
   public
      constructor Create(aOwner: TComponent); override;
      destructor Destroy; override;
      (* The rows go, and a choice of one of them; free text stays. *)
      procedure ClearItems;
      (* As TComboBox.Clear: the rows and the text. *)
      procedure Clear;
      procedure AddItem(const aText: TCaption; const aValue: string);
      (* The value of the chosen item; '' for none. *)
      function  Value: string;
      (* The first row with this value, case ignored; -1 for none. A row added
        by its text alone has no value and matches nothing. *)
      function  IndexOfValue(const aValue: string): integer;
      (* None, for a value that is no item's. *)
      procedure SelectValue(const aValue: string);
      (* All of them, or those that contain what is typed. *)
      procedure OpenList(aAll: boolean);
      procedure ChooseRow(aRow: integer);
      property  Popup: TSearchPopup read FPopup;
      property  Shown: TSearchRows read FShown;
      property  Items: TStrings read GetItems;
      (* The item chosen, -1 for none. With FreeText, the item the text is. *)
      property  ItemIndex: integer read GetItemIndex write SetItemIndex;
      (* What is typed at this moment, a search included. *)
      function  Typed: TCaption;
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
      (* A row was chosen, never typing. After OnChange. *)
      property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
      (* Before the whole list opens, never while typing narrows it: the moment to
        fill the rows again when they can change, as the ports of a computer do. The
        handler selects the value again. *)
      property OnOpening: TNotifyEvent read FOnOpening write FOnOpening;
      property OnEnter;
      property OnExit;
   end;

(* THE FOCUS IS IN A BOX WHOSE LIST IS OPEN: Escape, Enter, Tab and the arrows
  are that list's. For a form that takes keys first (KeyPreview) and for the
  accelerators, which come before any control. aFocused may be the box's edit. *)
function SearchBoxOf(aFocused: TControl): TSearchBox;
function SearchListIsOpen(aFocused: TControl): boolean;

implementation

uses
   SysUtils, Math, Graphics,
   uDrawingDark,   (* QuietText -- a hint that reads in Dark, issue 408 *)
   LCLType,        (* VK_ *)
   LMessages,      (* LM_LBUTTONDOWN *)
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
   Application.RemoveOnUserInputHandler(UserInput);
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
      FNote.Font.Color := QuietText;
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
   FNote.Font.Color := QuietText;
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

   if not FPanel.Visible then
      begin
      Application.AddOnUserInputHandler(UserInput);
      end;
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
   i, rowH, frame, noteH, rows, left, top, width, height, below, above, widest, edge: integer;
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

   (* AS WIDE AS ITS WIDEST ROW, starting further left when the form ends before
     that: a port's whole name must be readable (issue 521). *)
   edge  := host.ClientWidth - host.Scale96ToForm(FORM_MARGIN_96);
   width := Max(FBox.Width,
                Min(widest + host.Scale96ToForm(CELL_PAD_96 + SCROLL_BAR_96) + frame,
                    edge - host.Scale96ToForm(FORM_MARGIN_96)));
   left  := Max(host.Scale96ToForm(FORM_MARGIN_96), Min(left, Max(edge, left + FBox.Width) - width));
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
      Application.RemoveOnUserInputHandler(UserInput);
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

(* A CLICK ANYWHERE ELSE CLOSES THE LIST, as it closes a TComboBox's. The box
  losing the focus is not enough: a click on a panel, a label or a page moves no
  focus (NY4I, 2026-12-28).

  macOS: the cocoa widget set reports keys here and no mouse button, so there
  the list still waits for the focus to move. *)
procedure TSearchPopup.UserInput(Sender: TObject; Msg: Cardinal);
var
   target: TControl;
begin
   if (Msg <> LM_LBUTTONDOWN) and (Msg <> LM_RBUTTONDOWN) and
      (Msg <> LM_MBUTTONDOWN) and (Msg <> LM_LBUTTONDBLCLK) then
      begin
      Exit;
      end;
   if not (Sender is TControl) then
      begin
      Exit;
      end;

   target := TControl(Sender);
   if (target = FBox) or FBox.IsParentOf(target) or
      (target = FPanel) or FPanel.IsParentOf(target) then
      begin
      Exit;
      end;

   (* The box puts back a half-typed search as it does when it is left. *)
   if Assigned(FOnLeave) then
      begin
      FOnLeave(Self);
      end
   else
      begin
      Close;
      end;
end;

procedure TSearchPopup.GridExit(Sender: TObject);
begin
   if Assigned(FOnLeave) and (not FBox.Focused) then
      begin
      FOnLeave(Self);
      end;
end;

(* ----------------------------------------------------------- the rows -- *)

procedure TSearchItems.Clear;
begin
   inherited Clear;
   if Assigned(FOnCleared) then
      begin
      FOnCleared(Self);
      end;
end;

procedure TSearchItems.Assign(aSource: TPersistent);
var
   i: integer;
begin
   if not (aSource is TStrings) then
      begin
      inherited Assign(aSource);
      Exit;
      end;
   if aSource = Self then
      begin
      Exit;
      end;
   BeginUpdate;
   try
      Clear;
      for i := 0 to TStrings(aSource).Count - 1 do
         begin
         Add(TStrings(aSource)[i]);
         end;
   finally
      EndUpdate;
   end;
end;

function SearchBoxOf(aFocused: TControl): TSearchBox;
begin
   Result := nil;
   if aFocused is TSearchBox then
      begin
      Result := TSearchBox(aFocused);
      end
   else if (aFocused <> nil) and (aFocused.Parent is TSearchBox) then
      begin
      Result := TSearchBox(aFocused.Parent);
      end;
end;

function SearchListIsOpen(aFocused: TControl): boolean;
var
   box: TSearchBox;
begin
   box := SearchBoxOf(aFocused);
   Result := (box <> nil) and box.Popup.IsOpen;
end;

(* ------------------------------------------------------------ the box -- *)

constructor TSearchBox.Create(aOwner: TComponent);
begin
   FItems := TSearchItems.Create;
   FItems.OwnsObjects := True;
   FItems.CaseSensitive := False;
   FItemIndex := -1;
   inherited Create(aOwner);
   ButtonCaption := UTF8Encode(ARROW);
   Spacing := 0;
   TextHint := SSearchListHint;
{$IFDEF WINDOWS}
   (* Made last, so it is above the edit: the last child is the top window. *)
   FEditCaption := TInputCaption.Create(Self);
   FEditCaption.AutoSize := False;
   FEditCaption.SetBounds(0, 0, 0, 0);
   FEditCaption.Parent := Self;
{$ENDIF}
   FPopup := TSearchPopup.CreateFor(Self);
   FPopup.OnChoose := PopupChoose;
   FPopup.OnLeave  := PopupLeave;
   FItems.FOnCleared := ItemsCleared;
end;

destructor TSearchBox.Destroy;
begin
   FItems.FOnCleared := nil;
   inherited Destroy;
   FreeAndNil(FItems);
end;

(* THE EDIT'S HEIGHT, and no width of its own. The LCL asks the button too, and
  a speed button measures its arrow on a canvas: that made the whole window's
  handles, before it was shown, of any form that lays itself out by asking. *)
procedure TSearchBox.CalculatePreferredSize(var aWidth, aHeight: integer;
                                            aWithThemeSpace: boolean);
begin
   BaseEditor.GetPreferredSize(aWidth, aHeight, False, aWithThemeSpace);
   aWidth := 0;
end;

function TSearchBox.EditName: TCaption;
begin
   Result := AccessibleName;
   if Result = '' then
      begin
      Result := AccessibleNameFromCaption(CaptionOfLabelFor(Self));
      end;
   if (Result = '') and (Parent is TCustomGroupBox) then
      begin
      Result := AccessibleNameFromCaption(Parent.Caption);
      end;
end;

procedure TSearchBox.NameTheEdit;
begin
   BaseEditor.AccessibleName        := EditName;
   BaseEditor.AccessibleDescription := AccessibleDescription;
{$IFDEF WINDOWS}
   FEditCaption.Caption := EditName;
{$ENDIF}
end;

procedure TSearchBox.InitializeWnd;
begin
   inherited InitializeWnd;
   NameTheEdit;
end;

(* NOT WHILE ITS PAGE IS HIDDEN: GTK can tell a box on the tab page being left that it
  was entered. The inherited one focuses the edit inside without asking, which raised
  'Cannot focus a disabled or invisible window' (NY4I, 2026-12-30, setup wizard). *)
procedure TSearchBox.DoEnter;
begin
   if CanFocus then
      begin
      inherited DoEnter;
      end;
end;

(* Again on every entry: a form may word its captions after its windows exist,
  or change one with what it asks for. *)
procedure TSearchBox.EditEnter;
begin
   NameTheEdit;
   inherited EditEnter;
end;

(* The LCL disables the frame only, and its parts keep looking enabled. *)
procedure TSearchBox.SetEnabled(aValue: boolean);
begin
   if (not aValue) and (FPopup <> nil) then
      begin
      Leave;
      end;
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

function TSearchBox.Typed: TCaption;
begin
   Result := BaseEditor.Text;
end;

procedure TSearchBox.WriteBox(const aText: TCaption);
begin
   if Typed = aText then
      begin
      Exit;
      end;
   FWriting := True;
   try
      BaseEditor.Text := aText;
   finally
      FWriting := False;
   end;
end;

function TSearchBox.RealGetText: TCaption;
begin
   if FFreeText then
      begin
      Result := inherited RealGetText;
      end
   else if (FItemIndex >= 0) and (FItemIndex < FItems.Count) then
      begin
      Result := FItems[FItemIndex];
      end
   else
      begin
      Result := '';
      end;
end;

(* WRITTEN BY THE PROGRAM. Without FreeText a text is a value only if it is an
  item's; anything else chooses none, as a drop-down list does. *)
procedure TSearchBox.RealSetText(const aValue: TCaption);
begin
   if FFreeText then
      begin
      WriteBox(aValue);
      end
   else
      begin
      SetItemIndex(FItems.IndexOf(aValue));
      end;
end;

procedure TSearchBox.ItemsCleared(Sender: TObject);
begin
   FPopup.Close;
   if not FFreeText then
      begin
      SetItemIndex(-1);
      end;
end;

procedure TSearchBox.ClearItems;
begin
   FItems.Clear;
end;

procedure TSearchBox.Clear;
begin
   FItems.Clear;
   WriteBox('');
end;

procedure TSearchBox.AddItem(const aText: TCaption; const aValue: string);
var
   value: TSearchValue;
begin
   value := TSearchValue.Create;
   value.Text := aValue;
   FItems.AddObject(aText, value);
end;

function TSearchBox.GetItemIndex: integer;
begin
   if FFreeText then
      begin
      Result := FItems.IndexOf(Typed);
      end
   else
      begin
      Result := FItemIndex;
      end;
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
var
   index: integer;
begin
   Result := '';
   index := GetItemIndex;
   if (index >= 0) and (index < FItems.Count) and
      (FItems.Objects[index] is TSearchValue) then
      begin
      Result := TSearchValue(FItems.Objects[index]).Text;
      end;
end;

function TSearchBox.IndexOfValue(const aValue: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FItems.Count - 1 do
      begin
      if (FItems.Objects[i] is TSearchValue) and
         UnicodeSameText(TSearchValue(FItems.Objects[i]).Text, aValue) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure TSearchBox.SelectValue(const aValue: string);
begin
   SetItemIndex(IndexOfValue(aValue));
end;

procedure TSearchBox.OpenList(aAll: boolean);
var
   rows: TStringList;
   wanted: string;
   note: TCaption;
   i, row: integer;
begin
   if aAll and Assigned(FOnOpening) then
      begin
      FOnOpening(Self);
      if not FFreeText then
         begin
         SelectAll;      (* the box was written: what is typed next replaces it *)
         end;
      end;
   if FFreeText and (FItems.Count = 0) then
      begin
      (* Nothing is offered: a plain box. *)
      FPopup.Close;
      Exit;
      end;
   wanted := UTF8Decode(Typed);
   FNarrowed := (not aAll) and (SearchKey(wanted) <> '');
   if FNarrowed then
      begin
      FShown := MatchingRows(FItems, wanted);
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
var
   changed: boolean;
begin
   if (aRow < 0) or (aRow > High(FShown)) then
      begin
      Exit;
      end;
   aRow := FShown[aRow];
   FPopup.Close;
   changed := FFreeText or (aRow <> FItemIndex);
   SetItemIndex(aRow);
   if FFreeText then
      begin
      SelStart := Length(UTF8Decode(Typed));
      end
   else
      begin
      SelectAll;
      end;
   (* The value it had, chosen again, is no change. *)
   if changed then
      begin
      inherited EditChange;
      if Assigned(FOnSelect) then
         begin
         FOnSelect(Self);
         end;
      end;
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
