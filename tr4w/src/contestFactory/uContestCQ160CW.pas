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

(* THE CQ 160-METER CONTEST, CW.

  The ContestsArray row this class states, verbatim:

   Email: '160CW@kkn.net';  DF: 's48p14dc';  WA7BNM: 232;  QRZRUID: 311;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: ZoneInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTZoneOrDomesticQTH;  XM: CQDXCCWithNoUSAOrCanada;  QP: CQ160QSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'CQ 160-Meter Contest, CW'

  Blank CABName and ADIFName resolve to the enum's spelling, 'CQ-160-CW'.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7a) have moved since.

  SCORING, transcribed from CQ160QSOPointMethod (4.77.6):

      same country 2, else same continent 5, else 10.
  ITS IMPORT (issue 328, 2026-11-15): the QTH tag, else SRX_STRING less the
  received RST, with its number words dropped, resolved through the domestic
  table -- uContestBase.ImportDomesticQTHWords. A word of digits is the zone
  a DX station sends (RSTZoneOrDomesticQTH reads it so typed), never a QTH,
  and an SRX_STRING that is only the RST stores nothing. It copied the RAW
  SRX_STRING into DomesticQTH until then, so TR4W's own '599 CT' came back
  as '599 CT' and an RST-only record as '599'. *)
unit uContestCQ160CW;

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
   TContestCQ160CW = class(TContestBase)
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
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* 160 m and nothing else -- Q71; see the body. *)
      function UsesBand(aBand: BandType): boolean; override;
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
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE STATE, PROVINCE OR ZONE -- the site file CQ-160-CW carries Call, Exch1,
         UserText (read 2026-11-20): a state or province, or a CQ zone for a
         DX station (written with a leading zero, "08"), as the log remembers
         one or the other. The SSB file is INFERRED, not sampled.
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
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uDXMultiplierKey,
   SysUtils, uContestRegistry,
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings,
   uCanonicalExchange;

procedure TContestCQ160CW.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if rxCty = Station.MyCountry then
      begin
      aQso.QSOPoints := 2;
      end
   else if (rxCty <> Station.MyCountry) and
           (aQso.QTH.Continent = Station.MyContinent) then
      begin
      aQso.QSOPoints := 5;
      end
   else
      begin
      aQso.QSOPoints := 10;
      end;
end;

procedure TContestCQ160CW.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                          const aSession: TADIFImportSession;
                                          var aExch: ContestExchange);
var
   received: string;
begin
   (* See the header. A record with no QTH word keeps its DomesticQTH. *)
   ImportDomesticQTHWords(aTemps, aSession, aExch, received);
end;

function TContestCQ160CW.GetDisplayName: string;
begin
   Result := 'CQ 160-Meter Contest, CW';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-160-CW: status candidate; rules
   https://cq160.com/rules/rules_cq160_2026.pdf; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestCQ160CW.GetSchedule: string;
begin
   Result := '4th Friday of January at 22:00 UTC for 48h';
end;

function TContestCQ160CW.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'CQ-160-CW';
end;

function TContestCQ160CW.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'CQ-160-CW';
end;

function TContestCQ160CW.GetWA7BNMId: integer;
begin
   Result := 232;
end;

function TContestCQ160CW.GetQRZRUId: integer;
begin
   Result := 311;
end;

function TContestCQ160CW.GetSubmissionEmail: string;
begin
   Result := '160CW@kkn.net';
end;

function TContestCQ160CW.GetDomesticFileName: string;
begin
   Result := 's48p14dc';
end;

function TContestCQ160CW.GetFriendlyName: string;
begin
   Result := 'CQ 160-Meter Contest, CW';
end;

function TContestCQ160CW.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCQ160CW.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestCQ160CW.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestCQ160CW.ParseReceivedExchangeFormat(const aText: string;
                                                     aParsers: TExchangeParsers;
                                                     var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestCQ160CW.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCQ160CW.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestCQ160CW.GetADIFSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTZoneOrState(aMy, aQso);
end;

procedure TContestCQ160CW.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

function TContestCQ160CW.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestCQ160CW.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange;
                                                     const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestCQ160CW.GetFlags: TContestFlags;
begin
   Result := [cfCQZoneMode];
end;

function TContestCQ160CW.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* 160 M AND NOTHING ELSE -- Q71, NY4I 2026-10-15: "a 1.8 MHz contest like
   this (and ARRL-160 or CQ-160) would only allow points for 160." The class
   credited every band, as its row always had. A QSO on any other band is
   logged, scores 0 and earns no multiplier (design 7.4). The SSB running
   states the same in its own class (design 1.4). *)
function TContestCQ160CW.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band160;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named CQ160SSB, CQ160CW; each of them holds its own
   copy (design 1.4), so a sponsor changing one changes one. *)
procedure TContestCQ160CW.DescribeSession(const aStation: TStationContext;
                                          aSession: TSessionDefaults);
begin
   aSession.MultipleBands := False;
   aSession.AddDomesticCountries(DomesticCountriesKVE);
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestCQ160CW.CQExchangeDefault(const aStation: TStationContext): string;
begin
   if aStation.MyState <> '' then
      begin
      Result := ' 5NN ' + aStation.MyState;
      end
   else
      begin
      Result := ' 5NN ' + aStation.MyZoneText;
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL10, ARRL160,
   ARRL_RTTY_ROUNDUP, CQ160SSB, CQWWRTTY.
   The same steps on ticking the box stood for CQ160SSB, CQWWRTTY.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestCQ160CW.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxSendsStateOrProvince);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS THIS CONTEST'S DOMESTIC LIST -- issue
   167; the continent until review M16 (2026-11-16). Ticking it asks for a
   US state or Canadian province, which only the stations of
   DescribeSession's list (K, VE) send: an XE entrant ticking it was not
   questioned. *)
function TContestCQ160CW.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the state or
   section. The SSB running was never named there, and is not here. See
   TContestBase.CanonicalReceivedExchange; the caller collapses the
   whitespace. *)
function TContestCQ160CW.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   Result := RSTReceivedText(aQso) + ' ' + Trim(string(aQso.QTHString));
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCCWithNoUSAOrCanada`) until the kind was deleted. *)
function TContestCQ160CW.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the USA and Canada -- the CQDXCCWithNoUSAOrCanada arm. *)
function TContestCQ160CW.DXMultiplierKey(const aQso: ContestExchange;
                                         out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not IsUSAOrCanadaCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestCQ160CW.UsesDomesticFile: boolean;
begin
   Result := True;
end;

function TContestCQ160CW.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestCQ160CW.CallHistorySiteName: string;
begin
   Result := 'CQ-160-CW';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the state, province or zone and the DX multiplier. *)
function TContestCQ160CW.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColZoneMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQ160CW.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. CW: the CW running. *)
function TContestCQ160CW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(CQ160CW, TContestCQ160CW);

end.
