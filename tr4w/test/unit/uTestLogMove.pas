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
unit uTestLogMove;
{$I ..\..\src\tr4w.inc}

(* MOVING OLDER LOGS INTO THE databases FOLDER (issue 499, uLogMove), over real
  files in a scratch folder: what the plan lists, what stops a log, that no file
  is ever replaced, and that a log's own .dom goes with it. And the New Contest
  list over two folders. *)

interface

uses
   uTR4WTestFramework;

type
   TLogMoveTests = class(TTestCase)
   private
      FOld: string;
      FNew: string;
      procedure MakeFolders(const aName: string);
      procedure RemoveFolders;
   protected
      procedure Test_ThePlanListsOnlyTR4WLogs;
      procedure Test_WhatStopsALog;
      procedure Test_AMoveTakesTheDomFileAlong;
      procedure Test_NoFileIsEverReplaced;
      procedure Test_TheNewContestListReadsBothFolders;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes, Contnrs, Forms,
   uFileText,             (* WriteAllTextUTF8, ReadAllTextUTF8 *)
   uContestNames,         (* ContestFromName *)
   uTestLatestContest,    (* MakeTestContestLog *)
   uNewContestForm,
   uLogMove;

procedure TLogMoveTests.MakeFolders(const aName: string);
begin
   FOld := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w-logmove-' + aName + '-' +
           IntToStr(GetProcessID) + PathDelim;
   FNew := FOld + 'databases' + PathDelim;
   ForceDirectories(FNew);
end;

