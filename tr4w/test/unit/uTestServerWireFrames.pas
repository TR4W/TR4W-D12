unit uTestServerWireFrames;

(* WHAT THE SERVER DECIDES ABOUT ONE WIRE QSO MESSAGE -- protocols 5 and 7, design 13.7
  (issues 300 and 341): uServerWireFrames over a real TServerWireStore on a
  scratch SQLite file, with the real wire column list (uQsoColumns).

  The server program itself (tr4wserverUnit, uServerNet) cannot be linked into
  this binary (it needs Forms), so these tests drive the leaf it calls: the
  decision (stored / duplicate / refused / relayed / acknowledged) and the sync
  stream. The sending (relay re-stamp, the ACK after Release) is that unit's few
  lines and is proven by the netprobe cases against the real server.

  Every test uses a scratch directory under the temp directory, removed when the
  suite ends (NOT in TearDown: this framework calls TearDown after EVERY check). *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework, uNetFraming, uServerWireFrames;

type
   TServerWireFramesTests = class(TTestCase)
   private
      FDir: string;
      function ScratchFile(const aLeaf: string): string;
      procedure CleanUp;
   protected
      procedure Test_ANewRowIsStoredAndRelayedAndADuplicateIsNeither;
      procedure Test_ABadRowIsRefusedAndTheNextOneStillWorks;
      procedure Test_AnEditIsRelayedAndAckedWhetherOrNotTheRowIsHeld;
      procedure Test_AnOfflineRowIsStoredNeverRelayedAndAckedOnlyAfterTheRelease;
      procedure Test_TheContestIsTheFirstOneAnnouncedAndSurvivesARestart;
      procedure Test_TheSyncStreamIsOneSnapshotOfTheRowsInOrder;
      procedure Test_AClearIsBackedUpFirst;
      procedure Test_AllThreeKindsFrameAsWireMessages;
      procedure Test_ARunsRepliesWaitForTheCommit;
      procedure Test_ARowTheDiskRefusesIsRelayedAndAnsweredNotStored;
      procedure Test_TheReplyIsLengthFramedAndSaysWhatItWasGiven;
      procedure CheckSays(const aOutcome: TWireFrameOutcome; aKind: Word;
                          const aGuid: string; aSays: TNetReplyOutcome;
                          aWhen: TWireReplyTiming);
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes,
   VC, uWireQso, uQsoColumns, uNetHello, uServerWireStore;

type
   (* Collects the frames the sync stream writes. *)
   TCollector = class
      Frames: array of TBytes;
      procedure Write(const aFrame: TBytes);
   end;

procedure TCollector.Write(const aFrame: TBytes);
begin
   SetLength(Frames, Length(Frames) + 1);
   Frames[High(Frames)] := Copy(aFrame, 0, Length(aFrame));
end;

function TServerWireFramesTests.ScratchFile(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_wireframes_' +
              IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

procedure TServerWireFramesTests.CleanUp;
var
   sr: TSearchRec;
begin
   if (FDir <> '') and DirectoryExists(FDir) then
      begin
      if FindFirst(IncludeTrailingPathDelimiter(FDir) + '*', faAnyFile, sr) = 0 then
         begin
         repeat
            if (sr.Name <> '.') and (sr.Name <> '..') then
               begin
               DeleteFile(IncludeTrailingPathDelimiter(FDir) + sr.Name);
               end;
         until FindNext(sr) <> 0;
         FindClose(sr);
         end;
      RemoveDir(FDir);
      end;
   FDir := '';
end;

(* ---- helpers --------------------------------------------------------------- *)

function OpenStore(const aFile: string): TServerWireStore;
var
   why: string;
begin
   Result := TServerWireStore.Create(QsoWireColumns, aFile);
   if Result.Initialize(why) <> wsiReady then
      begin
      raise Exception.Create(AnsiString('the scratch store did not open: ' + why));
      end;
end;

procedure SetCol(var aRow: TWireValues; const aName, aValue: string);
begin
   aRow[QsoWireColumns.IndexOfName(aName)] := aValue;
end;

function MakeRow(const aGuid, aCall: string): TWireValues;
begin
   Result := QsoWireColumns.DefaultValues;
   SetCol(Result, 'guid', aGuid);
   SetCol(Result, 'callsign', aCall);
   SetCol(Result, 'band', '20');
   SetCol(Result, 'mode', 'CW');
   SetCol(Result, 'computer_id', 'A');
   SetCol(Result, 'serial_sent', '7');
end;

(* The payload (sender byte + JSON) of a message for this row. *)
function PayloadFor(const aKind: word; const aRow: TWireValues): TBytes;
var
   msg: TBytes;
begin
   msg := BuildWireMessage(aKind, 3, QsoWireColumns, aRow);
   Result := Copy(msg, NET_WIRE_HEADER_SIZE, Length(msg) - NET_WIRE_HEADER_SIZE);
end;

function ColOf(const aRow: TWireValues; const aName: string): string;
begin
   Result := aRow[QsoWireColumns.IndexOfName(aName)];
end;

(* ---- the tests ------------------------------------------------------------- *)

procedure TServerWireFramesTests.Test_ANewRowIsStoredAndRelayedAndADuplicateIsNeither;
var
   store: TServerWireStore;
   o: TWireFrameOutcome;
   row: TWireValues;
begin
   store := OpenStore(ScratchFile('new.tr4wsrv'));
   try
      row := MakeRow('guid-1', 'K1ABC');
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, PayloadFor(NET_WIRE_QSO_ID, row));
      Check(o.Take = wtOk, 'taken');
      Check(o.Stored = wiStored, 'stored');
      Check(o.Relay, 'a stored NEW row is relayed');
      CheckSays(o, NET_WIRE_QSO_ID, 'guid-1', nroStored, wrNow);
      CheckEquals('K1ABC', o.Call, 'the call, for the log');
      CheckEquals(1, store.Count, 'one row');

      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, PayloadFor(NET_WIRE_QSO_ID, row));
      Check(o.Stored = wiDuplicate, 'the same guid again is a duplicate');
      CheckFalse(o.Relay, 'a duplicate is NOT relayed');
      CheckSays(o, NET_WIRE_QSO_ID, 'guid-1', nroAlreadyHeld, wrNow);
      CheckEquals(1, store.Count, 'and not stored twice');

      row := MakeRow('guid-2', 'W1AW');
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, PayloadFor(NET_WIRE_QSO_ID, row));
      Check(o.Relay and (o.Stored = wiStored), 'another guid is a new row');
      CheckEquals(2, store.Count, 'two rows');
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_ABadRowIsRefusedAndTheNextOneStillWorks;
var
   store: TServerWireStore;
   o: TWireFrameOutcome;
   good, bad: TBytes;
   i: integer;
