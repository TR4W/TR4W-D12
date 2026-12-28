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

(* DARC CHRISTMAS CONTEST -- DARC-XMAS.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 210;  QRZRUID: 100;  Pxm: Prefix;
   ZnM: NoZoneMults;  AIE: NoInitialExchange;  DM: WYSIWYGDomestic;
   P: 0;  AE: RSTAndQSONumberOrDomesticQTHExchange;  XM: NoDXMults;
   QP: OnePointPerQSO;  ADIFName: '';  CABName: '';
   FriendlyName: 'DARC Christmas Contest'

  SCORING IS OnePointPerQSO, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree):

      RXData.QSOPoints := 1;

  so the whole rule is FixedModePoints(Mode, 1, 1, 1) -- CW, phone, everything
  else. Digital scores the phone value, as the legacy arm does.

  FCONTEST had an arm for this contest: LITERAL DOMESTIC QTH on,
  AddDomesticCountry('DL'), and SPRINT QSY RULE on. uNewContest asks for
  the DOK and shows a "Germany" check box. LOGCFG names it in a
  CQ-exchange arm that is inside a commented-out block, so nothing is
  read from it. The arm is this class's DescribeSession since M7a; the
  uNewContest prompt moves at M9.

  SPRINT QSY RULE IS A SETTING, NOT A BRANCH: MainUnit and LOGDDX read
  Settings.Contest.SprintQsyRule, which this class's DescribeSession
  states and FCONTEST's applier sets; scoring neither sees nor changes it.

  THIS IS NOT THE XMAS CONTEST (uContestXmas) -- a different row, a
  different event, and a different point rule.

  NOT A STATE QSO PARTY: P is 0 and it has no other family, so it
  sits on TContestBase directly and states its own points, calling
  FixedModePoints as a helper (TContestFixedPoints retired at M3).

  THE CABRILLO CONTEST: NAME IS WA7BNM'S XMAS SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  BLANK CABName, FriendlyName AND ADIFName ALL MEAN "THE ENUM'S SPELLING";
  the getters below state the value each resolves to, never the empty
  string. ADIFName joined the other two at M1 (2026-10-01): a blank one
  was always exported as the enum's spelling, and the id is now what
  export writes, so import matches it.

  EXCHANGE PARSING IS NOT MOVED (M5). EXPORT IS THE CLASS'S, THROUGH HELPERS
  (M11 S9b, S9c): the contest has no export rule of its own, so it states its
  ADIF STX_STRING and its two Cabrillo columns by calling the named helpers
  its exchange uses (uCabrilloExchange). *)
unit uContestDARCXmas;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestDARCXmas = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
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
      (* EVERY WORD RECEIVED IS RS(T), A SERIAL, NM OR A DOK (NY4I,
         2026-12-16; DARC-XMAS-RULES.txt 4) -- uDomesticKey.IsDARCExchangeWord;
         any other is refused before the format's parse. A DL station's
         exchange must carry its DOK or NM (see the body). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function WithSentDOK(const aMy: TMyStationExchange): TMyStationExchange;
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
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function DescribeNewContestHome(out aHome: TNewContestHome): boolean; override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* see TContestBase.DomesticQTHReplacesDXMultiplier (M11 S6). *)
      function DomesticQTHReplacesDXMultiplier: boolean; override;
      (* NM COUNTS AS NO DOMESTIC MULTIPLIER -- see the body and
         TContestBase.CountsAsMultiplier. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   end;

implementation

uses
   SysUtils,
   uExchangeFields,
   uCabrilloExchange,
   uContestRegistry, uContestFixedPoints,
   (* DARCExchangeHasImproperWord -- the DARC contests' received word. *)
   uDomesticKey,
   (* SExchangeImproperDOKOrSerial, SExchangeGermanStationSendsDOKOrNM *)
   uAppStrings,
   uTR4WStrings;

procedure TContestDARCXmas.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestDARCXmas.GetDisplayName: string;
begin
   Result := 'DARC Christmas Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CSV row DARC-XMAS: status candidate. CANDIDATE: dates from NY4I's intake (2026-11-17), the recurrence rule inferred
   from them; not yet checked against the sponsor's rules. *)
function TContestDARCXmas.GetSchedule: string;
begin
   Result := '12-26 at 08:30 UTC for 150m';
end;

function TContestDARCXmas.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 210), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'DARC-XMAS', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias.

      TR4W's XMAS contest (uContestXmas) is a DIFFERENT event, the SSA
      Jultest (NY4I, 2026-10-19), and writes its sponsor's SSA-JULTEST, so
      no other contest writes XMAS. *)
   Result := 'XMAS';
