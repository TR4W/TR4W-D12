"""ARRL 10-Meter Contest before NY4I operates it (2026-12-10). OBSERVATION ONLY,
like bench_enter: a phase passes unless the driver fails or the program dies.

Each phase starts with no contest log (run_suite.NO_DATABASE_CASES):
  1. New Contest: ARRL 10-Meter Contest, station K4ZZQ (made up), the
     "I am in North America" box ticked, MY STATE/PROV = FL, OK. OK's enabled
     state and the dialog's OCR are recorded at each step.
  2. A synthetic call history file (made-up calls; "!!Order!!,Call,Exch1",
     Exch1 = state/province), through Preferences USE CALL HISTORY FILE and
     CALL HISTORY FILENAME. Close; reopen (the file is read at contest load).
  3. Scripted cases (bench_enter.run_script; Escape reset after each). What
     was keyed comes from tr4w.log (CrypticCWString / AddStringToBuffer).
  4. File > Export ADIF and Cabrillo (bench_exports.run_export), kept.
  5. Every qso row, all columns, in arrl10-rows.json.

No radio, no keyer (bench_enter.prepare_settings refuses otherwise).
"""

import json
import shutil
import sqlite3
import time
from contextlib import closing
from pathlib import Path

from session import capture, close_normally, launch
from input_ui import ocr
from fixture_data import contacts

import bench_enter
from bench_enter import Observer, run_script, set_up, op_mode, apply_preferences, prepare_settings
from bench_mcd_ok import edits, type_into, click_contest, club_box, ok_button, contest_list
from contest_logs import logs_in

STATION = "K4ZZQ"
STATE = "FL"
MAIN_TITLE = r"TR4W v.*"
HISTORY = [
   ("K1XAA", "ME"), ("W5XAC", "TX"), ("K1XAG", "ME"), ("K1XAH", "NH"), ("K1XAJ", "VT"), ("K1XAK", "RI"),
   ("W5XAL", "TX"), ("W5XAN", "TX"), ("W5XAQ", "TX"), ("VE3XAD", "ON"),
   ("K1XBG", "ME"), ("K1XBH", "NH"), ("W5XBL", "TX"), ("W5XBN", "TX"), ("K1XBJ", "VT"), ("K1XBK", "RI"),
   ("K1XCG", "ME"), ("K1XCH", "NH"), ("W5XCL", "TX"), ("W5XCN", "TX")]

E, F = "enter", "clickcall"


def fix(position, char):
   """Partial correction: Home, Right to the character, Delete, type the new one."""
   return "key:{HOME}" + "{RIGHT}" * position + "{DELETE}" + char


# (label, S&P?, tokens)
CW_LOGGING = [
   # Logging and points: W with history state, VE, DX with serial, W typed state.
   ("log-w-history", False, ["call:K1XAA", E, E]),
   ("log-ve-history", False, ["call:VE3XAD", E, E]),
   ("log-dx-serial", False, ["call:DL1XAB", E, "exch:123", E]),
   ("log-w-typed", False, ["call:W5XZZ", E, "exch:GA", E]),
   ("log-dx2-serial", False, ["call:JA1XAB", E, "exch:7", E]),
]
PHONE_LOGGING = [
   # The same typed calls on phone: not a dupe across modes.
   ("ph-w-typed-cw-call", False, ["call:W5XZZ", E, "exch:GA", E]),
   ("ph-dx-serial-cw-call", False, ["call:DL1XAB", E, "exch:45", E]),
   ("ph-w-history-cw-call", False, ["call:K1XAA", E, E]),
]
CW_CORRECTIONS = [
   ("cq-unknown-to-history", False, ["call:W5XAX", E, F, fix(4, "C"), E, E]),       # -> W5XAC TX
   ("cq-stale-prefill", False, ["call:K1XAG", E, F, fix(4, "H"), E, E]),            # ME -> NH
   ("cq-typed-then-call", False, ["call:K1XAJ", E, "exch:CT", F, fix(4, "K"), E, E]),  # typed CT, RI in history
   ("cq-us-to-dx-prefill", False, ["call:W5XAL", E, F, fix(0, "F"), E, E]),         # TX prefill, -> F5XAL
   ("cq-dx-to-us-typed", False, ["call:F5XAN", E, "exch:25", F, fix(0, "W"), E, E]),  # 25 typed, -> W5XAN (TX)
   ("cq-us-to-dx-typed", False, ["call:W5XAQ", E, "exch:TX", F, fix(0, "F"), E, E]),  # typed TX, -> F5XAQ
   ("sp-stale-prefill", True, ["call:K1XCG", E, F, fix(4, "H"), E, E]),             # ME -> NH
   ("sp-us-to-dx-prefill", True, ["call:W5XCL", E, F, fix(0, "F"), E, E]),          # TX prefill -> F5XCL
   ("sp-dx-to-us-typed", True, ["call:F5XCN", E, "exch:31", F, fix(0, "W"), E, E]),  # 31 typed -> W5XCN
]

