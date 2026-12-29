# Running the translation tools

Quick reference. Every command runs from `C:\tr4w-d12`.

For the translator round-trip see [`TRANSLATION_HANDOFF.md`](TRANSLATION_HANDOFF.md);
this is just how to drive the scripts.

---

## Before you start

**Python** — any 3.x on the PATH. No packages to install.

**LibreTranslate** — only needed for seeding. Default `http://localhost:5000`.
Check it is up:

```powershell
python -c "import urllib.request;print(urllib.request.urlopen('http://localhost:5000/languages').status)"
```

**Language codes are TR4W's own three-letter names**, not the two-letter tags in the
file names:

| | | | | | | | |
|---|---|---|---|---|---|---|---|
| ENG en | ESP es | GER de | RUS ru | UKR uk | CZE cs | ROM ro | SER sr |
| MNG mn | POL pl | ITA it | FRA fr | CHN zh_CN | DUT nl | POR pt | JPN ja |
| KOR ko | FIN fi | SWE sv | DAN da | GRE el | PTB pt_BR | | |

---

## Seed a language with machine translation

The one you asked about. Fills every empty entry with a draft, marked "Needs work".

```powershell
python tools\i18n\mt_seed.py --lang POL --dry-run     # see what it would do
python tools\i18n\mt_seed.py --lang POL              # do it
```

Takes roughly **one second per entry** — about 11 minutes for a full language, since
it sends one string per request rather than batching (batching misaligned entries).

**It cannot damage finished work.** It only touches entries that are **empty** --
anything with text in it, reviewed or not, is left alone. (It used to require "Needs
work" as well; Poedit strips that flag from empty entries on save, so it keys on empty
alone.)

