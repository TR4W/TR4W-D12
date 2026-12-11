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

(* THE CLUB MEMBER NUMBER OUT OF MY STATE (2026-12-10, NY4I's approval) --
  the PCC, Arktika Spring and the Marconi Club QSO Party Day.

  WHAT IS PINNED, for each of the three:
    the SESSION (DescribeSession's SentState -- what the CW messages, the CQ
      exchange, the sent-exchange display and PCC's mobile bonus read):
        a new member: MY MEMBER NO stated for the contest, the everyday MY
          STATE never sent;
        a new non-member who keeps ANOTHER club's number in Preferences: ''
          (the serial) -- a number belongs to one club;
        an old session: the number held in MY STATE, stated for the contest;
    a LOGGED ROW (MyStationExchangeOfQSO, with the session-sends-MY-STATE
      flag both ways): my_member_no, else -- a row before schema 15 -- the
      number in my_state; PCC's /M and Arktika's number-or-serial follow it;
    the ADIF MY_SIG / MY_SIG_INFO (TContestBase.ADIFMySpecialInterest):
      written from my_member_no, or an old row's my_state, with a real
      MY_STATE kept on a new row and an old row's number left out of
      MY_STATE; a park (POTA) wins; another contest writes none;
    the IMPORT: a non-POTA MY_SIG_INFO is never read as a park.

  Made-up calls and numbers only. *)
unit uTestClubMemberNumber;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClubMemberNumberTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_SessionSendsTheNumberStatedForThisContest;
      procedure Test_ARowSendsItsOwnNumber;
      procedure Test_ADIFWritesTheClubAsMySig;
      procedure Test_ImportNeverReadsAClubSigAsAPark;
   end;

implementation

uses
   SysUtils,
   VC,
   uQsoMyFacts,
   uADIF,
   uContestBase,
   uContestRegistry,
   uContestMarconiClubQP,
   uTestContestObjects;

const
   CLUB_COUNT = 3;

(* THE THREE, by index: 0 PCC, 1 Arktika Spring, 2 the Marconi Club. *)
function ClubHandle(aIndex: integer): TContestHandle;
begin
   case aIndex of
      0:
         begin
         Result := ContestHandleOf(PCC);
         end;
      1:
         begin
         Result := ContestHandleOf(ARKTIKA_SPRING);
         end;
   else
      begin
      if not FindContestById(MCD_QSO_PARTY_CONTEST_ID, Result) then
         begin
         raise Exception.Create('MCD-QSO-PARTY is not registered');
         end;
      end;
   end;
end;

(* A made-up number each club takes. *)
function ClubNumber(aIndex: integer): string;
begin
   if aIndex = 2 then
      begin
      Result := 'MC12';
      end
   else
      begin
      Result := '343';
      end;
end;

(* A made-up number of ANOTHER club, kept as the everyday MY MEMBER NO. *)
function OtherClubNumber(aIndex: integer): string;
begin
   if aIndex = 2 then
      begin
      Result := 'MC77';
      end
   else
      begin
      Result := '777';
      end;
end;

function ClubSig(aIndex: integer): string;
begin
   case aIndex of
      0:
         begin
         Result := 'PCC';
         end;
      1:
         begin
         Result := 'ARKTIKA';
         end;
   else
      begin
      Result := 'MARCONICLUB';
      end;
   end;
end;

function ClubName(aIndex: integer): string;
begin
   Result := ContestId(ClubHandle(aIndex));
end;

function SessionSentState(aIndex: integer;
                          const aMemberNo: string; aMemberNoStated: boolean;
                          const aMyState: string; aMyStateStated: boolean;
                          out aStated: boolean): string;
var
   station: TStationContext;
   session: TSessionDefaults;
begin
   station := NoStation;
   station.MyMemberNo := aMemberNo;
   station.MyMemberNoStatedForContest := aMemberNoStated;
   station.MyState := aMyState;
   station.MyStateStatedForContest := aMyStateStated;
   session := TSessionDefaults.Create;
   try
      ContestIdentity(ClubHandle(aIndex)).DescribeSession(station, session);
      aStated := session.IsStated(svSentState);
      Result := session.SentState;
   finally
      session.Free;
   end;
end;

procedure TClubMemberNumberTests.Test_SessionSendsTheNumberStatedForThisContest;
var
   i: integer;
   stated: boolean;
   sent: string;
   who: string;
begin
   BeginTest('Test_SessionSendsTheNumberStatedForThisContest');
   for i := 0 to CLUB_COUNT - 1 do
      begin
      who := ClubName(i) + ': ';

      (* A NEW MEMBER: MY MEMBER NO stated at New Contest; the everyday MY
         STATE is FL. *)
      sent := SessionSentState(i, ClubNumber(i), True, 'FL', False, stated);
      CheckTrue(stated, who + 'the sent state is always stated');
      CheckEquals(ClubNumber(i), sent, who + 'a new member sends MY MEMBER NO, never FL');

      (* EVEN WITH A MY STATE STATED FOR THE CONTEST, the member number wins. *)
      sent := SessionSentState(i, ClubNumber(i), True, 'FL', True, stated);
      CheckEquals(ClubNumber(i), sent, who + 'MY MEMBER NO wins over a stated MY STATE');

      (* A NEW NON-MEMBER who keeps another club's number in Preferences. *)
      sent := SessionSentState(i, OtherClubNumber(i), False, 'FL', False, stated);
      CheckTrue(stated, who + 'stated for a non-member too');
      CheckEquals('', sent, who + 'another club''s everyday number and the everyday state are never sent');

      (* AN OLD SESSION: a database made before MY MEMBER NO stated the number
         in MY STATE. *)
      sent := SessionSentState(i, '', False, ClubNumber(i), True, stated);
      CheckEquals(ClubNumber(i), sent, who + 'an old database''s MY STATE number is still sent');

      (* AN OLD SESSION WHOSE MY STATE IS EVERYDAY: not the contest's. *)
      sent := SessionSentState(i, '', False, ClubNumber(i), False, stated);
      CheckEquals('', sent, who + 'an everyday MY STATE is no member number');
      end;
end;

(* What one logged row sends, through the export's own overlay. *)
function RowSent(aIndex: integer; const aSession: TMyStationExchange;
                 const aFacts: TQsoMyFacts; aSessionSendsMyState, aCabrillo: boolean): string;
var
   contestObject: TContestBase;
   my: TMyStationExchange;
   qso: ContestExchange;
   ctx: TCabrilloQSOContext;
begin
   my := MyStationExchangeOfQSO(aSession, aFacts, aSessionSendsMyState, szkStatedMyZone);
   qso := Default(ContestExchange);
   qso.ceContest := ClubHandle(aIndex);
   qso.RSTSent := 599;
   qso.RSTReceived := 599;
   qso.NumberSent := 7;
   ctx := Default(TCabrilloQSOContext);
   ctx.RSTSent := '599';
   ctx.RSTReceived := '599';
   contestObject := Make(ClubHandle(aIndex), NoStation);
   try
      if aCabrillo then
         begin
         Result := Trim(contestObject.FormatCabrilloSentExchange(my, qso, ctx));
         end
      else
         begin
         Result := Trim(contestObject.FormatADIFSentExchange(my, qso));
         end;
   finally
      contestObject.Free;
   end;
end;

(* Does aSent carry aIndex's member? PCC sends the serial with /M; the other
   two the number. *)
function SendsMember(aIndex: integer; const aSent: string): boolean;
begin
   if aIndex = 0 then
      begin
      Result := Pos('/M', aSent) > 0;
      end
   else
      begin
      Result := Pos(ClubNumber(aIndex), aSent) > 0;
      end;
end;

procedure TClubMemberNumberTests.Test_ARowSendsItsOwnNumber;
var
   i: integer;
   cabrillo: boolean;
   session: TMyStationExchange;
   facts: TQsoMyFacts;
   sent: string;
   who: string;
begin
   BeginTest('Test_ARowSendsItsOwnNumber');
   for i := 0 to CLUB_COUNT - 1 do
      begin
      for cabrillo := False to True do
         begin
         who := ClubName(i) + BoolToStr(cabrillo, ' Cabrillo: ', ' ADIF: ');

         (* A NEW MEMBER'S ROW: my_member_no the number, my_state the real FL.
            The session sends the number, so the row's my_state is not
            overlaid (False) -- and when it is (True), the number still wins. *)
         session := Default(TMyStationExchange);
         session.MyState := ClubNumber(i);
         session.MyMemberNo := ClubNumber(i);
         facts := NotCapturedMyFacts;
         facts.Source := mfsLogged;
         facts.State := 'FL';
         facts.MemberNo := AnsiString(ClubNumber(i));
         sent := RowSent(i, session, facts, False, cabrillo);
         CheckTrue(SendsMember(i, sent), who + 'a new member''s row sends its number: ' + sent);
         CheckTrue(Pos('FL', sent) = 0, who + 'never its MY STATE: ' + sent);
         sent := RowSent(i, session, facts, True, cabrillo);
         CheckTrue(SendsMember(i, sent), who + 'the row''s number wins over its my_state: ' + sent);
         CheckTrue(Pos('FL', sent) = 0, who + 'still never FL: ' + sent);

         (* THE ROW'S OWN NUMBER, not today's: the session now sends another. *)
         session.MyState := '';
         session.MyMemberNo := '';
         sent := RowSent(i, session, facts, False, cabrillo);
         CheckTrue(SendsMember(i, sent), who + 'the row''s number, whatever the session: ' + sent);

         (* AN OLD ROW (before schema 15) of an old database: the number in
            my_state, which the session (MY STATE stated = the number) overlays. *)
         session := Default(TMyStationExchange);
         session.MyState := ClubNumber(i);
         facts := NotCapturedMyFacts;
         facts.Source := mfsLogged;
         facts.State := AnsiString(ClubNumber(i));
         sent := RowSent(i, session, facts, True, cabrillo);
         CheckTrue(SendsMember(i, sent), who + 'an old row''s my_state number is sent: ' + sent);

         (* A NEVER-CAPTURED ROW of an old database: the session's MY STATE. *)
         facts := NotCapturedMyFacts;
         sent := RowSent(i, session, facts, True, cabrillo);
         CheckTrue(SendsMember(i, sent), who + 'an uncaptured row sends the session''s number: ' + sent);

         (* A NEW NON-MEMBER'S ROW: no number, the real FL in my_state, and the
            session sends '' -- the serial, never FL. *)
         session := Default(TMyStationExchange);
         facts := NotCapturedMyFacts;
         facts.Source := mfsLogged;
         facts.State := 'FL';
         sent := RowSent(i, session, facts, False, cabrillo);
         CheckFalse(SendsMember(i, sent), who + 'a non-member sends no number: ' + sent);
         CheckTrue(Pos('FL', sent) = 0, who + 'and not its state: ' + sent);
         CheckTrue(Pos('7', sent) > 0, who + 'the serial: ' + sent);
         end;
      end;
end;

function MyStationTags(aContest: TContestHandle; const aFacts: TQsoMyFacts): string;
var
   qso: ContestExchange;
begin
   qso := Default(ContestExchange);
   qso.ceContest := aContest;
   Result := EmitADIFMyStationFields(qso, aFacts, '');
end;

function Tag(const aName, aValue: string): string;
begin
   Result := '<' + aName + ':' + IntToStr(Length(aValue)) + '>' + aValue;
end;

procedure TClubMemberNumberTests.Test_ADIFWritesTheClubAsMySig;
var
   i: integer;
   facts: TQsoMyFacts;
   text: string;
   who: string;
begin
   BeginTest('Test_ADIFWritesTheClubAsMySig');
   for i := 0 to CLUB_COUNT - 1 do
      begin
      who := ClubName(i) + ': ';
      facts := NotCapturedMyFacts;
      facts.Source := mfsLogged;
      facts.Call := 'K9ZZZ';
      facts.Country := 'K';

      (* A NEW MEMBER'S ROW: the club and number as MY_SIG, the real state
         as MY_STATE. *)
      facts.State := 'FL';
      facts.MemberNo := AnsiString(ClubNumber(i));
      text := MyStationTags(ClubHandle(i), facts);
      CheckTrue(Pos(Tag('MY_SIG', ClubSig(i)), text) > 0, who + 'MY_SIG names the club: ' + text);
      CheckTrue(Pos(Tag('MY_SIG_INFO', ClubNumber(i)), text) > 0, who + 'MY_SIG_INFO the number: ' + text);
      CheckTrue(Pos(Tag('MY_STATE', 'FL'), text) > 0, who + 'a real state is still MY_STATE: ' + text);

      (* AN OLD ROW: the number in my_state is no MY_STATE, but MY_SIG_INFO. *)
      facts.State := AnsiString(ClubNumber(i));
      facts.MemberNo := '';
      text := MyStationTags(ClubHandle(i), facts);
      CheckTrue(Pos('<MY_STATE', text) = 0, who + 'an old row''s number is no MY_STATE: ' + text);
      CheckTrue(Pos(Tag('MY_SIG_INFO', ClubNumber(i)), text) > 0, who + 'it is MY_SIG_INFO: ' + text);

      (* A NON-MEMBER'S ROW: no MY_SIG, its state as MY_STATE. *)
      facts.State := 'FL';
      text := MyStationTags(ClubHandle(i), facts);
      CheckTrue(Pos('<MY_SIG', text) = 0, who + 'a non-member writes no MY_SIG: ' + text);
      CheckTrue(Pos(Tag('MY_STATE', 'FL'), text) > 0, who + 'and its state: ' + text);

      (* A PARK WINS. *)
      facts.MemberNo := AnsiString(ClubNumber(i));
      facts.Park := 'US-0001';
      text := MyStationTags(ClubHandle(i), facts);
      CheckTrue(Pos(Tag('MY_SIG', 'POTA'), text) > 0, who + 'a park is MY_SIG: ' + text);
      CheckTrue(Pos(Tag('MY_SIG_INFO', 'US-0001'), text) > 0, who + 'the park is MY_SIG_INFO: ' + text);
      CheckTrue(Pos(ClubSig(i), text) = 0, who + 'no club beside the park: ' + text);
      end;

   (* ANOTHER CONTEST writes no club, whatever the row holds. *)
   facts := NotCapturedMyFacts;
   facts.Source := mfsLogged;
   facts.Call := 'K9ZZZ';
   facts.Country := 'K';
   facts.State := 'FL';
   facts.MemberNo := 'MC12';
   text := MyStationTags(ContestHandleOf(CQWWCW), facts);
   CheckTrue(Pos('<MY_SIG', text) = 0, 'CQ WW writes no MY_SIG: ' + text);
   CheckFalse(ContestIdentity(ContestHandleOf(CQWWCW)).ADIFMySpecialInterest(facts, who, text),
              'the base answers False');
end;

procedure TClubMemberNumberTests.Test_ImportNeverReadsAClubSigAsAPark;
var
   temps: TADIFRecordTemps;
   facts: TQsoMyFacts;
   i: integer;
begin
   BeginTest('Test_ImportNeverReadsAClubSigAsAPark');
   for i := 0 to CLUB_COUNT - 1 do
      begin
      temps := Default(TADIFRecordTemps);
      temps.MySig := ClubSig(i);
      temps.MySigInfo := ClubNumber(i);
      facts := MyFactsFromADIF(temps);
      CheckEquals('', string(facts.Park), ClubName(i) + ': a club MY_SIG_INFO is no park');
      end;
   (* THE CONTROL: under MY_SIG POTA it is. *)
   temps := Default(TADIFRecordTemps);
   temps.MySig := 'POTA';
   temps.MySigInfo := 'US-0001';
   facts := MyFactsFromADIF(temps);
   CheckEquals('US-0001', string(facts.Park), 'a POTA MY_SIG_INFO is the park');
end;

procedure TClubMemberNumberTests.RunAllTests;
begin
   Test_SessionSendsTheNumberStatedForThisContest;
   Test_ARowSendsItsOwnNumber;
   Test_ADIFWritesTheClubAsMySig;
   Test_ImportNeverReadsAClubSigAsAPark;
end;

end.
