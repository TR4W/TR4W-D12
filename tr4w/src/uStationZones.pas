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
unit uStationZones;
{$I tr4w.inc}

(* THE STATION'S CQ ZONE AND ITS ITU ZONE, AS THE OPERATOR IS SHOWN THEM
  (issue 530, NY4I: "My station info should have an ITU AND CQ zone").

  What he typed; else what the country file gives for the callsign. NOT
  Settings.My.Zone when nothing was typed: an open contest fills that in the
  zones IT counts, so with an ITU-zone log open it is the ITU zone.

  FOR THE SCREEN ONLY. What a contest sends and scores is asked of
  uContestFactory (EngineMyCQZone, SessionMyITUZone).

  Main thread: the country table is one shared table. *)

interface

uses
   uSettingsModel;

(* The zone of aCall in the country file: the CQ zone for sfZone, the ITU zone
  for sfItuZone. '' when the file does not know the callsign or is not loaded. *)
function ZoneOfCallsign(aFact: TStationFact; const aCall: string): string;

(* The station's zone (sfZone or sfItuZone) with aCall as its callsign. aStated:
  the operator typed it; otherwise it only came from the callsign. *)
function StationZoneText(aSettings: TR4WSettings; aFact: TStationFact;
                         const aCall: string; out aStated: boolean): string;

(* The station's own value of any fact, as a screen shows it: a zone by the rule
  above with the station's own callsign, the rest as stored. *)
function StationValueShown(aSettings: TR4WSettings; aFact: TStationFact;
                           out aStated: boolean): string;

implementation

uses
   SysUtils,
   VC,         (* DUMMYZONE *)
   uctydat;

function ZoneOfCallsign(aFact: TStationFact; const aCall: string): string;
var
   zone: integer;
begin
   Result := '';
   (* With no country file the lookup raises on every call it is asked. *)
   if (Length(aCall) < 3) or (ctyGetTotalCountries = 0) or
      (ctyGetCountryID(aCall) = '') then
      begin
      Exit;
      end;
   if aFact = sfItuZone then
      begin
      zone := ctyGetITUZone(aCall);
      end
   else
      begin
      zone := ctyGetCQZone(aCall);
      end;
   if (zone > 0) and (zone <> DUMMYZONE) then
      begin
      Result := IntToStr(zone);
      end;
end;

function StationZoneText(aSettings: TR4WSettings; aFact: TStationFact;
                         const aCall: string; out aStated: boolean): string;
begin
   if aFact = sfItuZone then
      begin
      (* 0 is "the country file's". *)
      aStated := aSettings.My.ItuZone > 0;
      end
   else
      begin
      aStated := aSettings.My.ZoneWasSet and (Trim(aSettings.My.Zone) <> '');
      end;

   if aStated then
      begin
      Result := aSettings.My.StationValue(aFact);
      end
   else
      begin
      Result := ZoneOfCallsign(aFact, Trim(aCall));
      end;
end;

function StationValueShown(aSettings: TR4WSettings; aFact: TStationFact;
                           out aStated: boolean): string;
var
   call: string;
begin
   if aFact in [sfZone, sfItuZone] then
      begin
      if not aSettings.TryGetStationValue('MY CALL', call) then
         begin
         call := '';
         end;
      Result := StationZoneText(aSettings, aFact, call, aStated);
      Exit;
      end;
   aStated := True;
   Result := aSettings.My.StationValue(aFact);
end;

end.
