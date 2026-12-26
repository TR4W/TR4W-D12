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

(* ONE CONTACT, ONE RECORD, HOWEVER MANY PARKS -- issue 399 (NY4I, 2026-12-21).

  A POTA station in several parks was logged as a row per park. It is one
  record now, holding every park. Two, three, five and ten parks go through
  everything a contact goes through: the real entry (ParametersOkay), the log
  and back, the wire between two stations, the ADIF record and its import.
  Then the edges: a list longer than a record holds is refused and never cut,
  a list never outlives the QTH it belonged to, and an old log's row per park
  still makes one ADIF record. *)
unit uTestReceivedParks;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   VC;

type
   TReceivedParksTests = class(TTestCase)
   private
      FDir: string;
      procedure CheckRepeats(const aLocation, aWhat: string);
      procedure CheckRepeatsNothing(const aRefusal, aWhat: string);
      procedure LogHere(const aParks, aState: string; aSeq: integer);
      function TempLogName(const aLeaf: string): string;
      procedure Scrub(const aFileName: string);
      procedure Test_AListIsKeptWhole;
      procedure Test_AListTooLongIsRefusedNotCut;
      procedure Test_AStaleListIsNeverRead;
      procedure Test_AQTHReadBackFromTheLog;
      procedure Test_WhatAnOperatorTypesInTheParksBox;
      procedure Test_ANumberAloneIsAParkOfOurCountry;
      procedure Test_EntryMakesOneRecordOfEveryPark;
      procedure Test_AContactAfterAnNferHasNoParks;
      procedure Test_TheMostThatCanBeTypedFits;
      procedure Test_TheLogKeepsEveryPark;
      procedure Test_TheWireCarriesEveryPark;
      procedure Test_ADIFOutAndBack;
      procedure Test_AParkWithItsLocation;
      procedure Test_ALocatedReference;
      procedure Test_AnOldLogsRowPerParkIsOneRecord;
      procedure Test_OnlyPOTAHasTheWiderExchangeBox;
      procedure Test_CtrlTRepeatsTheLastContactsLocation;
      procedure Test_CtrlTReadsTheContactFromTheLog;
      procedure Test_AReportAloneIsTheOneReceived;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes,
   SysUtils,
   uADIF,
   uContestBase,
   uContestRegistry,
   uLogDatabase,
   uLogRepository,
   uQsoColumns,
   uWireQso,
   uNetFraming,
   uQsoMyFacts,
   uPOTAReference,
   uReceivedParks,
   (* The store Ctrl-T reads -- issue 510. *)
   uLogStore,
   uLogSource,
   (* Contest. *)
   PostUnit,
   (* LocationToRepeat, tSilentExport. *)
   MainUnit,
   utils_text,
   (* ActiveMode. *)
   LogWind,
   (* ExchangeErrorMessage. *)
   LogStuff,
   uSettingsModel,
   uAppStrings,
   (* IdentitiesToWalk, IsLegacyContest, ContestWho. *)
   uTestRegisteredContests,
   (* InitContestExchangeForParse, NeutralADIFImportSession. *)
   uTestContestObjects,
   uTestEngineEntry;

const
   COUNTS: array[0..3] of integer = (2, 3, 5, 10);

(* aCount FIVE-DIGIT REFERENCES, the longest a US park has:
  'US-10001,US-10002,...'. *)
function Parks(const aCount: integer): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to aCount do
      begin
      if i > 1 then
         begin
         Result := Result + ',';
         end;
      Result := Result + 'US-' + IntToStr(10000 + i);
      end;
end;

(* THE SAME, AS AN OPERATOR TYPES THEM: '59 US-10001 US-10002 ...'. *)
function Typed(const aCount: integer): string;
begin
   Result := '59 ' + StringReplace(Parks(aCount), ',', ' ', [rfReplaceAll]);
end;

function PotaRow(const aCall, aParks: string; const aSeq: integer): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := ContestHandleOf(POTA);
   Result.id := ShortString('exchange-' + IntToStr(aSeq));
   Result.ceQSOID1 := 399;
   Result.ceQSOID2 := aSeq;
   Result.ceComputerID := 'A';
   Result.tSysTime.qtYear := 26;
   Result.tSysTime.qtMonth := 12;
   Result.tSysTime.qtDay := 21;
   Result.tSysTime.qtHour := 12;
   Result.tSysTime.qtMinute := 30;
   Result.tSysTime.qtSecond := 15;
   Result.Callsign := CallString(aCall);
   Result.QTH.StandardCall := CallString(aCall);
   Result.QTH.CountryID := 'K';
   Result.Frequency := 14025000;
   Result.Band := Band20;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   SetReceivedQTHText(Result, AnsiString(aParks));
end;

function TReceivedParksTests.TempLogName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_parks_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

procedure TReceivedParksTests.Scrub(const aFileName: string);
begin
   if FileExists(aFileName) then
      begin
      DeleteFile(aFileName);
      end;
end;

procedure TReceivedParksTests.Test_AListIsKeptWhole;
var
   qso: ContestExchange;
   i: integer;
begin
   BeginTest('Test_AListIsKeptWhole');
   qso := Default(ContestExchange);
   CheckEquals('', ReceivedParkList(qso), 'nothing received');

   CheckTrue(SetReceivedParks(qso, 'us-0663'), 'one park');
   CheckEquals('US-0663', string(qso.QTHString), 'is the QTH, in upper case');
   CheckEquals('', string(qso.RcvdParks), 'and needs no list');
   CheckEquals('US-0663', ReceivedParkList(qso), 'read back');

   for i := 0 to High(COUNTS) do
      begin
      CheckTrue(SetReceivedParks(qso, Parks(COUNTS[i])), IntToStr(COUNTS[i]) + ' parks fit');
      CheckEquals('US-10001', string(qso.QTHString), 'the QTH is the first, whole');
      CheckEquals(Parks(COUNTS[i]), ReceivedParkList(qso), 'every park, in order');
      CheckEquals(Parks(COUNTS[i]), string(ReceivedQTHText(qso)), 'the log''s text is the list');
      end;

   CheckTrue(SetReceivedParks(qso, 'US-1234, us-12345,US-1234'), 'a repeat and a space');
   CheckEquals('US-1234,US-12345', ReceivedParkList(qso),
               'each park once; US-1234 is not taken for US-12345');

   CheckFalse(SetReceivedParks(qso, 'PA'), 'a state is not a park');
   CheckFalse(SetReceivedParks(qso, 'US-0663,'), 'nor is a stray comma a list');
   CheckEquals('US-1234,US-12345', ReceivedParkList(qso), 'a refusal changes nothing');
