"""
HamDB name resolver -> CALL,NAME CSV (issues 531 and 591).

Fills names for calls outside the US and Canada that QRZ has NOT got.  QRZ is the authority: it is asked
first (trmaster_names_qrz.py), nothing it answered is replaced, and a call it
lists as a club gets no name from here either.

HamDB.org publishes its callbook as one SQLite file.  No callsign is sent
anywhere: the file is downloaded only when the published checksum differs from
the copy in the work folder, and is verified before it replaces that copy.  When
it cannot be had, the last good copy is used; with no copy the CSV is empty and
the build goes on, as it does without a QRZ subscription.

Grids are left out on purpose: many of HamDB's are the center of a city or a
postal code, and a wrong grid would be offered in a grid contest.

Terms (ATTRIBUTION.txt at downloads.hamdb.org): credit HamDB.org with a link, and
never sell the data.

Run with `python` (not `-I`): it imports its sibling modules.
"""

import argparse
import csv
import json
import os
import re
import sqlite3
import sys

import lookup_build
import trmaster_build as tb
import trmaster_codec as tc
from trmaster_names_qrz import CLUB_WORDS, DEFAULT_CACHE, ascii_fold, log

HAMDB_BASE_URL = "https://downloads.hamdb.org/"
LOCAL_FILE = "hamdb_lite.sqlite.gz"

# Organizations as they are written in other languages; CLUB_WORDS is QRZ's list.
ORGANIZATION_WORDS = CLUB_WORDS | {
   "CLUBE", "CIRCOLO", "GRUPPO", "GRUPO", "LIGA", "LEAGUE", "MUSEO", "MUSEUM",
   "RADIOCLUB", "RADIOKLUB", "RADIOAMATORI", "RADIOAFICIONADOS", "SECTION",
   "ORTSVERBAND", "AMATEURFUNKGRUPPE", "DARC", "VFDB", "SCHULE", "UNIVERSITAT",
   "SEZIONE", "SECCION", "UNION", "VEREIN", "ORARI", "BRANCH", "CONTESTTEAM",
}
TITLES = {"MR", "MRS", "MS", "DR", "ING", "PROF"}
# A given name is one to three words; more is a description of a station.
MAX_NAME_WORDS = 3
MAX_NAME_LETTERS = 15
# Series given to clubs only: Italy (IQ), France (F4K..), China (BY), Sweden (SK),
# the Netherlands (PI4), Germany (DA0..DR0: the name is of the person responsible).
CLUB_CALL_RE = re.compile(r"^(IQ\d|F\dK|BY\d|SK\d|PI4|D[A-R]0)")
# The ITU series of the United States and Canada: QRZ covers those two (issue 531).
US_OR_CANADA_RE = re.compile(r"^([KNW]|A[A-L]|V[A-GOXY]|C[F-KYZ]|X[J-O])")
GERMAN_CALL_RE = re.compile(r"^D[A-R]\d")


# --- the file ----------------------------------------------------------------

def published_file(manifest):
   """(file name, sha256) of the SQLite file named by HamDB's manifest."""
   entry = manifest["files"]["sqlite_gz"]
   name = entry["filename"]
   digest = entry["sha256"].lower()
   if not re.fullmatch(r"[A-Za-z0-9_.-]+", name) or not re.fullmatch(r"[0-9a-f]{64}", digest):
      raise ValueError("the manifest names no usable file")
   return name, digest


def refresh(workdir, base_url=HAMDB_BASE_URL):
   """Bring the local copy up to date.  Returns its path, or None without one."""
   local = os.path.join(workdir, LOCAL_FILE)
   fresh = local + ".new"
   try:
      manifest_path = tb.download(base_url + "manifest.json",
                                  os.path.join(workdir, "hamdb_manifest.json"), force=True)
      with open(manifest_path, encoding="utf-8") as handle:
         name, digest = published_file(json.load(handle))
      if os.path.exists(local) and lookup_build.sha256_file(local) == digest:
         log("HamDB: the local copy is current")
         return local
      tb.download(base_url + name, fresh, force=True)
      if lookup_build.sha256_file(fresh) != digest:
         raise ValueError("the download does not match its published checksum")
      os.replace(fresh, local)
      return local
   except (OSError, ValueError, KeyError, TypeError) as error:
      if os.path.exists(fresh):
         os.remove(fresh)
      if os.path.exists(local):
         log(f"HamDB: WARNING, using the last good copy: {error}")
         return local
      log(f"HamDB skipped, there is no local copy: {error}")
      return None


