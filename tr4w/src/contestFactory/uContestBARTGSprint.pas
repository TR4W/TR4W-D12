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

(* THE BARTG JANUARY SPRINT CONTEST -- added 2026-12-14 (NY4I), registered
  by its id. WA7BNM id 230. The sponsor's rules are
  docs/ContestRules/BARTG/bartg-sprint-rules-2025-v3.txt (the PDF beside
  it is the original). Every rule below is quoted from that text.

  A SIBLING of the BARTG HF RTTY Contest (uContestBARTGRTTY), not a family:
  the exchange, the report and the multiplier scope differ. What the two
  state in the same words is the leaf uBARTGRules.

    * mode -- "RTTY only (use Cabrillo mode code RY in your log)".
    * bands -- "80m, 40m, 20m, 15m & 10m".
    * when -- "the fourth full weekend of January from 1200 UTC on the
      Saturday to 1159 UTC on the Sunday": 24 hours.
    * exchange -- "No RST to be sent to shorten the QSO" and "MESSAGE
      NUMBER: The number must be a three or four figure number starting at
      001 ... Example: G3XXX 156": the serial alone. The parser is the RST
      and serial one, which takes a serial alone (the RST then defaults and
      is not exported).
    * points -- "Each complete QSO scores one (1) point. Stations may be
      contacted once for points/multipliers on each band": cfQSOByBand.
    * multipliers -- "All DXCC countries and JA, W, VE and VK areas count as
      multipliers. Multipliers and call areas count only once in the
      contest regardless of band": the DX and prefix sheets, NOT by band.
    * continents -- "Continents count as a multiplier but only count once
      regardless of band. A maximum of six (6) continent multipliers" and
      "QSO points x multipliers x continents" -- as the HF contest
      (BonusPoints).

  NOT BUILT, on purpose: the frequency limits and the 14100 kHz beacon rule
  -- see uContestBARTGRTTY's header; the reasons are the same.

  CABRILLO CONTEST: BARTG-SPRINT -- WA7BNM's Cabrillo names (ref 230; the
  same name WA7BNM gives the Sprint 75 and the PSK63 Sprint, which TR4W
  does not carry). The Cabrillo specification's CONTEST list has no
  BARTG-SPRINT; ADIF 3.1.6's Contest_ID enumeration does, so it is the ADIF
  id too. The rules name none. The Cabrillo QSO columns (serial only) are
  NOT verified against the sponsor's robot.

  THE CQ WORD in the Digital messages is TEST: the rules name none. *)
unit uContestBARTGSprint;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* ITS ID -- stored data from the moment it is registered. *)
   BARTG_SPRINT_CONTEST_ID = 'BARTG-SPRINT';

type
   TContestBARTGSprint = class(TContestBase)
   protected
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
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* 1 point a QSO -- see the header. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      (* THE CABRILLO MODE COLUMN -- "use Cabrillo mode code RY in your log":
         every QSO UsesMode credits is RY
         (uContestBase.CabrilloModeCreditedRTTYAsRY). *)
      function CabrilloModeString(aMode: ModeType;
                                  aExtMode: ExtendedModeType): string; override;
      (* NO DefaultSignalReport: "No RST to be sent", so, as WRT and the NAQP
         RTTY, it states none (uTestOperatorCQMemory.
         Test_OnlyTheRTTYContestsReport599 is the exact set). *)
   public
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE DIGITAL (RTTY) MESSAGES -- the serial twice, no report. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); override;
   public
      (* THE MULTIPLIERS -- see the header. *)
      function HasDXMultiplier: boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
      function HasPrefixMultiplier: boolean; override;
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      function HasZoneMultiplier: boolean; override;
      (* THE CONTINENTS FACTOR -- see the header. *)
      function BonusPoints(const aTotals: TScoreTotals;
                           aView: TLoggedQSOView): longint; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uDigitalContestMessages,
   uBARTGRules,
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry;

procedure TContestBARTGSprint.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 1;
end;

function TContestBARTGSprint.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in BARTG_BANDS;
end;

function TContestBARTGSprint.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

