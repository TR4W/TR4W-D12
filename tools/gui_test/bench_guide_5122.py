"""User-guide captures for the 5.1.22 documentation refresh (2026-12-18).

A CAPTURE JOB, not a regression case: nothing here is a verdict on the
program. Phase bench-guide5122-log starts with no contest log and:

   1. New Contest: Marconi Club A.R.I. Loano QSO Party Day (MCD-QSO-PARTY),
      station W1AW (the demonstration call), club box ticked, member MC123.
   2. The main window (CW indicator cell), then one made-up contact logged with
      Ctrl+Enter only (no CW): K1ABC 599 MC456, so the log shows 'Mem #'.
   3. Edit QSO on that contact (our-station member number), cancelled.
   4. Help > Send support files, cancelled (never 'Create zip').
   5. Windows > Rotator and Windows > Digital (the stand-in fldigi on
      127.0.0.1:17362 with a made-up script; never 7362).
   6. Settings > Program messages, Import from a made-up D7 .cfg written into
      the run folder: the preview grid is captured and CANCELLED.
   7. Preferences: CW CT SPACING searched; the Antennas page attempted; Cancel.
   8. Tools > Setup Wizard page 1, cancelled. From the menu on a set-up
      station there is NO 'Find my old settings...' button (by design:
      uSetupWizardForm.FindOldSettingsOffered).

Phase bench-guide5122-wizard is a BRAND-NEW INSTALL (no settings file): the
startup offer, Yes, and the wizard's page 1 in startup mode, which does show
'Find my old settings...'. The 'Convert now' offer is not reached: it needs a
4.x tr4w.ini where TR4W looks for one (bench_upgrade_slides.py's C:\\TR4W
layout and registry key), which this job does not build.

Every capture is session.capture (the foreground visible frame). Each step
gets two attempts; a step that fails twice is recorded as skipped with its
error and the job continues. Main-window captures are also taken as a crop of
the client area (no title bar), because the title names the build's version.
"""

import json
import time
import traceback
from pathlib import Path

import win32gui

from session import capture, close_normally, launch, select_menu, choose_file
from bench_mcd_ok import edits, type_into, click_contest, club_box, ok_button
from bench_mcd_prefill import wait_main
from qso_entry import log_without_cw, open_contact_editor, my_station_fields

STATION = "W1AW"
OWN_MEMBER = "MC123"
WORKED_CALL = "K1ABC"
WORKED_EXCHANGE = "599 MC456"
FAKE_PORT = 17362                      # never 7362: a real fldigi may own that
RX_TEXT = "CQ CQ DE K1ABC K1ABC K \r\nW1AW DE K1ABC 599 MC456 MC456 K \r\n"
SAMPLE_CFG = (
   "MY CALL = W1AW\r\n"
   "CQ CW MEMORY F1 = CQ TEST \\ \\ TEST\r\n"
   "CQ CW MEMORY F2 = 5NN MC123\r\n"
   "CQ CW MEMORY F1 CAPTION = CQ\r\n"
   "EX CW MEMORY F1 = \\\r\n"
   "EX CW MEMORY F3 = TU \\\r\n"
   "CQ SSB MEMORY F1 = CQ CONTEST\r\n"
)


class Job:
   def __init__(self, app, output, journal):
      self.app = app
      self.output = output
      self.journal = journal
      self.captures = []
      self.skipped = {}
      self.notes = []

   def shot(self, window, name, client_only=False):
      path = self.output / (name + ".png")
      region = None
      if client_only:
         left, top, right, bottom = win32gui.GetClientRect(window.handle)
         x0, y0 = win32gui.ClientToScreen(window.handle, (left, top))
         x1, y1 = win32gui.ClientToScreen(window.handle, (right, bottom))
         region = (x0, y0, x1, y1)
      self.journal.perform("capture " + name, lambda: capture(window, path, region=region))
      self.captures.append(path.name)
      return path

   def visible_windows(self):
      return {w.handle: w for w in self.app.windows() if w.is_visible()}

   def new_window(self, before, timeout=10, want=None):
      deadline = time.monotonic() + timeout
      while time.monotonic() < deadline:
         for handle, window in self.visible_windows().items():
            if handle not in before and (want is None or want(window)):
               return self.app.window(handle=handle)
         time.sleep(0.25)
      return None

   def tidy(self, main):
      """Escape every visible window of OUR process other than main."""
      for _ in range(3):
         others = [w for h, w in self.visible_windows().items() if h != main.handle]
         if not others:
            return
         for window in others:
            try:
               window.set_focus()
               window.type_keys("{ESC}")
            except Exception as error:
               self.notes.append("tidy: " + repr(error))
         time.sleep(0.6)

   def step(self, name, main, action):
      for attempt in (1, 2):
         try:
            action()
            return True
         except Exception:
            error = traceback.format_exc()
            self.notes.append(name + " attempt " + str(attempt) + ": " + error.strip().splitlines()[-1])
            try:
               capture(self.app.top_window(), self.output / ("failure-" + name + "-" + str(attempt) + ".png"))
            except Exception:
               pass
            self.tidy(main)
            if attempt == 2:
               self.skipped[name] = error
      return False


