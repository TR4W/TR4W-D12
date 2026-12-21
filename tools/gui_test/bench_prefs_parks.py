"""MY PARK in Preferences > Station is New Contest's park list (2026-12-21).

Four phases on the seed's CW Open log, each with its own settings file:
   bench-myparks-look    the page's layout and Tab order, the red line for
                         another field, Enter, the search for "park".
   bench-myparks-edit    adding, removing, saving, refusing, Cancel's question
                         and a restart, with the park list present.
   bench-myparks-stored  stored values the program did not write itself:
                         "US-1234,XX" and a lower-case "us-1234".
   bench-myparks-nolist  no pota_parks.csv; then the file appears while the
                         program runs, so the names arrive late. The Download
                         button is only LOOKED AT.

The verdicts come from the list boxes, the search box, the buttons, the focus
and the bytes of tr4w.json; the red line is a windowless label read by OCR.
"""

import hashlib
import json
import shutil
import time

from pywinauto import mouse
from pywinauto.keyboard import send_keys
import win32gui

import bench_parks398 as new_contest
import bench_specialcalls as special
from bench_parks398 import Frame, PARK_CSV, pick_by_double_click, expect
from bench_preferences import search_control, write_value
from input_checks import names_all, red_pixels
from input_ui import ensure_foreground, ocr, problem_line_region
from preferences_audit import focus_info
from session import capture, close_normally

CUMBERLAND = "US-0019  Cumberland Gap National Historical Park (US-KY, US-TN, US-VA)"


def refs(rows):
   return [row.split()[0] for row in rows]


