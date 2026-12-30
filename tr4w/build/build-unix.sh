#!/bin/sh
#
# The Unix counterpart of tr4w/FullBuild.ps1 -- run ON Linux or macOS, with FPC and
# Lazarus installed natively.
#
#   sh tr4w/build/build-unix.sh               every stage
#   sh tr4w/build/build-unix.sh --app         one stage (--tests --server
#                                             --package --appimage
#                                             --corpus --roundtrip)
#   sh tr4w/build/build-unix.sh --list        what the stages are, and stop
#
# build-linux.sh and build-mac.sh are one-line wrappers around this file. There
# is ONE implementation because the platforms differ in four places -- the
# target name, the widget set, where Lazarus lives, and what a distributable
# artifact IS -- and everything else was identical. Two copies of 700 lines
# would have drifted, and the drift would have been invisible: each is exercised
# on a different machine.
#
# IT LINKS.  This header said "IT IS EXPECTED TO FAIL, AND THAT IS ITS JOB
# TODAY... nothing here is going to link an executable this month", which was
# true when it was written and was false by the end of the same day.  Measured
# 2026-09-08: Linux produces the app, tr4wserver and a tarball; macOS produces
# the app, tr4wserver and a TR4W.app bundle.
#
# THAT SENTENCE IS THE REASON IT IS BEING CORRECTED RATHER THAN QUIETLY DELETED.
# An agent or a developer reading it concludes the port does not build and stops
# looking -- which is exactly the stale-document failure this project keeps
# paying for.  What is genuinely unfinished is stated in the README under
# "Where this actually stands"; the honest short version is that NOBODY HAS RUN
# THE GUI on either platform, and building is not running.
#
# IT STILL DOES NOT STOP AT THE FIRST FAILURE, unlike FullBuild.ps1, and that is
# still right.  On Windows an early stop is correct -- a failing unit test must
# not produce a shippable binary.  Here a red stage is a WORKLIST ITEM, and
# stopping at the first would hide the ones behind it.
# Nothing shippable is produced either way.
#
# AND IT NEVER FAKES A PASS.  No stubbing, no skipping to reach exit 0: a stage
# that cannot run says so and counts as unfinished.  The exit status is 0 only
# if every stage genuinely succeeded, which is a thing that has not happened yet
# and will mean something on the day it does.
#
# ---------------------------------------------------------------------------
# WHAT HAS NO LINUX EQUIVALENT, and is therefore absent rather than ported:
#
#   the version resource   fpcres compiles a Win32 VERSIONINFO into a PE
#                          resource directory.  ELF has no such section and
#                          nothing reads one.  The version is still PARSED here
#                          -- the tarball is named with it -- but it is not
#                          stamped into the binary, so the FullBuild check that
#                          the exe reports the version Version.pas states has no
#                          counterpart.
#   the manifest           Win11.res asks the Windows loader for Common-Controls
#                          v6.  There is no side-by-side assembly on Linux.
#   -WG                    the PE subsystem flag.  ELF has no subsystem field;
#                          a GUI program is one that opens a display.
#   the shipped DLLs       sqlite3 and OpenSSL are packages here, not files
#                          beside the binary; the pinned HamLib is the
#                          exception (package_hamlib).  The architecture check in
#                          Build-App.ps1 guards a Windows-loader failure mode
#                          (0xC000007B before any of our code runs) that the ELF
#                          loader reports properly and at link time.
#   NSIS                   see the packaging stage.
#   the lints              build/Run-Lints.ps1 and the Edit-QSO round-trip are
#                          PowerShell, and several read Windows-only artifacts.
#                          Reported as not-run, never as passed.
#
# ---------------------------------------------------------------------------
# WHY -Mdelphi HERE, WHEN tools/Compile-Linux.ps1 USES -MObjFPC.
#
# The two are answering different questions and both are right for theirs.
#
# Compile-Linux.ps1 is a Windows-hosted cross-compile probe, and it puts
# C:\Lazarus\lcl on the unit path -- the LCL SOURCE, because Lazarus ships no
# compiled LCL for x86_64-linux on a Windows box.  So that probe compiles the
# LCL itself, and the LCL requires objfpc mode: Delphi mode packs sets to one
# byte, which breaks Lazarus's own `Integer(AFont.Style)` in grids.pas.
#
# Nothing of the sort happens natively.  The Lazarus here has COMPILED LCL
# units for x86_64-linux, so the LCL is consumed as .ppu and never recompiled --
# exactly as on Windows, where the app build has always used -Mdelphi against
# prebuilt Windows LCL units.  Mode is a property of the unit being compiled,
# not of the ones it uses.
#
# And -Mdelphi is not a preference: tr4w.lpr's uses clause pulls in the vendored
# Indy 10.6.3.3, which is Delphi-mode source.  Building the app in objfpc mode
# would be building a different program.
#
# -Sc (C-style operators) is carried over from compile-native.sh for the same
# reason it is there: anything that reaches lazutils in SOURCE form dies in
# lazfileutils.pas on `Param+=Params[p]`, which reads as a broken Lazarus.

set -u

# ---------------------------------------------------------------------------
# Where we are.  Resolved from the script's own location so the working
# directory is irrelevant -- CI, a shell in build/, and a shell in $HOME all
# have to behave identically.
# ---------------------------------------------------------------------------
BUILD_DIR=$(cd "$(dirname "$0")" && pwd)
TR4W_DIR=$(dirname "$BUILD_DIR")
REPO=$(dirname "$TR4W_DIR")
SRC="$TR4W_DIR/src"
TARGET="$TR4W_DIR/target"
SERVER_DIR="$TR4W_DIR/tr4wserver"
TEST_DIR="$TR4W_DIR/test/unit"
OUTROOT="$REPO/build-out"

# THE CPU COMES FROM THE MACHINE, NOT FROM A CONSTANT (2026-09-08).
#
# This said CPU=x86_64, which is right on exactly one of the boxes this is
# meant to run on. A Raspberry Pi 5 running 64-bit Pi OS is aarch64, and a
# 32-bit Pi OS is arm -- and hardcoding the wrong one does not fail cleanly:
# FPC would look for units under a directory that does not exist and report
# "Can't find unit system", which reads as a broken toolchain.
#
# uname -m is the authority. The mapping is to FPC's OWN spelling of each
# architecture, which is not always the kernel's:
#
#     kernel      FPC      what it is
#     x86_64      x86_64   ordinary 64-bit PC
#     aarch64     aarch64  Pi 4/5 on 64-bit Pi OS, and Apple Silicon
#     armv7l      arm      32-bit Pi OS, and older Pis
#     armv6l      arm      Pi Zero / Pi 1
#     i686        i386     32-bit PC
detect_cpu() {
   case "$(uname -m)" in
      x86_64|amd64)      echo x86_64 ;;
      aarch64|arm64)     echo aarch64 ;;
      armv7l|armv6l|arm) echo arm ;;
      i386|i486|i586|i686) echo i386 ;;
      *)
         echo "Unknown machine $(uname -m) -- add it to detect_cpu." >&2
         return 2
         ;;
   esac
}

CPU=$(detect_cpu) || exit 2

# FPC's spelling of the target OS, which is not always the kernel's: Darwin is
# `darwin` to the compiler and `Darwin` to uname.
case "$(uname -s)" in
   Linux)  OS=linux  ;;
   Darwin) OS=darwin ;;
   *)
      echo "Unsupported host $(uname -s). This runs ON the target platform." >&2
      exit 2
      ;;
esac
ARCH="$CPU-$OS"

# THE OLDEST macOS THE BUNDLE SAYS IT RUNS ON (Info.plist).  The Intel build's
# is 15.7, the oldest Intel macOS NY4I supports; it has been run on nothing
# older.  Only the bundle states it: the binary's own minimum is the compiler's
# default, as in the build that was proven.  build-tailcat.sh holds the same
# pair of numbers for the library it builds.
case "$CPU" in
   x86_64) MAC_MIN_OS=15.7 ;;
   *)      MAC_MIN_OS=11.0 ;;
esac

# The widgetset picks which interfaces.ppu is linked, and IT IS THE PLATFORM:
# cocoa on macOS, gtk2 on Linux (what the Debian and Ubuntu lazarus packages
# build; qt5 exists on some installs). Overridable because getting it wrong
# presents as "Can't find unit Interfaces", which reads as a missing Lazarus
# rather than a missing widgetset.
case "$OS" in
   darwin) LCL_WIDGETSET="${LCL_WIDGETSET:-cocoa}" ;;
   *)      LCL_WIDGETSET="${LCL_WIDGETSET:-gtk2}"  ;;
esac

# ---------------------------------------------------------------------------
# Reporting.  Every stage records a one-line verdict and, when it fails, the
# FIRST compiler error -- the first is the one to act on, and the other 200 are
# usually consequences of it.
# ---------------------------------------------------------------------------
VERDICTS="${TMPDIR:-/tmp}/tr4w-$OS-verdicts.$$"
: > "$VERDICTS"
FAILURES=0

# ---------------------------------------------------------------------------
# THE SAME VERDICTS, MACHINE-READABLE, SO NOBODY HAS TO GREP THE PROSE.
#
# The summary below is for a human: aligned columns, a ranked worklist, and
# sentences around it.  A caller that needs to know WHICH STAGE failed -- CI,
# mostly -- was reading that prose instead, and the way it did so was
# `grep -q 'SIGNING FAILED'` over the whole log.  That matches the marker
# wherever it appears, so when the .pkg stage was added in 5.0.24 a .pkg
# signing failure tripped a test written about the .dmg, and release.yml threw
# away a notarized .dmg, tarball and both .dSYM archives that had all passed
# their own gates.
#
# ONE LINE PER STAGE, TAB-SEPARATED, at a fixed path: status, stage, detail.
# A caller asks about the stage it cares about and is unaffected by any other.
#
# Cleared HERE rather than only written at the end.  The runners are treated as
# a temp folder, so a file left by an earlier run is a real possibility, and a
# stale PASS read as this run's result is the worst failure this file could
# have.  If the script dies before the summary there is simply no file, which a
# caller must treat as a failure.
#
# Each invocation rewrites it with ONLY the stages that ran, which is why
# `--dsym` and `--symbols` do not leave a misleading partial file behind for a
# later reader: read it in the same step that produced it.
# ---------------------------------------------------------------------------
STAGE_RESULTS="$OUTROOT/stage-results.tsv"
mkdir -p "$OUTROOT" 2> /dev/null || true
rm -f "$STAGE_RESULTS"

# SKIPS ARE COUNTED, AND THEY DID NOT USED TO BE (fixed 2026-09-20).
#
# record() incremented FAILURES for FAIL only, so a stage that recorded SKIP
# left the run reporting 'ALL STAGES PASSED' -- with the skipped stage printed
# two lines above it, in the same summary.  Measured: `--package` on its own
# printed 'NOT ATTEMPTED: there is no application binary to package' and then
# 'ALL STAGES PASSED'.
#
# A summary that contradicts itself is worse than a wrong one, because the
# last line is the line people quote.  A skipped stage is a stage that did not
# complete: it is counted here, named in the closing text as a skip rather
# than as a failure, and the run exits non-zero.
SKIPS=0

say() { printf '%s\n' "$*"; }

phase() {
   say ''
   say "=== $1 ==="
}

# record <PASS|FAIL|SKIP> <stage> <detail>
record() {
   printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$VERDICTS"
   [ "$1" = FAIL ] && FAILURES=$((FAILURES + 1))
   [ "$1" = SKIP ] && SKIPS=$((SKIPS + 1))
   return 0
}

# The first thing the compiler actually objected to.  Fatal and Error are both
# taken: a missing unit is Fatal and stops the run, a type mismatch is Error and
# does not, and the earliest of either is the honest answer.
#
# "ERROR WHILE LINKING" IS NOT A REASON, and reporting it as one wastes the run.
# FPC prints it at the .lpr's last line whatever the linker actually said, so
# the summary reads "tr4w_unit_tests.lpr(427,1) Error: Error while linking" --
# which names a file that is fine and a line that is `end.`  The real answer is
# four lines further down and is specific enough to act on:
#
#     /usr/bin/ld.bfd: cannot find -luser32.dll
#
# So when the compiler's first complaint is the link, ld's own first complaint
# is what gets reported.
first_error() {
   e=$(grep -E '\bFatal:|\bError:' "$1" 2>/dev/null | head -1)
   case "$e" in
      *'Error while linking'*)
         l=$(grep -E '^/[^ ]*ld[^ ]*: ' "$1" 2>/dev/null | head -1)
         [ -n "$l" ] && e="$e -- $l"
         ;;
   esac
   printf '%s' "$e" | cut -c1-200
}

