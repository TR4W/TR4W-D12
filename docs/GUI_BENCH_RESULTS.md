# Windows bench results — November 11–12, 2026

This is a scoped result record for [the UI bench plan](GUI_BENCH_TEST_PLAN.md), not acceptance of every item in BENCH_QUEUE. Python drove the real application on tr4w-gui-test; the linked screenshots were reviewed here. [Source item identities and exact original requirements](gui-test/bench-20261111/queue-items.json) preserve the seven relevant checkbox IDs and queue snapshot hash before annotations.

## Exact application tested

- Original executable: `C:\tr4w-d12\build-out\app-i386-win32\tr4w_fpc.exe`, selected by NY4I.
- Tested snapshot SHA256: `98db42069823905e263b1313d68dbb0d43d0e388ed685d77557082998ae3acb1`.
- Matching debug-link CRC: `51ADCB58`; debug SHA256: `5bc8496fe67d3e52d352363850e08dcca92e16e3ab1fcac081a82a17d3640a3b`.
- Build-time source revision: **unknown**, not inferred from the live checkout. Executable/symbol pair and runtime assets were copied and archived before execution.
- Windows GUI-TEST interactive desktop, 1280×800, 100%/96 DPI, English; Python 3.15.2 x86. No radio, keyer or external delivery definitions in this fixture.
- Fixture: `C:\TR4W-Test\bench-main-98db42069823\runs\bench-new-002`; three new test contacts entered with Ctrl+Enter. The application was closed through its normal confirmation.
- [Build evidence](gui-test/bench-20261111/build-evidence.json), [task result](gui-test/bench-20261111/result.json), [menu states](gui-test/bench-20261111/menus.json). Full flushed action journal and diagnostic artifacts: `build-out/bench-ui/results-98db-run002/bench-basic`.

An earlier label-only attempt used main-executable SHA256 `1ee7a69d9c09991ea4067a73832e906a5217283ec3ed3e2039a5f7f14d6b5927`. Main was updated during this work, so the completed batch used the newer snapshot above. No tests used the separate source-build trial. Future updates require a new snapshot/result; these results do not silently carry forward to a different executable.

## Results tied to the queue

| Queue heading / item | Status | Evidence and remaining scope |
| --- | --- | --- |
| CW OPEN COUNTS NO ZONES — No Zones row | **PARTIAL: Windows PASS** | [Empty totals](gui-test/bench-20261111/cwo-empty.png) and populated totals show QSOs and Calls, no Zones. Linux/gtk2 remains untested. |
| CW OPEN COUNTS NO ZONES — Two QSOs, the score | **PASS on Windows** | [Two contacts](gui-test/bench-20261111/cwo-two.png): K6RB and W7SP on 20 m CW, QSOs 2 / Calls 2 / 4 Pts. [Third contact](gui-test/bench-20261111/cwo-three.png): K6RB on 40 m CW, QSOs 3 / Calls 2 / 6 Pts. The 20/40 band headings and all three records are visible. This standalone behavior checkbox is checked in the worktree queue. |
| LICENCE-YEAR ROW IS LABELLED — European HF Championship | **PARTIAL: Windows label/input PASS** | [EUHFC setup](gui-test/bench-20261111/euhfc.png): MY LICENSE YEAR is readable, no MY ZONE, 64 entered. Saving/reopening that contest's year and Linux fit remain untested. |
| LICENCE-YEAR ROW IS LABELLED — KVP | **PARTIAL: Windows label/input PASS** | [KVP setup](gui-test/bench-20261111/kvp.png): MY LICENSE YEAR and 64, readable. The visible contest name is **KV PRVENSTVO ZRS**; searching the internal abbreviation KVP finds no result. Saved-year round trip and Linux remain untested. |
| LICENCE-YEAR ROW IS LABELLED — Another contest unchanged | **Windows PASS** | [NAQP CW](gui-test/bench-20261111/naqp.png): MY STATE and MY NAME, values FL and TOM. Other-platform behavior is not claimed. |
| CWT QTH-OR-MEMBER ROW — CWT row label | **PARTIAL: Windows label/input PASS** | [CWT setup](gui-test/bench-20261111/cwt.png): MY NAME and MY QTH OR MEMBER NO, readable at design size, TOM and 1234 entered. Saving/reopening MY STATE and Linux remain untested. |
| CWT QTH-OR-MEMBER ROW — Locust / NCCC unchanged | **PARTIAL: NCCC Windows PASS** | [NCCC](gui-test/bench-20261111/nccc.png) shows MY NAME / MY STATE. [Locust](gui-test/bench-20261111/locust-inactive.png) is explicitly inactive and displays no exchange inputs even with Show inactive contests checked. Its New Contest field comparison is not runnable as written; clarify whether a legacy log is intended. No application defect is inferred from an intentionally inactive entry. |
| CWT / ARRL Submit menu | **NOT RUN for the named contests** | Menu enumeration incidentally confirms Submit ARRL Log is disabled for CW Open. That does not close the CWT or ARRL contest items. No portal was opened. |
| Other UI batches, DPI, translations, Linux/macOS | **NOT RUN in this batch** | See the plan; the inventory's requirement signals are candidates, not passes. |

The CWO remaining-multipliers window, ADIF CQZ absence, existing-log rescore, invalid-entry notices and safe numbered-log dialog remain open. This batch does not establish them through inference from the correct score.

## Harness findings, kept separate from application defects

- Contest search uses visible names. The initial KVP abbreviation query found no result; the catalog supplied KV PRVENSTVO ZRS. Locust needs the inactive filter and still has no creation inputs. The catalog was read from the running list, not taken from source.
- The call and exchange inputs have the same left coordinate and different top coordinates. An initial driver sorted by left and reversed them. The screenshot exposed the mistake; entry now uses their observed vertical order and explicit focus. NAQP's state/name order differs from CWT's name/member order; its fixture values were corrected accordingly.
- The no-CW contact sequence is now shared with the existing practice-contact scenario. Actions and field-clear assertions passed before screenshot review. The final score and label verdicts above come from the reviewed images, not only from a successful task exit.
- No application access violation occurred in this batch. No hardware or external logger test was passed. No application-source changes were made.

## Queue synchronization

The initial triage read source SHA256 `be55e8fc19acaa74da54fffe9c8dae5a9c80915fb07f5e6b8c78a183c184f19d`. Main then gained the Preferences > Station information License year/CQ zone label item. That fresh main file was copied again before evidence annotations; it was not overwritten in the non-worktree checkout. The worktree queue adds scope-specific evidence and leaves untested requirements open. The other agent may merge these annotations with subsequent queue edits.

## Follow-up 2026-11-12

These additional Python-driven tests used the same pinned `98db42069823…` main executable and isolated settings, with no hardware connections or CW output. Reviewed screenshots and structured results are retained under [bench-20261112](gui-test/bench-20261112/). The worktree queue is updated; the non-worktree queue is untouched. Windows-only success does not close requirements that also demand Linux or other untested routes.

