"""Issue 562: ADIF imported and exported through the File menu.

   bench-adif-florida   Florida QSO Party, in state. G sent by an English station is
                        its prefix and not Georgia: no domestic multiplier, and no
                        state in the ADIF, imported or typed. GA from W1AW/4 counts.
                        The exported file, imported into a second new log, gives the
                        same contacts.
   bench-adif-rttyru    ARRL RTTY Roundup. The state or province comes from its own
                        field or from SRX_STRING, and a DX station's serial number
                        from SRX. The same contacts typed, and the exported file in
                        a second log, give the same log and score.
   bench-cty-newer      THE INTERNET, one fetch: an old CTY.DAT, and what the main
                        window and tr4w.log say of a newer one.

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
OLD_CTY = "20261221"
COLUMNS = ("callsign", "exchange_received", "rcvd_qth", "serial_received", "domestic_qth", "domestic_mult", "mult_domestic",
   "mult_dx", "dx_mult", "qso_points")
PLACES = ("STATE", "CNTY", "VE_PROV", "APP_TR4W_NONCOMPLIANT_STATE", "APP_TR4W_NONCOMPLIANT_CNTY")
FLORIDA = (("G3ABC", {"QTH": "G", "SRX_STRING": "599 G"}), ("G3ABC/P", {"SRX_STRING": "599 G"}),
   ("W1AW/4", {"SRX_STRING": "599 GA"}), ("DL1ABC", {"SRX_STRING": "599 DL"}), ("W4ABC", {"SRX_STRING": "599 PIN"}))
# Who sent a domestic place, and where the ADIF puts them. W1AW/5 and W4ABC/P are typed.
DOMESTIC = {"W1AW/4": ("GA", None), "W1AW/5": ("GA", None), "W4ABC": ("FL", "FL,Pinellas"),
   "W4ABC/P": ("FL", "FL,Pinellas")}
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
      wrong = [(call, rows[call][column]) for call in calls - set(DOMESTIC) for column in ("domestic_qth", "domestic_mult")
         if (rows[call][column] or "").strip()]
      wrong += [(call, "counted") for call in calls - set(DOMESTIC) if rows[call]["mult_domestic"]]
      expect(not wrong, "A domestic place of a DX station: " + repr(wrong))
      georgia = rows["W1AW/4"]
      expect((georgia["domestic_mult"] or "").upper() == "GA" and georgia["mult_domestic"], "Georgia: " + repr(georgia))
      county = rows["W4ABC"]
      expect((county["domestic_qth"] or "").upper() == "PIN" and county["domestic_mult"] and county["mult_domestic"],
         "The county does not count: " + repr(county))

   def imported():
      title = new_log()
      seen = run.bring_in(write(run.run / "florida.adi", "FL-QSO-PARTY", "CW", FLORIDA), "imported")
      multipliers(seen["rows"], {call for call, _ in FLORIDA})
      return {"title": title, "said": seen["said"]}

   def typed():
      select_band_mode(run.main, "20", "CW", run.journal)   # 160 m scores nothing in this contest
      log_without_cw(run.main, "G3ABC/M", "599 G", run.journal)
      log_without_cw(run.main, "W1AW/5", "599 GA", run.journal)
      log_without_cw(run.main, "W4ABC/P", "599 PIN", run.journal)
      multipliers(run.rows("typed"), {call for call, _ in FLORIDA} | {"G3ABC/M", "W1AW/5", "W4ABC/P"})

   kept = {}

   def places(found):
      wrong = [(call, tag, tags[tag]) for call, tags in found.items() if call not in DOMESTIC for tag in PLACES if tag in tags]
      expect(not wrong, "The ADIF places a DX station: " + repr(wrong))

   def domestic(found):
      seen = {call: (found[call].get("STATE"), found[call].get("CNTY")) for call in DOMESTIC}
      expect(seen == DOMESTIC, "STATE and CNTY in the ADIF: " + repr(seen))
      return seen

   def exported():
      kept["path"], kept["records"] = run.export("first-export")
      kept["rows"] = run.rows("before-the-second")
      expect(len(kept["records"]) == 8, "The ADIF has " + repr(sorted(kept["records"])))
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
         run.step("places-exported", lambda: domestic(kept["records"]))
         run.step("second-log", second_log)
         run.step("places-exported-again", lambda: domestic(kept["again"]))


def send_florida(startup, journal):
   """The box "I send a state or province" ticked, and FL in the row it opens."""
   box, = [c for c in startup.descendants(class_name="Button") if c.is_visible() and c.window_text().replace("&", "").startswith("I send a state")]
   before = {c.handle for c in startup.descendants(class_name="Edit") if c.is_visible()}
   journal.perform("tick I send a state or province", box.click_input)
   time.sleep(0.8)
   lists = search_boxes(startup)
   if lists:
      rows = [row for row in lists[0].matches("FL") if row.split(" - ")[0] == "FL"]
      expect(len(rows) == 1, "Florida is not one row: " + repr(rows))
      lists[0].choose(rows[0])
   else:
      field, = [c for c in startup.descendants(class_name="Edit") if c.is_visible() and c.handle not in before]
      set_field(field, "FL", journal)


def roundup_steps(run):
   def new_log():
      run.start_another()
      return run.create_log("ARRL RTTY Roundup", HOME, prepare=lambda startup: send_florida(startup, run.journal), may_warn=True)

   def judge(rows):
      """Each contact as a typed one is stored, and the first of each place counted."""
      wrong = [(call, rows.get(call)) for call, _, exchange, place in ROUNDUP if call not in rows
         or rows[call]["exchange_received"] != exchange or rows[call]["serial_received"] != (None if place else 45)
         or [(rows[call][column] or "").upper() for column in ("rcvd_qth", "domestic_qth", "domestic_mult")] != [place] * 3]
      expect(not wrong, "Stored: " + repr(wrong))
      expect("-1" not in [str(value) for row in rows.values() for value in row.values()], "A -1: " + repr(rows))
      counted = {call: (bool(row["mult_domestic"]), bool(row["mult_dx"])) for call, row in rows.items()}
      expect(counted == {"W1AW": (True, False), "W1AW/1": (False, False), "VE3ABC": (True, False),
         "VE3ABC/P": (False, False), "DL1ABC": (False, True)}, "Counted: " + repr(counted))

   def imported():
      title = new_log()
      seen = run.bring_in(write(run.run / "roundup.adi", "ARRL-RTTY", "RTTY", [entry[:2] for entry in ROUNDUP]), "imported")
      judge(seen["rows"])
      return {"title": title, "said": seen["said"]}

   kept = {}

   def exported():
      """STATE is kept in the facts for a person: only QSO parties export one (uADIF.pas)."""
      path, found = run.export("export")
      kept.update(path=path, records=found)
      expect("-1" not in re.findall(r">([^<\s]+)", path.read_text(encoding="utf-8", errors="replace")), "A -1 in the ADIF")
      wrong = [(call, run.facts["export"].get(call)) for call, _, exchange, place in ROUNDUP
         if found.get(call, {}).get("SRX_STRING") != exchange or found[call].get("QTH", "").strip() != place]
      expect(not wrong, "Exported: " + repr(wrong))

   def same(name, rows):
      """The contacts and the score of the first import."""
      first = run.facts["imported"]
      changed = {call: {column: (first["rows"][call][column], rows.get(call, {}).get(column)) for column in COLUMNS
         if (first["rows"][call][column] or None) != (rows.get(call, {}).get(column) or None)} for call in first["rows"]}
      changed = {call: columns for call, columns in changed.items() if columns}
      expect(not changed and set(rows) == set(first["rows"]), "The log differs: " + repr(changed or sorted(rows)))
      expect(run.facts[name]["texts"] == first["texts"], "The score is " + repr((first["texts"], run.facts[name]["texts"])))
      return run.facts[name]["texts"]

   def typed():
      """The same five, typed into a log of their own."""
      new_log()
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
      if band_mode(run.main) != ("20", "DIGI"):
         raise RuntimeError("Not on 20 m digital: " + repr(band_mode(run.main)))
      for call, _, exchange, _ in ROUNDUP:
         log_without_cw(run.main, call, exchange, run.journal)
      return same("typed", run.rows("typed"))

   def second_log():
      new_log()
      score = same("second-log", run.bring_in(kept["path"], "second-log")["rows"])
      _, again = run.export("second-export")
      expect(again == kept["records"], "The second file differs: " + repr((kept["records"], again)))
      return score

   run.step("import", imported)
   if "imported" in run.facts:
      run.step("export", exported)
      run.step("the-same-typed", typed)
      if kept:
         run.step("second-log", second_log)


def newer_country_file(run):
   """The start-up check, one fetch. Alt-O is not pressed, so nothing is downloaded."""
   def action():
      seen = {"title": run.create_log("CQ Worldwide DX Contest, CW", HOME, may_warn=True)}
      deadline = time.monotonic() + 60
      while time.monotonic() < deadline and not any("[CTYUpdate]" in line for line in log_lines()):
         time.sleep(1.0)
      time.sleep(3.0)
      ImageGrab.grab().save(run.output / "newer-cty.png")
      seen["log"] = log_lines()
      seen["status"] = [text for text in run.texts().values() if "CTY.DAT" in text]
      run.facts["seen"] = seen
      latest = [match.group(1) for match in (re.search(r"Latest CTY version available: (\d{8})", line) for line in seen["log"]) if match]
      expect(any("Installed CTY version: " + OLD_CTY in line for line in seen["log"]), "The log: " + repr(seen["log"]))
      expect(len(latest) == 1 and latest[0] > OLD_CTY, "The feed was not read: " + repr(seen["log"]))
      expect(seen["status"] == ["Newer CTY.DAT available (dated " + latest[0] + "). Press Alt-O to download."],
         "The main window says " + repr(seen["status"]))
      expect(OLD_CTY.encode() in (run.run / "CTY.DAT").read_bytes(), "CTY.DAT was changed")
      return seen

   def log_lines():
      return [line for line in run.log.read_text(encoding="utf-8", errors="replace").splitlines() if "[CTYUpdate]" in line]

   file = run.run / "CTY.DAT"
   data, count = re.subn(rb"=VER20\d{6}", b"=VER" + OLD_CTY.encode(), file.read_bytes())
   if count != 1:
      raise RuntimeError("CTY.DAT has " + str(count) + " version marks")
   file.write_bytes(data)
   run.step("newer-country-file", action)


def run(root, run_name, output, journal, phase):
   job = AdifRun(root, run_name, output, journal)

   def station(data):
      seed_call(HOME)(data)
      # Only the case about it asks the web site for a newer country file.
      data["settings"]["Country"] = {"UpdateCheckOnStartup": phase == "bench-cty-newer"}
   job.seed(station)
   steps = {"bench-adif-florida": florida_steps, "bench-adif-rttyru": roundup_steps, "bench-cty-newer": newer_country_file}
   return guarded(job, lambda: steps[phase](job))
