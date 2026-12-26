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

(* ALL JA.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'allja';  WA7BNM: 0000;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;
   AE: RSTALLJAPrefectureAndPrecedenceExchange;  XM: NoDXMults;
   QP: OnePointPerQSO;  ADIFName: '';  CABName: '';  FriendlyName: ''

  SCORING IS OnePointPerQSO, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree):

      RXData.QSOPoints := 1;

  so the whole rule is FixedModePoints(Mode, 1, 1, 1) -- CW, phone, everything
  else. Digital scores the phone value, as the legacy arm does.

  FCONTEST had an arm for this contest:
      ActiveBand := Band80, shared with YOTA.
  That is contest SETUP, not scoring, and since M7a it is this class's
  DescribeSession -- the arm is gone from FCONTEST.

  BLANK CABName, FriendlyName AND ADIFName ALL MEAN "THE ENUM'S SPELLING";
  the getters below state the value each resolves to, never the empty
  string. ADIFName joined the other two at M1 (2026-10-01): a blank one
  was always exported as the enum's spelling, and the id is now what
  export writes, so import matches it.

  EXCHANGE PARSING IS NOT MOVED (M5). EXPORT IS THE CLASS'S, THROUGH HELPERS
  (M11 S9b, S9c): the contest has no export rule of its own, so it states its
  ADIF STX_STRING and its two Cabrillo columns by calling the named helpers
  its exchange uses (uADIFExchange, uCabrilloExchange). *)
unit uContestAllJA;

{$I tr4w.inc}

interface

uses
   VC, uContestBase,
   (* TStationFact -- StationFactProblem's parameter. *)
   uSettingsModel;

const
   (* WHAT THE TWO STARTUP FIELDS TAKE -- whole-value patterns (NY4I,
      2026-11-23): a JARL prefecture number of DXLog's ALLJA.txt list, 02..48
      and Hokkaido's 101..114; and one power class letter. Public so a test
      can pin them. *)
   ALLJA_PREFECTURE_PATTERN  = '^(0[2-9]|[1-3][0-9]|4[0-8]|10[1-9]|11[0-4])$';
   ALLJA_POWER_CLASS_PATTERN = '^[HMLP]$';

(* THE ADIF PRIMARY ADMINISTRATIVE SUBDIVISION for an ALL JA prefecture number
   (NY4I, 2026-11-24): the ALL JA's Hokkaido regions 101..114 all fall under
   ADIF's single Hokkaido, '01'; 48, Ogasawara, is its own DXCC entity and
   ADIF's 'O'; every other number 02..47 is its own code. WHERE NO CODE CAN BE
   DETERMINED -- text, nothing, a number the contest does not have -- THE
   ANSWER IS '' AND THE STATE IS OMITTED, for MY_STATE and STATE alike. Public
   so a test can pin it. *)
function ADIFPrefectureCode(const aPrefecture: string): string;

(* THE RECEIVED POWER CLASS LETTER (H M L P) of a logged ALL JA QSO -- the
   ONE answer every reader asks (the Cabrillo column, the ADIF tag, the
   remembered exchange). It is the record's Power field (rcvd_power) since
   2026-11-24; a QSO logged before then carries it in Precedence, the
   Sweepstakes slot the parser reused, so that is read when Power is empty.
   '' when neither holds one. *)
function AllJAReceivedPowerClass(const aQso: ContestExchange): string;

type
   TContestAllJA = class(TContestBase)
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
      function GetADIFPowerTag: string; override;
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
      function EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                      const aQso: ContestExchange;
                                      aExchangeCarriesRST: boolean): string; override;
      function ADIFWorkedStationState(const aQso: ContestExchange): string; override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
   public
      (* The power class is H, M, L or P here -- see the body. *)
      function StationFactProblem(aFact: TStationFact;
                                  const aValue: string): string; override;
   protected
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE NEW CONTEST DIALOG -- see TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* THE RECEIVED FIELDS, plus an older log's power class -- see the body. *)
      function EmitADIFReceivedFields(const aQso: ContestExchange): string; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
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
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   uADIF,           (* EmitADIFField *)
   uAppStrings,     (* SNewContestEnterPowerClass *)
   uTR4WStrings,    (* TC_PREFECTURE *)
   uContestRegistry, uContestFixedPoints,
   utils_text;      (* ValChecked *)

