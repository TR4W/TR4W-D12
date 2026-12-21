"""Special calls (2026-12-20): the Preferences list, the band map and the
DX cluster console, on the seed's CW Open log.

The only cluster is bench_backup_mult_slides.MockCluster on 127.0.0.1; no
radio, no keyer.
   bench-special-light  the list edited in Preferences, spots, a colour and other
                        settings changed and changed back, both right-click
                        menus, a second start of the program.
   bench-special-dark   the same drawing with the guest's WINDOW and WINDOW TEXT
                        system colours made dark for the run (SetSysColors) and
                        put back at the end. TR4W has no theme of its own; its
                        band map and console use the system's window colour.

   bench-special-leftover  what the Call and Note boxes still hold when
                        Preferences closes and opens again, and what a later,
                        unrelated Save does with it.
   bench-special-follow  Preferences left open on the list while a call is added
                        and removed by right-click, on the band map and in the
                        cluster window.

The grid, the band map and the console paint their own text, so the verdicts
come from tr4w.json, the popup menus' captions and pixels; the look is for a
person with the screenshots.
"""

import ctypes
from ctypes import wintypes
import json
import time
import traceback

from PIL import Image, ImageGrab
import win32gui
import win32process
from pywinauto import mouse
from pywinauto.controls.win32_controls import ListBoxWrapper
from pywinauto.keyboard import send_keys

from bench_backup_mult_slides import MockCluster, CLUSTER_NAME, PORT, window_titled
from bench_preferences import search_control, write_value
from input_ui import ocr
from session import capture, click_context_menu, close_normally, launch
from window_capture import visible_frame
from contest_logs import logs_in

# In frequency order. K1ABC, TM2026WARC and N5DX are listed; the rest are not.
SPOTS = [
   ("W9ZZX", "7003.0", "W1XYZ", "PLAIN SPOT"),
   ("W9ZZX", "7006.0", "K1ABC", "LISTED"),
   ("W9ZZX", "7009.0", "N2QRS", "PLAIN"),
   ("W9ZZX", "7012.0", "VE3/K1ABC/QRP", "LONG LISTED"),
   ("W9ZZX", "7015.0", "K1ABCD", "NOT LISTED"),
   ("W9ZZX", "7018.0", "TM2026WARC", "TEN LISTED"),
   ("W9ZZX", "7021.0", "N5DX", "SAVED ON CLOSE"),
   ("W9ZZX", "7024.0", "W4AAA", "PLAIN"),
   ("W9ZZX", "7027.0", "W6BBB", "PLAIN"),
   ("W9ZZX", "7030.0", "K9CCC", "PLAIN"),
   ("W9ZZX", "7033.0", "K0DDD", "PLAIN"),
   ("W9ZZX", "7036.0", "N7EEE", "PLAIN"),
]


def expect(condition, message):
   if not condition:
      raise AssertionError(message)


OWNED = {"pid": None}


def owner(point):
   return win32process.GetWindowThreadProcessId(win32gui.WindowFromPoint(tuple(point)))[1]


def click_at(coords, button="left"):
   """A click that can only land in the TR4W under test. A control scrolled out
   of its page still has a rectangle, and that point may be the taskbar."""
   if owner(coords) != OWNED["pid"]:
      raise RuntimeError("Refusing a click outside TR4W at " + repr(tuple(coords)))
   mouse.click(button=button, coords=tuple(coords))


def press(control):
   middle = control.rectangle().mid_point()
   click_at((middle.x, middle.y))


def type_keys(text):
   front = win32process.GetWindowThreadProcessId(win32gui.GetForegroundWindow())[1]
   if front != OWNED["pid"]:
      raise RuntimeError("Refusing to type while another program is in front: " + text)
   send_keys(text)


