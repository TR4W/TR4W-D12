unit uTestPrefsSearch;
{$I ..\..\src\tr4w.inc}
{
  The Preferences search ranking.

  WHY THIS IS TESTED AT ALL. Search is the kind of feature that looks like it
  works: type something, get rows. What it cannot show you is the row it should
  have returned and did not. Typing 'far' and getting nothing for FARNSWORTH is
  invisible unless someone happens to try that exact word -- so the words are
  pinned here instead.

  The cases are written as an operator's keystrokes, not as unit inputs: what a
  long-time TR4W user would type, and what someone who has never seen Ctrl-J
  would type for the same setting. Both must find it, which is the whole reason
  the legacy command name is in the index alongside the caption.
}

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uPrefsSearch;

type
   TPrefsSearchTests = class(TTestCase)
   protected
      procedure Test_EmptyNeedleMatchesNothing;
      procedure Test_TheOldCtrlJNameStillFindsIt;
      procedure Test_TheNewCaptionFindsIt;
      procedure Test_PartialWordFindsIt;
      procedure Test_CaseIsIrrelevant;
      procedure Test_CaptionOutranksCommand;
      procedure Test_ExactOutranksEverything;
      procedure Test_AllTokensMustMatch;
      procedure Test_TokensMayComeFromEitherName;
      procedure Test_NarrowingTypingKeepsMatching;
      (* Issue 396: a plain question. The ranking tests run over the REAL
        registered settings and the REAL English help (i18n/help_en.po), as
        the Preferences search sees them -- "ranks first" means nothing
        against three constants. *)
      procedure Test_TwoWordsStillNeedBoth;
      procedure Test_HelpMatchRanksBelowNameMatch;
      procedure Test_QuestionsFindCallsignUpdateFirst;
      procedure Test_CwSpeedQuestionFindsCodeSpeed;
      procedure Test_RelatedWordStandsIn;
      procedure Test_NonsenseFindsNothing;
      procedure Test_AllFillerFindsNothing;
      procedure Test_WithoutWordListsTodaysResultsStayOnTop;
      procedure Test_ScoringEverySettingIsWellUnderAFrame;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uCommandHelp,
   uAppStrings,
   uSettingsRegistry,
   uSettingsDeclarations;

const
   { One real setting, in both its spellings. }
   CAP_SAYHI = 'Send a greeting';
   CMD_SAYHI = 'SAY HI ENABLE';

   CAP_FARNS = 'Farnsworth spacing';
   CMD_FARNS = 'FARNSWORTH ENABLE';

   CAP_ZEROCH = 'Leading zero character';
   CMD_ZEROCH = 'LEADING ZERO CHARACTER';

procedure TPrefsSearchTests.Test_EmptyNeedleMatchesNothing;
begin
   // The results list stays SHUT until there is something to search for --
   // opening a 500-row popup on focus is not a feature.
   CheckEquals(PREFS_MATCH_NONE, PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, ''),
               'an empty search must match nothing');
   CheckEquals(PREFS_MATCH_NONE, PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, '   '),
               'whitespace only must match nothing');
end;

procedure TPrefsSearchTests.Test_TheOldCtrlJNameStillFindsIt;
begin
   // THE MIGRATION PROMISE. Every setting that moves to Preferences LEAVES
   // Ctrl-J, where the operator could type its command name. If that name stops
   // working here, the move silently costs them the only way they knew.
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'SAY HI ENABLE') > PREFS_MATCH_NONE,
         'the full legacy command must find its setting');
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'SAY HI') > PREFS_MATCH_NONE,
         'the start of the legacy command must find it');
   Check(PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'FARNSWORTH') > PREFS_MATCH_NONE,
         'a legacy command word must find it');
end;

procedure TPrefsSearchTests.Test_TheNewCaptionFindsIt;
begin
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'greeting') > PREFS_MATCH_NONE,
         'a caption word must find its setting');
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'Send') > PREFS_MATCH_NONE,
         'the start of the caption must find it');
end;