function ADIFPrefectureCode(const aPrefecture: string): string;
var
   number, code: integer;
begin
   Result := '';
   ValChecked(Trim(aPrefecture), number, code);
   if code <> 0 then
      begin
      Exit;
      end;
   if number = 48 then
      begin
      (* Ogasawara: its own DXCC entity, whose ADIF subdivision code is 'O'. *)
      Result := 'O';
      Exit;
      end;
   if (number >= 101) and (number <= 114) then
      begin
      number := 1;
      end;
   if (number >= 1) and (number <= 47) then
      begin
      Result := SysUtils.Format('%.2d', [number]);
      end;
end;

function AllJAReceivedPowerClass(const aQso: ContestExchange): string;
begin
   Result := Trim(string(aQso.Power));
   if (Result = '') and (aQso.Precedence <> #0) then
      begin
      Result := string(aQso.Precedence);
      end;
end;

procedure TContestAllJA.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestAllJA.GetDisplayName: string;
begin
   (* The contest's human name: NY4I, the DXLog name (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'All JA Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row ALL JA: status candidate; rules
   https://www.jarl.org/Japanese/1_Tanoshimo/1-1_Contest/allja_rules.html;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestAllJA.GetSchedule: string;
begin
   Result := '4th Saturday of April at 12:00 UTC for 24h';
end;

function TContestAllJA.GetCabrilloName: string;
begin
   (* THE SPONSOR'S CONTEST: NAME, ALL-JA (NY4I, 2026-11-23). It was the
      enum's spelling, 'ALL JA'. Write-only, so no read alias is needed. *)
   Result := 'ALL-JA';
end;

function TContestAllJA.GetADIFContestId: string;
begin
   (* WHAT TR4W'S ADIF EXPORT WRITES, AND SO WHAT ITS IMPORT MATCHES. The
      row's ADIFName is blank, and export has always written the enum's own
      spelling in its place; this states that id. It was '' until M1
      (2026-10-01), which is why a file TR4W exported for this contest
      never re-imported to it (inventory D9). See
      TContestBase.GetADIFContestId. *)
   Result := 'ALL JA';
end;

function TContestAllJA.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestAllJA.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestAllJA.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestAllJA.GetDomesticFileName: string;
begin
   Result := 'allja';
end;

function TContestAllJA.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'All JA Contest';
end;

function TContestAllJA.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestAllJA.GetExchangeKind: ExchangeType;
begin
   Result := RSTALLJAPrefectureAndPrecedenceExchange;
end;

function TContestAllJA.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   (* THE POWER CLASS IS THE POWER FIELD (2026-11-24): it was declared as a
      Precedence, the Sweepstakes slot, and so exported as ADIF's PRECEDENCE,
      which ADIF defines for Sweepstakes alone. *)
   Result := ExchangeFieldsRSTQTHPower;
end;

(* THE RECEIVED POWER CLASS IS A LETTER (H M L P), NOT WATTS, so it is not
   ADIF's RX_PWR (a number) but TR4W's own tag, beside the sent class's
   APP_TR4W_POWER_CLASS. uADIF's import reads it back into Power. *)
function TContestAllJA.GetADIFPowerTag: string;
begin
   Result := 'APP_TR4W_RCVD_POWER_CLASS';
end;

function TContestAllJA.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTALLJAPrefectureAndPrecedence(aText, aExch);
end;

(* THE RECEIVED PREFECTURE NUMBER, as the other station sent it. The parser
   (LOGSTUFF.ProcessRSTAllJAPrefectureAndPrecedenceExchange) leaves the bare
   digits in QTHString and FoundDomesticQTH resolves them to allja.dom's key
   ('2' is '02') in DomesticQTH. So the resolved key first, else the typed
   text. The parser wrote 'p' + the digits until 2026-11-24, and such an
   entry was never found in allja.dom, so no logged QSO carries one; the 'p'
   is still dropped here for a QTH that arrived some other way. *)
function ReceivedPrefectureNumber(const aQso: ContestExchange): string;
begin
   Result := Trim(string(aQso.DomesticQTH));
   if Result = '' then
      begin
      Result := Trim(string(aQso.QTHString));
      if (Result <> '') and ((Result[1] = 'p') or (Result[1] = 'P')) then
         begin
         Delete(Result, 1, 1);
         end;
      end;
end;

(* THE ALL JA'S STX_STRING (NY4I, 2026-11-23): the prefecture, a space and
   the power letter -- '12 H'. No RST, as DXLog's STX_STRING has none; the RSTs are
   RST_SENT and RST_RCVD. *)
function TContestAllJA.GetADIFSentExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
   (* WHAT IS SENT, AS THE CABRILLO COLUMN BELOW HAS IT: the report, then the
      prefecture and power letter as one word ('599 10M'). Until 2026-11-27
      this wrote '10 M', no report, while SRX_STRING carried one. *)
   Result := aMy.MyPrefecture + UpperCase(aMy.MyPowerClass);
   if Result <> '' then
      begin
      (* With nothing of ours to send the field stays left out (plan F26). *)
      Result := UnicodeFormat('%d %s', [integer(aQso.RSTSent), Result]);
      end;
end;

procedure TContestAllJA.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Prefecture(aSent.My.MyPrefecture + UpperCase(aSent.My.MyPowerClass));
end;

(* THE CABRILLO SENT COLUMNS: the RST we sent, then our prefecture and power
   letter as ONE word -- '599 10M'.

   THE RST IS PART OF THE LINE. JARL, the sponsor, logs a sent RST and a
   received RST (its e-log format page's ALL JA sample: '599 10M 599 25M'),
   and DXLog's ALLJA.txt CABRILLO_LINE names SENT and RCVD1, which DXLog's
   field definitions give as the sent and the received RST. Until 2026-11-26
   this class read those two keys as something else and wrote neither (issue
   361).

   THE LETTER IS JOINED TO THE NUMBER -- NY4I, Q1 (2026-10-15): "JARL I would
   defer to JARL's example being they are the sponsor", over DXLog's two
   columns (docs/F26_EXCHANGE_LAYOUTS.md). JARL's own Cabrillo pages that were
   read cover the All Asian DX only; no ALL JA Cabrillo line was found. *)
function TContestAllJA.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   (* The trailing space is the separator from the received call. *)
   Result := UnicodeFormat('%-3s %-4s ', [aCtx.RSTSent,
                                          aMy.MyPrefecture +
                                          UpperCase(aMy.MyPowerClass)]);
end;

(* THE CABRILLO RECEIVED COLUMNS: the RST received, then the other station's
   prefecture number and power letter (AllJAReceivedPowerClass: Power, else an
   older log's Precedence) -- the sent layout mirrored. *)
function TContestAllJA.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := UnicodeFormat('%-3s %-4s', [aCtx.RSTReceived,
                                         ReceivedPrefectureNumber(aQso) +
                                         AllJAReceivedPowerClass(aQso)]);
end;

(* OUR PREFECTURE AND POWER CLASS IN THE ADIF RECORD -- NY4I, 2026-11-23: the
   prefecture is ADIF's MY_STATE (the Primary Administrative Subdivision), the
   class letter TR4W's APP_TR4W_POWER_CLASS (ADIF's TX_PWR is watts). Both
   from the QSO's own row (aMy), written here, ahead of uADIF's station
   fields, so a recorded my_state never replaces the prefecture. *)
function TContestAllJA.EmitADIFExchangeFields(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              aExchangeCarriesRST: boolean): string;
begin
   Result := inherited EmitADIFExchangeFields(aMy, aQso, aExchangeCarriesRST) +
             EmitADIFField('MY_STATE', ADIFPrefectureCode(aMy.MyPrefecture)) +
             EmitADIFField('APP_TR4W_POWER_CLASS', UpperCase(aMy.MyPowerClass));
end;

(* A QSO LOGGED BEFORE 2026-11-24 holds the received class in Precedence and
   an empty Power, so the base, which writes the declared Power field only
   when it is not empty, writes nothing for it. Its letter is written here,
   under the same tag, so an older log loses no class -- and never as
   PRECEDENCE, which this contest no longer declares. *)
function TContestAllJA.EmitADIFReceivedFields(const aQso: ContestExchange): string;
begin
   Result := inherited EmitADIFReceivedFields(aQso);
   if (aQso.Power = '') and
      (AllJAReceivedPowerClass(aQso) <> '') then
      begin
      Result := Result + EmitADIFField(ADIFPowerTag, AllJAReceivedPowerClass(aQso));
      end;
end;

(* THE WORKED STATION'S ADIF STATE (NY4I, 2026-11-24): its prefecture as
   ADIF's Primary Administrative Subdivision for Japan, '01'..'47'; Hokkaido's
   regions 101..114 are '01' and Ogasawara (48) is 'O' (ADIFPrefectureCode).
   Where no code can be determined, no STATE is written. *)
function TContestAllJA.ADIFWorkedStationState(const aQso: ContestExchange): string;
begin
   Result := ADIFPrefectureCode(ReceivedPrefectureNumber(aQso));
end;

(* THE NEW CONTEST DIALOG ASKS FOR THE TWO FIELDS THE EXCHANGE SENDS (NY4I,
   2026-11-23). The numbers are the sponsor's list -- 02..47 the prefectures,
   48 Ogasawara and Hokkaido's regions 101..114 -- which allja.dom now
   lists exactly (49, 50 and 115..118 were D7 leftovers, removed 2026-11-24). *)
procedure TContestAllJA.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AddStartUpField(ncfMyPrefecture, 'MY PREFECTURE', TC_PREFECTURE,
                            ALLJA_PREFECTURE_PATTERN, nitNumeric);
   aPrompts.AddStartUpField(ncfMyPowerClass, 'MY POWER CLASS', SNewContestEnterPowerClass,
                            ALLJA_POWER_CLASS_PATTERN, nitAlpha);
end;

(* THE FIELD TAKES ANY POWER SINCE 2026-11-27 (ARRL DX sends '100' or 'KW'
   in it), so this contest states its own four letters, the same ones its New
   Contest prompt takes. Empty is "not stated". *)
function TContestAllJA.StationFactProblem(aFact: TStationFact;
                                          const aValue: string): string;
var
   value: string;
begin
   Result := inherited StationFactProblem(aFact, aValue);
   value := UpperCase(Trim(aValue));
   if (aFact = sfPowerClass) and
      (value <> '')  and
      (value <> 'H') and
      (value <> 'M') and
      (value <> 'L') and
      (value <> 'P') then
      begin
      Result := SStationFieldPowerClass;
      end;
end;

function TContestAllJA.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfVHFBandsEnabled];
end;

function TContestAllJA.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- this is not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named ALLJA and YOTA; YOTA has no class and keeps its
   arm in FCONTEST. *)
procedure TContestAllJA.DescribeSession(const aStation: TStationContext;
                                        aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
   (* THE CW EXCHANGE THE STATION SENDS: RST, prefecture and power class,
      run together as the sponsor's examples write it (5NN 12H). Stated only
      when a prefecture is: there is no message to state without one, and
      the operator's own stays. *)
   if aStation.MyPrefecture <> '' then
      begin
      aSession.CQExchangeCW := ' 5NN ' + aStation.MyPrefecture +
                               UpperCase(aStation.MyPowerClass);
      aSession.SPExchangeCW := '5NN ' + aStation.MyPrefecture +
                               UpperCase(aStation.MyPowerClass);
      end;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestAllJA.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the prefecture and the power class. *)
function TContestAllJA.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH, logColPower];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestAllJA.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvPrefecture];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW, phone and mixed categories, the entrant's choice. *)
function TContestAllJA.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(ALLJA, TContestAllJA);

end.
