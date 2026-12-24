"""POTA checks the parks-* cases (bench_parks398) do not make.

   bench-parkcheck-setup   New Contest. Issue 501: the state row stands between the
                           chosen parks and Add, Tab goes through it, and with no
                           park it leaves no gap. Issue 502: US-3791 with GA chosen, then
                           US-1880 (Florida): refused by name, and allowed again
                           once it is removed. Issue 516: IS-2710, which no list
                           holds, is cautioned and stops nothing. Issue 503: the
                           log's file name carries the parks, a second one a
                           number, and a hunter's log has the old name.
   bench-parkcheck-values  Tools > This contest's values of that log. Issue 516:
                           the same caution there. Issue 512: a park in another
                           state is refused, a corrected one is stored.
   bench-parkcheck-spot    Issue 500: a double-click on a cluster line fills the
                           exchange with the parks its comment names. The cluster
                           is bench_backup_mult_slides.MockCluster on 127.0.0.1.
                           Only the console line is clicked: the band map paints
                           its own cells, and both clicks end in TuneRadioToSpot.

   bench-parkcheck-map     Issue 500 on the band map: a double-click on a spot fills
                           the exchange with its park, over another park the log
                           knows for the station; a spot with no park leaves that
                           one; and in CQ WW a park in the comment fills nothing.

-setup and -values need the guest's pota_parks.csv, as the parks-* cases do.
"""

import shutil
import time

from PIL import Image, ImageGrab
from pywinauto import mouse

from bench_backup_mult_slides import MockCluster, PORT
from bench_log_names import ask
from bench_mcd_ok import ok_button
from bench_parks398 import PARK_CSV, TWO_PARKS, choose_pota, expect, my_park, state_box, tick
import bench_specialcalls
from bench_specialcalls import Job as ClusterJob, seed as seed_cluster, type_keys
from contest_logs import logs_in
from input_checks import names_all, names_any
from input_ui import dismiss, new_windows, ocr, owned_windows, window_body
from preferences_audit import focus_info
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields, log_without_cw
from save_checks import log_name, pale_yellow
from search_box import plain_edits
from session import capture, select_menu

NOT_LISTED = "Added, but not in the park list: IS-2710"


def pale(path):
   with Image.open(path) as image:
      return pale_yellow(image.convert("RGB").getdata())


def add(job, parks):
   job.paste(parks)
   job.journal.perform("Enter", lambda: job.frame.box().type_keys("{ENTER}"))
   time.sleep(0.5)


def remove(job, park):
   """The row of PARK clicked, then Remove."""
   rows = job.frame.chosen()
   index, = [i for i, text in enumerate(rows.item_texts()) if text.startswith(park)]
   rows.send_message(0x0197, index, 0)   # LB_SETTOPINDEX
   rect = rows.item_rect(index)
   rows.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2))
   job.journal.perform("Remove " + park, job.frame.button("Remove").click_input)
   time.sleep(0.5)


def activator(job, parks, name):
   """New Contest with POTA, Activator ticked and PARKS chosen."""
   job.new_contest()
   choose_pota(job, job.app)
   tick(job, name + "-ticked")
   add(job, parks.replace(",", " "))
   seen = job.state(name + "-parks")
   expect(len(seen["chosen"]) == len(parks.split(",")) and seen["ok_enabled"], "Not ready: " + repr(seen))


def press_ok(job, form):
   """OK in This contest's values; every box after it, read and answered with the
   first of these. The texts, and whether the window closed."""
   handle, boxes = form.handle, []
   known = set(owned_windows(job.app.process))
   job.journal.perform("OK", form.child_window(title="OK", class_name="Button").click_input)
   deadline = time.monotonic() + 3
   while time.monotonic() < deadline and handle in owned_windows(job.app.process):
      for box in new_windows(job.app.process, known):
         boxes.append(window_body(job.app, box))
         dismiss(job.app, box, job.journal, ("Apply", "No, new contacts only", "OK", "Cancel"))
         deadline = time.monotonic() + 3
      time.sleep(0.15)
   return boxes, handle not in owned_windows(job.app.process)


def new_log_name(job, before):
   added = [path for path in logs_in(job.run) if path not in before]
   expect(len(added) == 1 and added[0].parent.name == "databases", "New logs: " + repr(added))
   return added[0].name


