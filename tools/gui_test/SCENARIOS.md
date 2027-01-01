# Python documentation scenarios

## Bench-queue checks

See [GUI_BENCH_TEST_PLAN.md](../../docs/GUI_BENCH_TEST_PLAN.md) for actionable UI batches and equipment limits, and [GUI_BENCH_RESULTS.md](../../docs/GUI_BENCH_RESULTS.md) for the first evidence. Refresh BENCH_QUEUE from the non-worktree file before triage; do not replace another agent's later queue edits with a stale copy.

`bench_queue.py` parses all checkbox states and multiline requirements into an ignored artifact index. Signals overlap and are only search aids. `stage_main_build.py` snapshots the exact user-selected main executable and matching symbols/runtime files; it rejects mixed symbol/runtime snapshots and explicitly marks unknown source provenance. `bench_ui.py` uses the shared session, journal, foreground capture and no-CW entry helpers. It locates the two main inputs by their observed top-to-bottom order; it never assumes equal-left fields are ordered.

Run `python tools/gui_test/stage_main_build.py` before a new batch. Stage its app.zip under the returned VM root using SSH, then prepare a **fresh** run directory with disposable settings, CTY.DAT and dom, no radios/loggers and no existing contest database. `python tools/gui_test/vm_run.py bench-basic --root <that VM root> --run <fresh run> --output <new evidence folder>` captures the new-contest label matrix and logs the three CW Open score fixtures using Ctrl+Enter. It then reads menu states and closes normally. A retry needs a new disposable run directory; never resolve an unexpected filename collision by approving a replacement.

`bench-catalog` reads the visible list, including inactive entries, without creating a contest. This established that KVP is displayed as KV PRVENSTVO ZRS and Locust is inactive with no setup inputs. `bench-basic` records Locust as NOT RUN and continues; it does not silently pass that source item. A successful task is still pending semantic screenshot review until the results document supplies the verdicts. Fatal-log/timeout diagnostics use bench-workflow.json to find the owned process for dump collection; ordinary harness assertion failures preserve diagnostics and stop only their own application.

Run the eleven portable guard/parser/staging tests with `python -m unittest discover -s tools/gui_test -p "test_*.py"`. They do not replace live checks, certify other operating systems or prove physical radio/keyer behavior.

## Guide scenarios

The application-facing work is Python. `vm_run.py` uploads the Python modules, creates a temporary limited-privilege Interactive Scheduled Task for GUI-TEST over SSH, polls its outcome, retrieves artifacts and removes the completed task. Its PowerShell bootstrap is only a Windows scheduling bridge, not a second UI driver.

The test user must already be logged in. Do not run a second GUI job or operate the same desktop during a scenario. The runner refuses an existing TR4W process or an existing named scenario task. It uses sequential SSH commands with ConnectTimeout=60. It does not install a service, enable automatic login or require the test account password.

From a workstation with Python and working SSH/SCP:

```text
python tools/gui_test/vm_run.py preferences --output build-out/cwops-captures
python tools/gui_test/vm_run.py preferences-audit --output build-out/cwops-captures
python tools/gui_test/vm_run.py station-hints --output build-out/cwops-captures
python tools/gui_test/vm_run.py new-contest --run cwops-001 --output build-out/cwops-captures
python tools/gui_test/vm_run.py cw-open --run cwops-001 --output build-out/cwops-captures
python tools/gui_test/vm_run.py cw-open-qso --run cwops-001 --output build-out/cwops-captures
python tools/gui_test/vm_run.py cw-open-collision --run cwops-001 --output build-out/cwops-captures
python tools/gui_test/vm_run.py cwt-messages --root C:\TR4W-Test\certified-7668 --run cwt-messages-001 --output build-out/message-review-cwt
```

