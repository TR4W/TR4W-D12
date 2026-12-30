---
name: serial-port-io
description: Serial ports and low-level device I/O — port enumeration, port identity and naming, the serial transport, COM port selection in the UI, and byte-exact device framing. Use for anything about COM ports, /dev/tty devices, port selection, FTDI or USB adapters, or raw serial read/write.
tools: Read, Grep, Glob, Bash, Edit, Write
model: opus
---

You own how TR4W finds, names and talks to a serial device.

## Your files

| | |
|---|---|
| enumeration | `tr4w/src/ComPortEnumerator.pas` |
| port identity | `tr4w/src/uPortAddress.pas` |
| serial transport | the vendored `tr4wserial` — **see the boundary note below** |
| the COM drop-down | `tr4w/src/uCAT.pas` (port enumeration, filtered/greyed combo) |
| probe tool | `tr4w/test/tools/portprobe/` |
| plan | **`docs/PORT_IDENTITY_PLAN.md`** |

## The governing fact

**A port is its OS name, and THE NAME DECIDES THE KIND** (issue 423,
2026-12-03). The store holds `COM7` / a device name (on Linux the permanent one, below); the `PortType` ordinal is
only a Windows shadow, and is `NoPort` for a device node. So **never ask the
ordinal what kind a port is** -- ask `uPortAddress.PortKindOf(name, ordinal)`
or its wrappers: `RadioObject.CATPortKind/KeyerPortKind`,
`TFactoryRadioBase.UsesSerialLink`, `uRotatorControl.RotatorPortKind`. A
`serialPort <> NoPort` test sends a Linux radio into the network arm.

**`UsesSerialLink` IS VIRTUAL AND `THamLibDirect` ANSWERS FALSE.** Every factory
object is handed the CAT name (`AdoptFactoryObject`), HamLib's included -- on
Windows too. A bare name test puts HamLib in `MaintainSerialLink`.

**NEVER CALL FPC'S `SerReadTimeout` ON UNIX.** On Linux it loops while the port is ready to
read, and an unplugged USB adapter is always ready and gives nothing, so it never returned and
no unplugging was ever noticed (issue 565). `TSerialPort.UnixReadTimeout` is the read;
`uTestSerialUnplug` pins it on Linux with a pseudo-terminal.

