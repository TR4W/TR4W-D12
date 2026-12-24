"""What Save, Cancel and a refused value do in Preferences, in the real program.

   bench-save-apply      issue 529: nothing takes effect before Save (CW speed with
                         SO2R ticked, log level), Cancel puts everything back, and
                         another station profile keeps what was typed elsewhere.
   bench-save-refused    issue 532: a refused value on the Network, WSJT-X, band map
                         and Backup pages: one box, the window stays, the rest saved.
   bench-save-country    issue 533: a typed country, emptied, is the callsign's
                         again at once and after a restart.
   bench-save-zones-cwopen / -cqww
                         issue 530: both zones are the station's own, with a log of
                         an ITU-zone contest open and with one of a CQ-zone contest.
   bench-save-listeners  issues 487 and 528: the WSJT-X port and the N1MM log
                         listener bound, moved and stopped at Save.
   bench-save-star       issue 528: AUTO QSO NUMBER DECREMENT's star.
   bench-save-qtc        issue 487: QTC ENABLE and the log's QTC column.
   bench-save-alert      issue 528: ALERT COLOR on a disconnected radio's name.

No radio, keyer or outside program: the K4 of bench-save-alert is 127.0.0.1 with
nobody listening, and WSJT-X and JTDX are sockets this script opens itself.

NOT CHECKED HERE: when one value is refused, Save applies the accepted ones and
stays open, and a later Cancel does not take that Save back. That is known
behavior (issue 529); bench-save-refused relies on the first half of it.
"""

from contextlib import closing
import json
import re
import socket
import sqlite3
import subprocess
import time

from PIL import Image
from pywinauto.controls.win32_controls import EditWrapper
from pywinauto.timings import wait_until, TimeoutError

from bench_parks398 import expect
from bench_preferences import write_value
from contest_logs import logs_in
from input_checks import names_all, names_any, red_pixels
from input_ui import ocr
from preferences_audit import current_page, focus_info, select_page
from prefs_run import PrefsRun, guarded
from qso_entry import qso_grid
from save_checks import heartbeat, look_up, not_typed, refusal, starred
from search_box import search_boxes
from session import capture, select_menu

STATION = "NY4I"
# Hawaii in CTY.DAT: CQ zone 31, ITU zone 61.
ELSEWHERE = "KH6/W1AW"
RADIOS_PAGE = 26
SPEED_AT_START = "22"


def button(prefs, caption):
   found = [c for c in prefs.descendants(class_name="Button") if c.is_visible() and c.window_text() == caption]
   if len(found) != 1:
      raise RuntimeError(caption + " is not one button: " + str(len(found)))
   return found[0]


# -- issue 529 ---------------------------------------------------------------

def seed_apply(data):
   """The CW speed and two profiles with no radio, SO2R off in both."""
   data["settings"]["Cw"] = {"CodeSpeed": int(SPEED_AT_START)}
   data["profiles"] = [{"name": name, "radio1Id": "", "radio2Id": "", "radio1": "", "radio2": "",
      "cwOutput1": "NONE", "cwOutput2": "NONE", "twoRadioMode": False, "connectAtStartup": False}
      for name in ("BENCH A", "BENCH B")]
   data["general"]["activeProfile"] = "BENCH A"


