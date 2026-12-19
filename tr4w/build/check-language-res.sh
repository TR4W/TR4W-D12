#!/bin/sh
# Is tr4w/res/tr4w_languages.res made from the catalogues in this checkout? If
# not, try to fix that -- see REGENERATION below.
#
#   sh tr4w/build/check-language-res.sh        # exit 0 current (or fixed), 1 stale, 2 cannot tell
#
# THE UNIX HALF OF build/LanguageResStamp.ps1. Windows REGENERATES the .res when
# its inputs change. Before 2026-12-19 Linux and macOS could only REFUSE to ship
# a stale one -- the generator was PowerShell-only, on the belief that fpcres
# itself was a Windows-hosted step. It is not: fpcres ships with every FPC
# install, including the ones already on linux-ci-build and mac-ci, so
# build/make_language_res.py is a plain Python port of the same trimming rules
# and CAN regenerate here too. See REGENERATION below.
#
# Before 2026-10-16 nothing compared the committed .res to the catalogues at
# all, and two catalogue commits sat unlinked in the tracked .res for two
# weeks while every build was green.
#
# THE DEFINITION OF "CURRENT" IS LanguageResStamp.ps1's, reproduced here: the
# stamp tr4w/res/tr4w_languages.res.inputs holds a mode line and one
# "<sha256>  <path>" line per input (every i18n/tr4w_*.po in ordinal order, then
# Make-LanguageRes.ps1, LanguageResStamp.ps1 and make_language_res.py), each
# hashed with CR bytes removed so a line-ending conversion on checkout cannot
# make a clone look stale. If you change the rule, change ALL THREE files --
# the PowerShell side and this one must still compute the same manifest, and
# make_language_res.py's own Get-Tr4wLanguageManifest-equivalent is a THIRD
# copy of the same list for exactly that reason.
#
# REGENERATION. A stale result first tries `python3 build/make_language_res.py`
# (the same trimming/fuzzy/escape rules as Make-LanguageRes.ps1, proved
# byte-compatible on the manifest hash and checked against a real fpcres build
# on linux-ci-build, 2026-12-19). If python3 or fpcres is not on this machine,
# or regeneration still does not produce a current .res, this reports STALE
# exactly as before -- it never claims success it cannot back up. ONE caveat,
# inherited from LanguageResStamp.ps1 and not introduced here: the LCL's own
# lclstrconsts.<lang>.po catalogues are embedded from whatever Lazarus install
# this machine has, are deliberately NOT part of the hashed manifest, and can
# therefore differ in which languages they cover from a .res another platform
# built -- that is a property of the machine, already true before this script
# could regenerate anything.
#
# ONE implementation: build-unix.sh calls this, and so can a human.

BUILD_DIR=$(cd "$(dirname "$0")" && pwd)
TR4W_DIR=$(dirname "$BUILD_DIR")
REPO=$(dirname "$TR4W_DIR")
STAMP="$TR4W_DIR/res/tr4w_languages.res.inputs"
RES="$TR4W_DIR/res/tr4w_languages.res"

# The mode the build produces; LanguageResStamp.ps1 $script:LanguageResModeDefault.
MODE=fuzzy-included

if command -v sha256sum > /dev/null 2>&1; then
   sha() { sha256sum | cut -d' ' -f1; }
elif command -v shasum > /dev/null 2>&1; then
   sha() { shasum -a 256 | cut -d' ' -f1; }
else
   echo "check-language-res: no sha256sum or shasum on PATH; cannot tell." >&2
   exit 2
fi

WANT=$(mktemp "${TMPDIR:-/tmp}/langres-want.XXXXXX") || exit 2
HAVE=$(mktemp "${TMPDIR:-/tmp}/langres-have.XXXXXX") || exit 2
trap 'rm -f "$WANT" "$HAVE"' EXIT INT TERM

# Builds $WANT from the tree -- always possible, whether or not $RES/$STAMP
# exist yet.
build_want() {
   printf 'mode  %s\n' "$MODE" > "$WANT"
   # The .po names, sorted by BYTE value so the order matches the ordinal sort
   # in PowerShell ('.' sorts before '_': tr4w_pt.po, then tr4w_pt_BR.po).
   for f in $(ls "$REPO"/i18n/tr4w_*.po | sed "s|^$REPO/||" | LC_ALL=C sort) \
            tr4w/build/Make-LanguageRes.ps1 tr4w/build/LanguageResStamp.ps1 \
            tr4w/build/make_language_res.py; do
      if [ ! -f "$REPO/$f" ]; then
         echo "check-language-res: cannot tell -- input $f is missing." >&2
         exit 2
      fi
      printf '%s  %s\n' "$(tr -d '\r' < "$REPO/$f" | sha)" "$f" >> "$WANT"
   done
}

# True when $RES and $STAMP both exist and $WANT (already built) matches the
# stamp. The stamp as written has comment lines and may have CRLF; compare
# the rest.
is_current() {
   [ -f "$RES" ] || return 1
   [ -f "$STAMP" ] || return 1
   tr -d '\r' < "$STAMP" | grep -v '^#' | grep -v '^$' > "$HAVE"
   cmp -s "$WANT" "$HAVE"
}

build_want

if is_current; then
   echo "check-language-res: tr4w_languages.res is current ($(grep -c 'i18n/' "$WANT") catalogues)."
   exit 0
fi

# STALE, or missing outright. Try to fix it ourselves before reporting
# failure -- see REGENERATION above. A failed attempt here is not an error in
# itself: it falls through to the same STALE report this script always gave.
if command -v python3 > /dev/null 2>&1; then
   echo "check-language-res: STALE -- attempting to regenerate with build/make_language_res.py ..." >&2
   if python3 "$BUILD_DIR/make_language_res.py" --repo "$REPO" --quiet; then
      if is_current; then
         echo "check-language-res: regenerated -- commit tr4w/res/tr4w_languages.res together with tr4w_languages.res.inputs."
         exit 0
      fi
      echo "check-language-res: make_language_res.py ran but the .res is still not current." >&2
   else
      echo "check-language-res: make_language_res.py failed; falling back to a plain staleness report." >&2
   fi
else
   echo "check-language-res: python3 not on PATH; cannot attempt to regenerate." >&2
fi

echo "check-language-res: STALE -- tr4w_languages.res was not built from the catalogues in this tree." >&2
if [ -f "$RES" ] && [ -f "$STAMP" ]; then
   echo "  differing inputs (< expected from tree, > recorded in the stamp):" >&2
   diff "$WANT" "$HAVE" | grep '^[<>]' | sed 's/^/    /' >&2
else
   [ -f "$RES" ]   || echo "  tr4w/res/tr4w_languages.res is missing." >&2
   [ -f "$STAMP" ] || echo "  tr4w/res/tr4w_languages.res.inputs is missing." >&2
fi
echo "  Fix: run tr4w/build/make_language_res.py (any platform), or on Windows" >&2
echo "  tr4w/build/Build-App.ps1 / Make-LanguageRes.ps1, then commit" >&2
echo "  tr4w/res/tr4w_languages.res together with tr4w_languages.res.inputs." >&2
exit 1
