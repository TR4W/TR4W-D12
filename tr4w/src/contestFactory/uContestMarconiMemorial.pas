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

(* MARCONI MEMORIAL HF CONTEST -- MARCONI MEMORIAL.

  The ContestsArray row this class states, verbatim:

   Email: 'contest.marconi@arifano.it';  DF: '';  WA7BNM: 56;
   QRZRUID: 0;  Pxm: NoPrefixMults;  ZnM: NoZoneMults;
   AIE: NoInitialExchange;  DM: NoDomesticMults;  P: 0;
   AE: RSTQSONumberExchange;  XM: CQDXCC;  QP: OnePointPerQSO;
   ADIFName: '';  CABName: '';
   FriendlyName: 'Marconi Memorial HF Contest'

  SCORING IS OnePointPerQSO, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree):

      RXData.QSOPoints := 1;

  so the whole rule is FixedModePoints(Mode, 1, 1, 1) -- CW, phone, everything
  else. Digital scores the phone value, as the legacy arm does.

  NOTHING ELSE IN THE PROGRAM NAMES THIS CONTEST. This finds only the
  enum and its ContestsArray row, so this class is the whole of what it
  owns:
      rg -i -w MARCONIMEMORIAL tr4w/src

  THE CABRILLO CONTEST: NAME IS WA7BNM'S MMC-HF-CW SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  BLANK CABName, FriendlyName AND ADIFName ALL MEAN "THE ENUM'S SPELLING";
  the getters below state the value each resolves to, never the empty
  string. ADIFName joined the other two at M1 (2026-10-01): a blank one
  was always exported as the enum's spelling, and the id is now what
  export writes, so import matches it.

  EXCHANGE PARSING IS NOT MOVED (M5). EXPORT IS THE CLASS'S, THROUGH HELPERS
  (M11 S9b, S9c): the contest has no export rule of its own, so it states its
  ADIF STX_STRING and its two Cabrillo columns by calling the named helpers
  its exchange uses (uADIFExchange, uCabrilloExchange). *)
unit uContestMarconiMemorial;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestMarconiMemorial = class(TContestBase)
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
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry, uContestFixedPoints;

procedure TContestMarconiMemorial.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestMarconiMemorial.GetDisplayName: string;
begin
   Result := 'Marconi Memorial HF Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row MARCONI MEMORIAL: status candidate; rules
   https://www.arifano.it/contest_marconi.html; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestMarconiMemorial.GetSchedule: string;
begin
   Result := '1st Saturday of July at 14:00 UTC for 24h';
end;

function TContestMarconiMemorial.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 56), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'MARCONI MEMORIAL', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'MMC-HF-CW';
end;

function TContestMarconiMemorial.GetADIFContestId: string;
begin
   (* WHAT TR4W'S ADIF EXPORT WRITES, AND SO WHAT ITS IMPORT MATCHES. The
      row's ADIFName is blank, and export has always written the enum's own
      spelling in its place; this states that id. It was '' until M1
      (2026-10-01), which is why a file TR4W exported for this contest
      never re-imported to it (inventory D9). See
      TContestBase.GetADIFContestId. *)
   Result := 'MARCONI MEMORIAL';
end;

function TContestMarconiMemorial.GetWA7BNMId: integer;
begin
   Result := 56;
end;

function TContestMarconiMemorial.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestMarconiMemorial.GetSubmissionEmail: string;
begin
   Result := 'contest.marconi@arifano.it';
end;

function TContestMarconiMemorial.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestMarconiMemorial.GetFriendlyName: string;
begin
   Result := 'Marconi Memorial HF Contest';
end;

function TContestMarconiMemorial.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestMarconiMemorial.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestMarconiMemorial.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestMarconiMemorial.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

procedure TContestMarconiMemorial.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTQSONumber;
end;

function TContestMarconiMemorial.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumber(aMy, aQso);
end;

procedure TContestMarconiMemorial.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
end;

function TContestMarconiMemorial.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestMarconiMemorial.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestMarconiMemorial.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestMarconiMemorial.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- this is not a US state QSO party. *)
   Result := False;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCC`) until the kind was deleted. *)
function TContestMarconiMemorial.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's CQDXCC. *)
function TContestMarconiMemorial.DXMultiplierKey(const aQso: ContestExchange;
                                                 out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestMarconiMemorial.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestMarconiMemorial.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. CW: the sponsor's Cabrillo name is
   MMC-HF-CW (WA7BNM). *)
function TContestMarconiMemorial.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(MARCONIMEMORIAL, TContestMarconiMemorial);

end.
