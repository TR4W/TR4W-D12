"""Issue 311: TR4W on a disk filled to the last byte (cases 312, 313 and 351 too).

Every file TR4W writes -- the log, exports, backup, tr4w.json, tr4w.log -- is on a
96 MB virtual disk (full_disk_volume.py) that the workstation attaches before and
removes after the case: the working folder AND --settings are on it. This harness's
own files stay on C:, which is never filled.

Order: two QSOs, good exports and a good backup; fill; a refused QSO, Enter again,
both exports, a Preferences save, Backup Log; free the space; Enter, the exports, the
save and the backup again; normal exit; a headless /EXPORT with space and two on the full
disk; then the files and the database are judged. The backup is the Alt- > Backup Log menu
command, which is also the periodic backup's own path (logstuff.BackupLogNow).

tr4w.log is on the full disk as well, so a line MISSING from it proves nothing: the
verdicts come from the windows, the visible texts, the files and the database.

Each check is PASS, FAIL (the program did something else) or NOT TESTED (the driver
could not get there; the suite then reports ERROR, never PASS). facts.json has them.
"""

from contextlib import closing
import _winapi
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import time
import traceback

from pywinauto.controls.hwndwrapper import HwndWrapper
import win32gui

import full_disk_volume as volume
from bench_exports import run_export
from bench_preferences import search_control, write_value
from bench_year_sent import select_band_mode
from contest_logs import export_of, logs_in
from fixture_data import contacts
from input_ui import dismiss, ocr, overflowing_lines, owned_windows, window_body
from qso_entry import entry_fields, log_without_cw
from session import capture, close_normally, launch, select_menu

FIRST_QSOS = (("K1AR", "4 DOUG"), ("K3LR", "5 TIM"))
# Tried on the full disk, in turn, until one is refused.
FULL_CALLS = ("N5DX", "W5WMU", "K5ZD", "N2IC", "K0RF", "W0AIH", "N6TV", "K9CT", "W3LPL", "N3RS", "K1TTT",
   "N4AF", "W4AN", "K4JA", "K8AZ", "N9RV", "W9RE", "K7RL", "N7DD", "W2FU", "K2LE", "N1MM", "W1WEF", "K6XX",
   "N0AX", "K0EU", "W7RN", "N8II", "K8MR", "W8MJ")
# Never acceptable: the LCL's own exception box, and the RTL's text for ANY failed write.
FORBIDDEN = re.compile(r"risk data corruption|kill the program|press abort", re.I)
# The operator is told the disk is full. "Check that ... the disk is not full" is a hint, not a cause.
CAUSE = re.compile(r"disk full|disk is full|disk may be full|not enough space|no space left", re.I)
REFUSED = re.compile(r"not being saved|read-only|not saved|not logged", re.I)
LEFTOVER = re.compile(r"\.(partial|new|tmp)$", re.I)


def digest(path):
   return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def expect(condition, message):
   if not condition:
      raise AssertionError(message)


def said(event):
   """Everything the operator could read during one action."""
   return " || ".join([w["text"] for w in event["windows"]] + event["status"])