end;

function TContestDARCXmas.GetADIFContestId: string;
begin
   (* WHAT TR4W'S ADIF EXPORT WRITES, AND SO WHAT ITS IMPORT MATCHES. The
      row's ADIFName is blank, and export has always written the enum's own
      spelling in its place; this states that id. It was '' until M1
      (2026-10-01), which is why a file TR4W exported for this contest
      never re-imported to it (inventory D9). See
      TContestBase.GetADIFContestId. *)
   Result := 'DARC-XMAS';
end;

function TContestDARCXmas.GetWA7BNMId: integer;
begin
   Result := 210;
end;

function TContestDARCXmas.GetQRZRUId: integer;
begin
   Result := 100;
end;

function TContestDARCXmas.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestDARCXmas.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestDARCXmas.GetFriendlyName: string;
begin
   Result := 'DARC Christmas Contest';
end;

function TContestDARCXmas.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestDARCXmas.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndQSONumberOrDomesticQTHExchange;
end;

function TContestDARCXmas.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestDARCXmas.ParseReceivedExchangeFormat(const aText: string;
                                                      aParsers: TExchangeParsers;
                                                      var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndQSONumberOrDomesticQTH(aText, aExch);
end;

(* A GERMAN STATION SENDS ITS DOK OR NM -- DARC-XMAS-RULES.txt 4: "German
   stations send RS(T) and their DOK", a non-member "NM" instead; 2026-12-16.
   At EVERY entrant: the rules name the sender, not the receiver. The worked
   station's country is the one live entry located before the parse (CTY's
   DL). '599 123' from a DL call is refused with
   SExchangeGermanStationSendsDOKOrNM; a serial alone from any other station
   stays accepted ("All stations outside of Germany, send only: RS(T) +
   serial number"). The format parses onto a COPY, so a refusal writes
   nothing to the record -- the DARC 10 m's shape, the rule
   uDomesticKey.DARCGermanStationLacksDOKOrNM. *)
function TContestDARCXmas.ParseReceivedExchange(const aText: string;
                                                const aSession: TReceivedExchangeSession;
                                                var aExch: ContestExchange;
                                                out aErrorMessage: string): boolean;
var
   refused: string;
   parsed: ContestExchange;
begin
   if DARCExchangeHasImproperWord(aText, refused) then
      begin
      Result := False;
      aErrorMessage := SExchangeImproperDOKOrSerial;
      if Assigned(aSession.MarkRefusedWord) then
         begin
         aSession.MarkRefusedWord(refused);
         end;
      Exit;
      end;

   parsed := aExch;
   Result := inherited ParseReceivedExchange(aText, aSession, parsed, aErrorMessage);
   if not Result then
      begin
      Exit;
      end;

   if DARCGermanStationLacksDOKOrNM(string(parsed.QTH.CountryID), aText) then
      begin
      Result := False;
      aErrorMessage := SExchangeGermanStationSendsDOKOrNM;
      Exit;
      end;

   aExch := parsed;
end;

procedure TContestDARCXmas.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteStatedExchange;
end;

function TContestDARCXmas.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

(* THE DOK WE SEND, OR 'NM' FOR A GERMAN STATION THAT IS NO MEMBER; '' OUTSIDE
   GERMANY, where rule 4 has every station send a serial number (issue 577). *)
function TContestDARCXmas.WithSentDOK(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if Station.MyCountry <> 'DL' then
      begin
      Result.MyState := '';
      end
   else if Trim(aMy.MyState) = '' then
      begin
      Result.MyState := 'NM';
      end;
end;

procedure TContestDARCXmas.DescribeSentExchange(aSent: TSentExchange);
var
   dok: string;
begin
   aSent.RST;
   dok := WithSentDOK(aSent.My).MyState;
   if dok <> '' then
      begin
      aSent.Location(dok);
      end
   else
      begin
      aSent.Serial;
      end;
end;

function TContestDARCXmas.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(WithSentDOK(aMy), aQso, aCtx);
end;

function TContestDARCXmas.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
end;

function TContestDARCXmas.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfCQZoneMode];
end;

function TContestDARCXmas.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- this is not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestDARCXmas.DescribeSession(const aStation: TStationContext;
                                           aSession: TSessionDefaults);
begin
   (* "All stations outside of Germany, send only: RS(T) + serial number"
      (rule 4). What takes the serial's place is a DOK, which New Contest asks
      under "I am in Germany" -- so only a value stated for THIS contest is
      sent. The station's everyday state was sent as one (2026-11-28). *)
   SendOnlyAStateStatedForThisContest(aStation, aSession);
   aSession.LiteralDomesticQTH := True;
   aSession.AddDomesticCountry('DL');
   aSession.SprintQSYRule := True;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for DARC10M, WAG.
   The same steps on ticking the box stood for DARC10M, WAG.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestDARCXmas.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_GERMANY);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURDOK, ncfMyState);
