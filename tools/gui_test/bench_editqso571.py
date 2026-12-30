"""Issue 580: a contact corrected in the "Exchange Received" box of Edit QSO.

   bench-editqso571   Two logs made by New Contest. In each, three contacts come in by
                      ADIF and one is typed. Both files are exported, the contacts are
                      corrected in the window, and both files are exported again. Every
                      whole record and every whole QSO: line must be the one from before
                      with the correction in it, and nothing of the old exchange left.

   ARRL Field Day     W5XZZ 2A NTX -> 4A WPA; N9XZZ, typed, 1D IN -> OH 5A, the section
                      first; K7XZZ 3A NV -> 3A QQQ, which is refused, and then 3A UT;
                      W4XZZ saved with nothing changed.
   Parks on the Air   W5XZZ CA -> OH; K7XZZ NV TOM -> UT;
                      W4XZZ US-0663 GA -> US-0008 SC, park and state; N9XZZ, typed, a
                      park alone, saved with nothing changed.

   bench-editqso571-state   Issue 571: the State/Prov box itself, in a POTA log, for
                      contacts whose exchange text does not give the state. W5XZZ came
                      with a state and nothing else (CA -> OH, and the QTH that
                      was a copy of it), K7XZZ with a park and a state (NV -> UT), N9XZZ
                      was typed with a park alone (none -> WI), and W4XZZ is saved with
                      nothing changed. No contact shows a box that POTA does not use.

THE GRAY BOXES are the ones this contact's exchange text gives (rules 2, 4 and 5 of the
issue): a box is found by its place (qso_entry.main_edits). The reason of a refusal is
drawn by the form and has no window, so it is read by OCR and must be red.

The log grid paints its cells, so grid-*.png are for a person to see.
"""

from datetime import datetime, timezone
import re
import time

from PIL import Image, ImageGrab
from pywinauto.controls.hwndwrapper import HwndWrapper

from adif_fixtures import record
from bench_adif_dx import records
from bench_dx_party import seed_call
from bench_editqso475 import close_editor, dump_edits, editor_edits, open_row, opened_call, qso_grid, save_button
from bench_exports import run_export
from bench_import import import_file
from bench_mcd_ok import ok_button
from bench_parks398 import choose_pota, expect
from fixture_data import contacts
from input_checks import keys_for
from input_ui import dismiss, new_windows, ocr, owned_windows, window_body
from prefs_run import PrefsRun, guarded
from preferences_audit import focus_info
from qso_entry import entry_fields, log_without_cw, main_edits
from session import capture

HOME = "NY4I"
CALLS = ("W5XZZ", "K7XZZ", "W4XZZ", "N9XZZ")
FIELD_DAY = (("W5XZZ", {"CLASS": "2A", "ARRL_SECT": "NTX", "SRX_STRING": "2A NTX"}),
   ("K7XZZ", {"CLASS": "3A", "ARRL_SECT": "NV", "SRX_STRING": "3A NV"}),
   ("W4XZZ", {"CLASS": "1D", "ARRL_SECT": "GA", "SRX_STRING": "1D GA"}))
PARKS = (("W5XZZ", {"STATE": "CA", "SRX_STRING": "599 CA"}),
   ("K7XZZ", {"STATE": "NV", "NAME": "TOM", "SRX_STRING": "599 NV TOM"}),
   ("W4XZZ", {"STATE": "GA", "SIG": "POTA", "SIG_INFO": "US-0663", "POTA_REF": "US-0663", "SRX_STRING": "599 US-0663 GA"}))
# The state is not in the exchange text of these, so its box can be typed in.
STATES = (("W5XZZ", {"STATE": "CA"}),
   ("K7XZZ", {"STATE": "NV", "SIG": "POTA", "SIG_INFO": "US-0663", "POTA_REF": "US-0663", "SRX_STRING": "599 US-0663"}),
   ("W4XZZ", {"STATE": "GA", "SIG": "POTA", "SIG_INFO": "US-0008", "POTA_REF": "US-0008", "SRX_STRING": "599 US-0008"}))