class Case:
   def __init__(self, root, run_name, output, journal):
      self.root, self.run_name, self.output, self.journal = root, run_name, output, journal
      self.volume_root = Path(volume.DRIVE + "\\")
      self.run = self.volume_root / "runs" / run_name
      self.facts = {"checks": {}, "events": {}, "disk": {}}
      self.logged = []
      # run_export names its screenshots the same each time.
      self.freed_output = output / "freed-exports"
      self.freed_output.mkdir(exist_ok=True)
      self.known_leftovers = set()
      self.refused = None
      self.good = {}
      self.settings_event = None
      self.app = self.main = self.database = None

   def save(self):
      (self.output / "facts.json").write_text(json.dumps(self.facts, indent=3, default=str), encoding="utf-8")

   def check(self, name, action):
      """Record and go on: an assertion is the program's, anything else the driver's."""
      try:
         self.facts["checks"][name] = {"status": "PASS", "saw": action()}
      except AssertionError as error:
         self.facts["checks"][name] = {"status": "FAIL", "saw": str(error)}
      except Exception as error:
         self.facts["checks"][name] = {"status": "NOT TESTED", "saw": repr(error), "trace": traceback.format_exc()}
      self.save()

   def shot(self, name, handle=None):
      try:
         capture(self.app.window(handle=handle) if handle else self.main, self.output / (name + ".png"))
         return name + ".png"
      except Exception as error:
         return "no screenshot: " + repr(error)

   def texts(self):
      return [t for t in (c.window_text().strip() for c in self.main.descendants() if c.is_visible()) if t]

   def act(self, name, action, wait=1.5, answers=("OK", "No", "Cancel", "Close")):
      """Do ACTION, then read and close every window it brings until WAIT quiet
      seconds have passed, and collect what the main window says meanwhile."""
      before = set(owned_windows(self.app.process))
      old = set(self.texts())
      answered = {}
      event = {"windows": [], "status": []}
      self.facts["events"][name] = event
      self.journal.perform(name, action)
      end = time.monotonic() + 45
      quiet = time.monotonic() + wait
      while time.monotonic() < min(end, quiet):
         expect(self.app.is_process_running(), name + ": TR4W is no longer running")
         for text in self.texts():
            # The clock and other ticking numbers are not messages.
            if text not in old and re.search(r"[A-Za-z]{3}", text) and text not in event["status"]:
               event["status"].append(text)
         fresh = {h: facts for h, facts in owned_windows(self.app.process).items() if h not in before}
         # Only the window in front, as an operator would: a notice can stand on a dialog.
         front = win32gui.GetForegroundWindow()
         for handle, (kind, title) in ({front: fresh[front]} if front in fresh else fresh).items():
            if handle in answered:
               quiet = max(quiet, answered[handle] + 3 + wait)
               if time.monotonic() < answered[handle] + 3:
                  # A dialog closes some time after its button.
                  continue
               event.setdefault("still_open", []).append(title)
               if len(event["still_open"]) > 2:
                  # It will not go. Leave it on screen, as it leaves the operator.
                  before.add(handle)
                  continue
            answered[handle] = time.monotonic()
            row = {"class": kind, "title": title, "text": window_body(self.app, handle),
               "shot": self.shot("%s-window-%d" % (name, len(event["windows"]) + 1), handle),
               # Lines wider than the control that draws them: cut on screen (issue 311).
               "overflow": overflowing_lines(handle)}
            event["windows"].append(row)
            self.save()
            if title.lower().endswith((".adi", ".log")):
               row["answered"] = "closed the export viewer"
               HwndWrapper(handle).post_message(0x0010)
            elif title == "Station information" and event.get("still_open"):
               # OK did not close it, and is another try at the export.
               row["answered"] = dismiss(self.app, handle, self.journal, ("Cancel",))
            else:
               row["answered"] = dismiss(self.app, handle, self.journal, answers)
            answered[handle] = time.monotonic()
            quiet = time.monotonic() + wait
         time.sleep(0.15)
      event["shot"] = self.shot(name + "-after")
      event["free_bytes"] = volume.free_bytes()
      event["entry"] = self.entry()
      self.save()
      return event

   def entry(self):
      return [field.window_text() for field in entry_fields(self.main)]

   def wait_for_wipe(self):
      """The status line keeps a message for 30 s (uMainForm); the entry panel
      keeps its own. Wait it out, so that the next one is seen to appear."""
      deadline = time.monotonic() + 45
      while any(t.startswith("Log is read-only") for t in self.texts()):
         if time.monotonic() > deadline:
            raise RuntimeError("The status line was never wiped")
         time.sleep(0.5)

   def leftovers(self):
      return [str(p.relative_to(self.run)) for p in self.run.rglob("*") if LEFTOVER.search(p.name)]

   def refill(self, name):
      self.facts["disk"][name] = volume.fill()

   # ------------------------------------------------------------------ setup

   def start(self):
      volume.volume_guard()
      shutil.copytree(self.root / "runs" / self.run_name, self.run)
      # The seed's log where a new contest's log is (issue 499).
      (self.run / "databases").mkdir(exist_ok=True)
      seeds = list(self.run.glob("CWOPEN*.db"))
      if len(seeds) != 1:
         raise RuntimeError("Needs exactly one CW Open seed log")
      self.database = self.run / "databases" / seeds[0].name
      seeds[0].rename(self.database)
      self.logged = [row["callsign"] for row in contacts(self.database)]
      for suffix in ("-wal", "-shm"):
         Path(str(self.database) + suffix).unlink(missing_ok=True)
      self.appdata = Path(os.environ["APPDATA"]) / "TR4W"
      self.redirect_before = self.redirect()
      self.app = launch(self.root, self.run_name, self.database.name, run_dir=self.run)
      self.main = self.app.window(title_re=r"TR4W v.*CWOPEN.*")
      self.main.wait("visible enabled", timeout=30)
      self.main = self.app.window(handle=self.main.handle)
      time.sleep(1.5)

   def normal(self):
      """The good state everything after is compared with."""
      self.facts["band"] = select_band_mode(self.main, "40", "CW", self.journal)
      for call, exchange in FIRST_QSOS:
         log_without_cw(self.main, call, exchange, self.journal)
         self.logged.append(call)
      for kind in ("adif", "cabrillo"):
         run_export(self.app, self.main, self.volume_root, self.run_name, self.output, self.journal, kind, "good")
      self.act("good-backup", lambda: select_menu(self.main, ("Backup Log",), self.journal), wait=4)
      self.adif = export_of(self.run, self.database, ".adi")
      self.cabrillo = export_of(self.run, self.database, ".log")
      self.settings = self.run / "tr4w.json"
      backups = list((self.run / "backup").glob("*.db"))
      if len(backups) != 1 or not self.settings.is_file() or not (self.run / "tr4w.log").is_file():
         raise RuntimeError("TR4W's files are not all on the test volume: " + repr(
            [str(p.relative_to(self.run)) for p in self.run.rglob("*") if p.is_file() and "dom" not in p.parts]))
      self.backup = backups[0]
      if self.redirect() != self.redirect_before:
         raise RuntimeError("TR4W wrote to the per-user folder, so the test volume is not all it uses")
      self.good = {p.name: digest(p) for p in (self.adif, self.cabrillo, self.backup, self.settings)}
      self.facts["good_files"] = self.good

   # -------------------------------------------------------------- full disk

   def type_qso(self, call, exchange):
      call_field, exchange_field = entry_fields(self.main)
      call_field.set_focus()
      call_field.type_keys(call)
      call_field.type_keys("^{ENTER}")
      exchange_field.set_focus()
      if exchange_field.window_text():
         exchange_field.set_edit_text(exchange)
      else:
         exchange_field.type_keys(exchange, with_spaces=True)

   def press_enter(self, name, keys="^{ENTER}"):
      """One Enter, its windows read. A CQ entry may need a second one to log."""
      field = entry_fields(self.main)[1]

      def press():
         field.set_focus()
         field.type_keys(keys)
      event = self.act(name, press)
      if event["entry"][0] and not REFUSED.search(said(event)):
         event = self.act(name + "-second-stage", press)
      return event

   def refuse_a_qso(self):
      for index, call in enumerate(FULL_CALLS):
         self.refill("before-qso-%d" % (index + 1))
         exchange = "%d SAM" % (6 + index)
         self.points = self.score()
         self.type_qso(call, exchange)
         event = self.press_enter("full-qso-%02d" % (index + 1))
         if event["entry"][0] == "":
            expect(not REFUSED.search(said(event)), call + " left the entry though it was refused: " + said(event))
            self.logged.append(call)
            continue
         self.refused = (call, event["entry"])
         self.first = event
         self.facts["accepted_while_full"] = index
         expect(CAUSE.search(said(event)), "The refusal names no cause: " + said(event))
         expect(not FORBIDDEN.search(said(event)), "The raw exception box: " + said(event))
         return said(event)
      raise RuntimeError("No QSO was refused in %d tries on the full disk" % len(FULL_CALLS))

   def score(self):
      return [t for t in self.texts() if re.search(r"\bPts\b", t)]

   def still_typed(self):
      call, entry = self.refused
      expect(entry[0] == call and "SAM" in entry[1], "The entry holds " + repr(entry))
      expect(self.score() == self.points, "The score changed: %r to %r" % (self.points, self.score()))
      return {"entry": entry, "score": self.score()}

   def enter_again(self):
      self.wait_for_wipe()
      self.refill("before-enter-again")
      event = self.press_enter("full-enter-again")
      expect(event["entry"] == self.refused[1], "The entry changed: " + repr(event["entry"]))
      expect(not event["windows"], "A second modal: " + said(event))
      expect(CAUSE.search(said(event)), "Nothing said why: " + said(event))
      return said(event)

   def refused_export(self, kind, word, path):
      self.refill("before-" + kind)
      event = self.act("full-" + kind, lambda: select_menu(self.main, ("File->Export", word), self.journal), wait=3)
      expect(not FORBIDDEN.search(said(event)), "The raw exception box: " + said(event))
      expect("NOT written" in said(event) and CAUSE.search(said(event)), "No clear refusal: " + said(event))
      viewers = [w for w in event["windows"] if w["title"].lower().endswith((".adi", ".log"))]
      expect(not viewers, "The preview opened on a refused export")
      return said(event)

   def summary_closed(self):
      event = self.facts["events"]["full-cabrillo"]
      expect(not event.get("still_open"), "OK or Cancel left the window open: " + repr(event.get("still_open")))

   def kept(self, path):
      expect(digest(path) == self.good[path.name], path.name + " changed")
      return self.good[path.name]

   def left_nothing(self):
      """Only what the last refusal left, so one leftover fails one check."""
      left = set(self.leftovers()) - self.known_leftovers
      self.known_leftovers |= left
      expect(not left, "Left behind (name, bytes): "
         + repr([(name, (self.run / name).stat().st_size) for name in sorted(left)]))

   def save_settings(self, name, value):
      self.main.type_keys("^j")
      prefs = self.app.window(title="TR4W Preferences")
      prefs.wait("visible enabled", timeout=10)
      prefs = self.app.window(handle=prefs.handle)
      control, observation = search_control(prefs, "MY GRID", self.output, self.journal)
      write_value(control, observation, value, self.journal)
      # Now, not when Preferences opens: the refusal is this click's.
      event = self.act(name, prefs.child_window(title="Save and close").click_input, wait=3)
      event["preferences_still_open"] = prefs.is_visible()
      return event, prefs

   def refused_settings(self):
      self.refill("before-settings")
      event, prefs = self.save_settings("full-settings", "FN32")
      self.settings_event = event
      if prefs.is_visible():
         self.act("full-settings-cancel", prefs.child_window(title="Cancel").click_input)
      expect(event["windows"], "Nothing was said; Preferences %s" %
         ("stayed open" if event["preferences_still_open"] else "closed"))
      expect(not FORBIDDEN.search(said(event)), "The raw exception box: " + said(event))
      return said(event)

   def settings_cause(self):
      if self.settings_event is None:
         raise RuntimeError("No refused save to read")
      expect(CAUSE.search(said(self.settings_event)), "No cause given: " + said(self.settings_event))
      # Issue 311: what the box DRAWS, not the control's text. A message box shortens an
      # unbroken word wider than itself with "...", and the whole path was one.
      notices = [w for w in self.settings_event["windows"] if CAUSE.search(w.get("text") or "")]
      expect(notices, "No window gave the cause: " + said(self.settings_event))
      notice = notices[0]
      # Measured: every line fits the control that draws it, so nothing is cut or
      # shortened with "...". OCR cannot judge that: it skipped both the path and
      # the ellipsis in the shortened box this replaced.
      expect(not notice["overflow"], "Cut short on screen: %r" % notice["overflow"])
      expect(str(self.settings.parent).lower() in notice["text"].lower(),
             "The notice does not name the folder: " + notice["text"])
      seen = ocr(self.output / notice["shot"])
      expect(re.search(r"tr4w\.?json", seen, re.I), "The file is not on screen: " + seen)
      expect(CAUSE.search(seen), "The cause is not on screen: " + seen)
      return notice["text"] + " || on screen: " + seen

   def refused_backup(self):
      self.refill("before-backup")
      event = self.act("full-backup", lambda: select_menu(self.main, ("Backup Log",), self.journal), wait=6)
      expect(not FORBIDDEN.search(said(event)), "The raw exception box: " + said(event))
      expect(re.search("failed", said(event), re.I) and CAUSE.search(said(event)), "No clear refusal: " + said(event))
      # Issue 311: the notice names the backup folder. Asserted on the control's text:
      # OCR of the status line drops the backslashes of a path.
      expect(str(self.backup.parent).lower() in said(event).lower(),
             "The notice does not name the backup folder: " + said(event))
      return said(event)

   def backup_cause_visible(self):
      """The status line is one line wide: what is ON SCREEN, not the control's whole text."""
      seen = ocr(self.output / "full-backup-after.png")
      # Issue 311: one short sentence, "Backup to <folder> FAILED: the disk is full."
      # The full report (file, statement, SQLite's words) is the log's, not the screen's.
      # The whole sentence fits, so both its ends are on screen; the folder between
      # them is checked on the control's text (refused_backup), since OCR drops a
      # path's backslashes.
      if not re.search(r"Backup to\b.*FAILED", seen, re.I):
         raise RuntimeError("OCR did not read the refusal: " + seen)
      expect(re.search(r"disk is full", seen, re.I), "The operator cannot see the cause. On screen: " + seen)
      return seen

   def typed_to_the_end(self):
      expect(self.entry() == self.refused[1], "Before the space was freed the entry held " + repr(self.entry()))
      return self.entry()

   # -------------------------------------------------------------- space again

   def recover(self):
      call, entry = self.refused
      if self.entry() != entry:
         # Judged by typed_to_the_end; typed again so that recovery is still tested.
         for field in entry_fields(self.main):
            field.set_edit_text("")
         self.type_qso(call, entry[1])
      event = self.press_enter("freed-enter", "{ENTER}")
      expect(event["entry"][0] == "", "Not logged after the space was freed: " + said(event))
      self.logged.append(call)
      expect(not event["windows"], "A window came with the recovered QSO: " + said(event))
      expect("writable again" in said(event), "The recovery was not said: " + said(event))
      return said(event)

   def export_again(self, kind, word):
      text, _ = run_export(self.app, self.main, self.volume_root, self.run_name, self.freed_output, self.journal, kind, "freed")
      calls = re.findall(r"<CALL:\d+>([^<\s]*)", text, re.I) if kind == "adif" else [
         line.split()[8] for line in text.splitlines() if line.startswith("QSO:")]
      expect(sorted(calls) == sorted(self.logged), "%s holds %r, logged %r" % (kind, calls, self.logged))
      return calls

   def settings_again(self):
      event, prefs = self.save_settings("freed-settings", "FN33")
      expect(not prefs.is_visible(), "Preferences did not close: " + said(event))
      grid = json.loads(self.settings.read_text(encoding="utf-8-sig"))["settings"]["My"].get("Grid")
      expect(grid == "FN33", "tr4w.json holds " + repr(grid))
      return said(event)

   def backup_again(self):
      event = self.act("freed-backup", lambda: select_menu(self.main, ("Backup Log",), self.journal), wait=5)
      expect(digest(self.backup) != self.good[self.backup.name], "No new backup: " + said(event))
      return said(event)

   # ------------------------------------------------------------- after exit

   def redirect(self):
      """The per-user folder TR4W writes to when it finds its own not writable."""
      return self.appdata.exists() and sorted((str(p), p.stat().st_mtime) for p in self.appdata.rglob("*"))

   def headless(self, name, cwd=None, settings=None):
      """The app with nobody there, as tr4w/test/Run-Headless.ps1 starts it."""
      command = [str(self.root / "app" / "tr4w_fpc.exe"), str(self.database), "/EXPORT",
         "--settings", str(settings or self.settings), "--unattended"]
      event = {"command": command, "exit_code": None}
      self.facts["events"][name] = event
      try:
         event["exit_code"] = subprocess.run(command, cwd=cwd or self.run, timeout=90,
            creationflags=subprocess.CREATE_NO_WINDOW).returncode
      except subprocess.TimeoutExpired:
         raise AssertionError("The headless export did not end in 90 s")
      finally:
         event["free_bytes"] = volume.free_bytes()
         self.save()
      return event

   def headless_with_space(self):
      event = self.headless("headless-with-space")
      expect(event["exit_code"] == 0, "Exit code %r with space on the disk" % event["exit_code"])
      self.good.update({p.name: digest(p) for p in (self.adif, self.cabrillo, self.settings)})
      return event

   def headless_full(self):
      self.refill("before-headless")
      event = self.headless("headless-full")
      event["per_user_folder_changed"] = self.redirect() != self.redirect_before
      if event["per_user_folder_changed"] and self.redirect_before is False:
         # Kept, then removed: a leftover there would steer later cases.
         shutil.copytree(self.appdata, self.output / "per-user-folder")
         shutil.rmtree(self.appdata)
      self.refused_exit_code(event)
      return event

   def refused_exit_code(self, event):
      # The ADIF header holds the second it was made, so a file written again differs.
      event["adif_rewritten"] = digest(self.adif) != self.good[self.adif.name]
      event["cabrillo_rewritten"] = digest(self.cabrillo) != self.good[self.cabrillo.name]
      self.save()
      expect(event["exit_code"], "Exit code 0; ADIF written again: %s, Cabrillo written again: %s"
         % (event["adif_rewritten"], event["cabrillo_rewritten"]))

   def headless_full_with_a_log(self):
      """The same, with tr4w.log on the system disk, so that it can say what happened."""
      folder = self.output / "headless-program-folder"
      folder.mkdir()
      shutil.copy2(self.settings, folder / "tr4w.json")
      # Without these the run ends with the same exit code 2 before the export.
      shutil.copy2(self.run / "CTY.DAT", folder)
      shutil.copytree(self.run / "dom", folder / "dom")
      link = folder / "exports"
      _winapi.CreateJunction(str(self.adif.parent), str(link))
      try:
         event = self.headless("headless-full-log-elsewhere", folder, folder / "tr4w.json")
      finally:
         # rmdir removes the junction and never what it points at.
         link.rmdir()
         shutil.rmtree(folder / "dom")
         (folder / "CTY.DAT").unlink()
      event["log"] = [line for path in sorted(folder.glob("tr4w*.log"))
         for line in path.read_text(encoding="utf-8", errors="replace").splitlines()
         if any(word in line for word in (" warn ", " error ", " fatal ", "[Export]", "[LogStore]", "[LogSource]"))]
      self.save()
      if not any("[Export]" in line or "[LogStore]" in line for line in event["log"]):
         raise RuntimeError("The run ended before it opened the log: " + repr(event["log"]))
      self.refused_exit_code(event)
      return event

   def headless_kept(self):
      for path in (self.adif, self.cabrillo, self.settings):
         self.kept(path)
      return self.good

   def database_ok(self):
      with closing(sqlite3.connect(self.database)) as connection:
         integrity = [row[0] for row in connection.execute("PRAGMA integrity_check")]
      calls = [row["callsign"] for row in contacts(self.database)]
      expect(integrity == ["ok"], "integrity_check: " + repr(integrity[:5]))
      expect(calls == self.logged, "The log holds %r; reported as logged %r" % (calls, self.logged))
      return {"integrity": integrity, "calls": calls}

   def no_crash(self):
      seen = {}
      for path in self.run.glob("tr4w*.log"):
         text = path.read_text(encoding="utf-8", errors="replace")
         seen[path.name] = {"bytes": len(text), "crash": [l[:300] for l in text.splitlines() if "[CRASH]" in l][:10],
            "logstore": [l[:400] for l in text.splitlines() if "[LogStore]" in l and re.search("ERROR|WARN|WRITABLE", l)]}
      expect(not any(row["crash"] for row in seen.values()), repr(seen))
      return seen

   def result(self):
      checks = self.facts["checks"]
      failures = [name + ": " + str(row["saw"]) for name, row in checks.items() if row["status"] == "FAIL"]
      incomplete = [name + ": " + str(row["saw"]) for name, row in checks.items() if row["status"] == "NOT TESTED"]
      result = {"passed": not failures and not incomplete, "failures": failures, "pid": self.app.process,
         "note": "facts.json has every check and every window's text"}
      if incomplete:
         result["incomplete"] = incomplete
      return result

   def keep_evidence(self):
      """The volume goes when the case ends."""
      shutil.copytree(self.run, self.output / "volume", dirs_exist_ok=True,
         ignore=shutil.ignore_patterns("dom", "CTY.DAT", "ui-baselines", volume.FILLER))


