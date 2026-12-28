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

(* A STATION THAT LOST THE LINK CATCHES UP WHEN IT COMES BACK -- Phase 1, C5,
  2026-10-27.

  THREE LAYERS, each one only as real as a unit test can make it.

  uNetResend, ALONE: a QSO's tag, what each row owes the server, the sequence
  that keeps two QSOs made in one clock step apart, and the ledger that decides
  when a flag may change and when a link is silent (protocol 7, issue 407:
  written is still owed, CONFIRMED is sent; an edit is done only when every edit
  packet for it was confirmed).

  THE REAL uNet OVER A WRITER WITH NO SOCKET: a TNetClient.CreateWithWriter,
  whose packets go through the same queue and the same writer thread a real link
  uses, to a stub that can fail, block or record. The store is a real SQLite log
  in a scratch directory. So what is proven here is the chain a bench would
  watch: a row is stored unsent, the packet is POSTED and then WRITTEN and the
  row is still unsent, the server's REPLY arrives through the real receive arm
  and the row is sent; a link that takes writes and answers nothing is dropped
  and the next one sends it all again; a write that fails leaves the row
  unsent and the next link sends it; a burst cut in half is finished by the next
  link without repeating what went; the server's HELLO releases the catch-up,
  once per link; an import is never sent; and a QSO that arrives twice is logged
  once.

  WHAT IT CANNOT REACH: a real server, a real cable pulled mid-write, and the two
  stations seeing each other's QSOs. Those are tools/netprobe's `resend` case
  (both servers) and BENCH_QUEUE. *)
unit uTestNetResend;

{$I ..\..\src\tr4w.inc}

interface

uses
   Classes, SyncObjs, VC, uTR4WTestFramework, uTestNetSupport;

type
   TNetResendTests = class(TNetStoreTestCase)
   public
      procedure RunAllTests; override;

   private
      (* The link. *)
      function WaitSettled(aCount: integer): boolean;

      (* uNetResend alone. *)
      procedure Test_ATagCarriesBothIdsAndZeroMeansNone;
      procedure Test_ARowOwesWhatItsFlagsSayAndNothingWithoutAnIdentity;
      procedure Test_TheSequenceNeverRepeatsInOneClockStep;
      procedure Test_TheSequenceFollowsAClockThatMovesOnAndWraps;
      procedure Test_AWrittenQsoIsStillOwedAndAConfirmedOneIsSent;
      procedure Test_AnEditIsDoneOnlyWhenEveryEditPostedForItWasConfirmed;
      procedure Test_AFailedOrRefusedEditIsNeverDoneByTheOnesAroundIt;
      procedure Test_SilenceIsNoReplyAtAllNotTheAgeOfThePost;
      procedure Test_AMessageNeverAnsweredCanOnlyDropTheLinkThreeTimes;
      procedure Test_ALinkThatTakesWritesAndAnswersNothingIsDroppedAndAllIsResent;
      procedure Test_NotStoredKeepsTheRowOwedAndIsNotSilence;
      procedure Test_AnEditThatCannotBePostedIsNotClearedByAnEarlierReply;

      (* The real uNet, a stub writer, a scratch store. *)
      procedure Test_WrittenIsStillOwedAndConfirmedIsSent;
      procedure Test_ThePacketSaysSentButTheRecordIsLeftAlone;
      procedure Test_AWriteThatFailsLeavesTheRowUnsentAndTheNextLinkSendsIt;
      procedure Test_AnEditIsCleanedOnlyOnceBothPacketsWereConfirmed;
      procedure Test_AnEditWhoseWriteFailedStaysDirty;
      procedure Test_TheServersHelloReleasesTheCatchUpOncePerLink;
      procedure Test_TheCatchUpSendsExactlyWhatIsOwedAndAnImportIsNeverSent;
      procedure Test_ALinkThatFallsMidBurstLeavesTheRestForTheNextOne;
      procedure Test_ABurstOfTwoHundredIsPostedWhole;
      procedure Test_AQsoThatArrivesTwiceIsLoggedOnce;
      procedure Test_AGuidSetHoldsGuidsOnceAndNeverTheEmptyOne;
      procedure Test_TheOldReaderOfTheBinaryLogIsGone;
   end;

implementation

uses
   SysUtils, utils_text, TF, uNet, uNetClient, uNetResend, uNetHello,
   uLogStore, uLogDatabase, uLogRepository, uContestRegistry, PostUnit,
   uGuidSet, uWireQso, uQsoColumns, uNetFraming;

const
   (* The station-id 2 every test peer announces itself as. *)
   PEER = 2;

var
   gNotices: TStringList;

procedure RecordNotice(const aText: string);
begin
   gNotices.Add(aText);
end;

(* --------------------------------------------------------------------------- *)
(* the scratch store and the link                                               *)
(* --------------------------------------------------------------------------- *)

(* Waits (5 s at most) until the writer thread has reported aCount QSO or edit
  packets, written or lost. The reports arrive just after the write returns. *)
function TNetResendTests.WaitSettled(aCount: integer): boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   repeat
      Result := NetDeliveryLedger.Unsettled >= aCount;
      if not Result then
         begin
         Sleep(5);
         end;
   until Result or (GetTickCount64 - started > 5000);
end;

(* --------------------------------------------------------------------------- *)
(* uNetResend alone                                                             *)
(* --------------------------------------------------------------------------- *)

procedure TNetResendTests.Test_ATagCarriesBothIdsAndZeroMeansNone;
var
   tag: Int64;
   a, b: Cardinal;
begin
   BeginTest('a QSO''s tag carries both ids, and no ids is tag 0');
   CheckTrue(NetQsoTag(0, 0) = 0, '(0, 0) is no tag');
   CheckTrue(NetQsoTag(5, 0) <> 0, 'a half-zero pair is a tag');
   CheckTrue(NetQsoTag(0, 5) <> 0, 'in either half');

   tag := NetQsoTag($FFFFFFFF, $80000001);
   NetTagIds(tag, a, b);
   CheckTrue(a = $FFFFFFFF, 'ceQSOID1 comes back whole, high bit and all');
   CheckTrue(b = $80000001, 'ceQSOID2 too');
   CheckTrue(tag <> 0, 'and the tag is not the "none" value');
   CheckTrue(NetQsoTag(1, 2) <> NetQsoTag(2, 1), 'the halves are not interchangeable');
end;

