{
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
}
unit uPrefsSearch;
{$I tr4w.inc}

{
  RANKING FOR THE PREFERENCES SEARCH BOX -- and nothing else.

  Preferences has 27 sections and opens collapsed, deliberately: "an operator
  looking for one setting should not be handed 27 lines". Search is the other
  half of that bargain.

  WHY THIS IS ITS OWN UNIT, with no LCL in it.  The ranking is the only part of
  search with a right and a wrong answer, and it is the part a user notices when
  it is wrong -- typing 'far' and not getting FARNSWORTH is a bug you can only
  find by trying it, unless it is testable. Keeping it free of TControl means the
  unit-test executable can link it without dragging a UI framework in, which is
  the same rule that keeps uSettingsDeclarations testable.

  The form does the enumerating and the jumping. This unit answers how well a
  setting matches what the operator typed, AND IN WHAT ORDER the matches are
  listed (TPrefsSearchIndex.Rank) -- one ranker, which the form and the tests
  both call, so the order a test pins is the order the operator sees.

  MATCHING BOTH NAMES IS THE POINT, not a nicety. An operator who has typed
  'SAY HI ENABLE' into Ctrl-J for fifteen years will type it here, and the
  Preferences caption reads 'Send a greeting'. Every migrated setting is a row
  that LEFT Ctrl-J, so without the legacy name in the index the migration
  silently invalidates the vocabulary of every long-time user.

  TWO PASSES, AND THE FIRST IS WHAT THIS UNIT ALWAYS DID (PrefsMatchScore).
  'cw far' finds FARNSWORTH ENABLE because both tokens appear across the
  caption and the command. In that pass tokens are ANDed rather than ORed: an
  operator adding a word is narrowing, exactly as the Windows Settings box
  does -- 'en' then 'env'.
}
(*
  THE SECOND PASS READS A PLAIN QUESTION (issue 396), and it is TPrefsQuestion.
  "how do I have the call sign update from the exchange window" ANDed word by
  word finds nothing, because no row holds HAVE or FROM. So:

    1. filler words (HOW, DO, I, THE, CHANGE, ...) are dropped, and a row
       qualifies when MORE THAN HALF of the remaining words match -- not all.
       Two words still need both ('farnsworth zzz' finds nothing), so a short
       search narrows as it always did;
    2. a word may match the row's HELP TEXT (help_<code>.po), at the start of a
       word only, and a help match ranks below a name match;
    3. a word that matches nothing may be stood in for by a RELATED word
       (FASTER for SPEED), which ranks below the word itself.

  A ROW THE FIRST PASS FINDS IS FOUND, AND RANKS ABOVE EVERY ROW ONLY THE
  SECOND PASS FINDS -- so anything an operator typed before this change still
  lands where it did, in every language, with or without word lists. The one
  exception is a needle of two or more words that are ALL filler
  ("how do I"): it keeps a first-pass row only when each word starts a word of the
  name ('my i' -> MY IOTA), not when it is merely inside one (HOW in SHOW).

  NOT A LANGUAGE MODEL and nothing per setting: the word lists are short,
  shared by every row, and stated below and in uAppStrings.

  TWO CALLERS, TWO KINDS OF ROW. Preferences scores the settings here;
  uHowDoI scores the menu commands and their keys (Help -> How do I...?,
  issue 396 stage 4) with the same class. Neither box searches the other's
  rows -- the settings box stays settings only.
*)

interface

const
   { Scores, highest first. Exposed so a test can assert ORDER by name rather
     than by magic number, and so the form can show a separator between strong
     and weak matches if it ever wants to. }
   PREFS_MATCH_NONE          = 0;
   PREFS_MATCH_COMMAND_PART  = 10;   // 'zero' in LEADING ZERO CHARACTER
   PREFS_MATCH_CAPTION_PART  = 20;   // 'greet' in 'Send a greeting'
   PREFS_MATCH_COMMAND_WORD  = 30;   // a word in the command starts with it
   PREFS_MATCH_CAPTION_WORD  = 40;   // a word in the caption starts with it
   PREFS_MATCH_COMMAND_START = 50;   // 'say hi' -> SAY HI ENABLE
   PREFS_MATCH_CAPTION_START = 60;   // 'send' -> 'Send a greeting'
   PREFS_MATCH_EXACT         = 100;  // the whole caption or command

{ How well does one setting match what was typed?

  PREFS_MATCH_NONE means "do not show it". Anything higher sorts descending, and
  the caller breaks ties however it likes -- by caption, so the list is stable
  while the operator keeps typing rather than reshuffling under the cursor.

  aNeedle is matched case-insensitively and may hold several space-separated
  tokens, ALL of which must match something. An empty needle matches nothing:
  the results list stays shut until there is something to search for. }
function PrefsMatchScore(const aCaption, aCommand, aNeedle: string): integer;

