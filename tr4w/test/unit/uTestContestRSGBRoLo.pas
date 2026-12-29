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

(* THE RSGB RoLo (issue 35), against the sponsor's rules in
  docs/ContestRules/RSGB-RoLo/RSGB-RoLo-2022-Rules.txt. The exchange goes
  through the real parser (LOGSTUFF.ProcessExchange), and both runnings are
  asked everything. *)
unit uTestContestRSGBRoLo;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   VC;

type
   TContestRSGBRoLoTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure CheckSends(aContest: ContestType; const aGrid, aBefore, aWant: string);
      procedure Test_TheLocatorIsTakenWhole;
      procedure Test_AShortOrMissingLocatorIsRefused;
      procedure Test_ALocatorIsNeverACall;
      procedure Test_TheFirstContactSendsOurOwn;
      procedure Test_TheSponsorsSequence;
      procedure Test_WhichContactCameBefore;
      procedure Test_AnImportedLocator;
      procedure Test_NewContestAsksForSixCharacters;
      procedure Test_BandModeAndPoints;
      procedure Test_OnlyTheRoLoPassesOn;
   end;

implementation

uses
   SysUtils,
   uAppStrings,
   uContestBase,
   uContestRegistry,
   uADIF,                       (* NeutralADIFImportSession *)
   uTestContestObjects,         (* Make *)
   uTestRegisteredContests,     (* ContestsToWalk, ContestWho *)
   LogStuff,
   LogWind,
   PostUnit;

const
   RUNNINGS: array[0..1] of ContestType = (RSGB_ROPOCO_CW, RSGB_ROPOCO_SSB);

type
   TTypedOutcome = record
      Accepted: boolean;
      Exch: ContestExchange;
      Message: string;
      Token: string;
   end;

function ModeOfRunning(aContest: ContestType): ModeType;
begin
   if aContest = RSGB_ROPOCO_CW then
      begin
      Result := CW;
      end
   else
      begin
      Result := Phone;
      end;
end;

(* aText typed in aContest, through the engine, every global put back. *)
function Typed(aContest: ContestType; const aText: string): TTypedOutcome;
var
   savedContest: TContestHandle;
   savedMode: ModeType;
begin
   Result := Default(TTypedOutcome);
   savedContest := Contest;
   savedMode := ActiveMode;
   try
      Contest := ContestHandleOf(aContest);
      ActiveMode := ModeOfRunning(aContest);
      ExchangeErrorMessage := '';
      ExchangeErrorToken := '';
      Result.Exch.Callsign := 'W1AW';
      Result.Exch.Band := Band80;
      Result.Exch.Mode := ActiveMode;
      Result.Accepted := ProcessExchange(ShortString(aText), Result.Exch);
      Result.Message := ExchangeErrorMessage;
      Result.Token := string(ExchangeErrorToken);
   finally
      ExchangeErrorMessage := '';
      ExchangeErrorToken := '';
      Contest := savedContest;
      ActiveMode := savedMode;
   end;
end;

function Contact(aId: Cardinal; const aCall, aReceived: string): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.Callsign := ShortString(aCall);
   Result.Band := Band80;
   Result.Mode := CW;
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   Result.QTHString := ShortString(aReceived);
   Result.ceQSOID1 := 7;
   Result.ceQSOID2 := aId;
end;

procedure TContestRSGBRoLoTests.Test_TheLocatorIsTakenWhole;
var
   c: ContestType;
   o: TTypedOutcome;
begin
   BeginTest('Test_TheLocatorIsTakenWhole');
   for c in RUNNINGS do
      begin
      o := Typed(c, 'IO91IB');
      CheckTrue(o.Accepted, 'a locator alone is taken: ' + o.Message);
      CheckEquals('IO91IB', string(o.Exch.QTHString), 'the locator');
      CheckEquals('', string(o.Exch.DomesticQTH), 'it is not the grid of the worked station');
      CheckEquals('W1AW', string(o.Exch.Callsign), 'the call is untouched');
      end;

   o := Typed(RSGB_ROPOCO_CW, '579 io92al');
   CheckTrue(o.Accepted, 'a report and a locator in small letters');
   CheckEquals('IO92AL', string(o.Exch.QTHString), 'kept in capitals');
   CheckEquals(579, Integer(o.Exch.RSTReceived), 'the report');
end;

procedure TContestRSGBRoLoTests.Test_AShortOrMissingLocatorIsRefused;
var
   c: ContestType;
   o: TTypedOutcome;