class Job(special.Job, new_contest.Job):
   """special.Job starts the program and closes Preferences; new_contest.Job
   types into the park list."""

   def __init__(self, root, run_name, output, journal):
      special.Job.__init__(self, root, run_name, output, journal, None)
      self.startup = self.frame = None

   # -- the settings file -------------------------------------------------
   def file(self):
      return self.run / "tr4w.json"

   def stored(self):
      return json.loads(self.file().read_text(encoding="utf-8-sig"))["settings"]["My"].get("Park")

   def digest(self):
      """The whole file but where the windows stand, which a close keeps."""
      data = special.flat(json.loads(self.file().read_text(encoding="utf-8-sig")))
      kept = {key: value for key, value in data.items() if key.startswith("settings.")}
      return hashlib.sha256(json.dumps(kept, sort_keys=True, default=str).encode("utf-8")).hexdigest()

   def front(self, name):
      """In front without moving the caret; what stood in front is recorded."""
      ensure_foreground(self.startup, self.facts.setdefault("in_front_instead", []), name)

   def seed_park(self, value):
      data = json.loads(self.file().read_text(encoding="utf-8-sig"))
      data["settings"]["My"]["Park"] = value
      self.file().write_text(json.dumps(data, indent=2), encoding="utf-8")

   # -- the page ----------------------------------------------------------
   def open(self):
      """Preferences freshly opened on Station; one left open is cancelled."""
      for shown in self.app.windows(title="TR4W Preferences", class_name="Window", visible_only=True):
         if shown.is_visible():
            self.startup = self.app.window(handle=shown.handle)
            self.close_and_answer(self.startup, "Cancel")
            expect(self.gone() is not None, "Preferences did not close")
      prefs, _, _ = self.preferences("MY CALL")
      self.startup, self.frame = prefs, Frame(prefs)
      return prefs

   def wait_names(self, seconds=15):
      deadline = time.monotonic() + seconds
      while time.monotonic() < deadline and self.frame.button("Download list") is not None:
         time.sleep(0.2)

   def is_open(self):
      return special.is_open(self.startup)

   def gone(self, seconds=10):
      """Seconds until Preferences went, or None. Discarding reads every
      store again, so an answer of No takes a while to close it."""
      started = time.monotonic()
      while time.monotonic() - started < seconds:
         if not self.is_open():
            return round(time.monotonic() - started, 1)
         time.sleep(0.1)
      return None

   def save_enabled(self):
      return self.startup.child_window(title="Save").wrapper_object().is_enabled()

   def chosen(self):
      return self.frame.chosen().item_texts()

   def in_box(self):
      return focus_info(self.startup).get("handle") == self.frame.box().handle

   def line(self, name):
      """[what OCR reads in the red line, its red pixels]"""
      path = self.output / (name + "-line.png")
      self.front(name + "-line")
      capture(self.startup, path, region=problem_line_region(self.startup), focus=False)
      from PIL import Image
      with Image.open(path) as image:
         red = red_pixels(image)
      return [ocr(path) if red else "", red]

   def shot(self, name):
      time.sleep(0.4)
      path = self.output / (name + ".png")
      self.front(name)
      capture(self.startup, path, focus=False)
      return ocr(path)

   def state(self, name):
      text = self.shot(name)
      return {"chosen": self.chosen(), "matches": self.frame.matches().item_texts()[:8],
         "box": self.frame.box().window_text(), "focus_in_box": self.in_box(), "save": self.save_enabled(),
         "remove": self.frame.button("Remove").is_enabled(),
         "download_shown": self.frame.button("Download list") is not None, "stored": self.stored(), "ocr": text}

   def enter(self):
      """A real Enter, sent to whatever has the focus."""
      self.journal.perform("Enter", lambda: special.type_keys("{ENTER}"))
      time.sleep(0.6)

   def add(self, text):
      self.search(text)
      self.enter()

   def clear_box(self):
      box = self.frame.box()
      box.click_input()
      box.type_keys("^a{BACKSPACE}")
      time.sleep(0.3)

   def save_close(self):
      return special.save_once(self, self.startup)

   def select_row(self, index):
      rows = self.frame.chosen()
      rows.send_message(new_contest.LB_SETTOPINDEX, index, 0)
      rect = rows.item_rect(index)
      rows.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
      time.sleep(0.3)

   def restart(self):
      close_normally(self.app, self.main, self.journal)
      self.start()

   def wheel(self, notch, turns=14):
      """Over the empty strip right of the fields, never over a list or combo."""
      frame = self.startup.rectangle()
      point = (frame.left + 832, frame.top + 330)
      expect(special.owner(point) == special.OWNED["pid"], "The page is covered")
      for _ in range(turns):
         mouse.scroll(coords=point, wheel_dist=notch)
         time.sleep(0.05)
      time.sleep(0.5)


def refused(job, name, words):
   """After a Save that must not go through."""
   seen = {"open": job.is_open()}
   expect(seen["open"], name + ": Preferences closed, and the file holds My.Park " + repr(job.stored()))
   job.shot(name)
   seen.update({"box": job.frame.box().window_text(), "focus_in_box": job.in_box(), "line": job.line(name)})
   expect(seen["focus_in_box"], name + ": the caret is not in the park box: " + repr(focus_info(job.startup)))
   expect(names_all(seen["line"][0], ("stationsettingsnotsaved",) + words), name + ": the line reads " + repr(seen["line"]))
   return seen


# -- bench-myparks-look -----------------------------------------------------

