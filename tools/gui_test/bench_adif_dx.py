"""Issue 562: ADIF imported and exported through the File menu.

   bench-adif-florida   Florida QSO Party, in state. G sent by an English station is
                        its prefix and not Georgia: no domestic multiplier, and no
                        state in the ADIF, imported or typed. GA from W1AW/4 counts.
                        The exported file, imported into a second new log, gives the
                        same contacts.
   bench-adif-rttyru    ARRL RTTY Roundup. The state or province comes from its own
                        field or from SRX_STRING, and a DX station's serial number
                        from SRX.

The files are written here, without TR4W's exporter. What the grid and the totals
show is for a person to see in the pictures.
"""

from datetime import datetime, timezone
import re
import time

from adif_fixtures import record
from bench_county import pick_county, tick_in_state
from bench_dx_party import seed_call
from bench_exports import run_export
from bench_import import import_file
from bench_parks398 import expect
from bench_year_sent import band_mode, select_band_mode
from contest_forms import set_field
from fixture_data import contacts
from prefs_run import PrefsRun, guarded
from PIL import ImageGrab
from qso_entry import log_without_cw
from search_box import search_boxes

HOME = "NY4I"
COLUMNS = ("callsign", "exchange_received", "rcvd_qth", "serial_received", "domestic_qth", "domestic_mult", "mult_domestic",
   "mult_dx", "dx_mult", "qso_points")
PLACES = ("STATE", "CNTY", "VE_PROV", "APP_TR4W_NONCOMPLIANT_STATE", "APP_TR4W_NONCOMPLIANT_CNTY")
FLORIDA = (("G3ABC", {"QTH": "G", "SRX_STRING": "599 G"}), ("G3ABC/P", {"SRX_STRING": "599 G"}),
   ("W1AW/4", {"SRX_STRING": "599 GA"}), ("DL1ABC", {"SRX_STRING": "599 DL"}))
# One imported, one typed.
GEORGIANS = {"W1AW/4", "W1AW/5"}
ROUNDUP = (("W1AW", {"STATE": "CT"}, "599 CT", "CT"), ("W1AW/1", {"SRX_STRING": "599 CT"}, "599 CT", "CT"),
   ("VE3ABC", {"VE_PROV": "ON"}, "599 ON", "ON"), ("VE3ABC/P", {"SRX_STRING": "599 ON"}, "599 ON", "ON"),
   ("DL1ABC", {"SRX": "45"}, "599 45", ""))


def write(path, contest, mode, entries):
   text = "<ADIF_VER:5>3.1.6\n<EOH>\n"
   for index, (call, tags) in enumerate(entries):
      text += record({"CALL": call, "BAND": "20m", "MODE": mode, "QSO_DATE": datetime.now(timezone.utc).strftime("%Y%m%d"),
         "TIME_ON": "12%02d00" % index, "RST_SENT": "599", "RST_RCVD": "599", "CONTEST_ID": contest, **tags})
   path.write_text(text, encoding="ascii")
   return path


def records(text):
   """{call: {tag: value}} of an ADIF file."""
   found = {}
   for part in re.split(r"<EOR>", re.split(r"<EOH>", text, flags=re.I)[-1], flags=re.I):
      tags = {name.upper(): part[match.end():match.end() + int(size)] for match in re.finditer(r"<(\w+):(\d+)[^>]*>", part)
         for name, size in [match.groups()]}
      if "CALL" in tags:
         found[tags["CALL"]] = tags
   return found


class AdifRun(PrefsRun):
   def bring_in(self, path, name):
      """What TR4W said, and the contacts it holds afterwards."""
      said = import_file(self.app, self.main, path, self.database(), self.output, self.journal)
      time.sleep(1.5)
      return {"said": said, "rows": self.rows(name)}

   def rows(self, name):
      time.sleep(0.5)
      ImageGrab.grab().save(self.output / (name + ".png"))
      rows = {row["callsign"]: {column: row.get(column) for column in COLUMNS} for row in contacts(self.database())}
      self.facts[name] = {"rows": rows, "texts": [text for text in self.texts().values() if "Pts" in text]}
      return rows

   def export(self, name):
      folder = self.output / name
      folder.mkdir(exist_ok=True)
      text, _ = run_export(self.app, self.main, self.root, self.run_name, folder, self.journal, "adif", name)
      expect(text is not None, "No ADIF")
      found = records(text)
      self.facts[name] = {call: {tag: tags[tag] for tag in PLACES + ("SRX_STRING", "SRX", "QTH", "DXCC") if tag in tags}
         for call, tags in found.items()}
      return folder / (name + ".adi"), found


