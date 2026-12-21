"""Winter Field Day slide captures (NY4I, 2026-12-09): a CAPTURE job, not a
regression case. It records what the screen showed; it asserts only what it
must to keep the captures honest (the right window, nothing unclassified
answered, no network, no CW).

Two phases, each in its own run folder:

   bench-wfd-slides-setup   brand-new install (no settings file): the startup
                            offer (shot 1), Yes, the wizard's Station page
                            filled W4TA / FL / WCF / EL88 (shot 2), the
                            checklist with nothing ticked (shot 3), Create
                            configuration, Close; New Contest with Winter
                            Field Day, class 3O, section WCF (shot 4); OK; then
                            a normal exit.
   bench-wfd-slides-log     the log that made, reopened: OPON + Enter, NY4I in
                            the prompt (shot 5), the main window after it
                            (shot 6), K4ABC / 2M EPA before logging (shot 7),
                            contacts on phone (plain Enter), CW and digital
                            (Ctrl+Enter: logged with nothing sent), the main
                            window after them (shot 8), a dupe (shot 9) and a
                            refused exchange 2M XYZ (shot 10). A copy of the
                            closed log goes to the artifacts for the host.

NOTHING HERE REACHES A NETWORK OR A RADIO. The wizard asks the callbook only
while First name, Grid, State or Postal code is empty when the callsign
settles, so all four are typed first; the two that are placeholders (name,
postal code) are cleared again after the lookup timer has run, so the slide
shows only the station data. No radio, keyer or cluster is configured. Only
phone uses plain Enter; CW and digital are logged with Ctrl+Enter.
"""

import json
import re
import shutil
import time
from pathlib import Path

from pywinauto import Application
from pywinauto.keyboard import send_keys

from session import capture, close_normally, describe_windows, launch, notice_text
from qso_entry import entry_fields
from bench_setup_wizard import (answer_offer, wait_wizard, field_by_caption, set_box, tab_out,
   next_page, button, has_button, result_memo, wait_new_contest, new_contest_callsign, log_text,
   run_dir, read_settings, fresh_start, CALLBOOK_LOG)
from contest_logs import logs_in


STATION = {"Callsign:": "W4TA", "State/Province:": "FL", "ARRL section:": "WCF", "Grid square:": "EL88"}
# Typed only so the callbook is not asked, then cleared (see the docstring).
PLACEHOLDERS = {"First name:": "Club", "Postal code:": "00000"}
CONTEST = "Winter Field Day"
MY_CLASS = "3O"
MY_SECTION = "WCF"
OPERATOR = "NY4I"
MAIN_TITLE = r"TR4W v.*"
BAND_MODE = re.compile(r"^\s*(160|80|60|40|30|20|17|15|12|10|6|2|222|432|902|1GH|2GH|3GH|5GH|10G|24G|LGT|All|NON)"
   r"\s*(CW|DIGI|SSB|BTH|NON|FM)\s*$")


def visible_texts(window):
   rows = []
   for control in window.descendants():
      try:
         if control.is_visible() and control.window_text().strip():
            rect = control.rectangle()
            rows.append({"text": control.window_text(), "class": control.class_name(),
               "rect": [rect.left, rect.top, rect.right, rect.bottom]})
      except Exception:
         continue
   return rows


def save_json(output, name, data):
   (output / name).write_text(json.dumps(data, indent=3, default=str), encoding="utf-8")


# The process's own visible top-level windows once the main window settled
# (tool windows the program opens by itself); anything NOT in it is new.
BASELINE = set()


def other_visible_windows(app, main):
   """Visible top-level windows that are new since BASELINE, or a message box
   (#32770) whatever the baseline says."""
   result = []
   for window in app.windows():
      try:
         if not window.is_visible() or window.handle == main.handle:
            continue
         if window.handle not in BASELINE or window.class_name() == "#32770":
            result.append(window)
      except Exception:
         continue
   return result


