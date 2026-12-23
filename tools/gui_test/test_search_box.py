"""search_box without a window: the shapes it looks for, and its walk over a list
that answers keys as uSearchBox.TSearchBox does (EditKeyDown, OpenList)."""

import re
import unittest

from search_box import SearchBox, is_frame_shape, is_list_place


def key(text):
   return re.sub(r"[ -]", "", text).upper()


class FakeBox(SearchBox):
   """The product's rules; the inherited walk is what is tested."""

   def __init__(self, items, value=""):
      self.items, self.value, self.text = items, value, value
      self.shown, self.row, self.picked = None, -1, []

   def list_window(self):
      return int(self.shown is not None)

   def click_edit(self):
      pass

   def window_text(self):
      return self.text

   def _wait_list(self, wanted):
      return bool(self.list_window()) == wanted

   def _show(self, rows, narrowed):
      self.shown = rows
      self.row = rows.index(self.value) if self.value in rows else (0 if narrowed and rows else -1)

   def press(self, keys):
      if keys.startswith("^a"):
         self.text = re.sub(r"\{(.)\}", r"\1", keys[2:])
         self._show([item for item in self.items if key(self.text) in key(item)], True)
         return
      for name in re.findall(r"\{(\w+)[^}]*\}", keys):
         if self.shown is None:
            self._show(list(self.items), False)
         elif name == "PGUP":
            self.row = 0 if self.shown else -1
         elif name == "DOWN":
            self.row = min(self.row + 1, len(self.shown) - 1)
         elif name == "ESC":
            self.shown, self.text = None, self.value
         elif name == "ENTER" and self.row >= 0:
            self.value = self.text = self.shown[self.row]
            self.picked.append(self.value)
            self.shown = None


RADIOS = ["Elecraft K3", "Elecraft K4", "Elecraft K4D", "Kenwood TS-890S"]


class SearchBoxTest(unittest.TestCase):
   def test_every_row_is_read_and_the_first_choice_put_back(self):
      box = FakeBox(RADIOS, "Elecraft K4")
      self.assertEqual(box.matches(), RADIOS)
      self.assertEqual(box.value, "Elecraft K4")

   def test_a_search_reads_only_its_matches(self):
      self.assertEqual(FakeBox(RADIOS).matches("k4"), ["Elecraft K4", "Elecraft K4D"])
      self.assertEqual(FakeBox(RADIOS).matches("ts890"), ["Kenwood TS-890S"])

   def test_a_row_whose_text_is_in_an_earlier_one_is_found(self):
      box = FakeBox(["120", "20", "All"], "All")
      self.assertEqual(box.choose("20"), "20")
      self.assertEqual(box.value, "20")

   def test_blanks_around_a_row_are_no_difference(self):
      self.assertEqual(FakeBox([" 80", " 40"]).choose("40"), " 40")

   def test_typed_text_is_never_taken_for_a_choice(self):
      """The edit reads 'IC-7300' then, and nothing was chosen."""
      box = FakeBox(RADIOS, "Elecraft K3")
      with self.assertRaises(RuntimeError):
         box.choose("IC-7300")
      self.assertEqual((box.value, box.text, box.picked), ("Elecraft K3", "Elecraft K3", []))

   def test_another_match_is_never_settled_for(self):
      with self.assertRaises(RuntimeError):
         FakeBox(RADIOS).choose("Elecraft")

   def test_an_empty_list(self):
      self.assertEqual(FakeBox([]).matches(), [])

   def test_escape_needs_an_open_list(self):
      with self.assertRaises(RuntimeError):
         FakeBox(RADIOS).escape()

   def test_shapes(self):
      self.assertTrue(is_frame_shape((100, 50, 280, 73), (100, 50, 257, 73)))
      # An edit that fills its panel, and one in a tall page.
      self.assertFalse(is_frame_shape((100, 50, 280, 73), (100, 50, 280, 73)))
      self.assertFalse(is_frame_shape((100, 50, 280, 400), (100, 50, 257, 73)))
      self.assertTrue(is_list_place((100, 50, 280, 73), (100, 73, 280, 230)))
      self.assertTrue(is_list_place((100, 300, 280, 323), (60, 140, 280, 300)))
      self.assertFalse(is_list_place((100, 50, 280, 73), (0, 0, 800, 600)))


if __name__ == "__main__":
   unittest.main()
