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

(* IARU HF WORLD CHAMPIONSHIP.

    same ITU zone as me     1
    same continent          3
    anywhere else           5
    a society station       1

  THE ZONE IS THE ITU ZONE, and this contest is the reason TR4W now knows the
  difference. MyZone is one global holding the CQ zone, and every arm that sends
  or scores "my zone" used it -- so an IARU entrant sent the wrong number on
  every QSO until PostUnit.ZoneSentForThisContest was written. The SCORING side
  compared Station.MyZone with the received zone until issue 222 (2026-11-05),
  and a STATED MY ZONE is a CQ zone: an entrant who typed MY ZONE 5 scored
  W1AW (ITU 8, his own ITU zone) 3 points, not 1 -- the iaru_hf corpus log's
  16-versus-12 claimed score. NY4I's ruling: a QSO is scored and exported from
  its own recorded fields, live station state is immaterial. So the same-zone
  test reads TContestBase.ScoringMyITUZone -- the QSO's recorded my_itu_zone,
  or for a QSO that recorded no station the session's ITU zone (the value the
  capture records and the export prints). An unknown zone (0) earns no
  same-zone point.

  THE CONTINENT ARM STILL READS Station.MyContinent, the live station -- the
  recorded my_continent is not overlaid by ScoreQSO for any contest. It is
  derived from MY CALL, so it moves only when the call does; open, reported
  with issue 222.

  A SOCIETY STATION IS RECOGNISED BY HAVING A DomesticQTH, which is how the
  exchange parser records an HQ or official's abbreviation rather than a zone
  number. Those are worth one point wherever they are.

  NO ZONE IS NOT ZONE 0. The legacy arm did `Val(MyZone, MyZoneValue, Result)`
  per QSO and ignored the error code, so an unset MyZone became zone 0 and
  silently matched any station whose zone failed to parse the same way. The
  ITU zone is an integer with 0 meaning unknown, and the test requires a
  known one. *)
