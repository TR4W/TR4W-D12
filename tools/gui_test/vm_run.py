"""Upload Python scenarios and run them in GUI-TEST's existing desktop via SSH."""

import argparse
from scenario_names import SCENARIOS
import base64
import json
import ntpath
import subprocess
import time
from pathlib import Path

from stage_main_build import GUEST_PYTHON


def ps_quote(value):
   return "'" + value.replace("'", "''") + "'"


def remote(host, script):
   encoded = base64.b64encode(script.encode("utf-16le")).decode("ascii")
   process = subprocess.run(
      ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=60", host,
       "powershell.exe", "-NoProfile", "-NonInteractive", "-EncodedCommand", encoded],
      capture_output=True, text=True, timeout=120,
   )
   if process.returncode:
      raise RuntimeError(process.stdout + process.stderr)
   return process.stdout.strip()


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("scenario", choices=SCENARIOS)
   parser.add_argument("--host", default="tr4w-gui-test")
   parser.add_argument("--run", default="pilot-001")
   parser.add_argument("--root", default=r"C:\TR4W-Test")
   parser.add_argument("--python", default=GUEST_PYTHON)
   parser.add_argument("--output", type=Path, required=True)
   args = parser.parse_args()
   if not args.run.replace("-", "").isalnum():
      raise ValueError("Run name must contain only letters, digits and hyphens")
   source = Path(__file__).resolve().parent
   subprocess.run(
      ["scp", "-o", "ConnectTimeout=60", str(source / "session.py"),
       str(source / "scenarios.py"), str(source / "preferences_audit.py"),
       str(source / "radio_workflow.py"),
       str(source / "message_workflow.py"),
       str(source / "window_capture.py"),
       str(source / "guide_capture.py"),
       str(source / "bench_ui.py"),
       str(source / "bench_release_ui.py"),
       str(source / "bench_preferences.py"),
       str(source / "contest_forms.py"),
       str(source / "contest_logs.py"), str(source / "bench_move_logs.py"),
       str(source / "prepare_fixture.py"),
       str(source / "bench_log_names.py"),
       str(source / "bench_entry_errors.py"),
       str(source / "bench_years.py"),
       str(source / "bench_county.py"),
       str(source / "bench_switch.py"),
       str(source / "bench_exports.py"),
       str(source / "bench_remaining.py"),
       str(source / "bench_messages.py"),
       str(source / "bench_online.py"),
       str(source / "bench_radio_editor.py"),
       str(source / "bench_loggers.py"),
       str(source / "bench_k4.py"),
       str(source / "bench_tailcat.py"),
       str(source / "bench_taskbar.py"),
       # The stand-in fldigi and its RX script, staged flat beside the drivers.
       str(source / "bench_fldigi.py"), str(source.parent / "fake_fldigi" / "fake_fldigi.py"),
       str(source.parent / "fake_fldigi" / "scripts" / "wfd-exchange.txt"),
       str(source / "bench_rtty.py"), str(source / "bench_pause.py"), str(source / "bench_header_presets.py"), str(source / "bench_radio_keys.py"), str(source / "bench_restore.py"), str(source / "bench_adif_big.py"), str(source / "bench_contest_call.py"), str(source / "bench_rtty_air.py"), str(source / "bench_vermont.py"),
       str(source / "bench_station_names.py"),
       str(source / "bench_station_check.py"), str(source / "bench_invalid_sweep.py"),
       str(source / "input_checks.py"), str(source / "input_ui.py"), str(source / "ocr_text.ps1"),
       str(source / "bench_uia278.py"), str(source / "uia278_probe_window.py"),
       str(source / "bench_year_sent.py"),
       str(source / "bench_allja.py"), str(source / "bench_mcd_ok.py"),
       str(source / "bench_enter.py"), str(source / "bench_mcd_prefill.py"), str(source / "bench_arrl10.py"), str(source / "k4_sim.py"),
       str(source / "bench_county_host.py"),
       str(source / "bench_parks398.py"), str(source / "bench_specialcalls.py"),
       str(source / "save_checks.py"), str(source / "prefs_run.py"), str(source / "bench_prefs_save.py"),
       str(source / "bench_ss_refused.py"), str(source / "bench_park_checks.py"), str(source / "bench_keyer_editor.py"),
       # The WinKeyer emulator, staged flat beside its driver.
       str(source / "bench_keyer_peer.py"), str(source.parent / "winkey_peer" / "wk3_peer.py"),
       str(source / "bench_open_log.py"), str(source / "bench_party_exchange.py"), str(source / "bench_adif_dx.py"), str(source / "bench_park_owner.py"), str(source / "bench_dx_party.py"), str(source / "bench_initial_exchange.py"),
       str(source / "bench_log_parks.py"), str(source / "bench_bandmap_color.py"),
       str(source / "bench_pending.py"),
       str(source / "bench_full_disk.py"), str(source / "bench_catchup_disk.py"), str(source / "bench_multi_op.py"), str(source / "full_disk_volume.py"),
       str(source / "bench_setup_wizard.py"),
       # Capture-only modules (slide screenshots), not regression cases.
       str(source / "bench_wfd_slides.py"), str(source / "bench_upgrade_slides.py"),
       str(source / "bench_backup_mult_slides.py"), str(source / "bench_guide_5122.py"),
       str(source / "bench_win492.py"), str(source / "bench_win492b.py"),
       str(source / "fixture_data.py"), str(source / "adif_fixtures.py"), str(source / "bench_import.py"),
       str(source / "bench_locked.py"),
       str(source / "bench_search.py"), str(source / "visual_assert.py"), str(source / "search_box.py"),
       str(source / "qso_entry.py"), str(source / "bench_editqso475.py"), str(source / "bench_editqso571.py"),
       str(source / "bench_rolo.py"), str(source / "bench_hamscore_window.py"), str(source / "bench_branch_number.py"),
       str(source / "bench_help_f1.py"), str(source / "bench_exchange_entry.py"), str(source / "exchange_data.py"),
       str(source / "fixtures/exchange-entry.json"), str(source.parents[1] / "tr4w/test/export-test/cases.json"),
       str(source / "evidence.py"),
       str(source / "bootstrap.py"), str(source / "scenario_names.py"),
       args.host + ":C:/TR4W-Test/readiness/"],
      check=True, timeout=120,
   )
   task = "TR4W-GuiScenario"
   worker = ntpath.join(ntpath.dirname(args.python), "pythonw.exe")
   arguments = subprocess.list2cmdline([
      r"C:\TR4W-Test\readiness\bootstrap.py", args.scenario,
      "--run", args.run, "--root", args.root,
   ])
   process_guard = 'if(Get-Process tr4w,tr4w_fpc -ErrorAction SilentlyContinue){throw "TR4W already running"}; '
   if args.scenario.startswith("radio-") and args.scenario != "radio-start":
      process_guard = ""
   script = (
      '$ErrorActionPreference="Stop"; $ProgressPreference="SilentlyContinue"; '
      + process_guard +
      f'if(Get-ScheduledTask -TaskName {ps_quote(task)} -ErrorAction SilentlyContinue)'
      '{throw "Scenario task already exists"}; '
      f'$caseRoot=[IO.Path]::GetFullPath({ps_quote(args.root)}).TrimEnd([char]92); '
      f'$caseOut=[IO.Path]::GetFullPath({ps_quote(ntpath.join(args.root, "artifacts", args.scenario))}); '
      f'$caseArchive=[IO.Path]::GetFullPath({ps_quote(ntpath.join(args.root, "artifacts", "history", args.run + "-" + args.scenario + "-" + str(time.time_ns())))}); '
      'foreach($candidate in @($caseOut,$caseArchive)){'
      'if(!$candidate.StartsWith($caseRoot+[char]92,[StringComparison]::OrdinalIgnoreCase))'
      '{throw "Artifact path escaped the test root"}}; '
      'if(Test-Path -LiteralPath $caseOut){'
      'New-Item -ItemType Directory -Force (Split-Path -Parent $caseArchive) | Out-Null; '
      'Move-Item -LiteralPath $caseOut -Destination $caseArchive}; '
      f'$action=New-ScheduledTaskAction -Execute {ps_quote(worker)} '
      f'-Argument {ps_quote(arguments)}; '
      '$principal=New-ScheduledTaskPrincipal -UserId "gui-test" -LogonType Interactive -RunLevel Limited; '
      f'Register-ScheduledTask -TaskName {ps_quote(task)} -Action $action -Principal $principal | Out-Null; '
      f'Start-ScheduledTask -TaskName {ps_quote(task)}'
   )
   remote(args.host, script)
   crash_seen = False
   deadline = time.monotonic() + 1200
   while time.monotonic() < deadline:
      time.sleep(2)
      status = remote(
         args.host,
         '$ProgressPreference="SilentlyContinue"; '
         f'$t=Get-ScheduledTask -TaskName {ps_quote(task)}; '
         f'$i=Get-ScheduledTaskInfo -TaskName {ps_quote(task)}; '
         f'$log={ps_quote(args.root + chr(92) + "runs" + chr(92) + args.run + chr(92) + "tr4w.log")}; '
         '$crash=$false; if(Test-Path $log){$crash=[bool](Select-String -Path $log -SimpleMatch "[CRASH] LCL: unhandled" -Quiet)}; '
         '[pscustomobject]@{state=[string]$t.State;result=$i.LastTaskResult;crash=$crash} | ConvertTo-Json -Compress',
      )
      state = json.loads(status)
      if state["crash"]:
         crash_seen = True
         break
      if state["state"] != "Running":
         break
   else:
      crash_seen = True
      state = {"result": 1, "state": "Timed out"}
   if crash_seen or state["result"] != 0:
      # Capture the still-live application BEFORE stopping the Python worker.
      failure_script = (
         '$ProgressPreference="SilentlyContinue"; '
         f'$shouldDump=${str(crash_seen).lower()}; '
         f'$root={ps_quote(args.root)}; $run={ps_quote(args.run)}; '
         f'$out=Join-Path $root {ps_quote("artifacts/" + args.scenario)}; '
         'if(Test-Path -LiteralPath (Join-Path $out "hung-process.json")){$shouldDump=$true}; '
         'New-Item -ItemType Directory -Force $out | Out-Null; '
         '$pidFile=Join-Path $root ("runs/"+$run+"/owned-process.json"); '
         'if(!(Test-Path $pidFile)){$pidFile=Join-Path $root ("runs/"+$run+"/bench-workflow.json")}; '
         'if(!(Test-Path $pidFile)){$pidFile=Join-Path $root ("runs/"+$run+"/radio-workflow.json")}; '
         'if($shouldDump -and (Test-Path $pidFile)){$ownedPid=(Get-Content $pidFile -Raw | ConvertFrom-Json).pid; '
         'if(Get-Process -Id $ownedPid -ErrorAction SilentlyContinue){'
         '$dump=Join-Path $out ("crash-"+$ownedPid+".dmp"); '
         '& C:\\TR4W-Test\\tools\\procdump\\procdump.exe -accepteula -ma $ownedPid '
         '$dump *> (Join-Path $out "dump.log"); '
         # ProcDump's exit code is not 0 after a good dump, so the file decides.
         'if((Test-Path -LiteralPath $dump) -and (Get-Item -LiteralPath $dump).Length -gt 0){'
         '$p=Get-CimInstance Win32_Process -Filter ("ProcessId="+$ownedPid); '
         '$expected=Join-Path $root "app\\tr4w_fpc.exe"; '
         '$settings=Join-Path $root ("runs\\"+$run+"\\tr4w.json"); '
         'if($p -and $p.ExecutablePath -eq $expected -and $p.CommandLine.Contains($settings))'
         '{Stop-Process -Id $ownedPid -Force}}}}; '
         f'Stop-ScheduledTask -TaskName {ps_quote(task)} -ErrorAction SilentlyContinue; '
         "Get-CimInstance Win32_Process -Filter \"Name = 'python.exe' OR Name = 'pythonw.exe'\" | "
         f'Where-Object {{$_.CommandLine -like {ps_quote("*bootstrap.py " + args.scenario + " --run " + args.run + "*")}}} | '
         'ForEach-Object {Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue}; '
         'Copy-Item (Join-Path $root ("runs/"+$run+"/tr4w*.log")) $out -ErrorAction SilentlyContinue'
      )
      remote(args.host, failure_script)
   if args.scenario.startswith("bench-"):
      remote(args.host, '$ProgressPreference="SilentlyContinue"; '
         f'$root={ps_quote(args.root)}; $run={ps_quote(args.run)}; '
         f'$out=Join-Path $root {ps_quote("artifacts/" + args.scenario)}; '
         'Copy-Item (Join-Path $root ("runs/"+$run+"/tr4w*.log")) $out -ErrorAction SilentlyContinue')
   args.output.mkdir(parents=True, exist_ok=True)
   subprocess.run(
      ["scp", "-r", "-o", "ConnectTimeout=60",
       args.host + ":" + args.root.replace("\\", "/") + "/artifacts/" + args.scenario, str(args.output)],
      check=True, timeout=120,
   )
   remote(args.host, f'Unregister-ScheduledTask -TaskName {ps_quote(task)} -Confirm:$false')
   result_path = args.output / args.scenario / "result.json"
   if result_path.exists():
      print(result_path.read_text(encoding="utf-8"))
   else:
      print(json.dumps({"passed": False, "task": state, "crash_detected": crash_seen}))
   return 0 if state["result"] == 0 and not crash_seen else 1


if __name__ == "__main__":
   raise SystemExit(main())