def setup_steps(job):
   def ready():
      """New Contest with Activator ticked and no park chosen."""
      job.new_contest()
      choose_pota(job, job.app)
      tick(job, "ticked")

   def gap():
      return job.frame.button("Add").rectangle().top - job.frame.chosen().rectangle().bottom

   def state_row():
      ready()
      empty = gap()
      expect(state_box(job.startup) is None, "A state row with no park chosen")
      add(job, "US-1234")
      states = state_box(job.startup)
      expect(states is not None and states.window_text() == "CO", "The state row of a park in CO alone")
      chosen, add_line, row = job.frame.chosen().rectangle(), job.frame.button("Add").rectangle(), states.rectangle()
      expect(chosen.bottom <= row.top and row.bottom <= add_line.top,
         "The state row is not between the parks and Add: " + repr([str(r) for r in (chosen, row, add_line)]))
      job.shot("state-row")
      job.journal.perform("focus the chosen parks", job.frame.chosen().set_focus)
      stops = []
      for _ in range(4):
         type_keys("{TAB}")
         time.sleep(0.15)
         stops.append(focus_info(job.startup)["handle"])
      names = {states.edit.handle: "state", job.frame.box().handle: "search"}
      order = [names.get(handle, "other") for handle in stops]
      expect("state" in order and "search" in order and order.index("state") < order.index("search"),
         "Tab from the chosen parks goes to " + repr(order))
      with_row = gap()
      remove(job, "US-1234")
      expect(state_box(job.startup) is None and gap() == empty < with_row,
         "The row left a gap: " + repr((empty, with_row, gap())))
      return {"tab": order, "gap": [empty, with_row]}

   def refused_by_state():
      if job.app is None or not job.app.is_process_running():
         ready()
      add(job, "US-3791")
      states = state_box(job.startup)
      expect(states is not None, "No state list for US-3791")
      job.journal.perform("choose GA", lambda: states.choose("GA"))
      seen = {"with_ga": job.state("us-3791-ga")}
      expect(seen["with_ga"]["ok_enabled"], "OK is disabled for US-3791 in GA")
      add(job, "US-1880")
      seen["both"] = job.state("us-1880-refused")
      expect(len(seen["both"]["chosen"]) == 2, "Chosen: " + repr(seen["both"]["chosen"]))
      expect(not seen["both"]["ok_enabled"], "OK is enabled with a park in FL and the state GA")
      expect(names_all(seen["both"]["ocr"], ("US-1880 Honeymoon Island", "is in FL, not GA")),
         "The refusal does not name the park and the states: " + repr(seen["both"]["ocr"]))
      remove(job, "US-1880")
      seen["removed"] = job.state("us-1880-removed")
      expect(seen["removed"]["ok_enabled"] and state_box(job.startup).window_text() == "GA",
         "Removed, but OK or GA did not come back: " + repr(seen["removed"]))
      expect(not names_any(seen["removed"]["ocr"], ("not GA",)), "The refusal is still shown")
      return seen

   def not_in_the_list():
      add(job, "IS-2710")
      seen = job.state("is-2710-cautioned")
      yellow = pale(job.output / "is-2710-cautioned.png")
      expect(any(text.startswith("IS-2710") for text in seen["chosen"]), "IS-2710 was not added: " + repr(seen["chosen"]))
      expect(names_all(seen["ocr"], (NOT_LISTED,)), "No caution names IS-2710: " + repr(seen["ocr"]))
      expect(yellow > 1000, "The caution is not on pale yellow: " + repr(yellow))
      expect(seen["ok_enabled"], "OK is disabled by a park that is only not in the list")
      remove(job, "IS-2710")
      after = job.state("is-2710-removed")
      expect(not names_any(after["ocr"], ("not in the park list",)), "The caution stays: " + repr(after["ocr"]))
      job.journal.perform("Cancel", job.startup.child_window(title="Cancel", class_name="Button").click_input)
      job.app.wait_for_process_exit(timeout=20)
      return yellow

   def named(number):
      def action():
         before = logs_in(job.run)
         activator(job, TWO_PARKS, "named" + number)
         if number:
            question, buttons = ask(job.app, job.startup, job.journal)
            capture(question, job.output / "already-has-a-log.png")
            job.journal.perform("Create new log", buttons["Create new log"].click_input)
         else:
            job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
         job.take_main()
         name = new_log_name(job, before)
         expect(log_name(TWO_PARKS, number=number).match(name), "The log is named " + name)
         job.close()
         return name
      return action

   def hunter():
      before = logs_in(job.run)
      job.new_contest()
      choose_pota(job, job.app)
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      job.take_main()
      name = new_log_name(job, before)
      expect(log_name().match(name), "A hunter's log is named " + name)
      job.close()
      return name

   def stop():
      if job.app is not None and job.app.is_process_running():
         job.app.kill()
         job.app.wait_for_process_exit(timeout=20)

   def ended(name, action):
      """A step of its own process: a failed one's is stopped, so that the next
      one can start."""
      if not job.step(name, action):
         stop()

   ended("501-state-row", state_row)
   if job.step("502-state", refused_by_state):
      ended("516-not-in-the-list", not_in_the_list)
   else:
      stop()
   ended("503-name", named(""))
   ended("503-second-name", named("2"))
   ended("503-hunter", hunter)


