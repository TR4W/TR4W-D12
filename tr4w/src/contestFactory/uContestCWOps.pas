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

(* THE CWOPS TEST (CWT).

  The ContestsArray row this class states, verbatim:

   Email: '';  DF: '';  WA7BNM: 498;  QRZRUID: 0;
   Pxm: CallSignPrefix;  ZnM: NoZoneMults;  AIE: NameQTHInitialExchange;  DM: NoDomesticMults;  P: 0;
   AE: NameAndDomesticOrDXQTHExchange;  XM: NoDXMults;  QP: OnePointPerQSO;
   ADIFName: 'CWOPS-CWT';  CABName: '';  FriendlyName: 'CWops Test (CWT)'

  THE CABRILLO CONTEST: NAME IS WA7BNM'S CW-OPS SINCE 2026-10-19 (see
  GetCabrilloName), not the enum's spelling the paragraph below
  describes.

  Blank CABName resolve to the enum's spelling, 'CWOPS'.

  WHY IT HAS A CLASS NOW. M5a (2026-10-01) moved ADIF import interpretation
  onto the contest, and this contest's rule was an arm of a `case ceContest`
  in the main unit -- which a base may never contain. A class to hold that
  rule needed the whole row and the scoring arm with it, because registering a
  class makes the class this contest's scorer too. Both are transcribed
  exactly; Test_MovedRowValuesStillMatchTheArray holds the row, and the
  contest matrix the scoring and the export -- every line of its record but
  `contest.class` is unchanged, which is the proof. EXCHANGE PARSING (M5b) and
  set-up (M7) are not moved.

  SCORING IS OnePointPerQSO, stated through the FixedModePoints helper:

      OnePointPerQSO: RXData.QSOPoints := 1;

  ITS IMPORT: the exchange is a name and a member number or state. The legacy
  arm copied a number in the QTH into Age; the CWT has no age, and since #486
  (NY4I, 2026-12-20) the member number is its own field, TenTenNum
  (rcvd_member_no), on entry, import and export alike. *)
unit uContestCWOps;

{$I tr4w.inc}

interface

