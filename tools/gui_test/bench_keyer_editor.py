"""The WinKeyer editor, in its own window and hosted by the setup wizard.

   bench-keyer-editor   issue 550: the row "Radio 1 key port" / "Radio 2 key port",
                        each a list of Port 1 and Port 2, set to 1 and 2 as opened.
                        Every input lies inside the group, none covers another, and
                        Tab goes through them in reading order. Once from
                        Preferences > Hardware > CW keyers > Add, once from the
                        Keyer page of Tools > Setup Wizard. Then a message of the
                        editor (a keyer with no name), opened over Preferences: back
                        from Character Map with Alt-Tab, twice, the message is in front and
                        has the keyboard.

   bench-keyer-sidetone issue 560: no sidetone chosen reads "Keyer's own setting",
                        before and after a save, and is stored as none; a new keyer
                        has Sidetone on ticked; 666 is kept; 4000 shows where
                        it was chosen; the wizard's page. No real port may be opened:
                        the keyers put into the settings have ports that do not
                        exist, and a new one gets the port TR4W lists for an adapter
                        that is not plugged in. With a serial port present, the
                        steps that choose one refuse to run.

   bench-keyer-absent   issue 565: a WinKeyer made in the wizard on that absent port. For
                        a minute TR4W tries it every two seconds, answers all the
                        while, and the CW box says WK. The color is for a person.

bench-keyer-editor saves nothing: both are canceled, so no port is opened and no keyer defined.
The captions are drawn by the form and have no window, so they are read by OCR;
whether one is cut off is for a person to see in editor-*.png.
"""

import ctypes
import subprocess
import time
import winreg

from PIL import ImageGrab
from pywinauto import Application
from pywinauto.controls.win32_controls import ListBoxWrapper
from pywinauto.keyboard import send_keys

from bench_parks398 import expect
from bench_setup_wizard import (WIZARD, button, field_by_caption, has_button, next_page, result_memo, SHOW_DETAILS,
   station_page, tick, wait_wizard)
from input_checks import names_all
from input_ui import ocr
from preferences_audit import focus_info, select_page
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from save_checks import reading_order
from search_box import frame_of, plain_edits, search_boxes
from session import answer_question, capture, click_dialog_button, dialog_facts, select_menu

KEYERS_PAGE = 48
KIND = "WINKEYER"
CHECKS = ("Auto space", "CT spacing", "Ignore speed pot", "Sidetone on", "Paddle-only sidetone", "Swap paddles")
CAPTIONS = ("Keyer mode", "Sidetone", "Weight", "Switchpoint", "Lead-in", "Tail", "Compensation", "First extension",
   "Radio 1 key port", "Radio 2 key port")
PORTS = ["Port 1", "Port 2"]
OWN = "Keyer's own setting"


def box_of(control):
   rect = control.rectangle()
   return (rect.left, rect.top, rect.right, rect.bottom)


