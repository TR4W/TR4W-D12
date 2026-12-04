#!/bin/sh
#
# Build the PINNED HamLib release from source, into a prefix inside the build
# tree, for the Linux AppImage.  No root, nothing installed on the system.
#
#   sh tr4w/build/build-hamlib.sh      # -> build-out/hamlib/prefix
#
# WHY FROM SOURCE: the build host has no HamLib, the distribution's package is
# older (Ubuntu 24.04 carries 4.5.5) than the one the Windows build ships, and
# it drags in INDI and libnova, which TR4W does not use.
#
# THE VERSION FOLLOWS WINDOWS.  tr4w/redist/x86_64-win64/libhamlib-4.dll is
# 4.7.2 (docs/UPDATING_RUNTIME_DLLS.md); bump the two together.  The SHA-256 is
# the one GitHub publishes for the release asset.
#
# NEEDS ON THE BUILD HOST: gcc, make, curl, pkg-config, libusb-1.0-0-dev.
# Anything missing is a FAILURE, never a HamLib built with less in it.

set -e

HAMLIB_VERSION=4.7.2
HAMLIB_SHA256=ae1fcf2dbc80ea0786ea8f047b09399c3f7737d1930442f61a031708ed33e88f
HAMLIB_URL="https://github.com/Hamlib/Hamlib/releases/download/$HAMLIB_VERSION/hamlib-$HAMLIB_VERSION.tar.gz"
# INDI is only a rotator backend; readline and the C++ binding serve tools and
# programs TR4W does not ship.
HAMLIB_OPTIONS="--disable-static --without-indi --without-readline --without-cxx-binding --disable-html-matrix --with-libusb"

here=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$here/../.." && pwd)
WORK="${HAMLIB_WORK:-$REPO/build-out/hamlib}"
PREFIX="$WORK/prefix"
SRC="$WORK/hamlib-$HAMLIB_VERSION"
TARBALL="$WORK/hamlib-$HAMLIB_VERSION.tar.gz"
STAMP="$PREFIX/tr4w-stamp"
WANTED="$HAMLIB_VERSION $HAMLIB_SHA256 $HAMLIB_OPTIONS"

if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$WANTED" ] \
   && [ -f "$PREFIX/lib/libhamlib.so.4" ]; then
   echo "  HamLib $HAMLIB_VERSION: up to date in $PREFIX"
   exit 0
fi

for tool in gcc make curl pkg-config sha256sum; do
   command -v "$tool" >/dev/null 2>&1 || {
      echo "  HamLib: $tool is not installed on this machine"
      exit 2
   }
done
pkg-config --exists libusb-1.0 || {
   echo "  HamLib: the libusb headers are missing (package libusb-1.0-0-dev)"
   exit 2
}

mkdir -p "$WORK"
rm -rf "$PREFIX" "$SRC"

if [ ! -f "$TARBALL" ]; then
   echo "  downloading $HAMLIB_URL"
   curl -fsSL --max-time 300 -o "$TARBALL.part" "$HAMLIB_URL"
   mv "$TARBALL.part" "$TARBALL"
fi
echo "$HAMLIB_SHA256  $TARBALL" | sha256sum -c - >/dev/null || {
   echo "  HamLib: SHA-256 mismatch for $TARBALL -- deleted, not used"
   rm -f "$TARBALL"
   exit 2
}

tar -xzf "$TARBALL" -C "$WORK"

echo "  building HamLib $HAMLIB_VERSION (log: $WORK/build.log)"
# $HAMLIB_OPTIONS is deliberately unquoted: it is a list of options.
( cd "$SRC" \
  && ./configure --prefix="$PREFIX" $HAMLIB_OPTIONS \
  && make -j"$(nproc)" \
  && make install ) > "$WORK/build.log" 2>&1 < /dev/null || {
   tail -30 "$WORK/build.log"
   echo "  HamLib: the build failed"
   exit 1
}

[ -f "$PREFIX/lib/libhamlib.so.4" ] || {
   echo "  HamLib: built, but there is no $PREFIX/lib/libhamlib.so.4"
   exit 1
}
# The licence texts travel with the library; keep them in the prefix.
cp "$SRC/COPYING.LIB" "$SRC/COPYING" "$PREFIX/"
printf '%s\n' "$WANTED" > "$STAMP"
# For build-appimage.sh's notice file: one place names the source.
printf '%s\nSHA-256 %s\nconfigure %s\n' \
   "$HAMLIB_URL" "$HAMLIB_SHA256" "$HAMLIB_OPTIONS" > "$PREFIX/tr4w-source.txt"
rm -rf "$SRC"
echo "  HamLib $HAMLIB_VERSION -> $PREFIX"
