# ############################################################
# THIS HARNESS NO LONGER TESTS ANYTHING. DO NOT QUOTE A GREEN RUN.
# ############################################################
#
# It posts WM_COMMAND with TR4W command ids. The main menu became a
# TMainMenu on 2026-09-07, and a TMenuItem's NATIVE command id is assigned
# by the LCL -- 140 where TR4W says 10551. Tag carries TR4W's id for
# dispatch, but nothing outside the process can read a Tag, so these posts
# reach nothing.
#
# Measured rather than assumed:
#
#     Beacons open BEFORE: 0
#     after TR4W id 10551 : 0     <- nothing happened
#     the LCL id for it is 140
#     after LCL id 140     : 1    <- the LCL's id works
#
# AND IT STILL REPORTS EVERY COMMAND "ALIVE" WITH WINDOWS APPEARING,
# because the windows it counts are the ones the saved layout restores at
# start-up. Passing without testing is the worst thing a gate can do, which
# is why this notice is at the top and in the output rather than in a
# commit message.
#
# NY4I, 2026-09-07: leave it. Driving TR4W by posting Win32 command ids is a
# Windows-only hook, and docs\CONTROL_CHANNEL_DESIGN.md is the designed
# replacement -- it makes the same point about the other half of this
# harness family: AutoIt's ControlID *is* GetDlgCtrlID, and
# PostMessage(WM_CHAR) has no macOS or Linux equivalent at all.
#
# What still works, and is what to reach for meanwhile:
#   Dump-Menu.ps1        the menu as Windows has it -- the oracle that
#                        proved this conversion changed no row
#   Dump-WindowTree.ps1  geometry
#   Test-Typing.ps1      keystroke routing, which does not use command ids
#
# The per-phase GUI gate for the Win32-to-LCL migration.
#
# Posts a list of WM_COMMAND ids at the running program and asserts it survives
# each one. That is a low bar deliberately: the corpus and the unit tests are
# blind to the UI -- the corpus runs the headless /EXPORT path and never creates
# a window -- so "the program is still alive after opening this window" is the
# first thing worth automating, and it is exactly the fault class the LCL port
# produces (an exception escaping into the main loop is a bare RTE with no class
# under FPC, and it kills the contest log).
#
# THIS DOES NOT LOOK AT THE WINDOW. It cannot tell you a form is laid out right,
# or that a control is missing. Pair it with Dump-WindowTree.ps1 for geometry and
# with an eye diff for anything painted. Say so when quoting a green run.
#
#   .\Invoke-MenuSmoke.ps1                       # the default id set
#   .\Invoke-MenuSmoke.ps1 -Command 10111,10302  # just these
#   .\Invoke-MenuSmoke.ps1 -KeepLog              # print each run's log output
#
# ONE PROCESS PER COMMAND, on purpose. Most of these ids open a MODAL dialog, and
# a second WM_COMMAND posted while a modal loop is pumping would be dispatched
# into the main window anyway -- opening a nested dialog and reporting a failure
# that belongs to the harness. Isolation costs ~6 s per id and makes every result
# attributable.
#
# A CONFIG IS REQUIRED and this script will make one: with no contest open TR4W
# stops on the "Open configuration file or start a new contest" dialog and the
# main window -- the one that owns the menu -- is never created. -Config uses an
# existing file instead; otherwise a corpus set is staged into target\ as
# smoke.cfg / smoke.trw.

# A SINGLE PERSISTENT HARNESS CONFIG, and it is deliberately never deleted.
#
# These scripts used to stage smoke.cfg / drive.cfg / typing.cfg and remove them
# afterwards.  That corrupted the operator's settings: TR4W records the last
# configuration opened in settings\tr4w.json, so the store ended up naming a
# file the harness had just deleted -- and the open-contest dialog then HID its
# "most recent configuration" button, because that button only appears when the
# recorded file still exists (uNewContest.pas:180).  NY4I found it, 2026-08-18.
#
# One name, left in place, keeps the recorded path valid.

