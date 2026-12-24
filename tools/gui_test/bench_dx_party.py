"""Issue 481: what a DX station sends in a QSO party.

   bench-dxparty-dx          we are the DX station: a German callsign in the Texas QSO
   bench-dxparty-dx-florida  Party, and in Florida's, which writes its exchanges
                             another way. The default exchanges hold {MY_DXCC_PREFIX}, the
                             list of commands offers it, and what is keyed is the
                             prefix; a Puerto Rico callsign keys KP4 with the
                             message as it was.
   bench-dxparty-dx-arizona  the same station in the other parties whose exchanges are
   bench-dxparty-dx-salmon   written the Texas way (issue 555: TR4W crashed): the log
   bench-dxparty-dx-newengland  opens and the exchanges hold what a DX station sends.
   bench-dxparty-texas       we are in the state and work a German station: what is
   bench-dxparty-california  taken, what is logged, and what is refused in which
   bench-dxparty-virginia    words.

WHAT IS KEYED is read from tr4w.log at trace level ("Adding (...) to CW Buffer"),
as in bench_enter: there is no radio, no keyer and no sound here, so nobody has
heard it.
"""

import time

from bench_county import county_box, tick_in_state
from bench_enter import ADDED
from bench_mcd_ok import edits, ok_button, type_into
from bench_parks398 import expect
from bench_year_sent import select_band_mode
from contest_logs import logs_in
from fixture_data import contacts
from input_ui import ocr
from message_workflow import insert_macro, open_bank, open_message
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import answer_question, capture
import sqlite3
from contextlib import closing

MACRO = "MY_DXCC_PREFIX"
EXCHANGE = "5NN {" + MACRO + "}"
THEY = "DL/W1AW"
PREFIX_ONLY = "A DX station sends its country prefix: DL"
PREFIX_OR_DX = "A DX station sends DX or its country prefix, not "

# Contest and its area; then what is typed, what the log must hold as the place
# ('' where the requirement is only that it is taken), or the words of the
# refusal ('' for any).
PARTIES = {
   "bench-dxparty-texas": ("Texas QSO Party", "TX", (("599 DX", "DL", None), ("599 F", "F", None),
      ("599 ZZZ", None, PREFIX_ONLY))),
   "bench-dxparty-california": ("California QSO Party", "CA", (("123 DX", "", None), ("123 DL", "", None),
      ("123", "", None), ("123 ZZZ", None, PREFIX_OR_DX + "ZZZ"))),
   "bench-dxparty-virginia": ("Virginia QSO Party", "VA", (("12 DX", "", None), ("12", "", None),
      ("12 DL", None, ""))),
}
# We are the DX station: contest, the exchange its messages must hold, and what a
# station there sends us; without that, the log is only created.
DX_ENTRANT = {
   "bench-dxparty-dx": ("Texas QSO Party", EXCHANGE, "ANDE"),
   "bench-dxparty-dx-florida": ("Florida QSO Party", EXCHANGE, "ALC"),
   "bench-dxparty-dx-arizona": ("Arizona QSO Party", EXCHANGE, None),
   "bench-dxparty-dx-salmon": ("Washington State Salmon Run", EXCHANGE, None),
   "bench-dxparty-dx-newengland": ("New England QSO Party", "5NN DX", None),
}
BANDS = ("40", "20", "15", "80")


def seed_call(call):
   def change(data):
      data["settings"]["My"].update({"Call": call, "MainCallsign": call})
      data["settings"].setdefault("Log", {})["DebugLevel"] = "llTrace"
   return change


def other_messages(run, name):
   """The Other messages (the exchanges are there) as Alt-P lists them."""
   messages, listing = open_bank(run.app, run.main, run.journal, "o")
   seen = {listing.get_item(i, 0).text(): listing.get_item(i, 1).text() for i in range(listing.item_count())}
   capture(messages, run.output / (name + ".png"))
   run.journal.perform("close the list", lambda: messages.type_keys("{ESC}"))
   return seen


