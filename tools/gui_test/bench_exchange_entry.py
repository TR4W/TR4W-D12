"""Issue 474: an exchange typed in the entry window, for each contest of a data file.

   bench-exchange-entry   For every entry of fixtures/exchange-entry.json: a new log by New
                          Contest, the band and mode, the call and the exchange typed and
                          Enter. The row of the log and the exported QSO: line (for POTA the
                          ADIF record) must hold what the sponsor says, or the exchange must
                          be refused with the stated message and nothing logged.

To add a contest, add an entry to the data file (exchange_data.py says what one holds).
"""

from pathlib import Path

from bench_adif_dx import records
from bench_county import pick_county, tick_in_state
from bench_dx_party import seed_call
from bench_exports import run_export
from bench_mcd_ok import ok_button
from bench_parks398 import choose_pota, expect
from bench_year_sent import select_band_mode
from exchange_data import line_problems, load, record_problems, refusal_problems, row_problems
from fixture_data import contacts
from prefs_run import PrefsRun, guarded

HERE = Path(__file__).resolve().parent   # vm_run copies both files beside this one


def station(entry):
   def change(data):
      seed_call(entry["station"]["MY CALL"])(data)
      data["settings"]["My"] = dict(entry["station_settings"], Call=entry["station"]["MY CALL"])
      data["settings"].update({"Country": {"UpdateCheckOnStartup": False}, "Cw": {"Enable": False}})
   return change


def create(run, entry):
   call = entry["station"]["MY CALL"]
   if entry.get("pota"):
      run.new_contest()
      choose_pota(run, run.app)
      run.journal.perform("click OK", lambda: ok_button(run.startup).click_input())
      run.take_main(may_warn=True)
      return

   def in_state(startup):
      area, county = entry["in_state"]
      tick_in_state(startup, area, run.output)
      pick_county(startup, ok_button(startup), area, county, run.journal)
   run.create_log(entry["contest"], call, entry.get("values", ()), may_warn=True,
      prepare=in_state if "in_state" in entry else None)


def judge(run, entry):
   def action():
      run.start_another()
      run.seed(station(entry))
      create(run, entry)
      select_band_mode(run.main, entry["band"], entry["mode"], run.journal)
      seen = run.offer(entry["worked"], entry["typed"], entry["name"])
      seen["source"] = entry["source"]
      run.facts[entry["name"]] = seen
      rows = contacts(run.database())
      if "refused" in entry:
         problems = refusal_problems(entry, seen) + (["Logged: " + repr(rows)] if rows else [])
      else:
         expect(len(rows) == 1, "Not logged; the window said " + repr(seen["said"]))
         problems = row_problems(entry, rows[0])
         folder = run.output / entry["name"]
         folder.mkdir()
         kind = "adif" if "adif" in entry else "cabrillo"
         text, _ = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, kind, "file",
            entry.get("location"))
         expect(text is not None, "No " + kind + " file")
         seen["file"] = [line for line in text.splitlines() if line.startswith(("QSO:", "<CALL"))]
         problems += record_problems(entry, records(text)[entry["worked"]]) if kind == "adif" else line_problems(entry, text)
      expect(not problems, "; ".join(problems))
      return seen.get("file") or seen["said"]
   return action


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)

   def steps():
      for entry in load(HERE / "exchange-entry.json", HERE / "cases.json"):
         job.step(entry["name"], judge(job, entry))
   return guarded(job, steps)
