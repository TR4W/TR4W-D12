"""TR4W's searchable drop-down (uSearchBox.TSearchBox, issue 519), driven by
keys and mouse as an operator does. EVERY script uses this module; a box is
found by its shape, because it has no window class of its own.

WHAT IT IS TO WINDOWS: a frame of class 'Window' with one Edit in it, and a
caption window of no size that names the edit to a screen reader (fcddbec6d);
the arrow button right of the edit is drawn, not a window. The open list is a
panel that is the FORM'S child, brought to the front, directly under or over
the box, with a grid in it.

THE ROWS OF THE OPEN LIST CANNOT BE READ: the LCL paints them. No message and
no accessibility element holds them. So a row is read by CHOOSING it and
reading the box: matches() walks the rows that way and puts the first choice
back. Each step is a real choice, and the form reacts to it. What the list
LOOKS like needs a screenshot.

WHILE A SEARCH IS TYPED THE EDIT HOLDS THE SEARCH, not the value. A text
counts as chosen only once the list has closed (_choose_row).

Still ordinary combo boxes (class LCLComboBox): New Contest's CATEGORY rows,
Log Search's Operator, the panadapter's palette, the Rotator window, the DX
Cluster window's host and command, tr4wserver, grid cells.

The Windows modules are imported where they are used, so that the walk can be
tested without them (test_search_box).
"""

import time

from input_checks import keys_for

LIST_TIMEOUT = 3.0
# More presses of Page Up than any list has pages; at the top they do nothing.
# The longest list, the radio types, has fewer than 300 rows, 7 to a press.
TO_THE_TOP = "{PGUP 45}"
# A walk longer than this is a list that never ends, not a list.
MOST_ROWS = 400


def is_frame_shape(frame, edit):
   """The two rectangles (left, top, right, bottom) of a box and its edit: one
   line high, the edit at the left, the arrow button's width free at the right."""
   return (frame[3] - frame[1] <= 60
      and abs(edit[0] - frame[0]) <= 3 and abs(edit[1] - frame[1]) <= 3 and abs(edit[3] - frame[3]) <= 3
      and 10 <= frame[2] - edit[2] <= 60)


def is_list_place(frame, panel):
   """A list hangs under its box or stands on it, and is at least as wide."""
   return (abs(panel[1] - frame[3]) <= 4 or abs(panel[3] - frame[1]) <= 4) \
      and panel[0] <= frame[0] + 4 and panel[2] >= frame[2] - 4


def children(handle):
   import win32con
   import win32gui
   found = []
   child = win32gui.GetWindow(handle, win32con.GW_CHILD)
   while child:
      found.append(child)
      child = win32gui.GetWindow(child, win32con.GW_HWNDNEXT)
   return found


def the_edit(inside):
   """The one Edit of a frame's children (class, left, top, right, bottom,
   handle); 0 when there is another child that takes any room."""
   edits = [child[5] for child in inside if child[0] == "Edit"]
   others = [child for child in inside if child[0] != "Edit" and child[3] > child[1] and child[4] > child[2]]
   return edits[0] if len(edits) == 1 and not others else 0


def edit_in(frame):
   import win32gui
   return the_edit([(win32gui.GetClassName(child), *win32gui.GetWindowRect(child), child) for child in children(frame)])


def frame_of(handle):
   """The frame of the searchable drop-down HANDLE is, or is the edit of; 0 for
   any other window."""
   import win32gui
   if win32gui.GetClassName(handle) == "Edit":
      handle = win32gui.GetParent(handle)
   if not handle or win32gui.GetClassName(handle) != "Window":
      return 0
   edit = edit_in(handle)
   if not edit:
      return 0
   return handle if is_frame_shape(win32gui.GetWindowRect(handle), win32gui.GetWindowRect(edit)) else 0


def search_boxes(window):
   """The visible ones in WINDOW, top to bottom, then left to right."""
   return [SearchBox(control.handle) for control in sorted(
      [control for control in window.descendants(class_name="Window") if control.is_visible() and frame_of(control.handle)],
      key=lambda control: (control.rectangle().top, control.rectangle().left))]


def is_drop_down_edit(control):
   """CONTROL is the edit inside a drop-down of either kind."""
   import win32gui
   return win32gui.GetClassName(win32gui.GetParent(control.handle)) == "LCLComboBox" or bool(frame_of(control.handle))


def plain_edits(window):
   """The visible edits of WINDOW that belong to no drop-down, top first."""
   return sorted([control for control in window.descendants(class_name="Edit")
      if control.is_visible() and not is_drop_down_edit(control)], key=lambda control: control.rectangle().top)