def apply_steps(run):
   seen_log = "[Prefs] search -> "

   def start():
      title = run.open_log()
      shown = run.speed()
      if shown != SPEED_AT_START:
         raise RuntimeError("The seeded speed is not in force: " + shown)
      return {"title": title, "speed": shown}

   def so2r():
      select_page(run.prefs, run.log, RADIOS_PAGE)
      return button(run.prefs, "SO2R enabled")

   def type_speed_and_tick():
      run.open()
      expect(run.value("CODE SPEED") == SPEED_AT_START, "CODE SPEED opens with " + run.value("CODE SPEED"))
      run.type_in("CODE SPEED", "35")
      box = so2r()
      expect(not box.get_check_state(), "SO2R opens ticked")
      run.journal.perform("tick SO2R", box.click_input)
      expect(box.get_check_state() == 1, "SO2R did not take the tick")

   def nothing_before_save():
      before = run.data()
      type_speed_and_tick()
      shown = set()
      for _ in range(8):
         shown.add(run.speed())
         time.sleep(0.25)
      capture(run.prefs, run.output / "so2r-ticked.png")
      capture(run.main, run.output / "main-before-save.png")
      expect(shown == {SPEED_AT_START}, "The main window's speed before Save: " + repr(shown))
      run.expect_unchanged(before, "Before Save")
      asked = run.cancel()
      expect(len(asked) == 1 and "Save your changes" in asked[0], "Cancel asked: " + repr(asked))
      time.sleep(1.0)
      expect(run.speed() == SPEED_AT_START, "The speed after Cancel: " + run.speed())
      run.expect_unchanged(before, "After Cancel")
      run.open()
      speed, ticked = run.value("CODE SPEED"), so2r().get_check_state()
      expect(speed == SPEED_AT_START and not ticked, "Opened again: " + repr((speed, ticked)))
      expect(not run.cancel(), "Cancel asked with nothing changed")
      return {"asked": asked, "opened_again": [speed, ticked]}

   def with_save():
      type_speed_and_tick()
      expect(run.speed() == SPEED_AT_START, "The speed before Save: " + run.speed())
      run.save_prefs(close=True)
      wait_until(5, 0.1, lambda: run.speed() == "35")
      stored = run.stored("Cw", "CodeSpeed")
      profile = next(p for p in run.data()["profiles"] if p["name"] == "BENCH A")
      expect(str(stored) == "35" and profile["twoRadioMode"] is True, "Stored: " + repr((stored, profile)))
      capture(run.main, run.output / "main-after-save.png")
      return {"stored": stored}

   def lines():
      return run.log.read_text(encoding="utf-8", errors="replace").count(seen_log)

   def writes_debug():
      """Does a search still write its Debug line?"""
      before = lines()
      run.find("SERVER PORT")
      try:
         wait_until(2, 0.1, lambda: lines() > before)
         return True
      except TimeoutError:
         return False

   def choose_level(level):
      control, seen = run.find("Log level")
      expect(seen["kind"] == "combo", "Log level is not a list: " + repr(seen))
      write_value(control, seen, level, run.journal)

   def log_level():
      run.open()
      expect(writes_debug(), "DEBUG is not in force to begin with")
      choose_level("ERROR")
      expect(writes_debug(), "The level changed before Save")
      run.save_prefs()
      expect(not writes_debug(), "ERROR is not in force after Save")
      choose_level("DEBUG")
      expect(not writes_debug(), "The level changed back before Save")
      run.save_prefs()
      expect(writes_debug(), "DEBUG is not in force after Save")
      expect(not run.cancel(), "Cancel asked with everything saved")
      return look_up(run.data(), "logging", "level")

   def another_profile():
      run.open()
      typed = {"SERVER ADDRESS": "192.0.2.10", "CODE SPEED": "31"}
      for term, text in typed.items():
         run.type_in(term, text)
      ticked = so2r().get_check_state()
      profile = search_boxes(run.prefs)[0]
      expect(profile.window_text() == "BENCH A" and ticked == 1, "The page shows " + repr((profile.window_text(), ticked)))
      run.journal.perform("choose the other profile", lambda: profile.choose("BENCH B"))
      time.sleep(0.5)
      expect(not button(run.prefs, "SO2R enabled").get_check_state(), "The other profile's SO2R is not shown")
      capture(run.prefs, run.output / "other-profile.png")
      kept = {term: run.value(term) for term in typed}
      expect(kept == typed, "What was typed on other pages is now " + repr(kept))
      run.cancel()
      expect(run.speed() == "35", "The speed after that Cancel: " + run.speed())
      return kept

   if run.step("start", start):
      run.step("nothing-before-save", nothing_before_save)
      run.step("with-save", with_save)
      run.step("log-level", log_level)
      run.step("another-profile", another_profile)


# -- issue 532 -----------------------------------------------------------------

# Command, a value refused, a value taken, where it is stored, the page's tag.
REFUSED = (("SERVER PORT", "abc", "1077", ("Server", "Port"), "6"),
   ("WSJT-X BROADCAST PORT", "abc", "22371", ("Wsjtx", "BroadcastPort"), "16"),
   ("BAND MAP DECAY TIME", "abc", "47", ("BandMap", "DecayTime"), "20"),
   ("BACKUP LOG FREQUENCY", "often", "27", ("Log", "BackupFrequency"), "9"))