const
   (* THE QUESTION PASS'S RANKS -- see TPrefsQuestion.Score.

     A first-pass (literal) hit scores PREFS_RANK_LITERAL plus its
     PrefsMatchScore, which is above any second-pass score, so the two never
     interleave. A second-pass score is, highest key first: the number of the
     question's words the row answers, then how many of those its NAME
     answered (caption or command), then the weakest of those name matches. *)
   PREFS_RANK_LITERAL         = 10000000;
   PREFS_RANK_PER_WORD        = 10000;
   PREFS_RANK_PER_NAMED_WORD  = 200;

   (* ENGLISH IS ALWAYS IN FORCE. Every command name is English, and so is the
     vocabulary of every operator who learned TR4W from Ctrl-J, whatever the
     UI language; a translation ADDS its own words (uAppStrings) to these.

     Filler: space-separated, upper case. Kept short on purpose -- a word here
     can never be searched for inside a question, so it must be one no setting
     is found by. (A one-word search is never filler: 'my' still finds every
     MY setting, because the first pass takes it literally.) *)
   PREFS_FILLER_WORDS_EN =
      'A AN THE I ME MY TO DO DOES HOW CAN CHANGE HAVE FROM SET MAKE WHAT ' +
      'WHERE WHEN WHY IS IT OF IN ON FOR WITH WANT TURN GET';

   (* RELATED WORDS: one group per string, words separated by spaces. A
     question word that matches nothing is tried as each other word of its
     group. ONE GROUP, ONE TEST: issue 396 asks for a group "only where tests
     show a need", and each group below has the question that needs it in
     uTestPrefsSearch (Test_EachRelatedGroupIsNeeded), which ranks it with
     and without the group:
       SPEED ..  'how do I make the CW faster'        (Test_RelatedWordStandsIn)
       CW CODE   'how do I change my CW speed'        (Test_CwSpeedQuestion...)
       MULT ..   'how do I limit worked multipliers'  (the LIMIT row, 2nd -> 1st)
       DUPE ..   'duplicates'                         (nothing -> a DUPE row)
       CW MORSE  'morse speed'                        (nothing -> a CW speed row)
       RTTY ..   'rtty'                               (nothing -> a DIGITAL row)
       CALLSIGN  'callsign window'                    (a CALL WINDOW row first)
     RIG/RADIO/TRANSCEIVER and MEMORY/MACRO/MESSAGE were dropped on 2026-12-02
     -- no test needed them and they widened answers rather than improving
     them; QSO/CONTACT and BACKUP/SECOND were not added on 2026-12-19 for the
     same reason. Add a group with the question that needs it, as a test.

     THE UI LANGUAGE'S WORDS FOR GROUP k ARE PrefsLocalRelatedGroups[k]
     (the uAppStrings.SPrefsSearchGroup strings), joined to English group k -- so the
     order here and there is one order, pinned by
     Test_LocalGroupsAreTheEnglishGroupsInEnglish. *)
   PREFS_RELATED_GROUP_COUNT = 7;
   PREFS_RELATED_GROUPS_EN: array[0..PREFS_RELATED_GROUP_COUNT - 1] of string = (
      'SPEED WPM FASTER SLOWER',
      'CW CODE',
      'MULT MULTIPLIER MULTIPLIERS',
      'DUPE DUPES DUPLICATE DUPLICATES',
      'CW MORSE',
      'RTTY DIGITAL',
      'CALLSIGN CALL');

