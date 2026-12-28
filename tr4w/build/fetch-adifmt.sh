#!/bin/sh
#
# fetch-adifmt.sh <directory>
#
# Download the pinned adifmt (flwyd/adif-multitool) release binary for this
# machine into <directory>, check its sha256, and print its path. Linux and
# macOS. A file already there with the right checksum is not downloaded again.
#
# NOT RUN UNLESS TR4W_FETCH_ADIFMT=1 (build-unix.sh). The Windows job builds
# the same version from source: keep VERSION with ADIFMT_VERSION in
# .github/workflows/release.yml. The checksums are the ones GitHub publishes for
# the release assets.

set -eu

VERSION=v0.1.23

fail() {
   echo "fetch-adifmt: FAILED: $*" >&2
   exit 1
}

dir="${1:?usage: fetch-adifmt.sh <directory>}"

case "$(uname -s)-$(uname -m)" in
   Linux-x86_64)
      asset=adifmt-linux-amd64
      want=ec57a4d98b86cb5a67f0158b82ddfdbb47d41afe33fa9227ebbea279bde82827 ;;
   Linux-aarch64)
      asset=adifmt-linux-arm64
      want=3942d17247f58554e7322cc7c13655e804ca5c73d38303968c7815170c789b78 ;;
   Darwin-arm64)
      asset=adifmt-darwin-arm64
      want=5857fc6b94791350b7f1c2971b8dba2a9d712ba197dfa772eb4fbe64378bebc4 ;;
   Darwin-x86_64)
      asset=adifmt-darwin-amd64
      want=434a749307f51ceac6896ac4ddd71e52e8102594901bf2b8b8191a1a8b9fb84f ;;
   *)
      fail "no pinned adifmt for $(uname -s) $(uname -m)" ;;
esac

sha256_of() {
   if command -v sha256sum > /dev/null 2>&1; then
      sha256sum "$1" | awk '{ print $1 }'
   else
      shasum -a 256 "$1" | awk '{ print $1 }'
   fi
}

mkdir -p "$dir"
out="$dir/$asset-$VERSION"
if [ ! -f "$out" ] || [ "$(sha256_of "$out")" != "$want" ]; then
   curl -fsSL --max-time 120 -o "$out" \
      "https://github.com/flwyd/adif-multitool/releases/download/$VERSION/$asset" ||
      fail "could not download $asset $VERSION"
fi
got=$(sha256_of "$out")
if [ "$got" != "$want" ]; then
   rm -f "$out"
   fail "$asset $VERSION: sha256 is $got, expected $want"
fi
chmod +x "$out"
printf '%s\n' "$out"