# --- names -------------------------------------------------------------------

def operator_name(call, first_name, last_name):
   """The first name of a person, uppercase ASCII, or '' for anything else."""
   if CLUB_CALL_RE.match(call):
      return ""
   words = [word.strip(".,()\"'") for word in ascii_fold(first_name).upper().split()]
   words = [word for word in words if word and word not in TITLES]
   everything = set(words) | set(ascii_fold(last_name).upper().split())
   if not words or len(words) > MAX_NAME_WORDS or everything & ORGANIZATION_WORDS:
      return ""
   name = re.sub(r"-[A-Z]$", "", words[0])      # Klaus-A. is Klaus
   # Some records hold a part of the callsign where the name belongs.
   if name in call or not tb.valid_name(name):
      return ""
   # Initials (RC, LL) have no vowel; a run of joined words is no given name.
   if len(name) > MAX_NAME_LETTERS or not set(name) & set("AEIOUY"):
      return ""
   return name


def first_and_last(call, first_name, last_name):
   """HamDB has many German names as 'Thomas Umbreit' in the last name alone."""
   words = last_name.split()
   if first_name.strip() or len(words) < 2 or not GERMAN_CALL_RE.match(call):
      return first_name, last_name
   return " ".join(words[:-1]), words[-1]


def qrz_organizations(cache_path):
   """Calls QRZ lists with a title but no personal name: clubs, not people."""
   if not os.path.exists(cache_path):
      return set()
   with open(cache_path, encoding="utf-8") as handle:
      cache = json.load(handle)
   return {call for call, entry in cache.items()
           if isinstance(entry, dict) and entry.get("qname") and not entry.get("name")}


def nameless_calls(dta_path, qrz_names):
   """Calls of a built .dta, outside the US and Canada, that neither it nor QRZ names."""
   calls = tc.read_dta(dta_path)["calls"]
   return sorted(call for call, record in calls.items()
                 if not record.get("Name") and call not in qrz_names
                 and not US_OR_CANADA_RE.match(call))


def resolve(database, calls, organizations):
   rows = []
   for call in calls:
      if call in organizations:
         continue
      found = database.execute(
         "SELECT fname, name FROM callsigns WHERE call = ?", (call,)).fetchone()
      if found:
         name = operator_name(call, *first_and_last(call, found[0] or "", found[1] or ""))
         if name:
            rows.append((call, name))
   return rows


def write_csv(path, rows):
   with open(path, "w", newline="", encoding="utf-8") as handle:
      csv.writer(handle).writerows(rows)


def main(argv=None):
   parser = argparse.ArgumentParser(description="HamDB name resolver -> CALL,NAME CSV")
   parser.add_argument("--dta", required=True, help="built .dta; resolve its nameless calls")
   parser.add_argument("--names-csv", required=True, help="the QRZ names; none is asked again")
   parser.add_argument("--out", required=True, help="output CALL,NAME CSV")
   parser.add_argument("--qrz-cache", default=DEFAULT_CACHE, help="QRZ cache, to know its clubs")
   parser.add_argument("--workdir", default="_work")
   args = parser.parse_args(argv)

   write_csv(args.out, [])
   path = refresh(args.workdir)
   if path is None:
      return 0

   calls = nameless_calls(args.dta, tb.load_names_csv(args.names_csv))
   organizations = qrz_organizations(args.qrz_cache)
   try:
      with tb.gzipped_database(path) as database:
         rows = resolve(database, calls, organizations)
   except (OSError, EOFError, sqlite3.Error) as error:
      log(f"HamDB skipped, its file cannot be read: {error}")
      return 0
   write_csv(args.out, rows)
   log(f"HamDB: {len(rows)} name(s) for {len(calls)} call(s) that QRZ has no name for")
   log("Callsign data provided by HamDB.org (https://www.hamdb.org)")
   return 0


if __name__ == "__main__":
   sys.exit(main())
