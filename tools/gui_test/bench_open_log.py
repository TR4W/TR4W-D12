"""What an open log keeps, and what TR4W asks for when it opens one.

   bench-openlog160   issue 535: the open log keeps its exchange. An ARRL 160 log
                      whose callsign is the station's own. Preferences > Station,
                      a DX callsign, Save: one box; Save again and the old callsign
                      again: nothing. After a restart the DX exchange is in use and
                      the logged contacts are as they were. Then the other way
                      round, and the Setup Wizard's result page after the change.
   bench-fieldday     issue 553: a new Field Day log with class and section given
                      warns of nothing; issue 554: a second start on the saved
                      settings does not call parkListOfferShown unknown.

   bench-sp-enter-texas
                      issue 558: search and pounce in the Texas QSO Party, from
                      Florida: a contact, a refused exchange and its correction, a
                      county line, the next station. Each is logged as often as it
                      should be, is keyed, and TR4W goes on answering.
   bench-sp-enter-arizona
                      one such contact in the Arizona QSO Party.

THE LOG'S CALLSIGN. Every log New Contest makes states MY CALL, and a log that
states it keeps it whatever the station becomes (NY4I, 2026-11-15). Issue 535 is
about a log that does not, so that row is taken out of the closed log.

WHICH EXCHANGE IS IN USE is read from what is taken: a W/VE entrant takes the
country of a DX station, an entrant outside the ARRL sections refuses it.
"""

from contextlib import closing
import sqlite3
import time

from PIL import ImageGrab

from bench_enter import ADDED
from bench_mcd_ok import edits, type_into
from bench_parks398 import expect
from bench_setup_wizard import button, field_by_caption, next_page, result_memo, tick, wait_wizard
from contest_logs import logs_in
from fixture_data import contact_digest, contacts
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import capture, select_menu

HOME, ELSEWHERE = "NY4I", "DL/NY4I"
KEEPS = ("You changed: Callsign.", "ARRL 160-Meter Contest", "still uses its original exchange",
   "close TR4W and start it again")
WORKED = ("DL/W1AW", "599 DL")


def seed_station(data):
   data["settings"]["My"].update({"Call": HOME, "MainCallsign": HOME})
   data["settings"].setdefault("Log", {})["DebugLevel"] = "llTrace"   # what is keyed is in the log then


def section_given(run):
   def tick_section(startup):
      box = [c for c in startup.descendants(class_name="Button") if c.is_visible()
         and "ARRL/RAC section" in c.window_text()]
      if len(box) != 1:
         raise RuntimeError("The section box is not unique")
      if box[0].get_check_state() != 1:
         run.journal.perform("tick the section box", box[0].click_input)
         time.sleep(0.6)
      find, call, shown = edits(startup)
      field, = [c for c in shown if c.handle not in (find.handle, call.handle)]
      type_into(field, "WCF", run.journal, "section")
   return tick_section


