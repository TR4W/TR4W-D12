# Adding a contest to the TR4W contest factory

**Part A** is the procedure: follow it top to bottom and you have a contest.
**Part B** is the reference and the reasons, linked from the step that needs
them. You should not need Part B to finish Part A.

Worked examples, both in the tree and both registered by id:

| kind | class | its test |
|---|---|---|
| a single-state US QSO party | `tr4w/src/contestFactory/uContestGeorgiaQP.pas` | `tr4w/test/unit/uTestContestGeorgiaQP.pas` |
| any other contest | `tr4w/src/contestFactory/uContestURCDXRTTY.pas` | `tr4w/test/unit/uTestContestURCDXRTTY.pas` |

**Copy Georgia's CLASS, but not Georgia's TEST.** Georgia's test predates two
halves A5 asks for -- the shipped county file as the host-area table, and an
IN-STATE entrant through the real engine. The newer state parties, each a
by-id contest added from this guide, have both; copy the test of the one whose
exchange is closest to yours:

| party | commit | what it shows first |
|---|---|---|
| North Dakota | `5857a251` | a DX entrant sends its own country prefix; DXCC for points only |
| Oklahoma | `4f7e9892` | the same sent rule, lifted into the party base; a DX multiplier for in-state entrants only |
| New Mexico | `f2454a67` | a Cabrillo QTH column of "county, state/province or DX" while DX sends its entity; a bonus station for one year only |
| Ontario | `926617b3` | a Canadian host (no ADIF `CNTY`, its own New Contest prompt); a bonus keyed on the worked call |
| Quebec | `e751a346` | every QTH from the `.dom`, with ONE `Dx` entry as the DX multiplier; rules in two languages |

