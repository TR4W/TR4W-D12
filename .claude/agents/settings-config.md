---
name: settings-config
description: Settings and configuration — the uSettingsModel published-property model, JSON storage, the config command vocabulary, the read-once ini and contest .cfg import paths, and the settings UI binding. Use for adding or changing a setting, config file parsing, defaults, or anything about tr4w.json / tr4w.ini / a contest .cfg.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own where a setting lives and how it gets there.

## Your files

| | |
|---|---|
| **the destination** — `TPersistent` classes with published properties, streamed by `fpjsonrtti` | `tr4w/src/uSettingsModel.pas` |
| registration, binding, effects, captions, conversion | `uSettingsRegistry.pas`, `uSettingsModelBinding.pas`, `uSettingsEffects.pas`, `uSettingsCaptions.pas`, `uSettingsConvert.pas`, `uSettingsDeclarations.pas` |
| the JSON store (**not legacy, despite the name**) | `uSettingsLegacy.pas` — `TStoredSetting` writes `settings/tr4w.json`; the radio, keyer, cluster and profile libraries live there |
| command vocabulary + `CheckCommand` | `tr4w/src/uCFG.pas` |
| config file parsing | `tr4w/src/trdos/CfgCmd.pas`, `LogCfg.pas` |
| docs | **`docs/ADDING_A_SETTING.md`**, `tr4w/docs/SETTINGS_INVENTORY.md`, `docs/CFG_ARRAY_ELIMINATION.md` |

## Adding a setting is TWO places

A published property, and one `RegisterModelSetting` line. That doc exists
because NY4I tried to add one and could not tell where it went — **most of the
fifteen lists a command name can appear in exist to REMOVE a command or to IMPORT
an old file.**

## A bound control's tooltip is its command's help (2026-11-02)

`TSettingBindings.Bind` (`ui/lcl/uSettingsBinding.pas` -- NOT
`uSettingsModelBinding`, which only registers) sets `Hint`/`ShowHint` from
`uCommandHelp.TCommandHelp.Describe(setting.LegacyCommand)`: `help\help_<code>.po`
for `ActiveUILanguage`, over `help\help_en.po`, keyed by msgctxt
`TC_HELP_<slug>` (`CommandHelpKey` = `ini2po.key_for`). The form owns the
`TCommandHelp`; the bindings do not. **The name the setting is REGISTERED under,
no alias resolution** -- always the primary name, and a second name's old help
can describe what the name used to mean (`BACKUP LOG FILE NAME`). **Register
the PRIMARY name only, once per property** (2026-11-02): QUICK QSL CW MESSAGE
had three registrations over `Messages.QuickQslCw1` (two by second names), so
Preferences showed three rows for one value. They went; the parser still resolves every name.
`uTestAllSettings.Test_NoTwoSettingsShareAProperty` fails a second
registration of any property. Hand-wired controls get the same hint
from `AddHandWiredToSearchIndex` via `uSettingsBinding.ApplyCommandHelpHint`. The
tooltip of a text over `HELP_HINT_MAX_CHARS` ends at a sentence and says to press F1, which
shows it all (issue 568, `uSettingHelpForm`). The help text comes only from `help_*.po`; the `commands_help_*.ini` files were removed 2026-12-19.
**The help is SEARCHED too (issue 396, 2026-12-02):** the Preferences
search box scores with `uPrefsSearch.TPrefsQuestion` (pure, no LCL) -- the
old all-words pass first (its hits always rank on top), then a question pass:
filler words dropped, a row qualifies when MORE THAN HALF of the remaining
words match the caption, command or help text (help at a word start only,
ranked below a name match), with a short related-word list. The word lists are
English constants plus two `uAppStrings` resourcestrings a translation adds to.
`uTestPrefsSearch` ranks the REAL registry and `help_en.po`, so a help text
rewrite can move a pinned answer. **ONE RANKER (2026-12-19):**
`uPrefsSearch.TPrefsSearchIndex` folds each row once at `Add` and orders at
`Rank` -- score, then both names hold the words, then more name words starting
with one, then the shorter caption, then ordinal; RunSearch and the tests call
it, nobody sorts by hand (uHowDoI keeps menu order on equal scores, untouched).
**`Test_EverySettingIsFoundByItsOwnWords` walks EVERY registered setting**: rank
1 by its caption and by its command, top 12 by some own significant word, found
by every one, top 40 by every caption word (stop list and a shrink-only
exception list in the test; a stale exception fails). A new setting whose
caption is too generic fails there. **`SearchFold` is the one case/accent fold**
(both sides; tables for Latin-1, Latin Extended-A, Greek, Cyrillic, then
`UnicodeUpperCase` only for what the tables miss, so a locale never sees ASCII);
typographic separators become spaces; a CJK word matches help as a substring. Keys and menu commands are NOT searched by
this box, on purpose: Help -> How do I...? (`uHowDoI`, `uHowDoIForm`, stage 4)
searches them with the same `TPrefsQuestion`. Related-word groups are only
SPEED/WPM/FASTER/SLOWER and CW/CODE; add one only with the test that needs it.
`uTestCommandHelp` pins ZERO registered commands without English help (the
KNOWN_HELP_GAPS list is gone, 2026-11-21) -- so a new setting fails there until
its entry is written in `i18n/help_en.po` and propagated with
`tools/i18n/help_add.py`. `ini2po.py --todo --write-doc` writes `docs/HELP_TEXT_GAPS.md` from
`settings_inventory.collect()` (no CFGCA). A dev tree has no `target\help\`, so
a dev run shows no tooltips.

## `CFGCA` IS GONE — do not reason from it

Deleted 2026-09-14 with `CFGRecord`, `CommandsArraySize` and all four positional
side tables. It held 415 rows. Every field it carried restates something the
compiler already knows:

| the row's field | where it went |
|---|---|
| `crCommand` | **derived from the property path** — `BandMap.AllBands` → `BAND MAP ALL BANDS` |
| `crAddress`, `crType` | the property itself |
| `crMin`/`crMax` | a **subrange type**, read back out of RTTI |
| `crP` (a redraw index) | **the property's setter**, plus `uSettingsEffects` |
| `crJ` | a parameter on `RegisterModelSetting` |
| `crS` | nothing |

**`crP` is the one to understand**, because it is why setters exist. NY4I: *"a
property setter can do the side effect, which is better than a hook index."* A
hand-typed index compiles when wrong — `EXTERNAL LOGGER ENABLED` carried the
WSJT-X hook — and only fired when `CheckCommand` applied a row, so a config file
repainted the band map and a menu toggle did not.

**The `crS` statuses are over.** NY4I: *"csOwned, csjson, csnew were all migratory
steps. Those concepts have no meaning any longer."* **`csRem` is gone entirely**
— a withdrawn command is a NAME in `uCFG.RETIRED_COMMANDS`: accepted, logged once,
ignored. That list exists because `LogCfg` shows a **modal** box for refused
lines (one per file since issue 444, listing the first few), so an old file
naming a withdrawn feature would otherwise tell an operator their working
configuration is invalid.

**A commented-out row and a `csRem` row were never the same set** — a test pins
that in both directions.

## Where things actually live

- **The stores are JSON** — radios, keyers, profiles, window layout, UDP — in
  `settings/tr4w.json`.
- **Grid column widths are a store too, not a setting** (issue 234,
  2026-11-06): the `columns` section, `uColumnWidthStore`, grid name -> column
  token -> width at 96 dpi, PER USER (NY4I). Saved through
  `uTR4WConfigFile.SaveColumnWidths` (entry-level merge through `SaveConfig`,
  so unknown grids and tokens survive and `/EXPORT` writes nothing).
  **EXCEPT THE MAIN LOG, WHICH IS PER CONTEST** (NY4I, 2026-11-06): its widths
  are the `COLUMN WIDTH <token>` rows of the contest database's config table
  (96 dpi), held in `uColumnWidthStore.ContestColumnWidths`, filled by the
  `uCFG` arm (the open's replay or a `.cfg` import), written back by
  `uLogStore.CaptureContestColumnWidths` at the close.
  `ColumnWidthOverride` is gone. **A `COLUMN WIDTH` row is not a setting the
  model owns**, so the replay routes it before its renderable guard -- that
  guard refused every such row as "an action" until 2026-11-06.
- **`tr4w.ini` STORES NOTHING, AND STARTUP DOES NOT READ IT** (2026-09-19).
  On NY4I's station it is 67 bytes of sentinel text. It is the **converter's
  input** -- plain `tr4wconvert`, which reads it BY DEFAULT -- and nothing else:
  `ReadInConfigFile(cfgINI)` is gone and `cfgINI` is no longer a member of
  `TCFGType`, so there is no value left to pass in. The contest `.cfg` is
  still a **read-once-and-convert import format**.
- **THE CONVERTER REPORTS AND THEN ASKS, IN ONE RUN** (NY4I, 2026-09-20:
  *"i think it would be cleaner to have the user run it once, they ask them
  if they want to apply the changes."*). The answer **defaults to No and the
  prompt says so in words**; Enter and anything unrecognised leave the file
  alone. `--apply` still writes without asking and is the scripted path;
  `--report-only` is the old look-first behaviour by name. **It only asks
  when stdin is a terminal** — piped or redirected it reports, says why it
  did not ask, and writes nothing, so no script can hang on it. Declining
  exits **0**: it ran, the operator said no.
- **IT READS THE ini BY DEFAULT AND IT CREATES THE SETTINGS FILE** (2026-09-20).
  NY4I: *"the only reason tr4wconvert exists is to convert an ini file to json
  so I am not sure why you not always read the ini"*, and *"the only reason
  tr4wconvert should run is if the tr4w.json does not exist"*. So: no flag
  reads `tr4w.ini` from the directory of the settings file in use; `--ini` is
  **DEPRECATED but still works** (the installer message and scripts name it);
  `--no-ini` reads none. **An absent settings file is the PRIMARY path, not an
  error** — it is created from the model's defaults plus the ini, which is why
  the installer no longer has to say "start TR4W and close it again".
  `CollectLegacyValues` skips the JSON bucket read when the file is not there.
- **THE SETTINGS PATH IS `uAppPaths`, NOT A COPY OF IT.** Order: `--settings`,
  then a `settings\` folder beside the binary (a D7-style portable/target
  layout, NY4I 2026-09-20), then `SettingsFilePath('tr4w.json')`. The header
  says which one it chose and why, and whether it will CREATE or UPDATE it — a
  converter writing a file the program does not read fails silently.
- **DO NOT ADD AN IN-PROGRAM DETECTOR FOR A LEFTOVER ini.** One was written
  and withdrawn the same day -- NY4I: *"it frankly kept getting in the way
  and causing confusion"*. Telling the operator to run the conversion once
  belongs to **SETUP**. `ReportConfigurationSources` still names the file
  present or absent; that is one information line in a log, not a prompt.
- **The contest `.cfg` is deliberately exempt** from JSON: its parameters go to
  the **contest SQLite database**.
- **The five Cabrillo categories (ASSISTED, BAND, MODE, OPERATOR, POWER) are
  `Settings.Contest.Category*` and nothing else** (Q61, 2026-10-17; 7.6 for
  POWER). Their home is the log's `config` statement row; the summary window
  (Tools > Edit Cabrillo Summary, the contest-parameter path) writes them
  through **`uCFG.ApplyContestEdit`** plus
  `uLogStore.LogStoreRecordContestStatement`, and the Cabrillo header reads
  them through `uCbrSum.CabrilloTagText`. A `_CATEGORY-*` key for these five
  in `tr4w.json`'s Cabrillo header store is inert. **`ApplyContestEdit` writes
  nothing to `tr4w.json`** (NY4I, 2026-11-15: a contest-parameter edit is that
  contest's only); `SetCFGCommandValue`, used there until then, also dropped a
  copy in the `commands/contest` bucket. Other `SetCFGCommandValue` callers
  still do (Q-M2a). The window's free-text header fields still go to the
  STATION's Cabrillo header store in `tr4w.json` -- open, see below.
  **CATEGORY-OVERLAY (2026-11-19) and CATEGORY-STATION (2026-11-20) are
  contest-scoped strings by the same route** (`Settings.Contest.CategoryOverlay`
  / `CategoryStation`). The overlay's old `_CATEGORY-OVERLAY` is inert; the
  station's old `_CATEGORY-STATION` is still READ as the station default when
  the setting holds none and nothing stated it
  (`uCbrSum.StationCategoryInForce`), and nothing writes it any more.
  CATEGORY-STATION is NOT on the peer-shared list (`CommandIsSharedWithPeers`)
  although the overlay is -- NY4I to rule.
- **Credentials live in the OS vault**, not in settings. **And not in the
  contest log, and not in a log line** (2026-10-29). A `TSecretText`
  property is the mark; `TR4WSettings.CommandIsSecret` is the question. The
  contest `.db`'s `config` table held HAMSCORE PASSWORD and SERVER PASSWORD
  in the clear (`'station'` rows) because `uLogStore.CaptureConfiguration`
  walked every station command and never asked. Now: the walk skips a secret
  first, `uLogContestStatements.DeleteStoredSecrets` deletes any left by an
  older build at the next capture (by NAME, because `LoadContestConfig`
  returns only `'contest'` rows), and `KeepOnlyStatements` sets a secret row
  aside in either era and hands back its name only, so an old log's stale
  password never overwrites the vault's on open. `TR4WSettings.ValueForLog`
  masks a secret's value as `(secret, N characters)` for log lines
  (`uCFG.SetCFGCommandValue`, `CheckCommand`'s refusal) and the
  `tr4wconvert` report. **A new sink of setting values — a file, the wire, a
  log line — must ask `CommandIsSecret`.** A SQLite DELETE does not
  overwrite the page, so a cleaned old log can still hold the bytes until
  they are reused (no `secure_delete`).
- **THE VAULT EXISTS ON ALL THREE PLATFORMS (2026-10-31)**, behind one
  interface, `uKeychain`: `uKeychainWindows` (Credential Manager),
  `uKeychainMac` (Security.framework SecItem, the LOGIN keychain -- never the
  data-protection keychain, which needs an entitlement the Developer ID
  signing does not have) and `uKeychainLinux` (libsecret, **dlopen'd lazily**
  on the first secret operation; the library names are its const block and
  nowhere else). All three are listed in `tr4w.lpr` and each is an empty unit
  off its own platform; **none is in the unit-test program**, which installs
  the in-memory vault so a test never touches a real one. Every backend keys
  `TR4W/v1` + the setting path **upper-cased** (Windows folds case itself, the
  other two fold it on the way in). **`ksLocked` is its own status**, so a
  locked keychain or a dismissed unlock prompt is logged as "locked", not
  "unavailable"; neither writes anything weaker. **`SetKeychainNotice` had no
  caller until this date** -- every vault report went nowhere; `uProgramMain`
  now sends them to `TR4WDebugLog.Keychain` at Warn (its own level, because
  the first secret is read before DEBUG LOG LEVEL is applied). Real-run
  checks: `docs/BENCH_QUEUE.md`. **A SECRET THIS SESSION COULD NOT READ IS
  NOT DELETED BY AN EMPTY SAVE (fixed 2026-11-01, NY4I approved).** A vault
  locked at startup (Mint autologin) left the property empty, and the next
  save's `StoreSecret(name, '')` deleted the stored key and wrote no
  `<Name>Ref`. Now `uKeychain` remembers, by UPPER-CASED name, every
  `FetchSecret` that failed with anything but `ksNotFound`; an empty
  `StoreSecret` for such a name leaves the entry alone, reports it, and
  answers **True** so the caller keeps writing the Ref (the radio store finds
  a password ONLY through its Ref). A successful or not-found read, a
  successful non-empty store, `ForgetSecret` (always deletes) or a new
  backend clears the mark. No call site changed. **Cost, deliberate:** an
  operator who clears such a field in the same session keeps the old entry;
  the notice says so. **Does NOT cover a backend that reports a locked read
  as `ksNotFound`** -- the Linux dismissed-prompt case is unmeasured (bench
  queue). The remembered list is main-thread only and unlocked; every caller
  is the settings load/save or the radio store. Pinned in `uTestKeychain`
  (`TReadLockedKeychain`, shared with `uTestRadioConfigStore`).
- **A SECRET THE OPERATOR NEVER SET DOES NOT GO NEAR THE VAULT (issue 392,
  2026-12-02).** The four settings secrets are `Server.Password` (built-in
  `TR4WSERVER`), `Server.TailcatAddress`, `Hamscore.Password` and
  `ExternalLogger.ApiKey` (all `''`). `ProtectSecretsInDocument` skips one
  that is empty or its built-in value (captured in the constructor,
  `FSecretDefaults`) **unless an entry of ours may exist** (`FSecretsInVault`:
  a `<Name>Ref` was loaded, or this object stored it). Empty with an entry ->
  `StoreSecret(name, '')` as before (removed, or kept with its Ref after a
  failed read). The built-in value over an entry -> STORED, so a password
  changed back to the default cannot come back as the old one. A REFUSED
  store over an entry of ours still writes the Ref (as
  `AddProtectedPassword`'s `aKeepReference`): after one Linux keyring timeout
  every write of the session fails, and a dropped Ref would orphan the entry.
  **`UnprotectSecretsAfterLoad` reads the vault ONLY for a `<Name>Ref` the file
  carries** (a non-empty plaintext member is still the legacy upgrade).
  It used to read whenever the property was EMPTY, which (a) read every
  never-stored secret at each start -- the Mac "holds no such secret" warning
  -- and (b) never read `Server.Password` (never empty), so a changed server
  password came back as `TR4WSERVER` and the next save overwrote the vault.
  Pinned by `uTestSecretDefaults` (counting vault: zero calls on a fresh save
  and a Ref-less load). **The library stores follow the same rule (2026-12-02):**
  `uKeychainJSON.AddProtectedPassword` (radios, clusters, logger definitions)
  skips an empty password unless `uKeychain.SecretMayBeStored(name)` -- a
  session-wide, upper-cased set: marked by `ReadProtectedPassword` for every
  Ref it loads (before the read, whatever it answers), by a successful
  non-empty store or a successful read; cleared by a delete the vault answered
  (ok or not-found) or `ForgetSecret`; emptied by a new backend. So a CLEARED
  password is still removed and an ALWAYS-EMPTY one asks nothing. The logger
  already gated on `ApiKeyProtected`/`PasswordProtected`. Pinned in
  `uTestRadioConfigStore` (`Test_AnEmptyLibraryPasswordAsksTheVaultNothing`,
  `Test_ACleared*`). Left alone: `DeleteRadio`/`DeleteCluster` still call
  `ForgetSecret` unconditionally (operator action). **Linux time limits:** a
  remove gets `KEYCHAIN_DELETE_TIME_LIMIT_MS` (10 s), a store or read
  `KEYCHAIN_CALL_TIME_LIMIT_MS` (30 s), chosen by the pure
  `uKeychain.KeychainTimeLimitMs`; the one "do not ask again" latch is shared.
  **A keyring timeout reaches the LOG only** (`KeychainNoticeToLog`, Warn);
  nothing on screen says it.
- **ONE HOME FOR THE LOG LEVEL: `Settings.Log.DebugLevel`** (default DEBUG,
  NY4I 2026-09-14). The radio store's `logging.level` is written only when an
  operator CHOSE a level; absent or `''` means **no opinion**, and
  `ApplyLoggingSettings` then leaves the setting alone. It used to default to
  INFO and overwrite the setting at every start, so fresh installs ran and
  saved INFO. `uTR4WConfigFile.StartupLogLevel` resolves the same precedence
  (store level, then `settings.Log.DebugLevel`, then the constructor) so the
  earliest log lines agree. A store default for a setting the settings object
  owns is a second home — do not add one.
- **An unset character setting is `#0` in the program and `""` everywhere
  else** — in the JSON (stream hooks in `TR4WSettings.ToJSON`/`FromJSON`; the
  old `"\u0000"` still reads as `#0`) and from `TryGetByCommand`. Empty is a
  legal VALUE only for a char setting whose registered value check accepts it
  (`COMPUTER ID`); a char setting with no check still refuses `''`.