param(
   # Menu ids to post. The default set is deliberately SMALL and stable: the
   # windows most likely to be broken by a form conversion.
   #
   # 10405 (Missing Mults report) was here as "known-doubtful, wants an answer".
   # It got one on 2026-08-29: N4AF commented its menu row out back in 4.37.10,
   # the MULTS window shows the same thing, and the whole report is deleted.
   [int[]]  $Command = @(
      10111,   # Settings -> CAT and CW Keying (ShowPreferences -- the LCL form)
      10302,   # Alt+D dupe check (menu_alt_dupecheck -- LCL form, Phase 4a)
      10101,   # Tools -> Program message (menu_messages -- LCL form, Phase 4a)
      10104,   # LPT ports, Ctrl+Alt+L (menu_lpt -- LCL form, Phase 4b)
      10557,   # Window control, Ctrl+Alt+M (menu_windowsmanager -- LCL form, 4b)
      10416,   # CT1BOH report (menu_ctrl_ct1bohscreen -- LCL form, Phase 4b)
      10551    # Beacon monitor (menu_beaconsmonitor -- LCL form, Phase 4b).
               # NOTE: this one QSYs Radio 1 to 14100 kHz CW on open, as the
               # Win32 dialog also did. Harmless with no radio attached; do
               # not run the smoke suite mid-QSO on a live rig.
   ),
   # Commands that MUST produce a new top-level window.  Surviving is not
   # passing: a program that has stopped acting on its menu entirely survives
   # every command put to it, which is exactly how the 2026-08-18 regression got
   # past this runner and reached the bench.
   [int[]]  $ExpectsWindow = @(10111, 10302, 10101, 10104, 10557, 10416, 10551),
   [string] $Repo = (Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent),
   [string] $Exe,
   # A .cfg already in tr4w\target. Omit to stage one from the golden corpus.
   [string] $Config,
   [int]    $SettleMs = 8000,   # startup: config, CTY.DAT, main window
   [int]    $AfterMs  = 3000,   # time for the command to finish or to fault
   [switch] $KeepLog,
   # Passed to the program after the config path. The sweep in
   # Sweep-TextFit.ps1 uses it for --lang and --textfit; nothing else needs it.
   [string[]] $ExtraArgs = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'UiDriver.psm1') -Force

Add-Type -Namespace Win32 -Name Smoke -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr p);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, System.IntPtr p);
[DllImport("user32.dll")] public static extern int GetWindowThreadProcessId(System.IntPtr h, out int pid);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
'@

# Visible top-level windows belonging to one process. The COUNT is the check:
# a command that is supposed to open something must increase it.
function Get-VisibleTopLevelCount
{
   param([int] $ProcessId)
   $script:smokeCount = 0
   $cb = [Win32.Smoke+EnumProc]{
      param($h, $l)
      $owner = 0
      [void][Win32.Smoke]::GetWindowThreadProcessId($h, [ref]$owner)
      if (($owner -eq $ProcessId) -and [Win32.Smoke]::IsWindowVisible($h)) { $script:smokeCount++ }
      return $true
   }
   [void][Win32.Smoke]::EnumWindows($cb, [IntPtr]::Zero)
   return $script:smokeCount
}

$target = Join-Path $Repo 'tr4w\target'
$log    = Join-Path $target 'tr4w.log'
$Exe = Resolve-TR4WExe -Exe $Exe -Repo $Repo

if (-not (Test-Path -LiteralPath $Exe))
   {
   Write-Output "Invoke-MenuSmoke: no build at $Exe -- run FullBuild.ps1 first"
   exit 1
   }

# Stage a config from the corpus rather than asking the caller to do it by hand.
# The corpus sets are the only contest data guaranteed present in a fresh clone,
# which is what makes this runnable on a CI runner as well as on the bench.
# This script's guard is now the SHARED one -- see UiDriver.psm1.  It was the
# only copy that had it; lifting it out is what gave the other two scripts a
# readable failure on a fresh clone.
# TWO RADIO MODE = TRUE, AND THAT IS WHY THIS WRITES ITS OWN CONFIG.
#
# 10302 is Alt+D, DupeCheckOnInactiveRadio, and the FIRST thing it does is
# refuse when two-radio mode is off (logsubs2.pas:449):
#
#    if not Config.TwoRadioMode then
#       begin
#       QuickDisplay(TC_ALTDCOMMANDDISABLED);   'Dupe check on the inactive radio needs two radio mode: Preferences > Operating > Two Radio Mode'
#       Exit;
#       end;
#
# The shared uitest.cfg does not set it, so the program was CORRECT to open no
# window and this runner reported a failure for it anyway -- every run since
# 10302 was added to $ExpectsWindow. A red result that is right about nothing
# trains people to ignore the runner, which is the opposite of what the
# ExpectsWindow check is for.
#
# The fix is to satisfy the precondition rather than to drop 10302 from the
# list: with two-radio mode on, the command reaches ShowAltD and the assertion
# tests the window it was added to test.
#
# WRITTEN, NOT ADDED TO uitest.cfg, because that file is shared by every
# harness here and two-radio mode is not a neutral setting -- it changes what
# Alt+R, the radio panels and the interlock do. Same pattern as
# Test-CountyLineEntry's uitest-cqp.cfg: one file, this harness's own, left in
# place so the recorded config path stays valid.
if (-not $Config)
   {
   $Config     = 'uitest-so2r.cfg'
   $smokePath  = Join-Path $target $Config
   if (-not (Test-Path -LiteralPath $smokePath))
      {
      $body = @(
         ';Written by Invoke-MenuSmoke.ps1 -- safe to delete.'
         ''
         '[COMMANDS]'
         'MY CALL=NY4I'
         'CONTEST=CQ-WW-SSB'
         'CATEGORY-OPERATOR=SINGLE-OP'
         'CATEGORY-BAND=ALL'
         'CATEGORY-MODE=SSB'
         'CATEGORY-POWER=HIGH'
         'CATEGORY-TRANSMITTER=TWO'
         'CATEGORY-ASSISTED=ASSISTED'
         'TWO RADIO MODE=TRUE'
      )
      # CRLF, like every other file this tree writes -- see Lint-LineEndings.
      [System.IO.File]::WriteAllText($smokePath, (($body -join "`r`n") + "`r`n"))
      Write-Output "Invoke-MenuSmoke: wrote $Config (two-radio, for Alt+D)"
      }
   }

