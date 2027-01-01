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
unit uRestoreChoice;
{$I tr4w.inc}

(* WHAT THE RESTORE WINDOW SAYS, AND WHICH LOG A BACKUP BELONGS TO (issue 242).

  uLogRestore finds, checks and restores; it is a leaf that knows no contest.
  uRestoreLogForm is the window. This is what lies between, without the LCL: the
  words for a backup, and the one rule that a log is never replaced by a log of
  another contest or another callsign. uLogStore.LogStoreRestoreLog asks that
  rule itself, so no caller has to remember it.

  WHICH DATABASE VERSIONS ARE RESTORED (NY4I, 2027-01-01) is uLogRestore's:
  this version as it is, an older one whole, through the upgrade an old log
  gets when it is opened, a newer one never. No part of a log is ever picked. *)

interface

uses
   uLogRestore;

(* What the backup is: its kind, and whether it is the older of two. *)
function RestoreKindText(aBackup: TRestoreCandidate): string;

(* Where it was found. *)
function RestorePlaceText(aBackup: TRestoreCandidate): string;

(* Can it be used, and does it need the upgrade. *)
function RestoreStatusText(aBackup: TRestoreCandidate): string;

(* True when it can be restored: read, sound, and of no newer schema. *)
function RestoreUsable(aBackup: TRestoreCandidate): boolean;

(* THE BACKUP AGAINST THE LOG AS IT IS NOW. aLogThere: a file has the log's name.
  aLogRead: it answered, with aLogQSOs. *)
function RestoreCompareText(aBackup: TRestoreCandidate; aLogThere, aLogRead: boolean;
                            aLogQSOs: integer): string;

(* DO THE TWO LOGS DIFFER IN CONTEST OR CALLSIGN? '' when they do not, else the
  sentence for the operator. Contests are compared by what the registry makes
  of the stored names, so a contest renamed since the backup is the same one.
  A fact either side does not state decides nothing. *)
function RestoreIdentityProblem(const aBackupToken, aBackupName, aBackupCall,
                                aLogToken, aLogName, aLogCall: string;
                                aShareAQSO: boolean = False): string;

(* THE SAME, ASKED OF THE FILES. aReference is a backup of aLogFile that speaks
  for it when the log itself is missing or cannot be read; '' for none. A log's
  callsign can change after a backup of it was made, so another callsign is no
  problem where the two hold one and the same QSO. Another contest always is. *)
function RestoreIdentityProblemOfFiles(const aLogFile, aBackup,
                                       aReference: string): string;

implementation

uses
   SysUtils,
   uLogFileFacts,     (* ReadLogFileFacts *)
   uLogSchema,        (* LOG_SCHEMA_VERSION *)
   uLatestContest,    (* LatestContestDisplayName -- a stored token as a contest *)
   uAppStrings;

function RestoreKindText(aBackup: TRestoreCandidate): string;
begin
   case aBackup.Kind of
      rbkPeriodic:
         begin
         Result := SRestoreKindPeriodic;
         end;
      rbkBeforeClear:
         begin
         Result := SRestoreKindBeforeClear;
         end;
      rbkBeforeCatchUp:
         begin
         Result := SRestoreKindBeforeCatchUp;
         end;
      rbkBeforeUpgrade:
         begin
         Result := SRestoreKindBeforeUpgrade;
         end;
      rbkBeforeCorrection:
         begin
         Result := SRestoreKindBeforeCorrection;
         end;
      rbkBeforeRestore:
         begin
         Result := SRestoreKindBeforeRestore;
         end;
   else
      begin
      Result := ExtractFileName(aBackup.Path);
      end;
   end;
   if aBackup.Previous then
      begin
      Result := UnicodeFormat(SRestoreKindOlder, [Result]);
      end;
end;

function RestorePlaceText(aBackup: TRestoreCandidate): string;
begin
   case aBackup.Place of
      rbpBackupFolder:
         begin
         Result := SRestorePlaceBackup;
         end;
      rbpDestination:
         begin
         Result := SRestorePlaceCopy;
         end;
   else
      begin
      Result := SRestorePlacePicked;
      end;
   end;
end;

function RestoreUsable(aBackup: TRestoreCandidate): boolean;
begin
   Result := aBackup.Readable and aBackup.Sound and
             (aBackup.SchemaVersion <= LOG_SCHEMA_VERSION);
end;

function RestoreStatusText(aBackup: TRestoreCandidate): string;
begin
   if not RestoreUsable(aBackup) then
      begin
      Result := SRestoreStatusBad;
      end
   else if aBackup.SchemaVersion < LOG_SCHEMA_VERSION then
      begin
      Result := SRestoreStatusOlder;
      end
   else
      begin
      Result := SRestoreStatusGood;
      end;
end;

function RestoreCompareText(aBackup: TRestoreCandidate; aLogThere, aLogRead: boolean;
                            aLogQSOs: integer): string;
begin
   if not aLogThere then
      begin
      Result := SRestoreCompareNoLog;
      end
   else if not aLogRead then
      begin
      Result := SRestoreCompareUnread;
      end
   else
      begin
      Result := UnicodeFormat(SRestoreCompareCounts, [aBackup.QSOCount, aLogQSOs]);
      end;
end;

function RestoreIdentityProblem(const aBackupToken, aBackupName, aBackupCall,
                                aLogToken, aLogName, aLogCall: string;
                                aShareAQSO: boolean): string;
var
   backupContest: string;
   logContest: string;
begin
   Result := '';
   if (aBackupToken <> '') and (aLogToken <> '') then
      begin
      backupContest := LatestContestDisplayName(aBackupToken, aBackupName);
      logContest    := LatestContestDisplayName(aLogToken, aLogName);
      if not UnicodeSameText(backupContest, logContest) then
         begin
         Result := UnicodeFormat(SRestoreOtherContest, [backupContest, logContest]);
         Exit;
         end;
      end;
   if (not aShareAQSO)     and
      (aBackupCall <> '')  and
      (aLogCall <> '')     and
      (not UnicodeSameText(aBackupCall, aLogCall)) then
      begin
      Result := UnicodeFormat(SRestoreOtherCall, [aBackupCall, aLogCall]);
      end;
end;

function RestoreIdentityProblemOfFiles(const aLogFile, aBackup,
                                       aReference: string): string;
var
   theBackup: TLogFileFacts;
   theLog: TLogFileFacts;
   why: string;
   logFile: string;
begin
   Result := '';
   logFile := aLogFile;
   theLog := nil;
   theBackup := ReadLogFileFacts(aBackup, why);
   try
      theLog := ReadLogFileFacts(aLogFile, why);
      if (theLog = nil) and (aReference <> '') then
         begin
         logFile := aReference;
         theLog := ReadLogFileFacts(aReference, why);
         end;
      if (theBackup <> nil) and (theLog <> nil) then
         begin
         Result := RestoreIdentityProblem(theBackup.ContestToken, theBackup.ContestName,
                                          theBackup.MyCall, theLog.ContestToken,
                                          theLog.ContestName, theLog.MyCall);
         (* The QSOs are read only where the first answer was a problem. *)
         if (Result <> '') and LogsShareAQSO(logFile, aBackup) then
            begin
            Result := RestoreIdentityProblem(theBackup.ContestToken, theBackup.ContestName,
                                             theBackup.MyCall, theLog.ContestToken,
                                             theLog.ContestName, theLog.MyCall, True);
            end;
         end;
   finally
      theLog.Free;
      theBackup.Free;
   end;
end;

end.
