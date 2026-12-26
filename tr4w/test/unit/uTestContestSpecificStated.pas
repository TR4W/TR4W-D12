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

(* EVERY CONTEST STATES ITS CONTEST SPECIFIC BOXES -- issue 486, NY4I's
  reading (a), 2026-12-20. Edit QSO's Contest Specific group shows the member
  number, the club member's mark and the ITU region ONLY for a contest that
  names them (TContestBase.ContestSpecificValues); the base raises
  EContestNotStated, as it does for LogColumns. What these pin:

  (a) THE WORKLIST. A registry walk asks every contest and FAILS with ONE
      line naming every contest that states nothing.
  (b) THE EXHAUSTIVE PIN. Every answer is compared with
      fixtures/contest-specific-stated.txt, written BY HAND from the ruling
      (there is no derivation: before this, every contest showed all three).
      Every registered contest has a line, and the fixture names no contest
      that is not registered. NEVER copy the program's answer over it to
      clear a failure -- change a line deliberately, with a '#' reason above
      a non-empty one. For diagnosis only, the answers are written to
      contest-specific-stated-actual.txt beside the test exe.
  (c) NO CONTEST AND THE BASE: nil shows no box; a plain TContestBase (the
      identity of NoContest, or a class that overrides nothing) raises. *)
unit uTestContestSpecificStated;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestSpecificStatedTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_EveryContestStatesItsContestSpecificValues;
      procedure Test_EveryStatementMatchesTheFixture;
      procedure Test_NoContestAndTheBase;
   end;

implementation

uses
   Classes,
   SysUtils,
   VC,
   uContestBase,
   uContestNotStated,
   uContestRegistry,
   (* ContestsToWalk, HandleOf, ContestWho -- the registry walk. *)
   uTestRegisteredContests;

