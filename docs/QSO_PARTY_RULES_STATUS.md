# QSO party rules: what we have, and what a DX station sends

Written 2026-12-23 for issue 481, from the tree at `cd3caae5f` and the files on disk that day.
No web page was read. No program code was changed and nothing was run: statements about the
program come from reading the code.

47 QSO parties are covered: the 44 classes on `TContestStateQSOPartyBase`, plus the 7QP, New England
and the combined IN7QPNE, which are on `TContestBase`. Events that are QSO parties only by name
(NAQP and others) are in a short table of their own near the end.

"Tracked" means in git. "UNTRACKED" means the file exists only in the main checkout on the
development PC; a fresh clone does not have it. File names without a folder are under
`docs/ContestRules/QSOParties/<party>/`. Class units are under `tr4w/src/contestFactory/`.

## Rules to fetch (we have nothing)

| Party | Address recorded in the tree | Where it is recorded |
| --- | --- | --- |
| Idaho | https://www.idahoqsoparty.org/rules.htm | `tr4w/build/referenced-urls.txt:108`, `uContestIdahoQP.pas:40` |
| Nebraska | https://nebraskaqsoparty.com | `tr4w/build/referenced-urls.txt:117`, `uContestNebraskaQP.pas:41` |
| New England | https://neqp.org/rules/ | `tr4w/build/referenced-urls.txt:163`, `uContestNewEnglandQP.pas:377` |
| IN7QPNE (combined log) | https://qsoparty.eqth.net/index.html (a calendar, not a sponsor's rules page) | `tr4w/build/referenced-urls.txt:167` |

- The Idaho, Nebraska and New England classes quote their sponsors in comments, but no copy of the rules is in the tree.
- IN7QPNE combines four parties (Indiana, 7QP, New England, Delaware). Whether it has rules of its own
  is not recorded. Fetching New England completes its four parts.
- The class notes say the Nebraska page builds its text in the browser, so a plain download may be empty.

## We have it, but not as .md (conversion only)

All 34 are readable now, so the DX review below did not wait for conversion. The last column is
the best source for pdftomarkdown or wordcraft.

| Party | Form we have | Best source to convert |
| --- | --- | --- |
| Alabama | .txt, .html | `Rules.html` |
| Arizona | .pdf, UNTRACKED | `AZQP Rules  2502.pdf` |
| Arkansas | .txt, .html | `Rules.html` |
| British Columbia | .txt; .html UNTRACKED | `Orca DX and Contest Club -- BCQP Rules.html` |
| California | .txt | `CA-QSO-PARTY-Rules.txt` |
| Colorado | .txt | `CO-QSO-PARTY-Rules.txt` |
| Delaware | .txt; .html UNTRACKED | `FSARC - QSO Party Rules.html` |
| Florida | .txt, .html, .pdf | `FQP-website-rules-2026-11-20.html` (`rules.pdf` has no text in it) |
| Georgia | .txt | `GA-QSO-PARTY-Rules.txt` |
| Illinois | .txt, .pdf | `Announcing-the-2026-Illinois-QSO-Party.pdf` |
| Indiana | .txt; .html UNTRACKED | `Indiana QSO Party Rules.html` |
| Iowa | .txt | `IA-QSO-PARTY-Rules.txt` |
| Kansas | .txt, .pdf | `KSQPRules2026.pdf` |
| Kentucky | .txt, .html | `Rules.html` |
| Louisiana | .txt, .html; .md of sections 7 to 9 only | `Rules.html` |
| Michigan | .txt | `MI-QSO-PARTY-Rules.txt` |
| Minnesota | .txt, .pdf | `MNQP_2027_Contest_Rules_A.pdf` |
| Missouri | .txt | `MO-QSO-PARTY-Rules.txt` |
| New Hampshire | .txt, .pdf | `NHQP_Rules.pdf` |
| New Jersey | .txt, .html | `Rules.html` |
| New Mexico | .txt, .pdf | `NMQP_Forms.pdf` |
| North Carolina | .txt (2026); .pdf (2027) UNTRACKED | `Rules_2027_261115a.pdf` |
| Ohio | .txt | `OH-QSO-PARTY-Rules.txt` |
| Oklahoma | .txt, .pdf | `okqp2026rules.pdf` |
| Ontario | .txt, .pdf | `2026OQPRules.pdf` |
| Quebec | .txt (English and French) | `QC-QSO-PARTY-Rules-EN.txt` |
| 7QP | .txt | `SeventhCallArea/7QP-Rules.txt` |
| South Carolina | .txt, .pdf | `SCQPRULES2024_0126.pdf` |
| South Dakota | .txt, .html | `Rules.html` |
| Tennessee | .txt; .pdf UNTRACKED | `Tennessee-QSO-Party-2026-Rules.pdf` |
| Texas | .txt | `TX-QSO-PARTY-Rules.txt` |
| Washington (Salmon Run) | .txt; .pdf UNTRACKED | `salmonrun.wwdxc.org-Contest Rules.pdf` |
| West Virginia | .txt, .pdf | `2026rules.pdf` |
| Wisconsin | .txt | `WI-QSO-PARTY-Rules.txt` |

