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

(* THE MAKROTHEN RTTY CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 159;  QRZRUID: 515;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: GridInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: GridExchange;
   XM: NoDXMults;  QP: MakrothenQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'Makrothen RTTY Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'MAKROTHEN-RTTY'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: THE SPONSOR'S RULE since 2026-12-14 (NY4I; rules.txt) -- see
  CalculateQSOPoints. 100 for a station in our own four-character square on
  every band; otherwise the distance between the squares' centres on a
  6378.16 km sphere, floored, times 1.5 on 40 m and 2 on 80 m, floored.
  No MY GRID, or no grid received, 0. (The legacy arm transcribed at M7b
  measured LOGGRID's ellipsoid and rounded; on the sponsor's own worked
  example, CM87 -> EL49, it gave 3087 / 4630 / 6174 where the rules give
  3084 / 4626 / 6168, and a six-character grid moved it further.)

  THE EXCHANGE is the first four characters of MY GRID, once (rules.txt).
  The RTTY messages repeat it, as they do every element of every contest's.

  DESIGN Q37 STILL HOLDS: a text that is not a grid (uGridShape's
  FourCharacterGridSquareOf, the IsGoodLookingGrid rule) is never measured
  and scores 0, and the grid exchange parsers refuse one when typed. *)
unit uContestMakrothen;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* The sponsor's sphere: "radius 6378.16 km" (rules.txt, "Distance
      Calculation"). *)
   MAKROTHEN_EARTH_RADIUS_KM = 6378.16;

type
   TContestMakrothen = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
   public
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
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
      function GetReceivesGridSquareExchange: boolean; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      (* THE DIGITAL (RTTY) MESSAGES -- issue 464; see uDigitalContestMessages. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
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
      (* NOTHING FILLS THE RECEIVED GRID -- see
         TContestBase.ExchangeMayBePrefilledFromOutside. *)
      function ExchangeMayBePrefilledFromOutside: boolean; override;
      function ExchangeMayBePrefilledFromThisLog: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uGridDistance,   (* GridSphericalCosineKm -- the sponsor's distance *)
   uGridShape,      (* FourCharacterGridSquareOf *)
   uDigitalContestMessages,
   SysUtils,
   uTR4WStrings;

(* THE SPONSOR'S RULE (rules.txt, "QSO Points" and "Distance Calculation";
   NY4I 2026-12-14), replacing the legacy arm transcribed at M7b, which
   measured LOGGRID.GetDistanceBetweenGrids (an ellipsoid, from a
   sub-square padded 'LL') and ROUNDED: the sponsor's CM87 -> EL49 example
   is 3084 / 4626 / 6168, and the legacy arm did not give it.

   Step 1: the distance between the squares' centres on the sponsor's
   sphere (uGridDistance.GridSphericalCosineKm), rounded DOWN. Step 2: 40 m
   times 1.5, 80 m times 2.0, rounded DOWN -- in integers, so no floating
   error reaches the second floor. The same square is 100 on every band,
   with no band factor. No MY GRID, or a received text that is no grid
   (Q37), scores 0 -- and two missing grids are never "the same square". *)
procedure TContestMakrothen.CalculateQSOPoints(var aQso: ContestExchange);
var
   mySquare, theirSquare: string;
   kilometres: integer;
begin
   aQso.QSOPoints := 0;

   mySquare := FourCharacterGridSquareOf(Station.MyGrid);
   theirSquare := FourCharacterGridSquareOf(aQso.DomesticQTH);
   if (mySquare = '') or (theirSquare = '') then
      begin
      Exit;
      end;

   if mySquare = theirSquare then
      begin
      aQso.QSOPoints := 100;
      Exit;
      end;

   (* Trunc is the floor here: a distance is never negative. *)
   kilometres := Trunc(GridSphericalCosineKm(mySquare, theirSquare,
                                             MAKROTHEN_EARTH_RADIUS_KM));
   case aQso.Band of
      Band80:
         begin
         kilometres := kilometres * 2;
         end;
      Band40:
         begin
         kilometres := (kilometres * 3) div 2;
         end;
   end;
   aQso.QSOPoints := kilometres;
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it. RTTY, the
   mode the contest is named for. *)
function TContestMakrothen.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

function TContestMakrothen.GetDisplayName: string;
begin
   Result := 'Makrothen RTTY Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row MAKROTHEN-RTTY: status candidate; rules
   https://www.pl259.org/makrothen/makrothen-rules/; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestMakrothen.GetSchedule: string;
begin
   Result := '2nd Saturday of October at 00:00 UTC for 8h; ' +
             '2nd Saturday of October at 16:00 UTC for 8h; ' +
             '2nd Saturday of October +1d at 08:00 UTC for 8h';
end;

function TContestMakrothen.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'MAKROTHEN-RTTY';
end;

function TContestMakrothen.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'MAKROTHEN-RTTY';
end;

function TContestMakrothen.GetWA7BNMId: integer;
begin
   Result := 159;
end;

function TContestMakrothen.GetQRZRUId: integer;
begin
   Result := 515;
end;

function TContestMakrothen.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestMakrothen.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestMakrothen.GetFriendlyName: string;
begin
   Result := 'Makrothen RTTY Contest';
end;

function TContestMakrothen.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := GridInitialExchange;
end;

function TContestMakrothen.GetExchangeKind: ExchangeType;
begin
   Result := GridExchange;
end;

function TContestMakrothen.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQTH;
end;

function TContestMakrothen.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseGrid(aText, aExch);
end;

function TContestMakrothen.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

(* THE SPONSOR'S RULE (rules.txt): "Log what you copy ... Do not fill in or
   correct locators from a callbook, QRZ, a call history file or any other
   source". *)
function TContestMakrothen.ExchangeMayBePrefilledFromOutside: boolean;
begin
   Result := False;
end;

(* The rules do not name the station's earlier contact in this log; NY4I turned
   it off as well (2026-12-26), so each grid is copied off the air. *)
function TContestMakrothen.ExchangeMayBePrefilledFromThisLog: boolean;
begin
   Result := False;
end;

function TContestMakrothen.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestMakrothen.GetADIFSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange): string;
begin
   Result := ADIFSentGrid(aMy, aQso);
end;

procedure TContestMakrothen.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Grid;
end;

function TContestMakrothen.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentGrid(aMy, aQso, aCtx);
end;

function TContestMakrothen.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedGrid(aMy, aQso, aCtx);
end;

function TContestMakrothen.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestMakrothen.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestMakrothen.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* LogCfg.tSetupExchangeNumbers' arm for this contest, moved here as it
   stood (M7b batch 2). See TContestBase.CQExchangeDefault. *)
function TContestMakrothen.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := EXCHANGE_MESSAGE;
end;

(* MAKROTHEN RTTY (issue 464, 2026-12-14): the four-character grid and
  no report. StateDigitalMessages repeats each element for copy; the exchange
  is one grid. The CQ word is MAK (NY4I, 2026-12-14);
  the sponsor's rules are docs/ContestRules/Makrothen/rules.txt. *)
procedure TContestMakrothen.DescribeDigitalMessages(const aStation: TStationContext;
                                                    aSession: TSessionDefaults);
begin
   StateDigitalMessages(aSession, 'MAK', '', [UpperCase(Copy(aStation.MyGrid, 1, 4))],
                        ['GRID']);
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, RTC,
   STEWPERRY, TESLA, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestMakrothen.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestMakrothen.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestMakrothen.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

initialization
   RegisterContest(MAKROTHEN, TContestMakrothen);

end.
