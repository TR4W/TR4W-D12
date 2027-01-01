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

(* THE CONTEST LOG -- THE ONE SQLITE DATABASE, AND EVERY WRITE TO IT.

  THIS HEADER DESCRIBED STEP B2 UNTIL 2026-10-17: a shadow written alongside
  an authoritative .TRW, opened lazily on the first append, each call made
  AFTER the binary record was on disk. Every clause of that stopped being true
  at B5 (2026-09-24), and the premise outlived it in two branches -- an append
  that updated the newest imported row instead of inserting, and a rewrite
  that returned without writing, both on the reasoning that the .TRW already
  held the QSO. They are deleted; uTestLogStore pins what replaced them.

  WHAT IS TRUE NOW:

    The database IS the log. tAddQSOToLog writes here and nowhere else; the
    .TRW is IMPORT-ONLY, read once by EnsureOpen to migrate a contest this
    build has never opened, and never written.

    It is opened at STARTUP, by LogStoreApplyContestConfig, before anything
    is logged. Every entry point still goes through EnsureOpen, so a caller
    that comes first gets the same log.

    A write failure is put in front of the operator (see Disable): there is
    no fallback behind it, so a QSO that did not commit is not acknowledged.
    A DISK THAT WOULD NOT TAKE THE WRITE (full, or a write error) leaves the
    log open READ-ONLY, so it can still be viewed (2026-11-18); any other
    failure -- corruption, a failed open -- DISABLES the store.
    docs/SQLITE_MIGRATION_TASKS.md has the history. *)
unit uLogStore;

{$I tr4w.inc}

interface