The new Alabama, New Jersey and West Virginia tests share `uTestQSOPartyEngine` for isolated
real-engine sessions and exact county-file comparison with sponsor data.
Use that fixture for a new party rather than copying the session save/restore
and QSO-entry routines. See `docs/QSO_PARTY_ADDITIONS.md` for its ownership and
the exchange-dependent string-key timing found while adding Alabama (#114).
When a party awards its host state in addition to a received county
(#317: Alabama, West Virginia, Kentucky, Iowa, South Carolina, Vermont -- the full list
is `uTestAdditionalDomesticMultiplier`'s `PartyCase`), override
`TContestBase.AdditionalDomesticMultiplierKey` with one line,
`Result := InStateCountyEarnsHostState(aQso, aKey);` (the party base's
helper), and give the in-state `.dom` a host line with a display name and
NO alias (`Ky = ^Kentucky`) so the key is on the list but can never be
received instead of a county. The engine marks it on the domestic sheet in
the domestic scope (`LOGDUPE.AdditionalDomesticMultiplierCredited`, from
`AddQSOToSheets`); nothing is stored. Never use the prefix sheet for it.
A party whose host state is excluded (Arkansas, New Jersey) does nothing.
The second key need not be the host state: the Pennsylvania QSO Party gives an
in-state county QSO its ARRL SECTION (EPA or WPA) from a county-to-section
table in the class (`PennsylvaniaSectionOfCounty`, generated from
`tr4w/tools/trmaster/arrl-sections-counties.json`). It does NOT call
`InStateCountyEarnsHostState`, whose "every key longer than two letters is a
county" rule is false for a file that also holds sections.

The design behind all of this is `docs/CONTEST_OWNERSHIP_DESIGN.md`: **a
contest class owns its rules outright**, through virtuals on `TContestBase`.
There are no shared strategy objects and no per-rule registries.

---

# Part A -- Adding a contest

**Before you start, three facts that are not negotiable:**

- **A new contest registers by its string id.** The `ContestType` enum is
  frozen (`Lint-FrozenContestNumbers`), so a new contest has **no `VC.pas`
  entry**. ([B5](#b5-ids-handles-and-names))
- **A new contest is its class plus its SQLite log. There is no `.cfg`.** A
  `.cfg` is only ever read, as an import of an old or external contest.
- **The sponsor's current rules are the source.** Where they are silent or
  contradict themselves, ask NY4I; record every decision you made in the
  class's header comment (Georgia's header lists each rule and where it
  landed).

## A1. Where the files go

| what | path | notes |
|---|---|---|
| the class | `tr4w/src/contestFactory/uContest<Name>.pas` | a QSO party is `uContest<State>QP`. One contest, one unit, one registration |
| its tests | `tr4w/test/unit/uTestContest<Name>.pas` | [A5](#a5-the-contests-tests) |
| its multiplier lists, if any | `tr4w/target/dom/<base>.dom` (and, for a state party, `<base>_cty.dom`) | lower-case names; format below. Shipped by the installer's wildcard -- no `full.nsi` edit |
| the sponsor's rules | `docs/ContestRules/<Contest>/` -- a QSO party under `docs/ContestRules/QSOParties/<State>/` | one folder per contest, **committed with the contest** -- shape below. A test may read it (Georgia's county table test does) |
| its frozen matrix record | `tr4w/test/contest-matrix/frozen/<ID>.matrix` | written by the freeze script in [A6](#a6-prove-it), never by hand. Blanks in the id become `_` |
| a generator, if a `.dom` is generated | `tools/<name>/` | only if the list will need regenerating (URC: `tools/urc/make_urc_dom.py`). Otherwise let a test check the `.dom` against the rules file, as Georgia does |

**Only the `.dom` files go under `tr4w/target/`.** The class, its tests and
everything else go where the table says. `tr4w/target/` is the program's run
folder, and git ignores almost all of it (`.gitignore`: `tr4w/target/*`, with
`dom/` and a few data files let back in): a unit saved there is never compiled and never committed,
and nothing reports it. NY4I's first new contest was saved there by mistake
(2026-10-26, the North Dakota QSO Party).

Then the edits to shared files listed in [A4](#a4-every-place-outside-the-class-that-names-the-contest).

### The rules folder

For a PDF, use the configured local `pdftomarkdown` MCP tool
`convert_to_markdown` and retain the Markdown beside the original PDF.
On NY4I's machine this is the checkout at `C:\projects\pdftomarkdown`;
the CLI fallback is `bun <checkout>/bin/cli.js <input.pdf> -o <output.md>`.
Use that explicit local path, not an unqualified `npx pdftomarkdown` which
can resolve a different npm product. This converter needs no API key and
processes local PDFs on box. Check the full page range and independently
verify any county/table extraction before building DOM data from it.

One folder per contest. It holds:

- **the sponsor's own document** -- the PDF, or whatever the sponsor
  publishes -- whenever it can be saved (`Oklahoma/okqp2026rules.pdf`,
  `Ontario/2026OQPRules.pdf`). Separate sponsor documents the class relies on
  go beside it (`Ontario/OQPMultList.pdf`, the multiplier list);
- **a text transcription**, `<Cabrillo name>-Rules.txt`, whose header gives
  the source URL, the fetch date, the Cabrillo name, the ADIF id and the
  WA7BNM number (with its `contestdetails.php?ref=` link), then the rules
  text. Where the sponsor gives a revision or "last modified" date, say so;
  where it states no Cabrillo `CONTEST:` value, say whose name you used.
  `Oklahoma/OK-QSO-PARTY-Rules.txt` is the model. This is the file a test and
  a reviewer read; a PDF alone (North Dakota's folder) cannot be grepped or
  diffed;
- **both languages where the sponsor publishes two**, each transcribed
  (`Quebec/QC-QSO-PARTY-Rules-EN.txt` and `-FR.txt`). If the two disagree
  and neither says which governs, that is a sponsor question (A4).

A table the class or its `.dom` is built from (counties, multipliers) may be
its own transcription beside the rules (`OK-QSO-PARTY-Counties.txt`).

### Contest names when the sponsor is silent

NY4I's naming strategy (2026-11-13, #131): consult the installed DXLog
definitions in `C:\Program Files (x86)\DXLog.net\Contest\`. Search their
`CONTESTNAME` fields with `rg -i` to identify the event, then use the file's
`CABRILLO_CONTEST_NAME` as the default Cabrillo name. Do not infer it from
the filename or ask merely because another calendar prefers an alias.
For example, `WVQP.txt` identifies West Virginia and explicitly states
`CABRILLO_CONTEST_NAME=WV-QSO-PARTY`.

Reuse `DXLogFile` in `tools/dom-crosscheck/crosscheck_dom_dxlog.py` to read
definitions; it already exposes `contestname` and `cabrillo`. Consult
`docs/DXLOG_CONTEST_FIELD_DEFINITIONS_REFERENCE.md` for field meanings.
The file also helps cross-check ADIF export fields, but `ADIF_KEYS` describes
exported tags, not the ADIF contest identifier. Verify the ADIF identifier
against the ADIF enumeration separately; a Cabrillo name does not imply it.
Retain the chosen names and their sources in the rules transcription.

### The `.dom` format

A `.dom` file maps what the operator TYPES to the MULTIPLIER it counts as.
The reader is `LOGDOM.EnumDOMFILE`:

```
Any line with no equals sign is ignored -- this is the only "comment" there is
INCLUDE FILE S50.DOM
CLB = CLB,^Colombia
APPL > Ga = APPL,^Appling
```

- **`KEY = alias,alias,^Name`** -- the multiplier is `KEY`; each alias is
  something the operator may type; `^Name` is the display name, not an alias.
- **`KEY > Mult = alias,^Name`** -- for an in-state entrant the multiplier is
  `Mult` (Georgia's 159 counties all count as `Ga`). For an out-of-state
  entrant `FCONTEST` sets `MultipliersIsCounties` and each `KEY` is its own
  multiplier.
- **Any line holding `=` is an entry, comments included.** There is no comment
  syntax, so a header line with an `=` in it becomes a bogus multiplier.
  Georgia's test pins "no `=` outside an entry" for `georgia.dom`.
- Aliases are matched exactly after upper-casing, are kept to ten characters,
  and **the first one added wins**. Order the file accordingly (Georgia's
  header explains why its county file is included first).
- **`INCLUDE FILE <name>`** reads another file from `target/dom`. Shared lists
  already exist -- `S50.DOM`, `DC.DOM`, `P13.DOM`, ... (`ls tr4w/target/dom`).
  Spell it exactly so, upper case: `INCLUDE S50.DOM` is NOT followed (the
  loader warns, `Lint-DomCoverage` fails it -- nc.dom lost every US state
  that way until #88 round 3). **Never edit a shared list for one contest**:
  if the sponsor leaves the host state out of an in-state entrant's states,
  list the 49 in the party's own file (missouri.dom, nc.dom) or refuse it in
  the class's `CountsAsMultiplier` with `DomesticMultiplierIsHostState`.
- **A rule that folds one QTH into another is an entry of your own, placed
  BEFORE the shared list** (the first alias added wins). "DC counts as
  Maryland" is `Dc > Md = DC` above `INCLUDE FILE S50.DOM`, with `DC.DOM` NOT
  included (`missouri.dom`, `oklahoma.dom`, `newmexico.dom`). Georgia
  includes `DC.DOM` because its sponsor counts DC on its own -- read your
  rules, not Georgia's file.
- **The shared lists carry aliases that collide.** `P13.DOM` includes
  `P12.DOM` and adds `LA` for Newfoundland and Labrador; `P12.DOM` gives
  Quebec `QUE`, `QU`, `PQ` and `VE2`, Manitoba `MAN`, Ontario `ONT`, and every
  province its call area (`VE1`..`VE9`, `VY0`..`VY2`). Before you include one,
  check each alias against your own codes and the other lists you include:
  - order decides a clash: North Dakota includes `S50.DOM` before `P13.DOM`
    so `LA` stays Louisiana; Ontario's file comes first so `MAN` is
    Manitoulin District, not Manitoba;
  - where order cannot fix it, do not include the list -- write the entries
    you need in your own file (Quebec: `QUE` is its Capitale-Nationale
    region, so `quebec.dom` writes the other provinces itself);
  - **a call-area alias in the session's table breaks the rover strip.** A
    `/suffix` the session's domestic table knows is taken as a rover's
    county and stripped from the call before the country lookup
    (`MainUnit.LocateCallStrippingRoverCounty`), so with `VE2` in the table
    `W2ABC/VE2` -- an American operating in Quebec -- loses its `/VE2`. This
    is why `quebec.dom` includes neither P12 nor P13.

**A state party ships two files, and their names are tied:**

| file | holds | loaded by |
|---|---|---|
| `<base>_cty.dom` | the counties -- `ABBR > St = ABBR,^Name` where the sponsor folds the counties into the state for an in-state entrant (Georgia), `ABBR = ABBR,^Name` where each county stands alone (`oklahoma_cty.dom`, `newmexico_cty.dom`) -- and **no `INCLUDE` line**: an out-of-state entrant's table must hold only counties, because the host-area rule reads it | an out-of-state entrant |
| `<base>.dom` | `INCLUDE FILE <base>_cty.dom`, then the states, DC and provinces the rules count (Georgia: `S50.DOM`, `DC.DOM`, `P13.DOM`) | an in-state entrant |

The county file's name **must** be the in-state name plus `_cty`
(`uTestContestFactory.Test_EveryQSOPartyNamesBothDomesticFiles`). Whether a
county maps to the state (`> Ga`) or stands alone is the sponsor's rule:
Nebraska's `nebraska_cty.dom` maps none, so an in-state Nebraska entrant
counts each county.

"No `INCLUDE`" means no line whose first word is `INCLUDE` -- that is all the
loader reads (`LogDom.DomLineIsAnUnfollowedInclude`). A header SENTENCE that
mentions the word ("No INCLUDE here: ...", as `oklahoma_cty.dom` says) is
harmless, because a line with no `=` is skipped. Pin it that way:
`Pos('INCLUDE', UpperCase(TrimLeft(line))) <> 1`, as Oklahoma's and later
parties' tests do -- North Dakota's looks for the word anywhere on the line,
which fails on such a header. `uTestContestParse.Test_EveryPartyCountyFileHoldsOnlyCounties`
walks the contest registry, so it checks your county file too -- but only for
`INCLUDE` lines, so your own test is still what checks the counties themselves.
(A real `INCLUDE FILE` line in a county file currently HANGS the unit suite
rather than failing it: issue #138.)

## A2. Choose the base class

| the contest is | inherit | copy |
|---|---|---|
| a single-state US QSO party: one host state, county multipliers, an out-of-state entrant works only the host state | `TContestStateQSOPartyBase` | `uContestGeorgiaQP` |
| anything else | `TContestBase` | `uContestURCDXRTTY` |
| another running of a family that already exists | that family's base: `TContestARRLDXBase`, `TContestARRLSSBase`, `TContestCQWWBase`, `TContestCQWPXBase`, `TContestNRAUBalticBase`, `TContestBARTGSprintBase`, `TContestRSGBRoLoBase` | the sibling leaf |

Georgia's DX entrant sends the letters `DX`. If your sponsor has a DX
entrant send its own country prefix instead, or writes a different Cabrillo
QTH column for DX, the template is still Georgia: change the five exchange
statements to the row of [A3's exchange table](#which-exchange-helpers-go-together)
that matches your rules, and read the party named there for how.

**Copy the template, not the party that looks closest.** Every party class
carries its own sponsor's rules, AND whatever it inherited from the class it
was copied from -- Nebraska was copied from Delaware and keeps Delaware's
power multiplier, plus its own rare-grid bonus and DX multiplier. A new party
started from Nebraska therefore arrives with three rules its sponsor never
wrote, and each one compiles and scores without complaint (the North Dakota
QSO Party, 2026-10-26: its rules say "no power limitations" and "DXCC
countries for points only - no multipliers"). The templates above state the
fewest rules. Whatever you copy, read every override and delete each one your
own sponsor's rules do not state; then rewrite the header comment from your
rules, because a copied header describes the other contest and the next
reader will believe it.

**These are the only bases.** `Test_EveryClassSitsOnTheBaseOrAFamily` holds the
list closed: a new base fails it until it is added there, on evidence that its
members are one contest under one rule ([B1](#b1-design-rules)). Multi-state
parties (7QP, New England, IN7QPNE), NAQP and Locust are NOT on the party
base. A contest that merely resembles another starts as a **copy** it owns.

## A3. What the class overrides

Declare getters and `CalculateQSOPoints` in a **`protected`** section; the
public seams in `public`. Copy the declaration layout of your template.

### Required -- every contest

| override | how | what holds you to it |
|---|---|---|
| `initialization RegisterContestById('<ID>', TContest<Name>);` | the id is STORED DATA from that moment and is never given to another contest ([B5](#b5-ids-handles-and-names)) | `RegisterContestById` raises on a refused id (`uContestRegistry.ContestIdRefusal`) |
| `GetDisplayName`, `GetCabrilloName`, `GetADIFContestId` | literals, in the leaf class. The display name is the human name and must be unique; the Cabrillo name must be unique unless the sponsor says two events share it | `uTestContestDisplay.Test_EveryClassStatesItsIdentity`; `uTestContestUI` (no shared display name); `uTestContestIdentityPin.Test_WA7BNMCabrilloRenamesMoveOnlyTheCabrilloName` (no shared Cabrillo name); `uTestContestFactory.Test_EveryContestResolvesItsOwnADIFId` |
| `GetFriendlyName`, `GetWA7BNMId`, `GetQRZRUId`, `GetSubmissionEmail`, `GetDomesticFileName` | literals; `0` and `''` are statements too | none -- the base answers neutral (`0`, `''`), so an omission is silent. State every one |
| `GetExchangeKind`, `GetInitialExchangeKind` | the `ExchangeType` / `InitialExchangeType` member (table below) | none; the initial exchange and the matrix's `active.exchange` read them. The operator's `INITIAL EXCHANGE SOURCE` (issue 391) can override the initial exchange kind for one contest; the class states its default and never reads the setting |
| `GetReceivedExchangeFields` | call the `uExchangeFields` helper for what the exchange carries. **This is also your ADIF export's received tags** | `uTestContestStatesItsRules` |
| `ParseReceivedExchangeFormat` | `Result := aParsers.Parse<Format>(aText, aExch);` | `uTestContestStatesItsRules` -- the base parses nothing |
| `DescribeWorkedStation` (optional) | what the received contact tells about the other station BEYOND the words sent, where it is certain: `aContact.State(...)` from the parks in POTA. Name facts only; the shared code fills blanks on logging and import, and follows a changed exchange in Edit QSO. Leave it out when the exchange tells nothing more | the contest's own test, as `uTestContestPOTA.Test_TheParksSettleTheState` |
| `DescribeSentExchange` | what WE send, part by part, in the sponsor's order: `aSent.RST; aSent.State;`. The log, the messages, the UDP broadcast, HamScore, the main window and the ADIF `STX_STRING` read it. Where the exchange depends on the entrant, test the kind of entrant the rules name, never whether MY STATE is filled | `uTestSentExchangeDisplay`: `Test_EveryContestStatesWhatItSends`, and `Test_TheFilesHoldTheStatedExchange`, which holds the Cabrillo sent column to the same values |
| `GetCabrilloSentExchange`, `GetCabrilloReceivedExchange` | call `uCabrilloExchange` helpers | `uTestContestStatesItsRules` -- the base writes `ERROR EXCHANGE NOT HANDLED` |
| `EDIFileName`, `EDIHeader`, `EDIQSORecord`, `EDIListsInvalidContacts` (optional) | only where the sponsor publishes its own EDI (REG1TEST) format; the base writes the plain file. Worked example: `uContestUKSMGSummerEs` | the contest's own test, as `uTestContestUKSMGSummerEs.Test_TheEDIFile` |
| `GetFlags` | e.g. `[cfQSOByBand, cfQSOByMode, cfMultByMode, cfVHFBandsEnabled]`; `[]` if none applies. `cfVHFBandsEnabled` if 6 m or up is credited | `uTestContestStatesItsRules` |
| `CalculateQSOPoints` (protected) | the sponsor's points per QSO | `uTestContestStatesItsRules` -- the base scores 0 |
| `UsesBand` | `Result := aBand in [...]`, the rules' band list | **policy (NY4I), not yet gated**: the base still credits every band (Q98). Never omit it |
| `GetSchedule` | the schedule string, on the LEAF class ([below](#state-when-it-runs----getschedule)); `'unscheduled'` for a log with no calendar | `uTestContestSchedule.Test_EveryContestStatesItsSchedule` -- the base answers `''` (not yet stated) |
| `LogColumns` (public) | `Result := LOG_COLUMNS_ALWAYS_SHOWN + [...];` -- every log grid column the contest shows, at the entrant's station ([below](#state-your-log-columns-and-your-category-mode----logcolumns-and-defaultcategorymode)) | `uTestLogColumnsStated` -- the base RAISES `EContestNotStated`; the walk names every contest that states none, and `fixtures/log-columns-stated.txt` pins every set |
| `ContestSpecificValues` (public) | `Result := [];` or the Edit QSO Contest Specific boxes the contest's parser fills (`csvMemberNumber`, `csvClubMember`, `csvITURegion`) ([below](#state-your-edit-qso-contest-specific-boxes----contestspecificvalues)) | `uTestContestSpecificStated` -- the base RAISES `EContestNotStated`; `fixtures/contest-specific-stated.txt` pins every contest |
| `DefaultCategoryMode` (public) | the New Contest dialog's CATEGORY-MODE hint: `cmCW`, `cmSSB`, `cmFM`, `cmRTTY`, `cmDIGITAL` for a one-mode contest; `cmUNSET` (blank) or `cmMIXED` for several modes -- both deliberate statements | `uTestLogColumnsStated` (the base RAISES; the fixture's `MODE` lines pin it); `uTestDefaultCategoryMode` (a stated single mode is one `UsesMode` credits) |
| `HasDXMultiplier`, `HasZoneMultiplier`, `HasPrefixMultiplier` | `False` unless the contest has one; if True, also the key/count virtuals ([B2](#b2-the-base-class-reference)). **A DX multiplier only some entrants have** (a party's in-state entrants): one private predicate (`CountsDXMultiplier`, reading `Station.InHostState`) answers `HasDXMultiplier`, `DXMultiplierKey` AND `CountryMode`, so they cannot disagree -- `uContestNebraskaQP`, `uContestOklahomaQP`. State `CountryMode` too: the base answers the CQ list, and a sponsor's "DXCC countries" is the ARRL list | the multiplier pin tests' registry walks |
| `ExchangeCarriesDomesticQTH` / `ExchangeCarriesZone` / `ExchangeCarriesGridSquare` | `True` for what the exchange carries | none; omitted, the readiness check does not ask for MY STATE / MY ZONE / MY GRID |
| `UsesDomesticFile` | `True` if the received QTH is looked up in your `.dom` (a state party inherits it) | `uTestDomesticMultiplier` (a domestic multiplier exactly where a QTH is read) |

### Required -- a state QSO party, in addition

| override | how | what holds you to it |
|---|---|---|
| `GetHostState` | the two-letter state -- or, for a host area of SEVERAL states or provinces, all of them blank-separated (`'AB SK MB'`; see "A multi-province host" below) | abstract on the party base: a party that omits it raises `EAbstractError` when asked; `uTestContestFactory.Test_EveryStatePartyNamesItsState` holds every code to a two-letter ADIF subdivision and several codes to its closed `MULTI_PROVINCE_PARTIES` list |
| `GetInStateDomesticFileName` | **exactly** `begin Result := '<base>'; end;` -- one literal | `Lint-DomCoverage` reads this literal and fails if it cannot, or if `<base>.dom` or `<base>_cty.dom` is not in `target/dom` |
| `GetDomesticFileName` | `'<base>_cty'` | `Test_EveryQSOPartyNamesBothDomesticFiles` |
| `GetCountyLineCountiesMax` | the rules' maximum (Georgia: 2); `0` forbids county lines | none; the base allows any number |

**Inherited from `TContestStateQSOPartyBase` -- do not restate:**
`GetIsUSQSOParty`, `GetQSOPartyArea`, `UsesDomesticFile`, the rover rules
(`StripsRoverCountyFromCall`, `SplitsRoverCallOnExport`,
`DupeKeyIncludesReceivedQTH` -- a rover in a new county is a new QSO), ADIF
`STATE`/`CNTY` (`ADIFCountyState`, `ADIFWorkedStationState`,
`WritesADIFCounty`), `ValidateQTHCount` (enforces your county-line maximum),
and the host-area rule (`ParseReceivedExchange` refuses, `CreditsWorkedStation`
scores 0 -- [B1](#b1-design-rules)). `uTestContestGeorgiaQP.Test_GeorgiaIdentity`
pins what it inherits so a base change is seen.

**Except where the sponsor's codes are not ADIF's, or the host is not a US
state:**

- **`ADIFCountyState` may be overridden when your keys are not ADIF codes**,
  calling `inherited` for everything else. Quebec counts NF and LB as two
  multipliers, but ADIF's code for Newfoundland and Labrador is NL, so
  `TContestQuebecQP.ADIFCountyState` answers `NL` for those two keys and asks
  `inherited` for the rest. Know one inherited defect before you pin your
  ADIF: the base takes a key as a host county only when it is not two
  letters AND the party's table resolved it -- the record's `DomesticQTH`,
  else the typed QTH when the station's `IsDomesticQTH` knows it (a rover
  QSO has no `DomesticQTH`). A DX station typed with a three-letter QTH
  (`KP4`, `UA9`) is no county, so it exports neither `STATE` nor `CNTY`
  (issue 134, fixed 2026-10-27); that needs the export to ask the object
  that holds the station (`uADIF.ContestForRecord`), which the party tests
  reach with `Station.IsDomesticQTH` set.
- **A Canadian host states `WritesADIFCounty` False** -- ADIF's `CNTY`
  enumeration defines nothing for Canada (British Columbia, Ontario,
  Quebec). The party base still writes `STATE`.
- **A multi-province host** (the Canadian Prairies, `uContestCanadianPrairiesQP`,
  issue 117, 2026-11-18; Atlantic Canada, `uContestAtlanticCanadaQP`,
  issue 116, the same day) is still a party
  on the base: its "host area" is the keys of its county file, as for any
  party. The class states:
  - `GetHostState` as every code, blank-separated (`'AB SK MB'`). That is
    also the New Contest box's `HostStates`, so an outside entrant typing
    one of them is refused with nothing more to state;
  - a county file whose every line names the county's OWN code with `>`
    (`AIR > Ab = AIR,^Airdrie-Cochrane`). In the area a county counts as
    that code; out of it each county is its own multiplier, as usual. The
    party base writes ADIF `STATE` from that `>` code
    (`ADIFCountyState` -> `CountyFileHostState`, read once through
    `uDomFileKeys.DomFileOnDiskKeyTargets`); a key the file does not hold
    gets no STATE;
  - `WritesADIFCounty` False (a Canadian host), its own `GetQSOPartyArea`
    (`'AB/SK/MB'`, the box's words), its own New Contest prompt, and its id
    added to `MULTI_PROVINCE_PARTIES` in `uTestContestFactory`.
  `uTestContestExport.Test_EveryPartyAndOnlyAPartyWritesAState` checks every
  county key of every party's county file is written with one of its host's
  codes. A unit test that exports through the identity sets
  `uAppPaths.ShippedDomDirOverride := ShippedDomDir` (restored in a
  `finally`): the test binary's working directory has no `dom` folder.
- **A US party whose multipliers are not ADIF counties maps them:
  `TContestBase.ADIFCountyName(aQso, aDomesticName)`** (#118, 2026-11-17).
  PostUnit's CNTY block writes `<state>,<ADIFCountyName>`; the base answers
  the `.dom` display name, which is the county for a party whose
  multipliers are counties, and `''` writes no CNTY. Hawaii's districts
  would otherwise write `HI,Hilo`, a value ADIF's enumeration does not hold
  (its Hawaii counties are Hawaii, Honolulu, Kalawao, Kauai, Maui), so
  `uContestHawaiiQP` maps each district to its county. Check your codes'
  names against ADIF's county list (the validator's `adiftags.py`).
- **A received grid in place of the QTH** (a sponsor that lets FT8 log one)
  is the class's: `uContestHawaiiQP` is the worked example -- a Digital QSO
  whose received QTH has grid shape takes the grid in its own
  `ParseReceivedExchange` before `inherited`, scores its points, earns no
  multiplier (`CountsAsMultiplier`), keeps the host-area rule
  (`CreditsWorkedStation`), takes WSJT-X's GRIDSQUARE in `ApplyADIFImport`,
  and writes the grid in its Cabrillo and SRX columns. WSJT-X's hand-off
  copies the received QTH into `DomesticQTH`, so test the QTH's shape, not
  "no DomesticQTH". The "[report] GRID" words are
  `uGridShape.TryParseReportAndGrid` (you pass what a grid is).
- **A grid that IS a multiplier, scored apart from the rest** is the South
  Dakota QSO Party's (`uContestSouthDakotaQP`, #129): the grid is the PREFIX
  (string-key) multiplier through `PrefixMultiplierKey` (True with `''` for a
  QSO with no grid, never False), and **the class sets `aExch.Prefix` itself
  in `ParseReceivedExchange`** -- the engine asks `PrefixMultiplierKey`
  (`LOGEDIT.SetDXQTHAndPrefix`) BEFORE the exchange is parsed, so a key read
  from the parsed exchange is not known there. A score with a second product
  (digital points x grids) reads `TScoreTotals.DigitalQSOPoints` in
  `CombineWithMultipliers`, and the contest joins
  `uTestDigitalQSOPoints.READS_DIGITAL_QSO_POINTS`.
- **Your base name may not be free.** `hawaii.dom` is the Hawaii-state line
  `s50.dom` includes, so the Hawaii party's files are `hawaiiqp.dom` and
  `hawaiiqp_cty.dom`. `ls tr4w/target/dom` before you name yours.
- **A host that is not a US state gives its own New Contest prompt.** The
  base's prompt for a party reads *"Enter your county if you are in ON
  state"*, and an entrant who answers `ON` instead of a county code is set up
  OUT of the host area, silently. Override `DescribeNewContestPrompts` with
  `aPrompts.AskFieldWithComment(<your string>, ncfMyState)` (Ontario,
  Quebec). The string is a new `resourcestring` in `tr4w/src/uAppStrings.pas`,
  named `S<Area><Thing>` (`SNewContestOntarioQPCountyOrLocation`) -- never a
  `TC_` constant. Its catalogue entry is harvested later, by
  `docs/I18N_TOOLS.md`'s "Only new RESOURCESTRINGS?" recipe; **never run
  `pas2po`** to pick it up (CLAUDE.md, "A converted window loses its
  translations"). Say in your hand-back that the harvest is not done.
- **A party's New Contest row offers "I am in <area>" and a county list
  unless the class says otherwise** (issue 217, 2026-11-05).
  `TContestBase.DescribeNewContestHostArea` answers for every US QSO party
  (`IsUSQSOParty`): the row its prompt asks for (`ncfMyState`), its
  `QSOPartyArea`, the area's states (`HostStates`, the base's `HostState`;
  the 7QP states its eight) and its county file (`DomesticFileName`).
  The dialog shows the box. Ticked, the row reads MY COUNTY and is a
  drop-down of that file's KEYS, the same keys set-up's in-state test reads
  (`FCONTEST.FoundMyStateInDomFile`). Unticked, it reads MY STATE and takes a
  US state, a Canadian province or `DX`, never one of the area's own states
  or county keys (`uNewContestHostArea`). The command
  queued is MY STATE either way, with the same text typing gave (the key
  upper-cased), so nothing downstream moves. A NEW single-state party
  inherits it, with nothing to state. **State False with the reason** when
  your outside rule is not "state, province or DX", or your contest has no
  inside. British Columbia (no DX in its prompt), Ontario and Quebec (a DX
  entrant leaves the row empty) and IN7QPNE (an in-area entrant is refused)
  do. `uTestNewContestHostArea` walks the registry: every contest that offers
  the box lists only keys set-up judges in state, on a row its own prompts
  ask for, and every US party that offers none is one of those four.

**A helper two parties share goes on the party base, PROTECTED, and only a
class that calls it uses it** -- not a virtual the base wires in, because
whether it applies is each sponsor's rule. Lift it when the SECOND party
needs it, repoint the first in the same commit, and pin it in
`uTestContestStateQSOPartyBase` (an unregistered probe class). Today's:

| helper on `TContestStateQSOPartyBase` | what it is | callers |
|---|---|---|
| `LocationOrOwnCountry(location, country)`, `SentLocation(aMy)` | a station that states a location sends it; one that states none (a DX entrant) sends its own country | North Dakota, Oklahoma, New Mexico, Ontario |
| `ReportNoTableForYear(logger, year, table, rule, source)` | the once-per-year Error a year-table rule writes for a year it has no table for | Idaho, Nebraska, New Mexico |

A helper that is not about parties goes in a leaf unit, where any contest
can call it. The DX multiplier key -- every CTY country but K, VE, KH6, KL --
and the ARRL list it is counted on are
`uDXMultiplierKey.DXCCKeyExceptUSACanadaHawaiiAlaska(counts, qso, key)` and
`DXCCCountryMode(counts)`; the class passes WHO counts. Seven parties
(Delaware, Florida, Nebraska, New Mexico, Oklahoma, Texas, Ontario) and the
7QP, New England and ARCI call them -- they sat on the party base until
issue #136 (2026-10-27) moved them to the leaf so the three on `TContestBase`
could stop carrying copies. Pinned in `uTestDXMultiplierKey`. Others: `uCabrilloFormat.FormatCabrilloModeDigitalAsRY` (every digital
submode RY, called from a class's own `CabrilloModeString` -- Delaware, New
Mexico), its RTTY-only sibling `uContestBase.CabrilloModeCreditedRTTYAsRY`
(RY for every QSO `uContestBase.DigitalSubmodeIsRTTY` credits, the base's
column otherwise -- the ARRL RTTY Roundup, BARTG RTTY/Sprint and URC DX RTTY,
whose sponsors say "RY"; pinned by `uTestContestDisplay`) and
`uCabrilloExchange.CabrilloReceivedRSTDomesticQTHOrDX` (below).

**A rule keyed on the worked CALL must strip a rover's county itself.** The
engine strips a `/county` suffix only to look the call up; the LOGGED call
keeps it (`W1AW/5/BER`). Ontario's club-station points strip a suffix the
session's table knows (`Station.IsDomesticQTH`), as the engine does
(`TContestOntarioQP.IsClubStationCall`). A declared bonus station
(`GetBonusStations`, `BonusStationWorked`) matches the logged call EXACTLY,
so a suffixed bonus call is not paid -- New Mexico's header records it, and
the base fix is open with the South Carolina party (#111).

**Mobile and rover entrants are not built.** The entrant's station category
does not reach scoring, so a rule that depends on the ENTRANT being mobile
(a re-work from a new county, a multiplier sheet per county activated, a
per-county bonus) cannot be stated; record it in your header as NOT BUILT
and link issue #133 (Ontario's and Quebec's headers do).

### State only if the contest differs from the base

| override | base answer | example |
|---|---|---|
| `CountsAsMultiplier(aQso, aKind)` | every QSO counts | URC (MMS is no multiplier) |
| `ParseReceivedExchange` (call `inherited`) | the plain parse in your format | URC (reads `MMS`), the ARRL VHF runnings (`RequireReceivedGrid`) |
| `CQExchangeDefault(aStation)` | `''` | Georgia (`' 5NN ' + MyState`, or `DX`); a zone is `SentZoneText(aStation)`, never `MyZoneText` -- the ITU zone in an ITU-zone contest (IARU, issue 225) |
| `DescribeSession(aStation, aSession)` | states nothing | URC (starts in Digital) |
| `WriteDefaultExchangeMessages(aMessages)` | writes none | URC |
| `DescribeNewContestPrompts(aPrompts)` | asks a US state party for county/state | URC (MY STATE is the territory code) |
| `CombineWithMultipliers`, `BonusPoints`, `GetBonusStations` | points x sum of multipliers, no bonus | `uContestWinterFieldDay`, `uContestMissouriQP` |
| `ApplyADIFImport`, `EmitADIFContestFields`, `EmitADIFExchangeFields` | the generic import / no extra tags | `uContestARRLFieldDay`, POTA |
| `GetRequiresCabrilloLocation`, `CabrilloQSOLineFormat`, `CabrilloModeString` | not required / the standard `QSO:` line / CW, PH, ... | Arktika Spring's line |
| `MarksDupes`, `GetIsActive`, `MinimumOffTimeMinutes` | True / True / 30 | `uContestInternetSprint`; `uContestSASprint`; `uContestCQWWBase` (60) |
| `RunsInMode(aMode)` | every mode -- an IDENTITY question for two contests sharing one ADIF id | the RSGB RoLo runnings |
| `CallHistoryFields` | none -- the contest reads no call history file | `TContestARRLSSBase` (`[chfExch1, chfSect, chfCK]`), below |
| `ExchangeMayBePrefilledFromOutside`, `ExchangeMayBePrefilledFromCountryFile`, `ExchangeMayBePrefilledFromThisLog` | True: the received exchange may be filled from lookups, from `CTY.DAT`, and from an earlier contact in this log | `TContestMakrothen` (all False: "Log what you copy"), `TContestVermontQP` (the first False: its rules forbid address lookups; `CTY.DAT` still gives a DX prefix); name yours in `uTestCallHistory` |
| `CallHistorySiteName` | `''` -- the site has no file; no download is offered | `TContestARRLSSBase` (its `CabrilloName`: `ARRL-SS-CW`, `ARRL-SS-SSB`), below |
| `CallHistoryFileName` | derived: `CallHistorySiteName + '.txt'`, else `''` -- not overridden | the SS leaves get `ARRL-SS-CW.txt` / `ARRL-SS-SSB.txt` from the site name, below |
| `CallHistoryLegacyFileName` | `''` | the SS leaves (`SSCW.txt`, `SSSSB.txt` -- N1MM's names, the fallback), below |
| `GetReceivedYearKind` | `rykNone` -- the exchange carries no year | the European HF Championship and KVP (`rykTwoDigitYear`), below |

#### A received year -- `GetReceivedYearKind` (issue 298, 2026-11-12)

A contest whose exchange carries the year the other operator was first
licensed, or how many years they have been licensed, STATES WHICH KIND -- never
guess it from the digits typed. Ten contests do (NY4I read DXLog.net's files),
in three kinds (`VC.TReceivedYearKind`):

| kind | range (`uContestBase.ReceivedYearRange`) | DXLog's evidence |
|---|---|---|
| `rykTwoDigitYear` | 00..99, typed in one or two digits | EUHFC, S5 KVP, ARRL Rookie Roundup, LU 40m |
| `rykFourDigitYear` | 1900 .. the QSO's own year, exactly four digits | SCC RTTY (1941-2030), IG-RY and RTTYops WW (1945-2040) |
| `rykYearsLicensed` | 0..99, one or two digits (a COUNT) | WIA Remembrance Day, HA YL-OM, RYBNICKIE |

Stating it is the whole job; the rest follows from the kind:
- your `ParseReceivedExchangeFormat` calls
  `aParsers.ParseRSTLicenceYear(aText, ReceivedYearKind, aExch)` -- the parser
  takes the kind's digits and range and stores through `StoreLicenceYear`;
- the base `ApplyADIFImport` reads the year out of `SRX_STRING` (one word after
  the RST), else out of a `CQZ`/`ITUZ` tag, for any stated kind -- call
  `inherited` if you override it;
- Edit QSO's zone box shows and saves the year (`ApplyEditedReceivedYear`),
  labelled with your `ZoneColumnHeading` and as many digits long as the kind
  has (`TfrmEditQSO.ShowZoneBoxFor`, issue 298 stage 3);
- the log migration treats your log's zone column as years
  (`uContestRegistry.ContestKeepsYearInZoneSlot`);
- **display and export read the field (stage 3)** -- with nothing stated by
  you: the log grid's cell and Edit QSO show `ReceivedYearTextOf` (`05`,
  `1985`); the column heading and the totals row say Year / Years (the base's
  `ZoneColumnHeading` and `TotalsDisplay` follow the kind -- do not override
  them); the ADIF `SRX_STRING` and the canonical received exchange (UDP,
  HamScore) are the RST and the year from the field
  (`RSTAndReceivedYearText`), so an Edit QSO change reaches the file; the UDP
  `<zone>` carries the year as a number (`TryReceivedZoneOrYear`);
- **your received Cabrillo column is the one thing you state**: call
  `CabrilloReceivedRSTYear(ReceivedYearKind, aMy, aQso, aCtx)` -- `'%-3s %-7s'`
  of the year text, byte for byte the old zone column for a two-digit year,
  four digits for a four-digit one. Never `CabrilloReceivedRSTZone`, which
  reads the zone slot. The SENT columns (`CabrilloSentRSTZone`,
  and `aSent.Year` for the rest) print the sent text in the zone slot, four digits
  included;
- **THE YEAR YOU SEND is the setting `MY LICENSE YEAR`** (`Settings.My.
  LicenseYear`, a station fact a contest may state, so one station can run two
  contests with two years; **never `MY ZONE`**, which is a CQ zone in every
  contest). The operator types a year (`1985`) or its last two digits (`85`),
  or -- for a count kind -- the count; **what you SEND follows your
  `ReceivedYearKind` and nothing else** (`uContestBase.SentLicenseYearText`:
  `85`, `1985`, or the years licensed) and arrives in the zone slot of the
  sent exchange through the one reader, `uContestFactory.SessionZoneTextSent`
  (the export and the default CW exchange) and `TContestBase.SentZoneText`
  (the station context) -- so you state nothing for it. Your New Contest
  prompt asks for it with `aPrompts.AskFieldWithCommentAndLabel(..,
  ncfMyLicenseYear, ..)` (the field, not `ncfMyZone`); Preferences has its own
  License year box and its own help. A log or `.cfg` from before the setting
  that stated the year as `MY ZONE` is moved to it when the contest is set up
  (`uContestFactory.AdoptLegacyLicenseYear`, called by `FoundContest`);
- what a QSO records as `my_cq_zone` is MY CALL's CTY zone, or a MY ZONE the
  operator stated -- the year is never in it
  (`uContestFactory.SessionMyCQZone`); `MyZoneIsAStationZone` is derived from
  the kind (False for a year contest) and only decides that a captured zone
  never replaces the year in an export.

The year lives in `ContestExchange.RcvdYear` / `RcvdYearKnown` (column
`rcvd_year`; NULL is no year, 0 is a year). Read it with `TryLicenceYearOf` /
`LicenceYearOf`, write it with `StoreLicenceYear` or `ClearLicenceYear` --
never the zone slot. Since stage 4 of #298 (2026-11-22) `StoreLicenceYear`
writes the field ONLY, and the multiplier sheet keys on it through
`uContestBase.ContestZoneMultiplierKey` (the year, when it is a cell of the
contest's `ZoneMultiplierCount`). The sheet is still mo's numbered zone table,
so **a four-digit contest still gets no multiplier** (no cell of a hundred holds
1985) and is not buildable yet without a year sheet of its own (display and
export are ready for it since stage 3; a years-licensed contest's heading would
read "Year" -- state your own `GetZoneColumnHeading` then). Today a year
contest must also answer
`GetMyZoneIsAStationZone` False (its MY ZONE is the SENT year);
`uTestLogReceivedYear.Test_ExactlyTheYearContestsStateAKind` walks the
registry and fails if the two disagree.

#### A call history file -- `CallHistoryFields` (2026-11-07)

A community "call history" file (N1MM's format, `src/uCallHistory.pas`) carries
what each station sent in past runnings. With **USE CALL HISTORY FILE** on and
**CALL HISTORY FILENAME** naming a file (a bare name is looked for in a
`CallHistoryFiles` folder -- the writable data directory's, then the one beside
the program; or a full path; blank is the class's `CallHistoryFileName`, the
running's default file, which the engine never spells. It is DERIVED from
`CallHistorySiteName` -- supercheckhistory.com's file stem, which for the SS
leaves is the Cabrillo contest name (`ARRL-SS-CW`, so `ARRL-SS-CW.txt`) -- and a
contest names a site stem only when it also states `CallHistoryFields`. A class
with a site stem gets the Help-menu item **Download call history for this
contest** (`uCallHistoryDownload`; manual only, a conditional GET, the file kept
on any failure). The download writes the writable `CallHistoryFiles` folder under
the default name. `CallHistoryLegacyFileName` (the SS leaves: N1MM's `SSCW.txt`,
`SSSSB.txt`, NY4I 2026-11-07) is read only when CALL HISTORY FILENAME is blank
and the default file is absent, so an operator's existing file keeps working.
Other contests' stems on the site (ARRL-10 is `ARRL-10M`, CW Ops is `CWOPS`,
QSO parties are `QSOP_<STATE>`, from N1MM's own library names) are NOT assumed:
a contest adds its stem when it has fields and the site's real list confirms it),
`LOGDUPE.LoadCallHistoryFile` reads it at contest
open -- after INITIAL.EX, before the log -- and stores, per row, the fields your
class names **in your order, joined by one blank** as that call's remembered
exchange. The file's `!!Order!!` line decides the columns (NY4I's `SSCW.txt` is
`Call,Sect,State,CK,Exch1`, supercheckhistory.com's `ARRL-SS-CW.txt` is
`Call,Exch1,CK,Sect,UserText`; Exch1 is the precedence in both). The text must be the shape your contest's prefill and
`DomesticMultiplierHint` already read for a QSO the log remembers
(`LOGDUPE.GetInitialExchangeStringFromContestExchange`): Sweepstakes states
`[chfExch1, chfSect, chfCK]` and gets `'U MDC 89'`, as its `RememberedExchange`
gives `'A WCF 92'` for a logged QSO (issue 518). A field the row lacks is left
out; a row with none of them is not stored; a CK that is not all digits is dropped
and a one-digit CK is written `08`. The base answers none, and a contest that
names none reads nothing whatever the setting says.

Precedence (NY4I, 2026-11-07): INITIAL.EX and the log beat the file (the
file never replaces an entry; a logged QSO replaces the file's). For the
spot hint and the "Mult needs for" strip (`LogEdit.SpotSectionHint`) the order
is **the log or INITIAL.EX, then a section typed in the spot comment, then the
call history file** -- the comment is typed now and the file may be stale. The
exchange-window prefill still offers the file's text; it never uses a spot.

When you add a contest that uses it, add it to
`uTestCallHistory.Test_EveryContestStatesItsCallHistoryFields`.

Everything else in [B2](#b2-the-base-class-reference). **Do not** repeat the
band rule or the host-area rule in `CalculateQSOPoints` or
`CountsAsMultiplier` -- `ScoreQSO` and `SetMultFlags` ask them first.

### State your bands AND your modes -- `UsesBand` and `UsesMode`

**Your modes no longer choose the New Contest dialog's CATEGORY-MODE** -- that
was a derivation from `UsesMode` until 2026-12-15, and it gave a one-mode
contest that states no modes the blank. Every contest now states
`DefaultCategoryMode` itself ([below](#state-your-log-columns-and-your-category-mode----logcolumns-and-defaultcategorymode)).

There is no inherited default (Q98 S1, 2026-10-22; NY4I: *"I would feel
better if contest classes just explicitly listed the bands they allow"*), and
`uTestContestStatesItsRules.Test_EveryContestStatesItsBandsAndModes` fails a
new contest that does not state both -- the two `..._NOT_YET_STATED` sets hold
only the contests that predate the rule. A QSO off your bands or modes is an
**automatic X-QSO** (NY4I: *"automatic X-QSO is OK"*): logged, 0 points, no
multiplier, no dupe, out of every total, `X-QSO:` in the Cabrillo and
`APP_TR4W_CLAIMEDQSO` 0 in the ADIF -- derived each time, never stored, so the
class says nothing else about it. **Do not** also give such a QSO 0 in
`CalculateQSOPoints` or refuse it in `CountsAsMultiplier`.

In `UsesMode`, `eNoMode` and `eData` mean "some submode of aMode": answer True
for them if you credit any submode. **State the digital submodes your sponsor
ALLOWS, not the ones it refuses** (NY4I, issue 122, 2026-11-19: *"the contest
class should indicate the allowed modes. Then if the modes is not valid for
that contest, it is an X-QSO"*): the Digital arm calls
`uContestBase.DigitalSubmodeAllowed(aExtMode, RTTY_SUBMODES + [...])`, which
also passes the "some submode" values (eNoMode and the generic data modes
eData, eData_R, eData_FM), so a submode added to `ExtendedModeType` later is
refused until a contest names it. Iowa is the worked example of a named
list. **An RTTY-only contest does NOT use it**: its Digital arm is
`uContestBase.DigitalSubmodeIsRTTY(aExtMode)` (NY4I, 2026-12-16: "RTTY will
NEVER be FM"; "eData is for items like FT8") -- eRTTY, eRTTY_R and eNoMode
(historically RTTY, NY4I 2026-12-16); never the generic data modes. **A QSO party whose rule is "any digital mode that can carry the
exchange" writes `EVERY_SUBMODE - FT_SUBMODES`** (NY4I, issues 88 and 122,
2026-11-19: *"Same as other QSO parties. This functionally means
specifically NOT FT8, FT4 or FT2"*) -- Louisiana and New York; Illinois,
Nebraska, Wisconsin and Missouri (which also takes out JT65, FST4 and FST4W)
say it the same way. Such a list credits a submode appended later. Both answers are identity facts -- never ask the station
(`Test_BandsAndModesAreAnIdentityFact`). A family base may state the bands its
whole family shares (CQ WW does); `TContestStateQSOPartyBase` never does.
`RunsInMode` is NOT this rule. Design doc 8.2v.

### State your log columns and your category mode -- `LogColumns` and `DefaultCategoryMode`

NY4I, 2026-12-15: *"there are no defaults in the log grid except callsign and
whatever the domestic multiplier is. That should be explicitly stated or we get
default cases"* -- and of CATEGORY-MODE: *"fix the cause ... if not a dedicated
mode, then blank is ok (or mixed)"*. **Neither has a base answer**: the base
raises `uContestNotStated.EContestNotStated` ("TContestXYZ states no log
columns -- see docs/ADDING_A_CONTEST.md"), and
`uTestLogColumnsStated.Test_EveryContestStatesItsLogColumnsAndCategoryMode`
fails naming every contest that states nothing. Both are `public virtual`;
declare your overrides `public`. A unit that states `DefaultCategoryMode` lists
`uSettingsModel` BEFORE `VC` in its interface uses (`tCategoryMode` lives
there; VC's names must win).

**`LogColumns` is the FULL set the grid shows**, written as
`LOG_COLUMNS_ALWAYS_SHOWN` (VC) plus your own columns. The constant names the
twelve every contest shows (band, date, time, sent serial, CALLSIGN, points,
mults, computer id, S&P, dupe, frequency, operator) once, rather than twelve
names in every contest; a statement that unions it has stated them. Every set
MUST hold all of it (MainUnit never writes those twelve, so a set that left
one out would be silently overruled) and must NEVER hold `logColQTC` (the
operator's QTC ENABLE decides that column) -- both pinned. The columns
(`LogColumnsType`, VC): `logColNumberReceive` (QSR), `logColDXMult` (DX),
`logColZoneMult` (ZN), `logColPrefixMult` (PX), `logColPrecedence` (PRE),
`logColCheck` (CK), `logColName`, `logColClass` (CL.), `logColQTH` -- which
also carries the domestic multiplier, there is no separate column --
`logColAge`, `logColChapter` (CH.), `logColPower` (PWR), `logColFOC` (FOC#),
`logColKids`. Show what the contest NEEDS: a multiplier that is the worked
call (WRT, CWT, CW Open) is not a prefix, so those show no PX.

```pascal
(* a contest whose columns never change *)
function TContest<Name>.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColNumberReceive, logColQTH];
end;

(* a contest whose columns depend on the entrant: ask the SAME private
   predicate the contest's other answers ask (here the one HasDXMultiplier
   returns), so the column and the rule cannot disagree *)
function TContest<Name>.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColQTH];
   if CountsDXMultiplier then
      begin
      Result := Result + [logColDXMult];
      end
   else
      begin
      Result := Result + [logColNumberReceive];
      end;
end;

function TContest<Name>.DefaultCategoryMode: tCategoryMode;
begin
   Result := cmCW;
end;
```

`LogColumns` is asked of `ActiveContest` (a stationed object); a family base
may state it for a family whose columns agree, the state-party base never
does. `DefaultCategoryMode` is an identity fact, asked of `ContestIdentity`,
never of `Station`. It is a HINT: nothing scores, refuses or exports by it.
Your new contest adds its lines to `tr4w/test/unit/fixtures/log-columns-stated.txt`
by hand -- `<ID>: <columns>` (or one `<ID> @<calls>: <columns>` line per
distinct set at the roster stations) and `MODE <ID>: cm<X>` -- the exhaustive
pin compares every contest with it; `log-columns-stated-actual.txt` beside the
test exe shows what you state. Never copy that file over the fixture to clear a
failure. Design: `docs/LOG_COLUMNS_DESIGN.md`.

### State your Edit QSO Contest Specific boxes -- `ContestSpecificValues`

Issue 486, NY4I's reading (a), 2026-12-20. Edit QSO's **Contest Specific**
group shows the received member number (`csvMemberNumber`, `TenTenNum`), the
club member's mark (`csvClubMember`, `RcvdIsClubMember`) and the ITU region
(`csvITURegion`, `RcvdITURegion`) ONLY for a contest that names them; the
group is hidden for a contest that names none. **There is no base answer**:
the base raises `EContestNotStated`, and
`uTestContestSpecificStated.Test_EveryContestStatesItsContestSpecificValues`
fails naming every contest that states nothing. Declare it `public`, beside
your `LogColumns`, and state `[]` when your contest has none of these:

```pascal
function TContest<Name>.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];                   (* or [csvMemberNumber], ... *)
end;
```

Name a value only when your parser FILLS that field: a member number kept in
another field (Power, QTH) gets no box until it moves to `TenTenNum`. Add one
line to `tr4w/test/unit/fixtures/contest-specific-stated.txt` by hand --
`<ID>: -`, or `<ID>: MEMBER CLUB REGION` (the words you state, in that order)
under a `#` reason line. `contest-specific-stated-actual.txt` beside the test
exe shows what you state; never copy it over the fixture.

### State when it runs -- `GetSchedule`

The New Contest list can sort by "coming up soonest" (Q99). Your class states
its UTC operating periods as ONE string, in its own `protected` section, beside
the sponsor's rules URL, the rule year it was checked against and the section:

```pascal
function GetSchedule: string; override;
...
(* WHEN IT RUNS -- <rules URL>, <rule year>, section <n>. *)
function TContest<Name>.GetSchedule: string;
begin
   Result := '2nd full weekend of April at 18:00 UTC for 10h; ' +
             '2nd full weekend of April +1d at 14:00 UTC for 10h';
end;
```

- The grammar is `uContestSchedule`'s (header) and
  [CONTEST_SCHEDULES_README.md](CONTEST_SCHEDULES_README.md) ("How do I
  enter..."). A sponsor's "1600Z to 0159Z" is typed in that README's `until`
  form and converted to `for` by `tools/contest-schedules/convert_sponsor_times.py`;
  the class always carries the `for` form.
- **One clause per operating period**, joined by `;`. A QSO party's Saturday and
  Sunday are two clauses; never one period across the overnight break. `+1d` is
  the day after the SAME anchor, never an independent "4th Sunday".
- **A contest with no calendar states `'unscheduled'`** (General QSO, POTA). The
  base's `''` means NOT YET STATED, which a new contest never is.
- State it on the LEAF class even when a sibling runs on the same days -- a
  family base's schedule would hand a held sibling its neighbour's dates.
- Data only: never read a clock, parse, sort or refuse a QSO by it.

`uTestContestSchedule.Test_EveryContestStatesItsSchedule` fails a contest that
states nothing unless it is in `SCHEDULE_NOT_YET_STATED` (the contests that
predate the rule -- only ever shrinks), a stated string that does not parse
(naming the contest and clause), and a listed id that now states one. Add
known-date tests that read your class's RETURNED string (`FindContestById('<ID>', h)`
then `ContestIdentity(h).Schedule`, parsed with `TryParseContestSchedule` and
resolved with `TryScheduleSortKey` against an explicit UTC "now"),
one per period, in a year that tells "4th" from "last" and a Saturday from a
full weekend.

### Your 3830scores report -- `Get3830Summary`

The operator fills in the contest's form on 3830scores.com from
`3830Score.txt` (File > Reports > 3830 Score). The report has one row per
band, then the QSO columns (`CW Qs`, `Ph Qs`, `Dig Qs`), then the multiplier
columns. The class decides only the multiplier columns. Everything else comes
from what you have already stated:

| part of the report | where it comes from | you write |
|---|---|---|
| the band rows | your `UsesBand` bands that have QSOs | nothing more -- never a second band list |
| the QSO columns | the modes the log has QSOs in | nothing |
| the multiplier columns | `Get3830Summary` | an override **only if the form breaks the multipliers out** |

**First, look at the contest's real 3830 form.** On 3830scores.com, open
**Contest Summaries**, then the contest (a past running if the next is not
yet listed), then **Score Breakdowns**. That table's heading (`Band  QSOs
Zones  Countries` for CQ WW) names the columns, in order. A single
claimed-score post shows the same heading in its band table. Use the form, not a guess
or another contest's form: the operator copies the report across one column at
a time.

**If the form has one multiplier column, state nothing.** The base gives one
`Mults` column that adds every multiplier kind the contest has.

**If the form breaks them out, override `Get3830Summary` (protected).** Add one
`Make3830Column(<heading>, [<kinds>])` per form column, in the form's order,
with the heading spelled as the form spells it. The kinds are
`RemainingMultiplierType`: `rmDomestic` (state, province, county, section),
`rmDX` (country), `rmZone` and `rmPrefix`. CQ WW (`uContestCQWWBase`):

```pascal
function TContestCQWWBase.Get3830Summary: T3830SummaryLayout;
begin
   SetLength(Result.MultiplierColumns, 2);
   Result.MultiplierColumns[0] := Make3830Column('Zones', [rmZone]);
   Result.MultiplierColumns[1] := Make3830Column('Countries', [rmDX]);
end;
```

CQ WW RTTY (`uContestCQWWRTTY`) has three: `State/Prov` `[rmDomestic]`, `DX`
`[rmDX]`, then `Zones` `[rmZone]`.

**What `uTestScore3830Report.Test_EveryContestStatesAWellFormedLayout` fails,
for every registered contest:**
- no columns at all;
- a blank heading, or one that spans two lines;
- a column that adds no kind, or names `rmNoRemMultDisplay`;
- one kind in two columns (it would be counted twice).

A column may add two kinds together when the form does (`Mults` is all of
them). Name only kinds the contest actually has; a kind it never counts prints
a column of zeros.

**Pin your own layout** (A5): the column count, each heading and each column's
kinds, in order. Copy `Test_CQWWLayoutIsZonesThenCountries`, making the
contest from its handle rather than `ContestIdentity(<enum>)` if it is a by-id
contest. No automated test writes `3830Score.txt` from a real log, so add a
`docs/BENCH_QUEUE.md` item: export the report from a real log and check it
against the form. Design doc 8.2x.

### Which exchange helpers go together

The five exchange statements must agree. These sets are in use:

| exchange | `GetExchangeKind` | `GetReceivedExchangeFields` | `ParseReceivedExchangeFormat` | `DescribeSentExchange` | Cabrillo sent / received | e.g. |
|---|---|---|---|---|---|---|
| RST + county/state/province, or DX -- **a DX entrant sends "DX"** | `RSTDomesticOrDXQTHExchange` | `ExchangeFieldsRSTQTH` | `ParseRSTDomesticOrDXQTH` | `RST; StateOrDX` | `CabrilloSentRSTStateOrDX` / `CabrilloReceivedRSTDomesticQTHOrDX` | Georgia |
| same, but a DX station's received QTH is written as sent | as above | as above | as above | `RST; State` | `CabrilloSentRSTState` / `CabrilloReceivedRSTQTHOrDXQTH` | Nebraska |
| same, and **a DX entrant sends its own country prefix**, not "DX" (a state party) | as above | as above | as above | `RST; Location(SentLocation(aSent.My).MyState)` | `CabrilloSentRSTState(SentLocation(aMy), ...)` / `CabrilloReceivedRSTQTHOrDXQTH`; `CQExchangeDefault` is `' 5NN ' + LocationOrOwnCountry(aStation.MyState, aStation.MyCountry)` -- both helpers are protected on `TContestStateQSOPartyBase` | North Dakota, Oklahoma |
| same, but a DX entrant sends its entity ON THE AIR while the Cabrillo QTH column is only "county, state/province or DX" | as above | as above | as above | `RST; Location(SentLocation(aSent.My).MyState)` | `CabrilloSentRSTStateOrDX` / `CabrilloReceivedRSTDomesticQTHOrDX` (DX whenever the record holds no domestic QTH -- `CabrilloReceivedRSTQTHDX` writes a typed `599 LY` as an empty column); `CQExchangeDefault` with `LocationOrOwnCountry` | New Mexico |
| RST + county/state/province or `DX`, where **"DX" is ONE multiplier** (a `Dx = DX` entry in the in-state `.dom`), a DX entrant sends "DX" | `RSTDomesticQTHExchange` -- every QTH, `DX` included, is looked up in the `.dom` | `ExchangeFieldsRSTQTH` | `ParseRSTDomesticQTH` | `RST; StateOrDX` | `CabrilloSentRSTStateOrDX` / `CabrilloReceivedRSTQTHDX`; `HasDXMultiplier` False (the multiplier is the domestic `Dx` entry) | Quebec, as North Carolina and Missouri |
| RST + county/state/province, and **a DX station sends RST only**, while the log's columns carry the DXCC prefix both ways | `RSTDomesticOrDXQTHExchange` | `ExchangeFieldsRSTQTH` | `ParseRSTDomesticOrDXQTH` (`599` alone is taken from a DX call) | `RST; Location(WithoutDXLocation(aSent.My).MyState)` | `CabrilloSentRSTState(SentLocation(aMy), ...)` / `CabrilloReceivedRSTQTHOrDXQTH` (the DXCC key TR4W resolved); `CQExchangeDefault` sends `' 5NN'` alone for a DX entrant | Vermont |
| RST + a code from your `.dom` only | `RSTDomesticQTHExchange` | `ExchangeFieldsRSTQTH` | `ParseRSTDomesticQTH` | `RST; State` | `CabrilloSentRSTState` / `CabrilloReceivedRSTQTH` | URC |

**Read these before you pick a row:**

- **A `Dx` entry counts only under `RSTDomesticQTHExchange`.** Under
  `RSTDomesticOrDXQTHExchange` a DX call goes to the free-text DX branch,
  which never looks the text up, so a `Dx` line in the `.dom` is never
  reached and the DX multiplier silently never counts. And because the
  multiplier is the TYPED `DX`, a DX QSO logged with no QTH earns none (as
  in North Carolina and Missouri).
- **Under `RSTDomesticQTHExchange` every call, US or DX, goes through the
  domestic parser**, so an out-of-area entrant's refusals all read as an
  improper domestic QTH (A5's traps).
- **`CabrilloReceivedRSTQTHDX` writes `DX` only when NOTHING was typed** --
  it tests `QTHString`. Under `RSTDomesticOrDXQTHExchange` a DX station
  logged `599 DL` has a `QTHString` and no `DomesticQTH`, so the column is
  EMPTY. Use `CabrilloReceivedRSTDomesticQTHOrDX` (`DX` whenever the record
  holds no domestic QTH -- New Mexico, and Georgia since 2026-10-27) when
  your rules want `DX` there. Under `RSTDomesticQTHExchange` (Quebec, NC,
  Missouri ...) the DX station is looked up in the `.dom`, the record carries
  its `Dx` key and `CabrilloReceivedRSTQTHDX` is right.
- **DX STATIONS THAT SEND A COUNTRY: state `GetDXExchangeRule`** (the party
  base, 2026-11-27; NY4I's 2026-12-23 ruling, issue 481): `dxrPrefix` (the
  sponsor asks for the prefix, or lists it in the log: nothing or DX typed
  stores the prefix of the call's country) or `dxrPrefixOrDX` (it says
  "country" and not how it is written: DX is kept as logged), and write the
  received column with `CabrilloReceivedLoggedLocation`. That gives the
  prefill, the refusal and both exports together. Any country's prefix is
  taken as typed. For the default messages call `MessageLocation(aStation)`
  in `CQExchangeDefault`, and `aMessages.WriteRSTLocation(MessageLocation(
  Station))` where the class writes the default set and `EntrantSendsPrefix`.
  NEVER with the number-and-location format: its parser discards a DX
  station's word. Call `DXStationSentDXOrPrefix` instead, as California does, or
  `DXStationSentDXOrNothing` where the sponsor takes no prefix, as Virginia does.
  Do not write
  `aCtx.HisQTH` for a DX station (it is empty: a blank column) or
  `CabrilloReceivedRSTDomesticQTHOrDXQTH` (it writes over what was typed).
  The rows below that name those helpers describe parties before this change.
  A party whose DX stations send `DX` states nothing. Read the sponsor's text,
  not a class comment: Nebraska's comment said DX and its rules say country.
- **A DX entrant's `STX_STRING` says what was sent**, because it is
  `DescribeSentExchange`: `StateOrDX` for a party whose DX entrant sends `DX`,
  `Location(SentLocation(aSent.My).MyState)` for one that sends its country. A
  party that chooses by station (Arizona, Texas, New England, the 7QP, the
  Salmon Run, ARRL 160) makes the same choice in both statements. Where the
  sponsor LOGS something it does not send (Vermont's prefix), only the Cabrillo
  column has it, and the contest is a named exception in
  `Test_TheFilesHoldTheStatedExchange`.
| RST + serial | `RSTQSONumberExchange` | `ExchangeFieldsRSTQSONumber` | `ParseRSTQSONumber` | `RST; Serial` | `CabrilloSentRSTQSONumber` / `CabrilloReceivedRSTQSONumber` | `uContestBaltic` |
| RST + zone | `RSTZoneExchange` | `ExchangeFieldsRSTZone` | `ParseRSTZone` | `RST; TwoDigitZone` | `CabrilloSentRSTZone` / `CabrilloReceivedRSTZone` | `uContestJIDXCW`, CQ WW |
| RST + a received YEAR (state `GetReceivedYearKind`, below; no zone-mode rule) | `RSTZoneExchange` | `ExchangeFieldsRSTZone` | `ParseRSTLicenceYear(aText, ReceivedYearKind, aExch)` | `RST; Year(aSent.My.MyZone)` | `CabrilloSentRSTZone` / `CabrilloReceivedRSTYear(ReceivedYearKind, ...)` | `uContestEuropeanHFC`, `uContestKVP` (two-digit) |
| name + state | `NameAndDomesticOrDXQTHExchange` | `ExchangeFieldsNameQTH` | `ParseNameAndDomesticOrDXQTH` | `Name; State` | `CabrilloSentNameState` / `CabrilloReceivedNameQTH` | `uContestNAQPCW`, `uContestCWOps` |
| RST and/or grid (VHF) | `RSTAndOrGridExchange` | `ExchangeFieldsRSTQTH` | `ParseRSTAndOrGrid` | `RST; Grid` | `CabrilloSentRSTGrid` / `CabrilloReceivedRSTQTH` | `uContestARRLVHFJan` |

For any other shape: list the helpers (`rg "^function Cabrillo(Sent|Received)" tr4w/src/uCabrilloExchange.pas`, the methods of `uContestBase.TSentExchange`,
`rg "^function ExchangeFields" tr4w/src/contestFactory/uExchangeFields.pas`,
the `Parse...` methods of `uContestBase.TExchangeParsers`), read the bodies,
and test the columns against the sponsor's own Cabrillo example line, as
Georgia's `Test_GeorgiaCabrilloLineIsTheRulesExample` does. If no helper fits,
format in your override; never add a contest's name to a helper.

## A4. Every place outside the class that names the contest

### Required

| file | the edit | if it is missing |
|---|---|---|
| `tr4w/tr4w.lpr` | `uContest<Name> in 'src\contestFactory\uContest<Name>.pas',` | the application has no such contest; `Lint-ContestUnitsLinked` fails the build |
| `tr4w/test/unit/tr4w_unit_tests.lpr` | the contest unit (`in '..\..\src\contestFactory\...'`) | `Lint-ContestUnitsLinked` fails; no registry walk sees it |
| same file | the test unit (`uTestContest<Name> in 'uTestContest<Name>.pas'`) **and** `RegisterSuite(TContest<Name>Tests.Create('Contest<Name>'));` | **nothing fails** -- your tests just never run. Check the suite's name appears in the test output -- **not** `Build-Tests.ps1 -Run`'s, which prints only the `PASSED:` total and the failures. Run the binary it built, from its own folder (`cd tr4w\test\unit`, then `.\tr4w_unit_tests_fpc.exe`), and look for `--- Contest<Name> ---` and your `[PASS]` lines |
| `tr4w/target/dom/*.dom` | the files your `GetDomesticFileName` / `GetInStateDomesticFileName` / `DescribeSession` name, and every file they `INCLUDE` | `Lint-DomCoverage` (a party); `Test_EveryDomesticFileAContestCanLoadExists` (every contest); at run time an empty table refuses every QTH |
| `docs/ContestRules/...` | the sponsor's rules | a test that reads them fails (file not found) |
| `tr4w/test/contest-matrix/frozen/<ID>.matrix` | written by the freeze in A6 | `run-contest-matrix.sh` fails closed: "a fresh record never frozen" |

**Never** add it to `tr4w/tr4wserver/tr4wserver.lpr` (`Lint-ContestUnitsLinked`
fails). **No** `VC.pas` line, `full.nsi` line, pin-table row, count, `case` arm
or exception list. A cross-contest test that seems to need your contest named
derives the answer from the class instead: `uTestContestExport.
Test_EveryPartyAndOnlyAPartyWritesAState` once named British Columbia as the
party that writes no `CNTY`, and since Ontario it judges every party by its
host (`uTestQSOPartyRules.HostIsCanadian(HostState)` -- every code a
Canadian province -- since the multi-province hosts). If you find another such
name, make that test derive it, in your commit.

### Only when it applies

| file | when |
|---|---|
| `tr4w/src/uContestNames.pas` `LEGACY_CONTEST_NAMES` | you RENAME a contest's id -- the old id becomes a permanent read alias ([B5](#b5-ids-handles-and-names)) |
| `docs/BENCH_QUEUE.md` | recommended: typed entry on screen is seen by no gate (B4) |
| the contest's GitHub issue | **a sponsor question for NY4I, and every decision he gives** (the rules silent, ambiguous, or the two languages disagreeing). Ask it there, quote his answer in the class header, and name the issue in the header and the rules transcription (Ontario: #127, Quebec: #128). A question still open when you commit stays on the issue, and the header says so |
| `docs/CONTEST_FACTORY_OPEN_QUESTIONS.md` | **not** for one new contest's sponsor questions. It holds the factory's numbered design questions (Q1, Q2, ...) and the rulings on the legacy contests that the migration raised. Add to it only a question about the factory itself or one that reaches several contests |
| `tools/dom-crosscheck/crosscheck_dom_dxlog.py` `CABRILLO_OVERRIDES` | optional; only if your Cabrillo name differs from DXLog.net's for that contest |
| `docs/CONTEST_RULES_OUTSIDE_FACTORY.md` | regenerated by `python tools/contest-rules-inventory/generate.py` after the commit -- **but its `model.py` still refuses any by-id contest** (since URC), so it cannot run until that is extended. Say so in your hand-back |

### Not yours to edit (found by search, for the record)

Every enum-keyed pin table -- `uTestContestIdentityPin`, `uTestContestKindPin`,
the key and column pins, `uTestContestUI.INACTIVE_CONTESTS`, the band exception
list in `Test_EveryOtherContestStillCreditsEveryBand` -- covers the frozen
legacy contests and cannot name a by-id one; the registry walks hold yours.
Mentions in design docs and `docs/Q98_CONTEST_BANDS_MODES.csv` are records,
not wiring.

**If a registry-walk test fails for your contest only**, read it before
your contest: is the walk asking about YOUR contest? Until issue #96
(2026-10-26) the walks turned each object into its legacy member with
`ContestOf`, which is `DUMMYCONTEST` for a by-id contest, so they built
stations, asked identities and printed names for "no contest" and passed
without testing yours (found adding Georgia, `uTestContestExport.PartyQSO`).
`ContestOf` is deleted and `Lint-RegistryWalks` fails a test that brings it
back, or spells it `LegacyContestOf(HandleOf(...))`. A walk keeps the object
or `HandleOf` it; see A5's traps.

## A5. The contest's tests

Copy a test unit. For any other contest that is URC's. **For a state party
it is NOT Georgia's**, which has neither the shipped county file as its
host-area table (item 6) nor an in-state entrant through the real engine
(below): copy the newest party test whose exchange is closest to yours --
North Dakota's, Oklahoma's, New Mexico's, Ontario's or Quebec's (the table
at the top). A by-id contest has no `ContestType`, so use
the `TContestHandle` form of every helper: `uTestContestObjects.Make(handle,
station)`; for a QSO party, `uTestQSOPartyRules.InStateMultiplierOf`,
`CountsForEntrant` and `RoverDupeAnswers` (the real in-state `.dom` through the
real loader, the class's `CountsAsMultiplier`, the real dupe sheet); and
`uTestShippedDom.LoadShippedDomFollowingIncludes` to load a shipped `.dom` with
its INCLUDEs followed. Reuse them rather than copying a helper into your unit.
Georgia's own unit builds its objects by hand, like this:

```pascal
function GeorgiaHandle: TContestHandle;     (* FindContestById, raising if absent *)
function MakeGeorgia(const aStation: TStationContext): TContestBase;
begin
   Result := ContestClassFor(GeorgiaHandle).Create(GeorgiaHandle);
   Result.SetStation(aStation);
end;
```

**The unit tests are the only statement that the contest is RIGHT** -- the
matrix only says it is unchanged (A6). Pin, quoting the rule each test holds:

1. **Identity**: id resolves to the class; no legacy number
   (`ContestLegacyNumber` False, and `TryLegacyContestOf` False); every name
   and id; flags; files; and, for a party, what it inherits.
2. **Bands**: every `BandType`, credited exactly when on the rules' list.
3. **Points**: every mode, both sides of each edge, through **`ScoreQSO`**
   (never `CalculateQSOPoints` directly).
4. **Each multiplier rule**, including off-mode QSOs (`CountsAsMultiplier`).
5. **County lines**, for a party: the maximum, a county-line entry within it
   (the first county is this QSO, the next is queued -- `PendingCountiesCount`),
   and one county too many refused with `Format(TC_TOOMANYCOUNTIES, [max])`,
   nothing queued. Georgia's and North Dakota's tests do this.
6. **A party's host-area rule**: an out-of-state entrant's parse and score need
   a table that knows the host QTHs -- a `Station.IsDomesticQTH` stub
   (Georgia's `StubKnowsHostQTHs`) or `uTestContestObjects.WithHostAreaTable`.
   Better, back it with the SHIPPED county file, so the test also proves the
   real data: `uTestQSOPartyRules.LoadCountyTable('<base>_cty.dom', True)`,
   then `@CountyFileKnowsQTH` as the stub and `FreeCountyTable` in a
   `finally` (North Dakota's, Oklahoma's, New Mexico's, Ontario's and
   Quebec's tests do). Do not write a unit-local copy of it.
   **`WithHostAreaTable` knows EVERY QTH** (`StubEveryQTHIsAHostCounty`), so
   it suits a test about points and fails any test whose answer depends on
   what the table does NOT know: the host-area refusal, and a rule that
   strips a rover's county from a call -- with every suffix "known", `/M`
   and `/P` are stripped too. Those need the real county table.
7. **The final score** with a hand-built `TScoreTotals` and a `TLoggedQSOList`.
8. **The data**: the `.dom` against the rules' own table; the in-state file's
   `INCLUDE` list and "no `=` in the header" as text; the county file holds
   only counties and no line STARTS with `INCLUDE` (A1) -- the registry test
   checks only the `INCLUDE` part, so the counties are yours to pin.
9. **The Cabrillo line** against the sponsor's example, word for word. Where
   the rules give no example (North Dakota's list only the fields), pin the
   fields the rules name, in their order, and say so in the test.
10. **One real-engine test** (below).
11. **The 3830 layout**, if you override `Get3830Summary`: the column count,
    headings and kinds, in order, against the contest's 3830 form
    ([A3](#your-3830scores-report----get3830summary)).

**Traps a unit test falls into:**

- **A registry walk keeps the contest, never its legacy member** (issue #96).
  Inside a walk over `ContestsToWalk`/`IdentitiesToWalk`, name the contest
  with `ContestWho(obj)`, ask its identity with `ContestIdentity(HandleOf(obj))`,
  build its objects and stations through the `TContestHandle` overloads
  (`MakeContestOrNil`, `SessionContestName`, each unit's `PinStation`), and
  reach the frozen enum only through `uTestRegisteredContests.IsLegacyContest(obj,
  MEMBER)` or `TryLegacyContestOf(obj, member)` (False for a by-id contest).
  `ContestTypeSA[...]` of a member derived from an object is the same mistake.
  `Lint-RegistryWalks` gates the two derivations; the rest is review.
- **A plain `.dom` load does not follow `INCLUDE` in a unit test.** It
  resolves against the program directory, and the test binary's
  (`tr4w/test/unit`) has no `dom` folder: the file loads with no error and
  **none** of its includes. Use `uTestShippedDom.LoadShippedDomFollowingIncludes`,
  which follows them through the real loader, for the full in-state table;
  still pin the include list as text.
- **Look up a table entry with `TDomQTHTable.FindAlias(key, entry)`**, not
  `GetDomQTH`, which asks the active contest first and answers nothing useful
  without one.
- **A real-engine party test must set the domestic countries**
  (`DomesticCountries.Clear; Add_KVEKH6KL;`, saved and restored). Without them
  every US call is DX and goes to the DX parser.
- **What an out-of-state entrant sees when refused depends on the call AND
  the exchange kind.** Under `RSTDomesticOrDXQTHExchange` (Georgia) a US call
  goes to the domestic parser, which refuses a non-county as
  `TC_IMPROPERDOMESITCQTH`, and only a DX call reaches the party's own
  refusal, `SExchangeOutOfStateWorksHostOnly`. Under
  `RSTDomesticQTHExchange` (Quebec) EVERY call goes to the domestic parser,
  so the US and the DX refusals both read `Improper domestic QTH!! (<QTH>:
  work QC stations only)`. Pin each refusal your kind produces.
- **Read a captured log line with `Line(i)`**
  (`uTestLogCapture.TCaptureAppender.Line`), never `Lines[i]`. A report that
  was not written makes `Lines[i]` raise, which aborts the whole test binary
  with no summary -- so the fail-first check (below) shows a crash, not the
  one failure you caused. `Line(i)` answers `''`.
- **Set the engine's flags FROM THE CLASS** (`Settings.Mult.ByMode :=
  ContestIdentity(h).MultByMode`, ...), as `FCONTEST.ApplyContestTraits` does --
  hard-coding them makes the engine test blind to a wrong `GetFlags`. If your
  class's `DescribeSession` states `MultByBand` (it differs by entrant: New
  Hampshire, Arizona), apply that answer for EACH half after the flags, as
  `FCONTEST.ApplySessionDefaults` does (`uTestContestNewHampshireQP.
  ApplyFlagsFor`); the identity's flag alone tests one entrant with the other's
  rule.

**The real-engine test's globals** -- save each, set it, restore it in a
`finally` (copy a newer party's `Test_<Name>RealEngine`, which also covers
the in-state entrant; Georgia's `Test_GeorgiaRealEngineOutOfState` is the
out-of-state half only): `Contest` (then
`ReleaseActiveContest`), `Settings.Qso.ByBand/ByMode`,
`Settings.Mult.ByBand/ByMode`, `DomesticMultByBand`, `StationInHostState`,
`MultipliersIsCounties`, `ActiveMode`, `CallWindowString`,
`ExchangeErrorMessage`, `DomQTHTable`, `CallsignsList`, `QualifiedDupes`,
`DomesticCountries`, `DomesticQTHRefusalDomDir`, `Settings.My.Country`,
`Settings.Contest.DomesticFilename`, the multiplier sheet (`mo.ClearAllMults`)
and the county-line queue (`ClearPendingCounties`).

**Test an IN-STATE entrant in the real engine as well as an out-of-state
one** -- the in-state file, its includes and its alias order are only
exercised there (North Dakota's and later parties' `Test_<Name>RealEngine`).
It needs, besides the above:
`StationInHostState := True`, `MultipliersIsCounties := False` BEFORE the
load, the in-state file loaded through `LoadShippedDomFollowingIncludes`, and
`Settings.Contest.DomesticFilename` naming it. **A contest that refuses one
digital submode** (FT8, say) needs the submode in the QSO: Georgia's `Enter`
helper takes no submode, so add the parameter -- `ParametersOkay` keeps an
`ExtMode` set beforehand (North Dakota's test does). Load `cty.dat` from `tr4w/target`
with `ctyLoadInCountryFile`. Enter a QSO through `ParametersOkay`, then
`VisibleLog.QSOIsADupe`, `Sheet.SetMultFlags`, `Sheet.AddQSOToSheets` and
`AddQSOToDupeSheets`, as `LogContact` does.

**Prove the tests can fail**: break one rule at a time (a point value, a flag,
a band, the county-line maximum), rebuild, see a failure, restore.

### Write the export test cases (Cabrillo and ADIF)

A new contest also gets cases in `tr4w/test/export-test/cases.json`. Each one
makes a new log, enters one contact as Enter does, exports it, and checks the
whole `QSO:` line and the ADIF exchange. The unit tests pin the columns your
class writes from values the test supplies. This test also catches a value that
reaches the export from the wrong place. **The fields, the rules and how to run
it are in [`tr4w/test/export-test/README.md`](../tr4w/test/export-test/README.md).**
The suggestions below come from running it on many contests.

**Who writes the expected fields**

- Write them from the sponsor's text, never from what TR4W exports. Do it before
  you write the class if you can.
- Better still, give them to someone who has not seen the code. Give that
  person a **copy** of the sponsor's own text: several files under
  `docs/ContestRules` also hold notes about this program, so cut those out.
- Quote the sponsor in `source`. A Cabrillo sample line is the best evidence.
  If there is none and you derived the fields from the exchange rule, say so.
- **An optional signal report is still written to Cabrillo** (NY4I,
  2026-11-27): expect one on both sides, though the sponsor calls it optional
  and DXLog.net may leave the column out.
- If the sponsor leaves anything else open (no stated Cabrillo layout, a column
  it does not define), ask for a ruling. Do not choose the answer the program
  already gives. DXLog.net's definition file can confirm a reading; it does not
  decide one.

**Which cases to write** -- one for each exchange that differs:

| case | what it has caught or guards |
|---|---|
| out of area works in area | the usual line |
| in area works out of area | the other side of an asymmetric exchange |
| in area works DX | a blank received column, or a location the rules do not allow |
| a DX entrant | its own **sent** columns: blank, or `DX` where a prefix is due |
| the side that sends something else (a serial, a section, power, an age) | the everyday State sent in its place |
| a county line, if the sponsor allows one | one line for each county (use `lines`). Read the wording: Virginia counts a station on a line as one QSO |
| the report typed alone, where the rules allow it | an empty column, or a report written twice in ADIF |
| an entry the rules forbid | it must be refused (`refused`) |

**Setting the station up**

- Fill in `station_settings` the way a real operator's station is filled in,
  **State included**, even for a side that does not send a state. That is how
  the test sees an everyday value leak into the exchange.
- `station` holds only what New Contest asks this contest. The program lists
  those rows (`/NEWCONTESTPROMPTS`); any run of the export test writes the list
  to `build-out/export-test/new-contest-questions.txt`.
- **Read the prompt, not only the row's name.** `MY STATE` is an ARRL section
  outside Pennsylvania and the age for the Youth Championship RF. `MY LICENSE YEAR` asks for two
  digits. If the prompt is unclear, look at the dialog; the GUI test machine
  can take the screenshot (`tools/gui_test`).
- **Where only some entrants send a QTH** (the rest a serial, a zone, nothing), asked under "I am in",
  call `SendOnlyAStateStatedForThisContest` from `DescribeSession`. Without it the station's everyday
  state is sent in the serial's place (2026-11-28, 18 contests).
- **A value of its own gets a field of its own.** ARRL DX sent its power in
  `MY STATE` until 2026-11-27; it asks `MY POWER` now. A contest whose rows
  depend on the entrant's side reads `TNewContestPrompts.MyCountry` in
  `DescribeNewContestPrompts`, and asks every row while it is `''` (no call
  yet, and `/NEWCONTESTPROMPTS`). The dialog asks again when the call changes
  the list.

**Entering the contact**

- `band` and `mode` are the program's own words. The mode is `CW`, `SSB` or
  `DIGI`; `RTTY` is refused (`not a band and a mode`).
- `typed` is what an operator types. Sometimes the parser needs help:
  Sweepstakes refuses `43 M 31 CT` as ambiguous and takes `43M 31 CT`.
- When an entry is refused, the reason is on the `[EnterQSO]` line in
  `tr4w/target/tr4w.log`.

**When a case fails**

Check in this order, and change only what the check shows to be wrong:

1. **How the case enters it:** mode, typing, and what each setup row means.
   Correcting these is fine; the expected fields stay.
2. **The sponsor's text:** the case may have misread it.
3. **The class:** what is left is a defect. Fix it in the class, or record it.

**Never edit an expected field to match the output.** Fields made only of digits
compare as numbers (`1` is `0001`), so do not "correct" padding. A contest with
no case gets its reason in `unverified.json` (a sponsor who wants no Cabrillo,
or whose rules contradict their own sample).

## A6. Prove it

Close TR4W first (`Get-Process -Name tr4w` must find nothing). Run the corpus,
**read the result, then commit** -- never in one shell block.

| # | command | what it says about a NEW contest |
|---|---|---|
| 1 | `.\tr4w\build\Build-Tests.ps1 -Run` | your tests and every registry walk; **0 failures**. It also stages the runtime DLLs beside the test exe -- calling FPC directly does not, and the run then fails in SQLite |
| 2 | `.\tr4w\build\Run-Lints.ps1` | `Lint-ContestUnitsLinked`, `Lint-DomCoverage`, `Lint-FrozenContestNumbers`, `Lint-NoContestTables`, `Lint-ContestNameTests` among the rest |
| 3 | `.\tr4w\build\Build-App.ps1` (a FULL build, not `-Incremental`) | the binary the matrix records. **It FAILS if your code raises the count of narrowing string conversions above `$NARROW_CEILING`** (the script prints the count against the ceiling). The usual cause in a contest class: FPC 3.2.2's `SysUtils.Format` and `StrToIntDef` take `AnsiString`, so handing them this tree's `string` (UnicodeString) narrows. Use `UnicodeFormat` (as `uCabrilloExchange` does), compare the text, or `Val` -- do not raise the ceiling |
| 4 | `bash tr4w/test/contest-matrix/freeze-contest-matrix.sh --reason "new contest <ID>" "<ID>"` | writes YOUR record only. It demands a reason; put it in the commit message |
| 4a | `MATRIX_FRESH_DIR=build-out/contest-matrix-work/freeze bash tr4w/test/adif-validate/validate-adif-outputs.sh matrix` | **your record's ADIF against the independent validator, before you trust the freeze.** Step 5 validates only once every record matches, and a run made before step 4 stops at `UNFROZEN` without validating at all -- so without 4a a new contest's ADIF reaches the validator only after it is frozen. A `Compliance error` here means fix the class, rebuild and freeze again (the freeze overwrites your record) |
| 5 | `bash tr4w/test/contest-matrix/run-contest-matrix.sh` | every record: yours equals what you just froze, and **no other contest moved** |
| 6 | `bash tr4w/test/corpus/export-d12-corpus.sh` and `bash tr4w/test/corpus/test-contest-factory.sh` | **nothing about your contest** -- no corpus log is yours. They prove you broke no other contest. Green is `0 failed` with every known divergence pinned, AND exit 0 |
| 7 | `python tr4w/test/export-test/run-export-test.py <CASE> ...` (after step 3; nothing runs it for you) | your Cabrillo line and ADIF exchange from a new log, against the sponsor ([A5](#write-the-export-test-cases-cabrillo-and-adif)). Run it with no names for the coverage report, `build-out/export-test/status.md` |

**Read the matrix record before you commit it.** It is your contest's own
first output, so it asserts "same as the first run", never "correct". Look at
the `us`, `us-host` (a party), `ve` and `dx` variants' set-up, scoring and
export lines and check them against the rules.

**The `scoring` section's multiplier flags are "new against an EMPTY sheet",
by design; the `totals` are not (#137, 2026-10-27).** Each scoring line is the
QSO scored as the first of its kind, so W1AW/CT on 20 m CW and 20 m phone both
read `mult.dom=TRUE` there. The `totals` section RESCORES the log before it
counts (`MainUnit.RescoreLog`, the Rescore command), so `totals.mults` is what
an operator who logged those QSOs in that order would see -- a per-band
multiplier counts once per band. Until #137 the totals were a plain reload of
the empty-sheet flags and counted it once per mode; records frozen before
that fix showed it. A record that ever says `totals MOVED BY A RESCORE` has
totals a rescore disagrees with -- that is a defect, not a freeze.

The PowerShell gates (1-3) cannot run where PowerShell is refused (an isolated
worktree). If you could not run one, say which in your hand-back; do not report
a gate you did not run.

---

# Part B -- Background and reference

## B1. Design rules

**A base class never asks which contest it is.** `if Contest = X` in shared
code is a contest rule living where the contest's own file cannot find it --
the same shape as a radio base testing its model. The contest overrides; the
base states the general case. `Lint-ContestNameTests` ratchets every remaining
legacy instance outside this directory (lower a file's ceiling when you move
one in).

**A contest RULE has no inherited default.** NY4I, 2026-10-15: *"inherited
default can get us in trouble for some future programming adding a new
contest."* The base answers neutral values and shared plumbing; a value that
decides scoring or credit is a line in your class (A3).

**One class per contest, even when two are identical today.** NY4I,
2026-09-02, of ARRL and Winter Field Day: *"They keep diverging with rule
changes each year."* A look-alike starts as a copy it owns; say so in the file
so nobody merges it.

**A family base is for two runnings of ONE contest**, where a rule change
reaches both by definition. A shared mechanism is a helper the class calls
(`FixedModePoints` in `uContestFixedPoints`, `LOGGRID.GetDistanceBetweenGrids`),
not a base. Before calling a helper, check it fits: Field Day scores FM with
phone and digital at two, which `FixedModePoints` cannot express.

**Properties for what a contest IS, methods for what it DOES.** A property is
declared once on `TContestBase` with a virtual getter; override the getter in
`protected`, never redeclare the property.

**`ScoreQSO` is the one public scoring entry** (non-virtual): zero, the band
check (`UsesBand`), the host-area check (`CreditsWorkedStation`), the four
`QSO POINTS ...` overrides, then your protected `CalculateQSOPoints`. Tests
call `ScoreQSO`.

**A QSO party's out-of-area entrant works only the host area** (Q107): one
predicate, `uContestBase.HostAreaRuleCredits`, behind both the typed refusal
and `CreditsWorkedStation` (logged any other way: 0 points, no multiplier).

**A rule reads the QSO, never live state.** A time-of-day rule reads
`aQso.tSysTime` (UTC as logged), never the clock (Croatian, UK/EI). A stored QSO
is scored with its own recorded grid (`ScoreQSO(aQso, aMyFacts)` overlays
`Station.MyGrid`), so never call `ActiveContest` inside a rule -- it would reset
the station. A class reads `Station` and its arguments, never `Settings`, a
global or CTY.DAT.

**Never test multi-op in a class.** A by-id contest is refused on the network
by the registry (B5).

## B2. The base class reference

Each row: the virtuals, what the base answers, and a class that overrides
them. `tr4w/src/contestFactory/uContestBase.pas` declares every one with a
comment; read it there.

### Identity and set-up

| virtuals | base answer | notes |
|---|---|---|
| `GetDisplayName`, `GetFriendlyName`, `GetCabrilloName`, `GetADIFContestId` | the contest's id | every class states the first three itself (A3). The ADIF id is what export writes AND import matches. `FormerADIFContestIds`: old ids import still accepts after a rename |
| `GetWA7BNMId`, `GetQRZRUId`, `GetSubmissionEmail`, `GetDomesticFileName` | 0, 0, `''`, `''` | |
| `GetFlags` | `[]` | `QSOByBand`, `QSOByMode`, `MultByBand`, `MultByMode`, `VHFBandsEnabled`, `CountsDomesticCountries`, `RTCCapable`, `cfCQZoneMode` (else ITU) read from it. Set-up (`FCONTEST.ApplyContestTraits`) writes them; an operator's statement wins |
| `GetIsUSQSOParty`, `GetHostState`, `GetQSOPartyArea`, `GetInStateDomesticFileName` | False, `''`, `''`, `''` | the party base answers the first and third |
| `DescribeSession(aStation, aSession)` | states nothing | session values (bands, mode, memories, domestic countries, `SentState`, ...) on a `TSessionDefaults`. **A stated value is stated even when False**; state only what you set. A choice that depends on the entrant is stated both ways on `aStation` (`uContestARRLDXBase`). What you SEND where MY STATE goes is `SentState`, never MY STATE |
| `CQExchangeDefault`, `RepeatSPExchangeDefault` | `''` | used only where the operator has none |
| `WriteDefaultExchangeMessages` | none | call ONE engine writer by name (`WriteRSTQSONumber`, `WriteRSTZone`, ...) |
| `DefaultSignalReport` | `5NN` | **an RTTY contest answers `RTTY_DEFAULT_REPORT` (`599`)** -- NY4I, 2026-11-26: RTTY always sends 599. State it on the class, and add the id to `Test_OnlyTheRTTYContestsReport599`. RTTY has no memories of its own, so a contest with CW and RTTY has one report for both. A report a class writes itself (`CQExchangeDefault`, a session memory) does not read this: write `599` there too |
| `GetIsActive` | True | False only on NY4I's word; an inactive contest still opens old logs |

### Bands, dupes and multipliers

| virtuals | base answer | notes |
|---|---|---|
| `UsesBand` | every band | an off-band QSO is logged, scores 0, earns no multiplier and is not a dupe. Asked through `ContestCreditsBand` by scoring, `SetMultFlags`, the dupe sheet and the need-multiplier hint |
| `CreditsWorkedStation` | True | the party base: the host-area rule |
| `CountsAsMultiplier(aQso, aKind)` | True | about the QSO, never the log. `aKind` is `rmDomestic`, `rmDX`, `rmZone`, `rmPrefix` |
| `MarksDupes` | True | Internet Sprint and the Youth Championship of Russia say False |
| `DupeKeyIncludesReceivedQTH` | False | **True on the party base (Q118)**: the same call, band and mode is a new QSO when it sent a different county -- the rover rule |
| `DupeModeOf(aMode)` | the mode itself | groups modes for the DUPE sheet only (New England: Digital is CW). **FM needs no answer**: the dupe sheet already files FM under Phone (`uSortedStringList.DupeSlot`), so "SSB and FM are one phone contact" is true for every contest without a line in yours |
| `MultiplierModeOf(aMode)` | the mode itself | groups modes for the MULTIPLIER sheet (issue 122, the Louisiana QSO Party: "CW/Digital and Phone contacts count as separate multipliers" -- Digital is CW). Separate from `DupeModeOf` on purpose (Illinois groups for dupes only). Matters only where multipliers count by mode (`cfMultByMode`). Asked only through `LOGDUPE.MultiplierSlotMode`, which every sheet write and `MultiplierSheetMode` (every "new in this mode" read, the remaining-multipliers and totals windows) use; per-mode breakdowns (summary sheet, score posting, matrix) show digital under CW; FM is already Phone's slot. A contest that states it joins `uTestMultiplierMode.GROUPS_MULTIPLIER_MODES` |
| `UsesDomesticFile`; `DomesticMultiplierFromQTH`, `DomesticMultiplierHint`, `HasGridSquareMultiplier`, `HasGridFieldMultiplier`, `DomesticQTHReplacesDXMultiplier`, `DomesticQTHIsNeverAGrid` | False; look the text up in the file | a `.dom` contest states the first; a grid/DOK/RDA/IOTA contest states its shape (helpers in `uDomesticKey`). `HasDomesticMultiplier` is composed from them; only a shape with no flag of its own (IOTA, WAG, DARC 10 m) overrides it. Pinned in `uTestDomesticMultiplier` |
| `ChecksQTHAgainstDomesticFile` | `HasDomesticMultiplier` | whether a typed received QTH must be one the session's `.dom` knows (`LOGDOM.TDomQTHTable.GetDomQTH`; a contest that answers False takes ANY text). Split from the multiplier on 2026-12-15 for WRT, whose W/VE state is checked against `naqp.dom` but is no multiplier: override it True, name the file in `GetDomesticFileName`, state the domestic countries in `DescribeSession`, and leave `UsesDomesticFile` False -- then nothing flags, counts or shows a domestic multiplier and Cabrillo writes the QTH as typed. A contest that checks without counting MUST name a file. WRT is the only one; `uTestContestWRT.Test_OnlyWRTChecksAQTHItDoesNotCount` holds that set |
| `UnmappedHintIsTheMultiplier` | False | a domestic-file contest whose remembered field IS its multiplier though the file does not list it (YOTA's age). Otherwise a remembered text the file maps nothing in heads "Mult needs for" with the call (issue 209). Pinned in `uTestStatusAndNotice` |
| `IsValidDomesticMultiplier(aMultiplier)` | non-empty; two characters or more where a grid is the multiplier | whether the "Mult needs for" header and strip may show a text (issue 209). **No absolute length**: a one-character key (MWC's `W`) is a multiplier. Override only for a rule of your own; no class does today. Pinned in `uTestStatusAndNotice` |
| `HasDXMultiplier`, `DXMultiplierKey`, `CountryMode`, `ListsRemainingDXCountry` | False, none, CQ list, every country | a DX contest states the first two (`uDXMultiplierKey` lists). Where the entrant decides, one private predicate answers both. `uTestDXMultiplierKey` |
| `HasZoneMultiplier`, `ZoneMultiplierCount`, `ZoneMultiplierZones`, `NumbersZonesFromZero` | False, 0, not CQ/ITU, False | `HasZoneMultiplier` is True exactly where the count is above 0. The list is NOT `cfCQZoneMode`. `uTestZoneMultiplier` |
| `HasPrefixMultiplier`, `PrefixMultiplierKey` | False, none | False from the key means "leave the prefix as it was", True with `''` means "empty". `uPrefixMultiplierKey`; `uTestPrefixMultiplierKey` |
| `DomesticMultiplierFromCall(aCall, aLookups)` | `''` | the need-multiplier hint before an exchange is typed |
| `ValidateQTHCount` | True | the party base enforces `CountyLineCountiesMax` |

There is no multiplier "kind" to state any more: the four `Has*` answers are
read live against `Station` (`LOGEDIT.DoingDXMults` and its siblings).

### The received exchange

| virtuals | base answer | notes |
|---|---|---|
| `ParseReceivedExchangeFormat` | parses nothing, False | every contest states it (A3) |
| `ParseReceivedExchange(aText, aSession, var aExch, out aErrorMessage)` | the format parse | a RULE overrides it and calls `inherited`. A refusal's reason goes in `aErrorMessage`. The session (`TReceivedExchangeSession`) carries the parsers and services (`IsDomesticQTH`, `ZoneOfCall`, ...); a test hands it `uTestExchangeParserStub`. Never test the exchange kind. Word cutting is `uExchangeTokens` |
| `RequireReceivedGrid` (helper) | -- | a grid contest states what is required after `inherited` (Q115): a format never drops a word |
| `MayBeACallsign`, `InitialExchangeFromCall` | every word may be a call; none | the PCC's `N/X`; Russian DX's oblast |
| `ValidateClass`, `ValidateDXQTH` | accept anything; accept nothing | helpers `ValidateCountAndLetterClass`, `ValidateDXQTHAllowing` |
| `AcceptsBlankExchange`, `LogsSeveralQTHsFromOneEntry`, `SendsStateAfterZone`, `PerQSOExchangeLeadsWithSerial`, `ExchangeTextMayHoldGridSquare` | False | engine questions once asked of the exchange kind |
| `RefusesCallFromExchangeWord(word, domesticTest, out message)` | False | asked by `ParametersOkay`, under CALLSIGN UPDATE, of the word the call-window correction would take as the call, BEFORE it is taken; True refuses the entry with `message`. Sweepstakes asks when the word is also its exchange (`A99CT`) |

### Export and import

| virtuals | base answer | notes |
|---|---|---|
| `GetADIFSentExchange` | the stated exchange, without our call | the `STX_STRING`. Do not override it; three contests do, each with its reason |
| `GetCabrilloSentExchange`, `GetCabrilloReceivedExchange` | the error marker | reproduce the column widths exactly |
| `EmitADIFReportFields`, `EmitADIFReceivedFields` | RST on every QSO; exactly what `GetReceivedExchangeFields` declares | so a field your list forgets silently leaves the ADIF file. `ADIFPowerTag` moves the power tag |
| `FormatADIFReceivedExchange`, `EmitADIFExchangeFields`, `EmitADIFContestFields` | the `SRX_STRING`; nothing more | override to write tags BESIDE it |
| `ADIFWorkedStationState`, `ADIFCountyState`, `WritesADIFCounty`, `SplitsRoverCallOnExport` | the state of the received grid (`ADIFReceivedGridSquare`; one state, valid for the call's country) else `''`; `''`; False; False | the party base answers them per QSO; an override is authoritative and the grid is not consulted |
| `WritesADIFContestId` | True | General QSO and POTA say False |
| `ApplyADIFImport(aTemps, aSession, var aExch)` | grid, else the domestic QTH, else `SRX_STRING` | runs after the whole record is read, so tag order cannot matter. A new tag to capture is a `TADIFRecordTemps` field plus `uADIF` entries. It is ALSO the live path for a QSO WSJT-X or the N1MM listener sends (2026-11-25): those fields are the QSO, nothing is re-parsed, so a field this leaves only in `ExchString` is not read |
| `CabrilloQSOLineFormat`, `CabrilloModeString`, `CabrilloContestName`, `GetRequiresCabrilloLocation`, `CabrilloHeaderLinesBeforeTag` | the standard line; CW/PH/...; the Cabrillo name; False; none | |

### The final score

`LOGEDIT.TotalScore` asks `FinalScore(aTotals, aView)` = `CombineScore` +
`BonusPoints`; `FinalScore` and `CombineScore` are non-virtual, `BonusPoints`
is virtual. Override the protected
`CombineWithMultipliers` (helpers `ContestPoints`, `SummedMultipliers`) for
another formula; declare bonus stations in `GetBonusStations`
(`CountsTowardBonus`, `CreditsBonusMode`; each station's `Scope` says how
often it pays -- `bsOnce`, `bsOncePerMode` or `bsOncePerBandAndMode`, BC's
VA7ODX being the worked example of the last); otherwise override `BonusPoints`
and add `inherited`. **A bonus is decided over the whole log
(`TLoggedQSOView`), never as a QSO is logged.** A whole-log rule reads each
QSO's own station through `aView.MyFacts(i)`, not `Station.MyGrid`. A rule that
changes by year asks `uContestBase.LogContestYear`, never the clock
(`uContestIdahoQP`, `uContestNebraskaQP`, `uContestNewMexicoQP`): one function
states each year, a year with none pays nothing and a state party reports it
once through the party base's `ReportNoTableForYear`, and a clock-reading
test fails on the first run of a year with no table. A bonus STATION that
pays only in some years cannot be declared data (`GetBonusStations` has no
year): override `BonusPoints` and ask `BonusStationWorked` (New Mexico's
W1AW/5). Both match the LOGGED call exactly, so a rover's suffixed
`W1AW/5/BER` is not paid (A3; #111). The report and its year-table pin read
the log through `uTestLogCapture` -- with `Line(i)` (A5's traps). Pin in the
contest's own test (a legacy contest's in `uTestContestTotals`).

### Display and reports

Answered as data the UI renders; a class never touches a form.
`DescribeNewContestPrompts`, `NewContestValueRefusal`,
`DescribeNewContestHostArea` (a party's in/out box, above),
`DescribeNewContestHome` (issue 167: the region of an `OfferIAmIn` box in CTY
terms -- country IDs, `HomeIsDomesticCountries` to read your own
`DescribeSession` list, or a continent -- so the dialog asks once when MY CALL
contradicts the box; the base states nothing, which is right for a box DXCC
cannot decide; `uTestNewContestHome` walks the registry. Where the box is
really "the stations that send a state" -- a country list, not a place --
offer it as `OfferIAmInCaption(SNewContestBoxSendsStateOrProvince)` (or
`...ARRLOrRACSection`), NY4I 2026-11-19: the check still asks, in the
caption's words), `GetTotalsDisplay`,
`GetSummarySheet`, `GetReportsRunningScore`, `CanonicalReceivedExchange`,
`ScorePostingMultiplierType`,
`GetPermittedOperatingAids`, `GetOffersQTCs`, `GetOffersParkTools`,
`GetCabrilloOverlayCategories` (the CATEGORY-OVERLAY values the sponsor's
rules name, in its spelling -- the Cabrillo summary adds the ones its standard
list lacks, for this contest only; Louisiana is the worked example, issue 122),
`GetShowsContestStatus`, `GetMaximumContestDates`, `GetBandStepIncludesWARC`,
`GetPowerFieldIsFOCNumber`, `CallEntryFrequencyWarning`. Base: what the UI does
for any contest. `GetTotalsDisplay` labels the totals grid's domestic AND (since
issue 277, 2026-11-11) prefix-multiplier rows: a contest whose prefix key is not a
prefix states its own caption, as the CW Open's `Calls` (each different callsign);
the zone row likewise -- `Years` for any contest that states a received year
kind, from the base (issue 298 stage 3; EUHFC and KVP no longer override it), with
`GetZoneColumnHeading` for the log grid's zone-column heading (base `Zn`, `Year`
for a stated year kind) and
`GetMyZoneLabel` / `GetMyZoneHelp` for the Preferences label beside MY ZONE and its
tooltip (base `CQ zone:` and '', the command's own help). Pinned in `uTestContestDisplay` / `uTestContestUI`; no oracle
sees the screen, so a change here also gets a `docs/BENCH_QUEUE.md` item.

**Two display answers have NO base** (NY4I, 2026-12-15): `LogColumns` (the
log grid's columns, `LOG_COLUMNS_ALWAYS_SHOWN + [...]`, at the station;
`MainUnit.SetColumnsWidth` reads it through the nil-safe `ContestLogColumns`)
and `DefaultCategoryMode` (the New Contest dialog's CATEGORY-MODE hint; nil-safe
`ContestDefaultCategoryMode`, nil = `cmUNSET`). The base raises
`EContestNotStated`; `uTestLogColumnsStated` walks the registry and pins every
answer against `fixtures/log-columns-stated.txt`. Required for every contest:
[A3](#state-your-log-columns-and-your-category-mode----logcolumns-and-defaultcategorymode).
A third has none either (issue 486, 2026-12-20): `ContestSpecificValues`, the
boxes Edit QSO's Contest Specific group shows (nil-safe
`ContestShowsSpecificValue`, nil = none), pinned by `uTestContestSpecificStated`
against `fixtures/contest-specific-stated.txt`:
[A3](#state-your-edit-qso-contest-specific-boxes----contestspecificvalues).

**The 3830scores report** (`Get3830Summary`, `Make3830Column`, design 8.2x):
the rows are your `UsesBand` bands, and the multiplier columns are what
`Get3830Summary` returns; the base gives one `Mults` column. What to write and
what the tests hold you to is in
[A3](#your-3830scores-report----get3830summary).

### `TStationContext` -- what a rule knows about the entrant

`Station` holds the RESOLVED station facts -- `MyCall`, `MyCountry`,
`MyContinent`, `MyZone` (in the contest's zone mode), `MyGrid`, `MyPower`,
`MyState` (the state SENT), `MyName`, `MyFDClass`, `MySection`, `MyPrec`,
`MyCheck`, `InHostState`, `MyCategoryMode`, `ContestName`, `PointOverrides` --
and services (nil-safe): `IsDomesticQTH`, `IsDomesticCountryCall`, `MyCQZone()`
(the CQ zone whatever the mode), `IsNewMultiplierAnywhere` (the sheet,
read-only). Filled by `uContestFactory.CurrentStation`. It carries no clock. A
field or service is added with the first contest that needs it.

### Adding a virtual

When a contest needs a rule no virtual expresses, add the virtual to
`TContestBase` with a base answer that is exactly what TR4W does today for
every other contest, ask it where the engine decides, pin it, and add its row
here in the same commit.

## B3. Where the truth lives

| question | answer |
|---|---|
| what a contest scores | its class's `ScoreQSO`, asked by `LOGSTUFF.CalculateQSOPoints` |
| its session | its traits (`FCONTEST.ApplyContestTraits`), the operator's statements, then its `DescribeSession` (`FCONTEST.ApplySessionDefaults`) |
| its final score | `FinalScore`, asked by `LOGEDIT.TotalScore` |
| its exchange | `LOGSTUFF.ProcessExchange` -> its `ParseReceivedExchange` |
| its names and ids | `uContestRegistry.ContestIdentity(h)` -- never nil, carries no station; ask it what a contest IS, never to score |
| what D7 did | the D7 tree at `C:\TR4W`; read it, never fix it |
| TR4QT | `C:\projects\tr4qt` -- useful for structure, not an authority on rules |

## B4. Which oracle sees what -- read this before believing a green run

(Cited elsewhere as "section 4".)

**The golden corpus is blind to scoring.** `/EXPORT` writes the points stored
in the log; changing a point value leaves `export-d12-corpus.sh` green.

| change | seen by |
|---|---|
| per-QSO scoring | `test-contest-factory.sh` over its 13 logs (rescored, diffed against frozen output); the contest matrix for every contest |
| Cabrillo/ADIF exchange columns | the golden corpus (13 logs) and your own export unit tests. **The matrix does not see them** (issue 477); its ADIF reaches the ADIF validator only |
| Cabrillo header | only `CLAIMED-SCORE:` in the corpus; the matrix's `totals` |
| exchange parsing and refusals | the matrix's `parse` section; your unit tests. **Whether a refusal's message reaches the screen: no gate** -- `docs/BENCH_QUEUE.md` |
| set-up, scoring, import, parse, totals of **every** contest | the contest matrix |
| whether any of it is RIGHT | **your unit tests, and nothing else** |

### The contest matrix

`tr4w.exe <cfg> /MATRIX <out> <id>` (`src/uContestMatrix.pas`), driven by
`tr4w/test/contest-matrix/`. For every contest `/MATRIXLIST` names, at four
stations (`us` K0AAA/KS, `us-host` for a contest with a host state, `ve`
VE3AAA/ON, `dx` DL1AAA), it records: `identity`; `setup` (every value set-up
writes); `scoring` of synthetic QSOs; `import` of the records the real ADIF
exporter wrote and of synthetic foreign-logger ones (the exporters' own text is
NOT in the record since issue 477: the ADIF goes to `<record>.adi`, read only by
the ADIF validator); `parse` of typed exchanges through `ParametersOkay`; `keys` (more QSOs and
exchanges, scored and parsed but not logged); `totals` after a rescore and reload; and
`initialexchange` with the matrix's OWN `MATRIX-TRMASTER.DTA`, never the
shipped one. The QSOs are stamped 12:xx UTC, so the run does not depend on the
time of day. Read `run-contest-matrix.sh`'s header for the exact table.

**It asserts "same as when frozen", never "correct".** It fails closed: no
contests captured, a record with no fresh run, a fresh run never frozen, or any
byte difference.

**Never re-freeze to clear a red run.** A record that moved is a finding: find
out why. Only a rule changed **on purpose** -- a sponsor's change, a defect
fixed deliberately -- justifies `freeze-contest-matrix.sh --reason "..."
NAME...`, for exactly the contests it reaches, with the reason and what moved
in the commit message. When a change is only a new `contest.class =` line,
diff the records excluding that line before believing it.

Headless runs cannot see one thing: TRMASTER is not loaded for `/MATRIX` and
`/EXPORT` (`docs/CONTEST_FACTORY_M11_PLAN.md` F17). The logged initial-exchange
history is fed by every log load since issue 267 (F18 closed); the matrix's
`initialexchange` section forgets it before its `none` and `trmaster` probes.

## B5. Ids, handles and names

(Cited elsewhere as "Step 3c" and "Step 5a".)

**The id is stored data.** It is what every SQLite log's `contest` row and
every `.cfg`'s `CONTEST =` line holds. `ContestIdRefusal` refuses an id that is
empty, blank-padded, not printable ASCII, a legacy contest's stored spelling,
a legacy alias, or another contest's id.

**A name that was ever written is never given to another contest.** To rename
an id, add the old one to `uContestNames.LEGACY_CONTEST_NAMES` (old name ->
the contest's CURRENT id) in the same commit. `TryContestFromName` is the one
resolver of a contest name; do not write another loop. `uTestContestNames`
pins that no alias equals a live id. The Cabrillo name is write-only (TR4W has
no Cabrillo import), so renaming it needs no alias; the ADIF id is matched by
import, so a renamed ADIF id keeps its old one in `FormerADIFContestIds`.

**A contest is a one-byte handle in memory** (`VC.TContestHandle`;
`NoContest` is 0). A legacy contest's handle is its legacy number; a by-id
contest is given one when the registry SEALS -- at the first question that
depends on which contests exist -- from `FirstByIdContestHandle` up in id
order. Every registration after the seal raises. The registry is the only
converter: `ContestHandleOf`, `LegacyContestOf`, `ContestLegacyNumber`,
`ContestId(h)`, `FindContestById`, `KnownContests`. Never index
`ContestTypeSA` by a handle.

**A by-id contest works on the multi-op network** (network protocol 2,
2026-10-27): stations agree on the contest by its ID STRING, announced in the
HELLO message, and never read the handle byte, which differs between builds
(`uNetHello`, `uNet.PeerRecordInOurContest`). Renaming the id therefore
breaks a mixed-version network until every station has the new build, as it
already moves the UDP `<contestnr>` (derived from the id by
`ContestBroadcastNumber`). Neither is written in a class; an id must be 48
printable-ASCII characters or fewer to fit the HELLO.

**A test-only contest** (the unit tests' fixture, `uContestTestFixture`)
registers by id from `tr4w/test/unit`, is named in the test `.lpr` only, and
`Lint-ContestUnitsLinked`, `uTestContestById` and the matrix refuse it in the
application.

## B6. The legacy contests (the frozen enum)

The contests that existed before 2026-10-17 are `ContestType` members with a
`ContestTypeSA` spelling in `VC.pas`. **No member may be added, removed,
reordered or renamed** (`Lint-FrozenContestNumbers`): a member's position is
the contest number in every `.TRW` record and multi-op packet. Changing an
existing legacy contest differs from adding one in three ways:

- its identity values are pinned in `uTestContestIdentityPin` (and its kinds
  in `uTestContestKindPin`). Change its one row by hand, deliberately; never
  regenerate a pin to clear a failure;
- many pin tables and exception lists are keyed by its member -- a contest
  that gains a rule joins the list in the same commit;
- engine code that still names it compares `LegacyContestOf(Contest) = MEMBER`
  and is counted by `Lint-ContestNameTests`. Moving such a rule into the class
  lowers that file's ceiling in the same commit.

## B7. Engine facts that surprise

- **`ModeType = (CW, Digital, Phone, Both, NoMode, FM)`.** `Phone` is SSB and
  AM, not FM; `Digital` is every data mode. A rule that must tell FT8 from RTTY
  reads `aQso.ExtMode` (`ExtendedModeType`; Nebraska's FT8/FT4 test). `Both`
  and `NoMode` are not modes a contact is made in -- score them 0.
- **`BandType` is not in frequency order**: the WARC bands (`Band30`, `Band17`,
  `Band12`) come after `Band10`. Test a band list with `in [...]`, never a range.
- **`LOGGRID.GetDistanceBetweenGrids` is not a sphere** and does not take a
  4-character square's centre. A contest whose rules measure between square
  centres calls the ONE sphere function, `uGridDistance.GridSphericalCosineKm`,
  with `DEFAULT_GRID_SPHERE_RADIUS_KM` (6371.4) or the radius its sponsor names,
  and pins the rules' published example (2026-12-14; never a second formula).
- **A DX key only switches the DX multiplier on; the sheet counts it per DXCC
  country.** `DXMultiplierKey` / `HasDXMultiplier` give one multiplier per
  country worked. A rule of "one multiplier for working any DX station"
  (Minnesota, 2027) is a DOMESTIC key the class writes (`MN_DX_MULTIPLIER_KEY`,
  listed in the in-state `.dom` so the remaining list crosses it off), not the
  DX kind (issue 196).
- **A band allowed in one mode only** (Vermont's 30/17/12 m, FT8/FT4 only) is
  `UsesBand` crediting the band plus `UsesBandInMode` refusing the other
  modes there (issue 269); `UsesBand` and `UsesMode` alone cannot say it.

## B8. Not built yet

(Cited elsewhere as "section 6".) TR4QT's `ContestBase` has these; TR4W adds
each when the responsibility actually moves, never in advance:

- `getSentExchangeFields` -- a structured description of the sent exchange
  (the received one is `GetReceivedExchangeFields`; `parseReceivedExchange`,
  `formatSentExchange`, `calculateTotalScore` and most of `getMultiplierValue`
  are built);
- `getCabrilloHeaders` -- only the contest-specific lines are the class's; the
  general `CATEGORY-*` header is PostUnit's;
- an order-agnostic exchange parser as a shared facility;
- the mode-credit seam, `UsesMode` (A3).

One validator fact worth knowing: **`FL` is a valid state but not an ARRL
section** (Florida is NFL/WCF/SFL) -- a state test for ARRL DX and NAQP, a
section test for Sweepstakes and Field Day.
