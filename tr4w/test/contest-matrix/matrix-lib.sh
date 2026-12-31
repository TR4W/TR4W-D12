#!/bin/bash
#
# matrix-lib.sh -- THE ONE RUN LOOP behind run-contest-matrix.sh (compare) and
# freeze-contest-matrix.sh (freeze).  Sourced, never run.
#
# It lives in one file because the two scripts must agree byte for byte on how
# a record is produced: if the freeze wrote records one way and the compare
# produced them another, every contest would report a difference that is not
# one -- on the gate that is supposed to watch setup, scoring and export.
#
# ---------------------------------------------------------------------------
# WHAT A RUN IS
# ---------------------------------------------------------------------------
#   1. tr4w.exe /MATRIXLIST lists every contest the registry knows (iterated
#      by the program -- nothing here names a contest), one line each:
#          record-name|id|class-unit|P|DF|host
#   2. For each contest and each STATION VARIANT, a .cfg is written into a
#      fresh scratch directory and the program is started on it with
#          <cfg> /MATRIX <record> <id> --settings <fixture copy>
#      so the contest is set up by the ordinary startup path, exactly as an
#      operator opening it would.  ONE PROCESS PER RECORD: FoundContest is not
#      idempotent, so a shared process would make each record depend on the
#      contests run before it.  See uContestMatrix's header.
#   3. The variant records are concatenated into <record-name>.matrix.
#
# THE RECORD NAME IS THE CONTEST'S ID WITH EVERY BLANK WRITTEN '_' (Q108 S3,
# 2026-10-17) -- 'NC QSO PARTY' is NC_QSO_PARTY.matrix -- one rule for a
# legacy contest and one registered by id.  It is derived in ONE place, the
# program's uContestMatrix.MatrixRecordName, and arrives here as the list's
# first field; nothing in these scripts derives it again.  An id IS stored
# with blanks (a log's contest row, a .cfg), and the scripts could carry them
# with quoting, but a blank in a file name is a hazard for every reader of
# this directory -- a word-split loop, an unquoted argument, a tool's path
# list -- and the '_' costs nothing: no id holds one today, and the program
# refuses two ids that map to one name.  Name records by that name (or by
# their id) when freezing some of them.
#
# THE APPLICATION MUST HOLD ONLY THE FACTORY'S CONTESTS.  The list carries
# each contest's class unit, and a unit that is not in src/contestFactory --
# the unit tests' by-id fixture, linked into the wrong program -- refuses the
# whole run.  This is the running application's own registry answering, which
# no lint over the .lpr files can see.
#
# THE STATION VARIANTS, AND WHY THESE FOUR
#   us       K0AAA, Kansas.  A US station that is the host of no state party.
#   us-host  ONLY for a QSO party (the list's fourth field, IsUSQSOParty, is 1).
#            MY STATE is the FIRST KEY of the contest's domestic file -- what
#            FoundMyStateInDomFile tests MY STATE against -- or, when the row
#            names no file, the host state itself.  The call is VE7AAA (grid
#            CN89) when the host is a VE7 party, K0AAA (EM17) otherwise.
#   ve       VE3AAA, Ontario.  W/VE contests treat VE differently from DX.
#   dx       DL1AAA, Germany.  No MY STATE at all.  DL1ABC in the QSO table is
#            its same-country contact.
#   Every variant also states MY NAME, MY FD CLASS, MY CHECK and MY PREC, so a
#   contest that sends one of them has a value to send.
#
# ---------------------------------------------------------------------------
# DETERMINISM, AND WHAT IT RESTS ON
# ---------------------------------------------------------------------------
#   * The program reads the matrix's OWN settings fixture (settings/tr4w.json),
#     COPIED into the scratch directory for every run so nothing a run writes
#     can reach the tracked file -- never the operator's settings.
#   * --settings moves the writable data directory into the scratch directory,
#     which holds no CTY.DAT, so the SHIPPED tr4w/target/cty.dat answers, not a
#     copy a developer downloaded.  Same reasoning as the golden corpus.
#   * The program runs from a copy of the tracked files of tr4w/target (one
#     copy for each worker), so dom/ and cty.dat are the tracked ones.
#     COMMONMESSAGES.INI is NOT tracked and would change the recorded CW
#     memories, so its presence there refuses the run.
#   * THE SECRET VAULT IS EMPTY: the program installs an in-memory vault for
#     /MATRIX (uProgramMain), so no credential from the machine's own store
#     reaches a record, and matrix_check_no_credentials fails the run if a
#     setting named KEY, PASSWORD, SECRET or TOKEN appears in one (issue 195).
#   * Times are fixed in the QSO table; the one clock-derived setting (CONTEST
#     TITLE) is left out; machine paths are replaced in the program.
#   * THE CALL-HISTORY FILE IS THE MATRIX'S OWN (M11 S0c): MATRIX-TRMASTER.DTA,
#     built from trmaster-fixture.txt by make-trmaster-fixture.py, copied into
#     each run directory under that name -- NOT as TRMASTER.DTA, so the
#     program's own file resolution never finds it. Only the record's
#     initialexchange section opens it (uContestMatrix). THAT IS NOT THE WHOLE
#     STORY: POTA's profile sets initialexchange.trmaster.program, so its parse
#     reads operator names through InitOperatorNameSet from the SHIPPED
#     tr4w/target/TRMASTER.DTA, which is refreshed monthly. A refresh that gives
#     a call a junk name (2A, QRA:) can turn POTA's record red with no code
#     change (seen 2026-11-07).
#   Two consecutive runs are byte-identical -- that was checked when the
#   matrix was first frozen, and the compare would expose any drift since.
set -u

