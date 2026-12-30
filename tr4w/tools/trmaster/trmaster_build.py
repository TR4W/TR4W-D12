#!/usr/bin/env python3
"""
Offline TRMASTER.DTA builder.

Unions a fresh callsign list (supercheckpartial MASTER.DTA, or optionally the
richer SCP.DB sqlite) with the membership/name layer (CWops roster CSV, FOC,
HSC) and any previously-accumulated names from the existing TRMASTER.DTA, then
writes a single K1EA .dta that TR4W's existing reader consumes unchanged.

Pipeline (Name precedence shown, high -> low):  CWops > FOC > history > seed > QRZ
> Marconi Club > HamDB
Every name from every source (and from the previous DTA) must pass
valid_name() (letters, internal space/hyphen/apostrophe, >= 2 letters); a
rejected name is logged and the call falls through to the next source.
  call universe  = MASTER.DTA calls  (+ every roster/existing call)
  per call fields:
    1. existing TRMASTER.DTA            (preserve accumulated Name + memberships)
    2. callsign-history files          -> Name (curated on-air names; override the
       (ICWC-MST / K1USN SST / VE2FK)      accumulated seed/QRZ name, but the
                                           authoritative CWops/FOC rosters below
                                           still win)
    3. CWops CSV   -> User1 (CWops #) + Name (overrides; roster is current)
    4. FOC         -> FOC #            + Name (roster name wins)
    5. HSC         -> User2 (HSC #)
       Marconi Club -> User3 (MC #)
    6. name resolver (optional --names-csv from your FCC/QRZ script) fills any
       call still missing a Name

Nothing here runs inside TR4W. Run it before the monthly build.

  python trmaster_build.py --out TRMASTER.DTA \
      --existing ../../target/TRMASTER.DTA \
      --download-master --cwops-url <google-csv-export-url> \
      [--scp-db _work/SCP.DB] [--names-csv names.csv] [--foc-csv foc.csv]

See README.md in this directory for source URLs and the FCC/QRZ hook.
"""

import argparse
import csv
import glob as globmod
import gzip
import os
import re
import shutil
import sqlite3
import sys
import tempfile
import urllib.request
from contextlib import closing, contextmanager
from pathlib import Path

import trmaster_codec as tc

CALL_RE = re.compile(r"^[A-Z0-9/]{3,}$")

# Prefixes where QRZ / licensing coverage is comprehensive enough that
# "not QRZ-verified" reliably means lapsed/invalid: US (K/N/W/AA-AL),
# UK (G/M/2E/2I/2M/2U/2W), Canada (VA/VE/VO/VY). Everywhere else is DX, where
# QRZ is NOT a definitive source, so those calls are never pruned.
US_UK_CA_RE = re.compile(r"^([KNW]|A[A-L]|G|M|2[EIMUW]|V[AEOY])")


def is_qrz_reliable_region(call):
    return bool(US_UK_CA_RE.match(call))
MASTER_DTA_URL = "https://supercheckpartial.com/downloads/MASTER.DTA"
SCP_DB_URL = "https://supercheckpartial.com/downloads/SCP.DB"


def log(msg):
    print(msg, flush=True)


def download(url, dest, force=False, user_agent="tr4w-trmaster-build"):
    if os.path.exists(dest) and not force:
        log(f"  cached: {dest} ({os.path.getsize(dest)} bytes)")
        return dest
    log(f"  downloading {url} -> {dest}")
    os.makedirs(os.path.dirname(dest) or ".", exist_ok=True)
    # user_agent=None sends urllib's default: data.fcc.gov answers 403 to a custom one.
    req = urllib.request.Request(url, headers={"User-Agent": user_agent} if user_agent else {})
    part = dest + ".part"   # stream to a side file: big downloads, and a failed one leaves dest alone
    with urllib.request.urlopen(req, timeout=120) as r, open(part, "wb") as f:
        shutil.copyfileobj(r, f, 1024 * 1024)
    os.replace(part, dest)
    log(f"  saved {os.path.getsize(dest)} bytes")
    return dest


def valid_call(c):
    return bool(c) and bool(CALL_RE.match(c))