def values_steps(job):
   window = {}

   def start():
      activator(job, TWO_PARKS, "start")
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      job.take_main()
      expect(any(row[0] == "MY PARK" and row[1] == TWO_PARKS for row in my_park(job)["rows"]), "The log's parks")

   def open_values():
      select_menu(job.main, ("Tools", "This Contest's Values"), job.journal)
      spec = job.app.window(title="This contest's values", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      window["form"] = job.app.window(handle=spec.handle)

   def cell(holding):
      """The cell editor of the Sends column's row that holds HOLDING. The grid
      paints its cells, so each row is opened and read through its editor."""
      form = window["form"]
      grids = [c for c in form.descendants(class_name="Window") if c.is_visible()
         and 700 < c.rectangle().width() < form.rectangle().width() - 20 and c.rectangle().height() > 100]
      if len(grids) != 1:
         raise RuntimeError("The values grid is not unique: " + repr([str(c.rectangle()) for c in grids]))
      area, seen = grids[0].rectangle(), []
      for y in range(area.top + 32, area.bottom - 6, 10):
         # The first column is 120 wide and only read; Sends is the next one.
         mouse.click(coords=(area.left + 150, y))
         type_keys("{F2}")
         time.sleep(0.15)
         for edit in plain_edits(form):
            seen.append(edit.window_text())
            if edit.window_text() == holding:
               return edit
      raise RuntimeError("No row of the grid holds " + repr(holding) + "; seen " + repr(sorted(set(seen))))

   def put(old, new, name):
      """NEW typed over OLD in the Park row; the window's text and picture after."""
      edit = cell(old)
      job.type_over(edit, new)
      job.journal.perform("end the edit", lambda: edit.type_keys("{ENTER}"))
      time.sleep(0.5)
      path = job.output / (name + ".png")
      capture(window["form"], path, focus=False)
      return ocr(path), pale(path)

   def cautioned():
      open_values()
      text, plain = put(TWO_PARKS, TWO_PARKS, "values-as-opened")
      expect(not names_any(text, ("not in the park list",)), "A caution with listed parks: " + repr(text))
      with_it = TWO_PARKS + ",IS-2710"
      text, yellow = put(TWO_PARKS, with_it, "values-is-2710")
      expect(names_all(text, (NOT_LISTED,)), "No caution names IS-2710: " + repr(text))
      expect(yellow > plain + 1000, "The caution is not on pale yellow: " + repr((plain, yellow)))
      said, closed = press_ok(job, window["form"])
      expect(closed and any("IS-2710" in box for box in said), "OK did not take it: " + repr(said))
      expect(any(row[0] == "MY PARK" and row[1] == with_it for row in my_park(job)["rows"]),
         "Stored: " + repr(my_park(job)["rows"]))
      open_values()
      path = job.output / "values-is-2710-opened-again.png"
      capture(window["form"], path)
      expect(names_all(ocr(path), (NOT_LISTED,)), "The caution is not shown on opening")
      return said

   def another_state():
      with_it = TWO_PARKS + ",IS-2710"
      text, _ = put(with_it, "US-1880", "values-us-1880")
      expect(names_all(text, ("US-1880 Honeymoon Island", "is in FL, not CA")), "The refusal reads " + repr(text))
      said, closed = press_ok(job, window["form"])
      expect(not closed and any("red" in box for box in said), "OK took a park in another state: " + repr(said))
      put("US-1880", "US-3432", "values-corrected")
      said, closed = press_ok(job, window["form"])
      expect(closed and any("US-3432" in box for box in said), "The corrected park was not taken: " + repr(said))
      stored = my_park(job)["rows"]
      expect(any(row[0] == "MY PARK" and row[1] == "US-3432" for row in stored), "Stored: " + repr(stored))
      return stored

   if job.step("start", start):
      if job.step("516-caution", cautioned):
         job.step("512-another-state", another_state)


# Spot, and what the exchange must hold after a double-click on it.
SPOTS = ((("W1AW", "7014.0", "NY4I", "US-3014 Garner State P"), "US-3014"),
   (("W1AW", "7017.0", "NY4I/4", "US-0663 US-1234"), "US-0663 US-1234"),
   (("W1AW", "7020.0", "NY4I/6", "CQ CQ NO PARK"), ""))


def spot_steps(job, cluster):
   screen = ClusterJob(job.root, job.run_name, job.output, job.journal, cluster)

   def start():
      job.new_contest()
      choose_pota(job, job.app)
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      job.take_main()
      screen.app, screen.main = job.app, job.main
      screen.connect()
      screen.push([spot for spot, _ in SPOTS])
      return job.main.window_text()

   def click(spot, wanted):
      def action():
         point, line = screen.console_point(" " + spot[2] + " ")
         job.journal.perform("double-click " + line, lambda: mouse.double_click(coords=point))
         time.sleep(1.0)
         call, exchange = [field.window_text() for field in entry_fields(job.main)]
         capture(job.main, job.output / ("spot-" + spot[2].replace("/", "-") + ".png"))
         expect(call == spot[2], "The call field holds " + repr(call))
         expect(exchange.strip() == wanted, "The exchange holds " + repr(exchange) + ", not " + repr(wanted))
         return [line, call, exchange]
      return action

   if job.step("start", start):
      for spot, wanted in SPOTS:
         job.step("spot " + spot[2], click(spot, wanted))


# In frequency order, as the band map shows them (bench_specialcalls.cells).
MAP_SPOTS = [("W1AW", "7014.0", "NY4I", "US-3014 Garner State P"), ("W1AW", "7017.0", "NY4I/4", "US-0663 POTA"),
   ("W1AW", "7020.0", "NY4I/6", "CQ CQ NO PARK")]


def map_steps(job, cluster):
   screen = ClusterJob(job.root, job.run_name, job.output, job.journal, cluster)
   bench_specialcalls.SPOTS = MAP_SPOTS

   def connected():
      screen.app, screen.main = job.app, job.main
      screen.connect()
      time.sleep(2.0)
      screen.push(MAP_SPOTS)

   def pota():
      job.new_contest()
      choose_pota(job, job.app)
      job.journal.perform("click OK", lambda: ok_button(job.startup).click_input())
      job.take_main()
      # What the log knows of two of the stations.
      log_without_cw(job.main, "NY4I/4", "599 US-0001", job.journal)
      log_without_cw(job.main, "NY4I/6", "599 US-0002", job.journal)
      connected()
      return job.main.window_text()

   def cq_ww():
      cluster.accepted.clear()
      job.start_another()
      title = job.create_log("CQ Worldwide DX Contest, CW", "W1AW", may_warn=True)
      connected()
      return title

   def click(index, enter=False):
      """What the entry fields hold after a double-click on the spot, and after the
      first Ctrl+Enter, which fills in what is known (with a park already in the
      exchange it would log the contact)."""
      spot = MAP_SPOTS[index]
      job.clear_entry()
      cells = screen.cells()
      job.journal.perform("double-click " + spot[2] + " on the band map", lambda: mouse.double_click(coords=cells[spot[2]]))
      time.sleep(1.2)
      call, exchange = entry_fields(job.main)
      seen = {"call": call.window_text(), "exchange": exchange.window_text().strip()}
      expect(seen["call"] == spot[2], "The call field holds " + repr(seen))
      if enter:
         call.set_focus()
         call.type_keys("^{ENTER}")
         time.sleep(0.8)
         seen["after_enter"] = exchange.window_text().strip()
      ImageGrab.grab().save(job.output / ("clicked-%s-%d.png" % (job.main.window_text().split()[3], index)))
      return seen

   def holds(index, park):
      def action():
         seen = click(index)
         expect(seen["exchange"] == park, "The exchange holds " + repr(seen))
         return seen
      return action

   def no_park():
      seen = click(2, enter=True)
      expect("US-0002" in seen["after_enter"], "The park the log knows is not filled in: " + repr(seen))
      return seen

   def nothing():
      seen = click(0, enter=True)
      expect("US-" not in seen["exchange"] + seen["after_enter"], "CQ WW took the park: " + repr(seen))
      return seen

   if job.step("pota", pota):
      job.step("park-of-the-spot", holds(0, "US-3014"))
      job.step("over-the-park-known", holds(1, "US-0663"))
      job.step("no-park-in-the-spot", no_park)
   if job.step("cq-ww", cq_ww):
      job.step("another-contest", nothing)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   if phase in ("bench-parkcheck-spot", "bench-parkcheck-map"):
      cluster = MockCluster(PORT)
      try:
         seed_cluster(job)
         return guarded(job, lambda: (spot_steps if phase == "bench-parkcheck-spot" else map_steps)(job, cluster))
      finally:
         cluster.close()
   shutil.copyfile(PARK_CSV, job.run / PARK_CSV.name)
   steps = setup_steps if phase == "bench-parkcheck-setup" else values_steps
   return guarded(job, lambda: steps(job))