- **An unknown member in the `settings` section is ignored by the
  de-streamer** — it walks the object's properties and looks each up in the
  JSON — so deleting a property (or a whole group, as `Mp3` was) needs no
  loader change; pin it with a test that loads the old shape anyway.
- **Every group `TR4WSettings.Create` builds must be freed in `Destroy`.** The
  two lists are kept in step by hand and drifted (eleven groups leaked, one
  created twice); `uTestSettingsFreshInstall` measures the heap across builds.

## Every CATEGORY-* may be blank: the `*UNSET` member (2026-10-29)

NY4I: none of the Cabrillo CATEGORY-* fields is required. Each of the six
category enums (`tCategoryAssisted` ... `tCategoryTransmitter`) ends in an
`*UNSET` member (`caUNSET`, `cbUNSET`, `cmUNSET`, `coUNSET`, `cpUNSET`,
`ctUNSET`; not `caNONE`, which is `TCloseAction`'s) whose spelling is `''`.
**It is LAST on purpose**: the constructor leaves each category at ordinal 0,
the default every contest exports, so a first member would blank every
contest. The value is stored by SPELLING (log rows, a peer), never by
ordinal. `TrySetByCommand(cmd, '')` selects it, `TryGetByCommand` answers `''`,
and `Lint-SpellingTables` accepts a blank in exactly these six tables at the
LAST ordinal only (`$blankLastIsUnset`). **`CategoryChoiceIndex('')` now
answers the UNSET index, not -1**, so a window must not ask it for a row with
nothing selected (the summary form checks the item index first). Every power
rule scores `cpUNSET` as HIGH (each `case` has an `else`).

## A former name whose VALUE meant something else (2026-10-25)

`BACKUP LOG FILE NAME` named a FILE; it is now the second name
(`AlsoKnownAs`) of `BACKUP DESTINATION` (`Log.BackupDestination`), a FOLDER.
The value alone cannot say which it is, so the translation is keyed by the
NAME it arrived under: `RegisterCommandValueSpelling(aCommand, ...)`, applied
in `AssignByCommand` before the path's own `RegisterSettingValueSpelling`.
That one hook covers the `.cfg`, the legacy bucket, `tr4wconvert`, the ini
seed and an older peer. The settings FILE's old member (`Log.BackupFileName`,
which no property carries) is converted after de-streaming by
`TR4WSettings.CarryFormerBackupFileName`, only when `BackupDestination` is
absent; the next save drops it. Pinned by `uTestBackupCopier`'s setting suite.
Use the same pair for the next rename that changes a value's meaning.

