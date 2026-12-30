"""Issues 287 and 320: the NZART branch number of the Jock White Field Day.

   bench-branch-number   the station's CQ zone is 4 throughout. The row in New Contest
                         and the value 27 typed there: what is shown, keyed, stored and
                         exported. The closed log put into the old shape (the
                         branch in MY ZONE) and opened again, twice. The setting in
                         Preferences, in a log that does not use it: saved as its own
                         value, alone, and there after a restart. A new Jock White log
                         with a branch of its own beside it. Preferences while that log
                         is open: for the station only, and for the contest too.
   bench-branch-old      two logs that builds of 2026-11-13 made, with the branch 27 in
                         MY ZONE, from C:\\TR4W-Test\\readiness\\jock-white-old-v7.db and
                         -v8.db (the number is the log's schema).

THE OLD SHAPE: those two logs hold the row ('MY ZONE', '27', 'contest') and no row MY
BRANCH NUMBER. uContestFactory.MoveZoneStatementTo moves exactly that.
"""

from contextlib import closing
import shutil
import sqlite3

from bench_dx_party import other_messages, seed_call
from bench_enter import ADDED
from bench_exports import run_export
from bench_mcd_ok import edits
from bench_parks398 import expect
from fixture_data import contacts
from input_ui import ocr
from prefs_run import PrefsRun, guarded
from session import capture

HOME, STATION_ZONE = "W1AW", "4"
CONTEST = "Jock White Memorial Field Day"
ROWS = ("MY BRANCH NUMBER", "MY ZONE")