uses
   (* tCategoryMode -- DefaultCategoryMode. FIRST, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC, uContestBase,
   (* TCallHistoryFields, chf... -- CallHistoryFields. *)
   uCallHistory;

type
   TContestCWOps = class(TContestBase)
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
      (* THE QTH SLOT HOLDS A STATE OR PROVINCE OR A DX PREFIX, NEVER A CITY
         (NY4I, 2026-12-17), so the ADIF QTH is never written -- see
         ADIFReceivedQTHFields. A member number is TenTenNum since #486. *)
      function ADIFReceivedQTHFields(const aQso: ContestExchange): string; override;
      function ADIFWorkedStationState(const aQso: ContestExchange): string; override;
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
      (* THE RECEIVED EXCHANGE'S RULE -- the sponsor's words and NY4I's
         rulings (2026-12-16) at the body. Live entry only: an import is
         not refused by it. *)
      function ParseReceivedExchange(const aText: string;
                                     const aSession: TReceivedExchangeSession;
                                     var aExch: ContestExchange;
                                     out aErrorMessage: string): boolean; override;
   public
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
      (* THE MEMBER NUMBER'S ADIF TAG, from its own field (#486) -- see the
         body. *)
      function EmitADIFReceivedFields(const aQso: ContestExchange): string; override;
   public
      (* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's, moved here at
         M9a. See TContestBase.DescribeNewContestPrompts. *)
      procedure DescribeNewContestPrompts(aPrompts: TNewContestPrompts); override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A PREFIX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasPrefixMultiplier (M11 S3 part 2). *)
      function HasPrefixMultiplier: boolean; override;
      (* THE PREFIX MULTIPLIER -- see TContestBase.PrefixMultiplierKey
         (M11 S3). *)
      function PrefixMultiplierKey(const aQso: ContestExchange;
                                   out aKey: PrefixMultiplierString): boolean; override;
      (* THE LOG'S NAME CARRIES THE SESSION'S START -- see
         TContestBase.LogNameSessionStart: four sessions a week, two of them
         on one UTC date (Thursday 03:00 and 07:00). *)
      function LogNameSessionStart(const aNowUTC: TDateTime;
                                   out aStartUTC: TDateTime): boolean; override;
   protected
      (* THE TOTALS GRID'S MULTIPLIER ROW SAYS CALLS -- see
         TContestBase.GetTotalsDisplay. The CWT's rule (NY4I, 2026-12-17, from
         the sponsor's scoring text): "1 point per QSO (work a station once per
         band only) and multiply total points by the number of unique callsigns
         worked". The multiplier is the worked callsign, so the row said
         'Prefixes' for want of a statement. A LABEL ONLY. *)
      function GetTotalsDisplay: TTotalsDisplay; override;
   public
      (* WHAT THE EXCHANGE CARRIES -- see TContestBase.ExchangeCarriesDomesticQTH
         and its neighbours (M11 S9d). *)
      function ExchangeCarriesDomesticQTH: boolean; override;
   public
      (* WHAT THE CALL HISTORY FILE PREFILLS --
         NAME THEN MEMBER NUMBER OR STATE -- the site file CWOPS carries Call, Name, Exch1,
         UserText (read 2026-11-20, 85.1% of rows carry both); the log remembers
         the Name, a blank, the QTH.
         See TContestBase.CallHistoryFields. *)
      function CallHistoryFields: TCallHistoryFields; override;

      (* THE SITE'S FILE STEM, typed here: it is not the Cabrillo name
         for every contest. See TContestBase.CallHistorySiteName. *)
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
   uContestTimeLeft,        (* TryNextSessionStart *)
   uExchangeFields,
   uCabrilloExchange,
   uADIFExchange,
   Classes,
   SysUtils, uContestRegistry, uContestFixedPoints,
   uTR4WStrings,
   uAppStrings,      (* SNewContestQTHOrMemberLabel, SExchangeCWT... *)
   uCanonicalExchange,
   (* NextExchangeWord -- the exchange's words. *)
   uDomesticKey,
   (* IsStateOrProvinceOfCallsCountry -- the US and Canadian tables. *)
   uADIF,
   (* MaritimeMobileStation. *)
   uCallSignRoutines;

(* THE RECEIVED EXCHANGE -- the sponsor (quoted by NY4I, 2026-12-16): "Call
   CQ CWT. Exchange: just send your First Name and CWops member number.
   Non-members will send First Name, and State, Province, or DX Country
   prefix." NY4I's rulings the same day:

     * KIND-BASED, NOT POSITIONAL: a word of digits is a member number; a
       state, a province or the DX prefix is the location; the other word is
       the name, in any order.
     * A NON-MEMBER'S LOCATION IS REQUIRED. A DX station that sends only its
       name has its country prefix IMPLIED FROM THE CALL (G3EDG: G) and LOGGED
       as the location. A W or VE station that sends only its name is
       REFUSED: its state or province cannot be worked out from the call.
     * A LOCATION THE OPERATOR ENTERS replaces the inferred one and must be
       valid; bad data is refused, never taken.
     * Refused when no word can be the location or member number.
     * TWO WORDS THAT COULD BOTH BE THE LOCATION are read NAME FIRST, the
       sponsor's order (NY4I, later the same day: "If you have an ambiguity
       such as AL MA, then we revert back to the normal order ... AL MA is Al
       in Mass."): AL MA is Al in MA, MA AL is a name MA in AL, AL DL from a
       DL call is Al in DL. A third letter word is refused as improper.

   DECIDED HERE, from the sponsor text ("just send your First Name and CWops
   member number"; non-members send a location): a member sends ONE of the
   two, so a member number AND a location is refused, as is no name. A
   second member number replaces the first (the engine's correction
   convention, as the format's own parse read a third number). *)

(* THE DX PREFIX a DX station sends: its CTY country's id, as the party base's
   DXStationPrefix reads it (a lowercase tail cut at the '/': 'E5/s' is sent
   as E5), but with a CQ-list '*' taken off ('*IT9' is IT9) -- the CWT counts
   no country, so the list the call was looked up on decides nothing. '' for
   the USA, Canada, Hawaii and Alaska (they send a state or province), a
   maritime mobile and a call CTY.DAT did not place: nothing can be implied
   for those. Its own copy, because that rule differs from the party's. *)
function CWTDXPrefix(const aQso: ContestExchange): string;
var
   country: string;
begin
   Result := '';
   country := CountryIDAsSent(string(aQso.QTH.CountryID));
   if (country = '')    or
      (country = 'K')   or
      (country = 'VE')  or
      (country = 'KH6') or
      (country = 'KL')  or
      MaritimeMobileStation(string(aQso.Callsign)) then
      begin
      Exit;
      end;
   Result := UpperCase(country);
end;

(* CAN aWord (upper case) BE THE LOCATION? A US state (with DC, AK and HI) or
   a Canadian province or territory FROM ANY CALL -- the country follows the
   call, and a KP4 call living in Florida sends FL (the party base's
   precedent) -- or the worked call's own DX prefix. *)
function IsCWTLocation(const aWord: string; const aDXPrefix: string): boolean;
begin
   Result := IsStateOrProvinceOfCallsCountry('K', aWord)  or
             IsStateOrProvinceOfCallsCountry('VE', aWord) or
             ((aDXPrefix <> '') and (aWord = aDXPrefix));
end;

(* A MEMBER NUMBER: one or more digits and nothing else. *)
function IsCWTMemberNumber(const aWord: string): boolean;
var
   i: integer;
begin
   Result := aWord <> '';
   for i := 1 to Length(aWord) do
      begin
      if (aWord[i] < '0') or (aWord[i] > '9') then
         begin
         Result := False;
         Break;
         end;
      end;
end;

function TContestCWOps.ParseReceivedExchange(const aText: string;
                                             const aSession: TReceivedExchangeSession;
                                             var aExch: ContestExchange;
                                             out aErrorMessage: string): boolean;
var
   index: integer;
   word: string;
   dxPrefix: string;
   member: string;
   letterWords: TStringList;
   locationCount: integer;
   locationWord: string;
   name: string;
   value: string;
   k: integer;
   (* The member number as read, $FFFF for a non-member. System.Word: the
      local `word` above hides the type's bare name. *)
   memberNumber: System.Word;
begin
   Result := False;
   aErrorMessage := '';
   dxPrefix := CWTDXPrefix(aExch);
   member := '';
   memberNumber := $FFFF;
   letterWords := TStringList.Create;
   try
      index := 1;
      while NextExchangeWord(aText, index, word) do
         begin
         word := UpperCase(word);
         if IsCWTMemberNumber(word) then
            begin
            (* A MEMBER NUMBER; a second one is a correction. *)
            member := word;
            end
         else
            begin
            (* TStringList holds AnsiStrings here; a name, a state or a
               prefix is plain ASCII, so the cast loses nothing. *)
            letterWords.Add(AnsiString(word));
            end;
         end;

      locationCount := 0;
      locationWord := '';
      for k := 0 to letterWords.Count - 1 do
         begin
         if IsCWTLocation(letterWords[k], dxPrefix) then
            begin
            Inc(locationCount);
            if locationWord = '' then
               begin
               locationWord := letterWords[k];
               end;
            end;
         end;

      name := '';
      value := '';
      if member <> '' then
         begin
         (* A MEMBER: one word beside the number, and it is the name -- even
            a word that could be a state (Al, member 1234). *)
         if letterWords.Count = 0 then
            begin
            aErrorMessage := SExchangeCWTNeedsLocationOrMember;
            Exit;
            end;
         if letterWords.Count > 1 then
            begin
            if locationCount > 0 then
               begin
               RefuseReceivedWord(aSession, locationWord, SExchangeCWTMemberOrLocation,
                                  aErrorMessage);
               end
            else
               begin
               RefuseReceivedWord(aSession, letterWords[1],
                                  UnicodeFormat(SExchangeImproperCWTWord, [letterWords[1]]),
                                  aErrorMessage);
               end;
            Exit;
            end;
         (* THE NUMBER MUST FIT THE MEMBER-NUMBER FIELD (#486): 1..65534.
            CWops numbers members from 1, so 0 is none, and a number the
            field cannot hold is refused, never cut -- the same words as any
            other word that is no member number. *)
         if not TryMemberNumberOfText(member, memberNumber) then
            begin
            RefuseReceivedWord(aSession, member,
                               UnicodeFormat(SExchangeImproperCWTWord, [member]),
                               aErrorMessage);
            Exit;
            end;
         name := letterWords[0];
         value := member;
         end
      else if letterWords.Count = 0 then
         begin
         (* Nothing at all -- live entry's gate stops a blank exchange first,
            but a caller handing the text straight in may not. *)
         aErrorMessage := SExchangeCWTNeedsLocationOrMember;
         Exit;
         end
      else if letterWords.Count = 1 then
         begin
         (* THE NAME ALONE: a DX station's prefix is implied from its call;
            anyone else's location cannot be. *)
         if dxPrefix = '' then
            begin
            aErrorMessage := SExchangeCWTNeedsLocationOrMember;
            Exit;
            end;
         name := letterWords[0];
         value := dxPrefix;
         end
      else
         begin
         (* A NON-MEMBER: one name and one location. *)
         if locationCount > 1 then
            begin
            (* TWO WORDS THAT COULD BOTH BE THE LOCATION ARE READ IN THE
               SPONSOR'S ORDER, NAME FIRST (NY4I, 2026-12-16: "If you have an
               ambiguity such as AL MA, then we revert back to the normal
               order ... AL MA is Al in Mass."): the first word is the name,
               the second the location, and a third is neither. *)
            if letterWords.Count > 2 then
               begin
               RefuseReceivedWord(aSession, letterWords[2],
                                  UnicodeFormat(SExchangeImproperCWTWord, [letterWords[2]]),
                                  aErrorMessage);
               Exit;
               end;
            name := letterWords[0];
            value := letterWords[1];
            end
         else
            begin
            if locationCount = 0 then
               begin
               (* Name first: the word after the name is the one that is not a
                  location. *)
               RefuseReceivedWord(aSession, letterWords[1],
                                  UnicodeFormat(SExchangeImproperCWTWord, [letterWords[1]]),
                                  aErrorMessage);
               Exit;
               end;
            (* EXACTLY ONE WORD CAN BE THE LOCATION, so the order does not
               matter: the first word that is not the location is the name; a
               second such word is neither, and is refused. *)
            for k := 0 to letterWords.Count - 1 do
               begin
               if letterWords[k] <> locationWord then
                  begin
                  if name = '' then
                     begin
                     name := letterWords[k];
                     end
                  else
                     begin
                     RefuseReceivedWord(aSession, letterWords[k],
                                        UnicodeFormat(SExchangeImproperCWTWord, [letterWords[k]]),
                                        aErrorMessage);
                     Exit;
                     end;
                  end;
               end;
            value := locationWord;
            end;
         end;
   finally
      letterWords.Free;
   end;

   (* THE FORMAT'S OWN PARSE, of the exchange as the rule read it -- the name
      first -- so Name, QTHString and anything else the format fills are
      filled as they always were, and an inferred prefix is LOGGED and
      exported as the location (the Cabrillo column reads QTHString: the CWT
      counts no domestic multiplier). *)
   Result := inherited ParseReceivedExchange(name + ' ' + value, aSession, aExch, aErrorMessage);

   (* THE MEMBER NUMBER IS ITS OWN FIELD (#486, NY4I 2026-12-20): a member's
      QSO holds the number in TenTenNum (rcvd_member_no) and NO location; a
      non-member's holds its location and no number. Written from the rule's
      own reading, never from what the format parse left. *)
   if Result then
      begin
      aExch.TenTenNum := memberNumber;
      if memberNumber <> $FFFF then
         begin
         aExch.QTHString := '';
         end;
      end;
end;

procedure TContestCWOps.CalculateQSOPoints(var aQso: ContestExchange);
begin
   aQso.QSOPoints := FixedModePoints(aQso.Mode, 1, 1, 1);
end;

procedure TContestCWOps.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                        const aSession: TADIFImportSession;
                                        var aExch: ContestExchange);
var
   lastBlank: integer;
   lastWord: string;
   exchText: string;
   slot: string;
   number: Word;
   index: integer;
   token: string;
begin
   (* OUR OWN EXPORT WRITES NO QTH TAG (ADIFReceivedQTHFields), so the slot
      comes back from the exchange: SRX_STRING is 'NAME SLOT', and its last
      word is what was logged -- a member number, a state or province, a DX
      prefix. A QTH tag from another logger (or from a TR4W export made
      before 2026-12-17) wins. *)
   if aExch.QTHString = '' then
      begin
      exchText := Trim(string(aExch.ExchString));
      (* A MEMBER NUMBER ANYWHERE IN IT (#486): SRX_STRING is the exchange as
         typed, and typed entry takes the number in either order ('1234
         TOM'), the last one winning. *)
      index := 1;
      while NextExchangeWord(exchText, index, token) do
         begin
         if TryMemberNumberOfText(token, number) then
            begin
            aExch.TenTenNum := number;
            end;
         end;
      if ReceivedFieldsHeld(aExch).TenTenNum then
         begin
         Exit;
         end;
      lastBlank := Length(exchText);
      while (lastBlank > 0) and (exchText[lastBlank] <> ' ') do
         begin
         Dec(lastBlank);
         end;
      if lastBlank > 0 then
         begin
         lastWord := Copy(exchText, lastBlank + 1, MaxInt);
         aExch.QTHString := ShortString(lastWord);
         end;
      end;

   (* A SLOT OF DIGITS IS THE MEMBER NUMBER (#486): it goes to its own field
      and leaves the QTH empty, as typed entry leaves it. Digits the field
      cannot hold (0, 65535 and over) stay in the QTH as received -- an
      import keeps what the file says rather than drop it. The legacy arm
      also copied the digits into Age; the CWT has no age (NY4I, #486). *)
   slot := Trim(string(aExch.QTHString));
   if TryMemberNumberOfText(slot, number) then
      begin
      aExch.TenTenNum := number;
      aExch.QTHString := '';
      end;
end;

(* A MEMBER'S QSO WRITES ITS NUMBER FIRST, where the QTH slot's tag stood
   before #486 moved the number out of QTHString (so the tag order of the
   record is unchanged), then the base's declared fields. *)
function TContestCWOps.EmitADIFReceivedFields(const aQso: ContestExchange): string;
var
   member: string;
begin
   member := ReceivedMemberNumberText(aQso);
   if member <> '' then
      begin
      Result := EmitADIFField('APP_TR4W_CWOPS_MEMBER', member);
      end
   else
      begin
      Result := '';
      end;
   Result := Result + inherited EmitADIFReceivedFields(aQso);
end;

(* ADIF's QTH is a city and nothing here is one. A member number is its own
   field since #486 and goes to the application field (ADIF names it
   APP_PROGRAMID_FIELDNAME) in EmitADIFReceivedFields; a state or province
   goes to STATE (ADIFWorkedStationState); a DX prefix is the callsign's own
   country, which DXCC already says, and PFX is the WPX prefix by the spec. *)
function TContestCWOps.ADIFReceivedQTHFields(const aQso: ContestExchange): string;
begin
   Result := '';
end;

function TContestCWOps.ADIFWorkedStationState(const aQso: ContestExchange): string;
begin
   (* A member sends no location; a slot of digits (a row written before
      #486) is no state either. *)
   if (ReceivedMemberNumberText(aQso) <> '') or
      IsCWTMemberNumber(Trim(string(aQso.QTHString))) then
      begin
      Result := '';
      Exit;
      end;
   (* Only a code ADIF allows for the call's own country (ARRL sections and
      the like are not states). *)
   Result := ADIFStateOfPartyQSO('', aQso);
end;

function TContestCWOps.GetDisplayName: string;
begin
   Result := 'CWops Test (CWT)';
end;

(* WHEN IT RUNS -- Q99 (docs/CONTEST_SCHEDULES.csv, applied 2026-11-16). CSV
   row CWOPS: status candidate; rules none recorded; rules year none
   recorded. CANDIDATE: date from a calendar, not yet checked against the
   sponsor's rules. *)
function TContestCWOps.GetSchedule: string;
begin
   Result := 'every Wednesday at 13:00 UTC for 1h; ' +
             'every Wednesday at 19:00 UTC for 1h; ' +
             'every Thursday at 03:00 UTC for 1h; ' +
             'every Thursday at 07:00 UTC for 1h';
end;

function TContestCWOps.GetCabrilloName: string;
begin
   (* WA7BNM's Cabrillo name (WA7BNM 498), NY4I 2026-10-19: "do the
      cabrillo renames". TR4W wrote 'CWOPS', which the sponsor's log robot
      accepted neither as the name nor as an alias
      (docs/UDC_CROSSWALK_FINDINGS.md). Only the Cabrillo CONTEST: line
      (and the UDP <contestname>) moves: the id, the ADIF id and the
      display names are their own literals. TR4W reads no Cabrillo
      CONTEST: value back, so the old name needs no read alias. *)
   Result := 'CW-OPS';
end;

function TContestCWOps.GetADIFContestId: string;
begin
   Result := 'CWOPS-CWT';
end;

function TContestCWOps.GetWA7BNMId: integer;
begin
   Result := 498;
end;

function TContestCWOps.GetQRZRUId: integer;
begin
   Result := 0;
end;

function TContestCWOps.GetSubmissionEmail: string;
begin
   Result := '';
end;

function TContestCWOps.GetDomesticFileName: string;
begin
   Result := '';
end;

function TContestCWOps.GetFriendlyName: string;
begin
   Result := 'CWops Test (CWT)';
end;

function TContestCWOps.GetInitialExchangeKind: InitialExchangeType;
begin
   Result := NameQTHInitialExchange;
end;

function TContestCWOps.GetExchangeKind: ExchangeType;
begin
   Result := NameAndDomesticOrDXQTHExchange;
end;

function TContestCWOps.GetReceivedExchangeFields: ExchangeInformationRecord;
begin
   Result := ExchangeFieldsNameQTH;
end;

function TContestCWOps.ParseReceivedExchangeFormat(const aText: string;
                                                   aParsers: TExchangeParsers;
                                                   var aExch: ContestExchange): boolean;
begin
   Result := aParsers.ParseNameAndDomesticOrDXQTH(aText, aExch);
end;

procedure TContestCWOps.WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters);
begin
   aMessages.WriteNameAndState;
end;

function TContestCWOps.ExchangeCarriesDomesticQTH: boolean;
begin
   Result := True;
end;

function TContestCWOps.GetADIFSentExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange): string;
begin
   Result := ADIFSentNameState(aMy, aQso);
end;

procedure TContestCWOps.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.Name;
   aSent.State;
end;

function TContestCWOps.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                               const aQso: ContestExchange;
                                               const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentNameState(aMy, aQso, aCtx);
end;

(* THE NAME, THEN THE MEMBER NUMBER OR THE LOCATION, in the one column the
   CWT's Cabrillo has always had (#486: the number moved to its own field, the
   bytes did not move). The exporter's HisQTH is the location (QTHString); a
   member's QSO holds none and prints its number there instead. *)
function TContestCWOps.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                   const aQso: ContestExchange;
                                                   const aCtx: TCabrilloQSOContext): string;
var
   ctx: TCabrilloQSOContext;
   member: string;
begin
   ctx := aCtx;
   member := ReceivedMemberNumberText(aQso);
   if member <> '' then
      begin
      ctx.HisQTH := member;
      end;
   Result := CabrilloReceivedNameQTH(aMy, aQso, ctx);
end;

function TContestCWOps.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfRTCCapable];
end;

function TContestCWOps.GetIsUSQSOParty: boolean;
begin
   (* P: 0 -- not a US state QSO party. *)
   Result := False;
end;

(* THE NEW CONTEST DIALOG'S PROMPTS -- uNewContest's two
   `case SelectedContest of` arms for this contest, moved here as they
   stood (M9a, 2026-10-02): the steps on CHOOSING the contest, then the
   ones on ticking its "I am in" box. See
   TContestBase.DescribeNewContestPrompts.
   The same steps on choosing stood for LQP, NCCCSPRINT.
   Each contest holds its own copy (design 1.4), so a sponsor
   changing one changes one. *)
procedure TContestCWOps.DescribeNewContestPrompts(aPrompts: TNewContestPrompts);
begin
   aPrompts.AskField(ncfMyName);
   (* The QTH or member number is kept in MY STATE, but the row names what
      it holds (2026-11-11) -- it read MY STATE beside a prompt asking for a
      member number. *)
   aPrompts.AskFieldWithCommentAndLabel(TC_ENTERYOURNAMEANDQTH, ncfMyState,
                                        SNewContestQTHOrMemberLabel);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the name, then the member
   number or QTH -- the number from its own field since #486, the location
   from QTHString. See TContestBase.CanonicalReceivedExchange; the caller
   collapses the whitespace. *)
function TContestCWOps.CanonicalReceivedExchange(const aQso: ContestExchange): string;
var
   slot: string;
begin
   slot := ReceivedMemberNumberText(aQso);
   if slot = '' then
      begin
      slot := Trim(string(aQso.QTHString));
      end;
   Result := Trim(string(aQso.Name)) + ' ' + slot;
end;

(* A PREFIX MULTIPLIER AT EVERY STATION -- M11 S3 part 2, 2026-10-14:
   the trait this class stated (`CallSignPrefix`) until the kind was deleted. *)
function TContestCWOps.HasPrefixMultiplier: boolean;
begin
   Result := True;
end;

(* THE PREFIX MULTIPLIER KEY -- M11 S3, 2026-10-14, moved from
   LOGEDIT.SetPrefix.
   The worked callsign itself, cut to the field's six characters --
   SetPrefix's `CallSignPrefix` arm. *)
function TContestCWOps.PrefixMultiplierKey(const aQso: ContestExchange;
                                           out aKey: PrefixMultiplierString): boolean;
begin
   aKey := aQso.Callsign;
   Result := True;
end;

function TContestCWOps.LogNameSessionStart(const aNowUTC: TDateTime;
                                           out aStartUTC: TDateTime): boolean;
begin
   Result := TryNextSessionStart(Schedule, aNowUTC, aStartUTC);
end;

function TContestCWOps.GetTotalsDisplay: TTotalsDisplay;
begin
   Result := inherited GetTotalsDisplay;
   Result.PrefixMultsCaption := STotalsCallsignMults;
   Result.PrefixMultsCaptionCW := 'CW Calls';
   Result.PrefixMultsCaptionPhone := 'Ph Calls';
end;

function TContestCWOps.CallHistoryFields: TCallHistoryFields;
begin
   Result := CallHistoryFieldList([chfName, chfExch1]);
end;

function TContestCWOps.CallHistorySiteName: string;
begin
   Result := 'CWOPS';
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the name and the member number or QTH. No
   prefix column: the multiplier is the worked call, which the CALLSIGN
   column already shows. *)
function TContestCWOps.LogColumns: TLogColumnSet;
begin
   (* Mem # (issue 486): the member number in its own field, TenTenNum. *)
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColName, logColQTH, logColMemberNumber];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). The member number the CWT exchange carries (TenTenNum, issue 486). *)
function TContestCWOps.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [csvMemberNumber];
end;

(* THE NEW CONTEST DIALOG'S CATEGORY-MODE -- see
   TContestBase.DefaultCategoryMode. CW: the CWops Test is a CW contest. *)
function TContestCWOps.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;

initialization
   RegisterContest(CWOPS, TContestCWOps);

end.