**`MMTTY ENGINE` -> `DIGITAL PROGRAM PATH` (issue 460 stage 5, 2026-12-13)** is
the plain rename (same meaning, a path): `Mmtty.Engine` and the whole
`TMmttySettings` group went; `Digital.ProgramPath` is the property,
`AlsoKnownAs('MMTTY ENGINE', ...)` keeps the old name, and
`TR4WSettings.CarryFormerMmttyEngine` reads the old JSON member after
de-streaming only when `ProgramPath` is empty (never written back). Still
hand-wired on Preferences > MMTTY (`edtMMTTYEngine`, caption "Digital
program:"), under the PRIMARY name. The launch is `uDigitalProgramLaunch`
(one launcher) over the pure `uDigitalProgram` (arguments per engine).

## A .cfg's function-key memory lines are skipped, and refusals are ONE box (issue 444, 2026-12-08)

`logcfg.EnmuCFGFile` asks `LogCW.IsMessageMemoryName` (the ONE recogniser;
`uMessageImport.CollectMessageImport` asks `TryParseMessageMemoryName`, the same
code) and counts and skips a memory line before `NoteCommandFromContestCFG`.
A line `CheckCommand` refuses is collected (`NoteConfigUnknownLine`), and
`ReadInConfigFile` shows ONE `showwarning` for the file
(`ConfigUnknownLinesReportText`: count, first `CONFIG_UNKNOWN_LINES_SHOWN`,
"and N more"). The memory count becomes one Info line and a pending notice,
`TakeConfigLoadNotice`, which startup must show once the main window exists
(a notice written before `CreateMainWindow` is lost) -- **not wired in
`uProgramMain` as of this date**. Pinned by
`uTestCfgMemoryLines`.

## Nothing touches `Settings` before `LoadSettingsForStartup`

**The New Contest dialog runs BEFORE the settings object is loaded**
(`ShowNewContest`, then `LoadSettingsForStartup` far below it in `uProgramMain`).
So anything the dialog assigns is overwritten by the load, and anything it
SAVES writes the constructor defaults over the whole `settings` section —
`SaveSettings` replaces the section from the object.

Both happened. `SaveNewContest` applied `MY CALL` / the row commands / `CONTEST`
at dialog time and saved `MainCallsign` from an unloaded object. The result was
"No callsign specified!!" on every new contest on every platform, station
settings reset to defaults, no `FoundContest` for the new contest (token effects
were not subscribed yet), and the dialog's provenance erased by
`ReadInConfigFile(cfgCFG)`'s tracker reset.

**The dialog now QUEUES (`uNewContestCommands`), and `uProgramMain` applies the
queue right after `ReadInConfigFile(cfgCFG)`** — where D7 read the `.cfg` the
dialog wrote, so the contest's values beat the station's (the club-call case).
`MainCallsign` is saved there first, before any contest value, so the station
file never receives the contest's values. `uTestNewContestCommands` pins it with
a first-run, a fresh and a configured station.

**The rule for any future pre-load code:** read the file if you must, never
assign `Settings` and never call `SaveSettings` (the second half is enforced
since 2026-11-16: `SaveSettings` refuses an object still
`AwaitingStartupLoad`, see the exit-save section). Known leftover:
`uNewContest.PrepareForm` pre-fills the callsign from `Settings.My.MainCallsign`,
which is always empty at that point, so the pre-fill never fires. The one
deliberate exception is the early `DEBUG LOG LEVEL` assignment in `uProgramMain`
(before the logger exists): it takes its value from `StartupLogLevel`, which
reads the same file the load does, and saves nothing.

## Lints that gate you

`Lint-ConfigArrays` (**inverted — every ceiling is 0; any occurrence fails
anywhere in the tree**; the forbidden shape is a const table holding the ADDRESS
of a global), `Lint-ConfigOwnership`, `Lint-OneConfigWriter`, `Lint-IniUsage`,
`Lint-SettingsMigration`, `Lint-SpellingTables`.

Regenerate the inventory with `tools/settings_inventory.py` then
`tools/settings_inventory_doc.py`. **KEEP THE NOTES COLUMN** — the rest of the
table reproduces, NY4I's notes do not. The doc generator now reads the existing
file and carries each note forward by command (a note whose row has gone is
listed, never dropped). If the generator and the program disagree, **the
generator is wrong** — and it now checks that itself against the frozen
vocabulary in `uTestSettingsModel` and refuses to write on a mismatch.

## The legacy `commands` bucket is no longer a second home (2026-09-19)

**A command the settings object owns is persisted to the `settings` section and
NOWHERE ELSE.** `ApplyAndStoreCommand` routes an owned, non-contest-scoped
command to the property and `SaveSettings`, so Preferences and a peer change
take one path; `ApplyPeerCommand`'s duplicate arm was deleted rather than kept
in step. `ApplyStoredCommands` skips an owned name, and `ApplyStoredCommand`
(one named command out of the bucket) is **gone with its only caller**.

**The bucket is consumed, not chosen between.** `LoadSettingsForStartup`
imports it onto the properties and THEN de-streams the `settings` section over
the top — `FromJSON` leaves an absent property alone, so the section wins where
it has a value and the old value fills the gap. `CollapseLegacySettingHomes`
then deletes what was consumed and writes both halves in one save. Nothing an
operator had can be lost, which matters: **231 of the 247 names the importer
seeds are settings-owned**, and NY4I's file had 229 bucket entries against a
`settings` section holding one group.

**`ImportLegacyCommands` FLATTENS now.** It used `FindPath`, and the real file
nests by category (`commands/other/MY GRID`), so it had been importing nothing
at all on every station in the field. `FlattenLegacyCommands` is the one
implementation; `StoredLegacyCommand` and `StartupMainCallsign` use it too.

### THE IMPORT IS A CONVERSION, AND `/EXPORT` DOES NOT CONVERT

`LoadSettingsForStartup(..., aImportLegacy)` — **False under `tSilentExport`**.
The first version of this change imported unconditionally and **the corpus went
22/2 within the hour**: the IARU sent exchange is reconstructed from station
state at export time, so the fixture's `MY STATE = FL` displaced its
`MY ITU ZONE = 8` and every QSO exported `59 FL` against a frozen `59 8`. It is
the same rule, and the same measured reason, that keeps `ApplyStoredCommands`
out of `/EXPORT` (21/1/4 → 8/14/4). `/EXPORT` still takes **COMPUTER ID and
nothing else** from the bucket, by name, because PostUnit reads it for the
Cabrillo TRANSMITTER DIGIT.

`uTestSettingsPrecedence` pins all of it.

## A contest `.cfg` may not set a STATION-ONLY setting

`TSettingsGroup.IsStationOnly` (a class function, like `IsContestScoped`) and
`TR4WSettings.CommandIsStationOnly`. `LogCfg` logs and drops such a line —
**never the modal** *"invalid statement in config file"*.

**It is NOT the opposite of contest-scoped.** Most settings are the station's
AND may legitimately be overridden by a contest; station-only is the narrow
case where the value is consumed before any `.cfg` is read. **`TDisplaySettings`
is the only member** (NY4I, 2026-09-19): `StartupUILanguage` has chosen the
catalogue already, so a `.cfg` line could not take effect — it could only be
written into the station's file by the next Preferences save.

## A contest-scoped setting has a WAS-SET flag, and the log stores only that (2026-10-01)

`TR4WSettings.CommandIsStated(cmd)` answers "did the operator state this for
the open contest". Section 7.8 of `docs/CONTEST_OWNERSHIP_DESIGN.md` has the
decision. The flag is one set of property paths, so every alias of a setting
shares it, and it covers every `IsContestScoped` group. It answers False for a
station setting.

- **`TrySetByCommand` SETS IT, and that is the whole design.** Every operator
  channel reaches a setting by name: the `.cfg`, the New Contest queue,
  Preferences (`TModelSetting`), Alt-P, a peer, and the log's own statements.
  `FoundContest` and the constructor assign properties directly, so "arrived
  by name" and "stated" are the same set. Since M7a (2026-10-02) a contest
  with a class states its set-up in `DescribeSession` and
  `FCONTEST.ApplySessionDefaults` assigns it -- still directly, by property.
  **Never route contest set-up through `TrySetByCommand`**, or the contest's
  computed value becomes the operator's statement in the log.
- **`TrySetUnstated`** is for a by-name value that is not a statement. Its
  one caller is `ApplyStoredCommands` for the bucket's contest-scoped
  entries. It also skips any setting that is already stated.
- **`SetCommandStated(cmd, False)`** withdraws a statement. No control offers
  it yet.
- **`PathIsStated(path)`** asks the same by property path
  (`'Contest.QslMode'`). `CommandIsStated` resolves the name and calls
  it. Since M2 (2026-10-01) **contest set-up reads the flag**:
  `FCONTEST.ApplyContestTraits` leaves a stated flag setting alone.
  `Test_ContestSetUpAsksRealContestScopedNames` pins every name set-up
  asks; a misspelled one would read "not stated" and silently lose.
- **THE SEVEN CONTEST-RULE SETTINGS ARE RETIRED (M10 S2, 2026-10-14, NY4I's
  Q4).** `QSO POINT METHOD`, `EXCHANGE RECEIVED`, `INITIAL EXCHANGE`,
  `DOMESTIC MULTIPLIER`, `DX MULTIPLIER`, `PREFIX MULTIPLIER`, `ZONE
  MULTIPLIER` are names in `RETIRED_COMMANDS`; the property, registration,
  caption, vocabulary, `SHARED_WITH_PEERS` and `MIGRATED_COMMANDS` entries,
  the token arms and `ReplayContestStatements` are all gone, and six of the
  seven spelling tables with them (`ActiveExchangeArray` stays for one log
  line until M11). The contest's class decides. **The four `QSO POINTS ...`
  overrides are NOT retired.** User-defined contests are a future feature, to
  be designed another way -- do not revive these for it.
- **`INITIAL EXCHANGE SOURCE` (issue 391, 2026-12-02) is the initial
  exchange's operator layer, under a NEW name** -- `INITIAL EXCHANGE` stays
  retired, because older logs carry `INITIAL EXCHANGE = NONE` placeholder rows
  that must not turn a contest's lookup off. `Settings.Contest.
  InitialExchangeSource` (contest-scoped, aliased, default `CONTEST DEFAULT`),
  vocabulary `uInitialExchangeSource.InitialExchangeSourceSA` (registered in
  uCFG), placed last on Contest > Initial exchange under a one-line note
  heading. Its effect is a TOKEN arm (above `GEffectsLive`) calling
  `FCONTEST.ApplyInitialExchangeSource`, because the log's rows are replayed
  AFTER `CONTEST`. Pinned by `uTestInitialExchangeSource`.
  - **The CONTEST arm's country-mode derivation survives** in
    `uSettingsEffects.ApplyTokenSetting` (plan F5); the DX arm's copy went.
  - **Stored log rows** of the seven: `KeepOnlyStatements` sets them aside in
    either era (passed `uCFG.CommandIsRetired` -- the leaf cannot link
    uCFG), `uLogStore` logs them once per open with values, and
    `CaptureContestStatements` deletes them. `uTestLogContestStatements`
    pins all three, including that a second capture is a no-op.
  - **A peer still sending one** is routed by `ApplyPeerCommand`'s withdrawn
    arm to `CheckCommand`, not to the "applied but not persisted" Warn.
- **`RETIRED_COMMANDS` IS LOGGED ONCE PER NAME PER SESSION -- really, since
  M10 S2.** Before that `CheckCommand` logged every occurrence, though this
  file and CLAUDE.md said "once". `RetiredCommandFirstSighting` is the latch;
  `ForgetRetiredCommandSightings` is for tests.
- **PARTIAL CALL ENABLE AND WILDCARD PARTIALS ARE RETIRED (2026-12-27, issue
  578)**: read by nothing here, and commented out in D7. POSSIBLE CALLS alone
  turns the strip on and off, both the log's calls and the TRMASTER ones.
- **COUNTRY INFORMATION FILE AND SHOW ALL SERIAL PORTS ARE RETIRED
  (2026-11-21, NY4I)** -- registered, shown in Preferences, read by nothing
  here or in D7. The worked example of REMOVING a setting
  (`docs/ADDING_A_SETTING.md`, "Removing a setting"): `Settings.SerialPorts`
  went whole, `Settings.Country` kept `UpdateCheckOnStartup`. Captions are
  `#~` in the catalogues, help removed by `help_add.py --remove`. **THE SIX
  PARALLEL-PORT NAMES ARE RETIRED TOO (2026-11-21, confirmed by NY4I: "all
  retired")**: LPT1/2/3 BASE ADDRESS, RELAY CONTROL PORT, STEREO CONTROL PORT
  and USE CONTROL PORT. No property carried them; they are in
  `RETIRED_COMMANDS` and out of `MIGRATED_COMMANDS` (ROW COUNT and WINDOW
  SIZE followed the same day; WINDOW SIZE's first-run seed is
  `uMainLayout.WS_FIRST_RUN`, plan stage e6 -- measure the list lengths, do
  not trust a count here). Before
  that, no `CheckCommand` arm accepted them, so an old file naming one raised
  the modal. Their `RS_HARDWARE_CTRLJ_*` captions, the dead
  `TC_SHOW_ALL_SERIAL_PORTS` / `TC_RELAYCONTROLPORTPADDLEPORT` strings and the
  deleted Preferences controls' `tprefsform.*` entries are `#~`; the LPT help
  is removed. `logk1ea.ReportControlPortUnavailable` (no caller) and the
  parallel-port write path in `logk1ea` / `tree.Lpt*BaseAddress` were left
  for a separate decision. TUNE WITH DITS and CALL WINDOW SHOW ALL SPOTS are NOT retired (issues 353,
  354: to be implemented).
- **THE FOUR TAIL END NAMES ARE RETIRED (2026-11-22, issue 60, NY4I
  deferring to N4AF)**: TAIL END CW MESSAGE / KEY / MESSAGE / SSB MESSAGE.
  A no-property retirement and a DELIBERATE exception to "commented-out is
  not csRem": their D7 rows were commented out, so they were REFUSED (the
  corpus's Winter Field Day `.cfg` raised the refusal path). No caption or
  help existed (`help_add.py --remove` found 0). The Alt-P row 8, the
  `TailEnding`/`TailEndKey`/`TailEndCallString`/`TailEndMessage`/
  `TailEndPhoneMessage` globals, the dead `OperateContest`/`GotExchange`
  (no caller here or in D7) and `RefreshNeedsAfterLoggedQSO`'s tail-ending
  parameter went with them.
- **TWO NEW STATION SETTINGS, BOTH DEFAULT OFF (2026-11-22)**:
  `ENFORCE VALID CALLSIGN` (`CallWindow.EnforceValidCallsign`, aliased;
  issue 180) refuses a QSO in `MainUnit.ParametersOkay` (Standard mode,
  right after the `IsAGoodCall` refusal) when the call's base -- the
  LONGEST part around any '/', `uCallSignRoutines.LongestCallPart`, NOT
  `RootCall` -- is not a CTY.DAT entity; status-line message, no beep;
  never refuses with no country file loaded (`EnforcedCallIsRefused`,
  pure). WSJT-X QSOs reach `ParametersOkay` too, so they are checked when
  it is on. `BAND MAP CLICK GOES TO EXCHANGE` (`BandMap.ClickGoesToExchange`,
  derived; issue 185, option A, focus only) moves the cursor to the
  exchange window after `uBandmap.TuneRadioToSpot` put a call in the call
  window (`SpotTuneFocusesExchange`, pure; `TuneRadioToSpot` is a function
  now, answering "call placed"); every caller inherits it, including
  NEXTBANDMAP and the cluster console's tune. Both placed by
  `PrefsPlacements` (Entry > What a QSO records; Band Map > Window and
  tuning > Tuning to a spot).
- **FREQUENCY POLL RATE MOVED INTO THE RADIO LIBRARY (issue 235 step 3,
  2026-11-06)** -- the worked example of moving a setting into a store, written
  up in `docs/ADDING_A_SETTING.md`. The property, alias, registration and
  placement row are gone; the name is in `OWNED_BY_A_STORE` (a `.cfg` line is
  accepted, not applied). The old `Operating.FrequencyPollRate` is captured by
  `TR4WSettings.FromJSON` into the read-only `FormerFrequencyPollRate`
  (`CollapseLegacySettingHomes` can rewrite the section before the store is
  read), and startup seeds every radio without its own rate from it, then the
  bucket, then 10 -- saving only when a radio changed.
- Before this, the log captured every contest-scoped value, which put the
  constructor's `NONE`/`UNKNOWN` into every log. A stored sentinel then
  overwrote a `.cfg` line on reopen (D2). The flag generalises
  `MyContinentIsSet` / `ZoneWasSet` / `CountryWasSet`; those three predate it
  and are NOT folded in.
- **USE CALL HISTORY FILE / CALL HISTORY FILENAME** (2026-11-07) are on
  `TContestSettings` beside INITIAL EXCHANGE FILENAME -- contest-scoped, so
  enabling one is stored in the OPEN log only -- aliased, default off / `''`,
  placed at Contest > Initial exchange. Read once at contest open
  (`LOGDUPE.LoadCallHistoryFile`); changing them mid-session takes effect at
  the next open. Help text: see `help_en.po`. Both file rows
  (and INITIAL EXCHANGE FILENAME) have a Browse... button in Preferences
  (`TPrefsForm.AddFileBrowseButton`); a call history file is stored BARE
  when the lookup finds the picked file by its name
  (`uCallHistory.CallHistoryNameToStore`), else as a full path. A blank
  CALL HISTORY FILENAME shows the contest's default as the box's hint
  (`LOGDUPE.ContestCallHistoryFileName`, the loader's own fallback) -- the
  site's name since 2026-11-08 (`ARRL-SS-CW.txt`; `SSCW.txt` stays as the legacy
  fallback when the blank-named default is absent). Help > Download call history
  for this contest (`uCallHistoryDownload`, manual only, never a timer or an
  open-time check) writes that default file into the writable `CallHistoryFiles`
  folder with an ETag sidecar (`<file>.meta`); no setting is involved, and it takes
  effect at the next contest open. If CALL HISTORY FILENAME names another file the
  completion message says the downloaded one is not the file in use.

## A station fact is a DEFAULT a contest may override (2026-10-13)

NY4I, design 7.12: *"we use station config as a default but allow the
override at contest selection time."* His case: a laptop taken to CQ zone 3
in Utah for one contest.

- **The facts are `uSettingsModel.TStationFact`.** They are the `TMySettings`
  properties the New Contest dialog can ask for, plus MY ITU ZONE: state
  (with its alias MY QTH), section, CQ zone, ITU zone, grid, name, FD class,
  check, prec, park, IOTA, postal code and FOC number. MY CALL, MY COUNTRY
  and MAIN CALLSIGN are deliberately NOT facts; MY CALL is Q65.
- **The published property is the STATION's value.** Preferences, the
  startup load, a peer and the converter write it, and `tr4w.json` stores
  it. A contest never writes it.
- **The contest's value is an override beside the property** in
  `TMySettings`, and it is not published. `uCFG.ApplyContestStatement` is
  the one route for the `.cfg`, the New Contest queue and the log's rows.
  It sends a fact to `TR4WSettings.TryOverrideForContest`, which applies the
  property's own value check and MY ITU ZONE's 0..90. Everything else goes
  to `CheckCommand(.., True)`. `ClearContestCFGCommands` clears the
  overrides along with the provenance tracker.
- **Readers that serve the contest read `Settings.My.Resolved<X>`** --
  the override if stated, else the station's value. Only the station's own
  editors read the plain property. **When you add a reader of a fact,
  choose the right one.** The station context's `MyZone` is MY CQ ZONE,
  resolved.
- **In the log:** `uLogContestStatements.CaptureStationFactRows` writes the
  override as `contest`, else the station's value as `station`. A single
  change goes through `CaptureStationFactRowsFor`, which writes every command
  name of the fact (MY STATE is also MY QTH). On reopen,
  a fact row is routed before the no-op skip, so **a fact is never
  demoted** (see Open).
- **THE PARK IS THE ONE FACT WITH NO STATION DEFAULT (issue 512, NY4I
  2026-12-22: "the POTA parks need to stay with the contest log after all").**
  `StationHoldsFact` answers False for `sfPark` alone.
  - **In force** = the open contest `OffersParkTools` AND its log states a
    park. `TMySettings.Resolved` decides, asking the question uCFG registers
    (`RegisterOpenContestHasParks`) at every read; with nobody registered no
    park is in force. A statement in another contest's log is KEPT (it is
    written back as `contest`) and only not in force.
  - **`Settings.My.Park` reads '' always and drops what it is given**,
    remembering it in `IgnoredStationPark` for the one Info line
    `LoadSettingsForStartup` writes. It stays published only because it gives
    MY PARK its name; it is not streamed, so the next save drops an old
    member. A `.cfg`'s, New Contest's and a log's `contest` MY PARK go to the
    override as before; a `station` row was never read back.
  - `tr4wconvert` reports MY PARK as `contest`. Not on `SHARED_WITH_PEERS`.
  - **A test that wants a park sets `Contest := ContestHandleOf(POTA)` and
    `TryOverrideForContest`**; assigning `My.Park` does nothing.
- **It is not 7.11's SentState.** `FCONTEST.SentMyState` is the contest's
  SentState when set-up states one, else `ResolvedState`. The override is
  where the station IS; SentState is what the contest's rule SENDS. Never
  route set-up through `TryOverrideForContest`.
- **Before this,** every dialog field was written into `TMySettings`. A
  Preferences save or the insert-mode toggle then put the contest's value
  into `tr4w.json`. European HFC's year licensed, which uses the MY ZONE
  row, became the station's CQ zone that way.

## `NeedsRestart` is a flag with no consumer

`TSettingBase.NeedsRestart` exists and **nothing reads it** (measured
2026-09-20). The one setting that tells an operator it needs a restart — the
Language drop-down — does it with a **hand-typed hint label in the `.lfm`**, and
the Station page now carries a second such label for `MY CALL`/`MY COUNTRY`.
That is two hand-written hints where a registry flag already exists.

**Every `Settings.My.*` and `Settings.Contest.*` value `FoundContest` reads
(since M7a, through `uContestFactory.CurrentStation`, the station a contest's
`DescribeSession` is handed) has this property** — `MY STATE`, `MY ZONE`, `MY GRID`, `MY SECTION`, `MY CHECK`,
`MY PREC`, `MY FD CLASS` — because the contest is set up once at startup.
Wiring `NeedsRestart` to emit that hint per bound control is the real fix and is
`settings-config` + `lcl-ui` work. NY4I lost twenty minutes to this: he set
`MY COUNTRY` mid-session, nothing said it would not take effect, and the
contest kept its original exchange.

## TWO RADIO MODE is the PROFILE's in use (issue 538, 2026-12-23)

`TStationProfile.TwoRadioMode` ("SO2R enabled", profile JSON `twoRadioMode`) and
`Settings.So2r.TwoRadioMode` are ONE value for the active profile. The program
asks the setting; the profile remembers it.

- **The two copies in the file meet in `uTR4WConfigFile` and nowhere else.**
  `LoadSettingsSection` takes the active profile's; `PutSettingsSection` (every
  write of the settings section) copies the section's into it. So a function key,
  a peer, a toggle and `tr4wconvert` need no code of their own. It copies the
  SECTION's value, which is the kept station one, so a contest that states TWO
  RADIO MODE never reaches the profile.
