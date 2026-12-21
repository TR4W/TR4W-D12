# TR4W

TR4W — Cross-platform contest logging
The TRLOG-descended contest logger for Windows, macOS and Linux.

Website available at https://tr4w.github.io/TR4W-D12/

**Operator guide:** https://tr4w.github.io/TR4W-D12/ — source in `user-guide/` on main. See [DOCS.md](DOCS.md) for local preview, pinned dependencies and publishing. Operating instructions cover 5.0.37 and marked Unreleased changes through 48806af1; generated reference inventories remain historical snapshots.

New to contesting? The big loggers are powerful — and intimidating enough that most newcomers give up and just use their everyday logger, missing dupe checking, spotting, and live scoring. TR4W takes the other path: type the exchange in plain order into one field, let the software handle CW and FT8 for you, and plug a modern radio straight into the network. Real contest features, none of the learning cliff. 

## Free and open-source.

We welcome you to check out the code. 

- Want to see how to send multi-cast UDP from a FreePascal/Lazarus app to WSJT-X? It's in the code. 

- Want to see how to talk to a Kenwood, Elecraft, Flex or Icom radio over the network? 

- What about statically linking to the hamlib C library? 

- Implementing a waterfall display from a K4, Flex, Icom? 

- What about code to automatically download the latest CTY.DAT or POTA parks file. 

  All there for the viewing. All here too...

The benefit of this project being open source is you get to not only see how the program works, but you can use it for your own projects. You are welcome to take pieces of our code for your own projects. Follow the terms of the GPLv3 (e.g., *put your changes back to the TR4W code in a pull request*) and it is customary to attribute the source material. We want to share what we have done here. Unlike too many open source projects, we do not feel like we can get the benefit of open source but still get to dictate the terms of how you use the software (beyond the GPLv3 license). We relied upon the community to help us develop this project. We're darn well going to let the community use it on their own terms. Isn't that what open source should be?  

And there will never be a priced component/subscription service/extra "pro tier" or myriad of other ways out there people try to make money on ham radio software. No one is using TR4W as a source of income--we're all set, thanks. 

We do this because we love programming, contesting and giving back to the ham community. That's it.

## Building on Linux

Verified on **Ubuntu 24.04** (Debian-derived) with FPC 3.2.2 and Lazarus 3.0.
Debian works the same way -- check which Lazarus your release ships, since only
3.0 has been tested.

### Dependencies

```sh
sudo apt install build-essential git fpc lazarus
```

That is enough to **build**. Two more are needed for the full check, and
neither announces itself, which is why they are listed rather than left to be
discovered:

```sh
sudo apt install libsqlite3-dev   # the contest log
sudo apt install xvfb             # only to RUN the tests on a headless box
```

| package          | why, and what its absence looks like                                                                                                                                                                                                                                           |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `fpc`            | the compiler. TR4W needs 3.2.2                                                                                                                                                                                                                                                 |
| `lazarus`        | the **LCL** -- the units, not the IDE. Without it: `Can't find unit Interfaces`                                                                                                                                                                                                |
| `libsqlite3-dev` | the log is SQLite. The runtime `libsqlite3.so.0` is usually already installed; FPC looks for the unversioned `libsqlite3.so` **symlink**, which only `-dev` provides. You get `Can not load SQLite client library "libsqlite3.so"` -- which names the library, not the package |
| `xvfb`           | the test binary links GTK2, so on a headless machine it dies with `Gtk-WARNING: cannot open display:` before running a single test. Run it as `xvfb-run -a ./tr4w_unit_tests_linux`. Not needed on a desktop                                                                   |

### Build

```sh
git clone git@github.com:TR4W/TR4W-D12.git
cd TR4W-D12
./tr4w/build/build-linux.sh
```

It discovers the toolchain, sets every unit search path, reads the version from
`src/Version.pas`, and runs four stages -- **app**, **unit tests**,
**tr4wserver**, **package** -- reporting each and, for any that fails, its first
error. When all four pass it writes
`build-out/dist/tr4w-<version>-<arch>.tar.gz`.

The Linux tarball includes `share/applications/tr4w.desktop` and matching
`share/icons/hicolor/*/apps/tr4w.png` files for desktop menus on x86_64 and
Raspberry Pi. Install those under a standard application-data location when
installing the tarball, and put its `tr4w` executable on `PATH` for the launcher.
The AppImage carries the same icon and desktop entry inside its image. The
macOS build generates `TR4W.icns` from the same tracked artwork for its `.app`.

Individual stages: `--app`, `--tests`, `--server`, `--package`, `--appimage`
(Linux x86_64 only), `--symbols`, `--list`. `--symbols` re-reads the FINISHED
artifacts -- the extracted tarball, the unpacked AppImage, the mounted `.dmg` --
and fails if the line information the compiler put in the binary is no longer
there; it is the only thing that would notice a `strip` or a `codesign` having
removed it.

