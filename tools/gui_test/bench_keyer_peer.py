"""TR4W and the WinKeyer emulator (tools/winkey_peer), over --winkeyer-test-port.

   bench-keyer-peer   issue 565: the CW box says WK3 v31 once TR4W has opened the
                      emulated keyer, WK after the emulator is stopped, and WK3 v31
                      again by itself when the emulator is back. Its record shows the
                      echo test and the host open. The sidetone is the keyer's own, so
                      its memory is read. F1 sends the CQ: the emulator gets the text,
                      and TR4W sees busy and then idle. TR4W answers all the while.
                      The keyer gets its own numbers back for the boxes that are empty.
                      A 0 typed as the lead-in is stored and sent; emptied again, it is
                      neither. own-numbers.png is for a person: gray italics.

No serial port is opened: the keyer's port is COM77, which does not exist, and the
switch sends TR4W to 127.0.0.1. Nothing is keyed. A real adapter that is pulled out
stays a test with hardware.
"""

import ast
import json
from pathlib import Path
import subprocess
import sys
import time

from PIL import ImageGrab

from bench_keyer_editor import KEYERS_PAGE, group_of
from bench_parks398 import expect
from preferences_audit import select_page
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from search_box import plain_edits
from session import capture, launch

PORT = 8088
KEYER = "TEST WINKEYER"
KEYER_ID = "{00000000-0000-0000-0000-000000000001}"
CONNECTED, NOT_CONNECTED = "WK3 v31", "WK"


def seed(data):
   data["settings"].setdefault("Log", {})["DebugLevel"] = "llTrace"
   data["settings"]["My"]["Call"] = "W1AW"
   data["keyers"] = [{"id": KEYER_ID, "name": KEYER, "kind": "WINKEYER", "port": "COM77",
      "wkKeyerMode": "IAMBIC B", "wkSidetoneFrequency": "", "wkRadio1KeyPort": 1, "wkRadio2KeyPort": 2}]
   data["profiles"] = [{"name": "KEYER TEST", "radio1Id": "", "radio2Id": "", "radio1": "", "radio2": "",
      "cwOutput1Id": KEYER_ID, "cwOutput2Id": "", "cwOutput1": KEYER, "cwOutput2": "NONE", "defaultActiveSlot": 1}]
   data["general"]["activeProfile"] = "KEYER TEST"


class Emulator:
   def __init__(self, output, tell=False):
      """TELL: emulator-N.txt says in words what came in, the text to key among it."""
      self.output, self.process, self.starts = output, None, 0
      self.extra = ["-v"] if tell else []

   def start(self):
      self.starts += 1
      self.record = self.output / ("emulator-%d.jsonl" % self.starts)
      python = Path(sys.executable).with_name("python.exe")   # this script runs in pythonw
      self.said = (self.output / ("emulator-%d.txt" % self.starts)).open("w", encoding="utf-8")
      self.process = subprocess.Popen(
         [str(python), str(Path(__file__).with_name("wk3_peer.py")), "--port", str(PORT), "--record", str(self.record), *self.extra],
         stdout=self.said, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)

   def stop(self):
      if self.process is not None:
         self.process.kill()
         self.process.wait(timeout=10)
         self.process = None
         self.said.close()

   def keyed(self):
      """The characters TR4W gave the keyer to send, with TELL."""
      lines = (self.output / ("emulator-%d.txt" % self.starts)).read_text(encoding="utf-8").splitlines()
      return "".join(ast.literal_eval(line.split("TR4W:  text ", 1)[1]) for line in lines if "TR4W:  text " in line)

   def received(self):
      lines = self.record.read_text(encoding="utf-8").splitlines()
      return "".join(json.loads(line)["rx"] for line in lines)


