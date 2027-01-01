unit uTestClusterTokens;

// THE CLUSTER COMMAND TOKEN EXPANDER.
//
// The expander is a small hand-written parser, and every case below is one it
// can get wrong in a way no compiler and no bench session would catch: a
// doubled brace meant as a literal, a brace the operator never closed, a token
// name misspelled.  The important one is the LAST of those.  An unknown token
// must survive verbatim so the operator can see the typo -- returning an empty
// string instead would send a command that is silently missing a field, and
// against a live cluster that reads as the cluster misbehaving.
//
// The segment flags are pinned too, because a caller that shows which text was
// substituted depends on them.  ComposeClusterCommand, which decides what goes
// out and what is refused, is pinned at the end.

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClusterTokensTests = class(TTestCase)
   protected
      procedure TestPlainTextIsUntouched;
      procedure TestSingleTokenExpands;
      procedure TestTokenIsCaseInsensitive;
      procedure TestTokenToleratesSpaces;
      procedure TestUnknownTokenSurvivesVerbatim;
      procedure TestTokenAtStartAndEnd;
      procedure TestTwoTokensAdjacent;
      procedure TestDoubledBraceIsLiteral;
      procedure TestUnterminatedBraceIsLiteral;
      procedure TestEmptyBracesAreUnknown;
      procedure TestEmptySourceGivesNoSegments;
      procedure TestLiteralRunsAreNotFragmented;
      procedure TestSubstitutedFlagMarksOnlyTheValue;
      procedure TestAKnownTokenWithNoValueStaysAsTyped;
      procedure TestComposeSendsAKnownValue;
      procedure TestComposeBlocksOnAnEmptyValue;
      procedure TestComposeNamesTheFirstEmptyToken;
      procedure TestComposeSendsAnUnknownToken;
      procedure TestComposeDoesNotBlockOnEscapedBraces;
      procedure TestComposeDoesNotReparseAValue;
      procedure TestComposeCapsTheLength;
      procedure TestNilLookupLeavesEverythingVerbatim;
      procedure TestNormalizeTrimsAndUpcases;
      procedure TestCountryTokenNeedsAPrefix;
      procedure TestContinentTokenIsTheCodeNotTheName;
      procedure TestAnUnknownStationValueLeavesTheTokenVerbatim;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, uClusterTokens;

// The test vocabulary.  MY_EMPTY and MY_BLANK are KNOWN tokens with no value.
function TestLookup(const Token: string; out Value: string): boolean;
begin
   Result := True;
   Value := '';

   if Token = 'MY_CALL' then
      begin
      Value := 'NY4I';
      end
   else if Token = 'MY_GRID' then
      begin
      Value := 'EL88';
      end
   else if Token = 'MY_EMPTY' then
      begin
      Value := '';
      end
   else if Token = 'MY_BLANK' then
      begin
      Value := '   ';
      end
   else if Token = 'MY_BRACES' then
      begin
      Value := '{MY_EMPTY}';
      end
   else
      begin
      Result := False;
      end;
end;

procedure TClusterTokensTests.TestPlainTextIsUntouched;
begin
   BeginTest('TestPlainTextIsUntouched');
   CheckEquals('SH/DX 50',
               SegmentsToText(ExpandClusterSegments('SH/DX 50', TestLookup)),
               'text with no braces passes through');
end;

procedure TClusterTokensTests.TestSingleTokenExpands;
begin
   BeginTest('TestSingleTokenExpands');
   CheckEquals('SET/QTH NY4I',
               SegmentsToText(ExpandClusterSegments('SET/QTH {MY_CALL}', TestLookup)),
               'a known token is replaced by its value');
end;

procedure TClusterTokensTests.TestTokenIsCaseInsensitive;
begin
   BeginTest('TestTokenIsCaseInsensitive');
   CheckEquals('NY4I',
               SegmentsToText(ExpandClusterSegments('{my_call}', TestLookup)),
               'a lower-case token name still matches');
end;

procedure TClusterTokensTests.TestTokenToleratesSpaces;
begin
   BeginTest('TestTokenToleratesSpaces');
   CheckEquals('NY4I',
               SegmentsToText(ExpandClusterSegments('{  MY_CALL  }', TestLookup)),
               'spaces inside the braces are trimmed');
end;

