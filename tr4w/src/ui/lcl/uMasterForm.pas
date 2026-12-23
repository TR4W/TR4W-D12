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

{ THE SUPER CHECK PARTIAL WINDOW, as an LCL form.  Fifth tw_ window to convert.

  The grid, the model and the down-then-across arithmetic are TFlowGrid, shared
  with the dupe sheet -- see uFlowGrid for why that was extracted rather than
  copied.  What is here is what is DIFFERENT about this window: it shows as many
  partial matches as fit and drops the rest, and it colours dupes.

  A TStringGrid, PAINTED BY ITSELF (issue 216): the calls are in its Cells and
  OnPrepareCanvas colours the dupes. There is no draw handler and no forced
  Invalidate.

  NO SCROLLBAR, AND THAT IS THE OLD BEHAVIOUR.  The Win32 list box was capped at
  MaxItemsInMasterListBox -- how many 80x16 cells the window could show,
  recomputed in its WM_SIZE handler -- and DisplaySCPCall simply stopped adding
  once it hit that.  TFlowGrid.LimitToVisible is that cap, and the commented-out
  '...' the old code never added is still not added. }
unit uMasterForm;

{$I ..\..\tr4w.inc}

interface

uses
   Classes, SysUtils, LCLType, Forms, Controls, Grids, Graphics, VC, uFlowGrid;

type
   (* WHAT AN SCP CELL KNOWS BEYOND ITS CALL: whether the call is already a
     dupe. It rode in the grid's Objects[] as Ord(aIsDupe) (pointer audit P9,
     item 5.1); it is a cell the grid owns now. *)
   TMasterCell = class
   private
      FIsDupe: boolean;
   public
      constructor Create(const aIsDupe: boolean);
      property IsDupe: boolean read FIsDupe;
   end;

   TfrmMaster = class(TForm)
      grdMaster: TStringGrid;
      procedure HandleCreate(Sender: TObject);
      procedure HandleDestroy(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleShow(Sender: TObject);
      procedure HandleResize(Sender: TObject);
      procedure HandleKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure MasterPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                    aState: TGridDrawState);
      procedure ApplyDrawnColors(Sender: TObject);
   public
      Calls: TFlowGrid;

      (* ONE CELL: a partial-match call and whether it is already a dupe,
        which is what colours it. Between Calls.BeginRebuild and
        Calls.EndRebuild. False when the window is full -- it shows what
        fits (LimitToVisible) and the call was not added. *)
      function  AddCall(const aCall: string; const aIsDupe: boolean): boolean;

      (* Whether cell aIndex is a dupe; False for a cell past the end. *)
      function  IsDupeAt(const aIndex: integer): boolean;
   end;

{ What WM_INITDIALOG did beyond building controls.  uMaster assigns it. }
var
   MasterOnShow: procedure = nil;

var
   TR4WMasterForm: TfrmMaster = nil;

procedure CreateTR4WMasterWindow;

implementation

{$R *.lfm}

uses
   MainUnit,          { CloseTR4WWindow }
   uDrawingDark,      (* WatchDrawingDark *)
   uDrawnColors,      (* RoleColor, DrawnFill -- light or dark, issue 408 *)
   LogWind,           { SCPDupeColor }
   uLCLFormHelpers;   // LeaveFormUnowned

const
   { The cell the Win32 list box was given: tLB_SETCOLUMNWIDTH(hwnddlg, 80),
     and OneMasterItemWidtht / OneMasterItemHeight, which were the same two
     numbers written down a second time so WM_SIZE could divide by them. }
   CELL_WIDTH  = 80;
   CELL_HEIGHT = 16;

procedure TfrmMaster.HandleCreate(Sender: TObject);
begin
   Calls := TFlowGrid.Create(grdMaster, CELL_WIDTH, CELL_HEIGHT);
   Calls.LimitToVisible := True;   // and it owns its TMasterCell cells
   WatchDrawingDark(Self, ApplyDrawnColors);
end;

procedure TfrmMaster.ApplyDrawnColors(Sender: TObject);
begin
   Color := RoleColor(crWindow);
   grdMaster.Color := RoleColor(crWindow);
   grdMaster.Invalidate;
end;

procedure TfrmMaster.HandleDestroy(Sender: TObject);
begin
   FreeAndNil(Calls);
end;

constructor TMasterCell.Create(const aIsDupe: boolean);
begin
   inherited Create;
   FIsDupe := aIsDupe;
end;

(* The grid takes the cell either way, and frees one it refuses. *)
function TfrmMaster.AddCall(const aCall: string; const aIsDupe: boolean): boolean;
begin
   Result := Calls.AddCell(aCall, TMasterCell.Create(aIsDupe));
end;

function TfrmMaster.IsDupeAt(const aIndex: integer): boolean;
var
   cell: TObject;
begin
   Result := False;
   cell := Calls.CellAt(aIndex);
   if cell is TMasterCell then
      begin
      Result := TMasterCell(cell).IsDupe;
      end;
end;

procedure TfrmMaster.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   // caHIDE, NOT caNone.  caNone leaves the form VISIBLE as far as the LCL is
   // concerned, and CloseTR4WWindow then destroys the handle underneath it --
   // so the widget set recreates it and the window will not go away.  NY4I:
   // "Clicking on the X on the Stations window does not close it. Nor does
   // hitting the accelerator key again" (bench queue, 2026-08).  The six
   // windows converted later all use caHide and close correctly; these five
   // were the early ones.
   CloseAction := caHide;
   CloseTR4WWindow(tw_MASTERWINDOW_INDEX);
end;

procedure TfrmMaster.HandleKeyDown(Sender: TObject; var Key: Word;
                                   Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end;
end;

procedure TfrmMaster.HandleShow(Sender: TObject);
begin
   if Assigned(MasterOnShow) then
      begin
      MasterOnShow;
      end;
end;

procedure TfrmMaster.HandleResize(Sender: TObject);
begin
   if Calls <> nil then
      begin
      Calls.LayOut;
      end;
end;

(* A DUPE IS FILLED; EVERYTHING ELSE IS PLAIN -- as the grid paints its own
  cell (issue 216).

  This is the one place the SCP window and the dupe sheet genuinely differ, and
  it is why uFlowGrid does not own the colours. A call already worked sits on
  SCPDupeColor with white text, so it falls away from the partial matches an
  operator is scanning; the rest are black on the window colour, as is a cell
  past the end. The text is the grid's (Cells, written by TFlowGrid.LayOut).
  Set for every state, so a selected or focused cell looks like the rest: the
  owner-draw this replaced never showed a selection.

  The old comment said "gradiented"; the handler it described filled flat,
  and so does this. *)
procedure TfrmMaster.MasterPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                         aState: TGridDrawState);
var
   idx: integer;
   back: TColor;
   fore: TColor;
begin
   idx := Calls.IndexAt(aCol, aRow);
   if (idx >= 0) and IsDupeAt(idx) then
      begin
      DrawnPair(SCPDupeColor, trWhite, True, True, back, fore);
      grdMaster.Canvas.Brush.Color := back;
      grdMaster.Canvas.Font.Color  := fore;
      end
   else
      begin
      grdMaster.Canvas.Brush.Color := RoleColor(crWindow);
      grdMaster.Canvas.Font.Color  := DrawnInk(trBlack);
      end;
end;

procedure CreateTR4WMasterWindow;
begin
   if TR4WMasterForm = nil then
      begin
      TR4WMasterForm := TfrmMaster.Create(nil);
      end;

   LeaveFormUnowned(TR4WMasterForm);

end;

end.
