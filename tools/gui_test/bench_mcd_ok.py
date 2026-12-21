"""New Contest OK state for a contest with a club "I am in" box (NY4I, 2026-12-10).

Reported: with "Marconi Club A.R.I. Loano QSO Party Day" (MCD-QSO-PARTY)
chosen, a valid MY CALL and the club box LEFT UNCHECKED, OK never enables.
PRO CW Contest (PCC) has the same box and is the control.

Each phase is a separate start of the program with no contest log:
   bench-mcdok-a      call typed, then the contest CLICKED in the full list;
                      the box is never touched.
   bench-mcdok-b      call typed, the contest found by TYPING in the search
                      box, then clicked; the box is never touched.
   bench-mcdok-c      as (a), then the box ticked, then unticked.
   bench-mcdok-d      the contest clicked with an empty call, then the call
                      typed, cleared and retyped.
   bench-mcdok-pcc-a  (a) for PRO CW Contest.
   bench-mcdok-pcc-c  (c) for PRO CW Contest.

Every observation records OK's enabled state, the call box text, the visible
rows (edits other than search and call), the box's visibility/state and an
OCR of the dialog. The verdict is "OK enabled with the box unticked at the
end", which is what NY4I expects; facts go to mcdok-result.json. Nothing is
created: the dialog is cancelled.
"""

import json
import time

from pywinauto.controls.win32_controls import ListBoxWrapper

from session import capture
from input_ui import ocr
from contest_logs import logs_in

CALL = "W1AW"
CONTESTS = {"mcd": "Marconi Club", "pcc": "PRO CW Contest"}
LB_SETTOPINDEX = 0x0197


def ok_button(startup):
   return startup.child_window(title_re="&?OK", class_name="Button")


def edits(startup):
   shown = [control for control in startup.descendants(class_name="Edit") if control.is_visible()]
   find = min(shown, key=lambda control: control.rectangle().left)
   call = min([control for control in shown if control.rectangle().left > find.rectangle().left],
      key=lambda control: control.rectangle().top)
   return find, call, shown


def club_box(startup):
   boxes = [control for control in startup.descendants(class_name="Button")
      if control.window_text().replace("&", "").startswith("I am")]
   return boxes[0] if boxes else None


def contest_list(startup):
   lists = [control for control in startup.descendants(class_name="LCLListBox") if control.is_visible()]
   if len(lists) != 1:
      raise RuntimeError("Contest list is not unique")
   return ListBoxWrapper(lists[0].handle)


def observe(startup, output, name, journal, facts):
   time.sleep(1.0)
   find, call, shown = edits(startup)
   rows = sorted([{"text": control.window_text(), "top": control.rectangle().top}
      for control in shown if control.handle not in {find.handle, call.handle}], key=lambda row: row["top"])
   box = club_box(startup)
   listing = contest_list(startup)
   texts = listing.item_texts()
   selected = [texts[index] for index in listing.selected_indices() if 0 <= index < len(texts)]
   path = output / (name + ".png")
   journal.perform("capture " + name, lambda: capture(startup, path))
   try:
      text = ocr(path)
   except Exception as error:
      text = "OCR unavailable: " + repr(error)
   fact = {"step": name, "ok_enabled": ok_button(startup).is_enabled(), "call_text": call.window_text(),
      "search_text": find.window_text(), "selected": selected, "rows": rows,
      "box": None if box is None else {"caption": box.window_text(), "visible": box.is_visible(),
         "checked": bool(box.get_check_state())},
      "ocr": text, "screenshot": path.name}
   facts.append(fact)
   journal.perform("observed " + name + " ok=" + str(fact["ok_enabled"]), lambda: None)
   return fact


def type_into(control, text, journal, label):
   journal.perform("focus " + label, control.set_focus)
   journal.perform("clear " + label, lambda: control.type_keys("^a{BACKSPACE}"))
   if text:
      journal.perform("type " + text + " into " + label, lambda: control.type_keys(text, with_spaces=True))


