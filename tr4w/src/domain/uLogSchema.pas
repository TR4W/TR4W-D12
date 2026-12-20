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

(* ===========================================================================
  TR4W CONTEST LOG SCHEMA -- the DDL, and the reasoning behind its shape.

  Settled in docs\SQLITE_LOG_SCHEMA_PLAN.md; all eleven open questions were
  answered by NY4I on 2026-08-29.  This unit is the SINGLE SOURCE of the DDL.
  The plan document described it shipping as a separate schema.sql; it does not,
  and that is deliberate -- a .sql file plus a Pascal copy is two definitions of
  one thing, and this tree has been bitten by exactly that often enough to have
  a rule about it (CLAUDE.md: "copies drift, and the drift is invisible").
  The reasoning below is what the .sql file existed to carry, and it carries it
  here, where the code that executes it can be read beside it.

  WHY THIS IS FLAT AND NOT NORMALISED, since that is the first thing a reader
  will want to argue with.  NY4I asked for this to be written down where it
  will be found: "somebody reading this six months from now on GitHub will
  think we had no knowledge of what a relational database was."

  The obvious relational design gives each QSO a set of exchange elements in a
  child table -- exchange_element(qso_id, key, value) -- because a contest
  exchange is a variable set of fields and that is what a child table is for.
  It was considered and REJECTED.  This is a deliberate choice, not an omission.

  WHAT WE MEASURED.  TR4W's ExchangeType enum (src\VC.pas) has 61 members, and
  they are composed from 29 distinct elements.  RST appears in 36 of the 61,
  QTH in 24, serial in 23, and then a long tail: one exchange type each uses the
  Russian district, the French department, an IARU society, a Ten-Ten number.
  The set is not open-ended and it is not large.  It is 29 columns, and it has
  been roughly this size for 25 years and 120-plus contests -- the predecessor
  binary record (ContestExchange) carried about twenty of them as fixed fields
  and covered every contest TR4W has ever supported.

  WHAT NORMALISING WOULD BUY: adding an exchange element needs no schema
  migration.

  WHAT IT WOULD COST: every read.  A dupe check, a multiplier lookup, the
  editable log and Cabrillo export all want a QSO as ONE ROW.  Against a child
  table each becomes a join with a pivot, values lose their types (a zone is an
  INTEGER in one row and a callsign is TEXT in the next, in the same column),
  and nothing can be constrained or indexed usefully.  That is the EAV pattern.
  It is a reasonable design when the attribute set is genuinely unbounded or
  user-defined.  Ours is neither: it is enumerated in VC.pas and changes when a
  new contest is added, which is a code change anyway.

  THE SIZE ARGUMENT DOES NOT APPLY EITHER WAY.  A contest log is about 10,000
  rows at the extreme; the largest in our regression corpus is 78 KB.  An unused
  column costs one byte per row.  Neither design would be measurably faster;
  this is a decision about clarity and correctness, not performance.

  THE ONE HATCH: rcvd_extra is a JSON column for elements we do not model --
  imported foreign fields, experiments.  NOTHING IN SCORING, MULTIPLIERS OR
  CABRILLO EXPORT MAY READ IT.  When something needs to, that is the signal to
  give the element a real column.  If rcvd_extra ever grows a consumer, the rule
  has been broken and the fix is a column, not a query.

  WHY THERE IS NO multipliers TABLE.  It would be a cache of something the qso
  rows already say, and a cache that can disagree with the log is a contest
  logger showing the wrong score.  Multipliers are derived by query (question 3).

  WHY SOME VALUES APPEAR TWICE, as rcvd_* and cty_*: what the other station SENT
  and what CTY.DAT guessed from his prefix are different facts, and in a zone
  contest the sent one is the only correct one.  The copied value OUTRANKS the
  derived one wherever both exist.

  EVENT SOURCING IS THE POINT, NOT A FEATURE.  Nothing on the contest row is
  re-read from configuration at export: that is TR4W-D12 issue #2.  Two of the
  four corpus known-divergences are this defect
  (tr4w\test\corpus\known-divergences.txt), and storing what was SENT per QSO is
  their fix.  Note the trap recorded there: MyZone is one global serving both
  the CQ and the ITU zone, so storing "MyZone" would store the wrong number.
  Store what was sent.

  THE CONTEST CONFIGURATION LIVES HERE TOO, AND THE .cfg FILE GOES AWAY.
  NY4I, 2026-09-01: "the configuration info for a database should go into the
  database file too. That includes anything that goes into the .CFG file
  including Program Messages (Alt-P)... when done, the .cfg file should not be
  necessary."  That was always the destination -- CLAUDE.md has said since
  2026-08-21 that the contest .cfg is exempt from the JSON move because it is
  going to an SQLite3 contest file -- and this is what it means concretely.

  AND config IS KEY/VALUE, WHICH IS THE OPPOSITE OF WHAT THE ESSAY ABOVE ARGUES
  FOR THE EXCHANGE.  Both are right, and the difference is the whole point:

    the QSO exchange   a FIXED, ENUMERATED set (61 exchange types built from 29
                       elements, VC.pas), each with a type, each joined,
                       filtered, indexed and exported.  Columns.
    the configuration  ALREADY a key/value store.  CommandsArray IS the parser:
                       every key is an editable "command" with no cross-key
                       invariant and no validation, nothing joins on a config
                       key, and it is read once at load.  A key/value table is
                       not a compromise here, it is the honest shape.

  Applying the column argument to configuration would give 415 columns that
  nothing queries; applying the key/value argument to the exchange gives EAV on
  the hot path.  The test is not "which pattern is nicer", it is whether the set
  is enumerated AND queried.

  DO NOT DERIVE "WHAT IS CONTEST-SCOPED" FROM crC: 1.  Measured 2026-09-01: 29
  of the 415 CFGCA rows carry crC: 1, and that byte means "SaveNewContest writes
  this", NOT "this belongs to a contest".  The shipped Idaho QSO Party .cfg sets
  EXCHANGE RECEIVED, DOMESTIC MULTIPLIER, QSO POINT METHOD, MULT BY BAND and
  CONTEST TITLE -- and ALL FIVE ARE crC: 0.  They are what makes a contest a
  contest, and a design that took the 29 as the definition would drop the
  exchange, the multiplier rule and the scoring while looking principled.

  The reader has always accepted any of the 415; only the writer is narrow.  So
  config holds WHATEVER THE CONTEST SETS, which is the other reason it cannot be
  columns.

  WHY config CARRIES A source COLUMN, since a key/value table usually should
  not.  uCFG.pas implements station-defaults <- contest-overrides: "AN EXPLICIT
  CONTEST .cfg LINE BEATS THE STORED VALUE, while that contest is loaded", and
  LEADING ZEROS is the live example -- six real contest configs set it and a
  serial-number contest must not be overruled by a station preference.  That
  rule is currently implemented by NOTICING A LINE IN THE FILE.  Delete the file
  and the signal goes with it unless the database records where the value came
  from.  source is that signal, and it is load-bearing rather than metadata.

  THE COMMENTS INSIDE THE CREATE STATEMENTS ARE NOT DECORATION EITHER.  SQLite
  keeps the CREATE text verbatim in sqlite_master, so they survive into every
  log file -- someone opening a .db in a SQLite browser five years from now
  reads them without this repository.  Comments BEFORE a statement do not
  survive, which is why the essay above is a Pascal comment and the per-column
  notes are not.
  =========================================================================== *)
unit uLogSchema;

{$I ..\tr4w.inc}

interface

