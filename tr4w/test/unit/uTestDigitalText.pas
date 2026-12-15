unit uTestDigitalText;
{$I ..\..\src\tr4w.inc}

(*
  RECEIVED DIGITAL TEXT AS LINES OF TOKENS (issue 460, stage 1), pure: no UI,
  no radio, no engine.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uDigitalText, uExchangeShape;

type
   TDigitalTextTests = class(TTestCase)
   private
      FAsked:     string;     // the calls OnClassifyCall was asked about
      function Dupes(const aCall: AnsiString): TDigitalCallClass;
   protected
      procedure Test_CQStream;
      procedure Test_ACallSplitAcrossChunks;
      procedure Test_AWordBecomesACallOnlyAtItsTerminator;
      procedure Test_TheWordsThatAreNotCalls;
      procedure Test_TheCalls;
      procedure Test_TheDotEndsAWord;
      procedure Test_RingTrimByLines;
      procedure Test_RingTrimByBytes;
      procedure Test_DirectionStartsALine;
      procedure Test_ControlAndHighBytes;
      procedure Test_NoBlankLines;
      procedure Test_LinesWrapAtTheSetColumn;
      procedure Test_VersionAndRevision;
      procedure Test_ClickActionTable;
      procedure Test_DupeCallback;
      procedure Test_TheWinterFieldDayExchangeRuns;
      procedure Test_NoRunsWithoutAShapeOrOnATXLine;
      procedure Test_TwoRunsInOneLineAndTheOpenWord;
   public
      procedure RunAllTests; override;
   end;

implementation

(* Exact bytes, built one AnsiChar at a time (no code-page conversion). *)
function RawBytes(const aBytes: array of byte): AnsiString;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aBytes) do
      begin
      Result := Result + AnsiChar(aBytes[i]);
      end;
end;

(* One line as kind letters and text: W = word, C = call, S = space. *)
function Shape(aLine: TDigitalLine): string;
var
   i: integer;
   k: string;
begin
   Result := '';
   for i := 0 to aLine.TokenCount - 1 do
      begin
      case aLine.Tokens[i].Kind of
         dtkWord:  k := 'W';
         dtkCall:  k := 'C';
         else      k := 'S';
      end;
      if i > 0 then
         begin
         Result := Result + '|';
         end;
      Result := Result + k + ':' + string(aLine.Tokens[i].Text);
      end;
end;

(* K1ABC is a dupe, W4AFC a new multiplier, every other call neither. *)
function TDigitalTextTests.Dupes(const aCall: AnsiString): TDigitalCallClass;
begin
   FAsked := FAsked + string(aCall) + ';';
   if aCall = 'K1ABC' then
      begin
      Result := dccDupe;
      end
   else if aCall = 'W4AFC' then
      begin
      Result := dccNewMult;
      end
   else
      begin
      Result := dccNone;
      end;
end;