def dx_steps(run, contest, exchange_held, county):
   def state(startup):
      """No state where New Contest takes that, DX where it wants one."""
      find, call, shown = edits(startup)
      boxes = [c for c in shown if c.handle not in (find.handle, call.handle)]
      run.facts["state_is_asked"] = bool(boxes)
      if not boxes:
         return
      box, = boxes
      type_into(box, "", run.journal, "the state")
      time.sleep(0.5)
      empty = ok_button(startup).is_enabled()
      capture(startup, run.output / "no-state.png")
      run.facts["no_state_is_taken"] = empty
      if exchange_held == EXCHANGE or not empty:
         type_into(box, "DX", run.journal, "the state")
         time.sleep(0.5)

   def start():
      return run.create_log(contest, "DL/NY4I", prepare=state, may_warn=True)

   def nothing_missing():
      expect(not run.readiness, "TR4W says at startup: " + run.readiness)

   def exchanges(name):
      if not run.app.is_process_running():
         run.open_log()
      seen = other_messages(run, name)
      wrong = {command: seen.get(command) for command in ("CQ CW EXCHANGE", "S&P CW EXCHANGE")
         if exchange_held not in (seen.get(command) or "")}
      expect(not wrong, "The exchanges are " + repr(wrong))
      return seen

   def home_still_warns():
      """The same party as NY4I, outside it and with no state (issue 559)."""
      run.start_another()
      run.create_log(contest, "NY4I", prepare=state, may_warn=True)
      expect("MY STATE is empty" in run.readiness, "Nothing is said about MY STATE: " + repr(run.readiness))
      return run.readiness

   def macro_in_the_list():
      messages, listing = open_bank(run.app, run.main, run.journal, "o")
      editor, field = open_message(run.app, listing, "QUICK QSL CW MESSAGE", run.journal)
      try:
         insert_macro(run.app, editor, field, MACRO, run.journal)
         capture(editor, run.output / "macro-inserted.png")
         return field.window_text()
      finally:
         run.journal.perform("Cancel", editor.child_window(title="Cancel").click_input)
         answer_question(run.app, "Save your changes", run.journal, timeout=1)
         editor.wait_not("visible", timeout=5)
         run.journal.perform("close the list", lambda: messages.type_keys("{ESC}"))

   theirs = "599{SPACE}" + str(county)

   def keyed(prefix, band):
      """What Enter keys as the exchange, running and in search and pounce."""
      def action():
         select_band_mode(run.main, band, "CW", run.journal)
         seen = {}
         for mode, keys in (("cq", ("{ENTER}",)), ("sp", ("{ENTER}", "{ENTER}"))):
            call, exchange = entry_fields(run.main)
            run.clear_entry()
            if mode == "sp":
               run.journal.perform("Tab to search and pounce", lambda: call.type_keys("{TAB}"))
               time.sleep(0.8)
            run.take_log_line_count()
            call.click_input()
            call.type_keys("W1AW")
            for index, key in enumerate(keys):
               if index == 1:
                  exchange.click_input()
                  exchange.type_keys("{END}" + "{BACKSPACE 20}" + theirs)
               run.journal.perform(mode + " Enter", lambda: entry_fields(run.main)[min(index, 1)].type_keys(key))
               time.sleep(2.0)
            seen[mode] = [match.group(1) for match in map(ADDED.search, run.new_log_lines()) if match]
            run.facts["keyed-" + prefix + "-" + mode] = seen[mode]
            run.expect_answering("Enter on " + theirs.replace("{SPACE}", " ") + ", " + mode)
            capture(run.main, run.output / ("keyed-" + prefix + "-" + mode + ".png"))
         run.clear_entry()
         for mode, sent in seen.items():
            expect(any(text.strip() == "5NN " + prefix for text in sent) or ("5NN " + prefix) in "".join(sent),
               mode + " keyed " + repr(sent) + ", not 5NN " + prefix)
         return seen
      return action

   def forget_call():
      """The closed log states no callsign of its own, so it has the station's."""
      run.close_if_running()
      database, = logs_in(run.run)
      with closing(sqlite3.connect(database)) as connection:
         connection.execute("DELETE FROM config WHERE command = 'MY CALL'")
         connection.commit()

   def in_preferences():
      """The callsign changed in Preferences > Station and saved (issue 556: MY STATE
      DX, which nobody touched, was refused there)."""
      forget_call()
      run.open_log()
      run.open()
      box, _ = run.find("MY CALL")
      run.type_over(box, "KP4/NY4I")
      said = run.press("Save and close")
      if run.is_open():
         capture(run.prefs, run.output / "preferences-kp4.png")
         raise AssertionError("Preferences stayed open, " + repr(said) + ": " + ocr(run.output / "preferences-kp4.png"))
      expect(run.stored("My", "Call") == "KP4/NY4I", "Stored: " + repr(run.stored("My", "Call")))
      return said

   def started_again():
      run.close_if_running()
      title = run.open_log()
      expect(title.endswith("KP4/NY4I"), "The log opened for " + title)
      return title

   if run.step("start", start):
      run.step("nothing-missing", nothing_missing)
      run.step("default-exchanges", lambda: exchanges("exchanges-dl"))
      if exchange_held != EXCHANGE:
         run.step("home-still-warns", home_still_warns)
      if county is None:
         return
      run.step("macro-in-the-list", macro_in_the_list)
      run.step("keyed-dl", keyed("DL", "40"))
      if run.step("another-country-in-preferences", in_preferences):
         run.step("keyed-kp4", keyed("KP4", "20"))
         run.step("message-untouched", lambda: exchanges("exchanges-kp4"))
         if run.step("started-again", started_again):
            run.step("keyed-kp4-after-a-start", keyed("KP4", "15"))


