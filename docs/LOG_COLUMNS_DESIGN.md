# Log grid columns: each contest states its own

Status (2026-12-15): **phase A built and run. Phase B0, the infrastructure,
is built (edit only, not yet run).** In B0 the base has no answer, and the
per-contest statements (B1) are being added. Until B1 is done, every contest
that states nothing raises:
- at start-up, in `SetColumnsWidth`, which runs before the `/EXPORT` and
  `/MATRIX` halts;
- in the New Contest dialog.

The ruling is that a contest stating nothing fails rather than inherits an
answer. The final API is under [Phase B0](#phase-b0-built-the-api-every-contest-states-to).

## The ruling

NY4I, 2026-12-15:

> "there are no defaults in the log grid except callsign and whatever the domestic
> multiplier is. That is something that should be explicitly stated or we get default
> cases like this."

The case: WRT showed a `Px` column holding the worked call. WRT's multiplier is the
call, keyed on the PREFIX sheet (`PrefixMultiplierKey` returns the callsign), so
`DoingPrefixMults` was True and the grid derived a prefix column nobody asked for.
The stopgap that same day was `TContestBase.ShowsPrefixColumn` (base True; WRT, CWOps
and CW Open False). The ruling asks for more: **every contest states its columns, the
base has no default, and a contest that states none fails a registry-walk test.**

## The machinery before phase B0 (history: the derivation it replaced)

`LogColumnsType` (`src/VC.pas`) had 27 members then (more since: count them there). `ColumnsArray` (VC.pas) holds each one's
heading, width, alignment, `Enable` and `pos`. `uLogGrid.TLogGrid.BuildColumns` shows
exactly the columns with `Enable` set, in enum order. `MainUnit.SetColumnsWidth` writes
`Enable` and numbers `pos`.

There is one caller: `uProgramMain`, at start-up, on the line after
`ExchangeInformation := ContestReceivedExchangeFields(ActiveContest(Contest))`. A peer's
run-time `CONTEST` line does not re-run it (plan F19, as for the field list).

What decides each column:

| column | `Enable` comes from | depends on |
|---|---|---|
| BAND, DATE, UTC, QSS, CALLSIGN, PTS, M, ID, $, D, FREQ, OP | VC's initialiser (`True`); nothing writes them | nothing |
| QTC | `Settings.Qtc.Enable` | the operator's preference |
| QSR | field list `.QSONumber` | contest (station for some) |
| DX | `HasDXMultiplier` (`DoingDXMults`) | contest and station |
| ZN | field list `.Zone` (the zone FIELD, not the zone multiplier) | contest (station for some) |
| PX | `HasPrefixMultiplier and ShowsPrefixColumn` | contest and station |
| PRE | field list `.Precedence and .Check` (`ExchangeFieldsShowPrecedenceColumn`) | contest |
| CK | field list `.Check` | contest |
| NAME | field list `.Name` | contest (station for some) |
| CL. | field list `.ClassEI` | contest |
| QTH | field list `.QTH` | contest (station for some) |
| AGE | field list `.Age` | contest |
| CH. | field list `.Chapter` | contest |
| PWR | field list `.Power`, when `PowerFieldIsFOCNumber` is False | contest |
| FOC# | field list `.Power`, when `PowerFieldIsFOCNumber` is True (FOC Marathon) | contest |
| KIDS | field list `.Kids` | contest |
| REG, MEM# | added after the derivation (2026-12-16, issue 486 on 2026-12-20). Not derived: stated only, REG by ARRL-10; MEM# (`TenTenNum`, the received member number) by CWOPS, FOC MARATHON, MCD-QSO-PARTY and TEN TEN | contest |
| RSTS, RSTR, STATE | added after the derivation (issue 506, 2026-12-22). Not derived: stated only, by POTA. RSTS/RSTR are `RSTSent`/`RSTReceived` right after CALLSIGN; STATE is `DomesticQTH` right before QTH (headed Park in POTA). Blank for a 0 report or an empty state | contest |

The field list is `TContestBase.ReceivedExchangeFields`, which every class states by
calling a `uExchangeFields` helper. It is also the class's ADIF export (design 8.2w), so
using it for the grid couples two questions that phase B separates.

**There is no domestic-multiplier column.** `logColDomMult` is commented out in
`SetColumnsWidth` and absent from the enum. The QTH column carries the domestic
multiplier, and the row fill (`MainUnit`, the `logColQTH` arm) writes `DomesticQTH` or
`QTHString` depending on `DoingDomesticMults` and `LITERAL DOMESTIC QTH`.

## Phase A (this change): no behaviour change on screen

- `VC.TLogColumnSet = set of LogColumnsType`, and `VC.LOG_COLUMNS_ALWAYS_SHOWN`: the 12
  columns VC's initialiser enables and nothing writes.
- `TContestBase.ComputedLogColumns: TLogColumnSet` (public, not virtual), with the nil-safe
  `ContestComputedLogColumns(aContest)`. It is `SetColumnsWidth`'s old body, asking the
  object instead of the globals. It never contains QTC. nil (no contest) gives
  `LOG_COLUMNS_ALWAYS_SHOWN`, which is what the old body gave it.
- `MainUnit.SetColumnsWidth` asks `ContestComputedLogColumns(ActiveContest(Contest))`.
  - It writes `Enable` for the 14 columns it always wrote (its `CONTEST_DECIDED_COLUMNS`),
    then QTC from the setting.
  - It leaves the 12 fixed columns to VC.
  - `pos` numbering is untouched.
- `test/unit/uTestLogColumnsDump.pas` walks every registered contest at 19 roster stations.
  It writes `tr4w/test/unit/log-columns-today.txt`: one line per contest, or one line per
  distinct set, labelled with the calls that give it, plus a summary line. It asserts only:
  - every contest answers;
  - CALLSIGN is always in the set and QTC never is;
  - the file was written.

Why the new path matches the old one, by reading:

1. `ExchangeInformation` was assigned from the same object on the line before the only call.
2. `DoingPrefixMults` and `DoingDXMults` are `ContestHasPrefixMultiplier` /
   `ContestHasDXMultiplier` of `ActiveContest(Contest)`.
3. `ShowsPrefixColumn` and `PowerFieldIsFOCNumber` were asked of `ContestIdentity`. Every
   override of each (WRT, CWOps, CW Open; FOC Marathon) returns a constant, so the
   stationed object gives the same answer.
4. PWR and FOC# are now both written. Before, the one not named kept VC's `False`; the set
   leaves it out, so it is still `False`.

## What the answer depends on

The inputs are:

- the class;
- its `Station` (`TStationContext`), through `ReceivedExchangeFields`, `HasPrefixMultiplier`
  and `HasDXMultiplier`.

`ShowsPrefixColumn` and `PowerFieldIsFOCNumber` are constants.

**Station-dependent.** These read `MyCountry` / `MyContinent` / `MyCall` / `InHostState`
(and possibly `ContestName`) through private predicates such as `CountsDXMultiplier`,
`IsJapaneseEntrant`, `IsDutchEntrant` and `CountsRDADistricts`. Examples read in code:

- the field list of ARRL 160, the ARRL DX pair, JIDX, PACC, and several parties in and out
  of state (Arizona, California, Wisconsin, Texas, Tennessee, New England, the 7QP, the
  Salmon Run);
- `HasDXMultiplier` of ALRS and others;
- `HasPrefixMultiplier` of UBA, SAC, WAEDC, YB DX and others (see `uTestPrefixMultiplierKey`).

`InHostState` is a session fact: FCONTEST decides it from the resolved MY STATE.
`CurrentStation` copies it, with `Settings.Contest.Name`, into the station context. So the
answer is "per station", and the station includes those two session facts. They are carried
in the `TStationContext` the object holds; no hidden global is read.

**Not dependent on the session otherwise.** A search of `src/contestFactory` for
`Settings.` and `ContestSession.` (2026-12-15) found only comments outside `uContestBase`
and `uContestFactory`, and only comments in `uContestBase`.

The search did not trace every private predicate those overrides call into other units. The
dump's station roster is a sample: a station rule no roster call reaches is not seen.

**QTC.** `Settings.Qtc.Enable` is the operator's preference, not a contest fact, so it is
left out of the contest's set. `SetColumnsWidth` applies it on its own line. Note that
`OffersQTCs` (the WAE QTC menu) exists on the contest and is not consulted. Whether QTC should
be "the operator's QTC ENABLE and the contest offers QTCs" is a question for NY4I.

## Numbers

`ls tr4w/src/contestFactory` lists 233 entries, 226 named `uContest*`. That includes the
base, registry, factory, family bases and helpers, so it is not the contest count. The
registered-contest count, the number whose columns vary by station, and the number of
distinct column sets are on the summary line of `log-columns-today.txt` after the caller's
run. They are not stated here, because they would drift.

## Phase B0 (built): the API every contest states to

NY4I's rulings of 2026-12-15:

- **Log columns.** *"there are no defaults in the log grid except callsign and
  whatever the domestic multiplier is. That should be explicitly stated or we
  get default cases."*
- **CATEGORY-MODE.** *"fix the cause ... if not a dedicated mode, then blank is
  ok (or mixed)."*

Both are stated by every contest, and **the base has no answer for either.**

```pascal
(* uContestBase, TContestBase, public *)
function LogColumns: TLogColumnSet; virtual;            (* asked of ActiveContest, at the station *)
function DefaultCategoryMode: tCategoryMode; virtual;   (* an identity fact *)

(* uContestNotStated -- a leaf unit, so uContestBase's interface needs no SysUtils *)
EContestNotStated = class(Exception);   (* what the base raises for both *)

(* VC *)
TLogColumnSet = set of LogColumnsType;
LOG_COLUMNS_ALWAYS_SHOWN: TLogColumnSet;   (* the twelve fixed columns, CALLSIGN among them *)

(* nil-safe; nil (no contest) is not a contest *)
function ContestLogColumns(aContest: TContestBase): TLogColumnSet;            (* nil -> LOG_COLUMNS_ALWAYS_SHOWN *)
function ContestDefaultCategoryMode(aContest: TContestBase): tCategoryMode;   (* nil -> cmUNSET *)
```

**What the base raises.** For both, it raises
`EContestNotStated('<ClassName> states no log columns -- see docs/ADDING_A_CONTEST.md')`
(or "...no category mode..."). A raising base was chosen over `abstract`:
- FPC lets a class with an abstract method be instantiated with only a
  warning, and the registry creates an identity object for every contest;
- an `EAbstractError` names no contest.

**The convention for log columns** (answering question 1 below):
- The statement is the FULL set the contest shows, written as
  `LOG_COLUMNS_ALWAYS_SHOWN + [...]`.
- NY4I wants contests to state everything. Writing the twelve fixed names in
  every contest would be noise, so the constant names them once, and a contest
  that unions it has stated them.
- `SetColumnsWidth` still writes only the fourteen columns outside the
  constant (its `CONTEST_DECIDED_COLUMNS`). So every statement must hold all of
  the constant; that is pinned.
- QTC is never in a set. It is the operator's QTC ENABLE, which answers
  question 3 for now. Also pinned.
- A contest that shows a fixed column conditionally would need
  `SetColumnsWidth` to write all twenty-six. That is a later change, if NY4I
  wants it.
- **The one exception is Pts (2026-12-22).** NY4I, of POTA: *"POTA does not
  have points so we need a contest class option to not show points."* The
  statement is `TContestBase.HasQSOPoints` (base True, a documented default;
  POTA False). `ContestLogColumns` -- the one place the shown set is composed --
  takes `logColPoints` out when it is False, so no contest restates the
  constant to drop it. `SetColumnsWidth` writes Pts both ways, and the row
  builder writes its cell only when it is enabled (a disabled column's `pos`
  is stale). `uTestPOTALogColumns.Test_OnlyPOTAHasNoQSOPoints` walks the
  registry: POTA alone answers False, and Pts is shown exactly where it is
  True. It is a display statement only: POTA still scores 1 a contact.

**Station-dependent sets.** A contest whose columns vary by station decides
from its own `Station`, with the private predicate its other answers already
use (`CountsDXMultiplier`, `IsJapaneseEntrant`, ...). The dump of 2026-12-15
found 43 contests that vary at the roster stations; that number is a
measurement, not a contract.

**`DefaultCategoryMode`.**
- A contest of one sponsor mode states `cmCW`, `cmSSB`, `cmFM`, `cmRTTY` or
  `cmDIGITAL`.
- A contest of several modes states `cmUNSET` (the blank item) or `cmMIXED`.
  Both are deliberate.
- The UsesMode derivation is deleted. Its flaw was the cause NY4I named: a
  one-mode contest that states no modes got the blank.

**Consumers.**
- `MainUnit.SetColumnsWidth` asks `ContestLogColumns(ActiveContest(Contest))`.
- `uNewContest.ApplyContestChoice` gives `cmUNSET` when NO contest is chosen.
  Otherwise it asks `ContestIdentity(SelectedContest).DefaultCategoryMode` and
  lets a raise through.

**Deleted:**
- `ComputedLogColumns` and `ContestComputedLogColumns`;
- the stopgap `ShowsPrefixColumn`, with its base getter, the WRT, CWOps and CW
  Open overrides, and the two `uTestContestWRT` pins;
- the base's UsesMode derivation.

The two derivations survive ONLY as test references,
`uTestLogColumnsDump.DerivedLogColumns` / `DerivedCategoryMode`. The dump
still writes `tr4w/test/unit/log-columns-today.txt` from them:
- It is the fixture's one-time seed.
- For a contest that already states its mode, it writes the statement.
- With the stopgap gone, it shows PX again for WRT, CWOPS and CWOPEN. Those
  three are the ruled deviations, edited into the fixture by hand.

**The gate: `test/unit/uTestLogColumnsStated`.**
- **(a) The worklist.** A registry walk over every contest. Columns are asked
  at the dump's 19 roster stations and the mode of the identity. It fails with
  ONE line per fact naming every contest that states nothing.
- **(b) The invariants.** Every shown set (through `ContestLogColumns`) holds
  all of `LOG_COLUMNS_ALWAYS_SHOWN` but Pts (CALLSIGN among them) and never QTC. nil answers
  the fixed twelve and `cmUNSET`. The base raises for both.
- **(c) The exhaustive pin.** Each contest's lines are compared with
  `tr4w/test/unit/fixtures/log-columns-stated.txt`, in the dump's format:
  - `<ID>: <columns>`, or one `<ID> @<calls>: <columns>` line per distinct
    set;
  - `MODE <ID>: cm<X>`;
  - `(no contest): ...`;
  - `#` lines are reasons and are ignored.

  A missing fixture fails loudly, naming the seed. A contest stating nothing
  is left to (a). It writes `log-columns-stated-actual.txt` beside the exe,
  for diagnosis. Never copy that file over the fixture: the fixture is the
  reviewed list, and a deviation is edited in by hand under a `#` reason line
  (the `uTestContestKindPin` rule).

`uTestDefaultCategoryMode` keeps three things:
- the WRT screenshot pin;
- nil gives the blank;
- "a stated single mode is one the contest credits".

Its per-contest value pins are replaced by the fixture's MODE lines.

**B1 (next):** each contest states both. Three agents divide the contest
units, and the fixture is seeded and reviewed.

## Phase B: the original plan (B0 above replaced steps 1, 3 and 4)

1. **The statement.**
   - Add `function GetLogColumns: TLogColumnSet; virtual;` on `TContestBase`. The base RAISES
     an `Exception` naming the contest (`ContestId(Contest)` and `ClassName`): "states no log
     columns". It does not return a default.
   - Add the public property `LogColumns` and the nil-safe `ContestLogColumns`.
   - A raising base was preferred over an `abstract` method. FPC lets an abstract class be
     instantiated with only a warning, the identity objects are created for every contest,
     and an `EAbstractError` names no contest.
   - The registry walk below is the gate. The raise only makes a missed override loud
     instead of silent.
2. **Generated, then owned.** Generate one override per leaf class mechanically from
   `log-columns-today.txt`.
   - Each class states its set by name (`[logColQSR, logColQTH, ...]`, the always-shown 12
     included by name, or through one named constant if NY4I keeps them unconditional).
   - A contest whose set varies by station states it with the station test its other answers
     already use, for example `if CountsDXMultiplier then`. That is the same predicate, so
     the answers cannot disagree.
   - Family bases may state it for their family (CQ WW, ARRL DX, ARRL SS, CQ WPX,
     NRAU-Baltic). The state-party base should NOT: parties differ.
3. **The pin, before the derivation goes.**
   - Add `uTestLogColumns`. For every registered contest at every roster station, assert
     `LogColumns = ComputedLogColumns`. That proves the generated statements exact.
   - Then freeze the literal sets per contest as an exhaustive pin (the `uTestContestKindPin`
     rule: never regenerate to clear a failure).
   - Add `Test_EveryContestStatesItsLogColumns`, which uses `ClassStatesItself` (or
     `ClassOverridesTheBase` for a family statement) and fails a contest that states none.
4. **The switch.**
   - `SetColumnsWidth` reads `ContestLogColumns(ActiveContest(Contest))` only, plus QTC from
     the setting.
   - Then delete `ComputedLogColumns`, `ContestComputedLogColumns`, `ShowsPrefixColumn`
     (with its three overrides and the `uTestContestWRT` pins against it: the
     `CheckFalse(identity.ShowsPrefixColumn ...)` and the NAQSORTTY `CheckTrue`) and the dump
     test.
   - `CONTEST_DECIDED_COLUMNS` and `LOG_COLUMNS_ALWAYS_SHOWN` go, or shrink to CALLSIGN,
     per NY4I's answer below.
   - Then change WRT/CWOps/CW Open's statements to drop PX. That is the ruling's fix, and the
     one deliberate change. Phase B's generation keeps today's answer, so this is its own
     commit.
5. **Docs, in the same commit as the virtual.**
   - `docs/ADDING_A_CONTEST.md`: A3 gains `GetLogColumns` as a required override, B2 gains
     the reference.
   - `.claude/agents/contest-factory.md` gains the rule.
   - `docs/CONTEST_RULES_OUTSIDE_FACTORY.md` is regenerated if its scanner counts
     `SetColumnsWidth`.

## Questions for NY4I (phase B cannot finish without them)

1. The ruling names callsign and the domestic multiplier as the only defaults, but 12 columns
   are unconditional today: band, date, time, sent serial, points, total mults, computer id,
   S&P, dupe, frequency, operator. Do contests state those too (so a contest could drop QSS
   or ID), or do they stay fixed beside the callsign?
2. "Whatever the domestic multiplier is": there is no domestic-multiplier column. The QTH
   column carries it. Should the QTH column be the default only where
   `HasDomesticMultiplier`, and stated otherwise?
3. QTC: the operator's setting alone, or the setting and the contest's `OffersQTCs`?

## Things noticed while reading, not changed

- **The QTC row fill does not check `Enable`.** For a QTC record (`rkQTCR`/`rkQTCS`) it writes
  into `ColumnsArray[logColQTC].pos`, whatever `Enable` says. With QTC ENABLE off, that `pos`
  is its VC initial 0, the BAND column's position. This only matters if QTC records exist in a
  log whose QTC column is off.
- **"Shown" and "filled" are separate.** The row fill adds conditions of its own: QSR only
  when the number is not -1, ZN only when non-empty, PWR only when non-empty, and the QTH
  text chosen by `DoingDomesticMults` and `LITERAL DOMESTIC QTH`. Phase B states which
  columns are SHOWN. It does not touch the fill.
- **The ZN heading follows the zone FIELD, not the zone multiplier.** A contest that counts
  zones without a zone field would show none.
