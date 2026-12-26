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

(* ARRL INTERNATIONAL DIGITAL CONTEST.

  POINTS ARE A FUNCTION OF DISTANCE: one, plus one per 500 km begun between
  the square centres (at least one), and a flat two for a station in your own
  grid -- ARRLDigiDistancePoints, the sponsor's rule. The whole of ARRLDIGIQSOPointMethod
  (Issue 577), which was one arm of LOGSTUFF's 88-way case.

  THE GUARD SCORES ZERO AND THAT IS A REAL ANSWER, not a missing else. The
  legacy arm has no else at all: CalculateQSOPoints zeroes QSOPoints on entry,
  so a QSO with no grid of ours or no domestic QTH of theirs keeps the zero. It
  is written out here rather than left implicit, because a class that simply
  omitted the branch would leave whatever the caller had in the record.

  TWO POINTS FOR THE SAME GRID IS TESTED ON QTHString, WHILE THE GUARD IS ON
  DomesticQTH, and the two are different fields. The arm reads that way and this
  reproduces it; they normally agree for this contest because MainUnit copies
  the typed grid into both, but reproducing the arm means reproducing which
  field each test read. *)
unit uContestARRLDigi;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

(* THE SPONSOR'S QSO POINTS between two grids (rule 5.1) -- see the
   implementation. *)
function ARRLDigiDistancePoints(const aMyGrid, aTheirGrid: string): integer;

(* THE SAME RULE for a distance in km: 1 + Max(1, Ceil(km / 500)). *)
function ARRLDigiPointsForDistance(aKm: Double): integer;

