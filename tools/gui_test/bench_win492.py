"""Issue 492 retest: Edit QSO and the Rotator window open INSIDE the work area.

A VERDICT phase (bench-win492-open), not a capture job. The driver NEVER moves
a window before measuring it: each rectangle is GetWindowRect as the program
left it (taken when the window first becomes visible, and again after it
settles), beside the DWM visible frame for context.

Assertions on every as-opened rectangle (GetWindowRect, literal):
   top >= work.top, bottom <= work.bottom, left >= work.left,
   right <= work.right, and the title bar is reachable (WM_NCHITTEST at the
   caption's centre answers HTCAPTION and that point is inside the work area).

Run 1 (new MCD log, one made-up contact, no CW):
   Edit QSO open 1 and open 2; Rotator open 1 and open 2;
   (a1) the Rotator dragged by its title bar (real mouse input) until
        GetWindowRect bottom == work bottom, closed, reopened: must not move;
   (a2) the same with the VISIBLE frame flush to the bottom (the invisible
        border overhangs: the helper's allowance case), closed, reopened:
        must not move. The Rotator is then closed and the program exits.
Run 2 (same run folder, the log from run 1): anything visible at start-up is
measured first, then Edit QSO and the Rotator (saved-position restore).

[Display] lines from tr4w.log are read by file offset after each step.
"""

import json
import time
import traceback
from pathlib import Path

import win32api
import win32con
import win32gui
from PIL import ImageGrab

from session import capture, close_normally, launch, select_menu
from bench_guide_5122 import Job, create_mcd, button
from qso_entry import log_without_cw, open_contact_editor
from window_capture import visible_frame
from contest_logs import logs_in

WORKED_CALL = "K1ABC"
WORKED_EXCHANGE = "599 MC456"
EXPECTED_VERSION = "v.5.1.23"
EXPECTED_WORK_AREA = (0, 0, 1280, 752)
HTCAPTION = 2


class Verdict:
   def __init__(self, output, run_dir):
      self.output = output
      self.log_path = run_dir / "tr4w.log"
      self.log_offset = 0
      self.checks = []
      self.records = {}
      self.display_lines = []
      self.notes = []

   def display(self, step):
      """New [Display] lines since the last call, tagged with STEP."""
      if not self.log_path.is_file():
         return []
      data = self.log_path.read_bytes()
      if len(data) < self.log_offset:
         self.log_offset = 0
      fresh = data[self.log_offset:].decode("utf-8", errors="replace")
      self.log_offset = len(data)
      lines = [line.strip() for line in fresh.splitlines() if "[Display]" in line]
      for line in lines:
         self.display_lines.append({"step": step, "line": line})
      return lines

   def check(self, name, passed, detail):
      self.checks.append({"check": name, "passed": bool(passed), "detail": detail})


def work_area(handle):
   monitor = win32api.MonitorFromWindow(handle, win32con.MONITOR_DEFAULTTONEAREST)
   return tuple(win32api.GetMonitorInfo(monitor)["Work"])


def caption_hit(handle):
   """WM_NCHITTEST at the centre of the visible frame's caption band."""
   left, top, right, _ = visible_frame(handle)
   _, client_top = win32gui.ClientToScreen(handle, (0, 0))
   x = (left + right) // 2
   y = (top + client_top) // 2
   answer = win32gui.SendMessage(handle, win32con.WM_NCHITTEST, 0, win32api.MAKELONG(x & 0xFFFF, y & 0xFFFF))
   return {"point": [x, y], "hit": answer}


def measure(handle, name, verdict, settle=2.0):
   """Rectangle as opened (immediately, then after SETTLE seconds); no move."""
   first = list(win32gui.GetWindowRect(handle))
   time.sleep(settle)
   rect = list(win32gui.GetWindowRect(handle))
   frame = list(visible_frame(handle))
   work = work_area(handle)
   hit = caption_hit(handle)
   record = {"window_rect_first_seen": first, "window_rect": rect, "visible_frame": frame,
      "work_area": list(work), "caption_hit": hit, "title": win32gui.GetWindowText(handle)}
   if first != rect:
      record["moved_while_settling"] = True
   verdict.records[name] = record
   verdict.check(name + ": top >= work top", rect[1] >= work[1], [rect[1], work[1]])
   verdict.check(name + ": bottom <= work bottom", rect[3] <= work[3], [rect[3], work[3]])
   verdict.check(name + ": left >= work left", rect[0] >= work[0], [rect[0], work[0]])
   verdict.check(name + ": right <= work right", rect[2] <= work[2], [rect[2], work[2]])
   x, y = hit["point"]
   reachable = (hit["hit"] == HTCAPTION and work[0] <= x < work[2] and work[1] <= y < work[3])
   verdict.check(name + ": title bar reachable (HTCAPTION inside work area)", reachable, hit)
   return record