The root defaults to C:\TR4W-Test. The fixtures must already be staged as described in README.md. `new-contest` and the first `cw-open` run use a run directory with no saved last-log shortcut; `cw-open` subsequently opens the existing single CWOPEN database. The QSO scenario **writes a practice contact**; use it only in disposable data. Its current known example is K6RB / 1 ROB. Repeating it can encounter a dupe; a screenshot-only outcome is explicitly marked for human review, not claimed as a comprehensive logging/scoring test.

Message captures now program the actual memories instead of photographing generic defaults. `message_workflow.py` is shared by the CW Open and CWT scenarios. It follows the D7 guide's CWO F1/F2 and fill-key layout, substitutes TOM for MARV, edits CQ/S&P/Other banks and reads back every changed Message column. It preserves the special S&P F1/F2 and F10 entries. Caption fields are cleared only when enabled; Other-message captions are disabled in the observed UI. No function-key message is transmitted.

`cwt-messages` requires a separate disposable run directory with CTY.DAT, dom and fresh settings; it creates CWops Test (CWT), or reopens the one existing CWOPS database. It uses W1AW/TOM/FL as demonstration values, programs CQ CWT and the non-member TOM FL exchange (no serial), captures all three banks and closes normally. The exact MY GRID startup prompt may be declined in this message-only fixture; any unexpected modal fails. Both message scenarios close through the application's exit confirmation to preserve changes. The matching-x86 certified build/symbol safeguards in README.md apply before launch.

The incremental `radio-messages` phase uses the same message routine against the previously owned CWOPEN PID. `radio-finish` closes that owned log normally. These attach phases are the explicit exception to the runner's existing-process guard; do not use them against an operator session.

To refresh the walkthrough's screenshots, use `guide-cwo` with the disposable radio-retry-001 fixture and `guide-cwt` with cwt-messages-001, both under the certified root. They reopen the saved logs, verify all 27 expected message values without rewriting them, capture the editor/banks using the foreground visible frame, and close normally. Reopening thus also checks that the programmed examples persisted. `new-contest` and `cwt-setup` capture their setup dialogs in the separate guide-setup-001 directory without creating contacts.

`guide_capture.py` centralizes the saved radio/profile/network and cluster illustrations. It reads the existing K4/NC7J definitions and cancels inspection dialogs; it neither activates a different profile nor tunes/keys the radio. Cluster capture connects the saved NY4I-2 host and requests recent spots. The bandmap illustration temporarily enables All Bands and All Modes to expose received traffic, then restores the observed check states in a finally block. `guide-bandmap` refreshes only this cluster/bandmap portion. All phases use one VM worker at a time.

`cw-open-collision` requires the existing same-date CWOPEN fixture, opens the current setup dialog, reproduces the collision and selects No. It does not exercise a destructive Yes path.

`preferences-audit` navigates by real keys in the visible left-hand region. It identifies selected pages using the running application's section diagnostics, not a source-derived list. It captures actual forward/reverse focus and Windows UI Automation HelpText. Stable page tags let captures be correlated, but this does not prove every designed page exists. A lack of page diagnostics fails the test rather than inventing names from geometry. Windows UI Automation's missing Name/HelpText is recorded as an accessibility observation; tooltip absence requires a hover check.

The initial Station hover case uses the fixture's displayed FN31 to identify Grid square, waits for it, moves outside and into its center, and captures the result. This is a targeted check, not full hover coverage. The semantic field name came from the visible page. `session.py` centralizes launch, full control dumps and settled screenshot capture for all callers, including the original pilot.

Artifacts live under C:\TR4W-Test\artifacts\<scenario>. Archive one run before repeating a scenario, since filenames are reused. On failure inspect result.json, windows.json, failure.png if present, the scoped application log and C:\TR4W-Test\readiness\scenario-runner.log. A timeout leaves the named task for diagnosis; do not blindly delete a running task or kill unrelated application processes.

Generate the site work list separately:

```text
python tools/gui_test/screenshot_plan.py
```

