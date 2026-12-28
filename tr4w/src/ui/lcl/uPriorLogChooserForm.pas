(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
    Public License along with TR4W in  GPL_License.TXT.
If not, see <http://www.gnu.org/licenses/>.
 *)
unit uPriorLogChooserForm;
{$I ..\..\tr4w.inc}

(* WHICH EARLIER CONTEST LOG TO TAKE PROGRAM MESSAGES FROM (issue #461, part
  1). The Memory program function box's second import opens this.

  THE LIST is uMessageImport.ListPriorMessageLogs over the contest folder the
  New Contest dialog scans (uAppPaths.DatabasesDir and ContestDir), without the log that is
  open now, in its order: this contest under this call first. The grid holds
  the words in its own Cells (uMessageImport.PriorMessageLogCell, pure and
  unit tested); the one thing beside it is FFiles, the full path of each data
  row, which the grid has no column for. Browse... chooses any other .db; the
  file dialog starts where it last was, which is the dialog's own behaviour.

  NEXT READS THE CHOSEN LOG HERE, before the window closes
  (ReadMessageImportDatabase, read-only). A log that cannot be read says why
  in a message box and the list stays, so the operator can choose another.
  Only a plan that was read closes the window with OK; the caller then shows
  the same preview as the .cfg import. Cancel and Escape change nothing.

  Captions are assigned in HandleShow from uAppStrings; the .lfm's are
  placeholders (i18n: a caption typed into an .lfm would not be translated). *)

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Grids,
  uMessageImport;    (* TMessageImportPlan -- the plan handed back *)