procedure TClusterTokensTests.TestUnknownTokenSurvivesVerbatim;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestUnknownTokenSurvivesVerbatim');
   Segments := ExpandClusterSegments('SET/QTH {MY_TYPO}', TestLookup);
   CheckEquals('SET/QTH {MY_TYPO}', SegmentsToText(Segments),
               'an unrecognised token is left alone, braces included');
   CheckEquals(1, Length(Segments),
               'and stays part of the surrounding literal run');
   CheckFalse(Segments[0].Substituted,
              'an unrecognised token is not marked as substituted');
end;

procedure TClusterTokensTests.TestTokenAtStartAndEnd;
begin
   BeginTest('TestTokenAtStartAndEnd');
   CheckEquals('NY4I is at EL88',
               SegmentsToText(ExpandClusterSegments('{MY_CALL} is at {MY_GRID}', TestLookup)),
               'tokens at both ends of the string expand');
end;

procedure TClusterTokensTests.TestTwoTokensAdjacent;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestTwoTokensAdjacent');
   Segments := ExpandClusterSegments('{MY_CALL}{MY_GRID}', TestLookup);
   CheckEquals('NY4IEL88', SegmentsToText(Segments),
               'back-to-back tokens both expand');
   CheckEquals(1, Length(Segments),
               'two adjacent substitutions merge into one run');
   CheckTrue(Segments[0].Substituted, 'and that run is marked substituted');
end;

procedure TClusterTokensTests.TestDoubledBraceIsLiteral;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestDoubledBraceIsLiteral');
   Segments := ExpandClusterSegments('{{MY_CALL}}', TestLookup);
   CheckEquals('{MY_CALL}', SegmentsToText(Segments),
               'doubled braces escape to single ones and suppress expansion');
   CheckFalse(Segments[0].Substituted,
              'an escaped brace is literal text, not a substitution');
end;

procedure TClusterTokensTests.TestUnterminatedBraceIsLiteral;
begin
   BeginTest('TestUnterminatedBraceIsLiteral');
   CheckEquals('SH/DX {MY_CALL',
               SegmentsToText(ExpandClusterSegments('SH/DX {MY_CALL', TestLookup)),
               'a brace the operator never closed emits the rest verbatim');
end;

procedure TClusterTokensTests.TestEmptyBracesAreUnknown;
begin
   BeginTest('TestEmptyBracesAreUnknown');
   CheckEquals('{}',
               SegmentsToText(ExpandClusterSegments('{}', TestLookup)),
               'an empty token name is simply unrecognised');
end;

procedure TClusterTokensTests.TestEmptySourceGivesNoSegments;
begin
   BeginTest('TestEmptySourceGivesNoSegments');
   CheckEquals(0, Length(ExpandClusterSegments('', TestLookup)),
               'an empty command produces no segments');
   CheckEquals('', SegmentsToText(ExpandClusterSegments('', TestLookup)),
               'and no text');
end;

procedure TClusterTokensTests.TestLiteralRunsAreNotFragmented;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestLiteralRunsAreNotFragmented');
   Segments := ExpandClusterSegments('SH/DX 50', TestLookup);
   CheckEquals(1, Length(Segments),
               'eight literal characters are ONE segment, not eight');
end;

procedure TClusterTokensTests.TestSubstitutedFlagMarksOnlyTheValue;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestSubstitutedFlagMarksOnlyTheValue');
   Segments := ExpandClusterSegments('DE {MY_CALL} K', TestLookup);
   CheckEquals(3, Length(Segments), 'literal, value, literal');

   CheckEquals('DE ', Segments[0].Text, 'the leading literal');
   CheckFalse(Segments[0].Substituted, 'which is not substituted');

   CheckEquals('NY4I', Segments[1].Text, 'the substituted value');
   CheckTrue(Segments[1].Substituted, 'which IS substituted');

   CheckEquals(' K', Segments[2].Text, 'the trailing literal');
   CheckFalse(Segments[2].Substituted, 'which is not substituted');
end;

procedure TClusterTokensTests.TestAKnownTokenWithNoValueStaysAsTyped;
var
   Segments: TClusterSegments;
begin
   BeginTest('TestAKnownTokenWithNoValueStaysAsTyped');
   Segments := ExpandClusterSegments('A{MY_EMPTY}B', TestLookup);
   CheckEquals('A{MY_EMPTY}B', SegmentsToText(Segments),
               'a known token with no value does not vanish');
   CheckEquals(1, Length(Segments), 'and is part of the literal run');
   CheckFalse(Segments[0].Substituted, 'nothing was substituted');
