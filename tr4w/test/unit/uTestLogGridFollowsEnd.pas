unit uTestLogGridFollowsEnd;

(* THE NEWEST QSO STAYS WHOLE ON SCREEN (2026-12-19).

  At startup MainUnit asks the main log to show its newest QSO BEFORE the main
  window is shown. The grid has no window yet, so its client area is its whole
  bounds: TWinControl.GetClientRect falls back to the control's size and does
  not take off the bsSingle border. ScrollToEnd therefore picked a top row for
  a client 4 px taller than the one the operator gets, and nothing scrolled it
  again once the window existed -- the newest QSO sat cut off at the bottom
  edge (NY4I's screenshot, 2026-12-19; tr4w.log: "H=175 client=175 rowH=29"
  then "topRow=10" for 14 records, where 11 is the true bottom).

  The second case is a scale step: ScaleMainLogGrids changes the row height
  of a grid already on screen, which moves the true bottom too.

  Both cases need a real window, so the form is shown off screen. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogGridFollowsEndTests = class(TTestCase)
   protected
      (* aGrid is a TLogGrid; TObject because uLogGrid is used only below. *)
      procedure CheckNewestRowWhole(const aGrid: TObject; const aWhen: string);
      procedure Test_AScrollBeforeTheWindowExistsLandsOnTheTrueBottom;
      procedure Test_ARowHeightChangeKeepsTheNewestQSOWhole;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,           (* IntToStr *)
   Forms,              (* TForm, Application *)
   uTestShowOffScreen, (* ShowOffScreen *)
   uLogGrid;

const
   (* THE NUMBERS FROM NY4I'S LOG: a 175 px grid, 29 px rows, 14 QSOs. *)
   GRID_HEIGHT  = 175;
   ROW_HEIGHT   = 29;
   RECORD_COUNT = 14;

procedure InitWidgetSet;
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;
end;

(* A log grid on a form, at NY4I's size, holding RECORD_COUNT empty rows. No
  OnFetchRows: the rows paint blank, and only the geometry is under test.

  THE RECORDS ARRIVE BEFORE THE BOUNDS, as at startup: the log is loaded and
  then laid out, so the last bounds change sees a view at the TOP of a long
  log and records "not following". Laid out first, the bounds change sees an
  empty grid, which reads as following, and the defect cannot appear. *)
function MakeGrid(const aForm: TForm): TLogGrid;
begin
   aForm.ClientWidth  := 400;
   aForm.ClientHeight := 300;
   Result := TLogGrid.Create(aForm);
   Result.Parent := aForm;
   Result.DefaultRowHeight := ROW_HEIGHT;
   Result.RecordCount := RECORD_COUNT;
   Result.SetBounds(0, 0, 400, GRID_HEIGHT);
end;

(* THE NEWEST ROW IS ENTIRELY INSIDE THE CLIENT AREA, AND BELOW THE HEADER. *)
procedure TLogGridFollowsEndTests.CheckNewestRowWhole(const aGrid: TObject;
                                                     const aWhen: string);
var
   grid: TLogGrid;
   last: integer;
begin
   grid := aGrid as TLogGrid;
   last := grid.RowCount - 1;
   CheckTrue(grid.CellRect(0, last).Bottom <= grid.ClientHeight,
             aWhen + ': the newest row ends inside the client (bottom ' +
             IntToStr(grid.CellRect(0, last).Bottom) + ', client ' +
             IntToStr(grid.ClientHeight) + ', top row ' +
             IntToStr(grid.TopRow) + ')');
   CheckTrue(grid.CellRect(0, last).Top >= grid.RowHeights[0],
             aWhen + ': the newest row is on screen, below the header');
end;

procedure TLogGridFollowsEndTests.Test_AScrollBeforeTheWindowExistsLandsOnTheTrueBottom;
var
   form: TForm;
   grid: TLogGrid;
begin
   BeginTest('LogGrid: a scroll to the end before the window exists lands on the true bottom');
   InitWidgetSet;
   form := TForm.CreateNew(nil);
   try
      grid := MakeGrid(form);

      (* The state the defect lives in. Without it the test cannot fail. *)
      CheckFalse(grid.HandleAllocated, 'the grid has no window yet');
      CheckEquals(GRID_HEIGHT, grid.ClientHeight,
                  'with no window the client is the whole bounds');

      grid.ScrollToEnd;
      ShowOffScreen(form);

      CheckTrue(grid.HandleAllocated, 'the grid has a window now');
      CheckTrue(grid.ClientHeight < GRID_HEIGHT,
                'the border takes room once there is a window');
      CheckNewestRowWhole(grid, 'after the show');

      (* AND IT IS STILL FOLLOWING THE LOG, so a later resize keeps the end. *)
      grid.Height := GRID_HEIGHT - 2 * ROW_HEIGHT + 5;
      Application.ProcessMessages;
      CheckNewestRowWhole(grid, 'after a resize');
   finally
      form.Free;
   end;
end;

procedure TLogGridFollowsEndTests.Test_ARowHeightChangeKeepsTheNewestQSOWhole;
var
   form: TForm;
   grid: TLogGrid;
begin
   BeginTest('LogGrid: a row height change keeps the newest QSO whole, and leaves a scrolled-back view alone');
   InitWidgetSet;
   form := TForm.CreateNew(nil);
   try
      grid := MakeGrid(form);
      ShowOffScreen(form);
      grid.ScrollToEnd;
      CheckNewestRowWhole(grid, 'before the change');

      grid.ApplyRowHeight(ROW_HEIGHT + 6);
      CheckEquals(ROW_HEIGHT + 6, grid.DefaultRowHeight, 'the new height is applied');
      CheckNewestRowWhole(grid, 'after a taller row');

      grid.ApplyRowHeight(ROW_HEIGHT);
      CheckNewestRowWhole(grid, 'after a shorter row');

      (* AN OPERATOR READING AN EARLIER QSO KEEPS THEIR PLACE. *)
      grid.TopRow := 3;
      grid.ApplyRowHeight(ROW_HEIGHT + 6);
      CheckEquals(3, grid.TopRow, 'a scrolled-back view is not thrown to the end');
   finally
      form.Free;
   end;
end;

procedure TLogGridFollowsEndTests.RunAllTests;
begin
   Test_AScrollBeforeTheWindowExistsLandsOnTheTrueBottom;
   Test_ARowHeightChangeKeepsTheNewestQSOWhole;
end;

end.
