unit uNetResend;
{$I tr4w.inc}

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

(*
  WHAT THE SERVER HAS, AND WHAT STILL HAS TO BE TOLD TO IT (Phase 1, C5,
  2026-10-27).

  NY4I: a station that reboots or loses the link in the middle of a contest must
  catch up when the link comes back. The QSOs and edits it made meanwhile are
  rows in the SQLite log with sent_to_server = 0 or server_dirty = 1; this unit
  is the part of "send them again" that needs no socket, no store and no widget
  set, so it can be unit tested on its own. (A leaf, like uNetHello: the
  repository answers WHICH rows, uNet posts them, and this decides what each one
  needs and when a flag may change.)

  THREE ANSWERS LIVE HERE.

  1. WHICH PACKETS A ROW STILL OWES (ResendNeedsOf). A row owes a QSO packet
     while sent_to_server is 0 and an edit packet while server_dirty is 1. A row
     with no network identity (both ids 0 -- an imported QSO, which never went
     through the network path) owes nothing: it cannot be told apart from its
     neighbours on the wire, nor marked afterwards by its ids.

  2. WHEN A FLAG MAY CHANGE (TNetDelivery), protocol 7 (issue 407). A QSO counts
     as SENT only when THE SERVER SAYS it holds it: a reply naming the row's guid
     (NET_WIRE_REPLY_ID), outcome "stored" or "already held". A socket write is
     no proof -- on 2026-11-29 (CQ WW CW) writes succeeded for seconds on a link
     that delivered nothing, and three QSOs were recorded as sent that the server
     never read. The write only STARTS THE CLOCK. Until the reply arrives the row
     stays owed, so the resend on the next link sends it again, as a NEW QSO or
     an EDIT, and the server relays it. The server and every station ignore a
     QSO whose guid they hold, so a second send is harmless.
     An EDIT clears server_dirty only when EVERY edit packet posted for that QSO
     has been confirmed: replies come back in order on one link, and an older
     confirmation must not clear a newer edit. An edit that failed to write, that
     the server answered "not stored", or that could not be posted at all, keeps
     the flag; a later link sends it again.
     "NOT STORED" (a full disk, a refused row) keeps the row owed and is NOT
     silence: it counts as progress and causes no reconnect.
     THE LEDGER IS OF ONE LINK. ForgetInFlight empties it when a link session
     begins, or one lost edit would leave its row dirty for ever.

  2b. SILENCE (CheckStall). When something written is awaiting a reply and NO
     REPLY AT ALL has arrived for NET_CONFIRM_TIMEOUT_MS -- counted from the
     later of the last reply and the write of the oldest message awaited -- the
     link is not delivering, and the caller drops it so the existing reconnect
     and resend do the rest. It is not the age of the oldest post: a large resend
     takes minutes and replies all the way through. A newer write does not
     restart the clock, or a QSO every few seconds would hide a dead link.
     BOUNDED: each message awaited when a stall is declared gets a strike, by
     (kind, guid), kept ACROSS links and cleared by any reply for it. After
     NET_CONFIRM_MAX_STALL_DROPS strikes it no longer times a link (it is still
     owed, still resent, and its late reply still counts), so a row the server
     never answers cannot reconnect the station for ever. The caller logs it.

  3. A QSO ID THAT IS UNIQUE (NextQsoSequence). ceQSOID1 is a tick taken once at
     program start; ceQSOID2 was GetTickCount64 at the moment of the QSO, whose
     resolution on Windows is 10 to 16 ms. Two records created inside one clock
     step -- the QTC loop writes up to ten, and sleeps between them only while
     the link is up -- carried the SAME pair. The servers and the stations now
     ignore a QSO whose pair they hold, so the second would have vanished. This
     makes ceQSOID2 strictly increasing within a run.

  THREADS. Report is called on the WRITER thread and ForgetInFlight on the
  CONNECT thread; the rest of TNetDelivery is the MAIN thread's. All of its
  state is under one lock. NextQsoSequence is the main thread's. No clock is
  read here: every tick is a parameter.
*)

interface

uses
   SysUtils,
   Classes,
   Contnrs,
   SyncObjs,
   VC,
   uNetFraming;   (* TNetReplyOutcome and the length-framed ids *)