def dialog_like(app, main):
   """After a start: a message box, a window titled 'TR4W', or anything while
   the main window is disabled (a modal is up)."""
   result = []
   main_enabled = main.is_enabled()
   for window in app.windows():
      try:
         if not window.is_visible() or window.handle == main.handle:
            continue
         if window.class_name() == "#32770" or window.window_text() == "TR4W" or not main_enabled:
            result.append(window)
      except Exception:
         continue
   return result


def window_record(app, window):
   record = {"title": window.window_text(), "class": window.class_name(), "texts": visible_texts(window)}
   try:
      uiapp = Application(backend="uia").connect(process=app.process)
      record["uia_texts"] = [control.window_text() for control in uiapp.window(handle=window.handle).descendants()
         if control.window_text().strip()]
   except Exception as error:
      record["uia_error"] = repr(error)
   return record


def settle_dialogs(app, main, output, journal, facts, label, wait=3.0):
   """Any window besides the main one after a start: the MY GRID question is
   answered No (as every other driver does); anything else is captured and
   stops the phase -- never answered blindly."""
   deadline = time.monotonic() + wait
   seen = []
   while time.monotonic() < deadline:
      others = dialog_like(app, main)
      if not others:
         time.sleep(0.2)
         continue
      window = others[0]
      record = window_record(app, window)
      seen.append(record)
      capture(window, output / (label + "-dialog-" + str(len(seen)) + ".png"))
      body = " ".join(item["text"] for item in record["texts"]) + " " + " ".join(record.get("uia_texts", []))
      if "Set value of MY GRID" in body:
         buttons = [control for control in window.descendants(class_name="Button")
            if control.window_text().replace("&", "") == "No"]
         journal.perform("answer No to MY GRID", buttons[0].click_input)
         time.sleep(0.5)
         deadline = time.monotonic() + wait
         continue
      facts[label + "_dialogs"] = seen
      raise AssertionError(label + ": unclassified window after start: " + repr(body))
   facts[label + "_dialogs"] = seen
   BASELINE.clear()
   BASELINE.update(window.handle for window in app.windows() if window.is_visible())
   facts[label + "_visible_windows"] = [{"title": window.window_text(), "class": window.class_name()}
      for window in app.windows() if window.is_visible()]


def fill_station_page(app, wizard, output, journal, facts):
   for caption, value in PLACEHOLDERS.items():
      set_box(field_by_caption(wizard, caption), value, journal, caption)
   for caption in ("State/Province:", "ARRL section:", "Grid square:"):
      box = field_by_caption(wizard, caption)
      set_box(box, STATION[caption], journal, caption)
      tab_out(box, journal, caption)
   call_box = field_by_caption(wizard, "Callsign:")
   journal.perform("click the Callsign box", call_box.click_input)
   journal.perform("type W4TA", lambda: call_box.type_keys("^aW4TA"))
   # The lookup timer (debounce) must run with all four boxes full.
   derived = {}
   deadline = time.monotonic() + 5
   while time.monotonic() < deadline:
      derived = {caption: field_by_caption(wizard, caption).window_text()
         for caption in ("CQ zone:", "ITU zone:", "Country:")}
      if all(derived.values()):
         break
      time.sleep(0.2)
   time.sleep(1.5)
   facts["derived_from_w4ta"] = derived
   for caption in PLACEHOLDERS:
      box = field_by_caption(wizard, caption)
      set_box(box, "", journal, caption + " (clear placeholder)")
   # Park the caret at the end of the callsign, so no box shows a selection.
   journal.perform("click the Callsign box again", field_by_caption(wizard, "Callsign:").click_input)
   journal.perform("caret to the end", lambda: field_by_caption(wizard, "Callsign:").type_keys("{END}"))
   time.sleep(0.5)
   facts["station_page_values"] = {caption: field_by_caption(wizard, caption).window_text()
      for caption in list(STATION) + list(PLACEHOLDERS) + ["CQ zone:", "ITU zone:", "Country:"]}
   journal.perform("capture Station page (shot 2)", lambda: capture(wizard, output / "02-wizard-station.png"))
   save_json(output, "02-wizard-station-texts.json", visible_texts(wizard))


