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
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 }

{ THE DUPE SHEET, as an LCL form.  Fourth tw_ window to convert.

  TWO OF THEM, one per radio, which is the first thing that makes this window
  different from the three before it: TR4WBandMapForm and TR4WStationsForm are
  single globals, and this one cannot be.  The instances live in GForms and are
  addressed by their tw_ index.

  A GRID RATHER THAN THE OWNER-DRAWN LIST BOX, and the same shape the band
  map already uses: the cells flow DOWN THEN ACROSS, and how many columns that
  needs falls out of how many fit down.  That is exactly what LB_SETCOLUMNWIDTH
  was asking the list box to work out; the LCL wants the counts instead, which
  is the same arithmetic made explicit.

  A TStringGrid, PAINTED BY ITSELF (issue 216). The calls are in its Cells
  (TFlowGrid.LayOut writes them) and OnPrepareCanvas gives each cell its
  district colour; there is no draw handler. It was a TDrawGrid with
  DefaultDrawing off and every pixel ours, told to repaint by a forced
  Invalidate because its cells held no text.

  NOTE WHICH RESIZE BEHAVIOUR THIS IS.  The stations window has FIXED columns,
  so it scales font and columns together (see TfrmStations.HandleResize).  This
  one REFLOWS -- a wider window means more columns of the same size, not bigger
  cells -- which is what the list box did and what a dupe sheet wants: the
  operator is scanning for a callsign, and more of them visible beats bigger
  ones.  Two different behaviours, deliberately.

  THE MODEL IS Calls, a TFlowGrid.  CallsignsList is the real source and
  rebuilds this on every band or mode change; the grid holds the derived pair --
  the callsign and its district digit -- so the grid never has to be read back
  to find out what is in it.  The Win32 version had no choice and used
  LB_GETTEXT plus LB_GETITEMDATA from inside its own draw handler. }
unit uDupeSheetForm;

{$I ..\..\tr4w.inc}

interface

uses
   Classes, SysUtils, LCLType, Forms, Controls, Grids, Graphics, VC, uFlowGrid;

type
   (* WHAT A DUPE-SHEET CELL KNOWS BEYOND ITS CALL: the district digit that
     colours it. It rode in the grid's Objects[] as Ord(digit) (pointer audit
     P9, item 5.1); it is a cell the grid owns now. *)
   TDupeSheetCell = class
   private
      FDistrict: AnsiChar;
   public
      constructor Create(const aDistrict: AnsiChar);
      property District: AnsiChar read FDistrict;
   end;

   TfrmDupeSheet = class(TForm)
      grdDupes: TStringGrid;
      procedure HandleCreate(Sender: TObject);
      procedure HandleDestroy(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleShow(Sender: TObject);
      procedure HandleResize(Sender: TObject);
      procedure HandleKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure DupesPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                   aState: TGridDrawState);
      procedure ApplyDrawnColors(Sender: TObject);
   private
      FIndex: WindowsType;
   public
      { The model and the down-then-across arithmetic, shared with the SCP
        window -- see uFlowGrid.  Filled through AddCall and read through
        DistrictAt, never by asking the grid for its raw cells. }
      Calls: TFlowGrid;

      (* ONE CELL: a call and its district digit ('0'..'9'), which is what
        picks its colour from VDColorsArray. Between Calls.BeginRebuild and
        Calls.EndRebuild. *)
      procedure AddCall(const aCall: string; const aDistrict: AnsiChar);

      (* The district digit of cell aIndex, or #0 for a cell past the end --
        the paint handler asks for every cell and the last column is rarely
        full. *)
      function  DistrictAt(const aIndex: integer): AnsiChar;
   end;

