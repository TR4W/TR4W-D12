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

(* THE JOCK WHITE MEMORIAL FIELD DAY (NZART) -- enum NZFIELDDAY.

  NY4I renamed the event on 2026-09-29 (bf395987): it is the Jock White
  Memorial Field Day, https://www.nzart.org.nz/activities/contests/jwfd, ADIF
  and Cabrillo id JW-FD. The enum keeps its old name because the ordinal is
  persisted.

  NOT A RELATIVE OF EITHER ARRL FIELD DAY OR WINTER FIELD DAY. A different
  sponsor and a different rule; nothing is shared with those classes.

  TRANSCRIBED FROM THE CURRENT CODE, AS NY4I ASKED ("I will check the rules
  when you implement per the current code"). Anything the sponsor's page
  contradicts is his to rule on, and is listed with M3 in
  docs/CONTEST_OWNERSHIP_DESIGN.md -- not changed here.

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: BranchZones;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: NZFieldDayExchange;
   XM: NoDXMults;  QP: NZFieldDayQSOPointMethod;
   ADIFName: 'JW-FD';  CABName: 'JW-FD';
   FriendlyName: 'Jock White Memorial Field Day'

  WA7BNM 0 is deliberate: the calendar does not list the event, and 0
  disables the calendar menu item rather than opening a wrong page.

  FORMER ADIF ID 'NZ FIELD DAY'. Until bf395987 the row's ADIFName was blank,
  so export wrote the enum's spelling. ADDING_A_CONTEST.md recorded that this
  old spelling could not resolve on import only because the contest had no
  class to carry it; it has one now, so it carries it (NY4I, 2026-09-29: "Yes
  support old spellings"). Export never writes it.

  SCORING IS NZFieldDayQSOPointMethod, an arm of the legacy LOGSTUFF scoring
  case (deleted at M10 S3; see git history or the D7 tree),
  transcribed exactly:

      if RXCty = 'ZL' then             (RXCty is RXData.QTH.CountryID)
         if Mode = CW then 5 else 3    (phone, FM and digital all score 3)
      else
         10;
      if RXData.Zone = StrToIntDef(MY ZONE, 0) then
         begin
         RXData.ZoneMult := False;
         end;

  THE SECOND HALF WRITES A FIELD OTHER THAN THE POINTS, and it is the
  contest's rule, so it is here too: a contact with a station in our own
  branch earns no branch (zone) multiplier. MY ZONE arrives as
  Station.MyZone, which is 0 when it is unset or not a number -- exactly
  what StrToIntDef(..., 0) gave the arm.

  LOGDUPE.SetMultFlags named this contest for the same branch rule, and also
  skipped zone 00. That is CountsAsMultiplier's since M8 (2026-10-02),
  transcribed exactly, and SetMultFlags names no contest. THE TWO RULES ARE
  NOT THE SAME RULE, and both are kept as they were: scoring clears ZoneMult
  for our own branch only; the sheet refuses our own branch AND branch 00.
  Whether the sponsor counts one's own branch at all is design Q18.
  The branch exchange is NZFieldDayExchange (M5); export is the base's
  default (M4). LOGCFG's CQ exchange is CQExchangeDefault since M7a;
  uNewContest still names it (M9). *)
unit uContestJockWhiteFieldDay;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestJockWhiteFieldDay = class(TContestBase)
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
      function GetFormerADIFContestIds: TContestIdList; override;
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
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;

      (* OUR OWN BRANCH AND BRANCH 00 EARN NO BRANCH (ZONE) MULTIPLIER --
         see the header. MY ZONE is Station.MyZone, 0 when unset or not a
         number: what the legacy StrToIntDef(MY ZONE, 0) gave. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount (M11 S5).
         Its zones are not CQ or ITU zones, so ZoneMultiplierZones is the
         base's. *)
      function ZoneMultiplierCount: integer; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uTR4WStrings;

function TContestJockWhiteFieldDay.CountsAsMultiplier(const aQso: ContestExchange;
                                                      aKind: RemainingMultiplierType): boolean;
begin
   Result := not ((aKind = rmZone) and
                  ((aQso.Zone = Station.MyZone) or (aQso.Zone = 0)));
end;

procedure TContestJockWhiteFieldDay.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if aQso.QTH.CountryID = 'ZL' then
      begin
      if aQso.Mode = CW then
         begin
         aQso.QSOPoints := 5;
         end
      else
         begin
         aQso.QSOPoints := 3;
         end;
      end
   else
      begin
      aQso.QSOPoints := 10;
      end;

   if aQso.Zone = Station.MyZone then
      begin
      aQso.ZoneMult := False;
      end;
end;

function TContestJockWhiteFieldDay.GetDisplayName: string;
begin
   Result := 'Jock White Memorial Field Day';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row NZ FIELD DAY: status candidate; rules
   https://nzart.org.nz/activities/contests/jwfd/; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestJockWhiteFieldDay.GetSchedule: string;
begin
   Result := '4th Saturday of February at 02:00 UTC for 9h; ' +
             '4th Saturday of February at 17:00 UTC for 9h';
end;

function TContestJockWhiteFieldDay.GetCabrilloName: string;
begin
   Result := 'JW-FD';
end;

function TContestJockWhiteFieldDay.GetADIFContestId: string;
begin
   Result := 'JW-FD';
end;

function TContestJockWhiteFieldDay.GetFormerADIFContestIds: TContestIdList;
begin
   (* The enum's spelling, which export wrote while the row's ADIFName was
      blank -- see the unit header. *)
   Result := ContestIdList(['NZ FIELD DAY']);
end;

function TContestJockWhiteFieldDay.GetWA7BNMId: integer;
begin
   Result := 0;
end;

function TContestJockWhiteFieldDay.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestJockWhiteFieldDay.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestJockWhiteFieldDay.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestJockWhiteFieldDay.GetFriendlyName: string;
begin
   Result := 'Jock White Memorial Field Day';
end;

function TContestJockWhiteFieldDay.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestJockWhiteFieldDay.GetExchangeKind: ExchangeType;
begin
   Result := NZFieldDayExchange;
end;

function TContestJockWhiteFieldDay.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumberZone;
end;

function TContestJockWhiteFieldDay.ParseReceivedExchangeFormat(const aText: string;
                                                               aParsers: TExchangeParsers;
                                                               var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseNZFieldDay(aText, aExch);
end;

function TContestJockWhiteFieldDay.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange): string;
begin
   Result := ADIFSentNotImplemented(aMy, aQso);
end;

procedure TContestJockWhiteFieldDay.DescribeSentExchange(aSent: TSentExchange);
begin
   (* MY ZONE holds the NZART branch number (issue 287). *)
   aSent.RST;
   aSent.Serial;
   aSent.Zone;
end;

function TContestJockWhiteFieldDay.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                           const aQso: ContestExchange;
                                                           const aCtx: TCabrilloQSOContext): string;
begin
   (* RS(T), serial, branch -- rule 8 (issue 368; NY4I: the sponsor accepts
      Cabrillo). The sponsor publishes no QSO-line layout, so the order is
      the rule's own sentence. *)
   Result := CabrilloSentRSTQSONumberZone(aMy, aQso, aCtx);
end;

function TContestJockWhiteFieldDay.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                               const aQso: ContestExchange;
                                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumberZone(aMy, aQso, aCtx);
end;

function TContestJockWhiteFieldDay.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfMultByMode];
end;

function TContestJockWhiteFieldDay.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestJockWhiteFieldDay.CQExchangeDefault(const aStation: TStationContext): string;
begin
   Result := ' 5NN # ' + aStation.MyZoneText;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.

   THE ROW SAYS WHAT IT EDITS: MY ZONE (issue 287; NY4I's ruling on issue
   320, 2026-11-14). The NZART branch number (rule 8: "plus an NZART Branch
   number") is still KEPT in MY ZONE -- the zone multiplier, the own-branch
   rule and the CQ exchange read it -- and "every label that shows it says
   Zone": a "MY BRANCH NUMBER" caption over the zone value (2026-11-12 to
   2026-11-15) was the wrong half to rename. The prompt beside it still asks
   for the branch number. Issue 320 gives the branch a setting of its own,
   MY BRANCH NUMBER; this row then queues that command and its own name is
   the right caption, so no label is stated here either way. *)
procedure TContestJockWhiteFieldDay.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskFieldWithComment(TC_ENTERYOURBRANCHNUMBER, ncfMyZone);
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the NZART branches, 1 to 99.
   What the trait's BranchZones gave LOGDUPE's zone count through the
   session kind until S5. *)
function TContestJockWhiteFieldDay.ZoneMultiplierCount: integer;
begin
   Result := 99;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestJockWhiteFieldDay.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestJockWhiteFieldDay.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive,
                                         logColZoneMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestJockWhiteFieldDay.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: The sponsor has CW-only and phone-only categories among others
   (docs/ContestRules/JockWhiteFieldDay/JWFD-Rules.txt); the entrant picks. *)
function TContestJockWhiteFieldDay.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(NZFIELDDAY, TContestJockWhiteFieldDay);

end.
