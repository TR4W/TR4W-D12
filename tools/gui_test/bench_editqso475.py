"""Issue 475: the Edit QSO form is hidden on close and REUSED. A QSO with no
received number must show an EMPTY Number Rcvd box (it used to keep the
previous QSO's number), and a save of that QSO must keep its number as none.

bench-editqso475, on a fixture with NO contest log (run_suite.NO_DATABASE_CASES):
  1. New Contest: ARRL 10-Meter Contest (bench_arrl10.create, station K4ZZQ in
     FL). In ARRL 10 a W/VE station sends its state and NO number; DX sends a
     serial. So one log holds both kinds of QSO.
  2. Log W5XZZ "GA" then DL1XAB "123" with Ctrl+Enter (no CW). Precondition,
     from the database: W5XZZ serial_received is NULL, DL1XAB is 123.
  3. Find each QSO's grid row by double-clicking and READING the editor's
     callsign box (never by assumed row geometry).
  4. In one session: open DL1XAB -- Number Rcvd reads 123 (the positive
     control that the box found by geometry IS Number Rcvd), Save disabled;
     Cancel; open W5XZZ -- Number Rcvd must be EMPTY, Save disabled.
  5. Save of W5XZZ: Save is disabled on open (it is the form's dirty flag), so
     a literally untouched save cannot be pressed. A net-zero edit in the
     Operator box (type X, Backspace) enables it; Save, answer Yes to any
     "Save changes?" question; then the stored W5XZZ serial_received must
     still be NULL and DL1XAB still 123.

Every editor open dumps all Edit texts and rectangles and a screenshot, so a
geometry miss is diagnosable from the evidence.
"""

import json
import time
from pathlib import Path

from session import capture, close_normally, launch, describe_windows, click_dialog_button
from fixture_data import contacts
from bench_enter import prepare_settings
from qso_entry import log_without_cw
import bench_arrl10
from contest_logs import logs_in

STATE_QSO = ("W5XZZ", "GA")
DX_QSO = ("DL1XAB", "123")
# Grid y offsets tried, in order, to reach each row; which QSO opened is read
# from the editor, so a wrong guess only costs a try.
PROBE_Y = (30, 50, 46, 54, 42, 58, 38, 62, 66, 70, 22)


def database_of(run):
   databases = list(logs_in(run, "*.db"))
   if len(databases) != 1:
      raise RuntimeError("Expected one ARRL 10 log, found " + repr(databases))
   return databases[0]


def stored(database):
   rows = contacts(database)
   keep = ("_rowid", "callsign", "serial_received", "rcvd_qth", "exchange_received", "rst_received",
      "operator_call", "qso_points", "band", "mode")
   return {row["callsign"]: {key: row.get(key) for key in keep} for row in rows}


def qso_grid(main):
   """The drawn QSO grid directly above the entry panel (as qso_entry.open_contact_editor)."""
   wide = [control for control in main.descendants(class_name="Window") if control.is_visible()
      and control.rectangle().width() > 600 and control.rectangle().height() > 70]
   panels = [control for control in wide if control.descendants(class_name="Edit")]
   if len(panels) != 1:
      raise RuntimeError("Entry panel is not unique: " + repr([str(control.rectangle()) for control in panels]))
   grids = [control for control in wide if not control.descendants(class_name="Edit")
      and abs(control.rectangle().bottom - panels[0].rectangle().top) <= 2]
   if len(grids) != 1:
      raise RuntimeError("Visible QSO grid is not unique: " + repr([str(control.rectangle()) for control in wide]))
   return grids[0]


def editor_window(app):
   return app.window(title="Edit QSO")


def editor_edits(editor):
   return [control for control in editor.descendants(class_name="Edit") if control.is_visible()]


def dump_edits(editor):
   return [{"text": control.window_text(), "enabled": control.is_enabled(),
      "rect": [control.rectangle().left, control.rectangle().top, control.rectangle().right,
         control.rectangle().bottom], "parent": control.parent().handle} for control in editor_edits(editor)]


def save_button(editor):
   buttons = [control for control in editor.descendants(class_name="Button") if control.is_visible()
      and control.window_text().replace("&", "") == "Save"]
   if len(buttons) != 1:
      raise RuntimeError("Edit QSO Save not unique: " + repr([b.window_text() for b in buttons]))
   return buttons[0]


def cancel_button(editor):
   buttons = [control for control in editor.descendants(class_name="Button") if control.is_visible()
      and control.window_text().replace("&", "") == "Cancel"]
   if len(buttons) != 1:
      raise RuntimeError("Edit QSO Cancel not unique")
   return buttons[0]


