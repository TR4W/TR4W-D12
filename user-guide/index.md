---
title: TR4W — Cross-platform contest logging
hide:
   - navigation
   - toc
---

<div class="tr4w-home" markdown>

<section class="tr4w-hero" markdown>

<div class="tr4w-eyebrow">Rooted in TRLOG. Ready for your next contest.</div>

# Stay on the air.<br>Keep your rhythm.

<p class="tr4w-intro">TR4W brings keyboard-driven contest logging to <strong>Windows, macOS and Linux</strong>. Work the exchange, find the next multiplier, and keep your station connected.</p>

<div class="tr4w-actions" markdown>

[Find your download](#get-tr4w){ .tr4w-button }
[Explore the operator guide →](guide.md){ .tr4w-text-link }

</div>

<p class="tr4w-fine">Free and open source. Native desktop builds. One application, with a choice of interface language.</p>

<div class="tr4w-signal" aria-hidden="true"><span>CQ TEST</span><strong>TR4W<span> / 5</span></strong><span>CALL · EXCHANGE · LOG · NEXT</span></div>

</section>

<div class="tr4w-ribbon"><span>Keyboard first</span><span>Native on Windows, macOS and Linux</span><span>Built by radio amateurs</span></div>

<section class="tr4w-section" markdown>

## What's new in TR4W 5.1 { #whats-new }

These highlights cover published releases through **5.1.23**, the latest download checked on December 24, 2026. [Check the latest release](https://github.com/TR4W/TR4W-D12/releases/latest) for newer packages.

Moving from 4.x? [Why upgrade](features-since-4.md) covers reusable station profiles, the rotator window, K4 spectrum, rover locations, multi-op and the steps to bring your logs forward.

<div class="tr4w-features" markdown>

<div markdown>

### Work Digital modes

Use fldigi or MMTTY for Digital messages. The Digital window shows received text and helps fill the callsign or exchange fields.

[Digital window and fldigi](station/fldigi.md)

</div>

<div markdown>

### See how CW is sent

The CW indicator names the active keyer. DTR/RTS timing is steadier, and CT Spacing is available for the computer keyer.

[CW setup](station/cw.md) · [Program messages](station/cw-messages.md)

</div>

<div markdown>

### Work more contests

Try BARTG HF RTTY, BARTG January Sprint, or Marconi Club QSO Party Day. Existing contests received rule and exchange updates.

[Contest updates](operating/contests.md)

</div>

<div markdown>

### Protect and inspect logs

Help can bundle support files and a safe log snapshot. Review the log-format and multi-op protocol changes before an older station joins a network.

[Send support files](log/diagnostics.md#send-support-files) · [Upgrade notes](start/migration.md#version-5118-changes-the-log-format-and-the-network-protocol)

</div>

<div markdown>

### Move an older station forward

The Setup Wizard can find an old `tr4w.ini` in a folder you choose. Download the build for your platform, including 64-bit Raspberry Pi.

[Find old settings](start/ini-to-json.md) · [Install TR4W](start/install.md)

</div>

<div markdown>

### See what is on main next

The release notes describe multi-park POTA activations on `main`: one N-fer contact and one ADIF record, plus a park picker and operator switching. Versions 5.1.24–5.1.27 were not published downloads at the December 24 check.

[POTA operation](operating/pota.md) · [Release notes](https://github.com/TR4W/TR4W-D12/blob/main/RELEASE_NOTES.md)

</div>

</div>

[Read the 5.1 highlights and upgrade notes](features.md) · [Why upgrade from 4.x?](features-since-4.md)

</section>

<section class="tr4w-connected tr4w-section" markdown>

<div class="tr4w-eyebrow">Beyond the contest log</div>

## Your contacts. Your logbooks.

Send contacts to **DXKeeper, World Radio League, Club Log, QRZ Logbook, Cloudlog / Wavelog, and N3FJP ACLog**. Configure multiple destinations, check delivery status, and resend contacts to a selected logger. Create a World Radio League logbook from its logger row. **Log4OM** receives new contacts through TR4W's UDP broadcast.

Each connection has its own capabilities. Cloudlog / Wavelog and ACLog currently receive new contacts; changes to contacts already sent need manual correction in those logbooks. QRZ and ACLog still need live-service verification in the reviewed source.

[Compare connections and setup requirements →](station/external-loggers.md)

<div class="tr4w-more" markdown>

**And when the station grows:** explore [multi-station networking](station/network.md), [SO2R operation](station/so2r.md), [online scores](station/online-scores.md), and [POTA® park-to-park logging](operating/pota.md).

</div>

</section>

<section class="tr4w-section" id="get-tr4w" markdown>

<div class="tr4w-eyebrow">Get on the air</div>

## Choose your desktop.

The latest TR4W release has native downloads for Windows, macOS, Linux and Raspberry Pi. Choose the package for your operating system and CPU.

<p class="tr4w-latest-line" aria-live="polite" hidden></p>

<div class="tr4w-platforms" markdown>

<div class="tr4w-download" data-platform="windows-x64" markdown>

### Windows

The current 5.x line targets **64-bit Windows**. For a 32-bit Windows station, keep using 4.x.

<div class="tr4w-download-files" markdown>

[Download from the release page](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }

</div>

[Windows installation →](start/install.md)

</div>

<div class="tr4w-download" data-platform="macos-aarch64" markdown>

### macOS (Apple Silicon)

Native **Apple Silicon** packages. Choose an installer or a disk image to suit your station.

<div class="tr4w-download-files" markdown>

[Download from the release page](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }

</div>

[macOS installation →](start/install.md)

</div>

<div class="tr4w-download" data-platform="macos-x86_64" markdown>

### macOS (Intel)

Native packages for **Intel** Macs.

<div class="tr4w-download-files" markdown>

[Download from the release page](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }

</div>

[macOS installation →](start/install.md)

</div>

<div class="tr4w-download" data-platform="linux-aarch64" markdown>

### Raspberry Pi

A **64-bit** archive for Raspberry Pi OS (Debian 13). New and lightly tested.

<div class="tr4w-download-files" markdown>

[Download from the release page](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }

</div>

[Linux installation →](start/install.md)

</div>

<div class="tr4w-download" data-platform="linux-x86_64" markdown>

### Linux

A native **x86-64** AppImage. Check its runtime requirements before installing.

<div class="tr4w-download-files" markdown>

[Download from the release page](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }

</div>

[Linux installation →](start/install.md)

</div>

</div>

<div class="tr4w-actions" markdown>

[Download the latest TR4W](https://github.com/TR4W/TR4W-D12/releases/latest){ .tr4w-button }
[Earlier 4.x downloads ↗](https://tr4w.net/){ .tr4w-text-link }

</div>

Check the assets attached to the release for platform availability; the file list is the authority. [Get started](start/version.md) and review the [CW platform notes](station/cw.md) before setting up a station.

</section>

<section class="tr4w-languages tr4w-section" markdown>

<div class="tr4w-eyebrow">One application. Your language.</div>

## At home at your station.

Choose the interface language in Preferences and restart TR4W. No separate language installer is needed. The source includes **21 translation catalogs plus English**.

<p class="tr4w-language-list">Chinese (Simplified) · Czech · Danish · Dutch · English · Finnish · French · German · Greek · Italian · Japanese · Korean · Mongolian · Polish · Portuguese · Portuguese (Brazil) · Romanian · Russian · Serbian · Spanish · Swedish · Ukrainian</p>

Translations are at different stages of review, and some text may fall back to English. Language choices in your installed build are authoritative.

[Language settings and translation contributions →](station/language.md)

</section>

<section class="tr4w-close tr4w-section" markdown>

## Made for the hobby.<br>Built with the community.

TR4W is free and open source, with a history that reaches back to N6TR's TRLOG. Read the code, report a problem, help translate, or join the conversation.

[Source & issues ↗](https://github.com/TR4W/TR4W-D12) · [Community ↗](https://groups.google.com/g/tr4w) · [About TR4W](about/tr4w.md)

</section>

</div>
