"""One TR4W run that opens Preferences, types, presses its buttons and reads what
the program did: the boxes it put up, the main window, tr4w.json. Shared by
bench_prefs_save, bench_ss_refused and bench_park_checks.

A step that fails is recorded and the next one still runs, from a clean start:
stray boxes are dismissed and Preferences is canceled without saving.
"""

from contextlib import closing
import json
import sqlite3
import time

from PIL import ImageGrab
import win32con
import win32gui
from pywinauto.controls.hwndwrapper import HwndWrapper

from bench_entry_errors import notice_controls
from bench_mcd_ok import contest_list
from bench_parks398 import Job, created_main, expect
from bench_preferences import search_control
from bench_specialcalls import OWNED
from contest_forms import choose_contest, dismiss_grid_prompt, set_field
from contest_logs import logs_in
from fixture_data import contacts
from input_checks import keys_for
from input_ui import dismiss, new_windows, owned_windows, window_body
from qso_entry import entry_fields
from save_checks import differences, look_up, speed_in
from session import capture, close_normally, launch

STARTUP_TITLE = r".*Open configuration file or start a new contest"


class PrefsRun(Job):
   def __init__(self, root, run_name, output, journal):
      super().__init__(root, run_name, output, journal)
      self.root, self.run_name = root, run_name
      self.settings, self.log = self.run / "tr4w.json", self.run / "tr4w.log"
      self.app = self.main = self.prefs = None
      self.readiness = ""
      self.log_offset = 0

   # -- the settings file -------------------------------------------------
   def data(self):
      return json.loads(self.settings.read_text(encoding="utf-8-sig"))

   def seed(self, change):
      """CHANGE(data) applied to tr4w.json; before a launch only."""
      data = self.data()
      change(data)
      self.settings.write_text(json.dumps(data, indent=3), encoding="utf-8")

   def stored(self, *path):
      return look_up(self.data(), "settings", *path)

   def expect_unchanged(self, before, when):
      """tr4w.json holds what it held in BEFORE (data()); both are kept if not.
      Where the windows stand is not a setting and is stored as they open."""
      after = self.data()
      changed = [path for path in differences(before, after) if path.split(".")[0] != "windows"]
      if changed:
         for name, data in (("before", before), ("after", after)):
            (self.output / ("settings-" + name + ".json")).write_text(json.dumps(data, indent=3), encoding="utf-8")
      expect(not changed, when + " tr4w.json changed: " + repr(changed))

   # -- the program ---------------------------------------------------------
   def launch_app(self, contest):
      return launch(self.root, self.run_name, contest)

   def start(self, contest):
      self.app = self.journal.perform("launch", lambda: self.launch_app(contest))
      OWNED["pid"] = self.app.process   # bench_specialcalls' clicks and keys go to this program only
      (self.run / "bench-workflow.json").write_text(json.dumps({"pid": self.app.process}), encoding="utf-8")

   def open_log(self, may_warn=False):
      """Start on the run's one contest log."""
      databases = logs_in(self.run)
      if len(databases) != 1:
         raise RuntimeError("Not one contest log: " + repr(databases))
      self.start(databases[0].name)
      self.take_main(may_warn)
      return self.main.window_text()

   def take_main(self, may_warn=False):
      """The main window, and the startup prompts answered. "TR4W is missing
      information it needs" is kept in readiness where the case MAY_WARN, and
      is an unexpected prompt anywhere else."""
      self.main = created_main(self, self.app)
      self.readiness = ""
      if may_warn:
         time.sleep(1.0)
         for handle, (kind, _) in owned_windows(self.app.process).items():
            body = window_body(self.app, handle) if kind == "#32770" else ""
            if "missing information it needs" in body:
               self.readiness = body
               ImageGrab.grab().save(self.output / "readiness.png")
               dismiss(self.app, handle, self.journal, ("OK",))
      dismiss_grid_prompt(self.app, self.journal)
      self.main.wait("enabled", timeout=10)

   def new_contest(self):
      self.start(None)
      self.startup = self.app.window(title_re=STARTUP_TITLE)
      self.journal.perform("wait for New Contest", lambda: self.startup.wait("visible", timeout=30))

   def create_log(self, name, call, values=(), may_warn=False, prepare=None):
      """Start with no log and create one of contest NAME for CALL; PREPARE(form)
      fills in what VALUES, one for each box, cannot."""
      self.new_contest()
      fields = choose_contest(self.startup, name, self.journal, call)
      listing = contest_list(self.startup)
      rows = listing.item_texts()
      chosen = [rows[index] for index in listing.selected_indices() if 0 <= index < len(rows)]
      if len(chosen) != 1 or not chosen[0].strip().startswith(name):
         raise RuntimeError("Chosen for " + name + ": " + repr(chosen))
      if len(fields) < len(values):
         raise RuntimeError(name + " has " + str(len(fields)) + " rows for " + repr(values))
      for field, value in zip(fields, values):
         set_field(field, value, self.journal)
      if prepare is not None:
         prepare(self.startup)
      time.sleep(0.5)
      capture(self.startup, self.output / "new-contest.png")
      ok = self.startup.child_window(title_re="&?OK", class_name="Button")
      expect(ok.is_enabled(), "OK is disabled for a new " + name + " log")
      self.journal.perform("create the log", ok.click_input)
      self.take_main(may_warn)
      return self.main.window_text()

   def expect_answering(self, after):
      """TR4W's window takes a message within ten seconds. One that does not is
      stopped, so that the next step can start it again."""
      try:
         answered = win32gui.SendMessageTimeout(self.main.handle, win32con.WM_NULL, 0, 0, win32con.SMTO_ABORTIFHUNG, 10000)
      except win32gui.error:
         answered = None
      if answered is None:
         ImageGrab.grab().save(self.output / "not-responding.png")
         self.app.kill()
         raise AssertionError("TR4W does not respond after " + after)

   def close_if_running(self):
      if self.app.is_process_running():
         self.close()

   def close(self):
      close_normally(self.app, self.main, self.journal)
      self.prefs = None

   # -- the main window -----------------------------------------------------
   def texts(self):
      return {c.handle: c.window_text() for c in self.main.descendants() if c.is_visible() and c.window_text().strip()}

   def speed(self):
      return speed_in(self.texts().values())

   def wait_text(self, needle, timeout=5):
      """A visible control of the main window whose text holds NEEDLE."""
      deadline = time.monotonic() + timeout
      while time.monotonic() < deadline:
         found = notice_controls(self.main, needle)
         if found:
            return found[0].window_text()
         time.sleep(0.2)
      raise AssertionError("The main window never showed " + repr(needle) + ": " + repr(list(self.texts().values())))

   def start_another(self):
      """TR4W closed and its log put aside in done, so that the run has none again."""
      if self.app is not None:
         self.close_if_running()
      logs = logs_in(self.run)
      for log in logs:
         folder = self.run / "done" / str(len(list((self.run / "done").glob("*"))))
         folder.mkdir(parents=True)
         for part in log.parent.glob(log.name + "*"):
            part.rename(folder / part.name)

   def sent_exchange(self):
      """What the main window says it sends: the text right above the call field."""
      call = entry_fields(self.main)[0].rectangle()
      found = [c.window_text() for c in self.main.descendants() if c.is_visible() and c.window_text().strip()
         and abs(c.rectangle().bottom - call.top) <= 4 and c.rectangle().left < call.right and c.rectangle().right > call.left]
      return found[0] if len(found) == 1 else repr(found)

   def database(self):
      found, = logs_in(self.run)
      return found

   def config_rows(self, *commands):
      """{command: value} of the log's own settings, for those it holds."""
      with closing(sqlite3.connect(self.database().resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         rows = connection.execute("SELECT command, value FROM config").fetchall()
      return {command: value for command, value in rows if command in commands}

   def take_log_line_count(self):
      self.log_offset = self.log.stat().st_size

   def new_log_lines(self):
      """The lines of tr4w.log since take_log_line_count."""
      with self.log.open("rb") as stream:
         stream.seek(self.log_offset)
         return stream.read().replace(b"\0", b"").decode("utf-8", errors="replace").splitlines()

   # -- the entry fields ------------------------------------------------------
   def clear_entry(self):
      call, exchange = entry_fields(self.main)
      call.click_input()
      call.type_keys("{ESC 3}")
      time.sleep(0.5)
      for field in (exchange, call):
         if field.window_text():
            field.click_input()
            field.type_keys("{END}" + "{BACKSPACE 40}")
      if call.window_text() or exchange.window_text():
         raise RuntimeError("The entry fields did not clear")
      call.click_input()

   def offer(self, call, text, name=None):
      """CALL and the exchange TEXT typed over what TR4W filled in, then Enter, as
      an operator does. {prefilled, logged: the new row or None, said: what the
      main window shows that it did not before}."""
      self.clear_entry()
      call_field, exchange = entry_fields(self.main)
      count = len(contacts(self.database()))
      self.journal.perform("type " + call, lambda: call_field.type_keys(call))
      self.journal.perform("to the exchange without CW", lambda: call_field.type_keys("^{ENTER}"))
      time.sleep(0.8)
      prefilled = exchange.window_text()
      exchange.click_input()
      exchange.type_keys("{END}" + "{BACKSPACE 40}" + keys_for(text), with_spaces=True, pause=0.02)
      if exchange.window_text() != text:
         raise RuntimeError("The exchange box took " + repr(exchange.window_text()) + " for " + repr(text))
      before = set(self.texts().values())
      self.journal.perform("Enter", lambda: exchange.type_keys("{ENTER}"))
      time.sleep(1.5)
      rows = contacts(self.database())
      if len(rows) == count and not call_field.window_text():
         time.sleep(1.5)
         rows = contacts(self.database())
      ImageGrab.grab().save(self.output / ("offered-" + (name or call.replace("/", "-") + "-" + text.replace(" ", "-")) + ".png"))
      said = [value for value in self.texts().values() if value not in before]
      logged = None
      if len(rows) > count:
         logged = {key: value for key, value in rows[-1].items() if value not in (None, "", 0)}
      self.clear_entry()
      return {"prefilled": prefilled, "logged": logged, "said": said}

   # -- Preferences -----------------------------------------------------------
   def open(self):
      self.journal.perform("open Preferences", lambda: self.main.type_keys("^j"))
      # The "Save your changes" question has the same title, so bind the handle.
      prefs = self.app.window(title="TR4W Preferences", class_name="Window", visible_only=True)
      prefs.wait("visible enabled", timeout=10)
      self.prefs = self.app.window(handle=prefs.handle)
      return self.prefs

   def is_open(self):
      return self.prefs is not None and bool(win32gui.IsWindowVisible(self.prefs.handle))

   def find(self, term):
      """TERM's control, reached by the search box as an operator does."""
      return search_control(self.prefs, term, self.output, self.journal)

   def value(self, term):
      return self.find(term)[1]["value"]

   def type_over(self, control, text):
      """TEXT typed key by key over what CONTROL holds."""
      box = HwndWrapper(control.handle)
      box.set_focus()
      self.journal.perform("type " + repr(text), lambda: box.type_keys("{HOME}+{END}{DEL}" + keys_for(text),
         with_spaces=True, pause=0.02))
      if box.window_text() != text:
         raise RuntimeError("The box took " + repr(box.window_text()) + " for " + repr(text))

   def type_in(self, term, text):
      control, _ = self.find(term)
      self.type_over(control, text)
      return control

   def tick(self, term, wanted):
      control, seen = self.find(term)
      expect(seen["kind"] == "check", term + " is not a check box")
      if bool(seen["value"]) != wanted:
         self.journal.perform("toggle " + term, control.click_input)
      expect(bool(control.get_check_state()) == wanted, term + " did not change")

   def press(self, caption, answer="OK", wait=2.5):
      """Press a button of Preferences. Every box the program puts up is read,
      captured and answered; their texts, in order."""
      pid, handle, boxes = self.app.process, self.prefs.handle, []
      known = set(owned_windows(pid))
      self.journal.perform("press " + caption, self.prefs.child_window(title=caption, class_name="Button").click_input)
      deadline = time.monotonic() + wait
      while time.monotonic() < deadline:
         for box in new_windows(pid, known):
            boxes.append(window_body(self.app, box))
            ImageGrab.grab().save(self.output / ("box-%d-%d.png" % (len(list(self.output.glob("box-*.png"))), len(boxes))))
            dismiss(self.app, box, self.journal, (answer, "OK", "No", "Cancel"))
            deadline = time.monotonic() + wait
         if not win32gui.IsWindowVisible(handle):
            break
         time.sleep(0.15)
      return boxes

   def save_prefs(self, close=False, notice=None):
      """Save (and close): nothing may be said, or one box that holds NOTICE,
      and the window obeys."""
      boxes = self.press("Save and close" if close else "Save")
      wanted = 0 if notice is None else 1
      expect(len(boxes) == wanted and all(notice in box for box in boxes),
         "Save said: " + repr(boxes) + ("" if notice is None else ", not one box with " + repr(notice)))
      expect(self.is_open() != close, "After Save the window is " + ("still open" if close else "closed"))

   def cancel(self):
      """Cancel, answering No to "Save your changes"; what was asked."""
      boxes = self.press("Cancel", "No")
      expect(not self.is_open(), "Cancel left Preferences open: " + repr(boxes))
      return boxes

   # -- steps -------------------------------------------------------------------
   def step(self, name, action):
      super().step(name, action)
      if not self.steps[name]["ok"]:
         self.recover(name)
      return self.steps[name]["ok"]

   def recover(self, name):
      try:
         ImageGrab.grab().save(self.output / ("failed-" + name + ".png"))
         if self.app is None or not self.app.is_process_running():
            return
         for handle, (kind, _) in owned_windows(self.app.process).items():
            if kind == "#32770":
               dismiss(self.app, handle, self.journal, ("No", "Cancel", "OK"))
         if self.is_open():
            self.press("Cancel", "No")
      except Exception as error:
         self.steps[name]["recover_error"] = repr(error)

   def finish(self):
      """The run's result; the program is closed normally if it still runs."""
      if self.app is not None and self.app.is_process_running() and self.main is not None:
         self.step("close", self.close)
      self.save()
      return {"passed": not self.failures, "failures": self.failures,
         "pid": None if self.app is None else self.app.process, "note": "facts.json"}


def guarded(run, action):
   """ACTION() then the result; the program never outlives the case."""
   try:
      action()
      return run.finish()
   finally:
      run.save()
      if run.app is not None and run.app.is_process_running():
         run.app.kill()