def full_phase(case):
   case.check("qso-refused-with-cause", case.refuse_a_qso)
   if case.refused:
      case.check("refused-qso-still-typed", case.still_typed)
      case.check("enter-again-status-line-only", case.enter_again)
   for kind, word, path in (("adif", "ADIF", case.adif), ("cabrillo", "Cabrillo", case.cabrillo)):
      case.check(kind + "-refused-with-cause", lambda: case.refused_export(kind, word, path))
      if kind == "cabrillo":
         case.check("cabrillo-summary-window-closes", case.summary_closed)
      case.check(kind + "-good-file-kept", lambda: case.kept(path))
      case.check(kind + "-left-nothing", case.left_nothing)
   case.check("settings-refusal-said", case.refused_settings)
   case.check("settings-refusal-names-cause", case.settings_cause)
   case.check("settings-file-kept", lambda: case.kept(case.settings))
   case.check("settings-left-nothing", case.left_nothing)
   case.check("backup-refused-with-cause", case.refused_backup)
   case.check("backup-cause-visible", case.backup_cause_visible)
   case.check("good-backup-kept", lambda: case.kept(case.backup))
   case.check("backup-left-nothing", case.left_nothing)
   if case.refused:
      case.check("still-typed-after-everything", case.typed_to_the_end)
   case.facts["full_texts"] = case.texts()
   case.facts["full_ocr"] = ocr(case.output / (case.shot("full-last-look")))


