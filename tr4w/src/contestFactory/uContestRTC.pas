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

(* THE REAL TIME CONTEST (RTC).

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 782;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: GridInitialExchange;
   DM: GridSquares;  P: 0;  AE: RSTQSONumberAndGridSquareExchange;
   XM: NoDXMults;  QP: RTCQSOPointMethod;
   ADIFName: 'RTC';  CABName: 'RTC';
   FriendlyName: 'Real Time Contest'

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  THE SPONSOR'S RULES (https://blog.contestonlinescore.com/real-time-contest-rtc-rules/,
  read 2026-10-23; an unambiguous CURRENT sponsor rule overrides D7):
    MODES      "mixed mode format (CW and SSB)" -- UsesMode: CW and Phone.
               "SSB" reads as Phone and refuses FM, as CQ WW SSB's
               (Q120(a)). Any other mode is an automatic X-QSO.
    BANDS      "40m, 20m, 15m, 10m" -- UsesBand. Another band is an
               automatic X-QSO ("logged on the wrong band": 0 points, no
               multiplier).
    DUPES      "Each station may be worked only ONCE per band on CW, and
               ONCE per band on SSB" -- cfQSOByBand AND cfQSOByMode. The
               mode half is the 2026 update ("the most important change");
               until 2026-10-23 a station was once per band in any mode.
    MULTIPLIER "unique 4-character grid locators worked per band" --
               cfMultByBand and NOT cfMultByMode: a grid worked on 20 m CW is
               not a new multiplier on 20 m SSB.

  SCORING: RTCQSOPointMethod (Issue #902) -- with MY GRID and the received
  grid: the great-circle distance between the two four-character squares'
  centres (RTCDistanceKm) scores 1 under 2000 km, 2 under 4000, 3
  under 8000 and 4 beyond -- the sponsor's table ("1 point up to 1,999.99
  km", ..., "4 points from 8,000.00 km and over"). The band and mode rule
  is NOT here any more: an off-band or off-mode QSO is an X-QSO (Q98 S1)
  and never reaches CalculateQSOPoints, and SetMultFlags gives an X-QSO no
  multiplier -- which is what the arm's InhibitMults did (Q44). Not reached
  by design Q37: a text that is not a grid measures 0.

  THE ONE SPHERE (NY4I, 2026-12-14). The sponsor says "Distance is calculated
  between centers of 4-character Maidenhead locator ( major square ) by
  using the Haversine formula. For example: The distance between FN36 and
  DM18 is: 3664.72 km" -- a 6371 km sphere. The haversine and the
  spherical law of cosines are the same great-circle distance, so it is
  measured by uGridDistance.GridSphericalCosineKm with the sponsor's radius,
  RTC_EARTH_RADIUS_KM, not the default sphere. Measured before the move,
  over every pair of square-centre latitudes and every 2-degree longitude
  difference: no pair changes tier (the nearest any distance comes to a
  tier edge is 0.0004 km, and the two formulas agree far closer than that).

  SERIAL 0 (built 2026-10-23): "A QSO is not valid for scoring (0 points and
  no multiplier) if: ... The QSO is logged with sent or reseived QSO serial
  number 0", and the exchange is a "QSO serial number, starting with 001".
  NY4I, 2026-10-23: "a qso with a serial number of 0 should have never made
  it past input editing (or import)" -- so it is REFUSED, not logged as an
  X-QSO. ONE rule, LoggedQSORefusal (TC_QSONUMBERZERONOTVALID), asked by
  typed entry (ParseReceivedExchange, the caret after the word), Edit QSO's
  save (the bad-call refusal's shape) and the ADIF import (the WHOLE import
  stops, nothing written -- Q112's ruling). Our sent serial starts at 1. A
  MISSING serial (-1, or ADIF's $FFFF) is not 0. Not asked: the binary .TRW
  import and a multi-op peer's QSO (reported 2026-10-23).

  SET-UP: WARC off; the CQ, S&P and repeat S&P exchanges are the serial and
  MY GRID; CQ F3, and exchange F4, F5 and Alt-F4, are the serial and grid
  prompts, and exchange F4 and F5 are captioned 'NR' and 'Cl+Ex' (the
  caption memories joined TSessionDefaults at this move).

  NOT MOVED, ON PURPOSE: uExchangeBuilder's HamScore sent and received
  exchanges ("<serial> <grid>", no RST) name it -- a seam not built yet
  (M9). *)
unit uContestRTC;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

const
   (* The sponsor's sphere: the haversine on 6371 km (FN36 -> DM18 =
      3664.72 km, its own example) -- see the header. *)
   RTC_EARTH_RADIUS_KM = 6371.0;

