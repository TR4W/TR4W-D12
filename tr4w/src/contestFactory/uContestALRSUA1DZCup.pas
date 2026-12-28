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

(* THE ALRS UA1DZ CUP.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'russian';  WA7BNM: 0;  QRZRUID: 543;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;  DM: WYSIWYGDomestic;  P: 0;
   AE: RSTDomesticQTHExchange;  XM: CQDXCC;  QP: ALRSUA1DZCupQSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: ''

  Blank ADIFName, CABName and FriendlyName resolve to the enum's spelling,
  'ALRS-UA1DZ-CUP'.

  WHY IT HAS A CLASS NOW. M6 (2026-10-02) moved the final score onto the
  contest, and this contest's formula was LogEdit.TotalScore's
  `ActiveQSOPointMethod = ALRSUA1DZCupQSOPointMethod` test -- the session's POINT METHOD, so an
  operator's QSO POINT METHOD line reached it in any contest. A class to hold
  that formula needed the whole row and the scoring arm with it, because
  registering a class makes the class this contest's scorer too. Both are
  transcribed exactly; Test_MovedRowValuesStillMatchTheArray holds the row,
  and the contest matrix the rest -- every line of its record but
  `contest.class` is unchanged, its totals included, which is the proof.

  ITS FINAL SCORE: the points PLUS 300 for each multiplier, not times --
  LogEdit.TotalScore's ALRSUA1DZCupQSOPointMethod arm, moved at M6.

  SCORING, transcribed from ALRSUA1DZCupQSOPointMethod: by the distance
  between the two grids, KO59 standing for St Petersburg and its oblast, with
  50 more for a contact into them from outside. *)
unit uContestALRSUA1DZCup;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestALRSUA1DZCup = class(TContestBase)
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
      (* THE SPONSOR'S FORMULA -- see the header. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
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
   private
      (* DOES THIS ENTRANT COUNT RDA DISTRICTS? -- a Russian station outside
         St Petersburg and its oblast does, with no DX multiplier and no
         domestic file. DescribeSession states the session under it, and
         HasDXMultiplier and the DX key ask it, so they cannot disagree
         (M11 S4). *)
      class function CountsRDADistricts(const aStation: TStationContext): boolean;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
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
      (* see TContestBase.DomesticQTHReplacesDXMultiplier (M11 S6). *)
      function DomesticQTHReplacesDXMultiplier: boolean; override;
      (* see TContestBase.DomesticQTHIsNeverAGrid (M11 S6). *)
      function DomesticQTHIsNeverAGrid: boolean; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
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
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   (* RDADistrictKey, DOKKey, GridSquareKey, GridFieldKey -- the shared
      domestic-QTH shapes (M11 S6). *)
   uDomesticKey,
   uContestRegistry,
   (* RussianID, GetOblast -- the leaves the arm asked. *)
   uCallSignRoutines,
   (* RussianRegionType, GetRussiaOblastByTwoChars. *)
   uRussiaOblasts,
   (* GetDistanceBetweenGrids -- the arm's own geodesic; see
      uContestARRLDigi for why it is the TRDOS unit. *)
   LOGGRID,
   uTR4WStrings;

(* ALRSUA1DZCupQSOPointMethod, transcribed line for line, quirks kept.

   Each side's grid: KO59 for a station in UA1A or UA1C (St Petersburg and its
   oblast), else our MY STATE and the worked station's QTH as typed. The same
   field (first two characters) scores 5, anything else ten times the decimal
   log of the distance between the two; and a station outside UA1A/UA1C
   working one inside adds 50.

   THE QUIRKS ARE THE ARM'S, NOT THIS CLASS'S: RussianID is asked of the
   worked station's CALLSIGN (the routine takes a country id), and a QTH that
   is not a grid is handed to the distance as if it were one -- which is why
   the matrix's parse section records no points (design 8.2g). Since Q37
   (2026-10-17) the distance refuses such a QTH and answers 0, and 0 scores
   no distance points (above). Both grids are zero-filled first, as the arm
   did, so the field test reads zeros past a short value. *)
procedure TContestALRSUA1DZCup.CalculateQSOPoints(var aQso: ContestExchange);
var
   grid1, grid2: GridString;
   region1, region2: RussianRegionType;
   oblast: string[2];
   distance: longint;
