"""RTTY on the air, without the air: TR4W, a REAL fldigi and sound files (issue 464).

   bench-rtty-air     what TR4W sends, keyed by fldigi into a sound file and read back by
                      an independent decoder; then a station's answer, made into sound by
                      that tool, played into fldigi and shown by TR4W.

fldigi runs from C:\\TR4W-Test\\tools with a folder of its own for its settings and with
"File I/O only" for sound: no sound card, no radio, nothing transmitted. The decoder is
rttywav.exe beside it. Both are copied there by hand; the case is skipped by the default
run (run_suite.OPT_IN_CASES).
"""

from pathlib import Path
import subprocess
import time
import xmlrpc.client

from PIL import ImageGrab
from pywinauto import Application, mouse
import win32gui

from bench_adif_dx import send_florida
from bench_dx_party import seed_call
from bench_parks398 import expect
from bench_year_sent import select_band_mode
from input_ui import ocr
from prefs_run import PrefsRun, guarded
from qso_entry import entry_fields
from session import capture

TOOLS = Path(r"C:\TR4W-Test\tools")
FLDIGI = TOOLS / "Fldigi-4.2.13" / "fldigi.exe"
DECODER = TOOLS / "rttywav.exe"
PORT = 17364                           # never 7362: an operator's fldigi may own that
HOME = "NY4I"
CENTER = 2210                          # rttywav keys 2125 and 2295 Hz
SETTINGS = """<FLDIGI_DEFS>
<MYCALL>NY4I</MYCALL>
<AUDIOIO>3</AUDIOIO>
<CONFIRMEXIT>0</CONFIRMEXIT>
<SAVECONFIG>0</SAVECONFIG>
<CHECK_FOR_UPDATES>0</CHECK_FOR_UPDATES>
<STARTATSWEETSPOT>0</STARTATSWEETSPOT>
</FLDIGI_DEFS>
"""


def words(text):
   return " ".join(text.split())


class Fldigi:
   def __init__(self, folder, output, journal):
      self.output, self.journal = output, journal
      folder.mkdir()
      (folder / "fldigi_def.xml").write_text(SETTINGS, encoding="ascii")
      self.process = subprocess.Popen([str(FLDIGI), "--config-dir", str(folder), "--home-dir", str(folder),
         "--xmlrpc-server-address", "127.0.0.1", "--xmlrpc-server-port", str(PORT)], cwd=folder)
      self.rpc = xmlrpc.client.ServerProxy("http://127.0.0.1:%d/RPC2" % PORT)
      deadline = time.monotonic() + 40
      while True:
         try:
            self.version = self.rpc.fldigi.version()
            break
         except OSError:
            if time.monotonic() > deadline or self.process.poll() is not None:
               ImageGrab.grab().save(output / "fldigi-did-not-answer.png")
               raise RuntimeError("fldigi did not answer on port " + str(PORT))
            time.sleep(0.5)
      self.app = Application(backend="win32").connect(process=self.process.pid)
      self.main = self.app.window(title_re=r"fldigi.*")
      self.main.wait("visible", timeout=20)
      self.rpc.modem.set_by_name("RTTY")
      time.sleep(1.0)
      self.rpc.main.set_afc(False)
      self.rpc.main.set_squelch(False)
      self.rpc.modem.set_carrier(CENTER)
      self.rpc.main.set_reverse(True)  # on USB fldigi's mark is the high tone, rttywav's the low one
      self.main.minimize()             # or it lies over TR4W and takes its clicks

   def audio(self, item, path=None):
      """File > Audio > ITEM (1 RX capture, 2 TX generate, 3 Playback), a box that is
      ticked and unticked; PATH answers the file dialog of ticking it."""
      def choose():
         self.main.restore()
         self.main.set_focus()
         time.sleep(0.3)
         point = win32gui.ClientToScreen(self.main.handle, (20, 12))    # File, below the title bar
         mouse.click(coords=point)
         time.sleep(0.4)
         # Folders, Macros, Config Scripts, Text Capture, Audio; then into its own list.
         self.main.type_keys("{DOWN 5}{RIGHT}" + "{DOWN %d}" % (item - 1), set_foreground=False)
         time.sleep(0.4)
         ImageGrab.grab().save(self.output / ("fldigi-menu-%d-%s.png" % (item, "on" if path else "off")))
         self.main.type_keys("{ENTER}", set_foreground=False)
         return list(point)
      self.journal.perform("fldigi File > Audio, item %d" % item, choose)
      if path is None:
         self.main.minimize()
         return
      dialog = self.app.window(class_name="#32770", visible_only=True)
      dialog.wait("visible enabled", timeout=10)
      dialog.child_window(class_name="Edit", found_index=0).set_edit_text(str(path))
      self.journal.perform("name the sound file " + path.name, lambda: dialog.child_window(title_re="&?(Save|Open)",
         class_name="Button").click_input())
      dialog.wait_not("visible", timeout=10)
      time.sleep(0.5)
      # "Playback continuous loop?" follows Playback: Yes has the keyboard, No is the right button.
      box = [window for window in self.app.windows() if window.is_visible() and window.handle != self.main.handle]
      if item == 3:
         if len(box) != 1:
            raise RuntimeError("fldigi asked nothing about a loop: " + repr([window.window_text() for window in box]))
         ImageGrab.grab().save(self.output / "loop-question.png")
         area = box[0].rectangle()
         self.journal.perform("no loop", lambda: mouse.click(coords=(area.right - 27, area.bottom - 23)))
         time.sleep(0.3)
      self.main.minimize()

   def wait_receiving(self, timeout=40):
      """Until what was keyed is out: first sending, then receiving again."""
      deadline, sent = time.monotonic() + timeout, False
      while time.monotonic() < deadline:
         status = self.rpc.main.get_trx_status()
         sent = sent or status != "rx"
         if sent and status == "rx":
            return
         time.sleep(0.1)
      raise AssertionError("fldigi " + ("never went back to receive" if sent else "was never told to send"))

   def close(self):
      try:
         self.rpc.fldigi.terminate(0)
      except Exception:
         pass
      try:
         self.process.wait(timeout=15)
      except subprocess.TimeoutExpired:
         self.process.kill()           # this case started it


