"""Issue 391: INITIAL EXCHANGE SOURCE, in a Texas QSO Party log worked from Texas.

   bench-initial-exchange   the row in Preferences > Contest > Initial exchange, its
                            list and tooltip; the DX prefix filled in with CONTEST
                            DEFAULT and with NONE; NAME while the log is open, and
                            after it is opened again; CUSTOM with NAME QTH.

The names come from the TRMASTER.DTA the program ships (W1AW is HIRAM there; a
changed file needs a changed name here). It has no QTH for that call, so CUSTOM
shows the name only.
"""

import time

from bench_county import county_box, tick_in_state
from bench_parks398 import expect
from bench_preferences import write_value
from bench_remaining import hover_for_hints
from input_checks import names_all
from input_ui import ocr
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import capture

SETTING, CUSTOM = "INITIAL EXCHANGE SOURCE", "CUSTOM INITIAL EXCHANGE STRING"
NOTE = "Normally set automatically by the contest"
CHOICES = ["CONTEST DEFAULT", "NONE", "NAME", "NAME QTH", "CHECK SECTION", "SECTION", "QTH", "FOC NUMBER", "GRID",
   "ZONE", "USER 1", "USER 2", "USER 3", "USER 4", "USER 5", "CUSTOM"]
KNOWN, NAME = "W1AW", "HIRAM"
DX = "DL/W1AW"


def seed_station(data):
   data["settings"]["My"].update({"Call": "NY4I", "MainCallsign": "NY4I"})


def steps(run):
   def in_state(startup):
      tick_in_state(startup, "TX", run.output)
      run.facts["county"] = next(text for text in county_box(startup).walk() if text.strip())
      time.sleep(0.5)

   def filled(call):
      """What stands in the exchange box once CALL has been taken."""
      run.clear_entry()
      box, exchange = entry_fields(run.main)
      box.click_input()
      run.journal.perform("type " + call, lambda: box.type_keys(call))
      run.journal.perform("to the exchange without CW", lambda: box.type_keys("^{ENTER}"))
      time.sleep(0.8)
      text = exchange.window_text().strip()
      capture(run.main, run.output / ("filled-" + call.replace("/", "-") + "-" + run.source + ".png"))
      run.clear_entry()
      return text

   def set_source(value, custom=None):
      run.open()
      if custom is not None:
         run.type_in(CUSTOM, custom)
      control, seen = run.find(SETTING)
      write_value(control, seen, value, run.journal)
      run.save_prefs(close=True)
      run.source = value.replace(" ", "-").lower()

   def start():
      title = run.create_log("Texas QSO Party", "NY4I", prepare=in_state, may_warn=True)
      run.source = "contest-default"
      return title

   def the_row():
      run.open()
      control, seen = run.find(SETTING)
      expect(seen["kind"] == "combo" and seen["value"] == "CONTEST DEFAULT", "The row opens as " + repr(seen))
      picture = run.output / "row.png"
      capture(run.prefs, picture)
      text = ocr(picture)
      expect(names_all(text, (NOTE, "Initial Exchange Source")), "The note or the row was not read: " + repr(text))
      # Last on its page: nothing that takes input stands below it.
      below = [c for c in run.prefs.descendants(class_name="Edit") + run.prefs.descendants(class_name="Button")
         if c.is_visible() and c.window_text() not in ("Save", "Save and close", "Cancel")
         and c.rectangle().top > control.rectangle().bottom and c.rectangle().left > run.prefs.rectangle().left + 200]
      expect(not below, "Below the row: " + repr([c.window_text() for c in below]))
      seen = {"choices": control.matches()}
      expect(seen["choices"] == CHOICES, "The list offers " + repr(seen["choices"]))
      seen["hint"] = hover_for_hints(run.prefs, control, {}, run.output / "row-hover.png")["hints"]
      expect(any(NOTE in hint["title"] or names_all(hint["title"], (NOTE,)) for hint in seen["hint"]),
         "The tooltip is " + repr(seen["hint"]))
      # Reading the list chose every row and then the first again.
      seen["cancel_asked"] = run.cancel()
      return seen

   def prefix_both_times():
      seen = {"default": filled(DX)}
      set_source("NONE")
      seen["none"] = filled(DX)
      seen["none_known_name"] = filled(KNOWN)
      expect(seen["default"].endswith("DL") and seen["none"].endswith("DL"), "Filled in: " + repr(seen))
      expect(NAME not in seen["none_known_name"], "NONE fills in a name: " + repr(seen))
      return seen

   def name_at_once():
      run.take_log_line_count()
      set_source("NAME")
      lines = [line for line in run.new_log_lines() if "[FCONTEST] " + SETTING in line]
      seen = {"filled": filled(KNOWN), "lines": lines}
      expect(NAME in seen["filled"], "Filled in: " + repr(seen["filled"]))
      expect(len(lines) == 1 and SETTING + " = NAME" in lines[0], "tr4w.log says: " + repr(lines))
      return seen

   def after_opening_again():
      run.close()
      run.open_log(may_warn=True)
      seen = {"filled": filled(KNOWN)}
      run.open()
      seen["shown"] = run.value(SETTING)
      run.cancel()
      expect(seen["shown"] == "NAME" and NAME in seen["filled"], "Opened again: " + repr(seen))
      return seen

   def custom():
      run.take_log_line_count()
      set_source("CUSTOM", "NAME QTH")
      # The name alone is what NAME fills in too, so the log says which is in force.
      lines = [line for line in run.new_log_lines() if "[FCONTEST] " + SETTING in line]
      seen = {"filled": filled(KNOWN), "lines": lines}
      expect(NAME in seen["filled"] and len(lines) == 1 and SETTING + " = CUSTOM" in lines[0],
         "Filled in: " + repr(seen))
      return seen

   if run.step("start", start):
      run.step("1-the-row", the_row)
      run.step("2-dx-prefix", prefix_both_times)
      if run.step("3-name-at-once", name_at_once):
         run.step("4-after-opening-again", after_opening_again)
      run.step("5-custom", custom)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_station)
   return guarded(job, lambda: steps(job))