def click_contest(startup, prefix, journal):
   listing = contest_list(startup)
   texts = listing.item_texts()
   matches = [index for index, text in enumerate(texts) if text.strip().startswith(prefix)]
   if len(matches) != 1:
      raise RuntimeError("Contest " + prefix + " is not exactly one list row: " + repr([texts[i] for i in matches]))
   index = matches[0]
   journal.perform("scroll row into view", lambda: listing.send_message(LB_SETTOPINDEX, index, 0))
   time.sleep(0.3)
   rect = listing.item_rect(index)
   point = (rect.left + 20, (rect.top + rect.bottom) // 2)
   journal.perform("click contest row " + texts[index], lambda: listing.click_input(coords=point))


def toggle_box(startup, journal, label):
   box = club_box(startup)
   if box is None or not box.is_visible():
      raise RuntimeError("Club box is not shown")
   journal.perform(label + " club box", box.click_input)


def check(app, startup, root, run_name, output, journal, phase):
   if list(logs_in(root / "runs" / run_name, "*.db")):
      raise RuntimeError("This case requires a fixture with no contest log")
   variant = phase[len("bench-mcdok-"):]
   which = "pcc" if variant.startswith("pcc-") else "mcd"
   step = variant[-1]
   prefix = CONTESTS[which]
   facts = []
   find, call, _ = edits(startup)
   observe(startup, output, "00-opened", journal, facts)
   if step in ("a", "c"):
      type_into(find, "", journal, "search box")
      type_into(call, CALL, journal, "call box")
      observe(startup, output, "01-call-typed", journal, facts)
      click_contest(startup, prefix, journal)
      observe(startup, output, "02-contest-clicked", journal, facts)
      if step == "c":
         toggle_box(startup, journal, "tick")
         observe(startup, output, "03-box-ticked", journal, facts)
         toggle_box(startup, journal, "untick")
         observe(startup, output, "04-box-unticked", journal, facts)
   elif step == "b":
      type_into(call, CALL, journal, "call box")
      type_into(find, "Marconi", journal, "search box")
      observe(startup, output, "01-searched", journal, facts)
      click_contest(startup, prefix, journal)
      observe(startup, output, "02-contest-clicked", journal, facts)
   elif step == "d":
      type_into(find, "", journal, "search box")
      type_into(call, "", journal, "call box")
      click_contest(startup, prefix, journal)
      observe(startup, output, "01-contest-clicked-no-call", journal, facts)
      type_into(call, CALL, journal, "call box")
      observe(startup, output, "02-call-typed", journal, facts)
      type_into(call, "", journal, "call box")
      observe(startup, output, "03-call-cleared", journal, facts)
      type_into(call, CALL, journal, "call box")
      observe(startup, output, "04-call-retyped", journal, facts)
   else:
      raise RuntimeError("Unknown phase " + phase)
   final = facts[-1]
   import ctypes
   user32 = ctypes.windll.user32
   display = {"width": user32.GetSystemMetrics(0), "height": user32.GetSystemMetrics(1),
      "dpi": user32.GetDpiForSystem()}
   (output / "mcdok-result.json").write_text(json.dumps({"phase": phase, "contest": prefix, "display": display,
      "observations": facts},
      indent=3, default=str), encoding="utf-8")
   journal.perform("cancel New Contest", lambda: startup.child_window(title="Cancel", class_name="Button").click_input())
   app.wait_for_process_exit(timeout=20)
   failures = []
   unticked = final["box"] is None or not final["box"]["checked"]
   if not final["ok_enabled"]:
      failures.append(prefix + " " + final["step"] + ": OK disabled with call " + repr(final["call_text"]) +
         ", box unticked=" + str(unticked) + ", rows " + repr(final["rows"]))
   return {"passed": not failures, "failures": failures, "pid": app.process,
      "note": "Observations in mcdok-result.json; OK states by step: " +
         ", ".join(fact["step"] + "=" + str(fact["ok_enabled"]) for fact in facts)}
