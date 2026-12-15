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

(* THE ARRL 10-METER CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '10meter@arrl.org';  DF: 'arrl10';  WA7BNM: 199;  QRZRUID: 14;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTDomesticQTHOrQSONumberExchange;
   XM: ARRLDXCCWithNoUSACanadaKH6OrKL7;  QP: ARRL10QSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'ARRL 10-Meter Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'ARRL-10'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: ARRL10QSOPointMethod -- 4 on CW, 2 otherwise.

  SET-UP: 10 m; DXCC without the ARRL-section countries; multiple bands
  off; K, VE, KH6, KL and XE are the domestic countries. *)
unit uContestARRL10;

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
   TContestARRL10 = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
      (* W/VE (Alaska and Hawaii included) and XE send a state or province;
         a number typed for one is refused (ARRL 10 rules, 4.2 to 4.4). A
         maritime or aeronautical mobile (VE0 included) keeps its number. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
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
      (* 10 m and nothing else -- issue 56; see the body. *)
      function UsesBand(aBand: BandType): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   protected
      (* THE CABRILLO HEADER -- M9a. *)
      function GetRequiresCabrilloLocation: boolean; override;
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
         THE STATE OR PROVINCE -- the site file ARRL-10M carries Call, Exch1,
         UserText (read 2026-11-20), Exch1 being the state, province or
         district. The log remembers the QTH alone for this exchange.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode. *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   SysUtils,        (* CharInSet, UpperCase *)
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uDXMultiplierKey,
   uContestRegistry,
   (* FixedModePoints -- the helper for a number per mode. *)
   uContestFixedPoints,
   (* SNewContestBox* -- the box names what is sent (issue 167). *)
   uAppStrings,
   uTR4WStrings;

function TContestARRL10.ParseReceivedExchange(const aText: string;
                                              const aSession: TReceivedExchangeSession;
                                              var aExch: ContestExchange;
                                              out aErrorMessage: string): boolean;
var
   call: string;
   i: integer;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   if (not Result) or (not Assigned(Station.IsDomesticCountryCall)) then
      begin
      Exit;
      end;
   (* Letters mean a state or province was typed; the parse judged it. *)
   for i := 1 to Length(aText) do
      begin
      if CharInSet(aText[i], ['A'..'Z', 'a'..'z']) then
         begin
         Exit;
         end;
      end;
   call := UpperCase(string(aExch.Callsign));
   (* VE0 is a Canadian maritime mobile. *)
   if (Copy(call, Length(call) - 2, 3) = '/MM') or
      (Copy(call, Length(call) - 2, 3) = '/AM') or
      (Copy(call, 1, 3) = 'VE0')                then
      begin
      Exit;
      end;
   if Station.IsDomesticCountryCall(string(aExch.Callsign)) then
      begin
      Result := False;
      aErrorMessage := TC_IMPROPERDOMESITCQTH;
      end;
end;

procedure TContestARRL10.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 4, 2, 2);
end;

(* THE BANDS: 10 m ONLY -- issue 56 (NY4I, 2024-12-14: "Mult needs for AZ
   ... show all the bands"), and Q98 S3's single-band statement. The
   contest's name says so, its own set-up says so (DescribeSession:
   Band10, MultipleBands off), and DXLog's ARRL_10.txt states BANDS=10.
   Until this statement the class inherited the base's "every band", so
   every needs strip and the totals headers offered 160-15 m. A QSO on any
   other band is logged, scores 0 and earns no multiplier (design 7.4,
   8.2v) -- as in ARRL 160. The modes (DXLog: CW;SSB) are NOT stated here:
   that is the other half of S3 and changes what a digital QSO scores. *)
function TContestARRL10.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand = Band10;
end;

function TContestARRL10.GetDisplayName: string;
begin
   Result := 'ARRL 10-Meter Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CANDIDATE: date taken from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestARRL10.GetSchedule: string;
begin
   Result := 'second full weekend of December at 00:00 UTC for 48h';
end;

function TContestARRL10.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'ARRL-10';
end;

function TContestARRL10.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'ARRL-10';
end;

function TContestARRL10.GetWA7BNMId: integer;
begin
   Result := 199;
end;