procedure TDigitalTextTests.Test_CQStream;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_CQStream');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('CQ CQ de W4AFC W4AFC K'#13#10, False);
      CheckEquals(1, t.LineCount, 'one line');
      CheckEquals('W:CQ|S: |W:CQ|S: |W:de|S: |C:W4AFC|S: |C:W4AFC|S: |W:K',
                  Shape(t.Line[0]), 'the tokens');
      CheckEquals('CQ CQ de W4AFC W4AFC K', string(t.Line[0].Text), 'the text');
      CheckFalse(t.Line[0].IsTx, 'RX');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_ACallSplitAcrossChunks;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_ACallSplitAcrossChunks');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('de W4', False);
      t.Feed('A', False);
      t.Feed('FC k', False);
      CheckEquals(1, t.LineCount, 'one line');
      CheckEquals('W:de|S: |C:W4AFC|S: |W:k', Shape(t.Line[0]), 'one call, not two words');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_AWordBecomesACallOnlyAtItsTerminator;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_AWordBecomesACallOnlyAtItsTerminator');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('W4AFC', False);
      CheckEquals('W:W4AFC', Shape(t.Line[0]), 'still a word');
      t.Feed(' ', False);
      CheckEquals('C:W4AFC|S: ', Shape(t.Line[0]), 'a call at its terminator');
      t.Feed('N4KIN', False);
      CheckEquals('C:W4AFC|S: |W:N4KIN', Shape(t.Line[0]), 'the next one is open');
      t.Feed(#13, False);
      CheckEquals('C:W4AFC|S: |C:N4KIN', Shape(t.Line[0]), 'CR ends it too');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_TheWordsThatAreNotCalls;
var
   t: TDigitalTokenizer;
   i: integer;
   words: array[0..8] of AnsiString;
begin
   BeginTest('Test_TheWordsThatAreNotCalls');
   words[0] := 'CQ';
   words[1] := 'DE';
   words[2] := 'K';
   words[3] := '5NN';
   words[4] := '73';
   words[5] := 'TEST';
   words[6] := '5nn';
   words[7] := 'W4AFCWXYZ';
   words[8] := '123';
   for i := 0 to 8 do
      begin
      CheckFalse(DigitalWordIsCall(words[i]), 'not a call: ' + string(words[i]));
      end;
   t := TDigitalTokenizer.Create;
   try
      t.Feed('CQ DE K 5NN 73 TEST ', False);
      for i := 0 to t.Line[0].TokenCount - 1 do
         begin
         CheckFalse(t.Line[0].Tokens[i].Kind = dtkCall, 'no call token ' + IntToStr(i));
         end;
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_TheCalls;
var
   i: integer;
   calls: array[0..6] of AnsiString;
begin
   BeginTest('Test_TheCalls');
   calls[5] := 'w4afc';
   calls[6] := 've3xyz/p';
   calls[0] := 'W4AFC';
   calls[1] := 'K1ABC';
   calls[2] := 'VE3XYZ/P';
   calls[3] := 'N4KIN';
   calls[4] := 'W1AW';
   for i := 0 to 6 do
      begin
      CheckTrue(DigitalWordIsCall(calls[i]), 'a call: ' + string(calls[i]));
      end;
end;

procedure TDigitalTextTests.Test_TheDotEndsAWord;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_TheDotEndsAWord');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('W4AFC.K', False);
      CheckEquals('C:W4AFC|S:.|W:K', Shape(t.Line[0]), 'the dot is a separator');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_RingTrimByLines;
var
   t: TDigitalTokenizer;
   i: integer;
begin
   BeginTest('Test_RingTrimByLines');
   t := TDigitalTokenizer.Create;
   try
      t.MaxLines := 3;
      for i := 1 to 5 do
         begin
         t.Feed('W' + AnsiString(IntToStr(i)) + 'AB'#13#10, False);
         end;
      CheckEquals(3, t.LineCount, 'three kept');
      CheckEquals(2, t.TrimmedCount, 'two dropped');
      CheckEquals('C:W3AB', Shape(t.Line[0]), 'oldest kept');
      CheckEquals('C:W5AB', Shape(t.Line[2]), 'newest kept');
      (* the word being received sits in the newest line and survives a trim *)
      t.Feed('K', False);
      t.Feed(#13#10'W6A', False);
      t.Feed(#13#10'W7A', False);
      t.Feed('B', False);
      CheckEquals('W:W7AB', Shape(t.Line[t.LineCount - 1]), 'still open, so a word');
      CheckEquals(3, t.LineCount, 'still three');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_RingTrimByBytes;
var
   t: TDigitalTokenizer;
   i: integer;
   j: integer;
begin
   BeginTest('Test_RingTrimByBytes');
   t := TDigitalTokenizer.Create;
   try
      t.MaxBytes := 40;
      for i := 1 to 20 do
         begin
         t.Feed('ABCDEFGHIJ'#13#10, False);
         end;
      CheckTrue(t.ByteCount <= 40, 'under the cap');
      CheckTrue(t.LineCount >= 1, 'a line stays');
      CheckTrue(t.TrimmedCount > 0, 'some dropped');
      for i := 0 to t.LineCount - 1 do
         begin
         CheckEquals('W:ABCDEFGHIJ', Shape(t.Line[i]), 'whole lines only');
         end;
      (* one line longer than the cap is never cut: it is the newest *)
      t.Feed('W4AFC W4AFC W4AFC W4AFC W4AFC W4AFC W4AFC W4AFC', False);
      CheckEquals(1, t.LineCount, 'the long line alone');
      j := t.Line[0].TokenCount;
      CheckEquals(15, j, 'its tokens are all there');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_DirectionStartsALine;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_DirectionStartsALine');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('CQ ', False);
      t.Feed('CQ DE NY4I ', True);
      t.Feed('NY4I W4AFC ', False);
      CheckEquals(3, t.LineCount, 'three lines');
      CheckFalse(t.Line[0].IsTx, 'RX first');
      CheckTrue(t.Line[1].IsTx, 'then TX');
      CheckFalse(t.Line[2].IsTx, 'then RX');
      CheckTrue(t.Line[1].Tokens[0].IsTx, 'the token carries it');
      CheckEquals('W:CQ|S: |W:DE|S: |C:NY4I|S: ', Shape(t.Line[1]), 'TX line');
      CheckEquals('C:NY4I|S: |C:W4AFC|S: ', Shape(t.Line[2]), 'RX calls');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_ControlAndHighBytes;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_ControlAndHighBytes');
   t := TDigitalTokenizer.Create;
   try
      (* The bytes are built one AnsiChar at a time: a string LITERAL holding
        #200 or #255 is converted through the system code page when it reaches
        an AnsiString parameter, so the test would feed something other than
        the bytes it names (the real input is raw bytes from fldigi). *)
      t.Feed(RawBytes([65, 7, 66, 9, 9, 67, 200, 68, 255]), False);
      CheckEquals(1, t.LineCount, 'bell and tab break no line');
      CheckEquals(4, t.Line[0].TokenCount - 1, 'five tokens');
      CheckTrue(t.Line[0].Text = RawBytes([65, 32, 66, 32, 32, 67, 200, 68, 255]),
                'control bytes are spaces, high bytes stay');
      CheckTrue(t.Line[0].Tokens[4].Text = RawBytes([67, 200, 68, 255]), 'the high bytes are one word');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_NoBlankLines;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_NoBlankLines');
   t := TDigitalTokenizer.Create;
   try
      t.Feed(#13#10#13#10, False);
      CheckEquals(0, t.LineCount, 'nothing yet');
      t.Feed('A'#13#10#13#10#13#10'B', False);
      CheckEquals(2, t.LineCount, 'two lines');
      t.Clear;
      CheckEquals(0, t.LineCount, 'cleared');
      t.Feed('X', False);
      CheckEquals('W:X', Shape(t.Line[0]), 'usable after Clear');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_LinesWrapAtTheSetColumn;
var
   t: TDigitalTokenizer;
   i: integer;
begin
   BeginTest('Test_LinesWrapAtTheSetColumn');
   t := TDigitalTokenizer.Create;
   try
      t.LineWrap := 40;
      for i := 1 to 10 do
         begin
         t.Feed('THE QUICK BROWN FOX JUMPED ', False);
         end;
      t.Feed(StringOfChar('Z', 100), False);
      Check(t.LineCount > 5, 'several lines');
      for i := 0 to t.LineCount - 1 do
         begin
         Check(Length(t.Line[i].Text) <= 40, 'line ' + IntToStr(i) + ' fits 40 columns');
         end;
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_VersionAndRevision;
var
   t: TDigitalTokenizer;
   v: integer;
begin
   BeginTest('Test_VersionAndRevision');
   t := TDigitalTokenizer.Create;
   try
      CheckEquals(0, t.Version, 'starts at 0');
      t.Feed('AB'#13#10'CD', False);
      CheckTrue(t.Version > 0, 'moved');
      v := t.Version;
      t.Feed('', False);
      CheckEquals(v, t.Version, 'an empty chunk changes nothing');
      t.Feed('E', False);
      CheckTrue(t.Version > v, 'moved again');
      CheckTrue(t.Line[1].Revision > v, 'the newest line is newer than v');
      CheckTrue(t.Line[0].Revision <= v, 'the first line is not');
   finally
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_ClickActionTable;
var
   call:  TDigitalToken;
   wrd:   TDigitalToken;
   space: TDigitalToken;
begin
   BeginTest('Test_ClickActionTable');
   call  := TDigitalToken.Create('W4AFC', dtkCall, False);
   wrd   := TDigitalToken.Create('59', dtkWord, False);
   space := TDigitalToken.Create(' ', dtkSpace, False);
   try
      CheckTrue(DigitalClickAction(call, True, False) = dcaSetCall, 'call, empty window');
      CheckTrue(DigitalClickAction(call, False, False) = dcaReplaceCall, 'call, filled window');
      CheckTrue(DigitalClickAction(wrd, True, False) = dcaAppendExchange, 'word, empty window');
      CheckTrue(DigitalClickAction(wrd, False, False) = dcaAppendExchange, 'word, filled window');
      CheckTrue(DigitalClickAction(space, True, False) = dcaNone, 'space, empty');
      CheckTrue(DigitalClickAction(space, False, True) = dcaNone, 'space, extend');
      CheckTrue(DigitalClickAction(call, True, True) = dcaSetCall, 'extend, empty window');
      CheckTrue(DigitalClickAction(call, False, True) = dcaAppendExchange, 'extend, filled window');
      CheckTrue(DigitalClickAction(nil, True, False) = dcaNone, 'no token');
   finally
      call.Free;
      wrd.Free;
      space.Free;
   end;
end;

procedure TDigitalTextTests.Test_DupeCallback;
var
   t: TDigitalTokenizer;
begin
   BeginTest('Test_DupeCallback');
   t := TDigitalTokenizer.Create;
   try
      t.Feed('K1ABC ', False);
      CheckFalse(t.Line[0].Tokens[0].Dupe, 'no callback, no flag');
      CheckFalse(t.Line[0].Tokens[0].NewMult, 'no callback, no mult flag');
      CheckTrue(t.Line[0].Tokens[0].CallClass = dccNone, 'no callback, no class');
      t.OnClassifyCall := Dupes;
      FAsked := '';
      t.Feed('K1ABC W4AFC CQ K1AB', False);
      CheckEquals('K1ABC;W4AFC;', FAsked, 'asked for each complete call only');
      CheckTrue(t.Line[0].Tokens[2].Dupe, 'K1ABC is a dupe');
      CheckFalse(t.Line[0].Tokens[2].NewMult, 'a dupe is not also a mult');
      CheckFalse(t.Line[0].Tokens[4].Dupe, 'W4AFC is not a dupe');
      CheckTrue(t.Line[0].Tokens[4].NewMult, 'W4AFC is a new multiplier');
      CheckFalse(t.Line[0].Tokens[6].Dupe, 'CQ is not asked');
      CheckFalse(t.Line[0].Tokens[6].NewMult, 'CQ is not a mult');
      t.Feed(' ', False);
      CheckEquals('K1ABC;W4AFC;K1AB;', FAsked, 'the open word is asked at its terminator');
      CheckTrue(t.Line[0].Tokens[8].CallClass = dccNone, 'K1AB is neither');
   finally
      t.Free;
   end;
end;

(* A stand-in for the domestic table: GA and SC are sections, nothing else. *)
function StubKnowsQTH(const aQTH: string): boolean;
begin
   Result := (aQTH = 'GA') or (aQTH = 'SC');
end;

(* Winter Field Day's received exchange as its class states it: a count and
  one of I O H M, then a section (or DX / MX). *)
function NewWFDShape: TExchangeShape;
begin
   Result := TExchangeShape.Create;
   Result.AddCountAndLetterClass('IOHM');
   Result.AddDomesticQTH(['DX', 'MX']);
end;

(* The runs of a line as "first-last" per run, joined by ';'. *)
function RunsOf(aLine: TDigitalLine; aShape: TExchangeShape;
                aOpenWord: TDigitalToken): string;
var
   first: TDigitalRunBounds;
   last:  TDigitalRunBounds;
   i:     integer;
begin
   Result := '';
   FindDigitalExchangeRuns(aLine, aShape, @StubKnowsQTH, aOpenWord, first, last);
   for i := 0 to Length(first) - 1 do
      begin
      if first[i] = i then
         begin
         Result := Result + IntToStr(first[i]) + '-' + IntToStr(last[i]) + ';';
         end;
      end;
end;

procedure TDigitalTextTests.Test_TheWinterFieldDayExchangeRuns;
var
   t:     TDigitalTokenizer;
   shape: TExchangeShape;
   first: TDigitalRunBounds;
   last:  TDigitalRunBounds;
begin
   BeginTest('Test_TheWinterFieldDayExchangeRuns');
   t := TDigitalTokenizer.Create;
   shape := NewWFDShape;
   try
      (* NY4I's example: tokens 0 W4TA 2 de 4 W4AFC 6 UR 8 2I 10 GA 12 2I 14 GA 16 W4AFC *)
      t.Feed('W4TA de W4AFC UR 2I GA 2I GA W4AFC'#13, False);
      CheckEquals('8-10;12-14;', RunsOf(t.Line[0], shape, t.OpenWord), 'the class and section, twice');
      FindDigitalExchangeRuns(t.Line[0], shape, @StubKnowsQTH, t.OpenWord, first, last);
      CheckEquals(8, first[10], 'the second word of a run knows its first');
      CheckEquals(8, first[9], 'so does the space between');
      CheckEquals(-1, first[16], 'the call after it is in none');
      CheckEquals('2I GA', string(DigitalRunText(t.Line[0], first[10], last[10])), 'the run, as text');
      CheckEquals('', string(DigitalRunText(t.Line[0], -1, -1)), 'no run, no text');

      (* a report and a section are not an exchange *)
      t.Feed('5NN GA'#13, False);
      CheckEquals('', RunsOf(t.Line[1], shape, t.OpenWord), '5NN GA');

      (* lower case, as PSK31 operators type it *)
      t.Feed('ur 1h sc'#13, False);
      CheckEquals('2-4;', RunsOf(t.Line[2], shape, t.OpenWord), 'lower case matches');
      CheckEquals('1h sc', string(DigitalRunText(t.Line[2], 2, 4)), 'and keeps its case');

      (* not a known section, and a class letter not stated *)
      t.Feed('2I ZZ 2A GA'#13, False);
      CheckEquals('', RunsOf(t.Line[3], shape, t.OpenWord), 'neither fits');
   finally
      shape.Free;
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_NoRunsWithoutAShapeOrOnATXLine;
var
   t:     TDigitalTokenizer;
   shape: TExchangeShape;
   empty: TExchangeShape;
begin
   BeginTest('Test_NoRunsWithoutAShapeOrOnATXLine');
   t := TDigitalTokenizer.Create;
   shape := NewWFDShape;
   empty := TExchangeShape.Create;
   try
      t.Feed('UR 2I GA'#13, False);
      CheckEquals('', RunsOf(t.Line[0], nil, t.OpenWord), 'no shape: a contest that states none');
      CheckEquals('', RunsOf(t.Line[0], empty, t.OpenWord), 'an empty shape');
      t.Feed('UR 2I GA'#13, True);
      CheckEquals('', RunsOf(t.Line[1], shape, t.OpenWord), 'what WE sent is never highlighted');
   finally
      empty.Free;
      shape.Free;
      t.Free;
   end;
end;

procedure TDigitalTextTests.Test_TwoRunsInOneLineAndTheOpenWord;
var
   t:     TDigitalTokenizer;
   shape: TExchangeShape;
begin
   BeginTest('Test_TwoRunsInOneLineAndTheOpenWord');
   t := TDigitalTokenizer.Create;
   shape := NewWFDShape;
   try
      (* tokens 0 3O 2 SC 4 TU 6 1M 8 DX *)
      t.Feed('3O SC TU 1M DX'#13, False);
      CheckEquals('0-2;6-8;', RunsOf(t.Line[0], shape, t.OpenWord), 'two runs, a word between');
      (* a run never crosses a line *)
      t.Feed('2I'#13'GA'#13, False);
      CheckEquals(3, t.LineCount, 'three lines');
      CheckEquals('', RunsOf(t.Line[1], shape, t.OpenWord), 'class alone');
      CheckEquals('', RunsOf(t.Line[2], shape, t.OpenWord), 'section alone');
      (* the word still being received is not looked at *)
      t.Feed('2I G', False);
      CheckEquals('', RunsOf(t.Line[3], shape, t.OpenWord), 'G is still arriving');
      t.Feed('A ', False);
      CheckEquals('0-2;', RunsOf(t.Line[3], shape, t.OpenWord), 'whole now');
   finally
      shape.Free;
      t.Free;
   end;
end;

procedure TDigitalTextTests.RunAllTests;
begin
   Test_CQStream;
   Test_ACallSplitAcrossChunks;
   Test_AWordBecomesACallOnlyAtItsTerminator;
   Test_TheWordsThatAreNotCalls;
   Test_TheCalls;
   Test_TheDotEndsAWord;
   Test_RingTrimByLines;
   Test_RingTrimByBytes;
   Test_DirectionStartsALine;
   Test_ControlAndHighBytes;
   Test_NoBlankLines;
   Test_LinesWrapAtTheSetColumn;
   Test_VersionAndRevision;
   Test_ClickActionTable;
   Test_DupeCallback;
   Test_TheWinterFieldDayExchangeRuns;
   Test_NoRunsWithoutAShapeOrOnATXLine;
   Test_TwoRunsInOneLineAndTheOpenWord;
end;

end.