# ---------------------------------------------------------------------------
# STAGE 1 -- the toolchain.
#
# Same contract as build/Find-Toolchain.ps1, including the part that matters
# most: A PIN IS AUTHORITATIVE, NEVER A FIRST GUESS.  If FPC_HOME or LAZARUS_DIR
# names something that will not do, this fails rather than quietly falling
# through to whatever else is installed -- on CI a build that succeeds against a
# toolchain nobody configured is worse than one that fails.
#
# And it lists every location tried.  "Toolchain not found" with no list is the
# least useful build error there is, and the only diagnostic a remote user has.
# ---------------------------------------------------------------------------
SEARCHED=""
looked() { SEARCHED="$SEARCHED  $1
"; }

find_toolchain() {
   phase 'Toolchain'

   FPC=''
   if [ -n "${FPC_HOME:-}" ]; then
      # Either spelling, as Find-Toolchain accepts either: the binary itself or
      # the directory holding it.  CI tends to set a directory and a developer
      # tends to paste the binary; rejecting one of them explains nothing.
      for c in "$FPC_HOME" "$FPC_HOME/fpc" "$FPC_HOME/bin/fpc"; do
         looked "FPC (pinned): $c"
         if [ -x "$c" ] && [ ! -d "$c" ]; then FPC="$c"; break; fi
      done
      if [ -z "$FPC" ]; then
         say "TOOLCHAIN NOT FOUND"
         say "  PINNED FPC REJECTED: $FPC_HOME"
         say "  Nothing executable there.  Discovery is NOT attempted when a pin"
         say "  is given -- fix FPC_HOME or clear it to search instead."
         printf '%s' "$SEARCHED"
         return 1
      fi
   else
      # fpcupdeluxe is how FPC and Lazarus get onto a Mac in practice, and it
      # installs under $HOME rather than anywhere on PATH -- so a Mac with a
      # perfectly good toolchain answers "fpc not found" to `command -v`.
      for c in "$(command -v fpc 2>/dev/null || true)" \
               "$HOME/fpcupdeluxe/fpc/bin/$ARCH/fpc" \
               /usr/bin/fpc /usr/local/bin/fpc /opt/homebrew/bin/fpc; do
         [ -z "$c" ] && continue
         looked "FPC: $c"
         [ -x "$c" ] || continue
         # FIRST USABLE, NOT FIRST EXECUTABLE.  An executable file is not a
         # compiler that runs: a Mac Studio carried an Intel-only FPC 3.2.0
         # shim in /usr/local/bin (no arm64 slice, no Rosetta), the old test
         # chose it, and the working fpcupdeluxe FPC 3.2.2 was never tried.
         # Silently picking a dead tool is a silent downgrade, so a candidate
         # that cannot answer -iV is SKIPPED, out loud, and named in the list.
         cv=$("$c" -iV 2>/dev/null) && [ -n "$cv" ] || cv=''
         if [ -z "$cv" ]; then
            say "  SKIPPED FPC candidate (could not run: '$c -iV' failed or printed nothing): $c" >&2
            looked "  ^ skipped: could not run '-iV' (stale or wrong-architecture shim?)"
            continue
         fi
         FPC="$c"
         break
      done
   fi

   if [ -z "$FPC" ]; then
      say 'TOOLCHAIN NOT FOUND'
      say "  No USABLE fpc on PATH or in the usual places (every candidate tried is"
      say "  listed below; one marked 'skipped' exists but could not run -iV).  Set FPC_HOME."
      printf '%s' "$SEARCHED"
      return 1
   fi

   # THE COMPILER MUST BE ABLE TO TARGET THIS ARCH, which "fpc exists" does not
   # establish -- the Windows script checks for the x86_64-win64
   # RTL for exactly this reason.  Natively the equivalent question
   # is whether the RTL for our own target is present, and the cheapest honest
   # test is to ask the compiler to find `system` rather than to guess where the
   # distro put it.  /etc/fpc.cfg carries the RTL paths on a packaged install
   # and there is no fixed directory to test.
   # BEFORE THE PROBE, NOT AFTER. The probe below compiles an empty unit to
   # prove the RTL is reachable -- and on a host whose config does not supply
   # the RTL (fpcupdeluxe), it cannot be reachable until these paths exist.
   # Ordering this wrong reports "its RTL is missing or its config is broken"
   # on a perfectly good toolchain.
   #
   # AND IT CAN FAIL: on macOS it resolves the SDK, and without one nothing
   # links. Propagated, so find_toolchain's own `|| exit 2` stops the run.
   set_fpc_packages || return 1

   FPCVER=$("$FPC" -iV 2>/dev/null)
   probe="${TMPDIR:-/tmp}/tr4w-fpcprobe.$$"
   mkdir -p "$probe"
   printf 'unit tr4wprobe;\ninterface\nimplementation\nend.\n' > "$probe/tr4wprobe.pas"
   # shellcheck disable=SC2086 -- FPC_PKGS is a list of -Fu arguments
   if ! "$FPC" -T$OS -P$CPU $FPC_PKGS -FU"$probe" "$probe/tr4wprobe.pas" > "$probe/log" 2>&1; then
      say 'TOOLCHAIN NOT FOUND'
      say "  $FPC (version ${FPCVER:-unknown}) cannot compile even an empty unit"
      say "  for $ARCH.  Its RTL is missing or its config is broken:"
      sed 's/^/    /' "$probe/log" | head -10
      rm -rf "$probe"
      return 1
   fi
   rm -rf "$probe"

   LAZ=''
   if [ -n "${LAZARUS_DIR:-}" ]; then
      looked "LCL (pinned): $LAZARUS_DIR/lcl/units/$ARCH"
      if [ -d "$LAZARUS_DIR/lcl/units/$ARCH" ]; then
         LAZ="$LAZARUS_DIR"
      else
         say 'TOOLCHAIN NOT FOUND'
         say "  PINNED LAZARUS REJECTED: $LAZARUS_DIR"
         say "  It carries no LCL units for $ARCH.  Discovery is NOT attempted"
         say "  when a pin is given -- fix LAZARUS_DIR or clear it."
         printf '%s' "$SEARCHED"
         return 1
      fi
   else
      # Versioned directories, newest last so the last match wins -- the same
      # rule compile-native.sh uses, and the reason /usr/lib/lazarus/default
      # (a symlink to one of them) is not special-cased: it would just be a
      # second name for a directory already in the list.
      # Last is setup-linux-lazarus.sh's, which is newer than Ubuntu's.
      for d in /usr/lib/lazarus/*/ /usr/local/share/lazarus/ "$HOME/fpcupdeluxe/lazarus/" \
               "$HOME/tr4w-toolchain/lazarus/"; do
         [ -d "$d" ] || continue
         looked "LCL: ${d}lcl/units/$ARCH"
         [ -d "${d}lcl/units/$ARCH" ] && LAZ=$(cd "$d" && pwd)
      done
   fi

   if [ -z "$LAZ" ]; then
      say 'TOOLCHAIN NOT FOUND'
      say "  No Lazarus carrying LCL units for $ARCH.  Set LAZARUS_DIR."
      printf '%s' "$SEARCHED"
      return 1
   fi

   # A MISSING WIDGETSET IS FATAL, NOT A WARNING (2026-09-14).
   #
   # This used to warn and carry on, and the build then died ~300 lines
   # later with
   #
   #     uLCLApplication.pas(120,4) Fatal: Can't find unit Interfaces
   #
   # which names a unit rather than the reason. interfaces.ppu lives IN the
   # widgetset directory -- one per widgetset -- so "no cocoa units" and
   # "can't find Interfaces" are the same fact, stated once usefully and
   # once uselessly, with the useful one scrolled off the top.
   #
   # Measured on mac-ci: fpcupdeluxe's Lazarus there carries ONLY nogui, so
   # every macOS GUI build fails this way.
   #
   # AND IT USED TO WORK, WHICH IS THE POINT. That box built
   # tr4w-5.0.2-aarch64-darwin.tar.gz on 2026-09-09 and still has the
   # TR4W.app to prove it. fpcuprevisions.log shows an fpcupdeluxe UPDATE
   # on 14-9-26 02:06 that rebuilt the SAME git hashes (0d122c49 /
   # 62c14a4d) and left the LCL with nogui only. Every path under
   # ~/fpcupdeluxe is stamped 02:08 that morning.
   #
   # So a missing widgetset is not "never provisioned" -- it is something a
   # routine toolchain update can TAKE AWAY overnight, silently, from a
   # machine that shipped an artifact last week. That is exactly why this
   # is fatal here instead of a warning 300 lines from the failure.
   if [ ! -d "$LAZ/lcl/units/$ARCH/$LCL_WIDGETSET" ]; then
      avail=$(ls -d "$LAZ/lcl/units/$ARCH"/*/ 2>/dev/null |
              sed 's|.*/\([^/]*\)/$|\1|' | tr '\n' ' ')
      say 'TOOLCHAIN INCOMPLETE'
      say "  No $LCL_WIDGETSET widgetset units under $LAZ/lcl/units/$ARCH"
      say "  available: ${avail:-(none)}"
      say ''
      say "  interfaces.ppu lives in the widgetset directory, so without it"
      say "  every GUI unit fails with \"Can't find unit Interfaces\" -- which"
      say "  names the symptom, not this."
      say "  Build the $LCL_WIDGETSET LCL in that Lazarus, or set LCL_WIDGETSET"
      say "  to one of the available ones above (nogui builds no GUI)."
      printf '%s' "$SEARCHED"
      return 1
   fi

   say "  FPC       : $FPC (${FPCVER:-unknown})"
   say "  Lazarus   : $LAZ"
   say "  widgetset : $LCL_WIDGETSET"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 2 -- the version.
#
# FullBuild.ps1's rule, kept verbatim because it is the important half: NOT a
# fallback to 0.0.0.  A release stamped 0.0.0 is worse than no release, and an
# artifact named after a version nobody set is the same defect wearing a
# tarball.
# ---------------------------------------------------------------------------
read_version() {
   VERSION_PAS="$SRC/Version.pas"
   if [ ! -f "$VERSION_PAS" ]; then
      say "could not find $VERSION_PAS"
      return 1
   fi
   # tr -d '\r' first: the tree is CRLF by .gitattributes, and a trailing
   # carriage return inside the captured version would end up in a file name.
   TR4W_VERSION=$(tr -d '\r' < "$VERSION_PAS" |
                  sed -n "s/.*TR4W_CURRENTVERSION_NUMBER[ 	]*=[ 	]*'\([^']*\)'.*/\1/p" |
                  head -1)
   if [ -z "$TR4W_VERSION" ]; then
      say "could not parse TR4W_CURRENTVERSION_NUMBER from $VERSION_PAS"
      return 1
   fi
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 3 -- the search paths.
#
# THE SAME LIST AS build/Get-SearchPaths.ps1, and the same three targets.  It is
# a second copy in a second language, which is exactly what that file's own
# header warns against -- so when a directory is added there, it has to be added
# here.  There is no way around that short of the build system speaking one
# language, and the alternative (a shorter list here) fails as "Can't find unit"
# in whichever target was forgotten, days later.
#
# WHAT DIFFERS FROM WINDOWS, and why:
#
#   ui/lcl BEFORE src        -- identical reasoning: uSettingsBinding exists in
#                               both and search ORDER is the only thing choosing.
#   the widgetset subdir     -- Windows spells it lcl/units/<arch>/win32; here it
#                               is the WIDGETSET name (gtk2), not the OS.  Same
#                               slot, different meaning.
#   the FPC packages         -- not listed at all.  A packaged FPC ships
#                               /etc/fpc.cfg with -Fu.../units/$fpctarget/*,
#                               which already covers regexpr, fcl-json, sqlite,
#                               fcl-db and fcl-base.  Naming them again would be
#                               hardcoding a distro layout for no gain.
#
#                               (Get-SearchPaths once withheld sqlite/fcl-db
#                               from the Server target as a guard; that guard
#                               was retired 2026-11-22 when the server's own
#                               log became SQLite, so there is nothing left
#                               here for it to differ from.)
#   datetimectrls            -- source or compiled, whichever is present, same
#                               as compile-native.sh.  uEditQSOForm needs
#                               TDateTimePicker and it is not part of the LCL.
# ---------------------------------------------------------------------------
FU=''
fu_add() { [ -d "$1" ] && FU="$FU -Fu$1"; return 0; }

# THE FPC PACKAGES, ON A HOST WHOSE CONFIG DOES NOT SUPPLY THEM.
#
# A packaged FPC ships /etc/fpc.cfg with a wildcard covering every package, so
# Linux needs none of this -- see the long note above. FPCUPDELUXE, which is how
# FPC gets onto a Mac, writes a config that cannot even find `system`, so there
# the list has to be explicit.
#
# It lives in tools/fpc-unix-paths.sh because compile-native.sh needs exactly
# the same list, and two copies exercised on different machines is how one of
# them silently falls behind.
. "$REPO/tools/fpc-unix-paths.sh"
FPC_PKGS=''
# NOT COMPUTED HERE. $FPC is found by find_toolchain, which runs after this
# file is read, so the value is set at the END of that function instead --
# see set_fpc_packages.
set_fpc_packages() {
   case "$OS" in
      darwin)
         # From .../fpc/bin/<arch>/fpc up to .../fpc, then units/<arch>.
         _fpcroot=$(cd "$(dirname "$FPC")/../.." && pwd)
         FPC_PKGS=$(fpc_unix_package_paths "$_fpcroot/units/$ARCH")
         # And the SDK, without which NOTHING links -- see the note on
         # fpc_darwin_link_flags. These are LINK flags, not unit paths, so they
         # ride along in the same variable rather than earning a second one.
         #
         # CHECKED, NOT ASSUMED. That function used to answer with an empty
         # string when it could not find an SDK, and an absent -XR fails every
         # link with a wall of undefined symbols that names neither the SDK nor
         # this script. It now reports what it asked and returns non-zero; this
         # is a TOOLCHAIN fault, so it stops the run here the same way a
         # missing compiler does, rather than becoming ten red stages.
         if ! _link=$(fpc_darwin_link_flags); then
            say 'TOOLCHAIN NOT USABLE'
            say '  No macOS SDK -- the two xcrun answers are above.'
            return 1
         fi
         FPC_PKGS="$FPC_PKGS$_link"
         ;;
      *)
         # A packaged FPC's /etc/fpc.cfg already supplies these.
         FPC_PKGS=''
         ;;
   esac
   return 0
}

# search_paths <App|Tests|Server>
search_paths() {
   FU=''
   [ "$1" = Tests ] && fu_add "$TEST_DIR"

   fu_add "$SRC/ui/lcl"
   fu_add "$SRC"
   fu_add "$SRC/trdos"
   fu_add "$SRC/utils"
   fu_add "$SRC/lang"
   fu_add "$SRC/domain"
   fu_add "$SRC/radioFactory"
   fu_add "$SRC/contestFactory"
   fu_add "$SRC/rotatorFactory"

   fu_add "$LAZ/lcl/units/$ARCH"
   fu_add "$LAZ/lcl/units/$ARCH/$LCL_WIDGETSET"
   fu_add "$LAZ/components/lazutils/lib/$ARCH"
   fu_add "$LAZ/packager/units/$ARCH"

   # THE WIDGETSET SUBDIRECTORY IS PART OF THE PATH HERE, and missing it is a
   # false portability finding rather than a build-path error.  Lazarus builds
   # this component per widgetset -- lib/x86_64-linux holds ONLY gtk2/ and qt5/
   # and not one .ppu -- so a lookup that stops at lib/<arch> finds a directory,
   # takes it, and the build dies with "Can't find unit DateTimePicker used by
   # uEditQSOForm", which reads as a portability problem in a form that is
   # perfectly portable.  Measured 2026-09-08 on the Ubuntu lazarus package;
   # tools/compile-native.sh has the same lookup and the same gap.
   #
   # The source directory is the last resort and it is a real one: FPC compiles
   # datetimepicker.pas itself, which is what the Windows build already does --
   # Lazarus prebuilds this component for x86_64 only.
   #
   # Each candidate is tested for THE UNIT, not for the directory.  A directory
   # with no datetimepicker in it is not a unit path, and testing -d is what let
   # the arch-level directory swallow the search.
   for d in "$LAZ/components/datetimectrls/lib/$ARCH/$LCL_WIDGETSET" \
            "$LAZ/components/datetimectrls/lib/$ARCH" \
            "$LAZ/components/datetimectrls"; do
      if [ -f "$d/datetimepicker.ppu" ] || [ -f "$d/datetimepicker.pas" ]; then
         fu_add "$d"
         break
      fi
   done

   # The vendored Indy 10.6.3.3 -- kept deliberately, and the reason -Mdelphi is
   # not negotiable for this program.
   fu_add "$TR4W_DIR/include"
   fu_add "$TR4W_DIR/include/Core"
   fu_add "$TR4W_DIR/include/System"
   fu_add "$TR4W_DIR/include/Protocols"

   # LAST, AND THAT ORDER IS LOAD-BEARING: univint ships its own Menus.ppu and
   # ahead of the LCL it shadows the LCL's, after which Forms fails its
   # checksum check and the compiler tries to rebuild it from sources that are
   # not shipped. Empty on Linux, where the config supplies these already.
   FU="$FU$FPC_PKGS"
}

# -Fi is a SEPARATE list and has to be: FPC resolves {$I foo.inc} from the
# including file's own directory and then from -Fi.  It does not search -Fu.
# Log4D.pas lives in include/ and includes src/tr4w.inc, which is why both are
# here -- see Get-Tr4wIncludePaths for the day that cost.
FI="-Fi$SRC -Fi$TR4W_DIR/include"