**Arizona needs a commit first.** Its only copy of the rules is an untracked file, so every other clone has none.

Already .md, nothing to do: Atlantic Canada, Canadian Prairies, Hawaii, Mississippi, New York,
North Dakota, Pennsylvania, Vermont, Virginia.

## Every party: rules on file

| Party | Class unit | Main rules file | Year the file states | In git |
| --- | --- | --- | --- | --- |
| Alabama | `uContestAlabamaQP` | `AL-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Arizona | `uContestArizonaQP` | `AZQP Rules  2502.pdf` | 2026 | UNTRACKED |
| Arkansas | `uContestArkansasQP` | `AR-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Atlantic Canada | `uContestAtlanticCanadaQP` | `acqp-rules.md` | 2026 (V 26.0.1) | Tracked |
| British Columbia | `uContestBritishColumbiaQP` | `BC-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| California | `uContestCaliforniaQP` | `CA-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Canadian Prairies | `uContestCanadianPrairiesQP` | `cpqp-rules.md` | Titled 2025, updated March 2026 | Tracked |
| Colorado | `uContestColoradoQP` | `CO-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Delaware | `uContestDelawareQP` | `DE-QSO-PARTY-Rules.txt` | None stated (page is named rules-2024) | Tracked |
| Florida | `uContestFloridaQP` | `FL-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Georgia | `uContestGeorgiaQP` | `GA-QSO-PARTY-Rules.txt` | None stated (sample lines are from 2016) | Tracked |
| Hawaii | `uContestHawaiiQP` | `hawaii-qso-party-rules.md` | 2026 | Tracked |
| Idaho | `uContestIdahoQP` | None | - | - |
| Illinois | `uContestIllinoisQP` | `IL-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Indiana | `uContestIndianaQP` | `IN-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Iowa | `uContestIowaQP` | `IA-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Kansas | `uContestKansasQP` | `KS-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Kentucky | `uContestKentuckyQP` | `KY-QSO-PARTY-Rules.txt` | 2027 draft | Tracked |
| Louisiana | `uContestLouisianaQP` | `LA-QSO-PARTY-Rules.txt` | Revised February 2026 | Tracked |
| Michigan | `uContestMichiganQP` | `MI-QSO-PARTY-Rules.txt` | None stated (page fetched October 2026) | Tracked |
| Minnesota | `uContestMinnesotaQP` | `MN-QSO-PARTY-Rules.txt` | 2027 | Tracked |
| Mississippi | `uContestMississippiQP` | `msqp-rules.md` | 2026 | Tracked |
| Missouri | `uContestMissouriQP` | `MO-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Nebraska | `uContestNebraskaQP` | None | - | - |
| New England | `uContestNewEnglandQP` | None | - | - |
| New Hampshire | `uContestNewHampshireQP` | `NH-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| New Jersey | `uContestNewJerseyQP` | `NJ-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| New Mexico | `uContestNewMexicoQP` | `NM-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| New York | `uContestNewYorkQP` | `NY-QSO-PARTY-Rules-2026-v1.1.md` | 2026 | Tracked |
| North Carolina | `uContestNorthCarolinaQP` | `NC-QSO-PARTY-Rules.txt` | 2026 | Tracked; the 2027 PDF is UNTRACKED |
| North Dakota | `uContestNorthDakotaQP` | `2026_nd_qsp_party_rules.md` | 2026 | Tracked |
| Ohio | `uContestOhioQP` | `OH-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Oklahoma | `uContestOklahomaQP` | `OK-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Ontario | `uContestOntarioQP` | `ON-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Pennsylvania | `uContestPennsylvaniaQP` | `Pennslyvania/PAQSO_Rules.md` (the folder is spelled that way) | 2026 | Tracked |
| Quebec | `uContestQuebecQP` | `QC-QSO-PARTY-Rules-EN.txt` | 2026 | Tracked |
| 7QP | `uContestSevenQP` | `SeventhCallArea/7QP-Rules.txt` | 2026 | Tracked |
| South Carolina | `uContestSouthCarolinaQP` | `SC-QSO-PARTY-Rules.txt` | Revision 2.2.26 | Tracked |
| South Dakota | `uContestSouthDakotaQP` | `SD-QSO-PARTY-Rules.txt` | 2027 | Tracked |
| Tennessee | `uContestTennesseeQP` | `TN-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Texas | `uContestTexasQP` | `TX-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Vermont | `uContestVermontQP` | `vtqso.md` | 2027 | Tracked |
| Virginia | `uContestVirginiaQP` | `2027_VAQP_Rules.md` | 2027 | Tracked; `2026_VAQP_Rules.md` is UNTRACKED |
| Washington (Salmon Run) | `uContestWashingtonSalmonRun` | `WA-SALMON-RUN-Rules.txt` | Updated July 2024, dates for 2026 | Tracked |
| West Virginia | `uContestWestVirginiaQP` | `WV-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| Wisconsin | `uContestWisconsinQP` | `WI-QSO-PARTY-Rules.txt` | 2026 | Tracked |
| IN7QPNE | `uContestIN7QPNE` | None of its own | - | - |

