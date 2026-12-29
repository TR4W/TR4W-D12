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

(* THE DOMESTIC-QTH SHAPES MORE THAN ONE CONTEST READS -- HELPERS, NOT A
  RULE. M11 S6 part 1, 2026-10-14 (docs/CONTEST_FACTORY_M11_PLAN.md S6).

  Each contest's domestic multiplier is its class's own rule now
  (TContestBase.DomesticMultiplierFromQTH and DomesticMultiplierHint).
  Until S6 the rule was two copies of one `if ContestSession.DomesticMult =`
  ladder -- LOGDOM.GetDomQTH for a received QTH and LOGSTUFF.DomStringParse
  for the need-multiplier hint (plan F6) -- choosing a shape FOR the
  contest. What is left here is the shapes several sponsors happen to
  share: an RDA district (RDA, the ALRS cup), a DOK (WAG, the DARC 10 m), a
  grid square (the six VHF contests) and a grid field (five contests). The
  design's definition of a helper (CONTEST_OWNERSHIP_DESIGN.md 1.3):
  called BY the class's own code, never selected for it, and holding no
  rule identity.

  EACH BODY IS ITS ARM'S TEST, AS IT STOOD -- in both copies, which agreed
  on every one of these four. Each answers whether the text has the shape,
  and the key it gives when it does; what a contest does with "no" is the
  contest's (GetDomQTH's DOK arm kept the QTH, its grid arms did not), so
  the class's own code says so.

  F6 IS NOT FIXED HERE. The two copies differed in control flow, not in
  these tests: GetDomQTH's IOTA arm falls through to the domestic file and
  DomStringParse's DOK arm returns an unassigned local. Both are
  transcribed where they stood -- the RSGB IOTA's and the DOK contests'
  classes -- and recorded there.

  WHAT IS DELIBERATELY NOT A HELPER. WYSIWYG (the text is the key) and the
  IOTA reference (the RSGB IOTA's alone): a helper would hold nothing but
  one contest's choice (design 1.3, 1.4). *)
unit uDomesticKey;

{$I tr4w.inc}

interface

(* AN RDA DISTRICT -- two letters, two digits, exactly ('MO12'). The key is
   the text. *)
function RDADistrictKey(const aText: ShortString; out aKey: ShortString): boolean;

(* A DOK BY ITS FIRST LETTER -- WAG's multiplier (WAG-Rules.txt 5: "each
   first letter of the DOK"): the key is the text's FIRST LETTER ('B01' gives
   'B'). False, aKey empty, when the text has no letter, and for NM
   (IsDARCNoMember), which is no DOK. *)
function DOKKey(const aText: ShortString; out aKey: ShortString): boolean;

(* A WHOLE DOK -- the DARC 10 m's multiplier (10mContestRules.txt: "each DOK
   reached per mode", "each different DOK"; 2026-12-16): the key is the whole
   text ('B01' gives 'B01'). False, aKey empty, when the text has no letter,
   and for NM (IsDARCNoMember), which is no DOK. *)
function WholeDOKKey(const aText: ShortString; out aKey: ShortString): boolean;

