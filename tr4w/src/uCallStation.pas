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
unit uCallStation;
{$I tr4w.inc}

(* A LOG UNDER A CALLSIGN OF ANOTHER COUNTRY (issue 604, NY4I 2027-01-01).

  The station states its country, its zones and its continent. A log under a
  callsign of another country took them too: a Moroccan log was scored as North
  America. Such a log takes them from its callsign instead, as its OWN values;
  its state, section and grid are blank. The station's settings do not change.

  ONE RULE, ASKED BY THREE: the New Contest dialog (the note under the
  callsign), the creation of the log (uNewContestCommands) and the ADIF import.

  Main thread: the country table is one shared table. *)

interface

uses
   VC,               (* ContinentType *)
   uSettingsModel;

type
   (* WHERE THE COUNTRY FILE PUTS A CALLSIGN. Known is False for a callsign it
      does not know, one signing /MM, and while no file is loaded. *)
   TCallStation = class
   private
      FCall: string;
      FCountry: string;
      FCountryName: string;
      FContinent: ContinentType;
      FCQZone: integer;
      FITUZone: integer;
   public
      constructor Create(const aCall: string);
      function Known: boolean;
      (* 'AF', as MY CONTINENT is spelled. *)
      function ContinentText: string;
      (* DOES A CONTEST WITH THESE VALUES HAVE ANOTHER STATION THAN THIS? A zone
         the contest itself states is the operator's answer and is not compared:
         a large country has several. *)
      function DiffersFrom(const aCountry: string; aContinent: ContinentType;
                           aCQZone, aITUZone: integer;
                           aCQZoneStated, aITUZoneStated: boolean): boolean;
      property Call: string read FCall;
      property Country: string read FCountry;
      property CountryName: string read FCountryName;
      property Continent: ContinentType read FContinent;
      property CQZone: integer read FCQZone;
      property ITUZone: integer read FITUZone;
   end;

(* THE STATION'S OWN CALLSIGN: MAIN CALLSIGN, "remembered from contest to
  contest"; where there is none, the station's MY CALL. Never the callsign the
  open contest states. *)
function OwnCallsign(const aMainCallsign, aStationCall: string): string;
function StationsOwnCallsign(aSettings: TR4WSettings): string;