The Virginia class cites the untracked 2026 file by name (`uContestVirginiaQP.pas:291`).

## What a DX station sends, and what our class does

How to read the table:

- **Rules say**: the location a DX station sends, after the report or serial number, with the line in the
  main rules file named above. PDF pages are given as "p2".
- **DX rule**: the class's `GetDXExchangeRule`, with its line. "None" means the class states none, so the
  party base checks nothing (`uContestStateQSOPartyBase.pas:730`).
- **Format**: the exchange parser the class calls, with its line. Two lines mean in state / out of state.
  "RST or DX" is `ParseRSTDomesticOrDXQTH`: a DX call's typed word is kept. "RST file" is
  `ParseRSTDomesticQTH`: the word must be in the party's domestic file, for DX calls too.
- **What is asked of a DX entrant**: in each of these rules the host station sends its county, parish, district or
  region, and that is what a DX entrant logs. The base refuses anything else from an out-of-area
  entrant (`uContestStateQSOPartyBase.pas`, `ParseReceivedExchange`). No disagreement was found there.

| Party | Rules say a DX station sends | DX rule | Format | Agree? |
| --- | --- | --- | --- | --- |
| Alabama | "prefix of country" (52) | `dxrPrefixOnly` (192) | RST or DX (230) | Yes |
| Arizona | "DXCC prefix" (PDF p2) | `dxrPrefixOrDX` (391) | RST or DX (320) / RST file (324) | Looser: DX is accepted too |
| Arkansas | "DX" (55) | None | RST file (215) | Yes |
| Atlantic Canada | "DX" (75) | None | RST or DX (409) | Yes, any word accepted |
| British Columbia | "DX" (126-128) | None | RST file (409) | Yes |
| California | "DX" (93-94) | None | Number or DX (328) / number file (332) | Yes, any word accepted |
| Canadian Prairies | "DX" (20) | None | RST or DX (373) | Yes, any word accepted |
| Colorado | "DX" (33) | None | RST file (317) | Yes |
| Delaware | "DX" (48-49) | None | RST or DX (370) | Yes, any word accepted |
| Florida | "DXCC prefix"; maritime mobile sends ITU region (153) | `dxrPrefixOnly` (519) | RST or DX (459) | Yes; a maritime mobile is logged as typed |
| Georgia | "DX" (41) | None | RST or DX (294) | Yes, any word accepted |
| Hawaii | "DX" (20) | None | RST or DX (595) | Yes, any word accepted |
| Idaho | No rules on file; class comment quotes "DXCC prefix/country" | `dxrPrefixOrDX` (503) | RST or DX (473) | Cannot check |
| Illinois | "country" (19-20) | `dxrPrefixOrDX` (367) | RST or DX (409) | Yes; rules do not say prefix or DX |
| Indiana | "DX" (67) | None | RST file (258) | Yes |
| Iowa | "DX" (62) | None | RST or DX (246) | Yes, any word accepted |
| Kansas | "DX" (38) | None | RST file (237) | Yes |
| Kentucky | "DX" (53) | None | RST or DX (219) | Yes, any word accepted |
| Louisiana | "country" (56) | `dxrPrefixOrDX` (390) | RST or DX (432) | Yes; rules do not say prefix or DX |
| Michigan | "DX" (67) | None | RST file (234) | Yes |
| Minnesota | "First name only"; logged as DX (51) | None | Name or DX (306) | Entry yes; exported QTH column is blank, see below |
| Mississippi | "Country" (25) | `dxrPrefixOrDX` (455) | RST or DX (497) | Yes; rules do not say prefix or DX |
| Missouri | "DX" (50) | None | RST file (327) | Yes |
| Nebraska | No rules on file; class comments disagree, see below | `dxrPrefixOrDX` (527) | RST or DX (496) | Cannot check |
| New England | No rules on file | Not on the party base | RST or DX (461) / RST file (465) | Cannot check |
| New Hampshire | "DX" (101) | None | RST or DX (395) | Yes, any word accepted |
| New Jersey | "DX" (158) | None | RST file (223) | Yes |
| New Mexico | "DXCC entity" (110); logged as "DX" (350) | None | RST or DX (483) | Export yes; the typed word is not checked |
| New York | "DX" (61) | None | RST file (363) | Yes |
| North Carolina | "DX" (84; 2027 PDF p2 says the same) | None | RST file (378) | Yes |
| North Dakota | "DX country" (5) | `dxrPrefixOrDX` (340) | RST or DX (304) | Yes; rules do not say prefix or DX |
| Ohio | "DX" (93) | None | RST file (305) | Yes |
| Oklahoma | "DXCC prefix" (39) | `dxrPrefixOrDX` (404) | RST or DX (368) | Looser: DX is accepted too |
| Ontario | "DXCC country or abbreviation"; DX "also acceptable" in the log (98-101) | `dxrPrefixOrDX` (436) | RST or DX (401) | Yes |
| Pennsylvania | "DX" (25) | None | Number file (300) | Yes |
| Quebec | "DX" (103) | None | RST file (389) | Yes |
| 7QP | "DX" (44) | Not on the party base | RST or DX (401) / RST file (405) | Yes, any word accepted |
| South Carolina | "DX" (not country) (54) | None | RST or DX (237) | Yes, but a typed country is not refused |
| South Dakota | "DXCC country" (20) | `dxrPrefixOrDX` (399) | RST or DX (440) | Yes; rules do not say prefix or DX |
| Tennessee | "DXCC entity" (27-28) | `dxrPrefixOrDX` (356) | RST or DX (307) / RST file (311) | Yes; rules do not say prefix or DX |
| Texas | "primary prefix assigned to their country" (25) | `dxrPrefixOrDX` (371) | RST or DX (302) / RST file (306) | Looser: DX is accepted too |
| Vermont | Signal report only; the software lists the prefix (53-55) | `dxrPrefixSupplied` (701) | RST or DX (664) | Yes |
| Virginia | "DX" (55) | None; own check in `ParseReceivedExchange` | Number or DX (424) | Entry yes; a DX entrant's sent column can be blank, see below |
| Washington (Salmon Run) | "DXCC entity prefix" (38) | `dxrPrefixOrDX` (467) | RST or DX (398) / RST file (402) | Looser: DX is accepted too |
| West Virginia | "DXCC country" (82) | `dxrPrefixOrDX` (198) | RST or DX (250) | Yes; rules do not say prefix or DX |
| Wisconsin | "Country" (131); the sponsor's Cabrillo page shows DX | `dxrPrefixOrDX` (369) | RST or DX (314) / RST file (318) | Yes |
| IN7QPNE | None of its own; each QSO is judged by its party | Not on the party base | RST file (930) | Cannot check as a whole |

