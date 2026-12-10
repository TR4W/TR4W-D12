"""4.x -> 5.1.16 "upgrade" captures, OPTION (c) (NY4I via the coordinator,
2026-12-09): NOT AN INSTALLER UPGRADE. The 5.1.16 installer needs an
administrator and gui-test is not one, so the host lays out a MADE-UP 4.x
folder in C:\\TR4W (placeholder tr4w.exe, settings\\tr4w.ini, a contest folder
with a .CFG and a .TRW) and copies the files extracted from the published
installer over it. Everything here runs as gui-test with no elevation.

Phases (each needs the host to have reset C:\\TR4W first, except -copy):
   bench-upgrade-enter    first start: the convert offer, Convert now, and
                          just Enter at the converter's 'Apply? [No]'.
   bench-upgrade-yes      first start: Convert now, Yes; what follows; New
                          Contest > Browse... the old .CFG in its own folder;
                          Settings > Program messages > Import from the .CFG.
   bench-upgrade-copy     after -yes: Browse... the same contest folder
                          copied to C:\\TR4W-OldContests (Documents is
                          redirected to the user's own folder on this guest).
   bench-upgrade-wizard   first start: Continue without converting, the
                          setup wizard, page 1's 'Find my old settings...'.
   bench-upgrade-regclear removes HKCU\\Software\\TR4W (absent before the job).

Every new top-level window is captured and its text recorded. Only an OK-only
notice is answered generically; any other unexpected question stops the phase.
"""

import json
import time
import winreg
from pathlib import Path

import win32gui
import win32process
from pywinauto import Application, Desktop
from pywinauto.keyboard import send_keys

from session import capture, close_normally, select_menu


INSTALL = Path(r"C:\TR4W")
EXE = INSTALL / "tr4w.exe"
CONTEST_DIR = "2026 CQ-WPX-CW W4TA"
CFG_NAME = "CQ-WPX-CW.CFG"
ORIGINAL_CFG = INSTALL / CONTEST_DIR / CFG_NAME
COPIED_CFG = Path(r"C:\TR4W-OldContests") / CONTEST_DIR / CFG_NAME
INI = INSTALL / "settings" / "tr4w.ini"
CONSOLE_CLASSES = {"ConsoleWindowClass", "CASCADIA_HOSTING_WINDOW_CLASS"}


class Recorder:
   """Numbered captures and a fact list for one phase."""

   def __init__(self, output, journal):
      self.output = output
      self.journal = journal
      self.count = 0
      self.facts = {"windows": [], "notes": []}
      self.handled = set()

   def shot(self, window, name):
      self.count += 1
      file = "%02d-%s.png" % (self.count, name)
      last = None
      for _attempt in range(4):
         try:
            capture(window, self.output / file)
            return file
         except Exception as error:
            last = error
            time.sleep(0.7)
      self.facts["notes"].append("capture failed for " + file + ": " + repr(last))
      return None

   def save(self):
      (self.output / "upgrade-facts.json").write_text(json.dumps(self.facts, indent=3, default=str), encoding="utf-8")


def top_windows():
   result = {}
   def visit(handle, _):
      if win32gui.IsWindowVisible(handle):
         result[handle] = win32gui.GetWindowText(handle)
      return True
   win32gui.EnumWindows(visit, None)
   return result


def describe(handle):
   record = {"handle": handle, "title": win32gui.GetWindowText(handle), "class": win32gui.GetClassName(handle),
      "pid": win32process.GetWindowThreadProcessId(handle)[1], "win32": [], "buttons": [], "uia": []}
   try:
      window = Desktop(backend="win32").window(handle=handle)
      for control in window.descendants():
         try:
            if not control.is_visible():
               continue
            text = control.window_text()
            if control.class_name() == "Button" and text.strip():
               record["buttons"].append(text.replace("&", ""))
            elif text.strip():
               record["win32"].append({"class": control.class_name(), "text": text})
         except Exception:
            continue
   except Exception as error:
      record["win32_error"] = repr(error)
   try:
      element = Desktop(backend="uia").window(handle=handle)
      for control in element.descendants():
         try:
            name = control.element_info.name
            kind = control.element_info.control_type
            if name and name.strip():
               record["uia"].append(kind + ": " + name)
               if kind == "Button" and name.replace("&", "") not in record["buttons"]:
                  record["buttons"].append(name.replace("&", ""))
         except Exception:
            continue
   except Exception as error:
      record["uia_error"] = repr(error)
   return record


