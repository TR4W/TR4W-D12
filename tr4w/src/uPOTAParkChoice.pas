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

(* THE PARKS AN ACTIVATOR IS IN, BEING CHOSEN -- issue 398, 2026-12-20.

  The rules behind the park list control (uParkListFrame): what a typed or
  pasted text means, adding, removing, the same park twice, and the comma
  separated value MY PARK holds. No LCL, no park list and no globals, so every
  rule is unit tested (uTestPOTAParkChoice). Whether a park is in POTA's
  downloaded list is uPOTAParks' to answer; the control asks it. *)
unit uPOTAParkChoice;

{$I tr4w.inc}

interface

uses
   uPOTAReference;   (* TPOTAParkArray, NormalizePOTAPark, IsValidPOTAPark *)

type
   (* WHAT ONE ADD DID WITH EACH PIECE OF THE TEXT, in the order typed. *)
   TParkAddReport = class
   public
      Added: TPOTAParkArray;        (* now in the list, as 'US-1234' *)
      AlreadyThere: TPOTAParkArray; (* left out: it is in the list *)
      Refused: TPOTAParkArray;      (* left out: not a reference, as typed *)
   end;

   TPOTAParkChoice = class
   private
      FParks: TPOTAParkArray;
      function GetCount: integer;
      function GetPark(aIndex: integer): string;
   public
      procedure Clear;
      (* EVERY REFERENCE IN aText. 'us1234' is taken as US-1234, and '1234'
        takes the prefix of the first park already chosen, as the exchange
        field takes it from MY PARK (NormalizePOTAPark). *)
      procedure AddTyped(const aText: string; aReport: TParkAddReport);
      procedure Delete(aIndex: integer);
      function Contains(const aPark: string): boolean;
      (* MY PARK'S VALUE: 'US-1234,US-5678'; '' with no park chosen. *)
      function CommaList: string;
      function Parks: TPOTAParkArray;
      property Count: integer read GetCount;
      property Park[aIndex: integer]: string read GetPark; default;
   end;

(* THE PIECES OF A TYPED TEXT, separated by commas, semicolons and any white
  space, in any number. Empty pieces are dropped. *)
function SplitTypedParks(const aText: string): TPOTAParkArray;

(* THE PARK AT THE CARET of a typed exchange -- issue 515: 'US-4345' in
  'FL 1880 4345' with the caret in or at an end of 4345, or after it with
  nothing typed since. '' when that word is no park. aCaret counts the
  characters before it; a bare number takes aMyPark's prefix.

  aComplete: no digit can follow -- the caret has left the word, or it has the
  five digits a reference may have. 'US-1234' may still become 'US-12345', so
  "not in the list" is not said of it yet. *)
function TypedParkAt(const aText: string; aCaret: integer; const aMyPark: string;
                     out aComplete: boolean): string;

type
   (* The words of a typed text, and where each starts, from 1. *)
   TTypedWord = record
      Text: string;
      Start: integer;
   end;
   TTypedWords = array of TTypedWord;

function TypedWords(const aText: string): TTypedWords;

(* IS THE TEXT PARK REFERENCES, OR PART OF A PARK'S NAME? The one box takes
  both. References when any piece is a whole one ('US-1234 rubbish'), or when
  every piece holds a digit ('US-12', '1234'), so a slip in a reference is
  refused as one and not searched for as a name. 'Fort 1812' is a name. *)
function IsParkReferenceText(const aText: string): boolean;

(* 'US-1234, US-5678' -- for a message. *)
function ParksForDisplay(const aParks: TPOTAParkArray): string;

(* ONE PARK AS A LINE: 'US-0014  Cumberland Gap (US-KY, US-TN, US-VA)'. The
  reference alone when the park list does not know it. *)
function ParkLine(const aReference, aName, aLocations: string): string;

implementation

uses
   SysUtils;

procedure AppendPark(var aParks: TPOTAParkArray; const aPark: string);
begin
   SetLength(aParks, Length(aParks) + 1);
   aParks[High(aParks)] := aPark;
end;

function HoldsADigit(const aText: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 1 to Length(aText) do
      begin
      if (aText[i] >= '0') and (aText[i] <= '9') then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function TypedWords(const aText: string): TTypedWords;
var
   i: integer;
   inWord: boolean;
begin
   Result := nil;
   inWord := False;
   for i := 1 to Length(aText) do
      begin
      (* #160: the no-break space a web page's text carries. *)
      if (aText[i] <= ' ')   or
         (aText[i] = ',')    or
         (aText[i] = ';')    or
         (Ord(aText[i]) = 160) then
         begin
         inWord := False;
         end
      else
         begin
         if not inWord then
            begin
            SetLength(Result, Length(Result) + 1);
            Result[High(Result)].Start := i;
            inWord := True;
            end;
         Result[High(Result)].Text := Result[High(Result)].Text + aText[i];
         end;
      end;
end;

function SplitTypedParks(const aText: string): TPOTAParkArray;
var
   words: TTypedWords;
   i: integer;
begin
   Result := nil;
   words := TypedWords(aText);
   for i := 0 to High(words) do
      begin
      AppendPark(Result, words[i].Text);
      end;
end;

function TypedParkAt(const aText: string; aCaret: integer; const aMyPark: string;
                     out aComplete: boolean): string;
var
   words: TTypedWords;
   i, at: integer;
begin
   Result := '';
   aComplete := False;
   words := TypedWords(aText);
   (* The last word that starts before the caret; at the very start, the first. *)
   at := -1;
   for i := 0 to High(words) do
      begin
      if (i = 0) or (words[i].Start <= aCaret) then
         begin
         at := i;
         end;
      end;
   if at < 0 then
      begin
      Exit;
      end;
   Result := NormalizePOTAReference(words[at].Text, aMyPark);
   if not IsPOTAReference(Result) then
      begin
      Result := '';
      Exit;
      end;
   aComplete := (aCaret >= words[at].Start + Length(words[at].Text)) or
                (Pos('@', Result) > 0) or
                (Length(Result) = Length('US-12345'));
   Result := POTAParkOfReference(Result);
end;

function IsParkReferenceText(const aText: string): boolean;
var
   pieces: TPOTAParkArray;
   i: integer;
   allHoldADigit: boolean;
begin
   Result := False;
   pieces := SplitTypedParks(aText);
   if Length(pieces) = 0 then
      begin
      Exit;
      end;

   allHoldADigit := True;
   for i := 0 to High(pieces) do
      begin
      if IsValidPOTAPark(NormalizePOTAPark(pieces[i], '')) then
         begin
         Result := True;
         Exit;
         end;
      if not HoldsADigit(pieces[i]) then
         begin
         allHoldADigit := False;
         end;
      end;
   Result := allHoldADigit;
end;

function ParksForDisplay(const aParks: TPOTAParkArray): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aParks) do
      begin
      if i > 0 then
         begin
         Result := Result + ', ';
         end;
      Result := Result + aParks[i];
      end;
end;

function ParkLine(const aReference, aName, aLocations: string): string;
begin
   Result := aReference;
   if aName <> '' then
      begin
      Result := Result + '  ' + aName;
      end;
   if aLocations <> '' then
      begin
      Result := Result + ' (' +
                UnicodeStringReplace(aLocations, ',', ', ', [rfReplaceAll]) + ')';
      end;
end;

(* TPOTAParkChoice *)

function TPOTAParkChoice.GetCount: integer;
begin
   Result := Length(FParks);
end;

function TPOTAParkChoice.GetPark(aIndex: integer): string;
begin
   Result := FParks[aIndex];
end;

function TPOTAParkChoice.Parks: TPOTAParkArray;
begin
   (* A copy: a dynamic array is shared by reference. *)
   Result := Copy(FParks);
end;

procedure TPOTAParkChoice.Clear;
begin
   SetLength(FParks, 0);
end;

function TPOTAParkChoice.Contains(const aPark: string): boolean;
var
   wanted: string;
   i: integer;
begin
   Result := False;
   (* The list holds upper case only (AddTyped). *)
   wanted := UpperCase(aPark);
   for i := 0 to High(FParks) do
      begin
      if FParks[i] = wanted then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TPOTAParkChoice.AddTyped(const aText: string; aReport: TParkAddReport);
var
   pieces: TPOTAParkArray;
   reference: string;
   prefixFrom: string;
   i: integer;
begin
   pieces := SplitTypedParks(aText);
   for i := 0 to High(pieces) do
      begin
      prefixFrom := '';
      if Count > 0 then
         begin
         prefixFrom := FParks[0];
         end;
      reference := UpperCase(NormalizePOTAPark(pieces[i], prefixFrom));
      if not IsValidPOTAPark(reference) then
         begin
         AppendPark(aReport.Refused, pieces[i]);
         end
      else if Contains(reference) then
         begin
         AppendPark(aReport.AlreadyThere, reference);
         end
      else
         begin
         AppendPark(FParks, reference);
         AppendPark(aReport.Added, reference);
         end;
      end;
end;

procedure TPOTAParkChoice.Delete(aIndex: integer);
var
   i: integer;
begin
   if (aIndex < 0) or (aIndex > High(FParks)) then
      begin
      Exit;
      end;
   for i := aIndex to High(FParks) - 1 do
      begin
      FParks[i] := FParks[i + 1];
      end;
   SetLength(FParks, Length(FParks) - 1);
end;

function TPOTAParkChoice.CommaList: string;
begin
   (* The one list form, so what is queued is what the export reads. *)
   Result := NormalizedPOTAParkList(ParksForDisplay(FParks));
end;

end.
