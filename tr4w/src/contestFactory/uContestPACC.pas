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

(* THE DUTCH PACC CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'pacc';  WA7BNM: 249;  QRZRUID: 66;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTAndQSONumberOrDomesticQTHExchange;
   XM: NoDXMults;  QP: OnePointPerQSO;  ADIFName: '';
   CABName: '';  FriendlyName: 'Dutch PACC Contest'

  Blank ADIFName and CABName are the enum's spelling, 'PACC'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = PACC` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS OnePointPerQSO, stated through the FixedModePoints helper:

      OnePointPerQSO: RXData.QSOPoints := 1;

  THE SESSION RUNS A DIFFERENT EXCHANGE FROM THE ROW, and the export rule
  lives there. FCONTEST's PACC arm sets ActiveExchange to
  RSTDomesticQTHExchange for every station (the contest matrix shows nothing
  else), and inside that shared arm `if Contest in [SPDX, PACC]` put OUR
  SERIAL in the state column. That is this class's sent side now, Cabrillo
  and ADIF alike; the received column is a shared helper's, chosen by the
  station as DescribeSession chooses (M11 S9c). (SP DX's half of
  that test was dead -- SP DX never runs that exchange -- and went with it.)
  The row's own AE is transcribed unchanged. M7a moved the arm into
  DescribeSession as it stood: a PA station runs the row's exchange and
  everyone else RSTDomesticQTHExchange -- the matrix has no PA variant, so
  only the second is pinned there.

  2026-10-16, Q22 (docs/CONTEST_FACTORY_OPEN_QUESTIONS.md): ANSWERED, and a
  DEFECT FIXED. Both exchanges are right, one per station (PACC 2026 rules
  6 and 7.1): a non-Dutch station sends RST + serial, a Dutch one RST + its
  province. The sent column above wrote OUR SERIAL at every station; D7 did
  that only in the RSTDomesticQTHExchange arm (non-PA). A PA entrant took
  the OR-exchange arm -- RST + MY STATE, or RST + serial when MY STATE is
  empty (D7 PostUnit.PAS:3372, uCabrilloExchange.pas:474). So the sent
  column now chooses by station, through IsDutchEntrant -- the test
  DescribeSession makes on aStation, asked of the station this object
  holds (the exporters ask ActiveContest's object, PostUnit.ExchangeContest,
  so it carries the entrant). A Dutch entrant's log had carried a serial
  where its province belongs. *)