class Job:
   def __init__(self, root, run_name, output, journal, cluster):
      self.root, self.run_name, self.run = root, run_name, root / "runs" / run_name
      self.output, self.journal, self.cluster = output, journal, cluster
      self.facts, self.failures, self.steps = {}, [], {}
      self.app = self.main = None

   def save(self):
      self.facts["steps"] = self.steps
      (self.output / "facts.json").write_text(json.dumps(self.facts, indent=3, default=str), encoding="utf-8")

   def step(self, name, action):
      try:
         self.steps[name] = {"ok": True, "saw": action()}
      except Exception as error:
         self.steps[name] = {"ok": False, "error": repr(error), "trace": traceback.format_exc()}
         self.failures.append(name + ": " + repr(error))
         try:
            ImageGrab.grab().save(self.output / ("failed-" + name + ".png"))
            if win32gui.FindWindow("#32768", None):   # only a menu: Esc closes Preferences
               type_keys("{ESC}")
         except Exception:
            pass
      self.save()

   def stored(self):
      data = json.loads((self.run / "tr4w.json").read_text(encoding="utf-8-sig"))
      return data.get("settings", {}).get("BandMap", {}).get("SpecialCalls")

   def screen(self, name):
      """The whole desktop, touching no focus: a menu may be up."""
      time.sleep(0.4)
      ImageGrab.grab().save(self.output / (name + ".png"))

   def enlarge(self, name, box=None, times=4):
      with Image.open(self.output / (name + ".png")) as image:
         part = image.convert("RGB").crop(box) if box else image.convert("RGB")
         part.resize((part.width * times, part.height * times), Image.NEAREST).save(
            self.output / (name + "-x" + str(times) + ".png"))

   def start(self):
      databases = list(logs_in(self.run, "CWOPEN*.db"))
      if len(databases) != 1:
         raise RuntimeError("Needs the one CW Open seed log")
      self.app = self.journal.perform("launch", lambda: launch(self.root, self.run_name, databases[0].name))
      (self.run / "bench-workflow.json").write_text(json.dumps({"pid": self.app.process}), encoding="utf-8")
      self.main = self.app.window(title_re=r"TR4W v.*CWOPEN.*")
      self.main.wait("visible enabled", timeout=30)
      OWNED["pid"] = self.app.process
      time.sleep(1.5)

   def window(self, title, menu):
      found = window_titled(self.app, title)
      if found is None:
         self.journal.perform("open " + menu, lambda: self.main.menu_select("Windows->" + menu))
         time.sleep(1.5)
         found = window_titled(self.app, title)
      if found is None:
         raise RuntimeError("No window titled " + title + ": " + repr([w.window_text() for w in self.app.windows()]))
      return found

   def connect(self):
      telnet = self.window("DX Cluster", "DX Cluster")
      if not self.cluster.accepted.wait(8):
         button = [c for c in telnet.descendants(class_name="Button") if c.window_text().replace("&", "") == "Connect"]
         button[0].click_input()
         expect(self.cluster.accepted.wait(10), "TR4W did not connect to the mock cluster")
      time.sleep(2.0)
      telnet.move_window(x=20, y=430, width=760, height=330)
      self.window("Bandmap", "Band Map").move_window(x=800, y=60, width=460, height=190)
      # The first line after the login prompt is not a line of its own.
      self.cluster._send("\r\n")
      time.sleep(0.5)
      return "connected"

   def push(self, spots=SPOTS):
      self.cluster.push(spots)
      time.sleep(2.0)

   # -- the band map ------------------------------------------------------
   def grid(self):
      window = self.window("Bandmap", "Band Map")
      children = [c for c in window.descendants() if c.is_visible() and c.class_name() == "Window"
         and c.rectangle().height() > 40]
      return max(children, key=lambda c: c.rectangle().width() * c.rectangle().height())

   def cells(self):
      """{call: (x, y)} in screen coordinates. The map fills columns downwards
      in frequency order; rows are found as the frequency blocks' runs of one
      colour at the left edge, one pixel of window background between them."""
      window = self.window("Bandmap", "Band Map")
      window.set_focus()
      time.sleep(0.4)
      grid = self.grid()
      rect = grid.rectangle()
      image = ImageGrab.grab(bbox=(rect.left, rect.top, rect.right, rect.bottom)).convert("RGB")
      background = image.getpixel((0, image.height - 2))
      column = [image.getpixel((3, y)) for y in range(image.height)]
      rows, start = [], None
      for y, pixel in enumerate(column + [background]):
         if pixel != background and start is None:
            start = y
         if pixel == background and start is not None:
            if y - start >= 8:
               rows.append((start + y) // 2)
            start = None
      if len(rows) < 2:
         raise RuntimeError("Cannot see the map's rows: " + repr(rows))
      width = 135
      line = [image.getpixel((x, rows[0])) for x in range(image.width)]
      self.facts["map_geometry"] = {"grid": str(rect), "rows": rows, "background": background,
         "first_row_colours": [repr(line[x]) for x in (3, 60, 70, 80, 130, 138, 200)]}
      found = {}
      for index, spot in enumerate(SPOTS):
         col, row = divmod(index, len(rows))
         x = col * width + 100
         if x < image.width:
            found[spot[2]] = (rect.left + x, rect.top + rows[row])
      return found

   def shoot_map(self, name):
      window = self.window("Bandmap", "Band Map")
      capture(window, self.output / (name + ".png"))
      self.enlarge(name)
      return self.fill_and_ink(name)

   def fill_and_ink(self, name):
      """The commonest colours of the picture: what fills and texts are there."""
      with Image.open(self.output / (name + ".png")) as image:
         counts = sorted(image.convert("RGB").getcolors(1 << 24), reverse=True)[:14]
      return [[count, "#%02X%02X%02X" % colour] for count, colour in counts]

   def console(self):
      window = self.window("DX Cluster", "DX Cluster")
      lists = [c for c in window.descendants(class_name="LCLListBox") if c.is_visible()]
      return window, ListBoxWrapper(max(lists, key=lambda c: c.rectangle().height()).handle)

   def shoot_console(self, name):
      window, listing = self.console()
      capture(window, self.output / (name + ".png"))
      frame = visible_frame(window.handle)
      rect = listing.rectangle()
      self.enlarge(name, (rect.left - frame[0], rect.top - frame[1],
         min(rect.left + 420, rect.right) - frame[0], rect.bottom - frame[1]), 3)
      return listing.item_texts()[-14:]

   def console_point(self, needle):
      """The newest console row holding NEEDLE."""
      _, listing = self.console()
      texts = listing.item_texts()
      index = max(i for i, text in enumerate(texts) if needle in text)
      rect = listing.item_rect(index)
      expect(0 <= rect.top and rect.bottom <= listing.client_rect().bottom, "Row is not in view: " + needle)
      origin = listing.rectangle()
      return (origin.left + 60, origin.top + (rect.top + rect.bottom) // 2), texts[index]

   def menu_captions(self):
      from pywinauto import Desktop
      import win32gui
      menu = Desktop(backend="win32").window(class_name="#32768", visible_only=True)
      menu.wait("visible", timeout=5)
      handle = win32gui.SendMessage(menu.handle, 0x01E1, 0, 0)
      read = ctypes.WinDLL("user32").GetMenuStringW
      read.argtypes = [wintypes.HMENU, wintypes.UINT, wintypes.LPWSTR, ctypes.c_int, wintypes.UINT]
      rows = []
      for index in range(win32gui.GetMenuItemCount(handle)):
         text = ctypes.create_unicode_buffer(512)
         read(handle, index, text, 512, 0x400)
         state = win32gui.GetMenuState(handle, index, 0x400)
         rows.append({"text": text.value, "enabled": not state & 3})
      return rows

   def right_click(self, point, name):
      click_at(button="right", coords=point)
      time.sleep(0.6)
      captions = self.menu_captions()
      self.screen(name)
      return captions

   # -- Preferences -------------------------------------------------------
   def preferences(self, term):
      self.journal.perform("open Preferences", lambda: self.main.type_keys("^j"))
      # The "Save your changes" question has the same title.
      prefs = self.app.window(title="TR4W Preferences", class_name="Window", visible_only=True)
      prefs.wait("visible enabled", timeout=10)
      prefs = self.app.window(handle=prefs.handle)
      control, seen = search_control(prefs, term, self.output, self.journal)
      time.sleep(0.4)
      return prefs, control, seen

   def close_and_answer(self, prefs, caption, answer="No", name="question-on-cancel"):
      """Press CAPTION ("X" is the title bar's), answer a "Save your changes"
      question with ANSWER; its body, or None when nothing was asked."""
      from input_ui import dismiss, new_windows, owned_windows, window_body
      known, asked = owned_windows(self.app.process), None
      if caption == "X":
         frame = visible_frame(prefs.handle)
         self.journal.perform("click X", lambda: click_at((frame[2] - 24, frame[1] + 13)))
      else:
         self.journal.perform(caption, lambda: prefs.child_window(title=caption).click_input())
      time.sleep(0.8)
      for handle in new_windows(self.app.process, known) if prefs.exists(timeout=0) and prefs.is_visible() else {}:
         asked = window_body(self.app, handle)
         expect(caption in ("Cancel", "X") and "Save your changes" in asked, "Unexpected window: " + asked)
         self.screen(name)
         dismiss(self.app, handle, self.journal, answers=(answer,))
      time.sleep(0.8)
      return asked

   def close_preferences(self, prefs, caption="Save and close"):
      """Returns the body of a question Cancel asked, answered No, or None."""
      asked = self.close_and_answer(prefs, caption)
      prefs.wait_not("visible", timeout=10)
      return asked

   def colour(self, value, name=None):
      prefs, control, seen = self.preferences("BAND MAP SPECIAL CALL COLOR")
      write_value(control, seen, value, self.journal)
      if name:
         capture(prefs, self.output / (name + ".png"))
      self.close_preferences(prefs)
      data = json.loads((self.run / "tr4w.json").read_text(encoding="utf-8-sig"))
      return {"was": seen["value"], "now": value,
         "in_file": data.get("settings", {}).get("BandMap", {}).get("SpecialCallColor")}


class Editor:
   """The special calls editor in Preferences (redesigned 2026-12-20): a Call
   and a Note box with Add, a message line, a list that is only read, Remove.
   The list paints itself, so a row is read by clicking it and reading the two
   boxes it fills."""

   HEADER = ROW = 22

   def __init__(self, job, prefs, scroll=True):
      self.job, self.prefs = job, prefs
      if scroll:
         self.scroll(-3)
      buttons = {}
      for control in prefs.descendants(class_name="Button"):
         if control.is_visible() and control.window_text().replace("&", "") in ("Add", "Remove"):
            buttons.setdefault(control.window_text().replace("&", ""), []).append(control)
      if sorted(buttons) != ["Add", "Remove"] or any(len(v) != 1 for v in buttons.values()):
         raise RuntimeError("Editor buttons not unique: " + repr({k: len(v) for k, v in buttons.items()}))
      self.add, self.remove = buttons["Add"][0], buttons["Remove"][0]
      add, remove = self.add.rectangle(), self.remove.rectangle()
      boxes = sorted([c for c in prefs.descendants(class_name="Edit") if c.is_visible()
         and c.rectangle().top <= add.mid_point().y <= c.rectangle().bottom and c.rectangle().right <= add.left + 2
         and c.rectangle().left >= remove.left - 4], key=lambda c: c.rectangle().left)
      if len(boxes) != 2:
         raise RuntimeError("Not two boxes on the Add line: " + repr([str(c.rectangle()) for c in boxes]))
      self.call, self.note = boxes
      grids = [c for c in prefs.descendants(class_name="Window") if c.is_visible()
         and add.bottom <= c.rectangle().top and c.rectangle().bottom <= remove.top
         and remove.top - c.rectangle().bottom < 12 and 150 <= c.rectangle().height() <= 200]
      if len(grids) != 1:
         raise RuntimeError("Editor grid not unique: " + repr([str(c.rectangle()) for c in grids]))
      self.grid = grids[0]

   def scroll(self, notch):
      """The wheel turns over the empty strip right of the editor, never over
      a combo, whose value it would change."""
      frame = self.prefs.rectangle()
      point = (frame.left + 832, frame.top + 330)
      expect(owner(point) == OWNED["pid"], "The page is covered")
      for _ in range(14):
         mouse.scroll(coords=point, wheel_dist=notch)
         time.sleep(0.05)
      time.sleep(0.5)

   def layout(self):
      """Rectangles, and which windows around the grid have a scrollbar."""
      frame = self.prefs.rectangle()
      seen = {name: str(c.rectangle()) for name, c in (("prefs", self.prefs), ("call", self.call), ("note", self.note),
         ("add", self.add), ("grid", self.grid), ("remove", self.remove))}
      handle, bars = self.grid.handle, []
      while handle and handle != self.prefs.handle:
         style = win32gui.GetWindowLong(handle, -16)
         bars.append([win32gui.GetClassName(handle), str(win32gui.GetWindowRect(handle)),
            "HSCROLL" if style & 0x100000 else "", "VSCROLL" if style & 0x200000 else ""])
         handle = win32gui.GetParent(handle)
      seen["scrollbars"] = bars
      seen["remove_in_window"] = self.remove.rectangle().bottom < frame.bottom - 60
      return seen

   def boxes(self):
      return [self.call.window_text(), self.note.window_text()]

   def click_row(self, row, column=0):
      area = self.grid.rectangle()
      click_at((area.left + (60 if column == 0 else 260), area.top + self.HEADER + self.ROW * row + 11))
      time.sleep(0.3)

   def rows(self, order=None):
      """{row: [call, note]} for each stored entry, in ORDER, by clicking."""
      count = len(self.job.stored() or [])
      expect(count <= 6, "More rows than the grid shows")
      found = {}
      for row in order or range(count):
         self.click_row(row, column=row % 2)
         found[row] = self.boxes()
      return found

   def lines(self, order=None):
      found = self.rows(order)
      return [" ".join(part for part in found[row] if part) for row in sorted(found)]

   def highlighted(self):
      """The rows not painted in the plain window colour, read right of the
      call's text; no focus is touched."""
      area = self.grid.rectangle()
      image = ImageGrab.grab(bbox=(area.left, area.top, area.right, area.bottom)).convert("RGB")
      colours = [image.getpixel((132, self.HEADER + self.ROW * row + 4)) for row in range(len(self.job.stored() or []))]
      return {"rows": [i for i, colour in enumerate(colours) if colour != (255, 255, 255)], "colours": colours}

   def ink_rows(self):
      """How many rows have a call painted in them. Touches nothing, so it says
      what an open list shows without the clicks that refill the boxes."""
      area = self.grid.rectangle()
      image = ImageGrab.grab(bbox=(area.left, area.top, area.right, area.bottom)).convert("RGB")
      rows = 0
      for row in range((image.height - self.HEADER) // self.ROW):
         cell = image.crop((6, self.HEADER + self.ROW * row + 4, 120, self.HEADER + self.ROW * row + 18))
         rows += len(cell.getcolors(1 << 24)) > 2
      return rows

   def grid_text(self, name):
      """The list alone, as a picture and as OCR reads it."""
      area = self.grid.rectangle()
      path = self.job.output / (name + "-list.png")
      ImageGrab.grab(bbox=(area.left, area.top, area.right, area.bottom)).save(path)
      return ocr(path)

   def fill(self, call=None, note=None):
      for box, text in ((self.call, call), (self.note, note)):
         if text is not None:
            press(box)
            type_keys("^a{BACKSPACE}")
            if text:
               self.job.journal.perform("type " + text, lambda: type_keys(text.replace(" ", "{SPACE}")))
      time.sleep(0.2)

   def shot(self, name, read=True):
      time.sleep(0.4)
      path = self.job.output / (name + ".png")
      capture(self.prefs, path, focus=False)
      try:
         text = ocr(path) if read else ""
      except Exception as error:
         text = "OCR unavailable: " + repr(error)
      return {"stored": self.job.stored(), "boxes": self.boxes(), "ocr": text}

   def add_row(self, call, note=None, how="{ENTER}"):
      """Typed as an operator types it: the call, Tab, the note, Enter."""
      self.fill(call=call, note="")
      press(self.call)
      type_keys("{END}")
      if note:
         type_keys("{TAB}" + note.replace(" ", "{SPACE}"))
      type_keys(how)
      time.sleep(0.4)


TERM = "BAND MAP SPECIAL CALL BONUS STATIONS"


def open_editor(job, scroll=True):
   """Preferences freshly opened on the page; an open one is cancelled first."""
   # exists() ignores visible_only, and a closed Preferences is only hidden.
   for shown in job.app.windows(title="TR4W Preferences", class_name="Window", visible_only=True):
      if shown.is_visible():
         job.close_preferences(job.app.window(handle=shown.handle), "Cancel")
   prefs, _, _ = job.preferences(TERM)
   editor = Editor(job, prefs, scroll)
   expect(editor.boxes() == ["", ""], "Preferences opened with text in the boxes: " + repr(editor.boxes()))
   return prefs, editor


def is_open(prefs):
   return bool(prefs.exists(timeout=0) and prefs.is_visible())


def save_once(job, prefs, wait=2.0):
   """One click on Save and close; says whether Preferences went."""
   job.journal.perform("Save and close", lambda: press(prefs.child_window(title="Save and close").wrapper_object()))
   time.sleep(wait)
   return not is_open(prefs)


def crash_lines(job):
   log = job.run / "tr4w.log"
   return [line for line in log.read_text(encoding="utf-8", errors="replace").splitlines()
      if "[CRASH]" in line][:3] if log.exists() else []


def preferences_steps(job):
   def page():
      """Item 8: the help sentence, the boxes, no sideways scrollbar."""
      prefs, editor = open_editor(job)
      seen = dict(editor.layout(), **editor.shot("08-page-end"))
      editor.scroll(3)
      editor.shot("08b-page-top", read=False)
      flat = " ".join(seen["ocr"].lower().split())
      expect(not any(bar[2] for bar in seen["scrollbars"]), "A horizontal scrollbar: " + repr(seen["scrollbars"]))
      expect("optional short note" in flat, "The end of the help sentence was not read")
      return seen

   def add_three():
      _, editor = open_editor(job)
      seen = {}
      for call in ("K1ABC", "TM2026WARC", "W3LPL"):
         editor.add_row(call)
         seen[call] = {"stored": job.stored(), "boxes": editor.boxes()}
      expect(sorted(job.stored()) == ["K1ABC", "TM2026WARC", "W3LPL"], "Stored: " + repr(seen))
      seen["shot"] = editor.shot("02a-three-listed", read=False)
      return seen

   def rows_keep():
      """Item 2, on a page just opened: add one, click last, first, others."""
      prefs, editor = open_editor(job)
      editor.add_row("K5ZZ")
      stored = job.stored()
      seen = {"after_add": stored, "highlight_after_add": editor.highlighted()}
      editor.shot("02b-k5zz-added", read=False)
      expect(seen["highlight_after_add"]["rows"] == [stored.index("K5ZZ")], "The added row is not the highlighted one: "
         + repr(seen))
      count = len(stored)
      found = {}
      for row in [count - 1, 0] + list(range(1, count - 1)) + [count - 1]:
         editor.click_row(row, column=row % 2)
         found.setdefault(row, []).append(editor.boxes())
         editor.shot("02c-row-" + str(row) + "-clicked", read=False)
      seen["rows"] = found
      seen["after_clicks"] = job.stored()
      seen["closed"] = save_once(job, prefs)
      seen["after_save"] = job.stored()
      expect(all(all(box == [stored[row], ""] for box in found[row]) for row in found), "Rows: " + repr(seen))
      expect(sorted(seen["after_save"]) == ["K1ABC", "K5ZZ", "TM2026WARC", "W3LPL"] and seen["closed"],
         "After Save and close: " + repr(seen))
      _, editor = open_editor(job)
      seen["reopened_rows"] = editor.lines()
      editor.shot("02d-reopened", read=False)
      expect(seen["reopened_rows"] == seen["after_save"], "Reopened: " + repr(seen))
      return seen

   def notes():
      """Item 3."""
      prefs, editor = open_editor(job)
      seen = {}
      editor.fill(call="N2QRS", note="")
      press(editor.call)
      type_keys("{END}")
      for name, keys in (("tab", "{TAB}"), ("note", "old{SPACE}friend"), ("enter", "{ENTER}")):
         type_keys(keys)
         seen[name] = editor.shot("03a-" + name, read=False)
      expect("N2QRS old friend" in seen["enter"]["stored"], "Stored: " + repr(seen))
      row = seen["enter"]["stored"].index("N2QRS old friend")
      editor.click_row(row)
      seen["row_boxes"] = editor.boxes()
      expect(seen["row_boxes"] == ["N2QRS", "old friend"], "Row: " + repr(seen))
      editor.fill(note="club")
      type_keys("{ENTER}")
      seen["changed"] = editor.shot("03b-note-changed", read=False)
      expect("N2QRS club" in seen["changed"]["stored"] and len(seen["changed"]["stored"]) == len(seen["enter"]["stored"]),
         "Changed: " + repr(seen))
      # Straight after an add no row is chosen, so this is the call typed again.
      editor.fill(call="N2QRS")
      type_keys("{ENTER}")
      seen["retyped"] = editor.shot("03c-retyped-no-note")
      expect("already in the list" in seen["retyped"]["ocr"].lower(), "Not refused on screen: " + repr(seen["retyped"]))
      expect("N2QRS club" in job.stored(), "The note went: " + repr(job.stored()))
      editor.fill(call="", note="")
      # The same entry with a new note, typed rather than chosen.
      editor.add_row("N2QRS", "rover")
      seen["typed_new_note"] = job.stored()
      expect("N2QRS rover" in job.stored(), "New note by typing: " + repr(job.stored()))
      seen["closed"] = save_once(job, prefs)
      expect(seen["closed"] and "N2QRS rover" in job.stored(), "After close: " + repr(job.stored()))
      return seen

   def remove():
      """Item 4: another row chosen, an add, then Remove with nothing clicked
      between: the add is undone. Then a chosen row's station."""
      prefs, editor = open_editor(job)
      seen = {}
      # AB1CD/P is listed by its base call; its row must be found all the same.
      for index, (typed, call) in enumerate((("AA1ZZ", "AA1ZZ"), ("AB1CD/P", "AB1CD"))):
         editor.click_row(len(job.stored()) - 1)
         before = job.stored()
         editor.add_row(typed)
         added, light = job.stored(), editor.highlighted()
         editor.shot("04a-added-" + call.lower(), read=False)
         seen[typed] = state = {"added": added, "highlight": light["rows"], "boxes": editor.boxes()}
         expect(light["rows"] == [added.index(call)] and state["boxes"] == ["", ""], "After the add: " + repr(seen))
         job.journal.perform("click Remove", lambda: press(editor.remove))
         state["removed"] = editor.shot("04b-removed-" + call.lower(), read=False)["stored"]
         expect(state["removed"] == before, "Remove did not undo the add: " + repr(seen))
      before = job.stored()
      editor.click_row(len(before) - 1)
      job.journal.perform("click Remove", lambda: press(editor.remove))
      seen["last_removed"] = editor.shot("04d-chosen-removed", read=False)["stored"]
      expect(seen["last_removed"] == before[:-1], "The chosen row's Remove: " + repr((before, seen)))
      seen["closed"] = save_once(job, prefs)
      return seen

   def only_looked():
      """A row clicked and nothing changed, or a call added, then Cancel:
      neither is asked about."""
      prefs, editor = open_editor(job)
      before = job.stored()
      save = prefs.child_window(title="Save").wrapper_object()
      seen = {"save_enabled_on_opening": save.is_enabled()}
      editor.click_row(1)
      seen["save_enabled_after_a_row_click"] = save.is_enabled()
      editor.shot("09a-row-clicked-only", read=False)
      seen["cancel_asked"] = job.close_preferences(prefs, "Cancel")
      prefs, editor = open_editor(job)
      editor.add_row("K9XYZ")
      seen["cancel_asked_after_an_add"] = job.close_preferences(prefs, "Cancel")
      seen["added_then_cancelled"] = [line for line in job.stored() if line not in before]
      expect(not seen["cancel_asked"] and not seen["cancel_asked_after_an_add"], "Cancel asked: " + repr(seen))
      expect(not seen["save_enabled_after_a_row_click"], "Save enabled by a look: " + repr(seen))
      expect(seen["added_then_cancelled"] == ["K9XYZ"], "The add: " + repr(seen))
      return seen

   def typed_then_saved():
      """Item 5: one click on Save and close, no Enter and no Add."""
      prefs, editor = open_editor(job)
      editor.fill(call="N5DX")
      editor.shot("05a-typed-not-added", read=False)
      seen = {"before": job.stored(), "closed": save_once(job, prefs), "after": job.stored()}
      job.screen("05b-after-one-click")
      expect(seen["closed"], "Preferences is still open: " + repr(seen))
      expect("N5DX" in seen["after"], "Not stored: " + repr(seen))
      return seen

   def ready():
      """The drawing steps need these three listed, and few rows."""
      wanted = ("K1ABC", "TM2026WARC", "N5DX")
      missing = [call for call in wanted if not any(line.split()[0] == call for line in job.stored() or [])]
      extra = [line.split()[0] for line in job.stored() or [] if line.split()[0] not in wanted]
      if missing or extra:
         prefs, editor = open_editor(job)
         for call in missing:
            editor.add_row(call)
         for call in extra:
            editor.click_row(next(i for i, line in enumerate(job.stored()) if line.split()[0] == call))
            press(editor.remove)
            time.sleep(0.4)
         job.close_preferences(prefs)
      return {"added_by_driver": missing, "removed_by_driver": extra, "stored": job.stored()}

   for name, action in (("8-page", page), ("2-add-three", add_three), ("2-rows-keep", rows_keep), ("3-notes", notes),
      ("4-remove", remove), ("5-typed-then-saved", typed_then_saved),
      ("extra-only-looked", only_looked), ("ready", ready)):
      job.step(name, action)


def refused_then_close(job):
   """Item 1, LAST: on 2026-12-20 the old editor ended the program here, and
   vm_run stops the worker at the first [CRASH]."""
   listed = job.stored()
   seen = {}

   def judge(name, prefs, editor):
      from preferences_audit import focus_info
      shot = editor.shot(name)
      state = {"open": is_open(prefs), "focus_on_call": focus_info(prefs).get("handle") == editor.call.handle,
         "boxes": shot["boxes"], "reason_read": "not a callsign" in shot["ocr"].lower(), "stored": shot["stored"],
         "call_rect": str(editor.call.rectangle())}
      seen[name] = state
      return state

   # The way the keyboard gets there: "special calls" in the search box lands
   # in the Call box. Nothing scrolls between the refusal and the picture.
   prefs, _, _ = job.preferences("special calls")
   time.sleep(0.4)
   type_keys("HELLO")
   time.sleep(0.3)
   type_keys("{ENTER}")
   time.sleep(0.5)
   editor = Editor(job, prefs, scroll=False)
   judge("01a-hello-enter-by-tab", prefs, editor)
   seen["closed_with_hello"] = save_once(job, prefs)
   judge("01b-after-save-and-close", prefs, editor)
   # The editor scrolled away, then Save and close brings it back?
   editor.scroll(3)
   editor.shot("01c-page-scrolled-to-top", read=False)
   save_once(job, prefs)
   judge("01d-save-from-page-top", prefs, editor)
   # Another page shown, then Save and close.
   search_control(prefs, "SCP MINIMUM LETTERS", job.output, job.journal)
   save_once(job, prefs)
   judge("01e-save-from-another-page", prefs, editor)
   editor.fill(call="", note="")
   editor.shot("01f-box-cleared")
   seen["closed_when_cleared"] = save_once(job, prefs)
   job.screen("01g-after-cleared-close")
   seen["stored"], seen["crash"] = job.stored(), crash_lines(job)
   job.facts["item1"] = seen
   bad = [name for name, state in seen.items() if isinstance(state, dict)
      and not (state["open"] and state["focus_on_call"] and state["reason_read"])]
   expect(not bad and not seen["closed_with_hello"], "Wrong at " + repr(bad) + ": " + repr(seen))
   expect(seen["closed_when_cleared"] and seen["stored"] == listed and not seen["crash"], "End: " + repr(seen))
   return seen


def flat(tree, prefix=""):
   """{dotted key: value} of the settings, to see all of what a save changed."""
   if not isinstance(tree, dict):
      return {prefix: tree}
   found = {}
   for key, value in tree.items():
      found.update(flat(value, prefix + ("." if prefix else "") + key))
   return found


def file_settings(job):
   return flat(json.loads((job.run / "tr4w.json").read_text(encoding="utf-8-sig")).get("settings", {}))


def changed(before, after):
   return {key: [before.get(key, "<absent>"), after.get(key, "<absent>")]
      for key in sorted(set(before) | set(after)) if before.get(key, "<absent>") != after.get(key, "<absent>")}


def colour_count(job, name, wanted):
   with Image.open(job.output / (name + ".png")) as image:
      return sum(count for count, colour in image.convert("RGB").getcolors(1 << 24) if colour == wanted)


def save_steps(job):
   """Items 6 and 7: a value changed and changed back reaches the file, the
   band map and the cluster window."""
   COLOUR, MAGENTA, BLUE = "BAND MAP SPECIAL CALL COLOR", (255, 0, 255), (0, 0, 255)

   def there_and_back(term, other, same_session):
      """Change and save, change back and save. The file after each."""
      before = file_settings(job)
      prefs, control, was = job.preferences(term)
      original = was["value"]
      other = other(original)
      seen = {"original": original, "other": other}
      write_value(control, was, other, job.journal)
      if same_session:
         press(prefs.child_window(title="Save").wrapper_object())
         time.sleep(1.0)
      else:
         job.close_preferences(prefs)
         seen["between"] = file_settings(job)
         prefs, control, was = job.preferences(term)
         seen["shown_after_reopen"] = was["value"]
      middle = file_settings(job)
      write_value(control, was, original, job.journal)
      capture(prefs, job.output / ("06-" + term.lower().replace(" ", "-") + ("-same" if same_session else "-reopen") + ".png"))
      job.close_preferences(prefs)
      after = file_settings(job)
      seen.pop("between", None)
      seen["first_save"], seen["second_save"], seen["net"] = (changed(before, middle), changed(middle, after),
         changed(before, after))
      prefs, _, was = job.preferences(term)
      seen["shown_at_end"] = was["value"]
      capture(prefs, job.output / ("06-" + term.lower().replace(" ", "-") + "-end.png"))
      job.close_preferences(prefs, "Cancel")
      expect(seen["first_save"], "The first save wrote nothing: " + repr(seen))
      expect(seen["second_save"] and seen["shown_at_end"] == original, "Not changed back: " + repr(seen))
      # What the first save wrote must be back to its original, by value.
      for key in seen["first_save"]:
         value = after.get(key)
         good = value is (original == 1) if was["kind"] == "check" else str(value) == str(original)
         expect(good, "The file holds " + repr(value) + " for " + key + ", wanted " + repr(original) + ": " + repr(seen))
      return seen

   def colour():
      seen = {}
      click_at(coords=job.cells()["W1XYZ"])
      time.sleep(0.8)
      job.shoot_map("06a-map-before")
      seen["map_before"] = colour_count(job, "06a-map-before", MAGENTA)
      for index, value in enumerate(("BLUE", "MAGENTA", "BLUE", "MAGENTA")):
         change = job.colour(value)
         time.sleep(0.8)
         name = "06b-map-" + str(index) + "-" + value.lower()
         job.shoot_map(name)
         seen[str(index) + value] = {"change": change, "magenta_on_map": colour_count(job, name, MAGENTA),
            "blue_on_map": colour_count(job, name, BLUE)}
      for key, state in seen.items():
         if key != "map_before":
            wanted = key[1:]
            expect(state["change"]["in_file"] == wanted, "File: " + repr(seen))
            expect((state["magenta_on_map"] > 0) == (wanted == "MAGENTA"), "Map: " + repr(seen))
      return seen

   def console_at_once():
      """The cluster window beside Preferences; nothing is clicked or focused
      between Save and the picture."""
      job.push()
      console, _ = job.console()
      console.move_window(x=0, y=420, width=398, height=340)
      time.sleep(0.5)
      prefs, control, was = job.preferences(COLOUR)
      prefs.move_window(x=400, y=20)
      time.sleep(0.8)
      frame = visible_frame(console.handle)
      seen = {"console": frame, "prefs": str(prefs.rectangle())}

      def look(name):
         job.screen(name)
         with Image.open(job.output / (name + ".png")) as image:
            part = image.convert("RGB").crop((max(frame[0], 0), frame[1], 398, min(frame[3], 758)))
            part.resize((part.width * 2, part.height * 2), Image.NEAREST).save(job.output / (name + "-x2.png"))
            counts = {colour: count for count, colour in part.getcolors(1 << 24)}
         seen[name] = {"magenta": counts.get(MAGENTA, 0), "blue": counts.get(BLUE, 0)}
         return seen[name]

      first = look("07a-console-magenta")
      write_value(control, was, "BLUE", job.journal)
      press(prefs.child_window(title="Save").wrapper_object())
      second = look("07b-console-just-after-save-blue")
      seen["file_blue"] = file_settings(job).get("BandMap.SpecialCallColor")
      write_value(control, was, "MAGENTA", job.journal)
      press(prefs.child_window(title="Save").wrapper_object())
      third = look("07c-console-just-after-save-magenta")
      seen["file_magenta"] = file_settings(job).get("BandMap.SpecialCallColor")
      job.close_preferences(prefs, "Save and close")
      seen["file_end"] = file_settings(job).get("BandMap.SpecialCallColor")
      console.move_window(x=20, y=430, width=760, height=330)
      expect(first["magenta"] > 0, "No special call seen in the console before the change: " + repr(seen))
      expect(second["magenta"] == 0 and second["blue"] > first["blue"], "Not blue at once: " + repr(seen))
      expect(third["magenta"] > 0, "Not magenta at once: " + repr(seen))
      expect(seen["file_blue"] == "BLUE" and seen["file_magenta"] == seen["file_end"] == "MAGENTA", "File: " + repr(seen))
      return seen

   job.step("6-colour", colour)
   job.step("7-console-at-once", console_at_once)
   for term, other in (("SCP MINIMUM LETTERS", lambda v: "4" if v != "4" else "3"),
      ("BAND MAP ITEM WIDTH", lambda v: "150" if v != "150" else "140"), ("DE ENABLE", lambda v: 1 - v)):
      for same in (False, True):
         job.step("6-" + term.lower().replace(" ", "-") + ("-one-session" if same else "-reopened"),
            lambda term=term, other=other, same=same: there_and_back(term, other, same))


def drawing_steps(job, prefix):
   def spots():
      job.push()
      return {"map": job.shoot_map(prefix + "20-map"), "console": job.shoot_console(prefix + "21-console")}

   def selected():
      cells = job.cells()
      click_at(coords=cells["K1ABC"])
      time.sleep(1.2)
      first = job.shoot_map(prefix + "22-map-listed-selected")
      return {"cells": cells, "colours": first}

   def colours():
      seen = {}
      for value in ("YELLOW", "BLUE", "WHITE", "BLACK", "MAGENTA", "RED"):
         change = job.colour(value, prefix + "30-prefs-color" if value == "YELLOW" else None)
         # A plain cell selected, so every listed one shows its own colour.
         click_at(coords=job.cells()["W1XYZ"])
         time.sleep(1.0)
         seen[value] = {"change": change, "map": job.shoot_map(prefix + "31-map-" + value.lower()),
            "console": len(job.shoot_console(prefix + "32-console-" + value.lower()))}
      return seen

   job.step(prefix + "b-spots", spots)
   job.step(prefix + "e-selected", selected)
   if prefix:
      job.step(prefix + "d-colours", colours)


def menu_steps(job):
   def item(captions):
      # "Special call: K1ABC (note)" only informs; the item is Add or Remove.
      found = [row for row in captions if "special call" in row["text"].lower()
         and not row["text"].startswith("Special call: ")]
      expect(len(found) == 1, "No one special call item: " + repr(captions))
      return found[0]

   def in_preferences(call, wanted, name):
      """Preferences opened now: the rows by clicking, and a picture."""
      prefs, editor = open_editor(job)
      editor.shot(name, read=False)
      lines = editor.lines()
      job.close_preferences(prefs, "Cancel")
      expect(lines == job.stored() and (call in lines) == wanted, call + " in Preferences: " + repr((lines, job.stored())))
      return lines

   def map_add_remove():
      cells = job.cells()
      job.journal.perform("select N2QRS on the map", lambda: click_at(coords=cells["N2QRS"]))
      time.sleep(1.0)
      captions = job.right_click(cells["W4AAA"], "40-map-menu-add")
      seen = {"menu": captions, "item": item(captions)}
      expect(seen["item"]["text"] == "Add W4AAA to special calls", "Menu: " + repr(captions))
      expect(any(row["text"].startswith("Delete") and "W4AAA" in row["text"] for row in captions),
         "Delete does not name the spot under the cursor: " + repr(captions))
      click_context_menu(job.window("Bandmap", "Band Map"), "Add W4AAA", job.journal)
      time.sleep(1.0)
      seen["stored_after_add"] = job.stored()
      seen["map_after_add"] = job.shoot_map("41-map-after-add")
      expect("W4AAA" in seen["stored_after_add"], "Not stored: " + repr(seen["stored_after_add"]))
      seen["prefs_after_add"] = in_preferences("W4AAA", True, "41b-prefs-after-map-add")
      cells = job.cells()
      click_at(coords=cells["N2QRS"])
      time.sleep(1.0)
      job.shoot_map("42-map-added-not-selected")
      captions = job.right_click(cells["W4AAA"], "43-map-menu-remove")
      expect(item(captions)["text"] == "Remove W4AAA from special calls", "Menu: " + repr(captions))
      expect(captions[0]["text"] == "Special call: W4AAA" and not captions[0]["enabled"],
         "The menu does not start by naming the special call: " + repr(captions))
      click_context_menu(job.window("Bandmap", "Band Map"), "Remove W4AAA", job.journal)
      time.sleep(1.0)
      click_at(coords=cells["N2QRS"])
      time.sleep(1.0)
      job.shoot_map("44-map-after-remove")
      expect("W4AAA" not in job.stored(), "Still stored: " + repr(job.stored()))
      seen["prefs_after_remove"] = in_preferences("W4AAA", False, "44b-prefs-after-map-remove")
      return seen

   def console_add_remove():
      job.push()
      window, _ = job.console()
      window.set_focus()
      point, _ = job.console_point("N2QRS")
      job.journal.perform("select N2QRS in the console", lambda: click_at(coords=point))
      time.sleep(0.4)
      point, line = job.console_point("7027.0")
      captions = job.right_click(point, "50-console-menu-add")
      seen = {"line": line, "menu": captions}
      expect(item(captions)["text"] == "Add W6BBB to special calls" and item(captions)["enabled"],
         "Menu: " + repr(captions))
      click_context_menu(window, "Add W6BBB", job.journal)
      time.sleep(0.8)
      seen["stored_after_add"] = job.stored()
      job.shoot_console("51-console-after-add")
      job.push([spot for spot in SPOTS if spot[2] == "W6BBB"])
      job.shoot_console("52-console-new-spot")
      job.shoot_map("53-map-after-console-add")
      expect("W6BBB" in seen["stored_after_add"], "Not stored: " + repr(seen["stored_after_add"]))
      seen["prefs_after_add"] = in_preferences("W6BBB", True, "53b-prefs-after-console-add")
      window.set_focus()
      point, _ = job.console_point("7027.0")
      captions = job.right_click(point, "54-console-menu-remove")
      expect(item(captions)["text"] == "Remove W6BBB from special calls", "Menu: " + repr(captions))
      click_context_menu(window, "Remove W6BBB", job.journal)
      time.sleep(0.8)
      job.shoot_console("55-console-after-remove")
      expect("W6BBB" not in job.stored(), "Still stored: " + repr(job.stored()))
      seen["prefs_after_remove"] = in_preferences("W6BBB", False, "55b-prefs-after-console-remove")
      return seen

   def console_not_a_spot():
      job.cluster._send("Hello from the mock cluster\r\n")
      time.sleep(1.0)
      window, _ = job.console()
      window.set_focus()
      point, line = job.console_point("Hello from the mock")
      captions = job.right_click(point, "56-console-menu-banner")
      type_keys("{ESC}")
      expect(not item(captions)["enabled"], "Enabled on a banner: " + repr(captions))
      return {"line": line, "menu": captions}

   job.step("c-map", map_add_remove)
   job.step("c-console", console_add_remove)
   job.step("c-console-banner", console_not_a_spot)


def note_steps(job):
   """For a list whose K1ABC has a note, before anything changes it."""
   def empty_map_says_why():
      """Only spots months old have arrived: the map says how many and why,
      and the first live spot takes the notice away."""
      window = job.window("Bandmap", "Band Map")
      for index in range(3):
         job.cluster._send("%8.1f  K2OLD%s       26-Sep-2020 0312Z  <CW> old          <W3LPL>\r\n"
            % (7030.0 + index, "ABC"[index]))
      time.sleep(1.5)
      window.set_focus()
      job.shoot_map("30-empty-map-why")
      read = ocr(job.output / "30-empty-map-why.png")
      panels = lambda: [str(c.rectangle()) for c in window.descendants(class_name="Window")
         if c.is_visible() and c.rectangle().height() < 100]
      seen = {"read": read, "notice": panels()}
      job.push()
      job.shoot_map("30b-map-after-spots")
      seen["notice_after_spots"] = panels()
      expect("DECAY" in read.upper(), "The empty map does not say why: " + repr(seen))
      expect(len(seen["notice_after_spots"]) < len(seen["notice"]), "The notice stayed: " + repr(seen))
      return seen

   def note_on_hover():
      """The mouse rests on a marked call: its note is the tooltip, in both
      windows; the menu's first line carries it too. A plain call has none."""
      import win32gui
      import win32process

      def tooltip(note):
         found = []

         def look(handle, _):
            if (win32gui.IsWindowVisible(handle) and win32gui.GetWindowText(handle) == note
                  and win32process.GetWindowThreadProcessId(handle)[1] == job.app.process):
               found.append(win32gui.GetWindowRect(handle))
            return True

         win32gui.EnumWindows(look, None)
         return found

      def rest(point):
         from pywinauto import mouse
         for step in (-6, -3, 0):
            mouse.move(coords=(point[0] + step, point[1]))
            time.sleep(0.15)
         time.sleep(1.4)

      entry = next((line for line in job.stored() if line.startswith("K1ABC ")), None)
      expect(entry, "K1ABC has no note in the list: " + repr(job.stored()))
      note = entry.split(" ", 1)[1]
      job.push()
      cells = job.cells()
      rest(cells["K1ABC"])
      seen = {"note": note, "map": tooltip(note)}
      job.screen("45-map-note")
      rest(cells["W4AAA"])
      seen["map_plain_call"] = tooltip(note)
      captions = job.right_click(cells["K1ABC"], "46-map-menu-note")
      type_keys("{ESC}")
      seen["menu"] = captions
      window, _ = job.console()
      window.set_focus()
      point, seen["line"] = job.console_point("7006.0")
      rest(point)
      seen["console"] = tooltip(note)
      job.screen("47-console-note")
      job.shoot_console("48-console-columns")
      expect(len(seen["map"]) == 1, "No note on the map: " + repr(seen))
      expect(not seen["map_plain_call"], "The note stayed over another call: " + repr(seen))
      expect(captions[0]["text"] == "Special call: K1ABC (" + note + ")", "Menu: " + repr(captions))
      expect(len(seen["console"]) == 1, "No note in the console: " + repr(seen))
      return seen

   def login_follows_the_drop_down():
      """Another cluster chosen in the window's drop-down logs in with its own
      call and command, and going back brings the first one's back."""
      from pywinauto.controls.win32_controls import ComboBoxWrapper

      def connect_to(name):
         window = job.window("DX Cluster", "DX Cluster")
         window.set_focus()
         # The toolbar's buttons draw their own captions: Connect, Disconnect, ... from the left.
         row = sorted([c for c in window.descendants() if c.is_visible() and "button" in c.class_name().lower()],
            key=lambda c: (c.rectangle().top // 20, c.rectangle().left))
         job.facts["toolbar"] = [[c.class_name(), c.window_text(), str(c.rectangle())] for c in row]
         button = lambda text: row[("Connect", "Disconnect").index(text)]
         button("Disconnect").click_input()
         time.sleep(1.0)
         combos = [ComboBoxWrapper(c.handle) for c in window.descendants()
            if c.class_name() in ("ComboBox", "LCLComboBox") and c.is_visible()]
         combo = next(c for c in combos if any(text.startswith("127.0.0.1") for text in c.item_texts()))
         texts = combo.item_texts()
         combo.select(next(i for i, text in enumerate(texts) if text.endswith("  " + name)))
         time.sleep(0.4)
         job.cluster.accepted.clear()
         already = len(job.cluster.received)
         button("Connect").click_input()
         expect(job.cluster.accepted.wait(10), "Did not connect to " + name)
         time.sleep(3.0)
         return {"offered": texts, "sent": "".join(job.cluster.received[already:]).split()}

      seen = {"second": connect_to("SecondLogin")}
      job.shoot_console("29-second-login")
      seen["first"] = connect_to(CLUSTER_NAME)
      job.cluster._send("\r\n")
      expect(seen["second"]["sent"][:2] == ["W1AW-34", "sh/version"], "Wrong login: " + repr(seen))
      expect(seen["first"]["sent"] == ["W1AW"], "Wrong login going back: " + repr(seen))
      return seen

   job.step("n-login", login_follows_the_drop_down)
   job.step("n-empty", empty_map_says_why)
   job.step("n-note", note_on_hover)


def restart_steps(job):
   def restarted():
      stored = job.stored()
      close_normally(job.app, job.main, job.journal)
      closed = job.stored()
      expect(closed == stored, "The close changed the list: " + repr([stored, closed]))
      job.cluster.accepted.clear()
      job.start()
      job.connect()
      job.push()
      seen = {"stored": stored, "map": job.shoot_map("60-map-after-restart"),
         "console": job.shoot_console("61-console-after-restart")}
      prefs, editor = open_editor(job)
      seen["prefs"] = editor.shot("62-prefs-after-restart")
      seen["rows"] = editor.lines()
      job.close_preferences(prefs, "Cancel")
      prefs, _, colour = job.preferences("BAND MAP SPECIAL CALL COLOR")
      seen["colour"] = colour["value"]
      job.close_preferences(prefs, "Cancel")
      expect(seen["rows"] == stored and seen["colour"] == "MAGENTA", "After restart: " + repr(seen))
      return seen

   job.step("a-restart", restarted)


def leftover_steps(job):
   MAGENTA = (255, 0, 255)

   def other_window():
      """REPORT ONLY: a list change made in one place, and the magenta in the
      cluster window's lines already on screen. A line's mark is decided when
      it arrives (uTelnet), so no change is the designed answer."""
      job.push()
      frame = visible_frame(job.console()[0].handle)

      def look(name):
         time.sleep(1.5)
         job.screen(name)
         with Image.open(job.output / (name + ".png")) as image:
            part = image.convert("RGB").crop((frame[0], frame[1] + 90, min(frame[2], 640), min(frame[3], 740)))
            return sum(count for count, colour in part.getcolors(1 << 24) if colour == MAGENTA)

      cells = job.cells()
      seen = {"before": look("80-console-before")}
      for action in ("Add", "Remove"):
         click_at(coords=cells["N2QRS"])
         time.sleep(0.6)
         job.right_click(cells["W1XYZ"], "81-map-menu-" + action.lower())
         click_context_menu(job.window("Bandmap", "Band Map"), action + " W1XYZ", job.journal)
         seen["map " + action] = {"stored": job.stored(), "console": look("82-console-after-map-" + action.lower())}
      prefs, editor = open_editor(job)
      prefs.move_window(x=400, y=20)
      time.sleep(0.6)
      editor = Editor(job, prefs)
      frame = (frame[0], frame[1], 398, frame[3])
      seen["prefs before"] = look("83-console-beside-prefs")
      editor.add_row("W1XYZ")
      seen["prefs Add"] = {"stored": job.stored(), "console": look("84-console-after-prefs-add")}
      row = next(i for i, line in enumerate(job.stored()) if line.split()[0] == "W1XYZ")
      editor.click_row(row)
      press(editor.remove)
      seen["prefs Remove"] = {"stored": job.stored(), "console": look("85-console-after-prefs-remove")}
      job.close_preferences(prefs)
      return seen

   def unrelated_save(name):
      """Open Preferences on another page, change one number, Save and close."""
      prefs, control, was = job.preferences("SCP MINIMUM LETTERS")
      write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
      closed = save_once(job, prefs)
      job.screen(name)
      seen = {"closed": closed, "stored": job.stored()}
      if not closed:
         seen["boxes"] = Editor(job, prefs, scroll=False).boxes()
         job.close_preferences(prefs, "Cancel")
      return seen

   def removed_then_saved():
      """A row looked at, closed; that station removed by a right-click; then
      an unrelated setting saved."""
      job.push()
      prefs, editor = open_editor(job)
      editor.click_row(next(i for i, line in enumerate(job.stored()) if line.split()[0] == "K1ABC"))
      seen = {"looked_at": editor.boxes(), "closed": save_once(job, prefs)}
      cells = job.cells()
      click_at(coords=cells["N2QRS"])
      time.sleep(0.8)
      job.right_click(cells["K1ABC"], "90-map-menu-remove-k1abc")
      click_context_menu(job.window("Bandmap", "Band Map"), "Remove K1ABC", job.journal)
      time.sleep(0.8)
      seen["after_right_click_remove"] = job.stored()
      prefs, editor = open_editor(job)
      seen["boxes_on_opening"] = editor.boxes()
      editor.shot("91-opened-after-remove", read=False)
      job.close_preferences(prefs, "Cancel")
      seen["unrelated"] = unrelated_save("92-after-unrelated-save")
      job.shoot_map("93-map-after-unrelated-save")
      expect(seen["unrelated"]["stored"] == seen["after_right_click_remove"], "The removed call came back: " + repr(seen))
      return seen

   def questions():
      """FIRST, from the program's first opening of Preferences: when Cancel and
      the X ask, what each answer does, and when Save is enabled."""
      from preferences_audit import focus_info
      start, seen = job.stored(), {}

      def enabled(prefs):
         return prefs.child_window(title="Save").wrapper_object().is_enabled()

      def opened():
         prefs, editor = open_editor(job)
         return prefs, editor, enabled(prefs)

      prefs, editor, on_opening = opened()
      editor.click_row(1)
      editor.shot("70-first-opening-row-looked-at", read=False)
      seen["looked"] = {"save": [on_opening, enabled(prefs)], "asked": job.close_preferences(prefs, "Cancel")}
      expect(seen["looked"] == {"save": [False, False], "asked": None}, "A row only looked at: " + repr(seen))

      prefs, editor, _ = opened()
      editor.add_row("K9XYZ")
      stored, light = job.stored(), editor.highlighted()["rows"]
      editor.shot("71-added", read=False)
      seen["added"] = {"stored": stored, "highlight": light, "save": enabled(prefs),
         "asked": job.close_preferences(prefs, "Cancel")}
      expect(light == [stored.index("K9XYZ")] and not seen["added"]["save"] and not seen["added"]["asked"]
         and "K9XYZ" in job.stored(), "An added call: " + repr(seen))

      # Typed, wiped, typed again; Cancel; No. Twice: the second opening
      # follows a discard, which rebuilds the page.
      for turn in ("first", "after-a-discard"):
         prefs, editor, _ = opened()
         editor.fill(call="W1XYZ")
         typed = enabled(prefs)
         editor.fill(call="")
         wiped = enabled(prefs)
         editor.fill(call="W1XYZ")
         editor.shot("72-typed-" + turn, read=False)
         asked = job.close_and_answer(prefs, "Cancel", "No", "73-question-" + turn)
         seen["typed " + turn] = {"save_typed": typed, "save_wiped": wiped, "asked": asked, "open": is_open(prefs),
            "stored": job.stored()}
         expect(typed and not wiped and asked and not is_open(prefs) and "W1XYZ" not in job.stored(),
            "Typed, Cancel, No: " + repr(seen))

      # Typed, Cancel, Yes.
      prefs, editor, _ = opened()
      editor.fill(call="W1XYZ")
      asked = job.close_and_answer(prefs, "Cancel", "Yes", "74-question-yes")
      job.screen("75-after-yes")
      seen["yes"] = {"asked": asked, "open": is_open(prefs), "stored": job.stored()}
      expect(asked and not is_open(prefs) and "W1XYZ" in job.stored(), "Typed, Cancel, Yes: " + repr(seen))

      # HELLO, Cancel, Yes: refused, open, the reason and the focus on Call.
      prefs, editor, _ = opened()
      editor.fill(call="HELLO")
      before = job.stored()
      asked = job.close_and_answer(prefs, "Cancel", "Yes", "76-question-hello")
      seen["hello yes"] = {"asked": asked, "open": is_open(prefs)}
      expect(asked and is_open(prefs), "HELLO, Cancel, Yes: " + repr(seen))
      shot = editor.shot("77-hello-yes-stays-open")
      seen["hello yes"].update({"boxes": shot["boxes"], "reason": "not a callsign" in shot["ocr"].lower(),
         "focus_on_call": focus_info(prefs).get("handle") == editor.call.handle, "stored": shot["stored"]})
      expect(seen["hello yes"]["reason"] and seen["hello yes"]["focus_on_call"] and shot["stored"] == before
         and shot["boxes"] == ["HELLO", ""], "HELLO, Cancel, Yes: " + repr(seen))
      asked = job.close_and_answer(prefs, "Cancel", "No", "78-question-hello-again")
      seen["hello no"] = {"asked": asked, "open": is_open(prefs)}
      prefs, editor, _ = opened()
      shot = editor.shot("79-opened-after-hello")
      seen["hello no"]["message_gone"] = "not kept" not in shot["ocr"].lower()
      expect(asked and not seen["hello no"]["open"] and seen["hello no"]["message_gone"], "HELLO, No: " + repr(seen))

      # The X, answered Cancel, keeps the text; then Save takes it, staying open.
      editor.fill(call="W2ABC", note="test")
      asked = job.close_and_answer(prefs, "X", "Cancel", "79b-question-x")
      seen["x cancel"] = {"asked": asked, "open": is_open(prefs), "boxes": editor.boxes()}
      expect(asked and is_open(prefs) and editor.boxes() == ["W2ABC", "test"], "X, Cancel: " + repr(seen))
      press(prefs.child_window(title="Save").wrapper_object())
      time.sleep(1.5)
      seen["save"] = {"open": is_open(prefs), "stored": job.stored()}
      job.screen("79c-after-save")
      expect(is_open(prefs) and "W2ABC test" in job.stored(), "Save with a call typed: " + repr(seen))
      # Save may have rebuilt the page.
      editor = Editor(job, prefs)
      seen["save"].update({"boxes": editor.boxes(), "enabled": enabled(prefs)})
      expect(editor.boxes() == ["", ""] and not seen["save"]["enabled"], "After Save: " + repr(seen))
      asked = job.close_preferences(prefs, "Cancel")
      expect(not asked, "Cancel asked after Save: " + repr(asked))

      # An ordinary setting changed is still asked about.
      prefs, control, was = job.preferences("SCP MINIMUM LETTERS")
      write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
      asked = job.close_and_answer(prefs, "Cancel", "No", "79d-question-other-setting")
      seen["other setting"] = {"asked": asked, "open": is_open(prefs)}
      expect(asked and not is_open(prefs), "Another setting, Cancel: " + repr(seen))

      prefs, editor, _ = opened()
      for call in ("K9XYZ", "W1XYZ", "W2ABC"):
         editor.click_row(next(i for i, line in enumerate(job.stored()) if line.split()[0] == call))
         press(editor.remove)
         time.sleep(0.4)
      job.close_preferences(prefs)
      expect(job.stored() == start, "Clean-up: " + repr((start, job.stored())))
      return seen

   def removed_while_open():
      """K1ABC's row chosen and Preferences LEFT OPEN; K1ABC removed on the band
      map; then, in that same window, an unrelated setting and Save and close."""
      prefs, editor = open_editor(job)
      editor.click_row(next(i for i, line in enumerate(job.stored()) if line.split()[0] == "K1ABC"))
      seen = {"before": job.stored(), "looked_at": editor.boxes()}
      # Left of the band map, so that neither covers the other.
      prefs.move_window(x=-90, y=75)
      time.sleep(0.5)
      cells = job.cells()
      click_at(coords=cells["N2QRS"])
      time.sleep(0.8)
      job.right_click(cells["K1ABC"], "96-prefs-open-map-menu")
      click_context_menu(job.window("Bandmap", "Band Map"), "Remove K1ABC", job.journal)
      time.sleep(0.8)
      seen["after_remove"], seen["still_open"] = job.stored(), is_open(prefs)
      expect(not any(line.split()[0] == "K1ABC" for line in seen["after_remove"]) and seen["still_open"],
         "The removal: " + repr(seen))
      prefs.move_window(x=200, y=75)
      prefs.set_focus()
      time.sleep(0.5)
      seen["boxes_after_remove"] = editor.boxes()
      seen["highlight"] = editor.highlighted()["rows"]
      seen["rows_painted"], seen["list"] = editor.ink_rows(), editor.grid_text("97-the-open-list")
      expect(seen["rows_painted"] == len(seen["after_remove"]) and not any(call in seen["list"] for call in ("K1ABC", "KIABC"))
         and seen["boxes_after_remove"] == ["", ""], "The open list did not follow: " + repr(seen))
      seen["ocr"] = editor.shot("97-prefs-after-the-map-removal")["ocr"]
      control, was = search_control(prefs, "SCP MINIMUM LETTERS", job.output, job.journal)
      write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
      seen["closed"] = save_once(job, prefs)
      seen["after_save"] = job.stored()
      job.shoot_map("98-map-after-save")
      expect(seen["closed"] and seen["after_save"] == seen["after_remove"], "K1ABC came back: " + repr(seen))
      _, editor = open_editor(job)
      seen["reopened"] = editor.lines()
      editor.shot("99-prefs-reopened", read=False)
      expect(seen["reopened"] == seen["after_save"], "Reopened: " + repr(seen))
      return seen

   def typed_then_cancelled(text, name):
      """Typed, not added, Cancel and No; then an unrelated setting saved."""
      prefs, editor = open_editor(job)
      editor.fill(call=text, note="")
      before = job.stored()
      seen = {"before": before, "asked": job.close_preferences(prefs, "Cancel")}
      prefs, editor = open_editor(job)
      seen["boxes_on_opening"] = editor.boxes()
      editor.shot(name + "-reopened", read=False)
      job.close_preferences(prefs, "Cancel")
      seen["unrelated"] = unrelated_save(name + "-after-unrelated-save")
      expect(seen["asked"], "Cancel did not ask about typed text: " + repr(seen))
      expect(seen["unrelated"]["closed"] and seen["unrelated"]["stored"] == before, "The cancelled text acted: " + repr(seen))
      return seen

   def removed_while_open_with_k1abc():
      """The step before this one took K1ABC off the list."""
      if not any(line.split()[0] == "K1ABC" for line in job.stored()):
         prefs, editor = open_editor(job)
         editor.add_row("K1ABC", "friend")
         job.close_preferences(prefs)
      return removed_while_open()

   job.step("x-questions", questions)
   job.step("x-other-window", other_window)
   job.step("x-removed-then-saved", removed_then_saved)
   job.step("x-removed-while-open", removed_while_open_with_k1abc)
   job.step("x-cancelled-call", lambda: typed_then_cancelled("W1XYZ", "94-cancelled-call"))
   job.step("x-cancelled-hello", lambda: typed_then_cancelled("HELLO", "95-cancelled-hello"))


def follow_steps(job):
   def ready():
      """Preferences left, the band map top right, the cluster below it."""
      job.push()
      prefs, editor = open_editor(job)
      prefs.move_window(x=-90, y=75)
      job.console()[0].move_window(x=800, y=260, width=460, height=330)
      time.sleep(0.5)
      job.cells()
      return prefs, editor

   def from_map(action, call, name):
      cells = job.cells()
      click_at(coords=cells["N2QRS"])
      time.sleep(0.6)
      job.right_click(cells[call], name + "-menu")
      click_context_menu(job.window("Bandmap", "Band Map"), action + " " + call, job.journal)

   def from_console(action, call, name):
      window, _ = job.console()
      window.set_focus()
      time.sleep(0.3)
      job.right_click(job.console_point(next(spot[1] for spot in SPOTS if spot[2] == call))[0], name + "-menu")
      click_context_menu(window, action + " " + call, job.journal)

   def shown(editor, name):
      time.sleep(0.8)
      job.screen(name)
      return {"stored": job.stored(), "rows": editor.ink_rows(), "list": editor.grid_text(name), "boxes": editor.boxes()}

   def follows(where, act, call):
      def action():
         prefs, editor = ready()
         seen = {"before": shown(editor, "k-" + where + "-0")}
         # Text half typed: pictures only, a click on a row would replace it.
         editor.fill(call="W1XY", note="half typed")
         for verb in ("Add", "Remove"):
            name = "k-" + where + "-typed-" + verb.lower()
            act(verb, call, name)
            seen["typed " + verb] = state = shown(editor, name)
            expect(is_open(prefs) and (call in state["stored"]) == (verb == "Add"), "Stored: " + repr(seen))
            expect(state["rows"] == len(state["stored"]) and (call in state["list"].replace(" ", "")) == (verb == "Add"),
               "The open list did not follow: " + repr(seen))
            expect(state["boxes"] == ["W1XY", "half typed"], "The half-typed text went: " + repr(seen))
         prefs.set_focus()
         editor.fill(call="", note="")
         # Empty boxes: the rows read by clicking them.
         for verb in ("Add", "Remove"):
            act(verb, call, "k-" + where + "-rows-" + verb.lower())
            time.sleep(0.8)
            prefs.set_focus()
            time.sleep(0.3)
            seen["rows " + verb] = lines = editor.lines()
            expect(lines == job.stored() and (call in lines) == (verb == "Add"), "Rows: " + repr((lines, job.stored())))
         # The chosen row's own call removed.
         act("Add", call, "k-" + where + "-chosen-add")
         time.sleep(0.8)
         prefs.set_focus()
         editor.click_row(job.stored().index(call))
         seen["chosen"] = editor.boxes()
         expect(seen["chosen"] == [call, ""], "Chosen: " + repr(seen["chosen"]))
         act("Remove", call, "k-" + where + "-chosen-remove")
         seen["chosen removed"] = state = shown(editor, "k-" + where + "-chosen-removed")
         expect(state["boxes"] == ["", ""] and state["rows"] == len(state["stored"]) and call not in state["stored"],
            "The chosen row's boxes: " + repr(state))
         # Another row chosen stays chosen, whole.
         prefs.set_focus()
         editor.click_row(2)
         kept = editor.boxes()
         for verb in ("Add", "Remove"):
            act(verb, call, "k-" + where + "-other-" + verb.lower())
            seen["other row " + verb] = dict(shown(editor, "k-" + where + "-other-chosen-" + verb.lower()),
               highlight=editor.highlighted()["rows"])
            expect(editor.boxes() == kept and seen["other row " + verb]["highlight"] == [2], "Another row's boxes: " + repr(seen))
         prefs.set_focus()
         seen["asked"] = job.close_preferences(prefs, "Cancel")
         expect(not seen["asked"], "Cancel asked: " + repr(seen["asked"]))
         return seen
      return action

   job.step("k-map", follows("map", from_map, "W4AAA"))
   job.step("k-console", follows("console", from_console, "W6BBB"))


def seed(job, listed=None):
   path = job.run / "tr4w.json"
   data = json.loads(path.read_text(encoding="utf-8-sig"))
   if data.get("radios") or data.get("keyers"):
      raise RuntimeError("This job needs a fixture with no radio and no keyer")
   server = "127.0.0.1:" + str(PORT)
   data["clusters"] = [{"name": CLUSTER_NAME, "server": server, "loginCall": "W1AW", "connectCommand": ""},
      {"name": "SecondLogin", "server": server, "loginCall": "W1AW-34", "connectCommand": "sh/version"}]
   data.setdefault("general", {})["activeCluster"] = CLUSTER_NAME
   settings = data.setdefault("settings", {})
   settings.setdefault("Cluster", {}).update({"ConnectionAtStartup": True, "AutoSelfSpot": False})
   settings.setdefault("Telnet", {})["Server"] = server
   settings.setdefault("BandMap", {}).update({"DecayTime": 60, "AllBands": True, "AllModes": True})
   if listed:
      settings["BandMap"]["SpecialCalls"] = listed
   path.write_text(json.dumps(data, indent=2), encoding="utf-8")


def set_colours(pairs):
   """SetSysColors for {index: COLORREF}; returns what was there."""
   user32 = ctypes.WinDLL("user32")
   user32.GetSysColor.restype = wintypes.DWORD
   before = {index: user32.GetSysColor(index) for index in pairs}
   indexes = (ctypes.c_int * len(pairs))(*pairs)
   values = (wintypes.DWORD * len(pairs))(*pairs.values())
   if not user32.SetSysColors(len(pairs), indexes, values):
      raise RuntimeError("SetSysColors failed")
   return before


def run(root, run_name, output, journal, phase):
   cluster = MockCluster(PORT)
   job = Job(root, run_name, output, journal, cluster)
   dark = phase == "bench-special-dark"
   leftover = phase == "bench-special-leftover"
   follow = phase == "bench-special-follow"
   seed(job, ["K1ABC friend", "N5DX", "TM2026WARC club"] if dark or leftover or follow else None)
   before = None
   try:
      if dark:
         # COLOR_WINDOW 5, COLOR_WINDOWTEXT 8.
         before = set_colours({5: 0x00202020, 8: 0x00F0F0F0})
         job.facts["system_colours_before"] = before
      job.start()
      job.step("connect", job.connect)
      if dark:
         drawing_steps(job, "dark-")
      elif leftover:
         leftover_steps(job)
      elif follow:
         note_steps(job)
         follow_steps(job)
      else:
         preferences_steps(job)
         drawing_steps(job, "")
         save_steps(job)
         menu_steps(job)
         restart_steps(job)
         job.step("1-refused-then-close", lambda: refused_then_close(job))
      if job.app.is_process_running():
         job.step("close", lambda: close_normally(job.app, job.main, journal))
   finally:
      if before:
         set_colours(before)
      cluster.close()
      job.save()
      if job.app is not None and job.app.is_process_running():
         job.app.kill()
   return {"passed": not job.failures, "failures": job.failures,
      "pid": None if job.app is None else job.app.process, "note": "facts.json; drawing is for a person to judge"}