def choose_wfd(app, startup, output, journal, facts):
   edits = [control for control in startup.descendants(class_name="Edit") if control.is_visible()]
   find = min(edits, key=lambda control: control.rectangle().left)
   call = new_contest_callsign(startup)
   facts["new_contest_callsign_offered"] = call.window_text()
   journal.perform("search " + CONTEST, lambda: find.set_edit_text(CONTEST))
   time.sleep(0.5)
   lists = [control for control in startup.descendants(class_name="LCLListBox") if control.is_visible()]
   if len(lists) != 1:
      raise RuntimeError("Contest list is not unique")
   from pywinauto.controls.win32_controls import ListBoxWrapper
   facts["contest_matches"] = ListBoxWrapper(lists[0].handle).texts()
   journal.perform("focus contest results", lists[0].set_focus)
   journal.perform("select first match", lambda: lists[0].type_keys("{HOME}"))
   time.sleep(0.5)
   selected = ListBoxWrapper(lists[0].handle).selected_indices()
   facts["contest_selected_raw"] = [facts["contest_matches"][index] for index in selected]
   # Observed 2026-12-09: the wrapper reports a blank row 0 before the one
   # match the list draws, and the selection as that blank row while the
   # screenshot shows Winter Field Day highlighted. So the check is that the
   # search leaves exactly one real entry and it is Winter Field Day; the
   # shot-4 screenshot is the proof of the highlight.
   real = [text for text in facts["contest_matches"] if text.strip()]
   if len(real) != 1 or CONTEST.casefold() not in real[0].casefold():
      raise AssertionError("Search did not leave Winter Field Day alone: " + repr(facts["contest_matches"]))
   if call.window_text() != "W4TA":
      journal.perform("type W4TA in the New Contest callsign", lambda: call.set_edit_text("W4TA"))
   journal.perform("leave callsign", lambda: call.type_keys("{TAB}"))
   time.sleep(0.5)
   fields = sorted([control for control in startup.descendants(class_name="Edit")
      if control.is_visible() and control.handle not in {find.handle, call.handle}
      and control.rectangle().height() < 35],
      key=lambda control: control.rectangle().top)
   facts["new_contest_fields_before"] = [{"text": control.window_text(), "rect": str(control.rectangle())}
      for control in fields]
   if len(fields) != 2:
      raise AssertionError("Expected two Winter Field Day inputs, found " + str(len(fields)))
   for field, value in zip(fields, (MY_CLASS, MY_SECTION)):
      if field.window_text() != value:
         journal.perform("focus field", field.set_focus)
         journal.perform("type " + value, lambda: field.type_keys("^a" + value))
      journal.perform("leave field", lambda: field.type_keys("{TAB}"))
      time.sleep(0.3)
   facts["new_contest_fields_after"] = [control.window_text() for control in fields]
   journal.perform("capture New Contest (shot 4)", lambda: capture(startup, output / "04-new-contest-wfd.png"))
   save_json(output, "04-new-contest-texts.json", visible_texts(startup))


