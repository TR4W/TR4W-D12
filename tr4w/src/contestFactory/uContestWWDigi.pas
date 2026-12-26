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

(* THE WORLD WIDE DIGI DX CONTEST.

  The ContestsArray row this class states, verbatim (an older, commented-out
  row above it gave DM: GridSquares):

   Email: 'director@ww-digi.com';  DF: '';  WA7BNM: 650;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: GridInitialExchange;
   DM: GridFields;  P: 0;  AE: Grid2Exchange;
   XM: NoDXMults;  QP: WWDIGIQP;  ADIFName: '';
   CABName: 'WW-DIGI';  FriendlyName: 'World Wide Digi DX Contest'

  Blank ADIFName is the enum's spelling, 'WWDIGI'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = WWDIGI` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS THE SPONSOR'S RULE (docs/ContestRules/wwdigi26_eng.md, section
  IV, "QSO Points"; NY4I 2026-12-14): "QSOs are one (1) point plus one (1)
  point for each 3000 km between Grid Square centers of the QSO partners.
  (e.g., 5541 km = 2 points). Short-path distances are used." So a QSO is
  1 + (km div 3000) (WWDigiQSOPoints), the km the great-circle distance
  between the two FOUR-CHARACTER square centres on the one sphere
  (uGridDistance.GridSphericalCosineKm, DEFAULT_GRID_SPHERE_RADIUS_KM -- the
  rules name no radius). A six-character grid, received or MY GRID, is
  measured at its four-character square's centre: the rules measure Grid
  Squares. The km is TRUNCATED to whole km before the division -- the rules
  are silent; this is Stew Perry's and the IARU's reading, and only a
  distance within a metre of a 3000 km multiple could tell the two apart.
  Until 2026-12-14 this was D7's WWDIGIQP arm, LOGGRID.GetDistanceBetweenGrids
  -- an ellipsoid from the 'LL' sub-square, not the square centre -- which
  scored some pairs near a boundary a point apart from the rule (FN31 ->
  DO54: 3006 km there, 2998.2 on the sphere). No MY GRID still scores 0, as
  the arm did.

  TWO EXPORT RULES. Cabrillo: the received grid is the QSO's QTHString,
  whichever his-QTH the exporter would otherwise choose -- postunit tested
  `Settings.Contest.Name = 'WWDIGI'` for it. ADIF: the grid goes to
  GRIDSQUARE (postunit's `ARRLDIGI, WWDIGI, BATAVIA_FT8` arm; each of the
  three owns a copy).

  A WSJT-X QSO WITH NO GRID (NY4I, 2026-12-14, from the WW Digi FAQ: "I work
  a station and they do not give me their grid ... log the grid as ZZ00").
  WSJT-X's Logged ADIF message (PROGRAMID WSJT-X, aTemps.FromWSJTX) with no
  GRIDSQUARE is stored with the received grid WWDIGI_NO_GRID, ZZ00, where an
  imported grid is stored: DomesticQTH (ApplyADIFImport). Every reader asks
  WWDigiReceivedGrid (QTHString, else DomesticQTH). Such a QSO scores the
  base 1 point and no distance is measured (CalculateQSOPoints asks
  IsGoodLookingGrid first; ZZ is no Maidenhead field), earns no grid-field
  multiplier (CountsAsMultiplier -- the sheet would otherwise key it 'ZZ'),
  exports ZZ00 in its Cabrillo received column, and writes no ZZ00 to ADIF
  (GRIDSQUARE needs an A..R field; QTH and SRX_STRING come from QTHString
  and ExchString, both left empty). Typed entry is unchanged: Grid2's parser
  and GridFieldKey refuse ZZ00. Another program's record (JTDX, MSHV) and an
  ADIF file import are NOT given ZZ00 -- only WSJT-X's PROGRAMID. *)
unit uContestWWDigi;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* THE SPONSOR'S "NO GRID" -- see the header. Written only by
      ApplyADIFImport for a WSJT-X record with no GRIDSQUARE. *)
   WWDIGI_NO_GRID = 'ZZ00';

(* THE SPONSOR'S QSO POINTS between two grids -- see the header: 1 + (km div
   3000), km truncated, between the four-character square centres on the
   default sphere. A text that is not a grid measures 0 km, so 1 point; the
   class asks IsGoodLookingGrid of the received grid before it gets here. *)
function WWDigiQSOPoints(const aMyGrid, aTheirGrid: string): integer;

