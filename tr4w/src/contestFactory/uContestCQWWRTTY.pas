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

(* THE CQ WORLDWIDE DX CONTEST, RTTY.

  The ContestsArray row this class states, verbatim:

   Email: 'rtty@cqww.com';  DF: 's48p14dc';  WA7BNM: 130;  QRZRUID: 191;
   Pxm: NoPrefixMults;  ZnM: CQZones;  AIE: ZoneInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTZoneAndPossibleDomesticQTHExchange;
   XM: CQDXCC;  QP: CQWWRTTYQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'CQ Worldwide DX Contest, RTTY'

  Blank CABName and ADIFName resolve to the enum's spelling, 'CQ-WW-RTTY'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  NOT A MEMBER OF THE CQ WW FAMILY (M7b, DECIDED on evidence).
  TContestCQWWBase holds the CW and SSB runnings under ONE rule:
  CQWWQSOPointMethod (our own country 0, North America's 2) and its own
  ADIF import. This contest scores by another arm (our own country 1, no
  North American rule), sends a zone AND a state, counts domestic
  multipliers from s48p14dc, and has always imported through the base's
  default. Same sponsor, different rule, so it is its own class on
  TContestBase.

  SCORING: CQWWRTTYQSOPointMethod -- another continent 3, another country 2,
  our own country 1.

  SET-UP: none -- FoundContest's arm for it was commented out in D7, and
  that dead block was deleted at M7b. *)
unit uContestCQWWRTTY;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCQWWRTTY = class(TContestBase)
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
      (* A BREAK IS 60 MINUTES -- see TContestBase.MinimumOffTimeMinutes
         (Q60). *)
      function GetMinimumOffTimeMinutes: integer; override;
      (* THE 3830SCORES SUMMARY -- State/Prov, DX, Zones, this running's
         form. See TContestBase.Summary3830. *)
      function Get3830Summary: T3830SummaryLayout; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* THE DIGITAL (RTTY) MESSAGES -- issue 464; see uDigitalContestMessages. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
      (* THE STATE AFTER THE ZONE -- see TContestBase.SendsStateAfterZone (M11 S7). *)
      function SendsStateAfterZone: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   public
      (* ITS BANDS AND ITS MODE -- Q98 (design 8.2v; its S5 row, built with
         S1 for the CQ WW dry run, 2026-10-22). Sponsor (cqww.com RTTY rules:
         3.5, 7, 14, 21 and 28 MHz), DXLog's CQWWRTTY and WA7BNM 130 agree:
         80, 40, 20, 15 and 10 m -- no 160 m, unlike the CW and SSB
         runnings, which is one more reason it is not on their family base.
         RTTY only: a Digital record the shared
         uContestBase.DigitalSubmodeIsRTTY credits as RTTY (NY4I,
         2026-12-16: the generic data modes are not RTTY). FT8, FT4, PSK,
         eData, eData_R, eData_FM and every non-digital mode are automatic
         X-QSOs. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* AN RTTY CONTEST SENDS 599 -- see
         TContestBase.DefaultSignalReport. *)
      function DefaultSignalReport: string; override;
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
   uDigitalContestMessages,
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings;

procedure TContestCQWWRTTY.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if aQso.QTH.Continent <> Station.MyContinent then
      begin
      aQso.QSOPoints := 3;
      end
   else if rxCty <> Station.MyCountry then
      begin
      aQso.QSOPoints := 2;
      end
   else
      begin
      aQso.QSOPoints := 1;
      end;
end;

function TContestCQWWRTTY.GetDisplayName: string;
begin
   Result := 'CQ Worldwide DX Contest, RTTY';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-WW-RTTY: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestCQWWRTTY.GetSchedule: string;
begin
   Result := 'last full weekend of September at 00:00 UTC for 48h';
end;

function TContestCQWWRTTY.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'CQ-WW-RTTY';
end;

function TContestCQWWRTTY.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'CQ-WW-RTTY';
end;

function TContestCQWWRTTY.GetWA7BNMId: integer;
begin
   Result := 130;
end;

function TContestCQWWRTTY.GetQRZRUId: integer;
begin
   Result := 191;
end;

function TContestCQWWRTTY.GetSubmissionEmail: string;
begin
   Result := 'rtty@cqww.com';
end;

function TContestCQWWRTTY.GetDomesticFileName: string;
begin
   Result := 's48p14dc';
end;

function TContestCQWWRTTY.GetFriendlyName: string;
begin
   Result := 'CQ Worldwide DX Contest, RTTY';
end;

function TContestCQWWRTTY.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := ZoneInitialExchange;
end;

function TContestCQWWRTTY.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneAndPossibleDomesticQTHExchange;
end;

function TContestCQWWRTTY.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestCQWWRTTY.ParseReceivedExchangeFormat(const aText: string;
                                                      aParsers: TExchangeParsers;
                                                      var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneAndPossibleDomesticQTH(aText, aExch);
end;

function TContestCQWWRTTY.DefaultSignalReport: string;
begin
   Result := RTTY_DEFAULT_REPORT;
end;

procedure TContestCQWWRTTY.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTZone(SendsStateAfterZone);
end;

function TContestCQWWRTTY.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCQWWRTTY.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

function TContestCQWWRTTY.GetADIFSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange): string;
begin
   (* RST, ZONE, STATE OR 'DX' -- the same text the Cabrillo sent column
      prints. Plan F25, fixed 2026-10-14 (NY4I): the machine's format for this
      exchange ('%02u' of a ShortString zone) raised, and STX_STRING carried a
      placeholder. *)
   Result := ADIFSentRSTZoneStateDX(aMy, aQso);
end;

procedure TContestCQWWRTTY.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.TwoDigitZone;
   aSent.StateOrDX;
end;

function TContestCQWWRTTY.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTZoneStateDX(aMy, aQso, aCtx);
end;

function TContestCQWWRTTY.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTZoneQTHDX(aMy, aQso, aCtx);
end;

function TContestCQWWRTTY.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfCQZoneMode];
end;