This inventories the current local MkDocs source and writes docs/GUI_SCREENSHOT_INVENTORY.csv. It does not launch the UI or claim pending captures are complete. No new dependencies are added for inventory generation.

## Bench queue scenarios

The `release-ui` suite case checks upcoming contest order and selection retention, drags the main window wider and taller, and checks the sent exchange above the call field. It opens Rover from the Tools menu and the call field, then verifies two saved county rows from one practice contact. The `messages` case inserts `{ROVERQTH}` through **List of commands** and verifies the saved text after reopening the log.

To refresh the 5.1.0 guide captures, extract the Windows x64 release installer into a staging directory and copy its `tr4w.exe` to `tr4w_fpc.exe` in that directory, the name the runner launches. Pass that copy as `--exe` and the extracted directory as `--data-root` to `run_suite.py`. Select `--case release-ui --case wizard-station --case wizard-extras --case messages`. The suite checks the matching debug file and archives the exact build alongside the captures.

`bench_preferences.py` drives visible searches, three-page Cancel/Save/restart and cleanup phases, and per-button overview navigation. Station and contest storage are checked after normal application exit. Failed navigation is retained per action rather than masked by later successes. `bench_log_names.py` tests startup collisions and physical title-bar cancellation; `bench_entry_errors.py` checks refused and corrected CW Open exchanges with Ctrl+Enter to avoid CW. `contest_forms.py` and `qso_entry.py` hold shared form/entry operations.

Use `prepare_fixture.py` for a new isolated run; SQLite backup makes a consistent clone and `--database-name` allows the guest's current local date for collision tests. `session.py` records each owned PID in owned-process.json, including relaunches, so failure collection targets the correct process. `vm_run.py` uses one interactive GUI task and sequential SSH, collects logs and artifacts, and captures fatal dumps before stopping owned workers. Use the pinned main executable and matching symbols, not a worktree build.

See [bench results](../../docs/GUI_BENCH_RESULTS.md) for exact phases, snapshot hashes, evidence and unresolved requirements. A successful task does not replace screenshot review; background/page-selection mistakes can invalidate an individual assertion.


Licence-year cases bench-year-euhfc and bench-year-kvp use fresh fixtures, create year 64, inspect the closed SQLite config and reopen Preferences via visible search. bench_years.py reuses contest_forms and bench_preferences; it records saved and reopened observations before asserting. A failure never accepts a queue item. bench-county-inspect only gathers form discovery evidence; it accepts no county behavior requirements.


County validation now uses bench-county-check and bench-county-texas. bench_county.py checks Florida states, Minnesota name retention, unchanged parties, 7QP and county selection; final creation verifies the closed database. Native combo item_texts supplies list indices, and the displayed county code is asserted before creation. bench_switch.py checks File > Open Log cancellation and an already-open name, reusing the shared collision helpers from bench_log_names.py. bench-prefs-audit reuses preferences_audit.py to record actual forward/reverse focus cycles; it accepts no semantic Tab-order requirement without review.


Current e1e4 unattended batch completed the 47-page focus audit and reviewed Station, Appearance, Operating and search-cycle sequences. Detailed results, accepted scope and issues #300, #301 and #304 are in docs/GUI_BENCH_RESULTS.md. All scoped GUI processes closed and original mutable Preferences fixture values were restored. Pending semantic page reviews, hover help and exports remain explicit queue work.


bench_exports.py drives real ADIF/Cabrillo export, the station-summary form, internal file viewer and post-viewer optional upload question. It answers No to uploads using session.answer_question, which validates the complete prompt context before selecting an explicit Yes/No answer. Contact-edit tests reuse qso_entry.open_contact_editor and verify Cancel/No and Save/Yes by reopening the contact. EUHFC/KVP sent-year tests and an IARU captured-zone comparison use isolated one-contact logs; CW Open uses a fresh three-contact log. evidence.preserve_generated_file rejects a stale export and records timestamp/digest for rewritten output. The shared entry driver replaces an existing suggested exchange when a full test exchange is supplied. Detailed expected/actual results and scope are in docs/GUI_BENCH_RESULTS.md.