procedure TPrefsSearchTests.Test_PartialWordFindsIt;
begin
   // The point of an incremental box: the operator does not know the whole word.
   Check(PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'far') > PREFS_MATCH_NONE,
         '''far'' must find FARNSWORTH');
   Check(PrefsMatchScore(CAP_ZEROCH, CMD_ZEROCH, 'zero') > PREFS_MATCH_NONE,
         'a word in the middle must match');
   Check(PrefsMatchScore(CAP_ZEROCH, CMD_ZEROCH, 'char') > PREFS_MATCH_NONE,
         'the last word must match');
end;

procedure TPrefsSearchTests.Test_CaseIsIrrelevant;
begin
   CheckEquals(PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'FAR'),
               PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'far'),
               'case must not change the score');
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'sAy Hi') > PREFS_MATCH_NONE,
         'mixed case must still match');
end;

procedure TPrefsSearchTests.Test_CaptionOutranksCommand;
begin
   // What the operator can SEE ranks above the legacy spelling, so a list is
   // ordered the way the panel reads rather than the way the ini does.
   Check(PREFS_MATCH_CAPTION_START > PREFS_MATCH_COMMAND_START,
         'a caption hit must outrank a command hit');
   Check(PREFS_MATCH_CAPTION_WORD > PREFS_MATCH_COMMAND_WORD,
         'a caption word must outrank a command word');
end;

procedure TPrefsSearchTests.Test_ExactOutranksEverything;
begin
   CheckEquals(PREFS_MATCH_EXACT, PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, CAP_SAYHI),
               'the exact caption must score highest');
   CheckEquals(PREFS_MATCH_EXACT, PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, CMD_SAYHI),
               'the exact command must score highest');
end;

procedure TPrefsSearchTests.Test_AllTokensMustMatch;
begin
   // ANDed, not ORed. A second word NARROWS -- 'en' then 'env' in the Windows
   // Settings box. Scoring by the best token instead would let 'farnsworth zzz'
   // return every Farnsworth row, which reads as broken rather than empty.
   CheckEquals(PREFS_MATCH_NONE,
               PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'farnsworth zzz'),
               'a token matching nothing must kill the whole match');
   Check(PrefsMatchScore(CAP_FARNS, CMD_FARNS, 'farns enable') > PREFS_MATCH_NONE,
         'two matching tokens must still match');
end;

procedure TPrefsSearchTests.Test_TokensMayComeFromEitherName;
begin
   // 'greeting' is only in the caption, 'ENABLE' only in the command.
   Check(PrefsMatchScore(CAP_SAYHI, CMD_SAYHI, 'greeting enable') > PREFS_MATCH_NONE,
         'tokens must be allowed to match across caption AND command');
end;

procedure TPrefsSearchTests.Test_NarrowingTypingKeepsMatching;
var
   i: integer;
   typed: string;
begin
   // Type 'FARNSWORTH' one key at a time; every prefix must still match. A gap
   // would show as the row vanishing mid-word and coming back, which is the
   // failure an operator reports as "the search is flaky".
   for i := 1 to Length('FARNSWORTH') do
      begin
      typed := Copy('FARNSWORTH', 1, i);
      Check(PrefsMatchScore(CAP_FARNS, CMD_FARNS, typed) > PREFS_MATCH_NONE,
            Format('prefix "%s" must still match', [typed]));
      end;
end;

(* ------------------------------------------------ issue 396: questions --- *)

type
   (* One searchable row, as Preferences indexes a registered setting. *)
   TRealRow = record
      Caption: string;
      Command: string;
      HelpWords: string;
   end;

var
   GRows: array of TRealRow;

(* Every registered setting with its English help, loaded once. *)
procedure LoadRealRows;
var
   path: string;
   help: TCommandHelp;
   s: TSettingBase;
   n: integer;
begin
   if Length(GRows) > 0 then
      begin
      Exit;
      end;
   path := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..' + PathDelim +
           '..' + PathDelim + '..' + PathDelim + 'i18n');
   DeclareAllSettings;
   help := TCommandHelp.Create(path, 'en');
   try
      n := 0;
      for s in AllSettings do
         begin
         if Trim(s.LegacyCommand) = '' then
            begin
            Continue;
            end;
         SetLength(GRows, n + 1);
         GRows[n].Caption   := s.Caption;
         GRows[n].Command   := s.LegacyCommand;
         GRows[n].HelpWords := PrefsHelpWords(help.Describe(s.LegacyCommand));
         Inc(n);
         end;
   finally
      help.Free;
   end;
end;

(* The commands a question finds, best first, ordered as RunSearch orders
  them: score descending, then caption. *)
function RankedCommands(const aNeedle, aFiller, aRelated: string): TStringList;
var
   q: TPrefsQuestion;
   scores: array of integer;
   order: array of integer;
   i, j, n: integer;
begin
   LoadRealRows;
   Result := TStringList.Create;
   q := TPrefsQuestion.Create(aNeedle, aFiller, aRelated);
   try
      SetLength(scores, Length(GRows));
      SetLength(order, 0);
      for i := 0 to High(GRows) do
         begin
         scores[i] := q.Score(GRows[i].Caption, GRows[i].Command, GRows[i].HelpWords);
         if scores[i] <= PREFS_MATCH_NONE then
            begin
            Continue;
            end;
         n := Length(order);
         SetLength(order, n + 1);
         j := n;
         while (j > 0) and
               ((scores[order[j - 1]] < scores[i]) or
                ((scores[order[j - 1]] = scores[i]) and
                 (CompareText(GRows[order[j - 1]].Caption, GRows[i].Caption) > 0))) do
            begin
            order[j] := order[j - 1];
            Dec(j);
            end;
         order[j] := i;
         end;
      for i := 0 to High(order) do
         begin
         Result.Add(GRows[order[i]].Command);
         end;
   finally
      q.Free;
   end;
end;

(* 1-based position of aCommand in what aNeedle finds; 0 = not found. *)
function RankOf(const aNeedle, aCommand: string): integer;
var
   found: TStringList;
begin
   found := RankedCommands(aNeedle, SPrefsSearchFillerWords, SPrefsSearchRelatedWords);
   try
      Result := found.IndexOf(aCommand) + 1;
   finally
      found.Free;
   end;
end;

function HitCount(const aNeedle: string): integer;
var
   found: TStringList;
begin
   found := RankedCommands(aNeedle, SPrefsSearchFillerWords, SPrefsSearchRelatedWords);
   try
      Result := found.Count;
   finally
      found.Free;
   end;
end;

procedure TPrefsSearchTests.Test_TwoWordsStillNeedBoth;
var
   q: TPrefsQuestion;
begin
   BeginTest('Test_TwoWordsStillNeedBoth');
   (* The old AND rule survives where it matters: two words need both. A
     row qualifies when MORE THAN HALF of the question's words match. *)
   q := TPrefsQuestion.Create('farnsworth zzz', '', '');
   try
      CheckEquals(PREFS_MATCH_NONE, q.Score(CAP_FARNS, CMD_FARNS, ''),
                  '''farnsworth zzz'' must still find nothing');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('farns enable', '', '');
   try
      Check(q.Score(CAP_FARNS, CMD_FARNS, '') > PREFS_MATCH_NONE,
            'two matching words must still match');
   finally
      q.Free;
   end;
