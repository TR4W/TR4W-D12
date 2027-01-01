"""The station's Cabrillo defaults and a contest's own values; the rotator presets.

   bench-header-presets   (327) Preferences > Contest > Cabrillo headings: a CLUB typed there is
                          stored, a new log gets it, and a later change of the default does not
                          reach that log. (462) The presets window: a label without a value is
                          refused, a labeled one is stored and its button shows the label.
   The boxes are found by the caption Windows reads for them, the window above each (issue 278).
"""

import time

import win32gui
from pywinauto.controls.hwndwrapper import HwndWrapper

from bench_adif_dx import send_florida
from bench_dx_party import seed_call
from bench_parks398 import expect
from preferences_audit import select_page
from prefs_run import PrefsRun, guarded
from session import capture, select_menu

CABRILLO_PAGE = 46
GW_HWNDPREV = 3
CONTEST = "ARRL RTTY Roundup"


def caption_above(handle):
   """The caption Windows names HANDLE from. The edit of a combo box stands inside
   the box, so that the caption is above the box."""
   text = win32gui.GetWindowText(win32gui.GetWindow(handle, GW_HWNDPREV) or 0)
   if not text and "ComboBox" in win32gui.GetClassName(win32gui.GetParent(handle)):
      text = win32gui.GetWindowText(win32gui.GetWindow(win32gui.GetParent(handle), GW_HWNDPREV) or 0)
   return text


def box_named(window, name):
   """The edit of WINDOW whose caption window says NAME."""
   named = {c.handle: caption_above(c.handle) for c in window.descendants(class_name="Edit")}
   found = [handle for handle, text in named.items() if text == name]
   expect(len(found) == 1, str(len(found)) + " boxes are named " + repr(name) + ": " + repr(sorted(named.values())))
   return HwndWrapper(found[0])


def preset_boxes(window):
   """The boxes of the presets grid in reading order: label 1, value 1, label 2..."""
   boxes = sorted([c for c in window.descendants(class_name="Edit")], key=lambda c: (c.rectangle().top, c.rectangle().left))
   expect(len(boxes) == 16, str(len(boxes)) + " boxes in the presets window")
   return boxes


def steps(run):
   def create():
      return run.create_log(CONTEST, "NY4I", prepare=lambda startup: send_florida(startup, run.journal), may_warn=True)

   def set_club(text, shot):
      run.open()
      select_page(run.prefs, run.log, CABRILLO_PAGE)
      time.sleep(0.5)
      capture(run.prefs, run.output / (shot + ".png"))
      transmitter = box_named(run.prefs, "CATEGORY-TRANSMITTER").window_text()
      expect(transmitter == "", "CATEGORY-TRANSMITTER shows " + repr(transmitter))
      box = box_named(run.prefs, "CLUB")
      before = box.window_text()
      run.type_over(box, text)
      run.save_prefs(close=True)
      return before

   def defaults():
      expect(set_club("TEST CLUB ONE", "cabrillo-page") == "", "CLUB was not blank")
      return run.config_rows("CABRILLO_CLUB")

   def new_log():
      run.start_another()
      create()
      held = run.config_rows("CABRILLO_CLUB")
      expect(held == {"CABRILLO_CLUB": "TEST CLUB ONE"}, "The new log holds " + repr(held))
      set_club("TEST CLUB TWO", "cabrillo-page-again")
      held = run.config_rows("CABRILLO_CLUB")
      expect(held == {"CABRILLO_CLUB": "TEST CLUB ONE"}, "After the default changed the log holds " + repr(held))
      return held

   def presets():
      select_menu(run.main, ["Windows", "Rotator"], run.journal)
      rotator = run.app.window(title="Rotator", visible_only=True)
      rotator.wait("visible", timeout=10)
      capture(rotator, run.output / "rotator-before.png")
      edit, = [c for c in rotator.descendants(class_name="Button") if c.window_text().startswith("Edit")]
      run.journal.perform("edit the presets", edit.click_input)
      title = "Rotator Presets"
      time.sleep(1)
      window, = [w for w in run.app.windows() if w.is_visible() and "reset" in w.window_text()]
      title = window.window_text()
      window = run.app.window(handle=window.handle)
      run.type_over(preset_boxes(window)[0], "Australia (VK)")
      capture(window, run.output / "presets-label-only.png")
      window.child_window(title="OK", class_name="Button").click_input()
      time.sleep(0.8)
      said = [w for w in run.app.windows() if w.is_visible() and w.handle not in (window.handle, run.main.handle, rotator.handle)
         and w.class_name() == "#32770"]
      expect(len(said) == 1, "A label without a value was not refused once: " + repr([w.window_text() for w in said]))
      text = " ".join(c.window_text() for c in said[0].descendants())
      capture(run.app.window(handle=said[0].handle), run.output / "presets-refused.png")
      said[0].type_keys("{ENTER}")
      time.sleep(0.5)
      run.type_over(preset_boxes(window)[1], "VK")
      capture(window, run.output / "presets-filled.png")
      window.child_window(title="OK", class_name="Button").click_input()
      time.sleep(0.8)
      capture(rotator, run.output / "rotator-after.png")
      shown = [c.window_text() for c in rotator.descendants(class_name="Button")]
      expect(any("Australia" in each for each in shown), "No button shows the label: " + repr(shown))
      return {"title": title, "refused": text, "buttons": shown}

   if run.step("start", create):
      run.step("defaults", defaults)
      if run.step("new-log", new_log):
         run.step("presets", presets)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call("NY4I"))
   return guarded(job, lambda: steps(job))
