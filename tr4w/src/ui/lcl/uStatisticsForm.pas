unit uStatisticsForm;

(* THE STATISTICS WINDOW (issue 184). A tool window on the Windows menu, one tab per
   statistic. The first tab: how many contacts each operator has.

   It only shows what uOperatorStats keeps; it reads no log. The timer is there because
   the last hour moves on without a QSO, and it also brings in a new QSO within a second. *)

{$I ..\..\tr4w.inc}

interface

uses
   Classes, LCLType, Forms, Controls, ComCtrls, ExtCtrls, Grids,
   uOperatorStats;

const
   (* The columns of grdOperators. *)
   STATS_COL_OPERATOR  = 0;
   STATS_COL_QSOS      = 1;
   STATS_COL_LAST_HOUR = 2;

type
   TfrmStatistics = class(TForm)
      pgcStatistics: TPageControl;
      tabOperators: TTabSheet;
      grdOperators: TStringGrid;
      tmrRefresh: TTimer;
      procedure HandleCreate(Sender: TObject);
      procedure HandleShow(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure HandleMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
                              X, Y: integer);
      procedure RefreshTick(Sender: TObject);
   public
      (* aNow is UTC. *)
      procedure ShowOperators(const aStats: TOperatorStats; const aNow: TDateTime);
   end;

var
   TR4WStatisticsForm: TfrmStatistics = nil;

procedure CreateTR4WStatisticsWindow;

implementation

{$R *.lfm}

uses
   VC,                 (* tw_STATISTICSWINDOW_INDEX *)
   MainUnit,           (* CloseTR4WWindow, FrmSetFocus *)
   SysUtils,
   uAppStrings,
   uOperatorList,
   uSpotAge,           (* UTCNow *)
   uLCLFormHelpers;    (* LeaveFormUnowned, FillGridFromColumn *)

(* The grid repaints a cell that is given its own text again, so ask first. *)
procedure SetCell(const aGrid: TStringGrid; const aCol, aRow: integer; const aText: string);
var
   text: AnsiString;
begin
   text := UTF8Encode(aText);
   if aGrid.Cells[aCol, aRow] <> text then
      begin
      aGrid.Cells[aCol, aRow] := text;
      end;
end;

procedure TfrmStatistics.HandleCreate(Sender: TObject);
const
   OPERATOR_MIN_WIDTH = 80;
begin
   Caption := UTF8Encode(SStatisticsWindowTitle);
   tabOperators.Caption := UTF8Encode(SStatisticsOperators);
   grdOperators.Columns[STATS_COL_OPERATOR].Title.Caption := UTF8Encode(SContestValuesOperator);
   grdOperators.Columns[STATS_COL_QSOS].Title.Caption := UTF8Encode(SNewContestFilesQSOs);
   grdOperators.Columns[STATS_COL_LAST_HOUR].Title.Caption := UTF8Encode(SStatisticsLastHour);
   FillGridFromColumn(grdOperators, STATS_COL_OPERATOR, OPERATOR_MIN_WIDTH);
end;

procedure TfrmStatistics.HandleShow(Sender: TObject);
begin
   RefreshTick(Sender);
   tmrRefresh.Enabled := True;
end;

procedure TfrmStatistics.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   (* HIDE, NOT FREE, as every tool window: CloseTR4WWindow owns the lifetime. *)
   CloseAction := caHide;
   tmrRefresh.Enabled := False;
   CloseTR4WWindow(tw_STATISTICSWINDOW_INDEX);
end;

procedure TfrmStatistics.HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end;
end;

(* Nothing is typed here: a click gives the keyboard back to the entry fields. *)
procedure TfrmStatistics.HandleMouseUp(Sender: TObject; Button: TMouseButton;
   Shift: TShiftState; X, Y: integer);
begin
   FrmSetFocus;
end;

procedure TfrmStatistics.RefreshTick(Sender: TObject);
begin
   ShowOperators(LogOperatorStats, UTCNow);
end;

procedure TfrmStatistics.ShowOperators(const aStats: TOperatorStats; const aNow: TDateTime);
var
   lastHour: TOperatorTally;
   names: TOperatorNames;
   i, row: integer;
begin
   lastHour := TOperatorTally.Create;
   try
      aStats.CountLastHour(aNow, lastHour);
      names := aStats.All.Ordered;
      grdOperators.RowCount := grdOperators.FixedRows + Length(names);
      for i := 0 to High(names) do
         begin
         row := grdOperators.FixedRows + i;
         SetCell(grdOperators, STATS_COL_OPERATOR, row, names[i]);
         SetCell(grdOperators, STATS_COL_QSOS, row,
                 UnicodeFormat('%d', [aStats.All.ContactsOf(names[i])]));
         SetCell(grdOperators, STATS_COL_LAST_HOUR, row,
                 UnicodeFormat('%d', [lastHour.ContactsOf(names[i])]));
         end;
   finally
      lastHour.Free;
   end;
end;

procedure CreateTR4WStatisticsWindow;
begin
   if TR4WStatisticsForm = nil then
      begin
      TR4WStatisticsForm := TfrmStatistics.Create(Application);
      end;
   LeaveFormUnowned(TR4WStatisticsForm);
end;

end.
