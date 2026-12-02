# The log-to-SQLite migration, in order

**The ordered task list, agreed with NY4I 2026-09-01.** The schema and its
reasoning are in [`SQLITE_LOG_SCHEMA_PLAN.md`](SQLITE_LOG_SCHEMA_PLAN.md); the
place this sits among the three big pieces is
[`DOMAIN_LAYER_SEQUENCE.md`](DOMAIN_LAYER_SEQUENCE.md). **This file owns the
ORDER and the exit criteria.** It does not restate the schema.

---

## Where this stands, 2026-09-08

**PHASES A, B, C AND D1 ARE COMPLETE, AND E IS THROUGH E3.** The binary log is
**IMPORT-ONLY**. The code says so at the one site that matters -- `tAddQSOToLog`
(`src/trdos/logsubs2.pas`): *"THE QSO GOES TO THE DATABASE, AND NOWHERE ELSE --
step B5. The .TRW write that stood here is gone."* `uLogShadow` no longer
exists, and the last binary WRITER of any kind, `MainUnit.MakeTestLog`, was
deleted in `fc1e907c`. **`uLogSource` has no source selection at all since
2026-09-24** -- it reads the SQLite log, full stop -- so the golden corpus
exercises the DATABASE.

**NY4I decided on 2026-09-08 that the `.TRW` is import-only AND Windows-only
going forward.** The three D7-binary test suites are scoped to Windows for that
reason (`05480bd3`). **On 2026-12-01 NY4I kept the importer in the program** and
had its record layout fixed for every CPU, so no build misreads a `.TRW`;
nothing stops an import off Windows. The three suites are still scoped to
Windows, apart from the record's size and offset tests.

**D1 IS DONE**, including the acceptance criterion it was written for:
`src/ui/lcl/uLogEditForm.pas` and `uLogSearchForm.pas` are LCL forms over
`TLogGrid`, and an X-QSO or deleted row is drawn from the RECORD
(`GridFetchRows` sets `Deleted` and `XQSO`), not from a flag smuggled into a
list item. `uLogEdit.pas` is gone.

**E1 and E2 ARE DONE.** `TLogRepository.LoadContestConfig` is read at log open
by `uLogStore.LogStoreApplyContestConfig`.

**E3 IS DONE -- 2026-09-14. THE `.cfg` IS NO LONGER NECESSARY, 13 OF 13.**
`tr4w/test/corpus/test-cfg-not-needed.sh` exports every corpus log twice, once
normally and once with the `.cfg` EMPTIED to zero bytes, and requires identical
output. It stood at 11 of 13; the two that failed were NOT missing settings --
every command in every `.cfg` was already captured and applied. Both were about
WHEN and about WHO:

* **The derivation latched its own answer as the operator's.** `My.Zone` and
  `My.Country` carry `ZoneWasSet` / `CountryWasSet` -- *did the operator state
  this, or is it ours to derive from the callsign* -- and
  `RecalculateMyCountryContinentAndZoneNew` wrote its derived value back through
  the property setter, which cannot tell who is assigning. Run it once before the
  callsign has arrived (which is exactly what a log without a `.cfg` does, since
  MY CALL now comes from the LOG) and the wrong answer becomes a stated answer
  permanently. `TMySettings.DeriveZone` / `DeriveCountry` assign without the
  claim, and `LogStoreApplyContestConfig` recomputes once the callsign is
  settled.
* **A log stamped with the wrong contest, for ever.** `contest_type` is derived
  at IMPORT from the first record's `ceContest` ORDINAL, and a `.TRW` written
  under an older `ContestType` layout maps it to a different contest.
  `uLogStore` now corrects the stamp when a contest `.cfg` disagrees -- which is
  what read-once-and-convert means.

**ONE DIVERGENCE AWAITS NY4I'S RULING**, recorded in
`test/corpus/known-divergences.txt` with the measurement: correcting that stamp
changes `winter_fd`'s ADIF, and the D7 reference contradicts ITSELF -- its own
`.cbr` says `WFD` and its `.adi` says `ALRS-UA1DZ-CUP`.

**NEXT: E4 is deliberately NOT a step** -- interpretation stays with
`fcontest.pas`. **T1 (`sqlTrace`) is designed and UNBUILT** -- there is no
`sqlite3_trace_v2` anywhere in the tree.

**DO NOT QUOTE A COUNT FROM THIS FILE. MEASURE IT.**
`tr4w/build/Build-Tests.ps1 -Run` for the unit tests,
`bash tr4w/test/corpus/export-d12-corpus.sh` for the corpus. On 2026-09-08 they
read: unit tests **22841/0** on Windows, **19897/1** on Linux, **10756/7** on
macOS; corpus **24 passed / 0 failed / 2 known-divergence**. Every figure below
this line is dated where it was written and has since moved.

---

### The record of how it got here -- reasoning, not status

**PHASE A IS COMPLETE, plus B1.** *(2026-09-01)* The crosswalk, the 23 columns it found
missing, the shared binary reader, the mapper, the exhaustive round-trip test
over real corpus logs, the importer, and `/IMPORTLOG` to reach it.
**Then: 22,398 unit tests, 0 failures; corpus 22/0/4.**

**It is provable rather than merely built:**

```
tr4w.exe /IMPORTLOG winter_fd.trw      1,316 QSOs in 63 ms
  qso rows 1316 · distinct guid 1316 · user_version 1
  application_id 0x54523457 · integrity ok
```

(From Git Bash, prefix `MSYS_NO_PATHCONV=1` -- MSYS rewrites `/IMPORTLOG` into a
Windows path and TR4W then treats it as a contest `.cfg`. The same applies to
`/EXPORT`.)

