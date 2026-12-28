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

(* THE BARTG SPRINT SERIES -- the rules the January Sprint
  (uContestBARTGSprint), the Sprint75 (uContestBARTGSprint75) and the Sprint
  PSK63 (uContestBARTGPSK63) share. A FAMILY, on the evidence of the
  sponsor's three texts (docs/ContestRules/BARTG/bartg-sprint-rules-2025-v3,
  bartg-sprint75-rules-2026-v1, bartg-psk63-rules-2025-v3): compared line by
  line (2026-12-28, issue 466), bands, exchange, points, multipliers,
  continents, scoring and log submission are the same words. What differs is
  the MODE, the DATE and the entry classes; each contest states its own mode,
  date and names, and nothing below may ask which of the three it is.

    * bands -- "80m, 40m, 20m, 15m & 10m".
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
      "QSO points x multipliers x continents" -- as the BARTG HF contest
      (BonusPoints; the leaf uBARTGRules is shared with it).

  NOT BUILT, on purpose: the frequency limits and the 14100 kHz beacon rule
  -- see uContestBARTGRTTY's header; the reasons are the same.

  THE CABRILLO QSO COLUMNS (serial only) are DXLog.net's as well
  (CABRILLO_LINE in BARTG_S, BARTG_S75 and BARTG_PSK63); they are NOT
  verified against the sponsor's robot.

  THE CQ WORD in the Digital messages is TEST: the rules name none. *)
unit uContestBARTGSprintBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

type
   TContestBARTGSprintBase = class(TContestBase)
   protected
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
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
      function RunsInMode(aMode: ModeType): boolean; override;
      (* NO DefaultSignalReport: "No RST to be sent", so, as WRT and the NAQP
         RTTY, the series states none (uTestOperatorCQMemory.
         Test_OnlyTheRTTYContestsReport599 is the exact set). *)
   public
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE DIGITAL MESSAGES -- the serial twice, no report. *)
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
   end;

implementation

uses
   uDigitalContestMessages,
   uBARTGRules,
   uExchangeFields,
   uCabrilloExchange;

procedure TContestBARTGSprintBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 1;
end;

function TContestBARTGSprintBase.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in BARTG_BANDS;
end;

function TContestBARTGSprintBase.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = Digital;
end;

function TContestBARTGSprintBase.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestBARTGSprintBase.GetSubmissionEmail: string;
begin
   (* Submitted to the RSGB robot -- no e-mail address in the rules. *)
   Result := '';
end;

function TContestBARTGSprintBase.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestBARTGSprintBase.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

(* No exchange kind is "a serial alone"; the RST-and-serial kind is the one
   whose parser takes it. *)
function TContestBARTGSprintBase.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestBARTGSprintBase.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumber;
end;

function TContestBARTGSprintBase.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

procedure TContestBARTGSprintBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
end;

function TContestBARTGSprintBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentQSONumber(aMy, aQso, aCtx);
end;

function TContestBARTGSprintBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedQSONumber(aMy, aQso, aCtx);
end;

function TContestBARTGSprintBase.GetFlags: TContestFlags;
begin
   (* Points once per band; multipliers once in the contest (no
      cfMultByBand); one mode only, so not by mode. *)
   Result := [cfQSOByBand];
end;

function TContestBARTGSprintBase.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

procedure TContestBARTGSprintBase.DescribeSession(const aStation: TStationContext;
                                                  aSession: TSessionDefaults);
begin
   aSession.Mode := Digital;
end;

(* The serial twice and NO report: "No RST to be sent". The CQ word is
   TEST: the rules name none. *)
procedure TContestBARTGSprintBase.DescribeDigitalMessages(const aStation: TStationContext;
                                                          aSession: TSessionDefaults);
begin
   StateDigitalMessages(aSession, 'TEST', '', ['#'], ['NR']);
end;

function TContestBARTGSprintBase.HasDXMultiplier: boolean;
begin
   Result := True;
end;

function TContestBARTGSprintBase.DXMultiplierKey(const aQso: ContestExchange;
                                                 out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* "All DXCC countries" -- the ARRL list. *)
function TContestBARTGSprintBase.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;

function TContestBARTGSprintBase.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestBARTGSprintBase.PrefixMultiplierKey(const aQso: ContestExchange;
                                                     out aKey: PrefixMultiplierString): boolean;
begin
   Result := BARTGCallAreaKey(aQso, aKey);
end;

function TContestBARTGSprintBase.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestBARTGSprintBase.BonusPoints(const aTotals: TScoreTotals;
                                             aView: TLoggedQSOView): longint;
begin
   Result := inherited BonusPoints(aTotals, aView) +
             BARTGContinentBonus(CombineScore(aTotals),
                                 BARTGContinentsWorked(aView, IsCreditedContact));
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial, the country and the call area. *)
function TContestBARTGSprintBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestBARTGSprintBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
