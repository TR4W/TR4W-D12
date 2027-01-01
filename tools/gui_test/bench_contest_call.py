"""A contest worked under another callsign than the station's (issue 344).

   bench-contest-call   the station is NY4I; New Contest's Callsign box says W1AW. What is
                        logged and exported is W1AW, and the station stays NY4I in the
                        settings file, also after the save at exit.
"""

from bench_adif_dx import AdifRun, send_florida
from bench_dx_party import seed_call
from bench_parks398 import expect
from bench_year_sent import select_band_mode
from prefs_run import guarded

STATION = "NY4I"
CONTEST_CALL = "W1AW"


def steps(run):
   def start():
      title = run.create_log("ARRL RTTY Roundup", CONTEST_CALL,
         prepare=lambda startup: send_florida(startup, run.journal), may_warn=True)
      expect(CONTEST_CALL in title, "The title is " + title)
      select_band_mode(run.main, "20", "DIGI", run.journal)
      return title

   def station():
      kept = {key: run.stored("My", key) for key in ("Call", "MainCallsign")}
      expect(set(kept.values()) == {STATION}, "The settings file says " + repr(kept))
      return kept

   def contact():
      seen = run.offer("K6XX", "599 CA")
      expect(seen["logged"], "K6XX was not logged: " + repr(seen["said"]))
      return {key: value for key, value in seen["logged"].items() if key.startswith("my_") or key == "operator"}

   def adif():
      _, found = run.export("contest-call")
      said = {tag: found["K6XX"].get(tag) for tag in ("STATION_CALLSIGN", "OPERATOR", "OWNER_CALLSIGN")}
      # STATION_CALLSIGN is written only where the operator is another call.
      expect(CONTEST_CALL == (said["STATION_CALLSIGN"] or said["OPERATOR"]) and STATION not in said.values(), "ADIF says " + repr(said))
      return said

   def after_exit():
      """The save at exit writes the station's call too."""
      run.close_if_running()
      return station()

   if run.step("start", start):
      run.step("station-kept", station)
      run.step("contact", contact)
      run.step("adif", adif)
      run.step("kept-after-exit", after_exit)


def run(root, run_name, output, journal, phase):
   job = AdifRun(root, run_name, output, journal)
   job.seed(seed_call(STATION))
   return guarded(job, lambda: steps(job))