(* "NM" -- A GERMAN STATION THAT IS NO DARC MEMBER SENDS IT IN PLACE OF A DOK,
   and it counts as NO multiplier (WAG-Rules.txt 5, DARC-XMAS-RULES.txt 4,
   10mContestRules.txt lines 26 and 90). Case is folded; blanks around it are
   not trimmed. The ONE statement of the word, asked by the word rule, the two
   DOK keys and each DARC class's CountsAsMultiplier. *)
function IsDARCNoMember(const aText: string): boolean;

(* A QSO WHOSE DOMESTIC ANSWER IS NM -- its multiplier key (DomMultQTH), its
   resolved QTH (DomesticQTH) or its typed QTH (QTHString), any of them. The
   one test the three DARC classes' CountsAsMultiplier ask: a row logged before
   2026-12-16 may carry another key for NM (WAG's DOKKey gave 'N'), which only
   its QTH still names. *)
function QSOQTHIsDARCNoMember(const aMultiplierKey: string;
                              const aDomesticQTH: string;
                              const aTypedQTH: string): boolean;

(* A DARC RECEIVED EXCHANGE THAT CARRIES A DOK OR NM -- some word of aText
   that is not digits only. Asked AFTER DARCExchangeHasImproperWord accepted
   the text, so such a word is a DOK or NM. A German station must send one
   (10mContestRules.txt lines 24 and 90). *)
function DARCExchangeHasDOKOrNM(const aText: string): boolean;

(* A GERMAN STATION THAT SENT NEITHER A DOK NOR NM -- the worked station's CTY
   country (aCountryID) is DL and aText carries no such word
   (DARCExchangeHasDOKOrNM). The ONE statement of the rule all three DARC
   contests' sponsors give (10mContestRules.txt lines 24 and 90; WAG-Rules.txt
   4; DARC-XMAS-RULES.txt 4: a German station sends RS(T) + its DOK, or NM),
   at every entrant: a DL entrant working a DL station receives the DOK too.
   Each class refuses with SExchangeGermanStationSendsDOKOrNM. *)
function DARCGermanStationLacksDOKOrNM(const aCountryID: string;
                                       const aText: string): boolean;

(* A GRID SQUARE -- four or six characters, field letters A..R, square
   digits, and for six a subsquare of any two letters. The key is the
   four-character square ('FN20AB' gives 'FN20'). *)
function GridSquareKey(const aText: ShortString; out aKey: ShortString): boolean;

(* A GRID FIELD -- a four-character grid square, exactly. The key is its
   two-letter field ('FN20' gives 'FN'). *)
function GridFieldKey(const aText: ShortString; out aKey: ShortString): boolean;

(* A ZONE NUMBER AND NOTHING ELSE -- one or more digits, blanks around them
   allowed ('8 ', '28'). The remembered exchange of a station that sent its
   zone and no HQ or state is that (LOGDUPE's builder appends ' ' + an empty
   QTH), and a contest whose domestic multiplier is any text received
   (IARU HF, WRTC) must not read it as one -- issue 209, NY4I 2026-11-05:
   the zone comes from the call there, as in CQ WW. *)
function IsZoneNumberOnly(const aText: ShortString): boolean;

(* A WORD OF A DARC RECEIVED EXCHANGE -- WAG, the DARC Christmas contest and
   the DARC 10 m (NY4I, 2026-12-16, issue 467's audit: '599 123 XQZ' was
   taken). WAG-Rules.txt 4 and DARC-XMAS-RULES.txt 4: a German station sends
   RS(T) + its DOK, or "NM" when it is no DARC/VFDB member; everyone else
   sends RS(T) + serial (docs/ContestRules/DARC/NonGerman.cbr: '59 0001',
   '59 R04', '599 C25'). So every word received is one of, judged by its
   KIND, in any order:
     - digits only: the RS(T) or a serial;
     - NM (upper case after folding);
     - a REGULAR DOK: one letter and two digits (P03, F41, Z17);
     - a SPECIAL DOK: 3 to 8 letters and digits with at least one letter,
       which may begin with figures (60CHILD, 123X).
   TWO ASSUMPTIONS, neither in the sponsor's text:
     - THE 8-CHARACTER CAP on a special DOK (NY4I accepted it, 2026-12-16).
     - A THREE-CHARACTER WORD THAT BEGINS WITH A LETTER IS A REGULAR DOK, so
       it must be letter-digit-digit: R0O (a zero typed as the letter O) and
       XQZ are refused, as NY4I's cases ask, where the special-DOK shape alone
       would take them.
   The multiplier is not decided here: it is the contest's (WAG: DOKKey's
   first letter; the DARC 10 m: WholeDOKKey; the DARC Christmas: the text). *)
function IsDARCExchangeWord(const aWord: string): boolean;