def wrapper(handle):
   return Desktop(backend="win32").window(handle=handle)


def next_new_window(rec, baseline, timeout=30, want=None):
   """The next visible top-level window that was not there at BASELINE and
   has not been handled yet (any process: the converter's console is not
   TR4W's). want(record) narrows it."""
   deadline = time.monotonic() + timeout
   while time.monotonic() < deadline:
      for handle, title in top_windows().items():
         if handle in baseline or handle in rec.handled:
            continue
         record = describe(handle)
         if record["class"] in ("tooltips_class32", "HintWindow", "IME", "MSCTFIME UI"):
            rec.handled.add(handle)
            continue
         if want is None or want(record):
            return record
      time.sleep(0.25)
   return None


def wait_stable(handle, seconds=2.5, limit=20):
   """Until the window's image stops changing (a console printing its report)."""
   from window_capture import capture_window
   import hashlib
   previous = None
   still_since = time.monotonic()
   deadline = time.monotonic() + limit
   while time.monotonic() < deadline:
      try:
         wrapper(handle).set_focus()
         digest = hashlib.sha256(capture_window(handle).tobytes()).digest()
      except Exception:
         return
      if digest != previous:
         previous = digest
         still_since = time.monotonic()
      elif time.monotonic() - still_since >= seconds:
         return
      time.sleep(0.3)


def click_caption(handle, caption, rec, label):
   """Press the visible button whose caption (no '&') is CAPTION -- win32
   first, then UI Automation (an LCL dialog may draw its buttons)."""
   window = wrapper(handle)
   for control in window.descendants(class_name="Button"):
      if control.is_visible() and control.window_text().replace("&", "") == caption:
         rec.journal.perform(label, control.click_input)
         return
   element = Desktop(backend="uia").window(handle=handle)
   for control in element.descendants(control_type="Button"):
      if control.element_info.name.replace("&", "") == caption:
         rec.journal.perform(label, control.click_input)
         return
   raise RuntimeError("No button " + repr(caption) + " in " + repr(describe(handle)))


def body(record):
   return " ".join([item["text"] for item in record["win32"]] + record["uia"] + [record["title"]])


def log_window(rec, record, name, action):
   record = dict(record)
   record["shot"] = rec.shot(wrapper(record["handle"]), name)
   record["action"] = action
   rec.facts["windows"].append(record)
   rec.handled.add(record["handle"])
   rec.save()
   return record


def ensure_regkey(rec):
   """HKCU\\Software\\TR4W (default) = C:\\TR4W, as the old installer left it.
   Absent before this job (inventory); created here, removed by -regclear."""
   try:
      with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\TR4W") as key:
         value = winreg.QueryValueEx(key, "")[0]
         rec.facts["regkey_before_phase"] = value
         return
   except FileNotFoundError:
      pass
   except OSError:
      pass
   with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\TR4W") as key:
      winreg.SetValueEx(key, "", 0, winreg.REG_SZ, str(INSTALL))
   rec.facts["regkey_created"] = str(INSTALL)


def launch(rec, root, run_name):
   baseline = set(top_windows())
   app = rec.journal.perform("start C:\\TR4W\\tr4w.exe as a shortcut would (no arguments)",
      lambda: Application(backend="win32").start('"' + str(EXE) + '"', work_dir=str(INSTALL), wait_for_idle=False))
   run = Path(root) / "runs" / run_name
   run.mkdir(parents=True, exist_ok=True)
   (run / "owned-process.json").write_text(json.dumps({"pid": app.process, "executable": str(EXE)}), encoding="utf-8")
   rec.facts.setdefault("pids", []).append(app.process)
   return app, baseline


