"""Issue 509: a refused Sweepstakes exchange says what is wrong with it.

A new ARRL Sweepstakes CW log for NY4I; one call and three exchanges it cannot
take. Each is sent with Ctrl+Enter (the entry step without CW) and again with
Enter. Nothing may be logged, the message must stand on the main window, and the
cursor must be right after the word that is wrong. Then a good one is logged.
There is no radio and no keyer, so Enter keys nothing.
"""

from contextlib import closing
import sqlite3
import time

from PIL import ImageGrab
from pywinauto.timings import wait_until

from bench_parks398 import expect
from contest_logs import logs_in
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields

EM_GETSEL = 0x00B0
STATION, WORKED = "NY4I", "W1AW"
SECTION = "Invalid ARRL Section (%s not in arrlsect.dom)"
# The exchange, the message, and the word the cursor must stand after.
REFUSED = (("59A DP1 80", SECTION % "DP1", "DP1"), ("59A DX 80", SECTION % "DX", "DX"),
   ("A 92 WCF", "Missing serial number", None))
GOOD = "28A WCF 92"


def caret(edit):
   """(start, end) of the edit's selection; both are the cursor when nothing is selected."""
   packed = edit.send_message(EM_GETSEL, 0, 0)
   return packed & 0xFFFF, (packed >> 16) & 0xFFFF


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   entry = {}

   def count():
      database, = logs_in(job.run)
      with closing(sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)) as connection:
         return connection.execute("SELECT count(*) FROM qso WHERE deleted = 0").fetchone()[0]

   def start():
      title = job.create_log("ARRL Sweepstakes Contest, CW", STATION, ("A", "85", "CT"), may_warn=True)
      entry["call"], entry["exchange"] = entry_fields(job.main)
      call = entry["call"]
      job.journal.perform("click the call field", call.click_input)
      journal.perform("type " + WORKED, lambda: call.type_keys(WORKED))
      journal.perform("to the exchange without CW", lambda: call.type_keys("^{ENTER}"))
      time.sleep(0.5)
      return title

   def complete():
      """Precedence, check and section are all this contest sends, and all three were given."""
      expect(not job.readiness, "TR4W says at startup: " + job.readiness)

   def refused(text, message, word, key):
      def action():
         exchange = entry["exchange"]
         exchange.set_focus()
         exchange.set_edit_text("")
         before = job.texts().values()
         expect(not any(message in shown for shown in before), "The message was up already: " + message)
         job.type_over(exchange, text)
         journal.perform("submit " + text + " with " + key, lambda: exchange.type_keys(key))
         said = job.wait_text(message)
         at = caret(exchange)
         # The whole screen: focusing the window for a capture could move the cursor.
         ImageGrab.grab().save(output / (text.replace(" ", "-") + ("-enter.png" if key == "{ENTER}" else ".png")))
         expect(count() == 0, "A refused exchange was logged: " + text)
         expect(entry["call"].window_text() == WORKED and exchange.window_text() == text,
            "The entry changed: " + repr((entry["call"].window_text(), exchange.window_text())))
         if word is not None:
            place = text.index(word) + len(word)
            expect(at == (place, place), "The cursor is at " + repr(at) + ", not after " + word)
         return {"said": said, "cursor": at}
      return action

   def empty():
      """The first Ctrl+Enter on an empty exchange says nothing new (issue 292)."""
      exchange = entry["exchange"]
      exchange.set_focus()
      exchange.set_edit_text("")
      time.sleep(0.5)
      before = set(job.texts().values())
      journal.perform("submit an empty exchange", lambda: exchange.type_keys("^{ENTER}"))
      time.sleep(1.0)
      new = [text for text in job.texts().values() if text not in before]
      expect(not any("not understood" in text or "Missing" in text or "Invalid" in text for text in new),
         "An empty exchange brought up " + repr(new))
      expect(count() == 0, "An empty exchange was logged")
      return new

   def good():
      exchange = entry["exchange"]
      exchange.set_focus()
      job.type_over(exchange, GOOD)
      journal.perform("submit " + GOOD, lambda: exchange.type_keys("^{ENTER}"))
      if entry["call"].window_text():
         journal.perform("complete the CQ entry without CW", lambda: exchange.type_keys("^{ENTER}"))
      wait_until(5, 0.2, lambda: count() == 1)
      expect(not entry["call"].window_text() and not exchange.window_text(), "The entry did not clear")
      return "logged"

   def steps():
      if not job.step("start", start):
         return
      job.step("nothing-missing", complete)
      job.step("empty", empty)
      for key, name in (("^{ENTER}", "ctrl-enter"), ("{ENTER}", "enter")):
         for text, message, word in REFUSED:
            job.step(name + " " + text, refused(text, message, word, key))
      job.step("good", good)

   return guarded(job, steps)