- **An absent `twoRadioMode` is the statement "never given a value"**, and every
  profile without it, active or not, gets the station's present mode at start-up
  (`StateTwoRadioModeAtStartup`): until then, changing profile left the mode
  alone. The old `so2rEnabled` is not read; it acted on nothing and was often True
  just for two radios. An older TR4W that saves the profiles drops the key, so
  the present mode wins again afterwards. **Known gap:** an older TR4W whose only
  change was a BOOLSWAP function key writes the settings section and not the
  profiles, so the profile's value wins at the next start.
- **Preferences:** a tick in either box goes to the other and into the form's own
  active profile; only the bound one writes the setting, at Save, and `SaveStore`
  records the result in the active profile. No radio is restarted.
  `ApplyProfile` sets it.
- **The mode going off on radio 2 makes radio 1 active**, however it went off
  (Save, Activate, BOOLSWAP, a peer, a contest value edited): the setter raises the
  change and `uSettingsEffects` calls `LogSubs1.SwapActiveRadio`, the swap
  without `SwapRadios`' two-radio-mode question. Below the live gate, so not at
  start-up and not while a log's own values are replayed.
- **One radio with the mode on is allowed:** `SwapRadios` is safe with an empty
  slot, and a second radio without CAT is a real station.

## A log under a callsign of another country states its own station (issue 604, 2027-01-01)