(* The station's stated MY COUNTRY, '' when it follows the callsign. *)
function StationsStatedCountry(aSettings: TR4WSettings): string;

(* IS A LOG UNDER aCall AWAY FROM THE STATION? When its country is known, the
  station's is known (stated, else its own callsign's), and they differ. The
  station's own callsign never is, whatever country the station states. *)
function CallIsAwayFromStation(aCall: TCallStation;
                               const aOwnCall, aStatedCountry: string): boolean;

(* THE OPEN CONTEST STATES THE VALUES OF aCall AS ITS OWN, through the one door
  (uCFG.ApplyContestStatement): country, continent, CQ zone, ITU zone, and a
  blank state, section and grid. A value the contest already states -- typed in
  New Contest -- stays. *)
procedure StateStationOfCall(aCall: TCallStation);

(* A NEW LOG, before its CONTEST is applied: states the values of its MY CALL
  when that is away from the station. False: nothing was stated. *)
function StateStationOfNewLog: boolean;

(* Does the open contest hold another country, continent or zone than aCall's? *)
function OpenContestDiffersFrom(aCall: TCallStation): boolean;

const
   (* What a log away from the station leaves blank. *)
   BLANK_AWAY_FROM_STATION = [sfState, sfSection, sfGrid];

implementation

uses
   SysUtils,
   utils_text,         (* UnicodeFormat *)
   uAppLogger,
   uctydat,
   uCFG,               (* ApplyContestStatement *)
   LogWind,            (* MyContinent *)
   uContestFactory;    (* SessionMyCQZone, SessionMyITUZone *)

constructor TCallStation.Create(const aCall: string);
var
   qth: QTHRecord;
begin
   inherited Create;
   FCall := UpperCase(Trim(aCall));
   FContinent := UnknownContinent;
   (* With no country file the lookup raises. *)
   if (Length(FCall) < 3) or (ctyGetTotalCountries = 0) then
      begin
      Exit;
      end;
   if not ctyLocateCall(CallString(AnsiString(FCall)), qth) then
      begin
      Exit;
      end;
   FCountry     := string(qth.CountryID);
   FCountryName := ctyGetCountryName(qth.Country);
   FContinent   := qth.Continent;
   FCQZone      := ctyGetCQZone(FCall);
   FITUZone     := ctyGetITUZone(FCall);
end;

function TCallStation.Known: boolean;
begin
   Result := FCountry <> '';
end;

function TCallStation.ContinentText: string;
begin
   Result := ContinentTypeSA[FContinent];
end;

function TCallStation.DiffersFrom(const aCountry: string; aContinent: ContinentType;
                                  aCQZone, aITUZone: integer;
                                  aCQZoneStated, aITUZoneStated: boolean): boolean;
begin
   Result := Known and
             ((not UnicodeSameText(aCountry, FCountry))        or
              (aContinent <> FContinent)                       or
              ((not aCQZoneStated) and (aCQZone <> FCQZone))   or
              ((not aITUZoneStated) and (aITUZone <> FITUZone)));
end;

function OwnCallsign(const aMainCallsign, aStationCall: string): string;
begin
   Result := UpperCase(Trim(aMainCallsign));
   if Result = '' then
      begin
      Result := UpperCase(Trim(aStationCall));
      end;
end;

function StationsOwnCallsign(aSettings: TR4WSettings): string;
var
   call: string;
begin
   if not aSettings.TryGetStationValue('MY CALL', call) then
      begin
      call := '';
      end;
   Result := OwnCallsign(aSettings.My.MainCallsign, call);
end;

function StationsStatedCountry(aSettings: TR4WSettings): string;
begin
   Result := '';
   if aSettings.StationValueIsKept('MY COUNTRY') then
      begin
      (* A kept country that only followed the callsign is kept as ''. *)
      if not aSettings.TryGetStationValue('MY COUNTRY', Result) then
         begin
         Result := '';
         end;
      end
   else if aSettings.My.CountryWasSet then
      begin
      Result := aSettings.My.Country;
      end;
   Result := UpperCase(Trim(Result));
end;

function CallIsAwayFromStation(aCall: TCallStation;
                               const aOwnCall, aStatedCountry: string): boolean;
var
   own: TCallStation;
   country: string;
begin
   Result := False;
   if (not aCall.Known) or UnicodeSameText(aCall.Call, aOwnCall) then
      begin
      Exit;
      end;
   country := aStatedCountry;
   if country = '' then
      begin
      own := TCallStation.Create(aOwnCall);
      try
         country := own.Country;
      finally
         own.Free;
      end;
      end;
   Result := (country <> '') and (not UnicodeSameText(country, aCall.Country));
end;

procedure StateStationOfCall(aCall: TCallStation);

   procedure State(const aCommand, aValue: string);
   var
      fact: TStationFact;
   begin
      if Settings.StationFactOfCommand(aCommand, fact) and
         Settings.My.HasContestOverride(fact) then
         begin
         Exit;
         end;
      if (not ApplyContestStatement(aCommand, aValue)) and (logger <> nil) then
         begin
         logger.Warn('[CallStation] %s = "%s", of %s, was refused',
                     [aCommand, aValue, aCall.Call]);
         end;
   end;

var
   fact: TStationFact;
begin
   if not aCall.Known then
      begin
      Exit;
      end;
   State('MY COUNTRY', aCall.Country);
   State('MY CONTINENT', aCall.ContinentText);
   State('MY ZONE', IntToStr(aCall.CQZone));
   State('MY ITU ZONE', IntToStr(aCall.ITUZone));
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if fact in BLANK_AWAY_FROM_STATION then
         begin
         State(StationFactCommand(fact), '');
         end;
      end;
   if logger <> nil then
      begin
      logger.Info('[CallStation] this log is under %s: country %s, continent %s, ' +
                  'CQ zone %d, ITU zone %d are its own; the station''s settings are not changed',
                  [aCall.Call, aCall.Country, aCall.ContinentText,
                   aCall.CQZone, aCall.ITUZone]);
      end;
end;

function StateStationOfNewLog: boolean;
var
   call: TCallStation;
begin
   call := TCallStation.Create(Settings.My.Call);
   try
      Result := CallIsAwayFromStation(call, StationsOwnCallsign(Settings),
                                      StationsStatedCountry(Settings));
      if Result then
         begin
         StateStationOfCall(call);
         end;
   finally
      call.Free;
   end;
end;

function OpenContestDiffersFrom(aCall: TCallStation): boolean;
begin
   Result := aCall.DiffersFrom(Settings.My.Country, MyContinent,
                               SessionMyCQZone(nil), SessionMyITUZone,
                               Settings.My.HasContestOverride(sfZone),
                               Settings.My.HasContestOverride(sfItuZone));
end;

end.
