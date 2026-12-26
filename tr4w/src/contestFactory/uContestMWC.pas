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

(* THE MEMORIAL OK1WC (MWC).

  The ContestsArray row this class states, verbatim:

   Email: 'memorial-ok1wc.cz/index.php?page=logs';  DF: 'mwc';  WA7BNM: 0;  QRZRUID: 0;
   Pxm: NoPrefixMults;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: DomesticFile;  P: 0;  AE: RSTQSONumberExchange;
   XM: NoDXMults;  QP: MWCQP;
   ADIFName: '';  CABName: '';
   FriendlyName: ''

  Blank CABName, ADIFName and FriendlyName resolve to the enum's spelling, 'MWC'.

  WHY IT HAS A CLASS. Milestone M7b (2026-10-02) gives every classless
  contest one -- this is batch 2 -- and a registered class is the contest's
  scorer, set-up, export, import, parse and final score from the moment it
  exists, so the whole contest is transcribed here, exactly: the row above
  as literals (Test_MovedRowValuesStillMatchTheArray), and every legacy arm
  that named it, each arm deleted from the shared code it stood in. The
  contest matrix is the proof: every line of its record but `contest.class`
  is unchanged.

  SCORING: MWCQP -- 1, and the domestic multiplier is the call's last
  character, or the character before a '/' followed by a letter.

  SET-UP: 80 m, MWC as a domestic country.

  THE ARM CUT THE CALL TO TEN CHARACTERS AND WALKED IT TO ITS FULL LENGTH
  (a string[10] copy, indexed to Length(Callsign)), reading past the copy
  for a long portable call. Bounded at design Q47 (2026-10-22): see
  MWCMultiplierFromCall. *)
unit uContestMWC;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase;

type
   TContestMWC = class(TContestBase)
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
      (* THE MULTIPLIER THE CALL IMPLIES, for the need-multiplier hint
         (LOGEDIT.GetMultArray) -- issue 209, 2026-11-05. The same character
         CalculateQSOPoints scores, so the "Mult needs for" strip of a typed
         or retyped call shows whether its letter is needed. Until this, MWC
         answered the base's '' and the strip never showed the letter for any
         call (measured: fresh, after the QSO and on retype). The header
         names the call, as for every contest whose multiplier comes from
         the call (CQ WW, RDA, YO DX ...). *)
      function DomesticMultiplierFromCall(const aCall: string;
                                          const aLookups: TMultiplierHintLookups): string; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
   public
      (* THE DOMESTIC FILE -- see TContestBase.UsesDomesticFile (M11 S6). *)
      function UsesDomesticFile: boolean; override;
   end;

implementation

uses
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry;

(* MWCQP -- the legacy LOGSTUFF arm for this
   contest's point method, moved here as it stood (M7b batch 2). The arm
   was deleted at M10 S3; see git history or the D7 tree. *)
(* THE MULTIPLIER CHARACTER OF A WORKED CALL -- the character before the
  first '/' that a letter follows, else the call's last character.

  BOUNDED (design Q47, 2026-10-22). The arm copied the call into a
  string[10] and walked it to the call's FULL length, so a call of eleven
  or more characters (PA/W1ABCD/P is legal) was read past the copy, a call
  ending in '/' was read one byte past its end, and one starting with '/'
  read the length byte. This walks the call itself and reads only
  characters inside it, and the answer is never a '/':
    * a '/' counts only with a character before it (not a '/') and a
      letter after it;
    * the fallback is the last character that is not a '/', so W1AW/ gives
      'W';
    * an empty call, or one of slashes only, gives '' -- no multiplier from
      the call.
  Every call of ten characters or fewer that neither starts nor ends with a
  '/' gives exactly what the arm gave. *)
function MWCMultiplierFromCall(const aCall: CallString): DomesticMultiplierString;
var
   callLength: integer;
   i: integer;
begin
   Result := '';
   callLength := Length(aCall);
   for i := 2 to callLength - 1 do
      begin
      (* The rules specify the multiplier number following a slash. *)
      if (aCall[i] = '/')          and
         (aCall[i - 1] <> '/')     and
         (aCall[i + 1] in ['A'..'Z']) then
         begin
         Result := aCall[i - 1];
         Exit;
         end;
      end;

   i := callLength;
   while i >= 1 do
      begin
      if aCall[i] <> '/' then
         begin
         Result := aCall[i];
         Exit;
         end;
      Dec(i);
      end;
end;

procedure TContestMWC.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := 1;
   aQso.DomMultQTH := MWCMultiplierFromCall(aQso.Callsign);
end;

function TContestMWC.DomesticMultiplierFromCall(const aCall: string;
                                               const aLookups: TMultiplierHintLookups): string;
begin
   (* See the declaration. A call longer than a CallString cannot be an
      entry's call; the cut is the one ScoreQSO's record makes. *)
   Result := string(MWCMultiplierFromCall(CallString(aCall)));
end;

function TContestMWC.GetDisplayName: string;
begin
   (* The contest's human name: WA7BNM, accepted (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'OK1WC Memorial (MWC)';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row MWC: status candidate; rules
   https://memorial-ok1wc.cz/index.php?page=rules2l; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestMWC.GetSchedule: string;
begin
   Result := 'every Monday at 16:30 UTC for 1h';
end;

function TContestMWC.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'MWC';
end;

function TContestMWC.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'MWC';
end;

function TContestMWC.GetWA7BNMId: integer;
begin
   (* WA7BNM's ref, accepted by NY4I with its name (design Q53). *)
   Result := 683;
end;

function TContestMWC.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestMWC.GetSubmissionEmail: string;
begin
   Result := 'memorial-ok1wc.cz/index.php?page=logs';
end;

function TContestMWC.GetDomesticFileName: string;
begin
   Result := 'mwc';
end;

function TContestMWC.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'OK1WC Memorial (MWC)';
end;

function TContestMWC.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestMWC.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

function TContestMWC.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestMWC.ParseReceivedExchangeFormat(const aText: string;
                                                 aParsers: TExchangeParsers;
                                                 var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

procedure TContestMWC.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTQSONumber;
end;

function TContestMWC.GetADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange): string;
begin
   Result := ADIFSentRSTQSONumber(aMy, aQso);
end;

procedure TContestMWC.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.Serial;
end;

function TContestMWC.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestMWC.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx);
end;

function TContestMWC.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfQSOByMode, cfMultByBand, cfCQZoneMode];
end;

function TContestMWC.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7b batch 2, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestMWC.DescribeSession(const aStation: TStationContext;
                                      aSession: TSessionDefaults);
begin
   aSession.Band := Band80;
   aSession.AddDomesticCountry('MWC');
end;


(* THE DOMESTIC QTH IS LOOKED UP IN THIS CONTEST'S DOMESTIC FILE, at every
   station -- M11 S6 part 1b, 2026-10-14. It was the session's
   `= DomesticFile` (the trait); see TContestBase.UsesDomesticFile. *)
function TContestMWC.UsesDomesticFile: boolean;
begin
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestMWC.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestMWC.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   blank: No sponsor rules on file to name its mode, so the operator picks. *)
function TContestMWC.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmUNSET;
end;

initialization
   RegisterContest(MWC, TContestMWC);

end.