procedure TNetResendTests.Test_ARowOwesWhatItsFlagsSayAndNothingWithoutAnIdentity;
var
   rec: ContestExchange;
   needs: TResendNeeds;

   procedure Make(aId1, aId2: Cardinal; aSent, aDirty: boolean);
   begin
      rec := Default(ContestExchange);
      rec.ceQSOID1 := aId1;
      rec.ceQSOID2 := aId2;
      rec.ceSendToServer := aSent;
      rec.ceNeedSendToServerAE := aDirty;
      needs := ResendNeedsOf(rec);
   end;

begin
   BeginTest('a row owes the packets its flags say, and nothing without an identity');
   Make(1, 1, True, False);
   CheckFalse(needs.NeedsQso or needs.NeedsEdit, 'sent and current owes nothing');
   Make(1, 1, False, False);
   CheckTrue(needs.NeedsQso and (not needs.NeedsEdit), 'never sent owes the QSO');
   Make(1, 1, True, True);
   CheckTrue((not needs.NeedsQso) and needs.NeedsEdit, 'edited since owes the edit');
   Make(1, 1, False, True);
   CheckTrue(needs.NeedsQso and needs.NeedsEdit, 'both owes both');
   Make(0, 0, False, True);
   CheckFalse(needs.NeedsQso or needs.NeedsEdit,
              'an import (both ids 0) owes nothing, whatever its flags');
   Make(0, 7, False, False);
   CheckTrue(needs.NeedsQso, 'one id is enough of an identity');
   CheckTrue(QsoHasNetworkIdentity(rec), 'and says so');
end;

procedure TNetResendTests.Test_TheSequenceNeverRepeatsInOneClockStep;
begin
   BeginTest('two QSOs made inside one clock step get different ceQSOID2');
   ResetQsoSequence;
   CheckTrue(NextQsoSequence(1000) = 1000, 'the first is the tick');
   CheckTrue(NextQsoSequence(1000) = 1001, 'the same tick again is one more');
   CheckTrue(NextQsoSequence(1000) = 1002, 'and again');
   CheckTrue(NextQsoSequence(900) = 1003, 'a clock that stepped back does not repeat');
   CheckTrue(NextQsoSequence(1001) = 1004, 'nor one that has not caught up');
   ResetQsoSequence;
end;

procedure TNetResendTests.Test_TheSequenceFollowsAClockThatMovesOnAndWraps;
begin
   BeginTest('the sequence follows a clock that moves on, across the 32-bit wrap');
   ResetQsoSequence;
   CheckTrue(NextQsoSequence(1000) = 1000, 'start');
   CheckTrue(NextQsoSequence(5000) = 5000, 'a later tick is used as it is');
   ResetQsoSequence;
   CheckTrue(NextQsoSequence($FFFFFFFE) = $FFFFFFFE, 'just before the wrap');
   CheckTrue(NextQsoSequence(1) = 1, 'a tick past the wrap is later, not earlier');
   CheckTrue(NextQsoSequence(1) = 2, 'and the sequence carries on from it');
   ResetQsoSequence;
end;

procedure TNetResendTests.Test_AWrittenQsoIsStillOwedAndAConfirmedOneIsSent;
var
   d: TNetDelivery;
   sent, done: TNetMarks;
   lost: integer;
begin
   BeginTest('written is still owed, confirmed is sent, and only for the row named');
   d := TNetDelivery.Create;
   try
      d.Posted(NET_WIRE_QSO_ID, 'g10', 10, 10);
      d.Posted(NET_WIRE_QSO_ID, 'g11', 11, 11);
      d.Posted(NET_WIRE_QSO_ID, 'g12', 12, 12);
      d.Posted(NET_WIRE_OFFLINE_ID, 'restock', 0, 0);
      CheckEquals(3, d.Awaiting, 'a restock row (tag 0) is not awaited');

      CheckTrue(d.Report(NET_KIND_QSOINFO, 10, True),
                'the first report asks for a settle');
      CheckFalse(d.Report(NET_KIND_QSOINFO, 11, False),
                 'the next, with one already asked for, does not');
      CheckEquals(2, d.Unsettled, 'two are waiting');
      d.Settle(1000, lost);
      CheckEquals(1, lost, 'one packet was lost');
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(sent), 'WRITTEN IS STILL OWED: nothing may be marked');
      CheckEquals(2, d.Awaiting, 'the failed one is no longer awaited');

      (* The reply can beat the write report. *)
      CheckTrue(d.Confirm(NET_WIRE_QSO_ID, 'g12', nroAlreadyHeld, 1100),
                'a reply before the write report is taken');
      d.Report(NET_KIND_QSOINFO, 12, True);
      d.Settle(1200, lost);
      CheckEquals(1, d.Awaiting, 'and the late report adds nothing back');
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(sent), 'already held is sent');
      CheckTrue(sent[0].Tag = 12, 'that row only');

      CheckFalse(d.Confirm(NET_WIRE_EDIT_ID, 'g10', nroStored, 1300),
                 'an edit reply does not answer a new QSO');
      CheckFalse(d.Confirm(NET_WIRE_QSO_ID, 'nobody', nroStored, 1300),
                 'a guid nothing is awaited for answers nothing');
      CheckTrue(d.Confirm(NET_WIRE_QSO_ID, 'g10', nroStored, 1400), 'its own does');
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(sent), 'one row');
      CheckTrue(sent[0].Tag = 10, 'the one named');
      CheckEquals(0, d.Awaiting, 'nothing is awaited');

      d.Posted(NET_WIRE_QSO_ID, 'g13', 13, 13);
      CheckTrue(d.Confirm(NET_WIRE_QSO_ID, 'g13', nroNotStored, 1500), 'not stored is an answer');
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(sent), 'that marks nothing');
      CheckEquals(0, d.Awaiting, 'and is no longer awaited');
   finally
      d.Free;
   end;
end;

procedure TNetResendTests.Test_AnEditIsDoneOnlyWhenEveryEditPostedForItWasConfirmed;
var
   d: TNetDelivery;
   sent, done: TNetMarks;
   lost: integer;
