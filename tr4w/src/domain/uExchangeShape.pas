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

(* THE SHAPE OF A CONTEST'S RECEIVED EXCHANGE, AS WORDS -- issue 460 (NY4I's
  option B, 2026-12-13).

  WHY. The Digital window shows received fldigi text as words and wants to
  highlight the run of words that is the contest's received exchange
  (Winter Field Day: "W4TA de W4AFC UR 2I GA 2I GA W4AFC" -- "2I GA" is class
  and section), and on a click take the run into the exchange field. A dry
  run of ProcessExchange was rejected: it beeps, it logs, it writes globals,
  and it accepts junk such as "5NN GA". So the CONTEST DECLARES the shape --
  TContestBase.DescribeReceivedExchangeShape fills one of these -- and this
  unit matches words against it with NO side effect.

  PURE: no globals, no logging, no TRDOS unit. The one thing it cannot know by
  itself -- whether the session's domestic table knows a QTH -- is a callback
  (TExchangeQTHTest), the same signature as uContestBase.TDomesticQTHTest, so
  the caller hands in LOGDUPE.DomesticTableKnowsQTH (the engine's own answer,
  aliases included: arrlsect.dom takes GE for GA, VE7 for BC) or a stub.

  WHAT IS BUILT is only what the two Field Days need: a count-and-letter class
  word and a domestic-QTH word with literal alternatives (DX; Winter Field
  Day's MX too). A name or "free word" kind would match anything and
  highlight junk, so none exists until a contest needs one with a real test.

  A SHAPE IS ORDERED AND EVERY WORD IS REQUIRED. The engine is looser on
  purpose (a domestic call may send "GA 2I", flipped; a DX call may send the
  class alone); highlighting asks only for the plain, complete form. *)
unit uExchangeShape;

{$I tr4w.inc}

interface

uses
   Classes, Contnrs;

