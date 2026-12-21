"""NY4I 2026-12-10: the FIRST call gets no call-history prefill (MCD-QSO-PARTY).

Phase bench-mcd-prefill, starting with no contest log:
  1. New Contest: Marconi Club A.R.I. Loano QSO Party Day, station IZ1ZZZ
     (made up), OK.
  2. A synthetic call history file in the run folder (made-up Italian calls
     only; "!!Order!!,Call,Exch1"), and through Preferences USE CALL HISTORY
     FILE on and CALL HISTORY FILENAME = that file. Save, close normally.
  3. Reopen the log (the file is read at contest load), then the scripted
     cases below (bench_enter.run_script; each is reset with Escape). Facts in
     enter-mcd-prefill.json, the same shape as the Enter map's.

Observation only: no radio, no keyer (the CPU keyer has no line).
"""

import json
import time
from pathlib import Path

from session import capture, close_normally, launch

import bench_enter
from bench_enter import Observer, run_script, set_up, op_mode, apply_preferences
from bench_mcd_ok import edits, type_into, click_contest, club_box, ok_button
from contest_logs import logs_in

STATION = "IZ1ZZZ"
HISTORY = [("IZ1ABC", "MC9001"), ("IZ1ABF", "MC9002"), ("IZ1ABH", "MC9003"),
   ("IZ1ABK", "MC9004"), ("IZ1ABM", "MC9005"), ("IZ1ABP", "MC9006")]
MAIN_TITLE = r"TR4W v.*"

# (label, S&P?, tokens). "key:" sends pywinauto keys and observes after 2 s.
CASES = [
   ("control-right-first", False, ["call:IZ1ABH", "enter", "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
   ("cq-edit-part", False, ["call:IZ1ABD", "enter", "key:{UP}", "key:{END}{BACKSPACE}C", "enter",
      "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
   ("cq-select-all-retype", False, ["call:IZ1ABG", "enter", "key:{UP}", "key:{HOME}+{END}IZ1ABF", "enter",
      "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
   ("sp-edit-part", True, ["call:IZ1ABJ", "enter", "key:{UP}", "key:{END}{BACKSPACE}K", "enter",
      "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
   ("sp-select-all-retype", True, ["call:IZ1ABN", "enter", "key:{UP}", "key:{HOME}+{END}IZ1ABM", "enter",
      "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
   ("sp-control-right-first", True, ["call:IZ1ABP", "enter", "key:{SPACE}", "key:{TAB}", "enter", "enter"]),
]


def wait_main(app, journal):
   main = app.window(title_re=MAIN_TITLE, visible_only=True)
   journal.perform("wait for main window", lambda: main.wait("visible", timeout=30))
   main = app.window(handle=main.handle)
   time.sleep(2.0)
   # The MY GRID question is the only window answered (No), as elsewhere.
   for window in app.windows():
      if window.is_visible() and window.class_name() == "#32770":
         texts = " ".join(c.window_text() for c in window.descendants())
         if "MY GRID" in texts:
            buttons = [c for c in window.descendants(class_name="Button") if c.window_text().replace("&", "") == "No"]
            journal.perform("answer No to MY GRID", buttons[0].click_input)
   return main


def create(app, journal, facts):
   startup = app.window(title_re=r".*Open configuration file or start a new contest")
   journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
   find, call, _ = edits(startup)
   type_into(find, "", journal, "search box")
   type_into(call, STATION, journal, "call box")
   click_contest(startup, "Marconi Club", journal)
   time.sleep(1.0)
   if not ok_button(startup).is_enabled():
      box = club_box(startup)
      facts["ok_needed_club_box"] = True
      journal.perform("tick the club box (OK was disabled)", box.click_input)
      time.sleep(0.5)
   journal.perform("press OK", lambda: ok_button(startup).click_input())
   return wait_main(app, journal)


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run = root / "runs" / run_name
   facts = {"phase": phase}
   history = run / "CallHistoryFiles" / "MCD-QSO-PARTY.txt"
   history.parent.mkdir(parents=True, exist_ok=True)
   history.write_text("!!Order!!,Call,Exch1\r\n" + "".join(call + "," + number + "\r\n"
      for call, number in HISTORY), encoding="ascii")
   app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
   main = create(app, journal, facts)
   facts["title_after_create"] = main.window_text()
   preferences = {"setup": []}
   apply_preferences(app, main, [("USE CALL HISTORY FILE", 1), ("CALL HISTORY FILENAME", str(history))],
      output, journal, preferences)
   facts["preferences"] = preferences["setup"]
   close_normally(app, main, journal)
   databases = list(logs_in(run, "*.db"))
   if len(databases) != 1:
      raise RuntimeError("Expected one MCD log, found " + repr(databases))
   app = journal.perform("reopen the MCD log", lambda: launch(root, run_name, databases[0].name))
   (run / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   main = wait_main(app, journal)
   log = run / "tr4w.log"
   facts["call_history_log"] = [line for line in log.read_bytes().replace(b"\0", b"").decode("latin-1").splitlines()
      if "[CallHistory]" in line][-6:]
   observer = Observer(app, main, databases[0], log, output, "mcd-prefill", journal)
   observer.facts["setup_facts"] = facts
   capture(main, output / "start.png")
   for label, sp, tokens in CASES:
      if sp and op_mode(main) == "CQ":
         set_up(app, main, observer, ["sp"], journal)
      run_script(observer, label, tokens)
   observer.save()
   close_normally(app, main, journal)
   return {"passed": True, "failures": [], "pid": app.process,
      "note": "Observation only; facts in enter-mcd-prefill.json"}