# ---------------------------------------------------------------------------
# Compiling.
#
# THE OUTPUT DIRECTORY IS CLEARED EVERY TIME, and that is not paranoia.  FPC
# judges staleness on MTIME, which cannot see a changed compiler switch and is
# not a valid test across a rename -- a `git mv` keeps the old mtime, so a .ppu
# built from the file's PREVIOUS home looks current and gets reused.  That
# produced a fully green Windows build against a unit that could not compile
# (2026-08-26).  Here it would be worse: this script's entire output is a list of
# what does not build yet, and a stale artifact silently removes an entry.
#
# compile <label> <workdir> <program.lpr> <outdir> <exe> <extra args...>
# ---------------------------------------------------------------------------
compile() {
   label=$1; workdir=$2; prog=$3; outdir=$4; exe=$5
   shift 5

   rm -rf "$outdir"
   mkdir -p "$outdir"
   log="$OUTROOT/$label-build.log"

   # -gl links the line-info unit, so a crash report carries a file and a line
   # rather than three raw addresses.  Carried over from Build-App.ps1; it is
   # the one debug switch that is worth its size for a program whose users
   # report faults by email.
   #
   # -gw2 -Xg are NOT carried over: -Xg writes the debug info to a separate file
   # through objcopy, which is a binutils dependency this script has no reason
   # to require before anything links at all.  Revisit when it does.
   # -gw2 ON DARWIN, AND THE REASON IS NOT THE ONE THIS COMMENT USED TO GIVE.
   #
   # IT CLAIMED: "-gl alone links FPC's STABS reader, and on Darwin there are no
   # stabs -- with DWARF requested, -gl links lnfodwrf instead and the same
   # backtrace names a unit and a line."  The first half is right.  THE SECOND
   # HALF IS FALSE, and it was measured false on 2026-09-27 rather than argued:
   #
   #   * a probe built with exactly these flags on mac-ci prints BARE ADDRESSES
   #   * it prints bare addresses with a matching .dSYM staged beside it too
   #   * it prints bare addresses with -gs (stabs) as well
   #   * THE SAME PROBE, SAME FLAGS, ON LINUX prints
   #         $0000000000401094  INNERMOST,  line 20 of dwarfprobe.lpr
   #     so the probe and the RTL hook are fine; Darwin is the difference
   #
   # WHY, from the RTL rather than from a guess.  FPC 3.2.2's exeinfo.pp
   # registers ONE reader for every darwin target:
   #
   #     {$ifdef darwin}  openproc: @OpenMachO32PPC;
   #                      findproc: @FindSectionMachO32PPC;
   #
   # That is a 32-bit PowerPC Mach-O reader.  OpenMachO32PPC does not even check
   # the magic -- it reads a 28-byte header and returns TRUE unconditionally --
   # and FindSectionMachO32PPC answers for '.stab' and '.stabstr' AND NOTHING
   # ELSE.  So a request for .debug_line can never be satisfied on Darwin under
   # 3.2.2, whatever the compiler was asked to emit.  It does not fail loudly; it
   # silently finds nothing, which is why this went unnoticed.
   #
   # (An FPC main checkout on that machine DOES have a 64-bit Mach-O reader and
   # .dSYM lookup by UUID.  That is where the fix lives, and it is not in 3.2.2.
   # Do not cite fpc_main's exeinfo.pp as though it were the shipping RTL -- that
   # mistake is what produced the false claim above.)
   #
   # SO WHY KEEP -gw2?  Because it is load-bearing for the OFFLINE path, which is
   # the one that actually works today.  ld64 leaves the DWARF in the .o files
   # and writes a debug map; `dsymutil` follows that map and collects a .dSYM,
   # and `atos` resolves against it -- proven the same day:
   #
   #     atos -o tr4w.dSYM/Contents/Resources/DWARF/tr4w -arch arm64 \
   #          -l 0x100000000 0x100000730
   #     -> P$DWARFPROBE_$$_INNERMOST (in dwarfprobe) (dwarfprobe.lpr:20)
   #
   # With -gs instead there is no DWARF for dsymutil to collect, so -gw2 is what
   # keeps macOS crash reports resolvable AT ALL -- by us, from the addresses and
   # the image base that uCrashLog.ReportImageBase already logs, not by the RTL
   # on the operator's machine.  Linux resolves in-process and needs none of it.
   #
   # NOTHING SHIPS A .dSYM TODAY, deliberately: 66 MB inside the bundle would
   # double it and the runtime cannot read it.  See docs/INSTALLER_DESIGN.md.
   _dbg='-gl'
   [ "$OS" = darwin ] && _dbg='-gl -gw2'

   # shellcheck disable=SC2086
   ( cd "$workdir" && "$FPC" -Mdelphi -Sc -T$OS -P$CPU $_dbg \
        -FU"$outdir" -o"$exe" $FI $FU "$@" "$prog" ) > "$log" 2>&1
   rc=$?

   errs=$(grep -cE '\bFatal:|\bError:' "$log" 2>/dev/null | head -1)
   say "  log      : $log"
   say "  errors   : $errs"
   if [ "$rc" -ne 0 ]; then
      say "  FAILED (exit $rc)"
      say "  first    : $(first_error "$log")"
      return 1
   fi
   if [ ! -f "$exe" ]; then
      # A zero exit with no binary is not success.  It means the compiler was
      # asked to build a unit rather than a program, or the link was skipped --
      # either way there is nothing to run and nothing to package.
      say "  FAILED: exit 0 but no binary at $exe"
      return 1
   fi
   say "  OK -> $exe ($(($(wc -c < "$exe") / 1024)) KB)"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 3b -- the language catalogues.
#
# tr4w_languages.res is a TRACKED binary the app and the tests link, generated
# from i18n/tr4w_*.po by Make-LanguageRes.ps1.  Windows regenerates it on every
# build; THIS platform cannot run that PowerShell script, but since 2026-12-19
# check-language-res.sh tries build/make_language_res.py (a Python port that
# calls fpcres directly -- fpcres was never actually Windows-only, only the
# generator script was) before FAILING the run on a pair that is still stale
# after the attempt.  Without this check, a .po committed without its .res
# shipped in no binary and nothing said so -- two catalogue commits sat
# unlinked for two weeks.  The build still goes on to the app stage so the
# summary stays a worklist.
# ---------------------------------------------------------------------------
stage_languages() {
   phase 'Language catalogues'
   _lr=$(sh "$BUILD_DIR/check-language-res.sh" 2>&1)
   _rc=$?
   say "$_lr" | sed 's/^/  /'
   case "$_rc" in
      0) record PASS 'languages' 'tr4w_languages.res matches the catalogues' ;;
      1) record FAIL 'languages' 'tr4w_languages.res is STALE: run build/make_language_res.py (or Build-App.ps1 on Windows) and commit the .res and .inputs' ;;
      *) record FAIL 'languages' 'could not compare tr4w_languages.res with the catalogues' ;;
   esac
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 4 -- the application.
# ---------------------------------------------------------------------------
stage_app() {
   phase 'Application'
   search_paths App
   # REMOVED BEFORE THE COMPILE, so "the binary is on disk" means "this run
   # produced it".  Without this a failed link leaves the PREVIOUS run's
   # executable sitting at the same path, and the packaging stage -- which asks
   # the disk, not a shell variable -- would cheerfully tar up a build nobody
   # made today.
   rm -f "$APP_EXE"
   # LANG_ENG selects the ENG string table.  VERSIONINFO_RES is deliberately NOT
   # passed: it links tr4w_versioninfo.res, which is a PE resource that neither
   # exists nor means anything here.
   if compile app "$TR4W_DIR" tr4w.lpr "$OUTROOT/app-$ARCH" "$APP_EXE" -dLANG_ENG; then
      record PASS 'app' "$APP_EXE"
      return 0
   fi
   record FAIL 'app' "$(first_error "$OUTROOT/app-build.log")"
   return 1
}

