# Contest QTH refusal audit (issue #467)

**Status: DERIVED BY READING THE CODE, 2026-12-15. NOT RUN.** The unit
`tr4w/test/unit/uTestInvalidQTHRefused.pas` was written without a build or a
test run. Its first run is what confirms (or corrects) this table: each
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
   `%R 5 %Q`, `%R TOM %Q`, and last a lone `%Q`) that the engine ACCEPTS with a VALID QTH and where that QTH
   landed in the record. Valid QTHs are aliases of the contest's top `.dom`
   (up to 25 the loaded table knows); `FL`/`CT`/`ON` without a file.
5. The same template with an invalid QTH the table does not hold (`XQZ`).

Outcome: REFUSED; ACCEPTED (only when the invalid word landed in
`QTHString`); or UNBUILT (no shape accepted a valid QTH, no usable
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

None could be shown by reading in the time available. Candidates come from
the first run: any S that prints ACCEPTED is either A (with a reason) or G.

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
  UK/EI, CQIR) and CQ WW RTTY refuse an unknown QTH since issues 282/274
  (contest-scoring notes). They are S only because the generic shapes were
  not checked against each contest's real field order and file.
- Where the station decides the exchange (ARRL DX, ARRL 160, Arizona, Texas,
  7QP, NEQP, the Salmon Run) the identity's station may not select the
  contest at all; the test then prints "not driven" and does not fail.
- QSO parties: the entrant station is out of state (no MY STATE), so a
  valid host county is accepted and the host-area rule (Q107) does not
  interfere; an invalid county should be refused by the party's own table.