WORK_AREA = (0, 0, 1280, 752)          # 1280x800 less the taskbar (README)


def fit_on_screen(window, name, facts, journal):
   """Record where the program put WINDOW, and move it inside the work area
   when it overhangs (a guide image must not carry a black off-screen strip
   or the taskbar). The as-opened rectangle is kept in the facts: an
   overhang is an observation about the program, not hidden by the move."""
   rect = window.rectangle()
   opened = [rect.left, rect.top, rect.right, rect.bottom]
   facts[name + "_opened_rect"] = opened
   width = rect.right - rect.left
   height = rect.bottom - rect.top
   left = min(max(rect.left, WORK_AREA[0]), WORK_AREA[2] - width)
   top = min(max(rect.top, WORK_AREA[1]), WORK_AREA[3] - height)
   if (left, top) != (rect.left, rect.top):
      facts[name + "_moved_to"] = [left, top]
      journal.perform("move " + name + " inside the work area",
         lambda: window.move_window(x=left, y=top, width=width, height=height))
      time.sleep(0.8)


def button(window, prefix):
   matches = [c for c in window.descendants(class_name="Button")
      if c.is_visible() and c.window_text().replace("&", "").startswith(prefix)]
   if len(matches) != 1:
      raise RuntimeError("Button " + repr(prefix) + " not unique: " +
         repr([c.window_text() for c in window.descendants(class_name="Button")]))
   return matches[0]


def create_mcd(app, job, facts):
   startup = app.window(title_re=r".*Open configuration file or start a new contest")
   job.journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
   find, call, _ = edits(startup)
   type_into(find, "", job.journal, "search box")
   type_into(call, STATION, job.journal, "call box")
   click_contest(startup, "Marconi Club", job.journal)
   time.sleep(1.0)
   before = {c.handle for c in edits(startup)[2]}
   box = club_box(startup)
   if box is not None and not box.get_check_state():
      job.journal.perform("tick the club box", box.click_input)
      time.sleep(0.8)
   added = [c for c in edits(startup)[2] if c.handle not in before]
   facts["member_rows_added"] = len(added)
   if len(added) == 1:
      type_into(added[0], OWN_MEMBER, job.journal, "member number")
      job.journal.perform("leave member number", lambda: added[0].type_keys("{TAB}"))
   else:
      job.notes.append("member number row not uniquely observed after ticking: " + str(len(added)))
   time.sleep(0.5)
   job.shot(startup, "new-contest-mcd")
   job.journal.perform("press OK", lambda: ok_button(startup).click_input())
   return wait_main(app, job.journal)


def start_fake_fldigi(run, output):
   from fake_fldigi import make_server
   import threading
   script = run / "guide-rx.txt"
   script.write_bytes(RX_TEXT.encode("ascii"))
   server = make_server(["--host", "127.0.0.1", "--port", str(FAKE_PORT),
      "--rx-script", str(script), "--log", str(output / "fake-fldigi.log")])
   threading.Thread(target=server.serve_forever, daemon=True).start()
   return server


def prepare_settings(run):
   path = run / "tr4w.json"
   settings = json.loads(path.read_text(encoding="utf-8-sig"))
   digital = settings.setdefault("settings", {}).setdefault("Digital", {})
   digital.update({"Engine": "FLDIGI", "FldigiHost": "127.0.0.1", "FldigiPort": FAKE_PORT, "ProgramPath": ""})
   path.write_text(json.dumps(settings, indent=3), encoding="utf-8")