def console_step(rec, baseline, answer, name):
   """The converter's console: capture its report, then type ANSWER ('' is
   just Enter) and capture what it shows before it closes."""
   record = next_new_window(rec, baseline, timeout=30,
      want=lambda r: r["class"] in CONSOLE_CLASSES or "tr4wconvert" in r["title"].lower())
   if record is None:
      rec.facts["notes"].append("no converter console appeared")
      raise AssertionError("No converter console appeared")
   handle = record["handle"]
   rec.facts["console_handle"] = handle
   wait_stable(handle)
   log_window(rec, record, name + "-console-report", "typed " + repr(answer or "<Enter>"))
   rec.journal.perform("focus the console", lambda: wrapper(handle).set_focus())
   keys = (answer + "{ENTER}") if answer else "{ENTER}"
   rec.journal.perform("type " + repr(answer or "<Enter>") + " in the console", lambda: send_keys(keys))
   time.sleep(0.4)
   if win32gui.IsWindow(handle) and win32gui.IsWindowVisible(handle):
      rec.facts["console_after_answer_visible"] = True
      rec.shot(wrapper(handle), name + "-console-after-answer")
      # A window left open after the program ended (terminal setting) is
      # closed by the operator; record it.
      deadline = time.monotonic() + 8
      while time.monotonic() < deadline and win32gui.IsWindow(handle) and win32gui.IsWindowVisible(handle):
         time.sleep(0.25)
      rec.facts["console_still_open_after_8s"] = bool(win32gui.IsWindow(handle) and win32gui.IsWindowVisible(handle))
   else:
      rec.facts["console_after_answer_visible"] = False


def is_main(record):
   return record["title"].startswith("TR4W v") and "Open configuration file" not in record["title"]


def is_new_contest(record):
   return "Open configuration file or start a new contest" in record["title"]


def follow(rec, app, baseline, policy, until, timeout=40, label="w"):
   """Handle TR4W's windows in order until UNTIL(record) is met; return that
   record. POLICY(record) returns a button caption to press, or None for an
   unclassified window (captured, then the phase stops)."""
   deadline = time.monotonic() + timeout
   while time.monotonic() < deadline:
      if not app.is_process_running():
         rec.facts["notes"].append(label + ": TR4W exited")
         return None
      record = next_new_window(rec, baseline, timeout=2,
         want=lambda r: r["pid"] == app.process)
      if record is None:
         continue
      if until(record):
         log_window(rec, record, label + "-reached", "reached")
         return record
      choice = policy(record)
      if choice is None:
         log_window(rec, record, label + "-unclassified", "stopped")
         raise AssertionError(label + ": unclassified window: " + repr(record))
      log_window(rec, record, label + "-" + choice.lower().replace(" ", "-")[:20], "pressed " + choice)
      click_caption(record["handle"], choice, rec, label + ": press " + choice)
      time.sleep(0.6)
   raise AssertionError(label + ": target window not reached in time")


def ok_only(record):
   buttons = [b for b in record["buttons"] if b != "Close"]
   return buttons == ["OK"]


def standard_policy(wizard_answer):
   def policy(record):
      text = body(record)
      if "new installation" in text and "Setup Wizard" in text:
         return wizard_answer
      if ok_only(record):
         return "OK"
      if "Set value of MY GRID" in text and "Yes" in record["buttons"]:
         # Recorded and declined: the old ini's grid was not converted.
         return "No"
      return None
   return policy


def choose_in_file_dialog(rec, app, baseline, path, name):
   record = next_new_window(rec, baseline, timeout=15,
      want=lambda r: r["pid"] == app.process and r["class"] == "#32770")
   if record is None:
      raise AssertionError("No file dialog")
   dialog = wrapper(record["handle"])
   fields = [c for c in dialog.descendants(class_name="Edit") if c.is_visible() and c.is_enabled()]
   record["file_dialog_fields"] = [c.window_text() for c in fields]
   log_window(rec, record, name + "-file-dialog", "choose " + str(path))
   field = max(fields, key=lambda c: c.rectangle().top)
   rec.journal.perform("type the file name", lambda: field.set_edit_text(str(path)))
   buttons = [c for c in dialog.descendants(class_name="Button")
      if c.is_visible() and c.window_text().replace("&", "") in ("Open", "OK")]
   rec.journal.perform("press Open", buttons[0].click_input)
   time.sleep(0.8)