begin
   BeginTest('Test_AShortOrMissingLocatorIsRefused');
   for c in RUNNINGS do
      begin
      o := Typed(c, 'IO91');
      CheckFalse(o.Accepted, 'four characters cannot be passed on');
      CheckEquals(SSixCharacterLocatorRequired, o.Message, 'and it says so');
      CheckEquals('IO91', o.Token, 'the word is marked');
      CheckEquals('', string(o.Exch.QTHString), 'nothing is written');

      o := Typed(c, '59');
      CheckFalse(o.Accepted, 'a report alone');
      CheckEquals(SSixCharacterLocatorRequired, o.Message, 'a report alone: the reason');

      (* The postcode the contest exchanged once. *)
      o := Typed(c, '59 AB1 2CD');
      CheckFalse(o.Accepted, 'a postcode');
      CheckEquals(Format(SExchangeNotAGridOrReport, ['AB1']), o.Message, 'a postcode: the reason');
      end;
end;

procedure TContestRSGBRoLoTests.Test_ALocatorIsNeverACall;
var
   c: ContestType;
begin
   BeginTest('Test_ALocatorIsNeverACall');
   for c in RUNNINGS do
      begin
      CheckFalse(ContestIdentity(c).MayBeACallsign('IO91IB'), 'a locator');
      CheckTrue(ContestIdentity(c).MayBeACallsign('W1AW'), 'a call');
      end;
end;

(* The Cabrillo column, the ADIF STX_STRING and the stated exchange, which
   must be one text. *)
procedure TContestRSGBRoLoTests.CheckSends(aContest: ContestType;
   const aGrid, aBefore, aWant: string);
var
   obj: TContestBase;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
   qso: ContestExchange;
   sent: TSentExchange;
begin
   my := Default(TMyStationExchange);
   my.MyGrid := aGrid;
   my.QTHReceivedBefore := aBefore;
   ctx := Default(TCabrilloQSOContext);
   ctx.RSTSent := '599';
   qso := Contact(1, 'W1AW', 'JO01AA');
   obj := ContestIdentity(aContest);
   CheckEquals('599 ' + aWant, Trim(obj.FormatCabrilloSentExchange(my, qso, ctx)), 'Cabrillo');
   CheckEquals('599 ' + aWant, Trim(obj.FormatADIFSentExchange(my, qso)), 'ADIF');
   sent := obj.SentExchange('NY4I', my, qso);
   try
      CheckEquals('599 ' + aWant, sent.TextWithoutCall, 'as stated');
   finally
      sent.Free;
   end;
end;

procedure TContestRSGBRoLoTests.Test_TheFirstContactSendsOurOwn;
var
   c: ContestType;
begin
   BeginTest('Test_TheFirstContactSendsOurOwn');
   for c in RUNNINGS do
      begin
      CheckSends(c, 'EL88pb', '', 'EL88PB');
      CheckSends(c, 'EL88PB55', '', 'EL88PB');
      CheckSends(c, 'EL88PB', 'IO92AL', 'IO92AL');
      end;
end;

(* THE SPONSOR'S SAMPLE LOG, with invented calls: every contact sends what the
   one before gave. A deleted contact between two others passes nothing on. *)
procedure TContestRSGBRoLoTests.Test_TheSponsorsSequence;
const
   RECEIVED: array[0..4] of string = ('IO92AL', 'IO82LM', 'IO83RO', 'IO81VK', 'IO70OL');
   SENT: array[0..4] of string    = ('IO91IB', 'IO92AL', 'IO82LM', 'IO82LM', 'IO81VK');
   DELETED = 2;
var
   i: integer;
   qso: ContestExchange;
   before: string;
begin
   BeginTest('Test_TheSponsorsSequence');
   before := '';
   for i := 0 to High(RECEIVED) do
      begin
      qso := Contact(i + 1, 'K1AA' + Chr(Ord('A') + i), RECEIVED[i]);
      qso.ceQSO_Deleted := i = DELETED;
      CheckSends(RSGB_ROPOCO_CW, 'IO91IB', before, SENT[i]);
      NoteQTHReceived(qso, before);
      end;
end;

(* The live half: the log is asked what came before one contact. *)
procedure TContestRSGBRoLoTests.Test_WhichContactCameBefore;
var
   rows: array of ContestExchange;
begin
   BeginTest('Test_WhichContactCameBefore');
   rows := nil;
   CheckEquals('', QTHReceivedBeforeIn(rows, 7, 1), 'an empty log');
   SetLength(rows, 4);
   rows[0] := Contact(1, 'K1AAA', 'IO92AL');
   rows[1] := Contact(2, 'K1AAB', 'IO82LM');
   rows[2] := Contact(3, 'K1AAC', 'IO83RO');
   rows[2].ceQSO_Deleted := True;
   rows[3] := Contact(4, 'K1AAD', '');
   CheckEquals('', QTHReceivedBeforeIn(rows, 7, 1), 'the first contact');
   CheckEquals('IO92AL', QTHReceivedBeforeIn(rows, 7, 2), 'the second');
   CheckEquals('IO82LM', QTHReceivedBeforeIn(rows, 7, 4), 'the deleted one gave nothing');
   CheckEquals('IO82LM', QTHReceivedBeforeIn(rows, 7, 5), 'a contact not logged yet');
   CheckEquals('IO82LM', QTHReceivedBeforeIn(rows, 0, 0), 'the next contact, which has no ids');