def setup(root, run_name, output, journal, facts, failures):
   app = fresh_start(root, run_name, journal)
   answer_offer(app, "Yes", output, journal, facts, failures, label="01-first-launch-offer")
   wizard = wait_wizard(app, journal, output, facts)
   journal.perform("capture Station page as it opens", lambda: capture(wizard, output / "02a-wizard-station-empty.png"))
   fill_station_page(app, wizard, output, journal, facts)
   next_page(wizard, "Next >", journal)
   if not has_button(wizard, "A radio (rig control)"):
      raise AssertionError("Next did not reach the checklist")
   ticked = {control.window_text(): control.get_check_state()
      for control in wizard.descendants(class_name="Button") if control.is_visible()}
   facts["checklist"] = ticked
   journal.perform("capture checklist (shot 3)", lambda: capture(wizard, output / "03-wizard-checklist.png"))
   save_json(output, "03-wizard-checklist-texts.json", visible_texts(wizard))
   next_page(wizard, "Create configuration", journal)
   facts["done_text"] = result_memo(wizard).window_text()
   journal.perform("capture Done page", lambda: capture(wizard, output / "03b-wizard-done.png"))
   journal.perform("press Close", button(wizard, "Close").click_input)
   journal.perform("wizard closes", lambda: wizard.wait_not("visible", timeout=15))
   startup = wait_new_contest(app, journal)
   choose_wfd(app, startup, output, journal, facts)
   journal.perform("press OK", lambda: startup.child_window(title_re="&?OK", class_name="Button").click_input())
   main = app.window(title_re=MAIN_TITLE, visible_only=True)
   journal.perform("wait for main window", lambda: main.wait("visible", timeout=30))
   main = app.window(handle=main.handle)
   settle_dialogs(app, main, output, journal, facts, "after-create")
   facts["main_title_after_create"] = main.window_text()
   journal.perform("capture main after create", lambda: capture(main, output / "04b-main-after-create.png"))
   save_json(output, "04b-main-texts.json", visible_texts(main))
   close_normally(app, main, journal)
   text = log_text(root, run_name)
   facts["callbook_log_lines"] = [line for line in text.splitlines() if CALLBOOK_LOG in line]
   if facts["callbook_log_lines"]:
      failures.append("The callbook was asked: " + repr(facts["callbook_log_lines"]))
   facts["settings_my"] = (read_settings(root, run_name) or {}).get("settings", {}).get("My")
   facts["databases"] = sorted(path.name for path in logs_in(run_dir(root, run_name), "*.db"))


def band_mode(main):
   matches = [row["text"] for row in visible_texts(main) if BAND_MODE.match(row["text"])]
   if len(matches) != 1:
      raise RuntimeError("Band/mode display not unique: " + repr(matches))
   found = BAND_MODE.match(matches[0])
   return found.group(1), found.group(2), matches[0]


def press_until(main, key, want, journal, facts, label, limit=30):
   """Press KEY until the band/mode display satisfies WANT, reading it after
   every press (the start state is observed, never assumed)."""
   trail = [band_mode(main)[2]]
   for _ in range(limit):
      band, mode, _text = band_mode(main)
      if want(band, mode):
         facts.setdefault("band_mode_trails", []).append({"label": label, "key": key, "trail": trail})
         return band, mode
      journal.perform(label + ": press " + key, lambda: main.type_keys(key))
      time.sleep(0.4)
      trail.append(band_mode(main)[2])
   facts.setdefault("band_mode_trails", []).append({"label": label, "key": key, "trail": trail, "reached": False})
   raise AssertionError(label + ": not reached after " + str(limit) + " presses: " + repr(trail))


def set_band(main, band, journal, facts):
   return press_until(main, "%b", lambda b, m: b == band, journal, facts, "band " + band)


def set_mode(main, mode, journal, facts):
   return press_until(main, "%m", lambda b, m: m == mode, journal, facts, "mode " + mode, limit=5)


def focused(main, call, exchange):
   """Which entry box holds the keyboard focus, as the program left it."""
   try:
      handle = main.get_focus().handle
   except Exception as error:
      return "unknown: " + repr(error)
   if handle == call.handle:
      return "call"
   if handle == exchange.handle:
      return "exchange"
   return "other " + str(handle)


def fields_state(main):
   call, exchange = entry_fields(main)
   return {"call": call.window_text(), "exchange": exchange.window_text()}


