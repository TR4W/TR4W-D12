# QSO party rules: what we have, and what a DX station sends

Written 2026-12-23 for issue 481. NY4I answered its questions the same day and the program was changed;
this describes it after that change. Class line numbers were read before it and may be a few lines out.

47 QSO parties are covered: the 44 classes on `TContestStateQSOPartyBase`, plus the 7QP, New England
and the combined IN7QPNE, which are on `TContestBase`. Events that are QSO parties only by name
(NAQP and others) are in a short table of their own near the end.

"Tracked" means in git. "UNTRACKED" means the file exists only in the main checkout on the
development PC; a fresh clone does not have it. File names without a folder are under
`docs/ContestRules/QSOParties/<party>/`. Class units are under `tr4w/src/contestFactory/`.

## Rules fetched 2026-12-23

NY4I put these in the main checkout. They are UNTRACKED, so no other clone has them yet.

| Party | Files | Year the file states |
| --- | --- | --- |
| Idaho | `Idaho/Idaho QSO Party Rules.txt` | 2026 (one line says 2025) |
| Nebraska | `Nebraska/NEQP Rules.txt`, and a county list as PDF | 2026 |
| New England | `New England/NEWE-2026-Rules.txt`, `FAQ.txt` (April 2024), `counties.txt` | 2026 |

Nothing is left to fetch for a single party. IN7QPNE combines four (Indiana, 7QP, New England, Delaware), and
all four are now on file. Whether it has rules of its own is not recorded; the address in the tree is a calendar,
https://qsoparty.eqth.net/index.html.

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
| Idaho | `uContestIdahoQP` | `Idaho QSO Party Rules.txt` | 2026 | UNTRACKED |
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
| Nebraska | `uContestNebraskaQP` | `NEQP Rules.txt` | 2026 | UNTRACKED |
| New England | `uContestNewEnglandQP` | `NEWE-2026-Rules.txt` | 2026 | UNTRACKED |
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
- **DX rule**: the class's `GetDXExchangeRule`. "None" means the class states none, so the party base checks
  nothing. `dxrPrefix`: the log holds the country prefix. `dxrPrefixOrDX`: DX is kept as logged.
- **Format**: the exchange parser the class calls, with its line. Two lines mean in state / out of state.
  "RST or DX" is `ParseRSTDomesticOrDXQTH`: a DX call's typed word is kept. "RST file" is
  `ParseRSTDomesticQTH`: the word must be in the party's domestic file, for DX calls too.
- **What is asked of a DX entrant**: in each of these rules the host station sends its county, parish, district or
  region, and that is what a DX entrant logs. The base refuses anything else from an out-of-area
  entrant (`uContestStateQSOPartyBase.pas`, `ParseReceivedExchange`). No disagreement was found there.