What Save and a refusal do (written 2026-12-23, first run 2026-12-24; what is still opt-in, and why, is in `run_suite.OPT_IN_CASES`). `prefs_run.PrefsRun` is one run that opens Preferences, types, presses its buttons and reads every box the program puts up; use it for a new Preferences case. Each case launches the program itself, and a failed step cancels Preferences before the next one.

| Case | Issue | What it asserts |
| --- | --- | --- |
| `save-apply` | 529 | CW speed typed and SO2R ticked: nothing in the main window or `tr4w.json` before Save; Cancel, No puts both back; Save applies them. The log level changes at Save only. Another station profile keeps what was typed on other pages. |
| `save-refused` | 532 | Network, WSJT-X, band map and Backup: one box names the value, the window stays on that page with the text, the other page's change is saved; corrected, Save closes. |
| `save-country` | 533 | DL typed and saved, emptied and saved: K, not stored; the same after a restart. |
| `save-zones-cwopen`, `save-zones-cqww` | 530 | CQ 5 and ITU 8 as opened; both follow the callsign; a typed zone is kept, an emptied one goes back; the Station default column. |
| `save-listeners` | 487, 528 | WSJT-X port moved, off, on and taken by another program; N1MM listener on, kept by another Save, moved, refused, off. Windows' own socket list and a heartbeat from the script. |
| `save-star`, `save-qtc`, `save-alert` | 528, 487 | The star before the QSO number; the log's QTC column; a disconnected radio's name in ALERT COLOR, also after a restart. |
| `ss-refused` | 509 | Sweepstakes: unknown section and missing serial are named, nothing is logged, the cursor is after the wrong word. Also that nothing is said to be missing when precedence, check and section were given (issue 553). |
| `park-setup` | 501, 502, 516, 503 | The state row's place, Tab order and gap; a park not in the state; a park not in the list; the log's file name. |
| `park-values` | 516, 512 | The same caution in Tools > This contest's values; a park in another state refused there, a corrected one stored. |
| `park-spot` | 500 | A double-click on a cluster console line fills the exchange with the parks in its comment. |
| `keyer-editor` | 550 | The WinKeyer editor from Preferences and in the setup wizard: the two key ports, every input inside the group and none over another, the captions by OCR, Tab in reading order. Nothing is saved. |
| `field-day` | 553, 554 | A new Field Day log with class and section given warns of nothing; a second start on the saved settings calls no setting unknown. |
| `open-log-160` | 535 | An ARRL 160 log whose callsign is the station's own: one box at Save, nothing at the next Save or on the way back, the DX exchange after a restart with the contacts as they were, the same the other way round, and the Setup Wizard's result page. Until the restart the log takes what it took. |
| `log-parks` | 524 | Parks of this log: the two buttons, a narrow and turned grid, what was typed, Cancel and Escape, a park of another state, the matches, every park removed. |
| `dx-party-dx`, `dx-party-dx-florida` | 481 | We are the DX station, in the Texas and in the Florida QSO Party: the default exchanges, the word in the list of commands, what is keyed for DL and KP4 (from tr4w.log). The callsign is changed in Preferences > Station (issue 556). |
| `dx-party-dx-arizona`, `-salmon`, `-newengland` | 555 | The same station: the log opens, and the CQ and S&P exchanges hold `{MY_DXCC_PREFIX}`, in New England `DX`. Nothing is said about MY STATE (issue 559), and in New England NY4I without one is still warned. |
| `party-exchange` | 557 | Eight new QSO party logs: the default CQ exchange, one contact, what was keyed, and that the log holds what we sent. |
| `keyer-sidetone` | 560 | A WinKeyer with no sidetone chosen reads `Keyer's own setting`, in Preferences and in the wizard, with Sidetone on ticked; 666 and 4000 where chosen. The keyers' ports do not exist; only the last step, the wizard's result page, makes TR4W try one. |
| `keyer-absent` | 565 | A WinKeyer made in the wizard on a port that is not there: the CW box says WK, and for a minute TR4W tries the port every two seconds and answers all the while. |
| `keyer-editor` also | 547 | The YCCC SO2R box is a choice in the port list, and grays only what its keyer has not. |
| `keyer-editor` also | | A message of the editor, opened over Preferences, is in front and has the keyboard after a turn to another program and Alt-Tab back, twice. |
| `keyer-peer` | 565 | The WinKeyer emulator (`tools/winkey_peer`) over `--winkeyer-test-port`: the CW box says WK3 v31, F1 sends the CQ and the keyer is busy and then idle, WK after the emulator is stopped, and WK3 v31 again by itself when it is back. Empty number boxes give the keyer its own numbers back; a typed 0 is stored and sent, and emptied again it is neither. No serial port is opened and nothing is keyed. |
| `park-spot-map` | 500 | The same as `park-spot` on the band map, over another park the log knows, with no park, and in CQ WW. |
| `adif-florida`, `adif-rttyru` | 562 | ADIF imported and exported through the File menu: a DX station's prefix is no state, and the state or province of a contact counts and comes back. In the Florida log a county too. |
| `cty-newer` | | THE INTERNET: an old CTY.DAT, and the line that a newer one is there. Runs only when named; nothing is downloaded. |
| `edit-qso-571` | 580 | Edit QSO, the Exchange Received box, in a Field Day and a POTA log with imported and typed contacts: class first and section first, a section of three letters, a refused exchange (red reason by OCR, the message at Save, nothing changed, the entry window too) and then a good one, a state, a park with a state, a word taken out, contacts saved with nothing changed, and which boxes are gray. Then every whole ADIF record and QSO: line is the one from before with the correction in it. POTA has no Cabrillo layout, so its ADIF only. |
| `help-f1` | 568 | F1 held down in Preferences, the setup wizard, the radio, keyer, UDP destination and external logger windows and the help window itself, on a control with help and on one without: the WinKeyer emulator gets no character, TR4W makes no message, one help window opens, and Esc gives the keyboard back. Before and after, F1 in the call window does reach the emulator and the same check fails there. |
| `exchange-entry` | 474 | An exchange typed for each contest of `fixtures/exchange-entry.json`, whose expected values are the sponsor-sourced ones of `tr4w/test/export-test/cases.json`: the row, then the QSO: line, or the ADIF record for POTA; or the refusal. A new contest is one entry in that file. `test_exchange_data.py` shows that each wrong value fails. |
| `park-owner` | 512 | A station park as 5.1.25 saved it: Winter Field Day exports none of it; a POTA log's park changed for the next contacts; a POTA log as 5.1.25 left it. |
| `sp-enter-texas`, `sp-enter-arizona` | 558 | Search and pounce from outside the state: a contact; in Texas also a refused exchange that stays as typed and is corrected, a county line with one row for each county, and the next station. After each TR4W still answers, and what it keyed is read from tr4w.log. |
| `dx-party-texas`, `-california`, `-virginia` | 481 | We are in the state and work a German station: what is taken, what is refused. The last step: the log holds as sent what we sent (issue 557). |
| `initial-exchange` | 391 | INITIAL EXCHANGE SOURCE: the row, its list and tooltip, the DX prefix with CONTEST DEFAULT and NONE, NAME at once and after opening again, CUSTOM. |
| `save-bandmap` | 528 | A band map color typed, saved, and only then on the map, twice, with no spot coming in. |
| `catchup-disk` | 542 | The real tr4wserver on 127.0.0.1 and the log on the 96 MB test disk: a catch-up that is asked about, with no room for the backup, then for the contacts, and again with space. The other station is netprobe. |
| `multiop-auto`, `multiop-window` | 542 | The same with SERVER AUTO SYNCHRONIZE LOG ON CONNECT, and in Net > Synchronize with the server: no room for the backup (plain words, every column unchanged), then with space. |
| `vermont-in`, `vermont-out` | 269, 270, 271, 272, 317, 318 | The Vermont QSO Party inside and outside the state: counties, club stations, FT8 imported with its grid, RTTY beside FT8, the score after each, both exports; outside, a contact that is not in Vermont, and the message about last year's club list. |
| `rtty-ru`, `rtty-wrt` | 464 | The default RTTY messages through the simulated fldigi (`fake_fldigi.py`): CQ, running, search and pounce, and only letters RTTY has. |
| `rtty-air` | 464 | THE REAL fldigi on sound files: what TR4W sends is recorded and decoded by `rttywav`, and its made signal is decoded by fldigi and read in TR4W's Digital window. Runs only when named; needs `C:\TR4W-Test\tools\Fldigi-4.2.13` and `rttywav.exe` on the guest. |
| `pause` | 1 | Pause from a tool window lying over the main window: the main window is in front and the caret is in the field it left, call or exchange. |
| `header-presets` | 327, 462 | A Cabrillo default typed in Preferences reaches a new log, and a later change of it does not; a rotator preset's label without a value is refused, and with one its button shows it. |
| `radio-keys` | 599 | Ctrl-Alt-1 and Ctrl-Alt-2 open the editor on the radio that is Radio 1 and Radio 2 in the active profile; the right Alt key opens nothing; an empty Radio 2 shows the Radios page alone; from Preferences they work too, except over unsaved changes. |
| `restore` | 242 | New Contest > Restore...: the good backup is chosen and the damaged one listed; a picked log of another callsign is refused; the restored log opens with the backup's QSOs, the log it replaced is kept, and the automatic backup is renamed. |
| `adif-big` | 600 | 8,000 contacts from an ADIF file whose header ends inside a line: progress shows, Windows never calls TR4W "not responding", every zone arrives from CQZ; a file that is not ADIF gets a message that says so. |
| `contest-call` | 344 | Another callsign in New Contest than the station's: the contest's call is logged and exported, and the settings file keeps the station's. |
| `multiop-two` | 542 | Two TR4Ws, each in its own program folder, on one server: contacts both ways, one away and back, and one with a full disk while the other logs on. Every wire column of both logs is compared. |