end;

procedure TReceivedParksTests.Test_AListTooLongIsRefusedNotCut;
var
   qso: ContestExchange;
begin
   BeginTest('Test_AListTooLongIsRefusedNotCut');
   qso := Default(ContestExchange);
   (* 28 references of eight characters and 27 commas are 251. *)
   CheckTrue(SetReceivedParks(qso, Parks(28)), '28 five-digit parks fit');
   CheckEquals(Parks(28), ReceivedParkList(qso), 'and come back whole');
   CheckFalse(SetReceivedParks(qso, Parks(29)), 'the 29th does not');
   CheckEquals(Parks(28), ReceivedParkList(qso), 'and the record is as it was');
end;

(* QTHString IS WRITTEN BY ITSELF IN MANY PLACES. A list left from an earlier
   value must not be read with the new one, above all not into an export. *)
procedure TReceivedParksTests.Test_AStaleListIsNeverRead;
var
   qso: ContestExchange;
begin
   BeginTest('Test_AStaleListIsNeverRead');
   qso := Default(ContestExchange);
   SetReceivedParks(qso, 'US-0663,US-1234');
   qso.QTHString := 'PA';
   CheckEquals('', ReceivedParkList(qso), 'a state now');
   CheckEquals('PA', string(ReceivedQTHText(qso)), 'and that is the QTH');
   qso.QTHString := 'US-9999';
   CheckEquals('US-9999', ReceivedParkList(qso), 'another park, alone');
   qso.QTHString := '';
   CheckEquals('', ReceivedParkList(qso), 'nothing');
   (* A PREFIX OF THE FIRST PARK is a different value too. *)
   qso.QTHString := 'US-066';
   CheckEquals('US-066', string(ReceivedQTHText(qso)), 'not the list');
end;

procedure TReceivedParksTests.Test_AQTHReadBackFromTheLog;
var
   qso: ContestExchange;
begin
   BeginTest('Test_AQTHReadBackFromTheLog');
   qso := Default(ContestExchange);
   SetReceivedQTHText(qso, 'US-0663,US-1234');
   CheckEquals('US-0663,US-1234', ReceivedParkList(qso), 'a list is a list');
   SetReceivedQTHText(qso, 'CT');
   CheckEquals('CT', string(qso.QTHString), 'anything else is the QTH');
   CheckEquals('', string(qso.RcvdParks), 'and the earlier list is gone');
   SetReceivedQTHText(qso, 'KIN,QUE');
   CheckEquals('KIN,QUE', string(qso.QTHString), 'a comma alone does not make a park list');
   CheckEquals('', string(qso.RcvdParks), 'no list');
   SetReceivedQTHText(qso, 'ABCDEFGHIJKLMN');
   CheckEquals('ABCDEFGHIJ', string(qso.QTHString), 'ten characters, as before');
   SetReceivedQTHText(qso, AnsiString(Parks(40)));
   CheckEquals('US-10001', ReceivedParkList(qso), 'a longer list than any TR4W writes: one whole park');
end;

procedure TReceivedParksTests.Test_ANumberAloneIsAParkOfOurCountry;
var
   savedCountry: string;

   function ParksOf(const aCountry, aMyPark, aTyped: string): string;
   var
      rx: ContestExchange;
   begin
      Settings.My.Country := aCountry;
      Settings.TryOverrideForContest('MY PARK', aMyPark);
      rx.Clear;
      CheckTrue(ProcessRSTAndPOTAPark(ShortString(aTyped), rx), aTyped);
      Result := ReceivedParkList(rx);
   end;

begin
   BeginTest('Test_ANumberAloneIsAParkOfOurCountry');
   savedCountry := string(Settings.My.Country);
   (* MY PARK counts only while a contest with parks is open (issue 512). *)
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      CheckEquals('US-2253,US-4572,US-10180', ParksOf('K', '', '2253 4572 10180'), 'a hunter in the US');
      CheckEquals('CA-1234', ParksOf('VE', '', '1234'), 'a hunter in Canada');
      CheckEquals('US-1234', ParksOf('KL', '', '1234'), 'Alaska''s parks are US');
      CheckEquals('CA-1234', ParksOf('K', 'CA-0001', '1234'), 'MY PARK comes first');
      CheckEquals('CA-1234', ParksOf('K', '', 'CA1234'), 'a prefix typed stands');
      CheckEquals('', ParksOf('K', '', '59'), 'a report is no park');
      CheckEquals('', ParksOf('', '', '1234'), 'no country known: nothing assumed');
   finally
      Settings.My.ClearContestOverride(sfPark);
      Settings.My.Country := savedCountry;
      RestoreSession;
   end;
end;

procedure TReceivedParksTests.Test_WhatAnOperatorTypesInTheParksBox;
begin
   BeginTest('Test_WhatAnOperatorTypesInTheParksBox');
   CheckEquals('US-0663,US-1234', TypedParksAsList('US-0663 US-1234', ''), 'spaces');
   CheckEquals('US-0663,US-1234', TypedParksAsList(' us-0663 , us1234 ', ''), 'commas, no dash, lower case');
   CheckEquals('US-0663,US-1234', TypedParksAsList('US-0663,1234', 'US-0001'), 'digits take My Park''s prefix');
   CheckEquals('US-0663', TypedParksAsList('US-0663', ''), 'one');
   CheckEquals('', TypedParksAsList('US-0663 PA', ''), 'one bad piece refuses all of it');
   CheckEquals('', TypedParksAsList('', ''), 'nothing');
