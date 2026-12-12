"""Backup multiplier slide captures (issue 12; NY4I club deck, 2026-12-11): a
CAPTURE job, not a regression case. It records what the screen showed and
asserts only what keeps a capture honest (the right window exists).

One phase, bench-backup-mult-slides, starting with no contest log:
   New Contest: ARRL Sweepstakes Contest, CW, station NY4I, A 85 CT; 40 m CW.
   Preferences open on BAND MAP WORKED MULT LIMIT, set to 2 (prefs-limit);
   BAND MAP WORKED MULT COLOR is on another page (prefs-color, Cancel).
   A MOCK DX CLUSTER on 127.0.0.1 (in this process, like k4_sim) feeds spots
   whose comments name sections (CLUSTER SPOT COMMENT MULTIPLIER on):
      K7ZZB  WY   the section the story is about (never logged: a dupe is no backup)
      W1ZZC  VT   a section never worked
      W4ZZD  --   no section in the comment: no multiplier can be named
   bandmap-red-m, mults-before             nothing logged
   log K7ZZA 5 A 81 WY (Ctrl+Enter, no CW)
   bandmap-orange-m, mults-backup          WY worked once, limit 2
   limit 1: limit1-default (+ limit1-mults), then back to 2
   log N7ZZE 7 B 92 WY
   bandmap-after-second, mults-after       WY worked twice
Every shot is its own try; a failure is recorded in result.json and the
next shot still runs. Nothing reaches a network, radio or keyer: no radio
and no keyer are configured, and the only cluster is 127.0.0.1.
"""

import json
import socket
import threading
import time
import traceback
from pathlib import Path

from session import capture, close_normally, launch
from qso_entry import log_without_cw
from bench_mcd_ok import edits, type_into, ok_button, contest_list, LB_SETTOPINDEX
from bench_year_sent import select_band_mode

STATION = "NY4I"
PREC, CHECK, SECTION = "A", "85", "CT"
BAND = "40"
PORT = 17373
CLUSTER_NAME = "MockCluster"
SPOTS = [
   # (spotter, frequency kHz, call, comment)
   ("W9ZZX", "7024.0", "K7ZZB", "CQ SS WY"),
   ("W9ZZX", "7031.0", "W1ZZC", "CQ SS VT"),
   ("W9ZZX", "7037.0", "W4ZZD", "CQ SS"),
]
FIRST_WY = ("K7ZZA", "5 A 81 WY")
SECOND_WY = ("N7ZZE", "7 B 92 WY")


def spot_line(spotter, frequency, call, comment):
   # The field widths of uTestDXClusterClient.SpotLine (the AK1A layout):
   # only 30 comment columns survive into the spot record.
   stamp = time.strftime("%H%MZ", time.gmtime())
   return ("DX de " + (spotter + "-#:").ljust(10) + " " + frequency.rjust(7) + "  " + call.ljust(12) + " "
      + comment.ljust(30) + " " + stamp)


class MockCluster:
   """One-client telnet cluster on 127.0.0.1. Spots are pushed on demand;
   what the client sends is drained on a thread and recorded."""

   def __init__(self, port):
      self.server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
      self.server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
      self.server.bind(("127.0.0.1", port))
      self.server.listen(1)
      self.client = None
      self.accepted = threading.Event()
      self.received = []
      self.sent = []
      self.closed = False
      threading.Thread(target=self._accept, daemon=True).start()

   def _accept(self):
      while not self.closed:
         try:
            client, _ = self.server.accept()
         except OSError:
            return
         self.client = client
         self.accepted.set()
         self._send("Welcome to the mock cluster\r\nlogin: ")
         threading.Thread(target=self._drain, args=(client,), daemon=True).start()

   def _drain(self, client):
      while not self.closed:
         try:
            data = client.recv(4096)
         except OSError:
            return
         if not data:
            return
         self.received.append(data.decode("latin-1"))

   def _send(self, text):
      if self.client is not None:
         self.client.sendall(text.encode("latin-1"))

   def push(self, spots):
      for spot in spots:
         line = spot_line(*spot)
         self.sent.append(line)
         self._send(line + "\r\n")
         time.sleep(0.2)

   def close(self):
      self.closed = True
      for sock in (self.client, self.server):
         try:
            if sock is not None:
               sock.close()
         except OSError:
            pass


