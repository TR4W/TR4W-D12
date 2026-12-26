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

(* WASHINGTON STATE SALMON RUN -- WASHINGTON'S STATE QSO PARTY.

  It does not say "QSO party" in its name, and it is one: it has its own entry
  in QSOParties (index 9, StateName 'WA', county files washington.dom and
  washington_cty.dom), so the inherited IsUSQSOParty already answered True
  before this class existed.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'washington_cty';  WA7BNM: 126;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 9;  AE: RSTDomesticOrDXQTHExchange;
   XM: NoDXMults;  QP: SalmonRunQSOPointMethod;  ADIFName: 'WA-QSO-PARTY';
   CABName: 'WA-SALMON-RUN';  FriendlyName: 'Washington State Salmon Run'

  ---------------------------------------------------------------------------
  THE ROW IS NOT WHAT A RUNNING CONTEST USES FOR TWO OF THESE FIELDS, AND THE
  CLASS STATES THE ROW ANYWAY.

  FCONTEST's SALMONRUN arm rewrites them at setup, by where the operator is:

    in Washington      ActiveExchange := RSTDomesticOrDXQTHExchange
                       ActiveDXMult   := ARRLDXCCWithNoUSAOrCanada
    outside it         ActiveExchange := RSTDomesticQTHExchange
                       (DX multiplier left at the row's NoDXMults)

  That decision reads a file (FoundMyStateInDomFile), which is setup work and
  belongs to FCONTEST until the setup migration; a contest class that read it
  could not be constructed in a test. Nothing outside the factory reads these
  accessors today -- setup reads ContestsArray and then FCONTEST adjusts -- so
  stating the row here changes nothing. It does mean GetExchangeKind
  describes the ROW, not an in-state operator's contest. (The DX kind it
  paired with is deleted, M11 S4 part 2: HasDXMultiplier answers for the
  station, in state only.)

  ---------------------------------------------------------------------------
  ===========================================================================
  THIS CLASS DELIBERATELY CHANGES THE SCORE, ON NY4I'S RULING OF 2026-09-29:
  the Salmon Run scores on the sponsor's CURRENT rules,
  https://salmonrun.wwdxc.org/rules/, and no longer on the legacy arm.

  WHAT THE LEGACY ARM DID, identical in D7 and in LOGSTUFF until M10 S3
  deleted the legacy scoring case (SalmonRunQSOPointMethod):
      if Mode = CW then 4 else 2
  so CW scored FOUR, and every other mode -- digital included -- scored two.

  WHAT THE SPONSOR PUBLISHES, and what this class implements:
      "QSO POINTS  2 points for Phone  3 points for CW"
      "Contest Modes: Phone and CW. We cannot accept WJST modes (e.g.
       FT-8/FT-4) because they do not provide the proper exchange."
  So CW 3 and phone 2. DIGITAL WAS SCORED 0 from NY4I's ruling of 2026-09-29;
  since 2026-11-20 (NY4I: "Correct. Just CW and Phone.") it is REFUSED --
  UsesMode, an automatic X-QSO: 0 points, no multiplier, no dupe slot, no
  W7DX bonus.

  FM IS SCORED AS PHONE, 2, AND THAT IS THIS CLASS'S READING, NOT A RULING.
  The sponsor's modes are "Phone and CW"; FM is a phone emission, and 6 metres
  is a contest band, so an FM contact is a phone contact there. It is written
  out because FixedModePoints files FM under "everything else" -- which would
  have scored it with digital, at 0.

  THE W7DX BONUS -- IMPLEMENTED AT M6 (2026-10-02; design Q5), the gap this
  header recorded until the final-score seam existed. The sponsor, read
  2026-10-02 at https://salmonrun.wwdxc.org/rules/:

    "A QSO with the sponsoring club's (Western Washington DX Club) call sign,
     W7DX, will add a 500-point bonus for each mode (Phone and CW). A total of
     1000 points may be earned in this manner (not 500 points for each QSO on
     each different band). A single-mode entry (Phone and CW) may claim the
     500-point bonus only once."
    "Bonus points are added after all other scoring is completed (they are
     not multiplied by the 'multiplier')."
    "For single-mode entries, contacts on modes other than the mode of entry
     may not be counted for QSO point, multiplier, or bonus credit."

  So W7DX is a DECLARED BONUS STATION, 500 once per mode (GetBonusStations),
  and the base pays it over the whole log. This class says which contacts and
  modes it credits: a contact that is not a dupe (CountsTowardBonus), in CW
  or phone -- FM is phone, as the points say, and digital is no Salmon Run
  mode -- and only in the entry's own mode for a single-mode entry
  (CreditsBonusMode), read from the entrant's CATEGORY-MODE
  (Station.MyCategoryMode): MIXED pays both, CW pays CW, SSB or FM pays
  phone, and a digital entry pays nothing. The 1000 maximum is the two modes;
  more contacts on more bands add nothing. The W7DX contact itself still
  scores its ordinary 3 or 2 points, which the sponsor also says.

  AN OPERATOR WHO NEVER CHOOSES A CATEGORY-MODE IS A CW ENTRY. The setting's
  zero value is CW and its Cabrillo header says so, so the bonus agrees with
  the category the log declares (see TStationContext.MyCategoryMode).

  ---------------------------------------------------------------------------
  TWO COUNTIES ON A COUNTY LINE, FROM THE SAME PUBLISHED RULES.

  "In the case of 3-county or more intersections, and in accordance with the
  MARAC rules, only one county line consisting of two counties may be run at a
  time."

  So GetCountyLineCountiesMax returns 2, the way North Carolina's and
  Indiana's do. The row carries no CountyLineAllowed field at all; the number
  is read out of the rules, never out of that boolean.

  ---------------------------------------------------------------------------
  THE RULES, CHECKED AGAINST THE SPONSOR AGAIN (2026-11-20; the text is
  docs/ContestRules/QSOParties/Washington/WA-SALMON-RUN-Rules.txt):

  BANDS -- "Contest Bands: 160, 80, 40, 20, 15, 10, and 6 meters. No contacts
    on 60, 30, 17, or 12 meters are allowed." UsesBand; cfVHFBandsEnabled so
    6 m can be reached. A QSO off those bands is an automatic X-QSO: it scores
    nothing, earns no multiplier and no W7DX bonus.

  ALASKA AND HAWAII -- "US States less WA (49) -- District of Columbia counts
    as MD, Alaska and Hawaii count as states" and "Up to 10 DXCC entities
    other than US and VE": KH6 and KL7 are the states HI and AK, never also a
    DX entity (DXCCKeyExceptUSACanadaHawaiiAlaska, the ten other parties').
    Until 2026-11-20 they counted as both, and took a place in the 10.

  THE RECEIVED COLUMN of a DX station, for a Washington entrant, is what
    was logged, else its prefix (the party base's DX rule, 2026-11-27).

  MODES -- "Contest Modes: Phone and CW. We cannot accept WJST modes" -- NY4I,
    2026-11-20, asked on #88 whether digital should be an X-QSO rather than
    score 0: "Correct. Just CW and Phone." UsesMode credits CW, phone and FM
    (a phone emission, above) and refuses every digital submode. NOT BUILT:
    a single-mode entry's "contacts on modes other than the mode of entry
    may not be counted" needs the entrant's CATEGORY-MODE in the QSO rule,
    which UsesMode does not ask.

  BOTH NAMES WERE BLANK UNTIL 2026-09-29, AND NY4I RULED BOTH.

    ADIF    'WA-QSO-PARTY' -- ADIF 3.1.7's "Washington QSO Party".
    Cabrillo 'WA-SALMON-RUN' -- the sponsor's own: "the WA-SALMON-RUN (our
            official name)", https://salmonrun.wwdxc.org/rules/.

  While they were blank, both exports fell back to the enum's spelling,
  'SALMON RUN', space included. So every ADIF file exported before the change
  carries CONTEST_ID 'SALMON RUN', and that is this contest's former id --
  import accepts it: "Yes support old spellings." The display name is
  unchanged; it was never the blank.
 *)
