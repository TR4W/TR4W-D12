"""Run isolated, repeatable Windows GUI regression cases through sequential SSH."""

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import sys
import uuid
import zipfile

from stage_main_build import DEFAULT_EXE, GUEST_PYTHON, stage
from vm_run import remote, ps_quote
from fixture_data import snapshot_corpus_log
import full_disk_volume


CASES = {
   "seed": "bench-seed",
   "hints": "bench-prefs-hints",
   "focus": "bench-prefs-focus",
   "online": "bench-prefs-online",
   "loggers": "bench-prefs-loggers",
   "radio": "bench-prefs-radio",
   "search": "bench-search-regression",
   "switch": "bench-switch-regression",
   "locked": "bench-locked-regression",
   "import": "bench-import-regression",
   # Issue 499: File > Move Older Logs, and an export in the exports folder.
   "move-logs": "bench-move-logs",
   "messages": "bench-messages-regression",
   "release-ui": "bench-release-ui",
   # A taskbar button while New Contest is up, and only the main window's once
   # it shows (bench_taskbar.py; NY4I 2026-11-16).
   "taskbar": "bench-taskbar",
   # The Digital window fed by the stand-in fldigi on 127.0.0.1:17362
   # (bench_fldigi.py, tools/fake_fldigi; issue 460). Uses the seed's CW Open.
   "fldigi-rx": "bench-fldigi-rx",
   # Issue 464: what Enter and F1 send in an RTTY contest (bench_rtty.py), same stand-in.
   "rtty-ru": "bench-rtty-ru",
   "pause": "bench-pause",
   "header-presets": "bench-header-presets",
   "radio-keys": "bench-radio-keys",
   "restore": "bench-restore",
   "adif-big": "bench-adif-big",
   "contest-call": "bench-contest-call",
   "rtty-wrt": "bench-rtty-wrt",
   # The same with a real fldigi and sound files (bench_rtty_air.py).
   "rtty-air": "bench-rtty-air",
   # Issues 268 to 272 and 317: the Vermont QSO Party, in and out of state (bench_vermont.py).
   "vermont-in": "bench-vermont-in",
   "vermont-out": "bench-vermont-out",
   # Preferences > Station checks each field inline: red mark, the line under
   # the fields, focus held, no window, refused and good saves (be4dc5a6).
   "station-check": "bench-prefs-station-check",
   # Issue 278: the accessible names and Tab order of the Station fields.
   "station-names": "bench-prefs-station-names",
   # Issue 361: New Contest for ALL JA asks MY PREFECTURE and MY POWER CLASS
   # and refuses what its patterns refuse; Edit QSO shows both; the Cabrillo
   # sent columns (bench_allja.py). Starts with no contest log.
   "allja": "bench-allja",
   # NY4I 2026-12-10: New Contest OK with the club box left unticked
   # (bench_mcd_ok.py); Marconi Club, PRO CW Contest as the control.
   "mcdok-a": "bench-mcdok-a",
   "mcdok-b": "bench-mcdok-b",
   "mcdok-c": "bench-mcdok-c",
   "mcdok-d": "bench-mcdok-d",
   "mcdok-pcc-a": "bench-mcdok-pcc-a",
   "mcdok-pcc-c": "bench-mcdok-pcc-c",
   # Issue #451: what Enter does between the call and exchange fields
   # (bench_enter.py). OBSERVATION ONLY, on a clone of the IARU HF corpus log.
   "enter-cq": "bench-enter-cq",
   "enter-sp": "bench-enter-sp",
   "enter-autosend": "bench-enter-autosend",
   "enter-commands": "bench-enter-commands",
   "enter-dupe": "bench-enter-dupe",
   "enter-phone": "bench-enter-phone",
   "enter-leave": "bench-enter-leave",
   "enter-single": "bench-enter-single",
   # The serial-number contest is the seed's CW Open log, not the IARU clone.
   "enter-serial": "bench-enter-serial",
   "enter-recheck": "bench-enter-recheck",
   # Escape in the same state machine (NY4I 2026-12-10).
   "enter-escape-cq": "bench-enter-escape-cq",
   "enter-escape-sp": "bench-enter-escape-sp",
   "enter-escape-autosend": "bench-enter-escape-autosend",
   # REAL KEYING, CW by CAT, on the K4 that --k4-settings names: the simulated one
   # (fixtures/tr4w-k4sim.json), or a live one (k4_fixture.py) in TX TEST, which
   # bench_enter.K4Gate checks. Opt-in.
   "enter-k4-cq": "bench-enter-k4-cq",
   "enter-k4-sp": "bench-enter-k4-sp",
   "enter-k4-escape": "bench-enter-k4-escape",
   "enter-k4-autosend": "bench-enter-k4-autosend",
   "enter-k4-txon": "bench-enter-k4-txon",
   # NY4I 2026-12-10: no call-history prefill for the first call (MCD).
   "mcd-prefill": "bench-mcd-prefill",
   # Backup multiplier slide captures (bench_backup_mult_slides.py); a capture
   # job with a 127.0.0.1 mock cluster, opt-in, not a regression case.
   "backup-mult-slides": "bench-backup-mult-slides",
   # ARRL 10-Meter Contest, created by New Contest (bench_arrl10.py).
   "arrl10-a": "bench-arrl10-a",
   "arrl10-b": "bench-arrl10-b",
   "arrl10-c": "bench-arrl10-c",
   "arrl10-d": "bench-arrl10-d",
   # The same contest on a SIMULATED K4 at 127.0.0.1 (k4_sim.py): the KY frames sent.
   "arrl10-k4cq": "bench-arrl10-k4cq",
   "arrl10-k4sp": "bench-arrl10-k4sp",
   "arrl10-k4b": "bench-arrl10-k4b",
   "arrl10-k4c": "bench-arrl10-k4c",
   # Edit QSO's our-station group observed by geometry on the seed's CW Open
   # log (qso_entry.my_station_fields; Year sent empty and disabled there).
   "edit-qso": "bench-yearsent-check-cwopen",
   # Issue 475: the reused Edit QSO form shows an EMPTY Number Rcvd for a QSO
   # with none after one with a number, and a save keeps it none (ARRL 10,
   # bench_editqso475.py). Starts with no contest log.
   "edit-qso-475": "bench-editqso475",
   # Issue 580: a contact corrected in the Exchange Received box of Edit QSO, and
   # both whole exports after it (Field Day and POTA, bench_editqso571.py).
   "edit-qso-571": "bench-editqso571",
   # Issue 571: the State/Prov box of Edit QSO on POTA contacts, the same driver.
   "edit-qso-571-state": "bench-editqso571-state",
   # Issue 35: the RSGB RoLo, entered and exported (bench_rolo.py).
   "rolo": "bench-rolo",
   # Issue 42: the HamScore window in German and Spanish (bench_hamscore_window.py).
   "hamscore-window": "bench-hamscore-window",
   # Issues 287 and 320: MY BRANCH NUMBER (bench_branch_number.py). -old needs two old
   # logs in C:\\TR4W-Test\\readiness, so it is opt-in.
   "branch-number": "bench-branch-number",
   "branch-old": "bench-branch-old",
   # Issue 568: F1 held in every settings window keys nothing (bench_help_f1.py).
   "help-f1": "bench-help-f1",
   # Issue 474: exchanges typed as the sponsor states them, from a data file
   # (bench_exchange_entry.py, fixtures/exchange-entry.json).
   "exchange-entry": "bench-exchange-entry",
   # Issue 398: a POTA activator's park list in New Contest (bench_parks398.py).
   # Needs C:\\TR4W-Test\\readiness\\pota_parks.csv on the guest, so opt-in.
   "parks-list": "bench-parks-list",
   "parks-create": "bench-parks-create",
   # Issue 400: a park in several states asks the state; the Park column.
   "parks-state": "bench-parks-state",
   "parks-nolist": "bench-parks-nolist",
   "parks-prefill": "bench-parks-prefill",
   # Issue 311: the log, exports, settings and backup on a 96 MB virtual disk
   # filled to the last byte (bench_full_disk.py, full_disk_volume.py). Makes
   # and removes that disk with diskpart on the guest, so opt-in.
   "full-disk": "bench-full-disk",
   # Issue 542: a multi-op catch-up with that disk full (bench_catchup_disk.py). Copies
   # tr4w/tr4wserver/tr4wserver.exe, as it was last built, to the guest.
   "catchup-disk": "bench-catchup-disk",
   # Issue 542 too, on the same disk and server (bench_multi_op.py): synchronize on
   # connect, the Synchronize window, and two TR4Ws at once.
   "multiop-auto": "bench-multiop-auto",
   "multiop-window": "bench-multiop-window",
   "multiop-two": "bench-multiop-two",
   # Issue 340: needs linux_peer.py serving on another machine, and port 1261 carried to it.
   "multiop-peer": "bench-multiop-peer",
   # New Contest's in-state county list (bench_county.py, a searchable
   # drop-down since issue 519), and a log worked from a picked county.
   "county": "bench-county-check",
   "county-texas": "bench-county-texas",
   "county-ky": "bench-countyhost-ky",
   # What Save, Cancel and a refused value do in Preferences (bench_prefs_save.py;
   # issues 529, 532, 533, 530, 487, 528). Loopback sockets only.
   "save-apply": "bench-save-apply",
   "save-refused": "bench-save-refused",
   "save-country": "bench-save-country",
   "save-zones-cwopen": "bench-save-zones-cwopen",
   "save-zones-cqww": "bench-save-zones-cqww",
   "save-listeners": "bench-save-listeners",
   "save-star": "bench-save-star",
   "save-qtc": "bench-save-qtc",
   "save-alert": "bench-save-alert",
   # Issue 550: the WinKeyer editor's rows, from Preferences and in the wizard
   # (bench_keyer_editor.py). Nothing is saved, no port is opened.
   "keyer-editor": "bench-keyer-editor",
   # Issue 560: a WinKeyer with no sidetone chosen.
   "keyer-sidetone": "bench-keyer-sidetone",
   # Issue 565: a WinKeyer whose port is not there.
   "keyer-absent": "bench-keyer-absent",
   # A WinKeyer that is tools/winkey_peer: opened, lost and back (bench_keyer_peer.py).
   "keyer-peer": "bench-keyer-peer",
   # Issue 557: the default exchange of the QSO parties (bench_party_exchange.py).
   "party-exchange": "bench-party-exchange",
   # Issue 562: ADIF in and out through the File menu (bench_adif_dx.py).
   "adif-florida": "bench-adif-florida", "adif-rttyru": "bench-adif-rttyru",
   # The start-up check for a newer CTY.DAT, against country-files.com.
   "cty-newer": "bench-cty-newer",
   # Issue 512: whose the parks are (bench_park_owner.py). Needs the park list.
   "park-owner": "bench-park-owner",
   # Issue 500 on the band map (bench_park_checks.py), mock cluster on 127.0.0.1.
   "park-spot-map": "bench-parkcheck-map",
   # Issue 535: the open ARRL 160 log keeps its exchange (bench_open_log.py).
   "open-log-160": "bench-openlog160",
   # Issues 553 and 554: a new Field Day log warns of nothing, and a second start knows its keys.
   "field-day": "bench-fieldday",
   # Issue 558: contacts in search and pounce in two QSO parties (bench_open_log.py).
   "sp-enter-texas": "bench-sp-enter-texas",
   "sp-enter-arizona": "bench-sp-enter-arizona",
   # Issue 481: what a DX station sends in a QSO party (bench_dx_party.py).
   "dx-party-dx": "bench-dxparty-dx",
   "dx-party-dx-florida": "bench-dxparty-dx-florida",
   # Issue 555: the other parties that crashed for a DX station.
   "dx-party-dx-arizona": "bench-dxparty-dx-arizona",
   "dx-party-dx-salmon": "bench-dxparty-dx-salmon",
   "dx-party-dx-newengland": "bench-dxparty-dx-newengland",
   "dx-party-texas": "bench-dxparty-texas",
   "dx-party-california": "bench-dxparty-california",
   "dx-party-virginia": "bench-dxparty-virginia",
   # Issue 391 (bench_initial_exchange.py). Needs the TRMASTER.DTA the program ships.
   "initial-exchange": "bench-initial-exchange",
   # Issue 524: Parks of this log (bench_log_parks.py). Needs the park list of parks-*.
   "log-parks": "bench-log-parks",
   # Issue 528: a band map color at Save (bench_bandmap_color.py), mock cluster on 127.0.0.1.
   "save-bandmap": "bench-save-bandmap",
   # Issue 509: a refused Sweepstakes exchange says why (bench_ss_refused.py).
   "ss-refused": "bench-ss-refused",
   # Issues 502, 503, 512, 516 and 500, what parks-* do not assert
   # (bench_park_checks.py). -setup and -values need the park list of parks-*.
   "park-setup": "bench-parkcheck-setup",
   "park-values": "bench-parkcheck-values",
   "park-spot": "bench-parkcheck-spot",
   # Special calls (bench_specialcalls.py), on the seed's CW Open log with a
   # mock cluster on 127.0.0.1. -dark changes the guest's window colours for
   # the run and puts them back, so both are opt-in.
   "special-light": "bench-special-light",
   "special-dark": "bench-special-dark",
   # Text left in the editor's boxes when Preferences closes and opens again.
   "special-leftover": "bench-special-leftover",
   # An open Preferences follows a right-click add or remove.
   "special-follow": "bench-special-follow",
   # The invalid-input sweep of the other Preferences pages, by tag range: a
   # REPORT (sweep_report.py makes the table), passing unless it crashes.
   "sweep-a": "bench-prefs-invalid-sweep-a",
   "sweep-b": "bench-prefs-invalid-sweep-b",
   "sweep-c": "bench-prefs-invalid-sweep-c",
   "wizard-no": "bench-wizard-offer-no",
   "wizard-station": "bench-wizard-station",
   "wizard-empty": "bench-wizard-station-empty",
   "wizard-hardware": "bench-wizard-hardware",
   "wizard-tools": "bench-wizard-tools",
   "wizard-done-serial": "bench-wizard-done-serial",
   "wizard-done-network": "bench-wizard-done-network",
   # Issue 334: the external logger (hosted editor), rotator and WSJT-X pages,
   # each page captured for the guide.
   "wizard-extras": "bench-wizard-extras",
   # Issue 334: a QRZ key typed into the hosted logger editor reaches the OS
   # credential store, never tr4w.json. WRITES A CREDENTIAL on the guest;
   # select it explicitly.
   "wizard-extras-secret": "bench-wizard-extras-secret",
   # Reaches country-files.com over HTTPS from the guest; select it explicitly.
   "wizard-download": "bench-wizard-cty-download",
   # Reaches api.hamdb.org over HTTPS (the callsign only); select it explicitly.
   "wizard-callbook": "bench-wizard-callbook",
   # OPENS THE GUEST'S LIVE WINKEYER on COM3 (no CW is sent); select it explicitly.
   "wizard-keyer": "bench-wizard-tools-keyer",
   # --wizard on a station that already has a callsign, and -h listing it.
   "wizard-switch": "bench-wizard-switch",
   # Issue 322: distinctive settings survive --wizard + Create; a start with no
   # --lang then loads them (the stored language in force).
   "wizard-preserve": "bench-wizard-preserve",
   # Issue 322: a settings file with no callsign: the offer, Yes, Create; the
   # language and CW speed it held survive.
   "wizard-partial": "bench-wizard-partial",
   # A stored station in a folder with no dom: the startup install warning
   # naming dom\ alone, then a dom-using contest's "could not find" message.
   "install-dom": "bench-install-dom",
}

