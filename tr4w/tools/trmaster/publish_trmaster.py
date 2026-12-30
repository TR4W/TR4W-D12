"""Put TRMASTER.DTA where Help > Download TRMASTER.DTA finds it.

   python publish_trmaster.py              check the file and say what the site serves
   python publish_trmaster.py --publish    put it there and wait until it is served

The file is tr4w/target/TRMASTER.DTA, the one that is committed and shipped.  The
workflow publish-trmaster.yml runs this for every push to main that changes it.
"""

import argparse
import hashlib
import subprocess
import tempfile
import time
from pathlib import Path
from urllib.request import Request, urlopen

import trmaster_codec
from pages_deploy import DEFAULT_DEPLOY_URL, publish_files


TARGET_FILE = Path(__file__).resolve().parents[2] / "target" / "TRMASTER.DTA"
ASSET_NAME = TARGET_FILE.name
PUBLIC_URL = "https://tr4w.github.io/TRMASTER.DTA"
DEPLOY_WAIT_SECONDS = 600


def verify_asset(path):
   data = trmaster_codec.read_dta(path)
   calls = data["calls"]
   if data["end_offset"] != data["file_size"] or not calls:
      raise ValueError(f"{ASSET_NAME} has an invalid end offset or no calls")
   if not any(fields.get("Name") for fields in calls.values()):
      raise ValueError(f"{ASSET_NAME} has no operator names")
   digest = hashlib.sha256(path.read_bytes()).hexdigest()
   print(f"{ASSET_NAME}: {len(calls):,} calls, SHA-256 {digest}", flush=True)
   return digest


def public_digest():
   """SHA-256 of what the program would download now; None when nothing is there."""
   request = Request(PUBLIC_URL, headers={"Cache-Control": "no-cache"})
   try:
      with urlopen(request, timeout=30) as response:
         return hashlib.sha256(response.read()).hexdigest()
   except OSError:
      # Pages answers 404 until the first deployment finishes.
      return None


def wait_until_served(digest):
   deadline = time.monotonic() + DEPLOY_WAIT_SECONDS
   while public_digest() != digest:
      if time.monotonic() > deadline:
         raise RuntimeError(f"{PUBLIC_URL} does not serve this file yet. "
                            "Check the Pages deployment and run the command again.")
      time.sleep(10)


def main():
   parser = argparse.ArgumentParser(description=__doc__,
                                    formatter_class=argparse.RawDescriptionHelpFormatter)
   parser.add_argument("--publish", action="store_true", help="update the public copy")
   parser.add_argument("--deploy-url", default=DEFAULT_DEPLOY_URL,
                       help="git address of the Pages repository")
   args = parser.parse_args()
   try:
      digest = verify_asset(TARGET_FILE)
      if public_digest() == digest:
         print(f"{PUBLIC_URL} serves this file already.")
         return 0
      if not args.publish:
         print(f"{PUBLIC_URL} does NOT serve this file. Use --publish to put it there.")
         return 0
      with tempfile.TemporaryDirectory(prefix="trmaster-") as directory:
         publish_files([TARGET_FILE], args.deploy_url,
                       f"{ASSET_NAME}, SHA-256 {digest[:16]}", Path(directory))
      print("Pushed. Waiting for the public file.", flush=True)
      wait_until_served(digest)
      print(f"{PUBLIC_URL} serves this file.")
   except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
      parser.exit(1, f"{parser.prog}: {error}\n")
   return 0


if __name__ == "__main__":
   raise SystemExit(main())