unit uContestWashingtonSalmonRun;

{$I tr4w.inc}

interface

uses
   (* cmMIXED and the other CATEGORY-MODE values -- the W7DX bonus (M6).
      FIRST, so VC's names win where the two overlap, as in uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase;

type
   TContestWashingtonSalmonRun = class(TContestStateQSOPartyBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'WA' -- but the base makes it abstract
         for state parties precisely so that answer is never an accident. *)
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
      (* THE DX STATION RULE -- see TDXExchangeRule. *)
      function GetDXExchangeRule: TDXExchangeRule; override;
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;

      (* The county-line maximum, from the sponsor -- see the header. *)
      function GetCountyLineCountiesMax: integer; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* POINTS TIMES THE MULTIPLIERS, AT MOST 10 OF THEM DX -- #88 round 3
         (2026-10-26): "Up to 10 DXCC entities other than US and VE can be
         worked for multiplier credit." Only the DX kind is capped. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;

      (* THE W7DX BONUS -- declared data and the two answers that qualify it;
         see the header. *)
      function GetBonusStations: TBonusStationList; override;
      function CountsTowardBonus(const aQso: ContestExchange): boolean; override;
      function CreditsBonusMode(aMode: ModeType): boolean; override;
   public
      (* 160-10 m and 6 m -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;
      (* CW and phone (FM is phone); no digital -- the header. *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   private
      (* DOES THIS ENTRANT COUNT A DX MULTIPLIER? -- the station test
         DescribeSession stated the DX kind under (deleted at M11 S4 part 2);
         HasDXMultiplier, the key and the country list ask it, so the answers
         cannot disagree (M11 S4). *)
      function CountsDXMultiplier: boolean;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
      (* WASHINGTON IS NOT A STATE MULTIPLIER FOR A WASHINGTON ENTRANT --
         #88 round 3 (2026-10-26): "US States less WA (49)". See the
         implementation. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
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
   uDXMultiplierKey,
   uContestRegistry;

function TContestWashingtonSalmonRun.GetDisplayName: string;
begin
   Result := 'Washington State Salmon Run';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row SALMON RUN: status verified; rules
   https://salmonrun.wwdxc.org/rules/; rules year 2026. *)
function TContestWashingtonSalmonRun.GetSchedule: string;
begin
   Result := '3rd full weekend of September at 16:00 UTC for 15h; ' +
             '3rd full weekend of September +1d at 16:00 UTC for 8h';
end;

function TContestWashingtonSalmonRun.GetHostState: string;
begin
   Result := 'WA';
end;

function TContestWashingtonSalmonRun.GetCabrilloName: string;
begin
   Result := 'WA-SALMON-RUN';
end;

function TContestWashingtonSalmonRun.GetADIFContestId: string;
begin
   Result := 'WA-QSO-PARTY';
end;

function TContestWashingtonSalmonRun.GetFormerADIFContestIds: TContestIdList;
begin
   (* What ADIF export wrote while the row's ADIFName was blank: the enum's
      spelling. See the unit header. *)
   Result := ContestIdList(['SALMON RUN']);
end;

function TContestWashingtonSalmonRun.GetWA7BNMId: integer;
begin
   Result := 126;
end;

function TContestWashingtonSalmonRun.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestWashingtonSalmonRun.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestWashingtonSalmonRun.GetDomesticFileName: string;
begin
   Result := 'washington_cty';
end;

function TContestWashingtonSalmonRun.GetFriendlyName: string;
begin
   Result := 'Washington State Salmon Run';
end;

function TContestWashingtonSalmonRun.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestWashingtonSalmonRun.GetExchangeKind: ExchangeType;
begin
   (* The ROW's value. An out-of-state operator runs with
      RSTDomesticQTHExchange, set by FCONTEST at setup -- see the unit
      header. *)
   Result := RSTDomesticOrDXQTHExchange;
end;

(* A WASHINGTON ENTRANT RECEIVES THE RST AND A COUNTY, STATE OR COUNTRY
   (RSTDomesticOrDXQTH); ANYONE ELSE THE RST, A NUMBER AND A COUNTY
   (RSTDomesticQTH) -- the two shapes
   DescribeSession chooses between, by the station test CountsDXMultiplier
   asks. M11 S9a. *)
function TContestWashingtonSalmonRun.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   if CountsDXMultiplier then
      begin
      Result := ExchangeFieldsRSTQTH;
      end
   else
      begin
      Result := ExchangeFieldsRSTQSONumberQTH;
      end;
end;

function TContestWashingtonSalmonRun.ParseReceivedExchangeFormat(const aText: string;
                                                                 aParsers: TExchangeParsers;
                                                                 var aExch: ContestExchange): boolean;
begin
   if CountsDXMultiplier then
      begin
      Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
      end;
end;

procedure TContestWashingtonSalmonRun.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   (* The station test the parse format chooses by: an entrant who
      receives the domestic-or-DX exchange gets no default messages
      (the old `case` had no arm for its shape). *)
   if not CountsDXMultiplier then
      begin
      if EntrantSendsPrefix(Station.MyState, Station.MyCountry) then
         begin
         (* A DX entrant sends its prefix; it was given a serial number, which
            the sponsor does not use (issue 481). *)
         aMessages.WriteRSTLocation(MessageLocation(Station));
         end
      else
         begin
         aMessages.WriteRSTStateOrQSONumber;
         end;
      end;
end;

function TContestWashingtonSalmonRun.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestWashingtonSalmonRun.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange): string;
begin
   (* WHAT THE CABRILLO SENT COLUMN SAYS (below): an entrant who counts DX
      sends its state, the others their state, or their prefix with none. *)
   if CountsDXMultiplier then
      begin
      Result := ADIFSentRSTState(aMy, aQso);
      end
   else
      begin
      (* A DX entrant has no state and sends its prefix. *)
      Result := ADIFSentRSTState(SentLocation(aMy), aQso);
      end;
end;

procedure TContestWashingtonSalmonRun.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if CountsDXMultiplier then
      begin
      aSent.State;
      end
   else
      begin
      aSent.Location(SentLocation(aSent.My).MyState);
      end;
end;

function TContestWashingtonSalmonRun.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   if CountsDXMultiplier then
      begin
      Result := CabrilloSentRSTState(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloSentRSTState(SentLocation(aMy), aQso, aCtx);
      end;
end;

function TContestWashingtonSalmonRun.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                                 const aQso: ContestExchange;
                                                                 const aCtx: TCabrilloQSOContext): string;
begin
   if CountsDXMultiplier then
      begin
      Result := CabrilloReceivedLoggedLocation(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
      end;
end;

(* The sponsor: "DX stations send DXCC entity prefix". *)
function TContestWashingtonSalmonRun.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefix;
end;

function TContestWashingtonSalmonRun.GetInStateDomesticFileName: string;
begin
   Result := 'washington';
end;

function TContestWashingtonSalmonRun.GetFlags: TContestFlags;
begin
   (* 6 m is credited -- the header. *)
   Result := [cfQSOByBand, cfQSOByMode, cfVHFBandsEnabled];
end;

(* "Contest Bands: 160, 80, 40, 20, 15, 10, and 6 meters." *)
function TContestWashingtonSalmonRun.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10, Band6];
end;

(* "Contest Modes: Phone and CW" -- NY4I, 2026-11-20: "Just CW and Phone."
   Any submode of CW, Phone or FM is credited (FM is a phone emission, the
   header) and no submode of Digital is: a digital QSO is an automatic
   X-QSO. An identity fact: no station is asked. *)
function TContestWashingtonSalmonRun.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM];
end;

function TContestWashingtonSalmonRun.GetCountyLineCountiesMax: integer;
begin
   Result := 2;
end;

(* THE SPONSOR'S CURRENT POINTS -- CW 3, phone 2, and nothing else credited.
   See the unit header for the ruling and for FM.

   A case AND NOT FixedModePoints. That mechanism is "CW, phone, everything
   else", and FM belongs with phone here while digital belongs with nothing,
   so its three numbers cannot say it -- the Field Day trap
   ADDING_A_CONTEST.md records. *)
procedure TContestWashingtonSalmonRun.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW:
         begin
         aQso.QSOPoints := 3;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 2;
         end;
      else
         begin
         (* Digital never reaches here since 2026-11-20 (UsesMode refuses
            it); Both and NoMode are not modes a contact is made in. *)
         aQso.QSOPoints := 0;
         end;
      end;
end;

const
   (* "Up to 10 DXCC entities other than US and VE can be worked for
      multiplier credit" -- the sponsor's MULTIPLIERS, 2026-10-26. *)
   SALMON_RUN_MAXIMUM_DX_MULTIPLIERS = 10;

(* THE DX CAP -- see the declaration. Outside Washington there is no DX
   multiplier, so the DX count is 0 and the cap never bites. KH6 and KL7 are
   states, not DX -- the header. *)
function TContestWashingtonSalmonRun.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals) *
             SummedMultipliersWithKindCapped(aTotals, rmDX, SALMON_RUN_MAXIMUM_DX_MULTIPLIERS);
end;

(* "US States less WA (49)" -- the sponsor's MULTIPLIERS. A Washington
   entrant's QSO whose domestic multiplier is WA itself (washington.dom
   includes the shared S50.DOM, which holds Wa) earns no multiplier; the
   QSO keeps its points. Outside Washington the multipliers are the
   counties, and no county is spelled WA. *)
function TContestWashingtonSalmonRun.CountsAsMultiplier(const aQso: ContestExchange;
                                                        aKind: RemainingMultiplierType): boolean;
begin
   Result := not (Station.InHostState and
                  DomesticMultiplierIsHostState(string(aQso.DomMultQTH), HostState));
end;

function TContestWashingtonSalmonRun.GetBonusStations: TBonusStationList;
begin
   Result := nil;
   SetLength(Result, 1);
   Result[0].Call := 'W7DX';
   Result[0].Points := 500;
   Result[0].Scope := bsOncePerMode;
end;

(* A credited contact: not a dupe and not an X-QSO (an off-band W7DX QSO pays
   nothing). *)
function TContestWashingtonSalmonRun.CountsTowardBonus(const aQso: ContestExchange): boolean;
begin
   Result := IsCreditedContact(aQso);
end;

(* aMode is CW, Digital or Phone -- the base has already counted FM as
   phone. *)
function TContestWashingtonSalmonRun.CreditsBonusMode(aMode: ModeType): boolean;
begin
   case Station.MyCategoryMode of
      cmMIXED:
         begin
         Result := aMode in [CW, Phone];
         end;
      cmCW:
         begin
         Result := aMode = CW;
         end;
      cmSSB, cmFM:
         begin
         Result := aMode = Phone;
         end;
      else
         begin
         (* A digital entry: no Salmon Run mode, so no bonus. *)
         Result := False;
         end;
      end;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestWashingtonSalmonRun.DescribeSession(const aStation: TStationContext;
                                                      aSession: TSessionDefaults);
begin
   (* BOTH SIDES OF THE STATE LINE, STATED (inventory D8). *)
   if aStation.InHostState then
      begin
      aSession.Exchange := RSTDomesticOrDXQTHExchange;
      end
   else
      begin
      aSession.Exchange := RSTDomesticQTHExchange;
      end;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestWashingtonSalmonRun.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN ' + MessageLocation(aStation);
end;

(* THE STATION TEST -- DescribeSession's, asked of Station. See the declaration. *)
function TContestWashingtonSalmonRun.CountsDXMultiplier: boolean;
begin
   Result := Station.InHostState;
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for an entrant inside Washington; none outside. This is
   the station test the session's DX kind was chosen by (the trait, then
   DescribeSession) until that kind was deleted; DXMultiplierKey and the
   country list ask the same predicate, so the answers cannot disagree. *)