CW_MORE = [
   ("bad-exchange-w", False, ["call:W5XZY", E, "exch:5Q9", E, E]),
   ("bad-exchange-dx", False, ["call:DL1XZY", E, "exch:ABC", E, E]),
   ("esc-in-exchange", False, ["call:W5XZX", E, "exch:GA", "esc", E, E]),
   ("esc-in-call", False, ["call:W5XZW", E, F, "esc", E]),
   ("erase-retype", False, ["call:K1XZV", E, "exch:CT", "key:{END}", F, "key:{END}{BACKSPACE}{BACKSPACE}"
      "{BACKSPACE}{BACKSPACE}{BACKSPACE}W5XAC", E, E]),
   ("txon", False, ["call:TXON", E]),
   ("txoff", False, ["call:TXOFF", E]),
]

AUTOSEND = [
   ("autosend-stale-prefill", False, ["call:K1XBG", E, F, fix(4, "H"), E, E]),     # ME -> NH
   ("autosend-us-to-dx", False, ["call:W5XBL", E, F, fix(0, "F"), E, E, E]),        # -> F5XBL
]

PHONE_CORRECTIONS = [
   ("ph-w-history", False, ["call:K1XAA", E, E]),
   ("ph-cq-stale-prefill", False, ["call:K1XBJ", E, F, fix(4, "K"), E, E]),          # VT -> RI
   ("ph-cq-us-to-dx", False, ["call:W5XBN", E, F, fix(0, "F"), E, E]),                # TX -> F5XBN
   ("ph-cq-dx-to-us-typed", False, ["call:F5XBL", E, "exch:12", F, fix(0, "W"), E, E]),  # 12 typed -> W5XBL
   ("ph-sp-stale-prefill", True, ["call:K1XCH", E, F, fix(4, "G"), E, E]),            # NH -> K1XCG ME
   ("ph-sp-dx-to-us", True, ["call:F5XCL", E, "exch:9", F, fix(0, "W"), E, E]),       # 9 typed -> W5XCL
   ("ph-dupe-same-mode", False, ["call:K1XAA", E, E]),          # a dupe on phone now
]

def sequences(p, sp):
   """NY4I's field-movement sequences on the simulated K4 (CW by CAT). p is the
   call letter block ("D" CQ, "E" S&P); calls K1X<p>?/W5X<p>?/F5X<p>? are made up,
   the K1/W5 ones carry a state in the history file."""
   k, w, f = "K1X" + p, "W5X" + p, "F5X" + p
   return [
      ("straight", sp, ["call:" + k + "A", E, E]),
      ("up-arrow-back", sp, ["call:" + k + "B", E, "key:{UP}", E, E]),
      ("tab-back", sp, ["call:" + k + "C", E, "key:{TAB}", E, E]),
      ("click-back", sp, ["call:" + k + "D", E, F, E, E]),
      ("fix-enter-in-call", sp, ["call:" + k + "E", E, F, fix(4, "F"), E, E]),       # ME -> K1X?F CT
      ("fix-enter-in-exch", sp, ["call:" + k + "G", E, F, fix(4, "H"), "clickexch", E, E]),  # ME -> NH
      ("blank-exch", sp, ["call:" + w + "J", E, "clearexch", E, E]),
      ("esc-while-sending", sp, ["call:" + w + "K", "enter+esc", "wait", E, E]),
      ("dupe", sp, ["call:" + k + "A", E, E]),
      ("us-to-dx", sp, ["call:" + w + "L", E, F, fix(0, "F"), E, E]),                # TX -> F5X?L
      ("dx-to-us", sp, ["call:" + f + "M", E, "exch:25", F, fix(0, "W"), E, E]),     # 25 -> W5X?M TX
      ("slash-call", sp, ["call:" + k + "P/4", E, "exch:GA", E]),
      ("space-to-move", sp, ["call:" + w + "Q", "key:{SPACE}", E, E]),
   ]


