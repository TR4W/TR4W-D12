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
unit uMoveLogsForm;
{$I ..\..\tr4w.inc}

(* FILE > MOVE OLDER LOGS (issue 499): shows which contest logs would go to the
  databases folder and which cannot, and moves them when the operator presses
  Move. The rules and the moves are uLogMove's; this is the window.

  Captions are assigned in HandleShow from uAppStrings; the .lfm's are
  placeholders. *)

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Contnrs;

type
  TfrmMoveLogs = class(TForm)
    lblIntro: TLabel;
    mmoLogs: TMemo;
    btnMove: TButton;
    btnCancel: TButton;
    procedure HandleShow(Sender: TObject);
  private
    FPlan: TObjectList;     (* the caller's *)
    FFolder: string;
    procedure FillList;
  public
    (* aPlan stays the caller's. *)
    procedure SetPlan(aPlan: TObjectList; const aFolder: string);
  end;

(* The whole command: plan, show, move, say what happened. *)
procedure MoveOlderLogs;

implementation

{$R *.lfm}

uses
  uLogMove,          (* PlanLogMove, MoveOneLog -- the rules *)
  uAppPaths,         (* ContestDir, DatabasesDir *)
  uLogStore,         (* LogStoreFileName -- the log open now *)
  uRadioConfigApply, (* Get/SetLatestConfigFile -- Last Contest follows its log *)
  uOpenLogRelaunch,  (* IsSameLogFile *)
  uLCLFormHelpers,   (* ShowModalOverWin32Parent *)
  uAppStrings,       (* the words *)
  utils_text,        (* LclText *)
  VC,                (* TR4W_CFG_FILENAME *)
  TF,                (* showmessage's family *)
  MainUnit, uAppLogger;          (* logger, ShowMessage *)

procedure TfrmMoveLogs.SetPlan(aPlan: TObjectList; const aFolder: string);
begin
   FPlan   := aPlan;
   FFolder := aFolder;
end;

procedure TfrmMoveLogs.HandleShow(Sender: TObject);
begin
   Caption := LclText(SMoveLogsTitle);
   lblIntro.Caption := LclText(UnicodeFormat(SMoveLogsIntro, [FFolder]));
   btnMove.Caption := LclText(SMoveLogsButton);
   btnCancel.Caption := LclText(SImportCancel);
   FillList;
   btnMove.Enabled := MovableCount(FPlan) > 0;
   if btnMove.Enabled then
      begin
      ActiveControl := btnMove;
      end
   else
      begin
      ActiveControl := btnCancel;
      end;
end;

function ProblemText(aProblem: TLogMoveProblem): string;
begin
   case aProblem of
      lmpOpenHere:
         begin
         Result := SMoveLogsOpenHere;
         end;
      lmpInUse:
         begin
         Result := SMoveLogsInUse;
         end;
   else
      begin
      Result := SMoveLogsNameTaken;
      end;
   end;
end;

(* The logs that move, then the ones that do not, each with its reason. *)
procedure TfrmMoveLogs.FillList;
var
   i: integer;
   oneLog: TLogMove;
   headed: boolean;
begin
   mmoLogs.Lines.BeginUpdate;
   try
      mmoLogs.Lines.Clear;
      for i := 0 to FPlan.Count - 1 do
         begin
         oneLog := TLogMove(FPlan[i]);
         if oneLog.Problem = lmpNone then
            begin
            mmoLogs.Lines.Add(LclText(ExtractFileName(oneLog.Source)));
            end;
         end;
      headed := False;
      for i := 0 to FPlan.Count - 1 do
         begin
         oneLog := TLogMove(FPlan[i]);
         if oneLog.Problem <> lmpNone then
            begin
            if not headed then
               begin
               if mmoLogs.Lines.Count > 0 then
                  begin
                  mmoLogs.Lines.Add('');
                  end;
               mmoLogs.Lines.Add(LclText(SMoveLogsNotMoved));
               headed := True;
               end;
            mmoLogs.Lines.Add(LclText('   ' + ExtractFileName(oneLog.Source) + ': ' +
                                      ProblemText(oneLog.Problem)));
            end;
         end;
   finally
      mmoLogs.Lines.EndUpdate;
   end;
   mmoLogs.SelStart := 0;
end;

procedure MoveOlderLogs;
var
   plan: TObjectList;
   form: TfrmMoveLogs;
   oneLog: TLogMove;
   i, moved, failed: integer;
   latest, why: string;
   go: boolean;
begin
   plan := PlanLogMove(ContestDir, DatabasesDir,
                       [LogStoreFileName, CharBufferText(TR4W_CFG_FILENAME)]);
   try
      if plan.Count = 0 then
         begin
         ShowMessage(SMoveLogsNone);
         Exit;
         end;

      form := TfrmMoveLogs.Create(Application);
      try
         form.SetPlan(plan, DatabasesDir);
         go := ShowModalOverWin32Parent(form) = mrOK;
      finally
         form.Free;
      end;
      if not go then
         begin
         Exit;
         end;

      latest := GetLatestConfigFile;
      moved  := 0;
      failed := 0;
      for i := 0 to plan.Count - 1 do
         begin
         oneLog := TLogMove(plan[i]);
         if oneLog.Problem <> lmpNone then
            begin
            Continue;
            end;
         if MoveOneLog(oneLog, why) then
            begin
            Inc(moved);
            logger.Info('[MoveLogs] %s moved to %s', [oneLog.Source, oneLog.Target]);
            if (latest <> '') and IsSameLogFile(latest, oneLog.Source) then
               begin
               SetLatestConfigFile(oneLog.Target);
               end;
            end
         else
            begin
            Inc(failed);
            logger.Warn('[MoveLogs] %s was not moved: %s', [oneLog.Source, why]);
            end;
         end;
      ShowMessage(UnicodeFormat(SMoveLogsDone, [moved, failed]));
   finally
      plan.Free;
   end;
end;

end.
