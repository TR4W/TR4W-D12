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

(* THE EXCHANGE THE OPEN LOG WAS SET UP WITH, AND WHAT IT WOULD BE NOW --
  issue 535 (NY4I, 2026-12-23: "option 1", say so and change nothing).

  A contest chooses its exchange once, at set-up (FCONTEST.FoundContest), from
  the station as it is then: the ARRL 160 by its country, a QSO party by its
  state, CQ WW's CW messages by its zone. A Save that changes the station later
  leaves that choice in force until TR4W is started again on the log.

  AND THE LOG GOES ON TAKING THAT EXCHANGE (NY4I, 2026-12-24). The contest reads
  the station again at every QSO, so a new callsign changed what it took at once
  and the notice was not true. HoldOrReleaseStation keeps the callsign, country
  and continent the log was opened with in force for the contest's rules while
  the choice would differ (uContestFactory.HoldOpenLogStation).

  AND EVERY OTHER VALUE THE EXCHANGE DEPENDS ON (issue 592; NY4I, 2026-12-30). A
  branch number changed with the log open went into the log at once, and the keyer
  went on sending the old one. Such a value is held in the settings object
  (TMySettings.HoldForOpenLog), so that what is sent, recorded and exported is one
  value. Only the values that change the exchange are held: a grid the contest does
  not send is in force at once, and so is one sent through a word such as {MY_NAME},
  which reads it as it is keyed.

  NO LIST OF CONTESTS AND NO CONTEST BY NAME. ExchangeChoiceNow asks a fresh
  object of the open contest's class what it would choose for the station as it
  is, and writes the answer down as text. It assigns nothing. FoundContest
  records the same text when it has set the contest up (RecordOpenLogExchange),
  so "would the next start differ" is a comparison of two answers to one
  question.

  WHAT COUNTS AS THE EXCHANGE: the exchange shape, the state sent, the initial
  exchange, the domestic file and countries (what a received exchange is read
  with), and the messages and function keys the contest writes -- not for a
  phone contest (its CATEGORY-MODE), which sends none of them. Bands, dupes and
  points are not the exchange and are not here.

  NOT SEEN HERE: a message the operator wrote over the contest's own. It comes
  back from the log at the next start, so for that message nothing would change;
  the notice may then be shown for a text nobody sends. *)
unit uOpenLogExchange;

{$I tr4w.inc}

interface

uses
   uSettingsModel;      (* TStationFact *)