class BranchRun(PrefsRun):
   def statements(self):
      """{command: (value, whose)} of the two rows in the log."""
      with closing(sqlite3.connect(self.database().resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         rows = connection.execute("SELECT command, value, source FROM config").fetchall()
      return {command: (value, source) for command, value, source in rows if command in ROWS}

   def work(self, call, text, branch, serial):
      """One contact; the branch in what is shown, keyed and stored, and our zone the station's."""
      seen = {"window": self.sent_exchange()}
      self.take_log_line_count()
      seen["offered"] = self.offer(call, text)
      seen["keyed"] = "".join(match.group(1) for match in map(ADDED.search, self.new_log_lines()) if match)
      logged = seen["offered"]["logged"]
      self.facts["worked-" + call] = seen
      expect(logged, call + " was not logged: " + repr(seen["offered"]))
      expect(branch in seen["window"].split(), "The main window sends " + repr(seen["window"]))
      expect("5NN %03d %s" % (serial, branch) in seen["keyed"], "Keyed: " + repr(seen["keyed"]))
      expect(logged["exchange_sent"].split() == ["599", str(serial), branch], "Stored as sent: " + repr(logged["exchange_sent"]))
      expect(str(logged["my_cq_zone"]) == STATION_ZONE, "The contact records our CQ zone as " + repr(logged["my_cq_zone"]))
      return seen

   def station_values(self):
      """What Preferences > Station shows for the two, and a picture."""
      return {command: self.value(command) for command in ROWS}


def created(run, name, typed):
   """A new Jock White log; TYPED into the row, or the row left as it is."""
   def row(startup):
      find, call, shown = edits(startup)
      field, = [control for control in shown if control.handle not in (find.handle, call.handle)]
      seen = {"offered": field.window_text()}
      run.facts[name] = seen
      if typed is not None:
         run.type_over(field, typed)
      box, form = field.rectangle(), startup.rectangle()
      picture = run.output / (name + "-row.png")
      capture(startup, picture, region=(max(form.left + 8, box.left - 230), box.top - 5, box.right, box.bottom + 5))
      seen["row"], seen["typed"] = ocr(picture), field.window_text()
      capture(startup, run.output / (name + "-form.png"))
      seen["form"] = ocr(run.output / (name + "-form.png"))

   run.start_another()
   run.create_log(CONTEST, HOME, prepare=row, may_warn=True)
   seen = run.facts[name]
   seen.update(readiness=run.readiness, rows=run.statements())
   return seen


def cabrillo_sent(run, name):
   folder = run.output / name
   folder.mkdir(exist_ok=True)
   text, _ = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, "cabrillo", name)
   lines = [line for line in text.splitlines() if line.startswith("QSO:")]
   run.facts[name] = lines
   return [line.split() for line in lines]


def old_shape(run):
   """The closed log's branch put where the old builds kept it."""
   run.close()
   with closing(sqlite3.connect(run.database())) as connection:
      value, = connection.execute("SELECT value FROM config WHERE command = 'MY BRANCH NUMBER' AND source = 'contest'").fetchone()
      connection.execute("DELETE FROM config WHERE command = 'MY BRANCH NUMBER'")
      connection.execute("UPDATE config SET value = ?, source = 'contest' WHERE command = 'MY ZONE'", (value,))
      connection.commit()
   expect(run.statements() == {"MY ZONE": (value, "contest")}, "The old shape is " + repr(run.statements()))


def opened_old(run, name, branch, call, serial):
   """An old log opened: the branch is the branch, the zone is the station's."""
   before = contacts(run.database())
   seen = {"before": run.statements()}
   run.facts[name] = seen
   seen["title"] = run.open_log(may_warn=True)
   seen.update(readiness=run.readiness, window=run.sent_exchange(), opened=run.statements())
   seen["messages"] = other_messages(run, name + "-messages").get("CQ CW EXCHANGE")
   run.open()
   seen["preferences"] = run.station_values()
   capture(run.prefs, run.output / (name + "-preferences.png"))
   seen["asked"] = run.cancel()
   expect(not seen["readiness"], "At the start TR4W said " + repr(seen["readiness"]))
   expect(seen["preferences"] == {"MY BRANCH NUMBER": branch, "MY ZONE": STATION_ZONE}, "Preferences shows " + repr(seen["preferences"]))
   kept = [{key: row[key] for key in old} for old, row in zip(before, contacts(run.database()))]
   expect(kept == before, "The contacts changed as the log opened")
   seen["worked"] = run.work(call, "599 001 45", branch, serial)
   run.close()
   seen["closed"] = run.statements()
   expect(seen["closed"].get("MY BRANCH NUMBER") == (branch, "contest"), "The closed log states " + repr(seen["closed"]))
   expect(seen["closed"].get("MY ZONE", ("", ""))[1] != "contest", "The log still states a zone: " + repr(seen["closed"]))
   return seen


def new_log(run):
   def in_new_contest():
      seen = created(run, "new", "27")
      label = seen["row"].lower()
      expect("branch number" in label and "zone" not in label, "The row reads " + repr(seen["row"]))
      expect(seen["typed"] == "27", "The row took " + repr(seen["typed"]))
      expect(not seen["readiness"], "At the start TR4W said " + repr(seen["readiness"]))
      expect(seen["rows"].get("MY BRANCH NUMBER") == ("27", "contest"), "The log states " + repr(seen["rows"]))
      expect(seen["rows"].get("MY ZONE", ("", ""))[1] != "contest", "The log states a zone too: " + repr(seen["rows"]))
      seen["messages"] = other_messages(run, "new-messages").get("CQ CW EXCHANGE")
      return seen

   def exported():
      lines = cabrillo_sent(run, "new-cabrillo")
      expect(len(lines) == 1 and lines[0][5:9] == [HOME, "599", "001", "27"] and lines[0][9:] == ["ZL1XZZ", "599", "001", "45"],
         "QSO: " + repr(lines))
      return lines

   if not run.step("new-contest-row", in_new_contest):
      return
   run.step("sent-and-stored", lambda: run.work("ZL1XZZ", "599 001 45", "27", 1))
   run.step("exported", exported)
   if run.step("old-shape", lambda: old_shape(run)):
      run.step("old-shape-opened", lambda: opened_old(run, "old-shape-1", "27", "ZL2XZZ", 2))
      run.step("old-shape-again", lambda: opened_old(run, "old-shape-2", "27", "ZL3XZZ", 3))


def setting(run):
   def only(value, before):
      """tr4w.json holds VALUE as the branch and is otherwise as BEFORE."""
      expect(run.stored("My", "BranchNumber") == value, "Stored: " + repr(run.stored("My", "BranchNumber")))
      expect(run.stored("My", "Zone") == STATION_ZONE, "The stored zone is " + repr(run.stored("My", "Zone")))
      before["settings"]["My"]["BranchNumber"] = value
      run.expect_unchanged(before, "Beside the branch number,")

   def saved():
      run.start_another()
      run.create_log("CWOps CW Open", HOME, ("TOM",), may_warn=True)
      run.open()
      seen = {"before": run.station_values()}
      run.type_in("MY BRANCH NUMBER", "30")
      run.save_prefs()   # the first Save writes every default
      before = run.data()
      run.type_in("MY BRANCH NUMBER", "31")
      capture(run.prefs, run.output / "preferences-31.png")
      run.save_prefs(close=True)
      only("31", before)
      return seen

   def after_restart():
      run.close()
      run.open_log()
      run.open()
      seen = run.station_values()
      capture(run.prefs, run.output / "preferences-31-restarted.png")
      run.cancel()
      expect(seen == {"MY BRANCH NUMBER": "31", "MY ZONE": STATION_ZONE}, "After a restart: " + repr(seen))
      return seen

   def taken_by_a_new_log():
      # New Contest offers only MY SECTION from the station; the rest starts empty, so this
      # records what is offered (it was empty, 2026-12-30) and types another branch than the 31.
      seen = created(run, "beside-setting", "27")
      expect(not seen["readiness"], "At the start TR4W said " + repr(seen["readiness"]))
      seen["worked"] = run.work("ZL4XZZ", "599 001 45", "27", 1)
      return seen

   def in_an_open_log(typed, answer, sent, call, serial, told=()):
      """TYPED in Preferences with the Jock White log open, ANSWER to the question, and
      after it messages that say TOLD."""
      def action():
         before = run.data()
         run.open()
         run.type_in("MY BRANCH NUMBER", typed)
         said = run.press("Save and close", answer)
         only(typed, before)
         expect(len(said) == 1 + len(told) and "Branch number: " + typed in said[0]
            and all(words in message for words, message in zip(told, said[1:])), "Save said " + repr(said))
         return {"said": said, "rows": run.statements(), "worked": run.work(call, "599 001 45", sent, serial)}
      return action

   def after_the_restart():
      run.close()
      run.open_log(may_warn=True)
      seen = {"readiness": run.readiness, "rows": run.statements(), "worked": run.work("ZL3YZZ", "599 001 45", "09", 5)}
      expect(seen["rows"].get("MY BRANCH NUMBER") == ("09", "contest"), "The log states " + repr(seen["rows"]))
      return seen

   if not run.step("preferences", saved):
      return
   run.step("preferences-restarted", after_restart)
   if run.step("new-log-beside-setting", taken_by_a_new_log):
      run.step("station-only", in_an_open_log("08", "Station default only", "27", "ZL1YZZ", 2))
      # TR4W says that the open log keeps its exchange until the next start: 27 until then.
      # Each step for itself: the setting is saved, whatever the contacts say.
      run.step("this-contest-too", in_an_open_log("09", "Also this contest", "27", "ZL2YZZ", 3,
         ("still uses its original exchange",)))
      run.step("this-contest-too-next", lambda: run.work("ZL4YZZ", "599 001 45", "27", 4))
      run.step("this-contest-restarted", after_the_restart)


def really_old(run):
   """Logs of builds from before the setting was made."""
   for version in ("v7", "v8"):
      def action():
         run.start_another()
         folder = run.run / "databases"
         folder.mkdir(exist_ok=True)
         shutil.copyfile(run.root.parent / "readiness" / ("jock-white-old-" + version + ".db"), folder / ("old-" + version + ".db"))
         expect(run.statements() == {"MY ZONE": ("27", "contest")}, "The old log states " + repr(run.statements()))
         return opened_old(run, "old-" + version, "27", "ZL1XZZ", 1)
      run.step("old-" + version, action)


def run(root, run_name, output, journal, phase):
   job = BranchRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   job.seed(lambda data: data["settings"]["My"].update({"Zone": STATION_ZONE}))
   job.seed(lambda data: data["settings"].update({"Country": {"UpdateCheckOnStartup": False}}))

   def steps():
      if phase == "bench-branch-old":
         really_old(job)
      else:
         new_log(job)
         setting(job)
   return guarded(job, steps)