begin
   store := OpenStore(ScratchFile('bad.tr4wsrv'));
   try
      good := PayloadFor(NET_WIRE_QSO_ID, MakeRow('guid-1', 'K1ABC'));
      bad := Copy(good, 0, Length(good));
      (* damage a byte of the callsign's value after the checksum was made *)
      for i := 1 to High(bad) do
         begin
         if bad[i] = Ord('K') then
            begin
            bad[i] := Ord('J');
            Break;
            end;
         end;
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, bad);
      Check(o.Take = wtBadChecksum, 'a bad checksum is refused');
      CheckFalse(o.Relay, 'not relayed');
      (* The row decoded, so it can be named: silence would look like a dead
        link to its sender. *)
      CheckSays(o, NET_WIRE_QSO_ID, 'guid-1', nroNotStored, wrNow);
      Check(o.Level = wlWarn, 'logged as a warning');
      CheckEquals(0, store.Count, 'not stored');

      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_OFFLINE_ID, Copy(bad, 0, Length(bad)));
      Check(o.Take = wtBadChecksum, 'an OFFLINE row with a bad checksum is refused too');
      CheckSays(o, NET_WIRE_OFFLINE_ID, 'guid-1', nroNotStored, wrNow);
      store.Release;

      SetLength(bad, 0);
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, bad);
      Check(o.Take = wtNoSender, 'an empty payload is refused');
      Check(o.ReplyTiming = wrNone, 'there is no guid to answer about');

      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, good);
      Check(o.Relay and (o.Stored = wiStored), 'the next good row is taken: the link was not dropped');
      CheckEquals(1, store.Count, 'one row');
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_AnEditIsRelayedAndAckedWhetherOrNotTheRowIsHeld;
var
   store: TServerWireStore;
   o: TWireFrameOutcome;
   row: TWireValues;
   rows: TWireRows;
