# Evidence and review

## Source snapshot

| Source | Revision / scope |
| --- | --- |
| Original reference baseline | `24f06a30081b607dbca5020fe583d97944be97d8`, version 5.0.22 |
| Earlier operator review | 5.0.26 through 3753d2ba; September 29, 2026 |
| Earlier operator review | 5.0.37 plus source through `48806af1`, November 8, 2026 |
| November 22 guide review and language reference | `v5.1.0`, commit `4a0707be141d12c48327358c23deeddd2f0af0b7` |
| Command, radio and contest references | Regenerated from the development tree on December 19 and refreshed from the current checkout on December 23, 2026; each generated page names its source revision |
| Getting started and installation downloads | Published `v5.1.13` assets and release notes, December 6, 2026; operating example from `docs/TR4W-for-CWOPS.md` |
| Operating pages added December 18 | `RELEASE_NOTES.md` for 5.1.14 to 5.1.22 (source through `9912b0be3`). Screenshots are from a development build reporting 5.1.19; still to do: a published-release check, received Digital text capture, and the Convert now offer. A separate [real fldigi observation](https://github.com/TR4W/TR4W-D12/issues/463) covered Escape and an earlier Ctrl+= failure, fixed for 5.1.26; it did not cover the complete workflow. |
| What's new refreshed December 24 | `RELEASE_NOTES.md` for 5.1.13 through 5.1.27; [published release list](https://github.com/TR4W/TR4W-D12/releases) had 5.1.23 latest at that check. The 5.1.24–5.1.27 entries were still unpublished then; see the December 25 update below. No package or station test was run for this editorial summary. |
| Release status checked December 25 | [Published v5.1.27 release](https://github.com/TR4W/TR4W-D12/releases/tag/v5.1.27) with downloadable assets; the What's new and 4.x upgrade pages now include 5.1.24–5.1.27 as released changes. No package or station test was run for this editorial correction. |
| 4.x upgrade highlights refreshed December 24 | Compared the D7 radio and rover source with the current radio, keyer, rotator, POTA, rover and network source. Direct Flex and Kenwood LAN control and county-line QSOs already existed in 4.x; station libraries, the rotator window, K4 spectrum and the newer multi-park workflow are described with their version limits. No new hardware test was run for this editorial summary. |
| TR4W wiki | `d512ef6d6adfa8c187b6c9c7992af0cc9d60d791`, fetched September 24, 2026 |
| Public website | [tr4w.net](https://tr4w.net/), consulted September 24, 2026; describes 4.x |
| Local documentation | Files in the development snapshot above; includes historical manuals and design proposals |

The wiki was read from its Git repository after browser retrieval failed. It is a source for editorial comparison, not an automatically published mirror. No external images or entire manuals are copied into this prototype.

Operator instructions are included in this guide. Development-tree filenames below and in source notes identify editorial evidence; they are not external links or required reading. The generated reference retains this provenance without requiring access to the TR4W-D12 repository.

## November 22 review scope

The review compared `RELEASE_NOTES.md`, `CHANGES.md`, and the commit history from `48806af1` through `v5.1.0`, then checked affected forms, commands, handlers and registries. Updates cover the multi-op upgrade, log durability and recovery, file locations, the setup wizard, operating commands, contest and export behavior, and integrations.

The command generator verifies accepted names against the settings model test, reads current English help, and extracts radio and contest registrations. Language counts come from the catalogues committed at the tag. Review of the site does not exercise installers, live services, physical radios, or multi-station recovery. See `DOCS.md` for regeneration and publishing procedures.

## Evidence by page

| Guide page | Primary evidence | Review still needed |
| --- | --- | --- |
| Get started | Published release asset list and notes; CWOPS practice QSO walkthrough | Installation and operating checks on each supported OS |
| Open your first contest | `uNewContestForm.lfm` and `.pas` in `tr4w/src/ui/lcl/` | First-run screens, complete QSO and export walkthrough |
| Moving from 4.x | `uNewContestForm.pas`, `uSettingsModel.pas`, Linux notes | Migration on representative copied logs and recovery |
| Connect a radio | `uRadioEditForm.lfm`, TCP/IP wiki guide | Menu route and hardware tests per transport |
| WSJT-X | Wiki `WSJT-X-Integration.md`; `TWsjtxSettings` and aliases in `uSettingsModel.pas` | Actual UDP/log/highlight behavior |
| Earlier manuals | Wiki Home and `docs/MANUAL_UPDATE_SUMMARY.md` | Topic-by-topic reconciliation |
| POTA | `uPOTAParks.pas`, `MainUnit.pas`, `trdos/logstuff.pas`, `uContestPOTA.pas`, `uADIF.pas`; wiki POTA page; POTA's activator, hunter and submission guides; [November 2026 POTA_REF uploader update](https://forums.ham2k.com/t/my-sig-info-my-pota-ref/1922) | Current-build activator/hunter screenshots; live pota.app upload, multi-park submission and mic passing remain operator checks |
| Keyboard essentials | `uAccelerators.pas`, `uMenu.pas`, `uTR4WStrings.pas`, `MainUnit.pas` | Focus and desktop handling on each platform |
| Backup | `domain/uLogBackup.pas`, `uLogStore.pas`, `trdos/logstuff.pas`, `trdos/logsubs2.pas`, Preferences form | Destination selection, periodic trigger, and restore rehearsal |
| Export | `uMenu.pas`, `MainUnit.pas`, `trdos/postunit.pas`, `uADIF.pas`; Windows ADIF/Cabrillo GUI runs in `docs/GUI_BENCH_RESULTS.md` | Other contest exports and receiving-service acceptance; no sponsor upload in the GUI runs |
| About TR4W | Project positioning supplied for this experiment; repository history context | Release-specific platform availability before strengthening native-support claims |
| Command reference | `tr4w/docs/SETTINGS_INVENTORY.md`, `uSettingsModel.pas`, frozen vocabulary in `uTestSettingsModel.pas`, `uCFG.pas`, English help, v4.01 contents | Inherited descriptions, unextracted values, specialized command routes |
| Radio support | Initialization registrations in `tr4w/src/radioFactory/`; `uRadioRegistry.pas` | Runtime linking, backend availability, per-model hardware verification |
| External loggers | `uExternalLoggerFactory.pas`, `uExternalLogger.pas`, `uExternalLoggerBase.pas`, Preferences | DXKeeper delivery/edit/reconnect test |
| TCI | `radioFactory/uRadioTCI.pas`, `uRadioHamLibOnly.pas`, `uTCIServer.pas`, Preferences | Native driver and server interoperability tested separately |
| Database theory | `domain/uLogDatabase.pas`, `domain/uLogBackup.pas`, `uLogStore.pas`; schema design history | Power/storage-failure behavior is not certified by this documentation review |
| Test methodology | Database/backup unit suites, corpus README, UI tests, hardware test plan | Actual run results must identify revision and platform |
| Band map / cluster / multipliers | LCL forms, `uBandMapView`, `uSpots`, `uDXClusterClient`, `uTelnet`, `uRemMults`, `uMults` | Live UI, spot feed, and contest examples |
| CW | `uCWKeyerBase` and four adapters, keyer form, factory design history | Device/platform timing, routing, and cancellation |
| Languages | `uUILanguage`, embedded loader, resource-build script, `i18n/*.po`, translator documents | Human translation quality and screen layout; source counts are not approval counts |
| Contests | `VC.ContestTypeSA`, `uContestRegistry`, `tr4w.lpr` and `uContestChoices` | Sponsor rule changes and event-specific examples |
| Installation / files / data | Build scripts, Linux notes, `uAppPaths`, downloaders | Package-specific installation checks; owner confirms native macOS operation |
| Reports / imports | Menus, `MainUnit.ImportFromADIF` batch transaction, ADIF and report implementations | Individual report output and representative migration files |
| Network | `uNet`, `uNetHello`, `uGetServerLog`, `uNetCatchUp`, `uServerWireStore` | Real multi-station disconnect and catch-up tests |
| INI conversion | `tools/tr4wconvert/tr4wconvert.lpr`, `uSettingsConvert` | Conversion of representative copied settings and post-conversion station checks |

## Editorial rules

The operating additions also reconcile the old reference manual and wiki SO2R tips with current code: colors and resizing (`uPrefsForm`, `uMainForm`), monitor recovery (`MainUnit`, `uWindowLayoutStore`), radio-panel fields (`uRadioPanelForm`), callsign assistance (`logedit`, `logscp`), message programming (`uEditMessageForm`, `logsend`), HamScore (`uHamScore`, Tools and status-window handlers), and radio reconnects (`ResetRadioPorts`). Each page records its source check. Physical-radio, multi-monitor, remote-scoreboard, and GUI restore rehearsals remain open.

The earlier HamScore status-window resync limitation has been fixed in the reviewed source. Both entry points now use a confirmation dialog offering re-send only, delete and re-send, or cancel; the operator page reflects that behavior.

1. Label the target version and platform. Never turn a development plan into a released feature claim.
2. Start a procedure with an operator task and finish with a visible success check.
3. Verify field names and defaults in current forms and code; verify behavior by running the procedure.
4. Keep earlier-version reference material distinguishable from current instructions.
5. Record the source revision when reviewing a page. Update the documentation with the corresponding code change.
6. Keep TR4W as the product name. Lead with cross-platform contest logging and TRLOG heritage; keep the historical Windows expansion out of prominent product copy. Qualify native platform availability by release.

## Gaps this experiment exposed

- This version runs natively on Windows, macOS, and Linux; project-owner clarification confirms macOS operation. Older public copy must not obscure that platform support.
- The wiki's INI-oriented setup needs reconciliation with the current settings store.
- The local keyboard inventory dates from April 2026. The selected keyboard page now uses the current accelerator table; a full context-sensitive key audit remains open.
- Proposal files such as `NETWORK_LOG_AUTO_SYNC.md` describe intended changes, not proof of implemented behavior.
- Backup and export have source-checked procedures. Windows GUI runs exercised ADIF and Cabrillo exports from disposable logs (see `docs/GUI_BENCH_RESULTS.md`, "CW Open exports and remaining multipliers"). Representative 4.x migration, backup and recovery rehearsals, other contest exports, and receiving-service acceptance remain open.
- Language review policy changed after the translator guide: this testing build includes fuzzy UI text unless built with `-ReviewedOnly`.
- Current path code places native Unix contest files in `~/tr4w`; the older Linux installation paragraph locating them beside the binary is stale.
