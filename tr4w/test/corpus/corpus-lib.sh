#!/usr/bin/env bash
# corpus-lib.sh -- shared path/manifest helpers for the golden-master corpus.
#
# Sourced by export-d12-corpus.sh and pull-d12-candidates.sh so the two agree on
# WHERE a set's working directory is.  They previously each hardcoded the same
# out-of-tree default and had already drifted apart in spelling
# (/c/tr4w-d12/D7-LogFilesForTesting vs /c/TR4W-D12/D7-LOGFILESFORTESTING).
#
# ---------------------------------------------------------------------------
# WHAT THE CORPUS ASSERTS, AND WHAT ITS INPUT IS
# ---------------------------------------------------------------------------
# A GIVEN LOG PRODUCES THE EXPECTED ADIF AND CABRILLO.  The input is the
# tracked log.db beside each manifest.json -- a TR4W SQLite contest log, which
# is what a contest IS in this program.  The expected output is the frozen
# ref.adi / ref.cbr, still D7-produced and NEVER regenerated: that is the half
# of the oracle that is not our own output.
#
# THE D7 INPUT FORMATS WERE RETIRED BY DECISION, 2026-09-24.  Every set used to
# track a log.trw and a log.cfg, and the run began by importing the binary log.
# NY4I:
#
#     "I don't dispute its value to validating our processing today is
#      functionally the same as D7.  My point was we are so far past validating
#      that fact, that we do not need that step anymore.  Instead, the corpus
#      can adopt the testing methodology of comparing a given .db file produces
#      an expected ADIF and Cabrillo file."
#
# and, on the coverage that move gives up:
#
#     "Yes I agree it's remnant allow us to validate .Trw conversion but that
#      becomes a unit test and not the corpus."
#
# So binary-log import is covered by uTestLogBinaryFile / uTestLogImport /
# uTestLogRepository, over the six D7 logs kept as unit fixtures in
# tr4w/test/fixtures/binarylog.  DO NOT put .trw files back here.
#
# log.cfg IS STILL TRACKED and is NOT an input to this oracle.  It is the
# contest definition, and test-adif-roundtrip.sh needs it to create a FRESH
# empty contest of the right type before importing ref.adi.
#
# The export is DESTRUCTIVE -- it deletes the prior .adi and the Cabrillo .log
# from the directory it runs in, and it writes to the log it opens -- so the
# fixture is COPIED into a scratch directory and the tracked file is never the
# one under test.
CORPUS_WORK="${CORPUS_WORK:-build-out/corpus-work}"

# tr4w_refuse_if_running -- a headless run writes tr4w.log in tr4w/target.
# Found beside this file, because its callers source it from three different
# working directories.
. "$(dirname "${BASH_SOURCE[0]}")/../tr4w-not-running.sh"

# ---- the interpreter, resolved once: it must RUN, not merely be found on
# PATH (a Windows store stub for python3 is found and does nothing).  macOS
# ships python3 and essentially never bare python; Windows is normally the
# reverse, so both are tried rather than assuming either -- the same idiom
# validate-adif-outputs.sh resolves PY with, so every corpus script agrees on
# which interpreter answers "python" here (2026-12-18, issue 489).
CORPUS_PY=""
for _corpus_py_cand in python python3; do
   if command -v "$_corpus_py_cand" >/dev/null 2>&1 &&
      "$_corpus_py_cand" -c 'import sys; sys.exit(0)' >/dev/null 2>&1; then
      CORPUS_PY="$_corpus_py_cand"
      break
   fi
done
unset _corpus_py_cand

# corpus_native_path <existing path>
# The path as the app wants it. Windows: the DOS 8.3 short path, which has no
# spaces, so Git Bash cannot split a contest folder name. Elsewhere: as it is.
corpus_native_path(){
   if command -v cygpath >/dev/null 2>&1; then
      cygpath -d "$1"
   else
      printf '%s\n' "$1"
   fi
}

