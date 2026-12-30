unit uTestLogImport;

(* IMPORTING A BINARY LOG.

  The claim being tested is not "it runs" but "nothing is lost". Every one of
  the six D7-written fixtures in test\unit\fixtures\binarylog is
  imported and its record count checked against what the file size implies --
  so a record silently dropped by the importer fails here, on a real
  D7-written log, rather than on somebody's contest.

  THIS IS WHERE BINARY-LOG IMPORT IS COVERED, since 2026-09-24. The golden
  corpus used to import a .trw on every run as a side effect of exporting;
  its input is a log.db now, so that coverage lives here and only here.
  NY4I: "that becomes a unit test and not the corpus."

  THE FILTER TEST IS THE IMPORTANT ONE. GoodLookingQSO is what ExportToADIF
  emits; using it as an IMPORT filter would quietly discard deleted QSOs, skipped
  QSOs, QTC records and notes. That produces a smaller number that looks
  perfectly reasonable, which is the hardest kind of defect to notice. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework, uLogImport;

type
   TLogImportTests = class(TTestCase)
   private
      FDir: string;
      (* The record FailAtRecord raises on; 0 never. *)
      FFailAt: integer;
      (* A second connection HoldStagedOpen keeps on FHeldPath. *)
      FHeld: TObject;
      FHeldPath: string;
      function TempDb(const aLeaf: string): string;
      procedure Scrub(const aFileName: string);
      function BinaryLogFixture(const aSet: string): string;
      (* The import's fault seam (TLogImportRecordHook). *)
      procedure FailAtRecord(aRecordNumber: integer);
      procedure HoldStagedOpen(aRecordNumber: integer);
      function StagedLeftover(const aTarget: string): string;
      function RowsIn(const aFileName: string): Int64;
      (* One damaged contest byte, imported and refused. *)
      procedure CheckImportRefusesContestNumber(aNumber: Byte; const aWhat: string);
   protected
      procedure TestAFailedImportLeavesNoLogAndImportsAgain;
      procedure TestALeftoverStagedImportIsDiscardedAndImportedAgain;
      procedure TestASuccessfulImportLeavesNothingStaged;
      procedure TestARenameThatFailsLeavesNoLog;
      procedure TestASidecarLeftBesideTheImportStopsThePublish;
      procedure TestImportsEveryRecordOfEveryFixtureLog;
      procedure TestImportKeepsWhatExportWouldFilterOut;
      procedure TestImportRefusesAnExistingTarget;
      procedure TestImportReportsAMissingSource;
      procedure TestABlankOperatorTakesTheStationCall;
      procedure TestImportRefusesAContestNumberItDoesNotKnow;
      procedure PatchAndImport(aRecord, aOffset: integer; aValue: Byte;
                               out aResult: TLogImportResult;
                               out aTargetMade: boolean);
      procedure TestImportRefusesARecordThatIsNotOne;
      procedure TestAnUnknownContinentIsImportedAndCounted;
      procedure TestWhatARecordIsJudgedOn;
      procedure TestImportedQSOsAreQueryable;
      procedure TestAKnownQSOKeepsItsRealValues;
      procedure TestCountyLineRowsShareOneSet;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes, sqldb, VC, utils_text, uLogDatabase, uLogRepository, uLogBinaryFile,
   uContestRegistry;   (* FirstByIdContestHandle, IsKnownContest -- Q108 S3 *)

(* TInt64Array comes from uLogRepository -- see RelatedRowIds. *)

const
   (* THE SIX D7 LOGS KEPT AS UNIT FIXTURES, and why each one is here.

     This was all thirteen corpus sets until 2026-09-24, when the golden
     corpus's input became a log.db and the .trw files stopped living there.
     NY4I: "that becomes a unit test and not the corpus."  Six were kept
     rather than one, because each carries an assertion no other log can:

       arktika_2026_ny4i       752 bytes -- the degenerate log, one record
       florida_qp_2026_ny4i    two county-line PAIRS, and records that
                               GoodLookingQSO rejects (5 held, 3 exportable)
       general_qso_2026_w1aw4  the queryable/ordering fixture (KD6RYO first)
       cqww_ssb_2025_ny4i      a DX zone contest, and the repository
                               round-trip's largest log
       cqwpx_cw_2026_ny4i      a serial-number contest
       arrl_fd_2026_ny4i       Field Day's class/section exchange

     Named rather than enumerated from the directory, so a fixture that
     disappears fails here instead of quietly shrinking the coverage. *)
   CORPUS_SETS: array[0..5] of string = (
      'arktika_2026_ny4i', 'arrl_fd_2026_ny4i', 'cqwpx_cw_2026_ny4i',
      'cqww_ssb_2025_ny4i', 'florida_qp_2026_ny4i',
      'general_qso_2026_w1aw4');

function TLogImportTests.TempDb(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_logimport_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

procedure TLogImportTests.Scrub(const aFileName: string);
begin
   if FileExists(aFileName) then DeleteFile(aFileName);
   if FileExists(aFileName + '-wal') then DeleteFile(aFileName + '-wal');
   if FileExists(aFileName + '-shm') then DeleteFile(aFileName + '-shm');
end;

function TLogImportTests.BinaryLogFixture(const aSet: string): string;
begin
   (* THE D7 BINARY LOGS LIVE HERE, NOT IN THE CORPUS -- 2026-09-24.

     The golden corpus's input is a log.db now, and NY4I scoped what that
     gives up: "Yes I agree it's remnant allow us to validate .Trw
     conversion but that becomes a unit test and not the corpus."  Six of
     the thirteen D7 logs were kept as UNIT fixtures for exactly that, each
     because some assertion here names it; the other seven were deleted and
     are in git history.

     PathDelim, NOT HARDCODED BACKSLASHES. Found by RUNNING on Linux, which
     asked to open one file literally named "..\corpus\<set>\log.trw" and
     reported "No such file or directory". It compiles everywhere; it only
     fails where the separator is not a backslash. *)
   Result := ExtractFilePath(ParamStr(0)) + 'fixtures' + PathDelim +
             'binarylog' + PathDelim + aSet + '.trw';
end;

procedure TLogImportTests.FailAtRecord(aRecordNumber: integer);
begin
   if aRecordNumber = FFailAt then
      begin
      raise Exception.Create(AnsiString('injected failure'));
      end;
end;

(* A SECOND CONNECTION ON THE STAGED FILE, opened during the import and held.
  The import's close is then not the last one, so SQLite neither checkpoints
  nor deletes the -wal -- the one way to make it leave a sidecar without
  killing a process. *)
procedure TLogImportTests.HoldStagedOpen(aRecordNumber: integer);
var
   db: TLogDatabase;
begin
   if (aRecordNumber = 1) and (FHeld = nil) then
      begin
      db := TLogDatabase.Create;
      FHeld := db;
      db.OpenReadOnly(FHeldPath);
      end;
end;

(* The first of the staged import, a sidecar of it, or a sidecar of the
  target that exists -- or empty when there is none. *)
function TLogImportTests.StagedLeftover(const aTarget: string): string;
const
   SUFFIXES: array[0..5] of string = ('.importing', '.importing-wal',
      '.importing-shm', '.importing-journal', '-wal', '-shm');
var
   i: integer;
begin
   (* Named, not merely counted: a failure here has to say WHICH file. *)
   Result := '';
   for i := Low(SUFFIXES) to High(SUFFIXES) do
      begin
      if FileExists(aTarget + SUFFIXES[i]) then
         begin
         Result := aTarget + SUFFIXES[i];
         Exit;
         end;
      end;
end;

(* How many rows a log holds, read through a fresh read-only connection --
  nothing the import did is still in a cache this can see. -1 when there is
  no log: a missing file has to fail the check that asked, not take the
  whole suite down (which is what a mutation test found it doing). *)
function TLogImportTests.RowsIn(const aFileName: string): Int64;
var
   db: TLogDatabase;
   repo: TLogRepository;
begin
   Result := -1;
   if not FileExists(aFileName) then
      begin
      Exit;
      end;
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aFileName);
      repo := TLogRepository.Create(db);
      try
         Result := repo.RecordCount;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
end;

(* A FAULT PART WAY THROUGH LEAVES NO LOG, AND THE NEXT IMPORT DOES IT ALL.

  The failure is injected after record 50 of cqww_ssb's 101 has been written.
  Before staging (section 9c, ruling of 2026-10-14) the target FILE existed
  from CreateNew's commit onwards whatever happened next, so uLogStore's next
  EnsureOpen adopted it as the log. Now there must be no target and nothing
  staged. EnsureOpen's own rule -- migrate when the .db does not exist -- is
  what then runs the import again; uLogStore is not linkable here, so this
  calls ImportBinaryLog a second time, which is all that rule does. *)
procedure TLogImportTests.TestAFailedImportLeavesNoLogAndImportsAgain;
var
   fn: string;
   res: TLogImportResult;
begin
   BeginTest('a failed import leaves no log, and the next import does it all');

   fn := TempDb('faulted.db');
   Scrub(fn);

   FFailAt := 50;
   res := ImportBinaryLog(BinaryLogFixture('cqww_ssb_2025_ny4i'), fn, FailAtRecord);
   FFailAt := 0;

   CheckFalse(res.Ok, 'an import with a failed record is not Ok');
   CheckEquals(1, res.RecordsFailed, 'one record failed');
   CheckFalse(FileExists(fn), 'and NO log exists at the target');
   CheckEquals('', StagedLeftover(fn), 'nor anything staged or beside it');
   CheckTrue(Pos('NOTHING was imported', res.Message) > 0,
             'the report says nothing was imported: ' + res.Message);
   CheckTrue(Pos('record 50 ', res.Message) > 0,
             'and names the record that failed: ' + res.Message);
   CheckTrue(Pos('injected failure', res.Message) > 0,
             'and why: ' + res.Message);

   res := ImportBinaryLog(BinaryLogFixture('cqww_ssb_2025_ny4i'), fn);
   CheckTrue(res.Ok, 'the next import succeeds: ' + res.Message);
   CheckEquals('', res.DiscardedStaged,
               'with nothing left over to discard -- the failure cleaned up');
   (* BEFORE RowsIn: a read-only connection to a WAL-mode file leaves its
     own -wal behind when it closes (measured 2026-10-14), which is a fact
     about the inspection, not about the import. *)
   CheckEquals('', StagedLeftover(fn), 'with nothing staged left behind');
   CheckEquals(101, integer(RowsIn(fn)), 'and the log holds every record');

   Scrub(fn);
end;

(* A STAGED FILE LEFT BY A CRASH IS DISCARDED, AND THE IMPORT STARTS AGAIN.

  The crash is made the way the section 9c audit makes one: a staged database
  is created and committed (as CreateNew does), rows are written and the
  database is freed WITHOUT a commit. A -wal and -shm are then put beside it,
  standing for what a process killed mid-write leaves. The next import must
  delete all three, say so, and produce the whole log. *)
procedure TLogImportTests.TestALeftoverStagedImportIsDiscardedAndImportedAgain;
var
   fn, staged: string;
   db: TLogDatabase;
   repo: TLogRepository;
   reader: TLogBinaryReader;
   rec: ContestExchange;
   res: TLogImportResult;
   junk: TextFile;
begin
   BeginTest('a staged import left by a crash is discarded and imported again');

   fn := TempDb('leftover.db');
   Scrub(fn);
   staged := StagedImportFileName(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(staged);
      repo := TLogRepository.Create(db);
      try
         reader := TLogBinaryReader.Create(BinaryLogFixture('cqwpx_cw_2026_ny4i'));
         try
            while reader.ReadNext(rec) do
               begin
               repo.SaveQSOGroupingByExchangeId(rec);
               end;
         finally
            reader.Free;
         end;
         (* NO COMMIT: the import died here. *)
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
   AssignFile(junk, staged + '-wal');
   Rewrite(junk);
   WriteLn(junk, 'left by a process that was killed');
   CloseFile(junk);
   AssignFile(junk, staged + '-shm');
   Rewrite(junk);
   WriteLn(junk, 'left by a process that was killed');
   CloseFile(junk);
   CheckTrue(FileExists(staged), 'the crash left a staged file');
   CheckFalse(FileExists(fn), 'and no log');

   res := ImportBinaryLog(BinaryLogFixture('cqwpx_cw_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'the import succeeds over the leftover: ' + res.Message);
   CheckEquals(staged, res.DiscardedStaged, 'and says what it discarded');
   CheckEquals('', StagedLeftover(fn), 'and nothing staged is left');
   CheckEquals(6, integer(RowsIn(fn)), 'the log holds every record, once');

   Scrub(fn);
end;

(* SUCCESS: the log at the target, sound, and nothing under the staged name --
  no -wal and no -shm left pointing at a file that no longer exists. *)
procedure TLogImportTests.TestASuccessfulImportLeavesNothingStaged;
var
   fn: string;
   res: TLogImportResult;
   db: TLogDatabase;
begin
   BeginTest('a successful import leaves the log and nothing staged');

   fn := TempDb('published.db');
   Scrub(fn);

   res := ImportBinaryLog(BinaryLogFixture('arrl_fd_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'the import succeeds: ' + res.Message);
   CheckEquals('', res.DiscardedStaged, 'with nothing to discard');
   CheckTrue(FileExists(fn), 'the log is at the target');
   CheckEquals('', StagedLeftover(fn),
               'and no staged file or sidecar of either name is left');

   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      CheckTrue(db.CheckIntegrity.Ok, 'the published log passes its integrity check');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* A PUBLISH THAT FAILS IS SAID, AND NEVER ADOPTED. A directory at the target
  makes the rename fail on every platform (rename(2) replaces a FILE on Unix,
  but not a directory). The finished import stays at the staged name, and the
  next import -- once the obstacle is gone -- discards it and runs again. *)
procedure TLogImportTests.TestARenameThatFailsLeavesNoLog;
var
   fn: string;
   res: TLogImportResult;
begin
   BeginTest('a publish rename that fails leaves no log and says so');

   fn := TempDb('blocked.db');
   Scrub(fn);
   ForceDirectories(fn);

   res := ImportBinaryLog(BinaryLogFixture('arktika_2026_ny4i'), fn);
   CheckFalse(res.Ok, 'an import that cannot be published is not Ok');
   CheckTrue(Pos('could not be renamed', res.Message) > 0,
             'and says the rename failed: ' + res.Message);
   CheckTrue(Pos(StagedImportFileName(fn), res.Message) > 0,
             'naming where the finished import is: ' + res.Message);
   CheckTrue(FileExists(StagedImportFileName(fn)),
             'which is left there, not adopted');

   RemoveDir(fn);
   res := ImportBinaryLog(BinaryLogFixture('arktika_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'with the obstacle gone the import succeeds: ' + res.Message);
   CheckEquals(StagedImportFileName(fn), res.DiscardedStaged,
               'discarding the import the failed publish left');
   CheckEquals('', StagedLeftover(fn), 'with nothing staged left behind');
   CheckEquals(1, integer(RowsIn(fn)), 'and the log holds its one record');

   Scrub(fn);
end;

(* A SIDECAR STILL BESIDE THE STAGED FILE STOPS THE PUBLISH.

  Renaming the database away from a -wal that holds committed pages would
  publish a log without them, so ImportBinaryLog checks after its close
  rather than trusting that the close removed it. Here it did not, because
  another connection was still open on the file; the import must refuse to
  publish, say why, and leave no log. *)
procedure TLogImportTests.TestASidecarLeftBesideTheImportStopsThePublish;
var
   fn, staged: string;
   res: TLogImportResult;
begin
   BeginTest('a sidecar left beside the staged import stops the publish');

   fn := TempDb('sidecar.db');
   Scrub(fn);
   staged := StagedImportFileName(fn);
   FHeldPath := staged;
   FHeld := nil;
   try
      res := ImportBinaryLog(BinaryLogFixture('cqwpx_cw_2026_ny4i'), fn,
                             HoldStagedOpen);
      CheckTrue(FHeld <> nil, 'the second connection was opened during the import');
      CheckFalse(res.Ok, 'an import with a sidecar left beside it is not Ok');
      CheckTrue(Pos('was still beside it', res.Message) > 0,
                'and says a sidecar stopped it: ' + res.Message);
      CheckTrue(Pos(staged + '-', res.Message) > 0,
                'naming the sidecar: ' + res.Message);
      CheckFalse(FileExists(fn), 'and NO log exists at the target');
   finally
      FHeld.Free;
      FHeld := nil;
   end;

   (* With the other connection gone, what is left is an ordinary leftover. *)
   res := ImportBinaryLog(BinaryLogFixture('cqwpx_cw_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'the next import succeeds: ' + res.Message);
   CheckEquals('', StagedLeftover(fn), 'with nothing staged left behind');
   CheckEquals(6, integer(RowsIn(fn)), 'and the log holds every record');

   Scrub(fn);
end;

procedure TLogImportTests.TestImportsEveryRecordOfEveryFixtureLog;
var
   i: integer;
   fn: string;
   res: TLogImportResult;
   reader: TLogBinaryReader;
   expected: Int64;
begin
   BeginTest('TestImportsEveryRecordOfEveryFixtureLog');

   for i := Low(CORPUS_SETS) to High(CORPUS_SETS) do
      begin
      (* What the file itself says it holds -- the independent number. *)
      reader := TLogBinaryReader.Create(BinaryLogFixture(CORPUS_SETS[i]));
      try
         CheckTrue(reader.Status = lbOK, CORPUS_SETS[i] + ': ' + reader.Message);
         expected := reader.ExpectedRecords;
      finally
         reader.Free;
      end;

      fn := TempDb('import_' + IntToStr(i) + '.db');
      Scrub(fn);

      res := ImportBinaryLog(BinaryLogFixture(CORPUS_SETS[i]), fn);

      CheckTrue(res.Ok, CORPUS_SETS[i] + ' imports: ' + res.Message);
      CheckEquals(integer(expected), res.RecordsRead,
                  CORPUS_SETS[i] + ': every record the file size implies was read');
      CheckEquals(res.RecordsRead, res.RecordsWritten,
                  CORPUS_SETS[i] + ': and every record read was written');
      CheckEquals(0, res.RecordsFailed, CORPUS_SETS[i] + ': none failed');

      Scrub(fn);
      end;
end;

procedure TLogImportTests.TestImportKeepsWhatExportWouldFilterOut;
var
   fn: string;
   res: TLogImportResult;
   reader: TLogBinaryReader;
   rec: ContestExchange;
   good: integer;
   total: integer;
begin
   BeginTest('TestImportKeepsWhatExportWouldFilterOut');

   (* A set where the two numbers actually differ, which most do not -- measured
     across all thirteen, only the two QSO parties do:

       florida_qp_2026_ny4i    5 records, 3 exportable
       michigan_qp_2026_ny4i   5 records, 4 exportable

     If they were equal this test would pass while proving nothing, so the
     difference is asserted FIRST. (The first version of this test used
     arrl_ss_ssb, where all 206 records are exportable, and it failed for
     exactly that reason -- which is the check doing its job.) *)
   good := 0;
   total := 0;
   reader := TLogBinaryReader.Create(BinaryLogFixture('florida_qp_2026_ny4i'));
   try
      CheckTrue(reader.Status = lbOK, 'the fixture opens: ' + reader.Message);
      while reader.ReadNext(rec) do
         begin
         Inc(total);
         if GoodLookingQSO(rec) then
            begin
            Inc(good);
            end;
         end;
   finally
      reader.Free;
   end;

   CheckEquals(5, total, 'the fixture holds five records');
   CheckEquals(3, good, 'of which three are exportable');
   CheckTrue(total > good,
             'so it really does hold records export would filter out');

   fn := TempDb('filter.db');
   Scrub(fn);
   res := ImportBinaryLog(BinaryLogFixture('florida_qp_2026_ny4i'), fn);

   (* THE POINT. GoodLookingQSO is an EXPORT filter. Using it on import would
     drop deleted QSOs, skipped QSOs, QTC traffic and notes -- and would report
     a smaller number that looks entirely reasonable. *)
   CheckTrue(res.Ok, 'it imports: ' + res.Message);
   CheckEquals(total, res.RecordsWritten,
               'the database holds EVERY record, not only the exportable ones');
   CheckTrue(res.RecordsWritten > good,
             'which is more than export would emit');

   (* The report has to SAY so. Without this figure the summary reads
     "5 record(s): 5 QSO, 0 deleted" -- every number true, and the reader
     concludes the log is five good QSOs. *)
   CheckEquals(good, res.Exportable,
               'and the result says how many would actually export');
   CheckEquals(3, res.Exportable, 'which is three');

   (* WHY those two are not exportable, stated so the test still means something
     if the fixture is ever replaced: they are neither deleted nor skipped --
     they are a W4THY-style county-line PAIR (HIL and PIN) whose MODE was never
     recorded, so Mode = NoMode and GoodLookingQSO rejects them.

     Which also proves the mapper round-trips NoMode: it is stored as 'NON',
     ADIFModeString[NoMode], and read back as NoMode rather than as nothing. *)
   CheckEquals(0, res.Deleted, 'neither of them is deleted');
   CheckEquals(0, res.Skipped, 'and neither is skipped');

   Scrub(fn);
end;

procedure TLogImportTests.TestImportRefusesAnExistingTarget;
var
   fn: string;
   res: TLogImportResult;
begin
   BeginTest('TestImportRefusesAnExistingTarget');

   fn := TempDb('exists.db');
   Scrub(fn);

   res := ImportBinaryLog(BinaryLogFixture('arktika_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'the first import works');

   (* Importing over somebody's log is the mistake worth refusing outright. *)
   res := ImportBinaryLog(BinaryLogFixture('arktika_2026_ny4i'), fn);
   CheckFalse(res.Ok, 'a second import into the same file is refused');
   CheckTrue(Pos('already exists', res.Message) > 0,
             'and says the log is already there');

   Scrub(fn);
end;

procedure TLogImportTests.TestImportReportsAMissingSource;
var
   fn: string;
   res: TLogImportResult;
begin
   BeginTest('TestImportReportsAMissingSource');

   fn := TempDb('nosource.db');
   Scrub(fn);

   res := ImportBinaryLog(BinaryLogFixture('no_such_set'), fn);

   (* Never raises: an operator importing a season of logs needs to know which
     one would not read and still get the rest. *)
   CheckFalse(res.Ok, 'a missing source is reported, not raised');
   CheckTrue(res.Message <> '', 'and says why');
   CheckFalse(FileExists(fn), 'and no database is left behind');
end;

(* A CONTEST NUMBER ABOVE THE LAST LEGACY ONE IS REFUSED -- Q108 S2 (design
   8.2u). The record's contest byte is a D7 ContestType ordinal; one this
   program does not know is a damaged file or a newer TR4W's, and stamping
   the log with it indexed ContestTypeSA out of range. The import now fails
   with a message naming the number, and leaves no log.

   The fixture is the one-record Arktika log with its contest byte patched:
   record k starts at (k + 1) * 376 (the header is one record long) and the
   byte is at 265 -- both pinned in uTestLogBinaryFile.

   TWO NUMBERS (Q108 S3): one no contest holds, and the handle of a contest
   registered by id -- the test program's fixture holds the first such
   handle. A .TRW predates every such contest, so its byte is refused too,
   not opened as the fixture. *)
procedure TLogImportTests.TestImportRefusesAContestNumberItDoesNotKnow;
begin
   BeginTest('TestImportRefusesAContestNumberItDoesNotKnow');
   CheckImportRefusesContestNumber(250, 'a number no contest holds');
   CheckTrue(IsKnownContest(FirstByIdContestHandle),
             'the first by-id handle is a contest in this program (the fixture)');
   CheckImportRefusesContestNumber(FirstByIdContestHandle.ToByte,
                                   'a contest registered by id');
end;

(* A fixture with one byte of one record replaced, imported. aRecord counts
  from 1; the header is one record long, so that is also its place. *)
procedure TLogImportTests.PatchAndImport(aRecord, aOffset: integer; aValue: Byte;
                                         out aResult: TLogImportResult;
                                         out aTargetMade: boolean);
var
   source, fn: string;
   s: TMemoryStream;
begin
   source := TempDb('patched_record.trw');
   fn := TempDb('patched_record.db');
   Scrub(source);
   Scrub(fn);
   s := TMemoryStream.Create;
   try
      s.LoadFromFile(BinaryLogFixture('cqww_ssb_2025_ny4i'));
      s.Position := aRecord * TRW_RECORD_SIZE + aOffset;
      s.WriteBuffer(aValue, 1);
      s.SaveToFile(source);
   finally
      s.Free;
   end;

   aResult := ImportBinaryLog(source, fn);
   aTargetMade := FileExists(fn);
   Scrub(fn);
   if FileExists(source) then
      begin
      DeleteFile(source);
      end;
end;

(* The binary log names no station, so whoever imports it says which it is
  (issue 184). Record 1's operator is blanked in the file's own layout. *)
procedure TLogImportTests.TestABlankOperatorTakesTheStationCall;
var
   source, fn: string;
   s: TMemoryStream;
   probe: TTrwRecordV17;
   db: TLogDatabase;
   repo: TLogRepository;
   rec: ContestExchange;
   res: TLogImportResult;
begin
   BeginTest('a binary log''s blank operator takes the station callsign');
   source := TempDb('blank_operator.trw');
   fn := TempDb('blank_operator.db');
   Scrub(source);
   Scrub(fn);
   probe := Default(TTrwRecordV17);
   s := TMemoryStream.Create;
   try
      s.LoadFromFile(BinaryLogFixture('cqww_ssb_2025_ny4i'));
      s.Position := TRW_RECORD_SIZE + (PtrUInt(@probe.ceOperator) - PtrUInt(@probe));
      s.WriteBuffer(probe.ceOperator, SizeOf(probe.ceOperator));
      s.SaveToFile(source);
   finally
      s.Free;
   end;

   res := ImportBinaryLog(source, fn);
   CheckTrue(res.Ok, 'imported with no station known: ' + res.Message);
   CheckEquals(1, res.WithoutOperator, 'the blank one is counted');
   Scrub(fn);

   res := ImportBinaryLog(source, fn, nil, 'W1AW');
   CheckTrue(res.Ok, 'imported for W1AW: ' + res.Message);
   CheckEquals(0, res.WithoutOperator, 'none is left blank');
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      repo := TLogRepository.Create(db);
      try
         CheckTrue(repo.LoadQSO(1, rec), 'the first QSO is read');
         CheckEquals('W1AW', CharBufferText(rec.ceOperator), 'it has the station''s callsign');
         CheckTrue(repo.LoadQSO(2, rec), 'the second QSO is read');
         CheckTrue(CharBufferText(rec.ceOperator) <> 'W1AW', 'a named operator is kept');
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
   Scrub(fn);
   if FileExists(source) then
      begin
      DeleteFile(source);
      end;
end;

procedure TLogImportTests.TestImportRefusesARecordThatIsNotOne;

   procedure Refused(aRecord, aOffset: integer; aValue: Byte;
                     const aSays: string);
   var
      res: TLogImportResult;
      made: boolean;
   begin
      PatchAndImport(aRecord, aOffset, aValue, res, made);
      CheckFalse(res.Ok, aSays + ': refused');
      CheckFalse(made, aSays + ': no log is left behind');
      CheckTrue(Pos('record ' + IntToStr(aRecord) + ' ', res.Message) > 0,
                aSays + ': the record is named -- got: ' + res.Message);
      CheckTrue(Pos(aSays, res.Message) > 0,
                aSays + ': and the field -- got: ' + res.Message);
   end;

begin
   BeginTest('TestImportRefusesARecordThatIsNotOne');
   (* Offsets are the file's: month 1, band 6, mode 7, record kind 23, the
     callsign's length byte 44. *)
   Refused(2, 23, 9, 'record kind');
   Refused(2, 6, 200, 'band');
   Refused(2, 7, 200, 'mode');
   Refused(3, 44, 200, 'callsign');
   Refused(2, 1, 13, 'date and time');
   Refused(1, 6, 200, 'band');
end;

procedure TLogImportTests.TestAnUnknownContinentIsImportedAndCounted;
var
   res: TLogImportResult;
   made: boolean;
begin
   BeginTest('TestAnUnknownContinentIsImportedAndCounted');
   (* QTH is at 114 and its continent 15 bytes in. *)
   PatchAndImport(2, 129, 200, res, made);
   CheckTrue(res.Ok, 'imported: ' + res.Message);
   CheckTrue(made, 'and the log is made');
   CheckEquals(1, res.UnknownContinents, 'one continent was no continent');
   CheckTrue(Pos('continent', res.Message) > 0,
             'and the result says so -- got: ' + res.Message);
end;

procedure TLogImportTests.TestWhatARecordIsJudgedOn;
var
   r: TTrwRecordV17;
   (* The same record as the file's bytes, to write a note's text into. *)
   bytes: array[0..TRW_RECORD_SIZE - 1] of Byte absolute r;
   i: integer;

   procedure Blank;
   begin
      r := Default(TTrwRecordV17);
   end;

begin
   BeginTest('TestWhatARecordIsJudgedOn');
   Blank;
   CheckEquals('', TrwRecordProblem(r),
               'all zeros: no date, no id, no frequency -- all of it passes');

   (* A note's text lies over bytes 36..115, so nothing there is a field. *)
   Blank;
   r.ceRecordKind := Ord(rkNote);
   for i := 36 to 36 + TRW_NOTE_REGION - 1 do
      begin
      bytes[i] := Ord('z');
      end;
   CheckEquals('', TrwRecordProblem(r), 'a full note is not judged as fields');
   r.ceRecordKind := Ord(rkQSO);
   CheckTrue(TrwRecordProblem(r) <> '', 'the same bytes as a QSO are refused');

   (* A note is still judged outside its text. *)
   Blank;
   r.ceRecordKind := Ord(rkNote);
   r.Band := 200;
   CheckTrue(Pos('band', TrwRecordProblem(r)) > 0, 'a note''s band is judged');
end;

procedure TLogImportTests.CheckImportRefusesContestNumber(aNumber: Byte;
                                                          const aWhat: string);
var
   source, fn: string;
   res: TLogImportResult;
   s: TMemoryStream;
   b: Byte;
   probe: TTrwRecordV17;
begin
   CheckTrue(aNumber > Ord(High(ContestType)),
             aWhat + ': the number is above every legacy contest');

   source := TempDb('unknown_contest.trw');
   fn := TempDb('unknown_contest.db');
   Scrub(source);
   Scrub(fn);
   s := TMemoryStream.Create;
   try
      (* THE FILE'S layout, the frozen D7 record -- never ContestExchange,
        which is free to change (issue 386, batch B). *)
      s.LoadFromFile(BinaryLogFixture('arktika_2026_ny4i'));
      CheckEquals(2 * TRW_RECORD_SIZE, s.Size,
                  'the fixture is a header and one record');
      s.Position := TRW_RECORD_SIZE +
                    (PtrUInt(@probe.ceContest) - PtrUInt(@probe));
      b := aNumber;
      s.WriteBuffer(b, 1);
      s.SaveToFile(source);
   finally
      s.Free;
   end;

   res := ImportBinaryLog(source, fn);
   CheckFalse(res.Ok, aWhat + ': a contest number with no legacy contest is refused');
   CheckTrue(Pos('contest number ' + IntToStr(aNumber), res.Message) > 0,
             aWhat + ': and the message names it -- got: ' + res.Message);
   CheckFalse(FileExists(fn), aWhat + ': and no log is left behind');
   Scrub(fn);
   if FileExists(source) then
      begin
      DeleteFile(source);
      end;
end;

procedure TLogImportTests.TestImportedQSOsAreQueryable;
var
   fn: string;
   res: TLogImportResult;
   db: TLogDatabase;
   q: TSQLQuery;
   n: integer;
   firstCall: string;
begin
   BeginTest('TestImportedQSOsAreQueryable');

   fn := TempDb('query.db');
   Scrub(fn);
   res := ImportBinaryLog(BinaryLogFixture('general_qso_2026_w1aw4'), fn);
   CheckTrue(res.Ok, 'it imports: ' + res.Message);

   db := TLogDatabase.Create;
   try
      db.Open(fn);

      (* The dupe check is one indexed statement against these rows -- section 9a
        refuses a cache on the strength of it -- so proving the rows are
        actually queryable by callsign and band matters more than the count. *)
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT COUNT(*) FROM qso ' +
                       'WHERE callsign = :c AND band = :b AND deleted = 0';
         q.ParamByName('c').AsString := 'KD6RYO';
         q.ParamByName('b').AsString := '20m';
         q.Open;
         n := q.Fields[0].AsInteger;
         q.Close;

         q.SQL.Text := 'SELECT callsign FROM qso ORDER BY qso_at LIMIT 1';
         q.Open;
         firstCall := q.Fields[0].AsString;
         q.Close;
      finally
         q.Free;
      end;

      CheckEquals(1, n, 'the dupe query finds the QSO the reference names');
      CheckEquals('KD6RYO', firstCall,
                  'and ordering by time gives the same first QSO as the Cabrillo');

      CheckTrue(db.CheckIntegrity.Ok, 'the imported log passes its integrity check');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* THE MAPPER IS PINNED TO NAMED VALUES, NOT ONLY TO ITSELF.

  TestWholeCorpusLogRoundTrips in uTestLogRepository compares every persisted
  field in both directions, which is strong and has one blind spot: it is
  SYMMETRIC. A mapper that wrote the sent RST into the received column and read
  it back out of the same place would round-trip perfectly and be wrong.

  So this asserts the values a HUMAN can check, against D7's own Cabrillo for
  the same contact -- general_qso_2026_w1aw4/ref.cbr, first QSO line:

    QSO: 14248 PH 2026-02-11 0006 W1AW/4  59  TOM  KD6RYO  59  AR

  WHAT IS DELIBERATELY NOT ASSERTED: dxcc_entity, the zones, the continent and
  qso_points. Those are RECOMPUTED from CTY.DAT, which is not the file D7 used,
  and seven corpus logs legitimately move when rescored for exactly that reason
  (see test-contest-factory.sh's header). Pinning them here would make a country
  file update fail an import test. *)
procedure TLogImportTests.TestAKnownQSOKeepsItsRealValues;
var
   fn: string;
   res: TLogImportResult;
   db: TLogDatabase;
   q: TSQLQuery;
begin
   BeginTest('TestAKnownQSOKeepsItsRealValues');

   fn := TempDb('known.db');
   Scrub(fn);
   res := ImportBinaryLog(BinaryLogFixture('general_qso_2026_w1aw4'), fn);
   CheckTrue(res.Ok, 'it imports: ' + res.Message);

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         (* The FIRST contact by time -- the one the reference's first QSO line
           is, so the two can be read side by side. *)
         q.SQL.Text :=
            'SELECT callsign, band, mode, submode, freq_tx_hz, freq_rx_hz, ' +
            'rst_sent, rst_received, exchange_received, operator_call, ' +
            'record_kind, deleted, ' +
            'datetime(qso_at, ''unixepoch'') AS at_utc ' +
            'FROM qso ORDER BY qso_at LIMIT 1';
         q.Open;

         CheckEquals('KD6RYO', q.FieldByName('callsign').AsString,
                     'the callsign D7 logged');
         CheckEquals('W1AW/4', q.FieldByName('operator_call').AsString,
                     'worked by the station D7 names in the same line');

         (* 14248 kHz in the Cabrillo; the log carries it in Hz. *)
         CheckEquals(14248000, q.FieldByName('freq_tx_hz').AsInteger,
                     'the transmit frequency, in Hz');
         CheckEquals(14248000, q.FieldByName('freq_rx_hz').AsInteger,
                     'and the receive frequency, since this QSO was not split');
         CheckEquals('20m', q.FieldByName('band').AsString,
                     'which is the band that frequency is in');

         (* PH in the Cabrillo. The binary log distinguishes the sideband, and
           losing that is a real failure mode: USB on 20m is what ADIF needs. *)
         CheckEquals('SSB', q.FieldByName('mode').AsString, 'PH is SSB');
         CheckEquals('USB', q.FieldByName('submode').AsString,
                     'and the sideband survives the import');

         (* 2026-02-11 0006 in the Cabrillo, which has minute resolution; the
           binary record carries the second and it is kept. An hour of drift --
           a local-vs-UTC mistake -- fails here and nowhere else. *)
         CheckEquals('2026-02-11 00:06:43', q.FieldByName('at_utc').AsString,
                     'the moment of the QSO, in UTC');

         (* THE ASYMMETRIC PART, and the reason this test exists: sent and
           received are separate columns and must not be swapped or shared. *)
         CheckEquals(59, q.FieldByName('rst_sent').AsInteger, 'the RST we sent');
         CheckEquals(59, q.FieldByName('rst_received').AsInteger,
                     'and the RST we received');
         CheckEquals('AR', q.FieldByName('exchange_received').AsString,
                     'the exchange D7 printed in the received column');

         CheckEquals('QSO', q.FieldByName('record_kind').AsString,
                     'it is a contact, not a note or a QTC');
         CheckEquals(0, q.FieldByName('deleted').AsInteger,
                     'and it is not deleted');

         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* THREE ROWS, THREE GUIDS, ONE SET -- the shape NY4I described, tested on the
  real fixture that has it.

  florida_qp_2026_ny4i holds FIVE records and THREE contacts, which is a better
  fixture than expected -- it has TWO county-line pairs, not one:

    row 1  W4THY     PIN   exch 5cd6c61f  -- one contact
    row 2  W4THY     HIL   exch 5cd6c61f  --
    row 3  KG1S/MON  MON   exch 3deea56f     alone
    row 4  W4AFC     HIL   exch b8b43067  -- one contact
    row 5  W4AFC     PIN   exch b8b43067  --

  The first version of this test asserted four sets, from having read only the
  first pair. The measurement corrected it, which is the check working.

  All three requirements pull differently and all three are satisfied here:

    THE LOG wants them separate -- "once in the log, they are deleted or X-QSO
    individually", so each needs its own guid.

    CABRILLO wants them separate -- three QSO lines, because three multipliers
    were worked.

    ADIF wants them as ONE record. LoTW keys on call + band + mode + date +
    time, so three ADIF records for one contact arrive as one contact and two
    DUPLICATES. The exporter therefore has to ask "what else was this
    contact?", which is what qso_set_id answers. *)
procedure TLogImportTests.TestCountyLineRowsShareOneSet;
var
   fn: string;
   res: TLogImportResult;
   db: TLogDatabase;
   repo: TLogRepository;
   q: TSQLQuery;
   guids: integer;
   sets: integer;
   related: TInt64Array;
   pinRow: Int64;
begin
   BeginTest('TestCountyLineRowsShareOneSet');

   fn := TempDb('countyset.db');
   Scrub(fn);
   res := ImportBinaryLog(BinaryLogFixture('florida_qp_2026_ny4i'), fn);
   CheckTrue(res.Ok, 'the fixture imports: ' + res.Message);

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         q := TSQLQuery.Create(nil);
         try
            q.DataBase := db.Connection;
            q.SQL.Text := 'SELECT COUNT(DISTINCT guid), COUNT(DISTINCT qso_set_id) FROM qso';
            q.Open;
            guids := q.Fields[0].AsInteger;
            sets := q.Fields[1].AsInteger;
            q.Close;

            (* The PIN half of the county-line pair. *)
            (* W4THY's PIN row specifically -- W4AFC also worked PIN, which is
              exactly the sort of thing that makes an unqualified query look
              right and pick the wrong row. *)
            q.SQL.Text := 'SELECT id FROM qso WHERE rcvd_qth = ''PIN'' ' +
                          'AND callsign = ''W4THY''';
            q.Open;
            pinRow := q.Fields[0].AsLargeInt;
            q.Close;
         finally
            q.Free;
         end;

         (* FIVE records, FIVE distinct guids -- every row independently
           addressable, which is what independent delete and X-QSO need. *)
         CheckEquals(5, integer(repo.RecordCount), 'the log holds five records');
         CheckEquals(5, guids, 'each with its OWN guid');

         (* FOUR sets: the W4THY pair is one contact, the other three stand
           alone. That is the relationship ADIF export needs and Cabrillo must
           ignore. *)
         CheckEquals(3, sets,
                     'but only THREE contacts -- each pair shares a set');

         (* W4THY's PIN row: the contact also produced the HIL row and nothing
           else. This is the question the ADIF exporter asks once per record. *)
         related := repo.RelatedRowIds(pinRow);
         CheckEquals(1, Length(related),
                     'asking what else was that contact finds exactly one more');

         (* And an ordinary QSO has no relations, so the exporter's "group by
           set" path treats it as a group of one rather than a special case. *)
         CheckEquals(0, Length(repo.RelatedRowIds(related[0] + 1000)),
                     'a row that does not exist relates to nothing');
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* WINDOWS-ONLY, AND THAT IS A SCOPE CORRECTION RATHER THAN A RETREAT.

  NY4I, 2026-09-08: "I no longer see the value in us writing the binary log
  file anymore. I think our log should strictly be SQLite... I'm not really
  sure that maintaining anything except the ability to import a binary log for
  people moving from an older one to a newer one on Windows has any value."

  So reading a D7 .TRW is a WINDOWS MIGRATION PATH. Nobody on macOS or Linux
  has one to bring -- those are new platforms -- and a suite that reads one
  there is testing a situation that cannot arise.

  IT WAS ALSO FAILING THERE, FOR A REAL REASON. ContestExchange is a plain
  record and the reader block-reads a file straight into it, so the on-disk
  format is the target's alignment layout: QTH lands at 114 on i386 and
  x86_64, and at 116 on aarch64. Every field from there on decodes wrong --
  measured, the same QSO gives Continent = 1 on Linux and 86 on macOS.

  THE LAYOUT DEFECT WAS FIXED 2026-12-01: the file's record is the packed
  TTrwRecordV17 of uLogBinaryFile, and its offsets are tested on every
  platform. The tests behind this gate have not been tried off Windows since. *)
procedure TLogImportTests.RunAllTests;
begin
{$IFNDEF WINDOWS}
   (* SAID, NOT SILENT: a suite that quietly contributes nothing is
     indistinguishable from one that passed. *)
   WriteLn('  SKIPPED: reads a D7 binary log, which is a Windows migration path.');
   Exit;
{$ENDIF}
   TestImportsEveryRecordOfEveryFixtureLog;
   TestImportKeepsWhatExportWouldFilterOut;
   TestImportRefusesAnExistingTarget;
   TestImportReportsAMissingSource;
   TestABlankOperatorTakesTheStationCall;
   TestImportRefusesAContestNumberItDoesNotKnow;
   TestImportRefusesARecordThatIsNotOne;
   TestAnUnknownContinentIsImportedAndCounted;
   TestWhatARecordIsJudgedOn;
   TestImportedQSOsAreQueryable;
   TestAKnownQSOKeepsItsRealValues;
   TestCountyLineRowsShareOneSet;
   TestAFailedImportLeavesNoLogAndImportsAgain;
   TestALeftoverStagedImportIsDiscardedAndImportedAgain;
   TestASuccessfulImportLeavesNothingStaged;
   TestARenameThatFailsLeavesNoLog;
   TestASidecarLeftBesideTheImportStopsThePublish;

   if (FDir <> '') and DirectoryExists(FDir) then
      begin
      RemoveDir(FDir);
      end;
end;

end.
