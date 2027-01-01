"""The Vermont QSO Party, worked in the program (issues 269, 270, 271, 272, 317, 268).

   bench-vermont-in     a Vermont station: a county also earns VT, a club station from
                        the year's file is a multiplier, FT8 grids count by threes,
                        RTTY is not a dupe of FT8, and 30 m counts in FT8 only. Then
                        the exports: FT8 in an ADIF file of its own and not in the
                        Cabrillo.
   bench-vermont-out    a Florida station: only Vermont is worked, a county earns no VT,
                        each Vermont grid counts once. Then a club-station file of last
                        year: TR4W says so at the start and counts no club.

The score is checked after every contact against a sum written out here. The FT8
contacts come in as ADIF, as they do from WSJT-X.
"""

from datetime import datetime, timezone
import time

from PIL import ImageGrab

from adif_fixtures import record
from bench_adif_dx import AdifRun, records
from bench_county import pick_county, tick_in_state
from bench_dx_party import seed_call
from bench_exports import run_export
from bench_parks398 import expect
from bench_year_sent import select_band_mode
from contest_forms import set_field
from fixture_data import contacts
from input_ui import dismiss, owned_windows, window_body
from prefs_run import guarded
from qso_entry import log_without_cw
from session import answer_question

HOME = "NY4I"
CONTEST = "Vermont QSO Party"
CLUB_FILE = "vtqp_club_stations.txt"
CLUB = "W1NVT"


def ft8(call, band, grid, hhmmss, mode="FT8"):
   return {"CALL": call, "BAND": band, "MODE": mode, "GRIDSQUARE": grid, "TIME_ON": hhmmss,
      "RST_SENT": "-05", "RST_RCVD": "-07"}


class VermontRun(AdifRun):
   def clubs(self, year):
      (self.run / CLUB_FILE).write_text("# test list\nYEAR " + str(year) + "\n" + CLUB + "\n", encoding="ascii")

   def score(self):
      shown = [text for text in self.texts().values() if text.endswith("Pts")]
      expect(len(shown) == 1, "Not one score on the main window: " + repr(shown))
      return shown[0]

   def expect_score(self, points, multipliers, after):
      wanted = points * multipliers
      time.sleep(0.5)
      shown = self.score()
      ImageGrab.grab().save(self.output / ("score-" + after.replace(" ", "-").replace("/", "-") + ".png"))
      # A thousands separator is the display's own business.
      digits = "".join(character for character in shown if character.isdigit())
      expect(digits == str(wanted), "After " + after + " the score is " + shown + ", not "
         + "%d points x %d multipliers = %d" % (points, multipliers, wanted))
      return shown

   def work(self, band, mode, call, exchange, points, multipliers):
      def action():
         select_band_mode(self.main, band, mode, self.journal)
         log_without_cw(self.main, call, exchange, self.journal)
         return self.expect_score(points, multipliers, band + " " + mode + " " + call)
      return action

   def bring(self, name, entries, points, multipliers):
      def action():
         today = datetime.now(timezone.utc).strftime("%Y%m%d")
         path = self.run / (name + ".adi")
         path.write_text("<ADIF_VER:5>3.1.6\n<EOH>\n" + "".join(
            record({"QSO_DATE": today, "CONTEST_ID": "VT-QSO-PARTY", **entry}) for entry in entries), encoding="ascii")
         before = len(contacts(self.database()))
         self.bring_in(path, name)
         added = len(contacts(self.database())) - before
         expect(added == len(entries), "%d of %d contacts were imported" % (added, len(entries)))
         return self.expect_score(points, multipliers, name)
      return action


