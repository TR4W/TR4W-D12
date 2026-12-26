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

(* THE MARCONI CLUB A.R.I. LOANO QSO PARTY DAY -- added 2026-12-10, issue
  #450 (NY4I approved building it).

  THE SOURCE. The sponsor's rules, "docs/ContestRules/Marconi Day/
  77Hk9N-Regolamento_MCD_2027-ENG-NoIntro.pdf" (2027 edition), transcribed
  in MCD-QSO-PARTY-Rules.txt beside it. DXLog.net's MCDQP.txt (updated
  2026-07-31) was read as a cross-check only; where it adds something the
  sponsor does not state, that is said below.

  NOT A STATE QSO PARTY despite the name: no host area, no counties. It sits
  on TContestBase (guide A2).

  A NEW CONTEST, SO IT REGISTERS BY ITS ID: 'MCD-QSO-PARTY', stored data from
  today, never given to another contest.

  THE CONTEST, rule by rule, and where each lives:
    * schedule -- "January 2, 2027", "07:00 UTC - 21:00 UTC": GetSchedule,
      the 2027 date only (the rules give no recurrence).
    * bands -- "20m - 40m - 80m": UsesBand.
    * mode -- "CW": UsesMode / RunsInMode. Anything else is an automatic
      X-QSO.
    * exchange -- a member sends "RS(T) + "MC" + membership number (e.g.,
      599 MC123)", a non-member "RS(T) + Serial Number starting from 001".
      RECEIVED: ParseReceivedExchange reads "[RST] MCnnn" itself (the
      engine's RST-and-QTH parser for the report; the number, digits only,
      goes in TenTenNum = rcvd_member_no since #486, never in QTH); anything
      else is the contest's format, RST and serial (NumberReceived). The
      other field is cleared on each branch. "MC123" is never taken for a
      call: LOGSTUFF.LooksLikeACallSign refuses a word ending in a digit.
    * what I send -- DECISION: a member states MY MEMBER NO = MCnnn for this
      contest (the "I am in club" box at New Contest, the PCC / Arktika
      Spring precedent; MY STATE until 2026-12-10, still read from a
      database made before -- uContestBase.StationClubMemberNumber);
      IsMemberNumber decides. Anyone else sends the serial: DescribeSession
      states the number or an empty sent state, so the everyday MY STATE (FL)
      never goes out in the serial's place, and the export's sent columns ask
      the row's number (SentClubMemberNumber) with the same predicate. ADIF
      writes MY_SIG MARCONICLUB / MY_SIG_INFO MCnnn (ADIFMySpecialInterest).
    * points -- "5 points for each valid QSO with Marconi Club (MC) members.
      1 point for each valid QSO with Non-Member": CalculateQSOPoints.
    * multipliers -- "Each MARCONI CLUB A.R.I. LOANO member station worked
      counts as a MULTIPLIER on each band": the PREFIX (string-key) sheet,
      keyed on the member number's digits (South Dakota's pattern), per band
      (cfMultByBand). A non-member's QSO gives the empty key. The key is set
      in ParseReceivedExchange too, because the engine asks
      PrefixMultiplierKey before the exchange is parsed. Because the slot
      holds member numbers, the log column reads "Mem #" and the totals row
      "Members" (NY4I, 2026-12-10).
    * dupes -- "Each station may be worked only once per band": cfQSOByBand.
    * score -- "Total QSO Points by the Total Multipliers": the base.
    * logs -- Cabrillo only, uploaded at the sponsor's portal, not e-mailed as an
      attachment. The Cabrillo header DOES carry an EMAIL tag: the sponsor's
      robot confirms the log to that address (review of 2026-12).
      CONTEST: MCD-QSO-PARTY (issue #450, DXLog's CABRILLO_CONTEST_NAME; the
      rules name none). QSO line: freq mode date time mycall sentRST
      sentExch call rcvdRST rcvdExch (DXLog's CABRILLO_LINE).
    * ADIF -- CONTEST_ID MCD-QSO-PARTY (ADIF lists no id for it); SRX_STRING
      is what was received ("599 MC123", "599 1"), SRX the received serial
      only (a member's QSO writes none), STX_STRING what was sent.

  THE MEMBER LIST PRE-FILLS A MEMBER'S NUMBER (NY4I, #450): the sponsor's
  list, MARCONI_CLUB_MEMBER_LIST_URL, is this contest's call history source
  (CallHistorySourceURL), downloaded by the Help-menu call history download
  under its usual rules (manual only, conditional, the old file kept on any
  failure) into the writable CallHistoryFiles folder as MCD-QSO-PARTY.txt.
  Its body ("MC number;Call;Name", semicolons) is NOT the call history
  layout: ConvertMarconiClubMemberList checks the header, validates every
  row (MC + digits, a plausible call), skips and counts the rest, and writes
  "!!Order!!,Call,Exch1" rows with the NAME DROPPED -- names are personal
  data and nothing here needs them. The prefill is Exch1, the member number.
  The initial exchange KIND stays NoInitialExchange; the engine offers the
  call list's remembered exchange for every kind, and a non-member's serial
  is never remembered (no arm of GetInitialExchangeStringFromContestExchange
  is this contest's). *)
unit uContestMarconiClubQP;

{$I tr4w.inc}

interface

uses
   VC, uContestBase,
   (* TCallHistoryFields, TCallHistorySourceConverter -- the member list. *)
   uCallHistory,
   (* TStationFact -- StationFactProblem's parameter. *)
   uSettingsModel,
   (* TQsoMyFacts -- ADIFMySpecialInterest's parameter. *)
   uQsoMyFacts;

const
   (* ITS ID -- stored data; see the header. *)
   MCD_QSO_PARTY_CONTEST_ID = 'MCD-QSO-PARTY';
   (* THE SPONSOR'S MEMBER LIST -- the call history source; see the header.
      Listed in build/referenced-urls.txt. *)
   MARCONI_CLUB_MEMBER_LIST_URL = 'https://www.marconiclub.it/List_Members_MC.csv';
   (* Its first line, as the sponsor publishes it (2026-12-10). *)
   MARCONI_CLUB_MEMBER_LIST_HEADER = 'MC number;Call;Name';

(* THE MEMBER LIST, TURNED INTO A CALL HISTORY FILE -- see the header and
   uCallHistory.TCallHistorySourceConverter. Public for the tests. *)
function ConvertMarconiClubMemberList(const aSourcePath, aTargetPath: string;
                                      out aRows, aSkipped: integer;
                                      out aReason: string): boolean;

(* IS aCall A PLAUSIBLE CALLSIGN? -- 3 to 12 characters of A-Z, 0-9 and '/',
   with a letter and a digit, not starting or ending with '/'. A row filter
   for an untrusted list, not a callsign rule. *)
function MemberListCallIsPlausible(const aCall: string): boolean;

type
   TContestMarconiClubQP = class(TContestBase)
   public
      (* The log grid's columns and the New Contest dialog's
         CATEGORY-MODE -- stated by the contest (NY4I, 2026-12-15). *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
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
      function GetCabrilloCallWidth: integer; override;
      function GetCabrilloQSOLineFormat: string; override;
      function GetCabrilloDefaultTransmitter: string; override;
      function GetCabrilloUsesEmailTag: boolean; override;
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* 5 for a member, 1 otherwise -- see the header. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      (* THE ONE PREDICATE: "MC" and one or more digits, nothing else (case
         and surrounding blanks ignored). Asked of what was received and of
         what this station sends. *)
      class function IsMemberNumber(const aText: string): boolean;
      (* THE NUMBER OF A MEMBER-NUMBER TEXT (#486): 'MC060' is 60. False, with
         $FFFF, for a text IsMemberNumber refuses and for a number the
         received field cannot hold (MC0, MC65535 and over) --
         uContestBase.TryMemberNumberOfText. Replaces MemberKey: the
         multiplier key is the field's digits now (ReceivedMemberNumberText),
         the same '60' for 'MC060'. *)
      class function TryMemberNumberOf(const aText: string; out aNumber: Word): boolean;
      (* Was this QSO with a member? -- it holds a received member number
         (TenTenNum, #486). *)
      class function QSOIsWithMember(const aQso: ContestExchange): boolean;
   public
      function UsesBand(aBand: BandType): boolean; override;
      function UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean; override;
      function RunsInMode(aMode: ModeType): boolean; override;
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
      (* The received member number back from SRX_STRING -- see the body. *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
      function NewContestValueRefusal(aField: TNewContestField;
                                      const aValue: string): string; override;
      function HasDXMultiplier: boolean; override;
      function HasZoneMultiplier: boolean; override;
      function HasPrefixMultiplier: boolean; override;
      function GetPrefixColumnHeading: string; override;
      function GetTotalsDisplay: TTotalsDisplay; override;
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   public
      (* THE MEMBER LIST -- see the header. *)
      function CallHistoryFields: TCallHistoryFields; override;
      function CallHistorySiteName: string; override;
      function CallHistorySourceURL: string; override;
      function CallHistorySourceConverter: TCallHistorySourceConverter; override;
      (* A MEMBER NUMBER IN MY STATE IS NO PLACE: no ADIF MY_STATE. *)
      function MyStateIsASubdivision(const aMyState: string): boolean; override;
      (* MY_SIG MARCONICLUB, MY_SIG_INFO the MCnnn the QSO sent. *)
      function ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                     out aSig, aSigInfo: string): boolean; override;
      (* MY MEMBER NO is MC and digits here, or empty (a non-member). *)
      function StationFactProblem(aFact: TStationFact;
                                  const aValue: string): string; override;
      (* THE MEMBER NUMBER THIS STATION SENDS, '' for a non-member (who sends
         the serial) -- see uContestBase.StationClubMemberNumber. *)
      class function SessionMemberNumber(const aStation: TStationContext): string;
      (* THE MEMBER NUMBER ONE EXCHANGE SENDS, '' for the serial -- see
         uContestBase.SentClubMemberNumber. *)
      class function ExchangeMemberNumber(const aMy: TMyStationExchange): string;
   end;

implementation

uses
   Classes,
   SysUtils,
   uAppStrings,     (* SNewContestMemberNumberLabel, SNewContestFieldValueRefused *)
   uTR4WStrings,     (* TC_ARKTIKACLUB, TC_ENTERYOURMEMBERSHIPNUMBER *)
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   uContestRegistry,
   uFileText;       (* TryWriteAllTextUTF8 -- the converted member list *)

class function TContestMarconiClubQP.IsMemberNumber(const aText: string): boolean;
var
   text: string;
   i: integer;
begin
   Result := False;
   text := UpperCase(Trim(aText));
   if (Length(text) < 3) or (Copy(text, 1, 2) <> 'MC') then
      begin
      Exit;
      end;
   for i := 3 to Length(text) do
      begin
      if (text[i] < '0') or (text[i] > '9') then
         begin
         Exit;
         end;
      end;
   Result := True;
end;

class function TContestMarconiClubQP.TryMemberNumberOf(const aText: string;
                                                       out aNumber: Word): boolean;
begin
   aNumber := $FFFF;
   Result := IsMemberNumber(aText) and
             TryMemberNumberOfText(Copy(UpperCase(Trim(aText)), 3, MaxInt), aNumber);
end;

(* THE QSO HOLDS A MEMBER NUMBER in its own field (#486) -- not 0 and not
   $FFFF, uContestBase.ReceivedFieldsHeld's rule. *)
class function TContestMarconiClubQP.QSOIsWithMember(const aQso: ContestExchange): boolean;
begin
   Result := ReceivedMemberNumberText(aQso) <> '';
end;

procedure TContestMarconiClubQP.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if QSOIsWithMember(aQso) then
      begin
      aQso.QSOPoints := 5;
      end
   else
      begin
      aQso.QSOPoints := 1;
      end;
end;

(* "[RST] MCnnn" -- an optional report, then the member number, nothing
   else -- is read here; everything else is RST and serial (inherited). *)
function TContestMarconiClubQP.ParseReceivedExchange(const aText: string;
                                                     const aSession: TReceivedExchangeSession;
                                                     var aExch: ContestExchange;
                                                     out aErrorMessage: string): boolean;
var
   typed: string;
   current: string;
   lastWord: string;
   wordCount: integer;
   i: integer;
   key: PrefixMultiplierString;
   number: Word;
begin
   aErrorMessage := '';

   (* The words, split at blanks: how many, and the last. *)
   typed := UpperCase(aText) + ' ';
   current := '';
   lastWord := '';
   wordCount := 0;
   for i := 1 to Length(typed) do
      begin
      if typed[i] = ' ' then
         begin
         if current <> '' then
            begin
            inc(wordCount);
            lastWord := current;
            current := '';
            end;
         end
      else
         begin
         current := current + typed[i];
         end;
      end;

   if (wordCount in [1, 2]) and IsMemberNumber(lastWord) then
      begin
      (* THE NUMBER MUST FIT THE MEMBER-NUMBER FIELD (#486): MC1..MC65534.
         MC0 and a number the field cannot hold are refused before anything
         is written, never cut. *)
      if not TryMemberNumberOf(lastWord, number) then
         begin
         Result := False;
         RefuseReceivedWord(aSession, lastWord,
                            UnicodeFormat(SExchangeImproperMarconiMember, [lastWord]),
                            aErrorMessage);
         Exit;
         end;
      Result := aSession.Parsers.ParseRSTQTH(aText, aExch);
      if Result then
         begin
         (* THE NUMBER IS ITS OWN FIELD (#486, NY4I 2026-12-20), digits only;
            the QTH holds nothing for this contest. *)
         aExch.TenTenNum := number;
         aExch.QTHString := '';
         aExch.NumberReceived := -1;
         end;
      end
   else
      begin
      Result := inherited ParseReceivedExchange(aText, aSession, aExch, aErrorMessage);
      if Result then
         begin
         aExch.QTHString := '';
         aExch.TenTenNum := $FFFF;
         end;
      end;

   (* THE MEMBER KEY, NOW THAT THE NUMBER IS KNOWN -- the header. *)
   if Result and PrefixMultiplierKey(aExch, key) then
      begin
      aExch.Prefix := key;
      end;
end;

(* THE MEMBER NUMBER BACK FROM AN IMPORT (#486): our export writes it only in
   SRX_STRING ('599 MC123'; no QTH tag, no SRX), so the last word of that,
   when it is MC and a number the field holds, is the received member number.
   Before #486 nothing read it back, and an imported member's QSO scored as a
   non-member's. Anything else is left as the base reads it. *)
procedure TContestMarconiClubQP.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                                const aSession: TADIFImportSession;
                                                var aExch: ContestExchange);
var
   received: string;
   lastBlank: integer;
   lastWord: string;
   number: Word;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   received := UpperCase(Trim(aTemps.SRX_String));
   lastBlank := Length(received);
   while (lastBlank > 0) and (received[lastBlank] <> ' ') do
      begin
      Dec(lastBlank);
      end;
   lastWord := Copy(received, lastBlank + 1, MaxInt);
   if TryMemberNumberOf(lastWord, number) then
      begin
      aExch.TenTenNum := number;
      aExch.QTHString := '';
      end;
end;

function TContestMarconiClubQP.PrefixMultiplierKey(const aQso: ContestExchange;
                                                   out aKey: PrefixMultiplierString): boolean;
begin
   (* True with '' for a non-member, so a stored record never keeps a stale
      member key after an edit. The member number's digits with no leading
      zeros -- MemberKey's answer for the same MCnnn, so MC0260 and MC260 are
      still one multiplier (#486: the number is its own field). *)
   aKey := ShortString(ReceivedMemberNumberText(aQso));
   Result := True;
end;

function TContestMarconiClubQP.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

function TContestMarconiClubQP.GetPrefixColumnHeading: string;
begin
   Result := SLogColumnMemberNumber;
end;

function TContestMarconiClubQP.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.PrefixMultsCaption := STotalsMemberMults;
   Result.PrefixMultsCaptionCW := 'CW Mems';
   Result.PrefixMultsCaptionPhone := 'Ph Mems';
end;

function TContestMarconiClubQP.HasDXMultiplier: boolean;
begin
   Result := False;
end;

function TContestMarconiClubQP.HasZoneMultiplier: boolean;
begin
   Result := False;
end;

function TContestMarconiClubQP.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band80, Band40, Band20];
end;

function TContestMarconiClubQP.UsesMode(aMode: ModeType; aExtMode: ExtendedModeType): boolean;
begin
   Result := aMode = CW;
end;

function TContestMarconiClubQP.RunsInMode(aMode: ModeType): boolean;
begin
   Result := aMode = CW;
end;

function TContestMarconiClubQP.GetDisplayName: string;
begin
   Result := 'Marconi Club A.R.I. Loano QSO Party Day';
end;

function TContestMarconiClubQP.GetFriendlyName: string;
begin
   Result := 'Marconi Club A.R.I. Loano QSO Party Day';
end;

(* WHEN IT RUNS -- the sponsor's 2027 rules: "January 2, 2027", "07:00 UTC -
   21:00 UTC". One date; the rules state no recurrence. *)
function TContestMarconiClubQP.GetSchedule: string;
begin
   Result := '2027-01-02 at 07:00 UTC for 14h';
end;

function TContestMarconiClubQP.GetCabrilloName: string;
begin
   Result := 'MCD-QSO-PARTY';
end;

function TContestMarconiClubQP.GetADIFContestId: string;
begin
   (* ADIF has no id for it -- the contest's own id, as URC. *)
   Result := MCD_QSO_PARTY_CONTEST_ID;
end;

function TContestMarconiClubQP.GetWA7BNMId: integer;
begin
   (* NY4I, 2026-12-10: contestdetails.php?ref=710. *)
   Result := 710;
end;

function TContestMarconiClubQP.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestMarconiClubQP.GetSubmissionEmail: string;
begin
   (* Logs are uploaded at the sponsor's portal -- no e-mail. *)
   Result := '';
end;

function TContestMarconiClubQP.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestMarconiClubQP.GetInitialExchangeKind: InitialExchangeType;
begin
   (* A non-member's serial changes every QSO: never pre-filled. *)
   Result := NoInitialExchange;
end;

function TContestMarconiClubQP.GetExchangeKind: ExchangeType;
begin
   Result := RSTQSONumberExchange;
end;

(* RST and serial. The member number is the received QTH but is not
   declared: an ADIF QTH tag (a city) must not carry it. SRX_STRING does. *)
function TContestMarconiClubQP.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestMarconiClubQP.ParseReceivedExchangeFormat(const aText: string;
                                                           aParsers: TExchangeParsers;
                                                           var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

(* RST and MY STATE when a member number is sent, else the serial --
   DescribeSession empties the sent state for a non-member. *)
procedure TContestMarconiClubQP.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

procedure TContestMarconiClubQP.DescribeSession(const aStation: TStationContext;
                                                aSession: TSessionDefaults);
begin
   inherited DescribeSession(aStation, aSession);
   (* ALWAYS STATED: the member number, or '' -- so the everyday MY STATE
      (FL) never goes out in the serial's place. *)
   aSession.SentState := SessionMemberNumber(aStation);
end;

class function TContestMarconiClubQP.SessionMemberNumber(const aStation: TStationContext): string;
begin
   Result := StationClubMemberNumber(aStation);
   if not IsMemberNumber(Result) then
      begin
      Result := '';
      end;
   Result := UpperCase(Trim(Result));
end;

class function TContestMarconiClubQP.ExchangeMemberNumber(const aMy: TMyStationExchange): string;
begin
   Result := SentClubMemberNumber(aMy);
   if not IsMemberNumber(Result) then
      begin
      Result := '';
      end;
   Result := UpperCase(Trim(Result));
end;

(* "I am in club" and the member number when ticked -- PCC's prompts, existing
   strings. A non-member ticks nothing and sends serials. The row is MY MEMBER
   NO (2026-12-10); a database made before then held it in MY STATE, which
   StationClubMemberNumber still reads. *)
procedure TContestMarconiClubQP.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_ARKTIKACLUB);
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERYOURMEMBERSHIPNUMBER,
                                                  ncfMyMemberNo,
                                                  SNewContestMemberNumberLabel);
end;

function TContestMarconiClubQP.NewContestValueRefusal(aField: TNewContestField;
                                                      const aValue: string): string;
begin
   Result := '';
   if (aField = ncfMyMemberNo) and (not IsMemberNumber(aValue)) then
      begin
      Result := UnicodeFormat(SNewContestFieldValueRefused, [SNewContestMemberNumberLabel]);
      end;
end;

function TContestMarconiClubQP.StationFactProblem(aFact: TStationFact;
                                                  const aValue: string): string;
begin
   Result := inherited StationFactProblem(aFact, aValue);
   if (aFact = sfMemberNo) and (Trim(aValue) <> '') and (not IsMemberNumber(aValue)) then
      begin
      Result := UnicodeFormat(SNewContestFieldValueRefused, [SNewContestMemberNumberLabel]);
      end;
end;

function TContestMarconiClubQP.ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                                     out aSig, aSigInfo: string): boolean;
begin
   aSig := '';
   aSigInfo := UpperCase(ClubMemberNumberOfFacts(Self, aFacts));
   Result := IsMemberNumber(aSigInfo);
   if Result then
      begin
      aSig := 'MARCONICLUB';
      end
   else
      begin
      aSigInfo := '';
      end;
end;

function TContestMarconiClubQP.GetADIFSentExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange): string;
var
   number: string;
begin
   number := ExchangeMemberNumber(aMy);
   if number <> '' then
      begin
      Result := ADIFSentRSTState(MyStationExchangeWithState(aMy, number), aQso);
      end
   else
      begin
      Result := ADIFSentRSTQSONumber(aMy, aQso);
      end;
end;

procedure TContestMarconiClubQP.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if ExchangeMemberNumber(aSent.My) <> '' then
      begin
      aSent.MemberNo(ExchangeMemberNumber(aSent.My));
      end
   else
      begin
      aSent.Serial;
      end;
end;

(* THE CABRILLO 3.0 TEMPLATE'S FIXED COLUMNS -- the sponsor's review of our
   test log (NY4I, 2026-12-12): calls 13, RST 3, exchange 6, so the fields
   start at columns 31 / 45 / 49 / 56 / 70 / 74. The existing helpers give
   'RST exchange'; this re-seats the two halves in a 3 and a 6 column field. *)
function MarconiRSTAndExchangeColumns(const aHelperText: string): string;
begin
   Result := Format('%-3s %-6s', [Copy(aHelperText, 1, 3),
                                  Trim(Copy(aHelperText, 5, MaxInt))]);
end;

function TContestMarconiClubQP.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                       const aQso: ContestExchange;
                                                       const aCtx: TCabrilloQSOContext): string;
var
   number: string;
begin
   number := ExchangeMemberNumber(aMy);
   if number <> '' then
      begin
      Result := MarconiRSTAndExchangeColumns(CabrilloSentRSTState(MyStationExchangeWithState(aMy, number), aQso, aCtx));
      end
   else
      begin
      Result := MarconiRSTAndExchangeColumns(CabrilloSentRSTQSONumber(aMy, aQso, aCtx));
      end;
end;

(* The member number as received (the exporter's HisQTH is a domestic QTH,
   which this contest has none of), else the serial. THE SPONSOR APPROVED THIS
   COLUMN (NY4I, #486): 'MC' and the number, no leading zeros (MC123, MC1020),
   from the number's own field since #486 -- byte for byte what the QTH slot
   printed for every number written without leading zeros. *)
function TContestMarconiClubQP.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                           const aQso: ContestExchange;
                                                           const aCtx: TCabrilloQSOContext): string;
var
   ctx: TCabrilloQSOContext;
begin
   if QSOIsWithMember(aQso) then
      begin
      ctx := aCtx;
      ctx.HisQTH := 'MC' + ReceivedMemberNumberText(aQso);
      Result := MarconiRSTAndExchangeColumns(CabrilloReceivedRSTQTH(aMy, aQso, ctx));
      end
   else
      begin
      Result := MarconiRSTAndExchangeColumns(CabrilloReceivedRSTQSONumber(aMy, aQso, aCtx));
      end;
end;

function TContestMarconiClubQP.GetCabrilloCallWidth: integer;
begin
   Result := 13;
end;

(* sFirstPart already ends with the sent call (13) and its space; then his
   RST and exchange (10), a space, his call (13), a space, hers (10). *)
function TContestMarconiClubQP.GetCabrilloQSOLineFormat: string;
begin
   Result := '%s%s %-13s %s%s' + #13#10;
end;

function TContestMarconiClubQP.GetCabrilloDefaultTransmitter: string;
begin
   Result := 'ONE';
end;

function TContestMarconiClubQP.GetCabrilloUsesEmailTag: boolean;
begin
   Result := True;
end;

function TContestMarconiClubQP.GetFlags: TContestFlags;
begin
   (* Once per band; multipliers per band; CW only, so not by mode. *)
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestMarconiClubQP.GetIsUSQSOParty: boolean;
begin
   Result := False;
end;

function TContestMarconiClubQP.CallHistoryFields: TCallHistoryFields;
begin
   (* The member number -- the converter writes it as Exch1. *)
   Result := CallHistoryFieldList([chfExch1]);
end;

function TContestMarconiClubQP.CallHistorySiteName: string;
begin
   (* The local file's stem: CallHistoryFiles\MCD-QSO-PARTY.txt. The file
      comes from CallHistorySourceURL, not supercheckhistory.com. *)
   Result := MCD_QSO_PARTY_CONTEST_ID;
end;

function TContestMarconiClubQP.CallHistorySourceURL: string;
begin
   Result := MARCONI_CLUB_MEMBER_LIST_URL;
end;

function TContestMarconiClubQP.CallHistorySourceConverter: TCallHistorySourceConverter;
begin
   Result := @ConvertMarconiClubMemberList;
end;

function TContestMarconiClubQP.MyStateIsASubdivision(const aMyState: string): boolean;
begin
   Result := not IsMemberNumber(aMyState);
end;

function MemberListCallIsPlausible(const aCall: string): boolean;
var
   i: integer;
   hasLetter: boolean;
   hasDigit: boolean;
begin
   Result := False;
   if (Length(aCall) < 3) or (Length(aCall) > 12) then
      begin
      Exit;
      end;
   if (aCall[1] = '/') or (aCall[Length(aCall)] = '/') then
      begin
      Exit;
      end;
   hasLetter := False;
   hasDigit := False;
   for i := 1 to Length(aCall) do
      begin
      if aCall[i] in ['A'..'Z'] then
         begin
         hasLetter := True;
         end
      else if aCall[i] in ['0'..'9'] then
         begin
         hasDigit := True;
         end
      else if aCall[i] <> '/' then
         begin
         Exit;
         end;
      end;
   Result := hasLetter and hasDigit;
end;

function ConvertMarconiClubMemberList(const aSourcePath, aTargetPath: string;
                                      out aRows, aSkipped: integer;
                                      out aReason: string): boolean;
var
   writeReason: string;
   source: TStringList;
   target: TStringList;
   seen: TStringList;
   fields: TStringList;
   (* AnsiString, as TStringList's lines are in FPC 3.2.2: the list is read,
      judged and written as bytes, with no conversion in between. *)
   line: AnsiString;
   number: AnsiString;
   call: AnsiString;
   first: integer;
   i: integer;
begin
   Result := False;
   aRows := 0;
   aSkipped := 0;
   aReason := SCallHistoryReasonTooFewRows;

   source := TStringList.Create;
   target := TStringList.Create;
   seen := TStringList.Create;
   fields := TStringList.Create;
   try
      seen.Sorted := True;
      seen.CaseSensitive := False;
      fields.Delimiter := ';';
      fields.StrictDelimiter := True;
      try
         source.LoadFromFile(AnsiString(aSourcePath));
      except
         Exit;
      end;

      (* THE HEADER, first non-blank line, past a UTF-8 byte-order mark: a body
         that does not start with it is not the list. *)
      first := 0;
      while (first < source.Count) and (Trim(source[first]) = '') do
         begin
         inc(first);
         end;
      if first >= source.Count then
         begin
         Exit;
         end;
      line := Trim(source[first]);
      (* A byte-order mark is one to three characters once the line is read
         (by the code page in force); at most that much is allowed before the
         header. *)
      if (Length(line) > Length(MARCONI_CLUB_MEMBER_LIST_HEADER)) and
         (Length(line) - Length(MARCONI_CLUB_MEMBER_LIST_HEADER) <= 3) then
         begin
         line := Copy(line, Length(line) - Length(MARCONI_CLUB_MEMBER_LIST_HEADER) + 1,
                      Length(MARCONI_CLUB_MEMBER_LIST_HEADER));
         end;
      if not SameText(line, MARCONI_CLUB_MEMBER_LIST_HEADER) then
         begin
         Exit;
         end;

      (* EVERY ROW JUDGED: MC + digits, a plausible call, the call once. The
         name (the third column) is never read. *)
      target.Add('!!Order!!,Call,Exch1');
      for i := first + 1 to source.Count - 1 do
         begin
         line := Trim(source[i]);
         if line = '' then
            begin
            Continue;
            end;
         fields.DelimitedText := line;
         if fields.Count < 2 then
            begin
            inc(aSkipped);
            Continue;
            end;
         number := UpperCase(Trim(fields[0]));
         call := UpperCase(Trim(fields[1]));
         if (not TContestMarconiClubQP.IsMemberNumber(number)) or
            (not MemberListCallIsPlausible(call)) or
            (seen.IndexOf(call) >= 0) then
            begin
            inc(aSkipped);
            Continue;
            end;
         seen.Add(call);
         target.Add(call + ',' + number);
         inc(aRows);
         end;

      if aRows = 0 then
         begin
         Exit;
         end;
      if not TryWriteAllTextUTF8(aTargetPath, target.Text, writeReason) then
         begin
         aReason := SCallHistoryReasonWrite;
         Exit;
         end;
      aReason := '';
      Result := True;
   finally
      fields.Free;
      seen.Free;
      target.Free;
      source.Free;
   end;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never derived). *)
function TContestMarconiClubQP.LogColumns: TLogColumnSet;
begin
   (* The prefix column is headed Mem # and holds the member number's key, so a
      second Mem # column for TenTenNum would repeat it (issue 486, NY4I). *)
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive,
                                         logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). The MCnnn member number the exchange carries (TenTenNum, issue 486). *)
function TContestMarconiClubQP.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvMemberNumber];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode; the contest states it.
   CW: CW, the one mode UsesMode credits. *)
function TContestMarconiClubQP.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContestById(MCD_QSO_PARTY_CONTEST_ID, TContestMarconiClubQP);

end.
