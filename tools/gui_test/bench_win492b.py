"""Issue 492 recheck after the Function keys fix (phase bench-win492-recheck).

A VERDICT phase. Nothing is moved by the driver before it is measured; the
measuring, hit-test, drag and log helpers are bench_win492's.

Run 1 (clean settings, new MCD log): Function keys measured at start-up (no
[Display] move line expected for it); Edit QSO open 1 and 2; Rotator open 1
and 2; the Rotator dragged 7 px so its VISIBLE frame is flush with the work
area bottom (a2), closed; then every reachable tool window on an allow-list
from the Windows menu is opened, measured and closed (Digital against the
stand-in fldigi on 127.0.0.1:17362, never 7362).
Run 2 (same run folder, the run-1 log): Function keys, Edit QSO, the Rotator
(a2 restored without a nudge expected).
Run 3 (same run folder): tr4w.json's FunctionKeys entry is damaged to the
766x1 rectangle seen on 37b68d65; expected the '[Layout] ... not plausible'
Warn line, a sane window, and a real height saved after a normal exit.
"""

import json
import time
import traceback
from pathlib import Path

import win32gui

from session import capture, close_normally, launch, menu_paths, select_menu
from bench_guide_5122 import Job, create_mcd, button, start_fake_fldigi, prepare_settings
from bench_win492 import (Verdict, measure, desktop_shot, drag_title, layout_snapshot, work_area,
   EXPECTED_WORK_AREA)
from qso_entry import log_without_cw, open_contact_editor
from window_capture import visible_frame
from contest_logs import logs_in

EXPECTED_VERSION = "v.5.1.23"
DAMAGED_FK = {"left": 249, "top": 631, "right": 1015, "bottom": 632, "visible": True}
# Tool windows to open, by a word of their Windows-menu caption. Rotator is
# measured separately; anything not listed (MMTTY, Network, Intercom...) is
# only recorded in the menu list, never opened.
TOOL_WORDS = ("Band map", "Bandmap", "Telnet", "DX Cluster", "SCP", "Mults", "Digital", "Radio 1", "Radio 2", "Master", "HamScore",
   "Remaining", "Dupe", "Stations")


def fk_window(app):
   matches = [w for w in app.windows() if w.is_visible() and w.window_text() == "Function keys"]
   return matches[0] if len(matches) == 1 else None


