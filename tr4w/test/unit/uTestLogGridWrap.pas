unit uTestLogGridWrap;

(* A LIST IN THE LOG GRID'S QTH COLUMN WRAPS (2026-12-21).

  A POTA contact with a station in four parks is one QSO holding
  'US-1323,US-2343,US-2156,US-3265', and the column grew to fit it (NY4I: "so
  much as to make the display a bit farcical"). His ruling, for POTA only:
  "headed Park, at most two parks wide by default, with the rest wrapping onto
  the next line".

  Three things are pinned:

    - THE SPLITTING, which is pure (uLogGrid.LogListItems, LogListByCount,
      LogListWrapped) and tested with a made-up font of 10 px a character.
    - THE GEOMETRY, on a real grid in a real window: the column's width, the
      height of a row, and both again after a drag, a resize, a scale change,
      the header going and coming back, and a change of contest.
    - THE NEWEST QSO STAYS WHOLE. It is what an operator looks at, and rows of
      different heights are what could push it below the edge. A view scrolled
      back must not be moved.

  No width is written as a number of pixels: each is measured in the grid's own
  font, so the tests hold at any font. How it looks is not judged here. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogGridWrapTests = class(TTestCase)
   protected
      (* aGrid is a TLogGrid; TObject because uLogGrid is used only below. *)
      procedure CheckNewestRowWhole(const aGrid: TObject; const aWhen: string);
      procedure CheckLines(const aGrid: TObject; const aRecord, aLines: integer;
                           const aWhen: string);
      procedure Test_AListIsSplitOnlyAfterAComma;
      procedure Test_LinesOfSoManyItems;
      procedure Test_WrappingTakesAsManyWholeItemsAsFit;
      procedure Test_TheColumnIsTwoItemsWideAndTheRestWrap;
      procedure Test_RowHeightsFollowTheColumnWidth;
      procedure Test_TheParkPointedAt;
      procedure Test_ATallNewestQSOIsWholeAtStartup;
      procedure Test_ATallNewestQSOIsWholeAfterItIsLogged;
      procedure Test_ATallNewestQSOStaysWholeAsTheGridChanges;
      procedure Test_AScrolledBackViewDoesNotMove;
      procedure Test_HeightsFollowTheirRecordsWhenTheHeaderGoes;
      procedure Test_AContestWithNoListIsAsItWas;
      procedure Test_ALoggedQSODoesNotReadTheWholeLog;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Types,           (* IntToStr *)
   Forms,              (* TForm, Application *)
   VC,                 (* LogColumnsType, ColumnsArray, the contest names *)
   PostUnit,           (* Contest *)
   uContestRegistry,   (* ContestHandleOf, TContestHandle, ContestIdentity *)
   utils_text,         (* LclText *)
   uTestShowOffScreen, (* ShowOffScreen *)
   uLogGrid;

const
   GRID_WIDTH  = 900;
   GRID_HEIGHT = 230;
   LINE_HEIGHT = 29;
   ROWS        = 14;

   ONE_PARK   = 'US-1323';
   FOUR_PARKS = 'US-1323,US-2343,US-2156,US-3265';

   (* The two lines FOUR_PARKS is sized to. *)
   FIRST_PAIR  = 'US-1323,US-2343,';
   SECOND_PAIR = 'US-2156,US-3265';

type
   TColumnEnables = array[LogColumnsType] of boolean;

   (* A FONT IN WHICH EVERY CHARACTER IS 10 PX WIDE. *)
   TTenPixelFont = class
   public
      function WidthOf(const aText: string): integer;
   end;

   (* THE LOG: one string of parks to a record, and how much was read of it. *)
   TParkRows = class
   public
      Parks:    array of string;
      RowsRead: integer;
      procedure Fill(const aCount: integer; const aPark: string);
      procedure Add(const aPark: string);
      procedure Fetch(Sender: TObject; const aFirstIndex: Int64;
                      var aRows: array of TLogGridRow);
   end;

   (* Reaches what the LCL calls when a divider is dragged or double-clicked. *)
   TLogGridProbe = class(TLogGrid)
   public
      procedure Drag(const aCol, aWidth: integer);
      procedure DoubleClickDivider(const aCol: integer);
   end;

   (* A FORM, A GRID AND ITS LOG, in a given contest, with three columns shown:
     the callsign, the QTH and the operator. The two globals it changes (the
     contest and which columns are enabled) go back in the destructor. *)
   TWrapRig = class
   private
      FEnables: TColumnEnables;
      FContest: TContestHandle;
   public
      Form: TForm;
      Grid: TLogGridProbe;
      Log:  TParkRows;
      constructor Create(const aContest: ContestType);
      destructor Destroy; override;
      procedure Load;
      procedure ShowIt;
      procedure LogQSO(const aPark: string);
      procedure SetGridHeight(const aHeight: integer);
   end;

const
   (* The QTH column in a TWrapRig grid: after the callsign, before the
     operator, in the order of LogColumnsType. *)
   QTH_COLUMN = 1;

procedure InitWidgetSet;
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;
end;

function TTenPixelFont.WidthOf(const aText: string): integer;
begin
   Result := Length(aText) * 10;
end;

procedure TParkRows.Fill(const aCount: integer; const aPark: string);
var
   i: integer;
begin
   SetLength(Parks, aCount);
   for i := 0 to aCount - 1 do
      begin
      Parks[i] := aPark;
      end;
end;

procedure TParkRows.Add(const aPark: string);
begin
   SetLength(Parks, Length(Parks) + 1);
   Parks[High(Parks)] := aPark;
end;

procedure TParkRows.Fetch(Sender: TObject; const aFirstIndex: Int64;
                          var aRows: array of TLogGridRow);
var
   i:     integer;
   index: Int64;
begin
   for i := Low(aRows) to High(aRows) do
      begin
      index := aFirstIndex + (i - Low(aRows));
      if index > High(Parks) then
         begin
         Break;
         end;
      aRows[i].Text[logColCallsign] := 'W1AW';
      aRows[i].Text[logColQTH]      := Parks[integer(index)];
      aRows[i].Valid := True;
      Inc(RowsRead);
      end;
end;

procedure TLogGridProbe.Drag(const aCol, aWidth: integer);
begin
   ColWidths[aCol] := aWidth;
   HeaderSized(True, aCol);
end;

procedure TLogGridProbe.DoubleClickDivider(const aCol: integer);
begin
   AutoAdjustColumn(aCol);
   HeaderSized(True, aCol);
end;

constructor TWrapRig.Create(const aContest: ContestType);
var
   c: LogColumnsType;
begin
   inherited Create;
   InitWidgetSet;

   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      FEnables[c] := ColumnsArray[c].Enable;
      ColumnsArray[c].Enable := c in [logColCallsign, logColQTH, logColOperator];
      end;
   FContest := PostUnit.Contest;
   PostUnit.Contest := ContestHandleOf(aContest);

   Log := TParkRows.Create;
   Log.Fill(ROWS, ONE_PARK);

   Form := TForm.CreateNew(nil);
   Form.ClientWidth  := GRID_WIDTH;
   Form.ClientHeight := 600;

   Grid := TLogGridProbe.Create(Form);
   Grid.Parent := Form;
   Grid.Sizing := lgsFitAndFill;
   Grid.ShowHeader := True;
   Grid.DefaultRowHeight := LINE_HEIGHT;
   Grid.OnFetchRows := Log.Fetch;
   Grid.BuildColumns;
end;

destructor TWrapRig.Destroy;
var
   c: LogColumnsType;
begin
   (* The grid first: it asks Log for rows until it is gone. *)
   Form.Free;
   Log.Free;
   PostUnit.Contest := FContest;
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      ColumnsArray[c].Enable := FEnables[c];
      end;
   inherited Destroy;
end;

(* The records before the bounds, as at startup -- see uTestLogGridFollowsEnd. *)
procedure TWrapRig.Load;
begin
   Grid.RecordCount := Length(Log.Parks);
   Grid.SetBounds(0, 0, GRID_WIDTH, GRID_HEIGHT);
end;

procedure TWrapRig.ShowIt;
begin
   ShowOffScreen(Form);
end;

(* A CONTACT LOGGED, AS THE PROGRAM DOES IT (logsubs2.ShowRecordsAppendedToLog):
  the count, then the scroll. *)
procedure TWrapRig.LogQSO(const aPark: string);
begin
   Log.Add(aPark);
   Grid.RecordCount := Length(Log.Parks);
   Grid.ScrollToEnd;
   Application.ProcessMessages;
end;

procedure TWrapRig.SetGridHeight(const aHeight: integer);
begin
   Grid.Height := aHeight;
   Application.ProcessMessages;
end;

(* aText and the pad either side, in the grid's own font: the width of a column
  that holds it exactly. *)
function WidthFor(const aGrid: TLogGrid; const aText: string): integer;
begin
   aGrid.Canvas.Font.Assign(aGrid.Font);
   Result := aGrid.Canvas.TextWidth(LclText(aText)) +
             LogCellPad(aGrid.Canvas.TextHeight('Ag')) * 2;
end;

function LargerOf(const aFirst, aSecond: integer): integer;
begin
   Result := aFirst;
   if aSecond > Result then
      begin
      Result := aSecond;
      end;
end;

function Joined(const aLines: TLogListLines): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aLines) do
      begin
      if i > 0 then
         begin
         Result := Result + '|';
         end;
      Result := Result + aLines[i];
      end;
end;

function RowOfRecord(const aGrid: TLogGrid; const aRecord: integer): integer;
begin
   Result := aGrid.FixedRows + aRecord;
end;

(* THE NEWEST ROW IS ENTIRELY INSIDE THE CLIENT AREA, AND BELOW THE HEADER. *)
procedure TLogGridWrapTests.CheckNewestRowWhole(const aGrid: TObject;
                                                const aWhen: string);
var
   grid:   TLogGrid;
   last:   integer;
   header: integer;
begin
   grid := aGrid as TLogGrid;
   last := grid.RowCount - 1;
   header := 0;
   if grid.FixedRows > 0 then
      begin
      header := grid.RowHeights[0];
      end;
   CheckTrue(grid.CellRect(0, last).Bottom <= grid.ClientHeight,
             aWhen + ': the newest row ends inside the client (bottom ' +
             IntToStr(grid.CellRect(0, last).Bottom) + ', client ' +
             IntToStr(grid.ClientHeight) + ', top row ' +
             IntToStr(grid.TopRow) + ')');
   CheckTrue(grid.CellRect(0, last).Top >= header,
             aWhen + ': the newest row is on screen, below the header');
end;

procedure TLogGridWrapTests.CheckLines(const aGrid: TObject;
                                       const aRecord, aLines: integer;
                                       const aWhen: string);
var
   grid: TLogGrid;
begin
   grid := aGrid as TLogGrid;
   CheckEquals(aLines * grid.DefaultRowHeight,
               grid.RowHeights[RowOfRecord(grid, aRecord)],
               aWhen + ': record ' + IntToStr(aRecord) + ' is ' +
               IntToStr(aLines) + ' line(s) tall');
end;

procedure TLogGridWrapTests.Test_AListIsSplitOnlyAfterAComma;
begin
   BeginTest('LogGridWrap: a list is split after its commas and nowhere else');
   CheckEquals('US-1323,|US-2343', Joined(LogListItems('US-1323,US-2343')),
               'each item keeps the comma after it');
   CheckEquals('US-4562@US-CA,|US-1', Joined(LogListItems('US-4562@US-CA,US-1')),
               'a park with its state is one item');
   CheckEquals(ONE_PARK, Joined(LogListItems(ONE_PARK)), 'one item');
   CheckEquals(1, Length(LogListItems('')), 'an empty list is one line');
   CheckEquals('', Joined(LogListItems('')), 'and that line is empty');
   CheckEquals('US-1,', Joined(LogListItems('US-1,')),
               'a comma at the end starts no empty line');
end;

procedure TLogGridWrapTests.Test_LinesOfSoManyItems;
begin
   BeginTest('LogGridWrap: so many items to a line');
   CheckEquals(FIRST_PAIR + '|' + SECOND_PAIR, Joined(LogListByCount(FOUR_PARKS, 2)),
               'four parks, two to a line');
   CheckEquals('A,B,|C', Joined(LogListByCount('A,B,C', 2)), 'three, two to a line');
   CheckEquals('A,|B,|C', Joined(LogListByCount('A,B,C', 1)), 'one to a line');
   CheckEquals('A', Joined(LogListByCount('A', 2)), 'one item is one line');
end;

procedure TLogGridWrapTests.Test_WrappingTakesAsManyWholeItemsAsFit;
var
   font: TTenPixelFont;
begin
   BeginTest('LogGridWrap: a line takes as many whole items as fit, and at least one');
   font := TTenPixelFont.Create;
   try
      (* 'US-1323,US-2343,' is 16 characters: 160 px. *)
      CheckEquals(FIRST_PAIR + '|' + SECOND_PAIR,
                  Joined(LogListWrapped(FOUR_PARKS, 160, font.WidthOf)),
                  'exactly wide enough for two');
      CheckEquals('US-1323,|US-2343,|US-2156,|US-3265',
                  Joined(LogListWrapped(FOUR_PARKS, 149, font.WidthOf)),
                  'one pixel too narrow for any two');
      CheckEquals(FOUR_PARKS, Joined(LogListWrapped(FOUR_PARKS, 310, font.WidthOf)),
                  'a wide column holds all four on one line');
      CheckEquals('US-1323,US-2343,US-2156,|US-3265',
                  Joined(LogListWrapped(FOUR_PARKS, 309, font.WidthOf)),
                  'and three when it is a pixel short');
      CheckEquals('US-4562@US-CA,|US-1',
                  Joined(LogListWrapped('US-4562@US-CA,US-1', 50, font.WidthOf)),
                  'an item too wide for the column has a line to itself, unbroken');
      CheckEquals('A,|B', Joined(LogListWrapped('A,B', -5, font.WidthOf)),
                  'a column with no room at all still ends');
      CheckEquals(ONE_PARK, Joined(LogListWrapped(ONE_PARK, 10, font.WidthOf)),
                  'one item is one line');
   finally
      font.Free;
   end;
end;

procedure TLogGridWrapTests.Test_TheColumnIsTwoItemsWideAndTheRestWrap;
var
   rig:  TWrapRig;
   pair: integer;
begin
   BeginTest('LogGridWrap: the column is two parks wide and a 4-fer is two lines tall');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[5] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;

      pair := LargerOf(WidthFor(rig.Grid, FIRST_PAIR), WidthFor(rig.Grid, SECOND_PAIR));
      CheckEquals(pair, rig.Grid.ColWidths[QTH_COLUMN],
                  'exactly two parks wide, in a grid with room for far more');
      CheckLines(rig.Grid, 5, 2, 'the 4-fer');
      CheckLines(rig.Grid, 4, 1, 'the QSO before it');
      CheckLines(rig.Grid, 6, 1, 'the QSO after it');

      (* A double-click on the divider keeps to the same rule: two parks and a
        few pixels of air, never the whole list. *)
      rig.Grid.DoubleClickDivider(QTH_COLUMN);
      CheckTrue(rig.Grid.ColWidths[QTH_COLUMN] >= pair, 'a double-click shows two parks');
      CheckTrue(rig.Grid.ColWidths[QTH_COLUMN] < WidthFor(rig.Grid, FOUR_PARKS),
                'and not all four');
      CheckLines(rig.Grid, 5, 2, 'after the double-click');
   finally
      rig.Free;
   end;
end;

(* Issue 515: FOUR_PARKS is two lines of two. *)
procedure TLogGridWrapTests.Test_TheParkPointedAt;
var
   rig:  TWrapRig;
   cell: Types.TRect;
   line: integer;
begin
   BeginTest('LogGridWrap: the one park the mouse is on');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[0] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      rig.Grid.TopRow := rig.Grid.FixedRows;
      cell := rig.Grid.CellRect(QTH_COLUMN, RowOfRecord(rig.Grid, 0));
      line := rig.Grid.DefaultRowHeight;
      CheckEquals('US-1323', rig.Grid.ParkAtPoint(cell.Left + 12, cell.Top + 3), 'the first');
      CheckEquals('US-2343', rig.Grid.ParkAtPoint(cell.Right - 16, cell.Top + 3), 'beside it');
      CheckEquals('US-2156', rig.Grid.ParkAtPoint(cell.Left + 12, cell.Top + line + 3),
                  'on the second line');
      CheckEquals('US-3265', rig.Grid.ParkAtPoint(cell.Right - 20, cell.Top + line + 3),
                  'and beside that');
      CheckEquals('', rig.Grid.ParkAtPoint(cell.Left - 5, cell.Top + 3), 'not in another column');
      CheckEquals('', rig.Grid.ParkAtPoint(cell.Left + 12, 2), 'nor in the heading');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.Test_RowHeightsFollowTheColumnWidth;
var
   rig:  TWrapRig;
   wide: integer;
begin
   BeginTest('LogGridWrap: dragging the column re-wraps the lists');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[2] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      CheckLines(rig.Grid, 2, 2, 'as fitted');

      (* As narrow as it goes: its own heading, which is one park at most. *)
      rig.Grid.Drag(QTH_COLUMN, 1);
      CheckEquals(WidthFor(rig.Grid, ContestIdentity(PostUnit.Contest).QTHColumnHeading),
                  rig.Grid.ColWidths[QTH_COLUMN],
                  'no narrower than the heading the contest states');
      CheckLines(rig.Grid, 2, 4, 'narrowed to the heading');
      CheckLines(rig.Grid, 3, 1, 'a QSO with one park, narrowed');

      wide := WidthFor(rig.Grid, FOUR_PARKS);
      rig.Grid.Drag(QTH_COLUMN, wide);
      CheckEquals(wide, rig.Grid.ColWidths[QTH_COLUMN], 'the dragged width is kept');
      CheckLines(rig.Grid, 2, 1, 'wide enough for all four');

      rig.LogQSO(ONE_PARK);
      CheckEquals(wide, rig.Grid.ColWidths[QTH_COLUMN], 'and kept after a QSO');
   finally
      rig.Free;
   end;
end;

(* The path of uTestLogGridFollowsEnd's defect: the log is loaded and scrolled
  before the grid has a window, so before anything can be measured. *)
procedure TLogGridWrapTests.Test_ATallNewestQSOIsWholeAtStartup;
var
   rig: TWrapRig;
begin
   BeginTest('LogGridWrap: a 4-fer that is the last QSO of the log is whole at startup');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[ROWS - 1] := FOUR_PARKS;
      rig.Load;
      CheckFalse(rig.Grid.HandleAllocated, 'the grid has no window yet');
      rig.Grid.ScrollToEnd;
      rig.ShowIt;
      CheckLines(rig.Grid, ROWS - 1, 2, 'after the show');
      CheckNewestRowWhole(rig.Grid, 'after the show');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.Test_ATallNewestQSOIsWholeAfterItIsLogged;
var
   rig: TWrapRig;
begin
   BeginTest('LogGridWrap: a 4-fer logged at the bottom of a full view shows all its lines');
   rig := TWrapRig.Create(POTA);
   try
      rig.Load;
      rig.ShowIt;
      rig.Grid.ScrollToEnd;
      CheckTrue(rig.Grid.TopRow > rig.Grid.FixedRows, 'the view is full and scrolled');

      rig.LogQSO(FOUR_PARKS);
      CheckLines(rig.Grid, ROWS, 2, 'the 4-fer');
      CheckNewestRowWhole(rig.Grid, 'after the 4-fer');

      rig.LogQSO(ONE_PARK);
      CheckLines(rig.Grid, ROWS, 2, 'the 4-fer, one QSO later');
      CheckLines(rig.Grid, ROWS + 1, 1, 'the QSO after it');
      CheckNewestRowWhole(rig.Grid, 'after the next QSO');

      rig.LogQSO(FOUR_PARKS);
      rig.LogQSO(FOUR_PARKS);
      CheckNewestRowWhole(rig.Grid, 'after two 4-fers in a row');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.Test_ATallNewestQSOStaysWholeAsTheGridChanges;
var
   rig:  TWrapRig;
   last: integer;
begin
   BeginTest('LogGridWrap: a tall newest QSO stays whole after a resize, a drag and a scale step');
   rig := TWrapRig.Create(POTA);
   try
      last := ROWS - 1;
      rig.Log.Parks[last]     := FOUR_PARKS;
      rig.Log.Parks[last - 1] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      rig.Grid.ScrollToEnd;
      CheckNewestRowWhole(rig.Grid, 'to begin with');

      rig.SetGridHeight(GRID_HEIGHT - 40);
      CheckNewestRowWhole(rig.Grid, 'after a shorter window');
      rig.SetGridHeight(GRID_HEIGHT + 25);
      CheckNewestRowWhole(rig.Grid, 'after a taller window');

      (* Two rows of four lines each now: the bottom moves a long way. *)
      rig.Grid.Drag(QTH_COLUMN, 1);
      CheckLines(rig.Grid, last, 4, 'after the column was narrowed');
      CheckNewestRowWhole(rig.Grid, 'after the column was narrowed');

      rig.Grid.Drag(QTH_COLUMN, WidthFor(rig.Grid, FIRST_PAIR));
      CheckLines(rig.Grid, last, 2, 'after the column was widened');
      CheckNewestRowWhole(rig.Grid, 'after the column was widened');

      rig.Grid.ApplyRowHeight(LINE_HEIGHT + 6);
      CheckEquals(LINE_HEIGHT + 6, rig.Grid.DefaultRowHeight, 'the new height is applied');
      CheckLines(rig.Grid, last, 2, 'after a scale step up');
      CheckNewestRowWhole(rig.Grid, 'after a scale step up');
      rig.Grid.ApplyRowHeight(LINE_HEIGHT);
      CheckLines(rig.Grid, last, 2, 'after a scale step down');
      CheckNewestRowWhole(rig.Grid, 'after a scale step down');

      (* As Log Search does it: the property, not ApplyRowHeight. The LCL's own
        setter would put the row back to one line. *)
      rig.Grid.DefaultRowHeight := LINE_HEIGHT + 4;
      CheckLines(rig.Grid, last, 2, 'after the height was assigned');
      CheckNewestRowWhole(rig.Grid, 'after the height was assigned');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.Test_AScrolledBackViewDoesNotMove;
var
   rig: TWrapRig;
   i:   integer;
begin
   BeginTest('LogGridWrap: a view scrolled back keeps its place');
   rig := TWrapRig.Create(POTA);
   try
      (* Lists above, inside and below the view, so a change of heights moves
        every one of them. *)
      for i := 0 to ROWS - 1 do
         begin
         if Odd(i) then
            begin
            rig.Log.Parks[i] := FOUR_PARKS;
            end;
         end;
      rig.Load;
      rig.ShowIt;
      rig.Grid.TopRow := 3;
      CheckEquals(3, rig.Grid.TopRow, 'scrolled back');

      rig.Grid.Drag(QTH_COLUMN, 1);
      CheckEquals(3, rig.Grid.TopRow, 'after the column was narrowed');
      rig.Grid.Drag(QTH_COLUMN, WidthFor(rig.Grid, FIRST_PAIR));
      CheckEquals(3, rig.Grid.TopRow, 'after the column was widened');
      rig.Grid.ApplyRowHeight(LINE_HEIGHT + 6);
      CheckEquals(3, rig.Grid.TopRow, 'after a scale step');
      rig.SetGridHeight(GRID_HEIGHT - 20);
      CheckEquals(3, rig.Grid.TopRow, 'after a resize');

      (* The count alone, without the program's ScrollToEnd: a log that grew
        under a window nobody asked to scroll. *)
      rig.Log.Add(FOUR_PARKS);
      rig.Grid.RecordCount := Length(rig.Log.Parks);
      Application.ProcessMessages;
      CheckEquals(3, rig.Grid.TopRow, 'after the log grew');
      CheckLines(rig.Grid, ROWS, 2, 'the new QSO, out of view');

      rig.Grid.Reload;
      CheckEquals(3, rig.Grid.TopRow, 'after a reload');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.Test_HeightsFollowTheirRecordsWhenTheHeaderGoes;
var
   rig: TWrapRig;
begin
   BeginTest('LogGridWrap: each height stays with its QSO when the header goes and comes back');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[4]        := FOUR_PARKS;
      rig.Log.Parks[ROWS - 1] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      rig.Grid.ScrollToEnd;

      rig.Grid.ShowHeader := False;
      CheckEquals(ROWS, rig.Grid.RowCount, 'no header row');
      CheckLines(rig.Grid, 3, 1, 'no header');
      CheckLines(rig.Grid, 4, 2, 'no header');
      CheckLines(rig.Grid, 5, 1, 'no header');
      CheckLines(rig.Grid, ROWS - 1, 2, 'no header');
      CheckNewestRowWhole(rig.Grid, 'no header');

      rig.Grid.ShowHeader := True;
      CheckEquals(rig.Grid.DefaultRowHeight, rig.Grid.RowHeights[0],
                  'the header is one line tall');
      CheckLines(rig.Grid, 3, 1, 'the header back');
      CheckLines(rig.Grid, 4, 2, 'the header back');
      CheckLines(rig.Grid, 5, 1, 'the header back');
      CheckLines(rig.Grid, ROWS - 1, 2, 'the header back');
      CheckNewestRowWhole(rig.Grid, 'the header back');
   finally
      rig.Free;
   end;
end;

(* A CONTEST THAT STATES NO LIST: the same text in the same column is one line,
  and the column is sized to all of it -- what every contest but POTA shows. *)
procedure TLogGridWrapTests.Test_AContestWithNoListIsAsItWas;
var
   rig: TWrapRig;
   i:   integer;
begin
   BeginTest('LogGridWrap: a contest that states no list has uniform rows and a column that fits the text');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Parks[ROWS - 1] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      rig.Grid.ScrollToEnd;
      CheckLines(rig.Grid, ROWS - 1, 2, 'in POTA');

      PostUnit.Contest := ContestHandleOf(FLORIDAQSOPARTY);
      rig.Grid.BuildColumns;
      for i := 0 to rig.Grid.RowCount - 1 do
         begin
         CheckEquals(rig.Grid.DefaultRowHeight, rig.Grid.RowHeights[i],
                     'row ' + IntToStr(i) + ' is one line tall');
         end;
      CheckTrue(rig.Grid.ColWidths[QTH_COLUMN] >= WidthFor(rig.Grid, FOUR_PARKS),
                'the column holds the whole text');
      CheckNewestRowWhole(rig.Grid, 'in the other contest');

      rig.LogQSO(FOUR_PARKS);
      CheckLines(rig.Grid, ROWS, 1, 'a QSO logged in the other contest');
      CheckNewestRowWhole(rig.Grid, 'after that QSO');

      rig.Grid.Drag(QTH_COLUMN, 1);
      CheckEquals(WidthFor(rig.Grid, ContestIdentity(PostUnit.Contest).QTHColumnHeading),
                  rig.Grid.ColWidths[QTH_COLUMN], 'the heading is that contest''s');
      CheckLines(rig.Grid, ROWS, 1, 'narrowed in the other contest');

      PostUnit.Contest := ContestHandleOf(POTA);
      rig.Grid.BuildColumns;
      CheckLines(rig.Grid, ROWS, 4, 'back in POTA, at the narrowed width');
   finally
      rig.Free;
   end;
end;

(* Every record is read when a list contest's log is loaded (ReadListTexts says
  why); a logged QSO must not repeat that. *)
