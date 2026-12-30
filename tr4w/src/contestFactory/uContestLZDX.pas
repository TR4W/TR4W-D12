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

(* THE LZ DX CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'lz';  WA7BNM: 187;  QRZRUID: 53;
   Pxm: NoPrefixMults;  ZnM: ITUZones;  AIE: ZoneInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTZoneOrDomesticQTH;  XM: NoDXMults;  QP: LZDXQSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'LZ DX Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'LZ DX'.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7a) have moved since.

  SCORING, transcribed from LZDXQSOPointMethod: Bulgaria (LZ) scores 1 for
  another LZ if the station is LZ itself and 10 otherwise; any other country
  scores 3 on another continent and 1 on the station's own.
  MULTIPLIERS, by band and in either mode (https://lzdx.bfra.bg/rulesen.html,
  2026 rules, read 2026-12-30; issue 471): "For non-LZ entrants: the sum of worked
  ITU zones + worked LZ districts"; for LZ entrants "worked ITU zones + worked DXCC
  countries". The row gave everyone the districts and nobody the countries. An LZ
  entrant's district is still looked up in lz.dom, as WRT's state is: it must be a
  real one, though it counts nothing.
  ITS IMPORT: a received word that is not a number is the domestic QTH,
  resolved through the domestic table; numbers alone (the zone) are stored as
  the QTH string. The received text is the QTH tag, else SRX_STRING less the
  received RST -- uContestBase.ImportDomesticQTHWords (issue 328,
  2026-11-15). Until then the alphabetic test ran on the RAW SRX_STRING,
  which TR4W writes with the RST first, so it never passed: '599 SO' came
  back as the QTH string, and an RST-only SRX_STRING overwrote the QTH tag
  with '599'. (The arm it came from named three contests, Ukrainian DX,
  OK/OM DX and LZ DX; each still owns its own call -- design 1.4.) *)
unit uContestLZDX;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestLZDX = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
      (* AN LZ ENTRANT COUNTS COUNTRIES, EVERYONE ELSE LZ DISTRICTS -- issue 471;
         see the header, and TContestBase for each question. *)
      function HasDXMultiplier: boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
      function HasDomesticMultiplier: boolean; override;
      function ChecksQTHAgainstDomesticFile: boolean; override;
   private
      function EntrantIsBulgarian: boolean;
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
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function WithSentDistrict(const aMy: TMyStationExchange): TMyStationExchange;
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
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   SysUtils, uContestRegistry,
   uTR4WStrings;

function TContestLZDX.EntrantIsBulgarian: boolean;
begin
   Result := Station.MyCountry = 'LZ';
end;

function TContestLZDX.HasDXMultiplier: boolean;
begin
   Result := EntrantIsBulgarian;
end;

(* Every country, our own too: "worked DXCC countries" leaves none out. *)
function TContestLZDX.DXMultiplierKey(const aQso: ContestExchange;
                                      out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := HasDXMultiplier;
   if Result then
      begin
      aKey := aQso.QTH.CountryID;
      end;
end;

(* The DXCC list, where countries count. *)
function TContestLZDX.CountryMode: CountryModeType;
begin
   Result := inherited CountryMode;
   if HasDXMultiplier then
      begin
      Result := ARRLCountryMode;
      end;
end;

function TContestLZDX.HasDomesticMultiplier: boolean;
begin
   Result := not EntrantIsBulgarian;
end;

function TContestLZDX.ChecksQTHAgainstDomesticFile: boolean;
begin
   Result := True;
end;

procedure TContestLZDX.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if rxCty = 'LZ' then
      begin
      if EntrantIsBulgarian then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         aQso.QSOPoints := 10;
         end;
      end
   else
      begin
      if Station.MyContinent <> aQso.QTH.Continent then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 1;
         end;
      end;
end;

procedure TContestLZDX.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                       const aSession: TADIFImportSession;
                                       var aExch: ContestExchange);
var
   received: string;
begin
   (* See the header. *)
   if not ImportDomesticQTHWords(aTemps, aSession, aExch, received) then
      begin
      if received <> '' then
         begin
         aExch.QTHString := ShortString(received);
         end;
      end;
end;

function TContestLZDX.GetDisplayName: string;
begin
   Result := 'LZ DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row LZ DX: status candidate; rules https://lzdx.bfra.bg/rulesen.html;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestLZDX.GetSchedule: string;
begin
   Result := '3rd Saturday of November at 12:00 UTC for 24h';
end;

function TContestLZDX.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'LZ DX';
end;

function TContestLZDX.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'LZ DX';
end;

function TContestLZDX.GetWA7BNMId: integer;
begin
   Result := 187;
end;

function TContestLZDX.GetQRZRUId: integer;
begin
   Result := 53;
end;

function TContestLZDX.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestLZDX.GetDomesticFileName: string;
begin
   Result := 'lz';
end;

function TContestLZDX.GetFriendlyName: string;
begin
   Result := 'LZ DX Contest';
end;

function TContestLZDX.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestLZDX.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestLZDX.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestLZDX.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestLZDX.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestLZDX.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

(* THE DISTRICT WE SEND, '' OUTSIDE BULGARIA. "Non-LZ: RS(T) and ITU zone": MY STATE
   of a station elsewhere is its own state and is not sent (issue 577). *)
function TContestLZDX.WithSentDistrict(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if not EntrantIsBulgarian then
      begin
      Result.MyState := '';
      end;
end;

procedure TContestLZDX.DescribeSentExchange(aSent: TSentExchange);
var
   district: string;
begin
   aSent.RST;
   district := Trim(WithSentDistrict(aSent.My).MyState);
   if district <> '' then
      begin
      aSent.Location(district);
      end
   else
      begin
      aSent.Zone;
      end;
end;

function TContestLZDX.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(WithSentDistrict(aMy), aQso, aCtx);
end;

function TContestLZDX.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestLZDX.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
   if HasDXMultiplier then
      begin
      (* LZ itself is a country an LZ entrant counts. *)
      Include(Result, cfCountsDomesticCountries);
      end;
end;

function TContestLZDX.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestLZDX.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   aSession.AddDomesticCountry('LZ');
   aSession.Band := Band80;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestLZDX.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := EXCHANGE_MESSAGE;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on ticking the box stood for EUDX, OKDX, OKOMSSB,
   RSGB18, SPDX, YODX.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestLZDX.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_BULGARIA);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURDISTRICTABBREVIATION, ncfMyState);
end;

(* THE BOX'S REGION IS THE DOMESTIC COUNTRIES DescribeSession states --
   issue 167. The New Contest dialog asks once when MY CALL and the box
   disagree. *)
function TContestLZDX.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the ITU zones, at every
   station. What the trait's ITUZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. *)
function TContestLZDX.ZoneMultiplierCount: integer;
begin
   Result := ITU_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestLZDX.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestLZDX.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzITUZones;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestLZDX.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestLZDX.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult,
                                         logColQTH];
   if HasDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestLZDX.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes; no sponsor rules on file, so the operator picks. *)
function TContestLZDX.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(LZDX, TContestLZDX);

end.
