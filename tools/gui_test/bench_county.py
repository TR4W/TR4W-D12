"""Observe QSO-party form behavior using visible controls and isolated inputs."""

import json
from contextlib import closing
import sqlite3
from pywinauto.timings import wait_until

from contest_forms import choose_contest, set_field, dismiss_grid_prompt
from search_box import search_boxes
from session import capture, close_normally
from contest_logs import logs_in


def inspect(app, startup, output, journal):
   observations = []
   for name in ("Florida QSO Party", "Texas QSO Party", "Colorado QSO Party"):
      choose_contest(startup, name, journal)
      slug = name.split()[0].lower()

      def observe(state):
         capture(startup, output / (slug + "-" + state + ".png"))
         observations.append({"contest": name, "state": state, "controls": [
            {"class": control.class_name(), "text": control.window_text(),
             "enabled": control.is_enabled(), "rect": str(control.rectangle())}
            for control in startup.descendants() if control.is_visible()]})

      observe("initial")
      boxes = [control for control in startup.descendants(class_name="Button")
         if control.is_visible() and "I am in" in control.window_text().replace("&", "")]
      if len(boxes) == 1:
         journal.perform("toggle in-state for " + name, boxes[0].click_input)
         observe("toggled")
         boxes[0].click_input()
   (output / "county-observations.json").write_text(json.dumps(observations, indent=3), encoding="utf-8")
   startup.child_window(title="Cancel").click_input()
   app.wait_for_process_exit(timeout=20)
   return {"passed": True, "note": "Discovery captures only; no county requirements accepted yet"}


def in_state_box(startup):
   matches = [control for control in startup.descendants(class_name="Button")
      if control.is_visible() and "I am in" in control.window_text().replace("&", "")]
   if len(matches) != 1:
      raise AssertionError("In-state checkbox is not unique")
   return matches[0]


def county_box(startup):
   """The in-state list: the only searchable drop-down on New Contest."""
   boxes = search_boxes(startup)
   if len(boxes) != 1:
      raise AssertionError("In-state county list is not unique: " + str(len(boxes)))
   return boxes[0]


def tick_in_state(startup, area, output):
   # Wait for the selected party's own caption: the form is rebuilt per contest.
   wait_until(5, 0.1, lambda: area in in_state_box(startup).window_text())
   capture(startup, output / (area.lower() + "-before-checkbox.png"))
   if in_state_box(startup).get_check_state() != 1:
      in_state_box(startup).click_input()
   wait_until(3, 0.1, lambda: in_state_box(startup).get_check_state() == 1)


def pick_county(startup, ok, area, code, journal):
   """Physically click county CODE in the in-state list; the OK button must
   enable. Returns the rows a search for the code leaves."""
   listing = county_box(startup)
   items = listing.matches(code)
   matches = [text for text in items if text.split(" - ")[0] == code]
   if len(matches) != 1:
      raise AssertionError("County code is not unique: " + code + " in " + repr(items))
   # Reading the rows chose one. Another county first, so the click is a choice.
   next(text for text in listing.walk() if text != matches[0])
   journal.perform("physically click " + area + " " + code + " county",
      lambda: listing.choose_by_mouse(matches[0]))
   wait_until(3, 0.1, ok.is_enabled)
   return items


