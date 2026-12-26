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

(* THE TESLA MEMORIAL HF CW CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 566;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTQSONumberAndGridSquareExchange;
   XM: NoDXMults;  QP: TeslaQSOPointMethod;
   ADIFName: '';  CABName: 'HF-TESLA';
   FriendlyName: 'TESLA Memorial HF CW Contest'

  A blank ADIFName resolves to the enum's spelling, 'HF-TESLA'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING -- THE SPONSOR'S RULES (radiosport.yu1srs.org.rs, HF Tesla
  Memorial, "VII. Points", read 2026-12-14): "Points are calculated based on
  the distance between the centers of the middle of QTH grids: UP to 600 km
  = 10 points, 601 - 1200 km = 13, 1201 - 1800 km = 16, 1801 - 2400 km = 20,
  2401 - 3600 km = 24, 3600 - 4800 km = 28, 4801 - 6000 km = 32, 6001 - 7200
  km = 36, 7201 - 8400 km = 40, above 8401 km = 45". Total score: sum of
  points.

  The distance is between the two SQUARE CENTRES on the default sphere
  (uGridDistance.GridSphericalCosineKm, DEFAULT_GRID_SPHERE_RADIUS_KM -- the
  rules name no radius; NY4I 2026-12-14), rounded to the nearest km, and the
  tiers read whole km. NOT STATED BY THE SPONSOR, AND SO A READING: the
  rounding (to the nearest km, as this contest always rounded). The text
  lists 3600 km in two tiers ("2401 - 3600" and "3600 - 4800"); NY4I
  (2026-12-14) rules the second is a typo for "3601 - 4800", as the rest of
  the table implies, so 3600 km is 24 and 3601 km is 28. Until 2026-12-14 the
  distance was LOGGRID's ellipsoid from an 'LL'-padded sub-square, rounded
  to the nearest km, on the operator's RADIUS OF EARTH.

  ONE LINE OF THE ARM IS NOT HERE, ON PURPOSE: it ended in
  LOGWIND.DisplayTotalScore, a repaint of the main window's score panel
  from inside the scoring routine. That is display, not a rule; a class
  may not reach the display layer, and every path that logs a QSO repaints
  the score after it is scored. Nothing the program records depends on it.

  A text that is not a grid (design Q37) measures 0 km: 10 points, the
  zero distance it always scored. *)
unit uContestTesla;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

(* THE SPONSOR'S TIER for a distance in whole km -- see the header. *)
function TeslaPointsForDistance(aKm: longint): integer;

(* THE QSO POINTS between two grids: the square centres on the default
   sphere, rounded to the nearest km, through TeslaPointsForDistance. A text that
   is not a grid measures 0 (10 points), as it always scored. *)
function TeslaQSOPoints(const aMyGrid, aTheirGrid: string): integer;

type
   TContestTesla = class(TContestBase)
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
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
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uGridDistance,   (* GridSphericalCosineKm -- the sponsor's centre-to-centre distance *)
   uTR4WStrings;

function TeslaPointsForDistance(aKm: longint): integer;
begin
   if aKm <= 600 then
      begin
      Result := 10;
      end
   else if aKm <= 1200 then
      begin
      Result := 13;
      end
   else if aKm <= 1800 then
      begin
      Result := 16;
      end
   else if aKm <= 2400 then
      begin
      Result := 20;
      end
   else if aKm <= 3600 then
      begin
      Result := 24;
      end
   else if aKm <= 4800 then
      begin
      Result := 28;
      end
   else if aKm <= 6000 then
      begin
      Result := 32;
      end
   else if aKm <= 7200 then
      begin
      Result := 36;
      end
   else if aKm <= 8400 then
      begin
      Result := 40;
      end
   else
      begin
      Result := 45;
      end;
end;

function TeslaQSOPoints(const aMyGrid, aTheirGrid: string): integer;
begin
   Result := TeslaPointsForDistance(Round(GridSphericalCosineKm(aMyGrid, aTheirGrid,
                                                                DEFAULT_GRID_SPHERE_RADIUS_KM)));
end;

procedure TContestTesla.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := TeslaQSOPoints(Station.MyGrid, string(aQso.DomesticQTH));
end;

function TContestTesla.GetDisplayName: string;
begin
   Result := 'TESLA Memorial HF CW Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row HF-TESLA: status candidate; rules
   https://www.radiosport.yu1srs.org.rs/HFTeslaMemorial/index.php/rules;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestTesla.GetSchedule: string;
begin
   Result := '2nd Saturday of March at 18:00 UTC for 12h';
end;

function TContestTesla.GetCabrilloName: string;
begin
   Result := 'HF-TESLA';
end;

function TContestTesla.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'HF-TESLA';
end;

function TContestTesla.GetWA7BNMId: integer;
begin
   Result := 566;
end;

function TContestTesla.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestTesla.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestTesla.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestTesla.GetFriendlyName: string;
begin
   Result := 'TESLA Memorial HF CW Contest';
end;

function TContestTesla.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestTesla.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndGridSquareExchange;
end;

function TContestTesla.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestTesla.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndGridSquare(aText, aExch);
end;

function TContestTesla.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestTesla.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestTesla.GetADIFSentExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumberGrid(aMy, aQso);
end;

procedure TContestTesla.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.Grid;
end;

function TContestTesla.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberGrid(aMy, aQso, aCtx);
end;

function TContestTesla.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberGrid(aMy, aQso, aCtx);
end;

function TContestTesla.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestTesla.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN,
   RTC, STEWPERRY, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestTesla.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and grid. *)
function TContestTesla.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestTesla.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   CW: the TESLA Memorial HF CW Contest, by its name. *)
function TContestTesla.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(TESLA, TContestTesla);

end.
