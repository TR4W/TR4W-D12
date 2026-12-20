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

(* COLORADO QSO PARTY.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'colorado_cty';  WA7BNM: 431;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 12;  AE: NameAndDomesticOrDXQTHExchange;
   XM: NoDXMults;  QP: TwoPointsPerQSO;  ADIFName: 'CO-QSO-PARTY';
   CABName: 'COQP';  CountyLineAllowed: True;
   FriendlyName: 'Colorado QSO Party'

  THE ROW'S Email AND DF WERE SWAPPED, AND ARE CORRECTED -- in the row and here
  together, 2026-10-01 (M2, inventory defect #5). Email held 'colorado_cty',
  a domestic file name, and DF was empty, where every other state party names
  its <state>_cty county file in DF. It came from D7: C:\TR4W VC.pas carries
  the same Email: 'colorado_cty' with DF: nil, so it was never a port
  regression.

  IT WAS INERT UNTIL M2 AND WOULD NOT HAVE STAYED SO. FCONTEST took a party's
  files from QSOParties[P] and never asked DF, so the empty name cost nothing
  -- but the in-state test read DF, and once M2 made that test work (defect
  #1) and set-up began asking the contest for its county file, an empty DF
  would have left Colorado the one party whose stations could never be in
  state. The sponsor's submission address is not known here, so Email is
  blank, as it is for most parties.

  NO COUNTY-LINE MAXIMUM IS ESTABLISHED FOR THIS PARTY, so it inherits
  TContestStateQSOPartyBase's CountyLineCountiesUnlimited -- which is exactly
  what TR4W does today, because nothing in the program has ever counted the
  queued counties.

  THAT IS "NOT LOOKED UP YET", NOT "UNLIMITED BY DECISION", and the difference
  matters: a number here would have to come from the sponsor's published rules,
  the way Florida's two and California's four did. It must NOT be derived from
  ContestsArray's CountyLineAllowed boolean, which carries no limit at all --
  reading it as a number is the defect that made a class of any kind start
  refusing a two-QTH exchange.
 *)
unit uContestColoradoQP;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase, uContestStateQSOPartyBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestColoradoQP = class(TContestStateQSOPartyBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- a class body with no visibility
         section defaults to public, which would make both X.HostState and
         X.GetHostState callable. Callers use the property; descendants
         override the getter. *)
      function GetDisplayName: string; override;
      function GetSchedule: string; override;

      (* THE STATE WHOSE COUNTIES THIS CONTEST'S EXCHANGE NAMES.

         Stated, not derived. The inherited getter would reach ContestsArray's
         P index and arrive at the same 'CO' -- but the base makes it abstract
         for state parties precisely so that answer is never an accident. *)
      function GetHostState: string; override;

      (* THE WHOLE ContestsArray ROW, STATED HERE.

         NY4I, 2026-09-29: "all the info in [the row] should go into the contest
         class." Every getter below returns what the array holds today, so this
         changes no behaviour -- it moves the ANSWER, so that reading this one
         file tells you what the contest is without cross-referencing a 185-row
         table by enum position.

         THE ROW IS NOT DELETED AND MUST NOT BE. It still answers for every
         contest that has no class, and for every accessor a class does not
         override. *)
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

      (* STATED AT M10 S5, transcribed from the rows the base read until
         then (ContestsArray, QSOParties, ContestsBooleanArray). The
         flags: see TContestBase.GetFlags. *)
      function GetInStateDomesticFileName: string; override;
      function GetFlags: TContestFlags; override;
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         THE NAME THEN THE COUNTY OR STATE -- this party remembers a worked station as
         the Name, a blank, the QTH. The site file QSOP_CO carries Call, Exch1,
         UserText (read 2026-11-20): the QTH, and NO name. A row with only the
         QTH prefills the QTH alone (CallHistoryExchangeText skips a field the
         row lacks, NY4I 2026-11-20); the operator adds the name -- before or
         after, the parser reads "CRL BOB" as county then name when the first
         word is a known QTH. 101 of 101 non-state rows are county keys of its own
         county file.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM. See TContestBase.CallHistorySiteName. *)
      function CallHistorySiteName: string; override;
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
   uContestFixedPoints,   (* FixedModePoints *)
   uContestRegistry;

function TContestColoradoQP.GetDisplayName: string;
begin
   Result := 'Colorado QSO Party';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row COLORADO QSO PARTY: status verified; rules
   https://coloradoqsoparty.org/getting-started/rules/; rules year 2026. *)
function TContestColoradoQP.GetSchedule: string;
begin
   Result := '2nd Saturday of September at 14:00 UTC for 14h';
end;

function TContestColoradoQP.GetHostState: string;
begin
   Result := 'CO';
end;

function TContestColoradoQP.GetCabrilloName: string;
begin
   Result := 'COQP';
end;

function TContestColoradoQP.GetADIFContestId: string;
begin
   Result := 'CO-QSO-PARTY';
end;

function TContestColoradoQP.GetWA7BNMId: integer;
begin
   Result := 431;
end;

function TContestColoradoQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestColoradoQP.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestColoradoQP.GetDomesticFileName: string;
begin
   Result := 'colorado_cty';
end;

function TContestColoradoQP.GetFriendlyName: string;
begin
   Result := 'Colorado QSO Party';
end;

function TContestColoradoQP.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestColoradoQP.GetExchangeKind: ExchangeType;
begin
   Result := NameAndDomesticOrDXQTHExchange;
end;

function TContestColoradoQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsNameQTH;
end;

function TContestColoradoQP.ParseReceivedExchangeFormat(const aText: string;
                                                        aParsers: TExchangeParsers;
                                                        var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseNameAndDomesticOrDXQTH(aText, aExch);
end;

procedure TContestColoradoQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteNameAndState;
end;

function TContestColoradoQP.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestColoradoQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                const aQso: ContestExchange): string;
begin
   Result := ADIFSentNameState(aMy, aQso);
end;

function TContestColoradoQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                    const aQso: ContestExchange;
                                                    const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentNameState(aMy, aQso, aCtx);
end;

function TContestColoradoQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                        const aQso: ContestExchange;
                                                        const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedNameQTH(aMy, aQso, aCtx);
end;

function TContestColoradoQP.GetInStateDomesticFileName: string;
begin
   Result := 'colorado';
end;

function TContestColoradoQP.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByMode];
end;

(* TwoPointsPerQSO -- `RXData.QSOPoints := 2`, a flat two whatever the mode.
   All three numbers are the same and are still written out: the day this
   contest gains a mode rule, the shape is already here. *)
procedure TContestColoradoQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 2, 2, 2);
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for MINNQSOPARTY.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestColoradoQP.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   (* The party head first -- the county or state, as for every party. *)
   inherited DescribeNewContestPrompts(aPrompts);
   aPrompts.AskField(ncfMyName);
end;

function TContestColoradoQP.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfName, chfExch1]);
end;

function TContestColoradoQP.CallHistorySiteName: string;
begin
   Result := 'QSOP_CO';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the name and the county, state or country. *)
function TContestColoradoQP.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColName, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestColoradoQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. Blank: no rules text in the tree names its mode categories. *)
function TContestColoradoQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(COLORADOQSOPARTY, TContestColoradoQP);

end.