type
   TContestWWDigi = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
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
      function GetReceivesGridSquareExchange: boolean; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* A RECEIVED GRID THAT IS NO GRID (ZZ00) IS NO GRID-FIELD MULTIPLIER --
         see the header and TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* THE NEED-MULTIPLIER HINT -- see
         TContestBase.DomesticMultiplierHint (M11 S6). *)
      function DomesticMultiplierHint(const aText: Str14): string; override;
      (* THE GRID FIELD -- see TContestBase.HasGridFieldMultiplier
         (M11 S6). *)
      function HasGridFieldMultiplier: boolean; override;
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
   (* RDADistrictKey, DOKKey, GridSquareKey, GridFieldKey -- the shared
      domestic-QTH shapes (M11 S6). *)
   uDomesticKey,
   SysUtils, uContestRegistry,
   (* GridSphericalCosineKm -- the sponsor's centre-to-centre distance; see
      the header. *)
   uGridDistance,
   (* IsGoodLookingGrid -- may the received grid be measured at all. *)
   uGridShape,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   uTR4WStrings;

(* THE RECEIVED GRID, WHEREVER THE RECORD HOLDS IT (2026-12-14). Typed entry
   writes QTHString and DomesticQTH; an ADIF import -- WSJT-X's Logged ADIF
   included -- writes DomesticQTH ONLY (ApplyADIFImport), and logs already
   hold such rows. Every reader of the received grid asks this: it was
   QTHString alone, so an imported QSO was measured from an empty grid (1
   point) and exported a blank Cabrillo grid. *)
function WWDigiReceivedGrid(const aQso: ContestExchange): string;
begin
   Result := Trim(string(aQso.QTHString));
   if Result = '' then
      begin
      Result := Trim(string(aQso.DomesticQTH));
      end;
end;

function WWDigiQSOPoints(const aMyGrid, aTheirGrid: string): integer;
var
   km: longint;
begin
   (* Trunc is the floor here: a distance is never negative. *)
   km := Trunc(GridSphericalCosineKm(aMyGrid, aTheirGrid,
                                     DEFAULT_GRID_SPHERE_RADIUS_KM));
   Result := (km div 3000) + 1;
end;

procedure TContestWWDigi.CalculateQSOPoints(var aQso: ContestExchange);
var
   grid: string;
begin
   (* NO GRID, NO DISTANCE (2026-12-14): the sponsor's ZZ00, or any received
      text that is no grid, scores the base 1 point and is never measured --
      stated here, not left to the sphere's distance 0. *)
   grid := WWDigiReceivedGrid(aQso);
   if not IsGoodLookingGrid(grid) then
      begin
      aQso.QSOPoints := 1;
      Exit;
      end;

   if Station.MyGrid <> '' then
      begin
      aQso.QSOPoints := WWDigiQSOPoints(Station.MyGrid, grid);
      end;
end;

function TContestWWDigi.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
var
   ctx: TCabrilloQSOContext;
begin
   ctx := aCtx;
   ctx.HisQTH := WWDigiReceivedGrid(aQso);
   Result := CabrilloReceivedGrid(aMy, aQso, ctx);
end;

function TContestWWDigi.EmitADIFContestFields(const aQso: ContestExchange): string;
var
   grid: string;
begin
   (* ZZ00 is no ADIF grid (A..R), so the sponsor's "no grid" is omitted. *)
   Result := '';
   grid := WWDigiReceivedGrid(aQso);
   if IsADIFGridSquare(grid) then
      begin
      Result := EmitADIFField('GRIDSQUARE', grid);
      end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received grid. *)
function TContestWWDigi.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestWWDigi.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. DIGI: the sponsor's rule 11, "Only FT4
   and FT8 modes are permitted" (docs/ContestRules/wwdigi26_eng.md). The
   contest states it; the base has no answer (NY4I, 2026-12-15). *)
function TContestWWDigi.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmDIGITAL;
end;

function TContestWWDigi.GetDisplayName: string;
begin
   Result := 'World Wide Digi DX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row WWDIGI: status candidate; rules https://ww-digi.com/rules/; rules
   year 2026/2027. CANDIDATE: date from a calendar, not yet checked against
   the sponsor's rules. *)
function TContestWWDigi.GetSchedule: string;
begin
   Result := 'last Saturday of August at 12:00 UTC for 24h';
end;