class SearchBox:
   def __init__(self, handle):
      """HANDLE is the box's frame or its edit."""
      from pywinauto.controls.hwndwrapper import HwndWrapper
      frame = frame_of(handle)
      if not frame:
         raise RuntimeError("Not a searchable drop-down: " + hex(handle))
      self.handle = frame
      self.frame = HwndWrapper(frame)
      self.edit = HwndWrapper(edit_in(frame))

   # -- what it is ----------------------------------------------------------
   def rectangle(self):
      return self.frame.rectangle()

   def is_visible(self):
      return self.frame.is_visible()

   def is_enabled(self):
      return self.edit.is_enabled()

   def window_text(self):
      """The value, or the search while one is being typed."""
      return self.edit.window_text()

   def list_window(self):
      """The open list's panel, 0 when it is closed. The panel is brought to
      the front when it opens, so it is the form's first visible child."""
      import win32con
      import win32gui
      form = win32gui.GetAncestor(self.handle, win32con.GA_ROOT)
      top = next((child for child in children(form) if win32gui.IsWindowVisible(child)), 0)
      if not top or win32gui.GetClassName(top) != "Window":
         return 0
      return top if is_list_place(win32gui.GetWindowRect(self.handle), win32gui.GetWindowRect(top)) else 0

   # -- the operator's hands --------------------------------------------------
   def press(self, keys):
      self.edit.type_keys(keys, with_spaces=True, pause=0.01)

   def _wait_list(self, wanted):
      deadline = time.monotonic() + LIST_TIMEOUT
      while time.monotonic() < deadline:
         if bool(self.list_window()) == wanted:
            # The form may still be answering the choice.
            time.sleep(0.15)
            return True
         time.sleep(0.05)
      return False

   def _expect_list(self, wanted, what):
      if not self._wait_list(wanted):
         raise RuntimeError("The list did not " + ("open" if wanted else "close") + " after " + what
            + "; the box reads " + repr(self.window_text()))

   def click_edit(self):
      self.edit.click_input()

   def click_arrow(self):
      """The arrow button, by the mouse: opens the whole list."""
      from pywinauto import mouse
      area = self.rectangle()
      mouse.click(coords=((self.edit.rectangle().right + area.right) // 2, area.mid_point().y))
      self._expect_list(True, "a click on the arrow")

   def click_first_row(self):
      """The top row of the open list, by the mouse. A row's height depends on
      the font, so no other row can be aimed at."""
      from pywinauto import mouse
      import win32gui
      panel = self.list_window()
      grids = [child for child in children(panel) if win32gui.IsWindowVisible(child)] if panel else []
      if len(grids) != 1:
         raise RuntimeError("No open list with rows under the box")
      left, top, _, _ = win32gui.GetWindowRect(grids[0])
      mouse.click(coords=(left + 15, top + 8))
      self._expect_list(False, "a click on the first row")
      return self.window_text()

   def escape(self):
      """Escape closes the open list and puts the old value back. Refused with
      no list open: that Escape would be the window's."""
      if not self.list_window():
         raise RuntimeError("Escape without an open list would go to the window")
      self.press("{ESC}")
      self._expect_list(False, "Escape")
      return self.window_text()

   def search(self, text):
      """TEXT typed over what the box holds; the list opens with its matches."""
      if not self.list_window():
         self.click_edit()
      self.press("^a" + keys_for(text))
      self._expect_list(True, "typing " + repr(text))

   def _open(self, text):
      if text:
         self.search(text)
         return
      if not self.list_window():
         self.click_edit()
         self.press("{DOWN}")
         self._expect_list(True, "Down")

   def _choose_row(self, keys):
      """KEYS move the highlighted row, Enter takes it. None when there is no
      row to take: the list stays open then, and the typed text is no value."""
      self.press(keys + "{ENTER}")
      if not self._wait_list(False):
         self.escape()
         return None
      return self.window_text()

   def walk(self, text=""):
      """The rows a search for TEXT leaves (all without one), top to bottom,
      each CHOSEN in turn. It ends where Down no longer moves, so two equal
      rows one after the other end it too."""
      self._open(text)
      value = self._choose_row(TO_THE_TOP)
      for _ in range(MOST_ROWS):
         if value is None:
            return
         yield value
         # Opened again, the list highlights the row that was chosen last.
         self._open(text)
         following = self._choose_row("{DOWN}")
         if following == value:
            return
         value = following
      raise RuntimeError("The list did not end after " + str(MOST_ROWS) + " rows")

   def matches(self, text=""):
      """The texts of the rows a search leaves. The value the box had is
      chosen again, unless it had none (the last row stays chosen then)."""
      before = self.window_text()
      found = list(self.walk(text))
      if before.strip() and found and self.window_text() != before:
         self.choose(before)
      return found

   def choose(self, wanted):
      """The row whose text is WANTED (blanks around it aside), found by typing
      it. Never settles for another row."""
      seen = []
      for value in self.walk(wanted.strip()):
         if value.strip() == wanted.strip():
            return value
         seen.append(value)
      raise RuntimeError("The list has no row " + repr(wanted) + "; the search left " + repr(seen))

   def choose_by_mouse(self, wanted):
      """As choose, with a click on the list's top row: the search must leave
      WANTED first."""
      self.search(wanted.strip())
      value = self.click_first_row()
      if value.strip() != wanted.strip():
         raise AssertionError("A click on the first match of " + repr(wanted) + " chose " + repr(value))
      return value


class EditWithList(SearchBox):
   """A plain edit with the same list under it (uSearchBox.TSearchPopup alone):
   New Contest's park search (issue 516). It holds no value of its own. A row
   chosen is written into the edit, no row is highlighted until Down, and
   Escape closes the list and leaves the typed text."""

   def __init__(self, handle):
      from pywinauto.controls.hwndwrapper import HwndWrapper
      self.handle = handle
      self.frame = self.edit = HwndWrapper(handle)

   def walk(self, text=""):
      """The rows a search for TEXT leaves, each read by choosing it: what the
      edit shows then, the row without its places. TEXT is typed anew for each,
      because a choice replaces it."""
      last = None
      for count in range(1, MOST_ROWS + 1):
         self.search(text)
         value = self._choose_row("{DOWN %d}" % count)
         if value is None or value == last:
            return
         yield value
         last = value
      raise RuntimeError("The list did not end after " + str(MOST_ROWS) + " rows")
