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

(* WHICH ENTRIES OF A LIST A TYPED TEXT KEEPS -- issue 519. The rule of the
  searchable drop-down (uSearchBox): the text anywhere in the entry, case,
  spaces and dashes ignored, so 'ts890' and '890' both find 'Kenwood TS-890S'.

  A LEAF, no widget set, so the rule is unit tested without a window. *)
unit uSearchMatch;

{$I tr4w.inc}

interface

uses
   Classes;

type
   (* Indexes into the list that was searched, in its order. *)
   TSearchRows = array of integer;

(* What is compared: upper case, without spaces and dashes. *)
function SearchKey(const aText: string): string;

(* The entries (UTF-8, as the LCL holds them) that contain aTyped. All of them
  for a text with nothing to compare. *)
function MatchingRows(const aEntries: TStrings; const aTyped: string): TSearchRows;

implementation

uses
   SysUtils;

function SearchKey(const aText: string): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(aText) do
      begin
      if (aText[i] <> ' ') and (aText[i] <> '-') then
         begin
         Result := Result + aText[i];
         end;
      end;
   Result := UnicodeUpperCase(Result);
end;

function MatchingRows(const aEntries: TStrings; const aTyped: string): TSearchRows;
var
   key: string;
   i, n: integer;
begin
   key := SearchKey(aTyped);
   n := 0;
   SetLength(Result, aEntries.Count);
   for i := 0 to aEntries.Count - 1 do
      begin
      if (key = '') or (Pos(key, SearchKey(UTF8Decode(aEntries[i]))) > 0) then
         begin
         Result[n] := i;
         Inc(n);
         end;
      end;
   SetLength(Result, n);
end;

end.