def import_contest(rec, app, startup, baseline, cfg, name):
   rec.journal.perform("press Browse...", lambda: click_caption(startup["handle"], "Browse...", rec, "Browse"))
   choose_in_file_dialog(rec, app, baseline, cfg, name)
   main = follow(rec, app, baseline, standard_policy(None), is_main, timeout=60, label=name)
   if main is None:
      raise AssertionError(name + ": no main window")
   time.sleep(2.0)
   window = Application(backend="win32").connect(process=app.process).window(handle=main["handle"])
   texts = [c.window_text() for c in window.descendants() if c.is_visible() and c.window_text().strip()]
   rec.facts[name + "_main_title"] = main["title"]
   rec.facts[name + "_main_texts"] = texts
   rec.shot(wrapper(main["handle"]), name + "-main-after-import")
   # Late notices after the main window (status-line messages are in the shot).
   policy = standard_policy(None)
   for index in range(8):
      later = next_new_window(rec, baseline, timeout=4, want=lambda r: r["pid"] == app.process)
      if later is None:
         break
      choice = policy(later)
      if choice is None:
         # A tool window (Function keys, Bandmap, ...) opening with the log.
         rec.handled.add(later["handle"])
         rec.facts.setdefault(name + "_tool_windows", []).append(later["title"])
         continue
      log_window(rec, later, name + "-late-%d" % index, "pressed " + choice)
      click_caption(later["handle"], choice, rec, choice + " on late window")
      time.sleep(0.8)
      rec.shot(wrapper(main["handle"]), name + "-main-after-late-%d" % index)
   return window


def program_messages_import(rec, app, main, baseline, cfg=ORIGINAL_CFG):
   select_menu(main, ["Settings", "Program messages"], rec.journal)
   chooser = next_new_window(rec, baseline, timeout=10,
      want=lambda r: r["pid"] == app.process and "Memory program function" in r["title"])
   if chooser is None:
      raise AssertionError("Program messages chooser did not open")
   log_window(rec, chooser, "messages-chooser", "Import")
   window = wrapper(chooser["handle"])
   buttons = [c for c in window.descendants(class_name="Button")
      if c.is_visible() and c.window_text().replace("&", "").startswith("Import messages")]
   if len(buttons) != 1:
      raise AssertionError("Import button not unique: " + repr(chooser["buttons"]))
   rec.journal.perform("press Import messages...", buttons[0].click_input)
   time.sleep(0.8)
   choose_in_file_dialog(rec, app, baseline, cfg, "messages")
   preview = next_new_window(rec, baseline, timeout=15,
      want=lambda r: r["pid"] == app.process and r["title"].startswith("Import messages from"))
   if preview is None:
      # A .CFG with no message lines may answer with a notice, or nothing.
      other = next_new_window(rec, baseline, timeout=3, want=lambda r: r["pid"] == app.process)
      if other is not None:
         log_window(rec, other, "messages-no-preview-window", "recorded")
         if ok_only(other):
            click_caption(other["handle"], "OK", rec, "OK")
      rec.facts["messages_preview"] = "none"
      rec.shot(main, "messages-main-no-preview")
      return
   wait_stable(preview["handle"], seconds=1.0, limit=6)
   log_window(rec, preview, "messages-import-preview", "Import selected")
   click_caption(preview["handle"], "Import selected", rec, "press Import selected")
   time.sleep(1.0)
   after = next_new_window(rec, baseline, timeout=3, want=lambda r: r["pid"] == app.process)
   if after is not None:
      log_window(rec, after, "messages-after-import-window", "recorded")
      if ok_only(after):
         click_caption(after["handle"], "OK", rec, "OK")
   rec.shot(main, "messages-main-after-import")
   # Look at the CQ bank: Program messages, then C.
   select_menu(main, ["Settings", "Program messages"], rec.journal)
   chooser = next_new_window(rec, baseline, timeout=10,
      want=lambda r: r["pid"] == app.process and "Memory program function" in r["title"])
   if chooser is None:
      raise AssertionError("Program messages chooser did not reopen")
   rec.handled.add(chooser["handle"])
   rec.journal.perform("press C (CQ bank)", lambda: wrapper(chooser["handle"]).type_keys("c"))
   bank = next_new_window(rec, baseline, timeout=10, want=lambda r: r["pid"] == app.process)
   if bank is not None:
      wait_stable(bank["handle"], seconds=1.0, limit=6)
      log_window(rec, bank, "messages-cq-bank-after-import", "Escape")
      rec.journal.perform("close the CQ bank", lambda: wrapper(bank["handle"]).type_keys("{ESC}"))
      time.sleep(0.5)
   for handle in list(top_windows()):
      if handle == chooser["handle"] and win32gui.IsWindowVisible(handle):
         rec.journal.perform("close the chooser", lambda: wrapper(handle).type_keys("{ESC}"))
   time.sleep(0.5)