def check(app, startup, root, run_name, output, journal, phase):
   results = {}

   def box():
      return in_state_box(startup)

   def county():
      return county_box(startup)

   def in_state(area):
      tick_in_state(startup, area, output)

   state = choose_contest(startup, "Florida QSO Party", journal)[0]
   ok = startup.child_window(title_re="&?OK", class_name="Button")
   results["florida_states"] = []
   for value, accepted in (("GA", True), ("XX", False), ("ALC", False), ("FL", False), ("DX", True), ("ON", True)):
      set_field(state, value, journal)
      wait_until(3, 0.1, lambda: ok.is_enabled() == accepted)
      capture(startup, output / ("florida-" + value + ".png"))
      results["florida_states"].append({"value": value, "accepted": accepted})
   # Minnesota: a party whose exchange has a name. Colorado's has none since its
   # 2026 rules (2026-12-20).
   fields = choose_contest(startup, "Minnesota QSO Party", journal)
   if len(fields) != 2:
      raise AssertionError("Minnesota state/name fields not unique")
   set_field(fields[1], "TOM", journal)
   for _ in range(2):
      box().click_input()
      wait_until(3, 0.1, lambda: any(control.is_visible() and control.window_text() == "TOM"
         for control in startup.descendants(class_name="Edit")))
   capture(startup, output / "minnesota-name-retained.png")
   results["minnesota_name_retained"] = True
   results["unchanged_parties"] = []
   for name in ("British Columbia QSO Party", "Ontario QSO Party", "Quebec QSO Party",
      "Combined Indiana, 7th Call Area, New England and Delaware QSO Party"):
      choose_contest(startup, name, journal)
      capture(startup, output / (name.split()[0].lower() + "-unchanged.png"))
      if any(control.is_visible() and "I am in" in control.window_text()
         for control in startup.descendants(class_name="Button")):
         raise AssertionError("Unexpected in-state checkbox for " + name)
      results["unchanged_parties"].append(name)
   state = choose_contest(startup, "7th Call Area QSO Party", journal)[0]
   for value, accepted in (("AZ", False), ("CA", True)):
      set_field(state, value, journal)
      wait_until(3, 0.1, lambda: ok.is_enabled() == accepted)
      capture(startup, output / ("7qp-" + value + ".png"))
   in_state("7th area")
   results["7qp_counties"] = county().matches("AZAPH")
   # The county files name their counties since 2026-11-20.
   if "AZAPH - Apache" not in results["7qp_counties"]:
      raise AssertionError("7QP county AZAPH - Apache absent: " + repr(results["7qp_counties"]))
   capture(startup, output / "7qp-county.png")
   choose_contest(startup, "Texas QSO Party", journal)
   in_state("TX")
   # Before the rows are read: reading them chooses one, and the form keeps it.
   if ok.is_enabled():
      raise AssertionError("Texas OK enabled before choosing county")
   items = county().matches("Anderson")
   results["texas_counties"] = items
   if not any("ANDE" in item and "Anderson" in item for item in items):
      raise AssertionError("Texas named county ANDE - Anderson absent")
   capture(startup, output / "texas-county.png")
   texas = phase == "bench-county-texas"
   area, code, slug = ("TX", "ANDE", "texas") if texas else ("FL", "ALC", "florida")
   choose_contest(startup, "Texas QSO Party" if texas else "Florida QSO Party", journal)
   in_state(area)
   if not texas and ok.is_enabled():
      raise AssertionError("Florida OK enabled before choosing county")
   pick_county(startup, ok, area, code, journal)
   capture(startup, output / (slug + "-county-selected.png"))
   ok.click_input()
   main = app.window(title_re=r"TR4W v.*")
   main.wait("visible enabled", timeout=30)
   dismiss_grid_prompt(app, journal)
   capture(main, output / (slug + "-created.png"))
   close_normally(app, main, journal)
   databases = list(logs_in(root / "runs" / run_name, "*.db"))
   if len(databases) != 1:
      raise AssertionError("Florida database is not unique")
   with closing(sqlite3.connect(databases[0].resolve().as_uri() + "?mode=ro", uri=True)) as connection:
      rows = connection.execute("SELECT command,value FROM config WHERE command='MY STATE'").fetchall()
   if rows != [("MY STATE", code)]:
      raise AssertionError("County was not stored as " + code + ": " + repr(rows))
   results[slug + "_saved"] = rows
   (output / "county-result.json").write_text(json.dumps(results, indent=3), encoding="utf-8")
   return {"passed": True, "note": "County validation and saved " + slug + " county passed; screenshots require review"}