# Cases that start as a BRAND-NEW INSTALL: no settings file and no contest log
# (prepare_fixture --fresh-install), with what an installed copy has in its
# folder: CTY.DAT, dom, TRMASTER.DTA and TRCLUSTER.DAT.
FRESH_INSTALL_CASES = {"wizard-no", "wizard-station", "wizard-empty", "wizard-hardware", "wizard-download",
   "wizard-callbook", "wizard-done-serial", "wizard-done-network", "wizard-extras", "wizard-extras-secret"}
# ...and of those, the ones whose working folder holds no data files at all.
EMPTY_FOLDER_CASES = {"wizard-empty", "wizard-download"}
# Ordinary (settings-template) cases that get the full installed data set too.
INSTALL_DATA_CASES = {"wizard-switch", "wizard-preserve", "wizard-partial", "install-dom", "release-ui", "initial-exchange"}
# Cases with no contest log: a contest on the command line skips the startup
# offer and install check, so these start with no argument.
NO_DATABASE_CASES = {"wizard-switch", "wizard-preserve", "wizard-partial", "release-ui", "allja",
   "mcdok-a", "mcdok-b", "mcdok-c", "mcdok-d", "mcdok-pcc-a", "mcdok-pcc-c", "mcd-prefill",
   "arrl10-a", "arrl10-b", "arrl10-c", "arrl10-d", "backup-mult-slides", "edit-qso-475", "edit-qso-571", "edit-qso-571-state", "exchange-entry",
   "rolo", "branch-number", "branch-old",
   "parks-list", "parks-create", "parks-state", "parks-nolist", "parks-prefill",
   "county", "county-texas", "county-ky",
   "save-zones-cwopen", "save-zones-cqww", "save-qtc", "ss-refused",
   "park-setup", "park-values", "park-spot",
   "open-log-160", "field-day", "sp-enter-texas", "sp-enter-arizona", "dx-party-dx", "dx-party-dx-florida",
   "dx-party-dx-arizona", "dx-party-dx-salmon", "dx-party-dx-newengland", "dx-party-texas", "dx-party-california", "dx-party-virginia",
   "initial-exchange", "log-parks", "party-exchange", "park-owner", "park-spot-map",
   "adif-florida", "adif-rttyru", "cty-newer",
   "rtty-ru", "rtty-wrt", "rtty-air", "vermont-in", "vermont-out", "pause", "contest-call", "header-presets", "radio-keys", "restore", "adif-big"}