{ What WM_INITDIALOG did, as a seam.  uCallsigns owns the contents and assigns
  this at initialization; this unit knows nothing about callsigns.  Same shape
  as uStationsForm's StationsOnShow and uBandMapView. }
var
   DupeSheetOnShow: procedure(const aIndex: WindowsType) = nil;

{ And what WM_CLOSE did beyond closing: the radio has to be told its dupe sheet
  is gone.  A seam for the same reason -- this unit does not know what a radio
  is. }
   DupeSheetOnClose: procedure(const aIndex: WindowsType) = nil;

procedure CreateTR4WDupeSheetWindow(const aIndex: WindowsType);
function DupeSheetForm(const aIndex: WindowsType): TfrmDupeSheet;

(* DupeSheetFormForHandle IS GONE (2026-09-07). It searched every dupe-sheet
  form for the one whose .Handle matched a value the caller had stored from
  that same form moments earlier. The radio holds the FORM now
  -- RadioObject.tDupeSheetForm -- so there is nothing to look up. *)

implementation

{$R *.lfm}

uses
   MainUnit,          { CloseTR4WWindow }
   uDrawingDark,      (* WatchDrawingDark *)
   uDrawnColors,      (* RoleColor, DrawnFill -- light or dark, issue 408 *)
   uDupesheet,        { VDColorsArray -- the district colours, unchanged }
   uLCLFormHelpers;   // LeaveFormUnowned

const
   { The design cell.  80 is the width the list box was given
     (tLB_SETCOLUMNWIDTH, 80 + Ord(Settings.Font.Bold) * 15). }
   CELL_WIDTH  = 80;
   CELL_HEIGHT = 16;

var
   { Slot 0 is dupe sheet 1, slot 1 is dupe sheet 2. }
   GForms: array[0..1] of TfrmDupeSheet = (nil, nil);

function SlotOf(const aIndex: WindowsType): integer;
begin
   if aIndex = tw_DUPESHEETWINDOW2_INDEX then
      begin
      Result := 1;
      end
   else
      begin
      Result := 0;
      end;
end;

function DupeSheetForm(const aIndex: WindowsType): TfrmDupeSheet;
begin
   Result := GForms[SlotOf(aIndex)];
end;

procedure TfrmDupeSheet.HandleCreate(Sender: TObject);
begin
   // LimitToVisible stays FALSE: a dupe sheet scrolls.  The SCP window sets it,
   // because that one shows what fits and drops the rest.
   Calls := TFlowGrid.Create(grdDupes, CELL_WIDTH, CELL_HEIGHT);   // owns its TDupeSheetCell cells
   WatchDrawingDark(Self, ApplyDrawnColors);
end;

procedure TfrmDupeSheet.ApplyDrawnColors(Sender: TObject);
begin
   Color := RoleColor(crWindow);
   grdDupes.Color := RoleColor(crWindow);
   grdDupes.Invalidate;
end;

procedure TfrmDupeSheet.HandleDestroy(Sender: TObject);
begin
   FreeAndNil(Calls);
end;

constructor TDupeSheetCell.Create(const aDistrict: AnsiChar);
begin
   inherited Create;
   FDistrict := aDistrict;
end;

procedure TfrmDupeSheet.AddCall(const aCall: string; const aDistrict: AnsiChar);
begin
   Calls.AddCell(aCall, TDupeSheetCell.Create(aDistrict));
end;

function TfrmDupeSheet.DistrictAt(const aIndex: integer): AnsiChar;
var
   cell: TObject;
begin
   Result := #0;
   cell := Calls.CellAt(aIndex);
   if cell is TDupeSheetCell then
      begin
      Result := TDupeSheetCell(cell).District;
      end;
end;

procedure TfrmDupeSheet.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   // Through the window manager, exactly as WM_CLOSE was, so the saved
   // rectangle, the menu check mark and WndHandle stay in step.  caFree would
   // tear the form down behind CloseTR4WWindow's back.
   // caHIDE, NOT caNone.  caNone leaves the form VISIBLE as far as the LCL is
   // concerned, and CloseTR4WWindow then destroys the handle underneath it --
   // so the widget set recreates it and the window will not go away.  NY4I:
   // "Clicking on the X on the Stations window does not close it. Nor does
   // hitting the accelerator key again" (bench queue, 2026-08).  The six
   // windows converted later all use caHide and close correctly; these five
   // were the early ones.
   CloseAction := caHide;
   if Assigned(DupeSheetOnClose) then
      begin
      DupeSheetOnClose(FIndex);
      end;
   CloseTR4WWindow(FIndex);
end;

procedure TfrmDupeSheet.HandleKeyDown(Sender: TObject; var Key: Word;
                                      Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;      // through HandleClose, so the seam runs
      end;
end;

procedure TfrmDupeSheet.HandleShow(Sender: TObject);
begin
   if Assigned(DupeSheetOnShow) then
      begin
      DupeSheetOnShow(FIndex);
      end;
end;

procedure TfrmDupeSheet.HandleResize(Sender: TObject);
begin
   if Calls <> nil then
      begin
      Calls.LayOut;
      end;
end;

{ CellIndex and LayOutGrid MOVED to uFlowGrid when the SCP window turned out
  to need the identical pair -- IndexAt and LayOut there.  Extracted at the
  SECOND caller, not the third: two copies of the same arithmetic drift, and
  the drift is invisible. }

(* THE DISTRICT COLOUR, AS THE GRID PAINTS ITS OWN CELL (issue 216).

  The text is the grid's (Cells, written by TFlowGrid.LayOut); this sets only
  the colours the grid paints it in: the district's colour behind black text,
  and the window colour for a cell past the end -- the last column is rarely
  full. Set for every state, so a selected or focused cell looks like the rest:
  the owner-draw this replaced never showed a selection either.

  THE GRADIENT WAS A GRADIENT BETWEEN A COLOUR AND ITSELF. The Win32 handler
  called GradientRect with the SAME colour for both stops, so what it produced
  was a flat fill -- and its `else` arm could never run. A solid brush is what
  the operator has always seen. *)
procedure TfrmDupeSheet.DupesPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                           aState: TGridDrawState);
var
   idx: integer;
   district: byte;
   back: TColor;
   fore: TColor;
begin
   idx := Calls.IndexAt(aCol, aRow);
   if idx < 0 then
      begin
      grdDupes.Canvas.Brush.Color := RoleColor(crWindow);
      grdDupes.Canvas.Font.Color  := DrawnInk(trBlack);
      Exit;
      end;

   district := Ord(DistrictAt(idx));
   if (district < Low(VDColorsArray)) or (district > High(VDColorsArray)) then
      begin
      district := Ord('0');
      end;

   DrawnPair(VDColorsArray[district], trBlack, True, True, back, fore);
   grdDupes.Canvas.Brush.Color := back;
   grdDupes.Canvas.Font.Color  := fore;
end;

procedure CreateTR4WDupeSheetWindow(const aIndex: WindowsType);
var
   slot: integer;
begin
   slot := SlotOf(aIndex);

   if GForms[slot] = nil then
      begin
      GForms[slot] := TfrmDupeSheet.Create(nil);
      GForms[slot].FIndex := aIndex;
      end;

   // A TOOL WINDOW HAS NO OWNER FORM (issue #1).  See LeaveFormUnowned.
   LeaveFormUnowned(GForms[slot]);

end;

end.