unit uContestIARU;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestIARU = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* THE GETTERS BEHIND TContestBase's PROPERTIES.

         PROTECTED, MATCHING THE BASE. Left public -- which is what the first
         conversion did, because a class body with no section defaults to
         public -- BOTH X.CabrilloName and X.GetCabrilloName are callable on
         this object. Two ways to ask the same question is exactly the
         ambiguity a property removes, so the getter is not part of the
         surface: callers use the property, descendants override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFriendlyName: string; override;

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetWA7BNMId: integer; override;
      function GetQRZRUId: integer; override;
      function GetSubmissionEmail: string; override;
      function GetDomesticFileName: string; override;
      function GetInitialExchangeKind: InitialExchangeType; override;
      function GetExchangeKind: ExchangeType; override;
      function GetReceivedExchangeFields: ExchangeInformationRecord; override;
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public

      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;

      (* A MEMBER SOCIETY'S EXCHANGE STILL CARRIES THE STATION'S ZONE -- M5b.

         NY4I, 2026JUL07: when the exchange is a society (ARRL, DARC) rather
         than a zone, RXData.Zone was never set, and the zone matters to the
         external processors that read it (UDP). So the zone comes from the
         call. It stood in LOGSTUFF.ProcessRSTAndDomesticQTHExchange as
         `if Contest = IARU`, inside the single-word QTH branch, reached only
         for RSTZoneOrSocietyExchange; it is IARU's rule, stated here under
         exactly those conditions: that shape, a word that is not all digits
         (the shape's own split between a zone and a society), one word once
         '/' is read as a blank (uExchangeTokens, the test that branch makes),
         and a zone not set yet. Applied after the parse whatever it
         answered, as it was. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   public
      (* SET-UP -- what is sent where MY STATE goes. See
         TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   protected
      (* THE TOTALS WINDOW -- see TContestBase.TotalsDisplay (M9a). *)
      function GetTotalsDisplay: TTotalsDisplay; override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* A SOCIETY OR AN OFFICIAL EARNS NO ZONE (issue 469) -- see the body. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* see TContestBase.DomesticQTHReplacesDXMultiplier (M11 S6). *)
      function DomesticQTHReplacesDXMultiplier: boolean; override;
      (* THE NEED-MULTIPLIER HINT -- see TContestBase.DomesticMultiplierHint.
         A remembered zone with no HQ is NOT an HQ (issue 209, NY4I
         2026-11-05): the hint is empty, so the needs strip shows the CALL's
         status, its ITU zone from CTY.DAT -- as CQ WW takes its zone from
         the call. The text otherwise, as the base. *)
      function DomesticMultiplierHint(const aText: Str14): string; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesZone: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE ZONE OR THE SOCIETY -- the site file IARU-HF carries Call, Sect,
         UserText (read 2026-11-20), Sect holding the ITU zone or the
         society, as the log remembers one or the other. A zone is written
         in the file with its leading zero ('08') where the log remembers
         '8'; the prefill is that text as written.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   end;

implementation

uses
   uCabrilloExchange,
   uExchangeFields,
   (* IsZoneNumberOnly -- the hint's zone-only test, issue 209. *)
   uDomesticKey,
   SysUtils, uContestRegistry,
   (* EmitADIFField -- the tag spellings are ADIF's. *)
   uADIF,
   (* StringIsAllNumbersOrSpaces -- the shape's zone-or-society split. *)
   utils_text,
   (* IsSingleNonNumericToken -- the single-word test. *)
   uExchangeTokens,
   uTR4WStrings,
   uCanonicalExchange;

function TContestIARU.ParseReceivedExchange(const aText: string;
                                           const aSession: TReceivedExchangeSession;
                                           var aExch: ContestExchange;
                                           out aErrorMessage: string): boolean;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);

   (* NO SHAPE TEST -- THIS CONTEST'S SESSION ALWAYS PARSES
      RSTZoneOrSocietyExchange, its trait, and no DescribeSession
      states another, so the test that stood here was always true.
      Deleted at M11 S2 (plan F11). *)
   if (not StringIsAllNumbersOrSpaces(aText)) and
      IsSingleNonNumericToken(aText)          and
      (aExch.Zone = DUMMYZONE)                then
      begin
      aExch.Zone := aSession.ZoneOfCall(string(aExch.Callsign));
      end;
end;

procedure TContestIARU.CalculateQSOPoints(var aQso: ContestExchange);
var
   myITUZone: integer;
begin
   if aQso.DomesticQTH <> '' then
      begin
      (* A society station -- one point wherever it is. *)
      aQso.QSOPoints := 1;
      Exit;
      end;

   (* MY ITU ZONE FOR THIS QSO, never the stated MY ZONE -- issue 222, see
      the header. 0 is unknown and matches nothing. *)
   myITUZone := ScoringMyITUZone;
   if (myITUZone > 0) and (aQso.Zone = myITUZone) then
      begin
      aQso.QSOPoints := 1;
      end
   else if aQso.QTH.Continent = Station.MyContinent then
      begin
      aQso.QSOPoints := 3;
      end
   else
      begin
      aQso.QSOPoints := 5;
      end;
end;

function TContestIARU.GetDisplayName: string;
begin
   Result := 'IARU HF World Championship';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row IARU-HF: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestIARU.GetSchedule: string;
begin
   Result := '2nd full weekend of July at 12:00 UTC for 24h';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestIARU.GetCabrilloName: string;
begin
   Result := 'IARU-HF';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestIARU.GetADIFContestId: string;
begin
   Result := 'IARU-HF';
end;

(* STATED, NOT INHERITED -- M9a (2026-10-02): every contest class states its
   identity, and this is the value the row gave it. *)
function TContestIARU.GetFriendlyName: string;
begin
   Result := 'IARU HF World Championship';
end;

function TContestIARU.GetWA7BNMId: integer;
begin
   Result := 67;
end;

function TContestIARU.GetQRZRUId: integer;
begin
   Result := 33;
end;

function TContestIARU.GetSubmissionEmail: string;
begin
   Result := 'iaruhf@iaru.org';
end;

function TContestIARU.GetDomesticFileName: string;
begin
   Result := 'iaruhq';
end;

function TContestIARU.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestIARU.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrSocietyExchange;
end;

function TContestIARU.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestIARU.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrSociety(aText, aExch);
end;

procedure TContestIARU.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrZone(SendsStateAfterZone);
end;

function TContestIARU.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestIARU.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

(* THE EXCHANGE IS RST AND EITHER A SOCIETY ABBREVIATION OR AN ITU ZONE.

   WHICH ONE FOLLOWS FROM WHO IS SENDING, on both sides independently: a society
   station sends its abbreviation, everybody else sends a zone. So our side asks
   whether aMy.MyState is set and his side asks whether the QSO carried a QTH
   string -- the same question asked of the two stations. aMy.MyState here is
   what this SESSION sends, which DescribeSession leaves empty unless an
   abbreviation was stated for this contest.

   THE ZONE IS THE ITU ZONE, AND aMy.MyZone IS WHERE THAT LIVES.
   PostUnit.ZoneSentForThisContest resolves CQ-versus-ITU per contest and puts
   the answer there; Station.MyZone is the raw global and is always the CQ zone.
   Reading the snapshot here would re-break the very contest that made the
   distinction necessary. See the header of this unit.

   %-7u FOR HIS ZONE AND %-7d FOR OURS, reproduced exactly. His is a
   word from the QSO record, ours is a converted integer, and the legacy arm
   spelled them differently. The output is identical for every legal zone; the
   spellings are kept so a future reader diffing against the legacy sees no
   difference at all.

   BOTH COLUMNS ARE HELPERS (M11 S9c): the state-or-zone layout is
   uCabrilloExchange's, which the other RST-and-zone contests call too. *)
function TContestIARU.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestIARU.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

procedure TContestIARU.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

(* A HEADQUARTERS STATION'S SOCIETY GOES TO APP_TR4W_HQ -- M4, 2026-10-01,
   the IARU arm of postunit's EmitContestSpecificTailForExport, moved here.
   ADIF has no standard tag for an IARU society; this is TR4W's own, and
   import reads it back (with N1MM's APP_N1MM_HQ). PostUnit asks only for a
   non-empty QTH, and writes it, as the arm did. *)
function TContestIARU.EmitADIFContestFields(const aQso: ContestExchange): string;
begin
   Result := EmitADIFField('APP_TR4W_HQ', string(aQso.QTHString));
end;

(* The society or official a received exchange names, or ''. One word: typed
   entry takes no more, and refuses one of nine characters or longer. *)
function SocietyIn(const aReceived: string): string;
const
   LONGEST_SOCIETY = 8;
begin
   Result := UpperCase(NonNumericWords(aReceived));
   if (not IsSingleNonNumericToken(Result)) or
      (Length(Result) > LONGEST_SOCIETY)    then
      begin
      Result := '';
      end;
end;

(* IARU SENDS RST PLUS EITHER A ZONE OR A SOCIETY, and only the society is a
   QTH. The zone already arrived through ITUZ, and QTHString is what the export
   tail turns into APP_TR4W_HQ -- so storing a zone here put both a <QTH> and
   an <APP_TR4W_HQ> of '59 8' into every re-exported record, neither of which
   D7 wrote.

   A SOCIETY OR AN OFFICIAL IS STORED AS TYPED ENTRY STORES IT, in the QTH and
   in both domestic fields (issue 567): the points and the multiplier know one
   by its DomesticQTH, so with the QTH alone W1AW scored as an ordinary contact
   and earned no HQ multiplier. A word that holds a letter is one ('ARRL',
   'R1'); digits alone are a zone. APP_TR4W_HQ or APP_N1MM_HQ is asked only
   when the file has no received exchange: one that names a zone is what was
   copied, and a tag that disagrees with it does not make the station an HQ. *)
procedure TContestIARU.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                       const aSession: TADIFImportSession;
                                       var aExch: ContestExchange);
var
   received: string;
   society: string;
begin
   received := ExchangeFromSRXString(aTemps.SRX_String, aExch.RSTReceived);
   society := SocietyIn(received);
   if received = '' then
      begin
      society := SocietyIn(aTemps.APP_HQ);
      end;
   if society <> '' then
      begin
      aExch.QTHString   := ShortString(society);
      aExch.DomesticQTH := ShortString(society);
      aExch.DomMultQTH  := ShortString(society);
      end;
end;

(* A SOCIETY IS SENT ONLY WHEN IT WAS STATED FOR THIS CONTEST -- the "HQ or
   member" row of New Contest, or the contest's own .cfg or log.

   The sponsor: "All stations send a signal report and ITU zone.
   Headquarters stations ... send the abbreviation for their society instead
   of zone" (docs/ContestRules/ARRL/IARU-HF-Rules.pdf, rule 4). The
   station's everyday MY STATE is not a society, and was sent as one: NY4I's
   Cabrillo, CQ exchange and function keys read '599 FL' for '599 8'
   (2026-11-26, found by tr4w/test/export-test). *)
procedure TContestIARU.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   inherited DescribeSession(aStation, aSession);
   SendOnlyAStateStatedForThisContest(aStation, aSession);
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestIARU.CQExchangeDefault(const aStation: TStationContext): string;
begin
   if aStation.MyState <> '' then
      begin
      Result := ' 5NN ' + aStation.MyState;
      end
   else
      begin
      (* The ZONE THIS CONTEST SENDS -- the ITU zone, never a stated CQ MY
         ZONE (issue 225); what the export prints. *)
      Result := ' 5NN ' + SentZoneText(aStation);
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for BSCI.
   The same steps on ticking the box stood for BSCI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestIARU.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_HQ_OR_MEMBER);
   aPrompts.AskFieldWithCommentWhenInside('', ncfMyState);
end;

(* THE TOTALS WINDOW LABELS THE DOMESTIC MULTIPLIERS AS HQ STATIONS --
   uTotal's two IARU arms, moved here at M9a (2026-10-02): the HQ and member
   society stations are this contest's domestic multipliers. *)
function TContestIARU.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.DomesticMultsCaption := TC_HQMULTS;
   Result.DomesticMultsCaptionCW := 'CW HQ';
   Result.DomesticMultsCaptionPhone := 'Ph HQ';
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the zone, the arm
   it shared with CQ WW. See TContestBase.CanonicalReceivedExchange; the
   caller collapses the whitespace. *)
function TContestIARU.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   Result := RSTReceivedText(aQso) + ' ' + IntToStr(aQso.Zone);
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the ITU zones, at every
   station. What the trait's ITUZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. *)
function TContestIARU.ZoneMultiplierCount: integer;
begin
   Result := ITU_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestIARU.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

(* The sponsor's rule 5.2.2: "IARU member society HQ stations and officials do not count
   for zone multipliers." They are the multiplier of their own (5.2.1). The parse gives
   such a QSO the zone of its call, for the programs that read it, so the zone being
   there says nothing. Recognized as the points recognize one: by its DomesticQTH. *)
function TContestIARU.CountsAsMultiplier(const aQso: ContestExchange;
                                         aKind: RemainingMultiplierType): boolean;
begin
   Result := (aKind <> rmZone) or (aQso.DomesticQTH = '');
end;

function TContestIARU.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzITUZones;
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   WYSIWYGDomestic arm (the trait): the text as received is both the multiplier and
   the QTH, cut to the field's ten characters, and it is always found. *)
function TContestIARU.DomesticMultiplierFromQTH(const aText: Str20;
                                                var aMultiplier: Str10;
                                                var aQTH: Str10;
                                                var aFound: boolean): TDomesticQTHAnswer;
begin
   aMultiplier := aText;
   aQTH := aText;
   aFound := True;
   Result := dqaDecided;
end;

(* A DOMESTIC QTH TAKES THE PLACE OF THE DX MULTIPLIER -- M11 S6 part 1,
   moved from LOGDUPE.GetDXQTH's `= WYSIWYGDomestic` guard (the trait). See
   TContestBase.DomesticQTHReplacesDXMultiplier. *)
function TContestIARU.DomesticQTHReplacesDXMultiplier: boolean;
begin
   Result := True;
end;

function TContestIARU.DomesticMultiplierHint(const aText: Str14): string;
begin
   (* See the declaration. *)
   if IsZoneNumberOnly(aText) then
      begin
      Result := '';
      end
   else
      begin
      Result := inherited DomesticMultiplierHint(aText);
      end;
end;

function TContestIARU.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfSect]);
end;

function TContestIARU.CallHistorySiteName: string;
begin
   Result := 'IARU-HF';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestIARU.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestIARU.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: Several modes (no IARU HF rules on file); the operator picks. *)
function TContestIARU.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(IARU, TContestIARU);

end.
