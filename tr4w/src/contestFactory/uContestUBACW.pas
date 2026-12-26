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

(* THE UBA DX CONTEST, CW.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'uba';  WA7BNM: 261;  QRZRUID: 59;
   Pxm: BelgiumPrefixes;  ZnM: NoZoneMults;  AIE: NoInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTQSONumberAndPossibleDomesticQTHExchange;  XM: CQUBAEuropeanCountries;  QP: UBAQSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'UBA DX Contest, CW'

  Blank CABName and ADIFName resolve to the enum's spelling, 'UBA-DX-CW'.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7a) have moved since.

  THE RULES are docs/ContestRules/UBA/UBA-DX-Rules.txt (2027), and since
  2026-12-20 this class follows them where the row above did not:

   Section 6, points. A Belgian station (ON) scores 1 for ON, 2 for another
   European Union country and 3 for the rest of the world; everyone else
   scores 10 for ON, 3 for an EU country and 1 otherwise. The EU list is
   section 7's, uCallSignRoutines.UBACountry.
   Section 7, multipliers, once per band. A Belgian station: every DXCC
   country and every UBA section. Everyone else: the UBA sections, the
   Belgian prefixes and the EU countries. Only a Belgian station has a
   section, and XXX (not a UBA member) is no multiplier
   (CountsAsMultiplier). A Belgian entrant's sections earned nothing until
   2026-12-20.
   "QSOs with the Russian Federation and Belarus therefore count for 0 QSO
   points and 0 points for multipliers", for every entrant
   (CreditsWorkedStation). As in the SAC (NY4I, 2026-12-04), such a QSO is
   logged as an automatic X-QSO.
   Section 4, bands: 80, 40, 20, 15 and 10 m. This running is CW only.

  ITS IMPORT (issue 328, 2026-11-15): the QTH tag, else SRX_STRING less the
  received RST, with its number words (the serial) dropped, resolved through
  the domestic table -- uContestBase.ImportDomesticQTHWords. The exchange is
  RS(T), serial and a possible QTH (RSTQSONumberAndPossibleDomesticQTH), so
  the serial is never the QTH. It copied the RAW SRX_STRING into DomesticQTH
  until then, RST, serial and all. *)
unit uContestUBACW;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestUBACW = class(TContestBase)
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
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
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
      (* THE "I AM IN BELGIUM" BOX'S REGION -- see
         TContestBase.DescribeNewContestHome (issue 167, review M16). *)
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   private
      (* DOES THIS ENTRANT COUNT UBA'S EUROPEAN COUNTRIES? -- an entrant
         outside Belgium does (CQUBAEuropeanCountries, the trait); a Belgian
         counts every country (DescribeSession's CQDXCC). The key and the
         remaining-mults filter ask it (M11 S4). *)
      function CountsUBACountries: boolean;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE REMAINING-MULTS FILTER -- see
         TContestBase.ListsRemainingDXCountry (M11 S4). *)
      function ListsRemainingDXCountry(const aCountryID: DXMultiplierString;
                                       aContinent: ContinentType): boolean; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* A UBA SECTION COUNTS ONLY FROM A BELGIAN STATION, AND XXX NEVER -- see
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* RUSSIA AND BELARUS EARN NOTHING -- see
         TContestBase.CreditsWorkedStation. *)
      function CreditsWorkedStation(const aQso: ContestExchange): boolean; override;
      (* 80, 40, 20, 15 AND 10 M, CW -- see TContestBase.UsesBand and
         UsesMode. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   SysUtils, uContestRegistry, uCallSignRoutines,
   uTR4WStrings;

procedure TContestUBACW.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if Station.MyCountry = 'ON' then
      begin
      if rxCty = 'ON' then
         begin
         aQso.QSOPoints := 1;
         end
      else if UBACountry(rxCty) then
         begin
         aQso.QSOPoints := 2;
         end
      else
         begin
         aQso.QSOPoints := 3;
         end;
      Exit;
      end;

   if rxCty = 'ON' then
      begin
      aQso.QSOPoints := 10;
      end
   else if UBACountry(rxCty) then
      begin
      aQso.QSOPoints := 3;
      end
   else
      begin
      aQso.QSOPoints := 1;
      end;
end;

procedure TContestUBACW.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                        const aSession: TADIFImportSession;
                                        var aExch: ContestExchange);