def refused_steps(run):
   def one(term, bad, good, path, page, speed):
      def action():
         run.open()
         box, opened = run.find(term)
         # A value never stored is the page's default, which that Save may write.
         before = {str(run.stored(*path)), opened["value"]} - {"None"}
         run.type_over(box, bad)
         run.type_in("CODE SPEED", speed)
         said = run.press("Save and close")
         expect(len(said) == 1 and refusal(term, bad) in said[0], "One box naming " + term + " was expected: " + repr(said))
         expect(said[0].count("does not accept") == 1, "More than one value named: " + repr(said))
         expect(run.is_open(), "Preferences closed over a refused value")
         expect(current_page(run.log)[0] == page and box.is_visible(), "The refused value's page is not shown")
         shown = EditWrapper(box.handle).window_text()
         expect(shown == bad, "The box now reads " + repr(shown))
         focused = focus_info(run.prefs).get("handle") == box.handle
         capture(run.prefs, run.output / ("refused-" + page + ".png"))
         expect(str(run.stored(*path)) in before | {"None"}, "Stored, not " + repr(before) + ": " + repr(run.stored(*path)))
         expect(str(run.stored("Cw", "CodeSpeed")) == speed and run.speed() == speed,
            "The other page's change is not saved: " + repr((run.stored("Cw", "CodeSpeed"), run.speed())))
         run.type_over(box, good)
         run.save_prefs(close=True)
         expect(str(run.stored(*path)) == good, "Corrected, but stored is " + repr(run.stored(*path)))
         return {"said": said, "focus_in_the_box": focused}
      return action

   if run.step("start", run.open_log):
      for index, (term, bad, good, path, page) in enumerate(REFUSED):
         run.step(term.lower().replace(" ", "-"), one(term, bad, good, path, page, str(24 + index)))


# -- issue 533 -----------------------------------------------------------------

def country_steps(run):
   def typed():
      run.open()
      first = run.value("MY COUNTRY")
      expect(first == "K" and not_typed(run.stored("My", "Country")),
         "At the start: " + repr((first, run.stored("My", "Country"))))
      box = run.type_in("MY COUNTRY", "DL")
      run.save_prefs()
      expect(box.window_text() == "DL" and run.stored("My", "Country") == "DL",
         "Saved: " + repr((box.window_text(), run.stored("My", "Country"))))
      run.type_over(box, "")
      run.save_prefs()
      shown = box.window_text()
      capture(run.prefs, run.output / "country-emptied.png")
      expect(shown == "K", "Emptied and saved, the box reads " + repr(shown))
      expect(not_typed(run.stored("My", "Country")), "Stored as typed: " + repr(run.stored("My", "Country")))
      expect(not run.cancel(), "Cancel asked with everything saved")
      return shown

   def restarted():
      run.close()
      run.open_log()
      run.open()
      shown = run.value("MY COUNTRY")
      expect(shown == "K", "After a restart the box reads " + repr(shown))
      # Another change saved must not make it the operator's either.
      run.type_in("CODE SPEED", "26")
      run.save_prefs(close=True)
      run.open()
      expect(run.value("MY COUNTRY") == "K", "After another Save the box reads " + run.value("MY COUNTRY"))
      expect(not_typed(run.stored("My", "Country")), "Stored as typed: " + repr(run.stored("My", "Country")))
      expect(not run.cancel(), "Cancel asked with nothing changed")
      return shown

   if run.step("start", run.open_log):
      if run.step("typed-saved-emptied-saved", typed):
         run.step("after-a-restart", restarted)


# -- issue 530 -----------------------------------------------------------------

ZONE_CONTESTS = {"cwopen": ("CWOps CW Open", ("TOM",)), "cqww": ("CQ Worldwide DX Contest, CW", ())}


def seed_station(data):
   data["settings"]["My"].update({"Call": STATION, "MainCallsign": STATION})