MATRIX_REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
MATRIX_DIR="$MATRIX_REPO_ROOT/tr4w/test/contest-matrix"
MATRIX_FROZEN="$MATRIX_DIR/frozen"
MATRIX_SETTINGS="$MATRIX_DIR/settings/tr4w.json"
MATRIX_TRMASTER="$MATRIX_DIR/MATRIX-TRMASTER.DTA"
MATRIX_TARGET="$MATRIX_REPO_ROOT/tr4w/target"
MATRIX_FACTORY_SRC="$MATRIX_REPO_ROOT/tr4w/src/contestFactory"
. "$(dirname "${BASH_SOURCE[0]}")/../app-exe.sh"
MATRIX_EXE_SRC="$MATRIX_REPO_ROOT/$TR4W_APP_EXE_REL"
MATRIX_EXE="matrix-run.exe"
MATRIX_WORK="$MATRIX_REPO_ROOT/build-out/contest-matrix-work"

# CONTESTS RUN AT ONCE: half the processors, 1 to 8. MATRIX_JOBS overrides.
MATRIX_DEFAULT_JOBS=$(($(nproc 2>/dev/null || echo 2) / 2))
[ "$MATRIX_DEFAULT_JOBS" -ge 1 ] || MATRIX_DEFAULT_JOBS=1
[ "$MATRIX_DEFAULT_JOBS" -le 8 ] || MATRIX_DEFAULT_JOBS=8

# tr4w_refuse_if_running -- a run writes tr4w.log in tr4w/target.
. "$MATRIX_REPO_ROOT/tr4w/test/tr4w-not-running.sh"

# A record line ends CRLF, the same as the lines the program writes, so a
# concatenated record has one line ending throughout.
matrix_line(){
   printf '%s\r\n' "$1"
}

# What an exit code means, in words -- the export corpus's table, for the
# codes a headless TR4W actually returns.
matrix_exit_reason(){
   case "$1" in
      124)        echo "timed out -- a dialog, or a hang" ;;
      1)          echo "refused at startup" ;;
      2)          echo "the record could not be written" ;;
      4)          echo "no usable contest file" ;;
      217)        echo "CRASHED: unhandled exception" ;;
      3221225477) echo "CRASHED: access violation" ;;
      3221225725) echo "CRASHED: stack overflow" ;;
      *)          echo "exited $1" ;;
   esac
}

