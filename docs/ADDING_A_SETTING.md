# Adding a setting

**Written 2026-09-14, because NY4I tried to add one and could not tell where it
went:** *"look at the various lists of commands you have, it would not be very
clear where to put the entries if I wanted to add a new command… Optimally
there would be one place (or maybe two for json and contest db cfg). This may
be a by product of the iterative refactoring."*

He is right on both counts. There are fifteen places a command name can appear,
and that IS an artifact of migrating 415 rows out of `CFGCA` one batch at a
time. **Most of them are not for new settings at all** — they exist to REMOVE a
command or to IMPORT an old file — but nothing said so, so all fifteen looked
like candidates.

This is the short answer, and then the long one.

---

## The short answer: TWO places, and the second is one line

```pascal
(* 1. uSettingsModel.pas -- the setting itself, in the group it belongs to *)
published
   property SpotAgeLimit: TSpotAgeLimit read FSpotAgeLimit write FSpotAgeLimit;
```

```pascal
(* 2. uSettingsDeclarations.pas -- so Preferences shows it *)
RegisterModelSetting('bandmap.spotAgeLimit', 'SPOT AGE LIMIT',
                     RS_BANDMAP_SPOTAGELIMIT);
```

**Which Preferences page shows it** is decided by one of three things:

- a designed control bound to its key (`FBindings.Bind` in `uPrefsForm.BuildBindings`);
- its key prefix, for the pages generated from a prefix (`contest.` lands on
  Contest, `advanced.` on Advanced; `appearance.layout.` generated a block on
  Appearance until 2026-11-21, when its last row, WINDOW SIZE, became a designed
  up/down box -- and WINDOW SIZE was retired the same day, plan stage e6);
- a line in `uPrefsForm.PrefsPlacements` that places the key on a page by name.

**There is no catch-all page any more.** "More settings" was removed by issue 235,
so a setting with none of the three does not appear in Preferences at all.
The placement table exists so a control can move without its stored key moving.
Never rename a key just to move its control: renaming one is a settings migration.
`uTestPrefsPlacement` checks every placed key.

**One registration per property, under its PRIMARY name.** A second name
(`AlsoKnownAs`) is resolved by the settings object whatever Preferences holds,
so registering it as well only adds a second row for the same value — QUICK
QSL CW MESSAGE had three until 2026-11-02, three rows for one value.
`uTestAllSettings.Test_NoTwoSettingsShareAProperty` fails it.

That is it. The command NAME is **derived from the property path** —
`BandMap.SpotAgeLimit` gives `BAND MAP SPOT AGE LIMIT` — so you do not write it
twice, and `CheckCommand` resolves it for a config file, the multi-op peer sync
and the log's own config table without being told.

**The bounds go in the TYPE, not in a list:**

```pascal
type TSpotAgeLimit = 1..120;     // what crMin/crMax used to be
```

**A side effect goes in the SETTER**, or in `uSettingsEffects` if it needs to
repaint or touch another subsystem. Never in a table of hook indices — that is
what `crP`/`crA` were, and a hand-typed index compiles when it is wrong.

---

## The third place, and it is a ratchet not a definition

`tr4w/test/unit/uTestSettingsModel.pas` freezes the entire command vocabulary
as a literal. **Your new name will fail that test**, deliberately: a derived
name that invents a command TR4W never had would start claiming a multi-op
peer's message, and the frozen list is what makes that visible.

Paste the actual list from the failure **after** checking your new name reads
like something an operator would type. Do not regenerate it blindly.

### And its help text, which is the tooltip (2026-11-02)

Every control Preferences binds shows the setting's help on hover, looked up
by the PRIMARY command name in `help_<code>.po` (`src/uCommandHelp.pas`).
**A new setting has none, so `uTestCommandHelp.TestEveryRegisteredSettingHasHelp`
fails** (the pin is ZERO since 2026-11-21: no list to add a name to) until its
English help is written. `i18n/help_en.po` is the master, not the ini: add the
entry there (`msgctxt "TC_HELP_<NAME>"`, the same sentence in `msgid` and
`msgstr`), then `python tools/i18n/help_add.py --apply` copies it into the other
21 `help_*.po`, and `mt_seed.py --catalog help --lang X` seeds each language
(`tools/i18n/README.md`, "Adding English help for a command that has none").
Never run `ini2po.py` on the real catalogues for this.