function TContestWWDigi.GetCabrilloName: string;
begin
   Result := 'WW-DIGI';
end;

function TContestWWDigi.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'WWDIGI';
end;

function TContestWWDigi.GetWA7BNMId: integer;
begin
   Result := 650;
end;

function TContestWWDigi.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestWWDigi.GetSubmissionEmail: string;
begin
   Result := 'director@ww-digi.com';
end;

function TContestWWDigi.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestWWDigi.GetFriendlyName: string;
begin
   Result := 'World Wide Digi DX Contest';
end;

function TContestWWDigi.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := GridInitialExchange;
end;

function TContestWWDigi.GetExchangeKind: ExchangeType;
begin
   Result := Grid2Exchange;
end;

function TContestWWDigi.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQTH;
end;

function TContestWWDigi.ParseReceivedExchangeFormat(const aText: string;
                                                    aParsers: TExchangeParsers;
                                                    var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseGrid2(aText, aExch);
end;

function TContestWWDigi.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestWWDigi.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestWWDigi.GetADIFSentExchange(const aMy: TMyStationExchange;
                                            const aQso: ContestExchange): string;
begin
   Result := ADIFSentGrid(aMy, aQso);
end;

procedure TContestWWDigi.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Grid;
end;

function TContestWWDigi.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange;
                                                const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentGrid(aMy, aQso, aCtx);
end;

function TContestWWDigi.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestWWDigi.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestWWDigi.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE GRID IS THE EXCHANGE AND THE DOMESTIC QTH. *)
procedure TContestWWDigi.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                    const aSession: TADIFImportSession;
                                    var aExch: ContestExchange);
begin
   (* A WSJT-X QSO WITH NO GRID is logged with the sponsor's ZZ00 -- see the
      header. Stored where an imported grid is (DomesticQTH; QTHString is
      left as the record had it), and ExchString stays empty, so neither the
      ADIF QTH tag nor SRX_STRING carries ZZ00. *)
   if aTemps.FromWSJTX and (Trim(aTemps.GridSquare) = '') then
      begin
      aExch.ExchString  := '';
      aExch.DomesticQTH := WWDIGI_NO_GRID;
      Exit;
      end;

   aExch.ExchString  := ShortString(aTemps.GridSquare);
   aExch.DomesticQTH := ShortString(aTemps.GridSquare);
end;

function TContestWWDigi.CountsAsMultiplier(const aQso: ContestExchange;
                                           aKind: RemainingMultiplierType): boolean;
begin
   (* THE GRID FIELD IS A MULTIPLIER ONLY FROM A GRID: the sheet keys the
      domestic multiplier on the QTH's first two characters
      (uMults.IsDmMult), so ZZ00 would be a free multiplier 'ZZ'. The same
      predicate CalculateQSOPoints asks. *)
   Result := True;
   if (aKind = rmDomestic) and
      (not IsGoodLookingGrid(WWDigiReceivedGrid(aQso))) then
      begin
      Result := False;
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestWWDigi.DescribeSession(const aStation: TStationContext;
                                         aSession: TSessionDefaults);
begin
   aSession.DigitalModeEnable := True;
   aSession.QSOByMode := False;
   aSession.QSOByBand := True;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN,
   RTC, STEWPERRY, TESLA.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestWWDigi.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   GridFields arm (the trait): a four-character grid square gives its key; the QTH is the text. Anything
   else is not found, and the domestic file is never consulted. *)
function TContestWWDigi.DomesticMultiplierFromQTH(const aText: Str20;
                                                  var aMultiplier: Str10;
                                                  var aQTH: Str10;
                                                  var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   if GridFieldKey(aText, key) then
      begin
      aMultiplier := key;
      aQTH := aText;
      aFound := True;
      end;
   Result := dqaDecided;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse's GridFields arm: the key, or '' for a text that is not one. *)
function TContestWWDigi.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if GridFieldKey(aText, key) then
      begin
      Result := string(key);
      end
   else
      begin
      Result := '';
      end;
end;

(* THE DOMESTIC MULTIPLIER IS THE GRID FIELD -- M11 S6 part 1, moved from
   uMults.IsDmMult's and uWSJTX's `= GridFields`. See
   TContestBase.HasGridFieldMultiplier. *)
function TContestWWDigi.HasGridFieldMultiplier: boolean;
begin
   Result := True;
end;

initialization
   RegisterContest(WWDIGI, TContestWWDigi);

end.
