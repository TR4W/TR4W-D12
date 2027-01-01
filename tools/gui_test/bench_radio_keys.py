"""Ctrl-Alt-1 and Ctrl-Alt-2 open the settings of Radio 1 and Radio 2 (issue 599).

   bench-radio-keys   The profile holds two radios, in the other order than the list, connected to
                      nothing. Each key opens the editor on its own radio; the right Alt key with
                      Ctrl (AltGr on a European keyboard) opens nothing; with no Radio 2 in the
                      profile, Ctrl-Alt-2 shows the Radios page alone. The keys work from Preferences
                      too, except over unsaved changes.
"""

import time

import win32api
import win32con

from bench_dx_party import seed_call
from bench_parks398 import expect
from prefs_run import PrefsRun, guarded
from session import capture

CONTEST = "CWOps CW Open"
PROFILE = "RADIO KEYS"
EDITOR = "Radio"


def radio(name):
   return {"id": "{" + name + "}", "name": name, "registryId": "K3", "transport": "SERIAL", "controlPort": "NONE"}


def two_radios(data):
   data["radios"] = [radio("ALPHA"), radio("BRAVO")]
   profile = {"name": PROFILE, "radio1Id": "{BRAVO}", "radio2Id": "{ALPHA}", "radio1": "BRAVO", "radio2": "ALPHA",
      "cwOutput1": "NONE", "cwOutput2": "NONE", "cwOutput1Id": "", "cwOutput2Id": "",
      "defaultActiveSlot": 1, "connectAtStartup": False}
   data["profiles"] = [profile]
   data.setdefault("general", {})["activeProfile"] = PROFILE


def chord(alt, digit):
   """Ctrl, ALT (the left or the right key) and DIGIT, as a keyboard sends them."""
   extended = win32con.KEYEVENTF_EXTENDEDKEY if alt == win32con.VK_RMENU else 0
   keys = ((win32con.VK_LCONTROL, 0), (alt, extended), (ord(digit), 0))
   for key, flags in keys:
      win32api.keybd_event(key, win32api.MapVirtualKey(key, 0), flags, 0)
      time.sleep(0.05)
   for key, flags in reversed(keys):
      win32api.keybd_event(key, win32api.MapVirtualKey(key, 0), flags | win32con.KEYEVENTF_KEYUP, 0)
      time.sleep(0.05)


def steps(run):
   def editor():
      found = [w for w in run.app.windows() if w.is_visible() and w.window_text() == EDITOR]
      return found[0] if found else None

   def preferences():
      found = [w for w in run.app.windows() if w.is_visible() and w.window_text() == "TR4W Preferences"]
      expect(len(found) == 1, "Preferences is not open")
      return found[0]

   def press(alt, digit, window=None):
      (window or run.main).set_focus()
      time.sleep(0.3)
      run.journal.perform("Ctrl + " + ("right" if alt == win32con.VK_RMENU else "left") + " Alt + " + digit,
         lambda: chord(alt, digit))
      time.sleep(1.5)

   def opens(digit, name, window=None):
      press(win32con.VK_LMENU, digit, window)
      window = editor()
      expect(window is not None, "No radio editor after Ctrl-Alt-" + digit)
      capture(window, run.output / ("editor-" + digit + ".png"))
      edits = sorted(window.descendants(class_name="Edit"), key=lambda c: c.rectangle().top)
      shown = edits[0].window_text()
      expect(shown == name, "Ctrl-Alt-" + digit + " opened " + repr(shown) + ", not " + name)
      window.close()
      time.sleep(0.8)
      expect(editor() is None, "The editor did not close")
      return shown

   def unsaved():
      run.open()
      run.tick("WSJT-X ENABLED", True)
      press(win32con.VK_LMENU, "1", preferences())
      capture(preferences(), run.output / "unsaved.png")
      expect(editor() is None, "An editor opened over unsaved changes")
      return "nothing opened"

   def right_alt():
      press(win32con.VK_RMENU, "1")
      press(win32con.VK_RMENU, "2")
      expect(editor() is None, "The right Alt key opened the radio editor")
      return "nothing opened"

   def no_radio_two():
      run.close()

      def one_radio(data):
         data["profiles"][0].update(radio2Id="", radio2="")

      run.seed(one_radio)
      run.open_log(may_warn=True)
      press(win32con.VK_LMENU, "2")
      capture(preferences(), run.output / "no-radio-two.png")
      expect(editor() is None, "An editor opened for an empty slot")
      return "the page alone"

   if run.step("start", lambda: run.create_log(CONTEST, "NY4I", ("TOM",), may_warn=True)):
      run.step("right-alt", right_alt)
      run.step("radio-1", lambda: opens("1", "BRAVO"))
      run.step("radio-2", lambda: opens("2", "ALPHA"))
      run.step("from-preferences-1", lambda: opens("1", "BRAVO", preferences()))
      run.step("from-preferences-2", lambda: opens("2", "ALPHA", preferences()))
      run.step("no-radio-2", no_radio_two)
      run.step("unsaved", unsaved)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call("NY4I"))
   job.seed(two_radios)
   return guarded(job, lambda: steps(job))