begin
   BeginTest('an edit is done only when every edit posted for that QSO was confirmed');
   d := TNetDelivery.Create;
   try
      d.Posted(NET_WIRE_EDIT_ID, 'g7', 7, 7);
      d.Posted(NET_WIRE_EDIT_ID, 'g7', 7, 7);
      CheckEquals(2, d.EditsInFlight, 'two edits are in flight for one QSO');
      d.Report(NET_KIND_EDITEDQSO, 7, True);
      d.Report(NET_KIND_EDITEDQSO, 7, True);
      d.Settle(0, lost);
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'both written clears nothing');

      d.Confirm(NET_WIRE_EDIT_ID, 'g7', nroStored, 1);
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'one confirmation does not clear the flag');
      CheckEquals(1, d.EditsInFlight, 'one is still in flight');

      d.Confirm(NET_WIRE_EDIT_ID, 'g7', nroStored, 2);
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(done), 'the second does');
      CheckTrue(done[0].Tag = 7, 'for that QSO');
      CheckEquals(0, Length(sent), 'an edit marks nothing sent');

      (* A newer edit posted before an older confirmation was written down. *)
      d.Posted(NET_WIRE_EDIT_ID, 'g6', 6, 6);
      d.Confirm(NET_WIRE_EDIT_ID, 'g6', nroStored, 2);
      d.Posted(NET_WIRE_EDIT_ID, 'g6', 6, 6);
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'the older confirmation does not clear the newer edit');
      d.Confirm(NET_WIRE_EDIT_ID, 'g6', nroStored, 2);
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(done), 'its own does');

      (* A LOST EDIT MUST NOT LEAVE THE ROW DIRTY FOR EVER. *)
      d.Posted(NET_WIRE_EDIT_ID, 'g8', 8, 8);
      d.ForgetInFlight;                       (* a new link session *)
      CheckEquals(0, d.EditsInFlight, 'a new link awaits nothing from the last');
      d.Posted(NET_WIRE_EDIT_ID, 'g8', 8, 8);
      d.Confirm(NET_WIRE_EDIT_ID, 'g8', nroStored, 3);
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(done), 'the resent edit, confirmed, is done');
   finally
      d.Free;
   end;
end;

procedure TNetResendTests.Test_AFailedOrRefusedEditIsNeverDoneByTheOnesAroundIt;
var
   d: TNetDelivery;
   sent, done: TNetMarks;
   lost: integer;
begin
   BeginTest('a failed or refused edit keeps the flag, whatever else was confirmed');
   d := TNetDelivery.Create;
   try
      (* The second of two writes fails. *)
      d.Posted(NET_WIRE_EDIT_ID, 'g7', 7, 7);
      d.Posted(NET_WIRE_EDIT_ID, 'g7', 7, 7);
      d.Report(NET_KIND_EDITEDQSO, 7, True);
      d.Report(NET_KIND_EDITEDQSO, 7, False);
      d.Settle(0, lost);
      CheckEquals(1, lost, 'one lost');
      d.Confirm(NET_WIRE_EDIT_ID, 'g7', nroStored, 1);
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'not done');
      CheckEquals(0, d.EditsInFlight, 'and the ledger is clear for the next edit');

      d.Posted(NET_WIRE_EDIT_ID, 'g7', 7, 7);
      d.Confirm(NET_WIRE_EDIT_ID, 'g7', nroStored, 2);
      d.TakeMarks(sent, done);
      CheckEquals(1, Length(done),
                  'a later edit, confirmed, carries the whole record and is done');

      (* The server could not store the first of two. *)
      d.Posted(NET_WIRE_EDIT_ID, 'g8', 8, 8);
      d.Posted(NET_WIRE_EDIT_ID, 'g8', 8, 8);
      d.Confirm(NET_WIRE_EDIT_ID, 'g8', nroNotStored, 3);
      d.Confirm(NET_WIRE_EDIT_ID, 'g8', nroStored, 4);
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'a refusal anywhere in the group means not done');

      (* A newer edit that could not be posted: an older reply, even one taken
        in and not yet written down, clears nothing. *)
      d.Posted(NET_WIRE_EDIT_ID, 'g9', 9, 9);
      d.Confirm(NET_WIRE_EDIT_ID, 'g9', nroStored, 5);
      d.EditNotPosted;
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'the held clear is dropped');
      d.Posted(NET_WIRE_EDIT_ID, 'g9', 9, 9);
      d.EditNotPosted;
      CheckFalse(d.Confirm(NET_WIRE_EDIT_ID, 'g9', nroStored, 6),
                 'and an edit still in flight is no longer awaited');
      d.TakeMarks(sent, done);
      CheckEquals(0, Length(done), 'so nothing is cleared');
   finally
      d.Free;
   end;
end;

procedure TNetResendTests.Test_SilenceIsNoReplyAtAllNotTheAgeOfThePost;
const
   LIMIT = NET_CONFIRM_TIMEOUT_MS;
var
   d: TNetDelivery;
   lost, silent, i: integer;
   gaveUp: string;
   stalled: boolean;

   procedure PostAndWrite(const aGuid: string; aTag: Int64; aAt: QWord);
   begin
      d.Posted(NET_WIRE_QSO_ID, aGuid, aTag, aTag);
      d.Report(NET_KIND_QSOINFO, aTag, True);
      d.Settle(aAt, lost);
   end;

begin
   BeginTest('silence is no reply at all, counted from the write');
   CheckTrue((LIMIT > 7000) and (LIMIT <= 10000),
             'above the 7.0 s a delivered QSO was late, at most the 10 s a real stall began at');
   d := TNetDelivery.Create;
   try
      d.Posted(NET_WIRE_QSO_ID, 'a', 1, 1);
      CheckFalse(d.CheckStall(100000000, LIMIT, silent, gaveUp),
                 'posted and not written starts no clock');
      d.ForgetInFlight;

      PostAndWrite('a', 1, 100000);
      CheckFalse(d.CheckStall(100000 + LIMIT - 1, LIMIT, silent, gaveUp), 'not yet');
      PostAndWrite('b', 2, 100000 + LIMIT - 100);
      CheckTrue(d.CheckStall(100000 + LIMIT, LIMIT, silent, gaveUp),
                'a newer write does not restart the clock');
      CheckEquals(2, silent, 'two awaited');
      CheckEquals(0, d.Awaiting, 'the link''s ledger is forgotten');
      d.ForgetInFlight;

      (* A LARGE RESEND ANSWERS FOR MINUTES and must not time out. *)
      for i := 1 to 300 do
         begin
         d.Posted(NET_WIRE_QSO_ID, 'r' + IntToStr(i), 1000 + i, 1000 + i);
         d.Report(NET_KIND_QSOINFO, 1000 + i, True);
         end;
      d.Settle(200000, lost);
      stalled := False;
      for i := 1 to 299 do
         begin
         d.Confirm(NET_WIRE_QSO_ID, 'r' + IntToStr(i), nroStored, 200000 + QWord(i) * 1000);
         stalled := stalled or
                    d.CheckStall(200000 + QWord(i) * 1000 + 999, LIMIT, silent, gaveUp);
         end;
      CheckFalse(stalled, '299 seconds of replies: never a stall');
      CheckFalse(d.CheckStall(499000 + LIMIT - 1, LIMIT, silent, gaveUp),
                 'counted from the last reply');
      (* "Not stored" and a reply to nothing known are progress too. *)
      d.Confirm(NET_WIRE_OFFLINE_ID, 'a restock row', nroNotStored, 505000);
      CheckFalse(d.CheckStall(499000 + LIMIT, LIMIT, silent, gaveUp), 'any reply is progress');
      CheckTrue(d.CheckStall(505000 + LIMIT, LIMIT, silent, gaveUp), 'then silence');
   finally
      d.Free;
   end;
