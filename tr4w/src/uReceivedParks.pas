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

(* THE PARKS A CONTACT WAS MADE WITH -- issue 399 (NY4I, 2026-12-21: one log
  record per contact, however many parks the other station is in).

  WHERE THE LIST LIVES. ContestExchange.QTHString holds ten characters: one
  park, and it always holds the FIRST. ContestExchange.RcvdParks holds the
  whole list, 'US-0663,US-1234', and only when there are two or more; for one
  park, and in every other contest, it is empty. In the log it is the one
  column a received QTH always had, qso.rcvd_qth, which is TEXT with no limit:
  the list goes there as it stands. So no schema changed for it, and the
  multi-op network, which sends that column, needed no new protocol.

  NOTHING READS OR WRITES RcvdParks BUT THIS UNIT. Two fields that must agree
  are kept in agreement in one place: the readers below believe RcvdParks only
  when it starts with the park in QTHString, so a record whose QTHString was
  changed by itself (Edit QSO's QTH box, a parser that clears it) can never
  export a list that belonged to an earlier value.

  A LEAF: VC and the two POTA text units. No globals, no log, no session. *)
unit uReceivedParks;

{$I tr4w.inc}

interface

uses
   VC;

(* THE QTH THE CONTACT WAS LOGGED WITH, WHOLE: the park list when there is
  one, else QTHString as it is. This is what the log's column, the QTH column
  on screen and the UDP contact message show. BYTES, as QTHString holds them:
  another contest's QTH may hold a letter outside ASCII, and it must not pass
  through a code page on its way to the log. *)
function ReceivedQTHText(const aQso: ContestExchange): AnsiString;

(* THE PARKS WORKED: 'US-0663' or 'US-0663,US-1234', in ADIF's POTARefList
  form. '' when the QTH is not a park. *)
function ReceivedParkList(const aQso: ContestExchange): string;

(* STORE A LIST OF ONE OR MORE PARKS ('US-0663, us-1234'): upper case, each
  park once, in the order given. False, and aQso as it was, when aList is not
  a list of parks or is too long for the record; the caller says so to the
  operator. Never cut to fit. *)
function SetReceivedParks(var aQso: ContestExchange; const aList: string): boolean;

(* STORE A RECEIVED QTH READ BACK FROM THE LOG OR A SERVER: a list of parks as
  a list, anything else as QTHString, which has ten characters, as before. *)
procedure SetReceivedQTHText(var aQso: ContestExchange; const aText: AnsiString);

(* ADD THE PARKS OF ANOTHER ROW OF THE SAME CONTACT. A log made before issue
  399 has one row per park; the ADIF export makes one record of them. False,
  and aInto as it was, when either row's QTH is not a park or the two lists
  together are too long. *)
function AddReceivedParksOf(var aInto: ContestExchange;
                            const aFrom: ContestExchange): boolean;

(* WHAT AN OPERATOR TYPED IN A PARKS BOX, AS A LIST: commas, semicolons and
  spaces all separate, 'us1234' is US-1234, and '1234' takes aMyPark's prefix
  (uPOTAReference.NormalizePOTAPark). '' when any piece is not a park. *)
function TypedParksAsList(const aText: string; const aMyPark: string): string;

implementation

uses
   SysUtils,
   uPOTAReference,     (* SplitPOTAParkList, NormalizePOTAPark, IsValidPOTAPark *)
   uPOTAParkChoice;    (* SplitTypedParks *)

function HoldsParkList(const aQso: ContestExchange): boolean;
var
   first: string;
begin
   first := string(aQso.QTHString);
   Result := (first <> '') and
             (Pos(first + ',', string(aQso.RcvdParks)) = 1);
end;

function ReceivedQTHText(const aQso: ContestExchange): AnsiString;
begin
   if HoldsParkList(aQso) then
      begin
      Result := aQso.RcvdParks;
      end
   else
      begin
      Result := aQso.QTHString;
      end;
end;

function ReceivedParkList(const aQso: ContestExchange): string;
begin
   Result := NormalizedPOTAParkList(string(ReceivedQTHText(aQso)));
end;

function SetReceivedParks(var aQso: ContestExchange; const aList: string): boolean;
var
   parks: TPOTAParkArray;
   list: string;
   park: string;
   first: string;
   i: integer;
begin
   Result := False;
   parks := SplitPOTAParkList(aList);
   if Length(parks) = 0 then
      begin
      Exit;
      end;

   first := UpperCase(parks[0]);
   list := first;
   for i := 1 to High(parks) do
      begin
      park := UpperCase(parks[i]);
      (* The commas make it a whole-reference test: US-1234 is not in a list
        that holds US-12345. *)
      if Pos(',' + park + ',', ',' + list + ',') = 0 then
         begin
         list := list + ',' + park;
         end;
      end;

   if Length(list) > High(aQso.RcvdParks) then
      begin
      Exit;
      end;

   aQso.QTHString := ShortString(first);
   if list = first then
      begin
      aQso.RcvdParks := '';
      end
   else
      begin
      aQso.RcvdParks := ShortString(list);
      end;
   Result := True;
end;

procedure SetReceivedQTHText(var aQso: ContestExchange; const aText: AnsiString);
var
   parks: TPOTAParkArray;
begin
   if Pos(',', aText) > 0 then
      begin
      parks := SplitPOTAParkList(string(aText));
      if Length(parks) > 0 then
         begin
         if SetReceivedParks(aQso, string(aText)) then
            begin
            Exit;
            end;
         (* A list longer than any TR4W writes. The first park whole, never a
           reference cut in half. *)
         aQso.QTHString := ShortString(UpperCase(parks[0]));
         aQso.RcvdParks := '';
         Exit;
         end;
      end;
   aQso.QTHString := aText;
   aQso.RcvdParks := '';
end;

function AddReceivedParksOf(var aInto: ContestExchange;
                            const aFrom: ContestExchange): boolean;
var
   mine: string;
   more: string;
begin
   mine := ReceivedParkList(aInto);
   more := ReceivedParkList(aFrom);
   Result := (mine <> '') and
             (more <> '') and
             SetReceivedParks(aInto, mine + ',' + more);
end;

function TypedParksAsList(const aText: string; const aMyPark: string): string;
var
   pieces: TPOTAParkArray;
   park: string;
   i: integer;
begin
   Result := '';
   pieces := SplitTypedParks(aText);
   for i := 0 to High(pieces) do
      begin
      park := NormalizePOTAPark(pieces[i], aMyPark);
      if not IsValidPOTAPark(park) then
         begin
         Result := '';
         Exit;
         end;
      if i > 0 then
         begin
         Result := Result + ',';
         end;
      Result := Result + UpperCase(park);
      end;
end;

end.