type
   (* NOT SysUtils.TStringArray: that is an array of AnsiString (SysUtils is
     built without UnicodeStrings), so every word stored in it would narrow,
     and a translated word outside the ANSI code page would be mangled. *)
   TPrefsWordList = array of string;

   (* ONE QUESTION, parsed once per keystroke and scored against every row.

     A class rather than a function because the parse -- splitting, dropping
     filler, finding each word's related words -- is the same for every row,
     and Preferences scores several hundred rows per keystroke. *)
   TPrefsQuestion = class(TObject)
   private
      FLiteral: string;                  // the needle as typed, trimmed, folded
      FAllFiller: boolean;               // two or more words, every one filler
      FTyped: TPrefsWordList;              // every word typed, filler included
      FWords: TPrefsWordList;              // the words left after the filler went
      FRelated: array of TPrefsWordList;   // per word: the other words of its group
      procedure Parse(const aNeedle, aFillerWords: string;
                      const aEnglishGroups, aLocalGroups: array of string);
   protected
      (* Score with the caption and command ALREADY through SearchFold -- the
        per-keystroke path of TPrefsSearchIndex, which folds each row once. *)
      function ScoreFolded(const aCap, aCmd, aHelpWords: string): integer;
      (* The tie-break keys of one row that scored aScore (see
        TPrefsSearchIndex.Rank): does every searched word appear in BOTH
        names, and how many words of the two names start with a searched
        word. Folded caption and command. *)
      procedure TieKeys(const aCap, aCmd: string; const aScore: integer;
                        out aBothNames: boolean; out aNameWords: integer);
   public
      (* aFillerWords is the UI language's filler, ADDED to the English;
        '' adds nothing. aLocalGroups[k] is the UI language's words for
        PREFS_RELATED_GROUPS_EN[k] (PrefsLocalRelatedGroups), joined to that
        group; [] adds nothing, and an entry past the English count is
        ignored. *)
      constructor Create(const aNeedle, aFillerWords: string;
                         const aLocalGroups: array of string);
      (* The same with the ENGLISH groups stated too, for a test that must
        show a group is needed: rank once with every group and once without
        the one in question. aLocalGroups pairs with aEnglishGroups. *)
      constructor CreateWithGroups(const aNeedle, aFillerWords: string;
                                   const aEnglishGroups, aLocalGroups: array of string);

      (* How well one row answers the question. aHelpWords is the row's help
        text passed through PrefsHelpWords ONCE, when the index is built, not
        per keystroke. PREFS_MATCH_NONE = do not show it; higher sorts first. *)
      function Score(const aCaption, aCommand, aHelpWords: string): integer;

      (* The words the question pass searches for (the filler gone) -- for a
        test, and for a caller that wants to say what was searched. *)
      function WordCount: integer;
      function WordAt(const aIndex: integer): string;
   end;

   (* One row of a ranked result: Index into the rows as they were added,
     Score as TPrefsQuestion.Score gives it. *)
   TPrefsRankedRow = record
      Index: integer;
      Score: integer;
   end;
   TPrefsRankedRows = array of TPrefsRankedRow;

   (* THE ONE RANKER. Preferences adds its rows once, when its index is
     built; each keystroke calls Rank. uTestPrefsSearch ranks the real
     registry through the same class, so a pinned order is the shown order.

     Each row is FOLDED ONCE, here, at Add -- never per keystroke.

     THE ORDER, best first (Rank):
       1. Score, descending -- TPrefsQuestion.Score, unchanged;
       2. a row whose CAPTION AND COMMAND both hold every searched word;
       3. more NAME WORDS: words of the caption plus words of the command
          (counted separately, so a word in both counts twice) that start
          with a searched word -- 'mul' counts MULTIPLIER and MULT;
       4. the shorter caption;
       5. the folded caption, ordinal; last the order the rows were added.
     The searched words are every word typed for a first-pass (literal)
     hit, and the question's words (filler gone) for a second-pass hit.
     Keys 2 to 5 only order rows of EQUAL score, so the score tiers -- and
     everything pinned about them -- are untouched. Deterministic: the same
     needle over the same rows gives the same list. *)
   TPrefsSearchIndex = class(TObject)
   private
      FCaptions: TPrefsWordList;   // folded
      FCommands: TPrefsWordList;   // folded
      FHelps: TPrefsWordList;      // PrefsHelpWords, folded already
   public
      procedure Clear;
      (* aCommand may carry extra keywords after the command; they rank as
        the command does. aHelpWords is PrefsHelpWords(help text). Answers
        the row's index. *)
      function Add(const aCaption, aCommand, aHelpWords: string): integer;
      function Count: integer;
      (* Every row aQuestion scores above PREFS_MATCH_NONE, best first,
        UNCAPPED -- a caller that shows only so many cuts the list itself. *)
      function Rank(const aQuestion: TPrefsQuestion): TPrefsRankedRows;
   end;

(* Help text as the question pass searches it: folded (SearchFold), every
  character that is not a letter or a digit made a space, and a space at
  each end, so "the start of a word" is ' ' + word. Computed once per row. *)
function PrefsHelpWords(const aHelpText: string): string;

(* The UI language's words for each related group, in the order of
  PREFS_RELATED_GROUPS_EN: the resourcestrings uAppStrings.SPrefsSearchGroup*,
  read when called, so a catalogue in force is honoured. Untranslated, each is
  its English group -- joined to itself, which adds nothing. *)
function PrefsLocalRelatedGroups: TPrefsWordList;

(* CASE AND ACCENT FOLDING, used on BOTH sides -- the needle and every row --
  so that what the operator types and what the row says meet in one form:
    * ASCII and the tabled scripts are upper-cased HERE, by table, not by
      the locale: Latin-1, Latin Extended-A, the Romanian comma letters,
      Greek and Cyrillic (Russian, Ukrainian, Serbian, Mongolian);
    * an accented Latin letter becomes its base letter (e-acute -> E,
      l-stroke -> L), sharp s becomes SS, a Greek vowel loses its tonos,
      Cyrillic yo becomes ye; a combining accent (U+0300..U+036F) is dropped;
    * the separators IsWordChar refuses (NBSP, guillemets, typographic
      quotes, dashes, CJK punctuation) become a plain space;
    * any OTHER cased letter goes through SysUtils.UnicodeUpperCase, once,
      after the table -- so the locale never sees an ASCII letter, and a
      Turkish locale cannot turn I into dotted I.
  CJK has no case and passes through. *)
function SearchFold(const aText: string): string;

implementation

uses
   SysUtils,
   uAppStrings;   (* SPrefsSearchGroup*: resourcestrings only, no uses of its own *)

{ Does aHay contain aNeedle at the start of any WORD?  'zero' matches
  'LEADING ZERO CHARACTER' at word 2. Cheaper and more predictable than fuzzy
  matching, and it is what makes a partial word feel like it worked. }
function StartsAWord(const aHay, aNeedle: string): boolean;
var
   i: integer;
   atStart: boolean;
begin
   Result := False;
   if (aNeedle = '') or (Length(aNeedle) > Length(aHay)) then
      begin
      Exit;
      end;

   for i := 1 to Length(aHay) - Length(aNeedle) + 1 do
      begin
      atStart := (i = 1) or (aHay[i - 1] = ' ') or (aHay[i - 1] = '-');
      if atStart and (Copy(aHay, i, Length(aNeedle)) = aNeedle) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

{ The score for ONE token. Zero means this token matched nothing, which kills
  the whole match -- see PrefsMatchScore. }
function TokenScore(const aCaption, aCommand, aToken: string): integer;
begin
   if (aCaption = aToken) or (aCommand = aToken) then
      begin
      Result := PREFS_MATCH_EXACT;
      end
   else if Copy(aCaption, 1, Length(aToken)) = aToken then
      begin
      Result := PREFS_MATCH_CAPTION_START;
      end
   else if Copy(aCommand, 1, Length(aToken)) = aToken then
      begin
      Result := PREFS_MATCH_COMMAND_START;
      end
   else if StartsAWord(aCaption, aToken) then
      begin
      Result := PREFS_MATCH_CAPTION_WORD;
      end
   else if StartsAWord(aCommand, aToken) then
      begin
      Result := PREFS_MATCH_COMMAND_WORD;
      end
   else if Pos(aToken, aCaption) > 0 then
      begin
      Result := PREFS_MATCH_CAPTION_PART;
      end
   else if Pos(aToken, aCommand) > 0 then
      begin
      Result := PREFS_MATCH_COMMAND_PART;
      end
   else
      begin
      Result := PREFS_MATCH_NONE;
      end;
end;

(* PrefsMatchScore over a FOLDED caption, command and needle. *)
function MatchScoreFolded(const cap, cmd, aNeedle: string): integer;
var
   needle, token: string;
   sp, score, best: integer;
   any: boolean;
begin
   Result := PREFS_MATCH_NONE;

   needle := Trim(aNeedle);
   if needle = '' then
      begin
      Exit;
      end;

   // THE WHOLE NEEDLE AS ONE PHRASE, FIRST. 'SAY HI ENABLE' is three tokens,
   // and scoring it token-by-token would rank it below a row that merely
   // contains all three words somewhere -- so typing a setting's full name
   // would NOT put it at the top, which is the one case a search box must get
   // right. A contiguous phrase scores at least as well as its tokens do.
   Result := TokenScore(cap, cmd, needle);
   if Result = PREFS_MATCH_EXACT then
      begin
      Exit;
      end;

   // THE WEAKEST TOKEN DECIDES.  Scoring by the best token would let one strong
   // hit carry a row whose other token matched nothing anywhere -- 'cw zzz'
   // would still return every CW setting, which reads as a broken search rather
   // than an empty result.
   best := PREFS_MATCH_EXACT + 1;
   any  := False;

   while needle <> '' do
      begin
      sp := Pos(' ', needle);
      if sp = 0 then
         begin
         token  := needle;
         needle := '';
         end
      else
         begin
         token  := Copy(needle, 1, sp - 1);
         needle := Trim(Copy(needle, sp + 1, Length(needle)));
         end;

      if token = '' then
         begin
         Continue;
         end;

      score := TokenScore(cap, cmd, token);
      if score = PREFS_MATCH_NONE then
         begin
         // One token matched nothing: the row is out, even if the phrase pass
         // above scored it. 'farnsworth zzz' must return nothing.
         Result := PREFS_MATCH_NONE;
         Exit;
         end;

      any := True;
      if score < best then
         begin
         best := score;
         end;
      end;

   // The better of the two readings: a phrase hit, or the weakest of the tokens.
   // Never worse than the phrase pass already found, so adding a word can narrow
   // the list but cannot demote a row that still contains the phrase.
   if any and (best > Result) then
      begin
      Result := best;
      end;
end;

function PrefsMatchScore(const aCaption, aCommand, aNeedle: string): integer;
begin
   Result := MatchScoreFolded(SearchFold(aCaption), SearchFold(aCommand),
                              SearchFold(aNeedle));
end;

(* ------------------------------------------------------------- folding --- *)

const
   (* Base letter for U+00C0..U+00FF, one per code point; '.' = no base
     letter (AE, multiply, O-slash is O, thorn, divide), handled in code. *)
   LATIN1_BASE =
      'AAAAAA.CEEEEIIII' +     // C0..CF
      'DNOOOOO.OUUUUY..' +     // D0..DF (sharp s is handled before this)
      'AAAAAA.CEEEEIIII' +     // E0..EF
      'DNOOOOO.OUUUUY.Y';      // F0..FF
   (* Base letter for U+0100..U+017F; '.' = no base letter (IJ, kra,
     n-apostrophe, eng, OE). *)
   LATIN_EXT_A_BASE =
      'AAAAAACCCCCCCCDD' +     // 0100..010F
      'DDEEEEEEEEEEGGGG' +     // 0110..011F
      'GGGGHHHHIIIIIIII' +     // 0120..012F
      'II..JJKK.LLLLLLL' +     // 0130..013F
      'LLLNNNNNN...OOOO' +     // 0140..014F
      'OO..RRRRRRSSSSSS' +     // 0150..015F
      'SSTTTTTTUUUUUUUU' +     // 0160..016F
      'UUUUWWYYYZZZZZZS';      // 0170..017F

(* The separators a word never contains, beyond ASCII: no-break space,
  guillemets, the typographic quotes and dashes, and CJK and full-width
  punctuation. SearchFold makes each a plain space. *)
function IsExtraSeparator(const aCode: integer): boolean;
begin
   case aCode of
      $00A0, $00AB, $00BB,
      $2010..$2015,           // hyphen .. horizontal bar, en and em dash
      $2018..$201F,           // single and double quotes, low and high
      $2039, $203A,           // single guillemets
      $3000..$303F,           // CJK symbols and punctuation, ideographic space
      $FF00..$FF0F:           // full-width punctuation
         begin
         Result := True;
         end;
   else
      begin
      Result := False;
      end;
   end;
end;

(* A code point with no case that needs no RTL call: CJK, kana, Hangul. *)
function IsCaselessScript(const aCode: integer): boolean;
begin
   Result := ((aCode >= $1100) and (aCode <= $11FF)) or
             ((aCode >= $2E80) and (aCode <= $9FFF)) or
             ((aCode >= $AC00) and (aCode <= $D7AF)) or
             ((aCode >= $F900) and (aCode <= $FAFF));
end;

(* Does the text hold a CJK code point? Such a word has no spaces around it,
  so the help is searched for it as a SUBSTRING (HelpHasWord). *)
function HasCaselessScript(const aText: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 1 to Length(aText) do
      begin
      if IsCaselessScript(Ord(aText[i])) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* One code point through the tables. aCode is changed to the folded code
  point, or to -1 for a code point that is dropped. A False result says the
  tables do not know it: SearchFold leaves such text to UnicodeUpperCase. *)
function FoldByTable(var aCode: integer): boolean;
var
   base: char;
begin
   Result := True;
   if aCode < $80 then
      begin
      if (aCode >= Ord('a')) and (aCode <= Ord('z')) then
         begin
         aCode := aCode - 32;
         end;
      end
   else if IsExtraSeparator(aCode) then
      begin
      aCode := Ord(' ');
      end
   else if (aCode >= $00C0) and (aCode <= $00FF) then
      begin
      base := LATIN1_BASE[aCode - $00C0 + 1];
      if base <> '.' then
         begin
         aCode := Ord(base);
         end
      else if (aCode >= $00E0) and (aCode <> $00F7) and (aCode <> $00FF) then
         begin
         aCode := aCode - 32;           // ae -> AE, thorn -> THORN
         end;
      end
   else if (aCode >= $0100) and (aCode <= $017F) then
      begin
      base := LATIN_EXT_A_BASE[aCode - $0100 + 1];
      if base <> '.' then
         begin
         aCode := Ord(base);
         end
      else if (aCode = $0133) or (aCode = $014B) or (aCode = $0153) then
         begin
         aCode := aCode - 1;            // ij, eng, oe to their capitals
         end;
      end
   else if (aCode >= $0218) and (aCode <= $021B) then
      begin
      if aCode <= $0219 then
         begin
         aCode := Ord('S');             // Romanian s-comma
         end
      else
         begin
         aCode := Ord('T');             // Romanian t-comma
         end;
      end
   else if (aCode >= $0300) and (aCode <= $036F) then
      begin
      aCode := -1;                      // a combining accent: dropped
      end
   else if (aCode >= $0386) and (aCode <= $03CE) then
      begin
      case aCode of
         $0386, $03AC:                  // alpha with tonos
            begin
            aCode := $0391;
            end;
         $0388, $03AD:                  // epsilon
            begin
            aCode := $0395;
            end;
         $0389, $03AE:                  // eta
            begin
            aCode := $0397;
            end;
         $038A, $0390, $03AA,
         $03AF, $03CA:                  // iota, with tonos or dialytika
            begin
            aCode := $0399;
            end;
         $038C, $03CC:                  // omicron
            begin
            aCode := $039F;
            end;
         $038E, $03AB, $03B0,
         $03CB, $03CD:                  // upsilon
            begin
            aCode := $03A5;
            end;
         $038F, $03CE:                  // omega
            begin
            aCode := $03A9;
            end;
         $03C2:                         // final sigma
            begin
            aCode := $03A3;
            end;
         $03B1..$03C1, $03C3..$03C9:    // the plain small letters
            begin
            aCode := aCode - $20;
            end;
      end;
      end
   else if (aCode >= $0400) and (aCode <= $04FF) then
      begin
      if (aCode >= $0430) and (aCode <= $044F) then
         begin
         aCode := aCode - $20;
         end
      else if (aCode >= $0450) and (aCode <= $045F) then
         begin
         aCode := aCode - $50;
         end
      else if (((aCode >= $0460) and (aCode <= $0481)) or
               ((aCode >= $048A) and (aCode <= $04BF)) or
               ((aCode >= $04D0) and (aCode <= $04FF))) and
              Odd(aCode) then
         begin
         aCode := aCode - 1;            // ghe-upturn, straight u, barred o ...
         end
      else if (aCode >= $04C1) and (aCode <= $04CE) and not Odd(aCode) then
         begin
         aCode := aCode - 1;
         end
      else if aCode = $04CF then
         begin
         aCode := $04C0;
         end;
      if aCode = $0401 then
         begin
         aCode := $0415;                // yo -> ye
         end;
      end
   else if IsCaselessScript(aCode) then
      begin
      // no case; nothing to do
      end
   else
      begin
      Result := False;
      end;
end;

function SearchFold(const aText: string): string;
var
   i, n, code: integer;
   needsRtl: boolean;
begin
   SetLength(Result, 2 * Length(aText));   // sharp s -> SS is the only growth
   n := 0;
   needsRtl := False;
   for i := 1 to Length(aText) do
      begin
      code := Ord(aText[i]);
      if (code = $00DF) or (code = $1E9E) then
         begin
         Result[n + 1] := 'S';
         Result[n + 2] := 'S';
         Inc(n, 2);
         Continue;
         end;
      if not FoldByTable(code) then
         begin
         needsRtl := True;
         end;
      if code >= 0 then
         begin
         Inc(n);
         Result[n] := WideChar(code);
         end;
      end;
   SetLength(Result, n);

   (* Only text the tables did not cover pays for the RTL call. Every ASCII
     letter is upper case by now, so the locale's own rules (a Turkish
     dotted I) cannot touch one. *)
   if needsRtl then
      begin
      Result := UnicodeUpperCase(Result);
      end;
