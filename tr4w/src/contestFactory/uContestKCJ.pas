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

(* THE KEYMANS CLUB OF JAPAN CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'japref';  WA7BNM: 89;  QRZRUID: 169;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTZONEORDOMESTICQTH;
   XM: NoDXMults;  QP: KCJQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'Keymans Club of Japan Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'KCJ'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: KCJQSOPointMethod -- a JA station: JA or JD1 1, else 2; anyone
  else: JA or JD1 2, else 1.

  SET-UP: a zone initial exchange (4.114.1), and initial exchange overwrite
  on. *)
unit uContestKCJ;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestKCJ = class(TContestBase)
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
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function ExchangeCarriesZone: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uTR4WStrings;

procedure TContestKCJ.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if Station.MyCountry = 'JA' then
      begin
      if (rxCty = 'JA') or
         (rxCty = 'JD1') then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         aQso.QSOPoints := 2;
         end;
      end
   else
      begin
      if (rxCty = 'JA') or
         (rxCty = 'JD1') then
         begin
         aQso.QSOPoints := 2;
         end
      else
         begin
         aQso.QSOPoints := 1;
         end;
      end;
end;

function TContestKCJ.GetDisplayName: string;
begin
   Result := 'Keymans Club of Japan Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row KCJ: status candidate; rules
   https://kcj-cw.com/contest/rule/2026_47_kcj_dx_t.pdf; rules year
   2026/2027. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestKCJ.GetSchedule: string;
begin
   Result := '2026-08-15 at 12:00 UTC for 24h; ' +
             '2027-08-14 at 12:00 UTC for 24h';
end;

function TContestKCJ.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'KCJ';
end;

function TContestKCJ.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'KCJ';
end;

function TContestKCJ.GetWA7BNMId: integer;
begin
   Result := 89;
end;

function TContestKCJ.GetQRZRUId: integer;
begin
   Result := 169;
end;

function TContestKCJ.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestKCJ.GetDomesticFileName: string;
begin
   Result := 'japref';
end;

function TContestKCJ.GetFriendlyName: string;
begin
   Result := 'Keymans Club of Japan Contest';
end;

function TContestKCJ.GetInitialExchangeKind: InitialExchangeType;
begin
   (* ONE STATEMENT -- M11 S2, 2026-10-14 (plan 1.3, F2). The session ran
      ZoneInitialExchange at every station: the trait said NoInitialExchange and
      DescribeSession stated it over it, unconditionally. The
      trait now says what runs, and the statement is gone. *)
   Result := ZoneInitialExchange;
end;

function TContestKCJ.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrDomesticQTH;
end;

function TContestKCJ.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestKCJ.ParseReceivedExchangeFormat(const aText: string;
                                                 aParsers: TExchangeParsers;
                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrDomesticQTH(aText, aExch);
end;

function TContestKCJ.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestKCJ.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

(* THE PREFECTURE IN THE STATE SLOT, when one is stated (log schema 14): the
   New Contest row asks for MY PREFECTURE since 2026-11-23, and the KCJ sends
   the prefecture code, else the CQ zone. A copy of the station half with the
   one input changed, then the shared helper -- the pattern for a contest
   that only changes an input. With none stated, MY STATE as before, so a
   station that typed its code there still sends it. *)
function WithPrefectureAsState(const aMy: TMyStationExchange): TMyStationExchange;
begin
   Result := aMy;
   if aMy.MyPrefecture <> '' then
      begin
      Result.MyState := aMy.MyPrefecture;
      end;
end;

function TContestKCJ.GetADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTZoneOrState(WithPrefectureAsState(aMy), aQso);
end;

procedure TContestKCJ.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if aSent.My.MyPrefecture <> '' then
      begin
      aSent.Prefecture(aSent.My.MyPrefecture);
      end
   else
      begin
      aSent.StateOrZone;
      end;
end;

function TContestKCJ.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(WithPrefectureAsState(aMy), aQso, aCtx);
end;

function TContestKCJ.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

function TContestKCJ.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfMultByBand,
              cfCQZoneMode,
              cfCountsDomesticCountries];
end;

function TContestKCJ.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestKCJ.DescribeSession(const aStation: TStationContext;
                                      aSession: TSessionDefaults);
begin
   aSession.InitialExchangeOverwrite := True;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestKCJ.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_PREF_OR_CQZONE, ncfMyPrefecture);
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestKCJ.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestKCJ.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult,
                                         logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestKCJ.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   CW: The Keymen's Club of Japan contest is CW, by the sponsor's name (no
   rules on file). *)
function TContestKCJ.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(KCJ, TContestKCJ);

end.
