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

(* THE STEW PERRY TOPBAND DISTANCE CHALLENGE.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 207;  QRZRUID: 46;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndOrGridExchange;
   XM: NoDXMults;  QP: StewPerryQSOPointMethod;
   ADIFName: 'STEW-PERRY';  CABName: '';
   FriendlyName: 'Stew Perry Topband Challenge'

  Blank CABName resolves to the enum's spelling, 'STEW-PERRY'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING -- THE SPONSOR'S RULES (Boring Amateur Radio Club, "Stew Perry
  TBDC Rules", kkn.net/stew/stew_rules.html, revision 2025-05-31; NY4I
  ruling 2026-12-14):

    "QSO Points: ... computed by taking the distance between the centers of
    the two grid squares. Count a minimum of one point per QSO and an
    additional point for every 500 kilometers distance. For example, a QSO
    with a station 1750 kilometers away will count for 4 QSO points."

    "Score: Final score equals the total number of QSO points. ... Stations
    running more than five watts, but no more than 100 watts multiply their
    score by 1.5. Stations running ... five watts or less multiply their
    score by three."

  So a QSO is 1 + (km div 500), the km the great-circle distance between the
  two SQUARE CENTRES (uGridDistance.GridSphericalCosineKm on the default
  sphere, DEFAULT_GRID_SPHERE_RADIUS_KM -- the rules name no radius), floored
  to whole km. Without both grids, or with a text that is not a grid
  (Q37), the distance is 0 and the QSO is 1.

  THE POWER FACTOR IS ON THE FINAL SCORE, NOT ON EACH QSO (until 2026-12-14
  each QSO was multiplied, a LOW QSO rounded on its own): CombineWithout-
  Multipliers multiplies the total, Station.MyPower (CATEGORY-POWER) -- QRP
  x3, LOW x1.5. The rules are silent on a LOW total that comes to .5: it is
  rounded DOWN ((total * 3) div 2).

  NOT COMPUTED: "QSO Points are multiplied by 2X if you work a low power
  station and 4X for working a QRP station. This is done based upon received
  logs" -- the exchange (a grid) does not carry the other station's power,
  so the log checker alone can apply it.

  SET-UP: the contest name 'STEW-PERRY', the CQ and S&P exchanges as MY
  GRID, 160 m. *)
unit uContestStewPerry;

{$I tr4w.inc}

interface

uses
   VC, uContestBase, uSettingsModel;

(* THE SPONSOR'S QSO POINTS for a distance in whole km: 1 + km div 500
   (1750 km is 4). *)
function StewPerryPointsForDistance(aKm: longint): integer;

(* THE QSO POINTS between two grids -- the square centres on the default
   sphere, floored to whole km. *)
function StewPerryQSOPoints(const aMyGrid, aTheirGrid: string): integer;

(* THE FINAL SCORE: the QSO-point total times the entrant's power factor --
   QRP x3, LOW x1.5 rounded down, otherwise x1. *)
function StewPerryPowerScaledScore(aTotal: longint; aPower: tCategoryPower): longint;

