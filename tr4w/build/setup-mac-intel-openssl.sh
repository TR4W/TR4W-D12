#!/bin/sh
#
# setup-mac-intel-openssl.sh -- build OpenSSL 3 for the Intel macOS bundle.
#
#   sh setup-mac-intel-openssl.sh
#
# TR4W.app carries its own libssl and libcrypto (mac_bundle_openssl in
# build-unix.sh).  The Apple silicon builder takes them from Homebrew.  The
# Intel builder builds them here instead: it is not a dedicated machine, a
# "brew install" on its old Homebrew can upgrade unrelated software, and a
# build from source can be told the oldest macOS it must run on.
#
# Writes only under $TR4W_TOOLCHAIN (default ~/tr4w-toolchain).  The libraries
# to name in TR4W_MAC_OPENSSL_DIR end up in openssl-dylibs there, which holds
# exactly one libssl and one libcrypto, as the bundling step requires.
#
# The version is the one the Apple silicon builder shipped on 2026-11-30.  To
# move it, change both lines below; the checksum is the .sha256 file published
# beside the release on github.com/openssl/openssl.

set -eu

OPENSSL_VERSION=3.6.3
OPENSSL_SHA256=243a86649cf6f23eeb6a2ff2456e09e5d77dd9018a54d3d96b0c6bdd6ba6c7f1
MIN_MACOS=15.7

ROOT=${TR4W_TOOLCHAIN:-$HOME/tr4w-toolchain}
DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
export DEVELOPER_DIR

fail() {
   echo "setup-mac-intel-openssl: FAILED: $*" >&2
   exit 1
}

[ "$(uname -s)-$(uname -m)" = Darwin-x86_64 ] || fail 'this is for an Intel Mac'
[ -d "$ROOT" ] || fail "no $ROOT; run setup-mac-intel-toolchain.sh first"
OUT="$ROOT/openssl-dylibs"
WORK="$ROOT/openssl-build"
[ ! -e "$OUT" ] || fail "$OUT already exists; move it away first"

rm -rf "$WORK"
mkdir -p "$WORK"
cd "$WORK"
tarball="openssl-$OPENSSL_VERSION.tar.gz"
curl -fsSL -o "$tarball" \
   "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/$tarball"
got=$(shasum -a 256 "$tarball" | awk '{ print $1 }')
[ "$got" = "$OPENSSL_SHA256" ] || fail "$tarball has sha256 $got, expected $OPENSSL_SHA256"
tar -xzf "$tarball"
cd "openssl-$OPENSSL_VERSION"

echo 'configure and build (a few minutes)'
./Configure darwin64-x86_64-cc shared no-tests \
   --prefix="$WORK/install" --openssldir=/private/etc/ssl --libdir=lib \
   "-mmacosx-version-min=$MIN_MACOS" > "$ROOT/openssl-build.log" 2>&1 || fail "Configure; see $ROOT/openssl-build.log"
make -j"$(sysctl -n hw.ncpu)" >> "$ROOT/openssl-build.log" 2>&1 || fail "make; see $ROOT/openssl-build.log"
make install_sw >> "$ROOT/openssl-build.log" 2>&1 || fail "make install_sw; see $ROOT/openssl-build.log"

mkdir -p "$OUT"
cp "$WORK/install/lib/libssl.3.dylib" "$WORK/install/lib/libcrypto.3.dylib" "$OUT/"
"$WORK/install/bin/openssl" version
for f in "$OUT"/*.dylib; do
   echo "$f: $(lipo -archs "$f"), minos $(otool -l "$f" | awk '/minos/ { print $2; exit }')"
done
echo "setup-mac-intel-openssl: OK -- $OUT"