end;

(* ------------------------------------------------------ the question pass - *)

(* A letter or digit, for splitting words. Anything above ASCII counts as a
  letter, so a word in a translated help text is kept whole rather than cut at
  its first accented letter -- except the separators IsExtraSeparator names
  (SearchFold has made those spaces already; this holds for unfolded text
  too). Already folded when this is asked. *)
function IsWordChar(const aChar: char): boolean;
begin
   Result := ((aChar >= 'A') and (aChar <= 'Z')) or
             ((aChar >= '0') and (aChar <= '9')) or
             ((Ord(aChar) > 127) and not IsExtraSeparator(Ord(aChar)));
end;

(* Folded, every non-word character a space, runs of spaces kept (they
  cost nothing to search past). *)
function WordsOnly(const aText: string): string;
var
   i: integer;
begin
   Result := SearchFold(aText);
   for i := 1 to Length(Result) do
      begin
      if not IsWordChar(Result[i]) then
         begin
         Result[i] := ' ';
         end;
      end;
end;

function PrefsHelpWords(const aHelpText: string): string;
begin
   if Trim(aHelpText) = '' then
      begin
      Result := '';
      end
   else
      begin
      Result := ' ' + WordsOnly(aHelpText) + ' ';
      end;
end;

(* Split on spaces into upper-case words; empty pieces are dropped. *)
procedure AppendWords(const aText: string; var aWords: TPrefsWordList);
var
   rest, word: string;
   sp: integer;