def florida_steps(run):
   def new_log():
      def county(startup):
         tick_in_state(startup, "FL", run.output)
         pick_county(startup, startup.child_window(title_re="&?OK", class_name="Button"), "FL", "PIN", run.journal)
      run.start_another()
      return run.create_log("Florida QSO Party", HOME, prepare=county, may_warn=True)

   def multipliers(rows, calls):
      expect(set(rows) == calls, "The log holds " + repr(sorted(rows)))
      wrong = [(call, rows[call][column]) for call in calls - GEORGIANS for column in ("domestic_qth", "domestic_mult")
         if (rows[call][column] or "").strip()]
      wrong += [(call, "counted") for call in calls - GEORGIANS if rows[call]["mult_domestic"]]
      expect(not wrong, "A domestic place of a DX station: " + repr(wrong))
      georgia = rows["W1AW/4"]
      expect((georgia["domestic_mult"] or "").upper() == "GA" and georgia["mult_domestic"], "Georgia: " + repr(georgia))

   def imported():
      title = new_log()
      seen = run.bring_in(write(run.run / "florida.adi", "FL-QSO-PARTY", "CW", FLORIDA), "imported")
      multipliers(seen["rows"], {call for call, _ in FLORIDA})
      return {"title": title, "said": seen["said"]}

   def typed():
      select_band_mode(run.main, "20", "CW", run.journal)   # 160 m scores nothing in this contest
      log_without_cw(run.main, "G3ABC/M", "599 G", run.journal)
      log_without_cw(run.main, "W1AW/5", "599 GA", run.journal)
      multipliers(run.rows("typed"), {call for call, _ in FLORIDA} | {"G3ABC/M", "W1AW/5"})

   kept = {}

   def places(found):
      wrong = [(call, tag, tags[tag]) for call, tags in found.items() if call not in GEORGIANS for tag in PLACES if tag in tags]
      expect(not wrong, "The ADIF places a DX station: " + repr(wrong))

   def georgia(found):
      states = {call: found[call].get("STATE") for call in sorted(GEORGIANS)}
      expect(set(states.values()) == {"GA"}, "STATE of the Georgians in the ADIF: " + repr(states))
      return states

   def exported():
      kept["path"], kept["records"] = run.export("first-export")
      kept["rows"] = run.rows("before-the-second")
      expect(len(kept["records"]) == 6, "The ADIF has " + repr(sorted(kept["records"])))
      places(kept["records"])

   def second_log():
      new_log()
      rows = run.bring_in(kept["path"], "second-log")["rows"]
      changed = {call: {column: (kept["rows"][call][column], rows.get(call, {}).get(column)) for column in COLUMNS
         if (kept["rows"][call][column] or None) != (rows.get(call, {}).get(column) or None)} for call in kept["rows"]}
      run.facts["second_log_differs"] = {call: columns for call, columns in changed.items() if columns}
      _, again = run.export("second-export")
      run.facts["second_export_differs"] = {call: {tag: (tags.get(tag), again.get(call, {}).get(tag))
         for tag in sorted(set(tags) | set(again.get(call, {}))) if tags.get(tag) != again.get(call, {}).get(tag)}
         for call, tags in kept["records"].items()}
      multipliers(rows, set(kept["rows"]))
      kept["again"] = again
      places(again)
      # The import takes the report off the exchange, by design; typed entry keeps it.
      wrong = {call: columns for call, columns in run.facts["second_log_differs"].items()
         if set(columns) != {"exchange_received"} or columns["exchange_received"][0] != "599 " + str(columns["exchange_received"][1])}
      expect(not wrong, "The second log differs: " + repr(wrong))
      expect(not any(run.facts["second_export_differs"].values()), "The second file differs: "
         + repr(run.facts["second_export_differs"]))

   if run.step("import", imported):
      run.step("typed", typed)
      if run.step("export", exported):
         run.step("georgia-exported", lambda: georgia(kept["records"]))
         run.step("second-log", second_log)
         run.step("georgia-exported-again", lambda: georgia(kept["again"]))


