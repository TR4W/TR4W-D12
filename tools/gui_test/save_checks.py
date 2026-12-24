"""Pure helpers for the "what does Save do" cases (no pywinauto, no win32),
pinned by test_save_checks so they can be exercised without the VM."""

import re
import struct


# pnlCodeSpeed: "22 WPM", or "22 NO CW" with CW switched off (LOGWIND, DisplayCodeSpeed).
SPEED = re.compile(r"^(\d+) (WPM|NO CW)$")


def speed_in(texts):
   """The CW speed the main window shows, from its visible TEXTS."""
   found = [match.group(1) for match in (SPEED.match(text.strip()) for text in texts) if match]
   if len(found) != 1:
      raise RuntimeError("The CW speed is not shown exactly once: " + repr(found))
   return found[0]


def refusal(command, value):
   """uSettingsRegistry.SettingRefusedText."""
   return command + ' does not accept "' + value + '"'


def look_up(data, *path):
   """DATA[path...] with the key's case ignored; None where there is no such key."""
   for wanted in path:
      if not isinstance(data, dict):
         return None
      data = next((value for key, value in data.items() if key.casefold() == wanted.casefold()), None)
   return data


def differences(before, after, path=""):
   """The paths whose value differs between two parsed JSON files, sorted. A
   list is compared as one value."""
   if not (isinstance(before, dict) and isinstance(after, dict)):
      return [] if before == after else [path]
   found = []
   for key in sorted(set(before) | set(after)):
      found += differences(before.get(key), after.get(key), (path + "." if path else "") + key)
   return found


def reading_order(entries, same_row=10):
   """ENTRIES (name, (left, top, right, bottom)) row by row, each left to right.
   Two are on one row when their middles are at most SAME_ROW apart."""
   rows = []
   for entry in sorted(entries, key=lambda entry: entry[1][1] + entry[1][3]):
      middle = (entry[1][1] + entry[1][3]) // 2
      if rows and middle - rows[-1][0] <= same_row:
         rows[-1][1].append(entry)
      else:
         rows.append((middle, [entry]))
   return [entry for _, row in rows for entry in sorted(row, key=lambda entry: entry[1][0])]


def not_typed(value):
   """A stored station value that nobody typed: absent, empty, or 0 (MY ITU ZONE)."""
   return value in (None, "", 0, "0")


def starred(before, after):
   """The controls {handle: text} whose text gained a star in front."""
   return [handle for handle, text in after.items()
      if handle in before and re.match(r"^\d+L?$", before[handle]) and text == "*" + before[handle]]


def heartbeat(name="WSJT-X"):
   """WSJT-X's heartbeat datagram (NetworkMessage.hpp, schema 2, type 0)."""
   def text(value):
      data = value.encode("utf-8")
      return struct.pack(">I", len(data)) + data

   return struct.pack(">III", 0xADBCCBDA, 2, 0) + text(name) + struct.pack(">I", 3) + text("2.7.0") + text("bench")


def log_name(parks="", call="W1AW", number=""):
   """The file name of a POTA log as a pattern: date, the parks, the call, a number."""
   detail = "_".join(parks.replace(",", " ").split())
   return re.compile("^" + " ".join(part for part in ("POTA", r"\d{4}-\d{2}-\d{2}", re.escape(detail),
      re.escape(call), number) if part) + r"\.db$")


def pale_yellow(pixels):
   """How many of PIXELS (RGB) are the tip's background, clInfoBk (255, 255, 225)."""
   return sum(1 for red, green, blue in pixels if red >= 252 and green >= 252 and 218 <= blue <= 232)
