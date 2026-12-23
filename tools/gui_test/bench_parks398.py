"""Issue 398: New Contest's park list for a POTA activator (uParkListFrame).

Five phases, each its own start with no contest log:
   bench-parks-list      tick/untick geometry, search, a match chosen by the mouse
                         and by Down+Enter (either only FILLS THE BOX, issue 516;
                         Add or a second Enter adds it), Escape, Enter on a typed
                         reference, paste, duplicate, a bad reference and OK,
                         Remove; ends with Cancel.
   bench-parks-create    paste two parks, OK, one QSO without CW, ADIF export.
   bench-parks-state     issue 400: US-4562 is in CA, OR and WA, so OK waits for
                         the state; then a two-fer and a four-fer, the Park
                         column, and the ADIF's MY_STATE and US-4562@US-CA.
   bench-parks-nolist    no pota_parks.csv; the one-time download question is
                         answered No; the Download button is only LOOKED AT.
   bench-parks-prefill   My Park seeded in tr4w.json: the list must start EMPTY
                         all the same (NY4I, 2026-12-21) with OK disabled; then two
                         parks are added and Enter in the EMPTY search box presses OK.

The park list is C:\\TR4W-Test\\readiness\\pota_parks.csv, copied beside the
run's tr4w.json: --settings moves the writable directory there (uAppPaths).
Labels are windowless, so what they say is OCR plus the screenshot; the
verdicts come from the list boxes, the buttons, the database and the ADIF.
"""

from contextlib import closing
import ctypes
import json
from pathlib import Path
import re
import shutil
import sqlite3
import time
import traceback

from pywinauto.controls.win32_controls import ListBoxWrapper

from bench_mcd_ok import edits, type_into, ok_button, LB_SETTOPINDEX
from bench_year_sent import select_band_mode
from input_ui import ocr
from search_box import EditWithList, plain_edits, search_boxes
from session import answer_question, capture, close_normally, launch
from contest_logs import logs_in

PARK_CSV = Path(r"C:\TR4W-Test\readiness\pota_parks.csv")
# Both in California: an activator is in one state, so parks with none in common
# make New Contest ask (issue 400).
TWO_PARKS = "US-3432,US-0014"


class Frame:
   """The park list's controls, found by the captions of its own buttons."""

   def __init__(self, startup):
      self.startup = startup

   def button(self, caption):
      found = [c for c in self.startup.descendants(class_name="Button")
         if c.window_text().replace("&", "") == caption and c.is_visible()]
      return found[0] if len(found) == 1 else None

   def lists(self):
      return sorted([c for c in self.startup.descendants(class_name="LCLListBox") if c.is_visible()],
         key=lambda c: (c.rectangle().left, c.rectangle().top))

   def chosen(self):
      """The parks chosen: the one list above the Add line."""
      add = self.button("Add").rectangle()
      found = [c for c in self.lists() if c.rectangle().left < add.left - 20 < c.rectangle().right
         and c.rectangle().bottom <= add.top]
      if len(found) != 1:
         raise RuntimeError("Not one list above Add: " + repr([str(c.rectangle()) for c in found]))
      return ListBoxWrapper(found[0].handle)

   def finder(self):
      """The search box with its pop-up of matches."""
      return EditWithList(self.box().handle)

   def box(self):
      middle = self.button("Add").rectangle().mid_point().y
      found = [c for c in self.startup.descendants(class_name="Edit") if c.is_visible()
         and c.rectangle().top <= middle <= c.rectangle().bottom
         and c.rectangle().right <= self.button("Add").rectangle().left + 2
         and c.rectangle().left >= self.chosen().rectangle().left - 2]
      if len(found) != 1:
         raise RuntimeError("Park search box is not unique: " + str(len(found)))
      return found[0]


