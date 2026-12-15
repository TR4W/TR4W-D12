# Contest invalid-value refusal audit (issue #467)

**Status: DERIVED BY READING THE CODE, 2026-12-15. First run done the same day (115 contests driven); the R/A/G/S tables above are NOT yet updated from it; the run table at the end is.** Wording: this audit says "value" (a section, state, county, grid or park), never "QTH" -- NY4I, 2026-12-15. The unit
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
   `%R 5 %Q`, `%R TOM %Q`, and last a lone `%Q`) that the engine ACCEPTS with a VALID value and where that value
   landed in the record. Valid values are aliases of the contest's top `.dom`
   (up to 25 the loaded table knows); `FL`/`CT`/`ON` without a file.
5. The same template with an invalid value the table does not hold (`XQZ`).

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

One row per contest the run drove. **D7 exchange**, **D7 list** and **D7 file** are read from the D7 `VC.pas` row
(`AE`, `DM`, `DF`); a contest with no D7 row is new in D12 and shows `-`. **Field (guess)** is derived
mechanically from the D7 list/file and is blank where it could not be: the **Your field name** column is for
NY4I to fill in. **Ruling** is for R / A / G.

| Contest | Class | Pin | Outcome | D7 exchange | D7 list | D7 file | Field (guess) | What was entered, and what the engine said | Your field name | Ruling |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CWOPS | TContestCWOps | A | ACCEPTED | NameAndDomesticOrDXQTHExchange | NoDomesticMults | nil |  | K1ABC 'TOM XQZ' accepted, QTH 'XQZ' (control 'TOM FL', checks=False) |  |  |
| DARC-10M | TContestDARC10M | S | ACCEPTED | - | - | - |  | DL1ABC '599 XQZ' accepted, QTH 'XQZ' (control '599 FL', checks=True) |  |  |
| LABRE | TContestLABRE | S | ACCEPTED | RSTDomesticOrDXQTHExchange | DomesticFile | brazil |  | K1ABC '599 XQZ' accepted, QTH 'XQZ' (control '599 AC', checks=True) |  |  |
| ARI-DX | TContestARIDX | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | ari |  | I1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ari.dom) (control 'TOM AG') |  |  |
| ARRL-160 | TContestARRL160 | S | REFUSED | RSTDomesticOrDXQTHExchange | DomesticFile | arrlsect |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in arrlsect.dom) (control 'TOM BC') |  |  |
| ARRL-FD | TContestARRLFieldDay | R | REFUSED | - | - | - |  | K1ABC '2A XQZ' refused: Invalid ARRL Section (XQZ not in arrlsect.dom) (control '2A BC') |  |  |
| ARRL-RTTY | TContestARRLRTTYRoundup | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in s48p14dc.dom) (control 'TOM DC') |  |  |
| ARRL-SS-CW | TContestARRLSSCW | R | REFUSED | QSONumberPrecedenceCheckDomesticQTHExchange | DomesticFile | arrlsect |  | K1ABC '123 A 72 XQZ' refused:  (control '123 A 72 BC') |  |  |
| ARRL-SS-SSB | TContestARRLSSSSB | R | REFUSED | QSONumberPrecedenceCheckDomesticQTHExchange | DomesticFile | arrlsect |  | K1ABC '123 A 72 XQZ' refused:  (control '123 A 72 BC') |  |  |
| AL-QSO-PARTY | TContestAlabamaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work AL stations only (control '599 AUTA') |  |  |
| ARIZONA QSO PARTY | TContestArizonaQP | S | REFUSED | RSTDomesticOrDXQTHExchange | DomesticFile | arizona_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in arizona_cty.dom) (control 'TOM APH') |  |  |
| AR-QSO-PARTY | TContestArkansasQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in arkansas_cty.dom) (control 'TOM ARK') |  |  |
| AC-QSO-PARTY | TContestAtlanticCanadaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work NB NS PE NL stations only (control '599 NLASJ') |  |  |
| BCQP | TContestBritishColumbiaQP | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | ve7_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ve7_cty.dom) (control 'TOM ASL') |  |  |
| CIS | TContestCIS | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | cis |  | UA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in cis.dom) (control 'TOM RU01') |  |  |
| CQ-160-CW | TContestCQ160CW | S | REFUSED | RSTZoneOrDomesticQTH | DomesticFile | s48p14dc |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in s48p14dc.dom) (control 'TOM DC') |  |  |
| CQ-160-SSB | TContestCQ160SSB | S | REFUSED | RSTZoneOrDomesticQTH | DomesticFile | s48p14dc |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in s48p14dc.dom) (control 'TOM DC') |  |  |
| CQIR | TContestCQIR | S | REFUSED | QSONumberAndPossibleDomesticQTHExchange | DomesticFile | ireland |  | EI1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in ireland.dom) (control '599 ANT') |  |  |
| CQ-WW-RTTY | TContestCQWWRTTY | S | REFUSED | RSTZoneAndPossibleDomesticQTHExchange | DomesticFile | s48p14dc |  | K1ABC '599 12 XQZ' refused: Improper domestic QTH!! (XQZ not in s48p14dc.dom) (control '599 12 DC') |  |  |
| CALIFORNIA QSO PARTY | TContestCaliforniaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in california_cty.dom) (control '599 ALAM') |  |  |
| CANADA DAY | TContestCanadaDay | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | p13 |  | VE1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in p13.dom) (control 'TOM VO1') |  |  |
| CANADA WINTER | TContestCanadaWinter | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | p13 |  | VE1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in p13.dom) (control 'TOM VO1') |  |  |
| CP-QSO-PARTY | TContestCanadianPrairiesQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work AB SK MB stations only (control '599 AIR') |  |  |
| COLORADO QSO PARTY | TContestColoradoQP | S | REFUSED | NameAndDomesticOrDXQTHExchange | DomesticFile | nil |  | K1ABC 'TOM XQZ' refused: Out of state: work CO stations only (control 'TOM ADA') |  |  |
| CROATIAN | TContestCroatian | S | REFUSED | RSTZONEORDOMESTICQTH | DomesticFile | croat |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in croat.dom) (control 'TOM BJ') |  |  |
| DELAWARE QSO PARTY | TContestDelawareQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work DE stations only (control '599 NDE') |  |  |
| EUDX | TContestEUDX | S | REFUSED | RSTZoneOrDomesticQTH | DomesticFile | EUDX |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in EUDX.dom) (control 'TOM AT01') |  |  |
| FLORIDA QSO PARTY | TContestFloridaQP | S | REFUSED | RSTDomesticOrDXQTHExchange | DomesticFile | florida_cty | county | K1ABC '599 XQZ' refused: Out of state: work FL stations only (control '599 ALC') |  |  |
| GA-QSO-PARTY | TContestGeorgiaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work GA stations only (control '599 APPL') |  |  |
| HA DX | TContestHADX | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | hungary |  | HA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in hungary.dom) (control 'TOM BA') |  |  |
| HI-QSO-PARTY | TContestHawaiiQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work HI stations only (control '599 HIL') |  |  |
| HELVETIA | TContestHelvetia | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | swiss |  | HB1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in swiss.dom) (control 'TOM AG') |  |  |
| IN7QPNE | TContestIN7QPNE | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | in7qpne_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in in7qpne_cty.dom) (control 'TOM AZAPH') |  |  |
| IRTS | TContestIRTS | S | REFUSED | RSTZoneOrDomesticQTH | DomesticFile | ireland |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ireland.dom) (control 'TOM ANT') |  |  |
| IDAHO QSO PARTY | TContestIdahoQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work ID stations only (control '599 ADA') |  |  |
| IL-QSO-PARTY | TContestIllinoisQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work IL stations only (control '599 ADAM') |  |  |
| IN QSO PARTY | TContestIndianaQP | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | in_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in in_cty.dom) (control 'TOM INADA') |  |  |
| IA-QSO-PARTY | TContestIowaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work IA stations only (control '599 ADM') |  |  |
| KCJ | TContestKCJ | S | REFUSED | RSTZONEORDOMESTICQTH | DomesticFile | japref |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in japref.dom) (control 'TOM AC') |  |  |
| KS-QSO-PARTY | TContestKansasQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in kansas_cty.dom) (control 'TOM ALL') |  |  |
| KY-QSO-PARTY | TContestKentuckyQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work KY stations only (control '599 ADA') |  |  |
| KING-OF-SPAIN-CW | TContestKingOfSpainCW | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | ea |  | EA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ea.dom) (control 'TOM A') |  |  |
| KING-OF-SPAIN-SSB | TContestKingOfSpainSSB | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | ea |  | EA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ea.dom) (control 'TOM A') |  |  |
| LZ DX | TContestLZDX | S | REFUSED | RSTZoneOrDomesticQTH | DomesticFile | lz |  | LZ1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in lz.dom) (control 'TOM BU') |  |  |
| LOCUST QSO PARTY | TContestLocustQP | S | REFUSED | - | - | - |  | KH6ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not in naqp.dom) (control 'TOM DC') |  |  |
| LA-QSO-PARTY | TContestLouisianaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work LA stations only (control '599 ACAD') |  |  |
| MICHIGAN QSO PARTY | TContestMichiganQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in michigan_cty.dom) (control 'TOM ALCO') |  |  |
| MINNESOTA QSO PARTY | TContestMinnesotaQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Out of state: work MN stations only (control 'TOM AIT') |  |  |
| MS-QSO-PARTY | TContestMississippiQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work MS stations only (control '599 ADA') |  |  |
| MISSOURI QSO PARTY | TContestMissouriQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in missouri_cty.dom) (control 'TOM ADR') |  |  |
| NAQP-CW | TContestNAQPCW | R | REFUSED | NameAndDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not in naqp.dom) (control 'TOM DC') |  |  |
| NAQP-RTTY | TContestNAQPRTTY | R | REFUSED | NameAndDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not in naqp.dom) (control 'TOM DC') |  |  |
| NAQP-SSB | TContestNAQPSSB | R | REFUSED | NameAndDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not in naqp.dom) (control 'TOM DC') |  |  |
| NA-SPRINT-CW | TContestNASprintCW | S | REFUSED | QSONumberNameDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC '599 12 XQZ' refused: Improper domestic QTH or missing name!! (12 not in naqp.dom) (control '599 12 DC') |  |  |
| NA-SPRINT-RTTY | TContestNASprintRTTY | S | REFUSED | QSONumberNameDomesticOrDXQTHExchange | DomesticFile | s49p8 |  | K1ABC '599 12 XQZ' refused: Improper domestic QTH or missing name!! (12 not in s49p8.dom) (control '599 12 VE1') |  |  |
| NCCC-SPRINT | TContestNCCCSprint | S | REFUSED | QSONumberNameDomesticOrDXQTHExchange | DomesticFile | naqp |  | KH6ABC '599 12 XQZ' refused: Improper domestic QTH or missing name!! (12 not in naqp.dom) (control '599 12 DC') |  |  |
| NRAU-BALTIC-CW | TContestNRAUBalticCW | S | REFUSED | RSTQSONumberAndDomesticQTHExchange | DomesticFile | nrau |  | ES1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in nrau.dom) (control '599 AA') |  |  |
| NRAU-BALTIC-SSB | TContestNRAUBalticSSB | S | REFUSED | RSTQSONumberAndDomesticQTHExchange | DomesticFile | nrau |  | ES1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in nrau.dom) (control '599 AA') |  |  |
| NE-QSO-PARTY | TContestNebraskaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work NE stations only (control '599 ADMS') |  |  |
| NH-QSO-PARTY | TContestNewHampshireQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work NH stations only (control '599 BEL') |  |  |
| NJ-QSO-PARTY | TContestNewJerseyQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in newjersey_cty.dom) (control 'TOM ATLA') |  |  |
| NM-QSO-PARTY | TContestNewMexicoQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work NM stations only (control '599 BER') |  |  |
| NC QSO PARTY | TContestNorthCarolinaQP | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | nc_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in nc_cty.dom) (control 'TOM ALA') |  |  |
| ND-QSO-PARTY | TContestNorthDakotaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work ND stations only (control '599 ADM') |  |  |
| OK-OM DX CW | TContestOKDX | S | REFUSED | - | - | - |  | OK1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in okom.dom) (control 'TOM APA') |  |  |
| OK-OM DX SSB | TContestOKOMSSB | S | REFUSED | - | - | - |  | OK1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in okom.dom) (control 'TOM APA') |  |  |
| OHIO QSO PARTY | TContestOhioQP | S | REFUSED | RSTQSONumberAndDomesticQTHExchange | DomesticFile | ohio_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ohio_cty.dom) (control 'TOM ADAM') |  |  |
| OK-QSO-PARTY | TContestOklahomaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work OK stations only (control '599 ADA') |  |  |
| ON-QSO-PARTY | TContestOntarioQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work ON stations only (control '599 ALG') |  |  |
| PACC | TContestPACC | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | pacc |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in pacc.dom) (control 'TOM DR') |  |  |
| PA QSO PARTY | TContestPennsylvaniaQP | S | REFUSED | QSONumberDomesticQTHExchange | DomesticFile | pa_cty | county | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in pa_cty.dom) (control '599 ADA') |  |  |
| QC-QSO-PARTY | TContestQuebecQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in quebec_cty.dom) (control 'TOM BSA') |  |  |
| RSGB-160 | TContestRSGB18 | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in rsgb.dom) (control '599 AB') |  |  |
| RUS-WW-DIGI | TContestRusWWDigi | S | REFUSED | - | - | - |  | UA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in russian.dom) (control 'TOM AD') |  |  |
| RDXC | TContestRussianDX | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | russian |  | UA1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in russian.dom) (control 'TOM AD') |  |  |
| SP DX | TContestSPDX | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | spdx |  | SP1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in spdx.dom) (control 'TOM B') |  |  |
| SST | TContestSST | S | REFUSED | NameAndDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not in naqp.dom) (control 'TOM DC') |  |  |
| 7QP | TContestSevenQP | S | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in seven_cty.dom) (control 'TOM AZAPH') |  |  |
| SC-QSO-PARTY | TContestSouthCarolinaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work SC stations only (control '599 ABBE') |  |  |
| SD-QSO-PARTY | TContestSouthDakotaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work SD stations only (control '599 AURO') |  |  |
| SSB-SPRINT | TContestSprintSSB | S | REFUSED | QSONumberNameDomesticOrDXQTHExchange | DomesticFile | naqp |  | K1ABC '599 12 XQZ' refused: Improper domestic QTH or missing name!! (12 not in naqp.dom) (control '599 12 DC') |  |  |
| TENNESSEE QSO PARTY | TContestTennesseeQP | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | tennessee_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in tennessee_cty.dom) (control 'TOM ANDE') |  |  |
| TEXAS QSO PARTY | TContestTexasQP | S | REFUSED | RSTDomesticOrDXQTHExchange | DomesticFile | texas_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in texas_cty.dom) (control 'TOM ANDE') |  |  |
| UBA-DX-CW | TContestUBACW | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in uba.dom) (control '599 AAA') |  |  |
| UBA-DX-SSB | TContestUBASSB | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in uba.dom) (control '599 AAA') |  |  |
| UKEI | TContestUKEI | S | REFUSED | RSTQSONUMBERAndPossibleDomesticQTHExchange | DomesticFile | uk-ei |  | G1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in uk-ei.dom) (control '599 AB') |  |  |
| UN DX | TContestUNDX | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | kda |  | UN1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in kda.dom) (control 'TOM A01') |  |  |
| UKRAINE CHAMPIONSHIP | TContestUkraineChampionship | S | REFUSED | QSONumberDomesticQTHExchange | DomesticFile | ukraine |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in ukraine.dom) (control '599 CH') |  |  |
| UKRAINIAN | TContestUkrainianDX | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | ukraine |  | UR1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in ukraine.dom) (control 'TOM CH') |  |  |
| URAL-CUP | TContestUralCup | S | REFUSED | QSONumberDomesticQTHExchange | DomesticFile | grids |  | K1ABC '599 XQZ' refused: Improper domestic QTH!! (XQZ not in grids.dom) (control '599 AA') |  |  |
| VT-QSO-PARTY | TContestVermontQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work VT stations only (control '599 ADD') |  |  |
| WRT | TContestWRT | R | REFUSED | - | - | - |  | K1ABC 'TOM XQZ' refused: Improper domestic QTH or missing name!! (XQZ not known) (control 'TOM DC') |  |  |
| SALMON RUN | TContestWashingtonSalmonRun | S | REFUSED | RSTDomesticOrDXQTHExchange | DomesticFile | washington_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in washington_cty.dom) (control 'TOM ADAM') |  |  |
| WV-QSO-PARTY | TContestWestVirginiaQP | S | REFUSED | - | - | - |  | K1ABC '599 XQZ' refused: Out of state: work WV stations only (control '599 BAR') |  |  |
| WINTER FIELD DAY | TContestWinterFieldDay | R | REFUSED | ClassDomesticOrDXQTHExchange | DomesticFile | arrlsect |  | K1ABC '2O XQZ' refused: Invalid ARRL Section (XQZ not in arrlsect.dom) (control '2O BC') |  |  |
| WISCONSIN QSO PARTY | TContestWisconsinQP | S | REFUSED | RSTDomesticQTHExchange | DomesticFile | wisconsin_cty | county | K1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in wisconsin_cty.dom) (control 'TOM ADA') |  |  |
| YO-DX-HF | TContestYODX | S | REFUSED | RSTAndQSONumberOrDomesticQTHExchange | DomesticFile | romania |  | YO1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in romania.dom) (control 'TOM AB') |  |  |
| YUDX | TContestYUDX | S | REFUSED | RSTDomesticQTHOrQSONumberExchange | DomesticFile | yu |  | YU1ABC 'TOM XQZ' refused: Improper domestic QTH!! (TOM not in yu.dom) (control 'TOM BGD') |  |  |
| ALRS-UA1DZ-CUP | TContestALRSUA1DZCup | S | UNBUILT | RSTDomesticQTHExchange | WYSIWYGDomestic | russian |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM AD', checks=True) |  |  |
| ARRL-10 | TContestARRL10 | S | UNBUILT | RSTDomesticQTHOrQSONumberExchange | DomesticFile | arrl10 |  | no shape accepted a valid QTH (call K1ABC, 0 valid QTHs offered, file 'arrl10.dom') |  |  |
| ARRL-DX-CW | TContestARRLDXCW | S | UNBUILT | RSTPowerExchange | NoDomesticMults | nil |  | no shape accepted a valid QTH (call K1ABC, 3 valid QTHs offered, file '') |  |  |
| ARRL-DX-SSB | TContestARRLDXPhone | S | UNBUILT | RSTPowerExchange | NoDomesticMults | nil |  | no shape accepted a valid QTH (call K1ABC, 3 valid QTHs offered, file '') |  |  |
| ARKTIKA-SPRING | TContestArktikaSpring | S | UNBUILT | RSTAndQSONumberOrDomesticQTHExchange | WYSIWYGDomestic | nil |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM FL', checks=True) |  |  |
| DARC-XMAS | TContestDARCXmas | S | UNBUILT | RSTAndQSONumberOrDomesticQTHExchange | WYSIWYGDomestic | nil |  | DL1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM FL', checks=True) |  |  |
| GAGARIN-CUP | TContestGagarinCup | S | UNBUILT | RSTZoneorDomesticQTH | WYSIWYGDomestic | GC |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM KP', checks=True) |  |  |
| INTERNET SPRINT | TContestInternetSprint | S | UNBUILT | QSONumberNameDomesticOrDXQTHExchange | DomesticFile | s49p13 |  | no shape accepted a valid QTH (call K1ABC, 0 valid QTHs offered, file 's49p13.dom') |  |  |
| NEWEQP | TContestNewEnglandQP | S | UNBUILT | - | - | - |  | no shape accepted a valid QTH (call K1ABC, 3 valid QTHs offered, file '') |  |  |
| NY-QSO-PARTY | TContestNewYorkQP | S | UNBUILT | - | - | - |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM ALB', checks=True) |  |  |
| PCC | TContestPCC | S | UNBUILT | RSTAndQSONumberOrDomesticQTHExchange | NoDomesticMults | nil |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM FL', checks=False) |  |  |
| RDAC | TContestRDA | S | UNBUILT | RSTDomesticQTHOrQSONumberExchange | RDADistrict | nil | district | no shape accepted a valid QTH (call UA1ABC, 3 valid QTHs offered, file '') |  |  |
| RSGB-IOTA | TContestRSGBIOTA | S | UNBUILT | RSTQSONumberAndPossibleDomesticQTHExchange | IOTADomestic | nil |  | no shape accepted a valid QTH (call K1ABC, 3 valid QTHs offered, file '') |  |  |
| TOEC | TContestTOEC | S | UNBUILT | RSTDomesticQTHExchange | GridFields | nil | grid | no shape accepted a valid QTH (call K1ABC, 3 valid QTHs offered, file '') |  |  |
| URC-DX-RTTY | TContestURCDXRTTY | S | UNBUILT | - | - | - |  | K1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM SPY', checks=True) |  |  |
| VAQP | TContestVirginiaQP | S | UNBUILT | - | - | - |  | no shape accepted a valid QTH (call K1ABC, 25 valid QTHs offered, file 'va_cty.dom') |  |  |
| WAG | TContestWAG | S | UNBUILT | RSTAndQSONumberOrDomesticQTHExchange | NoDomesticMults | nil |  | DL1ABC 'TOM XQZ' accepted, QTH 'TOM' (control 'TOM FL', checks=True) |  |  |

