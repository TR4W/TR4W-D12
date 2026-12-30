"""
Tests for trmaster_names_hamdb.py (issues 531 and 591).  Plain asserts; run:
   python -I test_names_hamdb.py
No network: the "site" is a folder on disk.
"""

import csv
import gzip
import json
import os
import sqlite3
import sys
import tempfile
from pathlib import Path

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import lookup_build
import trmaster_build as tb
import trmaster_codec as tc
import trmaster_names_hamdb as hamdb


def check(got, want, label):
   assert got == want, "%s: got %r, wanted %r" % (label, got, want)


def make_site(folder, records):
   """A folder that holds what downloads.hamdb.org does; returns its address."""
   os.makedirs(folder, exist_ok=True)
   plain = os.path.join(folder, "plain.sqlite")
   if os.path.exists(plain):
      os.remove(plain)
   database = sqlite3.connect(plain)
   database.execute("CREATE TABLE callsigns (call TEXT PRIMARY KEY, fname TEXT, name TEXT)")
   database.executemany("INSERT INTO callsigns VALUES (?, ?, ?)", records)
   database.commit()
   database.close()
   packed = os.path.join(folder, "hamdb_lite.sqlite.gz")
   with open(plain, "rb") as source, gzip.open(packed, "wb") as target:
      target.write(source.read())
   write_manifest(folder, lookup_build.sha256_file(packed))
   return Path(folder).as_uri() + "/"


def write_manifest(folder, digest):
   with open(os.path.join(folder, "manifest.json"), "w", encoding="utf-8") as handle:
      json.dump({"files": {"sqlite_gz": {"filename": "hamdb_lite.sqlite.gz",
                                         "sha256": digest}}}, handle)


def test_operator_name():
   check(hamdb.operator_name("OK1AOU", "Jaroslav", "Winkler"), "JAROSLAV", "a person")
   check(hamdb.operator_name("LX3AA", "Walter Vincente", "Gomes"), "WALTER", "the first word")
   check(hamdb.operator_name("DL1AA", "Jürgen", ""), "JURGEN", "plain ASCII")
   check(hamdb.operator_name("GI0LAM", "Geoff.", "Lamb"), "GEOFF", "a trailing period")
   check(hamdb.operator_name("BG0GAA", "Mr. Sheng", ""), "SHENG", "a title is no name")
   check(hamdb.operator_name("LZ2KAC", "Radio club TU-Gabrovo", ""), "", "a club")
   check(hamdb.operator_name("W2AA", "Bob", "BIG GUN CONTEST CLUB"), "", "a club in the last name")
   check(hamdb.operator_name("IK2HAB", "HAB", ""), "", "a part of the call")
   check(hamdb.operator_name("9A4AA", "M", ""), "", "one letter")
   check(hamdb.operator_name("AA5Z", "", ""), "", "nothing")
   check(hamdb.operator_name("IQ3GO", "Ari", ""), "", "an Italian club call")
   check(hamdb.operator_name("OH3HZ", "Ari", ""), "ARI", "the same word is a Finnish name")
   check(hamdb.operator_name("EA1RKF", "RC", ""), "", "initials")
   check(hamdb.operator_name("BA6IA", "Xinxiangshiwuxiandianxiehui", ""), "", "joined words")


def test_a_german_name_in_one_field():
   def name(call, first, last):
      return hamdb.operator_name(call, *hamdb.first_and_last(call, first, last))
   check(name("DH1AA", "", "Thomas Muster"), "THOMAS", "the first word")
   check(name("DF1AA", "", "Dr. Gerhard Beispiel"), "GERHARD", "behind a title")
   check(name("DJ1AA", "", "Dr. Klaus-A. Muster"), "KLAUS", "an initial joined to it")
   check(name("DA1AA", "", "Roland Michael Muster"), "ROLAND", "two given names")
   check(name("DF0AA", "", "Carsten Muster"), "", "a club call, though a person is named")
   check(name("DL0AA", "Karl", "Muster"), "", "a club call with a first name too")
   check(name("DL1AA", "", "DARC Ortsverband Muster"), "", "a club")
   check(name("DL1AA", "", "Muster"), "", "a last name alone")
   check(name("JA1AA", "", "Muster Taro"), "", "elsewhere the order is not known")


