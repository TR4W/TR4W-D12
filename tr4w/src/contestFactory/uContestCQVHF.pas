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

(* THE CQ WORLDWIDE VHF CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 73;  QRZRUID: 363;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: GridSquares;  P: 0;  AE: RSTandorGridExchange;
   XM: NoDXMults;  QP: CQVHFQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'CQ Worldwide VHF SSB/CW Contest'

  THE CABRILLO CONTEST: NAME IS WA7BNM'S CQ-VHF-SSBCW SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  Blank CABName and ADIFName resolve to the enum's spelling, 'CQ-VHF'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: CQVHFQSOPointMethod -- 2 on 2 m, 1 on 6 m. Any other band keeps
  the 0 ScoreQSO starts from: the arm's `case` had no else.

  SET-UP: 2 m, and the HF bands off. *)
unit uContestCQVHF;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCQVHF = class(TContestBase)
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
      function GetReceivesGridSquareExchange: boolean; override;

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
   public
      (* THE DOMESTIC QTH -- see TContestBase.DomesticMultiplierFromQTH
         (M11 S6). *)
      function DomesticMultiplierFromQTH(const aText: Str20;
                                         var aMultiplier: Str10;
                                         var aQTH: Str10;
                                         var aFound: boolean): TDomesticQTHAnswer; override;
      (* THE NEED-MULTIPLIER HINT -- see
         TContestBase.DomesticMultiplierHint (M11 S6). *)
      function DomesticMultiplierHint(const aText: Str14): string; override;
      (* THE GRID SQUARE -- see TContestBase.HasGridSquareMultiplier
         (M11 S6). *)
      function HasGridSquareMultiplier: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesGridSquare: boolean; override;
   public
      (* MAY AN EXCHANGE WORD BE A GRID? -- see
         TContestBase.ExchangeTextMayHoldGridSquare (M11 S9e part 1). *)
      function ExchangeTextMayHoldGridSquare: boolean; override;
   public
      (* WHAT THE RECEIVED EXCHANGE REQUIRES -- see
         TContestBase.ParseReceivedExchange and RequireReceivedGrid (Q115). *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* A GRID WORD IS NEVER A CALL -- see TContestBase.MayBeACallsign. *)
      function MayBeACallsign(const aWord: string): boolean; override;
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
   (* RDADistrictKey, DOKKey, GridSquareKey, GridFieldKey -- the shared
      domestic-QTH shapes (M11 S6). *)
   uDomesticKey,
   (* IsGoodLookingGrid -- a grid word is not a call (Q115). *)
   uGridShape,
   uContestRegistry,
   uTR4WStrings;

procedure TContestCQVHF.CalculateQSOPoints(var aQso: ContestExchange);
begin
   case aQso.Band of
      Band2:
         begin
         aQso.QSOPoints := 2;
         end;
      Band6:
         begin
         aQso.QSOPoints := 1;
         end;
      end;
end;

function TContestCQVHF.GetDisplayName: string;
begin
   Result := 'CQ Worldwide VHF SSB/CW Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CSV row CQ-VHF: status candidate. CANDIDATE: dates from NY4I's intake (2026-11-17), the recurrence rule inferred
   from them; not yet checked against the sponsor's rules. *)
function TContestCQVHF.GetSchedule: string;
begin
   Result := '1st full weekend of July at 14:00 UTC for 24h';
end;

function TContestCQVHF.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 73), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'CQ-VHF', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'CQ-VHF-SSBCW';
end;

function TContestCQVHF.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'CQ-VHF';
end;

function TContestCQVHF.GetWA7BNMId: integer;
begin
   Result := 73;
end;

function TContestCQVHF.GetQRZRUId: integer;
begin
   Result := 363;
end;

function TContestCQVHF.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestCQVHF.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestCQVHF.GetFriendlyName: string;
begin
   Result := 'CQ Worldwide VHF SSB/CW Contest';
end;

function TContestCQVHF.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestCQVHF.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndOrGridExchange;
end;

function TContestCQVHF.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQTH;
end;

function TContestCQVHF.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAndOrGrid(aText, aExch);
end;

function TContestCQVHF.ExchangeTextMayHoldGridSquare: boolean;
begin
   Result := True;
end;

