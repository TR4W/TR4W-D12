"""The WinKeyer editor, in its own window and hosted by the setup wizard.

   bench-keyer-editor   issue 550: the row "Radio 1 key port" / "Radio 2 key port",
                        each a list of Port 1 and Port 2, set to 1 and 2 as opened.
                        Every input lies inside the group, none covers another, and
                        Tab goes through them in reading order. Once from
                        Preferences > Hardware > CW keyers > Add, once from the
                        Keyer page of Tools > Setup Wizard.

Nothing is saved: both are canceled, so no port is opened and no keyer defined.
The captions are drawn by the form and have no window, so they are read by OCR;
whether one is cut off is for a person to see in editor-*.png.
"""

import time

from bench_parks398 import expect
from bench_setup_wizard import button, field_by_caption, next_page, station_page, tick, wait_wizard, WIZARD
from input_checks import names_all
from input_ui import ocr
from preferences_audit import focus_info, select_page
from prefs_run import PrefsRun, guarded
from save_checks import reading_order
from search_box import frame_of, plain_edits, search_boxes
from session import answer_question, capture, click_dialog_button, dialog_facts, select_menu

KEYERS_PAGE = 48
KIND = "WINKEYER"
CHECKS = ("Auto space", "CT spacing", "Ignore speed pot", "Sidetone on", "Paddle-only sidetone", "Swap paddles")
CAPTIONS = ("Keyer mode", "Sidetone", "Weight", "Switchpoint", "Lead-in", "Tail", "Compensation", "First extension",
   "Radio 1 key port", "Radio 2 key port")
PORTS = ["Port 1", "Port 2"]


def box_of(control):
   rect = control.rectangle()
   return (rect.left, rect.top, rect.right, rect.bottom)


def group_of(window):
   found = [c for c in window.descendants() if c.is_visible() and c.window_text() == "WinKeyer settings"]
   if len(found) != 1:
      raise RuntimeError("The WinKeyer settings group is not shown once: " + str(len(found)))
   return found[0]


def inputs(window):
   """{handle: (name, rectangle)} of every input of the editor; a drop-down is its frame."""
   found = {control.handle: ("edit " + control.window_text(), box_of(control)) for control in plain_edits(window)}
   found.update({control.handle: ("list " + control.window_text(), box_of(control)) for control in search_boxes(window)})
   for control in window.descendants(class_name="Button"):
      if control.is_visible() and control.window_text().replace("&", "") in CHECKS:
         found[control.handle] = (control.window_text(), box_of(control))
   return found


def overlaps(first, second):
   return first[0] < second[2] and second[0] < first[2] and first[1] < second[3] and second[1] < first[3]


def tab_stops(window, start, count):
   """The names Tab reaches from START, which comes first."""
   known = inputs(window)
   start.set_focus()
   stops = []
   for _ in range(count):
      handle = focus_info(window)["handle"]
      stops.append(known.get(frame_of(handle) or handle, ("other",))[0])
      window.type_keys("{TAB}")
      time.sleep(0.12)
   return stops