# Another settings template of tools/gui_test/fixtures: a K4 at 127.0.0.1 that
# nobody answers for, so its name is drawn in ALERT COLOR.
SETTINGS_TEMPLATES = {"save-alert": "tr4w-k4sim.json"}
# No contest log, settings from --k4-settings (a K4 at 127.0.0.1, the simulator).
SIM_K4_CASES = {"arrl10-k4cq", "arrl10-k4sp", "arrl10-k4b", "arrl10-k4c"}
# Installed parts deliberately left out, so the startup install check
# (uProgramMain.WarnIfInstallIncomplete) meets each branch of its rule: a lone
# missing CTY.DAT and a lone missing TRMASTER.DTA must NOT warn, dom alone must.
OMIT_PARTS = {"wizard-no": ["CTY.DAT"], "wizard-callbook": ["TRMASTER.DTA"], "install-dom": ["dom"]}
SCP_MASTER = "TRMASTER.DTA"
# A contest that loads a domestic (dom\) file, from the golden corpus, copied
# with SQLite's backup API (the corpus log has -wal/-shm siblings a plain copy
# would miss). The corpus file itself is only read.
DOM_CONTEST_LOG = Path(__file__).resolve().parents[2] / "tr4w/test/corpus/michigan_qp_2026_ny4i/log.db"
DOM_CONTEST_DB = "MIQP-dom.db"
# Issue #451's Enter map: an ITU-zone contest with CW and phone, whose exchange
# prefill comes from CTY.DAT alone. Same backup-API snapshot as above.
ENTER_CONTEST_LOG = Path(__file__).resolve().parents[2] / "tr4w/test/corpus/iaru_hf_2026_ny4i/log.db"
ENTER_CONTEST_DB = "IARU-enter.db"
# The live K4 groups' settings template (k4_fixture.py), staged under this name.
K4_SETTINGS = "tr4w-k4.json"
# Cases with the real tr4wserver on the guest and the log on the small virtual disk.
SERVER_CASES = {"catchup-disk", "multiop-auto", "multiop-window", "multiop-two", "multiop-peer"}
# Cases that leave the guest for the internet or open real hardware: never part
# of the default run.
OPT_IN_CASES = {"wizard-download", "wizard-callbook", "wizard-keyer", "wizard-extras-secret",
   "enter-k4-cq", "enter-k4-sp", "enter-k4-escape", "enter-k4-autosend", "enter-k4-txon",
   "backup-mult-slides", "full-disk", *SERVER_CASES,
   "parks-list", "parks-create", "parks-state", "parks-nolist", "parks-prefill", "special-light", "special-dark", "special-leftover",
   "special-follow", "station-names", "county", "county-texas", "county-ky",
   # They need the guest's park list, as parks-* do.
   "park-setup", "park-values",
   "log-parks", "park-owner",
   "branch-old",
   # It asks a web site.
   "cty-newer",
   # It needs fldigi and rttywav.exe in the guest's tools folder.
   "rtty-air"}