def exit_from_new_contest(rec, app, startup):
   click_caption(startup["handle"], "Cancel", rec, "Cancel New Contest")
   app.wait_for_process_exit(timeout=30)


def phase_enter(rec, app, baseline):
   offer = follow(rec, app, baseline, lambda r: None, lambda r: "Convert now" in r["buttons"], label="offer")
   click_caption(offer["handle"], "Convert now", rec, "press Convert now")
   console_step(rec, baseline, "", "enter")
   startup = follow(rec, app, baseline, standard_policy("No"), is_new_contest, timeout=60, label="after-enter")
   if startup is not None:
      exit_from_new_contest(rec, app, startup)


def phase_yes(rec, app, baseline, root, run_name):
   offer = follow(rec, app, baseline, lambda r: None, lambda r: "Convert now" in r["buttons"], label="offer")
   click_caption(offer["handle"], "Convert now", rec, "press Convert now")
   console_step(rec, baseline, "Yes", "yes")
   startup = follow(rec, app, baseline, standard_policy("No"), is_new_contest, timeout=60, label="after-yes")
   if startup is None:
      # The program ended (a restart asked for?): start it again, as an operator would.
      rec.facts["restarted_after_convert"] = True
      app, baseline2 = launch(rec, root, run_name)
      baseline |= baseline2
      startup = follow(rec, app, baseline, standard_policy("No"), is_new_contest, timeout=60, label="restart")
   main = import_contest(rec, app, startup, baseline, ORIGINAL_CFG, "import-original")
   rec.facts["app"] = app
   program_messages_import(rec, app, main, baseline)
   close_normally(app, main, rec.journal)


def phase_import(rec, app, baseline, cfg=ORIGINAL_CFG):
   """Questions 6 and 7 without the converter (Defender blocks tr4wconvert.exe
   on this guest, Win32 error 225): Continue without converting, the
   wizard offer declined, then the old .CFG through Browse... and the
   message import."""
   offer = follow(rec, app, baseline, lambda r: None, lambda r: "Convert now" in r["buttons"], label="offer")
   click_caption(offer["handle"], "Continue without converting", rec, "press Continue without converting")
   startup = follow(rec, app, baseline, standard_policy("No"), is_new_contest, timeout=60, label="skip")
   if startup is None:
      raise AssertionError("New Contest not reached")
   main = import_contest(rec, app, startup, baseline, cfg, "import-original")
   program_messages_import(rec, app, main, baseline, cfg)
   close_normally(app, main, rec.journal)


def phase_copy(rec, app, baseline):
   offer = follow(rec, app, baseline, lambda r: None, lambda r: "Convert now" in r["buttons"], label="offer")
   click_caption(offer["handle"], "Continue without converting", rec, "press Continue without converting")
   startup = follow(rec, app, baseline, standard_policy("No"), lambda r: is_new_contest(r) or is_main(r),
      timeout=60, label="start")
   if is_main(startup):
      rec.facts["notes"].append("the program opened the last log directly; New Contest via File menu not attempted")
      raise AssertionError("Main window instead of New Contest")
   main = import_contest(rec, app, startup, baseline, COPIED_CFG, "import-copy")
   close_normally(app, main, rec.journal)


def phase_wizard(rec, app, baseline):
   offer = follow(rec, app, baseline, lambda r: None, lambda r: "Convert now" in r["buttons"], label="offer")
   click_caption(offer["handle"], "Continue without converting", rec, "press Continue without converting")
   wizard = follow(rec, app, baseline, standard_policy("Yes"), lambda r: r["title"] == "TR4W setup",
      timeout=60, label="to-wizard")
   if wizard is None:
      raise AssertionError("The wizard did not open")
   click_caption(wizard["handle"], "Find my old settings...", rec, "press Find my old settings...")
   time.sleep(0.8)
   choose_in_file_dialog(rec, app, baseline, INI, "find")
   # tr4wconvert.exe is not on this guest (Defender quarantines it; it is left
   # out of the copied files), so record whatever TR4W shows instead of a
   # console: notices are captured and OK'd until nothing new appears.
   for index in range(4):
      later = next_new_window(rec, baseline, timeout=6,
         want=lambda r: r["pid"] == app.process or r["class"] in CONSOLE_CLASSES)
      if later is None:
         break
      log_window(rec, later, "find-after-pick-%d" % index, "recorded")
      if ok_only(later):
         click_caption(later["handle"], "OK", rec, "OK")
         time.sleep(0.8)
      else:
         break
   if win32gui.IsWindow(wizard["handle"]) and win32gui.IsWindowVisible(wizard["handle"]):
      rec.facts["wizard_after_find"] = describe(wizard["handle"])
      rec.shot(wrapper(wizard["handle"]), "find-wizard-page1-after-convert")
      click_caption(wizard["handle"], "Cancel", rec, "Cancel the wizard")
      time.sleep(0.8)
   startup = follow(rec, app, baseline, standard_policy("No"), is_new_contest, timeout=40, label="after-wizard")
   if startup is not None:
      exit_from_new_contest(rec, app, startup)