# The boxes only a few contests use, and which POTA is not one of (issue 571).
NOT_IN_POTA = ("Age", "Chapter", "Check", "Class", "Precedence", "Prefecture")
# What a correction may change in the row; the other columns must stay.
MAY_CHANGE = {"exchange_received", "rcvd_class", "rcvd_qth", "domestic_qth", "domestic_mult", "server_dirty"}
# What is ours in an ADIF record, and so may repeat a word of the old exchange.
OURS = ("CALL", "STX_STRING", "MY_ARRL_SECT", "MY_STATE")
# What the exchange never gives here.
NEVER_GRAY = ("call", "frequency", "operator", "number_sent", "rst_sent", "rst_received")


def write_adif(path, entries):
   text = "<ADIF_VER:5>3.1.6\n<EOH>\n"
   for index, (call, tags) in enumerate(entries):
      text += record({"CALL": call, "BAND": "20m", "MODE": "CW", "QSO_DATE": datetime.now(timezone.utc).strftime("%Y%m%d"),
         "TIME_ON": "00%02d00" % index, "RST_SENT": "599", "RST_RCVD": "599", **tags})
   path.write_text(text, encoding="ascii")
   return path


def qso_lines(text):
   """{call: the words of its QSO: line} of a Cabrillo file."""
   lines = [line.split() for line in text.splitlines() if line.startswith("QSO:")]
   found = {call: words for words in lines for call in CALLS if call in words}
   expect(len(found) == len(lines), "QSO: lines: " + repr(lines))
   return found


def words_of(value):
   return set(re.split(r"[\s,/]+", str(value).upper()))


