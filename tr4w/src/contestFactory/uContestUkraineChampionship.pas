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

(* THE UKRAINE CHAMPIONSHIP.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'ukraine';  WA7BNM: 0;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: QSONumberDomesticQTHExchange;
   XM: NoDXMults;  QP: ChampionshipUkrMethod;  ADIFName: '';
   CABName: '';  FriendlyName: ''

  Blank ADIFName, CABName and FriendlyName are the enum's spelling,
  'UKRAINE CHAMPIONSHIP'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = UKRAINECHAMPIONSHIP` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  SCORING IS ChampionshipUkrMethod, transcribed exactly: a QSO with a station
  outside Ukraine (CTY country UR) scores nothing, every other QSO scores 2 --

      if RXCty <> 'UR' then Exit;
      RXData.QSOPoints := 2;

  THE QTH COMES FIRST ON ITS CABRILLO LINE. This contest runs
  QSONumberDomesticQTHExchange, whose shared layout writes the serial first
  and the QTH second; the legacy arm tested `(Contest = UKRAINECHAMPIONSHIP)
  or (Contest = CUPURAL)` and swapped them, with a zero-padded serial. That
  swap is this class's own Cabrillo pair now, stated through the two
  swapped-order helpers in uCabrilloExchange (M11 S9c). Its ADIF STX_STRING
  was never swapped. The Ukraine Championship and the Ural Cup call the same
  pair: two sponsors. *)
unit uContestUkraineChampionship;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestUkraineChampionship = class(TContestBase)
   public
      (* LOG COLUMNS AND CATEGORY-MODE -- see TContestBase. *)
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

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* THE FINAL SCORE -- see the implementation. *)
      function CombineWithMultipliers(const aTotals: TScoreTotals): longint; override;
   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
   public
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   protected
      (* THE HOUR-BY-HOUR REPORT -- see TContestBase.ReportsRunningScore (M9a). *)
      function GetReportsRunningScore: boolean; override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
      function PerQSOExchangeLeadsWithSerial: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   SysUtils, uContestRegistry,
   uTR4WStrings;

procedure TContestUkraineChampionship.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if aQso.QTH.CountryID <> 'UR' then
      begin
      Exit;
      end;
   aQso.QSOPoints := 2;
end;

(* THE POINTS PLUS TEN FOR EACH MULTIPLIER -- added, not multiplied.
   LogEdit.TotalScore's `Contest in [UKRAINECHAMPIONSHIP]` arm, moved at M6. *)
function TContestUkraineChampionship.CombineWithMultipliers(const aTotals: TScoreTotals): longint;
begin
   Result := ContestPoints(aTotals) + 10 * SummedMultipliers(aTotals);
end;

function TContestUkraineChampionship.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                             const aQso: ContestExchange;
                                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentStateQSONumber(aMy, aQso, aCtx);
end;

function TContestUkraineChampionship.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                                 const aQso: ContestExchange;
                                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedQTHQSONumber(aMy, aQso, aCtx);
end;

function TContestUkraineChampionship.GetDisplayName: string;
begin
   Result := 'UKRAINE CHAMPIONSHIP';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-17).
   CSV row UKRAINE CHAMPIONSHIP: status unscheduled. UNSCHEDULED: no dated events (inactive or not a contest); NY4I intake 2026-11-17. *)
function TContestUkraineChampionship.GetSchedule: string;
begin
   Result := 'unscheduled';
end;

function TContestUkraineChampionship.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'UKRAINE CHAMPIONSHIP';
end;

function TContestUkraineChampionship.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'UKRAINE CHAMPIONSHIP';
end;

function TContestUkraineChampionship.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestUkraineChampionship.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestUkraineChampionship.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestUkraineChampionship.GetDomesticFileName: string;
begin
   Result := 'ukraine';
end;

function TContestUkraineChampionship.GetFriendlyName: string;
begin
   (* The row's FriendlyName is blank; it resolves to the enum's
      spelling. *)
   Result := 'UKRAINE CHAMPIONSHIP';
end;

function TContestUkraineChampionship.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestUkraineChampionship.GetExchangeKind: ExchangeType;
begin
   Result := QSONumberDomesticQTHExchange;
end;

function TContestUkraineChampionship.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsQSONumberQTH;
end;

function TContestUkraineChampionship.ParseReceivedExchangeFormat(const aText: string;
                                                                 aParsers: TExchangeParsers;
                                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseQSONumberDomesticQTH(aText, aExch);
end;

function TContestUkraineChampionship.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestUkraineChampionship.PerQSOExchangeLeadsWithSerial: boolean;
begin
   Result := True;
end;

function TContestUkraineChampionship.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                         const aQso: ContestExchange): string;
begin
   Result := ADIFSentStateThenQSONumber(aMy, aQso);
end;

procedure TContestUkraineChampionship.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.State;
   aSent.Serial;
end;

function TContestUkraineChampionship.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestUkraineChampionship.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestUkraineChampionship.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' ' + aStation.MyState + '#';
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestUkraineChampionship.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOUROBLASTID, ncfMyState);
end;

(* THE HOUR-BY-HOUR REPORT CARRIES NO RUNNING SCORE -- PostUnit.PrintHourTotals
   named this contest among the seven whose score is not points times
   multipliers hour by hour (M9a, 2026-10-02). Each of the seven holds its own copy (design 1.4). *)
function TContestUkraineChampionship.GetReportsRunningScore: boolean;
begin
   Result := False;
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestUkraineChampionship.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received serial and QTH. *)
function TContestUkraineChampionship.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestUkraineChampionship.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestUkraineChampionship.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(UKRAINECHAMPIONSHIP, TContestUkraineChampionship);

end.
