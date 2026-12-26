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

(* BRITISH COLUMBIA QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 've7_cty';  WA7BNM: 269;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 16;  AE: RSTDomesticQTHExchange;
   XM: NoDXMults;  QP: BCQPQSOPointMethod;  ADIFName: 'BC-QSO-PARTY';  CABName: '';
   FriendlyName: 'British Columbia QSO Party'

  ITS CABName IS BLANK IN THE ROW AND BLANK IS NOT THE ANSWER. PostUnit's rule,
  reproduced by TContestBase.GetCabrilloName, is that an empty CABName means
  ContestTypeSA[ct] -- which for this contest is the four letters BCQP, so that
  is what a submitted log's CONTEST: line read. Since 2026-10-19 it is
  WA7BNM's BC-QSO-PARTY (see GetCabrilloName).
  ADIFName is 'BC-QSO-PARTY', ADIF 3.1.7's id, since 2026-09-29.

  ITS FORMER ADIF ID IS 'BCQP'. The ADIF id was blank until 2026-09-29, and
  while it was, ADIF export fell back to the enum's spelling -- so every file
  exported before then carries CONTEST_ID 'BCQP'. Import accepts it, export
  never writes it: NY4I, "Yes support old spellings."

  ---------------------------------------------------------------------------
  A QUESTION OWED TO NY4I: THIS IS A CANADIAN PROVINCE AND THE PROGRAM CALLS IT
  A US QSO PARTY.

  TContestBase.GetIsUSQSOParty answers ContestsArray[c].P <> 0, and this row
  has P: 16 -- an index into QSOParties, whose sixteenth entry is
  (InsideStateDOMFile: 've7'; StateName: 'VE7'). So the flag that is named "US
  QSO party" is True for British Columbia today, and has been for as long as
  the row has existed.

  NOTHING IS CHANGED HERE. TContestStateQSOPartyBase states True unconditionally
  and this class inherits that, so the answer is exactly what it was before the
  move. Changing it is not a tidy-up: the P index also selects the domestic
  file, and IsUSQSOParty is read where multiplier and country handling are
  decided, so flipping it could move scoring in a way NO GATE IN THIS TREE
  WOULD SEE -- the golden corpus is blind to scoring and test-contest-factory
  compares against the legacy arm, which has the same flag.

  So it is reported, not decided.

  ---------------------------------------------------------------------------
  ITS HOST STATE IS STATED AS 'BC' AND THE DERIVATION WOULD SAY NOTHING AT ALL.

  VC.USQSOPartyStateName (deleted at M10 S6) returned a StateName only when it
  was TWO characters, to keep the multi-state and non-US rows ('7th area',
  'IN7QPNE', 'VE7') out of an ADIF STATE field. This party's StateName is the
  three-letter 'VE7', so the derivation answered '' -- and
  TContestStateQSOPartyBase makes GetHostState abstract precisely so a party
  cannot inherit a blank.

  'BC' is the province's postal code, which is what ADIF's STATE field carries
  for a Canadian station. From M10 S6 until Q89 uADIF.GetStateForContest
  asked this class's QSOPartyArea ('VE7') with a two-letter test, so a BCQP
  log exported no STATE at all.

  Q89 (NY4I, 2026-10-16): "so yes" -- STATE is "the contacted station's
  Primary Administrative Subdivision (e.g. US State, JA Island, VE
  Province)" -- the WORKED station's (Q76). So a BCQP QSO with a BC regional
  district exports STATE:BC (the state-party base's ADIFCountyState is this
  HostState), an out-of-province station its own state or province, and DX
  none. THE COUNTY DOES NOT FOLLOW: ADIF's CNTY
  is an enumeration with nothing defined for Canada, so WritesADIFCounty is
  False below and the regional district reaches the sponsor in the Cabrillo
  exchange only.

  ---------------------------------------------------------------------------
  NO COUNTY-LINE MAXIMUM IS ESTABLISHED FOR THIS PARTY, so it inherits
  TContestStateQSOPartyBase's CountyLineCountiesUnlimited -- exactly what TR4W
  does today, because nothing in the program has ever counted the queued
  counties.

  ITS ROW CARRIES NO CountyLineAllowed FIELD AT ALL, so the array's boolean
  reads False. THAT MEANS UNKNOWN, NOT ZERO. Nobody has looked the rule up; a
  number here would have to come from the sponsor's published rules the way
  Florida's two and California's four did. Deriving one from the boolean is the
  defect that made a contest start refusing a two-QTH exchange the moment it
  got a class.

  ---------------------------------------------------------------------------
  THE 2026 RULES, CHECKED AGAINST THE SPONSOR (#88, 2026-10-26). The texts
  are docs/ContestRules/QSOParties/BritishColumbia/ (the rules page, the FAQ
  and the district list).

  POINTS -- "2 points for Phone QSOs; 4 points for CW QSOs" (the FAQ: "CW
    contacts are worth 4 points. SSB contacts are worth 2 points."). FM is
    phone.

  BANDS AND MODES -- "Contest bands: 160m to 10m, no WARC bands. Contest
    modes: Phone and CW". UsesBand, UsesMode; a digital QSO is an automatic
    X-QSO. Until #88 the legacy BCQPQSOPointMethod's phone-versus-not test
    gave digital the CW value, 4.

  VA7ODX -- "Any QSO with the Orca DXCC station, VA7ODX, will be worth an
    additional 20 points. Bonus points are added after calculating QSO points
    and location multipliers." The FAQ's example: ((100 x 4) x 33) + (5 x
    20). "The same station may be worked for QSO points on each band on CW
    and Phone", so a declared bonus station paid ONCE ON EACH BAND IN EACH
    MODE (bsOncePerBandAndMode), by a contact that is neither a dupe nor an
    X-QSO (CountsTowardBonus). The legacy arm's commented-out per-QSO +20 is
    replaced by it.

  DC IS MARYLAND -- "Maryland and DC are lumped together as MD." ve7.dom
    (the in-province file, where states are multipliers) maps Dc > Md.

  MULTIPLIERS (NY4I, 2026-11-20, quoting the sponsor) -- "For BC stations:
    43 British Columbia electoral districts; 13 Canadian provinces/
    territories: NL, PE, NS, NB, QC, ON, MB, SK, AB, BC, YT, NT, NU; and US
    states, including Hawaii and Alaska. Maryland and DC are lumped together
    as MD." "For non-BC stations: 43 British Columbia electoral districts."
    Once per band and mode (cfMultByBand, cfMultByMode).
      The data already said so: ve7.dom is the 43 districts (ve7_cty.dom),
    S50 (Alaska and Hawaii included), P13 (with Bc) and Dc > Md; a DX QSO
    earns none (CountsAsMultiplier).
      BC IS ONE OF THE 13, AND A BC STATION NEVER SENDS "BC" -- it sends its
    district. So the province BC is reachable only if a district QSO also
    earns it: AdditionalDomesticMultiplierKey, issue 317's second key
    (InStateCountyEarnsHostState), for a BC entrant only, in the district's
    band-and-mode scope -- the shape Alabama, Kentucky and Iowa use. THAT IS
    A READING of the sponsor's list, not a sentence of it: the rules do not
    say how BC is earned. A station typing "BC" itself (P12's alias) is the
    BC multiplier directly, as before.

  THE DISTRICTS ARE THE 43 CURRENT ONES AND NOTHING ELSE -- NY4I on #88,
    2026-11-19, giving the sponsor's table: "this is the whole list. Any
    historical items are now moot." ve7_cty.dom holds exactly those 43 codes
    with their names, in the sponsor's order (Districts.txt: "these
    districts came into effect in 2025 and are used for the 2026 BCQP and
    until further notice"). The 14 codes the October 2025 redistribution
    retired (ABF, BUS, CSN, KTC, KOC, LAA, MMF, NWB, NOS, NVA, RIC, SWK, STR,
    VAS) are removed, with no alias: a rescored older log loses them. *)
unit uContestBritishColumbiaQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase;

type
   TContestBritishColumbiaQP = class(TContestStateQSOPartyBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same answer -- but the base makes it
         abstract for state parties precisely so that answer is never an
         accident. *)
      function GetHostState: string; override;

      (* THE WHOLE ContestsArray ROW, STATED HERE.

         NY4I, 2026-09-29: "all the info in [the row] should go into the contest
         class." Every getter below returns what the array holds today, so this
         changes no behaviour -- it moves the ANSWER, so that reading this one
         file tells you what the contest is without cross-referencing a 185-row
         table by enum position.

         THE ROW IS NOT DELETED AND MUST NOT BE. It still answers for every
         contest that has no class, and for every accessor a class does not
         override. *)
      function GetCabrilloName: string; override;
      function GetADIFContestId: string; override;
      function GetFormerADIFContestIds: TContestIdList; override;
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

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetInStateDomesticFileName: string; override;
      function GetQSOPartyArea: string; override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* VA7ODX, 20 once on each band in each mode -- the header. *)
      function GetBonusStations: TBonusStationList; override;

      (* A VA7ODX contact pays only if it is neither a dupe nor an X-QSO --
         the header. *)
      function CountsTowardBonus(const aQso: ContestExchange): boolean; override;
   public
      (* 160-10 m without WARC -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;

      (* CW and phone (FM is phone); no digital -- the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;

      (* A DX STATION EARNS NO MULTIPLIER -- logdupe's SetMultFlags rule for
         this contest (4.98.2, "no mults for dx"), moved here at M8. It
         tested the multiplier QTH for the LOWER-CASE 'dx', case-sensitively,
         against a file (ve7.dom) that maps `dx=DX` -- so it never fired, and
         an in-province station's DX contact earned a DX domestic multiplier.
         Q49 (NY4I, 2026-10-16) with Q84 ("ignore case"): the rule asks
         uContestBase.DomesticMultiplierIsDX, the one case-blind test New
         York and Indiana ask too. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;

      (* A BC ENTRANT'S DISTRICT QSO ALSO EARNS BC -- issue 317's second
         domestic key; the header (MULTIPLIERS, 2026-11-20). *)
      function AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                               out aKey: string): boolean; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* NO IN/OUT BOX YET -- issue 217; see the body. *)
      function DescribeNewContestHostArea(out aArea: TNewContestHostArea): boolean; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
      (* NO ADIF CNTY -- ADIF defines no Canadian secondary subdivision (Q89).
         See TContestBase.WritesADIFCounty and the unit header. *)
      function WritesADIFCounty: boolean; override;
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
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uTR4WStrings;

function TContestBritishColumbiaQP.CountsAsMultiplier(const aQso: ContestExchange;
                                                      aKind: RemainingMultiplierType): boolean;
begin
   (* Every kind: the legacy rule returned before any flag was set. *)
   Result := not DomesticMultiplierIsDX(string(aQso.DomMultQTH));
end;

(* A BC entrant's QSO with a BC district also earns the province BC, in the
   district's band-and-mode scope -- the header. Outside BC the multipliers
   are the districts alone, and the helper answers False there. *)
function TContestBritishColumbiaQP.AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                                                   out aKey: string): boolean;
begin
   Result := InStateCountyEarnsHostState(aQso, aKey);
end;

function TContestBritishColumbiaQP.GetDisplayName: string;
begin
   Result := 'British Columbia QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row BCQP: status candidate; rules
   https://www.orcadxcc.org/bcqp_rules.html; rules year 2026. CANDIDATE:
   date from a calendar, not yet checked against the sponsor's rules. *)
function TContestBritishColumbiaQP.GetSchedule: string;
begin
   Result := '1st full weekend of February at 16:00 UTC for 12h; ' +
             '1st full weekend of February +1d at 16:00 UTC for 8h';
end;

function TContestBritishColumbiaQP.GetHostState: string;
begin
   Result := 'BC';
end;

function TContestBritishColumbiaQP.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 269), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'BCQP', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'BC-QSO-PARTY';
end;