class EditRun(PrefsRun):
   def __init__(self, *arguments):
      super().__init__(*arguments)
      self.row_y = {}
      self.part = ""

   def rows(self):
      return {row["callsign"]: row for row in contacts(self.database())}

   def grid_picture(self, name):
      path = self.output / ("grid-" + self.part + "-" + name + ".png")
      ImageGrab.grab().save(path)   # the clocks of the main window may keep capture() waiting

   # -- the window --------------------------------------------------------------
   def open_contact(self, call):
      """Edit QSO on CALL, known by its callsign box: a row is tried where it was
      last, then every row is."""
      height = qso_grid(self.main).rectangle().height()
      places = ([self.row_y[call]] if call in self.row_y else []) + list(range(27, height - 6, 9))
      tried = []
      for y in places:
         opened = open_row(self.app, self.main, y, self.journal)
         if opened is None:
            tried.append((y, None))
            continue
         time.sleep(0.4)
         editor = self.app.window(handle=opened.handle)
         found = opened_call(editor, CALLS)
         tried.append((y, found))
         if found:
            self.row_y[found] = y
         if found == call:
            return editor
         close_editor(editor, self.journal, "not " + call)
      raise RuntimeError("No row opened " + call + ": " + repr(tried))

   def look(self, editor, call, name):
      """(the boxes, {name: text}, the names of the gray ones), with a picture."""
      boxes = main_edits(editor, call)
      special = sorted([c for c in editor_edits(editor) if c.parent().window_text() == "Contest Specific"],
         key=lambda c: (c.rectangle().top, c.rectangle().left))
      expect(len(special) == 1, "Contest Specific holds " + repr([c.window_text() for c in special]))
      boxes["specific"] = special[0]   # Class in Field Day, Parks worked in POTA
      capture(editor, self.output / (self.part + "-" + call + "-" + name + ".png"), focus=False)
      texts = {key: box.window_text().strip() for key, box in boxes.items()}
      if (texts["rst_sent"], texts["rst_received"]) != ("599", "599"):
         raise RuntimeError("The boxes are not where they are taken to be: " + repr(dump_edits(editor)))
      return boxes, texts, {key for key, box in boxes.items() if not box.is_enabled()}

   def judge(self, seen, gray, shown, own_gray, free):
      """SHOWN is in the boxes; OWN_GRAY, what the text gives, is gray and FREE is not."""
      wrong = {key: (seen[key], value) for key, value in shown.items() if seen[key] != value}
      expect(not wrong, "Shown, wanted: " + repr(wrong))
      expect(own_gray <= gray and not gray & (set(free) | set(NEVER_GRAY)),
         "Gray: " + repr(sorted(gray)) + ", wanted gray " + repr(sorted(own_gray)) + ", free " + repr(sorted(free)))

   def reason(self, editor, boxes, name):
      """The words in the row under the exchange box, '' for none; and whether they are red."""
      box = boxes["exchange"].rectangle()
      path = self.output / (self.part + "-reason-" + name + ".png")
      capture(editor, path, region=(box.left, box.bottom + 1, box.right, boxes["dx"].rectangle().top - 1), focus=False)
      with Image.open(path) as image:
         red = sum(1 for r, g, b in image.convert("RGB").getdata() if r > 150 and g < 110 and b < 110)
      return ocr(path), red

   def type_exchange(self, boxes, text):
      box = HwndWrapper(boxes["exchange"].handle)
      box.click_input()
      self.journal.perform("Exchange Received to " + text, lambda: box.type_keys("{HOME}+{END}{DEL}" + keys_for(text),
         with_spaces=True, pause=0.02))
      if box.window_text() != text:
         raise RuntimeError("The box took " + repr(box.window_text()))
      self.journal.perform("Tab out of it", lambda: box.type_keys("{TAB}"))
      time.sleep(0.5)

   def press_save(self, editor):
      """Save, and OK or Yes to what is asked; the texts of those boxes."""
      pid, handle, said = self.app.process, editor.handle, []
      known = set(owned_windows(pid))
      expect(save_button(editor).is_enabled(), "Save is gray")
      self.journal.perform("press Save", save_button(editor).click_input)
      deadline = time.monotonic() + 3
      while time.monotonic() < deadline and self.visible(handle):
         for box in new_windows(pid, known):
            said.append(window_body(self.app, box))
            ImageGrab.grab().save(self.output / ("%s-said-%d.png" % (self.part, len(list(self.output.glob("*-said-*.png"))) + 1)))
            dismiss(self.app, box, self.journal, ("Yes", "OK"))
            deadline = time.monotonic() + 3
         time.sleep(0.15)
      time.sleep(0.8)
      return said

   def visible(self, handle):
      return handle in owned_windows(self.app.process)

   def step(self, name, action):
      passed = super().step(self.part + "-" + name, action)
      if not passed and self.main is not None and self.app.is_process_running():
         for handle, (_, title) in owned_windows(self.app.process).items():
            if title == "Edit QSO":   # a failed step left it open
               known = set(owned_windows(self.app.process))
               self.app.window(handle=handle).type_keys("{ESC}")
               time.sleep(1.0)
               for box in new_windows(self.app.process, known):
                  dismiss(self.app, box, self.journal, ("No",))
      return passed

   # -- one contact ------------------------------------------------------------
   def only_changed(self, before, call):
      """The row of CALL, of which only MAY_CHANGE changed; no other contact did."""
      after = self.rows()
      others = [other for other in before if other != call and before[other] != after.get(other)]
      expect(not others and set(before) == set(after), "Other contacts changed: " + repr(others))
      changed = {column: (before[call][column], value) for column, value in after[call].items() if before[call][column] != value}
      # A contact typed with no radio has no submode; the editor fills it in from the
      # mode at any save (uEditQSO, "widen it"). That one pair, and no other.
      if changed.get("submode") == ("NoMode", before[call]["mode"]):
         del changed["submode"]
      also = {column: pair for column, pair in changed.items() if column not in MAY_CHANGE}
      expect(not also, "Also changed: " + repr(also))
      return changed

   def correct(self, call, old, new, shown, gray, free=(), refused=None):
      """The exchange of CALL from OLD to NEW. SHOWN: the boxes once it is left, still
      unsaved. REFUSED: a text typed first, that this contest cannot read."""
      before, seen = self.rows(), {}
      if refused:   # an entry half typed, that must not be touched
         fields = entry_fields(self.main)
         for field, text in zip(fields, ("K1XZZ", "1D")):
            field.click_input()
            field.type_keys(text)
         entry = [field.window_text() for field in fields]
      editor = self.open_contact(call)
      boxes, seen["opened"], seen["gray_opened"] = self.look(editor, call, "opened")
      self.judge(seen["opened"], seen["gray_opened"], {"exchange": old}, gray, free)
      expect(not save_button(editor).is_enabled(), "Save is on for an untouched contact")
      if refused:
         self.refuse(editor, boxes, call, refused, before, seen)
      self.type_exchange(boxes, new)
      boxes, seen["corrected"], seen["gray_corrected"] = self.look(editor, call, "corrected")
      self.judge(seen["corrected"], seen["gray_corrected"], dict(shown, exchange=new), gray, free)
      words, red = self.reason(editor, boxes, call + "-corrected")
      expect(red == 0 and not words, "A reason stands under a good exchange: " + repr((words, red)))
      expect(self.rows() == before, "The log changed before Save")
      seen["said"] = self.press_save(editor)
      expect(not self.visible(editor.handle), "Save left the window open: " + repr(seen["said"]))
      if refused:
         expect([field.window_text() for field in fields] == entry, "The entry fields hold "
            + repr([field.window_text() for field in fields]) + ", not " + repr(entry))
         self.clear_entry()
      seen["changed"] = self.only_changed(before, call)
      expect(seen["changed"].get("exchange_received") == (old, new), "Stored: " + repr(seen["changed"]))
      self.grid_picture(call + "-saved")
      self.facts[self.part + "-" + call] = seen
      return seen["changed"]

   def group_texts(self, editor, boxes, call):
      """{group: what it says, its captions included (OCR)}: the contact's own boxes and
      Contest Specific. The group under them holds OUR values, with a Check and a
      Precedence of its own, and is left out."""
      own = boxes["specific"].parent().rectangle()
      areas = {"main": (own.left, boxes["call"].rectangle().top - 4, own.right, own.top - 2),
         "specific": (own.left, own.top, own.right, own.bottom)}
      found = {}
      for name, area in areas.items():
         path = self.output / (self.part + "-" + call + "-group-" + name + ".png")
         capture(editor, path, region=area, focus=False)
         found[name] = ocr(path)
      if "Parks worked" not in found["specific"] or "Callsign" not in found["main"]:
         raise RuntimeError("The captions were not read: " + repr(found))
      return found

   def correct_state(self, call, old, new, wanted):
      """The State/Prov box of CALL from OLD to NEW, saved. WANTED: {column: (before,
      after)} of all that changes in the row."""
      before, seen = self.rows(), {}
      self.facts[self.part + "-" + call] = seen
      editor = self.open_contact(call)
      boxes, seen["opened"], gray = self.look(editor, call, "opened")
      seen["gray_opened"] = sorted(gray)
      seen["groups"] = self.group_texts(editor, boxes, call)
      expect(seen["opened"]["state"] == old and "state" not in gray, "State/Prov is " + repr(seen["opened"]["state"])
         + (", gray" if "state" in gray else ""))
      offered = [word for word in NOT_IN_POTA for text in seen["groups"].values() if re.search(r"\b" + word + r"\b", text, re.I)]
      expect(not offered, "A POTA contact is offered " + repr(offered))
      box = HwndWrapper(boxes["state"].handle)
      box.click_input()
      self.journal.perform("State/Prov to " + new, lambda: box.type_keys("{HOME}+{END}{DEL}" + new + "{TAB}"))
      time.sleep(0.5)
      _, seen["corrected"], _ = self.look(editor, call, "corrected")
      expect(seen["corrected"]["state"] == new, "The box took " + repr(seen["corrected"]["state"]))
      expect(self.rows() == before, "The log changed before Save")
      seen["said"] = self.press_save(editor)
      expect(not self.visible(editor.handle), "Save left the window open: " + repr(seen["said"]))
      after = self.rows()
      expect(set(before) == set(after) and all(before[other] == after[other] for other in before if other != call),
         "Another contact changed")
      seen["changed"] = {column: (before[call][column], value) for column, value in after[call].items() if before[call][column] != value}
      self.grid_picture(call + "-saved")
      expect(seen["changed"] == wanted, "Changed: " + repr(seen["changed"]) + ", wanted " + repr(wanted))
      return seen["changed"]

   def refuse(self, editor, boxes, call, text, before, seen):
      self.type_exchange(boxes, text)
      _, after, gray = self.look(editor, call, "refused")
      same = {key: (seen["opened"][key], value) for key, value in after.items()
         if key != "exchange" and value != seen["opened"][key]}
      expect(after["exchange"] == text and not same, "The refused exchange changed boxes: " + repr(same))
      expect(gray == seen["gray_opened"], "The refused exchange changed which boxes are gray: " + repr(sorted(gray)))
      seen["reason"], red = self.reason(editor, boxes, call + "-refused")
      seen["said_refused"] = self.press_save(editor)
      expect(self.visible(editor.handle), "Save closed the window on a refused exchange")
      said = [body for body in seen["said_refused"] if "Save changes" not in body]
      expect(len(said) == 1 and "QQQ" in said[0], "Save said " + repr(seen["said_refused"]))
      # OCR takes some letters for others, so the longer words are compared.
      told = [word for word in re.findall(r"[A-Za-z]{4,}", said[0]) if word.lower() in seen["reason"].lower()]
      expect(red > 20 and len(told) >= 2, "Under the box in red: " + repr((seen["reason"], red, said)))
      expect(focus_info(editor)["handle"] == boxes["exchange"].handle, "The keyboard is not in the exchange box")
      expect(self.rows() == before, "A refused exchange changed the log")

   def saved_unchanged(self, call, gray, free, held=None):
      """Save after a key typed and taken back: the row is the same to the last column."""
      before = self.rows()
      editor = self.open_contact(call)
      boxes, seen, now_gray = self.look(editor, call, "untouched")
      self.judge(seen, now_gray, held or {}, gray, free)
      self.journal.perform("X and Backspace in Operator", lambda: boxes["operator"].type_keys("{END}X{BACKSPACE}"))
      said = self.press_save(editor)
      expect(not self.visible(editor.handle), "Save left the window open: " + repr(said))
      changed = self.only_changed(before, call)
      expect(set(changed) <= {"server_dirty"}, "Saved unchanged, but " + repr(changed))
      return {"boxes": seen, "gray": sorted(now_gray)}

   # -- the files -----------------------------------------------------------------
   def export_both(self, name):
      """(ADIF records, QSO: lines) by call, the Cabrillo only where the contest has one."""
      folder = self.output / (self.part + "-" + name)
      folder.mkdir(exist_ok=True)
      adif, _ = run_export(self.app, self.main, self.root, self.run_name, folder, self.journal, "adif", name)
      expect(adif is not None, "No ADIF")
      if self.part == "pota":   # POTA takes ADIF only and has no Cabrillo layout (uContestPOTA)
         return records(adif), {}
      cabrillo, _ = run_export(self.app, self.main, self.root, self.run_name, folder, self.journal, "cabrillo", name)
      return records(adif), qso_lines(cabrillo)