begin
   rest := Trim(aText);
   while rest <> '' do
      begin
      sp := Pos(' ', rest);
      if sp = 0 then
         begin
         word := rest;
         rest := '';
         end
      else
         begin
         word := Copy(rest, 1, sp - 1);
         rest := Trim(Copy(rest, sp + 1, Length(rest)));
         end;
      if word <> '' then
         begin
         SetLength(aWords, Length(aWords) + 1);
         aWords[High(aWords)] := word;
         end;
      end;
end;

function InWords(const aWord: string; const aWords: TPrefsWordList): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(aWords) do
      begin
      if aWords[i] = aWord then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* Does the help text hold aWord at the START of one of its words? A one- or
  two-letter word must be the WHOLE word -- 'CW' must not be found in every
  CWxxx, and a help text runs to 900 characters, so a loose short match would
  find nearly every row. *)
function HelpHasWord(const aHelpWords, aWord: string): boolean;
begin
   if (aHelpWords = '') or (aWord = '') then
      begin
      Result := False;
      end
   else if HasCaselessScript(aWord) then
      begin
      (* CJK writes no spaces between words, so a word there is anywhere in
        the text -- and most are one or two characters, which the whole-word
        rule below would otherwise demand stand alone. *)
      Result := Pos(aWord, aHelpWords) > 0;
      end
   else if Length(aWord) <= 2 then
      begin
      Result := Pos(' ' + aWord + ' ', aHelpWords) > 0;
      end
   else
      begin
      Result := Pos(' ' + aWord, aHelpWords) > 0;
      end;
