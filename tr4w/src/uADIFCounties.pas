(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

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

(* THE ADIF Secondary_Administrative_Subdivision (CNTY) ENUMERATION, issue
  342. The rows are generated (uADIFCountyTable.inc, from adifmt; see
  tools/adif-counties/README.md).

  ADIF LISTS ALASKA'S ONLY (DXCC 6). For the United States (291) and Hawaii
  (110) the specification gives a count and points to FIPS 6-4, and adifmt
  holds none; other entities with such a subdivision have none here either.
  So "is this CNTY valid" has THREE answers, and acvNotListed is not a yes.

  FOR THE UNITED STATES AND HAWAII THE SPELLING IS FIPS 6-4's (NY4I: "The
  FIPS list is what we put in the ADIF file"): uUSCountyTable.inc. That list
  is from 1990 and is no judge of validity -- a name it does not hold is
  written as it came. *)
(*

  The table is constant data searched in place: nothing is built at start-up
  or on first use. *)
unit uADIFCounties;

{$I tr4w.inc}

interface

type
   TADIFCountyRow = record
      DXCC: Word;
      Deleted: boolean;
      (* The CNTY value as ADIF spells it, 'AK,Nome'. *)
      Code: string;
   end;

   TADIFCountyVerdict = (acvValid,       (* in the entity's list, deleted rows included *)
                         acvInvalid,     (* the entity has a list, and this is not in it *)
                         acvNotListed);  (* ADIF gives no list for the entity *)

   (* A county as FIPS 6-4 names it: 'IL', 'De Witt'. *)
   TUSCountyRow = record
      State: string;
      Name: string;
   end;

{$I uADIFCountyTable.inc}
{$I uUSCountyTable.inc}

(* Does the table hold a list for this DXCC entity? *)
function ADIFCountiesAreListed(aDXCC: integer): boolean;

(* aCnty is the whole CNTY value ('AK,Nome'); letter case is ignored, nothing
  else is. *)
function ADIFCountyVerdict(aDXCC: integer; const aCnty: string): TADIFCountyVerdict;

(* ADIF's spelling of a listed value; False, and '', where it is not listed. *)
function ADIFCountySpelling(aDXCC: integer; const aCnty: string;
                            out aSpelled: string): boolean;

(* The FIPS 6-4 name of a county of a state ('IL') of the United States or
  Hawaii. Only the letters are compared, so 'St.Louis City' finds 'St. Louis
  (city)'. False, and '', for a name the list does not hold. *)
function USCountyFIPSName(const aState, aName: string; out aFIPSName: string): boolean;

implementation

uses
   SysUtils;

(* The index of the first row of aDXCC at or after the upper cased code
  aUpperCode, in the generator's order; one past the last when there is none. *)
function FirstRowAtOrAfter(aDXCC: integer; const aUpperCode: string): integer;
var
   low_, high_, middle: integer;
begin
   low_ := 0;
   high_ := Length(ADIF_COUNTY_ROWS);
   while low_ < high_ do
      begin
      middle := (low_ + high_) div 2;
      (* The operators compare code units, which is the generator's order;
        CompareStr here would convert both to AnsiString. *)
      if (ADIF_COUNTY_ROWS[middle].DXCC < aDXCC)                 or
         ((ADIF_COUNTY_ROWS[middle].DXCC = aDXCC)                and
          (UpperCase(ADIF_COUNTY_ROWS[middle].Code) < aUpperCode)) then
         begin
         low_ := middle + 1;
         end
      else
         begin
         high_ := middle;
         end;
      end;
   Result := low_;
end;

function ADIFCountiesAreListed(aDXCC: integer): boolean;
var
   index: integer;
begin
   index := FirstRowAtOrAfter(aDXCC, '');
   Result := (index <= High(ADIF_COUNTY_ROWS)) and
             (ADIF_COUNTY_ROWS[index].DXCC = aDXCC);
end;

function ADIFCountySpelling(aDXCC: integer; const aCnty: string;
                            out aSpelled: string): boolean;
var
   wanted: string;
   index: integer;
begin
   aSpelled := '';
   wanted := UpperCase(aCnty);
   index := FirstRowAtOrAfter(aDXCC, wanted);
   Result := (index <= High(ADIF_COUNTY_ROWS))          and
             (ADIF_COUNTY_ROWS[index].DXCC = aDXCC)     and
             (UpperCase(ADIF_COUNTY_ROWS[index].Code) = wanted);
   if Result then
      begin
      aSpelled := ADIF_COUNTY_ROWS[index].Code;
      end;
end;

(* The letters of a name, upper cased -- the generator's order; '&' is 'and'. *)
function LettersOf(const aName: string): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(aName) do
      begin
      if CharInSet(aName[i], ['A'..'Z', 'a'..'z']) then
         begin
         Result := Result + UpCase(aName[i]);
         end
      else if aName[i] = '&' then
         begin
         Result := Result + 'AND';
         end;
      end;
end;

function FindUSCounty(const aState, aLetters: string; out aFIPSName: string): boolean;
var
   low_, high_, middle: integer;
begin
   low_ := 0;
   high_ := Length(US_COUNTY_ROWS);
   while low_ < high_ do
      begin
      middle := (low_ + high_) div 2;
      if (US_COUNTY_ROWS[middle].State < aState)                 or
         ((US_COUNTY_ROWS[middle].State = aState)                and
          (LettersOf(US_COUNTY_ROWS[middle].Name) < aLetters))   then
         begin
         low_ := middle + 1;
         end
      else
         begin
         high_ := middle;
         end;
      end;
   Result := (low_ <= High(US_COUNTY_ROWS))           and
             (US_COUNTY_ROWS[low_].State = aState)    and
             (LettersOf(US_COUNTY_ROWS[low_].Name) = aLetters);
   aFIPSName := '';
   if Result then
      begin
      aFIPSName := US_COUNTY_ROWS[low_].Name;
      end;
end;

function USCountyFIPSName(const aState, aName: string; out aFIPSName: string): boolean;
var
   state, letters, short: string;
begin
   aFIPSName := '';
   Result := False;
   state := UpperCase(Trim(aState));
   letters := LettersOf(aName);
   if letters = '' then
      begin
      Exit;
      end;
   if Copy(letters, 1, 6) = 'SAINTE' then
      begin
      letters := 'STE' + Copy(letters, 7, MaxInt);
      end
   else if Copy(letters, 1, 5) = 'SAINT' then
      begin
      letters := 'ST' + Copy(letters, 6, MaxInt);
      end;
   (* The name itself FIRST: Fairfax is the county, and 'Fairfax City' the
     city. A city with no county of its name (Bristol, Virginia) is found
     without the word; 'St. Louis County' is the list's 'St. Louis'. *)
   short := letters;
   if (Length(letters) > 6) and
      ((Copy(letters, Length(letters) - 5, 6) = 'COUNTY') or
       (Copy(letters, Length(letters) - 5, 6) = 'PARISH')) then
      begin
      short := Copy(letters, 1, Length(letters) - 6);
      end;
   Result := FindUSCounty(state, letters, aFIPSName)          or
             FindUSCounty(state, short, aFIPSName)            or
             FindUSCounty(state, letters + 'CITY', aFIPSName);
end;

function ADIFCountyVerdict(aDXCC: integer; const aCnty: string): TADIFCountyVerdict;
var
   spelled: string;
begin
   if not ADIFCountiesAreListed(aDXCC) then
      begin
      Result := acvNotListed;
      end
   else if ADIFCountySpelling(aDXCC, aCnty, spelled) then
      begin
      Result := acvValid;
      end
   else
      begin
      Result := acvInvalid;
      end;
end;

end.
