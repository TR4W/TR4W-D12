"""Issue 542: the other ways a multi-op station synchronizes, and two TR4Ws at once.

The server, the small volume and the checks are bench_catchup_disk.py's.

   bench-multiop-auto     SERVER AUTO SYNCHRONIZE LOG ON CONNECT is on: nobody is asked.
   bench-multiop-window   Net > Synchronize with the server, on a link that stays up.
   bench-multiop-two      Two real TR4Ws on one real tr4wserver, both synchronizing by
      themselves. The single-instance lock is named after the program's folder
      (uProgramMain.SingleInstanceMutexName), so station C is a second copy of it.
      Only station B is on the small volume.

   bench-multiop-peer     Issue 340: this station's log stops being saved, and is saved
      again, twice; then the OTHER station's. The server and that station (a real TR4W as
      station L) are on another machine, linux_peer.py there, and the workstation carries
      port 1261 to it, so this case needs both running (see linux_peer.py).

Where netprobe is the other station (auto, window) it logs through CatchUp.server_logs.
"""

import re
import shutil
import socket
import time

from PIL import ImageGrab
from pywinauto.controls.win32_controls import ListBoxWrapper

import full_disk_volume as volume
from bench_catchup_disk import CatchUp, FEW, PORT, run as run_case
from bench_full_disk import FULL_CALLS, REFUSED, expect, said
from session import select_menu


def guid(row):
   return row["guid"].replace("-", "").strip("{}").lower()


class Automatic(CatchUp):
   AUTO = True

   def steps(self):
      before = self.settled_rows()
      guids = self.server_logs(FEW)
      self.refill("backup-cannot-fit")
      event = self.link("Connect", "full-connect")
      self.check("full-backup-refusal-said", lambda: self.told(event, before, "backup", asked=False))
      self.check("full-backup-log-unchanged", lambda: self.unchanged(before))
      self.check("full-backup-left-nothing", self.no_partial_backup)
      self.facts["disk"]["freed"] = volume.empty()
      again = self.link("Reconnect", "freed-reconnect")
      self.check("freed-catch-up-completes", lambda: self.completed(again, before, guids))
      self.check("freed-nobody-asked", lambda: expect(not again["windows"], said(again)))


class InWindow(CatchUp):
   def synchronize(self, name):
      """Get server log, then Add N missing; what the Add brought, with tr4w.log's lines."""
      select_menu(self.main, ("Net->", "synchroniz"), self.journal)
      window = self.app.window(title="Synchronize with the server", visible_only=True)
      window.wait("visible enabled", timeout=10)
      window = self.app.window(handle=window.handle)

      def button(start):
         found, = [b for b in window.descendants(class_name="Button") if b.window_text().replace("&", "").startswith(start)]
         return found
      self.act(name + "-get", button("Get server log").click_input, wait=4)
      add = button("Add")
      self.facts[name + "-window"] = {"shot": self.shot(name + "-window", window.handle),
         "buttons": [(b.window_text(), b.is_enabled()) for b in window.descendants(class_name="Button")]}
      expect(add.is_enabled() and add.window_text() == "Add %d missing QSO(s)" % FEW,
         "The Add button: %r, enabled %s" % (add.window_text(), add.is_enabled()))
      return self.with_log(self.act(name + "-add", add.click_input, wait=6))

   def steps(self):
      before = self.settled_rows()
      guids = self.server_logs(FEW)
      asked = self.link("Connect", "declined-connect", answers=("No",))
      self.check("declined-was-asked", lambda: expect("does not have" in said(asked), "Nobody was asked: " + said(asked)))
      self.check("declined-log-unchanged", lambda: self.unchanged(before))
      self.refill("backup-cannot-fit")
      event = self.synchronize("full")
      self.check("full-backup-refusal-said", lambda: self.told(event, before, "backup", asked=False))
      self.check("full-backup-log-unchanged", lambda: self.unchanged(before))
      self.check("full-backup-left-nothing", self.no_partial_backup)
      self.facts["disk"]["freed"] = volume.empty()
      again = self.synchronize("freed")
      self.check("freed-catch-up-completes", lambda: self.completed(again, before, guids))


class StationC(CatchUp):
   COMPUTER, AUTO, ON_VOLUME = "C", True, False