const
   (* HOW LONG THE LINK MAY SAY NOTHING WHILE A QSO OR EDIT AWAITS ITS REPLY.
     From 2026-11-29: QSOs arrived 3.8 to 7.0 s late and WERE delivered, so the
     limit is above 7 s; the real stalls, which lost QSOs, lasted 10 to 16 s.
     The caller checks on the link's retry timer, so a drop comes up to one
     NETWORK STATUS UPDATE INTERVAL later than this. *)
   NET_CONFIRM_TIMEOUT_MS = 10000;
   (* How many times one unanswered message may cost the station its link. *)
   NET_CONFIRM_MAX_STALL_DROPS = 3;

const
   (* The packet kinds uNet.NetPacketKind names, as the send queue carries them. *)
   NET_KIND_QSOINFO    = 'QSOINFO';
   NET_KIND_EDITEDQSO  = 'EDITEDQSO';
   NET_KIND_OFFLINEQSO = 'OFFLINEQSO';

type
   TNetTags = array of Int64;

(* A QSO'S IDENTITY ON THE WIRE, in one Int64 so the send queue can carry it with
  the packet: ceQSOID1 in the high half, ceQSOID2 in the low. 0 means "no
  identity" (both ids 0), which is also what an untagged packet carries. *)
function NetQsoTag(aId1, aId2: Cardinal): Int64;
procedure NetTagIds(aTag: Int64; out aId1, aId2: Cardinal);

(* Does this QSO have an identity the network can use? *)
function QsoHasNetworkIdentity(const aRec: ContestExchange): boolean;

type
   TResendNeeds = record
      (* The server has never been given this QSO. *)
      NeedsQso: boolean;
      (* The server has an older version of it. *)
      NeedsEdit: boolean;
   end;

function ResendNeedsOf(const aRec: ContestExchange): TResendNeeds;

(* THE NEXT ceQSOID2: aTick (GetTickCount64 truncated to a Cardinal), or one
  more than the previous answer when the clock has not moved on. Wraps with
  the tick. MAIN THREAD. *)
function NextQsoSequence(aTick: Cardinal): Cardinal;

(* Forget the previous answer. For the unit tests. *)
procedure ResetQsoSequence;

type
   (* ONE ROW WAITING TO BE POSTED. aGuid '' means "whatever the row holds". *)
   TNetOutboxItem = record
      RecordType: Word;
      RowId: Int64;
      Tag: Int64;
      Guid: string;
      (* Set by Advance: False for a row that was skipped. *)
      Posted: boolean;
   end;

   (* A CONFIRMED MESSAGE: the row's network pair and the row itself. *)
   TNetMark = record
      Tag: Int64;
      RowId: Int64;
   end;

   TNetMarks = array of TNetMark;

   (* THE ROWS A LARGE RESEND OR RESTOCK STILL HAS TO POST (issue 381). Keys
     only, in the order they are to go: a row is read when it is posted, so an
     edit made while it waits goes with it. Filled for ONE link (aSession);
     rows of an older link are dropped by the owner. MAIN THREAD. *)
   TNetOutbox = class(TObject)
   private
      FItems: array of TNetOutboxItem;
      FCount: integer;
      FNext: integer;
      FSession: integer;
   public
      (* Empties it and records which link it is filled for. *)
      procedure Start(aSession: integer);
      procedure Clear;
      procedure Add(aRecordType: Word; aRowId, aTag: Int64; const aGuid: string);
      (* How many are still to be posted, and the aOffset'th of them (0 is next). *)
      function Pending: integer;
      function Item(aOffset: integer): TNetOutboxItem;
      (* The next one has been dealt with: posted, or skipped. *)
      procedure Advance(aPosted: boolean);
      (* How many of aRecordType have been posted. *)
      function PostedCount(aRecordType: Word): integer;
      property Session: integer read FSession;
   end;

   TNetWriteOutcome = record
      Kind: string;
      Tag: Int64;
      Written: boolean;
   end;

   TNetWriteOutcomes = array of TNetWriteOutcome;

   (* WHAT THE SERVER HAS NOT YET CONFIRMED, and what the log may now record.
     See the unit header, 2 and 2b. *)
   TNetDelivery = class(TObject)
   private
      FLock: TCriticalSection;
      FOutcomes: TNetWriteOutcomes;
      FCount: integer;
      (* The messages awaiting a reply, in the order they were posted. *)
      FAwaited: TObjectList;
      (* Every entry before this one has had its write reported. *)
      FNextUnwritten: integer;
      (* Rows (tags) with an edit that did not reach the server's log: a
        confirmation of another edit of the same row must not clear it. *)
      FBadEdits: TNetTags;
      (* Confirmed, not yet taken by TakeMarks. *)
      FSent: TNetMarks;
      FEditsDone: TNetMarks;
      (* When the last reply of any kind arrived on this link. 0 = none. *)
      FLastReplyAt: QWord;
      (* Strikes by kind and guid: one sorted line each, with its count. KEPT
        ACROSS LINKS. SORTED because a silent link can strike thousands of rows
        at once and every reply looks its row up. AnsiString lines, because
        TStringList's own methods take them. *)
      FStrikes: TStringList;
      function StrikeKey(aKindId: Word; const aGuid: string): AnsiString;
      function StrikesFor(aKindId: Word; const aGuid: string): integer;
      procedure AddStrike(aKindId: Word; const aGuid: string);
      procedure ForgetStrikes(aKindId: Word; const aGuid: string);
      procedure DeleteAwaited(aAt: integer);
      function HasEditAwaited(aTag: Int64): boolean;
      procedure ForgetInFlightLocked;
   public
      constructor Create;
      destructor Destroy; override;

      (* MAIN THREAD. A wire message of kind aKindId (NET_WIRE_QSO_ID, _EDIT_ID
        or _OFFLINE_ID) naming aGuid was handed to the send queue for the row
        whose tag is aRowTag. Call it right after the post succeeds. A restock
        row (tag 0) owes nothing and is not awaited. *)
      procedure Posted(aKindId: Word; const aGuid: string;
                       aRowTag, aRowId: Int64);

      (* MAIN THREAD. An edit was committed to the log but could not be posted.
        No confirmation of an earlier edit may clear a dirty flag now: every
        awaited edit is forgotten, so every dirty row stays dirty and the next
        link sends it. *)
      procedure EditNotPosted;

      (* ANY THREAD (the writer thread). A packet write finished: aWritten True
        when its bytes went to the socket, False when the write failed. Returns
        True when the caller should arrange for Settle to run -- the outcome
        queue was empty, so no earlier call has already done so. *)
      function Report(const aKind: string; aTag: Int64; aWritten: boolean): boolean;

      (* MAIN THREAD. Takes every reported write outcome, in order. A written
        message starts the clock (aNow) and CHANGES NO FLAG. A failed one is no
        longer awaited, and aLost counts it. A report for a message whose reply
        already arrived does nothing. *)
      procedure Settle(aNow: QWord; out aLost: integer);

      (* MAIN THREAD. The reply from the server. Any reply is progress. The
        oldest awaited message of this kind and guid is no longer awaited;
        False when there is none (an earlier link, or a restock row). What the
        log may now record is held for TakeMarks. *)
      function Confirm(aKindId: Word; const aGuid: string;
                       aOutcome: TNetReplyOutcome; aNow: QWord): boolean;

      (* What the replies since the last call allow the log to record:
          aSent         QSOs the server holds (sent_to_server may become 1);
          aEditsDone    rows whose edits are ALL confirmed (server_dirty may
                        become 0). *)
      procedure TakeMarks(out aSent, aEditsDone: TNetMarks);

      (* IS THE LINK SILENT? True when a written message is awaited and nothing
        has been heard for aLimitMs (unit header, 2b). Then every written,
        awaited message gets a strike and the ledger of this link is forgotten:
        the caller drops the link. aSilent is how many timed it; aGivenUp names
        (kind id and guid) those that reached their last strike just now, and is
        '' otherwise. *)
      function CheckStall(aNow, aLimitMs: QWord; out aSilent: integer;
                          out aGivenUp: string): boolean;

      (* A new link: nothing posted on the last one will be answered. *)
      procedure ForgetInFlight;

      (* Outcomes reported and not yet settled. *)
      function Unsettled: integer;
      (* Messages posted and awaiting a reply. *)
      function Awaiting: integer;
      (* Edit messages among them. *)
      function EditsInFlight: integer;
   end;

implementation

type
   TStrikeCount = class(TObject)
   public
      Count: integer;
   end;

   (* One message awaiting its reply. *)
   TAwaitedReply = class(TObject)
   public
      KindId: Word;
      Guid: string;
      Tag: Int64;
      RowId: Int64;
      Written: boolean;
      WrittenAt: QWord;
   end;

var
   GSeqLast: Cardinal = 0;
   GSeqStarted: boolean = False;

procedure TNetOutbox.Start(aSession: integer);
begin
   Clear;
   FSession := aSession;
end;

procedure TNetOutbox.Clear;
begin
   FItems := nil;
   FCount := 0;
   FNext := 0;
end;

procedure TNetOutbox.Add(aRecordType: Word; aRowId, aTag: Int64; const aGuid: string);
begin
   if FCount = Length(FItems) then
      begin
      SetLength(FItems, (FCount * 2) + 64);
      end;
   FItems[FCount].RecordType := aRecordType;
   FItems[FCount].RowId := aRowId;
   FItems[FCount].Tag := aTag;
   FItems[FCount].Guid := aGuid;
   FItems[FCount].Posted := False;
   Inc(FCount);
end;

function TNetOutbox.Pending: integer;
begin
   Result := FCount - FNext;
end;

function TNetOutbox.Item(aOffset: integer): TNetOutboxItem;
begin
   Result := FItems[FNext + aOffset];
end;

procedure TNetOutbox.Advance(aPosted: boolean);
begin
   if FNext < FCount then
      begin
      FItems[FNext].Posted := aPosted;
      Inc(FNext);
      end;
end;

function TNetOutbox.PostedCount(aRecordType: Word): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to FNext - 1 do
      begin
      if (FItems[i].RecordType = aRecordType) and FItems[i].Posted then
         begin
         Inc(Result);
         end;
      end;
end;

function NetQsoTag(aId1, aId2: Cardinal): Int64;
begin
   Result := (Int64(aId1) shl 32) or Int64(aId2);
end;

procedure NetTagIds(aTag: Int64; out aId1, aId2: Cardinal);
begin
   aId1 := Cardinal((aTag shr 32) and $FFFFFFFF);
   aId2 := Cardinal(aTag and $FFFFFFFF);
end;

function QsoHasNetworkIdentity(const aRec: ContestExchange): boolean;
begin
   Result := (aRec.ceQSOID1 <> 0) or (aRec.ceQSOID2 <> 0);
end;

function ResendNeedsOf(const aRec: ContestExchange): TResendNeeds;
begin
   Result.NeedsQso := False;
   Result.NeedsEdit := False;
   if not QsoHasNetworkIdentity(aRec) then
      begin
      Exit;
      end;
   Result.NeedsQso := not aRec.ceSendToServer;
   Result.NeedsEdit := aRec.ceNeedSendToServerAE;
end;

function NextQsoSequence(aTick: Cardinal): Cardinal;
begin
   Result := aTick;
   (* A signed difference, so a tick that has wrapped past the previous answer
     is still "later" and one that is the same or earlier is not. *)
   if GSeqStarted and (Longint(aTick - GSeqLast) <= 0) then
      begin
      Result := GSeqLast + 1;
      end;
   GSeqLast := Result;
   GSeqStarted := True;
end;

procedure ResetQsoSequence;
begin
   GSeqLast := 0;
   GSeqStarted := False;
end;

{ ---------------------------------------------------------------- TNetDelivery -- }

(* Small list helpers. *)
procedure AddTag(var aList: TNetTags; aTag: Int64);
begin
   SetLength(aList, Length(aList) + 1);
   aList[High(aList)] := aTag;
end;

function TagAt(const aList: TNetTags; aTag: Int64): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to High(aList) do
      begin
      if aList[i] = aTag then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure RemoveTag(var aList: TNetTags; aTag: Int64);
var
   at, i: integer;
begin
   at := TagAt(aList, aTag);
   if at < 0 then
      begin
      Exit;
      end;
   for i := at to High(aList) - 1 do
      begin
      aList[i] := aList[i + 1];
      end;
   SetLength(aList, Length(aList) - 1);
end;

procedure AddMark(var aList: TNetMarks; aTag, aRowId: Int64);
begin
   SetLength(aList, Length(aList) + 1);
   aList[High(aList)].Tag := aTag;
   aList[High(aList)].RowId := aRowId;
end;

(* Every mark of aTag: a newer edit of the row is on its way. *)
procedure RemoveMarks(var aList: TNetMarks; aTag: Int64);
var
   i, n: integer;
begin
   n := 0;
   for i := 0 to High(aList) do
      begin
      if aList[i].Tag <> aTag then
         begin
         aList[n] := aList[i];
         Inc(n);
         end;
      end;
   SetLength(aList, n);
end;

(* The wire message a packet kind of the send queue is. 0 = not a QSO packet. *)
function WireIdOfKind(const aKind: string): Word;
begin
   Result := 0;
   if aKind = NET_KIND_QSOINFO then
      begin
      Result := NET_WIRE_QSO_ID;
      end
   else if aKind = NET_KIND_EDITEDQSO then
      begin
      Result := NET_WIRE_EDIT_ID;
      end
   else if aKind = NET_KIND_OFFLINEQSO then
      begin
      Result := NET_WIRE_OFFLINE_ID;
      end;
end;

constructor TNetDelivery.Create;
begin
   inherited Create;
   FLock := TCriticalSection.Create;
   FAwaited := TObjectList.Create(True);
   FStrikes := TStringList.Create;
   FStrikes.CaseSensitive := True;
   FStrikes.Sorted := True;
   FStrikes.OwnsObjects := True;
end;

destructor TNetDelivery.Destroy;
begin
   FStrikes.Free;
   FAwaited.Free;
   FLock.Free;
   inherited Destroy;
end;

function TNetDelivery.StrikeKey(aKindId: Word; const aGuid: string): AnsiString;
begin
   Result := AnsiString(IntToStr(aKindId) + ' ' + aGuid);
end;

function TNetDelivery.StrikesFor(aKindId: Word; const aGuid: string): integer;
var
   at: integer;
begin
   Result := 0;
   if FStrikes.Count = 0 then
      begin
      Exit;
      end;
   at := FStrikes.IndexOf(StrikeKey(aKindId, aGuid));
   if at >= 0 then
      begin
      Result := TStrikeCount(FStrikes.Objects[at]).Count;
      end;
end;

procedure TNetDelivery.AddStrike(aKindId: Word; const aGuid: string);
var
   at: integer;
   strikes: TStrikeCount;
begin
   at := FStrikes.IndexOf(StrikeKey(aKindId, aGuid));
   if at >= 0 then
      begin
      strikes := TStrikeCount(FStrikes.Objects[at]);
      end
   else
      begin
      strikes := TStrikeCount.Create;
      FStrikes.AddObject(StrikeKey(aKindId, aGuid), strikes);
      end;
   Inc(strikes.Count);
end;

procedure TNetDelivery.ForgetStrikes(aKindId: Word; const aGuid: string);
var
   at: integer;
begin
   if FStrikes.Count = 0 then
      begin
      Exit;
      end;
   at := FStrikes.IndexOf(StrikeKey(aKindId, aGuid));
   if at >= 0 then
      begin
      FStrikes.Delete(at);
      end;
end;

procedure TNetDelivery.DeleteAwaited(aAt: integer);
begin
   FAwaited.Delete(aAt);
   if aAt < FNextUnwritten then
      begin
      Dec(FNextUnwritten);
      end;
end;

function TNetDelivery.HasEditAwaited(aTag: Int64): boolean;
var
   i: integer;
   entry: TAwaitedReply;
begin
   Result := False;
   for i := 0 to FAwaited.Count - 1 do
      begin
      entry := TAwaitedReply(FAwaited[i]);
      if (entry.KindId = NET_WIRE_EDIT_ID) and (entry.Tag = aTag) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TNetDelivery.Posted(aKindId: Word; const aGuid: string;
                              aRowTag, aRowId: Int64);
var
   entry: TAwaitedReply;
begin
   if (aRowTag = 0) or (aGuid = '') then
      begin
      Exit;
      end;
   FLock.Enter;
   try
      entry := TAwaitedReply.Create;
      entry.KindId := aKindId;
      entry.Guid := aGuid;
      entry.Tag := aRowTag;
      entry.RowId := aRowId;
      FAwaited.Add(entry);
      (* A NEWER EDIT OF THIS ROW IS ON ITS WAY: an older one confirmed but not
        yet written down must not clear its flag. *)
      if aKindId = NET_WIRE_EDIT_ID then
         begin
         RemoveMarks(FEditsDone, aRowTag);
         end;
   finally
      FLock.Leave;
   end;
end;

procedure TNetDelivery.EditNotPosted;
var
   i: integer;
begin
   FLock.Enter;
   try
      for i := FAwaited.Count - 1 downto 0 do
         begin
         if TAwaitedReply(FAwaited[i]).KindId = NET_WIRE_EDIT_ID then
            begin
            DeleteAwaited(i);
            end;
         end;
      SetLength(FBadEdits, 0);
      (* Confirmed but not yet written down: the dirty flag now stands for a
        newer edit, so it must stay. *)
      SetLength(FEditsDone, 0);
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.Report(const aKind: string; aTag: Int64;
                             aWritten: boolean): boolean;
begin
   FLock.Enter;
   try
      Result := FCount = 0;
      if FCount = Length(FOutcomes) then
         begin
         SetLength(FOutcomes, (FCount * 2) + 64);
         end;
      FOutcomes[FCount].Kind := aKind;
      FOutcomes[FCount].Tag := aTag;
      FOutcomes[FCount].Written := aWritten;
      Inc(FCount);
   finally
      FLock.Leave;
   end;
end;

procedure TNetDelivery.Settle(aNow: QWord; out aLost: integer);
var
   i, n, at: integer;
   kindId: Word;
   entry: TAwaitedReply;
begin
   aLost := 0;
   FLock.Enter;
   try
      for n := 0 to FCount - 1 do
         begin
         if not FOutcomes[n].Written then
            begin
            Inc(aLost);
            end;
         kindId := WireIdOfKind(FOutcomes[n].Kind);
         if (kindId = 0) or (FOutcomes[n].Tag = 0) then
            begin
            Continue;
            end;

         (* The writer is first in, first out, so the entry is at or just after
           the first one whose write has not been reported. *)
         at := -1;
         for i := FNextUnwritten to FAwaited.Count - 1 do
            begin
            entry := TAwaitedReply(FAwaited[i]);
            if (not entry.Written) and (entry.KindId = kindId) and
               (entry.Tag = FOutcomes[n].Tag) then
               begin
               at := i;
               Break;
               end;
            end;
         if at < 0 then
            begin
            Continue;   (* already confirmed, or forgotten with its link *)
            end;

         if FOutcomes[n].Written then
            begin
            entry := TAwaitedReply(FAwaited[at]);
            entry.Written := True;
            entry.WrittenAt := aNow;
            end
         else
            begin
            if kindId = NET_WIRE_EDIT_ID then
               begin
               AddTag(FBadEdits, FOutcomes[n].Tag);
               DeleteAwaited(at);
               if not HasEditAwaited(FOutcomes[n].Tag) then
                  begin
                  RemoveTag(FBadEdits, FOutcomes[n].Tag);
                  end;
               end
            else
               begin
               DeleteAwaited(at);
               end;
            end;

         while (FNextUnwritten < FAwaited.Count) and
               TAwaitedReply(FAwaited[FNextUnwritten]).Written do
            begin
            Inc(FNextUnwritten);
            end;
         end;
      FCount := 0;
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.Confirm(aKindId: Word; const aGuid: string;
                              aOutcome: TNetReplyOutcome; aNow: QWord): boolean;
var
   i: integer;
   entry: TAwaitedReply;
   tag, rowId: Int64;
begin
   Result := False;
   FLock.Enter;
   try
      FLastReplyAt := aNow;
      ForgetStrikes(aKindId, aGuid);

      for i := 0 to FAwaited.Count - 1 do
         begin
         entry := TAwaitedReply(FAwaited[i]);
         if (entry.KindId <> aKindId) or (entry.Guid <> aGuid) then
            begin
            Continue;
            end;
         Result := True;
         tag := entry.Tag;
         rowId := entry.RowId;
         DeleteAwaited(i);

         if aKindId = NET_WIRE_EDIT_ID then
            begin
            if aOutcome = nroNotStored then
               begin
               AddTag(FBadEdits, tag);
               end;
            if not HasEditAwaited(tag) then
               begin
               if TagAt(FBadEdits, tag) < 0 then
                  begin
                  AddMark(FEditsDone, tag, rowId);
                  end;
               while TagAt(FBadEdits, tag) >= 0 do
                  begin
                  RemoveTag(FBadEdits, tag);
                  end;
               end;
            end
         else if aOutcome <> nroNotStored then
            begin
            AddMark(FSent, tag, rowId);
            end;
         Break;
         end;
   finally
      FLock.Leave;
   end;
end;

procedure TNetDelivery.TakeMarks(out aSent, aEditsDone: TNetMarks);
begin
   FLock.Enter;
   try
      aSent := FSent;
      aEditsDone := FEditsDone;
      FSent := nil;
      FEditsDone := nil;
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.CheckStall(aNow, aLimitMs: QWord; out aSilent: integer;
                                 out aGivenUp: string): boolean;
var
   i: integer;
   entry: TAwaitedReply;
   since: QWord;
   (* The keys struck in THIS drop: two edits of one row share one. *)
   struck: TStringList;

   (* May this one time the link: written, and not struck out? *)
   function Times(aEntry: TAwaitedReply): boolean;
   begin
      Result := aEntry.Written and
                (StrikesFor(aEntry.KindId, aEntry.Guid) < NET_CONFIRM_MAX_STALL_DROPS);
   end;

begin
   Result := False;
   aSilent := 0;
   aGivenUp := '';
   FLock.Enter;
   try
      (* THE OLDEST ONE THAT TIMES THE LINK, and no further: this runs on every
        tick, and a large resend awaits thousands. *)
      entry := nil;
      for i := 0 to FAwaited.Count - 1 do
         begin
         if Times(TAwaitedReply(FAwaited[i])) then
            begin
            entry := TAwaitedReply(FAwaited[i]);
            Break;
            end;
         end;
      if entry = nil then
         begin
         Exit;
         end;

      since := entry.WrittenAt;
      if FLastReplyAt > since then
         begin
         since := FLastReplyAt;
         end;
      if (aNow < since) or (aNow - since < aLimitMs) then
         begin
         Exit;
         end;

      Result := True;
      struck := TStringList.Create;
      try
         struck.CaseSensitive := True;
         struck.Sorted := True;
         for i := 0 to FAwaited.Count - 1 do
            begin
            entry := TAwaitedReply(FAwaited[i]);
            (* Struck out already. *)
            if not Times(entry) then
               begin
               Continue;
               end;
            Inc(aSilent);
            if struck.IndexOf(StrikeKey(entry.KindId, entry.Guid)) >= 0 then
               begin
               Continue;
               end;
            struck.Add(StrikeKey(entry.KindId, entry.Guid));
            AddStrike(entry.KindId, entry.Guid);
            if StrikesFor(entry.KindId, entry.Guid) = NET_CONFIRM_MAX_STALL_DROPS then
               begin
               (* THE FIRST FEW BY NAME: a dead link gives up thousands at once. *)
               if Length(aGivenUp) < 400 then
                  begin
                  if aGivenUp <> '' then
                     begin
                     aGivenUp := aGivenUp + ', ';
                     end;
                  aGivenUp := aGivenUp + string(StrikeKey(entry.KindId, entry.Guid));
                  end;
               end;
            end;
      finally
         struck.Free;
      end;
      ForgetInFlightLocked;
   finally
      FLock.Leave;
   end;
end;

procedure TNetDelivery.ForgetInFlightLocked;
begin
   FAwaited.Clear;
   FNextUnwritten := 0;
   SetLength(FBadEdits, 0);
   FLastReplyAt := 0;
end;

procedure TNetDelivery.ForgetInFlight;
begin
   FLock.Enter;
   try
      (* Replies already taken in (TakeMarks not yet called) are facts and are
        kept. *)
      ForgetInFlightLocked;
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.Unsettled: integer;
begin
   FLock.Enter;
   try
      Result := FCount;
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.Awaiting: integer;
begin
   FLock.Enter;
   try
      Result := FAwaited.Count;
   finally
      FLock.Leave;
   end;
end;

function TNetDelivery.EditsInFlight: integer;
var
   i: integer;
begin
   Result := 0;
   FLock.Enter;
   try
      for i := 0 to FAwaited.Count - 1 do
         begin
         if TAwaitedReply(FAwaited[i]).KindId = NET_WIRE_EDIT_ID then
            begin
            Inc(Result);
            end;
         end;
   finally
      FLock.Leave;
   end;
end;

end.