begin
   FillChar(grid1, SizeOf(grid1), 0);
   FillChar(grid2, SizeOf(grid2), 0);

   region1 := rtUnknownRegion;
   region2 := rtUnknownRegion;

   FillChar(oblast, SizeOf(oblast), 0);
   if RussianID(string(Station.MyCountry)) then
      begin
      oblast := ShortString(GetOblast(Station.MyCall));
      region1 := GetRussiaOblastByTwoChars(Char(oblast[1]), Char(oblast[2]));
      end;

   FillChar(oblast, SizeOf(oblast), 0);
   if RussianID(string(aQso.Callsign)) then
      begin
      oblast := ShortString(GetOblast(string(aQso.Callsign)));
      region2 := GetRussiaOblastByTwoChars(Char(oblast[1]), Char(oblast[2]));
      end;

   if region1 in [rtUA1A, rtUA1C] then
      begin
      grid1 := 'KO59';
      end
   else
      begin
      grid1 := ShortString(Station.MyState);
      end;

   if region2 in [rtUA1A, rtUA1C] then
      begin
      grid2 := 'KO59';
      end
   else
      begin
      grid2 := aQso.QTHString;
      end;

   if (grid1[1] = grid2[1]) and (grid1[2] = grid2[2]) then
      begin
      aQso.QSOPoints := 5;
      end
   else
      begin
      distance := GetDistanceBetweenGrids(string(grid1), string(grid2));
      (* NO DISTANCE, NO DISTANCE POINTS -- Q37 (2026-10-17). A side that is
         not a grid (an empty or typed-anything QTH, a MY STATE that is not a
         grid) has no distance now, where it was read past its end and
         scored from the heap. The logarithm of 0 is not a number, so it is
         not taken: the distance term is 0, and the +50 below, which is about
         the regions and not the grids, still applies. *)
      if distance > 0 then
         begin
         aQso.QSOPoints := round(10 * ln(distance) / ln(10));
         end
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;

   if not (region1 in [rtUA1A, rtUA1C]) then
      begin
      if region2 in [rtUA1A, rtUA1C] then
         begin
         aQso.QSOPoints := aQso.QSOPoints + 50;
         end;
      end;
end;

function TContestALRSUA1DZCup.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals) + 300 * SummedMultipliers(aTotals);
end;

function TContestALRSUA1DZCup.GetDisplayName: string;
begin
   (* The contest's human name: WA7BNM, accepted (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'UA1DZ Memorial Cup';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row ALRS-UA1DZ-CUP: status candidate; rules
   https://ua1dz.ru/articles.php?article_id=83; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestALRSUA1DZCup.GetSchedule: string;
begin
   Result := '4th Sunday of April at 13:00 UTC for 6h';
end;

function TContestALRSUA1DZCup.GetCabrilloName: string;
begin
   (* The row's CABName is blank; the Cabrillo header writes the enum's spelling. *)
   Result := 'ALRS-UA1DZ-CUP';
end;

function TContestALRSUA1DZCup.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'ALRS-UA1DZ-CUP';
end;

function TContestALRSUA1DZCup.GetWA7BNMId: integer;
begin
   (* WA7BNM's ref, accepted by NY4I with its name (design Q53). *)
   Result := 697;
end;

function TContestALRSUA1DZCup.GetQRZRUId: integer;
begin
   Result := 543;
end;

function TContestALRSUA1DZCup.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestALRSUA1DZCup.GetDomesticFileName: string;
begin
   Result := 'russian';
end;

function TContestALRSUA1DZCup.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'UA1DZ Memorial Cup';
end;

function TContestALRSUA1DZCup.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestALRSUA1DZCup.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHExchange;
end;

function TContestALRSUA1DZCup.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestALRSUA1DZCup.ParseReceivedExchangeFormat(const aText: string;
                                                          aParsers: TExchangeParsers;
                                                          var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
end;

procedure TContestALRSUA1DZCup.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

function TContestALRSUA1DZCup.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestALRSUA1DZCup.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange): string;
begin
   (* NOT THE STATED PARTS: they say a station outside Russia sends its grid,
      this says its state or DX, and the sponsor's rules were not found to
      settle it (issue 577, 2026-12-27). *)
   Result := IntToStr(aQso.RSTSent) + ' ' + SentStateOrDX(aMy);
end;

procedure TContestALRSUA1DZCup.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if RussianID(string(Station.MyCountry)) then
      begin
      aSent.State;
      end
   else
      begin
      aSent.Grid4;
      end;
end;

function TContestALRSUA1DZCup.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrDX(aMy, aQso, aCtx);
end;

function TContestALRSUA1DZCup.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
end;

function TContestALRSUA1DZCup.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestALRSUA1DZCup.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
(* A RUSSIAN STATION OUTSIDE ST PETERSBURG AND ITS OBLAST counts RDA
   districts. The oblast is read from MY CALL, as ScoreQSO reads it. A call
   with no oblast reads two zeros, as ScoreQSO's does; the arm's Str2 was
   never initialised, so that case read whatever the stack held.

   LIFTED OUT OF DescribeSession AT M11 S4 (2026-10-14), line for line, when
   the DX key moved here and needed the same test: one statement of it, not
   two. *)
class function TContestALRSUA1DZCup.CountsRDADistricts(const aStation: TStationContext): boolean;
var
   oblast: string[2];
begin
   Result := False;
   FillChar(oblast, SizeOf(oblast), 0);
   if RussianID(string(aStation.MyCountry)) then
      begin
      oblast := ShortString(GetOblast(aStation.MyCall));
      if not (GetRussiaOblastByTwoChars(Char(oblast[1]), Char(oblast[2])) in [rtUA1A, rtUA1C]) then
         begin
         Result := True;
         end;
      end;
end;

procedure TContestALRSUA1DZCup.DescribeSession(const aStation: TStationContext;
                                               aSession: TSessionDefaults);
begin
   aSession.LiteralDomesticQTH := True;
   (* A RUSSIAN STATION OUTSIDE ST PETERSBURG AND ITS OBLAST counts RDA
      districts, with no domestic file -- see CountsRDADistricts -- and no
      DX multiplier, which HasDXMultiplier says (M11 S4 part 2). *)
   if CountsRDADistricts(aStation) then
      begin
      aSession.DomesticFile := '';
      aSession.MultByBand := False;
      end;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestALRSUA1DZCup.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := EXCHANGE_MESSAGE;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestALRSUA1DZCup.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURRDAIDORGRID, ncfMyState);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURRDAIDORGRID, ncfMyState);
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes, except for a Russian entrant outside St Petersburg and
   its oblast, who counts RDA districts instead (CountsRDADistricts). This is
   the station test the session's DX kind was chosen by (the trait, then
   DescribeSession) until that kind was deleted; DXMultiplierKey and the
   country list ask the same predicate, so the answers cannot disagree. *)