def log_steps(run):
   def database():
      found, = logs_in(run.run)
      return found

   def rows(*commands):
      with closing(sqlite3.connect(database().resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         return {command: connection.execute("SELECT value FROM config WHERE command = ?", (command,)).fetchall()
            for command in commands}

   def forget_call():
      """The closed log no longer states a callsign of its own."""
      with closing(sqlite3.connect(database())) as connection:
         gone = connection.execute("DELETE FROM config WHERE command = 'MY CALL'").rowcount
         connection.commit()
      if gone != 1:
         raise RuntimeError("The log had no row MY CALL")

   def start():
      title = run.create_log("ARRL 160-Meter Contest", HOME, prepare=section_given(run))
      seen = {"title": title, "sent": run.sent_exchange()}
      for call, text in (("W1AW", "599 CT"), WORKED):
         seen[call] = run.offer(call, text)
         expect(seen[call]["logged"], call + " " + text + " was not logged: " + repr(seen[call]))
      run.close()
      forget_call()
      run.open_log()
      seen["readiness"] = run.readiness
      return seen

   def station_call(text, said):
      """TEXT as the callsign in Preferences > Station, and Save: SAID is None or
      the words of the one box."""
      box, _ = run.find("MY CALL")
      run.type_over(box, text)
      boxes = run.press("Save")
      expect(run.is_open(), "Save closed Preferences")
      if said is None:
         expect(not boxes, "Save with " + text + " said: " + repr(boxes))
      else:
         expect(len(boxes) == 1 and all(words in boxes[0] for words in said), "Save with " + text + " said: " + repr(boxes))
      return boxes

   def told_once():
      run.open()
      seen = {"to_dx": station_call(ELSEWHERE, KEEPS)}
      # Save is grayed out with nothing to save, so something else is changed.
      run.type_in("CODE SPEED", "26")
      again = run.press("Save")
      expect(not again, "The second Save said: " + repr(again))
      seen["back"] = station_call(HOME, None)
      seen["to_dx_again"] = station_call(ELSEWHERE, KEEPS)
      run.cancel()
      return seen

   def still_the_old_exchange(call, dx_side):
      """Until the restart the log takes what it took when it was opened."""
      def action():
         seen = run.offer(call, "599 DL")
         expect(bool(seen["logged"]) != dx_side, "TR4W says that the log keeps its exchange, but 599 DL from " + call
            + (" is taken now" if dx_side else " is refused now") + ": " + repr(seen))
         if dx_side:
            return seen
         # The contact records the station as it is, by design.
         ours = [seen["logged"].get(name) for name in ("my_call", "my_country")]
         expect(ours == [ELSEWHERE, "DL"], "The contact records our station as " + repr(ours))
         return seen
      return action

   def restart(call, dx_side):
      def action():
         before, count = contact_digest(database()), len(contacts(database()))
         columns = list(contacts(database())[0])
         run.close()
         title = run.open_log()
         seen = {"title": title, "rows": rows("MY CALL", "MY COUNTRY"), "sent": run.sent_exchange()}
         capture(run.main, run.output / ("restarted-" + call.replace("/", "-") + ".png"))
         expect(title.endswith(call), "The log opened for " + title)
         expect(contact_digest(database(), columns) == before and len(contacts(database())) == count,
            "The logged contacts changed at the restart")
         seen["dx"] = run.offer("DJ/W1AW", "599 DL")
         seen["home"] = run.offer("W1AW/4" if dx_side else "W1AW/5", "599 WCF")
         expect(seen["home"]["logged"], "599 WCF was refused: " + repr(seen["home"]))
         if dx_side:
            expect(not seen["dx"]["logged"], "The W/VE exchange is still in use: 599 DL was logged")
         else:
            expect(seen["dx"]["logged"], "The DX exchange is still in use: 599 DL was refused: " + repr(seen["dx"]))
         return seen
      return action

   def from_dx():
      """The other way round: a log opened as the DX station."""
      run.close()
      forget_call()
      run.open_log()
      run.open()
      seen = {"home": station_call(HOME, KEEPS), "back": station_call(ELSEWHERE, None),
         "home_again": station_call(HOME, KEEPS)}
      run.cancel()
      return seen

   def wizard():
      run.close()
      forget_call()
      run.open_log()
      select_menu(run.main, ("Tools", "Setup Wizard"), run.journal)
      form = wait_wizard(run.app, run.journal)
      time.sleep(0.5)
      box = field_by_caption(form, "Callsign:")
      seen = {"callsign": box.window_text()}
      type_into(box, ELSEWHERE, run.journal, "the callsign")
      time.sleep(3.0)   # the zones follow the callsign, on a timer
      next_page(form, "Next >", run.journal)
      for caption in ("A radio (rig control)", "A WinKeyer", "A DX cluster"):
         tick(form, caption, run.journal, False)
      next_page(form, "Create configuration", run.journal)
      time.sleep(1.0)
      seen["result"] = result_memo(form).window_text()
      capture(form, run.output / "wizard-result.png")
      run.journal.perform("Close", button(form, "Close").click_input)
      form.wait_not("visible", timeout=15)
      expect(all(words in seen["result"] for words in KEEPS), "The result page says: " + repr(seen["result"]))
      return seen

   if run.step("start", start):
      if run.step("told-once", told_once):
         run.step("still-the-old-exchange", still_the_old_exchange("DK/W1AW", False))
         run.step("restart-as-dx", restart(ELSEWHERE, True))
         if run.step("from-dx", from_dx):
            run.step("still-the-dx-exchange", still_the_old_exchange("DL/W1AW/P", True))
            run.step("restart-as-home", restart(HOME, False))
      run.step("wizard", wizard)


def sp_steps(run, contest, county, second, third):
   """Contacts in search and pounce from Florida; each ends with the question
   whether TR4W still answers. THIRD is None where one contact is enough."""
   def rows():
      return [(row["callsign"], row["exchange_received"]) for row in contacts(run.database())]

   def offer(call_text, text, name):
      """CALL_TEXT and Enter, TEXT and Enter: (new rows, what was keyed, new texts)."""
      call, exchange = entry_fields(run.main)
      before = rows()
      call.click_input()
      call.type_keys("{END}{BACKSPACE 20}" + call_text)
      run.take_log_line_count()
      run.journal.perform("Enter on " + call_text, lambda: call.type_keys("{ENTER}"))
      time.sleep(1.5)
      return finish(before, exchange, text, name)

   def finish(before, exchange, text, name):
      exchange.click_input()
      exchange.type_keys("{END}{BACKSPACE 20}" + text.replace(" ", "{SPACE}"))
      shown = set(run.texts().values())
      run.journal.perform("Enter on " + text, lambda: exchange.type_keys("{ENTER}"))
      time.sleep(2.0)
      run.expect_answering("Enter on " + text + " in search and pounce")
      after = rows()
      keyed = "".join(match.group(1) for match in map(ADDED.search, run.new_log_lines()) if match)
      seen = {"new": after[len(before):], "keyed": keyed, "said": [t for t in run.texts().values() if t not in shown]}
      run.facts[name] = seen
      # The clocks of a fresh contact run on, so the window never stands still.
      ImageGrab.grab().save(run.output / (name + ".png"))
      expect(after[:len(before)] == before, "Rows already logged changed: " + repr((before, after)))
      return seen

   def expect_keyed(seen):
      expect("DE " + HOME in seen["keyed"] and "5NN FL" in seen["keyed"], "Keyed: " + repr(seen["keyed"]))

   def one_contact():
      call, _ = entry_fields(run.main)
      call.click_input()
      run.journal.perform("Tab to search and pounce", lambda: call.type_keys("{TAB}"))
      time.sleep(0.8)
      seen = offer("W1AW", "599 " + county, "one-contact")
      expect(seen["new"] == [("W1AW", "599 " + county)], "Logged: " + repr(seen["new"]))
      expect_keyed(seen)
      return seen

   def refused():
      seen = {"refused": offer("W1AW/4", "599 ZZZ", "refused")}
      expect(not seen["refused"]["new"], "599 ZZZ was logged: " + repr(seen["refused"]["new"]))
      expect(any("ZZZ" in t for t in seen["refused"]["said"]), "No message names ZZZ: " + repr(seen["refused"]["said"]))
      call, exchange = entry_fields(run.main)
      kept = (call.window_text(), exchange.window_text().strip())
      expect(kept == ("W1AW/4", "599 ZZZ"), "The entry fields hold " + repr(kept))
      run.take_log_line_count()
      seen["corrected"] = finish(rows(), exchange, "599 " + second, "corrected")
      expect(seen["corrected"]["new"] == [("W1AW/4", "599 " + second)], "Corrected: " + repr(seen["corrected"]["new"]))
      return seen

   def county_line():
      seen = offer("W1AW/5", "599 " + county + "/" + third, "county-line")
      expect(sorted(seen["new"]) == sorted([("W1AW/5", "599 " + county), ("W1AW/5", "599 " + third)]),
         "One row for each county was expected: " + repr(seen["new"]))
      expect_keyed(seen)
      return seen

   def next_station():
      """Straight after the county line: the exchange is keyed for it too."""
      seen = offer("W1AW/6", "599 " + second, "next-station")
      expect(seen["new"] == [("W1AW/6", "599 " + second)], "Logged: " + repr(seen["new"]))
      expect_keyed(seen)
      return seen

   if run.step("start", lambda: run.create_log(contest, HOME, ("FL",), may_warn=True)):
      if run.step("one-contact", one_contact) and third is not None:
         run.step("refused-then-corrected", refused)
         run.step("county-line", county_line)
         run.step("next-station", next_station)


def field_day_steps(run):
   def created():
      title = run.create_log("ARRL Field Day", HOME, ("2A", "WCF"), may_warn=True)
      capture(run.main, run.output / "field-day.png")
      expect(not run.readiness, "TR4W says at startup: " + run.readiness)
      return {"title": title, "sent": run.sent_exchange()}

   def second_start():
      run.close()
      stored = run.data()["general"]
      expect("parkListOfferShown" in stored, "The settings file has no parkListOfferShown to be read back")
      run.take_log_line_count()
      run.open_log()
      lines = run.new_log_lines()
      unknown = [line for line in lines if "is not a setting this build knows" in line]
      expect(lines and not unknown, "The second start says: " + repr(unknown))
      expect(not run.readiness, "TR4W says at the second start: " + run.readiness)
      return {"lines": len(lines), "stored": stored["parkListOfferShown"]}

   if run.step("field-day", created):
      run.step("second-start", second_start)


STEPS = {"bench-openlog160": log_steps, "bench-fieldday": field_day_steps, 
   "bench-sp-enter-texas": lambda run: sp_steps(run, "Texas QSO Party", "ANDE", "ANDR", "ANGE"),
   "bench-sp-enter-arizona": lambda run: sp_steps(run, "Arizona QSO Party", "APH", None, None)}


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_station)
   return guarded(job, lambda: STEPS[phase](job))