def run_wizard(root, run_name, output, journal, phase):
   """bench-guide5122-wizard: a BRAND-NEW INSTALL (no settings file), so the
   wizard is in startup mode and page 1 offers 'Find my old settings...'
   (uSetupWizardForm.FindOldSettingsOffered). Offer -> Yes -> page 1 is
   captured; the owned process is then stopped (nothing is saved)."""
   from bench_setup_wizard import answer_offer
   facts = {"phase": phase, "label": "capture job, not a regression verdict"}
   failures = []
   app = journal.perform("launch as a new install", lambda: launch(root, run_name, None, fresh_install=True))
   (Path(root) / "runs" / run_name / "bench-workflow.json").write_text(json.dumps({"pid": app.process}),
      encoding="utf-8")
   try:
      answer_offer(app, "Yes", output, journal, facts, failures)
      wizard = app.window(title="TR4W setup", visible_only=True)
      journal.perform("wait for the wizard", lambda: wizard.wait("visible enabled", timeout=20))
      time.sleep(1.5)
      facts["wizard_buttons"] = [c.window_text() for c in wizard.descendants(class_name="Button") if c.is_visible()]
      capture(wizard, output / "wizard-find-old-settings.png")
   finally:
      facts["offer_failures_report_only"] = failures
      (output / "guide-facts.json").write_text(json.dumps(facts, indent=3, default=str), encoding="utf-8")
      if app.is_process_running():
         journal.perform("stop the owned new-install process", app.kill)
   return {"passed": True, "pid": app.process, "captures": ["wizard-find-old-settings.png"],
      "note": "Capture job; see guide-facts.json"}