end;

(* THE BOX'S REGION IS THE DOMESTIC COUNTRIES DescribeSession states --
   issue 167. The New Contest dialog asks once when MY CALL and the box
   disagree. *)
function TContestDARCXmas.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`Prefix`) until the kind was deleted. *)
function TContestDARCXmas.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   The CTY prefix of every QSO -- SetPrefix's `Prefix` arm. *)
function TContestDARCXmas.PrefixMultiplierKey(const aQso: ContestExchange;
                                              out aKey: PrefixMultiplierString): boolean;
begin
   aKey := aQso.QTH.Prefix;
   Result := True;
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   WYSIWYGDomestic arm (the trait): the text as received is both the multiplier and
   the QTH, cut to the field's ten characters, and it is always found. *)
function TContestDARCXmas.DomesticMultiplierFromQTH(const aText: Str20;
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
function TContestDARCXmas.DomesticQTHReplacesDXMultiplier: boolean;
begin
   Result := True;
end;

(* NM IS NO MULTIPLIER -- DARC-XMAS-RULES.txt 4 ("NM does not count as a
   multiplier"); 2026-12-16. The text as received is this contest's key
   (WYSIWYG, so NM was always ACCEPTED), and NM was counted as one until now.
   Asked of the domestic kind only: the prefix ("per DOK and per prefix",
   rule 5) is still the sheet's. *)
function TContestDARCXmas.CountsAsMultiplier(const aQso: ContestExchange;
                                             aKind: RemainingMultiplierType): boolean;
begin
   Result := True;
   if aKind = rmDomestic then
      begin
      Result := not QSOQTHIsDARCNoMember(string(aQso.DomMultQTH),
                                         string(aQso.DomesticQTH),
                                         string(aQso.QTHString));
      end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestDARCXmas.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive,
                                         logColPrefixMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestDARCXmas.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: The sponsor has mixed, CW and SSB categories
   (docs/ContestRules/XMAS/DARC-XMAS-RULES.txt), so the entrant picks. *)
function TContestDARCXmas.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(DARCXMAS, TContestDARCXmas);

end.
