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

(* THE PCC (4.83.8: every reference to TAC became PCC).

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 0;  QRZRUID: 35;
   Pxm: Prefix;  ZnM: NoZoneMults;  AIE: NoInitialExchange;
   DM: NoDomesticMults;  P: 0;  AE: RSTAndQSONumberOrDomesticQTHExchange;
   XM: NoDXMults;  QP: PCCQSOPointMethod;  ADIFName: '';
   CABName: '';  FriendlyName: ''

  Blank ADIFName, CABName and FriendlyName are the enum's spelling, 'PCC'.

  WHY IT HAS A CLASS NOW. M4 (2026-10-01) made every contest format its own
  export, and this contest's rule was a `Contest = PCC` test inside a shared
  exporter -- which the base may never contain. A class to hold that rule
  needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record
  but `contest.class` is unchanged, which is the proof. EXCHANGE PARSING
  (M5b) and set-up (M7a) have moved since.

  THE RECEIVED WORD (NY4I, 2026-12-16; precedent CQ WPX, no QTH): every word
  is the RS(T), a serial, or a serial with M or /M after it -- the mark of a
  CW-club MEMBER, not of a mobile (uDomesticKey.IsPCCExchangeWord). Any other
  word is refused with SExchangeImproperPCCSerial before the format's parse.

  THE MARK IS A FIELD OF ITS OWN SINCE LOG SCHEMA 17 (NY4I, 2026-12-16):
  ContestExchange.RcvdIsClubMember (rcvd_is_club_member, ADIF
  APP_TR4W_RCVD_IS_CLUB_MEMBER), generic and not a member number. The parse
  takes the mark off (TakePCCMemberMark), sets the flag and parses what is
  left as RST and serial, so 599 001M, 599 001/M, 599 001 M, 001M and 599 001
  all give the serial in NumberReceived. The QSO carries no QTH any more: the
  field list is RST and serial, the log shows no QTH column, and
  ExchangeCarriesDomesticQTH is the base's False.

  AN OLDER ROW HOLDS THE MARK IN QTHString (measured, the frozen PCC.matrix
  and D7's ProcessRSTAndDomesticQTHExchange): 001M and 599 001M gave QTHString
  001M with NumberReceived 0; 001/M and 001 M gave QTHString M, with the
  serial read as the RST (the / became a blank). PCCReceivedMember is the ONE
  reader of a received member and serial: the flag, else D7's own test (the
  last character of QTHString is M), with the digits before the mark as the
  serial when there are any. An M-only row's serial is NOT recovered from its
  RST. So such a log rescores exactly as it did.

  THE MEMBER CATEGORIES END WITH 2026 (docs/ContestRules/PCCRules.txt, last
  paragraph): "Starting with the 2027 edition, no competition organized by
  PRCC will include the 'M' (Members) categories." The member handling below
  (the M or /M mark received, the /M sent, the member bonus points) stays, so
  a 2026 or older log still parses, scores and exports as it did.

  SCORING IS PCCQSOPointMethod, transcribed exactly: 2 for a QSO with another
  country, 1 within our own; and when the other station is a member
  (PCCReceivedMember -- for an older row, its exchange ENDS IN 'M'), 6 more if
  we are a member too (our member number, the session's SentState, is all
  digits), 2 more otherwise -- sponsor rule 7: "2 points bonus ... to
  Non-members for a QSO with a member", "6 bonus points ... received by
  members ... for a QSO betwen them". The arm
  first sets 0 for 80 to 10 m and then overwrites it unconditionally -- that
  line has no effect and is not carried.

  THE SENT SIDE IS ITS OWN. Inside the shared
  RSTAndQSONumberOrDomesticQTHExchange arm, `(MyState <> '') and (Contest <>
  PCC)` sent the state for everyone else; the PCC always sends its serial,
  with '/M' after it when MY STATE is all digits. That branch is this class's
  now, in both exporters, and the shared helper keeps only the
  state-or-serial answer. The received column is that helper's.

  THE MEMBER NUMBER IS MY MEMBER NO since 2026-12-10, not MY STATE: "MY
  STATE is all digits" above now reads the member number stated for this
  contest (IsMemberNumber), with MY STATE only as the fallback for a database
  or a row made before then. *)