# matrix_preflight -- every condition that would make a run measure the wrong
# thing is a refusal, not a warning.
matrix_preflight(){
   if ! tr4w_refuse_if_running "contest-matrix"; then
      return 1
   fi
   if [ ! -f "$MATRIX_EXE_SRC" ]; then
      echo "contest-matrix: no app at $MATRIX_EXE_SRC -- run Build-App.ps1 first" >&2
      return 1
   fi
   if [ ! -f "$MATRIX_SETTINGS" ]; then
      echo "contest-matrix: the settings fixture $MATRIX_SETTINGS is missing" >&2
      echo "                -- it is tracked, so the checkout is incomplete." >&2
      return 1
   fi
   if [ ! -f "$MATRIX_TRMASTER" ]; then
      echo "contest-matrix: the call-history fixture $MATRIX_TRMASTER is missing" >&2
      echo "                -- it is tracked (make-trmaster-fixture.py writes it)." >&2
      return 1
   fi
   if ls "$MATRIX_TARGET"/[Cc][Oo][Mm][Mm][Oo][Nn][Mm][Ee][Ss][Ss][Aa][Gg][Ee][Ss].[Ii][Nn][Ii] >/dev/null 2>&1; then
      echo "contest-matrix: REFUSING -- tr4w/target holds a COMMONMESSAGES.INI." >&2
      echo "                It is untracked and would change the recorded CW" >&2
      echo "                memories, so the run would describe this machine." >&2
      return 1
   fi
   return 0
}

# matrix_dom_first_key <DF> -- the first key FoundMyStateInDomFile could match:
# the text before '=' on the first line that has one, cut at '>', trimmed.
# EnumDOM2's own reading, line for line.  Empty when there is no such file.
matrix_dom_first_key(){
   local df="$1" f
   [ -n "$df" ] || return 0
   f=$(find "$MATRIX_TARGET/dom" -maxdepth 1 -iname "$df.dom" 2>/dev/null | head -1)
   [ -n "$f" ] || return 0
   tr -d '\r' < "$f" | awk -F'=' 'NF > 1 {
         k = $1; sub(/>.*/, "", k);
         gsub(/^[ \t]+|[ \t]+$/, "", k);
         print k; exit }'
}

# matrix_write_cfg <file> <call> <state> <section> <grid> <contest spelling>
# The station first and CONTEST last, as a real contest .cfg has it: FoundContest
# reads MY STATE and MY CALL, so they must already be set when CONTEST runs it.
matrix_write_cfg(){
   local f="$1" call="$2" state="$3" section="$4" grid="$5" contest="$6"
   {
      matrix_line "[COMMANDS]"
      matrix_line "MY CALL=$call"
      [ -n "$state" ] && matrix_line "MY STATE=$state"
      matrix_line "MY SECTION=$section"
      matrix_line "MY GRID=$grid"
      matrix_line "MY NAME=TOM"
      matrix_line "MY FD CLASS=1A"
      matrix_line "MY CHECK=99"
      matrix_line "MY PREC=A"
      matrix_line "CONTEST=$contest"
   } > "$f"
}

# matrix_run_one <record-file> <id> <label> <call> <state> <section> <grid>
# Appends one variant's record to <record-file>.  The id is both the .cfg's
# CONTEST spelling and the contest /MATRIX is asked for.  Returns 3 when
# another TR4W is running or holds the install's mutex, which the caller
# treats as fatal:
# every later run would be refused the same way.
matrix_run_one(){
   local rec="$1" id="$2" label="$3"
   local call="$4" state="$5" section="$6" grid="$7"
   local run="$MATRIX_RUN" rc

   rm -rf "$run"
   mkdir -p "$run" || return 1
   matrix_write_cfg "$run/MATRIX.CFG" "$call" "$state" "$section" "$grid" "$id"
   cp "$MATRIX_SETTINGS" "$run/tr4w.json" || return 1
   cp "$MATRIX_TRMASTER" "$run/MATRIX-TRMASTER.DTA" || return 1

   ( cd "$MATRIX_BIN" && MSYS_NO_PATHCONV=1 timeout 60 "./$MATRIX_EXE" \
        "$(cygpath -w "$run/MATRIX.CFG")" /MATRIX "$(cygpath -w "$run/out.matrix")" \
        "$id" --unattended --settings "$(cygpath -w "$run/tr4w.json")" >/dev/null 2>&1 )
   rc=$?

   matrix_line "### variant $label: MY CALL=$call MY STATE=$state MY SECTION=$section MY GRID=$grid" >> "$rec"
   if [ "$rc" -eq 3 ]; then
      return 3
   fi
   if [ "$rc" -eq 0 ] && [ -f "$run/out.matrix" ]; then
      cat "$run/out.matrix" >> "$rec"
      # THE ADIF THE EXPORT WROTE is NOT part of the record (issue 477); the
      # program leaves it beside the record for the ADIF validator. The
      # variants are concatenated the same way, into <record-name>.adi, which
      # neither the compare nor the freeze reads.
      if [ -f "$run/out.adi" ]; then
         cat "$run/out.adi" >> "${rec%.matrix}.adi"
      fi
   else
      # RECORDED, NOT SKIPPED.  A contest that cannot be opened today is a
      # fact about today, and freezing it means the day it starts opening --
      # or a second one stops -- is a difference somebody has to look at.
      matrix_line "RUN FAILED: exit $rc ($(matrix_exit_reason "$rc"))" >> "$rec"
   fi
   return 0
}