def look_steps(job):
   def layout():
      prefs = job.open()
      job.wait_names()
      frame = prefs.rectangle()
      seen = {"window": str(frame), "top": job.shot("h1-top")}
      rows = [row for row in job.controls() if row["class"] != "LCLComboBox" or row["rect"][3] - row["rect"][1] < 60]
      seen["controls"] = rows
      line = problem_line_region(prefs)
      seen["line_region"] = line
      park = [job.frame.chosen(), job.frame.matches(), job.frame.box(), job.frame.button("Add"), job.frame.button("Remove")]
      seen["park_parts"] = [str(c.rectangle()) for c in park]
      clashes = []
      # A combo's own edit box lies inside it; that is not a clash.
      for i, one in enumerate(rows):
         for two in rows[i + 1:]:
            a, b = one["rect"], two["rect"]
            wide, high = min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])
            inside = "LCLComboBox" in (one["class"], two["class"])
            if wide > 1 and high > 1 and not inside:
               clashes.append([one, two])
      for row in rows:
         a = row["rect"]
         if min(a[2], line[2]) - max(a[0], line[0]) > 1 and min(a[3], line[3]) - max(a[1], line[1]) > 1:
            clashes.append([row, "the red line"])
      seen["clashes"] = clashes
      job.wheel(-3)
      seen["end"] = job.shot("h2-scrolled-to-the-end")
      job.wheel(3)
      expect(not clashes, "Overlapping: " + repr(clashes))
      expect(all(not (row["rect"][2] > frame.right or row["rect"][0] < frame.left) for row in rows), "Cut at the side")
      return seen

   def tab_order():
      prefs = job.open()
      job.wait_names()
      job.add("US-0001")
      job.select_row(0)
      from pywinauto.controls.hwndwrapper import HwndWrapper
      names = {job.frame.chosen().handle: "chosen parks", job.frame.matches().handle: "matches",
         job.frame.box().handle: "park box"}
      search_control(prefs, "MY CALL", job.output, job.journal)
      first, stops = focus_info(prefs)["handle"], []
      for _ in range(60):
         info = focus_info(prefs)
         rect = info.get("rect")
         stops.append([names.get(info["handle"], info.get("class")), info.get("text"), rect,
            "in window" if rect and rect[1] >= prefs.rectangle().top and rect[3] <= prefs.rectangle().bottom else "OUT"])
         if len(stops) > 1 and info["handle"] == first:
            break
         if stops[-1][0] == "park box":
            job.shot("h3-tab-in-the-park-box")
         if stops[-1][3] == "OUT":
            time.sleep(1.0)
            job.shot("h6-focus-out-of-view")
            stops[-1].append(focus_info(prefs).get("rect"))
         special.type_keys("{TAB}")
         time.sleep(0.08)
      job.close_and_answer(prefs, "Cancel")
      labels = [stop[0] for stop in stops]
      seen = {"stops": stops}
      places = [labels.index(name) for name in ("chosen parks", "park box", "matches") if name in labels]
      expect(len(places) == 3 and places == sorted(places), "Tab does not go list, box, matches: " + repr(stops))
      expect(stops[places[0] + 1][1].replace("&", "") == "Remove" and stops[places[1] + 1][1].replace("&", "") == "Add",
         "Remove and Add are not after their boxes: " + repr(stops))
      expect(places[0] == 10, "The list is not next after the ten left-hand fields: " + repr(stops))
      job.facts["out_of_view"] = [stop for stop in stops if stop[3] == "OUT"]
      return seen

   def tab_in_view():
      """The page follows the caret."""
      expect(not job.facts["out_of_view"], "Tab went to something out of view: " + repr(job.facts["out_of_view"]))
      return "every stop in view"

   def zone_line():
      prefs = job.open()
      control, was = search_control(prefs, "MY ZONE", job.output, job.journal)
      control.type_keys("{HOME}+{END}{DEL}99")
      special.type_keys("{TAB}")
      time.sleep(0.8)
      seen = {"loaded": was["value"], "page": job.shot("h4-zone-99"), "line": job.line("h4-zone-99")}
      seen["closed"] = job.save_close()
      seen["refused"] = job.shot("h5-zone-99-save-refused")
      seen["refused_line"] = job.line("h5-zone-99-save-refused")
      seen["asked"] = job.close_and_answer(prefs, "Cancel")
      expect(names_all(seen["line"][0], ("cqzone", "1to40")), "Line: " + repr(seen["line"]))
      expect(not seen["closed"] and names_all(seen["refused_line"][0], ("stationsettingsnotsaved", "1to40")),
         "Refused: " + repr(seen))
      return seen

   def enter_empty():
      """Enter in the empty box does what Enter does in another field."""
      seen = {}
      for name in ("another field", "park box"):
         prefs = job.open()
         if name == "another field":
            control, _ = search_control(prefs, "MY POSTAL CODE", job.output, job.journal)
         else:
            job.frame.box().click_input()
         time.sleep(0.3)
         before = job.digest()
         job.enter()
         time.sleep(1.0)
         seen[name] = {"open": job.is_open(), "file_changed": job.digest() != before}
         if job.is_open():
            seen[name]["asked"] = job.close_and_answer(prefs, "Cancel")
      expect(seen["another field"]["open"] == seen["park box"]["open"], "Enter differs: " + repr(seen))
      return seen

   def find_park():
      seen = {}
      from PIL import ImageGrab
      for row in range(8):
         prefs = job.open()
         box = min([c for c in prefs.descendants(class_name="Edit") if c.is_visible()],
            key=lambda c: (c.rectangle().left, c.rectangle().top))
         box.set_focus()
         box.set_edit_text("park")
         time.sleep(0.8)
         rect = box.rectangle()
         popup = win32gui.WindowFromPoint((rect.left + 30, rect.bottom + 14))
         area = win32gui.GetWindowRect(popup)
         if row == 0:
            job.screen("j0-search-park")
            path = job.output / "j0-popup.png"
            ImageGrab.grab(bbox=area).save(path)
            seen["popup"] = {"rect": area, "ocr": ocr(path)}
         point = (rect.left + 30, rect.bottom + 14 + row * 22)
         if point[1] >= area[3] - 4:
            job.close_and_answer(prefs, "Cancel")
            break
         special.click_at(point)
         time.sleep(0.8)
         info = focus_info(prefs)
         park_box = job.in_box() if win32gui.IsWindowVisible(info.get("handle", 0)) and job.frame.button("Remove") else False
         seen[str(row)] = {"focus": info, "is_park_box": park_box, "ocr": job.shot("j" + str(row + 1) + "-hit")}
         job.close_and_answer(prefs, "Cancel")
      log = (job.run / "tr4w.log").read_text(encoding="utf-8", errors="replace")
      seen["index_faults"] = [line for line in log.splitlines() if "it cannot be found by search" in line]
      expect(seen["0"]["is_park_box"], "The first hit for 'park' is not the park box: " + repr(seen["0"]))
      expect(not seen["index_faults"], "Search index faults: " + repr(seen["index_faults"]))
      return seen

   for name, action in (("h-layout", layout), ("h-tab-order", tab_order), ("h-tab-in-view", tab_in_view), ("h-zone-line", zone_line),
      ("a-enter-in-the-empty-box", enter_empty), ("j-search-park", find_park)):
      job.step(name, action)