function TContestBARTGSprint.CabrilloModeString(aMode: ModeType;
                                                aExtMode: ExtendedModeType): string;
begin
   Result := CabrilloModeCreditedRTTYAsRY(aMode, aExtMode);
end;

function TContestBARTGSprint.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = Digital;
end;

function TContestBARTGSprint.GetDisplayName: string;
begin
   Result := 'BARTG January Sprint Contest';
end;

(* "the fourth full weekend of January from 1200 UTC on the Saturday to
   1159 UTC on the Sunday". *)
function TContestBARTGSprint.GetSchedule: string;
begin
   Result := '4th full weekend of January at 12:00 UTC for 24h';
end;

function TContestBARTGSprint.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name -- see the header. *)
   Result := 'BARTG-SPRINT';
end;

function TContestBARTGSprint.GetADIFContestId: string;
begin
   (* ADIF 3.1.6's Contest_ID enumeration. *)
   Result := 'BARTG-SPRINT';
end;

function TContestBARTGSprint.GetWA7BNMId: integer;
begin
   Result := 230;
end;

function TContestBARTGSprint.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestBARTGSprint.GetSubmissionEmail: string;
begin
   (* Submitted to the RSGB robot -- no e-mail address in the rules. *)
   Result := '';
end;

function TContestBARTGSprint.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestBARTGSprint.GetFriendlyName: string;
begin
   Result := 'BARTG January Sprint Contest';
end;

function TContestBARTGSprint.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

(* No exchange kind is "a serial alone"; the RST-and-serial kind is the one
   whose parser takes it. *)
function TContestBARTGSprint.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestBARTGSprint.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumber;
end;

function TContestBARTGSprint.ParseReceivedExchangeFormat(const aText: string;
                                                         aParsers: TExchangeParsers;
                                                         var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

function TContestBARTGSprint.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange): string;
begin
   Result := ADIFSentQSONumber(aMy, aQso);
end;

procedure TContestBARTGSprint.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
end;

function TContestBARTGSprint.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentQSONumber(aMy, aQso, aCtx);
end;

function TContestBARTGSprint.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedQSONumber(aMy, aQso, aCtx);
end;

function TContestBARTGSprint.GetFlags: TContestFlags;
begin
   (* Points once per band; multipliers once in the contest (no
      cfMultByBand); RTTY only, not by mode. *)
   Result := [cfQSOByBand];
end;

function TContestBARTGSprint.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

procedure TContestBARTGSprint.DescribeSession(const aStation: TStationContext;
                                              aSession: TSessionDefaults);
begin
   aSession.Mode := Digital;
end;

(* The serial twice and NO report: "No RST to be sent". The CQ word is
   TEST: the rules name none. *)
procedure TContestBARTGSprint.DescribeDigitalMessages(const aStation: TStationContext;
                                                      aSession: TSessionDefaults);
begin
   StateDigitalMessages(aSession, 'TEST', '', ['#'], ['NR']);
end;

function TContestBARTGSprint.HasDXMultiplier: boolean;
begin
   Result := True;
end;

function TContestBARTGSprint.DXMultiplierKey(const aQso: ContestExchange;
                                             out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* "All DXCC countries" -- the ARRL list. *)
function TContestBARTGSprint.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

function TContestBARTGSprint.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestBARTGSprint.PrefixMultiplierKey(const aQso: ContestExchange;
                                                 out aKey: PrefixMultiplierString): boolean;
begin
   Result := BARTGCallAreaKey(aQso, aKey);
end;

function TContestBARTGSprint.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestBARTGSprint.BonusPoints(const aTotals: TScoreTotals;
                                         aView: TLoggedQSOView): longint;
begin
   Result := inherited BonusPoints(aTotals, aView) +
             BARTGContinentBonus(CombineScore(aTotals),
                                 BARTGContinentsWorked(aView, IsCreditedContact));
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial, the country and the call area. *)
function TContestBARTGSprint.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestBARTGSprint.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY: the sponsor's rules say RTTY only, and UsesMode credits RTTY alone. *)
function TContestBARTGSprint.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

initialization
   RegisterContestById(BARTG_SPRINT_CONTEST_ID, TContestBARTGSprint);

end.