def regclear(rec):
   try:
      with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\TR4W") as key:
         rec.facts["regkey_at_clear"] = winreg.QueryValueEx(key, "")[0]
         subkeys = []
         index = 0
         while True:
            try:
               subkeys.append(winreg.EnumKey(key, index))
               index += 1
            except OSError:
               break
         values = []
         index = 0
         while True:
            try:
               values.append(winreg.EnumValue(key, index)[:2])
               index += 1
            except OSError:
               break
      rec.facts["regkey_subkeys"] = subkeys
      rec.facts["regkey_values"] = values
      if subkeys:
         raise AssertionError("HKCU\\Software\\TR4W has subkeys; not removed: " + repr(subkeys))
      winreg.DeleteKey(winreg.HKEY_CURRENT_USER, r"Software\TR4W")
      rec.facts["regkey_removed"] = True
   except FileNotFoundError:
      rec.facts["regkey_removed"] = "absent"


def run(root, run_name, output, journal, phase):
   rec = Recorder(output, journal)
   rec.facts["phase"] = phase
   rec.facts["label"] = "NOT AN INSTALLER UPGRADE: made-up 4.x folder + 5.1.16 files copied over it"
   app = None
   try:
      if phase == "bench-upgrade-regclear":
         regclear(rec)
         return {"passed": True, "note": "registry cleared"}
      ensure_regkey(rec)
      app, baseline = launch(rec, root, run_name)
      if phase == "bench-upgrade-enter":
         phase_enter(rec, app, baseline)
      elif phase == "bench-upgrade-yes":
         phase_yes(rec, app, baseline, root, run_name)
      elif phase == "bench-upgrade-import":
         phase_import(rec, app, baseline)
      elif phase == "bench-upgrade-import-ww":
         # The user's own 4.151 contest (copied): CQ WW SSB, NY4I.
         phase_import(rec, app, baseline, INSTALL / "2026 CQ-WW-SSB NY4I" / "CQ-WW-SSB.CFG")
      elif phase == "bench-upgrade-copy":
         phase_copy(rec, app, baseline)
      elif phase == "bench-upgrade-wizard":
         phase_wizard(rec, app, baseline)
      else:
         raise ValueError(phase)
      return {"passed": True, "note": "Capture job; see upgrade-facts.json"}
   except BaseException:
      try:
         for handle in top_windows():
            if handle not in rec.handled:
               pid = win32process.GetWindowThreadProcessId(handle)[1]
               if app is not None and pid == app.process:
                  log_window(rec, describe(handle), "at-failure", "left")
      except Exception as error:
         rec.facts["notes"].append("failure capture: " + repr(error))
      # A converter still waiting at 'Apply? [No]' is answered with Enter, its
      # default No, so it ends having written nothing.
      console = rec.facts.get("console_handle")
      if console and win32gui.IsWindow(console) and win32gui.IsWindowVisible(console):
         try:
            wrapper(console).set_focus()
            send_keys("{ENTER}")
            rec.facts["notes"].append("failure: answered the open converter with Enter (No)")
         except Exception as error:
            rec.facts["notes"].append("could not answer the converter: " + repr(error))
      for pid in rec.facts.get("pids", []):
         try:
            owned = Application(backend="win32").connect(process=pid)
            if owned.is_process_running():
               owned.kill()
         except Exception:
            pass
      raise
   finally:
      rec.facts.pop("app", None)
      rec.save()
