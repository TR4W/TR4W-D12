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

(* THE NRAU-BALTIC CONTEST -- what the CW and SSB runnings share.

  A FAMILY BASE BY NY4I's RULING, 2026-10-01 -- in his words, "a NRAU_Baltic
  base class then the derived SSB and CW respectively." And on why a base for two runnings
  that differ only in mode: "There do not seem to be many differences except
  the mode but that makes it flexible in case they ever decide to change
  points per mode." So the CONTEST lives here and each mode class states only
  its identity -- the shape docs/CONTEST_OWNERSHIP_DESIGN.md 1.5 gives every
  two-mode pair under this ruling.

  The two ContestsArray rows, verbatim -- identical but for the friendly name
  and the WA7BNM id, which bf395987 un-shifted (220 CW, 222 SSB, verified on
  contestcalendar.com):

   NRAU-BALTIC-CW:  Email: '';  DF: 'nrau';  WA7BNM: 220;  QRZRUID: 0;
     Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
     DM: DomesticFile;  P: 0;  AE: RSTQSONumberAndDomesticQTHExchange;
     XM: NoDXMults;  QP: TwoPointsPerQSO;  ADIFName: '';  CABName: '';
     FriendlyName: 'NRAU-Baltic Contest, CW'
   NRAU-BALTIC-SSB: the same, WA7BNM: 222,
     FriendlyName: 'NRAU-Baltic Contest, SSB'

  THE SHARED FIELDS ARE STATED HERE; the four that differ (display, Cabrillo
  and ADIF names, WA7BNM id, friendly name) are stated by each mode class.

  SCORING IS TwoPointsPerQSO, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree):

      TwoPointsPerQSO: RXData.QSOPoints := 2;

  -- two on every mode, digital and FM included. Written as FixedModePoints
  with three equal numbers so that "change points per mode" is a change of
  numbers here, or an override in one mode class, and nothing else.

  SET-UP IS THE FAMILY'S (M7a): FCONTEST's arm and LOGCFG's CQ exchange
  (' 5NN # ' + MY STATE) named both runnings together, so this base holds
  them once, as DescribeSession and CQExchangeDefault. uNewContest's
  province prompt moves at M9. EXCHANGE PARSING IS NOT MOVED (M5); EXPORT IS THE BASE'S
  DEFAULT (M4), the shared RSTQSONumberAndDomesticQTHExchange arm. *)
unit uContestNRAUBalticBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

type
   TContestNRAUBalticBase = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. The rows' shared fields. *)
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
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

      (* THE FLAG SET IS THE FAMILY'S RULE -- both modes run under one set
         of rules, so it is stated once, here (M10 S5). See
         TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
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
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestFixedPoints,
   uTR4WStrings;

procedure TContestNRAUBalticBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 2, 2, 2);
end;

function TContestNRAUBalticBase.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestNRAUBalticBase.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestNRAUBalticBase.GetDomesticFileName: string;
begin
   Result := 'nrau';
end;

function TContestNRAUBalticBase.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestNRAUBalticBase.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndDomesticQTHExchange;
end;

function TContestNRAUBalticBase.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestNRAUBalticBase.ParseReceivedExchangeFormat(const aText: string;
                                                            aParsers: TExchangeParsers;
                                                            var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndDomesticQTH(aText, aExch);
end;

function TContestNRAUBalticBase.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestNRAUBalticBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumberState(aMy, aQso);
end;

procedure TContestNRAUBalticBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.State;
end;

function TContestNRAUBalticBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberState(aMy, aQso, aCtx);
end;

function TContestNRAUBalticBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                            const aQso: ContestExchange;
                                                            const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberQTH(aMy, aQso, aCtx);
end;

function TContestNRAUBalticBase.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestNRAUBalticBase.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named NRAUBALTICCW, NRAUBALTICSSB, one contest in two
   modes, so the family base holds it once. *)
procedure TContestNRAUBalticBase.DescribeSession(const aStation: TStationContext;
                                                 aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
   aSession.AddDomesticCountry('ES');
   aSession.AddDomesticCountry('JW');
   aSession.AddDomesticCountry('JX');
   aSession.AddDomesticCountry('LA');
   aSession.AddDomesticCountry('LY');
   aSession.AddDomesticCountry('OH');
   aSession.AddDomesticCountry('OH0');
   aSession.AddDomesticCountry('OX');
   aSession.AddDomesticCountry('OY');
   aSession.AddDomesticCountry('OZ');
   aSession.AddDomesticCountry('SM');
   aSession.AddDomesticCountry('TF');
   aSession.AddDomesticCountry('YL');
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestNRAUBalticBase.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN # ' + aStation.MyState;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   NRAUBALTICCW and NRAUBALTICSSB ran the same arms; they are
   one family under one rule, so the prompts are the family's. *)
procedure TContestNRAUBalticBase.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURPROVINCEID, ncfMyState);
end;


(* THE NRAU-BALTIC LOOKS ITS DOMESTIC QTH UP IN ITS DOMESTIC FILE, in both
   modes -- M11 S6 part 1b, 2026-10-14. Once, on the family base, where
   the trait already was. See TContestBase.UsesDomesticFile. *)
function TContestNRAUBalticBase.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestNRAUBalticBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestNRAUBalticBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