unit uContestPACC;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestPACC = class(TContestBase)
   private
      (* THE ONE STATION TEST -- a Dutch entrant (MY COUNTRY 'PA'), exactly
         as DescribeSession tests aStation. Every answer that moves with the
         entrant asks it: the DX multiplier, the received format and column,
         the several-QTH rule and, since Q22 (2026-10-16), the sent column. *)
      function IsDutchEntrant: boolean;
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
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
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
      (* SEVERAL QTHs FROM ONE ENTRY -- see TContestBase.LogsSeveralQTHsFromOneEntry (M11 S7). *)
      function LogsSeveralQTHsFromOneEntry: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns
         (2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
      (* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
         TContestBase.DefaultCategoryMode (2026-12-15). *)
      function DefaultCategoryMode: tCategoryMode; override;
   end;

implementation

uses
   uCabrilloExchange,
   uADIFExchange,
   uExchangeFields,
   uCallSignRoutines,
   utils_text,
   SysUtils, uContestRegistry, uContestFixedPoints,
   uTR4WStrings;

procedure TContestPACC.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

function TContestPACC.IsDutchEntrant: boolean;
begin
   Result := Station.MyCountry = 'PA';
end;

(* THE SENT COLUMN, BY STATION -- Q22, 2026-10-16 (see the header).
   A Dutch entrant: RST and its province (MY STATE as this session sends
   it), or RST and the serial when that is empty -- D7's
   RSTAndQSONumberOrDomesticQTHExchange arm, which the shared helper
   transcribes. Anyone else: RST and OUR SERIAL in RSTDomesticQTHExchange's
   state column, as before. *)
function TContestPACC.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   if IsDutchEntrant then
      begin
      Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
      end
   else
      begin
      Result := Format('%-3s %-7s', [aCtx.RSTSent, IntToStr(aQso.NumberSent)]);
      end;
end;

function TContestPACC.GetADIFSentExchange(const aMy: TMyStationExchange;
                                          const aQso: ContestExchange): string;
begin
   if IsDutchEntrant then
      begin
      Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
      end
   else
      begin
      Result := Format('%-3d %-7s', [aQso.RSTSent, IntToStr(aQso.NumberSent)]);
      end;
end;

procedure TContestPACC.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if IsDutchEntrant then
      begin
      aSent.StateOrSerial;
      end
   else
      begin
      aSent.Serial;
      end;
end;

function TContestPACC.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   if IsDutchEntrant then
      begin
      Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
      end
   else
      begin
      Result := CabrilloReceivedRSTQTHDX(aMy, aQso, aCtx);
      end;
end;

function TContestPACC.GetDisplayName: string;
begin
   Result := 'Dutch PACC Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row PACC: status candidate; rules
   https://veron.nl/vereniging/commissies-en-werkgroepen/traffic-bureau/hf-contesten/pacc-rules/;
   rules year 2026/2027. CANDIDATE: date from a calendar, not yet checked
   against the sponsor's rules. *)
function TContestPACC.GetSchedule: string;
begin
   Result := '2nd Saturday of February at 12:00 UTC for 24h';
end;

function TContestPACC.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'PACC';
end;

function TContestPACC.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'PACC';
end;

function TContestPACC.GetWA7BNMId: integer;
begin
   Result := 249;
end;

function TContestPACC.GetQRZRUId: integer;
begin
   Result := 66;
end;

function TContestPACC.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestPACC.GetDomesticFileName: string;
begin
   Result := 'pacc';
end;

function TContestPACC.GetFriendlyName: string;
begin
   Result := 'Dutch PACC Contest';
end;

function TContestPACC.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestPACC.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndQSONumberOrDomesticQTHExchange;
end;

(* THE RST, A NUMBER AND A QTH AT EVERY STATION -- M11 S9a.
   DescribeSession chooses between RSTAndQSONumberOrDomesticQTH (a Dutch
   entrant) and RSTDomesticQTH (anyone else), and both carry this one field
   set, so no station test is needed here. *)
function TContestPACC.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestPACC.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   if IsDutchEntrant then
      begin
      Result := aParsers.ParseRSTAndQSONumberOrDomesticQTH(aText, aExch);
      end
   else
      begin
      Result := aParsers.ParseRSTDomesticQTH(aText, aExch);
      end;
end;

procedure TContestPACC.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   (* At EVERY station: both of the formats the station chooses between
      (above) took the same arm of the old `case`. *)
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestPACC.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestPACC.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand];
end;

function TContestPACC.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestPACC.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   SendOnlyAStateStatedForThisContest(aStation, aSession);
   if aStation.MyCountry = 'PA' then
      begin
      aSession.Exchange := RSTAndQSONumberOrDomesticQTHExchange;
      aSession.AddDomesticCountry('PA');
      aSession.DomesticFile := 'PACCPA';
      aSession.LiteralDomesticQTH := True;
      end
   else
      begin
      aSession.Exchange := RSTDomesticQTHExchange;
      aSession.DomesticFile := 'PACC';
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on ticking the box stood for ARI_DX, CANADA_DAY,
   CANADA_WINTER, HELVETIA, KINGOFSPAINCW, KINGOFSPAINSSB, UBACW, UBASSB.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestPACC.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_NETHERLANDS);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURPROVINCEID, ncfMyState);
end;

(* THE "I AM IN THE NETHERLANDS" BOX IS PA -- issue 167. Stated here, not
   read from DescribeSession, which adds PA only for a station already
   Dutch. *)
function TContestPACC.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   aHome.Countries := 'PA';
   aHome.Continent := UnknownContinent;
   aHome.HomeIsInside := True;
   Result := True;
end;

