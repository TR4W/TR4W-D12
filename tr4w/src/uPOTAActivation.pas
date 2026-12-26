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

(* WHICH STATE AN ACTIVATION IS IN -- issue 400 (NY4I, 2026-12-21: "we can only
  be in one state at a time so ... when a park is in multiple states (as looked
  up in the csv file), you ask MY_STATE").

  The Pacific Crest Trail, US-4562, is in California, Oregon and Washington. An
  activator there is in one of them, and the ADIF must say which: MY_STATE CA,
  and MY_POTA_REF US-4562@US-CA. Both come from ONE answer, given here, so they
  cannot disagree.

  THE STATES THE PARKS SHARE ARE THE ONLY POSSIBLE ONES. Several parks at once
  are one place, so the answer lies in every park's list: US-4562 with a park
  that is only in California is California, and there is nothing to ask.

  A PARK THE LIST DOES NOT HOLD IS NOT ANSWERED FOR (Codex's review of issue
  400, 2026-12-21). With one beside a California park the operator gives the
  state: the reference may be mistyped, or new, and nothing here knows where it
  is. Nothing is filled in, and without a statement nothing is exported.

  IT READS THE PARK LIST AS IT IS LOADED and loads nothing: the New Contest
  dialog asks while the operator is typing. The export loads the list first
  (uPOTAParks.EnsurePOTAParksLoaded). *)
unit uPOTAActivation;

{$I tr4w.inc}

interface

uses
   uPOTAReference;     (* TPOTAParkArray *)

type
   (* WHAT TO ASK THE OPERATOR ABOUT THE STATE.
        psqNone     nothing: no park yet, or a country with no states here
        psqKnown    the parks share exactly one state
        psqChoose   they share several: the operator chooses one
        psqType     the list cannot say: the operator types it *)
   TParkStateQuestion = (psqNone, psqKnown, psqChoose, psqType);

(* THE QUESTION FOR THE PARKS OF aParks ('US-4562,US-1234'). aStates are the
  states to offer: one for psqKnown, two or more for psqChoose, else none.
  US states and Canadian provinces only.

  aNoSharedState: the list has the parks and no state is in all of them. It is
  psqType and not a refusal, because the list may be out of date. *)
function ParkStateQuestion(const aParks: string;
                           out aStates: TPOTAParkArray;
                           out aNoSharedState: boolean): TParkStateQuestion;

(* THE STATE THE ACTIVATION WAS IN, '' when it cannot be told. aStated is what
  the operator said for this log, '' when nobody was asked (a log made before
  issue 400).

  The state the parks share wins over aStated: it is a fact about the parks. A
  stated one is believed when it is among several, or when the list does not
  hold every park. NOT LIMITED TO THE US AND CANADA: 'ENG' comes back for an English
  park, and the caller asks ADIF whether that is a subdivision. *)
function ActivationState(const aParks, aStated: string): string;

(* THE PARKS AS MY_POTA_REF: 'US-4562@US-CA,US-1234'. The location is written
  only for a park the list has in more than one place, and only when aState is
  one of them; any other park is plain. *)
function ParksWithLocation(const aParks, aState: string): string;

(* A CHOSEN PARK THAT IS NOT IN THE STATE YOU SAY YOU ARE IN -- issue 502,
  NY4I 2026-12-21: BLOCK. '' when every park the list can judge is in
  aState; otherwise the sentence that says which park is not, and where it
  is: "US-1880 Honeymoon Island State Park is in FL, not GA. ...". The first
  such park in aParks' order is named.

  JUDGED: a park the list gives a US state or a Canadian province. NOT
  JUDGED, so never a refusal: a park the list does not hold, or holds with no
  location (the list may be out of date, as ParkStateQuestion says), a park
  outside the US and Canada, and an aState that is not a state code
  (LooksLikeAState) -- MY STATE may be a county or another QTH, and New
  Contest's state row refuses a non-state itself.

  Asked of the parks as they stand, so removing the park that caused it
  clears it (NY4I: it may have been added by mistake). The callers:
  uParkStateRow, for New Contest and "Parks of this log", and Tools > This
  contest's values: everywhere a POTA log's parks or state are edited. *)
function ParkStateConflict(const aParks, aState: string): string;

(* THE ONE STATE THE PARKS A STATION GAVE ARE IN (NY4I, 2026-12-26: a station in
  US-0987 and US-10660, both Illinois), 'IL'; '' when the parks do not settle
  it: they share several states or none, or the list does not hold one of them.
  A location given with a park ('US-4562@US-CA') settles it, and two that
  name different states leave it unsettled whatever the list holds. *)
function StateOfWorkedParks(const aParks: string): string;

(* THE PARKS OF aParks THAT THE PARK LIST DOES NOT HOLD, in their order: a
  mistyped number, or a park newer than the list. None while no list is
  loaded: nothing can be judged then. *)
function ParksNotInTheList(const aParks: string): TPOTAParkArray;

implementation

uses
   SysUtils,
   uAppStrings,        (* SParkNotInState *)
   uPOTAParks;         (* GetPOTAParkEntity, GetPOTAParkName *)

(* 'US-CA' is 'CA'; '' when there is no hyphen. *)
function SubdivisionOf(const aLocation: string): string;
var
   dash: integer;
begin
   Result := '';
   dash := Pos('-', aLocation);
   if dash > 0 then
      begin
      Result := UpperCase(Trim(Copy(aLocation, dash + 1, MaxInt)));
      end;
end;

(* IS THE COUNTRY ONE WHOSE STATES ARE ASKED FOR? 'US-CA' and 'CA-BC' both
  begin with the two letters a park reference begins with. *)
function CountryHasStates(const aText: string): boolean;
var
   country: string;
begin
   country := UpperCase(Copy(aText, 1, 3));
   Result := (country = 'US-') or
             (country = 'CA-');
end;

procedure Append(var aList: TPOTAParkArray; const aText: string);
begin
   SetLength(aList, Length(aList) + 1);
   aList[High(aList)] := aText;
end;

function Holds(const aList: TPOTAParkArray; const aText: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(aList) do
      begin
      if aList[i] = aText then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* THE PLACES THE LIST GIVES ONE PARK, 'US-CA','US-OR'. Empty for a park it
  does not hold, and for one it holds with no location. *)
function LocationsOfPark(const aPark: string): TPOTAParkArray;
var
   dxcc: integer;
   rest: string;
   piece: string;
   comma: integer;
begin
   SetLength(Result, 0);
   if not GetPOTAParkEntity(aPark, dxcc, rest) then
      begin
      Exit;
      end;
   while rest <> '' do
      begin
      comma := Pos(',', rest);
      if comma = 0 then
         begin
         comma := Length(rest) + 1;
         end;
      piece := UpperCase(Trim(Copy(rest, 1, comma - 1)));
      rest := Copy(rest, comma + 1, MaxInt);
      if piece <> '' then
         begin
         Append(Result, piece);
         end;
      end;
end;

(* THE PLACES EVERY LISTED PARK IS IN. False when the list has none of the
  parks, so nothing is known; True with an empty aShared when they share no
  place. aAllListed is False when any park has no place in the list: it limits
  nothing here, and the caller must not call one shared state the answer. *)
function SharedLocations(const aParks: TPOTAParkArray;
                         out aShared: TPOTAParkArray;
                         out aAllListed: boolean): boolean;
var
   here: TPOTAParkArray;
   kept: TPOTAParkArray;
   i: integer;
   k: integer;
begin
   Result := False;
   aAllListed := True;
   SetLength(aShared, 0);
   for i := 0 to High(aParks) do
      begin
      here := LocationsOfPark(aParks[i]);
      if Length(here) = 0 then
         begin
         aAllListed := False;
         end
      else
         begin
         if not Result then
            begin
            aShared := here;
            Result := True;
            end
         else
            begin
            SetLength(kept, 0);
            for k := 0 to High(aShared) do
               begin
               if Holds(here, aShared[k]) then
                  begin
                  Append(kept, aShared[k]);
                  end;
               end;
            (* A copy: a dynamic array is shared by reference. *)
            aShared := Copy(kept);
            end;
         end;
      end;
end;

function ParkStateQuestion(const aParks: string;
                           out aStates: TPOTAParkArray;
                           out aNoSharedState: boolean): TParkStateQuestion;
var
   parks: TPOTAParkArray;
   shared: TPOTAParkArray;
   anyWithStates: boolean;
   allListed: boolean;
   i: integer;
begin
   Result := psqNone;
   SetLength(aStates, 0);
   aNoSharedState := False;

   parks := SplitPOTAParkList(aParks);
   anyWithStates := False;
   for i := 0 to High(parks) do
      begin
      if CountryHasStates(parks[i]) then
         begin
         anyWithStates := True;
         end;
      end;

   if not SharedLocations(parks, shared, allListed) then
      begin
      if anyWithStates then
         begin
         Result := psqType;
         end;
      Exit;
      end;

   if Length(shared) = 0 then
      begin
      aNoSharedState := True;
      if anyWithStates then
         begin
         Result := psqType;
         end;
      Exit;
      end;

   for i := 0 to High(shared) do
      begin
      if CountryHasStates(shared[i]) and
         (SubdivisionOf(shared[i]) <> '') then
         begin
         Append(aStates, SubdivisionOf(shared[i]));
         end;
      end;
   if (Length(aStates) = 1) and
      (not allListed) then
      begin
      SetLength(aStates, 0);
      Result := psqType;
      end
   else if Length(aStates) = 1 then
      begin
      Result := psqKnown;
      end
   else if Length(aStates) > 1 then
      begin
      Result := psqChoose;
      end;
end;

function StateOfWorkedParks(const aParks: string): string;
var
   states: TPOTAParkArray;
   noSharedState: boolean;
begin
   Result := '';
   if Pos('@', aParks) > 0 then
      begin
      Result := SharedStateOfPOTAReferences(aParks);
      end
   else if ParkStateQuestion(aParks, states, noSharedState) = psqKnown then
      begin
      Result := states[0];
      end;
end;

function ParksNotInTheList(const aParks: string): TPOTAParkArray;
var
   parks: TPOTAParkArray;
   i: integer;
begin
   SetLength(Result, 0);
   if not POTAParksLoaded then
      begin
      Exit;
      end;
   parks := SplitPOTAParkList(aParks);
   for i := 0 to High(parks) do
      begin
      if GetPOTAParkName(parks[i]) = '' then
         begin
         Append(Result, parks[i]);
         end;
      end;
end;

function ParkStateConflict(const aParks, aState: string): string;
var
   parks: TPOTAParkArray;
   here: TPOTAParkArray;
   state: string;
   place: string;
   parkStates: string;
   named: string;
   judged: boolean;
   inState: boolean;
   i: integer;
   k: integer;
begin
   Result := '';
   state := UpperCase(Trim(aState));
   if not LooksLikeAState(state) then
      begin
      Exit;
      end;

   parks := SplitPOTAParkList(aParks);
   for i := 0 to High(parks) do
      begin
      here := LocationsOfPark(parks[i]);
      judged := False;
      inState := False;
      parkStates := '';
      for k := 0 to High(here) do
         begin
         place := SubdivisionOf(here[k]);
         if CountryHasStates(here[k]) and (place <> '') then
            begin
            judged := True;
            if place = state then
               begin
               inState := True;
               end;
            if parkStates <> '' then
               begin
               parkStates := parkStates + ', ';
               end;
            parkStates := parkStates + place;
            end;
         end;
      if judged and (not inState) then
         begin
         named := parks[i];
         if Trim(GetPOTAParkName(parks[i])) <> '' then
            begin
            named := named + ' ' + Trim(GetPOTAParkName(parks[i]));
            end;
         Result := UnicodeFormat(SParkNotInState, [named, parkStates, state]);
         Exit;
         end;
      end;
end;

function ActivationState(const aParks, aStated: string): string;
var
   shared: TPOTAParkArray;
   stated: string;
   allListed: boolean;
   i: integer;
begin
   Result := '';
   stated := UpperCase(Trim(aStated));
   if (not SharedLocations(SplitPOTAParkList(aParks), shared, allListed)) or
      (Length(shared) = 0) or
      ((Length(shared) = 1) and (not allListed)) then
      begin
      Result := stated;
      Exit;
      end;

   if Length(shared) = 1 then
      begin
      Result := SubdivisionOf(shared[0]);
      Exit;
      end;

   for i := 0 to High(shared) do
      begin
      if (stated <> '') and
         (SubdivisionOf(shared[i]) = stated) then
         begin
         Result := stated;
         Exit;
         end;
      end;
end;

function ParksWithLocation(const aParks, aState: string): string;
var
   parks: TPOTAParkArray;
   places: TPOTAParkArray;
   state: string;
   reference: string;
   i: integer;
   k: integer;
begin
   Result := '';
   state := UpperCase(Trim(aState));
   parks := SplitPOTAParkList(aParks);
   for i := 0 to High(parks) do
      begin
      reference := parks[i];
      places := LocationsOfPark(parks[i]);
      if (Length(places) > 1) and
         (state <> '') then
         begin
         for k := 0 to High(places) do
            begin
            if SubdivisionOf(places[k]) = state then
               begin
               reference := parks[i] + '@' + places[k];
               Break;
               end;
            end;
         end;
      if i > 0 then
         begin
         Result := Result + ',';
         end;
      Result := Result + reference;
      end;
end;

end.