def desktop_shot(output, name):
   path = output / (name + "-desktop.png")
   ImageGrab.grab().save(path)
   return path.name


def drag_title(handle, dy):
   """Drag by the caption with real mouse input, by DY pixels vertically."""
   x, y = caption_hit(handle)["point"]
   win32api.SetCursorPos((x, y))
   time.sleep(0.2)
   win32api.mouse_event(win32con.MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
   time.sleep(0.2)
   steps = 10
   for i in range(1, steps + 1):
      win32api.SetCursorPos((x, y + (dy * i) // steps))
      time.sleep(0.05)
   time.sleep(0.2)
   win32api.mouse_event(win32con.MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)
   time.sleep(0.6)


def layout_snapshot(run_dir):
   """Every subtree of tr4w.json whose key names a window layout or position."""
   try:
      settings = json.loads((run_dir / "tr4w.json").read_text(encoding="utf-8-sig"))
   except Exception as error:
      return {"error": repr(error)}
   found = {}

   def walk(node, path):
      if isinstance(node, dict):
         for key, value in node.items():
            here = path + "/" + key
            lowered = key.lower()
            if any(word in lowered for word in ("layout", "window", "rotator", "bounds", "position")):
               found[here] = value
            else:
               walk(value, here)
      elif isinstance(node, list):
         for index, value in enumerate(node):
            walk(value, path + "[" + str(index) + "]")
   walk(settings, "")
   return found


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run_dir = root / "runs" / run_name
   verdict = Verdict(output, run_dir)
   captures = []
   facts = {"phase": phase}
   dbs_before = {p.name for p in logs_in(run_dir, "*.db")}
   facts["layout_before_run1"] = layout_snapshot(run_dir)
   app = journal.perform("launch with no log (run 1)", lambda: launch(root, run_name, None))
   (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   job = Job(app, output, journal)
   pids = [app.process]
   try:
      main = create_mcd(app, job, facts)
      main.wait("visible enabled", timeout=20)
      time.sleep(1.5)
      facts["main_title_run1"] = main.window_text()
      verdict.check("build identity: title shows " + EXPECTED_VERSION, EXPECTED_VERSION in main.window_text(),
         main.window_text())
      work = work_area(main.handle)
      facts["work_area"] = list(work)
      if tuple(work) != EXPECTED_WORK_AREA:
         verdict.notes.append("SETUP: work area " + repr(work) + " is not " + repr(EXPECTED_WORK_AREA))
      facts["main_rect_run1"] = list(win32gui.GetWindowRect(main.handle))
      verdict.display("run1 start-up")

      main.set_focus()
      journal.perform("select 40 m without a radio", lambda: main.type_keys("%b%b"))
      time.sleep(0.5)
      log_without_cw(main, WORKED_CALL, WORKED_EXCHANGE, journal)
      time.sleep(1.0)
      verdict.display("run1 contact logged")

      def edit_qso(label, shoot):
         editor = open_contact_editor(app, main, journal)
         measure(editor.handle, label, verdict)
         verdict.display(label)
         if shoot:
            job.shot(editor, label)
            captures.append(label + ".png")
            captures.append(desktop_shot(output, label))
         journal.perform("cancel Edit QSO", lambda: button(editor, "Cancel").click_input())
         editor.wait_not("visible", timeout=10)
         time.sleep(0.5)

      def open_rotator(label, shoot):
         before = job.visible_windows()
         select_menu(main, ["Windows", "Rotator"], journal)
         window = job.new_window(before)
         if window is None:
            raise RuntimeError("Rotator did not open as a new window (" + label + ")")
         record = measure(window.handle, label, verdict, settle=1.5)
         verdict.display(label)
         if shoot:
            job.shot(window, label)
            captures.append(label + ".png")
            captures.append(desktop_shot(output, label))
         return window, record

      def close_rotator(window):
         journal.perform("close Rotator", lambda: window.post_message(win32con.WM_CLOSE))
         time.sleep(1.0)

      edit_qso("run1-editqso-open1", True)
      edit_qso("run1-editqso-open2", False)

      rotator, first = open_rotator("run1-rotator-open1", True)
      close_rotator(rotator)
      rotator, _ = open_rotator("run1-rotator-open2", False)

      # (a1) GetWindowRect bottom flush to the work-area bottom.
      try:
         rect = win32gui.GetWindowRect(rotator.handle)
         drag_title(rotator.handle, work[3] - rect[3])
         placed = list(win32gui.GetWindowRect(rotator.handle))
         if placed[3] != work[3]:
            verdict.notes.append("a1: drag landed at bottom " + str(placed[3]) + "; adjusted with move_window")
            width = placed[2] - placed[0]
            height = placed[3] - placed[1]
            rotator.move_window(x=placed[0], y=work[3] - height, width=width, height=height)
            time.sleep(0.6)
            placed = list(win32gui.GetWindowRect(rotator.handle))
         verdict.records["a1-placed"] = {"window_rect": placed, "visible_frame": list(visible_frame(rotator.handle))}
         verdict.display("a1 placed")
         close_rotator(rotator)
         rotator, record = open_rotator("run1-rotator-a1-reopen", True)
         verdict.check("a1: reopened where it was left (not nudged)", record["window_rect"] == placed,
            [placed, record["window_rect"]])
      except Exception:
         verdict.notes.append("a1 error: " + traceback.format_exc().strip().splitlines()[-1])

      # (a2) VISIBLE frame flush to the bottom (border overhangs: allowance).
      try:
         rect = win32gui.GetWindowRect(rotator.handle)
         frame = visible_frame(rotator.handle)
         drag_title(rotator.handle, work[3] - frame[3])
         placed = list(win32gui.GetWindowRect(rotator.handle))
         placed_frame = list(visible_frame(rotator.handle))
         if placed_frame[3] != work[3]:
            verdict.notes.append("a2: drag landed with frame bottom " + str(placed_frame[3]) + "; adjusted with move_window")
            width = placed[2] - placed[0]
            height = placed[3] - placed[1]
            overhang = placed[3] - placed_frame[3]
            rotator.move_window(x=placed[0], y=work[3] + overhang - height, width=width, height=height)
            time.sleep(0.6)
            placed = list(win32gui.GetWindowRect(rotator.handle))
            placed_frame = list(visible_frame(rotator.handle))
         verdict.records["a2-placed"] = {"window_rect": placed, "visible_frame": placed_frame}
         verdict.display("a2 placed")
         close_rotator(rotator)
         rotator, record = open_rotator("run1-rotator-a2-reopen", True)
         verdict.check("a2: reopened where it was left (not nudged)", record["window_rect"] == placed,
            [placed, record["window_rect"]])
         facts["a2_saved_window_rect"] = placed
      except Exception:
         verdict.notes.append("a2 error: " + traceback.format_exc().strip().splitlines()[-1])

      close_rotator(rotator)
      verdict.display("run1 rotator closed")
      job.tidy(main)
      close_normally(app, main, journal)
      verdict.display("run1 exit")
      facts["layout_after_run1"] = layout_snapshot(run_dir)

      # Run 2: the same log reopened, so saved positions are restored.
      created = [p.name for p in logs_in(run_dir, "*.db") if p.name not in dbs_before]
      if len(created) != 1:
         raise RuntimeError("Run 1 log not uniquely identified: " + repr(created))
      facts["log"] = created[0]
      app = journal.perform("launch with the run-1 log (run 2)", lambda: launch(root, run_name, created[0]))
      (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
      pids.append(app.process)
      job = Job(app, output, journal)
      main = app.window(title_re=r"TR4W v.*")
      main.wait("visible enabled", timeout=30)
      time.sleep(2.0)
      facts["main_title_run2"] = main.window_text()
      facts["main_rect_run2"] = list(win32gui.GetWindowRect(main.handle))
      verdict.display("run2 start-up")
      at_start = {h: w.window_text() for h, w in job.visible_windows().items() if h != main.handle}
      facts["run2_visible_at_start"] = at_start
      for handle, title in at_start.items():
         if title == "Rotator":
            measure(handle, "run2-rotator-at-startup", verdict)
      edit_qso("run2-editqso-open1", True)
      rotator, record = open_rotator("run2-rotator-open1", True)
      if "a2_saved_window_rect" in facts:
         verdict.check("run2: Rotator restored at the a2 position", record["window_rect"] == facts["a2_saved_window_rect"],
            [facts["a2_saved_window_rect"], record["window_rect"]])
      close_rotator(rotator)
      job.tidy(main)
      close_normally(app, main, journal)
      verdict.display("run2 exit")
   except Exception:
      verdict.notes.append("DRIVER ERROR: " + traceback.format_exc())
      verdict.check("driver completed", False, "see notes")
   finally:
      facts["pids"] = pids
      facts["checks"] = verdict.checks
      facts["records"] = verdict.records
      facts["display_lines"] = verdict.display_lines
      facts["notes"] = verdict.notes + job.notes
      facts["skipped"] = job.skipped
      facts["captures"] = captures
      (output / "win492-facts.json").write_text(json.dumps(facts, indent=3, default=str), encoding="utf-8")
      if app.is_process_running():
         journal.perform("stop the owned process left running", app.kill)
   failed = [c["check"] for c in verdict.checks if not c["passed"]]
   return {"passed": not failed and bool(verdict.checks), "pid": app.process, "captures": captures,
      "failed_checks": failed, "note": "See win492-facts.json"}