"Any word accepted" means: for a DX call the class takes whatever location is typed and says nothing.
Each of these parties writes DX in the received Cabrillo column for such a QSO, so the submitted log
still agrees with the rules. The operator just gets no warning about a wrong word.

### Disagreements and open points

1. **Arizona, Oklahoma, Texas and the Salmon Run** say a DX station sends its prefix, and nothing about DX. Our
   classes accept the prefix or the letters DX, and export DX if DX was logged. Alabama and Florida have
   the same kind of rule and refuse DX. The four classes give no reason for the difference.
   Question for NY4I: should these four refuse DX as well?
2. **Minnesota, Cabrillo.** The template says the location is "DX for non-W/VE"
   (`MN-QSO-PARTY-Rules.txt:195`). The received column prints the record's domestic QTH
   (`uContestMinnesotaQP.pas:336`), and the parser does not fill that for a DX call, so the column is
   blank. The frozen contest matrix shows it for DL1ABC and JA1ABC
   (`tr4w/test/contest-matrix/frozen/MINNESOTA_QSO_PARTY.matrix:423-424`). From the code, a DX entrant with
   an empty MY STATE also sends a blank one (`:329`); that half was not run.
3. **Virginia, Cabrillo and ADIF.** A DX entrant sends "DX". The class prints MY STATE as it stands (`uContestVirginiaQP.pas:440`
   and `:447`), so an empty MY STATE gives a blank column.
   With MY STATE set to DX it is right, and the export test covers that case. California and Pennsylvania, with the same
   exchange, put DX there. Read from the code, not run.
