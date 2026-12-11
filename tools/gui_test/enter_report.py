"""Print bench_enter facts compactly: python tools/gui_test/enter_report.py <suite folder>.

One line per observation: step, call, exchange, focus, the text handed to the
CW buffer since the last observation, QSOs logged (call + zone columns) and
other windows. Reads every enter-*.json under the folder."""

import json
import sys
from pathlib import Path


def logged_text(rows):
   parts = []
   for row in rows:
      fields = [str(value) for key, value in row.items() if key.lower() in
         ("call", "callsign", "exchange", "zone", "itu_zone", "rst_received", "mode", "band")]
      parts.append("/".join(fields) if fields else json.dumps(row, default=str)[:160])
   return "; ".join(parts)


def main():
   folder = Path(sys.argv[1])
   for path in sorted(folder.rglob("enter-*.json")):
      facts = json.loads(path.read_text(encoding="utf-8"))
      print("=== " + facts["group"] + "  setup: " + json.dumps(
         [entry for entry in facts["setup"] if "texts" not in entry]))
      for case in facts["cases"]:
         print("--- " + case["label"] + "  A=" + case["call_a"] + " exch=" + case["exchange_action"] +
            " call=" + case["call_action"] + " B=" + case["call_b"] + " dismissed=" + repr(case["dismissed"]))
         for step in case["steps"]:
            log = step["log"]
            windows = [window["title"] for window in step["other_windows"]]
            print("   {:<18} call={!r:<10} exch={!r:<8} focus={:<8} cw={!r} logged={} win={} new={}".format(
               step["step"], step["call"], step["exchange"], step["focus"], log["cw_buffer_text"],
               logged_text(step["logged"]), windows, [text for text in step["new_texts"]][:6]))


if __name__ == "__main__":
   main()
