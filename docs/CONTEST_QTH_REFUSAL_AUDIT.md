# Contest invalid-value refusal audit (issue #467)

**Status: the R / A / G / S tables below were DERIVED BY READING THE CODE (2026-12-15) and are NOT updated from the runs. The RUN RESULTS at the end are measured: the first run used generic templates, the second builds each exchange from the contest's declared received fields. Wording: this audit says "value" (a section, state, county, grid or park), never "QTH" -- NY4I, 2026-12-15.**
`tr4w/test/unit/uTestInvalidQTHRefused.pas` was written from a read of the code, then run twice; the
run results at the end are what confirm or correct the tables below: each
driven contest prints one `[#467]` console line with its outcome.

## What the test does

For every registered contest whose `ExchangeCarriesDomesticQTH` is True (at
the registry identity's station), through the real engine
(`MainUnit.ParametersOkay`):

1. The session as FoundContest sets it up: the domestic countries the
   contest's own `DescribeSession` states, its own `DomesticFileName` (+
   `.dom`) loaded through `uTestShippedDom`, via `uTestEngineEntry.SetUpSession`.
2. A call `ZoneCont.DomesticCountryCall` calls domestic (the first stated
   country id + `1ABC`, or + `ABC` after a digit).
3. A band and mode the contest uses (CW, then Phone, then Digital; 20, 40,
   80, 15, 10, 160 m).
4. The shape: the first of eleven templates (`TOM %Q`, `%R %Q`,
   `%R 12 %Q`, `12 %Q`, `12 TOM %Q`, `123 A 72 %Q`, `2A %Q`, `2O %Q`,
   `%R 5 %Q`, `%R TOM %Q`, and last a lone `%Q`) that the engine ACCEPTS with a VALID value and where that value
   landed in the record. Valid values are aliases of the contest's top `.dom`
   (up to 25 the loaded table knows); `FL`/`CT`/`ON` without a file.
5. The same template with an invalid value the table does not hold (`XQZ`).

**Per-contest samples (2026-12-16, `CONTEST_SAMPLES` in the test).** Six of the seven contests that were UNBUILT
on 2026-12-15 (the seventh, RDAC, has its domestic file since 2026-12-16) are measured with the session their rules give, not the generic one. The sample sets up the
session only; it does not change the contest:

| contest | entrant (MY COUNTRY) | domestic countries | file | call | valid values | rule |
| --- | --- | --- | --- | --- | --- | --- |
| ARRL-DX-CW, ARRL-DX-SSB | DL (a DX entrant) | stated (K, VE) | `s48p14dc.dom` | K1ABC | CT, ON | 4.2.1: W/VE send RST + state or province. A W/VE entrant receives RST + power, which is no location value |
| NEWEQP | K (no MY STATE: outside New England) | stated | `neqso.dom` | K1ABC | the file's | DescribeSession loads NEQSO for an entrant outside New England; `DomesticFileName` is empty |
| RSGB-IOTA | K | none | none | G4ABC | EU005, EU115 | RST + serial + IOTA reference (shape only) |
| TOEC | K | none | none | K1ABC | FN42, JO65 | RST + four-character grid; the multiplier is the field (shape only) |
| VAQP | K (out of state) | K, VE, KH6, KL | `va_cty.dom` | K1ABC | the file's | the QSO-party head of FoundContest adds these countries; DescribeSession states none, so K1ABC was DX and its country was stored instead of the county |

Two of these check only the SHAPE of the value, not a list: RSGB-IOTA and TOEC. For TOEC the shape
is enough, since every well-formed four-character grid (AA00 to RR99) exists. For RSGB-IOTA it is
not. RDAC was the seventh sample and the third shape until 2026-12-16 (NY4I), when `rda.dom` -- the
award's 2784 valid districts -- became its domestic file: its
values are looked up there now, and the generic set-up draws them from the file. The `XQZ` row cannot show whether a well-formed value that does not exist (`ZZ99`, `EU999`) is accepted.
Reading the code, it is.

Outcome: REFUSED; ACCEPTED (only when the invalid word landed in
`QTHString`); or UNBUILT (no shape accepted a valid value, no usable
band/mode, the session could not be set up, the invalid word was taken as
something else, or a call raised -- one raise never aborts the run). A
contest that states no domestic country is driven with `K1ABC` and its line
says so: that is WRT's old gap. Each ACCEPTED line prints `checks=` --
`ContestChecksQTHAgainstDomesticFile`; `checks=False` is the expected GAP
shape. The `[#467]` lines also carry each contest's id.