def in_state(run):
   def start():
      def county(startup):
         tick_in_state(startup, "VT", run.output)
         pick_county(startup, startup.child_window(title_re="&?OK", class_name="Button"), "VT", "CHI", run.journal)
      return run.create_log(CONTEST, HOME, prepare=county, may_warn=True)

   def exported():
      folder = run.output / "adif"
      folder.mkdir()
      _, top = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, "adif", "all")
      # The RTTY contact was typed with no radio, so TR4W asks which digital mode it was.
      expect(top is not None and top.window_text() == "Digital QSOs with no submode", "TR4W did not ask about the RTTY contact")
      run.journal.perform("export the digital QSOs unchanged", lambda: top.child_window(title="Export Unchanged").click_input())
      question = "ADIF file of their own"
      expect(answer_question(run.app, question, run.journal, run.output / "second-file-question.png", 10, "Yes"),
         "TR4W did not ask about a second file for the FT8 contacts")
      time.sleep(2.0)
      ImageGrab.grab().save(run.output / "after-second-file.png")
      for handle, (_, title) in owned_windows(run.app.process).items():
         if title.lower().endswith(".adi"):
            run.app.window(handle=handle).post_message(0x0010)
      files = {path.name: records(path.read_text(encoding="utf-8", errors="replace"))
         for path in (run.run / "exports").glob("*.adi")}
      for path in (run.run / "exports").glob("*.adi"):
         (folder / path.name).write_bytes(path.read_bytes())
      run.facts["adif"] = {name: sorted(found) for name, found in files.items()}
      second = [name for name in files if name.endswith("-ft.adi")]
      expect(len(files) == 2 and len(second) == 1, "The ADIF files are " + repr(run.facts["adif"]))
      wanted = {"W1ABC", "K1AAA", "K2BBB", "W1ADD"}
      expect(set(files[second[0]]) == wanted, "The FT8 file holds " + repr(sorted(files[second[0]])))
      wrong = {call: tags.get("MODE") for call, tags in files[second[0]].items() if tags.get("MODE") != "FT8"}
      expect(not wrong, "Another mode in the FT8 file: " + repr(wrong))
      return {"question": question, "files": run.facts["adif"]}

   def cabrillo():
      folder = run.output / "cabrillo"
      folder.mkdir()
      text, _ = run_export(run.app, run.main, run.root, run.run_name, folder, run.journal, "cabrillo", "vermont", "CHI")
      lines = [line for line in text.splitlines() if line.startswith(("QSO:", "X-QSO:"))]
      run.facts["cabrillo"] = lines
      expect("CONTEST: VT-QSO-PARTY" in text and "LOCATION: CHI" in text, "The header: " + text[:600])
      found = [call for call in ("W1ABC", "K1AAA", "K2BBB") if any(call in line for line in lines)]
      expect(not found, "FT8 contacts are in the Cabrillo: " + repr(found))
      counted = [line for line in lines if line.startswith("QSO:")]
      expect(len(counted) == 5, "Counted lines: " + repr(lines))
      thirty = [line for line in lines if " 10" in line and "K9CW" in line]
      expect(len(thirty) == 1 and thirty[0].startswith("X-QSO:"), "30 m CW is not one X-QSO line: " + repr(lines))
      return lines

   run.clubs(datetime.now(timezone.utc).year)
   if not run.step("start", start):
      return
   # Points, and multipliers by mode: CW {CT}, then {ADD, VT}, then {CHI, club}.
   run.step("other-state", run.work("40", "CW", "W1AW", "599 CT", 3, 1))
   run.step("county-earns-vt", run.work("40", "CW", "W1ADD", "599 ADD", 6, 3))
   run.step("club-station", run.work("40", "CW", CLUB, "599 CHI", 9, 5))
   run.step("phone-counts-again", run.work("40", "SSB", "W1ADD", "59 ADD", 10, 7))
   # Two grids are no multiplier; the third is one. 30 m counts in FT8.
   run.step("two-ft8-grids", run.bring("two-ft8-grids", (ft8("W1ABC", "30m", "FN34", "120000"),
      ft8("W1ADD", "40m", "FN34", "120100"), ft8("K1AAA", "20m", "FN42", "120200")), 16, 7))
   run.step("third-ft8-grid", run.bring("third-ft8-grid", (ft8("K2BBB", "20m", "FN20", "120300"),), 18, 8))
   run.step("30m-cw-counts-nothing", run.bring("30m-cw", ({"CALL": "K9CW", "BAND": "30m", "MODE": "CW", "STATE": "IL",
      "SRX_STRING": "599 IL", "RST_SENT": "599", "RST_RCVD": "599", "TIME_ON": "120400"},), 18, 8))
   # Worked in FT8 on 40 m above: RTTY is another contact, with ADD and VT in digital.
   run.step("rtty-after-ft8", run.work("40", "DIGI", "W1ADD", "599 ADD", 20, 10))
   run.step("adif", exported)
   run.step("cabrillo", cabrillo)


def out_of_state(run):
   def start():
      def florida(startup):
         fields = [c for c in startup.descendants(class_name="Edit") if c.is_visible()]
         state = max(fields, key=lambda control: control.rectangle().top)
         set_field(state, "FL", run.journal)
      return run.create_log(CONTEST, HOME, prepare=florida, may_warn=True)

   def not_vermont():
      select_band_mode(run.main, "40", "CW", run.journal)
      seen = run.offer("W1AW", "599 CT")
      expect(not seen["logged"], "W1AW in CT was logged: " + repr(seen["logged"]))
      expect(seen["said"], "TR4W refused CT and said nothing")
      return seen["said"]

   def last_year():
      """The list of last year: said at the start, and the club counts no more."""
      run.close_if_running()
      run.clubs(datetime.now(timezone.utc).year - 1)
      run.start(run.database().name)
      deadline, said = time.monotonic() + 30, None
      while time.monotonic() < deadline and said is None:
         for handle, (kind, _) in owned_windows(run.app.process).items():
            body = window_body(run.app, handle) if kind == "#32770" else ""
            if "club-station list" in body:
               said = body
               ImageGrab.grab().save(run.output / "last-years-list.png")
               dismiss(run.app, handle, run.journal, ("OK",))
               break
         time.sleep(0.2)
      run.take_main(True)
      expect(said is not None, "TR4W said nothing about last year's list")
      expect(str(datetime.now(timezone.utc).year - 1) in said and "ranv.org" in said, "TR4W said " + repr(said))
      # W1NVT keeps what it earned under this year's list. On phone it earns CHI alone.
      return {"said": said, "score": run.work("40", "SSB", CLUB, "59 CHI", 9, 5)()}

   run.clubs(datetime.now(timezone.utc).year)
   if not run.step("start", start):
      return
   run.step("only-vermont", not_vermont)
   run.step("county-alone", run.work("40", "CW", "W1ADD", "599 ADD", 3, 1))
   run.step("club-station", run.work("40", "CW", CLUB, "599 CHI", 6, 3))
   # One of the five Vermont grids is a multiplier of its own; FN42 is not one of them.
   run.step("vermont-grid", run.bring("vermont-grid", (ft8("W1ABC", "20m", "FN34", "120000"),), 8, 4))
   run.step("other-grid", run.bring("other-grid", (ft8("K1AAA", "20m", "FN42", "120100"),), 8, 4))
   run.step("last-years-list", last_year)


def run(root, run_name, output, journal, phase):
   job = VermontRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   return guarded(job, lambda: (in_state if phase == "bench-vermont-in" else out_of_state)(job))
