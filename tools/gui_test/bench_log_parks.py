"""Issue 524: "Parks of this log", from Tools > This contest's values.

   bench-log-parks   the "..." buttons at the end of the Park and State cells, what
                     the window opens with, a park of another state, Cancel and
                     Escape, the list of matches, and every park removed.

The grid paints its cells, so a cell is read through its editor (F2), and the
Follow box by its pixels. Needs the guest's pota_parks.csv.
"""

import shutil
import time

from PIL import ImageGrab
from pywinauto import mouse
import win32gui

from bench_mcd_ok import ok_button
from bench_park_checks import activator, press_ok
from bench_parks398 import Frame, PARK_CSV, TWO_PARKS, expect
from bench_specialcalls import type_keys
from input_checks import names_all
from input_ui import ocr
from prefs_run import PrefsRun, guarded
from search_box import plain_edits, search_boxes
from session import capture, select_menu

# The rows of this contest's values in a POTA log, in the order they stand.
ROWS = ("State", "Park", "Operator")
ROW, HEADER = 22, 22
SENDS_X, FOLLOW_X = 150, 325
THERE = "US-1880"   # in Florida; the log's two are in California


def seed_station(data):
   """The station's own state, so that the State row can follow it."""
   data["settings"]["My"]["State"] = "CA"