# -- bench-myparks-edit -----------------------------------------------------

def edit_steps(job):
   def add_each_way():
      job.open()
      job.wait_names()
      before, seen = job.digest(), {"open": job.state("a0-open")}
      expect(not seen["open"]["chosen"] and not seen["open"]["save"], "Not empty to begin with: " + repr(seen))

      job.add("US-0001")
      seen["reference"] = job.state("a1-by-reference")
      expect(refs(seen["reference"]["chosen"]) == ["US-0001"] and job.is_open() and job.digest() == before,
         "Reference and Enter: " + repr(seen["reference"]))

      job.search("cumberland gap")
      job.shot("a2-search-by-name")
      pick_by_double_click(job, "US-0019")
      seen["double"] = job.state("a3-double-click")
      expect(CUMBERLAND in seen["double"]["chosen"], "Double-click: " + repr(seen["double"]))

      job.search("honeymoon")
      first = job.frame.matches().item_texts()[0]
      special.type_keys("{DOWN}")
      time.sleep(0.3)
      job.shot("a4-down")
      job.enter()
      seen["down"] = job.state("a5-down-enter")
      expect(first in seen["down"]["chosen"] and len(seen["down"]["chosen"]) == 3 and job.is_open(),
         "Down then Enter: " + repr(seen["down"]))

      job.paste("US-0002,US-0003")
      job.enter()
      job.paste("US-0004 US-0005")
      job.frame.button("Add").click_input()
      time.sleep(0.5)
      seen["several"] = job.state("a6-several")
      expect(refs(seen["several"]["chosen"])[3:] == ["US-0002", "US-0003", "US-0004", "US-0005"] and job.is_open()
         and job.digest() == before and seen["several"]["save"], "Several at once: " + repr(seen["several"]))
      return seen

   def save_and_restart():
      if not job.is_open():
         raise RuntimeError("Needs the list of the step before")
      rows = job.chosen()
      seen = {"rows": rows, "closed": job.save_close(), "stored": job.stored()}
      expect(seen["closed"] and seen["stored"] == ",".join(refs(rows)), "Stored: " + repr(seen))
      job.open()
      seen["reopened"] = job.state("b1-reopened")
      expect(seen["reopened"]["chosen"] == rows and not seen["reopened"]["save"], "Reopened: " + repr(seen))
      seen["asked"] = job.close_and_answer(job.startup, "Cancel")
      expect(not seen["asked"], "Asked with nothing changed: " + repr(seen["asked"]))
      job.restart()
      job.open()
      job.wait_names()
      seen["restarted"] = job.state("b2-after-restart")
      expect(seen["restarted"]["chosen"] == rows, "After a restart: " + repr(seen))
      seen["asked_after_restart"] = job.close_and_answer(job.startup, "X")
      expect(not seen["asked_after_restart"] and not job.is_open(), "X with nothing changed: " + repr(seen))
      return seen

   def typed_not_added():
      job.open()
      before = job.stored()
      job.search("US-0006")
      seen = {"typed": job.state("c1-typed-not-added")}
      seen["closed"], seen["stored"] = job.save_close(), job.stored()
      expect(seen["typed"]["save"], "Save is not offered for a park typed")
      expect(seen["closed"] and seen["stored"] == before + ",US-0006", "Typed, then Save and close: " + repr(seen))
      return seen

   def no_park():
      prefs = job.open()
      before, seen = job.digest(), {}
      job.search("nowhere")
      seen["typed"] = job.shot("c2-nowhere-typed")
      job.save_close()
      seen["here"] = refused(job, "c3-nowhere-refused", ("park", "nowhere"))
      search_control(prefs, "SCP MINIMUM LETTERS", job.output, job.journal)
      job.save_close()
      seen["other page"] = refused(job, "c4-refused-from-another-page", ("park", "nowhere"))
      job.search("honeymoon")
      job.save_close()
      seen["several match"] = refused(job, "c5-several-match", ("park", "several"))
      job.search("US-12")
      job.save_close()
      seen["bad reference"] = refused(job, "c6-us-12", ("park", "us12", "hyphen"))
      seen["unchanged"] = job.digest() == before
      job.clear_box()
      seen["cleared"] = {"line": job.line("c7-cleared"), "save": job.save_enabled(), "page": job.shot("c7-cleared")}
      seen["asked"] = job.close_and_answer(prefs, "Cancel")
      expect(seen["unchanged"], "A refused save wrote the file")
      expect(not seen["cleared"]["line"][1] and not seen["cleared"]["save"] and not seen["asked"],
         "After the box was cleared: " + repr(seen))
      return seen

   def cancels():
      stored, digest, seen = job.stored(), job.digest(), {}
      for name, change in (("added", lambda: job.add("US-0007")), ("typed", lambda: job.search("US-0007")),
            ("removed", lambda: (job.select_row(0), job.frame.button("Remove").click_input()))):
         prefs = job.open()
         change()
         time.sleep(0.4)
         was = {"save": job.save_enabled()}
         was["asked, Cancel"] = job.close_and_answer(prefs, "Cancel", "Cancel", "d-question-" + name)
         was["kept_open"] = job.is_open()
         was["asked, No"] = job.close_and_answer(prefs, "X", "No")
         was["seconds_to_close"] = job.gone()
         was["closed"], was["file_same"] = not job.is_open(), job.digest() == digest
         prefs = job.open()
         after = job.state("d-reopened-after-" + name)
         was["reopened"], was["box"], was["save_after"] = refs(after["chosen"]), after["box"], after["save"]
         was["asked_again"] = job.close_and_answer(prefs, "Cancel")
         seen[name] = was
         expect(was["save"] and was["asked, Cancel"] and was["kept_open"] and was["asked, No"] and was["closed"]
            and was["file_same"], name + ": " + repr(was))
         expect(was["reopened"] == stored.split(",") and was["box"] == "" and not was["save_after"]
            and not was["asked_again"], name + ", reopened: " + repr(was))
      prefs = job.open()
      job.add("US-0007")
      seen["yes"] = {"asked": job.close_and_answer(prefs, "Cancel", "Yes"), "seconds": job.gone(), "open": job.is_open(),
         "stored": job.stored()}
      expect(seen["yes"]["asked"] and not seen["yes"]["open"] and seen["yes"]["stored"] == stored + ",US-0007",
         "Yes: " + repr(seen["yes"]))
      return seen

   def removes():
      job.open()
      stored, seen = job.stored().split(","), {}
      job.select_row(1)
      seen["selected"] = job.state("e1-row-selected")
      job.frame.button("Remove").click_input()
      time.sleep(0.4)
      seen["removed"] = job.state("e2-removed")
      seen["closed"], seen["stored"] = job.save_close(), job.stored()
      wanted = [stored[0]] + stored[2:]
      expect(seen["closed"] and seen["stored"] == ",".join(wanted), "One removed: " + repr(seen))
      job.open()
      job.select_row(0)
      for _ in wanted:
         special.type_keys("{DELETE}")
         time.sleep(0.2)
      seen["none"] = job.state("e3-all-removed")
      seen["closed_none"], seen["stored_none"] = job.save_close(), job.stored()
      expect(not seen["none"]["chosen"] and seen["closed_none"] and not seen["stored_none"], "All removed: " + repr(seen))
      job.open()
      seen["reopened"] = job.state("e4-reopened-empty")
      seen["asked"] = job.close_and_answer(job.startup, "Cancel")
      expect(not seen["reopened"]["chosen"] and not seen["asked"], "Reopened: " + repr(seen))
      return seen

   for name, action in (("a-add", add_each_way), ("b-save-restart", save_and_restart), ("c-typed", typed_not_added),
      ("c-no-park", no_park), ("d-cancel", cancels), ("e-remove", removes)):
      job.step(name, action)