begin
   store := OpenStore(ScratchFile('edit.tr4wsrv'));
   try
      row := MakeRow('guid-1', 'K1ABC');
      ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID, PayloadFor(NET_WIRE_QSO_ID, row));

      SetCol(row, 'callsign', 'K1XYZ');
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_EDIT_ID, PayloadFor(NET_WIRE_EDIT_ID, row));
      Check(o.Relay, 'an edit is relayed');
      CheckSays(o, NET_WIRE_EDIT_ID, 'guid-1', nroStored, wrNow);
      Check(store.ReadAll(rows), 'read');
      CheckEquals(1, Length(rows), 'still one row');
      CheckEquals('K1XYZ', ColOf(rows[0], 'callsign'), 'the whole row was rewritten');

      (* an edit for a guid the server never held: relayed and ACKed, not stored *)
      row := MakeRow('guid-never', 'N0PE');
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_EDIT_ID, PayloadFor(NET_WIRE_EDIT_ID, row));
      Check(o.Relay, 'an unheld edit is relayed');
      CheckSays(o, NET_WIRE_EDIT_ID, 'guid-never', nroStored, wrNow);
      CheckEquals(1, store.Count, 'and nothing is stored');

      (* a bad edit is refused and NOT relayed *)
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_EDIT_ID, Copy(PayloadFor(NET_WIRE_EDIT_ID, row), 0, 5));
      Check(o.Take <> wtOk, 'a truncated edit is refused');
      CheckFalse(o.Relay, 'not relayed');
      Check(o.ReplyTiming = wrNone, 'and, being unreadable, not answered');
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_AnOfflineRowIsStoredNeverRelayedAndAckedOnlyAfterTheRelease;
var
   store: TServerWireStore;
   o1, o2, o3: TWireFrameOutcome;
   row: TWireValues;
   rows: TWireRows;
begin
   store := OpenStore(ScratchFile('offline.tr4wsrv'));
   try
      row := MakeRow('guid-1', 'K1ABC');
      o1 := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_OFFLINE_ID, PayloadFor(NET_WIRE_OFFLINE_ID, row));
      Check(o1.Stored = wiStored, 'stored');
      CheckFalse(o1.Relay, 'an OFFLINE row is never relayed');
      CheckSays(o1, NET_WIRE_OFFLINE_ID, 'guid-1', nroStored, wrAfterRelease);

      row := MakeRow('guid-2', 'W1AW');
      o2 := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_OFFLINE_ID, PayloadFor(NET_WIRE_OFFLINE_ID, row));
      CheckSays(o2, NET_WIRE_OFFLINE_ID, 'guid-2', nroStored, wrAfterRelease);

      (* a duplicate of a row already held is acknowledged and not stored again *)
      o3 := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_OFFLINE_ID, PayloadFor(NET_WIRE_OFFLINE_ID, row));
      Check(o3.Stored = wiDuplicate, 'a duplicate');
      CheckFalse(o3.Relay, 'not relayed');
      CheckSays(o3, NET_WIRE_OFFLINE_ID, 'guid-2', nroAlreadyHeld, wrAfterRelease);

      (* BEFORE the release nothing is durable: a reader on its own connection sees nothing *)
      Check(store.ReadAll(rows), 'read');
      CheckEquals(0, Length(rows), 'the held run is not committed yet');
      Check(store.Release, 'the release commits');
      Check(store.ReadAll(rows), 'read again');
      CheckEquals(2, Length(rows), 'both rows are durable after the release');
      Check(store.Release, 'a release with nothing held is a success');
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_TheContestIsTheFirstOneAnnouncedAndSurvivesARestart;
var
   store: TServerWireStore;
   name: string;
   rows: TWireRows;
   contest: string;
