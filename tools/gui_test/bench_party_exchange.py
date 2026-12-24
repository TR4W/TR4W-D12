"""Issue 557: every QSO party has a default exchange, and the log records what WE sent.

   bench-party-exchange   a new log each: Texas and Arizona in state; Virginia,
                          Pennsylvania and Idaho in state and out of it. The CQ
                          exchange as Alt-P lists it, what one running contact
                          keys, and that contact's exchange_sent, which is never
                          the text received.

What is keyed is read from tr4w.log at trace level; nobody has heard it.
"""

import time

from bench_county import pick_county, tick_in_state
from bench_dx_party import other_messages, seed_call
from bench_enter import ADDED
from bench_parks398 import expect
from fixture_data import contacts
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields

HOME = "NY4I"
# Contest; its area and our county, or None and our place; what W1AW sends; the
# start of the message, and of what is recorded. '#' is the serial number, keyed 001
# (LEADING ZEROS is 3 unless changed) and recorded as 1.
LOGS = (
   ("Texas QSO Party", "TX", "ANDE", "599 CT", "5NN", "599"),
   ("Virginia QSO Party", "VA", "ACC", "12 CT", "#", "1"),
   ("Virginia QSO Party", None, "FL", "12 ACC", "#", "1"),
   ("Pennsylvania QSO Party", "PA", "ADA", "12 CT", "#", "1"),
   ("Pennsylvania QSO Party", None, "WCF", "12 ADA", "#", "1"),
   ("Idaho QSO Party", "ID", "ADA", "599 CT", "5NN", "599"),
   ("Idaho QSO Party", None, "FL", "599 ADA", "5NN", "599"),
   ("Arizona QSO Party", "AZ", "APH", "599 CT", "5NN", "599"),
)


def one(run, contest, area, place, theirs, message, recorded):
   name = contest.split()[0].lower() + ("-in" if area else "-out")

   def county(startup):
      tick_in_state(startup, area, run.output)
      pick_county(startup, startup.child_window(title_re="&?OK", class_name="Button"), area, place, run.journal)

   def action():
      run.start_another()
      seen = {}
      run.facts[name] = seen
      if area:
         seen["title"] = run.create_log(contest, HOME, prepare=county, may_warn=True)
      else:
         seen["title"] = run.create_log(contest, HOME, (place,), may_warn=True)
      seen["window"] = run.sent_exchange()
      seen["message"] = other_messages(run, "messages-" + name).get("CQ CW EXCHANGE")
      call, exchange = entry_fields(run.main)
      run.clear_entry()
      run.take_log_line_count()
      call.type_keys("W1AW")
      run.journal.perform("Enter on W1AW", lambda: call.type_keys("{ENTER}"))
      time.sleep(2.0)
      seen["keyed"] = "".join(match.group(1) for match in map(ADDED.search, run.new_log_lines()) if match)
      exchange.click_input()
      exchange.type_keys("{END}{BACKSPACE 20}" + theirs.replace(" ", "{SPACE}"))
      run.journal.perform("Enter on " + theirs, lambda: exchange.type_keys("{ENTER}"))
      time.sleep(2.0)
      run.expect_answering("Enter on " + theirs)
      rows = [(row["callsign"], row["exchange_received"], row["exchange_sent"]) for row in contacts(run.database())]
      seen["rows"] = rows
      wrong = []
      if (seen["message"] or "").split() != [message, place]:
         wrong.append("the CQ exchange is " + repr(seen["message"]))
      if rows != [("W1AW", theirs, recorded + " " + place)]:
         wrong.append("logged " + repr(rows))
      if not seen["keyed"].startswith("W1AW") or seen["keyed"][4:].split() != [message.replace("#", "001"), place]:
         wrong.append("keyed " + repr(seen["keyed"]))
      expect(not wrong, "; ".join(wrong))
      return seen

   run.step(name, action)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   return guarded(job, lambda: [one(job, *log) for log in LOGS])