function TContestARRL10.GetQRZRUId: integer;
begin
   Result := 14;
end;

function TContestARRL10.GetSubmissionEmail: string;
begin
   Result := '10meter@arrl.org';
end;

function TContestARRL10.GetDomesticFileName: string;
begin
   Result := 'arrl10';
end;

function TContestARRL10.GetFriendlyName: string;
begin
   Result := 'ARRL 10-Meter Contest';
end;

function TContestARRL10.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestARRL10.GetExchangeKind: ExchangeType;
begin
   Result := RSTDomesticQTHOrQSONumberExchange;
end;

function TContestARRL10.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestARRL10.ParseReceivedExchangeFormat(const aText: string;
                                                    aParsers: TExchangeParsers;
                                                    var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTDomesticQTHOrQSONumber(aText, aExch);
end;

procedure TContestARRL10.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestARRL10.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestARRL10.GetADIFSentExchange(const aMy: TMyStationExchange;
                                            const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
end;

function TContestARRL10.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange;
                                                const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
end;

function TContestARRL10.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
end;

function TContestARRL10.GetFlags: TContestFlags;
begin
   Result := [cfQSOByMode, cfMultByMode];
end;

function TContestARRL10.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestARRL10.DescribeSession(const aStation: TStationContext;
                                         aSession: TSessionDefaults);
begin
   aSession.Band := Band10;
   aSession.MultipleBands := False;
   aSession.AddDomesticCountries(DomesticCountriesKVEKH6KL);
   aSession.AddDomesticCountry('XE');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRL160, ARRL_RTTY_ROUNDUP,
   CQ160CW, CQ160SSB, CQWWRTTY.
   The same steps on ticking the box stood for ARRL160, ARRLDXCW,
   ARRL_RTTY_ROUNDUP.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestARRL10.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmInCaption(SNewContestBoxInNorthAmerica);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERTHEQTHTHATYOUWANTTOSEND, ncfMyState,
                                                  SNewContestStateProvinceLabel);
end;

(* THE "I SEND A STATE OR PROVINCE" BOX IS THIS CONTEST'S DOMESTIC LIST -- issue
   167; the continent until review M16 (2026-11-16). Ticking it asks for the
   QTH to send, which the stations of DescribeSession's list send (K, VE,
   KH6, KL, XE): a KH6 entrant (Oceania) was questioned for ticking it and a
   KP4 (North America, a DX station here) was not. *)
function TContestARRL10.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* THE CABRILLO FILE IS NOT STARTED WITHOUT A LOCATION -- PostUnit's guard,
   which named this contest and Winter Field Day, moved here at M9a
   (2026-10-02). Each holds its own copy (design 1.4). *)
function TContestARRL10.GetRequiresCabrilloLocation: boolean;
begin
   Result := True;
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   this class stated (`ARRLDXCCWithNoARRLSections`) until the kind was
   deleted. *)
function TContestARRL10.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country but the ARRL section countries -- the
   ARRLDXCCWithNoARRLSections arm. *)
function TContestARRL10.DXMultiplierKey(const aQso: ContestExchange;
                                        out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not IsARRLSectionCountry(aQso.QTH.CountryID) then
      begin
      aKey := aQso.QTH.CountryID;
      Result := True;
      end;
end;

(* THE CTY COUNTRY LIST -- M11 S4, 2026-10-14, moved from uSettingsEffects.
   DXCC only, at every station. *)
function TContestARRL10.CountryMode: CountryModeType;
begin
   Result := ARRLCountryMode;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestARRL10.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE SPONSOR'S LOG PORTAL -- an ARRL contest, whose log goes to the
   ARRL's submission site (TContestBase.SubmitsLogToARRL, 2026-11-11). *)
function TContestARRL10.GetSubmitsLogToARRL: boolean;
begin
   Result := True;
end;

function TContestARRL10.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestARRL10.CallHistorySiteName: string;
begin
   Result := 'ARRL-10M';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial or state and the DX multiplier. *)
function TContestARRL10.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColDXMult, logColQTH];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW, phone and mixed are categories the entrant chooses. *)
function TContestARRL10.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(ARRL10, TContestARRL10);

end.