end;

procedure TPrefsSearchTests.Test_HelpMatchRanksBelowNameMatch;
var
   q: TPrefsQuestion;
   byName, byHelp: integer;
begin
   BeginTest('Test_HelpMatchRanksBelowNameMatch');
   q := TPrefsQuestion.Create('how do I set the exchange window', '', '');
   try
      CheckEquals(2, q.WordCount, 'the filler went: EXCHANGE and WINDOW are left');
      byName := q.Score('Exchange window colour', 'EXCHANGE WINDOW COLOR', '');
      byHelp := q.Score('Something else', 'SOMETHING ELSE',
                        PrefsHelpWords('Parses the Exchange Window for calls.'));
      Check(byHelp > PREFS_MATCH_NONE, 'the help text must be searched');
      Check(byName > byHelp, 'a name match must outrank a help match');
      CheckEquals(PREFS_MATCH_NONE,
                  q.Score('Something else', 'SOMETHING ELSE',
                          PrefsHelpWords('Nothing relevant here.')),
                  'a help text without the words must not match');
      (* In the help a word must START a word: WINDOW is not found inside
        "nowindow", so a long description does not match everything. *)
      CheckEquals(PREFS_MATCH_NONE,
                  q.Score('Something else', 'SOMETHING ELSE',
                          PrefsHelpWords('noexchange nowindow')),
                  'a help word is matched at the start of a word only');
   finally
      q.Free;
   end;
end;

