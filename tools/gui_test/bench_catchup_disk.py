"""Issue 542: a multi-op station catches up from the server while its disk is full.

The contest log and its backup folder are on the 96 MB test volume (full_disk_volume.py),
reached through two folder junctions, so tr4w.log and tr4w.json stay on C: and a line
missing from tr4w.log means something. The server is the real tr4wserver.exe, on
127.0.0.1; the second station is tools/netprobe, which logs the QSOs while TR4W is
disconnected.

   1. No byte free: the backup before the catch-up cannot be made. The operator is told
      why, and every column of every row of the log is as it was.
   2. The space is back: the same catch-up is started again and completes.
   3. Room for the backup but not for the QSOs: all of them or none.
   4. The space is back: again; then a contact is logged, and again after it.

Each check is PASS, FAIL or NOT TESTED, as in bench_full_disk.py, whose Case this is.
"""

import _winapi
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import time

import full_disk_volume as volume
from bench_full_disk import CAUSE, FORBIDDEN, Case, expect, said
from fixture_data import contacts
from input_ui import ocr
from qso_entry import log_without_cw
from session import close_normally, launch, menu_paths

PORT = 1261
CONTEST = "CWOPEN"
FEW = 40
# Together about 6 MB, sent by step 3 with less than that free.
MANY, NOTE = 300, "N" * 20000
# Columns that say what a row still owes the server; a link that comes up changes them.
OWED = {"sent_to_server", "server_dirty"}


