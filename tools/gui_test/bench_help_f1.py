"""Issue 568: F1 in a settings window is help, and never sends CW.

   bench-help-f1   With the WinKeyer emulator (tools/winkey_peer) as TR4W's keyer. In
                   Preferences, the setup wizard and the radio, keyer, UDP destination and
                   external logger windows, F1 is held down on a control with help and on
                   one without. With help one window opens, F1 held in it opens no second
                   one, and Esc gives the keyboard back to the window it came from. The
                   emulator receives no character, and TR4W makes no CW message.

THE CONTROL, before and after all that: F1 in the call window does reach the emulator, and
the very check that the windows must pass fails there.

F1 is held as a keyboard does it: the key goes down again and again before it goes up.
Nothing is saved, no serial port is opened (bench_keyer_peer) and nothing is keyed.
"""

import time

from PIL import ImageGrab
import win32api
import win32con
import win32gui

from bench_enter import ADDED
from bench_keyer_editor import KEYERS_PAGE
from bench_keyer_peer import CONNECTED, PORT, Emulator, PeerRun, seed
from bench_parks398 import expect
from bench_setup_wizard import button, field_by_caption, wait_wizard
from input_ui import dismiss, new_windows, owned_windows, window_body
from preferences_audit import focus_info, navigation_tree, select_page
from prefs_run import guarded
from qso_entry import entry_fields
from search_box import plain_edits
from session import capture, select_menu

REPEATS = 25
NOWHERE = (640, 799)   # the taskbar: F1 is about the control under the mouse first
# Step, page of Preferences, title of the window that Add opens.
EDITORS = (("radio", 26, "Radio"), ("keyer", KEYERS_PAGE, "CW keying device"), ("udp-destination", 5, "UDP Destination"),
   ("external-logger", 17, "External logger"))


def press_f1(times):
   for _ in range(times):
      win32api.keybd_event(win32con.VK_F1, 0x3B, 0, 0)
      time.sleep(0.04)
   win32api.keybd_event(win32con.VK_F1, 0x3B, win32con.KEYEVENTF_KEYUP, 0)
   time.sleep(0.6)


class HelpRun(PeerRun):
   def __init__(self, emulator, *arguments):
      super().__init__(*arguments)
      self.emulator = emulator
      self.heard = 0

   def listen(self):
      self.heard = len(self.emulator.keyed())
      self.take_log_line_count()

   def nothing_sent(self):
      """No character has come to the emulator since listen(), and TR4W made no message."""
      keyed = self.emulator.keyed()[self.heard:]
      made = [line for line in self.new_log_lines() if ADDED.search(line)]
      expect(not keyed and not made, "Sent to the keyer: " + repr(keyed) + "; made by TR4W: " + repr(made))

   def keyer_is_there(self):
      deadline = time.monotonic() + 15
      while time.monotonic() < deadline:
         box = [text for text in self.texts().values() if text.startswith(("WK", "CW:"))]
         if box == [CONNECTED]:
            return
         time.sleep(0.3)
      raise AssertionError("The CW box says " + repr(box))

   def focus(self, window, control):
      win32api.SetCursorPos(NOWHERE)
      control.set_focus()
      time.sleep(0.3)
      at = focus_info(window)["handle"]
      if at != control.handle or win32gui.GetForegroundWindow() != window.handle:
         raise RuntimeError("The keyboard is not in the control: " + repr((at, control.handle)))

   def help_window(self, known):
      opened = new_windows(self.app.process, known)
      expect(len(opened) == 1, "Held F1 opened " + repr(opened))
      handle, = opened
      help_form = self.app.window(handle=handle)
      memo, = [c for c in help_form.descendants(class_name="Edit") if c.is_visible()]
      expect(len(memo.window_text()) > 20, "The help says " + repr(memo.window_text()))
      expect(win32gui.GetForegroundWindow() == handle, "The help window has not the keyboard")
      return help_form, {"title": help_form.window_text(), "text": memo.window_text()}

   def asks_for_help(self, window, control, name, over=None):
      """F1 held on CONTROL, or on OVER under the mouse; what the help said."""
      known = set(owned_windows(self.app.process))
      self.focus(window, control)
      if over is not None:
         rect = over.rectangle()
         win32api.SetCursorPos((rect.mid_point().x, rect.mid_point().y))
         time.sleep(0.3)
      self.journal.perform("hold F1 in " + name, lambda: press_f1(REPEATS))
      help_form, seen = self.help_window(known)
      capture(help_form, self.output / ("help-" + name + ".png"), focus=False)
      self.journal.perform("hold F1 in the help window", lambda: press_f1(REPEATS))
      self.help_window(known)
      help_form.type_keys("{ESC}")
      time.sleep(0.5)
      expect(not new_windows(self.app.process, known), "Esc left the help open")
      expect(win32gui.GetForegroundWindow() == window.handle, "The keyboard went to "
         + repr(win32gui.GetWindowText(win32gui.GetForegroundWindow())))
      return seen

   def judge(self, window, name, helped, bare):
      """F1 on HELPED, which has help, and on BARE, which has none."""
      self.listen()
      known = set(owned_windows(self.app.process))
      try:
         self.focus(window, bare)
         self.journal.perform("hold F1 on a control without help in " + name, lambda: press_f1(REPEATS))
         ImageGrab.grab().save(self.output / ("no-help-" + name + ".png"))
         opened = new_windows(self.app.process, known)
         told = [window_body(self.app, handle) for handle in opened]
         for handle in opened:   # judged below, after what F1 does on a control with help
            self.app.window(handle=handle).type_keys("{ESC}")
            time.sleep(0.5)
         front = win32gui.GetForegroundWindow()
         seen = self.asks_for_help(window, helped, name)
         self.nothing_sent()
         expect(not opened, "F1 on a control without help opened " + repr(told))
         expect(front == window.handle, "F1 without help took the keyboard away")
      finally:
         for handle in new_windows(self.app.process, known):
            dismiss(self.app, handle, self.journal, ("Close", "OK"))
      return seen