Counts: REFUSED 95, ACCEPTED 3, UNBUILT 17

No D7 row found for: 7QP, AC-QSO-PARTY, AL-QSO-PARTY, AR-QSO-PARTY, ARRL-FD, ARRL-RTTY, CALIFORNIA QSO PARTY, CP-QSO-PARTY, DARC-10M, DELAWARE QSO PARTY, GA-QSO-PARTY, HI-QSO-PARTY, IA-QSO-PARTY, IDAHO QSO PARTY, IL-QSO-PARTY, KS-QSO-PARTY, KY-QSO-PARTY, LA-QSO-PARTY, LOCUST QSO PARTY, MICHIGAN QSO PARTY, MINNESOTA QSO PARTY, MISSOURI QSO PARTY, MS-QSO-PARTY, ND-QSO-PARTY, NE-QSO-PARTY, NEWEQP, NH-QSO-PARTY, NJ-QSO-PARTY, NM-QSO-PARTY, NY-QSO-PARTY, OK-OM DX CW, OK-OM DX SSB, OK-QSO-PARTY, ON-QSO-PARTY, QC-QSO-PARTY, RSGB-160, RUS-WW-DIGI, SC-QSO-PARTY, SD-QSO-PARTY, UBA-DX-CW, UBA-DX-SSB, URC-DX-RTTY, VAQP, VT-QSO-PARTY, WRT, WV-QSO-PARTY.
