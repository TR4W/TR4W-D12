unit uTestExchangeShape;
{$I ..\..\src\tr4w.inc}

(*
  THE RECEIVED EXCHANGE'S SHAPE AS WORDS (issue 460, NY4I's option B): the
  pure matcher (uExchangeShape) and the contests that declare a shape
  (TContestBase.DescribeReceivedExchangeShape). No engine, no globals: the
  domestic-table test is a stub, or uARRLSections' pure ADIF section list.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uExchangeShape;

type
   TExchangeShapeTests = class(TTestCase)
   protected
      procedure Test_AnEmptyShapeMatchesNothing;
      procedure Test_ClassThenSection;
      procedure Test_LowerCaseIsFolded;
      procedure Test_AnAliasIsTheTablesAnswer;
      procedure Test_NoTableTakesOnlyTheLiterals;
      procedure Test_CouldStartARun;
      procedure Test_WinterFieldDayPins;
      procedure Test_ARRLFieldDayPins;
      procedure Test_OnlyTheFieldDaysDeclareAShape;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC, uContestBase, uContestRegistry, uTestRegisteredContests,
   uARRLSections, uStationFieldCheck;

(* A stub table: GA and WCF, and GE as an alias of GA (arrlsect.dom has it). *)
function StubKnowsQTH(const aQTH: string): boolean;
begin
   Result := (aQTH = 'GA') or (aQTH = 'WCF') or (aQTH = 'GE');
end;

type
   TWordArray = array of AnsiString;

(* The words of a space-separated text, as the tokenizer hands them
   (AnsiString throughout, so no conversion is made). *)
function WordsOf(const aText: AnsiString): TWordArray;
var
   i:       integer;
   current: AnsiString;
begin
   SetLength(Result, 0);
   current := '';
   for i := 1 to Length(aText) + 1 do
      begin
      if (i > Length(aText)) or (aText[i] = ' ') then
         begin
         if current <> '' then
            begin
            SetLength(Result, Length(Result) + 1);
            Result[High(Result)] := current;
            current := '';
            end;
         end
      else
         begin
         current := current + aText[i];
         end;
      end;
end;

function RunOf(aShape: TExchangeShape; const aText: AnsiString; aKnows: TExchangeQTHTest): integer;
begin
   Result := aShape.MatchingRunLength(WordsOf(aText), aKnows);
end;

function StartOf(aShape: TExchangeShape; const aText: AnsiString; aKnows: TExchangeQTHTest): boolean;
begin
   Result := aShape.CouldStartRun(WordsOf(aText), aKnows);
end;

(* The shape a contest declares, through the nil-safe free function. *)
function ShapeOf(aContest: TContestBase): TExchangeShape;
begin
   Result := TExchangeShape.Create;
   ContestDescribeReceivedExchangeShape(aContest, Result);
end;