(* Everything in the two folders is this suite's own. *)
procedure TLogMoveTests.RemoveFolders;

   procedure Empty(const aDir: string);
   var
      rec: TSearchRec;
   begin
      if FindFirst(RawByteString(aDir + '*'), faAnyFile, rec) = 0 then
         begin
         repeat
            if (rec.Attr and faDirectory) = 0 then
               begin
               DeleteFile(aDir + string(rec.Name));
               end;
         until FindNext(rec) <> 0;
         FindClose(rec);
         end;
      RemoveDir(aDir);
   end;

begin
   Empty(FNew);
   Empty(FOld);
end;

procedure TLogMoveTests.Test_ThePlanListsOnlyTR4WLogs;
var
   plan: TObjectList;
begin
   BeginTest('Test_ThePlanListsOnlyTR4WLogs');
   MakeFolders('plan');
   try
      plan := PlanLogMove(FOld, FNew, []);
      try
         CheckEquals(0, plan.Count, 'an empty folder has nothing to move');
      finally
         plan.Free;
      end;

      MakeTestContestLog(FOld + 'b.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      MakeTestContestLog(FOld + 'a.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      WriteAllTextUTF8(FOld + 'not-a-log.db', 'text');
      WriteAllTextUTF8(FOld + 'a.adi', 'an export stays');

      plan := PlanLogMove(FOld, FNew, []);
      try
         CheckEquals(2, plan.Count, 'the two logs and nothing else');
         CheckEquals(2, MovableCount(plan), 'both can go');
         if plan.Count = 2 then
            begin
            CheckEquals(FOld + 'a.db', TLogMove(plan[0]).Source, 'in name order');
            CheckEquals(FNew + 'a.db', TLogMove(plan[0]).Target, 'under the same name');
            end;
      finally
         plan.Free;
      end;
      CheckTrue(FileExists(FOld + 'a.db') and (not FileExists(FNew + 'a.db')),
                'planning moves nothing');
   finally
      RemoveFolders;
   end;
end;

procedure TLogMoveTests.Test_WhatStopsALog;
var
   plan: TObjectList;
begin
   BeginTest('Test_WhatStopsALog');
   MakeFolders('stops');
   try
      MakeTestContestLog(FOld + 'a-open.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      MakeTestContestLog(FOld + 'b-taken.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      WriteAllTextUTF8(FNew + 'b-taken.db', 'another log');
      MakeTestContestLog(FOld + 'c-used.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      WriteAllTextUTF8(FOld + 'c-used.db-wal', 'QSOs not in the log yet');

      plan := PlanLogMove(FOld, FNew, [FOld + 'a-open.db', '']);
      try
         CheckEquals(3, plan.Count, 'all three are listed, with a reason');
         CheckEquals(0, MovableCount(plan), 'and none can go');
         if plan.Count = 3 then
            begin
            CheckTrue(TLogMove(plan[0]).Problem = lmpOpenHere, 'the open log');
            CheckTrue(TLogMove(plan[1]).Problem = lmpNameTaken, 'the taken name');
            CheckTrue(TLogMove(plan[2]).Problem = lmpInUse, 'the log with a -wal beside it');
            end;
      finally
         plan.Free;
      end;
   finally
      RemoveFolders;
   end;
end;

procedure TLogMoveTests.Test_AMoveTakesTheDomFileAlong;
var
   plan: TObjectList;
   why: string;
begin
   BeginTest('Test_AMoveTakesTheDomFileAlong');
   MakeFolders('dom');
   try
      MakeTestContestLog(FOld + 'a.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      WriteAllTextUTF8(FOld + 'a.dom', 'FL');
      WriteAllTextUTF8(FOld + 'a.adi', 'an export stays');
      plan := PlanLogMove(FOld, FNew, []);
      try
         CheckEquals(1, plan.Count, 'one log');
         if plan.Count = 1 then
            begin
            CheckTrue(MoveOneLog(TLogMove(plan[0]), why), 'it moves: ' + why);
            end;
      finally
         plan.Free;
      end;
      CheckTrue(FileExists(FNew + 'a.db') and (not FileExists(FOld + 'a.db')), 'the log moved');
      CheckTrue(FileExists(FNew + 'a.dom') and (not FileExists(FOld + 'a.dom')), 'with its .dom');
      CheckTrue(FileExists(FOld + 'a.adi'), 'its export did not');
   finally
      RemoveFolders;
   end;
end;

(* The name is taken, and the log comes into use, BETWEEN the plan and the move. *)
procedure TLogMoveTests.Test_NoFileIsEverReplaced;
var
   plan: TObjectList;
   why: string;
begin
   BeginTest('Test_NoFileIsEverReplaced');
   MakeFolders('replace');
   try
      MakeTestContestLog(FOld + 'a.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      MakeTestContestLog(FOld + 'b.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      plan := PlanLogMove(FOld, FNew, []);
      try
         CheckEquals(2, MovableCount(plan), 'both could go when it was planned');
         WriteAllTextUTF8(FNew + 'a.db', 'the other file');
         WriteAllTextUTF8(FOld + 'b.db-wal', 'opened meanwhile');
         if plan.Count = 2 then
            begin
            CheckFalse(MoveOneLog(TLogMove(plan[0]), why), 'a taken name is refused');
            CheckFalse(MoveOneLog(TLogMove(plan[1]), why), 'a log in use is refused');
            end;
      finally
         plan.Free;
      end;
      CheckEquals('the other file', ReadAllTextUTF8(FNew + 'a.db'), 'the file there is untouched');
      CheckTrue(FileExists(FOld + 'a.db') and FileExists(FOld + 'b.db'), 'and both logs stay');
   finally
      RemoveFolders;
   end;
end;

procedure TLogMoveTests.Test_TheNewContestListReadsBothFolders;
var
   frm: TfrmNewContest;
   listed: string;
   i: integer;
begin
   BeginTest('Test_TheNewContestListReadsBothFolders');
   MakeFolders('list');
   try
      MakeTestContestLog(FOld + 'old.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      MakeTestContestLog(FNew + 'new.db', ContestFromName('CQ-WW-SSB'), 'NY4I');
      WriteAllTextUTF8(FOld + 'new.cfg', 'MY CALL = NY4I');
      WriteAllTextUTF8(FOld + 'lone.cfg', 'MY CALL = NY4I');
      frm := TfrmNewContest.Create(Application);
      try
         frm.PopulateFiles([FNew, FOld]);
         listed := '|';
         for i := 1 to frm.grdFiles.RowCount - 1 do
            begin
            listed := listed + frm.FileOnRow(i) + '|';
            end;
         CheckTrue(Pos('|' + FOld + 'old.db|', listed) > 0, 'the log in the old place: ' + listed);
         CheckTrue(Pos('|' + FNew + 'new.db|', listed) > 0, 'the log in the databases folder');
         CheckTrue(Pos('|' + FOld + 'lone.cfg|', listed) > 0, 'a .cfg with no log');
         CheckEquals(0, Pos('new.cfg', listed),
                     'a .cfg whose log is in the other folder is not listed twice');
      finally
         frm.Free;
      end;
   finally
      RemoveFolders;
   end;
end;

procedure TLogMoveTests.RunAllTests;
begin
   Test_ThePlanListsOnlyTR4WLogs;
   Test_WhatStopsALog;
   Test_AMoveTakesTheDomFileAlong;
   Test_NoFileIsEverReplaced;
   Test_TheNewContestListReadsBothFolders;
end;

end.