end;

procedure TNetResendTests.Test_AMessageNeverAnsweredCanOnlyDropTheLinkThreeTimes;
const
   LIMIT = NET_CONFIRM_TIMEOUT_MS;
var
   d: TNetDelivery;
   sent, done: TNetMarks;
   lost, silent, link: integer;
   gaveUp: string;
   at: QWord;

   (* One link: both are sent; only 'good' is ever answered. *)
   function Drops: boolean;
   begin
      Inc(at, 1000000);
      d.ForgetInFlight;
      d.Posted(NET_WIRE_QSO_ID, 'bad', 1, 1);
      d.Posted(NET_WIRE_QSO_ID, 'good', 2, 2);
      d.Report(NET_KIND_QSOINFO, 1, True);
      d.Report(NET_KIND_QSOINFO, 2, True);
      d.Settle(at, lost);
      d.Confirm(NET_WIRE_QSO_ID, 'good', nroStored, at + 10);
      Result := d.CheckStall(at + 10 + LIMIT, LIMIT, silent, gaveUp);
   end;

begin
   BeginTest('a message the server never answers can drop the link three times, no more');
   d := TNetDelivery.Create;
   try
      at := 0;
      for link := 1 to NET_CONFIRM_MAX_STALL_DROPS do
         begin
         CheckTrue(Drops, 'drop ' + IntToStr(link));
         if link < NET_CONFIRM_MAX_STALL_DROPS then
            begin
            CheckEquals('', gaveUp, 'not given up yet');
            end
         else
            begin
            CheckTrue(Pos('bad', gaveUp) > 0, 'named when it is given up: ' + gaveUp);
            end;
         end;
      CheckFalse(Drops, 'the fourth link is left up');
      CheckFalse(Drops, 'and the fifth');
      CheckTrue(d.Confirm(NET_WIRE_QSO_ID, 'bad', nroStored, at + 20), 'a late reply still counts');
      d.TakeMarks(sent, done);
      CheckTrue(Length(sent) > 0, 'and marks the row');
      CheckTrue(Drops, 'having been answered, it may time a link again');
   finally
      d.Free;
   end;
end;

(* --------------------------------------------------------------------------- *)
(* the real uNet over a writer with no socket                                   *)
(* --------------------------------------------------------------------------- *)

(* WRITTEN IS STILL OWED, CONFIRMED IS SENT (protocol 7). The writer is held at a
  gate; the packet is posted and the row is unsent. Released, the writer writes
  -- and the row is STILL unsent, because a link can take writes and deliver
  nothing. The server's reply, through the real receive arm, marks it. *)
procedure TNetResendTests.Test_WrittenIsStillOwedAndConfirmedIsSent;
var
   link: TStubLink;
   rec: ContestExchange;
begin
   BeginTest('a written QSO is still owed; the server''s reply makes it sent');
   OpenScratchStore;
   link := TStubLink.Create;
   link.Gate := TEvent.Create(nil, True, False, '');
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1POST', 401, 1, False, False);

         CheckTrue(SendRecordToServer(NET_WIRE_QSO_ID, rec), 'the packet is posted');
         SettleServerProgress;
         CheckFalse(RowSent(401, 1), 'posted: the row is unsent');

         link.Gate.SetEvent;
         CheckTrue(WaitSettled(1), 'the writer wrote it and reported');
         SettleServerProgress;
         CheckFalse(RowSent(401, 1), 'WRITTEN: THE ROW IS STILL UNSENT');
         CheckEquals(1, integer(NetUnconfirmedCount), 'and counted as unconfirmed');

         FeedWireReply(NET_WIRE_QSO_ID, 'some-other-guid');
         CheckFalse(RowSent(401, 1), 'a reply naming another row marks nothing');
         FeedWireReply(NET_WIRE_QSO_ID, RowGuid(401, 1));
         CheckTrue(RowSent(401, 1), 'CONFIRMED: now the row is sent');
         CheckEquals(0, integer(tUSQ), 'and nothing is counted as unsent');
         CheckEquals(0, integer(NetUnconfirmedCount), 'nor as unconfirmed');
      finally
         link.Gate.SetEvent;
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Gate.Free;
      link.Free;
      CloseScratchStore;
   end;
end;

(* THE 2026-11-29 LINK: every write succeeds and nothing arrives. The station
  drops it after the limit, and the next link sends every QSO and edit logged in
  that window again, as NEW and EDIT messages, which the server relays. *)
procedure TNetResendTests.Test_ALinkThatTakesWritesAndAnswersNothingIsDroppedAndAllIsResent;
var
   silentLink, next: TStubLink;
   first, second, edited: ContestExchange;
begin
   BeginTest('a link that takes writes and answers nothing is dropped, and everything is resent');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   silentLink := TStubLink.Create;
   next := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(silentLink.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         first := AppendRow('K1PS8', 406, 1, False, False);
         second := AppendRow('K13B8', 407, 1, False, False);
         edited := AppendRow('K1EDT', 408, 1, True, True);
         CheckTrue(SendRecordToServer(NET_WIRE_QSO_ID, first), 'posted');
         CheckTrue(SendRecordToServer(NET_WIRE_QSO_ID, second), 'posted');
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, edited), 'posted');
         CheckTrue(WaitSettled(3), 'all three were written');
         CheckFalse(NetCheckConfirmStall(GetTickCount64), 'at once it is not silent');
         CheckFalse(RowSent(406, 1) or RowSent(407, 1), 'nothing is marked sent');
         CheckTrue(RowDirty(408, 1), 'and the edit is still owed');
         CheckTrue(NetCheckConfirmStall(GetTickCount64 + NET_CONFIRM_TIMEOUT_MS + 1),
                   'after the limit the link is dropped');
         CheckFalse(NetIsConnected, 'it is down');
         CheckFalse(NetCheckConfirmStall(GetTickCount64 + 100000), 'and is dropped once');
      finally
         NetClient.Free;
         NetClient := nil;
      end;

      NetClient := TNetClient.CreateWithWriter(next.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         NetServiceResend;
         CheckTrue(WaitWrites(next, 4), 'the resend and the note were written');
         CheckEquals('QK1PS8,QK13B8,EK1EDT,S', next.WrittenText,
                     'new QSOs as new, the edit as an edit');
         CheckEquals(3, ConfirmWritten(next), 'the server answers all three');
         CheckTrue(RowSent(406, 1) and RowSent(407, 1), 'both are sent');
         CheckFalse(RowDirty(408, 1), 'and the edit is done');
         CheckEquals(0, integer(NetUnconfirmedCount), 'nothing is unconfirmed');
         CheckFalse(NetCheckConfirmStall(GetTickCount64 + 100000),
                    'with nothing awaited, silence is not a fault');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      next.Free;
      silentLink.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

procedure TNetResendTests.Test_NotStoredKeepsTheRowOwedAndIsNotSilence;
var
   link: TStubLink;
   rec: ContestExchange;
begin
   BeginTest('"not stored" keeps the row owed and does not drop the link');
   OpenScratchStore;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1FULL', 409, 1, False, False);
         CheckTrue(SendRecordToServer(NET_WIRE_QSO_ID, rec), 'posted');
         CheckTrue(WaitSettled(1), 'written');
         FeedWireReply(NET_WIRE_QSO_ID, RowGuid(409, 1), nroNotStored);
         CheckFalse(RowSent(409, 1), 'the row stays owed');
         CheckEquals(1, integer(NetUnconfirmedCount), 'and counted');
         CheckEquals(0, NetDeliveryLedger.Awaiting, 'but nothing is awaited');
         CheckFalse(NetCheckConfirmStall(GetTickCount64 + 100000),
                    'so a full server disk does not make the station reconnect');
         CheckTrue(NetIsConnected, 'the link stays up');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      CloseScratchStore;
   end;
end;

(* THE NEWER EDIT NEVER LEFT. Edit one is posted; the link goes down; edit two is
  committed and cannot be posted; edit one's reply, already read, is handled. The
  row must stay dirty. *)
procedure TNetResendTests.Test_AnEditThatCannotBePostedIsNotClearedByAnEarlierReply;
var
   link: TStubLink;
   rec: ContestExchange;
   guid: string;
begin
   BeginTest('an edit that cannot be posted is not cleared by an earlier edit''s reply');
   OpenScratchStore;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1TWOED', 410, 1, True, True);
         guid := RowGuid(410, 1);
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'the first edit is posted');
         CheckTrue(WaitSettled(1), 'written');
         NetDisconnect;
         CheckFalse(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'the second cannot be');
         FeedWireReply(NET_WIRE_EDIT_ID, guid);
         CheckTrue(RowDirty(410, 1), 'the row is still dirty');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      CloseScratchStore;
   end;
