"""Issue 512: POTA parks belong to the log, not to the station.

   bench-park-owner   settings as 5.1.25 saved them, with a station park.
                      Winter Field Day: a contact's ADIF has no park of ours.
                      A POTA log whose park is changed in This contest's values:
                      the next contact has the new park, the older one keeps its
                      own, after a restart too. And a POTA log as 5.1.25 left it,
                      whose parks came from Preferences alone: what TR4W does when
                      it opens it, and what its contacts export.

The 5.1.25 log is made here: 5.1.25 is not on the machine. That version wrote the
station's park into the log as a row MY PARK with source 'station', and each contact
had recorded it; both are made so in the closed log. Needs the guest's park list.
"""

from contextlib import closing
import re
import shutil
import sqlite3
import time

from PIL import ImageGrab

from bench_exports import run_export
from bench_mcd_ok import ok_button
from bench_park_checks import activator, press_ok
from bench_parks398 import PARK_CSV, TWO_PARKS, expect
from bench_specialcalls import type_keys
from bench_log_parks import HEADER, ROW, ROWS, SENDS_X
from fixture_data import contacts
from prefs_run import PrefsRun, guarded
from pywinauto import mouse
from qso_entry import log_without_cw
from search_box import plain_edits
from session import capture, select_menu

OURS = ("MY_SIG", "MY_SIG_INFO", "MY_POTA_REF")
ONE_PARK = "US-3432"


def seed_old_park(data):
   data["settings"]["My"].update({"Call": "W1AW", "Park": TWO_PARKS})


def steps(run):
   def config_source():
      with closing(sqlite3.connect(run.database().resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         return connection.execute("SELECT value, source FROM config WHERE command = 'MY PARK'").fetchall()

   def export(name):
      """{call: {our park tags}} of the ADIF the File menu writes."""
      folder = run.output / name
      folder.mkdir(exist_ok=True)
      text, _ = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, "adif", name)
      expect(text is not None, "No ADIF")
      records = {}
      for record in re.split(r"<EOR>", text.split("<EOH>")[-1] if "<EOH>" in text else text, flags=re.I):
         call = re.search(r"<CALL:\d+>([^<\s]*)", record, re.I)
         if call:
            records[call.group(1)] = {tag: match.group(1).strip() for tag in OURS
               for match in [re.search("<" + tag + r":\d+[^>]*>([^<]*)", record, re.I)] if match}
      return records

   def log(call, exchange):
      log_without_cw(run.main, call, exchange, run.journal)
      time.sleep(1.0)
      return {row["callsign"]: row["my_park"] for row in contacts(run.database())}

   def field_day():
      run.start_another()
      seen = {"title": run.create_log("Winter Field Day", "W1AW", ("2H", "CT"), may_warn=True)}
      seen["log"] = [line for line in run.log.read_text(encoding="utf-8", errors="replace").splitlines() if "MY PARK" in line]
      seen["recorded"] = log("NY4I", "3H WCF")
      seen["exported"] = export("wfd")
      expect(seen["exported"] == {"NY4I": {}}, "The ADIF names a park of ours: " + repr(seen["exported"]))
      expect(not seen["recorded"]["NY4I"], "The contact recorded " + repr(seen["recorded"]))
      expect(any("is ignored" in line for line in seen["log"]), "tr4w.log does not say that the park is ignored")
      return seen

   def change_park(new):
      select_menu(run.main, ("Tools", "This Contest's Values"), run.journal)
      spec = run.app.window(title="This contest's values", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      form = run.app.window(handle=spec.handle)
      time.sleep(0.4)
      grid = max((c for c in form.descendants(class_name="Window") if c.is_visible() and c.rectangle().height() > 100
         and 300 < c.rectangle().width() < form.rectangle().width() - 20), key=lambda c: c.rectangle().width()).rectangle()
      y = grid.top + HEADER + ROW * ROWS.index("Park") + ROW // 2 + 2
      mouse.click(coords=(grid.left + SENDS_X, y))
      type_keys("{F2}")
      time.sleep(0.3)
      edit, = [e for e in plain_edits(form) if abs(e.rectangle().mid_point().y - y) < 12]
      was = edit.window_text()
      run.type_over(edit, new)
      ImageGrab.grab().save(run.output / "park-changed.png")
      said, closed = press_ok(run, form)
      expect(closed, "This contest's values stayed open: " + repr(said))
      return {"was": was, "said": said}

   def pota_changed():
      run.start_another()
      activator(run, TWO_PARKS, "changed")
      run.journal.perform("click OK", lambda: ok_button(run.startup).click_input())
      run.take_main()
      seen = {"first": log("NY4I", "599 US-0001"), "dialog": change_park(ONE_PARK)}
      seen["second"] = log("NY4I/4", "599 US-0002")
      run.close()
      run.open_log()
      seen["stored"] = config_source()
      seen["third"] = log("NY4I/5", "599 US-0003")
      seen["exported"] = export("changed")
      expect(seen["third"] == {"NY4I": TWO_PARKS, "NY4I/4": ONE_PARK, "NY4I/5": ONE_PARK}, "Recorded: " + repr(seen["third"]))
      expect(seen["stored"] == [(ONE_PARK, "contest")], "The log's park is " + repr(seen["stored"]))
      expect({call: tags.get("MY_POTA_REF") for call, tags in seen["exported"].items()} == seen["third"],
         "Exported: " + repr(seen["exported"]))
      return seen

   def pota_from_5125():
      run.start_another()
      activator(run, TWO_PARKS, "old")
      run.journal.perform("click OK", lambda: ok_button(run.startup).click_input())
      run.take_main()
      seen = {"old": log("NY4I", "599 US-0001")}
      run.close()
      run.seed(seed_old_park)
      with closing(sqlite3.connect(run.database())) as connection:
         changed = connection.execute("UPDATE config SET source = 'station' WHERE command = 'MY PARK'").rowcount
         connection.commit()
      if changed != 1:
         raise RuntimeError("The log has no one row MY PARK")
      run.take_log_line_count()
      title = run.open_log(may_warn=True)
      seen.update({"title": title, "warned": run.readiness, "stored": config_source(),
         "log": [line for line in run.new_log_lines() if re.search("park", line, re.I)][:12]})
      capture(run.main, run.output / "opened-5125.png")
      seen["new"] = log("NY4I/4", "599 US-0002")
      seen["exported"] = export("from-5125")
      run.facts["from_5125"] = seen
      expect(seen["new"]["NY4I"] == TWO_PARKS and seen["exported"]["NY4I"].get("MY_POTA_REF") == TWO_PARKS,
         "The old contact lost its parks: " + repr(seen["exported"]))
      # MY_SIG alone is written for every contact of a POTA log.
      parks = [seen["exported"]["NY4I/4"].get(tag) for tag in ("MY_SIG_INFO", "MY_POTA_REF")]
      expect(not seen["new"]["NY4I/4"] and parks == [None, None], "The new contact has " + repr(seen["exported"]))
      return seen

   run.step("winter-field-day", field_day)
   run.step("pota-park-changed", pota_changed)
   run.step("pota-log-of-5125", pota_from_5125)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_old_park)
   shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
   return guarded(job, lambda: steps(job))