class CatchUp(Case):
   COMPUTER, AUTO, ON_VOLUME = "B", False, True

   def __init__(self, root, run_name, output, journal):
      super().__init__(root, run_name, output, journal)
      self.run = root / "runs" / run_name
      self.folders = [(self.run / name, self.volume_root / name) for name in ("databases", "backup")] if self.ON_VOLUME else []
      self.server = None
      self.serial = 0
      self.log_offset = 0

   # ------------------------------------------------------------ the other side

   def start_server(self):
      folder = self.run / "server"
      sys.path.insert(0, str(folder))
      import netprobe
      self.net, self.codec = netprobe, netprobe.load_codec(str(folder / "columns.json"))
      (folder / "TR4WSERVER.INI").write_text("[TR4WSERVER]\nPORT=%d\nBIND ADDRESS=127.0.0.1\n" % PORT, encoding="ascii")
      self.server = subprocess.Popen([str(folder / "tr4wserver.exe")], cwd=folder)
      deadline = time.monotonic() + 20
      while True:
         try:
            socket.create_connection(("127.0.0.1", PORT), timeout=1).close()
            return
         except OSError:
            if self.server.poll() is not None or time.monotonic() > deadline:
               raise RuntimeError("tr4wserver does not listen; exit code " + repr(self.server.poll()))
            time.sleep(0.3)

   def server_logs(self, count, notes=""):
      """Station A logs COUNT QSOs on the server; their guids, stored there."""
      station = self.net.Probe("A", "127.0.0.1", PORT, "TR4WSERVER", 1, 5, CONTEST)
      guids = []
      try:
         station.claim_id()
         station.settle(1)
         for _ in range(count):
            self.serial += 1
            values = dict(guid="%032x" % (0x542000000 + self.serial), callsign="K1A" + chr(65 + self.serial // 26 % 26)
               + chr(65 + self.serial % 26), qso_at=str(int(time.time()) - 4000 + self.serial), band="20m", mode="CW",
               submode="CW", computer_id="A", serial_sent=str(self.serial), serial_received=str(self.serial),
               rcvd_name="BOB", freq_tx_hz="14025000", exchange_received="%d BOB" % self.serial, notes=notes)
            row = self.codec.default_values()
            for name, value in values.items():
               row[self.codec.index(name)] = value
            station.send(self.net.build_wire_row(self.codec, self.net.NET_WIRE_QSO_ID, 1, row))
            guids.append(values["guid"])
         stored = station.count(self.net.NET_WIRE_REPLY_ID, count, 90)
         if stored != count:
            raise RuntimeError("The server answered %d of %d QSOs: %s" % (stored, count, station.why_dead()))
      finally:
         station.close()
      return guids

   # -------------------------------------------------------------------- TR4W

   def start(self):
      if self.ON_VOLUME:
         volume.volume_guard()
      seed, = self.run.glob("CWOPEN*.db")
      for link, target in self.folders:
         target.mkdir()
         _winapi.CreateJunction(str(target), str(link))
      (self.run / "databases").mkdir(exist_ok=True)
      self.database = self.run / "databases" / seed.name
      # Copied by SQLite's rules: prepare_fixture made it closed, with no -wal.
      self.database.write_bytes(seed.read_bytes())
      seed.unlink()
      path = self.run / "tr4w.json"
      data = json.loads(path.read_text(encoding="utf-8-sig"))
      data["settings"].update({"Server": {"Address": "127.0.0.1", "Port": PORT,
         "AutoSynchronizeLogOnConnect": self.AUTO}, "Computer": {"Id": self.COMPUTER},
         "Country": {"UpdateCheckOnStartup": False}, "Cw": {"Enable": False}})
      path.write_text(json.dumps(data, indent=3), encoding="utf-8")
      self.app = launch(self.root, self.run_name, self.database.name)
      self.main = self.app.window(title_re=r"TR4W v.*CWOPEN.*")
      self.main.wait("visible enabled", timeout=30)
      self.main = self.app.window(handle=self.main.handle)
      time.sleep(1.5)

   def link(self, command, name, wait=6, answers=("Yes", "OK")):
      """Net > COMMAND, every question answered with ANSWERS; the event, with tr4w.log's lines."""
      path, = [row["path"] for row in menu_paths(self.main) if row["text"].replace("&", "").split("\t")[0] == command]
      event = self.act(name, lambda: self.main.menu_select(path), wait=wait, answers=answers)
      return self.with_log(event)

   def with_log(self, event):
      with (self.run / "tr4w.log").open("rb") as stream:
         stream.seek(self.log_offset)
         lines = stream.read().decode("utf-8", errors="replace").splitlines()
         self.log_offset = stream.tell()
      event["log"] = [line[:600] for line in lines if re.search(r"catch-up|restock|\[LogStore\]|\[LogBackup\]| error | fatal |CRASH", line)]
      self.save()
      return event

   def rows(self):
      return contacts(self.database)

   def settled_rows(self):
      """The log's own QSOs go to the server first, so that nothing but the
      catch-up can change a row later."""
      self.link("Connect", "first-connect")
      self.link("Disconnect", "first-disconnect", wait=2)
      return self.rows()

   def told(self, event, before, words, asked=True):
      self.facts[words + "-rows"] = {"before": len(before), "after": len(self.rows())}
      text = said(event)
      question = "does not have" in text or "this log lacks" in text
      expect(question == asked, ("Nobody was asked: " if asked else "A question: ") + text)
      expect("Nothing was added to the log" in text, "The operator was not told that nothing was added: " + text)
      expect(CAUSE.search(text), "No cause given: " + text)
      expect(words in text, "It does not say " + repr(words) + ": " + text)
      expect(not FORBIDDEN.search(text), "The raw exception box: " + text)
      expect("VACUUM" not in text, "Database text: " + text)
      if words == "backup":
         text += " || on screen: " + self.backup_words(event)
      return text

   def backup_words(self, event):
      """The refused backup's notice, as the control holds it and as it is on screen."""
      notice, = [w for w in event["windows"] if "Nothing was added" in w["text"]]
      expect(re.search(r"Backup to .+ FAILED: the disk is full\.", notice["text"]), "Not in plain words: " + notice["text"])
      seen = ocr(self.output / notice["shot"])
      expect(re.search("disk is full", seen, re.I) and "VACUUM" not in seen.upper(), "On screen: " + seen)
      return seen

   def unchanged(self, before):
      """Every column of every row, by the program's own database, read only."""
      after = self.rows()
      changed = {row["_rowid"]: {key: (row[key], now.get(key)) for key in row if row[key] != now.get(key)}
         for row, now in zip(before, after) if row != now}
      expect(len(before) == len(after) and not changed, "%d rows, then %d; changed: %r" % (len(before), len(after), changed))
      return "%d rows, %d columns, equal" % (len(after), len(after[0]))

   def no_partial_backup(self):
      left = [path.name for path in self.folders[1][1].iterdir() if path.is_file() and path.suffix != ".db"]
      expect(not left, "Left in the backup folder: " + repr(left))
      return sorted(path.name for path in self.folders[1][1].iterdir())

   def completed(self, event, before, guids):
      after = self.rows()
      held = {row["guid"].replace("-", "").strip("{}").lower() for row in after}
      missing = [guid for guid in guids if guid not in held]
      expect(not missing and len(after) == len(before) + len(guids),
         "%d rows, then %d; %d of the server's %d are missing. It said: %s" % (len(before), len(after), len(missing), len(guids), said(event)))
      old = {row["_rowid"]: row for row in after}
      changed = {row["_rowid"]: [key for key in row if row[key] != old[row["_rowid"]][key]] for row in before}
      changed = {k: v for k, v in changed.items() if v}
      expect(not any(set(v) - OWED for v in changed.values()), "Older rows changed: %r" % changed)
      return {"rows": len(after), "said": said(event), "columns of older rows changed": changed}

   def logs_a_contact(self, call="K3LR", exchange="5 TIM"):
      count = len(self.rows())
      log_without_cw(self.main, call, exchange, self.journal)
      time.sleep(1.5)
      expect(len(self.rows()) == count + 1, "%d rows, then %d" % (count, len(self.rows())))

   def steps(self):
      before = self.settled_rows()
      guids = self.server_logs(FEW)
      self.refill("backup-cannot-fit")
      event = self.link("Connect", "full-connect")
      self.check("full-backup-refusal-said", lambda: self.told(event, before, "backup"))
      self.check("full-backup-log-unchanged", lambda: self.unchanged(before))
      self.check("full-backup-left-nothing", self.no_partial_backup)
      self.facts["disk"]["freed"] = volume.empty()
      again = self.link("Reconnect", "freed-reconnect")
      self.check("freed-catch-up-completes", lambda: self.completed(again, before, guids))
      self.link("Disconnect", "second-disconnect", wait=2)

      before = self.rows()
      guids = self.server_logs(MANY, NOTE)
      self.refill("insert-cannot-fit")
      size = sum(path.stat().st_size for path in self.database.parent.iterdir())
      self.facts["disk"]["room"] = volume.give_back(size + 1024 * 1024)
      event = self.link("Connect", "insert-connect", wait=12)
      self.check("insert-refusal-said", lambda: self.told(event, before, "written"))
      self.check("insert-all-or-none", lambda: self.unchanged(before))
      self.facts["disk"]["freed-again"] = volume.empty()
      again = self.link("Reconnect", "freed-again-reconnect", wait=12)
      self.check("insert-catch-up-completes", lambda: self.completed(again, before, guids))
      self.check("logs-a-contact-after-it", self.logs_a_contact)
      before = self.rows()
      last = self.link("Reconnect", "reconnect-after-a-contact", wait=12)
      held = set(row["guid"] for row in before)
      self.check("catch-up-completes-after-a-contact", lambda: self.completed(last, before, [guid for guid in guids if guid not in held]))

   def finish(self):
      self.check("normal-exit", lambda: close_normally(self.app, self.main, self.journal))
      self.logged = [row["callsign"] for row in self.rows()]
      self.check("database-whole", self.database_ok)
      self.check("no-crash-recorded", self.no_crash)

   def stop(self):
      self.save()
      if self.app is not None and self.app.is_process_running():
         self.shot("failure")
         self.app.kill()
         time.sleep(1)
      if self.server is not None:
         if self.server.poll() is None:
            self.server.kill()
            self.server.wait(10)
         for path in (self.run / "server").glob("tr4wserver*.log"):
            shutil.copy2(path, self.output)
      for link, _ in self.folders:
         if link.exists():
            os.rmdir(link)   # the junction, never what it points at


def run(root, run_name, output, journal, phase, kind=CatchUp):
   case = kind(root, run_name, output, journal)
   try:
      case.start_server()
      case.start()
      case.steps()
      case.finish()
   finally:
      case.stop()
   return case.result()