def seed_settings(run):
   """Before launch: the one cluster is the mock, the comment section hint is
   on, the limit starts at 2, spots live 30 minutes, and remaining mults are
   highlighted (ERASE would drop a worked cell)."""
   path = run / "tr4w.json"
   data = json.loads(path.read_text(encoding="utf-8-sig"))
   if data.get("radios") or data.get("keyers"):
      raise RuntimeError("Slide job needs a fixture with no radio and no keyer")
   server = "127.0.0.1:" + str(PORT)
   data["clusters"] = [{"name": CLUSTER_NAME, "server": server, "loginCall": STATION, "connectCommand": ""}]
   data.setdefault("general", {})["activeCluster"] = CLUSTER_NAME
   settings = data.setdefault("settings", {})
   settings.setdefault("Cluster", {}).update({"ConnectionAtStartup": True, "SpotCommentMultiplier": True,
      "AutoSelfSpot": False})
   settings.setdefault("Telnet", {})["Server"] = server
   settings.setdefault("BandMap", {}).update({"WorkedMultLimit": 2, "WorkedMultColor": "ORANGE", "DecayTime": 30,
      "AllBands": False})
   settings.setdefault("RemainingMults", {})["DisplayMode"] = "HiLight"
   path.write_text(json.dumps(data, indent=2), encoding="utf-8")


def dialogs(app, main):
   return [w for w in app.windows() if w.is_visible() and w.class_name() == "#32770"]


def answer_questions(app, main, journal, facts, key):
   for window in dialogs(app, main):
      texts = " ".join(c.window_text() for c in window.descendants())
      facts.setdefault(key, []).append(texts)
      wanted = "No" if "MY GRID" in texts else "Yes"
      buttons = [c for c in window.descendants(class_name="Button") if c.window_text().replace("&", "") in (wanted, "OK")]
      if buttons:
         journal.perform("answer " + wanted + " to a question", buttons[0].click_input)
         time.sleep(1.0)


