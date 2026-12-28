#!/usr/bin/env bash
# validate-adif-outputs.sh [corpus|roundtrip|matrix|all]
#
# IS THE ADIF TR4W WRITES ACCEPTED BY AN INDEPENDENT VALIDATOR?
#
# TWO VALIDATORS, AND adifmt DECIDES (NY4I, 2026-12-01: "adifmt is the more up
# to date parser. YOu can use K1MU's tool but as a check. adifmt is the
# decider."). adifmt is flwyd/adif-multitool. K1MU's validator
# (tools/adifvalidator, vendored -- see its VENDORED.md) runs as a second
# opinion: its findings are printed and decide nothing.
#
# The ADIF the three producers write:
#
#   corpus     build-out/corpus-work/<slug>/*.ADI   export-d12-corpus.sh
#   roundtrip  build-out/adif-validate/roundtrip/   test-adif-roundtrip.sh
#   matrix     build-out/contest-matrix-work/fresh/*.adi, written beside each
#              .matrix record (which does not hold them since issue 477)
#                                                   run-contest-matrix.sh
#
# Each producer calls this at the end of its own run with its own source,
# because that is the only moment its files exist (the round trip deletes its
# work files as it goes, and the matrix keeps its ADIF beside its .matrix records).
# With no argument it checks all three.
#
# WHAT FAILS THE RUN: any adifmt ERROR that is not EXPECTED, and any expected
# error that adifmt does not report. adifmt's warnings are listed and decide
# nothing.
#
# THE EXPECTED ERRORS, expected-adifmt-<source>.txt beside this script: one
# line each, "<name>|<count>|<message>" exactly as the run reports it (the
# record number is dropped), a "#" comment above each saying WHY. <name> is the
# corpus set's folder, or the file's name for the other sources. AN EXPECTED
# ERROR IS ALSO A CHECK OF THE CHECK: if adifmt stops rejecting a value that is
# known to be wrong, the run fails.
#
# EXIT CODES: 0 passed, 1 failed, 3 NOT RUN -- adifmt is not installed, and
# everything that does not need it passed. 3 is not a pass: every caller keeps
# it nonzero, and only build-unix.sh reports it as a skip (issue 489).
#
# IT FAILS CLOSED. A check that passes because it checked nothing is worse than
# no check (CLAUDE.md, "guards must not fail open"). Each of these exits 1 with
# a message: an adifmt that does not run, a requested source with zero files, adifmt ending in a
# way that is not a validation result, no python or no K1MU validator, or the
# K1MU validator crashing.
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
VALIDATOR_DIR="$REPO_ROOT/tools/adifvalidator"
VALIDATOR="$VALIDATOR_DIR/adifparse.py"
WORK="$REPO_ROOT/build-out/adif-validate"
CORPUS_WORK_DIR="${CORPUS_WORK:-$REPO_ROOT/build-out/corpus-work}"
MATRIX_FRESH="${MATRIX_FRESH_DIR:-$REPO_ROOT/build-out/contest-matrix-work/fresh}"
ROUNDTRIP_DIR="$WORK/roundtrip"

what="${1:-all}"
case "$what" in
   corpus|roundtrip|matrix|all) ;;
   *) echo "validate-adif-outputs: unknown source '$what' (corpus, roundtrip, matrix or all)" >&2; exit 1 ;;
esac

die(){
   echo "validate-adif-outputs: FAIL -- $*" >&2
   exit 1
}

# ---- the interpreter: it must RUN, not merely be found on PATH. A Windows
# store stub for python3 is found and does nothing.
PY=""
for cand in python python3; do
   if command -v "$cand" >/dev/null 2>&1 && "$cand" -c 'import sys; sys.exit(0)' >/dev/null 2>&1; then
      PY="$cand"
      break
   fi
done
[ -n "$PY" ] || die "no working python on PATH (tried python, python3)"

[ -f "$VALIDATOR" ] || die "the validator is missing: $VALIDATOR"
[ -f "$VALIDATOR_DIR/adiftags.py" ] || die "the validator's tag tables are missing: $VALIDATOR_DIR/adiftags.py"

native(){
   if command -v cygpath >/dev/null 2>&1; then
      cygpath -m "$1"
   else
      printf '%s\n' "$1"
   fi
}

