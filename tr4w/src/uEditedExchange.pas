{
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
}
unit uEditedExchange;
{$I tr4w.inc}

(* CORRECTING THE EXCHANGE OF A LOGGED CONTACT -- issue 580, NY4I, 2026-12-27:
  "by correcting it, I really mean to correct what I copied in the exchange".

  The contest's own parser reads the text (LOGSTUFF.ReadLoggedExchange); this
  unit has no parsing rules. It decides which values of the contact follow:
  the old text and the new one are each read onto a blank record, and only what
  the two readings tell differently is changed.

  THE NEWEST CORRECTION WINS (NY4I, 2026-12-27). A new value typed in the
  exchange replaces the contact's, even one corrected by hand. A word taken out
  of the exchange clears only the value it gave: one corrected by hand since is
  no longer that value, and stays. *)

interface

uses
   VC;

type
   (* What an exchange can give. xfReportSent is one a few parsers read. *)
   TExchangeField = (xfAge, xfChapter, xfCheck, xfClass, xfMemberNumber, xfName,
                     xfNumber, xfQTH, xfPower, xfPrecedence, xfPrefecture,
                     xfRegion, xfReport, xfReportSent, xfClubMember, xfState,
                     xfZone, xfRandomChars, xfWholeText);
   TExchangeFields = set of TExchangeField;

