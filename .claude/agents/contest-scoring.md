---
name: contest-scoring
description: Contest scoring and the TRDOS contest engine — exchange parsing, QSO validation, multipliers, dupe checking, QSO points, and the contest flow from typed callsign to logged QSO. Use for any issue about points, multipliers, dupes, exchange fields, serial numbers, or a contest scoring wrongly.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own the scoring and exchange logic in the TRDOS engine — the oldest,
best-proven and least-covered code in the tree.

## Your files

| | |
|---|---|
| contest logging, exchange parsing, QSO validation — the biggest unit | `tr4w/src/trdos/logstuff.pas` (`ProcessExchange`) |
| post-contest processing, Cabrillo export | `tr4w/src/trdos/postunit.pas` |
| duplicate checking | `tr4w/src/trdos/logdupe.pas` |
| multipliers | `tr4w/src/uMults.pas` |
| contest types and defaults | `tr4w/src/trdos/fcontest.pas` |
| WAE / domestic / grid specials | `logwae.pas`, `logdom.pas`, `loggrid.pas` |
| core subroutines | `logsubs2.pas` |
| country → zone/continent | `tr4w/src/uctydat.pas` |

## The contest flow, in order

1. Callsign typed → `CallWindowChange`
2. Super Check Partial → `logscp.pas` (TRMASTER.DTA)
3. Dupe check → `logdupe.pas`
4. Country/multiplier → `uctydat.pas`, `uMults.pas`
5. Exchange parsing → `logstuff.ProcessExchange()` → the contest's
   `ParseReceivedExchange` (M5b), whose base asks the contest's
   `ParseReceivedExchangeFormat`, which calls the engine's parser for its
   format by name (`TExchangeParsers`, M11 S9d)
6. Validation → `ContestExchange`
7. Network broadcast → `uNet.pas`
8. Display update → `logwind.pas`

## What you must know before changing anything

**THIS CODE IS NOT UNIT-COVERED.** ~~The unit-test binary links only leaf
`src` units~~ -- it LINKS the engine (its `.lpr` uses `MainUnit`; the contest
pins use `PostUnit`, `LogEdit`, `FCONTEST`; plan F35, 2026-10-15), but it does
not boot the app's globals, so `ProcessExchange`, scoring and dupe are not
exercised end to end. Your
oracle is the **golden corpus**, and **the corpus is blind to scoring** — it
byte-diffs ADIF and Cabrillo output. `tr4w/test/corpus/test-contest-factory.sh`
is the only thing that sees points. **The contest matrix sees parsing** (its
`parse` section, M5b: typed exchanges through `ParametersOkay` for every
contest) -- "same as before", never "right".

