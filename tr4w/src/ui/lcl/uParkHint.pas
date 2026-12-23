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

(* THE NAME OF THE PARK POINTED AT -- issue 515, in the exchange box and in the
  log's Park column. One hint for one park, so it follows the mouse from park
  to park inside the same control, which the LCL's own hint does not. *)
unit uParkHint;

{$I tr4w.inc}

interface

uses
   Controls;

(* 'US-4345  Honeymoon Island State Park (US-FL)', or that the park list does not
  hold it. '' for '' and while no list is loaded. A location after the reference
  ('US-4562@US-CA') is left out. *)
function ParkHintText(const aReference: string): string;

(* aText IS THE HINT AT aX, aY of aControl now ('' for none). Call it on every
  move of the mouse: only a change does anything. *)
procedure ShowParkHint(const aControl: TControl; const aText: string; aX, aY: integer);

implementation

uses
   SysUtils,
   Types,
   Forms,
   uAppStrings,        (* SParkNotInParkList *)
   uPOTAReference,     (* POTAParkOfReference *)
   uPOTAParkChoice,    (* ParkLine *)
   uPOTAParks;

function ParkHintText(const aReference: string): string;
var
   park: string;
   dxcc: integer;
   places: string;
begin
   Result := '';
   if (aReference = '') or (not POTAParksLoaded) then
      begin
      Exit;
      end;
   park := POTAParkOfReference(UpperCase(aReference));
   if GetPOTAParkName(park) = '' then
      begin
      Result := UnicodeFormat(SParkNotInParkList, [park]);
      Exit;
      end;
   places := '';
   GetPOTAParkEntity(park, dxcc, places);
   Result := ParkLine(park, GetPOTAParkName(park), places);
end;

procedure ShowParkHint(const aControl: TControl; const aText: string; aX, aY: integer);
var
   hint: TCaption;
begin
   hint := UTF8Encode(aText);
   if aControl.Hint = hint then
      begin
      Exit;
      end;
   aControl.Hint := hint;
   if hint = '' then
      begin
      Application.CancelHint;
      end
   else
      begin
      aControl.ShowHint := True;
      Application.ActivateHint(aControl.ClientToScreen(Point(aX, aY)), False);
      end;
end;

end.
