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
      (* The one ranker (uPrefsSearch.TPrefsSearchIndex): its tie-break,
        every registered setting found by its own words, the setting an
        operator could not find, and case and accent folding. *)
      procedure Test_TieBreakOrdersEqualScores;
      procedure Test_EverySettingIsFoundByItsOwnWords;
      procedure Test_WorkedMultLimitIsFound;
      procedure Test_CaseAndAccentFolding;
      (* The related groups: one string per group, each joined to its
        English group; and every group has the question that needs it. *)
      procedure Test_EachRelatedGroupIsNeeded;
      procedure Test_LocalGroupsJoinTheirEnglishGroup;
      procedure Test_LocalGroupsAreTheEnglishGroupsInEnglish;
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
   (* The SAME ranker Preferences uses, over GRows row for row. *)
   GIndex: TPrefsSearchIndex;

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
   GIndex := TPrefsSearchIndex.Create;
   for n := 0 to High(GRows) do
      begin
      GIndex.Add(GRows[n].Caption, GRows[n].Command, GRows[n].HelpWords);
      end;
end;

(* What a question finds over the real rows, best first, UNCAPPED -- through
  uPrefsSearch's one ranker, exactly as RunSearch orders them. *)
function RankedRows(const aNeedle, aFiller: string;
                    const aLocalGroups: array of string): TPrefsRankedRows;
var
   q: TPrefsQuestion;
begin
   LoadRealRows;
   q := TPrefsQuestion.Create(aNeedle, aFiller, aLocalGroups);
   try
      Result := GIndex.Rank(q);
   finally
      q.Free;
   end;
end;

(* The same, as command names (all ASCII, so a TStringList is safe). *)
function RankedCommands(const aNeedle, aFiller: string;
                        const aLocalGroups: array of string): TStringList;
var
   ranked: TPrefsRankedRows;
   i: integer;
begin
   ranked := RankedRows(aNeedle, aFiller, aLocalGroups);
   Result := TStringList.Create;
   for i := 0 to High(ranked) do
      begin
      Result.Add(GRows[ranked[i].Index].Command);
      end;
end;

(* 1-based position of aCommand in what aNeedle finds; 0 = not found. *)
function RankOf(const aNeedle, aCommand: string): integer;
var
   found: TStringList;
begin
   found := RankedCommands(aNeedle, SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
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
   found := RankedCommands(aNeedle, SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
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
   q := TPrefsQuestion.Create('farnsworth zzz', '', []);
   try
      CheckEquals(PREFS_MATCH_NONE, q.Score(CAP_FARNS, CMD_FARNS, ''),
                  '''farnsworth zzz'' must still find nothing');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('farns enable', '', []);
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
   q := TPrefsQuestion.Create('how do I set the exchange window', '', []);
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
                           SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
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
   q := TPrefsQuestion.Create('my i', '', []);
   try
      Check(q.Score('MY IOTA', 'MY IOTA', '') > PREFS_MATCH_NONE, '''my i'' finds MY IOTA');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('my it', '', []);
   try
      Check(q.Score('MY ITU ZONE', 'MY ITU ZONE', '') > PREFS_MATCH_NONE,
            '''my it'' finds MY ITU ZONE');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('how do I', '', []);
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
      q := TPrefsQuestion.Create(NEEDLES[k], '', []);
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
   p: integer;
   t0, elapsed: QWord;
   perPassMs: double;
begin
   BeginTest('Test_ScoringEverySettingIsWellUnderAFrame');
   (* MEASURED, not assumed: Preferences scores and ORDERS every row on each
     keystroke, through the same ranker as here (rows folded once, at Add).
     The longest question in the issue, every registered setting, PASSES
     times, plus a one-letter needle -- the widest list to order. *)
   LoadRealRows;
   t0 := GetTickCount64;
   for p := 1 to PASSES do
      begin
      q := TPrefsQuestion.Create('how do I have the call sign update from the exchange window',
                                 SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
      try
         GIndex.Rank(q);
      finally
         q.Free;
      end;
      q := TPrefsQuestion.Create('e', SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
      try
         GIndex.Rank(q);
      finally
         q.Free;
      end;
      end;
   elapsed   := GetTickCount64 - t0;
   perPassMs := elapsed / PASSES;
   WriteLn(Format('  [PrefsSearch] two needles ranked over %d settings: %.3f ms (%d passes, %d ms)',
                  [Length(GRows), perPassMs, PASSES, elapsed]));
   (* 100 ms, NOT A QUARTER FRAME: the CHECKED run (heaptrc, -gt) is about
     twelve times slower than a normal one and measured 18.8 ms here. The
     figure printed above is the measurement; this catches only a stall. *)
   Check(perPassMs < 100.0,
         Format('ranking every setting takes %.3f ms, not a stall', [perPassMs]));
end;

(* ------------------------------------------- the ranker's tie-break --- *)

procedure TPrefsSearchTests.Test_TieBreakOrdersEqualScores;
var
   idx: TPrefsSearchIndex;
   q: TPrefsQuestion;
   ranked: TPrefsRankedRows;
   i: integer;
   order: string;
begin
   BeginTest('Test_TieBreakOrdersEqualScores');
   (* Five rows 'mult' finds at ONE score (a caption word). The order the
     class states: both names hold the word, then more name words starting
     with it, then the shorter caption, then the caption itself. *)
   idx := TPrefsSearchIndex.Create;
   try
      idx.Add('Zeta mult thing', 'ZETA OTHER', '');                       // 0: caption only
      idx.Add('Alpha multiplier long caption', 'ALPHA MULT', '');         // 1: both, 2 words, long
      idx.Add('Beta multiplier', 'BETA MULT', '');                        // 2: both, 2 words
      idx.Add('Gamma multiplier', 'GAMMA MULT MULTI', '');                // 3: both, 3 words
      idx.Add('Acta multiplier', 'ACTA MULT', '');                        // 4: as 2, sorts first
      q := TPrefsQuestion.Create('mult', '', []);
      try
         ranked := idx.Rank(q);
      finally
         q.Free;
      end;
      order := '';
      for i := 0 to High(ranked) do
         begin
         order := order + IntToStr(ranked[i].Index);
         end;
      CheckEquals('34210', order, 'equal scores ordered by the stated keys');
      for i := 1 to High(ranked) do
         begin
         CheckEquals(ranked[0].Score, ranked[i].Score, 'one score tier: the keys alone decide');
         end;
   finally
      idx.Free;
   end;
end;

(* ------------------------------------- every setting by its own words --- *)

const
   (* How far down an operator is asked to read. Twelve is what Preferences
     showed when its list was cut at twelve rows (the cut is gone since
     2026-12-19: the list scrolls, and shows about twenty rows before it
     must); forty is the bound for EVERY caption word, the worst measured
     before the tie-break being 37. *)
   WALK_TOP_ANY_WORD     = 12;
   WALK_TOP_CAPTION_WORD = 40;

   (* NOT A SIGNIFICANT WORD: one letter, all digits, the English filler
     (PREFS_FILLER_WORDS_EN) and these -- words of a caption that say
     nothing about which setting it is. Space-delimited, folded. *)
   WALK_STOP_WORDS =
      ' AND OR THIS THAT YOU WILL ANY NOT ALL ITS BY AT AS BE NO ARE WHOSE ' +
      'AFTER BEFORE PUT OTHER ';

   (* KNOWN SHORTFALLS, each with its reason. THIS LIST MAY ONLY SHRINK: an
     entry that no longer fails is reported as STALE and fails the test, so
     a fix cannot leave its excuse behind. Format: '<check>|<COMMAND>|<WORD>'
     (A-CAPTION, A-COMMAND and B have no word). *)
   WALK_KNOWN_SHORTFALLS: array[0..0] of string = (
      (* HAMSCORE VERIFY SERVER and SCORE VERIFY SERVER carry the SAME
        caption ('Verify the server''s certificate', uSettingsCaptions), so
        typing it ranks only one of them first. The cure is a caption that
        names its destination -- a caption change, which reaches every
        catalogue. *)
      'A-CAPTION|HAMSCORE VERIFY SERVER|'
      );

var
   GWalkNeedles: array of string;
   GWalkRanks: array of array of integer;   // [needle][row] = 1-based, 0 = not found

(* 1-based rank of real row aRow for aNeedle, 0 when not found; each needle
  is ranked once and kept, because the walk asks the same words many times. *)
function WalkRankOf(const aNeedle: string; const aRow: integer): integer;
var
   slot, i: integer;
   ranked: TPrefsRankedRows;
begin
   slot := -1;
   for i := 0 to High(GWalkNeedles) do
      begin
      if GWalkNeedles[i] = aNeedle then
         begin
         slot := i;
         Break;
         end;
      end;
   if slot < 0 then
      begin
      ranked := RankedRows(aNeedle, SPrefsSearchFillerWords, PrefsLocalRelatedGroups);
      slot := Length(GWalkNeedles);
      SetLength(GWalkNeedles, slot + 1);
      SetLength(GWalkRanks, slot + 1);
      GWalkNeedles[slot] := aNeedle;
      SetLength(GWalkRanks[slot], Length(GRows));
      for i := 0 to High(GRows) do
         begin
         GWalkRanks[slot][i] := 0;
         end;
      for i := 0 to High(ranked) do
         begin
         GWalkRanks[slot][ranked[i].Index] := i + 1;
         end;
      end;
   Result := GWalkRanks[slot][aRow];
end;

(* The significant words of a name, folded, each once. *)
function SignificantWords(const aText: string): TPrefsWordList;
var
   rest, w: string;
   sp, k: integer;
   isDigits, seen: boolean;
begin
   SetLength(Result, 0);
   rest := Trim(PrefsHelpWords(aText));
   while rest <> '' do
      begin
      sp := Pos(' ', rest);
      if sp = 0 then
         begin
         w := rest;
         rest := '';
         end
      else
         begin
         w := Copy(rest, 1, sp - 1);
         rest := Trim(Copy(rest, sp + 1, Length(rest)));
         end;
      if Length(w) < 2 then
         begin
         Continue;
         end;
      isDigits := True;
      for k := 1 to Length(w) do
         begin
         if (w[k] < '0') or (w[k] > '9') then
            begin
            isDigits := False;
            Break;
            end;
         end;
      if isDigits or
         (Pos(' ' + w + ' ', ' ' + PREFS_FILLER_WORDS_EN + ' ') > 0) or
         (Pos(' ' + w + ' ', WALK_STOP_WORDS) > 0) then
         begin
         Continue;
         end;
      seen := False;
      for k := 0 to High(Result) do
         begin
         if Result[k] = w then
            begin
            seen := True;
            Break;
            end;
         end;
      if not seen then
         begin
         SetLength(Result, Length(Result) + 1);
         Result[High(Result)] := w;
         end;
      end;
end;

procedure TPrefsSearchTests.Test_EverySettingIsFoundByItsOwnWords;
var
   row, k, r, best, failures, excused, stale: integer;
   capWords, cmdWords: TPrefsWordList;
   report, w: string;
   used: array of boolean;

   (* One shortfall: excused when listed, else reported. *)
   procedure Shortfall(const aKey, aDetail: string);
   var
      e: integer;
   begin
      for e := Low(WALK_KNOWN_SHORTFALLS) to High(WALK_KNOWN_SHORTFALLS) do
         begin
         if (WALK_KNOWN_SHORTFALLS[e] <> '') and (WALK_KNOWN_SHORTFALLS[e] = aKey) then
            begin
            used[e] := True;
            Inc(excused);
            Exit;
            end;
         end;
      Inc(failures);
      if failures <= 60 then
         begin
         report := report + LineEnding + '    ' + aKey + '  ' + aDetail;
         end;
   end;

begin
   BeginTest('Test_EverySettingIsFoundByItsOwnWords');
   (* THE TEST THAT CANNOT BE SKIPPED. Every registered setting, over the
     real registry and the real English help, through the one ranker:
       (a) its full caption, and its full command, rank it FIRST;
       (b) at least one significant word of its caption or command puts it
           in the first WALK_TOP_ANY_WORD;
       (c) every significant word of caption and command FINDS it (anywhere
           in the uncapped list);
       (d) every significant caption word puts it in the first
           WALK_TOP_CAPTION_WORD.
     The universe is the registered settings only -- the hand-wired rows
     are built by the form and are not in this executable. Every shortfall
     is collected and reported in ONE message. *)
   LoadRealRows;
   failures := 0;
   excused  := 0;
   report   := '';
   SetLength(used, Length(WALK_KNOWN_SHORTFALLS));
   for k := 0 to High(used) do
      begin
      used[k] := False;
      end;

   for row := 0 to High(GRows) do
      begin
      r := WalkRankOf(GRows[row].Caption, row);
      if r <> 1 then
         begin
         Shortfall('A-CAPTION|' + GRows[row].Command + '|',
                   Format('caption "%s" ranks it %d', [GRows[row].Caption, r]));
         end;
      r := WalkRankOf(GRows[row].Command, row);
      if r <> 1 then
         begin
         Shortfall('A-COMMAND|' + GRows[row].Command + '|',
                   Format('command ranks it %d', [r]));
         end;

      capWords := SignificantWords(GRows[row].Caption);
      cmdWords := SignificantWords(GRows[row].Command);
      best := 0;
      w := '';
      for k := 0 to High(capWords) + Length(cmdWords) do
         begin
         if k <= High(capWords) then
            begin
            w := capWords[k];
            end
         else
            begin
            w := cmdWords[k - Length(capWords)];
            end;
         r := WalkRankOf(w, row);
         if r = 0 then
            begin
            Shortfall('C|' + GRows[row].Command + '|' + w, 'not found at all');
            end
         else if (best = 0) or (r < best) then
            begin
            best := r;
            end;
         if (k <= High(capWords)) and ((r = 0) or (r > WALK_TOP_CAPTION_WORD)) then
            begin
            Shortfall('D|' + GRows[row].Command + '|' + w,
                      Format('caption word ranks it %d', [r]));
            end;
         end;
      if (Length(capWords) + Length(cmdWords) > 0) and
         ((best = 0) or (best > WALK_TOP_ANY_WORD)) then
         begin
         Shortfall('B|' + GRows[row].Command + '|',
                   Format('its best own word ranks it %d', [best]));
         end;
      end;

   stale := 0;
   for k := 0 to High(used) do
      begin
      if (WALK_KNOWN_SHORTFALLS[k] <> '') and not used[k] then
         begin
         Inc(stale);
         report := report + LineEnding + '    STALE (now passes; remove it): ' +
                   WALK_KNOWN_SHORTFALLS[k];
         end;
      end;

   WriteLn(Format('  [PrefsSearch] own-word walk: %d settings, %d needles ranked, ' +
                  '%d shortfall(s), %d excused, %d stale',
                  [Length(GRows), Length(GWalkNeedles), failures, excused, stale]));
   Check((failures = 0) and (stale = 0),
         Format('%d setting shortfall(s), %d stale exception(s):', [failures, stale]) +
         report);
end;

procedure TPrefsSearchTests.Test_WorkedMultLimitIsFound;
const
   LIMIT = 'BAND MAP WORKED MULT LIMIT';
var
   rWorkings, rMultLimit, rWorkedMult, rMul, rBackup: integer;
begin
   BeginTest('Test_WorkedMultLimitIsFound');
   (* The setting an operator could not find (its caption reads "Workings
     of a multiplier before its spot shows no M"). *)
   rWorkings   := RankOf('workings', LIMIT);
   rMultLimit  := RankOf('mult limit', LIMIT);
   rWorkedMult := RankOf('worked mult', LIMIT);
   rMul        := RankOf('mul', LIMIT);
   rBackup     := RankOf('backup', LIMIT);
   WriteLn(Format('  [PrefsSearch] %s: workings %d, mult limit %d, worked mult %d, ' +
                  'mul %d, backup %d',
                  [LIMIT, rWorkings, rMultLimit, rWorkedMult, rMul, rBackup]));
   CheckEquals(1, rWorkings, '''workings'' finds it first');
   CheckEquals(1, rMultLimit, '''mult limit'' finds it first');
   Check((rWorkedMult >= 1) and (rWorkedMult <= 2),
         Format('''worked mult'' finds it in the first two (rank %d)', [rWorkedMult]));
   (* 'backup' is in its HELP only (help_en.po: a multiplier worked once
     still wants a backup), so it is found by the question pass. *)
   Check(rBackup >= 1, Format('''backup'' finds it (rank %d)', [rBackup]));
end;

(* ----------------------------------------------- case and accent folding - *)

procedure TPrefsSearchTests.Test_CaseAndAccentFolding;
const
   (* Written as code points: this file has no byte-order mark. *)
   CYR_CAPTION  = #$041D#$0430#$0441#$0442#$0440#$043E#$0439#$043A#$0438;   // Nastroiki, capital N
   CYR_LOWER    = #$043D#$0430#$0441#$0442#$0440;                           // nastr, small
   CYR_CAPS     = #$041D#$0410#$0421#$0422#$0420;                           // NASTR, Caps Lock
   CYR_YO_WORD  = #$0401#$043B#$043A#$0430;                                 // Yolka, capital yo
   CYR_YE_WORD  = #$0435#$043B#$043A;                                       // elk, small ye
   CZ_CAPTION   = 'Nastaven' + #$00ED;                                      // Nastaveni, i-acute
   PL_CAPTION   = 'Mno' + #$017C + 'nika';                                  // z-dot
   PL_LSTROKE   = 'W' + #$0142 + #$0105 + 'cz';                             // l-stroke, a-ogonek
   GR_CAPTION   = #$03A1#$03C5#$03B8#$03BC#$03AF#$03C3#$03B5#$03B9#$03C2;   // iota with tonos
   GR_PLAIN     = #$03C1#$03C5#$03B8#$03BC#$03B9#$03C3#$03B5#$03B9#$03C2;   // no tonos
   DE_CAPTION   = 'Stra' + #$00DF + 'e';                                    // sharp s
   GUILLEMETS   = #$00AB + 'Spot' + #$00BB + ' color';
   CJK_HELP     = #$8BBE#$7F6E#$9891#$6BB5#$56FE#$7684#$989C#$8272#$3002;   // ends in a full stop
   CJK_WORD     = #$989C#$8272;
var
   q: TPrefsQuestion;
begin
   BeginTest('Test_CaseAndAccentFolding');
   Check(PrefsMatchScore(CYR_CAPTION, '', CYR_LOWER) > PREFS_MATCH_NONE,
         'Cyrillic small letters find a capitalised caption word');
   Check(PrefsMatchScore(CYR_CAPTION, '', CYR_CAPS) > PREFS_MATCH_NONE,
         'Cyrillic with Caps Lock on finds it too');
   CheckEquals(PrefsMatchScore(CYR_CAPTION, '', CYR_LOWER),
               PrefsMatchScore(CYR_CAPTION, '', CYR_CAPS),
               'case does not change a Cyrillic score');
   Check(PrefsMatchScore(CYR_YO_WORD, '', CYR_YE_WORD) > PREFS_MATCH_NONE,
         'yo is found by ye');
   CheckEquals(PREFS_MATCH_EXACT, PrefsMatchScore(CZ_CAPTION, '', 'nastaveni'),
               '''nastaveni'' is the Czech word with its acute');
   Check(PrefsMatchScore(PL_CAPTION, '', 'mnoznika') > PREFS_MATCH_NONE,
         '''mnoznika'' finds the z-dot spelling');
   Check(PrefsMatchScore(PL_LSTROKE, '', 'wlacz') > PREFS_MATCH_NONE,
         '''wlacz'' finds the l-stroke spelling');
   CheckEquals(PREFS_MATCH_EXACT, PrefsMatchScore(GR_CAPTION, '', GR_PLAIN),
               'Greek without its tonos finds the accented word');
   CheckEquals(PREFS_MATCH_EXACT, PrefsMatchScore(DE_CAPTION, '', 'strasse'),
               'sharp s is SS');
   CheckEquals(PREFS_MATCH_CAPTION_WORD, PrefsMatchScore(GUILLEMETS, '', 'spot'),
               'a word inside guillemets starts a word');

   q := TPrefsQuestion.Create('backup', '', []);
   try
      Check(q.Score('Something else', 'SOMETHING ELSE',
                    PrefsHelpWords('Use the ' + #$00AB + 'backup' + #$00BB + ' value.')) >
            PREFS_MATCH_NONE,
            'a help word inside guillemets starts a word');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create(CJK_WORD, '', []);
   try
      Check(q.Score('Something else', 'SOMETHING ELSE', PrefsHelpWords(CJK_HELP)) >
            PREFS_MATCH_NONE,
            'a CJK word is found inside the help text');
   finally
      q.Free;
   end;
end;

(* ------------------------------------------------ the related groups --- *)

(* The English groups less the one that holds aWord (folded, a whole word). *)
function EnglishGroupsWithout(const aWord: string): TPrefsWordList;
var
   g: integer;
begin
   SetLength(Result, 0);
   for g := Low(PREFS_RELATED_GROUPS_EN) to High(PREFS_RELATED_GROUPS_EN) do
      begin
      if Pos(' ' + aWord + ' ', ' ' + PREFS_RELATED_GROUPS_EN[g] + ' ') = 0 then
         begin
         SetLength(Result, Length(Result) + 1);
         Result[High(Result)] := PREFS_RELATED_GROUPS_EN[g];
         end;
      end;
end;

(* aNeedle over the real rows, through the one ranker, with the English
  groups aGroups and no UI-language words: how many rows it finds, the
  first one's command, and aCommand's 1-based rank (0 = not found) and score. *)
procedure FindWithGroups(const aNeedle: string; const aGroups: array of string;
                         const aCommand: string; out aCount: integer;
                         out aFirst: string; out aRank, aScore: integer);
var
   q: TPrefsQuestion;
   ranked: TPrefsRankedRows;
   i: integer;
begin
   LoadRealRows;
   q := TPrefsQuestion.CreateWithGroups(aNeedle, SPrefsSearchFillerWords, aGroups, []);
   try
      ranked := GIndex.Rank(q);
   finally
      q.Free;
   end;
   aCount := Length(ranked);
   aFirst := '';
   aRank  := 0;
   aScore := PREFS_MATCH_NONE;
   if aCount > 0 then
      begin
      aFirst := GRows[ranked[0].Index].Command;
      end;
   for i := 0 to High(ranked) do
      begin
      if GRows[ranked[i].Index].Command = aCommand then
         begin
         aRank  := i + 1;
         aScore := ranked[i].Score;
         Break;
         end;
      end;
end;

procedure TPrefsSearchTests.Test_EachRelatedGroupIsNeeded;
var
   n1, r1, s1, n0, r0, s0: integer;
   f1, f0: string;

   (* Rank aNeedle with every group (n1, f1, r1, s1) and without the group
     holding aGroupWord (n0, f0, r0, s0), and print both: the measurement
     behind the group. *)
   procedure Measure(const aNeedle, aGroupWord, aCommand: string);
   begin
      FindWithGroups(aNeedle, PREFS_RELATED_GROUPS_EN, aCommand, n1, f1, r1, s1);
      FindWithGroups(aNeedle, EnglishGroupsWithout(aGroupWord), aCommand, n0, f0, r0, s0);
      WriteLn(Format('  [PrefsSearch] group %s, ''%s'': without it %d hit(s), first %s, ' +
                     '%s rank %d; with it %d hit(s), first %s, %s rank %d',
                     [aGroupWord, aNeedle, n0, f0, aCommand, r0, n1, f1, aCommand, r1]));
   end;

begin
   BeginTest('Test_EachRelatedGroupIsNeeded');
   (* ONE GROUP, ONE QUESTION (uPrefsSearch, PREFS_RELATED_GROUPS_EN): each
     is ranked over the real registry with every group and without the one
     in question, and the group must change the answer. A group no
     question needs widens results for nothing, which is why RIG/RADIO and
     MEMORY/MACRO were dropped. *)

   Measure('how do I make the CW faster', 'FASTER', 'CODE SPEED');
   CheckEquals(0, n0, 'SPEED group: without it, ''make the CW faster'' finds nothing');
   Check((r1 >= 1) and (r1 <= 3),
         Format('SPEED group: with it, CODE SPEED is in the first three (rank %d)', [r1]));

   Measure('how do I change my CW speed', 'CODE', 'CODE SPEED');
   Check(s1 > s0, 'CW CODE group: CODE SPEED answers CW by its NAME only through CODE');
   Check((r1 >= 1) and (r1 <= 3),
         Format('CW CODE group: CODE SPEED is in the first three (rank %d)', [r1]));

   Measure('how do I limit worked multipliers', 'MULTIPLIERS', 'BAND MAP WORKED MULT LIMIT');
   Check(r0 <> 1, Format('MULT group: without it the LIMIT row is not first (rank %d)', [r0]));
   CheckEquals(1, r1, 'MULT group: with it, MULTIPLIERS stands in for MULT and the LIMIT row is first');

   Measure('duplicates', 'DUPLICATES', 'DUPE CHECK SOUND');
   CheckEquals(0, n0, 'DUPE group: without it, ''duplicates'' finds nothing');
   Check(Pos('DUPE', f1) > 0, 'DUPE group: with it, a DUPE setting comes first: ' + f1);

   Measure('morse speed', 'MORSE', 'CODE SPEED');
   CheckEquals(0, n0, 'CW MORSE group: without it, ''morse speed'' finds nothing');
   Check((Pos('CW', f1) > 0) and (Pos('SPEED', f1) > 0),
         'CW MORSE group: with it, a CW speed setting comes first: ' + f1);

   Measure('rtty', 'RTTY', 'DIGITAL MODE ENABLE');
   CheckEquals(0, n0, 'RTTY group: without it, ''rtty'' finds nothing');
   Check(Copy(f1, 1, Length('DIGITAL')) = 'DIGITAL',
         'RTTY group: with it, a DIGITAL setting comes first: ' + f1);

   Measure('callsign window', 'CALLSIGN', 'CALL WINDOW SHOW ALL SPOTS');
   Check(Pos('CALL WINDOW', f0) = 0,
         'CALLSIGN group: without it, the first answer is not a call-window setting: ' + f0);
   Check(Pos('CALL WINDOW', f1) > 0,
         'CALLSIGN group: with it, a call-window setting comes first: ' + f1);
end;

procedure TPrefsSearchTests.Test_LocalGroupsJoinTheirEnglishGroup;
var
   q: TPrefsQuestion;
begin
   BeginTest('Test_LocalGroupsJoinTheirEnglishGroup');
   (* A UI-language word given for group 0 (SPEED ...) is a word of THAT
     group: it stands in for the English words, and they for it. *)
   q := TPrefsQuestion.Create('tempo', '', []);
   try
      CheckEquals(PREFS_MATCH_NONE, q.Score('Character speed', 'FARNSWORTH SPEED', ''),
                  'with no UI-language words, ''tempo'' finds no speed setting');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('tempo', '', ['tempo']);
   try
      Check(q.Score('Character speed', 'FARNSWORTH SPEED', '') > PREFS_MATCH_NONE,
            '''tempo'' given for the SPEED group finds a speed setting');
   finally
      q.Free;
   end;
   q := TPrefsQuestion.Create('faster', '', ['tempo']);
   try
      Check(q.Score('Tempo', 'SOMETHING ELSE', '') > PREFS_MATCH_NONE,
            'an English word of the group finds a row named by the UI-language word');
   finally
      q.Free;
   end;
   (* Given for group 1 (CW CODE) instead, it joins that group only. *)
   q := TPrefsQuestion.Create('tempo', '', ['', 'tempo']);
   try
      CheckEquals(PREFS_MATCH_NONE, q.Score('Character speed', 'FARNSWORTH SPEED', ''),
                  'a word given for group 1 does not join group 0');
      Check(q.Score('Code speed', 'CODE SPEED', '') > PREFS_MATCH_NONE,
            'a word given for group 1 joins CW CODE');
   finally
      q.Free;
   end;
end;

procedure TPrefsSearchTests.Test_LocalGroupsAreTheEnglishGroupsInEnglish;
var
   local: TPrefsWordList;
   k: integer;
begin
   BeginTest('Test_LocalGroupsAreTheEnglishGroupsInEnglish');
   (* No catalogue is in force here, so each SPrefsSearchGroup* is its
     English msgid -- which must be its English group, word for word, in
     the same order. That pins the pairing PrefsLocalRelatedGroups states,
     and the msgid a translator is shown. *)
   local := PrefsLocalRelatedGroups;
   CheckEquals(PREFS_RELATED_GROUP_COUNT, Length(local),
               'one UI-language string per English group');
   for k := 0 to High(local) do
      begin
      if k > High(PREFS_RELATED_GROUPS_EN) then
         begin
         Break;
         end;
      CheckEquals(PREFS_RELATED_GROUPS_EN[k], Trim(SearchFold(local[k])),
                  Format('group %d: the resourcestring''s English is the English group', [k]));
      end;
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
   Test_TieBreakOrdersEqualScores;
   Test_EverySettingIsFoundByItsOwnWords;
   Test_WorkedMultLimitIsFound;
   Test_CaseAndAccentFolding;
   Test_EachRelatedGroupIsNeeded;
   Test_LocalGroupsJoinTheirEnglishGroup;
   Test_LocalGroupsAreTheEnglishGroupsInEnglish;
end;

initialization

finalization
   FreeAndNil(GIndex);

end.