var
   received: string;
begin
   (* See the header. A record with no QTH word keeps its DomesticQTH. *)
   ImportDomesticQTHWords(aTemps, aSession, aExch, received);
end;

function TContestUBACW.GetDisplayName: string;
begin
   Result := 'UBA DX Contest, CW';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row UBA-DX-CW: status verified; rules
   https://www.uba.be/en/hf/contest-rules/uba-dx-contest; rules year
   2026/2027. Section 2: "starts every year on the last Saturday of February",
   "From 13:00 UTC on Saturday to 13:00 UTC on Sunday". It said the 4th
   Saturday until 2026-12-20, which is a week early where February has five
   (2048 is the next). *)
function TContestUBACW.GetSchedule: string;
begin
   Result := 'last Saturday of February at 13:00 UTC for 24h';
end;

function TContestUBACW.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'UBA-DX-CW';
end;

function TContestUBACW.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'UBA-DX-CW';
end;

function TContestUBACW.GetWA7BNMId: integer;
begin
   Result := 261;
end;

function TContestUBACW.GetQRZRUId: integer;
begin
   Result := 59;
end;

function TContestUBACW.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestUBACW.GetDomesticFileName: string;
begin
   Result := 'uba';
end;

function TContestUBACW.GetFriendlyName: string;
begin
   Result := 'UBA DX Contest, CW';
end;

function TContestUBACW.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestUBACW.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberAndPossibleDomesticQTHExchange;
end;

function TContestUBACW.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestUBACW.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumberAndPossibleDomesticQTH(aText, aExch);
end;

function TContestUBACW.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestUBACW.GetADIFSentExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumberState(aMy, aQso);
end;

procedure TContestUBACW.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
   aSent.State;
end;

function TContestUBACW.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumberState(aMy, aQso, aCtx);
end;

function TContestUBACW.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberQTH(aMy, aQso, aCtx);
end;

function TContestUBACW.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfCountsDomesticCountries];
end;

function TContestUBACW.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named UBACW, UBASSB; each of them holds its own
   copy (design 1.4), so a sponsor changing one changes one. *)
procedure TContestUBACW.DescribeSession(const aStation: TStationContext;
                                        aSession: TSessionDefaults);
begin
   aSession.LiteralDomesticQTH := True;
   (* THE DOMESTIC FILE IS THE CLASS'S OWN ANSWER (UsesDomesticFile); the
      statement here went with the domestic kind, M11 S6 part 2. *)
   if aStation.MyCountry = 'ON' then
      begin
      aSession.Band := Band80;
      end;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestUBACW.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN # ' + aStation.MyState;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for UBASSB.
   The same steps on ticking the box stood for ARI_DX, CANADA_DAY,
   CANADA_WINTER, HELVETIA, KINGOFSPAINCW, KINGOFSPAINSSB, PACC, UBASSB.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestUBACW.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_BELGIUM);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURPROVINCEID, ncfMyState);
end;

(* THE "I AM IN BELGIUM" BOX IS ON -- issue 167, review M16 (2026-11-16): the
   country this class's own station tests ask (Station.MyCountry = 'ON'), so
   the box and the scoring that follows from it name one region. *)
function TContestUBACW.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   aHome.Countries := 'ON';
   aHome.Continent := UnknownContinent;
   aHome.HomeIsInside := True;
   Result := True;
end;

(* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- M11 S3 part 2,
   2026-10-14. Yes for an entrant outside Belgium; none for a Belgian one.
   This is the station test DescribeSession chose the session's prefix kind
   by, until that kind was deleted; PrefixMultiplierKey asks it, so the two
   cannot disagree. *)
function TContestUBACW.HasPrefixMultiplier: boolean;
begin
   Result := Station.MyCountry <> 'ON';
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   Belgian prefixes for an entrant outside Belgium -- SetPrefix's
   `BelgiumPrefixes` arm; none for a Belgian entrant, whose session
   DescribeSession gave NoPrefixMults. The station test is HasPrefixMultiplier's. *)