4. **Nebraska's class contradicts itself.** Its header says outside stations send state, province or "DX"
   (`uContestNebraskaQP.pas:72`); a later note quotes the sponsor's page as "DXCC Country" (`:525`), and the code
   follows the later one. The rules file would settle it.
5. **New Mexico** is the only party whose rules name a country or entity while the class states no DX rule. The DX in the Cabrillo
   columns is deliberate (class header, NY4I). Only the entry check is missing.
6. **Rules that say only "country" or "entity"** (Illinois, Louisiana, Mississippi, North Dakota, South Dakota, Tennessee,
   West Virginia, Wisconsin) do not say whether that means the prefix, the name or the letters DX. The classes
   take the prefix or DX. The rules do not contradict that, and do not confirm it.

## The issue's question: which DX rules check nothing today?

**None.** No party both states `GetDXExchangeRule` and uses the number-and-location format.

- The engine behavior in the issue is real. For a DX call,
  `ProcessQSONumberAndDomesticOrDXQTHExchange` reads the number and then sets the received location to
  the call's country id, whatever was typed (`tr4w/src/trdos/logstuff.pas:3280`).
- Only two classes call that parser: **California** (in state, `uContestCaliforniaQP.pas:328`) and **Virginia**
  (`uContestVirginiaQP.pas:424`). Neither states a DX rule.