def test_manifest():
   good = {"files": {"sqlite_gz": {"filename": "a.sqlite.gz", "sha256": "AB" * 32}}}
   check(hamdb.published_file(good), ("a.sqlite.gz", "ab" * 32), "a usable manifest")
   for name in ("../a.gz", "x/y.gz", ""):
      bad = {"files": {"sqlite_gz": {"filename": name, "sha256": "ab" * 32}}}
      try:
         hamdb.published_file(bad)
      except ValueError:
         continue
      raise AssertionError("a manifest naming %r was accepted" % name)


def test_refresh():
   with tempfile.TemporaryDirectory() as folder:
      site = os.path.join(folder, "site")
      work = os.path.join(folder, "work")
      check(hamdb.refresh(work, Path(site).as_uri() + "/"), None, "no site and no copy")
      url = make_site(site, [("OK1AOU", "Jaroslav", "Winkler")])
      local = hamdb.refresh(work, url)
      check(os.path.exists(local), True, "the first download")
      first = lookup_build.sha256_file(local)

      os.remove(os.path.join(site, "hamdb_lite.sqlite.gz"))
      check(hamdb.refresh(work, url), local, "an unchanged checksum downloads nothing")

      make_site(site, [("OK1AOU", "Petr", "")])
      write_manifest(site, "0" * 64)
      check(hamdb.refresh(work, url), local, "a wrong checksum keeps the last good copy")
      check(lookup_build.sha256_file(local), first, "and that copy is untouched")
      check(os.path.exists(local + ".new"), False, "the bad download is gone")

      make_site(site, [("OK1AOU", "Petr", "")])
      hamdb.refresh(work, url)
      check(lookup_build.sha256_file(local) != first, True, "a new file replaces the old one")


def test_qrz_comes_first():
   with tempfile.TemporaryDirectory() as folder:
      site = make_site(os.path.join(folder, "site"), [
         ("DL1AA", "Hans", ""), ("DL2AA", "Karl", ""), ("DL3AA", "Fritz", ""),
         ("OH0AA", "Ara", ""), ("K1ABC", "Robert", ""),
         ("AB1CD", "Robert", ""), ("VE3AAA", "Robert", ""), ("CO2AA", "Jose", "")])
      dta = os.path.join(folder, "pass1.dta")
      tc.write_dta(dta, {"DL1AA": {"Name": "HANNES"}, "DL2AA": {}, "DL3AA": {},
                         "OH0AA": {}, "K1ABC": {}, "AB1CD": {}, "VE3AAA": {},
                         "CO2AA": {}, "K1XYZ": {}})
      qrz = os.path.join(folder, "qrz.csv")
      hamdb.write_csv(qrz, [("DL2AA", "KALLE")])
      cache = os.path.join(folder, "cache.json")
      with open(cache, "w", encoding="utf-8") as handle:
         json.dump({"OH0AA": {"name": "", "qname": "Aalands Radioamatoerer"},
                    "DL3AA": {"name": ""}, "DL2AA": {"name": "KALLE", "qname": "Meier"}}, handle)
      out = os.path.join(folder, "hamdb.csv")
      real = hamdb.refresh
      hamdb.refresh = lambda workdir: real(workdir, site)
      try:
         check(hamdb.main(["--dta", dta, "--names-csv", qrz, "--out", out,
                           "--qrz-cache", cache, "--workdir", os.path.join(folder, "work")]),
               0, "the run")
      finally:
         hamdb.refresh = real
      with open(out, newline="", encoding="utf-8") as handle:
         rows = [tuple(row) for row in csv.reader(handle)]
      check(rows, [("CO2AA", "JOSE"), ("DL3AA", "FRITZ")],
            "only calls outside the US and Canada that no list and not QRZ name, and no QRZ club")

      names = tb.add_missing_names({"CO2AA": "PEPE"}, tb.load_names_csv(out, "HamDB"))
      check(names, {"CO2AA": "PEPE", "DL3AA": "FRITZ"}, "a QRZ name is never replaced")


if __name__ == "__main__":
   test_operator_name()
   test_a_german_name_in_one_field()
   test_manifest()
   test_refresh()
   test_qrz_comes_first()
   print("test_names_hamdb: all passed")
