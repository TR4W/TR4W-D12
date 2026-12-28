#!/bin/sh
#
# check-corpus-stages.sh <stage table>
#
# The verdict on build-unix.sh's corpus and roundtrip stages (issue 489), from
# the table it writes. One definition for the Linux, Pi and macOS jobs.
#
# FAILS unless both stages are PASS. Their adifmt rows: PASS is good; SKIP
# (adifmt not installed) is a warning, or a failure once TR4W_FETCH_ADIFMT=1
# says it is meant to run. No table and no row both fail.

set -u

results="${1:?usage: check-corpus-stages.sh <stage table>}"
if [ ! -f "$results" ]; then
   echo "::error::the build step left no stage table at $results, so the corpus verdict is unknown."
   exit 1
fi

status_of() {
   awk -F '\t' -v s="$1" '$2 == s { print $1; exit }' "$results"
}

bad=0
for stage in corpus roundtrip; do
   status=$(status_of "$stage")
   awk -F '\t' -v s="$stage" '$2 == s { print "  " $1 "  " $2 "  " $3 }' "$results"
   if [ "$status" != PASS ]; then
      echo "::error::the '$stage' stage did not pass (stage row: ${status:-none}). See the build step's output."
      bad=1
      continue
   fi
   status=$(status_of "adifmt ($stage)")
   case "$status" in
      PASS)
         echo "  PASS  adifmt ($stage)" ;;
      SKIP)
         if [ "${TR4W_FETCH_ADIFMT:-}" = 1 ]; then
            echo "::error::adifmt ($stage) did not run although TR4W_FETCH_ADIFMT=1."
            bad=1
         else
            echo "::warning::adifmt ($stage) not run: adifmt is not installed. The ADIF was not validated by the deciding validator."
         fi ;;
      *)
         echo "::error::adifmt ($stage) has no verdict (stage row: ${status:-none})."
         bad=1 ;;
   esac
done
exit "$bad"
