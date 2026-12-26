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

(* THE ARRL RTTY ROUNDUP.

  The ContestsArray row this class states, verbatim:

   Email: 'rttyru@arrl.org';  DF: 's48p14dc';  WA7BNM: 217;  QRZRUID: 56;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  DM: DomesticFile;  P: 0;  AE: RSTDomesticQTHOrQSONumberExchange;
   XM: ARRLDXCC;  QP: OnePointPerQSO;  ADIFName: 'ARRL-RTTY';
   CABName: '';  FriendlyName: 'ARRL RTTY Roundup'

  Blank CABName resolve to the enum's spelling, 'ARRL-RTTY'.

  THE ROW HAS NO AIE FIELD, so the class deliberately does not state one: the
  InitialExchangeKind comparison in Test_MovedRowValuesStillMatchTheArray is what
  proves that leaving it to the array still gives the array's answer.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7a) have moved since, and since 2026-12-16 it states its bands
  (80-10 m, no WARC) and its mode (RTTY) from the sponsor's rules 2.1 and
  2.2 -- see UsesBand.

  SCORING IS OnePointPerQSO, stated through the FixedModePoints helper:

      OnePointPerQSO: RXData.QSOPoints := 1;

  ITS IMPORT: a US or Canadian station sends its RST and a state or province, so
  the QTH is that report and the STATE tag; a DX station sends its RST and a
  serial number, so the QTH is the report and SRX. Either way the whole line is
  the exchange string. (The legacy arm logged QTH.CountryID at debug level; a
  contest class has no logger and the line is not carried.) *)
unit uContestARRLRTTYRoundup;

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
   TContestARRLRTTYRoundup = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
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
   public
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE DIGITAL (RTTY) MESSAGES -- issue 464. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
      (* THE CTY COUNTRY LIST -- see TContestBase.CountryMode (M11 S4). *)
      function CountryMode: CountryModeType; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   protected
      (* THE SPONSOR'S LOG PORTAL -- see TContestBase.SubmitsLogToARRL. *)
      function GetSubmitsLogToARRL: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE STATE, PROVINCE OR SECTION -- the site file ARRL-RTTY carries Call, Exch1,
         UserText (read 2026-11-20; 100% of rows). A few DX rows hold a country
         NAME where the log would remember nothing (a DX station sends a serial).
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* AN RTTY CONTEST SENDS 599 -- see
         TContestBase.DefaultSignalReport. *)
      function DefaultSignalReport: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   public
      (* ITS BANDS AND ITS MODE -- Q98 (design 8.2v). The sponsor's rules
         (docs/ContestRules/ARRL/RTTY-RU-Rules.pdf, version 3.0b), 2.1: "Use
         only the 3.5, 7, 14, 21, and 28 MHz bands" -- 80, 40, 20, 15 and
         10 m; no 160 m and no WARC band. 2.2: "Use only the Radioteletype
         (RTTY) mode". (2.4's RY is CabrilloModeString, below.) RTTY only:
         a Digital record the shared uContestBase.DigitalSubmodeIsRTTY
         credits as RTTY, as every RTTY contest asks it. FT8, FT4, PSK, the
         generic data modes (eData, eData_R, eData_FM) and every non-digital
         mode are automatic X-QSOs. *)
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
   public
      (* THE CABRILLO MODE COLUMN -- rule 2.4: "In the Cabrillo formatted log,
         contacts must be coded as RY (RTTY)." Every QSO UsesMode credits
         (DigitalSubmodeIsRTTY) is RY; the base wrote DG for eRTTY_R. An
         FT8, PSK or generic data X-QSO keeps the base's DG (uContestBase.CabrilloModeCreditedRTTYAsRY). *)
      function CabrilloModeString(aMode: ModeType;
                                  aExtMode: ExtendedModeType): string; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   SysUtils, uContestRegistry, uContestFixedPoints,
   utils_text,          (* ValChecked *)
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings,
   uDigitalContestMessages;

(* ARRL RTTY Roundup: the report once and the place twice -- the state ('&',
  read when sent) for a W/VE station, the serial ('#') for everyone else, the
  rule the shared writer (WriteRSTStateOrQSONumber) applies: a station that
  has a sent state sends it. Decided here from the set-up's state; an entrant
  who sets MY STATE afterwards is followed at the next log open. *)
procedure TContestARRLRTTYRoundup.DescribeDigitalMessages(const aStation: TStationContext;
                                                          aSession: TSessionDefaults);
var
   place: string;
begin
   if aStation.MyState <> '' then
      begin
      place := '&';
      end
   else
      begin
      place := '#';
      end;
   StateDigitalMessages(aSession, 'RU', '599', [place], ['QTH']);
end;

procedure TContestARRLRTTYRoundup.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

(* AN IMPORTED CONTACT IS STORED AS THE TYPED ONE IS (issue 562): 599 CT is the
   exchange, CT the QTH and its multiplier; 599 45 the exchange and 45 the
   serial. The report and the state together were put in the QTH, and the state
   was never looked up, so no imported state or province counted. *)
procedure TContestARRLRTTYRoundup.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                                  const aSession: TADIFImportSession;
                                                  var aExch: ContestExchange);