# An operator name is words of A-Z joined by a single space, hyphen or
# apostrophe (MARY-ANN, O'BRIEN, JEAN PIERRE).  No digits, no other
# punctuation, no leading/trailing/doubled separator.  The DTA stores names
# UPPERCASE, so lower case is not accepted here.
NAME_RE = re.compile(r"^[A-Z]+(?:[ '-][A-Z]+)*$")


def valid_name(n):
    """True if `n` is a usable operator name: shaped like NAME_RE and at least
    2 letters.  Rejects '2A', 'QRA:', 'NIGHTOWL()', '(YU)', 'KARL-', 'U'."""
    return bool(n) and bool(NAME_RE.match(n)) and sum(c.isalpha() for c in n) >= 2


def accept_name(call, name, source):
    """THE name gate: every name source passes its names through here before
    they are merged.  Returns `name` if valid, else None after logging the call,
    the name and the source, so the caller leaves the call to the next source
    in the precedence order (a bad curated name never erases a good lower one)."""
    if valid_name(name):
        return name
    log(f"  rejected name {name!r} for {call} from {source}")
    return None


# --- source loaders ---------------------------------------------------------

def load_calls_from_dta(path):
    """Just the callsign universe from a .dta (e.g. supercheckpartial MASTER.DTA)."""
    return set(tc.read_dta(path)["calls"].keys())


def load_calls_from_scpdb(path, min_annual_rate=0):
    """Callsign universe from SCP.DB; optional activity floor via annual_rate."""
    out = set()
    c = sqlite3.connect(path)
    for call, rate in c.execute("select callsign, annual_rate from callsigns"):
        if call and valid_call(call.upper()):
            if min_annual_rate and (rate or 0) < min_annual_rate:
                continue
            out.add(call.upper())
    c.close()
    return out


def load_scpdb_verified(path):
    """From SCP.DB return (all_calls, qrz_verified_calls).
    QRZ-verified = bit 4 of the `verified` bitmask."""
    allc, ver = set(), set()
    c = sqlite3.connect(path)
    for call, v in c.execute("select callsign, verified from callsigns"):
        if not call:
            continue
        cu = call.upper()
        allc.add(cu)
        if (v or 0) & (1 << 4):
            ver.add(cu)
    c.close()
    return allc, ver


def load_existing(path):
    """Existing TRMASTER fields, to preserve accumulated names + memberships."""
    if not path or not os.path.exists(path):
        return {}
    calls = tc.read_dta(path)["calls"]
    # A name carried forward from the previous DTA is held to the same rule as
    # any other source, so an old file cannot keep a junk name alive.
    for call, f in calls.items():
        if "Name" in f and accept_name(call, f["Name"], "previous DTA") is None:
            del f["Name"]
    return calls