`uCallStation` is the one rule, asked by New Contest's note, `ApplyNewContestChoices`
(just before CONTEST) and the ADIF import: the log's call is not the station's own,
CTY.DAT knows both countries, and they differ. Then country, continent, CQ zone and
ITU zone are the callsign's, and state, section and grid are blank, all stated through
`ApplyContestStatement`; a fact already typed stays.

- **The station's own callsign is MAIN CALLSIGN**, else the station's MY CALL.
- **The log keeps MY COUNTRY as `contest`** when `StationValueIsKept` says the contest
  stated it, and the reopen applies MY COUNTRY and MY CONTINENT before CONTEST.
- **MY CONTINENT is a station value filed with the contest's settings.** From
  Preferences it is the default of every log (`ApplyAndStoreCommand`: unstated), never
  the open log's statement. The Station page used to write it at every Save. NONE and
  '' state nothing (`MyContinentIsSet`).
- **The country and continent a QSO is SCORED with are the session's, not the row's**;
  only the grid and the ITU zone are the row's. So
  `uLogStore.LogStoreCorrectStationOfCall` must be followed by `RecordOpenLogExchange`
  (else the opening values are held) and `RescoreLog`.
- **No change by opening**: an old log with wrong values keeps them until an import asks.
- `uTestCallStation` walks station x callsign x origin x four rule families; its
  expected answers are written by hand.

## Connect-at-startup is the PROFILE's (issue 286, 2026-11-11)

`TStationProfile.ConnectAtStartup` (profile JSON `connectAtStartup`, absent =
True). The station-wide `general.autoConnect` / `AutoConnectOnStartup` is
DELETED: saved and shown since 2026-08-05, read by nothing -- every start
connected the active profile's radios. It is **not migrated** (its default
False would have switched radios off on upgrade); it stays in the known-keys
list so an old file logs no ERROR, and the next save drops it. Startup:
`uRadioConfigApply.RadioLibraryConnectAtStartup` (True unless a RESOLVED
profile says no, via `ProfileConnectsAtStartup`) gates only the two
`CheckAndInitializePorts_ForThisRadio` calls in
`LogCfg.CheckAndInitializeSerialPorts`. Activate and Reset Radio Ports never
ask it. The ini store (`SaveTo`/`LoadFrom`) does not carry it, by that
format's stated policy.

## SERVER TAILCAT ADDRESS, and the 255-character cut it exposed (issue 293, 2026-11-12)

`Settings.Server.TailcatAddress` -- a `TSecretText` (vault, masked, never shared,
`ValueForLog`), default `''`, trimmed by its setter, at most
`TAILCAT_ADDRESS_MAX_LENGTH` = 1024 by a registered value check
(`TailcatAddressLengthIsAllowed`). Hand-wired on Preferences > Network like its
three siblings (no `RegisterModelSetting`, so the help pin does not apply; no
`help_en.po` text yet). **`ApplyAndStoreCommand` used to send every owned value
through `CheckCommand`'s ShortString parameters, cutting it at 255 characters in
silence -- and the value check then judged the cut copy.** Issue 293 lifted the
owned arm out as `uCFG.ApplyOwnedSetting`; issue 302 (below) then made
`CheckCommand` itself take strings. Pinned by
`uTestSettingsModel.Test_TheTailcatAddressIsASecretTrimmedAndBounded`.

## `CheckCommand` TAKES STRINGS -- no route cuts a value at 255 (issue 302, 2026-11-12)

`CheckCommand(const Command, CustomCMD: string; aApplyJSONOwned)`. Every caller
used to narrow to `ShortString` (and through `AnsiString`) before calling it, so
the cut was AT THE CALLERS, not in the parameter: changing the signature alone
fixes nothing -- **a new caller must pass the string it holds.** Fixed together:
`SetCFGCommandValue`, `ApplyContestStatement`, `ApplyAndStoreCommand` (one call
now; `settingsOwned` decides only where the value is KEPT -- its contest-scoped
arm still narrowed after 293), `ApplyStoredCommands`, `ApplyPeerCommand`'s
withdrawn arm, `ApplyRadioToSlot`, and uLogStore's replay (MY CALL hoist, COLUMN
WIDTH rows, the row loop).

- **The contest `.cfg` was cut EARLIER, by the line reader:**
  `TF.EnumerateLinesInFile` hands 255-byte ShortString lines. `EnmuCFGFile` now
  takes `var string` from `TF.EnumerateTextLinesInFile` (one scanner,
  `NextLineSpan`, serves both; same decode -- bytes via AnsiString by
  `DefaultSystemCodePage` -- and the same ASCII-only upper-casing, so a .cfg
  `José` arrives `JOSé`). Its trim is `utils_text.TrimSpacesAndTabs` (spaces and
  tabs only, as the GetRidOf... pair). Its two log lines now use `ValueForLog`.
- **The model had an AnsiString hop too:** `AssignByCommand` / `TryGetByCommand`
  used `SetStrProp(AnsiString(..))` / `GetStrProp`; they use the Unicode accessors
  now, so a non-ANSI value does not depend on `DefaultSystemCodePage`.