end;

procedure TClusterTokensTests.TestNilLookupLeavesEverythingVerbatim;
begin
   BeginTest('TestNilLookupLeavesEverythingVerbatim');
   CheckEquals('DE {MY_CALL} K',
               SegmentsToText(ExpandClusterSegments('DE {MY_CALL} K', nil)),
               'with no vocabulary, nothing is recognised and nothing is lost');
end;

procedure TClusterTokensTests.TestNormalizeTrimsAndUpcases;
begin
   BeginTest('TestNormalizeTrimsAndUpcases');
   CheckEquals('MY_CALL', NormalizeClusterToken('  my_call  '), 'trimmed and upcased');
   CheckEquals('MY_CALL', NormalizeClusterToken('MY_CALL'), 'already normal');
   CheckEquals('', NormalizeClusterToken('   '), 'all spaces normalises to empty');
   CheckEquals('', NormalizeClusterToken(''), 'empty stays empty');
   CheckEquals('SH/DX50', NormalizeClusterToken('sh/dx50'),
               'digits and punctuation are left as they are');
end;

procedure TClusterTokensTests.TestCountryTokenNeedsAPrefix;
var
   value: string;
begin
   BeginTest('TestCountryTokenNeedsAPrefix');
   CheckTrue(ClusterCountryTokenValue('K', value), 'a prefix is a value');
   CheckEquals('K', value, 'as it is');
   CheckTrue(ClusterCountryTokenValue(' dl ', value), 'spaces and case are tolerated');
   CheckEquals('DL', value, 'trimmed and upper-cased');
   CheckFalse(ClusterCountryTokenValue('', value),
              'a station that could not be placed has no prefix, and no filter is built');
   CheckFalse(ClusterCountryTokenValue('   ', value), 'blanks are no prefix');
   CheckEquals('', value, 'and nothing is left in the value');
end;

procedure TClusterTokensTests.TestContinentTokenIsTheCodeNotTheName;
var
   value: string;
begin
   BeginTest('TestContinentTokenIsTheCodeNotTheName');
   CheckTrue(ClusterContinentTokenValue('NA', value), 'NA');
   CheckEquals('NA', value, 'the code');
   CheckTrue(ClusterContinentTokenValue('eu', value), 'case is tolerated');
   CheckEquals('EU', value, 'upper-cased');
   CheckTrue(ClusterContinentTokenValue('SA', value), 'SA');
   CheckTrue(ClusterContinentTokenValue('AF', value), 'AF');
   CheckTrue(ClusterContinentTokenValue('AS', value), 'AS');
   CheckTrue(ClusterContinentTokenValue('OC', value), 'OC');
   CheckTrue(ClusterContinentTokenValue('AN', value), 'AN');
   CheckFalse(ClusterContinentTokenValue('NONE', value),
              'an unplaced station holds NONE, which is not a continent');
   CheckEquals('', value, 'and nothing is left in the value');
   CheckFalse(ClusterContinentTokenValue('North America', value),
              'a display name is not a code');
   CheckFalse(ClusterContinentTokenValue('', value), 'empty');
end;

(* A lookup that says no leaves the token as typed.  Built on the two station
  value rules. *)
function StationLookup(const Token: string; out Value: string): boolean;
begin
   Result := False;
   Value := '';
   if Token = 'MY_CTY' then
      begin
      Result := ClusterCountryTokenValue('', Value);
      end
   else if Token = 'MY_CONT' then
      begin
      Result := ClusterContinentTokenValue('NA', Value);
      end;
end;

procedure TClusterTokensTests.TestAnUnknownStationValueLeavesTheTokenVerbatim;
begin
   BeginTest('TestAnUnknownStationValueLeavesTheTokenVerbatim');
   CheckEquals('set/dx/filter spottercty={MY_CTY} and spottercont=NA',
               SegmentsToText(ExpandClusterSegments(
                  'set/dx/filter spottercty={MY_CTY} and spottercont={MY_CONT}',
                  StationLookup)),
               'the unknown country stays visible, the known continent expands');
end;

procedure TClusterTokensTests.TestComposeSendsAKnownValue;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeSendsAKnownValue');
   CheckTrue(ComposeClusterCommand('SET/QTH {MY_GRID}', TestLookup, wire, blocking),
             'a command with every value may be sent');
   CheckEquals('SET/QTH EL88', string(wire), 'expanded');
   CheckEquals('', blocking, 'nothing blocks it');