SIM_HISTORY = []
for _p in "DE":
   SIM_HISTORY += [("K1X" + _p + "A", "ME"), ("K1X" + _p + "B", "NH"), ("K1X" + _p + "C", "VT"),
      ("K1X" + _p + "D", "RI"), ("K1X" + _p + "E", "ME"), ("K1X" + _p + "F", "CT"), ("K1X" + _p + "G", "ME"),
      ("K1X" + _p + "H", "NH"), ("W5X" + _p + "J", "TX"), ("W5X" + _p + "K", "TX"), ("W5X" + _p + "L", "TX"),
      ("W5X" + _p + "M", "TX"), ("W5X" + _p + "Q", "TX")]
HISTORY = HISTORY + SIM_HISTORY
SIM_PORT = 19200

# One phase per invocation (each under the 10-minute call); each makes its own log.
PHASES = {
   # The simulated K4 on 127.0.0.1 (k4_sim.py): real KY frames.
   "bench-arrl10-k4cq": [("cw", sequences("D", False))],
   "bench-arrl10-k4sp": [("cw", sequences("E", True))],
   "bench-arrl10-k4b": [("cw", CW_MORE), ("autosend", AUTOSEND)],
   # Wrong-kind exchanges with no correction, and typed exchanges kept across a correction.
   "bench-arrl10-k4c": [("cw", [
      ("w-with-number", False, ["call:W5XZT", E, "exch:25", E]),
      ("dx-with-state", False, ["call:DL1XZT", E, "exch:GA", E]),
      ("cq-us-to-dx-typed", False, ["call:W5XAQ", E, "exch:TX", F, fix(0, "F"), E, E]),
      ("cq-typed-then-call", False, ["call:K1XAJ", E, "exch:CT", F, fix(4, "K"), E, E]),
      ("sp-us-to-dx-typed", True, ["call:W5XCN", E, "exch:TX", F, fix(0, "F"), E, E]),
      ("sp-w-with-number", True, ["call:W5XZS", E, "exch:25", E])])],
   "bench-arrl10-a": [("cw", CW_LOGGING), ("phone", PHONE_LOGGING)],
   "bench-arrl10-c": [("cw", CW_CORRECTIONS)],
   "bench-arrl10-b": [("cw", CW_MORE), ("autosend", AUTOSEND)],
   "bench-arrl10-d": [("phone", PHONE_CORRECTIONS)],
}


def dialog_fact(startup, output, name, journal, facts):
   time.sleep(1.0)
   path = output / (name + ".png")
   try:
      capture(startup, path)
      text = ocr(path)
   except Exception as error:
      text = "capture/OCR failed: " + repr(error)
   shown = [c for c in startup.descendants(class_name="Edit") if c.is_visible()]
   box = club_box(startup)
   fact = {"step": name, "ok_enabled": ok_button(startup).is_enabled(),
      "edits": [{"text": c.window_text(), "top": c.rectangle().top, "left": c.rectangle().left} for c in shown],
      "box": None if box is None else {"caption": box.window_text(), "checked": bool(box.get_check_state())},
      "ocr": text, "screenshot": path.name}
   facts.append(fact)
   journal.perform("observed " + name + " ok=" + str(fact["ok_enabled"]), lambda: None)
   return fact


def other_dialogs(app, main):
   return [w for w in app.windows() if w.is_visible() and w.handle != main.handle]


def wait_main(app, journal, facts):
   main = app.window(title_re=MAIN_TITLE, visible_only=True)
   journal.perform("wait for main window", lambda: main.wait("visible", timeout=30))
   main = app.window(handle=main.handle)
   time.sleep(2.0)
   for window in app.windows():
      if window.is_visible() and window.class_name() == "#32770":
         texts = " ".join(c.window_text() for c in window.descendants())
         facts.setdefault("startup_questions", []).append(texts)
         if "MY GRID" in texts:
            buttons = [c for c in window.descendants(class_name="Button") if c.window_text().replace("&", "") == "No"]
            journal.perform("answer No to MY GRID", buttons[0].click_input)
   return main