def steps(run, emulator):
   def box():
      return [text for text in run.texts().values() if text.startswith(("WK", "CW:"))]

   def wait_box(wanted, seconds):
      began = time.monotonic()
      while time.monotonic() - began < seconds:
         run.expect_answering("the keyer's change")
         if box() == [wanted]:
            return round(time.monotonic() - began, 1)
         time.sleep(0.2)
      raise AssertionError("The CW box says " + repr(box()) + ", not " + wanted + ", after " + str(seconds) + " s")

   def start():
      emulator.start()
      run.launch_with = ("--winkeyer-test-port", str(PORT))
      return run.open_log()

   def connected():
      seen = {"seconds": wait_box(CONNECTED, 15)}
      ImageGrab.grab().save(run.output / "connected.png")
      log = run.log.read_text(encoding="utf-8", errors="replace")
      expect("--winkeyer-test-port in force" in log, "The log does not say that a test program is the keyer")
      time.sleep(1)
      seen["received"] = emulator.received()
      expect("131313000455" in seen["received"] and "0002" in seen["received"], "The emulator received " + repr(seen))
      # weight, lead-in, tail, the pot's two, first extension, compensation, 18, switchpoint, ratio
      expect("3702030a280405122d34" in seen["received"], "The keyer's own numbers did not go back to it: " + repr(seen))
      expect("own sidetone is 500 Hz (288 bytes" in log, "The keyer's own sidetone was not read")
      return seen

   def editor():
      run.open()
      select_page(run.prefs, run.log, KEYERS_PAGE)
      edit, = [c for c in run.prefs.descendants(class_name="Button") if c.is_visible() and c.window_text() == "Edit..."]
      run.journal.perform("Edit the keyer", edit.click_input)   # the one keyer there is, and so the selected one
      spec = run.app.window(title="CW keying device", class_name="Window", visible_only=True)
      spec.wait("visible enabled", timeout=10)
      return run.app.window(handle=spec.handle)

   def numbers(window):
      group = group_of(window).rectangle()
      found = [c for c in plain_edits(window) if group.top < c.rectangle().mid_point().y < group.bottom]
      return sorted(found, key=lambda c: (c.rectangle().top // 10, c.rectangle().left))

   def save(window):
      run.journal.perform("Save the keyer", window.child_window(title="Save and close", class_name="Button").click_input)
      window.wait_not("visible", timeout=10)
      run.save_prefs(close=True)
      time.sleep(8)   # the keyer is opened again

   def own_numbers():
      window = editor()
      boxes = numbers(window)
      texts = [c.window_text() for c in boxes]
      capture(window, run.output / "own-numbers.png")
      expect(texts == [""] * 7, "The boxes hold " + repr(texts))
      # Weight, ratio, switchpoint, then lead-in.
      run.type_over(boxes[0], "300")
      window.child_window(title="Save and close", class_name="Button").click_input()
      refused = run.app.window(class_name="#32770", visible_only=True)
      refused.wait("visible enabled", timeout=10)
      capture(refused, run.output / "number-refused.png")
      refused.type_keys("{ENTER}")
      refused.wait_not("visible", timeout=10)
      run.type_over(boxes[0], "")
      run.type_over(boxes[3], "0")
      capture(window, run.output / "own-numbers-lead-in-0.png")
      before = len(emulator.received())
      save(window)
      keyer = run.data()["keyers"][0]
      seen = {"stored": {k: v for k, v in keyer.items() if k in ("wkWeight", "wkLeadInTime")}, "sent": emulator.received()[before:]}
      expect(seen["stored"] == {"wkLeadInTime": 0}, "Stored: " + repr(seen))
      expect("3700030a280405122d34" in seen["sent"], "The 0 did not reach the keyer: " + repr(seen))
      window = editor()
      run.type_over(numbers(window)[3], "")
      before = len(emulator.received())
      save(window)
      seen["emptied"] = emulator.received()[before:]
      expect("wkLeadInTime" not in run.data()["keyers"][0], "Still stored: " + repr(run.data()["keyers"][0]))
      expect("3702030a280405122d34" in seen["emptied"], "The keyer's own did not come back: " + repr(seen))
      return seen

   def message():
      run.take_log_line_count()
      call, _ = entry_fields(run.main)
      call.click_input()
      call.type_keys("{F1}")
      began, status = time.monotonic(), []
      while time.monotonic() - began < 30 and not (status and "busy=False" in status[-1]):
         time.sleep(0.3)
         status = [line for line in run.new_log_lines() if "[WinKey] status byte" in line]
      text = bytes.fromhex(emulator.received()).decode("latin-1")
      seen = {"status": status, "tail": text[-40:], "box": box()}
      expect(len(status) == 2 and "busy=True" in status[0] and "busy=False" in status[1], "Busy, then idle: " + repr(seen))
      expect("CQ" in text and "W1AW" in text, "The emulator got " + repr(seen))
      expect(box() == [CONNECTED], "After the message: " + repr(seen))
      return seen

   def lost():
      run.take_log_line_count()
      emulator.stop()
      seen = {"seconds": wait_box(NOT_CONNECTED, 10)}
      ImageGrab.grab().save(run.output / "lost.png")
      time.sleep(5)
      expect(box() == [NOT_CONNECTED], "The CW box says " + repr(box()) + " with the emulator stopped")
      seen["log"] = [line for line in run.new_log_lines() if "is gone" in line]
      expect(len(seen["log"]) == 1, "Said once: " + repr(seen))
      return seen

   def back():
      emulator.start()
      seen = {"seconds": wait_box(CONNECTED, 15)}
      ImageGrab.grab().save(run.output / "back.png")
      seen["received"] = emulator.received()
      return seen

   def stays():
      """Ten quiet seconds: neither lost nor opened again."""
      run.take_log_line_count()
      time.sleep(10)
      opened = [line for line in run.new_log_lines() if "Created WK thread" in line]
      expect(box() == [CONNECTED] and not opened, repr(box()) + repr(opened))

   if run.step("start", start) and run.step("connected", connected):
      run.step("stays", stays)
      run.step("message", message)
      run.step("own-numbers", own_numbers)
      if run.step("lost", lost):
         run.step("back", back)


class PeerRun(PrefsRun):
   launch_with = ()

   def launch_app(self, contest):
      return launch(self.root, self.run_name, contest, extra_args=self.launch_with)


def run(root, run_name, output, journal, phase):
   job, emulator = PeerRun(root, run_name, output, journal), Emulator(output)
   job.seed(seed)
   try:
      return guarded(job, lambda: steps(job, emulator))
   finally:
      emulator.stop()