type
   (* Same signature as uContestBase.TDomesticQTHTest, so either can be passed.
      nil means "no table": a QTH word then matches only its literals. *)
   TExchangeQTHTest = function(const aQTH: string): boolean;

   TExchangeWordKind =
      (ewkCountAndLetterClass,   (* 1-99 then ONE of the stated letters: 2I, 12A *)
       ewkDomesticQTH);          (* the domestic table knows it, or a literal *)

   (* ONE POSITION OF THE SHAPE. Owned by its TExchangeShape. *)
   TExchangeShapeWord = class
   private
      FKind:     TExchangeWordKind;
      FLetters:  string;
      (* A plain array, not a TStringList: FPC 3.2.2's TStringList holds
         AnsiString, and every Add/IndexOf would be a narrowing conversion. *)
      FLiterals: array of string;
   public
      constructor Create(aKind: TExchangeWordKind; const aLetters: string);
      procedure AddLiteral(const aLiteral: string);
      function IsLiteral(const aWord: string): boolean;
      function Matches(const aWord: string; aKnowsQTH: TExchangeQTHTest): boolean;
      property Kind: TExchangeWordKind read FKind;
      (* ewkCountAndLetterClass: the letters a class may end in. *)
      property Letters: string read FLetters;
   end;

   (* AN ORDERED LIST OF WORD POSITIONS. Empty means "no shape declared": it
      matches nothing, so a contest that states none never highlights. *)
   TExchangeShape = class
   private
      FWords: TObjectList;
      function GetWord(aIndex: integer): TExchangeShapeWord;
   public
      constructor Create;
      destructor Destroy; override;

      procedure Clear;
      procedure AddCountAndLetterClass(const aLetters: string);
      procedure AddDomesticQTH(const aAlsoAccepted: array of string);

      function WordCount: integer;
      function IsEmpty: boolean;
      property Words[aIndex: integer]: TExchangeShapeWord read GetWord;

      (* How many of the leading words, up to the shape's length, are each
         valid at their position. Stops at the first that is not. *)
      function LeadingWordsThatFit(const aWords: array of AnsiString;
                                   aKnowsQTH: TExchangeQTHTest): integer;

      (* THE MATCHER. The number of leading words that form one whole
         exchange -- WordCount -- or 0 when they do not. Words past the
         exchange are ignored ("2I GA 2I GA W4AFC" gives 2). *)
      function MatchingRunLength(const aWords: array of AnsiString;
                                 aKnowsQTH: TExchangeQTHTest): integer;

      (* COULD THESE WORDS BE THE START OF AN EXCHANGE STILL ARRIVING? True
         when at least one word is given, fewer than the shape holds, and
         every one is valid at its position ("2I" alone). Whole words only:
         the tokenizer classifies a word at its terminator. A complete run
         is MatchingRunLength's, not this. *)
      function CouldStartRun(const aWords: array of AnsiString;
                             aKnowsQTH: TExchangeQTHTest): boolean;
   end;

implementation

uses
   SysUtils,
   uStationFieldCheck;   (* CheckCountAndLetterClass -- the Field Days' own class rule *)

(* ---------------------------------------------------------------------- *)
(* TExchangeShapeWord                                                       *)
(* ---------------------------------------------------------------------- *)

constructor TExchangeShapeWord.Create(aKind: TExchangeWordKind; const aLetters: string);
begin
   inherited Create;
   FKind := aKind;
   FLetters := UpperCase(aLetters);
   SetLength(FLiterals, 0);
end;

(* ewkDomesticQTH: a word taken whatever the table says, stored upper case. *)
procedure TExchangeShapeWord.AddLiteral(const aLiteral: string);
begin
   SetLength(FLiterals, Length(FLiterals) + 1);
   FLiterals[High(FLiterals)] := UpperCase(aLiteral);
end;

(* aWord is upper case already. *)
function TExchangeShapeWord.IsLiteral(const aWord: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(FLiterals) do
      begin
      if FLiterals[i] = aWord then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* aWord is upper case already (the shape folds it once). *)
function TExchangeShapeWord.Matches(const aWord: string; aKnowsQTH: TExchangeQTHTest): boolean;
begin
   Result := False;
   if aWord = '' then
      begin
      Exit;
      end;

   case FKind of
      ewkCountAndLetterClass:
         begin
         Result := CheckCountAndLetterClass(aWord, FLetters) = calcValid;
         end;
      ewkDomesticQTH:
         begin
         if IsLiteral(aWord) then
            begin
            Result := True;
            end
         else
            begin
            if Assigned(aKnowsQTH) then
               begin
               Result := aKnowsQTH(aWord);
               end;
            end;
         end;
   end;
end;

(* ---------------------------------------------------------------------- *)
(* TExchangeShape                                                           *)
(* ---------------------------------------------------------------------- *)

constructor TExchangeShape.Create;
begin
   inherited Create;
   FWords := TObjectList.Create(True);
end;

destructor TExchangeShape.Destroy;
begin
   FWords.Free;
   inherited Destroy;
end;

procedure TExchangeShape.Clear;
begin
   FWords.Clear;
end;

function TExchangeShape.GetWord(aIndex: integer): TExchangeShapeWord;
begin
   Result := TExchangeShapeWord(FWords[aIndex]);
end;

procedure TExchangeShape.AddCountAndLetterClass(const aLetters: string);
begin
   FWords.Add(TExchangeShapeWord.Create(ewkCountAndLetterClass, aLetters));
end;

procedure TExchangeShape.AddDomesticQTH(const aAlsoAccepted: array of string);
var
   w: TExchangeShapeWord;
   i: integer;
begin
   w := TExchangeShapeWord.Create(ewkDomesticQTH, '');
   for i := Low(aAlsoAccepted) to High(aAlsoAccepted) do
      begin
      w.AddLiteral(aAlsoAccepted[i]);
      end;
   FWords.Add(w);
end;

function TExchangeShape.WordCount: integer;
begin
   Result := FWords.Count;
end;

function TExchangeShape.IsEmpty: boolean;
begin
   Result := FWords.Count = 0;
end;

function TExchangeShape.LeadingWordsThatFit(const aWords: array of AnsiString;
                                            aKnowsQTH: TExchangeQTHTest): integer;
var
   i:    integer;
   word: string;
begin
   Result := 0;
   for i := 0 to High(aWords) do
      begin
      if i >= FWords.Count then
         begin
         Exit;
         end;
      (* The widening to string is explicit (a tokenizer word is ASCII in
         practice), then the fold. *)
      word := UpperCase(string(aWords[i]));
      if not GetWord(i).Matches(word, aKnowsQTH) then
         begin
         Exit;
         end;
      Result := i + 1;
      end;
end;

function TExchangeShape.MatchingRunLength(const aWords: array of AnsiString;
                                          aKnowsQTH: TExchangeQTHTest): integer;
begin
   Result := 0;
   if FWords.Count = 0 then
      begin
      Exit;
      end;
   if LeadingWordsThatFit(aWords, aKnowsQTH) = FWords.Count then
      begin
      Result := FWords.Count;
      end;
end;

function TExchangeShape.CouldStartRun(const aWords: array of AnsiString;
                                      aKnowsQTH: TExchangeQTHTest): boolean;
var
   given: integer;
begin
   given := Length(aWords);
   Result := (given > 0) and
             (given < FWords.Count) and
             (LeadingWordsThatFit(aWords, aKnowsQTH) = given);
end;

end.