var
   place: string;
   received: string;
   serial: Longint;
   code: integer;
begin
   received := Trim(string(aExch.ExchString));
   if (aExch.QTH.CountryID = 'K') or (aExch.QTH.CountryID = 'VE') then
      begin
      (* The state or province field, else what was received: a file need not
         name the state twice. *)
      place := UpperCase(Trim(aTemps.State));
      if place = '' then
         begin
         place := UpperCase(Trim(aTemps.VE_Prov));
         end;
      if place <> '' then
         begin
         ImportDomesticQTH(aSession, place, aExch);
         end
      else
         begin
         place := UpperCase(NonNumericWords(aTemps.SRX_String));
         ImportDerivedDomesticQTH(aSession, place, aExch);
         end;
      aExch.QTHString := ShortString(place);
      received := place;
      end
   else
      begin
      aExch.QTHString := '';
      (* No SRX field: the number out of SRX_STRING. *)
      if (aExch.NumberReceived < 0) or
         (aExch.NumberReceived = $FFFF) then
         begin
         ValChecked(received, serial, code);
         if (code = 0) and (serial >= 0) and (serial < $FFFF) then
            begin
            aExch.NumberReceived := serial;
            end;
         end
      else
         begin
         received := IntToStr(aExch.NumberReceived);
         end;
      end;
   aExch.ExchString := ShortString(Trim(IntToStr(aExch.RSTReceived) + ' ' + received));
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY: NY4I's request of 2026-12-14
   names the RTTY Roundup as a RTTY contest. Every contest states its own
   mode (NY4I, 2026-12-15): the base has no answer. *)
function TContestARRLRTTYRoundup.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

function TContestARRLRTTYRoundup.GetDisplayName: string;
begin
   Result := 'ARRL RTTY Roundup';
end;

