"""What Enter does when the operator moves between the call and exchange fields
(issue #451). OBSERVATION ONLY: every case records, it never judges, and a
phase passes unless the driver itself fails or the program dies.

Fixture: a clone of the IARU HF corpus log (an ITU-zone contest, CW and phone),
so the exchange prefill comes from CTY.DAT with no call history: VE3... prefills
zone 4 and VK3... zone 59 (observed), so "the old call's
prefill logged under the new call" is visible. Calls are made up.

Plain Enter is used on purpose. It is safe ONLY because the fixture has no
radio and no keyer (the CPU keyer has no line and keys nothing); the phase
refuses to run otherwise.

WHAT WAS KEYED is read from tr4w.log, at trace level (set before launch):
"CrypticCWString = [...]" and "[AddStringToBuffer] Adding (...)" are the text
handed to the CW buffer. Auto-send characters after the start go through
ActiveCWKeyer.SendChar, which writes no log line; only the
"[CallWindowKeyDownProc] Key pressed" trace shows those keys arrived. Phone
(DVP) sends write no line, so phone sends are not observable here.

Phases (bench-enter-<group>); each case: call A, Enter, the exchange action,
the call action, Enter, Enter, then Escape to reset:
   cq        CW, CQ mode: typed/partial, prefill/partial, typed/erase, bad/partial
   sp        the same four after Tab into S&P
   autosend  AUTO SEND CHARACTER COUNT 2: typed/partial, typed/erase, OPON
   commands  OPON, TXON, TXOFF from an empty call, then each mid-QSO
   dupe      AUTO DUPE ENABLE CQ on: log VK3XQD, then VE3XQD corrected into it
   phone     SSB (Alt-M), CQ then S&P: typed/partial, prefill/partial
   leave     LEAVE CURSOR IN CALL WINDOW on: typed/partial, prefill/partial
   single    LOG WITH SINGLE ENTER on: typed/partial, prefill/partial

Facts go to enter-<group>.json, rewritten after every observation.
"""

import json
import re
import socket
import time

from pywinauto.keyboard import send_keys as _send_keys

from session import capture
from qso_entry import entry_fields
from fixture_data import contacts
from contest_logs import logs_in

SETTLE = 5.0
TYPED = "11"
BAD = "ZZZ"
# The serial-number group runs on the seed's CW Open log (serial + name).
EXCHANGES = {"serial": ("5 BOB", "ZZZ")}
TOOL_WINDOWS = {"Bandmap", "Function keys"}
LOG_LINE = re.compile(r"CrypticCWString|AddStringToBuffer|ProcessReturn|ParametersOkay|CallWindowKeyDownProc\] Key"
   r"|Not enough|dupe|DUPE|Dupe|FlushCW|will not key|OPON|TXON|TXOFF|Calling tPTTVIACAT|Operator|[Ww]arn|[Ee]rror|QSO|Exchange"
   r"|StartSending|AutoSend|autosend|FlushCWBuffer|Escape|AutoCQ|autoCQ|tCleare|CWThreadProc"
   r"|SendCW|TX inhibit|StopCW|RX\] \((TX|RX|TQ|TB|KY)")
ADDED = re.compile(r"\[AddStringToBuffer\] Adding \((.*)\) to CW Buffer")
CRYPTIC = re.compile(r"CrypticCWString = \[(.*)\]")
KEEP_COLUMN = re.compile(r"call|exch|zone|rst|band|mode|serial|name|qth|power|prec|check|section", re.I)