type
   TContestStewPerry = class(TContestBase)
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
      function GetReceivesGridSquareExchange: boolean; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
      (* THE POWER FACTOR ON THE FINAL SCORE -- see the header. *)
      function CombineWithoutMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesGridSquare: boolean; override;
   public
      (* MAY AN EXCHANGE WORD BE A GRID? -- see
         TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). *)
      function ExchangeTextMayHoldGridSquare: boolean; override;
   public
      (* WHAT THE RECEIVED EXCHANGE REQUIRES -- see
         TContestBase.ParseReceivedExchange and RequireReceivedGrid (Q115). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* A GRID WORD IS NEVER A CALL -- see TContestBase.MayBeACallsign. *)
      function MayBeACallsign(const aWord: string): boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uGridDistance,   (* GridSphericalCosineKm -- the sponsor's centre-to-centre distance *)
   (* IsGoodLookingGrid -- a grid word is not a call (Q115). *)
   uGridShape,
   uTR4WStrings;

function StewPerryPointsForDistance(aKm: longint): integer;
begin
   Result := 1 + (aKm div 500);
end;

function StewPerryQSOPoints(const aMyGrid, aTheirGrid: string): integer;
var
   km: longint;
begin
   (* A text that is not a grid measures 0 (GridSphericalCosineKm), so a QSO
      without both grids is the rule's minimum, 1. *)
   km := Trunc(GridSphericalCosineKm(aMyGrid, aTheirGrid,
                                     DEFAULT_GRID_SPHERE_RADIUS_KM));
   Result := StewPerryPointsForDistance(km);
end;

function StewPerryPowerScaledScore(aTotal: longint; aPower: tCategoryPower): longint;
begin
   case aPower of
      cpQRP:
         begin
         Result := aTotal * 3;
         end;
      cpLOW:
         begin
         (* x1.5 -- the rules are silent on a .5; rounded DOWN. *)
         Result := (aTotal * 3) div 2;
         end;
      else
         begin
         Result := aTotal;
         end;
   end;
end;

(* THE SPONSOR'S QSO POINTS -- see the header. No power factor here: the
   power multiplies the final score (CombineWithoutMultipliers). *)
procedure TContestStewPerry.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := StewPerryQSOPoints(Station.MyGrid, string(aQso.DomesticQTH));
end;

function TContestStewPerry.CombineWithoutMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := StewPerryPowerScaledScore(ContestPoints(aTotals), Station.MyPower);
end;

function TContestStewPerry.GetDisplayName: string;
begin
   Result := 'Stew Perry Topband Challenge';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row STEW-PERRY: status candidate; rules
   https://www.kkn.net/stew/stew_rules.html; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestStewPerry.GetSchedule: string;
begin
   Result := '2nd Saturday of March at 15:00 UTC for 24h; ' +
             '3rd Saturday of June at 15:00 UTC for 24h; ' +
             '3rd Saturday of October at 15:00 UTC for 24h; ' +
             '4th Saturday of December at 15:00 UTC for 24h';
end;

function TContestStewPerry.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'STEW-PERRY';
end;

function TContestStewPerry.GetADIFContestId: string;
begin
   Result := 'STEW-PERRY';
end;

function TContestStewPerry.GetWA7BNMId: integer;
begin
   Result := 207;
end;

function TContestStewPerry.GetQRZRUId: integer;
begin
   Result := 46;
end;

function TContestStewPerry.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestStewPerry.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestStewPerry.GetFriendlyName: string;
begin
   Result := 'Stew Perry Topband Challenge';
end;

function TContestStewPerry.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestStewPerry.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndOrGridExchange;
end;

function TContestStewPerry.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestStewPerry.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndOrGrid(aText, aExch);
end;

function TContestStewPerry.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

(* THE GRID IS REQUIRED, THE SIGNAL REPORT OPTIONAL -- Q115 (NY4I,
   2026-10-18: "The contest class should be stating what is required.").
   The sponsor's rule, kkn.net/stew/stew_rules.html: "Exchange: Four
   character grid square (i.e. CN85). RST is optional." So a signal report
   alone is refused; a grid alone is taken, the RST defaulting as it always
   has. A word that is neither is the format's refusal (LOGSTUFF's
   RST-and/or-grid parse). CalculateQSOPoints' one point for a QSO with no
   grid is therefore unreachable from typed entry; an import can still carry
   one (Q116). *)
function TContestStewPerry.ParseReceivedExchange(const aText: string;
                                                 const aSession: TReceivedExchangeSession;
                                                 var aExch: ContestExchange;
                                                 out aErrorMessage: string): boolean;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   Result := RequireReceivedGrid(Result, aExch, aErrorMessage);
end;

(* A WORD THAT IS A GRID SQUARE IS THE GRID -- Q115. Without this a
   six-character grid ('FN31PR') has a call's shape, the call window took it
   as the worked station's call, and '599 FN31PR' logged a QSO with the call
   FN31PR and no grid. *)
function TContestStewPerry.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not IsGoodLookingGrid(aWord);
end;

function TContestStewPerry.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestStewPerry.GetADIFSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTGrid(aMy, aQso);
end;

procedure TContestStewPerry.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Grid;
end;

function TContestStewPerry.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTGrid(aMy, aQso, aCtx);
end;

function TContestStewPerry.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTH(aMy, aQso, aCtx);
end;

function TContestStewPerry.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestStewPerry.GetFlags: TContestFlags;
begin
   Result := [];
end;

function TContestStewPerry.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b batch 2, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestStewPerry.DescribeSession(const aStation: TStationContext;
                                            aSession: TSessionDefaults);
begin
   aSession.ContestName := 'STEW-PERRY';
   aSession.CQExchangeCW := ' ' + aStation.MyGrid;
   aSession.SPExchangeCW := aStation.MyGrid;
   aSession.Band := Band160;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN,
   RTC, TESLA, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestStewPerry.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received grid. *)
function TContestStewPerry.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestStewPerry.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   CW: the Stew Perry Topband Challenge is a CW event (no rules on file;
   NY4I may veto). *)
function TContestStewPerry.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(STEWPERRY, TContestStewPerry);

end.