**B1 moved forward from Phase B, deliberately.** The importer needs the field
mapping, so writing it in A and repointing call sites in B is one definition
instead of two -- the alternative was a mapping inside the importer that B would
then have had to extract. Phase B is now purely task B2: the thirteen sites.

**Five defects were found by running the mapper over real logs**, not by reading
them, and every one would have reached an operator. They are recorded in
[`CONTEST_EXCHANGE_CROSSWALK.md`](CONTEST_EXCHANGE_CROSSWALK.md) as findings 1-5;
the sharpest is that `ContestExchange.id` identifies the EXCHANGE, not the QSO --
county-line contacts share it, so it cannot be the unique row key.

**B3 IS GREEN, AND ITS SCRIPT IS DELETED -- 2026-09-24.** The measurement was
**13 logs, 1,855 QSOs, 0 differences**: exported from the database, TR4W
produced BYTE-IDENTICAL ADIF and Cabrillo to exporting from the binary log, and
the golden corpus still read 22/0/4 against the D7 references. *(That corpus
figure is the 2026-09-01 one; C3 closed two divergences and it is 24/0/2
today.)*

`compare-stores.sh` asked *"changing ONLY the source of the QSOs, do the bytes
change?"*, and **that question is settled and cannot be re-opened by the same
means.** Its subject became the IMPORT-ONLY legacy store when B5 removed the
binary write path, and when the golden corpus's fixture became a `log.db` on
2026-09-24 it lost seven of its thirteen logs with them -- so what remained was
a legacy read path measured over half a corpus. NY4I: *"Dropping an unneeded
test is fine."*

**B3 CANNOT BE RE-RUN, AND THE RECIPE THAT STOOD HERE NO LONGER WORKS.** The
script is in git history at `badc63c5~1` and needs a `.cfg` and a `.TRW` per log
-- six of those D7 logs survive as unit fixtures in
`tr4w/test/unit/fixtures/binarylog/` -- but it also needs **`/EXPORTTRW`, and
that switch was REMOVED on 2026-09-24** (NY4I: *"remove /exporttrw"*). Checking
out the script alone would give a run that forces nothing and compares the
database against itself: 13 identical, proving nothing. That is the failure the
script's own header warned about, and it is now the only thing it can do.

**AND IT CANNOT BE RE-OPENED BY PUTTING A SWITCH BACK EITHER, BECAUSE THERE IS
NO LONGER A SOURCE TO SELECT.** `/EXPORTTRW` and `/EXPORTDB` were the only two
assignments to `LogSourceKind` in the tree. Removing the first made `lsBinary`
unassignable, which left the second re-asserting the only value the variable
could hold and the `else` arm of eleven `case` statements in `uLogSource`
unreachable -- code that compiles clean, with no possible compiler diagnostic,
advertising a choice the program cannot make. So **`LogSourceKind`,
`TLogSourceKind`, both enum members, `LogSourceDescription`, `/EXPORTDB` and
the whole binary read path were REMOVED on 2026-09-24** (NY4I, delegated
decision). `uLogSource` now reads the database in a straight line.

Re-opening B3 therefore means **reconstructing a second reader**, not
restoring a flag: a source abstraction that does not exist, a `/EXPORTTRW`
equivalent to select it, and a corpus whose fixture is a `.TRW` again. That is
new work, and it is the honest price of re-asking a question that was answered
byte-for-byte over 1,855 QSOs.

**WHAT DID NOT CHANGE: IMPORT.** `uLogBinaryFile` and `uLogImport` still read a
`.TRW` to BUILD a database -- that is how an operator upgrading from 4.x gets
their logs in, it is covered by unit tests, and six D7 fixtures in
`tr4w/test/unit/fixtures/binarylog/` pin it. Reading a `.TRW` to convert it is a
different question from selecting one as a live source, and only the second was
removed. A call-graph walk from the externally-referenced symbols confirmed the
removal orphaned nothing at the time. (Those binary-file routines --
`OpenLogFile`, `ReadVersionBlock`, `ReadLogFile`, `CloseLogFile`,
`tSetFilePointer` and the `LogHandle` global -- are all DELETED since: the last
live caller, the WAE QTC mark, now writes through the store; issue 385,
2026-11-26.)

**B4 IS DONE.** Every log READ goes through `uLogSource` and the default is the
database: `tr4w/test/corpus/export-d12-corpus.sh` passes against the D7
references while reading from SQLite, and an export still produces all 101 QSOs
with the `.TRW` deleted from disk. *(It read 22/0/4 when this was written; C3
has since taken it to 24/0/2.)*

*Written at B4, and NO LONGER TRUE:* the eight WRITE sites and the five
read-modify-write sites were still on the binary log at that point. **They moved
at B5 and the binary write path is gone** -- see the top of this section.

**B5 WAS BLOCKED ON A DECISION ONLY NY4I COULD MAKE. HE MADE IT, AND B5 IS
DONE.** The paragraphs below record what the blocker WAS, because the CRC
question they describe is still owed by the new multi-station protocol -- see
*"So B5 is not blocked; the CRC is not a constraint"* further down, which is the
later and governing text.

**THE LOG CRC32 IS A WIRE VALUE.** Multi-op synchronisation decides whether two
logs are identical by comparing a CRC32 **of the raw .TRW bytes**, computed
independently at each end:

| | |
|---|---|
| client | `uNet.ProcessServerLogInfo` -> `tUpdateLog(actGetCRC32)`, which CRCs the memory-mapped `.TRW`, plus `GetFileSize` |
| server | `tr4wserverUnit:925` -> `GetCRC32(MapBase^, dwSize)` over ITS `.TRW` |
| compared | `if s^.liLocalCRC32 <> s^.liSeverCRC32 then` |