def compare_files(before, after, corrections):
   """CORRECTIONS: {call: (tags of its record, received words of its QSO: line,
   words of the old exchange)}. A tag of None is one that is gone."""
   wrong = []
   for kind, old, new in (("ADIF", before[0], after[0]), ("QSO:", before[1], after[1])):
      if kind == "QSO:" and not old and not new:
         continue
      if set(old) != set(CALLS) or set(new) != set(CALLS):
         raise AssertionError(kind + " holds " + repr((sorted(old), sorted(new))))
   for call in CALLS:
      tags, received, gone = corrections.get(call, ({}, None, ()))
      wanted = {tag: value for tag, value in dict(before[0][call], **tags).items() if value is not None}
      record_now = {tag: value.strip() for tag, value in after[0][call].items()}
      differ = {tag: (record_now.get(tag), wanted.get(tag, "").strip() or None) for tag in set(record_now) | set(wanted)
         if (record_now.get(tag) or None) != ((wanted.get(tag) or "").strip() or None)}
      if differ:
         wrong.append(call + " ADIF, wanted: " + repr(differ))
      left = [(tag, value) for tag, value in record_now.items() if tag not in OURS and words_of(value) & set(gone)]
      if gone and not any(words_of(value) & set(gone) for value in before[0][call].values()):
         raise RuntimeError("The first export did not hold the old exchange of " + call)
      if left:
         wrong.append(call + " still says " + repr(left))
      if not before[1]:
         continue
      line = before[1][call]
      place = line.index(call) + 1
      if received is not None:
         line = line[:place] + received + line[place + len(received):]
      if after[1][call] != line:
         wrong.append(call + " QSO: " + repr(after[1][call]) + ", wanted " + repr(line))
   expect(not wrong, "; ".join(wrong))


