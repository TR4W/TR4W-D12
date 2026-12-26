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

(* THE CQ WW WPX RTTY CONTEST.

  The ContestsArray row this class states, verbatim:

   Email: 'rtty@cqwpx.com';  DF: '';  WA7BNM: 245;  QRZRUID: 6;
   Pxm: Prefix;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTQSONumberExchange;
   XM: NoDXMults;  QP: CQWPXRTTYQSOPointMethod;
   ADIFName: '';  CABName: '';
   FriendlyName: 'CQ WW RTTY WPX Contest'

  Blank CABName and ADIFName resolve to the enum's spelling, 'CQ-WPX-RTTY'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one, and a registered class is the contest's scorer, set-up,
  export, import, parse and final score from the moment it exists -- so the
  whole contest is transcribed here, exactly: the row above as literals
  (Test_MovedRowValuesStillMatchTheArray), and every legacy arm that named it.
  The contest matrix is the proof: every line of its record but
  `contest.class` is unchanged.

  NOT A MEMBER OF THE CQ WPX FAMILY (M7b, DECIDED on evidence).
  TContestCQWPXBase holds the CW and SSB runnings under ONE rule -- its
  CQWPXQSOPointMethod band table and its own Cabrillo and ADIF columns.
  This contest scores by another arm (CQWPXRTTYQSOPointMethod: no band
  table, the 80/40 m doubling) and has always exported through the shared
  RST-and-serial arm; under the base it would inherit both and change. Same
  sponsor, different rule, so it is its own class on TContestBase.

  SCORING: our own country 1, our own continent 2, elsewhere 3; doubled on
  80 m and 40 m.

  SET-UP: 80 m (FoundContest's arm named it beside WRTC, which keeps it). *)
unit uContestCQWPXRTTY;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestCQWPXRTTY = class(TContestBase)
   protected
      (* PROTECTED, MATCHING THE BASE -- callers use the properties,
         descendants override the getters. Every getter below states
         the ContestsArray row quoted above. *)
   public
      function DefaultCategoryMode: tCategoryMode; override;
   protected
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
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* THE DIGITAL (RTTY) MESSAGES -- issue 464. *)
      procedure DescribeDigitalMessages(const aStation: TStationContext;
                                        aSession: TSessionDefaults); override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   public
      (* AN RTTY CONTEST SENDS 599 -- see
         TContestBase.DefaultSignalReport. *)
      function DefaultSignalReport: string; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uDigitalContestMessages;

(* CQ WPX RTTY: the report once, the serial twice ('#' is typed by the
  program). *)
procedure TContestCQWPXRTTY.DescribeDigitalMessages(const aStation: TStationContext;
                                                    aSession: TSessionDefaults);
begin
   StateDigitalMessages(aSession, 'WPX', '599', ['#'], ['NR']);
end;

procedure TContestCQWPXRTTY.CalculateQSOPoints(var aQso: ContestExchange);
var
   rxCty: CallString;
begin
   rxCty := aQso.QTH.CountryID;

   if aQso.QTH.Continent = Station.MyContinent then
      begin
      if rxCty = Station.MyCountry then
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
      aQso.QSOPoints := 3;
      end;

   if (aQso.Band = Band80) or
      (aQso.Band = Band40) then
      begin
      aQso.QSOPoints := aQso.QSOPoints + aQso.QSOPoints;
      end;
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. RTTY, the mode the contest is named for.
   Every contest states its own mode (NY4I, 2026-12-15): the base has no
   answer. *)
function TContestCQWPXRTTY.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmRTTY;
end;

function TContestCQWPXRTTY.GetDisplayName: string;
begin
   Result := 'CQ WW RTTY WPX Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CQ-WPX-RTTY: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestCQWPXRTTY.GetSchedule: string;
begin
   Result := '2nd full weekend of February at 00:00 UTC for 48h';
end;

function TContestCQWPXRTTY.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'CQ-WPX-RTTY';
end;

function TContestCQWPXRTTY.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'CQ-WPX-RTTY';
end;

function TContestCQWPXRTTY.GetWA7BNMId: integer;
begin
   Result := 245;
end;

function TContestCQWPXRTTY.GetQRZRUId: integer;
begin
   Result := 6;
end;

function TContestCQWPXRTTY.GetSubmissionEmail: string;
begin
   Result := 'rtty@cqwpx.com';
end;

function TContestCQWPXRTTY.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestCQWPXRTTY.GetFriendlyName: string;
begin
   Result := 'CQ WW RTTY WPX Contest';
end;

function TContestCQWPXRTTY.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestCQWPXRTTY.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestCQWPXRTTY.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestCQWPXRTTY.ParseReceivedExchangeFormat(const aText: string;
                                                       aParsers: TExchangeParsers;
                                                       var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

function TContestCQWPXRTTY.DefaultSignalReport: string;
begin
   Result := RTTY_DEFAULT_REPORT;
end;

procedure TContestCQWPXRTTY.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTQSONumber;
end;

function TContestCQWPXRTTY.GetADIFSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumber(aMy, aQso);
end;

procedure TContestCQWPXRTTY.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
end;

function TContestCQWPXRTTY.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestCQWPXRTTY.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestCQWPXRTTY.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfCQZoneMode];
end;

function TContestCQWPXRTTY.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestCQWPXRTTY.DescribeSession(const aStation: TStationContext;
                                            aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`Prefix`) until the kind was deleted. *)
function TContestCQWPXRTTY.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   The CTY prefix of every QSO -- SetPrefix's `Prefix` arm. *)
function TContestCQWPXRTTY.PrefixMultiplierKey(const aQso: ContestExchange;
                                               out aKey: PrefixMultiplierString): boolean;
begin
   aKey := aQso.QTH.Prefix;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the serial and the prefix. *)
function TContestCQWPXRTTY.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQWPXRTTY.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

initialization
   RegisterContest(CQWPXRTTY, TContestCQWPXRTTY);

end.