A database has no canonical bytes, so this cannot be ported -- it has to be
**redefined**, and redefining it is a protocol change touching two programs:

1. **What replaces it.** A digest over an ordered projection of the rows is the
   obvious answer, but it has to be specified exactly -- which columns, in which
   order, with what normalisation -- because both ends must compute it
   identically from different code.
2. **`tr4wserver` still keeps a `.TRW`.** B5 does not move it. Either the server
   moves to SQLite too, or the digest is defined so both stores can produce it.
3. **Mixed versions.** A 4.x station and a 5.x station in the same multi-op need
   to agree, or they will decide their logs differ forever and resynchronise
   endlessly. Whether that matters is NY4I's call, not a reading of the code.

Nothing here is guessable from the source, which is why B5 stops at this line
rather than picking an answer. **Everything else in B5 is ready to go the moment
it is decided.**

**C3 IS DONE and it closed two corpus divergences: 22/0/4 -> 24/0/2.** It was
not the storage change the task list expected -- it was a live scoring bug.
`MyZone` holds the CQ zone and every arm that sends "my zone" sent it,
including the contests whose exchange is the ITU zone, while `MY ITU ZONE` was
read by no export path. `PostUnit.ZoneSentForThisContest` decides from
`ContestsArray[Contest].ZnM`.

**E1 IS DONE: the log carries its own configuration.** Every live `CFGCA` row
and every named function-key memory is captured into the `config` and `message`
tables at each log open. Measured on `iaru_hf`: **410 config rows (7 `contest`,
403 `station`) and 40 messages.**

E1 only WRITES. Nothing reads these yet, and the split is deliberate: writing
cannot change how the program behaves, so it is verifiable by looking at a real
log rather than by trusting a reading of the code. **E2 is the step that can
break a contest**, because it makes the stored values authoritative and that
interacts with the `csJSON` / `csOwned` / `tr4w.ini` precedence NY4I designed.

**A useful confirmation fell out of it.** The `contest`-sourced rows include
`CATEGORY-ASSISTED=ASSISTED`, `CATEGORY-BAND=ALL` and `CATEGORY-OPERATOR=MULTI-OP`
-- exactly the three tags section 12c reports as ABSENT from the generated
Cabrillo. So the `.cfg` values are parsed and recorded; they are dropped at
APPLICATION, because those rows are `csJSON` and therefore inert. The fix is a
config-layer one and the data to prove it is now in the log.

**E2 IS NOW DONE** -- the rows are read at log open by
`uLogStore.LogStoreApplyContestConfig`, which also documents why the contest
comes from the `contest` TABLE rather than from a captured `CONTEST` row.
B2 is done (all eight write sites), and C1/C2 with it.

---

## Why there is a list at all

NY4I, 2026-09-01, on being shown the mapper plan:

> *"My original idea about a QSO class is inexorably linked to the database.
> Having an in-between stop does not buy us anything. So I think the database may
> be more tied to the contest factory than we think, otherwise there is throwaway
> code."*

A fair challenge, and it is the same question that opened the day — can the log
move before the contest factory, or must they go together. Two measurements
decide it.

**THE STORAGE SEAM IS 13 SITES, NOT 430.** `ContestExchange` has 430 references
across 34 units, which is what makes it look inseparable. But those references
*mutate* the record. Only these touch storage:

| | where |
|---|---|
| **8 writes** | `MainUnit` 9005, 10044 · `LOGSUBS2` 590, 2526 · `uEditQSO` 751 · `uNet` 1212, 1395 · `uQTCS` 327 |
| **5 reads** | `LogHandle` readers |

Swapping the file for a database touches thirteen places. That narrowness is the
entire reason storage and the factory separate.

**AND THE THROWAWAY RISK IS REAL BUT AVOIDABLE, BY A DECISION WE HAVE ALREADY
MADE TWICE.** If the QSO object persists itself (Active Record), then mapper code
written as free functions over a record *does* get relocated when the record
becomes a class, and NY4I's instinct is right. With a **repository** it does not:

```pascal
TLogRepository.Save(const aQso: ContestExchange)   { phases A-E }
TLogRepository.Save(const aQso: TContestQSO)       { after the factory }
```

The expensive part -- 71 field decisions, the enum encodings, `TQSOTime` to unix
-- is identical and stays put. What changes is a parameter type.

That is also what TR4QT actually does, which is worth knowing precisely because
it contradicts the instinct above: `struct QSO` (`QSO.h:37`) is a plain **value
type** that does not persist itself, and `QSORepository::saveQSO(QSO&, int)`
saves it. Data Mapper, not Active Record. Section 4e of the schema plan arrives
at the same answer independently, from the aliasing hazard -- a record assignment
copies, a class assignment aliases, and Pascal reports neither.

**Where NY4I is more right than the plan admitted.** The QSO half is independent
of the contest factory. **The configuration half is not.** `EXCHANGE RECEIVED`,
`QSO POINT METHOD` and `DOMESTIC MULTIPLIER` are contest *definition*, and
`fcontest.pas` is what interprets them. Storing them is storage; interpreting
them is the factory. Phase E is drawn on exactly that line.

---

## THE DECISION THIS LIST IS WRITTEN AGAINST

**Repository (Data Mapper), not Active Record.** Phases A to C are written
against it. If it is reversed, they need re-planning rather than adjusting --
so reverse it now or not at all.

---

## Phase A -- build the oracle bridge

**Nothing after this is judgeable without it**, and it is the one genuinely
transitional piece in any ordering: the golden corpus reads binary `.trw` through
the export path, so without an importer the only proof that scoring and Cabrillo
did not move disappears at the moment it is most needed.

