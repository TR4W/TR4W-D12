"""Exercise the contest picker, resizable log and rover in the released Windows UI."""

from contextlib import closing
import re
import sqlite3

from pywinauto.controls.win32_controls import ListBoxWrapper
from pywinauto import mouse
from pywinauto.timings import wait_until

from bench_county import pick_county, tick_in_state
from bench_year_sent import database_of, select_band_mode
from contest_forms import choose_contest, dismiss_grid_prompt
from qso_entry import entry_fields, log_without_cw
from session import capture, close_normally, describe_windows, select_menu


def check_picker(startup, output, journal):
   listing = ListBoxWrapper(startup.child_window(class_name="LCLListBox").handle)
   upcoming = startup.child_window(title="Upcoming contests first")
   if upcoming.get_check_state():
      upcoming.click_input()
   listing.type_keys("{HOME}")
   alphabetical = listing.item_texts()
   index, = listing.selected_indices()
   selection = alphabetical[index]

   journal.perform("sort contest list by next start", upcoming.click_input)
   sorted_rows = listing.item_texts()
   index, = listing.selected_indices()
   if not upcoming.get_check_state() or sorted_rows[index] != selection:
      raise AssertionError("Changing the order lost the selected contest")
   if sorted_rows == alphabetical or sorted(sorted_rows) != sorted(alphabetical):
      raise AssertionError("Upcoming sort did not reorder the same contests")
   dates = [match.group(1) for row in sorted_rows
      if (match := re.search(r"\((\d{4}-\d{2}-\d{2})(?: \d{2}:\d{2} UTC)?\)$", row))]
   if len(set(dates)) < 2 or dates != sorted(dates):
      raise AssertionError("Upcoming dates are out of order or missing: " + repr(dates))
   # Put the top of the ranked list on screen and keep the detail panel populated.
   listing.type_keys("{HOME}")
   capture(startup, output / "contest-picker.png")
   return dates[:5]


def check_resize(main, output, journal):
   bounds = main.rectangle()
   journal.perform("position main window inside the VM work area", lambda: main.move_window(
      x=24, y=32, width=bounds.width(), height=bounds.height()))
   main.set_focus()
   before = main.rectangle()
   start = (before.right - 5, before.bottom - 5)
   target = (start[0] + 150, start[1] + 90)

   def drag_corner():
      mouse.press(coords=start)
      try:
         mouse.move(coords=target)
      finally:
         mouse.release(coords=target)

   journal.perform("drag the main window larger in both directions", drag_corner)
   wait_until(5, 0.1, lambda: main.rectangle().width() > before.width()
      and main.rectangle().height() > before.height())
   after = main.rectangle()
   call, _ = entry_fields(main)
   exchange = [control for control in main.descendants()
      if control.is_visible() and control.window_text() == "5NN ALC"]
   if len(exchange) != 1 or exchange[0].rectangle().bottom > call.rectangle().top:
      raise AssertionError("The Florida sent exchange is missing above the callsign field")
   capture(main, output / "main-window.png")
   return {"before": [before.width(), before.height()], "after": [after.width(), after.height()],
      "sent_exchange": "5NN ALC"}


def check(app, startup, root, run_name, output, journal):
   dates = check_picker(startup, output, journal)
   choose_contest(startup, "Florida QSO Party", journal)
   tick_in_state(startup, "FL", output)
   ok = startup.child_window(title_re="&?OK", class_name="Button")
   pick_county(startup, ok, "FL", "ALC", journal)
   journal.perform("create the in-state Florida log", ok.click_input)
   main = app.window(title_re=r"TR4W v\..*")
   main.wait("visible enabled", timeout=30)
   dismiss_grid_prompt(app, journal)
   select_band_mode(main, "40", "CW", journal)
   log_without_cw(main, "W4AFC", "599 PIN", journal)
   layout = check_resize(main, output, journal)

   select_menu(main, ("Tools", "Commands", "where this station is roving"), journal)
   rover = app.window(title="Rover")
   rover.wait("visible enabled", timeout=10)
   units = rover.child_window(class_name="Edit")
   journal.perform("enter Alachua and Baker counties", lambda: units.set_edit_text("ALC BAK"))
   capture(rover, output / "rover.png")
   journal.perform("activate county-line operation", rover.child_window(title="OK").click_input)
   rover.wait_not("visible", timeout=10)
   if not any(control.is_visible() and control.window_text() == "ROVER W1AW/ALC/BAK"
      for control in main.descendants()):
      raise AssertionError("The active rover call is missing from the main window")
   log_without_cw(main, "W7SP", "599 UT", journal)
   call, _ = entry_fields(main)
   journal.perform("reopen Rover from the callsign field", lambda: call.type_keys("ROVER{ENTER}"))
   rover.wait("visible enabled", timeout=10)
   if units.window_text() != "ALC BAK":
      raise AssertionError("Reopening Rover lost the selected counties")
   journal.perform("turn off rover operation", rover.child_window(title="Rover off").click_input)
   rover.wait_not("visible", timeout=10)
   if call.window_text():
      raise AssertionError("The typed ROVER command remained in the callsign field")
   if any(control.is_visible() and control.window_text() == "ROVER W1AW/ALC/BAK"
      for control in main.descendants()):
      raise AssertionError("The rover call remained visible after turning off")
   describe_windows(app, output)
   close_normally(app, main, journal)

   database = database_of(root, run_name)
   with closing(sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)) as connection:
      rows = connection.execute(
         "SELECT my_rover_qth, my_sent_unit, my_rover_places FROM qso "
         "WHERE callsign = 'W7SP' AND deleted = 0 ORDER BY my_rover_qth").fetchall()
   if rows != [("ALC", "ALC", "ALC/BAK"), ("BAK", "BAK", "ALC/BAK")]:
      raise AssertionError("County-line contact did not save its two county exchanges: " + repr(rows))
   return {"passed": True, "first_upcoming_dates": dates, "main_window": layout, "rover_rows": rows}