(* CAN THIS CONTACT'S EXCHANGE BE READ? Only in its own contest's session: the
  domestic list and the contest object are that session's. *)
function ExchangeCanBeEdited(const aQso: ContestExchange): boolean;

(* THE EXCHANGE AS IT IS SHOWN FOR CORRECTION: the text as copied; without one,
  the text the contest writes from the logged values, when its parser reads
  that back to the same values; else ''. *)
function ExchangeTextFor(const aQso: ContestExchange): string;

(* WHAT aText GIVES THAT aQso HOLDS: the boxes to gray. A value that disagrees
  with the text, or that the text does not give, is not among them. *)
function FieldsReadFromExchange(const aQso: ContestExchange;
                                const aText: string): TExchangeFields;

(* CORRECT aQso FROM aOldText TO aNewText. False, with aQso as it was and
  aRefusal the reason, when the contest cannot read the new text or it names
  more places than the old one did (a county line is several contacts). *)
function ApplyEditedExchange(var aQso: ContestExchange;
                             const aOldText, aNewText: string;
                             out aRefusal: string): boolean;

(* The values that differ between two records. *)
function ExchangeFieldsThatDiffer(const aBefore, aAfter: ContestExchange): TExchangeFields;

implementation

uses
   SysUtils,
   LCLType,            (* MAXBYTE, MAXWORD -- a record's "none" *)
   LogStuff,           (* ReadLoggedExchange *)
   LogDupe,            (* ClearContestExchange *)
   PostUnit,           (* Contest *)
   uAppStrings,
   uContestBase,
   uContestRegistry,
   uReceivedParks;     (* ReceivedQTHText, QTHFollowsEditedState *)

(* One value as text, '' for none: what two readings are compared by. *)
function FieldText(const aQso: ContestExchange; const aField: TExchangeField): string;

   function NumberText(const aValue, aNone: integer): string;
   begin
      Result := '';
      if aValue <> aNone then
         begin
         Result := IntToStr(aValue);
         end;
   end;

begin
   Result := '';
   case aField of
      xfAge:          Result := NumberText(aQso.Age, 0);
      xfChapter:      Result := string(aQso.Chapter);
      xfCheck:        Result := NumberText(aQso.Check, 0);
      xfClass:        Result := string(aQso.ceClass);
      xfMemberNumber: Result := NumberText(aQso.TenTenNum, MAXWORD);
      xfName:         Result := string(aQso.Name);
      xfNumber:       Result := NumberText(aQso.NumberReceived, -1);
      xfQTH:          Result := string(ReceivedQTHText(aQso));
      xfPower:        Result := string(aQso.Power);
      xfPrecedence:
         begin
         if aQso.Precedence > ' ' then
            begin
            Result := string(aQso.Precedence);
            end;
         end;
      xfPrefecture:   Result := NumberText(aQso.Prefecture, MAXBYTE);
      xfRegion:       Result := NumberText(aQso.RcvdITURegion, 0);
      xfReport:       Result := NumberText(aQso.RSTReceived, 0);
      xfReportSent:   Result := NumberText(aQso.RSTSent, 0);
      xfClubMember:
         begin
         if aQso.RcvdIsClubMember then
            begin
            Result := 'M';
            end;
         end;
      xfState:        Result := string(aQso.DomesticQTH);
      xfZone:
         begin
         (* One box, two meanings: a contest receives a year or a zone. *)
         if aQso.RcvdYearKnown then
            begin
            Result := IntToStr(aQso.RcvdYear);
            end
         else
            begin
            Result := NumberText(aQso.Zone, DUMMYZONE);
            end;
         end;
      xfRandomChars:  Result := string(aQso.RandomCharsReceived);
      xfWholeText:    Result := string(aQso.Kids);
   end;
end;

procedure CopyField(const aFrom: ContestExchange; const aField: TExchangeField;
                    var aTo: ContestExchange);
begin
   case aField of
      xfAge:          aTo.Age := aFrom.Age;
      xfChapter:      aTo.Chapter := aFrom.Chapter;
      xfCheck:        aTo.Check := aFrom.Check;
      xfClass:        aTo.ceClass := aFrom.ceClass;
      xfMemberNumber: aTo.TenTenNum := aFrom.TenTenNum;
      xfName:         aTo.Name := aFrom.Name;
      xfNumber:       aTo.NumberReceived := aFrom.NumberReceived;
      xfQTH:
         begin
         aTo.QTHString := aFrom.QTHString;
         aTo.RcvdParks := aFrom.RcvdParks;
         end;
      xfPower:        aTo.Power := aFrom.Power;
      xfPrecedence:   aTo.Precedence := aFrom.Precedence;
      xfPrefecture:   aTo.Prefecture := aFrom.Prefecture;
      xfRegion:       aTo.RcvdITURegion := aFrom.RcvdITURegion;
      xfReport:       aTo.RSTReceived := aFrom.RSTReceived;
      xfReportSent:   aTo.RSTSent := aFrom.RSTSent;
      xfClubMember:   aTo.RcvdIsClubMember := aFrom.RcvdIsClubMember;
      xfState:
         begin
         (* The multiplier key goes with the place it was made from. *)
         aTo.DomesticQTH := aFrom.DomesticQTH;
         aTo.DomMultQTH := aFrom.DomMultQTH;
         end;
      xfZone:
         begin
         aTo.Zone := aFrom.Zone;
         aTo.RcvdYear := aFrom.RcvdYear;
         aTo.RcvdYearKnown := aFrom.RcvdYearKnown;
         end;
      xfRandomChars:  aTo.RandomCharsReceived := aFrom.RandomCharsReceived;
      xfWholeText:    aTo.Kids := aFrom.Kids;
   end;
end;

function ExchangeFieldsThatDiffer(const aBefore, aAfter: ContestExchange): TExchangeFields;
var
   field: TExchangeField;
begin
   Result := [];
   for field := Low(TExchangeField) to High(TExchangeField) do
      begin
      if FieldText(aBefore, field) <> FieldText(aAfter, field) then
         begin
         Include(Result, field);
         end;
      end;
end;

(* The contact with nothing received yet: what typed entry hands the parser. *)
function BlankContactLike(const aQso: ContestExchange): ContestExchange;
begin
   ClearContestExchange(Result);
   Result.Callsign := aQso.Callsign;
   Result.QTH := aQso.QTH;
   Result.DXQTH := aQso.DXQTH;
   Result.Prefix := aQso.Prefix;
   Result.Band := aQso.Band;
   Result.Mode := aQso.Mode;
   Result.ExtMode := aQso.ExtMode;
   Result.Frequency := aQso.Frequency;
   Result.tSysTime := aQso.tSysTime;
   Result.ceContest := aQso.ceContest;
   Result.NumberSent := aQso.NumberSent;
   Result.RSTReceived := 0;
   Result.RSTSent := 0;
end;

(* aText as the contest reads it for this contact; the blank contact when it
  cannot be read. A report the text does not hold is 0: the parser says which
  words are reports ('559/549', '5NN,US-0663'), not a search of the text. *)
function ReadingOf(const aQso: ContestExchange; const aText: string;
                   out aReading: ContestExchange; out aPlaces: integer;
                   out aRefusal: string): boolean;
begin
   aReading := BlankContactLike(aQso);
   Result := ReadLoggedExchange(aText, aReading, aPlaces, aRefusal);
   if not Result then
      begin
      aReading := BlankContactLike(aQso);
      end;
end;

(* The report of a contact whose exchange has none, as ParametersOkay leaves it. *)
function UsualReport(const aMode: ModeType): integer;
begin
   Result := 599;
   if aMode in [Phone, FM] then
      begin
      Result := 59;
      end;
end;

function ExchangeCanBeEdited(const aQso: ContestExchange): boolean;
begin
   Result := (aQso.ceContest = Contest) and
             (ContestClassFor(aQso.ceContest) <> nil);
end;

function ExchangeTextFor(const aQso: ContestExchange): string;
var
   reading: ContestExchange;
   places: integer;
   refusal: string;
   field: TExchangeField;
begin
   Result := string(aQso.ExchString);
   if (Result <> '') or (not ExchangeCanBeEdited(aQso)) then
      begin
      Exit;
      end;

   Result := Trim(LoggedQSOContest(aQso.ceContest).FormatADIFReceivedExchange(aQso, False));
   if Result = '' then
      begin
      Exit;
      end;
   if not ReadingOf(aQso, Result, reading, places, refusal) then
      begin
      Result := '';
      Exit;
      end;
   for field := Low(TExchangeField) to High(TExchangeField) do
      begin
      if (field <> xfReport)                                   and
         (FieldText(reading, field) <> '')                     and
         (FieldText(reading, field) <> FieldText(aQso, field)) then
         begin
         Result := '';
         Exit;
         end;
      end;
end;

function FieldsReadFromExchange(const aQso: ContestExchange;
                                const aText: string): TExchangeFields;
var
   reading: ContestExchange;
   places: integer;
   refusal: string;
   field: TExchangeField;
begin
   Result := [];
   if (Trim(aText) = '') or (not ExchangeCanBeEdited(aQso)) then
      begin
      Exit;
      end;
   if not ReadingOf(aQso, Trim(aText), reading, places, refusal) then
      begin
      Exit;
      end;
   for field := Low(TExchangeField) to High(TExchangeField) do
      begin
      if (FieldText(reading, field) <> '') and
         (FieldText(reading, field) = FieldText(aQso, field)) then
         begin
         Include(Result, field);
         end;
      end;
   (* The report we sent is ours: its box can always be corrected. *)
   Exclude(Result, xfReportSent);
end;

function ApplyEditedExchange(var aQso: ContestExchange;
                             const aOldText, aNewText: string;
                             out aRefusal: string): boolean;
var
   before: ContestExchange;
   oldReading: ContestExchange;
   newReading: ContestExchange;
   oldPlaces: integer;
   newPlaces: integer;
   ignored: string;
   field: TExchangeField;
   oldText: string;
   newText: string;
begin
   Result := False;
   if not ReadingOf(aQso, aNewText, newReading, newPlaces, aRefusal) then
      begin
      Exit;
      end;
   ReadingOf(aQso, aOldText, oldReading, oldPlaces, ignored);
   if (newPlaces > 1) and (newPlaces > oldPlaces) then
      begin
      aRefusal := UnicodeFormat(SEditQSOExchangeNamesMore, [aNewText]);
      Exit;
      end;

   before := aQso;
   for field := Low(TExchangeField) to High(TExchangeField) do
      begin
      oldText := FieldText(oldReading, field);
      newText := FieldText(newReading, field);
      if (newText <> oldText)                                 and
         ((newText <> '')                                     or
          UnicodeSameText(FieldText(aQso, field), oldText))  then
         begin
         CopyField(newReading, field, aQso);
         if (field = xfReport) and (newText = '') then
            begin
            aQso.RSTReceived := UsualReport(aQso.Mode);
            end;
         if (field = xfReportSent) and (newText = '') then
            begin
            aQso.RSTSent := UsualReport(aQso.Mode);
            end;
         end;
      end;
   (* An ADIF import holds a lone state in the QTH as well. *)
   if ContestIdentity(aQso.ceContest).EditsWorkedState then
      begin
      QTHFollowsEditedState(before, aQso);
      end;
   (* And what the new exchange implies: the state a park is in. *)
   RecompleteReceivedContact(ContestIdentity(aQso.ceContest), before, aQso);
   (* A state taken out of the exchange is no state cleared by hand: the park
     then gives it, as for a contact just logged ('FL' made 'US-1880'). *)
   if (before.DomesticQTH <> '') and (aQso.DomesticQTH = '') then
      begin
      CompleteReceivedContact(ContestIdentity(aQso.ceContest), aQso);
      end;
   aQso.ExchString := ShortString(aNewText);
   Result := True;
end;

end.