# Escape cases shared by CQ and S&P (call A is "script", the tokens follow).
ESCAPE_CASES = [
   ("a1-while-sending", "script", ["call:VE3XEA", "enter+esc", "wait", "enter", "enter"], None, None),
   ("b-call-idle", "script", ["call:VE3XEB", "esc", "call:VE3XEB", "enter", "enter"], None, None),
   ("c1-exch-typed", "script", ["call:VE3XEC", "enter", "exch:11", "esc", "enter", "enter"], None, None),
   ("c2-exch-prefill", "script", ["call:VE3XED", "enter", "esc", "enter", "enter"], None, None),
   ("c3-exch-empty", "script", ["call:VE3XEE", "enter", "clearexch", "esc", "enter", "enter"], None, None),
   ("d1-call-typed", "script", ["call:VE3XEJ", "enter", "exch:11", "clickcall", "esc", "enter", "enter"], None, None),
   ("d2-call-prefill", "script", ["call:VE3XEK", "enter", "clickcall", "esc", "enter", "enter"], None, None),
   ("d3-call-empty", "script", ["call:VE3XEL", "enter", "clearexch", "clickcall", "esc", "enter", "enter"],
      None, None),
   ("e-three-escapes", "script", ["call:VE3XEM", "enter", "exch:11", "esc", "esc", "esc", "enter"], None, None),
]

# group -> (Preferences changes, set-up keys, cases). A case is
# (label, call A, exchange action, call action, call B).
CASES = {
   "cq": ([], [], [
      ("1-typed-partial", "VE3XQA", "typed", "partial", "VK3XQA"),
      ("2-prefill-partial", "VE3XQB", "prefill", "partial", "VK3XQB"),
      ("4-typed-erase", "VE3XQC", "typed", "erase", "VK3XQE"),
      ("5-bad-partial", "VE3XQF", "bad", "partial", "VK3XQF")]),
   "sp": ([], ["sp"], [
      ("3a-typed-partial", "VE3XRA", "typed", "partial", "VK3XRA"),
      ("3b-prefill-partial", "VE3XRB", "prefill", "partial", "VK3XRB"),
      ("4-typed-erase", "VE3XRC", "typed", "erase", "VK3XRE"),
      ("5-bad-partial", "VE3XRF", "bad", "partial", "VK3XRF")]),
   "autosend": ([("AUTO SEND CHARACTER COUNT", "2")], [], [
      ("6a-typed-partial", "VE3XSA", "typed", "partial", "VK3XSA"),
      ("6b-typed-erase", "VE3XSC", "typed", "erase", "VK3XSE"),
      ("7-opon-empty", "", "command", "OPON", ""),
      ("7-opon-midqso", "VE3XSG", "typed", "command", "OPON")]),
   "commands": ([], [], [
      ("7-opon-empty", "", "command", "OPON", ""),
      ("7-txon-empty", "", "command", "TXON", ""),
      ("7-txoff-empty", "", "command", "TXOFF", ""),
      ("7-opon-midqso", "VE3XTA", "typed", "command", "OPON"),
      ("7-txon-midqso", "VE3XTB", "typed", "command", "TXON"),
      ("7-txoff-midqso", "VE3XTC", "typed", "command", "TXOFF")]),
   "dupe": ([("AUTO DUPE ENABLE CQ", 1)], [], [
      ("8-log-target", "VK3XQD", "prefill", "none", ""),
      ("8-typed-into-dupe", "VE3XQD", "typed", "partial", "VK3XQD")]),
   "phone": ([], ["phone"], [
      ("9-cq-typed-partial", "VE3XUA", "typed", "partial", "VK3XUA"),
      ("9-cq-prefill-partial", "VE3XUB", "prefill", "partial", "VK3XUB"),
      ("sp", None, None, None, None),
      ("9-sp-typed-partial", "VE3XUC", "typed", "partial", "VK3XUC"),
      ("9-sp-prefill-partial", "VE3XUD", "prefill", "partial", "VK3XUD")]),
   # CW Open (seed log): an exchange with no serial does not parse there.
   "serial": ([], [], [
      ("5-typed-partial", "K1XQA", "typed", "partial", "K2XQA"),
      ("5-bad-partial", "K1XQB", "bad", "partial", "K2XQB"),
      ("5-bad-unchanged", "K1XQC", "bad", "partial", "K1XQC")]),
   # Re-check: does auto-send start on the first call typed after OPON's window?
   "recheck": ([("AUTO SEND CHARACTER COUNT", "2")], [], [
      ("6c-before-opon", "VE3XYA", "typed", "partial", "VK3XYA"),
      ("7-opon-empty", "", "command", "OPON", ""),
      ("6d-after-opon", "VE3XYB", "typed", "partial", "VK3XYB"),
      ("6e-next", "VE3XYC", "typed", "partial", "VK3XYC")]),
   # Escape (NY4I 2026-12-10): scripted cases, see run_script. Escape_proc's
   # CW branches: still sending -> flush and exit; exchange window active ->
   # clear the exchange; call present -> clear call and the sent flags;
   # exchange present -> clear it; S&P with no call -> maybe back to CQ.
   "escape-cq": ([], [], ESCAPE_CASES + [
      ("a2-cq-message", "script", ["f1+esc", "wait", "enter"], None, None),
      ("g-autocq", "script", ["autocq", "key:{F1}", "wait", "esc", "wait"], None, None),
      ("h-opon-prompt", "script", ["call:OPON", "enter", "esc", "call:VE3XEH", "enter", "enter"], None, None)]),
   "escape-sp": ([], ["sp"], ESCAPE_CASES),
   "escape-autosend": ([("AUTO SEND CHARACTER COUNT", "2")], [], [
      ("f1-autosend-typing", "script", ["call+esc:VE3XEF", "wait", "enter", "enter"], None, None),
      ("f2-autosend-then-idle-esc", "script", ["call:VE3XEG", "wait", "esc", "call:VE3XEG", "wait",
         "enter", "enter"], None, None)]),
   "leave": ([("LEAVE CURSOR IN CALL WINDOW", 1)], [], [
      ("10-leave-typed-partial", "VE3XVA", "typed", "partial", "VK3XVA"),
      ("10-leave-prefill-partial", "VE3XVB", "prefill", "partial", "VK3XVB")]),
   "single": ([("LOG WITH SINGLE ENTER", 1)], [], [
      ("10-single-typed-partial", "VE3XWA", "typed", "partial", "VK3XWA"),
      ("10-single-prefill-partial", "VE3XWB", "prefill", "partial", "VK3XWB")]),
}