begin
   name := ScratchFile('contest.tr4wsrv');
   store := OpenStore(name);
   try
      CheckEquals('', store.Contest, 'a new log holds no contest');
      CheckFalse(store.RememberContest(''), 'an empty id is not recorded');
      Check(store.RememberContest('ARRL-DX-CW'), 'the first station''s contest is recorded');
      CheckFalse(store.RememberContest('CQ-WW-SSB'), 'a later announcement changes nothing');
      CheckEquals('ARRL-DX-CW', store.Contest, 'still the first');
      Check(store.ReadAll(rows, contest), 'read');
      CheckEquals('ARRL-DX-CW', contest, 'ReadAll names it in the same snapshot');
   finally
      store.Free;
   end;

   store := OpenStore(name);
   try
      CheckEquals('ARRL-DX-CW', store.Contest, 'it survives a restart');
      store.ForgetContest;
      CheckEquals('', store.Contest, 'a cleared log forgets it');
      Check(store.RememberContest('CQ-WW-SSB'), 'and the next station''s is taken');
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_TheSyncStreamIsOneSnapshotOfTheRowsInOrder;
var
   store: TServerWireStore;
   sink: TCollector;
   rowsIn: TWireRows;
   got: TWireValues;
   rows, schema, n, i: integer;
   contest, why: string;
begin
   store := OpenStore(ScratchFile('sync.tr4wsrv'));
   sink := TCollector.Create;
   try
      store.RememberContest('NAQP-CW');
      for i := 1 to 5 do
         begin
         ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID,
                          PayloadFor(NET_WIRE_QSO_ID, MakeRow('guid-' + IntToStr(i), 'K' + IntToStr(i) + 'ABC')));
         end;

      Check(SendSyncStream(store, QsoWireColumns, sink.Write, rows), 'the stream is made');
      CheckEquals(5, rows, 'five rows');
      CheckEquals(6, Length(sink.Frames), 'a header and five rows');

      n := Integer(GetCardinalLE(sink.Frames[0], 0));
      CheckEquals(Length(sink.Frames[0]) - 4, n, 'the header frame is length + JSON');
      Check(TakeSyncHeader(Copy(sink.Frames[0], 4, n), contest, rows, schema), 'the header parses');
      CheckEquals('NAQP-CW', contest, 'the contest');
      CheckEquals(5, rows, 'the row count');
      CheckEquals(NET_PROTOCOL_VERSION, schema, 'the schema');

      for i := 1 to 5 do
         begin
         n := Integer(GetCardinalLE(sink.Frames[i], 0));
         CheckEquals(Length(sink.Frames[i]) - 4, n, 'row frame ' + IntToStr(i));
         Check(TakeSyncRow(QsoWireColumns, Copy(sink.Frames[i], 4, n), got, why) = wtOk, 'row parses: ' + why);
         CheckEquals('guid-' + IntToStr(i), ColOf(got, 'guid'), 'arrival order, row ' + IntToStr(i));
         CheckEquals('K' + IntToStr(i) + 'ABC', ColOf(got, 'callsign'), 'callsign ' + IntToStr(i));
         CheckEquals('7', ColOf(got, 'serial_sent'), 'a number survives');
         end;

      (* the rows in the frames are exactly what ReadAll returns *)
      Check(store.ReadAll(rowsIn), 'read');
      CheckEquals(5, Length(rowsIn), 'five in the store');
   finally
      sink.Free;
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_AClearIsBackedUpFirst;
var
   store, restored: TServerWireStore;
   backup, why: string;
