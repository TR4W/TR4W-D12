(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.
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
unit uRestoreLogForm;
{$I tr4w.inc}

(* RESTORE A CONTEST LOG FROM A BACKUP (issue 242, NY4I 2027-01-01).

  Opened by Restore... on the New Contest window. The operator picks the log and
  one of its backups, or Browse for a file kept elsewhere. What a backup is,
  the checks and the restore itself are uLogRestore's, behind
  uLogStore.LogStoreRestoreLog; the words are uRestoreChoice's.

  THE FOLDERS ARE READ ON A THREAD: the backup copy folder can be a network
  share that is not there, which Windows takes many seconds to say. The thread
  frees itself, and tells the window only while the window still listens: the
  listener is written and called on the main thread alone.

  Captions are assigned in HandleShow from uAppStrings; the .lfm's are
  placeholders. *)

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Grids, Dialogs,
  uLogRestore;

type
  TRestoreScan = class;
  TRestoreScanDone = procedure(aScan: TRestoreScan) of object;

  (* What the folders hold, for one log. Its results belong to it; a listener
    that wants them takes them. *)
  TRestoreScan = class(TThread)
  private
    FLogFile: string;
    FBackupDir: string;
    FDestination: string;
    FListener: TRestoreScanDone;
    procedure Report(Sender: TObject);
  protected
    procedure Execute; override;
  public
    Names: TRestoreNameList;          (* every log with a backup, by base name *)
    Backups: TRestoreCandidateList;   (* aLogFile's *)
    LogThere: boolean;
    LogRead: boolean;
    LogQSOs: integer;
    constructor Create(const aLogFile, aBackupDir, aDestination: string;
                       aListener: TRestoreScanDone);
    destructor Destroy; override;
    (* Nobody is told. Main thread only. *)
    procedure StopListening;
    property LogFile: string read FLogFile;
  end;

  TfrmRestoreLog = class(TForm)
    lblLog: TLabel;
    cboLogs: TComboBox;
    grdBackups: TStringGrid;
    lblDetail: TLabel;
    btnBrowse: TButton;
    btnRestore: TButton;
    btnCancel: TButton;
    procedure HandleShow(Sender: TObject);
    procedure cboLogsChange(Sender: TObject);
    procedure grdBackupsSelection(Sender: TObject; aCol, aRow: Integer);
    procedure grdBackupsGetCellHint(Sender: TObject; ACol, ARow: Integer;
                                    var HintText: AnsiString);
    procedure btnBrowseClick(Sender: TObject);
    procedure btnRestoreClick(Sender: TObject);
  private
    FScan: TRestoreScan;              (* nil unless one is under way *)
    FLogs: TRestoreNameList;          (* full paths, one for each line of cboLogs *)
    FBackups: TRestoreCandidateList;
    FLogThere: boolean;
    FLogRead: boolean;
    FLogQSOs: integer;
    FRestored: string;
    FBackupDir: string;
    FDestination: string;
    FLostLogDir: string;
    procedure ScanDone(aScan: TRestoreScan);
    procedure StopScan;
    procedure ShowBackups;
    procedure ShowDetail;
    function  ChosenLog: string;
    function  ChosenBackup: TRestoreCandidate;
    function  Reference: string;
    procedure AddLog(const aPath: string);
  public
    constructor Create(aOwner: TComponent); override;
    destructor Destroy; override;
    (* aLogs: the logs to offer. aFirst: the one to begin with, '' for the
      first. aLostLogDir: where a log known by its backups alone goes. *)
    procedure SetUp(const aLogs: array of string; const aFirst, aBackupDir,
                    aDestination, aLostLogDir: string);
    procedure Scan;
    property Restored: string read FRestored;
  end;

(* The whole command. True with aRestored when a log was restored. *)
function RestoreALog(const aLogs: array of string; const aFirst: string;
                     out aRestored: string): boolean;

implementation

{$R *.lfm}

uses
  uRestoreChoice,    (* the words, and the contest and callsign rule *)
  uLogFileFacts,     (* ReadLogFileFacts *)
  uLogStore,         (* LogStoreRestoreLog, LogStoreFileName *)
  uAppPaths,         (* BackupDir, DatabasesDir *)
  uTR4WConfigFile,   (* StartupBackupDestination *)
  uRadioConfigApply, (* TR4WConfigFileName *)
  uOpenLogRelaunch,  (* IsSameLogFile *)
  uLatestContest,    (* LatestContestLastQSOText *)
  uLCLFormHelpers,   (* ShowModalOverWin32Parent *)
  uAppStrings,
  utils_text,        (* LclText *)
  uAppLogger;

const
   COL_LASTQSO = 0;
   COL_QSOS    = 1;
   COL_BACKUP  = 2;
   COL_PLACE   = 3;
   COL_STATUS  = 4;

(* ---------------------------------------------------------------------------
  the scan
  --------------------------------------------------------------------------- *)

constructor TRestoreScan.Create(const aLogFile, aBackupDir, aDestination: string;
                                aListener: TRestoreScanDone);
begin
   inherited Create(True);
   FLogFile        := aLogFile;
   FBackupDir      := aBackupDir;
   FDestination    := aDestination;
   FListener       := aListener;
   Names           := TRestoreNameList.Create;
   OnTerminate     := Report;
   FreeOnTerminate := True;
end;

destructor TRestoreScan.Destroy;
begin
   FreeAndNil(Backups);
   FreeAndNil(Names);
   inherited Destroy;
end;

procedure TRestoreScan.StopListening;
begin
   FListener := nil;
end;

(* OnTerminate: the RTL raises it on the main thread. *)
procedure TRestoreScan.Report(Sender: TObject);
begin
   if Assigned(FListener) then
      begin
      FListener(Self);
      end;
end;

procedure TRestoreScan.Execute;
var
   facts: TLogFileFacts;
   why: string;
begin
   try
      AddBackedUpLogNames(FBackupDir, Names);
      if FDestination <> '' then
         begin
         AddBackedUpLogNames(FDestination, Names);
         end;
      if FLogFile <> '' then
         begin
         LogThere := FileExists(FLogFile);
         facts := ReadLogFileFacts(FLogFile, why);
         try
            LogRead := facts <> nil;
            if LogRead then
               begin
               LogQSOs := facts.QSOCount;
               end;
         finally
            facts.Free;
         end;
         Backups := ListRestoreCandidates(FLogFile, FBackupDir, FDestination);
         end;
   except
      on E: Exception do
         begin
         logger.Error('[Restore] the backups could not be listed: %s', [E.Message]);
         end;
   end;
   if Backups = nil then
      begin
      Backups := TRestoreCandidateList.Create(True);
      end;
end;

(* ---------------------------------------------------------------------------
  the window
  --------------------------------------------------------------------------- *)

constructor TfrmRestoreLog.Create(aOwner: TComponent);
begin
   FLogs := TRestoreNameList.Create;
   inherited Create(aOwner);
end;

(* THE NAME FIRST: the folder in front of it pushed the name, the part that
  tells two logs apart, out of the box. *)
procedure TfrmRestoreLog.AddLog(const aPath: string);
begin
   FLogs.Add(aPath);
   cboLogs.Items.Add(UTF8Encode(ExtractFileName(aPath) + '   (' +
                                ExcludeTrailingPathDelimiter(ExtractFilePath(aPath)) + ')'));
end;

destructor TfrmRestoreLog.Destroy;
begin
   StopScan;
   FreeAndNil(FLogs);
   FreeAndNil(FBackups);
   inherited Destroy;
end;

procedure TfrmRestoreLog.SetUp(const aLogs: array of string; const aFirst, aBackupDir,
                               aDestination, aLostLogDir: string);
var
   i: integer;
begin
   FBackupDir   := aBackupDir;
   FDestination := aDestination;
   FLostLogDir  := IncludeTrailingPathDelimiter(aLostLogDir);
   cboLogs.Items.Clear;
   FLogs.Clear;
   for i := Low(aLogs) to High(aLogs) do
      begin
      AddLog(aLogs[i]);
      if IsSameLogFile(aLogs[i], aFirst) then
         begin
         cboLogs.ItemIndex := cboLogs.Items.Count - 1;
         end;
      end;
   if (cboLogs.ItemIndex < 0) and (cboLogs.Items.Count > 0) then
      begin
      cboLogs.ItemIndex := 0;
      end;
end;

procedure TfrmRestoreLog.HandleShow(Sender: TObject);
begin
   Caption            := LclText(SRestoreTitle);
   lblLog.Caption     := LclText(SRestoreWhichLog);
   btnBrowse.Caption  := LclText(SImportFromLogBrowse);
   btnRestore.Caption := LclText(SRestoreDoIt);
   btnCancel.Caption  := LclText(SImportCancel);
   grdBackups.Cells[COL_LASTQSO, 0] := UTF8Encode(SNewContestFilesLastQSO);
   grdBackups.Cells[COL_QSOS, 0]    := UTF8Encode(SNewContestFilesQSOs);
   grdBackups.Cells[COL_BACKUP, 0]  := UTF8Encode(SRestoreColBackup);
   grdBackups.Cells[COL_PLACE, 0]   := UTF8Encode(SRestoreColPlace);
   grdBackups.Cells[COL_STATUS, 0]  := UTF8Encode(SRestoreColStatus);
   PutDefaultButtonLast(btnRestore, btnCancel);
   Scan;
end;

function TfrmRestoreLog.ChosenLog: string;
begin
   Result := '';
   if cboLogs.ItemIndex >= 0 then
      begin
      Result := FLogs[cboLogs.ItemIndex];
      end;
end;

function TfrmRestoreLog.ChosenBackup: TRestoreCandidate;
var
   i: integer;
begin
   Result := nil;
   i := grdBackups.Row - grdBackups.FixedRows;
   if (FBackups <> nil) and (i >= 0) and (i < FBackups.Count) then
      begin
      Result := FBackups[i];
      end;
end;

(* A listed backup that says which contest this log is, for a log that cannot. *)
function TfrmRestoreLog.Reference: string;
var
   i: integer;
begin
   Result := '';
   if FBackups = nil then
      begin
      Exit;
      end;
   for i := FBackups.Count - 1 downto 0 do
      begin
      if (FBackups[i].Place <> rbpPicked) and
         FBackups[i].Readable and
         (FBackups[i].ContestToken <> '') then
         begin
         Result := FBackups[i].Path;
         end;
      end;
end;

procedure TfrmRestoreLog.StopScan;
begin
   if FScan <> nil then
      begin
      FScan.StopListening;
      FScan := nil;
      end;
end;

procedure TfrmRestoreLog.Scan;
begin
   StopScan;
   FreeAndNil(FBackups);
   ShowBackups;
   FScan := TRestoreScan.Create(ChosenLog, FBackupDir, FDestination, ScanDone);
   ShowDetail;
   FScan.Start;
end;

procedure TfrmRestoreLog.ScanDone(aScan: TRestoreScan);
var
   i: integer;
   k: integer;
   known: boolean;
begin
   FScan := nil;
   FBackups := aScan.Backups;
   aScan.Backups := nil;
   FLogThere := aScan.LogThere;
   FLogRead  := aScan.LogRead;
   FLogQSOs  := aScan.LogQSOs;

   (* A LOG THAT IS LOST, offered by its backups: no listed log has its name. *)
   for i := 0 to aScan.Names.Count - 1 do
      begin
      known := False;
      for k := 0 to FLogs.Count - 1 do
         begin
         known := known or
                  UnicodeSameText(ChangeFileExt(ExtractFileName(FLogs[k]), ''),
                                  aScan.Names[i]);
         end;
      if not known then
         begin
         AddLog(FLostLogDir + aScan.Names[i] + '.db');
         end;
      end;
   if (cboLogs.ItemIndex < 0) and (cboLogs.Items.Count > 0) then
      begin
      cboLogs.ItemIndex := 0;
      Scan;
      Exit;
      end;
   ShowBackups;
   ShowDetail;
end;

procedure TfrmRestoreLog.ShowBackups;
var
   i: integer;
   row: integer;
   best: integer;
begin
   grdBackups.BeginUpdate;
   try
      grdBackups.RowCount := grdBackups.FixedRows;
      if FBackups = nil then
         begin
         Exit;
         end;
      grdBackups.RowCount := grdBackups.FixedRows + FBackups.Count;
      best := -1;
      for i := 0 to FBackups.Count - 1 do
         begin
         row := grdBackups.FixedRows + i;
         grdBackups.Cells[COL_LASTQSO, row] :=
            UTF8Encode(LatestContestLastQSOText(FBackups[i].LastQSOTime));
         if FBackups[i].Readable then
            begin
            grdBackups.Cells[COL_QSOS, row] := UTF8Encode(IntToStr(FBackups[i].QSOCount));
            end
         else
            begin
            grdBackups.Cells[COL_QSOS, row] := '';
            end;
         grdBackups.Cells[COL_BACKUP, row] := UTF8Encode(RestoreKindText(FBackups[i]));
         grdBackups.Cells[COL_PLACE, row]  := UTF8Encode(RestorePlaceText(FBackups[i]));
         grdBackups.Cells[COL_STATUS, row] := UTF8Encode(RestoreStatusText(FBackups[i]));
         if (best < 0) and RestoreUsable(FBackups[i]) then
            begin
            best := i;
            end;
         end;
      if best >= 0 then
         begin
         grdBackups.Row := grdBackups.FixedRows + best;
         end;
      grdBackups.AutoSizeColumns;
   finally
      grdBackups.EndUpdate;
   end;
end;

(* The line under the list, and whether Restore can be pressed. *)
procedure TfrmRestoreLog.ShowDetail;
var
   backup: TRestoreCandidate;
   text: string;
   ready: boolean;
begin
   ready := False;
   backup := ChosenBackup;
   if FScan <> nil then
      begin
      text := SRestoreLooking;
      end
   else if ChosenLog = '' then
      begin
      text := SRestoreNoLogs;
      end
   else if (LogStoreFileName <> '') and IsSameLogFile(ChosenLog, LogStoreFileName) then
      begin
      text := SRestoreLogOpen;
      end
   else if backup = nil then
      begin
      text := SRestoreNone;
      end
   else if not RestoreUsable(backup) then
      begin
      text := UnicodeFormat('%s: %s', [SRestoreStatusBad, backup.Why]);
      end
   else
      begin
      ready := True;
      text := RestoreCompareText(backup, FLogThere, FLogRead, FLogQSOs);
      if FLogThere then
         begin
         text := text + ' ' + SRestoreLogKept;
         end;
      end;
   lblDetail.Caption  := LclText(text);
   btnRestore.Enabled := ready;
   btnBrowse.Enabled  := (FScan = nil) and (ChosenLog <> '');
end;

procedure TfrmRestoreLog.cboLogsChange(Sender: TObject);
begin
   Scan;
end;

procedure TfrmRestoreLog.grdBackupsSelection(Sender: TObject; aCol, aRow: Integer);
begin
   ShowDetail;
end;

procedure TfrmRestoreLog.grdBackupsGetCellHint(Sender: TObject; ACol, ARow: Integer;
                                               var HintText: AnsiString);
var
   i: integer;
begin
   HintText := '';
   i := ARow - grdBackups.FixedRows;
   if (FBackups <> nil) and (i >= 0) and (i < FBackups.Count) then
      begin
      HintText := UTF8Encode(FBackups[i].Path);
      end;
end;

(* A FILE KEPT ELSEWHERE gets the checks a listed one had, and is refused here
  when it is another contest's or another call's: LogStoreRestoreLog would
  refuse it too, but the operator is told before they choose it. *)
procedure TfrmRestoreLog.btnBrowseClick(Sender: TObject);
var
   dialog: TOpenDialog;
   picked: string;
   problem: string;
   i: integer;
begin
   picked := '';
   dialog := TOpenDialog.Create(Self);
   try
      dialog.Title   := LclText(SRestoreTitle);
      dialog.Filter  := UTF8Encode(SRestoreFilesLogs + '|*.db;*.bak;*.new;*.damaged-*|' +
                                   SRestoreFilesAll + '|*');
      dialog.Options := dialog.Options + [ofFileMustExist, ofPathMustExist];
      if dialog.Execute then
         begin
         picked := UTF8ToString(dialog.FileName);
         end;
   finally
      dialog.Free;
   end;
   if picked = '' then
      begin
      Exit;
      end;

   problem := RestoreIdentityProblemOfFiles(ChosenLog, picked, Reference);
   if problem <> '' then
      begin
      logger.Info('[Restore] %s is not a backup of %s: %s', [picked, ChosenLog, problem]);
      MessageDlg(LclText(SRestoreTitle), LclText(problem), mtWarning, [mbOK], 0);
      Exit;
      end;

   if FBackups = nil then
      begin
      FBackups := TRestoreCandidateList.Create(True);
      end;
   (* One already listed is only selected. *)
   i := 0;
   while (i < FBackups.Count) and (not RestoreSameFile(FBackups[i].Path, picked)) do
      begin
      inc(i);
      end;
   if i = FBackups.Count then
      begin
      i := 0;
      FBackups.Insert(0, PickedCandidate(picked));
      ShowBackups;
      end;
   grdBackups.Row := grdBackups.FixedRows + i;
   ShowDetail;
   if grdBackups.CanSetFocus then
      begin
      grdBackups.SetFocus;
      end;
end;

procedure TfrmRestoreLog.btnRestoreClick(Sender: TObject);
var
   outcome: TLogRestoreResult;
   backup: TRestoreCandidate;
   target: string;
   text: string;
   kind: TMsgDlgType;
begin
   backup := ChosenBackup;
   if backup = nil then
      begin
      Exit;
      end;
   target := ChosenLog;
   Screen.Cursor := crHourGlass;
   try
      outcome := LogStoreRestoreLog(target, backup.Path, FBackupDir, FDestination, Reference);
   finally
      Screen.Cursor := crDefault;
   end;
   try
      if not outcome.Ok then
         begin
         MessageDlg(LclText(SRestoreTitle), LclText(outcome.Reason), mtError, [mbOK], 0);
         Scan;
         Exit;
         end;

      kind := mtInformation;
      text := UnicodeFormat(SRestoreDone, [outcome.QSOCount]);
      if outcome.SetAsidePath <> '' then
         begin
         text := text + ' ' +
                 UnicodeFormat(SRestoreDoneKept, [ExtractFileName(outcome.SetAsidePath)]);
         end;
      if outcome.KeepNotice <> '' then
         begin
         kind := mtWarning;
         text := text + sLineBreak + sLineBreak + SRestoreNotKept + outcome.KeepNotice;
         end;
      if outcome.DeliveryNotice <> '' then
         begin
         kind := mtWarning;
         text := text + sLineBreak + sLineBreak + outcome.DeliveryNotice;
         end;
      MessageDlg(LclText(SRestoreTitle), LclText(text), kind, [mbOK], 0);
      FRestored   := target;
      ModalResult := mrOk;
   finally
      outcome.Free;
   end;
end;

function RestoreALog(const aLogs: array of string; const aFirst: string;
                     out aRestored: string): boolean;
var
   form: TfrmRestoreLog;
begin
   aRestored := '';
   form := TfrmRestoreLog.Create(nil);
   try
      (* THE FILE, NOT Settings: the first New Contest window runs before the
        settings are loaded. *)
      form.SetUp(aLogs, aFirst, BackupDir,
                 StartupBackupDestination(TR4WConfigFileName), DatabasesDir);
      Result := ShowModalOverWin32Parent(form) = mrOk;
      aRestored := form.Restored;
   finally
      form.Free;
   end;
end;

end.