# matrix_check_units <list-file> -- every contest the application lists comes
# from a unit in src/contestFactory.  Prints each one that does not and
# returns 1; a contest with no class (an empty unit) is the engine's, not a
# unit's, and passes.
matrix_check_units(){
   local list="$1" bad=0 name id unit rest
   while IFS='|' read -r name id unit rest; do
      [ -n "$unit" ] || continue
      if [ -z "$(find "$MATRIX_FACTORY_SRC" -maxdepth 1 -iname "$unit.pas" 2>/dev/null | head -1)" ]; then
         echo "contest-matrix: REFUSING -- the application registers '$id' from unit $unit," >&2
         echo "                which is not in tr4w/src/contestFactory.  A test fixture" >&2
         echo "                (tr4w/test/unit) linked into tr4w.lpr?  See Lint-ContestUnitsLinked." >&2
         bad=1
      fi
   done < "$list"
   return $bad
}

# matrix_worker <number> <workers> <out-dir> <list> [RECORD-NAME-OR-ID ...]
# Every <workers>th wanted contest of <list>, one after the other, in this
# worker's own copy of the program folder. Writes how many it captured, or
# STOPPED, into its folder: it runs in a subshell, so a variable would be lost.
matrix_worker(){
   local me="$1" jobs="$2" out="$3" list="$4"; shift 4
   local n=0 turn=0 rc=0 name id unit p df host want s key hcall hsection hgrid rec
   MATRIX_BIN="$MATRIX_WORK/worker$me/target"
   MATRIX_RUN="$MATRIX_WORK/worker$me/run"

   # '|', NOT A TAB: IFS whitespace collapses two adjacent separators, so an
   # empty field (Colorado's DF) would shift every field after it.  Every use
   # of name and id below is QUOTED: an id holds blanks.
   while IFS='|' read -r name id unit p df host; do
      [ -n "$name" ] || continue

      if [ $# -gt 0 ]; then
         want=0
         for s in "$@"; do
            [ "$s" = "$name" ] && want=1
            [ "$s" = "$id" ] && want=1
         done
         [ $want -eq 1 ] || continue
      fi

      turn=$((turn+1))
      [ $((turn % jobs)) -eq "$me" ] || continue

      rec="$out/$name.matrix"
      : > "$rec"

      matrix_run_one "$rec" "$id" us K0AAA KS KS EM17
      rc=$?
      [ $rc -eq 3 ] && break

      if [ "$p" != "0" ]; then
         key=$(matrix_dom_first_key "$df")
         [ -n "$key" ] || key="$host"
         hcall=K0AAA; hsection=KS; hgrid=EM17
         case "$host" in
            VE*) hcall=VE7AAA; hsection=BC; hgrid=CN89 ;;
         esac
         matrix_run_one "$rec" "$id" us-host "$hcall" "$key" "$hsection" "$hgrid"
         rc=$?
         [ $rc -eq 3 ] && break
      fi

      matrix_run_one "$rec" "$id" ve VE3AAA ON ON FN03
      rc=$?
      [ $rc -eq 3 ] && break

      matrix_run_one "$rec" "$id" dx DL1AAA "" DX JO62
      rc=$?
      [ $rc -eq 3 ] && break

      n=$((n+1))
      printf '.'
   done < "$list"

   if [ $rc -eq 3 ]; then
      echo STOPPED > "$MATRIX_WORK/worker$me/captured"
   else
      echo "$n" > "$MATRIX_WORK/worker$me/captured"
   fi
}

