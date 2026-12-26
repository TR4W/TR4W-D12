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

(* THE NCCC SPRINT.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'naqp';  WA7BNM: 44;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NameQTHInitialExchange;  DM: DomesticFile;  P: 0;
   AE: QSONumberNameDomesticOrDXQTHExchange;  XM: NoDXMults;  QP: OnePointPerQSO;
   ADIFName: '';  CABName: '';  FriendlyName: 'NCCC Sprint'

  Blank CABName and ADIFName resolve to the enum's spelling, 'NCCC-SPRINT'.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7a) have moved since.

  SCORING IS OnePointPerQSO, stated through the FixedModePoints helper:

      OnePointPerQSO: RXData.QSOPoints := 1;

  ITS IMPORT: the STATE tag is the exchange. The received exchange is stored as
  the QTH, the domestic QTH and the exchange string all at once. *)
unit uContestNCCCSprint;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestNCCCSprint = class(TContestBase)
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
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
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
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   SysUtils, uContestRegistry, uContestFixedPoints,
   uAppStrings;      (* SNewContestEnterNameAndQTH *)

procedure TContestNCCCSprint.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

procedure TContestNCCCSprint.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                             const aSession: TADIFImportSession;
                                             var aExch: ContestExchange);
begin
   aExch.QTHString   := ShortString(aTemps.State);
   aExch.DomesticQTH := ShortString(aTemps.State);
   aExch.ExchString  := ShortString(aTemps.State);
end;

function TContestNCCCSprint.GetDisplayName: string;
begin
   Result := 'NCCC Sprint';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row NCCC-SPRINT: status candidate; rules
   https://www.ncccsprint.com/rules.html; rules year 2026. CANDIDATE: date
   from a calendar, not yet checked against the sponsor's rules. *)
function TContestNCCCSprint.GetSchedule: string;
begin
   Result := '2026-01-16 at 02:30 UTC for 30m; ' +
             '2026-01-23 at 02:30 UTC for 30m; ' +
             '2026-01-30 at 02:30 UTC for 30m; ' +
             '2026-02-06 at 02:30 UTC for 30m; ' +
             '2026-08-14 at 02:30 UTC for 30m; ' +
             '2026-08-21 at 02:30 UTC for 30m; ' +
             '2026-08-28 at 02:30 UTC for 30m; ' +
             '2026-09-04 at 02:30 UTC for 30m; ' +
             '2026-09-11 at 02:30 UTC for 30m';
end;

function TContestNCCCSprint.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves to. *)
   Result := 'NCCC-SPRINT';
end;

function TContestNCCCSprint.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and import matches it (M1). *)
   Result := 'NCCC-SPRINT';
end;

function TContestNCCCSprint.GetWA7BNMId: integer;
begin
   Result := 44;
end;

function TContestNCCCSprint.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestNCCCSprint.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestNCCCSprint.GetDomesticFileName: string;
begin
   Result := 'naqp';
end;

function TContestNCCCSprint.GetFriendlyName: string;
begin
   Result := 'NCCC Sprint';
end;

function TContestNCCCSprint.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NameQTHInitialExchange;
end;

function TContestNCCCSprint.GetExchangeKind: ExchangeType;
begin
   Result := QSONumberNameDomesticOrDXQTHExchange;
end;

function TContestNCCCSprint.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberNameQTH;
end;

function TContestNCCCSprint.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseQSONumberNameDomesticOrDXQTH(aText, aExch);
end;

function TContestNCCCSprint.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestNCCCSprint.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   Result := ADIFSentQSONumberNameState(aMy, aQso);
end;

procedure TContestNCCCSprint.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Serial;
   aSent.Name;
   aSent.StateOrDX;
end;

function TContestNCCCSprint.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentQSONumberNameStateDX(aMy, aQso, aCtx);
end;

function TContestNCCCSprint.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedQSONumberNameQTHDX(aMy, aQso, aCtx);
end;

function TContestNCCCSprint.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestNCCCSprint.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation.
   The arm named LQP, NCCCSPRINT; each of them holds its own
   copy (design 1.4), so a sponsor changing one changes one. *)
procedure TContestNCCCSprint.DescribeSession(const aStation: TStationContext;
                                             aSession: TSessionDefaults);
begin
   aSession.AutoDupeEnableCQ := True;
   aSession.AutoDupeEnableSAndP := True;
   aSession.AddDomesticCountry('KH6');
   aSession.AddDomesticCountries(DomesticCountriesKVE);
   aSession.ExchangeMemoryEnable := True;
   aSession.SprintQSYRule := True;
   aSession.AllowDupeQSOs := False;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestNCCCSprint.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' # ' + aStation.MyName + ' ' + aStation.MyState;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for CWOPS, LQP.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one.

   NO MEMBER NUMBER (issue 290, 2026-11-12): the prompt was the CWT's,
   ending 'or member number'. The NCCC Sprint exchange is "Serial Number,
   Name, QTH" (ncccsprint.com rules); the serial is the program's, so the
   operator is asked for a name and a QTH only. *)
procedure TContestNCCCSprint.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskField(ncfMyName);
   aPrompts.AskFieldWithComment(SNewContestEnterNameAndQTH, ncfMyState);
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestNCCCSprint.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. *)
function TContestNCCCSprint.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColName, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestNCCCSprint.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. CW: the sponsor's rules are "NS - CW
   Rules" (docs/ContestRules/NCCCSprint). *)
function TContestNCCCSprint.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(NCCCSPRINT, TContestNCCCSprint);

end.