end;

(* WHAT GOES ON THE WIRE AND WHAT GOES IN THE LOG ARE DIFFERENT THINGS. The
  packet tells the server (and every other station) the QSO is sent and clean,
  so nobody sends it back; the record the caller keeps, and stores, is exactly
  as the caller made it. *)
procedure TNetResendTests.Test_ThePacketSaysSentButTheRecordIsLeftAlone;
var
   link: TStubLink;
   rec: ContestExchange;
begin
   BeginTest('the packet says sent and clean; the caller''s record is not touched');
   OpenScratchStore;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1WIRE', 402, 1, False, True);
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'posted');
         CheckTrue(WaitSettled(1), 'written');
         SettleServerProgress;

         CheckFalse(rec.ceSendToServer, 'the record is still unsent');
         CheckTrue(rec.ceNeedSendToServerAE, 'and still dirty');
         (* PROTOCOL 5: the message is the stored row's ON-WIRE columns. The
           sent and dirty flags are this database's own and are not among them
           (before, the packet said "sent, not dirty"); the guid is the key. *)
         CheckTrue(QsoWireColumns.IndexOfName('sent_to_server') < 0,
                   'the wire has no sent flag');
         CheckTrue(QsoWireColumns.IndexOfName('server_dirty') < 0,
                   'and no dirty flag');
         CheckEquals('K1WIRE', link.LastValue('callsign'), 'the message carries the row');
         CheckEquals(RowGuid(402, 1), link.LastValue('guid'),
                     'and its guid, the identity every station shares');
         CheckTrue(RowGuid(402, 1) <> '', 'the row has a guid');
         CheckEquals(integer(Ord(WireComputerID)), integer(link.LastSender),
                     'and this station''s id as the sender');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      CloseScratchStore;
   end;
end;

(* A WRITE THAT DOES NOT COMPLETE LEAVES THE ROW OWING, and the next link sends
  it: nothing in the log said it was sent, so nothing was lost. *)
procedure TNetResendTests.Test_AWriteThatFailsLeavesTheRowUnsentAndTheNextLinkSendsIt;
var
   link, next: TStubLink;
   rec: ContestExchange;
begin
   BeginTest('a write that fails leaves the row unsent, and the next link sends it');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   link := TStubLink.Create;
   next := TStubLink.Create;
   try
      link.FailFrom := 1;
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1LOST', 403, 1, False, False);
         CheckTrue(SendRecordToServer(NET_WIRE_QSO_ID, rec), 'posted: the link was up');
         CheckTrue(WaitSettled(1), 'the writer reported');
         SettleServerProgress;
         CheckFalse(RowSent(403, 1), 'the write failed: the row stays unsent');
         CheckEquals(1, integer(tUSQ), 'and is counted as unsent');
         CheckEquals(0, link.WrittenCount, 'nothing was written');
      finally
         NetClient.Free;
         NetClient := nil;
      end;

      (* THE NEXT LINK. *)
      NetClient := TNetClient.CreateWithWriter(next.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         NetServiceResend;
         CheckTrue(WaitWrites(next, 2), 'the catch-up was written');
         SettleServerProgress;
         CheckEquals('QK1LOST,S', next.WrittenText,
                     'the QSO, then the note that a batch arrived');
         CheckFalse(RowSent(403, 1), 'written: still owed');
         CheckEquals(1, ConfirmWritten(next), 'the server answers it');
         CheckTrue(RowSent(403, 1), 'confirmed: now it is sent');
         CheckEquals(0, integer(tUSQ), 'and nothing is counted as unsent');
         CheckEquals(1, gNotices.Count, 'the operator was told once');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      next.Free;
      link.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

procedure TNetResendTests.Test_AnEditIsCleanedOnlyOnceBothPacketsWereConfirmed;
var
   link: TStubLink;
   rec: ContestExchange;
   guid: string;
begin
   BeginTest('an edit is cleaned once both edit packets were confirmed');
   OpenScratchStore;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1EDIT', 404, 1, True, True);
         guid := RowGuid(404, 1);
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'the first edit is posted');
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'and a second');
         CheckEquals(2, NetDeliveryLedger.EditsInFlight, 'both are in flight');
         CheckTrue(WaitSettled(2), 'both were written');
         SettleServerProgress;
         CheckTrue(RowDirty(404, 1), 'written: still dirty');
         FeedWireReply(NET_WIRE_EDIT_ID, guid);
         CheckTrue(RowDirty(404, 1), 'one confirmation: still dirty');
         FeedWireReply(NET_WIRE_EDIT_ID, guid);
         CheckFalse(RowDirty(404, 1), 'both: the row is clean');
         CheckTrue(RowSent(404, 1), 'and was sent all along');
         CheckEquals(0, integer(tUSQE), 'nothing is counted as edited');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      CloseScratchStore;
   end;