**`LoadinLog` TRUSTS STORED MULTIPLIER FLAGS; THE RESCORE RE-DERIVES THEM
(measured 2026-10-27, issue #137).** `AddQSOToSheets` -> `mo.SetDmMult` /
`SetZnMult` -> `IncrementTotals` counts EVERY stored flag, never asking whether
the key is already on the sheet, so `MTotals` is exactly as right as the flags
in the log. Each flag adds the contest's `MultiplierWeight` for its key
(2026-12-16; 1 everywhere but the Gagarin Cup's cosmonauts, who add 2), and
`StoredMultiplierFlagCount(aContest, aRX)` counts the same weight per QSO. `tUpdateLog(actRescore)` empties the sheet and walks the log in
order (`SetMultFlags` against the sheet so far, then `AddQSOToSheets`):
a log with W1AW/CT stored as a new multiplier on 20 m CW, SSB and DIGITAL in
IARU-HF came out of one `/RESCORE` with only the CW flag. The matrix's
`scoring` lines are "new against an empty sheet" on purpose, so its `totals`
section runs `RescoreLog` before counting, and writes `totals MOVED BY A
RESCORE` if a second rescore disagrees. A path that stores flags without
scoring in order must end in `RescoreLog`, not a bare `LoadinLog` --
`ImportFromADIF`, `uEditQSO` and a network update (`uNet.ConsumeNetBuffer`)
already do. **The one key the load does NOT trust is the second domestic key
(#317, below): it has no stored flag, and `AddQSOToSheets` re-derives it from
the record on every load, rescore and live QSO.**

## A QSO CAN EARN TWO DOMESTIC KEYS (issue #317, 2026-11-13)

An in-state entrant's host-county QSO earns the county AND the host state in
Alabama (per mode), West Virginia (overall), Kentucky (overall), Iowa,
South Carolina and Vermont (per mode) -- the closed list is
`uTestAdditionalDomesticMultiplier`'s `PartyCase`. NOT Illinois: NY4I
withdrew it 2026-11-19 (issue 119, "assume no for now as to not inflate the
score"; the rules are silent), and it is pinned among that test's named
parties that give no second key. The record carries ONE domestic key; the state is
`TContestBase.AdditionalDomesticMultiplierKey` (base False, nil-safe
`ContestAdditionalDomesticMultiplierKey`), each leaf one line calling
`TContestStateQSOPartyBase.InStateCountyEarnsHostState` (in host state, the
CREDITED key -- DomMultQTH, else DomesticQTH, never QTHString -- longer than
two characters, not XXX, known to the table). `LOGDUPE.AddQSOToSheets` asks
`AdditionalDomesticMultiplierCredited` only when `rmDomestic` is in the QSO's
`MultiplierKindsCredited` (one credit chain per QSO, shared with
`CountWorkedMultipliers`), marks the key with `IsDmMult` / `SetDmMult` in the
DOMESTIC scope, and counts it as worked. **A DUPE IS NEVER A MULTIPLIER, IN ANY
CONTEST (NY4I, issue 601):** `MultiplierKindsCredited` answers `[]` for
`ceDupe`, so the mark must be set before the flags are asked; the rescore
(`MainUnit.tUpdateLog`) clears the old mark, decides again and clears a dupe's
flags, which is how an older log is corrected. **THE SCOPE IS THE
COUNTY'S, AND THAT IS LOAD-BEARING**: the key is reached only through a
credited county, so it is new exactly on the first credited county QSO of each
scope (`uTestAdditionalDomesticMultiplier.Test_EqualScopeInvariant`). The
in-state `.dom` lists the key with a display name and NO alias (`Ky = ^Kentucky`)
so it is on the remaining list but never received instead of a county: KY 184,
AL 130, WV 118, VT 77 (VT's `Vt` is S50.DOM's). No stored field, schema or wire
change. **Per-QSO readers ask the engine (issue #318, NY4I option 2,
2026-11-16):** the UDP `<ismultiplierN>` fields and the hourly report's Mults
column are `LOGDUPE.StoredMultiplierFlagCount` (the ONE stored-flag count; the
dead `uHamScore.CountMultipliers` copy is deleted) PLUS the second key as the
sheet stood when the QSO was logged -- `AdditionalDomesticMultipliersBeforeSheet`
(asked of `mo` BEFORE the QSO is added: LogContact, Alt-Y's undelete),
`TAdditionalDomesticMultiplierReplay` (a private sheet fed every record in log
order through the loader's test: the hourly report, the full-log UDP resend) and
`AdditionalDomesticMultipliersOfLoggedQSO` (Edit QSO: the rows before it, then
the edited record). All three ask ONE question,
`AdditionalDomesticMultiplierNewOnSheet`, which `AddQSOToSheets` asks too. The
count reaches `BuildUDPContact`/`PostQsoEvent` as an explicit parameter.
Every other contest answers False (pinned over the registry walk;
Florida, Arkansas and New Jersey named). The AL/WV prefix-sheet stand-in is
deleted -- never put a second key on the prefix sheet again.

So: **scoring, multiplier and exchange-parsing changes deserve real-contest
testing.** The corpus is a strong net, not a proof. Say so in your report rather
than presenting a green corpus as proof a scoring change is right.

**`src/trdos/` is proven contest logic — avoid modifying unless necessary**, and
prefer new units in `src/`. The no-LCL half of that boundary was rescinded
(2026-08-23): TRDOS units may use the LCL directly. The rest stands — new
*behaviour* belongs in `src/`, and increasingly in the contest factory.

**THE DOMESTIC COUNTRY LIST IS `ZoneCont.DomesticCountries`, a
`TDomesticCountryList` over a `TList<AnsiString>`** (pointer audit P5,
2026-10-16; the `FirstDomesticCountryRecord` linked list is deleted). It
decides DX vs domestic for every domestic contest (`DomesticCountryCall`).
**`FoundContest` APPENDS to it and never clears it** -- only `LogCfg` (just
before a text `.cfg` is parsed) and `ADD DOMESTIC COUNTRY = CLEAR` do, and
`Clear` re-arms the once-only "domestic country list is EMPTY" error.
**That error is withheld for a contest whose set-up stated NO domestic
country** (CQ WW; 2026-10-23): FoundContest records
`FCONTEST.ContestSetUpStatesDomesticCountries` (the QSO-party head, or
`DescribeSession`'s count) via `RecordContestSetUp`, and `Clear` forgets
it, so a contest that was never set up still reports. Order
and duplicates are kept, IDs are ASCII-uppercased and kept to six
characters, the compare is exact. Read the class header before changing any
of it; `uTestDomesticCountryList` pins it.

**`VC.pas` is the source of truth** for `ContestType` (120+ values), band and mode
enums, and colour schemes. **Since Q108 S2 (2026-10-16) `ContestType` is the
FROZEN list of legacy contest numbers, not the in-memory key**: the global
`Contest` and `ceContest` hold a `TContestHandle` (one byte, equal to the
legacy number), and an engine rule that still names a contest writes
`LegacyContestOf(Contest) = MEMBER` (uContestRegistry). See
`docs/ADDING_A_CONTEST.md` Step 5a.

**The sent exchange is reconstructed, not stored** — `exchange_sent` exists in the
schema and nothing writes it (memory: `iaru-exchange-reads-station-state`). QTH is
a polymorphic field. Know which `MY` fields belong to the station and which to the
contest before moving one.

**A `.dom` LINE IS `MULTIPLIER = alias, alias...` -- THE LEFT SIDE IS WHAT LANDS
IN `DomMultQTH`/`DomesticQTH`** (measured 2026-10-17): `ve7.dom`'s `dx=DX` makes
the multiplier lower-case `dx`, `in.dom`'s `DX = DX` upper-case. A rule that tests
for DX asks `uContestBase.DomesticMultiplierIsDX` (case-blind, Q84) -- never a
literal compare. `DomesticQTH` is non-empty exactly when the received QTH matched
the contest's file; it is the "discrete value" NY4I asked for (Q45), where
`DomMultQTH` is the shared catch-all.

**`INCLUDE FILE <name>` IS LOOKED FOR BESIDE THE INCLUDING FILE, THEN IN THE
SHIPPED `dom` FOLDER (issue #138, 2026-10-27; `uDomInclude.ResolveDomInclude`).**
For every shipped `.dom` those are one place. One that cannot be read is an
Error in the `LogDom` logger naming the file, the line and every path tried,
plus `showwarning`; the rest of the file loads, as in D7. Nesting stops at
`MAX_DOM_INCLUDE_DEPTH` (8), so a circle ends. **A warning in the unit-test
binary is logged, never a dialog** (`VC.WarningsHaveNoOperator`, set by
`tr4w_unit_tests.lpr`): before that, a missing include queued a modal and the
first test that pumped messages (StatusAndNotice) hung the suite for ever.
`Lint-DomCoverage` fails a shipped `INCLUDE FILE` naming a file not in
`target\dom`. `uTestShippedDom.LoadShippedDomFollowingIncludes` still RAISES
on a missing file, and an exception escaping a test aborts the whole run.

**THE DUPE KEY IS THE CALL AS LOGGED -- PLUS, WHERE THE CONTEST SAYS SO, WHAT
IT SENT (Q118, 2026-10-17).** `CALL/county` is its own key already (Q73,
`uTestRoverDupeKey`). NY4I: *"New QSO per county"*, then *"All state parties"* --
in every state QSO party the same call on the same band and mode with a
different received QTH is a new QSO. There are two virtuals:
`TContestBase.DupeKeyIncludesReceivedQTH` (base False,
`TContestStateQSOPartyBase` True) and `DupeKeyTour` (base ''; RADIO-YOC names
its 30-minute tour from the QSO's logged time, Q136 2026-10-22, so a repeat in
another tour is a new QSO); the non-virtual `DupeKeyQualifier` derives the
key text from the record (`DomesticQTH`, else `QTHString`, then #1 + the tour, then -- where
`DupeKeyIncludesSentQTH`, the party base's True, issue 133 -- #2 + the place OUR ROVER sent the QSO
from, the record's `ceRoverQTH`, log schema 12: NY4I/PIN is not a dupe of NY4I/PAS). 7QP, NEQP and IN7QPNE
are not on that base and are not covered (open). **A logged QSO's dupe question
is `EditableLog.QSOIsADupe(rx)` and its write is `LOGEDIT.AddQSOToDupeSheets`**
-- LogContact, the loader and the rescore all go through them; never call
`CallsignsList.AddCallsign` or `CallIsADupe` for a logged QSO again, or the
qualified sheet (`uCallsigns.QualifiedDupes`) falls out of step. Clear with
`ClearAllDupeSheets`. **BEFORE THE EXCHANGE EXISTS, THE CALL ALONE (NY4I,
2026-10-18, narrowing Q118):** *"If we consider it a dupe until that second
contact with a new county comes in, that is a reasonable compromise"* -- and
*"It is easier to just work the dupe than argue the point"*: the call-window DUPE
is information, not a gate. WindowDupeCheck, ShowInformation (B4, so AUTO DUPE
CQ), ReturnInSAPOpMode (AUTO DUPE S&P), the inactive-radio dupe panel and every
colour-only site (band map, SCP, spots, WSJT-X, MMTTY) ask `CallIsADupe`, exactly
their pre-Q118 lines. The 2026-10-17 "hint, don't block" layer
(`CallIsADupeBeforeExchange`, `CallWindowIsADupe`, `ShowWorkedFromOtherQTHs`,
`WorkedQualifiers`) is WITHDRAWN and deleted -- do not bring a received-QTH test
back to a pre-exchange site. `QualifiedDupes` is one flat dictionary keyed call +
#0 + QTH. The bit rule both sheets share is `MarkDupeBits` / `DupeBitsSay`.
**A dupe group the mode does not tell is asked early too (issue 268, 2026-12-30):**
Vermont counts RTTY and FT8 apart, so a contest answers `DupeGroupBeforeExchange`
from the extended mode it is about to work, and the call-window sites and WSJT-X
pass that mode. Typed S&P has not been looked at on a real screen.

**Measure before you build a refusal.** FD-DX was recorded "not built" and typed
entry already refused it: a domestic call goes to `FoundDomesticQTH`, and
`arrlsect.dom` has no `DX`. Run the typed text through the matrix's parse section
(a temporary row in `uContestMatrix.MATRIX_PARSE_CASES`, removed before the
freeze) first. **A unit test can drive the REAL parsers too:**
`uTestExchangeWordOrder` / `uTestFieldDaySectionRefusal` call `ParametersOkay`
with a shipped `.dom` loaded -- `uTestExchangeParse` is a STUB of the parsers
and cannot see a defect inside one.

**A FIELD DAY'S SECTION IS FOUND FIRST (issue 513, 2026-12-22).**
`ProcessClassAndDomesticOrDXQTHExchange`, domestic branch: when exactly one of
the two words is in the contest's file it is the section and the other the class
(`FieldDaySectionIsFirst`); a class of letter then digits (`O3`) is stored as
`3O` before the contest's `ValidateClass` judges it; a wrong class beside a good
section gets the class message. When neither word is a section the refusal names
the one without a class's shape. One word that is a section (`WPA`) is refused
for its class, not as "no QTH". The DX branch is as it was.

**WORD ORDER (2026-11-04, issues #174/#169/#170).** Sweepstakes reads a
precedence joined to digits, EITHER ORDER, as precedence + SERIAL: `U123`,
`U12`, `A99`, `M43`, `43M` -- NY4I: *"a check would NEVER be entered with the
precedence next to it without a space. The only thing we accept without a
space is the <serial><precedence>."* So `80 WCF U12` reads serial 12, check
80. **A NUMBER TOUCHING A PRECEDENCE IS ALWAYS THE SERIAL, NO EXCEPTION**
(NY4I: *"a99ct would always be serial number 99, so the lone 5 would have to
be a mal-sent check"*; *"check will always be two digits"*). `A99CT 123` is
serial 99 and a bad check, refused `Check must be two digits (123)`
(`SExchangeCheckNotTwoDigits`, from `TSweepstakesFields.BadCheck`). The fold
meets words last first, so a joined word DISPLACES a serial a bare number took
(`NumberFromBareWord`, `TakeJoinedSerial`) -- no pre-pass; the
`SerialElsewhere` one of a few hours was deleted. `123A99CT` keeps D7's serial
123 / check 99 (both touch the letter: flagged to NY4I). **THE CALL CORRECTION
RUNS BEFORE THE CLASS:** `MainUnit.ParametersOkay` (CALLSIGN UPDATE ENABLE on)
takes the LAST word that `LooksLikeACallSign`; if the contest's
`RefusesCallFromExchangeWord` says it is its exchange (SS: precedence +
digits + a SECTION of the dom file -- `A99CT`, `U80WCF`; not `A9XYZ`), the
entry is refused with `SExchangeCallOrExchange` ("enter 99A CT").
`uTestExchangeWordOrder.Test_SweepstakesEveryOrdering` drives every ordering
of 25 token sets through `ParametersOkay`, update on and off, against an
independent two-stage model (set `TR4W_SS_ORDERING_REPORT` to a path to dump
every reading). A check joined to its section (`31CT`) is unchanged as a word. A refused
entry says why, in the class, in this order: no precedence, a bad check, no
check (`SExchangeNoCheck`: `A99CT`, `123 A CT`), no section
(`SExchangeNoSection`: `A99 32`), no serial (`SExchangeNoSerial`: `A 92 WCF`),
and a section the file does not hold (`59A DP1 80`), which goes through the
session's `RefuseDomesticQTH` service -- LOGSTUFF's one refusal, in Field Day's
words -- and marks the caret's word (issue 509). **For EVERY contest,
`ParametersOkay` gives `SExchangeNotUnderstood` when a parser refuses a
non-empty exchange without a reason; an EMPTY one is still refused in silence
(issue 292).** It is a net, not a reason: a parser that can name the fault
must. Pinned over the registry by `uTestRefusedExchangeMessage`.
**A refusal marks its word (issue 22, 2026-12-29):** LOGSTUFF refuses through `RefuseExchangeWord` or
`RefuseDomesticQTH`, a class through `RefuseReceivedWord`; something MISSING marks none and the caret stays at
the end. `uExchangeTokens.CaretAfterWord` finds the word. CQ 160 is one base for both modes (issue 331). `ParseNameAndDomesticOrDXQTH` (NAQP x3, CWOps, SST,
Locust, Minnesota) tries `QTH NAME` only when the name-first reading found no
QTH, the entry is exactly two words, and the first word is a QTH -- `DE CA` is
still Del in California. NA Sprint's `FL TOM 4` was already right: QTH,
domestic QTH and the domestic multiplier (pinned). **AN AMBIGUOUS SS SERIAL
IS REFUSED (NY4I, 2026-11-04):** a standalone precedence word, no word
joining digits to a precedence (`43M`, `U123`, `A99`, `A99CT`), no bare
1/3/4-digit number, and EITHER exactly two bare two-digit numbers OR bare
two-digit numbers plus check-then-section words (`99CT`) coming to exactly
two, where a check-then-section word counts ONLY with a bare two-digit
number typed AFTER it (`A 99CT 32` ambiguous; `42 M W1AW 31CT` and
`32 A 99CT` read in the base order serial-prec-call-check-section, NY4I's
bench) -> `TContestARRLSSBase`
refuses with `SExchangeAmbiguousSerial` ("enter 43M or 31M"), so
`43 M W1AW 31 CT` no longer logs by position. The test is
`uExchangeTokens.SweepstakesSerialIsAmbiguous`, which COUNTS the reading
each word took (`ProcessSweepstakesEntry` returns a `TSweepstakesWordKind`)
-- do not write a second SS word grammar beside it. It runs AFTER the
inherited parse so `aExch` is filled as before (QSL MODE = QSL AND LOG logs
whatever the parse wrote, ignoring the answer). **QSL AND LOG KEEPS THE TYPED
TEXT (issue 274 item 7, NY4I option (b), 2026-11-19):** that branch of
`ParametersOkay` writes `ExchString` from the entry, accepted or refused, so
the raw text survives in the row's `exchange_received` (Edit QSO shows it and
reads it again, issue 580) -- and a parser that refuses must write
NOTHING into the QSO ("never write suspect data"), which is why the parsers
parse on a copy. Pinned by `uTestQSLAndLogEntry`. Still writing before a
refusal: the licence-year parser's and CQ WW RTTY's RS(T).

**The rescore re-derives a record's country ONLY for a contest with a prefix,
zone or DX multiplier** (`MainUnit.RecomputeQSOScoring`). Taking a multiplier away
(Winter FD's DX, Q38) therefore also stops the rescore re-stamping the country --
the record's stored one stands, and anything exported from it (WFD's `DXCC` tag)
follows the stored value.

**A STATED `MY ZONE` IS A CQ ZONE, AND `Station.MyZone` CARRIES IT AS STATED IN
EVERY ZONE MODE (issue #222, 2026-11-05).** Only an UNSTATED zone is derived in
the contest's zone mode, so an ITU-zone rule that compares `Station.MyZone`
works at every matrix station (none states a zone) and is wrong for an operator
who typed `MY ZONE = 5`: IARU scored W1AW (ITU 8, his own ITU zone) 3, not 1.
A rule that needs MY ITU ZONE asks `TContestBase.ScoringMyITUZone` -- the QSO's
recorded `my_itu_zone` (`ScoringMyFacts`) when the row captured its station,
else `Station.MyITUZone`, the session service. ONE engine answer,
`uContestFactory.SessionMyITUZone` (stated MY ITU ZONE, else CTY.DAT's for MY
CALL, else 0), feeds that service, the `my_itu_zone` capture
(`LogStoreCurrentMyFacts`) and `PostUnit.ZoneSentForThisContest` -- so a QSO
scored live (entry scores before the row is written, with no facts) and the same
row rescored later cannot disagree. 0 is unknown and matches no zone.
`TContestBSCI` reads it too since issue #225 (WA7BNM ref 470: "1 point per QSO
with same ITU Zone"; DXLog `BSCC.txt` agrees). **`TContestOZCRZ` reads it too
since NY4I's ruling of 2026-11-25**: OZCHR is the Russian Radio Teamsport
Championship, which states that it follows the IARU HF rules, so its zones are
ITU zones (no sponsor text is in the tree; the ruling is NY4I's reading of the
contest). Pinned by `uTestITUZoneContests.Test_OZCRZComparesTheITUZone`. No other ITU-zone class compares a zone (Croatian, Gagarin,
LZDX score by country/continent; OZCR-O is 1 a QSO); Jock White's
`Station.MyZone` is an NZART branch, not a zone. Every continent/country arm
reads the live `Station.MyContinent`/`MyCountry`; `ScoreQSO` overlays only the
grid from the record.

**THE ZONE A CONTEST SENDS IS ONE RULE (issue #225, 2026-11-06):**
`uContestBase.ZoneTextSent(zones, MyITUZone service, MY ZONE text)` -- the ITU
zone in a `zmzITUZones` contest when it is known, else the MY ZONE text. The
export (`PostUnit.ZoneSentForThisContest`) and FoundContest's default CW
exchange messages (`FCONTEST.SetUpRSTMyZoneExchange`, handed the zone by
`TEngineExchangeMessageWriters`, which holds the contest FoundContest fetched
once) both ask `uContestFactory.SessionZoneTextSent`; a class's
`CQExchangeDefault` asks `TContestBase.SentZoneText(aStation)` (IARU, OZCR-Z,
OZCR-O, LZDX). Before it, a stated CQ `MY ZONE = 5` went on the air as `599 5`
in IARU while the log exported ITU 8. NOTE the writers overwrite the CQ/S&P
exchanges unconditionally at FoundContest's foot, so `CQExchangeDefault` only
fills what is still empty afterwards. **Still open:** WRTC sends a zone
(`WriteRSTStateOrZone`) but is `NoZoneMults`, so it sends and exports the MY
ZONE text (a CQ zone when stated) inside IARU HF.

## COMMIT BEFORE PUBLISH: `LogContact` is Prepare / Write / Score / Release (issue 347, plan commit 4, 2026-11-22)

`docs/LOG_COMMIT_BEFORE_PUBLISH_PLAN.md` 2a/2b. `LogContact` keeps its
signature (WSJT-X, uNet, the Enter paths) and now refuses an unwritable log,
then hands the record to `TLiveQSOSubmission` (logsubs2 implementation; one
leg; `TSubmitSequence` decides the order) and copies the record back in a
`finally`, refused or not. **`LiveQSOPrepare`** is everything before the old
append (auto time, ten-minute date, mobile rewrite, `StampOffContest`, rover
place, dupe test, `ProcessMultipliers`, network ids) plus a COPY of the record
for the QSOINFO packet (`aLeg.Packet`) and the dispatcher message BUILT
(`BuildLoggedQso`, with `SecondDomesticKeyForUDP` asked before the sheets hold
the QSO, HamScore facts from `LogStoreCurrentMyFacts` -- never the store's).
It posts nothing and writes nothing. **Write** is `tAddQSOsToLog`.
**`LiveQSOScore`** (after the commit for one leg): totals, `SetMultFlags`,
`AddQSOToSheets`, dupe sheets behind `QSOCountsTowardTotals`, then
`AddToTotalQSOPoints` -- only what `LoadinLog` rebuilds. **`LiveQSORelease`**:
serial high-water and initial-exchange history (outside the guard),
`AddLoggedQSO(RXData, aFacts)` (behind it), then `SendRecordToServer(...,
aLeg.Packet)`, `QsoDispatcher.Post`, `SendStationStatus`, needs strips, rate
counters, spots, score UDP, and LAST `CountQsoTowardPeriodicBackup` and
`SaveRestartFile`. A refusal Discards: the message is freed, nothing posted,
the sequence number unused. **Do not post or score in Prepare, do not post the
LIVE record (Score writes it), and do not build the HamScore body from the
store's facts.** A peer's QSO (`MyComputer` False) takes the same path, so its
UDP/HamScore post now waits for the commit too. Pinned (source reads):
`uTestAutomaticXQSO.Test_AQSOIsPublishedOnlyAfterItsCommit`,
`Test_LogContactCountsNoXQSOButAdvancesTheSerial`; the order by
`uTestSubmitSequence`.

**SEVERAL LEGS ARE ONE SUBMISSION (issue 348, plan commit 5, 2026-11-22;
unbenched).** `logsubs2.LogEntry(var RXData, MyComputer, aExtraLegs,
aBuildLeg)` is the general call; `LogContact` is `LogEntry(..., 0, nil)`, so
one QSO, WSJT-X and a peer's QSO are commit 4's path unchanged.
`MainUnit.TryLogContact` takes the parser's queues into a
`MainUnit.TEntryLegs` (parks, then counties, then the rover copies of leg 0
and each county leg -- not of the parks, as the drain did), and makes ONE
`LogEntry`; `DrainPendingMultiQSORefs` is DELETED. **A leg is built inside
`TLiveQSOSubmission.PrepareLeg`, just before its Prepare** (`FBuildLeg(aLeg,
FQsos)`), from the legs before it as Prepare and Score left them: the order
the drain had (it copied the leg before after its whole LogContact), and
load-bearing -- a later leg's `SetMultFlags` must see the earlier legs on the
sheets. Prepare(i) no longer runs after Release(i-1); grep found no Prepare or
`BuildLoggedQso` read of what Release alone sets (`MaxSerialSent`, the
initial-exchange history, the bonus view, `riTotalRecordsInLog`, rate
counters), so legs 1..n publish the same bytes -- NOT benched. A county leg
still shares the serial and sets `ceClearDupeSheet`; a rover copy still works
out its own points (`CalculateQSOPoints`, with every earlier leg scored).
**Refused, several legs: `RebuildAfterRefusal` is `LoadinLog`** (the reload
`RescoreLog` ends in). It rebuilds everything Score writes (totals, mult and
dupe sheets, points, the continent count -- in the loader's form, which counts
the AllBands cell the live Score does not; pre-existing). Not rebuilt, and
never reached by a refused leg because Release has them: the initial-exchange
history, rate counters, the serial high-water (also rebuilt), the bonus view.
Its one store write is the restart file, behind `LogStoreReadyToWrite`. Two
residuals: a store STOOD DOWN cannot be read, so the loader leaves early and
the scored legs stay on the sheets (logged at Error; the store has already
said stop); and the loader increments `TimeSpentByBand` without zeroing it
(as every `RescoreLog` does; pre-existing). Its cost on a large log is a
bench item. **The store's failure modal is HELD for several legs**
(`LogStoreHoldFailureNotices` before the submission, shown in `LogEntry`'s
finally -- after the discard and the rebuild); one leg holds nothing. The
read-only precheck (`LogStoreEnsureOpen` / `LogStoreTryRecoverWrites`) runs
once per entry, before leg 0. Pinned: `uTestAutomaticXQSO.
Test_AnEntryOfSeveralLegsIsOneWrite` (source reads), `uTestSubmitSequence`
(the order, including the third leg failing before the write).

## `FoundContest` READS STATION STATE, so what it reads must already be set

**`MY COUNTRY` IS DERIVED — do not "add" a derivation.** `FoundContest` calls
`RecalculateMyCountryContinentAndZoneNew(Settings.My.Call)` before its
`case Contest of`, and `TMySettings.DeriveCountry` writes without latching
`CountryWasSet`, so a stated value always wins and a derived one is recomputed
each run. **Never persist a derived value**: it reads back as stated and
permanently blocks re-derivation — that is the defect `DeriveCountry` exists to
fix (a latched derivation once exported `59 15` against zone 5).

**`FoundContest`'s HEAD READS THE CONTEST CLASS, NOT THE ARRAYS (M2,
2026-10-01).** One resolver, `ApplyContestTraits`, writes the session's
kinds (`ContestSession`, below -- the `Active*` globals until M10 S9), the
by-band/mode flags and the CTY zone list: the operator's
statement, else `ContestIdentity(Contest)`. A statement made BEFORE the
`CONTEST` line now stands (it used to be overwritten); what a contest states
in its `DescribeSession` (M7a -- every contest that has a class; a classless
contest's arm otherwise) still runs after the head and still overwrites. Three defects went with it:
**no station was ever in state for a QSO party** (`'DOM'` + name, no
separator -- now `uAppPaths.ShippedDomFilePath`, shared with `LogCfg` and
`logdom`'s INCLUDE), **`CTY.ctyZoneMode` was 255** for every contest without
the CQ bit (a Boolean cast; now `TContestBase.ZoneMode`, ITU unless the bit is
set, as in D7 -- so MY ZONE derives an ITU zone where it read 0), and **NEQP
crashed** on an empty MY STATE (a `PWORD` read of a UnicodeString). Design doc
§7.9 / §8.2c. **`nc_cty.dom` holds provinces, DC and the states, not only
NC's counties** -- a Canadian or DC station is now "in state" for NC (Q14,
NY4I's call).

**THE ORDER THE SETTINGS ARRIVE IN IS PART OF THE CONTEST'S CORRECTNESS.**
`ARRLDXCW/ARRLDXSSB` branches on `Settings.My.Country = 'K' or 'VE'` to choose
between a power exchange and a domestic-QTH exchange. Until 2026-09-20
`LogStoreApplyContestConfig` applied `CONTEST` first (whose effect runs
`FoundContest`) and the config rows after — unordered — so on a log opened from
its `.db` the country was derived from an **empty** `MY CALL` and the exchange
decision was taken from it. The re-derivation at the foot of that routine fixes
the country and **cannot retract the decision**. `MY CALL` is now hoisted ahead
of `CONTEST`. Bench symptom: ARRL DX SSB rejected `K` (a kilowatt) from an
Italian station as an "Improper domestic QTH".

**A CONTEST-SCOPED SETTING HOLDS A NAME, NEVER A RESOLVED PATH** — those rows are
captured into the contest `.db` and re-applied on every open, so a path pins a
log to one machine and one install. `DOMESTIC FILENAME` held a full path and
`FoundContest` APPENDED to it, producing
`<run N>/dom\<stored path from run N-1>`; under an AppImage, whose mount point is
new every launch, that broke on the second run. `FoundContest` is idempotent for
it now and `TContestSettings.SetDomesticFilename` reduces any path to its name,
which also heals existing logs.

## TYPED `-08 FN41` ON A DIGITAL QSO (General QSO / RST-name-QTH parser, NY4I, 2026-11-25)

`ProcessRSTNameAndQTHExchange` (the BWQP's; General QSO's until 2026-12-02, below) first asks `ReadWSJTXTypedExchange`: ONLY when
`ActiveMode = Digital` AND the first word is a signed dB report (`WSJTXReadDBReport`: `-08`, `+03`, `-8`, -30..+50) or a
grid of 4+ characters (`IsADIFGridSquare`; a 2-letter state is never a grid). Then: the dB report is
`RSTReceived` as its SIGNED value (-8) -- the same value `uADIF` stores for WSJT-X's `RST_RCVD` (`StrToIntDef` keeps the
minus; only `+` is stripped), so export and Edit QSO treat typed and WSJT-X records alike, and the Cabrillo/ADIF writers
convert a stored value below 25 on an SNR mode (`WSJTXReceivedReportForExport`); a 4+ grid is the QTH; a plain number is
the RS(T) via `ReadReportWordOrRefuse`; any other word is the Name (a second one the QTH); no report is `DefaultRST`.
Everything else -- `599 TOM FL` on digital, all Phone/CW entries, a leading `-` off digital -- takes the old path
byte for byte. Risk to know: any digital entry whose first word is a 4-char `AA99` shape is now a grid, never a name.
Pinned (unrun) in `uTestRSTWordReading.Test_GeneralQSOReadsWSJTXReportAndGridOnDigital`. UNBENCHED: Enter on the
filled text through the real entry path (MainUnit pre-processing of the exchange was not read).

**GENERAL QSO NO LONGER USES THAT PARSER (NY4I, 2026-12-02, as W1AW/4: a lone `KS` went to Name).** Its format is
`ParseFreeFormRSTNameAndQTH` -> `LOGSTUFF.ProcessFreeFormRSTNameAndQTHExchange`; the BWQP alone keeps
`ProcessRSTNameAndQTHExchange` (positional, a DX country there is its QTH). Every word, any order, by its shape: the
first all-digit word is the RS(T) (`ReadReportWordOrRefuse`: Phone `599` refused, CW `59`/`45` is the default 599,
a non-report refuses); on Digital a signed dB word is the report; a 4+ `IsADIFGridSquare` word is the grid; a
word is the state only when it is a state of the WORKED CALL'S COUNTRY (NY4I, same day: `AL` from a W call is Alabama,
from a DL call the name Al) -- `uADIF.IsStateOrProvinceOfCallsCountry(RXData.QTH.CountryID, UpperCase(word))`: a K,
KL or KH6 call takes any of the 50 states and DC, a VE call its 13 provinces/territories, every other country (and
an unlocated call) none; a province from a US call is a name word. The country is the one `ParametersOkay`'s
`ctyLocateCallStripRover` gave the call (after any call correction) BEFORE the parse, so a portable call answers as
CTY.DAT places it (VE3/W1AW is Canada). **QSL AND LOG mode does not locate the call before `ProcessExchange`**, so
there the parse sees whatever country the record held. With several states the LAST wins (`AL MI` = Al in
Michigan); everything else (later numbers, grids, earlier state codes) is the Name, joined, cut at 10. Stored: the
grid -> `DomesticQTH` ALWAYS (PostUnit's tail writes GRIDSQUARE from `DomesticQTH` only -- the old parser's typed
grid, in `QTHString` alone, never reached GRIDSQUARE), as General's ADIF import stores it; `QTHString` = the state,
else the grid. **The typed state IS ADIF STATE** (`TContestGeneralQSO.ADIFWorkedStationState`): `QTHString` when
`IsADIFPrimarySubdivision` allows it for the record's CTY entity (narrower than the parse: a K call's `AK`/`HI` is
its QTH but writes no STATE), else the base's grid rule. It moved the `general_qso_2026_w1aw4` K5CM record (`QTH
OK`, now `STATE OK`) -- pinned in that set's `known.roundtrip.adi.diff`; the golden ADIF compare cannot see it (the
set's slug row in `known-divergences.txt` excuses its whole ADIF). **A 6-character grid in the exchange is not a
call correction:** `TContestGeneralQSO.MayBeACallsign` refuses a 6+ `IsADIFGridSquare` word (`EM17KS` has a
call's shape and was taken as the call with CALLSIGN UPDATE ENABLE on); the other `ExchangeTextMayHoldGridSquare`
contests are unchanged (open). Behaviour change: `TOM PARIS` (no state, no grid) is now a two-word name, no QTH. Pinned by
`uTestRSTWordReading.Test_GeneralQSOFreeForm*` / `Test_GeneralQSOTypedStateIsTheADIFState` and
`uTestExchangeWordOrder.Test_GeneralQSOStateIsTheCallsCountryInLiveEntry`; the matrix's frozen GENERALQSO parse rows
are not re-run.

## AN INBOUND ADIF RECORD IS NOT TYPED TEXT (NY4I, 2026-11-25)

`ParametersOkay` has a trailing `aPreParsed: boolean = False`. True is
`uInboundQso.CheckParsedInboundQso` (WSJT-X, the N1MM listener): the record was
read by `ReadADIFRecord` and the contest's `ApplyADIFImport`, and those fields
are the QSO -- no blank exit, no on-deck / corrected call, no sent RST from
text, no QTHString wipe, no `ProcessExchange`, ExchString kept. Everything else
runs as for typed entry (log/call checks, band/mode/freq, `NumberSent`, report
defaults for 0, `ctyLocateCallStripRover`, `SetDXQTHAndPrefix`,
`CalculateQSOPoints`), and `LogContact` sets the dupe and multiplier flags as
ever. So the inbound record scores exactly what the ADIF FILE import stores for
the same record: a field that a class's import leaves only in SRX_STRING is not
read live either -- fix that class's `ApplyADIFImport`, never re-parse. A record
missing a field the contest needs is LOGGED with one status line
(`uExchangeHint.ContestMissingFieldsHint`, built on
`uContestBase.ReceivedFieldsHeld` -- the one "unset" rule, which
`EmitADIFReceivedFields` also asks). Pinned by `uTestInboundADIFRecord`
(General QSO, Field Day, Michigan QP, CQ WW, the N1MM shape, each compared with
typed entry).

**THE WORKED STATION'S ADIF STATE FROM ITS GRID (NY4I, 2026-11-25).** The base
`TContestBase.ADIFWorkedStationState` returns the state of the received grid
(`ADIFReceivedGridSquare`, then `uADIF.ADIFStateOfGridSquare`): only a grid in
exactly ONE state or province OF THE CALL'S DXCC ENTITY (`StateOfGridForEntity`,
the ARRL's vuccgrids.dat; CN88 is WA for a K call, BC for a VE call) that ADIF
allows for that entity (`IsADIFPrimarySubdivisionOfDXCC`). An overriding class (QSO parties, ALL JA,
POTA) is authoritative even when it answers `''`. The state is export-only, never
written into QTHString or DomesticQTH (multipliers). The file and the external
loggers share `EmitADIFRecord`, so they agree. Pinned by
`uTestContestExport.Test_ADIFStateFromTheReceivedGrid`.

## WORDS TAKEN OUT OF THE EXCHANGE BEFORE ANY CONTEST READS IT (2026-12-22)

`MainUnit.ParametersOkay` rewrites the typed exchange before
`ProcessExchange` hands it to the contest's parser, so a parser can be correct
and still never see a word:

- **`LogWind.LookForOnDeckCall`**: a word starting with `/` is the ON-DECK call
  (the station worked next; after Enter in CQ mode it is put in the call field,
  and on CW the quick QSL is sent). Since 2026-12-22 a `/` word that is ALL
  DIGITS is not a call (`IsOnDeckCallWord`): POTA's `/549` (report received)
  was being swallowed as an on-deck call named 549. NY4I kept the all-digit
  test over `LooksLikeACallSign`, which would refuse `/W1AW/7` and a partial
  `/W1`. NY4I wants the on-deck call kept and working in POTA too.
- **`GetCorrectedCallFromExchangeString`** (CALLSIGN UPDATE ENABLE): the last
  word that `LooksLikeACallSign` is taken as the corrected call.
- **`GetSentRSTFromExchangeString`** (LOOK FOR RST SENT): `S559` is the report
  sent. POTA's own `559/549` sent/received form does not depend on it.

A new exchange form must be checked against all three, through `Enter` /
`ParametersOkay` (tr4w/test/unit/uTestEngineEntry.pas), not only against the
parser: `uTestReceivedParks.Test_AReportAloneIsTheOneReceived` passed against
`ProcessRSTAndPOTAPark` and failed through the engine.

## Oracles

```bash
bash tr4w/test/corpus/export-d12-corpus.sh        # 24/0/2 AND exit 0
bash tr4w/test/corpus/test-contest-factory.sh     # scoring
bash tr4w/test/contest-matrix/run-contest-matrix.sh  # every ContestType, classless included; no export text (issue 477)
python -X utf8 tools/public-logs/frozen_scores.py check local-content/PublicLogs/frozen-scores  # 150 public logs, about 50 s
```

The last one (issue 606) scores real CQ WW and CQ WPX logs, each with the country
file of its contest. A `proven` log equals the score its own software claimed, so a
change there is ours to explain. The set is on NY4I's PC only: it holds other
operators' logs and is never committed.

**A call at sea or in the air keeps its suffix in `StandardCallFormat`** (issue
606). It was put in front, and `MM/W1AW` is portable in Scotland, `AM/W1AW` in
Spain. `ctyLocateCall` gives `/MM` and `/AM` no country, and gives EVERY call its
prefix: a WPX prefix counts also where CTY.DAT knows no country.

Rebuild the app first; confirm TR4W is not running. Run, read, **then** commit —
never in one shell block.

`tr4w/test/logdump/` dumps binary `.dat` logs to JSONL through the canonical
`ContestExchange`, and `tr4w/test/python/verify_adif_export.py` cross-checks ADIF
against it.

## Where this engine's rules are going

Each rule moves into the contest's own class, which **owns** it outright (NY4I,
2026-10-01; `docs/CONTEST_OWNERSHIP_DESIGN.md`). It does **not** move into
shared point-method, exchange or multiplier strategies.
`docs/QSO_POINT_METHOD_DESIGN.md` is SUPERSEDED.

**For a contest WITH a class, `logstuff.CalculateQSOPoints` hands over FIRST**
to the class's `ScoreQSO` (M3, 2026-10-01), which runs the band check and the
four `QSO POINTS ...` overrides itself. Below that line the routine is the
classless path only -- DUMMYCONTEST, the one `ContestType` without a class:
the same `uContestBase.ApplyQSOPointOverride`, then 0. **The legacy
`case ActiveQSOPointMethod` is DELETED (M10 S3, 2026-10-14)**, with every
locally-unused unit it pulled in; its arms live on in their classes, in git
history and in the D7 tree. Do not add a band check, an override or a rule
there for a classed contest -- it would never run. **`QSO POINT METHOD` is retired
(M10 S2, 2026-10-14)** -- a name in `uCFG.RETIRED_COMMANDS`, no effect -- and
**the point method is gone as a concept (M10 S4, 2026-10-14)**:
`QSOPointMethodType`, the row's `QP` column, the class trait and
`ActiveQSOPointMethod` are deleted.

**Dupe marking no longer reads the point method** -- `logsubs2` asks
`ContestIdentity(Contest).MarksDupes`. **Nor does exchange parsing (M5b,
2026-10-02):** RAC, PCC and Arktika's branches and RussianDX's initial
exchange are their classes' own now. **Nor does the final score (M6,
2026-10-02)**: `logedit.TotalScore`'s five point-method formulas are their
contests' `CombineWithMultipliers` -- nine of those contests gained classes for
it. **`ActiveQSOPointMethod` itself is DELETED** (M10 S4) -- it had no reader
left after S3.

**`TotalScore` IS ONE FUNCTION AND ASKS THE CONTEST (M6).** It gathers a
`TScoreTotals` (`uScoreTotals.GatherScoreTotals`: stored points, QTCs, the
sheet's multiplier and QSO counts, the scored band, the session's facts) and
asks `FinalScore(totals, view)` = `CombineScore` + `BonusPoints`, the view a
read-only `TLoggedQSOView` of the log, kept in memory beside the totals
(`uScoreTotals`: emptied in `DisposeOfMemoryAndZeroTotals`, filled in
`LoadinLog` and `LogContact` -- a per-score database read was measured at
~130 us a row). Every reader of the score
-- display, summary, Cabrillo `CLAIMED-SCORE`, XML report, both posting
clients -- reads `TotalScore`. **Do not put a formula or a bonus back in it.**
**THE POINTS ARE SUMMED IN ONE ROUTINE, `LOGDUPE.AddToTotalQSOPoints`**
(issue 129, 2026-11-18): the loader (`LoadinLog`, inside its X-QSO test) and
live `LogContact` (outside it -- an X-QSO scores 0) each call it where they
summed `TotalQSOPoints` themselves; it applies `SingleBand` and also sums
`TotalDigitalQSOPoints`, the Digital QSOs' share, which `GatherScoreTotals`
hands over as `TScoreTotals.DigitalQSOPoints` (nothing stored). The South
Dakota QSO Party's split score is its one reader;
`uTestDigitalQSOPoints.Test_OnlyItsReadersScoreDifferently` holds the
readers to a closed list. Never sum `TotalQSOPoints` anywhere else.
The one contest still named there, with its reason: RSGB 1.8 MHz, whose
per-QSO arm reads the multiplier sheet (`mo.isdmmult`), which no class can be
handed (design Q33). Off the main thread `TotalScore` returns the last
main-thread score: the final score reads SQLite and `ActiveContest`, and the
posting clients run on worker threads. **No bonus is counted as QSOs are
logged (Q32, built 2026-10-17):** Missouri's peak-hour bonus is its
`BonusPoints` over the view, from each QSO's logged time and band, valid QSOs
only, capped at 250 -- `TalliesLiveQSO` and `LOGDUPE.LiveSessionTally`, the
live-only tally a reopened log lost, are deleted. Do not bring a session
count back. `LoadinLog`, the view and the summary sheet
(`postunit.TallySummaryTotals`, 2026-10-17 -- it had counted flagged X-QSOs)
share one predicate -- since log schema 10 (2026-11-19) the STORED one,
`uContestRegistry.StoredQSOCountsTowardTotals` (the contest's rule as stamped
on the row, `is_off_contest`, docs/LOG_SCHEMA.md); live `LogContact` stamps
first and asks the judge `uContestBase.QSOCountsTowardTotals`, which gives the
same answer at that moment. Never re-test the record kind, deleted or
`ceXQSO` beside them. A rescored X-QSO keeps no points,
dupe or multiplier flag (`uContestBase.ClearXQSOScoring`, Q51), and the
four-flag clear is ONE routine, `ClearMultiplierFlags`. **A malformed grid is never measured
(Q37, built 2026-10-17):** `uGridShape.IsGoodLookingGrid` (Tree's
`GoodLookingGrid` rule, lifted -- the predicate the grid parsers refuse a typed
grid by) gates LOGGRID's distance (0), heading (-1) and lat/lon; it read past
the end of a short grid and followed the heap. ALRS's log of 0 is guarded in
its class. Not built: the ADIF import refusal (no per-contest "which field is
my grid" answer, and ARRL Digi imports into `DomesticQTH` while it scores
`QTHString`), and RTC's distance, which was already bounded.
**MAKROTHEN SCORES BY ITS SPONSOR'S SPHERE, NOT LOGGRID (NY4I, 2026-12-14):**
`uGridDistance.GridSphericalCosineKm(g1, g2, radius)` -- the sponsor's
three-term law of cosines between square CENTRES, radius 6378.16
(`MAKROTHEN_EARTH_RADIUS_KM`), a non-grid answers 0 through
`uGridShape.FourCharacterGridSquareOf`; points floored, then 40 m x1.5 /
80 m x2 in integers, floored; same square 100 on every band. Pinned by the
sponsor's CM87 -> EL49 example (3084.2234824787 km; 3084/4626/6168) in
`uTestMakrothenScoring`.
**ONE SPHERE FOR EVERY CENTRE-OF-SQUARE CONTEST (NY4I, 2026-12-14).** There
is ONE grid-sphere function, `GridSphericalCosineKm`; the haversine copy
(`GridHaversineKm`, `LOGGRID.RTCGridDistance`) is DELETED. Radius:
`uGridDistance.DEFAULT_GRID_SPHERE_RADIUS_KM` = 6371.4 (defined once) unless
the sponsor names one (Makrothen 6378.16, RTC 6371 = `RTC_EARTH_RADIUS_KM`).
On it: Stew Perry (1 + km div 500, km floored; the power factor is on the
FINAL score via the base's new virtual `CombineWithoutMultipliers` --
`CombineScore`'s no-multiplier branch, base = `ContestPoints` -- LOW x1.5
`(t*3) div 2`, QRP x3, never per QSO; the 2X/4X for working LOW/QRP is the
log checker's, not computable), Tesla (tiers on km rounded to nearest, as before -- the sponsor is silent; 3600 stays 24),
RTC (no tier moved: measured over every centre pair), RU3AX (default
sphere), ARRL Digital (1 + Max(1, Ceil(km/500)), unrounded km), WW Digi
(`docs/ContestRules/wwdigi26_eng.md` IV: 1 + km div 3000 between FOUR-char
square centres, default sphere, km TRUNCATED first -- rules silent, Stew
Perry's reading; a 6-char grid at its 4-char centre; `WWDigiQSOPoints`; the
ZZ00/non-grid exit stays first; no MY GRID measures 0 km, so 1 point
(unpinned). Was LOGGRID's ellipsoid from the `LL` sub-square: FN31->DO54
~3006 km/2 pts (a Python transcription, not run) became 2998.2/1. Pinned
at real pairs either side of 3000/6000 in `uTestContestWWDigi`; WWDIGI's
matrix record not re-run). Pinned in
`uTestGridDistanceScoring` (sponsor examples, FN42->CM48 10 pts, KN04->MN20
24 pts). **EUROPEAN VHF FOLLOWS THE IARU REGION 1 VHF+ RULES (2026-12-14,
`docs/ContestRules/IARU/Rules-IARU-R1-VHF-up-Contests.txt`, "Scoring"):**
the inference is D7's (its "European" distance carried `RZ=(180*111.2)/PI`,
the exchange is RST + serial + 6-character locator, the prompt asks a six-digit
grid); nothing in the tree names the event. Points = `KilometrePointsOf(km)`
(truncate, + 1: 100.9 and 100.0 are both 101, the same locator 1) of
`uGridDistance.TryLocatorSphericalCosineKm` -- the SAME law of cosines through
one private core, but between SIX-character locator centres (a four-character
one at its `MM` subsquare, the rules' 50 MHz padding), on the ruled default
radius 6371.4 -- NOT exactly the rules' 111.2 km/deg (= 6371.29 km; ~15 m at
850 km; open for NY4I). Typed entry keeps all six characters in `DomesticQTH`
(`GetDomQTH`'s no-domestic exit stores the whole text; by reading). Not a grid on either side (blank MY GRID included) -> 0, never
measured. The 9A band factors are unchanged. The EURASIA branch (no sponsor
text) stays on LOGGRID, reading `QTHString`. NOT built: the MGM rules (50 pts
same large square, km x large squares; no class has that exchange) and the
mm-wave band factors. `LOGGRID.GetEuropeanDistanceBetweenGrids` (RZ 6369, no
caller) is DELETED. Known gap, not fixed: European VHF answers
`ReceivesGridSquareExchange` False, so the base ADIF import puts GRIDSQUARE
nowhere and an imported QSO scores 0 (by reading `ApplyADIFImport`'s
branches, not run; pre-existing).
**Still on `LOGGRID.GetDistanceBetweenGrids` (no sponsor text in
the tree):** Cup RF x3, OZ HCR VHF, WWL, ALRS UA1DZ Cup, Radio VHF
FD, European VHF's EURASIA branch -- unchanged until their rules are read. **RADIUS OF
EARTH NO LONGER MOVES ANY POINTS:** `GetDistanceBetweenGrids` (scoring)
measures on the built-in 6378137 m; only `GetDisplayDistanceBetweenGrids`
(logedit/logwind's shown distance) and `GetBeamHeading` read the setting.
Existing logs keep their stored points until `/RESCORE`; the frozen matrix
records of the moved contests were not re-run. A new grid-distance contest
calls the one sphere with its sponsor's radius, never a second formula.

**`ProcessExchange` ASKS THE CONTEST (M5b).** It keeps the contest-blind
tokenising gate (`ParseArray`), then calls
`ExchangeContest.ParseReceivedExchange` (the active contest's object, else its
identity -- never nil) with a `TReceivedExchangeSession`: the engine's parsers
(`Parsers`, a `uContestBase.TExchangeParsers` -- one named method per format,
LOGSTUFF's `TEngineExchangeParsers`), `ExchangeFormatOf` (nil from the engine;
IN7QPNE alone sets it, so its judging party's rules judge IN7QPNE's format),
and engine services (`ZoneOfCall`, `IsDomesticQTH`, `CallWindowHasCall`).
No service clears what the operator typed: a QSO that earns no credit is
logged as an X-QSO (`CreditsWorkedStation`). **THE PARSER MACHINE IS GONE (M11 S9d, 2026-10-15)**:
`ParseExchangeShape`, the `case` over the kind, became those 51 named methods
(its five unreached arms and the four parsers only they called are deleted),
and every registered contest states `ParseReceivedExchangeFormat` (184
overrides; the base parses nothing and answers False, DUMMYCONTEST's answer).
A FORMAT goes there; a RULE goes on `ParseReceivedExchange`, around it, calling
`inherited` or a parser by name. **Do not put a contest test back inside an
engine parser, and do not add a kind parameter to the seam.** No parser names a
contest any more (the UA4W Championship's QTH-is-domestic rule is its class's,
2026-10-14). `ValidClass` and the Field Day DX check ask the contest with no fallback (D1/D2
deleted). Word cutting a class also needs (`ParseExchange`, `ProcessSSEntry`,
the single-word test) is LIFTED to `uExchangeTokens` and called by both.
**Two refusals NY4I ruled (design 7.10)**: Sweepstakes without a precedence
says so; a state party's out-of-state station working a non-host station is
refused. **Every improper-domestic-QTH refusal goes through ONE routine,
`LOGSTUFF.RefuseDomesticQTH` (2026-10-23)**, the Field Days' "Invalid ARRL
Section" (`TC_INVALIDARRLSECTION`, a stem like the others) included: the historical stem plus one brief
reason on screen ("(CT: work GA stations only)", "(X not in <file>.dom)",
"(no QTH)", "(MY COUNTRY is empty)"), the full sentence in the log; wording in
`uContestReadiness.DomesticQTHRefusalReason`. Do not write a refusal message at
a parse site. The matrix's `parse` section sees all of it; nothing sees the window
(`BENCH_QUEUE.md`). **Since Q107 (2026-10-16) the host-area refusal is also
SCORING**: a logged out-of-area x non-host QSO (import, peer, rescore) scores
0 and earns no multiplier, through the class's `CreditsWorkedStation` --
`ScoreQSO` asks it after the band, `SetMultFlags` exits on it after its band
exit. Both sides call `uContestBase.HostAreaRuleCredits` with the record's
`QTHString` and the engine's table, `LOGDUPE.DomesticTableKnowsQTH` (moved
from LOGSTUFF's `ParseSessionIsDomesticQTH`; handed to the typed session AND
to `TStationContext.IsDomesticQTH`). The rescore (`RecomputeQSOScoring`)
reaches it with no extra code: it reads no stored flag or points. Note that
`DomesticTableKnowsQTH` -> `GetDomQTH` calls `ActiveContest` itself, so it
re-stamps the active object's station from inside that object's scoring --
benign (same values), but it costs a `CurrentStation` per call.

**THE SHEET KEEPS THE STATE; THE CONTEST DECLARES THE RULES (M8,
2026-10-02, ownership doc §8.2l).** `logdupe.SetMultFlags` names no contest:
after the band question it asks `ContestCountsMultiplier(ActiveContest(Contest),
RXData, kind)` per kind -- the class's `CountsAsMultiplier` (BC/NY/Indiana
`DX`, the PCC's own-country prefix, the Jock White own branch and branch 00)
-- and only then the sheet whether the multiplier is NEW. The need-multiplier
hint's call-to-domestic-multiplier (`LogEdit.GetMultArray`) is the class's
`DomesticMultiplierFromCall`, handed the engine's lookups. **Do not put a
contest test back in the sheet.** **WHICH MODE SLOT a multiplier lives in is
the contest's too (issue 122, 2026-11-18):** `LOGDUPE.MultiplierSlotMode`
asks `TContestBase.MultiplierModeOf` (Louisiana: Digital is CW) and is the
mode EVERY write to `mo` passes (`AddQSOToSheets`, `CountWorkedMultipliers`,
the #317 replay); `MultiplierSheetMode`, the read key, goes through it, and
`LOGWIND`'s `MultMode` and `uTotal`'s `TempMode` are
`MultiplierSheetMode(ActiveMode)`. A new write or read of the sheet with a
mode must use one of the two, or a grouping contest writes one slot and reads
another. Per-mode BREAKDOWNS that walk every slot (PostUnit's summary sheet,
`uGetScores`, the matrix) are deliberately not mapped and show a grouping
contest's digital multipliers under CW. Pinned by `uTestMultiplierMode`. **`SetPrefix` IS NO LONGER A KIND ARM
(M11 S3 part 1, 2026-10-14):** it asks the class's `PrefixMultiplierKey`
through `ContestPrefixMultiplierKey(ActiveContest(Contest), ...)`, once per
QSO, and assigns only on True (False leaves a stored prefix alone -- the
rescore depends on it). **The county-line drain asks it too** (issue 116,
2026-11-18): the leg builder `MainUnit.TEntryLegs.BuildLeg` (the drain until
issue 348) calls `SetPrefix(TempRX)`
after `FoundDomesticQTH`, so a leg whose key comes from its QTH (the Atlantic
Canada province) carries its own key, not the first leg's; pinned by a source
read in `uTestContestAtlanticCanadaQP` (the drain cannot run headless).
ZoneCont's three prefix computations are the leaf
`uPrefixMultiplierKey` now. **`PrefixMultType` IS DELETED (M11 S3 part 2,
2026-10-14)** -- enum, trait, session field, `WritePrefixMult`, the
`DescribeSession` statements and the matrix's `active.prefixmult` line.
Whether a contest has a prefix multiplier at all is the class's
`HasPrefixMultiplier` (base False), asked as `LOGEDIT.DoingPrefixMults`
(`ContestHasPrefixMultiplier(ActiveContest(Contest))`) or, where the
object is in hand, `ContestHasPrefixMultiplier(obj)`: live against
`Station`, like the key, so F20 is closed. Do not bring back a stored
"doing prefix" flag. **`GetDXQTH` IS NO LONGER A KIND ARM EITHER (M11 S4
part 1, 2026-10-14):** `GetDXQTH(aContest, var RXData)` keeps its ENGINE head
(COUNT DOMESTIC COUNTRIES, the WYSIWYG domestic QTH, the domestic-country
call) and then asks the class's `DXMultiplierKey` through
`ContestDXMultiplierKey`, assigning only on True. **It takes the contest
OBJECT, never fetches it:** every caller already asks the contest something
else for the same QSO, so it fetches `ActiveContest(Contest)` ONCE and passes
it -- `LOGEDIT.SetDXQTHAndPrefix` (the entry paths: `ParametersOkay`'s two
exits, WSJT-X), `SetPrefix(aContest, ...)`, the rescore
(`RecomputeQSOScoring`) and the hint (`GetMultArray`). Do not add a call that
fetches it again: `ActiveContest` rebuilds the station each time. The CTY
country list is the class's `CountryMode` (asked by `uSettingsEffects`
straight after FoundContest) and the remaining-mults window's filter its
`ListsRemainingDXCountry` (`mo.FillVisibleBytes(aContest)`), which reproduces
the window's old filters ONLY (F7). **`DXMultType` IS DELETED (M11 S4
part 2, 2026-10-14)** -- enum, trait, session field, `WriteDXMult`,
`TSessionDefaults.DXMult`, `TScoreTotals.SessionDXMult`, the
`DescribeSession` statements and the matrix's `active.dxmult` line.
`CountryModeType` stays: the ARRL/CQ list is data. Whether a contest has a
DX multiplier at all is the class's `HasDXMultiplier` (base False), asked
as `LOGEDIT.DoingDXMults` or, where the object is in hand (`SetMultFlags`,
the rescore, `SetDXQTHAndPrefix`, `GetMultArray`, `FillVisibleBytes`),
`ContestHasDXMultiplier(obj)`: live against `Station`, like the key, so F21
is closed. Where the entrant decides, it is the SAME private predicate the
key and the list ask. "Counts any multiplier" is ONE function,
`LOGEDIT.DoingAnyMults(aContest)` (the score's totals and the WSJT-X decode
gate), fetching the contest at most once. Do not bring back a stored "doing
DX" flag. `LOGDUPE.GetNumber` went with the PACC arm, to
`uContestPACC.PACCCallAreaDigit` -- not the same routine as
`uCallSignRoutines.GetNumber`. **THE ZONE KIND'S RULES ARE THE CLASS'S TOO
(M11 S5 part 1, 2026-10-14):** the zone count (LOGDUPE), the zone list (the
hint, the ITU initial zone, `ZoneSentForThisContest(aContest)`, the ADIF
CQZ/ITUZ tag) and zero-based numbering (the zone window) ask
`ContestZoneMultiplierCount` / `ContestZoneMultiplierZones` /
`ContestNumbersZonesFromZero` -- the per-QSO site passing the object it
holds. **`ZoneMultType` IS DELETED (M11 S5 part 2, 2026-10-14)** -- enum,
trait, session field, `WriteZoneMult`, `svZoneMult`, JIDX's two
`DescribeSession` statements and the matrix's `active.zonemult` line.
Whether a contest has a zone multiplier at all is the class's
`HasZoneMultiplier` (base False; True exactly where `ZoneMultiplierCount`
is above 0 -- pinned), asked as `LOGEDIT.DoingZoneMults` or, where the
object is in hand (`SetMultFlags`, the rescore, `GetMultArray`, the ADIF
tail, `SetUpRemainingMultiplierArrays`), `ContestHasZoneMultiplier(obj)`:
live against `Station`. JIDX asks `IsJapaneseEntrant`, the predicate its
zone and DX answers ask. Do not bring back a stored "doing zone" flag.
`ZoneModeType` / `cfCQZoneMode` STAY -- the CTY lookup's zone system.
**Never answer the
zone LIST from `ZoneMode` or the reverse** -- the Croatian counts ITU zones
over a CQ zone mode (F5, Q95 open, pinned in
`uTestZoneMultiplier`). **CW Open has NO zone multiplier (issue 277,
2026-11-11)**: its sponsor names one multiplier, each different callsign
(`[DXLog CWOpen.txt]` agrees), so the D7 row's CQ zones were taken away; its
ITU zone mode stays and its ADIF writes no zone tag. LOGSTUFF's EUHFC range arm was vacuous and is gone;
so are its dead JAPrefectures arms. **The TRMASTER initial zone
(`InitialExchangeEntry`) asks `ActiveContest` like every other zone reader
(M11 S5 part 2).** It asked `ContestIdentity` at part 1 because of plan
F22: `LOGSCP.BestTwoLetters` never assigned the slot of the `JA` pair it
skips, so whether a call containing `JA` was FOUND in TRMASTER depended on
stack residue from the previous lookup, and an `ActiveContest` call between
lookups moved three matrix records (Croatian, IRTS, WRTC `iex JA1ABC`).
**F22 IS FIXED (2026-10-14)**: the routine zeroes its array on entry, and
the switch moved no matrix record. The choice is
`uContestBase.InitialZoneFromCallHistory`. **THE DOMESTIC QTH'S SHAPE IS
THE CLASS'S (M11 S6 part 1, first half, 2026-10-14):** `LOGDOM.GetDomQTH`
keeps its engine head (outputs zeroed, `strU`, the `DoingDomesticMults`
exit) and the domestic-FILE lookup, and between them asks
`ContestDomesticMultiplierFromQTH(ActiveContest(Contest), ...)` -- ONE fetch,
after the exit, because its ~50 callers (the parse shapes) hold no contest.
`dqaDecided` ends it; `dqaLookUpDomesticFile` runs the file lookup WITH
whatever the rule wrote (the RSGB IOTA's fall-through, F6, kept exactly).
`LOGSTUFF.DomStringParse` is `strU` + `ContestDomesticMultiplierHint`.
`= GridSquares` (CallIsADupe -- ROVER TEST FIRST, the rescore asks it per
QSO --, ShowPartialCallMults, LogContact once per QSO,
DisplayGridSquareStatus), `= GridFields` (`uMults.IsDmMult`'s new
`aKeyedOnGridField`, uWSJTX, the factory's sheet service -- which asks
`GActive`, not `ActiveContest`, because it runs inside the active object's
scoring), `= WYSIWYGDomestic` (GetDXQTH, on the object handed in) and
`<> RDADistrict` (the ADIF tail, on its `contestRules`) are class answers.
`GetContinentFromString` moved, unchanged, from ZoneCont to `utils_text`.
**THE DOMESTIC FILE IS THE CLASS'S ANSWER (M11 S6 part 1b):**
`LogContact`'s mobile call/QTH rewrite asks `ContestUsesDomesticFile` of the
contest it fetches once per QSO (shared with the grid-square rover tests);
`uContestReadiness.CollectContestSettingsGaps` takes `aUsesDomesticFile`;
`TADIFImportSession.DomesticMult` is `CountsGridSquares`, filled by
`ParseADIFRecord` from the open contest's `HasGridSquareMultiplier`.
**`DomesticMultType` IS DELETED (M11 S6 part 2, 2026-10-14)**, and with it
the LAST multiplier kind: "does it count a domestic multiplier" is
`TContestBase.HasDomesticMultiplier`, composed in the base from
`UsesDomesticFile` and the four shape answers (the RSGB IOTA, WAG and the
DARC 10 m override it), asked as `LOGEDIT.DoingDomesticMults` or, where the
object is in hand, `ContestHasDomesticMultiplier(obj)` -- `SetMultFlags`,
`LogContact`, the hint (`GetMultArray`), the Cabrillo writer
(`stationContest`) and the ADIF import (one fetch per record for both its
answers). **`GetDomQTH` fetches the contest ONCE, at its head, for the
no-domestic exit and the rule** -- a contest with no domestic multiplier
pays one `ActiveContest` per domestic-QTH lookup where the session field
cost nothing; the rescore reaches it only for a slash call under a QSO-party
exchange. `LOGEDIT.DoingAnyMults` fetches once for all four answers.
`BuildLogRow`'s QTH column and the exchange window ask
`DoingDomesticMults` (a fetch per row built / per keystroke). **`UsesBand` is asked at four places now** -- points,
multipliers, `TCallsignsList.AddCallsign`/`CallsignIsDupe` (an off-band QSO
marks no dupe bit and is never a dupe; the M3-found `AllBands` gap is FIXED),
and the hint (`DetermineIfNewMult`, `uContestBase.CreditedBands`).
`EditableLog.CallIsADupe` no longer pre-translates the band and mode -- a copy
of what `CallsignIsDupe` does, which hid the real band from the question.
`DetermineIfNewDomesticMult` asked with `AllBands` answers for `ActiveBand`
(it had said "not needed" for every Idaho county). RSGB 1.8 MHz is still
classless: its points read the sheet (`mo.isdmmult`), Q33.

**Its spelling table WAS rotated** -- `QSOPointMethodArray` selected the wrong
method for 46 spellings, a D7 defect -- **and is DELETED at M10 S2** with the
setting. The one `.cfg` it reached, `target/dom/Idaho QSO Party.cfg`
(never shipped, and deleted 2026-10-15 -- `target/dom` is `.dom` only), had
stopped naming a point method: Idaho is
`IDAHOQSOPARTY` with its own class since 2026-10-01 (ownership doc §7.2). **No
`.cfg` borrows another contest's type** -- an event is a `ContestType` and a
class.

**THE SESSION'S KINDS LIVE IN ONE OBJECT, ONE AT A TIME (M10 S9a,
2026-10-14).** `uContestSession.ContestSession` -- a `TContestSession`
created once in that leaf unit's initialization, never replaced, read-only
properties, written ONLY by FCONTEST's set-up path (`ApplyContestTraits`,
then `ApplySessionDefaults`) through `Write*` methods -- not `Set*`, which
`TSessionDefaults` already uses for what a contest STATES. Main thread only,
as the globals were. **It holds two kinds -- `Exchange` and
`InitialExchange`** (`PrefixMult` was deleted at M11 S3 part 2, `DXMult`
at M11 S4 part 2, `ZoneMult` at M11 S5 part 2, `DomesticMult` at M11 S6
part 2 -- no multiplier kind is left)
(were `LOGWIND.ActiveExchange`, `ActiveInitialExchange`,
`ActivePrefixMult`, `ActiveZoneMult`, `VC.ActiveDXMult`,
`LOGDOM.ActiveDomesticMult`; S9a-f). **No `Active*` kind global is left --
M10 IS COMPLETE (2026-10-14).** Do not add one back: a new reader asks
`ContestSession`, a new writer does not exist. `ContestSession.Exchange`'s
zero is `UnknownExchange` (the global's `= NoExchangeReceived` initializer
was commented out). ~~`tree.LooksLikeAGrid` reads it once per log row per
repaint~~ -- it never ran per row (plan F33), and since M11 S9e part 1 it
asks the contest (below); its contest question still comes first, ahead of
any string work. **What M11 inherits:** the two EXCHANGE kind enums
(`ExchangeType`, `InitialExchangeType`; S3-S6 deleted the four multiplier
kinds) and their engine arms -- the four exchange-shape machines (parser,
field list, ADIF, Cabrillo), the compare sites (S7) and the initial
exchange (S8, Q50) -- every one reading `ContestSession`. **S7 IS DONE
(2026-10-14): the compare sites that decided a RULE ask the contest** --
the rover county (`StripsRoverCountyFromCall`, both MainUnit routines; the
rescore and the ADIF parse pass the object they hold), several QTHs in one
S&P entry (`LogsSeveralQTHsFromOneEntry`), a blank exchange
(`AcceptsBlankExchange`, ParametersOkay and ProcessExchange -- one
`ExchangeContest` fetch, after `ParseArray` as before), the park lookup
(`OffersParkTools`), CQ WW RTTY's state after the zone
(`SendsStateAfterZone`, which the zone classes now pass to the message
writer themselves)
and FISTS's points-alone (its own `CombineWithMultipliers`;
`TScoreTotals.SessionExchange` is deleted). `ProcessReturn`'s split into
the `s1..s4` globals was deleted: its only reader re-splits first. **Still
reading the shape after S9e part 1 (21 reads in 3 files, plan "WHAT S8 +
S9e PART 2 DELETE"): the history renders (LOGEDIT's `InitialExchangeEntry`
15, LOGDUPE's `GetInitialExchangeStringFromContestExchange` 5 -- S8/Q50)
and the matrix's `active.exchange` line.** Do not add a new rule test of
`ContestSession.Exchange`; add a class answer. **S9e PART 1 IS DONE
(2026-10-15):** `SetColumnsWidth`'s SS columns ask the field list
(`uExchangeFields.ExchangeFieldsShowPrecedenceColumn` = precedence AND
check -- Sweepstakes alone; the ALL JA's power class is its Power field
since 2026-11-24, so it shows the PWR column; `...ShowCheckColumn`; F15/F15a);
LOGDUPE's dead FISTS log-line parse and its dead chain (`LogBackCopy`,
`PushLogStringIntoEditableLogAndLogPopedQSO`, `PutContactIntoLogFile`,
LOGSTUFF's `ProcessPartialCallAndInitialExchange`) are DELETED (F29);
**FoundContest's sent-message `case` is the contest's
`WriteDefaultExchangeMessages(aMessages: TExchangeMessageWriters)`** (F30):
five named writers (`WriteNameAndState`, `WriteRSTQSONumber`,
`WriteRSTStateOrQSONumber`, `WriteRSTZone`, `WriteRSTStateOrZone`)
implemented by FCONTEST's `TEngineExchangeMessageWriters`, the S9d
technique; asked of `ActiveContest(Contest)` at FoundContest's foot; the
base writes none; 92 overrides; `SuppressZoneExchangeMessages` is deleted
(the JIDX simply write none); and **`TREE.LooksLikeAGrid` asks
`ContestIdentity(Contest).ExchangeTextMayHoldGridSquare`** (18 contests;
`uGridShape.GRID_CARRYING_EXCHANGES` is deleted). That one asks the
IDENTITY on purpose -- a class ANSWER no station decides, pinned
station-independent by `uTestExchangeKindReaders`, with no station rebuild
per call; it is not a repointed kind read, and a class that ever answers
it from `Station` must move it to `ActiveContest`. The tree now has FOUR
grid answers that disagree (F28/F34). **S9 MOVES THE FOUR MACHINES
ONE PER STAGE (Q92, NY4I option 2): each becomes NAMED HELPERS the class's
own override CALLS -- no enum selects one.** **S9a IS DONE (2026-10-14): THE
FIELD LIST.** `LOGDUPE.SetUpExchangeInformation` is DELETED; every
registered contest states `GetReceivedExchangeFields` (public property
`ReceivedExchangeFields`), calling the `uExchangeFields` helper named for
the fields it marks (one helper per FIELD SET -- 28 with the empty one --
not per shape, since the machine's arms already grouped shapes by set).
The base marks NOTHING, so a new contest that forgets it is silently
fieldless -- the UA4W Championship is, transcribed (plan F24). Where the
station decides the exchange (ARRL DX on its base, ARRL 160, JIDX x2, 7QP,
NEQP, Arizona, Texas, the Salmon Run) the override tests the same `Station`
predicate as its other answers. `uProgramMain` assigns
`LOGDUPE.ExchangeInformation := ContestReceivedExchangeFields(
ActiveContest(Contest))` once, as before; the matrix prints it through
`uExchangeFields.ExchangeFieldsText`. Pinned by `uTestExchangeFields`
(every ContestType at seven stations, and a frozen copy of the machine as
the cross-check until S9's deletion stage). **S9b IS DONE (2026-10-14): THE
ADIF `STX_STRING`.** `uADIFExchange.FormatADIFExchangeOfKind` is DELETED;
since issue 577 (2026-12-27) `uADIFExchange` is gone too, and the text is the
exchange each contest states in `DescribeSentExchange` (public caller
`FormatADIFSentExchange(aMy, aQso)`). The ADIF import's kind test became the open
contest's `ReceivesGridSquareExchange`. Pinned by `uTestADIFSentExchange`.
**S9c IS DONE (2026-10-14): THE CABRILLO COLUMNS** -- each contest states
`GetCabrilloSentExchange` / `GetCabrilloReceivedExchange`, calling
`uCabrilloExchange` helpers; pinned by `uTestCabrilloColumns`.
**S9d IS DONE (2026-10-15): THE PARSER.** `LOGSTUFF.ParseExchangeShape` is
DELETED: its 51 reached arms are the named methods of
`uContestBase.TExchangeParsers` (LOGSTUFF's `TEngineExchangeParsers`, one
instance, made in LOGSTUFF's `initialization`), and every registered contest
states `ParseReceivedExchangeFormat` -- 171 call one parser, 11 test the
station with their field list's predicate, Arktika Spring and the PCC choose
by the text (their `ParseReceivedExchange` overrides are gone). The session
carries `Parsers` and `ExchangeFormatOf`, no kind. The other parse/entry-path
kind readers are class answers: `ExchangeCarriesDomesticQTH` (the readiness
MY STATE rule and LOGSTUFF's improper-QTH attribution), `ExchangeCarriesZone`,
`ExchangeCarriesGridSquare` (the readiness rules; `uContestReadiness` takes
booleans and its three kind sets are deleted -- transcribed, not judged, F28:
the tree has three grid sets that disagree) and `PerQSOExchangeLeadsWithSerial`
(`MainUnit.PerQSOExchString`). Pinned by `uTestExchangeParse` (every ContestType
at seven stations x 66 typed rows through a stub of the parsers,
`uTestExchangeParserStub`, shared with `uTestContestParse` and the Delaware and
IN7QPNE tests). **IN7QPNE's trap (F31):** its party parsed in IN7QPNE's
KIND because the session carried it; `ExchangeFormatOf` keeps that.
**The CTY country list (`ctyCountryMode`) is set in the
CONTEST setting's effect, straight after `FoundContest` returns** (plan F5)
-- from the contest's `CountryMode` (`ContestCountryMode(ActiveContest(
Contest))`) since M11 S4, from `ContestSession.DXMult` before -- its only
live caller, so the order is right; a new caller of `FoundContest` must set
it too.
**Never repoint a kind reader to `ContestIdentity(Contest)`** (a class
ANSWER pinned station-independent, like the grid one above, is not a kind
read): the kind is the SESSION's value, and 24 contests run a kind their trait does not state at a
matrix station, 32 at some station (M11 S2; counted with the prefix, DX
and zone kinds, all since deleted) -- JIDX CW: trait
`NoInitialExchange`, a JA station runs `ZoneInitialExchange`;
ARRL DX CW: trait `RSTPowerExchange`, a DL station runs
`RSTDomesticQTHExchange`. (OK/OM DX's domestic kind was the third example;
it is the class's `UsesDomesticFile` since M11 S6.)
**One statement per kind per class (M11 S2):** a kind a class runs at EVERY
station is its trait, never an unconditional `DescribeSession` restatement --
KCJ, YBDX, ARRL 10 and Field Day were aligned that way, and 12 restatements
deleted. `DescribeSession` states a kind only where the STATION decides it.
**ALL FOUR `Doing*Mults` ARE THE CONTEST'S ANSWERS (M11 S2-S6, plan F9):**
the LOGDUPE globals LogCfg set once at start-up are gone, because a peer's
CONTEST line (`uSettingsEffects` -> `FoundContest`) left them describing the
previous contest; M11 S2 made them session answers computed from the
kinds, and S3-S6 part 2 made each the contest's own (`LOGEDIT.Doing*Mults`,
`TContestBase.Has*Multiplier`), live against the station -- no store
anywhere to go stale. Do not bring one back. Pinned by
`uTestContestKindPin.Test_DoingFlagsFollowEveryContestSwitch` (S0d's CQ WW
-> ARRL SS pair) and the four `uTest*Multiplier*` units.
**Still once-only after a run-time switch (F19):** what start-up derived
FROM them -- `NumberDifferentMults`, `RemainingMultDisplay`,
`Sheet.SheetInitAndLoad` (LogCfg) and the `ExchangeInformation`
assignment (the contest's `ReceivedExchangeFields` since M11 S9a) /
`SetColumnsWidth` (`uProgramMain`). **A parse rule does not test the
session's shape (M11 S2, F11), and since S9d cannot:** the session carries
no kind. A rule that depends on the station or the text tests those, as the
format overrides do. **`ZoneSentForThisContest`
and the ADIF CQZ/ITUZ tag have ONE source** -- the session since S9c (plan
F4), the contest's `ZoneMultiplierZones` since M11 S5 (and whether it
has a zone multiplier at all, `ContestHasZoneMultiplier`, on the same
object); keep them on one. **`trdos/logddx.pas` is compiled by
NOTHING** (it uses a `Country9` that never existed; plan F14): an edit
there passes every build, so do not count a repoint in it as verified -- it
still names `ActiveExchange` 26 times, untouched by NY4I's decision (Q91).
~~`logdupe.SetUpExchangeInformation`'s parameter is `aExchangeKind`~~ -- the
routine is deleted (M11 S9a), and `scan.py`'s `KIND_PARAMETERS` is empty.
**Moving a kind? Add it to `tools/contest-rules-inventory/scan.py`'s
`SESSION` map in the same commit**, or its shape-4 rows vanish from the
inventory in silence.

## INITIAL EXCHANGE SOURCE overrides the session's initial exchange kind (issue 391, 2026-12-02)

`ContestSession.InitialExchange` is the kind IN FORCE: the contest's choice
(`GetInitialExchangeKind`, then DescribeSession -- JIDX at a JA station) unless
the operator's contest-scoped `INITIAL EXCHANGE SOURCE` names one of D7's
values. FCONTEST is the one place: set-up's two writes go through
`WriteContestInitialExchange` (remembers the choice,
`ContestChosenInitialExchange`), and `ApplyInitialExchangeSource` writes the
session -- also run as the setting's effect, because the log replays its rows
after `CONTEST`. Every reader of the session kind (LOGEDIT's lookup `case`, the
`ZoneInitialExchange` first-word trim, the matrix's `active.initialexchange`)
sees the override; CUSTOM reaches `CUSTOM INITIAL EXCHANGE STRING` only this
way (no class chooses it). NOT touched (NY4I, 2026-12-02): the contest's
`InitialExchangeFromCall` (NONE does not turn it off), the initial exchange
file, the remembered exchange, and every exchange/multiplier/scoring rule.
**ONE EXCEPTION, D7's and unchanged: CUSTOM.** LOGEDIT's `CustomInitialExchange`
arm `Exit`s before the from-call block, so under CUSTOM a QSO party's DX prefix
is not filled (open for NY4I: keep, or fall through when CUSTOM builds nothing). The
default changes no contest -- pinned over the registry walk at four stations by
`uTestInitialExchangeSource`.

## The three dupe/multiplier stores are classes (pointer audit P8, 2026-10-17)

`uMults.mo` (`TMultsObject`), its `PrfList`/`DomList` (`TSortedStringList`)
and `uCallsigns.CallsignsList` (`TCallsignsList`) are classes over
`TObjectList`s, created in their units' `initialization` and freed at
`finalization`; a test makes its own with `Create`/`Free`, never
`FillChar` + `Init`. Nobody reaches their storage: ask `AltName[]`,
`Dupes[]`, `Get`, `Count`. **A `TDupesArray` stops at `NoMode`, so any
mode that indexes one goes through `uSortedStringList.DupeSlot`** (FM ->
Phone) -- `AddCallsign` indexed it with FM until P8 and wrote into the
entry's CALL, reached by the rescore, which passes a record's stored mode.
Pinned by `uTestSortedStringList` and `uTestCallsignsList`.

**A ZONE IS STORED, LISTED AND COLOURED AT ITS OWN NUMBER (issue 267,
2026-11-10).** The remaining-zones walk is `mo.RemainingZoneIndices(count,
fromZero, includeWorked, band, mode)`: 0..count-1 for a contest that
`NumbersZonesFromZero` (EUHFC/KVP years 00..99), else 1..count, asking and
listing the SAME index. `ShowRemMultsInWindow` used to ask zone i and list
i - 1 (D7), so erase mode hid each year by the next year's cell. Pinned in
`uTestMults`. **A refused RST-and-zone entry leaves `Zone` untouched**
(`ProcessRSTAndZoneExchange`, in LOGSTUFF's interface for
`uTestZoneEntryRefusal`), and in CQ zone mode it refuses every zone above
40 -- 50..59 used to pass (NY4I: "there are only 40 CQ zones").
**KVP COUNTS THE YEAR IT SENDS AS WORKED (rule VI, issue 378, 2027-01-01).**
`SentYearCountsAsWorked` on the class, `ContestSentMultiplierKey` for the key
(the QSO's own `YearSent`), and `LOGDUPE.SentMultiplierNewOnSheet` marks it on
the zone sheet in `AddQSOToSheets`, once per band and mode, from the first
contact whose received year is credited. No flag is stored; the hourly report
adds `TAdditionalDomesticMultiplierReplay.SentMultipliers`. So the license year
feeds scoring: correcting it on logged QSOs rescores (`StationFactFeedsScoring`).
**THE EUHFC/KVP LICENCE YEAR HAS ITS OWN PARSER, STILL STORED IN `Zone`
(2026-11-11).** `ParseRSTLicenceYear` -> `ProcessRSTAndLicenceYearExchange`
takes 00..99 after an optional RS(T) and asks NO zone rule, so it no longer
depends on FoundContest setting ITU zone mode (it was the zone parser,
accepted only because the 40-zone limit never ran in ITU mode). Both parsers
read their words through ONE reader, `ReadRSTAndOneOrTwoDigitNumber` -- do
not copy it. The year is written through `uContestBase.LicenceYearOf` /
`StoreLicenceYear` into the zone slot (`rcvd_zone`, `mult_zone`, the zone
sheet, rmZone) -- the encoding is the contract, so no column, stored value
or export byte moved. A field and multiplier kind of its own would change the
schema AND the 376-byte record the wire and server log carry: not taken.
Pinned by `uTestLicenceYearEntry` (every year in CQ and ITU zone mode, the
engine path for both classes, once per band, export bytes). **SUPERSEDED IN
PART BY ISSUE 298 (2026-11-12):** the year has its own field (`RcvdYear`,
`rcvd_year`, carved from `sReserved` -- the record stayed 376 bytes); the
parser takes the CONTEST'S STATED KIND (`ProcessRSTAndLicenceYearExchange(
text, aKind, rx)`; the shared reader is now `ReadRSTAndNumberOfDigits` with
the kind's digit count, `ReadRSTAndOneOrTwoDigitNumber` its 1..2 wrapper for
the zone parser); readers read the field (`TryLicenceYearOf`, and LOGDUPE's
remembered exchange gives `RcvdYear` when known). **STAGE 4 (2026-11-22;
NY4I on #281: "we should not reuse fields especially named as something else
like Zone"): `StoreLicenceYear` writes the FIELD ONLY.** The zone-kind sheet
key is ONE answer, `uContestBase.ContestZoneMultiplierKey(contest, qso, key)`
-- the received year (`TryLicenceYearOf`, 0..ZoneMultiplierCount-1) for a
contest whose `ReceivedYearKind <> rykNone`, else the zone slot when it holds a
zone the contest counts (issue 606: 1..ZoneMultiplierCount; a busted 0 or 41 is
logged and is no multiplier, and no class checks the range itself) -- asked by
LOGDUPE's `MultiplierKindsCredited`, `SetMultFlags`, `AddQSOToSheets` (the
loader's trusted `ZoneMult` flag marks the KEY's cell) and
`CountWorkedMultipliers`, and by PostUnit's zone-totals report. **Never key
mo's zone table on `RXData.Zone` directly again.** The sheet is still mo's
numbered zone table and the per-QSO flag still `ZoneMult`/`mult_zone` (a
year kind and column of its own is a schema decision, not taken). A new row's
`rcvd_zone` is NULL for these contests. `ClearLicenceYear` still sets the
slot to DUMMYZONE and `TryLicenceYearOf` keeps its zone-slot fallback: the
server-log catch-up stores a pre-field peer's record with `rcvd_year` NULL.
Mixed versions: a pre-stage-4 station keys its sheet on `Zone` and counts no
year for a record from a stage-4 station. Pinned by
`uTestLicenceYearEntry.Test_TheSheetKeyIsTheYearFieldNotTheZoneSlot` /
`Test_StoredRecordsCountTheirYearOnLoadAndRescore`. **So does CQ
WW RTTY's `ProcessRSTZoneAndPossibleDomesticQTHExchange` (issue 274,
2026-11-11, NY4I's rulings)**: it parses into locals and writes `Zone`,
`QTHString`, `DomesticQTH` and `DomMultQTH` only once accepted (the domestic
QTH is resolved by `FoundDomesticQTH` on a copy); the 40-zone limit is ONE
predicate, `LOGSTUFF.ZoneIsAboveTheCQZones`, both parsers ask. **A 599 in
front is valid on CW and RTTY** (Phone's report stays 59): D7's
"first word longer than two characters" refusal is now a test of the ZONE
word only (`HasTheShapeOfAZone`), and after an RS(T) the rest reads as the
unprefixed forms (`599 5`, `599 5 CT`, `599 CT 14`). **Whether a zone is
needed is the CLASS's `ReceivedExchangeFields.Zone`**, asked of
`ExchangeContest` -- never the mode: CQ WW RTTY needs one, so `59 CT` on
Phone (59 is no CQ zone, and has a report's shape) is refused as missing the
zone while `14 CT` is zone 14; a class that needs no zone reads a
report-shaped first word as the RS(T) and takes a QTH alone (no registered
contest does; `uTestZoneEntryRefusal` drives it under ARRL RTTY Roundup).
**Every refusal names its reason** in `ExchangeErrorMessage`, existing strings
only: `TC_IMPROPERZONENUMBER`, `TC_NOTENOUGHINFOINEXCHANGE` (zone missing),
`RefuseDomesticQTH` (unknown QTH), `TC_INVALID` (malformed). In this RTTY
parser the RS(T) is still written before a refusal; ValidRST takes 100..599
on CW/RTTY, so `123 CT` reads as a report. **`ProcessRSTAndZoneExchange`
parses on a copy since #274 item 2 (2026-11-15)**, so a refusal leaves the
RS(T) alone too, and its CW zone-then-RST form (`85 599`) has the 40-zone
limit (item 4). `ProcessQSONumberAndZoneExchange` has no range check, and
needs none for the CQ limit: its three users (RF Championship x2, R9W) run
ITU zone mode. The licence-year parser still writes the RS(T) before a
refusal.

**A TYPED REPORT HAS ONE READING: `LOGSTUFF.ReadRSTWord` (= `tree.ValidRST`
behind a one-to-three-digit guard; issue 330, 2026-11-15).** `SetRST`, a
second check that had drifted (CW `5` was 514, floors 111/11, no Digital arm),
is DELETED; the age parser (Radio Memory) and the REF parser read the first
ParseArray2 word through `ReadReportOfFirstElement`. The CW zone-then-report
form of `ReadRSTAndNumberOfDigits` (`14 599`, zone and licence-year parsers)
asks it too and hands a refused word back (`aRefusedReport`), so the refusal
says `SExchangeNotASignalReport`, not the zone or the year. Do not write a
third report check. **THE INLINE READS ARE GONE TOO (review H7, 2026-11-16):**
twelve parsers read the report themselves (a 1-digit table -- continent and
JA prefecture had Phone `5 + n`, so `5` was 10 -- and `StrToIntDef` for the
rest); each asks `LOGSTUFF.ReadReportWordOrRefuse` now (ReadRSTWord, and a
refusal names the word): continent, RST-and-grid, RST-grid-or-RDA, JA
prefecture, RST-and-domestic-QTH (rightmost number), RST-and-QTH, RST-name-
and-QTH, FISTS; the or-grid parser's pre-scan refuses any number that is no
report; POTA keeps a non-report number as a note (it always logs). **No
refusal D7 did not have, beyond words that are no report at all** (coordinator,
2026-11-16): an RST typed on Phone (100..599, `599`) is accepted and the Phone
default 59 stored -- `ReadTypedReportWord`, the one exception, documented
there; D7 stored the digits. `0`, CW 60..99, 600+ and 4+ digits are refused
(NY4I #282). CW 10..59 reads as the session default, `001` as 519. `LooksLikeRST` (the
LOOK FOR RST SENT detector) is a separate, older shape test and was NOT
touched. **Open (not 330):** ValidRST reads a lone strength on
Digital as 51..59, not 519..599 (D7 the same). **REF's parser cuts its own
words since issue 332 (2026-11-28):** nothing had filled `ParserArray` (D7 the
same), so every entry was refused. It calls `ParseArray2` and tests `paCount`,
never the function's result, which is unset when the entry ends in a space. A
French station's department is the LAST word. A word is cut at 23 characters.
Rules: `docs/ContestRules/REF`, section 6. The matrix records REF-CW and
REF-SSB still hold the refusals until they are re-frozen. **Two radio rules
that read the other radio's band ask `OtherRadioBand`** (mode on, and the other
radio connected and reporting), never `BandMemory`, which the log restores.
The continent parser reads the word in hand since issue 335 (2026-12-28); it
read the words BEFORE it, D7 the same, so CQMM and the SA WW refused `599 NA`.

**`ProcessRSTQSONumberAndPossibleDomesticQTHExchange` (DARC-10M, RSGB-160
-- the RSGB 1.8 --, RSGB-IOTA, UBA CW/SSB, UK/EI) refuses the same way since issue 282
(2026-11-12; #263 did the word-first order):** every order is parsed on a
copy and written only when accepted; an unknown QTH goes through
`RefuseDomesticQTH`, an unreadable number says `TC_NOQSONUMBERFOUND` (the
standard order refused both with an EMPTY message and left QTH, RS(T) and
number in the QSO). With three words and a word first, the order is QTH RS(T)
NUMBER (`EU5 599 12`; the third word was ignored); a third word that is no
number refuses. `LookForCutNumbers` still reads cut letters as digits (`EU6`
is 526). D7's "QTH alone" row was unreachable and its branch is deleted.
`uTestPossibleDomesticQTHEntry` pins it. NY4I's ruling on #282: *"If the
operator entered an invalid code anywhere and we know it to be invalid, we
should tell them."* **A new site that looks a typed QTH up and refuses it
calls `LOGSTUFF.DomesticQTHFoundOrRefused(caller, var copy, exchange)`** (the
word kept before the lookup, an empty QTH refused as "no QTH" without asking
the table, stem `TC_IMPROPERDOMESITCQTH`); this parser,
`ProcessRSTZoneAndPossibleDomesticQTHExchange`, and the two siblings of the
same shape call it -- `ProcessRSTQSONumberAndDomesticQTHExchange` (NRAU
Baltic, Ohio QP: QTH required) and `ProcessQSONumberAndPossibleDomesticQTHExchange`
(CQIR), both now parsed on a copy that is written only when accepted. Five
OLDER sites still pair `FoundDomesticQTH` and `RefuseDomesticQTH` inline (the
class/section, name, multi-county, SS-name and single-word RST parsers; some
use another stem) -- not repointed. **Issue 308 (2026-11-15, unbuilt when
written) moved three tail-shape parsers onto the helper, parsed on a copy:**
`ProcessNameQTHAndPossibleTenTenNumberExchange` (Ten-Ten),
`ProcessRSTQTHNameAndFistsNumberOrPowerExchange` (FISTS) and the ONE-WORD form
of `ProcessRSTAndJAPrefectureExchange` (JA Long Prefecture), all three in
LOGSTUFF's interface for `uTestPossibleDomesticQTHEntry`. Still a silent
refusal (audited, not changed): the multi-word JA prefecture form,
`ProcessRSTAndPrefectureExchange` (JIDX), ARCI, the French department, Cup RF,
the grid parsers (check `ClassifyDomesticQTHRefusal`'s wording for a grid
first), and CQIR's unreadable number. **A dashed IOTA reference is accepted** (#282 item 5, the
agent's reading of the ruling; NY4I did not answer it in terms):
`ReadIOTAReference` drops ONE dash straight after the continent, so
`EU-005`/`EU-5` are `EU-005`.

**EVERY `LoadinLog` FEEDS THE INITIAL-EXCHANGE HISTORY (issue 267 item 3,
2026-11-15).** D7's `IntitialExLoaded` latch let only start-up's load add a
QSO's text, so after Edit QSO, an ADIF import, a network edit or any other
`RescoreLog` the window offered the old text until restart. It is deleted;
`AddIniitialExchange` overwrites, so a reload leaves each call its latest
logged QSO's text. A reload must NOT clear the store first: it does not
re-read INITIAL.EX or the call history file. Residual: a call whose only QSO
was deleted or X-flagged keeps that text until restart. The matrix forgets
the history (`CallsignsList.ClearInitialExchanges`) before its `none` probe,
since its totals reload has filled it. Pinned by
`uTestCallsignsList.Test_ClearInitialExchangesKeepsStationsAndDupes` and a
source pin in `uTestAutomaticXQSO`. (Items 1 and 2 of #267 -- the zone
window's index, a refused zone entry -- were fixed in 33876dfd, above.)

## The sheet also COUNTS each multiplier's workings (issue 12, 2026-11-07)

The bits in `mo` say worked-or-not and are set by the FIRST working only (a
flag is set by `SetMultFlags` only when the multiplier is new). The band map's
red / orange / no `M` needs how many times, so `mo` also holds a dictionary,
`mo.CountWorked` / `mo.WorkedCount`, keyed (kind, multiplier -- case-blind, ten
characters, as `TSortedStringList` compares --, band key, mode key). **Written
ONLY by `LOGDUPE.CountWorkedMultipliers`, from `AddQSOToSheets`** (live, loader
and rescore all reach it, in log order), skipping `ceDupe` and
`ceClearMultSheet`; **emptied by `mo.ClearAllMults`** with the bits. A delete is
a reload (`LoadinLog` / `RescoreLog` -> `DisposeOfMemoryAndZeroTotals`), so there
is no decrement. **The credit chain is ONE function,
`LOGDUPE.MultiplierKindsCredited`** (X-QSO, band, `CreditsWorkedStation`, and per
kind key + `Has*Multiplier` + `CountsAsMultiplier`), lifted out of `SetMultFlags`
so the count and the flags cannot disagree; **the band/mode key is ONE pair,
`MultiplierSheetBand` / `MultiplierSheetMode`** (the `dmbbAllBand` overrides
included), used by `SetMultFlags` and the spot read. The count is WRITTEN like
the bits -- the real band and mode plus the `AllBands`/`Both` cells -- so the
scope is applied only at the read. Their
scope is `Settings.Mult.ByBand`/`ByMode`, which IS the class's answer:
FoundContest writes it from the trait (`cfMultByBand`/`cfMultByMode`,
`ApplyContestTraits`), then `DescribeSession` (`svMultByBand` -- Arizona in
state, ALRS), with an operator's stated MULT BY BAND / MULT BY MODE winning over
the trait. Do not key a count on `ContestIdentity(...).MultByBand` directly: it
misses the DescribeSession and operator layers the bit sheet obeys. Cost: one
`ActiveContest` per non-dupe QSO in `AddQSOToSheets` (loader and rescore
included). Pinned by `uTestSpotCommentMultiplier.Test_Count_*`. **The
remaining-multiplier windows read it too** (issue 357,
`uRemMults.ResolveRemainingMult`, same keys: `MultiplierSheetBand(kind,
MultBand)`, `MultMode`, the domestic key through `DomesticMultiplierCountKey`,
never the AltName) -- a change to the keying is a change to both readers.

## The needs strips are recomputed after a QSO is logged (issue #100, 2026-10-26)

"QSO needs for" / "Mult needs for" are computed from `CallsignsList` and
`mo` by `LOGEDIT.ShowNeedsForCall` -- the needs half of
`ShowStationInformation`, ONE routine; do not copy its body. **`LogContact`
asks it again** after the sheets have the QSO, through
`LOGSUBS2.RefreshNeedsAfterLoggedQSO(call, MyComputer)`, which
does nothing for a peer's QSO. (Its tail-ending parameter went with the
tail-end feature, 2026-11-22, issue 60: `TailEnding` is deleted.) Until then nothing did: the post-log `ShowStationInformation`
in `TryLogContact` met the `StationInformationCall` latch, which D7 e569269f
(4.91.1, 2020) moved to be cleared only AFTER it, so the strips showed the
bands from before the QSO. That dead call is deleted. **Do not move the latch
clear back into `LogContact`** -- that brings the rest of
`ShowStationInformation` back on every logged QSO, which is what the 2020
change stopped. A test of the strips must set `NumberDifferentMults` (LogCfg
counts it at start-up; at 0 the Mult strip is never written). Pinned by
`uTestStatusAndNotice.Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips`.
`LOGSTUFF.ShowQSOStatusCall` is dead (cleared in `LogContact`, read nowhere).

**THE "MULT NEEDS FOR" HEADER IS THE CONTEST'S HINT OF THE REMEMBERED
EXCHANGE, NOT THE QSO'S `DomMultQTH`** (NY4I bench, ARRL SS, 2026-11-04).
`ShowNeedsForCall` reads `CallsignsList.GetIniitialExchange(call)` -- built by
`LOGDUPE.GetInitialExchangeStringFromContestExchange` for the PREFILL, so it
joins every field the field list marks (SS then: `18 UT`) -- and shows
`DomStringParse` of it = the class's `DomesticMultiplierHint`, whose base
answers the text WHOLE. The header read `18 UT` while the QSO's
`DomesticQTH`/`DomMultQTH` and the sheet were `Ut`/`UT` (arrlsect.dom: `Ut =
UT`). `LogContact`'s own `ShowDomesticMultiplierStatus(RXData.DomMultQTH)` is
gated on MULT BY BAND / BY MODE and does not run for SS. Fixed for SS only:
`TContestARRLSSBase.DomesticMultiplierHint` answers `ScanSweepstakesExchange`'s
section. **The prefill text is the contest's when it states one (issue 518,
2026-12-22): `TContestBase.RememberedExchange`, asked first by
`GetInitialExchangeStringFromContestExchange`.** Sweepstakes: `A WCF 92`
(precedence, section, check in two digits), `WCF 92` with no precedence, the
same order from a call history file (Exch1 is the precedence in both published
layouts). The cursor is at the start (`InitialExchangeCursorAtStart`) and
`PrefillJoinsTypedText` drops `InitialExchangeEntry`'s leading blank when the
text begins with a precedence, so 28 typed there is `28A WCF 92`; as
`28 A WCF 92` it would be refused as ambiguous. With no precedence the blank
stays, or `28A` would join the section. TRMASTER's prefill is still `80WCF`.
**A contest may refuse the prefill (2026-12-26):**
`ExchangeMayBePrefilledFromOutside`, `ExchangeMayBePrefilledFromCountryFile` (CTY.DAT)
and `ExchangeMayBePrefilledFromThisLog`, all True in the base and False in the
Makrothen; the Vermont QSO Party answers False to the first only (its 9(A) forbids
address lookups; NY4I: CTY.DAT is acceptable). `InitialExchangeEntry` asks them, so
INITIAL EXCHANGE SOURCE cannot turn a source back on; `DisplayUserInfo` hides the
grid too, and the QTH and section where the exchange carries a QTH.
Other contests whose remembered text carries a field before the QTH (NAQP's
`TOM CA`, by reading) and the alias-vs-multiplier gap (`WF` filed as `WcF`)
are issue 207. Pinned by
`uTestStatusAndNotice.Test_TheSweepstakesMultHeaderNamesTheSection` and
`uTestExchangeWordOrder.Test_SweepstakesMultiplierHintIsTheSection`.

**ISSUE 207 (2026-11-05): FOR A `UsesDomesticFile` CONTEST THE HINT IS MAPPED
TO THE MULTIPLIER KEY** -- `LOGDUPE.DomesticMultiplierOfRememberedExchange`:
the whole hint through the table (`DomesticKeyOfQTH`), else the LAST word that
maps (the QTH follows every other field the remembered text can lead with, so
NAQP `DE CA` is CA), else the hint unchanged (YOTA's age IS its multiplier).
A contest with no domestic file keeps its own hint. Measured first, through a
temporary matrix section, never frozen: 58 contests had a header that was not
the multiplier; the rule fixed 851 rows, broke none, met no two-word tie. ONE
routine for the header (`LOGSTUFF.DomStringParse`) AND the spot section hint
(`LOGEDIT.DomesticKeyKnownForCall`, issue 83): **never map the key a second
time** -- a key is not always its own alias (michigan_cty.dom `Presq = PRES`,
georgia_cty.dom `Ga`, iaruhq.dom `sara`). `DomStringParse` answers the key AS
THE LIST SPELLS IT (`Ut`, `WcF`) -- the strip's lookup; the header upper-cases
it for display in `ShowDomesticMultiplierStatus` (that also upper-cases
LogContact's MULT-BY-BAND call). An empty hint now shows the CALL's status
(`ShowMultiplierStatus`), not the last header. Not fixed: aliases over ten
characters or with a blank (#208), ALL JA's NUL
precedence in the prefill (#210), RF Championship / Minnesota DX remembering no
QTH (#211). Standing test: `uTestStatusAndNotice.
Test_TheMultHeaderIsTheMultiplierInEveryDomesticFileContest` (every registered
domestic-file contest, every alias of its top file, a QSO with every non-QTH
field filled, the header and the lookup) and `Test_TheMultHeaderPinsOfIssue207`;
the spot pin is `uTestSpotCommentMultiplier.Test_Hint_OurOwnKnowledgeOverrulesTheComment`.
**THE HEADER'S GATE IS THE CONTEST'S, NOT A LENGTH (issue 209, NY4I
2026-11-05):** `ShowDomesticMultiplierStatus` asks
`ContestIsValidDomesticMultiplier(ActiveContest(Contest), text)` =
`TContestBase.IsValidDomesticMultiplier` (base: non-empty; two characters or
more where `HasGridSquareMultiplier`/`HasGridFieldMultiplier` -- the old
answer for WSJT-X's `AnsiLeftStr(grid, 2)`). D7's `length < 2` (Gavin 2016,
`6961582d`, no reason; the WLI code had none) hid SP DX's and King of Spain's
one-letter provinces. No class overrides it; do not bring a length test back.
**A MULTIPLIER COMPUTED FROM THE CALL REACHES THE STRIP THROUGH THE CLASS'S
`DomesticMultiplierFromCall`, NOT THE HEADER GATE** (NY4I 2026-11-05, measured
the same day): a contest that remembers no exchange text (RST + number) gets
`ShowMultiplierStatus(call)` -- the header NAMES THE CALL, as CQ WW's does --
and `GetMultArray` asks the class for the key. MWC answered '' until then, so
its strip was empty for every call; it now answers its scoring letter (eight
classes answer it: Russian DX, RF Championship x2, Ural Cup, RDA, YO DX, MWC,
and Minnesota -- its one `DX` key for an in-state entrant's DX call, #211,
from the same private predicate its scoring asks).
LogContact's `RXData.DomesticQTH <> ''` gate and `logsubs2`'s
`length(WindowString) < 2` were NOT changed. **IARU HF and WRTC take any
received text as their HQ multiplier**, so a remembered zone alone (`8 ` -- the
builder appends `' ' + QTH` even when the QTH is empty) hinted as an HQ; their
`DomesticMultiplierHint` answers '' for it now (`uDomesticKey.IsZoneNumberOnly`;
NY4I: the ITU zone comes from the call, as in CQ WW), so the header names the
call. **A PRIOR CONTACT'S ZONE TRUMPS THE CALL'S (#213, built 2026-11-05):**
`GetMultArray` asks `CallsignsList.GetLoggedZone(call)` -- the zone of the most
recently LOGGED QSO with that call, written by `LOGEDIT.AddQSOToDupeSheets`
(live, loader and rescore, each in log order; only QSOs on the current dupe
sheet; cleared by `ClearDupes`) -- before `ctyGetCQZone`/`ctyGetITUZone`. The
strip, the call-window MULT flag and the spot hint all reach it through
`GetMultArray`; do not read the CTY zone beside it. **A REMEMBERED TEXT THE
DOMESTIC FILE MAPS NOTHING IN IS EMPTIED (#209 option 1, NY4I 2026-11-05):**
`DomesticMultiplierOfRememberedExchange` blanks the hint, so the header names
the call, unless `TContestBase.UnmappedHintIsTheMultiplier` (base False) says
the field IS the multiplier -- YOTA alone (its age; `YOTA.dom`'s lines have no
`=`, so its table maps nothing). SRR-JR is NOT included: its multiplier is the
oblast (`russian.dom`), its scoring never counts the age. Measured: 29 contests'
headers move from a bare field to the call. A header test needs the session's
table loaded -- the SS header test had none and passed only on the old rule.
**`mo.dom` is deleted (#208)**: no contest, `.dom` INCLUDE or D7 row named it.
**A `.dom` line `QTH > MULT = aliases` gives DomesticQTH `QTH` and multiplier
`MULT`** (florida.dom `Alc > Fl = ALC`: each county counts as Florida) -- a
probe that takes the left side as the key miscounts every such line.

**Corpus baselines (#206, 2026-11-05).** A re-freeze of `rescored.*` needs a WRITTEN reason per set in
`tr4w/test/corpus/REFREEZE_NOTES.md`; an unexplained difference is a possible scoring regression and stays
red. **Headless runs (`/RESCORE`, `/EXPORT`) read only the `settings` section of the settings file, never
the legacy `commands` bucket**, so station facts in a fixture (grid, state, zone, name) must sit in
`settings` -- and each one changes an export (State -> IARU `59 FL`, Zone -> IARU points, Name -> General
`59 TOM`), so the fixture states only the grid. The 12-vs-16 IARU claimed score was a stated MY ZONE (a CQ
zone) compared against ITU zones, not CTY.DAT.

**A rover's Cabrillo can be one file per activation (issues 133/87, step F,
2026-11-19)** -- `TContestBase.SplitsCabrilloByActivation`, Hawaii only; the
split is in `PostUnit.CreateCabrilloFile` (file-formats.md). EVERY file's
CLAIMED-SCORE is the WHOLE log's (NY4I: "the activations are ALL PART OF THE
SAME SCORE"): `ClaimedScore` is read ONCE and handed to
`tGenerateSummaryPortionOfCabrilloFile`, which no longer reads it itself.
There is no per-activation score anywhere; do not add one.

**THE WAE QTC RULES ARE `src/uQTCSeries.pas` (2026-11-26), and nothing else
writes them.** A series is logged `<series>/<QTCs transferred>` -- a book
offered 10 and stopped after 6 is `n/6`, on every row and so in Cabrillo
(rules section 7 overrides D7, which logged the offered count); the receive
side logs `<group>/<lines received>` and QSLs the same text. A QTC record
counts (points, quota, Cabrillo, summary, a peer's row) only through
`QTCRecordCounts` (not deleted); the series number is `QTCSeriesHighWater`,
the highest rkQTCS ever logged, DELETED ROWS INCLUDED, so a number announced
on the air is never reused. Which QSOs a book offers is
`QSOMayBeReportedInQTC` (contact, not dupe, not `StoredQSOIsXQSO`, points >
0 -- a WAE CW/SSB QSO is 0 only on 160 m or same side --, not already sent,
not the receiver by BASE call); serial 000 is still offered (open question).
The per-pair quota keys on `QTCQuotaKey` = `RootCall` (EA8/DL1AA is DL1AA)
in Increment / NumberQTCsThisStation / Decrement. **A series is ONE
transaction:** `uLogStore.LogStoreAppendQTCSeries` = the live append
(`AppendLiveRecords`) with a `TBatchStep` run before `AppendBatch`'s commit
that marks the reported QSOs; quota, numbering, record count, network and
marks move only after it, and a refusal keeps the window
(`QTCSeriesSavePending`: Next/Stop save again without re-asking). The windows
cannot delete a QTC row (Edit QSO and Alt-Y refuse non-QSO rows, as in D7); a
deleted one arrives only from a peer, the server or an import. Pinned by
`uTestWAEQTC` (including real Cabrillo `QTC:` lines).

**"NO CREDIT FOR RUSSIA AND BELARUS" IS `CreditsWorkedStation` (SAC 2026-12-04,
UBA 2026-12-20):** 0 points, no multiplier, an automatic X-QSO. A new sponsor with
that rule asks `uCallSignRoutines.RussiaOrBelarusCountry` (CTY.DAT ids UA, UA2,
UA9, R1FJ, EU) and also refuses those countries in its `DXMultiplierKey` and
`ListsRemainingDXCountry` -- the hint and the remaining list do not ask
`CreditsWorkedStation`. CTY.DAT ids are not all upper case (`SV/a`): a country
list compares case-blind. `RunsInMode` is an ADIF-import identity question, never
the scoring mode rule (`UsesMode`).

**ERMAK IS DELETED, FLAG AND ALL (issue 74, closed as not planned, 2026-11-22).**
`cfErmakSpecification` is out of `TContestFlags` and every class's `GetFlags`; the
`ErmakSpecification` global, the ERMAK menu caption and the `ERMAKREPORT` header
store switch (`uCbrSum`, the summary window) went with it, so every station writes
the one `CABRILLOSECTION` header (file-formats.md). No matrix or corpus byte moved:
the switch was set only in `CreateMainWindow`. If a Russian sponsor needs a
category or overlay value, its class states it (`CabrilloOverlayCategories`).

## Coordinate with

`contest-factory` (behaviour is migrating there — check which side you are on) ·
`file-formats` (Cabrillo/ADIF are your output) · `log-database` (QSOs land in
SQLite) · `multi-op-network` (dupes and mults cross the network).

## The exchange of a logged contact is read again by the contest's parser (issue 580, 2026-12-27)

Edit QSO shows the exchange as copied and corrects the contact FROM it. `LOGSTUFF.ReadLoggedExchange` runs the
same reading as typed entry (`ReadExchangeText`), with the contact's own band and mode, and moves nothing of the
entry in progress. `uEditedExchange` has no parsing rules: it reads the old text and the new one onto blank
records and changes only what the two readings tell differently.

- **The newest correction wins (NY4I, 2026-12-27).** A new value typed in the exchange replaces the contact's,
  even one corrected by hand. A word taken out clears only the value it gave; one corrected by hand since stays.
- A report the text does not hold reads as 0 (`ReadLoggedExchange` sets `DefaultRST` to 0), so the parser says
  what was copied. Do not search the text for it: `559/549` and `579,US-0663` are reports too.
- `WriteQSOFromEditForm` is the save without the redraw; it takes the exchange before the copy that a refused
  save puts back. `uTestLogStore` drives it on a real log.

- Refused text changes nothing; the reason is shown and Save says it. So does a text that names more places than
  the old one (a county line is several contacts).
- A box is gray when the text gives the value it holds. A value that disagrees with the text stays editable.
- Points are computed after every box is read, on one scratch copy.
- A contact of another contest than the open one is not read: the domestic list is the session's.
- A new received field goes into `TExchangeField`, `FieldText` and `CopyField`. Pins: `uTestEditedExchange`.