# corpus_run_with_timeout <seconds> <command...>
# A stray dialog must not hang a run. macOS has no timeout; its perl has alarm
# (the command dies of SIGALRM, exit 142). "exit 127" because perl would
# otherwise exit 0 when the command cannot be started.
corpus_run_with_timeout(){
   local secs="$1"; shift
   if command -v timeout >/dev/null 2>&1; then
      timeout "$secs" "$@"
   elif command -v gtimeout >/dev/null 2>&1; then
      gtimeout "$secs" "$@"
   elif command -v perl >/dev/null 2>&1; then
      perl -e 'alarm shift; exec @ARGV; exit 127' "$secs" "$@"
   else
      echo "corpus: WARNING -- no timeout, gtimeout or perl; running with no time bound." >&2
      "$@"
   fi
}

# corpus_manifest_get <manifest.json> <dotted.key>
corpus_manifest_get(){
   "${CORPUS_PY:?corpus-lib.sh: no working python on PATH (tried python, python3)}" -c 'import json,sys
d=json.load(open(sys.argv[1]))
for k in sys.argv[2].split("."): d=d[k]
print(d)' "$1" "$2"
}

# corpus_set_dir <slug>
# The directory the app is pointed at for this set.  ALWAYS absolute: the
# exporter builds the exe's argument inside a subshell that has already cd'd to
# tr4w/target, so a path relative to the repo root would resolve against the
# wrong directory (and cygpath cannot shorten a relative path at all).
#
# D12_ROOT IS GONE, 2026-09-24.  It short-circuited staging so the corpus could
# export from a raw D7 log directory instead.  That directory holds a .CFG and a
# .TRW and no .db, so with the fixture now a database it could only ever have
# reported MISS -- a path that cannot work is worse than no path.  Creating a
# NEW set from real contest files is import-set.sh's job and always was.
corpus_set_dir(){
   case "$CORPUS_WORK" in
      /*) ;;
      *) CORPUS_WORK="$PWD/$CORPUS_WORK" ;;
   esac
   # Staged dirs are named by SLUG, which by construction has no spaces.
   printf '%s/%s\n' "$CORPUS_WORK" "$1"
}

# corpus_stage_set <manifest.json> <slug> <dest-dir>
# Copy the tracked log.db in under the contest's ORIGINAL stem -- TR4W derives
# every other name from the stem of the file it is given, so staging it as
# "<CONTEST>.db" keeps the exported .ADI named the way the reference was.
corpus_stage_set(){
   local m="$1" slug="$2" dest="$3" here_dir ocfg stem
   here_dir=$(dirname "$m")
   ocfg=$(corpus_manifest_get "$m" orig.cfg)
   stem="${ocfg%.*}"
   [ -f "$here_dir/log.db" ] || {
      echo "ERROR: $slug is missing its tracked log.db" >&2; return 1; }
   rm -rf "$dest"
   mkdir -p "$dest" || return 1
   cp "$here_dir/log.db" "$dest/$stem.db" || return 1
   # A stale write-ahead log beside a copied database would be replayed into it.
   # There should never be one -- the generator checkpoints -- so remove any
   # that appears rather than carrying it into the run.
   rm -f "$dest/$stem.db-wal" "$dest/$stem.db-shm"
   return 0
}

# corpus_norm_artifact <file>
# Print an exported .ADI or Cabrillo with the two fields that are REGENERATED
# ON EVERY RUN BY DESIGN reduced to placeholders: the creation timestamp, and
# APP_TR4W_ID -- the per-QSO UUIDv7, minted at import, so the same contact gets
# a different id every time a log is rebuilt.
#
# NOTHING ELSE IS NORMALISED, and that is the whole point: every other byte has
# to match exactly.
#
# ...EXCEPT THE PROGRAM VERSION, added 2026-10-16. It is in three header lines
# (ADIF "Created by TR4W version ...", <PROGRAMVERSION:n>, Cabrillo CREATED-BY)
# and changes on every release bump -- NY4I bumps it every ten answered
# questions -- so without this every bump turned all 13 sets red and forced a
# re-freeze of 26 files that changed nothing but that string. A re-freeze for
# no reason is exactly the noise a real scoring change would hide in. Only
# those three header fields are touched; no QSO line is.
#
# AND THE DECLARED ADIF VERSION, 2026-10-23: <ADIF_VER> is the spec TR4W
# declares (3.1.6; it said 3.1.0, which was untrue once MY_ARRL_SECT, a 3.1.3
# field, was written). It moves when the program adopts a newer spec, so it is
# masked like the version above. golden_diff.py masks it for the D7 refs.
#
# IT LIVES HERE BECAUSE TWO SCRIPTS NEED IT AND A SECOND COPY WOULD DRIFT.
# freeze-rescore-baseline.sh writes the frozen bytes through it and
# test-contest-factory.sh compares fresh output through it, so if the two ever
# disagreed about what is volatile, every set would report a difference that is
# not one -- on the only gate that watches scoring.
corpus_norm_artifact(){
   sed -E 's/(Created by TR4W version ).* on .*/\1VERSION on TIME/;
           s/<PROGRAMVERSION:[0-9]+>TR4W v\.[^ <\r]*/<PROGRAMVERSION>TR4W v.VERSION/;
           s/^(CREATED-BY: TR4W v\.)[^ \r]*/\1VERSION/;
           s/(<CREATED_TIMESTAMP:15>).*/\1TIME/;
           s/<ADIF_VER:[0-9]+>[^\r]*/<ADIF_VER>VERSION/;
           s/<APP_TR4W_ID:32>[0-9a-f]*/<APP_TR4W_ID:32>ID/g' "$1" 2>/dev/null
}

