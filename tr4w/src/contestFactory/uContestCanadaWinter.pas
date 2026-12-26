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

(* THE RAC WINTER CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'p13';  WA7BNM: 205;  QRZRUID: 101;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;  DM: DomesticFile;  P: 0;
   AE: RSTAndQSONumberOrDomesticQTHExchange;  XM: NoDXMults;  QP: RACQSOPointMethod;
   ADIFName: '';  CABName: '';  FriendlyName: 'RAC Winter Contest'

  THE CABRILLO CONTEST: NAME IS WA7BNM'S CANADA-WINTER SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  Blank CABName and ADIFName resolve to the enum's spelling, 'CANADA WINTER'.

  WHY IT HAS A CLASS NOW. M5b (2026-10-02) moved exchange parsing onto the
  contest, and this contest's parse rule was a test of ActiveQSOPointMethod
  inside a shared shape parser -- which an operator's QSO POINT METHOD line
  reached in any contest. A class to hold that rule needed the whole row and
  the scoring arm with it, because registering a class makes the class this
  contest's scorer too. Both are transcribed exactly;
  Test_MovedRowValuesStillMatchTheArray holds the row, and the contest matrix
  the scoring, export, import and parse -- every line of its record but
  `contest.class` is unchanged, which is the proof.

  A COPY OF THE RAC CANADA DAY CONTEST'S CLASS, AND DELIBERATELY SO (design 1.4).
  The two are RAC's two contests, on different dates and under rules RAC
  revises separately; today they score and parse alike. Do not merge them.

  SCORING, transcribed from RACQSOPointMethod: a Canadian station scores 10,
  20 if its call contains RAC (an RAC official station); anybody else 2.
  ITS PARSE: a VE0 station (maritime mobile) sends a serial, whatever its
  country makes it look like; everybody else is the shape's own rule. *)
unit uContestCanadaWinter;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCanadaWinter = class(TContestBase)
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
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* A VE0 STATION SENDS A SERIAL -- see the header. It stood in
         LOGSTUFF.ProcessRSTAndQSONumberOrDomesticQTHExchange as a test of
         ActiveQSOPointMethod = RACQSOPointMethod; stated here under that
         shape. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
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
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* SELF-SPOTTING, issue 188 -- see TContestBase.AllowsSelfSpotting. *)
      function AllowsSelfSpotting: boolean; override;
      function AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
                                    aOperator: tCategoryOperator): boolean; override;
      function SelfSpotMinimumMinutes: integer; override;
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

procedure TContestCanadaWinter.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if aQso.QTH.CountryID = 'VE' then
      begin
      if Pos('RAC', aQso.Callsign) > 0 then
         begin
         aQso.QSOPoints := 20;
         end
      else
         begin
         aQso.QSOPoints := 10;
         end;
      end
   else
      begin
      aQso.QSOPoints := 2;
      end;
end;

function TContestCanadaWinter.ParseReceivedExchange(const aText: string;
                                                const aSession: TReceivedExchangeSession;
                                                var aExch: ContestExchange;
                                                out aErrorMessage: string): boolean;
begin
   (* NO SHAPE TEST -- THIS CONTEST'S SESSION ALWAYS PARSES
      RSTAndQSONumberOrDomesticQTHExchange, its trait, and no DescribeSession
      states another, so the test that stood here was always true.
      Deleted at M11 S2 (plan F11). *)
   if Copy(aExch.Callsign, 1, 3) = 'VE0' then
      begin
      aErrorMessage := '';
      Result := aSession.Parsers.ParseRSTQSONumber(aText, aExch);
      Exit;
      end;

   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
end;

function TContestCanadaWinter.GetDisplayName: string;
begin
   Result := 'RAC Winter Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CANADA WINTER: status candidate; rules
   https://www.rac.ca/contesting-results/; rules year 2026/2027. CANDIDATE:
   date from a calendar, not yet checked against the sponsor's rules. *)
function TContestCanadaWinter.GetSchedule: string;
begin
   Result := '4th Sunday of December at 00:00 UTC for 24h';
end;