# LIVE K4 GROUPS (bench-enter-k4-*): the same cases with REAL keying, CW by CAT
# on the K4, which must be in TX TEST. Opt-in only (run_suite.OPT_IN_CASES),
# settings from k4_fixture.py. k4_gate() runs before EVERY action of every
# case; the whole run aborts if the K4 does not report TX test (TS1).
K4_CASES = {
   "k4-cq": ([], [], [
      ("k4-2-prefill-partial", "VE3XKB", "prefill", "partial", "VK3XKB"),
      ("k4-1-typed-partial", "VE3XKA", "typed", "partial", "VK3XKA"),
      ("k4-4-typed-erase", "VE3XKC", "typed", "erase", "VK3XKE")]),
   "k4-sp": ([], ["sp"], [
      ("k4-3b-prefill-partial", "VE3XLB", "prefill", "partial", "VK3XLB"),
      ("k4-3a-typed-partial", "VE3XLA", "typed", "partial", "VK3XLA"),
      ("k4-4-typed-erase", "VE3XLC", "typed", "erase", "VK3XLE")]),
   "k4-escape": ([], [], [
      ("k4-a1-enter-esc-0.6", "script", ["call:VE3XMA", "enter+esc:0.6", "wait", "enter", "enter"], None, None),
      ("k4-a1-enter-esc-2.0", "script", ["call:VE3XMB", "enter+esc:2.0", "wait", "enter", "enter"], None, None),
      ("k4-a2-f1-esc-0.8", "script", ["f1+esc:0.8", "wait", "enter"], None, None),
      ("k4-a2-f1-esc-3.0", "script", ["f1+esc:3.0", "wait", "esc"], None, None),
      ("k4-c1-exch-esc", "script", ["call:VE3XMC", "enter", "exch:11", "esc", "enter", "enter"], None, None)]),
   "k4-autosend": ([("AUTO SEND CHARACTER COUNT", "2")], [], [
      ("k4-6a-typed-partial", "VE3XNA", "typed", "partial", "VK3XNA"),
      ("k4-6b-typed-erase", "VE3XNC", "typed", "erase", "VK3XNE"),
      ("k4-f1-autosend-esc", "script", ["call+esc:VE3XNF", "wait", "enter", "enter"], None, None)]),
   # TXON keys PTT through CAT and then falls through into Enter (keys
   # "TXON 599 0", observed without a radio). Always followed by TXOFF in a
   # finally (run_case_k4_txon).
   "k4-txon": ([], [], [("k4-7-txon-txoff", "txon", None, None, None)]),
}
CASES.update(K4_CASES)


