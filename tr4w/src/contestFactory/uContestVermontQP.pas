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

(* THE VERMONT QSO PARTY -- a NEW contest, registered BY ID (2026-11-10,
  GitHub issue #130).

  ITS ID IS VT-QSO-PARTY AND IT IS STORED DATA FROM THE FIRST LOG MADE WITH
  IT: never give it to another contest. There is no ContestType member -- the
  enum is frozen (Lint-FrozenContestNumbers) -- so its UDP contest number is
  derived from its id, and on the multi-op network (protocol 2) stations
  agree on it by that id string (both the registry's, nothing here).

  ON THE STATE-PARTY BASE, BECAUSE IT IS ONE: one host state, county
  multipliers for everyone outside it, and "Stations outside Vermont work
  Vermont stations" -- the base's host-area rule (design 7.10, Q107). Copied
  from uContestOklahomaQP (itself a copy of the Georgia template), whose
  exchange is the nearest: a DX station with no MY STATE, in-state DXCC
  multipliers, DC as Maryland. A copy it owns; every rule below is
  Vermont's. D7 never had this contest.

  ---------------------------------------------------------------------------
  SOURCES

    the sponsor   docs/ContestRules/QSOParties/Vermont/vtqso.md -- "VERMONT
                  QSO PARTY RULES", the 2027 running, dated 30-OCT-2026
                  (NY4I's attachment on #130; ranv.org refuses automated
                  fetches). VT-QSO-PARTY-Rules.txt beside it is the
                  transcription with the source header. These rules override
                  the 2024 rules and the 2026 page the issue's first research
                  used.
    DXLog.net     VTQP.txt (updated 2026-09-06): the same 14 county codes and
                  CONTEST: VT-QSO-PARTY. Where it and the rules disagree, the
                  rules win (below).
    NY4I          his rulings, given with the build request (2026-11-10)
                  and to be posted on #130 beside the questions they
                  answer; quoted below.

  ---------------------------------------------------------------------------
  WHAT EACH RULE SAYS, AND WHERE IT LANDED

  DATES -- "first full weekend of February ... 0000 UTC on February 6, 2027
    and end 2400 UTC on February 8, 2027", 48 hours. Contest schedules are
    not built (design Q99); recorded only.

  BANDS -- 8): "Use of 30, 17 and 12 meters are prohibited except when
    operating FT8/FT4 on the recognized frequencies ... VHF and UHF
    frequencies are allowed, but repeaters may not be used. Otherwise,
    operators may use any frequency allowed by their license". So every band
    TR4W has except 30, 17 and 12 m: 160-10 m and every band from 6 m up
    (BandType has no 60 m). UsesBand; cfVHFBandsEnabled. DXLog lists 160-10,
    6 and 2 m only; the rules allow every VHF/UHF band, so the rules win.
    WARC FOR FT8/FT4 ONLY (issue 269, NY4I 2026-11-15: "allow the ft8 and
    ft4 contacts on the other bands"): UsesBand credits 30, 17 and 12 m and
    UsesBandInMode refuses every other mode there, so a WARC CW, SSB, RTTY or
    JT65 QSO is an automatic X-QSO and a WARC FT8/FT4 QSO scores 2 like any
    WSJT-X QSO. The frequency windows are not checked.

  MODES -- 5): "Entrants may use any combination of modes." CW, phone (SSB,
    AM; FM is phone) and every digital submode. UsesMode credits them all.

  EXCHANGE -- 6): "(A) Vermont stations send signal report and Vermont
    county. (B) W/VE stations (including Alaska and Hawaii) send signal
    report and state or province. (C) DX stations (including U.S.
    Territories) send signal report. Properly configured contest software
    will determine the DXCC country and list the official prefix."
    RSTDomesticOrDXQTHExchange; the county codes are vermont_cty.dom.
      * A DX ENTRANT SENDS RST ONLY on the air, so the CQ exchange is ' 5NN'
        and the ADIF STX_STRING (what was transmitted) is the RST alone. Its
        CABRILLO sent column is its own DXCC prefix -- 10(C): logs carry the
        "sent exchange (signal report and state/county/province/DXCC
        prefix)" -- the party base's SentLocation. A DX entrant is one whose
        MY STATE is empty OR 'DX', which the New Contest dialog takes for a
        station outside every area (StatesNoLocation; without it the 'DX'
        went on the air and into both columns).
      * A DX STATION'S RECEIVED COLUMN is its DXCC prefix, even where "DX"
        was logged (the party base's dxrPrefix, 2026-11-27) --
        not DXLog's literal "DX" (NY4I).

  QSO POINTS -- 7A): "Each complete non-duplicate Phone contact is worth 1
    point, per band. Each complete non-duplicate CW contact is worth 3
    points ... Each complete RTTY contact is worth 2 points ... Each complete
    non-duplicate Digital contact is worth 2 points ... All digital modes
    (WSJTx) count as a single mode." Phone 1 (FM is phone), CW 3, digital 2
    (RTTY and FT8/FT4 included). CalculateQSOPoints.

  DUPES -- 9(D): "Stations may be worked once per mode, per band. i.e.,
    WC4E may be worked on 20 CW, 20 SSB, and 20 digital for credit."
    cfQSOByBand, cfQSOByMode. RTTY AND THE WSJT-X MODES ARE SEPARATE (NY4I,
    2026-12-30, issue 268: "RTTY and FT8 are separate so it is not a dupe"):
    7A scores RTTY by itself and says "All digital modes (WSJTx) count as a
    single mode". They share the dupe sheet's one digital slot, so
    DupeKeyReceivedQTH splits them, and DupeGroupBeforeExchange splits the
    checks made before the exchange exists (the call window, auto dupe, spots,
    WSJT-X's colors): a call worked only in FT8 is no DUPE to an operator
    about to work it in RTTY, and the reverse. 9(B): "No cross-mode contacts" -- nothing to build (a QSO has one
    mode). Mobiles that change counties are new stations -- the party base's
    received-QTH dupe key and rover strip/split, inherited.

  OUT-OF-STATE ENTRANTS -- 1): "Stations outside Vermont work Vermont
    stations": the party base's host-area rule, refused when typed and an
    automatic X-QSO when logged any other way.

  MULTIPLIERS -- 7B(1)/(2): "A multiplier can be counted only once per mode,
    regardless of the number of bands on which it is worked": cfMultByMode,
    not cfMultByBand.
      Vermont stations    vermont.dom: "14 Vermont Counties" (each its own
                          multiplier -- vermont_cty.dom maps none to Vt),
                          "50 U.S. States ... DC is counted as MD" (Dc > Md,
                          before S50.DOM), "13 Canadian Provinces and
                          Territories" (P13.DOM; NF and LB read as NL). "DXCC
                          Countries ... U.S., Canada, Alaska and Hawaii will
                          not count as DXCC multipliers": the DX multiplier,
                          IN STATE ONLY, every country but K, VE, KH6 and KL
                          (uDXMultiplierKey), on the ARRL list -- one private
                          predicate, CountsDXMultiplier.
      Non-Vermont         vermont_cty.dom: "Vermont Counties", each its own
                          multiplier (FCONTEST sets MultipliersIsCounties).
                          No DX multiplier.
    A VT COUNTY ALSO EARNS THE STATE VT for an in-state entrant (#317).
      NY4I ruled it (DXLog's VTQP.txt maps every county to VT in its state
      list; the rules are silent). It is a second DOMESTIC key
      (AdditionalDomesticMultiplierKey -> InStateCountyEarnsHostState),
      per mode like every multiplier here, landing on the Vt entry S50.DOM
      already gives the in-state file -- so a station that sent "VT" itself
      and a county QSO make ONE VT multiplier, not two, and the in-state
      list stays 77. Nothing is stored; the sheet re-derives it on load and
      rescore. A WSJT-X QSO earns no county, so no VT either (the credit
      follows the county's, CountsAsMultiplier included).
    THE VERMONT CLUB-STATION MULTIPLIER, 7B(e) and 7B(1)/(2) -- issue 270.
      "Approved Vermont club stations" are a multiplier for EVERY entrant,
      once per mode like the rest. The stations are named by the QSO Party
      Manager each year, two weeks before the event, and the rules publish
      no list -- so the list is the OPERATOR'S FILE (NY4I, 2026-11-19, option
      B: "if we make it clear in a header, the file is for the contest year,
      that allows us to inform the user we found a file but it appears to be
      for last year's contest and they should renew one at the contest
      URL"). The file is VT_CLUB_STATION_FILE_NAME, looked up as every
      downloaded data file is (uAppPaths.PreferredDataFilePath: the writable
      data directory, then beside the program); its format is
      ParseVermontClubStations'. A club call counts only for a QSO MADE IN
      THE FILE'S YEAR (the QSO's own UTC date, never the clock -- Q35); a
      file for another year credits nothing, and opening the contest with
      one older than this year says so (ContestOpenNotice).
      ON THE PREFIX SHEET, keyed on the club call (CW Open's whole-callsign
      key; South Dakota's and Atlantic Canada's separate multiplier on that
      sheet). NOT issue 317's second domestic key, which the issue
      suggested: that seam carries ONE extra key a QSO and Vermont already
      uses it for the county's VT, and an in-state entrant's first club QSO
      in a new county earns three (county, VT, club). The sheet's scope is
      the county's (per mode, cfMultByMode, not per band); the score's sum
      includes it (the base's CombineWithMultipliers, under the power
      factor); the totals row says Clubs. A WSJT-X QSO earns no club either
      (CountsAsMultiplier refuses every kind for it; 7B(f) names only the
      county).

  FT8 AND OTHER WSJT-X MODES (issue 268) -- 7B(f): "Participants in Vermont
    may count these QSOs for multiplier credit by totaling up the number of grid
    squares worked, dividing by 3, and rounding down ... Participants outside
    of Vermont may count the total number of Vermont grid squares worked,
    which is a maximum of 5 ... An FT8 or FT4 contact cannot count for county
    multiplier credit." A WSJT-X QSO (FT8, FT4, JT65, FST4, FST4W) scores 2
    points as digital and earns NO county, state, province or DXCC
    multiplier: its multipliers are grids only ("added to any other
    non-grid-square multipliers worked on other digital modes").
    CountsAsMultiplier refuses every kind for those submodes (IsWSJTXQSO).
    THE GRIDS: WholeLogMultipliers counts the different four-character grids
      of the WSJT-X QSOs. In Vermont, that number divided by three, rounded
      down; outside, only VERMONT_GRIDS count. Once over the whole log: 7A
      makes WSJT-X one mode, and a multiplier counts once per mode on any
      number of bands. No grid is on the multiplier sheet;
      uScoreTotals.ReportedMultTotals adds them to the counts shown.
      A DUPE'S GRID DOES NOT COUNT (NY4I, 2026-12-30: the rules know no FT8
      station with several grids), nor an X-QSO's or a deleted QSO's.
    THE GRID IS THE RECEIVED QTH (QTHString), as in the other parties with a
      grid exchange: typed "[report] GRID", or the GRIDSQUARE of a WSJT-X or
      ADIF record. A WSJT-X QSO of an entrant outside Vermont is credited for
      one of the five grids; typed entry and the logged QSO ask the one
      predicate, CreditsGrid. A grid in any other mode is no QTH, as before.
    ONE WSJT-X QSO WITH A STATION ON A BAND (DupeKeyReceivedQTH), whatever
      grid it sends.

  COUNTY LINES -- 7B(c): "Vermont stations on a county line may be claimed
    as a QSO and a multiplier from each county (2 QSO's and 2 multipliers)":
    GetCountyLineCountiesMax = 2; TR4W's county-line entry already logs one
    QSO per county.

  SCORE -- 7D): "Multiply QSO Points by total multipliers by the power
    multiplier": "If all QSO's were made using 5W or less, multiply your
    score by 2 ... more than 5W and less than or equal to 150W output,
    multiply your score by 1.5 ... more than 150W, multiply your score by
    1". CATEGORY-POWER is the ONE value (design 7.6), Station.MyPower: QRP
    x2, LOW x1.5, HIGH x1; 4): "Logs not showing power output category will
    be listed as high power" -- unset is x1. CombineWithMultipliers.
    ROUNDING: Round, the convention of the other contests with a 1.5 factor
    (uContestStewPerry, uContestMakrothen). FPC's Round rounds a half to the
    EVEN neighbour (4.5 -> 4, 7.5 -> 8); a .5 arises only when points x
    multipliers is odd. The sponsor states no rounding -- recorded for NY4I.

  NOT BUILT -- MOBILE / ROVER (3C), issue #133: the entrant's station
    category does not reach scoring. Nothing in these rules scores a mobile
    differently, so only the category itself is unrepresented.

  CABRILLO -- CONTEST: VT-QSO-PARTY (DXLog; NY4I). The rules give no example
    line; 10(C) names the fields: band, mode, date, time, calls, sent
    exchange (RST and state/county/province/DXCC prefix), received exchange
    (the same) -- the standard QSO line. 10(B): "Logs must indicate the
    location (Vermont county, State or Province (NOT ARRL Section) ... Any
    log missing this information will not be acceptable": the LOCATION tag
    is required (RequiresCabrilloLocation). 10(A): "Contest logs with FT8 or
    FT4 contacts must be in ADIF format and are uploaded separately": they go in
    an ADIF file of their own and never in the Cabrillo (issue 272,
    DistinctAdditionalExportModes). ADIF -- CONTEST_ID VT-QSO-PARTY.

  SUBMISSION -- 10(A)(1): the web robot at
    https://www.b4h.net/vtqp/vtqpsubmitlog.php; no e-mail address (NY4I:
    logs go to the web robot only), so ''.

  WA7BNM -- 0: the calendar's reference was not found, and its terms bar
    automated access (a bench item for NY4I).

  3830 -- the base's one "Mults" column; the form was not checked (a bench
    item). *)
