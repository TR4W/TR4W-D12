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

(* THE PARKS WORKED, COUNTED FOR THE TOTALS GRID (NY4I, 2026-12-22).

  POTA has no multipliers, so the totals grid's multiplier rows are empty
  there; the main window shows a "Parks" row instead: the number of DISTINCT
  parks worked on each band, and across the whole log in the All column.

  WHAT IS ONE PARK. Each contact gives a list ('US-0663' or a two-fer
  'US-0663,US-1234'; uReceivedParks.ReceivedParkList), and every park in it
  counts. A park given with its location ('US-4562@US-CA', ADIF's POTARef with
  an ISO 3166-2 suffix) is the SAME park as 'US-4562': the location says where
  in the park the station was, not which park it is
  (uPOTAReference.POTAParkOfReference). Case does not matter: an imported list
  keeps the case it was typed in. So a park's key is the upper-cased park
  reference without its location.

  A park worked again on the same band counts once on that band; worked on
  another band it counts on that band too, and once in All.

  A LEAF: VC for the band type and uPOTAReference for the reference rules. No
  globals, no log, no session; the caller walks the log and hands each
  contact's band and park list in. *)
unit uParksWorked;

{$I tr4w.inc}

interface

uses
   Generics.Collections,
   VC;

type
   TParksWorked = class
   private
      (* Every (band, park) and (All, park) key seen since the last Clear.
         A dictionary rather than a TStringList: the keys are native strings,
         and FPC 3.2.2's TStringList holds AnsiStrings. *)
      FSeen: TDictionary<string, boolean>;
      FCounts: array[BandType] of integer;
      (* True when the key is new, and remembers it. *)
      function Note(const aKey: string): boolean;
   public
      constructor Create;
      destructor Destroy; override;
      (* Forget every park: the start of a recount. *)
      procedure Clear;
      (* One contact on aBand, whose parks are aParkList (as
         uReceivedParks.ReceivedParkList gives it; '' when none). A list that
         is not a list of parks counts nothing. aBand = AllBands or NoBand
         counts the parks in All only. *)
      procedure Add(const aBand: BandType; const aParkList: string);
      (* The distinct parks worked on aBand; AllBands is the whole log. *)
      function Count(const aBand: BandType): integer;
   end;

(* THE KEY A PARK IS COUNTED BY: 'US-4562' for 'us-4562@us-ca'. '' when
  aReference is not a park reference. *)
function ParkCountingKey(const aReference: string): string;

implementation

uses
   SysUtils,
   uPOTAReference;

function ParkCountingKey(const aReference: string): string;
var
   park: string;
   location: string;
begin
   if SplitPOTAReference(Trim(aReference), park, location) then
      begin
      Result := UpperCase(park);
      end
   else
      begin
      Result := '';
      end;
end;

constructor TParksWorked.Create;
begin
   inherited Create;
   FSeen := TDictionary<string, boolean>.Create;
   Clear;
end;

destructor TParksWorked.Destroy;
begin
   FSeen.Free;
   inherited Destroy;
end;

procedure TParksWorked.Clear;
var
   band: BandType;
begin
   FSeen.Clear;
   for band := Low(BandType) to High(BandType) do
      begin
      FCounts[band] := 0;
      end;
end;

function TParksWorked.Note(const aKey: string): boolean;
begin
   Result := not FSeen.ContainsKey(aKey);
   if Result then
      begin
      FSeen.Add(aKey, True);
      end;
end;

procedure TParksWorked.Add(const aBand: BandType; const aParkList: string);
var
   references: TPOTAParkArray;
   i: integer;
   park: string;
begin
   references := SplitPOTAReferenceList(aParkList);
   for i := 0 to High(references) do
      begin
      park := ParkCountingKey(references[i]);
      if park = '' then
         begin
         Continue;
         end;

      if (aBand <> AllBands) and
         (aBand <> NoBand)   then
         begin
         if Note(IntToStr(Ord(aBand)) + ':' + park) then
            begin
            Inc(FCounts[aBand]);
            end;
         end;

      if Note('ALL:' + park) then
         begin
         Inc(FCounts[AllBands]);
         end;
      end;
end;

function TParksWorked.Count(const aBand: BandType): integer;
begin
   Result := FCounts[aBand];
end;

end.