# The public cluster list the DX cluster pickers read. On Windows it is found
# in the WORKING folder (DataFilePath), the shipped tier CTY.DAT and dom come
# from, so it is staged into each run folder with them (prepare_fixture).
CLUSTER_LIST = "TRCLUSTER.DAT"


def run_python(args, script, arguments):
   command = "& " + " ".join(ps_quote(str(value)) for value in (args.python, script, *arguments))
   return remote(args.host, "$ErrorActionPreference='Stop'; " + command +
      "; if($LASTEXITCODE -ne 0){throw 'Remote Python command failed'}")


def install(args, metadata, output):
   root = metadata["vm_root"]
   executable = root + r"\app\tr4w_fpc.exe"
   info = json.loads(remote(args.host, "$p=" + ps_quote(executable) +
      "; if(Test-Path -LiteralPath $p){@{exists=$true;sha=(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash} | ConvertTo-Json -Compress}"
      "else{@{exists=$false} | ConvertTo-Json -Compress}"))
   if info["exists"] and info["sha"].lower() != metadata["sha256"]:
      raise RuntimeError("Existing VM snapshot hash differs; refusing to overwrite it")
   if not info["exists"]:
      incoming = "C:/TR4W-Test/incoming-" + metadata["sha256"][:12] + ".zip"
      subprocess.run(["scp", "-o", "ConnectTimeout=60", metadata["archive"], args.host + ":" + incoming], check=True)
      remote(args.host, "$ErrorActionPreference='Stop'; New-Item -ItemType Directory " + ps_quote(root) +
         " | Out-Null; Expand-Archive " + ps_quote(incoming) + " " + ps_quote(root) +
         "; icacls " + ps_quote(root) + " /grant 'gui-test:(OI)(CI)M' /T | Out-Null")
   data_root = args.data_root or args.exe.resolve().parents[2] / "tr4w/target"
   if not (data_root / "CTY.DAT").is_file() or not (data_root / "dom").is_dir():
      raise RuntimeError("--data-root must contain CTY.DAT and dom")
   cluster_list = next((path for path in data_root.iterdir() if path.name.lower() == CLUSTER_LIST.lower()), None)
   if cluster_list is None:
      raise RuntimeError("--data-root lacks " + CLUSTER_LIST)
   master = next((path for path in data_root.iterdir() if path.name.lower() == SCP_MASTER.lower()), None)
   if master is None:
      raise RuntimeError("--data-root lacks " + SCP_MASTER)
   dom_contest_db = snapshot_corpus_log(DOM_CONTEST_LOG, output / DOM_CONTEST_DB)
   enter_contest_db = snapshot_corpus_log(ENTER_CONTEST_LOG, output / ENTER_CONTEST_DB)
   archive = output / "fixtures.zip"
   with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=1) as bundle:
      fixture_source = Path(__file__).parent / "fixtures"
      for path in fixture_source.rglob("*"):
         if path.is_file():
            bundle.write(path, path.relative_to(fixture_source))
      bundle.write(data_root / "CTY.DAT", "CTY.DAT")
      bundle.write(cluster_list, CLUSTER_LIST)
      bundle.write(master, SCP_MASTER)
      bundle.write(dom_contest_db, DOM_CONTEST_DB)
      bundle.write(enter_contest_db, ENTER_CONTEST_DB)
      if args.k4_settings:
         bundle.write(args.k4_settings, K4_SETTINGS)
      for path in (data_root / "dom").rglob("*"):
         if path.is_file():
            bundle.write(path, path.relative_to(data_root))
   incoming = "C:/TR4W-Test/fixtures-" + output.name + ".zip"
   subprocess.run(["scp", "-o", "ConnectTimeout=60", str(archive), args.host + ":" + incoming], check=True)
   fixture_root = root + "\\fixtures\\" + output.name
   remote(args.host, "$ErrorActionPreference='Stop'; New-Item -ItemType Directory " + ps_quote(fixture_root) +
      " | Out-Null; Expand-Archive " + ps_quote(incoming) + " " + ps_quote(fixture_root) +
      "; icacls " + ps_quote(fixture_root) + " /grant 'gui-test:(OI)(CI)M' /T | Out-Null")
   subprocess.run(["scp", "-o", "ConnectTimeout=60", str(Path(__file__).parent / "prepare_fixture.py"),
      args.host + ":C:/TR4W-Test/readiness/"], check=True)
   return fixture_root