end;

procedure TClusterTokensTests.TestComposeBlocksOnAnEmptyValue;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeBlocksOnAnEmptyValue');
   CheckFalse(ComposeClusterCommand('A={ my_empty } B={MY_CALL}', TestLookup,
                                    wire, blocking),
              'a known token with no value blocks the command');
   CheckEquals('MY_EMPTY', blocking, 'the token is named, normalised');
   CheckEquals('A={ my_empty } B=NY4I', string(wire),
               'it stays as typed and the rest expands');
   CheckFalse(ComposeClusterCommand('{MY_BLANK}', TestLookup, wire, blocking),
              'blanks are no value');
end;

procedure TClusterTokensTests.TestComposeNamesTheFirstEmptyToken;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeNamesTheFirstEmptyToken');
   CheckFalse(ComposeClusterCommand('{MY_BLANK} {MY_EMPTY}', TestLookup,
                                    wire, blocking), 'blocked');
   CheckEquals('MY_BLANK', blocking, 'the first one');
   CheckEquals('{MY_BLANK} {MY_EMPTY}', string(wire), 'both stay in braces');
end;

procedure TClusterTokensTests.TestComposeSendsAnUnknownToken;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeSendsAnUnknownToken');
   CheckTrue(ComposeClusterCommand('SET/QTH {MY_TYPO}', TestLookup, wire, blocking),
             'an unknown token does not block');
   CheckEquals('SET/QTH {MY_TYPO}', string(wire), 'sent as typed');
end;

procedure TClusterTokensTests.TestComposeDoesNotBlockOnEscapedBraces;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeDoesNotBlockOnEscapedBraces');
   CheckTrue(ComposeClusterCommand('{{MY_EMPTY}}', TestLookup, wire, blocking),
             'an escaped brace is literal text');
   CheckEquals('{MY_EMPTY}', string(wire), 'one level of braces comes off');
end;

procedure TClusterTokensTests.TestComposeDoesNotReparseAValue;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeDoesNotReparseAValue');
   CheckTrue(ComposeClusterCommand('{MY_BRACES}', TestLookup, wire, blocking),
             'a value is not read as a template');
   CheckEquals('{MY_EMPTY}', string(wire), 'the value as it is');
end;

procedure TClusterTokensTests.TestComposeCapsTheLength;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestComposeCapsTheLength');
   CheckTrue(ComposeClusterCommand(StringOfChar('A', 250), TestLookup, wire, blocking),
             'at the limit it is sent');
   CheckEquals(250, Length(wire), 'whole');
   CheckFalse(ComposeClusterCommand(StringOfChar('A', 249) + '{MY_CALL}', TestLookup,
                                    wire, blocking), 'grown past the limit it is refused');
   CheckEquals('', blocking, 'and no token is blamed');
   CheckEquals(253, Length(wire), 'the text is not cut');
end;

procedure TClusterTokensTests.RunAllTests;
begin
   TestComposeSendsAKnownValue;
   TestComposeBlocksOnAnEmptyValue;
   TestComposeNamesTheFirstEmptyToken;
   TestComposeSendsAnUnknownToken;
   TestComposeDoesNotBlockOnEscapedBraces;
   TestComposeDoesNotReparseAValue;
   TestComposeCapsTheLength;
   TestCountryTokenNeedsAPrefix;
   TestContinentTokenIsTheCodeNotTheName;
   TestAnUnknownStationValueLeavesTheTokenVerbatim;
   TestPlainTextIsUntouched;
   TestSingleTokenExpands;
   TestTokenIsCaseInsensitive;
   TestTokenToleratesSpaces;
   TestUnknownTokenSurvivesVerbatim;
   TestTokenAtStartAndEnd;
   TestTwoTokensAdjacent;
   TestDoubledBraceIsLiteral;
   TestUnterminatedBraceIsLiteral;
   TestEmptyBracesAreUnknown;
   TestEmptySourceGivesNoSegments;
   TestLiteralRunsAreNotFragmented;
   TestSubstitutedFlagMarksOnlyTheValue;
   TestAKnownTokenWithNoValueStaysAsTyped;
   TestNilLookupLeavesEverythingVerbatim;
   TestNormalizeTrimsAndUpcases;
end;

end.