def group_of(window):
   found = [c for c in window.descendants() if c.is_visible() and c.window_text() == "Keyer settings"]
   if len(found) != 1:
      raise RuntimeError("The Keyer settings group is not shown once: " + str(len(found)))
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
   """The editor in WINDOW. Every finding is kept and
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


def yccc_box(run, window):
   """Issue 547: the box is in the port list, and what its keyer has not is gray.
   No box is plugged in, so its row says so."""
   port = search_boxes(window)[0]
   rows = [row for row in port.matches() if row.startswith("YCCC SO2R box")]
   expect(len(rows) == 1 and "not present" in rows[0], "The port list has " + repr(rows))

   def enabled():
      group = box_of(group_of(window))
      first = [box for box in search_boxes(window) if group[1] <= box.rectangle().mid_point().y <= group[3]]
      checks = {c.window_text(): c.is_enabled() for c in window.descendants(class_name="Button")
         if c.is_visible() and c.window_text() in CHECKS}
      checks["Sidetone"], checks["Keyer mode"] = first[1].is_enabled(), first[0].is_enabled()
      return checks

   before = port.window_text()
   port.choose(rows[0])
   time.sleep(0.3)
   gray = [name for name, on in enabled().items() if not on]
   capture(window, run.output / "editor-yccc.png")
   port.choose(before)
   time.sleep(0.3)
   seen = {"row": rows[0], "gray": sorted(gray), "gray_again": [name for name, on in enabled().items() if not on]}
   expect(seen["gray"] == ["Paddle-only sidetone", "Sidetone", "Sidetone on"] and not seen["gray_again"], repr(seen))
   return seen


def hosted(run, look):
   """LOOK(run, window, "wizard") at the Keyer page of the setup wizard, which is
   then canceled."""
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
      return look(run, wizard, "wizard")
   finally:
      if has_button(wizard, "Close"):   # the result page: it is saved
         run.journal.perform("Close the wizard", button(wizard, "Close").click_input)
         wizard.wait_not("visible", timeout=15)
         return
      run.journal.perform("Cancel the wizard", button(wizard, "Cancel").click_input)
      question, _ = dialog_facts(run.app, WIZARD, class_name="#32770")
      click_dialog_button(run.app, question, "Discard setup", run.journal)
      wizard.wait_not("visible", timeout=10)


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
         judged = judge(run, editor, "preferences")
         run.facts["yccc"] = yccc_box(run, editor)
         return judged
      finally:
         run.journal.perform("Cancel the editor", editor.child_window(title="Cancel", class_name="Button").click_input)
         answer_question(run.app, "Save your changes", run.journal, timeout=1)
         editor.wait_not("visible", timeout=10)
         run.cancel()

   def message_in_front():
      run.open()
      select_page(run.prefs, run.log, KEYERS_PAGE)
      add, = [c for c in run.prefs.descendants(class_name="Button") if c.is_visible() and c.window_text() == "Add..."]
      run.journal.perform("Add a keyer", add.click_input)
      spec = run.app.window(title="CW keying device", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      editor = run.app.window(handle=spec.handle)
      run.type_over(plain_edits(editor)[0], "")
      editor.child_window(title="Save and close", class_name="Button").click_input()
      message = run.app.window(class_name="#32770", visible_only=True)
      message.wait("visible enabled", timeout=10)
      handle, seen = message.handle, []
      other = subprocess.Popen(["charmap.exe"])   # Notepad hands over to another process
      try:
         time.sleep(2.0)
         program = Application(backend="win32").connect(process=other.pid, timeout=10).top_window()
         for turn in (1, 2):
            program.set_focus()
            time.sleep(2.0)   # past the second in which TR4W takes an activation for its own echo
            run.journal.perform("Alt-Tab back to TR4W", lambda: send_keys("%{TAB}"))
            time.sleep(1.5)
            ImageGrab.grab().save(run.output / ("message-in-front-%d.png" % turn))
            seen.append(ctypes.windll.user32.GetForegroundWindow() == handle)
      finally:
         other.kill()
         run.facts["message_in_front"] = seen
         ctypes.windll.user32.PostMessageW(handle, 0x10, 0, 0)   # WM_CLOSE: also when it is covered
         message.wait_not("visible", timeout=10)
         run.journal.perform("Cancel the editor", editor.child_window(title="Cancel", class_name="Button").click_input)
         answer_question(run.app, "Save your changes", run.journal, timeout=1)
         editor.wait_not("visible", timeout=10)
         run.cancel()
      expect(seen == [True, True], "The message had the keyboard after Alt-Tab: " + repr(seen))
      return seen

   def from_the_wizard():
      return hosted(run, judge)

   def nothing_defined():
      expect(not run.data().get("keyers"), "A keyer was stored: " + repr(run.data().get("keyers")))

   if run.step("start", run.open_log):
      run.step("preferences", from_preferences)
      run.step("message-in-front", message_in_front)
      run.step("wizard", from_the_wizard)
      run.step("nothing-stored", nothing_defined)


def seed_keyers(data):
   data["settings"].setdefault("Log", {})["DebugLevel"] = "llTrace"   # a retry that fails is told there only
   data["settings"]["My"]["Call"] = "W1AW"
   data["keyers"] = [{"id": "{00000000-0000-0000-0000-00000000000%d}" % number, "name": name, "kind": KIND, "port": port,
      "wkKeyerMode": "IAMBIC B", "wkSidetoneFrequency": tone, "wkRadio1KeyPort": 1, "wkRadio2KeyPort": 2}
      for number, name, port, tone in ((1, "NONE CHOSEN", "COM77", ""), (2, "FOUR THOUSAND", "COM78", "4000"))]


def absent_port(window):
   """The row of the port list for an adapter that is not plugged in."""
   try:
      with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"HARDWARE\DEVICEMAP\SERIALCOMM") as key:
         present = winreg.QueryInfoKey(key)[1]
   except FileNotFoundError:
      present = 0
   if present:
      raise RuntimeError("Windows has a serial port, and this case may open none")
   rows = [row for row in search_boxes(window)[0].matches() if row.startswith("COM")]
   if not rows:
      raise RuntimeError("TR4W lists no port to choose")
   return rows[0]


def sidetone_steps(run, absent=False):
   def editor_from(caption):
      control, = [c for c in run.prefs.descendants(class_name="Button") if c.is_visible() and c.window_text() == caption]
      run.journal.perform(caption, control.click_input)
      spec = run.app.window(title="CW keying device", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      return run.app.window(handle=spec.handle)

   def edit(name):
      select_page(run.prefs, run.log, KEYERS_PAGE)
      listing, = [ListBoxWrapper(c.handle) for c in run.prefs.descendants(class_name="LCLListBox") if c.is_visible()]
      rows = listing.item_texts()
      index, = [i for i, text in enumerate(rows) if name in text]
      rect = listing.item_rect(index)
      listing.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
      time.sleep(0.3)
      return editor_from("Edit...")

   def sidetone(window):
      """The box right of Keyer mode, the first row of the group."""
      group = box_of(group_of(window))
      return [box for box in search_boxes(window) if group[1] <= box.rectangle().mid_point().y <= group[3]][1]

   def sidetone_on(window):
      box, = [c for c in window.descendants(class_name="Button") if c.is_visible() and c.window_text() == "Sidetone on"]
      return box.get_check_state() == 1

   def close(window, caption):
      run.journal.perform(caption, window.child_window(title=caption, class_name="Button").click_input)
      answer_question(run.app, "Save your changes", run.journal, timeout=1)
      window.wait_not("visible", timeout=10)

   def stored(name):
      return next(keyer.get("wkSidetoneFrequency") for keyer in run.data()["keyers"] if keyer["name"] == name)

   def a_new_one():
      run.open()
      select_page(run.prefs, run.log, KEYERS_PAGE)
      window = editor_from("Add...")
      capture(window, run.output / "new-keyer.png")
      seen = {"sidetone": sidetone(window).window_text(), "on": sidetone_on(window), "ports": search_boxes(window)[0].matches()}
      close(window, "Cancel")
      run.cancel()
      expect((seen["sidetone"], seen["on"]) == (OWN, True), "A new keyer shows " + repr(seen))
      return seen

   def new_one_saved():
      """Add, a name and a port, no sidetone; saved, and opened again."""
      run.open()
      select_page(run.prefs, run.log, KEYERS_PAGE)
      window = editor_from("Add...")
      run.type_over(plain_edits(window)[0], "ADDED")
      port = absent_port(window)
      search_boxes(window)[0].choose(port)
      close(window, "Save and close")
      run.save_prefs(close=True)
      seen = {"port": port, "stored": stored("ADDED")}
      expect(seen["stored"] in ("", None), "Stored: " + repr(seen["stored"]))
      close(shown("ADDED", OWN), "Cancel")
      run.cancel()
      return seen

   def wizard_result():
      """Create configuration with no sidetone chosen, and what the result page says."""
      seen = {}

      def look(_, window, name):
         seen["port"] = absent_port(window)
         search_boxes(window)[0].choose(seen["port"])
         next_page(window, "Create configuration", run.journal)
         time.sleep(3.0)
         seen["result"] = result_memo(window).window_text()
         if has_button(window, SHOW_DETAILS):
            button(window, SHOW_DETAILS).click_input()
            time.sleep(0.5)
            seen["details"] = result_memo(window).window_text()
         capture(window, run.output / "wizard-result.png")
      hosted(run, look)
      seen["stored"] = [(keyer["name"], keyer.get("wkSidetoneFrequency")) for keyer in run.data()["keyers"]]
      run.facts["wizard_result"] = seen
      lines = [line for line in seen.get("details", "").splitlines() if "sidetone" in line.lower()]
      expect(len(lines) == 1 and "4000" not in lines[0] and "-" in lines[0], "The result page says " + repr(seen))
      expect(dict(seen["stored"]).get("WinKeyer") in ("", None), "Stored: " + repr(seen["stored"]))
      return seen

   def shown(name, wanted):
      run.open()
      window = edit(name)
      text = sidetone(window).window_text().strip()
      capture(window, run.output / (name.lower().replace(" ", "-") + "-" + ("own" if wanted == OWN else wanted) + ".png"))
      expect(text == wanted, name + " shows " + repr(text) + ", not " + repr(wanted))
      return window

   def stays_own():
      window = shown("NONE CHOSEN", OWN)
      name = plain_edits(window)[0]
      run.type_over(name, "NONE CHOSEN 2")   # a change, so that Save has something to write
      close(window, "Save and close")
      run.save_prefs(close=True)
      expect(stored("NONE CHOSEN 2") in ("", None), "Stored: " + repr(stored("NONE CHOSEN 2")))
      close(shown("NONE CHOSEN 2", OWN), "Cancel")
      run.cancel()
      return stored("NONE CHOSEN 2")

   def chosen():
      window = shown("NONE CHOSEN 2", OWN)
      box = sidetone(window)
      seen = {"choices": box.matches()}
      box.choose("666")
      close(window, "Save and close")
      run.save_prefs(close=True)
      expect(stored("NONE CHOSEN 2") == "666", "Stored: " + repr(stored("NONE CHOSEN 2")))
      close(shown("NONE CHOSEN 2", "666"), "Cancel")
      run.cancel()
      return seen

   def four_thousand():
      close(shown("FOUR THOUSAND", "4000"), "Cancel")
      run.cancel()

   def in_the_wizard():
      seen = {}

      def look(_, window, name):
         seen["sidetone"], seen["on"] = sidetone(window).window_text(), sidetone_on(window)
         seen["ports"] = search_boxes(window)[0].matches()
         capture(window, run.output / "wizard-keyer.png")
      hosted(run, look)
      expect((seen["sidetone"], seen["on"]) == (OWN, True), "The wizard's page shows " + repr(seen))
      return seen

   def no_port_opened():
      lines = [line for line in run.log.read_text(encoding="utf-8", errors="replace").splitlines()
         if "Created WinKeyer thread" in line or "Created WK thread" in line]   # tried, and open
      expect(not lines, "A port was tried or opened: " + repr(lines))

   def while_it_retries():
      """The CW box of the main window for a minute with the keyer's port absent, and
      how long TR4W takes to answer a message meanwhile."""
      seen = {"box": [text for text in run.texts().values() if text.startswith(("WK", "CW:"))]}
      ImageGrab.grab().save(run.output / "keyer-absent.png")
      run.take_log_line_count()
      slowest, end = 0.0, time.monotonic() + 60
      while time.monotonic() < end:
         asked = time.monotonic()
         run.expect_answering("a retry of the keyer")
         slowest = max(slowest, time.monotonic() - asked)
         time.sleep(0.2)
      seen.update(slowest_answer_s=round(slowest, 3), retries=[line for line in run.new_log_lines() if "[WinKey] not back yet" in line])
      call, _ = entry_fields(run.main)
      call.type_keys("W1AW")
      time.sleep(0.5)
      seen["typed"] = call.window_text()
      run.clear_entry()
      seen["box_after"] = [text for text in run.texts().values() if text.startswith(("WK", "CW:"))]
      ImageGrab.grab().save(run.output / "keyer-absent-after-a-minute.png")
      run.facts["while_it_retries"] = seen
      expect(seen["box"] == ["WK"] and seen["box_after"] == ["WK"], "The CW box says " + repr(seen))
      expect(25 <= len(seen["retries"]) <= 31, "Retries in a minute: " + str(len(seen["retries"])))
      expect(slowest < 1.0 and seen["typed"] == "W1AW", "TR4W is slow: " + repr(seen))
      return seen

   if not run.step("start", run.open_log):
      return
   if absent:
      if run.step("wizard-result", wizard_result):
         run.step("while-it-retries", while_it_retries)
   else:
      run.step("a-new-one", a_new_one)
      run.step("a-new-one-saved", new_one_saved)
      if run.step("stays-own", stays_own):
         run.step("666", chosen)
      run.step("4000-where-chosen", four_thousand)
      run.step("wizard", in_the_wizard)
      run.step("no-port-opened", no_port_opened)
      run.step("wizard-result", wizard_result)   # last: TR4W then tries the port, which is absent


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   if phase == "bench-keyer-sidetone":
      job.seed(seed_keyers)
      return guarded(job, lambda: sidetone_steps(job))
   if phase == "bench-keyer-absent":
      job.seed(seed_keyers)
      return guarded(job, lambda: sidetone_steps(job, absent=True))
   return guarded(job, lambda: steps(job))
