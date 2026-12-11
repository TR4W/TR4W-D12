"""Build the settings template for the live K4 Enter/Escape groups.

   python tools/gui_test/k4_fixture.py --library <operator tr4w.json> --output build-out/gui-k4/tr4w.json

Reads the operator's settings library READ-ONLY and copies exactly ONE radio
(default "K4D-278", which must be a K4 on NETWORK transport with no stored
password) into the suite's own fixture (fixtures/tr4w.json). It adds one
profile, "K4 SO1R": radio 1 = that K4, CW output 1 = CAT (CW by CAT), no
radio 2, made active and connected at startup. Nothing else is copied: no
keyer, cluster, logger, rotator or secret. The 2026-11-12 K4 run used the same
shape (docs/GUI_BENCH_RESULTS.md).
"""

import argparse
import copy
import json
from pathlib import Path

PROFILE = "K4 SO1R"


def build(library, radio_name, fixture):
   radios = [radio for radio in library.get("radios", []) if radio.get("name") == radio_name]
   if len(radios) != 1:
      raise SystemExit("Expected exactly one radio named " + radio_name + " in the library")
   radio = copy.deepcopy(radios[0])
   if radio.get("registryId") != "K4" or radio.get("transport") != "NETWORK":
      raise SystemExit(radio_name + " is not a network K4")
   if radio.get("networkPassword") or radio.get("networkUsername"):
      raise SystemExit(radio_name + " carries credentials; refusing to copy them")
   settings = copy.deepcopy(fixture)
   settings["radios"] = [radio]
   settings["keyers"] = []
   settings["profiles"] = [{"name": PROFILE, "radio1Id": radio["id"], "radio2Id": "", "cwOutput1Id": "",
      "cwOutput2Id": "", "radio1": radio["name"], "radio2": "", "defaultActiveSlot": 1,
      "cwOutput1": "CAT", "cwOutput2": "NONE"}]
   general = settings.setdefault("general", {})
   general["activeProfile"] = PROFILE
   general["autoConnect"] = True
   return settings


def main():
   parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
   parser.add_argument("--library", type=Path, required=True, help="operator tr4w.json, read only")
   parser.add_argument("--radio", default="K4D-278")
   parser.add_argument("--output", type=Path, required=True)
   args = parser.parse_args()
   library = json.loads(args.library.read_text(encoding="utf-8-sig"))
   fixture = json.loads((Path(__file__).parent / "fixtures" / "tr4w.json").read_text(encoding="utf-8-sig"))
   settings = build(library, args.radio, fixture)
   args.output.parent.mkdir(parents=True, exist_ok=True)
   args.output.write_text(json.dumps(settings, indent=3), encoding="utf-8")
   print(args.output)


if __name__ == "__main__":
   main()
