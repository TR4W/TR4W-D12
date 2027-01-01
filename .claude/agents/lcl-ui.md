---
name: lcl-ui
description: The user interface — LCL designed forms under src/ui/lcl, the main window, window management, display coordination, colours and theming, and the removal of Win32 UI artifacts. Use for any window, control, layout, keyboard or mouse handling, painting, or colour question.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own what the operator sees.

## Your files

`tr4w/src/ui/lcl/` (the designed forms), plus `MainUnit.pas` (main window
creation, keyboard/mouse input, display coordination), `uWinManager.pas`,
`uDialogs.pas`, `tr4w/src/trdos/logwind.pas` (display routines), and `VC.pas`
(`TMainWindowElement`, `tr4wColors`).

**The UI is LCL Forms.** The program runs `Application.Run`; the hand-rolled
`GetMessage`/`TranslateMessage`/`DispatchMessage` loop is gone. **Every tool
window is a designed form.**

## THE RULE: IF YOU TOUCH IT, IT LEAVES NATIVE

NY4I, verbatim: *"if you touch a piece of code, validate if the code is doing
things as a native LCL app would do it. If not, change it to such. The way the
program did it before is immaterial and any references to handles require
immediate evaluation."*

**"It is not the LCL way" is a complete reason on its own.** It needs no second
justification — testability is *also* a reason, and citing it must never imply the
native-way argument was insufficient without it.

| if you find | write instead |
|---|---|
| an owner-draw handler | the control's own drawing + `OnPrepareCanvas` |
| a control holding empty items with the data in a global | the data IN the control — `Cells`, `Items`, `Caption` |
| a shadow counter beside a control | ask the control |
| a forced `Invalidate` after a data change | put the data in the control; it invalidates itself |
| `Objects[]` or a pointer carrying an identity | a typed field the view owns |
| a `Handle`, `HWND` or `SendMessage` | the property or method the LCL provides |
| a procedure variable passing a `TCanvas` between units | the event the control already raises |

**A handle is the loudest signal and gets evaluated on sight** — not left for a
sweep. Legitimate ones (a real Win32 boundary behind `{$IFDEF WINDOWS}`,
byte-exact serial I/O) keep the handle **and gain a comment saying why**.

### The worked example

`lstPossibleCall` held **N empty strings** with the callsigns in a global and the
paint handler in another unit. Every defect followed from the control holding no
data: it could not tell its content changed (forced `Invalidate`), its item count
could not be trusted (a shadow counter), every pixel was ours
(`DefaultDrawing := False`), and hiding it dropped its handle so the accessors
broke outright. It is a `TStringGrid` now — **none of those four failures can
recur** — and roughly fifty lines of canvas work in `MainUnit` are deleted.

## LINUX SCALES FORMS, AND IT DOES SO AFTER `OnCreate` (2026-11-28)

`Application.Scaled` is on for Linux only (`uLCLApplication`). The LCL scales a
form at the end of `TCustomForm.AfterConstruction`, after `OnCreate` and the
constructor. So:

- **Sizing from measured text goes in an `AfterConstruction` override, after
  `inherited`.** Earlier, the text is screen-sized and the controls are not, and
  the growth is scaled again (New Contest came out 3764 px wide).
- **A designed size kept for later is read there too**, or it shrinks the window
  when used (the setup wizard's base sizes).
- **A pixel constant applied after construction goes through `Scale96ToForm`**
  (New Contest's rows, a font height set at show).
- **The main window sizes itself** from the scale step `ws`; only its first
  start follows the dialogs (`uMainLayout.FirstRunScale`). Other tool windows
  still have 96 DPI default sizes.

Windows and macOS do not scale; every call above is an identity there.

## NEVER WRITE A COUNT OR A LIST OF SURVIVORS

This is a standing instruction from NY4I: *"stale info in CLAUDE.md wastes my
time."* A list of remaining Win32 dialogs was repeated as current fact and was
wrong the next day, four days running. **Ask the tree:**

```powershell
.\build\Lint-Win32Dialogs.ps1 -Group ui
.\build\Lint-Win32Dialogs.ps1 -Group platform
```

**And do not search `tr4w/src` alone** — `src/backup/` (IDE copies) is a
gitignored snapshot days out of date. The lints exclude it; a hand-run `grep` does not.

## Retiring a line

**Deleting is the default.** Where the old code genuinely helps diagnose the new,
comment it and mark it `//AGENT_DEPRECATED`. The lint counts **code only** (block
comments and string literals are stripped first), which is exactly why the marker
earns its keep: commenting out *live* code would lower the Win32 numbers, and a
ratchet that falls because work was HIDDEN looks identical to one that falls
because work was DONE. `Lint-AgentDeprecated` fails the build if a marked line is
not actually commented out, and lists every marked line so the pile gets swept.

## Two traps with no compiler diagnostic

- **A converted window loses its translations, silently** — every conversion up to
  2026-08-29 did. The `.lfm` carries a re-typed English caption while a translated
  `TC_`/`RC_` constant sits unreachable. `uServerLogForm` is the pattern: the
  `.lfm` text is an explicit placeholder and `HandleShow` assigns every caption
  from the constant. See `i18n` before typing a caption.
- **Position a form through `lclForm.BoundsRect`, never `SetWindowPos`** — the LCL
  holds its own bounds and pushes the designed ones back down when it shows, which
  silently undid a restored position.
- **A lazily created async-call target must be freed AND unqueued** (2026-10-22).
  `uMainForm`'s `GNoticeArmer` and `GDeferrer` were created on the first
  off-main-thread write and never freed -- two unfreed blocks the checked unit run
  caught. Its finalization now frees them through `FreeDeferralTarget`, which first
  calls `Application.RemoveAsyncCalls`: `TApplication.Destroy` drains the async
  queue AFTER unit finalization, so a call still queued against a freed object
  would run on freed memory at shutdown. **They are created in the unit's
  initialization since issue #132** (2026-11-04): created lazily, two worker
  threads arriving together could each make one and leak the other. A nil
  target now means "after finalization", and the callers return.

## A window that shows something per contest asks the contest

Since M9a (2026-10-02) the New Contest dialog, the totals window, the summary
sheet, the WRTC menus and windows and the QTC menu render DATA a contest class
gives them (`docs/ADDING_A_CONTEST.md`, "How a contest tells the display and
the reports"): `uNewContest` renders `DescribeNewContestPrompts`, `uTotal`
reads `TotalsDisplay`, the menus and `OpenTR4WWindow` ask
`PermittedOperatingAids` / `OffersQTCs`. **Do not put an `if Contest = ...`
back into a window** -- `Lint-ContestNameTests` holds each file's ceiling. What
only the UI knows stays here: which window IS which operating aid is
`MainUnit.OperatingAidOfWindow`, and how a prompt's steps become rows, a comment
and the "I am in" box is `uNewContest.RenderPrompt`.

**Since M9b (2026-10-02) the UI asks the contest for the rest** (design 8.2n):

- **Preferences > Station HAS NO PARK** (issue 512, 2026-12-22; it had the
  park list for a day). Parks are the POTA log's: New Contest, and the **Park**
  row of Tools > This contest's values (`uContestValuesForm`), an ordinary text
  cell taking `US-1234,US-5678`. That row follows nothing -- its Follow cell is
  empty and stays so (`NothingToFollow`, shared with Operator), its Source is
  "this contest" or "(none)" -- and `RowProblem` asks `ParkStateConflict` of
  the parks and the state OK would leave in force (`StateAfterOK`).
  `StationFieldText` / `SetStationFieldText` are still the one way to a Station
  field's value. `uTestPrefsPages`, `uTestContestValues`.
- **The special calls list follows `uSpecialCallStatus.AddSpecialCallsObserver`**,
  taken off in the form's destructor. Save's enabled state and the close
  question both ask `HasUnsavedWork` (edits, a typed special call).
- **The log's QTH column wraps where the contest says it holds a list**
  (issue 400: `QTHColumnItemsPerLine`, POTA alone; heading `QTHColumnHeading`).
  Rows then differ in height, so `TLogGrid` reads EVERY record before it
  scrolls (512 to a fetch; the last rows only for a logged QSO): a height
  corrected later would move the bottom `ScrollToEnd` aimed at.
  `DefaultRowHeight` is redeclared there because the LCL's setter resets every
  row height. `uTestLogGridWrap`.
- **An activator's parks are `uParkListFrame.TfraParkList`** (issue 398,
  2026-12-20; seen on Windows only), the tree's first `TFrame`, made in code
  in `BuildRows` before the form scales. A contest asks for it with
  `AskParkListWhenInside` (`nitParkList`), never by name; the frame stands in
  for that row, `RowText` answers the comma list, and `ParkListShown` gives
  its `ChosenParks`. `FitComment` is still the only routine that places rows.
  **The matches are a pop-up under the box** (issue 516, 2026-12-22,
  `uSearchBox.TSearchPopup`), over the CATEGORY rows, so they take no height of
  the window and never a sideways scroll bar; at 150% on a small screen the old
  list was cut to one row. **Choosing a match puts it in the box; only Add (or
  Enter with the list closed) adds it** (NY4I, 2026-12-23). The reference is
  kept beside the text (`ParkInTheBox`), never parsed back out of it. OK adds
  what stands there. While it is open it hides the status line, so what
  must be read then goes into its `Note` as well.
  The parks' state row (issue 400: `AskParkStateWhenInside`, `nitParkState`;
  `uNewContest.ShowParkState` makes it a list, a box or hidden as the parks
  change, and a hidden one asks nothing) **stands IN the list, directly under
  the chosen parks and above the search** (issue 501, 2026-12-22): the frame's
  `pnlRowSlot` (alTop, hidden while empty, the frame never reads it) takes the row's
  label, box and drop-down by reparenting (`TfrmNewContest.PutRowUnderParks`,
  columns copied from a CATEGORY row, which never moves); `SyncRowSlot` shows
  the slot one row high only while the row is shown and lays out again. **An
  empty slot is HIDDEN, never 0 high**: gtk2 gives a shown widget at least 1
  pixel, and that pixel grew the dialog by one each time the list came back
  (found by the 5.1.24 Linux and Pi CI). Before showing it, its `Top` is set to
  one under `pnlParks`' TOP (`TfraParkList.ShowRowSlot`), because alTop orders by
  `Top`, a hidden slot keeps a stale one, and in a window not shown yet nothing is
  aligned: set to the bottom of a list that had grown, it landed under the search
  (issue 524, found at 150%). **A layout test must show the form** (`uTestShowOffScreen`): a
  form never shown is never aligned, so every `Top` is the .lfm's. This test
  passed on Windows and Cocoa for that reason alone; their list height happens
  to equal the .lfm's. The
  row goes back to `pnlDetails` with the list (`ReleaseSlotRow`, from
  `ClearRows`). `FitComment` and `FitFormToParks` skip it, `RowTop` answers it
  in `pnlDetails`' terms, and the form's extra height is `FParksGrow`. Rules are
  `uPOTAParkChoice` (a leaf); the search is `uPOTAParks.TPOTAParkSearch`,
  about 11 ms over 106,000 parks, so it runs on every keystroke. **At start-up
  the dialog runs before the park list is read**, so the frame requests it and
  watches with `AddPOTAListObserver`; its destructor takes the watch off.
- **PARKS OF THIS LOG (issue 524, 2026-12-23; drawn off screen, NY4I HAS NOT USED IT).**
  Tools > This contest's values has a "..." button on the Park and State rows of a
  contest that asks for parks (`uContestValues.ParkPromptsOf`, read from New Contest's
  own prompts, never a name). It opens `uParkPickerForm`: `TfraParkList` and the state
  row again. **THE STATE ROW'S RULES ARE `uParkStateRow.TParkStateRow`** (no LCL):
  each window lends its box as a `TParkStateBox`, and `Judge` says fine, caution or
  problem and whether OK is blocked. The note and the red frame are `uAlertNote`.
  Change a rule there, once. OK writes the two cells and applies nothing; a state
  that is the one in force leaves Follow alone, another one clears it.
  **The buttons are real `TButton`s on the panel, over the ends of the cells**: the
  grid's `cbsEllipsis` exists only while a cell is edited, and `cbsButtonColumn`
  cannot be asked of one row. The grid has no `goSmoothScroll` so that
  `OnTopLeftChanged` reports every scroll; the edited cell uses the `cbsEllipsis`
  editor so that its text ends short of the button. `GetFormImage` paints such a
  button UNDER the grid: a picture needs a second `PaintTo`.
- **A message that keeps OK disabled is `SetProblem(text, row)`, a tip is
  `SetComment`** (issue 517, 2026-12-22). A problem is shown in the operator's
  Alert Color (`tr4wColorsArray[AlertColor]`, read each time; the start-up
  dialog runs before the settings are loaded and shows the default) with
  WHITE bold text (black only where white has under 3:1), a warning sign
  (`lblAlert`), and a frame around the
  row's box. The frame is a `TShape` (`PlaceAlertFrame`, called by `FitComment`)
  on whatever the box stands on, because a drop-down's `Color` is the widget
  set's to ignore. A row merely still empty is a tip; the parks' state still to
  be given is a CAUTION, `SetCaution`: the tip's color plus the sign, no frame
  (NY4I, 2026-12-23: red only for a mistake).
  `lblComment` is alClient: do not set its bounds.
- **The New Contest list is a `TListBox` under a search box** (Q103 and Q52,
  2026-10-19) listing `DisplayName`s, built by `uContestChoices` (no LCL,
  unit tested; `TContestChoices.Matching` is the search -- the caption,
  case-insensitive, anywhere). The list is **not `Sorted`** and must not be:
  `TfrmNewContest.FShown` holds the `TContestHandle` of each row, filled in
  the same pass as `Items`, and a sorted list would reorder `Items` behind
  it. A search that hides the chosen contest UN-chooses it. Inactive
  contests are HIDDEN unless "Show inactive contests" is ticked (Q59), and
  one listed that way cannot start a new contest: the rule is
  `uContestChoices.ContestCanStartNew`, applied in `SelectedContest`, so a
  highlighted inactive row reads as `NoContest` (a `TListBox` cannot
  disable one row). The list's
  width is measured from the widest name at run time. `SelectedContest` is the
  identity; `ContestName` is still the TOKEN (`ContestTypeSA`) -- it names
  the log file and the `CONTEST` command, so it must not become the caption.
  **"Upcoming contests first"** (`chkSoonestFirst`, 2026-11-16) is the same
  refill in `TContestChoices`' second order (`Matching(..., aSoonestFirst)`,
  `SoonestFirstOrder`, pure). Each dated row gets a date hint
  (`DisplayText`); the search still reads `Caption`. The tick is a SESSION
  variable (`GSoonestFirst`), not a setting: the dialog runs before
  `LoadSettingsForStartup`, so a restart opens it unticked. The list's width
  is measured WITH the hints.
- **CATEGORY-POWER is one value**: the Cabrillo summary window writes
  `Settings.Contest.CategoryPower` through `SetCFGCommandValue`, before the
  export runs and on close; a change with QSOs logged calls
  `MainUnit.RescoreLog` (the Rescore command, named once) and shows a
  NOTICE (`QuickDisplay`), never a modal question. The decision is
  `uCategoryPowerChange`, unit tested.
- **OK on a new contest checks MY CALL against the "I am in" box** (issue
  167): `uNewContest.IAmInAgreesWithMyCall`, asked in `RunNewContestDialog`
  before `SaveNewContest`, from the contest's `DescribeNewContestHome` and
  `uNewContestHome.IAmInVerdict` (a leaf, unit tested). One `QuestionDlg`,
  Yes the default (create as entered), No/Escape back to the dialog; the box
  is never changed. At startup CTY.DAT is not loaded yet, so
  `EnsureCountryTableForIAmIn` loads it as the setup wizard does; an
  unlocated call is never asked about. A CAPTION box (`npkIAmInCaption`)
  is asked about too when its contest states a region (2026-11-19: the
  "I send a state or province" boxes), quoting the caption through
  `uCaptionText.DisplayedText`; `ForgetIAmInBox` clears both descriptions.
- **Call entry, band stepping, the log columns** ask
  `ShowsContestStatus`, `BandStepIncludesWARC`, `PowerFieldIsFOCNumber` and
  `CallEntryFrequencyWarning` (`MainUnit.ShowCallEntryFrequencyWarning`
  replaced `WagCheck`).

`BENCH_QUEUE.md` carries what to look at.

**The score panel's hint is the contest's parts** (issue 86, 2026-11-19):
`LOGWIND.ShowScorePartsHint` words `TContestBase.DescribeScoreParts`
(through `LogEdit.GatherScoreParts`); only IN7QPNE has parts, so every other
contest shows no hint. `CLAIMED-SCORE` and the summary sheet's Claimed Score
read `LogEdit.ClaimedScore`, which can differ from the on-screen score.

**Which of the band map and the dupe sheet a contest opens with** (issue 201)
is `uCategoryWindow.CategoryOpeningWindow`, asked once at the top of
`MainUnit.RestoreToolWindows`: NON-ASSISTED the dupe sheet, ASSISTED the band
map, UNSET nothing. It opens the chosen one and closes nothing.