begin
   store := OpenStore(ScratchFile('clear.tr4wsrv'));
   try
      ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID,
                       PayloadFor(NET_WIRE_QSO_ID, MakeRow('guid-1', 'K1ABC')));
      ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID,
                       PayloadFor(NET_WIRE_QSO_ID, MakeRow('guid-2', 'W1AW')));
      backup := ScratchFile('clear before.tr4wsrv');
      Check(store.BackupTo(backup, why), 'the backup is taken: ' + why);
      CheckFalse(store.BackupTo(backup, why), 'a backup never overwrites');
      Check(why <> '', 'and says why');
      Check(store.Clear, 'cleared');
      CheckEquals(0, store.Count, 'the log is empty');
   finally
      store.Free;
   end;

   restored := OpenStore(backup);
   try
      CheckEquals(2, restored.Count, 'the backup is a whole, openable server log holding both rows');
   finally
      restored.Free;
   end;
end;

procedure TServerWireFramesTests.Test_AllThreeKindsFrameAsWireMessages;
var
   msg: TBytes;
   row: TWireValues;
   offset: integer;
   id: word;
   res: TNetWalkResult;
begin
   row := MakeRow('guid-1', 'K1ABC');
   msg := BuildWireMessage(NET_WIRE_QSO_ID, 1, QsoWireColumns, row);
   Check(Length(msg) < NET_WIRE_MAX_PAYLOAD, 'a real row is far under the cap');
   offset := 1;
   Check(NextNetMessage(msg, Length(msg), offset, id, res), 'a real row frames');
   CheckEquals(NET_WIRE_QSO_ID, id, 'with its id');
   Check(OutboundWireMessageIsWellFormed(msg), 'and passes the outbound check');
end;

procedure TServerWireFramesTests.CheckSays(const aOutcome: TWireFrameOutcome;
   aKind: Word; const aGuid: string; aSays: TNetReplyOutcome; aWhen: TWireReplyTiming);
begin
   Check(aOutcome.ReplyTiming = aWhen, 'the reply''s timing, for ' + aGuid);
   CheckEquals(integer(aKind), integer(aOutcome.Reply.KindId), 'the message it answers');
   CheckEquals(aGuid, aOutcome.Reply.Guid, 'the guid it names');
   CheckEquals(Ord(aSays), Ord(aOutcome.Reply.Outcome), 'the outcome, for ' + aGuid);
end;

procedure TServerWireFramesTests.Test_ARunsRepliesWaitForTheCommit;
var
   run: TWireReplyRun;
   reply: TWireReply;
   got: TWireReplies;
begin
   BeginTest('a held run''s replies say what the commit did');
   run := TWireReplyRun.Create;
   try
      reply.KindId := NET_WIRE_OFFLINE_ID;
      reply.Guid := 'a';
      reply.Outcome := nroStored;
      run.Defer(reply);
      reply.Guid := 'b';
      reply.Outcome := nroAlreadyHeld;
      run.Defer(reply);
      got := run.Take(True);
      CheckEquals(2, Length(got), 'one reply each');
      Check((got[0].Guid = 'a') and (got[0].Outcome = nroStored), 'in order, as decided');
      Check((got[1].Guid = 'b') and (got[1].Outcome = nroAlreadyHeld), 'the second too');
      CheckEquals(0, run.Count, 'nothing is owed twice');

      run.Defer(reply);
      got := run.Take(False);
      CheckEquals(1, Length(got), 'a failed commit still answers');
      Check(got[0].Outcome = nroNotStored, '"not stored", even for one already held');
   finally
      run.Free;
   end;
end;

(* A FULL DISK (answer 4): a NEW row is still relayed and its sender is told it
  was not stored, so it sends it again. When the disk is back, the resend is
  stored and relayed a second time; stations ignore a guid they hold
  (uTestNetResend and uTestLogReceivedYear show a station doing so). *)
procedure TServerWireFramesTests.Test_ARowTheDiskRefusesIsRelayedAndAnsweredNotStored;
var
   store: TServerWireStore;
   o: TWireFrameOutcome;
   row: TWireValues;
   i: integer;