# ---------------------------------------------------------------------------
# STAGE 5 -- the unit tests.
#
# THE BINARY MUST LAND IN test/unit, not in build-out, and that is a requirement
# of the suites rather than tidiness: several resolve their data from ParamStr(0)
# (fixtures/, and ../../target/cty.dat).  Built anywhere else the result is 30
# red CTYDAT tests and a bare runtime error, neither of which points at the
# cause.
#
# They are run if they build.  Nothing is skipped to protect the exit code -- a
# red suite here is a finding, and a suite that will not even start is a bigger
# one.
# ---------------------------------------------------------------------------
#
# AND IT NEEDS A DISPLAY, which is not obvious and does not fail obviously.
#
# The test binary LINKS THE LCL, so gtk2 opens a display during unit
# initialisation -- before a single assertion runs.  On a headless box that is
#
#     Gtk-WARNING **: cannot open display:
#
# and an exit code of 1, which this stage then recorded as
# "FAIL unit tests (run) exit 1" with an empty tally beside it.  A RED RESULT
# FOR THE WRONG REASON is worse than a red result: it is the shape that gets
# looked at, dismissed as "the known flaky suite", and stops being read.
#
# The wrapping belongs HERE rather than in the caller (the release workflow
# used to wrap the whole script in xvfb-run) because this stage is the one that
# knows why a display is needed.  Wrapped here it is right for a developer over
# ssh, for CI, and for anything else that runs the script -- and the caller
# cannot forget it.
#
# macOS HAS NEITHER VARIABLE: Cocoa draws through the window server, which a
# logged-in console session provides whether or not the caller is in it.  Asking
# for DISPLAY there skipped the whole suite on the Apple silicon builder while
# the Intel one, which has XQuartz and so a DISPLAY, ran it.  A Mac with nobody
# logged in fails to start the suite, which the stage reports as a failure.
#
# If there is no display AND no xvfb-run, the stage does not run the tests and
# says exactly that.  It is still counted as not-completed -- see record() --
# so nothing goes green on a missing display either.
headless_prefix() {
   # An existing display is used as-is: xvfb-run inside a desktop session is
   # pointless, and nesting it inside an outer xvfb-run would be worse.
   if [ "$(uname -s)" = Darwin ]; then
      return 0
   fi
   if [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
      return 0
   fi
   if command -v xvfb-run >/dev/null 2>&1; then
      printf 'xvfb-run -a'
      return 0
   fi
   return 1
}

stage_tests() {
   phase 'Unit tests'
   search_paths Tests
   rm -f "$TEST_EXE"            # same reason as stage_app
   if ! compile tests "$TEST_DIR" tr4w_unit_tests.lpr "$OUTROOT/tests-$ARCH" "$TEST_EXE"; then
      record FAIL 'unit tests (build)' "$(first_error "$OUTROOT/tests-build.log")"
      return 1
   fi

   if XPRE=$(headless_prefix); then
      [ -n "$XPRE" ] && say '  no display -- running the suite under xvfb-run'
   else
      say '  NOT RUN: this binary links the LCL, so it needs a display, and this'
      say '  machine has neither one nor xvfb-run.  That is a MISSING DISPLAY,'
      say '  not a test result -- install xvfb (apt install xvfb) and re-run.'
      record SKIP 'unit tests (run)' 'no display and no xvfb-run -- not a test result'
      return 1
   fi

   runlog="$OUTROOT/tests-run.log"
   # Unquoted on purpose: $XPRE is either empty or the two words 'xvfb-run -a',
   # and it is built here, not taken from anywhere.
   # shellcheck disable=SC2086
   ( cd "$TEST_DIR" && $XPRE "$TEST_EXE" ) > "$runlog" 2>&1
   trc=$?
   summary=$(grep 'PASSED:' "$runlog" | tail -1)
   [ -n "$summary" ] && say "  $summary"
   if [ "$trc" -ne 0 ]; then
      # A display failure that got this far -- xvfb-run present but unable to
      # start a server, say -- is still not a test result, and is reported as
      # what it is rather than as a red suite.
      if grep -q 'cannot open display' "$runlog"; then
         say '  NOT RUN: the suite could not open a display (see the log).'
         sed -n '1,5p' "$runlog" | sed 's/^/    /'
         record SKIP 'unit tests (run)' 'could not open a display -- not a test result'
         return 1
      fi
      say "  FAILED (exit $trc)"
      judge_test_failures "$runlog" "$trc" "$summary"
      return $?
   fi
   record PASS 'unit tests' "${summary:-ran clean}"
   return 0
}

# A RED SUITE IS JUDGED AGAINST A SHORT, NAMED LIST OF KNOWN FAILURES, AND
# NOTHING ELSE IS FORGIVEN (issue #141, 2026-10-27).
#
# What this replaces printed the first TEN [FAIL] lines (head -10) and went on:
# the Linux suite had nineteen, and the nine after the cut were never shown.
# It also never said that the suite CRASHED -- an exception that ends the run
# part-way, after which no later suite executes at all. On Linux that was
# NewContestForm, so every suite behind it had not run, and the only trace was
# a 'CRASHED:' paragraph in a 25 MB log.
#
# So, in order:
#   * 'CRASHED:' in the log, or a non-zero exit with no [FAIL] line at all, is
#     a FAIL. A crash is never pinned: it hides what it did not run.
#   * every [FAIL] line is printed (capped at 80 lines, with the count).
#   * a line matching an extended regex in test/unit/known-failures-<os>.txt is
#     a KNOWN failure: printed under its own heading, counted in the PASS
#     detail. Each pin names its issue.
#   * a [FAIL] line matching no pin is a FAIL.
#   * a pin matching NO line is STALE, and a stale pin is a FAIL -- the list
#     can only shrink, the same rule as the corpus's known.*.diff pins.
# The pins are Linux's own file by name (linux, darwin) so one platform's
# defects can never excuse another's.
judge_test_failures() {
   jlog="$1"; jrc="$2"; jsummary="$3"
   jfail="$OUTROOT/tests-fail-lines.txt"
   jpins="$OUTROOT/tests-known-pins.txt"
   junexpected="$OUTROOT/tests-unexpected-fails.txt"
   grep '\[FAIL\]' "$jlog" > "$jfail" 2> /dev/null || true
   : > "$jpins"
   if [ -f "$TEST_DIR/known-failures-$OS.txt" ]; then
      # tr: .gitattributes gives every text file CRLF on checkout (eol=crlf),
      # and a carriage return left on a pattern makes it match nothing.
      tr -d '\r' < "$TEST_DIR/known-failures-$OS.txt" |
         grep -v -e '^#' -e '^[[:space:]]*$' > "$jpins" || true
   fi

   if [ -s "$jpins" ]; then
      grep -v -E -f "$jpins" "$jfail" > "$junexpected" 2> /dev/null || true
   else
      cp "$jfail" "$junexpected"
   fi
   jtotal=$(wc -l < "$jfail" | tr -d ' ')
   junexp=$(wc -l < "$junexpected" | tr -d ' ')
   jknown=$((jtotal - junexp))

   jstale=0
   while IFS= read -r pin; do
      [ -z "$pin" ] && continue
      if ! grep -q -E -e "$pin" "$jfail"; then
         jstale=$((jstale + 1))
         say "  STALE PIN (matches no failure, remove it from known-failures-$OS.txt): $pin"
      fi
   done < "$jpins"

   jcrash=0
   if grep -q '^CRASHED:' "$jlog"; then
      jcrash=1
      say '  THE SUITE CRASHED part-way, so the suites after the one named below never ran:'
      grep -A 3 '^CRASHED:' "$jlog" | sed 's/^/    /'
   fi

   if [ "$junexp" -gt 0 ]; then
      say "  $junexp UNEXPECTED failure(s):"
      head -80 "$junexpected" | cut -c1-240 | sed 's/^/    /'
      [ "$junexp" -gt 80 ] && say "    ... and $((junexp - 80)) more (build-out/tests-unexpected-fails.txt)"
   fi
   if [ "$jknown" -gt 0 ]; then
      say "  $jknown KNOWN failure(s), pinned in known-failures-$OS.txt (each names its issue):"
      grep -E -f "$jpins" "$jfail" | head -40 | cut -c1-200 | sed 's/^/    /'
   fi

   if [ "$junexp" -gt 0 ] || [ "$jstale" -gt 0 ] || [ "$jcrash" -eq 1 ] || [ "$jtotal" -eq 0 ]; then
      record FAIL 'unit tests (run)' "exit $jrc; $junexp unexpected, $jknown known, $jstale stale pin(s), crashed=$jcrash; $(printf '%s' "$jsummary" | cut -c1-60)"
      return 1
   fi
   record PASS 'unit tests' "$jknown KNOWN failure(s) pinned, nothing else failed; $(printf '%s' "$jsummary" | cut -c1-60)"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 6 -- tr4wserver.
#
# It is an LCL application since 2026-09-06, so it gets the same paths as the
# app, sqlite and fcl-db included since 2026-11-22 (its log is SQLite now).
# ---------------------------------------------------------------------------
stage_server() {
   phase 'TR4WServer'
   search_paths Server
   rm -f "$SERVER_EXE"          # same reason as stage_app
   if compile server "$SERVER_DIR" tr4wserver.lpr "$OUTROOT/server-$ARCH" "$SERVER_EXE"; then
      record PASS 'tr4wserver' "$SERVER_EXE"
      return 0
   fi
   record FAIL 'tr4wserver' "$(first_error "$OUTROOT/server-build.log")"
   return 1
}

# ---------------------------------------------------------------------------
# THE LANGUAGES THE BUNDLE DECLARES, TAKEN FROM THE RESOURCE THE BINARY LINKS.
#
# WHY THIS EXISTS AT ALL. macOS lists an application in System Settings >
# General > Language & Region > Applications only if the bundle DECLARES its
# localizations -- CFBundleLocalizations, or .lproj directories under
# Contents/Resources. TR4W has no .lproj and never will: its translations are
# .po catalogues compiled into the executable as RCDATA, which Cocoa cannot
# see. Without the declaration macOS says "TR4W doesn't support additional
# languages" and the operator has no per-app picker at all (NY4I, on mac-ci).
#
# THE LIST IS DERIVED, NEVER TYPED. A hand-written list here would be a second
# definition of what we ship, and it would drift the first time a catalogue is
# added or dropped -- silently, because nothing would compare the two.
#
# THE SOURCE OF TRUTH IS tr4w/res/tr4w_languages.res -- the resource that is
# {$R}-linked into the executable, built from i18n/*.po by
# build/Make-LanguageRes.ps1. It is deliberately NOT the i18n/ directory, which
# is one step upstream: a .po added without regenerating the .res is not in the
# binary, so declaring it would offer the operator a language that silently
# resolves to English.
#
# HOW IT IS READ. fpcres writes resource NAMES as UTF-16LE, so stripping NUL
# bytes leaves them as plain ASCII. The payload is the .po text and no shipped
# catalogue contains the string "TR4W_" (checked), so the match cannot pick up
# content; the LCL_<LANG> entries -- the Lazarus catalogues embedded beside
# ours -- are excluded by the prefix.
#
# THE SPELLING macOS WANTS is BCP 47. Our catalogue keys are lower case with an
# underscore and Apple uses a hyphen with an upper-case region, so pt_BR becomes
# pt-BR. Chinese is the one that is not mechanical: Apple identifies Chinese by
# SCRIPT rather than by country and its own picker offers zh-Hans / zh-Hant.
# Ours is the Simplified catalogue, so zh_CN is declared as zh-Hans.
#
# AND THE PROGRAM AGREES WITH THIS MAPPING RATHER THAN KEEPING ITS OWN. What
# macOS hands back once the operator picks one of these is read by
# uUILanguage.SystemUILanguage and mapped BACK by SystemLanguageCode, which
# turns pt-BR into pt_br and zh-Hans into zh_cn. The two are inverses of each
# other; when a region-qualified catalogue is added, both need the row.
#
# SERBIAN IS DECLARED 'sr', NOT 'sr-Latn', and that is worth knowing: our
# catalogue is Serbian in LATIN script (Dragan Acimovic YT3W), so 'sr-Latn' is
# arguably the truer tag. It is not used because nobody has confirmed how the
# macOS picker labels it, and 'sr' resolves to the same catalogue either way.
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# mac_bundle_openssl <bundle-dir> -- put OpenSSL INSIDE TR4W.app.
#
# WHY THIS EXISTS. Apple ships no libssl.dylib and has not for years, and FPC's
# TLS goes through OpenSSL. Through 5.0.15 TR4W on a Mac therefore depended on
# the OPERATOR having installed Homebrew: uOpenSSLLoader searched
# /opt/homebrew and /usr/local, and on a Mac with neither it found nothing, so
# every https:// URL in the program failed -- the country-file update, the
# TRMASTER update, the version check, POTA, the score post. The build machine
# HAS Homebrew, which is precisely why no build ever noticed.
#
# So the app carries its own, the way the Windows installer ships
# ssleay32.dll/libeay32.dll beside tr4w.exe. Contents/Frameworks is where a
# Mac application keeps its private dynamic libraries.
#
# THREE THINGS HAVE TO BE TRUE OR THE COPY IS USELESS:
#
#   1. its OWN install name must be @loader_path/<file>, not the absolute
#      Homebrew path it was built with -- otherwise dyld resolves it to a
#      directory that exists only on this machine;
#   2. every dependency it names must be rewritten the same way (libssl
#      references libcrypto BY ITS CELLAR PATH, version number and all);
#   3. it must be code-signed before the bundle is -- mac-sign.sh does that,
#      and refuses to run if it finds nothing here to sign.
#
# AND IT FAILS RATHER THAN SHIP WITHOUT IT. A bundle with no TLS is the exact
# state this replaces, and it is invisible until an operator tries to download
# something. There is no "carry on without OpenSSL" path.
#
# THE VERSION IS RECORDED, in the log and in the bundle. Homebrew moves under
# this box without asking (it has broken a build here before by upgrading Qt),
# so "which OpenSSL did 5.0.16 ship" has to be answerable from the artifact.
# ---------------------------------------------------------------------------
mac_openssl_source_dir() {
   # Explicit wins: a build that must pin a particular OpenSSL says so.
   if [ -n "${TR4W_MAC_OPENSSL_DIR:-}" ]; then
      printf '%s\n' "$TR4W_MAC_OPENSSL_DIR"
      return 0
   fi
   if command -v brew > /dev/null 2>&1; then
      _p=$(brew --prefix openssl@3 2>/dev/null)
      if [ -n "$_p" ] && [ -d "$_p/lib" ]; then
         printf '%s\n' "$_p/lib"
         return 0
      fi
   fi
   for _d in /opt/homebrew/opt/openssl@3/lib /usr/local/opt/openssl@3/lib; do
      if [ -d "$_d" ]; then
         printf '%s\n' "$_d"
         return 0
      fi
   done
   return 1
}

# The one libssl/libcrypto in a directory. EXACTLY ONE, because a directory
# holding both a 1.1 and a 3 gives no honest way to choose here and a wrong
# choice is a bundle that loads the wrong library on every Mac.
mac_openssl_pick() {
   _dir=$1
   _base=$2
   _n=0
   _hit=''
   for _f in "$_dir/$_base".*.dylib; do
      [ -f "$_f" ] || continue
      _n=$((_n + 1))
      _hit=$(basename "$_f")
   done
   [ "$_n" = 1 ] || return 1
   printf '%s\n' "$_hit"
}

mac_bundle_openssl() {
   _bundle=$1
   _fw="$_bundle/Contents/Frameworks"

   if ! _src=$(mac_openssl_source_dir); then
      say '  FAILED: no OpenSSL to bundle. macOS ships none, and TR4W.app must'
      say '  carry its own or it has no TLS at all -- every https:// URL in the'
      say '  program would fail on any Mac without Homebrew.'
      say '  Install it with "brew install openssl@3", or set'
      say '  TR4W_MAC_OPENSSL_DIR to a directory holding libssl/libcrypto.'
      return 1
   fi

   _ssl=$(mac_openssl_pick "$_src" libssl) || {
      say "  FAILED: $_src does not hold exactly one libssl.*.dylib."
      say '  Set TR4W_MAC_OPENSSL_DIR to name the one to ship.'
      return 1
   }
   _crypto=$(mac_openssl_pick "$_src" libcrypto) || {
      say "  FAILED: $_src does not hold exactly one libcrypto.*.dylib."
      say '  Set TR4W_MAC_OPENSSL_DIR to name the one to ship.'
      return 1
   }

   mkdir -p "$_fw" || return 1
   for _f in "$_ssl" "$_crypto"; do
      cp "$_src/$_f" "$_fw/$_f" || return 1
      # Homebrew's copies are read-only and install_name_tool rewrites in place.
      chmod u+w "$_fw/$_f" || return 1
      install_name_tool -id "@loader_path/$_f" "$_fw/$_f" 2>/dev/null || {
         say "  FAILED: install_name_tool could not set the id of $_f"
         return 1
      }
   done

   # Rewrite every dependency that is not part of the OS. libssl names
   # libcrypto by its full Cellar path, version number and all, so this is
   # read out of the file rather than written down here.
   for _f in "$_ssl" "$_crypto"; do
      for _dep in $(otool -L "$_fw/$_f" | tail -n +2 | awk '{print $1}'); do
         case "$_dep" in
            /usr/lib/*|/System/*|@loader_path/*) continue ;;
         esac
         install_name_tool -change "$_dep" "@loader_path/$(basename "$_dep")" \
            "$_fw/$_f" 2>/dev/null || {
            say "  FAILED: install_name_tool could not repoint $_dep in $_f"
            return 1
         }
      done
   done

   # RE-SIGN, AND IT IS NOT OPTIONAL ON APPLE SILICON.
   #
   # install_name_tool rewrites the Mach-O in place and INVALIDATES the code
   # signature it was shipped with -- Homebrew's dylibs carry an ad-hoc one.
   # arm64 requires a valid signature on every image, so dyld does not report
   # a bad library: it SIGKILLs the process. Measured here 2026-09-21, before
   # this step existed: the probe died with signal 9 and printed nothing at
   # all, not one line, because the kill happens at dlopen.
   #
   # AD-HOC IS THE RIGHT SIGNATURE TO PUT BACK HERE. This runs on every build,
   # signed or not, and a developer build has no Developer ID to offer; when
   # TR4W_MAC_SIGN=1 mac-sign.sh replaces these with the real identity a few
   # lines later. What this guarantees is that an UNSIGNED build is not
   # silently a build that kills itself the first time it fetches anything.
   for _f in "$_ssl" "$_crypto"; do
      codesign --force --sign - "$_fw/$_f" 2>/dev/null || {
         say "  FAILED: could not ad-hoc re-sign $_f after install_name_tool"
         return 1
      }
      codesign --verify --strict "$_fw/$_f" 2>/dev/null || {
         say "  FAILED: $_f does not verify after re-signing"
         return 1
      }
   done

   # PROVE IT, on the copies and not on the originals. Anything still naming an
   # absolute path outside /usr/lib or /System resolves on this machine and
   # nowhere else, which is a bundle that works here and fails everywhere.
   _bad=''
   for _f in "$_ssl" "$_crypto"; do
      for _dep in $(otool -L "$_fw/$_f" | tail -n +2 | awk '{print $1}'); do
         case "$_dep" in
            /usr/lib/*|/System/*|@loader_path/*) ;;
            *) _bad="$_bad $_f:$_dep" ;;
         esac
      done
   done
   if [ -n "$_bad" ]; then
      say "  FAILED: bundled OpenSSL still names paths outside the bundle:$_bad"
      return 1
   fi

   # WHICH OpenSSL THIS IS, answerable from the artifact and from the log.
   # `pwd -P` resolves Homebrew's opt/ symlink to the Cellar directory, whose
   # name carries the exact version.
   _real=$(cd "$_src" && pwd -P)
   {
      printf 'TR4W %s bundles OpenSSL from:\n' "$TR4W_VERSION"
      printf '  source    %s\n' "$_src"
      printf '  resolved  %s\n' "$_real"
      printf '  libraries %s %s\n' "$_ssl" "$_crypto"
   } > "$_bundle/Contents/Resources/OPENSSL_VERSION.txt"
   say "  OpenSSL  : $_ssl, $_crypto"
   say "  from     : $_real"
   return 0
}

# ---------------------------------------------------------------------------
# libtailcat (issue 293): the multi-op link through a Tailcat tunnel.
#
# BUILT, NOT COMMITTED: build-tailcat.sh makes it from the commit pinned in
# tailcat.pin, the same pin the Windows job uses, and that script's header says
# why.  This function only PLACES the result, and where depends on the
# platform because uAppPaths.PrivateLibraryDir does:
#     Linux   beside the binary           $stage/libtailcat.so
#     macOS   Contents/Frameworks         BEFORE mac-sign.sh runs, which signs
#                                         every file there with the hardened
#                                         runtime (one unsigned dylib fails
#                                         notarization of the whole bundle)
# The licence texts of everything linked travel with it, as on Windows.
#
# IT FAILS THE STAGE when the library cannot be built, like the Windows step: a
# release that quietly lacked it would turn "Use Tailcat" into a warning on
# every user's screen.  TR4W_SKIP_TAILCAT=1 is the explicit way out for a
# developer build on a machine with no network; it is never set in CI.
#
#    package_tailcat <directory for the library> <directory for the notices>
# ---------------------------------------------------------------------------
package_tailcat() {
   _libdir=$1
   _notedir=$2

   if [ "${TR4W_SKIP_TAILCAT:-0}" = 1 ]; then
      say '  libtailcat: SKIPPED (TR4W_SKIP_TAILCAT=1) -- this package cannot use Tailcat'
      return 0
   fi

   if ! sh "$BUILD_DIR/build-tailcat.sh" --jobs 2; then
      say '  FAILED: libtailcat did not build; see build-tailcat above.'
      return 1
   fi

   if [ "$OS" = darwin ]; then
      _name=libtailcat.dylib
   else
      _name=libtailcat.so
   fi
   # TAILCAT_WORK (set by CI to a directory outside the workspace, which
   # actions/checkout cleans) moves build-tailcat.sh's output; read the same
   # variable here or this check looks in the wrong place.
   _built="${TAILCAT_WORK:-$OUTROOT/tailcat}/$ARCH"
   if [ ! -f "$_built/$_name" ] || [ ! -f "$_built/libtailcat-NOTICES.txt" ]; then
      say "  FAILED: build-tailcat exited 0 but $_built lacks $_name or its notices."
      return 1
   fi

   mkdir -p "$_libdir" "$_notedir" || return 1
   cp "$_built/$_name" "$_libdir/$_name" || return 1
   cp "$_built/libtailcat-NOTICES.txt" "$_notedir/libtailcat-NOTICES.txt" || return 1

   if [ "$OS" = darwin ]; then
      chmod u+w "$_libdir/$_name" || return 1
      # Name it where it will sit, as the OpenSSL copies are.  This rewrites
      # the Mach-O and so invalidates the signature Go's linker gave it, and
      # arm64 kills a process that loads an image with a bad one -- so it is
      # re-signed ad hoc here, and mac-sign.sh replaces that with the real
      # identity when TR4W_MAC_SIGN=1.
      install_name_tool -id "@loader_path/$_name" "$_libdir/$_name" 2>/dev/null || {
         say "  FAILED: install_name_tool could not set the id of $_name"
         return 1
      }
      codesign --force --sign - "$_libdir/$_name" 2>/dev/null || {
         say "  FAILED: could not ad-hoc re-sign $_name"
         return 1
      }
      codesign --verify --strict "$_libdir/$_name" 2>/dev/null || {
         say "  FAILED: $_name does not verify after re-signing"
         return 1
      }
      # Only the OS may be named by absolute path, as for OpenSSL: anything
      # else resolves on this machine and nowhere else.
      _bad=''
      for _dep in $(otool -L "$_libdir/$_name" | tail -n +2 | awk '{print $1}'); do
         case "$_dep" in
            /usr/lib/*|/System/*|@loader_path/*) ;;
            *) _bad="$_bad $_dep" ;;
         esac
      done
      if [ -n "$_bad" ]; then
         say "  FAILED: $_name names paths outside the OS:$_bad"
         return 1
      fi
      # What the library asks of the OS, for the log: Info.plist promises
      # $MAC_MIN_OS and Go sets its own floor.  Read it, do not assume it.
      say "  tailcat  : $_name, $(otool -l "$_libdir/$_name" | awk '/minos/ { print "minos " $2; exit }')"
   else
      say "  tailcat  : $_name, $(($(wc -c < "$_libdir/$_name") / 1024)) KB"
   fi
   return 0
}

# ---------------------------------------------------------------------------
# THE PINNED HAMLIB, Linux only (build-hamlib.sh names the version).
#
# It goes BESIDE THE BINARY, the first place uHamLibDirect looks
# (PrivateLibraryDir), and is loaded by that full path, so a system copy does
# not take its place.  Its own dependencies (libusb) are the system's in the
# tarball; build-appimage.sh adds them to the AppImage.  No HamLib, no package.
# ---------------------------------------------------------------------------
package_hamlib() {
   _dir=$1

   if ! sh "$BUILD_DIR/build-hamlib.sh"; then
      say '  FAILED: HamLib did not build; see build-hamlib above.'
      return 1
   fi
   # The same variable build-hamlib.sh reads, which CI sets.
   _prefix="${HAMLIB_WORK:-$OUTROOT/hamlib}/prefix"
   if [ ! -f "$_prefix/lib/libhamlib.so.4" ]; then
      say "  FAILED: build-hamlib exited 0 with no $_prefix/lib/libhamlib.so.4"
      return 1
   fi

   # cp -L turns the prefix's symlink into a real file under the soname the
   # program asks for.
   cp -L "$_prefix/lib/libhamlib.so.4" "$_dir/libhamlib.so.4" || return 1
   strip --strip-unneeded "$_dir/libhamlib.so.4" || return 1

   # THE LICENCE TEXTS TRAVEL WITH THE LIBRARY (docs/THIRD_PARTY_NOTICES.md).
   for _f in tr4w-source.txt COPYING.LIB COPYING; do
      [ -f "$_prefix/$_f" ] || { say "  FAILED: no $_prefix/$_f"; return 1; }
   done
   {
      echo "libhamlib.so.4 -- Hamlib (https://hamlib.github.io/), LGPL-2.1-or-later."
      echo "Unmodified, built from this source release:"
      cat "$_prefix/tr4w-source.txt"
      echo "It is a separate shared library and may be replaced with another build."
      echo ""
      cat "$_prefix/COPYING.LIB"
      echo ""
      cat "$_prefix/COPYING"
   } > "$_dir/libhamlib-NOTICES.txt" || return 1

   say "  hamlib   : libhamlib.so.4, $(($(wc -c < "$_dir/libhamlib.so.4") / 1024)) KB"
   return 0
}

mac_bundle_localizations() {
   res="$TR4W_DIR/res/tr4w_languages.res"
   [ -f "$res" ] || return 0
   LC_ALL=C tr -d '\000' < "$res" \
      | LC_ALL=C grep -ao 'TR4W_[A-Z][A-Z_]*' \
      | sort -u \
      | while read -r name; do
           code=${name#TR4W_}
           case "$code" in
              ZH_CN)
                 printf '    <string>zh-Hans</string>\n'
                 ;;
              *_*)
                 printf '    <string>%s-%s</string>\n' \
                    "$(printf '%s' "${code%%_*}" | tr '[:upper:]' '[:lower:]')" \
                    "${code#*_}"
                 ;;
              *)
                 printf '    <string>%s</string>\n' \
                    "$(printf '%s' "$code" | tr '[:upper:]' '[:lower:]')"
                 ;;
           esac
        done
}

# ---------------------------------------------------------------------------
# THE FINDER ICON, AND WHY IT IS BUILT HERE RATHER THAN COMMITTED.
#
# NY4I, 2026-09-28, after installing the 5.0.24 .pkg: the Dock showed the TR4W
# mark and the Applications folder showed the generic placeholder.  Those are
# two different icons with two different sources, which is the whole reason
# they disagreed.  The LCL sets the DOCK icon at run time from the Windows
# resource the binary already carries, so the Dock is right even in a bundle
# that holds no artwork at all.  FINDER never runs the program: it reads
# CFBundleIconFile and the .icns beside it, and the bundle had neither.
#
# .icns IS GENERATED, NOT TRACKED.  The tracked art is tr4w/res/icon/*.png,
# written by tools/make_app_icon.py, and iconutil turns it into an .icns in
# about a second.  Committing the .icns as well would give one piece of
# artwork two representations in the tree, free to drift, with nothing
# comparing them -- and the one a Mac actually shows would be the one nobody
# can read in a diff.  The cost is that generating needs iconutil, which
# exists only on macOS, and that cost is paid by nobody: this runs inside the
# darwin arm of the packaging stage, so no Linux or Windows build reaches it.
#
# FAIL, DO NOT WARN.  A missing icon here reproduces exactly the defect that
# was reported, and it stays invisible until somebody opens Applications --
# the build would look entirely successful.  iconutil is part of the base
# system, so a failure means either the artwork is wrong or the toolchain is,
# and both are worth stopping for.
#
# THE NAMES ARE APPLE'S, NOT OURS.  iconutil rejects any other spelling, and
# an @2x entry is the NEXT SIZE UP at the same logical dimensions -- so 1024
# is icon_512x512@2x.png, and 32 appears twice: once as icon_32x32.png and
# once as icon_16x16@2x.png.
mac_bundle_icon() {
   _bundle=$1
   _art="$TR4W_DIR/res/icon"
   _iconset="$OUTROOT/tr4w.iconset"

   if ! command -v iconutil >/dev/null 2>&1; then
      say '  FAILED: iconutil not found -- the Finder icon cannot be built.'
      return 1
   fi

   # OUTSIDE THE STAGE ON PURPOSE.  $stage is the tarball root and the disk
   # image root; a working directory created inside it would ship if anything
   # below returned early.
   rm -rf "$_iconset"
   mkdir -p "$_iconset" || return 1

   # <source size>:<Apple's name>, one pair per word.
   for _pair in \
      16:icon_16x16 32:icon_16x16@2x 32:icon_32x32 64:icon_32x32@2x \
      128:icon_128x128 256:icon_128x128@2x 256:icon_256x256 \
      512:icon_256x256@2x 512:icon_512x512 1024:icon_512x512@2x
   do
      _png="$_art/tr4w_${_pair%%:*}.png"
      if [ ! -f "$_png" ]; then
         say "  FAILED: icon artwork missing: $_png"
         say '  Regenerate it with: python3 tools/make_app_icon.py'
         rm -rf "$_iconset"
         return 1
      fi
      if ! cp "$_png" "$_iconset/${_pair#*:}.png"; then
         rm -rf "$_iconset"
         return 1
      fi
   done

   _icns="$_bundle/Contents/Resources/TR4W.icns"
   if ! iconutil -c icns "$_iconset" -o "$_icns"; then
      say '  FAILED: iconutil could not build TR4W.icns from the artwork.'
      rm -rf "$_iconset"
      return 1
   fi
   rm -rf "$_iconset"
   say "  icon     : TR4W.icns ($(($(wc -c < "$_icns") / 1024)) KB, 16..1024 px)"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 7 -- packaging.
#
# WHAT A LINUX RELEASE SHOULD BE, since there is no NSIS and no precedent in
# this tree.  A tarball, not a .deb and not an AppImage, for two reasons: a
# tarball needs nothing installed to produce and nothing installed to unpack,
# and TR4W's runtime layout is already relocatable -- the program resolves its
# data from its own directory (ParamStr(0)), which is what makes the corpus and
# the unit tests work at all.  So the natural Linux artifact is the target/
# directory with a binary in it, which is precisely what the Windows installer
# lays down under $INSTDIR.
#
# A .deb or an AppImage is a better answer for actual distribution and both are
# downstream of this: neither is worth designing while the binary does not link,
# and both would need the shared-library question settled first.
#
# THE PAYLOAD IS TAKEN FROM full.nsi, minus what Windows owns:
#
#   shipped      tr4w, tr4wserver, cty.dat, TRMASTER.DTA, cacert.pem, dom/,
#                r150s.dat, rfobl.dat,
#                cluster_commands.txt.sample, i18n help catalogues
#   NOT shipped  every .dll.  sqlite3 and OpenSSL are PACKAGES on Linux,
#                resolved by the dynamic linker from the system, and so are
#                HamLib's own dependencies (libusb).
#   SHIPPED      on Linux, the pinned libhamlib.so.4 beside the binary
#                (package_hamlib).  inpout32 has no Linux counterpart at all --
#                LPT keying there is ppdev, which is a port, not a packaging
#                question.
#   NOT shipped  tr4w.dbg.  -Xg is not passed (see compile), so there is none.
#
# It is deliberately built from the STAGED FILES rather than from a manifest of
# names: a file listed and missing must fail the stage, because a tarball that
# is quietly short is the packaging equivalent of a stale .ppu.
# ---------------------------------------------------------------------------
stage_package() {
   phase 'Package'

   if [ ! -f "$APP_EXE" ]; then
      say "  NOT ATTEMPTED: there is no application binary at $APP_EXE."
      say '  Nothing is faked here -- a tarball without tr4w in it would be an'
      say '  artifact that exists only to make this script exit 0.'
      record SKIP 'package' 'no application binary'
      return 1
   fi

   stage="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH"
   rm -rf "$stage"
   mkdir -p "$stage"

   missing=''
   # cacert.pem is the trusted root bundle. It is not optional decoration:
   # without it no server certificate can be verified, on any platform, and
   # FPC does not fall back to a system trust store -- see uTLSTrust.pas.
   for f in cty.dat TRMASTER.DTA r150s.dat rfobl.dat \
            cluster_commands.txt.sample cacert.pem trcluster.dat; do
      if [ -f "$TARGET/$f" ]; then
         cp "$TARGET/$f" "$stage/"
      else
         missing="$missing $f"
      fi
   done
   if [ -d "$TARGET/dom" ]; then
      cp -R "$TARGET/dom" "$stage/dom"
   else
      missing="$missing dom/"
   fi
   # THE INSTALL NOTES TRAVEL WITH THE ARCHIVE, and that is the point of them.
   #
   # A tester who unpacks this has no repository and no wiki -- so a dependency
   # list that lives anywhere else is a dependency list they do not have. The
   # two things that stop TR4W starting on a stock machine are a glibc older
   # than 2.34 and a missing GTK 2, and neither produces a message anyone can
   # act on without being told what it means.
   #
   # NOT FATAL IF ABSENT: a build from a tree without docs/ still produces a
   # working archive, and refusing to package over a missing README would be
   # the wrong trade.
   readme="$REPO/docs/INSTALL_$(echo "$OS" | tr '[:lower:]' '[:upper:]').md"
   if [ -f "$readme" ]; then
      cp "$readme" "$stage/README-INSTALL.md"
   else
      say "  note: no $readme -- the archive ships without install notes."
   fi

   if [ -d "$REPO/i18n" ]; then
      mkdir -p "$stage/help"
      # The help catalogues only; the rest of i18n/ is source for the build.
      for p in "$REPO"/i18n/help_*.po; do
         [ -f "$p" ] && cp "$p" "$stage/help/"
      done
   fi

   # THE PAYLOAD IS THE SAME ON BOTH; ONLY THE LAYOUT DIFFERS.
   #
   # On Linux the binary sits beside its data, which is what a tarball unpacked
   # into ~/tr4w should look like.
   #
   # ON MACOS IT HAS TO BE AN .app BUNDLE, and that is not decoration. A bare
   # Mach-O executable launched from Finder gets no Dock icon, no menu bar and
   # no application activation -- Cocoa decides an app IS an app by finding an
   # Info.plist in Contents/. TR4W would run and appear to do nothing.
   #
   # THE LAYOUT INSIDE THE BUNDLE IS PRESCRIBED by Apple, not chosen here:
   #     TR4W.app/Contents/Info.plist       what makes it an application
   #     TR4W.app/Contents/MacOS/tr4w       the executable, named by the plist
   #     TR4W.app/Contents/Resources/       cty.dat, dom/, the rest
   #
   # SIGNING IS CONDITIONAL, AND IT IS OFF BY DEFAULT. With TR4W_MAC_SIGN=1
   # and the notary credentials set, the bundle, the server binary and the
   # disk image are signed with a Developer ID, notarized and stapled by
   # build/mac-sign.sh -- see the block after the payload check. Without it
   # the artifacts are unsigned, Gatekeeper refuses them on any Mac but the
   # one that built them, and the run says so rather than pretending
   # otherwise.
   if [ "$OS" = darwin ]; then
      bundle="$stage/TR4W.app"
      mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
      # Move the data payload inside the bundle, where a Mac app finds it.
      #
      # A FAILED MOVE FAILS THE STAGE, naming the item. This was
      # `mv ... 2>/dev/null || true`, which shipped a bundle missing whatever
      # would not move, with no error anywhere (GitHub issue #90). Every item
      # is still attempted, so one run names ALL of them, not just the first.
      _mvfailed=''
      for item in "$stage"/*; do
         case "$item" in
            "$bundle") continue ;;
         esac
         if ! mv "$item" "$bundle/Contents/Resources/"; then
            _mvfailed="$_mvfailed $(basename "$item")"
         fi
      done
      if [ -n "$_mvfailed" ]; then
         say "  FAILED: could not move into TR4W.app/Contents/Resources:$_mvfailed"
         record FAIL 'package' "could not move into the bundle:$_mvfailed"
         return 1
      fi
      cp "$APP_EXE" "$bundle/Contents/MacOS/tr4w"
      chmod +x "$bundle/Contents/MacOS/tr4w"

      # TLS, and it is not optional -- see the header on mac_bundle_openssl.
      # A failure here stops the stage: an app that cannot fetch CTY.DAT is
      # not an artifact worth producing, and the absence is invisible until an
      # operator tries.
      if ! mac_bundle_openssl "$bundle"; then
         record FAIL 'package' 'OpenSSL could not be bundled into TR4W.app'
         return 1
      fi

      # Tailcat, beside OpenSSL so mac-sign.sh signs it with the rest.
      if ! package_tailcat "$bundle/Contents/Frameworks" "$bundle/Contents/Resources"; then
         record FAIL 'package' 'libtailcat could not be built into TR4W.app'
         return 1
      fi

      # The Finder icon.  See the header on mac_bundle_icon for why this is
      # generated rather than tracked, and why it fails instead of warning.
      if ! mac_bundle_icon "$bundle"; then
         record FAIL 'package' 'the Finder icon could not be built into TR4W.app'
         return 1
      fi

      # FAIL RATHER THAN DECLARE NOTHING. An empty list here is not a
      # cosmetic loss: it is the exact state NY4I hit on the bench, where
      # macOS reports that TR4W supports no additional languages, and it
      # would look identical to a build that simply ships one language.
      localizations=$(mac_bundle_localizations)
      if [ -z "$localizations" ]; then
         say '  FAILED: no languages could be read from tr4w/res/tr4w_languages.res,'
         say '  so the bundle would declare none and the macOS per-app language'
         say '  picker would refuse TR4W.'
         record FAIL 'package' 'no CFBundleLocalizations could be derived'
         return 1
      fi

      # ENGLISH IS ADDED, NOT READ: it is the compiled-in language and has
      # no catalogue, so the .res holds no TR4W_EN (tr4w_en.po was deleted
      # 2026-10-21). Added AFTER the check above, so an unreadable .res
      # still fails rather than declaring English alone.
      localizations="    <string>en</string>
$localizations"

      cat > "$bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>              <string>TR4W</string>
  <key>CFBundleDisplayName</key>       <string>TR4W</string>
  <key>CFBundleExecutable</key>        <string>tr4w</string>
  <key>CFBundleIconFile</key>          <string>TR4W</string>
  <key>CFBundleIdentifier</key>        <string>net.tr4w.TR4W</string>
  <key>CFBundlePackageType</key>       <string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$TR4W_VERSION</string>
  <key>CFBundleVersion</key>           <string>$TR4W_VERSION</string>
  <key>CFBundleDevelopmentRegion</key> <string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
$localizations
  </array>
  <key>NSHighResolutionCapable</key>   <true/>
  <key>LSMinimumSystemVersion</key>    <string>$MAC_MIN_OS</string>
</dict>
</plist>
PLIST
      if [ -f "${SERVER_EXE:-}" ]; then
         mkdir -p "$stage/server"
         cp "$SERVER_EXE" "$stage/server/tr4wserver"
      else
         missing="$missing tr4wserver"
      fi
   else
      cp "$APP_EXE" "$stage/tr4w"
      # Desktop entries use the same artwork as the macOS bundle and AppImage.
      # Include the standard hicolor layout so an installed tarball can expose
      # its icon to Linux application menus on x86_64 and Raspberry Pi alike.
      mkdir -p "$stage/share/applications" || return 1
      # CR stripped: a launcher rejects it, and a runner checkout may be stale CRLF.
      tr -d '\r' < "$TR4W_DIR/res/icon/tr4w.desktop" > "$stage/share/applications/tr4w.desktop" || return 1
      for _icon_size in 16 32 64 128 256 512; do
         _icon="$TR4W_DIR/res/icon/tr4w_${_icon_size}.png"
         if [ ! -f "$_icon" ]; then
            record FAIL 'package' "missing Linux icon: $_icon"
            return 1
         fi
         mkdir -p "$stage/share/icons/hicolor/${_icon_size}x${_icon_size}/apps" || return 1
         cp "$_icon" "$stage/share/icons/hicolor/${_icon_size}x${_icon_size}/apps/tr4w.png" || return 1
      done
      # Beside the binary, which is where PrivateLibraryDir looks.  The
      # AppImage copies $stage into usr/bin, so it carries it too.
      if ! package_tailcat "$stage" "$stage"; then
         record FAIL 'package' 'libtailcat could not be built'
         return 1
      fi
      # The AppImage takes HamLib from here too.
      if ! package_hamlib "$stage"; then
         record FAIL 'package' 'HamLib could not be built'
         return 1
      fi
      if [ -f "${SERVER_EXE:-}" ]; then
         mkdir -p "$stage/server"
         cp "$SERVER_EXE" "$stage/server/tr4wserver"
      else
         missing="$missing tr4wserver"
      fi
   fi

   if [ -n "$missing" ]; then
      say "  FAILED: payload incomplete --$missing"
      record FAIL 'package' "missing:$missing"
      return 1
   fi

   # -----------------------------------------------------------------
   # AN AD-HOC SIGNATURE OVER THE WHOLE BUNDLE, EVEN WITHOUT TR4W_MAC_SIGN.
   #
   # Without this, only the individual dylibs/frameworks were ad-hoc signed
   # (above), and the bare Mach-O executable carried whatever ad-hoc
   # signature the linker itself attaches at link time -- which covers the
   # executable only, not Contents/Resources. `codesign --verify --deep
   # --strict` on a bundle built that way reports "code has no resources
   # but signature indicates they must be present", Sealed Resources: none.
   # macOS treats that as a signature it cannot trust and falls back to a
   # generic icon for the WHOLE bundle -- confirmed on the bench,
   # 2026-12-18: a developer build copied to ~/Applications showed a
   # generic icon in both Finder and the Dock, on the SAME machine that
   # built it, and no Dock restart or icon-cache reset fixed it, because
   # the bundle itself had never actually been sealed.
   #
   # Free, and harmless when TR4W_MAC_SIGN=1: codesign --force replaces any
   # existing signature, so mac-sign.sh's real Developer-ID sign just below
   # supersedes this one. This step is for the OTHER case -- the unsigned,
   # no-credentials developer build, which is every build without
   # TR4W_MAC_SIGN=1.
   # -----------------------------------------------------------------
   if [ "$OS" = darwin ]; then
      if ! codesign --force --deep --sign - "$bundle" 2>&1; then
         say '  WARNING: could not ad-hoc sign the whole bundle; Finder may show a generic icon.'
      fi
   fi

   # -----------------------------------------------------------------
   # macOS: SIGN AND NOTARIZE THE STAGE BEFORE ANYTHING IS ARCHIVED.
   #
   # THE ORDER IS WHY THIS LIVES HERE rather than in the release workflow.
   # Both macOS artifacts are built FROM $stage, and a notarization ticket is
   # stapled INTO TR4W.app -- so an archive rolled before stapling carries an
   # app with no ticket, and the Mac that downloads it has nothing to verify
   # offline. Signing afterwards in CI would mean re-creating the tarball and
   # the disk image there: a second copy of this packaging logic, in a second
   # language, exercised on a different machine, which is exactly the drift
   # this one-implementation script exists to prevent.
   #
   # AND IT MAKES AN UNSIGNED ARTIFACT UNREACHABLE. If signing fails, this
   # returns with NO tarball and NO disk image on disk, so there is nothing
   # for a later step to find and upload. The alternative -- build both, then
   # delete them if signing fails -- is one forgotten `rm` away from
   # publishing the artifact it was meant to prevent.
   #
   # OPT-IN, AND FAIL-CLOSED ONCE IN. Without TR4W_MAC_SIGN=1 a developer
   # build behaves exactly as it did and says out loud that it is unsigned.
   # CI sets it, so a missing credential THERE fails the stage instead of
   # quietly shipping. There is no middle setting.
   # -----------------------------------------------------------------
   SIGNING=0
   if [ "$OS" = darwin ] && [ "${TR4W_MAC_SIGN:-0}" = 1 ]; then
      SIGNING=1
      if ! sh "$BUILD_DIR/mac-sign.sh" app "$stage"; then
         say '  FAILED: the app bundle could not be signed, notarized and stapled.'
         say '  NOTHING IS ARCHIVED. An unsigned tarball or disk image here would'
         say '  be indistinguishable from a signed one to every step after this.'
         record FAIL 'package' 'sign/notarize failed -- no artifact produced'
         return 1
      fi
   fi

   # ON MACOS, A DMG AS WELL -- AND BOTH, NOT ONE.
   #
   # The DMG is the distributable: notarization staples its ticket to a disk
   # image or a directly-submitted zip, and a .tar.gz carries no ticket of its
   # own -- what it carries is the stapled app inside it, which is why the
   # order above matters.
   #
   # THE TARBALL STAYS because deploy-mac.sh globs
   # build-out/dist/tr4w-*-darwin.tar.gz, reads its inner directory with
   # `tar tzf` and extracts it to ~/Applications. Replacing it would break the
   # local deploy path to buy nothing.
   #
   # Same $stage for both, so the two artifacts cannot drift in content.
   #
   # IT IS BUILT BEFORE THE TARBALL, which is a change (2026-09-20): the image
   # is created, signed, notarized and stapled first, so a rejected submission
   # leaves NEITHER artifact behind. Built the other way round, a rejected
   # image would leave a perfectly good tarball beside it and the run would
   # look half-successful.
   dmg=''
   if [ "$OS" = darwin ]; then
      dmg="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH.dmg"
      rm -f "$dmg"

      # THE IMAGE IS BUILT FROM ITS OWN ROOT, NOT FROM $stage, and one
      # symlink is the entire reason.
      #
      # A macOS disk image is expected to open showing the application beside
      # an "Applications" folder, so that installing is a drag from one to the
      # other (NY4I, 2026-09-24: "it makes it easier for deployment").  That
      # folder is nothing but a symbolic link to /Applications -- Finder draws
      # the real folder's icon for it.  It is not a Finder alias file and does
      # not need to be one.
      #
      # IT MUST NOT GO INTO $stage, BECAUSE $stage IS ALSO THE TARBALL'S ROOT.
      # deploy-mac.sh extracts that tarball into ~/Applications, so a member
      # named Applications pointing at an absolute path outside the archive is
      # at best confusing and at worst an extraction that writes through the
      # link.  The image therefore gets a copy of the stage plus the link, and
      # the tarball is left exactly as it was.
      #
      # ditto, NOT cp: by this point the stage holds a SIGNED and STAPLED
      # bundle, and ditto is the copy that preserves extended attributes, ACLs
      # and symlinks.  Nothing is assumed about that -- the app inside the
      # mounted image is what `spctl` and `codesign --verify --deep` are run
      # against during verification, so a copy that damaged the seal shows up
      # as a failure rather than as a belief.
      dmgroot="$OUTROOT/dist/.dmgroot.$$"
      rm -rf "$dmgroot"
      if ! command -v hdiutil >/dev/null 2>&1; then
         say '  WARNING: hdiutil not found -- the .dmg was not produced'
         dmg=''
      elif ! ditto "$stage" "$dmgroot" >/dev/null 2>&1; then
         say '  WARNING: the disk image root could not be staged -- no .dmg'
         rm -rf "$dmgroot"
         dmg=''
      elif ! ln -s /Applications "$dmgroot/Applications"; then
         say '  WARNING: the /Applications link could not be created -- no .dmg'
         rm -rf "$dmgroot"
         dmg=''
      elif ! hdiutil create -volname TR4W -srcfolder "$dmgroot" -ov -format UDZO "$dmg" >/dev/null 2>&1; then
         # Reported, not silent: a missing DMG must not look like a choice.
         say '  WARNING: hdiutil failed -- the .dmg was not produced'
         rm -f "$dmg"
         rm -rf "$dmgroot"
         dmg=''
      else
         rm -rf "$dmgroot"
         say "  OK -> $dmg ($(($(wc -c < "$dmg") / 1024)) KB), with an Applications link"
      fi

      if [ "$SIGNING" = 1 ]; then
         # WITH SIGNING ON, A MISSING DISK IMAGE IS A FAILURE and not a
         # warning. The .dmg is the notarized distributable; a release that
         # quietly carried only the tarball would be shipping the artifact
         # nobody checked.
         if [ -z "$dmg" ]; then
            say '  FAILED: signing is required and no disk image was produced.'
            record FAIL 'package' 'no .dmg to sign'
            return 1
         fi
         if ! sh "$BUILD_DIR/mac-sign.sh" dmg "$dmg"; then
            say '  FAILED: the disk image could not be signed, notarized and stapled.'
            rm -f "$dmg"
            record FAIL 'package' 'dmg sign/notarize failed -- no artifact produced'
            return 1
         fi

      else
         say '  NOT SIGNED AND NOT NOTARIZED. Gatekeeper will refuse these on any'
         say '  Mac but the one that built them, and the message a user gets says'
         say '  the app is damaged rather than unsigned. Set TR4W_MAC_SIGN=1 with'
         say '  an Apple Developer ID and notary credentials to sign; this is a'
         say '  build, not a release.'
      fi
   fi

   tarball="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH.tar.gz"
   rm -f "$tarball"
   ( cd "$OUTROOT/dist" && tar czf "$tarball" "tr4w-$TR4W_VERSION-$ARCH" ) || {
      say '  FAILED: tar'
      rm -f "$tarball"
      [ -n "$dmg" ] && rm -f "$dmg"
      record FAIL 'package' 'tar failed'
      return 1
   }
   say "  OK -> $tarball ($(($(wc -c < "$tarball") / 1024)) KB)"

   # DOES THE TICKET SURVIVE THE TARBALL?  Asked, not assumed.
   #
   # Stapling writes the ticket into the bundle, so in principle tar carries
   # it -- but "in principle" is how an artifact ships that Gatekeeper refuses
   # offline, and the failure would surface on a user's Mac rather than here.
   # So the archive is unpacked into scratch space and the extracted app is
   # put through `stapler validate`, which is the same question the download
   # machine asks. It costs a second and it converts a belief into a check.
   if [ "$SIGNING" = 1 ]; then
      _vt="$OUTROOT/dist/.staple-check.$$"
      _vlog="$OUTROOT/staple-check.log"
      rm -rf "$_vt"
      mkdir -p "$_vt"
      _vrc=0
      # Each status captured on its own, never through a pipe: a pipeline
      # reports sed's exit code, which would make this check decoration.
      ( cd "$_vt" && tar xzf "$tarball" ) > "$_vlog" 2>&1 || _vrc=$?
      if [ "$_vrc" -eq 0 ]; then
         xcrun stapler validate "$_vt/tr4w-$TR4W_VERSION-$ARCH/TR4W.app" \
            >> "$_vlog" 2>&1 || _vrc=$?
      fi
      sed 's/^/    /' "$_vlog"
      rm -rf "$_vt"
      if [ "$_vrc" -ne 0 ]; then
         say '  FAILED: the notarization ticket did not survive the tarball.'
         rm -f "$tarball"
         [ -n "$dmg" ] && rm -f "$dmg"
         record FAIL 'package' 'tarball carries an unstapled app'
         return 1
      fi
      say '  ticket verified inside the tarball'
   fi

   install_dev_bundle "$stage/TR4W.app"

   if [ -n "$dmg" ]; then
      record PASS 'package' "$tarball, $dmg"
      return 0
   fi
   record PASS 'package' "$tarball"
   return 0
}

# install_dev_bundle <bundle> -- a double-clickable copy of a LOCAL build.
#
# The finished bundle lives at build-out/dist/tr4w-<version>-<arch>/TR4W.app,
# inside the repository and with the version in its path, so a Finder alias or
# a Dock icon made for it breaks at the next version bump (NY4I, 2026-12-18,
# after building on a dev Mac and having to `open` a pasted path).  This copies
# it, after any signing and archiving, to a FIXED place:
#
#     ~/Applications/TR4W Dev.app
#
# Add that one icon to the Dock once; every later build refreshes what it
# points at.  THE NAME DIFFERS FROM THE INSTALLED APP ON PURPOSE: an operator's
# /Applications/TR4W.app and this copy share a bundle identifier, and two
# bundles with one name and one identifier are how a system opens the wrong
# one.  The Info.plist is NOT edited to match the new name -- that would break
# the signature -- so the Dock and the menu bar still say TR4W.
#
# WHAT IT DOES NOT ISOLATE: the copy reads and writes the SAME settings and the
# SAME logs as the installed app (~/Library/Application Support/TR4W,
# ~/Library/Logs/TR4W), and nothing stops both running at once -- the
# single-instance check is Windows-only.  Quit the installed one first.
#
# LOCAL BUILDS ONLY.  GITHUB_ACTIONS is set on the runners, whose output is an
# artifact and not somebody's Dock.  TR4W_DEV_INSTALL=0 turns it off.
#
# NEVER FAILS THE STAGE: the bundle and its archives are already made and
# verified, so a refused or failed copy is a loud warning, not a red build.
# It only ever replaces a bundle this function can recognise as one of its own
# (a Contents/Info.plist), and never one that is running.
install_dev_bundle() {
   [ "$OS" = darwin ] || return 0
   [ -z "${GITHUB_ACTIONS:-}" ] || return 0
   [ "${TR4W_DEV_INSTALL:-1}" != 0 ] || return 0

   _devsrc=$1
   _devdest="$HOME/Applications/TR4W Dev.app"

   if [ ! -f "$_devsrc/Contents/Info.plist" ]; then
      say "  WARNING: no bundle at $_devsrc, so there is no dev copy."
      return 0
   fi
   if ! command -v ditto >/dev/null 2>&1; then
      say '  WARNING: ditto not found, so there is no dev copy.'
      return 0
   fi
   if pgrep -f "$_devdest/Contents/MacOS/tr4w" >/dev/null 2>&1; then
      say "  WARNING: $_devdest is running; quit it and build again to refresh it."
      return 0
   fi
   if [ -e "$_devdest" ] && [ ! -f "$_devdest/Contents/Info.plist" ]; then
      say "  WARNING: $_devdest exists and is not an app bundle; not touching it."
      return 0
   fi
   mkdir -p "$HOME/Applications" || return 0
   rm -rf "$_devdest"
   if ditto "$_devsrc" "$_devdest"; then
      say "  dev copy : $_devdest"
   else
      say "  WARNING: could not copy the bundle to $_devdest."
   fi
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 8 -- the Linux AppImage.
#
# WHY IT IS A STAGE OF ITS OWN, AND NOT PART OF PACKAGING THE WAY THE .dmg IS.
#
# The disk image is built inside stage_package because it HAS to be: both mac
# artifacts are rolled from the same staged bundle and the notarization ticket
# must be stapled into it before either archive exists.  Ordering forces them
# together.
#
# Nothing of the sort is true here.  The AppImage CONSUMES the finished stage
# directory read-only -- it copies out of it and writes one file beside the
# tarball -- so the two artifacts are independent, and independent artifacts
# want independent verdicts.  Folded into stage_package, a failed AppImage
# would have to either fail the whole stage (throwing away a perfectly good
# tarball that a release should still ship) or print a warning and let the
# stage pass (an artifact missing for a reason nobody reads).  A row of its
# own says the true thing: tarball green, AppImage red.
#
# IT RUNS IN THE SAME PROCESS, IMMEDIATELY AFTER PACKAGING, and that is the
# whole point.  A second invocation -- `sh build-unix.sh --package` after an
# `--app` -- was the shape that used to fail on an unset shell variable, and
# splitting the AppImage into a separate CI step would have re-created that
# class of problem in YAML instead of in shell.  One run, one flow, one place
# where the ordering is stated.
#
# Linux only, and quietly so on macOS: an AppImage is a Linux container format
# and its absence there is not a finding.
# ---------------------------------------------------------------------------
stage_appimage() {
   [ "$OS" = linux ] || return 0

   phase 'AppImage'

   # build-appimage.sh names its stage directory and its output x86_64 in two
   # places and has only ever been run there.  On a Pi this would look for a
   # directory that does not exist and report it as a missing payload, which
   # would be a misleading answer to a question nobody has asked yet.
   if [ "$CPU" != x86_64 ]; then
      say "  NOT ATTEMPTED on $CPU: build-appimage.sh is x86_64-only today."
      record SKIP 'appimage' "not supported on $CPU"
      return 1
   fi

   stage="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH"
   if [ ! -d "$stage" ]; then
      say "  NOT ATTEMPTED: there is no staged payload at $stage."
      say '  The AppImage is built FROM the package stage; run --package first.'
      record SKIP 'appimage' 'no staged payload'
      return 1
   fi

   appimage="$OUTROOT/dist/TR4W-$TR4W_VERSION-$CPU.AppImage"
   if ! sh "$BUILD_DIR/build-appimage.sh"; then
      say '  FAILED: build-appimage.sh did not produce an image.'
      # Belt and braces: the script removes its own output before it starts,
      # so this should already be true.  An artifact that a release step might
      # glob is not left to "should".
      rm -f "$appimage"
      record FAIL 'appimage' 'build-appimage.sh failed'
      return 1
   fi
   if [ ! -f "$appimage" ]; then
      say "  FAILED: build-appimage.sh exited 0 with no image at $appimage."
      record FAIL 'appimage' 'exit 0 but no image'
      return 1
   fi
   say "  OK -> $appimage ($(($(wc -c < "$appimage") / 1024)) KB)"
   record PASS 'appimage' "$appimage"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 9 -- the macOS installer package.
#
# A STAGE OF ITS OWN, FOR THE REASON THE APPIMAGE IS ONE.  Read stage_appimage's
# header: an artifact that CONSUMES the finished stage directory read-only and
# writes one file beside the others wants its own verdict, because folded into
# stage_package a failure would have to either fail the whole stage -- throwing
# away a perfectly good, already-notarized .dmg and tarball -- or warn and let
# the stage pass, which is an artifact missing for a reason nobody reads.
#
# THAT IS NOT HYPOTHETICAL HERE, IT IS THE POINT.  The .pkg is NEW and its
# Gatekeeper path (`spctl -a -t install`) has never been walked by a human,
# while the .dmg's has (NY4I, 5.0.13).  Withholding the proven artifact because
# the unproven one failed would be a regression caused by an addition.  So a
# failed .pkg turns this row red and leaves everything else alone.
#
# WHAT IT DOES NOT DO IS SHIP A BAD ONE.  mac-sign.sh deletes the .pkg if
# signing or notarization is rejected, so the choice here is between a good
# .pkg and none -- never an unsigned one.  An installer macOS refuses is worse
# than no installer: the user finds out after double-clicking it.
#
# Darwin only, and quietly so elsewhere: a .pkg is a macOS container format and
# its absence on Linux is not a finding.
# ---------------------------------------------------------------------------
stage_pkg() {
   [ "$OS" = darwin ] || return 0

   phase 'Installer package (.pkg)'

   stage="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH"
   if [ ! -d "$stage" ]; then
      say "  NOT ATTEMPTED: there is no staged payload at $stage."
      say '  The .pkg is built FROM the package stage; run --package first.'
      record SKIP 'pkg' 'no staged payload'
      return 1
   fi

   # UNSIGNED IS NOT AN OPTION FOR THIS ARTIFACT, unlike the tarball.  A
   # drag-install .dmg that is unsigned is merely refused; an unsigned
   # INSTALLER is a thing a user grants authority to.  Without credentials the
   # honest answer is not to build one.
   if [ "${TR4W_MAC_SIGN:-0}" != 1 ]; then
      say '  NOT ATTEMPTED: TR4W_MAC_SIGN is not 1, so there are no signing'
      say '  credentials. An unsigned installer package is not built at all --'
      say '  it is worse than none, because a user grants an installer authority'
      say '  before finding out macOS will refuse it.'
      record SKIP 'pkg' 'signing not enabled'
      return 1
   fi

   pkg="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH.pkg"
   rm -f "$pkg"
   if ! sh "$BUILD_DIR/mac-sign.sh" pkg "$stage" "$pkg"; then
      say '  FAILED: the installer package could not be built, signed,'
      say '  notarized and stapled.  The .dmg and the tarball are UNAFFECTED --'
      say '  they passed their own gates and are still on disk.'
      rm -f "$pkg"
      record FAIL 'pkg' 'build/sign/notarize failed -- no .pkg produced'
      return 1
   fi
   if [ ! -f "$pkg" ]; then
      say "  FAILED: mac-sign.sh exited 0 with no package at $pkg."
      record FAIL 'pkg' 'exit 0 but no package'
      return 1
   fi

   say "  OK -> $pkg ($(($(wc -c < "$pkg") / 1024)) KB)"
   record PASS 'pkg' "$pkg"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 10 -- the macOS debug symbols, as a RELEASE ASSET and not as payload.
#
# WHY THIS EXISTS AND WHY IT IS NOT IN THE BUNDLE.
#
# ld64 does not put DWARF in the executable.  It leaves it in the .o files and
# writes a debug map; `dsymutil` follows that map and collects a .dSYM.  Without
# this stage the DWARF exists only as 529 .o files in a CI work directory that
# is wiped, so a macOS crash report is unresolvable FOREVER once the runner is
# cleaned -- the addresses cannot be recovered later at any price.
#
# IT DOES NOT GO INSIDE TR4W.app, and that was reversed on evidence rather than
# preference (NY4I, 2026-09-27).  The bundle is 54,931,456 B and the app's .dSYM
# is 66,105,344 B, so staging it there would roughly DOUBLE what every operator
# downloads -- to ship a file FPC 3.2.2 cannot read.  Its exeinfo.pp registers a
# 32-bit PowerPC Mach-O reader for every darwin target, answering only for
# '.stab'/'.stabstr', so an in-process backtrace cannot use a .dSYM however it
# is staged.  Measured with a probe on these exact flags; see compile() above.
#
# So it goes BESIDE THE RELEASE, exactly as tr4w.dbg does on Windows, and the
# resolution happens HERE with atos rather than on the operator's machine.
# Nothing new enters the bundle, so the signing, notarization and stapling path
# is untouched by this stage.
#
# THE UUID IS THE WHOLE POINT.  A .dSYM is bound to one build by an LC_UUID, and
# a version is not an identity: two builds of 5.0.23 have different UUIDs, and
# atos given the wrong .dSYM does not refuse -- it prints a confidently wrong
# line.  So every .dSYM here is checked against the SHIPPED binary (the signed
# one inside the artifact, not the one that was linked), and the UUIDs are
# written into a small text manifest that can be read without downloading 18 MB.
#
# The check is check-symbols.sh's, in `dsym-match` mode.  It is not repeated
# here: one comparison, one place.
#
# IT RUNS AFTER PACKAGING because it compares against the SHIPPED binary, and
# that is a stronger statement than comparing against the linked one -- it
# proves the .dSYM describes the bytes in the .dmg, through the copy and the
# signing.  (Measured: codesign does not alter LC_UUID.  That is why this can be
# generated from the linked binary at all.)
# ---------------------------------------------------------------------------
stage_dsym() {
   [ "$OS" = darwin ] || return 0

   phase 'Debug symbols (.dSYM)'

   checker="$BUILD_DIR/check-symbols.sh"
   if [ ! -f "$checker" ]; then
      say "  NOT ATTEMPTED: $checker is missing."
      record SKIP 'dsym' 'check-symbols.sh not found'
      return 1
   fi
   for t in dsymutil ditto dwarfdump; do
      if ! command -v "$t" > /dev/null 2>&1; then
         say "  NOT ATTEMPTED: $t is not installed."
         say '  These come with the Xcode command line tools.  A missing tool is'
         say '  reported, never silently skipped: symbols that were not collected'
         say '  cannot be collected later.'
         record SKIP 'dsym' "$t not installed"
         return 1
      fi
   done

   # OUTSIDE dist/, deliberately.  The tarball, the AppImage payload and the
   # disk image are all rolled from dist/, so anything left in there risks being
   # swept into an artifact by a later glob -- which is the one outcome this
   # stage exists to avoid.
   symdir="$OUTROOT/symbols"
   rm -rf "$symdir"
   mkdir -p "$symdir"

   manifest="$symdir/symbols-$TR4W_VERSION-$ARCH.txt"
   shipped_app="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH/TR4W.app/Contents/MacOS/tr4w"
   shipped_srv="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH/server/tr4wserver"

   _made=0
   _bad=0

   # THE MANIFEST IS WHAT MAKES THE PILE USABLE A YEAR LATER, so it is written
   # as the .dSYMs are produced rather than assembled afterwards from guesses.
   {
      printf 'TR4W %s -- macOS debug symbols (%s)\n' "$TR4W_VERSION" "$ARCH"
      printf 'generated %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
      printf '\n'
      printf 'MATCH BY UUID, NEVER BY VERSION. Two builds of %s have different\n' "$TR4W_VERSION"
      printf 'UUIDs, and atos given the wrong .dSYM does not refuse -- it resolves\n'
      printf 'every address against the wrong build and prints a confident,\n'
      printf 'incorrect line. Check the UUID first, every time.\n'
      printf '\n'
      printf '%-14s %-8s %-38s %s\n' 'binary' 'arch' 'uuid' 'archive'
   } > "$manifest"

   # dsym_one <shipped-binary> <linked-binary> <name>
   #
   # Generated from the LINKED binary because that is the one the .o files
   # belong to -- the debug map holds their absolute paths -- and CHECKED
   # against the SHIPPED one, which is what an operator actually runs.
   dsym_one() {
      _shipped=$1
      _linked=$2
      _name=$3

      if [ ! -f "$_linked" ]; then
         say "  $_name: no linked binary at $_linked -- not collected."
         _bad=$((_bad + 1))
         return 1
      fi
      if [ ! -f "$_shipped" ]; then
         say "  $_name: no SHIPPED binary at $_shipped -- nothing to check a"
         say '  .dSYM against, so none is published. Run --package first.'
         _bad=$((_bad + 1))
         return 1
      fi

      _ds="$symdir/$_name.dSYM"
      if ! dsymutil -o "$_ds" "$_linked" > "$OUTROOT/$_name-dsymutil.log" 2>&1; then
         say "  $_name: dsymutil FAILED -- see $OUTROOT/$_name-dsymutil.log"
         sed 's/^/    /' "$OUTROOT/$_name-dsymutil.log" | head -10
         rm -rf "$_ds"
         _bad=$((_bad + 1))
         return 1
      fi
      if [ ! -d "$_ds" ]; then
         say "  $_name: dsymutil exited 0 and produced no bundle at $_ds."
         _bad=$((_bad + 1))
         return 1
      fi

      # THE ASSERTION.  A .dSYM that does not match the shipped binary is worse
      # than no .dSYM, so it is DELETED rather than published.
      if ! sh "$checker" dsym-match "$_shipped" "$_ds" "$_name.dSYM vs the shipped binary"; then
         say "  $_name: the .dSYM does not describe the shipped binary -- DISCARDED."
         rm -rf "$_ds"
         _bad=$((_bad + 1))
         return 1
      fi

      _zip="$symdir/$_name-$TR4W_VERSION-$ARCH.dSYM.zip"
      # ditto, not zip(1): mac-sign.sh records the reason at its head -- /usr/bin/zip
      # does not preserve the symlinks and resource forks a bundle can contain.
      # A .dSYM usually has neither, but "usually" is not a reason to archive a
      # bundle with the wrong tool when the right one is already the house rule.
      if ! ( cd "$symdir" && ditto -c -k --keepParent "$_name.dSYM" "$_zip" ); then
         say "  $_name: ditto could not archive the .dSYM."
         rm -f "$_zip"
         _bad=$((_bad + 1))
         return 1
      fi

      _uuid=$(dwarfdump --uuid "$_ds" 2>/dev/null | awk '{print $2; exit}')
      _cpu=$(dwarfdump --uuid "$_ds" 2>/dev/null | awk '{print $3; exit}' | tr -d '()')
      printf '%-14s %-8s %-38s %s\n' \
             "$_name" "$_cpu" "$_uuid" "$(basename "$_zip")" >> "$manifest"

      say "  OK -> $(basename "$_zip") ($(($(wc -c < "$_zip") / 1024)) KB, \
from $(du -sk "$_ds" | awk '{print $1}') KB raw)"

      # The unarchived bundle is scratch: 66 MB of it, and the zip is the asset.
      rm -rf "$_ds"
      _made=$((_made + 1))
      return 0
   }

   dsym_one "$shipped_app" "$APP_EXE"    'tr4w'
   dsym_one "$shipped_srv" "$SERVER_EXE" 'tr4wserver'

   {
      printf '\n'
      printf 'To resolve an address from a crash report:\n'
      printf '  1. take the "[CRASH] image ... base $..." line from tr4w.log --\n'
      printf '     uCrashLog prints the ready-made atos command there.\n'
      printf '  2. confirm the UUID above is the build the report came from.\n'
      printf '  3. unzip the archive and run:\n'
      printf '       atos -o <name>.dSYM/Contents/Resources/DWARF/<name> \\\n'
      printf '            -arch %s -l 0x<base> <address>\n' "$(uname -m)"
      printf '\n'
      printf 'These symbols are NOT inside TR4W.app, on purpose: FPC 3.2.2 cannot\n'
      printf 'read a .dSYM on Darwin, so shipping one would double the download to\n'
      printf 'no effect. Resolution happens here, from the address and image base.\n'
   } >> "$manifest"

   if [ "$_made" -eq 0 ]; then
      say '  NOTHING WAS COLLECTED.  An empty symbol set is not a passing result:'
      say '  once this runner is cleaned the DWARF is gone for good and a crash'
      say '  report from this build can never be resolved.'
      record FAIL 'dsym' 'no .dSYM collected'
      return 1
   fi
   if [ "$_bad" -gt 0 ]; then
      record FAIL 'dsym' "$_made collected, $_bad failed -- see above"
      return 1
   fi

   say "  manifest -> $(basename "$manifest")"
   record PASS 'dsym' "$_made .dSYM archive(s) in $symdir"
   return 0
}

# ---------------------------------------------------------------------------
# STAGE 11 -- do the symbols survive to the artifact a user downloads?
#
# WHAT THIS ANSWERS THAT NOTHING ELSE DID.  compile() puts line information
# INSIDE the binary (-gl, plus -gw2 on Darwin) and says so in its log.  Six
# steps then run over that binary -- staging, codesign, notarize, staple, tar,
# and on Linux the AppImage pack -- and not one of them was asked whether the
# line information was still there afterwards.  `strip` is one line in a
# packaging script and removes it without a word; codesign rewrites the Mach-O
# wholesale.  A build that lost its symbols is green, and the loss surfaces
# months later as an operator's backtrace printing bare hex.
#
# IT RUNS LAST, ON PURPOSE.  Every check reads the binary out of the FINISHED
# container: the extracted tarball, the mounted .dmg, the unpacked AppImage.
# Checking build-out/app-*/tr4w would prove the compiler did its job, which
# was never the question.  On macOS that means after signing, notarization and
# stapling have all happened, because those are the steps most likely to be
# the culprit.
#
# A FAILING CHECK DOES NOT DESTROY THE ARTIFACT, and that is deliberate.  The
# unstapled-tarball check in stage_package deletes what it rejects, because an
# app Gatekeeper refuses is not shippable at all.  Missing symbols are not
# that: the program runs perfectly, and only fault diagnosis is degraded.  So
# this records FAIL -- the run exits non-zero and the summary names it -- and
# leaves the artifacts for NY4I to decide about.
#
# The floors, the tools and the per-platform reasoning are all in
# build/check-symbols.sh; this stage only decides WHICH binaries to hand it.
# ---------------------------------------------------------------------------
stage_symbols() {
   phase 'Symbols in the shipped artifact'

   checker="$BUILD_DIR/check-symbols.sh"
   if [ ! -f "$checker" ]; then
      say "  NOT ATTEMPTED: $checker is missing."
      record SKIP 'symbols' 'check-symbols.sh not found'
      return 1
   fi

   _scratch="$OUTROOT/dist/.symbol-check.$$"
   rm -rf "$_scratch"
   mkdir -p "$_scratch"

   _checked=0
   _bad=0
   _mnt_stuck=0

   # The tarball, on both platforms.  Extracted rather than read in place:
   # tar is one of the steps under suspicion.
   tarball="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH.tar.gz"
   if [ -f "$tarball" ]; then
      if ( cd "$_scratch" && tar xzf "$tarball" ) > /dev/null 2>&1; then
         if [ "$OS" = darwin ]; then
            _tb="$_scratch/tr4w-$TR4W_VERSION-$ARCH/TR4W.app/Contents/MacOS/tr4w"
         else
            _tb="$_scratch/tr4w-$TR4W_VERSION-$ARCH/tr4w"
         fi
         _checked=$((_checked + 1))
         sh "$checker" "$OS" "$_tb" 'tarball' || _bad=$((_bad + 1))
      else
         say '  FAILED to extract the tarball -- it was not checked.'
         _bad=$((_bad + 1))
         _checked=$((_checked + 1))
      fi
   fi

   # The AppImage.  Its payload goes through mksquashfs, which is a copy this
   # gate has no other way to see.
   appimage="$OUTROOT/dist/TR4W-$TR4W_VERSION-$CPU.AppImage"
   if [ "$OS" = linux ] && [ -f "$appimage" ]; then
      if ( cd "$_scratch" && "$appimage" --appimage-extract ) > /dev/null 2>&1; then
         _checked=$((_checked + 1))
         sh "$checker" "$OS" "$_scratch/squashfs-root/usr/bin/tr4w" 'AppImage' \
            || _bad=$((_bad + 1))
      else
         say '  FAILED to unpack the AppImage -- it was not checked.'
         _bad=$((_bad + 1))
         _checked=$((_checked + 1))
      fi
   fi

   # The disk image, mounted the way a user's Mac mounts it.  -mountpoint is
   # given explicitly: left to itself hdiutil appends a counter when a volume
   # of that name is already attached ('/Volumes/TR4W 1'), and a path this
   # script then has to guess at is a check waiting to silently examine the
   # wrong file.
   dmgfile="$OUTROOT/dist/tr4w-$TR4W_VERSION-$ARCH.dmg"
   if [ "$OS" = darwin ] && [ -f "$dmgfile" ]; then
      _mnt="$_scratch/mnt"
      mkdir -p "$_mnt"
      if hdiutil attach -nobrowse -readonly -mountpoint "$_mnt" "$dmgfile" \
            > /dev/null 2>&1; then
         _checked=$((_checked + 1))
         sh "$checker" "$OS" "$_mnt/TR4W.app/Contents/MacOS/tr4w" 'disk image' \
            || _bad=$((_bad + 1))
         hdiutil detach "$_mnt" > /dev/null 2>&1 || \
            hdiutil detach -force "$_mnt" > /dev/null 2>&1
         # The scratch tree is about to be rm -rf'd, and a still-attached
         # volume must never be inside it. The image is mounted read-only so
         # nothing could actually be deleted, but "it would have failed
         # anyway" is not a reason to aim a recursive delete at a mount point.
         if mount | grep -q " $_mnt "; then
            say "  WARNING: $_mnt is still mounted; leaving the scratch tree"
            say '  in place rather than deleting into a mounted volume.'
            _mnt_stuck=1
         fi
      else
         say '  FAILED to mount the disk image -- it was not checked.'
         _bad=$((_bad + 1))
         _checked=$((_checked + 1))
      fi
   fi

   [ "$_mnt_stuck" -eq 0 ] && rm -rf "$_scratch"

   # NOTHING TO CHECK IS NOT A PASS.  This is the shape CLAUDE.md names
   # outright -- a guard reporting '0 found' and passing is a guard that fails
   # open -- and it is the likely one here: packaging skipped, no artifact, and
   # a gate that reports success on an empty set.
   if [ "$_checked" -eq 0 ]; then
      say '  NOT ATTEMPTED: no packaged artifact was found to check.'
      say '  An empty check is not a passing check; run --package first.'
      record SKIP 'symbols' 'no artifact to check'
      return 1
   fi

   if [ "$_bad" -gt 0 ]; then
      say ''
      say "  $_bad of $_checked artifact(s) lost their line information between"
      say '  the compiler and the package.  The artifacts are LEFT IN PLACE --'
      say '  they run -- but a crash report from them cannot name a file.'
      record FAIL 'symbols' "$_bad of $_checked artifact(s) carry no usable line info"
      return 1
   fi

   record PASS 'symbols' "$_checked artifact(s) carry line information"
   return 0
}

# ---------------------------------------------------------------------------
# STAGES 12 and 13 -- the golden corpus, and the ADIF round trip (issue 489).
#
# THE SAME SCRIPTS THE WINDOWS JOB RUNS, against the binary stage_package made.
# They run LAST, so that whatever a run writes beside that binary cannot reach
# an archive.
#
# adifmt decides ADIF validity and is not installed on the builders. Without it
# a script exits 3, and the verdict is a row of its own, SKIP: never a pass.
# TR4W_FETCH_ADIFMT=1 is the switch: it downloads the pinned adifmt into
# build-out (fetch-adifmt.sh). A failed download then fails the stage.
# ---------------------------------------------------------------------------
# run_adif_stage <stage> <log name> <script, from the repository root>
run_adif_stage() {
   _stage=$1; _log="$OUTROOT/$2.log"; _script=$3

   if [ ! -f "$APP_EXE" ]; then
      say "  NOT ATTEMPTED: there is no application binary at $APP_EXE."
      record SKIP "$_stage" 'no application binary'
      return 1
   fi
   if ! XPRE=$(headless_prefix); then
      say '  NOT RUN: the program links the LCL, so it needs a display or xvfb-run.'
      record SKIP "$_stage" 'no display and no xvfb-run -- not a result'
      return 1
   fi

   if [ "${TR4W_FETCH_ADIFMT:-}" = 1 ]; then
      if ! ADIFMT_BIN=$(sh "$BUILD_DIR/fetch-adifmt.sh" "$OUTROOT/adifmt"); then
         ADIFMT_BIN="$OUTROOT/adifmt/fetch-failed"
      fi
      export ADIFMT_BIN
   fi

   # Unquoted on purpose: see stage_tests.
   # shellcheck disable=SC2086
   ( cd "$REPO" && $XPRE bash "$_script" ) > "$_log" 2>&1
   _rc=$?
   cat "$_log"

   _tally=$(grep -E '^=== [0-9]+ passed' "$_log" | tail -1 | sed 's/^=== //; s/ ===$//')
   case "$_rc" in
      0|3) record PASS "$_stage" "${_tally:-ran clean}" ;;
      *)   record FAIL "$_stage" "exit $_rc; ${_tally:-no tally}; see $_log" ;;
   esac
   if grep -q '^=== ADIF validation: PASSED' "$_log"; then
      record PASS "adifmt ($_stage)" 'every error expected, every expected error seen'
   elif grep -q '^=== ADIF validation: NOT RUN' "$_log"; then
      record SKIP "adifmt ($_stage)" 'not run: adifmt is not installed'
   fi
   [ "$_rc" -eq 0 ]
}

stage_corpus() {
   phase 'Golden corpus'
   run_adif_stage 'corpus' corpus-run tr4w/test/corpus/export-d12-corpus.sh
}

stage_roundtrip() {
   phase 'ADIF round trip'
   run_adif_stage 'roundtrip' roundtrip-run tr4w/test/corpus/test-adif-roundtrip.sh
}

# ---------------------------------------------------------------------------
# What is NOT run, said explicitly.  A gate that is absent must never be
# mistaken for a gate that passed -- that is the same rule -SkipServer follows
# on Windows, where skipping is loud and marks the build unshippable.
# ---------------------------------------------------------------------------
report_gates_not_run() {
   phase 'Gates NOT run on Linux'
   if command -v pwsh > /dev/null 2>&1; then
      say '  pwsh IS installed here, so build/Run-Lints.ps1 could be attempted --'
      say '  but several lints read Windows-only artifacts (PE headers, .res'
      say '  files, unit output), so a run would mix real findings with'
      say '  noise.  Deciding which of the ten are platform-neutral is its own'
      say '  piece of work and is not guessed at here.'
   else
      say '  build/Run-Lints.ps1        no pwsh on this machine (10 lints)'
   fi
   say '  test/ui/Invoke-FieldCheck  drives the Windows binary'
   say '  version stamp check        no PE version resource on ELF'
   say '  manifest verification      no side-by-side assemblies on Linux'
   say '  DLL architecture check     no bundled DLLs; ELF loader reports this'
}

# ---------------------------------------------------------------------------
# Drive.
# ---------------------------------------------------------------------------
WANT=all
case "${1:-}" in
   '')          WANT=all ;;
   --all)       WANT=all ;;
   --app)       WANT=app ;;
   --tests)     WANT=tests ;;
   --server)    WANT=server ;;
   --package)   WANT=package ;;
   --appimage)  WANT=appimage ;;
   --symbols)   WANT=symbols ;;
   --dsym)      WANT=dsym ;;
   --pkg)       WANT=pkg ;;
   --corpus)    WANT=corpus ;;
   --roundtrip) WANT=roundtrip ;;
   --list)
      say 'stages: app  tests  server  package  appimage (linux x86_64 only)  pkg (darwin only)  dsym (darwin only)  symbols  corpus  roundtrip'
      exit 0
      ;;
   *)
      say "usage: $0 [--all|--app|--tests|--server|--package|--appimage|--pkg|--dsym|--symbols|--corpus|--roundtrip|--list]" >&2
      exit 2
      ;;