def display_moves(lines, form_class):
   return [line for line in lines if form_class in line and "moved inside" in line]


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run_dir = root / "runs" / run_name
   verdict = Verdict(output, run_dir)
   captures = []
   facts = {"phase": phase, "tools": {}}
   dbs_before = {p.name for p in logs_in(run_dir, "*.db")}
   prepare_settings(run_dir)
   facts["layout_before_run1"] = layout_snapshot(run_dir)
   server = journal.perform("start fake fldigi", lambda: start_fake_fldigi(run_dir, output))
   app = journal.perform("launch with no log (run 1)", lambda: launch(root, run_name, None))
   (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   job = Job(app, output, journal)
   shared_notes = job.notes
   shared_skipped = job.skipped
   pids = [app.process]

   def shoot(window, label):
      job.shot(window, label)
      captures.append(label + ".png")
      captures.append(desktop_shot(output, label))

   def check_fk(label, expect_no_move):
      lines = verdict.display(label + " start-up")
      window = fk_window(app)
      if window is None:
         verdict.check(label + ": Function keys window visible", False, "not found")
         return None
      record = measure(window.handle, label + "-functionkeys", verdict)
      height = record["window_rect"][3] - record["window_rect"][1]
      verdict.check(label + ": Function keys height >= 40 (pre-fix 782x70 form)", height >= 40, record["window_rect"])
      if expect_no_move:
         moves = display_moves(lines, "TfrmFunctionKeys")
         verdict.check(label + ": no [Display] moved line for TfrmFunctionKeys", not moves, moves)
      shoot(window, label + "-functionkeys")
      return record

   def edit_qso(main, label, take):
      editor = open_contact_editor(app, main, journal)
      measure(editor.handle, label, verdict)
      verdict.display(label)
      if take:
         shoot(editor, label)
      journal.perform("cancel Edit QSO", lambda: button(editor, "Cancel").click_input())
      editor.wait_not("visible", timeout=10)
      time.sleep(0.5)

   def open_menu_window(main, words, label, settle=1.5, exact_path=None):
      before = job.visible_windows()
      if exact_path:
         journal.perform("menu " + exact_path, lambda: main.menu_select(exact_path))
      else:
         select_menu(main, words, journal)
      window = job.new_window(before)
      if window is None:
         raise RuntimeError(label + " did not open as a new window")
      record = measure(window.handle, label, verdict, settle=settle)
      lines = verdict.display(label)
      record["display_moves"] = [line for line in lines if "moved inside" in line]
      return window, record

   def measure_open_at_start(main, run_label):
      for handle, window in job.visible_windows().items():
         title = window.window_text()
         if handle == main.handle or title == "Function keys":
            continue
         try:
            name = run_label + "-at-start-" + "".join(ch if ch.isalnum() else "-" for ch in title).strip("-").lower()
            measure(handle, name, verdict, settle=0.5)
         except Exception as error:
            verdict.notes.append(run_label + " at-start measure " + repr(title) + ": " + repr(error))

   def close_window(window):
      journal.perform("close " + window.window_text(), lambda: window.post_message(0x0010))
      time.sleep(1.0)

   try:
      main = create_mcd(app, job, facts)
      main.wait("visible enabled", timeout=20)
      time.sleep(2.0)
      facts["main_title_run1"] = main.window_text()
      verdict.check("build identity: title shows " + EXPECTED_VERSION, EXPECTED_VERSION in main.window_text(),
         main.window_text())
      work = work_area(main.handle)
      facts["work_area"] = list(work)
      if tuple(work) != EXPECTED_WORK_AREA:
         verdict.notes.append("SETUP: work area " + repr(work))
      check_fk("run1", True)
      measure_open_at_start(main, "run1")

      main.set_focus()
      journal.perform("select 40 m without a radio", lambda: main.type_keys("%b%b"))
      time.sleep(0.5)
      log_without_cw(main, "K1ABC", "599 MC456", journal)
      time.sleep(1.0)
      verdict.display("run1 contact logged")

      edit_qso(main, "run1-editqso-open1", True)
      edit_qso(main, "run1-editqso-open2", False)
      rotator, _ = open_menu_window(main, ["Windows", "Rotator"], "run1-rotator-open1")
      shoot(rotator, "run1-rotator-open1")
      close_window(rotator)
      rotator, _ = open_menu_window(main, ["Windows", "Rotator"], "run1-rotator-open2")

      # a2: the visible frame flush with the work-area bottom.
      frame = visible_frame(rotator.handle)
      drag_title(rotator.handle, work[3] - frame[3])
      placed = list(win32gui.GetWindowRect(rotator.handle))
      placed_frame = list(visible_frame(rotator.handle))
      verdict.records["a2-placed"] = {"window_rect": placed, "visible_frame": placed_frame}
      if placed_frame[3] != work[3]:
         verdict.notes.append("a2: drag left the frame bottom at " + str(placed_frame[3]))
      facts["a2_saved_window_rect"] = placed
      verdict.display("a2 placed")
      close_window(rotator)
      verdict.display("run1 rotator closed")

      # Every allow-listed tool window from the Windows menu.
      entries = [e for e in menu_paths(main) if e["path"].replace("&", "").startswith("Windows")]
      facts["windows_menu"] = entries
      for entry in entries:
         text = entry["path"].replace("&", "").split("\t")[0].strip()
         if "Rotator" in text or not any(word.casefold() in text.casefold() for word in TOOL_WORDS):
            continue
         key = entry["path"].split("\t")[0].replace("&", "")
         label = "run1-tool-" + "".join(ch if ch.isalnum() else "-" for ch in key[len("Windows"):]).strip("-").lower()

         def open_tool(text=key, label=label, path=entry["path"]):
            settle = 6.0 if "Digital" in text else 1.5
            window, record = open_menu_window(main, None, label, settle=settle, exact_path=path)
            facts["tools"][text] = {"label": label, "window_rect": record["window_rect"],
               "title": record["title"], "display_moves": record["display_moves"]}
            shoot(window, label)
            close_window(window)
            job.tidy(main)
         if not entry["enabled"]:
            facts["tools"][key] = {"skipped": "menu item disabled"}
            continue
         job.step(label, main, open_tool)
      job.tidy(main)
      close_normally(app, main, journal)
      verdict.display("run1 exit")
      facts["layout_after_run1"] = layout_snapshot(run_dir)

      created = [p.name for p in logs_in(run_dir, "*.db") if p.name not in dbs_before]
      if len(created) != 1:
         raise RuntimeError("Run 1 log not uniquely identified: " + repr(created))
      facts["log"] = created[0]

      # Run 2: restart, saved positions restored.
      app = journal.perform("launch with the run-1 log (run 2)", lambda: launch(root, run_name, created[0]))
      (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
      pids.append(app.process)
      job = Job(app, output, journal)
      job.notes = shared_notes
      job.skipped = shared_skipped
      main = app.window(title_re=r"TR4W v.*")
      main.wait("visible enabled", timeout=30)
      time.sleep(2.0)
      check_fk("run2", True)
      measure_open_at_start(main, "run2")
      edit_qso(main, "run2-editqso-open1", True)
      rotator, record = open_menu_window(main, ["Windows", "Rotator"], "run2-rotator-open1")
      shoot(rotator, "run2-rotator-open1")
      verdict.check("run2: Rotator restored at the a2 position (no nudge)",
         record["window_rect"] == facts["a2_saved_window_rect"],
         [facts["a2_saved_window_rect"], record["window_rect"]])
      close_window(rotator)
      job.tidy(main)
      close_normally(app, main, journal)
      verdict.display("run2 exit")

      # Run 3: damaged FunctionKeys entry.
      path = run_dir / "tr4w.json"
      settings = json.loads(path.read_text(encoding="utf-8-sig"))
      facts["fk_before_damage"] = settings.get("windows", {}).get("FunctionKeys")
      settings.setdefault("windows", {})["FunctionKeys"] = dict(DAMAGED_FK)
      path.write_text(json.dumps(settings, indent=3), encoding="utf-8")
      app = journal.perform("launch with damaged FunctionKeys (run 3)", lambda: launch(root, run_name, created[0]))
      (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
      pids.append(app.process)
      job = Job(app, output, journal)
      job.notes = shared_notes
      job.skipped = shared_skipped
      main = app.window(title_re=r"TR4W v.*")
      main.wait("visible enabled", timeout=30)
      time.sleep(2.0)
      log_text = (run_dir / "tr4w.log").read_bytes()[verdict.log_offset:].decode("utf-8", errors="replace")
      warns = [line.strip() for line in log_text.splitlines() if "[Layout]" in line]
      facts["run3_layout_lines"] = warns
      verdict.check("run3: [Layout] not-plausible Warn line for Function keys",
         any("not plausible" in line for line in warns), warns)
      check_fk("run3", False)
      close_normally(app, main, journal)
      verdict.display("run3 exit")
      saved = json.loads(path.read_text(encoding="utf-8-sig")).get("windows", {}).get("FunctionKeys")
      facts["fk_after_run3"] = saved
      height = (saved["bottom"] - saved["top"]) if saved else None
      verdict.check("run3: saved FunctionKeys height is real (>= 40)", height is not None and height >= 40, saved)
   except Exception:
      verdict.notes.append("DRIVER ERROR: " + traceback.format_exc())
      verdict.check("driver completed", False, "see notes")
   finally:
      try:
         server.shutdown()
         server.server_close()
      except Exception:
         pass
      facts["pids"] = pids
      facts["checks"] = verdict.checks
      facts["records"] = verdict.records
      facts["display_lines"] = verdict.display_lines
      facts["notes"] = verdict.notes + job.notes
      facts["skipped"] = job.skipped
      facts["captures"] = captures
      (output / "win492b-facts.json").write_text(json.dumps(facts, indent=3, default=str), encoding="utf-8")
      if app.is_process_running():
         journal.perform("stop the owned process left running", app.kill)
   failed = [c["check"] for c in verdict.checks if not c["passed"]]
   return {"passed": not failed and bool(verdict.checks), "pid": app.process, "captures": captures,
      "failed_checks": failed, "note": "See win492b-facts.json"}
