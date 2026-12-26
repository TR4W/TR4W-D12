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

(* THE EUROPEAN VHF CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0000;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTQSONumberAndGridSquareExchange;
   XM: NoDXMults;  QP: EuropeanVHFQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: ''

  Blank CABName, ADIFName and FriendlyName resolve to the enum's spelling, 'EUROPEAN VHF'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: EuropeanVHFQSOPointMethod -- the distance from our grid to the
  QSO's domestic QTH (its whole QTH when the session's contest name is
  'EURASIA', an event with no ContestType of its own -- inventory D7, design
  Q8; the name arrives as TStationContext.ContestName, M7b). A 9A station's
  points are then multiplied by band: 5 on 432, 10 on 1296, 20 on 2304, 30
  on 3456/5760/10G, 100 on 24G (no sponsor text for these; unchanged).

  THE DISTANCE IS THE IARU REGION 1 VHF+ RULE (2026-12-14): the contest's
  exchange is the IARU one (RST, serial, six-character locator) and D7
  carried the IARU "111.2 km a degree" in its unused European distance, so
  the IARU R1 rules (docs/ContestRules/IARU/Rules-IARU-R1-VHF-up-Contests.txt)
  are read as its sponsor text -- an inference: nothing in the tree names
  the event. One point per kilometre, the distance truncated and 1 added,
  between the CENTRES of the two six-character locators (a four-character
  one is its MM subsquare), on uGridDistance's default sphere (6371.4 km =
  111.2 x 180 / pi). A locator that is no grid, either side, scores 0 and is
  never measured; the same locator scores 1. The same Large Locator Square
  is NOT 50 points: that is the MGM contests' rule, and this class has no
  MGM scoring. EURASIA keeps LOGGRID's distance: no text for it.

  A GRID SHORTER THAN FOUR CHARACTERS is read past its end by
  LOGGRID.ConvertGridToLatLon (design Q37), so such a QSO's points followed
  the heap -- the same function as the arm, called from another frame.
  Q37 is BUILT (2026-10-17): the distance refuses a text that is not a
  grid and answers 0, the points this contest gives no distance.

  SET-UP: 6 m, and the HF bands off. *)
unit uContestEuropeanVHF;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestEuropeanVHF = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      function GetDisplayName: string; override;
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
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   (* GetDistanceBetweenGrids -- EURASIA's distance only; see
      uContestARRLDigi for why it is the TRDOS unit. *)
   LOGGRID,
   uGridDistance,   (* TryLocatorSphericalCosineKm, KilometrePointsOf *)
   uTR4WStrings;

function EuropeanVHFLocatorPoints(const aMyLocator, aReceivedLocator: string): integer;
var
   km: Double;
begin
   if TryLocatorSphericalCosineKm(aMyLocator, aReceivedLocator,
                                  DEFAULT_GRID_SPHERE_RADIUS_KM, km) then
      begin
      Result := KilometrePointsOf(km);
      end
   else
      begin
      Result := 0;
      end;
end;

procedure TContestEuropeanVHF.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if Station.ContestName = 'EURASIA' then
      begin
      (* EURASIA has no sponsor text in the tree: LOGGRID's distance, as it
         stood. *)
      aQso.QSOPoints := GetDistanceBetweenGrids(Station.MyGrid, string(aQso.QTHString));
      end
   else
      begin
      aQso.QSOPoints := EuropeanVHFLocatorPoints(Station.MyGrid, string(aQso.DomesticQTH));
      end;

   if Station.MyCountry = '9A' then
      begin
      if aQso.Band = Band432 then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 5;
         end;
      if aQso.Band = Band1296 then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 10;
         end;
      if aQso.Band = Band2304 then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 20;
         end;
      if aQso.Band in [Band3456, Band5760, Band10G] then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 30;
         end;
      if aQso.Band = Band24G then
         begin
         aQso.QSOPoints := aQso.QSOPoints * 100;
         end;
      end;
end;

function TContestEuropeanVHF.GetDisplayName: string;
begin
   (* The contest's human name: NY4I: "Use European VHF for now" (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'European VHF';
end;

function TContestEuropeanVHF.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'EUROPEAN VHF';
end;

function TContestEuropeanVHF.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'EUROPEAN VHF';
end;

function TContestEuropeanVHF.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestEuropeanVHF.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestEuropeanVHF.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestEuropeanVHF.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestEuropeanVHF.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'European VHF';
end;

function TContestEuropeanVHF.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestEuropeanVHF.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndGridSquareExchange;
end;

function TContestEuropeanVHF.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestEuropeanVHF.ParseReceivedExchangeFormat(const aText: string;
                                                         aParsers: TExchangeParsers;
                                                         var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndGridSquare(aText, aExch);
end;

function TContestEuropeanVHF.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestEuropeanVHF.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestEuropeanVHF.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumberGrid(aMy, aQso);
end;

procedure TContestEuropeanVHF.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.Grid;
end;

function TContestEuropeanVHF.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberGrid(aMy, aQso, aCtx);
end;

function TContestEuropeanVHF.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberGrid(aMy, aQso, aCtx);
end;

function TContestEuropeanVHF.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfVHFBandsEnabled];
end;

function TContestEuropeanVHF.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestEuropeanVHF.DescribeSession(const aStation: TStationContext;
                                              aSession: TSessionDefaults);
begin
   aSession.Band := Band6;
   aSession.HFEnabled := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for OZHCRVHF, RADIOVHFFD.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestEuropeanVHF.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURSIXDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestEuropeanVHF.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestEuropeanVHF.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes; the operator picks. *)
function TContestEuropeanVHF.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(EUROPEANVHF, TContestEuropeanVHF);

end.