def snapshot(main, output, name, journal):
   journal.perform("capture " + name, lambda: capture(main, output / (name + ".png")))
   save_json(output, name + "-texts.json", visible_texts(main))


def phone_enter_contact(app, main, call_text, exchange_text, output, journal, facts, label, shot=None):
   """Call, Enter, exchange, Enter -- plain Enter, phone only -- observing the
   fields after every step."""
   steps = []
   call, exchange = entry_fields(main)
   if call.window_text() or exchange.window_text():
      raise AssertionError(label + ": entry not empty at start: " + repr(fields_state(main)))
   journal.perform(label + ": focus call", call.set_focus)
   journal.perform(label + ": type " + call_text, lambda: call.type_keys(call_text))
   steps.append({"after": "typed call", **fields_state(main)})
   journal.perform(label + ": Enter in call field", lambda: call.type_keys("{ENTER}"))
   time.sleep(0.8)
   steps.append({"after": "Enter in call", **fields_state(main), "focus": focused(main, call, exchange),
      "others": [w.window_text() for w in other_visible_windows(app, main)]})
   if other_visible_windows(app, main):
      facts[label] = steps
      raise AssertionError(label + ": a window appeared after Enter in the call field")
   # The operator's path: type where the program put the caret, and press
   # Enter there -- no focus moved and nothing cleared by the driver.
   journal.perform(label + ": type " + exchange_text + " at the caret",
      lambda: send_keys(exchange_text, with_spaces=True))
   time.sleep(0.4)
   steps.append({"after": "typed exchange", **fields_state(main), "focus": focused(main, call, exchange)})
   if shot:
      snapshot(main, output, shot, journal)
   journal.perform(label + ": Enter at the caret", lambda: send_keys("{ENTER}"))
   time.sleep(1.0)
   steps.append({"after": "Enter in exchange", **fields_state(main), "others": [w.window_text() for w in other_visible_windows(app, main)]})
   facts[label] = steps
   return steps[-1]


def ctrl_enter_contact(app, main, call_text, exchange_text, journal, facts, label):
   steps = []
   call, exchange = entry_fields(main)
   if call.window_text() or exchange.window_text():
      raise AssertionError(label + ": entry not empty at start")
   journal.perform(label + ": focus call", call.set_focus)
   journal.perform(label + ": type " + call_text, lambda: call.type_keys(call_text))
   journal.perform(label + ": Ctrl+Enter (no CW)", lambda: call.type_keys("^{ENTER}"))
   time.sleep(0.6)
   steps.append({"after": "Ctrl+Enter in call", **fields_state(main)})
   if exchange.window_text():
      steps.append({"note": "exchange was pre-filled", "prefill": exchange.window_text()})
      journal.perform(label + ": clear pre-filled exchange", lambda: exchange.set_edit_text(""))
   journal.perform(label + ": focus exchange", exchange.set_focus)
   journal.perform(label + ": type " + exchange_text, lambda: exchange.type_keys(exchange_text, with_spaces=True))
   journal.perform(label + ": Ctrl+Enter (no CW)", lambda: exchange.type_keys("^{ENTER}"))
   time.sleep(0.8)
   steps.append({"after": "Ctrl+Enter in exchange", **fields_state(main)})
   if call.window_text():
      journal.perform(label + ": second Ctrl+Enter (CQ logging stage)", lambda: exchange.type_keys("^{ENTER}"))
      time.sleep(0.8)
      steps.append({"after": "second Ctrl+Enter", **fields_state(main)})
   facts[label] = steps
   return steps[-1]


def clear_entry(main, journal, label):
   for _ in range(3):
      state = fields_state(main)
      if not state["call"] and not state["exchange"]:
         return
      journal.perform(label + ": Escape", lambda: main.type_keys("{ESC}"))
      time.sleep(0.4)
   if any(fields_state(main).values()):
      raise AssertionError(label + ": entry did not clear with Escape: " + repr(fields_state(main)))