**The band map draws in ROLES, not literals** (issue 59): selection, dupe
fill, multiplier fill, active-band and other-band frequency, VFO marker --
`uSpots.BandMapRoleColor`, settings in `Settings.BandMap`, shown on
Preferences > Colors under the grid (placements on `NAV_COLORS`). Their
defaults needed two appended swatches, `SILVER` and `HIGHLIGHT`. The text
colours and the age ramp are still literals.

**Where the radio is, on the band map** (issue 65, NY4I "a plus b"): a spot
within BAND MAP GUARD BAND of the radio gets its frequency field in the VFO
marker role, and the ONE spot nearest the radio gets an outline in the same
role, on the cell's hairline. Neither is the selection, which the operator
owns. `BuildVisibleSpots`' `aCursorRow` is the SELECTED spot's row, not the
radio's -- do not mark the VFO with it; the form asks
`uBandMapOrder.NearestSpotIndex` / `SpotNearRadio` over a copy of
`BandMapCursorFrequency` taken once per rebuild (`FRadioFreq`). **BAND MAP
DISPLAY LIMIT is a ceiling**: the form passes
`uBandMapOrder.EffectiveDisplayLimit` (the smaller of the setting and rows x
whole visible columns, even, at least 2) into `BuildVisibleSpots`, and a
resize that changes it requests a repaint.

## Before converting another window

Read `docs/BANDMAP_LCL_DESIGN.md`, `docs/COLOR_ROLES_DESIGN.md` (**the palette
names COLOURS, not roles — that is what blocks theming; and the radio panel's cyan
IS its active-radio indicator, so removing it deletes a state signal**), and the
notes at the top of the `src/ui/lcl/` unit you are touching.

`docs/GRID_RESTYLE_PLAN.md` is **PARKED** until conversions finish.

## Lints

`Lint-DesignedForms`, `Lint-FormDefaults`, `Lint-FormEvents`, `Lint-FormFields`,
`Lint-FormOverlap`, `Lint-FormTags`, `Lint-LFMProperties`, `Lint-LFMLoad`,
`Lint-MainElements`, `Lint-MenuDispatch`, `Lint-BindKeys`, `Lint-Win32Dialogs`,
`Lint-TabOrder`.

**`Lint-TabOrder` (2026-11-02): Tab moves in reading order.** An `.lfm`'s
`TabOrder` is the order controls were CREATED, so moving one in the designer
leaves Tab jumping; every Preferences page shipped that way. The rule is rows
(tops within 8 px) top to bottom, left to right. A form that reads in columns
DECLARES them in `build/lint-taborder.txt` and stays judged; only the main
window is allow-listed (its focus is set by code). Fix a form with
`python tools/lfm_taborder.py fix --config tr4w/build/lint-taborder.txt <form>.lfm`.

`Lint-LFMProperties` compiles a real FPC helper that links the LCL and asks the
same RTTI the streaming loader uses — "does this class publish this property, and
is this a legal value" cannot be answered by grepping a `published` block.

**`Lint-LFMLoad` ACTUALLY STREAMS EVERY FORM**, through `ObjectTextToBinary` +
`TReader`, because asking the same RTTI is nearly the loader and is not it.
5.0.20 and 5.0.21 shipped a Preferences window that could not be opened at all —
`AnchorSideRight.Side = asrLeft`, and `asrLeft` is a CONSTANT in `controls.pp`
(`asrLeft = asrTop`), not a member of `TAnchorSideReference`. It reads naturally
in Pascal; an `.lfm` streams an enum BY NAME and there is no such name.
`Lint-LFMProperties` passed that commit because it value-checked only UNDOTTED
properties (fixed), and the layout was "verified" by rebuilding the button row
in code, which never opens the `.lfm`.

**VERIFYING A DESIGNED FORM BY BUILDING IT IN CODE PROVES NOTHING ABOUT THE
FORM.** Load the resource.

**GUI defects need a running program.** The corpus and the unit tests are blind to
the UI; measure the screen, not the source.