---

## When you ALSO need one of the optional four

| you need | when | where |
|---|---|---|
| `Alias('MY CALL', 'My.Call')` | the derived name is not the name TR4W has always used | `uSettingsModel.BuildCommandMap` |
| `RegisterSettingAllowedValues` | it accepts a fixed VOCABULARY (not a range) | `uCFG`'s initialization, or the subsystem that owns the vocabulary |
| `RegisterSettingValueCheck` | it needs a check a type cannot express (`MY COUNTRY` must be a CTY.DAT prefix) | same |
| `SHARED_WITH_PEERS` | the positions in a multi-op MUST agree about it | `uCFG` |

**`SHARED_WITH_PEERS` is the one that is genuinely a list and should probably
not be.** It is a statement about the multi-op protocol rather than about the
setting, which is why it is not an attribute today — but it is 45 hand-typed
names, and the new multi-station work is where that question gets answered
properly.

---

## The places that are NOT for a new setting

This is the actual source of the confusion. Every one of these exists to
withdraw a command or to read an old file:

| list | size | what it is really for |
|---|---:|---|
| `uCFG.RETIRED_COMMANDS` | 105 | **removing** a command: accepted so an old file does not error, then ignored |
| `uCFG.OWNED_BY_A_STORE` | 40 | a name the RADIO / KEYER / CLUSTER library owns, not the settings model |
| `uCFG.TryApplyCommandAction` | 4 | commands that DO something rather than set something |
| `uRadioConfigApply.MIGRATED_COMMANDS` | 233 | seeding the store from a legacy `tr4w.ini` |
| `uRadioConfigLegacyMap` | 111 | legacy key → store field |
| `ApplyJSONOwnedRadioKey` arms | 29 | the radio library's own per-slot keys |

**None of them is where a new setting goes.** If you find yourself adding a
name to one of these, you are either removing a feature or teaching the
importer an old spelling.

### And two of them are easy to get wrong in the same way

`RETIRED_COMMANDS` and `OWNED_BY_A_STORE` both **accept and ignore**, so a name
in the wrong one breaks nothing and lies in the log. On 2026-09-14 seven live
settings were sitting in `RETIRED_COMMANDS` — `HAMLIB DEBUG`, `TELNET DEBUG`,
`TCI DEBUG` and four others — so a config line for a setting that is in
Preferences was logged as *"is a withdrawn command"*.

**THE TEST FOR "IS IT REALLY RETIRED", from NY4I:** look the command up in the
ORIGINAL `CFGCA` array, which still exists in the D7 tree at `C:\TR4W`.

> `crAddress: nil` means it was already obsolete THERE.

Of the 93 names checked that way, 49 were `nil` (correctly retired), 41 had a
real target, and 3 had no row at all because they postdate D7.

---

## Where the VALUE ends up, which is the "one place or two" question

Two stores, and the setting does not choose — its GROUP does:

| | |
|---|---|
| `settings/tr4w.json` | the station's durable identity and preferences |
| the contest `.db` | what was true for THIS contest, at this point in time |

A group marked contest-scoped (`IsContestScoped`) is excluded from
`tr4w.json` by `TR4WSettings.ToJSON` and captured into the log's `config`
table by `uLogStore.CaptureConfiguration`. That is the whole mechanism: **you
put the property in the right group and the routing follows.**

**Where a window or a grid column was left is NOT a setting**, and does not
belong in either row of that table as a property. It is view state, kept per
user in its own sections of `settings/tr4w.json`, each a small RTL store
written through `uTR4WConfigFile` (the one writer):

| section | store | keyed by |
|---|---|---|
| `windows` | `uWindowLayoutStore` | window name -> rect + visible |
| `columns` | `uColumnWidthStore` | grid name -> column token -> width at 96 dpi (issue 234) |

A column token is language-neutral -- `ColumnCanonicalName` for a log column,
a fixed constant for any other grid -- never an index or a caption. A grid
keeps its widths through `uLCLFormHelpers.RestoreGridColumnWidths` /
`SaveGridColumnWidth` (or, for `TLogGrid`, its `LayoutName`); the save marks,
and `FlushColumnWidths` writes on the window's close, at exit and on the
5-second layout autosave.