(* THE CALL AREA DIGIT OF A CALL'S PREFIX, '0' FOR A CALL WITH NO DIGIT --
   LOGDUPE.GetNumber, moved here verbatim at M11 S4 (2026-10-14) with its only
   caller, GetDXQTH's PACC arm. It is NOT uCallSignRoutines.GetNumber (which
   answers #0 and reads the call, not its prefix), so it was not merged with
   that one. Quirk kept: a prefix whose last character is not a digit leaves
   NumberString empty, and NumberString[1] is then whatever byte the local
   held -- as in LOGDUPE. *)
function PACCCallAreaDigit(Call: CallString): AnsiChar;
var
   TempString, NumberString: CallString;
begin
   PACCCallAreaDigit := '0';

   if (Call = '') or not StringHasNumber(Call) then
      begin
      Exit;
      end;

   TempString := GetPrefix(Call);

   NumberString := '';

   while (TempString <> '') and
         (Copy(TempString, length(TempString), 1) >= '0') and
         (Copy(TempString, length(TempString), 1) <= '9') do
      begin
      NumberString := Copy(TempString, length(TempString), 1) + NumberString;
      Delete(TempString, length(TempString), 1);
      end;

   PACCCallAreaDigit := NumberString[1];
end;

(* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- M11 S4 part 2,
   2026-10-14. Yes for a Dutch entrant; none for anyone else. This is the
   station test the session's DX kind was chosen by (the trait, then
   DescribeSession) until that kind was deleted; DXMultiplierKey asks it, so
   the two cannot disagree. Since Q22 (2026-10-16) the test itself is
   IsDutchEntrant, which the exchange answers ask too. *)
function TContestPACC.HasDXMultiplier: boolean;
begin
   Result := IsDutchEntrant;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   For a Dutch entrant only (PACCCountriesAndPrefixes, which DescribeSession
   states for PA) -- the arm as it stood: Asiatic Russia split UA9/UA0 by
   whether the call holds a 9; nine countries keyed with their call area's
   digit; every other country by itself. Always assigned for a Dutch entrant;
   nothing for anyone else, whose session ran the trait's NoDXMults. *)
function TContestPACC.DXMultiplierKey(const aQso: ContestExchange;
                                      out aKey: DXMultiplierString): boolean;
begin
   aKey := '';
   Result := False;
   if not HasDXMultiplier then
      begin
      Exit;
      end;

   Result := True;
   if aQso.QTH.CountryID = 'UA9' then
      begin
      if StringHas(aQso.Callsign, '9') then
         begin
         aKey := 'UA9';
         end
      else
         begin
         aKey := 'UA0';
         end;
      Exit;
      end;

   if (aQso.QTH.CountryID = 'CE') or
      (aQso.QTH.CountryID = 'JA') or (aQso.QTH.CountryID = 'LU') or
      (aQso.QTH.CountryID = 'PY') or (aQso.QTH.CountryID = 'VE') or
      (aQso.QTH.CountryID = 'K') or (aQso.QTH.CountryID = 'VK') or
      (aQso.QTH.CountryID = 'ZS') or (aQso.QTH.CountryID = 'ZL') then
      begin
      aKey := aQso.QTH.CountryID + AnsiChar(PACCCallAreaDigit(aQso.Callsign));
      Exit;
      end;

   aKey := aQso.QTH.CountryID;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestPACC.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* ONE ENTRY MAY CARRY SEVERAL QTHs FOR A NON-DUTCH ENTRANT
   (RSTDomesticQTH); a Dutch entrant receives a serial or a province -- M11
   S7, 2026-10-14. It was the session's shape, and this is the station test
   DescribeSession chooses the shape by; see
   TContestBase.LogsSeveralQTHsFromOneEntry. *)
function TContestPACC.LogsSeveralQTHsFromOneEntry: boolean;
begin
   Result := not IsDutchEntrant;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. A Dutch entrant also counts countries -- the
   predicate HasDXMultiplier returns. *)
function TContestPACC.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
   if IsDutchEntrant then
      begin
      Result := Result + [logColDXMult];
      end;
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestPACC.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. Blank: CW and SSB, and no sponsor rule
   on file says whether the entrant chooses a mode category. *)
function TContestPACC.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(PACC, TContestPACC);

end.