# The radio of the run's own settings (prepare_settings), and the simulator that
# answers for it when that is this computer. The gate asks no other address.
K4_ADDRESS = None
SIM = None


class K4Gate:
   """The bench_k4 TX-test gate, applied before every keystroke that can key
   (everything but Escape). The start is bench_k4's own test, unchanged:
   wait_for_log(TX_TEST_LOG). Before each keystroke it then ASKS THE RADIO,
   on a connection of its own (the K4 takes more than one): "TS;" must answer
   TS1. TR4W asks only once, at connect, so its log cannot stay fresh. Also:
   no "[TX inhibit] OFF" in the log, and the displayed mode is CW. Any miss,
   no answer included, raises, which ends the phase: the whole run aborts."""

   def __init__(self, root, run_name, main, journal):
      from bench_k4 import CONNECTED, TX_TEST_LOG, wait_for_log
      self.main, self.log = main, root / "runs" / run_name / "tr4w.log"
      if not journal.perform("wait for K4 connect", lambda: wait_for_log(root, run_name, CONNECTED, 45)):
         raise AssertionError("ABORTED: the K4 link did not report connected within 45 s")
      if not journal.perform("K4 TX test gate (TS1)", lambda: wait_for_log(root, run_name, TX_TEST_LOG, 20)):
         raise AssertionError("ABORTED: the K4 did not report TX test (no TS1 log line); nothing sent")
      self.offset = 0
      self.link = socket.create_connection(K4_ADDRESS, timeout=3)
      self.check("start")

   def read(self):
      with self.log.open("rb") as stream:
         stream.seek(self.offset)
         chunk = stream.read()
      self.offset += len(chunk)
      for line in chunk.replace(b"\0", b"").decode("latin-1").splitlines():
         if "[TX inhibit] OFF" in line:
            raise AssertionError("ABORTED: the K4 stopped reporting TX test: " + line)

   def ask_radio(self, where):
      answer = b""
      try:
         self.link.sendall(b"TS;")
         while not re.search(rb"TS[01];", answer):
            chunk = self.link.recv(256)
            if not chunk:
               break
            answer += chunk
      except OSError as error:
         raise AssertionError("ABORTED before " + where + ": the K4 did not answer TS; " + str(error))
      replies = re.findall(rb"TS[01];", answer)
      if not replies or replies[-1] != b"TS1;":
         raise AssertionError("ABORTED before " + where + ": the K4 does not report TX test " + repr(answer))

   def check(self, where):
      self.read()
      self.ask_radio(where)
      from bench_k4 import texts
      modes = [row["text"] for row in texts(self.main) if re.fullmatch(r"\s*\d{1,3}(CW|SSB|DIGI?|FM|AM)\s*", row["text"])]
      if not any(text.strip().endswith("CW") for text in modes):
         raise AssertionError("ABORTED before " + where + ": the displayed mode is not CW " + repr(modes))


GATE = None


def send_keys(keys, **options):
   """Every keystroke of this driver. With a K4 gate set, everything except a
   bare Escape (which only ever stops sending) passes the gate first."""
   if GATE is not None and keys.replace("{ESC}", "") != "":
      GATE.check(keys)
   _send_keys(keys, **options)