**The main log grid is the one exception: its widths are PER CONTEST**
(NY4I, 2026-11-06), because which columns it shows depends on the contest.
They are `COLUMN WIDTH <token>` rows in the contest database's config table
(96 dpi, source `contest`), held in memory as
`uColumnWidthStore.ContestColumnWidths` -- the same class, a different
backing store. `TLogGrid.WidthsPerContest` selects it; the open's replay
(`uLogStore`, through `uCFG.CheckCommand`'s `COLUMN WIDTH` arm) fills it, the
close capture (`uLogStore.CaptureContestColumnWidths`) writes it back, and it
never reaches the `columns` section. A `COLUMN WIDTH` row is neither a setting
nor an action: the settings object owns no such name, so it must be routed
before the replay's "can this be rendered?" guard.

**A contest-scoped value is captured ONLY WHILE THE OPERATOR HAS STATED IT**
(2026-10-01, `docs/CONTEST_OWNERSHIP_DESIGN.md` §7.8).
`TR4WSettings.CommandIsStated` is the was-set flag, and you add nothing for
it: `TrySetByCommand` sets it, and every operator channel reaches a setting
by name. The one rule this puts on you is about where contest set-up writes:

- **Contest set-up (`FoundContest`, a default, a computed value) assigns the
  property directly**, as `Settings.Contest.X := ...`. It never goes through
  `TrySetByCommand`, because that would record the contest's own value as
  the operator's.
- **A value that reaches the setting by name but is not a statement about
  this contest** uses `TrySetUnstated`. The station's legacy bucket is the one
  case.

When nothing is stated, the log has no row and the contest decides.

### A station fact a contest may override (design 7.12, 2026-10-13)

Some station settings are a station default that one contest may change.
NY4I's example: *"I take my laptop to CQ zone 3 in Utah for a contest, so just
that contest is CQ zone 3."* These are the `TMySettings` properties in
`uSettingsModel.TStationFact`: MY STATE (and its alias MY QTH), MY SECTION,
MY ZONE (the CQ zone), MY ITU ZONE, MY GRID, MY NAME, MY FD CLASS, MY CHECK,
MY PREC, MY PARK, MY IOTA, MY POSTAL CODE, MY FOC NUMBER and MY LICENSE YEAR
(the year first licensed, which the contests that exchange it send; issue 298 --
it was MY ZONE until then). That is every field the New Contest dialog can ask
for, plus MY ITU ZONE.

**MY PARK is the exception: it has no station default** (issue 512). Only a
contest's log states it, and only a contest that has parks uses it.

- **The published property is the station's value.** Preferences edits it
  and `settings/tr4w.json` stores it. A contest never writes it.
- **The contest's value is an override held beside it**
  (`TMySettings.SetContestOverride`, not published, so never streamed).
  The three contest channels set it through `uCFG.ApplyContestStatement`:
  the contest `.cfg`, the New Contest queue, and the log's own rows on
  reopen. It is stored in the log as a `contest` row. It is cleared with
  `ClearContestCFGCommands`.
- **A reader that serves the contest reads `Settings.My.Resolved<X>`** --
  the override if stated, else the station's value. This covers the sent
  exchange, `TStationContext` (`uContestFactory.CurrentStation`), Cabrillo,
  ADIF, the CW macros, cluster tokens, the readiness check and the legacy
  scoring arms. Only the station's own editors read the plain property.

**To make another station setting overridable:** add a `TStationFact`
member, its name in `STATION_FACT_PROPERTY`, an arm in
`TMySettings.StationValue`, and a `Resolved<X>` property. Then repoint every
reader that serves the contest. `uTestStationFactOverrides` fails if a
member names a property that is not published.

`tr4w.ini` is **the converter's input and nothing else**: startup has not read
it since 2026-09-19 (NY4I -- `ReadInConfigFile(cfgINI)` removed, and `cfgINI`
removed from `TCFGType` with it, so there is no longer a value to pass in).
The contest `.cfg` is an **import format, read once and converted**.
Converting either is `tr4wconvert`'s job, not TR4W's (NY4I, 2026-09-12).
Do not add anything for them -- and do not add a startup check that an ini
still exists: one was written and withdrawn the same day, because an
in-program prompt about conversion gets in the way. **SETUP** tells the
operator to run the conversion once.

---

## Removing a setting

1. Delete the property and its registration -- and its `Alias(...)` row, its
   caption resourcestring, its Preferences placement (`TPrefsForm` `Place`
   row), and the whole group if it was a group of one (field, property,
   `Create` **and** `Free`).
2. Add the command name to `RETIRED_COMMANDS` — otherwise an operator whose
   file still names it gets a **modal** *"invalid statement in config file"*,
   once per stale line. That is the only reason the list exists. Take it out
   of `uRadioConfigApply.MIGRATED_COMMANDS` too: seeding a retired name from
   an old ini puts a value in the bucket that nothing applies.
3. Update the frozen vocabulary literal, the `names.Count` ratchet and the
   `RetiredCommandCount` floor (`uTestSettingsModel`), and pin that a
   `tr4w.json` still carrying the old member loads
   (`uTestSettingsFreshInstall`). No loader change is needed: the
   de-streamer skips a member no property carries, and the next save drops it.
4. Translations: mark the caption obsolete (`#~`) in the 21
   `i18n/tr4w_*.po`, never delete it and never run `pas2po`. Build, then
   `python tools/i18n/po_prune.py --rsj-dir build-out/app-x86_64-win64`:
   read the dry run, because it lists EVERY string that has left the
   program, not only yours, and then `--apply` (issue 144). Then
   drop it from `tr4w/languages/tr4w_laz.pot`. Help:
   `python tools/i18n/help_add.py --remove "<COMMAND>"` (dry run first).
5. Regenerate `SETTINGS_INVENTORY.md`.

The worked example is COUNTRY INFORMATION FILE and SHOW ALL SERIAL PORTS
(2026-11-21): neither had a reader here or in D7.

A name with NO property -- one whose feature went earlier but whose name
stayed in `MIGRATED_COMMANDS` -- skips steps 1 and 3 except the
`RetiredCommandCount` floor. The six parallel-port names (LPT1/2/3 BASE
ADDRESS, RELAY CONTROL PORT, STEREO CONTROL PORT, USE CONTROL PORT; NY4I,
2026-11-21) are that case: until they joined `RETIRED_COMMANDS`, no arm of
`CheckCommand` accepted them, so an old file naming one raised the modal.
Their orphaned captions, including the deleted Preferences controls'
`tprefsform.*` entries, went `#~` the same way.

## Moving a setting from the settings object into a store

The feature stays; only its home changes -- so the name goes to
`OWNED_BY_A_STORE`, **not** `RETIRED_COMMANDS` (the log line must not call it
withdrawn). The worked example is **FREQUENCY POLL RATE**, which moved from
`Settings.Operating.FrequencyPollRate` to each radio definition,
`TRadioDefinition.FrequencyPollRate` (issue 235 step 3, NY4I, 2026-11-06):

1. **The new field everywhere the store copies a value**: `Create` (the old
   default), `Assign`, `SameAs` (which is also what `TAppliedRadioSnapshot`
   compares -- miss it and Save never reaches a live radio), the JSON read and
   write, the ini read and write, the legacy `[Radio]` importer.
2. **The old value must survive the move.** The settings section's old member
   is skipped by the de-streamer and dropped by the next save, and startup can
   save the section (`CollapseLegacySettingHomes`) before the store is read --
   so `TR4WSettings.FromJSON` captures it as it goes past
   (`FormerFrequencyPollRate`, the `CarryFormerBackupFileName` pattern). The
   store remembers which entries had no value of their own
   (`SeedUnstatedFrequencyPollRates`), and startup seeds them from that capture,
   then the legacy bucket, then the default
   (`ResolveFormerFrequencyPollRate`, pure and pinned), and saves once **only
   when something changed** -- a default needs no write, which keeps `/EXPORT`
   from touching the corpus fixture. Until the seed has run, the store's
   writer leaves an unstated entry's member OUT: something else (the Cabrillo
   header store, the external logger seed) can save the file first, and
   writing the default would make the entry look as though it had chosen it.
3. **Delete the property, its alias, its registration and its placement row**;
   keep its `RS_` caption if the new editor shows it, so the catalogues'
   translations still reach a screen. Lower the frozen vocabulary and its
   count, raise the `StoreOwnedCommandCount` floor.
4. **What a `.cfg` line does after the move:** accepted, logged, not applied.
   A station-wide line has no right entry to land on; the one-time seed is the
   only carrier of an old value.
