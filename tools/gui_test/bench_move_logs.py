"""File > Move Older Logs and the exports folder (issue 499), on the seed's CW Open log.

The seed log is opened from the run folder itself, which is where every log was
before the databases folder, so it is the "this log is open" case too.
"""

from contextlib import closing
import json
import sqlite3
import time

from contest_logs import export_of
from fixture_data import contact_digest
from session import acknowledge_notice, capture, select_menu

MOVABLE = "OLDER LOG.db"
TAKEN = "TAKEN LOG.db"


def copy_log(source, target):
   target.parent.mkdir(exist_ok=True)
   with closing(sqlite3.connect(source.resolve().as_uri() + "?mode=ro", uri=True)) as old:
      with closing(sqlite3.connect(target)) as new:
         old.backup(new)


def open_window(app, main, journal):
   select_menu(main, ("File", "Move Older Logs"), journal)
   window = app.window(title="Move older contest logs", visible_only=True)
   window.wait("visible enabled", timeout=10)
   text = window.child_window(class_name="Edit").window_text()
   return window, text


def check(app, main, root, run_name, output, journal):
   run = root / "runs" / run_name
   opened = list(run.glob("CWOPEN*.db"))[0]
   digest = contact_digest(opened)
   copy_log(opened, run / MOVABLE)
   copy_log(opened, run / TAKEN)
   copy_log(opened, run / "databases" / TAKEN)
   # Do NOT read the run-folder copies here: a read-only SQLite reader leaves a
   # -wal beside the log, and TR4W then rightly calls that log in use.

   window, text = open_window(app, main, journal)
   capture(window, output / "move-logs.png")
   for wanted in (MOVABLE, TAKEN + ": a log of that name", opened.name + ": this log is open"):
      if wanted not in text:
         raise AssertionError("The list lacks %r: %r" % (wanted, text))
   if text.index(MOVABLE) > text.index("Not moved"):
      raise AssertionError("The movable log is listed as not moved: " + repr(text))
   journal.perform("Cancel", lambda: window.child_window(title="Cancel").click_input())
   window.wait_not("visible", timeout=10)
   time.sleep(0.5)
   if not (run / MOVABLE).is_file() or (run / "databases" / MOVABLE).exists():
      raise AssertionError("Cancel moved a log")

   window, text = open_window(app, main, journal)
   journal.perform("Move", lambda: window.child_window(title_re="&?Move", class_name="Button").click_input())
   notice = acknowledge_notice(app, ("moved: 1.", "error: 0."), journal, output / "moved-notice.png")
   if (run / MOVABLE).exists() or contact_digest(run / "databases" / MOVABLE) != digest:
      raise AssertionError("The log did not move with its contacts")
   if not (run / TAKEN).is_file() or contact_digest(run / "databases" / TAKEN) != digest:
      raise AssertionError("A log whose name is taken was touched")
   if contact_digest(opened) != digest:
      raise AssertionError("The open log was touched")

   # run_export wants one log in the run: remove the copies this case made.
   for path in (list(run.glob("TAKEN LOG.db*")) + list((run / "databases").glob("*LOG.db*"))):
      path.unlink()
   from bench_exports import run_export
   exported, outcome = run_export(app, main, root, run_name, output, journal, "adif", "moved")
   if exported is None or not export_of(run, opened, ".adi").is_file():
      raise AssertionError("The ADIF export is not in the exports folder")
   if opened.with_suffix(".adi").exists():
      raise AssertionError("An export was also written beside the log")
   (output / "move-logs.json").write_text(json.dumps({"list": text, "notice": notice}, indent=3), encoding="utf-8")
   return {"passed": True, "note": "One log moved; the open log and the taken name were refused; export in exports"}