| Party | Rules say a DX station sends | DX rule | Format | Agree? |
| --- | --- | --- | --- | --- |
| Alabama | "prefix of country" (52) | `dxrPrefix` | RST or DX (230) | Yes |
| Arizona | "DXCC prefix" (PDF p2) | `dxrPrefix` | RST or DX (320) / RST file (324) | Yes |
| Arkansas | "DX" (55) | None | RST file (215) | Yes |
| Atlantic Canada | "DX" (75) | None | RST or DX (409) | Yes, any word accepted |
| British Columbia | "DX" (126-128) | None | RST file (409) | Yes |
| California | "DX" (93-94) | None; own check | Number or DX (328) / number file (332) | Yes: DX, a prefix or nothing |
| Canadian Prairies | "DX" (20) | None | RST or DX (373) | Yes, any word accepted |
| Colorado | "DX" (33) | None | RST file (317) | Yes |
| Delaware | "DX" (48-49) | None | RST or DX (370) | Yes, any word accepted |
| Florida | "DXCC prefix"; maritime mobile sends ITU region (153) | `dxrPrefix` | RST or DX (459) | Yes; a maritime mobile is logged as typed |
| Georgia | "DX" (41) | None | RST or DX (294) | Yes, any word accepted |
| Hawaii | "DX" (20) | None | RST or DX (595) | Yes, any word accepted |
| Idaho | "DXCC prefix/country" (117) | `dxrPrefix` | RST or DX (473) | Yes |
| Illinois | "country" (19-20) | `dxrPrefixOrDX` | RST or DX (409) | Yes; rules do not say prefix or DX |
| Indiana | "DX" (67) | None | RST file (258) | Yes |
| Iowa | "DX" (62) | None | RST or DX (246) | Yes, any word accepted |
| Kansas | "DX" (38) | None | RST file (237) | Yes |
| Kentucky | "DX" (53) | None | RST or DX (219) | Yes, any word accepted |
| Louisiana | "country" (56) | `dxrPrefixOrDX` | RST or DX (432) | Yes; rules do not say prefix or DX |
| Michigan | "DX" (67) | None | RST file (234) | Yes |
| Minnesota | "First name only"; logged as DX (51) | None | Name or DX (306) | Yes |
| Mississippi | "Country" (25) | `dxrPrefixOrDX` | RST or DX (497) | Yes; rules do not say prefix or DX |
| Missouri | "DX" (50) | None | RST file (327) | Yes |
| Nebraska | "DXCC Country" (30) | `dxrPrefixOrDX` | RST or DX (496) | Yes; rules do not say prefix or DX |
| New England | "DX" (10) | Not on the party base | RST or DX (461) / RST file (465) | Yes, any word accepted |
| New Hampshire | "DX" (101) | None | RST or DX (395) | Yes, any word accepted |
| New Jersey | "DX" (158) | None | RST file (223) | Yes |
| New Mexico | "DXCC entity" (110); logged as "DX" (350) | None | RST or DX (483) | Export yes; the typed word is not checked |
| New York | "DX" (61) | None | RST file (363) | Yes |
| North Carolina | "DX" (84; 2027 PDF p2 says the same) | None | RST file (378) | Yes |
| North Dakota | "DX country" (5) | `dxrPrefixOrDX` | RST or DX (304) | Yes; rules do not say prefix or DX |
| Ohio | "DX" (93) | None | RST file (305) | Yes |
| Oklahoma | "DXCC prefix" (39) | `dxrPrefix` | RST or DX (368) | Yes |
| Ontario | "DXCC country or abbreviation"; DX "also acceptable" in the log (98-101) | `dxrPrefixOrDX` | RST or DX (401) | Yes |
| Pennsylvania | "DX" (25) | None | Number file (300) | Yes |
| Quebec | "DX" (103) | None | RST file (389) | Yes |
| 7QP | "DX" (44) | Not on the party base | RST or DX (401) / RST file (405) | Yes, any word accepted |
| South Carolina | "DX" (not country) (54) | None | RST or DX (237) | Yes, but a typed country is not refused |
| South Dakota | "DXCC country" (20) | `dxrPrefixOrDX` | RST or DX (440) | Yes; rules do not say prefix or DX |
| Tennessee | "DXCC entity" (27-28) | `dxrPrefixOrDX` | RST or DX (307) / RST file (311) | Yes; rules do not say prefix or DX |
| Texas | "primary prefix assigned to their country" (25) | `dxrPrefix` | RST or DX (302) / RST file (306) | Yes |
| Vermont | Signal report only; the software lists the prefix (53-55) | `dxrPrefix` | RST or DX (664) | Yes |
| Virginia | "DX" (55) | None; own check | Number or DX (424) | Yes: DX or nothing; a prefix is refused |
| Washington (Salmon Run) | "DXCC entity prefix" (38) | `dxrPrefix` | RST or DX (398) / RST file (402) | Yes |
| West Virginia | "DXCC country" (82) | `dxrPrefixOrDX` | RST or DX (250) | Yes; rules do not say prefix or DX |
| Wisconsin | "Country" (131); the sponsor's Cabrillo page shows DX | `dxrPrefixOrDX` | RST or DX (314) / RST file (318) | Yes |
| IN7QPNE | None of its own; each QSO is judged by its party | Not on the party base | RST file (930) | By party |

"Any word accepted" means: for a DX call the class takes whatever location is typed and says nothing.
Each of these parties writes DX in the received Cabrillo column for such a QSO, so the submitted log
still agrees with the rules. The operator just gets no warning about a wrong word.

### What was decided, 2026-12-23

NY4I: "Since we know the prefix from the call, we do not actually have to log it. ... If they give a prefix, and it
does not match, we should use that". For California: "I would accept DX or a prefix. And note if they are missing
and it is DX, then we take the implied DX (just like we do in field day for example). On MN and VA, we follow what
the sponsor wants."

1. **The sponsor asks for the prefix** (Alabama, Arizona, Florida, Idaho, Oklahoma, Texas, the Salmon Run), **or lists it
   in the log** (Vermont). Nothing or DX typed stores the prefix of the call's country. A log that already holds DX,
   imported or older, exports the prefix, in Cabrillo and in ADIF.
