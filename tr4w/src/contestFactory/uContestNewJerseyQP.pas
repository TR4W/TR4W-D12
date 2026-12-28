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

(* NEW JERSEY QSO PARTY -- #124, 2026 rules rev0.5.
  Sources and transcribed tables: docs/ContestRules/QSOParties/NewJersey/.
  Modelled on Georgia's class, directly on the state-party mechanism base.
  A new stored id: no legacy enum or CFG.

  80/40/20/15/10 m; CW/digital 2 points, phone (FM included) 1.
  The sponsor FAQ explicitly excludes FT8; other digital QSOs must carry
  the full RST/location exchange. UsesMode excludes FT8, without inventing
  restrictions on other submodes. Off-band/off-mode contacts are X-QSOs.
  Dupes per band/mode/received location; no simultaneous county operation.
  Multipliers ONCE OVERALL: outside NJ, its 21 counties; inside NJ, those
  counties plus 49 other states, 13 provinces and ONE DX (84 maximum).
  Every QTH, including DX, goes through the domestic parser and table.
  DX sends DX; NF is the sponsor's Newfoundland code, ADIF STATE is NL.
  Final score: QSO points x multipliers x stated CATEGORY-POWER factor:
  HIGH 1, LOW 2, QRP 4. PowerCategories.png gives the wattage thresholds;
  the class uses the operator's stated category, as Florida does. No bonus.
  County/state/province entries copied from the sponsor table, DC absent.
  NY4I on #124, 2026-11-13: "You will never receive DC"; the rules' maximum
  is 84 multipliers. DC is therefore neither a received entry nor an alias
  for Maryland. The class follows that table without adding an 85th key.
  Cabrillo name confirmed separately on the sponsor's Cabrillo page;
  ADIF Contest_ID confirmed in ADIF 3.1.7. The sponsor's generic Cabrillo
  example uses grids from another event; fixtures use NJ's own exchange.
  Entrant mobile county reworks remain the existing engine gap #133;
  received rover counties are supported by the party base.
  3830 form fetch was refused by Cloudflare; use the base Mults column
  pending manual confirmation (BENCH_QUEUE).
*)
unit uContestNewJerseyQP;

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
   NJ_QSO_PARTY_CONTEST_ID = 'NJ-QSO-PARTY';

type
   TContestNewJerseyQP = class(TContestStateQSOPartyBase)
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
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      function HasDXMultiplier: boolean; override;
      function HasZoneMultiplier: boolean; override;
      function HasPrefixMultiplier: boolean; override;
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ADIFCountyState(const aQso: ContestExchange): string; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE COUNTY OR STATE -- the site file QSOP_NJ carries Call, Exch1, UserText
         (read 2026-11-20): the QTH the station sent (a county code, a state
         or a DX prefix). This party remembers the QTH alone (its received
         fields carry no name). 113 of 113 non-state rows are county keys of its
         own county file; the rest are DX prefixes and a few spellings it lacks.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* SELF-SPOTTING -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   SysUtils, uExchangeFields, uCabrilloExchange,
   uADIF, uContestRegistry;

function TContestNewJerseyQP.GetDisplayName: string;
begin
   Result := 'New Jersey QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row NJ-QSO-PARTY: status candidate; rules
   https://sites.google.com/view/k2td-bcrc/nj-qp; rules year 2026.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestNewJerseyQP.GetSchedule: string;
begin
   Result := '2nd Saturday of September at 14:00 UTC for 12h';
end;

function TContestNewJerseyQP.GetFriendlyName: string;
begin
   Result := 'New Jersey QSO Party';
end;

function TContestNewJerseyQP.GetHostState: string;
begin
   Result := 'NJ';
end;

function TContestNewJerseyQP.GetCabrilloName: string;
begin
   Result := 'NJ-QSO-PARTY';
end;

function TContestNewJerseyQP.GetADIFContestId: string;
begin
   Result := NJ_QSO_PARTY_CONTEST_ID;
end;

function TContestNewJerseyQP.GetWA7BNMId: integer;
begin
   Result := 92;