## Classification (pinned in `PINNED_CONTESTS`, keyed by class name)

| verdict | meaning | asserted |
| --- | --- | --- |
| R | must refuse | REFUSED, else fail |
| A | accepts by design | fails only when it now REFUSES ("move its entry") |
| G | gap, ruling needed (#467) | fails only when it now REFUSES |
| S | not determined by reading | driven and printed, not asserted |

A selected contest with no entry fails (a new contest must be classified);
an entry naming no registered class fails (the list cannot go stale).

### R -- refuses (8)

Each is backed by an existing real-engine test of the same parser.

| class | reason |
| --- | --- |
| TContestWRT | checks naqp.dom since 2026-12-15; `TED XX` refused (uTestContestWRT) |
| TContestNAQPCW, TContestNAQPSSB, TContestNAQPRTTY | WRT's parser, and they count the state from the file |
| TContestARRLSSCW, TContestARRLSSSSB | unknown section refused (uTestExchangeWordOrder); the shape is `123 A 72 <sec>` -- a two-digit serial would be refused as ambiguous |
| TContestARRLFieldDay, TContestWinterFieldDay | "Invalid ARRL Section" (uTestFieldDaySectionRefusal) |

### A -- accepts by design (1)

| class | reason |
| --- | --- |
| TContestCWOps | name + member number OR state/country; `DomesticFileName` is `''`, so nothing to check against (same shape WRT had before its fix) |

### G -- gaps needing a ruling (0)

None could be shown by reading. The run results at the end list the contests that
accepted the invalid value; each is either A (with a reason) or G.

### S -- not determined by reading (106)

TContestALRSUA1DZCup, TContestARIDX, TContestARRL10, TContestARRL160,
TContestARRLDXCW, TContestARRLDXPhone, TContestARRLRTTYRoundup,
TContestAlabamaQP, TContestArizonaQP, TContestArkansasQP,
TContestArktikaSpring, TContestAtlanticCanadaQP, TContestBritishColumbiaQP,
TContestCIS, TContestCQ160CW, TContestCQ160SSB, TContestCQIR,
TContestCQWWRTTY, TContestCaliforniaQP, TContestCanadaDay,
TContestCanadaWinter, TContestCanadianPrairiesQP, TContestColoradoQP,
TContestCroatian, TContestDARC10M, TContestDARCXmas, TContestDelawareQP,
TContestEUDX, TContestFloridaQP, TContestGagarinCup, TContestGeorgiaQP,
TContestHADX, TContestHawaiiQP, TContestHelvetia, TContestIN7QPNE,
TContestIRTS, TContestIdahoQP, TContestIllinoisQP, TContestIndianaQP,
TContestInternetSprint, TContestIowaQP, TContestKCJ, TContestKansasQP,
TContestKentuckyQP, TContestKingOfSpainCW, TContestKingOfSpainSSB,
TContestLABRE, TContestLZDX, TContestLocustQP, TContestLouisianaQP,
TContestMichiganQP, TContestMinnesotaQP, TContestMississippiQP,
TContestMissouriQP, TContestNASprintCW, TContestNASprintRTTY,
TContestNCCCSprint, TContestNRAUBalticCW, TContestNRAUBalticSSB,
TContestNebraskaQP, TContestNewEnglandQP, TContestNewHampshireQP,
TContestNewJerseyQP, TContestNewMexicoQP, TContestNewYorkQP,
TContestNorthCarolinaQP, TContestNorthDakotaQP, TContestOKDX,
TContestOKOMSSB, TContestOhioQP, TContestOklahomaQP, TContestOntarioQP,
TContestPACC, TContestPCC, TContestPennsylvaniaQP, TContestQuebecQP,
TContestRDA, TContestRSGB18, TContestRSGBIOTA, TContestRusWWDigi,
TContestRussianDX, TContestSPDX, TContestSST, TContestSevenQP,
TContestSouthCarolinaQP, TContestSouthDakotaQP, TContestSprintSSB,
TContestTOEC, TContestTennesseeQP, TContestTexasQP, TContestUBACW,
TContestUBASSB, TContestUKEI, TContestUNDX, TContestURCDXRTTY,
TContestUkraineChampionship, TContestUkrainianDX, TContestUralCup,
TContestVermontQP, TContestVirginiaQP, TContestWAG,
TContestWashingtonSalmonRun, TContestWestVirginiaQP, TContestWisconsinQP,
TContestYODX, TContestYUDX.

Notes for the reader who promotes them:

- The `...PossibleDomesticQTH` parsers (DARC 10 m, RSGB 1.8, RSGB IOTA, UBA,
  UK/EI, CQIR) and CQ WW RTTY refuse an unknown value since issues 282/274
  (contest-scoring notes). They are S only because the generic shapes were
  not checked against each contest's real field order and file.
- Where the station decides the exchange (ARRL DX, ARRL 160, Arizona, Texas,
  7QP, NEQP, the Salmon Run) the identity's station may not select the
  contest at all; the test then prints "not driven" and does not fail.
- QSO parties: the entrant station is out of state (no MY STATE), so a
  valid host county is accepted and the host-area rule (Q107) does not
  interfere; an invalid county should be refused by the party's own table.

## Run results, 2026-12-15 (115 contests driven)

The wide per-contest table is **`CONTEST_QTH_REFUSAL_AUDIT.csv`** (import it into a spreadsheet; the
columns *Your field name* and *Ruling* are for NY4I, and only the 16 rows marked YES in the last column, *Needs your ruling*, (9 accepted, 7 unbuilt) need one; the 99 refused rows are complete). This section is the summary.

Each exchange was BUILT FROM THE FIELDS THE CONTEST DECLARES it receives
(`GetReceivedExchangeFields`), with one value changed to `XQZ`, then entered through the real engine.
A **refused** row means the contest rejected `XQZ`; it says nothing yet about whether the value it
*should* accept was the one tried.

| outcome | count | meaning |
| --- | --- | --- |
| REFUSED | 99 | the contest rejected the invalid value |
| ACCEPTED | 9 | the contest took `XQZ` as the value: a candidate gap, or accepts by design (CWOps) |
| UNBUILT | 7 | no entry the engine accepts with a valid value was found, so nothing was learned |

### Accepted (9) -- these need a ruling

- **ALRS-UA1DZ-CUP** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: WYSIWYGDomestic / file russian.
- **ARKTIKA-SPRING** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: WYSIWYGDomestic / file nil.
- **CWOPS** (pinned A), declared Name+QTH: `TOM XQZ` accepted. D7 list: NoDomesticMults / file nil.
- **DARC-10M** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: none .
- **DARC-XMAS** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: WYSIWYGDomestic / file nil.
- **GAGARIN-CUP** (pinned S), declared QTH+RST+Zone: `599 05 XQZ` accepted. D7 list: WYSIWYGDomestic / file GC.
- **LABRE** (pinned S), declared QTH+RST: `599 XQZ` accepted. D7 list: DomesticFile / file brazil.
- **PCC** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: NoDomesticMults / file nil.
- **WAG** (pinned S), declared QSONumber+QTH+RST: `599 123 XQZ` accepted. D7 list: NoDomesticMults / file nil.

### Unbuilt (7) -- no conclusion

- **ARRL-DX-CW**, declared QSONumber+QTH+RST: at the session's US station the contest receives Power+RST; station K1ABC (domestic, stated country K) no order of the declared fields was accepted with a valid value (call K1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **ARRL-DX-SSB**, declared QSONumber+QTH+RST: at the session's US station the contest receives Power+RST; station K1ABC (domestic, stated country K) no order of the declared fields was accepted with a valid value (call K1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **NEWEQP**, declared QSONumber+QTH+RST: station K1ABC (domestic, stated country K) no order of the declared fields was accepted with a valid value (call K1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **RDAC**, declared QSONumber+QTH+RST: station UA1ABC (domestic, stated country UA) no order of the declared fields was accepted with a valid value (call UA1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **RSGB-IOTA**, declared QSONumber+QTH+RST: station K1ABC [no domestic call: 0 countries stated] no order of the declared fields was accepted with a valid value (call K1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **TOEC**, declared QSONumber+QTH+RST: station K1ABC [no domestic call: 0 countries stated] no order of the declared fields was accepted with a valid value (call K1ABC, 6 orders + 4 with one field left out, 3 valid values offered, at most 5 each, file '') -- the contest names no domestic file, so the only values offered for the value token were the fallback FL, CT, ON; this suite has no sample of any other kind of value
- **VAQP**, declared QSONumber+QTH: station K1ABC [no domestic call: 0 countries stated] no order of the declared fields was accepted with a valid value (call K1ABC, 2 orders + 0 with one field left out, 25 valid values offered, at most 5 each, file 'va_cty.dom')

### Refused (99)

7QP, AC-QSO-PARTY, AL-QSO-PARTY, AR-QSO-PARTY, ARI-DX, ARIZONA QSO PARTY, ARRL-10, ARRL-160, ARRL-FD, ARRL-RTTY, ARRL-SS-CW, ARRL-SS-SSB, BCQP, CALIFORNIA QSO PARTY, CANADA DAY, CANADA WINTER, CIS, COLORADO QSO PARTY, CP-QSO-PARTY, CQ-160-CW, CQ-160-SSB, CQ-WW-RTTY, CQIR, CROATIAN, DELAWARE QSO PARTY, EUDX, FLORIDA QSO PARTY, GA-QSO-PARTY, HA DX, HELVETIA, HI-QSO-PARTY, IA-QSO-PARTY, IDAHO QSO PARTY, IL-QSO-PARTY, IN QSO PARTY, IN7QPNE, INTERNET SPRINT, IRTS, KCJ, KING-OF-SPAIN-CW, KING-OF-SPAIN-SSB, KS-QSO-PARTY, KY-QSO-PARTY, LA-QSO-PARTY, LOCUST QSO PARTY, LZ DX, MICHIGAN QSO PARTY, MINNESOTA QSO PARTY, MISSOURI QSO PARTY, MS-QSO-PARTY, NA-SPRINT-CW, NA-SPRINT-RTTY, NAQP-CW, NAQP-RTTY, NAQP-SSB, NC QSO PARTY, NCCC-SPRINT, ND-QSO-PARTY, NE-QSO-PARTY, NH-QSO-PARTY, NJ-QSO-PARTY, NM-QSO-PARTY, NRAU-BALTIC-CW, NRAU-BALTIC-SSB, NY-QSO-PARTY, OHIO QSO PARTY, OK-OM DX CW, OK-OM DX SSB, OK-QSO-PARTY, ON-QSO-PARTY, PA QSO PARTY, PACC, QC-QSO-PARTY, RDXC, RSGB-160, RUS-WW-DIGI, SALMON RUN, SC-QSO-PARTY, SD-QSO-PARTY, SP DX, SSB-SPRINT, SST, TENNESSEE QSO PARTY, TEXAS QSO PARTY, UBA-DX-CW, UBA-DX-SSB, UKEI, UKRAINE CHAMPIONSHIP, UKRAINIAN, UN DX, URAL-CUP, URC-DX-RTTY, VT-QSO-PARTY, WINTER FIELD DAY, WISCONSIN QSO PARTY, WRT, WV-QSO-PARTY, YO-DX-HF, YUDX.

25 of the refusals are the QSO parties' HOST-AREA rule, not a check of the value itself: the
engine says "Out of state: work FL stations only" (or the party's own state). `XQZ` is not a
host-state value, so the contact is refused, but with a message about the wrong thing.
Those contests: AC-QSO-PARTY, AL-QSO-PARTY, COLORADO QSO PARTY, CP-QSO-PARTY, DELAWARE QSO PARTY, FLORIDA QSO PARTY, GA-QSO-PARTY, HI-QSO-PARTY, IA-QSO-PARTY, IDAHO QSO PARTY, IL-QSO-PARTY, KY-QSO-PARTY, LA-QSO-PARTY, MINNESOTA QSO PARTY, MS-QSO-PARTY, ND-QSO-PARTY, NE-QSO-PARTY, NH-QSO-PARTY, NM-QSO-PARTY, OK-QSO-PARTY, ON-QSO-PARTY, SC-QSO-PARTY, SD-QSO-PARTY, VT-QSO-PARTY, WV-QSO-PARTY.

2 refusals carry no message naming `XQZ`: ARRL-SS-CW, ARRL-SS-SSB (ARRL Sweepstakes refuses with an empty message).

### Questions this raises

- **ARRL-160 declares a serial number** in its received exchange (QSONumber+QTH+RST), but the sponsor
  rule says W/VE send RST and section only, and DX send RST only. Either the declaration is wrong or the
  test used a station whose exchange differs. Not yet resolved.
- Contests whose valid value was a fallback (`FL`/`CT`/`ON`, from a contest with no domestic file) and
  that accepted the invalid one too (DARC-XMAS, WAG, ARKTIKA-SPRING, PCC, DARC-10M) may simply have no
  list to check against; each needs a ruling on what its value should be checked against.