class Job:
   def __init__(self, root, run_name, output, journal):
      self.run, self.output, self.journal = root / "runs" / run_name, output, journal
      self.facts, self.failures, self.steps = {}, [], {}
      self.startup = None
      self.frame = None

   def save(self):
      self.facts["steps"] = self.steps
      (self.output / "facts.json").write_text(json.dumps(self.facts, indent=3, default=str), encoding="utf-8")

   def step(self, name, action):
      try:
         self.steps[name] = {"ok": True, "saw": action()}
      except Exception as error:
         self.steps[name] = {"ok": False, "error": repr(error), "trace": traceback.format_exc()}
         self.failures.append(name + ": " + repr(error))
      self.save()

   def shot(self, name):
      time.sleep(0.4)
      path = self.output / (name + ".png")
      capture(self.startup, path)
      try:
         return ocr(path)
      except Exception as error:
         return "OCR unavailable: " + repr(error)

   def state(self, name):
      """What the list holds now, with the screenshot of the same moment."""
      text = self.shot(name)
      return {"chosen": self.frame.chosen().item_texts(),
         "box": self.frame.box().window_text(), "ok_enabled": ok_button(self.startup).is_enabled(),
         "remove_enabled": self.frame.button("Remove").is_enabled(),
         "download_shown": self.frame.button("Download list") is not None, "ocr": text}

   def databases(self):
      return [str(path.relative_to(self.run)) for path in logs_in(self.run)]

   def paste(self, text):
      import win32clipboard
      win32clipboard.OpenClipboard()
      try:
         win32clipboard.EmptyClipboard()
         win32clipboard.SetClipboardText(text, win32clipboard.CF_UNICODETEXT)
      finally:
         win32clipboard.CloseClipboard()
      box = self.frame.box()
      box.click_input()
      box.type_keys("^a{BACKSPACE}")
      self.journal.perform("paste " + text, lambda: box.type_keys("^v"))
      time.sleep(0.5)

   def search(self, text):
      box = self.frame.box()
      box.click_input()
      box.type_keys("^a{BACKSPACE}")
      started = time.monotonic()
      self.journal.perform("type " + text, lambda: box.type_keys(text, with_spaces=True))
      time.sleep(0.5)
      return round(time.monotonic() - started - 0.5, 2)

   def controls(self):
      frame = self.startup.rectangle()
      rows = []
      for control in self.startup.descendants():
         if control.is_visible() and control.class_name() in ("Button", "Edit", "LCLListBox", "LCLComboBox"):
            r = control.rectangle()
            rows.append({"class": control.class_name(), "text": control.window_text()[:50],
               "rect": [r.left, r.top, r.right, r.bottom],
               "inside_window": frame.left <= r.left and r.right <= frame.right
                  and frame.top <= r.top and r.bottom <= frame.bottom})
      return rows


def activator_box(startup):
   found = [c for c in startup.descendants(class_name="Button")
      if c.is_visible() and "Activator" in c.window_text().replace("&", "")]
   if len(found) != 1:
      raise RuntimeError("Activator box is not unique")
   return found[0]


def height(startup):
   rect = startup.rectangle()
   return [rect.width(), rect.height()]


def choose_pota(job, app):
   startup = app.window(title_re=r".*Open configuration file or start a new contest")
   job.journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
   job.startup = startup
   job.frame = Frame(startup)
   find, call, _ = edits(startup)
   type_into(find, "Parks on the Air", job.journal, "search box")
   type_into(call, "W1AW", job.journal, "call box")
   time.sleep(0.5)
   listing = ListBoxWrapper(job.frame.lists()[0].handle)
   texts = listing.item_texts()
   rows = [i for i, text in enumerate(texts) if "Parks on the Air" in text]
   if len(rows) != 1:
      raise RuntimeError("POTA is not one row: " + repr(texts))
   listing.send_message(LB_SETTOPINDEX, rows[0], 0)
   rect = listing.item_rect(rows[0])
   job.journal.perform("click POTA", lambda: listing.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2)))
   time.sleep(0.8)
   return {"row": texts[rows[0]], "size": height(startup), "ocr": job.shot("01-pota-chosen")}


def tick(job, name):
   job.journal.perform("click Activator", activator_box(job.startup).click_input)
   time.sleep(1.0)
   deadline = time.monotonic() + 15
   if PARK_CSV.is_file() and (job.run / PARK_CSV.name).is_file():
      # The list is read on a thread; the Download button goes when it is in.
      while time.monotonic() < deadline and job.frame.button("Download list") is not None:
         time.sleep(0.2)
   return dict(job.state(name), size=height(job.startup), controls=job.controls())