def judge(run, window, name):
   """The editor in WINDOW, shown with type WINKEYER. Every finding is kept and
   told together, so that one does not hide the next."""
   wrong = []

   def check(condition, message):
      if not condition:
         wrong.append(message)

   path = run.output / ("editor-" + name + ".png")
   capture(window, path)
   group, found = box_of(group_of(window)), inputs(window)
   inside = {handle: seen for handle, seen in found.items() if group[1] <= (seen[1][1] + seen[1][3]) // 2 <= group[3]}
   ports = [box for box in search_boxes(window) if box.handle in inside][2:]
   seen = {"group": group, "inputs": list(found.values()), "as_opened": [box.window_text() for box in ports]}
   expect(len(ports) == 2 and seen["as_opened"] == PORTS, "The key ports open with " + repr(seen["as_opened"]))
   check(abs(ports[0].rectangle().top - ports[1].rectangle().top) <= 1, "The key ports are not on one row")
   check(len(inside) == 17, "The group shows " + str(len(inside)) + " inputs, not 17: " + repr(sorted(inside.values())))
   outside = [seen for seen in inside.values() if seen[1][0] < group[0] or seen[1][1] < group[1]
      or seen[1][2] > group[2] or seen[1][3] > group[3]]
   check(not outside, "Over the edge of the group " + repr(group) + ": " + repr(outside))
   listed = list(found.values())
   covered = [(a, b) for index, a in enumerate(listed) for b in listed[index + 1:] if overlaps(a[1], b[1])]
   check(not covered, "These cover each other: " + repr(covered))
   seen["ocr"] = ocr(path)
   check(names_all(seen["ocr"], CAPTIONS + CHECKS), "Not every caption was read: " + repr(seen["ocr"]))
   wanted = [entry[0] for entry in reading_order(listed)]
   seen["tab"] = tab_stops(window, plain_edits(window)[0], len(wanted))
   check(seen["tab"] == wanted, "Tab goes " + repr(seen["tab"]) + ", not " + repr(wanted))
   seen["choices"] = [box.matches() for box in ports]
   check(seen["choices"] == [PORTS, PORTS], "The key ports offer " + repr(seen["choices"]))
   check([box.window_text() for box in ports] == PORTS, "The key ports did not go back")
   ports[0].click_arrow()
   capture(window, run.output / ("editor-" + name + "-open-list.png"))
   ports[0].escape()
   run.facts[name] = seen
   run.save()
   expect(not wrong, "; ".join(wrong))
   return "as wanted"


def steps(run):
   def from_preferences():
      run.open()
      select_page(run.prefs, run.log, KEYERS_PAGE)
      add = [c for c in run.prefs.descendants(class_name="Button") if c.is_visible() and c.window_text() == "Add..."]
      if len(add) != 1:
         raise RuntimeError("Add... is not one button: " + str(len(add)))
      run.journal.perform("Add a keyer", add[0].click_input)
      spec = run.app.window(title="CW keying device", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      editor = run.app.window(handle=spec.handle)
      try:
         kind = search_boxes(editor)[0]
         if kind.window_text() != KIND:
            kind.choose(KIND)
         return judge(run, editor, "preferences")
      finally:
         run.journal.perform("Cancel the editor", editor.child_window(title="Cancel", class_name="Button").click_input)
         answer_question(run.app, "Save your changes", run.journal, timeout=1)
         editor.wait_not("visible", timeout=10)
         run.cancel()

   def from_the_wizard():
      select_menu(run.main, ("Tools", "Setup Wizard"), run.journal)
      wizard = wait_wizard(run.app, run.journal)
      time.sleep(0.5)
      facts, failures = {}, []
      try:
         if not field_by_caption(wizard, "Callsign:").window_text():
            station_page(wizard, run.output, run.journal, facts, failures)
         next_page(wizard, "Next >", run.journal)
         for caption in ("A radio (rig control)", "A DX cluster"):
            tick(wizard, caption, run.journal, False)
         tick(wizard, "A WinKeyer", run.journal, True)
         next_page(wizard, "Next >", run.journal)
         expect(not failures, "On the way: " + repr(failures))
         return judge(run, wizard, "wizard")
      finally:
         run.journal.perform("Cancel the wizard", button(wizard, "Cancel").click_input)
         question, _ = dialog_facts(run.app, WIZARD, class_name="#32770")
         click_dialog_button(run.app, question, "Discard setup", run.journal)
         wizard.wait_not("visible", timeout=10)

   def nothing_defined():
      expect(not run.data().get("keyers"), "A keyer was stored: " + repr(run.data().get("keyers")))

   if run.step("start", run.open_log):
      run.step("preferences", from_preferences)
      run.step("wizard", from_the_wizard)
      run.step("nothing-stored", nothing_defined)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   return guarded(job, lambda: steps(job))