def prepare_settings(run_folder, phase="", output=None):
   """Before launch: trace level, so the auto-send key trace and the K4's
   wire replies are written. Only the k4 groups may carry a radio; with one at
   127.0.0.1 the simulated K4 (k4_sim.py) is started, its frames in OUTPUT."""
   global K4_ADDRESS, SIM
   path = run_folder / "tr4w.json"
   settings = json.loads(path.read_text(encoding="utf-8-sig"))
   if phase.startswith("bench-enter-k4-"):
      radios = settings.get("radios") or []
      if len(radios) != 1 or radios[0].get("registryId") != "K4" or settings.get("keyers"):
         raise RuntimeError("K4 groups need exactly one K4 radio and no keyer (k4_fixture.py)")
      K4_ADDRESS = (radios[0]["ipAddress"], int(radios[0]["tcpPort"]))
      if K4_ADDRESS[0] == "127.0.0.1":
         from k4_sim import K4Sim
         SIM = K4Sim(K4_ADDRESS[1], output / "k4sim-frames.jsonl")
   elif settings.get("radios") or settings.get("keyers"):
      raise RuntimeError("Plain Enter needs a fixture with no radio and no keyer")
   settings.setdefault("settings", {}).setdefault("Log", {})["DebugLevel"] = "llTrace"
   path.write_text(json.dumps(settings, indent=3), encoding="utf-8")


class Observer:
   def __init__(self, app, main, database, log, output, group, journal):
      self.app, self.main, self.database, self.log = app, main, database, log
      self.output, self.group, self.journal = output, group, journal
      self.offset = log.stat().st_size
      self.rows_seen = len(contacts(database))
      self.texts = set()
      self.shots = 0
      self.facts = {"group": group, "settle_seconds": SETTLE, "setup": [], "cases": []}

   def save(self):
      (self.output / ("enter-" + self.group + ".json")).write_text(
         json.dumps(self.facts, indent=3, default=str), encoding="utf-8")

   def log_slice(self):
      data = self.log.read_bytes()
      chunk, self.offset = data[self.offset:], len(data)
      lines = chunk.replace(b"\0", b"").decode("latin-1").splitlines()
      # Keep the UTC time stamp (the first field): on the K4 the interval from
      # SendCW to the abort and the radio's own replies is the evidence.
      picked = [line[:24] + " " + line.split(" - ", 1)[-1] for line in lines if LOG_LINE.search(line)]
      added = [m.group(1) for line in lines for m in [ADDED.search(line)] if m]
      cryptic = [m.group(1) for line in lines for m in [CRYPTIC.search(line)] if m]
      return {"cw_buffer_text": "".join(added), "cryptic_strings": cryptic, "lines": picked[-80:]}

   def new_rows(self):
      rows = contacts(self.database)
      fresh, self.rows_seen = rows[self.rows_seen:], len(rows)
      return [{key: value for key, value in row.items() if KEEP_COLUMN.search(key) and value not in (None, "")}
         for row in fresh]

   def windows(self):
      shown = []
      for window in self.app.windows():
         if window.is_visible() and window.handle != self.main.handle:
            texts = [c.window_text() for c in window.descendants() if c.window_text().strip()][:20]
            entry = {"title": window.window_text(), "class": window.class_name(), "texts": texts}
            if entry["title"] not in TOOL_WINDOWS:
               # A dialog's labels are often windowless TLabels: read them by OCR.
               entry["ocr"] = self.read_window(window)
            shown.append(entry)
      return shown

   def read_window(self, window):
      from input_ui import ocr
      self.shots += 1
      path = self.output / ("window-" + str(self.shots) + ".png")
      try:
         capture(window, path)
         return {"screenshot": path.name, "text": ocr(path)}
      except Exception as error:
         return {"error": repr(error)}

   def observe(self, case, step, settle=SETTLE):
      time.sleep(settle)
      from preferences_audit import focus_info
      call, exchange = entry_fields(self.main)
      focus = focus_info(self.main).get("handle")
      texts = [c.window_text() for c in self.main.descendants() if c.is_visible() and c.window_text().strip()]
      fresh = [text for text in texts if text not in self.texts]
      self.texts = set(texts)
      mode = "SP" if "SP" in texts else ("CQ" if "CQ" in texts else "?")
      fact = {"step": step, "op_mode": mode, "call": call.window_text(), "exchange": exchange.window_text(),
         "focus": "call" if focus == call.handle else ("exchange" if focus == exchange.handle else str(focus)),
         "new_texts": fresh, "logged": self.new_rows(), "log": self.log_slice(), "other_windows": self.windows()}
      case["steps"].append(fact)
      self.save()
      self.journal.perform(case["label"] + " " + step + ": call=" + fact["call"] + " exch=" + fact["exchange"] +
         " focus=" + fact["focus"] + " logged=" + str(len(fact["logged"])), lambda: None)
      return fact


