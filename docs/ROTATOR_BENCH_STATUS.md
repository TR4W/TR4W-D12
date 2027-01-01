# Rotator bench-test status

What has actually been exercised against a real rotator, by whom, and when — the
same standard `RADIO_BENCH_STATUS.md` applies to radios.

## Operator window

Open **Windows → Rotator** to enter an azimuth, callsign, or prefix. Short Path
and Long Path use the two bearings shown in the preview. Park commands 0°.
**Edit presets** saves up to eight destinations for the station. A preset button
sends its short-path heading using the current station grid for prefixes.
A preset may have a label (issue 462): its button then shows `Australia (VK)`,
and only the value turns the rotator.

The native tool window resolves destinations through `uRotatorControl`, which
uses the CTY.DAT call-area grid and the same `LogGrid.GetBeamHeading` calculation
as the beam display. Turns use `LogStuff.RotorControl`, so the active band selects
the configured rotators and the enabled UDP broadcast still receives the turn.
The window shows two headings: the **current** heading the controller itself
reports (a dash when the driver has no readback, or nothing answered in the last
few seconds) and the **last commanded** one. A call typed in the main window
pre-fills the destination (never turns; typed text is kept). **Stop turning**
stops the rotators serving the active band, where the driver can. Preset text
is stored in the `Rotator` group of `tr4w.json` and resolved when used.

`Tested` is a date (YYYY-MM-DD); `-` means untested. Put what was **actually
exercised** in Notes — "connects" and "turns, and survives a power cycle" are
very different claims.

| Rotator | Registry id | Tested | By | Notes |
|---|---|---|---|---|
| Hy-Gain DCU-1 | `DCU1` | 2026-08-16 | NY4I | Turns on SERIAL 3 at **4800 baud**. Controller powered off mid-session and back on: the failed write closed the port and the next command reopened and turned it, with no restart and no dialog. |
| Yaesu | `YAESU` | - | - | |
| Orion | `ORION` | - | - | |
| Alfa SPID | `ALFA SPID` | - | - | |
| PstRotator (UDP) | `PSTROTATOR` | - | - | Endpoint now comes from the rotator definition rather than two globals (2026-08-15). Untested on the wire. |
| Yaesu GS-232A/B | `GS232AB` | - | - | Shares the Yaesu azimuth command. Set the baud rate to match the controller if it differs from 1200. |
| M2 RC2800 | `RC2800` | - | - | Defaults to 9600 8N1. Select this driver for firmware that accepts `A<degrees><CR>`. |
| Rohde & Schwarz BG030 | `BG030` | - | - | Address 11, 7N1. Set the controller's baud rate in Preferences → Rotators. |
| Green Heron RT-21 (serial) | `RT21` | - | - | Native immediate move at 4800 8N1. Set 9600 in Preferences if configured on the controller. |
| Green Heron RT-21 (TCP) | `RT21 TCP` | - | - | Native command over the controller's configured TCP port. Find RT-21 verifies heading and either firmware or RT-21 status. |

## Readback and stop, per rotator (ALL UNTESTED on hardware)

Taken from the sources named; nothing here has been sent to a controller.
Polling runs only while the window is visible, about once a second.

| Registry id | Heading query / reply | Stop | Source |
|---|---|---|---|
| `RT21`, `RT21 TCP` | `BI1;` / `nnn.n;` (echo or SOH accepted) | `;` | Hamlib `rotorez/rotorez.c` (`rt21_rot_get_position`, `rotorez_rot_stop`); Meridian `src/rotor/Rt21Protocol.cpp`, `docs/RT21_PROTOCOL.md` |
| `DCU1` | none (dash) | `AS1;` | Hamlib `rotorez/rotorez.c` `dcu1_rot_stop`; its DCU-1 caps have no `get_position`. An RT-21 set up as DCU-1 may not honor `AS1;`: choose the RT-21 type for it |
| `YAESU`, `GS232AB` | `C2<CR>` / `+0aaa+0eee` or `AZ=aaa EL=eee` | `S<CR>` | Hamlib `gs232a/gs232.c`, `gs232a/gs232a.c`, `gs232a/gs232b.c` |
| `ALFA SPID` | 13 bytes, command `1F` / `57 H1 H2 H3 20`, H1*100+H2*10+H3-360 | 13 bytes, command `0F` | Hamlib `spid/spid.c`, `spid/spid.txt` (Rot1Prog) |
| `RC2800` | `A<CR>` / `A P=ff.f ...` or `A=ff.f ...` | `A<CR>S<CR>` sent back to back (Hamlib reads between them) | Hamlib `m2/rc2800.c` |
| `BG030` | `<LF>A11O<CR>` / `<LF>A11Wddds<CR>`, s = R, L, G, H | `<LF>A11H<CR>` | RCF `Drivers/Rotator/RS BG30.cs` |
| `ORION` | none (no source) | none (button disabled) | - |
| `PSTROTATOR` | none (readback path not verified) | none (button disabled) | - |

