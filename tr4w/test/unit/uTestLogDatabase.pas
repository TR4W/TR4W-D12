unit uTestLogDatabase;

(* THE CONTEST LOG DATABASE -- the first tests in TR4W that touch SQLite.

  These are REAL DATABASES, created in a temporary directory and deleted again,
  not mocks.  The thing worth testing here is whether our schema and our
  lifecycle survive contact with SQLite, and a mock would test neither.  They
  cost a few milliseconds each.

  IF THIS SUITE FAILS WITH "cannot open" AND NOTHING ELSE DOES, look for
  sqlite3.dll beside the test executable.  FPC's binding is dynamic, so a
  missing library is a run-time failure -- which is the whole reason
  DiagnoseSQLiteLoad exists, and why the architecture tests below run against
  real files rather than a contrived one. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogDatabaseTests = class(TTestCase)
   private
      FDir: string;
      function TempLogName(const aLeaf: string): string;
      procedure Scrub(const aFileName: string);
   protected
      (* lifecycle *)
      procedure TestCreateNewMakesAFile;
      procedure TestCreateNewRefusesToClobber;
      procedure TestOpenRefusesAMissingFile;
      procedure TestReopenKeepsSchemaVersion;
      procedure TestCloseThenIsOpenIsFalse;

      (* the schema itself *)
      procedure TestEveryTableIsCreated;
      procedure TestQsoCarriesTheEventSourceColumns;
      procedure TestQsoCarriesEveryCrosswalkColumn;
      procedure TestConfigIsKeyValueAndRoundTrips;
      procedure TestMessageIsKeyedByKindModeAndKey;
      procedure TestDupeIndexExists;

      (* file identity *)
      procedure TestConnectionPragmasActuallyApply;
      procedure TestApplicationIdIsStamped;
      procedure TestForeignDatabaseIsRefused;
      procedure TestNewerSchemaIsRefused;

      (* integrity *)
      procedure TestIntegrityPassesOnAFreshLog;
      procedure TestIntegrityReportsAClosedLog;

      (* writability *)
      procedure TestWritablePassesOnAFreshLog;
      procedure TestWritableReportsAClosedLog;
      procedure TestWritableReportsAReadOnlyFile;
{$IFDEF UNIX}
      procedure TestWritableReportsAReadOnlyFolder;
{$ENDIF}

      (* what a close leaves, and reading it afterwards *)
      procedure TestACleanCloseLeavesNoSidecar;
      procedure TestAClosedLogOpensReadOnly;

      (* backup *)
      procedure TestAnOlderLogGainsTheSessionTable;
      procedure TestAStampBehindItsColumnsOpensCurrent;
      procedure TestAFailedMigrationChangesNothing;
      procedure TestAMigrationIsOneCommit;
      procedure TestSnapshotIncludesCommitsStillInTheWAL;
      procedure TestSnapshotRefusesAnExistingDestination;
      procedure TestSnapshotRefusesAClosedLog;

      (* the leaf helpers *)
      procedure TestPEArchitectureOfTheSQLiteDLL;
      procedure TestPEArchitectureOfSomethingThatIsNotPE;
      procedure TestPEArchitectureOfAMissingFile;
      procedure TestDiagnosisNamesAMissingLibrary;

      (* the export file names *)
      procedure TestExportNamesFollowTheLogName;
      procedure TestExportNamesKeepSpacesAndTheDirectory;
      procedure TestExportNamesOfALogWithNoExtension;
      procedure TestTwoLogsOfOneCallExportToTwoFiles;
   public
      procedure RunAllTests; override;
   end;

(* How many commits a WAL file holds -- see the implementation. In the
  interface since issue 298, whose migration test (uTestLogReceivedYear)
  counts them too. *)
function CommitFramesInWal(const aWal: string): integer;

implementation

uses
   SysUtils, Classes, sqldb,
{$IFDEF UNIX}
   (* FpChmod -- TestWritableReportsAReadOnlyFile makes its fixture read-only,
     and FileSetAttr cannot do that here. Gated the way uOpenSSLLoader gates
     the same unit. *)
   BaseUnix,
{$ENDIF}
   uLogDatabase, uLogSchema,
   (* DowngradeTestLog and TestLogHasColumn -- the shared fixture helpers *)
   uTestLatestContest;

function TLogDatabaseTests.TempLogName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_logdb_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

(* WAL leaves -wal and -shm beside the database. A test that deleted only the
  .db would leave those behind and the NEXT run would open a database whose
  write-ahead log belongs to a file that no longer exists. *)
procedure TLogDatabaseTests.Scrub(const aFileName: string);
begin
   if FileExists(aFileName) then
      begin
      DeleteFile(aFileName);
      end;
   if FileExists(aFileName + '-wal') then
      begin
      DeleteFile(aFileName + '-wal');
      end;
   if FileExists(aFileName + '-shm') then
      begin
      DeleteFile(aFileName + '-shm');
      end;
end;

(* ---------------------------------------------------------------------------
  lifecycle
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestCreateNewMakesAFile;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('TestCreateNewMakesAFile');
   fn := TempLogName('create.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      CheckTrue(db.IsOpen, 'a newly created log is open');
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion,
                  'a new log carries the current schema version');
      CheckEquals(fn, db.FileName, 'the log remembers its own name');
   finally
      db.Free;
   end;

   CheckTrue(FileExists(fn), 'the database file exists on disk');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestCreateNewRefusesToClobber;
var
   db: TLogDatabase;
   fn: string;
   refused: boolean;
begin
   BeginTest('TestCreateNewRefusesToClobber');
   fn := TempLogName('clobber.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
   finally
      db.Free;
   end;

   (* THE CASE THAT MATTERS. A contest log is the operator's only copy of a
     weekend; "create" must not be a silent truncate. *)
   refused := False;
   db := TLogDatabase.Create;
   try
      try
         db.CreateNew(fn);
      except
         on E: ELogDatabaseError do
            begin
            refused := True;
            end;
      end;
   finally
      db.Free;
   end;

   CheckTrue(refused, 'creating over an existing log is refused');
   CheckTrue(FileExists(fn), 'and the existing log is still there');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestOpenRefusesAMissingFile;
var
   db: TLogDatabase;
   fn: string;
   refused: boolean;
begin
   BeginTest('TestOpenRefusesAMissingFile');
   fn := TempLogName('nosuch.db');
   Scrub(fn);

   refused := False;
   db := TLogDatabase.Create;
   try
      try
         db.Open(fn);
      except
         on E: ELogDatabaseError do
            begin
            refused := True;
            end;
      end;
   finally
      db.Free;
   end;

   (* SQLite would happily CREATE this file. An empty log that opens cleanly is
     worse than an error, because it looks like the contest was lost. *)
   CheckTrue(refused, 'opening a log that does not exist is refused');
   CheckFalse(FileExists(fn), 'and nothing was created by trying');
end;

procedure TLogDatabaseTests.TestReopenKeepsSchemaVersion;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('TestReopenKeepsSchemaVersion');
   fn := TempLogName('reopen.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
   finally
      db.Free;
   end;

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckTrue(db.IsOpen, 'an existing log reopens');
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion,
                  'the schema version survives a close and reopen');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

procedure TLogDatabaseTests.TestCloseThenIsOpenIsFalse;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('TestCloseThenIsOpenIsFalse');
   fn := TempLogName('close.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.Close;
      CheckFalse(db.IsOpen, 'a closed log is not open');
      CheckEquals('', db.FileName, 'and it has forgotten its file name');
      CheckEquals(0, db.SchemaVersion,
                  'the version of a closed log is 0, not the last one read');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* ---------------------------------------------------------------------------
  the schema
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestEveryTableIsCreated;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   found: string;
begin
   BeginTest('TestEveryTableIsCreated');
   fn := TempLogName('tables.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);

      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT name FROM sqlite_master WHERE type = ''table'' ' +
                       'AND name NOT LIKE ''sqlite_%'' ORDER BY name';
         q.Open;
         found := '';
         while not q.EOF do
            begin
            found := found + q.Fields[0].AsString + ' ';
            q.Next;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* EXHAUSTIVE AND IN ORDER, so a table added without a thought about this
     suite fails here rather than being noticed a release later. The contest
     .cfg moving into the log (NY4I, 2026-09-01) is why config and message are
     on this list. *)
   (* FIVE SINCE 2026-09-12. session_state arrived with the removal of the
     .RST restart file -- the twelve fields that are genuine session state
     and are held nowhere else. This assertion is EXHAUSTIVE on purpose:
     a table added without a thought here is a table nobody decided to
     add. *)
   CheckEquals('config contest external_delivery message qso session_state ', found,
               'the log holds exactly the tables the schema declares');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestQsoCarriesTheEventSourceColumns;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   cols: string;
begin
   BeginTest('TestQsoCarriesTheEventSourceColumns');
   fn := TempLogName('cols.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT name FROM pragma_table_info(''qso'')';
         q.Open;
         cols := '';
         while not q.EOF do
            begin
            cols := cols + '|' + q.Fields[0].AsString;
            q.Next;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* THE COLUMNS THAT EXIST BECAUSE OF ISSUE #2, pinned by name. Two of the four
     corpus known-divergences are the absence of exactly this -- the sent
     exchange being rebuilt from station globals at export time instead of being
     stored. If one of these is ever quietly dropped, the corpus would go green
     for the wrong reason. *)
   CheckTrue(Pos('|exchange_sent', cols) > 0,
             'the qso row stores what was SENT, verbatim');
   CheckTrue(Pos('|exchange_received', cols) > 0,
             'and what was COPIED, verbatim');

   (* Tier 3 -- the only things that can change WITHIN one log, a rover. *)
   CheckTrue(Pos('|my_grid', cols) > 0, 'my grid is per QSO, not per contest');
   CheckTrue(Pos('|my_state', cols) > 0, 'my state is per QSO');
   CheckTrue(Pos('|my_county', cols) > 0, 'my county is per QSO');

   (* The copied/derived split -- 4a. Both must exist or the rule that one
     outranks the other has nothing to rank. *)
   CheckTrue(Pos('|rcvd_zone', cols) > 0, 'the zone he SENT');
   CheckTrue(Pos('|cty_cq_zone', cols) > 0, 'and the zone CTY.DAT guessed');
   (* NOT cty_itu_zone: CTY.DAT's ITU zone was never written by any build and
     went in schema 11 (issue 94). The received zone is rcvd_zone, CQ or ITU
     as the contest decides. *)
   CheckTrue(Pos('|cty_itu_zone|', cols + '|') = 0, 'no CTY.DAT ITU zone column (schema 11)');

   (* Split working is not an edge case in a contest. *)
   CheckTrue(Pos('|freq_rx_hz', cols) > 0, 'a split QSO has two frequencies');
   Scrub(fn);
end;

(* EVERY COLUMN docs\CONTEST_EXCHANGE_CROSSWALK.md ADDED, pinned by name.

  The crosswalk exists because a ContestExchange field with no column is a
  silent data loss that no build and no test would report -- the import simply
  would not carry it. This is the other half of that guard: a column that
  quietly stops existing fails HERE rather than on somebody's contest log.

  Grouped in the order the crosswalk argues them, so a failure says which
  finding was undone. *)
procedure TLogDatabaseTests.TestQsoCarriesEveryCrosswalkColumn;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   cols: string;

   procedure Pin(const aColumn: AnsiString; const aWhy: string);
   begin
      CheckTrue(Pos('|' + string(aColumn) + '|', cols) > 0, string(aColumn) + ' -- ' + aWhy);
   end;

begin
   BeginTest('TestQsoCarriesEveryCrosswalkColumn');
   fn := TempLogName('crosswalk.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT name FROM pragma_table_info(''qso'')';
         q.Open;
         cols := '|';
         while not q.EOF do
            begin
            cols := cols + q.Fields[0].AsString + '|';
            q.Next;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* Identity. The pair is how two stations agree that two rows are the same
     contact, and computer_id is how a station knows which QSOs are its own. *)
   Pin('exchange_id',      'ContestExchange.id -- the EXCHANGE, shared by county-line QSOs');

   (* Split, stated rather than inferred (NY4I, 2026-09-01). freq_rx_hz is NOT
     NULL and equals freq_tx_hz when not split, so "what was I receiving on"
     needs no knowledge of split at all -- and NULL keeps its one meaning
     instead of standing for both "same as tx" and "not known". *)
   Pin('freq_rx_hz',       'always populated -- equals tx when not split');
   Pin('is_split',         'stated, not inferred from a NULL rx frequency');
   Pin('session_id',       'ceQSOID1 -- half the multi-op network identity');
   Pin('session_seq',      'ceQSOID2 -- the other half, and the WAE QTC link');
   Pin('computer_id',      'ceComputerID -- which station logged it');
   Pin('operator_id',      'ceOperatorID -- no live reader, kept for import fidelity');
   Pin('record_kind',      'ceRecordKind -- a log record is not always a QSO');

   (* The two states that are NOT deleted, and are not each other. *)
   Pin('is_xqso',          'ceXQSO -- kept for NIL protection, not claimed');
   Pin('is_skipped',       'LEGACY -- written False, folded into deleted on read');

   (* Multiplier outcome, per QSO. Not the multipliers TABLE, which stays out. *)
   Pin('mult_domestic',    'DomesticMult');
   Pin('mult_dx',          'DXMult');
   Pin('mult_prefix',      'PrefixMult');
   Pin('mult_zone',        'ZoneMult');
   Pin('inhibit_mults',    'InhibitMults');
   Pin('prefix_mult',      'the WPX prefix -- NOT dxcc_prefix from CTY.DAT');
   Pin('dx_mult',          'DXQTH as counted');
   Pin('domestic_mult',    'DomMultQTH as counted');
   Pin('domestic_qth',     'the CORRECTED QTH -- AF1 becomes AF-001');

   (* The overloaded field, split. *)
   Pin('rcvd_kids',        'Kids for rkQSO');
   Pin('qtc_call',         'Kids for rkQTCR/rkQTCS -- a callsign, not exchange text');

   (* The rest. *)
   Pin('sent_in_qtc',      'ceWasSendInQTC -- or the QSO goes out twice');
   Pin('name_sent',        'NameSent');
   Pin('mp3_recorded',     'MP3Record -- an MP3 exists on disk');
   Pin('clear_dupe_sheet', 'ceClearDupeSheet -- a stream marker, not UI state');
   Pin('clear_mult_sheet', 'ceClearMultSheet -- likewise');
   Pin('random_sent',      'RandomCharsSent -- the received side already had one');
   Pin('standard_call',    'QTH.StandardCall -- the resolved call');

   Scrub(fn);
end;

procedure TLogDatabaseTests.TestConfigIsKeyValueAndRoundTrips;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   value: string;
   source: string;
begin
   BeginTest('TestConfigIsKeyValueAndRoundTrips');
   fn := TempLogName('config.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);

      (* The commands a real contest .cfg carries. That is why config is
        key/value over the whole command namespace and not 29 columns.

        RE-POINTED AT M10 S2 (2026-10-14): this used EXCHANGE RECEIVED,
        DOMESTIC MULTIPLIER and QSO POINT METHOD, which are retired. The table
        stores any name; these three are live contest-scoped commands. *)
      db.Connection.ExecuteDirect(
         'INSERT INTO config (command, value, source) VALUES ' +
         '(''QSL MODE'', ''STANDARD'', ''contest''),' +
         '(''DOMESTIC FILENAME'', ''idaho.dom'', ''contest''),' +
         '(''SINGLE BAND SCORE'', ''20'', ''contest''),' +
         '(''MULT BY BAND'', ''FALSE'', ''contest''),' +
         '(''LEADING ZEROS'', ''TRUE'', ''contest'')');
      db.Transaction.Commit;

      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT value, source FROM config WHERE command = :c';
         q.ParamByName('c').AsString := 'QSL MODE';
         q.Open;
         value := q.Fields[0].AsString;
         source := q.Fields[1].AsString;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   CheckEquals('STANDARD', value,
               'a contest command round-trips through config');
   (* The precedence signal. With no .cfg file left there is nothing else to tell
     a contest setting from a station default. *)
   CheckEquals('contest', source, 'and it records that the CONTEST set it');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestMessageIsKeyedByKindModeAndKey;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   cw: string;
   phone: string;
   collided: boolean;
begin
   BeginTest('TestMessageIsKeyedByKindModeAndKey');
   fn := TempLogName('messages.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);

      (* CQMemory and EXMemory are array[CW..Phone, F1..AltF12] (LogCW.pas:56),
        so the same function key holds four different things. The primary key
        has to carry all three or Alt-P silently loses three quarters of them. *)
      db.Connection.ExecuteDirect(
         'INSERT INTO message (kind, mode, key_id, text) VALUES ' +
         '(''CQ'', ''CW'',    ''F1'', ''CQ TEST \  \ TEST''),' +
         '(''CQ'', ''PHONE'', ''F1'', ''CQ CONTEST''),' +
         '(''EX'', ''CW'',    ''F1'', ''5NN''),' +
         '(''EX'', ''PHONE'', ''F1'', ''59'')');
      db.Transaction.Commit;

      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT text FROM message WHERE kind = ''CQ'' ' +
                       'AND mode = :m AND key_id = ''F1''';
         q.ParamByName('m').AsString := 'CW';
         q.Open;
         cw := q.Fields[0].AsString;
         q.Close;
         q.ParamByName('m').AsString := 'PHONE';
         q.Open;
         phone := q.Fields[0].AsString;
         q.Close;
      finally
         q.Free;
      end;

      (* The key really is composite -- prove it by collision rather than by
        reading the DDL back. *)
      collided := False;
      try
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text) VALUES ' +
            '(''CQ'', ''CW'', ''F1'', ''a second CW F1'')');
         db.Transaction.Commit;
      except
         on E: Exception do
            begin
            collided := True;
            end;
      end;
   finally
      db.Free;
   end;

   CheckEquals('CQ TEST \  \ TEST', cw, 'the CW CQ memory for F1');
   CheckEquals('CQ CONTEST', phone, 'and the PHONE one, which is a different message');
   CheckTrue(collided, 'one message per (kind, mode, key)');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestDupeIndexExists;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   n: integer;
begin
   BeginTest('TestDupeIndexExists');
   fn := TempLogName('index.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT COUNT(*) FROM sqlite_master ' +
                       'WHERE type = ''index'' AND name = ''idx_qso_dupe''';
         q.Open;
         n := q.Fields[0].AsInteger;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* The dupe check runs on every keystroke. Section 9a says "no cache" on the
     strength of this index existing, so the index is load-bearing for a
     DESIGN decision, not only for speed. *)
   CheckEquals(1, n, 'the dupe check has its partial index');
   Scrub(fn);
end;

(* ---------------------------------------------------------------------------
  file identity
  --------------------------------------------------------------------------- *)

(* THE THREE CONNECTION-LEVEL PRAGMAS, READ BACK.

  They cannot go through TSQLConnection.ExecuteDirect: sqldb.pp:1492 starts a
  transaction unconditionally, and SQLite refuses journal_mode and synchronous
  inside one -- while SILENTLY IGNORING foreign_keys, which is the dangerous
  member of the three. So they go through TSQLite3Connection.execsql, the
  connector's own transaction-free path, reached by descending from it.

  This test exists because "requested" and "in force" are different things and
  the difference is invisible: a log whose foreign keys were quietly never
  switched on looks exactly like one where they were. *)
procedure TLogDatabaseTests.TestConnectionPragmasActuallyApply;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('TestConnectionPragmasActuallyApply');
   fn := TempLogName('pragmas.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);

      (* On ordinary local storage this is 'wal'. It is READ BACK rather than
        assumed because SQLite refuses WAL on a network share and says nothing
        -- and a multi-op station is exactly where a log ends up on one. *)
      CheckEquals('wal', db.JournalMode,
                  'journal_mode is WAL on local storage');

      (* The silent one. ApplyPragmas raises if this comes back off, so reaching
        here at all is half the proof; asserting it states the other half. *)
      CheckTrue(db.ForeignKeysEnforced,
                'foreign key enforcement is actually ON, not merely requested');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

procedure TLogDatabaseTests.TestApplicationIdIsStamped;
var
   db: TLogDatabase;
   q: TSQLQuery;
   fn: string;
   appId: integer;
begin
   BeginTest('TestApplicationIdIsStamped');
   fn := TempLogName('appid.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'PRAGMA application_id';
         q.Open;
         appId := q.Fields[0].AsInteger;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* 'TR4W' at offset 68 of the file. *)
   CheckEquals(LOG_APPLICATION_ID, appId, 'a TR4W log says so in its header');
   CheckEquals($54523457, appId, 'and the value is literally ''TR4W''');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestForeignDatabaseIsRefused;
var
   db: TLogDatabase;
   fn: string;
   refused: boolean;
begin
   BeginTest('TestForeignDatabaseIsRefused');
   fn := TempLogName('foreign.db');
   Scrub(fn);

   (* Build a database that is stamped as somebody else's -- 'TR4Q', which is
     TR4QT's real id (Database.h:49). Question 8 settled that a TR4QT log is not
     an interop target, so it must be REFUSED rather than half-read. *)
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.Connection.ExecuteDirect('PRAGMA application_id = 1414681681');
      (* COMMIT, or Close rolls it back and this test silently passes a database
        that was never re-stamped -- which is how it failed the first time. *)
      db.Transaction.Commit;
      db.Close;
   finally
      db.Free;
   end;

   refused := False;
   db := TLogDatabase.Create;
   try
      try
         db.Open(fn);
      except
         on E: ELogDatabaseError do
            begin
            refused := True;
            end;
      end;
   finally
      db.Free;
   end;

   CheckTrue(refused, 'a database stamped by another program is refused');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestNewerSchemaIsRefused;
var
   db: TLogDatabase;
   fn: string;
   refused: boolean;
begin
   BeginTest('TestNewerSchemaIsRefused');
   fn := TempLogName('newer.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.Connection.ExecuteDirect(
         Format('PRAGMA user_version = %d', [LOG_SCHEMA_VERSION + 1]));
      db.Transaction.Commit;
      db.Close;
   finally
      db.Free;
   end;

   refused := False;
   db := TLogDatabase.Create;
   try
      try
         db.Open(fn);
      except
         on E: ELogDatabaseError do
            begin
            refused := True;
            end;
      end;
   finally
      db.Free;
   end;

   (* A newer schema may carry columns this build cannot see; opening it
     read-write would drop them on the next write. *)
   CheckTrue(refused, 'a log from a newer TR4W is refused, not half-read');
   Scrub(fn);
end;

(* ---------------------------------------------------------------------------
  integrity
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestIntegrityPassesOnAFreshLog;
var
   db: TLogDatabase;
   fn: string;
   r: TIntegrityResult;
begin
   BeginTest('TestIntegrityPassesOnAFreshLog');
   fn := TempLogName('integrity.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      r := db.CheckIntegrity;
   finally
      db.Free;
   end;

   CheckTrue(r.Ok, 'a log we just built passes its own integrity check');
   CheckEquals('', r.Report, 'and reports nothing');
   Scrub(fn);
end;

(* ---------------------------------------------------------------------------
  writability -- can the next QSO actually land in this file?
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestWritablePassesOnAFreshLog;
var
   db: TLogDatabase;
   fn: string;
   r: TIntegrityResult;
begin
   BeginTest('TestWritablePassesOnAFreshLog');
   fn := TempLogName('writable.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      r := db.CheckWritable;
   finally
      db.Free;
   end;

   CheckTrue(r.Ok, 'a log we just created accepts writes');
   CheckEquals('', r.Report, 'and reports nothing');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestWritableReportsAClosedLog;
var
   db: TLogDatabase;
   r: TIntegrityResult;
begin
   BeginTest('TestWritableReportsAClosedLog');

   db := TLogDatabase.Create;
   try
      r := db.CheckWritable;
   finally
      db.Free;
   end;

   (* Same rule as the integrity check beside it: a check that could not run is
     not a check that passed. *)
   CheckFalse(r.Ok, 'a check that could not run is not a pass');
   CheckTrue(r.Report <> '', 'and it says why');
end;

(* A CLOSE REMOVES -wal AND -shm. Apple's SQLite keeps them unless each
  connection says otherwise (TLogConnection.SwitchOffPersistentWal), and the
  import's publish, the restore and the peek all ask whether one is there. *)
procedure TLogDatabaseTests.TestACleanCloseLeavesNoSidecar;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('a clean close leaves no -wal and no -shm');
   fn := TempLogName('cleanclose.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.Close;
   finally
      db.Free;
   end;
   CheckEquals('', LogSidecarPresent(fn), 'after the log was made and closed');

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      db.Close;
   finally
      db.Free;
   end;
   CheckEquals('', LogSidecarPresent(fn), 'after it was opened and closed again');
   Scrub(fn);
end;

(* AND THE CLOSED LOG, WHICH NOW HAS NO SIDECAR, STILL OPENS READ-ONLY: the
  backup before an upgrade does this. Apple's SQLite refuses it unless the
  sidecars are made first (CreateMissingSidecars). Still read-only: a write
  is refused. *)
procedure TLogDatabaseTests.TestAClosedLogOpensReadOnly;
var
   db: TLogDatabase;
   fn: string;
   refused: boolean;
begin
   BeginTest('a closed log with no sidecar opens read-only, and refuses a write');
   fn := TempLogName('readclosed.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
   finally
      db.Free;
   end;
   CheckEquals('', LogSidecarPresent(fn), 'precondition: no sidecar');

   refused := False;
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'it reads');
      try
         db.Connection.ExecutePragma('PRAGMA user_version = 1');
      except
         on E: ESQLDatabaseError do
            begin
            refused := True;
            end;
      end;
   finally
      db.Free;
   end;
   CheckTrue(refused, 'a write is refused');
   Scrub(fn);
end;

{$IFDEF UNIX}
(* THE FOLDER, not the file: under WAL the log needs to create files beside
  itself. Unix only, where a test can take that permission away. A run as
  root would not be refused, and then this fails and says so. *)
procedure TLogDatabaseTests.TestWritableReportsAReadOnlyFolder;
var
   db: TLogDatabase;
   dir, fn: string;
   r: TIntegrityResult;
begin
   BeginTest('a log in a folder that cannot be written is reported');
   dir := TempLogName('ro-folder');
   ForceDirectories(dir);
   fn := IncludeTrailingPathDelimiter(dir) + 'inside.db';
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      if FpChmod(RawByteString(dir), S_IRUSR or S_IXUSR) <> 0 then
         begin
         CheckTrue(False, 'the folder could not be made read-only');
         end
      else
         begin
         try
            r := db.CheckWritable;
            CheckFalse(r.Ok, 'it must not report itself writable');
            CheckTrue(Pos('folder', r.Report) > 0, 'and names the folder: ' + r.Report);
         finally
            FpChmod(RawByteString(dir), S_IRUSR or S_IWUSR or S_IXUSR);
         end;
         end;
   finally
      db.Free;
   end;
   Scrub(fn);
   RemoveDir(dir);
end;
{$ENDIF}

procedure TLogDatabaseTests.TestWritableReportsAReadOnlyFile;
var
   db: TLogDatabase;
   fn: string;
   r: TIntegrityResult;
   made: boolean;
begin
   BeginTest('TestWritableReportsAReadOnlyFile');
   fn := TempLogName('readonly.db');
   Scrub(fn);

   (* Build a real log, close it, then take the write permission away and open
     it again.  A mock cannot test this: the question is what SQLITE does with
     a file the operating system will not let it write, and only a real file
     can answer it. *)
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
   finally
      db.Free;
   end;

   (* WAL leaves sidecars that are also written.  They must go, or the check
     could pass by writing to a -wal that is still writable. *)
   if FileExists(fn + '-wal') then
      begin
      DeleteFile(fn + '-wal');
      end;
   if FileExists(fn + '-shm') then
      begin
      DeleteFile(fn + '-shm');
      end;

   (* READ-ONLY IS NOT THE SAME CALL ON BOTH PLATFORMS, and assuming it was
     made this test FAIL ON LINUX the day it was written (2026-09-17).

     FileSetAttr is a DOS/Windows attribute call. FPC compiles it on Unix but
     it does not chmod anything, so the fixture stayed writable, CheckWritable
     correctly reported the log as writable, and the guard below fired:
     "the fixture could not be made read-only, so this test proved nothing."

     THE GUARD DID ITS JOB -- that is the whole reason it is there, and it is
     why this surfaced as a red test on the build host rather than as a green
     one that asserted nothing. Measured on linux-ci-build, where the run is
     14794 passed / 3 failed and this was the only failure of the three that
     was ours.

     S_IRUSR alone: owner read, no write. Restored to S_IRUSR or S_IWUSR
     below rather than to 0, because 0 would leave a file nobody can read and
     Scrub could not delete it. *)
{$IFDEF UNIX}
   made := FpChmod(RawByteString(fn), S_IRUSR) = 0;
{$ELSE}
   made := FileSetAttr(fn, faReadOnly) = 0;
{$ENDIF}
   if not made then
      begin
      (* Could not make it read-only -- say so rather than passing an
        assertion that was never exercised. *)
      CheckTrue(False, 'the fixture could not be made read-only, so this '
                       + 'test proved nothing');
      Scrub(fn);
      Exit;
      end;

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      r := db.CheckWritable;
   finally
      db.Free;
   end;

   (* WRITABLE AGAIN, so Scrub can remove it. *)
{$IFDEF UNIX}
   FpChmod(RawByteString(fn), S_IRUSR or S_IWUSR);
{$ELSE}
   FileSetAttr(fn, 0);
{$ENDIF}

   CheckFalse(r.Ok, 'a read-only log must not report itself writable');
   CheckTrue(r.Report <> '', 'and it says which file and why');
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestIntegrityReportsAClosedLog;
var
   db: TLogDatabase;
   r: TIntegrityResult;
begin
   BeginTest('TestIntegrityReportsAClosedLog');

   db := TLogDatabase.Create;
   try
      r := db.CheckIntegrity;
   finally
      db.Free;
   end;

   (* TR4QT returns early and calls it a pass (DataIntegrityManager.cpp, "Not an
     error, just skip the check"). A check that cannot run is not a check that
     passed, and this tree's rule is that a reported problem beats a silent
     one. *)
   CheckFalse(r.Ok, 'a check that could not run is not a pass');
   CheckTrue(r.Report <> '', 'and it says why');
end;

(* ---------------------------------------------------------------------------
  the leaf helpers -- what makes a missing DLL diagnosable
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestPEArchitectureOfTheSQLiteDLL;
var
   dll: string;
begin
   BeginTest('TestPEArchitectureOfTheSQLiteDLL');

   (* The DLL that is shipping, read as a file rather than loaded, and found the
     same way the program finds it. If this ever stops matching the build,
     SQLite fails at run time with "the specified module could not be found" --
     naming a file that is present. *)
   dll := SQLiteLibraryPath;

   if FileExists(dll) then
      begin
      CheckEquals(BuildArchitecture, DescribePEArchitecture(dll),
                  'the shipped sqlite3.dll matches the architecture we build');
      end
   else
      begin
      (* Not a failure: the suite may run somewhere the DLL has not been copied.
        Said out loud rather than silently skipped. *)
      CheckTrue(True, 'sqlite3.dll not found beside the tests; check skipped');
      end;
end;

procedure TLogDatabaseTests.TestPEArchitectureOfSomethingThatIsNotPE;
var
   fn: string;
   f: TStringList;
begin
   BeginTest('TestPEArchitectureOfSomethingThatIsNotPE');

   (* A bad download is the realistic case -- an HTML error page saved under a
     .dll name. It must come back as "not a PE", not as a wild machine word
     read out of whatever bytes happened to be at that offset. *)
   fn := TempLogName('notadll.dll');
   f := TStringList.Create;
   try
      f.Add('<html><head><title>404 Not Found</title></head></html>');
      f.SaveToFile(fn);
   finally
      f.Free;
   end;

   CheckEquals('', DescribePEArchitecture(fn), 'an HTML page is not a library');
   DeleteFile(fn);
end;

procedure TLogDatabaseTests.TestPEArchitectureOfAMissingFile;
begin
   BeginTest('TestPEArchitectureOfAMissingFile');
   CheckEquals('', DescribePEArchitecture(TempLogName('no_such_file.dll')),
               'a file that is not there has no architecture');
end;

procedure TLogDatabaseTests.TestDiagnosisNamesAMissingLibrary;
var
   msg: string;
begin
   BeginTest('TestDiagnosisNamesAMissingLibrary');

   (* A DELIBERATELY ABSENT directory -- the point is that the load fails and
     is DIAGNOSED. PathDelim anyway, so the name is absent for the intended
     reason on every platform rather than because it is malformed on one. *)
   msg := DiagnoseSQLiteLoad(TempLogName('nowhere' + PathDelim +
                                         SQLITE_LIBRARY_NAME));

   (* The message has to name the file AND the path, because the operator's next
     action is to go and look there. *)
   CheckTrue(Pos(SQLITE_LIBRARY_NAME, msg) > 0,
             'the diagnosis names the library');
   CheckTrue(Pos('not found', msg) > 0,
             'and says it was not found');
end;

(* ---------------------------------------------------------------------------
  the export file names (NY4I, 2026-10-26)

  The Cabrillo was <MYCALL>.LOG, so every contest of one operator wrote the
  same file. It is the log's own name now, with .adi and .csv derived the same
  way, in lowercase: case is real on Linux and macOS, and the .db is lowercase.
  --------------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestExportNamesFollowTheLogName;
const
   LOG = 'CQ-WW-SSB-2026-NY4I';
begin
   BeginTest('TestExportNamesFollowTheLogName');
   CheckEquals(LOG + '.log', LogExportFileName(LOG + '.db', lekCabrillo),
               'the Cabrillo takes the log''s name');
   CheckEquals(LOG + '.adi', LogExportFileName(LOG + '.db', lekADIF),
               'the ADIF takes the log''s name, lowercase');
   CheckEquals(LOG + '.csv', LogExportFileName(LOG + '.db', lekCSV),
               'the CSV takes the log''s name');
   (* The binary log's name, which is what TR4W_LOG_FILENAME still holds. *)
   CheckEquals(LOG + '.log', LogExportFileName(LOG + '.TRW', lekCabrillo),
               'whatever the log''s own extension was, it is replaced');
   (* A contest's second file (issue 272): the tag goes before the extension. *)
   CheckEquals(LOG + '-ft.adi', LogExportFileNameTagged(LOG + '.db', lekADIF, 'ft'),
               'the second ADIF is <log>-<tag>.adi');
   CheckEquals(LOG + '.adi', LogExportFileNameTagged(LOG + '.db', lekADIF, ''),
               'no tag, the plain name');
   CheckTrue(LogExportFileNameTagged(LOG + '.db', lekADIF, 'ft') <>
             LogExportFileName(LOG + '.db', lekADIF),
             'the second file never overwrites the first');
end;

procedure TLogDatabaseTests.TestExportNamesKeepSpacesAndTheDirectory;
var
   dir: string;
begin
   BeginTest('TestExportNamesKeepSpacesAndTheDirectory');
   dir := PathDelim + 'logs' + PathDelim + 'my contests' + PathDelim;
   CheckEquals(dir + 'CQ-WW-SSB 2026-10-19 NY4I.log',
      LogExportFileName(dir + 'CQ-WW-SSB 2026-10-19 NY4I.db', lekCabrillo),
      'spaces in the name and the directory survive, and so does the directory');
   CheckEquals(dir + 'CQ-WW-SSB 2026-10-19 NY4I.adi',
      LogExportFileName(dir + 'CQ-WW-SSB 2026-10-19 NY4I.db', lekADIF),
      'the ADIF sits beside the Cabrillo');
end;

procedure TLogDatabaseTests.TestExportNamesOfALogWithNoExtension;
var
   dir: string;
begin
   BeginTest('TestExportNamesOfALogWithNoExtension');
   CheckEquals('NY4I.log', LogExportFileName('NY4I', lekCabrillo),
               'no extension: one is added');
   (* A dot in a DIRECTORY is not an extension. *)
   dir := PathDelim + 'logs.2026' + PathDelim;
   CheckEquals(dir + 'NY4I.log', LogExportFileName(dir + 'NY4I', lekCabrillo),
               'a dotted directory is left alone');
end;

procedure TLogDatabaseTests.TestTwoLogsOfOneCallExportToTwoFiles;
begin
   BeginTest('TestTwoLogsOfOneCallExportToTwoFiles');
   (* The defect: both were NY4I.LOG, the second export overwriting the first. *)
   CheckTrue(LogExportFileName('CQ-WW-SSB 2026-10-19 NY4I.db', lekCabrillo) <>
             LogExportFileName('ARRL-DX-CW 2026-02-21 NY4I.db', lekCabrillo),
             'one operator, two contests, two Cabrillo files');
end;

(* --------------------------------------------------------------------------- *)

(* ---------------------------------------------------------------------------
  backup

  THE ONE THAT MATTERS IS THE FIRST. Until 2026-09-11 the Backup Log menu and
  the every-N-QSOs periodic backup both ran CopyFile over the old binary .TRW,
  which QSO appends had stopped writing -- so a backup either failed for want
  of a source or SUCCEEDED while saving a stale file with none of the session's
  contacts in it (Codex review). The obvious repair, pointing that CopyFile at
  the .db, would have been wrong in a quieter way: this database runs in WAL
  mode, so a just-logged QSO can be in the -wal file and not in the .db at all.

  That is what TestSnapshotIncludesCommitsStillInTheWAL pins, and it is written
  so it would FAIL against a plain file copy: it commits a row, does not
  checkpoint, snapshots, and then reads the row back out of the snapshot.
  --------------------------------------------------------------------------- *)

(* ---------------------------------------------------------------------
  AN OLD LOG OPENS, AND COMES BACK CURRENT.

  VerifyIdentity has always refused a log from the FUTURE and said an older
  one "is fine -- that is what a migration is for". There was no migration:
  the sentence described an intention. session_state is the first schema
  change to need one, and this is what proves it happens rather than that it
  is written down.

  THE FIXTURE IS A REAL DOWNGRADE. The log is created at the current schema,
  closed, and then its session_state table is DROPPED and user_version set
  back to 1 -- so the file on disk is indistinguishable from one written
  before this change. Reconstructing an old log by hand would prove only that
  the reconstruction matches the migration.
  --------------------------------------------------------------------- *)

procedure TLogDatabaseTests.TestAnOlderLogGainsTheSessionTable;
var
   db: TLogDatabase;
   fn: string;
   q: TSQLQuery;
begin
   BeginTest('a schema-1 log gains session_state when it is opened');
   fn := TempLogName('migrate.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'created current');
   finally
      db.Free;
   end;

   (* BACK TO SCHEMA 1, on disk -- EVERY later addition removed (R4,
     2026-10-23). This dropped session_state alone, so the "schema-1" file
     still had the v3 and v4 columns and the open was a 1 -> 2 test only. *)
   DowngradeTestLog(fn, 1, Low(LOG_V3_QSO_COLUMNS));
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      CheckEquals(1, db.SchemaVersion, 'the fixture is stamped 1');
      CheckFalse(TestLogHasColumn(db, 'qso', 'my_source'), 'with no v3 column');
      CheckFalse(TestLogHasColumn(db, 'message', 'edited'), 'and no v4 column');
   finally
      db.Free;
   end;

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion,
                  'opening an older log stamps the current schema version');
      CheckTrue(TestLogHasColumn(db, 'qso', 'my_source'), '1 -> current adds the v3 columns');
      CheckTrue(TestLogHasColumn(db, 'message', 'edited'), 'and the v4 column');

      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.SQL.Text := 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name = ''session_state''';
         q.Open;
         CheckFalse(q.EOF, 'the table the migration adds is there');
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;

   (* IDEMPOTENT: opening again must not fail on a table that already exists. *)
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckTrue(db.IsOpen, 'a second open of an already-migrated log is fine');
   finally
      db.Free;
   end;

   Scrub(fn);
end;

(* R5: THE STATE THE OLD TWO-COMMIT MIGRATION COULD LEAVE -- the v4 column
  already added, the version still 3 (a failure between the ALTERs' commit
  and the stamp). The column guard must let it open, and the open stamps
  the current version without trying to add the column twice. *)
procedure TLogDatabaseTests.TestAStampBehindItsColumnsOpensCurrent;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('a log whose columns are current but whose stamp says 3 opens and is stamped current');
   fn := TempLogName('stampbehind.db');
   Scrub(fn);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.Connection.ExecuteDirect('PRAGMA user_version = 3');
      db.Transaction.Commit;
   finally
      db.Free;
   end;
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      CheckEquals(3, db.SchemaVersion, 'the fixture is stamped 3');
      CheckTrue(TestLogHasColumn(db, 'message', 'edited'), 'and already has message.edited');
   finally
      db.Free;
   end;

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'it opens with no error, stamped current');
   finally
      db.Free;
   end;
   Scrub(fn);
end;

(* HOW MANY TRANSACTIONS A WAL FILE HOLDS. Each frame is a 24-byte header
  and one page, after a 32-byte file header whose bytes 8..11 are the page
  size (big-endian). A frame whose header bytes 4..7 -- the database size
  after the commit -- are non-zero is a COMMIT frame, and every commit ends
  with exactly one. Read with the file shared, because the connection that
  wrote it is still open: that is what keeps SQLite from checkpointing and
  deleting it. *)
function CommitFramesInWal(const aWal: string): integer;
var
   f: TFileStream;
   header: array[0..31] of byte;
   frame: array[0..23] of byte;
   pageSize: int64;
   position: int64;
begin
   Result := 0;
   if not FileExists(aWal) then
      begin
      Exit;
      end;
   f := TFileStream.Create(aWal, fmOpenRead or fmShareDenyNone);
   try
      if f.Read(header, SizeOf(header)) <> SizeOf(header) then
         begin
         Exit;
         end;
      pageSize := (int64(header[8]) shl 24) or (int64(header[9]) shl 16) or
                  (int64(header[10]) shl 8) or int64(header[11]);
      (* The format writes 1 for a 65536-byte page. *)
      if pageSize = 1 then
         begin
         pageSize := 65536;
         end;
      position := SizeOf(header);
      while position + SizeOf(frame) + pageSize <= f.Size do
         begin
         f.Position := position;
         f.ReadBuffer(frame, SizeOf(frame));
         if (frame[4] or frame[5] or frame[6] or frame[7]) <> 0 then
            begin
            Inc(Result);
            end;
         position := position + SizeOf(frame) + pageSize;
         end;
   finally
      f.Free;
   end;
end;

(* R5, DISCRIMINATING (Codex follow-up B, 2026-10-23): THE MIGRATION IS ONE
  COMMIT. TestAFailedMigrationChangesNothing cannot tell the old protocol
  from the new -- both failed before their first commit there. This counts
  the commits instead. A schema-2 log needs every v3 ALTER, the v4 ALTER and
  the version stamp; opened with no WAL beside it, the WAL afterwards holds
  exactly what the open wrote. ONE commit frame means the columns and
  user_version became visible together. The old protocol -- commit the
  ALTERs, then stamp through ExecPragma -- writes TWO. *)
procedure TLogDatabaseTests.TestAMigrationIsOneCommit;
var
   db: TLogDatabase;
   fn: string;
begin
   BeginTest('a migration is ONE commit: the columns and the version stamp land together');
   fn := TempLogName('onecommit.db');
   Scrub(fn);
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
   finally
      db.Free;
   end;
   DowngradeTestLog(fn, 2, Low(LOG_V3_QSO_COLUMNS));
   CheckFalse(FileExists(fn + '-wal'), 'precondition: no WAL is left by the fixture');

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckEquals(1, CommitFramesInWal(fn + '-wal'),
                  'every ALTER and the version stamp went in ONE commit');
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'stamped current');
      CheckTrue(TestLogHasColumn(db, 'message', 'edited'), 'with the v4 column');
   finally
      db.Free;
   end;
   Scrub(fn);
end;

(* R5: A MIGRATION THAT FAILS PART WAY COMMITS NOTHING. The fixture is a
  schema-2 log whose message table is GONE, so the v3 ALTERs on qso succeed
  and the v4 ALTER on message then fails -- a failure after the first
  change and before the stamp. The open must raise, and the file must read
  exactly as it did: still 2, still without the v3 columns. A migration
  that committed anything before the end would leave the columns under the
  old stamp. NOT a test of the stamp's own transaction: the two-commit
  protocol before 2026-10-23 also failed before its first commit here.
  TestAMigrationIsOneCommit is that test. *)
procedure TLogDatabaseTests.TestAFailedMigrationChangesNothing;
var
   db: TLogDatabase;
   fn: string;
   raised: boolean;
   i: integer;
begin
   BeginTest('a migration that fails part way leaves the version and the columns as they were');
   fn := TempLogName('failedmigration.db');
   Scrub(fn);

   (* BUILT BY HAND, because it is broken on purpose: a schema-2 file with
     no message table at all. *)
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      for i := Low(LOG_V3_QSO_COLUMNS) to High(LOG_V3_QSO_COLUMNS) do
         begin
         db.Connection.ExecuteDirect(UTF8Encode('ALTER TABLE qso DROP COLUMN ' +
                                                string(LOG_V3_QSO_COLUMNS[i].Name)));
         end;
      db.Connection.ExecuteDirect('DROP TABLE message');
      db.Connection.ExecuteDirect('PRAGMA user_version = 2');
      db.Transaction.Commit;
   finally
      db.Free;
   end;

   raised := False;
   db := TLogDatabase.Create;
   try
      try
         db.Open(fn);
      except
         raised := True;
      end;
   finally
      (* What a crash leaves: nothing committed, the connection closed. *)
      db.Free;
   end;
   CheckTrue(raised, 'the open raises: the v4 ALTER has no table to alter');

   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(fn);
      CheckEquals(2, db.SchemaVersion, 'the version is still 2');
      CheckFalse(TestLogHasColumn(db, 'qso', 'my_source'),
                 'and the v3 columns the migration had added are rolled back');
      CheckFalse(TestLogHasColumn(db, 'qso', string(LOG_V3_QSO_COLUMNS[Low(LOG_V3_QSO_COLUMNS)].Name)),
                 'every one of them');
   finally
      db.Free;
   end;
   Scrub(fn);
end;

procedure TLogDatabaseTests.TestSnapshotIncludesCommitsStillInTheWAL;
var
   db: TLogDatabase;
   copy: TLogDatabase;
   fn: string;
   dest: string;
   q: TSQLQuery;
   verdict: TIntegrityResult;
begin
   BeginTest('a snapshot contains a commit that is still in the WAL');
   fn   := TempLogName('snapsrc.db');
   dest := TempLogName('snapdest.db');
   Scrub(fn);
   Scrub(dest);

   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      CheckEquals('wal', LowerCase(db.JournalMode),
                  'the fixture needs WAL -- without it this test proves nothing');

      db.Connection.ExecuteDirect(
         'INSERT INTO config (command, value, source) '
         + 'VALUES (''BACKUP PROBE'', ''in-the-wal'', ''test'')');
      db.Transaction.Commit;

      (* NO CHECKPOINT ON PURPOSE. The row is committed and durable, and it is
        exactly the kind of row a file copy of the .db would miss. *)
      db.SnapshotTo(dest);
   finally
      db.Free;
   end;

   CheckTrue(FileExists(dest), 'the snapshot exists on disk');

   copy := TLogDatabase.Create;
   try
      copy.Open(dest);

      (* It has to be a SOUND database, not merely a file that exists. *)
      verdict := copy.CheckIntegrity;
      CheckTrue(verdict.Ok, 'the snapshot passes its integrity check: '
                            + verdict.Report);

      q := TSQLQuery.Create(nil);
      try
         q.DataBase := copy.Connection;
         q.SQL.Text := 'SELECT value FROM config WHERE command = ''BACKUP PROBE''';
         q.Open;
         CheckFalse(q.EOF, 'the committed row is IN the snapshot -- a copy of '
                           + 'the .db alone would not have it');
         CheckEquals('in-the-wal', q.Fields[0].AsString, 'and it is the value written');
         q.Close;
      finally
         q.Free;
      end;
   finally
      copy.Free;
   end;

   Scrub(fn);
   Scrub(dest);
end;

procedure TLogDatabaseTests.TestSnapshotRefusesAnExistingDestination;
var
   db: TLogDatabase;
   fn: string;
   dest: string;
   raised: boolean;
begin
   (* SQLite will not overwrite, and neither will this -- said here so the
     message names the cause rather than only the file. It is why the caller
     stages to a new name and publishes afterwards: the previous backup must
     survive until the new one has been verified. *)
   BeginTest('a snapshot will not overwrite an existing file');
   fn   := TempLogName('snapsrc2.db');
   dest := TempLogName('snapdest2.db');
   Scrub(fn);
   Scrub(dest);

   raised := False;
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      db.SnapshotTo(dest);
      try
         db.SnapshotTo(dest);
      except
         on E: Exception do
            begin
            raised := True;
            end;
      end;
   finally
      db.Free;
   end;

   CheckTrue(raised, 'the second snapshot to the same name is refused');
   Scrub(fn);
   Scrub(dest);
end;

procedure TLogDatabaseTests.TestSnapshotRefusesAClosedLog;
var
   db: TLogDatabase;
   raised: boolean;
begin
   BeginTest('a closed log cannot be backed up');
   raised := False;
   db := TLogDatabase.Create;
   try
      try
         db.SnapshotTo(TempLogName('never.db'));
      except
         on E: Exception do
            begin
            raised := True;
            end;
      end;
   finally
      db.Free;
   end;
   CheckTrue(raised, 'it says so rather than producing an empty file');
end;

procedure TLogDatabaseTests.RunAllTests;
begin
   TestCreateNewMakesAFile;
   TestCreateNewRefusesToClobber;
   TestOpenRefusesAMissingFile;
   TestReopenKeepsSchemaVersion;
   TestCloseThenIsOpenIsFalse;

   TestEveryTableIsCreated;
   TestQsoCarriesTheEventSourceColumns;
   TestQsoCarriesEveryCrosswalkColumn;
   TestConfigIsKeyValueAndRoundTrips;
   TestMessageIsKeyedByKindModeAndKey;
   TestDupeIndexExists;

   TestConnectionPragmasActuallyApply;
   TestApplicationIdIsStamped;
   TestForeignDatabaseIsRefused;
   TestNewerSchemaIsRefused;

   TestIntegrityPassesOnAFreshLog;
   TestIntegrityReportsAClosedLog;

   TestWritablePassesOnAFreshLog;
   TestWritableReportsAClosedLog;
   TestWritableReportsAReadOnlyFile;
{$IFDEF UNIX}
   TestWritableReportsAReadOnlyFolder;
{$ENDIF}
   TestACleanCloseLeavesNoSidecar;
   TestAClosedLogOpensReadOnly;
   TestAnOlderLogGainsTheSessionTable;
   TestAStampBehindItsColumnsOpensCurrent;
   TestAFailedMigrationChangesNothing;
   TestAMigrationIsOneCommit;
   TestSnapshotIncludesCommitsStillInTheWAL;
   TestSnapshotRefusesAnExistingDestination;
   TestSnapshotRefusesAClosedLog;

   TestPEArchitectureOfTheSQLiteDLL;
   TestPEArchitectureOfSomethingThatIsNotPE;
   TestPEArchitectureOfAMissingFile;
   TestDiagnosisNamesAMissingLibrary;

   TestExportNamesFollowTheLogName;
   TestExportNamesKeepSpacesAndTheDirectory;
   TestExportNamesOfALogWithNoExtension;
   TestTwoLogsOfOneCallExportToTwoFiles;

   if (FDir <> '') and DirectoryExists(FDir) then
      begin
      RemoveDir(FDir);
      end;
end;

end.