(* THE GRID IS REQUIRED, THE SIGNAL REPORT NOT -- Q115 (NY4I, 2026-10-18:
   "The contest class should be stating what is required."). The sponsor's
   rule, cqww-vhf.com/rules.htm IV, CONTEST EXCHANGE: "Callsign and
   Maidenhead grid locator (4 characters, e.g., EM15). Signal reports are not
   required." So a signal report alone is refused; a grid alone is taken, the
   RST defaulting as it always has. A word that is neither is the format's
   refusal (LOGSTUFF's RST-and/or-grid parse). *)
function TContestCQVHF.ParseReceivedExchange(const aText: string;
                                             const aSession: TReceivedExchangeSession;
                                             var aExch: ContestExchange;
                                             out aErrorMessage: string): boolean;
begin
   Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
   Result := RequireReceivedGrid(Result, aExch, aErrorMessage);
end;

(* A WORD THAT IS A GRID SQUARE IS THE GRID -- Q115. Without this a
   six-character grid ('FN31PR') has a call's shape, the call window took it
   as the worked station's call, and '599 FN31PR' logged a QSO with the call
   FN31PR and no grid. *)
function TContestCQVHF.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not IsGoodLookingGrid(aWord);
end;

function TContestCQVHF.ExchangeCarriesGridSquare: boolean;
begin
   Result := True;
end;

function TContestCQVHF.GetADIFSentExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTGrid(aMy, aQso);
end;

procedure TContestCQVHF.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Grid;
end;

function TContestCQVHF.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTGrid(aMy, aQso, aCtx);
end;

function TContestCQVHF.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTH(aMy, aQso, aCtx);
end;

function TContestCQVHF.GetReceivesGridSquareExchange: boolean;
begin
   Result := True;
end;

function TContestCQVHF.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfVHFBandsEnabled];
end;

function TContestCQVHF.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestCQVHF.DescribeSession(const aStation: TStationContext;
                                        aSession: TSessionDefaults);
begin
   aSession.Band := Band2;
   aSession.HFEnabled := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARRLDIGI, ARRLVHFJAN, ARRLVHFJUN,
   ARRLVHFSEP, BATAVIA_FT8, CUPRFCW, CUPRFDIG, CUPRFSSB, MAKROTHEN, RTC,
   STEWPERRY, TESLA, WWDIGI.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestCQVHF.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURFOURDIGITGRIDSQUARE, ncfMyGrid);
end;


(* THE DOMESTIC QTH -- M11 S6 part 1, 2026-10-14, moved from LOGDOM.GetDomQTH's
   GridSquares arm (the trait): a four- or six-character grid square gives its key; the QTH is the text. Anything
   else is not found, and the domestic file is never consulted. *)
function TContestCQVHF.DomesticMultiplierFromQTH(const aText: Str20;
                                                 var aMultiplier: Str10;
                                                 var aQTH: Str10;
                                                 var aFound: boolean): TDomesticQTHAnswer;
var
   key: ShortString;
begin
   if GridSquareKey(aText, key) then
      begin
      aMultiplier := key;
      aQTH := aText;
      aFound := True;
      end;
   Result := dqaDecided;
end;

(* THE NEED-MULTIPLIER HINT -- M11 S6 part 1, moved from LOGSTUFF.
   DomStringParse's GridSquares arm: the key, or '' for a text that is not one. *)
function TContestCQVHF.DomesticMultiplierHint(const aText: Str14): string;
var
   key: ShortString;
begin
   if GridSquareKey(aText, key) then
      begin
      Result := string(key);
      end
   else
      begin
      Result := '';
      end;
end;

(* THE DOMESTIC MULTIPLIER IS THE GRID SQUARE, A ROVER WORKED AGAIN IN EVERY
   SQUARE -- M11 S6 part 1, moved from the four `= GridSquares` engine
   sites. See TContestBase.HasGridSquareMultiplier. *)
function TContestCQVHF.HasGridSquareMultiplier: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the received grid. *)
function TContestCQVHF.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQVHF.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: several modes, and no rules text in the tree says whether
   the sponsor has a mode category (an FM-only entry is recalled, not read). *)
function TContestCQVHF.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(CQVHF, TContestCQVHF);

end.