def parse_cwops_csv(path):
    """CWops roster CSV -> {CALL: {'User1': cwops#, 'Name': FIRSTNAME}}.

    Positional columns (no usable header): [2]=call [3]=number [4]=first name.
    """
    out = {}
    with open(path, newline="", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if len(row) < 5:
                continue
            call = row[2].strip().upper()
            num = row[3].strip()
            name = row[4].strip().upper()
            if not valid_call(call) or not num.isdigit():
                continue
            rec = {"User1": num}
            if name and accept_name(call, name, "CWops"):
                rec["Name"] = name
            out[call] = rec
    return out


MARCONI_HEADER = ["MC number", "Call", "Name"]


def parse_marconi_csv(path):
    """Marconi Club A.R.I. Loano member list -> {CALL: {'User3': MC#, 'Name': NAME}}.

    'MC1037;NY4I;Thomas' below one header line. Anything else, such as an error page
    of the site, raises ValueError: a build must not lose the members in silence.
    """
    out = {}
    with open(path, newline="", encoding="utf-8-sig", errors="replace") as f:
        rows = csv.reader(f, delimiter=";")
        if next(rows, None) != MARCONI_HEADER:
            raise ValueError(f"{path} is not the Marconi Club member list")
        for row in rows:
            if len(row) != 3:
                continue
            number = re.fullmatch(r"MC(\d+)", row[0].strip().upper())
            call = row[1].strip().upper()
            # N0CALL holds the place of a member whose call the club does not know.
            if not number or not valid_call(call) or call == "N0CALL":
                continue
            rec = {"User3": number.group(1)}
            name = row[2].strip().upper()
            if name and accept_name(call, name, "Marconi Club"):
                rec["Name"] = name
            out[call] = rec
    if not out:
        raise ValueError(f"{path} names no member")
    return out


def parse_simple_csv(path, field):
    """Generic 'CALL,NUMBER[,NAME]' loader for FOC/HSC exports.
    `field` is 'FOC' or 'User2'. Returns {CALL: {field: num, ['Name': NAME]}}.
    """
    out = {}
    if not path or not os.path.exists(path):
        return out
    with open(path, newline="", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if not row:
                continue
            call = row[0].strip().upper()
            if not valid_call(call):
                continue
            rec = {}
            if len(row) > 1 and row[1].strip():
                rec[field] = row[1].strip()
            if len(row) > 2 and row[2].strip():
                name = row[2].strip().upper()
                if accept_name(call, name, f"{field} csv"):
                    rec["Name"] = name
            if rec:
                out[call] = rec
    return out


def load_names_csv(path, source="names csv (QRZ)"):
    """Optional name source (e.g. produced by the user's FCC/QRZ scripts):
    'CALL,NAME' -> {CALL: NAME(upper)}.  This is the name-resolver hook.
    `source` is what a rejected name is logged with.
    """
    out = {}
    if not path or not os.path.exists(path):
        return out
    with open(path, newline="", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if len(row) >= 2 and valid_call(row[0].strip().upper()) and row[1].strip():
                call = row[0].strip().upper()
                name = accept_name(call, row[1].strip().upper(), source)
                if name:
                    out[call] = name
    return out


def add_missing_names(names, more):
    """`names`, and from `more` only the calls it has not got."""
    return {**more, **names}


GRID_RE = re.compile(r"^[A-R]{2}[0-9]{2}([a-x]{2})?$")


def section_code(value):
   section = value.strip().upper()
   return section if 0 < len(section) <= 5 and section.isalnum() else ""


def load_geo_csv(path):
    """Optional geo source from trmaster_names_qrz.py --geo-out:
    'CALL,GRID,SECTION' -> {CALL: {'Grid': ..., 'Section': ...}}.

    A value is kept only if it fits the slot it is going into -- Grid is a
    4 or 6 character Maidenhead square (string[6]), Section at most 5
    printable characters (string[5]) -- so a bad row cannot put a long or
    control-character value into a record the 4.x reader would then split.
    """
    out = {}
    if not path or not os.path.exists(path):
        return out
    with open(path, newline="", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if not row or not valid_call(row[0].strip().upper()):
                continue
            rec = {}
            if len(row) > 1 and GRID_RE.match(row[1].strip()):
                rec["Grid"] = row[1].strip()
            if len(row) > 2:
                sec = section_code(row[2])
                if sec:
                    rec["Section"] = sec
            if rec:
                out[row[0].strip().upper()] = rec
    return out


@contextmanager
def gzipped_database(archive_path):
   """A .sqlite.gz opened read-only, unpacked into a folder that goes with it."""
   with tempfile.TemporaryDirectory(prefix="trmaster-db-") as temporary:
      database_path = Path(temporary) / "unpacked.sqlite"
      with gzip.open(archive_path, "rb") as archive, database_path.open("wb") as extracted:
         shutil.copyfileobj(archive, extracted, length=1024 * 1024)
      with closing(sqlite3.connect(database_path.as_uri() + "?mode=ro", uri=True)) as database:
         yield database


def load_ised_sections(snapshot):
   """Read resolved Canadian sections from the local lookup_build.py snapshot."""
   if not snapshot:
      return {}

   sections = {}
   with gzipped_database(snapshot) as database:
      rows = database.execute(
         "SELECT call_sign, arrl_section FROM callsign "
         "WHERE country = 'CA' AND arrl_section IS NOT NULL"
      )
      for call, value in rows:
         section = section_code(value)
         if section:
            sections[call] = section
   return sections


def resolve_history_files(patterns):
    """Resolve each --history-glob pattern to the single NEWEST matching file.

    The monthly workflow is to drop an updated copy (new version suffix, e.g.
    ICWC-MST-047.txt -> ICWC-MST-048.txt) into the seed dir. Picking only the
    newest per pattern means the fresh drop fully supersedes the prior month:
    a name corrected/removed there is not resurrected from a stale old copy left
    behind. `sorted(..., reverse=True)` puts the highest (zero-padded) version
    first; it also prefers 'ICWC-MST-047.txt' over the 'ICWC-MST-047 (1).txt'
    accidental download dup. Returns files in the given pattern order = priority.
    """
    files = []
    for pat in patterns or []:
        matches = sorted(globmod.glob(pat), reverse=True)
        if not matches:
            log(f"  history: no file matches {pat}")
            continue
        if len(matches) > 1:
            log(f"  history: {len(matches)} files match {pat}; using newest "
                f"{os.path.basename(matches[0])} "
                f"(ignoring {[os.path.basename(m) for m in matches[1:]]})")
        files.append(matches[0])
    return files


def load_history_names(paths):
    """N1MM-style callsign-history files (ICWC-MST, K1USN SST, VE2FK Names, ...).

    Format: CSV, col0 = CALL, col1 = NAME; lines starting with '#' or '!!' are
    comment/header lines and are skipped. `paths` is in PRIORITY order: the first
    file to define a name for a call wins (later files only fill calls not yet
    seen). Returns {CALL: NAME(upper)}.
    """
    out = {}
    for path in paths:
        if not path or not os.path.exists(path):
            continue
        n0 = len(out)
        with open(path, newline="", encoding="utf-8", errors="replace") as f:
            for row in csv.reader(f):
                if not row:
                    continue
                c0 = row[0].strip()
                if not c0 or c0.startswith("#") or c0.startswith("!!"):
                    continue
                call = c0.upper()
                name = row[1].strip().upper() if len(row) > 1 else ""
                if (valid_call(call) and name and call not in out and
                        accept_name(call, name, os.path.basename(path))):
                    out[call] = name
        log(f"  history {os.path.basename(path)}: +{len(out) - n0} new names "
            f"(total {len(out)})")
    return out


# --- merge ------------------------------------------------------------------

def merge(universe, existing, history, cwops, foc, hsc, names, geo=None,
          ised_sections=None, marconi=None):
    """Build {CALL: fields} by the documented precedence.

    Name precedence (high -> low): CWops > FOC > history > seed(existing) > QRZ
    > Marconi Club > HamDB (`names` holds these three; add_missing_names ranks them).
    `marconi` gives a member's number and puts the call in the file.

    Grid uses QRZ when the seed has no value. Section precedence is
    curated seed > resolved Canadian ISED section > QRZ.

    History calls, like the CWops/FOC/HSC/Marconi rosters, expand the call universe
    (curated active participants) and are therefore never pruned.
    """
    calls = (set(universe) | set(existing) | set(history)
             | set(cwops) | set(foc) | set(hsc) | set(marconi or {}))
    out = {}
    for call in calls:
        f = {}
        # 1. preserve accumulated data (seed Name + memberships)
        if call in existing:
            f.update(existing[call])
        # 2. callsign-history files override the accumulated seed/QRZ name
        #    (curated on-air names). Applied BEFORE CWops/FOC so those
        #    authoritative rosters still win over the history name.
        if call in history:
            f["Name"] = history[call]
        # 3. CWops (current roster wins for number + name)
        if call in cwops:
            f["User1"] = cwops[call]["User1"]
            if cwops[call].get("Name"):
                f["Name"] = cwops[call]["Name"]
        # 4. FOC (roster name wins over history)
        if call in foc:
            if foc[call].get("FOC"):
                f["FOC"] = foc[call]["FOC"]
            if foc[call].get("Name"):
                f["Name"] = foc[call]["Name"]
        # 5. HSC
        if call in hsc and hsc[call].get("User2"):
            f["User2"] = hsc[call]["User2"]
        if marconi and call in marconi:
            f["User3"] = marconi[call]["User3"]
        # 6. name resolver (QRZ) fills any call still nameless
        if not f.get("Name") and call in names:
            f["Name"] = names[call]
        # 7. prefer the resolved Canadian section before considering QRZ
        if not f.get("Section") and ised_sections and call in ised_sections:
            f["Section"] = ised_sections[call]
        # 8. QRZ fills the remaining empty Grid and Section slots
        if geo and call in geo:
            for slot in ("Grid", "Section"):
                if not f.get(slot) and geo[call].get(slot):
                    f[slot] = geo[call][slot]
        out[call] = f
    return out


def census(calls, label):
    def has(fld):
        return sum(1 for v in calls.values() if v.get(fld))
    log(f"=== {label}: {len(calls)} calls ===")
    for fld in ("Name", "User1", "FOC", "User2", "User3", "Grid", "Section"):
        log(f"    {fld:6}: {has(fld)}")
    log(f"    bare (no name): {sum(1 for v in calls.values() if not v.get('Name'))}")


def main(argv=None):
    ap = argparse.ArgumentParser(description="Offline TRMASTER.DTA builder")
    ap.add_argument("--out", default="TRMASTER.DTA")
    ap.add_argument("--existing", help="existing TRMASTER.DTA to preserve names from")
    ap.add_argument("--master-dta", help="local supercheckpartial MASTER.DTA")
    ap.add_argument("--download-master", action="store_true",
                    help="download the latest MASTER.DTA")
    ap.add_argument("--scp-db", help="SCP.DB sqlite as the call universe (instead of MASTER.DTA)")
    ap.add_argument("--min-annual-rate", type=int, default=0,
                    help="when using --scp-db, drop calls below this activity rate")
    ap.add_argument("--cwops-csv", help="local CWops roster CSV")
    ap.add_argument("--cwops-url", help="CWops roster CSV export URL")
    ap.add_argument("--marconi-url", help="Marconi Club member list CSV URL")
    ap.add_argument("--foc-csv", help="FOC export CSV (CALL,NUM[,NAME])")
    ap.add_argument("--hsc-csv", help="HSC export CSV (CALL,NUM[,NAME])")
    ap.add_argument("--history-glob", action="append", default=[], metavar="PATTERN",
                    help="callsign-history file glob (repeatable; pattern order = "
                         "priority). Each pattern resolves to its single newest "
                         "match, e.g. \"seed/ICWC-MST-*.txt\".")
    ap.add_argument("--history-file", action="append", default=[], metavar="FILE",
                    help="explicit callsign-history file (repeatable; order = "
                         "priority; applied before --history-glob results).")
    ap.add_argument("--names-csv", help="name source CSV (CALL,NAME) from FCC/QRZ")
    ap.add_argument("--fallback-names-csv", metavar="CSV",
                    help="CALL,NAME from trmaster_names_hamdb.py; names only the "
                         "calls that --names-csv does not")
    ap.add_argument("--geo-csv", help="grid/section source CSV (CALL,GRID,SECTION) "
                    "from trmaster_names_qrz.py --geo-out")
    ap.add_argument("--ised-snapshot", help="local fcc_lookup.sqlite.gz from lookup_build.py")
    ap.add_argument("--prune-qrz-unverified", metavar="SCP.DB",
                    help="drop universe calls that SCP.DB marks NOT QRZ-verified "
                         "(removes lapsed/unverifiable calls; curated CWops/FOC/"
                         "HSC/existing calls are never pruned)")
    ap.add_argument("--workdir", default="_work")
    ap.add_argument("--force", action="store_true", help="re-download even if cached")
    args = ap.parse_args(argv)

    # 1. call universe
    if args.scp_db:
        log("call universe: SCP.DB")
        universe = load_calls_from_scpdb(args.scp_db, args.min_annual_rate)
    else:
        mpath = args.master_dta
        if args.download_master or not mpath:
            mpath = download(MASTER_DTA_URL, os.path.join(args.workdir, "MASTER.DTA"),
                             force=args.force)
        log("call universe: MASTER.DTA")
        universe = load_calls_from_dta(mpath)
    log(f"  universe calls: {len(universe)}")

    # Optional prune: keep only QRZ-verified universe calls (SCP.DB bit 4).
    # Calls absent from SCP.DB are kept (can't judge); curated calls are added
    # later by merge() regardless, so they are never pruned here.
    if args.prune_qrz_unverified:
        allc, ver = load_scpdb_verified(args.prune_qrz_unverified)
        before = len(universe)
        # Prune ONLY US/UK/CA calls that SCP.DB knows are not QRZ-verified.
        # DX calls are kept regardless (QRZ is not definitive outside those
        # regions); curated CWops/FOC/HSC/existing calls are added by merge()
        # afterward, so they are never pruned here.
        universe = {c for c in universe
                    if not (is_qrz_reliable_region(c) and c in allc and c not in ver)}
        log(f"  QRZ-verified prune (US/UK/CA only): {before} -> {len(universe)} "
            f"(dropped {before - len(universe)}; DX kept)")

    # 2. layers
    existing = load_existing(args.existing)
    log(f"  existing TRMASTER calls: {len(existing)}")

    cwops_path = args.cwops_csv
    if args.cwops_url and not cwops_path:
        cwops_path = download(args.cwops_url, os.path.join(args.workdir, "cwops.csv"),
                              force=args.force)
    cwops = parse_cwops_csv(cwops_path) if cwops_path else {}
    log(f"  CWops roster: {len(cwops)}")

    marconi = {}
    if args.marconi_url:
        marconi_path = download(args.marconi_url,
                                os.path.join(args.workdir, "marconi.csv"),
                                force=args.force)
        try:
            marconi = parse_marconi_csv(marconi_path)
        except ValueError as error:
            ap.exit(1, f"{ap.prog}: {error}\n")
    log(f"  Marconi Club roster: {len(marconi)}")

    # FOC/HSC: seed from existing TRMASTER, override with explicit exports if given
    foc = {c: {"FOC": v["FOC"], "Name": v.get("Name")}
           for c, v in existing.items() if v.get("FOC")}
    foc.update(parse_simple_csv(args.foc_csv, "FOC"))
    hsc = {c: {"User2": v["User2"]} for c, v in existing.items() if v.get("User2")}
    hsc.update(parse_simple_csv(args.hsc_csv, "User2"))
    log(f"  FOC entries: {len(foc)}   HSC entries: {len(hsc)}")

    # callsign-history name layer (curated on-air names; override seed/QRZ,
    # below CWops/FOC). Priority = explicit --history-file first, then each
    # --history-glob's newest match, in the order given.
    history_paths = list(args.history_file) + resolve_history_files(args.history_glob)
    history = load_history_names(history_paths)
    log(f"  history names: {len(history)}")

    names = load_names_csv(args.names_csv)
    log(f"  name-resolver names: {len(names)}")
    # Below QRZ: the club lists the full name (THOMAS), the others the name on the air (TOM).
    names = add_missing_names(names, {call: member["Name"] for call, member
                                      in marconi.items() if "Name" in member})
    fallback = load_names_csv(args.fallback_names_csv, "HamDB")
    names = add_missing_names(names, fallback)
    log(f"  HamDB names, for calls QRZ has no name for: {len(fallback)}")

    # 3. merge + write
    geo = load_geo_csv(args.geo_csv)
    log(f"  QRZ geo (grid/section) entries: {len(geo)}")
    try:
        ised_sections = load_ised_sections(args.ised_snapshot)
    except (OSError, EOFError, sqlite3.Error) as error:
        ap.exit(1, f"{ap.prog}: cannot read ISED snapshot {args.ised_snapshot}: {error}\n")
    if args.ised_snapshot:
        log(f"  ISED sections: {len(ised_sections)} from {args.ised_snapshot}")

    merged = merge(universe, existing, history, cwops, foc, hsc, names, geo, ised_sections,
                   marconi)
    census(merged, "merged")
    size = tc.write_dta(args.out, merged)
    log(f"\nwrote {args.out}: {size} bytes")

    # 4. validate output is readable + self-consistent
    back = tc.read_dta(args.out)
    ok = (len(back["calls"]) == len(merged)
          and back["end_offset"] == back["file_size"])
    log(f"validate: re-read {len(back['calls'])} calls, "
        f"end-offset {'OK' if back['end_offset']==back['file_size'] else 'MISMATCH'} "
        f"-> {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