- **WHERE 255 IS REAL, the caller REFUSES:** the multi-op parameter packet
  (`TParameterToNetwork`, two ShortStrings -- a deployed encoding,
  multi-op-network's call) asks `uNet.ParameterFitsTheWire` and does not send,
  with a Warn; the message editor (TRDOS memories are ShortStrings) asks
  `uEditMessageForm.MessageEditFits` and keeps the dialog open. Both count
  BYTES of the encoded text, and both tell the operator (uAppStrings
  `SMessageEditTextTooLong` / `SMessageEditCaptionTooLong` in a MessageDlg;
  `SNetParameterTooLong` through `QuickDisplayError`) as well as logging a
  Warn. The texts are `MessageEditRefusalText` / `ParameterNotSentText`, pure,
  so a test reads them without a modal.
- **THE SHARED-SETTING NOTICE IS SHOWN AT ENTRY, LINK UP OR DOWN (issue 315,
  2026-11-16).** `uCFG.ShareWithPeers` is the one "if shared, tell the peers"
  block (`SetCFGCommandValue` and `ApplyContestEdit` both call it). It shows
  `SNetParameterTooLong` via `QuickDisplayError` whenever
  `uCFG.SharedSettingNotSentText` (pure: shared AND over 255 UTF-8 bytes; never
  asks `NetIsConnected`) is not `''`, keeps the local value whole, then calls
  `SendParameterToNetwork`, which refuses and logs but **no longer speaks to the
  operator itself** (so a connected station is told once). **PREFERENCES SHARES
  AT ITS SAVE (2026-11-16, NY4I: "If no settings are sent to the network, that is
  an oversight").** The doors NOTE a shared command before applying it
  (`TSettingBinding.Save`, `TPrefsForm.ApplyIfChanged` ->
  `uCFG.NoteSharedPreferenceChange`, keeping the live value of the first note),
  and `TPrefsForm.SaveStore` calls `uCFG.ShareNotedPreferenceChanges`, which sends
  each LIVE value that differs -- once per save. A kept-station-value edit does not change the live
  value, so it sends nothing. `TModelSetting.TrySetText` and `ApplyAndStoreCommand`
  still send nothing, because a PEER's value comes through `ApplyAndStoreCommand`
  too; `ApplyPeerCommand` FORGETS a pending note (never echoed). No re-send on
  link-up (not ruled). The wizard does not share. **13 of the list's names resolve
  to nothing** (TAIL END x4 among them -- the issue's example could never be sent);
  BAND, MODE and the five CW keying values LEFT the list that day (per-position).
- **Left on purpose:** CfgCmd's Ctrl-V executed file and `ProcessConfigInstruction`
  (untrusted -- an owned name is accepted and inert there, so no setting value is
  lost); `SetUpContestByCommand` (a contest id). The eight other
  `EnumerateLinesInFile` readers (.dom, HELLO.DAT, ...) still cut at 255.
- Pinned by `uTestSettingValueWidth` (45 checks, incl. the test binary's code page
  being 65001 -- the premise of every non-ASCII check).

`SERVER USE TAILCAT` (`Settings.Server.UseTailcat`, boolean, default off, NY4I
2026-11-12) is the box beside it: the address is only STORED until the box is
ticked, and with the box ticked `SERVER ADDRESS` is not used at all (the link
connects to a local door into the tunnel, `uNetTunnel`). Ticked with an empty
address is a reported failure to connect, never a fall back to the address.
Hand-wired on Preferences > Network (`chkNetUseTailcat`), pinned by the same
test.

## A menu or hotkey TOGGLE is saved; the WHOLE object is saved at exit too (2026-11-15)

A UI toggle of a station setting calls
`uRadioConfigApply.ToggleAndStoreCommand(name)` (Preferences' door:
`ApplyAndStoreCommand`, saves only on change; does NOT share with peers). The
band map's names are `uBandMapForm.BANDMAP_TOGGLED_SETTINGS`, pinned in
`uTestSpotText`. Insert mode saves by hand (`MainUnit`). **Every direct save
stays** (NY4I, decision B: they protect against an abort before exit).

**AND `ExitProgram` NOW SAVES THE WHOLE `settings` SECTION** (decision C):
`uTR4WConfigFile.SaveSettingsAtExit`, right after `SaveTR4WPOSFILE` (the
autosave also calls that one, so the exit save is NOT inside it), one Info line
with the elapsed ms. It refuses unless `LoadSettingsForStartup(.., True)`
SUCCEEDED this session (a save from an unloaded object resets the station).
Measured on a copy of NY4I's 43 KB file: one `SaveSettings` is 4-10 ms.

**WHAT PERSISTS AT EXIT IS DECIDED (NY4I), not open:** Alt-K's
`Settings.Dvk.Enable`, AUTO QSL INTERVAL and AUTO-CQ DELAY simply persist at
exit; `DisplayGhz` (derived from the contest's bands in `uProgramMain`),
`Ptt.ViaCommands` (set True by `uWSJTX`), `Scp.MinimumLetters` (set 3 by
`uMaster`) and `IncrementTimeEnable` are ordinary saved settings with NO special
handling -- a run-time write to them reaching the file is accepted. Do not
"fix" them with a keep (review M2, 2026-11-16, confirmed and left as ruled).

**`SaveSettings` ITSELF REFUSES AN OBJECT AWAITING ITS LOAD** (review M1,
2026-11-16). `TR4WSettings.AwaitingStartupLoad` is armed on the program's
object at the top of `RunTR4W`; `LoadSettingsForStartup` clears it only when
the load SUCCEEDED -- an absent or blank file is a fresh install and succeeds,
a file present but not JSON does not (it is copied aside as `.bad`, the
session runs on defaults and saves nothing). Off by default, so the converter's
and the tests' own objects save as before. `ReadRootReporting` is the
read that tells unreadable from absent. Under `/EXPORT` the load succeeds on a
readable fixture, so its behaviour is unchanged. Pinned in
`uTestStationValueKept.Test_AnUnloadedSettingsObjectIsNeverSaved`.

## A STATION-SCOPED VALUE A CONTEST STATES IS KEPT, AND NEVER WRITTEN (2026-11-15)

NY4I: NE4C operates at NY4I's house -- the station stays NY4I, the contest's MY
CALL is NE4C, and **no save may write a contest's value into the `settings`
section**. The rule is by HOW A VALUE ARRIVED, not a property list:

- **`TR4WSettings.KeepStationValue(cmd)`** keeps the station's value -- the
  property's member exactly as the streamer wrote it, by property path, once
  per property -- before a contest writes it. **`ToJSON` writes the kept value**
  (`WriteKeptStationValues`, in place, so member order and bytes hold), so
  EVERY writer of the section -- Preferences, toggles, insert mode,
  `CollapseLegacySettingHomes`, the exit save -- is covered. Not kept: a
  contest-scoped setting (ToJSON omits it), a station fact (it has its
  override), a secret (the vault; `ProtectSecretsInDocument` reads the live
  object -- a `.cfg`-stated password still reaches the vault, open).
- **The ONE door that keeps is `uCFG.ApplyContestStatement`** -- the `.cfg`
  lines (`LogCfg`), the New Contest queue, the log's MY CALL hoist and its
  stored-row loop (`uLogStore`, both rerouted from `CheckCommand(..,True)`),
  plus the loop's no-op skip, which keeps too. `ApplyContestEdit` (the
  contest-parameter edit) goes through it. **A REFUSED statement keeps
  nothing** (review M3, 2026-11-16): the keep must precede the apply (it
  streams the value before the change), so a keep this call made is undone by
  `TR4WSettings.ForgetKeptStationValue`, and an existing entry -- forced or
  not -- is only touched once the statement takes.
- **A STATION EDIT** (`ApplyAndStoreCommand` -- Station page, wizard --
  and `TModelSetting.TrySetText`, both through
  **`TR4WSettings.TrySetStationValue`**) of a kept setting replaces the KEPT
  value and saves; **the contest's live value is not touched** (decision E,
  "the company's application template"). Parsed on a scratch object, so no
  live setter or effect runs. Not kept -> `TrySetByCommand`, unchanged. **The
  read half is `TryGetStationValue`**: `uRadioConfigApply.StationCommandValue`
  (Station page, wizard) and `TModelSetting.AsText` show the KEPT value, so a
  shown value applied back can never make the contest's value the station's.
- **EVERY OTHER CHANGE OF A KEPT SETTING GOES THROUGH ONE ROUTINE,
  `uRadioConfigApply.ApplyToContestHeldSetting(cmd, value, aStationFollows)`**
  (review H3, 2026-11-16). `aStationFollows` True -- an operator's action on
  what is on screen: `ToggleAndStoreCommand` (band map, NY4I 2026-11-15) and
  `SetCFGCommandValue` (BOOLSWAP function keys, the Auto-CQ dialog, via
  `PersistCommandThroughStore`) -- flips LIVE AND the kept station value, and
  saves. False -- a multi-op PEER's edit (`ApplyPeerCommand`) -- changes it
  live only and writes nothing: a shared setting is one the desks agree on for
  THIS contest, so it is the contest's value, like `ApplyContestEdit`. (The
  b138db69 message had grouped the peer with the station edit; that left a
  peer's change with no effect here. Agent's reasoning, not yet NY4I's ruling;
  a peer edit of an UNKEPT setting still applies and saves, unchanged.)
  `SetCFGCommandValue` now answers the store's verdict for an owned name and
  tells peers only when it took -- `CheckCommand` without `aApplyJSONOwned`
  merely ACCEPTS an owned name.
- **`ClearContestCFGCommands` REVERTS** kept statements onto their properties
  (de-streamed into the group) and forgets them -- forgetting alone would leave
  the contest's value live with nothing kept. `FromJSON` (a load) drops
  everything kept. A contest's values live until the process ends (File > Open
  Log relaunches).
- **A RUN-TIME FORCE uses the same memory with `aForced`**: the three SO2R
  values `uBandmap` forces off while a radio has no frequency (and
  QsyInactiveRadio, set per tune). A station edit of a forced entry ALSO
  applies live; a revert leaves it.
- **My.Zone / My.Country are written only when stated** (decision F,
  `WriteUnstatedDerivationAsEmpty` in the stream hook): a derived value is
  written `""` and so cannot latch `ZoneWasSet`/`CountryWasSet` on the next
  load. Already-latched files are not repaired.
- **HamScore's default URL is used, not stored** (`HamScoreInit`; storing it
  latched the default issue 250 had to migrate).
- Pinned by `uTestStationValueKept` (NE4C, a `.cfg` LEADING ZEROS through the
  real reader, the Preferences edit, the zone, the exit save, byte-identity,
  the contest-parameter edit, the band-map toggle, the function key, the peer
  edit, the refused statement, the unloaded-object save).

## Two settings that LOWER a master, and are never shared (issue 256, 2026-11-09)

`HAMSCORE VERIFY SERVER` (`Settings.Hamscore.VerifyServer`) and `SCORE VERIFY SERVER`
(`Settings.Score.VerifyServer`) are per-destination certificate choices that sit UNDER the global
`network.verifyServerCertificates`: a destination is verified only when both are on (decided in
`uHTTPDownload.VerifyWanted`; integrations owns it). Both default True, and a file saved before they
existed loads True (the loader leaves a property the file does not carry at its constructor default).
**Neither is in `uCFG.SHARED_WITH_PEERS`** -- an allow-list, so a new setting is local by default;
pinned in `uTestPlainHttpUrl` -- one position must not switch another's certificate checking off.
Vocabulary count 306 (derived names: group `Hamscore`/`Score` + `VerifyServer`). Help text:
in `help_en.po`. An external logger's choice is a definition field, not a setting.

## The setup wizard writes through the same doors (2026-11-14)

`uSetupWizardForm` (Tools > Setup Wizard, and once by itself on a brand-new
install) declares no setting. Station values go through
`ApplyAndStoreCommand`, as the Preferences Station page does; the value it
shows comes from `uRadioConfigApply.StationCommandValue`, which Preferences
now uses too -- one spelling of "the store's value, else the live one". A
derived station fact (zone, ITU zone, country, continent) that the operator
did not change is NOT written, so it goes on following the callsign. Its
once-only flag is `general.setupWizardShown`, beside `gridPromptShown`, and
both are read and recorded by one pair of routines in `uRadioConfigApply`
(marking the wizard marks the grid prompt). A hidden Preferences re-reads the
libraries after the wizard saves (`PreferencesReloadAfterExternalSave`), or
its next save would delete what the wizard added.

## The Station page checks each field's FORMAT, inline (2026-11-16)

`uStationFieldCheck.StationFieldProblem(cmd, text)` (a leaf; '' = fine, else a
translated reason, `SStationField*` in uAppStrings; `FirstStationFieldProblem`
is the all-fields pass) drives the Station page. **NO DIALOG** (NY4I: a modal
is "a very old school way to alert a user"): a wrong field's text turns red
and ONE designed label, `lblStationProblem`, names it by its caption and says
why. OnExit judges that field; OnChange clears its mark once right or empty;
load and show judge EVERY field; `ApplyNow` asks `StationPageReadyToSave`
first, which judges every field and REFUSES the whole Station page (dialog
stays open, page shown, focus on the first wrong field) -- **every field, not
only touched ones**: a bad park LOADED from the file was saved once because it
never lost focus. Exempt: MY ZONE / MY COUNTRY still showing an unstated
derivation (`ZoneWasSet`/`CountryWasSet` False). **A wrong field HOLDS the
cursor** (NY4I): OnExit queues `HoldStationFocusAsync` (QueueAsyncCall), which
refocuses and selects it only when `ShouldHoldFocus` says the destination is
the Station page itself -- never a button, the nav tree, another window, a
closing form, or an emptied field. **MY STATE is judged only when exactly two
letters** (LooksLikeAState + PR VI GU AS MP); anything else is a polymorphic
QTH and is accepted. **It is Preferences'
question, NOT a registered value check** -- registering would refuse old
`.cfg` lines with the modal. Rules reuse the one copy:
`IsGoodLookingGrid` (4/6 only), `IsADIFARRLSection` + `DX`, `IsValidPOTAPark`
per comma-separated park, and three predicates LIFTED into the leaf --
`IsIOTAReference` (uADIF delegates), `CheckCountAndLetterClass`
(`TContestBase.ValidateCountAndLetterClass` maps it to its message; the
letters are `FIELD_DAY_CLASS_LETTERS` / `WINTER_FIELD_DAY_CLASS_LETTERS`), and
`LicenseYearIsDigits` (uCFG registers it). MY COUNTRY reaches CTY.DAT through
`RegisterStationCountryCheck`, which uCFG fills with `MyCountryIsAKnownPrefix`.
Not checked: MY STATE, MY POSTAL CODE, MY NAME, MY CALL. Pinned by
`uTestStationFieldCheck`. **Edit QSO asks the same rule** for the station
values a save CHANGED (`uStationFactRecord.EditedStationFactProblem`), never
for an unchanged old value.