end;

(* THROUGH THE REAL ENGINE, as an operator enters it: ONE accepted record. *)
procedure TReceivedParksTests.Test_EntryMakesOneRecordOfEveryPark;
var
   rx: ContestExchange;
   i: integer;
begin
   BeginTest('Test_EntryMakesOneRecordOfEveryPark');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      for i := 0 to High(COUNTS) do
         begin
         CheckTrue(Enter('K6RB', Typed(COUNTS[i]), rx),
                   IntToStr(COUNTS[i]) + ' parks are accepted: ' + ExchangeErrorMessage);
         CheckEquals(Parks(COUNTS[i]), ReceivedParkList(rx), 'all of them in the record');
         CheckEquals('US-10001', string(rx.QTHString), 'the first is its QTH');
         ContestIdentity(POTA).ScoreQSO(rx);
         CheckEquals(1, rx.QSOPoints, 'and it is one point');
         CheckTrue(Length(Typed(COUNTS[i])) <= ContestIdentity(POTA).ExchangeEntryMaxLength,
                   'and the exchange box takes it: ' + IntToStr(Length(Typed(COUNTS[i]))));
         end;

      CheckTrue(Enter('K6RB', '57 US-0663,US-1234', rx), 'commas');
      CheckEquals('US-0663,US-1234', ReceivedParkList(rx), 'the same');
      CheckTrue(Enter('K6RB', 'US-0663 PA US-1234', rx), 'a state between them');
      CheckEquals('US-0663,US-1234', ReceivedParkList(rx), 'both parks');
      CheckEquals('PA', string(rx.DomesticQTH), 'and the state');
   finally
      RestoreSession;
   end;
end;

(* THE SAME RECORD VARIABLE, as MainUnit's ReceivedData is: what the last
   contact left in it is not in the next. *)
procedure TReceivedParksTests.Test_AContactAfterAnNferHasNoParks;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AContactAfterAnNferHasNoParks');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      rx := Default(ContestExchange);
      CheckTrue(Enter('K6RB', '59 US-0663 US-1234', rx), 'a two-fer');
      CheckTrue(ProcessExchange('59 PA', rx), 'then a hunter, into the same record');
      CheckEquals('', ReceivedParkList(rx), 'no park');
      CheckEquals('', string(rx.RcvdParks), 'and no list left behind');
      CheckTrue(ProcessExchange('59 US-9999', rx), 'then one park');
      CheckEquals('US-9999', ReceivedParkList(rx), 'that park alone');
   finally
      RestoreSession;
   end;
end;