def zone_steps(run, slug):
   contest, values = ZONE_CONTESTS[slug]
   boxes = {}

   def zones():
      return [EditWrapper(boxes[term].handle).window_text() for term in ("MY ZONE", "MY ITU ZONE")]

   def expect_zones(wanted, when):
      time.sleep(0.4)
      expect(zones() == wanted, when + " the boxes read " + repr(zones()) + ", not " + repr(wanted))

   def none_stored(when):
      stored = [run.stored("My", "Zone"), run.stored("My", "ItuZone")]
      expect(all(not_typed(value) for value in stored), when + " a zone is stored as typed: " + repr(stored))

   def open_station():
      run.open()
      for term in ("MY CALL", "MY ZONE", "MY ITU ZONE"):
         boxes[term], _ = run.find(term)

   def as_opened():
      open_station()
      capture(run.prefs, run.output / "station-as-opened.png")
      expect(boxes["MY CALL"].window_text() == STATION, "The station is " + boxes["MY CALL"].window_text())
      expect_zones(["5", "8"], "As opened")
      none_stored("As opened")

   def another_callsign():
      run.type_over(boxes["MY CALL"], ELSEWHERE)
      expect_zones(["31", "61"], "With " + ELSEWHERE)
      capture(run.prefs, run.output / "station-elsewhere.png")
      run.type_over(boxes["MY CALL"], STATION)
      expect_zones(["5", "8"], "With " + STATION + " again")
      run.type_in("CODE SPEED", "27")
      run.save_prefs()
      expect_zones(["5", "8"], "After a Save of something else")
      none_stored("After that Save")

   def typed_zone(term, text, typed, key):
      # The log of a contest that sends the zone keeps its own until a restart.
      notice = "You changed: CQ zone." if slug == "cqww" and term == "MY ZONE" else None

      def action():
         boxes[term], _ = run.find(term)
         run.type_over(boxes[term], text)
         run.save_prefs(notice=notice)
         expect_zones(typed, term + " typed and saved:")
         expect(str(run.stored("My", key)) == text, "Stored " + key + ": " + repr(run.stored("My", key)))
         run.type_over(boxes["MY CALL"], ELSEWHERE)
         wanted = [text, "61"] if term == "MY ZONE" else ["31", text]
         expect_zones(wanted, "A typed zone under another callsign:")
         run.type_over(boxes["MY CALL"], STATION)
         run.type_over(boxes[term], "")
         run.journal.perform("leave the box", lambda: boxes[term].type_keys("{TAB}"))
         expect_zones(["5", "8"], term + " emptied and left:")
         # Back to the zone the log was set up with, so nothing is said.
         run.save_prefs(close=True)
         none_stored("Emptied and saved,")
         open_station()
         expect_zones(["5", "8"], "Opened again")
      return action

   def station_default():
      """Tools > This contest's values lists a zone only where the contest STATES
      one, and no contest's setup asks for it. So the closed log is given two
      statements (4 and 7); the Station default column must still say 5 and 8."""
      if run.is_open():
         run.cancel()
      run.close()
      database, = logs_in(run.run)
      with closing(sqlite3.connect(database)) as connection:
         for command, value in (("MY ZONE", "4"), ("MY ITU ZONE", "7")):
            changed = connection.execute("UPDATE config SET value = ?, source = 'contest' WHERE command = ?",
               (value, command)).rowcount
            if changed != 1:
               raise RuntimeError("The log has no row " + command)
         connection.commit()
      run.open_log()
      select_menu(run.main, ("Tools", "This Contest's Values"), run.journal)
      window = run.app.window(title="This contest's values", visible_only=True)
      window.wait("visible enabled", timeout=10)
      path = run.output / "contest-values.png"
      capture(window, path)
      text = ocr(path)
      run.journal.perform("Cancel", window.child_window(title="Cancel", class_name="Button").click_input)
      expect(names_all(text, ("CQ zone", "ITU zone")), "The zone rows were not read: " + repr(text))
      expect(names_all(text, ("5 (from MY CALL)", "8 (from MY CALL)")), "Station default reads: " + repr(text))
      return text

   if run.step("start", lambda: run.create_log(contest, STATION, values)):
      if run.step("as-opened", as_opened):
         run.step("another-callsign", another_callsign)
         if not run.is_open():
            open_station()
         run.step("typed-cq-zone", typed_zone("MY ZONE", "4", ["4", "8"], "Zone"))
         if not run.is_open():
            open_station()
         run.step("typed-itu-zone", typed_zone("MY ITU ZONE", "7", ["5", "7"], "ItuZone"))
      run.step("station-default-column", station_default)


# -- issues 487 and 528: sockets ---------------------------------------------------

UDP_PORTS = (23701, 23702, 23703)
N1MM_UDP, N1MM_TCP = 2333, 52001
# TEST-NET-1: never an address of this computer.
NOT_OURS = "192.0.2.1"


