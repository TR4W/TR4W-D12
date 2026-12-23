"""Check actual Search Log filter choices, rendered calls and column persistence."""

import json
import time
from pywinauto.controls.win32_controls import ComboBoxWrapper
from pywinauto import mouse

from adif_fixtures import write_contacts
from bench_import import import_file
from bench_year_sent import select_band_mode
from search_box import search_boxes
from session import select_menu, capture, close_normally, launch, describe_windows
from visual_assert import compare_images
from contest_logs import logs_in


def column_edges(header):
   """Where the columns end in a picture of the grid's header, left to right:
   the pixel columns of one colour that is not the header's. The grid fits its
   columns to the results, so no position is fixed."""
   from PIL import Image
   with Image.open(header) as image:
      image = image.convert("RGB")
      ground = max(image.getcolors(1 << 20))[1]
      found = []
      for x in range(5, image.width - 5):
         colours = {image.getpixel((x, y)) for y in range(2, image.height - 2)}
         if len(colours) == 1 and ground not in colours:
            found.append(x)
   return found


def check(app, main, root, run_name, output, journal):
   directory = root / "runs" / run_name
   database = list(logs_in(directory, "CWOPEN*.db"))[0]
   source = directory / "mixed-search.adi"
   write_contacts(source, mixed=True)
   import_file(app, main, source, database, output, journal)
   select_menu(main, ("Search log",), journal)
   search = app.window(title="Search Log")
   search.wait("visible enabled", timeout=10)

   def controls():
      # Mode and Band are searchable drop-downs, Operator is still a combo box.
      boxes = sorted(search_boxes(search), key=lambda c: c.rectangle().left)
      combos = [c for c in search.descendants(class_name="LCLComboBox") if c.is_visible()]
      if len(boxes) != 2 or len(combos) != 1:
         raise AssertionError("Search must expose Mode, Band and Operator")
      query = min([c for c in search.descendants(class_name="Edit") if c.is_visible()], key=lambda c: c.rectangle().left)
      grids = [c for c in search.descendants(class_name="Window") if c.is_visible()
         and c.rectangle().width() > 700 and c.rectangle().height() > 150]
      if len(grids) != 1:
         raise RuntimeError("Search result grid not unique")
      return query, [*boxes, ComboBoxWrapper(combos[0].handle)], grids[0]

   query, (mode, band, operator), grid = controls()
   choices = {"mode": [s.strip() for s in mode.matches()], "band": [s.strip() for s in band.matches()],
      "operator": [s.strip() for s in operator.item_texts()]}
   (output / "choices.json").write_text(json.dumps(choices, indent=3), encoding="utf-8")
   describe_windows(app, output)
   capture(search, output / "initial.png")
   if set(choices["mode"]) != {"All", "CW", "SSB"}:
      raise AssertionError("Mode filter does not match the two logged modes: " + repr(choices))
   if set(choices["band"]) != {"All", "80", "40", "20", "15"}:
      raise AssertionError("Band filter does not match the four logged bands: " + repr(choices))
   if any("NON" in value for value in choices["operator"]):
      raise AssertionError("Operator filter exposes NON")
   images = []
   failures = []

   def header(name):
      area = grid.rectangle()
      path = output / (name + "-header.png")
      capture(search, path, region=(area.left + 1, area.top + 1, area.right - 18, area.top + 20))
      # Screen positions: the picture starts one pixel inside the grid.
      return [area.left + 1 + edge for edge in column_edges(path)]

   def snapshot(name):
      time.sleep(0.4)
      capture(search, output / (name + ".png"))
      top = grid.rectangle().top
      # Band is the first column, Callsign the fifth.
      edges = [grid.rectangle().left, *header(name)]
      for part, index in (("bands", 0), ("calls", 4)):
         capture(search, output / (name + "-" + part + ".png"),
            region=(edges[index] + 1, top + 21, edges[index + 1], top + 141))
      images.append(name)

   query.set_edit_text("GUI")
   snapshot("all")
   mode.choose("CW")
   snapshot("cw")
   mode.choose("SSB")
   snapshot("ssb")
   mode.choose("All")
   band.choose("80")
   snapshot("80m")
   query.set_edit_text("K6")
   time.sleep(0.3)
   if band.window_text().strip() != "All":
      raise AssertionError("Band did not fall back to All when the new calls have no 80 m contacts")
   band.choose("20")
   query.set_edit_text("K6R")
   time.sleep(0.3)
   if band.window_text().strip() != "20":
      raise AssertionError("Band choice was lost while narrowing a matching callsign")
   snapshot("k6-20m")
   query.set_edit_text("K1")
   time.sleep(0.3)
   if band.window_text().strip() != "All":
      raise AssertionError("Band did not fall back to All for a call absent on 20 m")
   snapshot("k1-fallback")
   from PIL import Image
   with Image.open(output / "k1-fallback-calls.png") as image:
      if len(image.convert("RGB").getcolors(1 << 20)) == 1:
         failures.append("The band fell back to All for K1, but the grid is empty: K1GUI on 80 m is not shown")
   band.choose("All")
   query.set_edit_text("")
   main.set_focus()
   select_band_mode(main, "10", "CW", journal)
   from qso_entry import log_without_cw
   log_without_cw(main, "K3GUI", "11 BOB", journal)
   search.set_focus()
   time.sleep(0.5)
   if "10" not in [s.strip() for s in band.matches()]:
      raise AssertionError("Open Search did not learn the newly logged 10 m band")
   query.set_edit_text("GUI")
   snapshot("new-band")
   before = header("before-drag")
   start = (before[0], grid.rectangle().top + 10)
   mouse.press(coords=start)
   for offset in range(5, 40, 5):
      mouse.move(coords=(start[0] + offset, start[1]))
      time.sleep(0.05)
   mouse.release(coords=(start[0] + 35, start[1]))
   time.sleep(0.4)
   after = header("dragged")
   if abs(after[0] - before[0] - 35) > 2:
      raise AssertionError("The Band column's edge went from " + str(before[0]) + " to " + str(after[0])
         + ", dragged 35 pixels")
   search.post_message(0x0010)
   search.wait_not("visible", timeout=10)
   close_normally(app, main, journal)
   stored = json.loads((directory / "tr4w.json").read_text(encoding="utf-8-sig"))
   (output / "stored-columns.json").write_text(json.dumps(stored.get("columns"), indent=3), encoding="utf-8")
   if not stored.get("columns"):
      raise AssertionError("Search drag did not persist any column widths")
   app = launch(root, run_name, database.name)
   main = app.window(title_re=r"TR4W v.*CWOPEN.*")
   main.wait("visible enabled", timeout=30)
   select_menu(main, ("Search log",), journal)
   search = app.window(title="Search Log")
   search.wait("visible enabled", timeout=10)
   query, combos, grid = controls()
   query.set_edit_text("GUI")
   time.sleep(0.6)
   header("restarted")
   compare_images(output / "restarted-header.png", output / "dragged-header.png", output / "header-diff.png")
   search.post_message(0x0010)
   search.wait_not("visible", timeout=10)
   for name in images:
      for region in ("calls", "bands"):
         try:
            filename = name + "-" + region
            compare_images(output / (filename + ".png"), directory / ("ui-baselines/search-" + filename + ".png"),
               output / (filename + "-diff.png"))
         except (RuntimeError, AssertionError) as error:
            failures.append(str(error))
   (output / "search-result.json").write_text(json.dumps({"choices": choices, "images": images,
      "failures": failures, "column_restart": True}, indent=3), encoding="utf-8")
   return {"passed": not failures, "failures": failures, "note": "Filter choices, rendered calls, live new band and dragged-column restart"}, app, main