def judged_files(run, kept, corrections):
   def action():
      kept["after"] = run.export_both("after")
      run.facts[run.part + "_files"] = {call: {name: (kept[name][0].get(call), kept[name][1].get(call)) for name in ("before", "after")}
         for call in CALLS}
      compare_files(kept["before"], kept["after"], corrections)
      return {call: " ".join(words) for call, words in kept["after"][1].items()}
   return action


def filled(run, entries, typed, held):
   """The three imported, one typed, and both files as they are before any correction."""
   def action():
      said = import_file(run.app, run.main, write_adif(run.run / (run.part + ".adi"), entries), run.database(), run.output, run.journal)
      time.sleep(1.5)
      log_without_cw(run.main, *typed, run.journal)
      time.sleep(1.0)
      stored = {call: row["exchange_received"] for call, row in run.rows().items()}
      run.facts[run.part + "_held"] = stored
      expect(stored == held, "The log holds " + repr(stored))
      run.grid_picture("filled")
      return {"said": said, "rows": run.rows()}
   return action


def restarted(run):
   """What was saved is what a new start reads."""
   stored = run.rows()
   run.close()
   run.open_log()
   expect(run.rows() == stored, "After a restart: " + repr(run.rows()))
   run.grid_picture("restarted")


def field_day(run):
   run.part, kept = "fd", {}
   gray = {"specific", "qth"}   # the class and the section
   if not run.step("create", lambda: run.create_log("ARRL Field Day", HOME, ("2A", "WCF"), may_warn=True)):
      return
   if not run.step("fill", filled(run, FIELD_DAY, ("N9XZZ", "1D IN"),
         {"W5XZZ": "2A NTX", "K7XZZ": "3A NV", "W4XZZ": "1D GA", "N9XZZ": "1D IN"})):
      return
   if not run.step("files-before", lambda: kept.update(before=run.export_both("before"))):
      return
   run.step("imported-unchanged", lambda: run.saved_unchanged("W4XZZ", gray, (), {"exchange": "1D GA", "specific": "1D", "qth": "GA"}))
   # A section of three letters, which no state is.
   run.step("section-unchanged", lambda: run.saved_unchanged("W5XZZ", gray, (), {"exchange": "2A NTX", "qth": "NTX"}))
   run.step("class-first", lambda: run.correct("W5XZZ", "2A NTX", "4A WPA", {"specific": "4A", "qth": "WPA"}, gray))
   run.step("section-first", lambda: run.correct("N9XZZ", "1D IN", "OH 5A", {"specific": "5A", "qth": "OH"}, gray))
   run.step("refused-then-saved", lambda: run.correct("K7XZZ", "3A NV", "3A UT", {"specific": "3A", "qth": "UT"}, gray,
      refused="3A QQQ"))
   run.step("files", judged_files(run, kept, {
      "W5XZZ": ({"SRX_STRING": "4A WPA", "CLASS": "4A", "ARRL_SECT": "WPA", "QTH": "WPA", "STATE": "PA"}, ["4A", "WPA"], ("2A", "NTX", "TX")),
      "N9XZZ": ({"SRX_STRING": "OH 5A", "CLASS": "5A", "ARRL_SECT": "OH", "QTH": "OH", "STATE": "OH"}, ["5A", "OH"], ("1D", "IN")),
      "K7XZZ": ({"SRX_STRING": "3A UT", "ARRL_SECT": "UT", "QTH": "UT", "STATE": "UT"}, ["3A", "UT"], ("NV", "QQQ"))}))
   run.step("restart", lambda: restarted(run))


