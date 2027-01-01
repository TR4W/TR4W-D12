# Contest factory: open questions for NY4I

Collected 2026-10-02 from `docs/CONTEST_OWNERSHIP_DESIGN.md` (where each question
lives with its full evidence, under the same Q number) and from the session.
Branch `contestFactory`. Fill in the **Answer:** line; anything left blank keeps
today's behaviour.

Four groups. **Sections 1 and 2 hold ONLY open questions**; an answered one
moves to section 4 in the commit that records it.

1. **Sponsor rules** -- only you can answer these.
2. **Design** -- each has a recommendation; "accept" is a valid answer.
3. **Awaiting only your yes** -- answered from the sponsor's own page (your
   source rule) or decided under the delegation; a "yes" closes each.
4. **Already answered** -- listed so nothing is asked twice.

---

## What is still open (index, 2026-10-22)

**The governing rule since 2026-10-22 (NY4I):** *"Your ultimate goal is to
recreate the implemented contests in D7 and D12 prior to the contestFactory
work. If something is ambiguous, the rules can only augment the way D7/D12
implemented the contest."* and *"if the current rules contradict D7, then
the rules win. but it has to be unambigious."* Baselines: D7 = `C:\TR4W`;
pre-factory D12 = `793133d9^`. Every question was re-read against both that
day; most closed from the code, and each entry cites it. One line each
below -- the full text is further down.

**Still yours -- each is D7 against one of your own earlier rulings, or D7
against itself**