class TwoStations(CatchUp):
   AUTO = True

   def __init__(self, root, run_name, output, journal):
      super().__init__(root, run_name, output, journal)
      second = self.run / "second"
      shutil.copytree(root / "app", second / "app")
      shutil.copytree(self.run, second / "runs" / "station-c", ignore=shutil.ignore_patterns("second", "server"))
      (output / "station-c").mkdir()
      self.other = StationC(second, "station-c", output / "station-c", journal)

   def start(self):
      super().start()
      self.other.start()

   def finish(self):
      super().finish()
      self.other.finish()
      self.facts["checks"].update({"station-c-" + name: row for name, row in self.other.facts["checks"].items()})

   def stop(self):
      self.other.stop()
      super().stop()
      for path in self.other.run.glob("tr4w*.log"):
         shutil.copy2(path, self.other.output)

   def log(self, station, *contacts):
      """STATION logs each (call, exchange); the guids."""
      known = {guid(row) for row in station.rows()}
      for call, exchange in contacts:
         station.logs_a_contact(call, exchange)
      return [guid(row) for row in station.rows() if guid(row) not in known]

   def reaches(self, sender, receiver, contact):
      """A contact goes over the live link: there within 20 s, the older rows as they were."""
      before = receiver.rows()
      guids = self.log(sender, contact)
      return self.arrived(receiver, before, guids)

   def arrived(self, receiver, before, guids):
      deadline = time.monotonic() + 20
      while not set(guids) <= {guid(row) for row in receiver.rows()} and time.monotonic() < deadline:
         time.sleep(0.5)
      return receiver.completed({"windows": [], "status": []}, before, guids)

   def shown(self, station):
      """The rows in the main window's log, which the LCL draws: the count it logs when it takes one."""
      text = (station.run / "tr4w.log").read_text(encoding="utf-8", errors="replace")
      counts = re.findall(r"\[EditableLog\] refresh: log has (\d+) record", text)
      if not counts:
         raise RuntimeError("tr4w.log has no [EditableLog] line")
      expect(int(counts[-1]) == len(station.rows()), "The window shows %s rows, the log has %d; see %s" % (
         counts[-1], len(station.rows()), station.shot("peer-contact-window")))
      return counts[-1]

   def same_logs(self):
      """Every column that crosses the wire, of every row, is the same in both logs.
      On the wire NULL and '' are one value (TR4WSERVER_SQLITE_DESIGN.md 13.6, 8)."""
      logs, nuls = [], {}
      for station in (self, self.other):
         log = {}
         for row in station.rows():
            # The program leaves NUL bytes out of what it sends, and says so in tr4w.log.
            nuls.update({station.COMPUTER + " " + name: row["callsign"] for name in self.codec.names if "\0" in str(row[name])})
            log[guid(row)] = {name: "" if row[name] is None else str(row[name]).replace("\0", "") for name in self.codec.names}
         logs.append(log)
      ours, theirs = logs
      expect(ours.keys() == theirs.keys(), "Only in B: %r; only in C: %r" % (
         [ours[key]["callsign"] for key in ours.keys() - theirs.keys()], [theirs[key]["callsign"] for key in theirs.keys() - ours.keys()]))
      differ = {row["callsign"]: {name: (row[name], theirs[key][name]) for name in row if row[name] != theirs[key][name]}
         for key, row in ours.items() if row != theirs[key]}
      expect(not differ, "B and C differ: %r" % differ)
      return {"rows": len(ours), "columns": len(self.codec.names), "NUL bytes at": nuls}

   def steps(self):
      b, c = self, self.other
      b.link("Connect", "b-connect")
      c.link("Connect", "c-connect")
      self.check("same-at-the-start", self.same_logs)
      self.check("b-to-c", lambda: self.reaches(b, c, ("K3LR", "5 TIM")))
      self.check("c-to-b", lambda: self.reaches(c, b, ("N5DX", "6 KEVIN")))
      self.check("same-after-live-contacts", self.same_logs)

      # C is away while B logs three; C logs one of its own meanwhile.
      c.link("Disconnect", "c-disconnect", wait=2)
      theirs = self.log(b, ("W3LPL", "7 FRANK"), ("K5ZD", "8 RANDY"), ("N2IC", "9 STEVE"))
      own = self.log(c, ("K9CT", "10 CRAIG"))
      before_c, before_b = c.rows(), b.rows()
      self.check("away-nothing-crossed", lambda: expect(
         not set(theirs) & {guid(r) for r in before_c} and not set(own) & {guid(r) for r in before_b}, "It arrived without a link"))
      back = c.link("Connect", "c-back")
      self.check("c-catches-up", lambda: c.completed(back, before_c, theirs))
      self.check("c-was-not-asked", lambda: expect(not back["windows"], said(back)))
      self.check("b-gets-what-c-logged-away", lambda: self.arrived(b, before_b, own))
      self.check("b-shows-what-c-logged-away", lambda: self.shown(b))
      self.check("same-after-catch-up", self.same_logs)

      # B comes back with a full disk; C goes on.
      b.link("Disconnect", "b-disconnect", wait=2)
      missed = self.log(c, ("W0AIH", "11 PAUL"), ("N6TV", "12 BOB"))
      before_b = b.rows()
      self.refill("backup-cannot-fit")
      event = b.link("Connect", "b-full-connect")
      self.check("b-refusal-said", lambda: self.told(event, before_b, "backup", asked=False))
      self.check("b-log-unchanged", lambda: self.unchanged(before_b))
      self.check("b-left-nothing", self.no_partial_backup)
      before_c = c.rows()
      live = []
      full = self.with_log(self.act("c-logs-while-b-is-full", lambda: live.extend(self.log(c, ("K1TTT", "13 DAVE"))), wait=5, answers=("OK",)))
      self.check("c-keeps-logging", lambda: c.completed({"windows": [], "status": []}, before_c, live))
      # B may have room for one row in its journal: that row and no other.
      now = b.rows()
      taken = [key for key in live if key in {guid(row) for row in now}]
      self.facts["b took the live contact while full"] = bool(taken)
      if not taken:
         # The server sent it once. The box of a full disk must not make TR4W read it again.
         refused = [line for line in full["log"] if "did NOT commit" in line and "K1TTT" in line]
         self.check("b-refuses-it-once", lambda: expect(len(refused) == 1, "Handled %d times: %r" % (len(refused), refused)))
         self.check("b-was-told", lambda: expect("could NOT be saved to this log" in said(full), said(full)))
      self.check("b-older-rows-unchanged", lambda: b.completed({"windows": [], "status": []}, before_b, taken))
      self.facts["disk"]["freed"] = volume.empty()
      again = b.link("Reconnect", "b-freed-reconnect")
      self.check("b-catches-up-with-space", lambda: b.completed(again, now, [key for key in missed + live if key not in taken]))
      self.check("same-at-the-end", self.same_logs)
      self.check("b-logs-again", lambda: self.reaches(b, c, ("K8AZ", "14 TOM")))