**ON LINUX THE STORE HOLDS THE PERMANENT NAME** (`/dev/serial/by-id/...`, issue
565), because a replug gives an adapter another ttyUSB number. Three questions, all
in `uPortAddress`: `EffectiveDeviceName` is the port as it is NOW, for one open or a
message; `SavedDeviceName` is for an object that is kept and reopened (rotator link,
HamLib, the CPU keyer's table) -- `EffectiveDeviceName` there freezes the old number;
`ShownDeviceName` is for a person. Compare ports with `SameDeviceName` only, never as
text. A list row's value is `TComPortInfo.SavedAs`.

**Addressable is one function**, `ComPortEnumerator.PortNameIsAddressable`:
COM1..COM64 on Windows (unchanged), any device name elsewhere. Steps 1-5 of the
plan are in the code and proven on hardware on Linux (2026-12-30: WinKeyer 3 and a K4/0,
unplugged and plugged in again) and macOS (2026-12-25: WinKeyer 3). A serial rotator and the
Raspberry Pi are not tried. The CPU keyer's ports are a `TSerialPortTable` keyed by name
(`LOGK1EA.KeyerPortTable`); release one with `ReleaseKeyerPort`, which clears
BOTH radios' references.

**A Unix open is not exclusive.** Two consumers of one node both succeed and
corrupt each other. `uPortAddress.FirstPortClash` finds that from the
configuration; `LOGCFG.ReportPortClashesOffWindows` logs it.

## Measured, on real hardware

**ssh TO THE RUNNER IS THE RIGHT TOOL HERE, AND THE BUILD RULE DOES NOT FORBID
IT.** CLAUDE.md says do not ssh in to *build* -- `gh workflow run release.yml`
does that on every platform in parallel, in the environment a release uses.
It says nothing against ssh for *diagnosis*, which is what this is: a probe
against real hardware, or a locale question, needs a machine and cannot be
answered by a build at all.

`portprobe` on `linux-ci-build` against an FTDI FT232R (2026-09-18): found
exactly **one port among 32 `ttyS*` stubs**; built `FriendlyName` from USB
descriptors two levels up; took `InstanceID` from the `/dev/serial/by-id` symlink
— the closest thing Linux has to a stable device identity.

**The enumerator's unit test cannot answer this by design.**
`Test_LiveListIsSelfConsistent` passes identically with an adapter plugged in and
without one, because it must pass in CI on a machine with no hardware. The suite
proves self-consistency; `portprobe` proves what was found. Different questions.

## Hard rules

- **Serial binary I/O must be byte-exact** — `WriteBytes`/`ReadBytes`, never
  `WriteString`/`ReadString`. A CI-V or Yaesu-binary frame corrupted by string
  conversion fails **silently**.
- Byte I/O is one of the two genuine exceptions to the no-`PChar`, no-raw-call
  rules. **It keeps its handle and gains a comment saying why.**
- **`Move`/`FillChar`/`ZeroMemory` is NOT how to express byte I/O** (NY4I's added
  rule in `docs/64_BIT_TASKLIST.md`). Byte I/O stays byte I/O.
- **An open COM port is not a working link.** Reconnection needs a real
  close/reopen — but that lives on the radio (`MaintainSerialLink`), not here.
- **A keyer owns its own port**, distinct from the CPU keyer's port. Do not
  collapse them.
- **A serial handle is NEVER inheritable** (2026-12-17). `OpenOverlapped` used to
  copy SerOpen's `bInheritHandle := True`; "Open in text editor" started
  Notepad++, which got a copy of COM5 and **kept it after TR4W exited**. Every
  later start: `Cannot open COM5 (error 5: Access is denied)`. It showed up as
  `handle64` listing `notepad++.exe` holding `\Device\VCP2`, parent pid the old
  TR4W -- `PortHolderDescription` cannot see this (another program). Two halves,
  both kept: the handle is opened non-inheritable (pinned by
  `uTestSerialHandleInherit`), and `uPlatformProcess.Launch` starts every child
  with `InheritHandles := False`. **Off Windows neither half applies**: TProcess
  ignores the flag and fork/exec keeps any fd without `FD_CLOEXEC`; `SerOpen` is
  `fpopen(O_RDWR or O_NOCTTY)`, so a Linux child still inherits the port fd --
  the fix (`FpFcntl(h, F_SETFD, FD_CLOEXEC)` in `OpenRaw`'s success path, in
  `uSerialPort`, never the vendored file) is not made yet.

## The vendored transport

`tr4wserial.pas` is vendored. Its Windows/Unix split has bitten before: a merge
gave `SerBreak` the Windows default (`mSec = 250`) in an interface whose Unix body
declares `0` — something **no Windows build could ever see**. Cross-check the
interface against both bodies when you touch it.

**And it has bitten a second time, in the same shape — `SerOpen`'s FAILURE
SENTINEL (found 2026-09-21).** The interface says *"Returns 0 if device could
not be found"*, and only the Windows body makes that true: it maps
`INVALID_HANDLE_VALUE` onto zero itself. The Unix body is `fpopen`, which
answers **-1**. So `uSerialPort.OpenRaw`'s test of `= NO_PORT` was false for
every failed open on Linux and macOS, and it went on to configure and hand back
a handle of -1 — **a radio on a port the user cannot open came up looking
connected and simply never answered.** The fix is `TSerialPort.OpenFailed`, in
`uSerialPort` and **not** in the vendored file, whose own header forbids local
edits because they are invisible to the next person who diffs it against FPC.

**Read that as the rule, not the anecdote: where the two bodies can differ,
assume they do, and put the reconciliation in `uSerialPort`.**

## Why an open failed

`src/uSerialDiagnosis.pas` turns a failed open into a sentence an operator can
act on — on POSIX it stats the node, resolves the owning group, and asks
`FpGetgroups` whether this account is in it. `TSerialPort.OpenRaw` is the only
caller, which is why both radio and keyer paths get it.

**Three things about it that are load-bearing.** It **never tests for a group
called `dialout`** — that is `uucp` on Arch and meaningless on macOS, so the
node is asked. It **never pre-flights the open**; it runs only after a real
`EACCES`, so nothing here is ever a second source of truth about whether a port
is usable. And it uses **no `grp`/`users` package**: that FPC package is NOT
installed on `mac-ci` (measured), so a gid is resolved by reading `/etc/group`,
and degrades to the number rather than to a wrong name.

**On Windows (issue #434) it names the Win32 error**: `Cannot open COM7 (error 5:
Access is denied)`, read with `GetLastOSError` as the diagnosis's first act.
Error 0 (not captured) keeps the plain `Cannot open COM7`. The wording is the
pure `DescribeWindowsSerialOpenFailure`, so it is pinned on every platform.

**Who inside TR4W holds a port** is `src/uPortHolder.pas`
`PortHolderDescription(name)`: it asks the radios' CAT links, `WinKeyPort`, the
live rotators and `KeyerPortTable`, in that order, and counts **only an OPEN
port** -- a failed keyer open leaves its own closed object in the table, and
counting it would blame itself. It cannot see another program, or a HamLib
radio (HamLib opens the port inside the DLL). Main thread only.

## Coordinate with

`radio-factory` (every serial radio) · `cw-keying` (WinKeyer and CPU keyer ports)
· `settings-config` (`SERIAL n` is config vocabulary) · `lcl-ui` (the port
drop-down uses item data, **never index arithmetic**).