def party_steps(run, phase):
   contest, area, cases = PARTIES[phase]

   def in_state(startup):
      tick_in_state(startup, area, run.output)
      counties = county_box(startup)
      # The first county the list holds, chosen as an operator does.
      run.facts["county"] = next(text for text in counties.walk() if text.strip())
      time.sleep(0.5)

   def start():
      return run.create_log(contest, "NY4I", prepare=in_state, may_warn=True)

   def one(index, text, place, refusal):
      def action():
         select_band_mode(run.main, BANDS[index], "CW", run.journal)
         seen = run.offer(THEY, text, name=text.replace(" ", "-"))
         if refusal is None:
            expect(seen["logged"], text + " was refused: " + repr(seen["said"]))
            expect(place in ("", seen["logged"]["rcvd_qth"]), text + " is logged as " + repr(seen["logged"]["rcvd_qth"]))
         else:
            expect(not seen["logged"], text + " was logged: " + repr(seen["logged"]))
            expect(any(refusal in line for line in seen["said"]) and seen["said"], text + " is refused with " + repr(seen["said"]))
         return seen
      return action

   def what_we_sent():
      """Beside issue 481: the log's own record of what this station sent is its
      county, not the word it received."""
      county = run.facts["county"].split(" - ")[0]
      seen = {"window": run.sent_exchange(), "messages": other_messages(run, "messages"),
         "sent": {row["exchange_received"]: row["exchange_sent"] for row in contacts(run.database())}}
      run.facts["what_we_sent"] = seen
      wrong = {received: sent for received, sent in seen["sent"].items() if county not in sent}
      expect(not wrong, "Received: recorded as sent, with " + repr(seen["window"]) + " on the main window: " + repr(wrong))
      return seen

   if run.step("start", start):
      for index, (text, place, refusal) in enumerate(cases):
         run.step(text, one(index, text, place, refusal))
      run.step("what-we-sent", what_we_sent)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call("NY4I" if phase in PARTIES else "DL/NY4I"))
   return guarded(job, lambda: party_steps(job, phase) if phase in PARTIES else dx_steps(job, *DX_ENTRANT[phase]))