function TContestWashingtonSalmonRun.HasDXMultiplier: boolean;
begin
   Result := CountsDXMultiplier;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the USA, Canada, Hawaii and Alaska, for an entrant
   inside Washington; none for anyone else. *)
function TContestWashingtonSalmonRun.DXMultiplierKey(const aQso: ContestExchange;
                                                     out aKey: DXMultiplierString): boolean;
begin
   Result := DXCCKeyExceptUSACanadaHawaiiAlaska(CountsDXMultiplier, aQso, aKey);
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only where the entrant counts the DX multiplier; the CQ list
   for anyone else, who counts none. *)
function TContestWashingtonSalmonRun.CountryMode: CountryModeType;
begin
   Result := DXCCCountryMode(CountsDXMultiplier);
end;

(* OUT OF THE HOST STATE ONE ENTRY MAY CARRY SEVERAL QTHs (RSTDomesticQTH);
   in it, not (RSTDomesticOrDXQTH) -- M11 S7, 2026-10-14. It was the
   session's shape, and this is the station test DescribeSession chooses the
   shape by; see TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestWashingtonSalmonRun.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := not CountsDXMultiplier;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received QTH; inside Washington the DX multiplier,
   outside it the received serial (CountsDXMultiplier, the predicate the
   field list and HasDXMultiplier answer from). *)
function TContestWashingtonSalmonRun.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
   if CountsDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end
   else
      begin
      Include(Result, logColNumberReceive);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestWashingtonSalmonRun.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestWashingtonSalmonRun.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(SALMONRUN, TContestWashingtonSalmonRun);

end.
