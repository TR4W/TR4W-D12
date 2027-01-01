unit uTestLogStore;

(* THE STORE ITSELF -- uLogStore, driven through its public entry points.

  The first suite to call uLogStore rather than model it. The suites beside
  it (LogRepository, LogImport, LogContestStatements) were written while
  uLogStore could not be linked here; the test program links MainUnit now,
  and uLogStore with it.

  WHAT IS PINNED: A WRITE NEVER ASSUMES THE .TRW ALREADY HOLDS IT.

  Until 2026-10-17 LogStoreAppendQSO had a branch for "the log was just
  migrated from the binary log on this very call". The premise was B2's:
  tAddQSOToLog wrote the .TRW FIRST and then called the store, so a migration
  triggered by the append had already imported the QSO being appended, and
  the branch UPDATED the newest imported row instead of inserting.
  LogStoreUpdateNewestQSO had the twin: it returned without writing, because
  the rewrite was "already in the binary log".

  Since B5 the .TRW is import-only and holds nothing this session logged, so
  both branches were wrong: the append OVERWROTE the last imported QSO and
  acknowledged the new one without storing it, and the rewrite was dropped.
  The program never reached either -- startup opens the log through
  LogStoreApplyContestConfig before any write -- but the store's contract
  cannot depend on its caller having opened it first. These tests make the
  write the first thing that touches the log, which is the case the branches
  were for.

  AND CLEAR LOG'S BACKUP (2026-10-23): its name rule, and that the backup is
  taken from the SQLite log alone -- it holds every row, an empty log
  included, with no .TRW beside it. Since 2026-10-24 (issue #98 step 1) it
  is written to a backup folder, never beside the log, its name never
  stacks, and a folder that cannot be made fails the backup.

  AND THAT WHAT IS DELETED STAYS DELETED ON DISK (2026-10-24): a cleared
  log holds no row once the program lets go of it, read by a connection
  that is not the store's; the clear is committed before the close; and a
  QSO deleted through Edit QSO is still flagged after a reopen and is
  neither counted nor exported.

  AND THAT THE LOG HOLDS NO CREDENTIAL (2026-10-29): the configuration capture
  a new log runs wrote SERVER PASSWORD and HAMSCORE PASSWORD into its config
  table in the clear. Through the real capture, with fake values, asked of the
  table and of the file's bytes. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   Classes, VC, uTR4WTestFramework;

type
   TLogStoreTests = class(TTestCase)
   private
      FDir: string;
      FSavedLogName: string;
      FSavedSilent: boolean;
      FTrw: string;
      FDb: string;
      (* A backup a test made, scrubbed by Restore with its .new/.bak. *)
      FBackup: string;
      (* A fresh copy of a D7 fixture in a scratch directory, with no .db
        beside it, made the log the store will open. *)
      procedure PrepareMigration(const aSet: string);
      procedure Restore;
      procedure ScrubDb;
      (* Every callsign in a binary log, in order, and its last record. *)
      procedure ReadBinaryLog(aCalls: TStringList; out aLast: ContestExchange);
      (* Every callsign the published log holds, in log order. *)
      procedure ReadLogCalls(aCalls: TStringList);
      (* Every callsign the database aDb holds, opened read-only. *)
      procedure ReadCallsFrom(const aDb: string; aCalls: TStringList);
      procedure CheckImportedIntact(aBinary, aLog: TStringList; const aWhat: string);
      (* ONE NUMBER FROM THE FILE aDb, asked through a connection of the
        test's own -- TLogDatabase.OpenReadOnly, never the store's. aSql
        selects one integer. *)
      function ScalarFromFile(const aDb, aSql: string): Int64;
      (* The contest row of the file aDb, read the same way. *)
      procedure ReadContestRow(const aDb: string; out aType, aCall, aGuid: string);
      (* Which SQLite sidecars lie beside aDb now, by name; '' for none. *)
      function SidecarsBeside(const aDb: string): string;
      (* THE BACKUP FOLDER A TEST HANDS LogStoreBackupBeforeClear: 'backup'
        inside this suite's scratch directory, created here -- the program
        passes uAppPaths.BackupDir, which is under the settings and must not
        be written by a test. Restore removes it once it is empty. *)
      function ScratchBackupDir: string;
      (* Its name, without creating it. *)
      function ScratchBackupDirName: string;
      (* The names of the files in aDir, sorted, one per line. *)
      function FilesIn(const aDir: string): string;
   protected
      procedure TestAnAppendThatMigratesTheLogInsertsTheQSO;
      procedure TestAnAppendAfterAnEarlierMigrationInsertsTheQSO;
      procedure TestARewriteThatMigratesTheLogRewritesTheNewestQSO;
      procedure TestTheClearBackupNameRule;
      procedure TestThePeriodicBackupNameRule;
      procedure TestAPeriodicBackupGoesToTheFolderItIsGiven;
      procedure TestABackupBeforeClearHoldsTheLogAndNeedsNoTrw;
      procedure TestAnEmptyLogIsBackedUpBeforeClear;
      procedure TestABackupFolderThatCannotBeMadeFailsTheBackup;
      procedure TestTheGridReadsTheLogAfterABackup;
      procedure TestAClearedLogIsEmptyOnDiskAfterClose;
      procedure TestAClearIsCommittedBeforeTheLogIsClosed;
      procedure TestADeletedQSOStaysDeletedAndIsNotExported;
      procedure TestANewLogCapturesNoCredential;
      (* A LOCKED LOG (2026-10-31) -- see uTestLogLocking for the database
        half. *)
      procedure TestAQSOAfterAnotherConnectionCommitsIsLogged;
      procedure TestALockedLogDegradesWithoutRaising;
      procedure TestALockedLogAtOpenOffersReadOnly;
      procedure TestALockedLogAtOpenHeadlessStandsDown;
      (* ISSUE 580: Edit QSO's own form and save, on an imported log. *)
      procedure TestEditQSOKeepsAnExchangeWhoseSaveWasRefused;
      procedure TestEditQSOSavesAnUntouchedImportUnchanged;
      procedure TestEditQSOAnnouncesTheRescoredContact;
      procedure TestARescoreThatFailsAnnouncesNothing;
      (* A FULL DISK (2026-11-18, NY4I's D: drive): the log goes READ-ONLY
        and stays readable; a DAMAGED log still stands the store down. *)
      procedure TestAFullDiskLeavesTheLogReadable;
      procedure TestADamagedLogStillStandsTheStoreDown;
      (* NY4I: free the space, press Enter -- no restart. *)
      procedure TestAFreedDiskRecoversWithoutARestart;
      procedure TestADeadConnectionIsReplacedByTheNextSave;
      (* LOG SCHEMA 10 (2026-11-19): every append stores its contest's rule,
         judged by THIS log's contest whatever byte the record carried; a
         .TRW migration is marked for the one-shot stamp. *)
      procedure TestAnAppendStoresTheContestsRule;
      (* ISSUE 349 (2026-11-22): a write whose COMMIT fails answers False --
         insert, edit, delete, restore and a peer's edit alike -- and the file
         keeps what it had. *)
      procedure TestAChangeWhoseCommitFailsIsNotReportedSaved;
      (* ISSUE 223 (2026-11-22): Tools > Correct Station Facts. One value on
         every eligible row, or from record n on; only our station's columns
         and the resend flag move (every other column compared with a
         snapshot); a peer's row keeps its provenance; imported,
         never-recorded and per-place rows are skipped; a second run changes
         nothing; a fact outside the whitelist, a bad value, a failed backup
         and a failed COMMIT each change nothing. *)
      procedure TestAStationCorrectionChangesOnlyOurStation;
      procedure TestAStationCorrectionThatCannotCommitChangesNothing;
      procedure TestSeveralValuesAreOneBackupAndOneTransaction;
      procedure TestSeveralValuesWhoseCommitFailsChangeNothing;
      (* ISSUES 347/348, PLAN COMMIT 2 (2026-11-22): one operator entry of
         several legs is ONE transaction through LogStoreAppendLiveQSOs --
         a leg refused, a commit refused, a full disk or a held lock leaves
         NONE of its legs in the log; the retry writes one linked set. *)
      procedure TestALiveEntryIsAllOrNothing;
      procedure TestALiveQSONamesItsOperatorBeforeItIsWritten;
      procedure TestAFullDiskRefusesTheWholeEntryAndTheRetryWritesOneSet;
      procedure TestALockedLogRefusesTheWholeEntry;
      (* ISSUE 385 (2026-11-26): a WAE QTC book marks the QSOs it sent as
         "sent in a QTC" in the SQLite log, with no .TRW beside it, and a
         second book does not offer them again. *)
      procedure TestAQTCMarksItsQSOsWithNoTrw;
      procedure TestAStoppedQTCMarksOnlyWhatWasSent;
      procedure TestALeftoverTrwChangesNothingInTheMark;
      procedure TestAQTCMarkIgnoresZeroAndCollidingIds;
      procedure TestAQTCMarkThatCannotCommitIsReported;
      procedure TestAnOperatorsEditIsOwedToTheServer;
      (* A .TRW that is there but cannot be imported stops the store, says
        why and makes no log; a missing, empty or header-only one is a new
        contest. *)
      procedure TestARefusedTrwMakesNoLog;
      procedure TestAnEmptyOldLogIsANewContest;
      procedure CheckNoLogIsMadeFrom(const aWhat, aReason: string);
      (* A raw connection on FDb holding the write lock, and its release. *)
      function HoldWriteLock: TObject;
      procedure ReleaseWriteLock(var aHolder: TObject);
      (* Something the session state holds is changed, so SaveRestartFile
        has a row to write rather than finding its cache current. *)
      procedure TouchSessionState;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, utils_text, uLogStore, uLogDatabase, uLogRepository,
   uLogBinaryFile, uLogSource,
   uBackupCopier, (* TBackupCopyFailure -- a periodic backup's short reason *)
   uLogSchema,  (* LOG_OFF_CONTEST_BACKFILL_KEY -- the .TRW import's stamp mark *)
   sqldb,      (* TSQLQuery -- ScalarFromFile and ReadContestRow *)
   uLogNote,   (* SetNoteText -- a NOTE record, as MainUnit's note command makes *)
   uSettingsModel,  (* Settings -- the two passwords the capture must not write *)
   uQsoMyFacts,     (* mfsNotCaptured -- what a note's append records as our station *)
   uTestLatestContest, (* SetTestFileReadOnly -- the failed-reopen check *)
   uStationFactRecord, (* TStationFactCorrection -- the station correction's argument *)
   sqlite3conn,     (* sofReadWrite -- the lock holder's connection *)
   LOGWIND,         (* LastCQFrequency -- a session-state value to change *)
   LogStuff,        (* Sheet -- DupeAndMultSheet.SaveRestartFile *)
   LOGWAE,          (* NumberAvailableQTCsForThisCall, QTCsToBeSendArray -- a QTC book *)
   uWireQso, uQsoColumns, (* TWireValues, QsoWireColumns -- a server row *)
   uQTCS,           (* QTCWasSend, MarkQTCBookSent -- the book's mark *)
   PostUnit,   (* ExportToADIF -- the export a deleted QSO must not reach *)
   uEditQSO,         (* LoadQSOIntoEditForm, WriteQSOFromEditForm *)
   MainUnit,         (* tUpdateLog *)
   uBackupCopyService, (* BackupCopyFailedText *)
   uEditQSOForm,     (* EditQSOForm *)
   uEditedExchange,  (* ExchangeFieldsThatDiffer *)
   uTestKeptBroadcasts,   (* TKeptBroadcasts -- what an edit announces *)
   uTestEngineEntry; (* SetUpSession, RestoreSession. LAST. *)

const
   (* 101 records, a DX zone contest -- the repository round-trip's log. *)
   FIXTURE_SET = 'cqww_ssb_2025_ny4i';
   NEW_CALL = 'N0NEW';
   SQL_ALL_ROWS     = 'SELECT COUNT(*) FROM qso';
   SQL_NOTE_ROWS    = 'SELECT COUNT(*) FROM qso WHERE record_kind = ''NOTE''';
   SQL_DELETED_ROWS = 'SELECT COUNT(*) FROM qso WHERE deleted <> 0';

(* THE LOCKED-LOG SEAMS, as plain routines because the store's hooks are
  plain procedure types. *)
var
   GLockedAsks: integer = 0;
   GNotices: integer = 0;

function AnswerRetryThenReadOnly(const aFileName, aDetail: string): TLogLockedChoice;
begin
   Inc(GLockedAsks);
   if GLockedAsks = 1 then
      begin
      Result := llcRetry;
      end
   else
      begin
      Result := llcReadOnly;
      end;
end;

var
   (* The text of the last notice CountNotice took. *)
   GLastNotice: string = '';

procedure CountNotice(const aText: RawByteString);
begin
   Inc(GNotices);
   GLastNotice := string(aText);
end;

var
   (* What the other stations were told, each line ended with a bar. *)
   GPeerLines: string = '';

procedure KeepPeerLine(const aText: string);
begin
   GPeerLines := GPeerLines + aText + '|';
end;

procedure TLogStoreTests.PrepareMigration(const aSet: string);
var
   source, target: TFileStream;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_logstore_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;

   (* THE STORE MUST START CLOSED, or EnsureOpen answers from the log it
     already has and nothing below is about a migration. *)
   LogStoreClose;

   FTrw := IncludeTrailingPathDelimiter(FDir) + aSet + '.trw';
   FDb := LogDatabaseFileName(FTrw);
   ScrubDb;

   source := TFileStream.Create(ExtractFilePath(ParamStr(0)) + 'fixtures' +
                                PathDelim + 'binarylog' + PathDelim + aSet +
                                '.trw', fmOpenRead or fmShareDenyWrite);
   try
      target := TFileStream.Create(FTrw, fmCreate);
      try
         target.CopyFrom(source, 0);
      finally
         target.Free;
      end;
   finally
      source.Free;
   end;

   FSavedLogName := CharBufferText(TR4W_LOG_FILENAME);
   SetCharBuffer(TR4W_LOG_FILENAME, FTrw);

   (* No operator: a failure must be a log line and a False, not a modal
     that hangs the run -- the rule Disable already keeps for headless use. *)
   FSavedSilent := tSilentExport;
   tSilentExport := True;
end;

procedure TLogStoreTests.ScrubDb;
const
   SUFFIXES: array[0..5] of string = ('', '-wal', '-shm', '-journal',
      '.importing', '.importing-wal');
var
   i: integer;
begin
   for i := Low(SUFFIXES) to High(SUFFIXES) do
      begin
      if FileExists(FDb + SUFFIXES[i]) then
         begin
         DeleteFile(FDb + SUFFIXES[i]);
         end;
      end;
end;

procedure TLogStoreTests.Restore;
const
   BACKUP_SUFFIXES: array[0..5] of string = ('', '.new', '.bak', '-wal', '-shm',
      '-journal');
var
   i: integer;
begin
   LogStoreClose;
   SetCharBuffer(TR4W_LOG_FILENAME, FSavedLogName);
   tSilentExport := FSavedSilent;
   ScrubDb;
   if FBackup <> '' then
      begin
      for i := Low(BACKUP_SUFFIXES) to High(BACKUP_SUFFIXES) do
         begin
         if FileExists(FBackup + BACKUP_SUFFIXES[i]) then
            begin
            DeleteFile(FBackup + BACKUP_SUFFIXES[i]);
            end;
         end;
      FBackup := '';
      end;
   (* ExportToADIF's file, beside the .trw. Ask the program for its name:
     Linux tells .adi from .ADI. *)
   if FileExists(LogExportFileName(FTrw, lekADIF)) then
      begin
      DeleteFile(LogExportFileName(FTrw, lekADIF));
      end;
   if FileExists(FTrw) then
      begin
      DeleteFile(FTrw);
      end;
   (* Only succeeds when empty, which is the point: anything left in it is a
     file this suite failed to scrub, and stays to be seen. The backup folder
     first, because it lies inside FDir. *)
   if (FDir <> '') and DirectoryExists(ScratchBackupDirName) then
      begin
      RemoveDir(ScratchBackupDirName);
      end;
   if RemoveDir(FDir) then
      begin
      FDir := '';
      end;
end;

procedure TLogStoreTests.ReadBinaryLog(aCalls: TStringList; out aLast: ContestExchange);
var
   reader: TLogBinaryReader;
   rec: ContestExchange;
begin
   aLast.Clear;
   reader := TLogBinaryReader.Create(FTrw);
   try
      while reader.ReadNext(rec) do
         begin
         aCalls.Add(string(rec.Callsign));
         aLast := rec;
         end;
   finally
      reader.Free;
   end;
end;

procedure TLogStoreTests.ReadLogCalls(aCalls: TStringList);
begin
   ReadCallsFrom(FDb, aCalls);
end;

procedure TLogStoreTests.ReadCallsFrom(const aDb: string; aCalls: TStringList);
var
   db: TLogDatabase;
   repo: TLogRepository;
   rec: ContestExchange;
begin
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aDb);
      repo := TLogRepository.Create(db);
      try
         repo.OpenSequentialRead;
         try
            while repo.ReadNext(rec) do
               begin
               aCalls.Add(string(rec.Callsign));
               end;
         finally
            repo.CloseSequentialRead;
         end;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
end;

procedure TLogStoreTests.CheckImportedIntact(aBinary, aLog: TStringList;
                                             const aWhat: string);
var
   i: integer;
begin
   for i := 0 to aBinary.Count - 1 do
      begin
      if i >= aLog.Count then
         begin
         Break;
         end;
      CheckEquals(aBinary[i], aLog[i],
                  aWhat + ': imported QSO ' + IntToStr(i + 1) + ' is intact');
      end;
end;

(* A CONNECTION OF ITS OWN, so what it reads is what the FILE holds: another
  connection sees only what has been COMMITTED (WAL included), never the
  store's open transaction. Read-only, so it writes nothing to the file --
  but on a WAL-mode log it can leave a -wal behind, which is why every test
  below looks for sidecars BEFORE it reads through here. *)
function TLogStoreTests.ScalarFromFile(const aDb, aSql: string): Int64;
var
   db: TLogDatabase;
   q: TSQLQuery;
begin
   Result := -1;
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aDb);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.Transaction := db.Transaction;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := aSql;
         q.Open;
         if not q.EOF then
            begin
            Result := q.Fields[0].AsLargeInt;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
end;

procedure TLogStoreTests.ReadContestRow(const aDb: string; out aType, aCall, aGuid: string);
var
   db: TLogDatabase;
   q: TSQLQuery;
begin
   aType := '';
   aCall := '';
   aGuid := '';
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aDb);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.Transaction := db.Transaction;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := 'SELECT contest_type, my_call, guid FROM contest WHERE id = 1';
         q.Open;
         if not q.EOF then
            begin
            aType := q.Fields[0].AsString;
            aCall := q.Fields[1].AsString;
            aGuid := q.Fields[2].AsString;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
end;

function TLogStoreTests.SidecarsBeside(const aDb: string): string;
const
   SIDECARS: array[0..2] of string = ('-wal', '-shm', '-journal');
var
   i: integer;
begin
   Result := '';
   for i := Low(SIDECARS) to High(SIDECARS) do
      begin
      if FileExists(aDb + SIDECARS[i]) then
         begin
         Result := Result + ' ' + SIDECARS[i];
         end;
      end;
end;

function TLogStoreTests.ScratchBackupDirName: string;
begin
   Result := IncludeTrailingPathDelimiter(FDir) + 'backup';
end;

function TLogStoreTests.ScratchBackupDir: string;
begin
   Result := ScratchBackupDirName;
   ForceDirectories(Result);
end;

function TLogStoreTests.FilesIn(const aDir: string): string;
var
   found: TSearchRec;
   names: TStringList;
begin
   names := TStringList.Create;
   try
      names.Sorted := True;
      if FindFirst(IncludeTrailingPathDelimiter(aDir) + '*', faAnyFile, found) = 0 then
         begin
         repeat
            if (found.Attr and faDirectory) = 0 then
               begin
               names.Add(found.Name);
               end;
         until FindNext(found) <> 0;
         FindClose(found);
         end;
      Result := names.Text;
   finally
      names.Free;
   end;
end;

(* How many times aNeedle occurs in aText. *)
function CountOccurrences(const aNeedle, aText: string): integer;
var
   p: integer;
   rest: string;
begin
   Result := 0;
   rest := aText;
   p := Pos(aNeedle, rest);
   while p > 0 do
      begin
      Inc(Result);
      rest := Copy(rest, p + Length(aNeedle), MaxInt);
      p := Pos(aNeedle, rest);
      end;
end;

(* Do the raw bytes of aFile contain aText anywhere -- live pages, free
  pages, anything? A byte search, not a query: it asks what is ON THE DISK,
  which no SELECT can. *)
function FileHoldsText(const aFile: string; const aText: AnsiString): boolean;
var
   stream: TBytesStream;
   bytes: TBytes;
   i, j: integer;
   matched: boolean;
begin
   Result := False;
   stream := TBytesStream.Create;
   try
      stream.LoadFromFile(aFile);
      bytes := stream.Bytes;
      for i := 0 to integer(stream.Size) - Length(aText) do
         begin
         matched := True;
         for j := 1 to Length(aText) do
            begin
            if bytes[i + j - 1] <> Ord(aText[j]) then
               begin
               matched := False;
               Break;
               end;
            end;
         if matched then
            begin
            Result := True;
            Exit;
            end;
         end;
   finally
      stream.Free;
   end;
end;

(* THE CASE THE DELETED BRANCH WAS FOR: the append is the first thing to open
  the log, so EnsureOpen migrates the .TRW on this very call. The new QSO is
  not in the .TRW, so it must be INSERTED -- and the newest imported QSO must
  survive. The old branch left 101 rows, the last of them overwritten with
  NEW_CALL. *)
procedure TLogStoreTests.TestAnAppendThatMigratesTheLogInsertsTheQSO;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
begin
   BeginTest('an append that migrates the log inserts the QSO and keeps every imported one');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(binary.Count > 1, 'the fixture holds records');
      CheckFalse(FileExists(FDb), 'there is no log yet -- the append migrates');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      (* Its own exchange id, so it is not grouped with the last QSO as one
        county-line contact. *)
      fresh.id := 'test-logstore-new-qso';

      CheckTrue(LogStoreAppendQSO(fresh), 'the append reports the QSO logged');
      CheckTrue(LogStoreIsUsable, 'and the store is still usable');
      LogStoreClose;

      ReadLogCalls(log);
      CheckEquals(binary.Count + 1, log.Count,
                  'the log holds every imported QSO AND the new one');
      CheckImportedIntact(binary, log, 'after the migrating append');
      if log.Count > 0 then
         begin
         CheckEquals(NEW_CALL, log[log.Count - 1], 'the newest row is the new QSO');
         end;
   finally
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* The program's own order: the log is opened (and migrated) at startup, and
  the append comes later. Not the defect's path, but the same promise. *)
procedure TLogStoreTests.TestAnAppendAfterAnEarlierMigrationInsertsTheQSO;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
begin
   BeginTest('an append after the log was migrated by an earlier open inserts the QSO');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      fresh.id := 'test-logstore-new-qso';
      CheckTrue(LogStoreAppendQSO(fresh), 'the append reports the QSO logged');
      LogStoreClose;

      ReadLogCalls(log);
      CheckEquals(binary.Count + 1, log.Count,
                  'the log holds every imported QSO AND the new one');
      CheckImportedIntact(binary, log, 'after an append to a migrated log');
      if log.Count > 0 then
         begin
         CheckEquals(NEW_CALL, log[log.Count - 1], 'the newest row is the new QSO');
         end;
   finally
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* THE TWIN: rewriting the newest QSO (Alt-Y delete/restore, a QTC mark, the
  network's update) on the call that migrates the log. The rewrite is not in
  the .TRW, so it must be written. The old branch returned and dropped it. *)
procedure TLogStoreTests.TestARewriteThatMigratesTheLogRewritesTheNewestQSO;
var
   binary, log: TStringList;
   last, edited: ContestExchange;
begin
   BeginTest('rewriting the newest QSO on the open that migrates the log writes the rewrite');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckFalse(FileExists(FDb), 'there is no log yet -- the rewrite migrates');

      edited := last;
      edited.Callsign := NEW_CALL;
      LogStoreUpdateNewestQSO(edited);
      CheckTrue(LogStoreIsUsable, 'the store is still usable');
      LogStoreClose;

      ReadLogCalls(log);
      CheckEquals(binary.Count, log.Count, 'a rewrite adds no row');
      if log.Count > 0 then
         begin
         CheckEquals(NEW_CALL, log[log.Count - 1],
                     'and the newest row carries the rewrite');
         end;
      binary.Delete(binary.Count - 1);
      CheckImportedIntact(binary, log, 'after the migrating rewrite');
   finally
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* CLEAR LOG'S BACKUP NAME (2026-10-23; moved to the backup folder
  2026-10-24, issue #98 step 1): IN THE BACKUP FOLDER, the log's file name
  less its final .db and less any earlier " before clear <stamp>Z", then
  " before clear ", the UTC moment as yyyy-mm-dd hhnnss, "Z.db". Pure, so it
  runs on every platform. *)
procedure TLogStoreTests.TestTheClearBackupNameRule;
var
   logs, backups: string;
   moment: TDateTime;
   name: string;
begin
   BeginTest('Clear Log''s backup is "<log> before clear <UTC>Z.db" in the backup folder');

   logs := 'logs' + PathDelim;
   backups := 'settings' + PathDelim + 'backup' + PathDelim;
   moment := EncodeDate(2026, 10, 23) + EncodeTime(23, 1, 44, 0);

   CheckEquals(backups + 'CQ-WW-SSB 2026-10-19 NY4I before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'CQ-WW-SSB 2026-10-19 NY4I.db',
                                           backups, moment),
               'the worked example, exactly');

   CheckEquals(backups + 'K.1 ABC.v2 before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'K.1 ABC.v2.db', backups, moment),
               'only the final .db is removed; the other dots stay');

   CheckEquals(backups + 'LOG before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'LOG.DB', backups, moment),
               'the .db is recognised in any case');

   CheckEquals(backups + 'log.sqlite before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'log.sqlite', backups, moment),
               'a name not ending in .db keeps all of it');

   name := LogStoreClearBackupFileName(logs + 'x.db', backups,
                                       EncodeDate(2027, 1, 2) + EncodeTime(3, 4, 5, 0));
   CheckEquals(backups + 'x before clear 2027-01-02 030405Z.db', name,
               'month, day, hour, minute and second are zero-padded');
   CheckEquals('Z.db', Copy(name, Length(name) - 3, 4), 'the name ends in Z.db');
   CheckEquals(backups, ExtractFilePath(name),
               'and it lies in the backup folder, not the log''s directory');

   CheckEquals(backups + 'x before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'x.db', 'settings' + PathDelim + 'backup',
                                           moment),
               'a backup folder named without its trailing separator gains one');

   CheckEquals(backups + 'x before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName('x.db', backups, moment),
               'a log named with no directory at all');

   (* NAMES NEVER STACK. *)
   CheckEquals(backups + 'POTA K-1234 before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'POTA K-1234 before clear 2026-10-22 101500Z.db',
                                           backups, moment),
               'a log that is itself a pre-clear backup is named for the log it came from');

   CheckEquals(backups + 'POTA before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'POTA before clear 2026-10-21 000000Z'
                                           + ' before clear 2026-10-22 101500Z.db',
                                           backups, moment),
               'a name that stacked before the rule loses every suffix');

   CheckEquals(backups + 'POTA before clear 2026-10-22 before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'POTA before clear 2026-10-22.db',
                                           backups, moment),
               'words that only look like the suffix are part of the log''s name');

   CheckEquals(backups + 'POTA before clear 2026-10-22 10150XZ before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'POTA before clear 2026-10-22 10150XZ.db',
                                           backups, moment),
               'a stamp with a non-digit in it is not a stamp');
end;

(* THE PERIODIC BACKUP'S NAME (issue #98 step 2): IN THE BACKUP FOLDER,
  "<log> periodic.db", one per log -- where 'logback.db' had been one name
  every contest overwrote. The base is the same rule as Clear Log's, so
  NEITHER SUFFIX STACKS ON THE OTHER, in either order. *)
procedure TLogStoreTests.TestThePeriodicBackupNameRule;
var
   logs, backups: string;
   moment: TDateTime;
begin
   BeginTest('the periodic backup is "<log> periodic.db" in the backup folder, and never stacks');

   logs := 'logs' + PathDelim;
   backups := 'settings' + PathDelim + 'backup' + PathDelim;
   moment := EncodeDate(2026, 10, 23) + EncodeTime(23, 1, 44, 0);

   CheckEquals(backups + 'CQ-WW-SSB 2026-10-19 NY4I periodic.db',
               LogStorePeriodicBackupFileName(logs + 'CQ-WW-SSB 2026-10-19 NY4I.db', backups),
               'the worked example, exactly');
   CheckEquals(backups + 'LOG periodic.db',
               LogStorePeriodicBackupFileName(logs + 'LOG.DB', 'settings' + PathDelim + 'backup'),
               'the .db in any case, and a folder without its separator');
   CheckEquals(backups + 'x periodic.db',
               LogStorePeriodicBackupFileName('x.db', backups),
               'a log named with no directory at all');

   (* NEITHER SUFFIX STACKS. *)
   CheckEquals(backups + 'POTA periodic.db',
               LogStorePeriodicBackupFileName(logs + 'POTA periodic.db', backups),
               'a periodic backup opened as a log is named for the log it came from');
   CheckEquals(backups + 'POTA periodic.db',
               LogStorePeriodicBackupFileName(logs + 'POTA periodic periodic.db', backups),
               'a stacked periodic suffix goes entirely');
   CheckEquals(backups + 'POTA periodic.db',
               LogStorePeriodicBackupFileName(logs + 'POTA before clear 2026-10-22 101500Z periodic.db',
                                              backups),
               'a pre-clear suffix under a periodic one goes too');
   CheckEquals(backups + 'POTA periodic.db',
               LogStorePeriodicBackupFileName(logs + 'POTA periodic before clear 2026-10-22 101500Z.db',
                                              backups),
               'and a periodic suffix under a pre-clear one');
   CheckEquals(backups + 'POTA before clear 2026-10-23 230144Z.db',
               LogStoreClearBackupFileName(logs + 'POTA periodic.db', backups, moment),
               'clearing a log opened from a periodic backup names the log it came from');

   (* ONLY THE EXACT SUFFIX. *)
   CheckEquals(backups + 'Periodic periodic.db',
               LogStorePeriodicBackupFileName(logs + 'Periodic.db', backups),
               'a log called Periodic keeps its name: the suffix has a leading space');
   CheckEquals(backups + 'Sprint PERIODIC periodic.db',
               LogStorePeriodicBackupFileName(logs + 'Sprint PERIODIC.db', backups),
               'and is matched in the case it is written');
end;

(* THE PERIODIC BACKUP GOES TO THE FOLDER IT IS GIVEN, AND THE LOG'S
  DIRECTORY GAINS NOTHING -- the Open dialog lists every .db there, which is
  how 'logback.db' came to be listed as a contest. The second backup displaces
  the first to .bak (TLogBackup's publish, kept). *)
procedure TLogStoreTests.TestAPeriodicBackupGoesToTheFolderItIsGiven;
var
   saved: TStringList;
   path, secondPath, missingPath, report, contestFiles: string;
   ok: boolean;
   failure: TBackupCopyFailure;
begin
   BeginTest('the periodic backup is written to the folder it is given, never beside the log');

   PrepareMigration(FIXTURE_SET);
   saved := TStringList.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      contestFiles := FilesIn(FDir);

      ok := LogStoreBackupPeriodic(ScratchBackupDir, path, report, failure);
      CheckTrue(ok, 'the periodic backup succeeds: ' + report);
      CheckTrue(failure = bcfNone, 'with no failure to show (issue 311)');
      FBackup := path;
      CheckEquals(IncludeTrailingPathDelimiter(ScratchBackupDirName) + FIXTURE_SET + ' periodic.db',
                  path, 'it is "<log> periodic.db" in the backup folder');
      CheckEquals(contestFiles, FilesIn(FDir), 'the log''s directory gains no file from it');
      CheckEquals(LogStorePeriodicBackupPath(ScratchBackupDirName), path,
                  'and it is the name the program asks for at open');

      ok := LogStoreBackupPeriodic(ScratchBackupDir, secondPath, report, failure);
      CheckTrue(ok, 'a second periodic backup succeeds: ' + report);

      (* ISSUE 311: THE SYNCHRONOUS PATH'S SHORT REASON, for the status line. *)
      ok := LogStoreBackupPeriodic(IncludeTrailingPathDelimiter(ScratchBackupDirName) +
                                   'no such folder', missingPath, report, failure);
      CheckFalse(ok, 'a backup to a folder that is not there fails');
      CheckTrue(failure = bcfFolderMissing, 'and says, in short, that the folder is not there');
      CheckEquals(path, secondPath, 'to the same name -- one per log');
      CheckTrue(FileExists(path + '.bak'), 'the first is kept as .bak');
      CheckFalse(FileExists(path + '.new'), 'and nothing is left staged');
      CheckEquals(contestFiles, FilesIn(FDir), 'still nothing beside the log');
      LogStoreClose;

      if FileExists(path) then
         begin
         ReadCallsFrom(path, saved);
         end;
      CheckTrue(saved.Count > 1, 'the backup holds the log''s QSOs');
   finally
      saved.Free;
      Restore;
   end;
end;

(* THE BACKUP CLEAR LOG TAKES HOLDS THE LOG, AND IS TAKEN FROM SQLITE ALONE.
  The .TRW the log was migrated from is deleted BEFORE the backup, so a backup
  that read, copied or needed it could not succeed; and none is created. *)
procedure TLogStoreTests.TestABackupBeforeClearHoldsTheLogAndNeedsNoTrw;
var
   log, saved: TStringList;
   path, report, contestFiles: string;
   ok: boolean;
   qso: ContestExchange;
   i: integer;
begin
   BeginTest('the backup before Clear Log holds every row of the SQLite log and needs no .TRW');

   PrepareMigration(FIXTURE_SET);
   log := TStringList.Create;
   saved := TStringList.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      DeleteFile(FTrw);
      CheckFalse(FileExists(FTrw), 'the .TRW is gone before the backup');
      (* A READ through the sequential cursor first, as LoadinLog reads: the
        cursor is a fresh query, so preparing it starts sqldb's transaction
        and closing it ends nothing. When the snapshot ran on the live
        connection, VACUUM INTO refused that open transaction; it runs on a
        connection of its own now, and this keeps the case covered. (A kept,
        already-prepared statement would not do: it runs in autocommit and
        opens no sqldb transaction.) *)
      CheckTrue(LogSourceOpen, 'the log source opens');
      LogSourceRewind;
      CheckTrue(LogSourceNext(qso), 'and reads a QSO');
      LogSourceClose;

      (* THE CONTEST DIRECTORY GAINS NOTHING (issue #98 step 1): the Open
        dialog lists every .db there, so a backup beside the log was listed
        as a contest. Its files are named before the backup and after. *)
      contestFiles := FilesIn(FDir);

      (* Called first: as an argument beside the message, FPC may build the
        message before the call has filled report. *)
      ok := LogStoreBackupBeforeClear(ScratchBackupDir, path, report);
      CheckTrue(ok, 'the backup before clearing succeeds: ' + report);
      FBackup := path;
      CheckEquals(IncludeTrailingPathDelimiter(ScratchBackupDirName), ExtractFilePath(path),
                  'it is written to the backup folder');
      CheckEquals(contestFiles, FilesIn(FDir),
                  'and the log''s directory gains no file from it');
      CheckTrue(FileExists(path), 'the backup exists at the path it names');
      CheckFalse(FileExists(path + '.new'), 'and nothing is left staged');
      CheckFalse(Pos('.trw', LowerCase(path)) > 0, 'its name is not the .TRW''s');
      CheckFalse(FileExists(FTrw), 'no .TRW was created');
      LogStoreClose;

      ReadLogCalls(log);
      (* Only when there is a file: opening a missing one raises, and a
        failure must be a FAIL line, not a crash that ends the run. *)
      if FileExists(path) then
         begin
         ReadCallsFrom(path, saved);
         end;
      CheckTrue(log.Count > 1, 'the log holds the migrated QSOs');
      CheckEquals(log.Count, saved.Count, 'the backup holds every row of the log');
      for i := 0 to log.Count - 1 do
         begin
         if i >= saved.Count then
            begin
            Break;
            end;
         CheckEquals(log[i], saved[i], 'backup row ' + IntToStr(i + 1));
         end;
   finally
      saved.Free;
      log.Free;
      Restore;
   end;
end;

(* AN EMPTY LOG IS STILL BACKED UP -- LogStoreBackup does not refuse it, and
  the file it writes opens and holds no rows. *)
procedure TLogStoreTests.TestAnEmptyLogIsBackedUpBeforeClear;
var
   saved: TStringList;
   path, report: string;
   ok: boolean;
begin
   BeginTest('an empty log is backed up before Clear Log, to a file that opens');

   PrepareMigration(FIXTURE_SET);
   DeleteFile(FTrw);
   saved := TStringList.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'with no .TRW the open makes a new, empty log');
      ok := LogStoreBackupBeforeClear(ScratchBackupDir, path, report);
      CheckTrue(ok, 'the backup of an empty log succeeds: ' + report);
      FBackup := path;
      LogStoreClose;

      CheckTrue(FileExists(path), 'the backup exists');
      if FileExists(path) then
         begin
         ReadCallsFrom(path, saved);
         CheckEquals(0, saved.Count, 'and opens, holding no rows');
         end;
   finally
      saved.Free;
      Restore;
   end;
end;

(* A BACKUP FOLDER THAT CANNOT BE MADE IS A FAILED BACKUP, AND THE LOG IS LEFT
  ALONE (issue #98 step 1).

  Made deterministic on every platform by a FILE occupying the folder's name:
  ForceDirectories cannot turn it into a directory, which is exactly what
  uAppPaths.BackupDir meets when it cannot create the folder. The backup must
  answer False with a report, write nothing anywhere -- in particular NOT fall
  back to beside the log -- and the log must still hold every row, because
  MainUnit.ClearLog clears only after a backup that answered True. *)
procedure TLogStoreTests.TestABackupFolderThatCannotBeMadeFailsTheBackup;
var
   blocker: TFileStream;
   blockerName, path, report, contestFiles: string;
   ok: boolean;
   before: Int64;
begin
   BeginTest('a backup folder that cannot be made fails the backup and leaves the log as it was');

   PrepareMigration(FIXTURE_SET);
   blockerName := IncludeTrailingPathDelimiter(FDir) + 'backup-blocked';
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      before := ScalarFromFile(FDb, SQL_ALL_ROWS);
      CheckTrue(before > 1, 'the log holds its rows');

      blocker := TFileStream.Create(blockerName, fmCreate);
      blocker.Free;
      ForceDirectories(blockerName);
      CheckFalse(DirectoryExists(blockerName),
                 'with a file in the way, the folder cannot be made');

      contestFiles := FilesIn(FDir);
      ok := LogStoreBackupBeforeClear(blockerName, path, report);
      CheckFalse(ok, 'the backup fails');
      CheckTrue(report <> '', 'and says why: ' + report);
      CheckEquals(BackupCopyFailedText(blockerName, bcfFolderMissing), report,
                  'in the short sentence, naming the folder');
      CheckFalse(FileExists(path), 'no backup file exists at the path it named');
      CheckFalse(FileExists(path + '.new'), 'and nothing is staged there');
      CheckEquals(contestFiles, FilesIn(FDir),
                  'and nothing was written beside the log instead');
      CheckTrue(LogStoreIsUsable, 'the store is still usable');
      CheckEquals(before, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'and the log still holds every row');
   finally
      if FileExists(blockerName) then
         begin
         DeleteFile(blockerName);
         end;
      Restore;
   end;
end;

(* THE GRID STILL READS THE LOG AFTER A BACKUP (2026-10-24, CQ WW SSB).

  The periodic backup ran VACUUM INTO on the LIVE connection. SQLite resets
  every schema of the connection that runs a VACUUM, and FPC's connector
  prepares with the legacy sqlite3_prepare, which never re-prepares: so the
  repository's KEPT range query, the one the main log grid reads through,
  failed on every later run with "TLogConnection : not an error". The QSO
  was committed; the grid could no longer show it, until a restart.

  So the read goes through the grid's own path, LogSourceReadRange, BEFORE
  the backup (that prepares and caches the statement) and AFTER it. A QSO is
  appended first, committed by the store, so the snapshot is also shown to
  hold a row that has not been checkpointed out of the -wal. *)
procedure TLogStoreTests.TestTheGridReadsTheLogAfterABackup;
var
   binary, log, saved: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
   dest, report, failure: string;
   ok: boolean;
   n, i: integer;
begin
   BeginTest('the grid''s cached range read still reads the log after a backup');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   saved := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      fresh.id := 'test-logstore-backup-qso';
      CheckTrue(LogStoreAppendQSO(fresh), 'the append reports the QSO logged');

      n := LogSourceReadRange(0, rows);
      CheckEquals(Length(rows), n, 'the range read fills its rows before the backup');

      dest := IncludeTrailingPathDelimiter(FDir) + 'periodic backup.db';
      FBackup := dest;
      (* Called first: as an argument beside the message, FPC may build the
        message before the call has filled report. *)
      ok := LogStoreBackup(dest, report);
      CheckTrue(ok, 'the backup succeeds: ' + report);

      (* THE DEFECT: this raised ESQLDatabaseError on the old code. *)
      failure := '';
      n := 0;
      try
         n := LogSourceReadRange(0, rows);
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      CheckEquals('', failure, 'the range read does not raise after the backup');
      CheckEquals(Length(rows), n, 'and fills its rows');
      if n > 0 then
         begin
         CheckEquals(binary[0], string(rows[0].Callsign),
                     'and the first row is the log''s first QSO');
         end;

      (* And again, from further in: the read is not fixed by one retry. *)
      failure := '';
      n := 0;
      try
         n := LogSourceReadRange(binary.Count - 4, rows);
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      CheckEquals('', failure, 'a second range read after the backup does not raise');
      CheckEquals(5, n, 'and reads the last five rows, the new QSO among them');
      if n = 5 then
         begin
         CheckEquals(NEW_CALL, string(rows[4].Callsign), 'the last row is the new QSO');
         end;

      CheckTrue(LogStoreIsUsable, 'the store is still usable');
      LogStoreClose;

      ReadLogCalls(log);
      if FileExists(dest) then
         begin
         ReadCallsFrom(dest, saved);
         end;
      CheckEquals(binary.Count + 1, log.Count, 'the log holds every QSO');
      CheckEquals(log.Count, saved.Count, 'the backup holds every committed row');
      for i := 0 to log.Count - 1 do
         begin
         if i >= saved.Count then
            begin
            Break;
            end;
         CheckEquals(log[i], saved[i], 'backup row ' + IntToStr(i + 1));
         end;
   finally
      saved.Free;
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* CLEAR LOG EMPTIES THE FILE, AND THE FILE STAYS EMPTY (2026-10-24).

  NY4I ran Clear Log in POTA, quit, restarted and saw four QSOs. The log
  and tr4w.log showed the clear had worked and the file he opened was Clear
  Log's backup. The tests above prove the BACKUP holds the rows; nothing
  proved the CLEARED LOG is empty ON DISK once the program has let go of it.

  The program's order (MainUnit.ClearLog): LogStoreBackupBeforeClear, then
  LogStoreClearAllQSOs. Then the program closes (LogStoreClose), and the
  file is read by a connection that is NOT the store's. The log holds every
  kind of row first -- QSOs, a NOTE, a soft-deleted QSO -- because DELETE
  FROM qso must take them all.

  THE .TRW STAYS BESIDE THE LOG ON PURPOSE. A reopen of an empty log must
  open the database, not re-import the binary log it was migrated from;
  that would bring every QSO back, which is the symptom being ruled out. *)
procedure TLogStoreTests.TestAClearedLogIsEmptyOnDiskAfterClose;
var
   path, report, sidecars: string;
   typeBefore, callBefore, guidBefore, typeAfter, callAfter, guidAfter: string;
   ok, residue: boolean;
   note, qso, newest: ContestExchange;
   before, notes, deleted: Int64;
begin
   BeginTest('Clear Log leaves the log file with no rows of any kind once the program closes it');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      (* A NOTE, as MainUnit's note command logs one. *)
      note := Default(ContestExchange);
      note.ceRecordKind := rkNote;
      SetNoteText(note, 'a note logged before Clear Log');
      CheckTrue(LogStoreAppendQSO(note), 'a note is logged');

      (* A SOFT-DELETED QSO, as Edit QSO leaves one. *)
      CheckTrue(LogSourceReadAtIndex(0, qso), 'the first QSO reads');
      qso.ceQSO_Deleted := True;
      LogStoreUpdateQSOAtIndex(0, qso);
      CheckTrue(LogStoreIsUsable, 'the store is usable after the delete');

      (* A callsign whose bytes are searched for in the file afterwards. *)
      CheckTrue(LogSourceReadFromEnd(2, newest), 'the newest QSO before the note reads');

      before := ScalarFromFile(FDb, SQL_ALL_ROWS);
      notes := ScalarFromFile(FDb, SQL_NOTE_ROWS);
      deleted := ScalarFromFile(FDb, SQL_DELETED_ROWS);
      CheckTrue(before > 2, 'the file holds the log''s rows before the clear');
      CheckEquals(1, notes, 'the file holds the note');
      CheckEquals(1, deleted, 'and the deleted QSO');
      ReadContestRow(FDb, typeBefore, callBefore, guidBefore);
      CheckTrue(typeBefore <> '', 'the contest row names a contest');
      CheckTrue(guidBefore <> '', 'and carries the log''s guid');

      (* MainUnit.ClearLog's two calls, in its order. *)
      ok := LogStoreBackupBeforeClear(ScratchBackupDir, path, report);
      CheckTrue(ok, 'the backup before clearing succeeds: ' + report);
      FBackup := path;
      CheckTrue(LogStoreClearAllQSOs, 'the clear reports success');
      LogStoreClose;

      (* SIDECARS FIRST, before anything opens the file to look: a read-only
        connection to a WAL-mode log leaves its own -wal behind. With none,
        the .db alone is the log -- the WAL was checkpointed into it and
        removed when the store's connection, the last one, closed cleanly. So
        no stray -wal or -journal can carry the deleted rows back in. *)
      sidecars := SidecarsBeside(FDb);
      CheckEquals('', sidecars, 'after the close nothing lies beside the log');

      (* AND THE BYTES. REPORTED, NOT ASSERTED: SQLite's DELETE frees the
        pages without overwriting them unless secure_delete is on, which this
        log does not set and which the shipped library decides by default.
        So the rows are gone from every query while old bytes may survive on
        free pages until reused. Said here so that is known, not discovered. *)
      residue := FileHoldsText(FDb, AnsiString(newest.Callsign));
      if residue then
         begin
         WriteLn('  NOTE: "', string(newest.Callsign), '" is still present in the ',
                 'cleared file''s bytes (no secure_delete; ',
                 ScalarFromFile(FDb, 'SELECT freelist_count FROM pragma_freelist_count()'),
                 ' free pages); no query can read it.');
         end
      else
         begin
         WriteLn('  NOTE: "', string(newest.Callsign), '" is not present anywhere in ',
                 'the cleared file''s bytes.');
         end;

      CheckEquals(0, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'the cleared file holds no row in qso, of any record kind');
      CheckEquals(0, ScalarFromFile(FDb, SQL_NOTE_ROWS), 'no note');
      CheckEquals(0, ScalarFromFile(FDb, SQL_DELETED_ROWS), 'no deleted QSO');

      ReadContestRow(FDb, typeAfter, callAfter, guidAfter);
      CheckEquals(typeBefore, typeAfter, 'the contest row keeps its contest');
      CheckEquals(callBefore, callAfter, 'and its call');
      CheckEquals(guidBefore, guidAfter, 'and its identity');

      if FileExists(path) then
         begin
         CheckEquals(before, ScalarFromFile(path, SQL_ALL_ROWS),
                     'the backup still holds every row the log had');
         CheckEquals(1, ScalarFromFile(path, SQL_NOTE_ROWS), 'the note among them');
         end
      else
         begin
         CheckTrue(False, 'the backup exists at ' + path);
         end;

      (* THE PROGRAM'S OWN VIEW, ON THE NEXT START. *)
      CheckTrue(FileExists(FTrw), 'the .TRW the log came from is still beside it');
      CheckTrue(LogStoreEnsureOpen, 'the cleared log reopens');
      CheckEquals(0, LogSourceRecordCount, 'the log source counts no record');
      if LogStoreRepository <> nil then
         begin
         CheckEquals(0, LogStoreRepository.RecordCount, 'the repository counts no row');
         CheckEquals(0, LogStoreRepository.QSOCount, 'and no QSO');
         end;
      CheckTrue(LogSourceOpen, 'the log source opens');
      LogSourceRewind;
      CheckFalse(LogSourceNext(qso), 'and reads nothing');
      LogSourceClose;
   finally
      Restore;
   end;
end;

(* THE CLEAR IS COMMITTED WHEN LogStoreClearAllQSOs RETURNS -- not at close.

  Read from a connection of the test's own while the store still holds the
  log open. Another connection sees only committed data, so an empty answer
  here means a crash straight after Clear Log could not bring the rows back:
  there is nothing uncommitted left for a rollback to undo. *)
procedure TLogStoreTests.TestAClearIsCommittedBeforeTheLogIsClosed;
var
   path, report: string;
   ok: boolean;
   before: Int64;
begin
   BeginTest('Clear Log is committed before the program closes the log');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      before := ScalarFromFile(FDb, SQL_ALL_ROWS);
      CheckTrue(before > 1, 'another connection sees the log''s rows');

      ok := LogStoreBackupBeforeClear(ScratchBackupDir, path, report);
      CheckTrue(ok, 'the backup before clearing succeeds: ' + report);
      FBackup := path;
      CheckTrue(LogStoreClearAllQSOs, 'the clear reports success');
      CheckTrue(LogStoreIsUsable, 'and the store is still usable');

      CheckEquals(0, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'with the store still open, another connection sees no row');
      if FileExists(path) then
         begin
         CheckEquals(before, ScalarFromFile(path, SQL_ALL_ROWS),
                     'and the backup holds them all');
         end;
   finally
      Restore;
   end;
end;

(* ONE QSO DELETED THROUGH EDIT QSO STAYS DELETED, AND NOTHING COUNTS OR
  EXPORTS IT.

  WHAT "DELETED" MEANS IN THE FILE: A FLAG, NOT A REMOVAL. uEditQSO sets
  ceQSO_Deleted and calls LogStoreUpdateQSOAtIndex, which rewrites the row
  with deleted = 1 (Alt-Y's LogStoreUpdateNewestQSO writes the same column).
  The row and its data stay in qso -- the D7 binary log kept deleted
  records too, and Edit QSO can bring one back. So this pins the flag
  surviving a close and a reopen, and every reader that must leave it out:
  the repository's QSO count, the log reader's "good" filter, and the ADIF
  export, which is exported before the delete as well so the check is shown
  to see the QSO when it is there. *)
procedure TLogStoreTests.TestADeletedQSOStaysDeletedAndIsNotExported;
var
   calls: TStringList;
   good: array of boolean;
   rec: ContestExchange;
   adif: TStringList;
   adiFile, target, tag, sidecars: string;
   total, liveBefore, goodBefore, goodAfter, index, i, j, n: integer;
   rowId: Int64;
begin
   BeginTest('a QSO deleted through Edit QSO stays deleted on disk and is not counted or exported');

   PrepareMigration(FIXTURE_SET);
   calls := TStringList.Create;
   adif := TStringList.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      (* Every record, and whether the export would take it. *)
      SetLength(good, 0);
      CheckTrue(LogSourceOpen, 'the log source opens');
      LogSourceRewind;
      while LogSourceNext(rec) do
         begin
         calls.Add(string(rec.Callsign));
         SetLength(good, Length(good) + 1);
         good[High(good)] := uLogBinaryFile.GoodLookingQSO(rec);
         end;
      LogSourceClose;
      total := calls.Count;
      goodBefore := 0;
      for i := 0 to High(good) do
         begin
         if good[i] then
            begin
            Inc(goodBefore);
            end;
         end;

      (* A QSO the export takes, whose call is in the log once and plain, so
        its ADIF CALL field is unambiguous. From the middle of the log. *)
      index := -1;
      i := total div 2;
      while (index < 0) and (i < total) do
         begin
         target := calls[i];
         n := 0;
         if good[i]                    and
            (Pos('/', target) = 0)     and
            (Length(target) >= 3)      then
            begin
            for j := 0 to total - 1 do
               begin
               if calls[j] = target then
                  begin
                  Inc(n);
                  end;
               end;
            end;
         if n = 1 then
            begin
            index := i;
            end;
         Inc(i);
         end;
      CheckTrue(index >= 0, 'the fixture has a QSO with a call of its own');
      if index < 0 then
         begin
         Exit;
         end;
      target := calls[index];
      tag := '<CALL:' + IntToStr(Length(target)) + '>' + target + ' ';
      adiFile := LogExportFileName(FTrw, lekADIF);

      liveBefore := -1;
      if LogStoreRepository <> nil then
         begin
         liveBefore := LogStoreRepository.QSOCount;
         end;

      PostUnit.ExportToADIF;
      CheckTrue(FileExists(adiFile), 'the export before the delete writes its file');
      if FileExists(adiFile) then
         begin
         adif.LoadFromFile(adiFile);
         CheckEquals(goodBefore, CountOccurrences('<CALL:', adif.Text),
                     'before the delete the export holds every good QSO');
         CheckEquals(1, CountOccurrences(tag, adif.Text),
                     'and the QSO about to be deleted, once');
         DeleteFile(adiFile);
         end;

      (* UEDITQSO'S WRITE: the record as read, its deleted box ticked. *)
      CheckTrue(LogSourceReadAtIndex(index, rec), 'the QSO reads by its index');
      rec.ceQSO_Deleted := True;
      LogStoreUpdateQSOAtIndex(index, rec);
      CheckTrue(LogStoreIsUsable, 'the store is usable after the delete');
      LogStoreClose;

      sidecars := SidecarsBeside(FDb);
      CheckEquals('', sidecars, 'after the close nothing lies beside the log');

      (* THE FILE, through a connection of the test's own. *)
      rowId := ScalarFromFile(FDb, 'SELECT id FROM qso ORDER BY id LIMIT 1 OFFSET ' +
                              IntToStr(index));
      CheckTrue(rowId > 0, 'the deleted QSO''s row is still in the file');
      CheckEquals(total, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'a delete removes no row: it is a flag');
      CheckEquals(1, ScalarFromFile(FDb, 'SELECT deleted FROM qso WHERE id = ' +
                                    IntToStr(rowId)),
                  'the row is marked deleted on disk');
      CheckEquals(1, ScalarFromFile(FDb, SQL_DELETED_ROWS), 'and it is the only one');

      (* THE PROGRAM'S VIEW, AFTER A RESTART. *)
      CheckTrue(LogStoreEnsureOpen, 'the log reopens');
      CheckEquals(total, LogSourceRecordCount, 'the log source still counts every record');
      if LogStoreRepository <> nil then
         begin
         CheckEquals(liveBefore - 1, LogStoreRepository.QSOCount,
                     'the repository''s QSO count leaves the deleted QSO out');
         end;
      CheckTrue(LogSourceReadAtIndex(index, rec), 'the deleted QSO still reads by index');
      CheckTrue(rec.ceQSO_Deleted, 'and reads back deleted');
      CheckEquals(target, string(rec.Callsign), 'with its data intact');
      CheckFalse(uLogBinaryFile.GoodLookingQSO(rec), 'so the export filter refuses it');

      goodAfter := 0;
      CheckTrue(LogSourceOpen, 'the log source opens');
      LogSourceRewind;
      while LogSourceNext(rec) do
         begin
         if uLogBinaryFile.GoodLookingQSO(rec) then
            begin
            Inc(goodAfter);
            CheckFalse(string(rec.Callsign) = target,
                       'the sequential reader''s good QSOs leave the deleted one out');
            end;
         end;
      LogSourceClose;
      CheckEquals(goodBefore - 1, goodAfter, 'one good QSO fewer');

      PostUnit.ExportToADIF;
      CheckTrue(FileExists(adiFile), 'the export after the delete writes its file');
      if FileExists(adiFile) then
         begin
         adif.LoadFromFile(adiFile);
         CheckEquals(goodBefore - 1, CountOccurrences('<CALL:', adif.Text),
                     'the export holds one QSO fewer');
         CheckEquals(0, CountOccurrences(tag, adif.Text),
                     'and not the deleted one');
         end;
   finally
      adif.Free;
      calls.Free;
      Restore;
   end;
end;

(* A NEW LOG'S CAPTURE WRITES NO CREDENTIAL -- 2026-10-29.

  CaptureConfiguration walked every station setting into the config table,
  so both passwords sat in the clear in every log a station made or closed,
  and a contest file is something operators share. The open that makes a new
  log runs that capture (EnsureOpen, "captured ... as the log was created"),
  so this drives the real one: fake passwords in the settings object, a new
  log, a close, and then the FILE -- the table through a connection of the
  test's own, and the raw bytes, which no query can hide anything from. The
  station-row count shows the capture really ran, so a zero below means
  "written by nothing", not "nothing ran". *)
procedure TLogStoreTests.TestANewLogCapturesNoCredential;
const
   FAKE_SERVER   = 'fake-server-not-a-password';
   FAKE_HAMSCORE = 'fake-hamscore-not-a-password';
   SQL_STATION_ROWS = 'SELECT COUNT(*) FROM config WHERE source = ''station''';
   SQL_SECRET_ROWS  = 'SELECT COUNT(*) FROM config WHERE command IN ' +
                      '(''SERVER PASSWORD'', ''HAMSCORE PASSWORD'')';
var
   savedServer, savedHamscore: string;
   heldServer, heldHamscore: boolean;
begin
   BeginTest('a new log''s configuration capture writes no credential into the log');

   PrepareMigration(FIXTURE_SET);
   DeleteFile(FTrw);
   savedServer := string(Settings.Server.Password);
   savedHamscore := string(Settings.Hamscore.Password);
   try
      Settings.Server.Password := FAKE_SERVER;
      Settings.Hamscore.Password := FAKE_HAMSCORE;
      CheckTrue(LogStoreEnsureOpen, 'with no .TRW the open makes a new log, and captures');
      LogStoreClose;

      (* THE BYTES FIRST, before a read-only connection can leave a -wal. *)
      heldServer := FileHoldsText(FDb, AnsiString(FAKE_SERVER));
      heldHamscore := FileHoldsText(FDb, AnsiString(FAKE_HAMSCORE));
      CheckFalse(heldServer, 'the SERVER PASSWORD value is nowhere in the file');
      CheckFalse(heldHamscore, 'the HAMSCORE PASSWORD value is nowhere in the file');

      CheckTrue(ScalarFromFile(FDb, SQL_STATION_ROWS) > 0,
                'the capture ran: the log holds station rows');
      CheckEquals(0, ScalarFromFile(FDb, SQL_SECRET_ROWS),
                  'and no row names either credential');
   finally
      Settings.Server.Password := savedServer;
      Settings.Hamscore.Password := savedHamscore;
      Restore;
   end;
end;

function TLogStoreTests.HoldWriteLock: TObject;
var
   holder: TLogConnection;
begin
   holder := TLogConnection.Create(nil);
   holder.DatabaseName := AnsiString(FDb);
   holder.OpenFlags := [sofReadWrite];
   holder.Open;
   holder.ExecutePragma('BEGIN IMMEDIATE');
   Result := holder;
end;

procedure TLogStoreTests.ReleaseWriteLock(var aHolder: TObject);
begin
   if aHolder <> nil then
      begin
      TLogConnection(aHolder).ExecutePragma('ROLLBACK');
      FreeAndNil(aHolder);
      end;
end;

procedure TLogStoreTests.TouchSessionState;
begin
   LastCQFrequency := LastCQFrequency + 1;
end;

(* THE DEFECT OF 2026-10-31, AT THE STORE. The store reads (a grid range),
  sqldb leaves that read transaction open, another connection commits -- as
  the WRL worker does after every delivery -- and the store then writes. On
  the old code the write failed at once with SQLITE_BUSY_SNAPSHOT: the QSO
  append disabled the store for the session, and the session-state save
  raised out of SaveRestartFile, which at startup took the program down. *)
procedure TLogStoreTests.TestAQSOAfterAnotherConnectionCommitsIsLogged;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
   other: TLogDatabase;
   failure: string;

   (* AS LoadinLog DOES AT STARTUP: the whole log walked through the
     sequential cursor, then the count the grid is given. Both are per-call
     statements, so sqldb begins a transaction for them and leaves it open.
     (The grid's range read is a KEPT statement and runs outside one --
     which is why this pin does not use it.) *)
   procedure ReadTheWayStartupDoes;
   var
      rec: ContestExchange;
   begin
      if LogSourceOpen then
         begin
         while LogSourceNext(rec) do
            begin
            end;
         LogSourceClose;
         end;
      LogSourceRecordCount;
   end;

   procedure AnotherConnectionCommits(const aKey: string);
   begin
      other := TLogDatabase.Create;
      try
         other.BusyTimeoutMs := 20;
         other.Open(FDb);
         other.Connection.ExecuteDirect(UTF8Encode(
            'INSERT OR REPLACE INTO session_state(key, value) VALUES (''' +
            aKey + ''', ''1'')'));
         other.Transaction.Commit;
      finally
         FreeAndNil(other);
      end;
   end;

begin
   BeginTest('a QSO and the session state are saved after another connection commits');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      ReadTheWayStartupDoes;
      CheckTrue(LogStoreRepository.Database.Transaction.Active,
                'the read left its transaction open, as sqldb does');
      AnotherConnectionCommits('test.other.1');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      fresh.id := 'test-logstore-stale-snapshot-qso';
      CheckTrue(LogStoreAppendQSO(fresh),
                'the QSO is logged although its read snapshot was older than a commit');
      CheckTrue(LogStoreIsUsable, 'and the store is still usable');

      ReadTheWayStartupDoes;
      CheckTrue(LogStoreRepository.Database.Transaction.Active,
                'the second read left its transaction open too');
      AnotherConnectionCommits('test.other.2');
      TouchSessionState;
      failure := '';
      try
         Sheet.SaveRestartFile;
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      CheckEquals('', failure, 'the session-state save does not raise');
      CheckEquals(integer(LastCQFrequency),
                  integer(ScalarFromFile(FDb, 'SELECT CAST(value AS INTEGER) FROM ' +
                  'session_state WHERE key = ''lastCQ.frequency''')),
                  'and it was written');

      LogStoreClose;
      ReadLogCalls(log);
      CheckEquals(binary.Count + 1, log.Count, 'the log holds the new QSO');
   finally
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* (a) AND (d): A WRITE LOCK HELD BY ANOTHER CONNECTION. Reads go on; a QSO is
  refused, never acknowledged, and the store stays open; the session-state
  and the close-time configuration saves degrade to a warning; the
  verification check reports the lock. Released, everything works again. *)
procedure TLogStoreTests.TestALockedLogDegradesWithoutRaising;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
   holder: TObject;
   failure, report: string;
   n: integer;
begin
   BeginTest('a held write lock: reads go on, writes degrade, nothing raises, the check reports it');

   LogStoreBusyTimeoutMs := 20;
   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   holder := nil;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      CheckTrue(LogStoreCheckLockState(report), 'unlocked, the check passes: ' + report);

      holder := HoldWriteLock;

      failure := '';
      n := 0;
      try
         n := LogSourceReadRange(0, rows);
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      CheckEquals('', failure, 'a read does not raise');
      CheckEquals(Length(rows), n, 'and reads the rows');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      fresh.id := 'test-logstore-locked-qso';
      CheckFalse(LogStoreAppendQSO(fresh), 'the QSO is refused, not acknowledged');
      CheckTrue(LogStoreIsUsable, 'and the store is NOT disabled');

      (* With an operator: told, but not once per refused write. *)
      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      CheckFalse(LogStoreAppendQSO(fresh), 'a second QSO is refused');
      CheckFalse(LogStoreAppendQSO(fresh), 'and a third');
      CheckEquals(1, GNotices, 'one "not saved" notice for both');
      tSilentExport := True;
      LogStoreFailureNotice := nil;

      TouchSessionState;
      failure := '';
      try
         Sheet.SaveRestartFile;
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      CheckEquals('', failure, 'the session-state save does not raise');

      CheckFalse(LogStoreCheckLockState(report), 'the check reports the lock');
      CheckTrue(Pos('holds the log''s write lock', report) > 0,
                'naming the write lock: ' + report);

      (* The close-time configuration capture runs only interactively. *)
      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      failure := '';
      try
         LogStoreClose;
      except
         on E: Exception do
            begin
            failure := E.ClassName + ': ' + E.Message;
            end;
      end;
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      CheckEquals('', failure, 'the close, and its configuration save, do not raise');

      ReleaseWriteLock(holder);
      CheckTrue(LogStoreEnsureOpen, 'released: the log opens');
      CheckTrue(LogStoreAppendQSO(fresh), 'and the QSO is logged now');
      CheckTrue(LogStoreCheckLockState(report), 'and the check passes: ' + report);
      LogStoreClose;
      ReadLogCalls(log);
      CheckEquals(binary.Count + 1, log.Count, 'exactly one copy of the QSO');
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      ReleaseWriteLock(holder);
      LogStoreBusyTimeoutMs := 0;
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* THE STARTUP DIALOG'S CHOICES, through the store's seam: a locked log is
  asked about, Retry asks again, Read-only opens it -- readable, and every
  write refused with ONE notice. *)
procedure TLogStoreTests.TestALockedLogAtOpenOffersReadOnly;
var
   binary: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
   holder: TObject;
begin
   BeginTest('a log locked at open: asked, Retry asks again, Read-only reads and refuses writes');

   LogStoreBusyTimeoutMs := 20;
   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   holder := nil;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      LogStoreClose;

      holder := HoldWriteLock;
      GLockedAsks := 0;
      GNotices := 0;
      LogStoreLockedQuestion := @AnswerRetryThenReadOnly;
      LogStoreFailureNotice := @CountNotice;
      tSilentExport := False;

      CheckTrue(LogStoreEnsureOpen, 'the locked log opens -- read-only');
      CheckEquals(2, GLockedAsks, 'asked, Retry, asked again');
      CheckTrue(LogStoreIsReadOnly, 'and it is read-only');
      CheckEquals(Length(rows), LogSourceReadRange(0, rows), 'it can be read');

      fresh := last;
      fresh.Callsign := NEW_CALL;
      fresh.id := 'test-logstore-readonly-qso';
      CheckFalse(LogStoreAppendQSO(fresh), 'no QSO can be logged');
      CheckFalse(LogStoreAppendQSO(fresh), 'nor a second');
      CheckEquals(1, GNotices, 'the operator is told once');
      CheckTrue(LogStoreIsUsable, 'the store is open for reading');
      CheckTrue(Pos('read-only (locked)', LogStoreNotSavedText) > 0,
                'and the status line says why: ' + LogStoreNotSavedText);
      (* A LOCKED LOG IS NOT "RECOVERED" by a save attempt: its connection is
        a read-only one, and only a write that FAILED is tried again. *)
      CheckFalse(LogStoreTryRecoverWrites, 'a log opened read-only because it was locked does not recover');
      CheckTrue(LogStoreIsReadOnly, 'it stays read-only');
      CheckEquals('', LogStoreTakeRecoveryNotice, 'and nothing says it is writable');
      CheckEquals(1, GNotices, 'and nobody is told anything new');
   finally
      tSilentExport := True;
      LogStoreLockedQuestion := nil;
      LogStoreFailureNotice := nil;
      ReleaseWriteLock(holder);
      LogStoreBusyTimeoutMs := 0;
      LogStoreForgetFailureForTests;
      binary.Free;
      Restore;
   end;
end;

(* Edit QSO on row aIndex, filled but not shown. *)
procedure OpenEditQSOOn(const aIndex: integer);
begin
   EditQSOForm.FillBandAndModeLists;
   IndexOfItemInLogForEdit := aIndex;
end;

(* A SAVE REFUSED AFTER THE EXCHANGE WAS READ, THEN TRIED AGAIN. The boxes held
  the correction and the contact did not, and the second save did not read the
  exchange again because the box had not changed. *)
procedure TLogStoreTests.TestEditQSOKeepsAnExchangeWhoseSaveWasRefused;
const
   ROW = 3;
var
   stored: ContestExchange;
   holder: TObject;
   zoneBefore: integer;
   corrected: string;
begin
   BeginTest('Edit QSO: an exchange corrected in a refused save is saved by the next one');

   LogStoreBusyTimeoutMs := 20;
   PrepareMigration(FIXTURE_SET);
   SetUpSession(CQWWSSB, [], '');
   holder := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      CheckTrue(LogSourceReadAtIndex(ROW, stored), 'the row is read');
      zoneBefore := stored.Zone;
      corrected := '59 14';
      if zoneBefore = 14 then
         begin
         corrected := '59 15';
         end;
      LogStoreClose;

      holder := HoldWriteLock;
      GLockedAsks := 0;
      LogStoreLockedQuestion := @AnswerRetryThenReadOnly;
      LogStoreFailureNotice := @CountNotice;
      tSilentExport := False;
      CheckTrue(LogStoreEnsureOpen, 'the locked log opens read-only');

      OpenEditQSOOn(ROW);
      CheckTrue(LoadQSOIntoEditForm, 'the contact is shown');
      EditQSOForm.edtReceivedExchange.Text := corrected;
      CheckFalse(WriteQSOFromEditForm, 'a read-only log refuses the save');
      CheckEquals(Copy(corrected, 4, 2), string(EditQSOForm.edtZone.Text), 'the zone box follows the exchange');

      LogStoreClose;
      ReleaseWriteLock(holder);
      LogStoreForgetFailureForTests;
      CheckTrue(LogStoreEnsureOpen, 'the log can be written again');
      CheckTrue(WriteQSOFromEditForm, 'the same Save again');
      CheckTrue(LogSourceReadAtIndex(ROW, stored), 'the row is read back');
      CheckEquals(corrected, string(stored.ExchString), 'the corrected text is stored');
      CheckEquals(Copy(corrected, 4, 2), IntToStr(stored.Zone), 'and the zone it gives');
   finally
      tSilentExport := True;
      LogStoreLockedQuestion := nil;
      LogStoreFailureNotice := nil;
      ReleaseWriteLock(holder);
      LogStoreBusyTimeoutMs := 0;
      LogStoreForgetFailureForTests;
      RestoreSession;
      Restore;
   end;
end;

procedure TLogStoreTests.TestEditQSOSavesAnUntouchedImportUnchanged;
const
   ROW = 3;
var
   before: ContestExchange;
   after: ContestExchange;
begin
   BeginTest('Edit QSO: an imported contact saved untouched is the contact it was');

   PrepareMigration(FIXTURE_SET);
   SetUpSession(CQWWSSB, [], '');
   try
      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      CheckTrue(LogSourceReadAtIndex(ROW, before), 'the row is read');

      OpenEditQSOOn(ROW);
      CheckTrue(LoadQSOIntoEditForm, 'the contact is shown');
      CheckTrue(WriteQSOFromEditForm, 'and saved');

      CheckTrue(LogSourceReadAtIndex(ROW, after), 'the row is read back');
      CheckTrue(ExchangeFieldsThatDiffer(before, after) = [], 'every received value');
      CheckEquals(string(before.ExchString), string(after.ExchString), 'the exchange text');
      CheckEquals(string(before.Callsign), string(after.Callsign), 'the call');
      CheckEquals(string(before.DomMultQTH), string(after.DomMultQTH), 'the multiplier');
      CheckEquals(Ord(before.Band), Ord(after.Band), 'the band');
      CheckEquals(Ord(before.ExtMode), Ord(after.ExtMode), 'the mode');
      CheckEquals(before.Frequency, after.Frequency, 'the frequency');
      CheckEquals(before.NumberSent, after.NumberSent, 'the number sent');
   finally
      RestoreSession;
      Restore;
   end;
end;

(* ISSUE 580: WHAT AN EDIT ANNOUNCES IS THE CONTACT AS RESCORED. Only the
  rescore knows a dupe, so the contact is edited into one and back: 0 points go
  out, then the points it earns. *)
procedure TLogStoreTests.TestEditQSOAnnouncesTheRescoredContact;
var
   first: ContestExchange;
   second: ContestExchange;
   stored: ContestExchange;
   kept: TKeptBroadcasts;
   row: integer;
   found: boolean;
   callBefore: string;
begin
   BeginTest('Edit QSO: the broadcast carries the points the rescore gives');

   PrepareMigration(FIXTURE_SET);
   SetUpSession(CQWWSSB, [], '');
   kept := TKeptBroadcasts.Create;
   try

      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      CheckTrue(LogSourceReadAtIndex(0, first), 'the first row is read');
      (* A later contact on the same band that earns points. *)
      found := False;
      row := 0;
      while (not found) and (row < 100) do
         begin
         Inc(row);
         found := LogSourceReadAtIndex(row, second) and (second.Band = first.Band) and
                  (second.QSOPoints > 0) and (second.Callsign <> first.Callsign);
         end;
      CheckTrue(found, 'the log holds such a contact');
      callBefore := string(second.Callsign);

      OpenEditQSOOn(row);
      CheckTrue(LoadQSOIntoEditForm, 'the contact is shown');
      EditQSOForm.edtCallsign.Text := string(first.Callsign);
      GBroadcasts := 0;
      CheckTrue(WriteQSOFromEditForm, 'saved as a second contact with the first station');
      CheckEquals(1, GBroadcasts, 'one broadcast');
      CheckTrue(LogSourceReadAtIndex(row, stored), 'the row is read back');
      CheckTrue(stored.ceDupe, 'it is a dupe');
      CheckEquals(0, stored.QSOPoints, 'worth nothing');
      CheckTrue(Pos('<points>0</points>', GBroadcast) > 0, 'and the broadcast says so');

      OpenEditQSOOn(row);
      CheckTrue(LoadQSOIntoEditForm, 'shown again');
      EditQSOForm.edtCallsign.Text := callBefore;
      GBroadcasts := 0;
      CheckTrue(WriteQSOFromEditForm, 'saved with its own call');
      CheckEquals(1, GBroadcasts, 'one broadcast');
      CheckTrue(LogSourceReadAtIndex(row, stored), 'the row is read back');
      CheckTrue(stored.QSOPoints > 0, 'it earns points again');
      CheckTrue(Pos(AnsiString('<points>' + IntToStr(stored.QSOPoints) + '</points>'),
                    GBroadcast) > 0, 'and the broadcast carries them');
      CheckTrue(Pos(AnsiString('<call>' + callBefore + '</call>'), GBroadcast) > 0,
                'with the call');
   finally
      kept.Free;
      RestoreSession;
      Restore;
   end;
end;

(* HEADLESS, A LOCKED LOG AT OPEN FAILS THE OPEN AND STANDS THE STORE DOWN --
  once. It is never asked about, and it must not be re-opened (probe, wait and
  all) by every later store call of a batch run. *)
procedure TLogStoreTests.TestALockedLogAtOpenHeadlessStandsDown;
var
   holder: TObject;
   started, elapsed: QWord;
begin
   BeginTest('headless, a log locked at open fails once and is not re-probed by later calls');

   LogStoreBusyTimeoutMs := 300;
   PrepareMigration(FIXTURE_SET);
   holder := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      LogStoreClose;

      holder := HoldWriteLock;
      GLockedAsks := 0;
      LogStoreLockedQuestion := @AnswerRetryThenReadOnly;
      CheckFalse(LogStoreEnsureOpen, 'the locked open fails');
      CheckEquals(0, GLockedAsks, 'and nobody was asked');

      started := GetTickCount64;
      CheckFalse(LogStoreEnsureOpen, 'a later call fails too');
      elapsed := GetTickCount64 - started;
      CheckTrue(elapsed < 150, 'at once, with no second probe (' +
                IntToStr(elapsed) + ' ms)');
   finally
      LogStoreLockedQuestion := nil;
      ReleaseWriteLock(holder);
      LogStoreBusyTimeoutMs := 0;
      (* The failed open disabled the store; every later suite needs it back. *)
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

(* A FULL DISK LEAVES THE LOG READABLE (NY4I, 2026-11-18). He filled the D:
  drive under a running TR4W: the QSO was refused with the "not being saved"
  modal -- right -- and then the store was disabled and its database freed,
  so the grid went on showing QSOs that a double click could not open.

  Now: the failed write is rolled back and the log stays open READ-ONLY. One
  notice, saying why and where; reads work, as a double click does them; a
  later QSO is refused with no second modal, and the status-line text says
  why; and the file holds every acknowledged QSO and nothing of the refused
  one. The disk is "filled" by PRAGMA max_page_count on the store's own
  connection -- SQLITE_FULL exactly as a full disk gives it, on no real disk. *)
procedure TLogStoreTests.TestAFullDiskLeavesTheLogReadable;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
   i, logged: integer;
   refused: boolean;
   baseline, count: Int64;
begin
   BeginTest('a full disk: the log goes read-only -- one notice, reads work, later writes refused quietly');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      CheckTrue(LogSourceOpen, 'the log opens for a read');
      baseline := LogSourceRecordCount;
      LogSourceClose;

      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      GLastNotice := '';

      LogStoreFillTheDiskForTests;
      fresh := last;
      fresh.Callsign := NEW_CALL;
      logged := 0;
      refused := False;
      (* Room left in the log's last pages takes the first few. Bounded, so a
        disk that never fills fails the test rather than looping. *)
      for i := 1 to 2000 do
         begin
         fresh.id := ShortString('test-diskfull-' + IntToStr(i));
         if not LogStoreAppendQSO(fresh) then
            begin
            refused := True;
            Break;
            end;
         Inc(logged);
         end;

      CheckTrue(refused, 'a QSO that needs a new page is refused, not acknowledged');
      CheckTrue(LogStoreIsReadOnly, 'the log is now READ-ONLY');
      CheckTrue(LogStoreIsUsable, 'and still open: NOT disabled');
      CheckEquals(1, GNotices, 'the operator is told, once');
      CheckTrue(Pos('not being saved (disk full)', GLastNotice) > 0,
                'that it is not being saved, and why: ' + GLastNotice);
      CheckTrue(Pos(ExtractFileName(FDb), GLastNotice) > 0,
                'and where the log is: ' + GLastNotice);

      CheckEquals(Length(rows), LogSourceReadRange(0, rows), 'the log can still be read');
      (* What a double click on the grid does before it opens Edit QSO. *)
      CheckTrue(LogSourceOpen, 'and opened for a read');
      count := LogSourceRecordCount;
      LogSourceClose;
      CheckEquals(integer(baseline) + logged, integer(count),
                  'holding every QSO that was acknowledged, and not the refused one');

      fresh.id := 'test-diskfull-later';
      CheckFalse(LogStoreAppendQSO(fresh), 'a later QSO is refused');
      CheckEquals(1, GNotices, 'with no second modal');
      CheckTrue(Pos('read-only (disk full)', LogStoreNotSavedText) > 0,
                'the status line says why: ' + LogStoreNotSavedText);
      (* AND HOW MUCH TO FREE, AND WHERE -- a small free does not work. *)
      CheckTrue(Pos(IntToStr(LOG_DISK_FULL_FREE_MB) + ' MB on ' + ExtractFileDrive(FDb),
                    LogStoreNotSavedText) > 0,
                'the status line names the amount and the drive: ' + LogStoreNotSavedText);
      CheckTrue(Pos(IntToStr(LOG_DISK_FULL_FREE_MB) + ' MB on ' + ExtractFileDrive(FDb),
                    GLastNotice) > 0,
                'and so does the modal: ' + GLastNotice);

      (* What a crash would leave: the store let go of without a commit. *)
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      ReadLogCalls(log);
      CheckEquals(binary.Count + logged, log.Count,
                  'on disk: every acknowledged QSO, and nothing of the refused one');
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* A DAMAGED LOG STILL STANDS THE STORE DOWN. Reading a damaged log is not
  safe, so the read-only branch is for a disk that would not take a write and
  for nothing else: a log whose pages are garbage is refused at open, the
  store is disabled -- not read-only -- and the operator gets the "NOT BEING
  SAVED" notice, as before. *)
procedure TLogStoreTests.TestADamagedLogStillStandsTheStoreDown;
var
   f: TFileStream;
   header: array[0..99] of Byte;
   garbage: array[0..63] of Byte;
   garbageIndex: integer;
   pageSize, at: Int64;
begin
   BeginTest('a damaged log is not opened read-only: the store stands down, with its notice');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      CheckEquals('', SidecarsBeside(FDb), 'closed cleanly: nothing beside the log');

      (* The first 64 bytes of every page but the first overwritten: the file
        header stays, so it is still a database, and what is inside is not. *)
      for garbageIndex := Low(garbage) to High(garbage) do
         begin
         garbage[garbageIndex] := $FF;
         end;
      f := TFileStream.Create(FDb, fmOpenReadWrite or fmShareExclusive);
      try
         f.ReadBuffer(header, SizeOf(header));
         pageSize := (Int64(header[16]) shl 8) or Int64(header[17]);
         if pageSize = 1 then
            begin
            pageSize := 65536;
            end;
         at := pageSize;
         while at < f.Size do
            begin
            f.Position := at;
            f.WriteBuffer(garbage, SizeOf(garbage));
            at := at + pageSize;
            end;
      finally
         f.Free;
      end;

      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      GLastNotice := '';
      CheckEquals('', LogStoreFailureReason, 'no failure to name before the open');
      CheckFalse(LogStoreEnsureOpen, 'the damaged log is not opened');
      (* Startup stops on this reason (issue 313). *)
      CheckTrue(Pos(': ', LogStoreFailureReason) > 1,
                'the kind of failure and its message: ' + LogStoreFailureReason);
      CheckFalse(LogStoreIsUsable, 'the store stands down');
      CheckFalse(LogStoreIsReadOnly, 'NOT read-only: a damaged log is not read on');
      CheckEquals(1, GNotices, 'the operator is told, once');
      CheckTrue(Pos('NOT BEING SAVED', GLastNotice) > 0,
                'with the store''s own notice: ' + GLastNotice);
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      (* The failed open disabled the store; every later suite needs it back. *)
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

(* NY4I, 2026-11-18: "I would go clear up disk space, then hit enter." A log
  made read-only by a full disk is tried again by the next save
  (LogStoreTryRecoverWrites, one probe write): while the disk is still full
  it stays read-only with NO second modal; once space is freed it is writable
  again, says so once, and the QSO logs -- no restart. A second fill after
  the recovery is again a refusal without a second modal. The disk is filled
  and freed by PRAGMA max_page_count on the store's own connection. *)
procedure TLogStoreTests.TestAFreedDiskRecoversWithoutARestart;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
   logged: integer;

   (* Append until the full disk refuses one; the count that went in. *)
   function AppendUntilRefused(const aPrefix: string): integer;
   var
      i: integer;
   begin
      Result := 0;
      for i := 1 to 2000 do
         begin
         fresh.id := ShortString(aPrefix + IntToStr(i));
         if not LogStoreAppendQSO(fresh) then
            begin
            Exit;
            end;
         Inc(Result);
         end;
      Result := -1;   (* never refused: the caller's check fails *)
   end;

var
   n: integer;
   serverRows: array of TWireValues;
   serverKeys: TQsoSessionKeys;
begin
   BeginTest('a full disk freed: the next save tries again and logs -- no restart, no second modal');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      GLastNotice := '';
      fresh := last;
      fresh.Callsign := NEW_CALL;

      GPeerLines := '';
      LogStoreTellPeers := KeepPeerLine;
      LogStoreFillTheDiskForTests;
      logged := AppendUntilRefused('freed-a-');
      CheckEquals('My log is NOT being saved (disk full)|', GPeerLines, 'the other stations are told once, and why');
      CheckTrue(logged >= 0, 'the disk fills and a QSO is refused');
      CheckTrue(LogStoreIsReadOnly, 'the log is read-only');
      CheckEquals(1, GNotices, 'one modal');
      CheckTrue(Pos('press Enter again', GLastNotice) > 0,
                'telling him to free space and press Enter again: ' + GLastNotice);

      (* STILL FULL: the next save's probe is refused, quietly. *)
      CheckFalse(LogStoreTryRecoverWrites, 'while the disk is full, a save is still refused');
      CheckTrue(LogStoreIsReadOnly, 'the log stays read-only');
      CheckTrue(LogStoreIsUsable, 'and open');
      CheckEquals(1, GNotices, 'with NO second modal');
      CheckEquals('', LogStoreTakeRecoveryNotice, 'and nothing says it is writable');
      CheckEquals(Length(rows), LogSourceReadRange(0, rows), 'the log reads while full');

      (* SPACE FREED: the next save finds the log writable, and the QSO logs. *)
      LogStoreFreeTheDiskForTests;
      CheckTrue(LogStoreTryRecoverWrites, 'space freed: the next save finds the log writable');
      CheckFalse(LogStoreIsReadOnly, 'it is no longer read-only');
      CheckEquals('My log is NOT being saved (disk full)|My log is being saved again|', GPeerLines,
                  'and told when it is over, with nothing in between');
      GPeerLines := '';
      CheckTrue(Pos('writable again', LogStoreTakeRecoveryNotice) > 0, 'the status line says so');
      CheckEquals('', LogStoreTakeRecoveryNotice, 'once');
      fresh.id := 'test-freed-after';
      CheckTrue(LogStoreAppendQSO(fresh), 'and the QSO is logged -- no restart');
      Inc(logged);
      CheckEquals(1, GNotices, 'the recovery itself shows no modal');
      CheckEquals(Length(rows), LogSourceReadRange(0, rows), 'the log reads after it');

      (* FULL AGAIN: refused again, and still no second modal. *)
      LogStoreFillTheDiskForTests;
      n := AppendUntilRefused('freed-b-');
      CheckTrue(n >= 0, 'the disk fills again and a QSO is refused');
      logged := logged + n;
      CheckTrue(LogStoreIsReadOnly, 'read-only again');
      CheckEquals(1, GNotices, 'and STILL one modal for this log');
      CheckEquals('My log is NOT being saved (disk full)|', GPeerLines,
                  'but the other stations are told of the second failure too (issue 340)');
      CheckTrue(Pos('read-only (disk full)', LogStoreNotSavedText) > 0,
                'the status line says why: ' + LogStoreNotSavedText);

      (* THE CATCH-UP FROM THE SERVER TRIES THE DISK AGAIN TOO (issue 542). One
        row with no identity: nothing is stored, and the call succeeds only
        when the log can be written. *)
      SetLength(serverRows, 1);
      SetLength(serverRows[0], QsoWireColumns.Count);
      SetLength(serverKeys, 1);
      CheckFalse(LogStoreSaveWireRows(serverRows, serverKeys, n),
                 'still full: the server''s QSOs are refused');
      LogStoreFreeTheDiskForTests;
      CheckTrue(LogStoreSaveWireRows(serverRows, serverKeys, n),
                'space freed: the server''s QSOs are taken, with no contact logged first');
      CheckFalse(LogStoreIsReadOnly, 'and the log is writable again');
      CheckEquals('My log is NOT being saved (disk full)|My log is being saved again|', GPeerLines,
                  'and of the second recovery');
      LogStoreTellPeers := nil;

      (* What a crash would leave: the store let go of without a commit. *)
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      ReadLogCalls(log);
      CheckEquals(binary.Count + logged, log.Count,
                  'on disk: every acknowledged QSO, and nothing of a refused one');
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* ISSUE 311, NY4I 2026-12-22: a USB key pulled under an open log, then put
  back. The QSO was refused and kept typed, but the next Enter could never
  succeed: the probe went through the SAME connection, whose handles Windows
  had invalidated with the volume. The next save now opens a new connection
  to the file and swaps it in when that one can write.

  LogStoreKillTheConnectionForTests plays it: the store's connection can
  never write again (PRAGMA query_only), a new one can, and the log is made
  read-only by the failure the pulled key gave. The folder is there
  throughout, so the log is read-only by a write error -- never
  "unavailable". *)
procedure TLogStoreTests.TestADeadConnectionIsReplacedByTheNextSave;
var
   binary, log: TStringList;
   last, fresh: ContestExchange;
   rows: array[0..9] of ContestExchange;
begin
   BeginTest('a dead connection: the next save opens a new one and the QSO logs');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   log := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      GLastNotice := '';
      fresh := last;
      fresh.Callsign := NEW_CALL;

      LogStoreKillTheConnectionForTests;
      CheckTrue(LogStoreIsReadOnly, 'the log is read-only, not stood down: ' + LogStoreFailureReason);
      fresh.id := 'test-dead-refused';
      CheckFalse(LogStoreAppendQSO(fresh), 'a QSO is refused while it is read-only');
      CheckFalse(LogStoreIsUnavailable, 'its folder is there: a write error, not unavailable');
      CheckEquals(1, GNotices, 'one modal');
      CheckTrue(Pos('read-only (write error)', LogStoreNotSavedText) > 0,
                'the status line says why: ' + LogStoreNotSavedText);
      (* NO READ IS ASKED OF THE DEAD CONNECTION: a really dead one cannot
        read either, and the read path raises through query_only. What
        matters is the read through the new one, below. *)

      (* A REOPEN THAT FAILS CHANGES NOTHING (Codex review, issue 311): the
        new connection cannot write -- the file is marked read-only, which a
        new open sees and the old connection's handle does not -- so the old
        connection is kept, the log stays read-only, and no QSO is taken. *)
      if not SetTestFileReadOnly(FDb, True) then
         begin
         CheckTrue(False, 'the log could not be made read-only, so the failed reopen proved nothing');
         Exit;
         end;
      try
         CheckFalse(LogStoreTryRecoverWrites, 'a new connection that cannot write is not swapped in');
         CheckTrue(LogStoreIsReadOnly, 'the log stays read-only');
         CheckTrue(LogStoreIsUsable, 'and open on its old connection');
         CheckFalse(LogStoreIsUnavailable, 'still a write error: the folder is there');
         CheckEquals('', LogStoreTakeRecoveryNotice, 'nothing says it is writable');
         CheckEquals(1, GNotices, 'and no second modal');
         fresh.id := 'test-dead-still-refused';
         CheckFalse(LogStoreAppendQSO(fresh), 'a QSO is still refused');
      finally
         SetTestFileReadOnly(FDb, False);
      end;

      (* THE NEXT SAVE: a new connection is opened, can write, and is swapped
        in. *)
      CheckTrue(LogStoreTryRecoverWrites, 'the next save reconnects and finds the log writable');
      CheckFalse(LogStoreIsReadOnly, 'it is no longer read-only');
      CheckTrue(Pos('writable again', LogStoreTakeRecoveryNotice) > 0, 'the status line says so');
      CheckEquals(1, GNotices, 'the recovery shows no modal');
      fresh.id := 'test-dead-after';
      CheckTrue(LogStoreAppendQSO(fresh), 'and the QSO is logged -- no restart');
      CheckEquals(Length(rows), LogSourceReadRange(0, rows), 'the log reads through the new connection');

      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      ReadLogCalls(log);
      CheckEquals(binary.Count + 1, log.Count,
                  'on disk: the QSO logged after the reconnect, and nothing of the refused one');
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      log.Free;
      binary.Free;
      Restore;
   end;
end;

(* LOG SCHEMA 10: AN APPEND IS WHERE A QSO IS LOGGED, so the store stamps the
  contest's rule on every row it appends -- judged by THIS log's contest, not
  by the byte the record arrived with (a peer's packet, or one from an older
  station, carries the sender's). A CW QSO appended to the CQ WW SSB log is
  stored off-contest; a phone QSO that arrives claiming to be off-contest is
  stored as credited. And the .TRW migration that made the log left the mark
  that asks for the one-shot stamp of the imported rows, which nothing here
  has applied yet. *)
procedure TLogStoreTests.TestAnAppendStoresTheContestsRule;
var
   binary: TStringList;
   last, offMode, inMode: ContestExchange;
begin
   BeginTest('an append stores its contest''s rule, judged by this log''s contest');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   try
      ReadBinaryLog(binary, last);

      offMode := last;
      offMode.ceRecordKind := rkQSO;
      offMode.Callsign := 'N0CW';
      offMode.id := 'test-logstore-off-mode';
      offMode.Band := Band20;
      offMode.Mode := CW;
      offMode.ExtMode := eCW;
      offMode.ceXQSO := False;
      offMode.ceOffContest := False;
      CheckTrue(LogStoreAppendQSO(offMode), 'the CW QSO is logged');

      inMode := last;
      inMode.ceRecordKind := rkQSO;
      inMode.Callsign := 'N0SSB';
      inMode.id := 'test-logstore-in-mode';
      inMode.Band := Band20;
      inMode.Mode := Phone;
      inMode.ExtMode := eUSB;
      inMode.ceXQSO := False;
      (* WHAT A SENDER'S BYTE MIGHT SAY: never trusted. *)
      inMode.ceOffContest := True;
      CheckTrue(LogStoreAppendQSO(inMode), 'the phone QSO is logged');
      LogStoreClose;

      CheckEquals(1, ScalarFromFile(FDb,
                     'SELECT is_off_contest FROM qso WHERE callsign = ''N0CW'''),
                  'a CW QSO in CQ WW SSB is stored off-contest');
      CheckEquals(0, ScalarFromFile(FDb,
                     'SELECT is_off_contest FROM qso WHERE callsign = ''N0SSB'''),
                  'a phone QSO is stored credited, whatever its record claimed');
      CheckEquals(0, ScalarFromFile(FDb,
                     'SELECT is_xqso FROM qso WHERE callsign = ''N0CW'''),
                  'and the rule wrote no operator flag');
      CheckEquals(1, ScalarFromFile(FDb,
                     'SELECT count(key) FROM session_state WHERE key = ''' +
                     LOG_OFF_CONTEST_BACKFILL_KEY + ''''),
                  'the .TRW migration marked the log for the one-shot stamp');
   finally
      binary.Free;
      Restore;
   end;
end;

(* ISSUE 349: THE STORE ANSWERS "SAVED" ONLY FOR A COMMITTED CHANGE, AND THE
  SAME FIRST-WRITE FAILURE IS RUN AGAINST EVERY KIND OF CHANGE.

  Edit QSO and Alt-Y used procedures that answered nothing, so a rewrite that
  failed was announced as made; a peer's edit assigned its answer before the
  COMMIT, so a commit that raised still answered True. Here the failure is
  the COMMIT ITSELF -- the R2 trap (uTestOperatorCQMemory): triggers on qso
  insert a row breaking a DEFERRED foreign key, which SQLite checks only at
  commit. So each write is made inside its transaction and the commit
  refuses it. The triggers are added after the migration (the schema-11
  rebuild refuses a qso with a trigger) and before the store reopens, so its
  statements are prepared with them.

  For each of insert (an append), edit and delete (Edit QSO's rewrite by
  position), restore (Alt-Y's rewrite of the newest row) and a peer's edit
  (by network key): False, and the file through a connection of the test's
  own still holds what it held. The commit failure stands the store down, as
  every such failure does; the reset in between is the test's. Before the
  trap, the same calls on a sound log answer True, and a position that names
  no row answers False with the store still usable. *)
procedure TLogStoreTests.TestAChangeWhoseCommitFailsIsNotReportedSaved;
const
   PEER_ID1 = 7;
   PEER_ID2 = 424242;
   SQL_NEWEST_DELETED = 'SELECT deleted FROM qso ORDER BY id DESC LIMIT 1';
   SQL_FIRST_DELETED  = 'SELECT deleted FROM qso ORDER BY id LIMIT 1';
var
   binary: TStringList;
   last, seed, rec: ContestExchange;
   db: TLogDatabase;
   total: integer;
begin
   BeginTest('issue 349: a change whose commit fails is NOT reported saved -- ' +
             'insert, edit, delete, restore and a peer''s edit');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      (* SEEDS, ON A SOUND LOG: a peer's QSO with a network key, then deleted
        through Alt-Y's rewrite -- both reported saved, because both commit. *)
      seed := last;
      seed.ceRecordKind := rkQSO;
      seed.Callsign := 'N0PEER';
      seed.id := 'test-349-peer';
      seed.ceQSOID1 := PEER_ID1;
      seed.ceQSOID2 := PEER_ID2;
      seed.ceQSO_Deleted := False;
      CheckTrue(LogStoreAppendQSO(seed), 'seed: the peer''s QSO is logged');
      seed.ceQSO_Deleted := True;
      CheckTrue(LogStoreUpdateNewestQSO(seed),
                'a delete of the newest QSO that commits answers True');

      (* A POSITION THAT NAMES NO ROW: nothing written, False, store usable. *)
      rec := last;
      CheckFalse(LogStoreUpdateQSOAtIndex(1000000, rec),
                 'a rewrite of a position past the end answers False');
      CheckTrue(LogStoreIsUsable, 'and the store stays usable');
      LogStoreClose;

      CheckEquals(1, ScalarFromFile(FDb, SQL_NEWEST_DELETED),
                  'on disk: the committed delete is there');
      CheckEquals(0, ScalarFromFile(FDb, SQL_FIRST_DELETED),
                  'precondition: the first QSO is not deleted');
      total := integer(ScalarFromFile(FDb, SQL_ALL_ROWS));

      (* THE TRAP. *)
      db := TLogDatabase.Create;
      try
         db.Open(FDb);
         db.Connection.ExecuteDirect('CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)');
         db.Connection.ExecuteDirect(
            'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
            'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)');
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER commit_trap_on_insert AFTER INSERT ON qso ' +
            'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END');
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER commit_trap_on_update AFTER UPDATE ON qso ' +
            'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      (* INSERT. *)
      CheckTrue(LogStoreEnsureOpen, 'insert: the store reopens the trapped log');
      rec := last;
      rec.Callsign := NEW_CALL;
      rec.id := 'test-349-insert';
      CheckFalse(LogStoreAppendQSO(rec), 'insert: a commit that fails answers False');
      LogStoreForgetFailureForTests;
      CheckEquals(total, ScalarFromFile(FDb, SQL_ALL_ROWS), 'insert: no row on disk');

      (* EDIT -- Edit QSO's rewrite by position. *)
      CheckTrue(LogStoreEnsureOpen, 'edit: the store reopens');
      CheckTrue(LogSourceReadAtIndex(1, rec), 'edit: the QSO reads by its index');
      rec.Callsign := 'N0EDIT';
      CheckFalse(LogStoreUpdateQSOAtIndex(1, rec), 'edit: a commit that fails answers False');
      LogStoreForgetFailureForTests;
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(*) FROM qso WHERE callsign = ''N0EDIT'''),
                  'edit: the file does not hold the edit');

      (* DELETE -- Edit QSO's deleted box. *)
      CheckTrue(LogStoreEnsureOpen, 'delete: the store reopens');
      CheckTrue(LogSourceReadAtIndex(0, rec), 'delete: the QSO reads by its index');
      rec.ceQSO_Deleted := True;
      CheckFalse(LogStoreUpdateQSOAtIndex(0, rec), 'delete: a commit that fails answers False');
      LogStoreForgetFailureForTests;
      CheckEquals(0, ScalarFromFile(FDb, SQL_FIRST_DELETED),
                  'delete: the file still holds the QSO undeleted');

      (* RESTORE -- Alt-Y on the deleted newest QSO. *)
      CheckTrue(LogStoreEnsureOpen, 'restore: the store reopens');
      seed.ceQSO_Deleted := False;
      CheckFalse(LogStoreUpdateNewestQSO(seed), 'restore: a commit that fails answers False');
      LogStoreForgetFailureForTests;
      CheckEquals(1, ScalarFromFile(FDb, SQL_NEWEST_DELETED),
                  'restore: the file still holds the QSO deleted');

      (* A PEER'S EDIT -- by network key. It answered True here before. *)
      CheckTrue(LogStoreEnsureOpen, 'peer: the store reopens');
      seed.Callsign := 'N0PEERX';
      CheckFalse(LogStoreUpdateQSOBySessionIds(seed),
                 'a peer''s edit whose commit fails answers False');
      LogStoreForgetFailureForTests;
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(*) FROM qso WHERE callsign = ''N0PEERX'''),
                  'peer: the file does not hold the edit');
      CheckEquals(total, ScalarFromFile(FDb, SQL_ALL_ROWS), 'and no change added a row');
   finally
      (* A commit failure disables the store; every later suite needs it. *)
      LogStoreForgetFailureForTests;
      binary.Free;
      Restore;
   end;
end;

(* ---------------------------------------------------------------------------
  ISSUE 223 -- Tools > Correct Station Facts
  --------------------------------------------------------------------------- *)

(* RUN aStatements ON THE FILE aDb THROUGH A CONNECTION OF THE TEST'S OWN, in
  one transaction, and commit. The store must be closed. *)
procedure ExecOnFile(const aDb: string; const aStatements: array of string);
var
   db: TLogDatabase;
   i: integer;
begin
   db := TLogDatabase.Create;
   try
      db.Open(aDb);
      for i := Low(aStatements) to High(aStatements) do
         begin
         db.Connection.ExecuteDirect(aStatements[i]);
         end;
      db.Transaction.Commit;
   finally
      db.Free;
   end;
end;

(* A QUERY THAT COUNTS THE ROWS WHERE ANY COLUMN BUT THE THREE A CORRECTION
  OF my_cq_zone MAY MOVE differs from the snapshot table station_snap. The
  column list is read from the file, so a column added later is compared
  too. *)
function ColumnsChangedSql(const aDb: string): string;
var
   db: TLogDatabase;
   q: TSQLQuery;
   name: string;
   cond: string;
begin
   cond := '';
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aDb);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.Transaction := db.Transaction;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := 'SELECT name FROM pragma_table_info(''qso'')';
         q.Open;
         while not q.EOF do
            begin
            name := q.Fields[0].AsString;
            if (name <> 'my_cq_zone') and
               (name <> 'my_source') and
               (name <> 'server_dirty') then
               begin
               if cond <> '' then
                  begin
                  cond := cond + ' AND ';
                  end;
               cond := cond + 'q."' + name + '" IS s."' + name + '"';
               end;
            q.Next;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
   Result := 'SELECT COUNT(id) FROM qso q JOIN station_snap s USING (id) WHERE NOT (' +
             cond + ')';
end;

(* A backup the correction wrote, and what TLogBackup may leave beside it. *)
procedure DeleteCorrectionBackup(const aPath: string);
const
   SUFFIXES: array[0..4] of string = ('', '.new', '.bak', '-wal', '-shm');
var
   i: integer;
begin
   if aPath = '' then
      begin
      Exit;
      end;
   for i := Low(SUFFIXES) to High(SUFFIXES) do
      begin
      if FileExists(aPath + SUFFIXES[i]) then
         begin
         DeleteFile(aPath + SUFFIXES[i]);
         end;
      end;
end;

const
   (* The n-th non-deleted QSO, by row id, as a subquery. *)
   SQL_NTH_QSO_HEAD = '(SELECT id FROM qso WHERE record_kind = ''QSO'' AND deleted = 0 ' +
                      'ORDER BY id LIMIT 1 OFFSET ';
   SQL_QSO_COUNT = 'SELECT COUNT(id) FROM qso WHERE record_kind = ''QSO'' AND deleted = 0';
   SQL_ZONE_IS = 'SELECT COUNT(id) FROM qso WHERE my_cq_zone = ';
   (* Every QSO ours, zone 5; then one row of each kind the correction skips
     or treats apart. *)
   SQL_SEED_LOGGED = 'UPDATE qso SET my_source = ''logged'', my_cq_zone = 5 ' +
                     'WHERE record_kind = ''QSO''';
   CORRECTION_FROM_INDEX = 50;

function SeedRowStatement(const aSet: string; aOffset: integer): string;
begin
   Result := 'UPDATE qso SET ' + aSet + ' WHERE id = ' + SQL_NTH_QSO_HEAD +
             IntToStr(aOffset) + ')';
end;

function ZoneCorrection(aFact: TStationFact; const aText: string): TStationFactCorrection;
begin
   Result.Fact := aFact;
   Result.OldText := '';
   Result.NewText := UTF8Encode(aText);
   Result.Count := 0;
end;

procedure TLogStoreTests.TestAStationCorrectionChangesOnlyOurStation;
var
   res: TStationCorrectionResult;
   backups: TStringList;
   qsos, eligible, fromCount: integer;
   firstBackup: string;
   i: integer;

   (* A correction that must be refused before anything is touched. *)
   procedure CheckRefused(aFact: TStationFact; const aText, aWhat: string);
   var
      refused: TStationCorrectionResult;
   begin
      refused := LogStoreCorrectStationFacts(ZoneCorrection(aFact, aText), 0,
                                             ScratchBackupDir);
      try
         CheckFalse(refused.Ok, aWhat + ': refused');
         CheckTrue(refused.Reason <> '', aWhat + ': with a reason');
         CheckEquals('', refused.BackupPath, aWhat + ': before any backup');
         CheckEquals(0, refused.RowsChanged, aWhat + ': nothing changed');
      finally
         refused.Free;
      end;
   end;

begin
   BeginTest('issue 223: a station correction changes only our station''s columns, ' +
             'all rows or from record n, once');

   PrepareMigration(FIXTURE_SET);
   backups := TStringList.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;

      ExecOnFile(FDb, [SQL_SEED_LOGGED,
                       SeedRowStatement('my_source = ''imported''', 0),
                       SeedRowStatement('my_source = NULL', 1),
                       SeedRowStatement('my_source = ''assumed''', 2),
                       SeedRowStatement('my_rover_qth = ''KIN''', 3),
                       SeedRowStatement('my_source = ''stamped''', 4),
                       'CREATE TABLE station_snap AS SELECT * FROM qso']);
      qsos := integer(ScalarFromFile(FDb, SQL_QSO_COUNT));
      (* Imported, never recorded and per place are skipped; the peer's and
        the stamped row are corrected. *)
      eligible := qsos - 3;
      CheckTrue(eligible > CORRECTION_FROM_INDEX, 'precondition: QSOs to correct');

      (* THE PLAN READS ONLY. *)
      res := LogStorePlanStationCorrection(ZoneCorrection(sfZone, '14'), 0);
      try
         CheckTrue(res.Ok, 'the plan reads the log: ' + res.Reason);
         CheckEquals(eligible, res.RowsChanged, 'the plan counts every eligible QSO');
         CheckEquals(1, res.Plan.Imported, 'the imported row is skipped');
         CheckEquals(1, res.Plan.NotCaptured, 'the never-recorded row is skipped');
         CheckEquals(1, res.Plan.PerPlace, 'the rover''s row is skipped');
         CheckEquals(0, res.Plan.Already, 'none holds 14 yet');
         CheckEquals('"5"', res.OldValues, 'the old value, quoted');
      finally
         res.Free;
      end;
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(FDb, SQL_ZONE_IS + '14'), 'the plan wrote nothing');

      (* EVERY ROW. *)
      res := LogStoreCorrectStationFacts(ZoneCorrection(sfZone, '14'), 0,
                                         ScratchBackupDir);
      try
         CheckTrue(res.Ok, 'the correction commits: ' + res.Reason);
         CheckEquals(eligible, res.RowsChanged, 'every eligible QSO changed');
         CheckTrue(FileExists(res.BackupPath), 'a backup was taken first');
         firstBackup := res.BackupPath;
         backups.Add(res.BackupPath);
      finally
         res.Free;
      end;
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(firstBackup, SQL_ZONE_IS + '14'),
                  'the backup holds the log as it was before');
      CheckEquals(qsos,
                  ScalarFromFile(firstBackup, 'SELECT COUNT(id) FROM qso WHERE ' +
                                              'record_kind = ''QSO'' AND deleted = 0 ' +
                                              'AND my_cq_zone = 5'),
                  'and every QSO in it still says 5');
      CheckEquals(eligible, ScalarFromFile(FDb, SQL_ZONE_IS + '14'),
                  'every eligible QSO says 14 now');
      CheckEquals(eligible - 1,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_cq_zone = 14 ' +
                                      'AND my_source = ''edited'' AND server_dirty = 1'),
                  'ours are marked edited and owed to the server');
      CheckEquals(1,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_cq_zone = 14 ' +
                                      'AND my_source = ''assumed'''),
                  'the peer''s row is corrected and keeps its provenance');
      CheckEquals(0,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso q JOIN station_snap s ' +
                                      'USING (id) WHERE q.my_source = ''assumed'' AND ' +
                                      'q.server_dirty IS NOT s.server_dirty'),
                  'and is not marked owed: it is the peer''s to send');
      CheckEquals(0, ScalarFromFile(FDb, ColumnsChangedSql(FDb)),
                  'NO other column of any row changed');
      CheckEquals(3,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE record_kind = ''QSO'' ' +
                                      'AND deleted = 0 AND my_cq_zone = 5'),
                  'the three skipped rows still say 5');

      (* A SECOND RUN CHANGES NOTHING. *)
      res := LogStoreCorrectStationFacts(ZoneCorrection(sfZone, '14'), 0,
                                         ScratchBackupDir);
      try
         CheckTrue(res.Ok, 'a second run is not an error: ' + res.Reason);
         CheckEquals(0, res.RowsChanged, 'a second run changes no row');
         CheckEquals(eligible, res.Plan.Already, 'every eligible row already holds it');
         backups.Add(res.BackupPath);
      finally
         res.Free;
      end;
      LogStoreClose;

      (* FROM RECORD n ON. The index counts every row, as RowIdAtIndex. *)
      fromCount := integer(ScalarFromFile(FDb,
         'SELECT COUNT(id) FROM qso WHERE my_cq_zone = 14 AND id >= ' +
         '(SELECT id FROM qso ORDER BY id LIMIT 1 OFFSET ' +
         IntToStr(CORRECTION_FROM_INDEX) + ')'));
      CheckTrue((fromCount > 0) and (fromCount < eligible),
                'precondition: record n splits the log');
      res := LogStoreCorrectStationFacts(ZoneCorrection(sfZone, '15'),
                                         CORRECTION_FROM_INDEX, ScratchBackupDir);
      try
         CheckTrue(res.Ok, 'from record n: commits: ' + res.Reason);
         CheckEquals(fromCount, res.RowsChanged, 'from record n: only the rows from n');
         backups.Add(res.BackupPath);
      finally
         res.Free;
      end;
      LogStoreClose;
      CheckEquals(fromCount, ScalarFromFile(FDb, SQL_ZONE_IS + '15'),
                  'from record n: the file holds exactly those');
      CheckEquals(0,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_cq_zone = 15 ' +
                                      'AND id < (SELECT id FROM qso ORDER BY id LIMIT 1 ' +
                                      'OFFSET ' + IntToStr(CORRECTION_FROM_INDEX) + ')'),
                  'from record n: none before it');

      (* REFUSED BEFORE ANYTHING IS TOUCHED. *)
      CheckRefused(sfPark, 'K-1234', 'a park (not on the whitelist)');
      CheckRefused(sfLicenseYear, '64', 'the licence year (its own correction)');
      CheckRefused(sfZone, '41', 'a CQ zone past 40');
      CheckRefused(sfZone, '', 'an empty value');
      CheckRefused(sfItuZone, '0', 'an ITU zone of 0');

      (* A BACKUP THAT FAILS CHANGES NOTHING. *)
      res := LogStoreCorrectStationFacts(ZoneCorrection(sfZone, '16'), 0,
                                         ScratchBackupDirName + PathDelim + 'missing');
      try
         CheckFalse(res.Ok, 'no backup folder: refused');
         CheckTrue(res.Reason <> '', 'no backup folder: with a reason');
         CheckEquals(0, res.RowsChanged, 'no backup folder: nothing changed');
      finally
         res.Free;
      end;
      CheckTrue(LogStoreIsUsable, 'a failed backup leaves the store usable');
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(FDb, SQL_ZONE_IS + '16'),
                  'no backup folder: the file holds no 16');
      CheckEquals(fromCount, ScalarFromFile(FDb, SQL_ZONE_IS + '15'),
                  'and nothing earlier moved');
   finally
      LogStoreForgetFailureForTests;
      for i := 0 to backups.Count - 1 do
         begin
         DeleteCorrectionBackup(backups[i]);
         end;
      backups.Free;
      Restore;
   end;
end;

procedure TLogStoreTests.TestAStationCorrectionThatCannotCommitChangesNothing;
var
   res: TStationCorrectionResult;
   backupPath: string;
begin
   BeginTest('issue 223: a station correction whose COMMIT fails changes nothing ' +
             'and is not reported done');

   PrepareMigration(FIXTURE_SET);
   backupPath := '';
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;

      (* The seed first, then the R2 trap: the update trigger is created after
        the seed's UPDATE, so only the correction's writes fire it, and the
        deferred key fails the correction's COMMIT. *)
      ExecOnFile(FDb, [SQL_SEED_LOGGED,
                       'CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)',
                       'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
                          'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)',
                       'CREATE TRIGGER commit_trap_on_update AFTER UPDATE ON qso ' +
                          'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END']);

      res := LogStoreCorrectStationFacts(ZoneCorrection(sfZone, '14'), 0,
                                         ScratchBackupDir);
      try
         backupPath := res.BackupPath;
         (* A backup exists only once step 3 finished, so this pins the
           failure to the COMMIT and not to the reopen. *)
         CheckTrue((backupPath <> '') and FileExists(backupPath),
                   'the backup was taken: the failure came at the commit');
         CheckFalse(res.Ok, 'a commit that fails is not reported done');
         CheckEquals(0, res.RowsChanged, 'and reports no row changed');
         CheckTrue(res.Reason <> '', 'with a reason');
      finally
         res.Free;
      end;
      LogStoreForgetFailureForTests;
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(FDb, SQL_ZONE_IS + '14'),
                  'the file holds none of the correction');
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_source = ''edited'''),
                  'and no row was marked edited');
   finally
      LogStoreForgetFailureForTests;
      DeleteCorrectionBackup(backupPath);
      Restore;
   end;
end;

(* ISSUE 580: THE EDIT IS IN THE LOG AND THE RESCORE AFTER IT IS REFUSED. The
  trigger refuses a row written as a dupe, which only the rescore writes. *)
procedure TLogStoreTests.TestARescoreThatFailsAnnouncesNothing;
var
   first: ContestExchange;
   second: ContestExchange;
   stored: ContestExchange;
   kept: TKeptBroadcasts;
   row: integer;
   found: boolean;
begin
   BeginTest('Edit QSO: a rescore that fails announces nothing');

   PrepareMigration(FIXTURE_SET);
   SetUpSession(CQWWSSB, [], '');
   kept := TKeptBroadcasts.Create;
   try

      CheckTrue(LogStoreEnsureOpen, 'the first open migrates the log');
      CheckTrue(tUpdateLog(actRescore), 'a rescore that is written answers True');
      LogStoreClose;
      ExecOnFile(FDb, ['CREATE TRIGGER refuse_dupe BEFORE UPDATE ON qso ' +
                       'WHEN NEW.is_dupe = 1 AND OLD.is_dupe = 0 ' +
                       'BEGIN SELECT RAISE(ABORT, ''rescore refused''); END']);
      CheckTrue(LogStoreEnsureOpen, 'opened again');

      CheckTrue(LogSourceReadAtIndex(0, first), 'the first row is read');
      found := False;
      row := 0;
      while (not found) and (row < 100) do
         begin
         Inc(row);
         found := LogSourceReadAtIndex(row, second) and (second.Band = first.Band) and
                  (second.QSOPoints > 0) and (second.Callsign <> first.Callsign);
         end;
      CheckTrue(found, 'a later contact that earns points');

      OpenEditQSOOn(row);
      CheckTrue(LoadQSOIntoEditForm, 'the contact is shown');
      EditQSOForm.edtCallsign.Text := string(first.Callsign);
      GBroadcasts := 0;
      CheckTrue(WriteQSOFromEditForm, 'the edit itself is saved');
      CheckEquals(0, GBroadcasts, 'and nothing is broadcast');

      LogStoreForgetFailureForTests;
      LogStoreClose;
      CheckTrue(LogStoreEnsureOpen, 'the log opens again');
      CheckTrue(LogSourceReadAtIndex(row, stored), 'the row is read back');
      CheckEquals(string(first.Callsign), string(stored.Callsign), 'with the call as edited');
      CheckFalse(stored.ceDupe, 'and the dupe never written');
      CheckFalse(tUpdateLog(actRescore), 'the rescore answers that it failed');
   finally
      LogStoreForgetFailureForTests;
      kept.Free;
      RestoreSession;
      Restore;
   end;
end;

(* THE CONTEST VALUES WINDOW'S ENGINE (plan 2.4 / 2.5): how many correction
  backups the scratch folder holds. *)
function CountCorrectionBackups(const aDir: string): integer;
var
   sr: TSearchRec;
begin
   Result := 0;
   if FindFirst(IncludeTrailingPathDelimiter(aDir) + '*before correction*.db',
                faAnyFile, sr) = 0 then
      begin
      try
         repeat
            Inc(Result);
         until FindNext(sr) <> 0;
      finally
         FindClose(sr);
      end;
      end;
end;

function ValueCorrection(aIsOperator: boolean; aFact: TStationFact;
                         const aNew: string; aFilterOn: boolean;
                         const aOld: string): TLoggedValueCorrection;
begin
   Result.Value.IsOperator := aIsOperator;
   Result.Value.Fact := aFact;
   Result.NewText := UTF8Encode(aNew);
   Result.OldFilterOn := aFilterOn;
   Result.OldText := UTF8Encode(aOld);
   Result.FromIndex := 0;
end;

function ValueKey(aIsOperator: boolean; aFact: TStationFact): TLoggedValueKey;
begin
   Result.IsOperator := aIsOperator;
   Result.Fact := aFact;
end;

const
   (* Every QSO ours (single-op: no computer id), precedence A, operator
     NY4I; then three B, two W1AW, and one peer's QSO from computer B. *)
   SQL_SEED_VALUES = 'UPDATE qso SET my_source = ''logged'', my_cq_zone = 5, ' +
                     'my_prec = ''A'', operator_call = ''NY4I'', computer_id = NULL ' +
                     'WHERE record_kind = ''QSO''';

(* The seed's rows, by their place among the non-deleted QSOs. *)
procedure SeedSeveralValues(const aDb: string);
begin
   ExecOnFile(aDb, [SQL_SEED_VALUES,
                    SeedRowStatement('my_prec = ''B''', 0),
                    SeedRowStatement('my_prec = ''B''', 1),
                    SeedRowStatement('my_prec = ''B''', 2),
                    SeedRowStatement('operator_call = ''W1AW''', 3),
                    SeedRowStatement('operator_call = ''W1AW''', 4),
                    SeedRowStatement('operator_call = ''W1AW'', computer_id = ''B''', 5)]);
end;

(* The tally of one value, found by its text; -1 when absent. *)
function TallyCountOf(aTally: TLoggedValueTally; const aValue: AnsiString): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to aTally.Count - 1 do
      begin
      if aTally.Values[i] = aValue then
         begin
         Result := aTally.Counts[i];
         end;
      end;
end;

procedure TLogStoreTests.TestSeveralValuesAreOneBackupAndOneTransaction;
var
   items: TLoggedValueCorrections;
   res: TLoggedValuesCorrectionResult;
   tally: TLoggedValueTally;
   qsos, backupsBefore, i: integer;
   savedId: AnsiChar;
   backupPath: string;

   (* A request refused before anything is touched. *)
   procedure CheckRefused(const aItems: TLoggedValueCorrections; const aWhat: string);
   var
      refused: TLoggedValuesCorrectionResult;
   begin
      refused := LogStoreCorrectLoggedValues(aItems, ScratchBackupDir);
      try
         CheckFalse(refused.Ok, aWhat + ': refused');
         CheckTrue(refused.Reason <> '', aWhat + ': with a reason');
         CheckEquals('', refused.BackupPath, aWhat + ': before any backup');
         CheckEquals(0, refused.RowsChanged, aWhat + ': nothing changed');
      finally
         refused.Free;
      end;
   end;

begin
   BeginTest('contest values window: several values, one backup, one transaction, ' +
             'an old-value filter, the operator on our own rows, and the tally');

   PrepareMigration(FIXTURE_SET);
   savedId := Settings.Computer.Id;
   backupPath := '';
   Settings.Computer.Id := #0;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      SeedSeveralValues(FDb);
      ExecOnFile(FDb, ['CREATE TABLE station_snap AS SELECT * FROM qso']);
      qsos := integer(ScalarFromFile(FDb, SQL_QSO_COUNT));
      CheckTrue(qsos > 10, 'precondition: a log to correct');

      (* THE TALLY: each value and its count; a peer's operator apart. *)
      tally := LogStoreTallyLoggedValues(ValueKey(False, sfPrec));
      try
         CheckTrue(tally <> nil, 'the precedence tally reads');
         CheckEquals(2, tally.Count, 'two precedences');
         CheckEquals(qsos - 3, TallyCountOf(tally, 'A'), 'A on the rest');
         CheckEquals(3, TallyCountOf(tally, 'B'), 'B on three');
         CheckEquals(0, tally.NotCaptured, 'every row recorded it');
      finally
         tally.Free;
      end;
      tally := LogStoreTallyLoggedValues(ValueKey(False, sfZone));
      try
         CheckTrue(tally <> nil, 'the zone tally reads');
         CheckEquals(qsos, TallyCountOf(tally, '5'), 'a zone as its digits');
      finally
         tally.Free;
      end;
      tally := LogStoreTallyLoggedValues(ValueKey(True, sfZone));
      try
         CheckTrue(tally <> nil, 'the operator tally reads');
         CheckEquals(qsos - 3, TallyCountOf(tally, 'NY4I'), 'NY4I on ours');
         CheckEquals(2, TallyCountOf(tally, 'W1AW'), 'W1AW on two of ours');
         CheckEquals(1, tally.NotOurs, 'the peer''s QSO counted apart');
      finally
         tally.Free;
      end;
      LogStoreClose;

      (* REFUSED BEFORE ANYTHING IS TOUCHED. *)
      SetLength(items, 1);
      items[0] := ValueCorrection(True, sfZone, 'N0OP', False, '');
      CheckRefused(items, 'an operator correction with no old value');
      items[0] := ValueCorrection(True, sfZone, 'N0OP W', True, 'W1AW');
      CheckRefused(items, 'an operator with a space');
      SetLength(items, 2);
      items[0] := ValueCorrection(False, sfPrec, 'U', False, '');
      items[1] := ValueCorrection(False, sfPrec, 'M', False, '');
      CheckRefused(items, 'one value asked twice');
      items[1] := ValueCorrection(False, sfPark, 'K-1234', False, '');
      CheckRefused(items, 'a list holding a value not bulk-correctable');
      CheckEquals(0, CountCorrectionBackups(ScratchBackupDir), 'no refusal took a backup');

      (* THREE VALUES AT ONCE. *)
      SetLength(items, 3);
      items[0] := ValueCorrection(False, sfZone, '14', False, '');
      items[1] := ValueCorrection(False, sfPrec, 'U', True, 'B');
      items[2] := ValueCorrection(True, sfZone, 'N0OP', True, 'W1AW');
      backupsBefore := CountCorrectionBackups(ScratchBackupDir);
      res := LogStoreCorrectLoggedValues(items, ScratchBackupDir);
      try
         CheckTrue(res.Ok, 'three values commit: ' + res.Reason);
         backupPath := res.BackupPath;
         CheckTrue(FileExists(backupPath), 'a backup was taken first');
         CheckEquals(backupsBefore + 1, CountCorrectionBackups(ScratchBackupDir),
                     'exactly ONE backup for the three values');
         CheckEquals(3, Length(res.Items), 'one result per value');
         CheckEquals(qsos, res.Items[0].RowsChanged, 'the zone on every QSO');
         CheckEquals(3, res.Items[1].RowsChanged, 'the precedence only where it was B');
         CheckEquals(qsos - 3, res.Items[1].Plan.OtherValue,
                     'the rest held another precedence and were left');
         CheckEquals(2, res.Items[2].RowsChanged, 'the operator on our two W1AW rows');
         CheckEquals(1, res.Items[2].Plan.NotOurs, 'not the peer''s');
         CheckEquals(qsos, res.RowsChanged, 'each changed row once in the merged list');
         CheckEquals(qsos, Length(res.RowIds), 'and announced once');
         for i := 1 to High(res.RowIds) do
            begin
            CheckTrue(res.RowIds[i] > res.RowIds[i - 1], 'merged rows in log order, once');
            end;
         CheckTrue(res.NeedsRescore, 'a station fact changed: rescore');
         CheckEquals(backupPath, res.Items[2].BackupPath, 'every value names the one backup');
      finally
         res.Free;
      end;
      LogStoreClose;
      CheckEquals(qsos, ScalarFromFile(FDb, SQL_ZONE_IS + '14'), 'the file: zone 14 everywhere');
      CheckEquals(3, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_prec = ''U'''),
                  'the file: U only where B was');
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE my_prec = ''B'''),
                  'the file: no B left');
      CheckEquals(2, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE operator_call = ''N0OP'' ' +
                                         'AND server_dirty = 1'),
                  'the file: our two operators changed and owed to the server');
      CheckEquals(1, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE operator_call = ''W1AW'' ' +
                                         'AND computer_id = ''B'''),
                  'the file: the peer''s operator untouched');
      CheckEquals(0, ScalarFromFile(backupPath, 'SELECT COUNT(id) FROM qso WHERE my_prec = ''U'''),
                  'the backup holds the log as it was before');

      (* THE OPERATOR ALONE: no rescore, provenance untouched. *)
      ExecOnFile(FDb, ['UPDATE qso SET my_source = ''logged'' WHERE record_kind = ''QSO''']);
      SetLength(items, 1);
      items[0] := ValueCorrection(True, sfZone, 'N0OQ', True, 'N0OP');
      res := LogStoreCorrectLoggedValues(items, ScratchBackupDir);
      try
         CheckTrue(res.Ok, 'the operator alone commits: ' + res.Reason);
         CheckEquals(2, res.RowsChanged, 'its two rows');
         CheckFalse(res.NeedsRescore, 'the operator alone needs no rescore');
         DeleteCorrectionBackup(res.BackupPath);
      finally
         res.Free;
      end;
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso WHERE record_kind = ''QSO'' ' +
                                         'AND my_source IS NOT ''logged'''),
                  'the operator correction marks no row edited');
   finally
      Settings.Computer.Id := savedId;
      LogStoreForgetFailureForTests;
      DeleteCorrectionBackup(backupPath);
      Restore;
   end;
end;

(* THE R2 TRAP OVER THREE VALUES: the COMMIT fails, and not one column of
  any row -- the operator's included -- moved. *)
procedure TLogStoreTests.TestSeveralValuesWhoseCommitFailsChangeNothing;
var
   items: TLoggedValueCorrections;
   res: TLoggedValuesCorrectionResult;
   savedId: AnsiChar;
   backupPath: string;
begin
   BeginTest('contest values window: a correction of several values whose COMMIT fails ' +
             'changes nothing');

   PrepareMigration(FIXTURE_SET);
   savedId := Settings.Computer.Id;
   backupPath := '';
   Settings.Computer.Id := #0;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      SeedSeveralValues(FDb);
      ExecOnFile(FDb, ['CREATE TABLE station_snap AS SELECT * FROM qso',
                       'CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)',
                       'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
                          'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)',
                       'CREATE TRIGGER commit_trap_on_update AFTER UPDATE ON qso ' +
                          'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END']);

      SetLength(items, 3);
      items[0] := ValueCorrection(False, sfZone, '14', False, '');
      items[1] := ValueCorrection(False, sfPrec, 'U', True, 'B');
      items[2] := ValueCorrection(True, sfZone, 'N0OP', True, 'W1AW');
      res := LogStoreCorrectLoggedValues(items, ScratchBackupDir);
      try
         backupPath := res.BackupPath;
         CheckTrue((backupPath <> '') and FileExists(backupPath),
                   'the backup was taken: the failure came at the commit');
         CheckFalse(res.Ok, 'a commit that fails is not reported done');
         CheckEquals(0, res.RowsChanged, 'and reports no row changed');
         CheckEquals(0, Length(res.RowIds), 'and nothing to announce');
         CheckFalse(res.Items[2].Ok, 'no value reports done');
      finally
         res.Free;
      end;
      LogStoreForgetFailureForTests;
      LogStoreClose;
      CheckEquals(0,
                  ScalarFromFile(FDb, 'SELECT COUNT(id) FROM qso q JOIN station_snap s ' +
                                      'USING (id) WHERE q.my_cq_zone IS NOT s.my_cq_zone ' +
                                      'OR q.my_prec IS NOT s.my_prec ' +
                                      'OR q.operator_call IS NOT s.operator_call ' +
                                      'OR q.my_source IS NOT s.my_source ' +
                                      'OR q.server_dirty IS NOT s.server_dirty'),
                  'no row''s zone, precedence, operator, provenance or flag moved');
   finally
      Settings.Computer.Id := savedId;
      LogStoreForgetFailureForTests;
      DeleteCorrectionBackup(backupPath);
      Restore;
   end;
end;

type
   (* ONE OPERATOR ENTRY OF THREE LEGS -- a county line, as it reaches the
     store: one exchange id, one serial, three QSOs. *)
   TEntryLegs = array[0..2] of ContestExchange;

const
   ENTRY_CALLS: array[0..2] of string = ('N0LEGA', 'N0LEGB', 'N0LEGC');

procedure MakeEntryLegs(const aTemplate: ContestExchange; const aId: string;
                        out aLegs: TEntryLegs);
var
   i: integer;
begin
   for i := Low(aLegs) to High(aLegs) do
      begin
      aLegs[i] := aTemplate;
      aLegs[i].ceRecordKind := rkQSO;
      aLegs[i].Callsign := ShortString(ENTRY_CALLS[i]);
      aLegs[i].id := ShortString(aId);
      end;
end;

(* Issue 184. The row had an operator and the packet, the loggers and the statistics
  a blank one: the store filled in only its own copy. *)
procedure TLogStoreTests.TestALiveQSONamesItsOperatorBeforeItIsWritten;
var
   qso, stored: ContestExchange;
   oldOperator: OperatorType;
   oldCall: string;
begin
   BeginTest('a live QSO names its operator before anything is built from it');
   PrepareMigration(FIXTURE_SET);
   oldOperator := CurrentOperator;
   oldCall := Settings.My.Call;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      CheckTrue(LogSourceReadFromEnd(1, qso), 'a QSO to log again');
      qso.Callsign := NEW_CALL;
      qso.id := 'test-logstore-operator';

      Settings.My.Call := 'W4ABC';
      SetCharBuffer(CurrentOperator, 'N1MM');
      LogStoreStampOperator(qso);
      CheckEquals('N1MM', CharBufferText(qso.ceOperator), 'who is logged in');

      CurrentOperator := Default(OperatorType);
      LogStoreStampOperator(qso);
      CheckEquals('W4ABC', CharBufferText(qso.ceOperator), 'nobody logged in: the station');
      CheckTrue(LogStoreAppendQSO(qso), 'it is logged');
      CheckTrue(LogSourceReadFromEnd(1, stored), 'and read back');
      CheckEquals(CharBufferText(qso.ceOperator), CharBufferText(stored.ceOperator),
                  'the row names the same operator');
   finally
      CurrentOperator := oldOperator;
      Settings.My.Call := oldCall;
      Restore;
   end;
end;

(* A LEG REFUSED, AND A COMMIT REFUSED: NONE OF THE ENTRY IS IN THE LOG.

  Leg 2 of 3 is refused by a RAISE(FAIL) trigger; then the entry is refused
  by the R2 deferred-foreign-key trap, which fails the COMMIT itself (issue
  349's pattern). Both are made after the migration (the schema-11 rebuild
  refuses a trigger on qso) and before the store reopens, so its statements
  are prepared with them. Either way: False, no facts and no ids, NOT ONE
  ROW on disk -- not even leg 1, which WAS inserted before the failure -- and
  LogStoreLastAppendedMyFacts still the last COMMITTED append's (a note's,
  which records no station, so a leaked leg would show).

  THE STORE STANDS DOWN after each, as for one QSO: a trigger's refusal and a
  deferred key both arrive as a constraint, which is neither busy nor a write
  the disk would not take, so Disable's live rule disables it. The plan's 5a
  said "store enabled" for this case; that holds for the busy and full-disk
  cases below, not for a constraint, and the one-row rule is not changed
  here. The reset in between is the test's. *)
procedure TLogStoreTests.TestALiveEntryIsAllOrNothing;
var
   binary: TStringList;
   last, note: ContestExchange;
   legs: TEntryLegs;
   facts: TLiveQsoFacts;
   ids: TLiveQsoRowIds;
   db: TLogDatabase;
   total: integer;
begin
   BeginTest('issues 347/348: a refused leg or a refused commit leaves none of the entry in the log');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      note := last;
      note.ceRecordKind := rkNote;
      note.id := 'test-347-note';
      SetNoteText(note, 'a note logged before the entry');
      CheckTrue(LogStoreAppendQSO(note), 'seed: a note is logged');
      CheckTrue(LogStoreLastAppendedMyFacts.Source = mfsNotCaptured,
                'precondition: the last committed append recorded no station');
      LogStoreClose;
      total := integer(ScalarFromFile(FDb, SQL_ALL_ROWS));

      (* LEG 2 REFUSED. *)
      db := TLogDatabase.Create;
      try
         db.Open(FDb);
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER refuse_leg_two AFTER INSERT ON qso ' +
            'WHEN NEW.callsign = ''N0LEGB'' ' +
            'BEGIN SELECT RAISE(FAIL, ''leg two refused''); END');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      CheckTrue(LogStoreEnsureOpen, 'leg: the store reopens the trapped log');
      MakeEntryLegs(last, 'test-347-entry-leg', legs);
      SetLength(ids, 1);
      CheckFalse(LogStoreAppendLiveQSOs(legs, facts, ids),
                 'leg: an entry whose second leg is refused answers False');
      CheckEquals(0, integer(Length(facts)), 'leg: no facts come back');
      CheckEquals(0, integer(Length(ids)), 'leg: and no row ids');
      CheckTrue(LogStoreLastAppendedMyFacts.Source = mfsNotCaptured,
                'leg: the last appended station is still the note''s');
      CheckFalse(LogStoreIsUsable, 'leg: a constraint stands the store down, as for one QSO');
      LogStoreForgetFailureForTests;
      CheckEquals(total, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'leg: not one leg on disk, not even the first');

      (* THE COMMIT REFUSED. *)
      db := TLogDatabase.Create;
      try
         db.Open(FDb);
         db.Connection.ExecuteDirect('DROP TRIGGER refuse_leg_two');
         db.Connection.ExecuteDirect('CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)');
         db.Connection.ExecuteDirect(
            'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
            'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)');
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER commit_trap_on_insert AFTER INSERT ON qso ' +
            'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      CheckTrue(LogStoreEnsureOpen, 'commit: the store reopens the trapped log');
      MakeEntryLegs(last, 'test-347-entry-commit', legs);
      CheckFalse(LogStoreAppendLiveQSOs(legs, facts, ids),
                 'commit: an entry whose COMMIT fails answers False, never True');
      CheckEquals(0, integer(Length(ids)), 'commit: no row ids');
      CheckTrue(LogStoreLastAppendedMyFacts.Source = mfsNotCaptured,
                'commit: the last appended station is still the note''s');
      LogStoreForgetFailureForTests;
      CheckEquals(total, ScalarFromFile(FDb, SQL_ALL_ROWS),
                  'commit: not one leg on disk');
      CheckEquals(0, ScalarFromFile(FDb, 'SELECT COUNT(*) FROM qso WHERE callsign IN ' +
                                         '(''N0LEGA'', ''N0LEGB'', ''N0LEGC'')'),
                  'and no leg of either entry anywhere in the file');
   finally
      LogStoreForgetFailureForTests;
      binary.Free;
      Restore;
   end;
end;

(* A FULL DISK REFUSES THE WHOLE ENTRY; SPACE FREED, THE RETRY WRITES ONE SET.

  Three-leg entries, each with its own exchange id, until the full disk
  refuses one. The log then holds EXACTLY three rows per entry acknowledged
  -- the refused one added none, though its first legs may have fit in the
  last page -- and is read-only and readable. Space freed, the next save
  recovers it and the entry is written: three rows, ONE qso_set_id, and each
  leg's exchange_sent, station and stored rule exactly what a one-row
  LogStoreAppendQSO of the same record wrote (the reference row, N0REF). *)
procedure TLogStoreTests.TestAFullDiskRefusesTheWholeEntryAndTheRetryWritesOneSet;
const
   SQL_RETRY_ROWS = 'SELECT COUNT(*) FROM qso WHERE exchange_id = ''test-348-retry''';
var
   binary: TStringList;
   last, ref: ContestExchange;
   legs: TEntryLegs;
   facts: TLiveQsoFacts;
   ids: TLiveQsoRowIds;
   k, entries: integer;
   refused: boolean;
   baseline, count: Int64;
begin
   BeginTest('issues 347/348: a full disk refuses a whole entry; freed, the retry writes one linked set');

   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      (* THE REFERENCE: one leg's record through the one-row append. *)
      MakeEntryLegs(last, 'test-348-ref', legs);
      ref := legs[0];
      ref.Callsign := 'N0REF';
      CheckTrue(LogStoreAppendQSO(ref), 'the reference QSO is logged through the one-row append');

      CheckTrue(LogSourceOpen, 'the log opens for a read');
      baseline := LogSourceRecordCount;
      LogSourceClose;

      tSilentExport := False;
      LogStoreFailureNotice := @CountNotice;
      GNotices := 0;
      GLastNotice := '';

      LogStoreFillTheDiskForTests;
      entries := 0;
      refused := False;
      (* HELD, as LogEntry holds it for an entry of several legs (issue 348,
         plan commit 5): the full disk's modal is NOT shown inside the store
         call, while the entry's earlier legs would still be on the sheets,
         but when the hold ends -- after the caller's rebuild. *)
      LogStoreHoldFailureNotices;
      for k := 1 to 1000 do
         begin
         MakeEntryLegs(last, 'test-348-full-' + IntToStr(k), legs);
         if not LogStoreAppendLiveQSOs(legs, facts, ids) then
            begin
            refused := True;
            Break;
            end;
         CheckEquals(3, integer(Length(ids)), 'an entry that fits gives three row ids');
         Inc(entries);
         end;
      CheckEquals(0, GNotices, 'held: no notice inside the store call');
      LogStoreShowHeldFailureNotices;

      CheckTrue(refused, 'an entry that needs a new page is refused, not acknowledged');
      CheckTrue(LogStoreIsReadOnly, 'the log is now READ-ONLY');
      CheckTrue(LogStoreIsUsable, 'and still open: NOT disabled');
      CheckEquals(1, GNotices, 'the operator is told, once, when the hold ends');
      CheckTrue(LogSourceOpen, 'the log still opens for a read');
      count := LogSourceRecordCount;
      LogSourceClose;
      CheckEquals(integer(baseline) + (3 * entries), integer(count),
                  'three rows for every entry acknowledged, and NONE of the refused one');

      LogStoreFreeTheDiskForTests;
      CheckTrue(LogStoreTryRecoverWrites, 'space freed: the next save finds the log writable');
      MakeEntryLegs(last, 'test-348-retry', legs);
      CheckTrue(LogStoreAppendLiveQSOs(legs, facts, ids), 'and the retried entry is logged');
      CheckEquals(3, integer(Length(ids)), 'three row ids');
      CheckEquals(3, integer(Length(facts)), 'and three stations');
      if Length(ids) = 3 then
         begin
         CheckTrue((ids[0] < ids[1]) and (ids[1] < ids[2]), 'the ids are in the legs'' order');
         end;
      if Length(facts) = 3 then
         begin
         CheckTrue(LogStoreLastAppendedMyFacts.Source = facts[2].Source,
                   'the last appended station is the last leg''s');
         end;

      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreClose;

      CheckEquals(3, ScalarFromFile(FDb, SQL_RETRY_ROWS), 'on disk: the three legs');
      CheckEquals(1, ScalarFromFile(FDb, 'SELECT COUNT(DISTINCT qso_set_id) FROM qso ' +
                                         'WHERE exchange_id = ''test-348-retry'''),
                  'in ONE linked set');
      CheckEquals(3, ScalarFromFile(FDb,
                     'SELECT COUNT(*) FROM qso r, qso x ' +
                     'WHERE x.callsign = ''N0REF'' ' +
                     'AND r.exchange_id = ''test-348-retry'' ' +
                     'AND r.exchange_sent IS x.exchange_sent ' +
                     'AND r.my_source IS x.my_source ' +
                     'AND r.my_call IS x.my_call ' +
                     'AND r.my_grid IS x.my_grid ' +
                     'AND r.my_state IS x.my_state ' +
                     'AND r.year_sent IS x.year_sent ' +
                     'AND r.is_off_contest = x.is_off_contest'),
                  'and each leg sent and recorded what a one-row append of the same record does');
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      binary.Free;
      Restore;
   end;
end;

(* A HELD WRITE LOCK REFUSES THE WHOLE ENTRY, AND THE STORE STAYS OPEN.
  Another connection holds the write lock past the busy wait: the entry is
  refused -- no leg written -- the store is NOT disabled and NOT read-only;
  released, the same entry is logged whole.

  NOT EXERCISED HERE: the stale-snapshot RETRY loop (LOG_WRITE_ATTEMPTS). The
  batch commits the read transaction before it begins, so the snapshot is
  always current and a held lock is a plain busy, which is refused at once
  -- as for one QSO. The loop is kept for parity with the one-row path. *)
procedure TLogStoreTests.TestALockedLogRefusesTheWholeEntry;
var
   binary: TStringList;
   last: ContestExchange;
   legs: TEntryLegs;
   facts: TLiveQsoFacts;
   ids: TLiveQsoRowIds;
   holder: TObject;
   baseline, count: Int64;
begin
   BeginTest('issues 347/348: a held write lock refuses the whole entry; released, it logs whole');

   LogStoreBusyTimeoutMs := 20;
   PrepareMigration(FIXTURE_SET);
   binary := TStringList.Create;
   holder := nil;
   try
      ReadBinaryLog(binary, last);
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      CheckTrue(LogSourceOpen, 'the log opens for a read');
      baseline := LogSourceRecordCount;
      LogSourceClose;

      holder := HoldWriteLock;
      MakeEntryLegs(last, 'test-348-locked', legs);
      CheckFalse(LogStoreAppendLiveQSOs(legs, facts, ids), 'the entry is refused, not acknowledged');
      CheckEquals(0, integer(Length(ids)), 'no row ids');
      CheckTrue(LogStoreIsUsable, 'the store is NOT disabled');
      CheckFalse(LogStoreIsReadOnly, 'nor read-only');
      ReleaseWriteLock(holder);

      CheckTrue(LogSourceOpen, 'the log opens for a read');
      count := LogSourceRecordCount;
      LogSourceClose;
      CheckEquals(integer(baseline), integer(count), 'no leg was written');

      CheckTrue(LogStoreAppendLiveQSOs(legs, facts, ids), 'released: the same entry is logged');
      CheckEquals(3, integer(Length(ids)), 'all three legs');
      LogStoreClose;
      CheckEquals(3, ScalarFromFile(FDb, 'SELECT COUNT(*) FROM qso WHERE exchange_id = ''test-348-locked'''),
                  'on disk: exactly one copy of each leg');
   finally
      ReleaseWriteLock(holder);
      LogStoreBusyTimeoutMs := 0;
      LogStoreForgetFailureForTests;
      binary.Free;
      Restore;
   end;
end;

(* ---------------------------------------------------------------------------
  ISSUE 385 -- the WAE QTC mark
  --------------------------------------------------------------------------- *)

const
   (* The station the QTC book is for -- in none of the fixture's QSOs. *)
   QTC_CALL = 'DL0QTC';
   SQL_QTC_MARKED = 'SELECT COUNT(*) FROM qso WHERE sent_in_qtc <> 0';

(* THE BOOK'S CALLS, in order, '|'-joined: what a book offered. *)
function QTCBookCalls(aCount: integer): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to aCount do
      begin
      Result := Result + string(QTCsToBeSendArray[i].qsCall) + '|';
      end;
end;

(* THE BOOK'S ROW IDS, the first aCount, ',' -joined in book order. *)
function QTCBookRowIds(aFirst, aCount: integer): string;
var
   i: integer;
begin
   Result := '';
   for i := aFirst to aFirst + aCount - 1 do
      begin
      Result := Result + IntToStr(QTCsToBeSendRowIds[i]) + ',';
      end;
end;

(* THE ROWS THE FILE aDb HOLDS MARKED SENT IN A QTC, ',' -joined in id order,
  read through a connection of the test's own. *)
function MarkedRowIdsIn(const aDb: string): string;
var
   db: TLogDatabase;
   q: TSQLQuery;
begin
   Result := '';
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aDb);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.Transaction := db.Transaction;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := 'SELECT id FROM qso WHERE sent_in_qtc <> 0 ORDER BY id';
         q.Open;
         while not q.EOF do
            begin
            Result := Result + IntToStr(q.Fields[0].AsLargeInt) + ',';
            q.Next;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
end;

(* The whole file, for "unchanged". *)
function FileBytes(const aPath: string): RawByteString;
var
   s: TFileStream;
begin
   Result := '';
   s := TFileStream.Create(aPath, fmOpenRead or fmShareDenyNone);
   try
      SetLength(Result, s.Size);
      if s.Size > 0 then
         begin
         s.ReadBuffer(Result[1], s.Size);
         end;
   finally
      s.Free;
   end;
end;

procedure TLogStoreTests.TestAQTCMarksItsQSOsWithNoTrw;
var
   offered, before: integer;
   firstBook, secondBook, firstRows: string;
   i: integer;
begin
   BeginTest('issue 385: a QTC book marks its QSOs in the SQLite log with no .TRW, ' +
             'and the next book does not offer them again');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      DeleteFile(FTrw);
      CheckFalse(FileExists(FTrw), 'precondition: no .TRW beside the log');
      before := integer(ScalarFromFile(FDb, SQL_QTC_MARKED));
      CheckEquals(0, before, 'precondition: the fixture holds no marked QSO');

      CheckTrue(LogStoreEnsureOpen, 'the store reopens the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a book of ten QSOs is offered');
      firstBook := QTCBookCalls(offered);
      firstRows := QTCBookRowIds(1, offered);

      (* The whole book confirmed, as SaveQTCS marks it. *)
      QTCWasSend := offered;
      CheckTrue(MarkQTCBookSent(QTCWasSend), 'the mark reports itself saved');
      LogStoreClose;

      CheckEquals(before + offered, ScalarFromFile(FDb, SQL_QTC_MARKED),
                  'on disk: every QSO of the book is marked sent in a QTC');
      CheckEquals(firstRows, MarkedRowIdsIn(FDb),
                  'and the marked rows are exactly the book''s');
      CheckEquals(offered, ScalarFromFile(FDb,
                  'SELECT COUNT(*) FROM qso WHERE sent_in_qtc <> 0 AND server_dirty <> 0'),
                  'each marked row owes the server the edit');

      (* AFTER A REOPEN, as after a restart. *)
      CheckTrue(LogStoreEnsureOpen, 'the store reopens the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a second book of ten is offered');
      secondBook := QTCBookCalls(offered);
      CheckTrue(firstBook <> secondBook,
                'the next book does not offer the same QSOs again: ' + firstBook);
      for i := 1 to offered do
         begin
         CheckEquals(0, Pos(',' + IntToStr(QTCsToBeSendRowIds[i]) + ',', ',' + firstRows),
                     'no row of the first book is in the second');
         end;
      LogStoreClose;
      CheckFalse(FileExists(FTrw), 'and no .TRW was created');
   finally
      QTCWasSend := 0;
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

procedure TLogStoreTests.TestAStoppedQTCMarksOnlyWhatWasSent;
var
   offered: integer;
   book, rest: string;
begin
   BeginTest('issue 385: a QTC book stopped after three marks those three only, ' +
             'and the other seven are offered first next time');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a book of ten QSOs is offered');
      book := QTCBookRowIds(1, 3);
      rest := QTCBookRowIds(4, 7);

      CheckTrue(MarkQTCBookSent(3), 'three confirmed: the mark is saved');
      LogStoreClose;
      CheckEquals(book, MarkedRowIdsIn(FDb), 'on disk: the three sent, and only they');

      CheckTrue(LogStoreEnsureOpen, 'the store reopens the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(rest, QTCBookRowIds(1, 7),
                  'the next book begins with the seven that were not sent');
      LogStoreClose;
   finally
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

procedure TLogStoreTests.TestALeftoverTrwChangesNothingInTheMark;
var
   offered: integer;
   book: string;
   trwBefore: RawByteString;
   editedRow: Int64;
begin
   BeginTest('issue 385: a .TRW left beside the log is neither read nor written by the ' +
             'mark, and an edit made since the book was offered is kept');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      CheckTrue(FileExists(FTrw), 'precondition: the migrated .TRW is still beside the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a book of ten QSOs is offered');
      book := QTCBookRowIds(1, offered);
      editedRow := QTCsToBeSendRowIds[1];
      LogStoreClose;

      (* AN EDIT WHILE THE BOOK IS ON THE AIR -- the row no longer matches
        the .TRW record at its position. *)
      ExecOnFile(FDb, ['UPDATE qso SET callsign = ''N0EDIT'' WHERE id = ' +
                       IntToStr(editedRow)]);
      trwBefore := FileBytes(FTrw);

      CheckTrue(MarkQTCBookSent(offered), 'the mark is saved');
      LogStoreClose;

      CheckEquals(book, MarkedRowIdsIn(FDb), 'on disk: exactly the book''s rows are marked');
      CheckEquals(1, ScalarFromFile(FDb, 'SELECT COUNT(*) FROM qso WHERE callsign = ''N0EDIT'' ' +
                  'AND sent_in_qtc <> 0 AND id = ' + IntToStr(editedRow)),
                  'the edited row is marked and keeps its edit');
      CheckTrue(trwBefore = FileBytes(FTrw), 'the .TRW is unchanged');
   finally
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

procedure TLogStoreTests.TestAQTCMarkIgnoresZeroAndCollidingIds;
var
   offered: integer;
   book: string;
begin
   BeginTest('issue 385: QSOs whose id pair is (0, 0) or shared by others are ' +
             'marked by their own row, and no other row is');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      (* Half the rows an import's (0, 0), the rest one shared pair. *)
      ExecOnFile(FDb, ['UPDATE qso SET session_id = 0, session_seq = 0 WHERE id % 2 = 0',
                       'UPDATE qso SET session_id = 5, session_seq = 5 WHERE id % 2 = 1']);

      CheckTrue(LogStoreEnsureOpen, 'the store reopens the log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a book of ten QSOs is offered');
      book := QTCBookRowIds(1, offered);
      CheckTrue(MarkQTCBookSent(offered), 'the mark is saved');
      LogStoreClose;

      CheckEquals(book, MarkedRowIdsIn(FDb), 'on disk: exactly the book''s rows are marked');
   finally
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

procedure TLogStoreTests.TestAQTCMarkThatCannotCommitIsReported;
var
   offered: integer;
begin
   BeginTest('issue 385: a QTC mark whose COMMIT fails answers False and the log ' +
             'holds no mark');

   PrepareMigration(FIXTURE_SET);
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');
      LogStoreClose;
      (* THE R2 TRAP: a deferred foreign key, checked only at COMMIT. *)
      ExecOnFile(FDb, ['CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)',
                       'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
                       'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)',
                       'CREATE TRIGGER commit_trap_on_update AFTER UPDATE ON qso ' +
                       'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END']);

      CheckTrue(LogStoreEnsureOpen, 'the store reopens the trapped log');
      offered := NumberAvailableQTCsForThisCall(QTC_CALL);
      CheckEquals(10, offered, 'a book of ten QSOs is offered');
      CheckFalse(MarkQTCBookSent(offered), 'a mark whose commit fails answers False');
      LogStoreForgetFailureForTests;
      LogStoreClose;
      CheckEquals(0, ScalarFromFile(FDb, SQL_QTC_MARKED), 'on disk: no QSO is marked');
   finally
      LogStoreForgetFailureForTests;
      Restore;
   end;
end;

(* THE STORE OWNS "THIS EDIT IS OWED TO THE SERVER" (issue 386 step 3). Edit
  QSO and Alt-Y used to set ceNeedSendToServerAE themselves before writing;
  the store's two operator entries set it now, whatever the record says. The
  rescore batch must NOT: it writes back what it read, so a clean row it
  rewrites stays clean. *)
procedure TLogStoreTests.TestAnOperatorsEditIsOwedToTheServer;
const
   SQL_FIRST_DIRTY  = 'SELECT server_dirty FROM qso ORDER BY id LIMIT 1';
   SQL_NEWEST_DIRTY = 'SELECT server_dirty FROM qso ORDER BY id DESC LIMIT 1';
   SQL_SECOND_ID    = 'SELECT id FROM qso ORDER BY id LIMIT 1 OFFSET 1';
   SQL_SECOND_DIRTY = 'SELECT server_dirty FROM qso ORDER BY id LIMIT 1 OFFSET 1';
var
   rec: ContestExchange;
   pending: TLogRowUpdates;
begin
   BeginTest('an operator''s edit is stored owed to the server; a rescore''s rewrite is not');

   PrepareMigration(FIXTURE_SET);
   pending := TLogRowUpdates.Create;
   try
      CheckTrue(LogStoreEnsureOpen, 'the open migrates the log');

      (* Edit QSO's entry, with a record that does NOT say dirty. *)
      CheckTrue(LogSourceReadAtIndex(0, rec), 'the first QSO reads');
      rec.ceNeedSendToServerAE := False;
      rec.Age := 42;
      CheckTrue(LogStoreUpdateQSOAtIndex(0, rec), 'the edit is saved');
      CheckEquals(1, ScalarFromFile(FDb, SQL_FIRST_DIRTY), 'and the row is owed to the server');

      (* Alt-Y's entry, the same. *)
      CheckTrue(LogSourceReadFromEnd(1, rec), 'the newest QSO reads');
      rec.ceNeedSendToServerAE := False;
      rec.ceQSO_Deleted := True;
      CheckTrue(LogStoreUpdateNewestQSO(rec), 'the delete is saved');
      CheckEquals(1, ScalarFromFile(FDb, SQL_NEWEST_DIRTY), 'and the newest row is owed too');

      (* The rescore's batch writes the record as it is: clean stays clean. *)
      CheckTrue(LogSourceReadAtIndex(1, rec), 'the second QSO reads');
      rec.ceNeedSendToServerAE := False;
      rec.QSOPoints := rec.QSOPoints + 1;
      pending.Add(ScalarFromFile(FDb, SQL_SECOND_ID), rec);
      CheckTrue(LogStoreUpdateQSOsByRowId(pending), 'the batch is written');
      CheckEquals(0, ScalarFromFile(FDb, SQL_SECOND_DIRTY),
                  'and a rescored row is NOT marked owed');
   finally
      pending.Free;
      Restore;
   end;
end;

(* The file at FTrw has been made unreadable by the caller. The open must fail,
  the operator must be told why, and NO log may be made: once one exists the
  .TRW is never read again, so an empty log there hides the contest. *)
procedure TLogStoreTests.CheckNoLogIsMadeFrom(const aWhat, aReason: string);
var
   fresh: ContestExchange;
begin
   LogStoreForgetFailureForTests;
   GNotices := 0;
   GLastNotice := '';
   LogStoreFailureNotice := @CountNotice;
   tSilentExport := False;
   try
      CheckFalse(LogStoreEnsureOpen, aWhat + ': the open fails');
      fresh.Clear;
      fresh.Callsign := NEW_CALL;
      CheckFalse(LogStoreAppendQSO(fresh), aWhat + ': no QSO is taken');
      CheckFalse(FileExists(FDb), aWhat + ': no log was made');
      CheckEquals(1, GNotices, aWhat + ': the operator is told once');
      CheckTrue(Pos(aReason, GLastNotice) > 0,
                aWhat + ': and told why: ' + GLastNotice);
   finally
      tSilentExport := True;
      LogStoreFailureNotice := nil;
      LogStoreClose;
      LogStoreForgetFailureForTests;
   end;
end;

procedure TLogStoreTests.TestARefusedTrwMakesNoLog;

   (* One byte of the copied fixture is replaced. *)
   procedure Patch(aOffset: Int64; aValue: Byte);
   var
      f: TFileStream;
   begin
      f := TFileStream.Create(FTrw, fmOpenReadWrite or fmShareDenyNone);
      try
         f.Position := aOffset;
         f.WriteBuffer(aValue, 1);
      finally
         f.Free;
      end;
   end;

begin
   BeginTest('a .TRW that cannot be imported stops the store and makes no log');

   (* Another version: byte 3 of the header's 'v1.7'. *)
   PrepareMigration(FIXTURE_SET);
   try
      Patch(3, Ord('6'));
      CheckNoLogIsMadeFrom('another version', 'v1.6');
   finally
      Restore;
   end;

   (* A damaged length: one byte past the last whole record. *)
   PrepareMigration(FIXTURE_SET);
   try
      Patch(TRW_RECORD_SIZE * 3, 0);
      with TFileStream.Create(FTrw, fmOpenReadWrite or fmShareDenyNone) do
         begin
         try
            Size := Size + 1;
         finally
            Free;
         end;
         end;
      CheckNoLogIsMadeFrom('a damaged length', 'left over');
   finally
      Restore;
   end;

   (* The reader accepts it and the import refuses it: the first record's
     contest byte, 265 bytes past the header. *)
   PrepareMigration(FIXTURE_SET);
   try
      Patch(TRW_RECORD_SIZE + 265, 250);
      CheckNoLogIsMadeFrom('a failed import', 'contest');
   finally
      Restore;
   end;
end;

procedure TLogStoreTests.TestAnEmptyOldLogIsANewContest;
var
   sizes: array[0..1] of Int64;
   i: integer;
begin
   BeginTest('an empty or header-only .TRW is a new contest');
   sizes[0] := 0;
   sizes[1] := TRW_RECORD_SIZE;
   for i := Low(sizes) to High(sizes) do
      begin
      PrepareMigration(FIXTURE_SET);
      try
         with TFileStream.Create(FTrw, fmOpenReadWrite or fmShareDenyNone) do
            begin
            try
               Size := sizes[i];
            finally
               Free;
            end;
            end;
         LogStoreForgetFailureForTests;
         CheckTrue(LogStoreEnsureOpen,
                   'a new log opens beside a .TRW of ' + IntToStr(sizes[i]) + ' bytes');
         CheckTrue(FileExists(FDb), 'and it is made');
      finally
         Restore;
      end;
      end;
end;

procedure TLogStoreTests.RunAllTests;
begin
   TestARefusedTrwMakesNoLog;
   TestAnEmptyOldLogIsANewContest;
   TestTheClearBackupNameRule;
   TestThePeriodicBackupNameRule;
   TestAPeriodicBackupGoesToTheFolderItIsGiven;
   TestAnAppendThatMigratesTheLogInsertsTheQSO;
   TestAnAppendAfterAnEarlierMigrationInsertsTheQSO;
   TestARewriteThatMigratesTheLogRewritesTheNewestQSO;
   TestABackupBeforeClearHoldsTheLogAndNeedsNoTrw;
   TestAnEmptyLogIsBackedUpBeforeClear;
   TestABackupFolderThatCannotBeMadeFailsTheBackup;
   TestTheGridReadsTheLogAfterABackup;
   TestAClearedLogIsEmptyOnDiskAfterClose;
   TestAClearIsCommittedBeforeTheLogIsClosed;
   TestADeletedQSOStaysDeletedAndIsNotExported;
   TestANewLogCapturesNoCredential;
   TestAQSOAfterAnotherConnectionCommitsIsLogged;
   TestALockedLogDegradesWithoutRaising;
   TestALockedLogAtOpenOffersReadOnly;
   TestALockedLogAtOpenHeadlessStandsDown;
   TestEditQSOKeepsAnExchangeWhoseSaveWasRefused;
   TestEditQSOSavesAnUntouchedImportUnchanged;
   TestEditQSOAnnouncesTheRescoredContact;
   TestARescoreThatFailsAnnouncesNothing;
   TestAFullDiskLeavesTheLogReadable;
   TestADamagedLogStillStandsTheStoreDown;
   TestAFreedDiskRecoversWithoutARestart;
   TestADeadConnectionIsReplacedByTheNextSave;
   TestAnAppendStoresTheContestsRule;
   TestAChangeWhoseCommitFailsIsNotReportedSaved;
   TestAStationCorrectionChangesOnlyOurStation;
   TestAStationCorrectionThatCannotCommitChangesNothing;
   TestSeveralValuesAreOneBackupAndOneTransaction;
   TestSeveralValuesWhoseCommitFailsChangeNothing;
   TestALiveEntryIsAllOrNothing;
   TestALiveQSONamesItsOperatorBeforeItIsWritten;
   TestAFullDiskRefusesTheWholeEntryAndTheRetryWritesOneSet;
   TestALockedLogRefusesTheWholeEntry;
   TestAQTCMarksItsQSOsWithNoTrw;
   TestAStoppedQTCMarksOnlyWhatWasSent;
   TestALeftoverTrwChangesNothingInTheMark;
   TestAQTCMarkIgnoresZeroAndCollidingIds;
   TestAQTCMarkThatCannotCommitIsReported;
   TestAnOperatorsEditIsOwedToTheServer;
end;

end.