(* What the open contest would choose for the station as it is now; '' with no
  contest. Reads the settings and the party's county file; writes nothing. *)
function ExchangeChoiceNow: string;

(* THE CHOICE IN FORCE. FoundContest's last act; nothing else in the program
  calls it. *)
procedure RecordOpenLogExchange;

(* NOTHING IS IN FORCE: FoundContest's first act, so that a contest is always
  set up for the station as it is. *)
procedure ForgetOpenLogExchange;

(* ONE OF THE STATION'S VALUES CHANGED (uSettingsEffects). *)
procedure HoldOrReleaseStation;

(* The choice for the station the open log is held to. The same as at the start,
  whatever has changed: that is what holding is for. *)
function ExchangeChoiceInForce: string;

(* THE PART OF IT A RECEIVED EXCHANGE IS READ WITH: the shape, the domestic file
  and the countries, without the messages. For the station as it is now. *)
function ReceivedExchangeChoiceNow: string;

(* ARE WE A DX ENTRANT WHOSE QSO PARTY SENDS SOMETHING ELSE THAN A STATE -- the
  prefix, or DX? Then an empty MY STATE is no gap (issue 559: the New England
  party warned of a serial number and sent 5NN DX). A party that gives a DX
  entrant the state-or-serial set does send a serial number, and is False. *)
function DXEntrantSendsNoState: boolean;

type
   (* Created before the station's values are written, asked after. *)
   TOpenLogExchangeWatch = class
   private
      FChoice: string;
      FFacts: array[TStationFact] of string;
      FCall: string;
      FCountry: string;
      FContinent: string;
      function ChangedNames: string;
   public
      constructor Create;
      (* What to tell the operator, or ''. Only when what changed since Create
        changes the exchange AND the open log does not have the new one: going
        back to the station the log was opened with says nothing. *)
      function Notice: string;
   end;

implementation

uses
   SysUtils,
   VC,
   utils_text,          (* UnicodeFormat *)
   uAppLogger,          (* logger *)
   uAppStrings,
   uTR4WStrings,        (* RC_CALLSIGN *)
   uStationFactRecord,  (* StationFactCaption *)
   uContestBase,
   uContestRegistry,    (* ContestClassFor, ContestIdentity *)
   uDXMultiplierKey,    (* IsUSACanadaHawaiiOrAlaskaCountry *)
   uContestFactory,     (* StationInSettings, HoldOpenLogStation *)
   FCONTEST,            (* FoundMyStateInDomFile *)
   PostUnit;            (* Contest *)

const
   NOTED_LOCATION = 'location ';

var
   GInForce: string = '';
   GInForceFor: TContestHandle;
   GOpenedWith: TStationContext;   (* the station GInForce was chosen for *)
   GFactOpened: array[TStationFact] of string;
   GFactOpenedIsContests: array[TStationFact] of boolean;
   GHoldNoted: string = '';        (* the last hold written to the log file *)

type
   (* WHICH OF THE ENGINE'S DEFAULT MESSAGE SETS THE CONTEST ASKS FOR, with the
      station values that set is written from. The texts themselves are
      FCONTEST's (TEngineExchangeMessageWriters), which writes them into the
      settings. *)
   TExchangeSetNoted = class(TExchangeMessageWriters)
   private
      FContest: TContestBase;
      FState: string;
   public
      StateNotAsked: boolean;
      Text: string;
      constructor Create(aContest: TContestBase; const aState: string);
      procedure WriteNameAndState; override;
      procedure WriteRSTQSONumber; override;
      procedure WriteRSTStateOrQSONumber; override;
      procedure WriteRSTLocation(const aLocation: string); override;
      procedure WriteRSTZone(aStateAfterZone: boolean); override;
      procedure WriteRSTStateOrZone(aStateAfterZone: boolean); override;
      procedure WriteStatedExchange; override;
   end;

constructor TExchangeSetNoted.Create(aContest: TContestBase; const aState: string);
begin
   inherited Create;
   FContest := aContest;
   FState := aState;
end;

procedure TExchangeSetNoted.WriteNameAndState;
begin
   Text := 'name ' + Settings.My.ResolvedName + ' ' + FState;
end;

procedure TExchangeSetNoted.WriteRSTQSONumber;
begin
   Text := 'serial';
end;

procedure TExchangeSetNoted.WriteRSTStateOrQSONumber;
begin
   if FState = '' then
      begin
      WriteRSTQSONumber;
      end
   else
      begin
      Text := 'state ' + FState;
      end;
end;

(* A QSO party's DX entrant (issue 481). The location may be a macro that is
  filled in as the message is sent; its text is then the same for every
  country, and so is the choice. *)
procedure TExchangeSetNoted.WriteRSTLocation(const aLocation: string);
begin
   Text := NOTED_LOCATION + aLocation;
end;

procedure TExchangeSetNoted.WriteRSTZone(aStateAfterZone: boolean);
begin
   Text := 'zone ' + SessionZoneTextSent(FContest);
   if aStateAfterZone then
      begin
      Text := Text + ' ' + FState;
      end;
end;

procedure TExchangeSetNoted.WriteRSTStateOrZone(aStateAfterZone: boolean);
begin
   if FState = '' then
      begin
      WriteRSTZone(aStateAfterZone);
      end
   else
      begin
      Text := 'state ' + FState;
      end;
end;

(* StateNotAsked: the exchange is complete without a state -- the same with
  one, a party's prefix, or DX. *)
procedure TExchangeSetNoted.WriteStatedExchange;

   function Stated(const aState: string): string;
   var
      sent: TSentExchange;
   begin
      sent := StatedExchangeAtSetUp(FContest, aState);
      try
         Result := Trim(sent.MessageText(''));
      finally
         sent.Free;
      end;
   end;

begin
   Text := Stated(FState);
   StateNotAsked := FContest.IsUSQSOParty or (Text = 'DX') or (Text = Stated('ZZ'));
   Text := 'stated ' + Text;
end;

function MemoriesText(aSession: TSessionDefaults): string;
var
   i: integer;
   memory: TSessionMemory;
begin
   Result := '';
   for i := 0 to aSession.MemoryCount - 1 do
      begin
      memory := aSession.Memory(i);
      Result := Result + IntToStr(Ord(memory.Bank)) + '/' + IntToStr(Ord(memory.Mode)) +
                '/' + IntToStr(Ord(memory.Key)) + '=' + memory.Text + sLineBreak;
      end;
end;

(* The messages and function keys aContest writes for aStation. *)
function MessagesText(aContest: TContestBase; aSession: TSessionDefaults;
                      const aStation: TStationContext): string;
var
   digital: TSessionDefaults;
   noted: TExchangeSetNoted;
begin
   Result := MemoriesText(aSession) +
             aSession.CQExchangeCW + sLineBreak +
             aSession.SPExchangeCW + sLineBreak +
             aSession.RepeatSPExchangeCW + sLineBreak +
             aSession.QSLCW + sLineBreak +
             aSession.QuickQSLCW1 + sLineBreak +
             aSession.QSOBeforeCW + sLineBreak +
             aSession.CallOkNowCW + sLineBreak +
             aContest.CQExchangeDefault(aStation) + sLineBreak +
             aContest.RepeatSPExchangeDefault(aStation) + sLineBreak;

   noted := TExchangeSetNoted.Create(aContest, aStation.MyState);
   digital := TSessionDefaults.Create;
   try
      ContestSetUpDefaultExchangeMessages(aContest, noted);
      aContest.DescribeDigitalMessages(aStation, digital);
      Result := Result + noted.Text + sLineBreak +
                MemoriesText(digital) +
                digital.DigitalCQExchange + sLineBreak +
                digital.DigitalSPExchange + sLineBreak +
                digital.DigitalRepeatSPExchange + sLineBreak +
                digital.DigitalQSL + sLineBreak +
                digital.DigitalQuickQSL + sLineBreak +
                digital.DigitalQSOBefore + sLineBreak +
                digital.DigitalCallOkNow;
   finally
      digital.Free;
      noted.Free;
   end;
end;

function ExchangeChoiceNow: string;
begin
   Settings.My.BeginLookingPastHolds;
   try
      Result := ExchangeChoiceInForce;
   finally
      Settings.My.EndLookingPastHolds;
   end;
end;

function ChoiceOfExchange(aReceivedOnly: boolean): string;
var
   cls: TContestClass;
   obj: TContestBase;
   station: TStationContext;
   session: TSessionDefaults;
   shape: ExchangeType;
   initial: InitialExchangeType;
   domesticFile: string;
   i: integer;
begin
   Result := '';
   cls := ContestClassFor(Contest);
   if cls = nil then
      begin
      Exit;
      end;

   (* A FRESH OBJECT, never ActiveContest: that one is the running contest's,
     and it is handed the station below as set-up would see it. *)
   obj := cls.Create(Contest);
   session := TSessionDefaults.Create;
   try
      (* As FoundContest's head leaves it: the state before the contest says
        what it sends in its place, and the in-state answer taken again. *)
      station := CurrentStation;
      station.MyState := Settings.My.ResolvedState;
      station.InHostState := obj.IsUSQSOParty and FoundMyStateInDomFile;
      obj.SetStation(station);
      obj.DescribeSession(station, session);
      if session.IsStated(svSentState) then
         begin
         station.MyState := session.SentState;
         obj.SetStation(station);
         end;

      shape := obj.ExchangeKind;
      if session.IsStated(svExchange) then
         begin
         shape := session.Exchange;
         end;
      initial := obj.InitialExchangeKind;
      if session.IsStated(svInitialExchange) then
         begin
         initial := session.InitialExchange;
         end;
      if station.InHostState then
         begin
         domesticFile := obj.InStateDomesticFileName;
         end
      else
         begin
         domesticFile := obj.DomesticFileName;
         end;
      if session.IsStated(svDomesticFile) then
         begin
         domesticFile := session.DomesticFile;
         end;

      Result := 'shape ' + IntToStr(Ord(shape)) + sLineBreak +
                'initial ' + IntToStr(Ord(initial)) + sLineBreak +
                'file ' + domesticFile + sLineBreak +
                'countries';
      for i := 0 to session.DomesticCountryCount - 1 do
         begin
         Result := Result + ' ' + session.DomesticCountry(i);
         end;
      if aReceivedOnly then
         begin
         Exit;
         end;
      if session.IsStated(svSentState) then
         begin
         Result := Result + sLineBreak + 'sends ' + session.SentState;
         end;

      if obj.DefaultCategoryMode <> cmSSB then
         begin
         Result := Result + sLineBreak + MessagesText(obj, session, station);
         end;
   finally
      session.Free;
      obj.Free;
   end;
end;

function ExchangeChoiceInForce: string;
begin
   Result := ChoiceOfExchange(False);
end;

function ReceivedExchangeChoiceNow: string;
begin
   Settings.My.BeginLookingPastHolds;
   try
      Result := ChoiceOfExchange(True);
   finally
      Settings.My.EndLookingPastHolds;
   end;
end;

procedure ReleaseAll;
begin
   ReleaseOpenLogStation;
   Settings.My.ReleaseOpenLogHolds;
end;

procedure RecordOpenLogExchange;
var
   fact: TStationFact;
begin
   ReleaseAll;
   GInForce := ExchangeChoiceNow;
   GInForceFor := Contest;
   GOpenedWith := StationInSettings;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      GFactOpened[fact] := Settings.My.Resolved(fact);
      GFactOpenedIsContests[fact] := Settings.My.ResolvedIsContests(fact);
      end;
end;

procedure ForgetOpenLogExchange;
begin
   ReleaseAll;
   GInForce := '';
end;

function DXEntrantSendsNoState: boolean;
var
   party: TContestBase;
   station: TStationContext;
   noted: TExchangeSetNoted;
begin
   Result := False;
   party := ActiveContest(Contest);
   station := CurrentStation;
   if (party = nil) or (station.MyCountry = '') or
      IsUSACanadaHawaiiOrAlaskaCountry(station.MyCountry) then
      begin
      Exit;
      end;

   noted := TExchangeSetNoted.Create(party, '');
   try
      ContestSetUpDefaultExchangeMessages(party, noted);
      if noted.Text = '' then
         begin
         (* Only a party's: other contests' defaults say nothing of a state. *)
         Result := party.IsUSQSOParty and
                   (Trim(party.CQExchangeDefault(station)) <> '');
         end
      else
         begin
         Result := noted.StateNotAsked or (Pos(NOTED_LOCATION, noted.Text) = 1);
         end;
   finally
      noted.Free;
   end;
end;

(* In the log file, once for each change of what is held: a support log then says
  why the log shows a value that Preferences does not. *)
procedure NoteHolds(aCallHeld: boolean);
var
   fact: TStationFact;
   held: string;
begin
   held := '';
   if aCallHeld then
      begin
      held := ' callsign=' + GOpenedWith.MyCall;
      end;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if Settings.My.IsHeldForOpenLog(fact) then
         begin
         held := held + ' ' + StationFactCommand(fact) + '=' + GFactOpened[fact];
         end;
      end;
   if held = GHoldNoted then
      begin
      Exit;
      end;
   GHoldNoted := held;
   if logger = nil then
      begin
      Exit;
      end;
   if held = '' then
      begin
      logger.Info('[OpenLogExchange] the open log and the settings agree again');
      end
   else
      begin
      logger.Info('[OpenLogExchange] until the next start the open log keeps:%s', [held]);
      end;
end;

procedure HoldOrReleaseStation;
type
   TFacts = set of TStationFact;
var
   changed, needed: TFacts;
   fact: TStationFact;
   callNeeded: boolean;

   procedure Hold(aFacts: TFacts; aCall: boolean);
   var
      one: TStationFact;
   begin
      ReleaseAll;
      for one := Low(TStationFact) to High(TStationFact) do
         begin
         if one in aFacts then
            begin
            Settings.My.HoldForOpenLog(one, GFactOpened[one], GFactOpenedIsContests[one]);
            end;
         end;
      if aCall then
         begin
         HoldOpenLogStation(GOpenedWith);
         end;
   end;

begin
   if (GInForce = '') or (GInForceFor <> Contest) or
      (ExchangeChoiceNow = GInForce)              then
      begin
      ReleaseAll;
      NoteHolds(False);
      Exit;
      end;

   changed := [];
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if (Settings.My.ResolvedAtNextStart(fact) <> GFactOpened[fact]) or
         (Settings.My.HasContestOverride(fact) <> GFactOpenedIsContests[fact]) then
         begin
         Include(changed, fact);
         end;
      end;

   (* EACH CHANGE ON ITS OWN, everything else as it was: the exchange differs with it,
     or it is no part of the exchange and is in force at once. *)
   Hold(changed, False);
   callNeeded := ExchangeChoiceInForce <> GInForce;
   needed := [];
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if fact in changed then
         begin
         Hold(changed - [fact], True);
         if ExchangeChoiceInForce <> GInForce then
            begin
            Include(needed, fact);
            end;
         end;
      end;
   Hold(needed, callNeeded);

   (* Two changes that only together make a difference. *)
   if ExchangeChoiceInForce <> GInForce then
      begin
      callNeeded := True;
      Hold(changed, callNeeded);
      end;
   NoteHolds(callNeeded);
end;

(* A FACT IN FORCE, AS SOMETHING THE OPERATOR STATED: a zone the callsign gave
  is '', so the notice names the callsign that was typed and not the zone that
  followed it. *)
function FactStated(aFact: TStationFact): string;
begin
   Result := Settings.My.ResolvedAtNextStart(aFact);
   if (aFact = sfZone) and (not Settings.My.HasContestOverride(sfZone)) and
      (not Settings.My.ZoneWasSet) then
      begin
      Result := '';
      end;
end;

function CountryStated: string;
begin
   Result := '';
   if Settings.My.CountryWasSet then
      begin
      Result := Settings.My.Country;
      end;
end;

constructor TOpenLogExchangeWatch.Create;
var
   fact: TStationFact;
begin
   inherited Create;
   FChoice := ExchangeChoiceNow;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      FFacts[fact] := FactStated(fact);
      end;
   FCall := Settings.My.Call;
   FCountry := CountryStated;
   FContinent := Settings.Contest.MyContinent;
end;

function TOpenLogExchangeWatch.ChangedNames: string;
var
   fact: TStationFact;

   procedure Add(const aName, aBefore, aNow: string);
   begin
      if aBefore = aNow then
         begin
         Exit;
         end;
      if Result <> '' then
         begin
         Result := Result + ', ';
         end;
      Result := Result + aName;
   end;

begin
   Result := '';
   Add(RC_CALLSIGN, FCall, Settings.My.Call);
   Add(SStationCountry, FCountry, CountryStated);
   Add(SStationContinent, FContinent, Settings.Contest.MyContinent);
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      Add(StationFactCaption(fact), FFacts[fact], FactStated(fact));
      end;
end;

function TOpenLogExchangeWatch.Notice: string;
var
   now: string;
begin
   Result := '';
   if (GInForce = '') or (GInForceFor <> Contest) then
      begin
      Exit;
      end;
   now := ExchangeChoiceNow;
   if (now = FChoice) or (now = GInForce) then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SOpenLogKeepsExchange,
                           [ChangedNames, ContestIdentity(Contest).DisplayName]);
end;

end.