def run(root, run_name, output, journal, phase):
   if phase == "bench-guide5122-wizard":
      return run_wizard(root, run_name, output, journal, phase)
   root = Path(root)
   run_dir = root / "runs" / run_name
   facts = {"phase": phase, "label": "capture job, not a regression verdict"}
   prepare_settings(run_dir)
   (run_dir / "D7-SAMPLE.CFG").write_bytes(SAMPLE_CFG.encode("ascii"))
   server = journal.perform("start fake fldigi", lambda: start_fake_fldigi(run_dir, output))
   app = journal.perform("launch with no log", lambda: launch(root, run_name, None))
   (run_dir / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   job = Job(app, output, journal)
   try:
      main = create_mcd(app, job, facts)
      main.wait("visible enabled", timeout=20)
      time.sleep(1.5)
      facts["main_title"] = main.window_text()

      def main_before():
         job.shot(main, "main-cw-indicator-full")
         job.shot(main, "main-cw-indicator", client_only=True)
      job.step("main-cw-indicator", main, main_before)

      def log_contact():
         main.set_focus()
         # The log starts on 160 m, which this contest does not use (0 points
         # in the first run); two Alt+B presses go 160 -> 80 -> 40 m.
         journal.perform("select 40 m without a radio", lambda: main.type_keys("%b%b"))
         time.sleep(0.5)
         log_without_cw(main, WORKED_CALL, WORKED_EXCHANGE, journal)
         time.sleep(1.0)
         job.shot(main, "main-mem-column-full")
         job.shot(main, "main-mem-column", client_only=True)
      job.step("main-mem-column", main, log_contact)

      def edit_qso():
         editor = open_contact_editor(app, main, journal)
         time.sleep(2.0)
         fit_on_screen(editor, "edit_qso", facts, journal)
         try:
            fields = my_station_fields(editor)
            facts["edit_qso_member_number"] = fields["member_number"].window_text()
         except Exception as error:
            job.notes.append("member field not observed: " + repr(error))
         job.shot(editor, "edit-qso-member")
         journal.perform("cancel Edit QSO", lambda: button(editor, "Cancel").click_input())
         editor.wait_not("visible", timeout=10)
      job.step("edit-qso-member", main, edit_qso)

      def support():
         before = job.visible_windows()
         select_menu(main, ["Help", "Send support files"], journal)
         form = job.new_window(before)
         if form is None:
            raise RuntimeError("Send support files did not open")
         time.sleep(0.8)
         facts["support_title"] = form.window_text()
         job.shot(form, "support-files")
         journal.perform("cancel support files", lambda: button(form, "Cancel").click_input())
         form.wait_not("visible", timeout=10)
      job.step("support-files", main, support)

      def tool_window(menu, name, settle):
         before = job.visible_windows()
         select_menu(main, ["Windows", menu], journal)
         window = job.new_window(before)
         if window is None:
            # Already open with the log: find it by title.
            window = app.window(title=menu, visible_only=True)
            window.wait("visible", timeout=5)
         time.sleep(settle)
         fit_on_screen(window, name, facts, journal)
         facts[name + "_title"] = window.window_text()
         job.shot(window, name)
         journal.perform("close " + menu, lambda: window.post_message(0x0010))
         time.sleep(0.8)
      job.step("rotator-window", main, lambda: tool_window("Rotator", "rotator-window", 1.0))
      job.step("digital-window", main, lambda: tool_window("Digital", "digital-window", 8.0))

      def messages():
         before = job.visible_windows()
         select_menu(main, ["Settings", "Program messages"], journal)
         chooser = job.new_window(before)
         if chooser is None:
            raise RuntimeError("Program messages chooser did not open")
         time.sleep(0.8)
         job.shot(chooser, "program-messages-import-button")
         before = job.visible_windows()
         journal.perform("press Import messages from a D7 CFG",
            lambda: button(chooser, "Import messages from a TR4W").click_input())
         choose_file(app, run_dir / "D7-SAMPLE.CFG", journal)
         preview = job.new_window(before, timeout=15,
            want=lambda w: w.class_name() != "#32770" or "Import" in w.window_text())
         if preview is None:
            raise RuntimeError("Import preview did not open")
         time.sleep(1.0)
         facts["import_title"] = preview.window_text()
         job.shot(preview, "import-messages-grid")
         journal.perform("cancel the import", lambda: button(preview, "Cancel").click_input())
         preview.wait_not("visible", timeout=10)
         job.tidy(main)
      job.step("import-messages-grid", main, messages)

      def preferences():
         from bench_preferences import search_control
         journal.perform("open Preferences", lambda: main.type_keys("^j"))
         prefs = app.window(title="TR4W Preferences")
         prefs.wait("visible enabled", timeout=10)
         try:
            control, observation = search_control(prefs, "CW CT SPACING", output, journal)
            facts["ct_spacing"] = observation
            time.sleep(0.5)
            job.shot(prefs, "prefs-ct-spacing")
            # Antennas is a page, not a setting, so it is reached in the
            # navigation tree (uPrefsForm: Hardware > Radios, Rotators,
            # Antennas, CW keyers), as guide_capture.capture_station does.
            bounds = prefs.rectangle()
            trees = [c for c in prefs.descendants(class_name="Window")
               if c.is_visible() and c.rectangle().height() > 300
               and c.rectangle().width() < 250 and c.rectangle().left < bounds.left + 200]
            if len(trees) == 1:
               journal.perform("focus Preferences navigation", trees[0].set_focus)
               journal.perform("select Hardware > Rotators",
                  lambda: trees[0].type_keys("{HOME}{DOWN}{LEFT}{RIGHT}{RIGHT}{DOWN}"))
               time.sleep(0.8)
               job.shot(prefs, "prefs-rotators")
               journal.perform("select Hardware > Antennas", lambda: trees[0].type_keys("{DOWN}"))
               time.sleep(0.8)
               job.shot(prefs, "prefs-antennas")
            else:
               job.notes.append("Preferences navigation tree not unique: " + str(len(trees)))
         finally:
            journal.perform("cancel Preferences", lambda: prefs.child_window(title="Cancel").click_input())
            prefs.wait_not("visible", timeout=10)
      job.step("prefs-ct-spacing", main, preferences)

      def wizard():
         before = job.visible_windows()
         select_menu(main, ["Tools", "Setup Wizard"], journal)
         window = job.new_window(before, timeout=15, want=lambda w: w.window_text() == "TR4W setup")
         if window is None:
            raise RuntimeError("Setup wizard did not open")
         time.sleep(1.0)
         facts["wizard_buttons"] = [c.window_text() for c in window.descendants(class_name="Button") if c.is_visible()]
         # From the menu on a set-up station the wizard does NOT offer 'Find
         # my old settings...' (FindOldSettingsOffered); that image is the
         # bench-guide5122-wizard phase's. This one is the menu's page 1.
         job.shot(window, "wizard-from-tools-menu")
         journal.perform("cancel the wizard", lambda: button(window, "Cancel").click_input())
         time.sleep(1.0)
         job.tidy(main)
      job.step("wizard-find-old-settings", main, wizard)

      job.tidy(main)
      close_normally(app, main, journal)
   finally:
      try:
         server.shutdown()
         server.server_close()
      except Exception:
         pass
      facts["captures"] = job.captures
      facts["skipped"] = job.skipped
      facts["notes"] = job.notes
      (output / "guide-facts.json").write_text(json.dumps(facts, indent=3, default=str), encoding="utf-8")
   return {"passed": True, "pid": app.process, "captures": job.captures,
      "skipped": sorted(job.skipped), "note": "Capture job; see guide-facts.json"}