def steps(run):
   window = {}

   def form():
      return window["form"]

   def grid():
      found = [c for c in form().descendants(class_name="Window") if c.is_visible()
         and 300 < c.rectangle().width() < form().rectangle().width() - 20 and c.rectangle().height() > 100]
      return max(found, key=lambda c: c.rectangle().width() * c.rectangle().height()).rectangle()

   def row_y(name):
      return grid().top + HEADER + ROW * ROWS.index(name) + ROW // 2 + 2

   def open_values():
      select_menu(run.main, ("Tools", "This Contest's Values"), run.journal)
      spec = run.app.window(title="This contest's values", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      window["form"] = run.app.window(handle=spec.handle)
      time.sleep(0.5)

   def edit_cell(name):
      mouse.click(coords=(grid().left + SENDS_X, row_y(name)))
      type_keys("{F2}")
      time.sleep(0.25)
      edits = [e for e in plain_edits(form()) if abs(e.rectangle().mid_point().y - row_y(name)) < 12]
      if len(edits) != 1:
         raise RuntimeError("No editor in the " + name + " cell: " + str(len(edits)))
      return edits[0]

   def cells():
      return {name: edit_cell(name).window_text() for name in ("State", "Park")}

   def follow(name="follow"):
      """The Follow box of the State row, as pixels."""
      mouse.click(coords=(grid().left + 40, row_y("Operator")))
      time.sleep(0.3)
      x, y = grid().left + FOLLOW_X, row_y("State")
      image = ImageGrab.grab(bbox=(x - 25, y - 9, x + 35, y + 9)).convert("RGB")
      image.save(run.output / (name + ".png"))
      return image.tobytes()

   def dots():
      return sorted([c for c in form().descendants(class_name="Button") if c.is_visible() and c.window_text() == "..."],
         key=lambda c: c.rectangle().top)

   def picker(name, by=None):
      """"Parks of this log" by the button of the row NAME."""
      if by is None:
         by = min(dots(), key=lambda c: abs(c.rectangle().mid_point().y - row_y(name)))
      run.journal.perform("press the button of " + name, by.click_input)
      spec = run.app.window(title="Parks of this log", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      found = run.app.window(handle=spec.handle)
      time.sleep(0.4)
      frame = Frame(found)
      return found, frame

   def state_shown(found):
      boxes = search_boxes(found)
      return boxes[0].window_text() if boxes else None

   def close_picker(found, caption):
      if caption == "Escape":
         run.journal.perform("Escape", lambda: type_keys("{ESC}"))
      else:
         run.journal.perform(caption, found.child_window(title=caption, class_name="Button").click_input)
      found.wait_not("visible", timeout=8)
      time.sleep(0.4)

   def swap_for(frame, park):
      """Every park removed, then PARK added."""
      while frame.chosen().item_texts():
         rows = frame.chosen()
         rect = rows.item_rect(0)
         rows.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
         frame.button("Remove").click_input()
         time.sleep(0.4)
      if park:
         frame.box().click_input()
         frame.box().type_keys(park)
         frame.button("Add").click_input()
         time.sleep(0.5)

   def stored():
      return dict((command, value) for command, value in run.config_rows("MY PARK", "MY STATE").items())

   def start():
      activator(run, TWO_PARKS, "start")
      run.journal.perform("click OK", lambda: ok_button(run.startup).click_input())
      run.take_main()
      return stored()

   def the_buttons():
      open_values()
      # Before any cell is clicked.
      shown = [b.rectangle() for b in dots()]
      capture(form(), run.output / "values-as-opened.png")
      expect(len(shown) == 2, "There are " + str(len(shown)) + " buttons")
      expect([abs(r.mid_point().y - row_y(name)) <= 6 for r, name in zip(shown, ("State", "Park"))] == [True, True]
         and shown[0].right == shown[1].right, "They stand at " + repr([str(r) for r in shown]))
      seen = {"buttons": [str(r) for r in shown]}
      for name in ("Park", "State"):
         found, frame = picker(name)
         capture(found, run.output / ("picker-from-" + name + ".png"))
         seen[name] = {"parks": frame.chosen().item_texts(), "state": state_shown(found), "box": frame.box().window_text()}
         close_picker(found, "Cancel")
         expect([t[:7] for t in seen[name]["parks"]] == TWO_PARKS.split(",") and seen[name]["state"] == "CA",
            "The button of " + name + " opens with " + repr(seen[name]))
      return seen

   def scrolled():
      """The window made narrow, the grid turned sideways: each button with its cell."""
      wide = form().rectangle()
      form().move_window(x=wide.left, y=wide.top, width=560, height=wide.height())
      time.sleep(0.6)
      seen = {"narrow": str(form().rectangle())}
      mouse.click(coords=(grid().left + 40, row_y("Park")))
      for name, keys, wanted in (("narrow", "{HOME}", 2), ("turned", "{RIGHT 6}", 0), ("back", "{HOME}", 2)):
         type_keys(keys)
         time.sleep(0.6)
         capture(form(), run.output / ("scrolled-" + name + ".png"), focus=False)
         seen[name] = [str(b.rectangle()) for b in dots()]
         window["scroll_" + name] = len(seen[name]) == wanted
      form().move_window(x=wide.left, y=wide.top, width=wide.width(), height=wide.height())
      time.sleep(0.5)
      seen["wide_again"] = [str(b.rectangle()) for b in dots()]
      expect(window["scroll_narrow"] and window["scroll_turned"] and window["scroll_back"] and len(seen["wide_again"]) == 2,
         "The buttons are " + repr(seen))
      return seen

   def typed_then_pressed():
      edit = edit_cell("Park")
      run.type_over(edit, "US-3432,XYZ")
      # A cell in use has the grid's own button at its end; the press goes to
      # whatever is on top there.
      found, frame = picker("Park")
      seen = {"parks": frame.chosen().item_texts(), "box": frame.box().window_text()}
      capture(found, run.output / "picker-from-typing.png")
      seen["ocr"] = ocr(run.output / "picker-from-typing.png")
      close_picker(found, "Cancel")
      seen["cell"] = cells()["Park"]
      run.type_over(edit_cell("Park"), TWO_PARKS)
      expect([t[:7] for t in seen["parks"]] == ["US-3432"] and seen["box"] == "XYZ", "The picker opened with " + repr(seen))
      expect(seen["cell"] == "US-3432,XYZ", "Cancel changed what was typed to " + seen["cell"])
      return seen

   def cancel_and_escape():
      before, seen = cells(), {}
      for way in ("Cancel", "Escape"):
         found, frame = picker("Park")
         swap_for(frame, THERE)
         seen[way] = {"chosen": frame.chosen().item_texts(), "state": state_shown(found)}
         close_picker(found, way)
         seen[way]["cells"] = cells()
         expect(seen[way]["cells"] == before, way + " changed the cells to " + repr(seen[way]["cells"]))
         expect(form().is_visible(), way + " closed This contest's values too")
      return seen

   def another_state():
      seen = {"stored_before": stored()}
      plain = follow("follow-not-ticked")
      mouse.click(coords=(grid().left + FOLLOW_X, row_y("State")))
      time.sleep(0.4)
      ticked = follow("follow-ticked")
      expect(ticked != plain, "A click on Follow the station did not tick it")
      found, frame = picker("Park")
      swap_for(frame, THERE)
      capture(found, run.output / "picker-florida.png")
      seen["state_in_the_picker"] = state_shown(found)
      close_picker(found, "OK")
      after = follow("follow-after-picker")
      capture(form(), run.output / "values-after-picker.png")
      seen["cells"] = cells()
      seen["stored_after_picker"] = stored()
      expect(seen["cells"] == {"State": "FL", "Park": THERE}, "The cells read " + repr(seen["cells"]))
      expect(after == plain, "Follow the station is still ticked on the State row")
      expect(seen["stored_after_picker"] == seen["stored_before"], "Stored before OK: " + repr(seen["stored_after_picker"]))
      said, closed = press_ok(run, form())
      seen["asked"] = said
      expect(closed and said and THERE in said[0] and "Apply these values" in said[0], "OK said " + repr(said))
      seen["stored"] = stored()
      expect(seen["stored"].get("MY PARK") == THERE and seen["stored"].get("MY STATE") == "FL",
         "Stored: " + repr(seen["stored"]))
      return seen

   def the_matches():
      open_values()
      found, frame = picker("Park")
      seen = {"before": frame.chosen().item_texts()}
      finder = frame.finder()
      finder.search("lake state park")
      time.sleep(0.4)
      panel, area = finder.list_window(), found.rectangle()
      # The whole screen: bringing the window forward would close the list.
      box = win32gui.GetWindowRect(panel)
      screen = ImageGrab.grab()
      screen.save(run.output / "picker-matches.png")
      part = screen.crop(box)
      part.save(run.output / "matches.png")
      text = ocr(run.output / "matches.png")
      seen["rows_read"] = text.upper().count("STATE PARK")
      seen["list"], seen["box"], seen["window"] = box, str(finder.edit.rectangle()), str(area)
      expect(box[3] <= area.bottom and box[2] <= area.right, "The list is cut by the window: " + repr(seen))
      chosen = finder.click_first_row()
      seen["filled"] = chosen
      expect(names_all(chosen, ("Lake", "State Park")) and frame.chosen().item_texts() == seen["before"],
         "A click on a match gave " + repr([chosen, frame.chosen().item_texts()]))
      finder.press("{ENTER}")
      time.sleep(0.5)
      seen["added"] = frame.chosen().item_texts()
      expect(len(seen["added"]) == len(seen["before"]) + 1 and frame.box().window_text() == "" and found.is_visible(),
         "Enter gave " + repr(seen["added"]))
      swap_for(frame, THERE)
      frame.box().click_input()
      picker_handle = found.handle
      run.journal.perform("Enter in the empty box", lambda: type_keys("{ENTER}"))
      time.sleep(1.0)
      expect(not win32gui.IsWindowVisible(picker_handle), "Enter in the empty box is not OK")
      seen["cells"] = cells()
      expect(seen["rows_read"] >= 8, "Rows read under the box: " + str(seen["rows_read"]))
      return seen

   def none_left():
      before = cells()
      found, frame = picker("Park")
      swap_for(frame, None)
      capture(found, run.output / "picker-empty.png")
      close_picker(found, "OK")
      seen = {"before": before, "after": cells()}
      expect(seen["after"] == {"State": before["State"], "Park": ""}, "The cells read " + repr(seen))
      said, closed = press_ok(run, form())
      seen["asked"], seen["stored"] = said, stored()
      expect(closed and seen["stored"].get("MY PARK", "") == "", "OK: " + repr(seen))
      return seen

   if run.step("start", start):
      if run.step("the-buttons", the_buttons):
         run.step("narrow-and-turned", scrolled)
         run.step("typed-then-pressed", typed_then_pressed)
         run.step("cancel-and-escape", cancel_and_escape)
         run.step("another-state", another_state)
         if run.step("the-matches", the_matches):
            run.step("none-left", none_left)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_station)
   shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
   return guarded(job, lambda: steps(job))