| # | task |
|---|---|
| **A1** | **DONE.** **The `ContestExchange` crosswalk -- all 71 fields.** Each mapped to a column, or recorded as not persisted **with the reason**. Not a summary: the list is the deliverable |
| **A2** | **DONE (23 columns).** **Add the missing columns.** Free right now -- the schema is version 1 and nothing has written a log. It stops being free the day an operator has one |
| **A3** | **DONE (the reader; `uLogBinaryFile`).** **The `.trw` importer.** `test\logdump\logdump.lpr` already reads `TLogHeader` + records and is cross-checked against ADIF export by `test\python\verify_adif_export.py`. That is the reader; do not write a second one |
| **A4** | **DONE.** **The exhaustive pin test**: `.trw` -> rows -> `ContestExchange`, field by field |

**Already found missing in A1, before it is even written:** `ceComputerID` (the
multi-op station letter -- it identifies whose QSO a record is and drives the
Cabrillo transmitter digit); `ceXQSO` (**not** the same as `deleted` -- the
contact happened and is kept for the other station's NIL protection but is not
claimed); `ceRecordKind` (`rkQSO`, `rkQTCR`, `rkQTCS`, `rkNote` -- a log record
is not always a QSO); the legacy `ceQSOID1`/`ceQSOID2`; and the four multiplier
flags.

**A4 is not optional and not a formality.** CLAUDE.md rule 9: a silently
defaulted field reads as a legal zero. An undeclared capability, an
uninitialised `maxLen` and a wholesale `DefineCapabilities` override have each
produced exactly this defect in this tree already.

**Exit:** a corpus log imports and the reconstructed `ContestExchange` matches
what `logdump` reads. **No contest-factory work.**

## Phase B -- swap storage

| # | task |
|---|---|
| ~~**B1**~~ | **DONE IN PHASE A** -- `TLogRepository`, `Save` / `Load` over `ContestExchange` as a value type. Moved because the importer needs the field mapping, and writing it twice was the alternative |
| **B2** | **DONE** -- all eight write sites. Not purely mechanical; see below |
| **B3** | **THE EQUIVALENCE GATE, and now the pivot of the whole migration** -- export from the DATABASE and diff against the same frozen D7 references. See below |

**Exit:** corpus **22 passed / 0 failed / 4 known** with the log in SQLite --
**met**, and C3 has since taken it to 24/0/2.
**No contest-factory work.**

### B3 IS THE GATE, AND THE `.TRW` IS A TEST BENCH -- NY4I, 2026-09-01

> *"Going forward, there's nothing we care about that's reading TR4W log files.
> So this is strictly a test bench for you to validate what you're doing in the
> SQL file. Once we're convinced of the SQL file, I'd say we completely abandon
> the TR log file. I'm not even sure it's relevant to be reading it. And once we
> start working on the edit window and the editable log window, I don't think we
> deal anything with the TR log file at that point. So we just need to get to the
> point where we're satisfied with the log file and then say, okay, that corpus
> is done, now we're gonna have a new corpus that uses the database."*

**This removes the constraint the earlier phases were shaped around.** There is
no external reader to stay compatible with, so the binary log has exactly one
remaining job -- being the thing the database is checked AGAINST -- and it holds
that job only until B3 is green.

**THE NEW CORPUS NEEDS NO NEW REFERENCES, which is the point.** The 26 frozen
artifacts were written by **D7, a different program**, and that independence is
the entire value of the oracle. Only the SOURCE changes:

| | today | after B3 |
|---|---|---|
| source | 13 D7-written `.TRW` | 13 `.db`, converted ONCE by `/IMPORTLOG` |
| exporter | reads the binary log | reads the database |
| reference | **the same 26 D7 files** | **the same 26 D7 files** |

So the pivot is a fixture conversion, not a re-baselining -- and re-baselining an
oracle against the program it is meant to police would have destroyed it. **Run
BOTH sources against the references before dropping the binary one**: two
independent paths agreeing on 26 byte-exact artifacts is the proof, and it is
available only while both exist.

### Then the read flip, and the retirement -- IN THIS ORDER

| # | task |
|---|---|
| **B4** | **DONE. Flip the readers.** Export, the editable log and search source from the database. *(At B4 the binary log was still written; B5 removed that.)* |
| **B5** | **DONE. Stop writing it.** `uLogShadow` is deleted -- it was an adapter with nothing left to adapt -- and with it the drift check, the rebuild-from-binary and the `.TRW` writer. `MainUnit.MakeTestLog`, the last writer of any kind, went in `fc1e907c` |

**KEEP THE `.TRW` READER. DELETE EVERYTHING ELSE.** `uLogBinaryFile`'s reader is
a tested leaf reached by `/IMPORTLOG`, and it is what lets an operator bring a
4.x or D7 log into 5.x. NY4I is right that nothing READS these logs going
forward, and a one-time importer is not that -- it is the door out of the old
format, and deleting it is the one step here that cannot be undone cheaply.
Its cost is a unit nobody calls during a contest.

### THE POSTURE INVERTS AT B5, and it will not do so by itself

Today a shadow failure is free: `uLogShadow` swallows every exception, reports
once, switches off, and the binary log carries the contest regardless. **That
rule is correct only while there is a fallback.** After B5 there is none, and
code that quietly stands down after a write failure is code that silently stops
logging a contest.

So B5 is not only deletions: every `except` that currently disables the shadow
becomes an error the operator is TOLD about. This is a deliberate reversal, and
if it is not made deliberately it will not be made at all -- the code reaches
that state unchanged and looks fine.

### B2 is mostly UPDATEs, not appends — and the first sizing of it was wrong

**Corrected 2026-09-01.** The first pass through this said "six pure appends,
two edits" from a sample. Reading all eight, it is the other way round:

