"""Stage and prepare the 5.1.22 guide-capture job (bench_guide_5122.py).

Reuses run_suite's stage/install/prepare, so the snapshot, fixture bundle and
fresh run folder are exactly the suite's; no seed run is needed because the job
starts with no contest log. Prints the vm_run.py command to run next (kept as a
separate step so neither half outlasts a foreground shell's time limit).
"""

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import sys
import uuid

from stage_main_build import DEFAULT_EXE, GUEST_PYTHON, stage
from run_suite import install, prepare


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("--exe", type=Path, default=DEFAULT_EXE)
   parser.add_argument("--data-root", type=Path)
   parser.add_argument("--host", default="tr4w-gui-test")
   parser.add_argument("--python", default=GUEST_PYTHON)
   parser.add_argument("--output", type=Path, default=Path("build-out/gui-regression"))
   parser.add_argument("--phase", default="bench-guide5122-log",
      choices=["bench-guide5122-log", "bench-guide5122-wizard", "bench-win492-open",
         "bench-win492-recheck"])
   args = parser.parse_args()
   args.k4_settings = None
   identifier = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S") + "-" + uuid.uuid4().hex[:6]
   output = (args.output / identifier).resolve()
   output.mkdir(parents=True)
   metadata = stage(args.exe, output / "build")
   fixture_root = install(args, metadata, output)
   root = metadata["vm_root"]
   run_name = "guide5122-" + identifier
   # The wizard phase is a brand-new install (no settings file), as the
   # suite's FRESH_INSTALL_CASES are.
   prepare(args, root, fixture_root, run_name, fresh_install=args.phase == "bench-guide5122-wizard")
   summary = {"suite": identifier, "build": metadata, "run": run_name, "root": root,
      "next": [sys.executable, str(Path(__file__).parent / "vm_run.py"), args.phase,
         "--host", args.host, "--python", args.python, "--root", root, "--run", run_name,
         "--output", str(output / "guide")]}
   (output / "summary.json").write_text(json.dumps(summary, indent=3), encoding="utf-8")
   print(json.dumps(summary, indent=3))
   return 0


if __name__ == "__main__":
   raise SystemExit(main())