- All 18 classes that state a DX rule use the RST format, which keeps the typed word
  (`logstuff.pas:4595`, `ProcessRSTAndQTHExchange`). Their check works.
- Pennsylvania also uses a serial number, but through `ParseQSONumberDomesticQTH`, which looks the word up in the file.

So the issue describes a trap for a future class, not a live fault. If such a class were added, one detail
in the issue would be slightly off: the check would not always pass. Some country ids carry a tail, as in `SV/a`. The base
compares against the id without the tail (`SV`), so those stations would always be refused, and every other DX
station always accepted.

**California is unchecked in another way.** Its rules say a DX station sends "DX", and an in-state entry such as
`123 ZZZ` for a DX call is accepted. The log exports DX (`uContestCaliforniaQP.pas:220`), so the submitted line is right.

## Recommendation

**Leave the engine alone, and read the typed word in the party base, as Virginia does.**

| Choice | Contests touched | Effect |
| --- | --- | --- |
| Keep the typed word in the engine | California (in state) and Virginia | Both change at once, though neither has the fault |
| Read the typed word in the party base | None today; Virginia only by calling the shared routine | A later party with this format and a DX rule is checked correctly |

Changing the engine would have side effects in those two parties:

- **Virginia's refusal would weaken.** It refuses a DX call typed with a state (`12 NC`) because the record holds the
  country id. With the typed word kept, `NC` is a known location and would be accepted.
- **Dupes could be missed.** The dupe key uses the received location (`uContestBase.pas:9125`). One DX station logged once as
  `DX` and once as `DL` would become two different stations.
- **The ADIF QTH field** (`uContestBase.pas:9489`) would hold the typed word instead of the country.
- It would also need the contest matrix run for both.

Steps, if NY4I agrees:

1. Move Virginia's `TypedLocationWord` (`uContestVirginiaQP.pas:269`) to `TContestStateQSOPartyBase`, and have Virginia call it.
2. In the base's DX check, compare that word when the class uses the number format. Leave the RST format as it is.
3. Add a unit test that covers the number format with a DX rule: a right prefix, a wrong one, DX, and a country id with a tail.
4. Separately, decide whether California should refuse anything but DX from a DX station.

Step 2 has no user today. The smaller alternative is a test that fails when a party states a DX rule with the number
format, so that whoever adds one has to deal with it then.

## QSO parties by name only

These are not state, province or regional parties, and none is on the party base. Their DX exchange was not reviewed here.

| Contest | Class unit | Rules on file | Address recorded in the tree |
| --- | --- | --- | --- |
| NAQP CW, SSB, RTTY | `uContestNAQPCW`, `uContestNAQPSSB`, `uContestNAQPRTTY` | None | None found |
| Bill Windle QSO Party | `uContestBWQP` | None | https://www.g4foc.org/bill-windle-qso-party/ (`referenced-urls.txt:194`) |
| Marconi Club QSO Party Day | `uContestMarconiClubQP` | `Marconi Day/MCD-QSO-PARTY-Rules.txt` and .pdf, 2027, tracked | In the .txt file |
| Locust QSO Party (inactive) | `uContestLocustQP` | `LocustQP/LQP58_2015_Rules.pdf`, 2015, tracked | Not needed |
| County Hunter (MARAC, inactive) | `uContestCountyHunter` | None | The old links are recorded as dead (`docs/F26_EXCHANGE_LAYOUTS.md:622`) |