def operator_login(app, main, output, journal, facts):
   call, _exchange = entry_fields(main)
   journal.perform("focus call field", call.set_focus)
   journal.perform("type OPON", lambda: call.type_keys("OPON"))
   journal.perform("capture OPON typed", lambda: capture(main, output / "05a-opon-typed.png"))
   journal.perform("Enter after OPON", lambda: call.type_keys("{ENTER}"))
   prompt = None
   deadline = time.monotonic() + 8
   while time.monotonic() < deadline:
      others = other_visible_windows(app, main)
      if others:
         prompt = others[0]
         break
      time.sleep(0.2)
   if prompt is None:
      facts["opon_prompt"] = None
      facts["after_opon_enter"] = fields_state(main)
      snapshot(main, output, "05-no-opon-prompt", journal)
      raise AssertionError("No prompt appeared after OPON + Enter")
   prompt = app.window(handle=prompt.handle)
   facts["opon_prompt"] = window_record(app, prompt)
   journal.perform("capture OPON prompt empty", lambda: capture(prompt, output / "05b-opon-prompt-empty.png"))
   edits = [control for control in prompt.descendants(class_name="Edit") if control.is_visible()]
   if len(edits) != 1:
      raise AssertionError("OPON prompt has " + str(len(edits)) + " edits")
   journal.perform("type NY4I in the prompt", lambda: edits[0].type_keys(OPERATOR))
   time.sleep(0.4)
   facts["opon_prompt_typed"] = edits[0].window_text()
   journal.perform("capture OPON prompt with NY4I (shot 5)", lambda: capture(prompt, output / "05-opon-prompt.png"))
   journal.perform("Enter in the prompt", lambda: edits[0].type_keys("{ENTER}"))
   prompt.wait_not("visible", timeout=10)
   time.sleep(0.8)
   others = other_visible_windows(app, main)
   if others:
      facts["after_opon_window"] = window_record(app, others[0])
      capture(others[0], output / "06-unexpected-after-opon.png")
      raise AssertionError("A window appeared after the operator login")
   facts["after_opon_fields"] = fields_state(main)
   snapshot(main, output, "06-main-after-opon", journal)