def create(app, output, journal, facts):
   startup = app.window(title_re=r".*Open configuration file or start a new contest")
   journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
   find, call, _ = edits(startup)
   type_into(find, "Sweepstakes", journal, "search box")
   type_into(call, STATION, journal, "call box")
   time.sleep(0.5)
   listing = contest_list(startup)
   texts = listing.item_texts()
   rows = [i for i, t in enumerate(texts) if "SWEEPSTAKES" in t.upper() and "CW" in t.upper()]
   facts["ss_rows"] = [texts[i] for i in rows]
   if len(rows) != 1:
      raise RuntimeError("Sweepstakes CW is not exactly one row: " + repr(texts))
   index = rows[0]
   listing.send_message(LB_SETTOPINDEX, index, 0)
   time.sleep(0.3)
   rect = listing.item_rect(index)
   journal.perform("click Sweepstakes CW", lambda: listing.click_input(coords=(rect.left + 20, (rect.top + rect.bottom) // 2)))
   time.sleep(1.0)
   fields = sorted([c for c in startup.descendants(class_name="Edit") if c.is_visible()
      and c.handle not in (find.handle, call.handle)], key=lambda c: c.rectangle().top)
   facts["ss_field_count"] = len(fields)
   for field, value, label in zip(fields, (PREC, CHECK, SECTION), ("precedence", "check", "section")):
      type_into(field, value, journal, label)
   time.sleep(0.5)
   capture(startup, output / "new-contest.png")
   journal.perform("press OK", lambda: ok_button(startup).click_input())
   time.sleep(2.0)
   answer_questions(app, None, journal, facts, "ok_questions")
   main = app.window(title_re=r"TR4W v.*", visible_only=True)
   journal.perform("wait for main window", lambda: main.wait("visible", timeout=30))
   main = app.window(handle=main.handle)
   time.sleep(2.0)
   answer_questions(app, main, journal, facts, "startup_questions")
   return main


def window_titled(app, title):
   found = [w for w in app.windows() if w.is_visible() and w.window_text() == title]
   return found[0] if len(found) == 1 else None


class Job:
   def __init__(self, app, main, output, journal, cluster, facts):
      self.app, self.main, self.output, self.journal, self.cluster, self.facts = app, main, output, journal, cluster, facts
      self.shots = {}
      self.domestic = None

   def save(self):
      self.facts["shots"] = self.shots
      self.facts["cluster_sent"] = self.cluster.sent
      self.facts["cluster_received"] = self.cluster.received
      (self.output / "result-facts.json").write_text(json.dumps(self.facts, indent=3, default=str), encoding="utf-8")

   def step(self, name, action):
      try:
         note = action()
         self.shots[name] = {"ok": True, "note": note}
      except Exception as error:
         self.shots[name] = {"ok": False, "error": repr(error), "trace": traceback.format_exc()}
         for window in dialogs(self.app, self.main):
            try:
               window.type_keys("{ESC}")
            except Exception:
               pass
      self.save()

   def bandmap(self):
      window = window_titled(self.app, "Bandmap")
      if window is None:
         self.journal.perform("open Band Map", lambda: self.main.menu_select("Windows->Band Map"))
         time.sleep(1.5)
         window = window_titled(self.app, "Bandmap")
      if window is None:
         raise RuntimeError("No Bandmap window")
      return window

   def shoot_bandmap(self, name):
      # Re-push every spot, so the flags are the log's present opinion and decay cannot empty the map.
      self.cluster.push(SPOTS)
      time.sleep(2.0)
      window = self.bandmap()
      window.move_window(x=700, y=60, width=420, height=320)
      time.sleep(1.0)
      capture(window, self.output / (name + ".png"))
      return [c.window_text() for c in window.descendants() if c.window_text().strip()]

   def domestic_window(self):
      if self.domestic is not None and self.domestic.is_visible():
         return self.domestic
      submenu = self.main.menu().get_menu_path("Windows->Mults")[-1].sub_menu()
      entries = [item.text() for item in submenu.items() if item.text() and item.text() != "-"]
      self.facts["mults_menu"] = entries
      wanted = [e for e in entries if "domestic" in e.lower() or "section" in e.lower()]
      if not wanted:
         raise RuntimeError("No domestic entry in Windows > Mults: " + repr(entries))
      entry = wanted[0]
      self.journal.perform("open Windows > Mults > " + entry, lambda: self.main.menu_select("Windows->Mults->" + entry))
      time.sleep(1.5)
      title = entry.split("\t")[0].replace("&", "")
      window = window_titled(self.app, title)
      if window is None:
         raise RuntimeError("No window titled " + title)
      # A first run's "before" shot kept the layout of the window's OLD size
      # (WY at the foot of column 5) while later shots reflowed (WY at the
      # top); resize twice so the first capture is laid out for its size.
      window.move_window(x=20, y=380, width=300, height=390)
      time.sleep(1.0)
      window.move_window(x=20, y=380, width=290, height=380)
      time.sleep(1.0)
      self.domestic = window
      return window

   def shoot_mults(self, name):
      window = self.domestic_window()
      time.sleep(1.0)
      capture(window, self.output / (name + ".png"))
      return "captured " + window.window_text()

   def preferences_limit(self, value, name=None):
      from bench_preferences import search_control, write_value
      self.journal.perform("open Preferences", lambda: self.main.type_keys("^j"))
      prefs = self.app.window(title="TR4W Preferences")
      prefs.wait("visible enabled", timeout=10)
      control, observation = search_control(prefs, "BAND MAP WORKED MULT LIMIT", self.output, self.journal)
      before = observation["value"]
      write_value(control, observation, value, self.journal)
      time.sleep(0.5)
      if name:
         capture(prefs, self.output / (name + ".png"))
      self.journal.perform("save and close", lambda: prefs.child_window(title="Save and close").click_input())
      prefs.wait_not("visible", timeout=10)
      time.sleep(1.0)
      return {"before": before, "after": value}

   def preferences_shot(self, term, name):
      """Open Preferences on TERM's row, capture, and leave with Cancel."""
      from bench_preferences import search_control
      self.journal.perform("open Preferences", lambda: self.main.type_keys("^j"))
      prefs = self.app.window(title="TR4W Preferences")
      prefs.wait("visible enabled", timeout=10)
      _control, observation = search_control(prefs, term, self.output, self.journal)
      time.sleep(0.5)
      capture(prefs, self.output / (name + ".png"))
      self.journal.perform("cancel Preferences", lambda: prefs.child_window(title="Cancel").click_input())
      prefs.wait_not("visible", timeout=10)
      time.sleep(1.0)
      return {"value": observation["value"]}

   def log(self, call, exchange):
      log_without_cw(self.main, call, exchange, self.journal)
      time.sleep(1.0)
      return call + " " + exchange


def connect_cluster(job):
   job.journal.perform("open DX Cluster", lambda: job.main.menu_select("Windows->DX Cluster"))
   if not job.cluster.accepted.wait(8):
      window = window_titled(job.app, "Telnet")
      buttons = [] if window is None else [c for c in window.descendants(class_name="Button")
         if c.window_text().replace("&", "") == "Connect"]
      if buttons:
         job.journal.perform("click Connect", buttons[0].click_input)
      if not job.cluster.accepted.wait(10):
         raise RuntimeError("TR4W did not connect to the mock cluster")
   time.sleep(2.0)
   # A first run lost the first spot pushed right after the login prompt (the
   # WY spot was missing from the first band map), so warm the link up once.
   job.cluster.push(SPOTS)
   time.sleep(2.0)
   window = window_titled(job.app, "Telnet")
   if window is not None:
      job.facts["telnet_window"] = window.window_text()
   return "connected"


def run(root, run_name, output, journal, phase):
   root = Path(root)
   run = root / "runs" / run_name
   facts = {"phase": phase, "station": STATION, "exchange": [PREC, CHECK, SECTION], "spots": SPOTS}
   seed_settings(run)
   cluster = MockCluster(PORT)
   app = None
   main = None
   failures = []
   files = {}
   try:
      app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
      (run / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
      main = create(app, output, journal, facts)
      facts["title"] = main.window_text()
      facts["band_mode"] = select_band_mode(main, BAND, "CW", journal)
      job = Job(app, main, output, journal, cluster, facts)
      job.step("prefs-limit", lambda: job.preferences_limit("2", "prefs-limit"))
      job.step("prefs-color", lambda: job.preferences_shot("BAND MAP WORKED MULT COLOR", "prefs-color"))
      job.step("cluster", lambda: connect_cluster(job))
      job.step("bandmap-red-m", lambda: job.shoot_bandmap("bandmap-red-m"))
      job.step("mults-before", lambda: job.shoot_mults("mults-before"))
      job.step("qso-1", lambda: job.log(*FIRST_WY))
      job.step("bandmap-orange-m", lambda: job.shoot_bandmap("bandmap-orange-m"))
      job.step("mults-backup", lambda: job.shoot_mults("mults-backup"))
      job.step("limit-1", lambda: job.preferences_limit("1"))
      job.step("limit1-default", lambda: job.shoot_bandmap("limit1-default"))
      job.step("limit1-mults", lambda: job.shoot_mults("limit1-mults"))
      job.step("limit-2", lambda: job.preferences_limit("2"))
      job.step("qso-2", lambda: job.log(*SECOND_WY))
      job.step("bandmap-after-second", lambda: job.shoot_bandmap("bandmap-after-second"))
      job.step("mults-after", lambda: job.shoot_mults("mults-after"))
      job.step("main-end", lambda: capture(main, output / "main-end.png"))
      failures = [name + ": " + shot["error"] for name, shot in job.shots.items() if not shot["ok"]]
      files = {name + ".png": INTENT.get(name, "") for name, shot in job.shots.items()
         if shot["ok"] and (output / (name + ".png")).exists()}
      if (output / "new-contest.png").exists():
         files["new-contest.png"] = INTENT["new-contest"]
   finally:
      try:
         if app is not None and main is not None and app.is_process_running():
            close_normally(app, main, journal)
      finally:
         cluster.close()
   return {"passed": not failures, "failures": failures, "pid": None if app is None else app.process,
      "files": files, "note": "Capture job; intent per file in 'files' (review each image); facts in result-facts.json"}


# What each capture is MEANT to show; whether it does is decided by looking.
INTENT = {
   "new-contest": "New Contest: ARRL Sweepstakes CW, NY4I, A 85 CT",
   "prefs-limit": "Preferences > Band Map > Window and tuning, BAND MAP WORKED MULT LIMIT = 2",
   "prefs-color": "Preferences row for BAND MAP WORKED MULT COLOR (ORANGE)",
   "bandmap-red-m": "nothing logged: WY and VT spots red M, the no-section spot plain",
   "mults-before": "Domestic remaining mults: WY needed",
   "bandmap-orange-m": "WY worked once, limit 2: WY spot orange M, VT red M, plain spot",
   "mults-backup": "Domestic: WY flat orange (backup wanted)",
   "limit1-default": "same state, limit 1: WY spot has no M",
   "limit1-mults": "Domestic, limit 1: WY worked (black)",
   "bandmap-after-second": "WY worked twice, limit 2: WY spot has no M",
   "mults-after": "Domestic: WY black with count 2",
   "main-end": "main window at the end",
}
