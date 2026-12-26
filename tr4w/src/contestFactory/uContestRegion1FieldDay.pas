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

(* THE IARU REGION 1 FIELD DAY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0000;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTQSONumberExchange;
   XM: CQDXCC;  QP: EuropeanFieldDayQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: ''

  Blank CABName, ADIFName and FriendlyName resolve to the enum's spelling, 'REGION 1 FIELD DAY'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: EuropeanFieldDayQSOPointMethod -- by OUR country, each society's
  table: France and Austria (own country 10, or 50 portable; Europe 1, or 5
  portable; elsewhere 3); Denmark (own country 1, or 10 portable; Europe 3,
  or 5 portable; elsewhere 6); Switzerland (portable 5, Europe 1,
  elsewhere 2); Italy (portable 6, Europe 1, elsewhere 2, doubled on 160
  and 80 m); everyone else (Europe 2, or 4 portable; elsewhere 3, or 6
  portable), doubled on 160 and 10 m for a G station. Portable is
  uCallSignRoutines.PortableStation, lifted from Tree at this move.

  SET-UP: nothing -- no FoundContest or LogCfg arm named it.

  THE G TEST READS THE FIRST CHARACTER OF MY COUNTRY WITHOUT A LENGTH
  CHECK, as the arm did: with no country set it reads a stale byte. A
  station's country is derived from its call before scoring, so this is
  transcribed, not judged.

  NOT A FAMILY WITH THE RCC RUNNINGS (uContestRegion1FieldDayRCCCW and
  -SSB): they score by another arm. *)
unit uContestRegion1FieldDay;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestRegion1FieldDay = class(TContestBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetFriendlyName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uCallSignRoutines;

(* EuropeanFieldDayQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
procedure TContestRegion1FieldDay.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
   countryID: CallString;
begin
   aQso.QSOPoints := 1;

   rxCty := aQso.QTH.CountryID;
   countryID := Station.MyCountry;

   if (countryID = 'F') or (countryID = 'OE') then
      begin
      if rxCty = Station.MyCountry then
         begin
         if PortableStation(aQso.Callsign) then
            begin
            aQso.QSOPoints := 50;
            end
         else
            begin
            aQso.QSOPoints := 10;
            end;
         end
      else if aQso.QTH.Continent = Europe then
         begin
         if PortableStation(aQso.Callsign) then
            begin
            aQso.QSOPoints := 5;
            end
         else
            begin
            aQso.QSOPoints := 1;
            end;
         end
      else
         begin
         aQso.QSOPoints := 3;
         end;

      Exit;
      end;

   if countryID = 'OZ' then
      begin
      if rxCty = Station.MyCountry then
         begin
         if PortableStation(aQso.Callsign) then
            begin
            aQso.QSOPoints := 10;
            end
         else
            begin
            aQso.QSOPoints := 1;
            end;
         end
      else if aQso.QTH.Continent = Europe then
         begin
         if PortableStation(aQso.Callsign) then
            begin
            aQso.QSOPoints := 5;
            end
         else
            begin
            aQso.QSOPoints := 3;
            end;
         end
      else
         begin
         aQso.QSOPoints := 6;
         end;

      Exit;
      end;

   if countryID = 'HB' then
      begin
      if PortableStation(aQso.Callsign) then
         begin
         aQso.QSOPoints := 5;
         end
      else if aQso.QTH.Continent = Europe then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         aQso.QSOPoints := 2;
         end;
      Exit;
      end;

   if countryID = 'I' then
      begin
      if PortableStation(aQso.Callsign) then
         begin
         aQso.QSOPoints := 6;
         end
      else if aQso.QTH.Continent = Europe then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         aQso.QSOPoints := 2;
         end;

      if (aQso.Band = Band160) or (aQso.Band = Band80) then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 2;
         end;
      Exit;
      end;

   (* Anywhere else, including DL and PA. *)

   if PortableStation(aQso.Callsign) then
      begin
      if aQso.QTH.Continent = Europe then
         begin
         aQso.QSOPoints := 4;
         end
      else
         begin
         aQso.QSOPoints := 6;
         end;
      end
   else
      begin
      if aQso.QTH.Continent = Europe then
         begin
         aQso.QSOPoints := 2;
         end
      else
         begin
         aQso.QSOPoints := 3;
         end;
      end;

   (* An empty MY COUNTRY is simply not 'G' (design Q47, 2026-10-22): the
      arm read countryID[1] unchecked, a leftover byte when it was empty. *)
   if (Length(countryID) > 0) and (countryID[1] = 'G') then
      begin
      if (aQso.Band = Band160) or (aQso.Band = Band10) then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 2;
         end;
      end;
end;

function TContestRegion1FieldDay.GetDisplayName: string;
begin
   Result := 'REGION 1 FIELD DAY';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row REGION 1 FIELD DAY (CW running): status candidate; rules none
   recorded; rules year none recorded. CSV row REGION 1 FIELD DAY (SSB
   running): status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. One class covers both runnings, so it states both
   clauses. *)
function TContestRegion1FieldDay.GetSchedule: string;
begin
   Result := '1st full weekend of June at 15:00 UTC for 24h; ' +
             '1st full weekend of September at 13:00 UTC for 24h';
end;

function TContestRegion1FieldDay.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'REGION 1 FIELD DAY';
end;

function TContestRegion1FieldDay.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'REGION 1 FIELD DAY';
end;

function TContestRegion1FieldDay.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestRegion1FieldDay.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestRegion1FieldDay.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestRegion1FieldDay.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestRegion1FieldDay.GetFriendlyName: string;
begin
   (* The row's FriendlyName is blank; this is the enum's spelling it
      resolves to. *)
   Result := 'REGION 1 FIELD DAY';
end;

function TContestRegion1FieldDay.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestRegion1FieldDay.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestRegion1FieldDay.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestRegion1FieldDay.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

procedure TContestRegion1FieldDay.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTQSONumber;
end;

function TContestRegion1FieldDay.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumber(aMy, aQso);
end;

procedure TContestRegion1FieldDay.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
end;

function TContestRegion1FieldDay.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestRegion1FieldDay.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestRegion1FieldDay.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestRegion1FieldDay.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCC`) until the kind was deleted. *)
function TContestRegion1FieldDay.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's CQDXCC. *)
function TContestRegion1FieldDay.DXMultiplierKey(const aQso: ContestExchange;
                                                 out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and the DX multiplier. *)
function TContestRegion1FieldDay.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestRegion1FieldDay.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: this one contest serves both the CW and the SSB running
   (its schedule lists both), so the entrant picks. *)
function TContestRegion1FieldDay.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(REGION1FIELDDAY, TContestRegion1FieldDay);

end.