procedure TPrefsSearchTests.Test_QuestionsFindCallsignUpdateFirst;
begin
   BeginTest('Test_QuestionsFindCallsignUpdateFirst');
   (* The two questions in issue 396, word for word. *)
   CheckEquals(1, RankOf('how do I change call sign update', 'CALLSIGN UPDATE ENABLE'),
               'the name supplies call, sign and update');
   CheckEquals(1, RankOf('how do I have the call sign update from the exchange window',
                         'CALLSIGN UPDATE ENABLE'),
               'the name supplies call sign update, the help supplies exchange window');
   (* And what already worked still works, and first. *)
   CheckEquals(1, RankOf('call sign update', 'CALLSIGN UPDATE ENABLE'), 'call sign update');
   CheckEquals(1, RankOf('update call', 'CALLSIGN UPDATE ENABLE'), 'update call');
end;

procedure TPrefsSearchTests.Test_CwSpeedQuestionFindsCodeSpeed;
var
   found: TStringList;
   rank: integer;
begin
   BeginTest('Test_CwSpeedQuestionFindsCodeSpeed');
   (* "how do I change my CW speed". Every one of the first three is a speed
     setting, and CODE SPEED -- the starting speed -- is among them by its
     NAME, through the related pair CW / CODE (measured 2026-12-02: third,
     behind CW SPEED INCREMENT and CW SPEED FROM DATABASE, which carry both
     words in their names). The live change is PgUp / PgDn and Alt-S, which
     are keys, not settings: see the report on stage 4. *)
   found := RankedCommands('how do I change my CW speed',
                           SPrefsSearchFillerWords, SPrefsSearchRelatedWords);
   try
      Check(found.Count >= 3, 'at least three rows answer it');
      Check(Pos('SPEED', found[0]) > 0, 'the first answer is a speed setting: ' + found[0]);
      rank := found.IndexOf('CODE SPEED') + 1;
      Check((rank >= 1) and (rank <= 3),
            Format('CODE SPEED is in the first three (rank %d)', [rank]));
   finally
      found.Free;
   end;
end;

procedure TPrefsSearchTests.Test_RelatedWordStandsIn;
var
   rank: integer;
