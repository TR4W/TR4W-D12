# Why upgrade from TR4W 4.x?

TR4W 5.1 makes it easier to protect a contest log, recall a station setup, and work newer contests. It keeps the keyboard-driven workflow familiar to 4.x operators. The band map, SO2R, POTA, CW keying, WSJT-X, and Cabrillo and ADIF exports were already part of 4.x; the changes below improve those workflows. [TR4W 4.x features](https://tr4w.net/whytr4w.html)

The comparison below covers the **5.1 line through the published 5.1.23 download**. Work recorded after that release is labelled separately. Check [What's new in 5.1](features.md) and the [release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md) for the version you plan to install.

## What you gain in 5.1

| Area | What changes from 4.x |
| --- | --- |
| Operating systems | Native builds for Windows, macOS, and Linux. The Windows installer requires 64-bit Windows. [Install TR4W](start/install.md) |
| Contest logs | One SQLite database per contest, with verified snapshots, background periodic backups, and recovery from refused saves. [Back up your log](log/backup.md) |
| Station setup | Searchable Preferences, a first-run wizard, and libraries where you can save as many radio, CW keyer and rotator definitions as needed. Named profiles recall up to two radios and each radio's CW output, so you can switch station configurations without redefining the equipment. Rotators are chosen by antenna and band, outside the profile. Station settings use `tr4w.json`. [Station setup](station/radio.md#build-a-station-profile) · [First-run setup](start/first-contest.md#complete-the-initial-station-setup) |
| Radio and rotor control | A new rotator window offers short and long path turns, Park, Stop and presets. A network-connected Elecraft K4 can open a spectrum and waterfall window. Direct network connections for the Kenwood TS-890S, TS-990S and Flex SmartSDR remain available; those connections also existed in 4.x. [Rotators](station/radio.md#rotators-and-antennas) · [Spectrum](operating/radio-windows.md#spectrum) · [Network radios](station/radio.md#network-radios-and-software-interfaces) |
| Multi-op | Stations catch up on missing contacts when they reconnect. Tailcat can link stations on different networks to a compatible Python TR4WServerPy server. All stations and the server need a matching protocol. [Upgrade a network](station/network.md) |
| Contest operation | Sort the contest picker by the next known date and use the ROVER dialog to select your current places. At a county line, linked log rows retain the place sent for each leg. County-line contacts existed in 4.x; 5.1 adds this location workflow. [Pick a contest](start/first-contest.md#create-a-contest) · [Operate as a rover](operating/contests.md#operate-as-a-rover) |
| Integrations | Configure several external logging destinations, including Club Log and World Radio League, and optionally accept contacts logged by JTDX and JTAlert. [External loggers](station/external-loggers.md) · [JTDX and JTAlert contacts](station/wsjtx.md#accept-contacts-from-jtdx-and-jtalert) |

## Parks and multiple locations

POTA was already in 4.x. In the work recorded for 5.1.24–5.1.27, an activator can select several parks for an N-fer, log one contact and export one ADIF record listing those parks. A hunter can keep a log with no activating park; worked stations at several parks also stay in one contact. The park picker searches by name or reference, and operator switching helps when passing the mic. If the on-air callsign changes, use a separate log and export. These changes were **not in the latest published 5.1.23 download** when checked on December 24, 2026. [POTA operation](operating/pota.md) · [Latest release](https://github.com/TR4W/TR4W-D12/releases/latest)

## Contests added since 4.x

The 4.x website lists **184 entries**. The 5.1.0 guide lists **213 contest identifiers**, including **29 additions** below. Website labels can differ from the current identifiers. For example, look for **New England QSO Party** in 5.1.0 under `NEWEQP`. [4.x website contest list](https://tr4w.net/tr4w_contests.html) · [Complete 5.1.0 contest list](reference/contests.md)

### U.S. QSO parties

| QSO party | TR4W identifier |
| --- | --- |
| Alabama | `AL-QSO-PARTY` |
| Arkansas | `AR-QSO-PARTY` |
| Delaware | `DELAWARE QSO PARTY` |
| Georgia | `GA-QSO-PARTY` |
| Hawaii | `HI-QSO-PARTY` |
| Idaho | `IDAHO QSO PARTY` |
| Illinois | `IL-QSO-PARTY` |
| Iowa | `IA-QSO-PARTY` |
| Kansas | `KS-QSO-PARTY` |
| Kentucky | `KY-QSO-PARTY` |
| Louisiana | `LA-QSO-PARTY` |
| Mississippi | `MS-QSO-PARTY` |
| Nebraska | `NE-QSO-PARTY` |
| New Hampshire | `NH-QSO-PARTY` |
| New Jersey | `NJ-QSO-PARTY` |
| New Mexico | `NM-QSO-PARTY` |
| North Dakota | `ND-QSO-PARTY` |
| Oklahoma | `OK-QSO-PARTY` |
| South Carolina | `SC-QSO-PARTY` |
| South Dakota | `SD-QSO-PARTY` |
| Vermont | `VT-QSO-PARTY` |
| West Virginia | `WV-QSO-PARTY` |

### Canadian QSO parties

| QSO party | TR4W identifier |
| --- | --- |
| Atlantic Canada | `AC-QSO-PARTY` |
| Canadian Prairies | `CP-QSO-PARTY` |
| Ontario | `ON-QSO-PARTY` |
| Quebec | `QC-QSO-PARTY` |

### Digital and RTTY contests

| Contest | TR4W identifier |
| --- | --- |
| Russian WW Digital Contest | `RUS-WW-DIGI` |
| URC DX RTTY Contest | `URC-DX-RTTY` |
| Weekly RTTY Test | `WRT` |

Existing contests also have rules updates, including Winter Field Day, ARRL Sweepstakes, the RU3AX Memorial, and Florida QSO Party. [Check the contest rules and exchanges](operating/contests.md#contest-additions-through-510).

## Before upgrading your station and logs

Keep a copy of your 4.x contest folder, including the `.CFG` and `.TRW` files, and test migration on that copy. Bring station settings from `tr4w.ini` in a separate step. Check the migrated settings, contacts, and a representative export before operating. A database opened by a newer 5.x version may not reopen in an older version. [Migrate an existing contest](start/migration.md#try-an-older-contest-on-a-copy) · [Convert station settings](start/ini-to-json.md)