def new_pota(run):
   run.start_another()
   run.new_contest()
   choose_pota(run, run.app)
   run.journal.perform("click OK", lambda: ok_button(run.startup).click_input())
   run.take_main(may_warn=True)
   return run.main.window_text()


def states(run):
   run.part, kept, run.row_y = "pota", {}, {}
   if not run.step("create", lambda: new_pota(run)):
      return
   if not run.step("fill", filled(run, STATES, ("N9XZZ", "US-0002"),
         {"W5XZZ": None, "K7XZZ": "US-0663", "W4XZZ": "US-0008", "N9XZZ": "US-0002"})):
      return
   if not run.step("files-before", lambda: kept.update(before=run.export_both("before"))):
      return
   run.step("unchanged", lambda: run.saved_unchanged("W4XZZ", {"specific", "qth"}, {"state"}, {"state": "GA", "specific": "US-0008"}))
   run.step("state-alone", lambda: run.correct_state("W5XZZ", "CA", "OH",
      {"domestic_qth": ("CA", "OH"), "domestic_mult": ("CA", "OH"), "rcvd_qth": ("CA", "OH"), "server_dirty": (0, 1)}))
   run.step("park-and-state", lambda: run.correct_state("K7XZZ", "NV", "UT",
      {"domestic_qth": ("NV", "UT"), "domestic_mult": ("NV", "UT"), "server_dirty": (0, 1)}))
   run.step("park-alone", lambda: run.correct_state("N9XZZ", "", "WI",
      {"domestic_qth": (None, "WI"), "domestic_mult": (None, "WI"), "server_dirty": (0, 1)}))
   run.step("files", judged_files(run, kept, {"W5XZZ": ({"QTH": "OH", "STATE": "OH"}, None, ("CA",)),
      "K7XZZ": ({"STATE": "UT"}, None, ("NV",)), "N9XZZ": ({"STATE": "WI"}, None, ())}))
   run.step("restart", lambda: restarted(run))


