"""File > Import > ADIF with a big file, and with one that is not ADIF (issue 600).

   bench-adif-big   8,000 contacts whose header ends with <EOH> on a line of other text and whose
                    zone is in CQZ alone. Progress shows while they come in, Windows never calls
                    TR4W "not responding", and every contact has its zone. Then a Cabrillo file:
                    a message says why nothing was imported, and the log is unchanged.
"""

import ctypes
import time

from PIL import ImageGrab
import win32gui

from adif_fixtures import record
from bench_dx_party import seed_call
from bench_parks398 import expect
from fixture_data import contacts, log_state
from prefs_run import PrefsRun, guarded
from session import acknowledge_notice, answer_question, choose_file, notice_text, select_menu

CONTACTS = 8000
BANDS = ("160m", "80m", "40m", "20m", "15m", "10m")
PREFIXES = (("DL", 14), ("JA", 25), ("G", 14), ("LU", 13), ("ZS", 38), ("VK", 30), ("K", 5), ("EA", 14))
PROGRESS = "Importing ADIF"


def big_file(path):
   lines = ["Made for a test\n<ADIF_VER:5>3.1.8 <PROGRAMID:4>test <EOH>\n"]
   for index in range(CONTACTS):
      prefix, zone = PREFIXES[index % len(PREFIXES)]
      call = prefix + str(index % 10) + "".join(chr(65 + index // step % 26) for step in (676, 26, 1))
      lines.append(record({"CALL": call, "BAND": BANDS[index // 3 % len(BANDS)], "MODE": "CW", "QSO_DATE": "20261128",
         "TIME_ON": "%02d%02d" % (index // 400, index // 7 % 60), "RST_SENT": "599", "RST_RCVD": "599",
         "CQZ": "%02d" % zone, "CONTEST_ID": "CQ-WW-CW"}))
   path.write_text("".join(lines), encoding="ascii")
   return path


def steps(run):
   def big():
      database = run.database()
      select_menu(run.main, ("File", "Import", "ADIF"), run.journal)
      began = time.monotonic()
      choose_file(run.app, big_file(run.run / "big.adi"), run.journal)
      seen, hung, pictures, last = 0, 0, 0, None
      while time.monotonic() - began < 90:
         handle = win32gui.FindWindow(None, PROGRESS)
         if handle and win32gui.IsWindowVisible(handle):
            seen += 1
            last = time.monotonic()
            hung += bool(ctypes.windll.user32.IsHungAppWindow(run.main.handle))
            if seen % 8 == 1 and pictures < 12:
               ImageGrab.grab().save(run.output / ("progress-%02d.png" % pictures))
               pictures += 1
         elif last is not None and time.monotonic() - last > 2:
            break
         time.sleep(0.1)
      took = round((last or began) - began, 1)
      rows = contacts(database)
      ImageGrab.grab().save(run.output / "imported.png")
      wrong = [row["callsign"] for row in rows
         if row["rcvd_zone"] != dict(PREFIXES)[next(p for p, _ in PREFIXES if row["callsign"].startswith(p))]]
      facts = {"seconds": took, "progress seen": seen, "hung": hung, "contacts": len(rows), "wrong zone": wrong[:5]}
      run.facts["big"] = facts
      expect(len(rows) == CONTACTS, "Not all came in: " + repr(facts))
      expect(not wrong, "Zones: " + repr(facts))
      expect(seen > 2, "No progress was shown: " + repr(facts))
      expect(hung == 0, "Windows called TR4W not responding: " + repr(facts))
      return facts

   def not_adif():
      path = run.run / "cabrillo.adi"
      path.write_text("START-OF-LOG: 3.0\nCALLSIGN: W1AW\n", encoding="ascii")
      before = log_state(run.database())["qso_count"]
      select_menu(run.main, ("File", "Import", "ADIF"), run.journal)
      choose_file(run.app, path, run.journal)
      answer_question(run.app, "Append imported QSOs to current log", run.journal, answer="Yes")
      time.sleep(1)
      notice = run.app.window(class_name="#32770", visible_only=True)
      text = notice_text(run.app, notice)
      acknowledge_notice(run.app, (text,), run.journal, run.output / "not-adif.png")
      expect("does not look like an ADIF file" in text and "unchanged" in text, "The message: " + repr(text))
      expect(log_state(run.database())["qso_count"] == before, "The log changed")
      return text

   if run.step("start", lambda: run.create_log("CQ Worldwide DX Contest, CW", "NY4I", may_warn=True)):
      run.step("big", big)
      run.step("not-adif", not_adif)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call("NY4I"))
   return guarded(job, lambda: steps(job))