const
   FIXTURE_FILE_NAME = 'contest-specific-stated.txt';
   ACTUAL_FILE_NAME = 'contest-specific-stated-actual.txt';

   (* The fixture's word for each value, in the order a line lists them. *)
   VALUE_WORDS: array[TContestSpecificValue] of string = ('MEMBER', 'CLUB', 'REGION', 'PARKS',
      'PREFECTURE', 'AGE', 'CHAPTER', 'CHECK', 'CLASS', 'POWER', 'PRECEDENCE');

(* The fixture's text for a set: its words in declaration order, or '-'. *)
function ValuesText(const aValues: TContestSpecificValues): string;
var
   v: TContestSpecificValue;
begin
   Result := '';
   for v := Low(TContestSpecificValue) to High(TContestSpecificValue) do
      begin
      if v in aValues then
         begin
         if Result <> '' then
            begin
            Result := Result + ' ';
            end;
         Result := Result + VALUE_WORDS[v];
         end;
      end;
   if Result = '' then
      begin
      Result := '-';
      end;
end;

(* aIdentity's statement. False when it states nothing (EContestNotStated);
  any other exception is a real fault, returned in aFault. *)
function AskContest(aIdentity: TContestBase; out aValues: TContestSpecificValues;
                    out aFault: string): boolean;
begin
   aValues := [];
   aFault := '';
   Result := True;
   try
      aValues := aIdentity.ContestSpecificValues;
   except
      on EContestNotStated do
         begin
         Result := False;
         end;
      on e: Exception do
         begin
         Result := False;
         aFault := 'ContestSpecificValues raised ' + e.ClassName + ': ' + e.Message;
         end;
   end;
end;

(* The id a fixture line names ('ID: ...'), or '' for a comment or blank
  line. An id may hold blanks ('ALL JA'), never ': '. *)
function FixtureLineId(const aLine: string): string;
var
   t: string;
   p: integer;
begin
   Result := '';
   t := Trim(aLine);
   if (t = '') or (Copy(t, 1, 1) = '#') then
      begin
      Exit;
      end;
   p := Pos(': ', t);
   if p > 0 then
      begin
      Result := Copy(t, 1, p - 1);
      end;
end;

(* What the fixture pins for aId, or '<not in the fixture>'. *)
function FixtureValuesFor(aFixture: TStringList; const aId: string): string;
var
   i: integer;
   line: string;
begin
   Result := '<not in the fixture>';
   for i := 0 to aFixture.Count - 1 do
      begin
      line := Trim(string(aFixture[i]));
      if FixtureLineId(line) = aId then
         begin
         Result := Copy(line, Pos(': ', line) + 2, Length(line));
         Exit;
         end;
      end;
end;

(* (a) THE WORKLIST: one failure line naming every contest that states
  nothing. *)
procedure TContestSpecificStatedTests.Test_EveryContestStatesItsContestSpecificValues;
var
   contests: TContestIdentityList;
   k: integer;
   values: TContestSpecificValues;
   fault: string;
   missing: string;
   missingCount: integer;
begin
   BeginTest('Test_EveryContestStatesItsContestSpecificValues');
   contests := ContestsToWalk;
   missing := '';
   missingCount := 0;
   for k := 0 to High(contests) do
      begin
      if not AskContest(contests[k], values, fault) then
         begin
         if fault <> '' then
            begin
            CheckTrue(False, ContestWho(contests[k]) + ': ' + fault);
            end;
         if missing <> '' then
            begin
            missing := missing + ', ';
            end;
         missing := missing + ContestWho(contests[k]);
         Inc(missingCount);
         end;
      end;
   CheckTrue(missingCount = 0,
             IntToStr(missingCount) + ' contest(s) state no ContestSpecificValues ' +
             '(docs/ADDING_A_CONTEST.md): ' + missing);
end;

(* (b) THE EXHAUSTIVE PIN against the committed fixture. *)
procedure TContestSpecificStatedTests.Test_EveryStatementMatchesTheFixture;
var
   fixturePath: string;
   fixture: TStringList;
   actual: TStringList;
   registeredIds: TStringList;
   contests: TContestIdentityList;
   k: integer;
   i: integer;
   id: string;
   values: TContestSpecificValues;
   fault: string;
   unknownIds: string;
begin
   BeginTest('Test_EveryStatementMatchesTheFixture');
   fixturePath := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim + FIXTURE_FILE_NAME;
   if not FileExists(fixturePath) then
      begin
      CheckTrue(False, 'FIXTURE MISSING: ' + fixturePath + ' -- it is written by hand from ' +
                'the issue 486 ruling. Nothing is pinned until it exists.');
      Exit;
      end;

   contests := ContestsToWalk;
   fixture := TStringList.Create;
   actual := TStringList.Create;
   registeredIds := TStringList.Create;
   try
      fixture.LoadFromFile(AnsiString(fixturePath));
      registeredIds.Sorted := True;
      registeredIds.Duplicates := dupIgnore;
      registeredIds.CaseSensitive := True;

      actual.Add('# What every contest STATES -- uTestContestSpecificStated, for diagnosis only.');
      actual.Add(AnsiString('# NEVER copy this over fixtures/' + FIXTURE_FILE_NAME +
                            ' to clear a failure.'));

      for k := 0 to High(contests) do
         begin
         id := ContestId(HandleOf(contests[k]));
         registeredIds.Add(AnsiString(id));
         if not AskContest(contests[k], values, fault) then
            begin
            (* Test_EveryContestStatesItsContestSpecificValues names it. *)
            actual.Add(AnsiString('# ' + id + ': STATES NOTHING YET'));
            Continue;
            end;
         actual.Add(AnsiString(id + ': ' + ValuesText(values)));
         CheckEquals(FixtureValuesFor(fixture, id), ValuesText(values),
                     ContestWho(contests[k]) + ' states the Contest Specific boxes fixtures/' +
                     FIXTURE_FILE_NAME + ' pins');
         end;

      (* Every contest the fixture names is registered. *)
      unknownIds := '';
      for i := 0 to fixture.Count - 1 do
         begin
         id := FixtureLineId(string(fixture[i]));
         if (id <> '') and (registeredIds.IndexOf(AnsiString(id)) < 0) then
            begin
            unknownIds := unknownIds + ' [' + id + ']';
            end;
         end;
      CheckEquals('', unknownIds, 'the fixture names no contest that is not registered');

      actual.SaveToFile(AnsiString(ExtractFilePath(ParamStr(0)) + ACTUAL_FILE_NAME));
   finally
      registeredIds.Free;
      actual.Free;
      fixture.Free;
   end;
end;

(* (c) nil shows nothing; the base raises. And the six that state a box
  answer through the free function Edit QSO asks. *)
procedure TContestSpecificStatedTests.Test_NoContestAndTheBase;
var
   v: TContestSpecificValue;
   raised: boolean;
begin
   BeginTest('Test_NoContestAndTheBase');
   for v := Low(TContestSpecificValue) to High(TContestSpecificValue) do
      begin
      CheckFalse(ContestShowsSpecificValue(nil, v),
                 'no contest (nil) shows no ' + VALUE_WORDS[v] + ' box');
      end;

   raised := False;
   try
      ContestIdentity(NoContest).ContestSpecificValues;
   except
      on EContestNotStated do
         begin
         raised := True;
         end;
   end;
   CheckTrue(raised, 'the base states no contest-specific values: it raises EContestNotStated');

   CheckTrue(ContestShowsSpecificValue(ContestIdentity(TENTEN), csvMemberNumber),
             'TEN TEN shows the member number');
   CheckTrue(ContestShowsSpecificValue(ContestIdentity(PCC), csvClubMember),
             'PCC shows the club member''s mark');
   CheckFalse(ContestShowsSpecificValue(ContestIdentity(PCC), csvMemberNumber),
              'PCC shows no member number box');
   CheckTrue(ContestShowsSpecificValue(ContestIdentity(ARRL10), csvITURegion),
             'ARRL 10 shows the region');
   CheckFalse(ContestShowsSpecificValue(ContestIdentity(CQWWCW), csvITURegion),
              'control: CQ WW shows no region');
end;

procedure TContestSpecificStatedTests.RunAllTests;
begin
   Test_EveryContestStatesItsContestSpecificValues;
   Test_EveryStatementMatchesTheFixture;
   Test_NoContestAndTheBase;
end;

end.