**A STATION-PAGE EDIT OF ANY VALUE THE OPEN CONTEST USES ASKS "ALSO THIS
CONTEST"** (log schema 9 phase 2, 2026-11-17). Issue 300 did this for MY
LICENSE YEAR only, so a wrong MY PREC stated at New Contest (design 7.12: the
contest's override wins) could not be corrected from the UI. The rule is
`uStationFactChange` (`uLicenseYearChange` calls it): ask once per Save,
listing each changed value the contest uses (`ContestUsesStationFact`: its New
Contest prompts; the year by `ReceivedYearKind`); station-only pins a followed
value; also-this-contest goes through `TryOverrideForContest` and
`LogStoreRecordContestStatement(StationFactCommand(f))`. A fact's command name
is `uSettingsModel.StationFactCommand` (derived, not tabled);
`TMySettings.StationValue` is public for it. **The Station page SHOWS the
contest's value where it states one** (`TStationFactsShown`, NY4I's bench
2026-11-17: the page showed the station's B while the contest sent U, and OK
asked nothing). Save compares each box with what was SHOWN: unchanged writes
nothing (it would copy the contest's value into the default), changed is
asked about even if the default did not move. `lblStationContestNote` lists
the differing station defaults. The page reloads on each opening while not
dirty (the form is a cached singleton).

## Open

**The startup precedence defect is NARROWER, NOT CLOSED.** The
station-settings half is done — one home, one writer, and the bucket collapses
on first start. What remains:

- **The bucket's `commands/contest` section still exists**, but since
  2026-10-01 it is a station default and not a statement.
  - **Its writers:** the one-time `tr4w.ini` seed, `ApplyPeerCommand`, and
    one Preferences control: `MY CONTINENT` on the Station page, through
    `ApplyAndStoreCommand`. That setting is a station fact filed in the
    contest-scoped `TContestSettings`. Moving it to `TMySettings` is Q-M2b in
    the design doc.
  - **How it applies:** unstated, never over a stated setting, and the log
    does not capture it.
  - **The contest's own values** live in the contest database
    (`uLogStore.CaptureConfiguration`), as stated rows only.
  - **Open (Q-M2a in the design doc):** whether to retire this section or
    convert it is NY4I's call.
- **A STATION-scoped row a `.cfg` stated can be DEMOTED** -- *except a
  station fact, which since 2026-10-13 records its override where the
  statement is made and is routed before the no-op skip on reopen (design
  7.12). What is left is the station-scoped commands that are not facts.*
  `CaptureConfiguration` gives it source `contest` only while
  `CommandCameFromContestCFG` says so. A reopen that applies it from the log
  does not note it, so with the `.cfg` gone the next clean close rewrites it
  as `station`, and from then on it is never applied. This is reasoned, not
  measured, and was outside M2a. It has the same root as the contest-scoped
  defect: provenance is re-derived from session state instead of recorded
  where the statement is made.
- ~~**`tr4w.ini` is still read at startup**~~ **DONE 2026-09-19.** The call,
  the `cfgINI` enum member and every ini-only routine in `LogCfg` are gone
  (`RestoreCFGPasswordCase`, `FileHasCommands`, the duplicate-key report,
  and `uCFG.CommandIsSingleValued` with it). So a station setting now has
  **three** sources -- the settings section, the contest `.cfg` and the log
  config table -- against the two-plus-a-converter target. What the read
  still did, measured against the 5.0.11 binary: a settings-owned command
  in an ini was ALREADY inert (`CheckCommand` is called with
  `aApplyJSONOwned = False` off the contest `.cfg`), and the one route that
  bypassed that guard was the case/password second pass, which really did
  put `HAMSCORE USERNAME=MixedCaseUser` onto the settings object at every
  start. `uTestSettingsPrecedence` pins the reachable half.
- **`uSettingsConvert` now loads only the section** (`LoadSettingsSection`),
  because going through the startup load would import the bucket first and
  report every command "unchanged". It reads the ini's `[COMMANDS]` for the
  settings the model owns; the store-owned ones are still seeded at startup
  (below).
- **THE EXPORT HEADERS ARE THE CONVERTER'S (2026-12-19).** `[REPORT]` and
  `[ERMAKREPORT]` reach the radio store's header sections through
  `uSettingsConvert.CarryExportHeaders` (per section, only into an empty one,
  each tag reported as converted; pinned by
  `uTestSettingsConvert.Test_IniExportHeadersAreCarriedOnce`).
  `uCabrilloHeader` reads no ini. Cost, stated: a station that already has a
  `tr4w.json` with an empty header and its header only in an old ini is no
  longer seeded at its next start; it runs `tr4wconvert` once.
- **IN-PROGRAM ini SEEDS STILL RUN AT STARTUP, AND tr4wconvert DOES NOT CARRY
  WHAT THEY CARRY** (measured 2026-12-19). All read `settings\tr4w.ini` beside
  the settings file, once, into an empty home: the radio library's `[Radio]`
  section (issue 443, `SeedFromLegacyIniIfEmpty`), the store-owned commands
  (`SeedMigratedCommandsFromIni`), logging (`SeedLoggingFromIni`), the band
  plan (`SeedBandPlanFromIni`) -- all `uRadioConfigApply` -- and UDP
  (`uTR4WConfigFile.LoadUDPForStartup` -> `TUDPBroadcastConfig.SeedFromLegacyIni`,
  from `LogCfg` and `uPrefsForm`). Moving each into the converter, the way the
  headers went, is the way to end them; deleting one without that loses an
  upgrading operator's data in silence. `Lint-IniUsage` sees only a call
  naming `tr4w.ini` literally, and fails an allow-list entry that excuses no
  site.
- **`general_qso` remains a known divergence for the same reason this defect
  had**: `MY NAME` lives only in the bucket and `/EXPORT` does not import it,
  so the sent name is empty where D7 sent `TOM`. Collapsing a station's file
  once fixes it for that station; the tracked corpus fixture is deliberately
  left as it is.

## A read-only install folder on Windows moves the WRITABLE files (issue 165, 2026-11-20)

NY4I installed into `C:\Program Files\TR4W` as a standard user: "could not open its log file", then
a raw RTL "Unable to create file ...\settings\tr4w.json.new ... risk data corruption" dialog after the
setup wizard. A 64-bit process gets no VirtualStore, so every write was refused.

- **UNDER PROGRAM FILES IS REDIRECTED BY POLICY, WHOEVER RUNS IT** (NY4I, 2026-11-20). `AppDir` (the
  working directory) inside the shell's `FOLDERID_ProgramFiles` or `FOLDERID_ProgramFilesX86` is treated
  as not writable WITHOUT probing, so "Run as administrator" and a normal start use the same per-user
  folder (the probe alone let an elevated run use the install folder: two sets of data). The match is the
  pure `InstallIsUnderProgramFiles(install, pf, pfX86)` over `PathIsWithinFolder` (both separators folded
  to `\`, case ignored, on a component boundary: `C:\Program Files Extra\x` is NOT inside; an empty
  folder -- a failed lookup -- matches nothing, so the probe decides alone). **No 8.3 resolution**: a
  working directory spelled `C:\PROGRA~1\TR4W` does not match and falls to the probe.
- **ELSEWHERE `uAppPaths` probes once per run, on first use** (`DirectoryIsWritable`: create and delete a
  uniquely named file in `AppDir`). Writable: NOTHING changes -- `C:\tr4w`, `C:\radio\tr4w`, the dev
  tree, the corpus, the tests. Redirected (policy or refused): `SettingsDir`, `SettingsFilePath`,
  `LogDir`, `LogFilePath`, `ContestDir`, `ContestFilePath` and `StationStateDir` answer
  `<Roaming AppData>\TR4W\` (mirrors the install layout), so `WritableSettingsDir`, `BackupDir` and
  `DownloadedDataDir` follow. `DataDir` / `DataFilePath` stay the install folder (shipped data;
  downloaded -> contest -> shipped still works). The decision is the pure
  `ChooseWritableRoot(install, base, underProgramFiles, probe, ...)` (the probe is not called when
  `underProgramFiles`); `WritableFilesRedirectedByPolicy` says which reason applied. **Windows-only** --
  macOS and Linux arms are untouched and every new query answers "not redirected" there.
- **THE FOLDERS ARE ASKED OF THE SHELL, NOT THE ENVIRONMENT** (NY4I, 2026-11-20): Roaming AppData,
  Program Files and Program Files (x86) come from the RTL's `WinDirs.GetWindowsSpecialDirUnicode(FOLDERID_*,
  False)` (`SHGetKnownFolderPath`, bound by the RTL from shell32 by full path -- no DLL declaration in
  this tree; the Unicode flavour because the plain one is AnsiString). The wrapper RAISES a plain
  `Exception` when shell32 lacks both entry points; `ShellKnownFolder` turns that into "no answer". The
  `APPDATA` variable is only the fallback (`ChoosePerUserBase`), and using it -- or the shell naming no
  Program Files folder -- is in `WritableRootProblem`, which `ReportWritableRoot` logs at Error.
- **`--settings` still wins** for the settings file, downloads and backups (`WritableSettingsDirFor`).
- **The first redirected run seeds** `tr4w.json`, `tr4w.ini`, `tr4w.pos` from the install's `settings\`
  (never overwriting), because the installer's 32-bit migration puts settings there.
- **The operator is told ONCE per per-user root**: the root carries `WHY TR4W FILES ARE HERE.txt`
  (`WRITABLE_ROOT_NOTE`), written when the notice is shown (`TakeWritableRootNotice`). Not "the run that
  created it": `tr4wconvert` may create it first. `uProgramMain.ReportWritableRoot` logs `[Paths]` every
  start.
- **`tr4wconvert`'s portable `settings\`** is used only when the binary's folder is NOT under Program
  Files (the same policy, one helper `UnderShellProgramFiles`) AND accepts writes
  (`PortableFolderUsable`; always True off Windows), so an elevated `tr4wconvert` writes where the
  program reads.
- **The notice has two wordings**: `SWritableRootMoved` ("cannot save files in the folder", the probe's
  reason) and `SWritableRootMovedProgramFiles` (the policy; true for an administrator too), chosen by
  `WritableFilesRedirectedByPolicy`; `RecordWritableRootNotice(root, install, byPolicy)` writes the
  matching reason into `WHY TR4W FILES ARE HERE.txt`.
- **Written files ask `uAppPaths.WrittenFilePath(kind, name)`** (`wfSettings`, `wfDiagnosticLog`,
  `wfCrashLog`, `wfContestLog`, `wfBackup`, `wfDownload`, `wfStationState`) or
  `BesideContestLogFilePath` for exports -- never `TR4W_PATH_NAME`, the read-only tier. `tr4w.pos`,
  `bandmap.bin`, the dvk folder (`tree.GetRealPath`) and `CreateDirectoryIfNotExist` moved off it.
  **`build\Count-LiveWrites.ps1` ratchets the raw write calls** outside `uAppPaths`/`uFileText`
  (ceiling 42 at birth; lower it, never raise it).
- **A refused settings save is REPORTED, not raised.** `SaveConfig`/`SaveSettings` are functions now
  (False on refusal); `uTR4WConfigFile.WriteConfigDocument` goes through
  `uFileText.TryWriteAllTextUTF8` (catches `EStreamError`/`EInOutError` only), logs an Error every time
  and calls the `SetConfigWriteNotice` hook until one call answers True (it SHOWED the notice -- headless
  or off the main thread it answers False), then not again that run (a Preferences Save writes the file several times).
  The old file is untouched. `tr4wconvert` turns it into `FAILED:` + exit 1 via `LastConfigWriteFailure`.
  **A caller that claims success or acts after the save must check the boolean** -- the old exception
  aborted it for free: Preferences' `SaveStore` (its `except` no longer sees a refusal), the setup
  wizard's result page and the legacy-ini "don't ask again" were changed for that.
- **Open for NY4I:** Roaming holds an unbounded `tr4w.log` and the contest logs in a hidden folder; old
  `.db` files in the install folder are not moved (the notice says so); settings an earlier ELEVATED run
  wrote into the install's `settings\` are seeded only when the per-user root is first created; runas
  with another account's credentials uses THAT account's Roaming folder (correct, but a third place).
  Bench steps: `docs/BENCH_QUEUE.md`.

## DISPLAY MAC APPEARANCE (issue 408, 2026-12-23)

`Settings.Display.MacAppearance`, an enum, default Light, station-only like its
group. Kept in `tr4w.json` on every platform; only macOS acts on it or shows it.
Second member of the early readers' group: `uTR4WConfigFile.StartupMacAppearance`
reads the file before the load and answers `DEFAULT_MAC_APPEARANCE` for a value it
does not know. `uMacAppearance` applies it (see `lcl-ui`).

## The `colors` section also holds the function keys (issue 408, 2026-12-23)

`colors` is keyed by NAME: each main window element's `mweName`, and since this
issue `FUNCTION KEYS` and `FUNCTION KEYS F5 TO F8`
(`uFunctionKeyColors.FUNCTION_KEY_COLOR_NAMES`), each with `fg` and `bg` spellings.
They are not in `TMainWindowElement`, on purpose: the keys are a window of their own.
`uRadioConfigApply.ApplyElementColors` puts both kinds in force, at start and at
Save. A name the file lacks keeps the default. There is no `FUNCTION KEYS COLOR`
command: `CheckCommand` still knows only the elements, whose commands old files have.

## MINITOUR DURATION is editable, and "0 or 5..60" is a VOCABULARY (issue 484, 2026-12-16)

- No longer `ReadOnly`. A contest's class still states its duration
  (`ApplySessionDefaults`); an operator's value is a contest statement, kept
  in the log like any contest-scoped setting.
- **A small integer subrange is offered as a drop-down of EVERY value**
  (`AllowedValuesForCommand`, up to 64), so the type `0..60` alone would offer
  1..4. `uMinitour.MinitourDurationValues` is registered as the setting's
  vocabulary in `uSettingsModel`'s initialization: it is the offer AND the
  refusal (`ValueIsAcceptable`), by TEXT, so `05` is refused as `5` is not.
  This replaces the `TIntSetting.Sentinel` the old comments describe (the
  model registration never had one).
- `TContestSettings.SetMinitourDuration` raises the change;
  `uSettingsEffects` calls `MainUnit.ApplyMinitourSetting`. Pinned in
  `uTestMinitourDuration`.

## Nothing in Preferences takes effect before Save (issue 529, NY4I, 2026-12-23)

*"Why would we send anything until we save."* **`TPrefsForm.ApplyNow` is the only
writer of the running program**, in this order: every check that can refuse
(Station fields, special call, cluster name, `StoreReadyToSave`), then
`ApplyEditedPages` (the hand-wired pages; the Station page first, and a "no" to
its callsign question stops the Save), then `SaveStore` (bindings, the notes to
the other positions, the file, the once-per-Save calls).

- **`CaptureProfileFields` writes the form's own `FStore` and nothing else.** It
  runs on a change on the Station Profile page (nine controls) and at Save.
  **THIS FILE SAID IT RAN AT EVERY KEYSTROKE; IT DID NOT.** Typing only marked
  the window as changed. But a tick on the Station Profile page wrote EVERY
  page's edits into the running program, half-typed or not, some of them into
  the file too, and Cancel did not take them back.
- **A new hand-wired page: its load goes in `RefreshSettingPages`, its save in
  `ApplyEditedPages`**, never in a control's `OnChange`. A control that grays or
  shows another reads the CONTROL, not the setting.
- **A REFUSED VALUE IS SAID IN ONE PLACE FOR EVERY PAGE** (issue 532):
  `ApplyIfChanged` notes it (`FPagesRefused`, the first control), and `SaveStore`
  shows it in the same box as the generated rows' refusals, keeps the window
  open and goes to the first one. So a page's save routine need not look at the
  result. Only the Station page reports its own, on the line under its fields.
- **A hand-wired page LOADS through `CommandText`, never `FStore.CommandValue`**:
  that is what takes the snapshot `ApplyIfChanged` compares with. Seventeen boxes
  did not, so every Save wrote them all, edited or not -- and would now complain
  of a stored value nobody touched. SCP COUNTRY STRING and the other plain texts
  have no wrong value; nothing on those pages can refuse them.
- **`RefreshSettingPages` throws away unsaved edits**, so only opening, Cancel and
  Activate call it. After a change to a radio, keyer or profile call
  `RefreshLibraries`: choosing another profile used to reload every page.
- `uTestPrefsPages.Test_NoControlReachesTheSettingsUnsaved` edits every control on
  every page and compares the whole live settings object.
- **Immediate on purpose, each behind its own button:** Add and Remove of a
  special call (the list is shared with a right-click on a spot), the band plan
  editor and This contest's values (own windows with their own OK), and grid
  column widths (a view, not a setting).

## The station's two zones are `uStationZones` on every screen (issue 530, 2026-12-23)

`Settings.My.Zone` UNSTATED is filled by FCONTEST in the zones the OPEN CONTEST
counts, so with an ITU-zone log open it is the ITU zone. **A screen never shows
it raw**: `StationZoneText` / `StationValueShown` answer the typed zone, else the
country file's for the callsign, and whether it was typed. Users: the Station
page, This contest's values, the setup wizard. What a contest SENDS and scores is
`uContestFactory.EngineMyCQZone` / `SessionMyITUZone`, untouched.
- On the Station page a zone that only came from the callsign is in
  `FZonesFollowing`: saved as "not stated" (`''` / `0`), refilled when the callsign
  changes. Emptying a typed one gives it back: `SetZone('')` now clears
  `ZoneWasSet`.
- **MY COUNTRY THE SAME (issue 533):** `SetCountry('')` clears `CountryWasSet`,
  the effect works the country and continent out from the callsign at once, and
  the Station page shows it after the Save. **WHAT A RUNNING CONTEST TAKES FROM IT
  IS TWO THINGS AT TWO TIMES**, whichever way the country changes (typed,
  cleared, another callsign): what a contest asks per QSO (points, whether a DX
  country counts) follows at the next QSO, because `ActiveContest` is handed
  `CurrentStation` at every request; what `DescribeSession` chose at set-up (the
  exchange, the domestic countries, the CQ messages) waits for the next start.
  The Station page says so under its fields. Pinned with the ARRL 160 by
  `uTestPrefsPages.Test_AClearedCountryIsTheCallsigns`.
- **AND SAVE SAYS SO WHEN IT MATTERS (issue 535, NY4I: say it, do not change the
  exchange).** `uOpenLogExchange.TOpenLogExchangeWatch`: created before the
  station is written, `Notice` after. `ExchangeChoiceNow` asks a FRESH object of
  the contest's class what it would choose for the station now (shape, sent
  state, domestic file and countries, messages) and assigns nothing;
  `FoundContest` records the same text as its last act. The notice needs both
  "this Save changed it" and "it differs from what is in force", so going back
  says nothing. No list of contests. Used by Preferences (one box, shared with
  the loggers' notice in `ApplyNow`) and the Setup Wizard's result page; This
  contest's values has its own "takes effect" column. **Only a restart reopens
  the log**: File > Open Log answers "already open" for the open one.
  - **A new abstract method on `TExchangeMessageWriters` needs an arm in
    `TExchangeSetNoted` there too.** FPC compiles a class that lacks one, and
    `FoundContest` then raises: a DX station could not create a Texas QSO Party
    log (2026-12-24). `Test_WhichContestsKeepAnExchange` walks every contest as
    a DX entrant now.
  - **AND THE LOG GOES ON TAKING THAT EXCHANGE** (NY4I, 2026-12-24).
    `ActiveContest` is handed the station at every request, so a new callsign
    changed what was accepted at once. `uOpenLogExchange.HoldOrReleaseStation`
    (called by `uSettingsEffects` for MY CALL, MY COUNTRY and MY CONTINENT) holds
    the callsign, country and continent the log was opened with in
    `uContestFactory.CurrentStation` while the choice would differ, and lets go
    when it would not.
  - **AND EVERY OTHER VALUE THE EXCHANGE DEPENDS ON** (issue 592; NY4I,
    2026-12-30: "hold the original values until the restart"). A branch number
    changed with the log open was recorded and not sent. The held value lives in
    `TMySettings.HoldForOpenLog`, so `Resolved*` gives one answer to the keyer,
    the QSO and the export. **`Resolved*` is what is in force;
    `ResolvedAtNextStart` / `HasContestOverride` are the settings** -- an editor
    reads the second. Only values that change the exchange are held; a grid the
    contest does not send, or a name sent as `{MY_NAME}`, is live at once. Every
    `My.*` setter raises `Changed` for this: a new station value needs a raising
    setter too. `uProgramMain` records the opening values again after start-up,
    because the zone is derived after `FoundContest`.
    `Test_592_WhatIsRecordedIsWhatIsSent` walks every contest and value.
    **`CurrentStation` is for a contest's rules; `StationInSettings` is where we
    are**: what a QSO records (`LogStoreCurrentMyFacts`) and what the next start
    would choose read the second. `FoundContest` forgets the hold as its first
    act.
- **MY STATE may be `DX`** (`uStationFieldCheck.IsAcceptableState`): New Contest
  takes it from a DX entrant in a QSO party, and a field that fails its check
  stops the whole Station page from being saved.

## A saved change reaches live state by ONE of three routes (issue 487, 2026-12-23)

- **The setter raises it and `uSettingsEffects` has an arm** -- right for a value
  that is harmless half-typed. **AN ARM WITHOUT A RAISING SETTER IS DEAD CODE
  AND NOTHING SAYS SO**: check for `write SetXxx`, not `write FXxx`, before
  believing one. Eight arms were dead that way (issues 487 and 528), among them
  ALERT COLOR's, whose color was never used at all. **`uTestLiveSettings.
  Test_EveryEffectHasASettingThatReportsAChange` reads this unit's source and
  fails on one**; the `BandMap.` group arm has a short list of members that may
  stay silent, because Preferences asks the map to redraw at each Save.
- **A value a window shows BEFORE the settings load needs its own early read**:
  `StartupUILanguage`, `StartupMacAppearance`, and `StartupAlertColor` for New
  Contest's refusal box (`uSettingsEffects.ApplyAlertColorToken`).
- **An `ApplySettings` called once by `TPrefsForm.SaveStore`** -- for anything
  that opens a socket or a port, because a Save writes the settings of a group
  one after another and the server should open once, with all of them. WSJT-X, the
  N1MM listener, UDP broadcast, rotators, external loggers and the TCI server are here.
- **Read `Settings` at the point of use**, with no copy at all.

**QTC ENABLE** raises `Qtc.Enable`; the arm runs `MainUnit.SetColumnsWidth` and
`uColumnHeaders.RebuildLogColumnsInOpenWindows` (every `TLogGrid` on an open form).

**The three CW session values are copied TWICE at start-up**, by
`LogCfg.StartCWSessionFromSettings`: in `ReadInConfigFile`, and again inside
`InstallSettingsEffects` as the gate opens, because the contest log replays its
stored CODE SPEED / CW ENABLE / STEREO PIN HIGH in between. The New Contest queue
was never affected: it is applied before the common-messages read makes the first
copy. `InstallTokenEffects` now SHUTS the gate, so a test that ran
`InstallSettingsEffects` can put it back. Pinned by `uTestLiveSettings`.

## Trying a station value out (issue 594, 2026-12-31)

`Settings.My.TryOut` lays one value over the resolved ones until `EndTryingOut`, for a
preview. Nothing is stored and no change is raised. Always pair them in a `try..finally`.

## Coordinate with

`radio-factory` (the radio library, define-many/activate-one) · `serial-port-io`
(`SERIAL n` vocabulary) · `lcl-ui` (Preferences is a designed form) ·
`contest-factory` (the `.cfg` destination).