def log_phase(root, run_name, output, journal, facts, failures):
   databases = sorted(logs_in(run_dir(root, run_name), "*.db"))
   if len(databases) != 1:
      raise RuntimeError("Expected the one Winter Field Day log, found " + repr(databases))
   database = databases[0]
   app = journal.perform("launch the Winter Field Day log", lambda: launch(root, run_name, database.name))
   (run_dir(root, run_name) / "bench-workflow.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   facts["_app"] = app
   main = app.window(title_re=MAIN_TITLE, visible_only=True)
   journal.perform("wait for main window", lambda: main.wait("visible", timeout=30))
   main = app.window(handle=main.handle)
   settle_dialogs(app, main, output, journal, facts, "after-open")
   main.wait("enabled", timeout=10)
   facts["main_title"] = main.window_text()
   facts["start_band_mode"] = band_mode(main)
   snapshot(main, output, "00-main-opened", journal)

   operator_login(app, main, output, journal, facts)

   # Phone on 20 m: call, Enter, exchange, Enter.
   set_band(main, "20", journal, facts)
   set_mode(main, "SSB", journal, facts)
   facts["k4abc_band_mode"] = band_mode(main)
   result = phone_enter_contact(app, main, "K4ABC", "2M EPA", output, journal, facts, "phone_k4abc",
      shot="07-call-and-exchange-before-logging")
   snapshot(main, output, "07b-after-enter-k4abc", journal)
   if result["call"] or result["exchange"]:
      facts["k4abc_not_cleared"] = result
      clear_entry(main, journal, "after K4ABC")
   # The exchange the other way round.
   result = phone_enter_contact(app, main, "K4DEF", "EPA 2M", output, journal, facts, "phone_k4def_reversed")
   snapshot(main, output, "07c-after-enter-k4def-reversed", journal)
   if result["call"] or result["exchange"]:
      facts["k4def_not_cleared"] = result
      snapshot(main, output, "07d-k4def-reversed-refused", journal)
      clear_entry(main, journal, "after K4DEF")

   # CW on 40 m, Ctrl+Enter.
   set_band(main, "40", journal, facts)
   set_mode(main, "CW", journal, facts)
   facts["cw_band_mode"] = band_mode(main)
   ctrl_enter_contact(app, main, "N4CWX", "1H NFL", journal, facts, "cw_n4cwx")

   # Digital on 20 m, Ctrl+Enter, if the mode key offers it.
   set_band(main, "20", journal, facts)
   try:
      set_mode(main, "DIGI", journal, facts)
      facts["digital_band_mode"] = band_mode(main)
      ctrl_enter_contact(app, main, "KB4DIG", "1O GA", journal, facts, "digital_kb4dig")
   except AssertionError as error:
      facts["digital_unavailable"] = str(error)
   snapshot(main, output, "08-after-contacts", journal)

   # Dupe: K4ABC again on 20 m phone.
   set_mode(main, "SSB", journal, facts)
   call, exchange = entry_fields(main)
   journal.perform("dupe: focus call", call.set_focus)
   journal.perform("dupe: type K4ABC", lambda: call.type_keys("K4ABC"))
   time.sleep(0.8)
   snapshot(main, output, "09a-dupe-typed", journal)
   journal.perform("dupe: Enter", lambda: call.type_keys("{ENTER}"))
   time.sleep(1.0)
   facts["dupe_after_enter"] = fields_state(main)
   others = other_visible_windows(app, main)
   if others:
      facts["dupe_window"] = window_record(app, others[0])
      capture(others[0], output / "09-dupe-window.png")
   snapshot(main, output, "09-dupe-after-enter", journal)
   if others:
      raise AssertionError("A window appeared on the dupe; stopping without answering it")
   clear_entry(main, journal, "after dupe")

   # Refused exchange: 2M XYZ.
   result = phone_enter_contact(app, main, "W4XYZ", "2M XYZ", output, journal, facts, "refused_w4xyz")
   snapshot(main, output, "10-refused-exchange", journal)
   facts["refused_after_enter"] = result
   if result["call"] or result["exchange"]:
      clear_entry(main, journal, "after refused exchange")
   snapshot(main, output, "10b-after-escape", journal)

   close_normally(app, main, journal)
   facts.pop("_app", None)
   for suffix in ("", "-wal", "-shm"):
      source = Path(str(database) + suffix)
      if source.exists():
         shutil.copy2(source, output / (database.name + suffix))
   facts["database"] = database.name


def run(root, run_name, output, journal, phase):
   root = Path(root)
   facts = {"phase": phase}
   failures = []
   try:
      if phase == "bench-wfd-slides-setup":
         setup(root, run_name, output, journal, facts, failures)
      elif phase == "bench-wfd-slides-log":
         log_phase(root, run_name, output, journal, facts, failures)
      else:
         raise ValueError(phase)
   except BaseException:
      app = facts.pop("_app", None)
      try:
         if app is None:
            owned = json.loads((run_dir(root, run_name) / "owned-process.json").read_text(encoding="utf-8"))
            app = Application(backend="win32").connect(process=owned["pid"])
         if app.is_process_running():
            describe_windows(app, output)
            capture(app.top_window(), output / "failure.png")
            if "[CRASH] LCL: unhandled" not in log_text(root, run_name):
               app.kill()
      except Exception as error:
         (output / "diagnostic-error.txt").write_text(repr(error), encoding="utf-8")
      raise
   finally:
      facts.pop("_app", None)
      save_json(output, "slide-facts.json", facts)
   return {"passed": not failures, "failures": failures, "note": "Capture job; see slide-facts.json"}
