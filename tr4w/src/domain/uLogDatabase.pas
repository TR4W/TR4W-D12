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

(* ONE LOG, ONE FILE, ONE CONNECTION.  The first code in TR4W that opens a
  database.

  Design settled in docs\SQLITE_LOG_SCHEMA_PLAN.md; the DDL and the reasoning
  behind its shape are in uLogSchema.pas.  What this unit adds is the lifecycle
  and the failure reporting.

  CONNECTION LIFECYCLE (plan section 9b).  One connection per open log, created
  when the log opens and destroyed when it closes.  Nothing re-opens the file
  per QSO, per query or per screen refresh -- that is the classic way to make
  SQLite look slow, and it is the reason section 9a can say "do not build a
  cache" without hand-waving.  The two hot statements (insert a QSO, dupe-check
  a callsign) are prepared once by whatever owns them; this unit does not own
  them and deliberately has no opinion about them yet.

  A CONNECTION BELONGS TO ONE THREAD.  Not enforced here, because enforcing it
  would mean this unit knowing which thread is special, and the domain does not
  know a main thread exists (see uDomainState).  It is a precondition on the
  caller and it is written down in the plan.

  WHY THE DLL FAILURE IS DIAGNOSED RATHER THAN RE-RAISED.  FPC's binding is
  DYNAMIC -- sqlite3.inc declares Sqlite3Lib = 'sqlite3.dll' and resolves
  through LoadLibrary at run time -- so a missing or wrong-architecture DLL is a
  RUN-TIME failure, not a link error.  Windows reports a 32/64-bit mismatch as
  "the specified module could not be found", which sends the reader looking for
  a file that is sitting right there.  We ship a 64-bit DLL; a 32-bit one
  found on the path is the mismatch.  So on failure this
  unit reads the PE machine word out of the file it found and says what it is,
  which turns a half-hour into a sentence.

  CLAUDE.md's standing rule applies and is the reason this exists at all:
  prefer a REPORTED error over a silent fallback.  There is no fallback to make
  here -- without SQLite there is no log -- so the whole value is in the
  message. *)
unit uLogDatabase;

{$I ..\tr4w.inc}

interface

