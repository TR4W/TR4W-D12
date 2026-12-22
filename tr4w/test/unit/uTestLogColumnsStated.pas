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

(* EVERY CONTEST STATES ITS LOG COLUMNS AND ITS CATEGORY-MODE -- NY4I,
  2026-12-15: "there are no defaults in the log grid except callsign and
  whatever the domestic multiplier is. That should be explicitly stated or we
  get default cases", and of CATEGORY-MODE: "fix the cause ... if not a
  dedicated mode, then blank is ok (or mixed)". docs/LOG_COLUMNS_DESIGN.md.

  TContestBase.LogColumns and TContestBase.DefaultCategoryMode have NO base
  answer: the base raises EContestNotStated. What these pin:

  (a) THE WORKLIST. A registry walk asks every contest both, at every roster
      station (uTestLogColumnsDump.STATIONS) for the columns, and FAILS with
      ONE line per fact naming every contest that states nothing -- so a run
      shows the whole list, not the first.
  (b) THE INVARIANTS of every stated set: all of LOG_COLUMNS_ALWAYS_SHOWN
      (CALLSIGN among them -- MainUnit never writes those twelve, so a set
      that leaves one out would be silently overruled) but Pts, which
      follows TContestBase.HasQSOPoints (uTestPOTALogColumns), never QTC (the
      operator's QTC ENABLE). Plus the two answers for NO contest, and the
      base raising.
  (c) THE EXHAUSTIVE PIN. What every contest shows -- its LogColumns as
      ContestLogColumns composes them -- is compared with
      fixtures/log-columns-stated.txt -- written in the format
      uTestLogColumnsDump writes -- station by station (the '@calls' label
      says which line covers which station, in any order) and then the MODE
      line; each failure names the contest and the station.
      The fixture is the REVIEWABLE LIST: it was seeded ONCE from
      log-columns-today.txt (the derivation), and a deliberate deviation is
      edited into it with a '#' reason line above. NEVER copy the program's
      answer over it to clear a failure -- a failure is a contest whose
      columns or mode changed; change its lines by hand, deliberately (the
      uTestContestKindPin rule). A contest that states nothing yet is left
      to (a). A missing fixture FAILS, loudly, naming the seed.

  For diagnosis only, (c) writes what the contests state to
  log-columns-stated-actual.txt beside the test exe. *)
unit uTestLogColumnsStated;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogColumnsStatedTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryContestStatesItsLogColumnsAndCategoryMode;
      procedure Test_EveryStatedSetShowsTheFixedColumnsAndNoQTC;
      procedure Test_NoContestAndTheBase;
      procedure Test_EveryStatementMatchesTheFixture;
   end;

implementation

uses
   Classes,
   SysUtils,
   (* tCategoryMode. BEFORE VC, so VC's names win, as in uContestBase. *)
   uSettingsModel,
   VC,
   uContestBase,
   uContestNotStated,
   uContestRegistry,
   (* STATIONS, DumpStation, ColumnSetText, CategoryModeName,
      AddContestPinLines -- the ONE roster and line format, shared with the
      dump that seeded the fixture. *)
   uTestLogColumnsDump,
   (* ContestsToWalk, NewContestLike, HandleOf, ContestWho -- the registry
      walk. *)
   uTestRegisteredContests;

const
   FIXTURE_FILE_NAME = 'log-columns-stated.txt';
   SEED_FILE_NAME = 'log-columns-today.txt';
   ACTUAL_FILE_NAME = 'log-columns-stated-actual.txt';

type
   (* One contest's answers: its sets at every station and its mode, or
      what it failed to state. *)
   TStatedAnswers = record
      Sets: TColumnSetsByStation;
      Mode: tCategoryMode;
      ColumnsStated: boolean;
      ModeStated: boolean;
      (* An exception other than EContestNotStated -- a real fault, never a
         missing statement. '' when none. *)
      Fault: string;
   end;

(* Asks aIdentity both questions: the columns of a fresh object at every
  roster station, the mode of the identity (an identity fact). *)
function AskContest(aIdentity: TContestBase): TStatedAnswers;
var
   s: TDumpStation;
   obj: TContestBase;
begin
   Result.ColumnsStated := True;
   Result.ModeStated := True;
   Result.Mode := cmUNSET;
   Result.Fault := '';
   for s := Low(TDumpStation) to High(TDumpStation) do
      begin
      Result.Sets[s] := [];
      end;

   for s := Low(TDumpStation) to High(TDumpStation) do
      begin
      obj := NewContestLike(aIdentity, DumpStation(s, HandleOf(aIdentity)));
      try
         try
            (* Through ContestLogColumns, the one place the grid's columns
               are composed: it takes Pts out for a contest with no QSO
               points (TContestBase.HasQSOPoints, POTA). *)
            Result.Sets[s] := ContestLogColumns(obj);
         except
            on EContestNotStated do
               begin
               Result.ColumnsStated := False;
               end;
            on e: Exception do
               begin
               Result.ColumnsStated := False;
               Result.Fault := 'LogColumns at ' + STATIONS[s].Call + ' raised ' +
                               e.ClassName + ': ' + e.Message;
               end;
         end;
      finally
         obj.Free;
         end;
      if not Result.ColumnsStated then
         begin
         Break;
         end;
      end;

   try
      Result.Mode := aIdentity.DefaultCategoryMode;
   except
      on EContestNotStated do
         begin
         Result.ModeStated := False;
         end;
      on e: Exception do
         begin
         Result.ModeStated := False;
         Result.Fault := Result.Fault + ' DefaultCategoryMode raised ' +
                         e.ClassName + ': ' + e.Message;
         end;
   end;
end;

procedure AppendName(var aList: string; var aCount: integer; const aName: string);
begin
   if aList <> '' then
      begin
      aList := aList + ', ';
      end;
   aList := aList + aName;
   Inc(aCount);
end;

(* (a) THE WORKLIST: one failure line per fact, naming every contest. *)
procedure TLogColumnsStatedTests.Test_EveryContestStatesItsLogColumnsAndCategoryMode;
var
   contests: TContestIdentityList;
   k: integer;
   answers: TStatedAnswers;
   noColumns: string;
   noMode: string;
   noColumnsCount: integer;
   noModeCount: integer;
begin
   BeginTest('Test_EveryContestStatesItsLogColumnsAndCategoryMode');
   contests := ContestsToWalk;
   noColumns := '';
   noMode := '';
   noColumnsCount := 0;
   noModeCount := 0;

   for k := 0 to High(contests) do
      begin
      answers := AskContest(contests[k]);
      if answers.Fault <> '' then
         begin
         CheckTrue(False, ContestWho(contests[k]) + ': ' + answers.Fault);
         end;
      if not answers.ColumnsStated then
         begin
         AppendName(noColumns, noColumnsCount, ContestWho(contests[k]));
         end;
      if not answers.ModeStated then
         begin
         AppendName(noMode, noModeCount, ContestWho(contests[k]));
         end;
      end;

   CheckTrue(noColumnsCount = 0,
             IntToStr(noColumnsCount) + ' contest(s) state no LogColumns ' +
             '(docs/ADDING_A_CONTEST.md): ' + noColumns);
   CheckTrue(noModeCount = 0,
             IntToStr(noModeCount) + ' contest(s) state no DefaultCategoryMode ' +
             '(docs/ADDING_A_CONTEST.md): ' + noMode);
end;

(* (b) THE INVARIANTS of every stated set. A contest that states nothing is
  (a)'s. *)
procedure TLogColumnsStatedTests.Test_EveryStatedSetShowsTheFixedColumnsAndNoQTC;
var
   contests: TContestIdentityList;
   k: integer;
   s: TDumpStation;
   answers: TStatedAnswers;
   who: string;
begin
   BeginTest('Test_EveryStatedSetShowsTheFixedColumnsAndNoQTC');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      answers := AskContest(contests[k]);
      if not answers.ColumnsStated then
         begin
         Continue;
         end;
      for s := Low(TDumpStation) to High(TDumpStation) do
         begin
         who := ContestWho(contests[k]) + ' at ' + STATIONS[s].Call;
         CheckTrue(logColCallsign in answers.Sets[s], who + ' shows the callsign');
         (* Every fixed column but Pts, which follows HasQSOPoints and is
            pinned by uTestPOTALogColumns.Test_OnlyPOTAHasNoQSOPoints. *)
         CheckTrue(LOG_COLUMNS_ALWAYS_SHOWN - [logColPoints] <= answers.Sets[s],
                   who + ' states every LOG_COLUMNS_ALWAYS_SHOWN column (MainUnit never ' +
                   'writes them); missing: ' +
                   ColumnSetText(LOG_COLUMNS_ALWAYS_SHOWN - [logColPoints] - answers.Sets[s]));
         CheckFalse(logColQTC in answers.Sets[s],
                    who + ' leaves the QTC column to the operator''s QTC ENABLE');
         end;
      end;
end;

(* NO contest is not a contest: nil answers the fixed columns and the blank
  mode. A plain TContestBase -- "no contest"'s identity, or any class that
  overrides nothing -- RAISES: the base has no default. *)
procedure TLogColumnsStatedTests.Test_NoContestAndTheBase;
var
   raisedColumns: boolean;
   raisedMode: boolean;
begin
   BeginTest('Test_NoContestAndTheBase');
   CheckTrue(ContestLogColumns(nil) = LOG_COLUMNS_ALWAYS_SHOWN,
             'no contest (nil) shows the fixed columns alone');
   CheckEquals(Ord(cmUNSET), Ord(ContestDefaultCategoryMode(nil)),
               'no contest (nil) offers the blank CATEGORY-MODE');

   raisedColumns := False;
   try
      ContestIdentity(NoContest).LogColumns;
   except
      on EContestNotStated do
         begin
         raisedColumns := True;
         end;
   end;
   CheckTrue(raisedColumns, 'the base states no log columns: it raises EContestNotStated');

   raisedMode := False;
   try
      ContestIdentity(NoContest).DefaultCategoryMode;
   except
      on EContestNotStated do
         begin
         raisedMode := True;
         end;
   end;
   CheckTrue(raisedMode, 'the base states no category mode: it raises EContestNotStated');
end;

(* The id of a pin line, or '' for a line that names no contest (the
  no-contest line). 'ID: ...', 'ID @CALLS: ...' and 'MODE ID: ...'; an id
  may hold blanks ('ALL JA'), never ': ' or ' @'. *)
function PinLineId(const aLine: string): string;
var
   head: string;
   p: integer;
begin
   Result := '';
   p := Pos(': ', aLine);
   if p = 0 then
      begin
      Exit;
      end;
   head := Copy(aLine, 1, p - 1);
   if Copy(head, 1, 5) = 'MODE ' then
      begin
      Result := Copy(head, 6, Length(head));
      Exit;
      end;
   p := Pos(' @', head);
   if p > 0 then
      begin
      head := Copy(head, 1, p - 1);
      end;
   if head <> NO_CONTEST_LABEL then
      begin
      Result := head;
      end;
end;

(* A line the comparison ignores: blank, or a '#' comment (a reason line). *)
function IsCommentLine(const aLine: string): boolean;
var
   t: string;
begin
   t := Trim(aLine);
   Result := (t = '') or (Copy(t, 1, 1) = '#');
end;

(* What aFixture pins for aId at the station aCall: the column text of the
  contest's line that covers it -- its one unlabelled line, or the '@' line
  whose calls include aCall (so the order calls are grouped in does not
  matter). '<not in the fixture>' when no line covers it. *)
function FixtureColumnsFor(aFixture: TStringList; const aId: string;
                           const aCall: string): string;
var
   i: integer;
   p: integer;
   line: string;
   head: string;
   calls: string;
begin
   Result := '<not in the fixture>';
   for i := 0 to aFixture.Count - 1 do
      begin
      line := TrimRight(string(aFixture[i]));
      if IsCommentLine(line) or
         (Copy(line, 1, 5) = 'MODE ') or
         (PinLineId(line) <> aId) then
         begin
         Continue;
         end;
      p := Pos(': ', line);
      head := Copy(line, 1, p - 1);
      if Pos(' @', head) = 0 then
         begin
         Result := Copy(line, p + 2, Length(line));
         Exit;
         end;
      calls := ',' + Copy(head, Pos(' @', head) + 2, Length(head)) + ',';
      if Pos(',' + aCall + ',', calls) > 0 then
         begin
         Result := Copy(line, p + 2, Length(line));
         Exit;
         end;
      end;
end;

(* What aFixture pins as aId's MODE ('cmRTTY'), or '<not in the fixture>'. *)
function FixtureModeFor(aFixture: TStringList; const aId: string): string;
var
   i: integer;
   line: string;
begin
   Result := '<not in the fixture>';
   for i := 0 to aFixture.Count - 1 do
      begin
      line := TrimRight(string(aFixture[i]));
      if (not IsCommentLine(line)) and
         (Copy(line, 1, 5) = 'MODE ') and
         (PinLineId(line) = aId) then
         begin
         Result := Copy(line, Pos(': ', line) + 2, Length(line));
         Exit;
         end;
      end;
end;

(* (c) THE EXHAUSTIVE PIN against the committed fixture. *)
procedure TLogColumnsStatedTests.Test_EveryStatementMatchesTheFixture;
var
   fixturePath: string;
   fixture: TStringList;
   actual: TStringList;
   contestLines: TStringList;
   registeredIds: TStringList;
   contests: TContestIdentityList;
   k: integer;
   i: integer;
   s: TDumpStation;
   id: string;
   line: string;
   answers: TStatedAnswers;
   noContestLine: string;
   unknownIds: string;
   unknownCount: integer;
begin
   BeginTest('Test_EveryStatementMatchesTheFixture');
   fixturePath := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim + FIXTURE_FILE_NAME;
   if not FileExists(fixturePath) then
      begin
      CheckTrue(False, 'FIXTURE MISSING: ' + fixturePath + ' -- seed it ONCE from ' +
                SEED_FILE_NAME + ' (written beside the test exe by uTestLogColumnsDump), ' +
                'then edit in each deliberate deviation with a ''#'' reason line above it. ' +
                'Nothing is pinned until it exists.');
      Exit;
      end;

   contests := ContestsToWalk;
   fixture := TStringList.Create;
   actual := TStringList.Create;
   contestLines := TStringList.Create;
   registeredIds := TStringList.Create;
   try
      fixture.LoadFromFile(AnsiString(fixturePath));
      registeredIds.Sorted := True;
      registeredIds.Duplicates := dupIgnore;
      registeredIds.CaseSensitive := True;

      actual.Add('# What every contest STATES -- uTestLogColumnsStated, for diagnosis only.');
      actual.Add('# NEVER copy this over fixtures/' + FIXTURE_FILE_NAME + ' to clear a failure.');

      (* The no-contest line. *)
      noContestLine := NO_CONTEST_LABEL + ': ' + ColumnSetText(ContestLogColumns(nil));
      actual.Add(AnsiString(noContestLine));
      for i := 0 to fixture.Count - 1 do
         begin
         line := TrimRight(string(fixture[i]));
         if (not IsCommentLine(line)) and
            (Copy(line, 1, Length(NO_CONTEST_LABEL) + 1) = NO_CONTEST_LABEL + ':') then
            begin
            CheckEquals(line, noContestLine, 'the no-contest line matches the fixture');
            end;
         end;

      for k := 0 to High(contests) do
         begin
         id := ContestId(HandleOf(contests[k]));
         registeredIds.Add(AnsiString(id));
         answers := AskContest(contests[k]);
         if (not answers.ColumnsStated) or
            (not answers.ModeStated) then
            begin
            (* Test_EveryContestStatesItsLogColumnsAndCategoryMode names it. *)
            actual.Add(AnsiString('# ' + id + ': STATES NOTHING YET'));
            Continue;
            end;

         contestLines.Clear;
         AddContestPinLines(contestLines, id, answers.Sets, answers.Mode);
         actual.AddStrings(contestLines);

         (* Station by station, then the mode -- each failure names the
            contest and the station. *)
         for s := Low(TDumpStation) to High(TDumpStation) do
            begin
            CheckEquals(FixtureColumnsFor(fixture, id, STATIONS[s].Call),
                        ColumnSetText(answers.Sets[s]),
                        ContestWho(contests[k]) + ' at ' + STATIONS[s].Call +
                        ' states the log columns fixtures/' + FIXTURE_FILE_NAME + ' pins');
            end;
         CheckEquals(FixtureModeFor(fixture, id), CategoryModeName(answers.Mode),
                     ContestWho(contests[k]) + ' states the CATEGORY-MODE fixtures/' +
                     FIXTURE_FILE_NAME + ' pins');
         end;

      (* Every contest the fixture names is registered. *)
      unknownIds := '';
      unknownCount := 0;
      for i := 0 to fixture.Count - 1 do
         begin
         line := string(fixture[i]);
         if IsCommentLine(line) then
            begin
            Continue;
            end;
         id := PinLineId(line);
         if (id <> '') and
            (registeredIds.IndexOf(AnsiString(id)) < 0) and
            (Pos('[' + id + ']', unknownIds) = 0) then
            begin
            AppendName(unknownIds, unknownCount, '[' + id + ']');
            end;
         end;
      CheckTrue(unknownCount = 0,
                'the fixture names no contest that is not registered: ' + unknownIds);

      actual.SaveToFile(AnsiString(ExtractFilePath(ParamStr(0)) + ACTUAL_FILE_NAME));
   finally
      registeredIds.Free;
      contestLines.Free;
      actual.Free;
      fixture.Free;
      end;
end;

procedure TLogColumnsStatedTests.RunAllTests;
begin
   Test_EveryContestStatesItsLogColumnsAndCategoryMode;
   Test_EveryStatedSetShowsTheFixedColumnsAndNoQTC;
   Test_NoContestAndTheBase;
   Test_EveryStatementMatchesTheFixture;
end;

end.