(* THE FIRST WORD OF aText (blank-separated) that IsDARCExchangeWord refuses,
   in aWord. False, aWord empty, when every word is one. *)
function DARCExchangeHasImproperWord(const aText: string; out aWord: string): boolean;

(* THE NEXT BLANK-SEPARATED WORD OF aText, from aIndex (1-based; a caller
   starts at 1), in aWord; aIndex is left after it. False, aWord empty, when
   no word is left. The one word cut a received-exchange word rule walks with
   (the DARC contests', 2026-12-16). *)
function NextExchangeWord(const aText: string; var aIndex: integer;
                          out aWord: string): boolean;

(* THE LAST WORD OF aText THAT IS ALL DIGITS, as typed; '' when none is. *)
function LastNumberWord(const aText: string): string;

(* THE FIRST WORD OF aText THAT IS NOT ALL DIGITS, as typed; '' when all are. *)
function FirstWordNotANumber(const aText: string): string;

(* THE LAST WORD OF aText THAT IS ALL DIGITS AND HAS THE VALUE aValue, as typed
   ('007' for 7); '' when none has. For a refusal that knows the number and
   must name the word: only the caret needs it. *)
function NumberWordOfValue(const aText: string; aValue: integer): string;

(* THE CW CUT NUMBERS OF aWord AS DIGITS -- T and O are 0, A 1, U 2, E 5,
   N 9; every other character is left as it is. UPPER CASE ONLY: a caller
   that folds case folds it first. The ONE table of them: the engine's
   LOGSTUFF.LookForCutNumbers (which every RS(T)-and-serial parse runs before
   it reads a number) maps through it, so a word rule that asks
   IsCWCutNumberWord accepts exactly the words that parse reads as a
   number (2026-12-16). *)
function CWCutNumberDigits(const aWord: string): string;

(* A WORD THAT IS A NUMBER IN CW -- one or more characters, each a digit or
   a cut number (T O A U E N, CWCutNumberDigits' letters): 599, 5NN, 123,
   1TT, ATT. Case is folded. The RS(T) or a serial as a CW operator types
   it. *)
function IsCWCutNumberWord(const aWord: string): boolean;

(* aText WITH EVERY WORD THAT IS A NUMBER IN CW (IsCWCutNumberWord) GIVEN AS
   DIGITS, either case (5nn TT7 -> 599 007); every other word as typed. The
   words are rejoined with one blank. For a contest whose word rule takes cut
   numbers and whose format reads the text before the engine's own cut-number
   step could (Arktika Spring chooses its parse by "digits and blanks"), and
   for one whose typed text may be lower case (the engine's table is upper
   case only). *)
function CWNumbersAsDigits(const aText: string): string;

(* A WORD OF AN ARKTIKA SPRING RECEIVED EXCHANGE (NY4I, 2026-12-16; field
   Member): a number in CW (the RS(T) or a serial, cut numbers included --
   IsCWCutNumberWord), or AC and one or more digits (a club member's number,
   AC123). Case is folded. *)
function IsArktikaExchangeWord(const aWord: string): boolean;

(* A WORD OF A PCC (PRO CW CONTEST) RECEIVED EXCHANGE (NY4I, 2026-12-16;
   precedent CQ WPX, no QTH): a number in CW (the RS(T) or a serial, cut
   numbers included -- IsCWCutNumberWord: 5NN, TT7), or such a serial with M
   or /M after it -- a CW-club MEMBER's mark, not a mobile (123M, 123/M,
   TT7M), or the mark on its own after the serial (PCCRules.txt 7: "599 001M
   or 599 001 M"). Case is folded. *)
function IsPCCExchangeWord(const aWord: string): boolean;

(* A WORD OF THE POWER AN ARRL DX W/VE ENTRANT RECEIVES (NY4I, 2026-12-16):
   digits and the cut letters T A U N (T=0 A=1 U=2 N=9), optionally ending
   in K or KW -- 100, NN, ATT, 1K, K, KW. The RS(T) is such a word too (599,
   5NN), so every word of the exchange is asked. Case is folded; the power
   is stored as sent. *)
function IsARRLDXPowerWord(const aWord: string): boolean;

implementation

uses
   (* ValChecked -- NumberWordOfValue. *)
   utils_text;

(* EVERY CHARACTER OF aText FROM aFirst ON IS A DIGIT, and there is at least
   one. Comparisons, not set membership: a string's char may be wide here. *)
function DigitsFrom(const aText: string; aFirst: integer): boolean;
var
   index: integer;
begin
   Result := aFirst <= Length(aText);
   for index := aFirst to Length(aText) do
      begin
      if (aText[index] < '0') or (aText[index] > '9') then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

function CWCutNumberDigits(const aWord: string): string;
var
   index: integer;
begin
   Result := aWord;
   for index := 1 to Length(Result) do
      begin
      if (Result[index] = 'T') or (Result[index] = 'O') then
         begin
         Result[index] := '0';
         end
      else if Result[index] = 'A' then
         begin
         Result[index] := '1';
         end
      else if Result[index] = 'U' then
         begin
         Result[index] := '2';
         end
      else if Result[index] = 'E' then
         begin
         Result[index] := '5';
         end
      else if Result[index] = 'N' then
         begin
         Result[index] := '9';
         end;
      end;
end;

function IsCWCutNumberWord(const aWord: string): boolean;
begin
   Result := DigitsFrom(CWCutNumberDigits(UpCase(aWord)), 1);
end;

function CWNumbersAsDigits(const aText: string): string;
var
   index: integer;
   word: string;
begin
   Result := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if IsCWCutNumberWord(word) then
         begin
         word := CWCutNumberDigits(UpCase(word));
         end;
      if Result <> '' then
         begin
         Result := Result + ' ';
         end;
      Result := Result + word;
      end;
end;

function IsArktikaExchangeWord(const aWord: string): boolean;
var
   word: string;
begin
   word := UpCase(aWord);
   Result := IsCWCutNumberWord(word) or
             ((Copy(word, 1, 2) = 'AC') and DigitsFrom(word, 3));
end;

function IsPCCExchangeWord(const aWord: string): boolean;
var
   word: string;
begin
   word := UpCase(aWord);
   if IsCWCutNumberWord(word) then
      begin
      Result := True;
      Exit;
      end;
   (* The member's mark logged as a word of its own. *)
   if (word = 'M') or (word = '/M') then
      begin
      Result := True;
      Exit;
      end;
   if Copy(word, Length(word) - 1, 2) = '/M' then
      begin
      Result := IsCWCutNumberWord(Copy(word, 1, Length(word) - 2));
      Exit;
      end;
   if Copy(word, Length(word), 1) = 'M' then
      begin
      Result := IsCWCutNumberWord(Copy(word, 1, Length(word) - 1));
      Exit;
      end;
   Result := False;
end;

function IsARRLDXPowerWord(const aWord: string): boolean;
var
   word: string;
   last: integer;
   index: integer;
begin
   word := UpCase(aWord);
   Result := word <> '';
   if not Result then
      begin
      Exit;
      end;

   (* The optional K or KW at the end. *)
   last := Length(word);
   if Copy(word, last - 1, 2) = 'KW' then
      begin
      last := last - 2;
      end
   else if word[last] = 'K' then
      begin
      last := last - 1;
      end;

   for index := 1 to last do
      begin
      if not (((word[index] >= '0') and (word[index] <= '9')) or
              (word[index] = 'T') or
              (word[index] = 'A') or
              (word[index] = 'U') or
              (word[index] = 'N')) then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

(* Comparisons, not set membership: a string's char may be wide here. *)
function IsDARCLetter(aChar: char): boolean;
var
   upper: char;
begin
   upper := UpCase(aChar);
   Result := (upper >= 'A') and
             (upper <= 'Z');
end;

function IsDARCDigit(aChar: char): boolean;
begin
   Result := (aChar >= '0') and
             (aChar <= '9');
end;

function IsDARCExchangeWord(const aWord: string): boolean;
const
   (* The special DOK's length -- the cap is the assumption above. *)
   SPECIAL_DOK_MIN = 3;
   SPECIAL_DOK_MAX = 8;
var
   index: integer;
   letters: integer;
   digitsOnly: boolean;
begin
   Result := False;
   if aWord = '' then
      begin
      Exit;
      end;

   letters := 0;
   digitsOnly := True;
   for index := 1 to Length(aWord) do
      begin
      if IsDARCLetter(aWord[index]) then
         begin
         Inc(letters);
         digitsOnly := False;
         end
      else if not IsDARCDigit(aWord[index]) then
         begin
         Exit;
         end;
      end;

   (* The RS(T) or a serial. *)
   if digitsOnly then
      begin
      Result := True;
      Exit;
      end;

   (* A German non-member. *)
   if IsDARCNoMember(aWord) then
      begin
      Result := True;
      Exit;
      end;

   (* A regular DOK -- and every three-character word that begins with a
      letter is held to its shape. *)
   if (Length(aWord) = 3) and IsDARCLetter(aWord[1]) then
      begin
      Result := IsDARCDigit(aWord[2]) and
                IsDARCDigit(aWord[3]);
      Exit;
      end;

   (* A special DOK. *)
   Result := (Length(aWord) >= SPECIAL_DOK_MIN) and
             (Length(aWord) <= SPECIAL_DOK_MAX) and
             (letters > 0);
end;

function NextExchangeWord(const aText: string; var aIndex: integer;
                          out aWord: string): boolean;
var
   start: integer;
begin
   aWord := '';
   while (aIndex <= Length(aText)) and (aText[aIndex] = ' ') do
      begin
      Inc(aIndex);
      end;
   start := aIndex;
   while (aIndex <= Length(aText)) and (aText[aIndex] <> ' ') do
      begin
      Inc(aIndex);
      end;
   aWord := Copy(aText, start, aIndex - start);
   Result := aWord <> '';
end;

function LastNumberWord(const aText: string): string;
var
   index: integer;
   word: string;
begin
   Result := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if DigitsFrom(word, 1) then
         begin
         Result := word;
         end;
      end;
end;

function FirstWordNotANumber(const aText: string): string;
var
   index: integer;
   word: string;
begin
   Result := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if not DigitsFrom(word, 1) then
         begin
         Result := word;
         Exit;
         end;
      end;
end;

function NumberWordOfValue(const aText: string; aValue: integer): string;
var
   index: integer;
   word: string;
   value: integer;
   code: integer;
begin
   Result := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if DigitsFrom(word, 1) then
         begin
         ValChecked(word, value, code);
         if (code = 0) and (value = aValue) then
            begin
            Result := word;
            end;
         end;
      end;
end;

function DARCExchangeHasImproperWord(const aText: string; out aWord: string): boolean;
var
   index: integer;
begin
   Result := False;
   index := 1;
   while NextExchangeWord(aText, index, aWord) do
      begin
      if not IsDARCExchangeWord(aWord) then
         begin
         Result := True;
         Exit;
         end;
      end;
   aWord := '';
end;

(* A field letter, A..R, and a square digit -- the arms' own two tests. *)
function IsFieldLetter(aChar: AnsiChar): boolean;
begin
   Result := (aChar >= 'A') and (aChar <= 'R');
end;

function IsSquareDigit(aChar: AnsiChar): boolean;
begin
   Result := (aChar >= '0') and (aChar <= '9');
end;

(* THE FOUR CHARACTERS OF A GRID SQUARE -- both grid arms opened with this
   test, written out once in each. *)
function HasGridSquareHead(const aText: ShortString): boolean;
begin
   Result := IsFieldLetter(aText[1]) and
             IsFieldLetter(aText[2]) and
             IsSquareDigit(aText[3]) and
             IsSquareDigit(aText[4]);
end;

function RDADistrictKey(const aText: ShortString; out aKey: ShortString): boolean;
begin
   aKey := '';
   Result := False;
   if (Length(aText) = 4)        and
      (aText[1] in ['A'..'Z']) and
      (aText[2] in ['A'..'Z']) and
      (aText[3] in ['0'..'9']) and
      (aText[4] in ['0'..'9'])  then
      begin
      aKey := aText;
      Result := True;
      end;
end;

function DOKKey(const aText: ShortString; out aKey: ShortString): boolean;
var
   index: integer;
begin
   aKey := '';

   (* "NM" (no member) is no DOK and counts as no multiplier: WAG-Rules.txt
      5 and DARC-XMAS-RULES.txt 4 (NY4I, 2026-12-16). *)
   if IsDARCNoMember(string(aText)) then
      begin
      Result := False;
      Exit;
      end;

   for index := 1 to Length(aText) do
      begin
      if aText[index] in ['A'..'Z'] then
         begin
         aKey := Copy(aText, index, 1);
         Break;
         end;
      end;
   Result := aKey <> '';
end;

function WholeDOKKey(const aText: ShortString; out aKey: ShortString): boolean;
var
   firstLetter: ShortString;
begin
   aKey := '';
   (* DOKKey answers the two refusals -- NM, and a text with no letter -- so
      the two keys cannot disagree on what is a DOK. *)
   Result := DOKKey(aText, firstLetter);
   if Result then
      begin
      aKey := aText;
      end;
end;

function IsDARCNoMember(const aText: string): boolean;
begin
   Result := (Length(aText) = 2)       and
             (UpCase(aText[1]) = 'N') and
             (UpCase(aText[2]) = 'M');
end;

function QSOQTHIsDARCNoMember(const aMultiplierKey: string;
                              const aDomesticQTH: string;
                              const aTypedQTH: string): boolean;
begin
   Result := IsDARCNoMember(aMultiplierKey) or
             IsDARCNoMember(aDomesticQTH)   or
             IsDARCNoMember(aTypedQTH);
end;

function DARCExchangeHasDOKOrNM(const aText: string): boolean;
var
   index: integer;
   word: string;
begin
   Result := False;
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if not DigitsFrom(word, 1) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function DARCGermanStationLacksDOKOrNM(const aCountryID: string;
                                       const aText: string): boolean;
begin
   Result := (aCountryID = 'DL') and
             (not DARCExchangeHasDOKOrNM(aText));
end;

function GridSquareKey(const aText: ShortString; out aKey: ShortString): boolean;
begin
   aKey := '';
   Result := False;
   if (Length(aText) <> 4) and (Length(aText) <> 6) then
      begin
      Exit;
      end;

   if not HasGridSquareHead(aText) then
      begin
      Exit;
      end;

   if Length(aText) = 6 then
      begin
      if (aText[5] < 'A') or (aText[5] > 'Z') or
         (aText[6] < 'A') or (aText[6] > 'Z') then
         begin
         Exit;
         end;
      end;

   aKey := Copy(aText, 1, 4);
   Result := True;
end;

function GridFieldKey(const aText: ShortString; out aKey: ShortString): boolean;
begin
   aKey := '';
   Result := False;
   if (Length(aText) = 4) and HasGridSquareHead(aText) then
      begin
      aKey := Copy(aText, 1, 2);
      Result := True;
      end;
end;

function IsZoneNumberOnly(const aText: ShortString): boolean;
var
   i: integer;
   digits: integer;
begin
   Result := False;
   digits := 0;
   for i := 1 to Length(aText) do
      begin
      if IsSquareDigit(aText[i]) then
         begin
         Inc(digits);
         end
      else if aText[i] <> ' ' then
         begin
         Exit;
         end;
      end;
   Result := digits > 0;
end;

end.
