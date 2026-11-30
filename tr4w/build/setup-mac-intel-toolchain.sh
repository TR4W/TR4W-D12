#!/bin/sh
#
# setup-mac-intel-toolchain.sh -- put FPC 3.2.2 and Lazarus 4.8 (cocoa) for
# x86_64-darwin under one folder in the home directory of an Intel Mac builder.
#
#   sh setup-mac-intel-toolchain.sh <fpc-3.2.2.intelarm64-macosx.dmg>
#
# No sudo and nothing outside $TR4W_TOOLCHAIN (default ~/tr4w-toolchain).
# Remove that folder to undo it.  It refuses to run over an existing one.
#
# THE FPC DOWNLOAD IS THE OFFICIAL ONE from the FPC SourceForge files.  The
# package is unsigned, so the checksum below is what stands behind it.
#
# WHY NOT INSTALL THE PACKAGE: the installer needs sudo and writes into
# /usr/local, which on a machine with other software is shared ground.
#
# SDK AND LINKER COME FROM ONE XCODE.  DEVELOPER_DIR names it (default
# /Applications/Xcode.app/Contents/Developer).  Run this again after changing
# Xcode: etc/fpc.cfg records the paths.

set -eu

DMG=${1:?usage: setup-mac-intel-toolchain.sh <fpc dmg>}
ROOT=${TR4W_TOOLCHAIN:-$HOME/tr4w-toolchain}
DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
export DEVELOPER_DIR

FPC_VERSION=3.2.2
FPC_SHA256=05d4510c8c887e3c68de20272abf62171aa5b2ef1eba6bce25e4c0bc41ba8b7d
LAZARUS_REPO=https://gitlab.com/freepascal.org/lazarus/lazarus.git
LAZARUS_COMMIT=62c14a4d18c81f222127d42ce9b89b922c63fcbf

fail() {
   echo "setup-mac-intel-toolchain: FAILED: $*" >&2
   exit 1
}

[ "$(uname -s)-$(uname -m)" = Darwin-x86_64 ] || fail 'this is for an Intel Mac'
[ -f "$DMG" ] || fail "no file at $DMG"
[ ! -e "$ROOT" ] || fail "$ROOT already exists; move it away first"
xcrun --sdk macosx --show-sdk-path > /dev/null || fail 'xcrun gave no macOS SDK (is the Xcode license accepted?)'
# The unversioned name, so the path survives an Xcode update.
SDK=$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk
[ -d "$SDK" ] || fail "no SDK at $SDK"
TOOLBIN=$(dirname "$(xcrun -f ld)")

got=$(shasum -a 256 "$DMG" | awk '{ print $1 }')
[ "$got" = "$FPC_SHA256" ] || fail "$DMG has sha256 $got, expected $FPC_SHA256"

mkdir -p "$ROOT/etc"
MOUNT="$ROOT/mount"
EXPAND="$ROOT/expand"

# --- FPC: unpack the package inside the .mpkg, keep its usr/local tree -------
mkdir -p "$MOUNT"
hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT" "$DMG" > /dev/null
pkg=$(find "$MOUNT" -path '*/Contents/Packages/*.pkg' | head -1)
if [ -z "$pkg" ]; then
   hdiutil detach "$MOUNT" > /dev/null
   fail 'no inner .pkg in the disk image'
fi
pkgutil --expand-full "$pkg" "$EXPAND"
hdiutil detach "$MOUNT" > /dev/null
rmdir "$MOUNT"

ppc=$(find "$EXPAND" -type f -name ppcx64 -path "*/lib/fpc/$FPC_VERSION/*" | head -1)
[ -n "$ppc" ] || fail 'the package holds no ppcx64'
usrlocal=${ppc%/lib/fpc/$FPC_VERSION/ppcx64}
mv "$usrlocal" "$ROOT/fpc"
rm -rf "$EXPAND"

# The package's compiler links point at /usr/local, where nothing was put.
for c in ppc386 ppca64 ppcx64; do
   if [ -f "$ROOT/fpc/lib/fpc/$FPC_VERSION/$c" ]; then
      ln -sf "$ROOT/fpc/lib/fpc/$FPC_VERSION/$c" "$ROOT/fpc/bin/$c"
   fi
done

# --- fpc.cfg.  Link flags that the TR4W build needs are NOT here: they are in
#     tools/fpc-unix-paths.sh, so a hand build and CI link the same way. -------
cat > "$ROOT/etc/fpc.cfg" <<CFG
-Fu$ROOT/fpc/lib/fpc/\$fpcversion/units/\$fpctarget
-Fu$ROOT/fpc/lib/fpc/\$fpcversion/units/\$fpctarget/*
-FD$TOOLBIN
-XR$SDK
CFG

cat > "$ROOT/env.sh" <<ENV
export DEVELOPER_DIR=$DEVELOPER_DIR
export PPC_CONFIG_PATH=$ROOT/etc
export PATH="$ROOT/fpc/bin:\$PATH"
export FPC_HOME=$ROOT/fpc/bin/fpc
export LAZARUS_DIR=$ROOT/lazarus
ENV

# --- Lazarus at the commit the Apple silicon builder uses --------------------
git init --quiet "$ROOT/lazarus"
git -C "$ROOT/lazarus" fetch --quiet --depth 1 "$LAZARUS_REPO" "$LAZARUS_COMMIT"
git -C "$ROOT/lazarus" checkout --quiet --detach FETCH_HEAD
head_now=$(git -C "$ROOT/lazarus" rev-parse HEAD)
[ "$head_now" = "$LAZARUS_COMMIT" ] || fail "Lazarus is at $head_now"

# --- The cocoa LCL.  This order matters. ------------------------------------
. "$ROOT/env.sh"
cd "$ROOT/lazarus"
for step in 'registration' '-C components/lazutils' '-C components/freetype' 'lcl'; do
   echo "make $step"
   # shellcheck disable=SC2086 -- a step is two words for -C
   make $step PP="$ROOT/fpc/bin/ppcx64" FPC="$ROOT/fpc/bin/ppcx64" \
      CPU_TARGET=x86_64 OS_TARGET=darwin LCL_PLATFORM=cocoa \
      > "$ROOT/lcl-build.log" 2>&1 || { tail -30 "$ROOT/lcl-build.log"; fail "make $step"; }
done
[ -f lcl/units/x86_64-darwin/cocoa/interfaces.ppu ] || fail 'no cocoa interfaces.ppu was built'

echo "setup-mac-intel-toolchain: OK -- $ROOT (SDK $SDK)"
