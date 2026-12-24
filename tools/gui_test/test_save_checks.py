"""save_checks, and the new cases' registration, without the VM."""

from pathlib import Path
import struct
import unittest

import run_suite
from save_checks import differences, heartbeat, log_name, look_up, not_typed, pale_yellow, reading_order, refusal, speed_in, starred
from scenario_names import SCENARIOS


class SaveChecksTests(unittest.TestCase):
   def test_the_speed_is_read_with_cw_on_or_off(self):
      self.assertEqual(speed_in(["20 CW", " 22 WPM ", "6 Pts"]), "22")
      self.assertEqual(speed_in(["35 NO CW"]), "35")
      with self.assertRaises(RuntimeError):
         speed_in(["DVK ON"])

   def test_a_refusal_reads_as_the_program_writes_it(self):
      self.assertEqual(refusal("SERVER PORT", "abc"), 'SERVER PORT does not accept "abc"')

   def test_a_key_is_found_in_any_case(self):
      data = {"settings": {"CW": {"CodeSpeed": 22}}}
      self.assertEqual(look_up(data, "settings", "Cw", "codespeed"), 22)
      self.assertIsNone(look_up(data, "settings", "My", "Zone"))
      self.assertTrue(all(not_typed(value) for value in (None, "", 0, "0")))
      self.assertFalse(not_typed("4"))

   def test_only_the_number_that_gained_a_star_counts(self):
      before = {1: "4", 2: "6 Pts", 3: "4"}
      self.assertEqual(starred(before, {1: "*4", 2: "6 Pts", 3: "4"}), [1])
      self.assertEqual(starred(before, before), [])

   def test_the_heartbeat_is_well_formed(self):
      data = heartbeat()
      self.assertEqual(struct.unpack(">III", data[:12]), (0xADBCCBDA, 2, 0))
      self.assertEqual(data[12:22], b"\x00\x00\x00\x06WSJT-X")

   def test_a_log_name_carries_the_parks(self):
      wanted = log_name("US-3432,US-0014")
      self.assertTrue(wanted.match("POTA 2026-12-23 US-3432_US-0014 W1AW.db"))
      self.assertFalse(wanted.match("POTA 2026-12-23 W1AW.db"))
      self.assertTrue(log_name("US-3432", number="2").match("POTA 2026-12-23 US-3432 W1AW 2.db"))
      self.assertTrue(log_name().match("POTA 2026-12-23 W1AW.db"))

   def test_the_settings_that_differ_are_named(self):
      before = {"a": {"b": 1, "c": [1, 2]}, "d": 1}
      self.assertEqual(differences(before, before), [])
      self.assertEqual(differences(before, {"a": {"b": 2, "c": [1]}, "e": 1}), ["a.b", "a.c", "d", "e"])

   def test_reading_order_goes_row_by_row(self):
      entries = [("c", (0, 40, 9, 60)), ("b", (50, 12, 60, 28)), ("a", (0, 10, 9, 32))]
      self.assertEqual([name for name, _ in reading_order(entries)], ["a", "b", "c"])

   def test_the_tip_colour(self):
      self.assertEqual(pale_yellow([(255, 255, 225), (255, 255, 255), (240, 240, 240)]), 1)

   def test_every_case_is_registered(self):
      """A case the guest worker does not know, or whose script is not sent there."""
      self.assertEqual([phase for phase in run_suite.CASES.values() if phase not in SCENARIOS], [])
      sent = (Path(__file__).parent / "vm_run.py").read_text(encoding="utf-8")
      for name in ("save_checks", "prefs_run", "bench_prefs_save", "bench_ss_refused", "bench_park_checks",
            "bench_keyer_editor", "bench_open_log", "bench_dx_party", "bench_initial_exchange", "bench_log_parks",
            "bench_bandmap_color", "bench_party_exchange", "bench_park_owner",
            "bench_adif_dx"):
         self.assertIn('"' + name + '.py"', sent)


if __name__ == "__main__":
   unittest.main()
