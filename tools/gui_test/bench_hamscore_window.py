"""Issue 42: the HamScore window in a language other than English.

   bench-hamscore-window   German, then Spanish, as the stored language: the menu
                           item, the window's title, its buttons and its box, and
                           its labels, which have no window and are read by OCR.
                           None may be one of the English texts below.

ONLY THE WINDOW IS OPENED. HamScore is off in these settings, so there is no uploader
and nothing is sent; no button is pressed. The texts of a running uploader (the last
cycle, a server's answer) are therefore not seen here.
"""

import time

from bench_dx_party import seed_call
from bench_parks398 import expect
from input_ui import ocr
from prefs_run import PrefsRun, guarded
from session import capture, launch, menu_paths, select_menu

LANGUAGES = ("de", "es")
YES = ("Yes", "Ja", "S\u00ed")
# What the window says in English with HamScore off (uHamScore, uHamScoreForm). HamScore,
# RTC, URL and the setting's name HAMSCORE ENABLE are names and stay.
ENGLISH = ("uploader not running", "password missing", "User:", "Queued contacts", "Last status",
   "Disabled", "Push Now", "Re-send Log", "Not yet run", "Last cycle")


class LanguageRun(PrefsRun):
   language = None

   def launch_app(self, contest):
      return launch(self.root, self.run_name, contest, lang=None)   # the stored language decides

   def close(self):
      """session.close_normally reads the question in English."""
      self.journal.perform("close TR4W", lambda: self.main.post_message(0x0010))
      question = self.app.window(class_name="#32770", visible_only=True)
      question.wait("visible", timeout=10)
      buttons = [control for control in question.descendants(class_name="Button") if control.is_visible()]
      yes = [control for control in buttons if control.window_text().replace("&", "") in YES]
      if len(yes) != 1:
         raise RuntimeError("The exit question has the buttons " + repr([control.window_text() for control in buttons]))
      self.journal.perform("answer Yes", yes[0].click_input)
      self.app.wait_for_process_exit(timeout=20)


def look(run, language):
   def action():
      run.seed(lambda data: data["settings"].setdefault("Display", {}).update({"Language": language}))
      seen = {}
      run.facts[language] = seen
      run.open_log()
      seen["menu"] = [entry["path"] for entry in menu_paths(run.main) if "hamscore" in entry["path"].lower()]
      select_menu(run.main, ("hamscore", "rtc"), run.journal)
      time.sleep(2.5)   # the window refreshes each second
      found = [window for window in run.app.windows(visible_only=True) if window.window_text().startswith("HamScore")]
      expect(len(found) == 1, "The HamScore window is not there: " + repr([w.window_text() for w in run.app.windows()]))
      window = run.app.window(handle=found[0].handle)
      picture = run.output / ("hamscore-" + language + ".png")
      capture(window, picture)
      capture(run.main, run.output / ("main-" + language + ".png"), focus=True)
      seen["title"] = window.window_text()
      seen["controls"] = [(control.class_name(), control.window_text()) for control in window.descendants() if control.is_visible()]
      seen["ocr"] = ocr(picture)
      shown = " | ".join([seen["ocr"]] + [text for _, text in seen["controls"]]).lower()
      seen["english"] = [text for text in ENGLISH if text.lower() in shown]
      run.journal.perform("close the window", lambda: window.type_keys("{ESC}"))
      expect(not seen["english"], "Still English: " + repr(seen["english"]))
      return seen
   return action


def run(root, run_name, output, journal, phase):
   job = LanguageRun(root, run_name, output, journal)
   job.seed(seed_call("W1AW"))
   job.seed(lambda data: data["settings"].update({"Country": {"UpdateCheckOnStartup": False}}))

   def steps():
      for language in LANGUAGES:
         job.step("window-" + language, look(job, language))
         if job.app is not None and not job.step("close-" + language, job.close_if_running):
            job.app.kill()   # the next start needs it gone
   return guarded(job, steps)