def sockets_of(pid):
   """{(protocol, address, port)} the process listens on, from Windows itself."""
   script = ("$ErrorActionPreference='SilentlyContinue'; $p=" + str(pid) + "; "
      "$u=@(Get-NetUDPEndpoint -OwningProcess $p | ForEach-Object {'UDP|'+$_.LocalAddress+'|'+$_.LocalPort}); "
      "$t=@(Get-NetTCPConnection -OwningProcess $p -State Listen | ForEach-Object {'TCP|'+$_.LocalAddress+'|'+$_.LocalPort}); "
      "ConvertTo-Json -Compress -InputObject @($u+$t)")
   process = subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script],
      capture_output=True, text=True, timeout=60, creationflags=subprocess.CREATE_NO_WINDOW)
   if process.returncode:
      raise RuntimeError("Could not list the sockets: " + process.stderr)
   rows = json.loads(process.stdout or "[]")
   return {(kind, address, int(port)) for kind, address, port in (row.split("|") for row in rows)}


def ports(pid, kind):
   return {port for protocol, _, port in sockets_of(pid) if protocol == kind}


def seed_listeners(data):
   data["settings"]["Wsjtx"] = {"Enabled": True, "BroadcastPort": UDP_PORTS[0], "MulticastGroup": "",
      "N1mmListenerEnabled": False, "N1mmListenAddress": "127.0.0.1"}