def parks(run):
   run.part, kept, run.row_y = "pota", {}, {}
   if not run.step("create", lambda: new_pota(run)):
      return
   if not run.step("fill", filled(run, PARKS, ("N9XZZ", "US-0002"),
         {"W5XZZ": "CA", "K7XZZ": "NV TOM", "W4XZZ": "US-0663 GA", "N9XZZ": "US-0002"})):
      return
   if not run.step("files-before", lambda: kept.update(before=run.export_both("before"))):
      return
   # Rule 5: a park alone leaves State/Prov free.
   run.step("park-alone-unchanged", lambda: run.saved_unchanged("N9XZZ", {"specific", "qth"}, {"state"},
      {"exchange": "US-0002", "specific": "US-0002"}))
   run.step("state", lambda: run.correct("W5XZZ", "CA", "OH", {"state": "OH"}, {"state"}))
   # Rule 3: the name came from its own ADIF tag, not from the exchange, so it stays.
   run.step("a-word-taken-out", lambda: run.correct("K7XZZ", "NV TOM", "UT", {"state": "UT", "name": "TOM"}, {"state"}, {"name"}))
   run.step("park-and-state", lambda: run.correct("W4XZZ", "US-0663 GA", "US-0008 SC", {"specific": "US-0008", "state": "SC", "qth": ""},
      {"specific", "state", "qth"}))
   run.step("files", judged_files(run, kept, {
      "W5XZZ": ({"SRX_STRING": "OH", "QTH": "OH", "STATE": "OH"}, None, ("CA",)),
      "K7XZZ": ({"SRX_STRING": "UT", "QTH": "UT", "STATE": "UT"}, None, ("NV", "TOM")),
      "W4XZZ": ({"SRX_STRING": "US-0008", "QTH": "US-0008", "STATE": "SC", "SIG_INFO": "US-0008", "POTA_REF": "US-0008"}, None, ("US-0663", "GA"))}))
   run.step("restart", lambda: restarted(run))


def steps(run):
   field_day(run)
   parks(run)


def run(root, run_name, output, journal, phase):
   job = EditRun(root, run_name, output, journal)

   def station(data):
      seed_call(HOME)(data)
      # The start-up check for a newer country file asks a web site. And no CW.
      data["settings"].update({"Country": {"UpdateCheckOnStartup": False}, "Cw": {"Enable": False}})
   job.seed(station)
   return guarded(job, lambda: states(job) if phase == "bench-editqso571-state" else steps(job))
