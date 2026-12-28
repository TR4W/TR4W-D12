#!/bin/sh
#
# Puts the Lazarus that TR4W is built with on a Linux build machine.
#
#   sh tr4w/build/setup-linux-lazarus.sh
#
# WHY NOT THE DISTRIBUTION'S. Ubuntu 24.04 has Lazarus 3.0, while Windows, both
# Macs and the Pi have 4.8. A form file that uses a property 3.0 does not
# publish loads everywhere else and stops the program on Linux; that reached a
# release run twice (2026-11-21, 2026-12-28).
#
# It writes only under ~/tr4w-toolchain, needs no root, and leaves the
# distribution's Lazarus alone. FPC stays the distribution's 3.2.2.
# docs/CI_RUNNER_SETUP.md says what else the machine needs. Running it again
# rebuilds the LCL.

set -eu

ROOT=${TR4W_TOOLCHAIN:-$HOME/tr4w-toolchain}
LAZARUS_REPO=https://gitlab.com/freepascal.org/lazarus/lazarus.git
# The tag lazarus_4_8; the same commit as setup-mac-intel-toolchain.sh.
LAZARUS_COMMIT=62c14a4d18c81f222127d42ce9b89b922c63fcbf

fail() {
   echo "setup-linux-lazarus: FAILED: $*" >&2
   exit 1
}

[ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || fail 'this is for x86_64 Linux'
FPC=$(command -v fpc) || fail 'no fpc on PATH (apt install fpc)'
[ "$("$FPC" -iV)" = 3.2.2 ] || fail "fpc is $("$FPC" -iV), expected 3.2.2"
pkg-config --exists gtk+-2.0 || fail 'no GTK 2 headers (apt install libgtk2.0-dev)'

mkdir -p "$ROOT"
if [ ! -d "$ROOT/lazarus/.git" ]; then
   [ ! -e "$ROOT/lazarus" ] || fail "$ROOT/lazarus is not a git clone; move it away first"
   git init --quiet "$ROOT/lazarus"
   git -C "$ROOT/lazarus" fetch --quiet --depth 1 "$LAZARUS_REPO" "$LAZARUS_COMMIT"
   git -C "$ROOT/lazarus" checkout --quiet --detach FETCH_HEAD
fi
head_now=$(git -C "$ROOT/lazarus" rev-parse HEAD)
[ "$head_now" = "$LAZARUS_COMMIT" ] || fail "Lazarus is at $head_now"

cd "$ROOT/lazarus"
for step in 'registration' '-C components/lazutils' '-C components/freetype' 'lcl'; do
   echo "make $step"
   # shellcheck disable=SC2086 -- a step is two words for -C
   make $step FPC="$FPC" CPU_TARGET=x86_64 OS_TARGET=linux LCL_PLATFORM=gtk2 \
      > "$ROOT/lcl-build.log" 2>&1 || { tail -30 "$ROOT/lcl-build.log"; fail "make $step"; }
done
[ -f lcl/units/x86_64-linux/gtk2/interfaces.ppu ] || fail 'no gtk2 interfaces.ppu was built'

echo "setup-linux-lazarus: OK -- LAZARUS_DIR=$ROOT/lazarus"