def listener_steps(run):
   colours = {}

   def box():
      """The main window's WSJT-X box; None while it is not shown."""
      found = [c for c in run.main.descendants() if c.is_visible() and re.fullmatch(r"WSJT-?X", c.window_text().strip())]
      if len(found) > 1:
         raise RuntimeError("More than one WSJT-X box")
      return found[0] if found else None

   def colour(name):
      """The commonest color of the box, from the screen."""
      control = box()
      expect(control is not None, "The WSJT-X box is not shown")
      rect = control.rectangle()
      path = run.output / ("box-colour-" + name + ".png")
      capture(run.main, path, region=(rect.left, rect.top, rect.right, rect.bottom))
      with Image.open(path) as image:
         return max(image.convert("RGB").getcolors(1 << 24))[1]

   def beat(port):
      with closing(socket.socket(socket.AF_INET, socket.SOCK_DGRAM)) as sender:
         sender.sendto(heartbeat(), ("127.0.0.1", port))
      time.sleep(1.0)

   def set_port(port):
      run.open()
      run.type_in("WSJT-X BROADCAST PORT", str(port))
      run.save_prefs(close=True)
      time.sleep(0.5)

   def start():
      run.open_log()
      time.sleep(1.0)
      expect(UDP_PORTS[0] in ports(run.app.process, "UDP"), "The seeded WSJT-X port is not open")
      colours["waiting"] = colour("waiting")
      beat(UDP_PORTS[0])
      colours["heard"] = colour("heard")
      expect(colours["waiting"] != colours["heard"], "A heartbeat did not change the box: " + repr(colours))
      red, green, blue = colours["heard"]
      expect(green > red and green > blue, "The box is not green after a heartbeat: " + repr(colours))
      return colours

   def moved():
      set_port(UDP_PORTS[1])
      open_now = ports(run.app.process, "UDP")
      expect(UDP_PORTS[1] in open_now and UDP_PORTS[0] not in open_now, "Open after the move: " + repr(open_now))
      expect(colour("moved") == colours["waiting"], "The box did not go back at Save")
      beat(UDP_PORTS[1])
      expect(colour("moved-heard") == colours["heard"], "A heartbeat on the new port is not heard")

   def off_and_on():
      run.open()
      run.tick("WSJT-X ENABLED", False)
      expect(UDP_PORTS[1] in ports(run.app.process, "UDP"), "The port closed before Save")
      run.save_prefs(close=True)
      time.sleep(0.5)
      expect(UDP_PORTS[1] not in ports(run.app.process, "UDP"), "The port is open with WSJT-X off")
      expect(box() is None, "The box is shown with WSJT-X off")
      capture(run.main, run.output / "wsjtx-off.png")
      run.open()
      run.tick("WSJT-X ENABLED", True)
      run.save_prefs(close=True)
      time.sleep(0.5)
      expect(UDP_PORTS[1] in ports(run.app.process, "UDP"), "The port is not open with WSJT-X on again")
      beat(UDP_PORTS[1])
      expect(colour("on-again") == colours["heard"], "On again, a heartbeat is not heard")

   def taken():
      with closing(socket.socket(socket.AF_INET, socket.SOCK_DGRAM)) as holder:
         holder.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
         holder.bind(("0.0.0.0", UDP_PORTS[2]))
         set_port(UDP_PORTS[2])
         said = run.wait_text(str(UDP_PORTS[2]))
         capture(run.main, run.output / "port-taken.png")
         open_now = ports(run.app.process, "UDP")
         expect(not open_now & set(UDP_PORTS), "A WSJT-X port is open: " + repr(open_now))
      set_port(UDP_PORTS[0])
      expect(UDP_PORTS[0] in ports(run.app.process, "UDP"), "A free port saved next is not open")
      return said

   def n1mm():
      """The N1MM sockets that are open, as {(protocol, address)}."""
      return {(kind, address) for kind, address, port in sockets_of(run.app.process) if port in (N1MM_UDP, N1MM_TCP)}

   def both(address):
      return {("UDP", address), ("TCP", address)}

   def n1mm_on():
      expect(not n1mm(), "The N1MM listener is open while off: " + repr(n1mm()))
      run.open()
      run.tick("ENABLE N1MM LOG LISTENER", True)
      expect(not n1mm(), "The N1MM listener opened before Save")
      run.save_prefs(close=True)
      time.sleep(0.5)
      expect(n1mm() == both("127.0.0.1"), "Open after Save: " + repr(n1mm()))
      # It reads: a datagram that is no envelope is refused in the log.
      refused = "[N1MM listener] UDP datagram"
      before = run.log.read_text(encoding="utf-8", errors="replace").count(refused)
      with closing(socket.socket(socket.AF_INET, socket.SOCK_DGRAM)) as sender:
         sender.sendto(b"not an envelope", ("127.0.0.1", N1MM_UDP))
      wait_until(5, 0.2, lambda: run.log.read_text(encoding="utf-8", errors="replace").count(refused) > before)

   def n1mm_kept():
      with closing(socket.create_connection(("127.0.0.1", N1MM_TCP), timeout=5)) as client:
         time.sleep(0.5)
         run.open()
         run.type_in("CODE SPEED", "28")
         run.save_prefs(close=True)
         client.settimeout(2)
         try:
            data = client.recv(1)
         except socket.timeout:
            return "still connected"
         raise AssertionError("Another Save dropped a connected sender: " + repr(data))

   def n1mm_address(address, wanted):
      def action():
         run.open()
         run.type_in("N1MM LISTEN ADDRESS", address)
         run.save_prefs(close=True)
         said = run.wait_text(address) if not wanted else None
         time.sleep(0.5)
         expect(n1mm() == wanted, "Open after " + address + ": " + repr(n1mm()))
         capture(run.main, run.output / ("n1mm-" + address + ".png"))
         return said
      return action

   def n1mm_off():
      run.open()
      run.type_in("N1MM LISTEN ADDRESS", "127.0.0.1")
      run.save_prefs()
      time.sleep(0.5)
      expect(n1mm() == both("127.0.0.1"), "Back on this computer: " + repr(n1mm()))
      run.tick("ENABLE N1MM LOG LISTENER", False)
      run.save_prefs(close=True)
      time.sleep(0.5)
      expect(not n1mm(), "Open after switching it off: " + repr(n1mm()))

   if run.step("wsjtx-heard", start):
      run.step("wsjtx-port-moved", moved)
      run.step("wsjtx-off-and-on", off_and_on)
      run.step("wsjtx-port-taken", taken)
      if run.step("n1mm-on", n1mm_on):
         run.step("n1mm-other-save-keeps-the-link", n1mm_kept)
         run.step("n1mm-moved", n1mm_address("127.0.0.2", both("127.0.0.2")))
         run.step("n1mm-not-our-address", n1mm_address(NOT_OURS, set()))
         run.step("n1mm-off", n1mm_off)


# -- issues 528 and 487: what the main window shows ---------------------------------

def star_steps(run):
   def star():
      before = run.texts()
      run.open()
      run.tick("AUTO QSO NUMBER DECREMENT", True)
      expect(not starred(before, run.texts()), "The star came before Save")
      run.save_prefs(close=True)
      time.sleep(0.5)
      after = run.texts()
      found = starred(before, after)
      capture(run.main, run.output / "star.png")
      expect(len(found) == 1, "Numbers that gained a star: " + repr([after[h] for h in found]))
      run.open()
      run.tick("AUTO QSO NUMBER DECREMENT", False)
      run.save_prefs(close=True)
      time.sleep(0.5)
      expect(run.texts().get(found[0]) == before[found[0]], "The star did not go: " + repr(run.texts().get(found[0])))
      return after[found[0]]

   if run.step("start", run.open_log):
      run.step("star", star)