2. **The sponsor says "country" or "entity"** and not how it is written: Illinois, Louisiana, Mississippi, Nebraska,
   North Dakota, Ontario, South Dakota, Tennessee, West Virginia, Wisconsin. DX is kept and exported as logged. (Ontario
   says DX is acceptable in the log, and Wisconsin's Cabrillo page shows it.)
3. **In both groups any country's prefix is taken as typed.** CTY.DAT decides what a prefix is. A prefix of the USA or
   Canada is not one a DX station sends. A word that is no prefix and no location the party knows is refused.
4. **California, in state:** DX, a prefix or nothing. **Virginia, in state:** DX or nothing; a prefix is refused, as the
   sponsor's text and NY4I's 2026-12-16 ruling say. The log line says DX for all of them.
5. **Minnesota's Cabrillo** says DX for a DX station, sent and received. **Virginia's** says DX for a DX entrant with no
   MY STATE, and so does its ADIF.
6. **When we are the DX station:** the default messages of group 1 hold `{MY_DXCC_PREFIX}`, which keys the station's own
   prefix. Vermont's DX entrant sends a report only. New England's sends DX.
7. **Wisconsin** says "State or Province or Country" on the rules page (131) and DX on the Cabrillo page (87, 121). NY4I,
   2026-12-28: take DX or the country's prefix, and write DX.
8. **A New England station sends its state and county in one word**, `MAMID`. The New Contest window offers the 68
   counties (NY4I, 2026-12-28).

### Still open

- **New Mexico** names an entity (110) and logs DX (350); its class states no DX rule, so the typed word is not checked.
- **New England has no default exchange message** for a station in New England.
- **The parties marked "any word accepted"** give no warning about a wrong word. The log line says DX whatever was typed.

## The issue's question: which DX rules check nothing today?

**None**, and `uTestDXStationExchange` keeps it so. For a DX call,
`ProcessQSONumberAndDomesticOrDXQTHExchange` reads the number and then sets the received location to the call's country,
whatever was typed (`tr4w/src/trdos/logstuff.pas`). Only California (in state) and Virginia run that format. Neither states a
DX rule: they read the typed word themselves (`DXStationSentDXOrPrefix`, `DXStationSentDXOrNothing`). The engine was left alone. The test fails if a
party states a DX rule and runs that format.

## The three new rules against our classes

Only the DX handling was changed. Everything else that differs is listed here; nothing was done about it. Both county
lists (Nebraska 93, New England 68) match our `.dom` files code for code. Idaho's file holds no county list.

| Party | The rules | Our class |
| --- | --- | --- |
| Idaho | "No FT-8 type modes" (106-107) | Built (issue 540): FT8, FT4, FT2, JT65, FST4 and FST4W score 0 |
| Idaho | Dormant county bonus for "MORE THAN 10 contacts" (84) | Ten or more: NY4I, from the sponsor's rovers page |
| Idaho | Final score "QSO x Mode multiplier x Mults" (142) | Points x multipliers |
| Idaho | Saturday start "xxxxZ" (13), end 03:59Z (22), 12 noon to 11:59 pm Eastern | 1600Z for 12 hours, which fits the UTC end; the local times are an hour later |
| Nebraska | Satellite QSOs are 4 points (28, 48) | Not built: NY4I, "leave satellite alone" |
| Nebraska | Separate FT8/FT4 grid competition (90-104) | Not built |
| Nebraska | "Spotting, including self spotting, is encouraged" (134) | Built (issue 540) |
| New England | "Use of spotting assistance and self-spotting is permitted" (8) | Built (issue 540) |
| New England | New England stations "must copy the county for New England stations worked" (12) | Built (issue 540): in New England a state alone (`59 MA`) is refused |
| New England | Logs by e-mail to logs@neqp.org (22) | Built (issue 540) |

## Self-spotting

Allowed at the ten-minute community minimum where the sponsor's saved rules permit it (issue 540). The words are quoted in
each class.

| Who may | Parties |
| --- | --- |
| Every entry | Alabama, Arkansas, Atlantic Canada, Colorado, Delaware, Georgia, Illinois, Indiana, Iowa, Michigan, Minnesota, Nebraska, New England, New Hampshire, New Jersey, New Mexico, Ohio, Ontario, Pennsylvania, Quebec, South Carolina, Tennessee, Vermont, Virginia, Washington, Wisconsin, 7QP, and the combined Indiana, 7QP, New England and Delaware contest |
| Mobile and portable entries | New York |
| Mobile and portable stations in the state | Mississippi |
| The special 1x1 calls | Florida |
| Nobody: the rules forbid it | British Columbia, California, Canadian Prairies, Hawaii, Louisiana |

Any other party stays refused until its rules are read for this.

## QSO parties by name only

These are not state, province or regional parties, and none is on the party base. Their DX exchange was not reviewed here.

| Contest | Class unit | Rules on file | Address recorded in the tree |
| --- | --- | --- | --- |
| NAQP CW, SSB, RTTY | `uContestNAQPCW`, `uContestNAQPSSB`, `uContestNAQPRTTY` | None | None found |
| Bill Windle QSO Party | `uContestBWQP` | None | https://www.g4foc.org/bill-windle-qso-party/ (`referenced-urls.txt:194`) |
| Marconi Club QSO Party Day | `uContestMarconiClubQP` | `Marconi Day/MCD-QSO-PARTY-Rules.txt` and .pdf, 2027, tracked | In the .txt file |
| Locust QSO Party (inactive) | `uContestLocustQP` | `LocustQP/LQP58_2015_Rules.pdf`, 2015, tracked | Not needed |
| County Hunter (MARAC, inactive) | `uContestCountyHunter` | None | The old links are recorded as dead (`docs/F26_EXCHANGE_LAYOUTS.md:622`) |