$configPath = Join-Path $target $Config
if (-not (Test-Path -LiteralPath $configPath))
   {
   Write-Output "Invoke-MenuSmoke: no config at $configPath"
   exit 1
   }

try { Assert-NoRunningTR4W }
catch { Write-Output "Invoke-MenuSmoke: $_"; exit 1 }

$results = @()

foreach ($id in $Command)
   {
   $mark  = Get-TR4WLogMark -LogPath $log
   $start = Start-TR4WForDriving -Exe $Exe -TargetDir $target -ConfigPath $configPath -SettleMs $SettleMs -ExtraArgs $ExtraArgs

   if ($start.Failure)
      {
      # A startup failure is NOT attributable to the command -- say which it is,
      # rather than reporting a window that was never asked to open.
      $results += [pscustomobject]@{ Command = $id; Result = 'STARTUP'; Detail = $start.Failure }
      Stop-TR4WForDriving -Process $start.Process
      continue
      }

   $before = Get-VisibleTopLevelCount -ProcessId $start.Process.Id
   Send-TR4WMenuCommand -Hwnd $start.Hwnd -Command $id
   Start-Sleep -Milliseconds $AfterMs

   if ($start.Process.HasExited)
      {
      $results += [pscustomobject]@{ Command = $id; Result = 'DIED'; Detail = "exit code $($start.Process.ExitCode)" }
      }
   else
      {
      $after = Get-VisibleTopLevelCount -ProcessId $start.Process.Id
      if (($ExpectsWindow -contains $id) -and ($after -le $before))
         {
         # THE ASSERTION THAT MATTERS. Menu commands stopped reaching TR4W at all
         # when the main window became an LCL form -- the LCL delivers a raw
         # HMENU's WM_COMMAND as CN_COMMAND -- and every command still "passed"
         # here because the process was perfectly alive throughout.
         $results += [pscustomobject]@{ Command = $id; Result = 'NO WINDOW'
                                        Detail = "expected a new top-level window; still $after" }
         }
      else
         {
         $results += [pscustomobject]@{ Command = $id; Result = 'ALIVE'
                                        Detail = if ($after -gt $before) { "+$($after - $before) window(s)" } else { '' } }
         }
      }

   $written = Get-TR4WLogSince -LogPath $log -Mark $mark
   if ($KeepLog -and $written)
      {
      Write-Output ''
      Write-Output "=== log written while driving $id ==="
      Write-Output $written
      }
   # An RTE that does NOT kill the process still matters -- report it even when
   # the answer is ALIVE, because a silently-logged fault is the shape this
   # migration produces most.
   # \bRTE\b, not RTE. Unanchored it matches "sta-RTE-d", so every ordinary
   # 'bandscope started' line was reported as a possible fault (2026-08-29:
   # seven notes on a run with nothing wrong). A guard that cries wolf on every
   # green run is one nobody reads on the run that matters.
   elseif ($written -match '(?im)^.*(\bRTE\b|Runtime error|\bEXCEPTION\b|Access violation).*$')
      {
      Write-Output ("  note: command {0} logged '{1}'" -f $id, $Matches[0].Trim())
      }

   Stop-TR4WForDriving -Process $start.Process
   }

Write-Output ''
$results | Format-Table -AutoSize | Out-String | Write-Output

$bad = @($results | Where-Object { $_.Result -ne 'ALIVE' })
if ($bad.Count -gt 0)
   {
   Write-Output ("Invoke-MenuSmoke: {0} of {1} command(s) did not survive." -f $bad.Count, $results.Count)
   exit 1
   }

Write-Output ""
Write-Output "Invoke-MenuSmoke: THIS RESULT MEANS NOTHING. It posts WM_COMMAND with"
Write-Output "   TR4W command ids, and the main menu is a TMainMenu whose native ids are"
Write-Output "   the LCL's -- so the posts reach nothing and the windows counted are the"
Write-Output "   ones the saved layout restored. See the header. Use Dump-Menu.ps1 or"
Write-Output "   Test-Typing.ps1 instead."
exit 0