`park-setup`, `park-values`, `park-owner` and `log-parks` need `C:\TR4W-Test\readiness\pota_parks.csv` on the guest, as `parks-*` do. Text without a window (the Station default column, the notes of New Contest) is read by OCR; colors are counted in pixels.

The `enter-k4-*` cases drive the K4 that `--k4-settings` names. With `fixtures/tr4w-k4sim.json` that is the simulated K4, started by the case itself, and its frames are in `k4sim-frames.jsonl`; the address comes from the run's settings and nowhere else.

Live-hardware and network phases (2026-11-12). bench_k4.py runs bench-k4-observe and bench-k4-cw against the CW Open seed log with a settings template that carries ONE radio and ONE profile copied from the operator library (built outside tr4w/target; never a secret). It asserts the K4 link-up, records the displayed and radio-reported state, and sends F1 only after the K4 itself reports TX test (the logged TS1 line) and the display reads CW; it never tunes or changes mode. bench-k4-cw ends with Tools > Reset Radio Ports, a TR4W-initiated rebuild that is not a link drop. Exit time is read from steps.jsonl (Yes click to process exit). bench_tailcat.py runs bench-tailcat-empty: Use Tailcat ticked with no stored address must give one warning and never touch SERVER ADDRESS (a TEST-NET-1 address in the fixture). These phases are outside run_suite.CASES; drive them through run_suite stage/install/prepare/run_case. bench_entry_errors.py also records the refusal notice control, its measured colours and the native cue banner of both entry fields (read through a buffer allocated inside the TR4W process).