end;

procedure TNetResendTests.Test_AnEditWhoseWriteFailedStaysDirty;
var
   link: TStubLink;
   rec: ContestExchange;
begin
   BeginTest('an edit whose write failed stays dirty');
   OpenScratchStore;
   link := TStubLink.Create;
   try
      (* The first edit is written and confirmed, the second fails: the log must
        still say the server holds an older version. *)
      link.FailFrom := 2;
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         rec := AppendRow('K1EFAIL', 405, 1, True, True);
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'the first edit is posted');
         CheckTrue(SendRecordToServer(NET_WIRE_EDIT_ID, rec), 'and a second');
         CheckTrue(WaitSettled(2), 'both finished');
         SettleServerProgress;
         CheckEquals(1, ConfirmWritten(link), 'the server answers the one it got');
         CheckTrue(RowDirty(405, 1), 'the row is still dirty');
         CheckEquals(1, integer(tUSQE), 'and counted as edited');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      CloseScratchStore;
   end;
end;

(* THE SERVER'S HELLO IS WHAT RELEASES THE CATCH-UP. A link that is merely up
  proves nothing: nothing is posted before it, and after it exactly once. *)
procedure TNetResendTests.Test_TheServersHelloReleasesTheCatchUpOncePerLink;
var
   link: TStubLink;
   res: TResendResult;
begin
   BeginTest('the server''s HELLO releases the catch-up, once per link');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         AppendRow('K1ONE', 411, 1, False, False);
         AppendRow('K1TWO', 412, 1, False, False);

         NetServiceResend;
         res := ResendOfflineWork;
         CheckEquals(0, res.Qsos + res.Edits, 'before the HELLO nothing is sent');
         Sleep(50);
         CheckEquals(0, link.Attempts, 'and nothing reached the writer');

         FeedHello(0, '');
         Sleep(50);
         CheckEquals(0, link.Attempts,
                     'the HELLO itself posts nothing: it waits for the end of the drain');
         NetServiceResend;
         CheckTrue(WaitWrites(link, 3), 'now the two QSOs go, and the note');
         SettleServerProgress;
         CheckEquals(2, link.CountOf('Q'), 'two QSO packets');
         CheckEquals(1, gNotices.Count, 'one notice');
         CheckTrue(Pos('2 QSO(s)', gNotices[0]) > 0, 'that names the count: ' + gNotices[0]);

         (* ANOTHER HELLO ON THE SAME LINK, another service: nothing more. *)
         AppendRow('K1THREE', 413, 1, False, False);
         FeedHello(0, '');
         NetServiceResend;
         res := ResendOfflineWork;
         CheckEquals(0, res.Qsos + res.Edits, 'once per link: nothing is sent twice');
         Sleep(50);
         CheckEquals(2, link.CountOf('Q'), 'and nothing more was written');
         CheckEquals(1, gNotices.Count, 'nor said');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

(* EXACTLY WHAT IS OWED. Six rows: three never sent, one sent and edited, one
  both, one with no identity at all (an import), one up to date. The catch-up
  posts a QSO packet for the three never-sent ones and an edit packet for the two
  edited ones, in log order, and never touches the import or the clean one. When
  they have been written every flag is clear and the counts are zero. *)
procedure TNetResendTests.Test_TheCatchUpSendsExactlyWhatIsOwedAndAnImportIsNeverSent;
var
   link: TStubLink;
   res: TResendResult;
   sent, dirty: boolean;
begin
   BeginTest('the catch-up sends exactly what is owed and an import is never sent');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   link := TStubLink.Create;
   try
      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         AppendRow('K1A', 421, 1, False, False);   (* never sent *)
         AppendRow('K1B', 422, 1, False, False);   (* never sent *)
         AppendRow('K1C', 423, 1, True,  True);    (* sent, then edited *)
         AppendRow('K1D', 424, 1, False, True);    (* never sent, and edited *)
         AppendRow('K1E', 0,   0, False, False);   (* an import *)
         AppendRow('K1F', 425, 1, True,  False);   (* up to date *)

         FeedHello(0, '');
         NetServiceResend;
         CheckTrue(WaitWrites(link, 6), 'five QSO or edit packets and the note were written');
         SettleServerProgress;

         CheckEquals('QK1A,QK1B,EK1C,QK1D,EK1D,S', link.WrittenText,
                     'a QSO for each never sent, an edit for each edited, in log order');
         CheckEquals(3, integer(tUSQ), 'all written, none confirmed: three still owed');
         CheckEquals(2, integer(tUSQE), 'and two edits');
         CheckEquals(5, ConfirmWritten(link), 'the server answers the five');

         ReadFlags(421, 1, sent, dirty);
         CheckTrue(sent and (not dirty), 'A is sent');
         ReadFlags(422, 1, sent, dirty);
         CheckTrue(sent and (not dirty), 'B is sent');
         ReadFlags(423, 1, sent, dirty);
         CheckTrue(sent and (not dirty), 'C is clean');
         ReadFlags(424, 1, sent, dirty);
         CheckTrue(sent and (not dirty), 'D is sent and clean');
         ReadFlags(0, 0, sent, dirty);
         CheckFalse(sent, 'the import is as it was: never sent, and never owed');
         ReadFlags(425, 1, sent, dirty);
         CheckTrue(sent and (not dirty), 'F is untouched');

         CheckEquals(0, integer(tUSQ), 'no QSO is counted as unsent');
         CheckEquals(0, integer(tUSQE), 'no edit is counted as pending');
         CheckEquals(1, gNotices.Count, 'one notice');
         CheckTrue((Pos('3 QSO(s)', gNotices[0]) > 0) and (Pos('2 edit(s)', gNotices[0]) > 0),
                   'it names 3 QSOs and 2 edits: ' + gNotices[0]);

         res := ResendOfflineWork;
         CheckEquals(0, res.Qsos + res.Edits, 'and a second call finds nothing to do');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

