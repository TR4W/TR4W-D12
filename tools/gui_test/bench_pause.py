"""Pause brings the main window back with the caret where it was (issue 1).

   bench-pause   from a tool window lying over the main window, with the caret last in the
                 call field and last in the exchange field, and with a call half typed.
"""

import time

import win32gui

from bench_adif_dx import send_florida
from bench_dx_party import seed_call
from bench_parks398 import expect
from preferences_audit import focus_info
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import capture

HOME = "NY4I"


def steps(run):
   def start():
      return run.create_log("ARRL RTTY Roundup", HOME, prepare=lambda startup: send_florida(startup, run.journal), may_warn=True)

   def back_to(name, index):
      fields = entry_fields(run.main)
      fields[index].click_input()
      if index == 0:
         fields[0].type_keys("W1")
      time.sleep(0.3)
      tool = run.app.window(title="Function keys")
      main = run.main.rectangle()
      # Over the entry fields, as an operator may have left it.
      run.journal.perform("lay a tool window over the main window",
         lambda: win32gui.SetWindowPos(tool.handle, 0, main.left + 60, main.bottom - 140, 0, 0, 0x0001))
      run.journal.perform("click the tool window's title", lambda: tool.click_input(coords=(60, 12)))
      time.sleep(0.4)
      expect(win32gui.GetForegroundWindow() == tool.handle, "The tool window never had the keyboard")
      capture(run.main, run.output / (name + "-before.png"))
      run.journal.perform("Pause", lambda: tool.type_keys("{VK_PAUSE}", set_foreground=False))
      time.sleep(0.6)
      capture(run.main, run.output / (name + "-after.png"))
      expect(win32gui.GetForegroundWindow() == run.main.handle, "The main window is not in front")
      expect(focus_info(run.main).get("handle") == fields[index].handle, "The caret is not in the field it left")
      over = win32gui.WindowFromPoint(((fields[index].rectangle().left + fields[index].rectangle().right) // 2,
         (fields[index].rectangle().top + fields[index].rectangle().bottom) // 2))
      expect(over == fields[index].handle, "Something still lies over the entry field")
      return fields[0].window_text()

   if run.step("start", start):
      run.step("call-field", lambda: expect(back_to("call", 0) == "W1", "The half-typed call was lost"))
      run.step("exchange-field", lambda: back_to("exchange", 1))


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   return guarded(job, lambda: steps(job))