def steps(run):
   def start():
      run.emulator.start()
      run.launch_with = ("--winkeyer-test-port", str(PORT))
      title = run.open_log()
      run.keyer_is_there()
      ImageGrab.grab().save(run.output / "connected.png")
      time.sleep(1.0)
      return title

   def control():
      """F1 in the call window: the CQ reaches the emulator, and nothing_sent says so."""
      run.keyer_is_there()
      call, _ = entry_fields(run.main)
      win32api.SetCursorPos(NOWHERE)
      call.click_input()
      run.listen()
      run.journal.perform("F1 in the call window", lambda: press_f1(1))
      deadline = time.monotonic() + 40
      while time.monotonic() < deadline and not any("status byte" in line and "busy=False" in line for line in run.new_log_lines()):
         time.sleep(0.3)
      keyed = run.emulator.keyed()[run.heard:]
      expect("CQ" in keyed and "W1AW" in keyed, "The emulator got " + repr(keyed))
      try:
         run.nothing_sent()
      except AssertionError as told:
         return {"keyed": keyed, "the check says": str(told)}
      raise AssertionError("The check for CW does not see " + repr(keyed))

   def preferences():
      run.open()
      try:
         speed, _ = run.find("CODE SPEED")
         bare = button(run.prefs, "Cancel")
         seen = run.judge(run.prefs, "preferences", speed, bare)
         run.listen()
         mouse = run.asks_for_help(run.prefs, bare, "preferences-mouse", over=speed)
         run.nothing_sent()
         expect(mouse == seen, "Under the mouse: " + repr(mouse))
         return seen
      finally:
         run.cancel()

   def tree_and_search():
      """The two controls of Preferences that are not a setting."""
      run.open()
      try:
         tree = navigation_tree(run.prefs)
         search = min(plain_edits(run.prefs), key=lambda c: (c.rectangle().left, c.rectangle().top))
         run.listen()
         told, known = {}, set(owned_windows(run.app.process))
         for name, control in (("tree", tree), ("search", search)):
            run.focus(run.prefs, control)
            run.journal.perform("hold F1 in the " + name, lambda: press_f1(REPEATS))
            ImageGrab.grab().save(run.output / ("no-help-" + name + ".png"))
            for handle in new_windows(run.app.process, known):
               told[name] = window_body(run.app, handle)
               run.app.window(handle=handle).type_keys("{ESC}")
               time.sleep(0.5)
         run.nothing_sent()
         expect(not told, "F1 opened help: " + repr(told))
      finally:
         run.cancel()

   def editor(name, page, title):
      def action():
         run.open()
         try:
            select_page(run.prefs, run.log, page)
            add, = [c for c in run.prefs.descendants(class_name="Button") if c.is_visible() and c.window_text().startswith("Add")]
            run.journal.perform("Add", add.click_input)
            spec = run.app.window(title=title, class_name="Window", visible_only=True)
            spec.wait("visible enabled", timeout=10)
            window = run.app.window(handle=spec.handle)
            try:
               return run.judge(window, name, plain_edits(window)[0], button(window, "Cancel"))
            finally:
               leave(window, "Cancel")
         finally:
            run.cancel()
      return action

   def leave(window, caption):
      known = set(owned_windows(run.app.process))
      run.journal.perform(caption, button(window, caption).click_input)
      time.sleep(0.8)
      for handle in new_windows(run.app.process, known):
         dismiss(run.app, handle, run.journal, ("No", "Discard setup"))
      window.wait_not("visible", timeout=10)

   def wizard():
      select_menu(run.main, ("Tools", "Setup Wizard"), run.journal)
      window = run.app.window(handle=wait_wizard(run.app, run.journal).handle)
      time.sleep(0.5)
      try:
         return run.judge(window, "wizard", field_by_caption(window, "Callsign:"), button(window, "Cancel"))
      finally:
         leave(window, "Cancel")

   def nothing_defined():
      """Every window was canceled, so the one keyer is all there is."""
      data = run.data()
      held = {key: len(data.get(key) or []) for key in ("radios", "keyers", "externalLoggers")}
      expect(held == {"radios": 0, "keyers": 1, "externalLoggers": 0}, "Stored: " + repr(held))

   if not run.step("start", start) or not run.step("control-before", control):
      return
   run.step("preferences", preferences)
   run.step("tree-and-search", tree_and_search)
   for entry in EDITORS:
      run.step(entry[0], editor(*entry))
   run.step("wizard", wizard)
   run.step("control-after", control)
   run.step("nothing-defined", nothing_defined)


def run(root, run_name, output, journal, phase):
   emulator = Emulator(output, tell=True)
   job = HelpRun(emulator, root, run_name, output, journal)

   def settings(data):
      seed(data)
      data["settings"]["Country"] = {"UpdateCheckOnStartup": False}
   job.seed(settings)
   try:
      return guarded(job, lambda: steps(job))
   finally:
      emulator.stop()