# -- bench-myparks-stored ---------------------------------------------------

def stored_steps(job):
   def another_setting_saved():
      """US-1234,XX: XX is part of one park's name, and nobody typed it here.
      Another page's setting is saved. The stored value may be refused or left,
      and must not become a park."""
      job.open()
      job.wait_names()
      seen = {"loaded": job.state("f-xx-loaded"), "line": job.line("f-xx-loaded")}
      control, was = search_control(job.startup, "SCP MINIMUM LETTERS", job.output, job.journal)
      write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
      seen["closed"], seen["stored"] = job.save_close(), job.stored()
      if job.is_open():
         seen["after"] = job.state("f-xx-after-another-save")
         job.close_and_answer(job.startup, "Cancel")
         job.gone()
      else:
         job.open()
         seen["after"] = job.state("f-xx-after-another-save")
         job.close_and_answer(job.startup, "Cancel")
      expect(refs(seen["loaded"]["chosen"]) == ["US-1234"] and seen["loaded"]["box"] == "XX" and seen["line"][1],
         "Loaded: " + repr(seen["loaded"]))
      expect(seen["stored"] == "US-1234,XX", "The stored value became " + repr(seen["stored"]) + ": " + repr(seen))
      return seen

   def bad(name, finish, wanted):
      """US-1234,abcdedf as loaded; then FINISH mends the box; then saved."""
      def action():
         prefs = job.open()
         job.wait_names()
         before = job.digest()
         whole = special.flat(json.loads(job.file().read_text(encoding="utf-8-sig")))
         seen = {"loaded": job.state("f-" + name + "-loaded"), "line": job.line("f-" + name + "-loaded")}
         box = job.frame.box().rectangle()
         path = job.output / ("f-" + name + "-box.png")
         capture(prefs, path, region=(box.left + 2, box.top + 2, box.right - 2, box.bottom - 2), focus=False)
         from PIL import Image
         with Image.open(path) as image:
            seen["box_red"] = red_pixels(image)
         expect(refs(seen["loaded"]["chosen"]) == ["US-1234"] and seen["loaded"]["box"].lower() == "abcdedf",
            "Shown: " + repr(seen["loaded"]))
         expect(seen["box_red"] >= 3 and names_all(seen["line"][0], ("park",)), "Not marked: " + repr(seen))
         expect(not seen["loaded"]["save"], "Save is enabled with nothing changed")
         seen["asked"] = job.close_and_answer(prefs, "Cancel")
         seen["written_by_a_look"] = special.changed(whole, special.flat(json.loads(
            job.file().read_text(encoding="utf-8-sig"))))
         expect(not seen["asked"] and job.digest() == before, "Opened and closed: " + repr(seen["asked"]))
         # Another setting saved while the bad value stands: refused, as for
         # every other Station field.
         prefs = job.open()
         control, was = search_control(prefs, "SCP MINIMUM LETTERS", job.output, job.journal)
         write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
         job.save_close()
         seen["refused"] = refused(job, "f-" + name + "-refused", ("park",))
         expect(job.digest() == before, "A refused save wrote the file")
         finish()
         time.sleep(0.4)
         seen["mended"] = dict(job.state("f-" + name + "-mended"), line=job.line("f-" + name + "-mended"))
         seen["closed"], seen["stored"] = job.save_close(), job.stored()
         expect(seen["closed"] and seen["stored"] == wanted and not seen["mended"]["line"][1], "Mended: " + repr(seen))
         return seen
      return action

   def again(value):
      close_normally(job.app, job.main, job.journal)
      job.seed_park(value)
      job.start()
      return value

   def lower_case():
      prefs = job.open()
      job.wait_names()
      seen = {"loaded": job.state("f-lower-loaded")}
      expect(refs(seen["loaded"]["chosen"]) == ["US-1234"] and not seen["loaded"]["box"] and not seen["loaded"]["save"],
         "Shown: " + repr(seen["loaded"]))
      seen["asked"] = job.close_and_answer(prefs, "Cancel")
      prefs = job.open()
      control, was = search_control(prefs, "SCP MINIMUM LETTERS", job.output, job.journal)
      write_value(control, was, "4" if was["value"] != "4" else "3", job.journal)
      before = special.file_settings(job)
      seen["closed"] = job.save_close()
      seen["changed"] = special.changed(before, special.file_settings(job))
      seen["stored"] = job.stored()
      expect(not seen["asked"] and seen["closed"] and seen["stored"] == "us-1234" and "My.Park" not in seen["changed"]
         and seen["changed"], "Lower case: " + repr(seen))
      return seen

   job.step("f-another-setting-saved", another_setting_saved)
   job.step("f-seed-1", lambda: again("US-1234,abcdedf"))
   job.step("f-corrected", bad("corrected", lambda: job.add("US-0002"), "US-1234,US-0002"))
   job.step("f-seed-2", lambda: again("US-1234,abcdedf"))
   job.step("f-deleted", bad("deleted", job.clear_box, "US-1234"))
   job.step("f-seed-3", lambda: again("us-1234"))
   job.step("f-lower-case", lower_case)