(* THE LONGEST TEXT THE ENGINE TAKES, 160 CHARACTERS OF THE SHORTEST FORM a
   park can be typed in, is 32 references -- 255 characters with their
   commas, exactly what a record holds. So an entry is never refused for its
   length; Edit QSO's box can be. *)
procedure TReceivedParksTests.Test_TheMostThatCanBeTypedFits;
var
   rx: ContestExchange;
   text: string;
   i: integer;
begin
   BeginTest('Test_TheMostThatCanBeTypedFits');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      CheckTrue(Settings.TryOverrideForContest('MY PARK', 'US-0001'), 'this log''s park');
      text := '';
      for i := 1 to 32 do
         begin
         text := text + IntToStr(1000 + i) + ' ';
         end;
      CheckEquals(160, Length(text), 'the longest exchange');
      rx := Default(ContestExchange);
      CheckTrue(ProcessExchange(ShortString(text), rx), 'accepted: ' + ExchangeErrorMessage);
      CheckEquals(32, Length(SplitPOTAParkList(ReceivedParkList(rx))), 'every one of them kept');
   finally
      Settings.My.ClearContestOverride(sfPark);
      RestoreSession;
   end;
end;

(* SAVED, READ, EDITED, READ AGAIN -- one row each time. *)
procedure TReceivedParksTests.Test_TheLogKeepsEveryPark;
var
   db: TLogDatabase;
   repo: TLogRepository;
   qso: ContestExchange;
   back: ContestExchange;
   fn: string;
   ids: array[0..High(COUNTS)] of Int64;
   i: integer;
begin
   BeginTest('Test_TheLogKeepsEveryPark');
   fn := TempLogName('parks.db');
   Scrub(fn);
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      repo := TLogRepository.Create(db);
      try
         for i := 0 to High(COUNTS) do
            begin
            ids[i] := repo.SaveQSO(PotaRow('K6RB', Parks(COUNTS[i]), 10 + i));
            end;
         repo.Commit;
         CheckEquals(Length(COUNTS), repo.QSOCount, 'one row for each contact');
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;

   (* CLOSED AND OPENED AGAIN, as the next start does. *)
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         for i := 0 to High(COUNTS) do
            begin
            back := Default(ContestExchange);
            CheckTrue(repo.LoadQSO(ids[i], back), 'the row reads');
            CheckEquals(Parks(COUNTS[i]), ReceivedParkList(back), 'every park, after a restart');
            end;

         (* THE EDIT: a park taken out, then all of them. *)
         qso := back;
         CheckTrue(SetReceivedParks(qso, 'US-10001,US-10003'), 'two of the ten');
         CheckTrue(repo.UpdateQSO(ids[High(COUNTS)], qso), 'the edit is written');
         repo.Commit;
         CheckTrue(repo.LoadQSO(ids[High(COUNTS)], back), 'and read');
         CheckEquals('US-10001,US-10003', ReceivedParkList(back), 'as edited');
         SetReceivedQTHText(qso, '');
         CheckTrue(repo.UpdateQSO(ids[High(COUNTS)], qso), 'no park at all');
         repo.Commit;
         CheckTrue(repo.LoadQSO(ids[High(COUNTS)], back), 'read');
         CheckEquals('', ReceivedParkList(back), 'none');
      finally
         repo.Free;
      end;
   finally
      db.Free;
      Scrub(fn);
   end;
end;

(* TWO STATIONS OF A MULTI-OP: the row is framed, taken apart and stored in
   the other log. The column was always sent whole; the record cut it. *)
procedure TReceivedParksTests.Test_TheWireCarriesEveryPark;
var
   sender, receiver: TLogDatabase;
   senderRepo, receiverRepo: TLogRepository;
   got: ContestExchange;
   fnA, fnB, why: string;
   rowId, newRowId: Int64;
   values, taken: TWireValues;
   msg, payload: TBytes;
   nul: integer;
   who: Byte;
   wire: TWireColumns;
begin
   BeginTest('Test_TheWireCarriesEveryPark');
   wire := QsoWireColumns;
   fnA := TempLogName('parks_sender.db');
   fnB := TempLogName('parks_receiver.db');
   Scrub(fnA);
   Scrub(fnB);
   sender := TLogDatabase.Create;
   receiver := TLogDatabase.Create;
   try
      sender.CreateNew(fnA);
      receiver.CreateNew(fnB);
      senderRepo := TLogRepository.Create(sender);
      receiverRepo := TLogRepository.Create(receiver);
      try
         rowId := senderRepo.SaveQSO(PotaRow('K6RB', Parks(10), 1));
         senderRepo.Commit;
         CheckTrue(senderRepo.ReadWireValues(rowId, values, nul), 'the sender''s row reads');
         msg := BuildWireMessage(NET_WIRE_QSO_ID, 2, wire, values);
         payload := Copy(msg, 6, Length(msg) - 6);
         CheckTrue(TakeWireMessage(wire, payload, who, taken, why) = wtOk, 'taken apart: ' + why);
         CheckTrue(receiverRepo.SaveWireRow(taken, 77, 1, '', newRowId) = wsInserted, 'stored');
         receiverRepo.Commit;
         got := Default(ContestExchange);
         CheckTrue(receiverRepo.LoadQSO(newRowId, got), 'read back');
         CheckEquals(Parks(10), ReceivedParkList(got), 'all ten parks at the other station');
      finally
         receiverRepo.Free;
         senderRepo.Free;
      end;
   finally
      receiver.Free;
      sender.Free;
      Scrub(fnA);
      Scrub(fnB);
   end;
end;

(* THE THREE TAGS AND THE SRX_STRING, then the same text read back in. *)
procedure TReceivedParksTests.Test_ADIFOutAndBack;
var
   contest: TContestBase;
   qso: ContestExchange;
   back: ContestExchange;
   fields: TADIFFieldList;
   temps: TADIFRecordTemps;
   tags: string;
   i: integer;
begin
   BeginTest('Test_ADIFOutAndBack');
   contest := ContestIdentity(POTA);
   for i := 0 to High(COUNTS) do
      begin
      qso := PotaRow('K6RB', Parks(COUNTS[i]), i);
      tags := contest.EmitADIFContestFields(qso);
      CheckEquals(EmitADIFField('SIG', 'POTA') +
                  EmitADIFField('SIG_INFO', Parks(COUNTS[i])) +
                  EmitADIFField('POTA_REF', Parks(COUNTS[i])),
                  tags, IntToStr(COUNTS[i]) + ' parks, one record');
      CheckEquals(Parks(COUNTS[i]), contest.FormatADIFReceivedExchange(qso, True), 'SRX_STRING');

      InitContestExchangeForParse(back);
      ParseADIFFieldsList('<CALL:4>K6RB <BAND:3>20m <MODE:2>CW <QSO_DATE:8>20261221 ' +
                          '<TIME_ON:4>1230 ' + tags + '<EOR>', fields);
      ApplyADIFFieldsToExchange(fields, back, temps);
      back.ceContest := ContestHandleOf(POTA);
      contest.ApplyADIFImport(temps, NeutralADIFImportSession, back);
      CheckEquals(Parks(COUNTS[i]), ReceivedParkList(back), 'and back in, one record with all of them');
      end;

   (* A PARK AND A STATE, OUT AND BACK: both survive. *)
   qso := PotaRow('K6RB', 'US-1880', 1);
   qso.DomesticQTH := 'FL';
   tags := contest.EmitADIFExchangeFields(Default(TMyStationExchange), qso, True) +
           contest.EmitADIFContestFields(qso);
   InitContestExchangeForParse(back);
   ParseADIFFieldsList('<CALL:4>K6RB ' + tags + '<EOR>', fields);
   CheckEquals('FL', ADIFFieldValue(fields, 'STATE'), 'the state is exported');
   ApplyADIFFieldsToExchange(fields, back, temps);
   contest.ApplyADIFImport(temps, NeutralADIFImportSession, back);
   CheckEquals('US-1880', ReceivedParkList(back), 'the park is back');
   CheckEquals('FL', string(back.DomesticQTH), 'and so is the state');

   (* ANOTHER LOGGER'S RECORD: SIG and SIG_INFO alone, a space after the comma. *)
   InitContestExchangeForParse(back);
   ParseADIFFieldsList('<CALL:4>K6RB <SIG:4>POTA <SIG_INFO:16>US-0663, us-1234 <EOR>', fields);
   ApplyADIFFieldsToExchange(fields, back, temps);
   contest.ApplyADIFImport(temps, NeutralADIFImportSession, back);
   CheckEquals('US-0663,US-1234', ReceivedParkList(back), 'a list in SIG_INFO');

   CheckEquals('US-0663,US-1234', ResolvePOTAParkFromADIF('US-0663,US-1234', '', ''), 'POTA_REF is a list');
   CheckEquals('US-5678', ResolvePOTAParkFromADIF('US-0663,junk', 'POTA', 'US-5678'),
               'a list with a bad piece is none; SIG_INFO is read');
end;

(* 'US-4562@US-CA' WORKED -- issue 400: typed, stored, exported, imported. *)
procedure TReceivedParksTests.Test_AParkWithItsLocation;
var
   contest: TContestBase;
   qso: ContestExchange;
   rx: ContestExchange;
   back: ContestExchange;
   fields: TADIFFieldList;
   temps: TADIFRecordTemps;
   hadMode: ModeType;
   hadUpdate: boolean;
   typed: Str80;
begin
   BeginTest('Test_AParkWithItsLocation');
   contest := ContestIdentity(POTA);

   qso := Default(ContestExchange);
   CheckTrue(SetReceivedParks(qso, 'us-4562@us-ca'), 'taken');
   CheckEquals('US-4562', string(qso.QTHString), 'the QTH is the park');
   CheckEquals('US-4562@US-CA', ReceivedParkList(qso), 'the location is kept');

   CheckTrue(SetReceivedParks(qso, 'US-1234,US-4562@US-CA'), 'in a list');
   CheckEquals('US-1234,US-4562@US-CA', ReceivedParkList(qso), 'whole');
   CheckEquals('US-1234', string(qso.QTHString), 'the first park');

   CheckTrue(SetReceivedParks(qso, 'US-4562,US-1234,US-4562@US-CA,US-1234'), 'named twice');
   CheckEquals('US-4562@US-CA,US-1234', ReceivedParkList(qso),
               'one park, with the location it was given');

   (* THE LOG'S COLUMN, OUT AND BACK. *)
   SetReceivedParks(qso, 'US-4562@US-CA');
   back := Default(ContestExchange);
   SetReceivedQTHText(back, ReceivedQTHText(qso));
   CheckEquals('US-4562', string(back.QTHString), 'the park');
   CheckEquals('US-4562@US-CA', ReceivedParkList(back), 'and its location');
   back.QTHString := 'US-9999';
   CheckEquals('US-9999', ReceivedParkList(back), 'a stale location is never read');

   (* TYPED. *)
   CheckEquals('US-4562@US-CA,US-1234', TypedParksAsList('4562@us-ca, us1234', 'US-0663'),
               'the parks box');
   CheckEquals('', TypedParksAsList('US-4562@California', 'US-0663'), 'no location code');
   rx := Default(ContestExchange);
   (* A report is read for the mode, so the mode is stated here. *)
   hadMode := ActiveMode;
   ActiveMode := Phone;
   try
      CheckTrue(ProcessRSTAndPOTAPark('57 us-4562@us-ca', rx), 'the exchange box');
   finally
      ActiveMode := hadMode;
   end;
   CheckEquals('US-4562@US-CA', ReceivedParkList(rx), 'as sent');
   CheckEquals(57, rx.RSTReceived, 'beside the report received');

   (* THE CALL IS NOT READ OUT OF IT: Enter first looks in the exchange for a
     corrected call. Found by the GUI case parks-state. *)
   CheckFalse(LooksLikeACallSign('US-4562@US-OR'), 'a located park is no call');
   hadUpdate := Settings.CallWindow.CallsignUpdateEnable;
   Settings.CallWindow.CallsignUpdateEnable := True;
   try
      typed := '599 US-4562@US-OR';
      CheckEquals('', string(GetCorrectedCallFromExchangeString(typed)), 'no call in the exchange');
      CheckEquals('599 US-4562@US-OR', string(typed), 'and it is left as typed');
      typed := '599 US-4562@US-OR K1ABC';
      CheckEquals('K1ABC', string(GetCorrectedCallFromExchangeString(typed)),
                  'a real corrected call beside it is still found');
   finally
      Settings.CallWindow.CallsignUpdateEnable := hadUpdate;
   end;

   (* ADIF: the location belongs to POTA_REF alone. *)
   qso := PotaRow('K6RB', 'US-4562@US-CA,US-1234', 1);
   CheckEquals(EmitADIFField('SIG', 'POTA') +
               EmitADIFField('SIG_INFO', 'US-4562,US-1234') +
               EmitADIFField('POTA_REF', 'US-4562@US-CA,US-1234'),
               contest.EmitADIFContestFields(qso), 'the three tags');
   InitContestExchangeForParse(back);
   ParseADIFFieldsList('<CALL:4>K6RB ' + contest.EmitADIFContestFields(qso) + '<EOR>', fields);
   ApplyADIFFieldsToExchange(fields, back, temps);
   back.ceContest := ContestHandleOf(POTA);
   contest.ApplyADIFImport(temps, NeutralADIFImportSession, back);
   CheckEquals('US-4562@US-CA,US-1234', ReceivedParkList(back), 'and back in');
end;

(* THE SHAPE: ADIF 3.1.8's POTARef, xxxx-nnnnn[@yyyyyy]. *)
procedure TReceivedParksTests.Test_ALocatedReference;
var
   park: string;
   location: string;
begin
   BeginTest('Test_ALocatedReference');
   CheckTrue(SplitPOTAReference('US-4562@US-CA', park, location), 'a located one');
   CheckEquals('US-4562', park, 'its park');
   CheckEquals('US-CA', location, 'its location');
   CheckTrue(SplitPOTAReference('US-4562', park, location), 'a plain one');
   CheckEquals('', location, 'has none');
   CheckTrue(IsPOTAReference('GB-0349@GB-ENG'), 'three letters');
   CheckTrue(IsPOTAReference('FR-0001@FR-2A'), 'a digit');
   CheckFalse(IsPOTAReference('US-4562@'), 'nothing after the @');
   CheckFalse(IsPOTAReference('US-4562@CA'), 'a state alone');
   CheckFalse(IsPOTAReference('US-4562@US-CALI'), 'too long');
   CheckFalse(IsPOTAReference('@US-CA'), 'no park');
   CheckFalse(IsPOTAReference('US-4562@US-CA@US-OR'), 'two');
   CheckFalse(IsValidPOTAPark('US-4562@US-CA'), 'and MY PARK still takes no location');
   CheckEquals('US-4562', POTAParkOfReference('US-4562@US-CA'), 'the park alone');
   CheckEquals('W1AW', POTAParkOfReference('W1AW'), 'anything else unchanged');
   CheckEquals('US-4562,US-1234', ParksWithoutLocation('US-4562@US-CA, US-1234'), 'of a list');
   CheckEquals('CA', StateOfPOTAReferences('US-1234,US-4562@US-CA'), 'the state it names');
   CheckEquals('', StateOfPOTAReferences('GB-0349@GB-ENG'), 'no state');
   CheckEquals('', StateOfPOTAReferences('US-1234'), 'none given');
end;

function ListsParks(const rec: ContestExchange): boolean;
begin
   Result := ContestIdentity(rec.ceContest).OffersParkTools;
end;

function WritesNoCounty(const rec: ContestExchange): boolean;
begin
   Result := False;
end;

function NoCounty(const rec: ContestExchange): string;
begin
   Result := '';
end;

(* A LOG MADE BEFORE ISSUE 399. Nothing rewrites its rows; the export makes
   one record of a contact, as a new log does. *)
procedure TReceivedParksTests.Test_AnOldLogsRowPerParkIsOneRecord;
var
   records: TContestExchangeArray;
   facts: TQsoMyFactsArray;
   sent, setIds: TSentExchangeArray;
   extras: TADIFRecordExtras;

   procedure Row(const aCall, aQTH, aSet: string; const aXQSO: boolean = False);
   var
      n: integer;
   begin
      n := Length(records);
      SetLength(records, n + 1);
      SetLength(facts, n + 1);
      SetLength(sent, n + 1);
      SetLength(setIds, n + 1);
      records[n] := PotaRow(aCall, aQTH, n);
      records[n].ceXQSO := aXQSO;
      facts[n] := NotCapturedMyFacts;
      sent[n] := '';
      setIds[n] := AnsiString(aSet);
   end;

begin
   BeginTest('Test_AnOldLogsRowPerParkIsOneRecord');
   Row('K6RB', 'US-0663', 'S1');
   Row('K6RB', 'US-1234', 'S1');
   Row('K6RB', 'US-5678', 'S1');
   Row('W1AW', 'US-0663', 'S2');
   (* ONE PARK OF THREE MARKED X-QSO, the first of them: the two that count
     are one record, and the one that does not stays apart. *)
   Row('N6TR', 'US-0001', 'S3', True);
   Row('N6TR', 'US-0002', 'S3');
   Row('N6TR', 'US-0003', 'S3');
   (* A ROW EDITED TO NO PARK stays a record: nothing is dropped. *)
   Row('K5ZD', 'US-0004', 'S4');
   Row('K5ZD', 'PA', 'S4');
   Row('K5ZD', 'US-0005', 'S4');

   MergeLinkedADIFContacts(records, facts, sent, setIds,
                           @WritesNoCounty, @ListsParks, @NoCounty, extras);
   CheckEquals(6, Length(records), 'ten rows are six records');
   CheckEquals(6, Length(facts), 'the station array in step');
   CheckEquals(6, Length(extras), 'and the extras');
   CheckEquals('US-0663,US-1234,US-5678', ReceivedParkList(records[0]), 'three rows, one record');
   CheckEquals('US-0663', ReceivedParkList(records[1]), 'a single park');
   CheckEquals('US-0001', ReceivedParkList(records[2]), 'the X-QSO row alone');
   CheckTrue(records[2].ceXQSO, 'still an X-QSO');
   CheckEquals('US-0002,US-0003', ReceivedParkList(records[3]), 'the two that count');
   CheckFalse(records[3].ceXQSO, 'and they do count');
   CheckEquals('US-0004,US-0005', ReceivedParkList(records[4]), 'the parks of the edited set');
   CheckEquals('PA', string(records[5].QTHString), 'and its other row, kept');
end;

procedure TReceivedParksTests.Test_OnlyPOTAHasTheWiderExchangeBox;
var
   identities: TContestIdentityList;
   k: integer;
   want: integer;
begin
   BeginTest('Test_OnlyPOTAHasTheWiderExchangeBox');
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      want := 35;
      if IsLegacyContest(identities[k], POTA) then
         begin
         want := 120;
         end;
      CheckEquals(want, identities[k].ExchangeEntryMaxLength,
                  ContestWho(identities[k]) + ': characters in the exchange box');
      end;
end;

(* CTRL-T, "REPEAT LAST LOCATION (2ND OP)" -- issue 505 (NY4I, 2026-12-22): a
   contact at a park, then one at no park, and Ctrl-T put back the first
   contact's park. What it puts back is where the LAST LOGGED contact was
   (MainUnit.LocationToRepeat; the next test): its parks and its state, no
   report; nothing only when it gave neither. *)
procedure TReceivedParksTests.Test_CtrlTRepeatsTheLastContactsLocation;
var
   rx: ContestExchange;
begin
   BeginTest('Test_CtrlTRepeatsTheLastContactsLocation');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      CheckTrue(Enter('K6RB', '579 US-0663 US-1234', rx), 'a two-fer');
      CheckEquals('US-0663 US-1234', RepeatedLocationText(rx), 'both parks, as the box takes them');
      CheckTrue(Enter('K6RB', '599 US-4562@US-CA', rx), 'a park with its location');
      CheckEquals('US-4562@US-CA', RepeatedLocationText(rx), 'with its location');
      CheckTrue(Enter('K6RB', '599 PA', rx), 'a hunter at no park');
      CheckEquals('PA', RepeatedLocationText(rx), 'no park: the state he gave');
      CheckTrue(Enter('K6RB', '599 US-1880 FL', rx), 'a park and a state');
      CheckEquals('US-1880 FL', RepeatedLocationText(rx), 'both, parks first');
      CheckTrue(Enter('K6RB', '599', rx), 'a report and nothing else');
      CheckEquals('', RepeatedLocationText(rx), 'no park, no state: nothing to repeat');

      (* WHAT IS PUT BACK IS AN EXCHANGE THE ENGINE TAKES, and the second
         operator's report may be typed after it. *)
      CheckTrue(Enter('K6RB', 'US-0663 US-1234 579', rx), 'the parks, then a CW report');
      CheckEquals('US-0663,US-1234', ReceivedParkList(rx), 'the same parks');
      (* The first report typed is the one sent, the second the one received
         (ProcessRSTAndPOTAPark), wherever they stand among the parks. *)
      CheckEquals(579, Integer(rx.RSTReceived), 'and the report typed after them');
   finally
      RestoreSession;
   end;
end;

procedure TReceivedParksTests.CheckRepeats(const aLocation, aWhat: string);
var
   location, refusal: string;
begin
   CheckTrue(LocationToRepeat(location, refusal), aWhat + ': there is something to repeat');
   CheckEquals(aLocation, location, aWhat);
   CheckEquals('', refusal, aWhat + ': and no refusal');
end;

procedure TReceivedParksTests.CheckRepeatsNothing(const aRefusal, aWhat: string);
var
   location, refusal: string;
begin
   CheckFalse(LocationToRepeat(location, refusal), aWhat + ': nothing to repeat');
   CheckEquals('', location, aWhat + ': fills nothing');
   CheckEquals(aRefusal, refusal, aWhat);
end;

(* A CONTACT LOGGED AT THIS STATION, through the store's live append. *)
procedure TReceivedParksTests.LogHere(const aParks, aState: string; aSeq: integer);
var
   qso: ContestExchange;
begin
   qso := PotaRow('K6RB', aParks, aSeq);
   qso.ceComputerID := Settings.Computer.Id;
   qso.DomesticQTH := ShortString(aState);
   CheckTrue(LogStoreAppendQSO(qso), 'logged: ' + aParks + ' ' + aState);
end;

(* THE CONTACT IS READ FROM THE LOG WHEN CTRL-T IS PRESSED -- issue 510 (NY4I,
   2026-12-22): a park corrected in Edit QSO was repeated as first logged. On
   a real store and its real edit path (LogStoreUpdateQSOAtIndex, what Edit
   QSO's Save calls). *)
procedure TReceivedParksTests.Test_CtrlTReadsTheContactFromTheLog;
var
   savedName, savedPath: string;
   savedSilent: boolean;
   savedContest: TContestHandle;
   savedId: AnsiChar;
   qso: ContestExchange;
   peer: TWireValues;
   rowId: Int64;
   save: TWireSave;
   db: TLogDatabase;
   found: TSearchRec;

   procedure OpenLog(const aLeaf: string);
   begin
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, TempLogName(aLeaf));
      SetCharBuffer(TR4W_LOG_PATH_NAME, IncludeTrailingPathDelimiter(FDir));
      CheckTrue(LogStoreEnsureOpen, 'the log opens');
   end;

begin
   BeginTest('Test_CtrlTReadsTheContactFromTheLog');
   LogStoreClose;
   savedName := CharBufferText(TR4W_LOG_FILENAME);
   savedPath := CharBufferText(TR4W_LOG_PATH_NAME);
   savedSilent := tSilentExport;
   savedContest := Contest;
   savedId := Settings.Computer.Id;
   try
      tSilentExport := True;
      Contest := ContestHandleOf(POTA);
      Settings.Computer.Id := 'A';
      OpenLog('repeat1.trw');
      CheckRepeatsNothing(SRepeatParksNone, 'nothing logged since the log was opened');

      (* THE PARK CORRECTED. *)
      LogHere('US-1880,US-4345', '', 1);
      CheckRepeats('US-1880 US-4345', 'as logged');
      CheckTrue(LogSourceReadAtIndex(0, qso), 'Edit QSO reads the row');
      CheckTrue(SetReceivedParks(qso, 'US-1880,US-4346'), 'the park corrected');
      CheckTrue(LogStoreUpdateQSOAtIndex(0, qso), 'and saved');
      CheckRepeats('US-1880 US-4346', 'the corrected park');

      (* THE STATE CORRECTED, and then the contact left with neither. *)
      LogHere('US-0663', 'PA', 2);
      CheckRepeats('US-0663 PA', 'the newer contact');
      CheckTrue(LogSourceReadAtIndex(1, qso), 'read for the edit');
      qso.DomesticQTH := 'FL';
      CheckTrue(LogStoreUpdateQSOAtIndex(1, qso), 'the state saved');
      CheckRepeats('US-0663 FL', 'the corrected state');
      LogHere('', '', 3);
      CheckRepeatsNothing(SRepeatParksNone, 'a contact with neither, never the one before it');

      (* THE NETWORK'S CONTACTS ARE NOT OURS, whichever way they are stored:
        a peer's row as it arrives (LogStoreSaveWireRow), and a record of
        another computer id through the append. *)
      LogHere('US-4562', '', 4);
      CheckTrue(LogStoreReadWireValues(LogStoreNewestRowId, peer), 'a row to send');
      peer[QsoWireColumns.IndexOfName('guid')] := '01900000-0000-7000-8000-000000000510';
      LogHere('US-1234', '', 5);
      CheckTrue(LogStoreSaveWireRow(peer, 510, 1, rowId, save), 'a peer''s contact arrives');
      CheckTrue(save = wsInserted, 'and is the newest row');
      CheckEquals(rowId, LogStoreNewestRowId, 'of this log');
      CheckRepeats('US-1234', 'still our own last contact');
      qso := PotaRow('K6RB', 'US-9999', 6);
      qso.ceComputerID := 'B';
      CheckTrue(LogStoreAppendQSO(qso), 'a record of another station');
      CheckRepeats('US-1234', 'our own, still');

      (* A NOTE IS NOT A CONTACT. *)
      qso := PotaRow('K6RB', '', 7);
      qso.ceRecordKind := rkNote;
      CheckTrue(LogStoreAppendQSO(qso), 'a note');
      CheckRepeats('US-1234', 'the contact before the note');

      (* DELETED: said, and never an older contact. Undeleted, it is back. *)
      LogHere('US-0663', '', 8);
      CheckTrue(LogSourceReadFromEnd(1, qso), 'the newest row');
      qso.ceQSO_Deleted := True;
      CheckTrue(LogStoreUpdateNewestQSO(qso), 'deleted, as Alt-Y does');
      CheckRepeatsNothing(SRepeatParksDeleted, 'the contact was deleted');
      qso.ceQSO_Deleted := False;
      CheckTrue(LogStoreUpdateNewestQSO(qso), 'and restored');
      CheckRepeats('US-0663', 'the restored contact');

      (* A READ THAT FAILS. Another connection changes the schema, and the
        store's prepared SELECT cannot run again (FPC prepares with the
        legacy call, which never prepares twice). *)
      db := TLogDatabase.Create;
      try
         db.Open(LogDatabaseFileName(TempLogName('repeat1.trw')));
         db.Connection.ExecuteDirect('CREATE TABLE test_510 (id INTEGER PRIMARY KEY)');
         db.Transaction.Commit;
      finally
         db.Free;
      end;
      CheckRepeatsNothing(SEditQSOCannotRead, 'the log could not be read');

      (* ANOTHER LOG, and the first one opened again as a restart does. *)
      OpenLog('repeat2.trw');
      CheckRepeatsNothing(SRepeatParksNone, 'another log: not the last log''s contact');
      LogHere('US-10001', '', 9);
      CheckRepeats('US-10001', 'its own');
      OpenLog('repeat1.trw');
      CheckRepeatsNothing(SRepeatParksNone, 'nothing is remembered across a restart');
   finally
      LogStoreClose;
      LogStoreForgetFailureForTests;
      SetCharBuffer(TR4W_LOG_FILENAME, savedName);
      SetCharBuffer(TR4W_LOG_PATH_NAME, savedPath);
      tSilentExport := savedSilent;
      Contest := savedContest;
      Settings.Computer.Id := savedId;
      if (FDir <> '') and (FindFirst(TempLogName('repeat*'), faAnyFile, found) = 0) then
         begin
         repeat
            Scrub(TempLogName(found.Name));
         until FindNext(found) <> 0;
         FindClose(found);
         end;
   end;
end;

(* POTA'S REPORTS (NY4I, 2026-12-22): a report alone is the one RECEIVED, as
   in every other contest (POTA alone stored it as the one sent);
   'sent/received' logs both, '559/' the one sent, '/549' the one received;
   two plain reports are refused. On CW, Enter's mode. *)
procedure TReceivedParksTests.Test_AReportAloneIsTheOneReceived;
var
   rx: ContestExchange;
begin
   BeginTest('Test_AReportAloneIsTheOneReceived');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      CheckTrue(Enter('K6RB', '559 US-1880', rx), 'a report alone');
      CheckEquals(559, Integer(rx.RSTReceived), 'is the one received');
      CheckEquals(599, Integer(rx.RSTSent), 'and the one sent is the default');

      CheckTrue(Enter('K6RB', '559/549 US-1880', rx), 'sent/received');
      CheckEquals(559, Integer(rx.RSTSent), 'the first is sent');
      CheckEquals(549, Integer(rx.RSTReceived), 'the second received');

      CheckTrue(Enter('K6RB', '559/ CA', rx), 'sent and a slash');
      CheckEquals(559, Integer(rx.RSTSent), '559/ is the one sent');
      CheckEquals(599, Integer(rx.RSTReceived), 'and received is the default');
      CheckEquals('CA', string(rx.DomesticQTH), 'the state still read');

      (* PROBE: the parser alone, then the engine. *)
      rx := Default(ContestExchange);
      CheckTrue(ProcessRSTAndPOTAPark('/549 US-1880', rx), 'the parser: a slash and received');
      CheckEquals(549, Integer(rx.RSTReceived), 'the parser: /549 is 549 received');
      CheckTrue(Enter('K6RB', '/549 US-1880', rx), 'a slash and received');
      CheckEquals(599, Integer(rx.RSTSent), '/549: sent is the default');
      CheckEquals(549, Integer(rx.RSTReceived), 'and 549 received');

      CheckFalse(Enter('K6RB', '559 549 US-1880', rx), 'two plain reports');
      CheckEquals(SPOTATwoReports, ExchangeErrorMessage, 'are refused, in words');
      CheckFalse(Enter('K6RB', '559/549 539', rx), 'a pair and another received');
      CheckEquals(SPOTATwoReports, ExchangeErrorMessage, 'refused the same way');
      CheckFalse(Enter('K6RB', '559/699', rx), 'a pair whose half is no report');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  'is refused, naming it');

      (* THE ON-DECK CALL (LogWind.LookForOnDeckCall) runs before any contest
         reads the exchange: a '/' word with a letter is still the station
         worked next, and an all-digit one is a report. *)
      CheckTrue(Enter('K6RB', '559 US-1880 /W1AW', rx), 'a report, a park and an on-deck call');
      CheckEquals('W1AW', string(OnDeckCall), 'the on-deck call is taken');
      CheckEquals('US-1880', ReceivedParkList(rx), 'and the park stays');
      CheckEquals(559, Integer(rx.RSTReceived), 'and the report');
      CheckTrue(Enter('K6RB', '/549 US-1880 /W1AW', rx), 'a /report and an on-deck call');
      CheckEquals('W1AW', string(OnDeckCall), 'the call is on deck');
      CheckEquals(549, Integer(rx.RSTReceived), 'and /549 is the report received');
   finally
      RestoreSession;
   end;
end;

procedure TReceivedParksTests.RunAllTests;
begin
   Test_AListIsKeptWhole;
   Test_AListTooLongIsRefusedNotCut;
   Test_AStaleListIsNeverRead;
   Test_AQTHReadBackFromTheLog;
   Test_WhatAnOperatorTypesInTheParksBox;
   Test_ANumberAloneIsAParkOfOurCountry;
   Test_EntryMakesOneRecordOfEveryPark;
   Test_AContactAfterAnNferHasNoParks;
   Test_TheMostThatCanBeTypedFits;
   Test_TheLogKeepsEveryPark;
   Test_TheWireCarriesEveryPark;
   Test_ADIFOutAndBack;
   Test_AParkWithItsLocation;
   Test_ALocatedReference;
   Test_AnOldLogsRowPerParkIsOneRecord;
   Test_OnlyPOTAHasTheWiderExchangeBox;
   Test_CtrlTRepeatsTheLastContactsLocation;
   Test_CtrlTReadsTheContactFromTheLog;
   Test_AReportAloneIsTheOneReceived;
end;

end.
