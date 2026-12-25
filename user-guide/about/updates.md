# Recent guide updates

## December 25, 2026 — published 5.1.27

Updated the [What's new page](../features.md), [4.x upgrade comparison](../features-since-4.md), homepage and guide navigation after verifying the [published 5.1.27 release](https://github.com/TR4W/TR4W-D12/releases/tag/v5.1.27) and its downloads. The 5.1.24–5.1.27 changes are now described as released. Updated the multi-op note to name protocol 9 in 5.1.27. This was an editorial release-status check; no package or station test was run.

## December 24, 2026 — What's new through the published 5.1.23 release

Refreshed the [What's new page](../features.md), homepage highlights and guide navigation against `RELEASE_NOTES.md`. At this check, the latest published GitHub release was 5.1.23; the newer entries were published the following day. This editorial update did not test application behavior or release packages.

Expanded the [4.x upgrade page](../features-since-4.md) and highlights for POTA N-fers, rover locations, reusable station equipment, the rotator window, K4 spectrum and Tailcat. Direct Flex and Kenwood LAN control and county-line contacts are described as continuing capabilities from 4.x. Corrected the current Tailcat guide to require matching network protocols; the published 5.1.23 build uses protocol 9.

## December 18, 2026 — 5.1.14 to 5.1.22

Reviewed RELEASE_NOTES.md from 5.1.14 through 5.1.22 against the guide as last deployed (December 6, 5.1.13), and checked the support-files, Digital window, member-number and import sources.

- Added [Send support files](../log/diagnostics.md#send-support-files), the [CW indicator, CT spacing and keyer timing](../station/cw.md#read-the-cw-indicator), [importing messages from a 4.x CFG file](../station/cw-messages.md#import-messages-from-a-tr4w-4x-cfg-file), and [finding old settings from the Setup Wizard](../start/ini-to-json.md#convert-from-inside-tr4w).
- Added the [Digital window](../station/fldigi.md#the-digital-window), [contests added since 5.1.13 and club member numbers](../operating/contests.md#contests-added-in-5114-to-5122), the [5.1.18 log-format and protocol change](../start/migration.md#version-5118-changes-the-log-format-and-the-network-protocol), the [read-only settings file offer](../start/files.md#a-read-only-settings-file), and [rotators and antennas](../station/radio.md#rotators-and-antennas).
- New screenshots are from a Windows test machine running a development build that reports 5.1.19 (a December 18 build made before the 5.1.20 to 5.1.22 version bumps), with demonstration data. That screenshot session did not capture the Digital window's received text or the Convert now offer, and did not use fldigi. A separate [real fldigi test](https://github.com/TR4W/TR4W-D12/issues/463) confirmed Escape and found a Ctrl+= resend problem; the shortcut was fixed for 5.1.26. That test did not qualify the complete operating workflow.
- At this December 18 review, the generated references had not been refreshed for these changes. The command and contest references were regenerated from the development tree on December 19; **CW TIMING LOG**, **CW CT SPACING**, and **MY MEMBER NO** now appear in the command reference.

## December 6, 2026 — getting started

- Replaced the version-choice page with a short path from the [current downloads](../start/version.md) through a first practice contact.
- Checked the published 5.1.13 release assets for Windows x64, Linux x86-64, Raspberry Pi aarch64, and separate Apple Silicon and Intel Mac builds. Updated the [installation instructions](../start/install.md) and removed outdated preview labels from the beginner path.
- The contact-entry sequence comes from the [CWOPS walkthrough](https://github.com/TR4W/TR4W-D12/blob/main/docs/TR4W-for-CWOPS.md). This documentation edit did not install packages or test a physical station. The detailed feature and generated reference pages retain their 5.1.0 review scope.

## November 22, 2026 — 5.1.0

- Documented [protocol 5 upgrades and catch-up](../station/network.md), [schema upgrades](../start/migration.md#upgrade-an-existing-5x-database), and [full-disk recovery and station corrections](../log/restore.md).
- Refreshed Windows paths, first-run setup, live data reload, station integrations, and band-map and multiplier controls.
- Added [call-window commands](../operating/keyboard.md#run-a-call-window-command), [message syntax](../station/cw-messages.md#message-commands), rover operation, and current contest and export behavior.
- Regenerated the settings, lifecycle, radio, contest, and language references from `v5.1.0` (`4a0707be1`). The settings index covers 321 accepted names, and the contest list includes entries registered by ID.

## November 8, 2026 — 5.0.37 and marked source additions

Reviewed RELEASE_NOTES.md and CHANGES.md against the previous 5.0.26 baseline, using source through **48806af1**.

- Added [Preferences guidance](../start/preferences.md) and [contest additions and rule checks](../operating/contests.md).
- Replaced obsolete singleton-logger instructions with the editable grid, Save/restart rules, queue status, provider fields, and operation limits.
- Corrected backups: local snapshots work without an external destination; optional copies run in the background; the interval counts newly logged records.
- Corrected ADIF import transaction semantics, restore guidance, and export filenames.
- Updated contest creation/reopening, per-radio polling, keyboard guidance, and translation notes.
- Marked protocol-2 networking, Sweepstakes history downloads, multiplier targets, Cloudlog/Wavelog, and ACLog as Unreleased source features.

The generated inventories remain historical snapshots. The command-reference generator correctly refused vocabulary drift; updating its inventory/extraction is a separate maintenance task. Strict offline and hosted site builds passed, including navigation and anchor validation. This review did not install release packages or run hardware/live-service tests.

The September entry below records its historical scope; its then-unmerged contest work has since landed.

## September 29, 2026 — 5.0.26

Reviewed main-branch changes from `24f06a3` through `3753d2ba`, and checked the published 5.0.26 assets.

- [Installation](../start/install.md): Apple Silicon `.pkg`, `.dmg`, and archive choices; signed/notarized packages; the installer does not include `tr4wserver`.
- [Radio operation](../station/radio.md): Icom authentication recovery, session renewal, radio-specific band stepping, and corrected 1.25 m / 33 cm / 23 cm classification.
- [Radio windows](../operating/radio-windows.md): persistent, independent connection-status panels; matching cluster/network guidance.
- [Keyboard](../operating/keyboard.md): menu shortcut display, focused editing, autosend, and tool-window key handling.
- [Diagnostics](../log/diagnostics.md): append-only logs, quieter DEBUG output, and matching crash symbols.
- [INI migration](../start/ini-to-json.md): explicit legacy source paths and scope limited to existing settings, rather than a requirement for new native-platform users.
- [Testing](../theory/testing.md): recorded Icom soak results and new regression coverage.

The generated settings, radio, contest, and language inventories retain their original source provenance. The reviewed main-branch changes do not add inventory entries. This update does not merge application code into the documentation branch.

The separate local `contestFactory` work through `20943bc1` is newer than published main. Its contest/scoring changes are not described as released 5.0.26 behavior. They need a follow-up documentation review when that development line becomes the guide's target.

Installer-design and setup-wizard proposals were distinguished from implemented behavior. This update did not run an installer or perform on-air tests.
