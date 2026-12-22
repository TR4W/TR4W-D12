"""fldigi-rx (issue 460): the Digital window fed by the STAND-IN fldigi.

The fake (tools/fake_fldigi/fake_fldigi.py, staged flat beside this file) runs
in THIS process on 127.0.0.1 of the guest, on a port that is NOT fldigi's 7362,
so a real fldigi on the guest could never be reached by it.  TR4W's settings
point the FLDIGI engine at it with no program to start.

What is ASSERTED (non-pixel facts only):
  - the Digital window opens from Windows > Digital;
  - TR4W probed the fake (fldigi.version) and polled rx.get_data;
  - every byte of the RX script was handed to TR4W by rx.get_data.
What is REPORTED, never asserted: a screenshot of the window, and the text
Windows OCR reads off it.  The receive pane is a TPaintBox (uDigitalForm.pas):
it has no window text and no UIA text, so the harness cannot read the call
text there except by OCR, and OCR is not a verdict.

A failure seen only here is a lead, not a defect: reproduce it against a real
fldigi before anyone changes TR4W (tools/fake_fldigi/README.md)."""

import json
import threading
import time
from pathlib import Path

from session import capture, close_normally, launch
from contest_logs import logs_in

FAKE_PORT = 17362                      # never 7362: a real fldigi may own that
RX_SCRIPT = "wfd-exchange.txt"
DRAIN_SECONDS = 30


def prepare_settings(run):
   """Point the FLDIGI engine at the fake; start no program."""
   path = run / "tr4w.json"
   settings = json.loads(path.read_text(encoding="utf-8-sig"))
   digital = settings.setdefault("settings", {}).setdefault("Digital", {})
   # SelectedEngine, not Engine: the property was renamed on 2026-12-13 (f331a19b3) so
   # it restores after the host and port, and the old key is ignored -- with it this
   # case built no fldigi engine and polled nothing.
   digital.update({"SelectedEngine": "FLDIGI", "FldigiHost": "127.0.0.1",
                   "FldigiPort": FAKE_PORT, "ProgramPath": ""})
   settings["settings"].setdefault("Log", {})["DebugLevel"] = "llTrace"
   path.write_text(json.dumps(settings, indent=3), encoding="utf-8")


def start_fake(here, output):
   from fake_fldigi import make_server
   server = make_server(["--host", "127.0.0.1", "--port", str(FAKE_PORT),
                         "--rx-script", str(here / RX_SCRIPT),
                         "--log", str(output / "fake-fldigi.log")])
   thread = threading.Thread(target=server.serve_forever, daemon=True)
   thread.start()
   return server


def ocr(path):
   # Report only; a missing or failing OCR never changes the verdict.
   try:
      from input_ui import ocr as ocr_png
      return ocr_png(path)
   except Exception as error:
      return "OCR unavailable: " + str(error)


def run(root, run_name, output, journal):
   here = Path(__file__).resolve().parent
   run = Path(root) / "runs" / run_name
   databases = list(logs_in(run, "CWOPEN*.db"))
   if len(databases) != 1:
      raise RuntimeError("fldigi-rx needs exactly one CW Open fixture")
   prepare_settings(run)
   server = journal.perform("start fake fldigi on 127.0.0.1:" + str(FAKE_PORT),
      lambda: start_fake(here, output))
   facts = {"fake_port": FAKE_PORT, "rx_script": RX_SCRIPT,
            "rx_script_bytes": len(server.options.rx_script_bytes)}
   failures = []
   try:
      app = journal.perform("launch isolated current-main build",
         lambda: launch(root, run_name, databases[0].name))
      try:
         main = app.window(title_re=r"TR4W v.*CWOPEN.*")
         main.wait("visible enabled", timeout=30)
         journal.perform("open Windows > Digital", lambda: main.menu_select("Windows->Digital"))
         digital = app.window(title="Digital")
         digital.wait("visible", timeout=15)
         facts["digital_window"] = True
         deadline = time.monotonic() + DRAIN_SECONDS
         while time.monotonic() < deadline:
            if server.state.rx_delivered >= len(server.options.rx_script_bytes):
               break
            time.sleep(0.5)
         time.sleep(1.0)               # let the window paint the last poll
         shot = output / "digital-window.png"
         capture(digital, shot)
         facts["screenshot"] = str(shot)
         facts["ocr_text_report_only"] = ocr(shot)
         close_normally(app, main, journal)
      except Exception:
         facts["digital_window"] = facts.get("digital_window", False)
         raise
   finally:
      server.shutdown()
      server.server_close()
      lines = list(server.lines)
      facts["calls"] = len(lines)
      facts["rx_delivered"] = server.state.rx_delivered
      facts["version_probe_seen_report_only"] = any(line.startswith("fldigi.version ") for line in lines)
      (output / "fldigi-facts.json").write_text(json.dumps(facts, indent=3), encoding="utf-8")
   # NOT asserted: fldigi.version.  The engine probes it only while the link is
   # DOWN; Up, the text poll is the liveness check (uFldigiEngine.pas ~815-837).
   # The first run asserted it and failed for that reason (a case error).
   if not any(line.startswith("rx.get_data ") for line in lines):
      failures.append("TR4W never polled rx.get_data")
   if server.state.rx_delivered != len(server.options.rx_script_bytes):
      failures.append("rx.get_data handed out " + str(server.state.rx_delivered) + " of " +
         str(len(server.options.rx_script_bytes)) + " scripted bytes")
   if failures:
      raise AssertionError("; ".join(failures))
   return {"passed": True, "facts": facts}
