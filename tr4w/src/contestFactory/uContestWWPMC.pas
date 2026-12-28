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

(* THE WW PMC CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'pmc';  WA7BNM: 471;  QRZRUID: 229;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTZoneOrSocietyExchange;
   XM: NoDXMults;  QP: WWPMCQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'WW PMC Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'WW PMC'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: WWPMCQSOPointMethod -- 5; with no MY STATE (not a PMC member),
  25 for a station that sent a QTH; with one, 10 for a QTH other than
  ours.

  SET-UP: the sent state only (DescribeSession) -- no FoundContest or LogCfg arm named it. *)
unit uContestWWPMC;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestWWPMC = class(TContestBase)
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
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;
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
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesZone: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uContestRegistry,
   uTR4WStrings;

(* WWPMCQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
procedure TContestWWPMC.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 5;
   if Station.MyState = '' then
      begin
      if aQso.QTHString <> '' then
         begin
         aQso.QSOPoints := 25;
         end;
      end
   else
      begin
      if aQso.QTHString <> '' then
         begin
         if Station.MyState <> aQso.QTHString then
            begin
            aQso.QSOPoints := 10;
            end;
         end;
      end;
end;

function TContestWWPMC.GetDisplayName: string;
begin
   Result := 'WW PMC Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row WW PMC: status candidate; rules
   https://www.s59dcd.si/index.php/sl/ww-pmc/ww-pmc-contest-rules; rules
   year 2026/2027. CANDIDATE: date from a calendar, not yet checked against
   the sponsor's rules. *)
function TContestWWPMC.GetSchedule: string;
begin
   Result := '1st Saturday of January at 12:00 UTC for 24h';
end;

function TContestWWPMC.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'WW PMC';
end;

function TContestWWPMC.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'WW PMC';
end;

function TContestWWPMC.GetWA7BNMId: integer;
begin
   Result := 471;
end;

function TContestWWPMC.GetQRZRUId: integer;
begin
   Result := 229;
end;

function TContestWWPMC.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestWWPMC.GetDomesticFileName: string;
begin
   Result := 'pmc';
end;

function TContestWWPMC.GetFriendlyName: string;
begin
   Result := 'WW PMC Contest';
end;

function TContestWWPMC.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestWWPMC.GetExchangeKind: ExchangeType;
begin
   Result := RSTZoneOrSocietyExchange;
end;

function TContestWWPMC.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTZoneQTH;
end;

function TContestWWPMC.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTZoneOrSociety(aText, aExch);
end;

procedure TContestWWPMC.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrZone(SendsStateAfterZone);
end;

function TContestWWPMC.ExchangeCarriesZone: boolean;
begin
   Result := True;
end;

procedure TContestWWPMC.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.StateOrZone;
end;

function TContestWWPMC.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTStateOrZone(aMy, aQso, aCtx);
end;

function TContestWWPMC.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQTHOrZone(aMy, aQso, aCtx);
end;

procedure TContestWWPMC.DescribeSession(const aStation: TStationContext;
                                        aSession: TSessionDefaults);
begin
   (* The everyday MY STATE is never one of these (issue 577): only what New
      Contest was told is sent. *)
   SendOnlyAStateStatedForThisContest(aStation, aSession);
end;

function TContestWWPMC.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfQSOByMode,
              cfMultByBand,
              cfMultByMode,
              cfCQZoneMode];
end;

function TContestWWPMC.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts. *)
procedure TContestWWPMC.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn('PMC');
   aPrompts.AskFieldWithCommentWhenInside(TC_ENTERYOURCITYIDENTIFIER, ncfMyState);
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestWWPMC.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the zone multiplier and the received QTH. *)
function TContestWWPMC.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColZoneMult, logColQTH];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestWWPMC.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestWWPMC.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(WWPMC, TContestWWPMC);

end.