# matrix_make_worker <number> -- THE TRACKED FILES OF tr4w/target AND THE
# PROGRAM, in a folder of the worker's own (34 MB). The single-instance lock is
# named after the program's folder and tr4w.log is written there, so workers
# share neither with each other nor with an operator's TR4W.
matrix_make_worker(){
   local dir="$MATRIX_WORK/worker$1"
   rm -rf "$dir"
   mkdir -p "$dir/target" || return 1
   ( cd "$MATRIX_TARGET" && git ls-files -z | xargs -0 cp --parents -t "$dir/target" ) || return 1
   cp "$MATRIX_EXE_SRC" "$dir/target/$MATRIX_EXE"
}

# matrix_run <out-dir> [RECORD-NAME-OR-ID ...]
# Writes one <record-name>.matrix per contest into <out-dir> (emptied first).
# No names means every contest; a name is a record name (NC_QSO_PARTY) or the
# id it comes from ("NC QSO PARTY").  Prints a progress dot per contest and a
# count at the end.  Non-zero when the run could not be done at all.
matrix_run(){
   local out="$1"; shift
   local list="$MATRIX_WORK/contests.tsv"
   local n=0 rc i captured jobs="${MATRIX_JOBS:-$MATRIX_DEFAULT_JOBS}"

   # Never more workers than contests asked for.
   if [ $# -gt 0 ] && [ $# -lt "$jobs" ]; then
      jobs=$#
   fi

   matrix_preflight || return 1
   mkdir -p "$MATRIX_WORK" || return 1
   rm -rf "$out"
   mkdir -p "$out" || return 1

   for ((i = 0; i < jobs; i++)); do
      matrix_make_worker "$i" || return 1
   done

   rm -f "$list"
   ( cd "$MATRIX_WORK/worker0/target" && MSYS_NO_PATHCONV=1 timeout 60 "./$MATRIX_EXE" \
        /MATRIXLIST "$(cygpath -w "$list")" --unattended >/dev/null 2>&1 )
   rc=$?
   if [ "$rc" -ne 0 ] || [ ! -s "$list" ]; then
      echo "contest-matrix: /MATRIXLIST failed ($(matrix_exit_reason "$rc")) -- nothing to run" >&2
      return 1
   fi

   # The list is CRLF; the last field's CR is stripped in the loop below, and
   # here, for the unit check, the whole file is read through tr.
   tr -d '\r' < "$list" > "$list.lf"
   if ! matrix_check_units "$list.lf"; then
      return 1
   fi

   for ((i = 0; i < jobs; i++)); do
      matrix_worker "$i" "$jobs" "$out" "$list.lf" "$@" &
   done
   wait
   printf '\n'

   for ((i = 0; i < jobs; i++)); do
      captured=$(cat "$MATRIX_WORK/worker$i/captured" 2>/dev/null)
      case "$captured" in
         STOPPED)      rc=3 ;;
         ''|*[!0-9]*)  echo "contest-matrix: worker $i ended without a result" >&2
                       return 1 ;;
         *)            n=$((n+captured)) ;;
      esac
      rm -rf "$MATRIX_WORK/worker$i"
   done

   if [ "${rc:-0}" -eq 3 ]; then
      echo "contest-matrix: STOPPED -- another TR4W is running (or holds this" >&2
      echo "                install's mutex). Close it and run again." >&2
      return 1
   fi

   if ! matrix_check_no_credentials "$out"; then
      return 1
   fi

   MATRIX_CAPTURED=$n
   return 0
}

