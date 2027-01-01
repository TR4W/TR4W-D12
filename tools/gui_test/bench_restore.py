"""New Contest > Restore... puts a log back from a backup (issue 242).

   bench-restore   A log of three QSOs and two backups of it: an automatic one of two QSOs and a
                   damaged one. The window lists both and has the good one chosen; a file of another
                   callsign, picked with Browse, is refused. The restore opens the log with the
                   backup's two QSOs, keeps the log it replaced, and renames the automatic backup.
"""

from contextlib import closing
import shutil
import sqlite3
import time

from PIL import ImageGrab
import win32gui

from bench_dx_party import seed_call
from bench_parks398 import expect
from contest_logs import logs_in
from fixture_data import contacts
from input_ui import dismiss, new_windows, owned_windows, window_body
from prefs_run import PrefsRun, guarded
from session import capture

CONTEST = "CWOps CW Open"
TITLE = "Restore a contest log from a backup"


def steps(run):
   kept = {}

   def worked(call, sent):
      seen = run.offer(call, sent)
      expect(seen["logged"] is not None, call + " was not logged: " + repr(seen["said"]))

   def make_logs():
      run.create_log(CONTEST, "NY4I", ("TOM",), may_warn=True)
      worked("K1AR", "1 TOM")
      worked("K3LR", "2 TIM")
      run.close()
      log = run.database()
      kept["log"] = log
      kept["folder"] = backups = run.run / "backup"
      backups.mkdir(exist_ok=True)
      for old in backups.glob("*.db*"):
         old.unlink()
      periodic = backups / (log.stem + " periodic.db")
      shutil.copyfile(log, periodic)
      (backups / (log.stem + " periodic.db.bak")).write_bytes(b"not a database")
      other = run.run / "other.sqlite"
      shutil.copyfile(log, other)
      with closing(sqlite3.connect(other)) as connection:
         connection.execute("UPDATE contest SET my_call = 'W1AW'")
         connection.commit()
         connection.execute("PRAGMA journal_mode = DELETE")
      kept["other"] = other
      run.open_log(may_warn=True)
      worked("W3LPL", "3 FRANK")
      run.close()
      for old in backups.glob("*before*"):
         old.unlink()
      shutil.copyfile(other, periodic)
      with closing(sqlite3.connect(periodic)) as connection:
         connection.execute("UPDATE contest SET my_call = 'NY4I'")
         connection.commit()
         connection.execute("PRAGMA journal_mode = DELETE")
      expect(len(contacts(log)) == 3, "The log does not hold three QSOs")
      return sorted(path.name for path in backups.glob("*.db*"))

   def window():
      found = run.app.window(title=TITLE, class_name="Window", visible_only=True)
      found.wait("visible", timeout=10)
      return run.app.window(handle=found.handle)

   def shown():
      run.new_contest()
      run.journal.perform("press Restore...",
         run.startup.child_window(title="Restore...", class_name="Button").click_input)
      form = window()
      time.sleep(3)
      capture(form, run.output / "restore.png")
      button = form.child_window(title="Restore This Backup", class_name="Button")
      expect(button.is_enabled(), "No backup is chosen: " + window_body(run.app, form.handle))
      return window_body(run.app, form.handle)

   def refused():
      form = window()
      known = set(owned_windows(run.app.process))
      run.journal.perform("press Browse", form.child_window(title="&Browse...", class_name="Button").click_input)
      dialog = run.app.window(class_name="#32770", visible_only=True)
      dialog.wait("visible", timeout=10)
      box = dialog.child_window(class_name="Edit", found_index=0)
      box.set_edit_text(str(kept["other"]))
      run.journal.perform("open the other log", lambda: box.type_keys("{ENTER}"))
      time.sleep(2)
      boxes = new_windows(run.app.process, known)
      said = [window_body(run.app, handle) for handle in boxes]
      ImageGrab.grab().save(run.output / "refused.png")
      for handle in boxes:
         dismiss(run.app, handle, run.journal, ("OK",))
      expect(len(said) == 1 and "W1AW" in said[0], "Another callsign's log was not refused: " + repr(said))
      return said[0]

   def restored():
      form = window()
      known = set(owned_windows(run.app.process))
      run.journal.perform("press Restore This Backup",
         form.child_window(title="Restore This Backup", class_name="Button").click_input)
      time.sleep(3)
      boxes = new_windows(run.app.process, known)
      said = [window_body(run.app, handle) for handle in boxes]
      ImageGrab.grab().save(run.output / "restored.png")
      for handle in boxes:
         dismiss(run.app, handle, run.journal, ("OK",))
      expect(len(said) == 1 and "restored" in said[0], "Restore said: " + repr(said))
      run.take_main(may_warn=True)
      capture(run.main, run.output / "opened.png")
      expect(kept["log"].stem in run.main.window_text() or len(contacts(kept["log"])) == 2,
         "Another log was opened: " + run.main.window_text())
      expect(len(contacts(kept["log"])) == 2, "The log does not hold the backup's two QSOs")
      aside = list(kept["log"].parent.glob(kept["log"].name + ".damaged-*Z"))
      expect(len(aside) == 1, "The log it replaced was not kept: " + repr(aside))
      names = sorted(path.name for path in kept["folder"].glob("*.db*"))
      expect(any(" before restore " in name and name.endswith(".db") for name in names),
         "The automatic backup was not renamed: " + repr(names))
      return {"said": said[0], "kept": aside[0].name, "backups": names}

   if run.step("make-logs", make_logs) and run.step("shown", shown):
      run.step("refused", refused)
      run.step("restored", restored)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call("NY4I"))
   return guarded(job, lambda: steps(job))