end;

procedure TContestRSGBRoLoTests.Test_AnImportedLocator;

   function Imported(const aQTH, aSRX: string): string;
   var
      temps: TADIFRecordTemps;
      exch: ContestExchange;
   begin
      temps := Default(TADIFRecordTemps);
      temps.SRX_String := aSRX;
      exch := Contact(1, 'W1AW', aQTH);
      ContestIdentity(RSGB_ROPOCO_CW).ApplyADIFImport(temps, NeutralADIFImportSession, exch);
      Result := string(exch.QTHString);
   end;

begin
   BeginTest('Test_AnImportedLocator');
   CheckEquals('IO91IB', Imported('IO91IB', '599 IO91IB'), 'our own export');
   CheckEquals('IO91IB', Imported('', '599 io91ib'), 'SRX_STRING alone');
   CheckEquals('IO91IB', Imported('LONDON', '599 IO91IB'), 'a town in QTH');
   CheckEquals('', Imported('LONDON', '599'), 'a town is never passed on');
end;

procedure TContestRSGBRoLoTests.Test_NewContestAsksForSixCharacters;
var
   c: ContestType;
begin
   BeginTest('Test_NewContestAsksForSixCharacters');
   for c in RUNNINGS do
      begin
      CheckEquals('', ContestIdentity(c).NewContestValueRefusal(ncfMyGrid, 'IO91IB'), 'six');
      CheckEquals('', ContestIdentity(c).NewContestValueRefusal(ncfMyGrid, 'io91ib55'), 'eight');
      CheckEquals('', ContestIdentity(c).NewContestValueRefusal(ncfMyGrid, ''), 'not typed yet');
      CheckEquals(SSixCharacterLocatorRequired,
                  ContestIdentity(c).NewContestValueRefusal(ncfMyGrid, 'IO91'), 'four');
      end;
end;

procedure TContestRSGBRoLoTests.Test_BandModeAndPoints;
var
   c: ContestType;
   obj: TContestBase;
   qso: ContestExchange;
begin
   BeginTest('Test_BandModeAndPoints');
   for c in RUNNINGS do
      begin
      obj := ContestIdentity(c);
      CheckTrue(obj.UsesBand(Band80), '80 m');
      CheckFalse(obj.UsesBand(Band40), '40 m');
      CheckTrue(obj.UsesMode(CW, eNoMode) = (c = RSGB_ROPOCO_CW), 'CW in the CW running only');
      CheckTrue(obj.UsesMode(Phone, eNoMode) = (c = RSGB_ROPOCO_SSB), 'SSB in the SSB running only');
      CheckFalse(obj.UsesMode(FM, eNoMode), 'FM');
      CheckFalse(obj.UsesMode(Phone, eFM), 'FM as an import gives it');
      CheckFalse(obj.UsesMode(Digital, eNoMode), 'digital');
      end;

   obj := Make(RSGB_ROPOCO_CW, Default(TStationContext));
   try
      qso := Contact(1, 'W1AW', 'IO91IB');
      obj.ScoreQSO(qso);
      CheckEquals(10, Integer(qso.QSOPoints), '10 points');
   finally
      obj.Free;
   end;
end;

procedure TContestRSGBRoLoTests.Test_OnlyTheRoLoPassesOn;
var
   contests: TContestIdentityList;
   k: integer;
begin
   BeginTest('Test_OnlyTheRoLoPassesOn');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      CheckTrue(contests[k].PassesOnReceivedQTH =
                   (IsLegacyContest(contests[k], RSGB_ROPOCO_CW) or
                    IsLegacyContest(contests[k], RSGB_ROPOCO_SSB)),
                ContestWho(contests[k]) + ': passes on what it received');
      end;
end;

procedure TContestRSGBRoLoTests.RunAllTests;
begin
   Test_TheLocatorIsTakenWhole;
   Test_AShortOrMissingLocatorIsRefused;
   Test_ALocatorIsNeverACall;
   Test_TheFirstContactSendsOurOwn;
   Test_TheSponsorsSequence;
   Test_WhichContactCameBefore;
   Test_AnImportedLocator;
   Test_NewContestAsksForSixCharacters;
   Test_BandModeAndPoints;
   Test_OnlyTheRoLoPassesOn;
end;

end.
