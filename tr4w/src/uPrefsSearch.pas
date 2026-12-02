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

  The form does the enumerating, the sorting and the jumping. This unit answers
  one question: how well does this setting match what the operator typed.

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

   (* Related words: groups separated by ';', words by spaces. A question word
     that matches nothing is tried as each other word of its group. The
     speed and CW groups are what uTestPrefsSearch needs ('make the CW
     faster', 'change my CW speed'), and they are the only ones: issue 396
     asks for a group "only where tests show a need". RIG/RADIO/TRANSCEIVER
     and MEMORY/MACRO/MESSAGE were dropped on 2026-12-02 -- no test needed
     them and they widened answers rather than improving them. Add a group
     with the question that needs it, as a test. *)
   PREFS_RELATED_WORDS_EN =
      'SPEED WPM FASTER SLOWER;CW CODE';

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
      FLiteral: string;                  // the needle as typed, trimmed, upper case
      FAllFiller: boolean;               // two or more words, every one filler
      FWords: TPrefsWordList;              // the words left after the filler went
      FRelated: array of TPrefsWordList;   // per word: the other words of its group
   public
      (* aFillerWords / aRelatedWords are the UI language's own lists, in the
        formats above, ADDED to the English ones; '' adds nothing. *)
      constructor Create(const aNeedle, aFillerWords, aRelatedWords: string);

      (* How well one row answers the question. aHelpWords is the row's help
        text passed through PrefsHelpWords ONCE, when the index is built, not
        per keystroke. PREFS_MATCH_NONE = do not show it; higher sorts first. *)
      function Score(const aCaption, aCommand, aHelpWords: string): integer;

      (* The words the question pass searches for (the filler gone) -- for a
        test, and for a caller that wants to say what was searched. *)
      function WordCount: integer;
      function WordAt(const aIndex: integer): string;
   end;

(* Help text as the question pass searches it: upper case, every character
  that is not a letter or a digit made a space, and a space at each end, so
  "the start of a word" is ' ' + word. Computed once per row. *)
function PrefsHelpWords(const aHelpText: string): string;

implementation

uses
   SysUtils;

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

function PrefsMatchScore(const aCaption, aCommand, aNeedle: string): integer;
var
   cap, cmd, needle, token: string;
   sp, score, best: integer;
   any: boolean;
begin
   Result := PREFS_MATCH_NONE;

   needle := Trim(UpperCase(aNeedle));
   if needle = '' then
      begin
      Exit;
      end;

   cap := UpperCase(aCaption);
   cmd := UpperCase(aCommand);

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

(* ------------------------------------------------------ the question pass - *)

(* A letter or digit, for splitting words. Anything above ASCII counts as a
  letter, so a word in a translated help text is kept whole rather than cut at
  its first accented letter. Already upper case when this is asked. *)
function IsWordChar(const aChar: char): boolean;
begin
   Result := ((aChar >= 'A') and (aChar <= 'Z')) or
             ((aChar >= '0') and (aChar <= '9')) or
             (Ord(aChar) > 127);
end;

(* Upper case, every non-word character a space, runs of spaces kept (they
  cost nothing to search past). *)
function WordsOnly(const aText: string): string;
var
   i: integer;
begin
   Result := UpperCase(aText);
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
   else if Length(aWord) <= 2 then
      begin
      Result := Pos(' ' + aWord + ' ', aHelpWords) > 0;
      end
   else
      begin
      Result := Pos(' ' + aWord, aHelpWords) > 0;
      end;
end;

constructor TPrefsQuestion.Create(const aNeedle, aFillerWords, aRelatedWords: string);
var
   typed, filler, words, groupWords: TPrefsWordList;
   groups: string;
   rest, group: string;
   i, j, k, semi: integer;
begin
   inherited Create;
   FLiteral := Trim(UpperCase(aNeedle));

   SetLength(typed, 0);
   AppendWords(WordsOnly(aNeedle), typed);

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

   (* Each word's related words: every OTHER word of every group it is in. *)
   groups := PREFS_RELATED_WORDS_EN;
   if Trim(aRelatedWords) <> '' then
      begin
      groups := groups + ';' + aRelatedWords;
      end;
   rest := groups;
   while rest <> '' do
      begin
      semi := Pos(';', rest);
      if semi = 0 then
         begin
         group := rest;
         rest  := '';
         end
      else
         begin
         group := Copy(rest, 1, semi - 1);
         rest  := Copy(rest, semi + 1, Length(rest));
         end;

      SetLength(groupWords, 0);
      AppendWords(WordsOnly(group), groupWords);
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
   literal := PrefsMatchScore(aCaption, aCommand, FLiteral);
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

   cap := UpperCase(aCaption);
   cmd := UpperCase(aCommand);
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

end.