# corpus_fixture_exchange_ids <log.db>
# How many QSO rows of a fixture log carry an exchange id (an ERROR: line when
# the file cannot be read -- which is not "0", so nothing is relaxed by it).
#
# corpus_drop_app_id
# stdin to stdout with every APP_TR4W_ID field deleted, value and separating
# space with it -- the same shape test-adif-roundtrip.sh's strip_tags uses.
#
# WHY BOTH EXIST (2026-10-14, NY4I's ruling on open question F6): a rescore no
# longer MINTS an exchange id for a QSO that has none.  Six fixtures carry no id
# at all, and their frozen rescored.adi still holds an <APP_TR4W_ID:32>ID
# placeholder on every record -- 1,772 of them -- because the legacy rescore
# minted one.  That placeholder records the very behaviour the ruling removed,
# not anything about scoring.  So test-contest-factory.sh sets the field aside
# on BOTH sides, and ONLY for a fixture whose log holds no id: where a log does
# carry ids, whether they survive the rescore is still compared exactly.  The
# same rule test-adif-roundtrip.sh already applies to a minted identity: it is
# ignored only where the reference has none to compare.  The frozen files are
# NOT regenerated.
corpus_fixture_exchange_ids(){
   "${CORPUS_PY:?corpus-lib.sh: no working python on PATH (tried python, python3)}" - "$1" <<'PY'
import sqlite3, sys
try:
   c = sqlite3.connect('file:' + sys.argv[1].replace('\\', '/') + '?mode=ro', uri=True)
   print(c.execute("SELECT COUNT(*) FROM qso WHERE exchange_id IS NOT NULL "
                   "AND exchange_id <> ''").fetchone()[0])
except Exception as e:
   print('ERROR:%s' % e)
PY
}

corpus_drop_app_id(){
   sed -E 's/<APP_TR4W_ID:[0-9]*>[^<]*//Ig'
}

# ---------------------------------------------------------------------------
# THE CABRILLO IS NAMED AFTER THE LOG, SO A RUN'S OWN NAME FINDS IT (2026-10-26).
# ---------------------------------------------------------------------------
# TR4W writes <log name>.adi, <log name>.log and <log name>.db side by side
# (postunit.pas, uLogDatabase.LogExportFileName) for a log outside its own
# contest folder. The scripts that run the app in tr4w/target give each run a
# private log name ($WORK) in a folder of its own, so its Cabrillo is
# "$WORK.log" and nothing else -- no snapshot of the folder's .LOG files and no
# "the new one" guess. Until 2026-10-26 the Cabrillo was <MYCALL>.LOG, so those
# scripts had to diff the folder before and after, and a stray NY4I.LOG there
# could be mistaken for the run's output.
#
# corpus_use_work_folder  puts $WORK in build-out/headless-work. A log in
#                         tr4w/target itself is in TR4W's contest folder, and
#                         since 2026-12-21 (#499) its exports go to
#                         target/exports, not beside it: five scripts then
#                         reported "the export wrote no ADIF". Call it in
#                         tr4w/target, before corpus_cleanup_on_exit.
# corpus_cleanup_on_exit  removes what a run created -- "$WORK".*, "$WORK"-* and
#                         "$EXE" -- however the script ends, an interrupt
#                         included. An interrupted run left NY4I.LOG behind
#                         before this. It names only the run's private stem,
#                         which every script already clears at its start, so
#                         it cannot touch a file that existed before the run.
#                         Call it once WORK and EXE are set, in the folder the
#                         run uses.
corpus_use_work_folder(){
   mkdir -p ../../build-out/headless-work || exit 1
   WORK="../../build-out/headless-work/${WORK:?}"
}
corpus_cleanup_on_exit(){
   trap 'rm -f "${WORK:?}".* "${WORK:?}"-* ${EXE:+"$EXE"}' EXIT
   trap 'exit 130' INT
   trap 'exit 143' TERM
}