# -- bench-myparks-nolist ---------------------------------------------------

def nolist_steps(job):
   def by_reference():
      job.open()
      seen = {"open": job.state("g1-no-list")}
      expect(seen["open"]["download_shown"] and names_all(seen["open"]["ocr"], ("noparklistisloaded",)),
         "The status does not say there is no list: " + repr(seen))
      job.add("US-1234")
      job.add("US-3432")
      seen["added"] = job.state("g2-added")
      job.search("honeymoon")
      job.save_close()
      seen["name"] = refused(job, "g3-name-without-a-list", ("park", "honeymoon"))
      job.clear_box()
      seen["closed"], seen["stored"] = job.save_close(), job.stored()
      expect(refs(seen["added"]["chosen"]) == ["US-1234", "US-3432"] and seen["closed"]
         and seen["stored"] == "US-1234,US-3432", "By reference: " + repr(seen))
      return seen

   def names_arrive_late():
      """The file appears; the next opening asks for it and shows the page
      before it is read. A bigger file would only make the wait longer."""
      shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
      before = job.digest()
      self_opened = time.monotonic()
      job.journal.perform("open Preferences", lambda: job.main.type_keys("^j"))
      prefs = job.app.window(title="TR4W Preferences", class_name="Window", visible_only=True)
      prefs.wait("visible enabled", timeout=10)
      job.startup = job.app.window(handle=prefs.handle)
      job.frame = Frame(job.startup)
      seen, history = {}, []
      while time.monotonic() - self_opened < 20:
         rows = job.chosen()
         if not history or history[-1][1] != rows:
            history.append([round(time.monotonic() - self_opened, 2), rows, job.save_enabled()])
         if rows and all("  " in row for row in rows):
            break
         time.sleep(0.05)
      seen["history"] = history
      time.sleep(0.5)
      seen["after"] = job.state("d9-names-arrived")
      seen["asked"] = job.close_and_answer(job.startup, "Cancel")
      seen["file_same"] = job.digest() == before
      expect(all("  " in row for row in seen["after"]["chosen"]) and len(seen["after"]["chosen"]) == 2,
         "The names did not arrive: " + repr(seen))
      expect(len(history) > 1, "The names were there from the start, so nothing arrived late: " + repr(history))
      expect(not seen["after"]["save"] and not seen["asked"] and seen["file_same"], "Late names: " + repr(seen))
      return seen

   job.step("g-by-reference", by_reference)
   job.step("d-names-arrive-late", names_arrive_late)


def run(root, run_name, output, journal, phase):
   job = Job(root, run_name, output, journal)
   if phase != "bench-myparks-nolist":
      shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
   if phase == "bench-myparks-stored":
      job.seed_park("US-1234,XX")
   try:
      job.start()
      {"bench-myparks-look": look_steps, "bench-myparks-edit": edit_steps,
         "bench-myparks-stored": stored_steps, "bench-myparks-nolist": nolist_steps}[phase](job)
      if job.app.is_process_running():
         def leave():
            for shown in job.app.windows(title="TR4W Preferences", class_name="Window", visible_only=True):
               if shown.is_visible():
                  job.close_and_answer(job.app.window(handle=shown.handle), "Cancel")
            close_normally(job.app, job.main, journal)
         job.step("close", leave)
      job.facts["crash"] = special.crash_lines(job)
      if job.facts["crash"]:
         job.failures.append("Crash in tr4w.log: " + repr(job.facts["crash"]))
   finally:
      job.save()
      if job.app is not None and job.app.is_process_running():
         job.app.kill()
   return {"passed": not job.failures, "failures": job.failures,
      "pid": None if job.app is None else job.app.process, "note": "facts.json; the look is for a person to judge"}