def tool(*arguments):
   done = subprocess.run([str(DECODER), *[str(argument) for argument in arguments]], capture_output=True, text=True, timeout=60)
   expect(done.returncode == 0, "rttywav: " + done.stdout + done.stderr)
   return done.stdout


def steps(run, modem):
   def start():
      title = run.create_log("ARRL RTTY Roundup", HOME, prepare=lambda startup: send_florida(startup, run.journal), may_warn=True)
      select_band_mode(run.main, "20", "DIGI", run.journal)
      run.journal.perform("open Windows > Digital", lambda: run.main.menu_select("Windows->Digital"))
      run.app.window(title="Digital").wait("visible", timeout=15)
      return title

   def keyed(name, action, wanted):
      """ACTION's message as it left fldigi, read by the other program."""
      sound = run.output / (name + ".wav")
      modem.audio(2, sound)
      run.main.set_focus()
      entry_fields(run.main)[0].click_input()
      action()
      modem.wait_receiving()
      modem.audio(2)
      read = words(tool("-d", sound))
      run.facts[name] = read
      expect(wanted in read, "Sent, and read back as " + repr(read) + ", not " + repr(wanted))
      return read

   def cq():
      call, _ = entry_fields(run.main)
      return keyed("cq", lambda: run.journal.perform("F1", lambda: call.type_keys("{F1}")), "CQ RU NY4I NY4I CQ")

   def answer():
      """W1AW answers: heard by fldigi and shown in TR4W's Digital window."""
      sound = run.output / "answer.wav"
      tool("-t", sound, "  W1AW W1AW  ")
      before = modem.rpc.text.get_rx_length()
      modem.audio(3, sound)
      deadline, heard = time.monotonic() + 25, ""
      while time.monotonic() < deadline and "W1AW W1AW" not in heard:
         time.sleep(0.5)
         heard = words(modem.rpc.text.get_rx(before, modem.rpc.text.get_rx_length() - before).data.decode("latin-1"))
      run.facts["heard"] = heard
      expect("W1AW W1AW" in heard, "fldigi heard " + repr(heard))
      time.sleep(1.5)
      digital = run.app.window(title="Digital")
      picture = run.output / "digital-window.png"
      capture(digital, picture)
      shown = ocr(picture)
      run.facts["digital_window"] = shown
      # The reader of the picture takes a 1 for an I.
      expect("WIAW" in str(shown).upper().replace("1", "I"), "The Digital window shows " + repr(shown))
      return heard

   def exchange():
      call, _ = entry_fields(run.main)
      return keyed("exchange", lambda: run.journal.perform("W1AW and Enter", lambda: call.type_keys("W1AW{ENTER}")),
         "W1AW 599 FL FL W1AW")

   if run.step("start", start):
      run.step("cq", cq)
      run.step("answer", answer)
      run.step("exchange", exchange)


def run(root, run_name, output, journal, phase):
   job = PrefsRun(root, run_name, output, journal)
   if not FLDIGI.is_file() or not DECODER.is_file():
      raise RuntimeError("This case needs " + str(FLDIGI) + " and " + str(DECODER))

   def change(data):
      seed_call(HOME)(data)
      data["settings"].setdefault("Digital", {}).update({"SelectedEngine": "FLDIGI", "FldigiHost": "127.0.0.1",
         "FldigiPort": PORT, "ProgramPath": ""})
   job.seed(change)
   modem = Fldigi(job.run / "fldigi", output, journal)
   job.facts["fldigi"] = modem.version
   try:
      return guarded(job, lambda: steps(job, modem))
   finally:
      modem.close()