| site | routine | seeks to | so it is |
|---|---|---|---|
| `LOGSUBS2:2526` | `tAddQSOToLog` | `FILE_END` | **APPEND** -- the main logging path |
| `MainUnit:10044` | `ImportFromADIF` | `FILE_END` | **APPEND** |
| `MainUnit:9005` | random test-log generator | its own handle | **APPEND**, and not the live log at all |
| `LOGSUBS2:590` | `DeleteLastContact` | `-1 record` | **UPDATE** the newest row |
| `uNet:1395` | `UpdateRec` | `-1 record` | **UPDATE** the newest row |
| `uQTCS:327` | `SetSendedQSOs` | `-1 record` | **UPDATE** the newest row |
| `uEditQSO:751` | editing a QSO | `IndexInMap, FILE_BEGIN` | **UPDATE** by byte offset |
| `uNet:1212` | `FindAndUpdateQSOInLog` | a scanned position | **UPDATE** by search |

**Three appends and five updates.** So `SaveQSO` alone does not carry B2, and the
repository needs a real update path before any of it can move.

#### The identity question, answered by measurement rather than by choosing

`FindAndUpdateQSOInLog` looked like the answer, because the program ALREADY has
to find a QSO to update and does it by matching **`(ceQSOID1, ceQSOID2)`**,
scanning backwards from the end of the file. That is the pair the schema stores
as `session_id` / `session_seq`, so it seemed free.

**It is not unique.** Imported and counted across four corpus logs:

| log | rows | distinct `(session_id, session_seq)` |
|---|---:|---:|
| `winter_fd_2025_w4ta` | 1316 | **3** |
| `arrl_ss_ssb_2024_w4ta` | 206 | **2** |
| `florida_qp_2026_ny4i` | 5 | 3 |
| `cqww_ssb_2025_ny4i` | 101 | 101 |

In winter_fd, **1,314 of 1,316 rows are `(0, 0)`**. The pair is stamped only on
the network path (`MainUnit:9115`, `LOGSUBS2:1556`), so `FindAndUpdateQSOInLog`
is correct in its own context -- in a multi-op session the QSOs it looks for ARE
stamped -- and is **useless as a general row identity**. Keying the other four
updates on it would have matched 1,314 rows at once.

**So the answer is `qso.id`**, the schema's own `INTEGER PRIMARY KEY
AUTOINCREMENT`. It needs no new field on `ContestExchange`, no guid plumbing and
no decision: the three "rewrite the newest record" sites want the id the insert
just returned, and `uEditQSO` wants the id of the row it loaded -- which is
exactly what `IndexInMap` is today, one representation later.

`FindAndUpdateQSOInLog` keeps its own key, because its key is the right one for
its job: `WHERE session_id = ? AND session_seq = ?`, which also turns an O(n)
backwards scan of the whole log into one indexed statement.

## Phase C -- event sourcing, which is the payoff

| # | task |
|---|---|
| **C1** | Store `exchange_sent` per QSO **at log time**, not rebuilt from station globals at export |
| **C2** | Capture the tier-2 entry declaration **at log creation**. This also closes section 12c: a headless export currently ships a Cabrillo file with three `CATEGORY` lines missing and a `CATEGORY-MODE` contradicting the log's own configuration, and `golden_diff.py` cannot see it because it drops header lines. **DONE 2026-10-17 (Q61), schema plan §12f:** the declaration is written once, on the open that made the log (it had been rewritten on every open); the 12c header defect is closed by the categories reading their one value, the log's `config` statement -- all 52 corpus category lines now match D7. No schema change. |
| **C3** | `MyZone` does double duty for the CQ and ITU zones, and `MY ITU ZONE` is read by no export path. Store the zone that was **sent** |

**Exit:** the four known divergences go green. **Issue #2 closed with no
contest-factory work at all** -- which is the concrete answer to "does the
database have to wait for the factory".

## Tooling -- asked for while the SQLite work is live

| # | task |
|---|---|
| **T1** | **`sqlTrace`: an extended trace option that logs the SQL we actually run.** NY4I, 2026-09-02, and the key is already in his `settings/tr4w.json` under `logging`, beside `hamlibTrace` and `telnetDebug` -- which is the pattern to follow. Register a callback with **`sqlite3_trace_v2()`** on the log connection when the flag is true, with an event mask of **`SQLITE_TRACE_STMT or SQLITE_TRACE_PROFILE`**: `STMT` gives the statement as it begins (expanded SQL, or the comment text for a trigger), `PROFILE` gives the statement plus its run time in **nanoseconds** when it finishes. References: <https://sqlite.org/c3ref/trace_v2.html> and <https://runebook.dev/en/docs/sqlite/c3ref/profile>. |

### T1 is DESIGNED, not just proposed -- measured 2026-09-02

NY4I pointed at FPC's `sqlite_trace_func` and asked whether a binding was needed
at all. Chasing that answered the whole design.

**First, the unit in that screenshot is the wrong SQLite.** `sqlite.pp` is FPC's
**SQLite 2** unit, and `sqlite_trace_func(pointer, PAnsiChar)` is the v1 shape --
no timing, and not the library we link.

**What FPC 3.2.2 actually offers for SQLite 3** (`packages/sqlite/src/sqlite3.inc`):

| | |
|---|---|
| `xTrace` / `sqlite3_trace` | line 505/508 -- declared, and marked **`deprecated`** |
| `xProfile` / `sqlite3_profile` | line 506/509 -- declared, **`deprecated`** |
| `sqlite3_trace_v2` | **not declared at all** |
| `SQLITE_TRACE_STMT` / `_PROFILE` | **not declared at all** |
| `SQLiteLibraryHandle: TLibHandle` | line 1173, **in the INTERFACE** -- public |

**And the shipped DLL is SQLite 3.53.4 and exports all three**
(`sqlite3_trace_v2`, `sqlite3_trace`, `sqlite3_profile` -- checked in
`target/sqlite3.dll`).

**So the "new DLL binding" objection dissolves.** `SQLiteLibraryHandle` is the
handle FPC has ALREADY loaded, from the name in `SQLiteDefaultLibrary` -- which
is FPC's own per-platform constant, `'sqlite3.dll'` on Windows and
`'libsqlite3.' + SharedSuffix` elsewhere. Resolving through it is neither a new
library nor a hardcoded file name, which is what the rule is actually about:

```pascal
pointer(sqlite3_trace_v2) :=
   GetProcedureAddress(SQLiteLibraryHandle, 'sqlite3_trace_v2');