function TContestUBACW.PrefixMultiplierKey(const aQso: ContestExchange;
                                           out aKey: PrefixMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not HasPrefixMultiplier then
      begin
      Exit;
      end;
   if aQso.QTH.CountryID = 'ON' then
      begin
      aKey := aQso.QTH.Prefix;
      Result := True;
      end;
end;

(* THE STATION TEST -- DescribeSession's, asked of Station. See the declaration. *)
function TContestUBACW.CountsUBACountries: boolean;
begin
   Result := Station.MyCountry <> 'ON';
end;

(* THE REMAINING-MULTS FILTER -- M11 S4, 2026-10-14, moved from
   uMults.FillVisibleBytes. UBA's list for an entrant outside Belgium, as the
   window's CQUBAEuropeanCountries filter did; no filter for a Belgian. *)
function TContestUBACW.ListsRemainingDXCountry(const aCountryID: DXMultiplierString;
                                               aContinent: ContinentType): boolean;
begin
   (* Russia and Belarus never count (2026-12-20), so are never listed; the EU
      list holds neither. *)
   Result := (not RussiaOrBelarusCountry(string(aCountryID))) and
             ((not CountsUBACountries) or UBACountry(string(aCountryID)));
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQUBAEuropeanCountries`) and, for a Belgian entrant,
   the kind its DescribeSession stated (`CQDXCC`) -- a DX multiplier either
   way -- until the kind was deleted. *)
function TContestUBACW.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   UBA's European countries (uCallSignRoutines.UBACountry) for an entrant
   outside Belgium -- the trait's CQUBAEuropeanCountries; every country for a
   Belgian, whose DescribeSession stated CQDXCC. Russia and Belarus give no key
   (2026-12-20), so the needs hint asks no one to work them; the credit itself
   is refused by CreditsWorkedStation. *)
function TContestUBACW.DXMultiplierKey(const aQso: ContestExchange;
                                       out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if RussiaOrBelarusCountry(string(aQso.QTH.CountryID)) then
      begin
      Exit;
      end;
   if not CountsUBACountries or
      UBACountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;


(* THE UBA SECTION IS LOOKED UP IN uba.dom FOR EVERY ENTRANT -- section 7
   counts "All UBA sections once on each band" for a Belgian station and for
   everyone else alike. An ON entrant was told no file until 2026-12-20, so
   his sections earned nothing and any text was taken for one. A station that
   sends no section is not asked for one (the parser's QTH is optional), and
   XXX is accepted (LOGDUPE.FoundDomesticQTH). *)
function TContestUBACW.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* WHICH QSO'S SECTION IS A MULTIPLIER -- section 5: only "Stations on Belgian
   territory" send one, and section 7: "XXX used by non-UBA members does NOT
   count as a multiplier". Typed entry refuses a text uba.dom does not list,
   but a real section typed against a foreign call, or a QTH an import keeps
   as written, reaches the sheet; the worked country decides here. *)
function TContestUBACW.CountsAsMultiplier(const aQso: ContestExchange;
                                          aKind: RemainingMultiplierType): boolean;
begin
   Result := inherited CountsAsMultiplier(aQso, aKind);
   if aKind = rmDomestic then
      begin
      Result := Result                                               and
                (aQso.QTH.CountryID = 'ON')                          and
                (not UnicodeSameText(string(aQso.QTHString), 'XXX')) and
                (not UnicodeSameText(string(aQso.DomMultQTH), 'XXX'));
      end;
end;

(* "QSOs with the Russian Federation and Belarus therefore count for 0 QSO
   points and 0 points for multipliers." For every entrant: 0 points and no
   multiplier of any kind, and an automatic X-QSO (QSOIsOffContest). *)
function TContestUBACW.CreditsWorkedStation(const aQso: ContestExchange): boolean;
begin
   Result := not RussiaOrBelarusCountry(string(aQso.QTH.CountryID));
end;

(* Section 4: "Bands to be used: 80, 40, 20, 15 and 10 meters." *)
function TContestUBACW.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

(* The CW weekend. *)
function TContestUBACW.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = CW;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and QTH and the DX multiplier, and the
   prefix multiplier for an entrant outside Belgium (HasPrefixMultiplier). *)
function TContestUBACW.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColQTH];
   if HasPrefixMultiplier then
      begin
      Include(Result, logColPrefixMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestUBACW.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   CW: the UBA DX CW weekend, by its id. *)
function TContestUBACW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(UBACW, TContestUBACW);

end.