(* THE SPONSOR'S DISTANCE, km, between the centres of two grid squares -- see
   the header. A text that is not a grid measures 0. *)
function RTCDistanceKm(const aGrid1, aGrid2: string): Double;

type
   TContestRTC = class(TContestBase)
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
   public
      (* A SERIAL OF 0, SENT OR RECEIVED, IS REFUSED -- see the header. *)
      function LoggedQSORefusal(const aQso: ContestExchange): string; override;
      (* Typed entry asks it -- see the header. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   protected
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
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
      (* 40, 20, 15 AND 10 METRES -- see TContestBase.UsesBand. *)
      function UsesBand(aBand: BandType): boolean; override;
      (* CW AND SSB -- see TContestBase.UsesMode. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
      (* THE CANONICAL SENT EXCHANGE -- M9a. *)
      function CanonicalSentExchange(const aQso: ContestExchange;
                                     const aCtx: TCanonicalExchangeContext): string; override;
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
      (* THE GRID SQUARE -- see TContestBase.HasGridSquareMultiplier
         (M11 S6). *)
      function HasGridSquareMultiplier: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesGridSquare: boolean; override;
   public
      (* MAY AN EXCHANGE WORD BE A GRID? -- see
         TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). *)
      function ExchangeTextMayHoldGridSquare: boolean; override;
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
   (* RDADistrictKey, DOKKey, GridSquareKey, GridFieldKey -- the shared
      domestic-QTH shapes (M11 S6). *)
   uDomesticKey,
   uContestRegistry,
   uGridDistance,   (* GridSphericalCosineKm -- the one sphere function *)
   uTR4WStrings,
   SysUtils,
   uCanonicalExchange;

(* RTCQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here (M7b batch 2). The arm was deleted at
   M10 S3; see git history or the D7 tree. Its band and mode arms are gone
   (2026-10-23): UsesBand and UsesMode state them, so an off-band or
   off-mode QSO is an X-QSO and never reaches this. *)
function RTCDistanceKm(const aGrid1, aGrid2: string): Double;
begin
   Result := GridSphericalCosineKm(aGrid1, aGrid2, RTC_EARTH_RADIUS_KM);
end;

procedure TContestRTC.CalculateQSOPoints(var aQso: ContestExchange);
var
   distanceKm: Double;
begin
   if (Station.MyGrid <> '') and (aQso.QTHString <> '') then
      begin
      distanceKm := RTCDistanceKm(Station.MyGrid, aQso.QTHString);
      if distanceKm < 2000.0 then
         begin
         aQso.QSOPoints := 1;
         end
      else if distanceKm < 4000.0 then
         begin
         aQso.QSOPoints := 2;
         end
      else if distanceKm < 8000.0 then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 4;
         end;
      end;
end;

function TContestRTC.GetDisplayName: string;
begin
   Result := 'Real Time Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row RTC: status candidate; rules
   https://blog.contestonlinescore.com/2026/01/07/; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestRTC.GetSchedule: string;
begin
   Result := '4th Sunday of May at 16:00 UTC for 4h; ' +
             '2026-11-01 at 16:00 UTC for 4h';
end;

function TContestRTC.GetCabrilloName: string;
begin
   Result := 'RTC';
end;

function TContestRTC.GetADIFContestId: string;
begin
   Result := 'RTC';
end;

function TContestRTC.GetWA7BNMId: integer;
begin
   Result := 782;
end;

function TContestRTC.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestRTC.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestRTC.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestRTC.GetFriendlyName: string;
begin
   Result := 'Real Time Contest';
end;

function TContestRTC.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := GridInitialExchange;
end;

function TContestRTC.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndGridSquareExchange;
end;

function TContestRTC.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestRTC.ParseReceivedExchangeFormat(const aText: string;
                                                 aParsers: TExchangeParsers;
                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndGridSquare(aText, aExch);
end;

(* THE WORD OF aText THAT CARRIED A SERIAL OF 0: a word of '0' digits -- '0',
   '000'. '' when no word has that shape. Only the caret needs it; the
   refusal does not. A cut zero ('TTT') cannot reach here: the format reads
   a word that is not all digits as the grid (measured 2026-10-23). *)
function ZeroSerialWord(const aText: string): string;
var
   text: string;
   word: string;
   i: integer;
   isZero: boolean;
begin
   Result := '';
   (* One pass, a blank after the text closing the last word. *)
   text := aText + ' ';
   word := '';
   isZero := True;
   for i := 1 to Length(text) do
      begin
      if text[i] = ' ' then
         begin
         if (word <> '') and isZero then
            begin
            Result := word;
            Exit;
            end;
         word := '';
         isZero := True;
         end
      else
         begin
         word := word + text[i];
         if text[i] <> '0' then
            begin
            isZero := False;
            end;
         end;
      end;
end;

(* "A QSO is not valid for scoring (0 points and no multiplier) if: ... The
   QSO is logged with sent or reseived QSO serial number 0" -- and the
   serial starts "with 001". NY4I, 2026-10-23: "a qso with a serial number
   of 0 should have never made it past input editing (or import)", so such a
   record is REFUSED -- the ONE statement of the rule, asked by typed entry
   (ParseReceivedExchange below), Edit QSO's save and the ADIF import. The
   sent serial is ours and starts at 1 (LOGEDIT.NextSerialToSend); it can be
   0 only from an edit or a file. A serial that is MISSING (-1, or $FFFF from
   an ADIF record with no SRX/STX) is not 0, and is not refused. *)
function TContestRTC.LoggedQSORefusal(const aQso: ContestExchange): string;
begin
   if (aQso.NumberReceived = 0) or (aQso.NumberSent = 0) then
      begin
      Result := TC_QSONUMBERZERONOTVALID;
      end
   else
      begin
      Result := '';
      end;
end;

(* TYPED ENTRY: the record's refusal, asked once the format's parse accepted,
   with the caret after the word that carried a received 0. A serial the
   format could not find at all is the format's refusal, as before. *)
function TContestRTC.ParseReceivedExchange(const aText: string;
                                           const aSession: TReceivedExchangeSession;
                                           var aExch: ContestExchange;
                                           out aErrorMessage: string): boolean;
var
   refusal: string;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   refusal := LoggedQSORefusal(aExch);
   if refusal <> '' then
      begin
      Result := False;
      aErrorMessage := refusal;
      if (aExch.NumberReceived = 0) and Assigned(aSession.MarkRefusedWord) then
         begin
         aSession.MarkRefusedWord(ZeroSerialWord(aText));
         end;
      end;
end;

function TContestRTC.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

function TContestRTC.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestRTC.GetADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumberGrid(aMy, aQso);
end;

function TContestRTC.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberGrid(aMy, aQso, aCtx);
end;

function TContestRTC.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberGrid(aMy, aQso, aCtx);
end;

(* "Each station may be worked only ONCE per band on CW, and ONCE per band
   on SSB" (2026 rules): QSOs by band AND mode. Multipliers are "unique
   4-character grid locators worked per band": by band only -- never
   cfMultByMode. *)
function TContestRTC.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfRTCCapable];
end;

(* "Bands: 40m, 20m, 15m, 10m." An identity fact: no station is asked. *)
function TContestRTC.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band40, Band20, Band15, Band10];
end;

(* "mixed mode format (CW and SSB)". SSB reads as Phone and refuses FM, the
   reading NY4I gave CQ WW SSB (Q120(a)). Every CW and Phone submode is
   credited, so eNoMode (a record with no submode) is never proven
   off-mode. *)
function TContestRTC.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone];
end;

