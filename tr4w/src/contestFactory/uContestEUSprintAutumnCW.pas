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

(* THE EU AUTUMN SPRINT, CW.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 152;  QRZRUID: 216;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NameInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: QSONumberAndNameExchange;
   XM: NoDXMults;  QP: EuropeanSprintQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'EU Autumn Sprint, CW'

  Blank CABName and ADIFName resolve to the enum's spelling, 'EU-SPRINT-AUTUMN-CW'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  SCORING: EuropeanSprintQSOPointMethod -- a European station 1 for every
  contact; anyone else 1 for a European contact, else 0.

  SET-UP: 20 m. LogCfg's defaults: CQ exchange `DE \ #` and MY NAME, and
  the repeat S&P exchange `@` and the same -- the one arm that set a repeat
  S&P default, which is why RepeatSPExchangeDefault exists (M7b).

  A SIBLING, NOT A FAMILY MEMBER (M7b, DECIDED on evidence). The four EU Sprint runnings
  (spring and autumn, CW and SSB) share one arm today, but their rows already
  differ (only the spring CW running has no friendly name).
  Extending NY4I's NRAU-Baltic ruling to every two-mode pair is his open
  Q7, so this class is a COPY of its sibling and owns it (design 1.4).
  Never merge the two, and never extract a base for them. *)
unit uContestEUSprintAutumnCW;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestEUSprintAutumnCW = class(TContestBase)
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
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
      (* LogCfg's default repeat S&P exchange -- see
         TContestBase.RepeatSPExchangeDefault. *)
      function RepeatSPExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uTR4WStrings;

procedure TContestEUSprintAutumnCW.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if Station.MyContinent = Europe then
      begin
      aQso.QSOPoints := 1;
      end
   else if aQso.QTH.Continent = Europe then
      begin
      aQso.QSOPoints := 1;
      end
   else
      begin
      aQso.QSOPoints := 0;
      end;
end;

function TContestEUSprintAutumnCW.GetDisplayName: string;
begin
   Result := 'EU Autumn Sprint, CW';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CSV row EU-SPRINT-AUTUMN-CW: status unscheduled. UNSCHEDULED: no dated events (inactive or not a contest); NY4I intake 2026-11-17. *)
function TContestEUSprintAutumnCW.GetSchedule: string;
begin
   Result := 'unscheduled';
end;

function TContestEUSprintAutumnCW.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'EU-SPRINT-AUTUMN-CW';
end;

function TContestEUSprintAutumnCW.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'EU-SPRINT-AUTUMN-CW';
end;

function TContestEUSprintAutumnCW.GetWA7BNMId: integer;
begin
   Result := 152;
end;

function TContestEUSprintAutumnCW.GetQRZRUId: integer;
begin
   Result := 216;
end;

function TContestEUSprintAutumnCW.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestEUSprintAutumnCW.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestEUSprintAutumnCW.GetFriendlyName: string;
begin
   Result := 'EU Autumn Sprint, CW';
end;

function TContestEUSprintAutumnCW.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NameInitialExchange;
end;

function TContestEUSprintAutumnCW.GetExchangeKind: ExchangeType;
begin
   Result := QSONumberAndNameExchange;
end;

function TContestEUSprintAutumnCW.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberName;
end;

function TContestEUSprintAutumnCW.ParseReceivedExchangeFormat(const aText: string;
                                                              aParsers: TExchangeParsers;
                                                              var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseQSONumberAndName(aText, aExch);
end;

function TContestEUSprintAutumnCW.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange): string;
begin
   Result := ADIFSentQSONumberName(aMy, aQso);
end;

procedure TContestEUSprintAutumnCW.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
   aSent.Name;
end;

function TContestEUSprintAutumnCW.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                          const aQso: ContestExchange;
                                                          const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentQSONumberName(aMy, aQso, aCtx);
end;

function TContestEUSprintAutumnCW.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                              const aQso: ContestExchange;
                                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedQSONumberName(aMy, aQso, aCtx);
end;

function TContestEUSprintAutumnCW.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand];
end;

function TContestEUSprintAutumnCW.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestEUSprintAutumnCW.DescribeSession(const aStation: TStationContext;
                                                   aSession: TSessionDefaults);
begin
   aSession.Band := Band20;
end;

(* LogCfg.tSetupExchangeNumbers' arm for this contest, moved at M7b -- see
   TContestBase.CQExchangeDefault. *)
function TContestEUSprintAutumnCW.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' DE \ # ' + aStation.MyName;
end;

(* The same arm's repeat S&P exchange -- see
   TContestBase.RepeatSPExchangeDefault. *)
function TContestEUSprintAutumnCW.RepeatSPExchangeDefault(const aStation: TStationContext): string;
begin
   Result := '@' + CQExchangeDefault(aStation);
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for CWOPEN, EUSPRINT_AUTUMN_SSB,
   EUSPRINT_SPRING_CW, EUSPRINT_SPRING_SSB, MST.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestEUSprintAutumnCW.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURNAME, ncfMyName);
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestEUSprintAutumnCW.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive,
                                         logColName];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestEUSprintAutumnCW.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   CW: The CW running of the EU Sprint, by its name. *)
function TContestEUSprintAutumnCW.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(EUSPRINT_AUTUMN_CW, TContestEUSprintAutumnCW);

end.