def create(app, output, journal, facts):
   startup = app.window(title_re=r".*Open configuration file or start a new contest")
   journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
   steps = facts.setdefault("new_contest", [])
   find, call, _ = edits(startup)
   type_into(find, "", journal, "search box")
   type_into(call, STATION, journal, "call box")
   rows = [t for t in contest_list(startup).item_texts() if "10" in t and "ARRL" in t.upper()]
   facts["arrl10_rows"] = rows
   wanted = [t.strip() for t in rows if "10-METER" in t.upper() or t.strip().upper().startswith(("ARRL 10", "ARRL-10"))]
   if len(wanted) != 1:
      raise RuntimeError("ARRL 10 is not exactly one list row: " + repr(rows))
   click_contest(startup, wanted[0], journal)
   dialog_fact(startup, output, "nc-01-contest-clicked", journal, steps)
   before = {c.handle for c in startup.descendants(class_name="Edit") if c.is_visible()}
   box = club_box(startup)
   if box is None:
      raise RuntimeError("No 'I am in' box for ARRL 10")
   if not box.get_check_state():
      journal.perform("tick the North America box", box.click_input)
   dialog_fact(startup, output, "nc-02-box-ticked", journal, steps)
   fresh = [c for c in startup.descendants(class_name="Edit") if c.is_visible() and c.handle not in before
      and not c.window_text()]
   if not fresh:
      # The state row may already have been shown: take the empty rows below the call box.
      fresh = [c for c in startup.descendants(class_name="Edit") if c.is_visible() and not c.window_text()
         and c.handle not in (find.handle, call.handle)]
   facts["state_rows_found"] = len(fresh)
   if fresh:
      type_into(fresh[0], STATE, journal, "MY STATE/PROV")
   dialog_fact(startup, output, "nc-03-state-typed", journal, steps)
   journal.perform("press OK", lambda: ok_button(startup).click_input())
   time.sleep(2.0)
   # A question at OK (the box is asked about there): record it, answer Yes.
   for window in app.windows():
      if window.is_visible() and window.class_name() == "#32770":
         texts = " ".join(c.window_text() for c in window.descendants())
         facts.setdefault("ok_questions", []).append(texts)
         if "MY GRID" not in texts:
            yes = [c for c in window.descendants(class_name="Button") if c.window_text().replace("&", "") == "Yes"]
            if yes:
               journal.perform("answer Yes at OK", yes[0].click_input)
   return wait_main(app, journal, facts)


def run_cases(app, main, observer, cases):
   for label, sp, tokens in cases:
      if sp and op_mode(main) == "CQ":
         set_up(app, main, observer, ["sp"], observer.journal)
      run_script(observer, label, tokens)


def config_rows(database):
   with closing(sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)) as connection:
      return [list(row) for row in connection.execute("SELECT * FROM config")]


def try_capture_main(main, path, facts):
   try:
      capture(main, path)
   except Exception as error:
      facts.setdefault("capture_errors", []).append(path.name + ": " + repr(error))


def export(app, main, root, run_name, output, journal, facts, observer):
   from bench_exports import run_export
   for kind in ("adif", "cabrillo"):
      try:
         text, outcome = run_export(app, main, root, run_name, output, journal, kind, "arrl10-" + kind)
         facts["export_" + kind] = {"bytes": None if text is None else len(text),
            "outcome": None if outcome is None else str(outcome)}
      except Exception as error:
         facts["export_" + kind] = {"error": repr(error)}
         # A refusal (e.g. no location for the Cabrillo header) is a finding: read it first.
         for window in other_dialogs(app, main):
            facts.setdefault("export_windows", []).append({"title": window.window_text(),
               "read": observer.read_window(window)})
            try:
               window.type_keys("{ESC}")
            except Exception:
               pass
      observer.save()


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run = root / "runs" / run_name
   facts = {"phase": phase, "station": STATION, "state": STATE}
   sim = None
   if "-k4" in phase:
      check_sim_settings(run)
      from k4_sim import K4Sim
      sim = K4Sim(SIM_PORT, output / "k4sim-frames.jsonl")
      facts["k4sim"] = "127.0.0.1:" + str(SIM_PORT)
   else:
      prepare_settings(run, "bench-enter-arrl10")
   try:
      return run_phase(root, run, run_name, output, journal, phase, facts, sim)
   finally:
      if sim is not None:
         sim.close()