procedure TExchangeShapeTests.Test_AnEmptyShapeMatchesNothing;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_AnEmptyShapeMatchesNothing');
   shape := TExchangeShape.Create;
   try
      CheckTrue(shape.IsEmpty, 'a new shape is empty');
      CheckEquals(0, RunOf(shape, '2I GA', @StubKnowsQTH), 'empty: no run');
      CheckFalse(StartOf(shape, '2I', @StubKnowsQTH), 'empty: no start');
      CheckEquals(0, RunOf(shape, '', @StubKnowsQTH), 'empty: no words');
   finally
      shape.Free;
   end;

   shape := ShapeOf(nil);
   try
      CheckTrue(shape.IsEmpty, 'no contest declares no shape');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_ClassThenSection;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_ClassThenSection');
   shape := TExchangeShape.Create;
   try
      shape.AddCountAndLetterClass('IOHM');
      shape.AddDomesticQTH(['DX', 'MX']);
      CheckEquals(2, shape.WordCount, 'two positions');
      CheckEquals(2, RunOf(shape, '2I GA', @StubKnowsQTH), '2I GA');
      CheckEquals(2, RunOf(shape, '2I GA 2I GA W4AFC', @StubKnowsQTH),
                  'words past the exchange are ignored');
      CheckEquals(2, RunOf(shape, '12O WCF', @StubKnowsQTH), 'two-digit count');
      CheckEquals(2, RunOf(shape, '1H DX', @StubKnowsQTH), 'DX literal');
      CheckEquals(2, RunOf(shape, '1H MX', @StubKnowsQTH), 'MX literal');
      CheckEquals(0, RunOf(shape, '2I', @StubKnowsQTH), 'class alone is no run');
      CheckEquals(0, RunOf(shape, 'GA 2I', @StubKnowsQTH), 'order is fixed');
      CheckEquals(0, RunOf(shape, '2I XX', @StubKnowsQTH), 'unknown section');
      CheckEquals(0, RunOf(shape, '2A GA', @StubKnowsQTH), 'a letter not stated');
      CheckEquals(0, RunOf(shape, '0I GA', @StubKnowsQTH), 'a count of 0');
      CheckEquals(0, RunOf(shape, '100I GA', @StubKnowsQTH), 'a count above 99');
      CheckEquals(0, RunOf(shape, '2IH GA', @StubKnowsQTH), 'two letters');
      CheckEquals(0, RunOf(shape, 'UR 2I GA', @StubKnowsQTH),
                  'the run must START at the first word given');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_LowerCaseIsFolded;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_LowerCaseIsFolded');
   shape := TExchangeShape.Create;
   try
      shape.AddCountAndLetterClass('ioHm');
      shape.AddDomesticQTH(['dx']);
      CheckEquals(2, RunOf(shape, '2i ga', @StubKnowsQTH), 'lower-case words');
      CheckEquals(2, RunOf(shape, '2h dx', @StubKnowsQTH), 'lower-case literal');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_AnAliasIsTheTablesAnswer;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_AnAliasIsTheTablesAnswer');
   shape := TExchangeShape.Create;
   try
      shape.AddCountAndLetterClass('IOHM');
      shape.AddDomesticQTH(['DX']);
      CheckEquals(2, RunOf(shape, '2I GE', @StubKnowsQTH), 'GE through the table');
      CheckEquals(0, RunOf(shape, '2I GE', @IsADIFARRLSection),
                  'the ADIF list has no GE: the table decides, not the shape');
      CheckEquals(2, RunOf(shape, '3O WCF', @IsADIFARRLSection), 'WCF in the ADIF list');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_NoTableTakesOnlyTheLiterals;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_NoTableTakesOnlyTheLiterals');
   shape := TExchangeShape.Create;
   try
      shape.AddCountAndLetterClass('IOHM');
      shape.AddDomesticQTH(['DX']);
      CheckEquals(0, RunOf(shape, '2I GA', nil), 'nil table: no section known');
      CheckEquals(2, RunOf(shape, '2I DX', nil), 'nil table: the literal still');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_CouldStartARun;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_CouldStartARun');
   shape := TExchangeShape.Create;
   try
      shape.AddCountAndLetterClass('IOHM');
      shape.AddDomesticQTH(['DX']);
      CheckTrue(StartOf(shape, '2I', @StubKnowsQTH), '2I could start one');
      CheckFalse(StartOf(shape, '5NN', @StubKnowsQTH), '5NN could not');
      CheckFalse(StartOf(shape, 'W4AFC', @StubKnowsQTH), 'a call could not');
      CheckFalse(StartOf(shape, '2I GA', @StubKnowsQTH),
                 'a whole run is MatchingRunLength''s, not a start');
      CheckFalse(StartOf(shape, '', @StubKnowsQTH), 'no word starts nothing');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_WinterFieldDayPins;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_WinterFieldDayPins');
   shape := ShapeOf(ContestIdentity(WINTERFIELDDAY));
   try
      CheckEquals(2, shape.WordCount, 'WFD: class and section');
      CheckEquals(WINTER_FIELD_DAY_CLASS_LETTERS, shape.Words[0].Letters,
                  'WFD: the letters its ValidateClass passes');
      CheckEquals(2, RunOf(shape, '2I GA', @StubKnowsQTH), 'WFD: 2I GA');
      CheckEquals(0, RunOf(shape, '5NN GA', @StubKnowsQTH), 'WFD: 5NN GA');
      CheckEquals(0, RunOf(shape, 'W4AFC', @StubKnowsQTH), 'WFD: W4AFC');
      CheckEquals(2, RunOf(shape, '3O WCF', @StubKnowsQTH), 'WFD: 3O WCF');
      CheckEquals(2, RunOf(shape, '1H MX', @StubKnowsQTH), 'WFD: MX from DX');
      CheckEquals(0, RunOf(shape, '2A GA', @StubKnowsQTH), 'WFD: A is ARRL FD''s');
   finally
      shape.Free;
   end;
end;

procedure TExchangeShapeTests.Test_ARRLFieldDayPins;
var
   shape: TExchangeShape;
begin
   BeginTest('Test_ARRLFieldDayPins');
   shape := ShapeOf(ContestIdentity(ARRLFIELDDAY));
   try
      CheckEquals(2, shape.WordCount, 'FD: class and section');
      CheckEquals(FIELD_DAY_CLASS_LETTERS, shape.Words[0].Letters,
                  'FD: the letters its ValidateClass passes');
      CheckEquals(2, RunOf(shape, '3A WCF', @StubKnowsQTH), 'FD: 3A WCF');
      CheckEquals(2, RunOf(shape, '1D DX', @StubKnowsQTH), 'FD: 1D DX');
      CheckEquals(0, RunOf(shape, '1D MX', @StubKnowsQTH), 'FD: no MX');
      CheckEquals(0, RunOf(shape, '2I GA', @StubKnowsQTH), 'FD: I is WFD''s');
      CheckEquals(0, RunOf(shape, '5NN GA', @StubKnowsQTH), 'FD: 5NN GA');
   finally
      shape.Free;
   end;
end;

(* A registry walk: exactly the two Field Days declare a shape today. A
  contest that gains one joins DECLARES_A_SHAPE here, with its own pins. *)
procedure TExchangeShapeTests.Test_OnlyTheFieldDaysDeclareAShape;
var
   contests: TContestIdentityList;
   k:        integer;
   shape:    TExchangeShape;
   expected: boolean;
begin
   BeginTest('Test_OnlyTheFieldDaysDeclareAShape');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      expected := IsLegacyContest(contests[k], ARRLFIELDDAY) or
                  IsLegacyContest(contests[k], WINTERFIELDDAY);
      shape := ShapeOf(contests[k]);
      try
         CheckTrue(expected = (not shape.IsEmpty),
                   ContestWho(contests[k]) + ' declares a received-exchange shape: expected ' +
                   BoolToStr(expected, True));
      finally
         shape.Free;
      end;
      end;
end;

procedure TExchangeShapeTests.RunAllTests;
begin
   Test_AnEmptyShapeMatchesNothing;
   Test_ClassThenSection;
   Test_LowerCaseIsFolded;
   Test_AnAliasIsTheTablesAnswer;
   Test_NoTableTakesOnlyTheLiterals;
   Test_CouldStartARun;
   Test_WinterFieldDayPins;
   Test_ARRLFieldDayPins;
   Test_OnlyTheFieldDaysDeclareAShape;
end;

end.