esac

say "TR4W $OS build -- $ARCH"
say "repo: $REPO"

mkdir -p "$OUTROOT"

find_toolchain || exit 2

phase 'Version'
if read_version; then
   say "  TR4W $TR4W_VERSION (from src/Version.pas)"
else
   # Same rule as FullBuild.ps1: no default.  Everything downstream is named
   # after this, so a guess would produce a plausibly-named wrong artifact.
   exit 2
fi

# WHERE EACH STAGE'S OUTPUT LIVES -- SET ONCE, BEFORE ANY STAGE RUNS.
#
# These were assigned INSIDE stage_app and stage_server and initialised to ''
# here, which made a single-stage run of a later stage impossible: with a
# perfectly good binary on disk from an earlier `--app`, `--package` tested an
# empty shell variable and reported 'there is no application binary to
# package'.  The path is a property of the tree, not of what this process
# happened to do, so it is stated once and every stage asks THE DISK.
#
# That is only safe because each producing stage now rm -f's its own output
# before it builds: a stale binary from a previous run cannot survive a failed
# compile and be packaged as though it were current.
APP_EXE="$OUTROOT/app-$ARCH/tr4w"
SERVER_EXE="$OUTROOT/server-$ARCH/tr4wserver"
TEST_EXE="$TEST_DIR/tr4w_unit_tests_$OS"