def qtc_steps(run):
   def header(name):
      """The log grid's title row: its pixels, and what OCR reads there."""
      rect = qso_grid(run.main).rectangle()
      path = run.output / ("header-" + name + ".png")
      capture(run.main, path, region=(rect.left, rect.top, rect.right, rect.top + 24))
      with Image.open(path) as image:
         return image.convert("RGB").tobytes(), ocr(path)

   def column():
      shown, text = header("on")
      expect(names_any(text, ("QTC",)), "No QTC column in a WAE log: " + repr(text))
      run.open()
      run.tick("QTC ENABLE", False)
      run.save_prefs(close=True)
      time.sleep(0.8)
      gone, gone_text = header("off")
      expect(gone != shown and not names_any(gone_text, ("QTC",)), "The QTC column did not go: " + repr(gone_text))
      run.open()
      run.tick("QTC ENABLE", True)
      run.save_prefs(close=True)
      time.sleep(0.8)
      back, back_text = header("on-again")
      expect(back == shown, "The title row did not come back as it was: " + repr(back_text))
      return [text, gone_text, back_text]

   if run.step("start", lambda: run.create_log("WAE DX Contest, CW", STATION)):
      run.step("qtc-column", column)


def alert_steps(run):
   name = "K4-SIM"

   def ink(shot):
      """(red, blue) pixels of the radio's name; a disconnected one is written in
      ALERT COLOR."""
      found = [c for c in run.main.descendants() if c.is_visible() and name in c.window_text()]
      if len(found) != 1:
         raise RuntimeError("The radio's name is not shown once: " + repr([c.window_text() for c in found]))
      rect = found[0].rectangle()
      path = run.output / (shot + ".png")
      capture(run.main, path, region=(rect.left, rect.top, rect.right, rect.bottom))
      with Image.open(path) as image:
         red, green, blue = image.convert("RGB").split()
         return red_pixels(image), red_pixels(Image.merge("RGB", (blue, green, red)))

   def expect_ink(shot, blue):
      seen = ink(shot)
      expect((seen[1] >= 5 and seen[0] == 0) if blue else (seen[0] >= 5 and seen[1] == 0),
         shot + ": red and blue pixels are " + repr(seen))
      return seen

   def start():
      if [(radio["ipAddress"], radio["transport"]) for radio in run.data()["radios"]] != [("127.0.0.1", "NETWORK")]:
         raise RuntimeError("This case takes only the simulated K4 on 127.0.0.1")
      run.open_log()
      time.sleep(8.0)   # the first connection attempt has failed by then
      return expect_ink("alert-red", False)

   def change():
      run.open()
      control, seen = run.find("ALERT COLOR")
      write_value(control, seen, "BLUE", run.journal)
      expect_ink("alert-before-save", False)
      run.save_prefs(close=True)
      time.sleep(0.5)
      return [seen["value"], expect_ink("alert-blue", True)]

   def restart():
      run.close()
      run.open_log()
      time.sleep(8.0)
      return expect_ink("alert-blue-after-restart", True)

   if run.step("start", start):
      if run.step("change", change):
         run.step("restart", restart)


# Phase: what is put in tr4w.json first, and the steps.
PHASES = {
   "bench-save-apply": (seed_apply, apply_steps),
   "bench-save-refused": (None, refused_steps),
   "bench-save-country": (None, country_steps),
   "bench-save-zones-cwopen": (seed_station, lambda run: zone_steps(run, "cwopen")),
   "bench-save-zones-cqww": (seed_station, lambda run: zone_steps(run, "cqww")),
   "bench-save-listeners": (seed_listeners, listener_steps),
   "bench-save-star": (None, star_steps),
   "bench-save-qtc": (seed_station, qtc_steps),
   "bench-save-alert": (None, alert_steps),
}


def run(root, run_name, output, journal, phase):
   change, steps = PHASES[phase]
   job = PrefsRun(root, run_name, output, journal)
   if change is not None:
      job.seed(change)
   return guarded(job, lambda: steps(job))