# corpus_settings_win
# The corpus's OWN settings fixture as a short Windows path, for --settings.
#
# A SCRIPT THAT RUNS THE APP WITHOUT --settings READS THE DEVELOPER'S
# tr4w.json, so the result depends on whoever ran it.  Found 2026-11-04:
# test-contest-factory.sh went red on every set because NY4I had changed his
# own grid to six characters (GRID-LOCATOR: EL88pa against the frozen EL88).
# NY4I: "that is not optimal to let my changing state mess up a test."
# export-d12-corpus.sh has always passed the fixture; this is the same one,
# for the scripts that rescore.
#
# ONLY ITS `settings` SECTION IS READ under /EXPORT and /RESCORE (the legacy
# `commands` bucket is not imported), and settings.My holds Grid alone -- see
# README.md "The settings fixture" for why State, Zone and Name stay out.
corpus_settings_win(){
   local f
   f="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/settings/tr4w.json"
   corpus_native_path "$f"
}

# corpus_fixture_guard_start / corpus_fixture_guard_check
# THE FIXTURE IS READ BY THE APP AND MUST COME BACK BYTE-IDENTICAL.
#
# Found 2026-11-05: the external-logger merge made a headless /EXPORT save the
# settings file, and the TRACKED fixture was rewritten in 1406 lines by every
# corpus run. Nothing failed, so it would have been committed by accident, or
# worse, the next run would have read the rewritten file. A run that changes
# its own input is not the same oracle the second time.
#
# A checksum before and after rather than `git diff`: it names the run that
# did it, and it does not fail on an edit the developer has not yet committed.
# Start is called before the first app run; check after the last, and it
# FAILS (returns 1) naming the file. It does not restore the file.
corpus_fixture_guard_start(){
   CORPUS_FIXTURE_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/settings/tr4w.json"
   CORPUS_FIXTURE_SUM_BEFORE=$(sha256sum "$CORPUS_FIXTURE_FILE" | cut -d' ' -f1)
   corpus_clear_upgrade_backups
}

# corpus_clear_upgrade_backups
# EVERY CORPUS LOG IS AN OLDER SCHEMA, AND THE APP BACKS ONE UP BEFORE IT
# UPGRADES IT (NY4I, 2026-11-19) -- headless runs included, deliberately: the
# backup is not skipped to keep a run tidy. --settings puts the backup folder
# beside the fixture, settings/backup/, which is ignored by git; a taken name
# gets a number rather than being overwritten, so without this every run would
# add a backup per set. Cleared at the start of a run, so the folder holds
# exactly the backups the latest run took. It is the RUN'S OUTPUT, never a
# fixture: nothing else lives there.
corpus_clear_upgrade_backups(){
   local dir
   dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/settings/backup"
   rm -rf "$dir"
}
corpus_fixture_guard_check(){
   local after
   after=$(sha256sum "$CORPUS_FIXTURE_FILE" 2>/dev/null | cut -d' ' -f1)
   if [ -z "$CORPUS_FIXTURE_SUM_BEFORE" ] || [ "$after" != "$CORPUS_FIXTURE_SUM_BEFORE" ]; then
      echo
      echo "=== FIXTURE DIRTIED: the run changed $CORPUS_FIXTURE_FILE ==="
      echo "    The app was started with --settings on this file and must only"
      echo "    READ it. Something saved settings in a headless run (look for"
      echo "    SaveConfig / a store save not guarded by tSilentExport)."
      echo "    Restore it with: git checkout -- tr4w/test/corpus/settings/"
      return 1
   fi
   return 0
}
