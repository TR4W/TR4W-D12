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
unit uLogMove;
{$I ..\tr4w.inc}

(* MOVING OLDER CONTEST LOGS INTO THE databases FOLDER (issue 499). TR4W kept
  every log in one folder with its exports until 5.1.24; new logs go to
  uAppPaths.DatabasesDir and the older ones stay where they are until the
  operator asks for this (File > Move Older Logs).

  A PLAN, THEN THE MOVES. PlanLogMove looks and changes nothing, so the window
  can show what will happen; MoveOneLog does one item and checks again.

  WHAT IS NEVER MOVED:
    - a .db that is not a TR4W log (uLogFileFacts reads it, read-only);
    - a log this program has open;
    - a log with SQLite's -wal or -journal file beside it: another program has
      it open, or it was not closed properly and QSOs may be in that file.
      Opening it once in TR4W and closing it puts them in the log;
    - a log whose name is already in the new folder. No file is replaced.

  The .dom kept beside a log under the log's own name goes with it, because it
  is found by that name. Exports and reports stay where they are. *)

interface

uses
   SysUtils, Classes, Contnrs;

type
   TLogMoveProblem = (lmpNone, lmpOpenHere, lmpInUse, lmpNameTaken);

   TLogMove = class
   public
      Source: string;       (* full paths *)
      Target: string;
      Problem: TLogMoveProblem;
   end;

(* THE LOGS IN aFrom, each with where it would go in aTo and what stops it, in
  name order. aOpenLogs are the files this program has open. The caller owns
  the list, which owns its TLogMove items. *)
function PlanLogMove(const aFrom, aTo: string;
                     const aOpenLogs: array of string): TObjectList;

(* How many of the plan's logs can be moved. *)
function MovableCount(aPlan: TObjectList): integer;

(* MOVE ONE. False leaves the log where it was; aWhy is for the diagnostic log. *)
function MoveOneLog(aMove: TLogMove; out aWhy: string): boolean;

implementation

uses
   uFileText,            (* RenameFileTo *)
   uLogFileFacts,        (* ReadLogFileFacts -- is it a TR4W log *)
   uOpenLogRelaunch;     (* IsSameLogFile *)

(* Not -shm: SQLite can leave an empty one behind, and it never holds a QSO. *)
function HasLiveCompanion(const aLog: string): boolean;
begin
   Result := FileExists(aLog + '-wal') or FileExists(aLog + '-journal');
end;

function ProblemOf(const aSource, aTarget: string;
                   const aOpenLogs: array of string): TLogMoveProblem;
var
   i: integer;
begin
   for i := Low(aOpenLogs) to High(aOpenLogs) do
      begin
      if (aOpenLogs[i] <> '') and IsSameLogFile(aSource, aOpenLogs[i]) then
         begin
         Result := lmpOpenHere;
         Exit;
         end;
      end;
   if HasLiveCompanion(aSource) then
      begin
      Result := lmpInUse;
      end
   else if FileExists(aTarget) then
      begin
      Result := lmpNameTaken;
      end
   else
      begin
      Result := lmpNone;
      end;
end;

function CompareLogMoves(aLeft, aRight: Pointer): integer;
begin
   Result := UnicodeCompareText(TLogMove(aLeft).Source, TLogMove(aRight).Source);
end;

function PlanLogMove(const aFrom, aTo: string;
                     const aOpenLogs: array of string): TObjectList;
var
   found: TSearchRec;
   from, target, name, why: string;
   facts: TLogFileFacts;
   oneLog: TLogMove;
begin
   Result := TObjectList.Create(True);
   from   := IncludeTrailingPathDelimiter(aFrom);
   target := IncludeTrailingPathDelimiter(aTo);
   (* The extension is judged here: FindFirst's mask is case-sensitive off
     Windows (issue 141). *)
   if FindFirst(RawByteString(from + '*'), faAnyFile, found) = 0 then
      begin
      try
         repeat
            name := string(found.Name);
            if ((found.Attr and faDirectory) = 0) and
               (UnicodeLowerCase(ExtractFileExt(name)) = '.db') then
               begin
               facts := ReadLogFileFacts(from + name, why);
               if facts <> nil then
                  begin
                  facts.Free;
                  oneLog := TLogMove.Create;
                  oneLog.Source  := from + name;
                  oneLog.Target  := target + name;
                  oneLog.Problem := ProblemOf(oneLog.Source, oneLog.Target, aOpenLogs);
                  Result.Add(oneLog);
                  end;
               end;
         until FindNext(found) <> 0;
      finally
         FindClose(found);
      end;
      end;
   Result.Sort(@CompareLogMoves);
end;

function MovableCount(aPlan: TObjectList): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to aPlan.Count - 1 do
      begin
      if TLogMove(aPlan[i]).Problem = lmpNone then
         begin
         Inc(Result);
         end;
      end;
end;

(* The log's own .dom, in either spelling of the extension. Its failure does not
  undo the log's move: the old folder is still searched for it
  (uAppPaths.ContestFileFolder). *)
procedure MoveDomFile(aMove: TLogMove);
const
   DOM_EXTENSIONS: array[0..1] of string = ('.dom', '.DOM');
var
   i: integer;
   source, target: string;
begin
   for i := Low(DOM_EXTENSIONS) to High(DOM_EXTENSIONS) do
      begin
      source := ChangeFileExt(aMove.Source, DOM_EXTENSIONS[i]);
      target := ChangeFileExt(aMove.Target, DOM_EXTENSIONS[i]);
      if FileExists(source) and (not FileExists(target)) then
         begin
         RenameFileTo(source, target);
         end;
      end;
end;

function MoveOneLog(aMove: TLogMove; out aWhy: string): boolean;
begin
   Result := False;
   aWhy := '';
   (* AGAIN, NOW: the plan was made before the operator answered. rename(2)
     replaces an existing target without a word, so off Windows this check is
     what keeps a file from being replaced. *)
   if aMove.Problem <> lmpNone then
      begin
      aWhy := 'the plan refused it';
      end
   else if HasLiveCompanion(aMove.Source) then
      begin
      aWhy := 'it is in use now';
      end
   else if FileExists(aMove.Target) then
      begin
      aWhy := 'the name is taken now';
      end
   else if not RenameFileTo(aMove.Source, aMove.Target) then
      begin
      aWhy := string(SysErrorMessage(GetLastOSError));
      end
   else
      begin
      Result := True;
      MoveDomFile(aMove);
      end;
end;

end.