function TContestBritishColumbiaQP.GetADIFContestId: string;
begin
   (* STATED, NOT LEFT BLANK. The row held '' until 2026-09-29; ADIF 3.1.7
      defines BC-QSO-PARTY and NY4I had VC.pas corrected.

      ADIFName IS WHAT ADIF EXPORT WRITES AS CONTEST_ID (NY4I, who wrote
      that code), and it is also what import matches on. A BLANK IS NOT
      'no id' -- export falls back to the contest's quoted name -- so a
      blank row still produced a CONTEST_ID, just not the standard one.
      Stating it means the exported file now carries the ADIF identifier
      a sponsor's robot expects, and the class cannot drift from it. *)
   Result := 'BC-QSO-PARTY';
end;

function TContestBritishColumbiaQP.GetFormerADIFContestIds: TContestIdList;
begin
   (* What ADIF export wrote while the row's ADIFName was blank: the enum's
      spelling. See the unit header. *)
   Result := ContestIdList(['BCQP']);
end;

function TContestBritishColumbiaQP.GetWA7BNMId: integer;
begin
   Result := 269;
end;

function TContestBritishColumbiaQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestBritishColumbiaQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestBritishColumbiaQP.GetDomesticFileName: string;
begin
   Result := 've7_cty';
end;

function TContestBritishColumbiaQP.GetFriendlyName: string;
begin
   Result := 'British Columbia QSO Party';
end;

function TContestBritishColumbiaQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestBritishColumbiaQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHExchange;
end;

function TContestBritishColumbiaQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   (* "British Columbia stations send: RS(T) and District ... Non-British
      Columbia stations send: RS(T) and state/province/territory or DX": no
      serial number is carried (2026-11-20 audit; it was declared since D7). *)
   Result := ExchangeFieldsRSTQTH;
end;

function TContestBritishColumbiaQP.ParseReceivedExchangeFormat(const aText: string;
                                                               aParsers: TExchangeParsers;
                                                               var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
end;

procedure TContestBritishColumbiaQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestBritishColumbiaQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestBritishColumbiaQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrDX(aMy, aQso);
end;

procedure TContestBritishColumbiaQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrDX;
end;

function TContestBritishColumbiaQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                           const aQso: ContestExchange;
                                                           const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrDX(aMy, aQso, aCtx);
end;

function TContestBritishColumbiaQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                               const aQso: ContestExchange;
                                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
end;

function TContestBritishColumbiaQP.GetInStateDomesticFileName: string;
begin
   Result := 've7';
end;

function TContestBritishColumbiaQP.GetQSOPartyArea: string;
begin
   Result := 'VE7';
end;

function TContestBritishColumbiaQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfMultByMode];
end;

(* CW 4, PHONE 2 -- the header. FM is phone. A digital QSO never reaches here
   (UsesMode), nor an off-band one (UsesBand), nor a station an
   out-of-province entrant may not credit (CreditsWorkedStation). Both and
   NoMode are not modes a contact is made in. The VA7ODX bonus is not a
   point here: it is added after the multiplication (GetBonusStations). *)
procedure TContestBritishColumbiaQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW:
         begin
         aQso.QSOPoints := 4;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 2;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestBritishColumbiaQP.GetBonusStations: TBonusStationList;
begin
   Result := nil;
   SetLength(Result, 1);
   Result[0].Call := 'VA7ODX';
   Result[0].Points := 20;
   Result[0].Scope := bsOncePerBandAndMode;
end;

(* A VALID CONTACT ONLY: not a dupe, and not an X-QSO -- off the bands, off
   the modes, or marked by the operator (QSOIsXQSO, the one predicate). The
   application's view already leaves X-QSOs out; this says so for any view. *)
function TContestBritishColumbiaQP.CountsTowardBonus(const aQso: ContestExchange): boolean;
begin
   Result := IsCreditedContact(aQso);
end;

function TContestBritishColumbiaQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10];
end;

(* "Contest modes: Phone and CW". Any submode of CW, Phone or FM is credited
   -- eNoMode and eData included, as the contract asks -- and no submode of
   Digital is. An identity fact: no station is asked. *)
function TContestBritishColumbiaQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM];
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestBritishColumbiaQP.DescribeSession(const aStation: TStationContext;
                                                    aSession: TSessionDefaults);