def check_sim_settings(run):
   """The simulator phases: exactly one radio, a K4 on 127.0.0.1, and no keyer.
   A real radio's address is refused outright."""
   path = run / "tr4w.json"
   settings = json.loads(path.read_text(encoding="utf-8-sig"))
   radios = settings.get("radios") or []
   if len(radios) != 1 or radios[0].get("registryId") != "K4" or radios[0].get("ipAddress") != "127.0.0.1" \
         or radios[0].get("tcpPort") != SIM_PORT or settings.get("keyers"):
      raise RuntimeError("Simulator phases need one K4 at 127.0.0.1:" + str(SIM_PORT) + " and no keyer")
   settings.setdefault("settings", {}).setdefault("Log", {})["DebugLevel"] = "llTrace"
   path.write_text(json.dumps(settings, indent=3), encoding="utf-8")


class SimObserver(Observer):
   """bench_enter's Observer plus the KY frames the simulator received."""

   def __init__(self, *arguments, record=None):
      super().__init__(*arguments)
      self.record = record
      self.record_line = 0

   def observe(self, case, step, settle=bench_enter.SETTLE):
      fact = super().observe(case, step, settle)
      if self.record is not None:
         from k4_sim import ky_frames
         fact["sim_ky"], self.record_line = ky_frames(self.record, self.record_line)
         self.save()
      return fact


def run_phase(root, run, run_name, output, journal, phase, facts, sim):
   # Not the site stem (ARRL-10M): a download must never be mistaken for this file.
   history = run / "CallHistoryFiles" / "ARRL10-synthetic.txt"
   history.parent.mkdir(parents=True, exist_ok=True)
   history.write_text("!!Order!!,Call,Exch1\r\n" + "".join(c + "," + s + "\r\n" for c, s in HISTORY),
      encoding="ascii")
   app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
   main = create(app, output, journal, facts)
   facts["title_after_create"] = main.window_text()
   preferences = {"setup": []}
   apply_preferences(app, main, [("USE CALL HISTORY FILE", 1), ("CALL HISTORY FILENAME", str(history))],
      output, journal, preferences)
   facts["preferences"] = preferences["setup"]
   close_normally(app, main, journal)
   databases = list(logs_in(run, "*.db"))
   if len(databases) != 1:
      raise RuntimeError("Expected one ARRL 10 log, found " + repr(databases))
   facts["database"] = databases[0].name
   app = journal.perform("reopen the log", lambda: launch(root, run_name, databases[0].name))
   (run / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   main = wait_main(app, journal, facts)
   log = run / "tr4w.log"
   facts["call_history_log"] = [line for line in log.read_bytes().replace(b"\0", b"").decode("latin-1").splitlines()
      if "[CallHistory]" in line][-6:]
   observer = SimObserver(app, main, databases[0], log, output, "arrl10-" + phase[len("bench-arrl10-"):], journal,
      record=None if sim is None else sim.record_path)
   observer.facts["setup_facts"] = facts
   facts["config"] = config_rows(databases[0])
   capture(main, output / "start.png")
   try:
      for part, cases in PHASES[phase]:
         # One failing part is recorded; the export below still runs.
         try:
            if part == "phone":
               set_up(app, main, observer, ["phone"], journal)
            elif part == "autosend":
               apply_preferences(app, main, [("AUTO SEND CHARACTER COUNT", "2")], output, journal, observer.facts)
            run_cases(app, main, observer, cases)
         except Exception as error:
            facts.setdefault("part_errors", []).append(part + ": " + repr(error))
            observer.save()
      try_capture_main(main, output / "end.png", facts)
      if sim is None:
         export(app, main, root, run_name, output, journal, facts, observer)
   finally:
      rows = contacts(databases[0])
      (output / "arrl10-rows.json").write_text(json.dumps(rows, indent=3, default=str), encoding="utf-8")
      for path in list(run.iterdir()) + list((run / "exports").glob("*")):
         if path.suffix.lower() in (".adi", ".cbr", ".log") and path.name.lower() != "tr4w.log":
            shutil.copy2(path, output / ("run-" + path.name))
      observer.save()
   close_normally(app, main, journal)
   # What was sent is judged by eye; that every part ran, and over one unbroken
   # link, is judged here. CW typed while the link is down is never sent.
   failures = list(facts.get("part_errors", []))
   dropped = log.read_bytes().count(b"treating the link as down")
   if sim is not None and dropped:
      failures.append("TR4W dropped the link to the simulated K4 " + str(dropped) + " times")
   return {"passed": not failures, "failures": failures, "pid": app.process,
      "note": "Observation only; facts in enter-arrl10-*.json, rows in arrl10-rows.json"}