uses
   Classes, SysUtils, db, sqldb, sqlite3conn,
   uLogConnectionWatch;   (* a secondary connection's watchdog record *)

const
   (* HOW LONG A CONNECTION WAITS FOR ANOTHER ONE'S WRITE LOCK: 2 s.

     SET ON EVERY CONNECTION AT OPEN (ApplyPragmas, first statement) -- until
     2026-10-31 the main connection had NONE until the first commit after
     the WRL worker started, so a write meeting the worker's lock failed at
     once. Two seconds, because a worker transaction is milliseconds and a
     QSO waiting two seconds on the main thread is still a QSO logged, where
     failing is not; a lock held longer than that is not contention, it is
     a stuck holder, and the watchdog (uLogConnectionWatch, 3 s) and the
     startup dialog deal with that. A secondary connection, the junior
     partner, sets a shorter wait through TLogDatabase.BusyTimeoutMs.

     WHAT A BUSY TIMEOUT CANNOT DO, measured 2026-10-31: a connection whose
     read transaction began BEFORE another connection committed cannot
     upgrade it to a write. SQLite fails that write AT ONCE with
     SQLITE_BUSY_SNAPSHOT (517), timeout or not, because waiting cannot make
     the old snapshot current. sqldb leaves a read transaction open after
     every read through a statement it prepared for that call (a kept,
     prepared-once statement runs outside one), so this is the main
     connection's ordinary state after the startup walk; the cure is
     to end it before writing (TLogDatabase.EndTransaction, called by
     uLogStore's BeginMainWrite). That, not a missing timeout, is what failed
     on 2026-10-31 at startup and at close. *)
   LOG_BUSY_TIMEOUT_MS = 2000;

type
   (* What a short write-lock probe found -- see ProbeLogWriteLock. *)
   TLogLockProbe = (llpFree, llpHeld, llpUnknown);

(* IS THIS A "THE DATABASE IS LOCKED" FAILURE? SQLITE_BUSY (5) or
  SQLITE_LOCKED (6), extended codes included (BUSY_SNAPSHOT 517, BUSY_RECOVERY
  261, ...). Asked of the CODE, never the message text, so it holds in every
  language SQLite might one day speak. Recognises ESQLDatabaseError (every
  sqldb statement, and TLogConnection.ExecutePragma since 2026-10-31) and
  ELogDatabaseError, which carries the code through this unit's re-wraps.
  ONE COPY: uWRLWorker had its own until 2026-10-31. *)
function SQLiteIsBusy(E: Exception): boolean;

(* IS THIS THE STALE-SNAPSHOT FAILURE, SQLITE_BUSY_SNAPSHOT (517)? It fails
  at once, so trying again costs nothing once the read transaction has been
  ended (uLogStore.BeginMainWrite). Any OTHER busy failure has already waited
  the whole busy timeout, so trying again only doubles the freeze: the main
  thread gives up after ONE wait (NY4I, 2026-10-31: cap it at 2 s). *)
function SQLiteIsStaleSnapshot(E: Exception): boolean;

(* The SQLite extended result code an exception carries; 0 when none. *)
function SQLiteErrorCode(E: Exception): integer;

type
   (* WHAT KIND OF WRITE FAILURE, IF ANY (2026-11-18, NY4I: a full disk must
     not make the log unreadable). *)
   TLogWriteFailure = (
      lwfNone,        (* not a write-side failure: corruption, a constraint,
                         a busy log, no code at all -- whatever it is, it is
                         not "the disk would not take this write" *)
      lwfDiskFull,    (* SQLITE_FULL: the disk or the database is full *)
      lwfWriteError); (* the disk refused a write: SQLITE_IOERR on the write
                         side, or SQLITE_READONLY (the file or the medium
                         turned read-only under a running program) *)

(* IS THIS A FAILURE OF THE DISK TO TAKE A WRITE, and which? Asked of the
  CODE, like SQLiteIsBusy, never of the message. A database that failed one
  of these is still READABLE -- nothing in it is damaged -- so uLogStore
  makes the log read-only rather than closing it.

  NOT ONE OF THEM, deliberately: SQLITE_CORRUPT, SQLITE_NOTADB, and the IOERR
  codes that come from READING (IOERR_READ, IOERR_SHORT_READ) or say the file
  system is damaged (IOERR_CORRUPTFS) -- reading a damaged log is not safe,
  so those stand the store down as before. And code 0: an exception that
  carries no code cannot be told apart, so it is not called a write failure. *)
function SQLiteWriteFailure(E: Exception): TLogWriteFailure;

const
   (* PRAGMA synchronous answers a number: 0 OFF, 1 NORMAL, 2 FULL, 3 EXTRA.
     ApplyWritePragmas asks for FULL; anything weaker is warned about. *)
   LOG_SYNCHRONOUS_FULL = 2;

   (* The oldest SQLite this log works with, as SQLiteVersionNumber gives it:
     3.27.0, the first with VACUUM INTO, which every backup runs
     (TLogDatabase.SnapshotTo). *)
   LOG_MIN_SQLITE_VERSION = 3027000;

type
   (* One human-readable sentence per warning; empty when all is as intended. *)
   TLogDurabilityWarnings = array of string;

(* 'X.Y.Z' (what sqlite_version() answers) as X*1000000 + Y*1000 + Z, the
  shape of SQLITE_VERSION_NUMBER; 0 when the text is not that shape. A digit
  loop, not Val: nothing here needs a range-checked conversion beyond three
  small numbers, and a part above 999 is refused as "not that shape". *)
function SQLiteVersionNumber(const aVersion: string): integer;

(* IS THIS CONNECTION AS DURABLE AS TR4W ASKED FOR? (issue 351 (a),
  2026-11-21.) Pure: takes what the connection READ BACK and answers one
  sentence per shortfall, so the rule is pinned by uTestLogDatabase and the
  store only logs it.

    - synchronous below FULL on a WRITE connection (a read-only one never
      sets it, so it is not judged there);
    - journal_mode not 'wal' -- legal (SQLite refuses WAL on a network
      share and the log falls back to the rollback journal), but it changes
      locking and speed, so it is said;
    - an SQLite older than LOG_MIN_SQLITE_VERSION, or a version that cannot
      be read: the backup's VACUUM INTO would fail. *)
function LogDurabilityWarnings(const aJournalMode: string; aSynchronous: integer;
                               const aSQLiteVersion: string;
                               aReadOnly: boolean): TLogDurabilityWarnings;

(* CAN A WRITER TAKE THIS LOG NOW? A throwaway connection, no pragmas but the
  busy wait, BEGIN IMMEDIATE and an immediate ROLLBACK: it holds the write
  lock for no measurable time and writes nothing. llpHeld means another
  connection -- another thread or another process -- holds the write lock
  for longer than aWaitMs; llpUnknown means the probe itself failed (aDetail
  says why). Never opens a missing file (no create flag).

  NOTE: on a read-only FILE, BEGIN IMMEDIATE succeeds (measured 2026-09-17,
  see CheckWritable), so llpFree says "not locked", never "writable".
  And a connection's close can checkpoint and remove the -wal when it is the
  last one, so a caller that wants to report the sidecars looks first. *)
function ProbeLogWriteLock(const aFileName: string; aWaitMs: integer;
                           out aDetail: string): TLogLockProbe;

(* THE DATABASE THAT BELONGS TO A BINARY LOG -- beside it, same name, '.db'.

  IT LIVES HERE RATHER THAN IN uLogStore because uLogStore is scheduled for
  deletion at B5 and this rule is not: after the binary log stops being written
  the name is still how an existing log is found. A rule that outlives its unit
  should not be declared in it.

  A PARAMETER, NOT THE TR4W_LOG_FILENAME GLOBAL, so this unit keeps having no
  dependency on the program's globals -- which is what lets it be tested and
  what keeps the domain layer a domain layer. *)
function LogDatabaseFileName(const aBinaryLogPath: string): string;

type
   TLogExportKind = (lekADIF, lekCabrillo, lekCSV);

(* THE FILE AN EXPORT OF A LOG IS WRITTEN TO -- the log's own name, with the
  export's extension, in the log's directory (NY4I, 2026-10-26).

  ONE RULE FOR ALL THREE, so the .db, .log and .adi of a contest sort together.
  The Cabrillo used to be <MYCALL>.LOG, so every contest of an operator wrote
  the same file and the last export won. A log's name is unique per log (contest,
  start date, call), and the extensions are lowercase on every platform: case is
  real on Linux and macOS, and the .db is lowercase.

  aLogPath may carry any extension, or none; the extension is replaced. A
  PARAMETER for the same reason LogDatabaseFileName takes one. *)
function LogExportFileName(const aLogPath: string;
                           aKind: TLogExportKind): string;

(* A CONTEST'S SECOND EXPORT FILE (issue 272): the same name with -<aTag>
  before the extension, so "<log>-ft.adi" sorts beside "<log>.adi". The tag is
  the contest's (DistinctAdditionalExportFileTag) and is written as given; an
  empty tag answers the plain name, so the two files can never be one. *)
function LogExportFileNameTagged(const aLogPath: string;
                                 aKind: TLogExportKind;
                                 const aTag: string): string;

(* THE file: URI THAT OPENS aFileName IMMUTABLE -- see OpenToPeek. Public so
  the escaping is pinned by a test, the UNC form included. *)
function ImmutableURI(const aFileName: string): AnsiString;

const
   (* WHAT SQLITE MAY LEAVE BESIDE A DATABASE. The write-ahead log and its
     index, because every log runs in WAL mode (TLogDatabase.ApplyPragmas);
     and the rollback journal, which is what SQLite uses when it refuses WAL
     -- a network share, for one. Declared HERE, beside the database that
     makes them, since 2026-10-19: uLogImport had the only copy, and the peek
     (OpenToPeek) became its second reader. *)
   LOG_SIDECAR_SUFFIXES: array[0..2] of string = ('-wal', '-shm', '-journal');

(* The first sidecar of aDatabase that exists (its full name), or ''. *)
function LogSidecarPresent(const aDatabase: string): string;

type
   (* DOES THE CONTEST NAMED aContestType (the contest row's contest_type)
     KEEP ITS RECEIVED YEAR IN THE ZONE SLOT? -- issue 298, stage 1. *)
   TLogContestKeepsYearInZone = function(const aContestType: string): boolean;

var
   (* THE SCHEMA 6 MIGRATION'S ONE QUESTION, ANSWERED FROM OUTSIDE THE LEAF.

     The migration carries an existing log's received years from rcvd_zone
     into rcvd_year, and only for a contest whose zone slot holds a year (the
     European HF Championship and KVP). Which contest that is, is the
     contest registry's answer, and this unit is a domain leaf that cannot
     ask the registry -- so the answer is handed in. uLogStore assigns it in
     its initialization (uContestRegistry.ContestKeepsYearInZoneSlot over
     uContestNames.ContestFromName), so every Open in a program that links the
     store -- the store, the WRL worker, the tests -- asks the same rule.

     SINCE SCHEMA 7 (stage 2) it is asked of every log below 7: the re-carry
     overwrites a schema-6 log's rcvd_year from rcvd_zone for these contests.

     A GLOBAL, NOT A PROPERTY OF EACH TLogDatabase, so no opener can forget
     it. AND NIL FAILS CLOSED: a log below schema 7 is then refused by Open
     before anything changes (ELogDatabaseError), rather than migrated without
     its years and stamped current, after which nothing would ever carry them. *)
   LogContestKeepsYearInZone: TLogContestKeepsYearInZone = nil;

type
   (* TAKE A BACKUP OF aFileName, AS IT IS, BEFORE IT IS UPGRADED FROM SCHEMA
     aFromVersion TO aToVersion (NY4I, 2026-11-19). True only when a verified
     backup has been published; aReport says where it went, or why it was not
     written. See TLogDatabase.BeforeMigration. *)
   TLogBeforeMigration = function(const aFileName: string;
      aFromVersion, aToVersion: integer; out aReport: string): boolean;

type
   (* SQLiteCode: the extended result code of the failure it wraps, 0 when
     none -- kept so SQLiteIsBusy can answer through a re-wrap. *)
   ELogDatabaseError = class(Exception)
   public
      SQLiteCode: integer;
   end;

   (* A CONNECTION THAT CAN RUN A CONNECTION-LEVEL PRAGMA.

     Not a workaround -- it is FPC's own mechanism, reached the way FPC intends.
     TSQLite3Connection.execsql is PROTECTED and is the connector's
     transaction-free execution path: it is what BEGIN, COMMIT and ROLLBACK go
     through (sqlite3conn.pp:802-827), and what DoInternalConnect uses to apply
     PRAGMA foreign_keys from Params. A descendant is how a protected method is
     reached; that is what protected means.

     WHY THIS IS NEEDED AT ALL. TSQLConnection.ExecuteDirect cannot run these
     pragmas, and that is in the source rather than a quirk we measured --
     sqldb.pp:1492:

         if not ATransaction.Active then
           ATransaction.MaybeStartTransaction;

     It starts a transaction unconditionally, and SQLite refuses journal_mode
     and synchronous inside one (and silently ignores foreign_keys). Committing
     first does not help: ExecuteDirect opens a NEW transaction before running
     the statement.

     WHY NOT sqlite3_exec DIRECTLY, which is what this unit did until
     2026-09-01: because execsql already does it, takes a native `string`, and
     does the error handling -- reading SQLite's message, freeing it, and
     raising EDatabaseError. Calling the C function ourselves meant a PAnsiChar
     cast, a ppansichar out-parameter and a hand-rolled sqlite3_free in code
     that has no business owning any of it. NY4I asked why, given
     ExecuteDirect takes a string; the answer was that ExecuteDirect is the
     wrong method, not that a C call was unavoidable. *)
   TLogConnection = class(TSQLite3Connection)
   private
      FWatch: TLogConnectionWatch;
      (* True only on the short connection that creates the sidecars before a
        read-only open on macOS (CreateMissingSidecars). Every other
        connection switches SQLite's persistent WAL off when it connects. *)
      FKeepSidecars: boolean;
      procedure SetWatch(aWatch: TLogConnectionWatch);
      procedure SwitchOffPersistentWal;
      (* THE FAILURE OF AN execsql, AS ESQLDatabaseError WITH SQLite's
        EXTENDED CODE. execsql raises a plain EDatabaseError carrying the
        message only; the code is read back from the handle, the way the
        connector's own checkerror reads it. The message is unchanged. *)
      function CodedFailure(E: EDatabaseError): ESQLDatabaseError;
   protected
      (* THE WATCHDOG'S EYES (2026-10-31). sqldb's own transaction and
        connection hooks, overridden so a watched connection reports its
        transactions and its handle without any caller having to remember.
        AnsiString, not string: sqldb is compiled without the Unicode
        modeswitch, so its `string` is AnsiString and a UnicodeString here
        would not override. Unwatched (FWatch = nil, the main connection),
        each is the inherited method.

        AND A FAILURE OF ANY OF THE THREE CARRIES SQLite's CODE (2026-11-18).
        BEGIN, COMMIT and ROLLBACK go through execsql, which raises a plain
        EDatabaseError with no code -- so a COMMIT that met a full disk
        (measured: NY4I's D: drive, "EDatabaseError -- database or disk is
        full") could not be told from corruption, and a busy COMMIT could not
        be told from anything. Re-raised as ESQLDatabaseError, which descends
        from EDatabaseError, so every existing handler still matches. *)
      procedure DoInternalConnect; override;
      procedure DoInternalDisconnect; override;
      function StartDBTransaction(trans: TSQLHandle; aParams: AnsiString): boolean; override;
      function Commit(trans: TSQLHandle): boolean; override;
      function RollBack(trans: TSQLHandle): boolean; override;
   public
      (* ANSISTRING, matching execsql's own parameter exactly. Declaring it
        `string` -- which tr4w.inc makes UTF-16 -- narrows on every call.

        RAISES ESQLDatabaseError CARRYING SQLite's EXTENDED CODE since
        2026-10-31. execsql raises a plain EDatabaseError with the message
        only, so "database is locked" from a pragma, BEGIN or COMMIT could not
        be told from any other failure without matching text. The message is
        unchanged; ESQLDatabaseError descends from EDatabaseError, so every
        existing handler still matches. *)
      procedure ExecutePragma(const aSQL: AnsiString);

      (* The watch this connection reports to; nil (the default) for none.
        Set by the owning thread, before or after Open. *)
      property Watch: TLogConnectionWatch read FWatch write SetWatch;
   end;

   (* The outcome of CheckIntegrity.  A record and not a boolean because the
     answer an operator needs is WHICH check failed and what it said -- SQLite's
     own messages are specific and throwing them away to return False would be
     the silent-downgrade mistake this tree keeps finding. *)
   TIntegrityResult = record
      Ok: boolean;
      (* Empty when Ok. Otherwise one line per problem, already human-readable. *)
      Report: string;
   end;

   (* An open contest log.  Owns its connection and its transaction; owns no
     queries, because the statements that matter are prepared by the mapper
     that uses them. *)
   TLogDatabase = class(TObject)
   private
      FConnection: TLogConnection;
      FTransaction: TSQLTransaction;
      FFileName: string;
      FJournalMode: string;
      (* PRAGMA synchronous read back on a write connection; -1 when not
        read (a read-only connection never sets it). *)
      FSynchronous: integer;
      (* sqlite_version() of the library this process loaded. *)
      FSQLiteVersion: string;
      (* What the last CheckWritable failure was, by code (lwfNone when it
        passed, or failed in a way that is not the disk's). *)
      FWritableFailure: TLogWriteFailure;
      FForeignKeysEnforced: boolean;
      FReadOnly: boolean;
      (* Opened by OpenToPeek's immutable branch: the connection names a
        file: URI. *)
      FImmutable: boolean;
      FBusyTimeoutMs: integer;
      FBeforeMigration: TLogBeforeMigration;

      (* Both open paths refuse a missing file with the same sentence. One
        copy, because two would drift. *)
      procedure RefuseAMissingFile(const aFileName: string);
      (* Open's first step when BeforeMigration is assigned: an older log is
        backed up, or the open is refused, before anything touches it. *)
      procedure BackUpAnOlderLog(const aFileName: string);
      procedure OpenConnection(const aFileName: string);
      procedure ApplySchema;
      procedure MigrateSchema;
      (* Schema 11: qso rebuilt without LOG_V11_DROPPED_QSO_COLUMNS, inside
        MigrateSchema's transaction. aCopyList is every kept column, quoted. *)
      procedure RebuildQsoTable(const aCopyList: AnsiString);
      procedure ApplyPragmas;
      (* The half of ApplyPragmas that writes to the file. Not run read-only. *)
      procedure ApplyWritePragmas;
      procedure StampIdentity;
      procedure VerifyIdentity;

      (* PRAGMA takes no parameter markers, so these are the only places SQL is
        built by formatting.  Every caller passes a constant from this unit or
        from uLogSchema -- never anything from a file or an operator. *)
      (* ANSISTRING for the same reason the schema statements are -- this is the
        type sqldb and the SQLite C API actually take. *)
      function PragmaAsInteger(const aPragma: AnsiString): integer;
      function PragmaAsString(const aPragma: AnsiString): AnsiString;
      function PragmaRowsAsText(const aPragma, aSeparator: AnsiString): AnsiString;
      procedure ExecPragma(const aPragma: AnsiString);

      (* The connection-level pragmas, executed BENEATH sqldb.  See its
        implementation: they cannot be set through sqldb at all. *)
      procedure ExecPragmaRaw(const aPragma: AnsiString);
   public
      constructor Create;
      destructor Destroy; override;

      (* SQLDB OPENS A TRANSACTION IMPLICITLY ON THE FIRST STATEMENT, and it does
        not close it -- so commit whatever is open. A no-op when none is.

        PUBLIC SINCE 2026-10-31, for the main connection's writes: a read
        transaction left open by sqldb holds a snapshot, and a write from an
        old snapshot fails at once with SQLITE_BUSY_SNAPSHOT once another
        connection has committed (see LOG_BUSY_TIMEOUT_MS). Ending it first
        gives the write a current snapshot. It COMMITS: anything written and
        not yet committed is committed with it, which is the precedent
        TLogRepository.BeginBatchUpdate set. Commit closes the datasets on the
        transaction, so it must not run with a sequential cursor open. *)
      procedure EndTransaction;

      (* Create a NEW log and apply the schema.  REFUSES an existing file: a
        contest log is the operator's only copy of a weekend, and "create"
        silently truncating one is not a risk worth taking for the convenience
        of not asking. *)
      procedure CreateNew(const aFileName: string);

      (* Open an EXISTING log.  Refuses a missing file for the same reason in
        reverse: SQLite would helpfully create an empty database, and an empty
        log that opens cleanly is worse than an error.

        AN OLDER LOG IS BACKED UP BEFORE IT IS UPGRADED, when BeforeMigration
        is assigned (NY4I, 2026-11-19). Before the write connection exists --
        before journal_mode = WAL touches the header -- the file is opened
        read-only and its user_version read. Below LOG_SCHEMA_VERSION,
        BeforeMigration is asked to publish a backup of it; if it answers
        False, Open raises ELogDatabaseError naming the two versions and its
        report, and the file has not been written at all. *)
      procedure Open(const aFileName: string);

      (* THE BACKUP AN OLDER LOG TAKES BEFORE Open UPGRADES IT; nil (the
        default) takes none, which is this leaf's behaviour for a test or a
        tool that opens a file it made itself. THE STORE ASSIGNS IT
        (uLogStore.OpenExistingLog), so every log the program opens for the
        operator is covered. A per-instance property and not a global like
        LogContestKeepsYearInZone ON PURPOSE: the program's answer writes
        into the settings directory's backup folder, and the unit tests open
        dozens of downgraded logs that must never write there. Set before
        Open. *)
      property BeforeMigration: TLogBeforeMigration read FBeforeMigration
                                                    write FBeforeMigration;

      (* OPEN AN EXISTING LOG WITHOUT WRITING ONE BYTE OF IT.

        FOR EXAMINING A FILE YOU MUST NOT DISTURB -- a staged backup about to
        be published, which is the only caller today (uLogBackup). Open above
        is fail-closed by design and stays exactly as it is; this is a second
        door, not a relaxation of that one.

        WHY IT HAD TO EXIST (measured 2026-09-18, fixed 2026-09-19). The
        backup verifier opened the staged snapshot through Open, and Open
        WRITES: ApplyPragmas sets journal_mode = WAL, and MigrateSchema may
        add a table. Header bytes 18, 19, 27 and 95 went 1 to 2 on every
        verification, so the file published as the backup was not the file
        SQLite had snapshotted. A verifier that modifies the thing it is
        verifying has checked something other than what it hands on.

        WHAT MAKES IT READ-ONLY, and all three parts are needed:

          - the connector's own read-only path, OpenFlags = [sofReadOnly],
            which is sqlite3_open_v2 with SQLITE_OPEN_READONLY. SQLite itself
            refuses every write on such a connection, so this is a guarantee
            rather than a promise about what the code below happens to do.
          - NO journal_mode and NO synchronous. Those are the write-side
            pragmas; journal_mode = WAL is the one that rewrote the header.
            foreign_keys is still set, because it is per-connection state and
            writes nothing.
          - NO MigrateSchema. An old snapshot is examined as it is; bringing
            it forward is the publisher's job, not the inspector's.

        AND NO -wal OR -shm IS LEFT BESIDE THE FILE. A snapshot comes out of
        VACUUM INTO in rollback-journal mode, and a read-only connection to a
        non-WAL database creates neither sidecar. Pinned by a test rather than
        reasoned about, because "SQLite probably will not" is how the first
        version of this got it wrong.

        Refuses a missing file for the same reason Open does. *)
      procedure OpenReadOnly(const aFileName: string);

      (* GLANCE AT A LOG: READ-ONLY, NO LOCK KEPT, NOTHING LEFT BESIDE IT.

        For a look at a log somebody may or may not have open -- the New
        Contest dialog's Last Contest button is the caller (uLogFileFacts).
        Refuses a missing file; verifies identity; never migrates, so a
        schema-2 log stays schema 2.

        WHY NOT SIMPLY OpenReadOnly. On a WAL-mode log -- which every log
        this program writes is -- a read-only connection still makes SQLite
        create <file>-wal and <file>-shm, and it cannot checkpoint, so it
        leaves both behind. Measured 2026-10-19 (uTestLatestContest): the .db
        byte-identical, two new sidecars.

        SO A LOG WITH NO SIDECAR IS OPENED immutable=1 (sqlite.org/uri.html):
        no lock, no WAL, no sidecar. A log WITH any sidecar (-wal, -shm or
        -journal; LogSidecarPresent) is open elsewhere, or was not closed
        cleanly, and immutable would read past what the sidecar holds -- the
        WAL's committed frames, or a hot journal's undo of a torn write --
        so it is read through OpenReadOnly instead. The decision is HERE and
        not at the caller, because which sidecar makes immutable unsafe is a
        fact about SQLite, and a caller that checked only -wal (the first
        version did) would read a rollback-journal log mid-write.

        THE WINDOW THAT REMAINS, and why it is accepted. A writer can open the
        file between the sidecar check and the end of the read. In WAL mode
        its writes go to the -wal and the main file changes only at a
        checkpoint; in DELETE mode it changes the main file under a lock that
        an immutable reader does not take. Either way the peek can read a
        page mid-change: SQLite then reports corruption (an exception the
        caller already turns into "not described") or, rarely, returns a value
        a moment out of date. It cannot harm the writer -- the peek writes
        nothing and locks nothing -- and the read is two statements long. A
        caption that is wrong for one showing of a dialog is the whole cost;
        locking the file to rule it out would be a peek that can block a
        live log, which is worse. *)
      procedure OpenToPeek(const aFileName: string);

      (* THE CONNECTION LAYER WITHOUT THE CONTEST LOG'S SCHEMA OR IDENTITY
        (stage W2, 2026-11-22). For a SQLite file that is NOT a contest log --
        today the multi-op server's own database (uServerWireStore) -- and which
        therefore must not be judged by the 'TR4W' application id or the
        station's user_version, nor migrated.

        What it DOES do is what every connection here gets from OpenConnection:
        the busy timeout, foreign_keys read back and, unless aReadOnly,
        synchronous = FULL and journal_mode = WAL read back. Creates the file
        when it is missing and aReadOnly is False (DefaultOpenFlags); a
        read-only open of a missing file is refused, like OpenReadOnly. The
        caller asks its own identity questions through Connection, and calls
        Close. A read-only open writes nothing, so a file that turns out not to
        be the caller's is left as it was found. *)
      procedure OpenWithoutIdentity(const aFileName: string; aReadOnly: boolean);

      procedure Close;
      function IsOpen: boolean;

      (* ROLL BACK THE OPEN TRANSACTION -- INCLUDING ONE SQLITE HAS ALREADY
        ENDED. A no-op when sqldb holds none.

        SQLite may roll a transaction back BY ITSELF on SQLITE_FULL, IOERR,
        NOMEM or BUSY ("may or may not", sqlite.org/lang_transaction.html).
        sqldb is not told: it still holds its transaction Active, so its
        ROLLBACK then fails with "cannot rollback - no transaction is active"
        and it STAYS Active. Measured 2026-10-14 with a RAISE(ROLLBACK)
        trigger: the error a batch reported was that one instead of the real
        failure, the repository stayed "in a batch" for good, and the close
        raised as well -- which, inside uLogStore.Disable, escapes the very
        handler that reports the failure.

        So when sqldb's ROLLBACK fails, ask SQLite whether it still has a
        transaction: a raw BEGIN succeeds only if it does NOT. If it
        succeeds, sqldb's ROLLBACK is repeated and now ends both, and the
        state agrees again. If BEGIN fails, the transaction was real and the
        original failure is raised. No message text is matched. *)
      procedure Rollback;

      (* PRAGMA user_version.  0 means "no schema", which is what an empty file
        reports -- so it is also how a caller detects a database that is not
        one of ours. *)
      function SchemaVersion: integer;

      (* PRAGMA integrity_check + foreign_key_check, and a WAL checkpoint first
        so recent writes are actually visible to it.  Reports; never repairs.

        Call it on OPEN as well as after a backup: a log opened after a crash
        should be looked at before it is written to. *)
      function CheckIntegrity: TIntegrityResult;

      (* CAN THIS LOG ACTUALLY BE WRITTEN TO?  Asked ON OPEN, beside the
        integrity check, because the two answer the same question from
        different sides: integrity says the file is not damaged, this says the
        file will accept the next QSO.

        NY4I, 2026-09-17: *"ensuring the database is writable isn't a bad
        idea."*

        IT IS THE CHEAPEST MOMENT TO FIND OUT.  SQLite opens a read-only file
        perfectly happily and fails only when something tries to write -- which
        in a contest is the first QSO, at the worst possible time.  A log that
        cannot be written to is not a log, and the operator needs to be told
        while the answer still costs them nothing.

        THREE CHECKS, BECAUSE THERE ARE THREE WAYS TO BE UNWRITABLE.  The
        DIRECTORY must accept files: this database runs in WAL mode, so SQLite
        has to create -wal and -shm BESIDE it, and a perfectly writable .db in
        a read-only directory still cannot journal.  Next the read-only
        ATTRIBUTE, which is the ordinary case and costs nothing to ask.  Last
        the file itself.

        THE LAST ONE IS A WRITE, AND IT HAS TO BE.  There is no way to prove a
        file will accept a write except by writing.  It is the most inert write
        available -- user_version read and then set back to the value it just
        had -- so it changes no state, no row and no schema, and it is safe on
        an operator's live log.  A lock probe was tried first and MEASURED NOT
        TO WORK: SQLite lets BEGIN IMMEDIATE succeed on a read-only file and
        raises only on the first page write.  See the body.

        Reports; never repairs.  Same record as CheckIntegrity, for the same
        reason: which check failed and what it said is the part that helps. *)
      function CheckWritable: TIntegrityResult;

      (* A CONSISTENT COPY OF THE OPEN DATABASE, at aDestination.

        NOT A FILE COPY, and the difference is the whole point. This database
        runs in WAL mode, so a just-logged QSO can be in the -wal file and not
        in the .db at all -- copying the .db alone produces a backup that is
        missing exactly the contacts an operator most wants back. Copying a
        live .db can also catch it mid-write and yield a torn file that opens
        and then fails a check.

        VACUUM INTO, not the C backup API. It is one SQL statement, it takes a
        read lock for the duration so the result is a point-in-time snapshot
        INCLUDING committed WAL content, and it needs no new binding to
        sqlite3.dll -- which is the standing rule here (see CLAUDE.md).
        SQLite 3.27 and later; the shipped library is 3.53.

        IT RUNS ON A SEPARATE READ-ONLY CONNECTION TO THIS FILE, NEVER ON
        THIS ONE: a VACUUM resets the schemas of the connection that runs it,
        which permanently breaks every statement this connection has kept
        prepared. The implementation has the detail. The copy therefore holds
        what is COMMITTED, and this connection's open transaction, if any,
        neither blocks it nor is ended by it.

        The destination must NOT exist: SQLite refuses rather than overwrite,
        which is the right default and is why the caller stages to a new name
        and publishes afterwards.

        Raises ELogDatabaseError with SQLite's own message on failure. *)
      procedure SnapshotTo(const aDestination: string; aStationLog: boolean = True);

      property FileName: string read FFileName;
      (* What journal_mode actually came back -- 'wal' normally, 'delete' when
        SQLite refused WAL (a network share). Worth reading before concluding
        anything about locking or speed. *)
      property JournalMode: string read FJournalMode;

      (* PRAGMA synchronous as READ BACK after ApplyWritePragmas set FULL
        (2 = FULL); -1 on a read-only connection, which does not set it.
        Judged by LogDurabilityWarnings (issue 351). *)
      property Synchronous: integer read FSynchronous;

      (* sqlite_version() of the loaded library, read at open through plain
        SQL -- no new binding. Logged by the store at startup. *)
      property SQLiteVersion: string read FSQLiteVersion;

      (* WHY THE LAST CheckWritable FAILED, BY CODE: lwfDiskFull or
        lwfWriteError when its write was refused by the disk, lwfWriteError
        for a read-only folder or file attribute, lwfNone when it passed or
        failed some other way (busy, no code). Set by every CheckWritable;
        read by the store to decide a read-only reopen (issue 351 (c)). *)
      property WritableFailure: TLogWriteFailure read FWritableFailure;

      (* True when this connection was opened by OpenReadOnly or OpenToPeek. Read by
        CheckIntegrity, which cannot checkpoint a file it may not write. *)
      property IsReadOnly: boolean read FReadOnly;

      (* Whether foreign key enforcement is actually ON, read back rather than
        assumed. See ApplyPragmas for why that distinction is not pedantry. *)
      property ForeignKeysEnforced: boolean read FForeignKeysEnforced;

      property Connection: TLogConnection read FConnection;
      property Transaction: TSQLTransaction read FTransaction;

      (* The busy wait this connection is given at open, in ms. Defaults to
        LOG_BUSY_TIMEOUT_MS; a secondary connection sets less (it is the
        junior partner and retries itself), a test sets a few ms so nothing
        sleeps. Read at open: set it before Open. *)
      property BusyTimeoutMs: integer read FBusyTimeoutMs write FBusyTimeoutMs;
   end;

(* The architecture of a Windows PE file -- 'i386', 'x86-64', 'ARM64', an
  'unknown (0x....)' for a machine word we do not name, or '' when the file is
  not a PE at all (which includes "does not exist").

  Pure file reading, and separated out precisely so it can be tested: the
  failure it explains needs a broken installation to reproduce, and a test
  cannot have one.  It can, however, point this at any two binaries and check
  the answers, which is what test\unit\uTestLogDatabase.pas does. *)
function DescribePEArchitecture(const aFileName: string): string;

(* What this build is, in the same spelling DescribePEArchitecture returns, so
  the two can be compared and quoted in one sentence. *)
function BuildArchitecture: string;

(* Why SQLite probably did not load.  Takes the FULL PATH of the library to
  examine rather than a directory to search: the caller already knows where the
  file should be (uAppPaths does), and a routine that re-derives it would be a
  second opinion about the install layout.  Returns a sentence for a human;
  never raises. *)
function DiagnoseSQLiteLoad(const aLibraryPath: string): string;

(* Where the library should be.  Separated so the message and the load agree
  about one path rather than each working it out. *)
function SQLiteLibraryPath: string;

(* WHY A LOG COULD NOT BE OPENED, in a sentence for a human.

  IT IS NOT "DiagnoseSQLiteLoad" ANY MORE, and the rename is the fix.  That
  routine assumed every open failure was a failure to LOAD SQLITE, so it
  reported the library as missing whatever had actually gone wrong -- and on
  Linux it reported a file called sqlite3.dll, which cannot exist there.

  THE ASSUMPTION IS BACKWARDS.  An ESQLDatabaseError saying "unable to open
  database file" is raised BY SQLITE, so reaching it proves the library loaded.
  The cause is almost always the PATH: a directory that does not exist, or one
  that cannot be written.

  NY4I hit exactly that on a fresh Debian 13 running the AppImage (2026-09-10).
  The real cause was in the same log four lines further down -- a cty.dat
  download failing with "Read-only file system" -- because an AppImage mounts
  itself read-only and the contest log was being created beside the binary.
  The message sent him to install a library that was already there.

  Never raises. *)
function DiagnoseLogOpenFailure(const aFileName: string): string;

const
   (* THE NAME THIS PLATFORM'S LOADER ACTUALLY ASKS FOR.  A hardcoded
     'sqlite3.dll' is the exact class of defect CLAUDE.md calls out: a library
     NAME that is really an assumption about the operating system.  The Linux
     spelling is the versioned soname because the bare symlink ships only in
     the -dev package -- see the initialization section, which sets the same
     name on FPC's own binding. *)
   SQLITE_LIBRARY_NAME =
      {$IF DEFINED(WINDOWS)} 'sqlite3.dll'
      {$ELSEIF DEFINED(DARWIN)} 'libsqlite3.dylib'
      {$ELSE} 'libsqlite3.so.0'
      {$IFEND};


implementation

uses
   uLogSchema, uAppPaths,
   (* SQLiteDefaultLibrary off Windows -- see the initialization section --
     and, on every platform since 2026-10-31, sqlite3_extended_errcode for
     ExecutePragma. FPC's OWN binding, the one sqlite3conn's checkerror calls
     for exactly this; already loaded whenever a connection is open, so it is
     not a new DLL binding. *)
   sqlite3dyn;

function LogDatabaseFileName(const aBinaryLogPath: string): string;
begin
   Result := ChangeFileExt(aBinaryLogPath, '.db');
end;

function LogExportFileName(const aLogPath: string;
                           aKind: TLogExportKind): string;
const
   EXPORT_EXTENSION: array [TLogExportKind] of string =
      ('.adi', '.log', '.csv');
begin
   Result := ChangeFileExt(aLogPath, EXPORT_EXTENSION[aKind]);
end;

function LogExportFileNameTagged(const aLogPath: string;
                                 aKind: TLogExportKind;
                                 const aTag: string): string;
begin
   if aTag = '' then
      begin
      Result := LogExportFileName(aLogPath, aKind);
      Exit;
      end;
   Result := LogExportFileName(ChangeFileExt(aLogPath, '') + '-' + aTag, aKind);
end;

function TLogConnection.CodedFailure(E: EDatabaseError): ESQLDatabaseError;
begin
   (* '%s' as the format, never the message itself: SQLite's text may
     contain a '%'. *)
   Result := ESQLDatabaseError.CreateFmt('%s', [E.Message], nil,
      sqlite3_extended_errcode(Handle), '');
end;

procedure TLogConnection.ExecutePragma(const aSQL: AnsiString);
begin
   (* `execsql` is protected on the ancestor, which is the whole point of
     this class. Its failure carries the message only -- see CodedFailure. *)
   try
      execsql(aSQL);
   except
      on E: EDatabaseError do
         begin
         raise CodedFailure(E);
         end;
   end;
end;

procedure TLogConnection.SetWatch(aWatch: TLogConnectionWatch);
begin
   if (FWatch <> nil) and Connected then
      begin
      FWatch.Detach;
      end;
   FWatch := aWatch;
   if (FWatch <> nil) and Connected then
      begin
      FWatch.Attach(Handle);
      end;
end;

(* A CLEAN CLOSE REMOVES -wal AND -shm. That is SQLite's documented default,
  and this program relies on it (an import is published by rename, a restore
  moves a log aside, a peek asks whether a sidecar is there). APPLE'S SQLite
  turns "persistent WAL" ON, so on macOS both files stayed after every close
  (measured 2026-11-30, SQLite 3.43.2 and 3.54.0). It is a setting of each
  connection, and with two writers the last one to close decided, so it is set
  here for all of them. Where it is already off this changes nothing.

  sqlite3_file_control through FPC's own sqlite3dyn, already loaded for the
  open connection; sqldb has no method for it. The PAnsiChar is the C API's
  own parameter. *)
procedure TLogConnection.SwitchOffPersistentWal;
const
   MAIN_DATABASE: AnsiString = 'main';
var
   persist: integer;
begin
   persist := 0;
   sqlite3_file_control(psqlite3(Handle), PAnsiChar(MAIN_DATABASE),
                        SQLITE_FCNTL_PERSIST_WAL, @persist);
end;

var
   GSqliteLock: TRTLCriticalSection;
   GSqliteHeld: boolean = False;

(* THE SQLite LIBRARY IS LOADED ONCE, BY ONE THREAD, AND STAYS (issue 536).

  FPC loads it for the first connection and unloads it after the last, by a count and
  no lock (sqlite3.inc, TryInitializeSqlite). A second thread that opened a log in that
  moment found the count above zero and called a function that was not there yet, or
  not any more: an access violation, or a hang. Measured with
  test/bench/bench_log_open: 120 of 120 fresh starts with two or four threads.

  So the first connection takes a use of its own, under a lock, and never gives it
  back: the count cannot be zero again, and nobody else is ever the first or the last.
  A library that will not load raises here what the connector would have raised. *)
procedure HoldSqliteLibrary;
begin
   EnterCriticalSection(GSqliteLock);
   try
      if not GSqliteHeld then
         begin
         InitializeSqlite;
         GSqliteHeld := True;
         end;
   finally
      LeaveCriticalSection(GSqliteLock);
   end;
end;

procedure TLogConnection.DoInternalConnect;
begin
   HoldSqliteLibrary;
   inherited DoInternalConnect;
   if not FKeepSidecars then
      begin
      SwitchOffPersistentWal;
      end;
   if FWatch <> nil then
      begin
      FWatch.Attach(Handle);
      end;
end;

procedure TLogConnection.DoInternalDisconnect;
begin
   (* DETACHED FIRST, under the watch's lock, so a watchdog interrupt can
     never reach a handle sqlite3_close is about to free. *)
   if FWatch <> nil then
      begin
      FWatch.Detach;
      end;
   inherited DoInternalDisconnect;
end;

function TLogConnection.StartDBTransaction(trans: TSQLHandle;
                                           aParams: AnsiString): boolean;
begin
   try
      Result := inherited StartDBTransaction(trans, aParams);
   except
      on E: EDatabaseError do
         begin
         if E is ESQLDatabaseError then
            begin
            raise;
            end;
         raise CodedFailure(E);
         end;
   end;
   if FWatch <> nil then
      begin
      FWatch.TransactionBegan;
      end;
end;

function TLogConnection.Commit(trans: TSQLHandle): boolean;
begin
   (* Ended only when the COMMIT succeeded: a failed one leaves the
     transaction open, and the watch must go on seeing it. *)
   try
      Result := inherited Commit(trans);
   except
      on E: EDatabaseError do
         begin
         if E is ESQLDatabaseError then
            begin
            raise;
            end;
         raise CodedFailure(E);
         end;
   end;
   if FWatch <> nil then
      begin
      FWatch.TransactionEnded;
      end;
end;

function TLogConnection.RollBack(trans: TSQLHandle): boolean;
begin
   try
      Result := inherited RollBack(trans);
   except
      on E: EDatabaseError do
         begin
         if E is ESQLDatabaseError then
            begin
            raise;
            end;
         raise CodedFailure(E);
         end;
   end;
   if FWatch <> nil then
      begin
      FWatch.TransactionEnded;
      end;
end;

function SQLiteErrorCode(E: Exception): integer;
begin
   Result := 0;
   if E is ESQLDatabaseError then
      begin
      Result := ESQLDatabaseError(E).ErrorCode;
      end
   else if E is ELogDatabaseError then
      begin
      Result := ELogDatabaseError(E).SQLiteCode;
      end;
end;

function SQLiteIsBusy(E: Exception): boolean;
var
   primary: integer;
begin
   (* The primary code is the low byte of the extended one. *)
   primary := SQLiteErrorCode(E) and $FF;
   Result := (primary = SQLITE_BUSY) or (primary = SQLITE_LOCKED);
end;

function SQLiteIsStaleSnapshot(E: Exception): boolean;
const
   (* SQLITE_BUSY (5) | (2 shl 8): sqlite3dyn does not name the extended code. *)
   SQLITE_BUSY_SNAPSHOT = 517;
begin
   Result := SQLiteErrorCode(E) = SQLITE_BUSY_SNAPSHOT;
end;

function SQLiteWriteFailure(E: Exception): TLogWriteFailure;
const
   (* SQLITE_IOERR (10) | (33 shl 8): this binding does not name it. *)
   SQLITE_IOERR_CORRUPTFS = 8458;
var
   code, primary: integer;
begin
   Result := lwfNone;
   code := SQLiteErrorCode(E);
   (* The primary code is the low byte of the extended one. *)
   primary := code and $FF;
   if primary = SQLITE_FULL then
      begin
      Result := lwfDiskFull;
      end
   else if primary = SQLITE_READONLY then
      begin
      Result := lwfWriteError;
      end
   else if (primary = SQLITE_IOERR)             and
           (code <> SQLITE_IOERR_READ)          and
           (code <> SQLITE_IOERR_SHORT_READ)    and
           (code <> SQLITE_IOERR_CORRUPTFS) then
      begin
      Result := lwfWriteError;
      end;
end;

function SQLiteVersionNumber(const aVersion: string): integer;
var
   parts: array[0..2] of integer;
   part, digits, i: integer;
   c: Char;
begin
   Result := 0;
   parts[0] := 0;
   parts[1] := 0;
   parts[2] := 0;
   part := 0;
   digits := 0;
   for i := 1 to Length(aVersion) do
      begin
      c := aVersion[i];
      if (c >= '0') and (c <= '9') then
         begin
         parts[part] := parts[part] * 10 + (Ord(c) - Ord('0'));
         inc(digits);
         if parts[part] > 999 then
            begin
            Exit;
            end;
         end
      else if c = '.' then
         begin
         if (digits = 0) or (part = 2) then
            begin
            Exit;
            end;
         inc(part);
         digits := 0;
         end
      else
         begin
         Exit;
         end;
      end;
   (* Three parts, each with a digit. *)
   if (part <> 2) or (digits = 0) then
      begin
      Exit;
      end;
   Result := parts[0] * 1000000 + parts[1] * 1000 + parts[2];
end;

function LogDurabilityWarnings(const aJournalMode: string; aSynchronous: integer;
                               const aSQLiteVersion: string;
                               aReadOnly: boolean): TLogDurabilityWarnings;

   procedure Add(const aText: string);
   begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := aText;
   end;

var
   version: integer;
begin
   SetLength(Result, 0);

   if (not aReadOnly) and (aSynchronous < LOG_SYNCHRONOUS_FULL) then
      begin
      Add(Format('synchronous reads back as %d, weaker than FULL (%d): the ' +
                 'most recent QSOs can be lost on a power failure',
                 [aSynchronous, LOG_SYNCHRONOUS_FULL]));
      end;

   if LowerCase(aJournalMode) <> 'wal' then
      begin
      Add(Format('journal_mode is "%s", not WAL -- expected when the log is ' +
                 'on a network share, which refuses WAL; locking and speed ' +
                 'differ from a local log', [aJournalMode]));
      end;

   version := SQLiteVersionNumber(aSQLiteVersion);
   if version = 0 then
      begin
      Add(Format('the SQLite version "%s" could not be read', [aSQLiteVersion]));
      end
   else if version < LOG_MIN_SQLITE_VERSION then
      begin
      Add(Format('SQLite %s is older than 3.27.0: the log backup (VACUUM ' +
                 'INTO) will fail', [aSQLiteVersion]));
      end;
end;

function ProbeLogWriteLock(const aFileName: string; aWaitMs: integer;
                           out aDetail: string): TLogLockProbe;
var
   probe: TLogConnection;
begin
   aDetail := '';
   if not FileExists(aFileName) then
      begin
      Result := llpUnknown;
      aDetail := Format('There is no log at "%s".', [aFileName]);
      Exit;
      end;

   probe := TLogConnection.Create(nil);
   try
      (* UTF-8, as OpenConnection explains. READ-WRITE WITHOUT CREATE, so a
        file deleted since the check above is not re-made empty. *)
      probe.DatabaseName := AnsiString(aFileName);
      probe.OpenFlags := [sofReadWrite];
      try
         probe.Open;
         probe.ExecutePragma(AnsiString(Format('PRAGMA busy_timeout = %d', [aWaitMs])));
         probe.ExecutePragma('BEGIN IMMEDIATE');
         probe.ExecutePragma('ROLLBACK');
         Result := llpFree;
      except
         on E: Exception do
            begin
            aDetail := E.Message;
            if SQLiteIsBusy(E) then
               begin
               Result := llpHeld;
               end
            else
               begin
               Result := llpUnknown;
               end;
            end;
      end;
   finally
      probe.Free;
   end;
end;

(* ---------------------------------------------------------------------------
  PE architecture
  --------------------------------------------------------------------------- *)

const
   (* The three machine words that can matter to this program.  From the PE
     specification's IMAGE_FILE_HEADER.Machine. *)
   IMAGE_FILE_MACHINE_I386  = $014C;
   IMAGE_FILE_MACHINE_AMD64 = $8664;
   IMAGE_FILE_MACHINE_ARM64 = $AA64;

function DescribePEArchitecture(const aFileName: string): string;
var
   fs: TFileStream;
   mzSignature: word;
   peOffset: longword;
   peSignature: longword;
   machine: word;
begin
   Result := '';

   if not FileExists(aFileName) then
      begin
      Exit;
      end;

   try
      (* EXPLICIT, at a genuine boundary. The RTL's file API is AnsiString and
        FPC treats it as the file-system codepage, which on this build is UTF-8
        -- so this is the conversion that was happening anyway, said out loud.
        CLAUDE.md's done-criterion allows the cast exactly here. *)
      fs := TFileStream.Create(AnsiString(aFileName), fmOpenRead or fmShareDenyNone);
      try
         (* 'MZ', then the PE header offset at 0x3C, then 'PE\0\0', then the
           machine word.  Each step is checked because this function is handed
           whatever file happened to be at the path -- including, on a bad
           install, an HTML error page with a .dll name. *)
         if fs.Size < $40 then
            begin
            Exit;
            end;

         fs.Position := 0;
         mzSignature := fs.ReadWord;
         if mzSignature <> $5A4D then          (* 'MZ', little-endian *)
            begin
            Exit;
            end;

         fs.Position := $3C;
         peOffset := fs.ReadDWord;
         if (peOffset = 0) or (peOffset + 6 > longword(fs.Size)) then
            begin
            Exit;
            end;

         fs.Position := peOffset;
         peSignature := fs.ReadDWord;
         if peSignature <> $00004550 then      (* 'PE', 0, 0 *)
            begin
            Exit;
            end;

         machine := fs.ReadWord;

         case machine of
            IMAGE_FILE_MACHINE_I386:
               begin
               Result := 'i386';
               end;
            IMAGE_FILE_MACHINE_AMD64:
               begin
               Result := 'x86-64';
               end;
            IMAGE_FILE_MACHINE_ARM64:
               begin
               Result := 'ARM64';
               end;
            else
               begin
               Result := Format('unknown (0x%.4x)', [machine]);
               end;
         end;
      finally
         fs.Free;
      end;
   except
      (* A file we cannot read tells us nothing, and this routine exists to
        improve an error message -- it must never replace one. *)
      on E: Exception do
         begin
         Result := '';
         end;
   end;
end;

function BuildArchitecture: string;
begin
   {$IF DEFINED(CPUX86_64) OR DEFINED(CPUAMD64)}
   Result := 'x86-64';
   {$ELSEIF DEFINED(CPUAARCH64)}
   Result := 'ARM64';
   {$ELSEIF DEFINED(CPU386) OR DEFINED(CPUI386)}
   Result := 'i386';
   {$ELSE}
   Result := 'unknown';
   {$IFEND}
end;

(* WHERE THE LIBRARY SHOULD BE -- ON WINDOWS.  '' EVERYWHERE ELSE, AND THAT
  EMPTY STRING IS THE WHOLE POINT.

  On Windows a DLL ships beside the executable and asking FileExists about it
  is a real question with a useful answer.

  OFF WINDOWS THERE IS NO SUCH PATH.  A shared library is resolved by the
  dynamic loader from a soname, across LD_LIBRARY_PATH, /etc/ld.so.conf and the
  system directories -- it is NOT a file next to the binary, and it is not
  supposed to be.

  NY4I, 2026-09-10, ran the AppImage on a machine with no SQLite installed and
  was told the library was missing.  IT WAS NOT.  The AppImage bundles it at
  usr/lib/libsqlite3.so.0 and AppRun puts that directory on LD_LIBRARY_PATH, so
  it loaded perfectly -- but this function looked in usr/bin, beside the
  binary, found nothing, and the diagnosis said so.

  That is the SAME defect as the hardcoded 'sqlite3.dll' one layer along: not a
  wrong file name this time, but a wrong idea of how libraries are found. *)
function SQLiteLibraryPath: string;
begin
   {$IFDEF WINDOWS}
   Result := DataFilePath(SQLITE_LIBRARY_NAME);
   {$ELSE}
   Result := '';
   {$ENDIF}
end;

(* CAN THIS PROGRAM CREATE A FILE IN THAT DIRECTORY?

  Asked by DOING IT, not by reading permission bits.  A read-only mount, a
  directory owned by root, a full disk and a container's restrictions all
  produce the same answer to the operator -- "you cannot write here" -- and
  only an attempt covers all four.  An AppImage is the case that matters: its
  own mount is read-only however the bits read.

  Never raises: every failure IS the answer. *)
function DirectoryIsWritable(const aDir: string): boolean;
var
   probe: string;
   f: THandle;
begin
   Result := False;
   if aDir = '' then
      begin
      Exit;
      end;

   probe := IncludeTrailingPathDelimiter(aDir) +
            '.tr4w-write-probe-' + IntToStr(GetProcessID);
   try
      f := FileCreate(probe);
      if f = THandle(-1) then
         begin
         Exit;
         end;
      FileClose(f);
      DeleteFile(probe);
      Result := True;
   except
      on E: Exception do
         begin
         Result := False;
         end;
   end;
end;

function DiagnoseSQLiteLoad(const aLibraryPath: string): string;
var
   dllPath: string;
   dllArch: string;
   ourArch: string;
begin
   ourArch := BuildArchitecture;
   dllPath := aLibraryPath;

   if not FileExists(dllPath) then
      begin
      Result := Format('%s was not found. TR4W looked for it at "%s". It is a ' +
                       'required runtime file and is shipped by the installer.',
                       [SQLITE_LIBRARY_NAME, dllPath]);
      Exit;
      end;

   dllArch := DescribePEArchitecture(dllPath);

   {$IFNDEF WINDOWS}
   (* Off Windows the file is ELF or Mach-O and the PE reader can say nothing
     about it. Stopping here beats reporting a perfectly good shared library
     as corrupt because it is not a format it was never going to be. *)
   Result := Format('%s is present. TR4W cannot check its architecture on ' +
                    'this platform, so if loading failed, verify by hand that ' +
                    'it matches this %s build.', [dllPath, ourArch]);
   Exit;
   {$ENDIF}

   if dllArch = '' then
      begin
      Result := Format('%s exists but is not a valid Windows library -- it has ' +
                       'no PE header. It is probably truncated or was replaced ' +
                       'by something that is not a DLL.', [dllPath]);
      Exit;
      end;

   if dllArch <> ourArch then
      begin
      (* The case the whole routine exists for.  Windows reports this as "the
        specified module could not be found", pointing at a file that is
        present. *)
      Result := Format('%s is a %s library and this is a %s build of TR4W. ' +
                       'Windows reports an architecture mismatch as "the ' +
                       'specified module could not be found", which is why the ' +
                       'file appears to be missing when it is not. Replace it ' +
                       'with the %s build of SQLite.',
                       [dllPath, dllArch, ourArch, ourArch]);
      Exit;
      end;

   Result := Format('%s is present and is the right architecture (%s), so the ' +
                    'failure is not the library itself.', [dllPath, dllArch]);
end;

function DiagnoseLogOpenFailure(const aFileName: string): string;
var
   dir: string;
begin
   Result := '';
   try
      dir := ExtractFilePath(aFileName);

      (* THE PATH FIRST, BECAUSE THE PATH IS ALMOST ALWAYS IT.  Reaching this
        routine means SQLite raised, which means SQLite is loaded -- see the
        note on the declaration. *)
      if dir = '' then
         begin
         Result := 'TR4W was given no directory for the contest log.';
         Exit;
         end;

      if not DirectoryExists(dir) then
         begin
         Result := Format('The directory "%s" does not exist, so the contest ' +
                          'log cannot be created in it.', [dir]);
         Exit;
         end;

      if not DirectoryIsWritable(dir) then
         begin
         Result := Format('TR4W CANNOT WRITE TO "%s". The contest log has to ' +
                          'be created there and that directory is read-only ' +
                          'to this program. On Linux this is what an AppImage ' +
                          'looks like: it mounts itself read-only, so nothing ' +
                          'beside the program can be written. Choose a ' +
                          'contest directory in your home folder.', [dir]);
         Exit;
         end;

      if FileExists(aFileName) then
         begin
         Result := Format('"%s" exists and the directory is writable, so the ' +
                          'file itself is the problem -- it may be open in ' +
                          'another program, or not be a SQLite database.',
                          [aFileName]);
         Exit;
         end;

      (* The directory is fine and the file is not there, which is the one case
        where the library is worth mentioning at all. *)
      if SQLiteLibraryPath <> '' then
         begin
         Result := Format('The directory "%s" is writable, so the failure is ' +
                          'not a permission problem. %s',
                          [dir, DiagnoseSQLiteLoad(SQLiteLibraryPath)]);
         Exit;
         end;

      (* SAY NOTHING ABOUT A PATH WE CANNOT KNOW.  See
        SQLiteLibraryPath: the loader resolves %s by soname and it is not a
        file beside the binary, so a "not found" here would be wrong on every
        working machine -- which is exactly what it was.

        And reaching this point means SQLite RAISED, so it is loaded.  The
        honest answer is that the failure is neither the directory nor the
        library, and to name where to look instead. *)
      Result := Format('The directory "%s" is writable and %s is loaded -- ' +
                       'this error came from SQLite itself. Check the file ' +
                       'name for characters the file system will not accept, ' +
                       'and the free space on that volume.',
                       [dir, SQLITE_LIBRARY_NAME]);
   except
      (* A DIAGNOSIS MUST NEVER REPLACE THE ERROR IT EXPLAINS, and it must
        never become one. Same rule as DescribePEArchitecture above. *)
      on E: Exception do
         begin
         Result := '';
         end;
   end;
end;

(* ---------------------------------------------------------------------------
  TLogDatabase
  --------------------------------------------------------------------------- *)

(* SQLDB STARTS A TRANSACTION BY ITSELF AND LEAVES IT OPEN.  Any statement
  through TSQLQuery or ExecuteDirect begins one lazily if none is active, and
  nothing ends it until something commits.  For ordinary data that is exactly
  right.  For pragmas it is fatal, and the failure is not obvious:

      ESQLDatabaseError -- TSQLite3Connection :
      Safety level may not be changed inside a transaction

  which is SQLite refusing PRAGMA synchronous, having been handed a transaction
  that nothing in our code opened.  PRAGMA journal_mode refuses for the same
  reason.  Measured 2026-09-01: setting foreign_keys first was enough to open
  the transaction that then broke synchronous.

  So every pragma is bracketed.  Committing an empty transaction costs nothing
  and it makes the rule "a pragma runs on its own" rather than a comment about
  ordering that the next edit silently breaks. *)
procedure TLogDatabase.EndTransaction;
begin
   if FTransaction.Active then
      begin
      FTransaction.Commit;
      end;
end;

procedure TLogDatabase.ExecPragma(const aPragma: AnsiString);
begin
   EndTransaction;
   FConnection.ExecuteDirect(aPragma);
   EndTransaction;
end;

(* THE CONNECTION-LEVEL PRAGMAS CANNOT BE SET THROUGH sqldb.  MEASURED, because
  the first two attempts at this were wrong in different ways.

  sqldb begins a transaction lazily on any statement and does not end it, so
  ExecuteDirect always runs inside one.  SQLite then:

    PRAGMA synchronous     RAISES -- "Safety level may not be changed inside a
                           transaction". Loud, and the reason this was found.
    PRAGMA journal_mode    RAISES likewise.
    PRAGMA foreign_keys    IS A SILENT NO-OP. The statement succeeds, nothing is
                           reported, and foreign keys are still off.

  THAT THIRD ONE IS THE DANGEROUS CASE and it is why this routine exists rather
  than a comment about ordering.  A guard that reports success while doing
  nothing is precisely the failure this tree keeps writing lints about -- and no
  amount of committing first helps, because ExecuteDirect opens a NEW
  transaction before it runs the statement.  Committing beforehand was the
  second wrong attempt; it fails identically.

  So these three go to sqlite3_exec on the connection's own handle, immediately
  after Open and before anything has had a chance to start a transaction.  The
  handle is real and valid at that point -- TSQLite3Connection.Open has already
  called sqlite3_open.  Everything else in this unit still goes through sqldb;
  this is the narrow exception, not a pattern to copy. *)
procedure TLogDatabase.ExecPragmaRaw(const aPragma: AnsiString);
var
   wrapped: ELogDatabaseError;
begin
   try
      FConnection.ExecutePragma(aPragma);
   except
      (* execsql raises EDatabaseError carrying SQLite's own message. Re-raised
        with the file and the statement, because "Safety level may not be
        changed inside a transaction" is a sentence about SQLite, not about
        which log would not open. The CODE goes with it (SQLiteIsBusy). *)
      on E: Exception do
         begin
         wrapped := ELogDatabaseError.CreateFmt(
            'The contest log "%s" would not accept "%s": %s',
            [FFileName, aPragma, E.Message]);
         wrapped.SQLiteCode := SQLiteErrorCode(E);
         raise wrapped;
         end;
   end;
end;

function TLogDatabase.PragmaAsString(const aPragma: AnsiString): AnsiString;
var
   q: TSQLQuery;
begin
   Result := '';
   EndTransaction;
   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FConnection;
      q.SQL.Text := aPragma;
      q.Open;
      if not q.EOF then
         begin
         Result := q.Fields[0].AsString;
         end;
      q.Close;
   finally
      q.Free;
   end;
   EndTransaction;
end;

(* EVERY ROW'S FIRST FIELD, joined by aSeparator -- for a question whose answer
  is a LIST (the schema-11 rebuild asks for qso's columns).

  NOT group_concat THROUGH PragmaAsString, and that was measured, not assumed:
  sqlite3conn gives a column with no declared type -- any expression, an
  aggregate included -- an ftString field of 255, and a longer value is CUT
  there without a word (sqlite3conn.pp, the ftString arm of AddFieldDefs).
  qso's column list is over 1,000 characters, and the first rebuild built on
  group_concat silently left out every column past the cut -- is_off_contest
  among them, which the copy then reset to 0. Each name read as its own row
  is short, so nothing is cut. Same transaction handling as PragmaAsString. *)
function TLogDatabase.PragmaRowsAsText(const aPragma, aSeparator: AnsiString): AnsiString;
var
   q: TSQLQuery;
begin
   Result := '';
   EndTransaction;
   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FConnection;
      q.SQL.Text := aPragma;
      q.Open;
      while not q.EOF do
         begin
         if Result <> '' then
            begin
            Result := Result + aSeparator;
            end;
         Result := Result + q.Fields[0].AsString;
         q.Next;
         end;
      q.Close;
   finally
      q.Free;
   end;
   EndTransaction;
end;

function TLogDatabase.PragmaAsInteger(const aPragma: AnsiString): integer;
var
   s: AnsiString;
begin
   s := PragmaAsString(aPragma);
   Result := StrToIntDef(s, 0);
end;

(* SET ON EVERY OPEN, not only on create: journal mode is a property of the FILE
  and persists, but foreign_keys and synchronous are per-CONNECTION and reset to
  their defaults every time.  Setting all three here means one place to read
  rather than a rule about which is which.

  SPLIT IN TWO ON 2026-09-19 along the line that actually matters -- which of
  them WRITE TO THE FILE. journal_mode does; foreign_keys does not. A
  read-only connection takes the first half only. *)
procedure TLogDatabase.ApplyPragmas;
begin
   (* ORDER MATTERS: every pragma here runs before any sqldb statement has
     opened a transaction. See ExecPragmaRaw. *)
   (* THE BUSY WAIT FIRST, on every kind of connection: journal_mode = WAL
     below, and CheckWritable's write after it, are exactly what meet
     another connection's lock at startup. Per-connection, writes nothing.
     See LOG_BUSY_TIMEOUT_MS for the value and what it cannot cure. *)
   ExecPragmaRaw(AnsiString(Format('PRAGMA busy_timeout = %d', [FBusyTimeoutMs])));

   (* PER-CONNECTION AND WRITES NOTHING, so it is applied on a read-only
     connection too. foreign_key_check does not depend on it, but reading the
     flag back is this routine's own guard against the pragma mechanism having
     been broken by an edit, and that guard is worth having on both paths. *)
   ExecPragmaRaw('PRAGMA foreign_keys = ON');

   (* WHICH SQLITE IS THIS (issue 351)? Plain SQL, not sqlite3_libversion:
     the rule is no new raw DLL call, and the answer is the same library.
     Read on every kind of connection; the store logs the main one's. *)
   FSQLiteVersion := PragmaAsString('SELECT sqlite_version()');
   FSynchronous := -1;

   if FReadOnly then
      begin
      (* THE TWO BELOW ARE THE WRITE-SIDE PRAGMAS AND THEY STOP HERE.
        journal_mode = WAL rewrites the file header -- it is the whole reason
        OpenReadOnly exists -- and synchronous describes how writes are
        flushed on a connection that will not make any. SQLite would refuse
        both anyway; not asking is clearer than being refused. *)
      FJournalMode := PragmaAsString('PRAGMA journal_mode');
      FForeignKeysEnforced := PragmaAsInteger('PRAGMA foreign_keys') = 1;
      end
   else
      begin
      ApplyWritePragmas;
      end;

   if not FForeignKeysEnforced then
      begin
      (* Nothing legitimate produces this once the pragma runs outside a
        transaction, so it means the mechanism above has been broken by an
        edit -- report it rather than run a log with its referential guarantees
        quietly switched off. *)
      raise ELogDatabaseError.CreateFmt(
         'The contest log "%s" opened, but foreign key enforcement could not ' +
         'be switched on. This is a defect in TR4W rather than a problem with ' +
         'your log; please report it.', [FFileName]);
      end;
end;

procedure TLogDatabase.ApplyWritePragmas;
begin
   (* synchronous = FULL is a DELIBERATE divergence from TR4QT, which leaves the
     default. Under WAL the default drops to NORMAL, which can lose the most
     recent transactions on power loss. A contest log writes a few hundred bytes
     every several seconds, so the durability costs nothing measurable at that
     rate -- and the thing being protected is the operator's weekend. *)
   ExecPragmaRaw('PRAGMA synchronous = FULL');

   (* WAL is requested here and CHECKED below: SQLite refuses WAL on a database
     reached over a network share, which is exactly where a multi-op station is
     most likely to put one. Falling back to the rollback journal is legal and
     safe; not KNOWING you fell back is what makes a later "why did that lock"
     unanswerable. *)
   ExecPragmaRaw('PRAGMA journal_mode = WAL');

   (* READ BACK, ALL OF THEM. Requesting a pragma and assuming it took is the
     mistake this whole routine is a correction for. *)
   FJournalMode := PragmaAsString('PRAGMA journal_mode');
   FForeignKeysEnforced := PragmaAsInteger('PRAGMA foreign_keys') = 1;
   (* synchronous too, since issue 351: it was set and never read back, so a
     library or an edit that left it weaker would have gone unnoticed.
     PragmaAsInteger answers 0 for an unreadable value, which is OFF and so
     is warned about -- the safe side. *)
   FSynchronous := PragmaAsInteger('PRAGMA synchronous');
end;

procedure TLogDatabase.StampIdentity;
begin
   ExecPragma(AnsiString(Format('PRAGMA application_id = %d',
                                [LOG_APPLICATION_ID])));
   ExecPragma(AnsiString(Format('PRAGMA user_version = %d',
                                [LOG_SCHEMA_VERSION])));
end;

(* IS THIS ONE OF OURS, AND CAN THIS BUILD UNDERSTAND IT.  Both questions are
  asked on open and both refuse rather than guess. *)
procedure TLogDatabase.VerifyIdentity;
var
   appId: integer;
   version: integer;
begin
   appId := PragmaAsInteger('PRAGMA application_id');

   (* ZERO IS ACCEPTED. It means "never stamped" -- an empty file, or a log made
     by a build of TR4W older than this check. Refusing those would refuse the
     operator's own logs on the day this ships, which is not a trade worth
     making for a diagnostic. Anything ELSE was stamped deliberately by some
     other program and is not ours. *)
   if (appId <> 0) and (appId <> LOG_APPLICATION_ID) then
      begin
      raise ELogDatabaseError.CreateFmt(
         '"%s" is a SQLite database but not a TR4W contest log: its ' +
         'application id is 0x%.8x, and a TR4W log carries 0x%.8x. Opening ' +
         'it would risk writing contest data into somebody else''s file.',
         [FFileName, appId, LOG_APPLICATION_ID]);
      end;

   version := PragmaAsInteger('PRAGMA user_version');

   (* REFUSE A LOG FROM THE FUTURE. Taken from TR4QT (Database.cpp:177) and it is
     the right instinct: a newer schema may have columns this build cannot see,
     so opening it read-write would quietly drop them on the next write. An
     older one is fine -- that is what a migration is for. *)
   if version > LOG_SCHEMA_VERSION then
      begin
      raise ELogDatabaseError.CreateFmt(
         '"%s" was written by a newer version of TR4W (log schema %d; this ' +
         'build understands %d). Opening it here could silently discard data ' +
         'this version does not know about. Update TR4W.',
         [FFileName, version, LOG_SCHEMA_VERSION]);
      end;
end;

(* WHAT WE TAKE FROM TR4QT AND WHAT WE DO NOT -- the reasoning is in
  docs\SQLITE_LOG_SCHEMA_PLAN.md section 7; the short form is here because this
  is the routine somebody will compare against theirs.

  TAKEN: PRAGMA integrity_check accepting ONLY the literal 'ok'
  (BackupManager.cpp:307), and the WAL checkpoint first -- TR4QT's own comment
  says that without it the check reports false positives for QSOs still in the
  WAL, which is a real bug found the expensive way and worth inheriting.

  ADDED: foreign_key_check, which TR4QT does not run. integrity_check finds
  structural damage; foreign_key_check finds broken references, which is what a
  partial delete or a bad merge produces.

  NOT TAKEN: their tiers 1 and 3, which compare the database against an
  in-memory QList<QSO>. That comparison exists because TR4QT holds the whole log
  in memory; we decided not to (plan 4f), so there is no second copy to
  disagree and the check has nothing to check. Their DataIntegrityManager is
  515 lines and most of it is answering a question we arranged not to have. *)
function TLogDatabase.CheckIntegrity: TIntegrityResult;
var
   q: TSQLQuery;
   verdict: AnsiString;
   problems: string;
begin
   Result.Ok := True;
   Result.Report := '';
   problems := '';

   if not IsOpen then
      begin
      Result.Ok := False;
      Result.Report := 'The log is not open, so it cannot be checked.';
      Exit;
      end;

   (* Make recent writes visible to the checks below.

     NOT ON A READ-ONLY CONNECTION, and skipping it costs nothing there. A
     checkpoint MOVES pages out of the -wal and into the .db, which is a write
     -- the very thing OpenReadOnly exists to prevent -- and SQLite refuses it
     on such a connection anyway. Nor is anything lost: a read-only connection
     reads THROUGH the -wal, so committed content in it is visible to
     integrity_check regardless, and the file this path is used on (a fresh
     VACUUM INTO snapshot) has no -wal at all. *)
   if not FReadOnly then
      begin
      PragmaAsString('PRAGMA wal_checkpoint(PASSIVE)');
      end;

   verdict := PragmaAsString('PRAGMA integrity_check');
   if verdict <> 'ok' then
      begin
      problems := problems + 'integrity_check: ' + verdict + sLineBreak;
      end;

   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FConnection;
      q.SQL.Text := 'PRAGMA foreign_key_check';
      q.Open;
      while not q.EOF do
         begin
         (* row: table, rowid, parent table, fkid *)
         problems := problems + Format(
            'foreign_key_check: %s row %s references a missing row in %s' + sLineBreak,
            [q.Fields[0].AsString, q.Fields[1].AsString, q.Fields[2].AsString]);
         q.Next;
         end;
      q.Close;
   finally
      q.Free;
   end;

   if problems <> '' then
      begin
      Result.Ok := False;
      Result.Report := problems;
      end;
end;

(* SQL STRING LITERAL QUOTING, which is a real hazard here and not pedantry:
  a contest directory is chosen by the operator and an apostrophe in a path is
  legal on every platform this runs on. VACUUM INTO takes a literal rather than
  a parameter, so there is nothing to bind and the doubling has to be done. *)
(* THE WHOLE STATEMENT, ENCODED ONCE.

  TWO THINGS FORCED THIS SHAPE AND NEITHER IS OBVIOUS.

  SQL STRING LITERAL QUOTING is a real hazard, not pedantry: a contest
  directory is chosen by the operator and an apostrophe in a path is legal
  on every platform this runs on. VACUUM INTO takes a literal rather than a
  parameter, so there is nothing to bind and the doubling has to be done.

  AND THE ENCODE CANNOT BE FOLLOWED BY A CONCATENATION. UTF8Encode is the
  right conversion at this boundary -- SQLite speaks UTF-8, and an
  AnsiString CAST would instead DROP every character the machine codepage
  cannot represent, which for a path means a backup written somewhere other
  than where the operator asked. But FPC promotes a concatenation involving
  a UTF8String back to UnicodeString, which then narrows silently at the
  AnsiString parameter and undoes the whole point. So the statement is
  assembled first and encoded last. *)
function VacuumIntoSQL(const aDestination: string): UTF8String;
var
   quoted: UnicodeString;
   i: integer;
begin
   (* DOUBLED BY HAND rather than by StringReplace, which has an
     AnsiString overload and an UnicodeString one -- and the quote
     patterns are AnsiString literals, so overload resolution picks the
     Ansi one and NARROWS the path on the way in. That is the exact loss
     the encode below exists to avoid, reintroduced by a helper. *)
   quoted := '';
   for i := 1 to Length(aDestination) do
      begin
      quoted := quoted + aDestination[i];
      if aDestination[i] = '''' then
         begin
         quoted := quoted + '''';
         end;
      end;

   Result := UTF8Encode('VACUUM INTO ''' + quoted + '''');
end;

function TLogDatabase.CheckWritable: TIntegrityResult;
var
   dir: string;
   attrs: integer;
   uv: integer;
begin
   Result.Ok := True;
   Result.Report := '';
   (* Every exit below that fails because the disk, the folder or the file
     will not take a write sets this; any other failure leaves lwfNone. *)
   FWritableFailure := lwfNone;

   if not IsOpen then
      begin
      Result.Ok := False;
      Result.Report := 'The log is not open, so it cannot be checked.';
      Exit;
      end;

   (* THE DIRECTORY FIRST, and it is not the lesser check.  Under WAL the
     -wal and -shm files live beside the database; if they cannot be created
     the log is unusable however writable the .db itself is.  DirectoryIsWritable
     already existed for the failure DIAGNOSIS -- it is doing the prevention
     now as well. *)
   dir := ExtractFileDir(FFileName);
   if (dir <> '') and (not DirectoryIsWritable(dir)) then
      begin
      Result.Ok := False;
      FWritableFailure := lwfWriteError;
      Result.Report := Format(
         'The folder "%s" cannot be written to, so the log cannot keep its '
         + 'write-ahead files (-wal and -shm) beside it.', [dir]);
      Exit;
      end;

   (* THEN THE READ-ONLY ATTRIBUTE, which is cheap and needs no write at all.
     It is the ordinary way a log becomes unwritable -- copied off a CD,
     restored from a backup tool that sets it, or marked by an operator who
     meant to protect it -- and catching it here means the write below is never
     even attempted in the common case. *)
   (* SysUtils.faReadOnly, QUALIFIED, AND IT HAS TO BE.  This unit uses sqldb,
     which pulls in db, and db declares TFieldAttribute with a member spelled
     faReadonly -- so the bare name resolves to a DATASET attribute and the
     compiler reports "Operator is not overloaded: LongInt and
     TFieldAttribute".  The file-attribute constant is the one wanted here. *)
   attrs := FileGetAttr(FFileName);
   if (attrs >= 0) and ((attrs and SysUtils.faReadOnly) <> 0) then
      begin
      Result.Ok := False;
      FWritableFailure := lwfWriteError;
      Result.Report := Format(
         'The log "%s" is marked read-only.', [FFileName]);
      Exit;
      end;

   (* AND THEN THE AUTHORITATIVE CHECK, WHICH HAS TO BE A WRITE.

     BEGIN IMMEDIATE WAS TRIED HERE FIRST AND IT DOES NOT WORK.  Measured
     2026-09-17, against a real read-only file: `BEGIN IMMEDIATE` returns
     cleanly and only the first actual page write raises `attempt to write a
     readonly database`.  SQLite defers the check, so a lock probe reports a
     read-only log as writable -- which is the one answer this routine must
     never give.  The test that caught it is
     TestWritableReportsAReadOnlyFile.

     SO IT WRITES, and there is no honest alternative: the only proof that a
     file will accept a write is a write.  This is the most inert one
     available -- user_version is read and then set BACK TO THE VALUE IT JUST
     HAD, so it touches the header page and changes no state, no row and no
     schema.  It also catches what an attribute cannot: a denying ACL, a file
     another process holds, a full volume.

     ExecPragmaRaw, NOT ExecuteDirect, for the reason SnapshotTo states a few
     routines down -- sqldb opens a transaction on any statement it is given,
     and a pragma must not run inside one.

     The message is SQLite's own, which is more specific than anything worth
     substituting for it. *)
   try
      uv := PragmaAsInteger('PRAGMA user_version');
      ExecPragmaRaw(AnsiString(Format('PRAGMA user_version = %d', [uv])));
   except
      on E: Exception do
         begin
         Result.Ok := False;
         FWritableFailure := SQLiteWriteFailure(E);
         Result.Report := Format(
            'The log "%s" will not accept writes: %s', [FFileName, E.Message]);
         end;
   end;
end;

procedure TLogDatabase.SnapshotTo(const aDestination: string; aStationLog: boolean);
var
   source: TLogDatabase;
begin
   if not IsOpen then
      begin
      raise ELogDatabaseError.Create(
         'The contest log is not open, so it cannot be backed up.');
      end;

   if FileExists(aDestination) then
      begin
      (* Said here rather than letting SQLite say it, because its own message
        names only the destination and this one names the cause. *)
      raise ELogDatabaseError.CreateFmt(
         'The backup destination "%s" already exists. SQLite will not '
         + 'overwrite it, so the caller must stage to a new name.',
         [aDestination]);
      end;

   (* FROM A CONNECTION OF ITS OWN, NEVER FROM THIS ONE.

     A VACUUM -- VACUUM INTO included -- ends by resetting every schema of
     the connection that ran it (sqlite3RunVacuum calls
     sqlite3ResetAllSchemasOfConnection, SQLite 3.53.4), so every statement
     already prepared on that connection meets SQLITE_SCHEMA on its next run.
     FPC's connector prepares with the LEGACY sqlite3_prepare, which never
     re-prepares, so each kept statement was broken for good: the main log
     grid's range read raised "TLogConnection : not an error" on every
     repaint after each periodic backup, until a restart (CQ WW SSB,
     2026-10-24; pinned by uTestLogStore.TestTheGridReadsTheLogAfterABackup).

     A short-lived READ-ONLY connection to the same file, then. OpenReadOnly
     applies no write-side pragma and does not migrate; its one flag pragma
     (foreign_keys) expires statements on ITS connection, which has none.
     Under WAL it reads the -wal, so the copy holds every COMMITTED row --
     and only those, which is what a backup should hold. It needs nothing of
     this connection: an open read transaction here does not stop it. A
     rollback-journal log (a network share) behaves the same unless this
     connection holds an uncommitted write that has spilled to the file, and
     then SQLite answers BUSY and the backup is reported as failed.

     It leaves no sidecar: the -wal and -shm are this connection's, and a
     second connection closing does not remove them.

     ExecPragmaRaw, NOT ExecuteDirect: VACUUM cannot run inside a transaction
     and sqldb starts one on any statement -- the trap ApplyPragmas documents
     a few routines up. OpenReadOnly's own pragma reads end theirs, so none
     is open when it runs. *)
   source := TLogDatabase.Create;
   try
      if aStationLog then
         begin
         source.OpenReadOnly(FFileName);
         end
      else
         begin
         (* A FILE THAT IS NOT A CONTEST LOG (the server's own database, which
           carries another application id): no identity check, still read-only. *)
         source.OpenWithoutIdentity(FFileName, True);
         end;
      source.ExecPragmaRaw(VacuumIntoSQL(aDestination));
   finally
      source.Free;
   end;
end;

constructor TLogDatabase.Create;
begin
   inherited Create;
   FConnection := TLogConnection.Create(nil);
   FTransaction := TSQLTransaction.Create(nil);
   FConnection.Transaction := FTransaction;
   FBusyTimeoutMs := LOG_BUSY_TIMEOUT_MS;
   FSynchronous := -1;
   FWritableFailure := lwfNone;
end;

destructor TLogDatabase.Destroy;
begin
   Close;
   FTransaction.Free;
   FConnection.Free;
   inherited Destroy;
end;

function TLogDatabase.IsOpen: boolean;
begin
   Result := FConnection.Connected;
end;

{$IFDEF DARWIN}
(* APPLE'S SQLite CANNOT OPEN A WAL LOG READ-ONLY WHEN IT HAS NO SIDECAR, even
  in a writable folder ("unable to open database file", result 14; measured
  2026-11-30). With persistent WAL off, that is every cleanly closed log, and
  a log copied from another computer: the backup before an upgrade is such an
  open.

  So a short ordinary connection reads the file first and leaves Apple's
  default on, which keeps the -wal and -shm it creates. The caller's
  connection is then truly read-only. The database file itself was byte for
  byte unchanged in that measurement. It runs no write pragma, cannot create
  the database, and is not made beside any sidecar, a -journal included.

  THE LIMIT: a log with no sidecar in a folder that cannot be written still
  cannot be read this way (NY4I, 2026-11-30: no case needs read-only access
  only). A failure here is dropped: the read-only open that follows meets the
  same fault and reports it. *)
procedure CreateMissingSidecars(const aFileName: string);
var
   primer: TLogConnection;
begin
   if LogSidecarPresent(aFileName) <> '' then
      begin
      Exit;
      end;
   primer := TLogConnection.Create(nil);
   try
      primer.FKeepSidecars := True;
      primer.DatabaseName := AnsiString(aFileName);
      primer.OpenFlags := [sofReadWrite];
      try
         primer.Open;
         primer.ExecutePragma('PRAGMA schema_version');
         primer.Close;
      except
         on E: EDatabaseError do
            begin
            end;
      end;
   finally
      primer.Free;
   end;
end;
{$ENDIF}

procedure TLogDatabase.OpenConnection(const aFileName: string);
var
   wrapped: ELogDatabaseError;
begin
   (* EXPLICIT, and UTF-8 is not merely acceptable here -- it is what SQLite
     specifies. sqlite3_open takes a UTF-8 filename, and DefaultSystemCodePage
     is 65001 in this build, so AnsiString() produces exactly that. A path with
     non-ASCII characters (an operator whose Windows account name has an accent,
     which is the realistic case) therefore works rather than being mangled. *)
   FConnection.DatabaseName := AnsiString(aFileName);

   (* THE CONNECTOR'S OWN READ-ONLY PATH, not a URI and not a flag we invent:
     TSQLite3Connection.OpenFlags goes straight into sqlite3_open_v2
     (sqlite3conn.pp:883), so sofReadOnly is SQLITE_OPEN_READONLY and SQLite
     enforces it. Set on EVERY branch, never left over from a previous open
     of the same object. *)
   if FImmutable then
      begin
      (* sofURI is SQLITE_OPEN_URI: the name is parsed as a file: URI, and
        immutable=1 is SQLite's documented parameter (sqlite.org/uri.html). *)
      FConnection.DatabaseName := ImmutableURI(aFileName);
      FConnection.OpenFlags := [sofReadOnly, sofURI];
      end
   else if FReadOnly then
      begin
{$IFDEF DARWIN}
      CreateMissingSidecars(aFileName);
{$ENDIF}
      FConnection.OpenFlags := [sofReadOnly];
      end
   else
      begin
      FConnection.OpenFlags := DefaultOpenFlags;
      end;

   try
      FConnection.Open;
   except
      on E: Exception do
         begin
         (* The diagnosis is APPENDED to the original message, never substituted
           for it: our guess about the cause must not hide what actually
           failed. The code is kept (SQLiteIsBusy). *)
         wrapped := ELogDatabaseError.CreateFmt(
            'Could not open the contest log "%s". %s: %s'#13#10#13#10'%s',
            [aFileName, E.ClassName, E.Message,
             DiagnoseLogOpenFailure(aFileName)]);
         wrapped.SQLiteCode := SQLiteErrorCode(E);
         raise wrapped;
         end;
   end;
   FFileName := aFileName;
   ApplyPragmas;
end;

procedure TLogDatabase.ApplySchema;
var
   i: integer;
begin
   for i := Low(LOG_SCHEMA_STATEMENTS) to High(LOG_SCHEMA_STATEMENTS) do
      begin
      FConnection.ExecuteDirect(LOG_SCHEMA_STATEMENTS[i]);
      end;

   FTransaction.Commit;

   (* AFTER the tables and after the commit: these are file-level properties and
     there is no point stamping a database whose schema failed to build. *)
   StampIdentity;
end;

procedure TLogDatabase.CreateNew(const aFileName: string);
begin
   if FileExists(aFileName) then
      begin
      raise ELogDatabaseError.CreateFmt(
         'A contest log already exists at "%s". Creating one here would ' +
         'destroy it; open it instead, or choose another name.', [aFileName]);
      end;

   OpenConnection(aFileName);
   try
      ApplySchema;
   except
      on E: Exception do
         begin
         (* A half-built database is worse than none: it opens, reports schema
           version 0, and looks like a log.  Roll the file back out. *)
         Close;
         if FileExists(aFileName) then
            begin
            DeleteFile(aFileName);
            end;
         raise;
         end;
   end;
end;

procedure TLogDatabase.RefuseAMissingFile(const aFileName: string);
begin
   if not FileExists(aFileName) then
      begin
      raise ELogDatabaseError.CreateFmt(
         'There is no contest log at "%s". SQLite would create an empty ' +
         'database here rather than fail, so this is refused: an empty log ' +
         'that opens cleanly hides the real mistake.', [aFileName]);
      end;
end;

procedure TLogDatabase.BackUpAnOlderLog(const aFileName: string);
var
   probe: TLogDatabase;
   version: integer;
   report: string;
begin
   (* ASKED ON A CONNECTION OF ITS OWN, READ-ONLY, BEFORE THE WRITE CONNECTION
     IS OPENED. OpenConnection's ApplyPragmas sets journal_mode = WAL, which
     rewrites header bytes 18, 19, 27 and 95 of a rollback-journal file, so a
     refusal after it would not leave the log as it was. OpenToPeek runs
     VerifyIdentity, so a database that is not a TR4W log, or is from a newer
     build, is refused here exactly as Open would refuse it -- and is never
     copied into the backup folder first.

     OpenToPeek, NOT OpenReadOnly: a read-only connection to a WAL-mode log
     leaves its -wal and -shm behind (measured 2026-10-14, and again here by
     uTestLogMigrationBackup on the schema-10 fixture), so a refused open
     would not have left the folder as it found it. With no sidecar, the peek
     is immutable and creates nothing; with one, it is OpenReadOnly, which
     reads the -wal. *)
   probe := TLogDatabase.Create;
   try
      probe.BusyTimeoutMs := FBusyTimeoutMs;
      probe.OpenToPeek(aFileName);
      version := probe.SchemaVersion;
   finally
      probe.Free;
   end;

   (* ONLY BELOW THIS BUILD'S SCHEMA. A current log, and a new one (CreateNew
     never comes here), take no backup. The one migration that can reach a
     log already at LOG_SCHEMA_VERSION -- external_delivery.last_sent, which
     arrived inside schema 5 -- is not covered: it adds one column to a
     development log and touches no QSO. *)
   if version >= LOG_SCHEMA_VERSION then
      begin
      Exit;
      end;

   report := '';
   if not FBeforeMigration(aFileName, version, LOG_SCHEMA_VERSION, report) then
      begin
      raise ELogDatabaseError.CreateFmt(
         'The contest log "%s" is schema %d and must be upgraded to %d, and a ' +
         'backup of it is taken first. The backup could not be taken (%s), so ' +
         'the log was NOT upgraded and has not been changed.',
         [aFileName, version, LOG_SCHEMA_VERSION, report]);
      end;
end;

procedure TLogDatabase.Open(const aFileName: string);
begin
   RefuseAMissingFile(aFileName);

   (* FIRST, before this object opens anything (NY4I, 2026-11-19: an older
     log is backed up before it is migrated). *)
   if Assigned(FBeforeMigration) then
      begin
      BackUpAnOlderLog(aFileName);
      end;

   FReadOnly := False;
   FImmutable := False;
   OpenConnection(aFileName);
   VerifyIdentity;

   (* AFTER VerifyIdentity, NEVER BEFORE. Identity decides whether this is
     our file at all and whether it is from the future; migrating first
     would mean writing to somebody else's database to find out. *)
   MigrateSchema;
end;

procedure TLogDatabase.OpenReadOnly(const aFileName: string);
begin
   RefuseAMissingFile(aFileName);

   FReadOnly := True;
   FImmutable := False;
   OpenConnection(aFileName);

   (* KEPT: VerifyIdentity only reads pragmas, and it is the check that says
     "this is a TR4W log and not somebody else's database" -- exactly what a
     verifier should be asking of a file it is about to publish as a backup.

     NOT MigrateSchema: it creates tables and stamps user_version, which is a
     write, and a file being inspected is not a file being adopted. *)
   VerifyIdentity;
end;

procedure TLogDatabase.OpenWithoutIdentity(const aFileName: string; aReadOnly: boolean);
begin
   if aReadOnly then
      begin
      RefuseAMissingFile(aFileName);
      end;
   FReadOnly := aReadOnly;
   FImmutable := False;
   OpenConnection(aFileName);
end;

procedure TLogDatabase.OpenToPeek(const aFileName: string);
begin
   if LogSidecarPresent(aFileName) <> '' then
      begin
      OpenReadOnly(aFileName);
      Exit;
      end;

   RefuseAMissingFile(aFileName);

   FReadOnly := True;
   FImmutable := True;
   OpenConnection(aFileName);
   VerifyIdentity;
end;

function LogSidecarPresent(const aDatabase: string): string;
var
   i: integer;
begin
   Result := '';
   for i := Low(LOG_SIDECAR_SUFFIXES) to High(LOG_SIDECAR_SUFFIXES) do
      begin
      if FileExists(aDatabase + LOG_SIDECAR_SUFFIXES[i]) then
         begin
         Result := aDatabase + LOG_SIDECAR_SUFFIXES[i];
         Exit;
         end;
      end;
end;

function ImmutableURI(const aFileName: string): AnsiString;
const
   (* TYPED, so the concatenation stays AnsiString: a bare literal is
     UnicodeString in this mode and the result would narrow on the way back. *)
   IMMUTABLE_QUERY: AnsiString = '?immutable=1';
var
   path: UTF8String;
   i: integer;
   c: AnsiChar;
begin
   (* sqlite.org/uri.html, and SQLite's own parser (sqlite3ParseUri):

       - a drive path gets a third slash, file:///C:/x.db -- SQLite's
         Windows VFS drops the "/" before "C:" itself;
       - a UNC path \\server\share\x.db becomes file:////server/share/x.db:
         an EMPTY authority (the only kind SQLite accepts by default) and a
         path that still begins "//server" -- the four-slash form that page
         gives for a UNC name;
       - a Unix path already starts with "/", so file:///home/x.db;
       - %, ?, # and a space are escaped -- the first three would otherwise
         end or decode the path -- and the rest of the UTF-8 passes as it
         is, which SQLite takes byte for byte.

     THE BACKSLASH IS A SEPARATOR ONLY ON WINDOWS. On Linux and macOS it is
     an ordinary character a file name may contain, so there it is escaped
     (%5C) rather than turned into a "/" that would name another path. The
     RTL's DirectorySeparator says which, so no platform test is written
     here: it is '\' on Windows and '/' elsewhere. *)
   (* NOT ExpandFileName OFF WINDOWS.  The RTL's AllowDirectorySeparators is
     ['\','/'] on Unix too (rtl/unix/sysunixh.inc), so ExpandFileName turns a
     backslash into "/" there and names another path: /home/op/a\b.db came back
     /home/op/a/b.db (CI, issue #141) -- the very thing this routine's comment
     says it prevents.  So each backslash is swapped for #1 (which no file name
     holds) across the expansion and swapped back after it: the working
     directory is still joined and "." and ".." still collapse, and the
     backslash survives. *)
{$IFDEF WINDOWS}
   path := UTF8Encode(ExpandFileName(aFileName));
{$ELSE}
   path := UTF8Encode(StringReplace(
              ExpandFileName(StringReplace(aFileName, '\', #1, [rfReplaceAll])),
              #1, '\', [rfReplaceAll]));
{$ENDIF}
   Result := 'file://';
   if (Length(path) = 0) or
      ((path[1] <> '/') and (path[1] <> DirectorySeparator)) then
      begin
      Result := Result + '/';
      end;
   for i := 1 to Length(path) do
      begin
      c := path[i];
      if (c = DirectorySeparator) or (c = '/') then
         begin
         Result := Result + '/';
         end
      else if (c = '%') or (c = '?') or (c = '#') or (c = ' ') or (c = '\') then
         begin
         Result := Result + '%' + AnsiString(IntToHex(Ord(c), 2));
         end
      else
         begin
         Result := Result + c;
         end;
      end;
   Result := Result + IMMUTABLE_QUERY;
end;

(* THE COLUMNS THE SCHEMA-11 REBUILD COPIES: aOldColumns (comma-separated, as
  pragma_table_info gave them before the migration changed anything) plus
  aAdded (what the migration's ADD COLUMNs appended since), less
  LOG_V11_DROPPED_QSO_COLUMNS -- each double-quoted, comma-separated.

  NOT INTERSECTED WITH THE NEW TABLE, ON PURPOSE. A column in the old table
  that the new one lacks and that is not one of the sixteen is something
  this program never made; naming it makes the INSERT fail, and the whole
  migration with it, rather than dropping someone's data in silence. *)
function QsoRebuildCopyList(const aOldColumns: AnsiString; aAdded: TStrings): AnsiString;
const
   (* TYPED, so the concatenation stays AnsiString: an untyped literal added
     to one is a UnicodeString expression here, and the build counts the
     narrowing back. *)
   COLUMN_SEPARATOR: AnsiString = ', ';
var
   names: TStringList;
   i, j: integer;
   dropped: boolean;
begin
   Result := '';
   names := TStringList.Create;
   try
      names.StrictDelimiter := True;
      names.Delimiter := ',';
      names.DelimitedText := aOldColumns;
      names.AddStrings(aAdded);
      for i := 0 to names.Count - 1 do
         begin
         dropped := False;
         for j := Low(LOG_V11_DROPPED_QSO_COLUMNS) to High(LOG_V11_DROPPED_QSO_COLUMNS) do
            begin
            if SameText(names[i], LOG_V11_DROPPED_QSO_COLUMNS[j].Name) then
               begin
               dropped := True;
               end;
            end;
         if (not dropped) and (names[i] <> '') then
            begin
            if Result <> '' then
               begin
               Result := Result + COLUMN_SEPARATOR;
               end;
            Result := Result + '"' + names[i] + '"';
            end;
         end;
   finally
      names.Free;
   end;
end;

(* BRING AN OLDER LOG UP TO THE CURRENT SCHEMA.

  VerifyIdentity refuses a log from the FUTURE and says an older one "is
  fine -- that is what a migration is for". This is that migration, and it
  had no implementation until the session_state table needed one.

  ADDING A TABLE IS THE EASY CASE and is why this is safe to do on every
  open. A new table cannot invalidate a row that already exists, cannot
  change what an older build reads back, and IF NOT EXISTS makes it
  idempotent. An added COLUMN wants more care -- guarded by PRAGMA
  table_info, per the note on LOG_SCHEMA_VERSION -- and a changed column
  wants a plan, not a line here.

  THE VERSION IS STAMPED LAST, IN THE SAME TRANSACTION AS EVERY CHANGE, AND
  THERE IS ONE COMMIT (since 2026-10-23; before, the stamp was a second
  commit). If any statement fails, nothing has committed: the tables, the
  columns and user_version all read as they did, and the next open tries
  again rather than believing a migration that did not happen. *)
procedure TLogDatabase.MigrateSchema;
var
   version: integer;
   i: integer;
   missing: array of integer;
   messageEditedMissing: boolean;
   lastSentMissing: boolean;
   yearMissing: boolean;
   carryYears: boolean;
   contestType: string;
   yearSentMissing: boolean;
   markYearSentBackfill: boolean;
   v9Missing: array of integer;
   markStationFactsBackfill: boolean;
   offContestMissing: boolean;
   markOffContestBackfill: boolean;
   rebuildQso: boolean;
   roverQTHMissing: boolean;
   v13Missing: array of integer;
   v14Missing: array of integer;
   memberNoMissing: boolean;
   ituRegionMissing: boolean;
   clubMemberMissing: boolean;
   oldQsoColumns: AnsiString;
   blockers: string;
   added: TStringList;
begin
   version := PragmaAsInteger('PRAGMA user_version');

   (* external_delivery.last_sent ARRIVED INSIDE SCHEMA 5 (see
     LOG_V5_DELIVERY_LAST_SENT_COLUMN), so a log already stamped 5 may lack
     it, and this is asked BEFORE the "already current" exit below. Only a
     log that HAS the table can lack the column: below 5 the table is created
     further down, column and all. Asked first, like the v3 and v4 questions,
     so the migration stays one transaction. *)
   lastSentMissing := False;
   if version >= 5 then
      begin
      lastSentMissing :=
         (PragmaAsString('SELECT name FROM pragma_table_info(''external_delivery'') ' +
                         'WHERE name = ''logger''') <> '') and
         (PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''external_delivery'') ' +
                         'WHERE name = ''' + string(LOG_V5_DELIVERY_LAST_SENT_COLUMN.Name) +
                         '''')) = '');
      end;

   if (version >= LOG_SCHEMA_VERSION) and not lastSentMissing then
      begin
      Exit;
      end;

   (* v5 -> v6: IS qso.rcvd_year MISSING, AND DOES THIS LOG'S CONTEST KEEP
     ITS YEAR IN THE ZONE SLOT -- both asked here, before anything changes, so
     the migration stays one transaction (issue 298). The contest is the
     contest row's, asked through LogContestKeepsYearInZone; with no answer to
     ask, the log is refused before any change (see the declaration). A log
     with no contest row names no contest: nothing is carried. *)
   (* AND v6 -> v7 (issue 298, stage 2): THE RE-CARRY, asked with it. Below 7
     the zone column was authoritative and rcvd_year a copy that an edit or an
     import could leave stale, so a year contest's log has every row's
     rcvd_year set from rcvd_zone -- the v6 carry and the v7 re-carry are the
     same statement, and a log below 6 runs it once. *)
   yearMissing := False;
   carryYears := False;
   if version < 7 then
      begin
      if not Assigned(LogContestKeepsYearInZone) then
         begin
         raise ELogDatabaseError.CreateFmt(
            'The contest log "%s" is schema %d and must be upgraded to %d, ' +
            'which carries each QSO''s received year out of the zone column ' +
            'for the contests that keep it there. This program has not said ' +
            'which contests those are (uLogDatabase.LogContestKeepsYearInZone ' +
            'is not assigned), so the log was left as it is.',
            [FFileName, version, LOG_SCHEMA_VERSION]);
         end;
      yearMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V6_QSO_YEAR_COLUMN.Name) +
                        '''')) = '';
      contestType := UTF8Decode(PragmaAsString('SELECT contest_type FROM contest WHERE id = 1'));
      (* NOT "only when the column was added" any more: a schema-6 log has the
        column, and its copy is the one that may be stale. *)
      carryYears := (contestType <> '') and
                    LogContestKeepsYearInZone(contestType);
      end;

   (* v7 -> v8: IS qso.year_sent MISSING, AND DOES THE LOG HOLD ANY QSO -- asked
     here, before anything changes, for the one-transaction reason (issue
     300). A log with rows is marked for the store's one-shot backfill
     (LOG_YEAR_SENT_BACKFILL_KEY): what those rows sent was the contest's
     year, which only the set-up contest knows. An empty log has nothing to
     fill, and a log made by this build and stamped back keeps its column and
     is not marked again. *)
   yearSentMissing := False;
   markYearSentBackfill := False;
   if version < 8 then
      begin
      yearSentMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V8_QSO_YEAR_SENT_COLUMN.Name) +
                        '''')) = '';
      markYearSentBackfill := yearSentMissing and
                              (PragmaAsString('SELECT 1 FROM qso LIMIT 1') <> '');
      end;

   (* v8 -> v9: WHICH OF THE SCHEMA-9 my_* COLUMNS ARE MISSING, AND DOES THE
     LOG HOLD A ROW THAT CAPTURED ITS STATION -- asked here, before anything
     changes, for the one-transaction reason. Such a row (my_source not NULL,
     so it is read as captured) would otherwise read NULL -- UNKNOWN -- in the
     new columns, and every Sweepstakes or Field Day QSO logged since schema 3
     would export a blank precedence, check or class. It is marked for the
     store's one-shot backfill (LOG_STATION_FACTS_BACKFILL_KEY), which gives
     those rows the contest's value: what they exported until now. A log
     whose rows never captured a station needs nothing. my_source is asked
     only when it exists: below 3 it is added further down, and every row is
     then never captured. *)
   SetLength(v9Missing, 0);
   markStationFactsBackfill := False;
   if version < 9 then
      begin
      for i := Low(LOG_V9_QSO_COLUMNS) to High(LOG_V9_QSO_COLUMNS) do
         begin
         if PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                           'WHERE name = ''' + string(LOG_V9_QSO_COLUMNS[i].Name) +
                           '''')) = '' then
            begin
            SetLength(v9Missing, Length(v9Missing) + 1);
            v9Missing[High(v9Missing)] := i;
            end;
         end;
      markStationFactsBackfill :=
         (Length(v9Missing) > 0) and
         (PragmaAsString('SELECT name FROM pragma_table_info(''qso'') ' +
                         'WHERE name = ''my_source''') <> '') and
         (PragmaAsString('SELECT 1 FROM qso WHERE my_source IS NOT NULL ' +
                         'AND record_kind = ''QSO'' LIMIT 1') <> '');
      end;

   (* v9 -> v10: IS qso.is_off_contest MISSING, AND DOES THE LOG HOLD A QSO --
     asked here, before anything changes, for the one-transaction reason. A
     log with a QSO is marked for the store's one-shot stamp
     (LOG_OFF_CONTEST_BACKFILL_KEY): whether the contest credits a row is the
     set-up contest's answer, which this unit cannot ask. Until the stamp runs
     every row reads 0 -- an ordinary QSO -- which is why the store runs it on
     the same open, before anything reads the log. A column already present
     (a log made by this build and stamped back) is neither added nor
     marked. *)
   offContestMissing := False;
   markOffContestBackfill := False;
   if version < 10 then
      begin
      offContestMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V10_QSO_OFF_CONTEST_COLUMN.Name) +
                        '''')) = '';
      markOffContestBackfill := offContestMissing and
                                (PragmaAsString('SELECT 1 FROM qso WHERE ' +
                                                'record_kind = ''QSO'' LIMIT 1') <> '');
      end;

   (* v10 -> v11: DOES qso STILL HAVE ANY OF THE COLUMNS SCHEMA 11 REMOVED,
     WHAT ARE ITS COLUMNS NOW, AND WOULD A REBUILD LOSE ANYTHING ELSE -- all
     asked here, before anything changes, for the one-transaction reason
     (issue 94). The rebuild (RebuildQsoTable) drops the old table, and with
     it every trigger on it; and with foreign keys on, a rename rewrites a
     child table's reference to follow the OLD table. This schema has no
     trigger, no view and no foreign key on qso, so one in the file is not
     ours to destroy: the open is REFUSED before any change. A log with none
     of the sixteen (one made by this build and stamped back) is only
     re-stamped. *)
   rebuildQso := False;
   oldQsoColumns := '';
   if version < 11 then
      begin
      for i := Low(LOG_V11_DROPPED_QSO_COLUMNS) to High(LOG_V11_DROPPED_QSO_COLUMNS) do
         begin
         if PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                           'WHERE name = ''' + string(LOG_V11_DROPPED_QSO_COLUMNS[i].Name) +
                           '''')) <> '' then
            begin
            rebuildQso := True;
            end;
         end;
      if rebuildQso then
         begin
         blockers := UTF8Decode(PragmaRowsAsText(
            'SELECT type || '' '' || name FROM sqlite_master ' +
            'WHERE (type = ''trigger'' AND tbl_name = ''qso'') OR type = ''view''', ', '));
         if blockers = '' then
            begin
            blockers := UTF8Decode(PragmaRowsAsText(
               'SELECT ''foreign key from '' || m.name ' +
               'FROM sqlite_master m, pragma_foreign_key_list(m.name) f ' +
               'WHERE m.type = ''table'' AND f."table" = ''qso''', ', '));
            end;
         if blockers <> '' then
            begin
            raise ELogDatabaseError.CreateFmt(
               'The contest log "%s" is schema %d and must be upgraded to %d, ' +
               'which rebuilds its qso table. The file holds something this ' +
               'program never creates and the rebuild would destroy (%s), so ' +
               'the log was left as it is.',
               [FFileName, version, LOG_SCHEMA_VERSION, blockers]);
            end;
         (* ROW BY ROW, NEVER group_concat: see PragmaRowsAsText. *)
         oldQsoColumns := PragmaRowsAsText(
            'SELECT name FROM pragma_table_info(''qso'') ORDER BY cid', ',');
         end;
      end;

   (* v11 -> v12: IS qso.my_rover_qth MISSING -- asked here, before anything
     changes, for the one-transaction reason. A log the v10 -> v11 rebuild
     rebuilds gets it from the new table (LOG_QSO_TABLE ends with it), so it
     is added by ALTER only to a table that is not rebuilt. NULL in every
     existing row, which is the truth: no earlier build roved. *)
   roverQTHMissing := False;
   if version < 12 then
      begin
      roverQTHMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V12_QSO_ROVER_QTH_COLUMN.Name) +
                        '''')) = '';
      end;

   (* v12 -> v13: WHICH OF qso.my_sent_unit / my_rover_places ARE MISSING --
     asked here, before anything changes, for the same one-transaction
     reason. A rebuilt table already has both (LOG_QSO_TABLE ends with
     them). NULL in every existing row, which means "as before". *)
   SetLength(v13Missing, 0);
   if version < 13 then
      begin
      for i := Low(LOG_V13_QSO_COLUMNS) to High(LOG_V13_QSO_COLUMNS) do
         begin
         if PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                           'WHERE name = ''' + string(LOG_V13_QSO_COLUMNS[i].Name) +
                           '''')) = '' then
            begin
            SetLength(v13Missing, Length(v13Missing) + 1);
            v13Missing[High(v13Missing)] := i;
            end;
         end;
      end;

   (* v13 -> v14: WHICH OF qso.my_prefecture / my_power_class ARE MISSING --
     the v13 question, for the same one-transaction reason. A rebuilt table
     already has both (LOG_QSO_TABLE ends with them). NULL in every existing
     row: unknown, and nothing is backfilled. *)
   SetLength(v14Missing, 0);
   if version < 14 then
      begin
      for i := Low(LOG_V14_QSO_COLUMNS) to High(LOG_V14_QSO_COLUMNS) do
         begin
         if PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                           'WHERE name = ''' + string(LOG_V14_QSO_COLUMNS[i].Name) +
                           '''')) = '' then
            begin
            SetLength(v14Missing, Length(v14Missing) + 1);
            v14Missing[High(v14Missing)] := i;
            end;
         end;
      end;

   (* v14 -> v15: IS qso.my_member_no MISSING -- the same question, asked
     before anything changes. A rebuilt table already has it (LOG_QSO_TABLE
     ends with it). NULL in every existing row: unknown, nothing backfilled. *)
   memberNoMissing := False;
   if version < 15 then
      begin
      memberNoMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V15_QSO_MEMBER_NO_COLUMN.Name) +
                        '''')) = '';
      end;

   (* v15 -> v16: IS qso.rcvd_itu_region MISSING -- the same question, asked
     before anything changes. A rebuilt table already has it (LOG_QSO_TABLE
     ends with it). NULL in every existing row: no region, nothing
     backfilled. *)
   ituRegionMissing := False;
   if version < 16 then
      begin
      ituRegionMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V16_QSO_ITU_REGION_COLUMN.Name) +
                        '''')) = '';
      end;

   (* v16 -> v17: IS qso.rcvd_is_club_member MISSING -- the same question,
     asked before anything changes. A rebuilt table already has it
     (LOG_QSO_TABLE ends with it). NULL in every existing row: nothing
     backfilled (an old PCC member row keeps its mark in rcvd_qth, which the
     PCC class reads). *)
   clubMemberMissing := False;
   if version < 17 then
      begin
      clubMemberMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                        'WHERE name = ''' + string(LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN.Name) +
                        '''')) = '';
      end;

   (* v3 -> v4: IS message.edited MISSING, asked here with the v3 question and
     for the same reason -- before anything changes, so the migration stays
     one transaction. *)
   messageEditedMissing := False;
   if version < 4 then
      begin
      messageEditedMissing :=
         PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''message'') ' +
                        'WHERE name = ''' + string(LOG_V4_MESSAGE_COLUMN.Name) +
                        '''')) = '';
      end;

   (* v2 -> v3: WHICH my_* COLUMNS ARE MISSING, asked BEFORE anything is
     changed. PragmaAsString ends the transaction around itself, so asking
     between two ALTERs would commit the first on its own; asking first keeps
     the whole migration one transaction. GUARDED BY table_info, as the note
     on LOG_SCHEMA_VERSION requires, so a column already present -- a
     half-finished hand repair, a log created by this build and stamped back
     -- is left alone rather than failing the open. *)
   SetLength(missing, 0);
   if version < 3 then
      begin
      for i := Low(LOG_V3_QSO_COLUMNS) to High(LOG_V3_QSO_COLUMNS) do
         begin
         (* UTF8Encode LAST, as for the version stamp below: the names are
           our own ASCII, and an encode of the whole is exact where an
           AnsiString cast of a UnicodeString expression is a narrowing the
           build counts. *)
         if PragmaAsString(UTF8Encode('SELECT name FROM pragma_table_info(''qso'') ' +
                           'WHERE name = ''' + string(LOG_V3_QSO_COLUMNS[i].Name) +
                           '''')) = '' then
            begin
            SetLength(missing, Length(missing) + 1);
            missing[High(missing)] := i;
            end;
         end;
      end;

   (* NO LOG LINE HERE. This unit has no logger by design -- it is a leaf
     that raises rather than reports, so that a standalone tool linking it
     needs nothing assigned. uLogStore announces the open and is where a
     migration notice belongs if one is wanted. *)
   (* v1 -> v2: the session_state table, which replaced the .RST file. *)
   if version < 2 then
      begin
      FConnection.ExecuteDirect(
         'CREATE TABLE IF NOT EXISTS session_state ('
         + ' key TEXT PRIMARY KEY,'
         + ' value TEXT NOT NULL,'
         + ' saved_at INTEGER)');
      end;

   (* v2 -> v3: the my_* columns, NULL in every existing row -- which is what
     "never captured" is (my_source NULL), so no row needs touching. ADD
     COLUMN appends, and the CREATE TABLE ends with these columns in the same
     order, so a migrated table and a new one match column for column. *)
   for i := 0 to High(missing) do
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V3_QSO_COLUMNS[missing[i]].Name) +
         ' ' + string(LOG_V3_QSO_COLUMNS[missing[i]].Declaration)));
      end;

   (* v3 -> v4: message.edited, 0 in every existing row -- an older build
     never recorded which memories the operator edited, so none is restored
     (Q113). Appended, like the v3 columns, so a migrated table and a new
     one match. *)
   if messageEditedMissing then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE message ADD COLUMN ' + string(LOG_V4_MESSAGE_COLUMN.Name) +
         ' ' + string(LOG_V4_MESSAGE_COLUMN.Declaration)));
      end;

   if version < 5 then
      begin
      FConnection.ExecuteDirect(LOG_V5_DELIVERY_TABLE);
      FConnection.ExecuteDirect(LOG_V5_DELIVERY_INDEX);
      FConnection.ExecuteDirect(LOG_V5_DELIVERY_CONTACT_INDEX);
      end;

   (* A schema-5 log from before last_sent: 0 in every existing row, which is
     "never answered" -- true of what this log can say. *)
   if lastSentMissing then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE external_delivery ADD COLUMN ' +
         string(LOG_V5_DELIVERY_LAST_SENT_COLUMN.Name) + ' ' +
         string(LOG_V5_DELIVERY_LAST_SENT_COLUMN.Declaration)));
      end;

   (* v5 -> v6: qso.rcvd_year, NULL ("no year") in every existing row, added
     only when it is missing (a hand repair, or a log made by this build and
     stamped back, keeps its column). *)
   if yearMissing then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V6_QSO_YEAR_COLUMN.Name) +
         ' ' + string(LOG_V6_QSO_YEAR_COLUMN.Declaration)));
      end;

   (* v5/v6 -> v7: FOR A CONTEST THAT KEEPS ITS YEAR IN THE ZONE SLOT, EVERY
     ROW'S rcvd_year IS rcvd_zone -- OVERWRITING (issue 298, stage 2). Below 7
     the zone column was the one every reader read and every writer kept
     right; rcvd_year was a copy, and Edit QSO saved a new zone beside the old
     year. So NO WHERE: a zone an edit cleared (NULL) clears the year too, and
     0 is the year 00. The zone column is left as it is: StoreLicenceYear
     still writes both. Any other contest's rows are untouched. *)
   if carryYears then
      begin
      FConnection.ExecuteDirect('UPDATE qso SET rcvd_year = rcvd_zone');
      end;

   (* v7 -> v8: qso.year_sent, NULL in every existing row until the store's
     backfill, and the mark that asks for it -- both in this transaction, so
     a migrated log either has the column AND the mark, or neither. *)
   if yearSentMissing then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V8_QSO_YEAR_SENT_COLUMN.Name) +
         ' ' + string(LOG_V8_QSO_YEAR_SENT_COLUMN.Declaration)));
      end;
   if markYearSentBackfill then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'INSERT OR REPLACE INTO session_state (key, value, saved_at) VALUES (''' +
         string(LOG_YEAR_SENT_BACKFILL_KEY) + ''', ''1'', NULL)'));
      end;

   (* v8 -> v9: the rest of our station's my_* columns, NULL in every existing
     row, appended in the CREATE TABLE's order after year_sent -- and the mark
     that asks for the backfill, in this same transaction. *)
   for i := 0 to High(v9Missing) do
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V9_QSO_COLUMNS[v9Missing[i]].Name) +
         ' ' + string(LOG_V9_QSO_COLUMNS[v9Missing[i]].Declaration)));
      end;
   if markStationFactsBackfill then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'INSERT OR REPLACE INTO session_state (key, value, saved_at) VALUES (''' +
         string(LOG_STATION_FACTS_BACKFILL_KEY) + ''', ''1'', NULL)'));
      end;

   (* v9 -> v10: qso.is_off_contest, 0 in every existing row until the store's
     stamp, appended after the schema-9 columns -- and the mark that asks for
     the stamp, in this same transaction. *)
   if offContestMissing then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V10_QSO_OFF_CONTEST_COLUMN.Name) +
         ' ' + string(LOG_V10_QSO_OFF_CONTEST_COLUMN.Declaration)));
      end;
   if markOffContestBackfill then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'INSERT OR REPLACE INTO session_state (key, value, saved_at) VALUES (''' +
         string(LOG_OFF_CONTEST_BACKFILL_KEY) + ''', ''1'', NULL)'));
      end;

   (* v10 -> v11: THE REBUILD, LAST, so the table it copies already has every
     column the steps above added. The kept columns are the table's columns
     as asked above, plus those added since, less the sixteen. *)
   if rebuildQso then
      begin
      added := TStringList.Create;
      try
         for i := 0 to High(missing) do
            begin
            added.Add(LOG_V3_QSO_COLUMNS[missing[i]].Name);
            end;
         if yearMissing then
            begin
            added.Add(LOG_V6_QSO_YEAR_COLUMN.Name);
            end;
         if yearSentMissing then
            begin
            added.Add(LOG_V8_QSO_YEAR_SENT_COLUMN.Name);
            end;
         for i := 0 to High(v9Missing) do
            begin
            added.Add(LOG_V9_QSO_COLUMNS[v9Missing[i]].Name);
            end;
         if offContestMissing then
            begin
            added.Add(LOG_V10_QSO_OFF_CONTEST_COLUMN.Name);
            end;
         RebuildQsoTable(QsoRebuildCopyList(oldQsoColumns, added));
      finally
         added.Free;
      end;
      end;

   (* v11 -> v12: qso.my_rover_qth, NULL in every existing row -- after the
     rebuild, whose new table already ends with it. *)
   if roverQTHMissing and (not rebuildQso) then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V12_QSO_ROVER_QTH_COLUMN.Name) +
         ' ' + string(LOG_V12_QSO_ROVER_QTH_COLUMN.Declaration)));
      end;

   (* v12 -> v13: my_sent_unit and my_rover_places, NULL in every existing
     row -- after the rebuild, whose new table already ends with them. *)
   if not rebuildQso then
      begin
      for i := 0 to High(v13Missing) do
         begin
         FConnection.ExecuteDirect(UTF8Encode(
            'ALTER TABLE qso ADD COLUMN ' + string(LOG_V13_QSO_COLUMNS[v13Missing[i]].Name) +
            ' ' + string(LOG_V13_QSO_COLUMNS[v13Missing[i]].Declaration)));
         end;
      end;

   (* v13 -> v14: my_prefecture and my_power_class, NULL in every existing
     row -- after the rebuild, whose new table already ends with them. *)
   if not rebuildQso then
      begin
      for i := 0 to High(v14Missing) do
         begin
         FConnection.ExecuteDirect(UTF8Encode(
            'ALTER TABLE qso ADD COLUMN ' + string(LOG_V14_QSO_COLUMNS[v14Missing[i]].Name) +
            ' ' + string(LOG_V14_QSO_COLUMNS[v14Missing[i]].Declaration)));
         end;
      end;

   (* v14 -> v15: my_member_no, NULL in every existing row -- after the
     rebuild, whose new table already ends with it. *)
   if memberNoMissing and (not rebuildQso) then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V15_QSO_MEMBER_NO_COLUMN.Name) +
         ' ' + string(LOG_V15_QSO_MEMBER_NO_COLUMN.Declaration)));
      end;

   (* v15 -> v16: rcvd_itu_region, NULL in every existing row -- after the
     rebuild, whose new table already ends with it. *)
   if ituRegionMissing and (not rebuildQso) then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V16_QSO_ITU_REGION_COLUMN.Name) +
         ' ' + string(LOG_V16_QSO_ITU_REGION_COLUMN.Declaration)));
      end;

   (* v16 -> v17: rcvd_is_club_member, NULL in every existing row -- after the
     rebuild, whose new table already ends with it. *)
   if clubMemberMissing and (not rebuildQso) then
      begin
      FConnection.ExecuteDirect(UTF8Encode(
         'ALTER TABLE qso ADD COLUMN ' + string(LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN.Name) +
         ' ' + string(LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN.Declaration)));
      end;

   (* AND THE VERSION, IN THE SAME TRANSACTION, THEN ONE COMMIT (R5,
     2026-10-23). This committed the ALTERs and then stamped the version
     through ExecPragma, which ends the transaction around itself -- two
     commits, so a failure between them left the new columns under the old
     number. The presence checks above would have finished the job at the
     next open, but the comments here claimed one transaction and it was
     not. user_version IS transactional in SQLite (journal_mode and
     synchronous are not, which is why those go through ExecPragmaRaw), so
     it rides with the ALTERs: everything lands, or nothing does and the
     next open starts again from the old number. ExecuteDirect begins the
     transaction when no change above already has.

     The version is a small integer, so its digits are ASCII and UTF8Encode
     is exact where an AnsiString cast would be a narrowing the build
     counts. Encoded LAST: concatenating onto the result would promote it
     back to UnicodeString. *)
   FConnection.ExecuteDirect(UTF8Encode('PRAGMA user_version = '
                                        + IntToStr(LOG_SCHEMA_VERSION)));
   FTransaction.Commit;
end;

(* THE SCHEMA-11 REBUILD OF qso (issue 94) -- SQLite's own recipe for a change
  ALTER TABLE cannot make (sqlite.org/lang_altertable.html, "other kinds of
  table schema changes"), run inside MigrateSchema's transaction, so it
  commits with the version stamp or not at all.

  RENAME THE OLD TABLE FIRST, THEN CREATE THE NEW ONE UNDER ITS OWN NAME, and
  not the other way round: a table created as qso_new and renamed has its
  stored CREATE text rewritten by SQLite, so it would not be LOG_QSO_TABLE.
  Created as qso, it is -- a migrated log and a new one are the same in
  sqlite_master.

  THE AUTOINCREMENT HIGH-WATER MARK IS KEPT. The rename carries qso's
  sqlite_sequence row to the old name; copying the rows gives the new table a
  row of its own at max(id), which is LOWER than the old mark wherever the
  newest rows were deleted (Clear Log deletes every row). So the new row is
  replaced by the old one before the old table, and its row, are dropped: an
  id is never handed out twice.

  The old table's indexes go with it, and LOG_QSO_INDEXES puts them back --
  after the drop, because they keep their names through the rename. *)
procedure TLogDatabase.RebuildQsoTable(const aCopyList: AnsiString);
const
   OLD_QSO = 'qso_before_v11';
   (* TYPED, for the reason COLUMN_SEPARATOR is (QsoRebuildCopyList). *)
   INSERT_HEAD: AnsiString = 'INSERT INTO qso (';
   INSERT_SELECT: AnsiString = ') SELECT ';
   INSERT_FROM: AnsiString = ' FROM ' + OLD_QSO;
var
   i: integer;
begin
   FConnection.ExecuteDirect('ALTER TABLE qso RENAME TO ' + OLD_QSO);
   FConnection.ExecuteDirect(LOG_QSO_TABLE);
   FConnection.ExecuteDirect(INSERT_HEAD + aCopyList + INSERT_SELECT +
                             aCopyList + INSERT_FROM);
   FConnection.ExecuteDirect('DELETE FROM sqlite_sequence WHERE name = ''qso''');
   FConnection.ExecuteDirect('INSERT INTO sqlite_sequence (name, seq) ' +
                             'SELECT ''qso'', seq FROM sqlite_sequence ' +
                             'WHERE name = ''' + OLD_QSO + '''');
   FConnection.ExecuteDirect('DROP TABLE ' + OLD_QSO);
   for i := Low(LOG_QSO_INDEXES) to High(LOG_QSO_INDEXES) do
      begin
      FConnection.ExecuteDirect(LOG_QSO_INDEXES[i]);
      end;
end;

procedure TLogDatabase.Close;
begin
   if FConnection.Connected then
      begin
      (* Anything uncommitted at close is by definition not wanted -- a
        committed QSO is committed at the moment it is logged (plan 9b).
        Rollback, not FTransaction.Rollback: see Rollback. *)
      Rollback;
      FConnection.Close;
      end;
   FFileName := '';
   FJournalMode := '';
   FSynchronous := -1;
   FSQLiteVersion := '';
   FWritableFailure := lwfNone;
   FForeignKeysEnforced := False;
   FReadOnly := False;
   FImmutable := False;
end;

procedure TLogDatabase.Rollback;
var
   sqliteHadOne: boolean;
begin
   if not FTransaction.Active then
      begin
      Exit;
      end;

   try
      FTransaction.Rollback;
   except
      on EDatabaseError do
         begin
         (* WHICH SIDE IS WRONG? A raw BEGIN -- execsql, the path sqldb's own
           BEGIN takes, beneath its bookkeeping -- succeeds only when SQLite
           holds NO transaction. *)
         sqliteHadOne := False;
         try
            FConnection.ExecutePragma('BEGIN');
         except
            on EDatabaseError do
               begin
               sqliteHadOne := True;
               end;
         end;

         if sqliteHadOne then
            begin
            (* The transaction is real and its ROLLBACK failed: that failure
              is the one to report. *)
            raise;
            end;

         (* SQLite had ended it, and now holds the empty one just begun, so
           sqldb's ROLLBACK has something to end and the two agree again. *)
         FTransaction.Rollback;
         end;
   end;
end;

function TLogDatabase.SchemaVersion: integer;
var
   q: TSQLQuery;
begin
   Result := 0;
   if not IsOpen then
      begin
      Exit;
      end;

   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FConnection;
      q.SQL.Text := 'PRAGMA user_version';
      q.Open;
      if not q.EOF then
         begin
         Result := q.Fields[0].AsInteger;
         end;
      q.Close;
   finally
      q.Free;
   end;
end;

initialization
   InitCriticalSection(GSqliteLock);
{$IFNDEF WINDOWS}
   (* THE RUNTIME LIBRARY IS libsqlite3.so.0. THE NAME FPC ASKS FOR IS NOT.

     FPC binds SQLite dynamically and its default name is unversioned --
     `Sqlite3Lib = 'libsqlite3.' + sharedsuffix` (sqlite3.inc:30), so
     `libsqlite3.so`. On Debian and its derivatives that bare symlink is
     shipped by libsqlite3-DEV, a package no operator installs. A normal
     machine has only:

         libsqlite3.so.0        -> libsqlite3.so.0.8.6
         libsqlite3.so.0.8.6

     so the load fails on a system that has SQLite perfectly well installed,
     and TR4W then reports that the contest log cannot be opened. NY4I hit
     this on Linux Mint (2026-09-09) having installed the `sqlite3` package,
     which is the COMMAND-LINE TOOL and contains no shared library at all.

     Requiring a -dev package at runtime is not a shippable answer, so ask
     for the versioned soname that actually exists. This is the same class of
     defect as the hardcoded 'sqlite3.dll' that CLAUDE.md already calls out:
     a library NAME that is really a platform assumption.

     macOS is left on the default. Homebrew installs libsqlite3.dylib and the
     system ships one in /usr/lib, so the unversioned name resolves there --
     and an unverified name is exactly the mistake this is fixing. *)
{$IFDEF LINUX}
   SQLiteDefaultLibrary := 'libsqlite3.so.0';
{$ENDIF}
{$ENDIF}

finalization
   DoneCriticalSection(GSqliteLock);

end.