procedure TLogGridWrapTests.Test_ALoggedQSODoesNotReadTheWholeLog;
var
   rig: TWrapRig;
begin
   BeginTest('LogGridWrap: a logged QSO reads the end of the log, not all of it');
   rig := TWrapRig.Create(POTA);
   try
      rig.Log.Fill(3000, ONE_PARK);
      rig.Log.Parks[10] := FOUR_PARKS;
      rig.Load;
      rig.ShowIt;
      rig.Grid.ScrollToEnd;
      Application.ProcessMessages;
      CheckLines(rig.Grid, 10, 2, 'a list far above the view');

      rig.Log.RowsRead := 0;
      rig.LogQSO(FOUR_PARKS);
      CheckTrue(rig.Log.RowsRead <= 200,
                'one QSO read ' + IntToStr(rig.Log.RowsRead) + ' rows of 3001');
      CheckLines(rig.Grid, 10, 2, 'and the list above the view is still tall');
      CheckLines(rig.Grid, 3000, 2, 'the new 4-fer');
      CheckNewestRowWhole(rig.Grid, 'the new 4-fer');

      rig.Log.RowsRead := 0;
      rig.Grid.Drag(QTH_COLUMN, 1);
      CheckEquals(0, rig.Log.RowsRead, 'a drag reads nothing');
   finally
      rig.Free;
   end;
end;

procedure TLogGridWrapTests.RunAllTests;
begin
   Test_AListIsSplitOnlyAfterAComma;
   Test_LinesOfSoManyItems;
   Test_WrappingTakesAsManyWholeItemsAsFit;
   Test_TheColumnIsTwoItemsWideAndTheRestWrap;
   Test_RowHeightsFollowTheColumnWidth;
   Test_TheParkPointedAt;
   Test_ATallNewestQSOIsWholeAtStartup;
   Test_ATallNewestQSOIsWholeAfterItIsLogged;
   Test_ATallNewestQSOStaysWholeAsTheGridChanges;
   Test_AScrolledBackViewDoesNotMove;
   Test_HeightsFollowTheirRecordsWhenTheHeaderGoes;
   Test_AContestWithNoListIsAsItWas;
   Test_ALoggedQSODoesNotReadTheWholeLog;
end;

end.