def prepare(args, root, fixture_root, run_name, database=None, fresh_install=False, no_data=False,
      install_data=False, omit=(), settings_name="tr4w.json"):
   arguments = ["--root", root, "--run", run_name, "--assets-template", fixture_root]
   if fresh_install:
      arguments += ["--fresh-install"]
      if no_data:
         arguments += ["--no-data"]
   else:
      arguments += ["--settings-template", fixture_root + "\\" + settings_name]
      if install_data:
         arguments += ["--install-data"]
   for part in omit:
      arguments += ["--omit", part]
   if database:
      arguments += ["--database-template", database]
   run_python(args, r"C:\TR4W-Test\readiness\prepare_fixture.py", arguments)


def stage_server(args, folder):
   """tr4wserver and the netprobe client, for a case that runs both on the guest."""
   repository = Path(__file__).resolve().parents[2]
   parts = [repository / part for part in ("tr4w/tr4wserver/tr4wserver.exe", "tr4w/redist/x86_64-win64/sqlite3.dll",
      "tools/netprobe/netprobe.py", "tr4w/test/wire/columns.json")]
   remote(args.host, "New-Item -ItemType Directory " + ps_quote(folder) + " | Out-Null")
   subprocess.run(["scp", "-o", "ConnectTimeout=60", *map(str, parts),
      args.host + ":" + folder.replace("\\", "/") + "/"], check=True, timeout=120)