**It also prints the gates that CANNOT run on Linux** -- ten lints needing
PowerShell, the UI field check that drives the Windows binary, and the PE
version and manifest checks that have no ELF equivalent. A build that skips a
gate is not a build that passed it, so the script says which.

### Checking one unit, or the whole tree

```sh
./tools/compile-native.sh MainUnit.pas    # one unit
./tools/compile-native.sh --tree          # MainUnit and everything it needs
./tools/compile-native.sh --every         # a census of every unit; SLOW
```

`--tree` is the one to reach for: FPC resolves the graph itself, so it walks the
tree once -- seconds. `--every` compiles each unit independently with the cache
cleared between them, which is minutes. What it buys for that price is finding
units nothing reaches any more.

~~`--all`~~ is **retired** (2026-09-11). It compiled a hand-maintained SUBSET
read out of a lint that no longer exists; the flag now says so and points at
`--tree`, which is a superset ordered by the compiler rather than by a list
somebody had to remember to update. This README listed it as "the pinned list"
until 2026-09-28.

**AND IF THE QUESTION IS "DOES THIS BUILD ON LINUX OR macOS", THE ANSWER IS CI,
NOT AN SSH SESSION.** These commands are for when you are already on the machine
and looking at something. To verify a platform, run the workflow: it builds them
all in parallel on the same runners and creates no release.

```
gh workflow run release.yml
```

### Raspberry Pi and other ARM boards

The scripts read the CPU from `uname -m`, so aarch64 (64-bit Pi OS) and arm
(32-bit) need no flag. **64-bit Raspberry Pi OS is built and unit-tested by CI**
on a Raspberry Pi 5 (the `build-pi` job), which produces a tarball. It is built on
Debian 13, so it needs that release's glibc or newer. The AppImage is x86_64
only. If the build does not find the distribution's Lazarus, set `LAZARUS_DIR`
to it, for example `/usr/share/lazarus/4.8.0`. **32-bit ARM is untested.**

## Building on macOS