type
  TfrmPriorLogChooser = class(TForm)
    lblIntro: TLabel;
    grdLogs: TStringGrid;
    lblNone: TLabel;
    btnBrowse: TButton;
    btnNext: TButton;
    btnCancel: TButton;
    procedure HandleShow(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure btnNextClick(Sender: TObject);
    procedure grdLogsDblClick(Sender: TObject);
  private
    (* The full path of data row i + 1 is FFiles[i]. *)
    FFiles: array of string;
    FCurrentLog: string;
    FPlan: TMessageImportPlan;
    FFileName: string;
    procedure FillGrid;
    function TryRead(const aFileName: string): boolean;
  public
    destructor Destroy; override;
  end;

(* CHOOSE AN EARLIER LOG AND READ ITS MESSAGES: True with aPlan (the caller
  owns it) and aFileName when a log was read; False, aPlan nil, when the
  operator cancelled. Writes nothing. *)
function ChoosePriorMessageLog(out aPlan: TMessageImportPlan;
                               out aFileName: string): boolean;

implementation

{$R *.lfm}

uses
  Contnrs,           (* TObjectList -- ListPriorMessageLogs' answer *)
  Dialogs,           (* MessageDlg -- the reason a log cannot be read *)
  uLCLFormHelpers,   (* ShowModalOverWin32Parent *)
  uDialogs,          (* OpenFileDlg -- the LCL TOpenDialog, one place *)
  uAppPaths,         (* DatabasesDir, ContestDir -- the folders logs are kept in *)
  uLogStore,         (* LogStoreFileName -- the log open now *)
  PostUnit,          (* Contest -- the active contest *)
  uSettingsModel,    (* Settings.My.Call *)
  uAppStrings,       (* the words *)
  utils_text,        (* LclText *)
  MainUnit, uAppLogger;          (* logger *)

const
  CHOOSER_COLUMNS: array[0..4] of TPriorLogColumn =
    (plcFile, plcContest, plcCall, plcLastQSO, plcQSOs);

destructor TfrmPriorLogChooser.Destroy;
begin
   FPlan.Free;
   inherited Destroy;
end;

procedure TfrmPriorLogChooser.HandleShow(Sender: TObject);
begin
   Caption := SImportFromLogTitle;
   lblIntro.Caption := SImportFromLogIntro;
   lblNone.Caption := SImportFromLogNone;
   btnBrowse.Caption := SImportFromLogBrowse;
   btnNext.Caption := SImportFromLogNext;
   btnCancel.Caption := SImportCancel;
   FillGrid;
end;

procedure TfrmPriorLogChooser.FillGrid;
var
   logs: TObjectList;
   entry: TPriorMessageLog;
   i: integer;
   c: integer;
begin
   logs := ListPriorMessageLogs([DatabasesDir, ContestDir], FCurrentLog, PostUnit.Contest, Settings.My.Call);
   try
      SetLength(FFiles, logs.Count);
      grdLogs.BeginUpdate;
      try
         grdLogs.ColCount := Length(CHOOSER_COLUMNS);
         grdLogs.RowCount := grdLogs.FixedRows + logs.Count;
         (* The headings are the New Contest dialog's own words for the same
           facts. *)
         grdLogs.Cells[0, 0] := SNewContestFilesFile;
         grdLogs.Cells[1, 0] := SNewContestFilesContest;
         grdLogs.Cells[2, 0] := SNewContestFilesCall;
         grdLogs.Cells[3, 0] := SNewContestFilesLastQSO;
         grdLogs.Cells[4, 0] := SNewContestFilesQSOs;
         for i := 0 to logs.Count - 1 do
            begin
            entry := TPriorMessageLog(logs[i]);
            FFiles[i] := entry.FileName;
            for c := Low(CHOOSER_COLUMNS) to High(CHOOSER_COLUMNS) do
               begin
               grdLogs.Cells[c, grdLogs.FixedRows + i] :=
                  LclText(PriorMessageLogCell(entry, CHOOSER_COLUMNS[c]));
               end;
            end;
      finally
         grdLogs.EndUpdate;
      end;
      grdLogs.AutoSizeColumns;
   finally
      logs.Free;
   end;

   lblNone.Visible := Length(FFiles) = 0;
   btnNext.Enabled := Length(FFiles) > 0;
   if Length(FFiles) > 0 then
      begin
      grdLogs.Row := grdLogs.FixedRows;
      ActiveControl := grdLogs;
      end
   else
      begin
      ActiveControl := btnBrowse;
      end;
end;

(* READ aFileName's MESSAGES. On success the plan is kept for the caller; on
  failure the reason is shown and nothing is kept. *)
function TfrmPriorLogChooser.TryRead(const aFileName: string): boolean;
var
   plan: TMessageImportPlan;
   reason: string;
begin
   Result := ReadMessageImportDatabase(aFileName, plan, reason);
   if not Result then
      begin
      logger.Warn('[MessageImport] %s cannot be imported from: %s', [aFileName, reason]);
      MessageDlg(LclText(UnicodeFormat(SImportFromLogUnreadable,
                                       [ExtractFileName(aFileName), reason])),
                 mtWarning, [mbOK], 0);
      Exit;
      end;
   (* THE COMMON CASE OF AN EARLIER LOG: read, but nothing in it was changed
     by the operator. Said here, and the list stays, rather than an empty
     preview after the window has gone. *)
   if plan.ItemCount = 0 then
      begin
      logger.Info('[MessageImport] %s holds no edited messages', [aFileName]);
      plan.Free;
      MessageDlg(LclText(UnicodeFormat(SImportFromLogNothing, [ExtractFileName(aFileName)])),
                 mtInformation, [mbOK], 0);
      Result := False;
      Exit;
      end;
   FPlan.Free;
   FPlan := plan;
   FFileName := aFileName;
end;

procedure TfrmPriorLogChooser.btnNextClick(Sender: TObject);
var
   index: integer;
begin
   index := grdLogs.Row - grdLogs.FixedRows;
   if (index < 0) or (index >= Length(FFiles)) then
      begin
      Exit;
      end;
   if TryRead(FFiles[index]) then
      begin
      ModalResult := mrOK;
      end;
end;

procedure TfrmPriorLogChooser.grdLogsDblClick(Sender: TObject);
begin
   if btnNext.Enabled then
      begin
      btnNextClick(Sender);
      end;
end;

procedure TfrmPriorLogChooser.btnBrowseClick(Sender: TObject);
var
   fileName: string;
begin
   if not OpenFileDlg(SImportFromLogTitle,
                      SImportFromLogFilter + '|*.db|' +
                      SImportMessagesAllFiles + ' (*)|*',
                      '', fileName, True) then
      begin
      Exit;
      end;
   (* The list leaves the open log out; a browse could still reach it, and
     importing a contest's messages into itself only replaces each with
     itself. Refused, and said why. *)
   if (FCurrentLog <> '') and
      IsSameLogFile(fileName, FCurrentLog) then
      begin
      MessageDlg(LclText(UnicodeFormat(SImportFromLogIsOpen, [ExtractFileName(fileName)])),
                 mtInformation, [mbOK], 0);
      Exit;
      end;
   if TryRead(fileName) then
      begin
      ModalResult := mrOK;
      end;
end;

function ChoosePriorMessageLog(out aPlan: TMessageImportPlan;
                               out aFileName: string): boolean;
var
   form: TfrmPriorLogChooser;
begin
   aPlan := nil;
   aFileName := '';
   form := TfrmPriorLogChooser.Create(Application);
   try
      form.FCurrentLog := LogStoreFileName;
      Result := (ShowModalOverWin32Parent(form) = mrOK) and (form.FPlan <> nil);
      if Result then
         begin
         aPlan := form.FPlan;
         aFileName := form.FFileName;
         form.FPlan := nil;
         end;
   finally
      form.Free;
   end;
end;

end.