function TContestALRSUA1DZCup.HasDXMultiplier: boolean;
begin
   Result := not CountsRDADistricts(Station);
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country (the trait's CQDXCC), except for a Russian entrant
   outside St Petersburg and its oblast, who counts RDA districts and no DX
   multiplier -- the station test DescribeSession stated that under, which
   both now ask (CountsRDADistricts). *)
function TContestALRSUA1DZCup.DXMultiplierKey(const aQso: ContestExchange;
                                              out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not CountsRDADistricts(Station) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH.
   A Russian entrant outside St Petersburg and its oblast counts RDA
   districts (the RDADistrict arm, which DescribeSession states for that
   entrant -- CountsRDADistricts); everyone else takes the text as received
   (the WYSIWYGDomestic arm, the trait). Neither consults the domestic
   file. *)
function TContestALRSUA1DZCup.DomesticMultiplierFromQTH(const aText: Str20;
                                                        var aMultiplier: Str10;
                                                        var aQTH: Str10;
                                                        var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   if CountsRDADistricts(Station) then
      begin
      if RDADistrictKey(aText, key) then
         begin
         aMultiplier := key;
         aQTH := key;
         aFound := True;
         end;
      Result := dqaDecided;
      end
   else
      begin
      aMultiplier := aText;
      aQTH := aText;
      aFound := True;
      Result := dqaDecided;
      end;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse: the district, or '', for an entrant who counts RDA
   districts; the text itself for everyone else, as the WYSIWYG session had
   no arm there. *)
function TContestALRSUA1DZCup.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if CountsRDADistricts(Station) then
      begin
      if RDADistrictKey(aText, key) then
         begin
         Result := string(key);
         end
      else
         begin
         Result := '';
         end;
      end
   else
      begin
      Result := inherited DomesticMultiplierHint(aText);
      end;
end;

(* A DOMESTIC QTH TAKES THE PLACE OF THE DX MULTIPLIER for everyone but an
   entrant who counts RDA districts -- M11 S6 part 1, moved from
   LOGDUPE.GetDXQTH's `= WYSIWYGDomestic` guard. *)
function TContestALRSUA1DZCup.DomesticQTHReplacesDXMultiplier: boolean;
begin
   Result := not CountsRDADistricts(Station);
end;

(* AN RDA DISTRICT IS NOT A GRID, for an entrant who counts them -- M11 S6
   part 1, moved from POSTUNIT's `<> RDADistrict`. *)
function TContestALRSUA1DZCup.DomesticQTHIsNeverAGrid: boolean;
begin
   Result := CountsRDADistricts(Station);
end;

(* ONE SEARCH-AND-POUNCE ENTRY MAY CARRY SEVERAL QTHs, at every station --
   M11 S7, 2026-10-14. It was the session's RSTDomesticQTH shape; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestALRSUA1DZCup.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial and the RDA district; the DX column where HasDXMultiplier
   (not CountsRDADistricts) says this entrant counts countries. *)
function TContestALRSUA1DZCup.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
   if HasDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestALRSUA1DZCup.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: no rules text in the tree names its mode categories. *)
function TContestALRSUA1DZCup.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(ALRS_UA1DZ_CUP, TContestALRSUA1DZCup);

end.
