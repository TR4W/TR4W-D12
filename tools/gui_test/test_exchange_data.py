"""The judge of the exchange entry case: right values pass and each wrong one fails."""

from pathlib import Path
import unittest

import exchange_data

HERE = Path(__file__).resolve().parent
ENTRIES = exchange_data.load(HERE / "fixtures/exchange-entry.json", HERE.parents[1] / "tr4w/test/export-test/cases.json")


class ExchangeData(unittest.TestCase):
   def test_every_wrong_column_fails(self):
      for entry in ENTRIES:
         if "refused" in entry:
            continue
         row = {column: entry["received"][index] for column, index in entry["columns"].items()}
         row["callsign"] = entry["worked"]
         self.assertEqual([], exchange_data.row_problems(entry, row), entry["name"])
         for column in row:
            self.assertEqual(1, len(exchange_data.row_problems(entry, dict(row, **{column: "XX"}))), entry["name"])

   def test_every_wrong_word_of_the_line_fails(self):
      for entry in ENTRIES:
         if "sent" not in entry or "refused" in entry:
            continue
         words = [entry["station"]["MY CALL"], *entry["sent"], entry["worked"], *entry["received"]]
         start = "QSO: 14000 CW 2026-12-28 0000 "
         self.assertEqual([], exchange_data.line_problems(entry, start + " ".join(words)), entry["name"])
         for index in range(len(words)):
            wrong = words[:index] + ["XX"] + words[index + 1:]
            self.assertTrue(exchange_data.line_problems(entry, start + " ".join(wrong)), entry["name"])
         self.assertTrue(exchange_data.line_problems(entry, ""), entry["name"])

   def test_a_logged_or_silent_refusal_fails(self):
      entries = [entry for entry in ENTRIES if "refused" in entry]
      self.assertTrue(entries)
      for entry in entries:
         told = {"logged": None, "said": ["Not " + entry["refused"]]}
         self.assertEqual([], exchange_data.refusal_problems(entry, told))
         self.assertTrue(exchange_data.refusal_problems(entry, dict(told, said=[])))
         self.assertTrue(exchange_data.refusal_problems(entry, dict(told, logged={"id": 1})))

   def test_a_wrong_park_fails(self):
      entry, = [entry for entry in ENTRIES if "adif" in entry]
      self.assertEqual([], exchange_data.record_problems(entry, dict(entry["adif"])))
      self.assertTrue(exchange_data.record_problems(entry, dict(entry["adif"], SIG_INFO="US-0009")))


if __name__ == "__main__":
   unittest.main()