mkdir -p "$WORK/out" || die "cannot create $WORK/out"
rm -f "$WORK"/out/* "$WORK"/actual-*.txt "$WORK"/pins-*.txt "$WORK"/unexcused-*.txt "$WORK"/stale-*.txt 2>/dev/null

# ---- the file list: "<source> <path>" lines.
LIST="$WORK/files.txt"
: > "$LIST"

if [ "$what" = "corpus" ] || [ "$what" = "all" ]; then
   n0=$(wc -l < "$LIST")
   for f in "$CORPUS_WORK_DIR"/*/*.ADI "$CORPUS_WORK_DIR"/*/*.adi; do
      [ -f "$f" ] || continue
      case "$(basename "$f")" in ref.adi|cand.adi|rescored.adi) continue ;; esac
      printf 'corpus %s\n' "$f" >> "$LIST"
   done
   [ "$(wc -l < "$LIST")" -gt "$n0" ] || die "corpus: no ADIF under $CORPUS_WORK_DIR (run export-d12-corpus.sh first)"
fi

if [ "$what" = "roundtrip" ] || [ "$what" = "all" ]; then
   n0=$(wc -l < "$LIST")
   for f in "$ROUNDTRIP_DIR"/*.adi; do
      [ -f "$f" ] || continue
      printf 'roundtrip %s\n' "$f" >> "$LIST"
   done
   [ "$(wc -l < "$LIST")" -gt "$n0" ] || die "roundtrip: no ADIF under $ROUNDTRIP_DIR (run test-adif-roundtrip.sh first)"
fi

if [ "$what" = "matrix" ] || [ "$what" = "all" ]; then
   n0=$(wc -l < "$LIST")
   mkdir -p "$WORK/matrix" || die "cannot create $WORK/matrix"
   rm -f "$WORK"/matrix/*.adi 2>/dev/null
   for m in "$MATRIX_FRESH"/*.adi; do
      [ -f "$m" ] || continue
      # The records the matrix run left beside each .matrix (issue 477: the
      # record no longer holds them). Four station variants per contest are
      # concatenated into one file; a line that opens with '<' is a record.
      out="$WORK/matrix/$(basename "$m")"
      awk '/^</ { print }' "$m" > "$out"
      if [ -s "$out" ]; then
         printf 'matrix %s\n' "$out" >> "$LIST"
      else
         rm -f "$out"
      fi
   done
   [ "$(wc -l < "$LIST")" -gt "$n0" ] || die "matrix: no ADIF records under $MATRIX_FRESH (run run-contest-matrix.sh first)"
fi

[ -s "$LIST" ] || die "no files to validate"

# ---- run it.
files=0; comp_total=0; cons_total=0; bad_files=""; crashed=""
: > "$WORK/cons-kinds.txt"
seen_sources=" "

while read -r src f; do
   files=$((files+1))
   base="$(basename "$f")"
   tag="${src}-$(basename "$(dirname "$f")")-$base"
   comp="$WORK/out/$tag.comp.txt"
   cons="$WORK/out/$tag.cons.txt"
   log="$WORK/out/$tag.stdout.txt"
   "$PY" "$(native "$VALIDATOR")" -f "$(native "$f")" -a "$(native "$comp")" -c "$(native "$cons")" > "$log" 2>&1
   rc=$?
   # A validator that crashed, or never reached its summary, has said nothing.
   if [ "$rc" -ne 0 ] || ! grep -q 'Informational: Handled' "$log"; then
      crashed="$crashed $tag(rc=$rc)"
      echo "  CRASH  $src  $base -- the validator did not finish:" >&2
      tail -5 "$log" | sed 's/^/           /' >&2
      continue
   fi
   c=$(grep -c 'Compliance error' "$comp" 2>/dev/null)
   k=$(grep -c 'Consistency error' "$cons" 2>/dev/null)
   c=${c:-0}; k=${k:-0}
   comp_total=$((comp_total + c))
   cons_total=$((cons_total + k))
   seen_sources="$seen_sources$src "
   # The findings as pin lines: "<file>|<count>|<message>", line numbers gone.
   grep 'Compliance error' "$comp" | tr -d '\r' | sed 's/^ADIF Compliance error on line [0-9]*: //' \
      | sort | uniq -c \
      | awk -v f="$base" '{ c = $1; $1 = ""; sub(/^ /, ""); print f "|" c "|" $0 }' \
      >> "$WORK/actual-$src.txt"
   grep 'Consistency error' "$cons" | sed 's/^Consistency error on line [0-9]*: //' >> "$WORK/cons-kinds.txt"
done < "$LIST"

# ---- the second opinion: K1MU's findings, printed, deciding nothing.
echo
printf 'second opinion (K1MU, decides nothing): %d file(s), %d compliance error(s), %d consistency finding(s)\n' \
   "$files" "$comp_total" "$cons_total"
for s in corpus roundtrip matrix; do
   [ -s "$WORK/actual-$s.txt" ] || continue
   echo "    $s compliance findings (file|count|message):"
   head -20 "$WORK/actual-$s.txt" | sed 's/^/      /'
done
if [ "$cons_total" -gt 0 ]; then
   sort "$WORK/cons-kinds.txt" | uniq -c | sort -rn | head -12 | sed 's/^/    /'
fi

# ---- THE VERDICT: adifmt (flwyd/adif-multitool). A Go program installed with
# `go install`; ADIFMT_BIN names one directly.
ADIFMT=""
if [ -n "${ADIFMT_BIN:-}" ]; then
   ADIFMT="$ADIFMT_BIN"
elif command -v adifmt >/dev/null 2>&1; then
   ADIFMT="adifmt"
elif [ -x "$HOME/go/bin/adifmt.exe" ]; then
   ADIFMT="$HOME/go/bin/adifmt.exe"
elif [ -x "$HOME/go/bin/adifmt" ]; then
   ADIFMT="$HOME/go/bin/adifmt"
fi
have_adifmt=1
if [ -z "$ADIFMT" ]; then
   have_adifmt=0
elif ! "$ADIFMT" version >/dev/null 2>&1; then
   die "adifmt does not run here, and it decides this check ($ADIFMT)"
fi

broken=""
unexpected=0; missing=0
if [ "$have_adifmt" -eq 1 ]; then
   : > "$WORK/adifmt-findings.txt"
   while read -r src f; do
      if [ "$src" = "corpus" ]; then
         name="$(basename "$(dirname "$f")")"
      else
         name="$(basename "$f")"
      fi
      "$ADIFMT" validate "$(native "$f")" >/dev/null 2>"$WORK/adifmt-one.txt"
      rc=$?
      tr -d '\r' < "$WORK/adifmt-one.txt" > "$WORK/adifmt-one.lf"
      errs=$(grep -c '^ERROR on ' "$WORK/adifmt-one.lf")
      # A non-zero exit must be adifmt's own "got N errors" for the N lines read.
      # Anything else -- a file it could not parse, a changed message -- is not a
      # result, and must not pass as "no errors".
      if [ "$rc" -ne 0 ] && ! grep -q "validate got $errs errors" "$WORK/adifmt-one.lf"; then
         broken="$broken $name(rc=$rc)"
         tail -5 "$WORK/adifmt-one.lf" | sed 's/^/           /' >&2
      fi
      if [ "$rc" -eq 0 ] && [ "$errs" -ne 0 ]; then
         broken="$broken $name(errors-with-exit-0)"
      fi
      grep -E '^(WARNING|ERROR) on ' "$WORK/adifmt-one.lf" \
         | sed -E "s/^(WARNING|ERROR) on .* record ([0-9]+): /\1|$src|$name|\2|/" \
         >> "$WORK/adifmt-findings.txt"
   done < "$LIST"

   n_err=$(grep -c '^ERROR|' "$WORK/adifmt-findings.txt")
   n_warn=$(grep -c '^WARNING|' "$WORK/adifmt-findings.txt")
   echo
   echo "adifmt $("$ADIFMT" version 2>&1 | head -1) (DECIDES): $files file(s), $n_err error(s), $n_warn warning(s)"
   awk -F'|' '{ printf "    %-7s %s record %s: %s\n", $1, $3, $4, $5 }' "$WORK/adifmt-findings.txt" | head -30

   echo
   for s in corpus roundtrip matrix; do
      case "$seen_sources" in *" $s "*) ;; *) continue ;; esac
      awk -F'|' -v s="$s" '$1 == "ERROR" && $2 == s { print $3 "|" $5 }' "$WORK/adifmt-findings.txt" \
         | sort | uniq -c \
         | awk '{ c = $1; $1 = ""; sub(/^ /, ""); i = index($0, "|"); print substr($0, 1, i - 1) "|" c "|" substr($0, i + 1) }' \
         > "$WORK/adifmt-actual-$s.txt"
      expected="$HERE/expected-adifmt-$s.txt"
      : > "$WORK/adifmt-expected-$s.txt"
      if [ -f "$expected" ]; then
         grep -v '^[[:space:]]*#' "$expected" | tr -d '\r' | grep -v '^[[:space:]]*$' > "$WORK/adifmt-expected-$s.txt"
      fi
      grep -Fxv -f "$WORK/adifmt-expected-$s.txt" "$WORK/adifmt-actual-$s.txt" > "$WORK/adifmt-unexpected-$s.txt"
      grep -Fxv -f "$WORK/adifmt-actual-$s.txt" "$WORK/adifmt-expected-$s.txt" > "$WORK/adifmt-missing-$s.txt"
      u=$(wc -l < "$WORK/adifmt-unexpected-$s.txt")
      m=$(wc -l < "$WORK/adifmt-missing-$s.txt")
      e=$(wc -l < "$WORK/adifmt-expected-$s.txt")
      unexpected=$((unexpected + u))
      missing=$((missing + m))
      printf '  %-10s expected error line(s): %d listed, %d seen, %d MISSING; %d UNEXPECTED\n' \
         "$s" "$e" "$((e - m))" "$m" "$u"
      if [ "$u" -gt 0 ]; then
         echo "    UNEXPECTED (name|count|message):"
         head -40 "$WORK/adifmt-unexpected-$s.txt" | sed 's/^/      /'
      fi
      if [ "$m" -gt 0 ]; then
         echo "    MISSING -- expected, and adifmt did not report it:"
         sed 's/^/      /' "$WORK/adifmt-missing-$s.txt"
      fi
   done
else
   echo
   echo "adifmt (DECIDES): not run: adifmt is not installed"
   echo
fi

# ---- THE EXPORT MUST CATCH ITS OWN BAD ADIF (NY4I, 2026-12-01: "we should never
# export non-compliant ADIF ... export APP_TR4W_NONCOMPLIANT_MY_STATE:3>343 so the
# user could track it down"). TR4W moves a value ADIF does not allow into
# APP_TR4W_NONCOMPLIANT_<TAG> and leaves the real tag out, so adifmt has nothing
# to reject. Two checks follow from that:
#   1. adifmt reports no error we did not list (above: any bad ADIF we did not
#      expect fails the run);
#   2. every APP_TR4W_NONCOMPLIANT_<TAG> in the files is one we pinned in
#      expected-noncompliant-<source>.txt ("<name>|<count>|<TAG>", a "#" comment
#      above each saying why), and every pinned one is there -- so the bad value
#      is caught into the field, and a record that stops being caught fails.
nc_unexpected=0; nc_missing=0
for s in corpus roundtrip matrix; do
   case "$seen_sources" in *" $s "*) ;; *) continue ;; esac
   : > "$WORK/nc-actual-$s.txt"
   while read -r src f; do
      [ "$src" = "$s" ] || continue
      if [ "$s" = "corpus" ]; then
         name="$(basename "$(dirname "$f")")"
      else
         name="$(basename "$f")"
      fi
      grep -o -i '<APP_TR4W_NONCOMPLIANT_[A-Z0-9_]*:' "$f" | tr -d '\r' \
         | sed -E 's/^<APP_TR4W_NONCOMPLIANT_//I; s/:$//' | tr 'a-z' 'A-Z' | sort | uniq -c \
         | awk -v n="$name" '{ print n "|" $1 "|" $2 }' >> "$WORK/nc-actual-$s.txt"
   done < "$LIST"
   : > "$WORK/nc-expected-$s.txt"
   if [ -f "$HERE/expected-noncompliant-$s.txt" ]; then
      grep -v '^[[:space:]]*#' "$HERE/expected-noncompliant-$s.txt" | tr -d '\r' | grep -v '^[[:space:]]*$' > "$WORK/nc-expected-$s.txt"
   fi
   grep -Fxv -f "$WORK/nc-expected-$s.txt" "$WORK/nc-actual-$s.txt" > "$WORK/nc-unexpected-$s.txt"
   grep -Fxv -f "$WORK/nc-actual-$s.txt" "$WORK/nc-expected-$s.txt" > "$WORK/nc-missing-$s.txt"
   u=$(wc -l < "$WORK/nc-unexpected-$s.txt")
   m=$(wc -l < "$WORK/nc-missing-$s.txt")
   e=$(wc -l < "$WORK/nc-expected-$s.txt")
   nc_unexpected=$((nc_unexpected + u))
   nc_missing=$((nc_missing + m))
   printf '  %-10s APP_TR4W_NONCOMPLIANT_* field(s): %d pinned, %d seen, %d MISSING; %d UNEXPECTED\n' \
      "$s" "$e" "$((e - m))" "$m" "$u"
   if [ "$u" -gt 0 ]; then
      echo "    UNEXPECTED (name|count|tag) -- the export moved a value nobody pinned:"
      sed 's/^/      /' "$WORK/nc-unexpected-$s.txt"
   fi
   if [ "$m" -gt 0 ]; then
      echo "    MISSING -- pinned, and the export did not write it:"
      sed 's/^/      /' "$WORK/nc-missing-$s.txt"
   fi
done

# ---- THE CHECK OF THE CHECK: adifmt must still reject the bad value the export
# now keeps out of the file. A synthetic record, written here, with the exact
# shape the corpus once produced (STATE ON beside DXCC 291). If adifmt accepted
# it, "adifmt found no errors" above would prove nothing.
synth_failed=0
if [ "$have_adifmt" -eq 1 ]; then
   SYNTH="$WORK/synthetic-bad.adi"
   printf '<ADIF_VER:5>3.1.6 <EOH>\n<CALL:5>WE3WI <QSO_DATE:8>20250126 <TIME_ON:6>164152 <BAND:3>20m <MODE:3>SSB <DXCC:3>291 <STATE:2>ON <EOR>\n' > "$SYNTH"
   "$ADIFMT" validate "$(native "$SYNTH")" >/dev/null 2>"$WORK/adifmt-synth.txt"
   synth_rc=$?
   if [ "$synth_rc" -eq 0 ] || ! grep -q 'STATE value "ON" is not valid for DXCC="291"' "$WORK/adifmt-synth.txt"; then
      echo "  SELF-CHECK FAILED: adifmt did not reject a synthetic STATE ON for DXCC 291 (exit $synth_rc)"
      synth_failed=1
   else
      echo "  self-check: adifmt rejects a synthetic STATE ON for DXCC 291, as it must"
      synth_failed=0
   fi
fi

echo
if [ -n "$crashed" ]; then
   echo "=== ADIF validation: FAILED -- the K1MU validator crashed on:$crashed ==="
   exit 1
fi
if [ -n "$broken" ]; then
   echo "=== ADIF validation: FAILED -- adifmt gave no usable result for:$broken ==="
   exit 1
fi
if [ "$files" -eq 0 ]; then
   echo "=== ADIF validation: FAILED -- no file was validated ==="
   exit 1
fi
if [ "$unexpected" -ne 0 ] || [ "$missing" -ne 0 ]; then
   echo "=== ADIF validation: FAILED -- adifmt: $unexpected unexpected error line(s), $missing expected one(s) missing ==="
   exit 1
fi
if [ "$synth_failed" -ne 0 ]; then
   echo "=== ADIF validation: FAILED -- adifmt no longer rejects a known-bad record, so its verdict means nothing ==="
   exit 1
fi
if [ "$nc_unexpected" -ne 0 ] || [ "$nc_missing" -ne 0 ]; then
   echo "=== ADIF validation: FAILED -- APP_TR4W_NONCOMPLIANT_*: $nc_unexpected unexpected, $nc_missing pinned one(s) missing ==="
   exit 1
fi
if [ "$have_adifmt" -eq 0 ]; then
   echo "=== ADIF validation: NOT RUN -- adifmt is not installed; $files file(s) got the second opinion and the noncompliant pins only ==="
   exit 3
fi
echo "=== ADIF validation: PASSED -- adifmt checked $files file(s): every error is expected, every expected error appeared, every noncompliant value was caught ==="
exit 0