**The flow grids (`uFlowGrid`) are TStringGrids that hold their text**
(issue 216, 2026-11-19). The dupe sheet, Super Check Partial and the five
remaining-multiplier windows: `TFlowGrid.LayOut` writes each entry into the
grid's own `Cells` (one `BeginUpdate`/`EndUpdate`, `''` past the end), and the
grid repaints itself -- there is no forced `Invalidate`. Colours come from
`OnPrepareCanvas` (dupe sheet, SCP, remaining multipliers). **A remaining multiplier's text and worked
flag are resolved at the REBUILD** (NY4I's decision A): `LOGEDIT.ShowRemMultsInWindow`
asks `uRemMults.ResolveRemainingMult` per cell and lists, above itself, every
change point that calls `VisibleLog.ShowRemainingMultipliers`. A stale cell is a
missing call there, never a repaint. **A cell also carries its COUNT and a
backup state** (issue 357): `ResolveRemainingMult` returns the sheet's
`mo.WorkedCount` on the window's band/mode, and `uRemMultWorkState` (a leaf,
unit tested) words the text (`Oh 2` from the second working) and decides
"backup wanted" -- worked, count 1..BAND MAP WORKED MULT LIMIT-1, the band
map's orange M -- drawn as a FLAT fill of `uSpots.WorkedMultColor`.
Orange means that and nothing else; do not reuse it for "worked on some bands".
The limit's and colour's setters rebuild the windows (`uSettingsEffects`).
**The remaining-mults windows have no draw handler** (2026-11-22, the UI refresh
proposal's "Multiplier and related grids"): the gradient (and its colour indexed
by the multiplier type's ORDINAL) is gone; `MultsPrepareCanvas` asks
`uRemMultWorkState.RemainingMultCellStyle` (pure, unit tested with a WCAG
contrast pin): needed = `clWindowText` on `clWindow`, no fill; worked = a
flat fill of `clWindowText` under `clWindow` (black under white by default --
NY4I's ruling 2026-11-22, the pre-refresh black without its fade; a dark
theme inverts too; `ReadableTextOn` the fill if the pair is below 4.5:1);
backup = flat WORKED MULT COLOR under black or white, whichever reads. The
non-HILIGHT modes draw every cell as needed. Every colour is
`ColorToRGB`-resolved before the leaf sees it -- a system colour is an index,
not RGB. Weight is an output but normal everywhere (bold may clip a 49-px
cell; on the bench queue). The band map's mult-flag gradient is a different
thing and was left alone.

**The log grid's look is four pure functions in `uLogGrid`** (2026-11-22, the
UI refresh proposal's "Band strip and log grid"; `uTestLogGridStyle`):
`LogCellFontStyle` (the callsign column bold; headings stay regular),
`LogColumnAlignment` (serials, points and frequency right-aligned; every other
column its `ColumnsArray` LVCFMT_ flag, which is not edited), `LogRowColors`
(deleted red wins over X-QSO grey; the selection moves only the background)
and `LogSoftRuleColor` (the vertical rule, derived from the window colour,
at least `LOG_RULE_MIN_CONTRAST` from it). **Size and paint in ONE font**:
every value measurement goes through `TLogGrid.FittedWidth` (heading and pad
in the grid's Font, values through `AssignCellFont`), which DrawCell matches.
**Data rows never reach the LCL's `DrawCellGrid`** -- the override does not
call inherited below the header -- so before this a data row had NO grid
lines whatever SHOW GRIDLINES said. The vertical rule is drawn in DrawCell
when `goVertLine` is set; horizontal lines on data rows are still absent, on
purpose (`DrawCellGrid` would draw both, in one `GridLineColor`).

**Adding a log column touches these places, and no compiler sees a missed one**
(REG 2026-12-16, MEM# issue 486 2026-12-20). In `VC.pas`: the `LogColumnsType`
member, its `ColumnsArray` row and its `ColumnCanonicalName` token, all at the
same position. The grid shows columns in enum order, and the token is the
COLUMN WIDTH key, with no space and never translated. In `MainUnit`: the
member in `SetColumnsWidth`'s `CONTEST_DECIDED_COLUMNS`, and an emit block in
the row builder, guarded on `.Enable`, that leaves the cell blank for "none".
In `uLogGrid.HeaderText`: the heading from a resourcestring. Then each
contest that shows the column states it in `LogColumns`, and
`fixtures/log-columns-stated.txt` carries the line, with a `#` reason. **Search
`uAppStrings` for the heading before adding one.** `SLogColumnMemberNumber`
('Mem #') already headed Marconi Day's multiplier column, so it now heads two
columns there (on the bench queue). Do not insert a member between two columns
a test pins with `Succ()` (`uTestITURegionDisplay`, `uTestPOTALogColumns`).
**A new heading whose English already has a catalogue entry with no msgctxt**
(issue 506's `State`, beside `SEditQSOMyState`) gets its `#:` line added to
that entry in every `.po`, not a second entry (i18n.md).

**POTA's grid (issue 506, 2026-12-22): RST S, RST R, State, Park.** Three
columns stated by POTA alone: `logColRSTSent`/`logColRSTReceived` (tokens
`RSTS`/`RSTR`, right after CALLSIGN) and `logColState` (`STATE`,
`DomesticQTH`, right before QTH, which POTA heads Park). The fill shows what
the record holds: `ProcessRSTAndPOTAPark` stores the FIRST typed report as
`RSTSent` and only a second as `RSTReceived` (D7's rule), so a single typed
`57` shows under RST S with the default under RST R. An ADIF-imported hunter's
state is in `QTHString` too (`TContestPOTA.ApplyADIFImport`), so it shows under
Park as well as State -- pinned as found in `uTestPOTALogColumns`.
**POTA shows no Pts column (2026-12-22)**: Pts is in `LOG_COLUMNS_ALWAYS_SHOWN`
but follows `TContestBase.HasQSOPoints` -- `ContestLogColumns` drops it,
`SetColumnsWidth` writes its `Enable` both ways, and `LogRowTextFor` writes
the Pts cell only when it is enabled. A row builder that emits a column
without asking `Enable` writes to a STALE `pos`, i.e. into another column's
cell; ask `Enable` for any column that can be hidden.

**The needs strips (`uMainGrids`) are written, never polled** (issue #100,
2026-10-26). Their cells hold the answer in `Caption` and colour; what decides
WHEN they are rewritten is the engine (`LOGEDIT.ShowNeedsForCall`, asked by
`LogContact` after a QSO). A stale strip is a missing call there, not a repaint
problem -- do not add an `Invalidate` or a timer. A test can drive them on the
streamed form: `uTestStatusAndNotice`'s `EnsureMainForm` + `BindMainGrids`.
**They render the engine's band mask verbatim, and WHICH BANDS may appear is
decided in LOGEDIT, through `uContestBase.CreditedBands`** -- both masks
(`CreateModeSpecificQSOInfo`, `CreateModeSpecificMultiplierInfo`) go through it
(2026-11-07: the QSO strip did not, and showed 160/80 in the Florida QP). Do
not add a second band filter in `uMainGrids.SetNeedBands`. The totals grid
(`uTotal.DisplayBandTotals`) blanks an uncredited band's header in its fixed
column; it asks `ContestCreditsBand` for real bands only -- a contest's
`UsesBand(AllBands)` answers False, so asking it for the All column blanks it.

**The PTT box has ONE color rule and ONE caption rule** (issues 97 and 549).
**The COLOR says WHICH radio is keyed, active or not: red = radio 1 (white
text), yellow = radio 2. The WORD says whether anything goes out: `TX`
(`SDigitalTxCaption`) or `INH` (`STXInhibitedIndicator`).** With neither keyed it
is the word of the active radio, in no color; with both, the active one. The Alert
Color is NOT used here (NY4I, 2026-12-24: an inhibited radio 2 showed red, which
read as radio 1); it is in the radio windows' boxes. `uTXInhibitView.PublishIndicator`
decides (`uRadioPanelState.KeyedRadioShown`) and writes `RadioState.KeyedRadio`
(0/1/2) and `TXInhibited`, on the main thread; anything that changes a radio's PTT
or the active radio calls `NoteTransmitChanged` (any thread). Color:
`MainUnit.PTTIndicatorBack` and `PTTIndicatorFore`. Caption and color are both
written by `uStateBridge.ApplyPTT`, because a key-up changes the color without
changing the caption, and a caption change is what brings the sweep.

**Each radio window has its own TX box** (`uRadioPanelForm.pnlTransmit`, issue
549), about ITS radio, active or not. What it shows is `RadioPanelTransmit`
(`uRadioPanelState`, pure) through `uTXInhibitView.RadioTransmitShown`. A polled
TX belongs to the radio that was polled: `DisplayCurrentStatus` once recorded it
against the active radio.

**Who owns the keyboard** (NY4I, 2026-12-17 and 12-25):
`uEditingKeys.FormClassOwnsTheKeyboard` names Preferences, the setup wizard, the radio,
keyer, UDP destination and external logger windows and the setting help. No accelerator, F-key
or keypad CW memory leaves them. A new modeless editor goes in that list and in
`uTestEditingKeys`. A MODAL form keeps the keypad's digits too
(`uAppInputHooks.AModalFormHasTheKeyboard`): Edit QSO sent CW memories from the number pad.
So does an edit or combo box on any other tool window (`KeystrokeBelongsToTheControl`).

**F1 there is help** (issue 568), taken by `uAppInputHooks` even when the setting has none,
because in the main window it sends CW. `uSettingHelpForm.ShowSettingHelp` shows the
`AccessibleDescription` of the control under the mouse, else of the focused one.

**The red auto-send arrow never covers the sent text**: `logwind.KeepSentExchangeRightOfArrow`.
It is window element 0, so **an element id nobody set blanks the arrow** (issue 596):
`InitRadios` gives each radio its `FreqElement` and `NameElement`, before the profile is applied.

**The main window's boxes have tooltips** (issue 549), set in
`TTR4WMainForm.SetElementHints`, not in the `.lfm`: `gen_main_elements.py` does
not keep a `ShowHint`. The CQ or S&P box follows `SetOpMode`. The LCL shows no
tooltip for a DISABLED control, so a CW method that cannot key has none.

The PTT box is THREE cells wide, so the sentence `TX INHIBITED: <reason>` goes
on the keyed radio's status panel. `uTXInhibitView` owns when, on the main thread only
(the `mtTXInhibitAlert` job); it clears only a status text it posted, by asking
`CurrentStatusText`. NY4I confirmed the `INH` display on his K4 (2026-10-26).
`uTXInhibitView`'s triggers sit inside `PTTOn` and `AddStringToBuffer`, so
they catch everything and never raise; the status sentence is built by
`TXInhibitedStatusText`, which falls back to the English if a (shipped, fuzzy)
translation of the format will not take the reason. A key-up TR4W started is
reviewed once, not once per character (`GKeyUpNoted`).

`uStateBridge`'s three `Apply*` exit when `TR4WMainForm` is nil (a queued
apply can outlive the form), and `GBridge` is freed through
`uMainForm.FreeDeferralTarget`, which is public now for that reason.

**No worker thread writes a control; the guard says so as an ERROR** (issue
#108, 2026-10-26). `uCrashLog.ReportOffMainThread` is the one off-thread
report -- `TElementPanel.Caption`, the element, status and entry-field
accessors all call it -- and it logs at **Error** (deduped per call site and
thread; never raises). `OffMainThreadReportCount` counts every call, for
tests: run the worker path, assert the count did not move.
`ElementOffThreadReport` is wired in `uMainForm`'s **initialization**, not in
`CreateTR4WMainForm` -- wired there it was blind in every test that streams
the form itself, and the #108 test passed against the defect until it moved.
A worker that changes state the UI shows publishes the state and requests a
`uMainThreadWork` job (`mtCodeSpeedDisplay`, `mtCWByCATMessageEnded`,
`mtBandMapCallOnFrequency`, `mtTuneDupeCheck`, the keying threads'
`mtCWMessageEnded` / `mtCWAutoCallTerminate` / `mtWinKeyerSendEnded` /
`mtDVPMessageEnded` from issue #132, and the older ones); **`uAppTimers`
reports a timer started or stopped off the main thread** too (#132: a TTimer
enabled from a thread is that thread's `SetTimer` on Windows and never fires
there). A job
takes no argument, so a value it needs is published first with
`InterlockedExchange`. **`ShowQuickCommandNotice` from a worker hands the whole
notice over** (caption and 30 s wipe, latest text wins, held in
`GNoticeArmer`) instead of writing through `SetElementText`, which reported
it. Pinned by `uTestStatusAndNotice`'s `Test_ARadioSpeedChangeIsDrawnOnTheMainThread`
(the SHIPPED polling thread over a probe radio) and
`Test_ANoticeFromAWorkerThreadIsHandedOverWhole`.

## Linux findings from issue #141 (2026-10-27)

- **FindFirst masks are case-sensitive off Windows.** `uNewContestForm.PopulateFiles`
  asked for `'*.CFG'`, so a lower-case `old.cfg` was never listed on Linux and the
  .cfg migration path was invisible there; it crashed the whole Linux suite (a grid
  index past the rows). It scans `*` once and judges the lower-cased extension.
  Never put an extension in a FindFirst mask.
- **THE STATUS STRIP HAS ITS OWN FITTED FONT (issue #142).** It used to paint in the
  system UI font while each of its 4 panels is a quarter of `ws * 46`, a scale that
  ignores the font: on the gtk2 runner (DejaVu Sans 14 px) "** DISCONNECTED from DX
  Cluster" was 246 px against 187 px of room, and nine `StatusAndNotice` checks
  failed. NY4I chose the font, not the panels or the wording (2026-11-01):
  `uMainForm.ApplyStatusStripFont` sets the window's face (`Settings.Font.Face`),
  regular, starting at 9 pt (today's Windows size, never larger), and steps down a
  pixel at a time until the widest connection status of either subsystem fits the
  narrowest panel. It runs when the form streams (`Loaded`, with
  `MainUnit.MainWindowLayoutWidth`) and in `MakeMainWindowResizeable`, and logs
  `[Layout] status strip font: ...`. A `TStatusPanel` has no font of its own, so the
  strip's font is the only native lever; reshuffling panel widths cannot work
  (the four panels need more than the strip has). The test is unchanged and the
  Linux pins are gone. Do not "fix" the test.
- **No message box opens in the unit tests** (`uTestMessageBoxes`, 2026-12-23). A test that
  expects one sets `OnTestBox`; any other box, and any `ShowModal`, fails the running test
  by name. Do not replace `InterfaceBase.PromptDialogFunction`: gtk2 and Cocoa never look
  at it, and the Linux suite waited for ever. It overrides the widget set's own
  `PromptUser`, `PromptUserAtXY` and `AskUser`.
- **An OnKeyPress filter must let #13 and #27 through** when the form has a Default or Cancel
  button (issue 583). gtk2 stops the whole key when the character is discarded, so the button is
  never pressed; Windows hides it, because key-down and key-up are separate messages there.
- **A key handler that can open a modal window must take the key (`Key := 0`).** On gtk2 the same key is offered to the
  window and then to the field; the LCL knows the second offer only among the last ten key
  events (`gtk2proc.inc`, `RememberKeyEventWasHandledByLCL`), and typing in the modal window
  pushes it out, so the key runs again when the window closes (issue 584). A key that is taken
  stops there. Do not queue function keys instead: characters typed after one would overtake it.
- **gtk2 lays a window out after `OnShow`**: a control placed there from another one's
  `ClientToScreen` stood 2 px off (a grid's border not yet counted). Place it again from
  `QueueAsyncCall`, and `RemoveAsyncCalls` in the destroy (`uContestValuesForm`).
- `TStringList.Sort` is locale collation on Linux and ordinal on Windows; a list an operator
  sees in order uses `CustomSort` with `CompareText` (Preferences > Colors); a test that
  pins an order uses `CustomSort` with `CompareStr`. `TStringList.Text` joins with
  `LineEnding`, not `#13#10`.

## A window that is a VIEW of something longer-lived (2026-10-27)

The Network window is the worked example. The multi-op link belongs to the
program (`uNet`, owned by the `multi-op-network` agent); the window used to
connect on show, drop on close and run the retry timer, so closing a window
decided whether stations could talk. Now it connects nothing and stops nothing:

- It **subscribes** (`uNetLink.NetLinkObservers.Add`) in `HandleCreate` and
  **unsubscribes in its destructor**, which also clears its global only if the
  global is `Self`. The model never holds a form; a window created and destroyed
  while the model lives is safe. Copy this for the next view of a long-lived
  object (radio panel, cluster) rather than a global the model writes into.
- It **asks for state when shown** (`RefreshFromLink` from `HandleShow`): a view
  opened mid-session saw none of the messages that built the state, so relying
  on the next message draws it half empty. Put the model's redraw behind a
  function the view can call (`uNet.DisplayAllClients`).
- It never has its Caption written from a worker thread. Status that arrives off
  the main thread is kept by the model, and the view reads it on notification.
- Test it by creating the real form (`TfrmNetwork.Create(nil)`), loading the
  model, calling the refresh and reading `lvClients.Items`; and by counting the
  observers before and after `Free`.
- The Net menu rows are enabled by the model's state (`ApplyNetworkMenuState`),
  not by the window. The top-level popup is never greyed, because it holds the
  way to get started.

## Call-window commands are also menu items (issue 87 step 0, 2026-11-19)

- `MainUnit.CheckCommandInCallsignWindow(aCommand)` takes the command as TEXT:
  the call window passes what was typed, each Tools -> Commands item its own
  word (`ProcessMenu`'s `menu_cmd_adif..menu_cmd_pref` arm). One routine, so a
  typed word and a click cannot run different arms; the menu path does not
  clear the call window.
- `uMenu.CALL_WINDOW_COMMANDS` pairs each word with its `menu_cmd_` id, and the
  routine's `case` is on that NAMED id -- never a position in a word list (the
  `AnsiIndexText` list it replaced fired the wrong arm on an insertion). A new
  command is an id in VC's block, a row there, a menu row and caption, and an
  arm. `uTestMenuShortcuts.Test_EveryCallWindowCommandHasOneMenuItem` pins both
  directions. `TXON`/`TXOFF` are still a separate `if` in `MainUnit` (not moved).
- `ROVER` (issues 133/87) is one of them: it opens `uRoverForm` (a designed
  form; the box and the check list follow each other, validation is
  `uRoverState`'s). The `mweRover` panel (row 10, hidden until roving) is set by
  `uRoverForm.ShowRoverStatus`. Adding a main-window element: the VC enum and
  `TWindows[]` row (no comment inside the enum -- `gen_main_elements.py` reads
  it naively), the published field, the HAND-KEPT `ELEMENT_COMPONENTS` map and
  its bound in `uMainForm.pas`, then `python tools/gen_main_elements.py`.

## Window z-order: who owns whom (2026-11-01)

- The main form is `ShowInTaskBar = stAlways`, so on Windows it is UNOWNED.
  Every tool window (`LeaveFormUnowned`, issue #1) still has the LCL's hidden
  `AppHandle` as its Win32 owner (stDefault, `MainFormOnTaskBar` False), and
  Windows raises the tool windows as ONE GROUP when any of them is clicked.
  The main window is outside that group, which left it behind them on a
  switch back from another program (NY4I, bench).
- The fix is `uMainForm.TActivationRaiser`: `Application.OnActivate` (once per
  switch INTO TR4W) queues `BringToFront` on every showing tool window, bottom
  first in `Screen.CustomFormsZOrdered`, then the main window last. It skips
  while a modal is up, and `IsActivationEcho` stops it re-arming itself on
  gtk2, which derives app activation from per-window focus. **Armed by
  `ArmActivationRaiser` at the END of `MainUnit.RestoreToolWindows`**, stamped
  as a raise (issue #219): armed before the queued restore, a start-up
  activation -- which the LCL delivers through `QueueAsyncCall` -- raised every
  window a second time. `RaiseFromQueue` logs at Debug what it raised, or which
  guard declined. Do not "fix" this by owning tool windows by the main form
  again -- that is issue #1.
- **A message box is raised last of all, over whatever window it belongs to**
  (`RaiseNativeDialogs`, NY4I 2026-12-25), also over a modal window. It is found
  with `GetWindow(form, GW_ENABLEDPOPUP)` (`DialogOver`). Not with
  `GetLastActivePopup`: that answers only for an unowned window, which is the main
  window alone, so a box over the keyer editor stayed under Preferences with every
  window of the program disabled.
- **A window that opens by itself must not take the keyboard, and on X11 handing it
  back is too early**: the window manager focuses a new window after that.
  `AskForNoFocusWhenShown` (uLCLFormHelpers) refuses the keyboard for the first
  second; `OpenTR4WWindow` and `ShowWithoutTakingFocus` call it. xfwm4 ignores
  `gtk_window_set_focus_on_map` (issue 340, 2027-01-01).
- **The restore opens windows with `OpenTR4WWindow(i, False)`**: no focus
  hand-back per window, one `FocusEntry` at the end (#219). Showing a form
  still activates it on Win32 -- the LCL has no show-without-activating for a
  form (`TWin32WSCustomForm.ShowHide` is `SW_SHOWNORMAL`), and
  `ShowWithoutTakingFocus` is `Show` plus a `BringToFront` back, two
  activations, not zero.

**Before the main window shows, the Application window carries the taskbar
button** (2026-11-16). Every startup dialog (New Contest, the wizard, the
legacy-ini question, any `MessageDlg`) is stDefault and owned by the hidden
`AppHandle`, so TR4W had NO button there: the pinned icon showed nothing, and a
click started a second copy. `uLCLApplication.ApplyStartupTaskBarBehavior` sets
`Application.TaskBarBehavior := tbSingleButton` (and `Title := 'TR4W'`) in
`InitLCLApplication`, which shows `AppHandle` through `UpdateVisible`;
`ShowTR4WMainForm` puts `tbDefault` back BEFORE `Visible := True` (that
assignment's `UpdateVisible` hides it; the setter does not). Windows only:
on gtk2 `tbSingleButton` makes stDefault stNever (skip-taskbar). That button
can MINIMIZE the Application window, and the LCL re-shows its owned windows on
restore only when `Application.MainForm` is set, so the startup modal stayed
hidden (measured on the VM). `TStartupRestorer` answers
`Application.AddOnRestoreHandler` with `Application.Restore`, which is guarded
by `ModalLevel > 0` because without a modal it would re-send SC_RESTORE to
itself.
`OwnFormByMainWindow` owns by the main window only while it is ON SCREEN
(`uLCLFormHelpers.MainWindowShowing`): `CreateMainWindow` builds it hidden, and
a modal owned by a hidden window is cut off from the button. Do not "fix" this
with per-form `ShowInTaskBar := stAlways`: it cannot reach the LCL's own
dialogs, and a window created unowned keeps a button after `WS_EX_APPWINDOW` is
cleared. GUI case `taskbar` pins the window structure.

**Mnemonics were tried and dropped by NY4I 2026-11-03**: accelerators are
ShortCut keystrokes only (`uAccelerators`, `TMenuItem.ShortCut`). A caption put
where `&` is not markup (a window title from a menu row) goes through
`uCaptionText.DisplayedText`.

## File > Open Log is a restart, not an in-place switch (issue 218 S0, 2026-11-05)

`MainUnit.OpenAnotherLog` refuses while either radio is keyed or CW is being
sent (`uOpenLogRelaunch.OpenLogRefusal`; asked before the dialog AND after it),
then shows **the startup New Contest dialog** (issue 228):
`uNewContest.RunNewContestDialog(ncmSwitchContest, ...)` -- the same form, a
mode that only retitles it, and a runner that writes NO global (only
`ShowNewContest`, the startup wrapper, writes `TR4W_CFG_FILENAME` or the `'_'`
cancel sentinel; the running contest's writers read that name). Last Contest is
hidden when it names the open contest -- it is recorded once, at startup, so
mid-session it always does. `uOpenLogRelaunch.PlanOpenLog` decides: Cancel
nothing, the open contest "already open", a `.db` or a text `.cfg` relaunch,
anything startup would halt on refused before closing. **A New Contest is not
created in the running process** (that would build it with the open contest's
state): its queued choices are written to a hand-off file
(`uNewContestCommands.SaveNewContestChoices`, in `WritableSettingsDir`), the
child gets `--new-contest-from=<file>` and `uProgramMain.NewContestHandOffFailed`
loads it into the queue startup applies, deleting the file; an unreadable one
shows New Contest instead. Then a one-shot `RequestRelaunch` and
`ExitProgram(False)`. `tr4w_ShutDown` starts the child in
`StartRequestedRelaunch`, AFTER `LogStoreClose` and BEFORE the logger is freed.
The child carries `--wait-for-instance=<pid>` (one argument, so
`FirstNonSwitchArgument` never takes the pid for the contest) and
`uProgramMain.WaitForRelaunchingInstance` retries the mutex for 10 s, closing
its own handle before each retry. **Do not "simplify" this into reopening the
contest in place**: the survey on issue 218 lists the state that leaks; that is
S1-S6, and needs NY4I's go-ahead.

## Run-time children: anchors and a form that was never shown (issue 231, 2026-11-06)

**A child created at run time and anchored `akRight` inside a panel that was created at
its default width and THEN aligned (`Align := alTop`) moves by the whole difference**:
the External logger editor's rows were built in 170-wide panels stretched to 670, so the
key's eye sat 500 px over its box and the Logbook drop-down's arrow and Refresh button
left the row. Anchor run-time children left/top only when the dialog does not resize, or
anchor them to a sibling's side (`AnchorSideLeft.Control`), which does not depend on when
the parent changes size. `uPasswordReveal` anchors the eye to its EDIT for that reason.

**The same trap bites DESIGNED controls on gtk2 during the show** (2026-11-18, 5.0.42 Linux
CI, measured on linux-ci-build with Lazarus 3.0 gtk2). In OnShow a `TPanel` reports a
transient client area (706x476 for a 710x480 panel), and a child anchored to its parent's
sides, `[akTop, akLeft, akRight]`, has its `SetBounds` Top undone by the realign -- it
snaps back to the `.lfm` Top. Only a SECOND layout held. Windows never shows it. The
External logger editor's labels below the rows now hang from sibling sides in the `.lfm`
(top from the block above, left and right from `pnlFields`); a control at the default
`[akLeft, akTop]` was never affected. A hand layout that places parent-anchored children
from OnShow is the shape to look for.

**Never copy a parent's `ClientWidth` once at creation inside a page that has not been
shown** (2026-11-26, 5.1.3 on all three platforms). Preferences' placed blocks did
`Width := aParent.ClientWidth`, and the parent was a page's alClient scroll box still at
its 150 px class default, so every row control at x=330 was clipped. The block now hangs
both sides from the parent's edges (`AnchorSideLeft`/`AnchorSideRight` to the parent,
`asrLeft`/`asrRight` in code, `asrTop`/`asrBottom` in an `.lfm`). **`MakeDesignedPagesScroll`
re-points any anchor to the page at the scroll box**: the LCL silently ignores an anchor
to a control that is neither parent nor sibling (`TAnchorSide.CheckSidePosition`).
`uTestPrefsLayout` shows the form and measures every placed block.
**The same 150 px caught the DESIGNED controls** (issue 527): moved into a box still at
its class default, one anchored left and right grew by 525 px, the logger grid and two
Appearance hints among them, from v5.1.1 on. The box takes the page's size before the
controls move in, and the test walks every page for such a control.

**A test that streams a form and never shows it cannot see geometry.** Position, anchors
and alignment are applied when the form is shown. `uTestPasswordRevealLayout` shows the
form off screen (as `uTestNewContestForm` does), calls `Application.ProcessMessages` and
measures; copy it for any run-time layout. The editor's rows are now laid out from
measurement (issue 232, next section).

## Fixed 96-dpi widths do not fit cocoa: lay out from measurement (Edit QSO, 2026-11-06)

- **A read-only (`csDropDownList`) `TComboBox` is AutoSize by default.** On cocoa its
  preferred width is the NSPopUpButton's `fittingSize`, clamped to
  `CocoaConfigComboBox.readOnly.minWidth` (38 px). AutoSize therefore SHRINKS it below its
  text: Edit QSO's Band and Mode showed `10` and `C` under their own arrows. Win32
  reports no preferred width, so Windows never shows it. A typed `Width` is overwritten;
  hold the width with `Constraints.MinWidth` (longest item + a stated chrome allowance).
- **`TDateTimePicker` is AutoSize too.** Its width is its own text plus its button in the
  running font, so on a wider font it grows into whatever sits at a fixed x beside it.
  Measure it and place the next column after it; do not fight it.
- **The pattern is `uEditQSOForm.FitLayout`.** Each column is as wide as its widest
  label (`uLCLFormHelpers.TextWidthInFont` / `WidestText`), drop-down or preferred size,
  with the designed width as a floor. Rows are as tall as their tallest control. It runs
  on every show and is idempotent, and the window grows about its centre.
  `uTestEditQSOLayout` checks it off screen at the default font and at 14 pt for
  overlap, clipping and held widths. It is Windows-measured; the Mac judgement is on
  `BENCH_QUEUE.md`. The our-station group has a THIRD row since issue 300 (log
  schema 8): `lblMyYearSent` / `edtMyYearSent`, the licence year the QSO sent,
  set both ways on every load by `EditQSOShowSentYear` (enabled only in a
  contest that sends a year) and read by `EditQSOSentYearText`. Since log
  schema 9 phase 2 (2026-11-17) that row also holds Check, Precedence and FD
  class, and a FOURTH holds Name, Postal code and FOC number:
  `TfrmEditQSO.ShowMyFactsFor` enables each only where the QSO's contest uses it
  (`uContestBase.ContestUsesStationFact`) and `ReadMyFacts` NEVER reads a
  disabled box (it would erase a value the operator could not edit). Their
  labels come from `uStationFactRecord.StationFactCaption`, which Preferences
  shares.
- **A received value that belongs to one contest goes in the Contest Specific
  group** (`grpContestSpecific`, 2026-12-16, NY4I), between the fields and the
  our-station group, laid out by its own `TFieldGrid` in `FitLayout` with the
  our-station columns. Never put such a value in an existing box (the 'R3'
  region in Prefix was that). **The group is STATED** (issue 486 step 4,
  NY4I's reading (a), 2026-12-20): it holds the member number
  (`lblTenTen`/`edtTenTen`, captioned "Member number", `TenTenNum`), the
  region (`edtITURegion`, `RcvdITURegion`) and the club member's mark
  (`chkRcvdIsClubMember`, `RcvdIsClubMember`), and a box shows ONLY where
  the QSO's OWN contest (`ceContest`) names it in
  `TContestBase.ContestSpecificValues` (asked through the nil-safe
  `uContestBase.ContestShowsSpecificValue`; a classless handle is passed as
  nil, because its identity would raise). The load calls
  `EditQSOShowContestSpecific` -> `ShowContestSpecificFor` ->
  `ShowContestSpecificValues`, which sets every box's `Visible` BOTH ways
  and hides the group when nothing is stated. `FitLayout` packs the shown
  boxes from the left (member, region, mark) and clears their
  `Constraints.MinWidth` first (a box can change cell between loads); it
  does NOT make `TFieldGrid` skip hidden cells, because `btnDeliveries` is
  measured hidden on purpose. With no group the our-station group hangs from
  the fields. **The save never reads a hidden box**: the TenTen read,
  `EditQSOReadITURegion` and `EditQSOReadClubMember` ask
  `EditQSOShowsSpecificValue` (the box's own `Visible`, never `IsVisible`)
  and keep the loaded value otherwise. The general section's other received
  fields (Age, Zone, Power, ...) are NOT stated and show for every contest.
  Component names are kept (the id table and the form translator key on
  them); `.lfm` captions are placeholders (`AssignReceivedCaptions`). The
  club mark is read in the save BEFORE `CalculateQSOPoints` because the PCC
  scores it. A new value is a `TContestSpecificValue` member, a label and a
  box in the group, a slot in `FitLayout`'s packing, a load and a save by
  name, and a fixture word in `uTestContestSpecificStated`. Pinned in
  `uTestITURegionDisplay` and, for each set on a reused form, in
  `uTestEditQSOLayout`.
- **A caption or limit that depends on the QSO is set by the LOAD, both ways, before
  `FitLayout`.** The form is created once and hidden, so a value set for one QSO stays
  for the next. `TfrmEditQSO.ShowZoneBoxFor(contest)` (issue 298 stage 3) captures the
  designed (translated) `lblZone` caption and `edtZone.MaxLength` on first use and
  restores them for a contest with no received year; it sets `MaxLength` BEFORE the
  text goes in (a shorter limit cuts the text -- see the 4f0339d4 truncation). A
  UTF-16 string reaches a caption through `utils_text.LclText`, or the narrowing
  ceiling fails the build.
- **The External logger editor follows it** (`TExternalLoggersForm.FitLayout`, issue
  232): one caption column across Name, Provider and the provider's rows, Refresh sized to
  its caption, one row height from the tallest control, the eye square at its box's
  height, wrapped labels as tall as they wrap (a `WordWrap` label anchored left AND right
  reports its wrapped height through `GetPreferredSize`; only after its parent has a
  handle). The measuring pieces are shared in `uLCLFormHelpers`: `TextWidthInFont`,
  `TextHeightInFont`, `WidestText`, `ControlPreferredSize`, `DROPDOWN_CHROME_96`.
  `uTestExternalLoggerEditorLayout` opens every registered provider at the default font,
  14 pt, and a form adjusted to 144 ppi (`AutoAdjustLayout`, so `Scale96ToForm` really
  scales).
- **On Windows `Scale96ToForm` is the identity today.** `W11.manifest` declares no DPI
  awareness and `Application.Scaled` is never set, so at 150% Windows stretches the
  window as a bitmap and the program sees 96 ppi. What outgrows fixed pixels is the FONT
  (cocoa, gtk2), which is why measuring, not scaling, is the fix. Scale the 96-dpi floors
  anyway: they are right the day either of those changes.
- **A reused (`caHide`) form that fills a list on show must REPLACE it** (issue 237).
  Edit QSO appended every band and mode on each open, and Save reads
  `BandType(ItemIndex)`. Clear, or `Items.Assign`, in the routine that fills it.

## A dragged column width is kept per user -- the main log per contest (issue 234, 2026-11-06)

The `columns` section of `settings\tr4w.json` (`uColumnWidthStore`): grid name -> column
token -> width at 96 dpi. **A token is never an index or a caption** --
`ColumnCanonicalName` for a log column, a fixed constant per column elsewhere
(`LOGGER_COLUMN_TOKENS`, `COLORS_COLUMN_TOKENS`); `''` means "not kept".

- **THE MAIN LOG IS PER CONTEST, NOT PER USER** (NY4I: its column set depends on the
  contest). `TR4WEditableLog.WidthsPerContest := True` makes `TLogGrid` read and write
  `uColumnWidthStore.ContestColumnWidths` (grid `CONTEST_LOG_COLUMNS_NAME`) instead of
  `LayoutName` / the pending marks; it is asked at every sizing, not cached. `uLogStore`
  fills it from the contest database's `COLUMN WIDTH <token>` rows at the open (through
  `uCFG.CheckCommand`'s arm, routed BEFORE the replay's renderable guard, which had
  refused every such row as "an action"), writes it back in the close capture
  (`CaptureContestColumnWidths`) and empties it at `LogStoreClose`. Same clamp, same 96
  dpi, same tokens -- only the backing store differs. **No other grid sets it**, and the
  main log never touches the `columns` section. `ColumnWidthOverride` is gone.
- **`TLogGrid` keeps its own.** Set `LayoutName` and the grid does the rest: it
  overrides the protected `HeaderSized` (drag AND divider double-click), holds a
  per-instance width list, reads the saved widths lazily at the first sizing with a
  handle, and floors a user width at its header text on every sizing pass. Do not wire
  `OnHeaderSized` to save a width again.
  **A fit-and-fill log grid always fills its `ClientWidth`, whatever the overrides**
  (2026-11-06): free columns share the surplus; when every column has a chosen width
  the LAST one takes it, its width a floor; a drag re-fits at once. Nothing is
  subtracted from `ClientWidth` (a cell includes its grid line; the bar is permanent).
  Pinned by `uTestColumnWidthStore`'s `LogGridFill` tests.
- **Any other `TCustomDrawGrid`**: `uLCLFormHelpers.RestoreGridColumnWidths` after the
  grid's own sizing (and after its captions, which the clamp measures),
  `SaveGridColumnWidth` from `OnHeaderSized`. A fill column (`AutoFillColumns`) and a
  zero-width hidden column get no token.
- **A fill grid has a PERMANENT vertical bar; `FillGridFromColumn` sets `ssVertical`**
  (2026-11-06, CI). The LCL fills against the current `ClientWidth` BEFORE it decides
  the bar, and ignores the bar's own resize (`gfUpdatingScrollbar`), so an automatic
  bar leaves the row one bar-width off -- passing on one machine, failing on the runner.
  Never set an `ssAuto*` value after the fill.
- **ON COCOA THAT BAR IS NOT PERMANENT** (Intel Mac, 2026-12-01; NOT fixed). A grid is
  a custom control (`TCocoaWSCustomControl`; Cocoa registers no grid class). In Lazarus
  4.8 `cocoawinapi.inc`, `SetScrollInfo` on its `TCocoaManualScrollView` calls
  `ShowScrollBar` with "page is smaller than range", so the bar goes when the rows fit,
  although `TCustomGrid` passes `SIF_DISABLENOSCROLL`. In `uTestExternalLoggerGrid`,
  with non-overlay scroll bars, the client width moved 15 px as the rows crossed
  overflow and the columns did not follow. That this branch is the cause is read from
  the code, not proven by a changed build; nor has it been looked for in the app.
  Apple silicon (`mac-ci`) failed with the same widths. **Do not ask `osascript`
  or a short program which scroll bar style a test run had:** both answered
  overlay, while the full test program printed always-shown (0) at its end
  (`uTestMacExit` prints it). Why it differs is not established.
- **LCL 4.8 COCOA CAN CALL A CONTROL IT NO LONGER HOLDS** (2026-12-01; the test
  program is protected, LCL and the app are unchanged). A small program that
  frees a shown scroll box and ends without processing events failed at exit with
  always-shown bars; processing events while the box lived, or a last
  `asyncAdjustSize` naming a live control, made it exit cleanly.
  `uTestMacExit.SettleCocoaBeforeExit` does the latter at the end of the suite.
  In general,
  `TCocoaWSScrollerUtil.asyncAdjustSize` (called only from the `TCocoaScrollView`
  branch of `SetScrollInfo`, which a grid does not take; skipped with overlay scroll
  bars) keeps ONE raw control pointer for a queued `AdjustSize` and nothing
  cancels it when the control is freed. The unit-test exe's exit 217 symbolizes into
  `doAdjustSize`, run from the queue as `Application` is destroyed; that the pointer
  is a freed control is an inference. The app links the same code; no such crash has
  been seen in it. A native Mac crash report is NOT written for it -- look in the
  program's own logs.
- **A save MARKS; `FlushColumnWidths` WRITES** -- in the window's close handler, and in
  `SaveTR4WPOSFILE` (exit and the 5-second autosave, whose tick also fires on
  `ColumnWidthsPending`). A restore reads the file overlaid by the unwritten marks.
- **A test flushes only into a file it has redirected and checked.** Drive
  `ApplyGridColumnWidths` / `CaptureGridColumnWidth` against your own store, or read
  `PendingColumnWidths`, and clear the marks behind you (a later close would write them).
  To test the flush itself, point `TR4W_INI_FILENAME` at a temp folder, ASSERT
  `TR4WConfigFileName` landed there (a `--settings` switch wins over the redirect), then
  flush -- `uTestColumnWidthStore.Test_Flush_AMarkReachesTheFileAndAFreshGridReadsIt`.

## The searchable drop-down is `uSearchBox` (issues 519 and 516, 2026-12-22; run on Windows only)

A list that can change while its window is open (serial ports) is filled again in
`OnOpening`, which runs before the whole list opens; the keyer editor does this, and looks
for the YCCC box once a second so the closed box follows it too.

- **`TSearchBox` replaces a `TComboBox` whose list is long.** `FreeText` False: a
  value of the list (`AddItem(text, value)`, `Value`, `SelectValue`); typing only
  narrows, and leaving without a choice puts the old text back. True: any text is
  a value, the list offers. `OnChange` is the operator's choice (and, with
  FreeText, typing), never a value the program writes.
- **`TSearchPopup` is the list alone**, for a plain edit (`uParkListFrame`). It is a
  child of the FORM, so no window is activated and it cannot leave the form; focus
  stays in the box; `MoveKey` moves a row that may be none (-1), which a grid's own
  selection cannot be, so `OnPrepareCanvas` draws the highlight. A click chooses
  through `QueueAsyncCall`, because choosing empties the grid that is still in its
  `MouseUp`. Closed, it has no rows, or `ControlValuesSignature` would see a change.
- **What matches is `uSearchMatch`** (a leaf): anywhere, case, spaces and dashes
  ignored.
- **Not a filtered `TComboBox`, on purpose:** each widget set opens, closes and
  completes its own drop-down (Windows writes the nearest item over the typed text
  as an open list closes). This is GroupedEdit's box and button plus an LCL-drawn
  grid on every platform.
- Tab takes the highlighted row only when it was moved to or is the only match.
- **Every pick-from-a-list drop-down is one** (second stage, 2026-12-23; NY4I had
  confirmed the first two). `Items`, `ItemIndex`, `Text`, `Clear`, `OnChange` and
  `OnSelect` answer as a `TComboBox`'s do, so a new one is a class name in the
  `.lfm`. Still native, on purpose: the main window's telnet boxes (`cboHost`,
  `cboCommand`: typed text, a window that may be a few rows high), Log Search's
  operator box (typed text filters live), `tr4wserver`, the grids' cell editors,
  and the short fixed lists where a letter already selects (the CATEGORY rows of
  New Contest and the Cabrillo summary, the spectrum's palette, the rotator
  window). NY4I has not ruled on those yet.
- **A half-typed search is never a value.** Without `FreeText`, `Text`, `ItemIndex`
  and `Value` answer the last choice while a search is typed (`Typed` is the
  search). A Mac button takes no focus, so Save can be pressed in the middle of
  one. The same value chosen again raises nothing.
- **Its keys come first**: `uEditingKeys` leaves Enter, Escape, Tab, Page Up and Down
  to an open list and the keypad's digits to its box, or Enter logs a QSO from a
  modeless window. A form with `KeyPreview` that closes on Escape asks
  `SearchListIsOpen(ActiveControl)` first (Log Search does).
- `CalculatePreferredSize` asks the edit alone. The LCL's asks the speed button too,
  which measures on a canvas and so makes the whole form's handles before it shows.
- **A new one needs a label whose `FocusControl` is the box** (or a group box around
  it): `TSearchBox.EditName` is the one place that names a drop-down to a screen
  reader. The focus is in the edit INSIDE the box, so a caption window beside the box
  names nothing; on Windows the box holds a `TInputCaption` of no size above that edit
  (measured with UI Automation, 2026-12-23: `AccessibleName` alone read as empty). A
  hidden one is skipped by Windows. `uTestSearchBox` judges every form with a
  `TSearchBox` in its `.lfm` and fails on a form it does not know.
- A new custom class in an `.lfm` goes into `build/lintlfm` and `build/lfmload`.

## Log Search: a filter that falls back is searched again (issue 526, 2026-12-23)

`RebuildFilterLists` puts a band or mode the results no longer offer back to All,
so `RunSearch` compares what it filtered on with what the boxes say now and runs
again. When the OTHER filters admit nothing at all the lists fall back to every
band and mode, the choice stands and the list is rightly empty. Showing the form
reads the log, so a test gives it one first (`StartEmptyLog`).

## Preferences: where a setting's control goes (issue 235, 2026-11-06)

**UI location is not stored identity.** A setting reaches Preferences in one of
three ways:

- a designed control bound in `BuildBindings`;
- its key prefix, on a page generated from that prefix (`contest.`, `advanced.`;
  `appearance.layout.` no longer generates anything -- WINDOW SIZE is the
  designed `spnWindowSize`, 2026-11-21);
- a line in `uPrefsForm.PrefsPlacements`: `Place(key, NAV_tag, group)`, in display
  order.

**More settings (tag 30) is removed and the tag is left unused.** There is no
catch-all page now. Every former Ctrl-J key (`PREFS_HOLDING_PREFIXES`) MUST be
placed, or it has no control at all.

- **Move a control by placing it, never by renaming its key.** Renaming a key is
  a settings migration.
- `BuildPlacedSection` builds a generated leaf. `BuildPlacedBlock` builds a block
  anchored under a designed panel's last control. A prefix page appends any rows
  placed on it, and a group change starts a bold heading (`AddGroupHeading`).
- The band plan's Edit... button is `AddBandPlanRow`, on the Bands block.
- **Search needs no table of its own.** It takes a hit's section from the panel
  the control was built on; the Where column is that page's tree PATH
  (`SectionPathOf`, `Hardware > CW keyers`), the one place a path is made.
- **`uPrefsSearch.TPrefsSearchIndex.Rank` is the ONE ranker** (order and
  tie-break stated there, pinned over the real registry in
  `uTestPrefsSearch`); the form adds its rows once, in index order, and never
  sorts. **The result list has NO CAP** (2026-12-19; it was 12 rows, cut
  silently): a `TStringGrid` (`FSearchGrid`, data in `Cells`, row i =
  `FSearchHits[i]`, Where greyed by `OnPrepareCanvas`, no owner-draw) in a
  panel with a footer `TLabel` -- a label on the form itself paints UNDER the
  tree and pages. The panel is as tall as the hits up to what fits below the
  box (`SearchFitRows`), then the grid scrolls; the footer says
  `SPrefsSearchMoreMatches` past that and `SPrefsSearchNoMatch` for none.
  Focus stays in the box: the grid is `TabStop False` AND `csNoFocus`
  (`TCustomGrid.MouseDown` focuses the grid otherwise, and the box's OnExit
  would close the list before the click). A row is chosen from `OnMouseUp`,
  **never `OnClick`**: `TCustomGrid.SetRow` raises Click, so moving `Row` from
  the box would activate. Down reopens a closed list; OnExit of the box, a
  click on the tree, `layContent` or a page's scroll box closes it.
- **Every index call produces a row or a fault.** `AddStoreBackedToSearchIndex`
  takes its caption from the call, a check box's own, or the label whose
  `FocusControl` names the control (`AccessibleNameFromCaption`); none of them
  is `NoteSearchIndexFault` (Warn + `SearchIndexFaults`), and
  `uTestPrefsPlacement` fails on any fault or on a setting indexed twice. Give
  a designed label `FocusControl` rather than passing a caption.
- **A row that is not a setting can still be found** (issue 264): the keyer
  library (`lstKeyers`, Hardware > CW keyers, `layKeyers`, tag 48) is indexed by
  `AddStoreBackedToSearchIndex` with `TPrefsSearchEntry.Keywords` -- matched like
  `Command`, never shown, never a command name. Product names
  (`KEYER_SEARCH_DEVICE_WORDS`) are a constant; the editor's setting words are a
  resourcestring. `TPrefsForm.SearchRowOf` runs the real search and answers
  the grid row (-1 = not listed); `SearchFinds` is "listed without
  scrolling" (row < `SearchFitRows`).
  The radio list (`lstRadios`, Hardware > Radios) is indexed the same way
  (issue 485) for the radio editor's Poll this radio, poll rate, keyer port and
  DTR/RTS lines: `RADIO_EDITOR_SEARCH_WORDS` (English) plus
  `SPrefsSearchRadioEditorSettings`. A hit lands on the list, never on an
  editor field -- the editor is per radio and may have none or several to open.
- `CheckEveryInventoriedSettingHasOneEditor` logs an Error for a setting with zero
  editors or with two. `uTestPrefsPlacement` builds the real form against a
  redirected empty settings folder and asserts no such fault.
- **A new destination needs two things:** its builder call in
  `BuildGeneratedSections`, AND its tag in that test's page list.
- **The Contest page is split into leaves** (2026-11-08): placements on
  `NAV_CONTEST*` tags 40-47; the Contest page keeps every `contest.` key no
  placement takes. `Test_TheContestLeavesHoldTheirRows` pins each key.
- **A heading with no panel shows an overview** (`ShowParentOverview`): one
  `TPrefsOverviewLink` button per child, read from the tree's own nodes, and a
  click goes through `SelectPage`. Old links are hidden and
  `Application.ReleaseComponent`-ed, never freed, because a link's own click
  can reach the rebuild. `CheckHeadingOverviews` covers every such heading.
- **The DX Cluster page asks the store which cluster is in use** (issue 514,
  `ClusterIsActive`), never by comparing names. A name another cluster has is not
  stored: `lblClusterNameNote` says so beside the box, the typed text stays, and
  Save goes to the box and refuses (`ClusterNameIsTaken`).
- **FREQUENCY POLL RATE LEFT PREFERENCES** (issue 235 step 3, 2026-11-06). It
  is a radio-definition field, a row on the radio editor's Advanced tab (form
  grown 30 px), captioned from the kept `RS_OPERATING_CTRLJ_FREQUENCYPOLLRATE`
  and tooltipped through `ApplyCommandHelpHint`. `uTestPrefsPlacement` now pins
  that no registration or placement comes back for the old key.
- Nav captions added for this come from `uAppStrings`. The older ones are still
  English literals in `BuildNavTree`, which no catalogue reaches.

## A row's identity lives in the row (issue 216, 2026-11-06)

- **The typed row field is the control's own, per control.** A `TListView`
  makes its own items: choose their class with `OnCreateItemClass` (Alt-P's
  `TAltPItem`, `Key: integer`). A `TTreeView` does the same with
  `OnCreateNodeClass` (`TNavNode`). A `TComboBox` / `TListBox` has neither;
  its per-row slot is `Items.Objects[]`. Put a REAL object there and read it
  with `is`, never an integer cast to a pointer.
- **Since 2026-12-23 the tagged drop-downs are `TSearchBox`es** and `AddComboItem`,
  `SelectByTag` and the rest take one: the value is a `TSearchValue` in the row,
  owned by the list itself, so no clear can leave one behind. What follows about
  `TItemTag` is `TListBox`'s.
- **`AddComboItem` / `AddListItem` put a `TItemTag` in the row's `Objects[]`**,
  owned by the control. There is no second list any more, so a raw `Clear`,
  an `Insert`/`Delete`, an `Exchange`/`Move` or `Sorted` cannot desync a tag
  from its row. A row added straight to `Items` reads `''`. Still empty a
  tagged control through `ClearComboItems` / `ClearListItems`: they free the
  tags, while a raw `Clear` leaves them owned (unreferenced) until the next
  helper clear. A filler REPLACES its list (`uTestComboTags`'s
  `Test_TheSharedFillersNeverDouble`; Edit QSO's issue 237).
- **A test that streams a form needing handles calls `Application.Initialize`
  first.** The widget set registers its window classes there; a handle asked
  for before that fails with "Cannot find window class". Repeat calls are
  harmless (`uTestAltPRows.MakeForm`, `uTestComboTags.NewHostForm`).
- **A `TListView` with no handle drops its FIRST selection** (Lazarus 4.8,
  traced). With no handle, `SetSelection` writes only its cache (`FSelected`).
  It sets neither the item's `lisSelected` state nor `lffSelectedValid`, so
  the next `ItemIndex` read rebuilds the cache from the items, finds none
  selected and answers -1. Later selections hold. On Windows and Cocoa a
  selection only WRITTEN before the handle survives, because `InitializeWnd`
  re-applies `FSelected`; **on gtk2 it is lost too** (the Linux runner,
  2026-11-07). So every TR4W list-view selection goes through
  `uLCLFormHelpers.SelectListViewRow`, which makes the window before it
  writes. `uTestListViewSelection` asserts the widget's own selection on
  every platform; `uTestAltPRows` pins the raw LCL (its handle-survival
  check is skipped on Linux) -- when the first pin fails, the LCL has been
  fixed.
- **A tagged control's `Objects[]` belongs to the tag helpers.** They test
  each slot with `is`, so never `AddObject` or `Items.Assign` into a control
  you also read with `SelectedTag` / `SelectByTag` / `SelectedListTag`.

## A URL field's Test button is `TUrlTester` (issue 251, 2026-11-09)

Preferences > Online scoring has a Test button beside the HamScore, score Posting and Reading
URLs. `uUrlTestButton.TUrlTester` is a NON-VISUAL helper over three plain controls the `.lfm`
already holds (edit, button, label): `TUrlTester.Create(Self, edit, button, label)`. Not a custom
control, because a custom class in an `.lfm` needs `RegisterClass` and the lfm lints cannot see it.
Facts that bite: it **chains the edit's `OnChange`** (to blank a stale result), and
`HookDirtyMarker` installs `MarkDirty` only on an edit with NO `OnChange`, so **create the tester
AFTER `HookDirtyMarkers`** (it is, at the end of the form's create) or the edit stops arming Save.
A worker never touches a control: it fills an `IUrlTestTicket` (reference counted, shared with the
thread) and the tester reads it from a `TTimer` on the main thread, so freeing the form drops the
reference and waits for nothing. The result row under each edit is a 34 px wrapped label; the
button is 80 px right of a 380-px edit. Wording and request: `uUrlTest` (integrations agent).
Pinned in `uTestUrlTest` (a real `TForm.CreateNew`, never shown). The layout is unmeasured
(BENCH_QUEUE).

**Issue 256 (2026-11-09) added a "Verify the server's certificate" check box to the page.**
`TUrlTester` takes an optional `TCheckBox` (read at the click; toggling blanks the result and chains
the box's own handler, so the same create-after-`HookDirtyMarkers` rule holds). The page is a fixed
572 px `TPanel`, so the HamScore box sits in the gap that was reserved for the plain-http note and
**that note's label carries BOTH messages** (`ShowHamScorePlainHttpNote`: plain http, else the
unverified warning; they never apply together, because a plain URL disables the box); the Posting
URL's box has its own red warning line at the bottom (`lblScoreVerifyNote`). The designed `OnChange`
handlers (`chkHamScoreVerifyChange`, `chkScoreVerifyChange`, `edtScorePostURLChange`) call `MarkDirty`
themselves. The external logger editor gained a check row (`lfkCheck`, `row.Check`, `FieldCheck`) and
`lblVerifyNote`, laid out by `FitLayout` only while shown. Captions are resourcestrings set in code.
**A TEXT row can carry a "Find..." button (2026-11-24, Cloudlog's Station profile):** the descriptor's
`Finder` (a `TLoggerChoiceLoader`) makes `BuildRow` give the text row a `RefreshButton`, so `RowOf`,
`SetBusy` and the shared `TChoiceTask` / `tmrLoad` / `PollLoad` run it unchanged; `FitLayout` places
the button at the row's right edge, narrows the box, widens the dialog by the gap plus the button, and
counts its height in the row. `ApplyLoad` sends a text row to `ApplyFind`: a failure sentence goes to
`lblFieldStatus` as it is, success opens the LCL's own `InputCombo` and the pick is assigned to
`row.Edit.Text` -- which now reaches `RowChanged` for the `LF_LOGBOOK` text row (the handler was
written for it but never attached), so the profile advice note follows the box.

## The exchange field's single space is a keying state; Win32 UIA ignores AccessibleName (issues 296, 278, 2026-11-13)

- **The received-exchange field opens holding `' '`, not `''`, and search-and-pounce reads that as "the exchange has
  been offered".** `MainUnit.ReturnInSAPOpMode`: the first Enter on `''` sends DE and primes the field (`tSetExchWindInitExchangeEntry`),
  the second Enter sees `' '` and moves on. Open it empty and every Enter re-sends DE. About ten other tests for `''`
  (MainUnit, logsubs2, LogSend, `LOGEDIT.InitialExchangeEntry`, the matrix's `ProbeInitialExchange`) rely on it. So a
  placeholder (`TextHint`) in that field needs an explicit "exchange offered" state first. Win32 shows the hint while the
  field has focus; gtk2 hides it on focus. `uExchangeHint.pas` builds the wording from `ReceivedExchangeFields`.
- **Every Preferences box is named by a caption window just above it** (2027-01-01). `ApplyAccessibleName` is the one
  place: for an edit or a combo box whose caption is a painted `TLabel` it puts a `TInputCaption` of no size there
  (`uInputCaption.NameInputByHiddenCaption`; `TSearchBox` uses the same `HiddenCaptionOf`). A new designed box needs only
  its label's `FocusControl` in the .lfm, or `CheckBoundControlsAreNamed` fails. A spin edit cannot be named this way: the
  window of its arrows stands between. The other windows of the program are not done.
- **`AccessibleName`/`AccessibleDescription` reach nothing on win32**: `RegisterLazAccessibleObject` returns False
  (`win32wsfactory.pas`), gtk2 and cocoa are the same stub. Preferences sets them anyway (`uSettingsBinding`,
  label `FocusControl`). NY4I chose the windowed-caption route (issue 278): **UIA names an edit from the STATIC
  immediately ABOVE it in z-order** (`GW_HWNDPREV`; measured on plain Win32 windows), so the caption is a
  `TStaticText`, not a `TLabel` (no window).
- **...AND ONLY IF THAT WINDOW ANSWERS `WM_GETDLGCODE` WITH `DLGC_STATIC` ($100)**, which the LCL's STATIC does not:
  the win32 widget set answers `DLGC_WANTALLKEYS` for every window ITSELF (`win32callback.inc`) and never delivers
  `LM_GETDLGCODE`, so a `message` handler on the control is dead code. A caption that names an input is therefore
  `uInputCaption.TInputCaption` (a `TStaticText`), whose `WSRegisterClass` registers `TWin32WSInputCaption`
  (`uInputCaptionWin32`, Windows only): its `CreateHandle` calls inherited, then hands the window to
  `TStaticDialogCode.AnswerAsStatic` (`uStaticDialogCodeWindows`), which chains the window procedure and ORs
  `DLGC_STATIC` into that one answer. The three `type.HWND` sites are the LCL signature's own, and the `ui` baseline
  is 14 for exactly that reason (NY4I, issue 278; the reasoning sits beside the pattern in `Lint-Win32Dialogs.ps1`);
  the lint counts every Pascal file whatever its folder, so moving them into a helper does not lower it. A NEW CAPTION CLASS
  in an `.lfm` must also be added to `build/lintlfm` and `build/lfmload`. `uTestPrefsPlacement` sends the real
  message (and a plain `TStaticText` as the control case); without the bit it fails for every Station caption on
  every show.
- **THE LCL'S CHILD LIST IS THE REVERSE OF WIN32 Z-ORDER**: the last child is the top window
  (`win32wscontrols.pp`, `SetChildZPosition`). So a caption meant to be "before" its input in z-order is streamed
  AFTER it in the `.lfm`. Streamed before it, the window above each Station box was the next row's caption --
  UIA would have named the Callsign box "First name". Tab order is `TabOrder`, not stream order; a `TStaticText`
  has no Tab stop. Keep the component NAME when changing a caption's class: the form translator keys
  `tprefsform.<name>.caption`, not the class. Pairing code asks `uInputCaption.CaptionFocusControl` (a `TLabel`
  or a `TStaticText`). The Station page is converted and pinned by `uTestPrefsPlacement`
  (`CheckStationCaptionsAreWindowsBeforeTheirInputs`, which shows the form and reads `GetWindow`); the generated
  rows (`AddSettingRows`) are still `TLabel`.
- **A `TTreeView`'s `OnChange` comes from its own 1 ms `TTimer`** (`treeview.inc`, `FChangeTimer`), not from
  `Selected := True`; a test that selects a Preferences page waits for it.
- **Neither `TCustomLabel` nor `TCustomStaticText` focuses its `FocusControl` on a mouse click** in the LCL source
  (only the accelerator / `LM_ACTIVATE` path, which win32 raises for menus). Whether a click on a Preferences
  caption focuses its box is unmeasured -- a GUI-suite question, not an assumption.

## The setup wizard is OWNED by the main window, on purpose (2026-11-14)

**A box that says "CQ zone" asks `ctyGetCQZone`, never `ctyGetZone`** (issue 525):
`ctyGetZone` answers in the OPEN CONTEST's zones. An unstated `MY ZONE`
(`ZoneWasSet` False) is the contest's derivation in the same way, so the wizard
does not count it as the operator's.

`uSetupWizardForm` is modeless (it hosts the modeless radio and keyer editors)
but, unlike a tool window (issue #1), it calls `OwnFormByMainWindow`: a wizard
must stay in front of the window it is setting up, and at startup the main
window is promoted after the wizard is shown. One instance (`gSetupWizard`),
`caFree` on close. Every caption is a `uAppStrings` resourcestring assigned in
code; resourcestrings are 8-bit, so they go onto a caption directly and
through `Format`, not `LclText`/`UnicodeFormat` (that is two needless
conversions). The page control hides its tabs; the page ORDER lives in
`uSetupWizard.SetupPagePlan`, never in tab indexes.

**Its label columns, and the radio editor's, are fitted to the language**
(2026-11-24, German on gtk2 cut "Keyer Output Port" to "Kever Output Por").
`uLCLFormHelpers.FitCaptionColumn(captions, followers, chrome)` widens a
column to its widest caption (measured, so it works before a window exists)
and moves the followers by the same amount; 0 in English. The wizard runs it
once after `AssignCaptions` (`FitPageColumns`, which also widens
`FBaseClientWidth` by what the widest page needs, `ChildrenRightEdge`), the
radio editor once at the end of its constructor (`FitLayout`, which also grows
the tabs, `pnlContent` and its own window); the wizard sizes itself from the
hosted `pnlContent.Width`. Wrapped notes are anchored left and right and the
rows under them hang from them in the `.lfm`. The header is as tall as
`lblIntro` wraps (`FitWindowTo`, measured with `WrappedTextHeight`), and the
window grows by the header's growth. A new caption on these forms belongs in
a column passed to one of those calls.

## A key held anywhere: the LCL has a key-DOWN hook and no key-UP one (issue #3, 2026-11-15)

`Application.AddOnKeyDownBeforeHandler` reaches every `TWinControl` (it runs in
`DoKeyDownBeforeInterface`, for `CN_SYSKEYDOWN` too); `AddOnUserInputHandler`
never fired here (measured 2026-08-28), and there is no application-wide key-up.
So the function-key Ctrl/Alt bank switches in `uAppInputHooks.KeyDownBefore`
(never consuming the key), and the RELEASE is the function-key window's own
`TTimer`, enabled only while a Ctrl or Alt bank is shown
(`uFunctionKeys.ShowFunctionKeyBank`; the form owns `ShownBank`). Losing the
application shows the plain bank (`AppDeactivate`): on Win32 `GetKeyState` is
the thread's view, so a key released in another program can read as held. Do
not put the switch back in the entry fields' `OnKeyDown`/`OnKeyUp` -- that is
the defect. **The bank rule is `BankForModifiers` (Ctrl wins)**, shared by the
labels, the right-click editor row and `MainUnit.GetRealVirtualKey` (the send).
On gtk2 a modifier's own press arrives without its `ss` flag, so the caller
counts the key itself.

## The main window is three bands and the log; FONT SIZE is a step (2026-11-21)

- **ROW COUNT is retired.** `CreateMainWindow` builds the window at
  `MainUnit.MAIN_LOG_START_ROWS` (5, through `MainLogHeightForRows`), the old
  five-row default. `Constraints.MinHeight` is `MAIN_LOG_MINIMUM_ROWS` (3,
  NY4I) whole rows: `uMainLayout.MinLogHeight` (header + 3 rows + an 8 px
  frame allowance, NOT `LogHeightForRows`, whose 30 px leaves 1 px of border
  at ws 27). A first run (saved rect with no size) opens
  `MAIN_LOG_FIRST_RUN_ROWS` (12) tall: `RestoreMainWindowBounds`' second
  argument. After that the saved window position decides. Nothing sets the
  log's height: `DispalayLogGridLines` (SHOW GRIDLINES, live) used to call
  `CheckEditableWindowHeight` (deleted) and snap a tall log back. Do not put
  that back.
- **EVERY CONTROL IS A CHILD OF A BAND** (plan stage e5,
  `docs/MAIN_WINDOW_WIDTH_PLAN.md`): `pnlTopBand` (alTop, 7 ws), inside it
  `pnlNeedsBlock` (alRight, 14 ws: need headers, Beam Heading, need strips),
  and `pnlBottomBand` (alBottom above `sbStatus`, 7 ws + 6). The log and the
  B4 list are alClient; the possible-call strip is alBottom in the bottom band
  with `BorderSpacing.Bottom = 6`. A child's position is IN ITS BAND
  (`uMainLayout.ElementRect`/`ElementBand`; `BandOrigin` turns it back into
  window coordinates for tests). There are NO anchors on this window:
  `AnchorMainWindowControls`, the "size first, then anchor" rule,
  `UpdateBaseBounds` on the strip and `EditableLogHeight` are gone. Do not
  anchor a main-window control; put it in a band.
- **THE WIDTH IS FREE** (e3): `MakeMainWindowResizeable(width, height,
  minHeight)` releases the old constraints, sizes the client, sets MinWidth to
  the layout width and NO MaxWidth. Extra width goes to the log, the strip and
  the status strip, and the needs block follows the right edge; the BOTTOM
  band stretches to the client width (`uMainLayout.StretchX`, edges mapped
  proportionally, identity at the layout width; `PlaceBottomBand`, re-run on a
  width change by `RestretchBottomBand`); the top band's left part stays left.
  Log cell padding is `LogCellPad` (grows with the font). `RestoreMainWindowBounds` restores the saved width,
  never below MinWidth.
- **ws FOLLOWS THE WIDTH** (e4): `uMainLayout.ScaleForClient` (pure; down
  at once below `46 * ws`, up `WS_STEP_UP_SLACK` past the next step, capped
  so the bands plus three log rows fit the height -- the window never grows
  for a step). `TTR4WMainForm.Resize` -> `RescaleToClient` does nothing until
  `ArmScaling` (called last in `MainUnit.RestoreToolWindows`; gtk2 reports
  transient sizes during the show), then runs `LayOutMainWindow` inside
  `DisableAutoSizing`, `SetMainWindowFloors` (the ONE place a client floor
  becomes a Constraint) and `ApplyStatusStripFont`. A tool window that uses
  the main scale subscribes with `AddMainScaleObserver` in its create and
  removes itself in its destructor (Log Search does; the band map's text is
  BAND MAP SIZE, not ws). The scale is saved as `"scale"` in the `Main`
  layout entry (`MainUnit.SavedMainWindowScale`, read by `MainWindowScale`);
  WINDOW SIZE only seeds a window with none, and a drag never writes it. A
  test that resizes a shown main form and expects ws to stay put simply
  does not arm.
- **TWO alBottom SIBLINGS ARE ORDERED BY WHERE THEY ARE NOW** (LCL
  `CreateControlAlignList`), and **a form that is not shown does not align**.
  So `uMainForm.PlaceMainBands` gives `sbStatus`, the bottom band, the top
  band and the needs block their WHOLE rectangles from the current client,
  inside `DisableAlign`/`EnableAlign`. Growing the band's Height alone would
  let its bottom pass the strip's and put the status strip above it.
  `uTestMainLayout` pins the order at ws 13, 17 and 27.
  **The strip's height is its PREFERRED height** (`MainStatusBarHeight` asks
  `GetPreferredSize`): it is AutoSize, a hidden form does not autosize, and
  the `.lfm`'s 23 is 1 px more than win32 gives -- read from `.Height` before
  the show, it put the whole bottom band 1 px low.
- **CREATION AND PLACEMENT ARE TWO ROUTINES** (plan stage e2). `CreateMainWindow`
  creates and styles; `MainUnit.LayOutMainWindow(aWS)` places the bands and
  sets every position and every ws-dependent font, idempotently, and the
  arithmetic is the leaf `uMainLayout` (no widget set; `uTestMainLayout`
  checks it at ws 13..27, pins the streamed form against the `.lfm` at ws 17,
  and holds every control to its e2 position IN THE WINDOW). Call
  `MakeMainWindowResizeable` BEFORE it (the bottom band is placed against the
  client height), then `ReportMainWindowLayout`. A new main-window control is
  a child of a band in the `.lfm` (via `tools/gen_main_elements.py`, which
  owns all three bands and the five hand-written bottom-band controls), gets
  its band rectangle in `uMainLayout` and its placement in `LayOutMainWindow`.
  An element's font goes through `SetElementFont`, which re-fits the caption
  (`TElementPanel.SetFittedFontHeight`); setting `Font.Height` directly leaves
  a caption fitted for the old scale.
- **The bands cover the client area, so they carry the drag-the-background
  handlers** (`MainFormMouseDown/Move/Up`, wired in the `.lfm`), which convert
  through the SENDER and capture on it.
- **FONT SIZE is 0..2 added to the WINDOW SIZE scale** (`ws - 2 + Size`), not
  a point size. Preferences > Appearance shows MAIN FONT and BOLD FONT as one
  read-only box whose own `Font` holds the choice (the save reads
  `edtFontFace.Font`), opened by Choose... (`TFontDialog`, `fdNoSizeSel`), and
  FONT SIZE and WINDOW SIZE ("Main window text size") as designed
  `TSpinEdit`s, hand-wired. A size from the font dialog has nowhere to go.
- **A one-cell row is `ws` tall and its text is `-(ws - 2 + Size)`** (issue
  482, 2026-12-19, not changed): at the default FONT SIZE 2 the CHARACTER
  height equals the row, so the cell height (plus descenders) is taller than
  the room inside a lowered bevel or a grid row. `uMainForm.ReportMainRowFit`,
  called at the end of every `LayOutMainWindow`, logs the possible-calls strip
  and the quick-command (warnings) row: ws, FONT SIZE, PPI, the font asked and
  held, the measured text height and the room -- Warn `row fit ... CLIPPED`
  when it does not fit. On Windows PPI reads 96 at any scaling (no DPI
  awareness in the manifest).

## The entry area's log status panel (UI refresh proposal, 2026-11-22)

`pnlEntryStatus` (designed, bottom band, `uMainLayout.EntryStatusRect`: columns
4..11 of band rows 3-4, the only free cells near the fields) shows TWO SHORT
LINES, never the store's sentence (issue 311: the sentence wrapped and was
clipped): "QSO not saved" after a refused Enter, then the log's condition
("Log read-only", or "Log unavailable" when its drive or folder is gone,
`LogStoreIsUnavailable`); between entries the condition alone. The sentence
(`LogStoreNotSavedText`) is on the status line and in the panel's Hint
(`EntryStatusCaption` / `EntryStatusText`). The rule is `uEntryStatus` (a leaf,
unit tested); the state is `MainUnit.GEntryRefusalShown`, NOT `QSOSaveRefused`
(that one resets every Enter). `RefreshEntryStatus` is main-thread only and is
called from TryLogContact's two outcomes, the two field clears (a discard) and
the end of `RestoreToolWindows`; it never shows success. A discard made by any
OTHER path than `tCleareCallWindow`/`tCleareExchangeWindow` leaves the panel up
until the next refresh. The proposal's "Call"/"Exchange" captions, shared
background and focus outline were NOT built: no cell beside either field is
free, and an outline inside a field takes text height. Both fields were already
bold. Their `AccessibleName` is set (reaches nothing on win32 today).

## The exchange about to be sent (issue 355, 2026-11-22)

`pnlSentExchange` (designed `TElementPanel`, bottom band, `uMainLayout.SentExchangeRect`:
columns 17..23 of band row 0, above the call field; a `HAND_BLOCKS` row in
`gen_main_elements.py`) shows `PostUnit.SessionSentExchangeDisplayText`, which asks the
active contest's `SentExchangeDisplayText` (the parts its `DescribeSentExchange`
states, issue 577; Sweepstakes puts `#` before the serial). **On CW the report is shown as SENT, `5NN`, never the logged 599**
(NY4I, 2026-12-22): only the report part is replaced by
`DefaultSignalReport`, so a serial equal to 599 stays a serial.
Phone and digital show the report as logged; the exports keep 599. NOT below the spot comment: that is `pnlUserInfo`, and the quick-command
row is under it. The auto-send arrow travels over these cells, so the panel is sent to
the back. Refreshed by `MainUnit.RefreshSentExchange(For)` from
`DisplayNextQSONumber`, `DisplayBandMode` and the end of `RestoreToolWindows`; a
Preferences change of a MY fact is not wired yet.

## The radio panel: the active RADIO is a label, the rig's VFO is weight (2026-11-22)

Two facts the panel keeps apart (UI refresh proposal, "Radio display"):

- **The station's active radio** is the cyan tint (unchanged; it IS the state
  signal, `COLOR_ROLES_DESIGN.md`) plus `lblActive`, a designed `TLabel` in a
  fourth row. `SyncActiveTint` sets its CAPTION to `SRadioPanelActive` on the
  active radio's panel and to `''` on the other -- never `Visible`, because
  `ApplyContentMinimumSize` skips an invisible control and runs only on open,
  so a label shown by a later SO2R swap could fall outside the minimum.
  `RadioPanelsRefreshActive` re-runs it on both panels on every swap.
- **The rig's VFO A/B** is the readouts' `Font.Style`: `SyncVFOWeights`, run
  from `PanelEnableToForm` on 102/104, asks the two readouts' `Enabled` (which
  is that state) -- the named VFO keeps bold, the other goes regular, unknown
  leaves both bold. STYLE, not size: `ApplyLayoutScale` rewrites
  `Font.Height` on every resize and never the style. Readouts are
  `taRightJustify` in the `.lfm`.

The rules are `uRadioPanelState` (a leaf, unit tested). A quieter default
tint was NOT tried: no colour changes without a matched baseline.

## The band strip and score cells are flat (UI refresh proposal, 2026-11-22)

The totals grid's cells, its IDLE band headers and `pnlTotalScore` set
`TElementPanel.FlatRule` (`uMainGrids.BindMainGrids`): `BevelOuter` stays
`bvLowered` (so nothing moves and the `.lfm` and generator are unchanged), and
`BevelColor` becomes a colour derived from the panel's OWN resolved colours,
`uScoreCellStyle.FlatRuleRGB` (a leaf, unit tested). Any `BevelColor` other
than `clDefault` makes `TCustomPanel.PaintBevel` draw a plain pen frame instead
of the widget set's groove. The panel re-derives it in `SetColor` and
`FontChanged`, so a palette change needs no call. **The active band's header
is NOT flat**: `HighlightTotalsColumn` sets `FlatRule := False` on it before
the blue, so the marker is what it was. `0 Pts` is bold through
`PointsTotalBold` at `LayOutMainWindow`'s element loop. Do not set its weight
anywhere else, because that loop rewrites every element's style on each layout.
Abutting cells each draw a frame, so the line between them is 2 px. This
mechanism was rejected on the Mac in 2026-09 with a fixed colour (`uElementPanel`'s
bevel note), and the verdict on this one is on `BENCH_QUEUE.md`.

## A caption that is not centered keeps room at its own side (issue 522, 2026-12-22)

`TElementPanel.Paint` draws a left or right aligned caption `CAPTION_ROOM` (3 px)
off the edge it is aligned to; `TCustomPanel` draws it against the edge, so all of
`FitCaption`'s spare fell on the far side. A centered caption is still the LCL's.
The LCL's `PaintBevel` is private, hence the four lines that repeat it.

## Multipliers by mode share one totals cell (issue 55, NY4I's option (a), 2026-11-22)

The totals grid stays four rows. Where `Settings.Mult.ByMode`, each multiplier
row shows every mode that is ACTIVE or has QSOs and is credited
(`ContestCreditsModeKey`), in the QSO rows' order (CW, phone, digital), folded by
the sheet's slot (`MultiplierSheetMode`; Louisiana's digital is CW):
`CW/Ph Dom` over `12/6`. **One list serves both passes**:
`uTotal.ChooseTotalsMultModes` fills it in `UpdateTotals2`, and
`WriteMultRowLabel` / `WriteMultRowValue` read it, so a label and its numbers
cannot name different modes (`DisplayBandTotals`' only caller is
`UpdateTotals2`; a second caller must call `ChooseTotalsMultModes` first). The
wording is the leaf `uTotalsModeText` (unit tested): one mode is exactly the old
cell, a zero beside a count is written, all zeros are blank, and the label joins
the tags in front of the word the contest's `CW x` / `Ph x` captions share, else
the contest's all-modes caption. **Do not add a fit rule**: the cell's own
`FitCaption` shrinks and logs; `uTestTotalsModeText` measures `123/456` in the
All column at `WS_MIN` through a real `TElementPanel`.

## Tools > This Contest's Values; Correct Station Facts is a way into it (2026-12-03)

**View / Edit Log > Change Common Values** (`uCommonValuesForm`, 2026-12-03) is the second way into the
same engine, for logged contacts only; both call `uContestValuesForm.RunLoggedValueCorrections`.

`src/ui/lcl/uContestValuesForm.pas/.lfm`, MODAL, two steps on two alClient
panels (one visible). The rules are `uContestValues` (a leaf, unit tested);
the form renders them and calls the engine (`uStationFactChange`,
`uLogStore.LogStorePlanLoggedValues` / `LogStoreCorrectLoggedValues`,
`uEditQSO.AnnounceStationCorrection`). Plan:
`docs/CONTEST_VALUES_WINDOW_PLAN.md`.

- **The data is in the grid's cells**; the one typed field beside them is
  `FRows` (`TContestValueRow`: key, what it showed at opening, what the contest
  sent before, the tally). Drop-downs come from the grid's own pick-list editor
  in `OnSelectEditor` (`StationFactChoices`); "Follow the station" is a
  `cbsCheckboxColumn` ('1'/'0'), empty and reset on the Operator row. A refused
  value is red through `OnPrepareCanvas`. The grid event signatures take
  `AnsiString` explicitly (the LCL's 8-bit `string`).
- **OK is the default button** (`Lint-FormDefaults`), and `btnOKClick` first
  asks whether a cell editor of the grid has the focus: Enter typed there only
  ends the edit. The correction step has no default (its button changes logged
  contacts); `Default` and `Cancel` move between the steps in code.
- Tools > Correct Station Facts (`menu_correct_station_facts`, 10026) opens it on
  the CORRECTION step, where every correctable row is listed (edited rows
  ticked, others unticked) -- that is the old one-fact dialog's job, and
  `uCorrectStationFactsDialog` is deleted. Tools > This Contest's Values is
  `menu_contest_values` (10027).
- Operator is applied through `MainUnit.ApplyOperatorLogin`, which Login
  (`menu_login`) calls too. Edit QSO's `edtOperator` has a `PopupMenu`
  ("Change in all records...") that REPLACES its native cut/copy/paste menu;
  it is refused while the QSO has unsaved edits, and Edit QSO closes when a
  correction ran (its QSO changed under it).
- After applying, `uPrefsForm.ReloadPreferencesStationPage` reloads an open,
  untouched Preferences. Refused while the log is read-only or unusable. Not
  run on screen yet (BENCH_QUEUE).
- **It no longer asks about logged contacts after OK** (issue 594). The button to the
  correction step is the only way there; nothing is ticked for the operator.

## Tools > Sent Exchange (issue 594, 2026-12-31; NY4I has used it)

`uSentExchangeForm`, MODAL: what `{EXCHANGE}` sends in this log, one box per value the
contest's exchange is made of, and the line it makes, updated as you type
(`TMySettings.TryOut` / `EndTryingOut`, an overlay that is never saved). NY4I: building the
sent exchange and correcting facts are two jobs, so they are two windows.

- Which boxes: `uMessagePreview.FactsOfTheExchange` asks the CONTEST, by trying each
  value; there is no list of contests. Both windows store through `uContestValuesForm.StateContestValue`.
- An emptied box follows the station again, except a value the contest may send as none
  (`FactsSentAsNone`: the name and state of General QSO).
- The message editor shows what the message sends, with **Change...** when it holds
  `{EXCHANGE}`. Rows of the message list have a tooltip (`MessageRowHint`).
- `menu_sent_exchange` is 10029.

## The External loggers window (2026-11-24)

`tw_EXTLOGGERSWINDOW_INDEX` (slot 21, before `tw_Dummy11`) is the newest tool window, a copy of
HamScore's shape (`bsSizeToolWin`, `LeaveFormUnowned`, Escape closes, `caHide` + `CloseTR4WWindow`,
`FrmSetFocus` after a button). **Adding a window touches more than the form, and the compiler
sees none of the loops:** `VC` (enum, `WindowNames`, `menu_windows_*` = 10199 + ordinal), every
`to tw_..._INDEX` loop in `MainUnit` (eight of them, all re-pointed to the new LAST real window,
two had un-braced bodies the pascal hook flagged), `OpenTR4WWindow`'s `wi` table and arm, `ProcessMenu`'s
range guard, the default-size block beside HamScore's, `uMenu` (the row, its caption in the same
position, and `T_MENU_ARRAY_SIZE` +1), `tr4w.lpr` and `uProgramMain`'s uses. `Lint-MenuDispatch`
counts rows against captions. **The window's title is its menu row's text**, so the caption is a
resourcestring in `uMenu`. The form's captions are assigned at run time (`(assigned at run time)`
placeholders in the `.lfm`). The grid keeps its data in cells (two hidden columns: the logger's id
and the state's ordinal) with the state colour from `OnPrepareCanvas`, as the Preferences grid does.
Bench: how it looks, refreshes and resyncs on a real run (BENCH_QUEUE).

## Program messages from an earlier contest log (issue 461 part 1, 2026-12-13)

The Memory program box's fifth button (`&L`) opens `uPriorLogChooserForm`, a modal
`TStringGrid` of `uMessageImport.ListPriorMessageLogs(ContestDir, ...)`; the row's
path is the form's typed `FFiles`, the cell text `PriorMessageLogCell` (pure, unit
tested). OK reads the log in the form (`ReadMessageImportDatabase`) and a failure is a
`MessageDlg` that keeps the list open. Both imports then share ONE tail,
`uProgramMessageForm.PreviewAndApplyMessageImport` -- the `.cfg` path's old body; do
not copy it back. The plan says where it came from (`TMessageImportPlan.Source`), and
the preview's intro and the skip log's "line"/"row" follow it. A DIGITAL memory is its
own group ("CQ digital", "EX digital"); never let a mode fall through to phone.

## The program message titles (issue 394, 2026-11-28)

The Alt-P list and the message editor say which set and mode they show
(`uAltP.MessageWindowTitle`, pinned in `uTestAltPRows`). `uAltPForm` still knows nothing about
messages: `uAltP.DisplaymessagesList` hands it the title through `AltPSetTitle`, on every fill.

## A list that can hold a whole log supplies its rows on request (2027-01-01)

The Stations window is a `TListView` with `OwnerData`: `StationsShowRows(count)`, and `StationsOnCell`
answers for the rows being painted. Writing every cell of 4,263 rows took 2 seconds at start-up, and
nothing else painted meanwhile. Two traps of the LCL's `OwnerData`: it has ONE item object, which stands
for the row last asked for, so never hold it across another call; and it keeps that row's text, so a
refresh asks for `Items[-1]` first. `RestoreToolWindows` paints the log before it opens any window.

## A long job on the main thread shows `uProgressForm` (issue 600, 2027-01-01)

`ShowProgress(title, text, total)`, `StepProgress(format, done)`, `HideProgress`; total 0 leaves the
bar as it is. No message is processed while it shows, on purpose: a timer or a network QSO would run
over the same globals. It paints itself and only LOOKS at the queue, so Windows does not call the
program "not responding". Call `HideProgress` before every question and message, and never
show it in a headless run (`tSilentExport`).

## Ctrl+Alt+digit is skipped for the right Alt key (issue 599, 2027-01-01)

Windows reports AltGr as Ctrl plus the right Alt key, and AltGr+digit types a character on many
European keyboards. `uAccelerators.AltGrTypesInstead` answers True for the Ctrl+Alt+digit rows while
the right Alt key is down, and `uAppInputHooks.AcceleratorFor` then leaves the key alone. The two keys
also work from Preferences itself, which otherwise keeps every key, unless it holds unsaved changes
(`uAppInputHooks.RadioKeyInPreferences`). Ctrl-Alt-1
and -2 open the editor on the active profile's radio (`uPrefsForm.ShowPreferencesAtRadioSlot`). GUI
case: `radio-keys`.

## Help > How do I...? (issue 396 stage 4, 2026-12-02)

`uHowDoIForm` (designed, MODAL so PgUp typed in it never reaches the main menu's shortcut) renders
`uHowDoI`, which joins `T_MENU_ARRAY` (walked with `BuildTR4WMainMenu`'s three markers) to
`ACCELERATORS` by id and scores the rows with `uPrefsSearch.TPrefsQuestion`. The grid holds the
answer in its `Cells`; a row runs NOTHING (the menu holds Clear Log), so do not add a double-click.
A menu move or a new row reaches it with no edit; a key with no menu row (Enter, function-key
messages, editing keys) is not covered. `uTestHowDoI` pins the path against the built menu.

## macOS: no `TListItem.DisplayRect` while a window is opening (2026-11-30)

The cocoa widget set answers it with `NSTableView viewAtColumn:row:`. Asked from Alt-P's
`OnShow` it raised `NSInternalInconsistencyException` (`column < _columnCount`) and closed
the program (Intel, macOS 15.8; Apple silicon not tried). A Pascal `try` cannot catch it.
Measure after the window is up, with `Application.QueueAsyncCall` (`uAltPForm.MeasureOnScreen`);
`uTestListViewSelection` asserts the measurement is reached.

## A grid's own Paint must not wipe what a scroll will move (2026-11-28)

`TCustomGrid.ScrollBy` blits the screen (`ScrollWindowEx`) and repaints only the exposed strip, so
anything wrong anywhere on screen travels with the next scroll. `TLogGrid.Paint` whited out the
partly visible next row, and a few small scrolls left every row a slice. It now fills only below
`CellRect(0, RowCount - 1).Bottom`. The LCL DOES draw partial rows.

## Quitting on macOS goes through ExitProgram (issue 498, 2026-12-21; NOT YET COMPILED ON A MAC)

Cocoa's own Quit item and Cmd-Q used to end `Application.Run` without `ExitProgram`, so radio threads ran into unit
finalization (`EBusError`) and layout and settings were not saved. `uMacMenuBar.RouteQuitMenuItem` points that item
at the main form's own exit, and `uProgramMain` calls `ExitProgram(False)` after the run loop returns as the net for
any other way out. A scrolling form must not take scroll events while its handle is destroyed (`uPrefsForm.Destroy`).
`TProcedure` in a Darwin unit that uses SysUtils must be written `System.TProcedure`.

## A serial port's name must be readable on cocoa (2026-12-21)

Cocoa ignores `ItemWidth` for a `csDropDownList` combo, so the closed box itself must be wide enough for
`/dev/cu.usbserial-...`. That is one more reason port lists are `TSearchBox`: its list is measured each time it
opens, is as wide as its widest row, and starts further left when the form ends first (issue 521). `ComPortEnumerator.Describe` leaves out a description the name already contains.

## Coordinate with

Every other agent — each owns a window. `i18n` on any caption.

## Cocoa traps (measured 2026-12-04)

- **Cocoa does not keep a grid's scrollbar permanent.** `ScrollBars := ssVertical` still hides the bar
  when the rows fit, so the client width moves with the row count and `AutoFillColumns` does not run
  again. `FillGridFromColumn` re-fills on `LM_SIZE` there (`TCocoaGridRefill`).
- **Guard Mac-only code with `{$IFDEF DARWIN}`.** The Unix build defines no `LCLCOCOA`, so code behind
  it is silently not compiled.
- **`ParamStr(0)` on macOS is as typed**, possibly relative. `uAppPaths` makes it absolute at startup;
  go through it.

## Light or dark windows on macOS (issue 408, 2026-12-23; photographed on mac-ci, NY4I HAS NOT SEEN IT)

- `Settings.Display.MacAppearance` (System / Light / Dark, default Light) reaches
  AppKit through `uMacAppearance.ApplyMacAppearance`, the only place that calls
  `NSApplication.setAppearance`. It does nothing off macOS, and
  `MacAppearanceOffered` keeps the Preferences row (Appearance, a placed row)
  off the other platforms.
- **It is applied three times**: Light straight after `InitLCLApplication`, the
  stored value before the first dialog (`StartupMacAppearance` reads the file,
  because New Contest runs before the settings are loaded), and on Save through
  `uSettingsEffects`.
- Lazarus 4.8 has the code that answers a change of appearance but registers no
  observer for it, so the unit tells the LCL itself. With System chosen, a Mac
  switched to dark while TR4W runs is found by the once a second tick
  (`FollowMacAppearance`). That has never been seen to work: mac-ci could not be
  turned dark over ssh.

### Linux goes with the desktop (2026-12-23; run under Xvfb, NOT ON A DESKTOP)

- gtk draws the standard controls in the desktop's theme whatever TR4W does, so there
  is NO setting. `uDrawingDark.DrawAsTheDesktop`, straight after `InitLCLApplication`,
  says dark where `clWindowText` is lighter than `clWindow` (`IsDarkLook`, by
  luminance; no theme names). `tr4w.log`: "TR4W starts with its dark colors".
- **Once a run.** The gtk2 widget set reads the theme's colors as it starts and never
  again, and raises nothing at a change: asked later, it gives the old answer. A
  switch of the theme takes a restart.
- On a dark desktop the program never said "light", so `LightSystemColor` answers
  with fixed stand-ins (`GLightValues`), and Sample is still a light row.
- **`SetEntryColors` skips a field with no window yet**, so the colors given in
  `CreateMainWindow` are lost until the next change of mode. On a dark Linux
  `RestoreToolWindows` gives them again; elsewhere it is as it always was, an
  operator's own CALL color included (not looked at on Windows or macOS).
- **The Colors page is full there**: Preferences has a fixed width and gtk's font is wider,
  so with the longest color names In Dark is cut (31 of 180 pixels left). Not solved.
- **A picture of Linux in the dark**: Xvfb, a gtkrc with `bg`, `fg`, `base` and `text`
  under `class "GtkWidget"`, `GTK2_RC_FILES` pointing at it, `HOME` and `--settings` in
  a folder of its own, and the program copied into `tr4w/target`. There is no window
  manager on the builder: raise and focus with `xdotool windowraise` and
  `windowfocus`, then `import -window`.

### TR4W's own colors in Dark: ask `uDrawnColors` (step 2)

- **A pair of colors is asked for as a pair.** What looked bad was one half fixed
  and the other the system's. `DrawnElement` (a main window element, with or
  without a live rule's colors), `DrawnPair` / `DrawnFill` / `DrawnInk` (palette
  entries), `RoleColor` (what was a literal), `DrawnTextOn` (text on a given
  background). Light answers exactly what was there before. Never write
  `tr4wColorsArray[...]`, `clRed`, `clBlack` or `clWhite` at a place that draws.
- **The function keys have two rows in Preferences > Colors** (2026-12-23,
  `uFunctionKeyColors`): "Function keys" and "Function keys F5 to F8". They are NOT
  `TMainWindowElement`s; the grid's rows go by the name in the `colors` section
  (`FColorElements`). `DrawnFunctionKey` is what the window draws. Both colors at
  their defaults: the roles `crKey` / `crKeyMiddle` / `crKeyText`, so the text is
  still `clDefault` in Light and F5 to F8 the dark gold in Dark.
- **A sample asks for a look, it never turns the program.** `ColorsRowLook` goes to
  `ElementPairAs` / `FunctionKeyPairAs`, which take `aDark` and which the windows
  draw through too. Sample is Light also on a dark Mac: `LightSystemColor` holds what
  the system colors were when the program last said light.
- **The In Dark column is there where `uDrawingDark.CanDrawDark`** (macOS, Linux);
  `TPrefsForm.ShowInDarkSample` shows it on any platform, for a test or a picture.
  The last column fills the row and has no width token.
- **An operator's color is kept in Dark**: pass `aOurs` False when the entry is not
  the default. The other half then moves until it reads.
- **`uDrawingDark` is the state**; macOS and Linux set it. `WatchDrawingDark(Self,
  Apply)` in a window's create calls Apply now and at every change, and goes with
  the window. A window on `clWindow` / `clWindowText` alone needs nothing.
- **`clGrayText` does not read on the Mac's dark windows** (2.3:1). Use `QuietText`.
  A `TPanel` writes a disabled caption in it: use `TTextPanel` or `TElementPanel`.
- `uDrawingDark` holds nothing of TR4W's, so `uElementPanel` and `uSearchBox` may use
  it; `uDrawnColors` uses VC, and `build/lintlfm` would no longer link.
- Tests: `uTestDrawnColors` (every Light color pinned, 4.5:1 in Dark). A test turns
  Dark on with `SetDrawingDark(True)` on any platform and must turn it off again.
- **Pictures of a Mac**: `~/tr4w-dark-408/maclook.py` on mac-ci runs a bundle through the
  approved helper. Its jobs and answers must be two folders, under
  `~/tr4w-gui-test/jobs` and `/artifacts`; in one folder the answer has the job's
  name, and is read as "no windows".

## Minimise and the tool windows (#422)

- The tool windows are unowned, so minimising the main window hides them by hand
  (`uMainForm.HideWindowsWithTheMainWindow`).
- **A layout save asks `WindowIsOpen`, never `Visible`**, or a quit while minimised records the
  window as closed. A close handler that records "closed" also calls `ForgetHiddenWindow`.
- `OnHide`/`OnShow` fire on every minimise and restore, not only on an operator's open and close.

## The WPM cell follows the mode; the CW method cell does not (2026-12-30)

- The WPM cell (`pnlCodeSpeed`) is greyed, text kept, outside CW/Phone/FM
  (`LogWind.ShowCodeSpeedLive`, through the PROPERTY: `EnableElement` drops a
  write made before the handle, and `DisplayCodeSpeed` runs at startup).
- **The CW method cell is gray only when the method cannot key** (NY4I,
  2026-12-30: gray is for true faults), in `uStateBridge.ApplyKeyer`. It was
  gray outside CW too, and in SSB an open keyer port read as a dead one.
- **The mode-change trigger is `LogWind.DisplayBandMode`**, the one funnel every
  mode change passes (key, poller job, band change, SO2R swap); it re-greys the
  WPM cell. Display only.

## The totals grid's Parks row (POTA, 2026-12-22; NOT SEEN ON SCREEN YET)

- Where the open contest `OffersParkTools`, `uTotal` writes a "Parks" row
  (`uAppStrings.SParksWorked`) after the multiplier rows: the DISTINCT parks
  worked per band column and across the log in All. POTA has no
  multipliers, so it lands where they would be; with CW, phone and digital
  QSO rows it is the grid's fourth and last row.
- `CountParksWorked` runs once per `UpdateTotals2` (like
  `ChooseTotalsMultModes`) over `uScoreTotals.LoggedQSOView`, which is
  rebuilt with the totals on every log, edit and delete; both passes read
  `GShowParks`, so the label and the numbers cannot disagree. Counting is
  the leaf `uParksWorked` (a park's key is upper case, location dropped:
  `US-4562@US-CA` is `US-4562`), unit tested in `uTestParksWorked`.

## Contest time left (#243)

- The decision is `uContestTimeLeft` (one timed period only, UTC); `MainUnit` only paints it.
- Text, warning level and tooltip each come from the leaf; the tick writes each only when it changed.
- The warning colour is a rule in `RefreshMainWindowElementColors`' sweep, reading
  `GContestTimeLeftWarning`. Writing it only from the tick would be undone by the next sweep.
- `ShowHint` is set in code: the panel's `.lfm` block belongs to `gen_main_elements.py`.

## Passing the mic: the operator panel and Swap operator (issue 508, 2026-12-22; NOT SEEN ON SCREEN YET)

- Every login goes through `MainUnit.ApplyOperatorLogin`; the prompt is
  `MainUnit.PromptOperatorLogin` (Login, OPON, Ctrl+Alt+I, a click on
  `pnlCurrentOperator`, and the swap with nobody to swap back to).
- **The previous operator is ONE variable, `MainUnit.GPreviousOperator`,
  written only inside `ApplyOperatorLogin`**, after the call passes its check
  and before `CurrentOperator` is overwritten. The decisions are the leaf
  `uOperatorSwap` (`PreviousOperatorAfterLogin`, `SwapOperatorTarget`; unit
  tested in `uTestOperatorSwap`): a changed call keeps the old one, the same
  call again keeps the previous, '' means open the prompt. Not saved.
- Control > Swap operator is `menu_swap_operator` (10519), **Ctrl+O** (free
  since the Missing Mults report went; not Ctrl+Alt+O, which is AltGr+O, a
  Polish letter). Caption `uAppStrings.SMenuSwapOperator`.
- The panel's click is wired in `TTR4WMainForm.Loaded` (with `crHandPoint`):
  its `.lfm` block is `gen_main_elements.py`'s and carries no event.

## The park at the cursor, and the park pointed at (issue 515, 2026-12-22)

- **`MainUnit.ShowParkAtCaret`** writes the line under the entry fields: the park
  at the caret with its number, on every change, on Left, Right, Home and End and
  on a click. The rule is `uPOTAParkChoice.TypedParkAt` (a leaf, unit tested): a word that
  is no park yet leaves the line alone, and "not in the park list" waits until no
  digit can follow (`US-1234` may become `US-12345`).
- **Hints: `uParkHint.ShowParkHint`**, called from a mouse move. The LCL shows one
  hint per control, so a new text cancels it and starts the next.
  `TLogGrid.ParkAtPoint` answers the one park of a wrapped Park cell, in
  `DrawCell`'s font, pad and lines. In the exchange box a character's place is
  MEASURED, which holds only while the text fits the box: longer, the LCL cannot
  say how far it is scrolled and the hint lists every park.
- All of it asks `OffersParkTools`.

## The POTA Ctrl-T reminder (issue 507, 2026-12-22; NOT SEEN ON SCREEN YET)

- `pnlParkReminder` (`mweParkReminder`, `'PARK REMINDER'`, uVisStyle, so
  hidden until shown) is a TWindows[] row in the TOP band: row 6, columns
  0..23, under the totals grid and left of CONTEST TIME LEFT (columns
  24..31). That strip was the only free run of cells long enough for the
  text; the bottom band's free cells are 1 and 4 wide. **Its right edge is
  NOT its 24th cell**: `uMainLayout.ElementRect` ends it at
  `TotalsGridRight` (the All column's right edge, NY4I), because no whole
  number of cells matches the grid's `Round(ws * 2.5)` pitch. The
  generator writes the `.lfm` width from its twin (`totals_grid_right`),
  and `uTestMainLayout`'s e2 oracle (`OldWindowRect`) states it too.
- `MainUnit.SetUpParkReminder`, at the end of `RestoreToolWindows` beside
  `SetUpContestTimeLeft`, shows it with `uAppStrings.SParkRepeatReminder`
  where `ContestIdentity(Contest).OffersParkTools` (the answer that hides
  the park menu rows) and hides it with no caption elsewhere. It is a LABEL
  in `uMainLayout.ElementTextRole` (regular weight); the caption is fitted
  by `TElementPanel.FitCaption` like every element's.
- `uTestMainLayout.Test_TheParkReminderHasCellsOfItsOwn` shows the form
  off screen at ws 13, 17 and 27, checks POTA shows it and the Florida QP
  does not, checks its rectangle against EVERY control in the three bands,
  shown or hidden, and checks the caption fits; it prints the measured
  rectangle and font.
- The `ELEMENT_COMPONENTS` map and the published fields carry a "GENERATED"
  marker but `gen_main_elements.py` does not write them: add both by hand.
- Seen once, cause not established: after a new `TMainWindowElement`
  member, `fpc.exe` itself crashed on a `Build-App.ps1 -Incremental` (an
  unhandled exception, no diagnostic), and the full build was clean. If an
  incremental build crashes after that enum changes, build in full.

## The minitour row (issue 484, 2026-12-16; NOT SEEN ON SCREEN YET)

- **A control designed `Visible = False` has NO WINDOW** until it is shown:
  `TWinControl.CreateWnd` makes handles only for visible children. An accessor
  guarded by `ControlUsable` (which demands `HandleAllocated`) therefore can
  never SHOW such a control -- the show is dropped. That is why the tour row was
  never seen in 5.x. `Visible`, bounds, `Caption` and a width need no window:
  guard those on nil (and the main thread), as `ShowTourRow` does.
- **A `TProgressBar` cannot be coloured**: no bar-colour property in the LCL, the
  win32 widget set never sends `PBM_SETBARCOLOR`, and the comctl32 v6 manifest
  themes it. D7 (no v6 dependency in its manifest) drew the tour bar yellow on
  black. The tour bar is now `pnlTourBar` (black `TPanel`, `ParentBackground`
  off) holding `shpTourFill` (yellow `TShape`, registered in `uMainForm`'s
  initialization), width from `uMinitour.MinitourFillWidth`. The tour's first
  minute sweeps the shape (`atTourMarquee`, 100 ms, only for that minute).
- `MainUnit.ApplyMinitourSetting` is the ONE way the row is shown, hidden and
  placed: called at the end of `CreateMainWindow` and by the setting's effect.
  `LOGWIND.DisplayTourDuration` draws and never clears a sheet;
  `ShowTourDuration` (the minute tick) also clears the dupe/mult sheet at a
  tour's start. Do not call the tick's version from a display path.

## The Digital window (issue 460, 2026-12-13)

- `uDigitalForm` (slot `tw_DIGITALWINDOW_INDEX`, Windows > Digital) draws a `TDigitalTokenizer`
  in a stock `TPaintBox`. The tokenizer IS the data (words, calls, dupe flags), so its
  `Invalidate` after a feed is the control asking for its own repaint, not the forbidden
  shadow-data kind. No custom class is in the `.lfm`.
- Bind the engine's text handler on show; unbind on close and in the destructor, never on
  hide (`OnHide` fires on a minimise and the engine's text would be lost).
- A click goes through `uDigitalClick` (call window via `PutCallToCallWindow`, exchange via
  `SetEntryText`), then `FrmSetFocus`. Detail in `.claude/agents/fldigi.md`.
- **The contest's received exchange is boxed** (NY4I): `uDigitalText.FindDigitalExchangeRuns`
  over the contest's `TExchangeShape` (read on show; only the Field Days state one) and
  `LOGDUPE.DomesticTableKnowsQTH`, asked again at each paint AND each click, so the box and the
  hit-test cannot disagree and nothing is cached. RX lines, whole words, never a call first,
  never the word still arriving. A plain click on any word of a box takes the whole run
  (`uDigitalClick.DigitalClickTakesRun`); Ctrl+click still takes one word. Never bold: the
  hit-test is fixed columns. A 3-character class (`12A`) passes `DigitalWordIsCall`, so such a
  run never boxes.
- **A run click REPLACES the exchange field** (an exchange sent twice is never taken
  twice); a single word still appends. A right-click can be Enter to the main window
  (`DIGITAL RIGHT CLICK SENDS ENTER`, toggled and saved from the pane's menu;
  Shift/Ctrl+right-click always opens the menu).
- **Dupes and new multipliers are coloured with the main window's pairs**, back AND fore
  (`mweQSOB4Status`, `mweNewMultStatus` -- what `uProgramMain` hands WSJT-X), read at
  paint. The rule is `LOGEDIT.ClassifyWorkingCall`, SHARED with `uWSJTX.EvaluateCQDecode`
  (dupe wins; a dupe only where `MarksDupes`; mults only where `DoingAnyMults`; no grid
  here, so no grid mult). Asked once when the word becomes a call
  (`TDigitalToken.CallClass`); a later QSO does not re-mark. A dupe stays clickable and
  underlined, never struck out.

## The Digital window, the 2026-12-14 additions (issue 460; UNBENCHED, NOTHING COMPILED)

- **Font scaling is the telnet window's rule, shared:** `uFontScale.ScaledFontSize` (pure, clamped) replaced the copies in `uTelnetForm` and `uStationsForm`; the Digital window sizes DIGITAL_COLUMNS (64) characters to the pane width, 8 to 28 points. `RowHeight` and `CharWidth` already measure the font, so the scroll bar and clicks follow.
- **The bottom strip** (`pnlSend`): RX/TX toggle button, Clear RX, the send line, Send. Pure decisions live in `uDigitalWindowRules` (enable prompt, free-form refusal and frame, launch ownership, RX/TX toggle). The enable question is asked once per operator open (`TfrmDigital.AskToEnable`, set by `OpenTR4WWindow` from `aTakeFocusBack`, so a layout restore at start-up does not ask) from a queued call, not from OnShow.
- **The MMTTY window is gone** (unit, .lfm, .lrj, .lpi entry, .lpr line, menu row and its count). Do not restore it.

## The log grid's right-click menu belongs to `TLogGrid` (issue 575, 2026-12-26)

Assign `OnPlayRecording` and the grid has the menu; the main log, View / Edit Log and Search Log do.
A right-click selects the QSO under it, and there is no menu where there is no QSO
(`RecordAtPoint` = -1). Search Log's rows are RESULTS: map them to the log record first. A modal log
window can cover the main status line, so it passes a `TRecordingSay` and shows the words itself.

## A window opens inside the work area, through ONE helper (issue 492, 2026-12-19; NOT SEEN ON SCREEN YET)

`uLCLFormHelpers.FitFormToWorkArea(aForm, aMonitor = nil)` is the one place that keeps a form inside the monitor's work area. Do not write another clamp. It skips minimised and maximised forms, measures the real frame from `ClientOrigin` (the 40x100 allowance of issue 465 only if that reading cannot be believed), leaves a window alone whose four corners are on some monitor's work area (a window straddling two monitors stays put), allows one border's overhang on the left, right and bottom but never the top, and otherwise caps the size (`uWindowSnap.CapWindowSizeToWorkArea`, pure and unit-tested) and calls the LCL's own `MakeFullyVisible`. It logs `[Display] ... moved inside the work area` only when the bounds really change; an `(allowance)` tag there means the frame could not be measured.

- **Callers:** `CentreOverMainWindow` (every modal through `ShowModalOverWin32Parent`), `TryRestoreFormBounds` (Log Edit, Log Search, Panadapter), `TfrmBandPlan.RestoreSavedBounds`, `MainUnit.OpenTR4WWindow` (every tool window except the main window) and `TfrmEditQSO.HandleShow`.
- **Why Edit QSO needed its own call:** `HandleShow` runs `FitLayout`, which grows the form and re-centres it about its old centre with no work-area check, so it undid the issue-465 placement (top at -17 on a 1280x800 screen). The call is NOT inside `FitLayout`, because `uTestEditQSOLayout` calls `FitLayout` on a form shown off screen on purpose.
- **Why the Rotator needed `OpenTR4WWindow`:** a non-modal tool window gets the default 220x200 rectangle, and its `.lfm` `Constraints.MinHeight = 376` grows it afterwards, past the bottom of the screen. The old `EnsureRectOnScreen` checked the rectangle before the constraints grew it, and only rescued a window with less than 100x60 showing.
- **The saved-layout check is portable now** (2026-12-19): `MainUnit.EnsureRectOnScreen` / `RectIsOnScreen` (the start-up relocation of a window whose monitor is gone, a separate path from `FitFormToWorkArea`) ask `MainUnit.NearestWorkArea`, which is `Screen.MonitorFromRect(R, mdNearest).WorkareaRect`. The user32 imports and their off-Windows "cannot validate" stubs are deleted, so on Linux and macOS a saved window on an absent monitor is relocated for the first time. Not run on screen off Windows yet (BENCH_QUEUE).
- **A relocated window is "moved by the operator" only when it is not at `RelocState.PlacedRect`** (2026-12-19, the layout flip-flop). The decision is ONE pure function, `uWindowSnap.RelocatedWindowSaveRect` (with `BoundsMatch`, moved there), used by `FindAndSaveRectOfAllWindows` and `RevalidateOpenWindowsOnScreen`. Comparing the live rect with the SAVED one alternated every call (the saved rect becomes `OrigRect` on the first save), so the 5 s autosave rewrote `tr4w.json` every tick. Untouched, the file keeps `OrigRect`; a reopen in the same session opens at `PlacedRect` (`OpenTR4WWindow`). Every TR4W placement of a relocated form re-stamps `PlacedRect` from the form's bounds (`NoteRelocatedPlacement`: after the show, after a Revalidate rescue, after the main window's show), or a Constraints growth or `FitFormToWorkArea` would read as a move. Pinned in `uTestWindowSnap`; not seen on screen yet (BENCH_QUEUE).
- **Open:** a reused modal whose `Position` is already `poDesigned` is not re-centred on later opens, so it must call the helper from its own `OnShow`. `TfrmBandPlan.RestoreSavedBounds` duplicates `TryRestoreFormBounds`. gtk2 and cocoa: the `ClientOrigin` frame reading is unproven there.

## macOS: a form freed before the message loop turns (`uMacScrollGuard`, 2026-12-23)

- Lazarus 4.8's Cocoa widget set keeps a bare pointer to the last scrolling
  control whose range changed and adjusts it at the next turn of the loop
  (`TASyncLCLControlAdjustSizer`). A form freed first is an access violation in
  whatever runs then; the trace shows address 0 under `lclSyncCheck`. Only where
  scroll bars are always shown.
- `InstallMacScrollGuard` gives it a stand-in whenever a form goes. The program
  and the unit tests install it. A scroll box or frame freed while its form lives
  is NOT covered.
- **Never photograph a window that is off the screen in a test** (`GetFormImage`):
  Cocoa aborts the process and gtk2 gives another picture. Measure instead.
- A crashed unit test prints its stack now; on macOS turn it into names with
  `atos -o <exe> -l <load address>`, the load address from the RunSuite line.

## The possible-calls strip shows a call whole (issue 576, 2026-12-26)

- `uMainForm.FitPossibleCallColumn` gives each column the larger of the layout's
  width (`DefaultColWidth`) and the call's own width measured in bold. Anything
  that sets `DefaultColWidth` or the strip's font resets every column, so it must
  call `FitPossibleCallColumns` afterwards.
- NY4I saw it on screen. The strip can still run past the right edge; a call out
  there is scrolled into view when it is selected.
- **A TStringGrid scrolls only when `Col` changes**, not when columns widen under
  the selection. `KeepSelectedPossibleCallInView` does that, from
  `FitPossibleCallColumns` and the strip's `OnResize` (Codex's review).
- **The selected call is bold with a black outline** (`lstPossibleCallDrawCell`)
  and keeps its own colors, a dupe or not. The LCL's focus
  line is red by default (invisible on a red dupe) and drawn only with the focus.

## The Statistics window (issue 184, 2026-12-29; NOT SEEN ON SCREEN YET)

`uStatisticsForm` (slot `tw_STATISTICSWINDOW_INDEX`, Windows > Statistics) has one tab per
statistic; Operators is the first. It reads no log: `uOperatorStats.LogOperatorStats` is emptied
in `DisposeOfMemoryAndZeroTotals` and fed by `LoadinLog` and `LiveQSORelease`, BEFORE the X-QSO
test, because `uOperatorList` counts an X-QSO. Keep a further statistic the same way.

## The YCCC SO2R box window and page (2026-12-29)

- **Setting a brush's Color takes its Bitmap off.** The striped arrows (blend) were gone at the second refresh, and a
  test that drew the window once did not see it. A lamp gets a color or a pattern, never both, and a test of a
  window with a refresh timer refreshes twice.
- Hardware > SO2R box (`NAV_SO2RBOX`, `laySO2RBox`) is hand-wired; the mode and the blend come from the box, so they
  are gray without it. Latch and Split Stereo are TR4W's and are not.
- The List of Commands (`uMessagesListForm`) opens OTRSP, SPAN and MY_ as a menu beside the row
  (`MESSAGE_ROW_GROUPS`).
- A click on a tool window brings all of them in front of the main window (issue 589).

## Where the default button stands (2026-12-30)

- **Windows first, macOS and GTK last.** A row is designed the Windows way; `uLCLFormHelpers.PutDefaultButtonLast`
  moves it once, after streaming, and `DefaultButtonGoesLast` lets a test look at both. Done in Preferences, New
  Contest and Edit QSO only; the other dialogs with a default button still have the Windows order everywhere.
- `Application.ShowButtonGlyphs` is `sbgSystem` (`InitLCLApplication`), which hides button images on Windows and
  macOS. A button that shows an icon of ours sets `GlyphShowMode := gsmAlways`, as the cluster toolbar does.

## Two things macOS does differently (2026-12-30)

- **Which Shift key is asked of `uShiftKeys.ShiftKeysPressed`, never of `GetKeyState`.** An LCL OnKeyDown gets
  `VK_SHIFT` for both keys. `GetKeyState(VK_LSHIFT)` means "either one" on Cocoa and gtk2, and Cocoa has no
  answer for `VK_RSHIFT`: both keys sent "RIT down" on a Mac.
- **A `TButton` has a fixed height on macOS** (the rounded bezel), so in a window that scales its controls the
  caption outgrows it. The radio window's Spectrum button is a `TSpeedButton`, which is drawn at any size.

## The rotator presets (issue 462, 2027-01-01; photographed in a test, NOT USED BY NY4I)

- `uRotatorPresetsForm` edits a label and a value for each of eight slots. Its rows are one panel with
  `ChildSizing` and the form is `AutoSize`, so a longer caption or a larger font needs no layout code.
  Copy that for a small form of rows.
- **A preset button never loses its value.** `uRotatorPreset.PresetTextToFit` (a leaf) shortens the
  LABEL; the hint then has the whole text. The room is measured from the panel and from what this
  desktop's buttons need beside their text, and asked again at every resize. An `&` in a caption
  typed by the operator is doubled.
- `TfrmRotator.EditingPresets` stays True while that window is open: `uEditingKeys` leaves Enter and
  the number pad to it, and the call window does not fill the destination meanwhile.
