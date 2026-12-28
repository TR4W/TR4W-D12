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

(* ALABAMA QSO PARTY -- #114, sponsor's 2026 rules.
  Sources and county table: docs/ContestRules/QSOParties/Alabama/.
  80/40/20/15/10 m, CW and phone (FM included), two points per QSO.
  RST and county/state/province/country prefix; DX sends its own prefix.
  Dupes per band/mode/received county; county-line sitting forbidden.
  Multipliers once PER MODE: outside AL, its 67 counties; inside AL,
  the counties, 50 states (DC is Maryland), 13 provinces, and DXCC entities
  except USA/Canada/Hawaii/Alaska. No power factor or bonus.

  NY4I on #114, 2026-11-13: "AL would get credit for working that AL
  station." An in-state entrant's county QSO earns BOTH its county and the
  AL state multiplier, both on the DOMESTIC sheet, per mode (#317,
  AdditionalDomesticMultiplierKey -> InStateCountyEarnsHostState).
  alabama.dom names the key `Al = ^Alabama`: on the remaining list, but
  with no alias, so AL still cannot be received instead of the county (the
  rules forbid it). The table's only keys longer than two letters are
  counties, so a credited county earns the extra state credit -- typed,
  imported, or a received rover county. Nothing is stored: the sheet
  re-derives the key on load and rescore. Until #317 the AL credit was a
  prefix-sheet key with its own "AL" totals row; that is gone.

  Cabrillo AL-QSO-PARTY verified at WA7BNM ref 134; ADIF independently
  verified in ADIF 3.1.7. No sponsor Cabrillo example: tests pin required
  report/location columns. Entrant mobile reworks remain gap #133; received
  rover county changes are supported. 3830 layout needs a manual check.
*)
unit uContestAlabamaQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

const
   AL_QSO_PARTY_CONTEST_ID = 'AL-QSO-PARTY';

type
   TContestAlabamaQP = class(TContestStateQSOPartyBase)
   private
      function CountsDXMultiplier: boolean;
   protected
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetFriendlyName: string; override;
      function GetHostState: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      (* THE DX STATION RULE -- see TDXExchangeRule. *)
      function GetDXExchangeRule: TDXExchangeRule; override;
      function GetInStateDomesticFileName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function GetFlags: TContestFlags; override;
      function GetCountyLineCountiesMax: integer; override;
      function ParseReceivedExchangeFormat(const aText: string;
         aParsers: TExchangeParsers; var aExch: ContestExchange): boolean; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
         const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
         const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      function HasDXMultiplier: boolean; override;
      function HasZoneMultiplier: boolean; override;
      function ExchangeCarriesDomesticQTH: boolean; override;
      function AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
         out aKey: string): boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
         out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_AL carries Call, Exch1, UserText
         (read 2026-11-20): the county code the station sent (or its state, or
         a DX prefix), which the log remembers as the QTH alone. Its county
         codes were checked against this party's own county file: 32 of 33 codes are in alabama_cty.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* SELF-SPOTTING -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   SysUtils, uExchangeFields, uCabrilloExchange,
   uDXMultiplierKey, uContestRegistry;

function TContestAlabamaQP.GetDisplayName: string;
begin
   Result := 'Alabama QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row AL-QSO-PARTY: status candidate; rules
   https://alabamacontestgroup.org/aqp/rules/; rules year 2026. CANDIDATE:
   date from a calendar, not yet checked against the sponsor's rules. *)
function TContestAlabamaQP.GetSchedule: string;
begin
   Result := '4th Saturday of July at 15:00 UTC for 12h';
end;

function TContestAlabamaQP.GetFriendlyName: string;
begin
   Result := 'Alabama QSO Party';
end;

function TContestAlabamaQP.GetHostState: string;
begin
   Result := 'AL';
end;

function TContestAlabamaQP.GetCabrilloName: string;
begin
   Result := 'AL-QSO-PARTY';
end;

function TContestAlabamaQP.GetADIFContestId: string;
begin
   Result := AL_QSO_PARTY_CONTEST_ID;
end;

function TContestAlabamaQP.GetWA7BNMId: integer;
begin
   Result := 134;
end;

function TContestAlabamaQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestAlabamaQP.GetSubmissionEmail: string;
begin
   Result := 'logs@alabamaqsoparty.org';
end;

function TContestAlabamaQP.GetDomesticFileName: string;
begin
   Result := 'alabama_cty';
end;

(* The sponsor: "DX stations (including KP2/KP4) send signal report and prefix of country" (AL-QSO-PARTY-Rules.txt:52). *)
function TContestAlabamaQP.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefix;
end;

function TContestAlabamaQP.GetInStateDomesticFileName: string;
begin
   Result := 'alabama';
end;

function TContestAlabamaQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestAlabamaQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticOrDXQTHExchange;
end;

function TContestAlabamaQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestAlabamaQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByMode];
end;

function TContestAlabamaQP.GetCountyLineCountiesMax: integer;
begin
   Result := 0;
end;

function TContestAlabamaQP.ParseReceivedExchangeFormat(const aText: string;
   aParsers: TExchangeParsers; var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
end;

procedure TContestAlabamaQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Location(SentLocation(aSent.My).MyState);
end;

function TContestAlabamaQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
   const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(SentLocation(aMy), aQso, aCtx);
end;

function TContestAlabamaQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
   const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string;
begin
   (* "DX stations ... send signal report and prefix of country": a typed
      "599 DL" carries no QTHString, so the helper that reads the DomesticQTH
      field is the one that writes the prefix (2026-11-20 audit). *)
   Result := CabrilloReceivedLoggedLocation(aMy, aQso, aCtx);
end;

procedure TContestAlabamaQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW, Phone, FM:
         begin
         aQso.QSOPoints := 2;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestAlabamaQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

function TContestAlabamaQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM];
end;

function TContestAlabamaQP.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN ' + MessageLocation(aStation);
end;

function TContestAlabamaQP.CountsDXMultiplier: boolean;
begin
   Result := Station.InHostState;
end;

function TContestAlabamaQP.DXMultiplierKey(const aQso: ContestExchange;
   out aKey: DXMultiplierString): boolean;
begin
   Result := DXCCKeyExceptUSACanadaHawaiiAlaska(CountsDXMultiplier, aQso, aKey);
end;

function TContestAlabamaQP.CountryMode: CountryModeType;
begin
   Result := DXCCCountryMode(CountsDXMultiplier);
end;

function TContestAlabamaQP.HasDXMultiplier: boolean;
begin
   Result := CountsDXMultiplier;
end;

function TContestAlabamaQP.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestAlabamaQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestAlabamaQP.AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
   out aKey: string): boolean;
begin
   (* A county also earns AL, in state -- the header (#317). *)
   Result := InStateCountyEarnsHostState(aQso, aKey);
end;

function TContestAlabamaQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestAlabamaQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_AL';
end;

(* "Self spotting and the use of spotting networks i.e., DX Cluster and RBN are
   permitted for all categories." (AL-QSO-PARTY-Rules.txt) *)
function TContestAlabamaQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestAlabamaQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the county, state or country; the DX column for
   an in-state entrant, by CountsDXMultiplier, the DX multiplier's test. *)
function TContestAlabamaQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
   if CountsDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestAlabamaQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW and phone (FM) are credited; the entrant picks the category. *)
function TContestAlabamaQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContestById(AL_QSO_PARTY_CONTEST_ID, TContestAlabamaQP);

end.