def roundup_steps(run):
   def our_state(startup):
      """The box "I send a state or province" ticked, and FL in the row it opens."""
      box, = [c for c in startup.descendants(class_name="Button") if c.is_visible() and c.window_text().replace("&", "").startswith("I send a state")]
      before = {c.handle for c in startup.descendants(class_name="Edit") if c.is_visible()}
      run.journal.perform("tick I send a state or province", box.click_input)
      time.sleep(0.8)
      lists = search_boxes(startup)
      if lists:
         rows = [row for row in lists[0].matches("FL") if row.split(" - ")[0] == "FL"]
         expect(len(rows) == 1, "Florida is not one row: " + repr(rows))
         lists[0].choose(rows[0])
      else:
         field, = [c for c in startup.descendants(class_name="Edit") if c.is_visible() and c.handle not in before]
         set_field(field, "FL", run.journal)

   def imported():
      title = run.create_log("ARRL RTTY Roundup", HOME, prepare=our_state, may_warn=True)
      seen = run.bring_in(write(run.run / "roundup.adi", "ARRL-RTTY", "RTTY", [entry[:2] for entry in ROUNDUP]), "imported")
      rows = seen["rows"]
      wrong = [(call, rows.get(call)) for call, _, exchange, place in ROUNDUP
         if call not in rows or rows[call]["exchange_received"] != exchange or (rows[call]["domestic_mult"] or "").upper() != place]
      expect(not wrong, "Stored: " + repr(wrong))
      expect("-1" not in [str(value) for row in rows.values() for value in row.values()], "A -1: " + repr(rows))
      # The first of each place is the new multiplier.
      counted = {call: bool(row["mult_domestic"]) for call, row in rows.items()}
      expect(counted == {"W1AW": True, "W1AW/1": False, "VE3ABC": True, "VE3ABC/P": False, "DL1ABC": False},
         "Counted: " + repr(counted))
      return {"title": title, "said": seen["said"]}

   def typed():
      """The control: what the same exchange gives when it is typed."""
      for _ in range(6):
         if band_mode(run.main)[1] == "DIGI":
            break
         run.journal.perform("next mode without a radio", lambda: run.main.type_keys("%m"))
         time.sleep(0.3)
      for _ in range(12):
         if band_mode(run.main)[0] == "20":
            break
         run.journal.perform("next band without a radio", lambda: run.main.type_keys("%b"))
         time.sleep(0.3)
      run.facts["typed_on"] = band_mode(run.main)
      log_without_cw(run.main, "W1AW/5", "599 GA", run.journal)
      row = run.rows("typed")["W1AW/5"]
      expect((row["domestic_mult"] or "").upper() == "GA" and row["mult_domestic"], "Typed: " + repr(row))
      return row

   def exported():
      """The exchange of each. STATE and QTH are kept in the facts for a person."""
      path, found = run.export("export")
      expect("-1" not in re.findall(r">([^<\s]+)", path.read_text(encoding="utf-8", errors="replace")), "A -1 in the ADIF")
      wrong = [(call, run.facts["export"].get(call)) for call, _, exchange, place in ROUNDUP
         if found.get(call, {}).get("SRX_STRING") != exchange]
      expect(not wrong, "Exported: " + repr(wrong))

   run.step("import", imported)
   if run.main is not None:
      run.step("typed", typed)
      run.step("export", exported)


def run(root, run_name, output, journal, phase):
   job = AdifRun(root, run_name, output, journal)
   job.seed(seed_call(HOME))
   return guarded(job, lambda: (florida_steps if phase == "bench-adif-florida" else roundup_steps)(job))