(* 60 MINUTES, AS THE SUMMARY SHEET ALWAYS GAVE IT -- its token 'CQ-WW-RTTY'
   matched `Pos('CQ-WW', ...)`, so the RTTY running took CQ WW's break with
   the CW and SSB ones (Q60). Stated here, not inherited: this class is a
   sibling of the CW/SSB family, not under it. Whether the RTTY rules set an
   off time of their own is not settled by Q60's answer, which quotes
   DXLog's CQWW.txt only. *)
function TContestCQWWRTTY.GetMinimumOffTimeMinutes: integer;
begin
   Result := 60;
end;

(* THE 3830 FORM'S SUMMARY TABLE IS "Band QSOs State/Prov DX Zones", per band
   80-10 m then Total -- read from a claimed-score post for the 2026 edition on
   3830scores.com (2026-10-25). NOT the CW and SSB runnings' form: this one
   counts the W/VE states and provinces (the domestic multiplier, s48p14dc)
   and puts the countries before the zones -- one more reason it is not on
   their family base. The rows are UsesBand's five bands. *)
function TContestCQWWRTTY.Get3830Summary: T3830SummaryLayout;
begin
   SetLength(Result.MultiplierColumns, 3);
   Result.MultiplierColumns[0] := Make3830Column('State/Prov', [rmDomestic]);
   Result.MultiplierColumns[1] := Make3830Column('DX', [rmDX]);
   Result.MultiplierColumns[2] := Make3830Column('Zones', [rmZone]);
end;

function TContestCQWWRTTY.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL10, ARRL160,
   ARRL_RTTY_ROUNDUP, CQ160CW, CQ160SSB.
   The same steps on ticking the box stood for CQ160CW, CQ160SSB.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestCQWWRTTY.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxSendsStateOrProvince);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERSTATEFORUSPROVINCEFORCANADA, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS W/VE -- issue 167; the continent until
   review M16 (2026-11-16). Ticking it asks for "state for US, province for
   Canada", the domestic multiplier of s48p14dc (48 states, DC, the
   provinces: KH6 and KL7 are not in it). STATED, not read from
   DescribeSession: this contest's set-up adds no domestic country list. *)
function TContestCQWWRTTY.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   aHome.Countries := 'K VE';
   aHome.Continent := UnknownContinent;
   aHome.HomeIsInside := True;
   Result := True;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`CQDXCC`) until the kind was deleted. *)
function TContestCQWWRTTY.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's CQDXCC. *)
function TContestCQWWRTTY.DXMultiplierKey(const aQso: ContestExchange;
                                          out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the CQ zones, at every
   station. What the trait's CQZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. *)
function TContestCQWWRTTY.ZoneMultiplierCount: integer;
begin
   Result := CQ_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestCQWWRTTY.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestCQWWRTTY.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzCQZones;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestCQWWRTTY.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE ZONE EXCHANGE CARRIES THE STATE SENT, at every station -- M11 S7,
   2026-10-14. It was the session's RSTZoneAndPossibleDomesticQTH shape; see
   TContestBase.SendsStateAfterZone. *)
function TContestCQWWRTTY.SendsStateAfterZone: boolean;
begin
   Result := True;
end;

function TContestCQWWRTTY.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

function TContestCQWWRTTY.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

(* CQ WW RTTY (issue 464, 2026-12-14): the report once, then the zone twice
  and -- for a station that sends one, the rule SendsStateAfterZone states for
  the CW messages (FCONTEST.SetUpRSTMyZoneExchange) -- the state twice ('&',
  read when sent). The zone is SentZoneText, the CW messages' own. *)
procedure TContestCQWWRTTY.DescribeDigitalMessages(const aStation: TStationContext;
                                                   aSession: TSessionDefaults);
var
   place: string;
begin
   place := '';
   if SendsStateAfterZone and (aStation.MyState <> '') then
      begin
      place := '&';
      end;
   StateDigitalMessages(aSession, 'WW', '599', [SentZoneText(aStation), place],
                        ['ZONE', 'QTH']);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the zone, the state or province and the country. *)
function TContestCQWWRTTY.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColZoneMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQWWRTTY.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY: the RTTY running, which UsesMode credits alone. *)
function TContestCQWWRTTY.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

initialization
   RegisterContest(CQWWRTTY, TContestCQWWRTTY);

end.
