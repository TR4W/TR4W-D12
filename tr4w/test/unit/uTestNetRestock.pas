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

(* A SERVER THAT LOST ITS LOG IS RESTOCKED FROM THE STATIONS (2026-10-28).

  NY4I moved the server to another machine with no log. His station held 83
  QSOs, all already marked sent to the old server, and nothing sent them again:
  the resend only sends rows still owed, and the catch-up only asks what the
  SERVER has that this log lacks. The push plan (uNetCatchUp.TPushPlan) asks the
  converse, from the image the catch-up already downloads.

  THE PLAN, over a REAL SQLite log in a scratch directory (uGetServerLog.
  MakePushPlan; PROTOCOL 5: rows are wire rows keyed by GUID): NY4I's own case
  (83 sent rows, three imports, two owed rows, an empty server) pushes exactly
  the 83 and counts the owed (an import is never read); a server that holds them
  all gets none; one that holds some gets the rest in log order; a QSO logged at
  ANOTHER station is NEVER pushed from here (NY4I ruling 3, 2026-11-22: only rows
  logged here, so a row an older build copied from a peer, which carries a local
  guid, is not duplicated onto the server); a second plan made after the push is
  empty; and a row the resend posted on this link is counted as owed, not pushed
  again.

  THE DECISION (SyncOnConnect): one question for both directions, none when the
  setting is on, nothing at all when both sides are complete.

  THE POSTING, through the real uNet over a writer with no socket: every packet
  is an OFFLINEQSO (not QSOINFO), no row's flag is written, nothing is queued
  for the main thread to settle, and a link that is not usable is refused.

  A LARGE BACKLOG (issue 381): a restock and a resend of thousands return
  before they are all posted and go in slices (NetServiceOutbox); a row edited
  while it waits goes as edited, order is kept, a QSO logged meanwhile goes
  live, and what was not posted is dropped with its link.

  THE WINDOW: the Send button's states, and its layout read from the .lfm.

  WHAT IT CANNOT REACH: a real server's sync port and what it does with an
  OFFLINEQSO (tools/netprobe's `restock` case, against both servers), and two
  stations. Those are BENCH_QUEUE. *)
unit uTestNetRestock;

{$I ..\..\src\tr4w.inc}

interface

uses
   SysUtils, Classes, VC, uTR4WTestFramework, uTestNetSupport, uNetCatchUp, uWireQso;

type
   TNetRestockTests = class(TNetStoreTestCase)
   public
      procedure RunAllTests; override;

   private
      (* NY4I's log: 83 networked rows already sent, three imports, two rows still
        owed. Server key of row n of the 83 is (7000, n). *)
      FSavedStationId: AnsiChar;
      procedure BeginStation;
      procedure EndStation;
      procedure SeedTheEightyThreeLog;
      function ServerRec(aId1, aId2: Cardinal): ContestExchange;
      function MakePlan(aImage: TServerLogImage): TPushPlan;
      function SourceOf(const aRelative: string): string;
      (* aCount networked rows (STATION_START, aFirst .. aFirst + aCount - 1), all
        sent and clean, in ONE transaction -- the way a long log is made. *)
      procedure SeedBulk(aFirst, aCount: integer; aSent: boolean = True);
      (* A server image holding the guids of the log's rows aSkip .. aSkip +
        aCount - 1 (in storage order). *)
      function ImageHolding(aSkip, aCount: integer): TServerLogImage;

      procedure Test_TheEightyThreeAreTheOnlyOnesPushed;
      procedure Test_AServerThatHoldsThemAllGetsNone;
      procedure Test_AServerThatHoldsSomeGetsOnlyTheRest;
      procedure Test_AQsoLoggedAtAnotherStationIsNeverPushed;
      procedure Test_ASecondPlanAfterThePushIsEmpty;
      procedure Test_ARowTheResendPostedOnThisLinkIsOwedNotPushed;
      procedure Test_ADeletedQsoIsPushedLikeTheOthers;
      procedure Test_TheDecisionIsOneQuestionOrNone;
      procedure Test_AnUpToDateLogIsPlannedQuickly;
      procedure Test_APushOfFiveThousandIsFastAndSmall;
      procedure Test_TheRestockPostsOfflineQsoAndWritesNoFlag;
      procedure Test_ARestockOnAnUnusableLinkSendsNothing;
      procedure Test_TheWindowOffersSendOnlyWhenThereIsSomething;
      procedure Test_TheWindowsControlsFitInsideIt;
      procedure Test_TheWiringIsWhatTheDesignSays;
      procedure Test_ALargeRestockLeavesTheStationWorking;
      procedure Test_WhatWasNotPostedIsDroppedWithItsLink;
      procedure Test_ALargeResendIsPostedInOrderWithTheRowAsItIs;
      procedure Test_TheTimerPostsTheBacklog;
      procedure Test_ASecondPlanKeepsWhatIsStillWaiting;
      procedure Test_AnEditAndADeleteOfAWaitingRow;
      procedure Test_ARowThatLeftTheLogIsNotCounted;
      procedure Test_ARestockThatCannotStartSaysSo;
      procedure Test_ClearingAndContestChangeDropTheBacklog;
      (* Queues the plan against an empty server. *)
      procedure QueueRestock(out aQueued: integer);
      (* One column of a logged row, by row id. *)
      function LoggedValue(aRowId: Int64; const aColumn: string): string;
      (* What Enter waits for: the commit, then the send (nothing with no link). *)
      function EnterMs(aId2: integer): double;
   end;

implementation

uses
   PostUnit, uContestRegistry, uNet, uNetClient, uNetLink, uLogStore, uLogRepository, uQsoMyFacts,
   uGetServerLog, uAppStrings, uServerLogForm, uSettingsModel, Forms, uAppTimers;

var
   (* The notices uNet showed while a test held ResendNoticeSink. *)
   GNotices: string = '';

procedure KeepNotice(const aText: string);
begin
   GNotices := GNotices + aText + '|';
end;

(* The written packets of one kind, in order, as 'S1,S2,...' without the kind. *)
function WrittenRows(aLink: TStubLink; aKind: Char): string;
var
   all: TStringList;
   i: integer;
begin
   Result := '';
   all := TStringList.Create;
   try
      all.CommaText := aLink.WrittenText;
      for i := 0 to all.Count - 1 do
         begin
         if (all[i] <> '') and (all[i][1] = AnsiChar(aKind)) then
            begin
            Result := Result + Copy(all[i], 2, MaxInt) + ',';
            end;
         end;
   finally
      all.Free;
   end;
end;

(* 'S<first>,...,S<last>,' *)
function Calls(aFirst, aLast: integer): string;
var
   i: integer;
   text: TStringBuilder;
begin
   text := TStringBuilder.Create;
   try
      for i := aFirst to aLast do
         begin
         text.Append('S').Append(i).Append(',');
         end;
      Result := text.ToString;
   finally
      text.Free;
   end;
end;

const
   (* The first half of the network key of every row of NY4I's log. *)
   STATION_START = 7000;

(* --------------------------------------------------------------------------- *)
(* builders                                                                     *)
(* --------------------------------------------------------------------------- *)

function TNetRestockTests.ServerRec(aId1, aId2: Cardinal): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.ceContest := Contest;
   Result.Callsign := ShortString('S' + IntToStr(aId2));
   Result.ceQSOID1 := aId1;
   Result.ceQSOID2 := aId2;
   Result.ceSendToServer := True;
   (* LOGGED HERE: the push only sends rows whose computer_id is this station's. *)
   Result.ceComputerID := 'A';
   Result.Band := Band20;
   Result.Mode := CW;
   Result.Frequency := 14025000;
   Result.tSysTime.qtYear := 26;
   Result.tSysTime.qtMonth := 6;
   Result.tSysTime.qtDay := 1;
   Result.tSysTime.qtHour := 12;
   Result.tSysTime.qtMinute := 30;
   Result.tSysTime.qtSecond := 15;
end;

function TNetRestockTests.LoggedValue(aRowId: Int64; const aColumn: string): string;
var
   values: TWireValues;
begin
   CheckTrue(LogStoreReadWireValues(aRowId, values), 'the row is read');
   Result := WireValue(values, aColumn);
end;

function TNetRestockTests.EnterMs(aId2: integer): double;
var
   rec: ContestExchange;
   facts: TLiveQsoFacts;
   ids: TLiveQsoRowIds;
   started: QWord;
   i: integer;
const
   (* Twenty of them, because the tick count moves in steps of about 16 ms. *)
   TIMES = 20;
begin
   started := GetTickCount64;
   for i := 0 to TIMES - 1 do
      begin
      rec := ServerRec(STATION_START + 1, aId2 + i);
      rec.ceSendToServer := False;
      CheckTrue(LogStoreAppendLiveQSOs([rec], facts, ids), 'the QSO is logged');
      SendRecordToServer(NET_WIRE_QSO_ID, rec);
      end;
   Result := (GetTickCount64 - started) / TIMES;
end;

(* THIS STATION IS 'A' for the length of a test, and the rows AppendRow stores are
  logged by it. *)
procedure TNetRestockTests.BeginStation;
begin
   FSavedStationId := Settings.Computer.Id;
   Settings.Computer.Id := 'A';
   FRowAuthor := 'A';
end;

procedure TNetRestockTests.EndStation;
begin
   Settings.Computer.Id := FSavedStationId;
end;

procedure TNetRestockTests.SeedTheEightyThreeLog;
var
   i: integer;
begin
   for i := 1 to 83 do
      begin
      AppendRow('K' + IntToStr(i), STATION_START, i, True, False);
      end;
   (* IMPORTS: no network identity (both ids 0). They are never owed and never
     pushed, whoever's computer id they carry. *)
   AppendRow('IMP1', 0, 0, False, False);
   AppendRow('IMP2', 0, 0, True, False);
   AppendRow('IMP3', 0, 0, False, False);
   (* OWED: never sent, and sent but edited since. *)
   AppendRow('OWE1', STATION_START, 901, False, False);
   AppendRow('OWE2', STATION_START, 902, True, True);
end;

(* The plan for the log as it is now, against an image. The caller frees it. *)
function TNetRestockTests.MakePlan(aImage: TServerLogImage): TPushPlan;
begin
   Result := nil;
   CheckTrue(MakePushPlan(aImage, Result), 'the log was read');
   CheckTrue(Result <> nil, 'and a plan was made');
end;

function TNetRestockTests.SourceOf(const aRelative: string): string;
var
   lines: TStringList;
begin
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(ExpandFileName(
         ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim +
         'src' + PathDelim + aRelative)));
      Result := lines.Text;
   finally
      lines.Free;
   end;
end;

procedure TNetRestockTests.SeedBulk(aFirst, aCount: integer; aSent: boolean);
var
   rec: ContestExchange;
   appends: TLogQsoAppends;
   facts: TQsoMyFacts;
   i, failedIndex: integer;
   failure: string;
begin
   facts := LogStoreCurrentMyFacts;
   facts.Source := mfsLogged;
   appends := TLogQsoAppends.Create;
   try
      for i := aFirst to aFirst + aCount - 1 do
         begin
         rec := ServerRec(STATION_START, i);
         rec.ceSendToServer := aSent;
         appends.Add(rec, facts, '');
         end;
      CheckTrue(LogStoreAppendQSOs(appends, failedIndex, failure),
                'the bulk rows are stored: ' + failure);
   finally
      appends.Free;
   end;
end;

(* A server image holding the guids of the log's rows aSkip .. aSkip + aCount - 1,
  in the order they were stored (what the server holds after those rows reached
  it). *)
function TNetRestockTests.ImageHolding(aSkip, aCount: integer): TServerLogImage;
var
   guids: TGuidArray;
   i: integer;
begin
   CheckTrue(LogStoreCollectGuids(guids), 'the log''s guids are read');
   Result := TServerLogImage.Create;
   Result.StartImage(ContestId(Contest), aCount);
   for i := aSkip to aSkip + aCount - 1 do
      begin
      Result.AddRow(MakeWireRow(guids[i], 'S' + IntToStr(i), 'A'));
      end;
end;

(* --------------------------------------------------------------------------- *)
(* the plan                                                                     *)
(* --------------------------------------------------------------------------- *)

(* NY4I'S CASE, exactly: an empty server, 83 rows already sent, imports and owed
  rows beside them. *)
procedure TNetRestockTests.Test_TheEightyThreeAreTheOnlyOnesPushed;
var
   image: TServerLogImage;
   plan: TPushPlan;
   i: integer;
begin
   BeginTest('an empty server, 83 sent rows, 3 imports and 2 owed: exactly the 83 are pushed');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedTheEightyThreeLog;
      CheckEquals(88, LogRowCount, 'the log holds 88 rows');

      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(83, plan.Count, 'the 83 are pushed');
            for i := 0 to plan.Count - 1 do
               begin
               CheckEquals('K' + IntToStr(i + 1), LoggedValue(plan.RowId(i), 'callsign'),
                           'row ' + IntToStr(i) + ' is this station''s, in log order');
               end;
            CheckEquals(0, plan.Verdicts(pvNoIdentity),
                        'the three imports are never read for the push (they are never owed)');
            CheckEquals(2, plan.Verdicts(pvOwed), 'two owed rows are left out and counted');
            CheckEquals(0, plan.Verdicts(pvRepeated), 'nothing repeated');
            CheckTrue(Pos('83 to send', PushSummary(plan)) = 1, 'the summary leads with the count: ' + PushSummary(plan));
            CheckTrue(Pos('2 still owed', PushSummary(plan)) > 0, 'and the owed: ' + PushSummary(plan));
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;

      (* THE LOG IS ONLY READ. *)
      CheckEquals(88, LogRowCount, 'no row was added');
      CheckTrue(RowSent(STATION_START, 1), 'and no flag was written');
      CheckFalse(RowSent(STATION_START, 901), 'the owed row is still owed');
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_AServerThatHoldsThemAllGetsNone;
var
   image: TServerLogImage;
   plan: TPushPlan;
begin
   BeginTest('a server that already holds them all gets none (idempotence)');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedTheEightyThreeLog;
      image := ImageHolding(0, 88);
      try
         plan := MakePlan(image);
         try
            CheckEquals(0, plan.Count, 'nothing to send');
            CheckEquals(0, plan.Verdicts(pvSend),
                        'nothing is judged sendable: the repository skips every row ' +
                        'whose guid the server holds before it is read');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_AServerThatHoldsSomeGetsOnlyTheRest;
var
   image: TServerLogImage;
   plan: TPushPlan;
begin
   BeginTest('a server that holds 30 of the 83 gets the other 53, in order');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedTheEightyThreeLog;
      image := ImageHolding(0, 30);
      try
         plan := MakePlan(image);
         try
            CheckEquals(53, plan.Count, 'the rest');
            CheckEquals('K31', LoggedValue(plan.RowId(0), 'callsign'), 'starting where the server stopped');
            CheckEquals('K83', LoggedValue(plan.RowId(52), 'callsign'), 'and ending at the last');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

(* NY4I RULING 3 (2026-11-22), reversing the 2026-10-28 rule: A ROW LOGGED AT
  ANOTHER STATION IS NEVER PUSHED FROM HERE. A row copied from a peer by an older
  build carries a local guid unlike the original's, so pushing it would duplicate
  it on the server. Only rows whose computer_id is this station's go. *)
procedure TNetRestockTests.Test_AQsoLoggedAtAnotherStationIsNeverPushed;
var
   image: TServerLogImage;
   plan: TPushPlan;
   i: integer;
begin
   BeginTest('a QSO logged at another station is never pushed from here');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      FRowAuthor := 'B';
      for i := 1 to 4 do
         begin
         AppendRow('W9R' + IntToStr(i), 9100, i, True, False);
         end;
      FRowAuthor := 'A';
      AppendRow('K1OWN', STATION_START, 1, True, False);

      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(1, plan.Count, 'only its own');
            CheckEquals('K1OWN', LoggedValue(plan.RowId(0), 'callsign'), 'and it is the one');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ASecondPlanAfterThePushIsEmpty;
var
   image, after: TServerLogImage;
   plan, second: TPushPlan;
   i: integer;
begin
   BeginTest('a second plan made after the push, from the updated image, is empty');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedTheEightyThreeLog;
      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(83, plan.Count, 'the first plan was 83');
            after := TServerLogImage.Create;
            try
               after.StartImage(ContestId(Contest), plan.Count);
               for i := 0 to plan.Count - 1 do
                  begin
                  after.AddRow(MakeWireRow(plan.Guid(i), 'S' + IntToStr(i), 'A'));
                  end;
               second := MakePlan(after);
               try
                  CheckEquals(0, second.Count, 'the server holds them now: nothing is pushed again');
               finally
                  second.Free;
               end;
            finally
               after.Free;
            end;
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

(* THE FETCH RUNS ON ITS OWN CONNECTION. A row the resend posted on this link may
  not be in the image, and the writer may already have marked it sent: it must
  not be counted as a row the server lacks. *)
procedure TNetRestockTests.Test_ARowTheResendPostedOnThisLinkIsOwedNotPushed;
var
   image: TServerLogImage;
   plan: TPushPlan;
begin
   BeginTest('a row the resend posted on this link is counted as owed, not pushed');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedTheEightyThreeLog;
      NetResentThisLink.Add(RowGuid(STATION_START, 5));
      NetResentThisLink.Add(RowGuid(STATION_START, 6));

      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(81, plan.Count, 'the two the resend just posted are not pushed');
            CheckEquals(4, plan.Verdicts(pvOwed), 'they are counted with the owed');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;

      (* A NEW LINK FORGETS THEM. *)
      NetBeginLinkSession;
      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(83, plan.Count, 'on the next link they are ordinary rows again');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

(* A deleted QSO is a QSO the server held, so it goes like the others (the catch-up
  carries deleted records too). A guid is unique in a log (the table says so), so
  a log cannot hold one twice; the plan's own repeat test is TPushPlan's
  (uTestNetCatchUp). *)
procedure TNetRestockTests.Test_ADeletedQsoIsPushedLikeTheOthers;
var
   image: TServerLogImage;
   plan: TPushPlan;
   deleted: ContestExchange;
begin
   BeginTest('a deleted QSO is pushed like the others');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      deleted := ServerRec(STATION_START, 1);
      deleted.ceQSO_Deleted := True;
      CheckTrue(LogStoreAppendQSO(deleted), 'a deleted row is stored');
      AppendRow('K2', STATION_START, 2, True, False);

      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(2, plan.Count, 'the deleted one and the other');
            CheckEquals('1', LoggedValue(plan.RowId(0), 'deleted'), 'and it still says deleted');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

(* --------------------------------------------------------------------------- *)
(* the decision                                                                 *)
(* --------------------------------------------------------------------------- *)

procedure TNetRestockTests.Test_TheDecisionIsOneQuestionOrNone;
begin
   BeginTest('on connect: one question for both directions, none when the setting is on');

   (* THE SETTING OFF: ask, once. *)
   CheckTrue(SyncOnConnect(0, 0, False) = socNothing, 'both complete: nothing');
   CheckTrue(SyncOnConnect(5, 0, False) = socAskPull, 'only the server has something: the pull question');
   CheckTrue(SyncOnConnect(0, 83, False) = socAskPush, 'only this log has something: the push question');
   CheckTrue(SyncOnConnect(5, 83, False) = socAskBoth, 'both: ONE question covering both');

   (* THE SETTING ON: it just happens. *)
   CheckTrue(SyncOnConnect(0, 0, True) = socNothing, 'both complete: nothing even with the setting on');
   CheckTrue(SyncOnConnect(5, 0, True) = socDoNow, 'pull on its own');
   CheckTrue(SyncOnConnect(0, 83, True) = socDoNow, 'push on its own');
   CheckTrue(SyncOnConnect(5, 83, True) = socDoNow, 'both on their own');

   (* A damaged count never asks about nothing. *)
   CheckTrue(SyncOnConnect(-1, 0, False) = socNothing, 'a negative count is nothing');
end;

(* THE COMMON CASE, MEASURED: every link-up plans a restock, and nearly always the
  server already holds everything. The plan runs on the main thread, so it has to
  be cheap when there is nothing to do. The numbers are printed; the limit is only
  there to catch an order-of-magnitude regression. *)
procedure TNetRestockTests.Test_AnUpToDateLogIsPlannedQuickly;
var
   image: TServerLogImage;
   plan: TPushPlan;
   started: QWord;
   took10, took20: QWord;
begin
   BeginTest('a log the server already holds is planned quickly (10,000 and 20,000 rows)');
   OpenScratchStore;
   BeginStation;
   NetBeginLinkSession;
   try
      SeedBulk(1, 10000);
      image := ImageHolding(0, 10000);
      try
         started := GetTickCount64;
         plan := MakePlan(image);
         took10 := GetTickCount64 - started;
         try
            CheckEquals(0, plan.Count, 'nothing to send at 10,000');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;

      SeedBulk(10001, 10000);
      image := ImageHolding(0, 20000);
      try
         started := GetTickCount64;
         plan := MakePlan(image);
         took20 := GetTickCount64 - started;
         try
            CheckEquals(0, plan.Count, 'nothing to send at 20,000');
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;

      WriteLn('[MEASURE] restock plan, server holds all: 10,000 rows ', took10,
              ' ms, 20,000 rows ', took20, ' ms (image index included)');
      (* 187 ms normal, 1,469 ms checked (2026-12-28): about 4 times the
        latter. *)
      CheckTrue(took20 < 6000, 'the plan over 20,000 rows is not a main-thread stall: ' +
                IntToStr(took20) + ' ms');
   finally
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_APushOfFiveThousandIsFastAndSmall;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   started: QWord;
   tookPlan, tookPost, tookWrite: QWord;
   heapBefore, heapPlan: PtrUInt;
   posted: integer;
   longest, slice: integer;
begin
   BeginTest('a push of 5,000 QSOs: planned, posted and written, and what it holds');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         SeedBulk(1, 5000);
         image := NewImage([]);
         try
            heapBefore := GetFPCHeapStatus.CurrHeapUsed;
            started := GetTickCount64;
            plan := MakePlan(image);
            tookPlan := GetTickCount64 - started;
            heapPlan := GetFPCHeapStatus.CurrHeapUsed;
            try
               CheckEquals(5000, plan.Count, 'five thousand to send');

               started := GetTickCount64;
               CheckTrue(RestockServer(plan, posted), 'all queued');
               longest := integer(GetTickCount64 - started);
               CheckEquals(5000, posted, 'five thousand');
               CheckTrue(NetOutboxPending > 0, 'the first slice does not take them all');
               slice := RunOutbox;
               if slice > longest then
                  begin
                  longest := slice;
                  end;
               tookPost := GetTickCount64 - started;
               started := GetTickCount64;
               CheckTrue(WaitWrites(link, 5000), 'and written');
               tookWrite := GetTickCount64 - started;
            finally
               plan.Free;
            end;
         finally
            image.Free;
         end;
         CheckEquals(5000, link.CountOf('O'), 'every one an OFFLINEQSO');
         CheckEquals(0, NetDeliveryLedger.Unsettled, 'nothing waiting to be settled');

         WriteLn('[MEASURE] restock of 5,000: plan ', tookPlan, ' ms (retained heap ',
                 (heapPlan - heapBefore) div 1024, ' KB), post ', tookPost,
                 ' ms in slices of at most ', longest, ' ms, drained by the writer ',
                 tookWrite, ' ms');
         (* HOW THE TWO LIMITS WERE CHOSEN (issue 381). Measured 2026-12-28:
           plan 32 ms and longest slice 47 ms in a normal build; 391 ms and
           281 ms in the checked one (heaptrc, -gt). The limits are about 4 and
           5 times the CHECKED numbers, for a slower or busy CI machine. A plan
           that reads each row by its own statement again (about 9 s normal) or
           a posting that is not sliced fails them. The total posting time is
           not limited: it does not hold the operator. *)
         CheckTrue(tookPlan < 2000, 'the plan reads keys only: ' + IntToStr(tookPlan) + ' ms');
         CheckTrue(longest < 1000, 'no slice holds the main thread: ' + IntToStr(longest) + ' ms');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

(* --------------------------------------------------------------------------- *)
(* the posting                                                                  *)
(* --------------------------------------------------------------------------- *)

procedure TNetRestockTests.Test_TheRestockPostsOfflineQsoAndWritesNoFlag;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   posted, i: integer;
begin
   BeginTest('the restock posts OFFLINEQSO only, writes no flag and queues nothing to settle');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         for i := 1 to 60 do
            begin
            AppendRow('K' + IntToStr(i), STATION_START, i, True, False);
            end;

         image := NewImage([]);
         try
            plan := MakePlan(image);
            try
               CheckEquals(60, plan.Count, 'sixty to send');
               CheckTrue(RestockServer(plan, posted), 'the whole plan was posted');
               CheckEquals(60, posted, 'sixty');
            finally
               plan.Free;
            end;
         finally
            image.Free;
         end;

         CheckTrue(WaitWrites(link, 60), 'the writer wrote them all');
         CheckEquals(60, link.CountOf('O'), 'every packet is an OFFLINEQSO');
         CheckEquals(0, link.CountOf('Q'), 'none is a QSOINFO (which the server would relay)');
         CheckEquals(0, link.CountOf('E'), 'and none an edit');
         CheckEquals('OK1,OK2', Copy(link.WrittenText, 1, 7), 'in log order, starting with the first');

         (* NO FLAG, NO LEDGER. *)
         CheckEquals(0, NetDeliveryLedger.Unsettled, 'nothing is waiting for the main thread to settle');
         (* A restock row is already sent: its reply is not awaited, so a long
           restock can never be the reason a link is dropped, and the reply
           changes no flag. *)
         CheckEquals(0, NetDeliveryLedger.Awaiting, 'and no reply is awaited');
         CheckEquals(60, ConfirmWritten(link), 'the server''s sixty replies are taken in');
         CheckEquals(60, LogRowCount, 'no row was added');
         for i := 1 to 60 do
            begin
            CheckTrue(RowSent(STATION_START, i), 'row ' + IntToStr(i) + ' is as it was');
            CheckFalse(RowDirty(STATION_START, i), 'and clean');
            end;
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ARestockOnAnUnusableLinkSendsNothing;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   posted: integer;
begin
   BeginTest('a restock with no link, or before the server''s HELLO, sends nothing');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      AppendRow('K1', STATION_START, 1, True, False);
      NetBeginLinkSession;
      image := NewImage([]);
      try
         plan := MakePlan(image);
         try
            CheckEquals(1, plan.Count, 'one to send');

            NetClient := nil;
            CheckFalse(RestockServer(plan, posted), 'no link: refused');
            CheckEquals(0, posted, 'and nothing posted');

            NetClient := TNetClient.CreateWithWriter(link.Write);
            AttachNetClient(NetClient);
            try
               NetBeginLinkSession;
               CheckFalse(RestockServer(plan, posted),
                          'a link whose server has not said HELLO is not trusted yet');
               CheckEquals(0, posted, 'nothing posted');
               Sleep(50);
               CheckEquals(0, link.WrittenCount, 'and nothing written');

               FeedHello(0, '');
               CheckTrue(RestockServer(plan, posted), 'after the HELLO it goes');
               CheckEquals(1, posted, 'one');
               CheckTrue(WaitWrites(link, 1), 'and is written');
            finally
               NetClient.Free;
               NetClient := nil;
            end;
         finally
            plan.Free;
         end;
      finally
         image.Free;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

(* --------------------------------------------------------------------------- *)
(* the window                                                                   *)
(* --------------------------------------------------------------------------- *)

procedure TNetRestockTests.Test_TheWindowOffersSendOnlyWhenThereIsSomething;
var
   form: TfrmServerLog;
   link: TStubLink;
   before: integer;
begin
   BeginTest('the window: Send needs a count AND a usable link, follows the link, Add is independent');
   link := TStubLink.Create;
   form := TfrmServerLog.Create(nil);
   try
      NetClient := nil;
      NetBeginLinkSession;
      before := NetLinkObservers.Count;
      form.HandleShow(nil);
      try
         CheckEquals(before + 1, NetLinkObservers.Count, 'shown: it follows the link');
         CheckEquals(SServerLogTitle, form.Caption, 'the title says both directions');
         CheckFalse(form.btnSendMissing.Enabled, 'nothing fetched yet: Send is off');
         CheckEquals(SServerLogSend, form.btnSendMissing.Caption, 'with its plain caption');

         (* A COUNT, BUT NO LINK. *)
         form.ApplySyncProgress(SYNC_FIELD_ENABLE_SEND, 83);
         CheckEquals(SysUtils.Format(SServerLogSendCount, [83]), form.btnSendMissing.Caption,
                     'the count is shown');
         CheckFalse(form.btnSendMissing.Enabled, 'but with no link Send is off');

         (* THE LINK COMES UP while the window is open. *)
         NetClient := TNetClient.CreateWithWriter(link.Write);
         AttachNetClient(NetClient);
         try
            NetBeginLinkSession;
            form.LinkChanged(nil);
            CheckFalse(form.btnSendMissing.Enabled, 'connected, but the server has not said HELLO');
            FeedHello(0, '');
            form.LinkChanged(nil);
            CheckTrue(form.btnSendMissing.Enabled, 'a count and a usable link: Send is on');
            CheckEquals(SysUtils.Format(SServerLogSendCount, [83]), form.btnSendMissing.Caption,
                        'and shows it');
         finally
            NetClient.Free;
            NetClient := nil;
         end;

         (* AND GOES DOWN. *)
         form.LinkChanged(nil);
         CheckFalse(form.btnSendMissing.Enabled, 'the link dropped: Send is off again');
         CheckEquals(SysUtils.Format(SServerLogSendCount, [83]), form.btnSendMissing.Caption,
                     'the count stays, for when it is back');

         (* NOTHING TO SEND: off whatever the link. *)
         form.ApplySyncProgress(SYNC_FIELD_ENABLE_SEND, 0);
         CheckEquals(SServerLogSend, form.btnSendMissing.Caption, 'a zero count is the plain caption');
         CheckFalse(form.btnSendMissing.Enabled, 'and off');
         CheckFalse(form.btnAddMissing.Enabled, 'the Add button is not enabled by it');

         form.ApplySyncProgress(SYNC_FIELD_ENABLE_REPLACE, 5);
         CheckTrue(form.btnAddMissing.Enabled, 'Add has its own count');
         CheckEquals(SysUtils.Format(SServerLogAddMissing, [5]), form.btnAddMissing.Caption,
                     'and shows it');
         CheckFalse(form.btnSendMissing.Enabled, 'Send is untouched by it');
      finally
         SyncProgressHandler := nil;
         NetLinkObservers.Remove(form.LinkChanged);
      end;
      CheckEquals(before, NetLinkObservers.Count, 'closed: it no longer follows the link');
   finally
      form.Free;
      link.Free;
   end;
   CheckEquals(before, NetLinkObservers.Count, 'and a destroyed window leaves nothing behind');
end;

(* THE LAYOUT, READ FROM THE .lfm -- the form cannot be shown in a test. Each
  control must sit inside the form, and no two buttons or check boxes may
  overlap (issue 142: the gtk2 font is wider, so the widths carry room). *)
procedure TNetRestockTests.Test_TheWindowsControlsFitInsideIt;
type
   TBox = record
      Name: string;
      Left, Top, Width, Height: integer;
   end;
var
   lines: TStringList;
   boxes: array of TBox;
   i, j, n, clientW, clientH, depth: integer;
   line, value: string;
   cur: integer;

   function IntAfter(const aText, aKey: string; var aValue: integer): boolean;
   begin
      Result := Pos(aKey + ' = ', Trim(aText)) = 1;
      if Result then
         begin
         aValue := StrToIntDef(Trim(Copy(Trim(aText), Length(aKey) + 4, MaxInt)), 0);
         end;
   end;

   function Overlap(const a, b: TBox): boolean;
   begin
      Result := (a.Left < b.Left + b.Width) and (b.Left < a.Left + a.Width) and
                (a.Top < b.Top + b.Height) and (b.Top < a.Top + a.Height);
   end;

   function BoxOf(const aName: string): integer;
   var
      k: integer;
   begin
      Result := -1;
      for k := 0 to High(boxes) do
         begin
         if boxes[k].Name = aName then
            begin
            Result := k;
            end;
      end;
   end;

begin
   BeginTest('the window: every control fits inside it and no two buttons overlap');
   lines := TStringList.Create;
   try
      lines.Text := SourceOf('ui' + PathDelim + 'lcl' + PathDelim + 'uServerLogForm.lfm');
      clientW := 0;
      clientH := 0;
      cur := -1;
      n := 0;
      for i := 0 to lines.Count - 1 do
         begin
         line := lines[i];
         depth := Length(line) - Length(TrimLeft(line));
         if (depth = 2) and (Pos('object ', Trim(line)) = 1) then
            begin
            SetLength(boxes, n + 1);
            boxes[n].Name := Trim(Copy(Trim(line), 8, Pos(':', Trim(line)) - 8));
            cur := n;
            Inc(n);
            Continue;
            end;
         if depth = 2 then
            begin
            IntAfter(line, 'ClientWidth', clientW);
            IntAfter(line, 'ClientHeight', clientH);
            end;
         if (depth = 4) and (cur >= 0) then
            begin
            if IntAfter(line, 'Left', j) then
               begin
               boxes[cur].Left := j;
               end;
            if IntAfter(line, 'Top', j) then
               begin
               boxes[cur].Top := j;
               end;
            if IntAfter(line, 'Width', j) then
               begin
               boxes[cur].Width := j;
               end;
            if IntAfter(line, 'Height', j) then
               begin
               boxes[cur].Height := j;
               end;
            end;
         end;

      CheckTrue(clientW > 0, 'the form''s client width was read');
      CheckTrue(clientH > 0, 'and its client height');
      CheckTrue(BoxOf('btnSendMissing') >= 0, 'the Send button is in the .lfm');

      for i := 0 to High(boxes) do
         begin
         CheckTrue(boxes[i].Left >= 0, boxes[i].Name + ' starts inside on the left');
         CheckTrue(boxes[i].Top >= 0, boxes[i].Name + ' starts inside at the top');
         CheckTrue(boxes[i].Left + boxes[i].Width <= clientW,
                   boxes[i].Name + ' ends inside on the right');
         CheckTrue(boxes[i].Top + boxes[i].Height <= clientH,
                   boxes[i].Name + ' ends inside at the bottom');
         end;

      for i := 0 to High(boxes) do
         begin
         for j := i + 1 to High(boxes) do
            begin
            if ((Copy(boxes[i].Name, 1, 3) = 'btn') or (Copy(boxes[i].Name, 1, 3) = 'chk')) and
               ((Copy(boxes[j].Name, 1, 3) = 'btn') or (Copy(boxes[j].Name, 1, 3) = 'chk')) then
               begin
               CheckFalse(Overlap(boxes[i], boxes[j]),
                          boxes[i].Name + ' and ' + boxes[j].Name + ' do not overlap');
               end;
            end;
         end;

      value := lines.Text;
      CheckTrue(Pos('OnClick = btnSendMissingClick', value) > 0, 'Send is wired in the .lfm');
      CheckTrue(Pos('Caption = ''' + SServerLogSend + '''', value) > 0,
                'the .lfm placeholder is the resourcestring''s English');
      CheckTrue(Pos('Caption = ''' + SServerLogTitle + '''', value) > 0,
                'and so is the title''s');
   finally
      lines.Free;
   end;
end;

(* --------------------------------------------------------------------------- *)
(* the wiring, by source                                                        *)
(* --------------------------------------------------------------------------- *)

procedure TNetRestockTests.QueueRestock(out aQueued: integer);
var
   image: TServerLogImage;
   plan: TPushPlan;
begin
   image := NewImage([]);
   try
      plan := MakePlan(image);
      try
         CheckTrue(RestockServer(plan, aQueued), 'queued');
      finally
         plan.Free;
      end;
   finally
      image.Free;
   end;
end;

(* The atNetOutbox timer itself, with the message loop turning. *)
procedure TNetRestockTests.Test_TheTimerPostsTheBacklog;
const
   ROWS = 5000;
var
   link: TStubLink;
   queued: integer;
   started, took: QWord;
begin
   BeginTest('the timer posts the backlog, runs while there is one and stops after it');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      SeedBulk(1, ROWS);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         started := GetTickCount64;
         QueueRestock(queued);
         CheckTrue(AppTimerRunning(atNetOutbox), 'the timer runs while rows wait');
         while (NetOutboxPending > 0) and (GetTickCount64 - started < 60000) do
            begin
            Application.ProcessMessages;
            Sleep(1);
            end;
         took := GetTickCount64 - started;
         CheckEquals(0, NetOutboxPending, 'and it posts them all');
         CheckFalse(AppTimerRunning(atNetOutbox), 'and then stops');
         WriteLn('[MEASURE] restock of 5,000 posted by the timer in ', took, ' ms');

         QueueRestock(queued);
         CheckTrue(AppTimerRunning(atNetOutbox), 'running again');
         NetForgetOutbox;
         CheckFalse(AppTimerRunning(atNetOutbox), 'forgetting the backlog stops it');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ASecondPlanKeepsWhatIsStillWaiting;
const
   ROWS = 3000;
var
   link: TStubLink;
   edited: ContestExchange;
   queued, left, posted: integer;
begin
   BeginTest('a second plan keeps the rows still waiting and adds only the others');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      SeedBulk(1, ROWS);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         QueueRestock(queued);
         left := NetOutboxPending;
         posted := ROWS - left;
         CheckTrue(left > 0, 'some are still waiting');

         (* The operator edits a waiting row, so it is now owed and the next
           plan leaves it out; and one more QSO is in the log. *)
         edited := ServerRec(STATION_START, ROWS);
         edited.Callsign := 'W1EDITED';
         CheckTrue(LogStoreUpdateQSOAtIndex(ROWS - 1, edited), 'the last row is edited');
         SeedBulk(ROWS + 1, 1);

         QueueRestock(queued);
         RunOutbox;
         (* The second plan's first rows were no longer waiting, so they go
           again; the server ignores a guid it holds. *)
         CheckTrue(WaitWrites(link, ROWS + posted + 1), 'all written');
         CheckEquals(ROWS + posted + 1, link.CountOf('O'),
                     'every waiting row once, the new one once');
         CheckTrue(Pos('OW1EDITED,', link.WrittenText + ',') > 0,
                   'the edited row is still sent');
         CheckEquals(Pos('OW1EDITED', link.WrittenText),
                     LastDelimiter('O', Copy(link.WrittenText, 1,
                                   Pos('OW1EDITED', link.WrittenText))),
                     'once');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

(* The sequence of a live edit and of a delete of a row the resend has not
  reached: the EDIT goes first, the server answers "stored" for a guid it does
  not hold, and the row follows. *)
procedure TNetRestockTests.Test_AnEditAndADeleteOfAWaitingRow;
const
   ROWS = 3000;
var
   link: TStubLink;
   edited, gone: ContestExchange;
   res: TResendResult;
begin
   BeginTest('a waiting row edited or deleted: the edit is answered, then the row goes');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      SeedBulk(1, ROWS, False);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         res := ResendOfflineWork;
         CheckEquals(ROWS, res.Qsos, 'all are owed');

         (* Replies arrive between slices. *)
         CheckTrue(WaitWrites(link, ROWS - NetOutboxPending), 'the first slice is written');
         ConfirmWritten(link);
         CheckTrue(NetOutboxPending > 0, 'and rows are still waiting');
         CheckTrue(RowSent(STATION_START, 1), 'a confirmed row is marked');
         CheckFalse(RowSent(STATION_START, ROWS), 'a waiting one is not');

         edited := ServerRec(STATION_START, ROWS - 1);
         edited.Callsign := 'W1EDITED';
         edited.ceSendToServer := False;
         CheckTrue(LogStoreUpdateQSOAtIndex(ROWS - 2, edited), 'edited');
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, edited), 'the edit is posted');
         gone := ServerRec(STATION_START, ROWS);
         gone.ceSendToServer := False;
         gone.ceQSO_Deleted := True;
         CheckTrue(LogStoreUpdateQSOAtIndex(ROWS - 1, gone), 'deleted');
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, gone), 'the delete is posted');

         CheckTrue(WaitWrites(link, ROWS - NetOutboxPending + 2), 'both written');
         CheckEquals(2, ConfirmWritten(link), 'the server says stored');
         CheckFalse(RowDirty(STATION_START, ROWS - 1), 'the edit is no longer owed');
         CheckFalse(RowDirty(STATION_START, ROWS), 'nor the delete');
         CheckFalse(RowSent(STATION_START, ROWS - 1), 'the row itself still is');
         CheckFalse(RowSent(STATION_START, ROWS), 'and the deleted one');

         RunOutbox;
         CheckTrue(WaitWrites(link, ROWS + 3), 'all written, with the note');
         (* The last row written is the deleted one; the note follows it and is
           not a row. *)
         CheckEquals('1', link.LastValue('deleted'), 'it goes marked deleted');
         ConfirmWritten(link);
         CheckTrue(RowSent(STATION_START, ROWS - 1), 'the edited row is sent');
         CheckTrue(RowSent(STATION_START, ROWS), 'and the deleted one');
         CheckTrue(WrittenRows(link, 'Q') = Calls(1, ROWS - 2) + 'W1EDITED,S' +
                   IntToStr(ROWS) + ',', 'every row once, in order, as it then was');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ARowThatLeftTheLogIsNotCounted;
const
   ROWS = 3000;
var
   link: TStubLink;
   queued, posted: integer;
begin
   BeginTest('a row that left the log is skipped and not counted as sent');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   ResendNoticeSink := KeepNotice;
   try
      SeedBulk(1, ROWS);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         GNotices := '';
         QueueRestock(queued);
         posted := ROWS - NetOutboxPending;
         CheckTrue(LogStoreClearAllQSOs, 'the rows go');
         RunOutbox;
         CheckEquals(0, NetOutboxPending, 'the box is worked off');
         CheckTrue(WaitWrites(link, posted), 'written');
         CheckEquals(posted, link.CountOf('O'), 'nothing more was posted');
         CheckEquals(SysUtils.Format(SNetPushedToServer, [posted]) + '|', GNotices,
                     'and the notice counts what was posted');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      ResendNoticeSink := nil;
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ARestockThatCannotStartSaysSo;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   values: TWireValues;
   rowId: Int64;
   save: TWireSave;
   queued: integer;
begin
   BeginTest('a restock whose first row cannot be sent answers False and says how many');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   ResendNoticeSink := KeepNotice;
   image := NewImage([]);
   try
      (* A row too long for a wire message, so it cannot be posted. *)
      values := MakeWireRow('0000000000000000000000000000beef', 'K1LONG', 'A');
      SetWireValue(values, 'rcvd_name', StringOfChar('x', 70000));
      CheckTrue(LogStoreSaveWireRow(values, STATION_START, 1, rowId, save), 'stored');
      SeedBulk(2, 2);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         plan := MakePlan(image);
         try
            CheckEquals(3, plan.Count, 'three to send');
            GNotices := '';
            CheckFalse(RestockServer(plan, queued), 'nothing could be sent');
         finally
            plan.Free;
         end;
         CheckEquals(0, queued, 'none queued');
         CheckEquals(0, NetOutboxPending, 'and nothing left');
         CheckEquals(SysUtils.Format(SNetRestockCutShort, [0, 3]) + '|', GNotices,
                     'the operator is told');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      image.Free;
      ResendNoticeSink := nil;
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_ClearingAndContestChangeDropTheBacklog;
var
   link: TStubLink;
   queued, posted: integer;

   procedure Queue;
   begin
      NetBeginLinkSession;
      FeedHello(0, '');
      GNotices := '';
      QueueRestock(queued);
      CheckTrue(NetOutboxPending > 0, 'some are still waiting');
      posted := queued - NetOutboxPending;
   end;

   procedure CheckCutShort(const aWhen: string);
   begin
      CheckEquals(0, NetOutboxPending, aWhen + ': dropped');
      CheckFalse(AppTimerRunning(atNetOutbox), aWhen + ': the timer is stopped');
      CheckEquals(SysUtils.Format(SNetRestockCutShort, [posted, queued - posted]) + '|',
                  GNotices, aWhen + ': and the operator is told');
   end;

begin
   BeginTest('a clear, a contest change, a lost link and exit all drop the backlog');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   ResendNoticeSink := KeepNotice;
   try
      SeedBulk(1, 3000);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         Queue;
         NetSendClearAllLogs;
         CheckEquals(0, NetOutboxPending, 'clear all logs: dropped');
         CheckEquals('', GNotices, 'silently, the operator asked for it');
         CheckTrue(WaitWrites(link, posted + 1), 'the clear is written');
         CheckEquals(posted, link.CountOf('O'), 'and no row after it');

         Queue;
         NetContestChanged;
         CheckCutShort('contest change');

         Queue;
         NetLinkWentDown;
         CheckCutShort('link down');

         NetClient.Free;
         NetClient := TNetClient.CreateWithWriter(link.Write);
         AttachNetClient(NetClient);
         Queue;
         NetLinkShutdown;
         CheckEquals(0, NetOutboxPending, 'exit: dropped');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      ResendNoticeSink := nil;
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

(* THE STATION GOES ON LOGGING WHILE A LARGE RESTOCK IS POSTED (issue 381), and a
  row edited while it waits goes as it now is. *)
procedure TNetRestockTests.Test_ALargeRestockLeavesTheStationWorking;
const
   ROWS = 3000;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   edited: ContestExchange;
   queued, slice, longest, written: integer;
   enterDown, enterUp, enterDuring: double;
   started: QWord;
begin
   BeginTest('a large restock is posted in slices; logging and editing go on meanwhile');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      SeedBulk(1, ROWS);
      (* No link yet: what Enter costs on its own. *)
      enterDown := EnterMs(100);

      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         enterUp := EnterMs(200);

         image := NewImage([]);
         try
            plan := MakePlan(image);
            try
               (* The forty just logged are owed, so they are not pushed. *)
               CheckEquals(ROWS, plan.Count, 'the backlog to send');
               CheckTrue(RestockServer(plan, queued), 'queued');
            finally
               plan.Free;
            end;
         finally
            image.Free;
         end;
         CheckTrue(NetOutboxPending > 0, 'RestockServer returns before it has posted them all');

         (* AN EDIT OF A ROW STILL WAITING. *)
         edited := ServerRec(STATION_START, ROWS);
         edited.Callsign := 'W1EDITED';
         CheckTrue(LogStoreUpdateQSOBySessionIds(edited), 'the last row is edited');

         written := link.CountOf('Q');
         longest := 0;
         enterDuring := 0;
         while NetOutboxPending > 0 do
            begin
            (* Between two slices: the operator presses Enter. *)
            if enterDuring = 0 then
               begin
               enterDuring := EnterMs(300);
               end;
            started := GetTickCount64;
            NetServiceOutbox;
            slice := integer(GetTickCount64 - started);
            if slice > longest then
               begin
               longest := slice;
               end;
            end;

         CheckTrue(WaitWrites(link, ROWS + written + 20), 'all written');
         CheckEquals(ROWS, link.CountOf('O'), 'every row once');
         CheckEquals(written + 20, link.CountOf('Q'), 'and the QSOs logged meanwhile went live');
         CheckTrue(WrittenRows(link, 'O') = Calls(1, ROWS - 1) + 'W1EDITED,',
                   'every row, in log order, and the edited one AS EDITED');
         (* 3 ms normal and 26 ms checked, plus one slice (47 ms and 281 ms),
           measured 2026-12-28. *)
         CheckTrue(enterDuring + longest < 1500,
                   'Enter waits for one slice at most, then logs: ' +
                   IntToStr(Round(enterDuring) + longest) + ' ms');
         CheckTrue(enterUp < 500, 'and costs little with the link up');

         WriteLn('[MEASURE] Enter to ready: link down ', enterDown:0:1, ' ms, link up ',
                 enterUp:0:1, ' ms, during a restock ', enterDuring:0:1,
                 ' ms after waiting out a slice of at most ', longest, ' ms');
         (* The writes of the QSOs logged live are reported, so no later suite
           finds them waiting. *)
         SettleServerProgress;
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_WhatWasNotPostedIsDroppedWithItsLink;
var
   link: TStubLink;
   image: TServerLogImage;
   plan: TPushPlan;
   queued, left: integer;

   procedure Queue;
   begin
      plan := MakePlan(image);
      try
         CheckTrue(RestockServer(plan, queued), 'queued');
      finally
         plan.Free;
      end;
      CheckTrue(NetOutboxPending > 0, 'some are still to be posted');
      left := NetOutboxPending;
   end;

begin
   BeginTest('what a restock has not posted is dropped with its link, a clear or a disconnect');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   image := nil;
   try
      SeedBulk(1, 3000);
      image := NewImage([]);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');

         (* A NEW LINK plans its own. *)
         Queue;
         NetBeginLinkSession;
         FeedHello(0, '');
         NetServiceOutbox;
         CheckEquals(0, NetOutboxPending, 'the older link''s rows are dropped');
         CheckTrue(WaitWrites(link, queued - left), 'what was posted is written');
         CheckEquals(queued - left, link.CountOf('O'), 'and nothing more');

         (* THE LOG CLEARED, or the program leaving. *)
         Queue;
         NetForgetOutbox;
         CheckEquals(0, NetOutboxPending, 'forgotten');

         (* THE LINK CLOSED in the middle. *)
         Queue;
         NetDisconnect;
         NetServiceOutbox;
         CheckEquals(0, NetOutboxPending, 'a closed link ends it');

         CheckEquals(0, NetDeliveryLedger.Unsettled, 'no flag waits to be written');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      image.Free;
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

(* THE RESEND OF A LONG OUTAGE goes in the same slices: order kept, a row edited
  while it waits sent as edited, and the batch note after the last of them. *)
procedure TNetRestockTests.Test_ALargeResendIsPostedInOrderWithTheRowAsItIs;
const
   ROWS = 3000;
var
   link: TStubLink;
   edited: ContestExchange;
   res: TResendResult;
   text: string;
begin
   BeginTest('a large resend is posted in slices, in order, with each row as it is then');
   OpenScratchStore;
   BeginStation;
   link := TStubLink.Create;
   try
      SeedBulk(1, ROWS, False);
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         res := ResendOfflineWork;
         CheckEquals(ROWS, res.Qsos, 'all are owed');
         CheckTrue(NetOutboxPending > 0, 'it returns before it has posted them all');
         CheckEquals(0, NetResentQsoCount, 'and the batch is not reported yet');

         edited := ServerRec(STATION_START, ROWS);
         edited.Callsign := 'W1EDITED';
         edited.ceSendToServer := False;
         CheckTrue(LogStoreUpdateQSOBySessionIds(edited), 'the last row is edited');

         RunOutbox;
         CheckEquals(ROWS, NetResentQsoCount, 'reported when the last one is posted');
         CheckTrue(WaitWrites(link, ROWS + 1), 'all written, with the note');
         CheckEquals(ROWS, link.CountOf('Q'), 'each once');
         CheckTrue(WrittenRows(link, 'Q') = Calls(1, ROWS - 1) + 'W1EDITED,',
                   'every row, oldest first, the edited one as edited');
         text := link.WrittenText;
         CheckTrue(Pos('QW1EDITED,S', text) > 0, 'and the batch note after the last');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      EndStation;
      CloseScratchStore;
   end;
end;

procedure TNetRestockTests.Test_TheWiringIsWhatTheDesignSays;
var
   net, sync, form, strings, catchUp, restockBody, canBody, resendBody, postBody: string;

   (* From a routine's header to the next "end;" at the start of a line. *)
   function BodyOf(const aText, aHeader: string): string;
   var
      p, q: integer;
   begin
      p := Pos(aHeader, aText);
      CheckTrue(p > 0, aHeader + ' is there');
      Result := Copy(aText, p, Length(aText));
      q := Pos(LineEnding + 'end;', Result);
      if q > 0 then
         begin
         Result := Copy(Result, 1, q);
         end;
   end;

   function Occurrences(const aText, aPart: string): integer;
   var
      p: integer;
   begin
      Result := 0;
      p := Pos(aPart, aText);
      while p > 0 do
         begin
         Inc(Result);
         p := Pos(aPart, aText, p + Length(aPart));
         end;
   end;

begin
   BeginTest('the restock is wired as designed: OFFLINEQSO, no tag, the guards, one question');
   net := SourceOf('uNet.pas');
   (* ClearLog cannot run here (it backs up and repaints the program), so its
     call is read. *)
   CheckTrue(Pos('NetForgetOutbox;', BodyOf(SourceOf('MainUnit.pas'),
             'procedure ClearLog;' + LineEnding + 'var')) > 0,
             'Clear Log drops the backlog');
   restockBody := BodyOf(net, 'function RestockServer(aPlan: TPushPlan; out aQueued: integer): ' +
                              'boolean;' + LineEnding + 'var');
   resendBody := BodyOf(net, 'function ResendOfflineWork: TResendResult;' + LineEnding + 'var');
   postBody := BodyOf(net, 'function PostFromOutbox(aBox: TNetOutbox; aStarted: QWord): boolean;');
   sync := SourceOf('uGetServerLog.pas');
   form := SourceOf('ui' + PathDelim + 'lcl' + PathDelim + 'uServerLogForm.pas');
   strings := SourceOf('uAppStrings.pas');
   catchUp := SourceOf('uNetCatchUp.pas');

   (* WHAT GOES: OFFLINEQSO, UNTAGGED, through the one packet builder. *)
   CheckTrue(Pos('NET_WIRE_OFFLINE_ID', restockBody) > 0,
             'the restock sends OFFLINE rows');
   CheckEquals(0, Pos('NET_WIRE_QSO_ID', restockBody),
               'never a new-QSO message: the server would relay it to every station');
   CheckTrue(Pos('GRestockBox.Add(NET_WIRE_OFFLINE_ID, aPlan.RowId(i), 0, aPlan.Guid(i))',
                 restockBody) > 0,
             'queued with no tag');
   CheckTrue(Pos('PostWireValues(', postBody) > 0, 'and posted through the one message builder');
   CheckEquals(0, Pos('IOHandler', restockBody),
               'and never the socket directly');
   CheckEquals(0, Pos('LogStoreMark', restockBody + postBody + BodyOf(sync, 'function SendLogToServer(aImage: ' +
                      'TServerLogImage; out aQueued: integer): boolean;' + LineEnding + 'var')),
               'no flag is written by the restock path');
   CheckTrue(Pos('NetCanRestock', restockBody) > 0,
             'the guards are checked at send time');
   canBody := BodyOf(net, 'function NetCanRestock: boolean;' + LineEnding + 'begin');
   CheckTrue(Pos('NetIsConnected', canBody) > 0, 'the link is up');
   CheckTrue(Pos('FServerHelloSeen', canBody) > 0, 'the server has said HELLO');
   CheckTrue(Pos('FRefusedComputerID', canBody) > 0, 'and has not refused this station''s id');
   CheckTrue(Pos('NetCanRestock', BodyOf(sync, 'procedure DecideOnConnect(')) > 0,
             'the on-connect question is only asked about a send that can go');
   CheckTrue(Pos('NetCanRestock', BodyOf(form, 'procedure TfrmServerLog.UpdateSendButton;')) > 0,
             'and the window enables Send by it');
   CheckTrue(Pos('NetLinkObservers.Add(LinkChanged)', BodyOf(form, 'procedure TfrmServerLog.HandleShow(')) > 0,
             'the window follows the link while it is open');
   CheckTrue(Pos('NetLinkObservers.Remove(LinkChanged)', BodyOf(form, 'procedure TfrmServerLog.HandleClose(')) > 0,
             'and lets go when it closes');
   CheckTrue(Pos('NetLinkObservers.Remove(LinkChanged)', BodyOf(form, 'destructor TfrmServerLog.Destroy;')) > 0,
             'and in its destructor');

   (* THE RESEND IS UNCHANGED: it still sends QSOINFO and remembers what it posted. *)
   CheckTrue(Pos('GResendBox.Add(NET_WIRE_QSO_ID, owed[i].RowId', resendBody) > 0,
             'the resend still sends new-QSO messages, from the owed rows');
   CheckTrue(Pos('GResentKeys.Add', postBody) > 0,
             'and remembers its keys for the plan');
   CheckTrue(Pos('GResentKeys.Clear', BodyOf(net, 'procedure NetBeginLinkSession;' + LineEnding + 'begin')) > 0,
             'forgotten when a link comes up');

   (* ONE QUESTION. *)
   CheckTrue(Pos('SyncOnConnect(', BodyOf(sync, 'procedure DecideOnConnect(')) > 0,
             'the on-connect decision is the one function');
   CheckEquals(1, Occurrences(BodyOf(sync, 'procedure DecideOnConnect('), 'YesOrNo('),
               'ONE dialog on connect, never two');
   CheckTrue(Pos('SSyncAskBoth', BodyOf(sync, 'procedure DecideOnConnect(')) > 0,
             'covering both directions');

   (* THE WINDOW: a fresh download starts Send over; the click sends at once. *)
   CheckTrue(Pos('FPushCount := 0', BodyOf(form, 'procedure TfrmServerLog.btnGetLogClick(')) > 0,
             'Get server log clears the count: Send is off until the new image says otherwise');
   CheckTrue(Pos('SendLogToServer(', BodyOf(form, 'procedure TfrmServerLog.btnSendMissingClick(')) > 0,
             'the Send button sends');
   CheckEquals(0, Pos('Close', BodyOf(form, 'procedure TfrmServerLog.btnSendMissingClick(')),
               'without closing the window');
   CheckTrue(Pos('SendLogToServer', BodyOf(sync, 'function SendLogToServer(aImage: TServerLogImage; out aQueued: integer): ' +
                       'boolean;' + LineEnding + 'var')) > 0,
             'and the plan is made again at click time');

   (* THE ENGLISH. *)
   CheckTrue(Pos('SNetMenuServerLog = ''Synchronize with the server...''', strings) > 0,
             'the menu row says both directions');
   CheckTrue(Pos('SServerLogTitle   = ''Synchronize with the server''', strings) > 0,
             'and so does the title');
   CheckTrue(Pos('SNetPushedToServer =' + LineEnding +
                 '      ''Sent to the server: %d QSO(s) it did not have.''', strings) > 0,
             'the notice is NY4I''s wording');

   (* THE PLAN IS THE LEAF'S. *)
   CheckTrue(Pos('aOwed', BodyOf(catchUp, 'function TPushPlan.Consider(')) > 0,
             'owed is what the repository says the row''s flags are');
   CheckTrue(Pos('aComputerId <> FComputerId', BodyOf(catchUp, 'function TPushPlan.Consider(')) > 0,
             'and only rows logged here are sent');
end;

procedure TNetRestockTests.RunAllTests;
begin
   Test_TheEightyThreeAreTheOnlyOnesPushed;
   Test_AServerThatHoldsThemAllGetsNone;
   Test_AServerThatHoldsSomeGetsOnlyTheRest;
   Test_AQsoLoggedAtAnotherStationIsNeverPushed;
   Test_ASecondPlanAfterThePushIsEmpty;
   Test_ARowTheResendPostedOnThisLinkIsOwedNotPushed;
   Test_ADeletedQsoIsPushedLikeTheOthers;
   Test_TheDecisionIsOneQuestionOrNone;
   Test_AnUpToDateLogIsPlannedQuickly;
   Test_APushOfFiveThousandIsFastAndSmall;
   Test_TheRestockPostsOfflineQsoAndWritesNoFlag;
   Test_ARestockOnAnUnusableLinkSendsNothing;
   Test_TheWindowOffersSendOnlyWhenThereIsSomething;
   Test_TheWindowsControlsFitInsideIt;
   Test_TheWiringIsWhatTheDesignSays;
   Test_ALargeRestockLeavesTheStationWorking;
   Test_WhatWasNotPostedIsDroppedWithItsLink;
   Test_ALargeResendIsPostedInOrderWithTheRowAsItIs;
   Test_TheTimerPostsTheBacklog;
   Test_ASecondPlanKeepsWhatIsStillWaiting;
   Test_AnEditAndADeleteOfAWaitingRow;
   Test_ARowThatLeftTheLogIsNotCounted;
   Test_ARestockThatCannotStartSaysSo;
   Test_ClearingAndContestChangeDropTheBacklog;
end;

end.