function TContestRTC.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b batch 2, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestRTC.DescribeSession(const aStation: TStationContext;
                                      aSession: TSessionDefaults);
begin
   aSession.WARCEnabled := False;
   aSession.CQExchangeCW := ' # ' + aStation.MyGrid;
   aSession.RepeatSPExchangeCW := ' # ' + aStation.MyGrid;
   aSession.SPExchangeCW := ' # ' + aStation.MyGrid;
   aSession.SetCQMemory(CW, smkF3, '# ' + aStation.MyGrid);
   aSession.SetExchangeMemory(CW, smkF4, 'NR # ' + aStation.MyGrid);
   aSession.SetExchangeMemory(CW, smkF5, '@ DE \ # ' + aStation.MyGrid);
   aSession.SetExchangeMemory(CW, smkAltF4, 'NR?');
   aSession.SetExchangeCaptionMemory(CW, smkF4, 'NR');
   aSession.SetExchangeCaptionMemory(CW, smkF5, 'Cl+Ex');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CQVHF, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN,
   STEWPERRY, TESLA, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestRTC.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the serial and the grid, with
   NO RST -- the HamScore RTC organizer, 2026-05: the signal report is
   left out of both exchanges. See TContestBase.CanonicalReceivedExchange;
   the caller collapses the whitespace. *)