function TContestCanadaWinter.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 205), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'CANADA WINTER', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'CANADA-WINTER';
end;

function TContestCanadaWinter.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'CANADA WINTER';
end;

function TContestCanadaWinter.GetWA7BNMId: integer;
begin
   Result := 205;
end;

function TContestCanadaWinter.GetQRZRUId: integer;
begin
   Result := 101;
end;

function TContestCanadaWinter.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestCanadaWinter.GetDomesticFileName: string;
begin
   Result := 'p13';
end;

function TContestCanadaWinter.GetFriendlyName: string;
begin
   Result := 'RAC Winter Contest';
end;

function TContestCanadaWinter.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestCanadaWinter.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndQSONumberOrDomesticQTHExchange;
end;

function TContestCanadaWinter.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberQTH;
end;

function TContestCanadaWinter.ParseReceivedExchangeFormat(const aText: string;
                                                          aParsers: TExchangeParsers;
                                                          var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndQSONumberOrDomesticQTH(aText, aExch);
end;

procedure TContestCanadaWinter.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestCanadaWinter.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCanadaWinter.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTStateOrQSONumber(aMy, aQso);
end;

procedure TContestCanadaWinter.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrSerial;
end;

function TContestCanadaWinter.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrQSONumber(aMy, aQso, aCtx);
end;

function TContestCanadaWinter.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
end;

function TContestCanadaWinter.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfQSOByMode,
              cfMultByBand,
              cfMultByMode,
              cfVHFBandsEnabled];
end;

function TContestCanadaWinter.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named CANADA_DAY, CANADA_WINTER; each of them holds its own
   copy (design 1.4), so a sponsor changing one changes one. *)
procedure TContestCanadaWinter.DescribeSession(const aStation: TStationContext;
                                               aSession: TSessionDefaults);
begin
   if aStation.MyCountry <> 'VE' then
      begin
      aSession.SentState := '';
      end;
   aSession.AddDomesticCountry('VE');
   aSession.AddDomesticCountry('CY0');
   aSession.AddDomesticCountry('CY9');
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for CANADA_DAY.
   The same steps on ticking the box stood for ARI_DX, CANADA_DAY,
   HELVETIA, KINGOFSPAINCW, KINGOFSPAINSSB, PACC, UBACW, UBASSB.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestCanadaWinter.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_CANADA);
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURPROVINCEID, ncfMyState);
end;

(* THE BOX'S REGION IS THE DOMESTIC COUNTRIES DescribeSession states --
   issue 167. The New Contest dialog asks once when MY CALL and the box
   disagree. *)
function TContestCanadaWinter.DescribeNewContestHome(out aHome: TNewContestHome): boolean;
begin
   Result := HomeIsDomesticCountries(aHome);
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestCanadaWinter.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* RAC's 2026 rules (https://www.rac.ca/mivahih/2026/10/RAC_CanadaWinterContestRules_2026.pdf):
   "Self-spotting is permitted for assisted and multi-operator entries.
   Self-spotting and requesting other operators to spot your station by any
   means for unassisted entries is prohibited." It was prohibited for every
   category through 2024. *)
function TContestCanadaWinter.AllowsSelfSpotting: boolean;
begin
   Result := True;
end;

(* A category the log does not state is neither, so it is refused. *)
function TContestCanadaWinter.AllowsSelfSpottingIn(aAssisted: tCategoryAssisted;
   aOperator: tCategoryOperator): boolean;
begin
   Result := (aAssisted = caASSISTED) or (aOperator = coMULTIOP);
end;

(* TEN MINUTES IS NOT THE SPONSOR'S NUMBER: the rules state no interval. It is
   the community minimum NY4I gave for issue 188, as Sweepstakes states it
   (TContestARRLSSBase.SelfSpotMinimumMinutes). *)
function TContestCanadaWinter.SelfSpotMinimumMinutes: integer;
begin
   Result := 10;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial or province. *)
function TContestCanadaWinter.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCanadaWinter.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: CW, phone and mixed categories, the entrant's choice. *)
function TContestCanadaWinter.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(CANADA_WINTER, TContestCanadaWinter);

end.