Verified on **macOS 26 / Apple Silicon (aarch64)** with FPC 3.2.2 and Lazarus
installed through [fpcupdeluxe](https://github.com/LongDirtyAnimAlf/fpcupdeluxe),
which is the practical way to get both on a Mac.

```sh
./tr4w/build/build-mac.sh          # the four stages, same as Linux
./tools/compile-native.sh --tree   # just the compile, in seconds
```

`build-mac.sh` produces a **`TR4W.app` bundle** inside
`build-out/dist/tr4w-<version>-aarch64-darwin.tar.gz`. The bundle is not
decoration: a bare Mach-O launched from Finder gets no Dock icon, no menu bar
and no application activation, because Cocoa decides an app IS an app by
finding an `Info.plist` in `Contents/`.

**It IS signed and notarized, from 5.0.13 onwards** (2026-09-20). Download the
`.dmg`, open it, drag TR4W across: no Gatekeeper warning, no `xattr` incantation.
Confirmed on a Mac that did not build it. ~~Gatekeeper refuses it and says the
app is *damaged*~~ -- that was true of every earlier release and is why older
download links still carry a quarantine workaround.

**Signing is not a claim that the GUI works.** It means macOS will let it start;
what it does once running is still the open question below.

### Two things every Mac needs, and neither is TR4W's fault

Both are handled automatically by `tools/fpc-unix-paths.sh`; they are listed
because their error messages point somewhere else entirely.

- **The SDK must come from `xcrun`.** fpcupdeluxe writes an `fpc.cfg` pinning
  the CommandLineTools SDK, and where Xcode is the real toolchain that is the
  wrong one for the `ld` being run. Symptom: `ld: library 'c' not found` -- on
  a machine where **both** SDKs exist and both contain `libc.tbd`. A three-line
  `WriteLn` program fails identically, which is the quickest way to prove it is
  not your project.
- **FPC 3.2.2 predates Apple's new linker.** It emits Objective-C metadata in
  the older layout, and Xcode 15+ rejects it: `ld: malformed method list atom`
  in Lazarus's `cocoawsextctrls.o`. The build passes `-ld_classic`. **That is a
  dated workaround** -- Apple has deprecated the classic linker, and when it
  goes the answer becomes a newer FPC rather than an older linker.

`compile-native.sh` finds fpcupdeluxe at `~/fpcupdeluxe` by default; override
with `FPCROOT` and `LAZROOT`. The widget set defaults to **cocoa** here and
gtk2 on Linux; override with `LCL_WIDGETSET`.

### What the Mac found that two other platforms could not

Worth reading before dismissing a third target as redundant. **Every one of
these was invisible to both Windows and Linux**, and none of them is a macOS
problem -- they are TR4W bugs that only a third type system could expose:

- **`TThreadID` is a POINTER on the BSD RTL** and an integer on Windows and
  Linux. TR4W stored thread ids in `DWORD`, `Cardinal`, `LongWord` and
  `THandle` -- all of which are correct on Windows by coincidence. 21
  declarations and 25 comparisons now use the RTL's own type.
- **A thread was being tested against a FILE-handle sentinel.** The
  paddle/footswitch thread was initialised to `INVALID_HANDLE_VALUE` (-1),
  but `BeginThread` returns **zero** on failure -- so
  `if tPaddleFootSwitchThread <> INVALID_HANDLE_VALUE` was **true before any
  thread had ever been started**. A live bug, found because macOS refuses to
  put -1 in a pointer.
- **`univint` ships its own `Menus` unit**, which shadowed the LCL's and made
  `Forms` fail its checksum -- a search-path ORDER bug that reads as a broken
  Lazarus install. The same trap, with Free Vision's `menus`, was already
  documented in the Windows probe and had never been carried across.
- **A registry read that would have compiled and done nothing.** FPC's
  `fcl-registry` provides a `Registry` unit off Windows backed by an XML file,
  so adding the package would have made `GetWindowsNTPServer` build -- and then
  read a W32Time service key that does not exist, forever, in silence.

### Where this actually stands

Honest status, measured rather than hoped:

- the **application**, **tr4wserver** and a **tarball** all build natively on
  x86_64 Linux
- **All 407,672 unit assertions pass on Linux, 0 failed** (CI run 41279930661,
  a `workflow_dispatch` of `release.yml` on 2026-11-01, v5.0.36; that run built
  and gated all three platforms green and created no release). The Linux job
  fails if the suite fails or crashes; a known-failure list pins any
  exceptions, and it was not needed in that run
- the **application, server, `.dmg`, `.pkg` and tarball all build, sign and
  notarize on macOS/aarch64** -- see [Building on macOS](#building-on-macos).
  **The macOS unit tests are not run in CI**: the test binary compiles and
  links there, but the stage is SKIPPED because the runner has no display (run
  41279930661, 2026-11-01). An earlier note here said the suite stops partway on
  an access violation in the log repository; as of 2026-11-01 that is
  **unverified since September** -- nothing has run the suite on macOS since,
  so it is neither confirmed nor ruled out
- **64-bit Raspberry Pi OS builds and passes the unit tests in CI**; 32-bit ARM
  is untested
- **Linux runs, as of 2026-09-20.** The AppImage was run on Linux Mint 22.3 --
  not the machine that built it -- reached the UI, and connected to an Elecraft
  K4 over Ethernet.
- **macOS runs, and CW keys by DTR on Linux and macOS** (December 2026). On
  Linux the timing was measured: about 0.3 ms average error at 23 to 35 WPM.
  On macOS each dit, dah and space runs about 6 ms long, so 35 WPM is sent at
  about 32

  

## Frequently Asked Questions

- Does TR4W still mean “TRLOG for Windows”?
  Historically, yes. Today TR4W is the product name for the cross-platform logger. It retains its TRLOG heritage while supporting Windows, macOS, and Linux.

- Is this TRLinux?
  No. TRLinux is a separate project with its own lineage as a Linux port of N6TR’s DOS TRlog. TR4W is its own cross-platform application and development line.

- Are the Mac and Linux versions native?
  Yes -- and as of 2026-09-08 **both** build. The FreePascal/Lazarus migration is done, that hurdle is behind us, and the application, the server and a distributable artifact all build natively on **x86_64 Linux** (a tarball) and on **macOS / Apple Silicon** (a `TR4W.app` bundle). The Linux unit tests all pass in CI (as of 2026-11-01); the macOS suite links but is not run there (no display). **The Linux GUI has been run** -- NY4I reached the UI from the AppImage on Linux Mint 22.3 on 2026-09-20 and connected to an Elecraft K4 over Ethernet. **ARM is untested.** Running this on Mac and Linux is why this port even exists. See [Building on Linux](#building-on-linux) and [Building on macOS](#building-on-macos), and ["Where this actually stands"](#where-this-actually-stands) for the honest, current status -- that section is maintained; this answer is not.

  TR4W was originally a native Win32 API [Petzold](https://en.wikipedia.org/wiki/Charles_Petzold) app. Even running in Delphi, it did not use the VCL at all. It used far too mush assembler code in the program. There may have been a time and place for that but it is long gone. Every single day we take steps to remove native Win32, hwnd references and other non-FreePascal/Lazarus tools as that is how we get true cross-platform. Not a WINE compatibility layer for Linux and not running on Parallels for the Mac. NY4I uses a Mac as his daily driver and Howie N4AF uses Linux. We will call it done when we can run this on a pi400 Raspberry Pi and a simple MacBook Air. 

  Stay tuned!