(* A LINK THAT FALLS HALFWAY. Ten QSOs are owed; the link takes five and then
  every write fails. The five are marked, the five are not, and the next link
  sends exactly those five -- each QSO reaches a server once between the two. *)
procedure TNetResendTests.Test_ALinkThatFallsMidBurstLeavesTheRestForTheNextOne;
var
   first, second: TStubLink;
   i: integer;
begin
   BeginTest('a link that falls mid-burst leaves the rest for the next one');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   first := TStubLink.Create;
   second := TStubLink.Create;
   try
      for i := 1 to 10 do
         begin
         AppendRow('K1B' + IntToStr(i), 430 + i, 1, False, False);
         end;

      first.FailFrom := 6;   (* writes 1..5 go, the rest fail *)
      NetClient := TNetClient.CreateWithWriter(first.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         NetServiceResend;
         CheckTrue(WaitWrites(first, 11), 'all ten and the note were attempted');
         SettleServerProgress;
         CheckEquals(5, first.CountOf('Q'), 'five went');
         CheckEquals(5, ConfirmWritten(first), 'and the server answers those five');
         CheckEquals(5, integer(tUSQ), 'five are still owed');
         for i := 1 to 5 do
            begin
            CheckTrue(RowSent(430 + i, 1), 'row ' + IntToStr(i) + ' went and is marked');
            end;
         for i := 6 to 10 do
            begin
            CheckFalse(RowSent(430 + i, 1), 'row ' + IntToStr(i) + ' did not and is not');
            end;
      finally
         NetClient.Free;
         NetClient := nil;
      end;

      NetClient := TNetClient.CreateWithWriter(second.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         NetServiceResend;
         CheckTrue(WaitWrites(second, 6), 'the five and the note were written');
         SettleServerProgress;
         CheckEquals('QK1B6,QK1B7,QK1B8,QK1B9,QK1B10,S', second.WrittenText,
                     'exactly the five that had not gone, and none of the five that had');
         CheckEquals(5, ConfirmWritten(second), 'confirmed');
         CheckEquals(0, integer(tUSQ), 'and none is owed now');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      second.Free;
      first.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

(* A LONG OUTAGE IS HUNDREDS OF QSOS. Two hundred are owed; all two hundred are
  posted by one call on the main thread (no wait per record), written in order,
  and marked. *)
procedure TNetResendTests.Test_ABurstOfTwoHundredIsPostedWhole;
const
   BURST = 200;
var
   link: TStubLink;
   i: integer;
   started: QWord;
   elapsed: QWord;
   res: TResendResult;
begin
   BeginTest('a burst of two hundred owed QSOs is posted whole, with no wait per record');
   OpenScratchStore;
   gNotices := TStringList.Create;
   ResendNoticeSink := RecordNotice;
   link := TStubLink.Create;
   try
      for i := 1 to BURST do
         begin
         AppendRow('K1N' + IntToStr(i), 5000 + i, 1, False, False);
         end;

      NetClient := TNetClient.CreateWithWriter(link.Write);
      AttachNetClient(NetClient);
      try
         NetBeginLinkSession;
         FeedHello(0, '');
         started := GetTickCount64;
         res := ResendOfflineWork;
         RunOutbox;
         elapsed := GetTickCount64 - started;
         CheckEquals(BURST, res.Qsos, 'all two hundred were posted');
         WriteLn('[MEASURE] resend of 200 posted in ', elapsed, ' ms');
         (* 2 SECONDS (issue 381). Measured 2026-12-28: 32 ms in a normal build,
           390 ms in the checked one (heaptrc, -gt), 3,156 ms there when each row
           was read by its own statement. About 5 times the checked number, for a
           slower or busy CI machine; the old one-second wait per record would be
           200 s. *)
         Check(elapsed < 2000,
               'in well under the 200 seconds the old one-second wait per record cost: ' +
               IntToStr(Integer(elapsed)) + ' ms');
         CheckTrue(WaitWrites(link, BURST + 1), 'and all were written, with the note');
         SettleServerProgress;
         CheckEquals(BURST, link.CountOf('Q'), 'two hundred QSO packets');
         CheckEquals(BURST, integer(tUSQ), 'written, not confirmed: all still owed');
         started := GetTickCount64;
         CheckEquals(BURST, ConfirmWritten(link), 'two hundred replies');
         (* THE COST OF A REPLY PER ROW (issue 381): the replies of one read are
           one transaction and one recount. *)
         WriteLn('[MEASURE] 200 replies taken in and marked in ',
                 GetTickCount64 - started, ' ms');
         CheckEquals(0, integer(tUSQ), 'none is owed any more');
         CheckTrue(RowSent(5000 + BURST, 1), 'the last is marked');
      finally
         NetClient.Free;
         NetClient := nil;
      end;
   finally
      link.Free;
      ResendNoticeSink := nil;
      FreeAndNil(gNotices);
      CloseScratchStore;
   end;
end;

(* A QSO THAT ARRIVES TWICE IS LOGGED ONCE (protocol 5: judged by GUID). The real
  wire QSO arm is fed a message whose guid the log already holds (a station
  sending again what it had sent): the arm ignores it and counts it, and the log
  does not grow. A guid the log does not hold is not "known", and the empty guid
  is never known. *)
procedure TNetResendTests.Test_AQsoThatArrivesTwiceIsLoggedOnce;
var
   desync: boolean;
   before, dupes: integer;
   known: ContestExchange;
   values: TWireValues;
   repo: TLogRepository;
begin
   BeginTest('a QSO that arrives twice is logged once');
   OpenScratchStore;
   try
      NetBeginLinkSession;
      FeedHello(PEER, ContestId(Contest));
      known := AppendRow('K1HAVE', 441, 1, True, False);
      repo := LogStoreRepository;
      before := integer(repo.RecordCount);
      dupes := NetDuplicateQsosIgnored;

      CheckTrue(RowWire(441, 1, values), 'the stored row reads as wire values');
      CheckTrue(ReceivedGuidIsKnown(WireValue(values, 'guid')), 'a stored guid is known');
      CheckFalse(ReceivedGuidIsKnown('not-a-guid-this-log-holds'), 'a guid the log does not hold is not');
      CheckFalse(ReceivedGuidIsKnown(''), 'the empty guid is never known');
      CheckEquals(dupes + 1, NetDuplicateQsosIgnored,
                  'only the first was counted as a duplicate');

      CheckEquals(Length(BuildWireMessage(NET_WIRE_QSO_ID, PEER, QsoWireColumns, values)),
                  FeedWireMessage(NET_WIRE_QSO_ID, PEER, values, desync),
                  'the whole message was consumed');
      CheckFalse(desync, 'and the stream stayed on a message boundary');
      CheckTrue(NetDuplicateQsosIgnored >= dupes + 2, 'the arm turned the copies away');
      CheckEquals(before, integer(repo.RecordCount), 'and the log did not grow');
      CheckTrue(known.ceQSOID1 = 441, 'the row is the one that was stored');
   finally
      CloseScratchStore;
   end;
end;

(* THE GUID SET. What the resend and the catch-up ask "is this guid held?" with:
  a guid is held once however often it is added, and the empty guid is never
  held (it names nothing -- the old pair (0, 0)). *)
procedure TNetResendTests.Test_AGuidSetHoldsGuidsOnceAndNeverTheEmptyOne;
var
   s: TGuidSet;
begin
   BeginTest('a guid set holds a guid once and never the empty one');
   s := TGuidSet.Create;
   try
      s.Add('11111111-1111-1111-1111-111111111111');
      s.Add('22222222-2222-2222-2222-222222222222');
      s.Add('11111111-1111-1111-1111-111111111111');
      s.Add('');
      CheckEquals(2, s.Count, 'two guids, one added twice, and the empty one refused');
      CheckTrue(s.Contains('22222222-2222-2222-2222-222222222222'), 'a held guid is found');
      CheckFalse(s.Contains('22222222-2222-2222-2222-222222222223'), 'one that differs by a digit is not');
      CheckFalse(s.Contains(UpperCase('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')),
                 'a guid never added is not held');
      s.Add('abcdef00-0000-0000-0000-000000000000');
      CheckFalse(s.Contains(UpperCase('abcdef00-0000-0000-0000-000000000000')),
                 'the compare is exact: case matters');
      CheckFalse(s.Contains(''), 'the empty guid is never held');
      s.Clear;
      CheckEquals(0, s.Count, 'Clear forgets everything');
   finally
      s.Free;
   end;
end;

(* THE .TRW READER IS GONE FROM THE NETWORK UNIT, and the sync worker no longer
  starts the resend: it ran on a thread that must not touch the log, from a call
  nothing reaches. A source read -- the alternative is a test that passes
  whether or not the dead path came back. *)
procedure TNetResendTests.Test_TheOldReaderOfTheBinaryLogIsGone;
var
   root, net, sync: string;

   function Slurp(const aRelative: string): string;
   var
      lines: TStringList;
   begin
      lines := TStringList.Create;
      try
         lines.LoadFromFile(AnsiString(ExpandFileName(root + aRelative)));
         Result := lines.Text;
      finally
         lines.Free;
      end;
   end;

   (* The body of a routine, from its implementation header to the next
     top-level "end;" at the start of a line. *)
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

begin
   BeginTest('the old .TRW reader of the resend is gone');
   root := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim + 'src' + PathDelim;
   net := Slurp('uNet.pas');
   sync := Slurp('uGetServerLog.pas');

   CheckEquals(0, Pos('procedure CommitChangesInLocalLog', net),
               'uNet declares no CommitChangesInLocalLog');
   CheckEquals(0, Pos(LineEnding + '  CommitChangesInLocalLog;', sync),
               'the sync unit does not call it');
   (* The implementation, not the declaration: its header is followed by the
     routine's var block. *)
   (* The message is built in PostWireRow (protocol 5), from the stored row. *)
   CheckEquals(0, Pos('rec.ceSendToServer :=',
                      BodyOf(net, 'function PostWireRow(')),
               'PostWireRow (what SendRecordToServer posts through) does not ' +
               'write the record''s flag');
   CheckTrue(Pos('NetServiceResend;', BodyOf(net, 'procedure TNetDrainer.Drain(')) > 0,
             'the drain services the catch-up after the buffer is handled');
   CheckTrue(Pos('GResendDue := True', BodyOf(net, 'procedure HandleHelloReceived(')) > 0,
             'the server''s HELLO is what makes it due');
end;

procedure TNetResendTests.RunAllTests;
begin
   Test_ATagCarriesBothIdsAndZeroMeansNone;
   Test_ARowOwesWhatItsFlagsSayAndNothingWithoutAnIdentity;
   Test_TheSequenceNeverRepeatsInOneClockStep;
   Test_TheSequenceFollowsAClockThatMovesOnAndWraps;
   Test_AWrittenQsoIsStillOwedAndAConfirmedOneIsSent;
   Test_AnEditIsDoneOnlyWhenEveryEditPostedForItWasConfirmed;
   Test_AFailedOrRefusedEditIsNeverDoneByTheOnesAroundIt;
   Test_SilenceIsNoReplyAtAllNotTheAgeOfThePost;
   Test_AMessageNeverAnsweredCanOnlyDropTheLinkThreeTimes;

   Test_WrittenIsStillOwedAndConfirmedIsSent;
   Test_ALinkThatTakesWritesAndAnswersNothingIsDroppedAndAllIsResent;
   Test_NotStoredKeepsTheRowOwedAndIsNotSilence;
   Test_AnEditThatCannotBePostedIsNotClearedByAnEarlierReply;
   Test_ThePacketSaysSentButTheRecordIsLeftAlone;
   Test_AWriteThatFailsLeavesTheRowUnsentAndTheNextLinkSendsIt;
   Test_AnEditIsCleanedOnlyOnceBothPacketsWereConfirmed;
   Test_AnEditWhoseWriteFailedStaysDirty;
   Test_TheServersHelloReleasesTheCatchUpOncePerLink;
   Test_TheCatchUpSendsExactlyWhatIsOwedAndAnImportIsNeverSent;
   Test_ALinkThatFallsMidBurstLeavesTheRestForTheNextOne;
   Test_ABurstOfTwoHundredIsPostedWhole;
   Test_AQsoThatArrivesTwiceIsLoggedOnce;
   Test_AGuidSetHoldsGuidsOnceAndNeverTheEmptyOne;
   Test_TheOldReaderOfTheBinaryLogIsGone;
end;

end.