# matrix_check_no_credentials <dir> -- NO RECORD MAY HOLD A CREDENTIAL (issue
# 195). A record is committed to a public repository when it is frozen, and a
# credential-backed setting reaches it when the program reads the machine's own
# vault (the run installs an empty one precisely so that cannot happen). This
# is the check that FAILS if it ever does again, for any reason.
#
# Looks at the KEY of every setting.* line -- the text before '=' -- for the
# whole word KEY, PASSWORD, SECRET or TOKEN, so KEYER and KEYBOARD do not match.
# Prints file names and setting names only, NEVER a value, and returns 1 when
# any is found or when no record carries a setting line at all (a pattern that
# matches nothing in a directory that holds no settings is a guard that has
# failed open).
matrix_check_no_credentials(){
   local dir="$1" f hits bad=0 seen=0
   for f in "$dir"/*.matrix; do
      [ -f "$f" ] || continue
      if grep -q -E '^setting\.' "$f"; then
         seen=$((seen+1))
      fi
      hits=$(grep -o -E '^setting\.[^=]*=' "$f" \
             | grep -i -E '[^A-Za-z](KEY|PASSWORD|SECRET|TOKEN)([^A-Za-z]|=$)' \
             | sed 's/=$//' | sort -u | tr -d '\r')
      if [ -n "$hits" ]; then
         echo "contest-matrix: FAIL -- $(basename "$f") records a credential-named setting:" >&2
         echo "$hits" | sed 's/^/                /' >&2
         bad=1
      fi
   done
   if [ "$seen" -eq 0 ]; then
      echo "contest-matrix: FAIL -- no record carries a setting.* line, so the credential" >&2
      echo "                check could not have seen anything (it would pass blind)." >&2
      return 1
   fi
   if [ "$bad" -ne 0 ]; then
      echo "                A record must never carry a credential; do NOT freeze these." >&2
      return 1
   fi
   return 0
}

# matrix_compare <frozen-dir> <fresh-dir> -- THE COMPARISON, byte for byte, in
# one place so test-matrix-compare.sh can exercise the very code the run uses.
# Prints one line per MISSING (frozen, no fresh record), DIFF and UNFROZEN
# (fresh, never frozen) record; sets MATRIX_SAME, MATRIX_DIFFER,
# MATRIX_MISSING, MATRIX_UNFROZEN and MATRIX_FAILED (the names). Returns 1
# when anything differs, is missing or is unfrozen, and ALSO when the frozen
# directory holds no record at all (a compare of nothing is a guard that
# failed open).
matrix_compare(){
   local frozen="$1" fresh="$2" f name n=0
   MATRIX_SAME=0; MATRIX_DIFFER=0; MATRIX_MISSING=0; MATRIX_UNFROZEN=0
   MATRIX_FAILED=""

   for f in "$frozen"/*.matrix; do
      [ -f "$f" ] || continue
      n=$((n+1))
      name=$(basename "$f")
      if [ ! -f "$fresh/$name" ]; then
         printf '  MISSING  %-28s (frozen, but this run produced no record)\n' "${name%.matrix}"
         MATRIX_MISSING=$((MATRIX_MISSING+1)); MATRIX_FAILED="$MATRIX_FAILED ${name%.matrix}"
      elif cmp -s "$f" "$fresh/$name"; then
         MATRIX_SAME=$((MATRIX_SAME+1))
      else
         printf '  DIFF     %-28s\n' "${name%.matrix}"
         # THE FIRST FEW CHANGED LINES, to say what moved.  Display only -- cmp
         # above decided, byte for byte; --strip-trailing-cr keeps a line-ending
         # change from drowning the content change in this excerpt.
         diff --strip-trailing-cr "$f" "$fresh/$name" | tr -d '\r' | head -8 | sed 's/^/           /'
         MATRIX_DIFFER=$((MATRIX_DIFFER+1)); MATRIX_FAILED="$MATRIX_FAILED ${name%.matrix}"
      fi
   done

   for f in "$fresh"/*.matrix; do
      [ -f "$f" ] || continue
      name=$(basename "$f")
      if [ ! -f "$frozen/$name" ]; then
         printf '  UNFROZEN %-28s (a contest this run found that was never frozen)\n' "${name%.matrix}"
         MATRIX_UNFROZEN=$((MATRIX_UNFROZEN+1)); MATRIX_FAILED="$MATRIX_FAILED ${name%.matrix}"
      fi
   done

   if [ "$n" -eq 0 ]; then
      MATRIX_MISSING=$((MATRIX_MISSING+1)); MATRIX_FAILED="$MATRIX_FAILED (nothing frozen)"
   fi
   if [ $((MATRIX_DIFFER + MATRIX_MISSING + MATRIX_UNFROZEN)) -ne 0 ]; then
      return 1
   fi
   return 0
}

# matrix_report_failures <dir> -- every record line that says something raised
# or a run failed, so neither is ever a quiet pass.  Prints the count.
matrix_report_failures(){
   local dir="$1" f n first
   for f in "$dir"/*.matrix; do
      n=$(grep -c -E '^(RUN FAILED|RAISED)' "$f" 2>/dev/null)
      [ "${n:-0}" -gt 0 ] || continue
      first=$(grep -m1 -E '^(RUN FAILED|RAISED)' "$f" | tr -d '\r')
      printf '    %-24s %3d RUN FAILED/RAISED line(s), first: %s\n' \
         "$(basename "$f" .matrix)" "$n" "$first"
   done
}