case "$WANT" in
   all|app|tests) stage_languages ;;
esac

case "$WANT" in
   all)
      stage_app
      stage_tests
      stage_server
      stage_package
      stage_appimage
      stage_pkg
      stage_dsym
      stage_symbols
      stage_corpus
      stage_roundtrip
      ;;
   app)      stage_app ;;
   tests)    stage_tests ;;
   server)   stage_server ;;
   package)  stage_package ;;
   appimage) stage_appimage ;;
   pkg)      stage_pkg ;;
   dsym)     stage_dsym ;;
   symbols)  stage_symbols ;;
   corpus)    stage_corpus ;;
   roundtrip) stage_roundtrip ;;
esac

report_gates_not_run

# ---------------------------------------------------------------------------
# The summary IS the worklist.  Read top to bottom: the app blocks the tarball,
# and everything blocks a release.
# ---------------------------------------------------------------------------
phase "Summary -- TR4W $TR4W_VERSION for $ARCH"
TAB=$(printf '	')
while IFS="$TAB" read -r status stage detail; do
   printf '  %-4s  %-22s  %s\n' "$status" "$stage" "$detail"
done < "$VERDICTS"

# The machine-readable copy, written before the scratch file goes.  Same rows,
# no formatting -- see the header beside STAGE_RESULTS for why a caller reads
# this rather than the columns printed above.
mkdir -p "$OUTROOT" 2> /dev/null || true
cp "$VERDICTS" "$STAGE_RESULTS" 2> /dev/null || true
rm -f "$VERDICTS"

say ''
if [ "$FAILURES" -eq 0 ] && [ "$SKIPS" -eq 0 ]; then
   say 'ALL STAGES PASSED.'
   say 'Note the gates listed above did NOT run -- this is not a shippable build.'
   exit 0
fi

if [ "$FAILURES" -gt 0 ]; then
   say "$FAILURES stage(s) did not complete.  That is the expected answer today:"
   say 'TR4W is a Win32 program being made portable, and the first error of each'
   say 'failing stage above is the next piece of that work.'
fi
if [ "$SKIPS" -gt 0 ]; then
   say "$SKIPS stage(s) were SKIPPED and did not run at all.  A skip is not a"
   say 'pass: the detail beside it says what was missing.'
fi
exit 1
