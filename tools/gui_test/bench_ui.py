"""Black-box Windows checks selected from BENCH_QUEUE; never touch station hardware."""

import json
from pathlib import Path

from pywinauto import Application
from pywinauto.controls.win32_controls import ListBoxWrapper

from evidence import StepLog, preserve_build
from session import capture, close_normally, describe_windows, launch
from qso_entry import log_without_cw
from contest_forms import choose_contest, set_field, dismiss_grid_prompt
from contest_logs import logs_in


def run(root, run_name, phase):
   root = Path(root)
   output = root / "artifacts" / phase
   output.mkdir(parents=True, exist_ok=True)
   journal = StepLog(output / "steps.jsonl")
   metadata = preserve_build(root / "app" / "tr4w_fpc.exe", root / "evidence")
   (output / "build-evidence.json").write_text(json.dumps(metadata, indent=3), encoding="utf-8")
   if phase == "bench-locked-regression":
      from bench_locked import run as check_locked
      return check_locked(root, run_name, output, journal)
   if phase.startswith("bench-upgrade-"):
      # Option (c) upgrade captures (2026-12-09): C:\TR4W laid out by the host,
      # NOT an installer upgrade; launches C:\TR4W\tr4w.exe itself.
      from bench_upgrade_slides import run as capture_upgrade
      return capture_upgrade(root, run_name, output, journal, phase)
   if phase == "bench-editqso475":
      # Creates its own ARRL 10 log (bench_editqso475.py; issue 475).
      from bench_editqso475 import run as run_editqso475
      return run_editqso475(root, run_name, output, journal, phase)
   if phase == "bench-rolo":
      # Creates its own RoLo logs (bench_rolo.py; issue 35).
      from bench_rolo import run as run_rolo
      return run_rolo(root, run_name, output, journal, phase)
   if phase == "bench-hamscore-window":
      from bench_hamscore_window import run as run_hamscore_window
      return run_hamscore_window(root, run_name, output, journal, phase)
   if phase in ("bench-branch-number", "bench-branch-old"):
      # Creates its own logs (bench_branch_number.py; issues 287 and 320).
      from bench_branch_number import run as run_branch_number
      return run_branch_number(root, run_name, output, journal, phase)
   if phase in ("bench-editqso571", "bench-editqso571-state"):
      # Creates its own Field Day and POTA logs (bench_editqso571.py; issue 580).
      from bench_editqso571 import run as run_editqso571
      return run_editqso571(root, run_name, output, journal, phase)
   if phase == "bench-help-f1":
      # F1 in the settings windows, with the WinKeyer emulator (bench_help_f1.py; issue 568).
      from bench_help_f1 import run as run_help_f1
      return run_help_f1(root, run_name, output, journal, phase)
   if phase == "bench-exchange-entry":
      # Creates a log for each contest of its data file (bench_exchange_entry.py; issue 474).
      from bench_exchange_entry import run as run_exchange_entry
      return run_exchange_entry(root, run_name, output, journal, phase)
   if phase.startswith("bench-parks-"):
      # Issue 398, the park list; launches itself (bench_parks398.py).
      from bench_parks398 import run as run_parks
      return run_parks(root, run_name, output, journal, phase)
   if phase in ("bench-openlog160", "bench-fieldday", "bench-sp-enter-texas", "bench-sp-enter-arizona"):
      # Creates its own log (bench_open_log.py; issues 535, 553, 554).
      from bench_open_log import run as run_open_log
      return run_open_log(root, run_name, output, journal, phase)
   if phase == "bench-contest-call":
      from bench_contest_call import run as run_contest_call
      return run_contest_call(root, run_name, output, journal, phase)
   if phase == "bench-header-presets":
      from bench_header_presets import run as run_header_presets
      return run_header_presets(root, run_name, output, journal, phase)
   if phase == "bench-adif-big":
      from bench_adif_big import run as run_adif_big
      return run_adif_big(root, run_name, output, journal, phase)
   if phase == "bench-restore":
      from bench_restore import run as run_restore
      return run_restore(root, run_name, output, journal, phase)
   if phase == "bench-radio-keys":
      from bench_radio_keys import run as run_radio_keys
      return run_radio_keys(root, run_name, output, journal, phase)
   if phase == "bench-pause":
      from bench_pause import run as run_pause
      return run_pause(root, run_name, output, journal, phase)
   if phase == "bench-rtty-air":
      from bench_rtty_air import run as run_rtty_air
      return run_rtty_air(root, run_name, output, journal, phase)
   if phase.startswith("bench-rtty-"):
      from bench_rtty import run as run_rtty
      return run_rtty(root, run_name, output, journal, phase)
   if phase.startswith("bench-vermont-"):
      from bench_vermont import run as run_vermont
      return run_vermont(root, run_name, output, journal, phase)
   if phase.startswith("bench-dxparty-"):
      # Creates its own QSO party log (bench_dx_party.py; issue 481).
      from bench_dx_party import run as run_dx_party
      return run_dx_party(root, run_name, output, journal, phase)
   if phase == "bench-initial-exchange":
      # Creates its own QSO party log (bench_initial_exchange.py; issue 391).
      from bench_initial_exchange import run as run_initial_exchange
      return run_initial_exchange(root, run_name, output, journal, phase)
   if phase == "bench-log-parks":
      # Creates its own POTA log (bench_log_parks.py; issue 524).
      from bench_log_parks import run as run_log_parks
      return run_log_parks(root, run_name, output, journal, phase)
   if phase == "bench-save-bandmap":
      # With a 127.0.0.1 mock cluster (bench_bandmap_color.py; issue 528).
      from bench_bandmap_color import run as run_bandmap_color
      return run_bandmap_color(root, run_name, output, journal, phase)
   if phase.startswith("bench-save-"):
      # Save, Cancel and refused values in Preferences; launches itself (bench_prefs_save.py).
      from bench_prefs_save import run as run_save
      return run_save(root, run_name, output, journal, phase)
   if phase == "bench-party-exchange":
      # Creates eight QSO party logs, one after the other (bench_party_exchange.py; issue 557).
      from bench_party_exchange import run as run_party_exchange
      return run_party_exchange(root, run_name, output, journal, phase)
   if phase in ("bench-adif-florida", "bench-adif-rttyru", "bench-cty-newer"):
      # Creates its own logs (bench_adif_dx.py; issue 562).
      from bench_adif_dx import run as run_adif_dx
      return run_adif_dx(root, run_name, output, journal, phase)
   if phase == "bench-park-owner":
      # Creates its own logs (bench_park_owner.py; issue 512).
      from bench_park_owner import run as run_park_owner
      return run_park_owner(root, run_name, output, journal, phase)
   if phase == "bench-keyer-peer":
      # With the WinKeyer emulator on 127.0.0.1 (bench_keyer_peer.py; issue 565).
      from bench_keyer_peer import run as run_keyer_peer
      return run_keyer_peer(root, run_name, output, journal, phase)
   if phase in ("bench-keyer-editor", "bench-keyer-sidetone", "bench-keyer-absent"):
      # Preferences and the setup wizard, both canceled (bench_keyer_editor.py; issue 550).
      from bench_keyer_editor import run as run_keyer_editor
      return run_keyer_editor(root, run_name, output, journal, phase)
   if phase == "bench-ss-refused":
      # Creates its own Sweepstakes log (bench_ss_refused.py; issue 509).
      from bench_ss_refused import run as run_ss_refused
      return run_ss_refused(root, run_name, output, journal, phase)
   if phase.startswith("bench-parkcheck-"):
      # Creates its own POTA logs (bench_park_checks.py).
      from bench_park_checks import run as run_park_checks
      return run_park_checks(root, run_name, output, journal, phase)
   if phase.startswith("bench-special-"):
      # Special calls with a 127.0.0.1 mock cluster; launches itself (bench_specialcalls.py).
      from bench_specialcalls import run as run_special
      return run_special(root, run_name, output, journal, phase)
   if phase == "bench-mcd-prefill":
      # Creates its own MCD log and reopens it (bench_mcd_prefill.py).
      from bench_mcd_prefill import run as run_mcd_prefill
      return run_mcd_prefill(root, run_name, output, journal, phase)
   if phase.startswith("bench-arrl10-"):
      # Creates its own ARRL 10 log and reopens it (bench_arrl10.py).
      from bench_arrl10 import run as run_arrl10
      return run_arrl10(root, run_name, output, journal, phase)
   if phase == "bench-catchup-disk":
      # A server on 127.0.0.1 and the log on the virtual disk (bench_catchup_disk.py; issue 542).
      from bench_catchup_disk import run as run_catchup_disk
      return run_catchup_disk(root, run_name, output, journal, phase)
   if phase.startswith("bench-multiop-"):
      # The same server and disk; one or two TR4Ws (bench_multi_op.py; issue 542).
      from bench_multi_op import run as run_multi_op
      return run_multi_op(root, run_name, output, journal, phase)
   if phase == "bench-full-disk":
      # On the virtual disk run_suite attached; launches itself (bench_full_disk.py).
      from bench_full_disk import run as run_full_disk
      return run_full_disk(root, run_name, output, journal, phase)
   if phase == "bench-fldigi-rx":
      # Starts the stand-in fldigi, then launches itself (bench_fldigi.py).
      from bench_fldigi import run as run_fldigi
      return run_fldigi(root, run_name, output, journal)
   if phase.startswith("bench-wfd-slides-"):
      # Slide captures (NY4I, 2026-12-09); launches itself, the setup phase as
      # a brand-new install.
      from bench_wfd_slides import run as capture_wfd
      return capture_wfd(root, run_name, output, journal, phase)
   if phase == "bench-backup-mult-slides":
      # Backup multiplier slide captures (issue 12); launches itself.
      from bench_backup_mult_slides import run as capture_backup_mult
      return capture_backup_mult(root, run_name, output, journal, phase)
   if phase.startswith("bench-guide5122-"):
      # 5.1.22 user-guide captures (bench_guide_5122.py); launches itself.
      from bench_guide_5122 import run as capture_guide
      return capture_guide(root, run_name, output, journal, phase)
   if phase == "bench-win492-open":
      # Issue 492 retest: windows open inside the work area; launches itself.
      from bench_win492 import run as check_win492
      return check_win492(root, run_name, output, journal, phase)
   if phase == "bench-win492-recheck":
      # Issue 492 recheck after the Function keys fix; launches itself.
      from bench_win492b import run as recheck_win492
      return recheck_win492(root, run_name, output, journal, phase)
   if phase.startswith(("bench-wizard-", "bench-install-")):
      # Launches itself: three of its phases start with NO settings file.
      from bench_setup_wizard import run as check_wizard
      return check_wizard(root, run_name, output, journal, phase)
   database = ""
   any_log = ("bench-export-year", "bench-export-zone", "bench-yearsent-check", "bench-enter")
   if phase.startswith(("bench-prefs", "bench-switch", "bench-export", "bench-messages", "bench-tools", "bench-import", "bench-search", "bench-move", "bench-k4", "bench-tailcat", "bench-yearsent-check", "bench-pending", "bench-enter")):
      databases = logs_in(root / "runs" / run_name, "*.db" if phase.startswith(any_log) else "CWOPEN*.db")
      if len(databases) != 1:
         raise RuntimeError("Preferences batch requires exactly one CW Open fixture")
      database = databases[0].name
   if phase.startswith("bench-enter-"):
      from bench_enter import prepare_settings
      prepare_settings(root / "runs" / run_name, phase, output)
   app = journal.perform("launch isolated current-main build", lambda: launch(root, run_name, database))
   state = root / "runs" / run_name / "bench-workflow.json"
   state.write_text(json.dumps({"pid": app.process}), encoding="utf-8")
   try:
      if phase.startswith(("bench-prefs", "bench-switch", "bench-export", "bench-messages", "bench-tools", "bench-import", "bench-search", "bench-move", "bench-k4", "bench-tailcat", "bench-yearsent-check", "bench-pending", "bench-enter")):
         from bench_preferences import check, verify_storage
         main = app.window(title_re=r"TR4W v.*" if phase.startswith(any_log) else r"TR4W v.*CWOPEN.*")
         main.wait("visible enabled", timeout=30)
         if phase.startswith("bench-yearsent-check"):
            from bench_year_sent import check as check_year_sent
            result = check_year_sent(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-enter-"):
            from bench_enter import check as check_enter
            result = check_enter(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-pending"):
            from bench_pending import check as check_pending
            result = check_pending(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-tailcat"):
            from bench_tailcat import check as check_tailcat
            result = check_tailcat(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-k4"):
            from bench_k4 import check as check_k4
            result = check_k4(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-search"):
            from bench_search import check as check_search
            result = check_search(app, main, root, run_name, output, journal)
         elif phase.startswith("bench-move"):
            from bench_move_logs import check as check_move
            result = check_move(app, main, root, run_name, output, journal)
         elif phase.startswith("bench-import"):
            from bench_import import check as check_import
            result = check_import(app, main, root, run_name, output, journal)
         elif phase.startswith("bench-tools"):
            from bench_remaining import inspect_main
            result = inspect_main(app, main, output, journal, phase)
         elif phase.startswith("bench-messages"):
            from bench_messages import check as check_messages
            result, app, main = check_messages(app, main, root, run_name, output, journal)
         elif phase.startswith("bench-export"):
            from bench_exports import check as check_export
            result = check_export(app, main, root, run_name, output, journal, phase)
         elif phase.startswith("bench-switch"):
            from bench_switch import check as check_switch
            result = check_switch(app, main, output, journal, phase, root, run_name)
         else:
            result = check(app, main, output, journal, phase, root, run_name)
         if isinstance(result, tuple):
            result, app, main = result
         close_normally(app, main, journal)
         if phase == "bench-prefs-station-check":
            # Its last save is judged in tr4w.json once the program has closed.
            from bench_station_check import verify_after_exit
            result = verify_after_exit(root, run_name, output, result)
         if phase.endswith(("-save", "-verify", "-restore")):
            verify_storage(root, run_name, output, phase)
         return dict(result, pid=app.process)
      startup = app.window(title_re=r".*Open configuration file or start a new contest")
      journal.perform("wait for New Contest", lambda: startup.wait("visible", timeout=30))
      if phase == "bench-release-ui":
         from bench_release_ui import check
         return check(app, startup, root, run_name, output, journal)
      if phase == "bench-taskbar":
         from bench_taskbar import check as check_taskbar
         return check_taskbar(app, startup, root, run_name, output, journal)
      if phase == "bench-county-inspect":
         from bench_county import inspect
         return inspect(app, startup, output, journal)
      if phase in {"bench-county-check", "bench-county-texas"}:
         from bench_county import check
         return check(app, startup, root, run_name, output, journal, phase)
      if phase == "bench-allja":
         from bench_allja import check as check_allja
         return check_allja(app, startup, root, run_name, output, journal)
      if phase.startswith("bench-mcdok-"):
         from bench_mcd_ok import check as check_mcd_ok
         return check_mcd_ok(app, startup, root, run_name, output, journal, phase)
      if phase.startswith("bench-yearsent-create-"):
         from bench_year_sent import create
         return create(app, startup, root, run_name, output, journal, phase.rsplit("-", 1)[1])
      if phase.startswith("bench-countyhost-"):
         from bench_county_host import check
         return check(app, startup, root, run_name, output, journal, phase)
      if phase.startswith("bench-year-") or phase in {"bench-zone-create", "bench-prompts-check"}:
         from bench_years import check
         return check(app, startup, root, run_name, output, journal, phase)
      if phase == "bench-entry-errors":
         from bench_entry_errors import check
         return check(app, startup, root, run_name, output, journal)
      if phase.startswith("bench-lognames"):
         from bench_log_names import check
         return check(app, startup, root, run_name, output, journal, phase)
      edits = [control for control in startup.descendants(class_name="Edit") if control.is_visible()]
      min(edits, key=lambda control: control.rectangle().left).set_edit_text("")
      lists = [control for control in startup.descendants(class_name="LCLListBox") if control.is_visible()]
      catalog = ListBoxWrapper(lists[0].handle).texts()
      (output / "contest-catalog.json").write_text(json.dumps(catalog, indent=3), encoding="utf-8")
      if phase == "bench-catalog":
         startup.child_window(title="Show inactive contests").click_input()
         catalog = ListBoxWrapper(lists[0].handle).texts()
         (output / "contest-catalog-with-inactive.json").write_text(json.dumps(catalog, indent=3), encoding="utf-8")
         capture(startup, output / "catalog.png")
         startup.child_window(title="Cancel").click_input()
         app.wait_for_process_exit(timeout=20)
         return {"passed": True, "pid": app.process, "note": "Catalog enumerated from native visible list"}
      if phase != "bench-seed":
         inactive = startup.child_window(title="Show inactive contests")
         if not inactive.get_check_state():
            journal.perform("include inactive Locust regression case", inactive.click_input)
      inspections = (
         ("CWops Test", "cwt", ("TOM", "1234")),
         ("European HF", "euhfc", ("64",)),
         ("KV PRVENSTVO ZRS", "kvp", ("64",)),
         ("North American QSO Party, CW", "naqp", ("FL", "TOM")),
         ("Locust", "locust", ("TOM", "FL")),
         ("NCCC Sprint", "nccc", ("TOM", "FL")),
      )
      if phase == "bench-seed":
         inspections = ()
      for name, slug, values in inspections:
         fields = choose_contest(startup, name, journal)
         (output / (slug + "-fields.json")).write_text(json.dumps([
            {"text": control.window_text(), "rect": str(control.rectangle())} for control in fields
         ], indent=3), encoding="utf-8")
         if slug == "locust" and not fields:
            journal.perform("capture unavailable inactive Locust setup", lambda: capture(startup, output / "locust-inactive.png"))
            (output / "locust-blocked.json").write_text(json.dumps({"status": "NOT RUN",
               "reason": "The visible catalog marks Locust inactive and its setup has no exchange fields."}), encoding="utf-8")
            continue
         if len(fields) != len(values):
            raise AssertionError(name + " expected " + str(len(values)) + " input rows")
         for field, value in zip(fields, values):
            set_field(field, value, journal)
         journal.perform("capture " + name + " labels", lambda: capture(startup, output / (slug + ".png")))
      fields = choose_contest(startup, "CW Open", journal)
      if len(fields) != 1:
         raise AssertionError("CW Open needs one name field")
      set_field(fields[0], "TOM", journal)
      journal.perform("create fresh CW Open practice log", lambda: startup.child_window(title_re="&?OK", class_name="Button").click_input())
      main = app.window(title_re=r"TR4W v.*CWOPEN.*")
      main.wait("visible", timeout=30)
      dismiss_grid_prompt(app, journal)
      main.wait("enabled", timeout=10)
      journal.perform("capture empty CW Open totals", lambda: capture(main, output / "cwo-empty.png"))
      journal.perform("select 20 m without a connected radio", lambda: main.type_keys("%b%b%b"))
      log_without_cw(main, "K6RB", "1 ROB", journal)
      log_without_cw(main, "W7SP", "2 WOODY", journal)
      texts = [control.window_text() for control in main.descendants() if control.is_visible()]
      if not all(text in texts for text in ("4 Pts", "QSOs", "Calls")) or "Zones" in texts:
         raise AssertionError("CW Open two-contact score/labels do not match 2 QSOs, 2 Calls, 4 points")
      journal.perform("capture two contacts and score", lambda: capture(main, output / "cwo-two.png"))
      journal.perform("select 40 m without a connected radio", lambda: main.type_keys("%v"))
      log_without_cw(main, "K6RB", "3 ROB", journal)
      if not any(control.is_visible() and control.window_text() == "6 Pts" for control in main.descendants()):
         raise AssertionError("CW Open repeat on another band must score 6 points")
      journal.perform("capture three contacts and score", lambda: capture(main, output / "cwo-three.png"))
      menus = {}
      for name in ("Tools", "Windows"):
         menu = main.menu().get_menu_path(name)[0].sub_menu()
         menus[name] = [{"text": item.text(), "enabled": item.is_enabled()} for item in menu.items()]
      (output / "menus.json").write_text(json.dumps(menus, indent=3), encoding="utf-8")
      describe_windows(app, output)
      close_normally(app, main, journal)
      from fixture_data import log_state
      databases = list(logs_in(root / "runs" / run_name, "CWOPEN*.db"))
      if len(databases) != 1 or log_state(databases[0])["qso_count"] != 3:
         raise AssertionError("Seed log did not preserve three contacts")
      return {"passed": True, "pid": app.process,
         "note": "CW Open score/label assertions and three saved contacts passed; other setup captures are inspection only"}
   except BaseException:
      try:
         if phase.startswith("bench-switch") and not app.is_process_running():
            from session import adopt_restarted_app
            try:
               app, main = adopt_restarted_app(app, root, run_name, database, output / "failure-handoff.json")
            except Exception as handoff_error:
               (output / "handoff-diagnostic.txt").write_text(repr(handoff_error), encoding="utf-8")
         owned = json.loads((root / "runs" / run_name / "owned-process.json").read_text(encoding="utf-8"))
         if owned["pid"] != app.process:
            app = Application(backend="win32").connect(process=owned["pid"])
         if app.is_process_running():
            describe_windows(app, output)
            capture(app.top_window(), output / "failure.png")
      except Exception as diagnostic_error:
         (output / "diagnostic-error.txt").write_text(repr(diagnostic_error), encoding="utf-8")
      log = root / "runs" / run_name / "tr4w.log"
      fatal = log.exists() and "[CRASH] LCL: unhandled" in log.read_text(encoding="utf-8", errors="replace")
      import ctypes
      hung = app.is_process_running() and any(ctypes.windll.user32.IsHungAppWindow(w.handle) for w in app.windows())
      if hung:
         (output / "hung-process.json").write_text(json.dumps({"pid": app.process}), encoding="utf-8")
      if not fatal and not hung and app.is_process_running():
         app.kill()
      # A fatal process stays alive for the runner to dump before stopping workers.
      raise