begin
   BeginTest('Test_RelatedWordStandsIn');
   (* No setting's name or help says FASTER; SPEED stands in for it. *)
   rank := RankOf('how do I make the CW faster', 'CODE SPEED');
   Check((rank >= 1) and (rank <= 3),
         Format('''make the CW faster'' finds CODE SPEED in the first three (rank %d)',
                [rank]));
end;

procedure TPrefsSearchTests.Test_NonsenseFindsNothing;
begin
   BeginTest('Test_NonsenseFindsNothing');
   CheckEquals(0, HitCount('purple elephants dance quietly tonight'),
               'a sentence about nothing in TR4W finds nothing');
end;

procedure TPrefsSearchTests.Test_AllFillerFindsNothing;
var
   q: TPrefsQuestion;
begin
   BeginTest('Test_AllFillerFindsNothing');
   (* HOW, DO and I are inside SHOW, WINDOW and nearly everything else, so
     the old all-words pass alone would answer this. *)
   CheckEquals(0, HitCount('how do I'), '''how do I'' finds nothing');
   CheckEquals(0, HitCount('how do I change the'), 'nor does more filler');
   (* One word is somebody typing, never filler. *)
   Check(HitCount('my') > 0, '''my'' alone is taken literally');
   (* And typing towards MY IOTA / MY ITU ZONE passes through 'my i' and
     'my it', both all filler: the row must not vanish mid-word. (Those rows
     are hand-wired on the Station page, so they are not in GRows.) *)
   q := TPrefsQuestion.Create('my i', '', '');
   try
      Check(q.Score('MY IOTA', 'MY IOTA', '') > PREFS_MATCH_NONE, '''my i'' finds MY IOTA');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('my it', '', '');
   try
      Check(q.Score('MY ITU ZONE', 'MY ITU ZONE', '') > PREFS_MATCH_NONE,
            '''my it'' finds MY ITU ZONE');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('how do I', '', '');
   try
      CheckEquals(PREFS_MATCH_NONE, q.Score('Show the window', 'SHOW WINDOW', ''),
                  '''how do I'' is not found inside SHOW and WINDOW');
   finally
      q.Free;
   end;
end;

procedure TPrefsSearchTests.Test_WithoutWordListsTodaysResultsStayOnTop;
const
   NEEDLES: array[0..6] of string = (
      'call sign update', 'update call', 'far', 'cw far', 'say hi',
      'code speed', 'band map');
var
   q: TPrefsQuestion;
   i, k, literal, lowestLiteral, highestOther, s: integer;
begin
   BeginTest('Test_WithoutWordListsTodaysResultsStayOnTop');
   (* "A language without word lists should search at least as well as
     today": with no extra lists, every row the old search found is found,
     and above every row only the question pass found. *)
   LoadRealRows;
   for k := Low(NEEDLES) to High(NEEDLES) do
      begin
      q := TPrefsQuestion.Create(NEEDLES[k], '', '');
      try
         lowestLiteral := MaxInt;
         highestOther  := 0;
         for i := 0 to High(GRows) do
            begin
            literal := PrefsMatchScore(GRows[i].Caption, GRows[i].Command, NEEDLES[k]);
            s := q.Score(GRows[i].Caption, GRows[i].Command, GRows[i].HelpWords);
            if literal > PREFS_MATCH_NONE then
               begin
               Check(s > PREFS_MATCH_NONE,
                     Format('''%s'' still finds %s', [NEEDLES[k], GRows[i].Command]));
               if s < lowestLiteral then
                  begin
                  lowestLiteral := s;
                  end;
               end
            else if s > highestOther then
               begin
               highestOther := s;
               end;
            end;
         Check(lowestLiteral > highestOther,
               Format('''%s'': what the old search found ranks above the rest',
                      [NEEDLES[k]]));
      finally
         q.Free;
      end;
      end;
end;

procedure TPrefsSearchTests.Test_ScoringEverySettingIsWellUnderAFrame;
const
   PASSES = 200;
var
   q: TPrefsQuestion;
   i, p: integer;
   t0, elapsed: QWord;
   perPassMs: double;
begin
   BeginTest('Test_ScoringEverySettingIsWellUnderAFrame');
   (* MEASURED, not assumed: Preferences scores every row on each keystroke.
     The longest question in the issue, every registered setting, PASSES
     times. A frame is 16 ms; the bound is a quarter of one. *)
   LoadRealRows;
   t0 := GetTickCount64;
   for p := 1 to PASSES do
      begin
      q := TPrefsQuestion.Create('how do I have the call sign update from the exchange window',
                                 SPrefsSearchFillerWords, SPrefsSearchRelatedWords);
      try
         for i := 0 to High(GRows) do
            begin
            q.Score(GRows[i].Caption, GRows[i].Command, GRows[i].HelpWords);
            end;
      finally
         q.Free;
      end;
      end;
   elapsed   := GetTickCount64 - t0;
   perPassMs := elapsed / PASSES;
   WriteLn(Format('  [PrefsSearch] one question over %d settings: %.3f ms (%d passes, %d ms)',
                  [Length(GRows), perPassMs, PASSES, elapsed]));
   (* 100 ms, NOT A QUARTER FRAME: the CHECKED run (heaptrc, -gt) is about
     twelve times slower than a normal one and measured 18.8 ms here. The
     figure printed above is the measurement; this catches only a stall. *)
   Check(perPassMs < 100.0,
         Format('one question over every setting takes %.3f ms, not a stall', [perPassMs]));
end;

procedure TPrefsSearchTests.RunAllTests;
begin
   Test_EmptyNeedleMatchesNothing;
   Test_TheOldCtrlJNameStillFindsIt;
   Test_TheNewCaptionFindsIt;
   Test_PartialWordFindsIt;
   Test_CaseIsIrrelevant;
   Test_CaptionOutranksCommand;
   Test_ExactOutranksEverything;
   Test_AllTokensMustMatch;
   Test_TokensMayComeFromEitherName;
   Test_NarrowingTypingKeepsMatching;
   Test_TwoWordsStillNeedBoth;
   Test_HelpMatchRanksBelowNameMatch;
   Test_QuestionsFindCallsignUpdateFirst;
   Test_CwSpeedQuestionFindsCodeSpeed;
   Test_RelatedWordStandsIn;
   Test_NonsenseFindsNothing;
   Test_AllFillerFindsNothing;
   Test_WithoutWordListsTodaysResultsStayOnTop;
   Test_ScoringEverySettingIsWellUnderAFrame;
end;

end.