**It writes nothing `po_lint` would reject.** Every draft is checked with
`po_lint.draft_defects()` -- the same function `po_lint` itself uses -- and dropped,
not written, if its line breaks, tabs or `%s`/`%d` sequence differ from the English.
The dropped entries are listed at the end of the run with the reason. This is what
LibreTranslate does to a multi-line message: it flattens the line breaks
(`SImportMyFactsQuestion`, 2026-10-19, all 19 languages, issue #92). A dropped entry
stays empty, and an empty entry is a visible to-do.

**Accelerators never reach the engine** (2026-11-02). Sent as `&amp;Copy`, the
models returned `" Copy` (es), `>` (it), `och kopia` (sv) and `& Gem` (da). In the
`tr4w_` catalogues `mt_seed` now takes the one `&` out before sending, and puts it
back before the same letter if the translation has it -- at a word start if it can,
never inside a `%s` -- or leaves the draft with **no** accelerator if it has not
(a caption without one still works; one with a stray `&` does not). Japanese, Korean
and Chinese get `(&X)` after the word. A literal `&&` travels as an `<nm>` element
and comes back doubled. Every draft must also pass `po_lint.accelerator_defects()`:
one `&` or none, no space after it, no `&` the English lacks, no broken `&&`, no
quote or bracket where the `&` was. Not with `--catalog help`: there an `&` is part
of a command name (`AUTO S&P ENABLE`). Pinned by `test_mt_seed.py`.

**It does not catch an unrelated answer.** The Korean model answers short captions
with website boilerplate (`오시는 길` "directions" for `E&xit`, `사이트맵` "sitemap"),
and no rule can tell that from a translation. Read what a seed of `ko`/`ja` wrote,
and clear and mark the junk with the marker below.

**To keep an entry out for good**, put a translator comment on it:

```
# mt-seed: skip -- 2026-10-19, the engine flattens its line breaks
#: uappstrings.simportmyfactsquestion
msgid "..."
msgstr ""
```

It is never seeded, and `--reseed` never clears it. Write the reason after `skip`.
A `# ` translator comment is the kind gettext tools keep: `msgmerge`, Poedit, Weblate
and `pofile` all carry it through. Do **not** use `#.` -- that is the template's, and
the next merge rewrites it. Without the marker, an entry you clear because its draft
was bad comes straight back on the next run, because empty is what `mt_seed` fills.

Do **not** use `--reseed` unless you mean it — that clears drafts that already have
text, including any a person typed and left flagged.

Seed everything that is empty:

```powershell
python tools\i18n\mt_seed.py --lang ALL
```

**After a change, seed only what the change touched** (2026-11-01). Every catalogue
carries about 50 empty entries left empty on purpose or by an earlier refusal (840
in `sr` and `mn`, which the engine does not offer), and a plain run fills all of
them. `--only` names an entry by its identifier (msgctxt or `#:`), is repeatable,
and keeps every other gate:

```powershell
python tools\i18n\mt_seed.py --lang GER --only tprefsform.lblappearhint.caption --dry-run
```

**A string was REWORDED** -- same identifier, new English. LazUtils finds a
translation by identifier alone, so the translation of the OLD English ships under
the new until the catalogues are told. `po_merge` does that (issue 144, 2026-12-29).
Make a complete template of the unit or of the forms (*Refresh the catalogues*,
below), then:

```powershell
python tools\i18n\po_merge.py --pot <scratch>.pot             # dry run: lists what was reworded
python tools\i18n\po_merge.py --pot <scratch>.pot --apply     # NOT --add-only, which only reports it
```

| the entry held | after |
|---|---|
| a translation (reviewed, noted by a person, or the text of the language's legacy table) | kept, fuzzy, with the old English on a `#| msgid` line and a dated `# ` note |
| a machine draft | cleared; the run prints the `seed_all.ps1 -Only` line for each |
| two names, one of them reworded | that name moves to a new entry of its own; the other keeps the translation |
| English that another entry now has | its names join that entry, and the old text stays in a `#~` block |

An entry whose `msgctxt` is only one of its names cannot be split by the tool; it is
listed for a person. A whitespace or URL-form change counts as a rewording, so a
draft is cleared for that too. A plain `--apply` also deletes obsolete entries that
hold no translator's text: read the dry run.

**A string was REMOVED** from the program. Its entry stays live in every catalogue
until it is retired. Every `po_merge` run reports it (*LEFT THE SOURCE*) for the
units its template names. To retire, build the program, then:

```powershell
python tools\i18n\po_prune.py --rsj-dir build-out\app-x86_64-win64            # dry run
python tools\i18n\po_prune.py --rsj-dir build-out\app-x86_64-win64 --apply
```

It marks the entry obsolete (`#~`) with a dated note and deletes nothing. An entry
that another live string shares only loses the removed name from its `#:` lines. It
lists everything that has left the program, not only today's change.
`po_merge --pot <template> --retire --apply` does the same for one template's units.

**BOTH REFUSE A TEMPLATE THAT DOES NOT MATCH THE SOURCE**, because a string missing
from an old template looks exactly like a removed one. `po_source.py` compares the
two and prints where they differ. `tr4w_laz.pot` differs in 1,614 places and a
hand-made template of two strings lacks the rest of its unit, so with those `po_merge` only
adds. For `po_prune` it means: build first. `test_po_retire.py` pins all of this.

**The help catalogues do this for you.** `python tools\i18n\ini2po.py` merges the
English ini into every `i18n\help_*.po`: a reworded msgid keeps a human
translation (fuzzy, `#|` previous msgid, dated `# ` note) and clears a machine
draft, and the run prints the `mt_seed --catalog help --only ...` line per
language for what it cleared or added empty. Run those, then `po_lint --all`.
`--catalog help` keeps command names and `TRUE`/`FALSE` English (masked as
`<nm>` elements; a draft that loses one is dropped). A new language:
`ini2po.py --new-lang JPN`, then `mt_seed.py --lang JPN --catalog help`.

---

## Check a catalogue

Run this on anything before you trust it — especially a file back from a translator.

```powershell
python tools\i18n\po_lint.py i18n\tr4w_pl.po
python tools\i18n\po_lint.py --all
python tools\i18n\po_lint.py i18n\tr4w_pl.po --fix    # only repairs the harmless case
```

Catches a changed `%s`, a dropped line break, and entries left empty but no longer
flagged. Non-zero exit means a real defect.

**A line break is compared as a break, not as its bytes** (2026-11-03): CR, LF, CRLF
and LFCR each count as one, so a translation writing `\n` where the English has `\r`
passes, while one that drops or adds a break still fails. That matches what ships --
see the `\r` note under [Put translations into the program](#put-translations-into-the-program).
`tools\i18n\test_po_lint.py` pins it.

It also fails a catalogue whose `TC_TRANSLATION_AUTHOR` is the English msgid (`N4AF`),
**fuzzy or not**, because fuzzy entries ship. That entry is the About box's
"<language> translation by <author>" credit: name and callsign of the translator
(never an email), `(SK)` after a silent key's callsign, and **empty or `LibreTranslate`
for a machine translation**. The About box then says LibreTranslate and adds
`TC_TRANSLATION_CORRECTIONS` ("Corrections are appreciated."). The unit test
`uTestUILanguage.Test_NoCatalogueCreditsTheEnglishAuthor` pins the same rule against the
embedded catalogues, which is the copy that gates a build (2026-10-16).

It also fails an entry whose English is **not language** -- `F1`, `8`, `...` -- because
nothing should have offered it to a translator. `pofile.is_translatable` is the rule;
`po_merge --apply` removes such an entry while its msgstr is empty (2026-10-21).

**`pofile.is_translatable` is the ONE rule, and every tool asks it** -- `po_merge`,
`pas2po`, `po_backfill`, `po_lint` and `mt_seed`. Besides those shapes it holds a
**named list**, `pofile.INVARIANT_NAMES` (2026-11-02, NY4I): `OK QTH DX CW PTT RIT XIT
WPM SCP CTY.DAT TR4W MMTTY LPT SH/50 X-QSO IOTA IOTA: INH S&P`, matched against the
WHOLE msgid as written, one `&` ignored. Named, never a shape: `CONTEST` and `SPLIT`
are words. `m`, `s`, `ms`, `Hz`, `UK` and `CIS` are deliberately absent -- units and
country names that languages write their own way. Add a name there and in
`test_is_translatable.py` together. `po_backfill` used to keep its own copy
(`INVARIANT_WORDS`): `66ef7f8f` removed `OK`/`QTH`/`DX`, and the `.lfm` harvest added
their caption entries back the next day (`f8a1f2e8`), because it never saw that list.
`mt_seed` refuses a little more on top (a URL, a
control-name placeholder, text without two consecutive letters) -- that is a
decision about MACHINE drafts, not about what belongs in a catalogue.

A **reviewed** translation of a named msgid that differs from the English is never
removed by a tool; it waits for NY4I. `po_lint --all` prints each one as NOT LANGUAGE,
and `test_is_translatable` allows exactly that and nothing else.

**The accelerator check** also catches what it used to miss: two `&` in one
translation (`Press &E ... S&P` gives the control two), and a literal `&&` broken
into `& &` or a lone `&` (`Mode de recherche & & ponce`). Rewording the `&&` away
(`Buscar y atacar`) is not a defect.

**There is no English catalogue to lint** (2026-10-21): English is the msgid, and
`tr4w_en.po` was deleted. No catalogue is exempt from any check any more.

---

## Refresh the catalogues after the program changes

Only needed when forms or strings have changed.

**New or changed FORM captions? No IDE needed (issue 145, 2026-11-15).**
`tools\i18n\lfm_harvest.py` reads every `.lfm` under `tr4w\src` (not the IDE's
`backup\` copies, not `uServerForm` -- `tr4wserver` loads no catalogue) and
writes the same `t<formclass>.<control>.<property>` entries the IDE's `.lrj`
gives. Write it to a **scratch** template, then merge additively:

```powershell
python tools\i18n\lfm_harvest.py --pot <scratch>\lfm.pot
python tools\i18n\po_merge.py --pot <scratch>\lfm.pot --add-only           # dry run first
python tools\i18n\po_merge.py --pot <scratch>\lfm.pot --apply --add-only
```

The template carries no `msgctxt`, so a caption whose English is already a live
entry with none (`Cancel`, the `SEditQSOMy*` labels) JOINS that entry (issue
156) and shares its translation, instead of making a duplicate. A caption the
`.lfm` itself marks as a placeholder -- its own control name (`lblHeading`), or
`(assigned at run time)` / `(set at run time ...)` -- is not harvested.

**THE GATE: `Lint-LFMCatalogue` (Run-Lints).** It runs
`test_lfm_harvest.py`, then `lfm_harvest.py --check`, which FAILS when a
harvested caption has no entry in some `i18n\tr4w_*.po` (an empty fuzzy entry
counts) and prints the two commands above. It also WARNS for each caption
reworded in the `.lfm` since its entry was written -- see "A string was REWORDED"
above for the fix -- and since 2026-11-16 the COUNT of those warnings has a
ceiling (`$REWORDED_CEILING` in the script, 11, ratchets down only; the script
names the three whose meaning changed). On 2026-11-15 the check found 60 captions
in no catalogue (nine forms had never been saved in the IDE, so had no `.lrj`)
and 11 rewordings.

**`Lint-PoSpecifiers` (Run-Lints, 2026-11-16)** runs `po_lint.py --specifiers`:
only the format-specifier rule, over every `i18n\tr4w_*.po`, ceiling 0, with a
floor on catalogues and entries compared. Four entries had lost a specifier
(two Ukrainian, two Mongolian) and the check existed but gated nothing. The
Mongolian fixes added the missing `%s` as a parenthetical and want a Mongolian
reader.

The IDE route still works and is no longer needed for the `.lfm` half:

```powershell
# Regenerate the template -- LAZARUS IDE ONLY, lazbuild cannot do this.
# Open tr4w\tr4w.lpi, Project Options -> i18n, tick "Resave forms with
# enabled i18n", then Run -> Clean up and Build.
python tools\i18n\po_merge.py --pot tr4w\languages\tr4w_laz.pot --apply --add-only
```

**Only new RESOURCESTRINGS? No IDE needed.** FPC writes a `.rsj` for every unit
with resourcestrings on every build (`build-out\app-x86_64-win64\uAppStrings.rsj`),
and Lazarus' own `updatepofiles` turns one into a template. Write it to a
**scratch** file, never to `tr4w_laz.pot`, one template per unit
(`uAppStrings`, `uSettingsCaptions`, `uLCLFormHelpers`, `uTR4WStrings`, ...):

```powershell
New-Item -ItemType File <scratch>\uappstrings.pot -Force     # it refuses a missing .pot
C:\Lazarus\tools\updatepofiles.exe build-out\app-x86_64-win64\uAppStrings.rsj <scratch>\uappstrings.pot
python tools\i18n\po_merge.py --pot <scratch>\uappstrings.pot --add-only          # dry run first
python tools\i18n\po_merge.py --pot <scratch>\uappstrings.pot --apply --add-only
pwsh -File tools\i18n\seed_all.ps1 -Catalog tr4w -Only uappstrings.<name>          # one run per new phrase
```

**The last line is part of adding a phrase** (NY4I, 2026-12-28): it drafts the
phrase in the 19 languages LibreTranslate has. Read the drafts, correct one that
says something else, and leave them fuzzy.

**Use `--add-only` for this.** A plain `--apply` also brings reworded English up
to date, seeds a new entry from a same-English translation elsewhere in the file,
and deletes third-party strings, empty not-language entries and obsolete (`#~`)
entries. Since 2026-12-29 it never deletes one that holds a translator's text
(issue 144). `--add-only` adds every new entry fuzzy with an empty `msgstr`,
deletes nothing, and only reports what was reworded or removed.

**`updatepofiles` gives an entry a `msgctxt`** (`uappstrings.seditqsomycall`)
when two resourcestrings in the same unit share their English (`Call`, `Edit...`,
`Year`). That keeps the pair distinct for gettext, so it does not create the
duplicate described below.

**THE GATE: `tools\i18n\po_coverage.py` (issue 291).** `Build-Tests.ps1` runs it
straight after its compile, on the `.rsj` files that compile wrote, and FAILS the
build when a TR4W unit's resourcestring has no `<unit>.<name>` entry in some
`i18n\tr4w_*.po` (an empty fuzzy entry counts as present). Before it, 85 strings
in four units were in no catalogue and showed English in every language. It
fails closed (exit 2) on no `.rsj`, no names or no catalogue. By hand:
`python tools\i18n\po_coverage.py --rsj-dir build-out\tests-x86_64-win64`.

**Never point `updatepofiles` at `tr4w\languages\tr4w_laz.pot`.** It deletes
every template entry that is not in the files it was given
(`translations.pas` `UpdatePOFile` -> `RemoveTaggedItems(0)`), and the form
half of that template comes from `.lrj` files that only the IDE writes when it
resaves forms -- so it would strip every `.lfm` caption out of the template.
The `.lfm` half comes from `lfm_harvest.py` (above).

**An `--apply` is lossless since 2026-10-18.** Before that, every catalogue
rewrite -- `po_merge`, `po_lint --fix`, `po_rekey`, `po_prune`, `po_dedupe`,
`mt_seed` -- went through a `pofile.write_po` that rebuilt the file from parsed
fields, dropping every `# ` translator comment and replacing the header (4-5
lines per catalogue, 36 in Polish, G0DVJ's Poedit header among them). It now
writes unchanged entries from their own text, and
`python tools\i18n\test_pofile.py` fails if any catalogue does not read and
write back byte-identical. Check `git diff --numstat i18n` after an `--apply`:
an add-only merge is additions and no deletions.

**A merge can still add a DUPLICATE (issue 153, 2026-11-02).** `po_merge` knows
an entry by its identifiers, so a new resourcestring whose English is already a
form caption (`uappstrings.snetmenuconnect` beside
`tfrmtelnet.btnconnect.caption`, both `Connect`, both with no `msgctxt`) is added
as a second entry with the same `(msgctxt, msgid)`. msgfmt rejects that, and
Weblate shows the first copy but saves into the second. Appending a uAppStrings
entry by hand does the same. After either, run
`python tools\i18n\po_dedupe.py` (dry run, then `--apply`): it folds each pair
into one entry carrying every `#:` identifier, keeps the copy with text, then
the reviewed one, then the `uappstrings.` one, and quotes any text it drops in
a dated `# ` comment. `test_po_dedupe.py` fails while any catalogue holds one.

---

## Put translations into the program

```powershell
powershell -File tr4w\build\Build-App.ps1     # regenerates res\tr4w_languages.res itself
```

**`Build-App.ps1` and `Build-Tests.ps1` regenerate `res\tr4w_languages.res`
automatically** (2026-10-16; before that nothing ran `Make-LanguageRes.ps1` and
two catalogue commits never reached a binary). The trigger is CONTENT, not file
times: `res\tr4w_languages.res.inputs` records a sha256 per `i18n\tr4w_*.po` plus
the generator, and the build recompares them (~0.1 s when current, ~3 s to
regenerate; the output is byte-identical for identical inputs). A failure to
regenerate FAILS the build. **After changing a catalogue, build once and commit
the `.res` AND the `.inputs` together** — the Linux and macOS builds cannot run
the generator, so `build/check-language-res.sh` (stage `languages` in
`build-unix.sh`) FAILS them if the committed pair does not match the
catalogues. You can still run `Make-LanguageRes.ps1` by hand; do so after a
Lazarus upgrade, whose `lclstrconsts` catalogues are embedded but deliberately
not hashed.

Unreviewed ("Needs work") entries ARE embedded since 2026-09-21, with their
`#,` flag stripped in the shipped copy only; the `.po` keeps its marker.
`Make-LanguageRes.ps1 -ReviewedOnly` is an experiment, not a setting: the next
build puts the default back (the stamp's `mode` line no longer matches).

**The shipped copy says `\n` where the `.po` says `\r`** (2026-11-03). LazUtils'
`.po` reader decodes only `\t \n \" \\` (`lazutf8.pas:1044`); any other escape loses
its backslash and keeps its LETTER, so the `TC_` strings that break with
`#13` showed `willstrund` for `willst\rund`, in every language, English fallbacks
included. `Make-LanguageRes.ps1` rewrites `\r` and `\r\n` as `\n` while trimming
(escapes are read left to right, so `\\r` -- a backslash and an r -- is left
alone), and **fails** if a `\r` escape survives into the output. **Leave the `\r`
in the `.po` files**; it is the reader's limit, not a catalogue defect. LazUtils
turns `\n` into the platform line ending, so on Windows a translated message
breaks with CRLF where the English uses a bare CR. The unit test
`uTestUILanguage.Test_ALineBreakSurvivesTheEmbeddedCatalogue` checks every
embedded language; three reviewed translations written on one line (es
`TC_THEREWERECALLS`, ru and uk
`TC_ENTERYOURPRECEDENCECHECKSECTION`) are exempted by name until a native reader
restores the break, and an exemption that no longer applies fails.

Check it worked:

```powershell
cd tr4w\target
..\..\build-out\app-i386-win32\tr4w_fpc.exe uitest.cfg --lang pl
```

`tr4w\target\tr4w.log` says which catalogue was used:

```
UI language: "pl" selected by <source>, loaded from the embedded catalogue
UI language: none loaded; using the compiled-in English
```

---

## See whether the text fits

A translation is routinely 20–40% longer than the English the layout was drawn for,
and the first anyone usually knows is a clipped caption in a screenshot. This asks
the program itself, in every language:

```powershell
cd tr4w\test\ui
.\Sweep-TextFit.ps1                 # every language
.\Sweep-TextFit.ps1 -Lang de,pl     # just these
```

Findings land in `build-out\textfit-sweep.csv`. Measured 2026-08-28: **45 clipped
captions in German Preferences alone.**

Three things about it are worth knowing, because each one produced a wrong answer
before it was understood:

- **It defuzzes first, into the exe's own directory.** ~~The shipping catalogue has
  every "Needs work" entry dropped~~. That premise has been stale since 2026-09-21: the
  embedded catalogue ships "Needs work" entries too. Note also that `po_defuzz --install`
  writes beside the exe, while on Windows a loose file is looked for under the working
  directory. Whether the sweep's copy is the one actually loaded has not been checked;
  the log line says which was used. The defuzzed copy is for measurement only — the words in it
  are unreviewed machine output. *Layout truth, not language truth.* **Since 2026-11-24 the
  sweep deletes the copies it installed** (in a `finally`, success, failure or Ctrl-C), and it
  refuses to start if its `languages` folder already exists; `-SkipInstall` installs and
  deletes nothing. A loose `languages\<lang>\tr4w.po` overrides the embedded catalogue for every
  run that finds it — 21 forgotten copies hid every translation fix for three months — so the
  program now logs it as a WARNING with the file's date and shows a notice once its window is up
  (`SLanguageFileOverrides`). A copy installed by hand is yours to delete.
- **It measures from inside the program**, not by walking the window tree. A `TLabel`
  is a `TGraphicControl` with no window handle, and most captions in the converted
  forms are labels — which is why the older `Test-TextFit.ps1` reported nothing
  clipped in German. Prefer this one.
- **A zero means something now.** Each form logs how many captions it *measured*
  beside how many failed, so "no findings" can be told apart from "nothing was
  looked at". Until 2026-08-28 they were the same output, and that is how the audit
  managed never to measure a single converted window.

It cannot see anything *painted* rather than placed — the main window's own elements,
owner-drawn list items, grid cells. Those still need eyes.

---

## Add a new language

**Order matters.** The two halves of the catalogue live in different places, and step 1
*replaces* the file rather than merging.

```powershell
# 1. the 383 legacy TC_ strings, from the English table
python tools\i18n\pas2po.py --new-lang FIN --code fi --language-name SUOMI

# 2. the 661 form and resourcestring entries, from the template
python tools\i18n\po_merge.py --pot tr4w\languages\tr4w_laz.pot --apply --add-only

# 3. optional
python tools\i18n\mt_seed.py --lang FIN
```

Done the other way round the language silently ends up with 383 entries instead of
1044, missing every form string.

`--code` and `--language-name` are only needed the first time; after that the language
is in `i18n\languages.json` and `--lang FIN` is enough.

---

## What each script does

| script | |
|---|---|
| `mt_seed.py` | machine drafts for empty entries, always marked "Needs work" |
| `po_lint.py` | checks placeholders, line breaks and entry state |
| `po_merge.py` | adds new strings to every catalogue; brings a reworded English up to date without losing a translation; reports removed strings, and `--retire` marks them `#~`; never adds -- and drops when empty -- an entry that is not language (`F1`, `8`, `...`). `--add-only` adds empty entries and changes nothing else |
| `po_coverage.py` | the gate: fails when a TR4W resourcestring (read from a compile's `.rsj` files) has no entry in some catalogue; run by `Build-Tests.ps1` |
| `lfm_harvest.py` | the `.lfm` half without the IDE: `--pot` writes a template of every form caption for `po_merge --add-only`; `--check` is the gate (`Lint-LFMCatalogue`) that fails when a caption has no entry in some catalogue and warns on a reworded one |
| `test_lfm_harvest.py` | pins the `.lfm` reading behind those identifiers (collection items, `+` continuations, `#13#10`, placeholders, `backup\` skipped) and that `--check` fails closed |
| `pas2po.py` | creates a new language (`--new-lang`). Never writes English, which has no catalogue |
| `po2pas.py` | `.po` → language tables; refuses anything still "Needs work" |
| `pas2res.py` | English tables → `uTR4WStrings.pas` resourcestrings |
| `po_rekey.py` | adds the run-time identifier beside the `msgctxt` key |
| `po_dedupe.py` | folds entries sharing `(msgctxt, msgid)` into one, keeping every identifier; never touches an entry with its own `msgctxt` |
| `test_po_dedupe.py` | pins its tie-break and that no catalogue, help catalogue or `tr4w_laz.pot` holds a duplicate |
| `po_prune.py` | marks entries obsolete (`#~`, text kept) when their string has left the program, judged by a build's `.rsj` files and every `.lfm`; refuses a harvest that does not match the source |
| `po_source.py` | shared: what the source declares, and whether a template matches it. Not run directly |
| `test_po_retire.py` | pins retiring and rewording (issue 144): one removed string retires exactly that key in copies of every real catalogue, and no translator's text is lost |
| `ini2po.py` | help INIs → `help_*.po`: reads the inis, never writes them, and MERGES into every existing help catalogue (the `.po` is the master; `test_ini2po.py`). `--new-lang` creates one. **Kept, but the help INIs left the tree 2026-12-19, so it has no input; `help_*.po` is the source** |
| `test_ini2po.py` | pins that merge: nothing lost, fuzzy never cleared, reworded English handled, and `ENGLISH_CORRECTIONS` (English corrected in `help_en.po` that the frozen ini still has wrong) matching `help_en.po` |
| `test_po_merge.py` | pins that a new identifier whose `(msgctxt, msgid)` is already live JOINS that entry instead of duplicating it (issue 156) |
| `test_pas2res.py` | pins the reference scan behind `pas2res --unreferenced` (comments stripped, strings kept, itself and `backup/` skipped) and that the emitting rule is unchanged |
| `po_defuzz.py` | a copy with the "Needs work" flags removed, for testing only |
| `salvage_lossy.py` | recovers what it can from a lang file that decodes under no codepage (CHN) |
| `pofile.py`, `pasconsts.py` | shared readers — not run directly. `pofile` rewrites losslessly |
| `test_pofile.py` | the gate on that: every catalogue must read and write back byte-identical |
| `test_is_translatable.py` | pins `pofile.is_translatable`, and that no catalogue holds an entry that is not language |

---

## If something looks wrong

**A translation does not appear.** ~~Almost always still marked "Needs work" — the
program refuses those deliberately.~~ Since 2026-09-21 "Needs work" entries ship, so check
these instead:
- Was the `.res` rebuilt and committed? `res\tr4w_languages.res.inputs` must match.
- Is a loose `languages\<lang>\tr4w.po` overriding the embedded copy? A loose file keeps
  the fuzzy gate.
- Is the string in the catalogue at all? A caption added since the last IDE save is not
  (issue #145), and new resourcestrings are not until they are merged.

**Nothing at all appears.** Check the log line above. If it says the language loaded and
you still see English, the string is probably in no catalogue: see the issue #145 case
above, and the `po_merge` step under *Refresh the catalogues*. ~~the 383 `TC_` set and the
tool-window titles~~. Both have been translatable since the `uTR4WStrings` cut-over
(2026-08-27) and the `TMainMenu` (2026-09-07). See
[`ADDING_A_LANGUAGE.md`](ADDING_A_LANGUAGE.md) section 6.

**A stale translation appears.** A loose `.po` overrides the embedded one. On Windows it
is looked for under the **working directory** (`uAppPaths.DataFilePath`), so with the
recipe above check `tr4w\target\languages\<lang>\tr4w.po` and delete it.
~~`build-out\app-i386-win32\languages\<lang>\tr4w.po`~~

**`unknown LANG`** — the three-letter name is not registered. Pass `--code` once, as in
*Add a new language* above.