end;

function PrefsLocalRelatedGroups: TPrefsWordList;
begin
   (* One line per group, in PREFS_RELATED_GROUPS_EN's order. *)
   SetLength(Result, PREFS_RELATED_GROUP_COUNT);
   Result[0] := SPrefsSearchGroupSpeed;
   Result[1] := SPrefsSearchGroupCode;
   Result[2] := SPrefsSearchGroupMult;
   Result[3] := SPrefsSearchGroupDupe;
   Result[4] := SPrefsSearchGroupMorse;
   Result[5] := SPrefsSearchGroupDigital;
   Result[6] := SPrefsSearchGroupCallsign;
end;

constructor TPrefsQuestion.Create(const aNeedle, aFillerWords: string;
                                  const aLocalGroups: array of string);
begin
   inherited Create;
   Parse(aNeedle, aFillerWords, PREFS_RELATED_GROUPS_EN, aLocalGroups);
end;

constructor TPrefsQuestion.CreateWithGroups(const aNeedle, aFillerWords: string;
                                            const aEnglishGroups, aLocalGroups: array of string);
begin
   inherited Create;
   Parse(aNeedle, aFillerWords, aEnglishGroups, aLocalGroups);
end;

procedure TPrefsQuestion.Parse(const aNeedle, aFillerWords: string;
                               const aEnglishGroups, aLocalGroups: array of string);
var
   typed, filler, words, groupWords: TPrefsWordList;
   g, i, j, k: integer;
begin
   FLiteral := Trim(SearchFold(aNeedle));

   SetLength(typed, 0);
   AppendWords(WordsOnly(aNeedle), typed);
   FTyped := typed;

   SetLength(filler, 0);
   AppendWords(PREFS_FILLER_WORDS_EN, filler);
   AppendWords(WordsOnly(aFillerWords), filler);

   SetLength(words, 0);
   for i := 0 to High(typed) do
      begin
      if not InWords(typed[i], filler) then
         begin
         SetLength(words, Length(words) + 1);
         words[High(words)] := typed[i];
         end;
      end;

   (* "how do I" is a question with nothing in it (see Score for the one
     way such a needle still finds a row). One word is never filler: it is
     somebody typing, and the first pass takes it literally. *)
   FAllFiller := (Length(typed) > 1) and (Length(words) = 0);

   SetLength(FWords, Length(words));
   SetLength(FRelated, Length(words));
   for i := 0 to High(words) do
      begin
      FWords[i] := words[i];
      SetLength(FRelated[i], 0);
      end;

   (* Each word's related words: every OTHER word of every group it is in.
     Group g is English group g joined to the UI language's group g. *)
   for g := 0 to High(aEnglishGroups) do
      begin
      SetLength(groupWords, 0);
      AppendWords(WordsOnly(aEnglishGroups[g]), groupWords);
      if g <= High(aLocalGroups) then
         begin
         AppendWords(WordsOnly(aLocalGroups[g]), groupWords);
         end;
      for i := 0 to High(FWords) do
         begin
         if not InWords(FWords[i], groupWords) then
            begin
            Continue;
            end;
         for j := 0 to High(groupWords) do
            begin
            if (groupWords[j] <> FWords[i]) and
               not InWords(groupWords[j], FRelated[i]) then
               begin
               k := Length(FRelated[i]);
               SetLength(FRelated[i], k + 1);
               FRelated[i][k] := groupWords[j];
               end;
            end;
         end;
      end;
end;

function TPrefsQuestion.WordCount: integer;
begin
   Result := Length(FWords);
end;

function TPrefsQuestion.WordAt(const aIndex: integer): string;
begin
   Result := FWords[aIndex];
end;

function TPrefsQuestion.Score(const aCaption, aCommand, aHelpWords: string): integer;
begin
   Result := ScoreFolded(SearchFold(aCaption), SearchFold(aCommand), aHelpWords);
end;

function TPrefsQuestion.ScoreFolded(const aCap, aCmd, aHelpWords: string): integer;
var
   cap, cmd: string;
   literal, i, j, s, matched, named, weakest: integer;
   found: boolean;
begin
   Result := PREFS_MATCH_NONE;
   if FLiteral = '' then
      begin
      Exit;
      end;

   (* THE FIRST PASS, UNCHANGED. Whatever it finds is found, above the rest
     -- with ONE exception, a needle made only of filler words. "how do I"
     is found by the first pass inside SHOW and WINDOW, which is noise; but
     'my i' and 'my it' are an operator typing towards MY IOTA and MY ITU
     ZONE, and must not empty the list mid-word. So for such a needle the
     first pass counts only when every word STARTS a word of the name. *)
   literal := MatchScoreFolded(aCap, aCmd, FLiteral);
   if FAllFiller and (literal < PREFS_MATCH_COMMAND_WORD) then
      begin
      Exit;
      end;
   if literal > PREFS_MATCH_NONE then
      begin
      Result := PREFS_RANK_LITERAL + literal;
      Exit;
      end;
   if FAllFiller then
      begin
      Exit;
      end;

   if Length(FWords) = 0 then
      begin
      Exit;
      end;

   cap := aCap;
   cmd := aCmd;
   matched := 0;
   named   := 0;
   weakest := PREFS_MATCH_EXACT;

   for i := 0 to High(FWords) do
      begin
      s := TokenScore(cap, cmd, FWords[i]);
      if s > PREFS_MATCH_NONE then
         begin
         Inc(matched);
         Inc(named);
         if s < weakest then
            begin
            weakest := s;
            end;
         Continue;
         end;

      (* A related word in the NAME stands in, ranked as the weakest kind of
        name match -- and ahead of the word itself in the help, so 'CW speed'
        finds CODE SPEED by its name rather than by its description. *)
      found := False;
      for j := 0 to High(FRelated[i]) do
         begin
         if TokenScore(cap, cmd, FRelated[i][j]) > PREFS_MATCH_NONE then
            begin
            Inc(matched);
            Inc(named);
            weakest := PREFS_MATCH_COMMAND_PART;
            found   := True;
            Break;
            end;
         end;
      if found then
         begin
         Continue;
         end;

      if HelpHasWord(aHelpWords, FWords[i]) then
         begin
         Inc(matched);
         Continue;
         end;

      (* Last, a related word in the help. *)
      for j := 0 to High(FRelated[i]) do
         begin
         if HelpHasWord(aHelpWords, FRelated[i][j]) then
            begin
            Inc(matched);
            Break;
            end;
         end;
      end;

   (* MORE THAN HALF. Two words need both, three need two, five need three. *)
   if 2 * matched <= Length(FWords) then
      begin
      Exit;
      end;

   if named = 0 then
      begin
      weakest := PREFS_MATCH_NONE;
      end;
   Result := (matched * PREFS_RANK_PER_WORD) +
             (named * PREFS_RANK_PER_NAMED_WORD) +
             weakest;
end;

(* How many words of aText (folded) start with one of aTokens. *)
function CountWordsStartingWith(const aText: string;
                                const aTokens: TPrefsWordList): integer;
var
   words: TPrefsWordList;
   i, j: integer;
begin
   Result := 0;
   SetLength(words, 0);
   AppendWords(WordsOnly(aText), words);
   for i := 0 to High(words) do
      begin
      for j := 0 to High(aTokens) do
         begin
         if Copy(words[i], 1, Length(aTokens[j])) = aTokens[j] then
            begin
            Inc(Result);
            Break;
            end;
         end;
      end;
end;

procedure TPrefsQuestion.TieKeys(const aCap, aCmd: string; const aScore: integer;
                                 out aBothNames: boolean; out aNameWords: integer);
var
   tokens: TPrefsWordList;
   i: integer;
begin
   (* A first-pass hit was found by everything typed; a second-pass hit by
     the question's words. A one-word filler needle ('my') has no question
     words, so it keeps what was typed. *)
   if (aScore >= PREFS_RANK_LITERAL) or (Length(FWords) = 0) then
      begin
      tokens := FTyped;
      end
   else
      begin
      tokens := FWords;
      end;

   aBothNames := Length(tokens) > 0;
   for i := 0 to High(tokens) do
      begin
      if (Pos(tokens[i], aCap) = 0) or (Pos(tokens[i], aCmd) = 0) then
         begin
         aBothNames := False;
         Break;
         end;
      end;

   aNameWords := CountWordsStartingWith(aCap, tokens) +
                 CountWordsStartingWith(aCmd, tokens);
end;

(* ---------------------------------------------------------- the ranker --- *)

procedure TPrefsSearchIndex.Clear;
begin
   SetLength(FCaptions, 0);
   SetLength(FCommands, 0);
   SetLength(FHelps, 0);
end;

function TPrefsSearchIndex.Add(const aCaption, aCommand, aHelpWords: string): integer;
begin
   Result := Length(FCaptions);
   SetLength(FCaptions, Result + 1);
   SetLength(FCommands, Result + 1);
   SetLength(FHelps, Result + 1);
   FCaptions[Result] := SearchFold(aCaption);
   FCommands[Result] := SearchFold(aCommand);
   FHelps[Result]    := aHelpWords;
end;

function TPrefsSearchIndex.Count: integer;
begin
   Result := Length(FCaptions);
end;

function TPrefsSearchIndex.Rank(const aQuestion: TPrefsQuestion): TPrefsRankedRows;
var
   ranked: TPrefsRankedRows;
   both: array of boolean;
   nameWords: array of integer;
   i, j, n, s: integer;
   hit: TPrefsRankedRow;
   hitBoth: boolean;
   hitWords: integer;

   (* Does the hit in hand (hit, hitBoth, hitWords) go above slot aSlot?
     The order is stated on the class. The last two keys compare ordinally
     (the string operators), never by locale collation. *)
   function Above(const aSlot: integer): boolean;
   var
      a, b: integer;
   begin
      a := hit.Index;
      b := ranked[aSlot].Index;
      if hit.Score <> ranked[aSlot].Score then
         begin
         Result := hit.Score > ranked[aSlot].Score;
         end
      else if hitBoth <> both[aSlot] then
         begin
         Result := hitBoth;
         end
      else if hitWords <> nameWords[aSlot] then
         begin
         Result := hitWords > nameWords[aSlot];
         end
      else if Length(FCaptions[a]) <> Length(FCaptions[b]) then
         begin
         Result := Length(FCaptions[a]) < Length(FCaptions[b]);
         end
      else if FCaptions[a] <> FCaptions[b] then
         begin
         Result := FCaptions[a] < FCaptions[b];
         end
      else
         begin
         Result := a < b;
         end;
   end;

begin
   ranked := nil;
   both := nil;
   nameWords := nil;
   Result := nil;
   if aQuestion = nil then
      begin
      Exit;
      end;

   n := 0;
   for i := 0 to High(FCaptions) do
      begin
      s := aQuestion.ScoreFolded(FCaptions[i], FCommands[i], FHelps[i]);
      if s <= PREFS_MATCH_NONE then
         begin
         Continue;
         end;
      hit.Index := i;
      hit.Score := s;
      aQuestion.TieKeys(FCaptions[i], FCommands[i], s, hitBoth, hitWords);

      (* Inserted in place, best first: a few hundred rows at most. *)
      SetLength(ranked, n + 1);
      SetLength(both, n + 1);
      SetLength(nameWords, n + 1);
      j := n;
      while (j > 0) and Above(j - 1) do
         begin
         ranked[j]    := ranked[j - 1];
         both[j]      := both[j - 1];
         nameWords[j] := nameWords[j - 1];
         Dec(j);
         end;
      ranked[j]    := hit;
      both[j]      := hitBoth;
      nameWords[j] := hitWords;
      Inc(n);
      end;
   Result := ranked;
end;

end.