(* WHEN IT RUNS -- the ARRL's own calendar for 2026-2031
   (docs/ContestRules/ARRL/arrl-calendar-2026-2031.md, NY4I 2026-11-17):
   the first Saturday on or after Jan 2, so New Year's Day is never the
   start -- Jan 3 2026, Jan 2 2027, Jan 8 2028 (Jan 1 is a Saturday), Jan 6
   2029, Jan 5 2030, Jan 4 2031. 'the Saturday before 01-09' is that
   Saturday. CSV row ARRL-RTTY: verified; rules https://contests.arrl.org/ContestRules/RTTY-RU-Rules.pdf . The 1800Z start and 30 hours are
   the calendar row's, kept. *)
function TContestARRLRTTYRoundup.GetSchedule: string;
begin
   Result := 'the Saturday before 01-09 at 18:00 UTC for 30h';
end;

function TContestARRLRTTYRoundup.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'ARRL-RTTY';
end;

function TContestARRLRTTYRoundup.GetADIFContestId: string;
begin
   Result := 'ARRL-RTTY';
end;

function TContestARRLRTTYRoundup.GetWA7BNMId: integer;
begin
   Result := 217;
end;

function TContestARRLRTTYRoundup.GetQRZRUId: integer;
begin
   Result := 56;
end;

function TContestARRLRTTYRoundup.GetSubmissionEmail: string;
begin
   Result := 'rttyru@arrl.org';
end;

function TContestARRLRTTYRoundup.GetDomesticFileName: string;
begin
   Result := 's48p14dc';
end;

function TContestARRLRTTYRoundup.GetFriendlyName: string;
begin
   Result := 'ARRL RTTY Roundup';
end;

function TContestARRLRTTYRoundup.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHOrQSONumberExchange;
end;

function TContestARRLRTTYRoundup.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestARRLRTTYRoundup.ParseReceivedExchangeFormat(const aText: string;
                                                             aParsers: TExchangeParsers;
                                                             var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTHOrQSONumber(aText, aExch);
end;

function TContestARRLRTTYRoundup.DefaultSignalReport: string;
begin
   Result := RTTY_DEFAULT_REPORT;
end;

procedure TContestARRLRTTYRoundup.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestARRLRTTYRoundup.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestARRLRTTYRoundup.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                     const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
end;

procedure TContestARRLRTTYRoundup.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrSerial;
end;

function TContestARRLRTTYRoundup.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange;
                                                         const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
end;

function TContestARRLRTTYRoundup.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
end;

function TContestARRLRTTYRoundup.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfCQZoneMode];
end;

function TContestARRLRTTYRoundup.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestARRLRTTYRoundup.DescribeSession(const aStation: TStationContext;
                                                  aSession: TSessionDefaults);
begin
   aSession.AddDomesticCountries(DomesticCountriesKVE);
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL10, ARRL160, CQ160CW,
   CQ160SSB, CQWWRTTY.
   The same steps on ticking the box stood for ARRL10, ARRL160, ARRLDXCW.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestARRLRTTYRoundup.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxSendsStateOrProvince);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS THIS CONTEST'S DOMESTIC LIST -- issue
   167; the continent until review M16 (2026-11-16). Ticking it asks for the
   QTH to send, which the stations of DescribeSession's list (K, VE) send;
   an XE or KP4 entrant sends a serial. KH6 and KL7 send a serial too, as
   the list says: the sponsor's rules (docs/ContestRules/ARRL/RTTY-RU-Rules.pdf,
   version 3.0b) define "W/VE stations" as the United States "with the
   exception of Alaska and Hawaii" and "DX Stations" as "any non-W/VE
   station", 4.2.2 has DX stations send "a signal report and serial
   number", and 5.2.2 says "Hawaii (KH6) and Alaska (KL7) count as DXCC
   entities". *)
function TContestARRLRTTYRoundup.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCC`) until the kind was deleted. *)
function TContestARRLRTTYRoundup.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's ARRLDXCC. *)
function TContestARRLRTTYRoundup.DXMultiplierKey(const aQso: ContestExchange;
                                                 out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station -- the ARRLDXCC kind was in the ARRL set. *)
function TContestARRLRTTYRoundup.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestARRLRTTYRoundup.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRLRTTYRoundup.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

function TContestARRLRTTYRoundup.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestARRLRTTYRoundup.CallHistorySiteName: string;
begin
   Result := 'ARRL-RTTY';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial or state and the DX multiplier. *)
function TContestARRLRTTYRoundup.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestARRLRTTYRoundup.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

function TContestARRLRTTYRoundup.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20, Band15, Band10];
end;

function TContestARRLRTTYRoundup.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := (aMode = Digital) and
             DigitalSubmodeIsRTTY(aExtMode);
end;

function TContestARRLRTTYRoundup.CabrilloModeString(aMode: ModeType;
                                                    aExtMode: ExtendedModeType): string;
begin
   Result := CabrilloModeCreditedRTTYAsRY(aMode, aExtMode);
end;

initialization
   RegisterContest(ARRL_RTTY_ROUNDUP, TContestARRLRTTYRoundup);

end.