def click(control):
   control.click_input()
   time.sleep(0.3)


def clear_to_end(control):
   click(control)
   send_keys("{END}" + "{BACKSPACE}" * (len(control.window_text()) + 2))


def type_text(text):
   send_keys(text, with_spaces=True, pause=0.08)


def dismiss_other_windows(observer, case):
   for window in observer.app.windows():
      if window.is_visible() and window.handle != observer.main.handle and window.class_name() in ("#32770", "Window", "TForm") \
            and window.is_enabled():
         observer.journal.perform("Escape on " + window.window_text(), lambda: window.type_keys("{ESC}"))
         case["dismissed"].append(window.window_text())


def reset(observer, case):
   call, exchange = entry_fields(observer.main)
   dismiss_other_windows(observer, case)
   click(call)
   send_keys("{ESC}{ESC}{ESC}")
   time.sleep(1.0)
   call, exchange = entry_fields(observer.main)
   if call.window_text() or exchange.window_text():
      clear_to_end(exchange)
      clear_to_end(call)
   observer.observe(case, "9-reset", settle=1.0)


def op_mode(main):
   """The op-mode panel's caption: exactly "CQ" or "SP" among the captions."""
   texts = {c.window_text() for c in main.descendants() if c.is_visible()}
   return "SP" if "SP" in texts else ("CQ" if "CQ" in texts else "?")


def set_up(app, main, observer, keys, journal):
   call, _ = entry_fields(main)
   for key in keys:
      click(call)
      if key == "sp":
         journal.perform("Tab into S&P", lambda: send_keys("{TAB}"))
      elif key == "phone":
         # OBSERVED 2026-12-10: one Alt-M from CW gives DIGI, not phone. Press
         # until the band/mode caption (e.g. "160SSB") says SSB, at most 3 times.
         for _ in range(3):
            journal.perform("Alt-M", lambda: send_keys("%m"))
            time.sleep(1.0)
            captions = [c.window_text() for c in main.descendants() if c.is_visible()]
            observer.facts["setup"].append({"alt_m_caption": [t for t in captions
               if re.match(r"^\d+[A-Z]{2,}$", t.strip())]})
            # Band captions can carry a leading space (bench_search); strip it.
            if any(re.match(r"^\d+SSB$", t.strip()) for t in captions):
               break
         else:
            raise RuntimeError("Alt-M did not reach SSB")
      time.sleep(1.0)
      observer.facts["setup"].append({"key": key, "texts": [c.window_text() for c in main.descendants()
         if c.is_visible() and c.window_text().strip()]})
   observer.save()


def apply_preferences(app, main, changes, output, journal, facts):
   if not changes:
      return
   from bench_preferences import search_control, write_value
   journal.perform("open Preferences", lambda: main.type_keys("^j"))
   prefs = app.window(title="TR4W Preferences")
   prefs.wait("visible enabled", timeout=10)
   for term, value in changes:
      control, observation = search_control(prefs, term, output, journal)
      write_value(control, observation, value, journal)
      facts["setup"].append({"preference": term, "before": observation["value"], "after": value})
   journal.perform("save and close", lambda: prefs.child_window(title="Save and close").click_input())
   prefs.wait_not("visible", timeout=10)
   time.sleep(1.0)


