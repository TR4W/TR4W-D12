(*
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
 *)

(* AN EMPTY CONTEST LOG FOR ONE TEST -- the store's open log is a new file in the
  temporary directory, and afterwards what it was. Lifted out of
  uTestClearMultSheet when uTestStatusAndNotice became its second user.
  NOT REENTRANT: one saved set. Pair the two calls in a try/finally. *)
unit uTestScratchLog;

{$I ..\..\src\tr4w.inc}

interface

procedure StartScratchLog;
procedure StopScratchLog;

implementation

uses
   SysUtils,
   VC,
   utils_text,
   uLogDatabase,
   uLogStore,
   MainUnit;

var
   scratchDir: string;
   scratchTrw: string;
   scratchDb: string;
   savedLogName: string;
   savedSilent: boolean;

procedure Scrub(const aFileName: string);
const
   SUFFIXES: array[0..4] of string = ('', '-wal', '-shm', '-journal', '.importing');
var
   i: integer;
begin
   for i := Low(SUFFIXES) to High(SUFFIXES) do
      begin
      if FileExists(aFileName + SUFFIXES[i]) then
         begin
         DeleteFile(aFileName + SUFFIXES[i]);
         end;
      end;
end;

procedure StartScratchLog;
begin
   LogStoreClose;
   (* Made each time: StopScratchLog removes it. *)
   scratchDir := IncludeTrailingPathDelimiter(GetTempDir) +
                 'tr4w_scratchlog_' + IntToStr(GetProcessID);
   ForceDirectories(scratchDir);
   (* NO .TRW BESIDE IT: the open makes a new, empty log (as
      uTestLogStore.TestAnEmptyLogIsBackedUpBeforeClear relies on). *)
   scratchTrw := IncludeTrailingPathDelimiter(scratchDir) + 'scratch.trw';
   scratchDb := LogDatabaseFileName(scratchTrw);
   Scrub(scratchDb);
   if FileExists(scratchTrw) then
      begin
      DeleteFile(scratchTrw);
      end;

   savedLogName := CharBufferText(TR4W_LOG_FILENAME);
   savedSilent := tSilentExport;
   SetCharBuffer(TR4W_LOG_FILENAME, scratchTrw);
   tSilentExport := True;
end;

procedure StopScratchLog;
begin
   LogStoreClose;
   (* A log that failed here must not stop the next suite's from opening. *)
   LogStoreForgetFailureForTests;
   SetCharBuffer(TR4W_LOG_FILENAME, savedLogName);
   tSilentExport := savedSilent;
   Scrub(scratchDb);
   if FileExists(scratchTrw) then
      begin
      DeleteFile(scratchTrw);
      end;
   RemoveDir(scratchDir);
end;

end.