def crash_in(folder):
   """The first crash line of the run's tr4w.log; a timed-out run has none."""
   log = folder / "tr4w.log"
   text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
   line = next((line for line in text.splitlines() if "[CRASH]" in line and "unhandled" in line), None)
   return "TR4W crashed: " + line[line.index("[CRASH]"):] if line else "The run timed out; no crash in tr4w.log"


def run_case(args, root, run_name, case, output):
   phase = CASES[case]
   directory = output / case
   command = [sys.executable, str(Path(__file__).parent / "vm_run.py"), phase,
      "--host", args.host, "--python", args.python, "--root", root, "--run", run_name,
      "--output", str(directory)]
   directory.mkdir(parents=True, exist_ok=True)
   with (directory / "runner.log").open("w", encoding="utf-8") as stream:
      process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT)
   path = directory / phase / "result.json"
   if not path.is_file():
      # The runner stops the script as soon as tr4w.log has a crash in it.
      if '"crash_detected": true' in (directory / "runner.log").read_text(encoding="utf-8"):
         return {"case": case, "status": "FAIL", "exit_code": process.returncode, "failures": [crash_in(directory / phase)]}
      return {"case": case, "status": "ERROR", "reason": "No result from worker", "exit_code": process.returncode}
   result = json.loads(path.read_text(encoding="utf-8"))
   if result.get("run") != run_name:
      return {"case": case, "status": "ERROR", "reason": "Result belongs to a different fixture"}
   if result.get("status") == "INSPECTED":
      return {"case": case, "status": "ERROR", "reason": "Inspection is not regression acceptance"}
   if result.get("incomplete"):
      # Part of the case could not run here (e.g. no serial port on the guest):
      # no reliable verdict, so ERROR (exit 2), never PASS.
      return {"case": case, "status": "ERROR", "exit_code": process.returncode, "result": str(path),
         "reason": "INCOMPLETE: " + "; ".join(result["incomplete"]),
         "failures": result.get("failures", []), "note": result.get("note")}
   passed = process.returncode == 0 and result.get("passed") is True
   error = result.get("error")
   status = "PASS" if passed else ("ERROR" if error and "AssertionError:" not in error else "FAIL")
   return {"case": case, "status": status, "exit_code": process.returncode,
      "result": str(path), "error": result.get("error"), "failures": result.get("failures", []),
      "note": result.get("note")}


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("--exe", type=Path, default=DEFAULT_EXE)
   parser.add_argument("--data-root", type=Path)
   parser.add_argument("--host", default="tr4w-gui-test")
   parser.add_argument("--python", default=GUEST_PYTHON, help="guest Python (64-bit; must match the app)")
   parser.add_argument("--output", type=Path, default=Path("build-out/gui-regression"))
   parser.add_argument("--case", action="append", choices=CASES)
   parser.add_argument("--list", action="store_true")
   parser.add_argument("--k4-settings", type=Path, help="settings template for the enter-k4-* cases (k4_fixture.py)")
   args = parser.parse_args()
   if args.list:
      print("\n".join(CASES))
      return 0
   identifier = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S") + "-" + uuid.uuid4().hex[:6]
   output = (args.output / identifier).resolve()
   output.mkdir(parents=True)
   selected = list(dict.fromkeys(args.case or [case for case in CASES if case not in OPT_IN_CASES]))
   summary = {"suite": identifier, "requested_cases": selected, "cases": [], "status": "RUNNING"}

   def save():
      (output / "summary.json").write_text(json.dumps(summary, indent=3), encoding="utf-8")

   save()
   try:
      metadata = stage(args.exe, output / "build")
      summary["build"] = metadata
      fixture_root = install(args, metadata, output)
      root = metadata["vm_root"]
      seed_run = "suite-" + identifier + "-seed"
      prepare(args, root, fixture_root, seed_run)
      result = run_case(args, root, seed_run, "seed", output)
      summary["cases"].append(result)
      save()
      print("seed: " + result["status"], flush=True)
      if result["status"] != "PASS":
         raise RuntimeError("Seed fixture did not pass; dependent cases cannot run")
      databases = json.loads(remote(args.host, "$files=@((Get-ChildItem -LiteralPath " +
         ps_quote(root + "\\runs\\" + seed_run) + " -Filter '*.db' -Recurse -Depth 1).FullName); ConvertTo-Json -InputObject $files -Compress"))
      if not isinstance(databases, list) or len(databases) != 1:
         raise RuntimeError("Seed did not produce exactly one database")
      for case in selected:
         if case == "seed":
            continue
         run_name = "suite-" + identifier + "-" + case
         try:
            omit = OMIT_PARTS.get(case, ())
            if case in FRESH_INSTALL_CASES:
               prepare(args, root, fixture_root, run_name, fresh_install=True,
                  no_data=case in EMPTY_FOLDER_CASES, omit=omit)
            elif case in SIM_K4_CASES:
               # The simulated K4 on 127.0.0.1 (bench_arrl10.check_sim_settings refuses anything else).
               if not args.k4_settings:
                  raise RuntimeError(case + " needs --k4-settings pointing at a 127.0.0.1 K4")
               prepare(args, root, fixture_root, run_name, settings_name=K4_SETTINGS)
            elif case in NO_DATABASE_CASES:
               prepare(args, root, fixture_root, run_name, install_data=case in INSTALL_DATA_CASES, omit=omit)
            elif case == "install-dom":
               # The dom-using contest log instead of the seed's CW Open.
               prepare(args, root, fixture_root, run_name, fixture_root + "\\" + DOM_CONTEST_DB,
                  install_data=case in INSTALL_DATA_CASES, omit=omit)
            elif case.startswith("enter-k4-"):
               if not args.k4_settings:
                  raise RuntimeError(case + " needs --k4-settings (k4_fixture.py)")
               prepare(args, root, fixture_root, run_name, fixture_root + "\\" + ENTER_CONTEST_DB,
                  settings_name=K4_SETTINGS)
            elif case.startswith("enter-") and case != "enter-serial":
               prepare(args, root, fixture_root, run_name, fixture_root + "\\" + ENTER_CONTEST_DB)
            else:
               prepare(args, root, fixture_root, run_name, databases[0],
                  settings_name=SETTINGS_TEMPLATES.get(case, "tr4w.json"))
            if case in SERVER_CASES:
               stage_server(args, root + "\\runs\\" + run_name + "\\server")
            if case == "full-disk" or case in SERVER_CASES:
               try:
                  print(full_disk_volume.attach(args.host), flush=True)
                  result = run_case(args, root, run_name, case, output)
               finally:
                  print("test volume: " + full_disk_volume.detach(args.host), flush=True)
            else:
               result = run_case(args, root, run_name, case, output)
         except Exception as error:
            result = {"case": case, "status": "ERROR", "reason": str(error)}
         summary["cases"].append(result)
         save()
         print(case + ": " + result["status"], flush=True)
      summary["status"] = "ERROR" if any(x["status"] == "ERROR" for x in summary["cases"]) else (
         "FAIL" if any(x["status"] == "FAIL" for x in summary["cases"]) else "PASS")
   except Exception as error:
      summary["status"] = "ERROR"
      summary["error"] = str(error)
   save()
   print(str(output / "summary.json"), flush=True)
   return {"PASS": 0, "FAIL": 1, "ERROR": 2}[summary["status"]]


if __name__ == "__main__":
   raise SystemExit(main())
