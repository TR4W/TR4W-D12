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
   uTR4WTestFramework, uQsoRecording;

type
   TLogGridFollowsEndTests = class(TTestCase)
   protected
      (* aGrid is a TLogGrid; TObject because uLogGrid is used only below. *)
      procedure CheckNewestRowWhole(const aGrid: TObject; const aWhen: string);
      procedure Test_AScrollBeforeTheWindowExistsLandsOnTheTrueBottom;
      procedure Test_ARowHeightChangeKeepsTheNewestQSOWhole;
      procedure Test_ARightClickIsForTheQSOUnderIt;
      function HasShort(Sender: TObject): boolean;
      procedure PlayAsked(Sender: TObject; const aKind: TRecordingKind);
   private
      FPlayedKind: TRecordingKind;
      FPlayedRecord: Int64;
      FHasShort: boolean;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,           (* IntToStr *)
   Types,              (* Point *)
   Forms,              (* TForm, Application *)
   uTestShowOffScreen, (* ShowOffScreen *)
   uLogGrid;

const
   (* THE NUMBERS FROM NY4I'S LOG: a 175 px grid, 29 px rows, 14 QSOs. *)
   GRID_HEIGHT  = 175;
   ROW_HEIGHT   = 29;
   RECORD_COUNT = 14;

type
   (* DoContextPopup is protected: the message handler calls it. *)
   TLogGridAccess = class(TLogGrid);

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

procedure TLogGridFollowsEndTests.PlayAsked(Sender: TObject; const aKind: TRecordingKind);
begin
   FPlayedKind   := aKind;
   FPlayedRecord := (Sender as TLogGrid).SelectedRecord;
end;

function TLogGridFollowsEndTests.HasShort(Sender: TObject): boolean;
begin
   Result := FHasShort;
end;

(* PLAY RECORDING (issue 575): the menu acts on the QSO under the click, and
  there is none where there is no QSO. *)
procedure TLogGridFollowsEndTests.Test_ARightClickIsForTheQSOUnderIt;
var
   form:    TForm;
   grid:    TLogGrid;
   handled: boolean;

   procedure ClickAt(const aX, aY: integer);
   begin
      handled := False;
      TLogGridAccess(grid).DoContextPopup(Point(aX, aY), handled);
   end;

begin
   BeginTest('LogGrid: a right-click selects the QSO under it, and gives no menu where there is none');
   InitWidgetSet;
   form := TForm.CreateNew(nil);
   try
      grid := MakeGrid(form);
      CheckTrue(grid.PopupMenu = nil, 'a grid nobody asked to play from has no menu');
      grid.OnPlayRecording := PlayAsked;
      CheckTrue(grid.PopupMenu <> nil, 'assigning the handler gives it one');
      ShowOffScreen(form);
      grid.TopRow := 1;

      CheckEquals(2, grid.RecordAtPoint(5, grid.CellRect(0, 3).Top + 3), 'the third row is record 2');
      ClickAt(5, grid.CellRect(0, 3).Top + 3);
      CheckFalse(handled, 'the menu opens on a QSO');
      CheckEquals(2, grid.SelectedRecord, 'and that QSO is selected');
      FPlayedRecord := -1;
      grid.PopupMenu.Items[0].Click;
      CheckEquals(2, FPlayedRecord, 'the menu item asks for that QSO');
      CheckTrue(FPlayedKind = rckQso, 'the first item plays the QSO');
      FPlayedRecord := -1;
      CheckFalse(grid.PopupMenu.Items[1].Visible, 'no short version known: Play QSO alone');
      grid.OnOffersOriginalRecording := HasShort;
      FHasShort := True;
      ClickAt(5, grid.CellRect(0, 3).Top + 3);
      CheckTrue(grid.PopupMenu.Items[1].Visible, 'a short version: the original is offered too');
      grid.PopupMenu.Items[1].Click;
      CheckEquals(2, FPlayedRecord, 'the second asks for the same QSO');
      CheckTrue(FPlayedKind = rckOriginal, 'and plays all of the recording');
      FHasShort := False;
      ClickAt(5, grid.CellRect(0, 3).Top + 3);
      CheckFalse(grid.PopupMenu.Items[1].Visible, 'asked again each time the menu opens');

      (* The rows drawn first are not the first records once scrolled. *)
      grid.TopRow := 4;
      ClickAt(5, grid.CellRect(0, 5).Top + 3);
      CheckEquals(4, grid.SelectedRecord, 'a scrolled log: the record, not the row on screen');

      ClickAt(-1, -1);
      CheckFalse(handled, 'the keyboard menu key opens it');
      CheckEquals(4, grid.SelectedRecord, 'for the QSO already selected');

      if grid.RowHeights[0] > 0 then
         begin
         ClickAt(5, 2);
         CheckTrue(handled, 'no menu on the column headings');
         end;

      grid.RecordCount := 1;
      grid.TopRow := 1;
      ClickAt(5, grid.CellRect(0, 1).Bottom + 10);
      CheckTrue(handled, 'no menu below the last QSO');
      grid.RecordCount := 0;
      ClickAt(5, grid.RowHeights[0] + 10);
      CheckTrue(handled, 'no menu in an empty log');
   finally
      form.Free;
   end;
end;

procedure TLogGridFollowsEndTests.RunAllTests;
begin
   Test_AScrollBeforeTheWindowExistsLandsOnTheTrueBottom;
   Test_ARowHeightChangeKeepsTheNewestQSOWhole;
   Test_ARightClickIsForTheQSOUnderIt;
end;

end.