begin
   BeginTest('a row the disk refuses is relayed and answered "not stored"; its resend is relayed again');
   store := OpenStore(ScratchFile('full.tr4wsrv'));
   try
      store.LimitPages(1);
      i := 0;
      repeat
         Inc(i);
         row := MakeRow('full-' + IntToStr(i), 'K1FULL');
         o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID,
                               PayloadFor(NET_WIRE_QSO_ID, row));
      until (o.Stored = wiFailed) or (i >= 2000);
      Check(o.Stored = wiFailed, 'the disk filled');
      Check(o.Relay, 'still relayed');
      CheckSays(o, NET_WIRE_QSO_ID, 'full-' + IntToStr(i), nroNotStored, wrNow);

      store.LimitPages(0);      (* room again *)
      o := ProcessWireFrame(store, QsoWireColumns, NET_WIRE_QSO_ID,
                            PayloadFor(NET_WIRE_QSO_ID, row));
      Check((o.Stored = wiStored) and o.Relay, 'the resend is stored and relayed again');
      CheckSays(o, NET_WIRE_QSO_ID, 'full-' + IntToStr(i), nroStored, wrNow);
   finally
      store.Free;
   end;
end;

procedure TServerWireFramesTests.Test_TheReplyIsLengthFramedAndSaysWhatItWasGiven;
var
   msg, payload: TBytes;
   kind, id: Word;
   outcome: TNetReplyOutcome;
   guid: string;
   offset, cut: integer;
   res: TNetWalkResult;
begin
   BeginTest('the reply: id 1058, length-framed, kind, outcome and guid');
   msg := BuildWireReply(NET_WIRE_EDIT_ID, nroNotStored, 'guid-9');
   CheckEquals(NET_WIRE_HEADER_SIZE + 3 + 6, Length(msg), 'header, kind, outcome, guid');
   CheckEquals(integer(NET_WIRE_REPLY_ID), integer(GetWordLE(msg, 0)), 'the id');
   CheckEquals(9, integer(GetCardinalLE(msg, 2)), 'the payload length');
   CheckEquals(integer(NET_WIRE_EDIT_ID), integer(GetWordLE(msg, 6)), 'what it answers');
   CheckEquals(3, integer(msg[8]), 'not stored is 3');
   for cut := 2 to Length(msg) - 1 do
      begin
      offset := 1;
      CheckFalse(NextNetMessage(msg, cut, offset, id, res), 'cut at ' + IntToStr(cut));
      Check(res = nwPartial, 'partial, never unknown');
      end;
   offset := 1;
   Check(NextNetMessage(msg, Length(msg), offset, id, res), 'whole, it frames');
   payload := Copy(msg, NET_WIRE_HEADER_SIZE, Length(msg) - NET_WIRE_HEADER_SIZE);
   Check(TakeWireReply(payload, kind, outcome, guid), 'and is taken apart');
   Check((kind = NET_WIRE_EDIT_ID) and (outcome = nroNotStored) and (guid = 'guid-9'),
         'as it was made');
   payload[2] := 0;
   CheckFalse(TakeWireReply(payload, kind, outcome, guid), 'a zero outcome byte is refused');
   CheckFalse(TakeWireReply(Copy(payload, 0, 3), kind, outcome, guid), 'as is one with no guid');
   CheckFalse(NetIsWireId(NET_WIRE_REPLY_ID), 'it is not a row a station sends');
   CheckFalse(OutboundWireMessageIsWellFormed(msg), 'and a station may not send it');
end;

procedure TServerWireFramesTests.RunAllTests;
begin
   try
      Test_ANewRowIsStoredAndRelayedAndADuplicateIsNeither;
      Test_ABadRowIsRefusedAndTheNextOneStillWorks;
      Test_AnEditIsRelayedAndAckedWhetherOrNotTheRowIsHeld;
      Test_AnOfflineRowIsStoredNeverRelayedAndAckedOnlyAfterTheRelease;
      Test_TheContestIsTheFirstOneAnnouncedAndSurvivesARestart;
      Test_TheSyncStreamIsOneSnapshotOfTheRowsInOrder;
      Test_AClearIsBackedUpFirst;
      Test_AllThreeKindsFrameAsWireMessages;
      Test_ARunsRepliesWaitForTheCommit;
      Test_ARowTheDiskRefusesIsRelayedAndAnsweredNotStored;
      Test_TheReplyIsLengthFramedAndSaysWhatItWasGiven;
   finally
      CleanUp;
   end;
end;

end.