def choose_first_by_mouse(job, wanted):
   """The top match of the open list clicked: WANTED stands in the box, the list
   closes and NOTHING IS ADDED (NY4I, 2026-12-23). Returns what the box shows."""
   count = len(job.frame.chosen().item_texts())
   shown = job.journal.perform("click the first match", lambda: job.frame.finder().click_first_row())
   expect(shown.startswith(wanted + "  "), "A click on the first match put " + repr(shown) + " in the box")
   expect(len(job.frame.chosen().item_texts()) == count, "Choosing a match added it without Add")
   return shown


def press_add(job):
   job.journal.perform("click Add", job.frame.button("Add").click_input)
   time.sleep(0.5)


def expect(condition, message):
   if not condition:
      raise AssertionError(message)


def phase_list(job, app):
   before = {}

   def a_tick():
      before["size"] = height(job.startup)
      seen = tick(job, "02-activator-ticked")
      seen["size_before"] = before["size"]
      user32 = ctypes.windll.user32
      seen["screen"] = [user32.GetSystemMetrics(0), user32.GetSystemMetrics(1), user32.GetDpiForSystem()]
      outside = [row for row in seen["controls"] if not row["inside_window"]]
      expect(not outside, "Controls outside the window: " + repr(outside))
      expect(job.startup.rectangle().bottom <= seen["screen"][1], "The window runs off the screen")
      return seen

   def b_mouse():
      took = job.search("cumberland gap")
      expect(job.frame.finder().list_window(), "No list of matches under the box")
      seen = job.state("03-search-cumberland")
      seen["typing_seconds"] = took
      seen["in_the_box"] = choose_first_by_mouse(job, "US-0019")
      seen["filled"] = job.state("04-chosen-by-mouse")
      press_add(job)
      seen["after"] = job.state("04b-added")
      expect(seen["after"]["box"] == "", "Add left the box filled: " + repr(seen["after"]["box"]))
      expect(seen["after"]["chosen"] == ["US-0019  Cumberland Gap National Historical Park (US-KY, US-TN, US-VA)"],
         "Chosen: " + repr(seen["after"]["chosen"]))
      return seen

   def b_down_enter():
      finder = job.frame.finder()
      before_rows = job.frame.chosen().item_texts()
      job.search("honeymoon")
      seen = job.state("05-search-honeymoon")
      job.journal.perform("Down", lambda: finder.press("{DOWN}"))
      time.sleep(0.3)
      job.shot("06-honeymoon-down")
      job.journal.perform("Escape", finder.escape)
      seen["after_escape"] = job.state("06b-escape-closes-the-list")
      expect(job.startup.is_visible() and seen["after_escape"]["box"] == "honeymoon",
         "Escape did more than close the list: " + repr(seen["after_escape"]["box"]))
      # Read by choosing each: every one names the word searched for.
      seen["matches"] = job.journal.perform("read the matches", lambda: list(finder.walk("honeymoon")))
      expect(seen["matches"] and all("honeymoon" in t.lower() for t in seen["matches"]),
         "A match without the word: " + repr(seen["matches"]))
      wanted = [t for t in seen["matches"] if t.startswith("US-1880  ")]
      expect(len(wanted) == 1, "US-1880 not found: " + repr(seen["matches"]))
      finder.search("honeymoon")
      keys = "{DOWN %d}{ENTER}" % (seen["matches"].index(wanted[0]) + 1)
      job.journal.perform("Down to US-1880 and Enter", lambda: finder.press(keys))
      time.sleep(0.5)
      seen["filled"] = job.state("07-chosen-by-down-enter")
      expect(seen["filled"]["box"] == wanted[0] and not finder.list_window(),
         "Down then Enter put " + repr(seen["filled"]["box"]) + " in the box")
      expect(seen["filled"]["chosen"] == before_rows, "Choosing a match added it: " + repr(seen["filled"]["chosen"]))
      job.journal.perform("Enter adds it", lambda: finder.press("{ENTER}"))
      seen["after"] = job.state("07b-added-by-enter")
      expect(len(seen["after"]["chosen"]) == len(before_rows) + 1 and seen["after"]["chosen"][-1].startswith(wanted[0]),
         "Enter did not add " + wanted[0] + ": " + repr(seen["after"]["chosen"]))
      return seen

   def c_enter():
      job.search("US-0001")
      job.journal.perform("Enter in the search box", lambda: job.frame.box().type_keys("{ENTER}"))
      time.sleep(1.0)
      expect(job.startup.is_visible(), "Enter closed New Contest")
      seen = job.state("08-enter-adds")
      seen["databases"] = job.databases()
      expect(not seen["databases"], "Enter created a contest: " + repr(seen["databases"]))
      expect(any(t.startswith("US-0001 ") for t in seen["chosen"]), "US-0001 not added: " + repr(seen["chosen"]))
      return seen

   def d_two():
      job.paste("US-1234 US-3432")
      typed = job.state("09-pasted-two")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("10-two-added")
      seen["while_typed"] = typed
      expect(sum(t.startswith(("US-1234 ", "US-3432 ")) for t in seen["chosen"]) == 2,
         "Two not added: " + repr(seen["chosen"]))
      return seen

   def i_added_in_view():
      """With three or more chosen, each park added is on a row in view."""
      seen = {"before": job.frame.chosen().item_texts()}
      expect(len(seen["before"]) >= 3, "Fewer than three chosen to begin with")
      for index, park in enumerate(("US-0002", "US-0003", "US-0004")):
         job.search(park)
         if index == 1:
            choose_first_by_mouse(job, park)
            press_add(job)
         else:
            job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
         time.sleep(0.4)
         rows = job.frame.chosen()
         texts = rows.item_texts()
         row = next((i for i, text in enumerate(texts) if text.startswith(park)), None)
         expect(row is not None, park + " not added: " + repr(texts))
         rect, area = rows.item_rect(row), rows.client_rect()
         seen[park] = {"row": row, "of": len(texts), "rect": str(rect), "area": str(area),
            "in_view": rect.top >= 0 and rect.bottom <= area.bottom}
         job.shot("10b-added-in-view-" + park)
      expect(all(seen[p]["in_view"] for p in ("US-0002", "US-0003", "US-0004")), "Out of view: " + repr(seen))
      return seen

   def d_repeat():
      count = len(job.frame.chosen().item_texts())
      job.paste("US-1234")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("11-repeat-refused")
      expect(len(seen["chosen"]) == count, "The same park was added twice: " + repr(seen["chosen"]))
      expect("Already" in seen["ocr"], "No 'Already in your list' read on screen")
      return seen

   def d_bad():
      count = len(job.frame.chosen().item_texts())
      job.paste("US-12")
      seen = {"typed_only": job.state("12-us12-typed")}
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen["after_enter"] = job.state("13-us12-named")
      expect(len(seen["after_enter"]["chosen"]) == count, "US-12 was added")
      job.journal.perform("click OK with US-12 in the box", lambda: ok_button(job.startup).click_input())
      time.sleep(1.5)
      expect(job.startup.exists(timeout=1) and job.startup.is_visible(), "OK went on with US-12 in the box")
      expect(not job.databases(), "OK created a contest: " + repr(job.databases()))
      seen["after_ok"] = job.state("14-us12-ok-blocked")
      expect("US-12" in seen["after_ok"]["box"], "US-12 left the box")
      expect("Not a park reference" in seen["after_ok"]["ocr"], "The refusal was not read on screen")
      job.frame.box().click_input()
      job.frame.box().type_keys("^a{BACKSPACE}")
      return seen

   def e_remove():
      chosen = job.frame.chosen()
      before_rows = chosen.item_texts()
      rect = chosen.item_rect(chosen.send_message(0x018E, 0, 0))
      chosen.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
      time.sleep(0.3)
      selected = [before_rows[i] for i in chosen.selected_indices()]
      first = job.state("15-row-selected")
      job.journal.perform("click Remove", job.frame.button("Remove").click_input)
      seen = job.state("16-after-remove")
      expect(len(selected) == 1 and seen["chosen"] == [t for t in before_rows if t != selected[0]],
         "Remove took the wrong row: " + repr([selected, before_rows, seen["chosen"]]))
      rows = job.frame.chosen()
      rows.send_message(LB_SETTOPINDEX, 0, 0)
      rect = rows.item_rect(0)
      rows.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
      gone = rows.item_texts()[0]
      job.journal.perform("Delete key", lambda: rows.type_keys("{DELETE}"))
      after = job.state("17-after-delete-key")
      expect(gone not in after["chosen"], "Delete key did not remove " + gone)
      return {"selected": selected, "before": before_rows, "row_selected": first, "removed": seen, "delete_key": after}

   def a_untick():
      job.journal.perform("untick Activator", activator_box(job.startup).click_input)
      time.sleep(0.8)
      seen = {"size": height(job.startup), "size_before_tick": before["size"], "ocr": job.shot("18-unticked"),
         "lists_shown": len(job.frame.lists())}
      expect(seen["size"] == before["size"], "Height not restored: " + repr(seen))
      expect(seen["lists_shown"] == 1, "The park list is still shown")
      return seen

   for name, action in (("a-tick", a_tick), ("b-choose-by-mouse", b_mouse), ("b-down-enter", b_down_enter),
      ("c-enter", c_enter), ("d-two", d_two), ("i-added-in-view", i_added_in_view), ("d-repeat", d_repeat), ("d-bad", d_bad), ("e-remove", e_remove),
      ("a-untick", a_untick)):
      job.step(name, action)