def run_script(observer, label, tokens):
   """A scripted case (the Escape groups): each token is one operator action
   followed by an observation. "+esc" tokens press Escape 0.6 s after the
   action, while the CPU keyer's CW thread is still playing the message."""
   case = {"label": label, "call_a": "", "exchange_action": "script", "call_action": " ".join(tokens),
      "call_b": "", "steps": [], "dismissed": []}
   observer.facts["cases"].append(case)
   observer.observe(case, "00-start", settle=0.5)
   for number, token in enumerate(tokens, 1):
      name = "{:02d}-{}".format(number, token)
      verb, _, argument = token.partition(":")
      call, exchange = entry_fields(observer.main)
      settle = SETTLE
      if verb == "call":
         click(call)
         type_text(argument)
         settle = 1.0
      elif verb == "call+esc":
         click(call)
         type_text(argument)
         send_keys("{ESC}")
         settle = 1.5
      elif verb == "enter":
         send_keys("{ENTER}")
      elif verb == "enter+esc":
         send_keys("{ENTER}")
         time.sleep(float(argument or 0.6))
         send_keys("{ESC}")
         settle = 1.5
      elif verb == "f1+esc":
         send_keys("{F1}")
         time.sleep(float(argument or 0.8))
         send_keys("{ESC}")
         settle = 1.5
      elif verb == "esc":
         send_keys("{ESC}")
         settle = 1.5
      elif verb == "exch":
         clear_to_end(exchange)
         type_text(argument)
         settle = 1.0
      elif verb == "clearexch":
         clear_to_end(exchange)
         settle = 1.0
      elif verb == "clickcall":
         click(call)
         send_keys("{END}")
         settle = 1.0
      elif verb == "clickexch":
         click(exchange)
         send_keys("{END}")
         settle = 1.0
      elif verb == "autocq":
         send_keys("%q")
         settle = 2.0
      elif verb == "key":
         send_keys(argument)
         settle = 2.0
      elif verb == "wait":
         pass
      else:
         raise RuntimeError("Unknown script token " + token)
      observer.observe(case, name, settle=settle)
   reset(observer, case)


def run_case(observer, label, call_a, exchange_action, call_action, call_b):
   if call_a == "script":
      run_script(observer, label, exchange_action)
      return
   if call_a == "txon":
      run_txon(observer, label)
      return
   case = {"label": label, "call_a": call_a, "exchange_action": exchange_action, "call_action": call_action,
      "call_b": call_b, "steps": [], "dismissed": []}
   observer.facts["cases"].append(case)
   main = observer.main
   call, exchange = entry_fields(main)
   observer.observe(case, "0-start", settle=0.5)
   if exchange_action == "command" and not call_a:
      click(call)
      type_text(call_action)
      observer.observe(case, "1-command-typed", settle=0.5)
      send_keys("{ENTER}")
      observer.observe(case, "2-enter")
      dismiss_other_windows(observer, case)
      observer.observe(case, "3-after-dismiss", settle=1.0)
      reset(observer, case)
      return
   click(call)
   type_text(call_a)
   observer.observe(case, "1-call-typed", settle=1.0)
   send_keys("{ENTER}")
   observer.observe(case, "2-first-enter")
   if call_action == "none":
      send_keys("{ENTER}")
      observer.observe(case, "3-enter")
      reset(observer, case)
      return
   call, exchange = entry_fields(main)
   if exchange_action in ("typed", "bad"):
      clear_to_end(exchange)
      typed, bad = EXCHANGES.get(observer.group, (TYPED, BAD))
      type_text(typed if exchange_action == "typed" else bad)
      observer.observe(case, "3-exchange-typed", settle=1.0)
   call, exchange = entry_fields(main)
   if call_action == "partial":
      # Replace the first character that differs, as an operator would. With
      # no difference the operator only clicks back into the call field.
      index = next((i for i, (a, b) in enumerate(zip(call_a, call_b)) if a != b), None)
      click(call)
      if index is not None:
         send_keys("{HOME}" + "{RIGHT}" * index + "{DELETE}")
         type_text(call_b[index])
   elif call_action == "erase":
      clear_to_end(call)
      type_text(call_b)
   elif call_action == "command":
      clear_to_end(call)
      type_text(call_b)
   observer.observe(case, "4-call-changed", settle=1.5)
   send_keys("{ENTER}")
   observer.observe(case, "5-enter")
   send_keys("{ENTER}")
   observer.observe(case, "6-second-enter")
   reset(observer, case)


