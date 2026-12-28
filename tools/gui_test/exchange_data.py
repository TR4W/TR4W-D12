"""The cases of the exchange entry test (issue 474) and how one is judged. No GUI here,
so test_exchange_data.py proves on any computer that a wrong value fails."""

import json
from pathlib import Path

CASE_FIELDS = ("station", "station_settings", "worked", "typed", "band", "mode", "sent", "received", "refused", "source")


def load(entries, sponsor):
   """The entries of exchange-entry.json, each with its sponsor case of cases.json in it."""
   stated = json.loads(Path(sponsor).read_text(encoding="utf-8"))
   stated = {case["name"]: case for case in (stated if isinstance(stated, list) else stated["cases"])}
   found = []
   for entry in json.loads(Path(entries).read_text(encoding="utf-8"))["cases"]:
      if "case" in entry:
         both = set(entry) & set(CASE_FIELDS)
         if both:
            raise ValueError(entry["case"] + " says again what its sponsor case says: " + repr(sorted(both)))
         case = stated[entry["case"]]
         entry = dict({name: case[name] for name in CASE_FIELDS if name in case}, name=entry["case"], **entry)
      if not entry.get("source") or ("refused" in entry) == ("received" in entry):
         raise ValueError(entry["name"] + " needs a source, and either received or refused")
      if "received" in entry and set(entry["columns"].values()) - set(range(len(entry["received"]))):
         raise ValueError(entry["name"] + " has a column for a word that is not received")
      found.append(entry)
   return found


def same_form(value):
   """05 and 5 are one number, as in run-export-test.py."""
   text = str(value).strip().upper()
   return str(int(text)) if text.isdigit() else text


def row_problems(entry, row):
   """What is wrong with ROW, the contact logged."""
   wanted = dict({"callsign": entry["worked"]}, **{column: entry["received"][index] for column, index in entry["columns"].items()})
   return [column + " is " + repr(row.get(column)) + ", not " + repr(value) for column, value in wanted.items()
      if same_form(row.get(column, "")) != same_form(value)]


def line_problems(entry, text):
   """What is wrong with the one QSO: line of the Cabrillo file TEXT."""
   lines = [line.split()[5:] for line in text.splitlines() if line.startswith("QSO:")]
   wanted = [entry["station"]["MY CALL"], *entry["sent"], entry["worked"], *entry["received"]]
   if len(lines) == 1 and [same_form(word) for word in lines[0]] == [same_form(word) for word in wanted]:
      return []
   return ["QSO: line(s) " + repr(lines) + ", not " + repr(wanted)]


def record_problems(entry, record):
   """What is wrong with the ADIF record."""
   return [tag + " is " + repr(record.get(tag)) + ", not " + repr(value) for tag, value in entry["adif"].items()
      if (record.get(tag) or "").strip() != value]


def refusal_problems(entry, seen):
   """What is wrong with an exchange that must be refused, in what PrefsRun.offer saw."""
   problems = ["It was logged: " + repr(seen["logged"])] if seen["logged"] else []
   if not any(entry["refused"] in text for text in seen["said"]):
      problems.append("The window said " + repr(seen["said"]) + ", not " + repr(entry["refused"]))
   return problems