uses
   Classes,          (* TStrings -- LogStoreRecordCabrilloHeader *)
   VC,
   uLogRepository,   (* TLogRepository -- see LogStoreRepository *)
   uWireQso,         (* TWireValues -- the wire rows below *)
   uQsoMyFacts,      (* TQsoMyFacts -- the editor's read and write below *)
   (* STATION_FACT_IN_RECORD -- where each station fact lives on a QSO (log
     schema 9): LogStoreCurrentMyFacts captures by it, and
     TStationFactCorrections is the station-value correction's argument. *)
   uStationFactRecord,
   uCallStation,        (* TCallStation (issue 604) *)
   uExternalDelivery, (* TDeliveryStatusList -- LogStoreReadDeliveriesAtIndex *)
   uExternalLoggerActions, (* TResendMode, TResendTally -- LogStoreResendToExternalLogger *)
   uLogRestore,      (* TLogRestoreResult -- LogStoreRestoreLog *)
   uLogMemberNumberMove, (* TOldMemberNumberHome -- LogStoreOldMemberNumberHome *)
   uBackupCopier;    (* TBackupCopyFailure -- LogStoreBackupPeriodic's short reason *)

(* PUT A QSO IN THE LOG, AND SAY WHETHER IT IS ACTUALLY THERE.

  True ONLY after the SQLite transaction carrying this QSO has committed. That
  is the persistence boundary and there is no weaker one worth reporting: with
  synchronous=FULL a committed transaction is on the storage device.

  IT WAS A PROCEDURE AND THAT WAS A DURABILITY HOLE (Codex review,
  2026-09-11). It caught every exception, disabled the store, and returned
  normally -- so the caller incremented the QSO count, refreshed the log
  display and reported success for a contact that reached no disk anywhere.
  Disk-full, a permission change, a locked file or a failed commit all
  produced a QSO that existed only in the totals until the program closed.

  And after the first failure the store is disabled, so every SUBSEQUENT QSO
  returned immediately -- and was acknowledged too. One transient error and the
  rest of the contest was being logged to nothing.

  The caller's obligation is the whole point of the return value: do not count
  it, do not draw it, do not tell the network about it and do not clear the
  entry fields until this says True. Never raises. *)
function LogStoreAppendQSO(const aQso: ContestExchange): boolean;

(* OUR STATION AS THE LAST SUCCESSFUL LogStoreAppendQSO RECORDED IT -- what
  live entry hands the final score's view beside that QSO (log schema 3,
  stage 3), so a whole-log rule reads the station the row holds. Ask it only
  right after an append answered True; NotCapturedMyFacts before any. *)
function LogStoreLastAppendedMyFacts: TQsoMyFacts;

type
   (* What LogStoreReadLastLoggedQSO found. *)
   TLastLoggedQso = (
      llqNone,         // nothing logged here since this log was opened
      llqRead,         // the contact as the log holds it now
      llqDeleted,      // that contact is deleted, or not in the log any more
      llqUnreadable);  // the log could not be read (tr4w.log says why)

(* THE LAST CONTACT THIS STATION LOGGED, READ FROM THE LOG NOW -- issue 510,
  for "Repeat Last Location (2nd Op)". The store remembers that contact's
  GUID when the append commits and nothing else about it, so an edit made
  since is in what this returns.

  THE GUID, because no edit can change it: it is in no UPDATE (Edit QSO, a
  peer's edit, a rescore). (ceQSOID1, ceQSOID2) is written again by every
  edit and is not unique in old logs.

  Only a QSO logged HERE is remembered: not a note, a QTC record, an import
  or a contact from the network. LogStoreClose forgets it, so it never
  outlives its log, and nothing keeps it across a restart.

  A deleted contact is NEVER replaced by an older one. aQso is clear unless
  llqRead. Never raises, and a failed read never disables the store. *)
function LogStoreReadLastLoggedQSO(out aQso: ContestExchange): TLastLoggedQso;

type
   (* One per leg of LogStoreAppendLiveQSOs, in the legs' order. *)
   TLiveQsoFacts = array of TQsoMyFacts;
   TLiveQsoRowIds = uLogRepository.TInt64Array;

(* EVERY LEG OF ONE OPERATOR ENTRY IN ONE TRANSACTION -- ALL OR NONE (issues
  347 and 348; docs/LOG_COMMIT_BEFORE_PUBLISH_PLAN.md section 2c, plan
  commit 2). A county line, several parks or a rover boundary is ONE Enter,
  and its rows are committed together or not at all.

  THE LIVE APPEND, FOR N ROWS. Each leg is written exactly as a one-row
  LogStoreAppendQSO writes its QSO: its contest's rule stamped
  (StampOffContest), our station and the sent exchange captured NOW, for a
  QSO only and the sent exchange only for one logged here, county-line
  grouping by exchange id (the legs see each other inside the transaction),
  and the durable external-logger capture inside the same transaction.
  External delivery is started once, after the commit. It is NOT
  LogStoreAppendQSOs, whose rows carry their FILE's station and which keeps
  the import's failure rules.

  True ONLY after the COMMIT, with aFacts[i] what leg i recorded as our
  station and aRowIds[i] its row id; LogStoreLastAppendedMyFacts is then the
  LAST leg's. On False both are empty, no row of the entry is in the log,
  and LogStoreLastAppendedMyFacts is unchanged. A failure takes the live
  rules, the same as one QSO's: a busy log is tried again WHOLE, and after
  the last try refused with the store open; a disk that will not take it leaves the log
  read-only; anything else disables the store. An entry of no legs is False
  and writes nothing. Never raises. *)
function LogStoreAppendLiveQSOs(const aLegs: array of ContestExchange;
                                out aFacts: TLiveQsoFacts;
                                out aRowIds: TLiveQsoRowIds): boolean;

(* THIS STATION'S MY_ VALUES AS THEY ARE NOW -- exactly what a QSO logged at
  this moment records (Source mfsLogged). What an ADIF import stamps on a
  record that names none (NY4I, 2026-10-18). *)
function LogStoreCurrentMyFacts: TQsoMyFacts;

(* WHO MAKES THIS CONTACT, for one made here now: who is logged in, else the
  station the store records on it (FillBlankOperator, issue 184). Before anything is
  built from the contact, so that the row, the network packet, the loggers and the
  statistics name the same operator. *)
procedure LogStoreStampOperator(var aQso: ContestExchange);

(* THE FACTS THE STORE WILL RECORD ON aQso when it is logged now: the session's,
  plus a rover's own place. The DXKeeper hand-off of a QSO being logged reads
  them, so its ADIF is the record the export will write later. *)
function CaptureMyFactsNow(const aQso: ContestExchange): TQsoMyFacts;

(* Rewrites the log's newest row -- what Alt-Y (DeleteLastContact) rewrites.
  Writes even when this call migrated the log: the .TRW
  never holds the rewrite.  Never raises.

  TRUE ONLY WHEN THE REWRITE IS COMMITTED (issue 349, 2026-11-22): the row
  was found, the UPDATE changed it, and the COMMIT returned. False for every
  other ending -- a read-only or disabled store, an empty log, a write or a
  commit that failed (Disable has then said so and rolled back). It was a
  procedure, so Alt-Y told the network and the operator "deleted" whatever
  happened. A caller that tells anyone of the change does so after a True. *)
function LogStoreUpdateNewestQSO(const aQso: ContestExchange): boolean;

(* Rewrites the row matching a record's POSITION in the binary log -- what the
  QSO editor does with a byte offset.  Never raises.  True only when the
  rewrite is committed -- see LogStoreUpdateNewestQSO; a position that names
  no row is False. *)
function LogStoreUpdateQSOAtIndex(aRecordIndex: Int64; const aQso: ContestExchange): boolean; overload;

(* THE SAME, AND OUR STATION FOR THAT QSO WITH IT -- Edit QSO when the operator
  changed one of the my_* values (NY4I, ruling B). Both writes are ONE
  transaction: one commit, or neither. aFacts.Source is written as given;
  the editor passes mfsEdited. Never raises. True only when both are
  committed. *)
function LogStoreUpdateQSOAtIndex(aRecordIndex: Int64; const aQso: ContestExchange;
                                  const aFacts: TQsoMyFacts): boolean; overload;

(* OUR STATION AS RECORDED for the QSO at a record position -- what Edit QSO
  shows. NotCapturedMyFacts for a row written before schema 3. False, with
  NotCapturedMyFacts, when the log is not usable or holds no such row.
  Never raises. *)
function LogStoreReadMyFactsAtIndex(aRecordIndex: Int64;
                                    out aFacts: TQsoMyFacts): boolean;

(* EVERY EXTERNAL-LOGGER DELIVERY of the QSO at a record position -- what
  Edit QSO's delivery window lists, one element per destination
  (uExternalDelivery.ExternalDeliveryStatusesOfQso, read through its own
  read-only connection so it sees what the delivery workers have committed).
  False, with an empty list, when the QSO has no delivery row, the log is not
  usable, or the read fails; a failure is logged and the store stays
  enabled. Never raises. *)
function LogStoreReadDeliveriesAtIndex(aRecordIndex: Int64;
                                       out aStatuses: TDeliveryStatusList): boolean;

(* THE DELIVERY RECORD OF A DESTINATION THAT GIVES NO REPLY (DXKeeper): one
  external_delivery row, written on the MAIN thread in its own short
  transaction and committed. False when nothing was written -- the log is not
  usable or read-only, no QSO carries the key, or the write failed. A failure
  is logged and rolled back; it never disables the store, because a status row
  is not the operator's data. Never raises. *)
function LogStoreRecordExternalHandOff(aHandOff: TExternalHandOff): boolean;

type
   (* Re-exported so a caller can collect rows for LogStoreUpdateQSOsByRowId
     without using uLogRepository itself -- and taking on every name it
     declares into a uses clause where order decides which one wins. *)
   TLogRowUpdates = uLogRepository.TLogRowUpdates;

(* REWRITES MANY ROWS, BY ROW ID, IN ONE TRANSACTION -- ALL OR NONE.

  What a whole-log pass wants: the rescore and the dupe- and mult-sheet
  clears read every row through uLogSource.LogSourceNextWithRowId, collect
  the ones they changed, and hand them here. Section 9c, F4: one commit
  instead of one per row, and no OFFSET walk to find each row again.

  True when every row was written and the transaction committed (also for an
  empty list). On failure the batch is ROLLED BACK -- the log holds exactly
  what it held before -- and the failure is reported and the store disabled,
  the same rule as every other write here: LogStoreIsUsable then says so,
  which is what /RESCORE's exit code reads. Never raises. *)
function LogStoreUpdateQSOsByRowId(aUpdates: TLogRowUpdates): boolean;

(* THE SUBMODES THE OPERATOR GAVE FOR CONTACTS THAT HAD NONE (issue 582),
  aSubmodes[i] for aRowIds[i]. As a station correction: a dated, verified
  backup first, and no backup means no change; then one transaction, each row
  owed to the multi-op server and captured for the durable external loggers.

  EACH ROW IS READ AGAIN HERE, and written only while SubmodeIsUnknown still says
  so: a peer's edit or delete can arrive while the operator is being asked.
  aWritten[i] says whether aRowIds[i] was written. False, with aReason in the
  operator's words, when no row was; no backup is made when none can be. The
  rescore and the edit events, for the written rows, are the caller's. Never
  raises. *)
function LogStoreSetSubmodes(const aRowIds: array of Int64;
                             const aSubmodes: array of ExtendedModeType;
                             const aBackupDir: string;
                             var aWritten: array of boolean;
                             out aReason: string): boolean;

(* MARKS THE QSOS OF A WAE QTC BOOK "SENT IN A QTC", BY ROW ID, IN ONE
  TRANSACTION (issue 385). aRowIds are the rows the book was offered from
  (LOGWAE captures them). Each row is READ HERE, inside the transaction, and
  only its sent_in_qtc and server_dirty change -- an edit made since the book
  was offered is kept. A row that is gone, deleted, not a QSO or already
  marked is skipped (logged). aMarked (the caller's, empty) receives every
  row as written, for the network; read it only after a True.

  True only after the COMMIT (also when nothing needed marking). False for
  a disabled or read-only store or a failed write, which takes the store's
  usual failure rules (Disable: busy refused, full disk read-only) and
  leaves the log as it was. Never raises. *)
function LogStoreMarkSentInQTC(const aRowIds: array of Int64;
                               aMarked: TLogRowUpdates): boolean;

(* A WAE QTC SERIES, ALL OR NOTHING (2026-11-26): its QTC records appended as
  the live append writes them (LogStoreAppendLiveQSOs), and -- for a series we
  SENT -- the QSOs it reported marked "sent in a QTC" exactly as
  LogStoreMarkSentInQTC marks them, in ONE transaction. A received series
  passes no row ids. aMarked (the caller's, empty) receives the marked rows,
  for the network, only after a True. True only after the COMMIT; on False no
  record and no mark is in the log, and the failure has taken the live
  append's rules (busy retried whole, a full disk read-only, else Disable).
  Never raises. *)
function LogStoreAppendQTCSeries(const aRecords: array of ContestExchange;
                                 const aMarkRowIds: array of Int64;
                                 aMarked: TLogRowUpdates): boolean;

type
   (* Re-exported for the same reason as TLogRowUpdates. *)
   TLogQsoAppends = uLogRepository.TLogQsoAppends;

(* APPENDS MANY QSOS IN ONE TRANSACTION -- ALL OR NONE.

  The ADIF import's write. NY4I, 2026-10-14: the import is all or nothing --
  one record that will not go in, and nothing goes in. Each QSO is written as
  LogStoreAppendQSO writes one (the contest stamped from the record,
  county-line grouping), all in TLogRepository.AppendBatch's one transaction
  -- EXCEPT what it sent and where our station was, which are the row's own
  as the batch was given them, never captured from the live station (log
  schema 3, stage 2: the D3 fix).

  True when every QSO was written and the transaction committed (also for an
  empty list). On failure the batch is ROLLED BACK and the log holds exactly
  what it held before; aFailedIndex is the 0-based index of the QSO that
  failed, or -1 when the failure was not one QSO's (the log would not open,
  the commit failed), and aFailure is the reason, fit to show.

  THE STORE STAYS ENABLED WHEN THE ROLLBACK SUCCEEDED, which is a deliberate
  difference from LogStoreUpdateQSOsByRowId. A record that will not insert --
  an ADIF record with no CALL is the realistic one, since callsign is NOT
  NULL -- says something about the FILE, not about the log, and the log is
  provably as it was. Disabling would stop the operator logging for the rest
  of the session over a bad line in a file. If the failure was the disk, the
  next QSO's own append meets it and fails closed there, which is the moment
  that matters. When the ROLLBACK itself fails the log's state is not known,
  and then the store is disabled exactly as every other write failure
  disables it. Never raises. *)
function LogStoreAppendQSOs(aQsos: TLogQsoAppends; out aFailedIndex: integer;
                            out aFailure: string): boolean;

(* THE VALIDITY CHECK FOR EXCHANGE IDS: are there QSOs in the log with none?

  NY4I, 2026-10-14: a rescore no longer mints an exchange id, and a missing
  one is REPORTED on validity check rather than invented. False when there
  are any, with aReport giving the count and the first few (call and time);
  True with a sentence saying so when there are none. A log that cannot be
  opened is a False with the reason -- a check that cannot run has not
  passed. Reads only. Registered with uVerificationChecks, which is the Tools
  menu's verification window. *)
function LogStoreCheckExchangeIds(out aReport: string): boolean;
(* The same, for QSOs that name no operator (issue 184). *)
function LogStoreCheckOperators(out aReport: string): boolean;

(* Rewrites the row the multi-op network identifies by (ceQSOID1, ceQSOID2).
  Does nothing when that pair is unset.  Never raises. *)
(* True when a QSO with that network key was found and rewritten.

  IT RETURNS SOMETHING NOW BECAUSE THE CALLER NEEDS IT. uNet's
  FindAndUpdateQSOInLog used to answer that question itself, by scanning
  the .TRW backwards until the key matched -- so it knew whether it had
  found one. The scan is gone; the answer has to come from here. *)
function LogStoreUpdateQSOBySessionIds(const aQso: ContestExchange): boolean;

type
   (* Re-exported, as TLogRowUpdates is, so a caller needs no uLogRepository. *)
   TQsoSessionKey = uLogRepository.TQsoSessionKey;
   TQsoSessionKeys = uLogRepository.TQsoSessionKeys;
   TUnsentKeys = uLogRepository.TUnsentKeys;

(* THE MULTI-OP SERVER'S BOOKKEEPING -- Phase 1, C5 (2026-10-27). See
  TLogRepository.ReadUnsentKeys for what "owed" means.

  LogStoreReadUnsentKeys answers every row the server still has to hear
  about, as keys, oldest first. False when the log cannot be read; a READ, so a
  failure is reported and the store stays enabled. It leaves the log as it was.

  LogStoreMarkServerProgress writes sent_to_server = 1 for aSent and
  server_dirty = 0 for aEditsDone, ONE TRANSACTION, FLAGS ONLY, and commits. A
  key that matches no row changes nothing. A write failure disables the store
  like every other write here. True when the transaction committed (also for two
  empty lists).

  LogStoreCountUnsentToServer: how many networked rows the server has never been
  given, and how many it holds an older version of. *)
function LogStoreReadUnsentKeys(out aKeys: TUnsentKeys): boolean;

type
   (* Re-exported, as TLogRowUpdates is, so a caller needs no uLogRepository. *)
   TWireSave = uLogRepository.TWireSave;
   TServerRowKeys = uLogRepository.TServerRowKeys;
   TWireValuesList = uLogRepository.TWireValuesList;
   TGuidArray = uLogRepository.TGuidArray;
   TGuidTest = uLogRepository.TGuidTest;

(* THE WIRE, FROM AND TO THE LOG (protocol 5, 2026-11-22). A row travels as the
  qso table's on-wire columns (uQsoColumns.QsoWireColumns), identified by its
  guid.

  LogStoreReadWireValues reads a COMMITTED row's wire values by row id; False,
  with no values, when there is no such row or the log cannot be read (reported).
  LogStoreRowIdBySessionIds finds a row from a record's (ceQSOID1, ceQSOID2): 0
  for none and for (0, 0). LogStoreNewestRowId and LogStoreRowIdAtIndex find the
  rows the editors and Alt-Y address. A READ each; they never disable the store.

  LogStoreSaveWireRow stores a row that arrived (TLogRepository.SaveWireRow) and
  COMMITS it: True means committed, or nothing to write (aSave says which --
  wsAlreadyHeld, wsNoIdentity). False when the log refused or failed (a failure
  disables the store like every other write here) -- the caller reports it.
  LogStoreUpdateWireRow replaces the on-wire columns of the row holding that
  guid and commits; aFound False (and True returned) when no row holds it.

  LogStoreCollectGuids and LogStoreCollectRowKeysForServer are the catch-up's
  reads (TLogRepository). *)
function LogStoreReadWireValues(aRowId: Int64; out aValues: TWireValues): boolean;
(* Several rows in one statement (TLogRepository.ReadWireValuesBatch): aValues[i]
  belongs to aRowIds[i] and is empty when there is no such row. False when the
  log could not be read. *)
function LogStoreReadWireValuesBatch(const aRowIds: array of Int64;
                                     out aValues: TWireValuesList): boolean;
function LogStoreRowIdBySessionIds(aSessionId, aSessionSeq: Int64): Int64;
function LogStoreRowIdByGuid(const aGuid: string): Int64;
function LogStoreNewestRowId: Int64;
function LogStoreRowIdAtIndex(aRecordIndex: Int64): Int64;
function LogStoreSaveWireRow(const aValues: TWireValues; aSessionId, aSessionSeq: Int64;
                             out aRowId: Int64; out aSave: TWireSave): boolean;
function LogStoreUpdateWireRow(const aValues: TWireValues; out aRowId: Int64;
                               out aFound: boolean): boolean;
(* ALL OR NONE, ONE TRANSACTION: every row of aRows stored (as SaveWireRow does,
  its local pair from aKeys[i]) and committed, or none. aAdded counts the rows
  actually inserted (a guid already held is skipped). The catch-up's write. *)
function LogStoreSaveWireRows(const aRows: array of TWireValues;
                              const aKeys: TQsoSessionKeys;
                              out aAdded: integer): boolean;
function LogStoreCollectGuids(out aGuids: TGuidArray): boolean;
function LogStoreCollectRowKeysForServer(aInto: TServerRowKeys; const aComputerId: string;
                                         aServerHolds: TGuidTest): boolean;

function LogStoreMarkServerProgress(const aSent, aEditsDone: TQsoSessionKeys): boolean;
function LogStoreCountUnsentToServer(out aUnsent, aDirty: integer): boolean;

(* THE CORRECTION OF THE LICENCE YEAR LOGGED QSOs SENT -- issue 300, the
  second question Preferences asks after "Also this contest" (uLicenseYearChange
  .LicenseYearCorrectionOf decides whether there is one to offer). The rows
  are this station's QSOs (TLogRepository.CountQSOsSentYear): never a peer's
  or an imported one.

  Count: how many sent aYear (aKnown False: none); -1 when the log cannot be
  read, which a caller treats as "do not ask". Correct: sets them to aNew
  (aNewKnown False: none) in ONE transaction and commits; -1 when nothing was
  written (no store, read-only, or a failure, which is logged). *)
function LogStoreCountQSOsSentYear(aKnown: boolean; aYear: integer): integer;
function LogStoreCorrectSentYear(aOldKnown: boolean; aOld: integer;
                                 aNewKnown: boolean; aNew: integer): integer;

(* THE SAME CORRECTION FOR ANY STATION VALUE A QSO KEEPS AS TYPED -- log schema
  9 phase 2 (uStationFactChange decides whether one is offered). The rows are
  this station's captured QSOs (TLogRepository.CountQSOsSentStationValue).

  Count: how many sent aCorrection.OldText for aCorrection.Fact (as the
  column stores it, '' for none); -1 when the log cannot be read or the fact
  is not kept as typed, which a caller treats as "do not ask".

  Correct: EVERY correction of one Preferences Save in ONE transaction -- the
  license year (when aCorrectYear; the arguments are LogStoreCorrectSentYear's)
  and each of aFacts, whose rows are also marked 'edited'. Commits once.
  Answers the rows changed; -1 when nothing was written (no store,
  read-only, or a failure, which is logged and disables the store). *)
function LogStoreCountQSOsSentStationValue(const aCorrection: TStationFactCorrection): integer;
function LogStoreCorrectSentStation(aCorrectYear: boolean;
                                    aOldYearKnown: boolean; aOldYear: integer;
                                    aNewYearKnown: boolean; aNewYear: integer;
                                    const aFacts: TStationFactCorrections): integer;

type
   (* WHAT TOOLS > CORRECT STATION FACTS DID, OR WOULD DO (issue 223). The
     caller frees it. Ok False: Reason says why, in the operator's words, and
     NOTHING in the log changed. Plan is owned and lists the rows (changed,
     or to be changed) and what was skipped -- see
     uLogRepository.TStationValueCorrectionPlan. *)
   TStationCorrectionResult = class
   public
      Ok: boolean;
      Reason: string;
      (* The fact in the operator's words (StationFactCaption) and its column. *)
      FactCaption: string;
      Column: string;
      NewValue: string;
      (* The distinct values the changed rows held (Plan.OldValuesText). *)
      OldValues: string;
      RowsChanged: integer;
      (* The verified backup taken first; '' for a plan, or when none was made. *)
      BackupPath: string;
      Plan: TStationValueCorrectionPlan;
      constructor Create;
      destructor Destroy; override;
   end;

(* TOOLS > CORRECT STATION FACTS (issue 223, NY4I 2026-11-22): ONE of our
  station's facts set to ONE value on every logged QSO, or on those from
  record index aFromIndex on (0 = all; the index RowIdAtIndex and the log
  window count -- notes and deleted rows included).

  aCorrection names the fact (Fact) and the new value AS TYPED (NewText,
  UTF8Encoded as TStationFactCorrection's other users fill it); OldText and
  Count are not read -- every row that does not already hold the value is a
  candidate, whatever it holds. The fact must be in
  STATION_FACT_BULK_CORRECTABLE and the value must pass
  StationFactBulkProblem.

  PLAN reads only: which rows would change, and what is skipped (Ok True
  when the log could be read; RowsChanged is the count planned). The
  confirmation question shows it.

  CORRECT, in this order, and refused (Ok False, nothing changed) at any
  step that fails:
    1. the value is acceptable, the store is open and NOT read-only;
    2. BeginMainWrite -- anything pending commits first;
    3. a dated, verified backup "<log> before correction <UTC>Z.db" in
       aBackupDir (LogStoreBackupBefore, synchronous; never the periodic
       slot); a failed backup changes nothing;
    4. the plan read and every planned row written in ONE transaction, with
       the durable external loggers' capture of each of OUR rows (an edit:
       Club Log / WRL replace it) inside it, then COMMIT;
    5. only now Ok True, ONE audit line in tr4w.log (fact, old value(s), new
       value, rows), and the delivery worker woken.
  A failed write or commit goes through Disable (rolled back; the log made
  read-only or stood down as for any failed write).

  NOT DONE HERE, because the store cannot reach them: the rescore, and the
  per-row edit event (UDP, the non-durable loggers, HamScore) and
  NET_EDITEDQSO_ID. uEditQSO.AnnounceStationCorrection does those, after
  this commit.

  BOTH ARE ONE-VALUE CALLS OF LogStorePlanLoggedValues /
  LogStoreCorrectLoggedValues (below, 2026-12-03): one engine, no copy. *)
function LogStorePlanStationCorrection(const aCorrection: TStationFactCorrection;
                                       aFromIndex: Int64): TStationCorrectionResult;
function LogStoreCorrectStationFacts(const aCorrection: TStationFactCorrection;
                                     aFromIndex: Int64;
                                     const aBackupDir: string): TStationCorrectionResult;

type
   (* WHAT ONE CALL OF SEVERAL VALUES DID, OR WOULD DO. The caller frees it.
     Ok False: Reason says why and NOTHING changed. Items holds one
     TStationCorrectionResult per request, in order (owned; its Plan lists
     that value's rows and skips). RowIds / RecordIndexes / Peer are the
     changed rows MERGED, each row ONCE, in log order -- what to announce
     (uEditQSO.AnnounceStationCorrection): one replacement per row, not one
     per value. A row is a peer's only if every value that changed it says
     so. NeedsRescore: a station fact changed a row (Operator alone does not
     score). RowsChanged counts merged rows. *)
   TLoggedValuesCorrectionResult = class
   public
      Ok: boolean;
      Reason: string;
      BackupPath: string;
      RowsChanged: integer;
      NeedsRescore: boolean;
      Items: array of TStationCorrectionResult;
      RowIds: TInt64Array;
      RecordIndexes: TInt64Array;
      Peer: array of boolean;
      destructor Destroy; override;
      (* Hands Items[aIndex] to the caller, who frees it. *)
      function TakeItem(aIndex: integer): TStationCorrectionResult;
   end;

(* SEVERAL VALUES, ONE BACKUP, ONE TRANSACTION (plan 2.4). The same steps as
  LogStoreCorrectStationFacts (which is now this with one value), for a list:
    1. every value judged before anything is opened (a fact must be bulk-
       correctable and pass StationFactBulkProblem; Operator needs a value
       of at most OPERATOR_CALL_MAX_BYTES with no space, and its filter; one
       fact or Operator at most once per call); the store open and writable;
    2. BeginMainWrite;
    3. ONE dated verified backup "<log> before correction <UTC>Z.db";
    4. for each value in turn, its plan read and its rows written (a later
       value sees the earlier ones' writes); then ONE durable-logger capture
       per merged row of OURS; COMMIT;
    5. only now Ok, ONE audit line PER VALUE (fact, filter, old values, new
       value, rows, skips, backup), the delivery worker woken.
  Plan reads only (steps 1 and 4's reads, no backup).
  NOT DONE HERE, as before: the rescore (NeedsRescore says whether) and the
  per-row edit event -- uEditQSO.AnnounceStationCorrection, after this. *)
function LogStorePlanLoggedValues(const aItems: TLoggedValueCorrections): TLoggedValuesCorrectionResult;
function LogStoreCorrectLoggedValues(const aItems: TLoggedValueCorrections;
                                     const aBackupDir: string): TLoggedValuesCorrectionResult;

(* THE OPEN CONTEST TAKES THE VALUES OF aCall (issue 604): it states them
  (uCallStation.StateStationOfCall), the log records them, and the QSOs already
  in it under that callsign are corrected with them
  (TLogRepository.RowsOfAnotherStation), in one transaction. The backup of
  LogStoreCorrectLoggedValues is taken first when a QSO is to change; without
  it nothing is done. True: aRowsChanged says how many. False: aReason says
  why, and the log is as it was. The rescore is the caller's. *)
function LogStoreCorrectStationOfCall(aCall: TCallStation; const aBackupDir: string;
                                      out aRowsChanged: integer;
                                      out aReason: string): boolean;

(* WHAT THE LOGGED CONTACTS HOLD for one value of the window (plan 2.4's
  "Logged contacts" column): a station fact's column (every fact, the park
  and the license year included), or for the Operator row the operator call
  of the QSOs logged at THIS station. nil when the log cannot be read (logged;
  the store stays enabled), and for a fact the QSOs do not keep. The caller frees it. *)
function LogStoreTallyLoggedValues(const aValue: TLoggedValueKey): TLoggedValueTally;

(* EMPTY THE LOG. False if there was no usable store to empty, so a caller can
  tell "cleared" from "could not".

  The contest row survives -- see TLogRepository.DeleteAllQSOs. *)
function LogStoreClearAllQSOs: boolean;

(* Closes it, if it was ever opened.  Safe to call when it was not. *)
procedure LogStoreClose;

(* THE DATABASE FILE THIS SESSION LOGS TO -- the same name the store opens.
  Public since File > Open Log (issue 218) asks whether the operator chose the
  log that is already open; a session started from a .cfg has a different
  name in TR4W_CFG_FILENAME, so that is not the question to ask. *)
function LogStoreFileName: string;

(* False after a failure has switched it off, or before anything opened it. *)
(* THE ONE CONNECTION TO THE LOG DATABASE.

  THERE USED TO BE TWO. uLogSource opened a second TLogDatabase on the same
  file to read through, and the consequence was not a tidiness problem: a
  reader connection sits in a read transaction, which in WAL mode pins its view
  of the database, so QSOs COMMITTED by this connection were invisible to it.
  The main window grid was permanently one QSO behind while View/Edit Log --
  which opened a fresh connection each time -- showed the contact (NY4I,
  2026-09-04). That was patched by ending the read transaction; NY4I chose the
  root fix instead, which is this.

  ONE CONNECTION CANNOT BE STALE AGAINST ITSELF, and every future reader of the
  log gets that for free rather than having to know to ask.

  Nil when nothing has opened the store, or when a failure has disabled it --
  so a caller checks, exactly as it checks LogStoreIsUsable. *)
function LogStoreRepository: TLogRepository;

function LogStoreIsUsable: boolean;

(* Why the store stood down, as 'EClass: message'; '' while it has not. Startup
  asks this after opening the log, to stop on the cause instead of on what is
  missing because the log was never read (issue 313). *)
function LogStoreFailureReason: string;

procedure LogStoreStartExternalDelivery;

(* RESEND QSOs TO ONE EXTERNAL LOGGER (issue 356). Main thread. Queues, to the
  destination aDeliveryId names, the QSOs of the open log that
  uExternalLoggerActions.ResendVerdict says to send, in ONE transaction that
  is committed here, then wakes the worker. aTally receives the decision for
  every QSO. False, with a fixed code in aRefusal, when nothing was queued:
  no log or a read-only one (RESEND_NO_LOG), or the destination refused
  (TExternalLoggerService.ResendQsos). *)
function LogStoreResendToExternalLogger(const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;

(* TWO SEAMS FOR THE TEST PROGRAM, AND ONLY FOR IT (2026-10-23). The program
  never assigns or calls either.

  A store failure disables the store and puts a modal in front of the
  operator (Disable). Neither can happen in a test run: the modal would hang
  it, and GDisabled was "never cleared", so a test that disabled the store
  broke every store test after it -- which is why the store's fault-injection
  tests had not been written. LogStoreFailureNotice, when assigned, takes the
  operator's notice instead of the modal, so a test can SEE the notice was
  given; LogStoreForgetFailureForTests closes the store and clears the
  failure, so the next suite starts from a closed, usable store. *)
type
   TLogStoreFailureNotice = procedure(const aText: RawByteString);

var
   LogStoreFailureNotice: TLogStoreFailureNotice = nil;

   (* THE OTHER STATIONS ARE TOLD (issue 340): one line when this station's log
     stops being saved, one when it is saved again. uNet puts its intercom
     here; nil, or no network, tells nobody. Main thread only. *)
   LogStoreTellPeers: procedure(const aText: string) = nil;

procedure LogStoreForgetFailureForTests;

(* A FULL DISK, FOR A TEST (2026-11-18): the store's own connection may not
  grow the log by a single page from now on (PRAGMA max_page_count, which is
  per connection, so no other connection can do it), and the next write that
  needs a page fails with SQLITE_FULL exactly as a full disk does. Nothing on
  any real disk is filled. The program never calls it. *)
procedure LogStoreFillTheDiskForTests;

(* A LOG THAT IS LOCKED WHEN IT IS OPENED (2026-10-31).

  NY4I: if at startup the log is locked, that is fatal for that open -- warn,
  suggest how to fix it, and offer a choice. EnsureOpen probes the log's
  write lock before opening it (ProbeLogWriteLock, waiting
  LOG_BUSY_TIMEOUT_MS) and, when another connection holds it, asks:

    llcRetry     probe again;
    llcReadOnly  open the log READ-ONLY for this session: it can be viewed
                 and exported, and NO QSO CAN BE LOGGED -- every write entry
                 here refuses (LogStoreIsReadOnly) and says so;
    llcQuit      end the program (Halt(1), as the other startup refusals).

  The default asks with a native dialog (AskAboutALockedLog). A test assigns
  LogStoreLockedQuestion to answer instead. A headless run (tSilentExport) is
  never asked: the open fails, logged, as any other failed open.

  NEVER OFFERED, NEVER DONE: deleting the -wal or -shm. They can hold
  committed QSOs that are not yet in the .db. *)
type
   TLogLockedChoice = (llcRetry, llcReadOnly, llcQuit);
   TLogLockedQuestion = function(const aFileName, aDetail: string): TLogLockedChoice;

var
   LogStoreLockedQuestion: TLogLockedQuestion = nil;

   (* The busy wait the store's own connection is opened with, in ms; 0 (the
     program's value, never changed) means TLogDatabase's default,
     LOG_BUSY_TIMEOUT_MS. A test sets a few ms, so a held lock costs it
     milliseconds per attempt rather than seconds. Read at open. *)
   LogStoreBusyTimeoutMs: integer = 0;

type
   (* The folder a backup is written to; see LogStoreUpgradeBackupFolder. *)
   TLogStoreBackupFolder = function: string;

var
   (* WHERE AN OLDER LOG'S BACKUP GOES BEFORE IT IS UPGRADED (NY4I,
     2026-11-19: "opening an older log must take a BACKUP FIRST").

     uProgramMain assigns uAppPaths.BackupDir, the folder every other backup
     uses. It is asked ONLY when a log below this build's schema is opened, so
     a current log never creates the folder. A test assigns a function that
     answers a scratch folder of its own, and NEVER BackupDir, which would
     write under the real settings directory.

     NIL FAILS CLOSED: an older log is then refused, not upgraded without a
     backup (the reason names this variable). *)
   LogStoreUpgradeBackupFolder: TLogStoreBackupFolder = nil;

(* True when this session's log is read-only: opened so (the operator's answer
  to a locked log), or made so by a write the disk would not take -- a full
  disk or a write error (Disable, 2026-11-18). Either way it can be read and
  nothing is written to it; LogStoreAppendQSO returns False. *)
function LogStoreIsReadOnly: boolean;

(* True when the log is read-only because the drive or folder it is on cannot
  be found -- a USB key pulled, a share dropped (issue 311). The entry area
  then says "Log unavailable", not "Log read-only": nothing about the log
  refuses writes; it cannot be reached. *)
function LogStoreIsUnavailable: boolean;

(* True when the log is open and its journal is WAL (issue 350). Only then may
  the periodic backup run on the backup worker's thread: under WAL a reader on
  another connection never blocks this connection's commit. In
  rollback-journal mode (a network share that refused WAL) a reader's SHARED
  lock WOULD block the commit of the QSO being logged (busy, retried and
  finally refused), so logstuff.BackupLogNow takes the synchronous path there,
  as it always did. *)
function LogStoreJournalIsWal: boolean;

(* THE STATUS-LINE TEXT FOR A SAVE THAT WAS REFUSED -- one source for the new
  QSO's "not logged" line (tAddQSOToLog) and Edit QSO's refusal. When the log
  is read-only it says so and why ("Log is read-only (disk full): not
  saved."); otherwise it is the general "NOT LOGGED" line. *)
function LogStoreNotSavedText: string;

(* THE SAME FOR A CHANGE TO A QSO ALREADY LOGGED -- an Edit QSO save, an
  Alt-Y delete or restore (issue 349). The read-only lines are the same;
  otherwise it is SLogChangeNotSaved, because "NOT LOGGED ... do not clear the
  entry" is about a new QSO in the entry window. *)
function LogStoreChangeNotSavedText: string;

const
   (* HOW MUCH A FULL DISK IS ASKED TO FREE, in MB (2026-11-18). NY4I freed
     16 KB and the next QSO still failed: the probe's commit grew the -wal,
     and that space is not given back. The -wal grows up to SQLite's
     automatic checkpoint (1000 pages, about 4 MB at the 4096-byte page)
     before it is folded into the .db, and the checkpoint grows the .db by
     the pages it moves -- up to about 8 MB between them. 10 MB covers that
     with room for the QSOs themselves. *)
   LOG_DISK_FULL_FREE_MB = 10;

(* CAN THE LOG TAKE A WRITE NOW? -- 2026-11-18, NY4I: "I would go clear up
  disk space, then hit enter". No restart.

  True when the log is not read-only. When it is read-only because a WRITE
  FAILED (a full disk, a write error), this first tries one probe write and
  commits it; if that commits, the log is writable again, True is answered,
  and the caller goes on to save -- the same Enter logs the QSO. A log opened
  read-only because it was LOCKED never recovers here (its connection cannot
  write), and a stood-down store is not this function's business: both
  answer as LogStoreIsReadOnly does.

  THE PROBE: one row of a page's size into session_state and out again, in
  one transaction, committed. The log's content is unchanged. It needs a new
  page (or a free one) and the commit's write -- what a QSO needs, not more.
  A probe that fails is rolled back through Disable, which keeps the log
  read-only and shows NO second modal.

  Called where a save is decided: LogContact (own QSO, before anything is
  posted), Edit QSO's save, Alt-Y. Once per attempt; nothing polls. *)
function LogStoreTryRecoverWrites: boolean;

(* "The log is writable again." on the status line, ONCE after a recovery;
  nothing otherwise. Called where the status line is not about to be cleared
  (TryLogContact calls it after its own clearing). *)
procedure LogStoreShowRecoveryNotice;

(* The recovery notice's text, once ('' after, and when there was none). The
  pure half of LogStoreShowRecoveryNotice, for the tests. *)
function LogStoreTakeRecoveryNotice: string;

(* THE STORE'S FAILURE NOTICES, HELD UNTIL THE CALLER HAS PUT ITS SESSION
  BACK (issue 348, plan commit 5, section 3 "re-entrancy").

  Every failure notice the store gives the operator -- the modal of a full
  disk, a held lock, a log stood down, a read-only refusal -- goes through
  ONE routine, and shown at once it is a modal INSIDE the store call. A modal
  pumps messages. A county-line, multi-park or rover entry has scored its
  earlier legs onto the sheets before its one write, so a refused write would
  let a queued peer QSO, a network settle or a WSJT-X job run against sheets
  holding legs the log does not have, until the rebuild.

  So the entry HOLDS the notices for the length of its submission and SHOWS
  them after the rebuild: LogStoreHoldFailureNotices before, and
  LogStoreShowHeldFailureNotices after, always paired (a finally). Nested
  holds are counted; the held notices are shown, in the order given, when the
  outermost hold ends. Nothing is lost and nothing is said twice: a held
  notice is the same text, given once, a moment later. The log line each
  failure writes is not held. Main thread only, as every store write is. *)
procedure LogStoreHoldFailureNotices;
procedure LogStoreShowHeldFailureNotices;

(* THE LAST PERIODIC BACKUP'S OUTCOME, AND HOW LONG AGO A FAILURE WAS
  (issue 351 (b)). logstuff.BackupLogNow tells the store every result; a
  failure is then said on the status line after every QSO
  (LogStoreShowRecoveryNotice, when it has no recovery to announce) until a
  backup succeeds -- a one-off line was wiped by the next QSO and never seen
  again. In memory, per session: the success side is persistent already
  (LogStoreSecondsSincePeriodicBackup). *)
procedure LogStoreNotePeriodicBackup(aSucceeded: boolean);

(* Seconds since the last FAILED periodic backup of this session; -1 when
  none since the last success. uLogBackup.PeriodicBackupDue's throttle. *)
function LogStoreSecondsSincePeriodicBackupFailure: Int64;

(* The status-line reminder while the last periodic backup failed; '' when it
  did not (or none was tried). Pure half of the show, for the tests. *)
function LogStorePeriodicBackupFailureText: string;

(* FOR A TEST: the space comes back -- the store's connection may grow the log
  again (see LogStoreFillTheDiskForTests). The program never calls it. *)
procedure LogStoreFreeTheDiskForTests;

(* FOR A TEST: THE DRIVE WENT AWAY AND CAME BACK (issue 311). The store's
  connection can never write again, while a new one to the same file can:
  PRAGMA query_only is the connection's own and no other connection inherits
  it. And the log is made read-only as Disable makes it for the write that
  failed when the drive went -- SQLITE_IOERR_WRITE, code 778, measured on a
  pulled USB key -- by the same routine.

  Not by a write through the query_only connection: sqldb raises that
  refusal with code 0 (it reads the connection's code after sqlite3_reset,
  and SQLite has cleared it by then), and a failure with no code is one the
  store cannot classify, so it stands down. The pulled key's failure carried
  its code. The program never calls it. *)
procedure LogStoreKillTheConnectionForTests;

(* BEFORE A WRITE ON THE MAIN CONNECTION FROM OUTSIDE THIS UNIT
  (DupeAndMultSheet.SaveRestartFile writes through LogStoreRepository).
  False when nothing may be written (no log, disabled, read-only). Otherwise
  ends a read transaction sqldb left open -- see BeginMainWrite -- and
  returns True. *)
function LogStoreReadyToWrite: boolean;

(* After a write from outside this unit failed: roll back what it began, so
  the next write starts clean. Never raises. *)
procedure LogStoreAbandonWrite;

(* How many times a main-thread write is tried when the log is busy, before
  it is refused. *)
const
   LOG_WRITE_ATTEMPTS = 3;

(* TOOLS > RUN VERIFICATION CHECKS: IS THE LOG LOCKED?

  Reports, and never changes anything (it never removes a sidecar):
    - every secondary connection (the WRL worker) whose transaction has been
      open longer than LOG_WATCH_THRESHOLD_MS, by name;
    - whether something else holds the write lock: a short BEGIN IMMEDIATE on
      a throwaway connection, released at once (ProbeLogWriteLock);
    - the -wal and -shm beside the log, which are EXPECTED while TR4W has it
      open and are information, not a failure;
    - the watchdog's interventions this session.
  False when a lock is held or a transaction is overdue. *)
function LogStoreCheckLockState(out aReport: string): boolean;

(* APPLIES THE CONTEST CONFIGURATION THE LOG CARRIES -- phase E2.

  NY4I: "when done, the .cfg file should not be necessary."

  This is what makes that true. A contest .cfg is read once, when the log is
  created, and captured; from then on the LOG says what the contest is and the
  file is not consulted. Returns how many commands it applied, so a caller can
  tell "this log has none" from "this log has been read".

  ONLY source = 'contest'. See TLogRepository.LoadContestConfig for why.

  AND LAST, THE MEMORIES THE OPERATOR EDITED (Q113) --
  RestoreEditedMessageMemories, after the contest has been set up. *)
function LogStoreApplyContestConfig: integer;

type
   (* HOW THE CONTEST A LOG NAMES IS SET UP -- given its stored id, True when
     it was accepted. The program's is CheckCommand('CONTEST', id), whose
     effect is FoundContest. *)
   TLogContestSetUp = function(const aContestId: ShortString): boolean;

(* LogStoreApplyContestConfig'S ORDERED REPLAY, with the contest's set-up
  handed in -- R3, 2026-10-23. The program calls it only through
  LogStoreApplyContestConfig, which hands in CheckCommand('CONTEST').

  WHY IT EXISTS: the order is the point -- the restore of the edited
  memories must run after every default writer in the replay -- and the
  replay's set-up is FoundContest, which rewrites the whole session. A test
  hands in a set-up that writes the contest's default memories and nothing
  else, and so proves the ORDER through the production routine: delete or
  move the restore and it fails. *)
function LogStoreApplyContestConfigWith(aSetUpContest: TLogContestSetUp): integer;

(* THE FUNCTION-KEY MEMORIES INTO THE LOG'S message TABLE -- every memory the
  program holds, both banks and both modes, with its button caption. A row is
  flagged edited when the operator stated that key (LogCW's Q9 latch:
  CQMemoryIsOperatorStated / EXMemoryIsOperatorStated), and only those rows
  come back at open. The table is rewritten whole, so a row no longer edited
  or emptied does not linger. Does not commit -- the caller's capture does.
  Public so the tests can drive it with their own repository. *)
procedure CaptureMessageMemories(aRepository: TLogRepository);

(* THE MAIN LOG'S COLUMN WIDTHS, INTO THE CONTEST DATABASE (NY4I, 2026-11-06:
  per contest, because the columns the main log shows depend on the contest).

  One 'COLUMN WIDTH <token>' row per width uColumnWidthStore.ContestColumnWidths
  holds -- read from these rows at the open, changed by a drag -- at 96 dpi,
  source 'contest' (LoadContestConfig reads only those). EVERY width the store
  holds, whether or not this contest shows the column, so a token this build
  does not know survives. A row is replaced, never deleted: a column nobody
  dragged has no row and keeps its default. Does not commit -- the close
  capture is one transaction. Public so a test can drive it with its own
  repository. *)
procedure CaptureContestColumnWidths(aRepository: TLogRepository);

(* THE MEMORIES THE OPERATOR EDITED, BACK INTO THE PROGRAM (Q113). Each row
  flagged edited is applied as the operator's edit is -- text, caption, and
  the Q9 latch -- so the contest's set-up leaves it alone from here on, and
  the next close records it as edited again. A row NOT flagged is the
  contest's default as it stood at close and is NOT applied: the contest
  builds its defaults afresh, from today's MY STATE and the rest.

  CALL IT AFTER THE CONTEST IS SET UP. The set-up forgets statements made
  under any other contest, and one made before the first set-up is under
  none. Returns how many memories it restored. A row naming a kind, a mode or
  a key this build does not know is reported and skipped. The Digital bank
  (issue #460) is restored last, whole, by RestoreDigitalMessageBank; the
  count includes its edited rows. *)
function RestoreEditedMessageMemories(aRepository: TLogRepository): integer;

(* THE DIGITAL MESSAGE BANK FROM THE LOG -- issue #460. Empties the Digital
  row, then puts back every DIGITAL row (edited or not; edited ones latched).
  A log with no DIGITAL row is SEEDED from the CW row instead, unlatched:
  once, because the close capture then writes the rows and the log has a
  Digital bank from then on. Called by RestoreEditedMessageMemories, after
  the CW row is restored; public for the tests. Returns the edited rows
  restored. *)
function RestoreDigitalMessageBank(aRepository: TLogRepository): integer;

(* THE MEMORY A message ROW NAMES -- the inverse of the capture's
  MessageModeName and MemoryKeyId: kind 'CQ' | 'EX', mode 'CW' | 'DIGITAL' |
  'PHONE', key_id MemoryKeyId's spelling. False for a row naming anything
  this build does not know. One answer for both restores and for the import
  from a prior log (issue #461). *)
function TryMessageRowSlot(const aKind, aMode, aKeyId: AnsiString;
                           out aCQBank: boolean; out aSlotMode: ModeType;
                           out aKey: AnsiChar): boolean;

(* RECORD ONE CONTEST-SCOPED STATEMENT IN THE LOG NOW, AND COMMIT IT -- Q61.

  The contest database is the one home of a contest-scoped setting, and a
  change is written when it is MADE: the Cabrillo summary window calls this
  after it applies CATEGORY-ASSISTED, -BAND, -MODE, -OPERATOR or -POWER.
  Before, such a change reached the log only through the capture at a clean
  close, so a crash lost it. uLogContestStatements.CaptureContestStatement
  is the rule (written while stated, deleted otherwise).

  AND A FUNCTION-KEY MEMORY (R2, 2026-10-23). When aCommand names one --
  'CQ CW MEMORY F3', with or without CAPTION; LogCW's
  ParseMessageMemoryCommand decides -- that key's row in the message table
  is written as the program holds it now: text, caption and edited flag,
  one row, one commit (CaptureMessageMemory). The Alt-P dialog calls this
  once per accepted edit, after it has applied both fields; LogCW's
  line-input edits call it too. The close-time capture still rewrites the
  table whole, as reconciliation. NEVER call it from a default writer or
  from the open-time replay: those are not statements, and startup must not
  become a write per memory.

  AND A STATION FACT THE CONTEST MAY STATE (issue 300) -- MY LICENSE YEAR
  when Preferences asks and the operator chooses this contest's year. Its row
  is the close capture's rule, for every name of the fact
  (uLogContestStatements.CaptureStationFactRowsFor -- MY STATE and MY QTH
  are one fact with two rows): 'contest' while stated, else the station's
  value as 'station'.

  True when the row is committed. A batch /EXPORT writes nothing, like the
  close capture. With the store disabled nothing is written, a warning says
  so, and the statement holds for the session only. A write failure
  disables the store, as every write here does. Never raises. *)
function LogStoreRecordContestStatement(const aCommand: string): boolean;

(* THE CONTEST'S OWN CABRILLO HEADER VALUES, written into its log (issue 327).
  aRows is tag=value lines; a blank value blanks the tag for this contest.  They
  are in force for this session at once (uCabrilloHeader), whether or not the
  log can be written.  False when nothing was written. *)
function LogStoreRecordCabrilloHeader(aRows: TStrings): boolean;

(* MAKES THE LOG EXIST, and returns whether it can be relied on.  Its file
  name is uLogDatabase.LogDatabaseFileName.

  Opens the database when it exists; otherwise migrates the contest's .TRW
  once, when there is one with records; otherwise creates a new log. It
  checks integrity and writability after. A READ may be the first thing to come
  here -- a headless export, or the log window before anybody is worked --
  and gets the same log a write would. (The drift check this used to expose
  went at B5, with the second store.)

  Never raises: on failure the store disables itself and this returns False,
  which is the caller's cue to say so rather than to silently read nothing. *)
function LogStoreEnsureOpen: boolean;

(* A VERIFIED BACKUP OF THE CONTEST LOG, at aDestination.

  WHAT THIS REPLACES, AND WHY IT HAD TO. SaveLogFileToFloppy copied
  TR4W_LOG_FILENAME -- the .TRW -- with CopyFile. QSO appends stopped writing
  that file when the log became SQLite, so on a new contest the backup failed
  because there was no such file, and on an upgraded contest it SUCCEEDED while
  copying a stale log that did not contain a single contact from this session
  (Codex review, 2026-09-11). A backup that reports success and saves the wrong
  bytes is worse than one that fails, because nobody looks again.

  THREE THINGS HAVE TO BE TRUE OF A BACKUP AND ALL THREE ARE CHECKED HERE:

    IT IS CONSISTENT. TLogDatabase.SnapshotTo takes a point-in-time copy
    through SQLite, so committed contacts sitting in the -wal file are in it.
    A file copy of the .db alone is missing exactly those.

    IT OPENS AND IT IS SOUND. The staged file is opened by a SECOND, separate
    TLogDatabase and put through integrity_check and foreign_key_check before
    anything is published. An unverified backup is a belief, not a backup.

    THE PREVIOUS ONE SURVIVES UNTIL THE NEW ONE IS PROVEN. The snapshot is
    staged as <destination>.new and only renamed over the destination after it
    verifies; the file it displaces is kept as <destination>.bak. A failure at
    any point therefore leaves the last good backup exactly where it was.

  aReport is a sentence for the operator -- what happened and to which file --
  and it is set whether this succeeds or fails, because the failure is the
  case that has to be visible. Never raises. *)
function LogStoreBackup(const aDestination: string; out aReport: string): boolean;

(* THE NAME OF THE BACKUP CLEAR LOG TAKES: in aBackupDir (the program passes
  uAppPaths.BackupDir), NOT beside the log (issue #98 step 1, 2026-10-24 --
  a backup beside the log was listed by the Open dialog as a contest),
  "<log name without .db> before clear <UTC yyyy-mm-dd hhnnss>Z.db", e.g.
  "CQ-WW-SSB 2026-10-19 NY4I before clear 2026-10-23 230144Z.db".

  The log's FILE NAME only; its directory is not part of the answer. Only a
  final ".db" is removed (any case); a name with other dots keeps them, and a
  name not ending in .db keeps all of it.

  NAMES NEVER STACK. A log that is itself a pre-clear backup -- named
  "X before clear <stamp>Z.db" -- is backed up as "X before clear <new
  stamp>Z.db", not "X before clear <stamp>Z before clear <new stamp>Z.db".
  Every trailing " before clear <stamp>Z" of exactly that shape, and every
  trailing " periodic", is removed first; anything that merely contains the
  words keeps them. The base is uLogBackup.LogBackupBaseName, which the
  periodic name below shares.

  aBackupDir may or may not end in a separator. aUTC is the moment, already
  in UTC -- the caller converts, so this stays pure and a test can pin it. *)
function LogStoreClearBackupFileName(const aLogFile, aBackupDir: string;
   aUTC: TDateTime): string;

(* THE DATED NAME, FOR ANY PURPOSE: "<base><aInfix><stamp>Z.db" in aBackupDir.
  Clear Log's name above is this with ' before clear ' and is byte-identical to
  what it was; the catch-up from the multi-op server's log (Phase 1, C6) uses
  ' before catch-up '. A DATED BACKUP IS NEVER ROTATED: each is its own file, so
  neither takes the place of the periodic backup or of the other. *)
function LogStoreDatedBackupFileName(const aLogFile, aBackupDir, aInfix: string;
   aUTC: TDateTime): string;

(* THE NAME OF THE PERIODIC BACKUP (issue #98 step 2): in aBackupDir,
  "<log name without .db> periodic.db", e.g. "CQ-WW-SSB 2026-10-19 NY4I
  periodic.db". The same base as LogStoreClearBackupFileName, so names never
  stack. ONE PER LOG -- each generation replaces the last, and the one before
  it is kept as ".bak" by TLogBackup. It replaced 'logback.db', one name that
  every contest overwrote, beside the logs. *)
function LogStorePeriodicBackupFileName(const aLogFile, aBackupDir: string): string;

(* The periodic backup's name for THE LIVE LOG, in aBackupDir. Whether the
  file exists is the caller's question. *)
function LogStorePeriodicBackupPath(const aBackupDir: string): string;

(* HOW LONG AGO THE LAST PERIODIC BACKUP OF THE LIVE LOG SUCCEEDED, in
  seconds; -1 when there is none in aBackupDir (issue 351 (b)).

  THE PUBLISHED FILE'S OWN TIME IS THE RECORD, on purpose. TLogBackup
  publishes LogStorePeriodicBackupPath only after the snapshot was verified,
  so the file exists only for a success and its modification time is when
  that snapshot was written -- it survives a restart, needs no new row, no
  new write path and no write to a log whose disk may be the full one this
  guards against. A time in the future (a clock set back) reads as 0, never
  as "none", so it cannot make every QSO back up. *)
function LogStoreSecondsSincePeriodicBackup(const aBackupDir: string): Int64;

(* THE PERIODIC BACKUP, every BACKUP LOG FREQUENCY QSOs logged since the last
  one (uLogBackup.PeriodicBackupDue) and from the Backup Log menu:
  LogStoreBackup to LogStorePeriodicBackupFileName of the live log,
  in aBackupDir (the program passes uAppPaths.BackupDir; a test its own).
  aPath is the file it was written to, set either way.

  A folder that is not there fails the backup, as for Clear Log, and there is
  no fallback to beside the log.

  SYNCHRONOUS ON THE CALLER'S THREAD, which in the program is the main
  thread. That is deliberate for this step and it is LOCAL disk only: the
  copy to BACKUP DESTINATION is uBackupCopyService's, on its own thread.
  Taking the snapshot off the main thread is a later step of issue #98.
  Never raises. *)
function LogStoreBackupPeriodic(const aBackupDir: string;
   out aPath, aReport: string; out aFailure: TBackupCopyFailure): boolean;

(* A VERIFIED BACKUP OF THE CONTEST LOG, TAKEN BEFORE CLEAR LOG DELETES
  ANYTHING. LogStoreBackup to LogStoreClearBackupFileName of the live log, in
  aBackupDir, at this moment in UTC. aPath is the file it was written to (set
  either way), aReport LogStoreBackup's sentence for the operator.

  A BACKUP FOLDER THAT IS NOT THERE IS A FAILED BACKUP. uAppPaths.BackupDir
  tries to create it; if it still is not a directory (a file in the way, no
  permission) this answers False and says so, and there is NO fallback to
  beside the log -- that is the place the backup was moved away from.

  SYNCHRONOUS, on the caller's thread, and it pumps no messages: Clear Log
  runs it and then deletes, with nothing able to interleave (issue #98). The
  .TRW is not read, copied or named: the source is the SQLite log only.
  Never raises. *)
function LogStoreBackupBeforeClear(const aBackupDir: string;
   out aPath, aReport: string): boolean;

(* A DATED, VERIFIED BACKUP BEFORE <PURPOSE>: the one routine behind Clear Log's
  and the catch-up's. aInfix is the purpose in the name (' before clear ',
  ' before catch-up ': uLogBackup's constants, which the never-stack rule
  knows). Same folder rule, same verification, same "no fallback beside the
  log". Never rotates the periodic backup. Never raises. *)
function LogStoreBackupBefore(const aInfix, aBackupDir: string;
   out aPath, aReport: string): boolean;

(* WHERE THE LOG'S CONTEST KEPT THE RECEIVED MEMBER NUMBER BEFORE ISSUE #486
  -- the choice the one-time move (uLogMemberNumberMove) runs on: CWT (CWOPS)
  and Marconi Day (MCD-QSO-PARTY) in rcvd_qth, FOC Marathon in rcvd_power;
  omhNone for every other contest. Asked of the LOG's contest
  (TLogRepository.LogContest), compared by handle. Public for the tests. *)
function LogStoreOldMemberNumberHome(aContest: TContestHandle): TOldMemberNumberHome;

(* THE BACKUP A CATCH-UP FROM THE SERVER'S LOG TAKES FIRST (Phase 1, C6):
  "<log> before catch-up <UTC stamp>Z.db" in aBackupDir. It is NOT the periodic
  slot, so the operator's last periodic backup is not rotated into .bak, and it
  is taken whatever BACKUP LOG FREQUENCY says. *)
function LogStoreBackupBeforeCatchUp(const aBackupDir: string;
   out aPath, aReport: string): boolean;

(* RESTORE aLogFile FROM THE BACKUP aCandidate, SETTING THE OLD LOG ASIDE
  (issue 242, stage 1) -- uLogRestore.RestoreLogFromBackup behind the one
  precondition it cannot check itself.

  THE PRECONDITION: nothing in this process has aLogFile open. ENFORCED here
  for the store and the periodic backup worker: refused (Ok False, the log
  untouched) while the store's database is aLogFile, or a periodic backup is
  running. A caller restoring the log it is logging to calls LogStoreClose
  first. NOT checked: the WRL worker's own connection -- stage 2 restores from
  the New Contest dialog before any log is opened, and relaunches. Every step
  is logged. The caller owns the result. Never raises.

  ANOTHER CONTEST OR CALLSIGN IS REFUSED TOO (uRestoreChoice), unless the file
  is in aBackupDir or aDestinationDir under a name of this log's backups:
  one from before Correct Station Facts may rightly hold another call. aReference is a listed backup that speaks for a log that
  cannot. Both folders' periodic backups are renamed after a restore. *)
function LogStoreRestoreLog(const aLogFile, aCandidate: string;
                            const aBackupDir: string = '';
                            const aDestinationDir: string = '';
                            const aReference: string = ''): TLogRestoreResult;

(* IS THE CONTEST LOG SOUND? ASKED ON PURPOSE, RATHER THAN ON THE WAY PAST.

  The same integrity_check and foreign_key_check the open path runs, exposed
  so an operator can ask. NY4I, 2026-09-11: "it would be handy to have
  something on the tools menu to essentially say run verification checks ...
  one of the things that we do right now is just do an integrity verification
  on the database."

  READ-ONLY, AND IT NEVER DISABLES THE STORE. That is the whole difference
  from the check in EnsureOpen, which is fail-closed because it stands
  between a damaged file and the next QSO. This one stands between the
  operator and an answer, so a failure is REPORTED and the log keeps working
  -- refusing to log because somebody asked a question would be absurd, and
  the open-path check has already had its say about writing.

  aReport is a sentence for the operator either way, because "it is sound"
  is the answer that was asked for. Never raises. *)
function LogStoreCheckIntegrity(out aReport: string): boolean;

implementation

uses
   (* FIRST, AFTER THE RTL, ON PURPOSE: this tree resolves a name to the LAST
      unit that declares it, so these three go where every unit below still
      wins any name they share. Qualified at their call sites anyway.

      CurrentStation -- the station context scoring is handed, so the my_*
      values a QSO records are the ones scoring saw at that moment (country,
      continent, MY CQ ZONE); TStationContext is uContestBase's.
      SessionMyITUZone -- MY ITU ZONE as scoring and the export have it
      (issue 222); uCTYDAT left with the copy of that rule that stood here. *)
   SysUtils,
   (* ESQLDatabaseError -- LogStoreKillTheConnectionForTests. Early, so every
     unit below wins a name it shares. *)
   sqldb,
   (* THE LOCKED-LOG DIALOG (2026-10-31): QuestionDlg and mtWarning, the
     modal results, its captions, the watchdog's registry, and the schema
     version a read-only open needs. Early in the list on purpose -- every
     unit below still wins a name they share. *)
   Forms, Controls, Dialogs, uAppStrings, uLogConnectionWatch, uLogSchema,
   DateUtils, (* LocalTimeToUniversal -- the UTC stamp in a pre-clear backup's name *)
   Contnrs,   (* TObjectList -- the edited memories RestoreEditedMessageMemories reads *)
   uContestBase, uContestFactory,
   (* uLogRepository is in the INTERFACE uses now -- LogStoreRepository's
      return type. *)
   MainUnit, uExternalLoggerService, uAppLogger, uLogDatabase, uLogImport,
   uRoverState,        (* RoverState -- the places a rover's call is signed with *)
   uContestRegistry,   (* ContestId -- a contest's stored name *)
   uContestNames,      (* ContestFromName -- the schema 6 migration's contest *)
   uLogBinaryFile,
   (* TLogBackup -- the ORDER of a backup's file operations, which is a leaf so
      the unit tests can hold it. LogStoreBackup supplies the live database. *)
   uMissingSubmode,    (* SubmodeIsUnknown *)
   uLogBackup,
   (* PeriodicBackupInFlight -- LogStoreRestoreLog refuses while a periodic
     backup reads the log. *)
   uPeriodicBackupService,
   uBackupCopyService, (* BackupCopyFailedText *)
   (* The canonical sent-exchange builder -- the same one the UDP broadcast
      uses, so the database and the broadcast cannot disagree. *)
   uExchangeBuilder,
   (* The Cabrillo header's tag table -- CabrilloTagText answers from the live
      window when it is open and from the store otherwise. *)
   uCbrSum,
   uCabrilloHeader,   (* the contest's and the station's header values *)
   (* The value and provenance accessors -- phase E1. CFGCA is gone; uCFG
      still owns CheckCommand and the renderer. *)
   uCFG,
   uRestoreChoice,   (* a backup of another contest or call is refused *)
   (* GetCQMemoryString / GetEXMemoryString -- the program's own accessors --
     and MemoryKeyId / ParseMessageMemoryCommand, which name a memory. *)
   LogCW,
   (* Tree. Its KeyId was the reason, and went to LogCW.MemoryKeyId
     (2026-10-23). LEFT IN PLACE: this tree resolves a name to the LAST unit
     declaring it, so taking a unit out of a uses clause is its own measured
     change, not a tidy-up on the way past. *)
   Tree,
   (* MyPark, which is not a Cabrillo tag: it is a per-log fact TR4W keeps as
      its own global. *)
   LOGWIND,
   (* Contest -- the live contest the program is running. Stamped onto a log at
      the moment that log is created; see StampContestOnNewLog. *)
   postunit,
   (* Settings.CommandIsContestScoped -- which commands belong to the contest
      rather than to the station. See the capture classifier below. *)
   uSettingsModel,
   (* Which contest-scoped rows the log writes, and which stored ones are
     operator statements -- section 7.8. A leaf, so the rules are tested. *)
   uLogContestStatements,
   (* RecalculateMyCountryContinentAndZoneNew -- run once the log has supplied
      the callsign; see the end of LogStoreApplyContestConfig. *)
   FContest,
   (* ContestColumnWidths -- the main log's widths, this contest's
     (CaptureContestColumnWidths, and the open's replay). *)
   uColumnWidthStore,
   (* MCD_QSO_PARTY_CONTEST_ID -- LogStoreOldMemberNumberHome (#486). *)
   uContestMarconiClubQP,
   utils_text;   (* CharBufferText and LclText *)

var
   GDatabase: TLogDatabase = nil;
   GRepository: TLogRepository = nil;

   (* Tried and failed. Set once, never cleared, so a broken shadow costs one
     log line rather than one per QSO for the rest of a contest. *)
   GDisabled: boolean = False;

   (* LogStoreFailureReason. Set with GDisabled. *)
   GDisabledReason: string = '';

   GTriedToOpen: boolean = False;

   (* THE OPERATOR CHOSE "OPEN READ-ONLY" FOR A LOCKED LOG (LogStoreIsReadOnly).
     And whether the one-time notice that a write was refused has been shown. *)
   GReadOnly: boolean = False;
   GReadOnlyRefusalShown: boolean = False;

type
   (* WHY THE LOG IS READ-ONLY, when GReadOnly is True: the operator chose it
     for a locked log, or a write the disk would not take made it so. *)
   TLogReadOnlyCause = (lrcLocked, lrcDiskFull, lrcWriteError, lrcUnavailable);

var
   GReadOnlyCause: TLogReadOnlyCause = lrcLocked;

   (* The write-failure modal has been shown for this log: a later failure
     after a recovery is the status line only, never a second modal. *)
   GWriteFailureNoticeShown: boolean = False;

   (* A recovery is waiting to be said on the status line. *)
   GRecoveryNoticePending: boolean = False;

   (* When the last "the log was locked, not saved" notice was shown
     (GetTickCount64; 0 = never) -- Disable's busy branch shows at most one a
     minute. *)
   GLastBusyNotice: QWord = 0;

const
   BUSY_NOTICE_INTERVAL_MS = 60000;

var

   (* OUR STATION AS THE LAST COMMITTED APPEND RECORDED IT -- see
     LogStoreLastAppendedMyFacts. (GPendingMyFacts, the one being written,
     went with plan commit 2: each leg's capture is in its TLogQsoAppends.) *)
   GLastAppendedMyFacts: TQsoMyFacts;

   (* THE GUID OF THE LAST QSO LOGGED HERE, '' for none -- see
     LogStoreReadLastLoggedQSO. *)
   GLastLoggedGuid: AnsiString = '';

   (* THERE IS NO "written already" FLAG, ON PURPOSE -- see EnsureOpen. *)

function LogStoreRepository: TLogRepository;
begin
   if GDisabled then
      begin
      Result := nil;
      end
   else
      begin
      Result := GRepository;
      end;
end;

procedure LogStoreStartExternalDelivery;
begin
   (* NOT FOR A READ-ONLY LOG: a worker would open its own connection and
     write, to a log the operator has just been told is locked. GReadOnly is
     read directly: LogStoreIsReadOnly is declared further down. *)
   if (externalLogger <> nil) and (GDatabase <> nil) and not GDisabled and
      not GReadOnly then
      begin
      try
         externalLogger.AfterLogCommit(GDatabase);
      except
         on E: Exception do
            begin
            (* The QSO commit has succeeded. A worker-start failure cannot
               turn that success into an alleged local save failure. *)
            logger.Error('[ExternalLogger] Could not start delivery (%s); pending work remains on disk',
               [E.ClassName]);
            end;
      end;
      end;
end;

function LogStoreIsUsable: boolean;
begin
   Result := (not GDisabled) and (GRepository <> nil);
end;

function LogStoreFailureReason: string;
begin
   Result := GDisabledReason;
end;

type
   (* One named type, so the held list can be taken by assignment. *)
   TFailureNoticeList = array of RawByteString;

var
   (* LogStoreHoldFailureNotices' depth, and what it holds (issue 348). *)
   GNoticeHoldDepth: integer = 0;
   GHeldNotices: TFailureNoticeList = nil;

(* THE NOTICE GIVEN NOW: the modal, unless a test has installed
  LogStoreFailureNotice to take it instead. *)
procedure DeliverFailureNotice(const aText: RawByteString);
begin
   if Assigned(LogStoreFailureNotice) then
      begin
      LogStoreFailureNotice(aText);
      end
   else
      begin
      ShowMessage(aText);
      end;
end;

(* THE OPERATOR'S NOTICE of a store failure -- given now, or HELD while a
  caller has asked for it (LogStoreHoldFailureNotices). The hold is asked
  first, so a test's seam sees a held notice only when the hold ends. *)
procedure ShowFailureNotice(const aText: RawByteString);
begin
   if GNoticeHoldDepth > 0 then
      begin
      SetLength(GHeldNotices, Length(GHeldNotices) + 1);
      GHeldNotices[High(GHeldNotices)] := aText;
      Exit;
      end;
   DeliverFailureNotice(aText);
end;

procedure LogStoreHoldFailureNotices;
begin
   inc(GNoticeHoldDepth);
end;

procedure LogStoreShowHeldFailureNotices;
var
   held: TFailureNoticeList;
   i: integer;
begin
   if GNoticeHoldDepth > 0 then
      begin
      dec(GNoticeHoldDepth);
      end;
   if GNoticeHoldDepth > 0 then
      begin
      Exit;
      end;
   (* TAKEN FIRST: a notice that pumps messages cannot see this list again,
     and one given while these are shown is shown at once. *)
   held := GHeldNotices;
   GHeldNotices := nil;
   for i := 0 to High(held) do
      begin
      DeliverFailureNotice(held[i]);
      end;
end;

procedure LogStoreForgetFailureForTests;
begin
   GDisabled := False;
   GDisabledReason := '';
   GTriedToOpen := False;
   GReadOnly := False;
   GReadOnlyRefusalShown := False;
   GReadOnlyCause := lrcLocked;
   GWriteFailureNoticeShown := False;
   GRecoveryNoticePending := False;
   GLastBusyNotice := 0;
   GNoticeHoldDepth := 0;
   GHeldNotices := nil;
   FreeAndNil(GRepository);
   FreeAndNil(GDatabase);
   ClearContestHeader;
end;

procedure LogStoreFreeTheDiskForTests;
begin
   if (GDatabase <> nil) and GDatabase.IsOpen then
      begin
      (* SQLite's own ceiling, so the log may grow as it always could. *)
      GDatabase.Connection.ExecutePragma('PRAGMA max_page_count = 1073741823');
      end;
end;

procedure LogStoreFillTheDiskForTests;
begin
   if (GDatabase <> nil) and GDatabase.IsOpen then
      begin
      (* SQLite will not set it below the log's present size, so 1 means
        "exactly as big as it is now". *)
      GDatabase.Connection.ExecutePragma('PRAGMA max_page_count = 1');
      end;
end;

function LogStoreIsReadOnly: boolean;
begin
   Result := GReadOnly and (GDatabase <> nil);
end;

function LogStoreIsUnavailable: boolean;
begin
   Result := LogStoreIsReadOnly and (GReadOnlyCause = lrcUnavailable);
end;

function LogStoreJournalIsWal: boolean;
begin
   Result := (GDatabase <> nil) and GDatabase.IsOpen and
             UnicodeSameText(GDatabase.JournalMode, 'wal');
end;

(* Why the log is read-only, in the few words the notices carry. *)
function ReadOnlyReasonText: string;
begin
   case GReadOnlyCause of
      lrcDiskFull:
         begin
         Result := SLogReadOnlyReasonDiskFull;
         end;
      lrcWriteError:
         begin
         Result := SLogReadOnlyReasonWriteError;
         end;
      lrcUnavailable:
         begin
         Result := SLogReadOnlyReasonUnavailable;
         end;
      else
         begin
         Result := SLogReadOnlyReasonLocked;
         end;
   end;
end;

(* WHERE TO FREE SPACE: the log's drive ("D:"), or -- for a path with no
  drive letter (Unix, or a UNC name ExtractFileDrive cannot shorten) -- the
  log's folder, never a made-up letter. *)
function DiskFullPlace: string;
begin
   Result := '';
   if GDatabase <> nil then
      begin
      Result := ExtractFileDrive(GDatabase.FileName);
      if Result = '' then
         begin
         Result := ExtractFileDir(GDatabase.FileName);
         end;
      end;
end;

(* A WRITE ERROR WHOSE LOG'S FOLDER HAS GONE IS "UNAVAILABLE" (issue 311,
  2026-12-22): a USB key pulled mid-session gave "disk I/O error" and the
  operator was told the log was read-only, which reads as a permission
  problem. Asked at the failure and again after every failed recovery, so the
  words follow the drive: unavailable while the folder is gone, a write error
  once it is back and the log still cannot be written.

  The FOLDER is asked, not the file: SQLite keeps the -wal and -shm beside the
  log, and a folder that is there holds them. Off Windows a removed volume can
  leave its mount point behind, an empty folder that exists; that reads as a
  write error, which is still true. *)
function WriteErrorCause: TLogReadOnlyCause;
var
   dir: string;
begin
   Result := lrcWriteError;
   if GDatabase = nil then
      begin
      Exit;
      end;
   dir := ExtractFileDir(GDatabase.FileName);
   if (dir <> '') and (not DirectoryExists(dir)) then
      begin
      Result := lrcUnavailable;
      end;
end;

(* What to do about a write error or an unavailable log, for the modal. *)
function WriteErrorRemedy: string;
begin
   if GReadOnlyCause = lrcUnavailable then
      begin
      Result := SLogReadOnlyFixUnavailable;
      end
   else
      begin
      Result := SLogReadOnlyFixWriteError;
      end;
end;

(* THE ONE BODY OF THE TWO "NOT SAVED" LINES: the read-only reason when the
  log is read-only, else aOtherwise. *)
function NotSavedTextOr(const aOtherwise: string): string;
begin
   if LogStoreIsReadOnly and (GReadOnlyCause = lrcDiskFull) then
      begin
      Result := UnicodeFormat(SLogReadOnlyNotSavedDiskFull,
                              [LOG_DISK_FULL_FREE_MB, DiskFullPlace]);
      end
   else if LogStoreIsUnavailable then
      begin
      Result := SLogUnavailableNotSaved;
      end
   else if LogStoreIsReadOnly then
      begin
      (* UnicodeFormat: SysUtils.Format takes an AnsiString and would narrow
        the text. *)
      Result := UnicodeFormat(SLogReadOnlyNotSaved, [ReadOnlyReasonText]);
      end
   else
      begin
      Result := aOtherwise;
      end;
end;

function LogStoreNotSavedText: string;
begin
   Result := NotSavedTextOr(SQsoNotLogged);
end;

function LogStoreChangeNotSavedText: string;
begin
   Result := NotSavedTextOr(SLogChangeNotSaved);
end;

(* A READ-ONLY SESSION REFUSES EVERY WRITE, AND SAYS SO. True when the write
  must not happen. Logged each time; put in front of the operator once,
  because each refused QSO is already reported by its caller (the status
  line from LogStoreNotSavedText, and the beep). The once is SLogReadOnlyRefused
  for a log opened read-only because it was locked; a log made read-only by a
  failed write had its notice from Disable, which marks it shown. *)
function RefuseReadOnly(const aWhat: string): boolean;
begin
   Result := LogStoreIsReadOnly;
   if not Result then
      begin
      Exit;
      end;
   if logger <> nil then
      begin
      logger.Warn('[LogStore] the log is READ-ONLY (%s); not %s',
                  [ReadOnlyReasonText, aWhat]);
      end;
   if (not GReadOnlyRefusalShown) and (not tSilentExport) then
      begin
      GReadOnlyRefusalShown := True;
      ShowFailureNotice(LclText(Format(SLogReadOnlyRefused, [GDatabase.FileName])));
      end;
end;

(* BEFORE EVERY WRITE ON THE MAIN CONNECTION: END THE READ TRANSACTION sqldb
  LEFT OPEN (2026-10-31).

  THE DEFECT IT FIXES, measured. sqldb begins a transaction when a statement
  PREPARES and does not end it, so after a per-call read -- the startup walk
  of the log, a record count, a search -- the main connection sits in a read
  transaction holding an old snapshot. (The grid's range read is a kept
  statement and runs outside one; uTestLogStore's pin uses the walk.) Once the
  WRL worker commits anything, the main connection's next write fails AT ONCE
  with SQLITE_BUSY_SNAPSHOT ("database is locked"), whatever the busy
  timeout, because the old snapshot cannot become a write. That is what failed
  at 10:39:27 (the startup session-state write after the log load) and at
  10:43:25 (the close capture, with the worker already stopped), and what
  would have failed the next QSO after any delivery -- and a failed QSO used to
  disable the store for the session.

  Committing first gives the write a current snapshot. Not inside a batch
  (that is its own transaction) and not with the sequential cursor open (a
  commit closes it under its reader); in both cases the caller already ended
  the implicit transaction when it began. *)
procedure BeginMainWrite;
begin
   if (GDatabase <> nil) and (GRepository <> nil) and
      (not GRepository.InBatch) and (not GRepository.SequentialReadOpen) then
      begin
      GDatabase.EndTransaction;
      end;
end;

(* AFTER A BUSY FAILURE: undo what the attempt began. In WAL mode a busy
  failure can only come before this transaction's first write (holding the
  write lock, a connection is never busy), so nothing committed-to-be is
  lost; the cached record count is forgotten anyway. Never raises.

  ALSO AFTER A WRITE THE DISK WOULD NOT TAKE (Disable, 2026-11-18): there the
  transaction's writes ARE discarded -- they never reached the disk, and that
  is the point. TLogDatabase.Rollback ends it whether SQLite still holds it or
  has rolled it back itself (it may, on FULL or IOERR). A rollback that failed
  leaves the transaction active, and the caller looks. *)
procedure RollBackAfterBusy;
begin
   try
      if (GDatabase <> nil) and GDatabase.IsOpen then
         begin
         GDatabase.Rollback;
         end;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] rolling back after a busy log failed too: %s -- %s',
                         [E.ClassName, E.Message]);
            end;
         end;
   end;
   if GRepository <> nil then
      begin
      GRepository.InvalidateRecordCount;
      end;
end;

function LogStoreReadyToWrite: boolean;
begin
   (* Read-only refuses SILENTLY here: the session state is where the cursor
     was, not the operator's data, and it is saved at load and per QSO -- a
     notice for it would be noise. *)
   Result := LogStoreIsUsable and (not LogStoreIsReadOnly);
   if Result then
      begin
      BeginMainWrite;
      end;
end;

procedure LogStoreAbandonWrite;
begin
   RollBackAfterBusy;
end;

function LogStoreResendToExternalLogger(const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;
begin
   Result := False;
   aRefusal := 'RESEND_NO_LOG';
   if (externalLogger = nil) or (not LogStoreReadyToWrite) then
      begin
      Exit;
      end;
   Result := externalLogger.ResendQsos(GDatabase, GRepository, aDeliveryId, aMode,
      aTally, aRefusal);
   if Result and aTally.DryRun then
      begin
      (* Issue 520: a count only. The service wrote nothing; end the read
         transaction and wake nobody. *)
      RollBackAfterBusy;
      end
   else if Result then
      begin
      GRepository.Commit;
      LogStoreStartExternalDelivery;
      end
   else
      begin
      (* The service rolled its own savepoint back; end the transaction the
         reads began. *)
      RollBackAfterBusy;
      end;
end;

function LogStoreRecordExternalHandOff(aHandOff: TExternalHandOff): boolean;
var
   delivery: TExternalDelivery;
begin
   Result := False;
   if not LogStoreReadyToWrite then
      begin
      Exit;
      end;
   try
      delivery := TExternalDelivery.Create(GDatabase);
      try
         Result := delivery.RecordHandOff(aHandOff);
      finally
         delivery.Free;
      end;
      if Result then
         begin
         GRepository.Commit;
         end
      else
         begin
         RollBackAfterBusy;
         end;
   except
      on E: Exception do
         begin
         Result := False;
         RollBackAfterBusy;
         if logger <> nil then
            begin
            logger.Warn('[LogStore] could not record the hand-off to %s: %s -- %s',
                        [aHandOff.Logger, E.ClassName, E.Message]);
            end;
         end;
   end;
end;

(* THE LOCKED-LOG QUESTION, natively. The answer is read by MODAL RESULT,
  never by button position: GTK draws the buttons in the other order (see
  MainUnit.YesOrNo). QuestionDlg's custom captions follow their result and
  must be UTF-8 ansi strings, hence LclText. Escape or closing the box is
  Quit: nothing proceeds on a log nobody decided about. *)
function AskAboutALockedLog(const aFileName, aDetail: string): TLogLockedChoice;
var
   answer: TModalResult;
begin
   answer := QuestionDlg(LclText(SLogLockedTitle),
                         LclText(Format(SLogLockedBody, [aFileName, aDetail])),
                         mtWarning,
                         [mrRetry,  LclText(SLogLockedRetry), 'IsDefault',
                          mrIgnore, LclText(SLogLockedReadOnly),
                          mrAbort,  LclText(SLogLockedQuit), 'IsCancel'], 0);
   if answer = mrRetry then
      begin
      Result := llcRetry;
      end
   else if answer = mrIgnore then
      begin
      Result := llcReadOnly;
      end
   else
      begin
      Result := llcQuit;
      end;
end;

(* The store connection's busy wait: LogStoreBusyTimeoutMs when a test set
  one, else the database's own default. Before Open; GDatabase exists. *)
procedure ApplyStoreBusyTimeout;
begin
   if LogStoreBusyTimeoutMs > 0 then
      begin
      GDatabase.BusyTimeoutMs := LogStoreBusyTimeoutMs;
      end;
end;

(* THE STORE'S TLogDatabase.BeforeMigration: a verified backup of the log, as
  the older build left it, in LogStoreUpgradeBackupFolder, before Open
  upgrades it. Logged either way; a failure makes Open raise, and the store
  stands down as for any failed open, with the log unchanged. *)
function BackUpTheLogBeforeUpgrading(const aFileName: string;
   aFromVersion, aToVersion: integer; out aReport: string): boolean;
var
   folder, path: string;
begin
   Result := False;
   if not Assigned(LogStoreUpgradeBackupFolder) then
      begin
      aReport := 'no backup folder was given to the log store ' +
                 '(uLogStore.LogStoreUpgradeBackupFolder is not assigned)';
      end
   else
      begin
      (* BackupDir creates the folder and raises when it cannot. *)
      try
         folder := LogStoreUpgradeBackupFolder();
         Result := BackUpLogBeforeUpgrade(aFileName, folder, aFromVersion,
                                          aToVersion, path, aReport);
      except
         on E: Exception do
            begin
            Result := False;
            aReport := E.Message;
            end;
      end;
      end;

   if logger <> nil then
      begin
      if Result then
         begin
         logger.Info('[LogStore] %s is schema %d; before upgrading it to %d: %s',
                     [aFileName, aFromVersion, aToVersion, aReport]);
         end
      else
         begin
         logger.Error('[LogStore] %s is schema %d and was NOT upgraded to %d, ' +
                      'because no backup of it could be taken first: %s',
                      [aFileName, aFromVersion, aToVersion, aReport]);
         end;
      end;
end;

(* OPEN AN EXISTING LOG, ASKING FIRST IF IT IS LOCKED. GDatabase exists and is
  closed. Leaves GReadOnly saying how it was opened. Raises what Open raises;
  in a headless run a locked log raises (busy-coded) rather than asking. *)
(* GDatabase, (re)opened READ-ONLY on aDbName: True when the file is at THIS
  schema, the only kind a read-only connection can serve (an older one needs
  its upgrade, which is a write, and the repository's column checks would
  refuse every read). Closes whatever GDatabase had open first. Shared by the
  locked-log choice (OpenExistingLog) and a disk that refused the startup
  write check (issue 351 (c)). Raises what OpenReadOnly raises. *)
function ReopenReadOnlyAtThisSchema(const aDbName: string): boolean;
begin
   GDatabase.Close;
   GDatabase.OpenReadOnly(aDbName);
   Result := GDatabase.SchemaVersion = LOG_SCHEMA_VERSION;
end;

procedure OpenExistingLog(const aDbName: string);
var
   probe: TLogLockProbe;
   detail, holders, said: string;
   choice: TLogLockedChoice;
begin
   (* An older log is backed up before Open upgrades it -- on every attempt
     of the loop below: an upgrade that met a lock was rolled back, so the
     retry upgrades the same older file again. *)
   GDatabase.BeforeMigration := @BackUpTheLogBeforeUpgrading;
   GReadOnly := False;
   GReadOnlyRefusalShown := False;
   GWriteFailureNoticeShown := False;
   GRecoveryNoticePending := False;
   repeat
      probe := ProbeLogWriteLock(aDbName, GDatabase.BusyTimeoutMs, detail);
      if probe <> llpHeld then
         begin
         (* Free, or the probe itself failed -- the open reports that failure
           better than the probe can. A lock taken BETWEEN the probe and the
           open (its pragmas or a migration meet it) comes back here as a
           held lock, so it is asked about too rather than disabling the
           store. Anything else raises, as it always did. *)
         try
            GDatabase.Open(aDbName);
            Exit;
         except
            on E: Exception do
               begin
               if not SQLiteIsBusy(E) then
                  begin
                  raise;
                  end;
               GDatabase.Close;
               detail := E.Message;
               end;
         end;
         end;

      (* WHO? Inside this process only a registered secondary connection can
        hold it; anything else is another process. Naming that process would
        need the Restart Manager on Windows, a new DLL binding, so it is not
        done; the dialog names the likely ones instead. *)
      holders := LogWatchLongTransactions(GetTickCount64, 0);
      if holders <> '' then
         begin
         said := Format(SLogLockedHeldHere, [holders]);
         end
      else
         begin
         said := SLogLockedHeldElsewhere;
         end;
      if logger <> nil then
         begin
         logger.Error('[LogStore] %s IS LOCKED: another connection held its write ' +
                      'lock for more than %d ms (%s). %s',
                      [aDbName, GDatabase.BusyTimeoutMs, detail, said]);
         end;

      if tSilentExport then
         begin
         (* NOT busy-coded, on purpose: a failed OPEN stands the store down
           (Disable), exactly as before. Coded busy, every later store call
           would open, probe and wait again, for the rest of a batch run. *)
         raise ELogDatabaseError.CreateFmt(
            'The contest log "%s" is locked by another connection: %s',
            [aDbName, detail]);
         end;

      if Assigned(LogStoreLockedQuestion) then
         begin
         choice := LogStoreLockedQuestion(aDbName, said);
         end
      else
         begin
         choice := AskAboutALockedLog(aDbName, said);
         end;

      case choice of
         llcRetry:
            begin
            if logger <> nil then
               begin
               logger.Info('[LogStore] the operator chose Retry for the locked log');
               end;
            end;
         llcReadOnly:
            begin
            GReadOnly := True;
            GReadOnlyCause := lrcLocked;
            end;
         llcQuit:
            begin
            if logger <> nil then
               begin
               logger.Error('[LogStore] the operator chose Quit for the locked log %s',
                            [aDbName]);
               end;
            (* As the other startup refusals (uProgramMain): a failed start. *)
            Halt(1);
            end;
      end;
   until GReadOnly;

   (* AN OLDER LOG CANNOT BE READ THIS WAY: bringing it to this schema is a
     write, and the repository's column checks would refuse every read. *)
   if not ReopenReadOnlyAtThisSchema(aDbName) then
      begin
      GReadOnly := False;
      raise ELogDatabaseError.CreateFmt(
         'The contest log "%s" was written by an older TR4W and must be ' +
         'upgraded before it can be used, which is a write -- so it cannot be ' +
         'opened read-only while it is locked. Close whatever holds it and ' +
         'start TR4W again.', [aDbName]);
      end;
   if logger <> nil then
      begin
      logger.Warn('[LogStore] %s opened READ-ONLY at the operator''s choice: it ' +
                  'can be viewed and exported, and NO QSO CAN BE LOGGED this session',
                  [aDbName]);
      end;
end;

(* THE LOG IS READ-ONLY FROM HERE: a write the disk would not take (see
  Disable). The failed transaction has been rolled back. Said once -- the
  modal, with the reason, the remedy and the file -- and every later refusal
  is the caller's status line (LogStoreNotSavedText), never another modal:
  GReadOnlyRefusalShown is set so RefuseReadOnly does not show the locked-log
  notice, whose text would be false here. *)
procedure TellPeers(const aText: string);
begin
   if Assigned(LogStoreTellPeers) and (not tSilentExport) then
      begin
      LogStoreTellPeers(aText);
      end;
end;

(* The reason is left out when the line would not fit one intercom message:
  that length is in bytes, and a translation can need twice the English. *)
function PeerNotSavingText(const aReason: string): string;
begin
   Result := UnicodeFormat(SPeerLogNotSavedWhy, [aReason]);
   if Length(UTF8Encode(Result)) > High(Str80) then
      begin
      Result := SPeerLogNotSaved;
      end;
end;

procedure MakeReadOnlyAfterAFailedWrite(const aWhere: string; E: Exception;
                                        aFailure: TLogWriteFailure);
var
   remedy: string;
begin
   if GReadOnly then
      begin
      Exit;
      end;
   GReadOnly := True;
   GReadOnlyRefusalShown := True;
   if aFailure = lwfDiskFull then
      begin
      GReadOnlyCause := lrcDiskFull;
      remedy := UnicodeFormat(SLogReadOnlyFixDiskFull,
                              [LOG_DISK_FULL_FREE_MB, DiskFullPlace]);
      end
   else
      begin
      GReadOnlyCause := WriteErrorCause;
      remedy := WriteErrorRemedy;
      end;

   if logger <> nil then
      begin
      logger.Error('[LogStore] THE LOG IS NOT BEING SAVED (%s). Failure in %s: ' +
                   '%s -- %s (SQLite code %d). Rolled back: nothing of it is in ' +
                   'the log. The log stays open READ-ONLY -- it can be viewed; ' +
                   'NO QSO OR EDIT IS SAVED until a save finds the disk takes ' +
                   'writes again.',
                   [ReadOnlyReasonText, aWhere, E.ClassName, E.Message,
                    SQLiteErrorCode(E)]);
      end;
   (* Before the notice, which waits for the operator. *)
   TellPeers(PeerNotSavingText(ReadOnlyReasonText));

   (* No operator, no modal -- see the same rule in Disable. And ONE modal per
     log: a write that fails again after LogStoreTryRecoverWrites made the log
     writable is said by the caller's status line, never by a second modal. *)
   if (not tSilentExport) and (not GWriteFailureNoticeShown) then
      begin
      GWriteFailureNoticeShown := True;
      (* UnicodeFormat, so the file's name is not pushed through a code
        page on its way into the notice. *)
      ShowFailureNotice(LclText(UnicodeFormat(SLogNotSavedReadOnly,
         [ReadOnlyReasonText, remedy, GDatabase.FileName])));
      end;
end;

(* Report once and stand down.  Called from every except block here. *)
(* A FAILURE HERE IS NOW A LOST QSO, AND MUST BE SAID OUT LOUD.

  THIS RULE IS THE EXACT REVERSE OF THE ONE IT REPLACES, and the reversal had to
  be made deliberately or it would not have been made at all -- the code reaches
  this state unchanged and looks fine.

  While the binary log was authoritative, the right behaviour was to swallow
  everything: report once, switch off, and let the contest carry on. An operator
  must not lose a contact because a database he did not yet use would not write.
  That reasoning depended entirely on there being a fallback.

  There is none. This IS the log. Code that quietly stands down after a write
  failure is code that silently stops logging a contest -- the operator keeps
  working, the screen keeps updating, and the QSOs are going nowhere.

  So the failure is put in front of the operator, once, and the store stays
  disabled so the message is not repeated per QSO. It cannot repair itself and
  pretending otherwise would be worse: what it can do is make sure the person at
  the radio knows to stop and fix it before working anybody else.

  TWO KINDS OF WRITE FAILURE DO NOT DISABLE IT, and each has its branch below:
  a BUSY log (another connection held the lock -- nothing is wrong with the
  log, the store stays writable) and a write the DISK WOULD NOT TAKE (full, or
  a write error -- the log stays open READ-ONLY, so it can still be viewed). *)
procedure Disable(const aWhere: string; E: Exception);
var
   failure: TLogWriteFailure;
begin
   (* A BUSY LOG IS NOT A BROKEN ONE (2026-10-31). Another connection held
     the write lock past every retry and wait, so NOTHING of this write
     reached the log -- and the log itself is fine. Disabling the store for
     the rest of the session over a lock would end the contest log for good
     over a moment's contention -- one delivery commit could cause exactly
     that before BeginMainWrite. So: rolled back, logged, the operator told that
     this change was not saved, and the store stays open for the next one.
     Unless a batch's rollback itself failed (InBatch still True): that is a
     transaction nobody can account for, and the store stands down as for
     any other failure.

     ONLY FOR A WRITE TO AN OPEN LOG (GRepository assigned). A failed OPEN
     stands down as it always did: OpenExistingLog's dialog is the retry for
     an open, and an open that stayed "not disabled" would be re-tried --
     probe, wait and all -- by every later store call.

     THE NOTICE IS RATE-LIMITED, the log line is not: the multi-op bookkeeping
     writes on network events, and a lock held for a minute must not stack up
     modals mid-contest. A refused QSO is still announced per QSO by its
     caller (the "QSO NOT LOGGED" line and the beep). *)
   if SQLiteIsBusy(E) and (GRepository <> nil) and (not GRepository.InBatch) then
      begin
      RollBackAfterBusy;
      if logger <> nil then
         begin
         logger.Error('[LogStore] THE LOG WAS LOCKED while %s: %s -- %s. NOTHING ' +
                      'of it was written. The log is not damaged and stays open; ' +
                      'the next write tries again.',
                      [aWhere, E.ClassName, E.Message]);
         end;
      if (not tSilentExport) and
         ((GLastBusyNotice = 0) or
          (GetTickCount64 - GLastBusyNotice >= BUSY_NOTICE_INTERVAL_MS)) then
         begin
         GLastBusyNotice := GetTickCount64;
         ShowFailureNotice(LclText(Format(SLogBusyNotSaved, [aWhere])));
         end;
      Exit;
      end;

   (* A DISK THAT WOULD NOT TAKE THE WRITE IS NOT A DAMAGED LOG (NY4I,
     2026-11-18, after filling the D: drive under a running TR4W). Disabling
     freed the database, so the grid went on showing QSOs that a double click
     could no longer open. The log is as readable as it was a moment ago: what
     failed is SAVING. So the failed transaction is rolled back -- nothing of
     it is in the log -- and the store stays OPEN, READ-ONLY: every write
     entry refuses (RefuseReadOnly), every read works.

     The same conditions as the busy branch, for the same reasons: a write to
     an open log (a failed OPEN stands down, and EnsureOpen frees the
     repository before it gets here), not a batch whose own rollback failed,
     and a rollback here that leaves the transaction ended. Anything else --
     corruption, a constraint, a failure with no code -- falls through and
     stands the store down as before. *)
   failure := SQLiteWriteFailure(E);
   if (failure <> lwfNone) and (GRepository <> nil) and
      (not GRepository.InBatch) then
      begin
      RollBackAfterBusy;
      if (GDatabase <> nil) and (not GDatabase.Transaction.Active) then
         begin
         MakeReadOnlyAfterAFailedWrite(aWhere, E, failure);
         Exit;
         end;
      if logger <> nil then
         begin
         logger.Error('[LogStore] the failed write could not be rolled back, so ' +
                      'what the log holds is not known; standing the store down');
         end;
      end;

   if not GDisabled then
      begin
      GDisabled := True;
      GDisabledReason := string(E.ClassName) + ': ' + string(E.Message);
      if logger <> nil then
         begin
         logger.Error('[LogStore] THE LOG IS NOT BEING WRITTEN. Failure in %s: ' +
                      '%s -- %s. There is no binary log behind this any more; ' +
                      'QSOs logged from here are NOT being saved.',
                      [aWhere, E.ClassName, E.Message]);
         end;
      TellPeers(SPeerLogNotSaved);

      (* IN FRONT OF THE OPERATOR, not only in a file nobody reads mid-contest.
         Once -- GDisabled guards it -- because a modal dialog per QSO would be
         its own kind of contest-ending.

         UNLESS THERE IS NO OPERATOR.  uProgramMain states the rule for itself:
         "A headless mode has no operator, so nothing may open a dialog and
         nothing may wait for an answer."  This one did, and it is reachable --
         /EXPORT, /RESCORE, /IMPORT and /IMPORTLOG all open the log, and any of
         them can meet a damaged or unwritable one.  A modal there does not
         report the failure, it HANGS the run until something kills it, and a
         batch job that hangs is harder to diagnose than one that fails.
         The logger.Error above is unconditional, so nothing is lost by being
         quiet here. *)
      if not tSilentExport then
         begin
         ShowFailureNotice(LclText(
         'THE CONTEST LOG IS NOT BEING SAVED.' + #13#10#13#10 +
         'Writing to the log database failed in ' + aWhere + ':' + #13#10 +
         E.ClassName + ' -- ' + E.Message + #13#10#13#10 +
         'QSOs made from now on are NOT being recorded. Stop and fix this ' +
         (* IT DOES NOT SAY "intact", WHICH IT USED TO. This dialog is now
           also shown when the log FAILED ITS INTEGRITY CHECK on open, and
           there "intact" is precisely the claim that is false -- in the one
           case where the operator most needs to be told to restore a backup.
           The location is still useful; the reassurance was never checked. *)
            'before working anyone else. The log written so far is in ' +
            LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME)) + '.'));
         end;
      end;

   FreeAndNil(GRepository);
   FreeAndNil(GDatabase);
end;

procedure LogStoreKillTheConnectionForTests;
const
   SQLITE_IOERR_WRITE = 778;
var
   failure: ESQLDatabaseError;
begin
   if (GDatabase = nil) or (not GDatabase.IsOpen) then
      begin
      Exit;
      end;
   GDatabase.Connection.ExecutePragma('PRAGMA query_only = ON');
   failure := ESQLDatabaseError.CreateFmt('disk I/O error', [], nil, SQLITE_IOERR_WRITE, '');
   try
      MakeReadOnlyAfterAFailedWrite('a test: the drive went away', failure,
                                    SQLiteWriteFailure(failure));
   finally
      failure.Free;
   end;
end;

(* THE PROBE OF LogStoreTryRecoverWrites -- see its declaration for why this
  shape. ExecuteDirect begins the transaction on the store's connection (after
  BeginMainWrite has ended any stale read one); both statements and the
  commit are one transaction, so the probe either commits whole -- leaving
  the log's content as it was -- or nothing of it is kept. A failure goes to
  Disable, as every store write's does: a write the disk still refuses is
  rolled back and the log STAYS read-only (no second modal -- the log is
  read-only already); anything worse stands the store down. True when it
  committed. *)
function ProbeAWriteCommits: boolean;
const
   (* A row of a page's size (4096, SQLite's default page) needs a page the
     log does not have yet, or a free one -- so a full disk refuses it as it
     would refuse a QSO. *)
   PROBE_INSERT: AnsiString =
      'INSERT OR REPLACE INTO session_state (key, value, saved_at) ' +
      'VALUES (''tr4w.writeProbe'', zeroblob(4096), 0)';
   PROBE_DELETE: AnsiString =
      'DELETE FROM session_state WHERE key = ''tr4w.writeProbe''';
begin
   Result := False;
   try
      BeginMainWrite;
      GDatabase.Connection.ExecuteDirect(PROBE_INSERT);
      GDatabase.Connection.ExecuteDirect(PROBE_DELETE);
      GDatabase.Transaction.Commit;
      Result := True;
   except
      on E: Exception do
         begin
         (* SAID HERE, because Disable is silent for a log already read-only:
           without it a recovery that never comes cannot be told apart in
           tr4w.log (issue 311). *)
         if logger <> nil then
            begin
            logger.Warn('[LogStore] the probe write failed: %s -- %s (SQLite code %d)',
                        [E.ClassName, E.Message, SQLiteErrorCode(E)]);
            end;
         Disable('checking whether the log can be written again', E);
         end;
   end;
end;

(* Defined beside EnsureOpen, whose read-only fallback it undoes. *)
function ReopenForWriting: boolean; forward;

function LogStoreTryRecoverWrites: boolean;
var
   recovered: boolean;
begin
   Result := not LogStoreIsReadOnly;
   if Result then
      begin
      Exit;
      end;
   (* Locked at open: the connection is a read-only one. Only a write that
     FAILED can recover. *)
   if GReadOnlyCause = lrcLocked then
      begin
      Exit;
      end;

   (* A READ-ONLY CONNECTION (the disk refused the STARTUP write check,
     issue 351 (c)) cannot carry the probe: a write connection is opened
     beside it and checked instead. A connection that was writable and met
     a failed write (Disable) is probed as before. *)
   (* AFTER A WRITE ERROR, A NEW CONNECTION, NEVER A PROBE THROUGH THE OLD
     ONE (issue 311, measured 2026-12-22 on a USB key). Windows invalidates
     every handle open on a removed volume, and the drive's return is a new
     volume, so the old connection's handles -- the log, its -wal, the -shm
     mapping -- never work again: probed through it, the log stayed read-only
     until a restart. ReopenForWriting opens the file afresh and proves it
     with a real write (CheckWritable); it swaps only then, and if the drive
     is still gone the open fails and the old connection, still serving
     reads, is untouched.

     A FULL DISK keeps the probe: its connection is sound, and freeing space
     is what it waits for. *)
   if ((GDatabase <> nil) and GDatabase.IsReadOnly)  or
      (GReadOnlyCause in [lrcWriteError, lrcUnavailable]) then
      begin
      recovered := ReopenForWriting;
      end
   else
      begin
      recovered := ProbeAWriteCommits;
      end;

   if not recovered then
      begin
      if LogStoreIsReadOnly                            and
         (GReadOnlyCause in [lrcWriteError, lrcUnavailable]) then
         begin
         GReadOnlyCause := WriteErrorCause;
         end;
      if logger <> nil then
         begin
         logger.Warn('[LogStore] the log still cannot be written (%s); it stays ' +
                     'READ-ONLY', [ReadOnlyReasonText]);
         end;
      Exit;
      end;

   GReadOnly := False;
   GReadOnlyCause := lrcLocked;
   GRecoveryNoticePending := True;
   if logger <> nil then
      begin
      logger.Info('[LogStore] a probe write committed: the log is WRITABLE again ' +
                  'and saving resumes');
      end;
   TellPeers(SPeerLogSavedAgain);
   Result := True;
end;

function LogStoreTakeRecoveryNotice: string;
begin
   Result := '';
   if GRecoveryNoticePending then
      begin
      GRecoveryNoticePending := False;
      Result := SLogWritableAgain;
      end;
end;

var
   (* GetTickCount64 of the last failed periodic backup; 0 = none since the
     last success. *)
   GPeriodicBackupFailedAt: UInt64 = 0;

procedure LogStoreNotePeriodicBackup(aSucceeded: boolean);
begin
   if aSucceeded then
      begin
      GPeriodicBackupFailedAt := 0;
      end
   else
      begin
      GPeriodicBackupFailedAt := GetTickCount64;
      (* 0 is "none"; a tick count of 0 is the first millisecond of boot. *)
      if GPeriodicBackupFailedAt = 0 then
         begin
         GPeriodicBackupFailedAt := 1;
         end;
      end;
end;

function LogStoreSecondsSincePeriodicBackupFailure: Int64;
begin
   Result := -1;
   if GPeriodicBackupFailedAt <> 0 then
      begin
      Result := Int64((GetTickCount64 - GPeriodicBackupFailedAt) div 1000);
      end;
end;

function LogStorePeriodicBackupFailureText: string;
begin
   Result := '';
   if GPeriodicBackupFailedAt <> 0 then
      begin
      Result := UnicodeFormat(SLogBackupStillFailing,
                              [PERIODIC_BACKUP_RETRY_SEC div 60]);
      end;
end;

procedure LogStoreShowRecoveryNotice;
var
   notice: string;
begin
   notice := LogStoreTakeRecoveryNotice;
   (* NOTHING TO ANNOUNCE ABOUT THE LOG: then a failed periodic backup is
     said again, after every QSO, until one succeeds (issue 351 (b)). *)
   if notice = '' then
      begin
      notice := LogStorePeriodicBackupFailureText;
      end;
   if (notice <> '') and (not tSilentExport) then
      begin
      QuickDisplay(notice);
      end;
end;

(* THE ENTRY DECLARATION, READ ONCE, WHEN THE LOG IS MADE.

   This is tier 2 of the event-sourcing decision and it fixes a defect the
   golden corpus cannot see, because golden_diff.py compares only QSO lines and
   never the header. Measured: a headless export ships a Cabrillo file with
   CATEGORY-ASSISTED, CATEGORY-BAND and CATEGORY-OPERATOR simply ABSENT, and a
   CATEGORY-MODE of SSB where the log's own configuration says MIXED -- because
   those tags come only from tr4w.json and headless has no dialog to seed them.

   CabrilloTagText is the right source and the only one: it answers from the
   live window when it is open and from the store otherwise, which is exactly
   what made the interactive and headless paths agree in the first place.

   ONCE. Reading it again later would reintroduce the bug at the header level:
   what an entry DECLARED is a fact about the entry, not about today.

   AND NOW IT IS ONCE (Q61, 2026-10-17). EnsureOpen wrote it on EVERY open
   until then; RecordEntryDeclaration writes it only for a new or just-migrated
   log. The five category tags here (ASSISTED, BAND, MODE, OPERATOR, POWER)
   are the contest-scoped settings, which CabrilloTagText answers when the
   window is closed -- so a new log records what the New Contest dialog
   stated, not the tr4w.json header store's copy. *)
function ReadEntryDeclaration: TLogEntryDeclaration;
begin
   FillChar(Result, SizeOf(Result), 0);

   (* UTF8Encode, not an AnsiString cast, on both: these declaration fields
     are AnsiStrings and the settings are UTF-16. The cast compiles and
     silently narrows; the encode states the conversion. A callsign and a
     POTA reference are both ASCII, so nothing changes in the bytes -- what
     changes is that the build can still count what it is counting. *)
   Result.MyCall := UTF8Encode(Settings.My.Call);
   Result.MyPark := UTF8Encode(Settings.My.ResolvedPark);

   Result.CategoryOperator    := AnsiString(CabrilloTagText(ctCategoryOperator));
   Result.CategoryAssisted    := AnsiString(CabrilloTagText(ctCategoryAssisted));
   Result.CategoryPower       := AnsiString(CabrilloTagText(ctCategoryPower));
   Result.CategoryBand        := AnsiString(CabrilloTagText(ctCategoryBand));
   Result.CategoryMode        := AnsiString(CabrilloTagText(ctCategoryMode));
   Result.CategoryStation     := AnsiString(CabrilloTagText(ctCategoryStation));
   Result.CategoryTime        := AnsiString(CabrilloTagText(ctCategoryTime));
   Result.CategoryTransmitter := AnsiString(CabrilloTagText(ctCategoryTransmitter));
   Result.CategoryOverlay     := AnsiString(CabrilloTagText(ctCategoryOverlay));

   Result.Club    := AnsiString(CabrilloTagText(ctClub));
   Result.Soapbox := AnsiString(CabrilloTagText(ctSoapbox));

   Result.OpName   := AnsiString(CabrilloTagText(ctName));
   Result.Address  := AnsiString(CabrilloTagText(ctAddress));
   Result.City     := AnsiString(CabrilloTagText(ctAddressCity));
   Result.State    := AnsiString(CabrilloTagText(ctAddressStateProvince));
   Result.Postcode := AnsiString(CabrilloTagText(ctAddressPostalcode));
   Result.Country  := AnsiString(CabrilloTagText(ctAddressCountry));
   Result.Email    := AnsiString(CabrilloTagText(ctEmail));
end;

(* THE CONFIGURATION AND THE PROGRAM MESSAGES, INTO THE LOG -- PHASE E1.

  NY4I: "the configuration info for a database should go into the database file
  too. That includes anything that goes into the .CFG file including Program
  Messages (Alt-P)... when done, the .cfg file should not be necessary."

  E1 WRITES. Nothing reads these yet, and that split is deliberate: writing them
  cannot change how the program behaves, so it can be verified by looking at a
  real log rather than by trusting a reading of the code. E2 makes them
  authoritative, and that is the step that can break a contest.

  EVERY STATION ROW, AND EVERY CONTEST-SCOPED ROW THE OPERATOR STATED. The
  station rows are a record of the station config and are applied by nothing.
  A contest-scoped row is written only while TR4WSettings.CommandIsStated says
  the operator stated it, and deleted otherwise -- absence means the contest
  decides (2026-10-01, section 7.8; see uLogContestStatements). That is not
  this unit choosing which settings matter: the operator's statement is the
  test, and it is recorded where the statement is made.

  THE SOURCE COLUMN IS NOT DESCRIPTIVE. With no .cfg left, 'contest' versus
  'station' is the only thing that will say an explicit contest setting outranks
  the station default. uCFG already tracks it -- CommandCameFromContestCFG --
  and this asks rather than re-deriving, because a second derivation of a
  precedence rule is a second answer waiting to differ.

  ONE TRANSACTION for four hundred-odd upserts. Left to itself sqldb would
  commit each one, and under WAL that is a flush apiece on a path that runs at
  every log open. *)
(* 'CW', 'DIGITAL' or 'PHONE' -- the values the message table's mode column
  holds ('DIGITAL' since issue #460). ADIFModeString is the wrong source for
  this: it answers 'SSB' for Phone, which is the ADIF spelling and not this
  schema's. EXPLICIT PER ROW, never "else PHONE": that else is what once wrote
  the folded Digital row under the PHONE key (see MESSAGE_MODES). Any other
  mode has no row and answers ''. *)
function MessageModeName(aMode: ModeType): AnsiString;
begin
   if aMode = CW then
      begin
      Result := 'CW';
      end
   else if aMode = Digital then
      begin
      Result := 'DIGITAL';
      end
   else if aMode = Phone then
      begin
      Result := 'PHONE';
      end
   else
      begin
      Result := '';
      end;
end;

const
   (* THE THREE MODES THE message TABLE HOLDS. Until issue #460 it was two,
     (CW, Phone): the accessors folded Digital into CW, so walking CW..Phone
     wrote each CW memory a second time under the PHONE key (MessageModeName
     then answered 'PHONE' for Digital). Digital is its own row now and
     MessageModeName names it 'DIGITAL', so it is listed here deliberately. *)
   MESSAGE_MODES: array[0..2] of ModeType = (CW, Digital, Phone);

   (* THE TABLE'S SPELLING OF THE DIGITAL ROW -- RestoreDigitalMessageBank
     asks for its rows by it. *)
   DIGITAL_MESSAGE_MODE = 'DIGITAL';

(* ONE MEMORY, AS THE LOG RECORDS IT -- the single-row rule, which
  CaptureMessageMemories loops over and LogStoreRecordContestStatement
  applies to the one key an accepted edit named (R2, 2026-10-23), as
  CaptureContestStatement is for a contest setting. One row carries the
  text, the caption and the edited flag together, so a key is recorded
  whole or not at all.

  AN EMPTY MEMORY NOBODY EDITED IS NOTHING TO RECORD. An EDITED empty memory
  is the operator saying it is empty, and is kept so the open restores it.
  An immediate record always follows an edit, which latches the key, so it
  always writes; a row that should no longer exist is the close capture's
  to clear, and it rewrites the table whole.

  aMode is the memory ROW, CW, Digital or Phone; ParseMessageMemoryCommand
  and MESSAGE_MODES both hand it one. KeyId's '' (not a function key) records
  nothing -- the message table is keyed (kind, mode, key_id), so every
  unnamed code would collapse onto one row. Does not commit. *)
procedure CaptureMessageMemory(aRepository: TLogRepository; aCQBank: boolean;
                               aMode: ModeType; aKey: AnsiChar);
var
   keyName: AnsiString;
   kind: AnsiString;
   text: AnsiString;
   caption: AnsiString;
   edited: boolean;
begin
   keyName := MemoryKeyId(aKey);
   if (keyName = '') or (MessageModeName(aMode) = '') then
      begin
      Exit;
      end;

   if aCQBank then
      begin
      kind := 'CQ';
      text := GetCQMemoryString(aMode, aKey);
      caption := GetCQCaptionMemoryString(aMode, aKey);
      edited := CQMemoryIsOperatorStated(aMode, aKey);
      end
   else
      begin
      kind := 'EX';
      text := GetEXMemoryString(aMode, aKey);
      caption := GetEXCaptionMemoryString(aMode, aKey);
      edited := EXMemoryIsOperatorStated(aMode, aKey);
      end;

   if (text = '') and (not edited) then
      begin
      Exit;
      end;
   aRepository.SaveMessage(kind, MessageModeName(aMode), keyName, text,
                           caption, edited);
end;

(* EVERY DIGITAL MEMORY, both banks, by the single-row rule -- issue #460.
  Written beside an accepted Digital edit so the log never holds a partial
  Digital bank (see LogStoreRecordContestStatement). SaveMessage replaces a
  row by its key, so this adds and updates; it deletes nothing. Does not
  commit. *)
procedure CaptureDigitalMessageBank(aRepository: TLogRepository);
var
   key: AnsiChar;
begin
   for key := F1 to AltF12 do
      begin
      CaptureMessageMemory(aRepository, True, Digital, key);
      CaptureMessageMemory(aRepository, False, Digital, key);
      end;
end;

procedure CaptureMessageMemories(aRepository: TLogRepository);
var
   m: integer;
   mode: ModeType;
   key: AnsiChar;
begin
   (* REWRITTEN WHOLE. An upsert alone left a row behind for a memory that
     was emptied, or that a different contest's set-up no longer counts as
     edited -- and a stale row flagged edited would be restored. It also
     clears any row under a key this build cannot name. *)
   aRepository.DeleteAllMessages;

   for m := Low(MESSAGE_MODES) to High(MESSAGE_MODES) do
      begin
      mode := MESSAGE_MODES[m];
      (* F1..AltF12 is a CHARACTER range, not an enumeration of function
        keys, so it walks codes that are not function keys at all; the
        single-row rule records nothing for those (the first capture once
        put a 'CQ/CW' "QRL?" under an empty key that way). *)
      for key := F1 to AltF12 do
         begin
         CaptureMessageMemory(aRepository, True, mode, key);
         CaptureMessageMemory(aRepository, False, mode, key);
         end;
      end;
end;

function TryMessageRowSlot(const aKind, aMode, aKeyId: AnsiString;
                           out aCQBank: boolean; out aSlotMode: ModeType;
                           out aKey: AnsiChar): boolean;
var
   m: integer;
   k: AnsiChar;
   modeKnown: boolean;
   keyKnown: boolean;
begin
   aCQBank := aKind = 'CQ';
   aSlotMode := CW;
   aKey := F1;

   modeKnown := False;
   for m := Low(MESSAGE_MODES) to High(MESSAGE_MODES) do
      begin
      if MessageModeName(MESSAGE_MODES[m]) = aMode then
         begin
         aSlotMode := MESSAGE_MODES[m];
         modeKnown := True;
         end;
      end;

   keyKnown := False;
   for k := F1 to AltF12 do
      begin
      if (MemoryKeyId(k) <> '') and
         (MemoryKeyId(k) = aKeyId) then
         begin
         aKey := k;
         keyKnown := True;
         end;
      end;

   Result := modeKnown and keyKnown and ((aKind = 'CQ') or (aKind = 'EX'));
end;

function RestoreDigitalMessageBank(aRepository: TLogRepository): integer;
var
   rows: TObjectList;
   row: TLogStoredMessage;
   i: integer;
   key: AnsiChar;
   cqBank: boolean;
   mode: ModeType;
   known: boolean;
begin
   Result := 0;

   (* EMPTY FIRST: no contest default writes the Digital row, so whatever
     the last log opened in this session left there would otherwise stand. *)
   ClearMemoryRow(Digital);

   rows := TObjectList.Create(True);
   try
      aRepository.LoadMessagesOfMode(DIGITAL_MESSAGE_MODE, rows);

      (* THE SEEDING RULE (issue #460, NY4I 2026-12-12). A log with NO
        DIGITAL row has never had a Digital bank: digital sends read the CW
        bank until then, so the bank starts as a copy of it -- unlatched,
        because a copy is not an operator statement. The close capture
        writes those rows, and after that the log HAS Digital rows and is
        never seeded again, so a later CW edit does not leak into Digital.
        A log that already has one is restored as it stands. *)
      if rows.Count = 0 then
         begin
         SeedDigitalMemoriesFromCW;
         (* THE CONTEST'S OWN DIGITAL DEFAULTS OVER THE COPY (issue 464): the
           keys its DescribeDigitalMessages states, unlatched like the copy
           (a default is not an operator statement), so a later class change
           reaches an unedited row. *)
         ApplyContestDigitalMessages;
         if logger <> nil then
            begin
            logger.Info('[LogStore] the log has no digital message bank -- ' +
                        'seeded from the CW bank, then the contest''s digital ' +
                        'defaults (issues 460, 464)');
            end;
         Exit;
         end;

      for i := 0 to rows.Count - 1 do
         begin
         row := TLogStoredMessage(rows[i]);
         known := TryMessageRowSlot(row.Kind, row.Mode, row.KeyId, cqBank,
                                    mode, key) and
                  (mode = Digital);
         if not known then
            begin
            if logger <> nil then
               begin
               logger.Warn('[LogStore] a digital memory %s/%s/%s names nothing ' +
                           'this build knows -- not restored',
                           [row.Kind, row.Mode, row.KeyId]);
               end;
            Continue;
            end;

         (* AS THE LOG HOLDS IT; the latch only where the operator edited
           it, so an edited row is flagged edited again at the next close
           and a seeded default is not. *)
         if row.Kind = 'CQ' then
            begin
            SetCQMemoryString(Digital, key, row.Text);
            SetCQCaptionMemoryString(Digital, key, row.Caption);
            if row.Edited then
               begin
               NoteCQMemoryStatedByOperator(Digital, key);
               Inc(Result);
               end;
            end
         else
            begin
            SetEXMemoryString(Digital, key, row.Text);
            SetEXCaptionMemoryString(Digital, key, row.Caption);
            if row.Edited then
               begin
               NoteEXMemoryStatedByOperator(Digital, key);
               Inc(Result);
               end;
            end;
         end;
      (* THE CONTEST'S DIGITAL DEFAULTS, AFTER THE ROWS (issue 464): the
        writers skip every key just latched (edited=1), so an operator's text
        stands, and an unedited row -- a CW copy from before this, or an
        older default -- takes the class's current one. *)
      ApplyContestDigitalMessages;
   finally
      rows.Free;
   end;
end;

function RestoreEditedMessageMemories(aRepository: TLogRepository): integer;
var
   rows: TObjectList;
   row: TLogStoredMessage;
   i: integer;
   mode: ModeType;
   key: AnsiChar;
   cqBank: boolean;
   known: boolean;
begin
   Result := 0;
   rows := TObjectList.Create(True);
   try
      aRepository.LoadEditedMessages(rows);
      for i := 0 to rows.Count - 1 do
         begin
         row := TLogStoredMessage(rows[i]);

         (* THE DIGITAL ROWS ARE RestoreDigitalMessageBank'S, below: that
           bank is restored whole, edited rows and defaults alike. *)
         if row.Mode = DIGITAL_MESSAGE_MODE then
            begin
            Continue;
            end;

         (* THE ROW'S NAMES BACK TO THE PROGRAM'S -- the inverse of the
           capture's MessageModeName and KeyId, asked of the same two. *)
         known := TryMessageRowSlot(row.Kind, row.Mode, row.KeyId, cqBank,
                                    mode, key);
         if not known then
            begin
            if logger <> nil then
               begin
               logger.Warn('[LogStore] an edited memory %s/%s/%s names nothing ' +
                           'this build knows -- not restored',
                           [row.Kind, row.Mode, row.KeyId]);
               end;
            Continue;
            end;

         (* AS THE OPERATOR'S EDIT IS APPLIED: the text, the caption, and the
           latch -- which keeps it through a re-selection of this contest
           and flags it edited again at the next close. *)
         if row.Kind = 'CQ' then
            begin
            SetCQMemoryString(mode, key, row.Text);
            SetCQCaptionMemoryString(mode, key, row.Caption);
            NoteCQMemoryStatedByOperator(mode, key);
            end
         else
            begin
            SetEXMemoryString(mode, key, row.Text);
            SetEXCaptionMemoryString(mode, key, row.Caption);
            NoteEXMemoryStatedByOperator(mode, key);
            end;
         Inc(Result);
         end;
   finally
      rows.Free;
   end;

   (* LAST, so a seed copies the CW bank as the operator left it. *)
   Result := Result + RestoreDigitalMessageBank(aRepository);
end;

procedure CaptureContestColumnWidths(aRepository: TLogRepository);
var
   i: integer;
   entry: TColumnWidthEntry;
begin
   if (aRepository = nil) or (ContestColumnWidths = nil) then
      begin
      Exit;
      end;

   for i := 0 to ContestColumnWidths.EntryCount - 1 do
      begin
      entry := ContestColumnWidths.Entry(i);
      if not UnicodeSameText(entry.Grid, CONTEST_LOG_COLUMNS_NAME) then
         begin
         Continue;
         end;

      (* SOURCE 'contest' because the open reads only contest-scoped rows: a
        width recorded as 'station' would be written and never restored, which
        is worse than not writing it -- it looks saved. *)
      aRepository.SaveConfigValue(
         AnsiString(COLUMN_WIDTH_COMMAND_PREFIX + entry.Token),
         AnsiString(IntToStr(entry.Width96)),
         AnsiString('contest'));
      end;
end;

procedure CaptureConfiguration(const aWhy: string);
var
   i: integer;
   cmd: string;
   src: AnsiString;
   value: AnsiString;
   renderable: boolean;
   saved: integer;
   (* The contest-scoped settings that have left the array -- see below. *)
   names: TStringList;
   modelValue: string;
begin
   saved := 0;

   (* ONE WALK, OVER THE SETTINGS OBJECT -- 2026-09-14.

     TWO LOOPS STOOD HERE and they had to, because a setting was in one of two
     places: a CFGCA row, or the model. The first walked the array by index and
     the second walked Settings.CommandNames for the contest-scoped settings
     the array could no longer reach -- a hole that was silent for as long as
     it existed, because a contest-scoped group is deliberately excluded from
     settings/tr4w.json and so had nowhere else to persist.

     THE ARRAY IS GONE, so there is one place and one walk. Every rule the
     first loop applied is kept below; the skips it made for a nil crCommand
     and a csRem row have no subject any more.

     WHY THIS ROUTINE EXISTS AT ALL: the config table in the log is the
     contest's point-in-time record -- what the settings WERE while this log
     was written -- so reopening it next year scores it the way it was scored
     then. *)
   names := Settings.CommandNames;
   try
      for i := 0 to names.Count - 1 do
         begin
         cmd := string(names[i]);
         if cmd = '' then
            begin
            Continue;
            end;

         (* A CREDENTIAL IS NEVER CAPTURED -- 2026-10-29, and FIRST, ahead of
           every scope test, so no arm below can write one. This walk wrote
           HAMSCORE PASSWORD and SERVER PASSWORD into every log as 'station'
           rows, in the clear, in a file operators share. A password is the
           OS vault's. DeleteStoredSecrets, below, removes the rows an older
           build left. See uLogContestStatements. *)
         if Settings.CommandIsSecret(cmd) then
            begin
            Continue;
            end;

         (* CONTEST IS NOT CAPTURED. NY4I, 2026-09-03: "the config row has
           outlived its usefulness since we can store that in the .db file."

           The contest table holds contest_type, written once when the log is
           created and never recomputed. This row was a SECOND copy, rewritten
           on every clean exit from whatever the running program believed at
           the time -- so one bad session poisoned it permanently. That is not
           hypothetical: NY4I's log opened without a contest, exited cleanly,
           and this wrote CONTEST = DUMMY CONTEST into it. Every open
           afterwards read it back and refused it, and the log could never be
           used again while the contest table said CQ-WW-SSB the whole time.

           One of the two was a fact about the log, the other a fact about a
           session. Only one of them belongs in the file. *)
         if cmd = 'CONTEST' then
            begin
            Continue;
            end;

         (* A CONTEST-SCOPED SETTING IS CAPTURED BELOW, AND ONLY IF THE
           OPERATOR STATED IT -- 2026-10-01, docs/CONTEST_OWNERSHIP_DESIGN.md
           section 7.8. This walk wrote its current value unconditionally,
           which for the contest-rule settings is the constructor's 'NONE' /
           'UNKNOWN' (FoundContest sets the globals, not these properties) --
           so every log recorded defaults, not rules, and reread them as
           though they had been chosen. See uLogContestStatements. *)
         if Settings.CommandIsContestScoped(cmd) then
            begin
            Continue;
            end;

         (* A STATION FACT A CONTEST MAY OVERRIDE (MY STATE, MY ZONE, MY GRID
           ...) IS CAPTURED BELOW TOO -- design 7.12. Its row is the contest's
           override, as 'contest', while one is stated, and otherwise the
           station's value as 'station'. See CaptureStationFactRows. *)
         if Settings.CommandIsContestOverridable(cmd) then
            begin
            Continue;
            end;

         (* A CONTEST-SCOPED SETTING NEVER REACHES HERE -- it is skipped above
           and captured by CaptureContestStatements, always as 'contest' and
           only while stated. The 'or contest-scoped' arm that stood in this
           test is gone with it.

           MY CALL IS A CONTEST SETTING AND HAS TO BE NAMED AS ONE.
           CommandCameFromContestCFG says no for it, and not because it came
           from the station config: LogCfg SKIPS the "MY CALL" line while
           reading a .cfg when a callsign is already set, so
           NoteCommandFromContestCFG never fires and the row defaults to
           'station'. It is the ENTRY'S callsign -- which is why the contest
           row already stores it -- and without it here, a log opened with an
           empty .cfg halts on "No callsign specified" while its own callsign
           sits in the config table unread. *)
         (* AND A COUNTRY THE CONTEST STATED (issue 604): after a reopen no .cfg
           named it, and as 'station' it would not be applied again. *)
         if CommandCameFromContestCFG(cmd)
            or (cmd = 'MY CALL')
            or ((cmd = 'MY COUNTRY') and Settings.StationValueIsKept(cmd)) then
            begin
            src := AnsiString('contest');
            end
         else
            begin
            src := AnsiString('station');
            end;

         (* A COMMAND WHOSE VALUE CANNOT BE WRITTEN DOWN IS NOT CAPTURED.

           THIS HUNG THE PROGRAM, and headlessly it hung it forever. REMINDER
           was an ACTION, not a setting -- applying it called
           QuickEditResponse('Enter time for reminder') and waited for a human
           -- so it was captured with an empty value, re-applied on every
           open, and a batch /EXPORT sat at a prompt nobody could see.
           Measured on the golden corpus: general_qso aborted every run.

           THE RENDERER SAYS SO through aRenderable, which is the distinction
           that was missing: '' is a legitimate value for a string setting,
           so returning '' could not report the difference. *)
         value := AnsiString(CFGCommandValueAsString(cmd, renderable));
         if not renderable then
            begin
            Continue;
            end;

         GRepository.SaveConfigValue(AnsiString(cmd), value, src);
         Inc(saved);
         end;
   finally
      names.Free;
   end;

   (* THE CONTEST-SCOPED SETTINGS: written while stated, deleted otherwise,
     and the log marked as holding statements only. *)
   saved := saved + CaptureContestStatements(Settings, GRepository,
                                             CommandIsRetired);

   (* THE STATION FACTS: the contest's override while stated, else the
     station's value as a record. *)
   saved := saved + CaptureStationFactRows(Settings, GRepository);

   (* THE MAIN LOG'S COLUMN WIDTHS -- see CaptureContestColumnWidths. *)
   CaptureContestColumnWidths(GRepository);

   (* THE FUNCTION-KEY MEMORIES, flagged where the operator edited them. *)
   CaptureMessageMemories(GRepository);

   (* AND NO CREDENTIAL IS LEFT IN THE LOG, LAST, so it holds whatever wrote
     above: a secret row an older build captured is deleted here, inside this
     transaction, at the log's first clean close under this build. *)
   DeleteStoredSecrets(Settings, GRepository);

   GRepository.Commit;

   (* SAY HOW MANY, because this is the other half of the conversion an
     operator is shown.  A contest .cfg is read once and captured HERE, into
     the log -- so without a line the .cfg-to-database direction happens in
     total silence, and the only way to tell it worked was to restart and see
     whether the contest came back.

     ON CLOSE, so it lands at the end of the run rather than beside the
     tr4w.ini lines at the start.  That is where it belongs: the capture
     records what the session ENDED with, not what it read. *)
   if logger <> nil then
      begin
      logger.Info('[Convert] %d configuration row(s) %s', [saved, aWhy]);
      end;
end;

function LogStoreFileName: string;
begin
   (* The rule itself is uLogDatabase.LogDatabaseFileName -- it outlives this
     unit, which B5 deletes. *)
   Result := LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME));
end;

type
   TOldLogState = (
      olNothing,      (* no .TRW, an empty one, or a header with no records *)
      olHasRecords,   (* there is a contest to migrate *)
      olUnreadable    (* a file is there and this build cannot read it *)
   );

(* IS THERE A BINARY LOG TO MIGRATE?

  THREE ANSWERS, AND IT WAS TWO (2026-12-01). A yes/no said "no" for a .TRW the
  reader REFUSED as well as for one that was not there, so an older format or a
  damaged file got a new empty log beside it -- and once a log exists the .TRW
  is never read again. aReason is the reader's sentence for olUnreadable. *)
function OldLogState(out aReason: string): TOldLogState;
var
   reader: TLogBinaryReader;
begin
   aReason := '';
   Result := olNothing;
   if not FileExists(CharBufferText(TR4W_LOG_FILENAME)) then
      begin
      Exit;
      end;

   reader := TLogBinaryReader.Create(CharBufferText(TR4W_LOG_FILENAME));
   try
      if reader.Status = lbEmpty then
         begin
         Exit;
         end;
      if reader.Status <> lbOK then
         begin
         aReason := reader.Message;
         Result := olUnreadable;
         end
      else if reader.ExpectedRecords > 0 then
         begin
         Result := olHasRecords;
         end;
   finally
      reader.Free;
   end;
end;

(* A .TRW THAT CANNOT BE IMPORTED STANDS THE STORE DOWN: no log is made, and the
  operator is told which file and why. Not Disable's notice, which is about a
  write to a log that exists and says where that log is. *)
procedure StandDownForOldLog(const aReason: string);
begin
   FreeAndNil(GRepository);
   FreeAndNil(GDatabase);
   GDisabled := True;
   GDisabledReason := 'the old log was not imported: ' + aReason;
   if logger <> nil then
      begin
      logger.Error('[LogStore] the old log %s was not imported, and no log was ' +
                   'made: %s', [CharBufferText(TR4W_LOG_FILENAME), aReason]);
      end;
   if not tSilentExport then
      begin
      ShowFailureNotice(LclText(UnicodeFormat(SLogOldLogRefused,
                        [CharBufferText(TR4W_LOG_FILENAME), aReason])));
      end;
end;

(* True when the log is open and usable.

  aRebuilt is True on the one call that MIGRATED the log from a binary .TRW.
  It says what happened to the log, not what the caller should do about the
  write it is making: the .TRW is import-only, so it never holds a QSO this
  build logged, and every write proceeds as written. Read here (the migrated
  log is captured and declared as a new one) and logged by
  LogStoreUpdateQSOAtIndex.

  ~~aAppendPending~~ went 2026-10-17. It told the old drift check that the
  .TRW was one record ahead during an append -- because tAddQSOToLog wrote
  the .TRW first -- and both that write and the drift check were gone; the
  parameter was read by nothing. *)
(* WHAT THE MAIN CONNECTION ACTUALLY GOT (issue 351 (a), 2026-11-21): the
  journal mode, synchronous and the SQLite library, as READ BACK -- one Info
  line per open, and a Warn line per shortfall (uLogDatabase.
  LogDurabilityWarnings decides; this only logs). The main connection only:
  a secondary one (the WRL worker, a backup verifier, a peek) would repeat
  it. Also how the loaded library's version reaches a CI log or an
  operator's tr4w.log on Linux and macOS, where it is the system's. *)
procedure ReportLogDurability;
var
   warnings: TLogDurabilityWarnings;
   i: integer;
begin
   if (logger = nil) or (GDatabase = nil) then
      begin
      Exit;
      end;
   logger.Info('[LogStore] SQLite %s; journal_mode %s; synchronous %d%s',
               [GDatabase.SQLiteVersion, GDatabase.JournalMode,
                GDatabase.Synchronous,
                BoolToStr(GDatabase.IsReadOnly, ' (read-only connection)', '')]);
   warnings := LogDurabilityWarnings(GDatabase.JournalMode, GDatabase.Synchronous,
                                     GDatabase.SQLiteVersion,
                                     GDatabase.IsReadOnly);
   for i := 0 to High(warnings) do
      begin
      logger.Warn('[LogStore] %s', [warnings[i]]);
      end;
end;

(* THE STARTUP WRITE CHECK FAILED ON THE DISK'S ACCOUNT (issue 351 (c)): open
  the log READ-ONLY instead of standing the store down -- see the call in
  EnsureOpen. Its integrity check has just passed on this same file; this
  adds the schema check (ReopenReadOnlyAtThisSchema). True when the log is
  now open read-only, with the cause recorded so LogStoreTryRecoverWrites
  can reopen it for writing and the status line says why. False (a raise
  caught, or an older schema) leaves the caller's refusal to stand the store
  down as before; GDatabase is then closed. *)
function ReopenReadOnlyAfterAStartupWriteFailure(const aDbName, aReport: string): boolean;
var
   failure: TLogWriteFailure;
   remedy: string;
begin
   Result := False;
   failure := GDatabase.WritableFailure;
   try
      if not ReopenReadOnlyAtThisSchema(aDbName) then
         begin
         GDatabase.Close;
         Exit;
         end;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] %s could not be opened read-only either: %s',
                         [aDbName, E.Message]);
            end;
         GDatabase.Close;
         Exit;
         end;
   end;

   GReadOnly := True;
   GReadOnlyRefusalShown := True;
   if failure = lwfDiskFull then
      begin
      GReadOnlyCause := lrcDiskFull;
      remedy := UnicodeFormat(SLogReadOnlyFixDiskFull,
                              [LOG_DISK_FULL_FREE_MB, DiskFullPlace]);
      end
   else
      begin
      GReadOnlyCause := lrcWriteError;
      remedy := SLogReadOnlyFixWriteError;
      end;
   if logger <> nil then
      begin
      logger.Error('[LogStore] %s CANNOT BE WRITTEN AT STARTUP (%s): %s. Its ' +
                   'integrity check passed and it is at this schema, so it is ' +
                   'open READ-ONLY -- it can be viewed; NO QSO OR EDIT IS SAVED ' +
                   'until a save finds the disk takes writes again.',
                   [aDbName, ReadOnlyReasonText, aReport]);
      end;
   (* The same modal a write failure mid-contest shows, and the same once. *)
   if (not tSilentExport) and (not GWriteFailureNoticeShown) then
      begin
      GWriteFailureNoticeShown := True;
      ShowFailureNotice(LclText(UnicodeFormat(SLogNotSavedReadOnly,
         [ReadOnlyReasonText, remedy, aDbName])));
      end;
   Result := True;
end;

(* A NEW WRITE CONNECTION, SWAPPED IN ONLY WHEN IT CAN WRITE. Two callers in
  LogStoreTryRecoverWrites:

    - a log opened read-only because the disk refused the startup write
      check (issue 351 (c)) has a read-only CONNECTION, so the probe cannot
      write through it;
    - a connection whose drive went away and came back (issue 311) is dead
      for good, so the probe fails through it for ever.

  This opens a NEW write connection beside it -- directly, not through OpenExistingLog, so no
  locked-log dialog appears mid-contest -- and asks CheckWritable. Only when
  that passes are the old repository and connection freed and a new
  repository made on the new one; on any failure the new connection is
  freed and the log stays read-only as it was. True when it swapped.

  Nothing outside this unit keeps the repository or its statements:
  uLogSource asks LogStoreRepository on every call. *)
function ReopenForWriting: boolean;
var
   fresh: TLogDatabase;
   writable: TIntegrityResult;
   dbName: string;
begin
   Result := False;
   dbName := GDatabase.FileName;
   fresh := TLogDatabase.Create;
   try
      fresh.BusyTimeoutMs := GDatabase.BusyTimeoutMs;
      fresh.Open(dbName);
      writable := fresh.CheckWritable;
      if not writable.Ok then
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] the log still cannot be written: %s',
                        [writable.Report]);
            end;
         FreeAndNil(fresh);
         Exit;
         end;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] reopening the log for writing failed: %s -- %s ' +
                        '(SQLite code %d)',
                        [E.ClassName, E.Message, SQLiteErrorCode(E)]);
            end;
         FreeAndNil(fresh);
         Exit;
         end;
   end;

   (* THE OLD CONNECTION MAY BE DEAD, and closing it can raise (issue 311):
     that must not stop the swap, or the store would hold neither connection.
     FreeAndNil clears the variable before it frees, so each is nil whatever
     happens; what a dead handle could not release is logged. *)
   try
      FreeAndNil(GRepository);
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] releasing the old repository raised: %s', [E.Message]);
            end;
         end;
   end;
   try
      FreeAndNil(GDatabase);
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] closing the old connection raised: %s', [E.Message]);
            end;
         end;
   end;
   GDatabase := fresh;
   GRepository := TLogRepository.Create(GDatabase);
   ReportLogDurability;
   if logger <> nil then
      begin
      logger.Info('[LogStore] reconnected to %s: a new connection can write it',
                  [dbName]);
      end;
   Result := True;
end;

(* A NEW CONTEST TAKES THE STATION'S HEADER DEFAULTS AS ITS OWN (issue 327), so
  a default edited later does not change it.  Only a value the station has: a
  blank one stays unrecorded and follows the station until the contest states
  it.  A log that already existed, or was migrated from a binary one, is given
  nothing and exports as it always did.  Then the log's values are read, which
  is the whole of this for every other open. *)
procedure OpenContestHeader(aLogIsNew: boolean);
var
   rows: TStringList;
   tag: CabrilloTags;
   value: string;
   seeded: boolean;
begin
   rows := TStringList.Create;
   try
      if aLogIsNew and (not tSilentExport) then
         begin
         seeded := False;
         for tag := Low(CabrilloTags) to High(CabrilloTags) do
            begin
            if not CabrilloTagsArray[tag].ctrSave then
               begin
               Continue;
               end;
            value := HeaderValue(CABRILLOSECTION, CabrilloTagsArray[tag].ctrTag);
            if value <> '' then
               begin
               GRepository.SaveCabrilloHeaderValue(CabrilloTagsArray[tag].ctrTag, value);
               seeded := True;
               end;
            end;
         if seeded then
            begin
            GRepository.Commit;
            if logger <> nil then
               begin
               logger.Info('[LogStore] copied the station''s Cabrillo header ' +
                           'defaults into the new log');
               end;
            end;
         end;
      GRepository.LoadCabrilloHeader(rows);
      SetContestHeader(rows);
   finally
      rows.Free;
   end;
end;

function EnsureOpen(out aRebuilt: boolean): boolean;
var
   dbName: string;
   trwCount: Int64;
   expected: Int64;
   (* True only on the open that CREATED this log -- see the capture below. *)
   isNewLog: boolean;
   res: TLogImportResult;
   integrity: TIntegrityResult;
   writable: TIntegrityResult;
   damaged: Exception;
   (* What the .TRW is, and why it could not be read or imported. *)
   oldLog: TOldLogState;
   oldLogProblem: string;

   (* Returns False rather than raising: the caller is a try/except that would
     only disable the shadow anyway, and raising here meant constructing an
     Exception from a UnicodeString, which narrows. *)
   function RebuildFromBinary(const aWhy: string): boolean;
   begin
      if logger <> nil then
         begin
         logger.Info('[LogStore] building %s from the binary log (%s)',
                     [dbName, aWhy]);
         end;
      FreeAndNil(GRepository);
      FreeAndNil(GDatabase);
      if FileExists(dbName) then
         begin
         DeleteFile(dbName);
         end;
      res := ImportBinaryLog(CharBufferText(TR4W_LOG_FILENAME), dbName, nil,
                             UTF8Encode(Settings.My.Call));

      (* AN EARLIER MIGRATION DIED PART WAY, AND THIS ONE STARTED AGAIN.
        ImportBinaryLog builds under a staged name and publishes by rename, so
        a crash mid-import leaves that staged file and no log -- which is why
        we are here at all -- and it has just been discarded. Nothing is lost:
        the .TRW it came from is what is being imported again.

        AT ERROR LEVEL, ON PURPOSE. It is a recovery rather than a failure,
        but it is the one trace an operator has that a previous session ended
        badly, and DEBUG LOG LEVEL = ERROR must not hide it. *)
      if (res.DiscardedStaged <> '') and (logger <> nil) then
         begin
         logger.Error('[LogStore] RECOVERED FROM AN INTERRUPTED MIGRATION: ' +
                      'discarded the unfinished import %s and migrated %s ' +
                      'again from the start', [res.DiscardedStaged, dbName]);
         end;

      Result := res.Ok;
      (* What an import that succeeded has to say about the file. *)
      if Result and (res.Message <> '') and (logger <> nil) then
         begin
         logger.Warn('[LogStore] the old log was imported: %s', [res.Message]);
         end;
      if not Result then
         begin
         oldLogProblem := res.Message;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not build the log: %s', [res.Message]);
            end;
         end;
   end;

begin
   aRebuilt := False;
   Result := LogStoreIsUsable;
   if Result or GDisabled then
      begin
      Exit;
      end;

   GTriedToOpen := True;
   isNewLog := False;
   try
      dbName := LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME));

      (* THE DATABASE IS THE LOG. IT IS NOT DERIVED FROM ANYTHING.

         Until B5 this opened the .TRW alongside, compared record counts, and
         reconciled -- rebuilding the database when the counts disagreed, or
         moving it aside when the binary log had shrunk. All of that existed
         because there were TWO LIVE STORES and something had to decide which
         was right on every open.

         There is one now, so there is nothing to decide. The drift check, the
         orphan rename and the count comparison are gone, and with them a whole
         class of failure: they could not tell "the .TRW was lost" from "the log
         was reset", and either answer destroyed or resurrected a contest.

         WHAT REMAINS IS MIGRATION, WHICH IS A DIFFERENT THING. A one-time
         import when the database does not exist and a binary log does. It runs
         ONCE, when an operator opens a 4.x or pre-B5 contest for the first
         time, and never again -- because after it the database exists. That is
         not reconciliation; nothing is being kept in step. *)
      GDatabase := TLogDatabase.Create;
      ApplyStoreBusyTimeout;

      oldLog := olNothing;
      oldLogProblem := '';
      if not FileExists(dbName) then
         begin
         oldLog := OldLogState(oldLogProblem);
         end;

      if oldLog = olUnreadable then
         begin
         StandDownForOldLog(oldLogProblem);
         Result := False;
         Exit;
         end;

      if FileExists(dbName) then
         begin
         (* Probed first, and the operator asked if it is locked: Retry,
           Read-only, or Quit (2026-10-31). *)
         OpenExistingLog(dbName);
         end
      else if oldLog = olHasRecords then
         begin
         (* AN EXISTING CONTEST, OPENED BY THIS BUILD FOR THE FIRST TIME.
            Migrate it rather than presenting the operator with an empty log
            beside a .TRW full of their QSOs. Once -- after this the database
            exists and the binary log is never consulted again. *)
         FreeAndNil(GDatabase);
         if not RebuildFromBinary('migrating an existing binary log') then
            begin
            StandDownForOldLog(oldLogProblem);
            Result := False;
            Exit;
            end;
         aRebuilt := True;
         GDatabase := TLogDatabase.Create;
         ApplyStoreBusyTimeout;
         GDatabase.Open(dbName);
         end
      else
         begin
         (* A NEW CONTEST. CreateNew, not Open: Open REFUSES a missing file on
            purpose -- "an empty log that opens cleanly hides the real mistake"
            -- and that refusal is right for every other caller. Creating one
            is a decision, and this is the one place entitled to make it. *)
         GDatabase.CreateNew(dbName);
         isNewLog := True;
         end;

      (* WHICH FILE IS THIS LOG? NY4I asked for it, 2026-09-02: "The log should
        show the name of the database file. If not, it should."

        IT IS THE FIRST QUESTION EVERY REPORT NEEDS and nothing answered it.
        Diagnosing an edit that would not stick meant working out the path from
        the contest name; if a write and a read ever land on different files,
        this line is what shows it. Logged ONCE per open, not per statement. *)
      if logger <> nil then
         begin
         logger.Info('[LogStore] log database: %s', [dbName]);
         end;
      ReportLogDurability;

      (* LOOK AT IT BEFORE WRITING TO IT.

        CheckIntegrity was implemented and had NO CALLER anywhere in the
        program (Codex review, 2026-09-11) -- so the one moment it exists for,
        opening a log after a crash or a bad shutdown, went unchecked and the
        next QSO was appended to whatever was there.

        A CHECK CANNOT REPAIR ANYTHING. What it can do is decide, once, that
        this log is not fit to be written to, while the damage is still as
        small as it is ever going to be. Appending to a damaged database makes
        recovery harder, and the operator finds out at the end of the contest.

        SO A FAILURE DISABLES THE STORE, which is fail-closed: with the return
        value of LogStoreAppendQSO now honoured, that means the program refuses
        to acknowledge QSOs rather than quietly adding them to a broken file.
        That is a hard stop mid-contest and it is the correct one -- the
        alternative is an operator logging into rubble for six hours.

        THE COST IS ONE CHECK PER OPEN, not per QSO: integrity_check walks the
        pages and foreign_key_check walks the references, both at startup on a
        file that is a few megabytes at the end of a large contest. *)
      integrity := GDatabase.CheckIntegrity;
      if not integrity.Ok then
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] %s FAILED its integrity check: %s',
                         [dbName, integrity.Report]);
            end;
         (* OWNED HERE. Disable's parameter is normally the ACTIVE exception,
           which the runtime owns and frees; this one is manufactured to carry
           a sentence, so it is freed on the way out. *)
         damaged := Exception.Create(AnsiString(
            'The contest log failed its integrity check. It has NOT been '
            + 'written to. Restore the most recent backup. Details are in '
            + 'tr4w.log.'));
         try
            Disable('checking the log on open', damaged);
         finally
            damaged.Free;
         end;

         Result := False;
         Exit;
         end;

      (* AND CAN IT BE WRITTEN TO?  The integrity check above says the file is
        not damaged; it says nothing about whether the next QSO can land in it.

        NY4I, 2026-09-17: *"ensuring the database is writable isn't a bad
        idea."*  SQLite opens a read-only file without complaint and fails only
        on the first write -- which in a contest is the first contact, at the
        worst possible moment.  Asking now costs one inert header write, and
        answers it while nothing has been lost.

        FAIL CLOSED, exactly as the integrity check does.  Warning and
        continuing would be the silent downgrade this tree keeps deleting: the
        operator would log a contest into a file that cannot accept it, and
        find out at the end. *)
      (* NOT ASKED OF A LOG THE OPERATOR CHOSE TO OPEN READ-ONLY: it is
        locked, and its connection cannot write by construction. *)
      writable.Ok := True;
      writable.Report := '';
      if not GReadOnly then
         begin
         writable := GDatabase.CheckWritable;
         end;
      (* A DISK THAT WILL NOT TAKE A WRITE AT STARTUP (issue 351 (c),
        2026-11-21): the refusal stands -- nothing is written -- but a log
        that just PASSED its integrity check and is AT THIS SCHEMA is opened
        READ-ONLY instead of standing the store down, exactly as a disk that
        fills mid-contest leaves it. So the log loads and can be viewed, and
        the next save tries the disk again (LogStoreTryRecoverWrites reopens
        it for writing). Not for a log this open created or migrated: that
        one has writes still to make below. *)
      if (not writable.Ok)                          and
         (GDatabase.WritableFailure <> lwfNone)     and
         (not isNewLog) and (not aRebuilt)          and
         ReopenReadOnlyAfterAStartupWriteFailure(dbName, writable.Report) then
         begin
         writable.Ok := True;
         end;
      if not writable.Ok then
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] %s IS NOT WRITABLE: %s',
                         [dbName, writable.Report]);
            end;
         (* Owned here, like the integrity one a few lines up: manufactured to
           carry a sentence, so it is freed on the way out. *)
         damaged := Exception.Create(AnsiString(
            'The contest log cannot be written to. It has NOT been changed. '
            + writable.Report + ' Details are in tr4w.log.'));
         try
            Disable('checking that the log is writable', damaged);
         finally
            damaged.Free;
         end;

         Result := False;
         Exit;
         end;

      GRepository := TLogRepository.Create(GDatabase);

      (* No earlier log's header values may answer for this one, the entry
        declaration below included. *)
      ClearContestHeader;

      (* ~~GRepository.SetEntryDeclaration(ReadEntryDeclaration)~~ stood here
        and ran on EVERY open -- see the entry declaration below the contest
        stamp, which is where it runs now, and only for a new log. *)

      (* THE CONFIGURATION IS CAPTURED WHEN THE LOG IS MADE, AND ONLY THEN.

         E1 refreshed it on every open, which was right while nothing read it
         back. It is exactly wrong now that something does: the stored
         configuration IS the contest's configuration, so overwriting it at
         open with whatever the .cfg happens to say would hand authority back
         to the file this work exists to retire -- and would silently discard
         anything the operator had changed.

         A MIGRATED LOG COUNTS AS NEW, and must: it has just been built from a
         binary log that carried no configuration at all, so the .cfg read at
         startup is the only description of that contest in existence. Skipping
         the capture there would leave it with none.

         Changes made DURING a contest are written back at LogStoreClose --
         see there, and see the limitation it states. *)
      if isNewLog or aRebuilt then
         begin
         (* THE REASON IS PART OF THE LINE, because this call and the one at
           close look identical in a log and mean opposite things. THIS one is
           the CONVERSION -- it happens once, when the database is created,
           and it is what carries a contest .cfg into the log. *)
         CaptureConfiguration('captured from the contest .cfg as the log was created');
         end;

      (* AND THE CONTEST ITSELF, WHICH NOTHING WROTE.

        THIS IS WHY EVERY US CALLSIGN CAME UP DX ON A CONTEST CREATED BY THE
        NEW CONTEST DIALOG. SetContest had exactly two callers -- the binary
        import, and the QSO append -- so a log made by the dialog carried no
        contest row until its FIRST QSO was logged. Reopening it before then
        left GRepository.LogContest = DUMMYCONTEST, LogStoreApplyContestConfig
        skipped its "apply the contest first" arm, FoundContest never ran, the
        domestic country list stayed empty, and DomesticCountryCall answers
        "not domestic" for an empty list -- which MEANS DX.

        AND IT COULD NOT HEAL ITSELF, because the one thing that would have
        written the row is logging a QSO, which is the thing a contest with no
        contest cannot do. NY4I, Linux Mint 2026-09-09: AF4O scored as DX in
        ARRL Field Day, on a log whose config table held 404 rows and whose
        contest table held none.

        THE CONFIG TABLE CANNOT COVER FOR IT. CaptureConfiguration SKIPS the
        CONTEST command deliberately -- see the note there -- because a
        captured row is a fact about a SESSION and one bad session poisoned it
        permanently. The contest row is a fact about the LOG. That division is
        right; what was missing is that nothing wrote the second one.

        WHY HERE. This is the one place entitled to decide a log is new, and it
        sits beside the capture that already runs on exactly the same
        condition -- "the configuration is captured when the log is made, and
        only then". The contest is part of that configuration in every sense
        except which table it lands in.

        THREE GUARDS, and each rules out a way of writing something false:

          isNewLog only -- NOT aRebuilt. An imported log was stamped by
          ImportBinaryLog from its first record, which is a fact about the
          file. The running program's Contest is a fact about this session and
          must not overwrite it.

          LogContest = DUMMYCONTEST -- belt and braces. If anything already
          answered, it stays.

          Contest <> DUMMYCONTEST -- the poisoning guard. A log opened with no
          contest must not have "no contest" written into it as though that
          were the answer. Better an empty row than a wrong one: an empty row
          is still fixable by the dialog. *)
      if isNewLog and
         (GRepository.LogContest = NoContest) and
         (Contest <> NoContest) then
         begin
         GRepository.SetContest(Contest);
         (* COMMITTED, AND THE FIRST VERSION WAS NOT.

           SetContest runs its INSERT and stops; every other caller commits
           afterwards as part of the larger thing it was doing, so the missing
           Commit here was invisible in the source and visible only in the
           file. Measured on the Mint box before this line existed: the log
           said "stamped the new log as contest ARRL-FD" and the contest table
           held no row -- the write sat in the write-ahead log and was rolled
           back when the process ended.

           A REPORT THAT NAMES A WRITE THAT DID NOT HAPPEN IS WORSE THAN NO
           REPORT, because the log becomes evidence for the wrong conclusion. *)
         GRepository.Commit;
         if logger <> nil then
            begin
            logger.Info('[LogStore] stamped the new log as contest %s',
                        [ContestId(Contest)]);
            end;
         end;

      (* THE ENTRY DECLARATION, ONCE: ON THE OPEN THAT MADE THE LOG -- Q61.

        It was written on every open, just after the repository was made, so
        a reopened log
        carried today's values instead of what the entry declared; and for a
        new log it ran BEFORE the contest stamp above, when there was no row
        for its UPDATE to land on. So it runs here, after the stamp, and the
        guard is the leaf's (RecordEntryDeclaration), where it is tested.

        A MIGRATED LOG COUNTS AS NEW, for the reason the configuration capture
        gives: a binary log carries no declaration, so this is the only one it
        will ever have. Its contest row was written by the import. *)
      if RecordEntryDeclaration(GRepository, isNewLog or aRebuilt,
                                ReadEntryDeclaration) then
         begin
         GRepository.Commit;
         if logger <> nil then
            begin
            logger.Info('[LogStore] recorded the entry declaration of the new log');
            end;
         end
      else if (isNewLog or aRebuilt) and (logger <> nil) then
         begin
         (* A NEW LOG OPENED WITH NO CONTEST has no contest row -- the stamp
           above refuses to write "no contest" -- so there is nowhere to put
           the declaration. Said, because the declaration is then simply
           absent from this log. *)
         logger.Info('[LogStore] the new log has no contest row yet, so its ' +
                     'entry declaration is not recorded');
         end;

      (* After the declaration, so it records what the station states. *)
      OpenContestHeader(isNewLog and (not aRebuilt));

      Result := True;
   except
      on E: Exception do
         begin
         (* A FAILED OPEN STANDS THE STORE DOWN, whatever the failure. The
           repository may exist already (the contest stamp and the entry
           declaration commit after it is made), and with it assigned
           Disable would treat this as a write to an open log -- leaving a
           store that answers "usable" behind an open that answered False.
           So it goes first. *)
         FreeAndNil(GRepository);
         Disable('opening the log', E);
         Result := False;
         end;
   end;
end;

function LogStoreClearAllQSOs: boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('clearing the log') then
         begin
         Exit;
         end;
      BeginMainWrite;
      GRepository.DeleteAllQSOs;
      GRepository.Commit;
      Result := True;
   except
      on E: Exception do
         begin
         (* Disabled rather than raised: failing to clear must not take the
           program down mid-contest, and Disable is how every other failure in
           this unit reports itself. The caller sees False. *)
         Disable('LogStoreClearAllQSOs', E);
         end;
   end;
end;

function LogStoreCheckIntegrity(out aReport: string): boolean;
var
   verdict: TIntegrityResult;
begin
   Result := False;
   aReport := '';

   if not LogStoreEnsureOpen then
      begin
      aReport := SLogCheckNotOpen;
      Exit;
      end;

   try
      verdict := GDatabase.CheckIntegrity;
   except
      (* A CHECK THAT RAISES HAS STILL ANSWERED THE QUESTION, and the answer
        is no. Swallowing it into a report rather than letting it out keeps
        a menu item from taking the program down. *)
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] the on-demand integrity check raised %s: %s',
                         [AnsiString(E.ClassName), AnsiString(E.Message)]);
            end;
         aReport := UnicodeFormat(SVerifyCheckNotCompleted, [E.Message]);
         Exit;
         end;
   end;

   Result := verdict.Ok;
   if Result then
      begin
      aReport := UnicodeFormat(SLogCheckIntegrityPassed, [LogStoreFileName]);
      end
   else
      begin
      if logger <> nil then
         begin
         logger.Error('[LogStore] on-demand integrity check FAILED: %s',
                      [AnsiString(verdict.Report)]);
         end;
      aReport := UnicodeFormat(SLogCheckIntegrityFailed, [LogStoreFileName]) +
                 sLineBreak + verdict.Report;
      end;
end;

type
   TQsoValueCheck = (qvcExchangeId, qvcOperator);

(* A VALUE EVERY QSO SHOULD HAVE: is there one without it? Reported, never
  repaired. *)
function CheckEveryQsoHas(aValue: TQsoValueCheck; out aReport: string): boolean;
const
   (* For tr4w.log, which stays in English. *)
   VALUE_NAME: array[TQsoValueCheck] of string = ('exchange id', 'operator');
   (* Enough to find them in the log window, not a listing. *)
   SAMPLE_SIZE = 5;
var
   missing: TQsosLackingValue;
   allText, missingText: string;
begin
   Result := False;
   aReport := '';

   if not LogStoreEnsureOpen then
      begin
      aReport := SLogCheckNotOpen;
      Exit;
      end;

   try
      if aValue = qvcOperator then
         begin
         missing := GRepository.QSOsWithoutOperator(SAMPLE_SIZE);
         allText := SLogCheckOperatorsAll;
         missingText := SLogCheckOperatorsMissing;
         end
      else
         begin
         missing := GRepository.QSOsWithoutExchangeId(SAMPLE_SIZE);
         allText := SLogCheckExchangeIdsAll;
         missingText := SLogCheckExchangeIdsMissing;
         end;
   except
      (* As the integrity check: a check that raises has answered, and the
        answer is no. *)
      on E: Exception do
         begin
         aReport := UnicodeFormat(SVerifyCheckNotCompleted, [E.Message]);
         Exit;
         end;
   end;

   if missing.Count = 0 then
      begin
      aReport := UnicodeFormat(allText, [LogStoreFileName]);
      Result := True;
      Exit;
      end;

   (* REPORTED, NOT REPAIRED. Minting exchange ids here would be the rescore's old
     behaviour moved to a menu item, and it is the minting that was ruled
     out: an id is an identity, and one invented now is not the one any
     other program knew this contact by. *)
   aReport := UnicodeFormat(missingText,
                            [missing.Count, LogStoreFileName, missing.Sample,
                             SMenuCorrectStationFacts]);
   if logger <> nil then
      begin
      (* The log stays in English whatever language the operator chose; the
        localized sentence is for the screen (aReport), not for support. *)
      logger.Warn('[LogStore] validity check: %d QSO(s) in %s have no %s, for example %s',
                  [missing.Count, LogStoreFileName, VALUE_NAME[aValue], missing.Sample]);
      end;
end;

function LogStoreCheckExchangeIds(out aReport: string): boolean;
begin
   Result := CheckEveryQsoHas(qvcExchangeId, aReport);
end;

function LogStoreCheckOperators(out aReport: string): boolean;
begin
   Result := CheckEveryQsoHas(qvcOperator, aReport);
end;

(* THE LIVE LOG, AS A BACKUP SOURCE. Everything else about a backup -- the
  staging, the verification, the .bak displacement, the publish-by-rename and
  every report sentence -- is TLogBackup's, in uLogBackup, where the unit tests
  hold it. This class only answers the two questions that need GDatabase. *)
type
   TLogStoreBackup = class(TLogBackup)
   protected
      function SourceIsReady: boolean; override;
      procedure SnapshotTo(const aStaged: string); override;
   end;

function TLogStoreBackup.SourceIsReady: boolean;
begin
   Result := LogStoreEnsureOpen;
end;

procedure TLogStoreBackup.SnapshotTo(const aStaged: string);
begin
   (* NO COMMIT AND NO BATCH REFUSAL HERE, and both were deliberate removals
     (2026-10-24).

     They existed because VACUUM INTO ran on the live connection, which
     refuses it inside a transaction -- and sqldb leaves one open after any
     fresh query prepares ("cannot VACUUM from within a transaction",
     measured 2026-10-23). Running it there also broke every kept statement
     on the connection; see TLogDatabase.SnapshotTo, which now takes the
     snapshot through a read-only connection of its own. That connection does
     not care what this one has open, so there is nothing to end.

     Committing would now be a write decided by a backup: every store entry
     point that writes commits before it returns, so the copy already holds
     everything acknowledged, and a backup has no business committing
     anything else. A batch never spans entry points, and if one were open
     the copy would hold the log as it was before it -- a consistent point in
     time, never half of one. *)
   GDatabase.SnapshotTo(aStaged);
end;

function LogStoreBackup(const aDestination: string; out aReport: string): boolean;
var
   backup: TLogStoreBackup;
begin
   backup := TLogStoreBackup.Create;
   try
      Result := backup.Run(aDestination, aReport);
   finally
      backup.Free;
   end;
end;

function LogStoreDatedBackupFileName(const aLogFile, aBackupDir, aInfix: string;
   aUTC: TDateTime): string;
begin
   (* The base is uLogBackup's one rule, shared with the periodic name:
     directory and .db removed, no suffix of either kind left to stack.

     '-' and a space are literals to FormatDateTime; only '/' and ':' are
     locale separators, and neither is used, so no FormatSettings is needed.
     'hh' is the 24-hour clock because the format names no am/pm. The cast
     widens digits only, so it loses nothing. *)
   Result := IncludeTrailingPathDelimiter(aBackupDir) + LogBackupBaseName(aLogFile) +
             aInfix +
             string(FormatDateTime('yyyy-mm-dd hhnnss', aUTC)) + 'Z.db';
end;

function LogStoreClearBackupFileName(const aLogFile, aBackupDir: string;
   aUTC: TDateTime): string;
begin
   Result := LogStoreDatedBackupFileName(aLogFile, aBackupDir,
                                         CLEAR_BACKUP_INFIX, aUTC);
end;

function LogStorePeriodicBackupFileName(const aLogFile, aBackupDir: string): string;
begin
   Result := IncludeTrailingPathDelimiter(aBackupDir) + LogBackupBaseName(aLogFile) +
             PERIODIC_BACKUP_SUFFIX + '.db';
end;

function LogStorePeriodicBackupPath(const aBackupDir: string): string;
begin
   Result := LogStorePeriodicBackupFileName(LogStoreFileName, aBackupDir);
end;

function LogStoreSecondsSincePeriodicBackup(const aBackupDir: string): Int64;
var
   stamp: TDateTime;
begin
   Result := -1;
   if not FileAge(LogStorePeriodicBackupPath(aBackupDir), stamp) then
      begin
      Exit;
      end;
   (* FileAge answers local time, and so does Now. *)
   Result := Trunc((Now - stamp) * SecsPerDay);
   if Result < 0 then
      begin
      Result := 0;
      end;
end;

(* LogStoreBackup to aPath in aBackupDir, refusing a folder that is not there
  -- the half both backup entry points share. *)
(* aFailure is the short reason (TLogBackup.Failure): bcfNone on a success. *)
function BackupIntoFolder(const aBackupDir, aPath: string; out aReport: string;
   out aFailure: TBackupCopyFailure): boolean;
var
   backup: TLogStoreBackup;
begin
   (* Asked before the snapshot so the operator reads WHY, rather than the
     SQLite error a VACUUM INTO a missing directory would give. *)
   if not DirectoryExists(aBackupDir) then
      begin
      aReport := BackupFolderMissingReport(aBackupDir);
      aFailure := bcfFolderMissing;
      Result := False;
      Exit;
      end;

   backup := TLogStoreBackup.Create;
   try
      Result := backup.Run(aPath, aReport);
      aFailure := backup.Failure;
   finally
      backup.Free;
   end;
end;

function LogStoreBackupBefore(const aInfix, aBackupDir: string;
   out aPath, aReport: string): boolean;
var
   failure: TBackupCopyFailure;
begin
   (* The name rule's input is the DATABASE's name, never TR4W_LOG_FILENAME
     itself: that names the .TRW, which is a relic nothing here touches. *)
   aPath := LogStoreDatedBackupFileName(LogStoreFileName, aBackupDir, aInfix,
                                        LocalTimeToUniversal(Now));
   Result := BackupIntoFolder(aBackupDir, aPath, aReport, failure);
   if not Result then
      begin
      (* The callers show the report, so it is the short sentence the periodic
        backup uses. The full one, which can quote SQL, is for the log. *)
      if logger <> nil then
         begin
         logger.Error('[LogStore] backup before a change failed: %s', [aReport]);
         end;
      aReport := BackupCopyFailedText(aBackupDir, failure);
      end;
end;

function LogStoreOldMemberNumberHome(aContest: TContestHandle): TOldMemberNumberHome;
var
   marconi: TContestHandle;
begin
   Result := omhNone;
   if aContest = ContestHandleOf(VC.CWOPS) then
      begin
      Result := omhCWTQth;
      end
   else if aContest = ContestHandleOf(VC.FOCMARATHON) then
      begin
      Result := omhFOCPower;
      end
   else if FindContestById(MCD_QSO_PARTY_CONTEST_ID, marconi) and
           (aContest = marconi) then
      begin
      Result := omhMarconiQth;
      end;
end;

(* THE ONE-TIME MOVE'S BACKUP (#486): the dated, verified backup Correct
  Station Facts takes, to the folder an upgrade's backup goes to
  (LogStoreUpgradeBackupFolder -- nil refuses, as it does for an upgrade).
  ' before correction ' because the move corrects where a value is stored;
  that infix is one LogBackupBaseName strips and the restore lists. Never
  raises. *)
function BackUpBeforeMovingMemberNumbers(out aPath, aReport: string): boolean;
var
   folder: string;
begin
   Result := False;
   aPath := '';
   if not Assigned(LogStoreUpgradeBackupFolder) then
      begin
      aReport := 'no backup folder was given to the log store ' +
                 '(uLogStore.LogStoreUpgradeBackupFolder is not assigned)';
      Exit;
      end;
   try
      (* BackupDir creates the folder and raises when it cannot. *)
      folder := LogStoreUpgradeBackupFolder();
      Result := LogStoreBackupBefore(CORRECTION_BACKUP_INFIX, folder, aPath, aReport);
   except
      on E: Exception do
         begin
         Result := False;
         aReport := E.Message;
         end;
   end;
end;

(* THE RECEIVED MEMBER NUMBER INTO ITS COLUMN, ONCE PER LOG (#486). See
  uLogMemberNumberMove. Called from LogStoreApplyContestConfigWith on a
  writable open, beside the schema backfills. Nothing for any contest but the
  three. A failed backup changes nothing and writes no mark: an Error line,
  the store stays usable, and the next writable open tries again. A database
  error raises to the caller's handler, which rolls back through Disable. *)
procedure MoveOldMemberNumbers;
var
   home: TOldMemberNumberHome;
   step: TOldMemberNumberMove;
begin
   home := LogStoreOldMemberNumberHome(GRepository.LogContest);
   if home = omhNone then
      begin
      Exit;
      end;
   BeginMainWrite;
   step := TOldMemberNumberMove.Create(GDatabase, home);
   try
      if step.Run(@BackUpBeforeMovingMemberNumbers) then
         begin
         if step.Wrote then
            begin
            GRepository.Commit;
            end;
         if (not step.AlreadyDone) and (logger <> nil) then
            begin
            logger.Info('[LogStore] %s', [step.Summary]);
            end;
         end
      else
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] member numbers NOT moved to rcvd_member_no ' +
                         '(log unchanged; tried again at the next open), because ' +
                         'no backup could be taken first: %s', [step.Report]);
            end;
         end;
   finally
      step.Free;
   end;
end;

function LogStoreBackupBeforeClear(const aBackupDir: string;
   out aPath, aReport: string): boolean;
begin
   Result := LogStoreBackupBefore(CLEAR_BACKUP_INFIX, aBackupDir, aPath, aReport);
end;

function LogStoreBackupBeforeCatchUp(const aBackupDir: string;
   out aPath, aReport: string): boolean;
begin
   Result := LogStoreBackupBefore(CATCHUP_BACKUP_INFIX, aBackupDir, aPath, aReport);
end;

function LogStoreRestoreLog(const aLogFile, aCandidate: string;
                            const aBackupDir: string;
                            const aDestinationDir: string;
                            const aReference: string): TLogRestoreResult;
var
   i: integer;
   folder: string;
   otherLog: string;
   kind: TRestoreBackupKind;
   previous: boolean;
   staged: boolean;
begin
   folder := ExtractFilePath(aCandidate);
   otherLog := '';
   if not (ClassifyRestoreName(aLogFile, ExtractFileName(aCandidate), kind, previous, staged) and
           (RestoreSameFolder(folder, aBackupDir) or
            RestoreSameFolder(folder, aDestinationDir))) then
      begin
      otherLog := RestoreIdentityProblemOfFiles(aLogFile, aCandidate, aReference);
      end;

   (* THE PRECONDITION, enforced before anything is touched. On Windows a
     rename of the open file would fail and leave it as it was; on Unix it
     would succeed under the open connection, which would then go on writing
     into the set-aside file. *)
   if (GDatabase <> nil) and
      RestoreSameFile(GDatabase.FileName, aLogFile) then
      begin
      Result := TLogRestoreResult.Create;
      Result.RestoredFrom := aCandidate;
      Result.Fail(UnicodeFormat('%s is open in this session, so it was not ' +
                                'restored. Close it first. The log was not changed.',
                                [aLogFile]));
      end
   else if PeriodicBackupInFlight then
      begin
      Result := TLogRestoreResult.Create;
      Result.RestoredFrom := aCandidate;
      Result.Fail('A periodic backup of the log is running, so nothing was ' +
                  'restored. Try again when it has finished. The log was not changed.');
      end
   else if otherLog <> '' then
      begin
      Result := TLogRestoreResult.Create;
      Result.RestoredFrom := aCandidate;
      Result.Fail(otherLog);
      end
   else
      begin
      Result := RestoreLogFromBackup(aLogFile, aCandidate, LocalTimeToUniversal(Now),
                                     nil, aBackupDir, aDestinationDir);
      end;

   if logger <> nil then
      begin
      for i := 0 to Result.Steps.Count - 1 do
         begin
         logger.Info('[LogRestore] %s', [Result.Steps[i]]);
         end;
      if Result.Ok then
         begin
         logger.Info('[LogRestore] %s', [Result.Reason]);
         end
      else
         begin
         logger.Error('[LogRestore] %s NOT restored from %s: %s',
                      [aLogFile, aCandidate, Result.Reason]);
         end;
      if Result.DeliveryMayDiffer then
         begin
         logger.Warn('[LogRestore] %s', [Result.DeliveryNotice]);
         end;
      end;
end;

function LogStoreBackupPeriodic(const aBackupDir: string;
   out aPath, aReport: string; out aFailure: TBackupCopyFailure): boolean;
begin
   aPath := LogStorePeriodicBackupPath(aBackupDir);
   Result := BackupIntoFolder(aBackupDir, aPath, aReport, aFailure);
end;

procedure LogStoreStampOperator(var aQso: ContestExchange);
var
   declared: AnsiString;
begin
   declared := '';
   if GRepository <> nil then
      begin
      declared := GRepository.DeclaredCall;
      end;
   aQso.ceOperator := CurrentOperator;
   FillBlankOperator(aQso, [LogStoreCurrentMyFacts.Call, declared]);
end;

(* OUR STATION, AS IT IS AT THIS MOMENT -- what a QSO being logged now
  records in its my_* columns (schema 3; NY4I 2026-10-18: "The QSO record
  should have all the MY_ values").

  THE VALUES SCORING SEES, read where scoring reads them: the contest's
  override if it stated one, else the station's (Settings.My.Resolved*, design
  7.12), and country, continent and MY CQ ZONE from the station context a
  contest class is handed (uContestFactory.StationInSettings). So a rescore
  that later reads the record sees what the live entry saw.

  my_state IS MY STATE, the place -- ADIF MY_STATE, the primary subdivision we
  are in -- NOT the session's SentMyState, which is what the exchange sends in
  that slot and for some contests is not a state at all (the Cup of the RF
  sends the grid there). What was sent is exchange_sent.

  my_county IS EMPTY, which here means UNKNOWN: there is no MY COUNTY setting
  yet (docs/F26_EXCHANGE_LAYOUTS.md, decision 2). It arrives with that setting.

  A PEER'S QSO IS MARKED ASSUMED (NY4I, ruling D). The V1 network packet
  carries none of this, so a QSO another station logged is stamped with THIS
  station's values -- usually the same site -- and my_source says so, so
  nothing reads them as that station's own. The computer id on the record is
  what tells the two apart; see uQsoMyFacts.QsoWasLoggedHere. *)
function LogStoreCurrentMyFacts: TQsoMyFacts;
var
   station: uContestBase.TStationContext;
   fact: TStationFact;
begin
   (* AS THE SETTINGS HAVE IT, like the callsign below: what a contest's rules
     are held to while the open log keeps its exchange is not where we are. *)
   station := uContestFactory.StationInSettings;

   Result := NotCapturedMyFacts;
   Result.Source := mfsLogged;

   (* UTF8Encode, as ReadEntryDeclaration: the settings are UTF-16 and the
     fields AnsiString; callsigns, grids and references are ASCII. *)
   Result.Call := UTF8Encode(Settings.My.Call);
   Result.County := '';
   (* EVERY STATION FACT KEPT AS TYPED -- MY STATE, SECTION, GRID, PARK, IOTA
     and, since schema 9, NAME, FD CLASS, CHECK, PREC, POSTAL CODE and FOC
     NUMBER -- the contest's override if it stated one, else the station's.
     The table says which; the three kept as SENT follow by name below. *)
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if STATION_FACT_IN_RECORD[fact].Keeping = sfkAsTyped then
         begin
         RecordStationFactAsTyped(Result, fact, Settings.My.Resolved(fact));
         end;
      end;
   (* THE CLUB MEMBER NUMBER, EXCEPT AS TYPED: only a number stated for THIS
     contest is recorded -- a number belongs to one club, and the station's
     everyday MY MEMBER NO must not be stored on another club's QSO. See
     uContestFactory.SessionMemberNoSent. *)
   Result.MemberNo := UTF8Encode(uContestFactory.SessionMemberNoSent);
   Result.Country := AnsiString(station.MyCountry);
   (* The stable two-letter token cty_continent stores, and only for a real
     continent -- see the guard on cty_continent in uLogRepository. *)
   if (station.MyContinent <> UnknownContinent) and
      (Ord(station.MyContinent) <= Ord(High(ContinentType))) then
      begin
      Result.Continent := AnsiString(ContinentTypeSA[station.MyContinent]);
      end;
   (* MY CQ ZONE -- never the licence year the European HF Championship and KVP
     send: that is MY LICENSE YEAR, a setting of its own (issue 298), and MY
     ZONE is a zone in every contest. See uContestFactory.SessionMyCQZone. *)
   Result.CQZone := uContestFactory.SessionMyCQZone(ContestIdentity(Contest));
   (* The session's ITU zone -- the ONE answer scoring and the export share
     (issue 222). 0 is unknown, and is stored as NULL. *)
   Result.ITUZone := uContestFactory.SessionMyITUZone;
   (* THE LICENCE YEAR THIS STATION SENDS, as the row stores it (issue 300):
     MY LICENSE YEAR read by the contest's kind -- none where the contest
     sends no year. *)
   Result.YearSentKnown := uContestFactory.SessionLicenseYearSent(
                              ContestIdentity(Contest), Result.YearSent);
   if not Result.YearSentKnown then
      begin
      Result.YearSent := 0;
      end;
   (* AN IN-STATE PARTY STATION SENDS ONE OF THE PARTY'S UNITS (log schema 13,
     NY4I 2026-11-20: "since I said I was in state", my_state is the host
     state). Its MY STATE as sent (ALB, KOH) becomes my_sent_unit, which the
     sent exchange reads; my_state the host state (NY, HI) and my_county the
     unit's ADIF county (NY,Albany). StationInHostState is THE in-host-area
     answer, decided from the resolved MY STATE by FoundContest; out of
     state, or in any other contest, nothing changes. *)
   if StationInHostState then
      begin
      ApplyPartyUnitToMyFacts(SentMyState, Result);
      end;
end;

(* The capture for a QSO being logged now: this station's values, and whether
  it was logged HERE or arrived from a multi-op peer (ruling D).

  THE SENT YEAR FOLLOWS uQsoMyFacts.SentYearSourceOf (issue 300): ours for a
  QSO logged here; for a PEER'S QSO the year THE PEER sent, which the
  protocol-4 packet carries (ContestExchange.YearSent / YearSentKnown) -- never
  ours (my_source 'assumed' would otherwise stamp this station's year on the
  peer's row). A packet that carries none (a record from a protocol-3 era
  SERVERLOG.TRW, a contest that sends no year) stores NONE. *)
function CaptureMyFactsNow(const aQso: ContestExchange): TQsoMyFacts;
begin
   Result := LogStoreCurrentMyFacts;
   (* A ROVER'S QSO WAS SENT FROM ITS OWN PLACE (issues 133 and 87, log
     schema 13): ceRoverQTH, the contest's own unit, is my_sent_unit; my_state
     the host state it lies in and my_county its ADIF county -- a real county,
     never a district (KOH -> 'HI,Hawaii', KIN -> 'NY,Kings'), by the rule
     the worked station's CNTY uses. It overrides the in-state station's
     home unit LogStoreCurrentMyFacts recorded. *)
   if aQso.ceRoverQTH <> '' then
      begin
      if not ApplyPartyUnitToMyFacts(string(aQso.ceRoverQTH), Result) then
         begin
         Result.County := AnsiString(RoverPlaceADIFCounty(string(aQso.ceRoverQTH)));
         end;
      end;
   if not QsoWasLoggedHere(aQso.ceComputerID, Settings.Computer.Id) then
      begin
      Result.Source := mfsAssumed;
      end;
   (* AND THE PLACES OUR CALL WAS SIGNED WITH (NY4I, 2026-11-20, ruling 6:
     the call is ASSEMBLED from its parts, never stripped). my_call stays the
     call SETTING as set (LogStoreCurrentMyFacts: VE3FRV/W2) -- ADIF's
     STATION_CALLSIGN; my_rover_places is every place of the operation
     (KIN/QUE), so the Cabrillo and on-air call is AssembledCall of the two
     (VE3FRV/W2/KIN/QUE) -- the call RovingCall keyed. Only for a QSO logged
     HERE while roving; a peer's row keeps this station's facts, marked
     assumed, as every peer row is. *)
   if (Result.Source = mfsLogged) and (aQso.ceRoverQTH <> '') and RoverState.Active then
      begin
      Result.RoverPlaces := UTF8Encode(RoverState.Joined('/'));
      end;
   case SentYearSourceOf(ContestReceivedYearKind(ContestIdentity(aQso.ceContest)) <> rykNone,
                         Result.Source) of
      sysThisStation:
         begin
         (* LogStoreCurrentMyFacts read it. *)
         end;
      sysPeer:
         begin
         SetFactsYearSent(Result, aQso.YearSentKnown, aQso.YearSent);
         end;
   else
      begin
      SetFactsYearSent(Result, False, 0);
      end;
   end;
end;

type
   (* THE DURABLE EXTERNAL-LOGGER CAPTURE, AS AppendBatch's PER-ROW HOOK: called
     after each leg's insert, inside the entry's transaction -- where the
     one-row append always called it, between its insert and its commit. A
     method because the hook is "of object"; one per attempt, freed by it. *)
   TLiveAppendDelivery = class(TObject)
   public
      procedure CaptureDelivery(aRowId: Int64);
   end;

procedure TLiveAppendDelivery.CaptureDelivery(aRowId: Int64);
begin
   if externalLogger <> nil then
      begin
      externalLogger.CaptureSavedQso(GDatabase, GRepository, aRowId, True);
      end;
end;

(* THE CALL OR CALLS AN APPEND IS ABOUT, for tr4w.log: one leg's call alone,
  exactly as the one-row append always logged it. *)
function LegsCallsText(const aLegs: array of ContestExchange): string;
begin
   Result := string(aLegs[0].Callsign);
   if Length(aLegs) > 1 then
      begin
      Result := Result + ' and ' + IntToStr(Length(aLegs) - 1) +
                ' more leg(s) of the same entry';
      end;
end;

procedure WriteLiveLegs(const aLegs: array of ContestExchange;
                        aBeforeCommit: TBatchStep;
                        out aFacts: TLiveQsoFacts;
                        out aRowIds: TLiveQsoRowIds); forward;

(* ONE ATTEMPT AT LogStoreAppendLiveQSOs (ONE AT LogStoreAppendQSO, which is
  its one-leg call). aBusy comes back True when the log was busy and this was
  not the last attempt: the attempt has been rolled back and may be run
  again, WHOLE. Every other failure goes to Disable as it always has (whose
  busy branch handles the last attempt's).

  IT WAS AppendQSOOnce, FOR ONE ROW, until plan commit 2 (2026-11-22). The
  steps are the same, per leg; the one insert and commit became
  TLogRepository.AppendBatch, which is the same begin, insert and commit for
  one row and ONE transaction for several. *)
function AppendLiveQSOsOnce(const aLegs: array of ContestExchange;
                            aBeforeCommit: TBatchStep;
                            aLastAttempt: boolean;
                            out aFacts: TLiveQsoFacts;
                            out aRowIds: TLiveQsoRowIds;
                            out aBusy: boolean): boolean;
var
   rebuilt: boolean;
begin
   (* FALSE UNTIL A COMMIT SAYS OTHERWISE. Every exit below that is not a
     completed commit leaves it here, which is the only default that cannot
     acknowledge a QSO nobody wrote. *)
   Result := False;
   aBusy := False;
   aFacts := nil;
   aRowIds := nil;

   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;

      if RefuseReadOnly('logging a QSO') then
         begin
         Exit;
         end;

      (* A CURRENT SNAPSHOT BEFORE THE FIRST WRITE -- see BeginMainWrite. *)
      BeginMainWrite;

      (* THE SEQUENTIAL CURSOR MAY BE OPEN, AND THAT IS ORDINARY: the Search
        Log window keeps it open between searches while the operator logs
        (uLogSearchForm.ReadLogFacets; pinned by LogSearchFilters). The
        one-row append wrote into the cursor's transaction and its COMMIT
        closed the cursor's dataset, which the reader reopens on its next
        rewind. The batch does the same thing one statement earlier -- it
        commits that (read-only) transaction as it begins -- so WriteLiveLegs
        passes aCursorMayClose. Refusing here (as the first version of plan
        commit 2 did) refused every QSO while Search Log was open.

        INSIDE ANOTHER BATCH IS REFUSED: BeginBatchUpdate would raise an
        uncoded error and Disable would stand the store down. A batch runs to
        completion on the main thread, so no caller is known to get here;
        this is the guard, not a path. Said in tr4w.log, the store stays
        open, the caller keeps the entry. *)
      if GRepository.InBatch then
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] NOT appending %s: a batch is open on the log, ' +
                         'and the append would end it. Refused; the log is ' +
                         'unchanged and stays open.',
                         [LegsCallsText(aLegs)]);
            end;
         Exit;
         end;

      (* AN APPEND ALWAYS INSERTS, WHETHER OR NOT THIS CALL MIGRATED THE LOG.

        ~~"if rebuilt then update the newest row and return True"~~ stood
        here until 2026-10-17, and its premise was B2's: tAddQSOToLog wrote
        the .TRW FIRST, so a migration triggered by this call had already
        imported the QSO being appended, and inserting it again would have
        duplicated it. Since B5 the .TRW is import-only -- tAddQSOToLog writes
        here and nowhere else -- so a migration imports only what was logged
        BEFORE this build, never the QSO in hand. The branch therefore
        OVERWROTE the newest imported QSO with this one and acknowledged a
        contact it had not stored. uTestLogStore drives that case (the append
        as the first thing to open the log) and pins the insert.

        The program never took the branch -- startup opens the log through
        LogStoreApplyContestConfig before anything is logged, so a migration
        happens there -- but the store's promise cannot rest on its caller
        having opened it first. *)

      WriteLiveLegs(aLegs, aBeforeCommit, aFacts, aRowIds);

      (* AND ONLY NOW. *)
      GLastAppendedMyFacts := aFacts[High(aFacts)];
      (* LastGuid is the last row the batch wrote: the entry's last leg. *)
      if (aLegs[High(aLegs)].ceRecordKind = rkQSO) and
         QsoWasLoggedHere(aLegs[High(aLegs)].ceComputerID, Settings.Computer.Id) then
         begin
         GLastLoggedGuid := GRepository.LastGuid;
         end;
      Result := True;
      LogStoreStartExternalDelivery;
   except
      on E: Exception do
         begin
         (* Nothing of a failed attempt is reported as written. *)
         aFacts := nil;
         aRowIds := nil;
         if SQLiteIsStaleSnapshot(E) and (not aLastAttempt) and
            ((GRepository = nil) or (not GRepository.InBatch)) then
            begin
            if logger <> nil then
               begin
               logger.Warn('[LogStore] the log was busy appending %s: %s -- trying again',
                           [LegsCallsText(aLegs), E.Message]);
               end;
            RollBackAfterBusy;
            aBusy := True;
            end
         else
            begin
            (* 'appending a QSO' for any number of legs: it is said to the
              operator in the busy and read-only notices, and one Enter is one
              QSO to him. *)
            Disable('appending a QSO', E);
            end;
         end;
   end;
end;

(* EVERY LEG CAPTURED AND WRITTEN, IN ONE TRANSACTION -- the body of
  AppendLiveQSOsOnce's attempt, after the log is open and writable. Raises
  on any failure; AppendBatch has then rolled the whole entry back. *)
procedure WriteLiveLegs(const aLegs: array of ContestExchange;
                        aBeforeCommit: TBatchStep;
                        out aFacts: TLiveQsoFacts;
                        out aRowIds: TLiveQsoRowIds);
var
   appends: TLogQsoAppends;
   delivery: TLiveAppendDelivery;
   hook: TQsoRowHook;
   facts: TQsoMyFacts;
   sent: AnsiString;
   failedIndex, i: integer;
begin
   aFacts := nil;
   aRowIds := nil;
   appends := TLogQsoAppends.Create;
   delivery := nil;
   try
      (* THE CONTEST comes from the records, as it always did: AppendBatch
        stamps the log with a leg's contest when the log carries another,
        before that leg's insert -- the one-row append's SetContest. *)

      (* WHAT WAS SENT, CAPTURED NOW -- this is TR4W-D12 issue #2 being fixed
        rather than worked around.

        The binary record has no field for the sent exchange, so today it is
        rebuilt from station globals at EXPORT time: correct a typo in MY NAME
        or move house, and every past QSO retroactively claims to have sent the
        new value. Two of the four corpus known-divergences are that defect.

        BuildSentExchangeText is the canonical builder already used for the UDP
        broadcast: the contest's own statement of what it sends (issue 577),
        over the station's values as they are now. Calling it here,
        at the moment of the QSO, records what actually went out -- including a
        stale grid if the operator changed one mid-contest, because that is
        what was sent. An event source records the event, not today's opinion
        of it. *)
      (* AND OUR STATION, CAPTURED NOW, for the same reason: the QSO records
        where we were, not where settings say we are when it is next read.

        ONLY A QSO HAS EITHER (log schema 3, stage 5). A note or a QTC record
        is not a contact: it has no station of ours and no exchange we sent,
        and stamping them put
        invented text into the log.

        PER LEG, AT THE MOMENT OF THE ATTEMPT: a busy retry captures again,
        as the one-row append always did. *)
      for i := 0 to High(aLegs) do
         begin
         facts := NotCapturedMyFacts;
         sent := '';
         if aLegs[i].ceRecordKind = rkQSO then
            begin
            facts := CaptureMyFactsNow(aLegs[i]);

         (* A PEER'S QSO SENT WHAT THE PEER SENT, AND THE V1 PACKET DOES NOT
           SAY WHAT THAT WAS (D4, stage 5). The serial is in the record, and
           is stored as serial_sent; the rest of the sent exchange is the
           peer's station, which never crosses the wire. Building it from
           THIS station's values would invent the peer's text, so a peer's
           QSO stores none: unknown, not ours. Its station is still stamped
           with ours, MARKED assumed (ruling D) -- the export rebuilds its
           sent columns from that and from the record, and never reads an
           assumed row's exchange_sent. *)
            if facts.Source = mfsLogged then
               begin
               sent := AnsiString(BuildSentExchangeText(aLegs[i]));
               end;
            end;
         appends.Add(aLegs[i], facts, sent);
         end;

      (* The durable delivery capture, inside the transaction, per row --
        only when there is an external logger, as before. *)
      hook := nil;
      if externalLogger <> nil then
         begin
         delivery := TLiveAppendDelivery.Create;
         hook := delivery.CaptureDelivery;
         end;

      (* The same grouping rule the importer uses -- a county line logged
        live must relate its rows exactly as an imported one does -- and
        inside ONE transaction the later legs find the earlier ones.

        ONE COMMIT FOR THE ENTRY, not one per QSO (NY4I, 2026-11-21: one
        Enter is one transaction, all legs or none -- which reverses the
        "a county line commits per QSO" decision of section 9b). An operator
        who loses power loses at most the entry in progress. The commit is
        the contact. *)
      GRepository.AppendBatch(appends, failedIndex, aRowIds, hook, True,
                              aBeforeCommit);

      SetLength(aFacts, appends.Count);
      for i := 0 to appends.Count - 1 do
         begin
         aFacts[i] := appends.MyFacts(i);
         end;
   finally
      delivery.Free;
      appends.Free;
   end;
end;

(* TRIED AGAIN, WHOLE, IF THE LOG IS BUSY (2026-10-31). In WAL mode a busy
  failure comes before the transaction's first write, so an attempt is rolled
  back with nothing lost and run again from the top -- SetNextMyFacts and
  SetNextSentExchange included, which a save clears. After the last attempt
  the QSO is REFUSED, never lost: it stays in the entry fields, the caller
  shows "QSO NOT LOGGED" and beeps, and Disable's busy branch tells the
  operator and keeps the store open for the next one.

  AN ENTRY OF SEVERAL LEGS IS RETRIED WHOLE, NEVER HALF (plan commit 2): every
  attempt is the whole batch, captured again, and a busy failure rolls back
  every leg the attempt had written. *)
function AppendLiveRecords(const aLegs: array of ContestExchange;
                           aBeforeCommit: TBatchStep;
                           out aFacts: TLiveQsoFacts;
                           out aRowIds: TLiveQsoRowIds): boolean; forward;

function LogStoreAppendLiveQSOs(const aLegs: array of ContestExchange;
                                out aFacts: TLiveQsoFacts;
                                out aRowIds: TLiveQsoRowIds): boolean;
begin
   Result := AppendLiveRecords(aLegs, nil, aFacts, aRowIds);
end;

(* THE LIVE APPEND, with aBeforeCommit (nil for none) run inside the same
  transaction after the last row: LogStoreAppendLiveQSOs and the WAE QTC
  series (LogStoreAppendQTCSeries) are this one path. A busy retry runs the
  step again, inside the new attempt. *)
function AppendLiveRecords(const aLegs: array of ContestExchange;
                           aBeforeCommit: TBatchStep;
                           out aFacts: TLiveQsoFacts;
                           out aRowIds: TLiveQsoRowIds): boolean;
var
   attempt, i: integer;
   busy: boolean;
   (* ONE RECORD AT A TIME, stamped as LogStoreAppendQSO always stamped it
     (uTestAutomaticXQSO reads this file for that call), then kept. *)
   stamped: ContestExchange;
   legs: array of ContestExchange;
begin
   Result := False;
   aFacts := nil;
   aRowIds := nil;
   if Length(aLegs) = 0 then
      begin
      if logger <> nil then
         begin
         logger.Error('[LogStore] an entry with no QSO in it was handed to the log; nothing written');
         end;
      Exit;
      end;

   (* EVERY NEW ROW CARRIES ITS CONTEST'S RULE AS IT STANDS NOW -- log schema
     10. An append IS the moment a QSO is logged, whoever calls: LogContact
     (which stamped already, to score with it -- the same answer again), a
     peer's note or QTC record, the contest matrix. One place, so no path
     that appends can leave the stored value unset. Stamped on copies: the
     caller's legs are its own. *)
   SetLength(legs, Length(aLegs));
   for i := 0 to High(aLegs) do
      begin
      stamped := aLegs[i];
      StampOffContest(stamped);
      legs[i] := stamped;
      end;

   for attempt := 1 to LOG_WRITE_ATTEMPTS do
      begin
      Result := AppendLiveQSOsOnce(legs, aBeforeCommit,
                                   attempt = LOG_WRITE_ATTEMPTS,
                                   aFacts, aRowIds, busy);
      if Result or (not busy) then
         begin
         Exit;
         end;
      end;
end;

(* ONE QSO IS AN ENTRY OF ONE LEG -- so there is ONE live append path (plan
  commit 2). For one row it writes what it always wrote: the same stamp, the
  same capture, the same insert, the same commit, the same delivery rows and
  the same messages. *)
function LogStoreAppendQSO(const aQso: ContestExchange): boolean;
var
   facts: TLiveQsoFacts;
   rowIds: TLiveQsoRowIds;
begin
   Result := LogStoreAppendLiveQSOs([aQso], facts, rowIds);
end;

function LogStoreLastAppendedMyFacts: TQsoMyFacts;
begin
   Result := GLastAppendedMyFacts;
end;

function LogStoreReadLastLoggedQSO(out aQso: ContestExchange): TLastLoggedQso;
var
   rebuilt: boolean;
begin
   aQso.Clear;
   if GLastLoggedGuid = '' then
      begin
      Result := llqNone;
      Exit;
      end;

   Result := llqUnreadable;
   try
      if GDisabled or (not EnsureOpen(rebuilt)) then
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the last contact logged (%s): ' +
                         'the log is not open', [GLastLoggedGuid]);
            end;
         Exit;
         end;

      if GRepository.LoadQSOByGuid(GLastLoggedGuid, aQso) and
         (not aQso.ceQSO_Deleted) then
         begin
         Result := llqRead;
         end
      else
         begin
         aQso.Clear;
         Result := llqDeleted;
         end;
   except
      on E: Exception do
         begin
         aQso.Clear;
         Result := llqUnreadable;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the last contact logged (%s): %s',
                         [GLastLoggedGuid, E.Message]);
            end;
         end;
   end;
end;

(* AN UPDATE THAT CHANGED NO ROW SAVED NOTHING, and is not committed as if it
  had (issue 349). Its statement began a transaction -- ExecuteKeptWrite does,
  and SQLite takes the write lock for an UPDATE whether or not a row matches
  -- so it is rolled back here rather than left holding the lock until the
  next write commits it. RollBackAfterBusy is the store's one rollback that
  never raises. Said in tr4w.log; the caller says it to the operator. *)
procedure AbandonUnchangedUpdate(const aWhat: string; aRowId: Int64);
begin
   RollBackAfterBusy;
   if logger <> nil then
      begin
      logger.Warn('[LogStore] %s: row %d was NOT changed (no such row) -- ' +
                  'rolled back, NOT saved', [aWhat, aRowId]);
      end;
end;

(* AN OPERATOR'S CHANGE TO A LOGGED QSO IS OWED TO THE MULTI-OP SERVER, and the
  store says so (issue 386 step 3): the record written is aQso with
  server_dirty set, so no caller can forget it. The flag is cleared when the
  server confirms the edit (uNet.SettleServerProgress); with
  no link the row stays owed and the resend takes it.

  ONLY THE OPERATOR'S ENTRIES: LogStoreUpdateQSOAtIndex (Edit QSO) and
  LogStoreUpdateNewestQSO (Alt-Y). The others must NOT mark the row: the
  rescore batch (LogStoreUpdateQSOsByRowId) writes back what it read, a
  peer's edit (LogStoreUpdateQSOBySessionIds) came FROM the network, and a
  catch-up append is stamped sent and clean (uNetCatchUp). The QTC mark
  (LogStoreMarkSentInQTC) and the station correction (the repository's
  ApplyStationValueCorrection, which keeps a peer's row as it was) set it in
  their own writes. *)
function OwedToTheServer(const aQso: ContestExchange): ContestExchange;
begin
   Result := aQso;
   Result.ceNeedSendToServerAE := True;
end;

function LogStoreUpdateNewestQSO(const aQso: ContestExchange): boolean;
var
   rowId: Int64;
   rebuilt: boolean;
begin
   (* FALSE UNTIL A COMMIT SAYS OTHERWISE -- AppendLiveQSOsOnce's rule. *)
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('rewriting the newest QSO') then
         begin
         Exit;
         end;
      BeginMainWrite;

      (* ~~"if rebuilt then Exit"~~ stood here until 2026-10-17, on the
        reasoning that the caller had already written this rewrite to the
        binary log and the migration had just re-read it. No caller writes the
        .TRW any more, so the exit DROPPED the rewrite -- an Alt-Y delete, a
        QTC mark, a network update. The rewrite proceeds onto the row the
        migration produced; see the same note in LogStoreAppendQSO, and
        uTestLogStore for the pin. *)
      rowId := GRepository.NewestRowId;
      if rowId <= 0 then
         begin
         (* Nothing to rewrite, so nothing was saved: False. Not an error in
           itself -- but every caller has just read a newest QSO, so an empty
           log here means the log changed under it, and "saved" would be
           false. *)
         if logger <> nil then
            begin
            logger.Warn('[LogStore] the log holds no row: the rewrite of the ' +
                        'newest QSO was NOT saved');
            end;
         Exit;
         end;

      (* THE INTENDED ROW CHANGED, or nothing is committed (issue 349). *)
      if not GRepository.UpdateQSO(rowId, OwedToTheServer(aQso)) then
         begin
         AbandonUnchangedUpdate('rewriting the newest QSO', rowId);
         Exit;
         end;
      if externalLogger <> nil then
         begin
         externalLogger.CaptureSavedQso(GDatabase, GRepository, rowId, False);
         end;
      GRepository.Commit;

      (* AND ONLY NOW. *)
      Result := True;
      LogStoreStartExternalDelivery;
   except
      on E: Exception do
         begin
         Result := False;
         Disable('rewriting the newest QSO', E);
         end;
   end;
end;

(* THE ONE BODY OF BOTH LogStoreUpdateQSOAtIndex OVERLOADS. aWriteFacts says
  whether aFacts is written too, in the same transaction. *)
function UpdateQSOAtIndex(aRecordIndex: Int64; const aQso: ContestExchange;
                          aWriteFacts: boolean; const aFacts: TQsoMyFacts): boolean;
var
   rowId: Int64;
   rebuilt: boolean;
begin
   (* FALSE UNTIL A COMMIT SAYS OTHERWISE -- AppendLiveQSOsOnce's rule. *)
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('rewriting a QSO') then
         begin
         Exit;
         end;
      BeginMainWrite;
      (* A REBUILD USED TO MEAN "THE EDIT IS ALREADY IN THE BINARY LOG", AND
        THAT STOPPED BEING TRUE. This exited here on the reasoning that the
        caller wrote to the .TRW before calling and the rebuild had just
        re-read it. uEditQSO's seek-and-write is gone, so nothing puts the edit
        anywhere but this call -- exiting would DISCARD it, silently, which is
        the same class of defect as the OpenLogFile gate in that unit.

        SO THE UPDATE PROCEEDS. A rebuild here only happens on the one-time
        migration of an existing .TRW, and after it the row for this record
        exists and is exactly what the migration produced -- which is the
        record WITHOUT the operator's edit. Applying it is the correct
        finish to the migration, not a race with it.

        REPORTED EITHER WAY, because a rebuild in the middle of saving an edit
        is worth knowing about and this branch said nothing at all. *)
      if rebuilt and (logger <> nil) then
         begin
         logger.Info('[LogStore] the log was rebuilt while saving an edit to ' +
                     'record %d; applying the edit on top of the rebuild',
                     [aRecordIndex]);
         end;

      rowId := GRepository.RowIdAtIndex(aRecordIndex);
      if rowId <= 0 then
         begin
         (* The log holds no record at that position, so there is nothing to
           rewrite. Said, because the edit is not saved -- and nothing will
           rebuild it: the drift check that once would is gone with the
           second store. *)
         if logger <> nil then
            begin
            logger.Warn('[LogStore] no row at record index %d -- the edit to ' +
                        'it was NOT saved', [aRecordIndex]);
            end;
         Exit;
         end;

      (* THE INTENDED ROW CHANGED, or nothing is committed (issue 349) --
        both writes, since they are one transaction. *)
      if not GRepository.UpdateQSO(rowId, OwedToTheServer(aQso)) then
         begin
         AbandonUnchangedUpdate('rewriting a QSO by position', rowId);
         Exit;
         end;
      if aWriteFacts then
         begin
         if not GRepository.UpdateQSOMyFacts(rowId, aFacts) then
            begin
            AbandonUnchangedUpdate('rewriting our station for a QSO', rowId);
            Exit;
            end;
         end;
      if externalLogger <> nil then
         begin
         externalLogger.CaptureSavedQso(GDatabase, GRepository, rowId, False);
         end;
      GRepository.Commit;

      (* AND ONLY NOW. *)
      Result := True;
      LogStoreStartExternalDelivery;
   except
      on E: Exception do
         begin
         Result := False;
         Disable('rewriting a QSO by position', E);
         end;
   end;
end;

function LogStoreUpdateQSOAtIndex(aRecordIndex: Int64; const aQso: ContestExchange): boolean;
begin
   Result := UpdateQSOAtIndex(aRecordIndex, aQso, False, NotCapturedMyFacts);
end;

function LogStoreUpdateQSOAtIndex(aRecordIndex: Int64; const aQso: ContestExchange;
                                  const aFacts: TQsoMyFacts): boolean;
begin
   Result := UpdateQSOAtIndex(aRecordIndex, aQso, True, aFacts);
end;

function LogStoreReadMyFactsAtIndex(aRecordIndex: Int64;
                                    out aFacts: TQsoMyFacts): boolean;
var
   rowId: Int64;
   rebuilt: boolean;
begin
   Result := False;
   aFacts := NotCapturedMyFacts;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      rowId := GRepository.RowIdAtIndex(aRecordIndex);
      if rowId <= 0 then
         begin
         Exit;
         end;
      Result := GRepository.LoadQSOMyFacts(rowId, aFacts);
   except
      on E: Exception do
         begin
         (* A READ, so the store stays enabled: nothing was written, and the
           editor shows the fields as not recorded. *)
         aFacts := NotCapturedMyFacts;
         Result := False;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read our station for record ' +
                         '%d: %s', [aRecordIndex, E.Message]);
            end;
         end;
   end;
end;

function LogStoreReadDeliveriesAtIndex(aRecordIndex: Int64;
                                       out aStatuses: TDeliveryStatusList): boolean;
var
   rowId: Int64;
   rebuilt: boolean;
begin
   Result := False;
   aStatuses := nil;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      rowId := GRepository.RowIdAtIndex(aRecordIndex);
      if rowId <= 0 then
         begin
         Exit;
         end;
      Result := ExternalDeliveryStatusesOfQso(GDatabase.FileName, rowId, aStatuses);
   except
      on E: Exception do
         begin
         (* A READ, so the store stays enabled: the editor hides its button. *)
         aStatuses := nil;
         Result := False;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the delivery of record ' +
                         '%d: %s', [aRecordIndex, E.Message]);
            end;
         end;
   end;
end;

function LogStoreUpdateQSOsByRowId(aUpdates: TLogRowUpdates): boolean;
begin
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   if RefuseReadOnly('rewriting QSOs') then
      begin
      Exit;
      end;

   (* NOT EnsureOpen. The row ids came from a read of THIS open log; a log
     opened or rebuilt now would be a different set of rows, and writing
     these ids into it would be wrong rather than late. *)
   if GRepository = nil then
      begin
      if logger <> nil then
         begin
         logger.Error('[LogStore] %d rewritten QSOs were not saved: the log ' +
                      'is not open.', [aUpdates.Count]);
         end;
      Exit;
      end;

   if aUpdates.Count = 0 then
      begin
      Result := True;
      Exit;
      end;

   try
      (* WriteBatch has rolled back before anything reaches the handler. *)
      GRepository.WriteBatch(aUpdates);
      Result := True;
   except
      on E: Exception do
         begin
         (* string(): the RTL's IntToStr returns AnsiString, and Disable takes
           a string. Stated, so the widening is not a build warning. *)
         Disable('rewriting ' + string(IntToStr(aUpdates.Count)) + ' QSOs in one ' +
                 'transaction -- ROLLED BACK, so the log is as it was ' +
                 'before this pass', E);
         end;
   end;
end;

const
   MARKING_SENT_IN_QTC = 'marking QSOs sent in a QTC';

(* THE MARK ITSELF, inside a transaction the caller has begun: each row read
  fresh, skipped if gone / deleted / not a QSO / already marked (logged),
  else sent_in_qtc and server_dirty set and the external-logger capture
  taken, and the row added to aMarked. False, with aUnchangedRowId, when an
  update changed no row; the caller rolls back. *)
function MarkRowsSentInQTC(const aRowIds: array of Int64;
                           aMarked: TLogRowUpdates;
                           out aUnchangedRowId: Int64): boolean;
var
   i: integer;
   rec: ContestExchange;
begin
   Result := True;
   aUnchangedRowId := 0;
   for i := Low(aRowIds) to High(aRowIds) do
      begin
      if not GRepository.LoadQSO(aRowIds[i], rec) then
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] %s: row %d is not in the log -- not marked',
                        [MARKING_SENT_IN_QTC, aRowIds[i]]);
            end;
         Continue;
         end;
      if (rec.ceRecordKind <> rkQSO) or rec.ceQSO_Deleted then
         begin
         if logger <> nil then
            begin
            logger.Warn('[LogStore] %s: row %d (%s) is no longer a QSO in the ' +
                        'log -- not marked',
                        [MARKING_SENT_IN_QTC, aRowIds[i], string(rec.Callsign)]);
            end;
         Continue;
         end;
      if rec.ceWasSendInQTC then
         begin
         Continue;
         end;

      rec.ceWasSendInQTC := True;
      (* The server hears of it as an edit; until the writer has sent it,
        the row is owed (a resend on the next link). *)
      if not GRepository.UpdateQSO(aRowIds[i], OwedToTheServer(rec)) then
         begin
         aUnchangedRowId := aRowIds[i];
         Result := False;
         Exit;
         end;
      if externalLogger <> nil then
         begin
         externalLogger.CaptureSavedQso(GDatabase, GRepository, aRowIds[i], False);
         end;
      aMarked.Add(aRowIds[i], rec);
      end;
end;

type
   (* THE MARK AS A BATCH STEP of the series' own append. Each attempt (a busy
     retry runs the step again) collects into a fresh list; the caller's list
     is filled only after the commit. *)
   TQTCMarkStep = class(TObject)
   private
      FRowIds: array of Int64;
      FMarked: TLogRowUpdates;
   public
      constructor Create(const aRowIds: array of Int64);
      destructor Destroy; override;
      procedure Run;
      procedure HandOver(aInto: TLogRowUpdates);
   end;

constructor TQTCMarkStep.Create(const aRowIds: array of Int64);
var
   i: integer;
begin
   inherited Create;
   SetLength(FRowIds, Length(aRowIds));
   for i := 0 to High(aRowIds) do
      begin
      FRowIds[i] := aRowIds[Low(aRowIds) + i];
      end;
   FMarked := TLogRowUpdates.Create;
end;

destructor TQTCMarkStep.Destroy;
begin
   FMarked.Free;
   inherited Destroy;
end;

procedure TQTCMarkStep.Run;
var
   unchanged: Int64;
begin
   FMarked.Free;
   FMarked := TLogRowUpdates.Create;
   if not MarkRowsSentInQTC(FRowIds, FMarked, unchanged) then
      begin
      (* Raised, so the batch rolls back the series' rows with the marks. *)
      raise Exception.CreateFmt('%s: row %d was NOT changed (no such row)',
                                [MARKING_SENT_IN_QTC, unchanged]);
      end;
end;

procedure TQTCMarkStep.HandOver(aInto: TLogRowUpdates);
var
   i: integer;
begin
   for i := 0 to FMarked.Count - 1 do
      begin
      aInto.Add(FMarked.RowId(i), FMarked.Row(i));
      end;
end;

function LogStoreAppendQTCSeries(const aRecords: array of ContestExchange;
                                 const aMarkRowIds: array of Int64;
                                 aMarked: TLogRowUpdates): boolean;
var
   step: TQTCMarkStep;
   facts: TLiveQsoFacts;
   rowIds: TLiveQsoRowIds;
begin
   Result := False;
   step := TQTCMarkStep.Create(aMarkRowIds);
   try
      if Length(aMarkRowIds) > 0 then
         begin
         Result := AppendLiveRecords(aRecords, step.Run, facts, rowIds);
         end
      else
         begin
         Result := AppendLiveRecords(aRecords, nil, facts, rowIds);
         end;
      if Result then
         begin
         step.HandOver(aMarked);
         end;
   finally
      step.Free;
   end;
end;

function LogStoreMarkSentInQTC(const aRowIds: array of Int64;
                               aMarked: TLogRowUpdates): boolean;
const
   WHAT = MARKING_SENT_IN_QTC;
var
   unchanged: Int64;
   rebuilt: boolean;
begin
   (* FALSE UNTIL A COMMIT SAYS OTHERWISE -- AppendLiveQSOsOnce's rule. *)
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly(WHAT) then
         begin
         Exit;
         end;
      BeginMainWrite;

      if not MarkRowsSentInQTC(aRowIds, aMarked, unchanged) then
         begin
         (* Rolls back the rows marked before it too: one transaction. *)
         AbandonUnchangedUpdate(WHAT, unchanged);
         Exit;
         end;

      if aMarked.Count > 0 then
         begin
         GRepository.Commit;
         end;

      (* AND ONLY NOW. *)
      Result := True;
      if aMarked.Count > 0 then
         begin
         LogStoreStartExternalDelivery;
         end;
   except
      on E: Exception do
         begin
         Result := False;
         Disable(WHAT, E);
         end;
   end;
end;

function LogStoreSetSubmodes(const aRowIds: array of Int64;
                             const aSubmodes: array of ExtendedModeType;
                             const aBackupDir: string;
                             var aWritten: array of boolean;
                             out aReason: string): boolean;
const
   WHAT = 'setting the submode of logged QSOs';
var
   rebuilt: boolean;
   backupPath: string;
   report: string;
   rec: ContestExchange;
   i: integer;
   unknown: integer;
   written: array of boolean;

   (* Reads row aRowId into rec: does it still need the operator's answer? *)
   function StillUnknown(aRowId: Int64): boolean;
   begin
      Result := GRepository.LoadQSO(aRowId, rec) and
                SubmodeIsUnknown(ContestIdentity(rec.ceContest), rec);
   end;

begin
   (* FALSE UNTIL A COMMIT SAYS OTHERWISE -- AppendLiveQSOsOnce's rule. *)
   Result := False;
   aReason := SStationCorrectionFailed;
   for i := 0 to High(aWritten) do
      begin
      aWritten[i] := False;
      end;
   if GDisabled or (Length(aRowIds) <> Length(aSubmodes)) or
      (Length(aRowIds) <> Length(aWritten)) then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly(WHAT) then
         begin
         aReason := SStationCorrectionReadOnly;
         Exit;
         end;
      BeginMainWrite;

      unknown := 0;
      for i := 0 to High(aRowIds) do
         begin
         if StillUnknown(aRowIds[i]) then
            begin
            Inc(unknown);
            end;
         end;
      if unknown = 0 then
         begin
         aReason := SStationCorrectionNothing;
         Exit;
         end;

      if not LogStoreBackupBefore(CORRECTION_BACKUP_INFIX, aBackupDir,
                                  backupPath, report) then
         begin
         aReason := UnicodeFormat(SStationCorrectionBackupFailed, [report]);
         Exit;
         end;

      SetLength(written, Length(aRowIds));
      for i := 0 to High(aRowIds) do
         begin
         written[i] := StillUnknown(aRowIds[i]);
         if written[i] then
            begin
            rec.ExtMode := aSubmodes[i];
            if not GRepository.UpdateQSO(aRowIds[i], OwedToTheServer(rec)) then
               begin
               (* Rolls back the rows before it too: one transaction. *)
               AbandonUnchangedUpdate(WHAT, aRowIds[i]);
               Exit;
               end;
            if externalLogger <> nil then
               begin
               externalLogger.CaptureSavedQso(GDatabase, GRepository, aRowIds[i], False);
               end;
            end;
         end;
      GRepository.Commit;

      (* AND ONLY NOW. *)
      for i := 0 to High(aRowIds) do
         begin
         aWritten[i] := written[i];
         end;
      Result := True;
      aReason := '';
      if logger <> nil then
         begin
         logger.Info('[LogStore] the operator gave %d of %d QSO(s) a submode; backup %s',
                     [unknown, Length(aRowIds), backupPath]);
         end;
      LogStoreStartExternalDelivery;
   except
      on E: Exception do
         begin
         Result := False;
         aReason := SStationCorrectionFailed;
         Disable(WHAT, E);
         end;
   end;
end;

(* ~~SentExchangeOfQSO~~ stood here: LogStoreAppendQSO's LIVE capture of what
  was sent, handed to AppendBatch -- so every QSO an ADIF import wrote claimed
  the exchange this station sends TODAY (D3). Deleted in stage 2 (2026-10-18):
  each row carries what its file says it sent (TLogQsoAppends.Add). *)
function LogStoreAppendQSOs(aQsos: TLogQsoAppends; out aFailedIndex: integer;
                            out aFailure: string): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aFailedIndex := -1;
   aFailure := '';

   if GDisabled then
      begin
      aFailure := 'the contest log is not being written -- an earlier ' +
                  'failure stopped it. See tr4w.log.';
      Exit;
      end;

   try
      (* A log migrated from the .TRW here is simply the log these QSOs join:
        the .TRW holds none of them. *)
      if not EnsureOpen(rebuilt) then
         begin
         aFailure := 'the contest log could not be opened. See tr4w.log.';
         Exit;
         end;
      if RefuseReadOnly('importing QSOs') then
         begin
         aFailure := 'the contest log was opened read-only. See tr4w.log.';
         Exit;
         end;

      if aQsos.Count = 0 then
         begin
         Result := True;
         Exit;
         end;

      (* EVERY NEW ROW STAMPED WITH ITS CONTEST'S RULE -- log schema 10, as
        LogStoreAppendQSO stamps one: an ADIF import's QSOs and a catch-up's
        are logged here, so this is where their stored value is set. *)
      aQsos.StampEach(@StampOffContest);
      GRepository.AppendBatch(aQsos, aFailedIndex);
      Result := True;
   except
      on E: Exception do
         begin
         aFailure := E.Message;
         (* InBatch stays True only when the ROLLBACK ITSELF failed (see
           TLogRepository.RollbackBatch). Then nobody knows what the log
           holds, and that is a write failure like any other. *)
         if (GRepository <> nil) and GRepository.InBatch then
            begin
            Disable('appending ' + string(IntToStr(aQsos.Count)) + ' QSOs ' +
                    'in one transaction -- and its ROLLBACK FAILED, so what ' +
                    'the log holds is not known', E);
            end
         else if logger <> nil then
            begin
            logger.Error('[LogStore] %d QSOs were ROLLED BACK and none ' +
                         'written; the log is as it was. %s: %s',
                         [aQsos.Count, AnsiString(E.ClassName), E.Message]);
            end;
         end;
   end;
end;

function LogStoreUpdateQSOBySessionIds(const aQso: ContestExchange): boolean;
var
   rebuilt: boolean;
   stamped: ContestExchange;
begin
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('rewriting a QSO from the network') then
         begin
         Exit;
         end;
      BeginMainWrite;

      (* A PEER'S EDIT IS AN EDIT SAVE, so the rule is stamped here, by THIS
        station's contest -- log schema 10. The byte the packet carried is
        the sender's (zero from a station older than schema 10) and is never
        trusted. Judged as THIS log's contest: the row it rewrites is this
        log's, whatever contest byte the packet carried (the receive arm
        restamps it already; this does not depend on that). *)
      stamped := aQso;
      stamped.ceContest := GRepository.LogContest;
      StampOffContest(stamped);
      (* False when the pair is unset or matches nothing, and that is not an
        error -- it means this station has no such QSO. Nothing changed, so
        nothing is committed, and the transaction the UPDATE began is rolled
        back rather than left holding the write lock (issue 349).

        TRUE ONLY AFTER THE COMMIT (issue 349): this assigned the match to
        Result before Commit, so a commit that raised still answered True and
        the caller rescored on an edit the log never took -- the R2 defect
        of the message table, here. *)
      if GRepository.UpdateQSOBySessionIds(stamped.ceQSOID1, stamped.ceQSOID2, stamped) then
         begin
         GRepository.Commit;
         Result := True;
         end
      else
         begin
         RollBackAfterBusy;
         end;
   except
      on E: Exception do
         begin
         Result := False;
         Disable('rewriting a QSO by its network key', E);
         end;
   end;
end;

function LogStoreReadUnsentKeys(out aKeys: TUnsentKeys): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aKeys := nil;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      aKeys := GRepository.ReadUnsentKeys;
      Result := True;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the QSOs the multi-op server ' +
                         'still has to hear about: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreReadWireValues(aRowId: Int64; out aValues: TWireValues): boolean;
var
   rebuilt: boolean;
   stripped: integer;
begin
   Result := False;
   aValues := nil;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      Result := GRepository.ReadWireValues(aRowId, aValues, stripped);
      if Result and (stripped > 0) and (logger <> nil) then
         begin
         logger.Warn('[LogStore] row %d: %d NUL byte(s) were left out of the text ' +
                     'columns it sends', [aRowId, stripped]);
         end;
   except
      on E: Exception do
         begin
         Result := False;
         aValues := nil;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read row %d as wire values: %s',
                         [aRowId, E.Message]);
            end;
         end;
   end;
end;

function LogStoreReadWireValuesBatch(const aRowIds: array of Int64;
                                     out aValues: TWireValuesList): boolean;
var
   rebuilt: boolean;
   stripped: integer;
begin
   Result := False;
   aValues := nil;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      GRepository.ReadWireValuesBatch(aRowIds, aValues, stripped);
      Result := True;
      if (stripped > 0) and (logger <> nil) then
         begin
         logger.Warn('[LogStore] %d NUL byte(s) were left out of the text columns ' +
                     'being sent', [stripped]);
         end;
   except
      on E: Exception do
         begin
         aValues := nil;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read %d row(s) as wire values: %s',
                         [Length(aRowIds), E.Message]);
            end;
         end;
   end;
end;

function LogStoreRowIdBySessionIds(aSessionId, aSessionSeq: Int64): Int64;
var
   rebuilt: boolean;
begin
   Result := 0;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if EnsureOpen(rebuilt) then
         begin
         Result := GRepository.RowIdBySessionIds(aSessionId, aSessionSeq);
         end;
   except
      on E: Exception do
         begin
         Result := 0;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not find QSO %d/%d: %s',
                         [aSessionId, aSessionSeq, E.Message]);
            end;
         end;
   end;
end;

function LogStoreRowIdByGuid(const aGuid: string): Int64;
var
   rebuilt: boolean;
begin
   Result := 0;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if EnsureOpen(rebuilt) then
         begin
         Result := GRepository.RowIdByGuid(aGuid);
         end;
   except
      on E: Exception do
         begin
         Result := 0;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not ask whether guid %s is in the log: %s',
                         [aGuid, E.Message]);
            end;
         end;
   end;
end;

function LogStoreNewestRowId: Int64;
var
   rebuilt: boolean;
begin
   Result := 0;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if EnsureOpen(rebuilt) then
         begin
         Result := GRepository.NewestRowId;
         end;
   except
      on E: Exception do
         begin
         Result := 0;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not find the newest row: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreRowIdAtIndex(aRecordIndex: Int64): Int64;
var
   rebuilt: boolean;
begin
   Result := 0;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if EnsureOpen(rebuilt) then
         begin
         Result := GRepository.RowIdAtIndex(aRecordIndex);
         end;
   except
      on E: Exception do
         begin
         Result := 0;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not find the row at record %d: %s',
                         [aRecordIndex, E.Message]);
            end;
         end;
   end;
end;

(* THE MEMBER NUMBER A ROW THAT ARRIVED ON THE WIRE IS STORED WITH (schema 15):
  THIS station's resolved MY MEMBER NO. my_member_no is not a wire column
  (uQsoColumns), so the sender's never arrives; stamping ours is the same rule
  a peer's QSO had before protocol 5 ("assumed": this station's values), and
  it keeps an export of the row from reading "unknown". The repository reads
  no settings, so the store hands it in. *)
function ReceivedRowMemberNo: string;
begin
   (* As the capture of a QSO logged here stores it (LogStoreCurrentMyFacts),
     so the two agree: only a number stated for THIS contest. *)
   Result := uContestFactory.SessionMemberNoSent;
end;

function LogStoreSaveWireRow(const aValues: TWireValues; aSessionId, aSessionSeq: Int64;
                             out aRowId: Int64; out aSave: TWireSave): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aRowId := 0;
   aSave := wsNoIdentity;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('storing a QSO from the network') then
         begin
         Exit;
         end;
      BeginMainWrite;
      aSave := GRepository.SaveWireRow(aValues, aSessionId, aSessionSeq,
                                       ReceivedRowMemberNo, aRowId);
      if aSave = wsInserted then
         begin
         GRepository.Commit;
         end
      else
         begin
         RollBackAfterBusy;
         end;
      Result := True;
   except
      on E: ELogRepositoryError do
         begin
         (* THE ROW IS BAD, NOT THE LOG: a value the writer refuses. Rolled back,
           reported, and the store stays open for the next QSO. *)
         Result := False;
         RollBackAfterBusy;
         if logger <> nil then
            begin
            logger.Error('[LogStore] a QSO from the network was refused: %s', [E.Message]);
            end;
         end;
      on E: Exception do
         begin
         Result := False;
         Disable('storing a QSO from the network', E);
         end;
   end;
end;

function LogStoreUpdateWireRow(const aValues: TWireValues; out aRowId: Int64;
                               out aFound: boolean): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aRowId := 0;
   aFound := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('rewriting a QSO from the network') then
         begin
         Exit;
         end;
      BeginMainWrite;
      aFound := GRepository.UpdateWireRow(aValues, aRowId);
      if aFound then
         begin
         GRepository.Commit;
         end
      else
         begin
         RollBackAfterBusy;
         end;
      Result := True;
   except
      on E: ELogRepositoryError do
         begin
         Result := False;
         aFound := False;
         RollBackAfterBusy;
         if logger <> nil then
            begin
            logger.Error('[LogStore] an edit from the network was refused: %s', [E.Message]);
            end;
         end;
      on E: Exception do
         begin
         Result := False;
         aFound := False;
         Disable('rewriting a QSO from the network', E);
         end;
   end;
end;

function LogStoreSaveWireRows(const aRows: array of TWireValues;
                              const aKeys: TQsoSessionKeys;
                              out aAdded: integer): boolean;
var
   rebuilt: boolean;
   i: integer;
   rowId: Int64;
   save: TWireSave;
begin
   Result := False;
   aAdded := 0;
   if GDisabled then
      begin
      Exit;
      end;
   if Length(aRows) = 0 then
      begin
      Result := True;
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      (* As a save does (issue 542): space freed since a full disk made the log
        read-only, and the catch-up goes ahead. Until 2026-12-28 it was refused
        until this station logged a contact. *)
      LogStoreTryRecoverWrites;
      if RefuseReadOnly('adding the server''s QSOs') then
         begin
         Exit;
         end;
      BeginMainWrite;
      for i := 0 to High(aRows) do
         begin
         save := GRepository.SaveWireRow(aRows[i], aKeys[i].SessionId,
                                         aKeys[i].SessionSeq, ReceivedRowMemberNo,
                                         rowId);
         if save = wsInserted then
            begin
            Inc(aAdded);
            end;
         end;
      GRepository.Commit;
      Result := True;
   except
      on E: ELogRepositoryError do
         begin
         (* ALL OR NONE: one row the writer refuses and nothing is written. The
           log is as it was and stays in use. *)
         Result := False;
         aAdded := 0;
         RollBackAfterBusy;
         if logger <> nil then
            begin
            logger.Error('[LogStore] the server''s QSOs were ROLLED BACK and none ' +
                         'written; the log is as it was: %s', [E.Message]);
            end;
         end;
      on E: Exception do
         begin
         Result := False;
         aAdded := 0;
         Disable('adding the server''s QSOs to the log', E);
         end;
   end;
end;

function LogStoreCollectGuids(out aGuids: TGuidArray): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aGuids := nil;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      aGuids := GRepository.CollectGuids;
      Result := True;
   except
      on E: Exception do
         begin
         aGuids := nil;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the guids of the log: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreCollectRowKeysForServer(aInto: TServerRowKeys; const aComputerId: string;
                                         aServerHolds: TGuidTest): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      GRepository.CollectRowKeysForServer(aInto, aComputerId, aServerHolds);
      Result := True;
   except
      on E: Exception do
         begin
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read the QSOs the multi-op server ' +
                         'may lack: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreMarkServerProgress(const aSent, aEditsDone: TQsoSessionKeys): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   if GDisabled then
      begin
      Exit;
      end;

   if (Length(aSent) = 0) and (Length(aEditsDone) = 0) then
      begin
      Result := True;
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('recording what the server was sent') then
         begin
         Exit;
         end;
      BeginMainWrite;
      GRepository.MarkServerProgress(aSent, aEditsDone);
      GRepository.Commit;
      Result := True;
   except
      on E: Exception do
         begin
         Disable('recording what the multi-op server has been sent', E);
         end;
   end;
end;

function LogStoreCountQSOsSentYear(aKnown: boolean; aYear: integer): integer;
var
   rebuilt: boolean;
begin
   (* See the declaration. *)
   Result := -1;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      Result := GRepository.CountQSOsSentYear(aKnown, aYear);
   except
      on E: Exception do
         begin
         Result := -1;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not count the QSOs that sent a licence ' +
                         'year: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreCorrectSentYear(aOldKnown: boolean; aOld: integer;
                                 aNewKnown: boolean; aNew: integer): integer;
var
   rebuilt: boolean;
begin
   (* See the declaration. *)
   Result := -1;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('correcting the licence year logged QSOs sent') then
         begin
         Exit;
         end;
      BeginMainWrite;
      Result := GRepository.CorrectSentYear(aOldKnown, aOld, aNewKnown, aNew);
      GRepository.Commit;
      if logger <> nil then
         begin
         logger.Info('[LogStore] %d logged QSO(s) corrected to the licence year ' +
                     'this contest sends', [Result]);
         end;
   except
      on E: Exception do
         begin
         Result := -1;
         Disable('correcting the licence year logged QSOs sent', E);
         end;
   end;
end;

function LogStoreCountQSOsSentStationValue(const aCorrection: TStationFactCorrection): integer;
var
   rebuilt: boolean;
begin
   (* See the declaration. *)
   Result := -1;
   if GDisabled or
      (STATION_FACT_IN_RECORD[aCorrection.Fact].Keeping <> sfkAsTyped) then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      Result := GRepository.CountQSOsSentStationValue(
                   AnsiString(STATION_FACT_IN_RECORD[aCorrection.Fact].Column),
                   aCorrection.OldText);
   except
      on E: Exception do
         begin
         Result := -1;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not count the QSOs that sent a station ' +
                         'value: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreCorrectSentStation(aCorrectYear: boolean;
                                    aOldYearKnown: boolean; aOldYear: integer;
                                    aNewYearKnown: boolean; aNewYear: integer;
                                    const aFacts: TStationFactCorrections): integer;
var
   rebuilt: boolean;
   i: integer;
begin
   (* See the declaration. ONE transaction for the whole answer: a crash
      leaves either every correction the operator said Yes to, or none. *)
   Result := -1;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('correcting what logged QSOs sent') then
         begin
         Exit;
         end;
      BeginMainWrite;
      Result := 0;
      if aCorrectYear then
         begin
         Result := Result + GRepository.CorrectSentYear(aOldYearKnown, aOldYear,
                                                        aNewYearKnown, aNewYear);
         end;
      for i := 0 to High(aFacts) do
         begin
         Result := Result + GRepository.CorrectSentStationValue(
                               AnsiString(STATION_FACT_IN_RECORD[aFacts[i].Fact].Column),
                               aFacts[i].OldText, aFacts[i].NewText);
         end;
      GRepository.Commit;
      if logger <> nil then
         begin
         logger.Info('[LogStore] %d logged QSO value(s) corrected to what this contest ' +
                     'uses now (%d station value(s), license year: %s)',
                     [Result, Length(aFacts), BoolToStr(aCorrectYear, True)]);
         end;
   except
      on E: Exception do
         begin
         Result := -1;
         Disable('correcting what logged QSOs sent', E);
         end;
   end;
end;

(* ---------------------------------------------------------------------------
  TOOLS > CORRECT STATION FACTS (issue 223)
  --------------------------------------------------------------------------- *)

constructor TStationCorrectionResult.Create;
begin
   inherited Create;
   Plan := TStationValueCorrectionPlan.Create;
end;

destructor TStationCorrectionResult.Destroy;
begin
   Plan.Free;
   inherited Destroy;
end;

destructor TLoggedValuesCorrectionResult.Destroy;
var
   i: integer;
begin
   for i := 0 to High(Items) do
      begin
      Items[i].Free;
      end;
   inherited Destroy;
end;

function TLoggedValuesCorrectionResult.TakeItem(aIndex: integer): TStationCorrectionResult;
begin
   Result := Items[aIndex];
   Items[aIndex] := nil;
end;

const
   (* The Operator row in the audit line and a refusal. English, as every
      audit line is; the window's own caption is the form stage's. *)
   OPERATOR_VALUE_CAPTION = 'Operator';

(* ONE REQUEST JUDGED, and its plan's column, value, filter and scope filled.
  False, with the reason in aResult, when it is refused -- before anything is
  opened or read. *)
function PrepareLoggedValueCorrection(const aItem: TLoggedValueCorrection;
   aResult: TStationCorrectionResult): boolean;
var
   typed: string;
   problem: string;
begin
   Result := False;
   typed := UTF8Decode(aItem.NewText);
   aResult.Plan.FromIndex := aItem.FromIndex;
   if aResult.Plan.FromIndex < 0 then
      begin
      aResult.Plan.FromIndex := 0;
      end;
   aResult.Plan.OldFilterOn := aItem.OldFilterOn;
   aResult.Plan.OldFilter := aItem.OldText;
   aResult.NewValue := Trim(typed);

   if aItem.Value.IsOperator then
      begin
      aResult.FactCaption := OPERATOR_VALUE_CAPTION;
      aResult.Column := OPERATOR_CALL_COLUMN;
      if aResult.NewValue = '' then
         begin
         aResult.Reason := SStationCorrectionEmptyValue;
         Exit;
         end;
      (* Our own rows, one old value (Q8, plan 2.5); a value a record can
        carry back whole; this station's id to say which rows are ours. *)
      if (not aItem.OldFilterOn) or
         (Length(UTF8Encode(aResult.NewValue)) > OPERATOR_CALL_MAX_BYTES) or
         (Pos(' ', aResult.NewValue) > 0) then
         begin
         aResult.Reason := UnicodeFormat(SStationCorrectionNotAllowed,
                                         [OPERATOR_VALUE_CAPTION]);
         Exit;
         end;
      aResult.Plan.Column := OPERATOR_CALL_COLUMN;
      aResult.Plan.NewText := UTF8Encode(aResult.NewValue);
      aResult.Plan.IsZone := False;
      (* #0 is a single-op station; the repository reads it as no id. *)
      aResult.Plan.ComputerId := AnsiString(Settings.Computer.Id);
      Result := True;
      Exit;
      end;

   aResult.FactCaption := StationFactCaption(aItem.Value.Fact);
   aResult.Column := STATION_FACT_IN_RECORD[aItem.Value.Fact].Column;
   problem := StationFactBulkProblem(aItem.Value.Fact, typed);
   if problem <> '' then
      begin
      aResult.Reason := problem;
      Exit;
      end;
   aResult.Plan.Column := AnsiString(aResult.Column);
   aResult.Plan.NewText := StationFactBulkColumnText(aItem.Value.Fact, typed);
   aResult.Plan.IsZone := StationFactColumnIsZone(aItem.Value.Fact);
   Result := True;
end;

(* EVERY REQUEST JUDGED (step 1): one result per request in aResult.Items, and
  False with aResult.Reason at the first refusal -- including a value asked
  for twice, which one transaction could not apply as two answers. *)
function PrepareLoggedValues(const aItems: TLoggedValueCorrections;
   aResult: TLoggedValuesCorrectionResult): boolean;
var
   i, j: integer;
begin
   Result := False;
   SetLength(aResult.Items, Length(aItems));
   for i := 0 to High(aItems) do
      begin
      aResult.Items[i] := TStationCorrectionResult.Create;
      end;
   for i := 0 to High(aItems) do
      begin
      if not PrepareLoggedValueCorrection(aItems[i], aResult.Items[i]) then
         begin
         aResult.Reason := aResult.Items[i].Reason;
         Exit;
         end;
      for j := 0 to i - 1 do
         begin
         if aResult.Items[j].Column = aResult.Items[i].Column then
            begin
            aResult.Reason := SStationCorrectionFailed;
            if logger <> nil then
               begin
               logger.Error('[LogStore] a correction named %s twice; nothing was changed',
                            [aResult.Items[i].Column]);
               end;
            Exit;
            end;
         end;
      end;
   Result := True;
end;

(* THE CHANGED ROWS OF EVERY VALUE, EACH ROW ONCE, in log order -- one
  replacement per row. Each plan lists its rows in row-id order (its read is
  ORDER BY id), so this is a merge of sorted lists. A row is a peer's only if
  every value that changed it says so. *)
procedure MergeChangedRows(aResult: TLoggedValuesCorrectionResult);
var
   k: integer;
   plan: TStationValueCorrectionPlan;
   ids, indexes: TInt64Array;
   peers: array of boolean;
   a, b, n: integer;
begin
   SetLength(aResult.RowIds, 0);
   SetLength(aResult.RecordIndexes, 0);
   SetLength(aResult.Peer, 0);
   aResult.NeedsRescore := False;
   for k := 0 to High(aResult.Items) do
      begin
      plan := aResult.Items[k].Plan;
      if plan.Count = 0 then
         begin
         Continue;
         end;
      if not plan.IsOperator then
         begin
         aResult.NeedsRescore := True;
         end;
      SetLength(ids, Length(aResult.RowIds) + plan.Count);
      SetLength(indexes, Length(ids));
      SetLength(peers, Length(ids));
      a := 0;
      b := 0;
      n := 0;
      while (a < Length(aResult.RowIds)) or (b < plan.Count) do
         begin
         if (b >= plan.Count) or
            ((a < Length(aResult.RowIds)) and (aResult.RowIds[a] < plan.RowIds[b])) then
            begin
            ids[n] := aResult.RowIds[a];
            indexes[n] := aResult.RecordIndexes[a];
            peers[n] := aResult.Peer[a];
            Inc(a);
            end
         else if (a >= Length(aResult.RowIds)) or (plan.RowIds[b] < aResult.RowIds[a]) then
            begin
            ids[n] := plan.RowIds[b];
            indexes[n] := plan.RecordIndexes[b];
            peers[n] := plan.Peer[b];
            Inc(b);
            end
         else
            begin
            ids[n] := aResult.RowIds[a];
            indexes[n] := aResult.RecordIndexes[a];
            peers[n] := aResult.Peer[a] and plan.Peer[b];
            Inc(a);
            Inc(b);
            end;
         Inc(n);
         end;
      SetLength(ids, n);
      SetLength(indexes, n);
      SetLength(peers, n);
      aResult.RowIds := ids;
      aResult.RecordIndexes := indexes;
      (* Copied, not assigned: the field and the local are two distinct
         dynamic array types. *)
      SetLength(aResult.Peer, n);
      for a := 0 to n - 1 do
         begin
         aResult.Peer[a] := peers[a];
         end;
      ids := nil;
      indexes := nil;
      peers := nil;
      end;
   aResult.RowsChanged := Length(aResult.RowIds);
end;

(* The filter in the audit line's words. *)
function CorrectionScopeText(aPlan: TStationValueCorrectionPlan): string;
begin
   if not aPlan.OldFilterOn then
      begin
      Result := 'every row';
      end
   else if aPlan.OldFilter = '' then
      begin
      Result := 'only rows holding (none)';
      end
   else
      begin
      Result := 'only rows holding "' + UTF8Decode(aPlan.OldFilter) + '"';
      end;
end;

function LogStorePlanLoggedValues(const aItems: TLoggedValueCorrections): TLoggedValuesCorrectionResult;
var
   rebuilt: boolean;
   i: integer;
begin
   (* See the declaration. A READ: a failure is logged and the store stays
      enabled. *)
   Result := TLoggedValuesCorrectionResult.Create;
   if not PrepareLoggedValues(aItems, Result) then
      begin
      Exit;
      end;
   Result.Reason := SStationCorrectionFailed;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      for i := 0 to High(Result.Items) do
         begin
         GRepository.PlanStationValueCorrection(Result.Items[i].Plan);
         Result.Items[i].RowsChanged := Result.Items[i].Plan.Count;
         Result.Items[i].OldValues := Result.Items[i].Plan.OldValuesText;
         Result.Items[i].Reason := '';
         Result.Items[i].Ok := True;
         end;
      MergeChangedRows(Result);
      Result.Reason := '';
      Result.Ok := True;
   except
      on E: Exception do
         begin
         Result.Ok := False;
         Result.Reason := SStationCorrectionFailed;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read which QSOs a station ' +
                         'correction would change: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreCorrectLoggedValues(const aItems: TLoggedValueCorrections;
                                     const aBackupDir: string): TLoggedValuesCorrectionResult;
const
   WHAT = 'correcting a station fact on logged QSOs';
var
   rebuilt: boolean;
   backupReport: string;
   i: integer;
   item: TStationCorrectionResult;
begin
   (* See the declaration; the numbered steps are its. *)
   Result := TLoggedValuesCorrectionResult.Create;

   (* 1. *)
   if not PrepareLoggedValues(aItems, Result) then
      begin
      Exit;
      end;
   Result.Reason := SStationCorrectionFailed;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly(WHAT) then
         begin
         Result.Reason := SStationCorrectionReadOnly;
         Exit;
         end;
      if Length(aItems) = 0 then
         begin
         Result.Reason := '';
         Result.Ok := True;
         Exit;
         end;

      (* 2. *)
      BeginMainWrite;

      (* 3. THE BACKUP FIRST, AND NO BACKUP MEANS NO CHANGE (NY4I) -- ONE for
         every value. Its own read-only connection: what it copies is what
         the plans read. *)
      if not LogStoreBackupBefore(CORRECTION_BACKUP_INFIX, aBackupDir,
                                  Result.BackupPath, backupReport) then
         begin
         Result.Reason := UnicodeFormat(SStationCorrectionBackupFailed, [backupReport]);
         if logger <> nil then
            begin
            logger.Error('[LogStore] station correction NOT done: the backup ' +
                         'to %s failed: %s', [Result.BackupPath, backupReport]);
            end;
         Result.BackupPath := '';
         Exit;
         end;

      (* 4. ONE TRANSACTION: each value's plan read and rows written in turn
         (a later value's plan sees the earlier writes), then each of OUR
         merged rows' durable delivery ONCE. A peer's row is corrected here
         but never delivered from this station (TStationValueCorrectionPlan). *)
      for i := 0 to High(Result.Items) do
         begin
         item := Result.Items[i];
         GRepository.PlanStationValueCorrection(item.Plan);
         item.RowsChanged := GRepository.ApplyStationValueCorrection(item.Plan);
         end;
      MergeChangedRows(Result);
      if externalLogger <> nil then
         begin
         for i := 0 to High(Result.RowIds) do
            begin
            if not Result.Peer[i] then
               begin
               externalLogger.CaptureSavedQso(GDatabase, GRepository,
                                              Result.RowIds[i], False);
               end;
            end;
         end;
      if Result.RowsChanged > 0 then
         begin
         GRepository.Commit;
         end;

      (* 5. AND ONLY NOW: one audit line per value. *)
      for i := 0 to High(Result.Items) do
         begin
         item := Result.Items[i];
         item.OldValues := item.Plan.OldValuesText;
         item.BackupPath := Result.BackupPath;
         item.Reason := '';
         item.Ok := True;
         if logger <> nil then
            begin
            logger.Info('[LogStore] STATION CORRECTION: %s (%s) %s -> "%s" on %d QSO(s) ' +
                        'from record %d, %s; not changed: %d already, %d holding ' +
                        'another value, %d never recorded, %d imported, %d per place, ' +
                        '%d logged at another station; backup %s',
                        [item.FactCaption, item.Column, item.OldValues,
                         item.NewValue, item.RowsChanged, item.Plan.FromIndex,
                         CorrectionScopeText(item.Plan), item.Plan.Already,
                         item.Plan.OtherValue, item.Plan.NotCaptured,
                         item.Plan.Imported, item.Plan.PerPlace,
                         item.Plan.NotOurs, Result.BackupPath]);
            end;
         end;
      Result.Reason := '';
      Result.Ok := True;
      if Result.RowsChanged > 0 then
         begin
         LogStoreStartExternalDelivery;
         end;
   except
      on E: Exception do
         begin
         Result.Ok := False;
         Result.RowsChanged := 0;
         Result.NeedsRescore := False;
         SetLength(Result.RowIds, 0);
         SetLength(Result.RecordIndexes, 0);
         SetLength(Result.Peer, 0);
         for i := 0 to High(Result.Items) do
            begin
            Result.Items[i].Ok := False;
            Result.Items[i].RowsChanged := 0;
            end;
         Result.Reason := SStationCorrectionFailed;
         Disable(WHAT, E);
         end;
   end;
end;

function LogStoreCorrectStationOfCall(aCall: TCallStation; const aBackupDir: string;
                                      out aRowsChanged: integer;
                                      out aReason: string): boolean;
const
   WHAT = 'correcting the station of this log';
var
   rebuilt: boolean;
   old, new: TQsoMyFacts;
   rows: TInt64Array;
   backupPath, backupReport, country: string;
   renderable: boolean;
   fact: TStationFact;
   i: integer;
begin
   (* See the declaration. *)
   Result := False;
   aRowsChanged := 0;
   aReason := SStationCorrectionFailed;
   if GDisabled then
      begin
      Exit;
      end;
   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly(WHAT) then
         begin
         aReason := SStationCorrectionReadOnly;
         Exit;
         end;
      BeginMainWrite;

      (* WHICH ROWS, before anything is stated: a failed backup must leave the
         contest as it was. The zones are the callsign's unless the contest
         states its own, as StateStationOfCall leaves them. *)
      old := LogStoreCurrentMyFacts;
      new := old;
      new.Call := AnsiString(aCall.Call);
      new.Country := AnsiString(aCall.Country);
      new.Continent := AnsiString(aCall.ContinentText);
      if not Settings.My.HasContestOverride(sfZone) then
         begin
         new.CQZone := aCall.CQZone;
         end;
      if not Settings.My.HasContestOverride(sfItuZone) then
         begin
         new.ITUZone := aCall.ITUZone;
         end;
      rows := GRepository.RowsOfAnotherStation(new);
      if (Length(rows) > 0) and
         (not LogStoreBackupBefore(CORRECTION_BACKUP_INFIX, aBackupDir,
                                   backupPath, backupReport)) then
         begin
         aReason := UnicodeFormat(SStationCorrectionBackupFailed, [backupReport]);
         Exit;
         end;

      StateStationOfCall(aCall);
      new.State := UTF8Encode(Settings.My.ResolvedAtNextStart(sfState));
      new.Section := UTF8Encode(Settings.My.ResolvedAtNextStart(sfSection));
      new.Grid := UTF8Encode(Settings.My.ResolvedAtNextStart(sfGrid));

      country := CFGCommandValueAsString('MY COUNTRY', renderable);
      GRepository.SaveConfigValue('MY COUNTRY', UTF8Encode(country), 'contest');
      CaptureContestStatement(Settings, GRepository, 'MY CONTINENT');
      for fact in [sfZone, sfItuZone] + BLANK_AWAY_FROM_STATION do
         begin
         CaptureStationFactRowsFor(Settings, GRepository, StationFactCommand(fact));
         end;
      aRowsChanged := GRepository.CorrectRowsOfAnotherStation(rows, old, new);
      if externalLogger <> nil then
         begin
         for i := 0 to High(rows) do
            begin
            externalLogger.CaptureSavedQso(GDatabase, GRepository, rows[i], False);
            end;
         end;
      GRepository.Commit;
      aReason := '';
      Result := True;
      if logger <> nil then
         begin
         logger.Info('[LogStore] STATION CORRECTION: this log has the country, continent ' +
                     'and zones of %s; %d QSO(s) changed; backup %s',
                     [aCall.Call, aRowsChanged, backupPath]);
         end;
      if aRowsChanged > 0 then
         begin
         LogStoreStartExternalDelivery;
         end;
   except
      on E: Exception do
         begin
         Result := False;
         aRowsChanged := 0;
         aReason := SStationCorrectionFailed;
         Disable(WHAT, E);
         end;
   end;
end;

function LogStoreTallyLoggedValues(const aValue: TLoggedValueKey): TLoggedValueTally;
var
   rebuilt: boolean;
   column: AnsiString;
   computerId: AnsiString;
begin
   (* See the declaration. A READ: a failure is logged, nil is answered and
      the store stays enabled. *)
   Result := nil;
   if GDisabled then
      begin
      Exit;
      end;
   computerId := '';
   if aValue.IsOperator then
      begin
      column := OPERATOR_CALL_COLUMN;
      computerId := AnsiString(Settings.Computer.Id);
      end
   else
      begin
      column := AnsiString(STATION_FACT_IN_RECORD[aValue.Fact].Column);
      (* A fact the QSOs do not keep: they hold nothing to tally. *)
      if column = '' then
         begin
         Exit;
         end;
      end;
   Result := TLoggedValueTally.Create;
   try
      if not EnsureOpen(rebuilt) then
         begin
         FreeAndNil(Result);
         Exit;
         end;
      GRepository.TallyLoggedValues(column, computerId, Result);
   except
      on E: Exception do
         begin
         FreeAndNil(Result);
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not read what the logged QSOs hold for ' +
                         '%s: %s', [column, E.Message]);
            end;
         end;
   end;
end;

(* TOOLS > CORRECT STATION FACTS IS THE SAME ENGINE WITH ONE VALUE: its request
  as a list of one (no filter -- every row not already the value), and its
  result the list's only item, carrying the call's outcome. *)
function OneStationCorrection(const aCorrection: TStationFactCorrection;
                              aFromIndex: Int64): TLoggedValueCorrections;
begin
   SetLength(Result, 1);
   Result[0].Value.IsOperator := False;
   Result[0].Value.Fact := aCorrection.Fact;
   Result[0].NewText := aCorrection.NewText;
   Result[0].OldFilterOn := False;
   Result[0].OldText := '';
   Result[0].FromIndex := aFromIndex;
end;

function OnlyItemOf(aAll: TLoggedValuesCorrectionResult): TStationCorrectionResult;
begin
   try
      Result := aAll.TakeItem(0);
      Result.Ok := aAll.Ok;
      if not aAll.Ok then
         begin
         Result.Reason := aAll.Reason;
         end;
      Result.BackupPath := aAll.BackupPath;
   finally
      aAll.Free;
   end;
end;

function LogStorePlanStationCorrection(const aCorrection: TStationFactCorrection;
                                       aFromIndex: Int64): TStationCorrectionResult;
begin
   (* See the declaration. *)
   Result := OnlyItemOf(LogStorePlanLoggedValues(OneStationCorrection(aCorrection,
                                                                      aFromIndex)));
end;

function LogStoreCorrectStationFacts(const aCorrection: TStationFactCorrection;
                                     aFromIndex: Int64;
                                     const aBackupDir: string): TStationCorrectionResult;
begin
   (* See the declaration. *)
   Result := OnlyItemOf(LogStoreCorrectLoggedValues(OneStationCorrection(aCorrection,
                                                                         aFromIndex),
                                                    aBackupDir));
end;

function LogStoreCountUnsentToServer(out aUnsent, aDirty: integer): boolean;
var
   rebuilt: boolean;
begin
   Result := False;
   aUnsent := 0;
   aDirty := 0;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      GRepository.CountUnsentToServer(aUnsent, aDirty);
      Result := True;
   except
      on E: Exception do
         begin
         aUnsent := 0;
         aDirty := 0;
         if logger <> nil then
            begin
            logger.Error('[LogStore] could not count the QSOs the multi-op server ' +
                         'has not been sent: %s', [E.Message]);
            end;
         end;
   end;
end;

function LogStoreRecordCabrilloHeader(aRows: TStrings): boolean;
var
   rebuilt: boolean;
   i: integer;
begin
   Result := False;

   (* /EXPORT is read-only for the log -- see CaptureConfigurationOnClose. *)
   if tSilentExport or (aRows.Count = 0) then
      begin
      Exit;
      end;

   if GDisabled then
      begin
      for i := 0 to aRows.Count - 1 do
         begin
         PutContestHeaderValue(aRows.Names[i], aRows.ValueFromIndex[i]);
         end;
      if logger <> nil then
         begin
         logger.Warn('[LogStore] the Cabrillo header values are NOT recorded ' +
                     'in the log: the log is not being written. They hold for ' +
                     'this session only.');
         end;
      Exit;
      end;

   try
      (* OPEN FIRST: an open reads the log's stored values and would replace
        what is put in force here. *)
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      for i := 0 to aRows.Count - 1 do
         begin
         PutContestHeaderValue(aRows.Names[i], aRows.ValueFromIndex[i]);
         end;
      if RefuseReadOnly('recording the Cabrillo header') then
         begin
         Exit;
         end;
      BeginMainWrite;
      for i := 0 to aRows.Count - 1 do
         begin
         GRepository.SaveCabrilloHeaderValue(aRows.Names[i], aRows.ValueFromIndex[i]);
         end;
      GRepository.Commit;
      Result := True;
   except
      on E: Exception do
         begin
         Result := False;
         Disable('recording the Cabrillo header', E);
         end;
   end;
end;

function LogStoreRecordContestStatement(const aCommand: string): boolean;
var
   rebuilt: boolean;
   (* What the rule wrote -- reported only once it has committed. *)
   written: boolean;
   cqBank: boolean;
   mode: ModeType;
   key: AnsiChar;
   isCaption: boolean;
begin
   Result := False;

   (* /EXPORT is read-only for the log -- see CaptureConfigurationOnClose. *)
   if tSilentExport then
      begin
      Exit;
      end;

   (* NO LOG TO WRITE TO, AND SAID: the failure that disabled the store has
     already been put in front of the operator once (Disable). The statement
     stays in force for this session -- applied, and latched if it is a
     memory -- and nothing records it, as nothing records a QSO now. *)
   if GDisabled then
      begin
      if logger <> nil then
         begin
         logger.Warn('[LogStore] %s is NOT recorded in the log: the log is ' +
                     'not being written (see the error above). It holds for ' +
                     'this session only.', [aCommand]);
         end;
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;
      if RefuseReadOnly('recording a contest setting') then
         begin
         Exit;
         end;
      BeginMainWrite;

      (* A FUNCTION-KEY MEMORY IS A CONTEST-SCOPED STATEMENT TOO (R2,
        2026-10-23): the log's message table is per contest, and an edit is
        what the operator stated. D7 wrote an accepted Alt-P edit to the
        contest .cfg the moment OK was pressed (uEditMessage.pas:236/249);
        this is that write. The key's row -- text, caption, edited -- goes
        in as one, so a crash can lose the whole edit but never half of it.

        Otherwise the setting's own rule. COMMITTED EITHER WAY: an unstated
        setting's row is DELETED by the same rule, and that is a write too. *)
      if ParseMessageMemoryCommand(ShortString(AnsiString(aCommand)), cqBank,
                                   mode, key, isCaption) then
         begin
         (* A DIGITAL EDIT WRITES THE WHOLE DIGITAL ROW (issue #460): one
           DIGITAL row alone would make the log "have a Digital bank" holding
           one key, and the next open -- after a crash, before the close
           capture -- would restore that one key and leave the seeded rest
           empty. The CW and Phone rows have no seed to lose. *)
         if mode = Digital then
            begin
            CaptureDigitalMessageBank(GRepository);
            end
         else
            begin
            CaptureMessageMemory(GRepository, cqBank, mode, key);
            end;
         written := True;
         end
      else if Settings.CommandIsContestOverridable(aCommand) then
         begin
         (* A STATION FACT THE CONTEST MAY STATE (issue 300: the license year
           chosen in Preferences). Not contest-scoped, so CaptureContestStatement
           would write nothing; the close capture's own rule, for EVERY name
           of the fact (MY STATE and MY QTH, 2026-12-02): one name alone left
           the other row holding the old value, and a reopen replayed it. *)
         written := CaptureStationFactRowsFor(Settings, GRepository, aCommand) > 0;
         end
      else
         begin
         written := CaptureContestStatement(Settings, GRepository, aCommand);
         end;
      GRepository.Commit;

      (* TRUE ONLY NOW, AFTER THE COMMIT (Codex follow-up A, 2026-10-23).
        Result was set before the Commit, so a commit that raised went to
        Disable with Result already True: the caller was told an edit was
        saved that was not. *)
      Result := written;
      if Result then
         begin
         if logger <> nil then
            begin
            logger.Info('[LogStore] %s recorded in the log as the contest''s ' +
                        'statement', [aCommand]);
            end;
         end;
   except
      on E: Exception do
         begin
         Result := False;
         Disable('recording a contest setting', E);
         end;
   end;
end;

(* The program's set-up: the CONTEST command, applied as a trusted caller --
  see the note on CheckCommand in the replay below. *)
function SetUpContestByCommand(const aContestId: ShortString): boolean;
var
   cmdName: ShortString;
   valName: ShortString;
begin
   cmdName := ShortString(AnsiString('CONTEST'));
   valName := aContestId;
   Result := CheckCommand(cmdName, valName, True);
end;

function LogStoreApplyContestConfig: integer;
begin
   Result := LogStoreApplyContestConfigWith(@SetUpContestByCommand);
end;

const
   LOG_STATION_COMMANDS: array[0..1] of string = ('MY COUNTRY', 'MY CONTINENT');

function LogStoreApplyContestConfigWith(aSetUpContest: TLogContestSetUp): integer;
var
   rebuilt: boolean;
   rows: TStringList;
   (* Stored contest rows that are not statements -- reported, not applied. *)
   dropped: TStringList;
   (* Stored rows naming a RETIRED command (M10 S2) -- reported, not applied. *)
   retired: TStringList;
   (* Stored rows naming a SECRET command (2026-10-29) -- names only, never
     the values; not applied, and deleted by the next capture. *)
   secrets: TStringList;
   i: integer;
   cmd, val: string;
   renderable: boolean;
   (* The contest id for the set-up callback, whose type takes a ShortString
     (TLogContestSetUp). A contest id is a short ASCII name. *)
   valName: ShortString;
   idx: integer;
   columnToken: string;
   (* The year the contest sends, for the schema-8 backfill (issue 300). *)
   year: integer;
begin
   Result := 0;
   if GDisabled then
      begin
      Exit;
      end;

   try
      if not EnsureOpen(rebuilt) then
         begin
         Exit;
         end;

      (* THE MAIN LOG'S WIDTHS ARE THIS LOG'S AND NO OTHER'S. Emptied here so a
        log opened after another in the same process (the tests do that; the
        program relaunches for File > Open Log) starts from its own rows. AFTER
        EnsureOpen, not before: a new log made from a .cfg has just captured
        the .cfg's widths into itself there, and the rows below bring them
        back. *)
      ContestColumnWidths.Clear;

      rows := TStringList.Create;
      dropped := TStringList.Create;
      retired := TStringList.Create;
      secrets := TStringList.Create;
      try
         GRepository.LoadContestConfig(rows);

         (* ONLY THE OPERATOR'S STATEMENTS ARE APPLIED -- 2026-10-01, section
           7.8 of docs/CONTEST_OWNERSHIP_DESIGN.md.

           A LOG WRITTEN BEFORE THAT RULE stored every contest-scoped
           setting, so its 'NONE' / 'UNKNOWN' rows are constructor defaults,
           not choices. Applied, one of them CLOBBERED a contest .cfg line
           that had just stated the setting (D2) -- the equality skip below
           protected only the case where the value in force happened to equal
           the sentinel. Such a row is dropped here and deleted at the next
           capture; a non-default row in that era was a real value from a
           .cfg or the New Contest dialog, so it is kept and applied as a
           statement. A log captured under the rule holds statements only. *)
         (* AND A RETIRED SETTING'S ROW IS SET ASIDE IN EITHER ERA -- M10 S2,
           2026-10-14. The seven contest-rule settings (QSO POINT METHOD,
           EXCHANGE RECEIVED, INITIAL EXCHANGE, the four multipliers) are in
           uCFG.RETIRED_COMMANDS: the class decides. Set aside here, so they
           never reach CheckCommand, said ONCE per open with their values,
           and deleted by the next capture -- so a log reports them at most
           until its first clean close. *)
         (* AND A CREDENTIAL'S ROW IS NEVER APPLIED -- 2026-10-29. An old log
           can hold HAMSCORE PASSWORD or SERVER PASSWORD (as 'contest' when a
           .cfg supplied it); applied, a stale password from a shared or
           year-old file would overwrite the one in the OS vault. Set aside
           here, named ONCE per open -- the value is never logged -- and
           deleted by the next capture (DeleteStoredSecrets). *)
         KeepOnlyStatements(rows, LogHoldsStatementsOnly(GRepository), dropped,
                            CommandIsRetired, retired, secrets);
         if (secrets.Count > 0) and (logger <> nil) then
            begin
            logger.Warn('[LogStore] this log holds %d stored credential(s) -- ' +
                        'not applied, the OS vault holds the password; ' +
                        'deleted from the log at its next capture: %s',
                        [secrets.Count, secrets.CommaText]);
            end;
         if (dropped.Count > 0) and (logger <> nil) then
            begin
            logger.Info('[LogStore] %d stored contest setting(s) hold the ' +
                        'built-in default and were written before the log ' +
                        'stored only what the operator stated -- not applied, ' +
                        'the contest decides: %s',
                        [dropped.Count, dropped.CommaText]);
            end;
         if (retired.Count > 0) and (logger <> nil) then
            begin
            logger.Info('[LogStore] %d stored contest setting(s) are retired ' +
                        'commands -- not applied, the contest''s class ' +
                        'decides; deleted from the log at its next capture: %s',
                        [retired.Count, retired.CommaText]);
            end;

         (* THE CALLSIGN BEFORE THE CONTEST -- 2026-09-20.

           FoundContest DERIVES FROM THE CALLSIGN AND DECIDES WITH THE
           RESULT. MY COUNTRY, MY CONTINENT and MY ZONE come from MY CALL
           through CTY.DAT unless the operator stated them, and several
           contests then BRANCH on MY COUNTRY: ARRL DX sends a power to a
           K or VE station and a state to everyone else, ARRL 160 picks its
           exchange on ARRLSectionCountry, and the FCONTEST case runs inside
           the same call that does the deriving.

           The rows below have no order -- they come back as the table
           stores them -- so a log-backed contest could apply CONTEST first,
           derive a country from an EMPTY callsign, and settle the exchange
           before MY CALL was ever read. The derivation at the foot of this
           routine then corrected the country and the zone, and could not
           correct the decision already taken from them.

           MEASURED, NY4I on Linux Mint 2026-09-20: a fresh station (whose
           settings file holds MAIN CALLSIGN but not MY CALL -- the New
           Contest dialog queues MY CALL as the CONTEST'S value), ARRL DX
           SSB, reopened. MY COUNTRY derived to '', so TR4W put a Florida
           station on the DX side and rejected 'K' as a received power with
           "Improper domestic QTH". His Windows and macOS stations were
           unaffected only because their MY CALL arrives from an older
           configuration.

           ONE COMMAND, HOISTED, NOT A SORT. ~~Everything else here is a value
           CONTEST does not read.~~ The contest's station facts are hoisted
           too (2026-10-23, below): CONTEST reads MY STATE. *)
         idx := rows.IndexOfName('MY CALL');
         if idx >= 0 then
            begin
            (* The stored string as it is -- CheckCommand takes strings
              (issue 302). Through ApplyContestStatement, which keeps the
              STATION'S call first, so no save writes this contest's call
              into settings\tr4w.json (NY4I, 2026-11-15). *)
            if ApplyContestStatement('MY CALL', rows.ValueFromIndex[idx]) then
               begin
               if logger <> nil then
                  begin
                  logger.Info('[LogStore] MY CALL = %s applied before the ' +
                              'contest, so the country and zone derived ' +
                              'from it are settled before FCONTEST reads them',
                              [rows.ValueFromIndex[idx]]);
                  end;
               end;
            end;

         (* A COUNTRY AND A CONTINENT THE LOG STATES, BEFORE THE CONTEST TOO
           (issue 604): ARRL DX and others choose the exchange by country. The
           loop below finds them in force and counts them. *)
         for cmd in LOG_STATION_COMMANDS do
            begin
            idx := rows.IndexOfName(AnsiString(cmd));
            if idx >= 0 then
               begin
               ApplyContestStatement(cmd, string(rows.ValueFromIndex[idx]));
               end;
            end;

         (* AND THE CONTEST'S OWN STATION FACTS BEFORE THE CONTEST TOO --
           2026-10-23, the same ordering defect as MY CALL's, found by Q119.

           FoundContest DECIDES WITH THEM: a QSO party's in-state answer
           (FCONTEST.StationInHostState, from the RESOLVED MY STATE), and
           with it the domestic file, the contest name and the multipliers;
           the sent state; a contest's default memories (DescribeSession reads
           MY GRID, MY STATE, ...). Applied after CONTEST, a log whose MY STATE
           is its own (source 'contest') was set up from the STATION's value:
           MEASURED, the corpus's michigan_qp_2026_ny4i -- MY STATE = WAYN, a
           Michigan county -- opened OUT OF STATE (its stored CONTEST NAME says
           so), and once the X-QSO predicate asked the host-area rule every
           QSO with DC, MD, VA and OH exported as X-QSO: with a claimed score
           of 0.

           Recording an override assigns nothing and runs no setter (see the
           loop below), so doing it here is safe; the loop skips these rows. *)
         for i := 0 to rows.Count - 1 do
            begin
            cmd := rows.Names[i];
            if (cmd <> '') and Settings.CommandIsContestOverridable(cmd) then
               begin
               if ApplyContestStatement(cmd, rows.ValueFromIndex[i]) then
                  begin
                  inc(Result);
                  end;
               end;
            end;

         (* THE CONTEST COMES FROM THE CONTEST TABLE, NOT FROM A CAPTURED
           SETTING -- and it is applied FIRST, because everything else depends
           on it. FoundContest sets the Contest enum, ActiveExchange and the
           domestic file; until it has run, ProcessExchange has no arm to take
           and no QSO can be logged.

           WHY THE TABLE AND NOT THE config ROW. contest_type is written once,
           when the log is created, and never recomputed. The captured CONTEST
           row is rewritten on every clean exit from whatever the running
           program believed at the time -- so a single bad session poisons it
           permanently, which is exactly what happened. One of the two is a
           fact about the log; the other is a fact about a session.

           A captured CONTEST row is ignored below for the same reason. *)
         (* ONLY WHEN NOTHING ELSE HAS ANSWERED. If a contest .cfg was read it
           has already set this, and it is the better source: the table'''s
           contest_type is derived at IMPORT from the first record'''s ceContest
           ordinal, and a .TRW written under an older ContestType layout maps
           that ordinal to the wrong name. Measured 2026-09-03: the golden
           corpus'''s winter_fd log is stamped ALRS-UA1DZ-CUP while its .CFG says
           WINTER FIELD DAY, and applying the table unconditionally broke that
           set'''s export and made the factory A/B disagree.

           So the table answers the case it exists for -- a log with no .cfg at
           all, which is every contest created by the New Contest dialog -- and
           stays out of the way otherwise. *)
         if (GRepository.LogContest <> NoContest) and
            ((CFGCommandValueAsString('CONTEST') = '') or
             (CFGCommandValueAsString('CONTEST') =
              ContestId(NoContest))) then
            begin
            valName := ShortString(AnsiString(
               ContestId(GRepository.LogContest)));
            (* ONLY IF IT IS NOT ALREADY RIGHT. FoundContest is NOT
               idempotent -- re-running it appends to the domestic file name
               (dom\iaruhq.domiaruhq.dom), and applying it unconditionally on
               every open took the golden corpus from 20 passed to 10 passed /
               14 failed in one run. The comparison is against the CFGCA row
               because that is what the hook maintains; the VALUE comes from
               the contest table because that is what is trustworthy. *)
            if (CFGCommandValueAsString('CONTEST') <> string(valName)) and
               aSetUpContest(valName) then
               begin
               if logger <> nil then
                  begin
                  logger.Info('[LogStore] contest: %s (from the log)',
                              [string(valName)]);
                  end;
               end
            else if logger <> nil then
               begin
               logger.Error('[LogStore] the log names contest "%s" and this ' +
                            'build did not accept it.', [string(valName)]);
               end;
            end
         (* A LOG THAT HAS NO CONTEST ROW, AND A SESSION THAT KNOWS THE ANSWER.

           EnsureOpen stamps the contest when a log is CREATED. Every log made
           by the New Contest dialog before that existed has no contest row at
           all, and could not acquire one: the only other writer is the QSO
           append, and a contest with no contest cannot log a QSO. Left alone
           they score every US callsign as DX, for good.

           So repair them -- but ONLY from something the program already
           believes, never from a guess. Contest is non-DUMMY here in exactly
           one case: the operator has just been through the New Contest dialog
           this session, which applied CONTEST a moment ago. That is the same
           information the running program is scoring with; writing it down
           makes the NEXT open work.

           NOT A HEURISTIC, and it was tempting to make one. The config table
           carries CONTEST NAME = 'ARRL-FD', which for this contest happens to
           equal the internal token -- and for others does not, because that
           row is the CABRILLO name. Recovering from it would be right often
           enough to be believed and wrong quietly. The file name is the same
           trap. Neither is used.

           NOTHING IS OVERWRITTEN. The arm above owns the case where the table
           already answered; this one runs only when it did not. *)
         else if (GRepository.LogContest = NoContest) and
                 (Contest <> NoContest) and
                 (not GReadOnly) then   (* a read-only log is never corrected *)
            begin
            GRepository.SetContest(Contest);
            (* See the note beside the stamp in EnsureOpen: SetContest does not
              commit, and an uncommitted write is rolled back at exit. *)
            GRepository.Commit;
            if logger <> nil then
               begin
               logger.Info('[LogStore] this log carried no contest -- ' +
                           'recorded it as %s, from the contest now open. ' +
                           'It was made before the log stored its own ' +
                           'contest, and would have scored every domestic ' +
                           'callsign as DX on its next open.',
                           [ContestId(Contest)]);
               end;
            end

         (* A TABLE THAT IS WRONG, AND A .cfg THAT SAYS SO -- 2026-09-14.

           THIS IS THE LAST THING KEEPING A .cfg NECESSARY, and it is not an
           ordering problem: contest_type is derived at IMPORT from the first
           record's ceContest ORDINAL, and a .TRW written under an older
           ContestType layout maps that ordinal to a different contest. The
           golden corpus carries one -- winter_fd_2025_w4ta is stamped
           ALRS-UA1DZ-CUP and its .cfg says WINTER FIELD DAY -- and the
           mismatch is permanent, because nothing ever revisited the stamp.

           THE ARM ABOVE THIS ONE ALREADY ESTABLISHES WHO IS RIGHT. It applies
           the table only when nothing else has answered, so reaching here with
           a non-dummy Contest that DISAGREES with the table means a contest
           .cfg set it -- which CommandCameFromContestCFG confirms rather than
           infers, so a contest set any other way this session does not
           silently rewrite a log.

           AND THIS IS THE WHOLE POINT OF "READ ONCE AND CONVERT". The .cfg is
           an import format: what it says is converted INTO the log, and the
           file is not consulted again. Leaving the stamp wrong means the file
           must be kept for ever, which is the thing E3 exists to end.

           NOTHING IS GUESSED. The value written is the contest the program is
           already scoring with. *)
         else if (Contest <> NoContest) and
                 (GRepository.LogContest <> Contest) and
                 CommandCameFromContestCFG('CONTEST') and
                 (not GReadOnly) then   (* a read-only log is never corrected *)
            begin
            if logger <> nil then
               begin
               logger.Warn('[LogStore] this log was stamped %s and its .cfg ' +
                           'says %s -- correcting the log. The stamp came ' +
                           'from a binary import, whose contest ordinal was ' +
                           'written under an older layout.',
                           [ContestId(GRepository.LogContest),
                            ContestId(Contest)]);
               end;
            GRepository.SetContest(Contest);
            (* See the note beside the stamp in EnsureOpen: SetContest does not
              commit, and an uncommitted write is rolled back at exit. *)
            GRepository.Commit;
            end;

         for i := 0 to rows.Count - 1 do
            begin
            cmd := rows.Names[i];

            (* Applied above, from the contest table. *)
            if cmd = 'CONTEST' then
               begin
               Continue;
               end;

            val := rows.ValueFromIndex[i];
            if cmd = '' then
               begin
               Continue;
               end;

            (* A MAIN-LOG COLUMN WIDTH IS NOT A SETTING, AND NOT AN ACTION.

              IT WAS REFUSED AS AN ACTION by the guard below, on every open,
              and that is why no width ever came back from a .db (tr4w.log,
              2026-11-06: '"COLUMN WIDTH CALLSIGN" is an action, not a setting
              -- ignored', for both corpus logs that hold such rows). That
              guard asks the settings object whether it can render the
              command, and the settings object owns no COLUMN WIDTH command --
              it is a pattern family CheckCommand matches by prefix -- so the
              answer was always no, and the row never reached the arm that
              reads it.

              ROUTED BEFORE THE GUARD, AND BEFORE THE NO-OP SKIP, which would
              compare with a rendering that does not exist. CheckCommand's arm
              puts it in ContestColumnWidths, where the main log grid reads it;
              one parser for a row and for a .cfg line. NOT COUNTED in
              Result, which startup reports as contest SETTINGS applied; the
              widths get their own line below. *)
            if IsColumnWidthCommand(cmd, columnToken) then
               begin
               CheckCommand(cmd, val, True);
               Continue;
               end;

            (* AN ACTION IS NOT A SETTING, AND APPLYING ONE HANGS THE PROGRAM.

              REMINDER is the case that found this. It is a COMMAND, not a
              value: applying it calls QuickEditResponse('Enter time for
              reminder') and waits for the operator (help.pas:642). In a
              headless /EXPORT that waits forever; in the interactive program it
              is worse, because the prompt takes the keyboard in the quick
              command window and the operator sees a log that has simply stopped
              accepting QSOs -- NY4I, 2026-09-02: "stuck at entering the zone 4".

              THE GUARD IS HERE, ON THE APPLY, AND NOT ONLY ON THE CAPTURE.
              CaptureConfiguration no longer stores these, but every log written
              before that fix already has them -- 410 rows including REMINDER
              and the two ctFreqList commands. Guarding only the writer would
              leave every existing log broken and unopenable, and the operator
              with no way to tell why. A reader that can be handed bad data has
              to defend itself.

              SAME QUESTION THE CAPTURE ASKS, so the two cannot drift: can this
              command's value be written down at all? If it cannot, it was never
              a setting and there is nothing here to restore. Reported once per
              command rather than silently, because a log carrying rows this
              build refuses is worth knowing about. *)
            CFGCommandValueAsString(cmd, renderable);
            if not renderable then
               begin
               if logger <> nil then
                  begin
                  logger.Warn('[LogStore] "%s" is an action, not a setting -- ' +
                              'ignored. It was captured by a build that should ' +
                              'not have stored it.', [cmd]);
                  end;
               Continue;
               end;

            (* CheckCommand WITH aApplyJSONOwned = TRUE -- the mechanism uCFG
               already provides for exactly this, in its own words:

                 "Default False keeps every existing caller, above all the ini
                  loader, exactly as it was. A trusted caller passes True and
                  the row behaves like any other."

               THE LOG IS THAT TRUSTED CALLER. csJSON means settings\tr4w.json
               owns the row, which is right for a STATION setting; CONTEST and
               the CATEGORY tags are properties of THIS CONTEST, and the log is
               where they now live.

               TWO WRONG ROUTES WERE TRIED FIRST, and both failed the same way.
               SetCFGCommandValue is the "operator changed a setting" path: it
               applies AND PERSISTS, and refuses csJSON outright with "Refusing
               to write tr4w.ini". ProcessConfigInstruction is the .cfg reader's
               line handler, and it calls CheckCommand with the default -- so it
               skips csJSON rows silently and returns True, reporting success
               for a command it did not apply.

               Measured with an emptied .cfg: CONTEST, CATEGORY-POWER,
               CATEGORY-OPERATOR, CATEGORY-BAND, CATEGORY-MODE and
               CATEGORY-TRANSMITTER were all refused, the contest was never set,
               and THE EXPORT PRODUCED NOTHING -- while the log held every one
               of those values.

               Nothing here needs persisting: the value came OUT of the log,
               which is where it is stored. What is wanted is the application
               only -- the same range checks, type conversion and crA hook a
               .cfg line gets. *)
            (* A SHORTSTRING, AND ITS ADDRESS -- NOT PAnsiChar OF AN AnsiString.

               CheckCommand declares its first parameter PAnsiChar and then
               compares with StrComp(@Command[1], ...) -- skipping a byte. That
               is only right if what was passed is a pointer to a SHORTSTRING,
               whose byte 0 is the length and whose first character is at [1].
               Every existing caller does that: ProcessConfigInstruction passes
               @ID with ID a ShortString.

               Handing it PAnsiChar of an AnsiString points at the first
               CHARACTER, so the comparison started one in: 'CONTEST' was
               matched as 'ONTEST', no row was found, and every command came
               back rejected -- with a warning that plausibly blamed the value.

               The declared type cannot catch this; both are PAnsiChar. *)
            (* ONLY WHAT ACTUALLY DIFFERS.

               Re-applying a command that already holds the stored value is not
               free, because a row's crA hook is not required to be idempotent
               and at least one is not. CONTEST's rebuilds the domestic-file
               name, and running it twice produced

                   dom\iaruhq.domiaruhq.dom

               -- the name appended to itself. The file could not be opened, the
               contest loaded no domestic data, and the export produced NOTHING.
               All seven settings had applied successfully; applying them was
               the problem.

               Skipping the no-ops also makes this a genuine no-op when the .cfg
               and the log agree, which is every log created by this build --
               and is why the corpus does not move. *)
            (* SKIP A NO-OP ONLY WHERE APPLYING IT REALLY WOULD BE ONE.

               A ROW WITH A crA HOOK DOES MORE THAN STORE A VALUE, and CONTEST
               is the one that matters: its hook runs FoundContest, which sets
               the Contest enum, ActiveExchange and the domestic file. The
               stored STRING can already match while none of that has happened
               -- which is precisely the state a log-backed contest starts in,
               because nothing parsed a .cfg to make it happen.

               MEASURED 2026-09-03: startup logged "the log applied 2 contest
               setting(s)" while the title bar showed NO CONTEST. CONTEST was
               counted here and skipped, so ActiveExchange stayed
               UnknownExchange; ProcessExchange's case has no else, so it
               returned False in silence and no QSO could be logged at all.
               The count was the most misleading part -- it reported success
               for the very row it had declined to apply.

               THE COMPARISON STAYS FOR ORDINARY SETTINGS, which is what it
               was added for: CONTEST's effect is NOT idempotent, and
               re-applying it appended to the domestic file name.

               'IS IT CONTEST' RATHER THAN 'IS ITS crA ZERO' -- 2026-09-14.
               The crA test named the hook table, and what it was really
               asking is whether re-applying this setting does something
               beyond assigning it. Of every setting in the program that was
               true of exactly one, and it is the one the note above is about;
               a property setter is idempotent by construction. Naming it
               says what the test is for, where a hook index only said where
               the answer was stored. *)
            (* A STATION FACT IS THIS CONTEST'S OVERRIDE -- design 7.12 -- and
              is routed BEFORE the no-op skip below. That skip compares with
              the STATION'S value; a stored MY STATE equal to it would be
              skipped, never become the override, and the next capture would
              rewrite the row as 'station' -- after which a Preferences edit
              of the station would silently change this contest. Recording an
              override assigns nothing and runs no setter, so it is safe
              unconditionally.

              A log written before 7.12 holds the same rows (source 'contest',
              from a .cfg or the New Contest dialog), so it reads exactly as
              it did: the contest's value in force. A log with no such row
              resolves to the station's value, as it always did. *)
            (* APPLIED ABOVE, BEFORE THE CONTEST (2026-10-23) -- see there. *)
            if Settings.CommandIsContestOverridable(cmd) then
               begin
               Continue;
               end;

            if (CFGCommandValueAsString(cmd) = val) and
               (not UnicodeSameText(cmd, 'CONTEST')) then
               begin
               (* NOTHING TO ASSIGN, BUT THE STATEMENT STILL STANDS. Every row
                 that reaches here is one (see KeepOnlyStatements above), and
                 a CheckCommand would have recorded it as such -- skipping the
                 assignment must not skip that, or the next capture would
                 delete a statement because it happened to match. A no-op for
                 a setting that is not contest-scoped. *)
               Settings.SetCommandStated(cmd, True);
               (* AND A STATION-SCOPED ONE IS STILL THE CONTEST'S: its station
                 value is kept, so a Preferences edit later changes the station
                 and not this contest (2026-11-15). Equal now, so the kept value
                 is the station's. *)
               Settings.KeepStationValue(cmd);
               inc(Result);
               Continue;
               end;

            (* THE STORED STRINGS AS THEY ARE (issue 302). They were narrowed
               to ShortString here, so a stored value longer than 255
               characters came back cut on every open (reasoned, not measured:
               a later capture would then store the cut copy). CheckCommand takes
               strings, so there is nothing to convert and no buffer to
               zero-fill. ApplyContestStatement, the one door that keeps the
               station's value first (2026-11-15). *)
            if ApplyContestStatement(cmd, val) then
               begin
               inc(Result);
               end
            else
               begin
               (* Reported rather than skipped in silence: a command the log
                  carries and this build will not accept is either a setting
                  withdrawn since the log was made or a value out of range, and
                  both are things an operator would want to know rather than
                  discover by its absence. *)
               if logger <> nil then
                  begin
                  logger.Warn('[LogStore] the log sets %s = %s and this build ' +
                              'would not accept it. The command is left at ' +
                              'its current value.',
                              [cmd, val]);
                  end;
               end;
            end;
      finally
         secrets.Free;
         retired.Free;
         dropped.Free;
         rows.Free;
      end;

      (* SAID, so a restored width is visible in tr4w.log rather than only by
        its absence of a warning. *)
      if (ContestColumnWidths.EntryCount > 0) and (logger <> nil) then
         begin
         logger.Info('[LogStore] %d main-log column width(s) restored from the log',
                     [ContestColumnWidths.EntryCount]);
         end;

      (* AND NOW THE CALLSIGN IS SETTLED, SO DERIVE FROM IT -- 2026-09-14.

        THIS IS WHAT KEPT THE .cfg NECESSARY, and it is an ORDERING problem
        rather than a missing setting: every command in the file IS captured
        and applied.

        MY COUNTRY, MY CONTINENT and MY ZONE are DERIVED from MY CALL through
        CTY.DAT unless the operator stated them. While a .cfg supplied the
        callsign, that derivation happened during config load, before anything
        that reads it. Now the callsign arrives HERE, from the log -- and the
        config table has no ordering, so FCONTEST can run (because CONTEST was
        applied) while My.Call is still empty, derive from nothing, and leave
        the zone at its declared default.

        MEASURED, cqww_ssb_2025_ny4i: every sent exchange read `59 15` instead
        of `59 05`. That .cfg does not name a zone at all -- NY4I's zone 5 was
        derived from NY4I -- so no amount of capturing would have fixed it.

        ONCE, AT THE END, rather than after each row: the routine reads the
        WasSet flags itself, so an operator who stated a country or a zone is
        not overruled, and running it once when every source has contributed
        is the definition of "settled". *)
      if Settings.My.Call <> '' then
         begin
         RecalculateMyCountryContinentAndZoneNew(
            CallString(UTF8Encode(Settings.My.Call)));
         end;

      (* THE MEMORIES THE OPERATOR EDITED -- Q113, LAST, AND THAT IS THE POINT.

        D7 kept an operator's Alt-P edit across a restart: the dialog wrote it
        to the contest .cfg's [Messages] section and ReadInConfigFile applied
        it again at start-up (C:\TR4W uEditMessage.pas:236/249). A contest is
        its SQLite file now, so the log's message table is where it lives.

        HERE, BECAUSE EVERY DEFAULT WRITER HAS RUN BY NOW. The contest was set
        up above -- by the .cfg read earlier, or by CONTEST from the contest
        table -- and its set-up writes its default memories and, before that,
        forgets any statement made under another contest. Restoring earlier
        would be forgotten or overwritten. Restored through LogCW's Q9 latch,
        so a later re-selection of THIS contest keeps the edits too: one rule
        for a re-select and for a restart, not two. *)
      i := RestoreEditedMessageMemories(GRepository);
      if (i > 0) and (logger <> nil) then
         begin
         logger.Info('[LogStore] %d function-key memory(ies) the operator ' +
                     'edited restored from the log', [i]);
         end;

      (* THE SENT YEAR OF THE ROWS A SCHEMA-8 MIGRATION FOUND -- issue 300.
        HERE, after the set-up, because only now is the year this contest
        sends known; once, because the migration's mark is deleted with the
        fill. A read-only open leaves the mark for the next writable one. *)
      if not GReadOnly then
         begin
         BeginMainWrite;
         if not uContestFactory.SessionLicenseYearSent(ContestIdentity(Contest), year) then
            begin
            year := NO_RECEIVED_YEAR;
            end;
         i := GRepository.BackfillYearSent(year <> NO_RECEIVED_YEAR, year);
         if i >= 0 then
            begin
            GRepository.Commit;
            if logger <> nil then
               begin
               logger.Info('[LogStore] schema 8: %d QSO(s) given the licence year ' +
                           'this contest sends (%d), once', [i, year]);
               end;
            end;

         (* AND THE SCHEMA-9 COLUMNS OF THE ROWS THAT HAD ALREADY CAPTURED A
           STATION, for the same reason and in the same place: those rows
           exported the contest's name, class, check, precedence, postal code
           and FOC number as they stand now, and the fill freezes exactly
           that. Without it a captured row reads NULL there -- unknown -- and
           exports a blank. Once: the mark goes with the fill. *)
         i := GRepository.BackfillStationFacts(LogStoreCurrentMyFacts);
         if i >= 0 then
            begin
            GRepository.Commit;
            if logger <> nil then
               begin
               logger.Info('[LogStore] schema 9: %d QSO(s) that recorded their station ' +
                           'given this contest''s name, class, check, precedence, ' +
                           'postal code and FOC number, once', [i]);
               end;
            end;

         (* AND WHETHER THE CONTEST CREDITS EACH ROW -- log schema 10, for a
           log the migration or the .TRW import marked. HERE, for the same
           reason as the two above: the rule is the set-up contest's, and the
           host-area half needs its entrant, settled above. ActiveContest
           refreshes the session object's station first, as every scoring
           request does; StampOffContest then judges each row through
           LoggedQSOContest -- the question every export asked of the row
           until now, so the stamp freezes exactly what was exported. Once:
           the mark goes with the stamp. Read-only leaves the mark, and the
           rows read as ordinary QSOs until a writable open stamps them. The
           station is refreshed only when there is a stamp to make: on every
           other open this costs nothing and touches no object. *)
         if GRepository.SessionValue(LOG_OFF_CONTEST_BACKFILL_KEY) <> '' then
            begin
            ActiveContest(Contest);
            end;
         i := GRepository.BackfillOffContest(@StampOffContest);
         if i >= 0 then
            begin
            GRepository.Commit;
            if logger <> nil then
               begin
               logger.Info('[LogStore] schema 10: %d QSO(s) the contest''s own rule ' +
                           'does not credit stored as such, once', [i]);
               end;
            end;

         (* AND THE RECEIVED MEMBER NUMBER INTO ITS OWN COLUMN -- issue #486,
           a data step with no schema change, so it takes its own backup and
           marks itself done in session_state. CWT, Marconi Day and FOC
           Marathon only; a read-only open leaves it for a writable one. *)
         MoveOldMemberNumbers;
         end;
   except
      on E: Exception do
         begin
         Disable('applying the contest configuration', E);
         Result := 0;
         end;
   end;
end;

function LogStoreEnsureOpen: boolean;
var
   rebuilt: boolean;
begin
   Result := EnsureOpen(rebuilt);
end;

(* WHAT THE CONTEST'S CONFIGURATION IS WHEN THE OPERATOR STOPS.

  The capture at creation records what the contest STARTED as. An operator who
  changes QSO POINT METHOD, or edits an F-key memory, halfway through has
  changed the contest's configuration, and the log has to carry the new value or
  it is not self-describing.

  ON CLOSE RATHER THAN ON EVERY CHANGE, and the limitation is worth stating
  plainly: SetCFGCommandValue is called from dozens of places, several of them
  DURING config load, so hooking it would mean writing to the store before it is
  open and re-recording the file the load just read. Closing is the one moment
  the configuration is definitely settled.

  THE COST IS A CRASH. Kill TR4W mid-contest and the settings changed in that
  session are not in the log, though every QSO is -- QSOs are committed as they
  are made. Recording changes as they happen is the fix, and it belongs with
  the settings work rather than here.

  TWO KINDS ARE RECORDED AS THEY HAPPEN ALREADY, through
  LogStoreRecordContestStatement: the Cabrillo summary window's categories
  (Q61) and an accepted function-key memory edit (R2, 2026-10-23). For those
  this capture is reconciliation, and rewrites what is already there. *)
procedure CaptureConfigurationOnClose;
var
   attempt: integer;
begin
   (* A BATCH EXPORT DOES NOT REWRITE THE LOG IT IS EXPORTING.

     The program already says so at startup -- "batch /EXPORT: settings are
     READ-ONLY for this run" -- and this was quietly contradicting it, writing
     roughly four hundred config rows into the log on the way out of a run
     whose whole purpose is to read.

     IT WAS ALSO MAKING THE GOLDEN CORPUS FLAKY. A different set aborted on
     every run once the capture started happening, because each of the thirteen
     exports now did a few hundred extra writes at close and the next run read
     back whatever that left. A regression oracle that changes its answer
     between runs is worse than no oracle.

     THE CAPTURE IS FOR AN INTERACTIVE SESSION, where the operator has actually
     changed something. *)
   if tSilentExport then
      begin
      Exit;
      end;

   if (GRepository = nil) or GDisabled then
      begin
      Exit;
      end;
   if LogStoreIsReadOnly then
      begin
      if logger <> nil then
         begin
         logger.Info('[LogStore] the log was opened read-only, so the configuration ' +
                     'is not recorded on close');
         end;
      Exit;
      end;

   (* TRIED LOG_WRITE_ATTEMPTS TIMES WHEN THE LOG IS BUSY, after ending the
     read transaction sqldb left open (BeginMainWrite) -- the stale snapshot
     that failed at 10:43:25 on 2026-10-31 with the worker already stopped.
     Then a warning, and the program closes: QSOs are committed as they are
     made, and only this session's setting changes go unrecorded. *)
   for attempt := 1 to LOG_WRITE_ATTEMPTS do
      begin
      try
         BeginMainWrite;
         (* AND THIS ONE IS NOT A CONVERSION. It runs on every clean exit of an
           interactive session and records what the session ENDED with, so an
           operator checking whether the import re-ran can tell the two apart by
           the reason rather than by the line number. *)
         CaptureConfiguration('recorded on exit -- the settings this session ended with');
         Exit;
      except
         on E: Exception do
            begin
            (* Reported, not raised: this runs while shutting down, and a failure
               to record a setting must not stop the program closing its log. *)
            if SQLiteIsBusy(E) then
               begin
               RollBackAfterBusy;
               (* Only a stale snapshot is worth another try; a lock that
                 outlasted the busy wait is not, and closing must not freeze. *)
               if (attempt = LOG_WRITE_ATTEMPTS) or
                  (not SQLiteIsStaleSnapshot(E)) then
                  begin
                  if logger <> nil then
                     begin
                     logger.Warn('[LogStore] the configuration was not recorded on ' +
                                 'close: the log stayed locked (%s). QSOs are ' +
                                 'unaffected; this session''s setting changes are ' +
                                 'not in the log.', [E.Message]);
                     end;
                  Exit;
                  end;
               end
            else
               begin
               if logger <> nil then
                  begin
                  logger.Error('[LogStore] the configuration could not be recorded ' +
                               'on close: %s -- %s. QSOs are unaffected.',
                               [E.ClassName, E.Message]);
                  end;
               RollBackAfterBusy;
               Exit;
               end;
            end;
      end;
      end;
end;

function LogStoreCheckLockState(out aReport: string): boolean;
var
   dbName, sidecars, overdue, detail: string;
   probe: TLogLockProbe;
   i: integer;
begin
   Result := True;
   aReport := '';
   if (GDatabase = nil) or (not GDatabase.IsOpen) then
      begin
      aReport := SLogCheckLockNoLog;
      Exit;
      end;
   dbName := GDatabase.FileName;

   (* THE SIDECARS FIRST: a probe connection that is the last to close can
     checkpoint and remove the -wal, and this reports what was there. *)
   sidecars := '';
   for i := Low(LOG_SIDECAR_SUFFIXES) to High(LOG_SIDECAR_SUFFIXES) do
      begin
      if FileExists(dbName + LOG_SIDECAR_SUFFIXES[i]) then
         begin
         sidecars := sidecars + ' ' + LOG_SIDECAR_SUFFIXES[i];
         end;
      end;

   overdue := LogWatchLongTransactions(GetTickCount64, LOG_WATCH_THRESHOLD_MS);
   if overdue <> '' then
      begin
      Result := False;
      aReport := aReport +
                 UnicodeFormat(SLogCheckLockOverdue,
                        [integer(LOG_WATCH_THRESHOLD_MS div 1000), overdue]) +
                 sLineBreak;
      end
   else
      begin
      aReport := aReport +
                 UnicodeFormat(SLogCheckLockNoOverdue,
                        [integer(LOG_WATCH_THRESHOLD_MS div 1000)]) +
                 sLineBreak;
      end;

   (* A SHORT WAIT, not the open's: a check must not freeze the window. *)
   probe := ProbeLogWriteLock(dbName, 250, detail);
   case probe of
      llpFree:
         begin
         aReport := aReport + SLogCheckLockFree + sLineBreak;
         end;
      llpHeld:
         begin
         Result := False;
         if overdue <> '' then
            begin
            aReport := aReport + SLogCheckLockHeldHere + sLineBreak;
            end
         else
            begin
            aReport := aReport + SLogCheckLockHeldElsewhere + sLineBreak;
            end;
         end;
      llpUnknown:
         begin
         Result := False;
         aReport := aReport + UnicodeFormat(SLogCheckLockProbeFailed, [detail]) + sLineBreak;
         end;
   end;

   if sidecars <> '' then
      begin
      aReport := aReport + UnicodeFormat(SLogCheckSidecarsPresent, [Trim(sidecars)]) +
                 sLineBreak;
      end
   else
      begin
      aReport := aReport + SLogCheckNoSidecars + sLineBreak;
      end;

   aReport := aReport + UnicodeFormat(SLogCheckWatchdogCount, [LogWatchInterventionCount]);
   if LogStoreIsReadOnly then
      begin
      aReport := aReport + sLineBreak + UnicodeFormat(SLogCheckReadOnly, [ReadOnlyReasonText]);
      end;
end;

procedure LogStoreClose;
begin
   if externalLogger <> nil then
      begin
      externalLogger.LogClosed;
      end;
   CaptureConfigurationOnClose;
   FreeAndNil(GRepository);
   FreeAndNil(GDatabase);
   ClearContestHeader;

   (* The last contact logged was in THAT log -- LogStoreReadLastLoggedQSO. *)
   GLastLoggedGuid := '';

   (* The closed log's main-log widths go with it -- see the open's replay. *)
   if ContestColumnWidths <> nil then
      begin
      ContestColumnWidths.Clear;
      end;
end;

(* THE SCHEMA 6 MIGRATION'S QUESTION, ANSWERED BY THE CONTEST REGISTRY --
  issue 298, stage 1. uLogDatabase is a leaf and cannot ask the registry,
  so it asks this (LogContestKeepsYearInZone, assigned below). aContestType is
  the contest row's text: the contest's ID, or a legacy spelling, both of
  which uContestNames.ContestFromName reads; anything else is NoContest and
  answers False. The rule itself is ContestKeepsYearInZoneSlot -- the same
  one the .TRW import applies, and since schema 7 (stage 2) the class's
  stated ReceivedYearKind; asked of every log below 7, for the re-carry. *)
function ContestTypeKeepsYearInZone(const aContestType: string): boolean;
begin
   Result := ContestKeepsYearInZoneSlot(uContestNames.ContestFromName(aContestType));
end;

initialization
   (* Every TLogDatabase.Open in a program that links the store migrates with
     this answer -- the store's own, the WRL worker's, the tests'. *)
   LogContestKeepsYearInZone := ContestTypeKeepsYearInZone;

(* A BACKSTOP FOR THE EXIT PATHS THAT ARE NOT tr4w_ShutDown.

  THE TWO EXITS ARE NOT THE SAME AND NEITHER COVERS THE OTHER. The interactive
  program leaves through ExitProcess, which runs NO finalization at all -- so
  this section is dead on that path and the explicit call in tr4w_ShutDown is
  the one that works. The headless modes leave through Halt (/EXPORT, /RESCORE,
  /IMPORTLOG and the startup refusals), which DOES run finalization but never
  reaches tr4w_ShutDown -- so there the explicit call is the dead one and this
  section is what closes the database.

  Corpus runs are the headless case, and they were leaving a -wal behind on
  every one of the thirteen logs.

  SAFE TO RUN TWICE: LogStoreClose is FreeAndNil throughout and
  CaptureConfigurationOnClose returns immediately once GRepository is nil. *)
finalization
   try
      LogStoreClose;
   except
      on E: Exception do
         begin
         (* Finalization order is not ours to choose and a unit this one
           depends on may already be gone. A crash HERE loses the whole
           run for a close that has usually already happened in
           tr4w_ShutDown. *)
         end;
   end;

end.