const
   (* MOVED HERE FROM uLogDatabase ON 2026-09-02, beside user_version, because
     the two are the same kind of fact: a stamp in the file header that says
     what this database IS. Its old home linked sqldb, which meant asking "is
     this one of our logs" pulled in the whole database layer -- and the
     question is asked, deliberately, of files we do NOT want to hand to that
     layer. See uContestFileKind. *)
   (* PRAGMA application_id -- four bytes at offset 68 of every log we create,
     which is 'TR4W' in ASCII.  Taken from TR4QT, which uses 0x54523451 ('TR4Q')
     for the same purpose (Database.h:49) and refuses to open a database whose
     id is set to something else (Database.cpp:161).

     WHY IT IS WORTH THE FOUR BYTES.  Without it, "is this file one of ours"
     can only be answered by opening it and guessing from the tables present,
     and question 8 settled that a TR4QT log is NOT an interop target -- so the
     two must be distinguishable rather than merely different.  It also makes
     the file identifiable to `file`, to SQLite's own tooling and to anyone
     staring at a hex dump five years from now.

     NOT MENTIONED IN THE PLAN DOCUMENT, and found by reading TR4QT at NY4I's
     suggestion on 2026-09-01. *)
   LOG_APPLICATION_ID = $54523457;   (* 'TR4W' *)

   (* PRAGMA user_version in every log we create.  Bump ONLY with a migration
     step, and read docs\SQLITE_LOG_SCHEMA_PLAN.md section 8 first: an added
     column is ALTER TABLE ADD COLUMN guarded by PRAGMA table_info, not a
     rebuild. A REMOVED column is the other way round: a rebuild, never
     DROP COLUMN -- see 11 below. *)
   (* 2 SINCE 2026-09-12: the session_state table arrived with the removal
     of the .RST restart file. TLogDatabase.MigrateSchema creates it in an
     existing log; see there for why an added TABLE is safe to do on open
     where an added column would want more care. *)
   (* contest.last_opened_at WAS REMOVED FROM THE DDL ON 2026-10-16 (NY4I,
     Q100) WITHOUT A VERSION BUMP, and that is deliberate. Nothing ever
     wrote or read it -- every corpus fixture holds NULL there -- so its
     absence changes nothing any build reads, and a log made either way
     opens in every build. A bump would have made each log this build
     touches unopenable by every earlier one, for a NULL.

     And a migration would not even have removed the false claim. Measured
     on SQLite 3.42: ALTER TABLE DROP COLUMN cuts from the column's name to
     the next column's name, so the stored CREATE text KEEPS the comment
     above the column ("written every time the log is OPENED") and LOSES the
     one after it. Only a table rebuild removes it, which is a plan, not a
     migration line.

     So a log created before that date still carries the column, NULL, and
     that stale comment in its sqlite_master text. Leave it. If a column of
     that name is ever wanted, ADD it guarded by PRAGMA table_info, as the
     rule above already requires -- the old files have it already. *)
   (* 3 SINCE 2026-10-18 (NY4I, ruling E): the QSO records OUR station as it
     was for that QSO -- the my_* columns listed in LOG_V3_QSO_COLUMNS, and
     my_source, which says whether they were captured at all. my_county,
     my_grid and my_state were already in the v1 DDL; nothing wrote them.

     THE CONSEQUENCE, ACCEPTED BY NY4I: VerifyIdentity refuses a log whose
     user_version is above the build's own, so A LOG THAT A SCHEMA-3 BUILD
     HAS OPENED CAN NO LONGER BE OPENED BY ANY EARLIER 5.0.x BUILD. Opening is
     enough: TLogDatabase.Open migrates. Keep a copy of a log before trying a
     new build on it if an older build must read it again. *)
   (* 4 SINCE 2026-10-23 (Q113): message.edited -- which function-key
     memories the OPERATOR edited, so those, and only those, come back when
     the log is opened (LOG_V4_MESSAGE_COLUMN). The same consequence as 3: a
     log a schema-4 build has opened is refused by every earlier build. *)
   (* 5: durable external-logger delivery, scoped to destination and contact.
      As with earlier versions, older builds refuse a migrated database. *)
   (* 6 SINCE 2026-11-12 (issue 298, stage 1): qso.rcvd_year -- the received
     year (first licensed, or years licensed), a standard exchange field of
     its own instead of the zone slot (LOG_V6_QSO_YEAR_COLUMN). The migration
     carries an existing log's years from rcvd_zone, for a contest that keeps
     its year there only (TLogDatabase.MigrateSchema). Schema 5 SHIPPED in
     5.0.37, so a log this build has opened is refused by 5.0.37 and every
     earlier build -- the same consequence as 3 and 4. *)
   (* 7 SINCE 2026-11-12 (issue 298, stage 2): NO SHAPE CHANGE -- a re-carry.
     Through stage 1 the zone column was authoritative and rcvd_year a copy
     that Edit QSO and the ADIF import could leave stale (an edit saved a new
     zone beside the old year). Stage 2 moves the readers to rcvd_year, so a
     log below 7 of a contest that receives a year has rcvd_year SET FROM
     rcvd_zone, every row, overwriting (TLogDatabase.MigrateSchema). From 7
     on, StoreLicenceYear writes both and rcvd_year is what is read. A log of
     any other contest is only re-stamped. *)
   (* 8 SINCE 2026-11-13 (issue 300, NY4I): qso.year_sent -- the licence year
     THIS QSO SENT, as the contest sends it (85, 1985, or a count), NULL when
     the contest sends none (LOG_V8_QSO_YEAR_SENT_COLUMN). A QSO record depends
     on nothing but its own row: the export used to send the contest's CURRENT
     year for every logged QSO. Schema 7 SHIPPED in 5.0.40, so a log this
     build has opened is refused by 5.0.40 and every earlier build. The
     migration adds the column and MARKS the log for the one-shot backfill
     (LOG_YEAR_SENT_BACKFILL_KEY); the store runs it once the contest is set
     up, because only then is the contest's year known. *)
   (* 9 SINCE 2026-11-17 (NY4I: "ALL MY_ VALUES GET WRITTEN TO THE QSO
     RECORD"): the six station facts the my_* columns did not yet hold --
     my_name, my_fd_class, my_check, my_prec, my_postal_code, my_foc_number
     (LOG_V9_QSO_COLUMNS). Until now the export rebuilt them from TODAY's
     settings for every QSO, so a Sweepstakes precedence changed after
     logging rewrote what every past QSO claimed to have sent. Schema 8
     SHIPPED (issue 300), so a log this build has opened is refused by every
     earlier build. The migration adds the columns and, when the log holds a
     row that already CAPTURED its station (my_source not NULL), marks it for
     the store's one-shot backfill (LOG_STATION_FACTS_BACKFILL_KEY): those
     rows exported the contest's current value for these six, and the
     backfill freezes exactly that. A never-captured row needs nothing -- it
     falls back to the session, as ever. *)
   (* 10 SINCE 2026-11-19 (NY4I: an X-QSO decided by the contest's
     band/mode/host rule is STORED when the QSO is logged; "otherwise we have
     business rules being derived at cabrillo generation"): qso.is_off_contest
     (LOG_V10_QSO_OFF_CONTEST_COLUMN) -- the contest's rule refuses this QSO.
     A DERIVED AND STORED value like qso_points and the mult_* flags: set
     where a QSO is logged, rescored, imported or saved from Edit QSO, and read
     -- never re-derived -- by the exports, the grids, search and Edit QSO.
     NOT is_xqso: that is the operator's statement and stays his, so a rule
     that changes can still release a QSO at the next rescore. Schema 9
     SHIPPED, so a log this build has opened is refused by every earlier
     build. The migration adds the column (0 in every row) and, when the log
     holds a QSO, marks it for the store's one-shot stamp
     (LOG_OFF_CONTEST_BACKFILL_KEY): only the set-up contest can judge a row,
     and a domain unit cannot see the contest factory. *)
   (* 11 SINCE 2026-11-19 (issue 94, NY4I: my_* is OUR station, rcvd_* the
     worked one, "as long as that is consistent, I do not see why we would
     keep those fields"): SIXTEEN qso COLUMNS THAT NO BUILD EVER WROTE OR READ
     ARE REMOVED (LOG_V11_DROPPED_QSO_COLUMNS) -- the typed received-QTH
     kinds, which the record never carried (it has one polymorphic QTHString,
     stored as rcvd_qth), the two WSJT-X dB reports and the CTY.DAT ITU zone.

     THE FIRST REMOVAL, AND IT IS A TABLE REBUILD, NOT ALTER TABLE DROP
     COLUMN. DROP COLUMN needs SQLite 3.35, and the Linux tarball and macOS
     use the system library, whose version this program does not choose; it
     fails on 3.42 and the distro library after it around comment-only lines
     (issue #141, see the note inside LOG_QSO_TABLE); and where it works it
     cuts the stored CREATE text mid-comment. The rebuild (MigrateSchema)
     renames the old table, creates LOG_QSO_TABLE verbatim, copies every kept
     column by name, keeps the AUTOINCREMENT high-water mark, drops the old
     table and recreates LOG_QSO_INDEXES -- one transaction, one commit, like
     every migration. So a migrated log's qso table is the new one, byte for
     byte. Schema 10 is in the v5.0.43 and v5.0.44 tags (draft releases on
     2026-11-19), so logs stamped 10 exist; a log this build has opened is
     refused by every earlier build. *)
   (* 12 SINCE 2026-11-19 (issues 133 and 87, NY4I: one log for the whole
     event, each QSO stamped with the place it was sent from; my_state stays
     the primary subdivision and a district that is no county goes in the
     sent exchange only): qso.my_rover_qth (LOG_V12_QSO_ROVER_QTH_COLUMN) --
     the contest's own place (a county code, a Hawaii district) a ROVER sent
     this QSO from; NULL when the station was not roving, which is every row
     an earlier build wrote. Carried on the record (ContestExchange.ceRoverQTH),
     so the loader, the rescore and the dupe key read it like any other field,
     and UPDATABLE like it. No backfill: NULL is the truth for every older row.
     The migration only adds the column (or, from below 11, the rebuild's new
     table already has it). *)
   (* 13 SINCE 2026-11-20 (issues 133 and 87, NY4I's rulings of that day):
     two my_* columns, LOG_V13_QSO_COLUMNS.
       my_sent_unit     THE UNIT THIS QSO WAS SENT FROM -- the contest's own
                        place (a county code KIN, ALB; a Hawaii district KOH)
                        that the exchange carried. The export's sent slot
                        reads it. It lets my_state be the host's PRIMARY
                        subdivision (NY, HI) and my_county the unit's ADIF
                        county (NY,Kings) for an in-state party QSO, which
                        until 13 held the county code in my_state ("ALB is
                        not even a state but a county").
       my_rover_places  EVERY place of the rover's operation when the QSO was
                        logged, '/'-joined in the order chosen (KIN/QUE). The
                        Cabrillo and on-air call is ASSEMBLED from my_call
                        (the call SETTING as set, VE3FRV/W2) and these
                        (VE3FRV/W2/KIN/QUE); ADIF writes my_call alone.
     NULL in every older row, and both mean "as before": a row with no
     my_sent_unit sends its my_state, and a row with no my_rover_places signs
     its my_call as stored -- so a schema-12 rover row, whose my_call already
     holds NY4I/KIN/QUE, exports exactly as it did. No row is rewritten. Both
     are station facts (QSO_MY_COLUMNS), written at insert and by an edit of
     our station, never by an ordinary update. *)
   (* 14 SINCE 2026-11-23 (the ALL JA, NY4I's decision of that day): two my_*
     columns, LOG_V14_QSO_COLUMNS, last in the CREATE TABLE after
     my_rover_places.
       my_prefecture    MY PREFECTURE as this QSO sent it -- the JARL number
                        (12, 101). ADIF MY_STATE for a contest that sends it.
       my_power_class   MY POWER CLASS as this QSO sent it -- H, M, L or P.
                        ADIF APP_TR4W_POWER_CLASS.
     NULL is UNKNOWN on every older row, and no row is backfilled. Station
     facts (QSO_MY_COLUMNS) like the rest: written at insert and by an edit
     of our station. *)
   (* 15 SINCE 2026-12-10 (NY4I approved): one my_* column,
     LOG_V15_QSO_MEMBER_NO_COLUMN, last in the CREATE TABLE after
     my_power_class.
       my_member_no     MY MEMBER NO as this QSO sent it -- a club member
                        number (MC123, 343), TEXT. No ADIF tag.
     NULL is UNKNOWN on every older row, and no row is backfilled. A station
     fact (QSO_MY_COLUMNS) like the rest, BUT NOT A WIRE COLUMN
     (uQsoColumns): a row that arrives from a peer or the server is stamped
     with this station's own number as it is stored
     (TLogRepository.SaveWireRow).
     STILL 15 AFTER ISSUE #460 (2026-12-12): message.mode gained the VALUE
     'DIGITAL', which is not a schema change -- the column is TEXT with no
     CHECK, and an older build skips the row it cannot name. *)
   (* 16 SINCE 2026-12-15 (NY4I approved a region column that day): one
     received column, LOG_V16_QSO_ITU_REGION_COLUMN, last in the CREATE TABLE
     after my_member_no.
       rcvd_itu_region  THE ITU REGION THE WORKED STATION SENT -- 1, 2 or 3.
                        The ARRL 10-Meter Contest's maritime mobile sends it
                        in place of a serial, and each region is a
                        multiplier. INTEGER; NULL is none
                        (ContestExchange.RcvdITURegion 0). NOT the ITU zone.
     NULL on every older row, and no row is backfilled: a /MM QSO logged
     before 16 holds its region as a serial (rcvd_serial) and stays so until
     it is edited or re-entered. A received fact like rcvd_year: written at
     insert and update, and a wire column (uQsoColumns). *)
   (* 17 SINCE 2026-12-16 (NY4I approved the name that day): one received
     column, LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN, last in the CREATE TABLE after
     rcvd_itu_region.
       rcvd_is_club_member  THE WORKED STATION IDENTIFIED ITSELF AS A CLUB
                        MEMBER BY A MARK ALONE (the PCC's M or /M after its
                        serial). INTEGER, 1 for a member; NULL is not one
                        (ContestExchange.RcvdIsClubMember False). GENERIC, not
                        the PCC's, and NOT a member number: a contest whose
                        station sends a number keeps it in rcvd_member_no.
     NULL on every older row, and no row is backfilled: a PCC member QSO
     logged before 17 holds its mark in rcvd_qth (001M, or M alone), which the
     PCC class reads as the flag (uContestPCC.PCCReceivedMember). A received
     fact like rcvd_itu_region: written at insert and update, and a wire
     column (uQsoColumns). *)
   LOG_SCHEMA_VERSION = 17;

type
   (* A COLUMN A MIGRATION ADDS to an existing table. *)
   TLogAddedColumn = record
      Name: AnsiString;
      Declaration: AnsiString;
   end;

const
   (* THE qso COLUMNS SCHEMA 3 ADDED, in the order the CREATE TABLE above ends
     with them. TLogDatabase.MigrateSchema adds each one that PRAGMA
     table_info does not already show; a test builds a schema-2 log by
     dropping exactly these and checks that the migrated table matches a new
     one column for column. *)
   LOG_V3_QSO_COLUMNS: array[0..8] of TLogAddedColumn = (
      (Name: 'my_call';      Declaration: 'TEXT'),
      (Name: 'my_section';   Declaration: 'TEXT'),
      (Name: 'my_park';      Declaration: 'TEXT'),
      (Name: 'my_iota';      Declaration: 'TEXT'),
      (Name: 'my_country';   Declaration: 'TEXT'),
      (Name: 'my_continent'; Declaration: 'TEXT'),
      (Name: 'my_cq_zone';   Declaration: 'INTEGER'),
      (Name: 'my_itu_zone';  Declaration: 'INTEGER'),
      (Name: 'my_source';    Declaration: 'TEXT'));

   (* THE message COLUMN SCHEMA 4 ADDED -- the last column of the CREATE TABLE
     below, so ADD COLUMN gives a migrated log the same shape as a new one.
     NOT NULL DEFAULT 0: every row an older build wrote reads as NOT edited,
     which is what restores nothing from an old log. *)
   LOG_V4_MESSAGE_COLUMN: TLogAddedColumn = (
      Name: 'edited'; Declaration: 'INTEGER NOT NULL DEFAULT 0');

   (* THE qso COLUMN SCHEMA 6 ADDED -- the received year (issue 298). It was
     the LAST column of the CREATE TABLE below (year_sent follows it since
     schema 8), so ADD COLUMN gives a migrated log the same shape as a new one. NULLABLE, like every other rcvd_* number:
     NULL is "no year" (ContestExchange.RcvdYearKnown False), and 0 is a real
     year (00 = first licensed in 2000). *)
   LOG_V6_QSO_YEAR_COLUMN: TLogAddedColumn = (
      Name: 'rcvd_year'; Declaration: 'INTEGER');

   (* THE qso COLUMN SCHEMA 8 ADDED -- the licence year this QSO sent (issue
     300). The LAST column of the CREATE TABLE below, so ADD COLUMN gives a
     migrated log the same shape as a new one. NULLABLE: NULL is "sent none"
     (TQsoMyFacts.YearSentKnown False); 0 is the year 00. INSERT-ONLY like the
     my_* columns (uLogRepository.QSO_MY_COLUMNS): only Edit QSO and the
     migration's backfill write an existing row's. *)
   LOG_V8_QSO_YEAR_SENT_COLUMN: TLogAddedColumn = (
      Name: 'year_sent'; Declaration: 'INTEGER');

   (* THE session_state KEY THAT SAYS "BACKFILL year_sent ONCE" -- written by
     the schema-8 migration, in its one transaction, when it added the column
     to a log that already held rows; read and deleted by the store
     (uLogStore) once the contest is set up and its year is known, in the
     backfill's own transaction. So the backfill runs exactly once per
     migrated log, and a crash between the two runs it again: it touches only
     rows whose year_sent is still NULL. *)
   LOG_YEAR_SENT_BACKFILL_KEY = 'yearSentBackfillPending';

   (* ONE MORE session_state MARK LIVES OUTSIDE THIS UNIT ON PURPOSE:
     uLogMemberNumberMove.MEMBER_NUMBER_MOVED_KEY (issue #486, 2026-12-20).
     It says a DONE data step -- CWT's and Marconi Day's member number moved
     out of rcvd_qth, FOC Marathon's out of rcvd_power, into rcvd_member_no --
     and came with NO schema change and no user_version bump, so it is not a
     schema constant. Written by the store's open, with the move, after its
     own backup. *)

   (* THE qso COLUMNS SCHEMA 9 ADDED -- the rest of our station as it was for
     the QSO (uQsoMyFacts: Name, FdClass, Check, Prec, PostalCode,
     FocNumber), in the order the CREATE TABLE above ends with them, after
     year_sent. TEXT, every one: they are sent as typed, and a Sweepstakes
     check of '07' must not come back '7'. NULLABLE: on a captured row NULL is
     UNKNOWN, and on a never-captured row (my_source NULL) nothing is read.
     INSERT-ONLY like every my_* column (uLogRepository.QSO_MY_COLUMNS). *)
   LOG_V9_QSO_COLUMNS: array[0..5] of TLogAddedColumn = (
      (Name: 'my_name';        Declaration: 'TEXT'),
      (Name: 'my_fd_class';    Declaration: 'TEXT'),
      (Name: 'my_check';       Declaration: 'TEXT'),
      (Name: 'my_prec';        Declaration: 'TEXT'),
      (Name: 'my_postal_code'; Declaration: 'TEXT'),
      (Name: 'my_foc_number';  Declaration: 'TEXT'));

   (* THE session_state KEY THAT SAYS "BACKFILL THE SCHEMA-9 COLUMNS ONCE" --
     written by the schema-9 migration, in its one transaction, when it added
     the columns to a log holding a row that had captured its station; read
     and deleted by the store (uLogStore) once the contest is set up and its
     values are known, in the backfill's own transaction. NULL-only, so a
     crash between the two runs it again harmlessly. The same shape as
     LOG_YEAR_SENT_BACKFILL_KEY. *)
   LOG_STATION_FACTS_BACKFILL_KEY = 'stationFactsBackfillPending';

   (* THE qso COLUMN SCHEMA 10 ADDED -- the contest's own rule refuses this QSO
     (an AUTOMATIC X-QSO: off the contest's bands or modes, or a worked
     station its host-area rule does not credit). The LAST column of the
     CREATE TABLE above, so ADD COLUMN gives a migrated log the same shape as
     a new one. NOT NULL DEFAULT 0: every row an older build wrote reads 0
     until the store's one-shot stamp has judged it. UPDATABLE, like
     qso_points: the rescore and Edit QSO write it, and every other update
     writes back what the row read. *)
   LOG_V10_QSO_OFF_CONTEST_COLUMN: TLogAddedColumn = (
      Name: 'is_off_contest'; Declaration: 'INTEGER NOT NULL DEFAULT 0');

   (* THE session_state KEY THAT SAYS "STAMP is_off_contest ONCE" -- written by
     the schema-10 migration, in its one transaction, when it added the column
     to a log that already held a QSO, and by the .TRW import
     (uLogImport.ImportBinaryLog), whose rows arrive before any contest is set
     up. Read and deleted by the store (uLogStore) once the contest is set up,
     in the stamp's own transaction. The stamp judges every row afresh, so a
     crash between the two runs it again harmlessly. The same shape as
     LOG_YEAR_SENT_BACKFILL_KEY. *)
   LOG_OFF_CONTEST_BACKFILL_KEY = 'offContestBackfillPending';

   (* THE qso COLUMN SCHEMA 12 ADDED (issues 133 and 87): where a rover sent
     the QSO from. Last in the CREATE TABLE, so ADD COLUMN gives a migrated
     log the same shape as a new one. TEXT, NULL when not roving. *)
   LOG_V12_QSO_ROVER_QTH_COLUMN: TLogAddedColumn = (
      Name: 'my_rover_qth'; Declaration: 'TEXT');

   (* THE qso COLUMNS SCHEMA 13 ADDED (issues 133 and 87) -- see
     LOG_SCHEMA_VERSION. Last in the CREATE TABLE, in this order, so ADD
     COLUMN gives a migrated log the same shape as a new one. *)
   LOG_V13_QSO_COLUMNS: array[0..1] of TLogAddedColumn = (
      (Name: 'my_sent_unit';    Declaration: 'TEXT'),
      (Name: 'my_rover_places'; Declaration: 'TEXT'));

   (* THE qso COLUMNS SCHEMA 14 ADDED (the ALL JA) -- see LOG_SCHEMA_VERSION.
     Last in the CREATE TABLE, in this order, so ADD COLUMN gives a migrated
     log the same shape as a new one. *)
   LOG_V14_QSO_COLUMNS: array[0..1] of TLogAddedColumn = (
      (Name: 'my_prefecture';  Declaration: 'TEXT'),
      (Name: 'my_power_class'; Declaration: 'TEXT'));

   (* THE qso COLUMN SCHEMA 15 ADDED -- see LOG_SCHEMA_VERSION. Last in the
     CREATE TABLE, so ADD COLUMN gives a migrated log the same shape as a new
     one. *)
   LOG_V15_QSO_MEMBER_NO_COLUMN: TLogAddedColumn = (
      Name: 'my_member_no'; Declaration: 'TEXT');

   (* THE qso COLUMN SCHEMA 16 ADDED -- see LOG_SCHEMA_VERSION. Last in the
     CREATE TABLE, so ADD COLUMN gives a migrated log the same shape as a new
     one. *)
   LOG_V16_QSO_ITU_REGION_COLUMN: TLogAddedColumn = (
      Name: 'rcvd_itu_region'; Declaration: 'INTEGER');

   (* THE qso COLUMN SCHEMA 17 ADDED -- see LOG_SCHEMA_VERSION. Last in the
     CREATE TABLE, so ADD COLUMN gives a migrated log the same shape as a new
     one. *)
   LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN: TLogAddedColumn = (
      Name: 'rcvd_is_club_member'; Declaration: 'INTEGER');

   (* THE qso COLUMNS SCHEMA 11 REMOVED (issue 94). Verified before removal:
     no SQL, no Pascal, no tool and no script in the tree wrote or read any of
     them, and every corpus log held NULL in all sixteen. A migration whose
     log has any of them rebuilds the table without them; the values are not
     carried anywhere, because there were none to carry.

     IF ONE IS EVER WANTED AGAIN, it is an ADD COLUMN at the end of
     LOG_QSO_TABLE under a new version, guarded by PRAGMA table_info, like
     every other added column -- and a writer and a reader land with it. *)
   (* With the declaration each had, so a test can build the schema-10 shape
     (uTestLatestContest.DowngradeTestLog); the migration reads only Name. *)
   LOG_V11_DROPPED_QSO_COLUMNS: array[0..15] of TLogAddedColumn = (
      (Name: 'snr_sent';         Declaration: 'INTEGER'),
      (Name: 'snr_received';     Declaration: 'INTEGER'),
      (Name: 'rcvd_state';       Declaration: 'TEXT'),
      (Name: 'rcvd_county';      Declaration: 'TEXT'),
      (Name: 'rcvd_section';     Declaration: 'TEXT'),
      (Name: 'rcvd_grid';        Declaration: 'TEXT'),
      (Name: 'rcvd_continent';   Declaration: 'TEXT'),
      (Name: 'rcvd_postal_code'; Declaration: 'TEXT'),
      (Name: 'rcvd_society';     Declaration: 'TEXT'),
      (Name: 'rcvd_department';  Declaration: 'TEXT'),
      (Name: 'rcvd_rda';         Declaration: 'TEXT'),
      (Name: 'rcvd_park';        Declaration: 'TEXT'),
      (Name: 'rcvd_summit';      Declaration: 'TEXT'),
      (Name: 'rcvd_iota';        Declaration: 'TEXT'),
      (Name: 'rcvd_coords';      Declaration: 'TEXT'),
      (Name: 'cty_itu_zone';     Declaration: 'INTEGER'));

   (* EXECUTED IN ORDER, ONE STATEMENT PER ELEMENT.

     An array rather than one script split on ';' -- splitting SQL on a
     semicolon is a parser pretending not to be one, and it breaks silently the
     first time a literal or a trigger body contains one.  There is no reason to
     take that risk to save a few brackets. *)
   (* ANSISTRING, NOT string.  sqldb's ExecuteDirect and TSQLQuery.SQL.Text are
     AnsiString, and tr4w.inc makes a plain `string` UTF-16 -- so declaring
     these as `string` means a narrowing conversion on every statement, which
     the build's narrowing ceiling counts and which would be silently lossy if
     any of this were ever not ASCII.  SQL keywords and our own column names
     are ASCII by construction, so AnsiString is both correct and free. *)
   LOG_V5_DELIVERY_TABLE =
      'CREATE TABLE IF NOT EXISTS external_delivery (' +
      'logger TEXT NOT NULL, account TEXT NOT NULL, logbook TEXT NOT NULL, ' +
      'contact TEXT NOT NULL, remote_id TEXT NOT NULL DEFAULT '''', ' +
      'revision INTEGER NOT NULL, confirmed_revision INTEGER NOT NULL DEFAULT 0, ' +
      'payload TEXT NOT NULL, confirmed_payload TEXT NOT NULL DEFAULT '''', ' +
      'deleted INTEGER NOT NULL DEFAULT 0, ' +
      'state TEXT NOT NULL CHECK(state IN ' +
      '(''pending'',''inflight'',''synced'',''uncertain'',''failed'')), ' +
      'flight_revision INTEGER NOT NULL DEFAULT 0, ' +
      'flight_payload TEXT NOT NULL DEFAULT '''', ' +
      'flight_deleted INTEGER NOT NULL DEFAULT 0, ' +
      'next_attempt INTEGER NOT NULL DEFAULT 0, ' +
      'error_code TEXT NOT NULL DEFAULT '''', request_id TEXT NOT NULL DEFAULT '''', ' +
      'last_sent INTEGER NOT NULL DEFAULT 0, ' +
      'PRIMARY KEY(logger, account, logbook, contact))';

   (* external_delivery.last_sent -- WHEN THE DESTINATION LAST ANSWERED for
     this contact, Unix seconds UTC; 0 = never. Written by
     TExternalDelivery.Complete on a confirmed or a failed outcome (the
     server took the request and said yes or no); a retry or an uncertain
     outcome leaves it alone. Edit QSO shows it.

     ADDED INSIDE SCHEMA 5, NOT AS A 6 (2026-10-31). Schema 5 had not been
     released when the column arrived, so the number did not move; but logs
     a development build had already stamped 5 exist, so MigrateSchema asks
     for this column even when user_version is current, and adds it where it
     is missing. The last column of LOG_V5_DELIVERY_TABLE, so ADD COLUMN gives
     such a log the same shape as a new one. *)
   LOG_V5_DELIVERY_LAST_SENT_COLUMN: TLogAddedColumn = (
      Name: 'last_sent'; Declaration: 'INTEGER NOT NULL DEFAULT 0');

   LOG_V5_DELIVERY_INDEX =
      'CREATE INDEX IF NOT EXISTS idx_external_delivery_pending ' +
      'ON external_delivery(logger, account, next_attempt) WHERE state = ''pending''';

   LOG_V5_DELIVERY_CONTACT_INDEX =
      'CREATE INDEX IF NOT EXISTS idx_external_delivery_contact ' +
      'ON external_delivery(contact, logger)';

   (* THE qso TABLE AND ITS INDEXES, NAMED, because two places run them:
     LOG_SCHEMA_STATEMENTS for a new log, and the schema-11 rebuild
     (TLogDatabase.MigrateSchema), which recreates the table from exactly this
     text so a migrated log and a new one are the same, byte for byte, in
     sqlite_master. One text, two callers -- never a copy. *)
   LOG_QSO_TABLE =
      'CREATE TABLE qso ('#10 +
      '    id                INTEGER PRIMARY KEY AUTOINCREMENT,'#10 +
      '    -- THIS ROW''S OWN identity, always minted, always unique.'#10 +
      '    guid              TEXT NOT NULL UNIQUE,'#10 +
      '    -- ContestExchange.id, AND IT IS NOT A QSO IDENTITY -- it identifies'#10 +
      '    -- the EXCHANGE. A county-line contact is one exchange logged as'#10 +
      '    -- SEVERAL QSOs, and they all carry the same id: measured in'#10 +
      '    -- florida_qp_2026_ny4i, where two W4THY rows (PIN and HIL) share'#10 +
      '    -- 5cd6c61f69cf4422baef44f93b2cbbd2. Making it the unique row key'#10 +
      '    -- fails on the second such QSO in any QSO party.'#10 +
      '    --'#10 +
      '    -- Kept because HamScore emits it as <ID> and ADIF import sets it, so'#10 +
      '    -- other software knows QSOs by this name -- and because two rows'#10 +
      '    -- sharing it is exactly the fact "these were one exchange".'#10 +
      '    exchange_id       TEXT,'#10 +
      '    -- WHICH CONTACT THIS QSO CAME FROM. Rows sharing a qso_set_id were'#10 +
      '    -- ONE contact logged as several QSOs: a county line (one station,'#10 +
      '    -- two counties) or a POTA n-fer (one operating position inside'#10 +
      '    -- several parks).'#10 +
      '    --'#10 +
      '    -- WHY THE ROWS STAY SEPARATE AND THE RELATIONSHIP IS EXPLICIT, which'#10 +
      '    -- is NY4I''s reasoning and is not obvious:'#10 +
      '    --'#10 +
      '    --   THE LOG needs them separate. "Once in the log, they are deleted'#10 +
      '    --   or X-QSO individually" -- independent lifecycles need'#10 +
      '    --   independent identities, so each row keeps its own guid.'#10 +
      '    --'#10 +
      '    --   CABRILLO needs them separate. A sponsor gets three QSO lines,'#10 +
      '    --   because three multipliers were worked.'#10 +
      '    --'#10 +
      '    --   ADIF NEEDS THEM AS ONE. LoTW and the like treat'#10 +
      '    --   call + band + mode + date + time as the key that decides whether'#10 +
      '    --   a contact is unique, so three ADIF records for one contact arrive'#10 +
      '    --   as one contact and TWO DUPLICATES. ADIF already has the right'#10 +
      '    --   shape: POTA_REF carries several parks in a single record.'#10 +
      '    --'#10 +
      '    -- So the exporter needs to ask "what else was this contact?", and'#10 +
      '    -- that question needs an answer stored rather than inferred from'#10 +
      '    -- matching callsigns and timestamps.'#10 +
      '    --'#10 +
      '    -- ALWAYS POPULATED. A QSO that stands alone is a set of one and'#10 +
      '    -- carries its own guid here. That keeps NULL out of a column whose'#10 +
      '    -- NULL would have to mean "not in a set", and it gives the ADIF'#10 +
      '    -- exporter ONE code path -- group by qso_set_id -- with singles'#10 +
      '    -- falling out as groups of one rather than as a special case.'#10 +
      '    --'#10 +
      '    -- FLAT, not a join table, for the reason the whole schema is flat.'#10 +
      '    qso_set_id        TEXT NOT NULL,'#10 +
      '    -- THE MULTI-OP NETWORK IDENTITY, and it is a PAIR. ceQSOID1 is the'#10 +
      '    -- program start time and ceQSOID2 is GetTickCount; tr4wserver'#10 +
      '    -- matches a record on BOTH, and WAE links a QTC to its QSO through'#10 +
      '    -- the second. Kept because it is how two stations agree that two'#10 +
      '    -- rows are the same contact.'#10 +
      '    session_id        INTEGER,'#10 +
      '    session_seq       INTEGER,'#10 +
      '    -- WHICH STATION LOGGED IT. A single letter in a multi-op network,'#10 +
      '    -- and the thing that tells each program whether a QSO is its own or'#10 +
      '    -- a foreign one. PostUnit also derives the Cabrillo transmitter'#10 +
      '    -- digit from it. Dropping it would break multi-op silently.'#10 +
      '    computer_id       TEXT,'#10 +
      '    operator_id       INTEGER,            -- no live reader; kept for import fidelity'#10 +
      '    -- A LOG RECORD IS NOT ALWAYS A QSO: rkQSO, rkQTCR, rkQTCS, rkNote.'#10 +
      '    -- Several columns below mean different things depending on this.'#10 +
      '    record_kind       TEXT NOT NULL DEFAULT ''QSO'','#10 +
      '    qso_at            INTEGER NOT NULL,   -- unix UTC seconds'#10 +
      '    callsign          TEXT NOT NULL,'#10 +
      '    -- TWO frequencies, BOTH ALWAYS POPULATED, plus an explicit flag.'#10 +
      '    --'#10 +
      '    -- Split is not an edge case in a contest, and one column cannot say'#10 +
      '    -- "listening 14025, transmitting 14200". The first draft left'#10 +
      '    -- freq_rx_hz NULL when not split; NY4I asked for the other way'#10 +
      '    -- round, and he is right on both counts:'#10 +
      '    --'#10 +
      '    --   WHEN NOT SPLIT THE TWO ARE THE SAME, so writing rx = tx says'#10 +
      '    --   what was true rather than leaving the reader to work it out.'#10 +
      '    --   Every "what was I receiving on" query then works without'#10 +
      '    --   knowing about split at all.'#10 +
      '    --'#10 +
      '    --   AND SPLIT IS STATED, NOT INFERRED. "NULL means not split"'#10 +
      '    --   overloads NULL with two different facts -- "the same as tx" and'#10 +
      '    --   "not known" -- which are not the same thing and would become'#10 +
      '    --   indistinguishable the first time something could not read the'#10 +
      '    --   radio.'#10 +
      '    --'#10 +
      '    -- NOTE FOR IMPORTS: ContestExchange carries ONE Frequency and no'#10 +
      '    -- split state at all, so every QSO imported from a binary log has'#10 +
      '    -- rx = tx and is_split = 0. That is not a guess about the contact;'#10 +
      '    -- it is the honest limit of what the .TRW records. Live logging can'#10 +
      '    -- do better -- the radio object knows -- and that arrives with the'#10 +
      '    -- other tier-3 facts in Phase C.'#10 +
      '    freq_tx_hz        INTEGER NOT NULL,'#10 +
      '    freq_rx_hz        INTEGER NOT NULL,'#10 +
      '    is_split          INTEGER NOT NULL DEFAULT 0,'#10 +
      '    band              TEXT NOT NULL,'#10 +
      '    mode              TEXT NOT NULL,'#10 +
      '    submode           TEXT,'#10 +
      '    -- THE RAW COPY, and it is the event source for everything below it.'#10 +
      '    exchange_sent     TEXT,               -- what we SENT, verbatim'#10 +
      '    exchange_received TEXT,               -- what we COPIED, verbatim'#10 +
      '    -- Signal report. RST stays NUMERIC.'#10 +
      '    rst_sent          INTEGER,'#10 +
      '    rst_received      INTEGER,'#10 +
      '    -- COPIED. Parsed out of exchange_received. These OUTRANK the derived'#10 +
      '    -- block below wherever both exist. A received QTH of any kind --'#10 +
      '    -- state, county, section, grid, park -- is rcvd_qth; there is no'#10 +
      '    -- typed column per kind (schema 11, see the note at the end).'#10 +
      '    serial_sent       INTEGER,'#10 +
      '    serial_received   INTEGER,'#10 +
      '    rcvd_zone         INTEGER,            -- CQ **or** ITU: the contest decides'#10 +
      '    rcvd_name         TEXT,'#10 +
      '    rcvd_age          INTEGER,'#10 +
      '    -- NUMERIC, because the record holds these as numbers: Check and'#10 +
      '    -- Prefecture are Byte and TenTenNum is a Word. They were TEXT in'#10 +
      '    -- the first draft, and reading a string field as an integer is not'#10 +
      '    -- a type quibble -- it crashed the first round-trip test outright.'#10 +
      '    rcvd_check        INTEGER,            -- Sweepstakes: 2-digit year'#10 +
      '    rcvd_precedence   TEXT,               -- Sweepstakes'#10 +
      '    rcvd_class        TEXT,               -- Field Day "2A"'#10 +
      '    rcvd_power        TEXT,               -- ARRL DX'#10 +
      '    rcvd_chapter      TEXT,'#10 +
      '    rcvd_prefecture   INTEGER,            -- JA'#10 +
      '    rcvd_member_no    INTEGER,            -- Ten-Ten and club numbers. The'#10 +
      '                                          -- record field is a Word, so an'#10 +
      '                                          -- alphanumeric membership id'#10 +
      '                                          -- cannot be stored today either.'#10 +
      '    rcvd_qth          TEXT,               -- domestic/DX QTH, the catch-all'#10 +
      '    rcvd_random       TEXT,               -- random-character exchanges'#10 +
      '    random_sent       TEXT,               -- ...and the ones we sent'#10 +
      '    -- ContestExchange.Kids IS OVERLOADED BY record_kind, so it becomes'#10 +
      '    -- TWO columns. For rkQSO it is the Kids-exchange text; for rkQTCR /'#10 +
      '    -- rkQTCS it is the callsign INSIDE the QTC traffic, which is not the'#10 +
      '    -- station in the callsign column. One column meaning either,'#10 +
      '    -- depending on another column, is how a wrong Cabrillo line gets'#10 +
      '    -- written two years from now.'#10 +
      '    rcvd_kids         TEXT,'#10 +
      '    qtc_call          TEXT,'#10 +
      '    rcvd_extra        TEXT,               -- JSON. THE NARROW ESCAPE HATCH.'#10 +
      '                                          -- Scoring, multipliers and'#10 +
      '                                          -- Cabrillo MAY NOT read it.'#10 +
      '    -- OURS, at the moment of this QSO (tier 3) -- a rover moves. Since'#10 +
      '    -- schema 3 these are written at insert, with the rest of the my_*'#10 +
      '    -- columns and my_source at the end of the table.'#10 +
      '    my_county         TEXT,'#10 +
      '    my_grid           TEXT,'#10 +
      '    my_state          TEXT,'#10 +
      '    -- DERIVED from CTY.DAT AT THE TIME OF THE QSO. Stored so a later'#10 +
      '    -- CTY.DAT cannot rewrite history -- never re-derived at export, and'#10 +
      '    -- never used where the contest carries the value in the exchange.'#10 +
      '    dxcc_prefix       TEXT,'#10 +
      '    standard_call     TEXT,               -- QTH.StandardCall, the resolved call'#10 +
      '    dxcc_entity       TEXT,'#10 +
      '    dxcc_code         INTEGER,'#10 +
      '    cty_cq_zone       INTEGER,'#10 +
      '    cty_continent     TEXT,'#10 +
      '    -- THE MULTIPLIER OUTCOME, AS DECIDED AT THE TIME. This is not the'#10 +
      '    -- multipliers TABLE that section 11/3 refused -- there is still no'#10 +
      '    -- such table and multiplier COUNTS are derived by query. These are'#10 +
      '    -- per-QSO facts of exactly the same kind as qso_points: what the'#10 +
      '    -- contest rules concluded about this contact when it was logged.'#10 +
      '    mult_domestic     INTEGER DEFAULT 0,'#10 +
      '    mult_dx           INTEGER DEFAULT 0,'#10 +
      '    mult_prefix       INTEGER DEFAULT 0,'#10 +
      '    mult_zone         INTEGER DEFAULT 0,'#10 +
      '    inhibit_mults     INTEGER DEFAULT 0,'#10 +
      '    -- The multiplier STRINGS as counted, which is not the same as the'#10 +
      '    -- literal the operator copied (rcvd_qth) nor the CTY.DAT lookup.'#10 +
      '    prefix_mult       TEXT,               -- WPX prefix; NOT QTH.Prefix from CTY.DAT'#10 +
      '    dx_mult           TEXT,'#10 +
      '    domestic_mult     TEXT,'#10 +
      '    domestic_qth      TEXT,               -- the CORRECTED QTH: AF1 -> AF-001 in IOTA'#10 +
      '    qso_points        INTEGER DEFAULT 0,'#10 +
      '    is_dupe           INTEGER DEFAULT 0,'#10 +
      '    -- is_run is ceSearchAndPounce INVERTED. S&P is the opposite of run,'#10 +
      '    -- and a mapper that copies it straight across is wrong in a way'#10 +
      '    -- nothing reports.'#10 +
      '    is_run            INTEGER DEFAULT 0,'#10 +
      '    -- NOT deleted. The contact happened and stays in the log for the'#10 +
      '    -- other station''s NIL protection, but is not claimed: excluded from'#10 +
      '    -- the QSO count, multipliers, points and dupe checking. Folding this'#10 +
      '    -- into deleted would change what a submitted log claims.'#10 +
      '    is_xqso           INTEGER DEFAULT 0,'#10 +
      '    is_skipped        INTEGER DEFAULT 0,  -- read by the scoring paths'#10 +
      '    sent_in_qtc       INTEGER DEFAULT 0,  -- WAE: already sent in a QTC book'#10 +
      '    name_sent         INTEGER DEFAULT 0,'#10 +
      '    mp3_recorded      INTEGER DEFAULT 0,  -- an MP3 exists on disk for this QSO'#10 +
      '    -- STREAM MARKERS, not UI state: a record can say "the dupe sheet'#10 +
      '    -- was cleared here", and rescoring reads it back.'#10 +
      '    clear_dupe_sheet  INTEGER DEFAULT 0,'#10 +
      '    clear_mult_sheet  INTEGER DEFAULT 0,'#10 +
      '    radio_nr          INTEGER DEFAULT 1,'#10 +
      '    operator_call     TEXT,'#10 +
      '    deleted           INTEGER DEFAULT 0,'#10 +
      '    notes             TEXT,'#10 +
      '    -- DISTRIBUTION STATE. Not about the contact -- about what we have'#10 +
      '    -- told other software. Precedent: ceSendToServer, ceNeedSendToServerAE.'#10 +
      '    sent_to_server    INTEGER DEFAULT 0,  -- the multi-op server has it'#10 +
      '    server_dirty      INTEGER DEFAULT 0,  -- edited since; needs re-sending'#10 +
      '    sent_udp          INTEGER DEFAULT 0,  -- the UDP broadcast went out'#10 +
      '    udp_dirty         INTEGER DEFAULT 0,'#10 +
      (* NO COMMENT-ONLY LINE FROM HERE TO THE END OF THE TABLE (issue #141).
        SQLite 3.42, and the Linux distro's own library after it, cannot
        ALTER TABLE DROP COLUMN the last column of a table once a comment line
        sits between it and the column before ("error in table qso after drop
        column: incomplete input"; reproduced with the library alone, and the
        Windows 3.53.4 copy is fine). The migration tests build a schema-2 log
        by dropping the schema-3 columns in turn, which leaves exactly that
        shape, so the notes on these columns follow the last one. Trailing
        comments on a column's own line are fine. It is also why schema 11
        REBUILDS the table rather than dropping its columns. *)
      '    my_call           TEXT,               -- as signed, rover suffix included'#10 +
      '    my_section        TEXT,'#10 +
      '    my_park           TEXT,'#10 +
      '    my_iota           TEXT,'#10 +
      '    my_country        TEXT,               -- our CTY.DAT prefix'#10 +
      '    my_continent      TEXT,'#10 +
      '    my_cq_zone        INTEGER,'#10 +
      '    my_itu_zone       INTEGER,'#10 +
      '    my_source         TEXT,'#10 +
      '    rcvd_year         INTEGER,'#10 +
      '    year_sent         INTEGER,'#10 +
      '    my_name           TEXT,'#10 +
      '    my_fd_class       TEXT,'#10 +
      '    my_check          TEXT,'#10 +
      '    my_prec           TEXT,'#10 +
      '    my_postal_code    TEXT,'#10 +
      '    my_foc_number     TEXT,'#10 +
      '    is_off_contest    INTEGER NOT NULL DEFAULT 0,'#10 +
      '    my_rover_qth      TEXT,'#10 +
      '    my_sent_unit      TEXT,'#10 +
      '    my_rover_places   TEXT,'#10 +
      '    my_prefecture     TEXT,'#10 +
      '    my_power_class    TEXT,'#10 +
      '    my_member_no      TEXT,'#10 +
      '    rcvd_itu_region   INTEGER,'#10 +
      '    rcvd_is_club_member INTEGER'#10 +
      '    -- SCHEMA 17: rcvd_is_club_member, 1 WHEN THE WORKED STATION'#10 +
      '    -- IDENTIFIED ITSELF AS A CLUB MEMBER BY A MARK ALONE (the PCC''s M or'#10 +
      '    -- /M). NULL is not one. Generic; NOT a member number, which is'#10 +
      '    -- rcvd_member_no. See LOG_V17_QSO_IS_CLUB_MEMBER_COLUMN.'#10 +
      '    -- SCHEMA 16:rcvd_itu_region, THE ITU REGION (1, 2 OR 3) THE WORKED'#10 +
      '    -- STATION SENT -- a maritime mobile in the ARRL 10-Meter Contest.'#10 +
      '    -- NULL is none. NOT the ITU zone. See LOG_V16_QSO_ITU_REGION_COLUMN.'#10 +
      '    -- SCHEMA 15: my_member_no, THE CLUB MEMBER NUMBER THIS QSO SENT'#10 +
      '    -- (MC123, 343). NULL is unknown. Not on the multi-op wire: a'#10 +
      '    -- received row takes this station''s own. See'#10 +
      '    -- LOG_V15_QSO_MEMBER_NO_COLUMN.'#10 +
      '    -- SCHEMA 14: my_prefecture and my_power_class, THE ALL JA PREFECTURE'#10 +
      '    -- NUMBER AND POWER CLASS LETTER THIS QSO SENT. NULL is unknown. See'#10 +
      '    -- LOG_V14_QSO_COLUMNS.'#10 +
      '    -- SCHEMA 13: my_sent_unit, THE UNIT THE QSO WAS SENT FROM (KIN,'#10 +
      '    -- ALB, KOH), which the sent exchange carries, so my_state is the'#10 +
      '    -- host''s primary subdivision; my_rover_places, EVERY place of the'#10 +
      '    -- rover''s operation (KIN/QUE), from which the Cabrillo call is'#10 +
      '    -- assembled with my_call. NULL means as before. See'#10 +
      '    -- LOG_V13_QSO_COLUMNS.'#10 +
      '    -- SCHEMA 12: my_rover_qth, THE PLACE A ROVER SENT THIS QSO FROM --'#10 +
      '    -- one of the contest''s own (a county code, a Hawaii district); NULL'#10 +
      '    -- when not roving. See LOG_V12_QSO_ROVER_QTH_COLUMN.'#10 +
      '    -- SCHEMA 11: SIXTEEN COLUMNS NO BUILD EVER WROTE ARE GONE -- the'#10 +
      '    -- typed received QTH kinds (rcvd_state, rcvd_county, rcvd_section,'#10 +
      '    -- rcvd_grid, rcvd_postal_code, rcvd_society, rcvd_department,'#10 +
      '    -- rcvd_rda, rcvd_park, rcvd_summit, rcvd_iota, rcvd_coords,'#10 +
      '    -- rcvd_continent), snr_sent, snr_received and cty_itu_zone. The'#10 +
      '    -- convention: my_* is OUR station, rcvd_* the worked one, and a'#10 +
      '    -- received QTH is rcvd_qth. A migrated log''s table is rebuilt to'#10 +
      '    -- this text. See LOG_V11_DROPPED_QSO_COLUMNS.'#10 +
      '    -- SCHEMA 10: is_off_contest, 1 WHEN THE CONTEST''S OWN RULE REFUSES'#10 +
      '    -- THIS QSO -- off its bands or modes, or a worked station its'#10 +
      '    -- host-area rule does not credit: an AUTOMATIC X-QSO. Derived and'#10 +
      '    -- stored like qso_points: set when the QSO is logged, rescored,'#10 +
      '    -- imported or edited, and READ by every export. NOT is_xqso, which'#10 +
      '    -- is the operator''s own statement. See LOG_V10_QSO_OFF_CONTEST_COLUMN.'#10 +
      '    -- SCHEMA 9: my_name .. my_foc_number, THE REST OF OUR STATION AS IT'#10 +
      '    -- WAS FOR THIS QSO -- the name, Field Day class, Sweepstakes check'#10 +
      '    -- and precedence, postal code and FOC number this QSO sent, as'#10 +
      '    -- typed. Read only when my_source is not NULL; NULL there means'#10 +
      '    -- unknown. LAST. See LOG_V9_QSO_COLUMNS.'#10 +
      '    -- SCHEMA 8: year_sent, THE LICENCE YEAR THIS QSO SENT (issue 300),'#10 +
      '    -- as the contest sends it (85, 1985, a count). NULL: sent none;'#10 +
      '    -- 0 is the year 00. Added at the end then, as the schema-9'#10 +
      '    -- columns were after it. See LOG_V8_QSO_YEAR_SENT_COLUMN.'#10 +
      '    -- SCHEMA 6: rcvd_year, THE RECEIVED YEAR (issue 298) -- the year'#10 +
      '    -- first licensed, or years licensed, as the contest asks. NULL: no'#10 +
      '    -- year; 0 is a real one. Added at the end then, as year_sent was.'#10 +
      '    -- See LOG_V6_QSO_YEAR_COLUMN.'#10 +
      '    -- SCHEMA 3: THE REST OF OURS, AT THE MOMENT OF THIS QSO (tier 3),'#10 +
      '    -- beside my_county / my_grid / my_state above: my_call .. my_source,'#10 +
      '    -- LAST in the table, so a log migrated by ALTER TABLE ADD COLUMN has'#10 +
      '    -- its columns in the same order as one created here. See'#10 +
      '    -- LOG_V3_QSO_COLUMNS.'#10 +
      '    -- my_source: WHERE THE my_* VALUES CAME FROM, and whether there'#10 +
      '    -- are any. NULL: never captured (a row from before schema 3) -- a'#10 +
      '    -- reader falls back to the session. Otherwise logged / assumed (a'#10 +
      '    -- multi-op peer''s QSO, stamped with this station''s values) /'#10 +
      '    -- imported / edited, and an empty my_* value means UNKNOWN.'#10 +
      ')';

   LOG_QSO_INDEX_AT =
      'CREATE INDEX idx_qso_at       ON qso(qso_at)';
   LOG_QSO_INDEX_CALLSIGN =
      'CREATE INDEX idx_qso_callsign ON qso(callsign)';

   (* "What else was this contact?" -- the query qso_set_id exists to answer,
     asked once per record by the ADIF exporter. *)
   LOG_QSO_INDEX_SET =
      'CREATE INDEX idx_qso_set      ON qso(qso_set_id)';

   (* Finding the set a contact already has, when another QSO of the same
      exchange arrives -- see SaveQSOGroupingByExchangeId. *)
   LOG_QSO_INDEX_EXCHANGE =
      'CREATE INDEX idx_qso_exchange ON qso(exchange_id)';
   LOG_QSO_INDEX_DUPE =
      'CREATE INDEX idx_qso_dupe     ON qso(callsign, band, mode) WHERE deleted = 0';

   (* The outbound queues are a WHERE clause, not a data structure. *)
   LOG_QSO_INDEX_UNSENT =
      'CREATE INDEX idx_qso_unsent     ON qso(id) WHERE sent_to_server = 0 OR server_dirty = 1';
   LOG_QSO_INDEX_UNSENT_UDP =
      'CREATE INDEX idx_qso_unsent_udp ON qso(id) WHERE sent_udp = 0 OR udp_dirty = 1';

   (* EVERY INDEX ON qso, for the rebuild: dropping the old table drops its
     indexes, and these put them back. uTestLogDroppedColumns pins that this
     list and the qso indexes in LOG_SCHEMA_STATEMENTS are the same set. *)
   LOG_QSO_INDEXES: array[0..6] of AnsiString = (
      LOG_QSO_INDEX_AT,
      LOG_QSO_INDEX_CALLSIGN,
      LOG_QSO_INDEX_SET,
      LOG_QSO_INDEX_EXCHANGE,
      LOG_QSO_INDEX_DUPE,
      LOG_QSO_INDEX_UNSENT,
      LOG_QSO_INDEX_UNSENT_UDP);

   LOG_SCHEMA_STATEMENTS: array[0..14] of AnsiString = (

      (* ONE ROW.  This is the log's own identity and its entry declaration,
        frozen when the log is created (tier 2). *)
      'CREATE TABLE contest ('#10 +
      '    id                INTEGER PRIMARY KEY CHECK (id = 1),'#10 +
      '    guid              TEXT NOT NULL UNIQUE,'#10 +
      '    contest_type      TEXT NOT NULL,      -- our ContestType, as a token'#10 +
      '    contest_name      TEXT NOT NULL,'#10 +
      '    created_at        INTEGER NOT NULL,   -- unix UTC'#10 +
      '    start_time        INTEGER,'#10 +
      '    end_time          INTEGER,'#10 +
      '    -- tier 2: the entry declaration, as sent in the Cabrillo header.'#10 +
      '    -- NEVER re-read from configuration at export -- that is issue #2.'#10 +
      '    my_call           TEXT NOT NULL,'#10 +
      '    category_operator TEXT,'#10 +
      '    category_assisted TEXT,'#10 +
      '    category_power    TEXT,'#10 +
      '    category_band     TEXT,'#10 +
      '    category_mode     TEXT,'#10 +
      '    category_station  TEXT,'#10 +
      '    category_time     TEXT,'#10 +
      '    category_transmitter TEXT,'#10 +
      '    category_overlay  TEXT,'#10 +
      '    club              TEXT,'#10 +
      '    my_park           TEXT,               -- POTA: constant for a whole log'#10 +
      '    soapbox           TEXT,'#10 +
      '    -- tier 2: station identity AS DECLARED FOR THIS LOG. Copied from the'#10 +
      '    -- JSON identity at creation; edited here it does not disturb the'#10 +
      '    -- next contest.'#10 +
      '    op_name           TEXT,'#10 +
      '    address           TEXT,'#10 +
      '    city              TEXT,'#10 +
      '    state             TEXT,'#10 +
      '    postcode          TEXT,'#10 +
      '    country           TEXT,'#10 +
      '    email             TEXT'#10 +
      ')',

      LOG_QSO_TABLE,

      LOG_QSO_INDEX_AT,
      LOG_QSO_INDEX_CALLSIGN,
      LOG_QSO_INDEX_SET,
      LOG_QSO_INDEX_EXCHANGE,
      LOG_QSO_INDEX_DUPE,
      LOG_QSO_INDEX_UNSENT,
      LOG_QSO_INDEX_UNSENT_UDP,

      (* WHERE THE OPERATOR LEFT OFF -- the state a restart has to put back.

        THIS REPLACES THE .RST RESTART FILE, which was a raw dump of fourteen
        globals written with sWriteFile and read back by offset. Two of its
        fourteen were the total record count and the QSO counts by operating
        mode; those are DERIVABLE -- is_run is a qso column -- and a second
        copy of a count is the two-stores problem the binary log already cost
        us, so they are not here. One was the contest name, which the contest
        table already holds for the same reason. One was the file format
        version, which dies with the file.

        The twelve that remain are genuine session state: nothing else in the
        program holds them, and losing them means an operator who restarts
        mid-contest loses both radios band, mode and speed memories, their
        frequency memories and the current operator.

        KEY/VALUE, AND ONE ROW PER ARRAY ELEMENT. FreqMemory is
        array[BandType, CW..Phone] of LONGINT, and writing it as one blob is
        how the restart file earned its version byte: the blob changes shape
        the day a band is added and the whole record becomes unreadable. A row
        per element means an added band is an absent row, which reads as a
        default rather than as corruption.

        TEXT for every value, exactly as the config table does and for the
        same reason -- one converter, in one place, rather than a typed column
        per kind of thing. *)
      'CREATE TABLE session_state ('#10 +
      '    key       TEXT PRIMARY KEY,'#10 +
      '    value     TEXT NOT NULL,'#10 +
      '    -- Unix UTC seconds. So that when this log was last closed can'#10 +
      '    -- be answered from the file itself.'#10 +
      '    saved_at  INTEGER'#10 +
      ')',

      (* EVERYTHING THE CONTEST .cfg USED TO CARRY.  When this is populated the
        .cfg is no longer necessary, which is the stated goal. *)
      'CREATE TABLE config ('#10 +
      '    -- The command exactly as CFGCA spells it -- "QSO POINT METHOD",'#10 +
      '    -- "EXCHANGE RECEIVED". That spelling is the contract with the'#10 +
      '    -- existing parser and with every .cfg an operator already has, so'#10 +
      '    -- it is the key rather than some tidier invented identifier.'#10 +
      '    command   TEXT PRIMARY KEY,'#10 +
      '    -- TEXT for every command regardless of its CFGCA type. The parser'#10 +
      '    -- already converts from text (that is what reading a .cfg IS), so'#10 +
      '    -- storing a typed value would mean converting twice and having two'#10 +
      '    -- places that disagree about what "TRUE" means.'#10 +
      '    value     TEXT NOT NULL,'#10 +
      '    -- WHERE THIS VALUE CAME FROM. Not metadata -- the precedence rule'#10 +
      '    -- depends on it. An explicit contest setting outranks the station'#10 +
      '    -- default (uCFG.pas), and with no .cfg file left there is nothing'#10 +
      '    -- else to tell the two apart.'#10 +
      '    --   contest  set for THIS contest; beats the station default'#10 +
      '    --   station  copied from the station config when the log was made'#10 +
      '    --   operator changed here, in this log, by the operator'#10 +
      '    source    TEXT NOT NULL DEFAULT ''contest'','#10 +
      '    set_at    INTEGER'#10 +
      ')',

      (* THE PROGRAM MESSAGES -- Alt-P.  A real table and not config rows,
        because they are structured and the editor wants them by (mode, key):
        FunctionKeyMemoryArray is array[CW..Phone, F1..AltF12] (LogCW.pas:56),
        two of them, CQMemory and EXMemory.
        mode ALSO HOLDS 'DIGITAL' SINCE ISSUE #460 (2026-12-12): the Digital
        row became a bank of its own. A VALUE, not a column, so the schema
        version did not move and the DDL text below (whose comment still says
        'CW' | 'PHONE') was left byte-identical. An older TR4W skips a DIGITAL
        row at open (uLogStore.RestoreEditedMessageMemories warns "names
        nothing this build knows"). *)
      'CREATE TABLE message ('#10 +
      '    -- CQMemory or EXMemory: which of the two arrays this is.'#10 +
      '    kind      TEXT NOT NULL,           -- ''CQ'' | ''EX'''#10 +
      '    mode      TEXT NOT NULL,           -- ''CW'' | ''PHONE'''#10 +
      '    -- ''F1''..''F12'', ''AltF1''..''AltF12'' -- KeyId''s spelling, which is'#10 +
      '    -- what AppendConfigFile already writes into a .cfg today as'#10 +
      '    -- "CQ MEMORY F1 = ..." (LogCW.pas:1366).'#10 +
      '    key_id    TEXT NOT NULL,'#10 +
      '    text      TEXT NOT NULL,'#10 +
      '    -- The button label. A separate string in the program'#10 +
      '    -- (SetCQCaptionMemoryString), so it is a separate column.'#10 +
      '    caption   TEXT,'#10 +
      '    -- SCHEMA 4 (Q113): 1 when the OPERATOR edited this memory. Only'#10 +
      '    -- these rows are put back when the log is opened; every other row'#10 +
      '    -- is the contest''s default as it stood at close, a record and not'#10 +
      '    -- a setting -- the contest builds its defaults afresh each time.'#10 +
      '    edited    INTEGER NOT NULL DEFAULT 0,'#10 +
      '    PRIMARY KEY (kind, mode, key_id)'#10 +
      ')',
      LOG_V5_DELIVERY_TABLE,
      LOG_V5_DELIVERY_INDEX,
      LOG_V5_DELIVERY_CONTACT_INDEX
   );

implementation

end.
