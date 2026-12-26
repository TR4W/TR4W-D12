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

(* WHAT A POTA EXCHANGE CARRIES, RECOGNISED -- a leaf, lifted 2026-10-13 when
  POTA gained its class (design Q6, section 6).

  WHY A LEAF. TContestPOTA writes its own ADIF and reads its own import, and a
  contest class reads no TRDOS unit (design 1.3: "a TRDOS helper is lifted
  before a class may call it"). The three answers it needs lived there:

    IsValidPOTAPark          LOGSTUFF  -- with the two character tests it
                                          alone used
    ResolvePOTAParkFromADIF  LOGSTUFF  -- D5's fix, 3f9e3f28
    LooksLikeAState          Tree      -- every caller was a POTA site

  Each is moved line for line and its original is deleted; LOGSTUFF's POTA
  exchange shape (ProcessRSTAndPOTAPark) reaches them here too, so there is
  one copy of each. Tree's LooksLikeAPOTAPark, a one-line alias of
  IsValidPOTAPark with PostUnit's two POTA tests as its only callers, is
  deleted with them.

  PURE: no globals, and the same answer for the same text. The ONE change is
  that IsValidPOTAPark no longer writes two debug lines per call -- a leaf
  does not reach the program's logger, and nothing read them.

  THIS IS NOT uPOTAParks. That unit is POTA DATA -- the downloaded park list
  and its threads -- and is the engine's. This is the shape of a reference,
  which no list is needed to answer. *)
unit uPOTAReference;

{$I tr4w.inc}

interface

(* Two letters, a hyphen, then four or five digits and nothing else -- 'US-1234',
  'CA-0001', 'us-12345'. Deliberately tight: a park reference and an RST report
  arrive in the same exchange field, so '59' and '599' must not look like
  parks. *)
function IsValidPOTAPark(const park: string): boolean;

(* A TYPED TOKEN AS A REFERENCE: 'us-1274' and 'US1274' are 'US-1274', and
  '1274' (four digits or more) takes the prefix of aMyPark: a park ('US-0663')
  or a prefix alone ('US'); '' has none to give. Anything else -- '59', a word -- comes
  back unchanged, so the exchange parser still sees it; ask IsValidPOTAPark
  about the answer. MOVED FROM uPOTAParks 2026-12-20 (issue 398): it reads no
  list, and the park list control's rules (uPOTAParkChoice) need it too. *)
function NormalizePOTAPark(const AToken: string; const AMyPark: string): string;

(* ONE OR MORE PARKS, COMMA-SEPARATED ('US-1234' or 'US-1234,US-5678', an
  n-fer), in ADIF's POTARefList form: each piece trimmed, rejoined with a
  bare comma, no space (ADIF 3.1.8: "a comma-delimited list of one or more
  POTARef items"). '' when the text is not a list of parks -- an empty piece
  (a stray comma) is not a park. The case is kept as typed. *)
function NormalizedPOTAParkList(const aText: string): string;

(* The parks of a list, each trimmed, in order; an EMPTY array when aText is
  not a list of parks. The one splitter -- the list form above, MY_DXCC /
  MY_STATE and a future one-file-per-park upload all walk this. *)
type
   TPOTAParkArray = array of string;

function SplitPOTAParkList(const aText: string): TPOTAParkArray;

(* Whether aText is a list of one or more parks (NormalizedPOTAParkList <> ''). *)
function IsPOTAParkList(const aText: string): boolean;

(* THE PARKS A SPOT'S COMMENT NAMES -- issue 500: '<FT8> US-3014 Garner State P'
  gives US-3014; 'US-0663 US-1234 2fer' gives both. Upper case, in the
  comment's order, each once. A word is a run of letters, digits and hyphens;
  anything else separates. Only a word IsValidPOTAPark takes counts, so
  'XUS-1234' and '599' are not parks.

  aMayBeCut: the comment filled the spot's notes (TSpotRecord.FNotes keeps 32
  characters), so its LAST word may be cut short -- 'US-1234' may have been
  'US-12345'. A last word that reaches the end of the text is then not taken:
  a cut reference must never be filled in as a park. *)
function POTAParksInComment(const aComment: string; aMayBeCut: boolean): TPOTAParkArray;

(* A REFERENCE THAT ALSO SAYS WHERE IN THE PARK THE STATION IS -- issue 400.
  ADIF 3.1.8's POTARef is xxxx-nnnnn[@yyyyyy], the location an ISO 3166-2 code:
  'US-4562@US-CA' is the Pacific Crest Trail, in California. A station WORKED
  may give one, typed or imported.

  MY PARK NEVER HOLDS ONE: the operator chooses parks and a state, and the
  export writes the two together (uPOTAActivation). So the functions above keep
  refusing the '@', and these are the ones that take it.

  SplitPOTAReference: False, and nothing to rely on in the two answers, when
  aText is not a reference. aLocation is '' for a plain one. *)
function SplitPOTAReference(const aText: string;
                            out aPark, aLocation: string): boolean;
function IsPOTAReference(const aText: string): boolean;
(* 'US-4562' of 'US-4562@US-CA'; anything else unchanged. *)
function POTAParkOfReference(const aText: string): string;
(* NormalizePOTAPark, with a location kept: 'us4562@us-ca' is 'US-4562@US-CA'. *)
function NormalizePOTAReference(const AToken: string; const AMyPark: string): string;
(* The list functions for such references. *)
function SplitPOTAReferenceList(const aText: string): TPOTAParkArray;
function NormalizedPOTAReferenceList(const aText: string): string;
(* THE PARKS ALONE: 'US-4562,US-1234' of 'US-4562@US-CA,US-1234'. A text that
  is no such list comes back unchanged. *)
function ParksWithoutLocation(const aText: string): string;
(* THE US STATE OR CANADIAN PROVINCE a list's locations name, the first of them;
  '' when none does. *)
function StateOfPOTAReferences(const aText: string): string;
(* THE ONE STATE OR PROVINCE EVERY LOCATED PARK OF A LIST NAMES -- the WRL
  upload's rule (2026-12-22): 'US-4562@US-CA' gives 'CA'; two located parks in
  different states give '', and so does a location that is not a US state or
  Canadian province. A park with no location says nothing and is ignored. *)
function SharedStateOfPOTAReferences(const aText: string): string;

(* The park or parks an imported ADIF record names, as a list in the form
  NormalizedPOTAReferenceList gives ('US-0663' or 'US-0663,US-1234@US-CA'), or
  '' when it
  names none. POTA_REF is a list in ADIF, and SIG_INFO holds one in practice
  (issue 399).

  POTA_REF wins when it is a valid list.  Failing that, a record written by
  a logger that only knows the generic SIG / SIG_INFO pair carries the park
  there, and it counts only when SIG says POTA -- a WWFF or SOTA reference
  in SIG_INFO is not a park.  The caller falls back to the state otherwise. *)
function ResolvePOTAParkFromADIF(const aPOTARef, aSIG, aSIGInfo: string): string;

(* THE DXCC ENTITY A REFERENCE'S TWO-LETTER PREFIX NAMES, 0 when the prefix is
  not one that names exactly one entity. This is the answer for a park the
  park list does not hold (issue 397, NY4I 2026-12-02: "we know the park from
  its prefix"); a park the list holds is answered by its own entityId column,
  which is better (US-0002 is Alaska, 6).

  POTA's prefixes are NOT cty.dat's and not always the call's: Canada is CA
  (VE is Venezuela, 148), Japan JP, Germany DE. The table holds the 26
  prefixes the table in the body lists, each verified two ways (the
  2026-12-02 pota_parks.csv, 95,189 rows, where it carries one entityId; and
  adifmt's DXCC number for it). It is NOT every unambiguous prefix: others
  (AE, BA, BG, CL, CN, CU, DO, EE, ... ) also name one entity and are simply
  not added yet. Any prefix not listed answers 0, as does one whose country
  spans several entities (GB, FR, ES, IT, NO, NZ, PT, RU, ...): no MY_DXCC is
  written for it, "if ambiguous, don't". 'US' answers 291 although 283 of
  its 13,408 parks are Alaska (6) or Hawaii (110); that is the rule NY4I
  stated, and a park in the list is never answered from here. *)
function POTAPrefixDXCC(const aReference: string): integer;

(* THE PREFIX OF THE PARKS IN A DXCC ENTITY: 'US' for 291, and for Alaska (6)
  and Hawaii (110); 'CA' for 1; 'GB' for Scotland (279). '' for an entity with
  no parks. Every entity in the park list of 2026-12, the prefix most of its
  parks carry. Not the inverse of POTAPrefixDXCC, which must be certain. *)
function POTAPrefixOfDXCC(aDXCC: integer): string;

(* A US state, DC or a Canadian province, as its two upper-case letters --
  what a POTA hunter sends when he is not in a park. CASE-SENSITIVE, as Tree's
  copy always was: a caller that wants 'pa' to count upper-cases it first. *)
function LooksLikeAState(state: string): boolean;

implementation

uses
   SysUtils;

const
   (* Tree's list, in Tree's order -- TX stood in it twice, which a list
     lookup makes harmless rather than wrong. *)
   STATES_AND_PROVINCES: array[0 .. 64] of string = (
      'CA', 'TX', 'NY', 'FL', 'TX', 'PA', 'MA', 'NJ',
      'WA', 'MD', 'DC',
      'AK', 'AL', 'AR',
      'AZ', 'CO', 'CT',
      'DE', 'GA', 'IA',
      'ID', 'IN', 'IL',
      'KS', 'KY', 'LA',
      'ME', 'MI', 'MN',
      'MO', 'MS', 'MT',
      'NC', 'ND', 'NE',
      'NH', 'NM', 'NV',
      'OH', 'OK', 'OR',
      'RI', 'SD', 'TN',
      'UT', 'VA', 'VT',
      'WI', 'WV', 'WY',
      'SC', 'HI',
      'NS', 'QC', 'ON', 'MB',
      'SK', 'AB', 'BC', 'NT',
      'NB', 'NL', 'YT', 'PE', 'NU');

(* RANGE COMPARISONS, NOT `in ['0'..'9']`: this unit's `string` is a
  UnicodeString, so its elements are WideChar, and a WideChar tested against
  an AnsiChar set is the silent size-mismatch this tree has paid for before.
  (LOGSTUFF's note, moved with the functions.) *)
function IsAsciiDigit(aCh: Char): boolean;
begin
   Result := (aCh >= '0') and (aCh <= '9');
end;

function IsAsciiLetter(aCh: Char): boolean;
begin
   Result := ((aCh >= 'A') and (aCh <= 'Z')) or
             ((aCh >= 'a') and (aCh <= 'z'));
end;

function IsValidPOTAPark(const park: string): boolean;
var
   i: integer;
begin
   Result := False;

   (* Length first, so the character tests below need no bounds checks: 7 is
     the four-digit form and 8 the five-digit one. *)
   if (Length(park) <> 7) and (Length(park) <> 8) then
      begin
      Exit;
      end;

   if not (IsAsciiLetter(park[1]) and IsAsciiLetter(park[2])) then
      begin
      Exit;
      end;

   if park[3] <> '-' then
      begin
      Exit;
      end;

   for i := 4 to Length(park) do
      begin
      if not IsAsciiDigit(park[i]) then
         begin
         Exit;
         end;
      end;

   Result := True;
end;

function IsAllDigits(const S: string): Boolean;
var
   I: Integer;
begin
   Result := S <> '';
   for I := 1 to Length(S) do
      begin
      if not IsAsciiDigit(S[I]) then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

function IsAllAlpha(const S: string): Boolean;
var
   I: Integer;
begin
   Result := S <> '';
   for I := 1 to Length(S) do
      begin
      if not IsAsciiLetter(S[I]) then
         begin
         Result := False;
         Exit;
         end;
      end;
end;

function NormalizePOTAPark(const AToken: string; const AMyPark: string): string;
var
   I, DashPos: Integer;
   LetterPart, NumberPart, Prefix: string;
   S: string;
begin
   Result := '';
   S := Trim(AToken);
   if S = '' then
      begin
      Exit;
      end;

   // Case 1: Already canonical -- 1-2 letters, hyphen, 1-5 digits.
   // e.g. 'US-1274' -> 'US-1274'  (just uppercase it)
   DashPos := Pos('-', S);
   if DashPos >= 2 then
      begin
      LetterPart := Copy(S, 1, DashPos - 1);
      NumberPart := Copy(S, DashPos + 1, MaxInt);
      if (Length(LetterPart) <= 2) and IsAllAlpha(LetterPart) and
         IsAllDigits(NumberPart) and (Length(NumberPart) >= 1) then
         begin
         Result := UpperCase(LetterPart) + '-' + NumberPart;
         Exit;
         end;
      end;

   // Case 2: Letters immediately followed by digits, no hyphen.
   // e.g. 'US1274' -> 'US-1274'
   I := 1;
   while (I <= Length(S)) and IsAsciiLetter(S[I]) do
      begin
      Inc(I);
      end;
   if (I > 1) and (I <= 3) then  // 1-2 leading letters
      begin
      LetterPart := UpperCase(Copy(S, 1, I - 1));
      NumberPart := Copy(S, I, MaxInt);
      if IsAllDigits(NumberPart) and (Length(NumberPart) >= 1) then
         begin
         Result := LetterPart + '-' + NumberPart;
         Exit;
         end;
      end;

   // Case 3: All digits, 4 or more characters.
   // Treated as a park number; prepend country prefix from MyPark.
   // e.g. '1274' with MyPark='US-0663' -> 'US-1274'
   // Tokens with 2-3 digits (e.g. '59', '599') are RST values -- ignored.
   if IsAllDigits(S) and (Length(S) >= 4) then
      begin
      DashPos := Pos('-', AMyPark + '-');
      Prefix := UpperCase(Copy(AMyPark, 1, DashPos - 1));
      if (Length(Prefix) < 1) or (Length(Prefix) > 2) or
         not IsAllAlpha(Prefix) then
         begin
         Exit;  // nothing to take the prefix from
         end;
      Result := Prefix + '-' + S;
      Exit;
      end;

   // Anything else ('59', '599', random words) -- not a park reference.
   // Return the token unchanged so callers (RST detection, etc.) still work.
   Result := S;
end;

function ResolvePOTAParkFromADIF(const aPOTARef, aSIG, aSIGInfo: string): string;
begin
   Result := NormalizedPOTAReferenceList(aPOTARef);
   if Result = '' then
      begin
      (* UpperCase, not LOGSTUFF's AnsiUpperCase: the same answer for any
        text that could equal 'POTA' -- no non-ASCII letter upper-cases to
        P, O, T or A -- without narrowing the tag through an AnsiString. *)
      if UpperCase(aSIG) = 'POTA' then
         begin
         Result := NormalizedPOTAReferenceList(aSIGInfo);
         end;
      end;
end;

(* THE ONE SPLITTER of both list forms. *)
function SplitList(const aText: string; aLocationsToo: boolean): TPOTAParkArray;
var
   rest: string;
   piece: string;
   comma: integer;
   good: boolean;
begin
   SetLength(Result, 0);
   rest := aText;
   repeat
      comma := Pos(',', rest);
      if comma > 0 then
         begin
         piece := Trim(Copy(rest, 1, comma - 1));
         rest := Copy(rest, comma + 1, MaxInt);
         end
      else
         begin
         piece := Trim(rest);
         rest := '';
         end;
      if aLocationsToo then
         begin
         good := IsPOTAReference(piece);
         end
      else
         begin
         good := IsValidPOTAPark(piece);
         end;
      if not good then
         begin
         SetLength(Result, 0);
         Exit;
         end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := piece;
   until comma = 0;
end;

function SplitPOTAParkList(const aText: string): TPOTAParkArray;
begin
   Result := SplitList(aText, False);
end;

function SplitPOTAReferenceList(const aText: string): TPOTAParkArray;
begin
   Result := SplitList(aText, True);
end;

function JoinedParks(const aParks: TPOTAParkArray): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aParks) do
      begin
      if i > 0 then
         begin
         Result := Result + ',';
         end;
      Result := Result + aParks[i];
      end;
end;

(* ISO 3166-2, as ADIF's POTARef takes it: two letters, a hyphen, and one to
  three letters or digits. *)
function IsPOTALocation(const aText: string): boolean;
var
   i: integer;
begin
   Result := (Length(aText) >= 4) and
             (Length(aText) <= 6);
   if not Result then
      begin
      Exit;
      end;
   Result := IsAsciiLetter(aText[1]) and
             IsAsciiLetter(aText[2]) and
             (aText[3] = '-');
   for i := 4 to Length(aText) do
      begin
      if not (IsAsciiLetter(aText[i]) or IsAsciiDigit(aText[i])) then
         begin
         Result := False;
         end;
      end;
end;

function SplitPOTAReference(const aText: string;
                            out aPark, aLocation: string): boolean;
var
   at: integer;
begin
   aLocation := '';
   at := Pos('@', aText);
   if at = 0 then
      begin
      aPark := aText;
      Result := IsValidPOTAPark(aPark);
      end
   else
      begin
      aPark := Copy(aText, 1, at - 1);
      aLocation := Copy(aText, at + 1, MaxInt);
      Result := IsValidPOTAPark(aPark) and
                IsPOTALocation(aLocation);
      end;
end;

function IsPOTAReference(const aText: string): boolean;
var
   park: string;
   location: string;
begin
   Result := SplitPOTAReference(aText, park, location);
end;

function POTAParkOfReference(const aText: string): string;
var
   location: string;
begin
   if not SplitPOTAReference(aText, Result, location) then
      begin
      Result := aText;
      end;
end;

function NormalizePOTAReference(const AToken: string; const AMyPark: string): string;
var
   token: string;
   at: integer;
begin
   token := Trim(AToken);
   at := Pos('@', token);
   if at = 0 then
      begin
      Result := NormalizePOTAPark(token, AMyPark);
      Exit;
      end;
   Result := NormalizePOTAPark(Copy(token, 1, at - 1), AMyPark) + '@' +
             UpperCase(Copy(token, at + 1, MaxInt));
   if not IsPOTAReference(Result) then
      begin
      Result := token;
      end;
end;

function NormalizedPOTAReferenceList(const aText: string): string;
begin
   Result := JoinedParks(SplitPOTAReferenceList(aText));
end;

function ParksWithoutLocation(const aText: string): string;
var
   references: TPOTAParkArray;
   i: integer;
begin
   references := SplitPOTAReferenceList(aText);
   if Length(references) = 0 then
      begin
      Result := aText;
      Exit;
      end;
   for i := 0 to High(references) do
      begin
      references[i] := POTAParkOfReference(references[i]);
      end;
   Result := JoinedParks(references);
end;

function StateOfPOTAReferences(const aText: string): string;
var
   references: TPOTAParkArray;
   park: string;
   location: string;
   i: integer;
begin
   Result := '';
   references := SplitPOTAReferenceList(aText);
   for i := 0 to High(references) do
      begin
      if SplitPOTAReference(references[i], park, location) and
         (location <> '') then
         begin
         Result := UpperCase(Copy(location, 4, MaxInt));
         if LooksLikeAState(Result) then
            begin
            Exit;
            end;
         Result := '';
         end;
      end;
end;

function SharedStateOfPOTAReferences(const aText: string): string;
var
   references: TPOTAParkArray;
   park: string;
   location: string;
   state: string;
   i: integer;
begin
   Result := '';
   references := SplitPOTAReferenceList(aText);
   for i := 0 to High(references) do
      begin
      if SplitPOTAReference(references[i], park, location) and
         (location <> '') then
         begin
         state := UpperCase(Copy(location, 4, MaxInt));
         if (not LooksLikeAState(state)) or
            ((Result <> '') and (Result <> state)) then
            begin
            Result := '';
            Exit;
            end;
         Result := state;
         end;
      end;
end;

function NormalizedPOTAParkList(const aText: string): string;
begin
   Result := JoinedParks(SplitPOTAParkList(aText));
end;

function POTAParksInComment(const aComment: string; aMayBeCut: boolean): TPOTAParkArray;
var
   i: integer;
   wordStart: integer;
   word: string;
   k: integer;
   seen: boolean;

   function InWord(const c: char): boolean;
   begin
      Result := IsAsciiLetter(c) or IsAsciiDigit(c) or (c = '-');
   end;

begin
   SetLength(Result, 0);
   i := 1;
   while i <= Length(aComment) do
      begin
      if not InWord(aComment[i]) then
         begin
         Inc(i);
         Continue;
         end;
      wordStart := i;
      while (i <= Length(aComment)) and InWord(aComment[i]) do
         begin
         Inc(i);
         end;
      word := UpperCase(Copy(aComment, wordStart, i - wordStart));
      (* i is past the word: beyond the text when the word reaches its end. *)
      if aMayBeCut and (i > Length(aComment)) then
         begin
         Continue;
         end;
      if not IsValidPOTAPark(word) then
         begin
         Continue;
         end;
      seen := False;
      for k := 0 to High(Result) do
         begin
         if Result[k] = word then
            begin
            seen := True;
            end;
         end;
      if not seen then
         begin
         SetLength(Result, Length(Result) + 1);
         Result[High(Result)] := word;
         end;
      end;
end;

function IsPOTAParkList(const aText: string): boolean;
begin
   Result := NormalizedPOTAParkList(aText) <> '';
end;

function POTAPrefixOfDXCC(aDXCC: integer): string;
begin
   Result := '';
   case aDXCC of
      203: Result := 'AD';
      391: Result := 'AE';
      3: Result := 'AF';
      94: Result := 'AG';
      12: Result := 'AI';
      7: Result := 'AL';
      14: Result := 'AM';
      401: Result := 'AO';
      13, 199, 238, 241: Result := 'AQ';
      100: Result := 'AR';
      9, 537: Result := 'AS';
      206: Result := 'AT';
      111, 147, 150, 153, 171, 303: Result := 'AU';
      91: Result := 'AW';
      167, 530: Result := 'AX';
      18: Result := 'AZ';
      501: Result := 'BA';
      62: Result := 'BB';
      305: Result := 'BD';
      209: Result := 'BE';
      480: Result := 'BF';
      212: Result := 'BG';
      304: Result := 'BH';
      404: Result := 'BI';
      416: Result := 'BJ';
      516: Result := 'BL';
      64: Result := 'BM';
      345: Result := 'BN';
      104: Result := 'BO';
      520, 524: Result := 'BQ';
      56, 108: Result := 'BR';
      60: Result := 'BS';
      306: Result := 'BT';
      24: Result := 'BV';
      402: Result := 'BW';
      27: Result := 'BY';
      66: Result := 'BZ';
      1, 211, 252: Result := 'CA';
      38: Result := 'CC';
      414: Result := 'CD';
      408: Result := 'CF';
      412: Result := 'CG';
      287: Result := 'CH';
      428: Result := 'CI';
      191, 234: Result := 'CK';
      47, 112, 125: Result := 'CL';
      406: Result := 'CM';
      318, 506: Result := 'CN';
      116, 216: Result := 'CO';
      37, 308: Result := 'CR';
      70: Result := 'CU';
      409: Result := 'CV';
      517: Result := 'CW';
      35: Result := 'CX';
      215, 283: Result := 'CY';
      503: Result := 'CZ';
      230: Result := 'DE';
      382: Result := 'DJ';
      221: Result := 'DK';
      95: Result := 'DM';
      72: Result := 'DO';
      400: Result := 'DZ';
      71, 120: Result := 'EC';
      52: Result := 'EE';
      478: Result := 'EG';
      302: Result := 'EH';
      51: Result := 'ER';
      21, 29, 32, 281: Result := 'ES';
      53: Result := 'ET';
      224: Result := 'FI';
      176: Result := 'FJ';
      141: Result := 'FK';
      173: Result := 'FM';
      222: Result := 'FO';
      36, 214, 227, 509: Result := 'FR';
      420: Result := 'GA';
      223, 265, 279, 294: Result := 'GB';
      77: Result := 'GD';
      75: Result := 'GE';
      63: Result := 'GF';
      106: Result := 'GG';
      424: Result := 'GH';
      233: Result := 'GI';
      237: Result := 'GL';
      422: Result := 'GM';
      107: Result := 'GN';
      79: Result := 'GP';
      49: Result := 'GQ';
      236, 534, 535, 536: Result := 'GR';
      235, 240: Result := 'GS';
      76: Result := 'GT';
      103: Result := 'GU';
      109: Result := 'GW';
      129: Result := 'GY';
      321: Result := 'HK';
      80: Result := 'HN';
      497: Result := 'HR';
      239: Result := 'HU';
      327: Result := 'ID';
      245: Result := 'IE';
      336: Result := 'IL';
      114: Result := 'IM';
      324, 531: Result := 'IN';
      333: Result := 'IQ';
      330: Result := 'IR';
      242: Result := 'IS';
      225, 248: Result := 'IT';
      122: Result := 'JE';
      82: Result := 'JM';
      342: Result := 'JO';
      192, 339: Result := 'JP';
      430: Result := 'KE';
      135: Result := 'KG';
      312: Result := 'KH';
      31, 525, 526, 527: Result := 'KI';
      411: Result := 'KM';
      249: Result := 'KN';
      137: Result := 'KR';
      348: Result := 'KW';
      69: Result := 'KY';
      130: Result := 'KZ';
      143: Result := 'LA';
      354: Result := 'LB';
      97: Result := 'LC';
      251: Result := 'LI';
      315: Result := 'LK';
      434: Result := 'LR';
      432: Result := 'LS';
      146: Result := 'LT';
      254: Result := 'LU';
      145: Result := 'LV';
      436: Result := 'LY';
      446: Result := 'MA';
      260: Result := 'MC';
      179: Result := 'MD';
      514: Result := 'ME';
      213: Result := 'MF';
      438: Result := 'MG';
      168: Result := 'MH';
      502: Result := 'MK';
      442: Result := 'ML';
      309: Result := 'MM';
      363: Result := 'MN';
      152: Result := 'MO';
      166: Result := 'MP';
      84: Result := 'MQ';
      444: Result := 'MR';
      96: Result := 'MS';
      257: Result := 'MT';
      4, 165, 207: Result := 'MU';
      159: Result := 'MV';
      440: Result := 'MW';
      50, 533: Result := 'MX';
      46, 299: Result := 'MY';
      181: Result := 'MZ';
      464: Result := 'NA';
      162, 512: Result := 'NC';
      187: Result := 'NE';
      189: Result := 'NF';
      450: Result := 'NG';
      86: Result := 'NI';
      263: Result := 'NL';
      118, 259, 266: Result := 'NO';
      369: Result := 'NP';
      157: Result := 'NR';
      188: Result := 'NU';
      16, 34, 133, 170: Result := 'NZ';
      370: Result := 'OM';
      88: Result := 'PA';
      136: Result := 'PE';
      175, 508: Result := 'PF';
      163: Result := 'PG';
      375: Result := 'PH';
      372: Result := 'PK';
      269: Result := 'PL';
      528: Result := 'PM';
      43, 202: Result := 'PR';
      149, 256, 272: Result := 'PT';
      22: Result := 'PW';
      132: Result := 'PY';
      376: Result := 'QA';
      453: Result := 'RE';
      275: Result := 'RO';
      296: Result := 'RS';
      15, 54, 126, 538: Result := 'RU';
      454: Result := 'RW';
      378: Result := 'SA';
      185, 507: Result := 'SB';
      379: Result := 'SC';
      466: Result := 'SD';
      284: Result := 'SE';
      381: Result := 'SG';
      205, 250, 274: Result := 'SH';
      499: Result := 'SI';
      504: Result := 'SK';
      458: Result := 'SL';
      278: Result := 'SM';
      456: Result := 'SN';
      232: Result := 'SO';
      140: Result := 'SR';
      521: Result := 'SS';
      219: Result := 'ST';
      74: Result := 'SV';
      518: Result := 'SX';
      384: Result := 'SY';
      468: Result := 'SZ';
      89: Result := 'TC';
      410: Result := 'TD';
      10, 41, 99, 124, 131: Result := 'TF';
      483: Result := 'TG';
      387: Result := 'TH';
      270: Result := 'TK';
      511: Result := 'TL';
      474: Result := 'TN';
      160: Result := 'TO';
      390: Result := 'TR';
      90: Result := 'TT';
      386: Result := 'TW';
      470: Result := 'TZ';
      288: Result := 'UA';
      286: Result := 'UG';
      20, 123, 174, 182, 197, 297: Result := 'UM';
      6, 110, 138, 291: Result := 'US';
      144: Result := 'UY';
      98: Result := 'VC';
      148: Result := 'VE';
      65: Result := 'VG';
      285: Result := 'VI';
      293: Result := 'VN';
      158: Result := 'VU';
      190: Result := 'WS';
      492: Result := 'YE';
      169: Result := 'YT';
      201, 462: Result := 'ZA';
      482: Result := 'ZM';
      452: Result := 'ZW';
   end;
end;

function POTAPrefixDXCC(const aReference: string): integer;
type
   TPrefixEntity = record
      Prefix: string;
      DXCC: integer;
   end;
const
   (* Sorted by prefix only for the reader. Each entity number was checked
     against adifmt v0.1.23's DXCC_Entity_Code enumeration (ADIF 3.1.8), and
     each prefix against the park list's entityId column (every row, or all
     but a handful: AU 11,384 of 11,400, BR 842 of 844, CA 6,600 of
     6,602, JP 1,247 of 1,249, MX 539 of 540, ZA 181 of 182). *)
   PREFIX_ENTITIES: array[0 .. 25] of TPrefixEntity = (
      (Prefix: 'AR'; DXCC: 100), (Prefix: 'AT'; DXCC: 206),
      (Prefix: 'AU'; DXCC: 150), (Prefix: 'BE'; DXCC: 209),
      (Prefix: 'BR'; DXCC: 108), (Prefix: 'CA'; DXCC: 1),
      (Prefix: 'CH'; DXCC: 287), (Prefix: 'CZ'; DXCC: 503),
      (Prefix: 'DE'; DXCC: 230), (Prefix: 'DK'; DXCC: 221),
      (Prefix: 'FI'; DXCC: 224), (Prefix: 'HR'; DXCC: 497),
      (Prefix: 'HU'; DXCC: 239), (Prefix: 'IE'; DXCC: 245),
      (Prefix: 'JP'; DXCC: 339), (Prefix: 'KR'; DXCC: 137),
      (Prefix: 'MX'; DXCC: 50),  (Prefix: 'NL'; DXCC: 263),
      (Prefix: 'PL'; DXCC: 269), (Prefix: 'RO'; DXCC: 275),
      (Prefix: 'SE'; DXCC: 284), (Prefix: 'SI'; DXCC: 499),
      (Prefix: 'SK'; DXCC: 504), (Prefix: 'TH'; DXCC: 387),
      (Prefix: 'US'; DXCC: 291), (Prefix: 'ZA'; DXCC: 462));
var
   i: integer;
   prefix: string;
begin
   Result := 0;
   if not IsValidPOTAPark(aReference) then
      begin
      Exit;
      end;

   prefix := UpperCase(Copy(aReference, 1, 2));
   for i := Low(PREFIX_ENTITIES) to High(PREFIX_ENTITIES) do
      begin
      if PREFIX_ENTITIES[i].Prefix = prefix then
         begin
         Result := PREFIX_ENTITIES[i].DXCC;
         Exit;
         end;
      end;
end;

function LooksLikeAState(state: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(STATES_AND_PROVINCES) to High(STATES_AND_PROVINCES) do
      begin
      if state = STATES_AND_PROVINCES[i] then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

end.