def main_fields(editor, call):
   """The main field group's LEFT column by geometry: the Edits sharing the
   callsign box's parent and left edge, top to bottom. The designed rows
   (uEditQSOForm TFieldGrid 'fields') end ... Number Sent, Number Rcvd,
   Operator, so the last is Operator and the one above it Number Rcvd; RST
   received is the Edit on Number Rcvd's row in the other column."""
   edits = editor_edits(editor)
   calls = [control for control in edits if control.window_text().strip().upper() == call]
   if len(calls) < 1:
      raise RuntimeError("No Edit holds the callsign " + call + ": " + repr(dump_edits(editor)))
   # The topmost one is the main Callsign box (the our-station group is below).
   callbox = sorted(calls, key=lambda control: control.rectangle().top)[0]
   parent = callbox.parent().handle
   left = callbox.rectangle().left
   column = sorted([control for control in edits if control.parent().handle == parent
      and abs(control.rectangle().left - left) <= 4], key=lambda control: control.rectangle().top)
   if len(column) < 4:
      raise RuntimeError("Main left column too short: " + repr([c.window_text() for c in column]))
   number_rcvd, operator = column[-2], column[-1]
   same_row = [control for control in edits if control.parent().handle == parent
      and control.handle != number_rcvd.handle
      and abs(control.rectangle().top - number_rcvd.rectangle().top) <= 4]
   return {"callsign": callbox, "number_rcvd": number_rcvd, "operator": operator,
      "rst_received": same_row[0] if len(same_row) == 1 else None,
      "column_texts": [control.window_text() for control in column]}


def open_row(app, main, y, journal):
   grid = qso_grid(main)
   journal.perform("double-click the QSO grid at y=" + str(y), lambda: grid.double_click_input(coords=(300, y)))
   editor = editor_window(app)
   try:
      editor.wait("visible enabled", timeout=4)
   except Exception:
      return None
   return editor


def close_editor(editor, journal, what):
   journal.perform("Cancel Edit QSO (" + what + ")", cancel_button(editor).click_input)
   editor.wait_not("visible", timeout=10)
   time.sleep(0.3)


def opened_call(editor, calls):
   texts = [control.window_text().strip().upper() for control in editor_edits(editor)]
   found = [call for call in calls if call in texts]
   return found[0] if len(found) == 1 else None


def find_rows(app, main, calls, output, journal, facts):
   rows = {}
   probes = facts.setdefault("row_probes", [])
   for y in PROBE_Y:
      editor = open_row(app, main, y, journal)
      if editor is None:
         probes.append({"y": y, "opened": None})
         continue
      call = opened_call(editor, calls)
      probes.append({"y": y, "opened": call})
      if call is not None and call not in rows:
         rows[call] = y
      close_editor(editor, journal, "row probe")
      if len(rows) == len(calls):
         break
   if len(rows) != len(calls):
      raise RuntimeError("Could not reach every QSO row: " + repr(probes))
   return rows


def observe_open(app, main, y, call, output, journal, name):
   editor = open_row(app, main, y, journal)
   if editor is None:
      raise RuntimeError("Edit QSO did not open for " + call + " at y=" + str(y))
   time.sleep(0.5)
   if opened_call(editor, [call]) != call:
      raise RuntimeError("Expected Edit QSO for " + call + ": " + repr(dump_edits(editor)))
   fields = main_fields(editor, call)
   fact = {"call": call, "number_rcvd": fields["number_rcvd"].window_text(),
      "operator": fields["operator"].window_text(),
      "rst_received": None if fields["rst_received"] is None else fields["rst_received"].window_text(),
      "left_column": fields["column_texts"], "save_enabled": save_button(editor).is_enabled(),
      "all_edits": dump_edits(editor), "screenshot": name + ".png"}
   capture(editor, output / (name + ".png"))
   journal.perform("observed " + call + " Number Rcvd=" + repr(fact["number_rcvd"])
      + " save_enabled=" + str(fact["save_enabled"]), lambda: None)
   return editor, fields, fact