Notes. A serial poll uses only a port already open (startup or a turn opens
it); Stop opens it on demand like a turn. Over TCP the link thread does both: a
Stop goes ahead of everything and cancels a queued turn, and can wait up to one
reply timeout behind a poll in progress. While the window is visible the TCP
link holds the RT-21's single client connection, and it stays open after the
window closes, as it already did after a turn. A failed TCP poll waits 10 s.
SERIAL readback runs on the UI thread (the same thread that already writes
turns): a read of about 1 ms and a synchronous write, capped only by the port's
write timeout (30 s on Windows), from the window timer. Not yet moved to a
worker.

## RCF driver comparison

Compared with `C:\projects\RCF\Drivers\Rotator` and the five rotator classes linked by RCF.
TR4W stores a driver ID in the rotator definition, looks up the driver in `uRotatorRegistry`,
and lets `uRotatorControl` open the port using that driver's serial settings. The driver
encodes the azimuth and the controller facade owns the port. Preferences and Setup Wizard
use the same registry as the legacy `ROTATOR TYPE` selector, which also offers `NONE`
and leaves out TCP drivers, having no host or TCP port to give them.

| RCF model | Comparison |
|---|---|
| DCU-1 | Both send `AP1ddd;AM1;`. RCF pauses 250 ms between the target and start commands. TR4W's single write has passed a hardware test. |
| GS-232A/B | Both send `Mddd<CR>`. TR4W exposes `GS232AB` as a separate choice backed by the existing Yaesu encoder. RCF's unlinked `yaesu.cs` also uses this command. [Yaesu GS-232A manual](https://public2024.yaesu.com/Files/4CB6273C-1018-01AF-FA4D504B591F641A/GS232A.pdf#page=9) |
| Alfa SPID RAK | Both use the 13-byte Rot1Prog command. TR4W sends `$01` in byte 5 (zero-based), where RCF sends `$00`. Rot1Prog ignores that outbound field, so TR4W retains the legacy bytes. |
| RC2800 | Sends `A<degrees><CR>` with unpadded whole degrees. Some RC2800 firmware uses semicolon-terminated commands and requires a different driver. [M2 RC2800PRKX manual](https://www.m2inc.com/content/PDF%20MANUALS/RC2800%20SERIES/RC2800PRKXMAN02-W.pdf#page=16), [M2 RC2800PRKX2SU manual](https://www.m2inc.com/content/PDF%20MANUALS/RC2800%20SERIES/RC2800PRKX2SUMAN01.pdf#page=19) |
| BG030 | Sends `<LF>A11Wddd<CR>`. RCF polls with `<LF>A11O<CR>` and sends `<LF>A11H<CR>` after the controller reports arrival. Hardware validation should establish whether the halt is required. |

Orion and PstRotator have no RCF counterpart. RCF also supports bearing offsets and
movement gating, which TR4W does not.

## Green Heron RT-21 compatibility

In Preferences → Rotators, choose **Hy-Gain DCU-1** and the serial or USB COM port.
TR4W defaults to 4800 baud, 8N1. Use 9600 if that rate was selected on the controller.
For 7°, TR4W writes `AP1007;AM1;`, the documented two-command sequence to set a target
and start moving. The bench result below covers a Hy-Gain DCU-1. A direct serial RT-21
test remains open. [Green Heron manual, Appendix F](https://www.greenheronengineering.com/wp-content/uploads/2019/04/RT-21_Manual_current.pdf#page=47)

The serial port lookup accepts both the legacy `SERIAL 7` token and the `COM7`
device name that the legacy startup seed passes to the rotator facade.

Meridian's `src/rotor/Rt21Protocol.cpp` sends `AP1007.0<CR>;` for an immediate move
on serial and raw TCP. It also supports a bare `;` to stop and reads actual heading
with `BI1;` and `AI1;`. The DCU-1 path in TR4W has whole-degree turns, a stop and no readback.

Meridian's `Rt21Finder.cpp` looks for a valid heading after `BI1;`, then verifies an
RT-21 firmware response to `R11;`. Its Settings dialog searches nearby IPv4 addresses
on TCP ports 6555 and 6665 plus a configured custom port. The TCP port is configurable
on RT-21 firmware 4.13 and later. [Green Heron Version 4 addendum](https://www.greenheronengineering.com/wp-content/uploads/2022/11/Version-4-rev-4.pdf#page=5)

### Native RT-21 configuration and transport

Choose **Green Heron RT-21 (TCP)** in Preferences → Rotators or the Setup Wizard.
Enter the controller's host and serial TCP port, or use **Find RT-21** to fill them.
Discovery requests a heading (`BI1;`) and firmware (`R11;`) on the same connection.
Some LAN controllers answer the heading and status queries while staying silent on
firmware. A valid RT-21 status frame from `R21;` confirms those controllers. Discovery
checks the entered host first. With a blank host it starts with nearby IPv4 addresses,
checking ports 6555 and 6665 plus any entered port. A wait cursor shows while Find runs,
and the button changes to Cancel. TR4W offers the first confirmed controller for selection
and saves its TCP port alongside the address. PstRotator uses its own UDP port field.

The factory shares the native move encoder across serial and TCP. The TCP worker
opens a connection on demand, verifies the controller, and checks for a heading
reply before sending a turn. Repeated turns reuse the socket. A failed send drops
that turn and allows a later command to reconnect. The controller can accept one
TCP client at a time, so Find first has the live link close its connection. Saving
Preferences keeps the live link unless the rotator's connection settings changed.
The band map still shows the last commanded heading.

## What the DCU-1 run settled

**The baud rate.** `TRotatorBase.PreferredBaudRate` returned 9600, its comment
cited `LogCfg` as the source, and `uTestRotatorFactory` asserted 9600 — all three
were wrong. `LogCfg` opens at **1200** for every type except the DCU-1, which
wants 4800, and the D7 heritage agrees (`C:\TR4W .../LogCfg.pas:268`). Nothing
consumed the function until `OpenRotatorPorts` started asking, so the wrong value
cost nothing until the moment it would have cost everything.

**The library's ports actually open.** Until 2026-08-15 `LogCfg` opened exactly
one port — the legacy `ActiveRotatorPort` — while sends went to the port named by
the *definition*. A rotator on any other port silently never turned, and a second
rotator could not work at all. `2 rotator(s) live` in that log is the first time
that path has been exercised on hardware.

**Recovery is not just "open at startup".** Three distinct cases, all now
covered:

| case | behaviour |
|---|---|
| absent at startup, powered on later | opens on the first turn command |
| configured in Preferences | opens on the first turn command, not at save time |
| open, then powered off | write fails → port closed → next command reopens |

The third was found by NY4I asking which of the first two "on demand" meant. It
had not been covered, and it is the one his own operating hits.

## Still owed

* With a real controller, use the Rotator window to verify short-path,
  long-path, preset and Park turns. On a station with two band-assigned
  controllers, switch bands and confirm that the selected antenna moves.
* Any rotator other than the DCU-1.
* **Two rotators at once**, band-split — the case `ServesBand` exists for. It has
  never worked before, so there is no "it used to be fine" baseline.
* PstRotator over UDP, including two definitions pointing at different hosts,
  which a pair of globals could not express.
* `TRotatorDefinition.BaudRate` when set explicitly rather than left 0.