type
   TContestARRLDigi = class(TContestBase)
   protected
      (* THE GETTERS BEHIND TContestBase's PROPERTIES.

         PROTECTED, MATCHING THE BASE. A class body with no visibility section
         defaults to public, which would make both X.DisplayName and
         X.GetDisplayName callable -- two ways to ask one question is exactly
         the ambiguity a property removes. *)
   public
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
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;

      (* THE WHOLE ContestsArray ROW, STATED HERE.

         NY4I, 2026-09-29: "all the info in [the row] should go into the contest
         class."

         Every getter above returns what the array holds today, so this changes
         no behaviour -- it moves the ANSWER, so that reading this one file tells
         you what the ARRL Digital contest is without cross-referencing a 200-row
         table by enum position. When the array goes, these are already the
         definition.

         The array row this replaces, verbatim:

           Email: 'contests@arrl.org';  DF: '';  WA7BNM: 716;  QRZRUID: 0;
           Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: GridInitialExchange;
           DM: NoDomesticMults {GridFields};  P: 0;  AE: Grid2Exchange;
           XM: NoDXMults;  QP: ARRLDIGIQSOPointMethod;  ADIFName: '';
           CABName: 'ARRL-DIGI';  FriendlyName: 'ARRL Inter. Digital Contest'

         THE ROW IS NOT DELETED AND MUST NOT BE. It still answers for every
         contest that has no class, and TContestBase still reads it for the ones
         that do not override. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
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
   protected
      (* THE SPONSOR'S LOG PORTAL -- see TContestBase.SubmitsLogToARRL. *)
      function GetSubmitsLogToARRL: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE GRID SQUARE -- the site file ARRL-DIGI carries Call, Loc1, UserText (read
         2026-11-20; 100% of rows, four characters, three of six).
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   Math,       (* Ceil, Max -- the rule is "rounded up", minimum one *)
   (* THE ONE SPHERE (NY4I, 2026-12-14): the sponsor measures "between the
      centers of the 4-digit grid squares" (Digital-Rules.md 5.1) and names
      no radius, so it is GridSphericalCosineKm on the default sphere. Until
      then it was LOGGRID's ellipsoid from an 'LL'-padded sub-square on the
      operator's RADIUS OF EARTH. *)
   uGridDistance,
   uGridShape,  (* FourCharacterGridSquareOf -- the square each end is *)
   uContestRegistry,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   uTR4WStrings;

(* THE SPONSOR'S RULE (docs/ContestRules/ARRL/Digital-Rules.md, 5.1 and 5.2):
   "Each contact counts for one (1) point, plus an additional point for each
   500 km of distance between the centers of the 4-digit grid squares of the
   two stations, rounded up to the next highest value ... If the distance is
   less than 500 km, the minimum distance point value is one (1)." Its
   example: 1,565 km -> 1 + 4 = 5. The distance is not rounded before the
   division (the rule rounds the quotient). A text that is not a grid on
   either end scores 1 -- the zero distance it always measured, kept as it
   was (a malformed grid is never measured, Q37). *)
function ARRLDigiPointsForDistance(aKm: Double): integer;
begin
   Result := 1 + Max(1, Ceil(aKm / 500));
end;

function ARRLDigiDistancePoints(const aMyGrid, aTheirGrid: string): integer;
var
   distanceKm: Double;
begin
   if (FourCharacterGridSquareOf(aMyGrid) = '') or
      (FourCharacterGridSquareOf(aTheirGrid) = '') then
      begin
      Result := 1;
      Exit;
      end;
   distanceKm := GridSphericalCosineKm(aMyGrid, aTheirGrid, DEFAULT_GRID_SPHERE_RADIUS_KM);
   Result := ARRLDigiPointsForDistance(distanceKm);
end;

procedure TContestARRLDigi.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 0;

   if (Station.MyGrid = '') or (aQso.DomesticQTH = '') then
      begin
      Exit;
      end;

   if Station.MyGrid = string(aQso.QTHString) then
      begin
      aQso.QSOPoints := 2;
      Exit;
      end;

   aQso.QSOPoints := ARRLDigiDistancePoints(Station.MyGrid, string(aQso.QTHString));
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. DIGI: a digital-only contest, and DIGI
   is the Cabrillo category for any digital mode. Every contest states its
   own mode (NY4I, 2026-12-15): the base has no answer. *)
function TContestARRLDigi.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmDIGITAL;
end;

function TContestARRLDigi.GetDisplayName: string;
begin
   Result := 'ARRL Inter. Digital Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CANDIDATE: date taken from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestARRLDigi.GetSchedule: string;
begin
   Result := 'first full weekend of June at 18:00 UTC for 30h';
end;

function TContestARRLDigi.GetCabrilloName: string;
begin
   (* The CONTEST: line of a submitted log. It happens to equal the enum's own
      spelling here, which is what the base would have fallen back to -- but it
      is stated because the array states it, not because the fallback agrees. *)
   Result := 'ARRL-DIGI';
end;

function TContestARRLDigi.GetADIFContestId: string;
begin
   (* WHAT TR4W'S ADIF EXPORT WRITES, AND SO WHAT ITS IMPORT MATCHES. The
      row's ADIFName is blank, and export has always written the enum's own
      spelling in its place; this states that id. It was '' until M1
      (2026-10-01), which is why a file TR4W exported for this contest
      never re-imported to it (inventory D9). See
      TContestBase.GetADIFContestId. *)
   Result := 'ARRL-DIGI';
end;

function TContestARRLDigi.GetWA7BNMId: integer;
begin
   Result := 716;
end;

function TContestARRLDigi.GetQRZRUId: integer;
begin
   (* 0 -- not listed on the QRZ.RU calendar. *)
   Result := 0;
end;

function TContestARRLDigi.GetSubmissionEmail: string;
begin
   Result := 'contests@arrl.org';
end;

function TContestARRLDigi.GetDomesticFileName: string;
begin
   (* Blank: there is no .DOM file, because the exchange is a grid square and a
      grid is validated by its shape rather than against a list. *)
   Result := '';
end;

function TContestARRLDigi.GetFriendlyName: string;
begin
   (* The array's spelling exactly, abbreviation and all. It is what the
      contest-selection UI shows today, so expanding it here would change what
      an operator sees -- and that is a decision, not a transcription. *)
   Result := 'ARRL Inter. Digital Contest';
end;

(* NO DOMESTIC MULTIPLIER, WHICH IS THE VALUE THE ARRAY CHOSE AND NOT OBVIOUSLY
   THE RIGHT ONE -- kept as a note when the trait went (M11 S6 part 2). The
   row reads `DM: NoDomesticMults {GridFields}` -- the alternative is written
   beside it, commented out, and grid FIELDS are in fact what this contest
   multiplies on. The class states no domestic answer, so it has none
   (TContestBase.HasDomesticMultiplier); changing that is a scoring decision
   and would show up in the rescore gate as a divergence. *)

function TContestARRLDigi.GetInitialExchangeKind: InitialExchangeType;
begin
   (* The call-history / initial-exchange field offered when a callsign is
      typed is a grid square. *)
   Result := GridInitialExchange;
end;

function TContestARRLDigi.GetExchangeKind: ExchangeType;
begin
   Result := Grid2Exchange;
end;

function TContestARRLDigi.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQTH;
end;

function TContestARRLDigi.ParseReceivedExchangeFormat(const aText: string;
                                                      aParsers: TExchangeParsers;
                                                      var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseGrid2(aText, aExch);
end;

function TContestARRLDigi.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestARRLDigi.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

(* THE GRID THIS CONTEST SENDS IS FOUR CHARACTERS -- rule 4.1, "4-digit
   Maidenhead grid square locator" (docs/ContestRules/ARRL/Digital-Rules.pdf).
   The station's MY GRID is usually six, and was sent whole (2026-11-26,
   found by tr4w/test/export-test). Only what is SENT is cut: the QSO keeps
   the full grid, and ADIF MY_GRIDSQUARE writes it. *)
function WithSentGrid(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   Result.MyGrid := Copy(aMy.MyGrid, 1, 4);
end;

function TContestARRLDigi.GetADIFSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange): string;
begin
   Result := ADIFSentGrid(WithSentGrid(aMy), aQso);
end;

procedure TContestARRLDigi.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.GridOf(WithSentGrid(aSent.My).MyGrid);
end;

function TContestARRLDigi.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentGrid(WithSentGrid(aMy), aQso, aCtx);
end;

function TContestARRLDigi.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedGrid(aMy, aQso, aCtx);
end;

function TContestARRLDigi.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestARRLDigi.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestARRLDigi.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* WHAT WAS DELIBERATELY NOT TAKEN OVER, AND WHY.

   THE ADIF GRIDSQUARE FIELD STAYS IN POSTUNIT. Its arm reads
   `ARRLDIGI, WWDIGI, BATAVIA_FT8:` and emits GRIDSQUARE from QTHString. It is
   an EXPORT decision shared with two contests that have no class, so moving
   this contest's third of it would duplicate the emission rather than relocate
   it, and would have to be undone when the other two move. It becomes the
   classes' when all three have one.

   THE EDIT-QSO FIELD MAPPING STAYS IN MainUnit. `WWDIGI, ARRLDIGI:` there
   copies the typed grid into ExchString and DomesticQTH when a logged QSO is
   edited. That is the UI's mapping from a dialog field to the record, not a
   contest rule, and TContestBase has no seam for it -- nor should it acquire
   one to serve a dialog.

   THE EXCHANGE COLUMNS ARE THE BASE'S DEFAULT (M4), the shared Grid2Exchange
   arm. What IS this contest's in export is the worked station's grid going
   to ADIF GRIDSQUARE -- EmitADIFContestFields, below. *)

(* THE WORKED STATION'S GRID GOES TO ADIF GRIDSQUARE -- M4, 2026-10-01, the
   ARRLDIGI share of postunit's `ARRLDIGI, WWDIGI, BATAVIA_FT8` arm, moved
   here; the other two contests have their own copies. PostUnit asks only for
   a QTH it did not already recognise as a grid. *)
function TContestARRLDigi.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   Result := '';
   if IsADIFGridSquare(string(aQso.QTHString)) then
      begin
      Result := EmitADIFField('GRIDSQUARE', string(aQso.QTHString));
      end;
end;

(* THE GRID IS THE EXCHANGE AND THE DOMESTIC QTH. *)
procedure TContestARRLDigi.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                    const aSession: TADIFImportSession;
                                    var aExch: ContestExchange);
begin
   aExch.ExchString  := ShortString(aTemps.GridSquare);
   aExch.DomesticQTH := ShortString(aTemps.GridSquare);
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestARRLDigi.DescribeSession(const aStation: TStationContext;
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
   The same steps on choosing stood for ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN,
   RTC, STEWPERRY, TESLA, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestARRLDigi.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRLDigi.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

function TContestARRLDigi.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfLoc1]);
end;

function TContestARRLDigi.CallHistorySiteName: string;
begin
   Result := 'ARRL-DIGI';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the received grid. *)
function TContestARRLDigi.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestARRLDigi.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

initialization
   RegisterContest(ARRLDIGI, TContestARRLDigi);

end.
