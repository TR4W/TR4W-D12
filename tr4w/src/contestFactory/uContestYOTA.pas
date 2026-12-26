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

(* THE YOTA CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: 'YOTA';  WA7BNM: 696;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTAgeExchange;
   XM: NoDXMults;  QP: YOTAQSOPointMethod;
   ADIFName: 'YOTA';  CABName: 'YOTA-CONTEST';
   FriendlyName: 'YOTA Contest'

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: YOTAQSOPointMethod -- the received age is the domestic
  multiplier; an age over 25 (or none) scores 3 off our continent and 1 on
  it; 1-11 score 13, 12-16 12, 17-21 11, 22-25 10.

  SET-UP: 80 m. ALLJA left the arm it shared with this contest in M7a;
  this is that arm, alone. *)
unit uContestYOTA;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestYOTA = class(TContestBase)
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
      (* THE AGE IS THE MULTIPLIER though YOTA.dom does not map it -- see
         TContestBase.UnmappedHintIsTheMultiplier (issue 209). *)
      function UnmappedHintIsTheMultiplier: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   SysUtils,
   uTR4WStrings;

(* YOTAQSOPointMethod -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
procedure TContestYOTA.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.DomMultQTH := IntToStr(aQso.Age);
   if (aQso.Age > 25) or (aQso.Age = 0) then
      begin
      if aQso.QTH.Continent <> Station.MyContinent then
         begin
         aQso.QSOPoints := 3;
         end
      else
         begin
         aQso.QSOPoints := 1;
         end;
      Exit;
      end;
   case aQso.Age of
      1..11:
         begin
         aQso.QSOPoints := aQso.QSOPoints + 13;
         end;
      12..16:
         begin
         aQso.QSOPoints := aQso.QSOPoints + 12;
         end;
      17..21:
         begin
         aQso.QSOPoints := aQso.QSOPoints + 11;
         end;
      22..25:
         begin
         aQso.QSOPoints := aQso.QSOPoints + 10;
         end;
      end;
end;

function TContestYOTA.GetDisplayName: string;
begin
   Result := 'YOTA Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row YOTA: status candidate; rules
   https://yotacontest.mrasz.org/rules-2026/english; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestYOTA.GetSchedule: string;
begin
   Result := '2026-03-15 at 10:00 UTC for 12h; ' +
             '2027-03-14 at 10:00 UTC for 12h; ' +
             '3rd Sunday of July at 10:00 UTC for 12h; ' +
             '4th Monday of December at 10:00 UTC for 12h';
end;

function TContestYOTA.GetCabrilloName: string;
begin
   Result := 'YOTA-CONTEST';
end;

function TContestYOTA.GetADIFContestId: string;
begin
   Result := 'YOTA';
end;

function TContestYOTA.GetWA7BNMId: integer;
begin
   Result := 696;
end;

function TContestYOTA.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestYOTA.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestYOTA.GetDomesticFileName: string;
begin
   Result := 'YOTA';
end;

function TContestYOTA.GetFriendlyName: string;
begin
   Result := 'YOTA Contest';
end;

function TContestYOTA.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestYOTA.GetExchangeKind: ExchangeType;
begin
   Result := RSTAgeExchange;
end;

function TContestYOTA.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTAge;
end;

function TContestYOTA.ParseReceivedExchangeFormat(const aText: string;
                                                  aParsers: TExchangeParsers;
                                                  var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTAge(aText, aExch);
end;

function TContestYOTA.GetADIFSentExchange(const aMy: TMyStationExchange;
                                          const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTState(aMy, aQso);
end;

procedure TContestYOTA.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.State;
end;

function TContestYOTA.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange;
                                              const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTState(aMy, aQso, aCtx);
end;

function TContestYOTA.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTAge(aMy, aQso, aCtx);
end;

function TContestYOTA.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand,
              cfQSOByMode,
              cfMultByBand,
              cfCountsDomesticCountries];
end;

function TContestYOTA.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b batch 2, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestYOTA.DescribeSession(const aStation: TStationContext;
                                       aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ALLASIANCW, ALLASIANSSB,
   YOUTHCHAMPIONSHIPRF.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestYOTA.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURAGEINMYSTATEFIELD, ncfMyState);
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestYOTA.UsesDomesticFile: boolean;
begin
   Result := True;
end;

function TContestYOTA.UnmappedHintIsTheMultiplier: boolean;
begin
   (* CalculateQSOPoints writes the received age to DomMultQTH; the
      remembered age is that multiplier. *)
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns:
   the received age. *)
function TContestYOTA.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColAge];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestYOTA.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode.
   Blank: the contest runs more than one mode and no rule on file
   makes it a one-mode contest, so the entrant picks (NY4I,
   2026-12-15: "if not a dedicated mode, then blank is ok"). *)
function TContestYOTA.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(YOTA, TContestYOTA);

end.
