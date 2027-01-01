"""What an RTTY contest sends, as the modem program gets it (issue 464).

   bench-rtty-ru      ARRL RTTY Roundup from Florida: F1, a contact while running and
                      one in search and pounce, all with Enter.
   bench-rtty-wrt     the Weekly RTTY Test: name and state, and no report.

The modem is the STAND-IN fldigi (tools/fake_fldigi) on 127.0.0.1, so each text here is
what TR4W handed over and nothing was transmitted. Every character is also looked up in
the RTTY alphabet: one that is not in it would never reach the other station. A line
break is shown as one \\n: XML makes that of the CR LF that TR4W writes.
"""

import json
import threading
import time

from bench_adif_dx import send_florida
from bench_dx_party import seed_call
from bench_parks398 import expect
from bench_year_sent import band_mode
from contest_forms import set_field
from fixture_data import contacts
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import capture

HOME = "NY4I"
FAKE_PORT = 17363                      # never 7362: a real fldigi may own that
# US teleprinter alphabet (ITA2, US figures): what a 45 baud RTTY signal can carry.
RTTY_ALPHABET = set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 \r\n-?:$!&#'()\"/;,.")
# name of the contest, (its texts: F1, running exchange, QSL, S&P call, S&P exchange)
CONTESTS = {
   "bench-rtty-ru": {"contest": "ARRL RTTY Roundup", "tag": "RU", "sent": "599 FL FL",
      "run": ("W1AW", "599 CT"), "pounce": ("K6XX", "599 CA")},
   "bench-rtty-wrt": {"contest": "Weekly RTTY Test", "tag": "WRT", "sent": "TOM TOM FL FL",
      "run": ("W1AW", "AL CT"), "pounce": ("K6XX", "BOB CA")},
}


class Modem:
   """The stand-in fldigi in this process, keeping each text it was given to send."""

   def __init__(self, output):
      from fake_fldigi import make_server
      self.server = make_server(["--host", "127.0.0.1", "--port", str(FAKE_PORT), "--log", str(output / "fake-fldigi.log")])
      self.texts = []
      answer = self.server.state.call

      def call(method, params):
         if method == "text.add_tx":
            self.texts.append(str(params[0]))
         elif method == "text.add_tx_bytes":
            self.texts.append(bytes(params[0]).decode("latin-1"))
         return answer(method, params)

      self.server.state.call = call
      threading.Thread(target=self.server.serve_forever, daemon=True).start()

   def close(self):
      self.server.shutdown()
      self.server.server_close()

   def take(self, count, timeout=12):
      """The next COUNT texts, without the end-of-message mark each must carry once."""
      deadline = time.monotonic() + timeout
      while time.monotonic() < deadline and len(self.texts) < count:
         time.sleep(0.1)
      time.sleep(1.0)                  # one too many would show here
      taken, self.texts = self.texts, []
      wrong = [text for text in taken if text.count("^r") != 1 or not text.endswith("^r")]
      expect(not wrong, "Not ended once with ^r: " + repr(wrong))
      return [text[:-2] for text in taken]


def steps(run, modem, case):
   sent = []

   def sending(wanted):
      texts = modem.take(len(wanted))
      sent.extend(texts)
      run.facts["sent"] = sent
      expect(texts == wanted, "Sent " + repr(texts) + ", not " + repr(wanted))
      return texts

   def station(startup):
      """FL, and for the Weekly RTTY Test the name, where New Contest asks for them."""
      boxes = [c for c in startup.descendants(class_name="Button") if c.is_visible()
         and c.window_text().replace("&", "").startswith("I send a state")]
      if boxes:
         send_florida(startup, run.journal)
         return
      fields = sorted([c for c in startup.descendants(class_name="Edit") if c.is_visible()], key=lambda c: c.rectangle().top)
      run.facts["new_contest_fields"] = [field.window_text() for field in fields]
      values = ("TOM", "FL")
      for field, value in zip(fields[-len(values):], values):
         set_field(field, value, run.journal)

   def start():
      title = run.create_log(case["contest"], HOME, prepare=station, may_warn=True)
      for _ in range(6):
         if band_mode(run.main)[1] == "DIGI":
            break
         run.main.type_keys("%m")
         time.sleep(0.3)
      for _ in range(12):
         if band_mode(run.main)[0] == "20":
            break
         run.main.type_keys("%b")
         time.sleep(0.3)
      expect(band_mode(run.main) == ("20", "DIGI"), "Not on 20 m digital: " + repr(band_mode(run.main)))
      modem.texts = []
      return title

   def cq():
      call, _ = entry_fields(run.main)
      call.click_input()
      run.journal.perform("F1", lambda: call.type_keys("{F1}"))
      return sending(["\nCQ " + case["tag"] + " NY4I NY4I CQ "])

   def logged(call, count):
      rows = contacts(run.database())
      expect(len(rows) == count and rows[-1]["callsign"] == call, call + " was not logged: " + repr([r["callsign"] for r in rows]))
      kept = {key: rows[-1].get(key) for key in ("mode", "submode", "ext_mode", "exchange_sent", "exchange_received", "rcvd_qth",
         "rcvd_name", "domestic_qth", "qso_points")}
      capture(run.main, run.output / ("logged-" + call.lower() + ".png"))
      return kept

   def running():
      theirs, exchange = case["run"]
      call, received = entry_fields(run.main)
      call.type_keys(theirs)
      run.journal.perform("Enter on the call", lambda: call.type_keys("{ENTER}"))
      texts = sending([theirs + " " + case["sent"] + " " + theirs + " "])
      received.click_input()
      received.type_keys("{END}{BACKSPACE 20}" + exchange, with_spaces=True)
      run.journal.perform("Enter on the exchange", lambda: received.type_keys("{ENTER}"))
      texts += sending(["\n" + theirs + " TU NY4I CQ "])
      return {"texts": texts, "row": logged(theirs, 1)}

   def pouncing():
      theirs, exchange = case["pounce"]
      call, received = entry_fields(run.main)
      call.click_input()
      run.journal.perform("Tab to search and pounce", lambda: call.type_keys("{TAB}"))
      time.sleep(0.8)
      call.click_input()
      call.type_keys(theirs)
      run.journal.perform("Enter on the call", lambda: call.type_keys("{ENTER}"))
      texts = sending(["\nNY4I NY4I "])
      received.click_input()
      received.type_keys("{END}{BACKSPACE 20}" + exchange, with_spaces=True)
      run.journal.perform("Enter on the exchange", lambda: received.type_keys("{ENTER}"))
      texts += sending(["\n" + theirs + " " + case["sent"] + " NY4I "])
      return {"texts": texts, "row": logged(theirs, 2)}

   def alphabet():
      expect(sent, "Nothing was sent")
      wrong = {text: sorted(set(text) - RTTY_ALPHABET) for text in sent if set(text) - RTTY_ALPHABET}
      expect(not wrong, "RTTY cannot send: " + repr(wrong))
      return len(sent)

   if run.step("start", start):
      run.step("cq", cq)
      run.step("running", running)
      run.step("search-and-pounce", pouncing)
      run.step("rtty-alphabet", alphabet)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)

   def change(data):
      seed_call(HOME)(data)
      data["settings"].setdefault("Digital", {}).update({"SelectedEngine": "FLDIGI", "FldigiHost": "127.0.0.1",
         "FldigiPort": FAKE_PORT, "ProgramPath": ""})
   job.seed(change)
   modem = Modem(output)
   try:
      return guarded(job, lambda: steps(job, modem, CONTESTS[phase]))
   finally:
      modem.close()