function TContestRTC.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   Result := IntToStr(aQso.NumberReceived) + ' ' + Trim(string(aQso.QTHString));
end;

(* THE CANONICAL SENT EXCHANGE IS OUR SERIAL AND OUR GRID, WITH NO RST --
   uExchangeBuilder's `ceContest = RTC` test, moved here at M9a (2026-10-02).
   The rules permit an RST on air, and an operator may put 5NN in the CQ
   exchange template; the template is deliberately not read, so none leaks
   into the upload. On-air keying is unaffected. *)
function TContestRTC.CanonicalSentExchange(const aQso: ContestExchange;
                                           const aCtx: TCanonicalExchangeContext): string;
begin
   Result := CollapseWhitespace(IntToStr(aQso.NumberSent) + ' ' + Trim(aCtx.MyGrid));
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   GridSquares arm (the trait): a four- or six-character grid square gives its key; the QTH is the text. Anything
   else is not found, and the domestic file is never consulted. *)
function TContestRTC.DomesticMultiplierFromQTH(const aText: Str20;
                                               var aMultiplier: Str10;
                                               var aQTH: Str10;
                                               var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   if GridSquareKey(aText, key) then
      begin
      aMultiplier := key;
      aQTH := aText;
      aFound := True;
      end;
   Result := dqaDecided;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse's GridSquares arm: the key, or '' for a text that is not one. *)
function TContestRTC.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if GridSquareKey(aText, key) then
      begin
      Result := string(key);
      end
   else
      begin
      Result := '';
      end;
end;

(* THE DOMESTIC MULTIPLIER IS THE GRID SQUARE, A ROVER WORKED AGAIN IN EVERY
   SQUARE -- M11 S6 part 1, moved from the four `= GridSquares` engine
   sites. See TContestBase.HasGridSquareMultiplier. *)
function TContestRTC.HasGridSquareMultiplier: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestRTC.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestRTC.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. MIXED: the sponsor's "mixed mode format
   (CW and SSB)" (see the header). *)
function TContestRTC.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmMIXED;
end;

initialization
   RegisterContest(RTC, TContestRTC);

end.
