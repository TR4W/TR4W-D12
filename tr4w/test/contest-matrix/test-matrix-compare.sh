#!/bin/bash
#
# DRY CHECK OF THE MATRIX COMPARISON -- runs no application and no contest.
#
# Exercises matrix_compare (matrix-lib.sh), the code run-contest-matrix.sh
# compares with, over a scratch copy of the frozen records:
#   1. a copy of the frozen set against itself            -> passes, all identical
#   2. one scoring line changed (pts=1 -> pts=2)           -> fails, 1 DIFF
#   3. one parsed-field line changed (import section)      -> fails, 1 DIFF
#   4. one record removed                                  -> fails, 1 MISSING
#   5. one record the frozen set lacks                     -> fails, 1 UNFROZEN
#   6. an empty frozen directory                           -> fails (not a pass)
# and the frozen set itself (issue 477): it holds no export section and no
# Cabrillo or ADIF line, and it holds at least FLOOR records.
#
# Usage:   bash tr4w/test/contest-matrix/test-matrix-compare.sh
set -u

. "$(dirname "${BASH_SOURCE[0]}")/matrix-lib.sh"

FLOOR=200
T="$MATRIX_REPO_ROOT/build-out/matrix-compare-selftest"
fails=0

check(){
   # check <what> <expected rc> <actual rc>
   if [ "$2" -eq "$3" ]; then
      echo "  ok    $1"
   else
      echo "  FAIL  $1 (expected rc $2, got $3)"
      fails=$((fails+1))
   fi
}

count_is(){
   # count_is <what> <expected> <actual>
   if [ "$2" = "$3" ]; then
      echo "  ok    $1 = $3"
   else
      echo "  FAIL  $1: expected $2, got $3"
      fails=$((fails+1))
   fi
}

rm -rf "$T"; mkdir -p "$T/fresh" || exit 1
n=$(ls "$MATRIX_FROZEN"/*.matrix 2>/dev/null | wc -l)
if [ "$n" -lt "$FLOOR" ]; then
   echo "FAIL -- only $n frozen records (floor $FLOOR)"; exit 1
fi
cp "$MATRIX_FROZEN"/*.matrix "$T/fresh"/ || exit 1

echo "1. the frozen set against itself ($n records)"
matrix_compare "$MATRIX_FROZEN" "$T/fresh" >/dev/null; check "identical passes" 0 $?
count_is "identical" "$n" "$MATRIX_SAME"

# 2. A SCORE: the first scoring line of WWDIGI, points 1 -> 2 (byte edit, CRLF kept).
sed -b -i '0,/ pts=1 /s// pts=2 /' "$T/fresh/WWDIGI.matrix"
echo "2. a changed score"
matrix_compare "$MATRIX_FROZEN" "$T/fresh" >/dev/null; check "changed score fails" 1 $?
count_is "differing" 1 "$MATRIX_DIFFER"
cp "$MATRIX_FROZEN/WWDIGI.matrix" "$T/fresh/"

# 3. A PARSED FIELD: the first import line of WWDIGI, call=W1AW -> call=W1AX.
sed -b -i '0,/^imp export.01 | parsed=TRUE call=W1AW /s//imp export.01 | parsed=TRUE call=W1AX /' "$T/fresh/WWDIGI.matrix"
echo "3. a changed parsed field"
matrix_compare "$MATRIX_FROZEN" "$T/fresh" >/dev/null; check "changed parsed field fails" 1 $?
count_is "differing" 1 "$MATRIX_DIFFER"
cp "$MATRIX_FROZEN/WWDIGI.matrix" "$T/fresh/"

echo "4. a missing record"
rm -f "$T/fresh/WWDIGI.matrix"
matrix_compare "$MATRIX_FROZEN" "$T/fresh" >/dev/null; check "missing record fails" 1 $?
count_is "missing" 1 "$MATRIX_MISSING"
cp "$MATRIX_FROZEN/WWDIGI.matrix" "$T/fresh/"

echo "5. a record that was never frozen"
cp "$MATRIX_FROZEN/WWDIGI.matrix" "$T/fresh/NEVER_FROZEN.matrix"
matrix_compare "$MATRIX_FROZEN" "$T/fresh" >/dev/null; check "unfrozen record fails" 1 $?
count_is "unfrozen" 1 "$MATRIX_UNFROZEN"
rm -f "$T/fresh/NEVER_FROZEN.matrix"

echo "6. nothing frozen"
mkdir -p "$T/empty"
matrix_compare "$T/empty" "$T/fresh" >/dev/null; check "empty frozen dir fails" 1 $?

echo "7. the frozen set holds no export text (issue 477)"
hits=$(grep -l -a -E '^(== export\.|QSO: |X-QSO: |CONTEST: |<CALL:)' "$MATRIX_FROZEN"/*.matrix 2>/dev/null | wc -l)
count_is "frozen records with export text" 0 "$hits"

rm -rf "$T"
if [ "$fails" -ne 0 ]; then
   echo "=== matrix compare self-test: $fails FAILED ==="
   exit 1
fi
echo "=== matrix compare self-test: passed ==="
exit 0
