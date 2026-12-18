# Setting up a self-hosted CI runner

**Written 2026-08-14**, from actually doing it on `win-ci`. **Corrected 2026-09-28: there are
runners for every platform, and this document described only the first.**

TR4W's workflows run on **self-hosted runners** — one per platform — because the build needs a
FreePascal + Lazarus toolchain that no GitHub-hosted image carries, and because the macOS
signing identity lives in a machine's keychain rather than in a secret. This is the whole setup.

| runner | label | builds |
|---|---|---|
| `windows11-ci-d12` | `win-ci` | the app, `tr4wserver`, the NSIS installer, the VirusTotal scan, the release |
| `linux-ci-build-tr4w` | `linux-ci` | the app, the server, the tarball and the AppImage |
| `mac-ci-tr4w` | `mac-ci` | Apple silicon: the app, the server, the `.dmg`, the `.pkg`, the `.dSYM`s — and signs and notarizes them |
| `macmini-intel-ci-tr4w` | `mac-intel-ci` | the same for Intel Macs; see [The Intel Mac runner](#the-intel-mac-runner) |

**ONE WINDOWS RUNNER, so queue time reads as slow runs.** A job reported at 19m57s once ran in ~18s.
Check queue time before diagnosing a hang.

For the toolchain itself, [`tr4w/docs/BUILD.md`](../tr4w/docs/BUILD.md) is authoritative — a runner
needs exactly what a developer's PC needs and nothing extra. Don't duplicate it here.

## What the workflows expect

| workflow | fires on | needs a toolchain? | what it does |
|---|---|---|---|
| `version-guard.yml` | every push to `main`, every PR | **no** | asserts `tr4w/src/Version.pas` exists and parses. **It builds NOTHING** |
| `release.yml` | a `v[0-9]*.*.*` tag, or `workflow_dispatch` | yes | lints, tests, app, server, installer on `win-ci`; the Unix artifacts on `linux-ci` and `mac-ci`; a draft release **on a tag only** |

**SO NOTHING BUILDS ON AN ORDINARY PUSH TO `main`.** That is worth knowing before concluding a
change is verified because CI was green: on a push, the only thing that ran was the version guard.

**A `workflow_dispatch` RUN BUILDS ALL THREE PLATFORMS AND CREATES NO RELEASE** — the release job's
`if:` requires `github.event_name == 'push'`. That makes it the routine way to verify a platform:

```powershell
gh workflow run release.yml
gh run list --workflow release.yml --limit 1
gh run watch <run-id>
```

**Prefer it to an ssh session.** Hand-building over ssh takes longer, runs on one platform at a
time, and does not exercise the packaging, signing and upload path a release takes. ssh is for
*diagnosis* — a log, hardware, an interactive experiment. (NY4I, 2026-09-28: *"that was before
self-hosted running system and github ci builds were used."*)

**Each job's `runs-on:` label must exist on its runner** — `win-ci`, `linux-ci`, `mac-ci`,
`mac-intel-ci`. A missing
or misspelled label is the single most common way to end up with a job queued forever against a
healthy runner.

## Order of work, and why this order

**Register the runner first, before installing anything.** `version-guard` needs no FPC, no Lazarus
and no NSIS — only checkout and PowerShell. So it proves the runner, its labels, and the repo wiring
*in isolation*, while there is nothing else that could be at fault. Install the toolchain second and
let `release.yml` exercise it.

### 1. Register the runner

Get a registration token from **Settings → Actions → Runners → New self-hosted runner** on the
repository, then, on the runner box:

```powershell
cd C:\actions-runner-d12
.\config.cmd --url https://github.com/TR4W/TR4W-D12 --token <REG_TOKEN> `
             --name windows11-ci-d12 --labels win-ci --work _work --runasservice
```

**Then run the service as LocalSystem**, as the box's other runners do:

```powershell
sc.exe config actions.runner.TR4W-TR4W-D12.windows11-ci-d12 obj= LocalSystem
Restart-Service actions.runner.TR4W-TR4W-D12.windows11-ci-d12
```

`--runasservice` installs it as **NETWORK SERVICE**, and a runner running as
NETWORK SERVICE **cannot update itself** -- see the third trap below. It keeps
showing *online* while GitHub quietly stops giving it jobs.

**AND AFTER CHANGING THE ACCOUNT, TELL GIT THE OLD CHECKOUT IS SAFE.** The
work tree stays owned by the account that cloned it (NETWORK SERVICE), and git
refuses a repository owned by another user: `detected dubious ownership in
repository`. Nothing in the build noticed for three days -- only
`Lint-NoSecrets` runs git, so every other step passed and FullBuild failed on
that one lint (run 39007643891, 2026-10-17). Mark exactly the checkout path,
system-wide so LocalSystem sees it:

```powershell
git config --system --add safe.directory C:/actions-runner-v334/_work/TR4W-D12/TR4W-D12
```

(Taking ownership of the whole `_work` tree with `takeown` would also work, but
rewrites ownership of everything the runner ever made; the one-path entry is
the smaller change.)

One runner directory serves one repository. A box can host several — `win-ci` already runs separate
services for `n4af/TR4W`, `ny4i/TR4QT` and `ny4i/QK4` — so give each its own directory, its own
`--name`, and its own service.

### 2. Install the toolchain

Per [`BUILD.md`](../tr4w/docs/BUILD.md): a Lazarus + FPC 3.2.2 that carries the **x86_64-win64**
RTL and LCL units (Windows TR4W is 64-bit only since 2026-11-12; the recipe here used to name the
32-bit Lazarus, `lazarus-4.8-fpc-3.2.2-win32.exe`). **Not verified:** whether the install already on
`win-ci` has those units and a matching FPC -- `gh workflow run release.yml` answers it, and the
"Verify toolchain" step prints every path it tried. Silent install flags for an unattended box
(confirm the installer file name first):

```powershell
<lazarus installer>.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=C:\Lazarus
```

Plus **NSIS** (`makensis.exe`) for the installer step, and **git**.

**Linux (`linux-ci`):** the AppImage builds HamLib from source (`tr4w/build/build-hamlib.sh`), which
needs `gcc`, `make`, `curl`, `pkg-config` and **`libusb-1.0-0-dev`**. All were present on the runner
on 2026-12-03. Its cache is `$RUNNER_TOOL_CACHE/tr4w-hamlib`.

### 3. Repo variables (optional)

`release.yml` reads three, each falling back to discovery or a sane default:

| variable | default | set it when |
|---|---|---|
| `FPC_HOME` | *(empty — discover)* | FPC is somewhere `Find-Toolchain` does not search |
| `LAZARUS_DIR` | *(empty — discover)* | same, for Lazarus |
| `NSIS_BIN` | `C:\Program Files (x86)\NSIS` | NSIS is installed elsewhere |

With a default-path install, **set none of them.** A pin is authoritative: if it names something
that cannot build TR4W the build fails naming what it rejected, rather than silently falling back to
another install — which on a runner would mean shipping from a toolchain nobody configured.

### 4. Prove it

```powershell
. C:\path\to\clone\tr4w\build\Find-Toolchain.ps1 ; Find-Tr4wToolchain
C:\path\to\clone\tr4w\FullBuild.ps1 -BuildInstaller
```

Expect every lint to pass, zero unit-test failures, and `tr4w.exe`, `tr4wserver.exe` and
`tr4w_setup_<version>.exe`. **The lint and test COUNTS are deliberately not written here** — they
grow every week and a stale number reads as a regression. Take them from the run's own output.

On a Unix runner the equivalent is `sh tr4w/build/build-unix.sh`, but prove a fresh runner with a
`workflow_dispatch` run instead where you can: it checks the labels, the toolchain and the artifact
upload in one pass, which is what you actually want to know.

## Known state of `win-ci` (2026-08-14)

Windows 11 Pro, on Proxmox. Runner user `runner`. Already present: git, NSIS at the default path,
Python 3.14, and several unpacked runner packages (2.322 → 2.336) under `C:\actions-runner*`.

**Lazarus 4.8 / FPC 3.2.2 (the 32-bit package, when this was recorded) is installed at `C:\Lazarus`** and a full build was verified
there: 10 lints, 3978/0, `tr4w_setup_5.0.0.exe` in **160 s** — against ~142 s on the development
workstation, so the VM is not a meaningful bottleneck.

~~Not yet done: no runner is registered for `TR4W/TR4W-D12`.~~ **Registered since
2026-08-30**: `windows11-ci-d12`, in `C:\actions-runner-v334`, running as LocalSystem
since 2026-10-14. The box's runners are `actions-runner` (`ny4i/TR4QT`),
`actions-runner-n4af-tr4w` (`n4af/TR4W`), `actions-runner-qk4` (`ny4i/QK4`) and
`actions-runner-v334` (this repo); `actions-runner-fresh*` are unconfigured.

## The Apple silicon runner (`mac-ci`) and any Apple silicon dev Mac

### What actually breaks the macOS link (measured 2026-12-18, two Macs)

```
ld: malformed method list atom 'ltmp5'
    (.../lcl/units/aarch64-darwin/cocoa/cocoawsextctrls.o),
    fixups found beyond the number of method entries
```

**It depends on which `clang` and `ld` FPC runs, and that is decided by the FPC
configuration, not by `-ld_classic` and not by which Xcode is installed.**
fpcupdeluxe's `fpc.cfg` contains `-FD/Library/Developer/CommandLineTools/usr/bin`, so
with that file FPC uses the **Command Line Tools'** tools. With no such file FPC uses
whatever `xcode-select` or `DEVELOPER_DIR` names, which is an Xcode.

- **`mac-ci` reads that file** through `~/.fpc.cfg`, a symlink to
  `~/fpcupdeluxe/fpc/bin/aarch64-darwin/fpc.cfg`. That is why CI is green.
- **The Studio had no `~/.fpc.cfg`** (only a stale 2020 `/etc/fpc.cfg`), so FPC used
  Xcode's tools and the link failed.
- **`-k-ld_classic` does nothing on any current Xcode.** Xcode 27.2 (`ld-27106.1`) and
  27.3 (`ld-27200`) both print `-ld_classic is no longer supported and will be
  ignored`. The earlier explanation here (27.3 dropped the flag, 27.2 works) was wrong.

The grid, real TR4W build on the Studio, FPC 3.2.2 `r0d122c49` throughout:

| FPC configuration | tools FPC runs | Xcode selected | LCL | result |
| --- | --- | --- | --- | --- |
| none | Xcode's | 27.3 (default) | fpcupdeluxe's (Aug 12) | fails |
| none | Xcode's | 27.2 (pinned) | fpcupdeluxe's, and one rebuilt under 27.2 | fails |
| none | Xcode's | 27.3, or 27.2 | rebuilt under 27.3 or 27.2 | fails |
| fpcupdeluxe `fpc.cfg` | Command Line Tools' | 27.3 (default, no pin) | fpcupdeluxe's (Aug 12) | **links** |
| fpcupdeluxe `fpc.cfg` | Command Line Tools' | 27.3 (default, no pin) | rebuilt under 27.2 | **links** |
| fpcupdeluxe `fpc.cfg` | Command Line Tools' | 27.2 (pinned) | rebuilt under 27.2 | **links** |

The Studio's Command Line Tools are `ld-27037.1` with `clang 2100.3.34.2`; Xcode
27.2 and 27.3 carry newer ones. **Which of the two tools is the one that matters (the
assembler or the linker) was not isolated.** A small LCL "hello" app links under
every row, so it is NOT a valid test: use the real TR4W build.

**The Xcode pin and the 10 GB Xcode 27.2 copy turned out to be unnecessary** for the
FPC link. They were added on a wrong theory; `mac-ci` still carries the pin
(see below) and it does no harm, but it is not what keeps CI green. What can still
break it: the Command Line Tools update through Software Update, and a newer tool
may refuse the same objects. The lasting fix is a newer FPC (issue 488).

### The rule

1. **Make FPC read fpcupdeluxe's `fpc.cfg`.** On a Mac that has no `~/.fpc.cfg`:
   `ln -s ~/fpcupdeluxe/fpc/bin/aarch64-darwin/fpc.cfg ~/.fpc.cfg` (what `mac-ci`
   has), or export `PPC_CONFIG_PATH=~/fpcupdeluxe/fpc/bin/aarch64-darwin` for a build.
2. **Install the Command Line Tools** (`xcode-select --install`) if
   `/Library/Developer/CommandLineTools` is missing: that is what `-FD` points at.
3. **Every build prints the toolchain** and the FPC configuration it will use
   (`fpc_darwin_report_toolchain` in `tools/fpc-unix-paths.sh`). Read those lines
   first when a link fails. "FPC config: no ~/.fpc.cfg" is this problem.

### The compiler and the Lazarus it needs

Both Macs use the fpcupdeluxe install, FPC 3.2.2 `r0d122c49` with Lazarus 4.8:

```sh
FPC_HOME=$HOME/fpcupdeluxe/fpc/bin/aarch64-darwin     # the directory holding fpc, NOT .../fpc
LAZARUS_DIR=$HOME/fpcupdeluxe/lazarus
sh tr4w/build/build-unix.sh --app
```

- **`FPC_HOME` takes the `bin/aarch64-darwin` directory.** The plain install
  directory is rejected with "Nothing executable there".
- **A dead `fpc` can sit earlier on the search path** (an Intel-only FPC 3.2.0 shim in
  `/usr/local/bin` on one Mac). `build-unix.sh` now skips a candidate that cannot
  answer `-iV`, says so, and goes on; pinning `FPC_HOME` avoids the search entirely.
- **FPC trunk (3.3.1) cannot build TR4W today:** the vendored Indy fails in
  `IdCompilerDefines.inc` (`{$IF}` is evaluated more strictly). See issue 488.

### Xcode on the runner

An App Store Xcode updates in place. `mac-ci` names a copy in `DEVELOPER_DIR`, which
keeps the SDK path TR4W links against from moving overnight; it is cheap insurance
and not a fix for the error above.

- `/Applications/Xcode-27.2.app` is a `ditto` copy of the App Store Xcode as it stood
  at 27.2 (build 27B52, `ld-27106.1`). The App Store copy was left alone.
- `~/actions-runner-tr4w/.env` holds `DEVELOPER_DIR=/Applications/Xcode-27.2.app/Contents/Developer`
  (the old empty file is `.env.before-xcode-pin`). The service was restarted while
  idle: `launchctl kickstart -k gui/$(id -u)/actions.runner.TR4W-TR4W-D12.mac-ci-tr4w`.
- The App Store setting that installs updates automatically is still ON, and switching
  it off needs `sudo`, which was not available.
- Validation: `gh workflow run release.yml -f platforms=macos-arm` (run 50227433463)
  was green. Its log does not show the pin taking effect; the toolchain report is not
  pushed yet and will show it.

Copying an Xcode between Macs: name the DESTINATION folder, or the contents spill
into `/Applications`. `ditto -c <dir> -` writes the CONTENTS of `<dir>`, not the folder.

```sh
mkdir -p /Applications/Xcode-27.2.app
ssh <source-mac> 'ditto -c /Applications/Xcode-27.2.app -' | ditto -x - /Applications/Xcode-27.2.app
```

### The Studio (an Apple silicon dev Mac), 2026-12-18

Xcode 27.2 was copied to `/Applications/Xcode-27.2.app` next to the default 27.3. It
turned out not to be needed (see above) and can be deleted to recover 10 GB. The
Studio needs the `~/.fpc.cfg` link above; it was not created, because it is a change
to the owner's home directory.

## The Intel Mac runner

A Mac mini (2018, Intel), `ssh macmini-intel-ci`, user `toms`. **It is not a dedicated build
machine**, so `sudo` is used only for the Xcode licence and the signing identities (step 6), and
nothing is installed with Homebrew. The oldest macOS the Intel build supports is 15.7.

**The setup is the one that was proven on an Intel MacBook Air (issue 409). Do not substitute
versions without proving the result on screen again:**

| part | version | where |
|---|---|---|
| Xcode | 26.6, command-line tools only | `/Applications/Xcode-26.6.app` |
| FPC | 3.2.2, the official `fpc-3.2.2.intelarm64-macosx.dmg` | `~/tr4w-toolchain/fpc` |
| Lazarus | 4.8, commit `62c14a4d`, cocoa LCL | `~/tr4w-toolchain/lazarus` |
| OpenSSL | built from source | `~/tr4w-toolchain/openssl-dylibs` |

The Xcode 26.6 **application** will not open there (it asks for macOS 26.2); its command-line
tools run, selected by `DEVELOPER_DIR`. The machine's default (`xcode-select`) is set to 26.6
too, since the older Xcode 13.4.1 was removed. `/Library/Developer/CommandLineTools` exists on
that machine but is incomplete (no `git` or `xcrun`), so `xcode-select` refuses it.

1. Unpack Apple's `Xcode_26.6_Universal.xip` (`xip --expand`) and move the result to the path
   above. Agree to the licence (needs the password): run this and type **`agree`** at the end of
   the text.
   `sudo DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer xcodebuild -license`
2. Toolchain and OpenSSL. Both scripts check what they download and write only under
   `~/tr4w-toolchain`:

   ```sh
   export DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer
   sh tr4w/build/setup-mac-intel-toolchain.sh <the fpc dmg>
   sh tr4w/build/setup-mac-intel-openssl.sh
   ```

3. Register the runner in `~/actions-runner-tr4w` (the `osx-x64` package), label
   **`mac-intel-ci` and never `mac-ci`**:

   ```sh
   ./config.sh --url https://github.com/TR4W/TR4W-D12 --token <REG_TOKEN> \
               --name macmini-intel-ci-tr4w --labels mac-intel-ci --work _work
   ```

4. Add these lines to the runner's `.env` file. They are what only this machine needs, which is
   why `release.yml` does not set them:

   ```
   DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer
   PPC_CONFIG_PATH=/Users/toms/tr4w-toolchain/etc
   TR4W_MAC_OPENSSL_DIR=/Users/toms/tr4w-toolchain/openssl-dylibs
   ```

5. `./svc.sh install && ./svc.sh start`. This is a LaunchAgent, as on `mac-ci`: **it runs only
   while `toms` is logged in**, so after a restart somebody logs in (or automatic login is on).
6. Signing: the **Developer ID Application** and **Developer ID Installer** identities, with
   their private keys, go in the **System keychain**, which is where `mac-ci` keeps them.
   NY4I moves them; they never go in a repository secret. Until then the Intel job builds and
   then fails at packaging, because `TR4W_MAC_SIGN=1` refuses to produce an unsigned download.

   Export both from the other Mac as one `.p12` file, copy it over, and run this in Terminal.
   It needs the administrator password and the export password:

   ```sh
   sudo security import <the .p12> -k /Library/Keychains/System.keychain \
        -T /usr/bin/codesign -T /usr/bin/productbuild -T /usr/bin/pkgbuild
   ```

   Then delete every copy of the `.p12` once a workflow run has signed.

   **An earlier attempt must be removed completely first.** On this Mac, importing again over
   the old identities reported `2 identities imported` but the old access settings stayed.
   Deleting a certificate in Keychain Access leaves its private key behind (listed as
   `Imported Private Key`). What preceded the working import: `sudo security delete-identity
   -c "<identity name>" /Library/Keychains/System.keychain` for both identities, and removing
   the leftover keys from the login keychain. Which of those steps mattered was not isolated.

   A signing test over `ssh` (both `codesign` and `productbuild --sign`) gave the same result
   as the runner here, and is much faster than a workflow run.

## The Raspberry Pi runner (2026-12-05)

`raspi-ci-tr4w`, label `raspi-ci`, runs the `build-pi` job. It must never also carry `linux-ci`.

- A Raspberry Pi 5, 64-bit Raspberry Pi OS (Debian 13), FPC 3.2.3 and Lazarus 4.8 from the
  distribution at `/usr/share/lazarus/4.8.0`. The job sets `LAZARUS_DIR` to it, because
  `build-unix.sh` does not find it by itself.
- Installed in `~/actions-runner-tr4w` as a systemd service. The same machine has a second runner in
  `~/actions-runner` for another repository; leave that one alone.
- The unit tests need `xvfb`.
- The tarball is built against Debian 13's glibc, so older systems cannot run it.
- It is also a desktop machine in use, not a disposable builder.

## Three traps this setup surfaced

Both are fixed in the build scripts now, but they are worth knowing because they are the shape of
failure a runner produces:

- **A hardcoded toolchain path in one lint** meant a correctly-installed machine failed the build
  while every other check passed. Anything that locates a tool must go through `Find-Toolchain`.
- **The unit-test exe would not start**, exiting `-1073741515` (`STATUS_DLL_NOT_FOUND`) before
  printing anything, because `libhamlib-4.dll` is a *load-time* import and the DLLs ship in
  `target\` while the exe must live in `test\unit\`. It worked on the development machine only
  because an unrelated HamLib checkout sat on `PATH`.

- **A runner stuck at an old version is ONLINE AND GETS NO JOBS** (2026-10-14). The D12
  runner's service ran as NETWORK SERVICE, and every daily self-update to 2.337.0 failed
  writing its marker into the service's working directory:
  `Access to the path 'C:\WINDOWS\system32\update.finished' is denied`. GitHub stopped
  dispatching to it while it still reported online and idle, so release runs sat
  *queued* for over an hour with every runner "up". Diagnosis: the job's `runner_name`
  stays empty although its labels match, and `_diag\Runner_*.log` shows the session
  listening with no job message and `SelfUpdater` failing. Fix: stop the service, swap
  in the already-unpacked `bin.<new>` / `externals.<new>` folders (keep the old ones as
  `bin.<old>`), start it -- the queued job was taken within four seconds -- then run
  the service as LocalSystem so the next update succeeds on its own.

The general lesson: **a fresh clone is not a fresh machine.** `Test-FreshClone.ps1` re-clones and
rebuilds on the same PC, so anything the developer's environment supplies by accident stays hidden.
A runner is the first honest test of the setup instructions.
