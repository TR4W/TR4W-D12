"""Issue 35: the RSGB RoLo, whose exchange is the locator received in the contact before.

   bench-rolo   a new RoLo CW log, then a new RoLo SSB log. Four contacts in each, with a
                four-character locator between them that must be refused. What the
                main window and the CW character "(" send, what the log holds, and
                every QSO: line of the Cabrillo file, word for word:

                QSO: 3500 CW 2016-10-16 1905 W1AW 599 IO92AL K1AAB 599 IO82LM

                (docs/ContestRules/RSGB-RoLo). The first contact sends MY GRID, each
                later one the locator that the line above received.

A NEW SSB LOG STARTS IN CW without a radio, as in most SSB contests (seen 2026-12-30), and a
contact logged in CW there is an X-QSO. So the case selects SSB, as an operator must.

No radio, so the frequency of a contact is its band's. What is keyed is read from
tr4w.log at trace level; nobody has heard it.
"""

from datetime import datetime, timezone
import re

from bench_dx_party import seed_call
from bench_enter import ADDED
from bench_exports import run_export
from bench_parks398 import expect
from bench_year_sent import band_mode, select_band_mode
from fixture_data import contacts
from prefs_run import PrefsRun, guarded

HOME, GRID = "W1AW", "IO91IB"
# Call, the report received, the locator received.
CONTACTS = (("G0XZZ", "579", "IO92AL"), ("G3XZZ", "599", "IO82LM"), ("GW3XZZ", "559", "IO91YZ"), ("M0XZZ", "599", "JO01KV"))
RUNNINGS = (("RSGB RoLo CW", "cw", "CW", "599"), ("RSGB RoLo SSB", "ssb", "PH", "59"))


def date_and_time(row):
   """[2026-12-30, 0655] of a stored contact, however qso_at holds it."""
   stored = row["qso_at"]
   if isinstance(stored, (int, float)):
      return datetime.fromtimestamp(stored, timezone.utc).strftime("%Y-%m-%d %H%M").split()
   found = re.match(r"(\d{4}-\d\d-\d\d).(\d\d):?(\d\d)", stored)
   if not found:
      raise RuntimeError("qso_at is " + repr(stored))
   return [found.group(1), found.group(2) + found.group(3)]


def running(run, contest, part, mode, report):
   entries = [(call, received if mode == "CW" else received[:2], locator) for call, received, locator in CONTACTS]
   passed_on = [GRID] + [locator for _, _, locator in entries]
   seen = {}
   run.facts[part] = seen

   def create():
      run.start_another()
      seen["title"] = run.create_log(contest, HOME, (GRID,), may_warn=True)
      seen["readiness"] = run.readiness
      seen["starts_in"] = band_mode(run.main)
      seen["works_in"] = select_band_mode(run.main, "80", "CW" if mode == "CW" else "SSB", run.journal)
      seen["sends"] = [run.sent_exchange()]
      expect(not run.readiness, "At the start TR4W said " + repr(run.readiness))

   def entered():
      seen["keyed"] = []
      for index, (call, received, locator) in enumerate(entries):
         run.take_log_line_count()
         offered = run.offer(call, received + " " + locator, part + "-" + call)
         expect(offered["logged"], call + " was not logged: " + repr(offered))
         seen["keyed"].append("".join(match.group(1) for match in map(ADDED.search, run.new_log_lines()) if match))
         seen["sends"].append(run.sent_exchange())
         if index == 1:
            short = run.offer("G4XZZ", received + " IO91", part + "-refused")
            seen["refused"] = short
            expect(short["logged"] is None, "A locator of four characters was logged: " + repr(short))
      wrong = [(sent, locator) for sent, locator in zip(seen["sends"], passed_on) if locator not in sent.split()]
      expect(not wrong, "The main window sends, wanted: " + repr(wrong))
      if mode == "CW":
         wrong = [(sent, locator) for sent, locator in zip(seen["keyed"], passed_on) if "5NN " + locator not in sent]
         expect(not wrong, "Keyed, wanted: " + repr(wrong))
      return seen["sends"]

   def stored():
      rows = contacts(run.database())
      seen["rows"] = [{key: value for key, value in row.items() if value not in (None, "", 0)} for row in rows]
      held = [(row["callsign"], str(row["rst_received"]), row["rcvd_qth"], row["exchange_sent"]) for row in rows]
      wanted = [(call, received, locator, report + " " + sent) for (call, received, locator), sent in zip(entries, passed_on)]
      expect(held == wanted, "The log holds " + repr(held) + ", wanted " + repr(wanted))
      return held

   def cabrillo():
      folder = run.output / (part + "-cabrillo")
      folder.mkdir(exist_ok=True)
      text, _ = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, "cabrillo", part)
      seen["head"] = [line for line in text.splitlines() if not line.startswith("QSO:")]
      lines = [line.split() for line in text.splitlines() if line.startswith("QSO:")]
      seen["lines"] = [" ".join(line) for line in lines]
      rows = contacts(run.database())
      wanted = [["QSO:", "3500", mode, *date_and_time(row), HOME, report, sent, call, received, locator]
         for row, (call, received, locator), sent in zip(rows, entries, passed_on)]
      expect(lines == wanted, "The QSO: lines are " + repr(seen["lines"]) + ", wanted " + repr([" ".join(line) for line in wanted]))
      expect("CONTEST: RSGB-ROLO" in seen["head"], "No CONTEST: RSGB-ROLO in " + repr(seen["head"]))
      return seen["lines"]

   if run.step(part + "-create", create):
      run.step(part + "-entered", entered)
      run.step(part + "-stored", stored)
      run.step(part + "-cabrillo", cabrillo)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   job.seed(lambda data: data["settings"].update({"Country": {"UpdateCheckOnStartup": False}}))
   return guarded(job, lambda: [running(job, *one) for one in RUNNINGS])