end;

function TContestNewJerseyQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestNewJerseyQP.GetSubmissionEmail: string;
begin
   Result := 'NewJerseyQSOParty@gmail.com';
end;

function TContestNewJerseyQP.GetDomesticFileName: string;
begin
   Result := 'newjersey_cty';
end;

function TContestNewJerseyQP.GetInStateDomesticFileName: string;
begin
   Result := 'newjersey';
end;

function TContestNewJerseyQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestNewJerseyQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHExchange;
end;

function TContestNewJerseyQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestNewJerseyQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode];
end;

function TContestNewJerseyQP.GetCountyLineCountiesMax: integer;
begin
   Result := 0;
end;

function TContestNewJerseyQP.ParseReceivedExchangeFormat(const aText: string;
   aParsers: TExchangeParsers; var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
end;

procedure TContestNewJerseyQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrDX;
end;

function TContestNewJerseyQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
   const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrDX(aMy, aQso, aCtx);
end;

function TContestNewJerseyQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
   const aQso: ContestExchange; const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
end;

procedure TContestNewJerseyQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW, Digital:
         begin
         aQso.QSOPoints := 2;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 1;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestNewJerseyQP.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
var
   factor: integer;
begin
   case Station.MyPower of
      cpLOW:
         begin
         factor := 2;
         end;
      cpQRP:
         begin
         factor := 4;
         end;
      else
         begin
         factor := 1;
         end;
      end;
   Result := inherited CombineWithMultipliers(aTotals) * factor;
end;

function TContestNewJerseyQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

(* "Digital - Any mode capable of completing a QSO with the NJQP exchange will
   be considered a valid digital contact." and the sponsor's FAQ: "any mode
   that can exchange the required information is allowed, but FT8 cannot do it
   currently" (standard FT8 carries only grids and reports). FT4 and FT2 are
   the same kind of structured-message mode, so they are refused with it, as
   NY4I ruled for the QSO parties (issues 88 and 122, 2026-11-19: "specifically
   NOT FT8, FT4 or FT2"): the class states the digital submodes it ALLOWS. *)
function TContestNewJerseyQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   case aMode of
      CW, Phone, FM:
         begin
         Result := True;
         end;
      Digital:
         begin
         Result := DigitalSubmodeAllowed(aExtMode, EVERY_SUBMODE - FT_SUBMODES);
         end;
      else
         begin
         Result := False;
         end;
      end;
end;

function TContestNewJerseyQP.CQExchangeDefault(const aStation: TStationContext): string;
var
   my: TMyStationExchange;
begin
   my := Default(TMyStationExchange);
   my.MyState := aStation.MyState;
   Result := ' 5NN ' + SentStateOrDX(my);
end;

function TContestNewJerseyQP.HasDXMultiplier: boolean;
begin
   Result := False;
end;

function TContestNewJerseyQP.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestNewJerseyQP.HasPrefixMultiplier: boolean;
begin
   Result := False;
end;

function TContestNewJerseyQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestNewJerseyQP.ADIFCountyState(const aQso: ContestExchange): string;
begin
   if UpperCase(ADIFPartyQTHKey(aQso)) = 'NF' then
      begin
      Result := 'NL';
      end
   else
      begin
      Result := inherited ADIFCountyState(aQso);
      end;
end;

function TContestNewJerseyQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestNewJerseyQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_NJ';
end;

(* "'Self spotting' is allowed & encouraged as is 'assisted'."
   (NJ-QSO-PARTY-Rules.txt) *)
function TContestNewJerseyQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestNewJerseyQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestNewJerseyQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestNewJerseyQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. Blank: the entry categories name no
   mode, but the sponsor's Cabrillo guide gives CATEGORY-MODE examples "SSB,
   CW, DIGI" (docs/ContestRules/QSOParties/NewJersey), so it cannot be told
   whether the log is one mixed category. *)
function TContestNewJerseyQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContestById(NJ_QSO_PARTY_CONTEST_ID, TContestNewJerseyQP);

end.