def answer_save_question(app, main, editor, output, journal, facts):
   """A 'Save changes?' question (CONFIRM EDIT CHANGES) is read, then Yes."""
   deadline = time.time() + 4
   while time.time() < deadline:
      others = [w for w in app.windows() if w.is_visible() and w.handle not in (main.handle, editor.handle)]
      if others:
         window = others[0]
         texts = [c.window_text() for c in window.descendants()]
         facts["save_question"] = {"title": window.window_text(), "class": window.class_name(), "texts": texts}
         capture(window, output / "save-question.png")
         click_dialog_button(app, window, "Yes", journal)
         return
      if not editor.is_visible():
         facts["save_question"] = None
         return
      time.sleep(0.25)
   facts["save_question"] = "none seen within 4 s"


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run_folder = root / "runs" / run_name
   output = Path(output)
   facts = {"phase": phase}
   failures = []
   prepare_settings(run_folder, phase)
   app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
   (run_folder / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   main = bench_arrl10.create(app, output, journal, facts)
   database = database_of(run_folder)
   facts["database"] = database.name
   try:
      for call, exchange in (STATE_QSO, DX_QSO):
         log_without_cw(main, call, exchange, journal)
         time.sleep(0.5)
      capture(main, output / "logged.png")
      before = stored(database)
      facts["stored_before"] = before
      state_call, dx_call = STATE_QSO[0], DX_QSO[0]
      if set(before) != {state_call, dx_call}:
         raise RuntimeError("Seed did not store exactly the two QSOs: " + repr(before))
      if before[state_call]["serial_received"] is not None or before[dx_call]["serial_received"] != 123:
         raise RuntimeError("Seed precondition: " + state_call + " serial_received NULL and " + dx_call
            + " 123; stored " + repr(before))

      rows = find_rows(app, main, [state_call, dx_call], output, journal, facts)
      facts["rows_y"] = rows

      # The measured sequence: the QSO WITH a number first, then the one without.
      editor, _, dx_fact = observe_open(app, main, rows[dx_call], dx_call, output, journal, "edit-dx-first")
      facts["open_dx"] = dx_fact
      if dx_fact["number_rcvd"] != "123":
         raise RuntimeError("Positive control: the box taken as Number Rcvd reads " + repr(dx_fact["number_rcvd"])
            + " on " + dx_call + ", not 123 -- the geometry is wrong, no verdict")
      if dx_fact["save_enabled"]:
         failures.append("Save enabled on opening " + dx_call + " untouched")
      close_editor(editor, journal, dx_call)

      editor, fields, state_fact = observe_open(app, main, rows[state_call], state_call, output, journal,
         "edit-state-after-dx")
      facts["open_state_after_dx"] = state_fact
      if state_fact["number_rcvd"] != "":
         failures.append("Issue 475: " + state_call + " (no number) shows Number Rcvd "
            + repr(state_fact["number_rcvd"]) + " after " + dx_call + " was opened; expected empty")
      if state_fact["save_enabled"]:
         failures.append("Save enabled on opening " + state_call + " untouched")

      # The save path: a net-zero edit in Operator enables Save.
      operator = fields["operator"]
      operator_before = operator.window_text()
      journal.perform("net-zero edit in Operator", lambda: operator.type_keys("{END}X{BACKSPACE}"))
      time.sleep(0.3)
      facts["operator_after_net_zero_edit"] = operator.window_text()
      facts["number_rcvd_before_save"] = fields["number_rcvd"].window_text()
      save = save_button(editor)
      facts["save_enabled_after_edit"] = save.is_enabled()
      if operator.window_text() != operator_before:
         raise RuntimeError("Operator box not restored by the net-zero edit: " + repr(operator.window_text()))
      if not save.is_enabled():
         raise RuntimeError("Save not enabled by the Operator edit; the save path was not reached")
      capture(editor, output / "edit-state-before-save.png")
      journal.perform("click Save", save.click_input)
      answer_save_question(app, main, editor, output, journal, facts)
      editor.wait_not("visible", timeout=10)
      time.sleep(1.0)
      describe_windows(app, output)
      after = stored(database)
      facts["stored_after_save"] = after
      if after[state_call]["serial_received"] is not None:
         failures.append("Issue 475: saving " + state_call + " stored serial_received "
            + repr(after[state_call]["serial_received"]) + "; expected NULL (none)")
      if after[dx_call]["serial_received"] != 123:
         failures.append(dx_call + " serial_received changed to " + repr(after[dx_call]["serial_received"]))
      for key in ("rcvd_qth", "rst_received", "exchange_received", "qso_points"):
         if after[state_call][key] != before[state_call][key]:
            failures.append(state_call + " " + key + " changed by the save: " + repr(before[state_call][key])
               + " -> " + repr(after[state_call][key]))

      # Reopen the saved QSO: still empty.
      editor, _, again = observe_open(app, main, rows[state_call], state_call, output, journal, "edit-state-reopened")
      facts["open_state_after_save"] = again
      if again["number_rcvd"] != "":
         failures.append(state_call + " Number Rcvd after the save reads " + repr(again["number_rcvd"]))
      close_editor(editor, journal, state_call + " reopened")
   finally:
      facts["failures"] = failures
      (output / "editqso475.json").write_text(json.dumps(facts, indent=3, default=str), encoding="utf-8")
   close_normally(app, main, journal)
   return {"passed": not failures, "failures": failures, "pid": app.process,
      "note": "ARRL 10: DX (123) opened first, then W (no number); facts in editqso475.json. The save is "
         "reached by a net-zero Operator edit because Save is disabled on an untouched open."}