def try_capture(window, path, observer):
   # The clock and the CW thread repaint the main window; an unstable frame
   # is not an observation failure, so it is recorded instead of raised.
   try:
      capture(window, path)
   except RuntimeError as error:
      observer.facts.setdefault("capture_errors", []).append(path.name + ": " + str(error))


def check(app, main, root, run_name, output, journal, phase):
   group = phase[len("bench-enter-"):]
   if group not in CASES:
      raise RuntimeError("Unknown phase " + phase)
   run = root / "runs" / run_name
   databases = list(logs_in(run, "*.db"))
   if len(databases) != 1:
      raise RuntimeError("Expected one contest log in " + str(run))
   changes, keys, cases = CASES[group]
   if SIM is None:
      observer = Observer(app, main, databases[0], run / "tr4w.log", output, group, journal)
   else:
      from bench_arrl10 import SimObserver
      observer = SimObserver(app, main, databases[0], run / "tr4w.log", output, group, journal, record=SIM.record_path)
   global GATE
   GATE = K4Gate(root, run_name, main, journal) if group in K4_CASES else None
   try:
      dismiss_other_windows(observer, {"dismissed": observer.facts.setdefault("startup_dismissed", [])})
      apply_preferences(app, main, changes, output, journal, observer.facts)
      set_up(app, main, observer, keys, journal)
      try_capture(main, output / "start.png", observer)
      want_sp = "sp" in keys
      for label, call_a, exchange_action, call_action, call_b in cases:
         if call_a is None:
            want_sp = want_sp or label == "sp"
            set_up(app, main, observer, [label], journal)
            continue
         # OBSERVED 2026-12-10: Enter on an empty call in S&P keys the CQ message
         # and returns to CQ mode, so each S&P case re-enters S&P. Tab only when
         # the op-mode caption says CQ: Tab in S&P does something else (ProcessTAB).
         if want_sp and op_mode(main) == "CQ":
            set_up(app, main, observer, ["sp"], journal)
         run_case(observer, label, call_a, exchange_action, call_action, call_b)
      try_capture(main, output / "end.png", observer)
   finally:
      if GATE is not None:
         # Whatever happened, stop any CW in progress (Escape -> the K4's
         # StopCW, 'KY <04>;RX;') before the program is closed.
         _send_keys("{ESC}{ESC}")
         time.sleep(1.0)
         observer.facts["final_escape"] = observer.log_slice()
      observer.save()
   # CW typed while the link is down is never sent, so a dropped link is no observation.
   dropped = 0 if SIM is None else observer.log.read_bytes().count(b"treating the link as down")
   failures = ["TR4W dropped the link to the simulated K4 " + str(dropped) + " times"] if dropped else []
   return {"passed": not failures, "failures": failures, "note": "Observation only; facts in enter-" + group + ".json"}


def run_txon(observer, label):
   """TXON keys PTT through CAT, then (observed without a radio) falls through
   into Enter and keys 'TXON 599 0'. TXOFF ALWAYS follows, in a finally, and
   then Escape. Only ever reached through the K4 gate."""
   case = {"label": label, "call_a": "TXON", "exchange_action": "txon", "call_action": "TXOFF in finally",
      "call_b": "", "steps": [], "dismissed": []}
   observer.facts["cases"].append(case)
   call, _ = entry_fields(observer.main)
   observer.observe(case, "0-start", settle=0.5)
   try:
      click(call)
      type_text("TXON")
      send_keys("{ENTER}")
      observer.observe(case, "1-txon-enter", settle=3.0)
   finally:
      _send_keys("{ESC}")
      time.sleep(0.5)
      call, _ = entry_fields(observer.main)
      call.click_input()
      _send_keys("{END}" + "{BACKSPACE}" * 12)
      # TXOFF is a release: deliberately NOT gated, so it is sent even after
      # an abort. It too falls through and keys 'TXOFF 599 0' (Escape follows).
      _send_keys("TXOFF{ENTER}", with_spaces=True, pause=0.08)
      time.sleep(0.6)
      _send_keys("{ESC}{ESC}")
      observer.observe(case, "2-txoff-enter-esc", settle=3.0)
   reset(observer, case)