```

**DECIDED (NY4I, 2026-09-02): this is the path.** *"The SQLiteLibraryHandle
path is better."* Not a default arrived at by elimination -- it was chosen over
the alternative of using the two deprecated entry points FPC already declares,
which would have needed no new declaration at all.

**And the connection handle needs no trick either.** `TSQLConnection.Handle` is
a PUBLIC property (`sqldb.pp:293`) returning `TSQLite3Connection.fhandle`, so the
`psqlite3` is simply `psqlite3(FConnection.Handle)`. No descendant access
required, unlike `execsql`.

**Therefore: use `trace_v2`, not the deprecated pair.** The v1 route would need
nothing new at all, which is its whole appeal -- but SQLite deprecates both, FPC
flags both `deprecated`, they are omitted entirely from a DLL built with
`SQLITE_OMIT_DEPRECATED`, and covering both events needs two callbacks where
`trace_v2` takes one mask. Nothing is bought by it.

**What to write:**

| | |
|---|---|
| declare | the callback type (`cdecl`), `SQLITE_TRACE_STMT = $01`, `SQLITE_TRACE_PROFILE = $02`, and the `sqlite3_trace_v2` function variable |
| resolve | from `SQLiteLibraryHandle`, once, on first use |
| register | on `TLogDatabase.OpenConnection` when `sqlTrace` is true, mask `SQLITE_TRACE_STMT or SQLITE_TRACE_PROFILE` |
| unregister | pass a nil callback before closing |

**Four things that will still bite:**

- **A nil pointer means an OLD DLL, not a bug.** `trace_v2` arrived in SQLite
  3.14 (2016). Resolve, test for nil, and LOG THAT TRACING IS UNAVAILABLE --
  never call it. A nil call is an access violation with no message.
- **The callback is `cdecl` and runs on whichever thread is executing the
  statement.** Log and return. Never re-enter SQLite from inside it -- no
  queries, and in particular no `sqlite3_expanded_sql` follow-up work beyond
  what the callback already hands you.
- **`sqlTrace` is a `logging` key, so it needs THREE halves**: read it in
  `LoadFromJSON`, write it in `SaveToJSON`, and add it to the known-key list in
  `CollectUnknownKeys`. Miss the third and the feature reports ITSELF as an
  unknown option -- which is exactly how the reporting was proved to work.
- **Traced SQL can contain bound parameter VALUES** -- callsigns, and any
  password that passes through a query. It is off by default and the log is a
  file operators mail to developers. Say so where the option is defined.

**NO `{$IFDEF WINDOWS}` / `{$IFDEF DARWIN}` IS NEEDED HERE, and that is the
result worth keeping.** NY4I expected some would be unavoidable. They are not,
for one reason: the platform difference is the LIBRARY NAME, and we never say
it. FPC's `SQLiteDefaultLibrary` holds it and `SQLiteLibraryHandle` is the
already-open handle to it, so this code names no file on any platform. That is
the same shape as the HamLib conclusion in CLAUDE.md -- *one place knows, and
nothing else does* -- reached here for free instead of by writing a wrapper.

**Contributing `trace_v2` upstream to FPC is A LAST RESORT, not the plan.**
NY4I raised it and then bounded it: *"but that is only a last resort."* The gap
is genuinely upstream's -- `sqlite3.inc` stopped at the two deprecated v1 entry
points -- and the patch would be small, three declarations plus one line in
`LoadAddresses`. But it is work on someone else's release schedule to obtain
something `SQLiteLibraryHandle` already gives us today, so it is worth raising
only if the local declaration turns out to be carried for a long time and we
would rather it stopped being local.

Our declaration is therefore shaped deliberately to MATCH what `sqlite3.inc`
would declare, so that adopting an upstream version later is a deletion rather
than a rewrite.

**And the deprecated pair was CONSIDERED AND REJECTED, so nobody re-proposes
it.** `sqlite3_trace` + `sqlite3_profile` are declared by FPC today and would
need no new surface whatsoever -- that is their entire appeal, and it is why the
question was asked. Against it: SQLite deprecates both, FPC flags both
`deprecated`, a DLL built with `SQLITE_OMIT_DEPRECATED` omits them so the nil
test is required either way, and covering both events takes two callbacks where
`trace_v2` takes one mask. The saving was one declaration; the cost was building
new work on an entry point its own authors have retired.

**PROFILE reports nanoseconds**, not milliseconds -- an `sqlite3_uint64`. See
<https://sqlite.org/c3ref/trace_v2.html>.

## Phase D -- the editable log

| # | task |
|---|---|
| **D1** | `uLogEdit` and `uLogSearch` as an LCL **virtual list** (`OwnerData` / `OnData`), **against the database and never the binary log** -- NY4I: *"once we start working on the edit window and the editable log window, I don't think we deal anything with the TR log file at that point."* So D comes after B4, and its byte-offset seeking (`uEditQSO:751`) is not ported, it is deleted |

### D1 MUST GREY X-QSO ROWS -- a known, deliberately unfixed defect

**Found on the bench 2026-09-02 and NOT fixed, on NY4I's call:** *"if the
view/edit window is still windows dialog, then save that and fix on the LCL
form."*

**What happens today.** An X-QSO applied from View -> Edit Log is WRITTEN
correctly -- verified in the database, `is_xqso = 1` on the record the operator
chose -- but the row does not grey out in that window, so it looks as though
nothing happened. The main window greys it correctly, which is what makes the
Edit Log window look broken rather than incomplete.

**Why.** The greying is `NM_CUSTOMDRAW`, and it exists in exactly ONE place:
`uMainWindowProc.pas:574`, the main window's proc. It returns
`CDRF_NOTIFYITEMDRAW` at `CDDS_PREPAINT`, then at `CDDS_ITEMPREPAINT` sets
`clrText := $00808080` when the row's per-item `lParam` is 1 -- the flag
`MainUnit.SetRowXQSOFlag` stashes when the row is added. `LogEditDlgProc`
handles `NM_DBLCLK` and nothing else, so its rows are never asked about.
`uLogSearch` has the same gap.

**Why it was not simply copied over.** Adding an `NM_CUSTOMDRAW` arm to
`LogEditDlgProc` is perhaps fifteen lines, plus the `DWL_MSGRESULT` dance a
DIALOG proc needs and a window proc does not -- and all of it is deleted the
moment this window becomes a form. It would also be a SECOND copy of the
custom-draw rule, in a tree that has just been bitten twice by exactly that.

**So this is an acceptance criterion for D1, not a bug to fix first:**

- an X-QSO row is visibly distinct in the Edit Log window and in Log Search,
  not only in the main window;
- the rule is stated ONCE. On a virtual list this is a font colour in the draw
  or data event, so the per-item `lParam` smuggling and `SetRowXQSOFlag`
  disappear with it -- the row can simply ask the record.

**And check the other flags while there.** `ceQSO_Deleted` gets a caption
treatment in `tAddContestExchangeToLog`; X-QSO was the one that surfaced
because it is the one NY4I tested.

### THE ROW'S APPEARANCE IS THREE RULES IN ONE PROCEDURE, AND ONE OF THEM IS DOS

**NY4I, 2026-09-02, on Alt-Y:** *"the way that TR4W leaves a row blank when you
delete the last record with ALT-Y. That is a very DOS way to do it."*

He is right, and it is worth knowing WHY it looks like that: **Alt-Y is not a
delete.** It toggles `ceQSO_Skiped` on the newest record and is REVERSIBLE --
its own message says *"Use Alt-Y to restore it"* (`logsubs2.pas:583`). The
record stays in the log, so it keeps its row, and the row is blanked. A hole
where a QSO was.

**THREE FLAGS DRIVE ROW APPEARANCE AND ALL THREE ARE HANDLED DIFFERENTLY**, all
inside `tAddContestExchangeToLog`:

| flag | set by | shows as |
|---|---|---|
| `ceQSO_Skiped` | Alt-Y, reversible | a BLANK row |
| `ceXQSO` | the editor's checkbox | grey -- and only in the main window |
| `ceQSO_Deleted` | the editor's checkbox | an `RC_DELETED` caption |

**So the row-appearance rule is stated three ways in one procedure and not at
all in the other windows.** That is the same shape as the X-QSO greying gap
above, and it has the same fix: the rule belongs beside the column text, stated
once, where every window asking "what does this QSO look like" can reach it.

**RECOMMENDED, and it is NY4I's call: mark the row, do not blank it and do not
hide it.** Hiding is what a delete normally looks like, but Alt-Y is a TOGGLE:
a row that vanishes makes the undo undiscoverable and renumbers the log under
the operator mid-contest. Marked-and-visible also matches the X-QSO treatment,
so one rule covers both, and the blank row -- which carries no information at
all -- goes away either way.

**AND THE FIXED ROW COUNT GOES WITH IT** (NY4I): the main window's editable log
becomes a scrolling view that follows the newest QSO, not `LinesInEditableLog`
rows. `EditableLogFirstRecord` / `EditableLogRowToRecord` exist to keep the
fixed-window arithmetic honest until then, and are deleted with it.

**AND THE `ROW COUNT` SETTING IS RETIRED WITH IT** (NY4I: *"The ROW COUNT option
goes away too"*). It is a csJSON row today, so retiring it is the three-part
move CLAUDE.md describes -- `csRem`, the `RegisterStoredSetting`, and
`MIGRATED_COMMANDS` -- and `Lint-SettingsMigration` fails the build if those
three disagree. `LinesInEditableLog` (`VC.pas:2856`) goes with it, along with
its readers in `LoadinLog`, `LOGSUBS2`'s trim and the window sizing in
`MainUnit`.

These were the last two hand-built Win32 dialogs -- **both are LCL forms now**
(`src/ui/lcl/uLogEditForm.pas`, `uLogSearchForm.pas`) -- and NY4I parked them
here on purpose: *"I suspect those are so coupled to the sqlite database it would be
better to do those two right after the log is moved to a database."* They fall
out of a log that has a model rather than being a project of their own.

## Phase E -- configuration and messages -- the factory boundary

| # | task |
|---|---|
| **E1** | **DONE.** Write `config` + `message` from the current `.cfg` at log creation |
| **E2** | **DONE.** Read them at log open -- `uLogStore.LogStoreApplyContestConfig` |
| **E3** | **DONE** 2026-09-14. `.cfg` becomes **import only** -- the stated goal: *"when done, the .cfg file should not be necessary"* |
| **E4** | **STOP THERE.** Interpretation stays with `fcontest.pas` |

E4 is the whole point of drawing the line here. Storing the contest definition is
storage; deciding what `QSO POINT METHOD = ONE PHONE TWO CW` *means* is the
factory. Fusing the two is how a storage change becomes a contest-engine change.

**And do not derive scope from `crC: 1`.** 29 of the 415 `CFGCA` rows carry it
and it means *"SaveNewContest writes this"*. The shipped `Idaho QSO Party.cfg`
sets `EXCHANGE RECEIVED`, `DOMESTIC MULTIPLIER`, `QSO POINT METHOD`,
`MULT BY BAND` and `CONTEST TITLE` -- **all five are `crC: 0`**.

**Exit:** the `.cfg` is no longer necessary, and `FCONTEST` still owns meaning.

## Phase F -- the contest factory

| # | task |
|---|---|
| **F1** | **REVISED (NY4I, issue 386): `ContestExchange` STAYS A RECORD WITH A COMPILE GUARD, not a class.** A value type with no managed field and no virtual method, gaining methods where they remove duplication (`Clear`, `SameBytes`). The guard is `VC.TContestExchangeMustStayUnmanaged` (a variant part refuses a managed field at compile time); `Lint-ContestExchangeBytes` ratchets every byte operation on it outside an allow-list; the store owns the server-dirty flag on an operator's edit (`uLogStore.OwedToTheServer`). **Batch B DONE (2026-11-26): the record MAY widen now.** The `.TRW` is read through `uLogBinaryFile.TTrwRecordV17` (the D7 v1.7 layout, frozen with literal types; size checked at compile time and every offset pinned literally in `uTestLogBinaryFile`) and carried across by `TrwRecordToQso`, field by field (a byte-flip test proves every file byte reaches the QSO; a note crosses as text). The header is `TTrwHeaderV17` (literal 376). Deleted as dead: `AskConvertLog` and the v1.5/v1.6 records (no caller), `TLogHeader`/`LogHeader`, `ContestExchangeArray`, `SizeOfContestExchange`, `TNetSynQSOInformation` (id 1060 keeps a literal 382-byte frame), the SERVERLOG.TRW torn-tail repair in `uServerLogHealth`. Checked once with a 500-byte record: app, server and tests built, the fixture imports were identical, and the one test that still patched a `.TRW` at `SizeOf(ContestExchange)` was repointed (not re-run with the pad after that; the corpus was not run at 500). Why not a class: aliasing (`b := a`) and `FillChar` both compile silently wrong, and no need for shared identity was found -- issue 386 |
| **F2** | Harvest per-contest initial state out of `fcontest.pas`; the `config` table becomes the factory's input rather than a file |
| **F3** | `case Contest of` -> the factory: scoring, multipliers, exchange parsing |
| **F4** | The **sending** half of the rover problem. `MyGrid` is substituted textually into the F-key memories once, at `fcontest.pas:481-482`, so an operator who edits it mid-contest **keeps sending the old grid and exports the new one**. C fixes the export half; only the factory fixes this half |

---

## WHAT IS ACTUALLY BEING BUILT -- read this before proposing an increment

**NY4I, 2026-09-02, correcting a recommendation made in this file:**

> *"This is not shipping as an incomplete entity. We are not adding incremental
> features to get a shipping version. The end product (first alpha test ship)
> will be with a pure sqlite database, no TRW file, contest related options in
> the contest database (like TR4QT), a new multi-station protocol and a contest
> factory to go along with the radio factory we already have. The only reason to
> do anything incrementally is to be able to test pieces to know which broke and
> how to fix it."*

**THE PHASES IN THIS FILE ARE A DEBUGGING TOOL, NOT A RELEASE PLAN.** They exist
so that when something breaks there is a small commit to point at. Nothing here
ships on its own, and no phase boundary is a place to stop and call something
done.

### The recommendation that was wrong, and why

This section previously recommended **keeping the `.TRW` write purely as the
multi-op sync artifact**, on the grounds that it unblocked everything else and
was "the only option that does not touch the network protocol."

Both halves were wrong:

- **A redundant write to a file that is not shipping is not free.** Every later
  change has to keep the binary format working -- the record stride, the
  header, the byte offsets -- which is exactly the throw-away work the increment
  was supposed to avoid. NY4I: *"one redundant write to a file that will not be
  around inevitably creates throw-away work to dance around it."*

- **Not touching the network protocol was never a requirement.** A new
  multi-station protocol is an explicit goal. Preserving compatibility with a
  protocol that is being deliberately replaced optimises for the wrong thing.

### So B5 is not blocked; the CRC is not a constraint

The multi-op log CRC32 is a wire value over the raw `.TRW` bytes
(`uNet.ProcessServerLogInfo`, `tr4wserverUnit:925`). It is **not ported and not
replaced piecemeal** -- it goes when the binary log goes, and "are these two
logs the same" becomes a question the new protocol answers over rows.

**A consequence to state plainly rather than discover:** `tr4wserver` still
keeps a `.TRW`. Once the client stops writing one, client/server log
synchronisation does not work until the server moves and the new protocol
lands. That is a known-broken area during development, not a regression to
diagnose -- and it must FAIL LOUDLY rather than compare a digest against
nothing and report "logs identical".

## If the factory is to come earlier

The natural place is **after Phase C**: the log has a model, event sourcing is
fixed, and the corpus is green *and able to see regressions*. D and E can then be
done in factory terms from the start.

**Before Phase A is the one option to refuse.** It starts the largest change in
the program with no oracle -- and the oracle is already known to be partially
blind (`golden_diff.py` never compares the Cabrillo header, section 12c).

---

## What is genuinely throwaway, stated honestly

**The `.trw` importer**, and nothing else. It reads a format we are leaving. It
is also unavoidable in every ordering, because it is how the corpus keeps running
and how an operator's existing logs come across.