unit uContestPCC;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase,
   (* TQsoMyFacts -- ADIFMySpecialInterest's parameter. *)
   uQsoMyFacts;

type
   TContestPCC = class(TContestBase)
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

      (* LETTERS ARE A QTH, DIGITS A SERIAL -- M5b, 2026-10-02 (4.83.2).

         It stood in LOGSTUFF.ProcessRSTAndQSONumberOrDomesticQTHExchange as a
         test of ActiveQSOPointMethod = PCCQSOPointMethod, ahead of that
         shape's own rule (a domestic station's QTH, anybody else's serial),
         so an operator's QSO POINT METHOD line reached it in any contest.
         M5b stated it as this class's ParseReceivedExchange; it is the
         FORMAT, so since M11 S9d it is stated here, and the PCC never asks
         the parser of the shape it was carried in. *)
      function ParseReceivedExchangeFormat(const aText: string;
                                           aParsers: TExchangeParsers;
                                           var aExch: ContestExchange): boolean; override;
   public
      (* EVERY WORD RECEIVED IS THE RS(T), A SERIAL OR A MEMBER'S SERIAL (123M,
         123/M) -- see the header; any other word is refused before the
         format's parse. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   protected
      procedure WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters); override;

      (* Its yes/no facts -- see TContestBase.GetFlags (M10 S5). *)
      function GetFlags: TContestFlags; override;
      function GetIsUSQSOParty: boolean; override;
      (* THE CONTEST'S OWN RULE -- see the header. Protected, as on
         TContestBase: ScoreQSO is the one public scoring entry. *)
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;
   public
      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;

      (* 'N/X' IS NOT A CALLSIGN IN THE PCC (4.83.7) -- a three-character
         word with '/' in the middle. It stood in LOGSTUFF.LooksLikeACallSign
         as `if contest = PCC`, which kept such a word from replacing the
         call in the call window. *)
      function MayBeACallsign(const aWord: string): boolean; override;

      (* A MEMBER'S CUT SERIAL WITH THE MARK GLUED ON MAY BE A CALL -- ask,
         never choose (2026-12-16; Sweepstakes' A99CT precedent, NY4I
         2026-11-04: "we can ask"). TT7M (007 and the mark) and A1M are letter,
         digit, letter, so LOGSTUFF.LooksLikeACallSign takes them as the call
         and the serial would be lost; so would a real call such as A61M. The
         entry is refused and the operator told to write the mark as its own
         word (TT7 M) or type the call in the call window. A serial in digits
         (001M, 001/M, 12/M) and the mark alone (M, /M) are never taken as a
         call, so they are never asked. *)
      function RefusesCallFromExchangeWord(const aWord: string;
                                           aIsDomesticQTH: TDomesticQTHTest;
                                           out aMessage: string): boolean; override;
   public
      (* SET-UP -- see TContestBase.DescribeSession. *)
      procedure DescribeSession(const aStation: TStationContext;
                                aSession: TSessionDefaults); override;
      (* LogCfg's default CQ exchange -- see TContestBase.CQExchangeDefault. *)
      function CQExchangeDefault(const aStation: TStationContext): string; override;

      (* OUR OWN COUNTRY'S PREFIXES ARE NO MULTIPLIER (4.83.6) --
         logdupe's SetMultFlags rule for this contest, moved here at M8 and
         transcribed exactly: a QSO whose CTY.DAT country is MY COUNTRY earns
         no prefix multiplier. Every other kind is the sheet's. *)
      function CountsAsMultiplier(const aQso: ContestExchange;
                                  aKind: RemainingMultiplierType): boolean; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
   public
      (* THE ADIF IMPORT (see TContestBase.ApplyADIFImport): the base's, and
         after it the member's mark from SRX_STRING when the record carried no
         APP_TR4W_RCVD_IS_CLUB_MEMBER (an N1MM file writes 599 001M there). *)
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* THE ONE READER OF A RECEIVED MEMBER AND SERIAL (log schema 17) -- see
         the header. aIsMember is RcvdIsClubMember, else the older row's
         QTHString ending in 'M'; aSerial is NumberReceived, or for such an
         older row the digits before the mark when there are any. *)
      class procedure PCCReceivedMember(const aQso: ContestExchange;
                                        out aIsMember: boolean;
                                        out aSerial: integer);
      (* THE MEMBER'S MARK TAKEN OFF A RECEIVED TEXT: True when a word is M or
         /M, or ends in one (001M, 001/M); aRest is the other words, and the
         words the mark ended, without it, blank-separated. Used by the parse
         and the ADIF import. *)
      class function TakePCCMemberMark(const aText: string;
                                       out aRest: string): boolean;
      (* THE RECEIVED TAGS (see TContestBase.EmitADIFReceivedFields): the
         base's, and APP_TR4W_RCVD_IS_CLUB_MEMBER Y for a member -- asked of
         PCCReceivedMember, so an older row (its mark in QTHString, no QTH
         tag written since log schema 17) keeps its member on export. *)
      function EmitADIFReceivedFields(const aQso: ContestExchange): string; override;
   public
      (* THE MEMBER NUMBER (2026-12-10, MY MEMBER NO out of MY STATE). A
         member is a station whose number is all digits -- the rule the /M
         and the mobile bonus have always applied to MY STATE, now applied to
         uContestBase.StationClubMemberNumber (the session) and
         SentClubMemberNumber (an exchange, a logged row's included). *)
      class function IsMemberNumber(const aNumber: string): boolean;
      (* A NUMBER IN MY STATE IS NO PLACE: an old row's my_state of digits
         writes no ADIF MY_STATE (it is MY_SIG_INFO). *)
      function MyStateIsASubdivision(const aMyState: string): boolean; override;
      (* MY_SIG PCC, MY_SIG_INFO the member number the QSO's station had. *)
      function ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                     out aSig, aSigInfo: string): boolean; override;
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
   uCabrilloExchange,
   uExchangeFields,
   SysUtils, uContestRegistry,
   (* StringIsAllNumbers -- the test the arm asks of MY STATE. *)
   utils_text,
   uTR4WStrings,
   (* IsPCCExchangeWord, NextExchangeWord -- the received word. *)
   uDomesticKey,
   (* EmitADIFField -- the club member's tag. *)
   uADIF,
   uAppStrings;      (* SNewContestMemberNumberLabel -- issue 51 *)

function TContestPCC.ParseReceivedExchange(const aText: string;
                                           const aSession: TReceivedExchangeSession;
                                           var aExch: ContestExchange;
                                           out aErrorMessage: string): boolean;
var
   index: integer;
   word: string;
   rest: string;
   isMember: boolean;
begin
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      if not IsPCCExchangeWord(word) then
         begin
         Result := False;
         RefuseReceivedWord(aSession, word, SExchangeImproperPCCSerial, aErrorMessage);
         Exit;
         end;
      end;
   (* THE MARK OFF, THEN RST AND SERIAL (log schema 17). A mark with no
      serial (M alone) is refused: the serial is what the member sends the
      mark after. *)
   isMember := TakePCCMemberMark(aText, rest);
   if isMember and (rest = '') then
      begin
      Result := False;
      RefuseReceivedWord(aSession, Trim(aText), SExchangeImproperPCCSerial, aErrorMessage);
      Exit;
      end;
   (* Cut numbers as digits (2026-12-16): the word rule takes 5nn and tt7 in
      either case, and the engine's own cut-number step is upper case only. *)
   Result := inherited ParseReceivedExchange(CWNumbersAsDigits(rest), aSession, aExch,
                                             aErrorMessage);
   if Result then
      begin
      aExch.RcvdIsClubMember := isMember;
      end;
end;

class function TContestPCC.TakePCCMemberMark(const aText: string;
                                             out aRest: string): boolean;
var
   index: integer;
   word: string;
   upper: string;
begin
   Result := False;
   aRest := '';
   index := 1;
   while NextExchangeWord(aText, index, word) do
      begin
      upper := UpperCase(word);
      if (Length(upper) >= 2) and (Copy(upper, Length(upper) - 1, 2) = '/M') then
         begin
         Result := True;
         word := Copy(word, 1, Length(word) - 2);
         end
      else if (Length(upper) >= 1) and (upper[Length(upper)] = 'M') then
         begin
         Result := True;
         word := Copy(word, 1, Length(word) - 1);
         end;
      if word <> '' then
         begin
         if aRest <> '' then
            begin
            aRest := aRest + ' ';
            end;
         aRest := aRest + word;
         end;
      end;
end;

class procedure TContestPCC.PCCReceivedMember(const aQso: ContestExchange;
                                              out aIsMember: boolean;
                                              out aSerial: integer);
var
   qth: string;
   lastIndex: integer;
   digits: string;
   value: integer;
   code: integer;
begin
   aIsMember := aQso.RcvdIsClubMember;
   aSerial := aQso.NumberReceived;
   if aIsMember then
      begin
      Exit;
      end;
   (* THE OLDER ROW -- D7's test exactly: the last character of QTHString is
      'M'. The arm indexed the length byte of an empty QTH, which is never
      'M'; the guard says the same thing aloud. *)
   qth := string(aQso.QTHString);
   lastIndex := Length(qth);
   if (lastIndex = 0) or (qth[lastIndex] <> 'M') then
      begin
      Exit;
      end;
   aIsMember := True;
   (* 001M held its serial before the mark; M alone (from 001/M) held none
      here -- its serial went to the RST and is not recovered. *)
   digits := Copy(qth, 1, lastIndex - 1);
   if (digits <> '') and (digits[Length(digits)] = '/') then
      begin
      digits := Copy(digits, 1, Length(digits) - 1);
      end;
   if (digits <> '') and StringIsAllNumbers(digits) then
      begin
      ValChecked(digits, value, code);
      if code = 0 then
         begin
         aSerial := value;
         end;
      end;
end;

function TContestPCC.EmitADIFReceivedFields(const aQso: ContestExchange): string;
var
   isMember: boolean;
   serial: integer;
begin
   Result := inherited EmitADIFReceivedFields(aQso);
   PCCReceivedMember(aQso, isMember, serial);
   if isMember then
      begin
      Result := Result + EmitADIFField('APP_TR4W_RCVD_IS_CLUB_MEMBER', 'Y');
      end;
end;

procedure TContestPCC.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                      const aSession: TADIFImportSession;
                                      var aExch: ContestExchange);
var
   index: integer;
   word: string;
   lastWord: string;
   rest: string;
   value: integer;
   code: integer;
begin
   inherited ApplyADIFImport(aTemps, aSession, aExch);
   if aExch.RcvdIsClubMember then
      begin
      Exit;
      end;
   (* Only a text every word of which the PCC accepts -- an SRX_STRING of
      anything else is no member's mark. *)
   index := 1;
   while NextExchangeWord(aTemps.SRX_String, index, word) do
      begin
      if not IsPCCExchangeWord(word) then
         begin
         Exit;
         end;
      end;
   if not TakePCCMemberMark(aTemps.SRX_String, rest) then
      begin
      Exit;
      end;
   aExch.RcvdIsClubMember := True;
   (* The serial is the LAST word left (the RST comes first), and only when
      the record gave none (no SRX). *)
   if aExch.NumberReceived <= 0 then
      begin
      (* The LAST word of what is left, read the way every word above was
         (NextExchangeWord): LastDelimiter would narrow its string. *)
      word := '';
      index := 1;
      while NextExchangeWord(rest, index, lastWord) do
         begin
         word := lastWord;
         end;
      if (word <> '') and StringIsAllNumbers(word) then
         begin
         ValChecked(word, value, code);
         if code = 0 then
            begin
            aExch.NumberReceived := value;
            end;
         end;
      end;
end;

function TContestPCC.CountsAsMultiplier(const aQso: ContestExchange;
                                        aKind: RemainingMultiplierType): boolean;
begin
   Result := not ((aKind = rmPrefix) and (aQso.QTH.CountryID = Station.MyCountry));
end;

function TContestPCC.MayBeACallsign(const aWord: string): boolean;
begin
   Result := not ((Length(aWord) = 3) and (aWord[2] = '/'));
end;

function TContestPCC.RefusesCallFromExchangeWord(const aWord: string;
                                                 aIsDomesticQTH: TDomesticQTHTest;
                                                 out aMessage: string): boolean;
var
   rest: string;
begin
   aMessage := '';
   (* A word with the mark glued on whose part before it is a number in CW --
      TakePCCMemberMark's own cut, so the two agree on what the mark is. *)
   Result := (Pos(' ', Trim(aWord)) = 0) and
             TakePCCMemberMark(aWord, rest) and
             (rest <> '') and
             IsCWCutNumberWord(rest);
   if Result then
      begin
      aMessage := UnicodeFormat(SExchangeCallOrExchange, [aWord, rest + ' M']);
      end;
end;

procedure TContestPCC.CalculateQSOPoints(var aQso: ContestExchange);
var
   isMember: boolean;
   serial: integer;
begin
   if aQso.QTH.CountryID <> Station.MyCountry then
      begin
      aQso.QSOPoints := 2;
      end
   else
      begin
      aQso.QSOPoints := 1;
      end;

   (* "found 'M' in recvd nr?" -- the member's mark, from its field, or the
      older row's QTHString (PCCReceivedMember holds D7's test). *)
   PCCReceivedMember(aQso, isMember, serial);
   if isMember then
      begin
      (* Station.MyState is the session's SENT state -- the member number
         DescribeSession states, or ''. *)
      if IsMemberNumber(Station.MyState) then
         begin
         inc(aQso.QSOPoints, 6);
         end
      else
         begin
         inc(aQso.QSOPoints, 2);
         end;
      end;
end;

class function TContestPCC.IsMemberNumber(const aNumber: string): boolean;
begin
   Result := StringIsAllNumbers(Trim(aNumber));
end;

function TContestPCC.MyStateIsASubdivision(const aMyState: string): boolean;
begin
   Result := not IsMemberNumber(aMyState);
end;

function TContestPCC.ADIFMySpecialInterest(const aFacts: TQsoMyFacts;
                                           out aSig, aSigInfo: string): boolean;
begin
   aSig := '';
   aSigInfo := ClubMemberNumberOfFacts(Self, aFacts);
   Result := IsMemberNumber(aSigInfo);
   if Result then
      begin
      aSig := 'PCC';
      end
   else
      begin
      aSigInfo := '';
      end;
end;

function TContestPCC.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                             const aQso: ContestExchange;
                                             const aCtx: TCabrilloQSOContext): string;
begin
   (* The serial, '/M' for a member -- the member number itself is not sent
      in the log. *)
   if IsMemberNumber(SentClubMemberNumber(aMy)) then
      begin
      Result := Format('%-4s %3.4u/M   ', [aCtx.RSTSent, aQso.NumberSent]);  (* n4af 4.43.12 *)
      end
   else
      begin
      Result := Format('%-4s %3.4u   ', [aCtx.RSTSent, aQso.NumberSent]);  (* n4af 4.43.12 *)
      end;
end;

function TContestPCC.GetADIFSentExchange(const aMy: TMyStationExchange;
                                         const aQso: ContestExchange): string;
begin
   if IsMemberNumber(SentClubMemberNumber(aMy)) then
      begin
      Result := Format('%-4d %03u/M   ', [aQso.RSTSent, aQso.NumberSent]);
      end
   else
      begin
      Result := Format('%-4d %03u   ', [aQso.RSTSent, aQso.NumberSent]);
      end;
end;

procedure TContestPCC.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   if IsMemberNumber(SentClubMemberNumber(aSent.My)) then
      begin
      aSent.Add(sepSerial, UnicodeFormat('%.3d/M', [aSent.Qso.NumberSent]));
      end
   else
      begin
      aSent.Serial;
      end;
end;

function TContestPCC.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                 const aQso: ContestExchange;
                                                 const aCtx: TCabrilloQSOContext): string;
begin
   (* An older row (its mark in QTHString, see the header) writes exactly what
      it wrote; a row since log schema 17 has no QTH, so the helper writes RST
      and serial, and a member's mark follows the serial as the sponsor's
      Cabrillo wants it ("599 001M", rule 7). *)
   Result := CabrilloReceivedRSTQTHOrQSONumber(aMy, aQso, aCtx);
   if (aQso.QTHString = '') and aQso.RcvdIsClubMember then
      begin
      Result := Result + 'M';
      end;
end;

function TContestPCC.GetDisplayName: string;
begin
   (* The contest's human name: WA7BNM, accepted (design Q53,
      docs/Q53_CONTEST_NAMES.csv). *)
   Result := 'PRO CW Contest';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row PCC: status candidate; rules
   https://proradiocontestclub.com/PCC%20Rules.html; rules year 2026/2027.
   CANDIDATE: date from a calendar, not yet checked against the sponsor's
   rules. *)
function TContestPCC.GetSchedule: string;
begin
   Result := '1st Saturday of December at 16:00 UTC for 24h';
end;

function TContestPCC.GetCabrilloName: string;
begin
   (* The row's CABName is blank; this is the enum's spelling it resolves
      to. *)
   Result := 'PCC';
end;

function TContestPCC.GetADIFContestId: string;
begin
   (* The row's ADIFName is blank; export writes the enum's spelling, and
      import matches it (M1). *)
   Result := 'PCC';
end;

function TContestPCC.GetWA7BNMId: integer;
begin
   (* WA7BNM's ref, accepted by NY4I with its name (design Q53). *)
   Result := 266;
end;

function TContestPCC.GetQRZRUId: integer;
begin
   Result := 35;
end;

function TContestPCC.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestPCC.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestPCC.GetFriendlyName: string;
begin
   (* The display name above -- design Q53. *)
   Result := 'PRO CW Contest';
end;

function TContestPCC.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NoInitialExchange;
end;

function TContestPCC.GetExchangeKind: ExchangeType;
begin
   Result := RSTAndQSONumberOrDomesticQTHExchange;
end;

function TContestPCC.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   (* RST AND SERIAL since log schema 17: the member's mark is its own field
      (RcvdIsClubMember), so the QSO carries no QTH. *)
   Result := ExchangeFieldsRSTQSONumber;
end;

function TContestPCC.ParseReceivedExchangeFormat(const aText: string;
                                                 aParsers: TExchangeParsers;
                                                 var aExch: ContestExchange): boolean;
begin
   (* RST AND SERIAL, ALWAYS, since log schema 17 (2026-12-16). Before it,
      letters were a QTH and digits alone a serial, so 599 001 (RST and
      serial, the sponsor's non-member form) was refused and a member's 001M
      was stored as a QTH. ParseReceivedExchange takes the mark off before
      this is asked. *)
   Result := aParsers.ParseRSTQSONumber(aText, aExch);
end;

procedure TContestPCC.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteRSTStateOrQSONumber;
end;

function TContestPCC.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand];
end;

function TContestPCC.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* SET-UP -- FCONTEST.FoundContest's arm for this contest, moved here as
   it stood (M7a, 2026-10-02). See TContestBase.DescribeSession: this
   writes no global and reads only aStation. *)
procedure TContestPCC.DescribeSession(const aStation: TStationContext;
                                      aSession: TSessionDefaults);
begin
   aSession.ExchangeMemoryEnable := False;
   aSession.InitialExchangeOverwrite := True;
   (* WHAT GOES IN MY STATE'S PLACE (2026-12-10): the member number stated for
      this contest -- MY MEMBER NO, or MY STATE in a database made before it
      -- else '', so the everyday MY STATE is never sent in the serial's place
      (the CW messages, the CQ exchange, the mobile bonus all read it). *)
   aSession.SentState := StationClubMemberNumber(aStation);
end;

(* THE CQ EXCHANGE THIS CONTEST OFFERS WHEN THE OPERATOR HAS NONE --
   LogCfg.tSetupExchangeNumbers' arm for it, moved here at M7a. See
   TContestBase.CQExchangeDefault. *)
function TContestPCC.CQExchangeDefault(const aStation: TStationContext): string;
begin
   if aStation.MyState <> '' then
      begin
      Result := ' 5NN # ' + aStation.MyState;
      end
   else
      begin
      Result := ' 5NN #';
      end;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for ARKTIKA_SPRING.
   The same steps on ticking the box stood for ARKTIKA_SPRING.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestPCC.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.OfferIAmIn(TC_ARKTIKACLUB);
   (* The row names what it holds (issue 51); the command queued is MY
      MEMBER NO since 2026-12-10 (it was MY STATE). *)
   aPrompts.AskFieldWithCommentAndLabelWhenInside(TC_ENTERYOURMEMBERSHIPNUMBER,
                                                  ncfMyMemberNo,
                                                  SNewContestMemberNumberLabel);
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`Prefix`) until the kind was deleted. *)
function TContestPCC.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   The CTY prefix of every QSO -- SetPrefix's `Prefix` arm. *)
function TContestPCC.PrefixMultiplierKey(const aQso: ContestExchange;
                                         out aKey: PrefixMultiplierString): boolean;
begin
   aKey := aQso.QTH.Prefix;
   Result := True;
end;

(* THE LOG GRID'S COLUMNS -- NY4I, 2026-12-15: every contest states them; the
   base has no answer. The set is what its received exchange carries and the
   multipliers it counts. No QTH since log schema 17: the member's mark is
   its own field, shown after the received number. *)
function TContestPCC.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColPrefixMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). The club member's mark (M or /M) the PCC scores (RcvdIsClubMember, log schema 17). *)
function TContestPCC.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvClubMember];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- NY4I, 2026-12-15: every contest
   states it; the base has no answer. CW: the PRO CW Contest. *)
function TContestPCC.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(PCC, TContestPCC);

end.
