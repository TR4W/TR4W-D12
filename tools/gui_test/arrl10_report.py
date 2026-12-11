"""Print an ARRL 10 phase compactly: python tools/gui_test/arrl10_report.py <phase folder>.

Setup facts, one line per observation (call, exchange, focus, CrypticCWString,
the simulator's KY frames, QSOs logged), every qso row's scoring columns and
the export outcomes. Reads enter-arrl10-*.json and arrl10-rows.json."""

import json
import sys
from pathlib import Path

ROW_KEYS = ("callsign", "mode", "band", "rst_sent", "rst_received", "rcvd_qth", "rcvd_serial", "rcvd_state",
   "exchange_received", "qso_points", "is_dupe", "dupe")


def main():
   folder = Path(sys.argv[1])
   for path in sorted(folder.glob("enter-arrl10-*.json")):
      facts = json.loads(path.read_text(encoding="utf-8"))
      setup = facts.get("setup_facts", {})
      for key in ("arrl10_rows", "state_rows_found", "ok_questions", "startup_questions", "title_after_create",
            "call_history_log", "part_errors", "export_adif", "export_cabrillo", "export_windows", "k4sim"):
         if key in setup:
            print(key + ": " + json.dumps(setup[key], default=str)[:600])
      for step in setup.get("new_contest", []):
         print("new-contest " + step["step"] + " ok=" + str(step["ok_enabled"]) + " box=" + json.dumps(step["box"]) +
            " edits=" + json.dumps([e["text"] for e in step["edits"]]))
      config = [row for row in setup.get("config", []) if any("STATE" in str(c) or "MY " in str(c) for c in row)]
      print("config: " + json.dumps(config)[:800])
      for case in facts["cases"]:
         print("--- " + case["label"] + " " + case["call_action"])
         for step in case["steps"]:
            log = step["log"]
            logged = "; ".join("/".join(str(row.get(k, "")) for k in ("callsign", "mode", "exchange_received",
               "rcvd_qth", "rcvd_serial")) for row in step["logged"])
            print("   {:<22} {:<3} call={!r:<10} exch={!r:<8} focus={:<8} cryptic={} ky={} logged={} new={} win={}".format(
               step["step"], step["op_mode"], step["call"], step["exchange"], step["focus"],
               log["cryptic_strings"], step.get("sim_ky", ""), logged,
               [t for t in step["new_texts"] if len(t) > 3][:4], [w["title"] for w in step["other_windows"]]))
   rows_path = folder / "arrl10-rows.json"
   if rows_path.exists():
      rows = json.loads(rows_path.read_text(encoding="utf-8"))
      if rows:
         print("columns: " + ", ".join(rows[0].keys()))
      for row in rows:
         print("ROW " + json.dumps({k: v for k, v in row.items() if v not in (None, "", 0) and (k in ROW_KEYS
            or "mult" in k or "point" in k or "dupe" in k or "rcvd" in k or "exch" in k or k in ("band", "mode"))}))


if __name__ == "__main__":
   main()