- **Q8** Ten cfg-only D7 point methods (DL-DX-RTTY's DL bonus, TRC Digital, Holy Land, Portugal Day ...) went with QSO POINT METHOD under Q11. None was a D7 contest. Q11 stands, or bring them back as by-id classes?
- **Q10** D7 offered every ContestType. Withdraw the Q53 (MINITEST) and Q102 (SOUTHAMERICANWW) retirements and retire nothing? *Recommended: yes.*
- **Q70** UA4W: D7 always used the call's CQ zone; your 7.12 ruling uses a stated zone first. D7, or keep 7.12?
- **Q111** IRTS: D7 as shipped scored every QSO 10 (a 4.95.6 copy-paste overwrote the row), or D7's own orphaned IRTS arm (8/4, 2/1, 0)? *Recommended: the arm.*
- **Q40** County-line limits: 7QP 4, NEQP none (stated); a rover logs its own party. *Not yet checked against D7.*

**Q106 is closed (2026-10-23):** NY4I supplied the sponsor's Rare Grid
Worksheet, which settles the last open part -- see the end of the entry.

**Resolved 2026-10-22 by the D7/D12 baseline or an unambiguous current rule
(details in each entry)**

- **No change -- today already matches D7:** Q27 SAC (a Russian station is not workable), Q88 NA Sprint files, Q95 Croatian zones (CW Open's half changed 2026-11-11, issue 277 -- see Q95), Q106(6) P13's `LA`, Q114 ALRS (a grid), Q122 PY0S/PY0T stay DX, Q123 RF Cup Digital (no mode limit), Q124 OZCHR 1/1/3/5, Q125 Ukraine Championship, Q126 the five unidentified contests, Q23 Cup RF, Q26 WAG (empty QTH), Q112 peers and Rescore.
- **To build:** ~~Q47 bound the three read-past-the-end shapes~~ (built 2026-10-23, `a8a499db`); ~~Q113 edited memories survive a restart (as D7)~~ (built 2026-10-23); ~~Q119 a host-area-refused QSO is an X-QSO~~ (built 2026-10-23); Q120 bands and modes (D7's "every band and mode" where no unambiguous rule, ARRL Digi excludes RTTY by its current rules); ~~Q127 GAGARIN-CUP -> `GC` only~~ (built 2026-10-23, `a8a499db`).
- **Parked:** Q101 ([#94](https://github.com/TR4W/TR4W-D12/issues/94)), Q137 ([#93](https://github.com/TR4W/TR4W-D12/issues/93)) -- not D7/D12 work; Q128, Q129 -- i18n after contestFactory.
- **Built earlier from the sponsors' rules:** Q97, Q131-Q136, Q138 (`722690bf`).

**Q59 is settled:** inactive contests are HIDDEN behind "Show inactive
contests" (NY4I, 2026-10-19), built in e560f51f.

---

## 1. Sponsor rules

### Other contests

- **Q27** SAC silently clears the entry when a Russian station (UA, UA2, UA9, EU) is
  typed. Should it show an error, like other invalid stations? And is a Russian
  station really not workable in SAC, or only not a multiplier?
  *Partly settled by 7.10 and FD-DX (2026-10-15): a station the contest does
  not accept is REFUSED WITH AN ERROR, never silently cleared. Still open: is
  a Russian station really not workable in SAC, or only not a multiplier?*
  **Answer:** resolved by the D7/D12 baseline (NY4I, 2026-10-22: recreate the
  contests D7 and pre-factory D12 implemented; ambiguity keeps their
  behaviour). D7 `LOGSTUFF.PAS:4033-4041` refuses UA/UA2/UA9/EU for EVERY
  entrant (no MyCountry test) -- not workable; pre-factory D12 identical
  (`:4277`); `uContestSACCW`/`SSB` match, with 7.10's error message. No SAC
  rules are saved. No change. CLOSED.

- **Q97** (found implementing Q50, 2026-10-15) Franz Josef Land (`R1FJ`)
  is a Russian entity, so the Russian DX contests now pre-fill and hint an
  oblast for it -- but `GetRussiaOblastID('R1FJL')` reads the `1F` after the
  prefix and answers `SP`, St Petersburg. D7's live fallback pre-filled the
  same `SP`; the hint is new. What does the RDXC sponsor count FJL as --
  Arkhangelsk (`AR`, its administrative oblast), its own multiplier, or no
  oblast? Malyj Vysotskij (`R1MV`) has the same shape.
  *Sponsor's answer (RDXC 2027 rules, Russian, saved by NY4I to
  docs/ContestRules/RussianDX, read 2026-10-22):* rule 7.3 -- "Земля
  Франца Иосифа (RI1FJ*) и российские станции в Антарктиде (RI1AN*)
  засчитываются за отдельную DXCC территорию и отдельную область для
  множителя (являются двойным множителем)", points as European Russia;
  rule 9 agrees. So FJL is its OWN oblast (`FJ`, already in russian.dom as
  `Fj = FJ,^R1FJ`) and its own DXCC entity; RI1AN is likewise `AN`. Today
  the pre-fill/hint gives `SP` for R1FJ, and RI1AN calls resolve to CE9
  (Antarctica) in CTY.DAT so they get no oblast at all. R1MV is not on the
  page. **Answer:** by the rules (NY4I, 2026-10-22: "if the rules say to do something, then we can abide by it"): FJ and AN are their own
  oblasts and DXCC entities. **Built 2026-10-22:** the RDXC class maps RI1FJ.../R1FJ to oblast FJ and DX key R1FJ, RI1AN... to AN and CE9, by CALL -- measured: CTY.DAT resolves RI1FJA, R1FJL and RI1ANA to UA (its R[B-Z]->RA rewrite skips the RI1F/RI1AN prefixes); the shared GetRussiaOblastID still answers SP for R1FJ in the other Russian contests.

### Added with the UA4W Championship's and RSGB 1.8's classes (2026-10-14)

- **Q70** The UA4W Championship pays 10/20 on 80/160 m when your CQ zone is
  18 or 19. It now uses a zone you stated first (your 7.12 ruling); the old
  code always used your call's CQ zone. With no zone stated, the two agree.
  A zone typed for this contest is taken as a CQ zone, as MY ZONE's command
  says. *Recommended: confirm.*
  *Checked against D7 (2026-10-22):* D7 `LOGSTUFF.PAS:7867-7902` always uses
  `ctyGetCQZone(MyCall)`; pre-factory D12 identical. Today's stated-zone-first
  comes from your 7.12 ruling, not a sponsor rule (none saved). Under the
  recreate-D7 goal: back to the call's CQ zone, unless you keep 7.12 here.
  **STILL YOURS** (D7 vs your own 7.12).
  **Answer:**

### Added with the IN7QPNE composite (2026-10-14)

- **Q106** (Nebraska, 2026-10-16) Three sponsor rules the new class does
  not build yet. (1) **Rare grid bonus**: a station activating DN91CE, DN91DE
  or DN91EE gets those QSOs' points x5 as a bonus. (2) **Satellite** QSOs are 4
  points -- TR4W has no notion of a satellite QSO. (3) **FT8/FT4** is a
  separate competition (grid-square exchange, 2 points, grid multipliers,
  its own log); in this class an FT8/FT4 QSO is off-mode -- logged, scores
  nothing. Also the sponsor's UTC times disagree with its own local times.
  25-26 Apr 2026 is after US daylight time began (8 Mar 2026), so Nebraska's
  Central zone is CDT, UTC-5: "1400 UTC (8:00 AM CDT)" -- 8 AM CDT is 1300
  UTC; "Sunday April 27th at 0200 UTC (08:00 PM CDT)" -- 8 PM CDT Sunday the
  26th is 0100 UTC Monday the 27th (27 Apr 2026 is a Monday). The UTC figures
  are CST arithmetic. WA7BNM ref 336 gives 1300Z Apr 25 - 0100Z Apr 27,
  matching the CDT times. A schedule is stored in UTC (Q99); which figure the
  sponsor means is theirs to say -- *recommended: WA7BNM's, which agrees with
  the sponsor's own local times.*
  *Recommended: (1) build it -- it needs only our own grid, which the
  contest already knows; (2) leave until satellite QSOs are a concept; (3) a
  separate contest class later, if wanted.*
  **Answer to (3):** (NY4I, 2026-10-18) *"It appears FT8/FT4 is scored
  separately but it is not clear if we just send in one log. I would tend
  to ignore the ft8/ft4 from the score."* -- which is what is built: an
  FT8/FT4 QSO is off-mode, logged but 0 points, no multiplier, no bonus
  (uContestNebraskaQP). No separate FT8/FT4 competition is built. Whether
  such a QSO appears in the Cabrillo as an X-QSO line follows Q98's off-mode
  rule. (1) and (2) stay open.
  **Answer to (1) and (2):** (NY4I, 2026-10-18) *"yes to rare grid and
  leave satellite alone."* The sponsor's 2026 text (embedded in the page's
  HTML, `window._BLOG_DATA`): *"RARE GRID BONUS For the following grid
  squares (DN91CE, DN91DE, DN91EE) if you activate in them you will receive
  a bonus of 5 points per QSO. Example if you make a phone QSO that is 2
  points and a CW QSO that is 3 points for a total of 5 points. Then you take
  your total score from the unique grid only QSO's ... 5 points times the
  rare grid multiplier of 5 for a bonus of 25 points. (No mobile multiplier
  of 3 in the RARE GRID BONUS)"* -- so: bonus = 5 x the QSO points of the
  QSOs made FROM a rare grid, added beside the other bonus points (outside
  the power/county multipliers), per QSO; the grid list is per YEAR (2025's
  summary sheet named EN01mi/ni/mh/nh). **BLOCKED, then unblocked by a
  ruling:** no logged QSO records the grid WE were in (`qso.my_grid` is
  declared, never written), and live settings are forbidden for a logged
  QSO. NY4I: *"our grid is an event source along with all the MY_ values for
  the contest where needed. The QSO record should have all the MY_ values
  (such as MY_GRID)"* -- every QSO records our MY_ values as they were for
  that QSO; the bonus reads MY_GRID from the record. Being measured and
  staged first (log-database); the bonus is built on it.
  **BUILT (2026-10-18)**, on schema 3's per-QSO station
  (`TLoggedQSOView.MyFacts`): `TContestNebraskaQP.BonusPoints` adds 5 x the
  scored QSO points of every counting QSO (not a dupe, on a credited band,
  not FT8/FT4 -- the station bonus's rule) whose OWN recorded grid's first six
  characters, case-blind, are on the log year's list; a row never captured
  reads the session's grid (ruling A); a captured row with no grid pays
  nothing; a four-character square (DN91) is not a rare subsquare. Beside the
  station bonus, outside the power and county multipliers. The list is a
  table per contest year through `LogContestYear`, as Idaho's: 2026 =
  DN91CE, DN91DE, DN91EE (all three in Keith County, so only a Nebraska
  station can earn it -- no in-state test); 2025 = EN01MI, EN01NI, EN01MH,
  EN01NH (the 2025 summary sheet). A year with no list pays none and logs
  one Error; `Test_NebraskaHasARareGridTableForTheCurrentYear` fails on the
  first run of a year with no list (the yearly reminder). Pinned in
  `uTestContestNebraskaQP`.
  **CLOSED 2026-10-23 -- the assumptions below are confirmed by the sponsor's
  Rare Grid Worksheet**, which NY4I supplied: one block per rare grid, each
  line "CW 3 points per QSO ___ x 5 (Rare points multiplier) =" (Phone 1,
  Digital 1, Satellite 4), then "Total Points". So the bonus is the count of
  QSOs per mode x that mode's points x 5 -- (a) as built; the QSO's own mode
  points, with no power or mobile factor -- (c) as built; and it counts QSOs,
  so a QSO that does not count (a dupe, off-band, FT8/FT4 under answer (3))
  is not on the sheet -- (b) as built. The sheet is 2025's (grids EN01mi/ni/mh/nh,
  Phone 1); the 2026 rules' Phone 2 and DN91CE/DE/EE are what TR4W scores for
  2026. No code change.
  *ASSUMPTIONS for NY4I (as originally asked):* (a) the sentence "5 points per QSO" contradicts the
  sponsor's own example and its 2025 worksheet ("CW 3 points per QSO x 5
  (Rare points multiplier)"); the example and worksheet are built. (b)
  "unique" = a QSO that counts. (c) the points are the QSO's SCORED points
  before the power multiplier, so a QSO the score refuses (host area, an
  override of 0) pays nothing here either.
  *NOTED, NOT BUILT:* the 2025 sheet prints "Phone 1 points per QSO" (the
  2026 rules say 2; a 2025 log scores 2026 points); and it carries "Mobile x
  3", "NE0QP Bonus 100" and "Mobile Bonus 100" lines that no 2026 rule
  states. Satellite stays not built, as ruled.
  **Answer, UTC times:** (NY4I, 2026-10-18) *"Go with the sponsor's doc as
  it states 2026 Nebraska QSO Party rules and has UTC (Saturday, April 25th,
  1400 UTC (8:00 AM CDT Sat, ) and end Sunday April 27th at 0200 UTC (08:00
  PM CDT))"* -- the schedule is 1400Z 25 Apr to 0200Z 27 Apr 2026, the
  sponsor's UTC figures, not WA7BNM's 1300Z-0100Z. And the general rule:
  *"utc is the gospel, not the rules author's mistaken conversion"* -- where
  a sponsor states UTC, the UTC is authoritative and a disagreeing local
  time is the sponsor's conversion error, for every contest. Applied when
  schedules are built (Q99).
  Three more, found building the class (2026-10-16):
  (4) **Does a Nebraska entrant who works another Nebraska station also
  earn NE as a STATE?** The sponsor: in-state multipliers are "Nebraska
  counties worked plus ... States/Provinces/Countries ... The maximum number
  of states worked is 50" -- 50 suggests NE counts. Built: the county only (a
  Nebraska station sends its county, so NE as a state is never reached).
  DXLog does the opposite: every county collapses into ONE "Nebraska"
  multiplier, and counties do not count separately for an in-state entrant
  -- which contradicts the sponsor's "counties plus S/P/C".
  *Recommended: county AND NE (the first NE county worked also credits NE),
  so the 50 is reachable.*
  **Answer to (4):** (NY4I, 2026-10-16) *"the state of the contest is not
  counted for an in-state station. line 15 of ... DXLog.net\Contest\NEQP.txt.
  Many other QSO parties do the same to exclude its own state."* DXLog line 15
  reads "# DX, states, and provinces except NE". So the recommendation was
  wrong and **the class is right as built**: county plus S/P/C, NE never
  credited as a state. No change. (Noted: DXLog's own file is inconsistent
  here -- the regex under that comment includes `NE`, and its in-state list
  maps every county to one "Nebraska" entry; the sponsor's "counties plus
  S/P/C" and this ruling are the authority.)
  (5) **Exactly 100 W**: the sponsor gives x2 for "less than 100 watts" and
  x1 "for over 100 watts" -- 100 W itself is not covered. Built: x2, since
  Cabrillo's LOW category is "100 W or less" and TR4W cannot tell 100 W from
  99. *Recommended: keep.*
      (6) Side finding, not Nebraska's alone: the shared `P13.DOM` lists `LA` as a
      Labrador alias, which collides with Louisiana; S50 loads first, so `LA`
      means Louisiana in every party that includes both. Labrador is `NL` (with
      `LB`/`NF`). *Recommended: drop `LA` from P13.DOM.*
      **Answer:** resolved by the D7/D12 baseline: D7's `p13.dom:2` has the
      same `LA`, and every D7 file including P13 includes S50/S48 first, so
      `LA` was always Louisiana in D7 (first added wins, `LOGDOM.PAS:356`).
      The file stays as D7 shipped it. No change. CLOSED.

### Raised by the M11 plan (2026-10-14; `docs/CONTEST_FACTORY_M11_PLAN.md`)

M10 is complete. M11 moves the multiplier and exchange "kind" rules into
the classes. These decide how far it goes. M11's early stages (pins,
dead members, prefix/DX/zone/domestic multipliers) do not wait on them.

*All answered (Q50, Q90-Q96): see section 4.*

### Raised 2026-10-19

- **Q122** LABRE DX: the 2026 rules (Table 1) list the 26 states, DF and FN;
  a PY0F station sending FN is now credited FN (it was DX only -- fixed
  2026-10-19). **St Peter & St Paul (PY0S) and Trindade & Martim Vaz (PY0T)
  are not mentioned anywhere in the rules.** Today they parse as DX: their
  DXCC entity counts, never a state. They are Brazilian territory (part of
  Pernambuco and Espirito Santo), but Table 1 has no code for either.
  *Recommended: leave them DX -- the rules give them no code to send.*
  **Answer:** resolved by the D7/D12 baseline: D7 (`LOGSTUFF.PAS:9033`) parsed
  PY0S/PY0T as DX (their own CTY entities, no domestic country), and the
  rules are silent. They stay DX. CLOSED.

- **Q123** RF Cup Digital (SRR): UA9QCQ's copy of the 2021 regulation lists
  RTTY75 and BPSK63; the Q98 table has RTTY only (from WA7BNM). Add BPSK?
  **Answer:** resolved by the D7/D12 baseline: D7 restricted no mode or band
  for RF-CUP-DIG (`VC.pas:3458`, `FCONTEST.PAS:1435`), and neither does
  `uContestCupRFDIG`. The 2021 mirror is not a current rule. Every band and
  mode counts, so BPSK63 is already credited. CLOSED.

- **Q124** OZCHR (the Russian Radio Team Championship, RRTC): UA9QCQ's copy
  of the 2022 regulation scores 1 point for a special or LZ0 station, 2 for
  the same ITU zone, 3 for a different zone. TR4W's class scores 1/1/3/5
  (the IARU method). *Recommended: the contest-scoring specialist checks D7
  and the sponsor's current text, and reports before changing anything.*
  **Answer:** resolved by the D7/D12 baseline: D7's OZCR_Z is
  `IARUQSOPointMethod` (`LOGSTUFF.PAS:7025`), 1/1/3/5 -- exactly today's
  class; OZCR_O is 1 per QSO, also as today. The 1/2/3 scheme is a 2022
  mirror, not a current rule. No change. CLOSED.

- **Q125** UKRAINE CHAMPIONSHIP: the Open Ukraine RTTY Championship
  (UKR-CHAMP-RTTY, WA7BNM 334; 160-10 m RTTY) has a two-letter region +
  serial exchange whose 27 codes match `ukraine.dom` exactly, and 2 points a
  QSO, as D7. But D7 scores only UR stations and that event is open to all;
  N1MM's "Championship of Ukraine" (c. 2014) is 160/80 m, RTTY/CW/SSB, four
  one-hour sessions, +10 per oblast per session. Which event is TR4W's?
  **Answer:** resolved by the D7/D12 baseline: TR4W's is D7's own definition
  (`VC.pas:3546`, `LOGSTUFF.PAS:7920`, `LOGEDIT.PAS:2934`): QSO number +
  oblast from `ukraine.dom`, 2 points for a UR station only, + 10 x mults,
  by band, every band and mode. `uContestUkraineChampionship` matches it.
  Not reinterpreted as another event. CLOSED.

- **Q126** Q98: five contests no source identifies (D7, sponsor, WA7BNM,
  DXLog, N1MM's UDCs and built-ins, QRZ.RU, UA9QCQ were all searched):
  OZHCR-VHF (D7 gives the bands, 144 MHz and up; a UDC says all modes),
  WWL (D7's scoring implies HF incl. 160 m), JA LONG PREFECT, QCWA GOLDEN
  (scores as TR4W's QCWA), SOUTH AMERICAN WW (D7: RST + continent, 2/10 --
  not today's WWSA). What are they, and their bands and modes -- or retire?
  **Answer:** resolved by the D7/D12 baseline: each is what D7 defined, and
  each class matches D7 (OZHCR-VHF `LOGSTUFF.PAS:6779` + 1000 x mults; WWL
  `:7762`; JA LONG PREFECT 1 point, 80 m start; QCWA GOLDEN CW 2 / else 1;
  SOUTH AMERICAN WW `:7571`). D7 stated no band or mode limit for any, so
  none is added. None is retired. CLOSED.

### Raised 2026-10-22 -- from the Russian rule pages NY4I saved

Pages under `docs/ContestRules/`: Russian DX 2027 (SRR, Russian), the Popov
Youth Cup (UA9QCQ copy, ~2022), the Russian WW Digital Contest (UA9QCQ
copy, ~2022), and the URC DX Territories List. They answer Q97 (above);
none bears on Q70 or Q123-Q127. RussianDigital is NOT RF-CUP-DIG (a
different event), so Q123 still needs the SRR digital cup's own rules.

- **Q131** Russian DX: rule 9 counts "территорий (список DXCC + список
  множителей WAE) плюс число областей". TR4W (and D7) count DXCC only, so
  the WAE-only entities (IT9, GM/Shetland, JW/Bear Is., 4U1VIC, TA1) are not
  multipliers. **Answer:** by the rules -- DXCC + WAE + oblasts. **Built
  2026-10-22:** CountryMode is CQCountryMode (CTY's DXCC + WAE list, as CQ WW);
  points stay on DXCC (rule 7.6) through a class table of the six WAE-only
  entities' DXCC parents.

- **Q132** Russian DX points: rule 7.3 scores Kaliningrad (UA2F), FJL and
  RI1AN "как за Европейскую Россию". TR4W gives a European Russian station
  3 for UA2/R1FJ (rule: 2), a UA2 station 3 for UA (rule: 2), and reads
  RI1AN as CE9 / South America -- a non-Russian gets 5/3/2 by continent
  (rule: 10), a European Russian 5 (rule: 2). **Answer:** by the rules.
  **Built 2026-10-22:** both ends of the QSO score UA2/FJL/RI1AN as UA in
  Europe.

- **Q133** Russian DX: rule 7.4 -- a /MM contact is worth 5 points and is not
  a multiplier. TR4W has no /MM rule. **Answer:** by the rules. **Built
  2026-10-22:** uCallSignRoutines.MaritimeMobileStation (/MM, not /AM); 5
  points, CountsAsMultiplier False for every kind.

- **Q134** Russian DX: the 2027 appendix lists 89 subjects (60 European, 29
  Asian), including ДНР, ЛНР, Херсонская and Запорожская. russian.dom has 85
  besides FJ/AN -- four short. The page gives no codes (it points to
  rdxc.org/info). **Answer:** by the rules -- add them, codes from
  rdxc.org/info. **Built 2026-10-22:** DO, HE, LU, ZP (rdxc.org/info, Wayback
  2025-11-16) added to russian.dom -- which five other Russian contests share.

- **Q135** Russian DX: rule 11.5 -- logs only through the web form at
  ua9qcq.ru/submit_log.php; questions to rdxc@srr.ru or mail@rdxc.org. The
  class says logs@rdxc.org. **Answer:** by the rules. **Built 2026-10-22:**
  SubmissionEmail is '' (the class has no URL field; the form is in the comment).

- **Q136** Radio YOC (the Popov Youth Cup; this page is the UA9QCQ ~2022 copy,
  80/40/20 m, 4 x 60 min -- not newer than the QRZ.RU 2026 text behind the
  40/20 m ruling): (a) the page says 1 point per QSO; TR4W and D7 give 3.
  (b) the text says the exchange is your age + serial, but its Cabrillo
  examples show previous-received number + serial (what TR4W does). (c) a
  repeat is allowed in another round (TR4W only separates by band). Which
  of these should TR4W follow? **Answer:** by the CURRENT rules -- the
  SRR 2026 regulation (QRZ.RU contest 119) states each outright, and it is
  newer than this page: "За каждую радиосвязь начисляется 1 очко" (1
  point); the exchange is five digits, "Первые две цифры -- возраст
  оператора" + a 3-digit serial from 001 (age + serial, NOT the previous
  number); the multiplier is each Russian subject and each country "один
  раз за все время ... независимо от диапазона" (once, not per band);
  repeats allowed in another round, or another band in one round, 3
  minutes apart; 8 rounds of 30 min; SSB on 7 and 14 MHz. **Built
  2026-10-22:** 1 point; age (MY STATE) + serial, "15001" accepted; 40/20 m;
  RFOBL MODE for the subject multiplier; a repeat in another 30-minute tour
  from 07:00 UTC is a new QSO (TContestBase.DupeKeyTour). Not built: the
  3-minute spacing.
  NY4I 2026-10-23: phone only (SSB); CW, FM and digital are automatic X-QSOs.

- **Q137** The Russian WW Digital Contest (RDRC, `CONTEST: RUS-WW-DIGI`) is
  not in TR4W or D7: first full weekend of October 12:00-11:59 UTC; 160-10 m
  (no WARC); RTTY45 and BPSK63; RST + oblast (Russia) or RST + serial;
  points by country/continent and band; DXCC + oblast multipliers per mode
  and band. Add it as a new contest (by its id -- the enum is frozen)?
  *Parked 2026-10-22:* not a D7/D12 contest, so outside the factory's goal
  (recreate D7/D12). Kept for after contestFactory; tracked as a GitHub
  issue: https://github.com/TR4W/TR4W-D12/issues/93
  **Answer:**

- **Q138** The URC DX Territories List (unicomradio.com; 1,156 rows of
  prefix, territory and a 3-letter code) is used by no TR4W contest, D7 or
  Q98 row, and its 3-letter codes cannot be compared with ukraine.dom's
  two-letter keys. Which contest did you save it for? **Answer:** (NY4I,
  2026-10-22) the URC DX contest's rules name it: "Each station must send a
  signal report (RST) followed by a 3-letter territory code based on the URC
  Territories List" (e.g. GM2G Glasgow 599 SCO, UN8LX Qostanay 599 QTY, YO9HP
  Southern Romania 599 SRO); maritime mobile sends MMS wherever it is. TR4W
  has no URC contest, so this is a NEW-CONTEST question: add it? Its full
  rules (dates, bands, modes, points, multipliers, Cabrillo name) are needed
  -- unicomradio.com did not answer a fetch on 2026-10-22.
  **Built 2026-10-22 as `URC-DX-RTTY`** from the rules NY4I supplied that day
  (`docs/ContestRules/URC/rules.md`): the URC DX RTTY Contest,
  `uContestURCDXRTTY`, the first real contest registered by its id (no
  ContestType member; refused on multi-op). RTTY, 160/80/40/20/15/10 m; RST +
  the 3-letter code, looked up in `urc.dom` (1,156 codes, no duplicates,
  generated by `tools/urc/make_urc_dom.py`); MMS read by the class, 3 points
  and no multiplier; one multiplier per territory per band; Cabrillo
  `CONTEST: URCDX`. ADIF has no id for it, so `CONTEST_ID` is `URC-DX-RTTY`.
  Pinned by `uTestContestURCDXRTTY`.

---

## 2. Design (recommendation given; "accept" is enough)

- **Q8** Events with no `ContestType` that the code still identifies by name:
  `'TRC'`, `'PGA'`, `'EURASIA'`, `'DL-DX-RTTY'`. Give each a type and class, or
  delete the tests? *Recommended: give a type to any that is still run; delete the
  rest.*
  *Checked against D7 (2026-10-22):* none of the four was ever a D7
  ContestType; each is a name the operator typed (CONTEST TITLE/NAME, MY
  STATE), and D7 has every one of these tests (`uCabrilloExchange.pas:309-329`,
  `PostUnit.PAS:2477,3295`, `LOGSTUFF.PAS:6455,6798`). So the TRC, PGA and
  EURASIA tests stay as D7 had them. BUT two of them fed scoring that is
  now GONE: D7's `DLRTTY` arm (+5/+3 for DL in 'DL-DX-RTTY') and its
  `TRCDIGITAL` arm (10/2/1) were reachable only through the `.cfg`'s QSO
  POINT METHOD, which Q11 retired -- along with eight more cfg-only methods
  (HolyLand, PortugalDay, HamSpirit, RPX, JAKARTARTTY, XERTTY, OKOMRTTY,
  CFOQP; `LOGSTUFF.PAS:5959, 6336, 6463, 6902, 8279, 8301, 8339, 8359`).
  None was a D7 contest row. **STILL YOURS:** does Q11 stand for these ten
  (they were never D7 contests), or should each come back as a by-id contest
  class under the recreate-D7 goal?
  **Answer:**

- **Q47** Three harmless read-past-the-end shapes were kept exactly: MWC (a call
  longer than ten characters, or ending in `/`), the Region 1 Field Day (no MY
  COUNTRY), and the Region 1 RCC runnings (a one-character call scores 4). Bound
  them the next time each contest is touched? *Recommended: yes* -- no real QSO's
  score moves.
  *Detail added 2026-10-15 (re-read in the code):* each reads text without
  checking its length, copied exactly from the old code. In plain terms:

  1. **MWC** (`uContestMWC.pas:118`) -- the multiplier is a character of the
     worked call: the one before a `/`-letter suffix, else the call's last
     character. The call is copied into a 10-character buffer, then walked to
     its FULL length. A call of 11 or more characters (`PA/W1ABCD/P`) is read
     past the buffer, so the multiplier is a leftover memory byte; a call
     ending in `/` reads one past it; a call starting with `/` reads the
     string's length byte. **"Harmless" above is wrong here**: long portable
     calls are legal, so a real QSO can get a garbage multiplier -- rarely.
  2. **Region 1 Field Day** (`uContestRegion1FieldDay.pas:266`) -- doubles
     points on 160 and 10 m when MY COUNTRY starts with `G`, reading its
     first character unchecked. With no MY COUNTRY it reads a leftover byte
     (almost never `G`, so in practice no doubling). Only a station with no
     country configured is affected.
  3. **Region 1 Field Day RCC CW/SSB** (`uContestRegion1FieldDayRCCCW.pas:141`,
     the same in SSB) -- a `/P` or `/M` station scores 4, tested as "the
     position of `/P` = the call's length minus 1". For a one-character call,
     "not found" (0) equals 1 - 1, so it scores 4. Not a memory read, a wrong
     comparison, and unreachable with a real call: entry refuses
     one-character calls.
     *Revised recommendation: fix all three NOW, one small commit* -- MWC can
     touch a real QSO, each is a line or two, and Q37's ruling points the same
     way (bad input is refused or bounded, never read out of memory). MWC walks
     the whole call and never reads outside it; an empty MY COUNTRY is simply
     not `G`; RCC scores 4 only when `/P` or `/M` is actually present. The
     contest matrix confirms no frozen QSO moves before the commit.
     **Answer:** resolved (2026-10-22, design delegated): all three shapes are
     in D7 and pre-factory D12 verbatim, and they are DEFECTS, not rules -- a
     memory read has no D7 answer to recreate. Bound all three as above; the
     matrix must show no frozen QSO moving. **BUILT 2026-10-23** (5.0.29):
     MWC walks the call itself (`MWCMultiplierFromCall`; a `/` counts only
     with a character before it and a letter after; no character => no
     multiplier); an empty MY COUNTRY is not `G`; RCC CW/SSB score 4 only
     when the call ENDS in `/P` or `/M`. That last one also corrects D7's
     first-match read (`LOGSTUFF.PAS:8068`), which gave `SP/PA1AB/M` 3 --
     NY4I, 2026-10-23: *"keep the RCC /M change"*.
     Pinned by `uTestContestReadBounds`; matrix: no frozen QSO moved.

- **Q101** Thirteen typed received-exchange columns are never written or read:
  `rcvd_state`, `rcvd_county`, `rcvd_section`, `rcvd_grid`,
  `rcvd_postal_code`, `rcvd_society`, `rcvd_department`, `rcvd_rda`,
  `rcvd_park`, `rcvd_summit`, `rcvd_iota`, `rcvd_coords`, `rcvd_continent` --
  plus `snr_sent`, `snr_received` and `cty_itu_zone`. Everything they would
  hold sits in `rcvd_qth` today, and the mapper refuses to guess the type
  ("the contest factory decides"). Should each contest class fill the typed
  column for its own exchange (so an export or a query can read `rcvd_county`
  rather than parse `rcvd_qth`), or should the unused columns be deleted?
  *Recommended: the class fills them* -- it is the one place that knows
  whether a QTH is a county, a section or a grid, which is exactly the
  question Q89's ADIF STATE fix had to answer.
  **Answer:** deferred (2026-10-22): neither D7 nor pre-factory D12 had these
  columns, so filling them is not part of recreating D7/D12. Left as they
  are until contestFactory is complete;
  https://github.com/TR4W/TR4W-D12/issues/94
  **Answered by NY4I, 2026-11-19 (issue 94): DELETE them.** `my_*` is our
  station and `rcvd_*` the worked one, and a received QTH is `rcvd_qth`.
  Schema 11 removed all sixteen by a table rebuild
  (`docs/SQLITE_LOG_SCHEMA_PLAN.md` section 12o). A query by county or section
  that is wanted later is a new column with a writer, added under a new
  version.

- **Q111** (found building Q45, 2026-10-17) **IRTS scores by the EUDX table,
  but its domestic file is `ireland.dom`.** The IRTS class has always used
  EUDX's point method (10 for an EU contact, 2 for own country, ...). After
  Q45 the "in the EU" test reads the worked station's resolved region, and
  IRTS's file holds Irish counties (Northern Ireland's included) -- so for
  IRTS "in the EU" now means "sent an Irish county". Before Q45 the test
  was never false, so every IRTS contact scored as EU. Which contest is
  this, and what does its sponsor score? (WA7BNM/DXLog had no IRTS rule to
  check against in this tree.) *Needs the sponsor's rules: if IRTS is the
  Irish Radio Transmitters Society's contest scoring by Irish county, the
  EUDX point method was never its rule and the class wants its own.*
  *Checked against D7 (2026-10-22):* D7 HAD an IRTS arm --
  `IRTSQSOPointMethod` (`LOGSTUFF.PAS:7195-7225`): EI/GI working EI/GI 8 CW /
  4 phone; EI/GI working others 2/1; others working EI/GI 8/4; others
  working non-EI/GI 0, no mult. D7 git `a5d4b475` ("4.95.6 add EUDX contest")
  overwrote the IRTS row with EUDX's values in the same edit, orphaning that
  arm. So D7 as SHIPPED scored every IRTS QSO 10 (its EU test was never
  false); pre-factory D12 the same. Today (after Q45) it scores 10/5/3/2.
  The only outside source is an N1MM UDC (G4OGB 2017: CW 8, SSB 4, workable
  EI/EJ/GI/MI/2I), agreeing with D7's own arm; no current IRTS rules found
  (irts.ie gave none on 2026-10-22). **STILL YOURS:** (a) D7 as shipped (10
  for everything), or (b) D7's own IRTS arm, which the 4.95.6 edit clobbered
  by mistake? *Recommended: (b).*
  **Answer:**

- **Q112** (found building FD-DX, 2026-10-17) **Field Day's "`DX` from a
  sectioned station is refused" holds only when TYPED.** Measured: typed
  entry already refuses `2A DX` from W1AW / VE3ABC (and `1D DX` from KH6),
  because `arrlsect.dom` has no `DX`. A record that arrives another way
  (ADIF import, a peer, Rescore) is not refused -- the same shape as Q107.
  *Recommended: Field Day's CreditsWorkedStation returns False (logged,
  scores 0) when the QTH is DX and the station's country has ARRL/RAC
  sections, through the one predicate the way Q107 did it.*
  **Reworded 2026-10-18:** NY4I asked why Field Day would refuse DX -- it
  does not: the matrix pins DL1ABC "1D DX" as accepted (ARRL-FD.matrix:205)
  and "1D MX" from a DX station as refused. The question is only a
  SECTIONED station (W/VE/KH6) whose logged exchange is DX.
  **Answer:** (NY4I, 2026-10-18) *"on import if W1AW has 1D CT, that is an
  import error to stop the import (all or nothing)."* -- read as W1AW with
  **1D DX** (1D CT is a valid Connecticut section; confirmation asked): a
  Field Day record that would be refused if typed is an ADIF IMPORT ERROR
  and the whole import is rolled back (the atomic import of log-db ruling
  2). Not built yet. Peers and Rescore are not covered by this answer.
  *Peers and Rescore, resolved 2026-10-22 by the D7/D12 baseline:* D7
  refused only what was typed; a record from a peer or a rescore was
  accepted. That stands -- only your import ruling is added.
  **The mechanism is BUILT 2026-10-23, for one rule:** `TContestBase.
  LoggedQSORefusal` ('' accepts) is asked of every record by
  `MainUnit.ImportFromADIF` before it joins the one-transaction batch; the
  first refusal stops the import with NOTHING written and is reported through
  `ReportNothingImported` (record number, call, band, mode, time, reason).
  Its first statement is RTC's serial 0 (sent or received). **What is left of
  Q112:** Field Day's sectioned-station `DX` (Field Day states no
  `LoggedQSORefusal` yet), and the broader "a record typing would refuse" --
  the format parsers' refusals and the class rules in `ParseReceivedExchange`
  (Q115's grid requirement among them) are not re-asked on import. The binary
  `.TRW` import does not ask it either.

- **Q113** (found building Q9, 2026-10-17) **Edited message memories are
  lost on restart.** `uLogStore` writes every memory to the log's `message`
  table at close, and NOTHING reads that table back (no read of it anywhere;
  `uEditMessageForm`'s comment that says "that is where they come back from"
  is wrong). Q9 now keeps an edited CQ memory across a contest re-select
  within one run. Restoring at open needs a rule: the table holds the
  contest's DEFAULTS too, so restoring everything would pin a default built
  from an old MY STATE. *Recommended: store only memories the operator
  edited (a flag per row), and restore only those at open.*
  **Answer:** resolved by the D7/D12 baseline (2026-10-22): D7 kept an
  operator's edit across restarts -- `uEditMessage.pas:236/249` wrote it to
  the contest `.cfg`'s `[Messages]` section and `LogCfg.ReadInConfigFile`
  re-applied it at start-up; pre-factory D12 did the same
  (`uEditMessageForm.pas:369`). Recreate that in the SQLite file, as
  recommended: flag edited rows, restore only those at open, the edit
  winning over the default. ~~To build.~~ **Built 2026-10-23** (both citations
  re-checked first). Log schema 4 adds `message.edited`. The Q9 latch now covers
  the EX bank and the captions as well, so a re-selection and a restart follow
  one rule. The restore runs at the end of `LogStoreApplyContestConfig`, after
  the contest has set up its defaults. Pinned by `uTestOperatorCQMemory`.
  Detail: `docs/SQLITE_LOG_SCHEMA_PLAN.md` section 12i. CLOSED.

- **Q114** (Q37) **ALRS-UA1DZ Cup: is its exchange a grid?** Its QTH is
  parsed as a domestic QTH, taken as typed, and then used as a GRID for
  distance -- but an RDA entrant's QTH is a district code. A sponsor
  question: what does an ALRS entrant send?
  **Answer:** resolved by the D7/D12 baseline: D7 (`VC.pas:3589`,
  `LOGSTUFF.PAS:6160-6206`) takes the exchange as a GRID for distance, and
  for an RDA-counting entrant the same AA99 token is the district
  multiplier (`LOGDOM.PAS:251`). `uContestALRSUA1DZCup` matches; no ALRS
  rules are saved. No change (Q116 settles a distance that cannot be
  read). CLOSED.

- **Q116** (Q37) **What should "no distance" score?** After Q37 a malformed
  grid has no distance, and each distance table then pays its CLOSEST
  bucket: Cup RF 35 points (a QSO with no QTH at all gets 1), Tesla 10.
  *Recommended: no distance = 0 points (and no multiplier) -- a QSO whose
  grid cannot be read cannot have earned a distance-based score.* Typed
  entry already refuses a malformed grid; this matters for imports and old
  logs. (Q37's import half -- which field holds the received grid differs by
  contest, e.g. ARRL Digi imports GRIDSQUARE into DomesticQTH but scores from
  QTHString -- is not built until this and that are settled.)
  **Answer:** (NY4I, 2026-10-18) *"A malformed grid would have to be
  malformed on import but yes we cannot calculate anything for it."* --
  no distance = 0 points and no multiplier, as recommended. Not built yet.

- **Q117** (Q81) **Old Connecticut counties.** CT's 8 counties became 9
  planning regions; `in7qpne_cty.dom` maps three old county codes onto
  regions (HARCT and TOLCT -> Capital, NHVCT -> Naugatuck), which is not
  one-to-one. Batch C copied that mapping into `neqso.dom` / `neqsow1.dom`
  so the files agree. Keep the old codes as aliases, or refuse them? (Also:
  the display name `Lower CT Rivier` has a typo, kept as is for now.)
  **Answer:** (NY4I, 2026-10-18) *"Keep for historical review of an old
  file on windows"* -- the old county codes stay as ALIASES of the planning
  regions, so an old log still reads. That is what in7qpne_cty.dom,
  neqso.dom and neqsow1.dom already do (Batch C); nothing to build. CLOSED.

- **Q119** (Q98 design, 2026-10-17 -- needed BEFORE Q98's mechanism stage)
  **Is a QSO that Q107's host-area rule refuses also an automatic X-QSO?**
  Q98 makes an off-band or off-mode QSO an X-QSO in the log and in the
  export (`X-QSO:` in Cabrillo). Q107 already logs an out-of-area x
  out-of-area QSO with 0 points and no multiplier -- but today it exports as
  a plain `QSO:` line. Same question for Q112 (Field Day DX) if you rule it
  in. *Recommended: yes -- one rule: "logged, scores nothing, not this
  contest's QSO" is exactly what X-QSO says to a log checker, and Q51 says
  an X-QSO is in the log for the other station's sake.*
  **Answer:** resolved 2026-10-22 (design delegated): yes. D7 had no X-QSO
  at all, so it gives no answer; Q107 (yours) already makes such a QSO
  score nothing, and X-QSO is how Cabrillo says so to a log checker. One
  rule with Q98's off-band case. ~~To build with Q98's mechanism.~~ **Built
  2026-10-23** (NY4I re-ruled it for building the same day): `QSOIsOffContest`
  asks the existing `CreditsWorkedStation` (party base, 7QP, NEQP, IN7QPNE)
  of an object that `HasStation`; record readers get the session's object
  through `uContestRegistry.LoggedQSOContest`. Pinned in
  `uTestContestGeorgiaQP.Test_GeorgiaRealEngineOutOfState`. Q112 (Field Day
  DX) is NOT in it -- Field Day states no `CreditsWorkedStation`.

- **Q120** (Q98, 2026-10-17) **Bands and modes for every contest -- a CSV
  to fill: `docs/Q98_CONTEST_BANDS_MODES.csv`** (one row per contest;
  DXLog's BANDS/MODES and WA7BNM's Bands/Mode side by side; a proposed band
  list where both agree; empty `your_bands` / `your_modes` columns). Rows
  that need you sort first: **24 with no source** (AP Sprint, ARCI, County
  Hunter, General QSO, Grid Loc, JA Long Prefecture, NZ Field Day, OZCHR x2,
  OZHCR VHF, QCWA Golden, R9W-UW9WK Memorial, Radio Memory, Radio YOC,
  Region 1 FD x3, RF VHF FD, South American WW, SRR Junior, Ten-Ten, UCG,
  Ukraine Championship, WWL), **4 where the sources disagree** (CIS,
  Michigan 6 m?, NAQP RTTY 160 m?, North Carolina QP 160/6/2 m?; also RSGB
  1.8 CW vs CW+SSB and WRTC's WA7BNM id pointing at IARU HF), and 31 where
  WA7BNM's wording needs a reading. Leave a row blank and the proposal (or
  the both-agree value) is used. Plus five yes/no rulings:
  (a) is FM credited in a PHONE contest (TR4W keeps FM as its own mode)?
  (b) is an unknown digital submode credited? *proposed yes*;
  (c) is CQMM CW only? (both sources say so; TR4W scores phone today);
  (d) does ARRL Digi exclude RTTY?;
  (e) General QSO and POTA state EVERY band and mode explicitly? *proposed yes*.
  **Answer:** (a) NY4I, 2026-10-22: *"FM is not valid in CQ WW SSB. just
  ssb."* CQ WW SSB credits SSB only, and an FM QSO is an automatic X-QSO.
  Built on q98-s1-cqww and merged into contestFactory 2026-10-23
  (`TContestCQWWSSB.UsesMode`, pinned by `uTestAutomaticXQSO`'s 2 m FM check). The same reading applies
  wherever a sponsor's rules say SSB; a contest whose rules say "phone" is
  read from its own rules. (b)-(e) and the CSV are still open.
  **(b)-(e) and the CSV, resolved 2026-10-22** (recreate D7/D12; a CURRENT
  rule wins only when unambiguous -- NY4I that day). Measured: D7 and
  pre-factory D12 have identical contest tables, and D7 restricted NO band
  or mode at the contest level except RTC (`LOGSTUFF.PAS:7608-7622`); some
  point arms paid 0 off their bands (CQMM/WRTC off 80-10, WAE/SAC on 160,
  `case Band` arms with no `else`). The per-row D7 evidence (file:line for
  each contested row) goes into `docs/Q98_CONTEST_BANDS_MODES.csv` when Q120
  is built.
  - **No-source rows (24) and disagreeing rows (CIS, Michigan, NAQP RTTY,
    NC QP):** every band and mode, as D7. NC QP's digital stays in (D7
    scores it 5 on purpose, `:6717`).
  - **Both-agree rows (80):** the proposal stands -- the rules adding to D7;
    none contradicts something D7 scored on purpose.
  - **Single-source rows that would drop a band D7 scored on purpose:**
    D7 stands -- UA4W keeps 160 m (`:7880-7896`); ARRL VHF Jan/Jun/Sep keep
    24 GHz and Light (`:6136,6154`); European VHF keeps 432 MHz-24 GHz
    (`:6807-6815`); Gagarin Cup keeps 2 m and 2.3 GHz (`:8202-8205`); ARRL
    FD and Winter FD credit FM as phone (`Mode in [Phone, FM]`, `:6077`).
  - **(b)** yes -- D7 never read the submode in scoring, so every digital
    QSO counted.
  - **(c) CQMM:** D7 (`:8211-8230`) credits phone; no current CQMM rules
    were found (the CWJF site did not resolve; only a 2017 mirror and a 2026
    newsletter without rules). Not unambiguous, so D7 stands: phone counts.
    **Superseded 2026-12-28:** NY4I supplied the current rules, "Only CW". CW only.
  - **(d) ARRL Digi:** the rules win -- ARRL's current published rules
    (Digital-Rules.pdf, v1.1, 08 Feb 2022), rule 2.2: *"Use any digital mode
    (excluding RTTY) that supports the contest's 4-digit grid square
    exchange"*; rule 2.1: 160, 80, 40, 20, 15, 10 and 6 m. RTTY becomes an
    X-QSO (the corpus `arrl_digi` RTTY QSO moves -- an intended divergence).
  - **(e)** yes -- General QSO and POTA state every band and mode (D7: one
    point, no gate).
  CLOSED.

### Raised 2026-10-19

- **Q127** Cabrillo names that differ from the sponsor's tag on UA9QCQ
  (the log robot these sponsors use), not done with the 18 WA7BNM renames:
  OZCHR and OZCHR-TEAMS -> `RRTC`; REGION 1 FIELD DAY-RCC-CW / -SSB ->
  `FD-RCC-CW` / `FD-RCC-SSB`; RF-CUP-DIG -> `SRR-CUP-DIGI`; GAGARIN-CUP ->
  `GC` (WA7BNM agrees). Only the CONTEST: line changes (TR4W never reads a
  Cabrillo name back). *Recommended: yes.* **Answer:** resolved by the
  D7/D12 baseline (2026-10-22): D7 wrote `ContestTypeSA` for all six (blank
  CABName, `PostUnit.PAS:2192`), which is what the classes write today.
  UA9QCQ's tags are a log robot's, not the sponsors' current rules, so
  OZCHR, OZCHR-TEAMS, the two RCC field days and RF-CUP-DIG keep D7's names.
  GAGARIN-CUP -> `GC` follows your 2026-10-19 WA7BNM renames (WA7BNM agrees).
  To build: GC only. **BUILT 2026-10-23** (5.0.29): `GetCabrilloName` =
  `GC`, stored and ADIF id stay `GAGARIN-CUP`; a row in
  `Test_WA7BNMCabrilloRenamesMoveOnlyTheCabrilloName`; the matrix moved
  only GAGARIN-CUP's three `CONTEST:` lines (re-frozen).

- **Q128** Polish "Kill CW" (`rc_killcw`): its text was codepage-damaged in
  D7. The bytes recover as "Przełącz CW" (switch CW); D7's shipped Polish
  menu (Alt+K) reads "Zakończ CW" (end CW). Which? **Answer:** PARKED
  (NY4I, 2026-10-22: i18n is reviewed after contestFactory is complete, with
  Weblate).

- **Q129** "Ping [SERVER ADDRESS]" (`RC_PING`) is a Tools menu caption; TR4W
  fills in the configured server address itself, so it is not a command and
  stays translatable. The reviewed translations kept theirs. An earlier
  machine pass put the English text into seven fuzzy catalogues (el fi fr nl
  pt pt_BR zh_CN), most of whose previous text was broken anyway.
  *Recommended: leave them; a translator fixes them on review.* **Answer:**
  PARKED with Q128 (i18n after contestFactory).

- **Q130** Two typos in REVIEWED Spanish entries: `tc_repeating`
  "AvPàg/RePàg" -> "AvPág/RePág"; `tc_improperdomesitcqth` "Impropìo QTH
  domertico!!" -> "Impropio QTH doméstico!!". *Recommended: fix.*
  **Answer:** (NY4I, 2026-10-22) *"proposed changes accepted"* -- both fixed in
  `i18n/tr4w_es.po`, the old text kept in a dated `#` note on each entry.

---

## 3. Awaiting only your yes

Each carries a **Proposed answer** with its source. "Yes" (or "yes to all")
closes it; anything else reopens it.

- **Q23** CUP RF: the Cabrillo writer takes the QSO's own QTH for the CW and
  SSB runnings but not for CUP RF DIGITAL. Intended?
  You asked (2026-10-16): *"Do you mean the QSO record in cabrillo or the
  contest header?"* -- **the QSO line**: the RECEIVED exchange's QTH column
  (his grid), not the header. D7's `postunit.pas` picked that column's text
  in two steps: with domestic multipliers on, the typed QTH when LITERAL
  DOMESTIC QTH is TRUE, else the matched domestic value; then
  `if Contest in [CUPRFCW, CUPRFSSB]` forced the typed QTH. DIGITAL was left
  out of the second step -- but all three runnings set LITERAL DOMESTIC QTH
  = TRUE, so the first step already gave DIGITAL the typed QTH. **The
  difference never reached a file.** Today the three classes call the same
  writer (`CabrilloReceivedQSONumberQTHShort`), and the frozen matrix's QSO
  lines for CUPRFCW and CUPRFDIG are identical (`0101 CT`).
  **Proposed answer:** no change; close.
  **Answer:** resolved by the D7/D12 baseline (2026-10-22): D7's output was
  the same for all three runnings, and so is today's. No change. CLOSED.

- **Q40** *Reworded 2026-10-16.* Your answer: IN7QPNE has no rules of its
  own -- it is an umbrella; the open item was whether a rover in, say, New
  England uses IN7QPNE or NEQP. **Answered by the sponsor's page: NEQP** --
  IN7QPNE is for stations outside all four areas (Q104, answered yes: New
  Contest enforces it). So a rover's county list and cap always come from its own
  party, and only the per-party county-line limits are left:
  **Proposed answer:** each party states its own. **7QP: 4** (the figure on
  record in design section 8.2r; 7qp.org refused the connection today, so it
  was not re-read). **NEQP (New England -- not Nebraska, see Q104): no
  maximum, stated explicitly** -- neqp.org/rules:
  *"County line QSOs should be logged as two separate QSOs"*, and no limit is
  given. (Indiana and Delaware already state 2.)
  *NEQP rovers, re-read 2026-10-23 (neqp.org/rules):* "Mobiles count QSO
  points per county and multipliers from all counties (counted once)";
  "Mobiles that change counties are considered to be new stations" and "can
  be worked for both multiplier and QSO Point credit"; "County line QSOs
  should be logged as two separate QSOs". No limit on county-line QSOs or on
  re-working a rover in a new county. The FAQ NY4I supplied says nothing on
  rovers or county lines. So NEQP: no cap, confirmed. 7QP's 4 is still not
  re-read.
  **Answer:**

- **Q26** WAG: an imported record with no `DOK` keeps its received RST (`599`) as
  the QTH. Should it be empty?
  **Proposed answer:** SETTLED BY Q3 (the log stores only what the operator
  stated) and Q13 (an import keeps the record): an imported WAG record with no
  DOK has an EMPTY QTH -- an RST is not a DOK.
  **Answer:** resolved 2026-10-22 by your own Q3 and Q13 rulings, as
  proposed: an empty QTH. CLOSED.

- **Q10** May a `ContestType` nobody runs be deleted instead of given a class?
  *Recommended: yes, with the list shown to you first.*
  **Proposed answer (NY4I asked 2026-10-15: "could we have a hybrid to refer
  this ContestType question to a generic class?"):** yes, and the registry
  already does half of it -- ContestIdentity falls back to a plain
  TContestBase for a ContestType with no class (DUMMYCONTEST today), and never
  returns nil. The hybrid: a contest nobody runs keeps its enum member and its
  ContestTypeSA spelling (old logs and .cfg files still open) but its own
  class is DELETED, and it resolves to one named generic class
  (TContestRetired) instead of the bare base. That class names itself by the
  ContestTypeSA spelling, logs and exports ADIF, writes no Cabrillo, is not
  on the New Contest list, and scores one point per QSO with no multipliers.
  The cost, stated plainly: the contest's ADIF CONTEST_ID, Cabrillo name and
  display name lived in its class and go with it (ADIF then omits
  CONTEST_ID); rescoring an old log gives the generic score, not the
  sponsor's; its matrix record is re-frozen once; and its rules survive only
  in git history and the D7 tree. Candidates are listed to you before any
  class is deleted.
  *Checked 2026-10-22 against the recreate-D7 goal:* D7's New Contest list
  offered EVERY ContestType (`uNewContest.pas:206`, `Succ(DUMMYCONTEST) to
  High`), and every member has its own class today except DUMMYCONTEST.
  So `TContestRetired` is not needed and is not built. That conflicts with
  two of your earlier answers, neither yet built: **Q53** retired MINITEST
  as a duplicate of MINI80 -- but D7's MINITEST is its own contest row
  (`VC.pas:3489`, writes `MINITEST`); **Q102** retired SOUTHAMERICANWW --
  D7's own contest (`LOGSTUFF.PAS:7571`). Both still work today.
  **STILL YOURS:** withdraw the Q53 and Q102 retirements (keep both, as
  D7), and close Q10 as "nothing is retired"? *Recommended: yes.* (Locust
  and SA Sprint stay hidden behind "Show inactive contests" -- your Q59
  ruling, a list choice; both remain full contests.)
  **Answer:**

- **Q88** The NA Sprint CW and RTTY rows name different domestic files:
  CW uses `naqp`, RTTY uses `s49p8`. Both are the same sprint exchange
  (states, provinces, NA). Is one of them wrong, and which file should
  both use?
  **Proposed answer:** From the sponsor (researched 2026-10-14): the sprint
  counts the 50 states, DC and 14 Canadian provinces and territories. `naqp`
  has 12 provinces and `s49p8` has 49 + 8, so **both are wrong**: one
  corrected file, used by both.
  *Check before saying yes (dom cross-check, 2026-10-15):* DXLog's NAQP and
  NA Sprint files count **13** VE multipliers (NL/LB/NF as one; NT, NU, YT
  separate), not 14, and no TR4W file accepts a typed `NT` at all. See
  `docs/DOM_CROSSCHECK_FINDINGS.md`.
  **Answer:** resolved by the D7/D12 baseline (2026-10-22): D7 loads `naqp`
  for NA Sprint CW and the SSB Sprint, `s49p8` for NA Sprint RTTY
  (`VC.pas:3498-3500`); today's classes load the same files, byte-identical
  to D7's. The 2026-10-14 sponsor research was never saved, and DXLog is a
  mirror, so nothing unambiguous overrides D7. No change. (Correction: "no
  TR4W file accepts NT" was wrong -- `s49p8.dom` and the unused
  `SSBSPRINT.DOM` both do.) If the NCJ rules are saved later,
  `SSBSPRINT.DOM` (50 + DC + 14 VE) is the ready candidate. CLOSED.

- **Q95** Croatian counts ITU zones but looks zones up with CQ zones, so it
  exports `<ITUZ:2>05` for W1AW (whose CQ zone is 5; its ITU zone is 8).
  CW Open is the reverse (CQ zones over an ITU lookup). Defects? Which
  system does each sponsor want?
  *Recommended: Croatian ITU throughout; check CW Open's rules.*
  **Proposed answer:** From the sponsors (researched 2026-10-14): Croatian
  (9A) uses **ITU zones** in the exchange and the multipliers, so the CQ
  lookup is the defect. CW Open has **no zones**: serial + name, and the
  multiplier is each call once per session, so TR4W's 40 CQ-zone multipliers
  are a scoring defect.
  **Answer:** resolved by the D7/D12 baseline (2026-10-22): both classes
  match D7 -- Croatian's ITU multipliers on a CQ lookup (`FCONTEST.PAS:302`)
  and CW Open's call multiplier with CQ zones are D7's own rows
  (`VC.pas:3455, 3581`). The sponsor research cited above was never saved,
  so it is not an unambiguous current rule. No change; a fix follows only
  if a sponsor's current rules are saved. CLOSED.
  **Update 2026-11-11 (issue 277), CW Open only:** the sponsor's current
  rules (https://cwops.org/cwops-tests/cw-open, read 2026-11-11 during the
  issue 277 label work) say "For each session, each different call sign is
  a multiplier the first time it is worked in that session" and "the total
  number of multipliers in your log is the number of different call signs
  logged"; zones are never mentioned. `[DXLog CWOpen.txt]` (updated
  2026-10-19) agrees: one multiplier, `MULT1_TYPE=CALLSIGN`,
  `MULT1_COUNT=ALL`, 1 point a QSO, `DOUBLE_QSO=PER_BAND`. A definitive
  current rule overrides D7, so `TContestCWOpen` no longer counts zones (the
  base answers no zone multiplier); its zone mode stays ITU. The full page
  is NOT yet saved under `docs/ContestRules/` -- save it there. The Croatian
  half of Q95 is unchanged.

---

## 4. Already answered (for reference)

| Q              | Answer                                                                                                                                                                                                                                                                   | Where it landed                                                                                                                                    |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q4             | Retire all seven shared-set settings at the endpoint; user-defined contests to be revisited another way                                                                                                                                                                  | M10                                                                                                                                                |
| Q6             | POTA becomes a contest class, treated like General QSO                                                                                                                                                                                                                   | `TContestPOTA`, 2026-10-13 (design 8.2o)                                                                                                           |
| Q11            | Delete the QSO-POINT-METHOD-only arms at M10                                                                                                                                                                                                                             | M10                                                                                                                                                |
| Q28            | Station facts default from station config, overridable per contest                                                                                                                                                                                                       | design 7.12; LANDED 2026-10-13 (`TMySettings.Resolved*`); UA4W's class 2026-10-14 (design 8.2p)                                                    |
| Q33            | RSGB 1.8 gets a read-only new-multiplier answer                                                                                                                                                                                                                          | design 7.13; its class 2026-10-14 (design 8.2p)                                                                                                    |
| --             | IN7QPNE is a composite of IN/7QP/NE/DE; Delaware becomes a contest                                                                                                                                                                                                       | design 7.14; Delaware 2026-10-14 (8.2q); the composite `TContestIN7QPNE` 2026-10-14 (8.2r; Q77-Q84)                                                |
| Q1             | Field Day has no multipliers; DX is never an ARRL section                                                                                                                                                                                                                | M2                                                                                                                                                 |
| Q2             | No interim fix for the rotated point-method spellings                                                                                                                                                                                                                    | design 7.2                                                                                                                                         |
| Q3             | The log stores only what the operator stated                                                                                                                                                                                                                             | M2a (decided under delegation)                                                                                                                     |
| Q5             | Salmon Run W7DX bonus: implement                                                                                                                                                                                                                                         | M6                                                                                                                                                 |
| Q12            | `TContestFixedPoints` retired, `FixedModePoints` kept                                                                                                                                                                                                                    | M3                                                                                                                                                 |
| Q14            | Out-of-state works only the host state; `nc_cty.dom` = 100 counties                                                                                                                                                                                                      | M5b                                                                                                                                                |
| Q19            | No Sweepstakes QSO without a precedence (refused)                                                                                                                                                                                                                        | M5b                                                                                                                                                |
| Q20            | FD DX exports `CLASS` as logged, `SRX_STRING` `1D DX`, never `ARRL_SECT`                                                                                                                                                                                                 | M5b                                                                                                                                                |
| Q21            | Night rules read the QSO's recorded time                                                                                                                                                                                                                                 | after M4                                                                                                                                           |
| Q25            | FD DX import is not a section                                                                                                                                                                                                                                            | M5b                                                                                                                                                |
| Q39            | A contest never writes a station setting                                                                                                                                                                                                                                 | design 7.11 (decided); LANDED at M9a for MY STATE (Q57 is MY ZONE)                                                                                 |
| --             | Out-of-state x out-of-state in a QSO party: refuse with an error                                                                                                                                                                                                         | M5b                                                                                                                                                |
| --             | Off-band QSO: logged, 0 points, no mult, no need-mult hint, not a dupe                                                                                                                                                                                                   | 1e4f66f9 (points, mults); M8 (dupes, hints)                                                                                                        |
| --             | QRP = our power; last touch point wins; may change mid-contest with a reminder                                                                                                                                                                                           | Idaho, design 7.6; LANDED at M9b (the summary writes the one setting, a change with QSOs rescores and shows a notice)                              |
| --             | The New Contest drop-down shows the display name                                                                                                                                                                                                                         | M9b (Q52 settles the words)                                                                                                                        |
| --             | Inactive contests go at the bottom of the drop-down (SA Sprint, Locust)                                                                                                                                                                                                  | M9b (`IsActive`; Q59 asks for others)                                                                                                              |
| --             | ALL ASIAN SSB is `ALL-ASIAN-DX-PHONE`                                                                                                                                                                                                                                    | e1c6f873                                                                                                                                           |
| --             | RSGB RoPoCo: an ADIF record is the SSB running's when its mode is phone (one ADIF id, `RSGB-ROLO`)                                                                                                                                                                       | M7b batch 2 (decided under delegation, design 8.2k)                                                                                                |
| Q18            | JW-FD: CW 5 / phone 3 everywhere, Oceania only; own branch not a multiplier                                                                                                                                                                                              | F26 build list (C)                                                                                                                                 |
| Q50            | A Russian call's oblast: `RussianID` of the country, one helper                                                                                                                                                                                                          | M11, 2026-10-15                                                                                                                                    |
| Q60            | Off time 60 for CQ WW (CW, SSB, RTTY), 30 elsewhere incl. IARU HF                                                                                                                                                                                                        | `a7e8fe41`                                                                                                                                         |
| Q87            | IN7QPNE prompt names the four areas                                                                                                                                                                                                                                      | `ed4ad807`                                                                                                                                         |
| Q90            | A slash suffix is a county rover only in a state QSO party                                                                                                                                                                                                               | `bb07fd06`                                                                                                                                         |
| Q91            | Delete `logddx.pas` and `logmenu.pas`                                                                                                                                                                                                                                    | `32bcadb9`                                                                                                                                         |
| Q92            | Option 2: shapes become named helpers each class calls                                                                                                                                                                                                                   | M11 S9                                                                                                                                             |
| Q93            | Moot under Q92                                                                                                                                                                                                                                                           | --                                                                                                                                                 |
| Q94            | Answered by Q90                                                                                                                                                                                                                                                          | `bb07fd06`                                                                                                                                         |
| Q96            | CQ WW CW fills the zone, like SSB and RTTY                                                                                                                                                                                                                               | `c9caaa08`                                                                                                                                         |
| Q46            | Ten-Ten: 2 points with a 10-10 number, 1 without                                                                                                                                                                                                                         | F26 build list C11 (not built)                                                                                                                     |
| Q56            | A contest's sent state stands for the whole session                                                                                                                                                                                                                      | design 8.2m (already built)                                                                                                                        |
| Q75            | Delaware: WA7BNM id 240; the log address from the sponsor's page                                                                                                                                                                                                         | built                                                                                                                                              |
| Q81            | NEQP: state-first abbreviations and CT planning regions; `neqso.dom` to be brought into line                                                                                                                                                                             | built 2026-10-17 (`neqso.dom`/`neqsow1.dom` = in7qpne_cty.dom's 68 NE entries)                                                                     |
| Q7             | Base + CW/SSB children only where the pair is one rule today                                                                                                                                                                                                             | design rule; Q43 lists the pairs                                                                                                                   |
| Q9             | An edited CQ memory survives re-selecting the contest                                                                                                                                                                                                                    | built 2026-10-17 (in a session; the edit is still lost on restart -- the `message` table is never read, reported)                                  |
| Q37            | A malformed grid is refused at entry (and import); the read made safe                                                                                                                                                                                                    | read made safe: built 2026-10-17; entry: already so for every grid parser (ALRS and the RST-only parsers reported); import: not built (finding)    |
| Q13            | A logged QSO is scored from its record, never from live state (radio mode, operator)                                                                                                                                                                                     | rule; audit found A1-A3, B, C, E1-E2 (not fixed)                                                                                                   |
| Q44            | RTC, CQMM, WRTC state their bands; off-band/off-mode QSOs score 0, are not in HamScore's QSO counts, but advance the serial                                                                                                                                              | not built                                                                                                                                          |
| FD-DX          | `DX` from a W (or other sectioned) station is refused; a DX station is still `1D DX`                                                                                                                                                                                     | entry: already so (measured 2026-10-17); import/logged: proposal below, not built                                                                  |
| Q30            | Winter FD: `MX` is a section (Cabrillo, SRX_STRING, ARRL_SECT), as D7 does                                                                                                                                                                                               | already so; no change                                                                                                                              |
| Q31            | `Missing precedence (Q A B U M S)` is acceptable wording                                                                                                                                                                                                                 | already so                                                                                                                                         |
| Q38            | Winter FD has no DXCC multiplier (D7 tracked one but never scored it)                                                                                                                                                                                                    | built 2026-10-17                                                                                                                                   |
| Q32            | Missouri peak-hour bonus is real; computed from each QSO's logged time over the whole log, cap 250                                                                                                                                                                       | built 2026-10-17                                                                                                                                   |
| Q29            | Out-of-state works only the host state: true for QSO parties in general                                                                                                                                                                                                  | already so                                                                                                                                         |
| Idaho-DC       | DC is not a state, so not an Idaho multiplier                                                                                                                                                                                                                            | already so                                                                                                                                         |
| Idaho-cfg      | No `.cfg` in `target/dom` -- the Idaho and Delaware templates deleted                                                                                                                                                                                                    | done 2026-10-15                                                                                                                                    |
| Q17            | Moot: Locust is retired                                                                                                                                                                                                                                                  | --                                                                                                                                                 |
| Q36            | Moot: Locust is retired                                                                                                                                                                                                                                                  | --                                                                                                                                                 |
| Q24            | FOC reads N1MM's APP_N1MM_EXCHANGE1 only when the record's CONTEST_ID is FOC's                                                                                                                                                                                           | not built; needs N1MM's id spelling                                                                                                                |
| Q65            | MY CALL is a station fact a contest may override; the contest's call lives in its database                                                                                                                                                                               | not built (own stage)                                                                                                                              |
| Q74            | Cabrillo LOCATION is seeded from the station at New Contest time and stored in the contest; the seed is the ARRL section for W/VE, `DX` otherwise (Q79)                                                                                                                  | not built                                                                                                                                          |
| Q68            | On reopen, the station-fact rows are applied before the contest row                                                                                                                                                                                                      | not built                                                                                                                                          |
| Q76            | ADIF `STATE` is the worked station's state, `MY_STATE` ours -- fix the host-state export                                                                                                                                                                                 | built `35986731` (with Q89)                                                                                                                        |
| Q82            | IN7QPNE county-line count left as is; future fix                                                                                                                                                                                                                         | issue #85                                                                                                                                          |
| Q84            | A party's DX-multiplier test ignores case (files unchanged)                                                                                                                                                                                                              | built 2026-10-17                                                                                                                                   |
| Q77            | IN7QPNE per-party score: deferred                                                                                                                                                                                                                                        | issue #86                                                                                                                                          |
| Q78            | IN7QPNE cross-party scoring view: deferred with Q77                                                                                                                                                                                                                      | issue #86                                                                                                                                          |
| Q98            | Every contest states its bands and modes; an off-band/off-mode QSO is logged, scores nothing, and is an automatic X-QSO in the log and the export (flag OR off-band)                                                                                                     | S1 BUILT 2026-10-22 (q98-s1-cqww; design 8.2v "S1 as built"): the mechanism, the ratchet, Lint-XQSOReads; CQ WW CW/SSB/RTTY state theirs |
| Q41            | ARRL VHF runnings named ARRL-VHF-JAN/JUN/SEP; all three get June's set-up                                                                                                                                                                                                | built                                                                                                                                              |
| Q62            | POTA: the worked station's DXCC from its callsign; our MY_DXCC and MY_STATE from our park                                                                                                                                                                                | built                                                                                                                                              |
| Q57            | CQ WW RTTY messages built without writing MY ZONE                                                                                                                                                                                                                        | done with 7.12                                                                                                                                     |
| Q63            | "Activator" stays untranslated -- a universal POTA term                                                                                                                                                                                                                  | no change                                                                                                                                          |
| Q72            | Delaware: 160-10 m without WARC plus 6 m and up through light ("DC to daylight")                                                                                                                                                                                         | already so; no change                                                                                                                              |
| Q85            | 7QP excludes WARC (and the sponsor scores digital 4)                                                                                                                                                                                                                     | built (WARC 2026-10-16; digital 4 2026-10-17)                                                                                                      |
| Q86            | Minnesota is the only HamScore QSO party; its flag is right                                                                                                                                                                                                              | no change                                                                                                                                          |
| Q83            | Online-score posting and HamScore are separate permissions; WRTC and IN7QPNE neither (WRTC amended by Q55)                                                                                                                                                               | split not built; WRTC as built                                                                                                                     |
| Q69            | MY ZONE is the CQ zone; ITU-zone contests read MY ITU ZONE                                                                                                                                                                                                               | not built (own step)                                                                                                                               |
| Q71            | RSGB 1.8, ARRL 160, CQ 160 credit 160 m only; UA4W prompt uses TC_ENTERYOURRDAIDORGRID                                                                                                                                                                                   | built 2026-10-17                                                                                                                                   |
| Q58            | WRTC is named "World Radiosport Team Championship" (display and friendly name)                                                                                                                                                                                           | built                                                                                                                                              |
| Q15            | NRAU Cabrillo names become WA7BNM's NRAU-CW / NRAU-SSB; ADIF keeps NRAU-BALTIC-*; sponsor times                                                                                                                                                                          | built (names); times are Q99                                                                                                                       |
| Q16            | SSB Sprint is "North American SSB Sprint"; NA-SPRINT-SSB stays; gains the North American country multiplier                                                                                                                                                              | built                                                                                                                                              |
| Q22            | PACC: both exchanges, one per station (PA receives either); a PA entrant's sent column must be its province, not a serial                                                                                                                                                | built                                                                                                                                              |
| Q61            | ASSISTED, BAND, MODE, OPERATOR: one value each, in the contest database                                                                                                                                                                                                  | built 2026-10-17 (and both latent defects); factory check's frozen headers owed a re-freeze                                                        |
| Q54            | WFD writes FM as FM (proposal reversed); HamScore asks the contest's mode spelling; one corpus divergence                                                                                                                                                                | built                                                                                                                                              |
| Q34            | Rover county/grid per QSO, set by a call-window command; sketched for later                                                                                                                                                                                              | issue #87                                                                                                                                          |
| Q89            | BCQP ADIF exports STATE:BC; no CNTY (ADIF defines no Canadian secondary subdivision)                                                                                                                                                                                     | built -- and STATE is now the WORKED station's in every party (Q76)                                                                                |
| Q99            | Each class states its schedule (typed); New Contest list alphabetical, a check box orders by next date; start/end seeded                                                                                                                                                 | not built                                                                                                                                          |
| Q35            | Idaho bonus: at least 10 QSOs (as built); all 25 table counties; one table per year, by the log's year                                                                                                                                                                   | built 2026-10-17 (the table is 2027's, registered 2027-01-01; what a 2026 log pays is open)                                                                                 |
| Q52            | The New Contest drop-down shows each friendly name in full (sized at run time); reconsider if too wide                                                                                                                                                                   | built 2026-10-19; 1111 px kept (NY4I)                                                                                                              |
| Q53            | Names for the 43 unnamed contests: docs/Q53_CONTEST_NAMES.csv; MINITEST retired                                                                                                                                                                                          | built                                                                                                                                              |
| Q67            | New Contest rows seeded from the station; the values at OK are the contest's own                                                                                                                                                                                         | not built                                                                                                                                          |
| Q49            | BCQP: in-province DX contact earns no domestic mult (case-insensitive test)                                                                                                                                                                                              | built 2026-10-17                                                                                                                                   |
| Q73            | QSO party: CALL/<valid county> is its own station for dupes (K1AR/NHHIL in NEQP)                                                                                                                                                                                         | already so (measured and pinned 2026-10-17)                                                                                                        |
| Q118           | Every state party: a new QSO per county (QTH) received -- the LOGGED QSO with a different QTH is not a dupe; before the exchange the call window shows DUPE on the call alone, as always (~~hint, don't block~~ WITHDRAWN 2026-10-18); Cabrillo keeps W2TZ/STE as logged | built 2026-10-17 on `TContestStateQSOPartyBase` (`DupeKeyIncludesReceivedQTH`), hint removed 2026-10-18; 7QP/NEQP/IN7QPNE not on that base -- open |
| Q48            | YB DX: YB entrant counts all prefixes, others YB prefixes only -- already so (DXLog agrees)                                                                                                                                                                              | no change                                                                                                                                          |
| Q66            | A Contest Details dialog edits the contest's stored values (seeded station facts, Cabrillo fields); a station change mid-contest offers to copy it                                                                                                                       | not built                                                                                                                                          |
| Q64            | POTA shows as "Parks on the Air(r) Logging"                                                                                                                                                                                                                              | as built                                                                                                                                           |
| Q59            | Inactive contests listed grey and unselectable for a NEW contest; old logs still open and import                                                                                                                                                                         | built 2026-10-19: HIDDEN, not grey (NY4I)                                                                                                          |
| Q102           | SOUTHAMERICANWW retires (GACW WWSA is ref 45)                                                                                                                                                                                                                            | not built (needs Q10)                                                                                                                              |
| Q42            | OZCHR session names restored in Cyrillic, recovered from D7 `b90ba930`                                                                                                                                                                                                   | built                                                                                                                                              |
| Q43            | Sibling pairs follow DXLog: one definition file = one contest, a base with per-mode (or per-date) children                                                                                                                                                               | not built                                                                                                                                          |
| Q45            | EUDX/IRTS "in the EU" reads the worked station's resolved region, not `DomMultQTH`                                                                                                                                                                                       | built 2026-10-17                                                                                                                                   |
| Q55            | WRTC posts no DynamicResults XML; no multiplier row; amends Q83                                                                                                                                                                                                          | no change                                                                                                                                          |
| Q80            | IN7QPNE in-area multipliers per party, after Q4 -- MOOT: Q104 keeps in-area stations out                                                                                                                                                                                 | moot                                                                                                                                               |
| Q104           | IN7QPNE is refused for a station inside IN, the 7th area, New England or DE; the message names the party (7QP for the 7th area). `NEQP` = New England, `NE-QSO-PARTY` = Nebraska (TR4W has none)                                                                         | built 2026-10-17 (bench: BENCH_QUEUE)                                                                                                              |
| Q105           | New England is `NEWEQP` (Cabrillo `NEWE-QSO-PARTY`, ADIF `NEQP`), `NEQP` kept as a read alias; Nebraska QSO Party added as `NE-QSO-PARTY`                                                                                                                                | building                                                                                                                                           |
| Q79 (LOCATION) | IN7QPNE requires no LOCATION; Cabrillo spec: section for W/VE, `DX` otherwise                                                                                                                                                                                            | no change                                                                                                                                          |
| Q79 (VHF)      | IN7QPNE bands = the union of the four parties; a QSO scores on its party's bands. New England 80-10, 7QP and Indiana 160-10, Delaware 160-10 + 6 m up -- each states its own                                                                                             | building                                                                                                                                           |
| Q51            | An X-QSO never counts as worked: logged and exported only so the other station avoids a not-in-log penalty; no dupe, worked, mult or points mark                                                                                                                         | already so; the live path shares the predicate since Q98 S1 (2026-10-22)                                                                           |
| Q103           | New Contest list: search filter over a plain list, names only; no groups                                                                                                                                                                                                 | built 2026-10-19                                                                                                                                   |
| Q100           | `contest.last_opened_at` deleted (the last-contest button gives quick access); the button reads "Last Contest"                                                                                                                                                           | building                                                                                                                                           |
| Q107           | QSO parties: an out-of-state entrant's QSO with a non-host station scores 0 and no mult (scoring applies the entry rule; one predicate)                                                                                                                                  | building                                                                                                                                           |
| Q108           | Contests register by string id like radios (no `VC.pas` line for a new contest); multi-op refused for a contest with no legacy number until the new protocol; `<contestnr>` open                                                                                         | design after the cleanup                                                                                                                           |
| Q109           | UDP `dynamicresults`: send the ALL row, per-mode totals, WRTC mults; never suppressed (WRTC's local aggregators read it -- also settles Q55)                                                                                                                             | built 2026-10-16                                                                                                                                   |
| Q110           | Peers must be on the same contest; a QSO from a peer on another contest is refused (not logged, scored or applied) and reported                                                                                                                                          | built 2026-10-18 (bench: BENCH_QUEUE)                                                                                                              |
| Q115           | The class states what its exchange requires; the five RST-and/or-grid contests require the grid, RST optional (all five sponsors); a word that is neither grid nor RST is refused and named, never dropped                                                               | built 2026-10-18 (typed entry); import: no seam, not built (finding)                                                                               |
| Q121           | The New Contest dialog presets CATEGORY-MODE from the contest's stated modes: one mode -> that mode, more than one -> MIXED ("yes start at mixed", 2026-10-19). Today every contest gets CW (first in the list)                                                          | Q98 stage S11 (design 8.2v); not built                                                                                                             |
| Q52 note       | Settled by Q52                                                                                                                                                                                                                                                           | removed                                                                                                                                            |

### Answered since the table was last updated (full text)

- **RTC 2026 rules: each station workable once per band per mode (CW and
  SSB)** -- sponsor update read 2026-10-23,
  <https://blog.contestonlinescore.com/real-time-contest-rtc-rules/>: *"Each
  station may be worked only ONCE per band on CW, and ONCE per band on
  SSB"* (the sponsor's "most important change"). Multipliers stay *"unique
  4-character grid locators worked per band"* -- per band, not per mode.
  An unambiguous current sponsor rule, so it overrides D7 (NY4I's standing
  rule, 2026-10-22); no question was asked.
  **BUILT 2026-10-23:** `TContestRTC.GetFlags` gains `cfQSOByMode` (still
  `cfMultByBand`, never `cfMultByMode`). The class also states its bands
  (`UsesBand`: 40/20/15/10 m) and modes (`UsesMode`: CW and Phone; "SSB"
  refuses FM, Q120(a)'s reading) and leaves `BANDS_NOT_YET_STATED` and
  `MODES_NOT_YET_STATED`; its off-band / off-mode arms in `CalculateQSOPoints`
  are deleted, so such a QSO is an automatic X-QSO (Q98 S1) -- 0 points, no
  multiplier -- which is RTC's part of Q44. Points table, exchange, bands and
  Cabrillo name `RTC` already matched the page. Not built, reported: a QSO
  with a sent or received serial of 0 is invalid. Pinned by
  `uTestContestRTC` (the real engine: 20 m CW then 20 m SSB is not a dupe and
  scores; the same mode again is; the grid is not a new multiplier on 20 m
  SSB, and is on 40 m).

- **Q110** (found building Q108 S4, 2026-10-17) **Multi-op: a peer's QSO is
  logged even when the peer is running a DIFFERENT contest.** `uNet`'s
  `NET_QSOINFO` arm called `LogContact` for every QSO from another station
  without comparing the packet's contest with this station's -- so two
  stations on one server in different contests would each log the other's
  QSOs, scored under the wrong contest's rules. D7 did the same, so it was
  not a regression. Is a mixed network a real configuration, or should a QSO
  from another contest be refused like a by-id contest is?
  **Answer:** (NY4I, 2026-10-18) *"Peers have to be on the same contest and
  that is a flagged error to be reported."*
  **BUILT 2026-10-18:** `uNet.PeerRecordInOurContest`, asked by the
  `NET_QSOINFO` arm (QSO, note and both QTC kinds) and the `NET_EDITEDQSO`
  arm, after `NetCarriesContest`. A record whose contest byte is not this
  station's `Contest` is dropped whole. Reported two ways: one `logger.Error`
  per record (peer letter, its contest, ours, the call -- the audit trail, not
  rate-limited) and one `QuickDisplay` notice (`SPeerOnAnotherContest`) per
  peer and per peer contest per link session (forgotten when the link comes
  up). The wire is untouched; mixed networks, if ever wanted, belong to the
  row-based protocol. `tr4wserver` stores and relays every QSO regardless of
  contest: `tr4wserverUnit` relays each `NET_QSOINFO` / `NET_EDITEDQSO` to the
  other clients and appends it to its one binary server log without looking at
  `ceContest` (that byte is read only for the log-compare header,
  `ServerLogFileInformation.liContest`). It is not a contest log, so nothing
  was changed there; the check is the client's.

- **Q115** (Q37) **The "RST and/or grid" parser (ARRL VHF x3, CQ VHF, Stew
  Perry) logs `599 FN3` as a QSO with NO grid**, silently dropping the bad
  token. Should RST alone be accepted in those contests (then only the bad
  token should be refused), or is a grid required?
  **Answer:** (NY4I, 2026-10-18) *"The contest class should be stating what
  is required. Some contests could allow just rst but most require more
  data."*
  **The sponsors, read 2026-10-18 -- all five require the grid, none the
  RST:** ARRL Jan-Jun-Sep VHF Contest Rules v1.2 (one PDF for the three
  runnings), rule 4: *"the required exchange consists of: 4.1 4-character
  Maidenhead grid-square locator ... 4.2 A signal report is optional."*
  CQ VHF (`cqww-vhf.com/rules.htm` IV): *"Callsign and Maidenhead grid
  locator (4 characters, e.g., EM15). Signal reports are not required."*
  Stew Perry (`kkn.net/stew/stew_rules.html`): *"Four character grid square
  (i.e. CN85). RST is optional."* DXLog's five definitions agree
  (`FIELD_RCVD_MANDATORY=YES`, a grid type).
  **Built 2026-10-18, typed entry:**

  * THE FORMAT (LOGSTUFF `ProcessRSTAndOrGridSquareExchange`) reads every
    word first; the leftmost word that is neither a grid
    (`uGridShape.IsGoodLookingGrid`, Q37) nor all digits refuses the
    exchange with `SExchangeNotAGridOrReport` ("FN3 is not a grid square or
    a signal report") and is the caret token. It still accepts RST alone --
    a contest that allows that simply states no requirement.
  * THE REQUIREMENT is each class's, in its own `ParseReceivedExchange`
    (`inherited`, then the base mechanism `RequireReceivedGrid`):
    `SExchangeGridRequired` for a signal report alone. No new virtual: the
    existing parse seam is where a class states a rule. RST stays optional
    (defaulted 599/59 as before).
  * FOUND ON THE WAY, in the same five: `599 FN31PR` logged a QSO with the
    CALL `FN31PR` and no grid -- the call window took the six-character grid
    for a call. Each class's `MayBeACallsign` now says a grid word is not a
    call.
  * Pinned by `uTestGridExchange` (the real engine, per contest) and
    `uTestExchangeParse` (code `g`); the matrix's parse lines for these five
    move (see the commit).
    **Import is NOT built and has no seam:** `ApplyADIFImport` is a procedure
    that cannot refuse, and the base copies `GRIDSQUARE` into the record
    without the parser -- so a record with no grid or `FN3` imports as it is.
    NY4I's Q112 rule (a record typing would refuse is an import error that
    rolls back the whole import) applies here too, and wants ONE mechanism for
    both: a refusal out of `ApplyADIFImport` (or a validation virtual beside
    it) and the importer's rollback. **That mechanism exists since
    2026-10-23** (`TContestBase.LoggedQSORefusal`, asked by the import, which
    stops whole -- see Q112); the five grid contests do not state the grid
    requirement through it yet.

- **Q118** (Q73; NY4I's NYQP field report, 2026-10-17, the contest running
  that day) **A mobile signing its BARE call** and sending a new county was a
  dupe -- TR4W keyed dupes on the call alone; Q73 covered `CALL/county`
  only (already separate, `uTestRoverDupeKey`). Should a bare-call mobile
  in a new county be a new QSO (keyed on call + county)?
  **Answer:** (NY4I, 2026-10-17) *"New QSO per county"* -- a station worked
  again on the same band and mode with a DIFFERENT county received is a new
  QSO, not a dupe (DXLog's `DOUBLE_QSO=PER_BAND_MODE_RCVD` for NYQP). And
  for Cabrillo: *"Keep W2TZ/STE"* -- the call column stays as logged; no
  change. Then, the same day: *"All state parties"* -- every state QSO
  party (every one's DXLog definition says `PER_BAND_MODE_RCVD`, or
  `PER_BAND_MODE_RECINFO` for California, Pennsylvania and Virginia, the
  same rule with the QTH after a serial) -- and ~~*"Hint, don't block"*:
  before the exchange is entered, a call worked only from another QTH must
  not be blocked or called a dupe; show a "worked: KIN" hint, and let the
  logged QSO decide.~~ **WITHDRAWN 2026-10-18** -- see the narrowing below.
  **BUILT 2026-10-17:** `TContestBase.DupeKeyIncludesReceivedQTH` (base
  False; `TContestStateQSOPartyBase` True) and the non-virtual
  `DupeKeyQualifier` derived from it -- the record's received QTH
  (`DomesticQTH`, else `QTHString`, upper case). LOGEDIT's
  `EditableLog.QSOIsADupe` and `AddQSOToDupeSheets` are the one
  question and the one writer for LogContact, the log loader and the
  rescore; a qualified QSO is kept on `uCallsigns.QualifiedDupes` (a
  per-call dictionary -- a call plus a county overruns a 13-character
  `CallString`). ~~Before the exchange: `EditableLog.CallIsADupeBeforeExchange`
  (and `CallWindowIsADupe`) -- a dupe only when the exchange typed so far
  names a QTH the call was worked from; otherwise the hint
  `TC_YOUALREADYWORKEDIN` ("You already worked %s in %s!!") with those
  QTHs. Asked by WindowDupeCheck, ShowInformation (the B4 indicator, and
  so AUTO DUPE ENABLE CQ's B4), ReturnInSAPOpMode (AUTO DUPE ENABLE S&P)
  and the inactive radio's dupe panel.~~ (built 2026-10-17, removed
  2026-10-18 -- below.) Still call-only (colour, no stop):
  the band map and its spots, SCP, the QSO-needs strip, telnet spots,
  WSJT-X, MMTTY. **Not covered:** 7QP, New England and IN7QPNE, which are
  not on the state-party base (their DXLog definitions say
  `PER_BAND_MODE_RCVD` too). Pinned by `uTestNYQPRover`.
  **NARROWED (NY4I, 2026-10-18):** *"I do not want to completely rework
  dupe checking for the rare occurrence where a county line op does not
  send /<county> but switches county. If we consider it a dupe until that
  second contact with a new county comes in, that is a reasonable
  compromise."* And: *"while there is an option to block entering a dupe,
  I rarely use it (most contesters do not anymore). It is easier to just
  work the dupe than argue the point."* -- the call-window DUPE is
  information, not a gate, which is why the compromise is cheap.
  **So "hint, don't block" is WITHDRAWN.** Every check made before the
  exchange exists -- WindowDupeCheck, ShowInformation (B4, so AUTO DUPE
  ENABLE CQ), ReturnInSAPOpMode (AUTO DUPE ENABLE S&P) and the inactive
  radio's dupe panel -- is back to the call alone
  (`VisibleLog.CallIsADupe`), byte for byte its pre-Q118 line. The LOGGED
  QSO keeps the rule: `QSOIsADupe` / `AddQSOToDupeSheets` /
  `QualifiedDupes`, live and on rescore. `CallIsADupeBeforeExchange`,
  `CallWindowIsADupe`, `ShowWorkedFromOtherQTHs`, the typed-text matcher
  and `TQualifiedDupeSheet.WorkedQualifiers` are deleted, and the sheet is
  one flat dictionary keyed call + #0 + QTH (the per-call grouping served
  only the hint). Pinned: after plain W2TZ sending KIN, the call window
  says DUPE on 20 m CW; W2TZ sending STE logs as no dupe and scores; W2TZ
  sending KIN again is a dupe.

- **Q109** (found by the new end-to-end UDP tests, 2026-10-16) The N1MM-style
  UDP **score** message (`dynamicresults`, `SendScoreToUDP`) has four
  problems, ALL also in D7 4.151 (tag names and structure match D7):

  1. **No `<point>` rows are ever sent.** The mode loop runs `CW to Phone`
     (`{Both do}` is commented out), so the "ALL" mode row in the header's
     own sample XML is never written.
  2. **The `total` row is inflated when two modes are worked** -- a running
     sum is reused: CW 5 on 20 m + Phone 3 on 15 m gives `total CW` = 8 and
     `total PH` = 13 (should be 5 and 3). Single-mode contests come out right.
  3. **WRTC sends no `<mult>` rows** -- its labels exist only for the
     all-modes row that (1) never reaches.
  4. **No suppression:** the UDP score goes out for a contest that forbids
     score posting (WRTC) -- only HamScore and the menu ask the contest.
     The tests pin today's output, (2) as a named known-defect test, so each
     fix is a deliberate test edit. *Recommended: fix 1-3 (send the ALL row,
     per-mode totals, WRTC's mults follow from 1); for 4, ask the contest the
     same way HamScore does -- a local N1MM-style listener is arguably not
     "posting", so this one is your call.*
     **Answer:** (NY4I, 2026-10-16) *"q109 is ok except dynamicresults is
     perfectly fine for wrtc. That was its original purpose."* So: FIX 1-3
     (send the ALL row, per-mode totals, WRTC's mults) and do NOT suppress the
     UDP score for WRTC -- the UDP `dynamicresults` message is what WRTC's local
     aggregators read; that is what it was built for. This also settles Q55:
     WRTC's multipliers belong in THIS message (fix 3), and Q83's "WRTC posts
     neither" applies to the ONLINE scoreboard and HamScore, not to the local
     UDP broadcast. Not built.
     **BUILT 2026-10-16:** the mode loop runs `CW to Both` (the ALL rows -- qso,
     mult, point -- per band and `total`), each `total` row is its own mode's
     bands summed (`nModeTotal`), WRTC's HQ/country rows follow from the ALL row,
     and nothing suppresses the UDP score. Tests: `uTestUDPDatagrams`.
     **ROW SET ALIGNED WITH THE SCORER'S SPEC AND DXLog, 2026-11-02 (NY4I,
     "Option B"):** the all-modes column stays, but the per-real-mode rows and
     the total per mode are gone. RTC 2026 showed what they cost: the online
     scorer summed every non-total row and read 16 multipliers for 8, because
     each count was posted four times. The UDP score is now built by the same
     function as the HamScore post (`uScoreBreakdown.BuildBreakdownXml`) --
     one row per band, `mode="ALL"`, and one `total`/`ALL` summary, with the
     contest's multiplier label (`gridsquare` for a grid contest). WRTC still
     gets its HQ and country rows (on each band row and the total) and its UDP
     score is still not suppressed. The pinned `uTestUDPDatagrams` tests were
     edited deliberately.

- **Q108** (NY4I, 2026-10-16) A new contest should not touch `VC.pas`:
  *"I prefer we have a registry similar to when we Add a new radio so the
  simple fact that the radio class exists allows the table for the drop-down
  to be built ... The goal is to minimize the things a new contest needs to
  touch beyond its data files (like a DOM, tests, and the class itself)."*
  Measured with `tr4w/build/PascalSource.psm1` (comments and strings
  excluded): `ContestType` has 188 members, named 3,499 times in tests
  (mostly the pin tables the self-contained cleanup removes), 194 times in
  the 188 contest classes (each its own), and only 70 times in 20 other
  files, nearly all one default member each. The enum's ORDINAL leaves the
  program in three places: the binary `.TRW` record (import-only history ->
  a frozen legacy table), the multi-op packet's `ContestExchange`, and the
  UDP/HamScore `<contestnr>` (N1MM's contact-broadcast format; any stable
  number groups a logger's contacts).
  Plan: a contest's identity becomes the string id it REGISTERS (today's
  `ContestTypeSA` spelling, already what every SQLite log stores); each class
  self-registers from its `initialization`, like `RegisterRadioById`; the
  New Contest list comes from the registry; existing contests keep their
  legacy number only where it leaves the program; a new contest has none.
  No RTTI needed -- the `.lpr` uses line (as for radios) is what links a class.
  Order: commit 5.0.28 -> the self-contained cleanup (counts, pins,
  installer) -> this design written into `CONTEST_OWNERSHIP_DESIGN.md` for
  NY4I's review -> build.
  **Decision 1 -- multi-op:** (NY4I, 2026-10-16) *"refuse multi-op for new
  contests until the new protocol."* A contest with no legacy number is
  refused for multi-op, with a clear message, until the row-based
  multi-station protocol replaces the packet.
  **Decision 2 -- `<contestnr>`:** the legacy number where a contest has one,
  a stable derived number otherwise, after confirming no consumer (HamScore,
  N1MM listeners) treats it as a global contest code -- taken under NY4I's
  go-ahead below.
  **Go-ahead:** (NY4I, 2026-10-16) *"I'm not sure we can separate q108 from
  our current work. We could end up with throw-away work otherwise so I
  would be ok proceeding with that."* The self-contained cleanup (counts,
  pin tables, installer wildcard) and this registry are ONE piece of work,
  built after the 5.0.28 commit; the design goes into
  `CONTEST_OWNERSHIP_DESIGN.md` as it is built, not ahead of it for review.
  **Progress (design 8.2u):** S1 committed (`3a375123`); S2 -- the one-byte
  `TContestHandle`, ids in the registry, legacy numbers unchanged -- built
  2026-10-16 with every oracle unchanged. S3 waits on NY4I's ruling on
  renaming the matrix files.

- **Q107** (found checking Nebraska's first matrix record, 2026-10-16) **"An
  out-of-state station works only the host state" is enforced only when a
  QSO is TYPED.** The entry refusal (M5b) stops it at the keyboard; scoring
  does not apply it. So a QSO that arrives any other way -- an ADIF import, a
  network peer, the matrix's injected records -- scores against the rule.
  Measured in the frozen matrix, the same injected QSOs for an out-of-state
  (Kansas) entrant: W1AW sending `CT` scores 2-3 points AND counts `CT` as a
  multiplier, and JA1ABC sending nothing scores 2-3 points -- in Idaho,
  Delaware, Florida and the new Nebraska alike. The sponsors say otherwise
  (Nebraska: an out-of-state station's multipliers are Nebraska counties,
  and "each out-of-state station must copy the NE county"; DXLog scores such
  a QSO invalid). Under Q13 a logged QSO is scored from its record by the
  contest's rules, so the rule belongs in SCORING too: an out-of-state
  entrant's QSO with a station that sent no host-state QTH scores 0 and
  earns no multiplier (logged, like an off-band QSO -- an X-QSO under Q98?).
  *Recommended: yes, once, in the QSO-party base, so every party gets it;
  the matrix records of every state party move and are re-frozen with that
  reason.*
  **Answer:** (NY4I, 2026-10-16) *"Q107 yes, go with your
  recommendation."* One predicate, asked by both the entry refusal and
  scoring, once in the QSO-party base; the multi-state parties checked one
  by one. Being built (contest-factory); every state party's matrix record
  moves and is re-frozen with this reason.

- **Q100** `contest.last_opened_at` is never written or read. The schema says
  it is "written every time the log is OPENED, and it is the chooser's default
  sort key: recent activity floats up" -- neither is true. Write it at open
  and sort the log chooser by it, or delete it? *Recommended: write it* --
  "the contest I was just working" first is the chooser's most useful order,
  and the comment states the intent.
  You answered (2026-10-16): *"The button for last contest file would get
  quick access to the last one."* That button exists: New Contest's
  "Latest config file" (Alt+A) reopens the one path `settings/tr4w.json`
  records at every start (`uProgramMain` -> `SetLatestConfigFile`), and is
  hidden, with a log line, when that file is gone. The path is the contest's
  `.db` now, not a `.cfg`.
  **Proposed answer:** the button IS "quick access to the last one", so
  nothing needs a per-database open time: **delete `contest.last_opened_at`**
  and the schema comment that promises a sort no chooser performs (log-
  database). And, found checking it: the button's caption says "Latest config
  file" and `uProgramMain`'s comment says it "names the contest .cfg" --
  both stale since a contest became its SQLite file. Rename the caption to
  "Last contest" (`TC_LATEST_CONFIG_FILE`, through the i18n catalogues, not a
  retyped `.lfm` string) and fix the comment.
  **Answer (caption half):** (NY4I, 2026-10-16) *"change that from Last
  config file to Last Contest"* -- the caption becomes **"Last Contest"**,
  through the catalogues (i18n). Being built. Still open: deleting
  `last_opened_at`.
  **Answer (column half):** (NY4I, 2026-10-16) *"yes, delete
  last_opened_at"*. Being built (log-database).

- **Q103** The New Contest list: group the QSO parties? (NY4I, 2026-10-16,
  with DXLog's grouped list -- highlighted, self-drawn headings -- and N1MM's
  Log Type then State.) His leaning: *"The N1MM shape seems good but with the
  addition of the search filter. One could make an argument that we could do
  what we have today but add the search then if I type QSO, I would see the
  QSO parties."* *Recommended: SEARCH ONLY, groups later if missed.* A filter
  box over a plain list (TEdit above a TListBox -- native, 15-20 rows visible,
  no owner-draw; a self-filtering drop-down fights the control). It matches
  the contest's NAME, case-insensitive, anywhere: "QSO" or "party" lists the
  parties (every party's name says "QSO Party"), and CW / RTTY / VHF / Sprint
  / Field Day become groups for free. Each row shows the name only -- NY4I,
  2026-10-16: "let's leave out the internal name. Besides it is not an N1MM
  clone..." Under it: "Show inactive contests" (Q59 -- a native list cannot
  grey one item, so inactive ones are hidden unless asked for, never lost) and
  "Order by next date" (Q99). An empty filter is today's alphabetical list.
  Groups would need all 187 classes to state one (no inherited default), so
  they wait until search proves short. Same dialog as Q52, Q59, Q99; lcl-ui.
  **Answer:** (NY4I, 2026-10-16) *"search"*. SEARCH ONLY, as recommended:
  a filter box over a plain list, matching the display name anywhere,
  case-insensitive; rows show the name only; "Show inactive contests" (Q59)
  and "Order by next date" (Q99) beneath; no groups unless search proves
  short. Built with Q52, Q59 and Q99 as one New Contest dialog change
  (lcl-ui). **Built 2026-10-19 with Q52 and Q59** (Q99 not yet): a search
  box over a `TListBox`; it matches the caption only, never the internal id
  (confirmed, NY4I 2026-10-19: "search caption only is fine");
  a search that hides the chosen contest un-chooses it; a single match is
  not chosen automatically; Down arrow moves into the list.

- **Q51** An off-band QSO no longer marks the dupe sheet at all (M8), so the
  30 m dupe sheet and the Stations window's `+` do not show it -- consistent
  with "not a dupe", but they are also "have I worked him there" displays.
  Keep it so, or keep a worked-there mark that is not a dupe? *Recommended:
  keep it so* -- one rule.
  *Reworded 2026-10-15 (NY4I: "ambiguous as every contest states bands"):*
  every contest has bands; what was meant is that the OFF-BAND rule fires only
  for a class that overrides `TContestBase.UsesBand`, and measured today only
  **Idaho and Delaware** do. Every other class inherits the base's answer --
  every band is credited -- so this question only affects those two today.
  Q98 asks about the other contests.
  *NY4I, 2026-10-15, on the sentence above: "As most contests are specifically
  not WARC bands, and most HF do not allow 6m and up, HF only would be the
  default. But I would feel better if contest classes just explicitly listed
  the bands they allow."* Recorded on Q98 as its build rule. What stays open
  here is only the display question: does an off-band QSO -- now an automatic
  X-QSO (Q98) -- show as worked-there on the dupe sheet and in the Stations
  window?
  **Answer:** (NY4I, 2026-10-16) *"x-qso never counts as worked. It is
  simply so we do not leave it out of the log and potentially cause our QSO
  partner to receive a Not-in-log penalty."* Kept so, and the PURPOSE is now
  the rule: an X-QSO -- flagged by hand, or automatically off-band (Q98) --
  is in the log and the exports for the other station's sake, and is
  otherwise invisible: no dupe mark, no worked-there mark, no multiplier, no
  points, and a later QSO with the same station on that band is NOT a dupe.
  Checked 2026-10-16 that every path agrees today: the rescore skips a
  flagged X-QSO (`MainUnit.pas` ~8902, zero points, no dupe, not added to the
  sheets); a log's load adds only what `QSOCountsTowardTotals` admits, which
  excludes X-QSOs; the X flag is set only by ADIF import, the database read
  and Edit QSO. The live logging path (`logsubs2.pas` ~1728, `SetMultFlags` +
  `AddQSOToSheets`) has no X-QSO test because nothing is an X-QSO when it is
  first logged -- **when Q98's automatic off-band X-QSO is built, that path
  must ask the same `QSOCountsTowardTotals`**, not a copy of the test. No
  change now.

- **Q79** *Reworded 2026-10-16 -- what is still open.* LOCATION is settled by
  your answer (section 4): IN7QPNE requires none. Left: IN7QPNE has **no VHF**,
  while 7QP and Delaware accept 6 m and up -- so an out-of-area station's 6 m
  QSO with a 7QP or Delaware station is refused today. Turn VHF on (a QSO
  still scores only where its party allows)? The rest (one `dx` multiplier,
  FT8 written `DG`, no power multiplier, no +50 bonus) stays.
  *Recommended: VHF on; keep the rest.*
  **Answer:** (NY4I, 2026-10-16) *"NEWEQP is only 80-40-20-15-10m. 7QP is
  160, 80, 40, 20, 15 and 10m. We already know DE allows 6m and up in
  addition to HF. So this means that to answer the question, you look at the
  4 qso parties to see which bands are valid. And finally, INQP is 160, 80,
  40, 20, 15 and 10 meter."* **Correction:** the question said "7QP and
  Delaware accept 6 m and up" -- only Delaware does. So IN7QPNE's bands are
  the UNION of the four (160-10 without WARC, plus Delaware's 6 m and up),
  and each QSO scores only on its judging party's bands -- the routing
  `uContestIN7QPNE` already has. Checking it found three parties that state
  NO bands (so every band counted, WARC and VHF included): New England
  (should be 80-10, no 160), 7QP (160-10; its flags even enabled VHF bands),
  and Indiana (160-10). Each now states its own. Building.

- **Q105** New England vs Nebraska: names, and a Nebraska QSO Party.
  **Answer:** (NY4I, 2026-10-16) *"It will have a NE qso party as I do want to
  implement all qso parties eventually"*; *"dxlog uses NEWEQP and cabrillo
  name is NEWE-QSO-PARTY"*; *"go with your recommendation"*. Checked against
  ADIF 3.1.7 (NY4I's screenshot: `NE-QSO-PARTY` Nebraska, `NEQP` New England),
  WA7BNM (ref 10 New England: Cabrillo `NEQP`, alias `NEWE-QSO-PARTY`; ref 336
  Nebraska: `NE-QSO-PARTY`) and DXLog (`NEWEQP.txt` New England writes
  `NEWE-QSO-PARTY`; `NEQP.txt` is NEBRASKA and writes `NE-QSO-PARTY`):

  |                                 | New England                         | Nebraska (new) |
  | ------------------------------- | ----------------------------------- | -------------- |
  | TR4W name (stored in every log) | `NEWEQP`                            | `NE-QSO-PARTY` |
  | old spelling still read         | `NEQP`, permanently -- a read alias | --             |
  | Cabrillo                        | `NEWE-QSO-PARTY`                    | `NE-QSO-PARTY` |
  | ADIF                            | `NEQP` (ADIF enumeration)           | `NE-QSO-PARTY` |

  **Why `NEQP` is not reused for Nebraska:** it is stored data. Every New
  England SQLite log holds it (`uLogRepository.SetContest`) and reopens
  through `TF.GetContestFromString`, and D7 `.cfg` files say `CONTEST = NEQP`;
  reassigning it would reopen them all as Nebraska, silently. The rule: a
  contest name ever written to a file is never given to another contest.

  Nebraska is built from the sponsor's 2026 rules (nebraskaqsoparty.com),
  with DXLog's `NEQP.txt` for the bonus calls and the 93 county
  abbreviations: digital 1, phone 2, CW 3; ONE power multiplier on the score
  (x5 all QRP, x2 under 100 W); geo multipliers once per contest (out of
  state: NE counties; in state: counties + states + provinces + countries);
  bonus 100 for KA0BOJ, 50 for each of K0SMM K0RPT K0NEB NF0N N0FER KE0XQ;
  160-10 m without WARC plus all VHF/UHF; county lines two counties. Where
  DXLog differs (6 m only; power per QSO) the sponsor wins. Building.

- **Q104** (raised 2026-10-16 by your Q40 answer) **IN7QPNE is for stations
  outside all four parties.** The 4QP page (stateqsoparty.com, "4QP Cabrillo
  log parsing"): *"If you are out-of-state for all contests this weekend,
  select the IN7QPNE option"*; an in-state station selects its own party.
  DXLog's `IN7QPNEDE.txt` agrees: *"4QP is the collection of INQP, 7QP, NEWEQP
  and DEQP for out-of-state stations"*, and its entry error says *"INQP, 7QP,
  NEWEQP, and DEQP in-state stations should use the respective QP."*
  So a New England rover logs **NEQP** (New England), never IN7QPNE, and New Contest needs
  no extra question -- the contest's MY STATE already names the party.
  Should New Contest refuse IN7QPNE when MY STATE is in Indiana, a 7th-area
  state (AZ ID MT NV OR UT WA WY), New England (CT MA ME NH RI VT) or
  Delaware, with a message naming that party?
  *Recommended: yes.* Consequence: your Q80 "yes" (in-area entrants'
  multipliers inside IN7QPNE) becomes moot -- no in-area entrant reaches it --
  and Q79 shrinks to what an out-of-area station needs.
  **Answer:** (NY4I, 2026-10-16), from the New England QSO Party's own
  page (its N1MM set-up note): *"Most stations from outside of New England
  should choose Log Type: QSOPARTY ... and choose IN7QPNE. Stations from
  Indiana, pick IN, from Delaware pick DE, and from the 7th Call Area, pick
  7QP"* -- *"it tells me that a station in one of the states should use
  their respective qso party. Note for 7th area, they would select 7QP and
  not their individual state qso parties like Utah or WA. Same for New
  England picking NEQP."* **YES:** New Contest refuses IN7QPNE when the
  contest's MY STATE is inside one of the four, and names the party to use:
  IN -> Indiana QSO Party; AZ ID MT NV OR UT WA WY -> **7QP** (never a
  single-state party such as Utah's or the Salmon Run); CT MA ME NH RI VT ->
  New England QSO Party; DE -> Delaware QSO Party. Q80 becomes moot. Not
  built.
  **Built 2026-10-17:** `TContestBase.NewContestValueRefusal` (base: accepts
  everything, which is what the dialog did); IN7QPNE refuses a MY STATE that
  is one of the fourteen states or a county key of a party
  (`IN7QPNEPartyOfEntrantState`), and names the party by its class's display
  name. `uNewContest.BeginNewContest` shows the refusal in the comment and keeps
  OK disabled. One string, `SNewContestIN7QPNEInsideAParty`, added to the 22
  catalogues as fuzzy drafts. Pinned in `uTestContestRulings2026Oct`. The
  prompt (Q87) still invites an in-area county; see the report.

  **New England vs Nebraska -- you asked how we tell them apart.** By the
  ADIF Contest-ID list (adif.org 3.1.6): **`NEQP` is the New England QSO
  Party** and **`NE-QSO-PARTY` is Nebraska**. TR4W's `NEWENGLANDQSO` writes
  `NEQP` to Cabrillo and ADIF (WA7BNM id 10), which is right, and TR4W has
  **no Nebraska QSO Party at all**. The trap is DXLog: its `NEQP.txt` is
  NEBRASKA and New England is `NEWEQP.txt` (`tools/dom-crosscheck` already
  carries that warning). The neqp.org rules quoted under Q40 are New
  England's -- first full weekend of May, 2000Z-0500Z and 1300Z-2400Z.

- **Q102** (split from Q53) SOUTHAMERICANWW vs GACW WWSA CW (WA7BNM ref 45):
  one contest or two?
  **Answer:** (NY4I, 2026-10-16) *"Retire"*. SOUTHAMERICANWW retires, like
  MINITEST; `GACWWWSACW` stays the ref-45 contest. Both retirements go
  through Q10's `TContestRetired` (awaiting your yes): an old log still opens
  and imports. Not built.

- **Q42** OZCHR: both session names were literal `?` characters. Restore the
  Cyrillic, or use Latin names?
  **Answer:** (NY4I, 2026-10-16) *"Restore Cyrillic."* **The text is
  recovered, not guessed:** D7's first commit (`C:\TR4W`, `b90ba930`,
  `tr4w/src/trdos/FCONTEST.PAS`) still holds the cp1251 bytes, so the loss
  came later. Decoded, and matching the `?` patterns letter for letter:

  - OZCR_Z (individual, "заочные" -- remote entrants):
    **Очно-заочный чемпионат России - заочные участники**
  - OZCR_O (teams, "очные" -- on-site entrants):
    **Очно-заочный чемпионат России - очные участники**

  The same commit also has a third, shorter name, `ОЗЧР - Очный тур`, used
  by a `CMD = 'OZCR'` arm. **Built 2026-10-17** (both names checked
  against `b90ba930` decoded as cp1251: OZCR_Z's arm at line 751, OZCR_O's
  at 1361). The session's name is written as `#$xxxx` code points, so the
  source stays ASCII and no build machine's codepage can mis-decode it
  (a non-ASCII literal in a BOM-less unit is read in the ANSI codepage --
  `Lint-BOM.ps1`). Where it reaches: the title bar, the summary sheet and
  the hour report (display); NOT the Cabrillo `CONTEST:` line, which is
  `CabrilloName` for both classes; and the EDI export's `TName`, which
  now writes the Cabrillo name in place of a non-ASCII session name
  (`PostUnit.EDIContestName` -- every other contest's session name is
  ASCII, so it writes what it wrote). No ADIF field carries it.
  Pinned by `uTestContestSession.Test_OZCHRSessionNamesAreCyrillic`,
  which compares every code point with the text decoded from its UTF-8
  bytes. The `OZCR` arm's third name was not asked for and is not used.

- **Q43** Which sibling pairs are one contest under one rule (a base with
  children)? First list: JIDX, All Asian, Oceania CW/SSB, the four EU
  Sprints, the three ARRL VHF runnings. Extended: King of Spain, REF and RSGB
  RoPoCo CW/SSB, and the Region 1 Field Day RCC CW/SSB runnings.
  **Answer:** (NY4I, 2026-10-16) first list *"Yes"*; extended: *"Region 1 is
  its own so I think these should be unique. If DXNet [DXLog.net] has unique
  ones, then we should as well."* So **DXLog decides**, one definition file
  for one contest. Read 2026-10-16 from `C:\Program Files (x86)\DXLog.net\Contest`:

  | pair                    | DXLog                                                                                                   | so in TR4W                                                                  |
  | ----------------------- | ------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
  | JIDX CW/SSB             | `JIDXC.txt`, `MODES=CW;SSB`                                                                             | one base, CW and SSB children                                               |
  | All Asian CW/SSB        | `AllAsian.txt`, `MODES=CW;SSB`                                                                          | one base, two children                                                      |
  | Oceania CW/SSB          | `OceaniaDX.txt`, `MODES=CW;SSB`                                                                         | one base, two children                                                      |
  | the four EU Sprints     | `EUSPRINT.txt`, `CABRILLO_CONTEST_NAME=EU-SPRINT-{MODE}`                                                | one base, four children                                                     |
  | King of Spain CW/SSB    | `HMKOS.txt`, `MODES=CW;SSB`                                                                             | one base, two children                                                      |
  | REF CW/SSB              | `REF.txt`, `MODES=CW;SSB`                                                                               | one base, two children                                                      |
  | RSGB RoPoCo CW/SSB      | `RSGB_RoLo.txt`, `MODES=CW;SSB`                                                                         | one base, two children                                                      |
  | Region 1 FD, RCC CW/SSB | `RCCFD.txt`, `MODES=CW;SSB` -- separate from DXLog's national R1 FD files (`IARU1FD_DL`, `IARU1FD_RUS`) | its own contest (your "Region 1 is its own"); one base for its two runnings |
  | ARRL VHF Jan/Jun/Sep    | three files, one per date                                                                               | one base, three children (Q41 already gives all three June's set-up)        |

  A child keeps its own name, ids and dates; only the shared rule moves up.
  If "unique" meant the R1 FD CW and SSB runnings should stay two separate
  classes, say so -- DXLog's single `RCCFD.txt` is why this reads them as one.
  Not built.

- **Q45** EUDX and IRTS test "is the worked station in the EU?" with
  `DomMultQTH[4] <> ''`, which can never be false. What should decide it?
  **Answer:** (NY4I, 2026-10-16) *"DomMultQTH is a catch-all left over from
  the D7 shared fields implementation. I would expect in the new
  implementation to use the discrete values."* So the test reads the worked
  station's own resolved EU region -- the domestic value his exchange matched
  in the contest's `.dom` -- and is false when he sent none (a non-EU
  station). Both contests' scores move (non-EU contacts stop scoring 10); the
  matrix rows for EUDX and IRTS are re-frozen with that reason. Not built.
  **Check when building (found 2026-10-16):** `eudx.dom` spells one Belgian
  region `BE011` where the raw code list it was built from (`eudx.dom.new`,
  deleted in `8b3d3e9a`, in git history) has `BE11` -- so a station sending
  BE11 may not match. Confirm against the sponsor's region list.
  **Built 2026-10-17:** each class's `WorkedStationIsInEU` = the record's
  `DomesticQTH` is not empty (written only when the QTH matched the contest's
  file). Matrix: EUDX and IRTS -- QSO points and totals only. IRTS's file is
  ireland.dom, so there "in the EU" means "sent an Irish county". BE011: the
  sponsor's site was unreachable; DXLog's EUDXC.txt and the deleted
  eudx.dom.new both say BE11, and eudx.dom alone also carries DK06 -- not
  changed, reported.

- **Q55** WRTC's live-score XML has never carried a multiplier.
  **Answer:** (NY4I, 2026-10-16) *"WRTC score posting is not done with the
  DynamicResults score summary the WRTC local aggregators use. Recall that
  WRTC is just for the competitors and IARU-HF is the contest non-WRTC event
  competitors use."* TR4W's online post IS the DynamicResults XML
  (`uGetScores.BuildDynamicResultsXml`), so WRTC does not post through it:
  **leave the XML; no multiplier row is needed.** This **amends Q83**: WRTC
  posts NEITHER online nor to HamScore -- which is what the build does today
  (one flag, `oaScorePosting`, off for WRTC). The split into two permissions
  still stands for other contests. No change.
  **CORRECTED by Q109 (NY4I, same day):** *"dynamicresults is perfectly fine
  for wrtc. That was its original purpose."* There are TWO dynamicresults
  builders and this entry conflated them: the ONLINE one
  (`uGetScores.BuildDynamicResultsXml`, scoreboard/HamScore -- WRTC posts
  neither, as above) and the local UDP one (`logsubs2.BuildScoreUDPXml`), which
  is what WRTC's local aggregators read. WRTC's multipliers DO belong in the
  UDP message -- Q109 fix 3 (built 2026-10-16).

- **Q80** IN7QPNE multipliers for in-area entrants per party, once Q4's
  piece exists?
  **Answer:** (NY4I, 2026-10-16) *"Yes per the recommendation."* **But see
  Q104**: the sponsor's page sends in-area stations to their own party, so if
  Q104 is yes this has no entrant to apply to. **Q104 is yes (same day), so
  this is moot.**

- **Q79 (LOCATION half)** IN7QPNE: no Cabrillo LOCATION required.
  **Answer:** (NY4I, 2026-10-16), quoting the Cabrillo specification:
  *"LOCATION: Used to indicate the location where the station was operating
  from. ARRL/RAC Sections: For USA and Canada stations LOCATION must be the
  ARRL section abbreviation. For foreign stations LOCATION must be 'DX'. This
  information is required for IARU-HF and for all ARRL and CQ contests. IOTA
  Island Name: required for RSGB-IOTA ... RDA Number: required for RDXC. For
  others, like DX, I checked the public logs for dx stations from here:
  Location: DX."* So IN7QPNE keeps "not required" (no change). It also fixes
  **Q74's seed value**: a US or Canadian station's LOCATION is its ARRL
  section, any other station's is `DX`. A contest whose sponsor asks for
  LOCATION (Delaware does) still requires it. The VHF half of Q79 is still
  open (section 1).

- **Q52 note** (does the drop-down still need Q52's wording?)
  **Answer:** (NY4I, 2026-10-16) *"This seems like it was answered."* Yes --
  Q52 (the friendly name in full, sized at run time). Note removed.

- **Q67** The New Contest dialog's rows start empty, and every row has to be
  filled before OK is enabled. So every contest that asks for MY ZONE
  states a zone override, even when you type your station's own zone. That
  contest then ignores a later Preferences change to the zone. Should the
  rows start with your station's values (read from the file, because the
  dialog runs before the settings load)? And should a row you leave
  unchanged count as "use the station's value" rather than as an override?
  *Recommended: yes to both.*
  **Proposed answer:** SETTLED BY Q65 + Q74 + "a contest is its SQLite file"
  (2026-10-15): the rows start with the station's values (the seed), and
  whatever a row holds at OK -- changed or not -- is the CONTEST's value,
  stored in its database. So yes to seeding; and an unchanged row is NOT "use
  the station's value" but the contest's own copy -- a later Preferences
  change does not reach an existing contest, which is what makes the database
  self-contained.
  **Answer:** (NY4I, 2026-10-16) *"yes"* -- as proposed: the New Contest rows
  start with the station's values (the seed), and whatever a row holds at OK
  is the CONTEST's value, stored in its database; a later Preferences change
  does not reach an existing contest (Q66 adds the Contest Details dialog to
  edit it, and the offer to copy a station change in). Not built.

- **Q49** BC QSO Party: "a DX station earns no multiplier" tests the
  multiplier for lower-case `dx`, but the in-province file maps `dx=DX`
  (`target/dom/ve7.dom` line 2), so the multiplier is always upper-case `DX`
  and the rule never fires -- an in-province station gets a `DX` domestic
  multiplier. New York and Indiana test `DX` and do fire. Should BC's be
  `DX` like theirs? (A scoring change for in-province BC logs with DX QSOs.)
  **Proposed answer:** SETTLED BY Q84 ("ignore case", 2026-10-15): BC's rule
  tests `dx`, its file maps to `DX`; compared ignoring case, the rule fires,
  so an in-province BC station's DX contact earns no domestic multiplier -- as
  New York and Indiana already do. A scoring change for in-province BC logs
  with DX QSOs.
  **Answer:** (NY4I, 2026-10-16) *"yes"* -- as proposed: compared ignoring
  case (Q84), BC's rule fires, so an in-province BC station's DX contact earns
  no domestic multiplier, as New York and Indiana. A scoring change for in-
  province BC logs with DX QSOs. Not built.
  **Built 2026-10-17** with Q84 (`uContestBase.DomesticMultiplierIsDX`).
  **The premise was wrong, measured:** `ve7.dom` line 2 `dx=DX` makes the
  multiplier `dx` (the left side is the multiplier), and the frozen matrix's
  BC parse rows show `dommultqth=dx` -- so the old `'dx'` test DID fire for a
  typed QSO. The fix changes only a record holding an upper-case `DX`
  (import, peer); no matrix line moved.

- **Q53** Forty-seven contests have no friendly name, so their display name is
  still the internal spelling -- `ALRS-UA1DZ-CUP`, `RF-CUP-CW`, `UKEI`,
  `YOUTHCHAMPIONSHIPRF` and the rest
  (`uTestContestDisplay.ENUM_SPELLED_DISPLAY_NAMES`). Human names for them,
  please; any you give leave that list.
  *Cross-walked 2026-10-15 (NY4I: "the wa7bnm link should be embedded for
  cross-walking"): the TR4W website lists a contest by a WA7BNM-linked name
  only when its class has a WA7BNM ref, and all 49 here return 0. Research
  table: `docs/Q53_WA7BNM_CROSSWALK.md`. WA7BNM's full database (719 contests,
  active and inactive) lists 21 of the 49 -- each gets its ref and WA7BNM's
  name as its friendly name; 28 are not listed at all (mostly Russian and
  Danish contests), and those need names from you or another source.
  EUSPRINT_SPRING_CW already has ref 317 and only lacks a name.*
  **Answer:** (NY4I, 2026-10-16) given in `docs/Q53_CONTEST_NAMES.csv` (43
  rows; the six already decided are left out): 15 WA7BNM names with refs
  accepted; All JA Contest; DXLog names for seven, the three Russian ones in
  English (Russian Cup Contest, CW / SSB; Udmurtia Open Championship);
  "European VHF"; MINITEST RETIRED as a duplicate of MINI80; the 17 with no
  name found keep their internal name, stated in each class. The CSV's
  decision column says where each came from. SOUTHAMERICANWW is split out as
  Q102. **Built 2026-10-17:** the 24 named contests state the name as
  their display AND friendly name, and the 14 accepted WA7BNM refs that
  were not yet stated (EUSPRINT_SPRING_CW already had 317); they left
  `ENUM_SPELLED_DISPLAY_NAMES`, and `uTestContestIdentityPin`'s rows were
  changed by hand. The 17 with no name already stated their internal
  name and are unchanged. MINITEST's retirement waits on Q10 and is not
  built; SOUTHAMERICANWW is Q102.

- **Q73** "A DE mobile that changes county is a new station." TR4W's dupe
  check uses the call, band and mode, and no contest can change that today.
  So a mobile's second county shows as a dupe unless worked as a county
  line. The sponsor's page confirms the rule: "Delaware Mobiles that change
  counties are considered new stations, and can be worked for both
  multiplier and QSO Point credit."
  Add a way for a QSO party to put the county into the dupe check, or
  leave it to the operator? *Recommended: add it, as its own step, for every
  state party with mobiles.*
  **Answer:** (NY4I, 2026-10-16) *"yes NY4I/PIN in FQP should be considered a
  different station than NY4I/HIL. This is a QSO party idea only where the
  characters after the slash have to be a valid county. Note in the NEQP (or
  IN7QPNE) that could be K1AR/NHHIL."* So yes, as its own step: in a QSO
  party, a /suffix that is a valid county of THAT contest (its .dom spelling
  -- NHHIL in NEQP and IN7QPNE, PIN in FQP) makes CALL/county a separate
  station for the dupe check, so a mobile that changes county is workable
  again. A suffix that is not a valid county keeps today's rule (it is not a
  rover suffix). Same validity test as the rover county (issue #87). Not
  built.
  **Measured 2026-10-17: ALREADY SO.** The dupe sheet (`TCallsignsList`)
  keys a station on the call exactly as logged, and nothing between the call
  window and the sheet strips a county: the rover strip touches only the
  CTY.DAT lookup, live entry and the log keep `NY4I/PIN`, the loader and the
  rescore hand the stored call to the sheet, and an import restores it from
  `APP_TR4W_ROVERCALL`; n4af's mobile rule logs `CALL/M` as
  `CALL/<county>`, the same key. So `NY4I/PIN` and `NY4I/HIL` (and
  `K1AR/NHHIL` in NEQP or IN7QPNE) are different stations, and a non-county
  suffix keeps the same exact key it always had. Nothing built; the key is
  pinned by `uTestRoverDupeKey`, and the live window is a bench item. The
  question's premise -- a mobile signing its BARE call and sending a new
  county -- is still a dupe; that is not what the ruling covers.

- **Q48** YB DX: the program had a rule "for an Indonesian entrant, set the
  prefix multiplier again" that set exactly the value it already had -- it did
  nothing, here and in D7. It is deleted (nothing moved). What was it meant to
  do -- does an Indonesian entrant count a different multiplier (prefixes
  rather than districts?) in the sponsor's rules?
  **Answer:** (NY4I, 2026-10-16) WA7BNM's page (ref 621) says nothing on
  prefixes and the sponsor's site was down. DXLog's YBDXSSB.txt settles it:
  "YB WPX prefixes are multipliers for non-YB stations. All WPX prefixes are
  multipliers for YB stations", plus DXCC for all, per band. That is exactly
  what TR4W already does: `IndonesianDistrict` (uPrefixMultiplierKey.pas:126)
  keys the prefix when EITHER the worked station or the entrant is Indonesian,
  and the class counts per band (cfMultByBand). The deleted rule was redundant
  -- what it was for is already done. Points match DXLog too. No change.

- **Q66** Preferences shows and edits the station's value. If this contest
  overrides that field (zone 3 in Utah), an edit there changes the station
  but not this contest, and nothing on the page says so. Should the Station
  page show the contest's value beside the field, with a way to clear it?
  *Recommended: yes, a hint that names the contest's value.* This is
  `lcl-ui` work.
  **Answer:** (NY4I, 2026-10-16) *"the idea is we need a way to edit the
  contest details. So while the station info is used as a seed value for a new
  contest, we should allow an edit dialog to edit the contest. That could also
  be the place we edit cabrillo fields today. The zone 3 in Utah for NY4I/7
  would be edited in this dialog. ... if I change the station info during a
  live contest, we should advise this info will not update the contest (or
  maybe we offer the opportunity to do so)?"* So: a CONTEST DETAILS dialog
  edits the values the contest stores -- the seeded station facts (zone,
  state, section, grid ...) and the Cabrillo header fields (Q61's categories)
  -- in the contest database; the station page keeps editing the station.
  Changing a station value while a contest is open says the contest keeps its
  own value, and offers to copy the new value into it (recommended: offer,
  never silently). This replaces the "hint beside the field" proposal. Its
  storage half is Q61 and the declaration fix found by the column audit. lcl-
  ui + log-database. Not built.

- **Q64** The New Contest drop-down now lists POTA as "Parks on the Air(r)
  Logging" (its friendly name -- every contest class shows its human name,
  your M9a ruling) where it used to say "POTA". Keep that, or should POTA's
  line stay "POTA"?
  **Answer:** (NY4I, 2026-10-16) *"I like the Parks on the Air with the
  trademark as you suggested."* Kept: POTA's line is its friendly name, "Parks
  on the Air(r) Logging". No change.

- **Q59** Inactive contests: SA Sprint and Locust are marked inactive and
  listed last, as you said. Any others? (A contest marked inactive still
  opens and scores an old log; it only moves to the bottom of the list.)
  *Partly answered in F26 (2026-10-15): MARAC, Ten-Ten, FISTS and QCWA are
  inactive; FISTS, QCWA Golden, WWL, XMAS and Locust retire. Any others?*
  **Answer:** (NY4I, 2026-10-16) *"Should inactive contests be in gray in the
  drop-down so they cannot be selected? ... I see no reason anyone would ever
  select it. It allows a transition period to see our port did not simply
  forget them."* Recommendation, for his yes: GREY AND NOT SELECTABLE in the
  New Contest drop-down, still listed (so the port visibly kept them) -- but
  an existing log of an inactive contest still OPENS, rescores and exports,
  and its ADIF still imports, because those are old logs, not new contests. No
  others named inactive. lcl-ui. Not built.
  **Grey settled (NY4I, 2026-10-19): "hide inactive contests".** A native
  list cannot grey one row, so inactive contests are HIDDEN from the New
  Contest list by default; a "Show inactive contests" box under the list
  lists them (the transition view -- the port visibly kept them), and one
  listed that way still cannot be chosen for a NEW contest. Old logs open,
  rescore, export and import as before.

- **Q52** Every contest's display name is now its row's friendly name, as you
  asked -- the name the New Contest drop-down will show at M9b. Twelve
  classes had a longer hand-written one: "ARRL International DX Contest - CW"
  is now "ARRL Inter. DX Contest, CW", "CQ World Wide DX - CW" is "CQ Worldwide
  DX Contest, CW", "General QSO" is "General QSO/DX Logging" (and the
  Sweepstakes, CQ WPX, NA Sprint and ARRL Digital ones). Which should the
  drop-down show? If the longer ones, the friendly name changes with them,
  and that also changes the summary sheet's `CONTEST:` line and the log
  database's friendly name.
  *Ruled in part (NY4I, 2026-10-15): "I disagree that the longer display name
  should have anything to do with the CONTEST: name in Cabrillo. The cab name
  should just be another definition in the contest class."* **It already is,
  and the question above was wrong to suggest otherwise:** the Cabrillo file's
  `CONTEST:` line is `GetCabrilloName` (`postunit.pas:2802`, through
  `CabrilloContestName`), and the display and friendly names never reach it.
  What a friendly-name change DOES reach is the printed summary sheet, whose
  "CONTEST:" line is the session's contest name with the friendly name in
  brackets (`postunit.pas:993`), and the log database's friendly-name column.
  Still open: which WORDS the drop-down shows.
  **Answer:** (NY4I, 2026-10-16) *"Let's use the full friendly name in the
  drop-down. If it gets too wide, we can reconsider."* The drop-down already
  shows the friendly name (M9b); what it does not do is show it WHOLE.
  `cboContest` (`uNewContestForm.lfm:96`) is 200 px at design time, stretched
  by its anchors to the panel, and the list opens at the combo's width, so
  long names are clipped. Measured across the 187 pinned friendly names: most
  fit in 38 characters ("RSGB International Sprint Contest, SSB", "Yuri
  Gagarin International DX Contest", "World Radiosport Team Championship");
  one outlier is 67, the IN7QPNE composite ("Combined Indiana, 7th Call Area,
  New England and Delaware QSO Party") -- the "too wide" case to reconsider if
  it is. So: the list must show each name in full, sized from the names at run
  time rather than a hard-coded width (lcl-ui). **Built 2026-10-19** with
  Q103: the list column is measured from the widest name at run time. The
  IN7QPNE name is 378 px and makes the dialog about 1111 px wide (was 740)
  -- the "too wide" case. **NY4I, 2026-10-19: "Keep full names at 1111
  px".** Settled.

- **Q35** Idaho dormant-county threshold: the rovers page says "makes 10 valid
  QSO's", the rules page "MORE THAN 10 contacts". 10 is implemented. The rovers
  page also says "only counties listed in RED are eligible", but the table has
  blue 500-point and red 1000-point counties; all are paid today. Which reading
  is the sponsor's?
  **Partly answered (NY4I, 2026-10-16):** *"Perhaps. This is an annual update
  as the rare counties change each year"*, with the sponsor's "2027 Bonus"
  table (25 counties, 500 or 1000). It matches the class's
  `IdahoBonusCounties` row for row. **RED settled:** re-read 2026-10-16, "Only
  counties listed in RED are eligible" refers to the MAP (idahomap2027.jpg);
  the table is the bonus list, so all 25 are paid, as today. **Still open: the
  threshold** -- the rovers page says "makes 10 valid QSO's", the rules page
  "MORE THAN 10"; 10 stays until the sponsor says otherwise. **New, from
  "annual update":** a table that changes every year cannot be one constant,
  or rescoring a 2026 log after the 2027 update pays the wrong counties.
  Proposal: the class keeps one table PER YEAR and picks it by the contest's
  own year (the QSO dates), so an old log keeps its year's bonus -- "a logged
  QSO reads its record". Adding a year is one new table, with a pin test that
  the current year has one.
  **Answer:** (NY4I, 2026-10-16) *"it is at least 10 qsos."* So the bonus
  needs 10 or more valid QSOs from the county -- exactly what the class does
  (`validQSOs >= IdahoBonusMinimumQSOs`, 10). No change there. All 25 table
  counties are paid (RED is the map). Still to build: one bonus table per
  year, chosen by the log's year, above.
  **Where (NY4I, same day):** *"In the contest class? That would not be
  terrible."* Yes -- in TContestIdahoQP, beside today's IdahoBonusCounties:
  one typed table per year, a lookup by the log's contest year that REPORTS a
  year with no table rather than paying nothing, and a pin test that fails
  when the current year has none (the yearly reminder). Not a data file: the
  class owns its scoring, and a typed table is checked before release.
  **An old contest (NY4I, same day):** *"you have to handle reviewing an old
  contest as you need to know which list of counties to use."* The year comes
  from the LOG, never today's clock, so a 2026 log opened in 2029 still pays
  the 2026 list; a log whose year has no table says so (no silent zero). NY4I:
  *"That does imply that in the contest database file, we do log the original
  start date of the contest."* Measured: the `contest` table HAS `start_time`
  and `end_time` columns, and NOTHING writes or reads them. Q99(b) seeds them
  at New Contest time; the lookup reads `start_time`, and for an older log
  where it is empty, the first QSO's date. **Which year the current table
  is:** the sponsor heads it "2027 Bonus", but the Wayback capture of
  2026-05-11 -- four months BEFORE the 2026 contest -- shows the identical
  table under the same heading (captures of 2026-03-15 and 2026-04-12 show the
  page with no table). So it is the list that was in force for the 2026
  contest, whatever the label says; an earlier claim here that TR4W pays 2026
  logs the wrong list is WITHDRAWN. Which contest years it covers (2026 only,
  or 2026 and 2027) is the sponsor's to say.
  **BUILT (2026-10-17).** `uContestBase.LogContestYear` is the one statement
  of a log's contest year: `TScoreTotals.LogStartTime` (the contest row's
  `start_time`, read once when the log opens -- `TLogRepository.LogStartTime`
  -- and filled by `uScoreTotals.GatherScoreTotals`), else the EARLIEST dated
  QSO in the view, else 0. Live entry, reload, rescore, the matrix and
  `/EXPORT` all score through `LOGEDIT.TotalScore`, so all read the same year;
  none reads the clock. Idaho's table is `IdahoBonusCounties2026`, registered
  for **2026 only** (2027 stays the sponsor's question, said in the code);
  `IdahoBonusCountyPoints` is where a year is added. A log with ten or more
  valid QSOs whose year has no table pays NO county bonus and writes ONE
  Error to `tr4w.log` naming the year and county (once per year per session);
  a log with no year at all says that instead. Tests (`uTestContestTotals`):
  `Test_LogContestYearReadsTheLog`, `Test_IdahoPaysTheTableOfTheLogsYear`,
  `Test_IdahoYearWithNoTablePaysNothingAndSaysSo`,
  `Test_IdahoStartTimeOutranksTheFirstQSO` and the yearly reminder
  `Test_IdahoHasATableForTheCurrentYear` (fails on the first run of a year
  with no table); `uTestLogRepository.TestTheContestStartTimeIsReadAtOpen`.
  The operator sees only the score without the bonus and the log line --
  no on-screen notice (a class touches no UI); whether one is wanted is open.

- **Q99** **A contest states when it runs** (raised by NY4I with Q15,
  2026-10-16: *"we should be storing the times and relative dates of the
  contest like the contest factory in TR4QT does"*). TR4W stores none today.
  TR4QT's `ContestMetadata` holds a month plus a rule STRING ("2nd Saturday",
  "Last full weekend") parsed at run time, and no time of day; it uses the
  date only to list upcoming contests first, and never refuses a contest
  outside it.
  **Recommendation:** each class states one or more occurrences, TYPED rather
  than parsed: month; anchor (Nth weekday, Nth full weekend, last full
  weekend, or a fixed date); the start day within it; start UTC; duration. A
  misspelt rule string yields no date and no error; a typed one does not
  compile. Worked example, NRAU-Baltic SSB: January, 2nd full weekend, Sunday,
  0600 UTC, 2 h (CW: the same at 0830 UTC). No inherited default (Q51's rule):
  a class with no regular date (General QSO, POTA) says so explicitly, and a
  pin test fails a class that states nothing.
  **Uses, in order:** (a) the New Contest drop-down lists upcoming contests
  first, as TR4QT does; (b) a new contest's start and end are seeded into its
  SQLite file from the next occurrence. Later, and only on your word: (c) flag
  a QSO logged outside the period. Like TR4QT, a contest always opens on any
  date. Sources: the sponsor's rules, then WA7BNM (which lists dates for every
  contest it carries, so a tool can propose each class's rule for checking by
  hand). Accept (a) and (b)?
  **Answer:** (NY4I, 2026-10-16) *"Proceed with your recommendation. The idea
  is when we present the new contest dialog, we can default to alphabetical
  list of contests or a check to offer them in date order so the next contest
  per the calendar are displayed first. That is what TR4QT was doing."*
  Accepted as recommended: each class states its occurrences, typed (month,
  anchor, start day, start UTC, duration), with no inherited default. Use (a),
  refined: the New Contest drop-down stays ALPHABETICAL by default, and a
  check box beside it re-orders by the next occurrence from today, so the
  coming contests are listed first. Use (b): a new contest's start and end are
  seeded from the next occurrence. Use (c), flagging out-of-period QSOs, is
  not asked for. Not built; the bulk of it is data (a schedule per class, from
  the sponsors, WA7BNM as the cross-check).

- **Q89** British Columbia QSO Party ADIF export: TR4W writes NO `STATE`
  (and no `CNTY`) for a BCQP QSO, because the old table named BC's area
  `VE7` -- not two letters -- and the export only writes a two-letter
  state. The BC class itself says its host is `BC`, and ADIF's `STATE`
  field does carry Canadian provinces. Should BCQP export `STATE:BC` (and
  the county) like the US parties do? M10 S6 deliberately kept today's
  output; this would change BCQP's ADIF, so it waits for you.
  *Recommended: yes, export BC.*
  **Proposed answer:** SETTLED BY Q19 (2026-10-15): STATE is ADIF's primary
  subdivision, provinces included. So BCQP exports `STATE:BC` and the county
  like the US parties.
  **Answer:** (NY4I, 2026-10-16) *"so yes"*, citing the ADIF specification:
  `STATE` is "the code for the contacted station's Primary Administrative
  Subdivision (e.g. US State, JA Island, VE Province)". So BCQP exports
  `STATE:BC`. **The county half does NOT follow**: ADIF's `CNTY` is an
  enumeration (Secondary Administrative Subdivision, ADIF 3.1.6 III.B.22)
  defined only for Alaska, Hawaii, the USA, the Russian entities, Ukraine,
  Japan, New Zealand and Spain -- nothing for Canada (DXCC 1). A BC regional
  district written as `CNTY` would be a value the spec does not allow, so BCQP
  writes no `CNTY`; the district still goes to the sponsor in the Cabrillo
  exchange. Not built.

- **Q34** Idaho rovers earn the dormant-county bonus per county they activate, but
  no QSO records the county it was sent from. Add a per-QSO "my county" (log
  field, entry, ADIF `MY_CNTY`), or keep scoring a rover as a fixed station in its
  MY STATE county?
  **Proposed answer:** SETTLED BY the Q13 audit (finding C) and the MY_CNTY
  ruling (Q19): yes, a per-QSO "my county". The log already has `my_county`
  (and `my_state`, `my_grid`) per QSO for exactly this and nothing writes
  them; a rover's QSO records the county it was sent from, ADIF exports it as
  `MY_CNTY`, and the dormant-county bonus counts from it.
  **Answer:** (NY4I, 2026-10-16) *"We really do not have a mechanism for
  rovers to change their county mid-contest in qso parties. If we did, then
  that would drive this answer ... We could sketch that out for future
  implementation if it answers this and handles it for other contests."*
  Searched D7 and this tree for "rover" (case-insensitive): every hit handles
  WORKING a rover (the `CALL/CTY` suffix, VHF `/R`), none BEING one. No `MY
  COUNTY` setting exists; the per-QSO `my_county` / `my_grid` / `my_state`
  columns exist and nothing writes them; the `\`-command hook
  `logsubs2.ProcessCallWindowCommand` has no caller. So the answer is the
  proposal, deferred: a per-QSO "my county" (and grid), written at logging
  time, set mid-contest by a call-window command such as `\COUNTY BNV` or
  `\GRID EM10`; the contest class decides what a move means (Idaho's dormant-
  county bonus counts distinct `my_county`; a party's rover dupe rule; VHF
  rover grids); ADIF writes `MY_CNTY` / `MY_GRIDSQUARE` per QSO. Sketch and
  open points: issue #87 (https://github.com/TR4W/TR4W-D12/issues/87). Until
  then Idaho scores a rover as a fixed station. Not built.
  **Follow-up (NY4I, same day):** *"There is a UDP command for example that
  goes in the callwindow, that should be processed in same case statement."*
  Right -- the call window's live commands are
  `MainUnit.CheckCommandInCallsignWindow` (ADIF, CAB, UDP, SCORE, PREF and ten
  more), whose `case` arms are numbered by POSITION in the word list;
  `TXON`/`TXOFF` sit in a separate `if` chain; the `\RADIO` procedure is dead.
  Step 0 of issue #87: one command table keyed by NAME, holding all of them,
  so the rover's `COUNTY`/`GRID` is one more entry. Open: an argument needs a
  separator the call window keeps, since the space bar is already a dupe
  check.
  **Decided (NY4I, same day):** typing ROVER in the call window opens a dialog
  listing THIS contest's counties from its .dom; typing filters, Enter picks
  -- so only a valid county can be chosen and nothing is parsed (NY4I: "I am
  not thrilled with finicky parsers"; ROVER=BNV, briefly agreed, is dropped).
  The current county shows in a new status element beside WK. All call-window
  commands move into one name -> handler table, guarded by unit tests and a
  lint. Detail: issue #87.
  **County line (NY4I, same day):** the dialog is a check-box list -- up to
  the contest's own CountyLineCountiesMax (California states 4; NY4I: "CAQP
  allows 4 for example"), so a county-line rover checks several. Each QSO
  stores every county it was sent from.

- **Q54** HamScore's one-QSO Cabrillo line writes Winter Field Day's FM
  contacts as `FM`; the Cabrillo file writes `PH`. Should HamScore ask the
  contest too? *Recommended: yes* -- one rule for both; it changes what
  HamScore receives for WFD FM QSOs.
  **Proposed answer:** SETTLED BY Q52's ruling (the Cabrillo form is the
  contest class's own definition): HamScore's one-QSO Cabrillo line asks the
  contest, as the file does, so WFD FM goes as `PH` in both.
  **Answer:** (NY4I, 2026-10-16) *"FM is a valid Cabrillo mode
  (https://wwrof.org/cabrillo/cabrillo-qso-data/). The WFD rules also state:
  The mode should be one of the valid Cabrillo modes. CW, PH, FM, RY, DG. It
  is preferred that you use RY or DG. So I am not sure what is in doubt."*
  What was in doubt was which of the two spellings is right, and the proposal
  picked the wrong one. So the PROPOSED ANSWER IS REVERSED: Winter Field Day
  writes an FM contact as `FM`, in the Cabrillo file and in HamScore alike.
  The class's `CabrilloModeString` override (FM written as PH, carried from
  D7's PostUnit) is deleted, so WFD takes the base's spelling. Scoring is
  untouched: an FM contact still scores as phone (1 point) -- that is the
  points rule, not the mode column. HamScore already writes `FM`, so the two
  agree once the override goes; it should still ask the contest's
  `CabrilloModeString` rather than keep its own map, so they cannot drift
  again. Corpus: `winter_fd_2025_w4ta` holds one FM QSO, so its `ref.cbr`
  (D7-produced, never regenerated) will differ on that one line; it becomes a
  recorded known divergence citing this answer. Not built.

- **Q61** CATEGORY-POWER is now one value (design 7.6). Four other Cabrillo
  categories have the same two-store shape: ASSISTED, BAND, MODE and OPERATOR
  start from the setting the New Contest dialog wrote, but the summary window
  writes MODE to a copy of its own and the other three nowhere, so a headless
  export reads a stale or empty copy. Make them one value each, the same way
  (no rescore -- no contest scores by them)?
  **Proposed answer:** SETTLED BY "a contest is its SQLite file" and 7.6: each
  of ASSISTED, BAND, MODE and OPERATOR is ONE value, set at New Contest time
  and stored in the contest database, which the summary window edits and a
  headless export reads -- no copies.
  **Answer:** (NY4I, 2026-10-16) *"Yes."* As proposed: ASSISTED, BAND, MODE
  and OPERATOR are one value each, set at New Contest time and stored in the
  contest database, which the summary window edits and a headless export
  reads. Not built.
  **Found by the database column audit (2026-10-16), both confirmed by reading
  the code -- neither has been run:** (1) the declaration is written on EVERY
  open, not once: `uLogStore.pas:1025` calls `SetEntryDeclaration`
  unconditionally, against its own "READ ONCE, WHEN THE LOG IS MADE" comment
  (~415). Harmless only because nothing reads the columns back yet; the moment
  Q61 reads them, every open would overwrite the operator's edits with the
  live settings. It moves under the new-log branch as part of Q61. (2)
  `qso.exchange_sent` is NULLed by every update: it is in
  `QSO_COLUMNS_UPDATABLE`, `BindUpdate` binds it from
  `FSentExchangeForNextSave`, and that is cleared after every save
  (`uLogRepository.pas:1926`) and set again only by the live save and the
  rebuild path -- so Edit QSO, the rescore and a network update each erase it.
  Also latent (nothing reads the column). Fix: take it out of the updatable
  list, as `qso_set_id` already was for the same reason, with a pin that an
  edit keeps it.
  **BUILT 2026-10-17** (`docs/SQLITE_LOG_SCHEMA_PLAN.md` §12f has the detail).
  The one home of each of the five categories is the log's `config` table --
  they were already contest-scoped settings, stated values are config rows,
  and that is where 7.6 put POWER -- so no schema change and no
  `user_version` bump. `uCbrSum.CabrilloTagText` answers the setting for all
  five when the window is closed; `_CATEGORY-MODE` no longer saves; the
  summary window commits each row through `SetCFGCommandValue` and then
  `LogStoreRecordContestStatement`, which writes that row into the log at
  once rather than at the next clean close; the 3830 report's Class line is
  repointed off the header store. No rescore (MODE's Salmon Run bonus is
  computed at total time). Both latent defects are fixed as proposed: the
  declaration is written only on the open that made (or migrated) the log,
  and after the contest row exists; `exchange_sent` is insert-only, with
  ~~`TLogRepository.SetSentExchange` for the rebuild path~~ (deleted
  2026-10-17 with that path, which overwrote the newest imported QSO --
  `docs/SQLITE_LOG_SCHEMA_PLAN.md` section 12g). Pins:
  `Test_Q61_AReopenedLogKeepsItsEntryDeclaration`,
  `Test_Q61_ACategoryChangeIsInTheLogAtOnce`,
  `TestAnEditKeepsTheSentExchange`, `Test_Q61_CategoriesAreOneValueEach`,
  each run against the old code and seen to fail. **Measured:** every
  corpus set's headless Cabrillo now carries the four lines and all 52 match
  D7's `ref.cbr`; the corpus stays 22/0/4 (it ignores the header).
  `test-contest-factory.sh` compares the header against frozen output that
  recorded the defect and reports 13 DIFF on exactly those lines -- NOT
  re-frozen; NY4I's call (`freeze-rescore-baseline.sh`).
  **Left as it was:** `SetCFGCommandValue` still records a contest-scoped
  command in the `tr4w.json` `commands/contest` bucket as a station default
  (`ApplyAndStoreCommand`), as it does for POWER. It never overrides a
  statement, and the log now always holds the statement once the window
  changed it; retiring that bucket is Q-M2a. ERMAK's extra values
  (MULTI-OP-2, 10M-15M-20M, 80M-40M-160M) cannot be held by any setting, so
  they reach a Cabrillo file only while the window is open, as before.

- **Q22** PACC: the row says `RSTAndQSONumberOrDomesticQTHExchange`, but every PACC
  session runs `RSTDomesticQTHExchange`. Which is the contest's exchange?
  **Answer:** (NY4I, 2026-10-16, with the PACC 2026 rules,
  https://veron.nl/wp-content/uploads/2025/12/PACC_2026_rules_eng.pdf) *"I
  believe the OR in RSTAndQSONumberOrDomesticQTHExchange is because Dutch
  stations send signal report (59) and two-letter province code BUT non-Dutch
  stations send signal report and a serial number."* Confirmed by rule 6 (non-
  PA: RST + serial from 001; PA: RST + one of 12 province codes) and rule 7.1
  (a foreign station scores only PA contacts; a PA station works everyone, PA
  included). So both exchanges are right, one per station, and the class
  already chooses them so: a PA entrant receives either (the row's OR
  exchange), anyone else receives RST + province (`RSTDomesticQTHExchange`).
  The question's "every session" was the contest matrix, which has no PA
  station. **Defect found:** the class's Cabrillo and ADIF sent column writes
  OUR SERIAL at every station. D7 did that only in the
  `RSTDomesticQTHExchange` arm (non-PA); a PA entrant took the OR-exchange arm
  and sent RST + its province (D7 `PostUnit.PAS:3372`,
  `uCabrilloExchange.pas:474`). So a Dutch entrant's log today carries a
  serial where the province belongs. Fix: the sent column chooses by station
  as `DescribeSession` does, with a PA variant added to the pins. **Built
  2026-10-16:** `TContestPACC.IsDutchEntrant` (the one station test) chooses
  the sent column; the PA rows of `uTestCabrilloColumns` and
  `uTestADIFSentExchange` pin province, or serial when MY STATE is empty.

- **Q16** Sprint SSB is its own contest, but its ADIF/Cabrillo name is
  `NA-SPRINT-SSB` and its friendly name "North American Sprint, SSB". Change to the
  sponsor's name (https://ssbsprint.com/rules/)? Its multipliers come from the
  `naqp` file with no DXCC, unlike the NA Sprints' North American DXCC. Intended?
  *Partly settled: the Cabrillo name is the class's own definition (Q52), by
  the name rule (D7's, else the enumeration), so `NA-SPRINT-SSB` stays unless
  the sponsor's page or its public logs say otherwise; the friendly name is
  Q52/Q53's. The multiplier half goes to the DXLog cross-check.*
  **Answer:** (NY4I, 2026-10-16) *"Yes that website and name appears
  correct."* The display and friendly name become the sponsor's, "North
  American SSB Sprint" (the heading of https://ssbsprint.com/rules/). The
  Cabrillo and ADIF name stays `NA-SPRINT-SSB`: WA7BNM (ref 242) gives that
  Cabrillo name, the ADIF enumeration lists it, and the sponsor names none.
  **Multipliers:** the sponsor's rule 10 settles the second half -- each US
  state and DC (KL7 and KH6 count as states), each Canadian province or
  territory, AND each North American country other than W and VE ("North
  American" by the CQ WW list). TR4W counts no countries (`NoDXMults`), so it
  undercounts; the class gets the North American DX multiplier the NA Sprint
  CW class already has. The sponsor counts 13 Canadian multipliers with NT and
  NU separate, and `naqp.dom` joins them as one (12): that is Q88's file
  question, which now covers the SSB Sprint too. **Built 2026-10-16:** the
  names, and the class's own `HasDXMultiplier` / `DXMultiplierKey` (North
  America but K, VE, KL and KH6; once per contest -- no `cfMultByBand`).

- **Q15** NRAU-Baltic: the contest calendar lists Cabrillo names `NRAU-CW` /
  `NRAU-SSB`; TR4W sends `NRAU-BALTIC-CW` / `NRAU-BALTIC-SSB`. Which is right?
  *Now answerable from the sources: the Cabrillo spec's contest list and the
  sponsor's public logs say which name is current.*
  **Answer:** (NY4I, 2026-10-16) *"Use the name from WA7BNM if it conflicts
  with what TR4W has currently. So it should be NRAU-SSB for the SSB
  contest."* So the Cabrillo `CONTEST:` names become WA7BNM's: `NRAU-SSB` (ref

  222) and, by the same rule, `NRAU-CW` (ref 220). The ADIF Contest_ID stays
       `NRAU-BALTIC-CW` / `NRAU-BALTIC-SSB`: those are the ADIF 3.1.6 enumeration's
       names, and ADIF import matches them. The friendly names already match
       WA7BNM's. TR4W has no Cabrillo import, so no older log is orphaned by the
       rename. **Times**, from the sponsor text NY4I pasted: the Sunday of the 2nd
       full weekend of January, SSB 0600-0800 UTC and CW 0830-1030 UTC, two
       separate contests (the sponsor also lists combined CW+SSB results, which
       needs no third class). WA7BNM's page contradicts itself (0630-0830 and
       0900-1100 for 2027 onward), so the sponsor's times stand. How a class stores
       its schedule is Q99. **Names built 2026-10-16.**

- **Q58** WRTC's row gives it IARU's friendly name, "IARU HF World
  Championship", so the two were identical lines in the drop-down. They now
  read "IARU HF World Championship [IARU-HF]" and "... [WRTC]" (the token in
  brackets, only where a name is shared). A name of WRTC's own, please -- it
  also becomes its friendly name, which the summary sheet's `CONTEST:` line
  and the log database show.
  **Answer:** (NY4I, 2026-10-16) *"World Radiosport Team Championship."*
  Built: it is WRTC's display and friendly name, so the drop-down shows it
  bare and IARU HF bare -- no two contests share a display name now, and the
  bracketed-token rule stays only for a future pair. The summary sheet's
  CONTEST: line adds the new name in parentheses after the contest name.
  Unchanged: Cabrillo and ADIF name WRTC, WA7BNM ref 67 (the IARU HF event it
  runs inside), domestic file iaruhq.

- **Q71** RSGB 1.8 MHz is a 160 m contest, but its class credits every band,
  as its row always did. Should it credit 160 m only? An off-band QSO would
  then score 0 and earn no multiplier (7.4). Separately, the UA4W
  Championship's New Contest prompt is a fixed English text that no
  catalogue translates. It also differs from the translated
  `TC_ENTERYOURRDAIDORGRID` ("for UA1A stations" against "for Russian
  stations"). Which wording, and should it be translatable?
  *Recommended: 160 m only; use the translated string with your wording.*
  *The band half is now Q98's (every contest states its bands; 7.4, Q44).
  Still open here: the UA4W prompt's wording.*
  **Band half ANSWERED (NY4I, 2026-10-15):** *"a 1.8 MHz contest like this
  (and ARRL-160 or CQ-160) would only allow points for 160."* So RSGB 1.8 MHz,
  ARRL 160 and the CQ 160 CW and SSB runnings each list 160 m as their only
  band (Q98's rule); a QSO on any other band scores 0 and is an automatic
  X-QSO. Today none of the four states a band. Not built. Still open below:
  the UA4W prompt's wording.
  **Answer:** (NY4I, 2026-10-15) *"Da."* The UA4W prompt uses the translated
  `TC_ENTERYOURRDAIDORGRID` as it stands ("for Russian stations"), replacing
  the fixed English text. Bands: 160 m only, above. Not built.
  **Built 2026-10-17:** the four classes state `UsesBand = Band160`; the UA4W
  prompt is `TC_ENTERYOURRDAIDORGRID` as it stands -- which reads "(for UA1A
  stations)", not "for Russian stations" as the recorded answer says.

- **Q69** MY ZONE, when nobody states it, is worked out from your call in
  the contest's own zone system. Most contests use ITU zones, so there it
  is the ITU zone: K0AAA gets 7, not CQ zone 4, in the UA4W Championship.
  7.12 calls MY ZONE your CQ zone, and IARU relies on the ITU answer. Should
  MY ZONE always be the CQ zone, with ITU-zone contests reading MY ITU ZONE?
  That would change IARU's set-up and messages when no zone is stated, so it
  would be its own step. *Recommended: yes, separately.* Until then the UA4W
  class asks a separate service for your CQ zone (design 8.2p).
  **Answer:** (NY4I, 2026-10-15) *"actually most contests when they mention
  zone mean cq zone and not itu zone."* This also corrects the question's
  premise ("most contests use ITU zones" was wrong). YES: MY ZONE is the CQ
  zone, everywhere it is not stated otherwise; the few ITU-zone contests (IARU
  HF, Croatian per Q95, and any other whose sponsor says ITU) read a separate
  MY ITU ZONE. Its own step: it changes IARU's set-up and messages when no
  zone is stated. Then the UA4W class's separate CQ-zone service (design 8.2p)
  can go. Not built.

- **Q83** HamScore now asks the contest whether its score may be posted.
  Until now only the post-scores window asked, so WRTC (no live score
  posting) still went to HamScore when HAMSCORE ENABLE was on. With this
  change neither WRTC nor IN7QPNE is posted. Is that right for WRTC?
  *Recommended: yes.*
  **Answer:** (NY4I, 2026-10-15) *"Correct. It is a very limited subset of
  contests that allow the RTC data to go to hamscore. The contestOnline scores
  is a different thing but the combined in7qpne would not be sent online since
  it is combined. WRTC could be for local competitors using TR4W."* Asked
  which for WRTC: **online scores yes, HamScore no.** So the two are SEPARATE
  permissions, where today one flag (`oaScorePosting`, read by `ContestPermitsScorePosting`) gates both: (1) the online
  scoreboard (post-scores window) -- IN7QPNE no, WRTC YES; (2) HamScore -- a
  very limited subset (RTC-capable, e.g. Minnesota); IN7QPNE and WRTC no. Not
  built. Q55 is live again (WRTC's posted XML carries no multiplier).

- **Q86** The Minnesota QSO Party is the only state party whose table row
  marks it "RTC capable" (live score posting through the RTC uploader).
  No other party has it. Intended, or a typo in the row?
  *Recommended: remove it unless Minnesota is posted to a scoreboard.*
  **Proposed answer:** From HamScore (researched 2026-10-14): the Minnesota
  QSO Party IS on its real-time scoreboard, so the flag is correct. No change.
  **Answer:** (NY4I, 2026-10-15) *"MNQP is indeed the only hamscore qso party
  of which I am aware."* The flag is correct: Minnesota keeps live score
  posting, and no other party gets it. No change.

- **Q85** Does 7QP allow the WARC bands? The 7QP class scores a 30 m CW QSO
  at 3 points (frozen matrix, `SEVENQP.matrix` QSO 09), and IN7QPNE now
  inherits that for every 7QP-judged QSO. Delaware excludes WARC by its
  sponsor's rules; nothing in TR4W says whether 7QP does. If it does not,
  the 7QP class should declare its bands the way Delaware's does, and
  WARC QSOs then score 0 (logged, never refused).
  *Recommended: check the 7QP rules page and tell me which bands.*
  **Proposed answer:** From the 7QP sponsor (researched 2026-10-14): 7QP
  **excludes WARC**, so the 7QP class declares its bands and WARC QSOs score

  0. The same page scores SSB 2 / CW 3 / **digital 4**; TR4W gives digital 2
     -- a second defect, fixed in the same commit.
     **Answer:** (NY4I, 2026-10-15) *"7qp does not allow WARC."* So the 7QP class
     states its bands (160-10 m without WARC, like Delaware) and a WARC QSO
     scores 0 and, under Q98, is an automatic X-QSO; IN7QPNE inherits it for 7QP-
     judged QSOs. The digital-4-points item in the proposal comes from the 7QP
     sponsor's page (rule-source order) and is kept as a fix in the same commit
     unless NY4I says otherwise. Not built.
     **Digital 4 built 2026-10-17** (CW 3, phone and FM 2), from the sponsor and
     DXLog's 7QP.txt (`POINTS_FIELD_BAND_MODE=ALL;ALL;ALL;ALL;4`). Matrix: 7QP and
     IN7QPNE, the host variant's two digital QSOs 2 -> 4, and totals.

- **Q72** Delaware's bands: "all HF bands except WARC, plus 6 m and up".
  The class counts 160 m and light as well as 80-10 m (no WARC) and 6 m up.
  Both are my reading of the summary, not of the sponsor's page. Are they
  in? A QSO on a band that is out scores 0 and earns no multiplier.
  *Checked against the sponsor's 2024 page (2026-10-14):* it says "All HF
  bands excluding WARC bands" and "6 meters and up", so **light is in**.
  160 m is not named either way, and the page's suggested frequencies do
  not list it. 1.8 MHz is strictly MF, not HF. So only 160 m is open.
  *Recommended: keep 160 m in unless you know the sponsor excludes it.*
  **Proposed answer:** From the sponsor's page (researched 2026-10-14): its
  suggested frequencies include 1860 kHz, so 160 m is in -- what the class
  already does. Light is in too. No change.
  **Answer:** (NY4I, 2026-10-15) First *"Light is in too" is not correct. Just
  HF bands* (160-10 m, no WARC). Then, shown the 2024 rules page
  (https://www.fsarc.org/qsoparty/rules-2024.html: *"DEQP also allows contacts
  on any band and mode 6 meters and up to include repeater contacts within
  Delaware"*): *"oh....I did not see that line. Then it is DC to Daylight..."*
  FINAL: 160-10 m without WARC, plus 6 m and up THROUGH LIGHT -- exactly what
  TContestDelawareQP.UsesBand already states. No change.
  NY4I: *"DC to daylight means all of the amateur radio spectrum including HF
  (but no WARC)."* Measured: the class states every band TR4W has except 30, 17
  and 12 m. TR4W has no 2200 m, 630 m or 60 m band (60 m is commented out of
  BandType) and nothing above 24 GHz but light, so those cannot be logged at all.

- **Q63** The New Contest dialog captions POTA's box "Activator" as plain
  English text, so no translation can reach it. Moved as it was. Give it a
  translatable string?
  **Proposed answer:** SETTLED BY the i18n rule (CLAUDE.md: a caption typed as
  plain English reaches no catalogue): "Activator" becomes a translatable
  string.
  **Answer:** (NY4I, 2026-10-15) *"activator is a universal term at least
  until I find a pota translation that tells me otherwise."* NO: "Activator"
  stays as it is, untranslated -- the proposal is withdrawn. Revisit only if a
  POTA translation shows a different word.

- **Q57** CQ WW RTTY's messages. A W/VE station sends RST, zone AND state
  (`599 05 FL`). D7 built those messages by briefly OVERWRITING MY ZONE with
  the zone, a space and MY STATE -- `05 FL` -- building the CQ, F3, F4, F5 and
  S&P messages from it, then restoring the zone (D7 `FCONTEST.PAS:181-199`).
  Since 7.12 a write to MY ZONE marks it as this contest's own value, so even
  that brief write would stop MY ZONE following MY CALL. Build the messages
  without touching MY ZONE?
  *Reworded 2026-10-15 -- NY4I asked what "zone state" meant: it was shorthand
  for that `05 FL` text, not a field. MY ZONE and MY STATE are the two
  fields.*
  **Already implemented with 7.12 (2026-10-13), by necessity:** the messages
  are built in a local (`WriteRSTZone(SendsStateAfterZone)`); MY ZONE and MY
  STATE are never written, and the messages are the same text D7 produced.
  **Proposed answer:** confirm -- no further change.
  **Answer:** (NY4I, 2026-10-15) *Yes* -- confirmed; already built with 7.12.

- **Q62** POTA ADIF export: WHOSE DXCC. We are the activator, in our park; our
  park goes out as `MY_SIG_INFO` / `MY_POTA_REF` and is right. The defect is
  about the OTHER station: a hunter at home who sends us a Canadian province
  (`ON`) is exported with `DXCC:291` -- the USA -- and `STATE:ON`, because the
  export writes 291 for anything that looks like a state, and that list
  includes the provinces (`uContestPOTA.pas:329`). (A hunter who sends a park,
  park-to-park, gets no DXCC written at all.)
  *Reworded 2026-10-15 -- NY4I read the 291 as OUR station: "why would a pota
  hunter operating in canada be considered a US station? When they setup and
  select their park, it would indicate VE-0001 and we should see they are in
  canada."* It is the worked station's DXCC, not ours. His point adds a second
  item: OUR `MY_DXCC` (and `MY_STATE`) could come from our park reference
  (`VE-0001` is Canada) -- today neither is written.
  **Proposed answer:** the worked station's DXCC comes from its CALLSIGN's
  country (VE3ABC -> 1, Canada), as in every other contest, never from the
  shape of what it sent; `STATE` stays what the hunter sent. Separately, write
  our `MY_DXCC` and `MY_STATE` from our park reference.
  **Answer:** (NY4I, 2026-10-15) *Yes* -- both halves. **Built 2026-10-17.**
  The worked station's DXCC is ADIF's number for its CTY entity
  (`uDXCCEntities`, generated by `tools/dxcc/gen_dxcc_entities.py` -- CTY.DAT
  carries no DXCC number, so the table joins it to the country-files CSV and
  checks every code against Club Log), written for every QSO with a known
  country. Our `MY_DXCC` is the `entityId` column of POTA's park list for our
  park, and `MY_STATE` its `locationDesc` when that names exactly one
  subdivision ADIF defines for that entity (US, Alaska, Hawaii, Canada); a
  multi-state park, or a country with no list, writes `MY_DXCC` alone, and a
  park not in the list writes neither and logs once. Canada's POTA prefix is
  `CA-`, not `VE-`.

- **Q41** ARRL VHF: September is set up with the contest name `'VHF QSO JUNE'`
  (the old code named both runnings), and January has never had any setup at
  all -- no 6 m start, HF bands left on. Intended?
  **Proposed answer (checked 2026-10-15 against ARRL's public logs,
  tools/public-logs/fetch_arrl_public_logs.py):** the Cabrillo `CONTEST:`
  lines are already right -- the 2026 January and June and 2025 September logs
  say `ARRL-VHF-JAN`, `ARRL-VHF-JUN` and `ARRL-VHF-SEP`, which the three
  classes write. The defect is the set-up: September's `'VHF QSO JUNE'` is not
  cosmetic, it heads the summary sheet (`postunit.pas:992-993`: "VHF QSO JUNE
  SUMMARY SHEET", "CONTEST: VHF QSO JUNE"); and January has none. Every
  January public log sampled starts on 6 m. So: all three runnings get June's
  set-up (start on 6 m, HF bands off), each with its own name -- `VHF QSO
  JANUARY`, `VHF QSO JUNE`, `VHF QSO SEPTEMBER`.
  **Answer:** (NY4I, 2026-10-15) *"each one gets its own name so ARRL-VHF-JUN,
  ARRL-VHF-SEP, etc."* So the session's contest name -- what heads the summary
  sheet -- is `ARRL-VHF-JAN`, `ARRL-VHF-JUN` and `ARRL-VHF-SEP`, the same
  spelling as each running's Cabrillo name (not the `VHF QSO ...` names
  proposed). All three get June's set-up (start on 6 m, HF bands off); January
  gains one. **Built 2026-10-17:** the Cabrillo names were already
  right; June and September now name their sessions `ARRL-VHF-JUN` and
  `ARRL-VHF-SEP`, and January gained June's `DescribeSession` (6 m, HF
  bands off) -- its session name was already `ARRL-VHF-JAN`, the default.
  January's matrix record is now June's line for line but for the ids.
  Pinned by `uTestContestSession.Test_EveryARRLVHFRunningHasJunesSetUpAndItsOwnName`.

- **Q98** (raised by Q51's wording, 2026-10-15) Off-band crediting is
  enforced for 2 of 186 contests. `UsesBand` (and, for Q44's RTC, a mode
  equivalent that does not exist yet) is overridden only by Idaho and
  Delaware; every other class credits every band, so a 30 m QSO in CQ WW
  or an FT8 QSO in a CW-only contest scores like any other. Your 7.4 ruling
  says the off-band rule "applies to basically any contest". Sweep every
  class to state the bands (and modes) its sponsor allows, one family per
  commit, with each changed matrix record re-frozen? *Recommended: yes* --
  bands from the same sources as F26 (Cabrillo spec, WA7BNM, DXLog's
  definition files), Q44's three first, and any contest whose sponsor
  page is silent left as every band and listed to you.
  **Answer:** (NY4I, 2026-10-15, as a scenario) *"I am working in the CQ WW
  SSB contest ... I see a DX station country I need on 17 meters (not a
  contest band). I do not want to open up my regular logger (DXKeeper) just to
  work this station. So I enter the DX callsign in TR4W. I work him and move
  on back to the contest. When I import the contest ADIF file to DXKeeper, I
  will get this 17m DX station. But since it is off-band, it should be marked
  X-QSO so I do not send it to the sponsor for credit. It should not be in my
  score totals or any of the other places if it were not an X-QSO."* So YES to
  the sweep -- every contest states its bands (and modes) -- and it adds the
  EXPORT half 7.4 did not have:

  - An off-band or off-mode QSO is logged normally and kept in the ADIF, so
    DXKeeper still gets it.
  - It scores 0, earns no multiplier, is not a dupe, is left out of the score
    totals and HamScore's counts (Q44), and is not a need-multiplier hint.
  - On EXPORT it is an X-QSO: the Cabrillo line is `X-QSO:`, and the ADIF
    carries `APP_TR4W_CLAIMEDQSO` `0`, the marker an X-QSO already gets.
  - **AUTOMATIC X-QSO -- 7.4 REVERSED (NY4I, 2026-10-15: "I thought about it
    and automatic X-QSO is OK.")** 7.4 had said an off-band QSO is "not an
    automatic X-QSO (that would be confusing to an op)". Now it IS one, and
    the log shows it as one too. Built as: a QSO is an X-QSO when the operator
    flagged it OR the contest's band/mode rule says it is off-band -- worked
    out, not written into the record, so a corrected band list re-classifies
    old QSOs on the next rescore with no data change (Q13: the record is the
    event).
  - Today none of this happens for 184 of 186 contests (no `UsesBand`), and
    even for Idaho and Delaware the export writes a plain `QSO:` line -- the
    `X-QSO:` prefix reads only the stored flag (`postunit.pas:3166`).
    Not built.
    **BUILD RULE (NY4I, 2026-10-15): every contest class LISTS ITS BANDS
    EXPLICITLY -- no inherited default.** Not even "HF without WARC", though
    that is what most contests are: a default is a guess for every class that
    forgets to override it. TContestBase.UsesBand stops answering True for every
    band, and a pin test over every registered contest fails if a class states
    no band list -- the way uTestCWFraming fails a radio that keys CW without a
    frame rule.

- **Q77** IN7QPNE's score. You said a combined score is not needed, and it
  would be nice to see the score of the party just worked. Nothing on screen
  can show more than one score today, so the window, the summary sheet and
  the Cabrillo `CLAIMED-SCORE` show points x multipliers over the whole
  combined log -- a number that is no sponsor's score. Should TR4W get a way
  to show one score per party, or should the Cabrillo claim nothing?
  *Recommended: a per-party score, as its own step; until then leave it.*
  **Answer:** (NY4I, 2026-10-15, on Q78; it covers Q77 too) *"defer how to
  display the score in each contest for in7qpne. I am undecided if it is
  important or how we would display this short of a tooltip over score with
  the breakdown or a new scoring window."* DEFERRED, both: TR4W keeps today's
  combined score and the worked party's view. Tracked as issue #86
  (https://github.com/TR4W/TR4W-D12/issues/86).

- **Q78** An Indiana, 7QP, NE or DE entrant who works a station in ANOTHER of
  the four parties: TR4W scores it by the worked party's rules only, as you
  ruled. The entrant's own sponsor may count it too (an Indiana station
  working Arizona earns an Arizona multiplier in the Indiana QSO Party).
  Each sponsor scores the shared log itself, so their results are not
  affected; only TR4W's points show one party's view. Is that right?
  **Answer:** (NY4I, 2026-10-15, on Q78; it covers Q77 too) *"defer how to
  display the score in each contest for in7qpne. I am undecided if it is
  important or how we would display this short of a tooltip over score with
  the breakdown or a new scoring window."* DEFERRED, both: TR4W keeps today's
  combined score and the worked party's view. Tracked as issue #86
  (https://github.com/TR4W/TR4W-D12/issues/86).

- **Q84** Indiana's rule is "a DX station is not a multiplier", and it looks
  for `DX` in capitals. Indiana's own file says `DX = DX`, but IN7QPNE's
  file says `dx = dx`, so in IN7QPNE an Indiana entrant's DX contact still
  earns the one `dx` multiplier. Change IN7QPNE's file to `DX`, or make the
  rule ignore case? *Recommended: change the file.*
  **Answer:** (NY4I, 2026-10-15) *"ignore case."* The RULE ignores case, not
  the file: a `DX` multiplier test matches `dx`, `Dx` and `DX` alike, so
  IN7QPNE's `dx = dx` stays and an Indiana entrant's DX contact earns no
  multiplier there. One rule for every party that tests for DX (Indiana, New
  York, BC -- see Q49). Not built.
  **Built 2026-10-17:** Indiana, New York and BC ask
  `uContestBase.DomesticMultiplierIsDX` (UnicodeSameText). No matrix line moved
  (no fixture QSO carries a lower-case `dx` multiplier to a scoring line);
  pinned in `uTestContestRulings2026Oct`.

- **Q82** County lines in IN7QPNE: Indiana and Delaware allow two counties,
  7QP four. TR4W checks the COUNT before it knows the counties, so IN7QPNE
  allows any number, as it always did. Teach the check which party the
  counties are in, or leave it? *Recommended: leave it until a line between
  two parties is real.* **Built 2026-11-22 (issue 85):** NY4I, on the issue:
  *"No, a rover cannot operate from across a state line for two counties."*
  A line whose counties route to two parties is refused; otherwise that
  party's own maximum applies (IN 2, DE 2, 7QP 4, New England none stated).
  The 7QP's 4 is now enforced for the 7QP alone too (`TContestSevenQP.
  ValidateQTHCount`), from ADDING_A_CONTEST's worksheet value: the 7QP rules
  text in docs/ContestRules states no maximum, so it awaits NY4I's
  confirmation (Q40); removing that one override reverts it.
  **Answer:** (NY4I, 2026-10-15) *"leave it but note it as a future item to
  fix (an issue is fine too for these future items)."* Left as it is; tracked
  as issue #85 (https://github.com/TR4W/TR4W-D12/issues/85). From now on, a
  "future item" answer gets an issue, linked here.

- **Q76** **A DEFECT IN TODAY'S EXPORT:** in every single-state party, an
  in-state station's ADIF labels every QSO with the HOST state -- a DE
  station working a PA station exports `STATE:DE` beside `QTH:PA`, which
  puts our state in the worked station's field.
  **Answer:** (NY4I, 2026-10-15) *"ADIF typically prefaces the local station
  fields with MY_ (as in MY_STATE). So if you write STATE in ADIF, that is the
  state of the worked station."* So `STATE` is always the WORKED station's
  state and our own goes in `MY_STATE`: a DE station working PA exports
  `STATE:PA` and `MY_STATE:DE`; working a Kent County station exports
  `STATE:DE` because HE is in DE. The rule for every `MY_` field is the same
  (`MY_CNTY`, `MY_GRIDSQUARE`, ...). Not built; it changes the ADIF of every
  in-state party log.

- **Q68** Reopening a log with no `.cfg` sets up the contest before the
  log's own rows are applied. The in-state test and the exchange messages
  are built then, so they use the station's state and zone rather than this
  contest's override. Before 7.12 this was the same, with the contest's
  value written into the station after set-up. MY CALL is already applied
  first for the same reason. Should the station-fact rows be applied first
  too? *Recommended: yes.* That would change set-up on reopen for a log
  whose override differs from the station.
  *Reworded 2026-10-15.* NY4I read this as moot ("we have an external program
  to convert cfg files. We should not have cfg files for contests going
  forward"). It is the opposite: "with no `.cfg`" is the ONLY reopen path from
  now on, because the contest database is the only source. On reopen, contest
  set-up (`FoundContest`) runs when the stored contest row is applied
  (`uSettingsEffects.pas:354`), and builds the in-state test and the exchange
  messages then -- before a MY STATE or MY ZONE override row is applied. So
  every reopened log whose contest overrides the station's state or zone sets
  up with the STATION's values until something re-runs set-up. The question is
  only the order: apply the station-fact rows (and, with Q65, MY CALL) before
  the contest row? *Recommended: yes.*
  **Answer:** (NY4I, 2026-10-15) *Yes.* On reopen, the station-fact rows (MY
  STATE, MY ZONE, LOCATION and, with Q65, MY CALL) are applied BEFORE the
  contest row, so set-up builds the in-state test and the messages from the
  contest's own values. Not built.

- **Q74** Delaware's Cabrillo header must have `ARRL-SECTION:` or
  `LOCATION:` (DE, your state or section, or DX). TR4W now refuses to write
  the file without a LOCATION, and you type it. Should TR4W fill it in from
  where you are? *Recommended: yes -- DE in state, else your state, else DX.*
  **Answer:** (NY4I, 2026-10-15) *"arrl section for LOCATION is set at new
  contest definition time as with the other values seeded from MY STATION."*
  So LOCATION is a station fact seeded into the New Contest dialog (from the
  station's section or state, as Q65/7.12 seed MY CALL, MY STATE and MY ZONE),
  and what the dialog holds at OK is the contest's value, stored in its
  database. The Cabrillo writer reads it from there. Not built.

- **Q65** MY CALL has the problem 7.12 just fixed for MY STATE and MY ZONE.
  When a contest is run under a club call (W4TA), the call is written into
  the station's MY CALL. The next settings save in the session, such as a
  Preferences edit, writes W4TA into `tr4w.json` as the station's own call.
  It was left out on purpose: about 120 places read MY CALL, and your
  country, continent and zone are derived from it. Should MY CALL become an
  overridable station fact too, as its own step? MY COUNTRY would then be
  derived from the call this contest uses. *Recommended: yes, separately.*
  **Answer:** (NY4I, 2026-10-15) *"conceptually there is my station call and
  the call I want to use as the contest. Just like in the case where I go to a
  different state from FL (which is in my station state), we can use these as
  the seed in a new contest definition/selection, but if I enter W4TA, then
  that goes into the contest database file."* YES, as its own step: MY CALL
  becomes a station fact a contest may override, exactly as 7.12 did for MY
  STATE and MY ZONE. The station's call (`tr4w.json`) seeds the New Contest
  dialog; a call typed there is the CONTEST's and is stored in that contest's
  database, never written back to the station. MY COUNTRY, continent and zone
  derive from the call the contest uses. Not built; about 120 readers of MY
  CALL to route through the resolver, so it is planned as its own stage.

- **Q24** FOC Marathon now reads N1MM's `APP_N1MM_EXCHANGE1` as the membership
  number when the record has no `FOC_NUM` (what the old code intended but never
  did). Confirm.
  **Answer:** (NY4I, 2026-10-15) *"Yes if we can get the import from N1MM
  (only when the cabrillo contest ID is ok, that is fine to use)."* So
  `APP_N1MM_EXCHANGE1` is read as the membership number only when the record's
  own `CONTEST_ID` names the FOC Marathon. **Not so today:**
  `TContestFOCMarathon.ApplyADIFImport` also runs for a record with NO
  `CONTEST_ID` imported into an FOC log, and uses the tag there too. **And the
  id must be matchable:** `FindContestByADIFContestId` takes an exact id or a
  listed former id; FOC's is `FOC MARATHON` (space), DXLog's
  `FOC_MARATHON.TXT` writes `FOC-MARATHON` (hyphen), and N1MM's spelling is
  not yet known. To build: gate the tag on the record's CONTEST_ID, and add
  N1MM's spelling to FOC's accepted ids -- **NY4I: what CONTEST_ID does N1MM
  write for the FOC Marathon? A sample N1MM ADIF settles it.**

- **Q17** Locust (inactive): the calendar says CW only, 80 and 40 m, no
  multipliers. TR4W scores every band and mode and counts domestic multipliers.
  State its bands and drop the multipliers, or leave an inactive contest as it was?
  **Answer:** (NY4I, 2026-10-15) *"Q17 and Q36 are retired so not needed."*
  MOOT: Locust is RETIRED, joining FISTS, QCWA Golden, WWL and XMAS (F26).
  Retired = off the New Contest list; its enum member and `ContestTypeSA`
  spelling stay so old logs open (Q10 asks whether its class goes to a generic
  one). Its bands, multipliers and K6VVA bonus stay as they are.

- **Q36** Locust: 5000 points per QSO with K6VVA or name LOCUST, multiplied like
  any QSO point. Is that the rule, or a one-time bonus after multiplication?
  **Answer:** (NY4I, 2026-10-15) *"Q17 and Q36 are retired so not needed."*
  MOOT: Locust is RETIRED, joining FISTS, QCWA Golden, WWL and XMAS (F26).
  Retired = off the New Contest list; its enum member and `ContestTypeSA`
  spelling stay so old logs open (Q10 asks whether its class goes to a generic
  one). Its bands, multipliers and K6VVA bonus stay as they are.

- **Idaho-cfg** The template `target/dom/Idaho QSO Party.cfg` has never shipped in
  the installer. Ship it, or delete it now that the New Contest dialog creates the
  contest?
  **Answer:** (NY4I, 2026-10-15) *"Why would we ship any .cfg files in the dom
  folder? Those are only DOM files."* Neither: DELETED, with `Delaware QSO
  Party.cfg`, the same kind of template added at 8.2q. Nothing read either
  (the installer lists its `dom` files by name and names no `.cfg`); a new contest
  is its SQLite file alone -- the New Contest dialog writes no `.cfg` (since
  `66ac1ebe`); a `.cfg` is only read, to import an old or external contest.

- **Idaho-DC** Idaho's in-state multipliers include the states and provinces but
  not DC; the sponsor says "each US state". Should DC count?
  **Answer:** (NY4I, 2026-10-15) *"DC is not a state."* DC does not count as
  an Idaho multiplier -- what TR4W does today. No change.

- **Q29** "Out-of-state stations work only the host state" is now the default for
  every state party. I could confirm it from the sponsor for NC, CA, WA, BC, AZ,
  FL and ID. Not checked: Michigan, Minnesota, Missouri, Texas, Ohio,
  Pennsylvania, New York, Virginia, Wisconsin, Tennessee, Colorado, Indiana.
  Does any of them let out-of-state stations work each other?
  **Answer:** (NY4I, 2026-10-15) *"That is true for qso parties in general."*
  The default on the state-QSO-party base stands for every party, the twelve
  unchecked ones included; a party whose sponsor says otherwise overrides it,
  as any contest rule does. Already so; no change.

- **Q32** Missouri: a "peak-hour" bonus (+1 per 80/40 m QSO logged 1400-1959 UTC,
  up to 250) is counted in live entry only and lost when the log is reopened.
  WA7BNM's rule summary has no such bonus (only W0MA and K0GQ +100 each, and +100
  for an electronic log). Real rule? If yes it is computed from the whole log; if
  no it is deleted.
  **Answer:** (NY4I, 2026-10-15) *"The wall clock logged into the log record
  determines this."* **The bonus is real** -- the sponsor's 2026 rules
  (https://www.w0ma.org/mo_qso_party/results/thisyear/moqp-2026-rules-
  final.pdf, Points, rule 7): *"Any valid contacts made between the hours of
  1400 UTC Saturday to 2000 UTC Saturday and 1400 UTC Sunday to 2000 UTC
  Sunday on the 40 and 80 meter bands will count as an additional point each.
  Up to 250-point bonus can be added to the total score."* WA7BNM's summary
  omitted it. So it is computed over the WHOLE LOG from each QSO's own logged
  time and band (Q13: never the clock now), counting valid QSOs only (no dupe,
  no 0-point off-band QSO), capped at 250 -- and it survives reopening the
  log. The same page confirms the W0MA and K0GQ +100 each (rules 4-5); the
  +100 for an electronic Cabrillo log (rule 6) is the sponsor's to award. Not
  built: today the tally is counted at live entry only and is lost on reopen.
  **Built 2026-10-17:** `TContestMissouriQP.BonusPoints` counts the view --
  one point per QSO that is not a dupe, is credited (`UsesBand`, and Q107's
  host-area rule -- the two questions `ScoreQSO` asks first), is on 80 or
  40 m and has a logged hour of 14 to 19 UTC (both days: the contest runs
  1400-0400 and 1400-2000), capped at 250, beside the W0MA/K0GQ stations.
  `TalliesLiveQSO`, `TScoreTotals.LiveSessionTally` and
  `LOGDUPE.LiveSessionTally` are deleted, so no bonus is counted as QSOs are
  logged. No matrix record moved (its QSOs are logged at 12xx UTC); pinned
  by `uTestContestTotals.Test_MissouriPeakHourBonus` (edges, both days,
  every mode, dupe, out-of-state, the cap, the final score).

- **Q38** Winter Field Day's score is points x band-modes x power factor, with no
  DX multiplier, yet its session counts DXCC multipliers
  (`ARRLDXCCWithNoARRLSections`). Like Field Day (no multipliers at all), should it
  be none? Only the remaining-multiplier display would change.
  **Answer:** (NY4I, 2026-10-15) *"Winter FD does not count DXCC multipliers
  or at least it did not in D7."* So: none, like Field Day. **For the record,
  D7 did TRACK them** -- `FCONTEST.PAS:414` sets `ActiveDXMult :=
  ARRLDXCCWithNoARRLSections` for Winter Field Day, so the multiplier sheet
  and the remaining-multiplier window counted DXCC countries -- but never
  SCORED them: the score is points x band-modes x power factor (the summary
  report's Winter FD case, `PostUnit.PAS:871`). The ruling removes the
  tracking too. Not built: `TContestWinterFieldDay.HasDXMultiplier` becomes
  False; only the multiplier displays change, no score moves.
  **Built 2026-10-17:** `HasDXMultiplier` False, `DXMultiplierKey` deleted. No
  score moved (matrix, corpus). Also moved, by the same cause: the rescore
  re-derives a record's country only for a contest with a prefix, zone or DX
  multiplier (`RecomputeQSOScoring`), so a Winter FD rescore now keeps each
  record's stored country -- the factory oracle's one W4I record (stored KP4)
  loses the `DXCC:291` tag in the rescored ADIF, matching the D7 reference.

- **Q30** Winter Field Day accepts `MX` as a QTH. It still exports as `ARRL_SECT`
  and imports as a section. Is `MX` "DX" under the "DX is never a section" rule?
  **Answer:** (NY4I, 2026-10-15) *"The section is MX in cabrillo and
  srx_string. The current D7 implementation of winter fd is the right guide."*
  So `MX` is a section, not DX. Checked against D7: entry accepts `MX`
  (`LOGSTUFF.PAS:1364`), ADIF writes `ARRL_SECT` and `CLASS` for any QTH but
  `DX` (`PostUnit.PAS:1958`), Cabrillo writes the QTH in the section position
  (`uCabrilloExchange.pas:377`), and import reads `ARRL_SECT` back as the
  section (`MainUnit.pas:7814`). `TContestWinterFieldDay` already does all
  four. No change.

- **Q31** Any refused exchange with no precedence in it (e.g. `599` alone) now
  says `Missing precedence (Q A B U M S)`. Is that wording acceptable?
  **Answer:** (NY4I, 2026-10-15) *Yes* -- the wording stands. No change.

- **FD-DX** You wrote "or with a bad ARRL section or DX on field day" next to the
  refusal ruling. Earlier you said a DX station *can* be worked (`1D DX`). Did you
  mean (a) an example of an existing error, e.g. a W station sending `DX` as its
  section, or (b) that a DX contact should be refused in Field Day?
  Today: Field Day accepts DX.
  **Answer:** (NY4I, 2026-10-15) *"A W should never be logged with DX as that
  would be an invalid domestic qth."* Reading (a): an example of an existing
  error, not a ban on DX. A DX station is still worked as `1D DX` (7.1); `DX`
  from a station whose country has ARRL/RAC sections is an invalid section and
  is REFUSED at entry with an error (7.10). Not built: today Field Day accepts
  `DX` from anyone (`ParseClassDomesticOrDXQTH`). How an ADIF import holding
  such a record behaves is to be proposed with the change.
  **Measured 2026-10-17: typed entry ALREADY refuses it.** `W1AW`, `VE3ABC`
  and `KH6ABC` sending `2A DX` / `1D DX` were run through `ParametersOkay` in
  both Field Days (temporary matrix rows, removed): all refused, "Invalid ARRL
  Section" -- a domestic call goes to `FoundDomesticQTH`, and `arrlsect.dom`
  has no `DX`. Nothing was built. **Proposed for a logged one** (import, peer,
  rescore), the Q107 shape: Field Day's `CreditsWorkedStation` answers False
  when the record's QTH is `DX` and its country has ARRL/RAC sections, so it is
  logged and exported but scores 0 and earns nothing -- the one predicate
  shared with entry. Awaiting NY4I.

- **Q44** Three contests keep their band rule inside their scoring, not as the
  contest's bands: RTC (0 points and no multiplier off 40/20/15/10 m or off
  CW/SSB), and CQMM and WRTC (0 points off 80-10 m, but the multiplier still
  counts). Your off-band ruling is 0 points and no multiplier. State each one's
  bands the standard way? *Recommended: yes* -- RTC changes nothing visible; CQMM
  and WRTC stop crediting a multiplier from an off-band QSO.
  **Answer:** (NY4I, 2026-10-15) *Accept.* RTC, CQMM and WRTC state their
  bands (and RTC its modes) the standard way. NY4I added: *"off-band (or off-
  mode) are not added to the score since they are zero. They are likewise not
  added to the qso counts sent to hamscore. But it is ok to increase the qso
  number we sent."* So an off-band or off-mode QSO is logged, scores 0, earns
  no multiplier, is left out of the QSO counts posted to HamScore, and still
  advances the sent serial number. Not built; what HamScore's counts include
  today is to be measured first.

- **Q13** Oregon QSO Party scores by the radio's current mode, not the QSO's, so a
  rescore follows the radio. Fix when OQP gets its class? *Recommended: yes* (the
  same kind of fix as the Croatian clock).
  **Answer:** (NY4I, 2026-10-15) *"a rescore should never follow the radio.
  The whole idea of capturing the event source was the mode at the point in
  time it was logged. The current radio mode is irrelevant (as is the current
  operator for example). Once in the database as the event of logging a QSO is
  captured, that is kept. A subsequent edit simply updates what the operator
  edits."* A RULE FOR EVERY CONTEST, not only OQP: scoring, dupes, multipliers
  and exports of a logged QSO read the QSO record and nothing live. **The OQP
  arm itself is already gone:** it was the Ontario QSO Party's
  `OQPQSOPointMethod`, which no D7 contest row named, reachable only through
  an operator's `QSO POINT METHOD`, and deleted at M10 (Q11).
  **AUDIT 2026-10-15 (contest-scoring, read-only).** Rescore, network receive,
  `.TRW` import and the scoring classes read NO live state; the exchange
  parser's `ActiveMode` reads are reached only from live entry (and the
  contest matrix sets them first). D7's rescore read the clock (Croatian at
  23:30 doubled every QSO); that is already fixed here. Found, none fixed yet:

  - **A1 Alt-E (SO2R edit)** -- `so2r_swap` is cleared only after a
    SUCCESSFUL save (`uEditQSO.pas:806`); cancel, Escape or a refused save
    leaves it set, and the next ordinary Edit QSO writes the inactive radio's
    band and frequency captured at that old Alt-E. While set, the form's own
    Band and Frequency edits are ignored. D7 the same.
  - **A2 ADIF import** stamps a record with no `OPERATOR` with whoever is
    logged in now (`uADIF.pas:1294`). D7 the same.
  - **A3 Cabrillo** prints a digital QSO's report as SNR-to-RST or `599`
    depending on whether WSJT-X is enabled NOW (`postunit.pas:3041`), so one
    log exports two ways. D7 the same.
  - **B WSJT-X** -- a QSO logged in WSJT-X goes through live entry: its time
    and operator are overwritten with the arrival time and the current
    operator, RST checks follow the radio's mode, and under QSO NUMBER BY BAND
    it takes the radio band's serial. D7 the same.
  - **C rover / station facts** -- scoring reads the CURRENT grid, state,
    power and county on a rescore. The schema has `my_grid`, `my_state` and
    `my_county` per QSO for exactly this, and nothing writes or reads them.
    Joins the known `exchange_sent`-never-written gap and F26 group B.
  - **E1 Edit QSO** computes points BEFORE reading the edited fields
    (`uEditQSO.pas:491`), so the copy sent to network peers carries pre-edit
    points (the local rescore corrects it; a peer only with AllowAutoUpdate).
  - **E2** the rescore keys FM dupes as FM; `LoadinLog` folds FM into Phone.

- **Q7** Apply the NRAU pattern (a base + CW/SSB children) to every two-mode pair?
  So far only NRAU-Baltic has it; NA Sprint CW/RTTY and the other pairs are
  siblings or copies. *Recommended: only where the two rows are genuinely one rule
  today; otherwise copies.*
  **Answer:** (NY4I, 2026-10-15) *Accept.* A base with CW/SSB children only
  where the two rows are genuinely one rule today; otherwise copies. Q43 asks
  which pairs qualify.

- **Q9** Should an operator-edited CQ memory survive re-selecting the contest?
  *Recommended: yes -- an edited memory is an operator statement.*
  **Answer:** (NY4I, 2026-10-15) *Accept.* An operator-edited CQ memory
  survives re-selecting the contest. Not built.
  **Built 2026-10-17, within a session.** A CQ memory the operator states
  (the Alt-P dialog's `TryApplyMessageCommand` -- its only caller -- and the
  line-input edit) is latched in LogCW, and every default CQ memory set-up
  writes (the contest's `TSessionDefaults` memories and the engine's default
  exchange messages, CQ F3) goes through `SetContestDefaultCQMemoryString`,
  which leaves a latched one alone. The latch belongs to the contest set up
  last: FoundContest's head forgets it when a DIFFERENT contest is set up,
  so one contest's edit is never carried into another (which then writes its
  own default, as before). Exchange memories and the CQ EXCHANGE template
  are not CQ memories and are unchanged. Pinned by `uTestOperatorCQMemory`;
  no matrix record moved. The two memory setters' slot guards were lifted
  into one `FunctionKeyMemorySlot` (third user). **Found, not fixed: an
  edited memory is lost on RESTART** -- `uLogStore.CaptureConfiguration`
  writes every memory to the log's `message` table at close and NOTHING
  reads that table back (no `SELECT` from it anywhere; `uEditMessageForm`'s
  "that is where they come back from" is wrong). Restoring it needs a
  decision first: the table holds every memory, contest defaults included,
  so restoring all of it would pin a default made from an old MY STATE.

- **Q37** `LOGGRID.ConvertGridToLatLon` reads past the end of a grid shorter than 4
  characters, so a malformed grid's score depends on leftover memory (identical
  ALRS QSOs scored 43, 42, 42). Tesla and European VHF read short grids the same
  way. Fixing it changes scores for malformed grids in every grid contest. What should a malformed grid score? *Recommended: fix the
  read; a grid that is not a grid scores as no distance.*
  **Answer:** (NY4I, 2026-10-15) *"a malformed grid should never have been
  logged."* Read as: a grid exchange that is not a grid is REFUSED at entry
  with an error, the 7.10 rule for an invalid exchange -- and, as my reading,
  an ADIF import holding one fails like any other bad record (call, band, mode
  and time named, nothing imported). The read past the end is still made safe,
  so a log that already holds one scores it as no distance instead of leftover
  memory. Not built.
  **Built 2026-10-17 -- the read; the entry half measured; the import half
  not built.** ONE predicate decides what a grid is:
  `uGridShape.IsGoodLookingGrid` (Tree's `GoodLookingGrid` rule lifted
  unchanged -- the one the grid parsers refuse a typed grid by). LOGGRID's
  distance answers 0, the heading -1 and lat/lon 0/0 for anything it
  refuses, and reads nothing; each class scores such a QSO by its own rule at
  distance 0 (ALRS guards its logarithm: the distance term is 0). The matrix
  moved points in 11 grid contests and nothing else, every moved QSO
  carrying a grid field that is not a grid (empty, `CT`, `FL`, `ON`, `HI`, or
  ALRS's MY STATE `KS`). **Entry, measured:** every grid FORMAT parser
  already refuses a malformed grid through `GoodLookingGrid`; no grid
  contest but ALRS stored a non-grid QTH in the frozen matrix. Two cases are
  questions, not built: (a) ALRS parses its QTH as a domestic QTH, taken as
  typed and used as a grid, and an RDA entrant's QTH is a district -- whether
  its exchange is a grid is the sponsor's; (b) the RST-and/or-grid parser
  (ARRL VHF x3, CQ VHF, Stew Perry) logs `599 FN3` as a QSO with NO grid,
  dropping the token, because it accepts RST alone -- refusing the token
  needs a ruling on RST alone. **Import, not built:** there is no
  per-contest answer for which field holds the received grid, and two
  disagree today -- ARRL Digi imports `GRIDSQUARE` into `DomesticQTH` but
  scores `QTHString`; a refusal built on either field would refuse good
  records or pass bad ones. Also noted: "no distance" scores the CLOSEST
  bucket in the Cup RF (35, where no QTH at all scores 1) and Tesla (10).
  Pinned by `uTestMalformedGrid`.

- **Q46** Ten-Ten scores 2 for every QSO: the "2 with a Ten-Ten number, else 1"
  test can never be false (a 16-bit field compared with -1). Should a QSO with no
  Ten-Ten number score 1, as the code was evidently meant to?
  **Proposed answer:** From the F26 research (`docs/F26_EXCHANGE_LAYOUTS.md`):
  2 points with a 10-10 number, 1 without, as WA7BNM and DXLog `TENTENQP.txt`
  state it. It is item C11 of F26's build list.
  **Answer:** (NY4I, 2026-10-15) *Yes* -- the proposed answer stands.

- **Q56** (decided under the delegation; please confirm) A contest's sent
  state now stands for the whole session: a MY STATE line after CONTEST in a
  `.cfg`, or a Preferences edit mid-contest, no longer changes what Canada
  Day/Winter, the Russian DX contests or the Cup RF send. The alternative
  would have sent a stale state after reopening a log (design 8.2m).
  *Recommended: accept.*
  **Proposed answer:** Decided under the delegation and implemented (design
  8.2m).
  **Answer:** (NY4I, 2026-10-15) *Yes* -- the proposed answer stands.

- **Q75** What are the Delaware QSO Party's WA7BNM calendar id and log
  submission address? Both are blank, so its calendar menu item is greyed.
  **Proposed answer:** From WA7BNM (researched 2026-10-14): calendar id
  **240**; logs go to the sponsor's Gmail address on its page, to be copied
  exactly when the class is filled in.
  **Answer:** (NY4I, 2026-10-15) *Yes* -- the proposed answer stands.
  **Built 2026-10-17:** WA7BNM 240, and `qsoparty@gmail.com` -- the
  sponsor's rules page (fsarc.org, `qsoparty/rules-2024.html`) says
  "qsoparty at google's mail system", and WA7BNM's ref 240 page
  writes `qsoparty[at]gmail[dot]com`; both read that day.

- **Q81** New England county abbreviations: IN7QPNE's file spells them
  state first (`MEAND`) and uses Connecticut's new planning regions
  (`CTCAP`); NEQP's own file spells them county first (`ANDME`) with the
  eight old CT counties. Which does the NEQP sponsor use now? IN7QPNE works
  out the party from its own file's spelling, so it is right either way;
  this is about the two files agreeing.
  **Proposed answer:** From the NEQP sponsor (researched 2026-10-14): state
  first (`MEAND`) and the Connecticut planning regions. So IN7QPNE's file is
  current and NEQP's `neqso.dom` is stale, to be brought into line.
  **Answer:** (NY4I, 2026-10-15) *Yes* -- the proposed answer stands.
  **Built 2026-10-17.** The sponsor's list (neqp.org, "NEQP County
  Abbreviations", read that day): 68 -- CT 9 planning regions, MA 14, ME 16,
  NH 10, RI 5, VT 14 -- and DXLog's `NEWEQP.txt` names the same 68 codes.
  `in7qpne_cty.dom`'s New England entries are exactly those 68, so
  `neqso.dom` now carries them verbatim (keys state first, `MEAnd`; aliases
  the sponsor code and the old county-first spelling, `MEAND, ANDME`; the
  three old CT counties in7qpne maps to a region, `HARCT`/`TOLCT` Capital and
  `NHVCT` Naugatuck, still typed), and `neqsow1.dom` the same keys mapped to
  their state for a New England entrant, keeping its short aliases (two
  defects fixed on the way: Windham and Windsor had each other's, and
  `WAM. WASHM` was one alias with a full stop). New England's
  `ADIFCountyState` reads the key's FIRST two letters. Matrix: NEWEQP's
  host-area QSO 37 only (its QTH is the first key: `ADDVT` -> `CTCAP`, ADIF
  `STATE` `VT` -> `CT`), in all three variants; its parse section still
  types `CT`/`MA` because the identity names no domestic file (set-up picks
  NEQSO or NEQSOW1). IN7QPNE unchanged. Not touched: in7qpne_cty.dom's own
  `^Lower CT Rivier` display name, now copied into both files.

- **Q18** Jock White Field Day (https://www.nzart.org.nz/activities/contests/jwfd):
  are ZL contacts 5 CW / 3 phone and non-ZL 10 still the rule? Digital and FM score
  3 today. Your own branch is never a multiplier -- does the sponsor count it?
  **Answer:** (2026-10-15, from NZART's own page, which NY4I supplied; rules updated
  21 April 2025.) **No to the 10:** since October 2023 contacts score the same
  inside and outside ZL -- **CW 5, phone 3** -- and overseas contacts must be in
  Oceania. **Own branch: does NOT count**, which matches TR4W today (a same-branch
  QSO scores points, no multiplier). The page names only phone and CW (80/40 m), so
  digital and FM are not modes of this contest. Three further defects came out of
  the same page -- hourly dupe periods, a serial per band, the field-station QSO
  minimum -- recorded in `docs/F26_EXCHANGE_LAYOUTS.md` (Q10). To fix in its own
  commit with a matrix re-freeze.

- **Q60** The off-time minimum (the gap that counts as a break) is 60 minutes
  for CQ WW and 30 for everything else -- but the two places that use it
  disagree about IARU: the main window's on-screen operating time uses 60 for
  CQ WW **and IARU HF** (n4af, 4.115.4), the summary sheet's OPERATING TIME
  uses 60 for CQ WW only (and reads it from the contest NAME, so a stated
  `CONTEST NAME` changes it). Same in D7. The IARU HF rules have no off-time
  rule that I know of. Which is right for IARU -- 60 or 30? Once you say, it
  becomes one value on the contest and both places use it.
  **Answer:** (NY4I, 2026-10-15, from DXLog.net's contest definitions.) CQ WW is
  **60** -- `CQWW.txt` has `MIN_OFF_TIME=60`, which NY4I called confirmation. IARU HF
  is **not** 60: `IARUHF.txt` sets no `MIN_OFF_TIME` at all (33 of DXLog's 543 files
  set one, and IARU's own are its VHF/UHF and field-day events, at 120). So IARU HF
  takes the default 30, and the main window's IARU arm (n4af, 4.115.4) is the one that
  is wrong. Implementation: the off-time becomes one value the contest states, which
  both the main window and the summary sheet read, so the summary sheet no longer
  derives it from the contest NAME.
  **IMPLEMENTED 2026-10-15.** `TContestBase.MinimumOffTimeMinutes` (base 30);
  `TContestCQWWBase` (CW and SSB) and its sibling `TContestCQWWRTTY` say 60 --
  the three tokens `Pos('CQ-WW', ...)` matched. `PostUnit.CalculateTotals`
  (the summary sheet's OPERATING TIME and the CT1BOH window's per-band times)
  asks `ContestIdentity(Contest)`, and its rule is `GapIsOperatingTime`. Its
  `CONTEST NAME` test is deleted: a stated name no longer changes the break.
  **THE MAIN WINDOW'S COPY WAS DEAD, NOT WRONG IN EFFECT**: it wrote
  `MainUnit.T1`, and nothing read it -- LOGWIND's reader sat inside a `{ }`
  comment in D7 as well. It is deleted, not pointed at the contest, so the
  on-screen times do not change for IARU or any contest (the on-air counter
  has no break rule). Pinned by `uTestContestUI`
  (`Test_OnlyCQWWHasASixtyMinuteBreak`, `Test_AGapCountsUpToTheBreak`).
  ~~Still open: whether CQ WW RTTY's own rules set a different off time.~~
  **Answered (NY4I, 2026-10-15, quoting the CQ WW RTTY rules):** the Classic
  overlay's *"off times are a minimum of 60 minutes during which no QSO is
  logged"*. So CQ WW RTTY stays at 60, which is what it already uses.
  No code change.

- **Q87** IN7QPNE's New Contest prompt names its "area" as `IN7QPNE` -- a
  token, not a place -- and the prompt shows it twice. Should it read
  something like "Indiana, 7th area, New England or Delaware"?
  *Recommended: yes; the composite class can state its own prompt.*
  **Answer:** (NY4I, 2026-10-14) *"Your recommendation."* The composite
  class states its own prompt naming the four areas, shown once.

- **Q90** Rover calls on ADIF export. TR4W writes a state party's rover
  (`KG1S/MON`, suffix = the QSO's county) as the bare call plus
  `APP_TR4W_ROVERCALL`, but only for the 15 parties whose old table row said
  `CountyLineAllowed: True`. Arizona, BC, Virginia, the Salmon Run and New
  York have no such flag, so their rovers export as plain `KG1S/MON` calls;
  and the import reads `APP_TR4W_ROVERCALL` for every contest. A rover is not
  a county line, the flag was only a stand-in for "is a state QSO party", and
  M10 S7 (which moved the county-line IMPORT to the class) left this export
  rule on the old row. Should every state party split a rover call on export
  (a change to those five parties' ADIF), and may the class state it as its
  own property so the row can be deleted at S8?
  *Recommended: yes, every state party, as a class property.*
  **M10 S8 (2026-10-14) did the second half without changing behaviour:** the
  row is deleted and the class states it -- `SplitsRoverCallOnExport` on
  the state-party base, True for exactly those fifteen. What is left is the
  first half: should Arizona, BC, Virginia, the Salmon Run and New York
  split too (one override each, and a change to their ADIF)?
  **Answer:** (NY4I, 2026-10-14) *"yes QSO parties allow it but in any
  contest NY4I/7 or VP9/NY4I is a valid call."* Read as one rule, which also
  answers Q94: **a slash suffix is a county rover only in a state QSO
  party**, and there it is both stripped live and split on export -- so
  Arizona, BC, Virginia, the Salmon Run and New York split too, and CA, CO,
  MN, OH and PA strip live too. **Everywhere else the slash call is the
  call**: ALRS, ARRL 160, ARRL DX (CW and SSB), LABRE, PACC and TOEC stop
  stripping it. County Hunter keeps its strip (my call, not NY4I's: its
  exchange IS a county and its mobiles run county lines) -- flag it if that
  is wrong.

- **Q91** `tr4w/src/trdos/logddx.pas` (TR's DX simulator, "DDX") is compiled
  by nothing, and was not compiled in D7 either: every `uses LOGDDX` is
  commented out in both trees (`MainUnit`, `LogCfg`, `logsubs2`), and it
  uses a `Country9` unit that exists in neither. Its 26+ references to
  the `Active*` globals therefore go stale as M10 S9 deletes them, with no
  compiler to notice. Delete it (git history keeps it, and design §2's
  `SampleExchange` row is the end-state plan for a simulator), or keep it
  as reference? I tried to delete it and the session's safety check
  refused an irreversible delete without you, so it is untouched; the
  remaining S9 stages leave it alone.
  **Same question for `tr4w/src/trdos/logmenu.pas`** (found at S9d): every
  `uses LOGMENU` is commented out (`MainUnit`, `LogCfg`, `logedit`,
  `logsubs1`, `logsubs2`) and `tr4w.lpr` does not list it, yet it holds a
  second textual caller of `FoundContest` -- which made the country-mode
  ordering check (F5) look riskier than it is.
  *Recommended: delete both.*
  **Answer:** (NY4I, 2026-10-14) *"delete both."*

- **Q92 -- THE DESIGN QUESTION.** Keep `ExchangeType` as a vocabulary of
  exchange SHAPES that a class selects? The design says the kind enums
  "die with the engine" and that a helper is "never selected ... by an
  enum". Measured: 162 of `ExchangeType`'s 168 `case` arms are four
  contest-blind machines keyed on the shape -- the parser (56 arms), the
  field list (43), ADIF (32) and Cabrillo (31). Deleting the enum means
  every one of 186 classes overrides all four and keeps them agreeing, or
  a per-shape object, which is a strategy and is forbidden. It is not
  stored and does not cross the network, so the whole price is code. The
  other five kinds (initial exchange, domestic/DX/prefix/zone
  multipliers) ARE rules and M11 deletes them either way.
  *Recommended: keep it, documented as shapes -- like CountryModeType
  and ZoneModeType, it describes data, not a rule.*
  **Answer (NY4I, 2026-10-14): OPTION 2 -- the CLASS chooses, explicitly.** Not
  the recommendation above. The four shape `case`s become plain named
  helper functions (e.g. `ADIFRstAndState(rst, state)`), and each class's
  `FormatADIF*` / `FormatCabrillo*` / parse / field-list override CALLS the
  helper it wants -- once on a family base where a family shares one.
  The enum stops selecting anything, which is what design §1.3 already
  says ("a helper is never selected ... by an enum"). Shared formats stay
  in one place, so there are no copies. Asked by NY4I while reading
  `uADIFExchange.pas:357`: "Shouldn't the ADIF process call the contest
  class and ask it to build the exchange for ADIF and Cabrillo?"

- **Q93** (MOOT under Q92's option 2 -- every shape becomes a helper a class calls, so a single-contest shape is simply a helper with one caller; nothing extra moves.) Originally: if Q92 is yes: should the 20 shapes that exactly one contest uses
  still move into their contest (about 80 arms, one contest per commit)?
  It buys a smaller vocabulary, not ownership.
  *Recommended: no, unless you want the vocabulary small.*
  **Answer:** MOOT -- Q92 option 2 (a helper each class calls) leaves nothing
  for this question to decide.

- **Q94** (with Q90) "Is a slash suffix a county?" is answered two ways
  that disagree: by exchange shape on the live path (25 contests) and by
  the class on export (15). Split on export but not stripped live: CA,
  CO, MN, OH, PA. Stripped live but not split on export: ALRS, ARRL 160,
  ARRL DX x2, AZ, BC, County Hunter, IN7QPNE, LABRE, NEQP, NY, PACC,
  Salmon Run, 7QP, TOEC. Which contests really have /county rovers? M11
  will transcribe today's two sets exactly until you say.
  **Answer:** answered by NY4I's Q90 ruling (2026-10-14): a slash suffix is a
  county rover only in a state QSO party. **IMPLEMENTED `bb07fd06`.**

- **Q96** CQ WW CW starts the exchange field with a Custom initial exchange,
  CQ WW SSB with the zone -- one family, two answers. Intended?
  *Recommended: both Zone, unless the CW Custom was deliberate.*
  **Answer:** (NY4I, 2026-10-14) *"Yes both should fill zone if that option
  is set for initial exchange."* CQ WW CW becomes `ZoneInitialExchange`, as
  SSB and RTTY already are. Note for the record: the CW `Custom` came from D7
  (`VC.pas` row 4.105.17), and with the default empty CUSTOM INITIAL EXCHANGE
  STRING it filled nothing. No setting gates the zone fill itself -- the
  per-contest INITIAL EXCHANGE command retired at M10 S2 -- so "that option"
  is the contest's own initial-exchange kind; REVERSE INITIAL EX still
  prefers the callsigns list where it is set.

- **Q50 is now an M11 blocker.** The Russian DX / RU3AX "initial exchange
  from a call" has not run since M10 S2 -- the only arms that reach it are
  used by no contest -- while LOGEDIT's fallback is the live rule, and a
  unit test pins the dead one. M11's S1 (dead members) and S8 (initial
  exchange) wait on Q50.
  **Unblocked 2026-10-15:** Q50 is answered (next entry).

- **Q50** "A Russian call's oblast" is written three ways that disagree: the
  initial exchange from a call (Russian DX, RU3AX -- CTY.DAT country starting
  `UA`, standard call format), LOGEDIT's initial-exchange fallback (Russian DX,
  RDA, RU3AX -- `RussianID` of the country, so any `R...` entity too, raw
  call), and the need-multiplier hint (Russian DX, RF Championships --
  `RussianID` of the CALL). M8 moved the hint as it was and left the fallback
  in LOGEDIT (it is an exchange rule, not a multiplier one). Make it one rule
  each contest calls? *Recommended: yes* -- `RussianID` of the country is the
  likely intent; only `R...` entities outside `UA` (e.g. Franz Josef Land)
  move, and only in what is pre-filled or hinted.
  **Answer:** (NY4I, 2026-10-15) *"go with recommendation."* One rule:
  `RussianID` of the CTY.DAT **country**, then `GetRussiaOblastID` of the call,
  as a named helper each contest calls (Russian DX, RU3AX, RDA for the initial
  exchange; Russian DX, both RF Championships and RDA for the hint). D7 had the
  same three disagreeing sites: ZONECONT's `UA` test never ran (both contests'
  rows said `NoInitialExchange`), LOGEDIT's country-based fallback was the live
  rule, and the hint tested the raw CALL, so Russian `UB`..`UI` calls got no
  hint. D7's Russian DX scoring also tests the country.

---

## Not questions, but waiting on you

- **Translations -- the `.lfm` half only, and it needs the Lazarus IDE.** All 56
  of `uAppStrings`' strings are in every catalogue now (2026-10-18: the 36 that
  were missing went in as fuzzy, untranslated entries, from
  `C:\Lazarus\tools\updatepofiles.exe` on the build's `uAppStrings.rsj` into a
  scratch `.pot`, then `po_merge`; recipe in `docs/I18N_TOOLS.md`). What is left
  is the form captions: `tr4w/languages/tr4w_laz.pot` was last changed
  2026-10-16 (34c75865), and its `.lfm` entries come from `.lrj` files that only
  the IDE writes (Project Options -> i18n -> "Resave forms with enabled i18n",
  then Clean up and Build). **Never point `updatepofiles` at `tr4w_laz.pot`** --
  it deletes every entry not in its inputs. Measured against the tracked `.pot`
  as it stands (dry run): 6 entries missing from each catalogue, and 253 from
  Polish (226 of them `usettingscaptions`).
- **Bench checks** (`docs/BENCH_QUEUE.md`): Idaho in-state and out-of-state
  multipliers; live Croatian and UK/EI logging by day and night; DXKeeper
  receiving `ARRL-FIELD-DAY`; typed-entry refusals; the score display with
  bonuses.
