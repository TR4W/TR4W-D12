#!/bin/bash
#
# DOES THE PROGRAM STILL SET UP, SCORE AND EXPORT EVERY CONTEST THE WAY IT DID
# WHEN THE MATRIX WAS FROZEN?
#
# The legacy-fixture harness of docs/CONTEST_OWNERSHIP_DESIGN.md (milestone M0),
# and the gate for M1 to M4: for every contest and every station variant it
# boots the contest headless (tr4w.exe <cfg> /MATRIX ...), records the set-up,
# the per-QSO scoring of a fixed synthetic QSO table, what import and parse
# make of it and the totals, and byte-compares the result against frozen/
#
# ---------------------------------------------------------------------------
# WHAT IT SEES THAT THE OTHER ORACLES DO NOT
# ---------------------------------------------------------------------------
#   export-d12-corpus.sh    13 registered contests; blind to set-up, per-QSO
#                           points and every contest with no class
#   test-contest-factory.sh scoring, but over the same 13 logs
#   THIS                    EVERY contest the registry knows, under four
#                           station variants: set-up (the seven Active*
#                           values, every setting contest set-up writes, the
#                           domestic countries, the county-line answer, the CW
#                           memories), per-QSO points and the fields scoring
#                           writes, and what the ADIF import makes of the
#                           records the real exporter produces and of
#                           synthetic foreign-logger ones, and what live
#                           entry makes of 66 typed exchanges; and (M11 S0c)
#                           the key functions on 19 more QSOs and 8 more
#                           exchanges, and the initial exchange offered for
#                           33 calls, from the matrix's OWN call-history file
#
# IT IS A SHARED-ENGINE SIDE-EFFECT DETECTOR (issue 477, 2026-12-23).  The
# record holds NO Cabrillo or ADIF text: a contest's own export lines are
# pinned by its unit tests, the golden corpus and the ADIF round trip.  The ADIF
# each run writes goes to <record>.adi in the fresh directory, which this
# script does not compare; it is the ADIF validator's input (the last step).
# test-matrix-compare.sh checks the comparison itself without a run.
#
# It sees ADIF IMPORT (M5a): the records the export wrote, plus synthetic
# foreign-logger records, read back through the real import path.  And it sees
# PARSING (M5b): a fixed list of typed exchanges through MainUnit.ParametersOkay,
# the routine Enter calls -- accepted or refused, the message, and every field
# the parse set.  It does NOT see the entry window itself.
#
# ---------------------------------------------------------------------------
# WHAT A GREEN RUN MEANS, AND WHAT IT DOES NOT
# ---------------------------------------------------------------------------
# THE FROZEN FILES ARE THIS PROGRAM'S OWN OUTPUT.  A green run says a change
# kept every contest doing what it did on the day of the freeze -- NOT that
# what it did was right.  Defects present that day are pinned exactly as
# faithfully as correct rules; that is the point of a strangler gate, and it is
# the same bargain test-contest-factory.sh makes with its frozen rescores.
#
# ---------------------------------------------------------------------------
# THIS SCRIPT NEVER WRITES THE FROZEN FILES
# ---------------------------------------------------------------------------
# A red run is a finding.  Find out WHY a record moved.  Only a rule that
# genuinely changed -- a sponsor changed it, or a defect was fixed on purpose --
# is a reason to re-freeze, and that is done with freeze-contest-matrix.sh,
# which demands the reason in writing.  NEVER RE-FREEZE TO CLEAR A RED RUN:
# that writes a regression into the oracle, and nothing downstream would ever
# notice.
#
# FAILS CLOSED: no contests captured, a frozen record with no fresh one, a fresh
# record with no frozen one, or any byte difference is a failure (exit 1).  A
# record that says RUN FAILED or RAISED passes only if it said so when frozen,
# and is LISTED on every run so it is never a quiet pass.
#
# Usage:   rebuild the app (Build-App.ps1), make sure TR4W is not running, then
#          bash tr4w/test/contest-matrix/run-contest-matrix.sh
set -u

. "$(dirname "${BASH_SOURCE[0]}")/matrix-lib.sh"

FRESH="$MATRIX_WORK/fresh"

if [ ! -d "$MATRIX_FROZEN" ] || ! ls "$MATRIX_FROZEN"/*.matrix >/dev/null 2>&1; then
   echo "contest-matrix: FAIL -- nothing is frozen in $MATRIX_FROZEN." >&2
   echo "                Freeze first with freeze-contest-matrix.sh --reason ..." >&2
   exit 1
fi

echo "contest matrix: running every contest against $MATRIX_EXE_SRC"
if ! matrix_run "$FRESH"; then
   echo "=== contest matrix: FAILED -- the run could not be done ==="
   exit 1
fi

if [ "${MATRIX_CAPTURED:-0}" -eq 0 ]; then
   echo "=== contest matrix: FAILED -- zero contests captured ==="
   exit 1
fi

matrix_compare "$MATRIX_FROZEN" "$FRESH"
echo "=== contest matrix: $MATRIX_SAME identical, $MATRIX_DIFFER differing, $MATRIX_MISSING missing, $MATRIX_UNFROZEN unfrozen ($MATRIX_CAPTURED contests run) ==="
matrix_report_failures "$FRESH"

if [ $((MATRIX_DIFFER + MATRIX_MISSING + MATRIX_UNFROZEN)) -ne 0 ]; then
   echo "    failing:$MATRIX_FAILED"
   echo "    Full records: $FRESH  (frozen: $MATRIX_FROZEN)"
   exit 1
fi

# THE ADIF RECORDS EVERY CONTEST WROTE, AGAINST AN INDEPENDENT VALIDATOR
# (2026-10-23). Byte-identical to the freeze says nothing about whether the
# freeze was valid ADIF. Runs on the fresh records, so it needs no re-freeze.
echo
bash "$(dirname "${BASH_SOURCE[0]}")/../adif-validate/validate-adif-outputs.sh" matrix || exit 1
exit 0