class PeerTold(CatchUp):
   AUTO = True

   def start_server(self):
      """It runs on the other machine; here it only has to answer."""
      socket.create_connection(("127.0.0.1", PORT), timeout=10).close()

   def refuse(self, calls, name):
      """Contacts on a full disk until one is refused."""
      for call in calls:
         self.serial += 1
         self.refill("%s-%s" % (name, call))
         self.type_qso(call, "%d SAM" % (10 + self.serial))
         event = self.press_enter("%s-%s" % (name, call))
         if event["entry"][0]:
            expect(REFUSED.search(said(event)), "Kept, and nobody was told why: " + said(event))
            return said(event)
      raise RuntimeError("No contact was refused")

   def logged_after_all(self, name):
      self.facts["disk"][name] = volume.empty()
      event = self.press_enter(name, "{ENTER}")
      expect(event["entry"][0] == "", "Not logged after the space was freed: " + said(event))
      return said(event)

   def heard(self, words, seconds):
      """A line from station L holding WORDS in the Intercom window, which opens by itself."""
      deadline = time.monotonic() + seconds
      while time.monotonic() < deadline:
         for window in self.app.windows(title_re="Intercom.*", visible_only=True):
            for box in window.descendants(class_name="LCLListBox"):
               found = [line for line in ListBoxWrapper(box.handle).item_texts() if words in line and " L :" in line]
               if found:
                  self.shot("heard-" + words.split()[0], window.handle)
                  ImageGrab.grab().save(self.output / ("desktop-%s.png" % words.split()[0]))
                  return found[-1]
         time.sleep(0.5)
      raise AssertionError("No line from station L with %r in %d s; windows: %r" % (
         words, seconds, [w.window_text() for w in self.app.windows(visible_only=True)]))

   def steps(self):
      self.link("Connect", "connect")
      calls = iter(FULL_CALLS)
      for turn in ("first", "second"):
         self.check(turn + "-refused", lambda: self.refuse(calls, turn + "-full"))
         time.sleep(6)
         self.check(turn + "-saved-again", lambda: self.logged_after_all(turn + "-freed"))
         time.sleep(6)
      self.check("told-l-is-not-saving", lambda: self.heard("NOT being saved", 120))
      self.check("told-l-is-saving-again", lambda: self.heard("saved again", 60))


KINDS = {"bench-multiop-auto": Automatic, "bench-multiop-window": InWindow, "bench-multiop-two": TwoStations,
   "bench-multiop-peer": PeerTold}


def run(root, run_name, output, journal, phase):
   return run_case(root, run_name, output, journal, phase, KINDS[phase])
