"""Shared operator-style entry for disposable practice logs, with CW suppressed."""


def entry_fields(main):
   fields = sorted([control for control in main.descendants(class_name="Edit") if control.is_visible()],
      key=lambda control: control.rectangle().top)
   if len(fields) != 2:
      raise RuntimeError("Expected the upper callsign and lower exchange inputs")
   return fields


def qso_grid(main):
   # The QSO grid is the wide drawn window directly ABOVE the entry panel (the
   # one wide window holding the call and exchange Edits); the totals area
   # above the grid is wide and edit-free too. A height cap (once < 250)
   # broke when the grid grew to 258 at 1280x800.
   wide = [control for control in main.descendants(class_name="Window") if control.is_visible()
      and control.rectangle().width() > 600 and control.rectangle().height() > 70]
   panels = [control for control in wide if control.descendants(class_name="Edit")]
   if len(panels) != 1:
      raise RuntimeError("Entry panel is not unique: " + repr([str(control.rectangle()) for control in panels]))
   grids = [control for control in wide if not control.descendants(class_name="Edit")
      and abs(control.rectangle().bottom - panels[0].rectangle().top) <= 2]
   if len(grids) != 1:
      raise RuntimeError("Visible QSO grid is not unique: " + repr([str(control.rectangle()) for control in wide]))
   return grids[0]


def open_contact_editor(app, main, journal):
   grid = qso_grid(main)
   journal.perform("double-click the sole test contact", lambda: grid.double_click_input(coords=(300, 30)))
   editor = app.window(title="Edit QSO")
   editor.wait("visible enabled", timeout=10)
   return editor


# The text boxes of Edit QSO's main group, top to bottom (uEditQSOForm, fields.AddRow).
# Band and mode are drop-downs and the date a picker, so they are not among them.
MAIN_LEFT = ("call", "exchange", "frequency", "computer", "points", "operator", "number_sent", "number_received")
MAIN_RIGHT = ("dx", "domestic", "prefix", "zone", "name", "qth", "state", "section", "rst_sent", "rst_received")


def main_edits(editor, call):
   """{name: Edit} of the main group, by its two columns; the callsign box is the
   topmost one that holds CALL. Another shape is an error, never a guess."""
   edits = [control for control in editor.descendants(class_name="Edit") if control.is_visible()]
   calls = [control for control in edits if control.window_text().strip().upper() == call]
   if not calls:
      raise RuntimeError("No box holds " + call + ": " + repr([control.window_text() for control in edits]))
   box = min(calls, key=lambda control: control.rectangle().top)
   parent, left = box.parent().handle, box.rectangle().left
   group = [control for control in edits if control.parent().handle == parent]
   edge = max(control.rectangle().left for control in group)
   found = {}
   for names, place in ((MAIN_LEFT, left), (MAIN_RIGHT, edge)):
      column = sorted([control for control in group if abs(control.rectangle().left - place) <= 4],
         key=lambda control: control.rectangle().top)
      if len(column) != len(names):
         raise RuntimeError("A column of Edit QSO has " + str(len(column)) + " boxes, not " + str(len(names)) + ": "
            + repr([control.window_text() for control in column]))
      found.update(zip(names, column))
   if found["exchange"].rectangle().right < found["name"].rectangle().right - 4:
      raise RuntimeError("The wide box under the callsign is not there")
   return found


# uEditQSOForm's grpMyStation rows, as TfrmEditQSO's layout places them
# (mine.AddRow): schema 3's two rows, schema 9's two, schema 14's power class
# on a fifth with the member number (edtMyMemberNo, 88544caf3, 2026-12-11)
# beside it. Every box is always shown; a contest that does not use a fact
# gets it disabled (ShowStationBox), so the shape does not vary.
MY_STATION_ROWS = (("call", "grid", "state", "county"), ("section", "park", "cq_zone", "itu_zone"),
   ("year_sent", "check", "prec", "fd_class"), ("name", "postal_code", "foc_number", "prefecture"),
   ("power_class", "member_number"))


def my_station_fields(editor):
   """Edit QSO's "Our station for this QSO" inputs by their designed rows
   (uEditQSOForm grpMyStation): the one container whose direct Edit children
   form rows of 4, 4, 4, 4 and 2. Rows and columns are observed geometry;
   a different shape fails rather than guessing which box is which."""
   matches = []
   expected = sum(len(names) for names in MY_STATION_ROWS)
   for container in editor.descendants():
      if container.class_name() == "Edit" or not container.is_visible():
         continue
      edits = [child for child in container.children() if child.class_name() == "Edit"]
      if len(edits) != expected:
         continue
      rows = {}
      for edit in edits:
         top = edit.rectangle().top
         key = next((existing for existing in rows if abs(existing - top) <= 4), top)
         rows.setdefault(key, []).append(edit)
      ordered = [sorted(rows[key], key=lambda c: c.rectangle().left) for key in sorted(rows)]
      if [len(row) for row in ordered] == [len(names) for names in MY_STATION_ROWS]:
         matches.append({name: control for names, row in zip(MY_STATION_ROWS, ordered)
            for name, control in zip(names, row)})
   if len(matches) != 1:
      raise RuntimeError("Edit QSO our-station group not uniquely observable: " + str(len(matches)))
   return matches[0]


def enter_without_cw(main, call, exchange, journal):
   """CALL and EXCHANGE typed and logged with Ctrl+Enter. Returns the two entry
   fields; whether the contact was taken is the caller's to judge."""
   call_field, exchange_field = entry_fields(main)
   if call_field.window_text() or exchange_field.window_text():
      raise AssertionError("Practice entry must be empty before starting a new contact")
   journal.perform("focus callsign for " + call, call_field.set_focus)
   journal.perform("type callsign " + call, lambda: call_field.type_keys(call))
   journal.perform("advance without CW", lambda: call_field.type_keys("^{ENTER}"))
   journal.perform("focus exchange", exchange_field.set_focus)
   if exchange_field.window_text():
      journal.perform("replace suggested exchange with " + exchange,
         lambda: exchange_field.set_edit_text(exchange))
   else:
      journal.perform("enter exchange " + exchange, lambda: exchange_field.type_keys(exchange, with_spaces=True))
   journal.perform("log without CW", lambda: exchange_field.type_keys("^{ENTER}"))
   if call_field.window_text():
      journal.perform("complete CQ logging stage without CW", lambda: exchange_field.type_keys("^{ENTER}"))
   return call_field, exchange_field


def log_without_cw(main, call, exchange, journal):
   call_field, exchange_field = enter_without_cw(main, call, exchange, journal)
   if call_field.window_text() or exchange_field.window_text():
      raise AssertionError("Entry fields did not clear after logging " + call)
