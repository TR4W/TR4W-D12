# What's new in TR4W 5.1

The latest [published download](https://github.com/TR4W/TR4W-D12/releases/latest) checked on December 24, 2026 was **5.1.23**. These highlights cover published changes after 5.1.0. For every fix and contest rule change, read the [release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md).

## Published since 5.1.0, through 5.1.23

### Digital operation

Use fldigi or MMTTY for Digital messages. The Digital window shows received text and lets you put a call or exchange into the entry window. Digital Enter messages and RTTY contest exports were updated. [Fldigi and the Digital window](station/fldigi.md) · [Release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md)

### CW and station control

The main window shows whether CW is sent through a WinKeyer, DTR, RTS, or CAT. DTR/RTS timing and CW speed handling improved, and CT Spacing is available for the computer keyer. You can import program messages from a 4.x CFG file. A new rotator window offers band-based selection, short and long path turns, Park, Stop and presets. [CW setup](station/cw.md) · [Program messages](station/cw-messages.md#import-messages-from-a-tr4w-4x-cfg-file) · [Rotators](station/radio.md#rotators-and-antennas)

### Contests, logs, and recovery

BARTG HF RTTY, BARTG January Sprint, and Marconi Club QSO Party Day joined the contest choices; several existing contests received rule and exchange corrections. Help can package support files with a safe log snapshot. TR4W reports an unwritable settings file or a lost radio link more clearly. [Contest updates](operating/contests.md) · [Send support files](log/diagnostics.md#send-support-files)

!!! warning "Log and multi-op upgrade"
    Starting with 5.1.18, the contest log format is version 17 and the multi-op protocol is version 9. A log opened in that format cannot be reopened by 5.1.16 or earlier, and every station and the server on a multi-op network must use the newer protocol. Back up before upgrading. [Log migration](start/migration.md#version-5118-changes-the-log-format-and-the-network-protocol) · [Multi-op upgrade](station/network.md)

### Setup and platforms

The Setup Wizard can find an old `tr4w.ini` outside the usual folder. TR4W also offers a 64-bit Raspberry Pi download, alongside Windows, Linux, and Mac builds; check the [latest release assets](https://github.com/TR4W/TR4W-D12/releases/latest) for what is available now. [Move from 4.x](start/ini-to-json.md) · [Install TR4W](start/install.md)

## Recorded after the latest published download

The [release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md) also describe 5.1.24–5.1.27 work on `main`. These changes were **not in the latest published download** when this page was checked on December 24. They include clearer backup failures, separate folders for logs, exports and reports, two-radio CW safety fixes, and WinKeyer recovery. [Files and folders](start/files.md) · [Release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md)

### POTA across multiple parks

An activator can search for and select several parks, log an N-fer as one contact, and send one ADIF record listing those parks. A hunter can leave the activating park empty; a worked station at several parks also stays in one contact. The operator control supports passing the mic. If the on-air callsign changes, keep a separate log and export for that callsign. [POTA operation](operating/pota.md)

## The 5.1.0 foundation

TR4W 5.1.0 added new contests and rover tools, more control over the operating window, and more reliable logging and multi-op reconnects. [See what changed since TR4W 4.x](features-since-4.md).

!!! warning "Before you upgrade"
    Multi-op stations need 5.1.0 clients and a protocol 5 server. Keep the old server log and the log from each station. TR4W also verifies a backup before upgrading an older 5.x contest database. [Multi-op upgrade](station/network.md) · [Contest log upgrade](start/migration.md#upgrade-an-existing-5x-database)

### Keep logging when a save fails

TR4W keeps unsaved entries on screen so you can retry. If the disk fills, free space and press **Enter**. Automatic backups run in the background. Use **Tools → Correct Station Facts** to fix a sent value, such as your zone, across eligible contacts. [Backups](log/backup.md) · [Log recovery and corrections](log/restore.md)

### See the exchange, spots, and multipliers

Resize the main window in both directions. The sent exchange appears above the call field. The remaining-multiplier windows distinguish worked multipliers from those that still need a backup contact and show repeat counts. The band map follows the radio's band and mode and has its own text size and colors. [Window appearance](operating/appearance.md) · [Multiplier windows](operating/multipliers.md) · [Band map](operating/bandmap.md)

Send a self-spot from **Control → Self-spot** or enable automatic self-spotting where the contest allows it. For supported contests, TR4W can also use a section or state in a spot comment to mark a needed multiplier. [Self-spotting](operating/dxcluster.md#self-spot-from-the-run-frequency) · [Spot-comment setting](reference/commands/a-d.md#cluster-spot-comment-multiplier)

### Run commands and program messages

Open **Tools → Commands** for actions you can also type in the call field. Function-key messages use braces for commands, including rover details and another station's frequency. Use a leading `$` inside the braces to direct a radio command to the inactive radio. [Call-window commands](operating/keyboard.md#run-a-call-window-command) · [Function-key messages](station/cw-messages.md#message-commands)

### Work the new contests and rover locations

5.1.0 adds the **Russian WW Digital Contest** (`RUS-WW-DIGI`) and the **Weekly RTTY Test** (`WRT`). It also updates Winter Field Day for 2027, RU3AX Memorial, and many QSO parties. Use the **ROVER** dialog to select your current places. At a county line, one contact creates linked rows that retain the place sent from each leg. [Contest updates](operating/contests.md) · [Rover operation](operating/contests.md#operate-as-a-rover)

### Recall station equipment and view spectrum

Keep reusable radio and CW keyer definitions. Named station profiles recall up to two radios and each radio's CW output. A network-connected Elecraft K4 can show a spectrum and waterfall window. Direct network control for the Kenwood TS-890S, TS-990S and Flex SmartSDR remains available as it was in 4.x. The rotator window described above arrived later in 5.1. [Station profiles and network radios](station/radio.md#build-a-station-profile) · [Spectrum](operating/radio-windows.md#spectrum)

### Connect radios, stations, and loggers

Use the native FLRig driver, improved Flex reconnection, an optional listener that accepts contacts logged by JTDX and JTAlert, and FT2 support. Multi-op stations catch up on missing contacts after reconnecting. Tailcat can reach a compatible Python TR4WServerPy across networks; the server and stations must use matching protocol versions. External loggers can resend QSOs, and you can create a World Radio League logbook from its logger row. [Radio setup](station/radio.md#network-radios-and-software-interfaces) · [JTDX and JTAlert contacts](station/wsjtx.md#accept-contacts-from-jtdx-and-jtalert) · [Multi-op and Tailcat](station/network.md#tailcat) · [External loggers](station/external-loggers.md)

### Refresh data and set up your station

TRMASTER and call history reload without restarting. More contests have downloadable call history. [Update reference data](start/data-updates.md)

On Windows, Program Files installations keep writable files under `%APPDATA%\TR4W`, and the Start menu links to the release notes. More controls have tooltips, the main callsign field in Preferences works with screen readers, and additional help translations are available as drafts. [File locations](start/files.md) · [Language and translations](station/language.md)