def freed_phase(case):
   case.facts["disk"]["freed"] = volume.empty()
   if case.refused:
      case.check("freed-enter-logs-without-restart", case.recover)
   case.check("freed-adif", lambda: case.export_again("adif", "ADIF"))
   case.check("freed-cabrillo", lambda: case.export_again("cabrillo", "Cabrillo"))
   case.check("freed-settings", case.settings_again)
   case.check("freed-backup", case.backup_again)


def run(root, run_name, output, journal, phase):
   case = Case(root, run_name, output, journal)
   try:
      case.start()
      case.normal()
      full_phase(case)
      freed_phase(case)
      case.check("normal-exit", lambda: close_normally(case.app, case.main, journal))
      if case.app.is_process_running():
         case.app.kill()
      case.check("headless-export-with-space", case.headless_with_space)
      case.check("headless-export-full-exit-code", case.headless_full)
      case.check("headless-export-full-exit-code-log-elsewhere", case.headless_full_with_a_log)
      case.check("headless-export-full-files-kept", case.headless_kept)
      case.check("headless-export-full-left-nothing", case.left_nothing)
      case.facts["disk"]["freed-after-headless"] = volume.empty()
      case.check("no-leftover-files", lambda: expect(not case.leftovers(), repr(case.leftovers())))
      case.check("database-whole-and-exact", case.database_ok)
      case.check("no-crash-recorded", case.no_crash)
   finally:
      case.save()
      try:
         if case.app is not None and case.app.is_process_running():
            case.shot("failure")
            case.app.kill()
            time.sleep(1)
      finally:
         case.keep_evidence()
   if not case.refused:
      case.facts["checks"]["refused-qso"] = {"status": "NOT TESTED", "saw": "the checks of a refused QSO"}
      case.save()
   return case.result()