unit uContestVermontQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryPower -- the entrant's CATEGORY-POWER, as TStationContext
      carries it. First, so VC's names win wherever the two overlap. *)
   uSettingsModel,
   (* TStrings, TStringList -- the club-station list. *)
   Classes,
   VC, uContestBase, uContestStateQSOPartyBase;

const
   (* ITS ID -- stored data; see the header. *)
   VT_QSO_PARTY_CONTEST_ID = 'VT-QSO-PARTY';

   (* THE OPERATOR'S CLUB-STATION FILE (issue 270) -- lower case, looked up
      through uAppPaths.PreferredDataFilePath. *)
   VT_CLUB_STATION_FILE_NAME = 'vtqp_club_stations.txt';

   (* Where the operator gets a current list: the sponsor's contest page. *)
   VT_QSO_PARTY_URL = 'https://www.ranv.org/vtqso.html';

type
   TContestVermontQP = class(TContestStateQSOPartyBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
      function LogColumns: TLogColumnSet; override;
      (* SELF-SPOTTING -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      function DefaultCategoryMode: tCategoryMode; override;
   private
      (* THE ONE PREDICATE for the DX multiplier -- a Vermont entrant counts
         DXCC countries; nobody else does. HasDXMultiplier, the key and the
         country list ask it, so the answers cannot disagree (M11 S4). *)
      function CountsDXMultiplier: boolean;

      (* THE ONE PREDICATE for "this entrant states no location" -- a DX
         entrant: MY STATE empty, or the 'DX' the New Contest dialog takes
         for a station outside every area (uNewContestHostArea). Asked by the
         CQ exchange and both sent columns, so they cannot disagree. *)
      class function StatesNoLocation(const aLocation: string): boolean;

      (* The sent exchange with a DX entrant's 'DX' cleared, so each column
         helper sees the empty location rule 6(C) means. *)
      class function WithoutDXLocation(const aMy: TMyStationExchange): TMyStationExchange;
   private
      (* THE CLUB-STATION LIST (issue 270): the calls, upper case and
         sorted; the contest year its header states (0 when none); whether a
         file was found; whether it has been read (lazily, on the first
         question -- MAIN THREAD ONLY, as every rule that asks the session's
         tables). *)
      FClubCalls: TStringList;
      FClubYear: integer;
      FClubFileFound: boolean;
      FClubsRead: boolean;

      (* Reads VT_CLUB_STATION_FILE_NAME once, if nothing was handed in. *)
      procedure EnsureClubStations;

      (* THE CLUB CALL aQso EARNS, or '': the worked call, its rover county
         stripped, when the list holds it and the QSO was made in the
         list's year. *)
      function ClubStationOf(const aQso: ContestExchange): string;
   private
      (* MAY THIS ENTRANT CREDIT A WSJT-X QSO WITH aGrid? -- 7B(f): any grid in
         Vermont, one of the five outside. Typed entry, the logged QSO and
         the multiplier count all ask it. *)
      function CreditsGrid(const aGrid: string): boolean;
   protected
      (* THE WSJT-X GRIDS -- the header (issue 268). *)
      function WholeLogMultipliers(const aTotals: TScoreTotals;
                                   aView: TLoggedQSOView): integer; override;
      function WholeLogMultiplierMode: ModeType; override;
      (* The totals row says Clubs -- the prefix sheet's key is a club. *)
      function GetTotalsDisplay: TTotalsDisplay; override;
      (* PROTECTED, MATCHING THE BASE -- callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES. *)
      function GetHostState: string; override;

      (* WHAT THE CONTEST IS -- every value stated, none inherited. *)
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
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      (* THE DX STATION RULE -- see TDXExchangeRule. *)
      function GetDXExchangeRule: TDXExchangeRule; override;
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;
      function GetRequiresCabrilloLocation: boolean; override;

      (* A county line of two counties -- see the header. *)
      function GetCountyLineCountiesMax: integer; override;

      (* Phone 1, CW 3, digital 2 -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* POINTS x MULTIPLIERS x THE POWER MULTIPLIER -- the header. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      (* Every band -- the header. *)
      function UsesBand(aBand: BandType): boolean; override;

      (* 30, 17 and 12 m on FT8/FT4 only -- the header (issue 269). *)
      function UsesBandInMode(aBand: BandType; aMode: ModeType;
                              aExtMode: ExtendedModeType): boolean; override;

      (* Every mode -- "Entrants may use any combination of modes". *)
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;

      (* ' 5NN ' and the county, state or province this station sends; ' 5NN'
         alone for a DX entrant ("DX stations ... send signal report"). *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;

      (* THE FT8 EXCHANGE IS A GRID -- the header (issue 268). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      function CreditsWorkedStation(const aQso: ContestExchange): boolean; override;
      (* A GRID WORD IS NEVER A CALL -- see TContestBase.MayBeACallsign. *)
      function MayBeACallsign(const aWord: string): boolean; override;
      (* A WSJT-X QSO HAS ONE KEY OF ITS OWN -- the header, DUPES. *)
      function DupeKeyReceivedQTH(const aQso: ContestExchange): string; override;
      function DupeGroupBeforeExchange(aMode: ModeType;
                                       aExtMode: ExtendedModeType): string; override;
      function ADIFCountyState(const aQso: ContestExchange): string; override;
      (* A GRID IS NOT OFFERED as the exchange of the next QSO, which may be on
         CW or phone. *)
      function RememberedExchange(const aQso: ContestExchange;
                                  out aText: string): boolean; override;
      (* THE GRID IS ADIF'S GRIDSQUARE, both ways. *)
      function EmitADIFContestFields(const aQso: ContestExchange): string; override;
      function FormatADIFReceivedExchange(const aQso: ContestExchange;
                                          aExchangeCarriesRST: boolean): string; override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;

      (* A WSJT-X QSO earns no county, state, province or DXCC multiplier --
         7B(f); its multipliers are WholeLogMultipliers'. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;

      (* THE MULTIPLIERS -- counties, or counties, states and provinces, from
         the domestic file; DXCC countries for a Vermont entrant; the club
         stations on the prefix sheet (issue 270); no zone multiplier. *)
      function HasDXMultiplier: boolean; override;
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      function CountryMode: CountryModeType; override;
      function HasZoneMultiplier: boolean; override;
      function HasPrefixMultiplier: boolean; override;

      (* AN IN-STATE COUNTY QSO ALSO EARNS VT -- the header (#317). *)
      function AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                               out aKey: string): boolean; override;

      (* WHAT THE EXCHANGE CARRIES -- a domestic QTH (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;

      (* THE CLUB-STATION MULTIPLIER, ON THE PREFIX SHEET -- the header
         (issue 270). True always: the key is the club call, or '' for any
         other QSO, so a rescore clears a key a changed list no longer
         gives. *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;

      (* A STALE OR YEARLESS CLUB-STATION FILE IS SAID WHEN THE CONTEST IS
         OPENED -- VermontClubStationNotice. *)
      function ContestOpenNotice(aCurrentYear: integer): string; override;

      (* THE CLUB-STATION LIST IS THESE LINES -- the file's, read by
         EnsureClubStations, or a test's. aFound says whether a file was
         found (False: no list, and no notice). *)
      procedure UseClubStationLines(aLines: TStrings; aFound: boolean);

      destructor Destroy; override;

      (* THE FT QSOs GO IN AN ADIF FILE OF THEIR OWN, NEVER IN THE CABRILLO --
         issue 272 (NY4I, 2026-11-19: "for the FTx contacts, we do NOT send a
         Cabrillo file for those but an ADIF file"; RTTY goes in the regular
         Cabrillo). The modes are the WSJT-X ones the class already treats as
         7B(f)'s "FT8 and other WSJTx modes" (VERMONT_WSJTX_MODES). *)
      function DistinctAdditionalExportFormat: TDistinctExportFormat; override;
      function DistinctAdditionalExportModes: TExtendedModes; override;
      function DistinctAdditionalExportFileTag: string; override;
   public
      (* NO CALL HISTORY FILE AND NO OTHER LOOKUP -- 9(A). NY4I, 2026-12-30:
         "we have to mark VTQSO as not using call history of any sort. Prior
         worked exchanges are ok". So CallHistoryFields and
         CallHistorySiteName keep the base's "none", though a QSOP_VT file
         exists, and an earlier contact in this log still fills the exchange.
         A DX station's prefix still comes from CTY.DAT
         (ExchangeMayBePrefilledFromCountryFile, the base's True): "That is an
         acceptable lookup" (NY4I, the same day).
         See TContestBase.ExchangeMayBePrefilledFromOutside. *)
      function ExchangeMayBePrefilledFromOutside: boolean; override;
   end;

const
   (* THE WSJT-X MODES -- the one list: IsWSJTXQSO and the separate ADIF file
     (DistinctAdditionalExportModes) both read it. FT2 joined when the
     extended-mode list gained it (NY4I, issues 88 and 122, 2026-11-19). *)
   VERMONT_WSJTX_MODES: TExtendedModes = [eFT8, eFT4, eJT65, eFST4, eFST4W, eFT2];

   (* 7B(f): "Vermont grid squares worked, which is a maximum of 5: (FN34, FN33,
     FN32, FN44, FN35)". *)
   VERMONT_GRIDS: array[0..4] of string = ('FN34', 'FN33', 'FN32', 'FN44', 'FN35');

   (* 7B(f): "totaling up the number of grid squares worked, dividing by 3, and
     rounding down". *)
   VERMONT_GRIDS_PER_MULTIPLIER = 3;

(* THE CLUB-STATION FILE, READ -- issue 270. One call per line; a line
   whose first word is YEAR gives the contest year (`YEAR 2027`); blank
   lines and lines starting '#' are comments. Calls are trimmed and upper
   cased into aCalls (cleared first). aYear is 0 when no valid YEAR line
   (2000..2099) is found; the LAST such line wins. True when aYear is set. *)
function ParseVermontClubStations(aLines: TStrings; aCalls: TStrings;
                                  out aYear: integer): boolean;

(* WHAT TO TELL THE OPERATOR ABOUT THE FILE -- '' when there is nothing to
   say: no file (club stations then count nowhere, which the log says), or a
   file for this year or a later one. A file for an EARLIER year is "last
   year's"; a file with no YEAR line cannot be matched to any QSO. *)
function VermontClubStationNotice(aFileFound: boolean; aFileYear: integer;
                                  aCurrentYear: integer;
                                  const aFileName: string): string;

(* THE POWER MULTIPLIER FOR A CATEGORY-POWER, applied to a score -- QRP x2,
   LOW x1.5 (Round, half to even), HIGH and unset x1. Public so the test can
   pin the edges without building a score. *)
function VermontScoreWithPower(aScore: longint; aPower: tCategoryPower): longint;

(* IS aQso A WSJT-X QSO -- 7B(f)'s "FT8 and other WSJTx modes": a digital QSO
   in FT8, FT4, JT65, FST4 or FST4W. *)
function IsWSJTXQSO(const aQso: ContestExchange): boolean;

(* THE FOUR-CHARACTER GRID A WSJT-X QSO RECEIVED, or '': no grid, or another
   mode. *)
function WSJTXGridOf(const aQso: ContestExchange): string;

implementation

uses
   (* Trim, SameText -- StatesNoLocation. *)
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   (* IsGoodLookingGrid, FourCharacterGridSquareOf, TryParseReportAndGrid *)
   uGridShape,
   (* EmitADIFField *)
   uADIF,
   (* DXCCKeyExceptUSACanadaHawaiiAlaska, DXCCCountryMode -- issue #136. *)
   uDXMultiplierKey,
   uContestRegistry,
   (* PreferredDataFilePath -- where the club-station file is (issue 270). *)
   uAppPaths,
   (* SVermontClubFile*, STotalsClubStationMults. *)
   uAppStrings,
   (* ValChecked -- the YEAR line's number. *)
   utils_text,
   Log4D;

var
   (* THIS UNIT'S LOGGER -- the club-station file, read or missing. *)
   logger: TLogLogger;

function ParseVermontClubStations(aLines: TStrings; aCalls: TStrings;
                                  out aYear: integer): boolean;
var
   i: integer;
   line: string;
   word: string;
   rest: string;
   gap: integer;
   year: Longint;
   code: integer;
begin
   aYear := 0;
   aCalls.Clear;
   for i := 0 to aLines.Count - 1 do
      begin
      line := Trim(string(aLines[i]));
      if (line = '') or (line[1] = '#') then
         begin
         Continue;
         end;
      gap := Pos(' ', line);
      if gap > 0 then
         begin
         word := UpperCase(Copy(line, 1, gap - 1));
         rest := Trim(Copy(line, gap + 1, MaxInt));
         end
      else
         begin
         word := UpperCase(line);
         rest := '';
         end;
      if word = 'YEAR' then
         begin
         (* ValChecked, never StrToIntDef: Win64's is not range-checked. *)
         ValChecked(rest, year, code);
         if (code = 0) and (year >= 2000) and (year <= 2099) then
            begin
            aYear := year;
            end;
         end
      else
         begin
         aCalls.Add(AnsiString(word));
         end;
      end;
   Result := aYear <> 0;
end;

function VermontClubStationNotice(aFileFound: boolean; aFileYear: integer;
                                  aCurrentYear: integer;
                                  const aFileName: string): string;
begin
   Result := '';
   if not aFileFound then
      begin
      Exit;
      end;
   if aFileYear = 0 then
      begin
      Result := Format(SVermontClubFileNoYear, [aFileName, VT_QSO_PARTY_URL]);
      end
   else if aFileYear < aCurrentYear then
      begin
      Result := Format(SVermontClubFileStale, [aFileName, aFileYear, VT_QSO_PARTY_URL]);
      end;
end;

function VermontScoreWithPower(aScore: longint; aPower: tCategoryPower): longint;
begin
   case aPower of
      cpQRP:
         begin
         Result := aScore * 2;
         end;
      cpLOW:
         begin
         Result := Round(aScore * 1.5);
         end;
      else
         begin
         (* cpHIGH, and cpUNSET: "Logs not showing power output category will
            be listed as high power". *)
         Result := aScore;
         end;
      end;
end;

const
   (* The dupe key of every WSJT-X QSO: no received QTH holds a slash. *)
   WSJTX_DUPE_KEY = 'FT8/FT4';
   (* Every other digital QSO, before its exchange is known. *)
   RTTY_DUPE_GROUP = 'RTTY';

function IsWSJTXQSO(const aQso: ContestExchange): boolean;
begin
   Result := (aQso.Mode = Digital) and
             (aQso.ExtMode in VERMONT_WSJTX_MODES);
end;

function WSJTXGridOf(const aQso: ContestExchange): string;
begin
   Result := '';
   if IsWSJTXQSO(aQso) then
      begin
      Result := FourCharacterGridSquareOf(string(aQso.QTHString));
      end;
end;

function TContestVermontQP.DistinctAdditionalExportFormat: TDistinctExportFormat;
begin
   Result := defADIF;
end;

function TContestVermontQP.DistinctAdditionalExportModes: TExtendedModes;
begin
   Result := VERMONT_WSJTX_MODES;
end;

function TContestVermontQP.DistinctAdditionalExportFileTag: string;
begin
   Result := 'ft';
end;

function TContestVermontQP.GetDisplayName: string;
begin
   Result := 'Vermont QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row VT-QSO-PARTY: status verified; rules https://www.ranv.org/vtqso.html;
   rules year 2027. *)
function TContestVermontQP.GetSchedule: string;
begin
   Result := '1st full weekend of February at 00:00 UTC for 48h';
end;

function TContestVermontQP.GetHostState: string;
begin
   Result := 'VT';
end;

function TContestVermontQP.GetCabrilloName: string;
begin
   (* DXLog's CABRILLO_CONTEST_NAME=VT-QSO-PARTY; NY4I on #130. *)
   Result := 'VT-QSO-PARTY';
end;

function TContestVermontQP.GetADIFContestId: string;
begin
   (* Export writes it, import matches it. *)
   Result := VT_QSO_PARTY_CONTEST_ID;
end;

function TContestVermontQP.GetWA7BNMId: integer;
begin
   (* Not found; the calendar bars automated access -- a bench item. *)
   Result := 0;
end;

function TContestVermontQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestVermontQP.GetSubmissionEmail: string;
begin
   (* "VTQSO logs to be submitted on line at this site:
      https://www.b4h.net/vtqp/vtqpsubmitlog.php" -- the web robot only. *)
   Result := '';
end;

function TContestVermontQP.GetDomesticFileName: string;
begin
   (* The county file. FCONTEST.FoundMyStateInDomFile reads it to decide
      whether MY STATE is a Vermont county, and then loads vermont.dom or
      this file. Lower case: the file's own name, which matters off
      Windows. *)
   Result := 'vermont_cty';
end;

function TContestVermontQP.GetFriendlyName: string;
begin
   Result := 'Vermont QSO Party';
end;

function TContestVermontQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestVermontQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticOrDXQTHExchange;
end;

function TContestVermontQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestVermontQP.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticOrDXQTH(aText, aExch);
end;

function TContestVermontQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

procedure TContestVermontQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   (* "DX stations (including U.S. Territories) send signal report", rule 6(C).
      The prefix is the log column's, 10(C). *)
   aSent.Location(WithoutDXLocation(aSent.My).MyState);
end;

(* THE LOG'S SENT COLUMN: 10(C), "sent exchange (signal report and
   state/county/province/DXCC prefix)". The party base's SentLocation: a DX
   entrant has no MY STATE, so its column is its own DXCC prefix. *)
function TContestVermontQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(SentLocation(WithoutDXLocation(aMy)), aQso, aCtx);
end;

function TContestVermontQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   (* "software will determine the DXCC country and list the official prefix":
      the party base's DX rule (2026-11-27). *)
   Result := CabrilloReceivedLoggedLocation(aMy, aQso, aCtx);
end;

(* The sponsor: "DX stations ... send signal report. Properly configured contest software will determine the DXCC country and list the official prefix." *)
function TContestVermontQP.GetDXExchangeRule: TDXExchangeRule;
begin
   Result := dxrPrefix;
end;

function TContestVermontQP.GetInStateDomesticFileName: string;
begin
   Result := 'vermont';
end;

function TContestVermontQP.GetFlags: TContestFlags;
begin
   (* Dupes per band and per mode; multipliers once PER MODE (cfMultByMode,
      not cfMultByBand); 6 m and up are credited. *)
   Result := [cfQSOByBand, cfQSOByMode, cfMultByMode, cfVHFBandsEnabled];
end;

function TContestVermontQP.GetRequiresCabrilloLocation: boolean;
begin
   (* 10(B): "Logs must indicate the location ... Any log missing this
      information will not be acceptable." *)
   Result := True;
end;

function TContestVermontQP.GetCountyLineCountiesMax: integer;
begin
   (* "Vermont stations on a county line may be claimed as a QSO and a
      multiplier from each county (2 QSO's and 2 multipliers)". *)
   Result := 2;
end;

(* PHONE 1, CW 3, DIGITAL 2 (RTTY and WSJT-X included). FM is phone. An
   off-band QSO (UsesBand) and a station an out-of-state entrant may not
   credit (CreditsWorkedStation) never reach here. Both and NoMode are not
   modes a contact is made in. *)
procedure TContestVermontQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Mode of
      CW:
         begin
         aQso.QSOPoints := 3;
         end;
      Digital:
         begin
         aQso.QSOPoints := 2;
         end;
      Phone, FM:
         begin
         aQso.QSOPoints := 1;
         end;
      else
         begin
         aQso.QSOPoints := 0;
         end;
      end;
end;

function TContestVermontQP.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := VermontScoreWithPower(inherited CombineWithMultipliers(aTotals),
                                   Station.MyPower);
end;

function TContestVermontQP.CreditsGrid(const aGrid: string): boolean;
var
   i: integer;
begin
   Result := Station.InHostState;
   for i := Low(VERMONT_GRIDS) to High(VERMONT_GRIDS) do
      begin
      if aGrid = VERMONT_GRIDS[i] then
         begin
         Result := True;
         end;
      end;
end;

function TContestVermontQP.WholeLogMultipliers(const aTotals: TScoreTotals;
                                               aView: TLoggedQSOView): integer;
var
   grids: TStringList;
   qso: ContestExchange;
   grid: string;
   i: integer;
   counted: integer;
begin
   Result := inherited WholeLogMultipliers(aTotals, aView);
   grids := TStringList.Create;
   try
      grids.Sorted := True;
      grids.Duplicates := dupIgnore;
      for i := 0 to aView.Count - 1 do
         begin
         qso := aView.QSO(i);
         grid := WSJTXGridOf(qso);
         if (grid <> '')                     and
            CreditsGrid(grid)                and
            IsOnScoredBand(aTotals, qso)     and
            StoredQSOCountsTowardTotals(qso) and
            (not qso.ceDupe)                 then
            begin
            grids.Add(AnsiString(grid));
            end;
         end;
      counted := grids.Count;
   finally
      grids.Free;
   end;

   if Station.InHostState then
      begin
      counted := counted div VERMONT_GRIDS_PER_MULTIPLIER;
      end;
   Result := Result + counted;
end;

function TContestVermontQP.WholeLogMultiplierMode: ModeType;
begin
   Result := Digital;
end;

function TContestVermontQP.ParseReceivedExchange(const aText: string;
                                                 const aSession: TReceivedExchangeSession;
                                                 var aExch: ContestExchange;
                                                 out aErrorMessage: string): boolean;
var
   grid: string;
   hasReport: boolean;
   report: integer;
begin
   (* Tried first: the domestic parser would refuse the grid. *)
   if IsWSJTXQSO(aExch) and
      TryParseReportAndGrid(aText, @IsGoodLookingGrid, grid, hasReport, report) then
      begin
      aErrorMessage := '';
      Result := CreditsGrid(FourCharacterGridSquareOf(grid));
      if not Result then
         begin
         RefuseReceivedWord(aSession, grid, OutOfStateRefusalText, aErrorMessage);
         Exit;
         end;
      if hasReport then
         begin
         aExch.RSTReceived := report;
         end;
      StoreReceivedGrid(FourCharacterGridSquareOf(grid), aExch);
      end
   else
      begin
      Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
      end;
end;

function TContestVermontQP.CreditsWorkedStation(const aQso: ContestExchange): boolean;
var
   grid: string;
begin
   grid := WSJTXGridOf(aQso);
   if grid <> '' then
      begin
      Result := CreditsGrid(grid);
      end
   else
      begin
      Result := inherited CreditsWorkedStation(aQso);
      end;
end;

function TContestVermontQP.MayBeACallsign(const aWord: string): boolean;
begin
   Result := (not IsGoodLookingGrid(aWord)) and
             inherited MayBeACallsign(aWord);
end;

function TContestVermontQP.DupeKeyReceivedQTH(const aQso: ContestExchange): string;
begin
   Result := WSJTX_DUPE_KEY;
   if not IsWSJTXQSO(aQso) then
      begin
      Result := inherited DupeKeyReceivedQTH(aQso);
      end;
end;

function TContestVermontQP.DupeGroupBeforeExchange(aMode: ModeType;
                                                   aExtMode: ExtendedModeType): string;
begin
   Result := '';
   if aMode = Digital then
      begin
      (* A typed call and a spot carry no submode: a WSJT-X contact is never
         typed, so they are the RTTY group. *)
      if aExtMode in VERMONT_WSJTX_MODES then
         begin
         Result := WSJTX_DUPE_KEY;
         end
      else
         begin
         Result := RTTY_DUPE_GROUP;
         end;
      end;
end;

function TContestVermontQP.ADIFCountyState(const aQso: ContestExchange): string;
begin
   (* A QSO from WSJT-X has the grid in DomesticQTH too, which the party base
      would take for a county. *)
   Result := '';
   if WSJTXGridOf(aQso) = '' then
      begin
      Result := inherited ADIFCountyState(aQso);
      end;
end;

function TContestVermontQP.RememberedExchange(const aQso: ContestExchange;
                                              out aText: string): boolean;
begin
   Result := WSJTXGridOf(aQso) <> '';
   if Result then
      begin
      aText := '';
      end
   else
      begin
      Result := inherited RememberedExchange(aQso, aText);
      end;
end;

function TContestVermontQP.EmitADIFContestFields(const aQso: ContestExchange): string;
var
   grid: string;
begin
   Result := inherited EmitADIFContestFields(aQso);
   grid := WSJTXGridOf(aQso);
   if grid <> '' then
      begin
      Result := Result + EmitADIFField('GRIDSQUARE', grid);
      end;
end;

function TContestVermontQP.FormatADIFReceivedExchange(const aQso: ContestExchange;
                                                      aExchangeCarriesRST: boolean): string;
var
   grid: string;
begin
   grid := WSJTXGridOf(aQso);
   if grid = '' then
      begin
      Result := inherited FormatADIFReceivedExchange(aQso, aExchangeCarriesRST);
      end
   else
      begin
      Result := ReceivedGridText(grid, aQso, aExchangeCarriesRST);
      end;
end;

procedure TContestVermontQP.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                            const aSession: TADIFImportSession;
                                            var aExch: ContestExchange);
var
   grid: string;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   (* The first four characters: a GRIDSQUARE may have eight. *)
   grid := FourCharacterGridSquareOf(
              Copy(Trim(string(aTemps.GridSquare)), 1, GRID_SQUARE_LENGTH));
   if IsWSJTXQSO(aExch) and (grid <> '') then
      begin
      StoreReceivedGrid(grid, aExch);
      end;
end;

function TContestVermontQP.UsesBand(aBand: BandType): boolean;
begin
   (* "VHF and UHF frequencies are allowed"; "Otherwise, operators may use
      any frequency allowed by their license". 30, 17 and 12 m are credited
      here for their FT8/FT4 exception, which UsesBandInMode states. *)
   Result := not (aBand in [AllBands, NoBand]);
end;

function TContestVermontQP.UsesBandInMode(aBand: BandType; aMode: ModeType;
                                          aExtMode: ExtendedModeType): boolean;
begin
   (* "Use of 30, 17 and 12 meters are prohibited except when operating
      FT8/FT4" (issue 269). FT8 and FT4 only -- not JT65 or FST4, which the
      rule does not name. A digital QSO with no recorded submode (eNoMode,
      eData) is "some digital submode" and is not proven off. *)
   if aBand in [Band30, Band17, Band12] then
      begin
      Result := (aMode = Digital) and
                (aExtMode in [eFT8, eFT4, eNoMode, eData]);
      end
   else
      begin
      Result := True;
      end;
end;

(* "Entrants may use any combination of modes." An identity fact: no station
   is asked. *)
function TContestVermontQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode in [CW, Phone, FM, Digital];
end;

function TContestVermontQP.CQExchangeDefault(const aStation: TStationContext): string;
begin
   (* aStation.MyState is the state the session SENDS (design 7.11/7.12): a
      Vermont station's county, anyone else's state or province. A DX
      entrant has none and sends the signal report only. *)
   if StatesNoLocation(aStation.MyState) then
      begin
      Result := ' 5NN';
      end
   else
      begin
      Result := ' 5NN ' + aStation.MyState;
      end;
end;

(* "An FT8 or FT4 contact cannot count for county multiplier credit", and its
   multipliers are grid squares only, "added to any other non-grid-square
   multipliers worked on other digital modes" -- so a WSJT-X QSO earns no
   multiplier of any kind TR4W counts. Every other QSO counts. *)
function TContestVermontQP.CountsAsMultiplier(const aQso: ContestExchange;
                                              aKind: RemainingMultiplierType): boolean;
begin
   Result := not IsWSJTXQSO(aQso);
end;

function TContestVermontQP.CountsDXMultiplier: boolean;
begin
   Result := Station.InHostState;
end;

class function TContestVermontQP.StatesNoLocation(const aLocation: string): boolean;
begin
   Result := (Trim(aLocation) = '') or (UpperCase(Trim(aLocation)) = 'DX');
end;

class function TContestVermontQP.WithoutDXLocation(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if StatesNoLocation(aMy.MyState) then
      begin
      Result.MyState := '';
      end;
end;

(* "For Vermont stations, the multipliers are: U.S. States, Canadian
   Provinces, DXCC Countries, Vermont Counties ..." -- DXCC yes inside
   Vermont; none outside, where an entrant works only Vermont stations. *)
function TContestVermontQP.HasDXMultiplier: boolean;
begin
   Result := CountsDXMultiplier;
end;

(* "DXCC Countries, as designated by the official ARRL DXCC listing. U.S.,
   Canada, Alaska and Hawaii will not count as DXCC multipliers." False is
   "leave the DX QTH as it was". *)
function TContestVermontQP.DXMultiplierKey(const aQso: ContestExchange;
                                           out aKey: DXMultiplierString): boolean;
begin
   Result := DXCCKeyExceptUSACanadaHawaiiAlaska(CountsDXMultiplier, aQso, aKey);
end;

(* The ARRL DXCC list where the entrant counts the DX multiplier; the CQ list
   for anyone else, who counts none. *)
function TContestVermontQP.CountryMode: CountryModeType;
begin
   Result := DXCCCountryMode(CountsDXMultiplier);
end;

function TContestVermontQP.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

(* "Vermont Club Stations" -- 7B(1)/(2), every entrant (issue 270). *)
function TContestVermontQP.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestVermontQP.AdditionalDomesticMultiplierKey(const aQso: ContestExchange;
                                                           out aKey: string): boolean;
begin
   Result := InStateCountyEarnsHostState(aQso, aKey);
end;

destructor TContestVermontQP.Destroy;
begin
   FClubCalls.Free;
   inherited Destroy;
end;

procedure TContestVermontQP.UseClubStationLines(aLines: TStrings; aFound: boolean);
begin
   if FClubCalls = nil then
      begin
      FClubCalls := TStringList.Create;
      FClubCalls.Sorted := True;
      FClubCalls.Duplicates := dupIgnore;
      FClubCalls.CaseSensitive := False;
      end;
   ParseVermontClubStations(aLines, FClubCalls, FClubYear);
   FClubFileFound := aFound;
   FClubsRead := True;
end;

procedure TContestVermontQP.EnsureClubStations;
var
   path: string;
   lines: TStringList;
   found: boolean;
begin
   if FClubsRead then
      begin
      Exit;
      end;
   path := PreferredDataFilePath(VT_CLUB_STATION_FILE_NAME);
   found := FileExists(path);
   lines := TStringList.Create;
   try
      if found then
         begin
         try
            lines.LoadFromFile(AnsiString(path));
         except
            on e: Exception do
               begin
               logger.Warn('[VTQP] the club-station file %s could not be read: %s',
                           [path, e.Message]);
               lines.Clear;
               end;
         end;
         end;
      UseClubStationLines(lines, found);
   finally
      lines.Free;
   end;
   if found then
      begin
      logger.Info('[VTQP] club stations: %d calls for %d, from %s',
                  [FClubCalls.Count, FClubYear, path]);
      end
   else
      begin
      logger.Info('[VTQP] no club-station file (%s): Vermont club stations count as no multiplier',
                  [VT_CLUB_STATION_FILE_NAME]);
      end;
end;

function TContestVermontQP.ClubStationOf(const aQso: ContestExchange): string;
var
   call: string;
begin
   Result := '';
   EnsureClubStations;
   if (FClubYear = 0) or (FClubCalls.Count = 0) then
      begin
      Exit;
      end;
   (* THE QSO'S OWN UTC DATE, never the clock (Q35). A record with no date
      is matched to no year. qtYear is the year less 2000. *)
   if (aQso.tSysTime.qtMonth = 0) or
      (2000 + integer(aQso.tSysTime.qtYear) <> FClubYear) then
      begin
      Exit;
      end;
   call := UpperCase(Trim(CallWithoutRoverCounty(Trim(string(aQso.Callsign)))));
   if FClubCalls.IndexOf(AnsiString(call)) >= 0 then
      begin
      Result := call;
      end;
end;

function TContestVermontQP.PrefixMultiplierKey(const aQso: ContestExchange;
                                               out aKey: PrefixMultiplierString): boolean;
begin
   aKey := PrefixMultiplierString(ClubStationOf(aQso));
   Result := True;
end;

function TContestVermontQP.ContestOpenNotice(aCurrentYear: integer): string;
begin
   EnsureClubStations;
   Result := VermontClubStationNotice(FClubFileFound, FClubYear, aCurrentYear,
                                      VT_CLUB_STATION_FILE_NAME);
end;

function TContestVermontQP.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.PrefixMultsCaption := STotalsClubStationMults;
   Result.PrefixMultsCaptionCW := 'CW Clubs';
   Result.PrefixMultsCaptionPhone := 'Ph Clubs';
end;

(* 9(A): "THE USE OF ANY SOFTWARE WHICH LOOKS UP ADDRESS INFORMATION VIA
   DATABASE OR INTERNET IS PROHIBITED." *)
function TContestVermontQP.ExchangeMayBePrefilledFromOutside: boolean;
begin
   Result := False;
end;

(* "Use of spotting nets (operator arrangements involving assistance through
   DX-alerting nets, Packet Cluster, CW Skimmer, self spotting, etc.) is
   permitted." (VT-QSO-PARTY-Rules.txt) *)
function TContestVermontQP.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestVermontQP.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received QTH and the club-station (prefix) multiplier,
   and the DX multiplier for an entrant in Vermont (CountsDXMultiplier,
   the predicate HasDXMultiplier answers from). *)
function TContestVermontQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColPrefixMult, logColQTH];
   if CountsDXMultiplier then
      begin
      Include(Result, logColDXMult);
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestVermontQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestVermontQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   logger := TLogLogger.GetLogger('uContestVermontQP');
   RegisterContestById(VT_QSO_PARTY_CONTEST_ID, TContestVermontQP);

end.