| Check | Result and evidence |
| --- | --- |
| Preferences search and focus | PASS for QTC MINUTES, CATEGORY-POWER, SPRINT QSY RULE and CALL HISTORY FILENAME. Actual visible search hits opened the corresponding leaves and focused their controls. [Observations](gui-test/bench-20261112/contest-save/search-results.json). Help/deep-link routes remain open. |
| Three contest leaves: Cancel, Save, restart | PASS. QTC MINUTES, CATEGORY-POWER and SPRINT QSY RULE cancel without change; Save persists TRUE / LOW / TRUE under their original SQLite command names. Restart restores the saved controls; original values then restored. [Saved rows](gui-test/bench-20261112/contest-save/stored-config.json), [restart result](gui-test/bench-20261112/contest-reopen/result.json). |
| Three station pages: Cancel and Save | PASS for unchanged Cancel and typed JSON persistence: DE ENABLE, SCP MINIMUM LETTERS and RADIUS OF EARTH. DE and SCP reload correctly; Radius does not. [Saved settings](gui-test/bench-20261112/station-save/stored-settings.json). Original fixture settings restored and verified in [cleanup result](gui-test/bench-20261112/station-restored/result.json). |
| Radius Of Earth last row and reload | Layout PASS: last on Advanced. Reload FAIL: saved 6371.0 is blank after restarting. [Screenshot](gui-test/bench-20261112/station-reopen/radius-of-earth.png), [issue #295](https://github.com/TR4W/TR4W-D12/issues/295). Current-source diagnosis: shared typed-settings getter lacks the float case supported by its setter; no application source changed. |
| Preferences placement errors | PASS: inspected runtime log contains no `editor(s) in Preferences` Error or `placement ... refused` line. Full runtime logs remain in `build-out/bench-ui/prefs-radius6371/bench-prefs-station-verify`. |
| Taken log: Create new | PASS: default Enter creates empty numbered 2.db and 3.db, serial 1. Original three-contact database hash unchanged after both creations. [Result](gui-test/bench-20261112/log-names/naming-result.json), [numbered log](gui-test/bench-20261112/log-names/numbered-3.png). |
| Taken log: Open existing | PASS: original three contacts / 6 points open, no additional file created. [Screenshot](gui-test/bench-20261112/log-names/opened-original.png). |
| Taken log: Cancel | PASS for Escape, Cancel button and physical title-bar X: form values retained and no file created. Choosing CWT afterward succeeds. [Physical X result](gui-test/bench-20261112/log-close/result.json), [retained form](gui-test/bench-20261112/log-names/cancel-retained.png). In-session File > Open Log routes remain untested. |
| CWT member field and ARRL menu | Windows PASS: creation saves member number 1234 as MY STATE; Submit to ARRL is disabled. [CWT screenshot](gui-test/bench-20261112/log-names/cwt-after-cancel.png), [structured assertions](gui-test/bench-20261112/log-names/naming-result.json). Other platforms and enabled ARRL-contest routes remain open. |
| CW Open missing serial/name | Behavior PASS with Ctrl+Enter: exact notices, no contact logged, focus retained. [Serial missing](gui-test/bench-20261112/exchanges/missing-serial.png), [name missing](gui-test/bench-20261112/exchanges/missing-name.png). Visual mismatch: notices are black, whereas queue specifies red; [issue #296](https://github.com/TR4W/TR4W-D12/issues/296) asks to resolve UI versus requirement. |
| CW Open corrected and empty exchange | PASS: correcting to 234 WOODY logs exactly one contact and clears the notice; empty Ctrl+Enter leaves count at one and fields empty. [Corrected](gui-test/bench-20261112/exchanges/valid-after-errors.png), [empty](gui-test/bench-20261112/exchanges/empty-enter.png), [counts/focus](gui-test/bench-20261112/exchanges/entry-result.json). Empty submission's silent behavior is confirmed as the queue's known gap, not fixed. |

External Software overview: Tab reaches all four buttons and all four mouse clicks open the corresponding leaf. Enter fails on all four, even with a five-second transition wait: [issue #297](https://github.com/TR4W/TR4W-D12/issues/297), [per-button results](gui-test/bench-20261112/overview/overview-result.json). Returning to the overview does not duplicate buttons. The Operating-page script selected DX Cluster instead; screenshot review rejected that assertion, so Operating remains untested. The parent checkbox remains open.

Harness corrections were validated separately: search needs selection of its visible popup hit; numeric-looking settings can be checkboxes or combos; the collision fixture must use the guest's current local date (a first attempt crossed midnight). These are not application defects. UI transition waits are required after rebuilding Preferences pages. Nine portable harness tests pass; these validate evidence guards and queue indexing, not application behavior.

After this batch, the live main executable changed to SHA256 A6285C3F56DC46C23E01C355061DD3AEAC7E27D4917F481178F2A2E82A5FE315. The results above apply to the archived 98db snapshot only; the newer executable requires a fresh paired snapshot and test run.


## Current main repeat: e1e4f880d914

Resumed on the freshly copied main executable, SHA256 e1e4f880d91449f932ba7869985c17e07fe3c3071a9036cec1baa684a0853237, matching symbols CRC 4F73F3E0. The External Software overview repeat confirms all four Tab targets and all four mouse navigations; Enter still fails on all four after five-second waits. Issue #297 remains reproducible. No application crash occurred; the owned application closed normally. [Per-button result](gui-test/bench-20261112/current-overview-e1e4/overview-result.json), [focused button after Enter](gui-test/bench-20261112/current-overview-e1e4/wsjt-x-enter.png). Operating-page behavior remains untested.


## Licence-year creation and reopen: e1e4 build

Both European HF Championship and KV PRVENSTVO ZRS were created with year 64, closed normally, and reopened. Their closed-log config MY ZONE is 64, but the focused Preferences License year field displays 8, the station CQ zone. This is a failed round trip, recorded as [issue #300](https://github.com/TR4W/TR4W-D12/issues/300); transmitted exchange behavior is not established. [KVP saved row](gui-test/bench-20261112/bench-year-kvp/saved-year.json), [reopened control](gui-test/bench-20261112/bench-year-kvp/reopened-year.json), [screen](gui-test/bench-20261112/bench-year-kvp/my-zone.png). Each creation used a fresh settings/log fixture and the exact e1e4f880d914 snapshot above.


## Preferences persistence repeat: e1e4 build

All three contest leaves passed Cancel, Save, restart and restoration on the current pinned build. Station Cancel and JSON persistence passed; DE ENABLE and SCP MINIMUM LETTERS reloaded correctly, while RADIUS OF EARTH was blank rather than saved 6371, reproducing #295. Cleanup restored the baseline and verified the JSON. [Contest restart](gui-test/bench-20261112/current-preferences-e1e4/bench-prefs-verify/result.json), [station failure](gui-test/bench-20261112/current-preferences-e1e4/bench-prefs-station-verify/result.json), [verified cleanup](gui-test/bench-20261112/current-preferences-e1e4/bench-prefs-station-restore/stored-settings.json). Full journals/logs remain in build-out/bench-ui/current-preferences.


## QSO-party forms: e1e4 build

Python drove the actual New Contest controls in fresh isolated fixtures; no hardware connected. The accepted final runs use the pinned e1e4f880d914 main snapshot. [Florida/7QP result](gui-test/bench-20261112/county-florida/county-result.json), [Texas result](gui-test/bench-20261112/county-texas/county-result.json).

- Florida out of state PASS: GA, DX and ON enable OK; XX is rejected with its invalid-state notice; ALC and FL require the in-state checkbox. Screenshots were reviewed for the actual notices and enabled state.
- Florida in state PARTIAL PASS: blank county disables OK; a physical click on ALC enables it; created log stores MY STATE=ALC and title says in state. Sent exchange remains untested. [Selected county](gui-test/bench-20261112/county-florida/florida-alc-selected.png), [created session](gui-test/bench-20261112/county-florida/florida-created.png).
- Colorado name retention PASS: TOM survives ticking and unticking the county checkbox. [Retained name](gui-test/bench-20261112/county-florida/colorado-name-retained.png).
- Texas named county PASS: 254 entries include ANDE - Anderson. A physical click selects it; after creation and normal exit, MY STATE is ANDE alone. [Selection](gui-test/bench-20261112/county-texas/texas-county-selected.png). Full list scrolling and another language remain open under the separate layout item.
- 7QP PASS: checkbox says I am in 7th area; AZ is refused with the tick-box notice, CA accepted, and county list includes AZAPH. [AZ](gui-test/bench-20261112/county-florida/7qp-AZ.png), [CA](gui-test/bench-20261112/county-florida/7qp-CA.png).
- British Columbia, Ontario, Quebec and combined IN7QPNE have no in-state checkbox and retain free-entry rows. Ontario's multiline instruction clips at the top: [issue #301](https://github.com/TR4W/TR4W-D12/issues/301), [screen](gui-test/bench-20261112/county-florida/ontario-unchanged.png). Presentation item stays open.

Harness findings: ComboBox.texts includes the displayed value before the item list, so using it as a list index selected BAK instead of ALC. The script now uses item_texts and asserts the displayed code before creation. A checkbox also raced with rebuilding the selected contest form; the script now waits for the expected area caption and verifies the checked state. These were test-driver defects; no application issue was filed for them. Earlier failed evidence remains in build-out/bench-ui/county and county-corrected, separate from the accepted final runs. Nine portable harness tests pass.


## Open Log cancellation: e1e4 build

File > Open Log opens the expected switch dialog with existing-log grid, Browse and New Contest area. Last Contest is hidden. Cancel and physical title-bar X both return to the same process/session; log lines confirm the hidden-last-contest decision and both cancellations. [Dialog](gui-test/bench-20261112/switch-cancel/cancel-dialog.png), [outcomes](gui-test/bench-20261112/switch-cancel/switch-cancel-result.json). Full runtime log is in build-out/bench-ui/switch-cancel-exact/bench-switch-cancel. Restarting into a different log and hardware reconnection are not accepted by this cancellation test.


## Already-open name: e1e4 build

File > Open Log > New Contest with the current CW Open name shows only Create new log and Cancel. Wording explicitly identifies the log already open; Cancel returns the unchanged inputs and preserves the original session. [Question](gui-test/bench-20261112/switch-taken/already-open-question.png), [result](gui-test/bench-20261112/switch-taken/switch-cancel-result.json). Gtk2, Escape on this particular question and actually creating/restarting into the numbered log remain open.


The latest main BENCH_QUEUE was merged into the annotated worktree queue using the previous refreshed snapshot as the common base. It merged without conflicts; source SHA256 daa2030668caef0477aecc1ec4fc5d7d3089b8023970f446474d979d7aedd37a. New export/year checks remain pending; previous evidence annotations were preserved.


## Preferences focus audit: e1e4 build

Python completed actual Tab and Shift+Tab focus walks on 47 Preferences pages. Every cycle completed before the cap, reverse order exactly matched forward order, and no focused stop was hidden or disabled. [Full focus records](gui-test/bench-20261112/tab-audit-e1e4/preferences-audit.json), [task result](gui-test/bench-20261112/tab-audit-e1e4/result.json). This is mechanical coverage, not full semantic acceptance of every page or proof of hover-tooltip coverage.

Reviewed specific sequences:

- Station goes down the left column, then the right, then Main Callsign and footer. [Station](gui-test/bench-20261112/tab-audit-e1e4/preferences-1.png). NY4I's choice between column and row order remains pending.
- Appearance traverses Font, Size, Bold, Language, four window/grid checkboxes, Row Count, Window Size, then footer. The Layout block follows Draw gridlines as specified. [Appearance](gui-test/bench-20261112/tab-audit-e1e4/preferences-7.png).
- Operating has its own page, no overview navigation buttons or removed Stop sending checkbox, a two-line introduction, and seven checkboxes in downward order. [Operating](gui-test/bench-20261112/tab-audit-e1e4/preferences-21.png). This replaces the earlier rejected Operating assertion.
- Each cycle includes the search field immediately before the navigation tree; from there Tab enters the page, then the enabled footer buttons. Shift+Tab reverses the sequence. Disabled Save is correctly skipped in this unchanged fixture; its current caption replaces the queue's old Apply wording.

Screenshot review also found a clipped long label in Band Map > Window and tuning: [issue #304](https://github.com/TR4W/TR4W-D12/issues/304), [screen](gui-test/bench-20261112/tab-audit-e1e4/preferences-38.png). Selected reviewed pages additionally include DX Cluster, SCP, Logging, Backup and Band Map. Remaining page images are preserved for semantic review; empty UIA HelpText is not classified as a missing tooltip.


## CW Open exports and remaining multipliers: e1e4 build

File > Export > ADIF generated three records with no received CQZ tag. MY_CQ_ZONE/MY_ITU_ZONE are still present as station metadata. [Actual ADIF](gui-test/bench-20261112/cwopen-adif/cwopen.adi), [result](gui-test/bench-20261112/cwopen-adif/result.json).

Cabrillo generated three QSO lines sending 1 TOM, 2 TOM and 3 TOM. The station summary was confirmed locally; after closing the generated-file viewer, the Super Check Partial upload question was explicitly answered No. [Actual Cabrillo](gui-test/bench-20261112/cwopen-cabrillo/cwopen.cbr), [result including upload declined](gui-test/bench-20261112/cwopen-cabrillo/result.json). No sponsor or external upload was performed.

Windows > Mults is a submenu. Selecting its Default entry opens a window titled Default containing K6RB and W7SP, with no zone list. [Reviewed capture](gui-test/bench-20261112/cwopen-multipliers/remaining-multipliers.png), [actual submenu](gui-test/bench-20261112/cwopen-multipliers/multiplier-menu.json). The early menu driver selected the submenu heading without its Default command and then searched for a window containing Mult in its title; both assumptions were corrected from the actual menu and window inventory. No application issue was filed for those driver mistakes.

The ADIF command opens an internal text viewer rather than a save dialog. Cabrillo opens the summary, then its internal viewer, then asks about uploading after that viewer closes. Earlier unclassified prompts stopped the owned process without accepting an upload. Final runs closed normally and preserved the generated files as evidence.


## License-year exports and Preferences edit: e1e4 build

Fresh SQLite-backed copies of the EUHFC and KVP logs created with year 64 each received one W7SP / 599 85 test contact through normal fields using Ctrl+Enter, without CW or hardware. Both exported STX_STRING=599 64 in ADIF and sent 599 64 in Cabrillo. ITU station metadata remains 8 in ADIF. MY_CQ_ZONE is absent in these fixtures; full captured-zone metadata acceptance remains open. The Edit QSO view shows our-station CQ zone 64 and ITU zone 8; that is an observation, not a source-level explanation for the missing ADIF tag.

- EUHFC: [ADIF](gui-test/bench-20261112/year-euhfc/bench-export-year-adif/year.adi), [Cabrillo](gui-test/bench-20261112/year-euhfc/bench-export-year-cabrillo/year.cbr).
- KVP: [ADIF](gui-test/bench-20261112/year-kvp/bench-export-year-adif/year.adi), [Cabrillo](gui-test/bench-20261112/year-kvp/bench-export-year-cabrillo/year.cbr).

Separate disposable copies test Preferences editing. Search MY ZONE opens the visibly labelled License year control showing 8. Entering 05 and choosing Save and close leaves the log's MY ZONE command at 64. Subsequent ADIF still sends 599 64 in both contests. This is a verified failure of the requested edit/export behavior; [#300 was updated](https://github.com/TR4W/TR4W-D12/issues/300#issuecomment-6817167958).

- EUHFC: [before/after configuration](gui-test/bench-20261112/year-change-euhfc/year-change.json), [05 entered](gui-test/bench-20261112/year-change-euhfc/license-year-05-entered.png), [actual export](gui-test/bench-20261112/year-change-euhfc/year.adi).
- KVP: [before/after configuration](gui-test/bench-20261112/year-change-kvp/year-change.json), [actual export](gui-test/bench-20261112/year-change-kvp/year.adi).

Successful export runs closed the application normally and explicitly declined the optional external upload. The deliberately failing 05 checks preserved the generated evidence and stopped only their owned process; their fixture copies are disposable, separate from baseline test logs and operator data. No application source changed.


## Captured ITU-zone edits: e1e4 build

The contact editor was opened by a physical double-click on the single test record. Changing its bottom-right, visibly labelled ITU zone field from 8 to 42 and cancelling/answering No preserved 8 on reopen. Repeating the edit, Save/answering Yes, then reopening preserved 42. Both the EUHFC and IARU cases passed this actual edit/reopen sequence. [EUHFC assertions](gui-test/bench-20261112/year-itu42/adif/itu-edit-result.json), [IARU assertions](gui-test/bench-20261112/iaru-itu42/adif/itu-edit-result.json).

- EUHFC after ITU=42: [ADIF](gui-test/bench-20261112/year-itu42/adif/year.adi) retains MY_ITU_ZONE=42 and sends STX_STRING=599 64; [Cabrillo](gui-test/bench-20261112/year-itu42/cabrillo/year.cbr) still sends 599 64. [Reopened editor](gui-test/bench-20261112/year-itu42/adif/itu-after-save.png).
- IARU after ITU=42: [ADIF](gui-test/bench-20261112/iaru-itu42/adif/zone.adi) retains MY_CQ_ZONE=5 and MY_ITU_ZONE=42 and sends STX_STRING=599 42; [Cabrillo](gui-test/bench-20261112/iaru-itu42/cabrillo/zone.cbr) also sends 599 42. Thus the real-zone contest still follows the per-contact captured-zone edit.

The new IARU fixture is a regular station with its HQ/member checkbox unticked; its actual New Contest form has no exchange input, so no license-year input was assumed. On contact entry the program suggested an exchange; the driver was corrected to replace that suggestion when supplying a complete exchange rather than append another exchange to it. No application defect was filed for this setup correction.

The EUHFC editor also displays CQ zone 64, while the same W1AW station in IARU captures CQ zone 5. EUHFC ADIF omits MY_CQ_ZONE. This observed metadata discrepancy is [issue #305](https://github.com/TR4W/TR4W-D12/issues/305), separate from #300's Preferences editing failure. The complete ADIF captured-CQ requirement remains open.

Both failed Preferences-05 fixture databases were reread after their application processes had stopped: [closed database results](gui-test/bench-20261112/closed-year-configs.json) confirm MY ZONE stayed 64 in EUHFC and KVP.

Export evidence now records file modification timestamps and SHA256 and refuses a file that the tested export command did not rewrite. This guard was exercised in the IARU runs. Two portable regression checks reject stale exports without replacing evidence and preserve rewritten output with the correct digest; the portable suite now has 11 passing checks. These guards do not substitute for the GUI/file-content results above.


## Fresh CW Open replay after exchange-driver correction

A new cwopen-replay-001 fixture repeated New Contest labels, then entered three contacts with the shared driver replacing any suggested exchange. Reviewed screenshots again show 2 QSOs / 2 Calls / 4 points and then 3 QSOs / 2 Calls / 6 points. [Two contacts](gui-test/bench-20261112/cwopen-current-replay/bench-basic/cwo-two.png), [three contacts](gui-test/bench-20261112/cwopen-current-replay/bench-basic/cwo-three.png). The fresh log also passed [ADIF export](gui-test/bench-20261112/cwopen-current-replay/bench-export-discover/cwopen.adi) and [Cabrillo export](gui-test/bench-20261112/cwopen-current-replay/bench-export-cabrillo/cwopen.cbr), including rewritten-file timestamp/digest guards and explicit No to the upload question. The application closed normally after each phase. These results supersede the older fixture raw-exchange artifact that appended a suggestion to the third contact.

Application source was consulted only to understand the multiplier menu routing and the configured editor confirmation while diagnosing driver failures. Acceptance above is based on the real UI, reopen checks, stored configuration and generated files. No application source changed. Eleven portable harness checks pass; full hover-tooltip coverage and semantic review of the remaining Preferences pages are still pending.


## New main build: 4d244c6f3d26

Main changed during final validation. A new immutable executable/symbol snapshot was staged: SHA256 4d244c6f3d26f682f250e8a7cc00b84afbddf86630f9caaf03776ab44bfeaffa, debug CRC F964CC0E, VM root C:/TR4W-Test/bench-main-4d244c6f3d26. Build-time source revision is unknown. Only the EUHFC creation/reopen probe was rerun: MY ZONE saves 64, but the Preferences License year control still reopens at 8. [Saved value](gui-test/bench-20261112/year-roundtrip-4d24/saved-year.json), [reopened control](gui-test/bench-20261112/year-roundtrip-4d24/reopened-year.json), [result](gui-test/bench-20261112/year-roundtrip-4d24/result.json). Issue #300 was updated. All broader export, contact-edit and IARU passes above remain scoped to e1e4; they have not silently carried forward to this build.


## First x64 attempt, 2026-11-12: BLOCKED by the guest Python, no verdict

Build under test: `build-out\app-x86_64-win64\tr4w_fpc.exe` from main `87cd9ff9`, copied before staging; SHA256 `e5fcd70dddba696760c6e0f22c2ad6dfb26b488fcf229db0b21e7a1ead60a214`, staged to `C:\TR4W-Test\bench-main-e5fcd70dddba`. Portable harness tests: 11 passed. VM preflight: GUI-TEST console session 1 active, 1280x800, 96 DPI, no TR4W process, no scenario task.

`run_suite.py --case import` never reached the application. The seed worker (`pythonw.exe` from `C:\TR4W-Test\.venv`, started 19:19:54 guest time) stayed alive with no artifacts directory, no TR4W process, and `readiness\scenario-runner.log` not even reopened. Cause, read from the guest: the x64 venv's `pyvenv.cfg` has `home = C:\Users\toms\AppData\Local\Programs\Python\Python315`, and that folder's ACL grants only SYSTEM, Administrators and toms. The interactive worker runs as gui-test, so the venv launcher cannot reach its base interpreter. This is the failure the README already describes for a venv built from a private profile; the x86 venv works because its base is the shared `C:\TR4W-Test\runtimes\python315-x86`. No shared x64 runtime exists under `runtimes`. The x86 venv cannot be substituted: `evidence.require_matching_bitness` refuses it against an x64 exe, as it should.

Required before any x64 GUI verdict: a shared x64 Python 3.15.2 runtime gui-test can execute (for example `C:\TR4W-Test\runtimes\python315-x64`), `.venv` recreated from it with pywinauto 0.6.9, Pillow, pywin32 and comtypes, and the `import` case run alone first. Consequently every suite case, every fix verification (#295, #297, #300, #301, #304, #305, #306) and every BENCH_QUEUE item for this build is **NOT RUN**. Host evidence: `build-out/gui-regression/20261113T001934-27bf77` (its `summary.json` still says RUNNING because the host runner was killed by a tool timeout, not by a verdict). The hung worker and the registered `TR4W-GuiScenario` task were left on the guest; the next `vm_run.py` will refuse to start ("Scenario task already exists") until they are removed.


## Second x64 attempt, 2026-11-12 21:13 EST: BLOCKED again by the guest Python, no verdict

**Superseded the same evening:** the working environment was a separate `C:\TR4W-Test\.venv-x64`, which already existed, not a repaired `.venv`. No administrator action was needed; see "First x64 results" below.

Build under test: `build-out\app-x86_64-win64\tr4w_fpc.exe` (built 19:44, after 7f231e18 and 2c755fa6), SHA256 `af52e1445acb4cc8b6bd1c096f67de1aa763f48c19c8d5615484eb6fe555e266`, debug CRC `99C94B0C`, staged to `C:\TR4W-Test\bench-main-af52e1445acb`. Portable harness tests: 11 passed. Preflight: the stale `TR4W-GuiScenario` task had been removed by the user; no TR4W or Python process on the guest.

`run_suite.py --case import` exited 2: the seed worker returned task result 103 with no artifacts, the same signature as the first attempt. Read from the guest afterwards: `C:\TR4W-Test\runtimes` holds only `python315-x86`; `C:\TR4W-Test\.venv` was last written 2026-11-10 and its `pyvenv.cfg` still has `home = C:\Users\toms\AppData\Local\Programs\Python\Python315`, whose ACL still grants only SYSTEM, Administrators and toms. The shared x64 runtime and rebuilt venv described as done are not present. Installing them needs administrator rights and was not attempted.

Every suite case, the fix verifications (#280, #295, #297, #301, #304, #306) and the BENCH_QUEUE items for this build are **NOT RUN**. Host evidence: `build-out/gui-regression/20261113T021319-3ef71f` (`summary.json` status ERROR, `seed/runner.log`). The harness removed its task; the guest was left with no scenario task and no test process.


## First x64 results, 2026-11-12 21:23-21:45 EST: af52e1445acb

The guest Python was repaired as `C:\TR4W-Test\.venv-x64` (GUI-TEST's own Python 3.15.2 x64; proof `C:\TR4W-Test\readiness\gui-python-preflight.json`), and `stage_main_build.GUEST_PYTHON` now names it. Every run below drove x64 exe `build-out\app-x86_64-win64\tr4w_fpc.exe`, SHA256 `af52e1445acb4cc8b6bd1c096f67de1aa763f48c19c8d5615484eb6fe555e266`, debug CRC `99C94B0C`, VM root `C:\TR4W-Test\bench-main-af52e1445acb`. It was built at 19:44, after 7f231e18 and 2c755fa6; the working tree held other uncommitted source changes, so the build-time source revision is **unknown**. Windows 1280x800, 96 DPI, fresh disposable fixtures, no radio, keyer, cluster or external delivery. Portable harness tests: 11 passed after the driver edits below.

| Case / item | Result | Evidence under `build-out/gui-regression/` |
| --- | --- | --- |
| import alone (harness proof) | PASS (seed PASS) | `20261113T022346-7e86bc` |
| Full suite: seed, hints, focus, online, loggers, radio, locked, import, messages | PASS (9) | `20261113T022504-c9da52` |
| search | FAIL, **driver error, not an app result**: K3GUI was logged on 20 m (`Band = 20` in tr4w.log), not the intended 10 m. This is the known 40 m-start assumption; the driver is not fixed yet | `20261113T022504-c9da52/search` |
| #306 switch: Open Log refuses a text file named .db | **PASS** after a driver correction. The app logs `[OpenLog] ... not-a-log.db is not a contest TR4W can open -- not switching`, closes the dialog, shows "Not a TR4W contest log, so it was not opened: ..." on the status line, keeps the same PID and the three contacts/6 points. The numbered-new-log/back round trip passes. In the full suite the old driver timed out waiting for the dialog to stay open (ERROR, not FAIL) | `20261113T023624-d9c56d/switch` (`invalid-file-refused.png`, `invalid-file-refusal.json`) |
| #297 Enter on a focused overview button | **PASS**: Enter and click both navigate for WSJT-X, External Logger, DXLab and MMTTY; Tab reaches all four; no duplicate buttons | `20261113T023739-x2ce34/overview` |
| #301 Ontario QSO Party notice | **PASS** (reviewed screenshot): the four-line notice is fully visible, its box has grown and MY STATE sits below it. The rest of the county case also passes | `20261113T023739-x2ce34/county/bench-county-check/ontario-unchanged.png` |
| #304 long Preferences captions | **PASS** (reviewed screenshot): Band Map > Window and tuning wraps "Color of the M on a spot whose multiplier wants a backup" onto two lines and its row grows. Nothing is clipped on the Network page | `20261113T022504-c9da52/focus/bench-prefs-focus/preferences-38.png`, `preferences-6.png` |
| #295 Radius Of Earth reads back | **PASS**: 6371 saved, read back as 6371 after restart; Cancel restores; baseline restored. Driver correction: an unsaved key is absent from the fresh `tr4w.json` | `20261113T024045-xbf9a4/station-verify` |
| #280 Grid square tooltip | **PASS**: searching MY GRID lands on Grid square (FN31). A HintWindow shows "Values: Four- or six-character grid identifier. ..." inside the screen, wrapped at 70 columns or fewer, and it dismisses. This was added to the hints case | `20261113T022504-c9da52/hints/bench-prefs-hints/hint-observations.json` |
| EUHFC / KVP licence year (issue 298) | **PASS** for storage: New Contest row reads MY LICENSE YEAR, `64` is stored as contest-scoped `MY LICENSE YEAR` and survives a reopen, `MY ZONE` stays the station's 8. Preferences search lands on the License year box, which shows the station default (empty), as the queue says. The CQ zone box keeps its label in EUHFC | `20261113T023739-x2ce34/year-euhfc`, `year-kvp` |

BENCH_QUEUE items established on Windows x64 by the runs above (NY4I ticks; none were ticked here):

- 2026-11-12 "Enter on an empty exchange": **Preferences > Station Grid square tooltip** PASS; **Preferences > Web Server** reads "There are no settings on this page yet." PASS (`focus/.../preferences-12.png`). The two Enter-on-empty-exchange items are NOT RUN; the harness logs with Ctrl+Enter to avoid CW.
- 2026-11-12 "MY LICENSE YEAR": the Station page has a License year box under Park in the Contest exchange column (`focus/.../preferences-1.png`, CW Open log). The CQ zone label is unchanged in EUHFC; CQ WW was not opened. The EUHFC/KVP New Contest row reads MY LICENSE YEAR. The sent `85` in the default CQ message, Cabrillo and ADIF is NOT RUN, and so are the pre-298 log migration and the empty-year startup warning.
- 2026-11-12 "64-bit build": it starts and opens a log with no error box; Preferences walks all 47 pages forward and back, and a change survives a restart (station pair above). Each is a Windows PASS. ADIF re-export (import case) passes; Cabrillo, QSO edit/delete, radios, CW, cluster, WSJT-X, external loggers, multi-op, SO2R and the installer are not covered.

Driver corrections made in this session (harness defects, not application defects): `bench_switch.py` compares the seed log name against the UTC date (issue 284 names new logs by UTC) and accepts the 306 refusal path where the dialog closes; `bench_years.py` asserts `MY LICENSE YEAR` (issue 298) instead of the year under `MY ZONE`; `bench_remaining.inspect_hints` adds MY GRID and matches help text with line breaks folded; `bench_preferences.station_values` reads an absent key as None. No application source changed. The guest was left with no scenario task and no test process.


### Follow-up runs on the same exe (af52e1445acb), 21:46-21:50 EST

All five earlier evidence directories and the two below record the same SHA256 `af52e144...`. The non-suite phases (`overview`, `station-save`/`-verify`, `county`, `year-*`, `captions`, `prompts`, `export-*`) were run through `run_suite`'s own `stage`/`install`/`prepare`/`run_case` helpers, with `CASES` extended by those phase names. Each step got a fresh disposable fixture; the station pair and each year-then-export chain share one. The full suite (`20261113T022504-c9da52`) exited **2**: switch ERROR (driver) and search FAIL (driver). Switch passed only on a rerun with the corrected driver (`20261113T023624-d9c56d`).

| Item | Result | Evidence under `build-out/gui-regression/` |
| --- | --- | --- |
| #305 / 298 ADIF and Cabrillo, EUHFC and KVP | **PASS**: ADIF `STX_STRING` `599 64`, `SRX_STRING` `599 85`, `MY_CQ_ZONE` `5` (W1AW's CQ zone, not the year), `MY_ITU_ZONE` 8. Cabrillo sends `599 64` and receives `599 85`. The export driver now asserts `MY_CQ_ZONE` is present and differs from the year | `20261113T024626-x7b241/export-*` (EUHFC), `20261113T024847-xfe20b/export-*` (KVP) |
| 287 Jock White branch row | **PASS on Windows**: the row reads MY BRANCH NUMBER (reviewed `jockwhite.png`); `27` is stored as contest `MY ZONE` 27. Linux not run | `20261113T024626-x7b241/prompts/bench-prompts-check` |
| 290 NCCC / CWT prompts | **PASS on Windows** (reviewed screenshots): NCCC Sprint reads "Enter your name and QTH (US state, Canadian Province or DX country):" with no member number, beside MY STATE; CWT keeps "... or member number:" beside MY QTH OR MEMBER NO. UIA did not expose the prompt text, so the wording was judged from the images | same, `nccc.png`, `cwt.png` |
| 290 Locust | **NOT RUNNABLE as written**: with Show inactive contests ticked, "Locust QSO Party (inactive)" shows an empty prompt box and no rows (as on 2026-11-11) | same, `locust.png` |
| 284 new log named by UTC date | **PASS on Windows**: every seed log created after 19:00 EST on 2026-11-12 is named `CWOPEN 2026-11-13 W1AW.db` (for example `20261113T022504-c9da52/switch`, created 21:32 EST), the UTC date | the suite run directories |
| 282 RSGB IOTA / UK-EI parser | NOT RUN: `logstuff.pas` changed at 21:43, after this exe was built (19:44) | n/a |
| #304 Network page caption | **NOT VERIFIED**: searching NETWORK HTTP TRANSPORT and ALLOW AUTO UPDATE focused the controls (screen y 747 and 687), but the page did not scroll, so neither row is in the capture. Whether search should scroll its target into view is an open question, not a filed defect | `20261113T024626-x7b241/captions` |

Two more driver corrections: `bench_switch.py` accepts either the visible status-line refusal or the logged refusal and records both (both were seen); a new `bench-prompts-check` phase was added to `bench_years.py`, and a `bench-prefs-captions` capture phase to `bench_preferences.py`.


## 2026-11-12 22:37-22:53 EST: issue 296 facts, live K4, Tailcat (x64 b05fb564f88e)

Every run below drove `build-out\app-x86_64-win64\tr4w_fpc.exe`, SHA256 `b05fb564f88e7c79260b371ab5b16f9b0db0ba36479e36acd7b4390a89413976`, debug CRC `B1C0F021`, VM root `C:\TR4W-Test\bench-main-b05fb564f88e`, guest Python `.venv-x64`. The caller said it was rebuilt from commit `1adebc17`; the harness cannot verify that, and the working tree held other agents' uncommitted source edits at the time. Windows 1280x800, 96 DPI, English. Each run used a fresh fixture. Phases outside `run_suite.CASES` were run through `run_suite`'s own `stage`/`install`/`prepare`/`run_case`. Portable harness tests: 11 passed. Before and after: no test TR4W process on the guest and no `TR4W-GuiScenario` task.

### Issue 296: what the CW Open refusal notice shows (facts only, no fix decided)

`bench-entry-errors` PASS (`20261113T033751-d2d764/entry`). It now also records the notice's control and colours, the native placeholder of both entry fields, a hover over the exchange field, and the visible texts. Evidence: [issue296-b05f](gui-test/bench-20261112/issue296-b05f/).

- **Text.** `W7SP`, then exchange `WOODY` with Ctrl+Enter: **No QSO number found!!**. Exchange `234`: **No name found!!**. Nothing is logged, the call stays W7SP and focus stays in the exchange field. `234 WOODY` logs one contact (QsR 234, Name WOODY).
- **Where.** The notice is the full-width status line under the entry fields (the `pnlQuickCommand` panel, screen rect 257,480-1039,497). It is the line every QuickDisplay notice uses; before the refusal it held "Newer CTY.DAT available ... Press Alt-O to download." It names no field. The input it refuses is the lower entry field, the received exchange. "QSO number" is the serial the other station sends, shown in the log grid's **QsR** column; the name goes to the **Name** column.
- **Colour, measured.** Bold, centred, black. In the crop of the notice control, background RGB is 240,240,240. Text pixels are 0,0,0, plus ClearType fringe colours 0,0,96 / 96,0,0 / 240,171,96. The 160,160,160 pixels are probably the panel bevel. Both notices are the same. Nothing red. This is the DEFAULT-colour result, because the fixture has no `colors` section. NY4I's own `tr4w.json` sets `QUICK COMMAND` (the panel that shows the notice) to `BLACK` on `BTNFACE`, so his scheme draws it black too. The "red" in the bench item does not come from either. [Screen](gui-test/bench-20261112/issue296-b05f/missing-serial.png), [crop](gui-test/bench-20261112/issue296-b05f/missing-serial-notice-0.png), [numbers](gui-test/bench-20261112/issue296-b05f/notice-observations.json).
- **Expected format in the UI.** None is shown. After the callsign step no visible text in the main window describes the exchange; the full list is in `visible_texts_after_call`. The only UI hint at its parts is the grid header (QsR, Name). The New Contest MY NAME row describes what you SEND, not this field.
- **Gray suggestion today.** None. `EM_GETCUEBANNER` (read through a buffer allocated inside the TR4W process) returns TRUE with an empty string for both the call and the exchange Edit. The [awaiting-exchange crop](gui-test/bench-20261112/issue296-b05f/exchange-awaiting-crop.png) shows an empty field. Hovering the exchange field shows no hint window. **When the exchange opens, the field holds a single space (`" "`), not an empty string.** The app puts it there on the callsign Ctrl+Enter, and it is gone again after logging. A Windows cue banner (the LCL's `TextHint` on Win32) paints only in an EMPTY edit, so a gray suggestion would not show in this field today while that space is there. This is an observation, not a proposed fix. Limit: the "no placeholder" verdict rests mainly on the crop. The cue-banner read was not cross-checked against a control known to have a hint, such as the New Contest search box.
- **Empty Ctrl+Enter** with both fields empty logs nothing, clears nothing and shows no notice ([screen](gui-test/bench-20261112/issue296-b05f/empty-enter.png)). This is not the case 2a7c5d9d addresses (a callsign with an empty exchange), which was not run.
- No-radio exit baseline: Yes click to process exit 0.64 s.

### Live K4 (NY4I authorised; the K4 was in TX test mode)

Settings: the harness fixture plus, verbatim from this PC's library (read only), radio `K4D-278` (K4, NETWORK 192.168.73.108:9200, startup command `KY <;`, `cwByCAT` false) and profile `K4 SO1R` (radio 1 = K4D-278, CW output 1 = CAT, connect at startup on). Nothing else was copied: no keyer, other radio, cluster, logger or secret. The profile's per-slot CAT output is applied over the radio's `cwByCAT` (`uRadioConfigApply.ApplyKeyersForProfile`). No TR4W ran on this PC, so the K4 had no second client from here. Evidence: [k4-b05f](gui-test/bench-20261112/k4-b05f/).

| Check | Result | Evidence under `build-out/gui-regression/` |
| --- | --- | --- |
| Connect at startup | **PASS**: `Connected successfully to network radio` 1.1 s after the main window (both runs); `KY <;` sent 2.0 s after link-up | `20261113T034257-060e6b/k4observe` |
| TX test reported by the radio | **PASS**: idle `[TX inhibit] ON -- the radio reports: TX test mode`; the radio answered `TS1` to every 5 s `TS;` poll. Nothing is shown at idle, as the 2026-10-26 queue item specifies | same; `20261113T034535-5f2d2b/k4cw` (TRACE) |
| Displayed frequency/mode/VFOs vs the radio's own replies | **PASS**: main window `7044.61` / `40CW`, steady over 8 s. The Radio 1 window shows VFO A 7044.61 CW and VFO B 7073.13 CW. The radio replied `FA00007044610`, `FB00007073130`, `MD3`, `MD$3`, `FT0` (split off). The SPLIT/RIT/XIT cells all look alike; a human should judge whether that reads as "off" | [main](gui-test/bench-20261112/k4-b05f/observe/k4-main.png), [Radio 1](gui-test/bench-20261112/k4-b05f/observe/k4-radio-window.png) |
| Display follows a change | **NOT RUN.** On the network K4 (AI5) TR4W reads the full state at link-up and then polls only `PING;` (34 in the 33 s session) and `TS;` (every 5.0 s). Frequency and mode reach the screen only when the K4 pushes them. Nothing was changed: TR4W's call-window QSY takes whole kHz only (`StrToIntDef`), so 7044.61 could not have been restored. Needs a human to turn the VFO, change mode and toggle split | TRACE log, `k4cw` |
| CW from a message memory (F1, CQ mode) | **PASS**: sent only after the TS1 gate and a CW display. `[Elecraft K4.SendCW] Sending CW: "CQ CQ W1AW  W1AW TEST "` and on the wire `KY CQ CQ W1AW  W1AW TEST ;` (two spaces between the calls come from the message). Then `[TX inhibit] K4D-278 is keyed and reports TX inhibited (TX test mode) -- no RF is going out`. The PTT box read `INH` (red) and the status panel `TX INHIBITED: TX test mode` 1 s after F1. Sending cleared after 7.3 s (timer 7646 ms); the box returned to `OFF` and the panel cleared. The key-up warning and `SendCW` are stamped 1 ms apart (22:46:37.489 and .490), so INH came from the key-up, not a later poll. The startup `KY <;` (sent at every connect and after the reset) keyed nothing: 0 key-up lines in the observe run, and exactly 1 in the CW run, the F1 | [sending](gui-test/bench-20261112/k4-b05f/cw/k4-cw-sending.png), [after](gui-test/bench-20261112/k4-b05f/cw/k4-cw-after.png) |
| Clean stop, exit time | **PASS for the logged sequence**: Yes click to PROCESS exit **1.24 s** (observe run) and **0.93 s** (after CW and a reset), against 0.64 s with no radio. About 0.5 s of each is the network reading thread leaving after `Freeing radio object` (for example 22:44:04.541 to 05.047). Window-close time, which is what the queue item's "well under a second" names, was NOT measured. Each shutdown logs `Stopping polling thread`, `[WaitForPollingThread] Thread exited cleanly` 3-12 ms later, then `Freeing radio object`. No `TIMED OUT`, no `FAILED` | `steps.jsonl` and `tr4w.log` in both runs |
| Reconnect | **PARTIAL**: Tools > Reset Radio Ports tore down and rebuilt the link: second connect 1.9 s later, display back to 7044.61 / 40CW. That is a TR4W-initiated rebuild, **not a link drop**. A real drop (K4 power or cable, or a network loss) was **NOT RUN**: no harness-only way exists, and a guest firewall rule would be a VM change | [after reset](gui-test/bench-20261112/k4-b05f/cw/k4-after-reset.png) |

BENCH_QUEUE items this evidences on Windows x64 (NY4I ticks; none ticked here): "Exit with the K4 connected is prompt (2026-11-12)" and "K4 (or any LAN radio) exit time" (the logged `Thread exited cleanly` sequence); "F1 CQ turns the indicator red AT ONCE", for network K4, CW, one key-up; "It clears on unkey", CQ end only. Serial K4, SSB/DVK, footswitch, three key-ups and the beep are not covered.

Driver errors along the way, fixed in the driver: "Radio 1" also matches `Windows->Dupesheet->Radio 1`, so the item is now chosen by menu depth (run `20261113T034052-c144b6`, ERROR). An idle gate on the on-screen `TX INHIBITED` would have refused wrongly, because that sentence appears only on key-up, so the gate is the radio's TS1 log line.

### Tailcat link: BLOCKED (two independent reasons); empty-address case PASS

- **Server down.** On pi400 (read-only `ssh pi400`, 22:34 and 22:53 EST): no TR4WServerPy process and nothing listening on 1061; the tailscale0 listeners belong to tailscaled. The repo is at `aca2230` (network protocol 3), clean, `libtailcat.so` present; `SERVERLOG.TRW` was last written 20:59:47 (3384 bytes) and was not touched. Starting `tr4wserver.py --tailcat` is NY4I's to do.
- **The key cannot reach the VM by any route that is not a copy of the secret.** `Server.TailcatAddressRef` is a reference into the CURRENT USER's Windows Credential Manager (`uKeychainWindows.TargetFor`: generic credential `TR4W/v1/` plus the setting name, upper-cased). The VM worker runs as gui-test on another machine. The VM run log shows it: `[Keychain] Server.TailcatAddress could not be read back: the secret store holds no such secret`, in a fixture with no Server section at all. This PC's vault was not read, the Tailcat files on pi400 were not read, and nothing was copied.
- **Unblock.** NY4I starts `tr4wserver.py --tailcat` on pi400, then pastes the address once into Preferences > Network in the VM's GUI-TEST session and Saves. gui-test's own vault then holds it, and connect, status and survive-a-restart can be harnessed against any fixture with Use Tailcat on. Network-page screenshots and `describe_windows` must be checked for the unmasked value before they are kept; the reveal button is never clicked.
- **Use Tailcat ticked, empty address (queue item, no secret needed): PASS.** Fixture: `UseTailcat` true, `Server.Address` 192.0.2.10 (TEST-NET-1), COMPUTER ID T. Net > Connect gives exactly one warning, 3.4 s later: "The link to the multi-op server through Tailcat could not be opened: Use Tailcat is ticked and the Tailcat address is empty. TR4W keeps trying." The log has one Error line, then a Debug line every 5 s. 192.0.2.10 never appears in tr4w.log (no fall-back to Server). The retries stop at Net > Disconnect, and exit takes 0.30 s. `20261113T035103-ad6222/tailcat`, [warning](gui-test/bench-20261112/tailcat-empty-b05f/tailcat-warning-0.png), [observations](gui-test/bench-20261112/tailcat-empty-b05f/tailcat-observations.json). Two earlier attempts were driver errors: a COMPUTER ID prompt (fixture precondition, now set), and a wrapper with no `wait_not`.

Harness additions in this session: `bench_k4.py` (phases `bench-k4-observe`, `bench-k4-cw`), `bench_tailcat.py` (`bench-tailcat-empty`), and observation-only additions to `bench_entry_errors.py`; its assertions are unchanged. No application source changed.


## 2026-11-13 16:34-17:16 EST: issues 278, 300, 317 and pending checks (x64 d78de7f9de0b)

Every run drove `build-out\app-x86_64-win64\tr4w_fpc.exe`, SHA256 `d78de7f9de0b42d191a86e3d3cf3711016639be3aa573db17ce7538de061c765`, debug CRC `19712079`, VM root `C:\TR4W-Test\bench-main-d78de7f9de0b`, guest Python `.venv-x64`. The caller named main `d6a64f99`; the exe is dated 16:10 and the working tree held other agents' uncommitted source edits, so the build-time source revision is **unknown**. Harness proof first: `--case import` PASS (seed PASS), suite `20261113T213433-b6f973`. Windows 1280x800, 96 DPI, fresh disposable fixtures, no radio, keyer, cluster or logger. Portable tests: 11 passed. Before and after: no test TR4W process, no `TR4W-GuiScenario` task. Reviewed evidence: [bench-20261113](gui-test/bench-20261113/).

| Check | Result | Evidence |
| --- | --- | --- |
| 278 UIA names, Station page | **FAIL: route (a) did not name the inputs.** All 17 inputs read Name `""` through `IUIAutomationElement.CurrentName` and MSAA `accName`. The result is the same initially, after another page and back, and after closing and reopening Preferences. Callsign does not read "First name". The Continent ComboBox element is `""` and its inner Edit is `""`. Main Callsign is `""`, as expected. The 17 captions ARE windows now (class `Static`, UIA Text named e.g. `Callsign:`), and each sits directly before its input in z-order. The method's control is a worker-owned Static + Edit, named `Probe label:` by both UIA and MSAA. It stays named when replayed with TR4W's exact static (`0x56000100`) and edit (`0x56010080`) styles. Neither TR4W's edit nor the probe answers WM_GETOBJECT itself (0). Old-exe control b05f (TLabel captions): also `""` everywhere | `issue278-new-exe/`, `issue278-new-exe-style-replay/`, `issue278-old-exe-b05f-control/` |
| 278 Tab order and captions | PASS: Tab runs Callsign ... Postal code, Check ... License year, then Main Callsign and the footer, and never lands on a caption. Clicking any of the 17 captions leaves focus where it was (the search box): click-to-focus does nothing | `issue278-new-exe/station-names.json` |
| 300 schema 8, EUHFC and KVP | Every licence-year assertion PASSES; each of the four check phases is FAIL in its summary ONLY on the MY_CQ_ZONE row below (third QSO captured 8). `user_version` 8. Two QSOs (CW W7SP, SSB K6RB) store `year_sent` 64. Edit QSO shows an enabled Year sent `64`; the CW Open control shows it empty and disabled. Question 1 (TaskDialog "License year") has exactly two answers; "Station default only" is BS_DEFPUSHBUTTON and focused. Question 2 ("Correct logged QSOs?", "2 QSO(s) ... sent the license year 64 ... Change them to 05?") has default No. With No, the export sends `599 64` / `59 64`, and the third QSO `599 05`. With Yes, all three send `05` (`59 05` on SSB). ADIF and Cabrillo agree | `issue300-*` |
| 300 "Preferences shows 64 on reopen" | **Not as worded:** the License year box shows `""`, the station default, as designed since 298 (`LoadStationPanel` reads the station value). Edit QSO Year sent shows 64 | `issue300-euhfc-no/year-sent-result.json` |
| Captured CQ zone (related to 305) | **FAIL, newly observed, PRE-EXISTING** (the b05f exe, schema 7, does the same: suite `20261113T222339-d97c57`): the first QSOs capture `my_cq_zone` 5 (W1AW, CTY). After ANY Preferences "Save and close", even one that changes only MY NAME, the next QSO captures 8. Reproduced in EUHFC and CW Open. The Station page shows CQ zone `8` and ITU zone `0` for W1AW, and the log's `MY ZONE` row is `8` (source station) from creation | `cq-zone-after-prefs-save-*` (incl. `-cwopen-old-exe-b05f`) |
| 317 county plus host state (KY, AL, WV, VT in state) | PASS, score ASSERTED after each QSO (2 then 12 Pts; VT 3 then 18; county-only would be 8 or 12), suite `20261113T221958-36b623`: W1AW `599 CT`, then a host county, takes CW Dom (All) from 1 to 3 (county + host state). Score 12 Pts (KY, AL, WV) and 18 Pts (VT). Domestic remaining-mults list shows `Ky`, `Al`, `Wv`, `Vt` as worked (reviewed captures, not asserted) | `issue317-*` |
| 317 Florida in state | PASS (asserted): W7SP `599 UT` then W4AFC `599 PIN` = 8 Pts, CW Dom 2 | `issue317-fl` |
| 292 Enter on empty exchange | PASS (CW Open, CQ, plain Enter, no keyer): the first Enter is silent, and the box holds `" "`. After clearing it, Enter shows "Not enough info in exchange!!" and logs nothing (3 QSOs before and after). The beep is not verifiable | `issue292-empty-exchange` |
| 287 Jock White | PASS: row reads MY BRANCH NUMBER, `27` stored as contest MY ZONE | `issue290-287-prompts/jockwhite.png` |
| 290 NCCC / Locust | NCCC PASS (reviewed: no member number, MY STATE row). Locust still NOT RUNNABLE: inactive, empty prompt, no rows | `issue290-287-prompts` |
| Accented MY NAME | PASS: `José` saved, shown after a full restart | `accented-my-name` |
| Message editor refusal | PASS: 250 letters plus two Ctrl+P Ctrl+A escapes. The Warning box reads "The message is 258 bytes long and a message holds 255. Shorten it and press OK again." The editor stays open with the message field focused, nothing is saved, and tr4w.log has the `[EditMessage] ... not saved` line. A plain 300-letter entry cannot be typed (the box stops at 255) | `message-editor-refusal` |

Harness additions: `bench_station_names.py`, `bench_year_sent.py`, `bench_county_host.py` and `bench_pending.py`. Shared code added to existing modules:

- `session.dialog_facts` and `session.click_dialog_button`: read a QuestionDlg or TaskDialog without answering by position.
- `qso_entry.my_station_fields`: Edit QSO's our-station boxes by designed rows. The old ITU-zone lookup took the lowest-rightmost box, which is now Year sent.
- `bench_exports.run_export`: the export UI route, shared.
- `bench_county.pick_county`: scrolls the popup to the county before the physical click.

Driver errors fixed along the way:

- Alt-M cycles CW, DIGI, SSB.
- `answer_question` read a vanishing `#32770`.
- The county popup click landed below the visible rows (KY SCO, WV MIN).
- The first message-length attempt was capped at 255 by the box.

The refactored export driver re-passed the existing `bench-export-discover` and `bench-export-cabrillo` phases (suite `20261113T221533-8bd35d`). No application source changed.

## Whole default suite on one build, 2026-12-23 (issue 458)

Exe SHA-256 `7e5b934609f7577d7159305098b2256c325221d036ae9cb9b45d7b138f5814af`, built from main `fcddbec6d`.
Three suites on that exe: `20261223T105024-402a8d` (all 62 default cases), `20261223T123754-4028d9` and
`20261223T125442-7eb924` (corrected drivers, and the opt-in cases). The drivers were corrected during the first
suite, after `fldigi-rx`. No radio, keyer, cluster login, logger or callbook was used; the K4 of `arrl10-k4*`
is simulated.

| Cases | Result | Class |
| --- | --- | --- |
| seed, switch, import, move-logs, messages, taskbar, fldigi-rx, station-check, allja, mcdok-* (6), mcd-prefill, edit-qso, edit-qso-475, wizard-station, -empty, -hardware, -tools, -done-serial, -done-network, -extras, -switch, -preserve, -partial | PASS, first run | |
| enter-* (13), arrl10-a to -d | PASS; text sent, entry fields and logged contacts equal to the runs of 2026-12-22 | |
| sweep-a, -b, -c | PASS: 231 rows recorded, no crash or hang | |
| hints, online, radio, locked, wizard-no, install-dom, release-ui | failed first, PASS with a corrected driver | driver |
| arrl10-k4cq, -k4sp, -k4b, -k4c | passed first over a link that dropped every 6 s; PASS with the simulator corrected, frames equal to the run of 2026-12-12 | driver |
| focus | FAIL twice, the same two pages | program |
| loggers, search | FAIL only on reference pictures nobody has approved | picture |
| station-names, county, county-ky, county-texas, parks-list, parks-create, parks-nolist, parks-prefill (opt-in) | PASS | |

What the corrected checks prove now:

- `hints`: Always call a blind CQ is grayed out until Two radio mode is ticked, then shows its shortened text; Cancel
  asks and No keeps the settings. Main window has no border and Draw gridlines have help since, and it is checked.
  Every setting has help today, so the control that must show nothing is the Save and close button.
- `focus`, Station page: eleven stops down the left column, Main Callsign last (8345c761f), then ten down the right.
- `online`: Cancel asks about the changed box before the old values are looked for.
- `locked`: a contact on a read-only log is refused with no dialog, is kept in the entry fields, is told on the main
  window (read by OCR) and in tr4w.log, and changes nothing in the log; twice (c411a172f).
- `wizard-no`: canceling the first-run wizard says that nothing was saved, and where to finish (issue 440).
- `parks-list`: a match chosen by mouse or by Down and Enter fills the box and adds nothing; Add or Enter adds it;
  Escape closes the list only (issue 516).
- `arrl10-*`: fails when a part raised or, with the simulated K4, when the link was dropped.
- `install-dom`: a race in finding the main window is gone; what it asserts is unchanged.

Found in the program:

- Preferences > Appearance: Tab goes to "Show time left in contest" before "Draw gridlines in the log".
  `uPrefsForm.lfm`: the page's TabOrder values are 0, 1, 2, 4 to 9 for nine controls. The LCL ignores a value that is
  not below the number of controls (`TWinControl.FixupTabList`), so the 9 is dropped.
- Preferences > Colors: Tab goes through the drop-downs under the grid before the grid. `uPrefsForm.pas` creates the
  block below the grid first, and nothing sets a TabOrder.
- Preferences > External logger with no logger: the empty row draws a blank Resync button. The column is a button
  column on every row (`uExternalLoggerGrid.pas`).
- The CQ zone as opened, in Preferences > Station and in the Setup Wizard, is 8 for W1AW with a CW Open log: issue 530.

### The affected cases on the next build, 2026-12-23

Exe SHA-256 `53247fe0208bb7a507ac3c59f65f4622160127d667783b9bce93d746104cd695`, built from main `ec7ac8195`.
Suites `20261223T133131-8c3a80` and `20261223T135226-fb5fde`.

| Cases | Result |
| --- | --- |
| focus | PASS: Appearance and Colors are in reading order now, and so is every other page |
| hints, online, radio, station-check, edit-qso, edit-qso-475, locked, release-ui | PASS |
| wizard-no, -station, -empty, -hardware, -done-serial, -done-network, -extras, -switch, -preserve, -partial | PASS |
| wizard-tools | PASS in the second suite; the first stopped on a new step of the driver, which looked for the Station boxes while another page was shown |
| loggers, search | FAIL only on reference pictures nobody has approved. The 14 search pictures are the same, pixel for pixel, as on exe 7e5b9346 |

New checks:

- `wizard-tools` starts a second time with a callsign stored, no zone of the station's own and the CW Open log open.
  The Setup Wizard (issue 525) and Preferences > Station (issue 530) must show CQ zone 5 and ITU zone 8 for NY4I before
  anything is typed; Cancel must not ask; no zone may be stored.
- `wizard-no`: the notice names the menu item with one dot after it.

Of the four findings above, three are gone: both Tab orders and the blank Resync button. The fourth is gone for a station
with a callsign. LEFT: with no callsign stored, the Setup Wizard still opens with the contest's ITU zone, 8, as the CQ
zone; Preferences > Station leaves both boxes empty then. `TfrmSetupWizard.LoadStation` shows the live MY ZONE, and with
no callsign nothing takes its place.

### The reference pictures approved, 2026-12-23

Exe SHA-256 `ac7f7c0a561697088546cb4ec56ee5033228912f92d09385153e5691e93965fd`, built from main `281f1179b`.
Suite `20261223T181433-a53d04`.

NY4I approved the 15 pictures of suite `20261223T135226-fb5fde`: one of the empty logger list and 14 of Log Search.
They are in `tools/gui_test/fixtures/ui-baselines`. `bench_release_ui.py` is in the repository now.

| Cases | Result |
| --- | --- |
| loggers, search, release-ui | PASS |

The LEFT item above, the CQ zone in the Setup Wizard with no callsign stored, was changed in `281f1179b` (issue 525).
It has not been seen on screen.

## What Save does, the POTA checks and the WinKeyer editor, 2026-12-24

Exe SHA-256 `b83bba596bbcdd4ab00ab76a389ec441b42ae2151c6f6fe077d1d470da91254a`. Suites `20261224T111205-549da4` (the
existing cases) and `20261224T114540-990ea0` (the new ones, final scripts). No radio, keyer or outside program was used.

| Cases | Issue | Result |
| --- | --- | --- |
| save-apply, save-refused, save-country | 529, 532, 533 | PASS |
| save-zones-cwopen, save-zones-cqww | 530 | PASS |
| save-listeners, save-star, save-qtc, save-alert | 487, 528 | PASS |
| park-setup | 501, 502, 503, 516 | PASS |
| park-values, park-spot | 512, 516, 500 | PASS |
| ss-refused | 509 | Every step of issue 509 PASS; FAIL on a false warning at startup, below |
| keyer-editor (new) | 550 | FAIL on the edge of the group, below; everything else in it is right |
| edit-qso, hints, radio, messages, online, switch, import, locked, station-check, special-follow | | PASS |
| loggers, search | | PASS against the approved pictures |
| parks-list, parks-create, parks-prefill, wizard-no, -station, -tools, -done-serial, -done-network | | PASS |
| enter-cq, enter-sp | | PASS; what was sent, shown and logged is equal, step by step, to the run of 2026-12-23 |
| enter-k4-cq, -sp, -escape | | PASS on the simulated K4; equal, step by step, to the live run of 2026-12-11 |

Found in the program:

- A new ARRL Sweepstakes log, with MY PREC, MY CHECK and MY SECTION filled in, warns when it opens: "MY STATE is empty and
  this contest sends your state, province or section. TR4W will send a serial number instead." The main window shows the
  right exchange, `#1 A NY4I 85 CT`. `uContestReadiness` asks for MY STATE wherever the contest carries a domestic QTH.
- The WinKeyer editor: the last row of check boxes (Sidetone on, Paddle-only sidetone, Swap paddles) reaches one pixel
  below its group and hides the group's bottom line. It stood two pixels higher before the key port row was added. Ignore
  speed pot and Swap paddles also reach 12 pixels past the group's right side and hide that line; that is older. In
  Preferences and in the wizard alike.
- Every start on a settings file the program has saved writes an error line to `tr4w.log`: "general.parkListOfferShown" is
  not a setting this build knows, is IGNORED, and will be REMOVED. The program writes and reads that setting itself;
  `uRadioConfigStore` leaves it out of the list of keys it knows.

The key ports themselves are right: Radio 1 on Port 1 and Radio 2 on Port 2 as opened, each offers both, no caption is cut
off, and Tab goes in reading order.

What the first run corrected in the scripts, none of it a finding in the program:

- the two radio mode is stored as `twoRadioMode` (issue 538);
- where the windows stand is written to `tr4w.json` as they open, and is no setting: "nothing before Save" leaves it out;
- a Save may write the default of a value that was never stored;
- CW Open is listed as "CWOps CW Open";
- with a CQ WW log open, a Save that changes the CQ zone says that the log keeps its exchange (issue 535), and says nothing
  when the zone goes back to the log's own;
- the `enter-k4-*` cases asked a fixed address whether the radio was in TX TEST; they ask the radio of the run's settings.

NOT CHECKED by any case: the red and yellow of the main window's TX box with two radios keyed, the TX box of the radio
windows, the tooltips of the main window's boxes, and the In Band Lockout notice.

## The fixes seen, and five more bench items, 2026-12-24, second part

Exe SHA-256 `68063e55fc8c1148e07678f67cae1128257fc786fa609a84e48bca6aa2b211ee`, built from main `36ee515ed`.
Suite `20261224T130147-c2bd3f`. No radio, keyer, sound or outside service was used.

| Cases | Issue | Result |
| --- | --- | --- |
| ss-refused, field-day | 509, 553 | PASS: no false warning for Sweepstakes or Field Day |
| field-day | 554 | PASS: the second start names no unknown setting |
| keyer-editor | 550 | PASS: nothing over the edge of the group; the top row stands clear of the group's caption (read from the picture) |
| open-log-160 | 535 | FAIL: finding 2. Every message comes as the item says, both ways round, and the restart is right |
| log-parks | 524 | PASS: all items but Linux and macOS. "New Contest as before" is parks-list, -create, -state, -prefill and park-setup |
| dx-party-dx | 481 | FAIL: finding 1, TR4W crashes |
| dx-party-dx-florida | 481 | FAIL in Preferences: finding 3. The exchanges, the list of commands, DL and KP4 keyed, the message untouched: right |
| dx-party-california | 481 | PASS |
| dx-party-texas, dx-party-virginia | 481 | Every item of issue 481 PASS; FAIL on finding 4, which is beside it |
| initial-exchange | 391 | PASS, steps 1 to 5 |
| save-bandmap | 528 | PASS |
| save-apply, save-refused, save-country, save-listeners, park-*, messages, edit-qso | | PASS again, their shared scripts having changed |

Found in the program:

1. TR4W CRASHES when a DX station makes a Texas QSO Party log: a callsign outside the USA and Canada, MY STATE DX, OK. The log
   says `unhandled EAbstractError ... Abstract method called` in `TContestTexasQP.WriteDefaultExchangeMessages`, called from
   `uOpenLogExchange.MessagesText`. `TExchangeSetNoted` there has no `WriteRSTLocation`, which issue 481 added to the class it
   descends from. By the source the same call is made for a DX station in Arizona and in the Washington Salmon Run, and for one
   in the New England QSO Party with no state; those three were not run.
2. The open log does not keep its exchange. After the callsign is changed from a W/VE one to a DX one, the box says that the
   ARRL 160 log "still uses its original exchange", and `599 DL` from a German station, taken before, is refused at once. The
   other way round it is refused before and taken after. The contest asks for the station as it is now
   each time (`uContestFactory`, `SetStation(CurrentStation)`), on purpose by its comment; the box promises more than that.
3. Preferences > Station cannot be saved with a QSO party log open that has MY STATE DX, which New Contest asks for: "Station
   settings not saved. State/Province: Two letters must be a US state ...", for a box nobody touched, and the new callsign is not saved.
4. In the Texas and the Virginia QSO Party, worked from inside the state, the log holds as sent what was received
   (`exchange_sent` is `599 F` where the main window says `5NN ANDE`). The CQ exchange message is empty in both, and what was
   sent is rebuilt from it (`CanonicalFromCQTemplate`). By the messages no exchange is keyed there; that was not tried.
   California is right (`1 ALAM`).

Seen beside the steps:

- `599 F` from DL/W1AW is stored as `F`, and the log grid's DX column shows DL, the country of the callsign.
- California and Virginia store DL as the place for `DX`, for the prefix and for the number alone.
- Reading the list of INITIAL EXCHANGE SOURCE chooses each row and then the first again; Cancel then asks to save.

NOT COVERED:

- Issue 535: the callsign box. A log made by New Contest states its callsign, and one that does keeps it whatever the station
  becomes. For the item that row was taken out of the closed log by hand.
- Issue 535: what is sent. It is `5NN WCF` for both callsigns, the section being this log's own, so the log does not show
  whether it stays. That the DX exchange is in use after the restart is read from what is taken.
- Issue 481: nobody heard anything. What is keyed is read from `tr4w.log`. KP4 was put into the closed settings file, because of
  finding 3.
- Issue 391: the shipped TRMASTER.DTA has a name and no QTH for the call used, so CUSTOM with `NAME QTH` showed the name alone.
  That CUSTOM was in force is in `tr4w.log`.
- Issue 516 at 150% scaling was not tried: nobody can sign the test user in again from here if the scaling did not go back.

## A DX station in five QSO parties, 2026-12-24, third part

Exe SHA-256 `a8bc3c53e0779f09699260e8b4070449a3486e3315ecda30cbc3e3198291f33c`, built from main `9c0922ecb`.
Suites `20261224T135626-a5e873` and, with the last scripts, `20261224T140519-92b08f`. No hardware or outside service was used.

| Cases | Issue | Result |
| --- | --- | --- |
| dx-party-dx-florida | 481, 556 | PASS. The callsign goes to KP4/NY4I in Preferences > Station and is saved; KP4 is keyed at once and after a start |
| dx-party-dx | 555, 481 | The log opens; the exchanges, DL and KP4 keyed, the change in Preferences: right. FAIL on finding 1, in the same case |
| dx-party-dx-arizona, dx-party-dx-salmon | 555 | PASS |
| dx-party-dx-newengland | 555 | The log opens and the exchanges hold DX. New Contest asks for no state there. FAIL on finding 2 |
| sp-enter-texas (new) | | FAIL on finding 1 |
| field-day, save-country, parks-create | 553, 554, 533, 398 | PASS |
| open-log-160 | 535 | FAIL as before; run because its script was moved about, its checks are the same |

Found in the program:

1. TR4W HANGS on a contact in search and pounce in the Texas QSO Party, for any station outside Texas: Tab, W1AW, Enter,
   `599 ANDE`, Enter. The contact is logged once and TR4W never answers again; `tr4w.log` grew by 78,615 refused tries in 26
   seconds. Seen from NY4I in Florida and from DL/NY4I, every time. At the end of `MainUnit.ReturnInSAPOpMode` the loop for
   several QTHs puts the call and `599` back and starts over while the second word `S2` holds letters, and nothing in the loop
   changes `S2`. It runs where `LogsSeveralQTHsFromOneEntry` is true: by the source also Arizona, New England and the
   Salmon Run from outside, ARRL 160 for a DX station, and other contests; those were not run. A W/VE station in ARRL 160,
   where it is false, logs `599 CT` and goes on.
2. A new New England QSO Party log of a DX station warns that MY STATE is empty and that a serial number will be sent. New
   Contest never asked for a state, and the messages send `5NN DX`.

## Search and pounce in the QSO parties, 2026-12-24, fourth part

Exe SHA-256 `41cd6b36be9b939abd91504bc4eeefaf317841f326173e72d6d164fbd1ccc7a0`, built from main `37dab3297`.
Suites `20261224T142453-a68935` and, with the last script, `20261224T143353-ee913d`. No hardware or outside service was used.

| Cases | Issue | Result |
| --- | --- | --- |
| sp-enter-texas | 558 | PASS, every step below |
| sp-enter-arizona (new) | 558 | PASS: `599 APH` logged once, from Florida |
| dx-party-dx | 481, 555, 558 | PASS: DL and KP4 keyed in search and pounce, and TR4W goes on answering |
| dx-party-dx-florida, messages, edit-qso, ss-refused, field-day | | PASS |
| open-log-160 | 535 | FAIL as before, on the same two checks |

From Florida in the Texas QSO Party, after each step TR4W answered:

- `599 ANDE`: one row. `DE NY4I` and `5NN FL` keyed.
- `599 ZZZ`: nothing logged, "Improper domestic QTH!! (ZZZ not in texas_cty.dom)", call and exchange as typed. Corrected to
  `599 ANDR`: one row. TR4W keys `5NN FL` at the refused Enter and again at the corrected one.
- `599 ANDE/ANGE`: two rows, one for each county, and the exchange keyed once.
- The next station: one row, `DE NY4I` and `5NN FL` keyed.

## Issues 535, 557, 559, 560, 500 and 512, 2026-12-24, fifth part

Exe SHA-256 `a3468606cf974d0d41970e3478896224130a3fffea441745254fce537e309ae2`, built from main `20240044e`.
Suites `20261224T195723-a95918`, `20261224T201155-ccf017` and `20261224T202622-104f2b`. No keyer, radio or outside service was used.

In the first suite party-exchange, park-spot-map and park-owner FAILED, each on the script: it expected the serial number keyed
as 1 (it is 001), pressed Ctrl+Enter with the exchange already filled in (which logs the contact), took a picture of a window that
was not in front, and expected no `MY_SIG` for a contact with no park (see Observed). They pass in the second suite.

| Cases | Issue | Result |
| --- | --- | --- |
| open-log-160 | 535 | PASS. The contact after the change records the station as it is: my_call DL/NY4I, my_country DL |
| party-exchange (new) | 557 | PASS, the eight logs below |
| dx-party-dx-newengland | 559 | PASS: as DL/NY4I no warning and `5NN DX`; as NY4I with no state the warning comes |
| keyer-sidetone (new) | 560 | PASS |
| park-spot-map (new), park-spot | 500 | PASS |
| park-owner (new) | 512 | PASS, with one observation below |
| messages, field-day, dx-party-texas, dx-party-virginia, keyer-editor, dx-party-dx-arizona | | PASS |

`party-exchange`, W1AW worked as NY4I:

| Log | CQ exchange | Keyed after the call | Received | Recorded as sent |
| --- | --- | --- | --- | --- |
| Texas, ANDE | `5NN ANDE` | `5NN ANDE` | `599 CT` | `599 ANDE` |
| Virginia, ACC | `# ACC` | `001 ACC` | `12 CT` | `1 ACC` |
| Virginia, from FL | `# FL` | `001 FL` | `12 ACC` | `1 FL` |
| Pennsylvania, ADA | `# ADA` | `001 ADA` | `12 CT` | `1 ADA` |
| Pennsylvania, from WCF | `# WCF` | `001 WCF` | `12 ADA` | `1 WCF` |
| Idaho, ADA | `5NN ADA` | `5NN ADA` | `599 CT` | `599 ADA` |
| Idaho, from FL | `5NN FL` | `5NN FL` | `599 ADA` | `599 FL` |
| Arizona, APH | `5NN APH` | `5NN APH` | `599 CT` | `599 APH` |

Observed: every contact of a POTA log is exported with `MY_SIG` POTA, also one with no park of ours, which then has no
`MY_SIG_INFO` and no `MY_POTA_REF` (`TContestPOTA.EmitADIFExchangeFields` writes it first and asks nothing).

NOT COVERED:

- Issue 560: the keyer's own sidetone, which TR4W now reads from it. The port chosen was COM3, which TR4W lists for an adapter that
  is not plugged in: after the wizard TR4W tried it and said that it did not open. The case refuses to run when a port is present.
- Issue 512: a log written by 5.1.25 itself. The case marks the park row of a new log as the station's, as that version wrote it.
  A contact so old that it recorded no station was not tried.
- Issue 500: a call history file; a POTA log has none. The park known beforehand came from an earlier contact in the same log.

## Issue 562: ADIF in and out through the File menu, 2026-12-24, sixth part

Exe SHA-256 `c6f9c7bd8aa847e478474c13e70b14d4471788c9a0b932193a20a5e8e8ccd56d`, a copy; its source revision is not known.
Station NY4I. Suite `20261224T222515-ea9173`; the typed Roundup contact is from `20261224T222153-4cedfa`, `import` from
`20261224T221611-2450d5`.

| Case | Result |
| --- | --- |
| adif-florida (new) | FAIL in one point: an imported `599 GA` with no QTH field is exported with no STATE. The rest passes |
| adif-rttyru (new) | FAIL: an imported state or province is no multiplier. The stored exchanges are right |
| import | PASS |

**Florida QSO Party, in state (PIN), 20 m CW.** W1AW/5 and G3ABC/M were typed, the rest imported.

| Contact | Domestic multiplier in the log | STATE, CNTY, APP_TR4W_NONCOMPLIANT_STATE or _CNTY exported |
| --- | --- | --- |
| G3ABC, QTH G and SRX_STRING `599 G` | none | none |
| G3ABC/P, SRX_STRING `599 G` | none | none |
| G3ABC/M, `599 G` typed | none | none |
| DL1ABC, SRX_STRING `599 DL` | none | none |
| W1AW/4, SRX_STRING `599 GA` | Ga, counted | **none; STATE GA expected** |
| W1AW/5, `599 GA` typed | Ga (counted already) | STATE GA |

After the import: 4 contacts, 1 domestic and 2 DX multipliers, 24 points; with the typed ones 36. The exported file, imported into a
second new log, gives the same contacts, multipliers and points, and that log exports the same six records. One difference inside
the log: the exchange received is `599 GA` when typed and `GA` when imported (the import takes the report off).

**DEFECT 1.** `EmitADIFContact` (`uADIF.pas`) writes STATE only `if (stateForQP <> '') and (rec.QTHString <> '')`. The import of an
SRX_STRING alone fills in the domestic QTH and leaves QTHString empty (`rcvd_qth` NULL in the log). DXCC goes missing with it.

**ARRL RTTY Roundup, 20 m RTTY.**

| Contact | Exchange stored | Domestic multiplier | SRX_STRING, QTH exported |
| --- | --- | --- | --- |
| W1AW, STATE CT | `599 CT` | **none** | `599 CT`, **`599 CT`** |
| W1AW/1, SRX_STRING `599 CT` | `599 CT` | **none** | `599 CT`, **`599 CT`** |
| VE3ABC, VE_PROV ON | `599 ON` | **none** | `599 ON`, **`599 ON`** |
| VE3ABC/P, SRX_STRING `599 ON` | `599 ON` | **none** | `599 ON`, **`599 ON`** |
| DL1ABC, SRX 45 | `599 45` | none (DX: DL) | `599 45`, `599 45` |
| W1AW/5, `599 GA` typed | `599 GA` | Ga, counted | `599 GA`, `GA` |

**DEFECT 2.** After the import the totals show no Dom Mults and 1 DX Mult: 5 points, where CT, ON and DL make 15. The QTH column is
empty. `TContestARRLRTTYRoundup.ApplyADIFImport` puts report and state into QTHString and never looks the state up, so
`domestic_qth` and `domestic_mult` stay empty. The report is also in the QTH field of the exported file. There is no -1 anywhere.

Observed: the Roundup exports no STATE for any contact, the typed one too. `uADIF.pas` says that only the QSO parties answer that.

NOT COVERED: whether an earlier version had these two defects; a Florida county in an SRX_STRING alone, which goes through the same
test of QTHString; importing the Roundup's own export again.

## Issue 562 again, and the start-up check for a newer CTY.DAT, 2026-12-24, seventh part

Exe SHA-256 `4aea3abb0135b2cada17f4e053c69e0eb2acb1b4c172598a47dc3c8c75bba686`, a copy. Suites `20261224T224554-561fee`
(adif-rttyru, import) and `20261224T225044-e4d83b` (adif-florida, cty-newer).

| Case | Result |
| --- | --- |
| adif-rttyru | PASS: defect 2 of the sixth part is fixed |
| adif-florida | FAIL: defect 1 is fixed (W1AW/4 has STATE GA); a county that came only in SRX_STRING has no CNTY |
| import | PASS |
| cty-newer (new) | PASS |

**ARRL RTTY Roundup.** The five contacts imported, the same five typed into a second log, and the exported file imported into a third
give the same rows and the same score: CT, ON and DL count, 15 points. Stored: `599 CT` with QTH CT, `599 ON` with QTH ON, `599 45`
with serial 45 and no QTH. Exported: QTH CT and ON, none for DL1ABC, and the third log exports the same records. STATE is exported
for none, as before.

**Florida QSO Party, in state.** W4ABC, imported with SRX_STRING `599 PIN` alone, counts (domestic QTH Pin, multiplier Fl).

| Contact | STATE | CNTY |
| --- | --- | --- |
| W4ABC, imported | FL | **none; `FL,Pinellas` expected** |
| W4ABC/P, `599 PIN` typed | FL | FL,Pinellas |

**DEFECT 3.** `ADIFCountyOfQSO` (`postunit.pas`) asks for `aQso.QTHString <> ''` and looks the county name up by it. The import
leaves the place in the domestic QTH alone, which `EmitADIFContact` now reads for STATE and this does not for CNTY.

**A newer CTY.DAT.** With a CTY.DAT marked VER20261221 the main window says `Newer CTY.DAT available (dated 20261224). Press Alt-O to
download.`, and `tr4w.log` after `[CTYUpdate]`: `Installed CTY version: 20261221`, `Latest CTY version available: 20261224 (CTY-3641)`,
`Update available`. Nothing was downloaded. The web site's feed was read four times in these two suites, not once: the seed case of each
and `import` make the same check at their start.

Observed: the dash in that last log line is written as three wrong characters (it is encoded twice).

NOT COVERED: a county of another party in SRX_STRING alone; the check with no newer file, and with no network.

## The 5.1.27 build: ADIF import, and a WinKeyer that is not there, 2026-12-24, eighth part

Exe SHA-256 `e01b3df0ef0e3099a3d6563d22e72e747e14c5ca32bcb1845bf2bf9dfbe63138`, a copy; the window says v.5.1.27.

| Case | Issue | Result | Suite |
| --- | --- | --- | --- |
| adif-florida | 562 | PASS: defect 3 is fixed, W4ABC has STATE FL and CNTY `FL,Pinellas` | `20261225T001145-61f184` |
| adif-rttyru | 562 | PASS: imported, typed and read again, 15 points each | the same |
| import | | PASS | the same |
| keyer-sidetone | 560 | PASS | `20261225T002432-8fa3df` |
| keyer-absent (new) | 565 | PASS | `20261225T002215-64683c` |
| keyer-editor, field-day | | PASS | `20261225T001948-e4c633` |

adif-florida and adif-rttyru are in the default run from now on. They do not ask the web site for a newer CTY.DAT.

**A new WinKeyer** reads `Keyer's own setting` in the Sidetone box and has Sidetone on ticked, in Preferences and in the Setup Wizard.
A keyer with none chosen reads the same after a save, and nothing is stored for it. The case expected an empty box, which was right for
the build before.

**A WinKeyer on a port that is not there.** The CW box of the main window says WK in gray (seen in the picture). In one minute TR4W
tried the port 30 times (`[WinKey] not back yet`, at log level trace), answered every message within 2 ms, and took a callsign.

Observed:

- The wizard's result page still says `sidetone -` where the box says `Keyer's own setting`.
- In the Florida log the English contact imported with SRX_STRING `599 G` alone is exported with QTH G, and the German one with
  `599 DL` alone with no QTH. Neither has a state or a county.

NOT COVERED: a WinKeyer that is there, is unplugged and comes back; what the keyer's own sidetone reads as once TR4W has read it.

## Issues 35, 42, 287, 320 and 571, 2026-12-30

Exe SHA256 `d287af0d...`, debug CRC `04194330`, 5.1.29, 96 DPI. The exe was built again during the session (07:03 UTC); the runs in this
table are all on the later build.

| Case | Issue | Result | Suite |
| --- | --- | --- | --- |
| rolo | 35 | PASS: RoLo CW and SSB, four contacts each, 40 points each | `20261230T071238-5736e0` |
| hamscore-window | 42 | FAIL in German on one text, `Push Now`; Spanish passes | `20261230T070338-385e60` |
| branch-number | 287, 320 | 11 of 13 steps pass; see the defect below | `20261230T072036-05fe65` |
| branch-old (opt-in) | 320 | PASS: two logs that builds of 2026-11-13 made | `20261230T071114-5d49e3` |
| edit-qso-571-state | 571 | PASS: the state box in a POTA log | `20261230T071809-ebe2a7` |

**Defect: the log records a branch number that was not sent.** With a Jock White log open that sends 27, change Branch number to 09 in
Preferences and answer `Also this contest`. TR4W says that the open log still uses its original exchange until the next start. It
then keys `5NN 003 27` and `5NN 004 27`, and stores `599 3 09` and `599 4 09`. After the first of them the main window says 09 too. After
a restart all three say 09.

Observed:

- The German catalog holds `Push Now` as the translation of `Push Now`, so it is filled and still English.
- A new RoLo SSB log starts on CW when there is no radio. A contact logged there gets 0 points and is an `X-QSO:` line.
- New Contest does not offer the Branch number of Preferences; the row starts empty. `MY SECTION` is the only value it offers.
- A POTA contact with a state and no park shows the state in the Park column too.

branch-old needs `jock-white-old-v7.db` and `jock-white-old-v8.db` in the guest's readiness folder.

NOT COVERED: an old Jock White log with contacts in it (both hold none); RoLo with a radio; HamScore turned on.