def created_main(job, app):
   main = app.window(title_re=r"TR4W v.*", visible_only=True)
   main.wait("visible", timeout=30)
   main = app.window(handle=main.handle)
   time.sleep(2.0)
   return main


def my_park(job):
   names = job.databases()
   expect(len(names) == 1, "Not one database: " + repr(names))
   with closing(sqlite3.connect((job.run / names[0]).resolve().as_uri() + "?mode=ro", uri=True)) as connection:
      rows = connection.execute("SELECT command,value,source FROM config WHERE command LIKE '%PARK%'").fetchall()
   return {"database": names[0], "rows": [list(row) for row in rows]}


def phase_create(job, app, root, run_name):
   main = None

   def two():
      seen = tick(job, "02-activator-ticked")
      job.paste(TWO_PARKS.replace(",", " "))
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("03-two-parks")
      expect(len(seen["chosen"]) == 2, "Chosen " + repr(seen["chosen"]))
      return seen

   def press_ok():
      nonlocal main
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      main = created_main(job, app)
      capture(main, job.output / "04-main.png")
      return {"title": main.window_text(), "stored": my_park(job)}

   def qso():
      from qso_entry import log_without_cw
      band = select_band_mode(main, "40", "CW", job.journal)
      # A two-fer: one contact, two parks, ONE record (issue 399)
      log_without_cw(main, "K6RB", "599 US-0001 US-0002", job.journal)
      time.sleep(1.0)
      capture(main, job.output / "05-qso.png")
      return band

   def export():
      from bench_exports import run_export
      text, outcome = run_export(app, main, root, run_name, job.output, job.journal, "adif", "pota")
      expect(text is not None, "No ADIF")
      seen = {"MY_POTA_REF": re.findall(r"<MY_POTA_REF:\d+>([^<]*)", text, re.I),
         "POTA_REF": re.findall(r"<POTA_REF:\d+>([^<]*)", text, re.I),
         "records": len(re.findall(r"<EOR>", text, re.I)), "text": text}
      expect(seen["records"] == 1 and [v.strip() for v in seen["MY_POTA_REF"]] == [TWO_PARKS],
         "ADIF: " + repr(seen))
      expect([v.strip() for v in seen["POTA_REF"]] == ["US-0001,US-0002"], "POTA_REF: " + repr(seen["POTA_REF"]))
      return seen

   def stored():
      seen = my_park(job)
      expect(Path(seen["database"]).parent.name == "databases", "The log is not in databases: " + seen["database"])
      with closing(sqlite3.connect((job.run / seen["database"]).resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         seen["qsos"] = connection.execute("SELECT count(*) FROM qso").fetchone()[0]
      expect(seen["qsos"] == 1, "A two-fer is %d rows, not one" % seen["qsos"])
      expect(any(row[0] == "MY PARK" and row[1] == TWO_PARKS for row in seen["rows"]), "MY PARK: " + repr(seen))
      return seen

   for name, action in (("d-two", two), ("f-ok", press_ok), ("f-qso", qso), ("f-export", export)):
      job.step(name, action)
   if main is not None:
      job.step("close", lambda: close_normally(app, main, job.journal))
      job.step("f-stored-after-close", stored)


def state_box(startup):
   """The state row: the only searchable drop-down on New Contest."""
   found = search_boxes(startup)
   return found[0] if len(found) == 1 else None


def phase_state(job, app, root, run_name):
   main = None

   def one_state():
      tick(job, "02-activator-ticked")
      job.paste("US-3432")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("03-one-state")
      seen["controls"] = job.controls()
      expect(seen["ok_enabled"], "OK is disabled with a park in one state")
      rows = job.frame.chosen()
      rect = rows.item_rect(0)
      rows.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
      job.journal.perform("Delete key", lambda: rows.type_keys("{DELETE}"))
      return seen

   def several_states():
      job.paste("US-4562")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("04-asks-the-state")
      seen["controls"] = job.controls()
      expect(not [r for r in seen["controls"] if not r["inside_window"]], "Controls outside the window")
      states = state_box(job.startup)
      expect(states is not None, "No state list")
      expect(not seen["ok_enabled"], "OK is enabled with no state chosen")
      # Reading the rows chooses each one, so only after OK was looked at.
      seen["states"] = states.matches()
      expect([t for t in seen["states"] if t] == ["CA", "OR", "WA"], "States offered: " + repr(seen["states"]))
      job.journal.perform("choose CA", lambda: states.choose("CA"))
      seen["after"] = job.state("05-ca-chosen")
      expect(seen["after"]["ok_enabled"], "OK is disabled with CA chosen")
      return seen

   def press_ok():
      nonlocal main
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      main = created_main(job, app)
      return {"title": main.window_text(), "stored": my_park(job)}

   def qsos():
      from qso_entry import log_without_cw
      band = select_band_mode(main, "40", "CW", job.journal)
      for call, parks in (("K6RB", "US-0001"), ("W6YX", "US-0001 US-0002"),
         ("K7GK", "US-1234 US-3432 US-2156 US-2343"), ("N6RO", "US-4562@US-OR")):
         log_without_cw(main, call, "599 " + parks, job.journal)
         time.sleep(1.0)
         capture(main, job.output / ("06-logged-" + call + ".png"))
      for index in range(12):
         log_without_cw(main, "K%dAB" % (index % 10) if index < 10 else "W%dCD" % index, "599 " +
            ("US-1234 US-3432 US-2156" if index % 3 == 2 else "US-0001"), job.journal)
      time.sleep(1.0)
      capture(main, job.output / "07-newest-in-view.png")
      return {"band": band, "ocr": ocr(job.output / "07-newest-in-view.png")}

   def export():
      from bench_exports import run_export
      text, outcome = run_export(app, main, root, run_name, job.output, job.journal, "adif", "pota")
      expect(text is not None, "No ADIF")

      def values(tag):
         return [v.strip() for v in re.findall(r"<" + tag + r":\d+>([^<]*)", text, re.I)]

      seen = {tag: values(tag) for tag in ("MY_STATE", "MY_POTA_REF", "MY_SIG_INFO", "POTA_REF", "SIG_INFO", "CALL")}
      seen["text"] = text
      expect(len(seen["CALL"]) == 16, "Records: " + repr(seen["CALL"]))
      expect(set(seen["MY_STATE"]) == {"CA"} and len(seen["MY_STATE"]) == 16, "MY_STATE: " + repr(seen["MY_STATE"]))
      expect(set(seen["MY_POTA_REF"]) == {"US-4562@US-CA"}, "MY_POTA_REF: " + repr(seen["MY_POTA_REF"]))
      expect(set(seen["MY_SIG_INFO"]) == {"US-4562"}, "MY_SIG_INFO: " + repr(seen["MY_SIG_INFO"]))
      expect("US-4562@US-OR" in seen["POTA_REF"] and "US-4562" in seen["SIG_INFO"], "A located worked park")
      return seen

   for name, action in (("a-one-state", one_state), ("b-several-states", several_states), ("c-ok", press_ok),
      ("d-qsos", qsos), ("e-export", export)):
      job.step(name, action)
   if main is not None:
      job.step("close", lambda: close_normally(app, main, job.journal))


def phase_nolist(job, app):
   def no_list():
      job.journal.perform("click Activator", activator_box(job.startup).click_input)
      asked = answer_question(app, "Download the list from pota.app now?", job.journal,
         job.output / "02a-download-question.png", timeout=10)
      expect(asked, "The one-time download question did not come")
      job.journal.perform("untick Activator", activator_box(job.startup).click_input)
      time.sleep(0.8)
      # Asked once: ticking again goes straight to the list.
      seen = tick(job, "02-no-park-list")
      seen["asked"] = asked
      expect(seen["download_shown"], "Download list is not offered")
      return seen

   def by_reference():
      job.search("US-1234")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("03-added-by-reference")
      expect(len(seen["chosen"]) == 1 and seen["chosen"][0].startswith("US-1234"), "Chosen: " + repr(seen["chosen"]))
      # With no list the park's state is unknown, so it is typed (issue 400).
      expect(not seen["ok_enabled"], "OK is enabled with no state given")
      # Issue 501: the state row stands between the chosen parks and the Add line.
      top = job.frame.chosen().rectangle().bottom
      bottom = job.frame.button("Add").rectangle().top
      boxes = [c for c in plain_edits(job.startup)
         if c.rectangle().top >= top and c.rectangle().bottom <= bottom]
      expect(len(boxes) == 1, "The state box is not unique: " + str(len(boxes)))
      boxes[0].click_input()
      job.journal.perform("type the state", lambda: boxes[0].type_keys("CO"))
      seen["after"] = job.state("03b-state-typed")
      expect(seen["after"]["ok_enabled"], "OK is disabled with the state typed")
      return seen

   def by_name():
      job.search("honeymoon")
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("04-name-without-list")
      expect(len(seen["chosen"]) == 1, "A name was added without a list")
      return seen

   for name, action in (("g-no-list", no_list), ("g-by-reference", by_reference), ("g-by-name", by_name)):
      job.step(name, action)


def phase_prefill(job, app):
   main = None

   def prefilled():
      seen = tick(job, "02-starts-empty")
      expect(seen["chosen"] == [], "The list did not start empty: " + repr(seen["chosen"]))
      expect(not seen["ok_enabled"], "OK is enabled with no park")
      job.paste(TWO_PARKS.replace(",", " "))
      job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
      seen = job.state("02b-two-added")
      expect([t[:7] for t in seen["chosen"]] == TWO_PARKS.split(","), "Chosen: " + repr(seen["chosen"]))
      return seen

   def empty_enter():
      nonlocal main
      job.frame.box().click_input()
      job.journal.perform("Enter in the empty box", lambda: job.frame.box().type_keys("{ENTER}"))
      main = created_main(job, app)
      capture(main, job.output / "03-main.png")
      seen = my_park(job)
      expect(any(row[0] == "MY PARK" and row[1] == TWO_PARKS for row in seen["rows"]), "MY PARK: " + repr(seen))
      return seen

   job.step("h-prefill", prefilled)
   job.step("h-empty-enter-presses-ok", empty_enter)
   if main is not None:
      job.step("close", lambda: close_normally(app, main, job.journal))


def run(root, run_name, output, journal, phase):
   job = Job(root, run_name, output, journal)
   if phase != "bench-parks-nolist":
      shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
   if phase == "bench-parks-prefill":
      path = job.run / "tr4w.json"
      data = json.loads(path.read_text(encoding="utf-8-sig"))
      data["settings"]["My"]["Park"] = TWO_PARKS
      path.write_text(json.dumps(data, indent=2), encoding="utf-8")
   app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
   (job.run / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   try:
      job.step("a-choose-pota", lambda: choose_pota(job, app))
      if phase == "bench-parks-list":
         phase_list(job, app)
      elif phase == "bench-parks-create":
         phase_create(job, app, root, run_name)
      elif phase == "bench-parks-state":
         phase_state(job, app, root, run_name)
      elif phase == "bench-parks-nolist":
         phase_nolist(job, app)
      else:
         phase_prefill(job, app)
      if app.is_process_running() and job.startup.exists(timeout=0) and job.startup.is_visible():
         journal.perform("Cancel", lambda: job.startup.child_window(title="Cancel", class_name="Button").click_input())
         app.wait_for_process_exit(timeout=20)
   finally:
      job.save()
      if app.is_process_running():
         app.kill()
   return {"passed": not job.failures, "failures": job.failures, "pid": app.process, "note": "facts.json"}