begin
   (* No DX multiplier: the trait's NoDXMults, which this restated until
      M11 S2 (plan 1.3). *)
   if aStation.MyCountry = 'VE7' then
      begin
      aSession.AddDomesticCountry('VE7');
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestBritishColumbiaQP.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURISTRICTIFINVE7, ncfMyState);
end;

(* FREE ENTRY STAYS -- issue 217. The box offers "a state, a province or DX"
   to a station outside the area, and this party's prompt asks for a state
   or province only: whether a DX station may enter, and what it then sends,
   is the sponsor's rule and is not settled here. The district list exists
   (ve7_cty.dom); stating True is all it takes once that is answered. *)
function TContestBritishColumbiaQP.DescribeNewContestHostArea(out aArea: TNewContestHostArea): boolean;
begin
   Result := inherited DescribeNewContestHostArea(aArea);
   Result := False;
end;

(* ONE SEARCH-AND-POUNCE ENTRY MAY CARRY SEVERAL QTHs, at every station --
   M11 S7, 2026-10-14. It was the session's RSTDomesticQTH shape; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestBritishColumbiaQP.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := True;
end;

(* ADIF's CNTY enumeration (3.1.6 III.B.22) defines Alaska, Hawaii, the USA,
   the Russian entities, Ukraine, Japan, New Zealand and Spain -- nothing for
   Canada (DXCC 1). A BC regional district written as CNTY would be a value
   the specification does not allow (Q89, NY4I 2026-10-16). *)
function TContestBritishColumbiaQP.WritesADIFCounty: boolean;
begin
   Result := False;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the district, province, state or country. *)
function TContestBritishColumbiaQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestBritishColumbiaQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW and phone (FM) are credited; the entrant picks the category. *)
function TContestBritishColumbiaQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(BCQP, TContestBritishColumbiaQP);

end.
