# TR4W full build -- FreePascal / Lazarus LCL, English, one binary.
#
# THE ONLY BUILD SCRIPT. The Delphi 12 one was deleted on 2026-08-31 along with
# every Delphi project file (NY4I: "D12 is never coming back here"); it had not
# worked since the FMX twins went in August, so what was kept "for reference"
# was a recipe that could not be run. Reach for git history if you ever need it.
#
# WHY THIS IS SO MUCH SHORTER THAN THE ONE IT REPLACES
#
# The D12 script spent most of its 1145 lines on things this one does not do:
#   * NINE language variants, each a separate compile with its own DCU cache,
#     optionally in parallel across git worktrees. TR4W is moving to ONE build
#     with resourcestrings (NY4I, 2026-08-13), so there is no language loop and
#     no per-language VERSIONINFO table. The I18N work arrives separately.
#   * rsvars.bat, DCU cache hygiene, and brcc32 -- all Delphi-specific.
#
# WHAT IT ADDS THAT THE D12 SCRIPT NEVER NEEDED
#
# The nine gating lints lived in tr4w.lproj's PreBuildEvent, so msbuild ran them
# and nothing else did. An FPC build saw none of them. They are invoked here
# explicitly, through build\Run-Lints.ps1, or moving toolchains would have
# silently dropped every gate this repo has built.
#
# ORDER IS DELIBERATE: lints, then unit tests, then the app. A failing test must
# stop the build BEFORE it produces a binary someone could ship -- that rule is
# inherited from the D12 script and is the reason it existed.
#
#   .\FullBuild.ps1                    # lints + tests + app + server
#   .\FullBuild.ps1 -BuildInstaller    # + NSIS installer
#   .\FullBuild.ps1 -Checked           # + the unit tests again under heaptrc (a release)
#   .\FullBuild.ps1 -SkipTests         # app only; prints a warning
#   .\FullBuild.ps1 -SkipServer        # skip tr4wserver; prints a warning
#
# Exit code 0 only if every requested step succeeded.

param(
   [switch] $BuildInstaller,
   # Leave the ~67 MB tr4w.dbg OUT of the installer. Symbols are bundled by
   # default while the build is going to bench testers (NY4I, 2026-08-16), so
   # an address in their log can be turned into a file and a line without
   # shipping them a second download. Pass this for a public release.
   [switch] $ExcludeSymbols,
   [switch] $SkipTests,
   # The unit tests a second time, compiled to find misuse of memory. FOR A RELEASE
   # TAG ONLY (NY4I, 2026-12-29): 20 to 38 minutes, most of the whole build.
   # release.yml passes it for a tag and not for a run started by hand.
   [switch] $Checked,
   # tr4wserver is being converted to the LCL (NY4I, 2026-08-26). Until it is,
   # it cannot link: TF -> uCrashLog -> Forms drags the LCL into a console
   # program whose search paths deliberately exclude it. Skipping is LOUD and
   # marks the build unshippable -- it must not become the silent default.
   [switch] $SkipServer,
   [switch] $SkipLints,
   # PRE-RELEASE ONLY (issue 248): probe every URL TR4W references, read-only
   # (build\Check-ReferencedUrls.ps1). Off by default because a REMOTE site being
   # briefly down must not block an ordinary build; a dead or redirected endpoint
   # fails this run when it is asked for.
   [switch] $CheckUrls,
   [string] $Repo = (Split-Path $PSScriptRoot -Parent),
   # Empty by default: Find-Toolchain discovers FPC and Lazarus and honours
   # FPC_HOME / LAZARUS_DIR. Pass these only to force a particular install.
   [string] $Fpc  = '',
   [string] $Laz  = '',
   # NSIS directory (the one containing makensis.exe). Also read from
   # $env:NSIS_BIN. Only consulted when -BuildInstaller is given.
   [string] $NsisBin = '',
   # Where the installer is written. Empty = tr4w\build\release\, as ever. Set it
   # to build one somewhere else (a scratch directory) without touching release\.
   [string] $InstallerOutDir = ''
)

$ErrorActionPreference = 'Stop'

$TR4W_DIR    = $PSScriptRoot
$BUILD_DIR   = Join-Path $TR4W_DIR 'build'

# HERE AS WELL AS IN Build-App.ps1, which runs only after ten minutes of tests.
. (Join-Path $BUILD_DIR 'Assert-Tr4wClosed.ps1')
if (-not (Test-Tr4wClosed 'FullBuild')) { exit 3 }

# Windows TR4W is x86_64-win64 only; Get-StagingDir.ps1 names it once.
. (Join-Path $BUILD_DIR 'Get-StagingDir.ps1')
$Cpu = $script:Tr4wCpu
$Os  = $script:Tr4wOs

$TARGET_DIR  = Join-Path $TR4W_DIR 'target'
$SERVER_DIR  = Join-Path $TR4W_DIR 'tr4wserver'
$VERSION_PAS = Join-Path $TR4W_DIR 'src\Version.pas'

function Fail([string] $msg)
   {
   Write-Host ''
   Write-Host "=== BUILD FAILED: $msg ===" -ForegroundColor Red
   exit 1
   }

# A phase header says WHEN it started and how long the previous phase took, so
# a quiet step (the test runs print nothing until the exe exits) can be told
# from a hung one by anyone watching the log.
$script:BuildStart = Get-Date
$script:PhaseStart = $script:BuildStart
$script:PhaseName  = ''

function Phase([string] $name)
   {
   $now = Get-Date
   if ($script:PhaseName -ne '')
      {
      $took = $now - $script:PhaseStart
      Write-Host ("  ({0} took {1:N0}m {2:00}s)" -f $script:PhaseName, [math]::Floor($took.TotalMinutes), $took.Seconds) -ForegroundColor DarkGray
      }
   $script:PhaseStart = $now
   $script:PhaseName  = $name
   $total = $now - $script:BuildStart
   Write-Host ''
   Write-Host ("=== {0} ===  {1:HH:mm:ss}, {2:N0}m {3:00}s into the build" -f $name, $now, [math]::Floor($total.TotalMinutes), $total.Seconds) -ForegroundColor Cyan
   }

# ---------------------------------------------------------------------------
# Toolchain. Resolved up front so a missing or wrong-architecture install fails
# in one second with a list of where it looked, rather than three minutes into a
# compile with "can't find unit Forms".
# ---------------------------------------------------------------------------
Phase 'Toolchain'

. (Join-Path $BUILD_DIR 'Find-Toolchain.ps1')
. (Join-Path $BUILD_DIR 'Get-StagingDir.ps1')

$tc = Find-Tr4wToolchain -Fpc $Fpc -Laz $Laz
if (-not $tc) { Fail 'no FPC + Lazarus able to target this platform (see above)' }

$FPCRES = $tc.FpcRes
if (-not (Test-Path $FPCRES)) { Fail "fpcres not found at $FPCRES" }

# Python is a build prerequisite: the lints (stdin hook, LFM catalogue, PO
# specifiers, tab order, main elements) and the unit-test build run it, and each
# fails closed without it -- so without this check a missing Python surfaces as
# a lint failure partway through. 'python' is the name those scripts all look
# up. The probe RUNS it because a fresh Windows 11 has a Microsoft Store alias
# named python.exe that is found on PATH and does nothing.
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
$pythonOk  = $false
if ($pythonCmd)
   {
   & python -c "import sys" 2>&1 | Out-Null
   $pythonOk = ($LASTEXITCODE -eq 0)
   }
if (-not $pythonOk)
   {
   Fail 'python is not installed or not runnable (the lints need it). Install Python 3 and make sure "python" works in this shell; on Windows 11 also turn off the Store alias under Settings > Apps > Advanced app settings > App execution aliases.'
   }

# ---------------------------------------------------------------------------
# Version. src\Version.pas is the single source of truth -- the installer
# refuses to build without it, so a mis-versioned release cannot be produced by
# forgetting a flag.
# ---------------------------------------------------------------------------
$versionLine = Select-String -Path $VERSION_PAS `
                             -Pattern "TR4W_CURRENTVERSION_NUMBER\s*=\s*'([^']+)'" |
               Select-Object -First 1

if (-not ($versionLine -and $versionLine.Matches[0].Groups[1].Value))
   {
   # NOT a fallback to 0.0.0. The D12 script defaulted and warned; a release
   # stamped 0.0.0 is worse than no release, and this is a two-line fix.
   Fail "could not parse TR4W_CURRENTVERSION_NUMBER from $VERSION_PAS"
   }

$TR4W_VERSION = $versionLine.Matches[0].Groups[1].Value
$vp = $TR4W_VERSION.Split('.')
$vMajor = $vp[0]
$vMinor = if ($vp.Count -gt 1) { $vp[1] } else { '0' }
$vBuild = if ($vp.Count -gt 2) { $vp[2] } else { '0' }

Write-Host "TR4W $TR4W_VERSION -- FPC $Cpu-$Os, English, LCL" -ForegroundColor Green

# ---------------------------------------------------------------------------
# VERSIONINFO. Compiled with fpcres, NOT windres: windres shells out to a C
# preprocessor (cc1) that the FPC distribution does not ship, and fails with
# "cannot execute 'cc1'". fpcres parses .rc itself.
#
# tr4w.lpr links this only under {$IFDEF VERSIONINFO_RES}, so the define below
# and this file travel together.
# ---------------------------------------------------------------------------
Phase 'Version resource'

$rcPath  = Join-Path $TR4W_DIR 'tr4w_versioninfo.rc'
$resPath = Join-Path $TR4W_DIR 'tr4w_versioninfo.res'

$rc = @"
1 VERSIONINFO
 FILEVERSION $vMajor,$vMinor,$vBuild,0
 PRODUCTVERSION $vMajor,$vMinor,$vBuild,0
 FILEOS 0x4
 FILETYPE 0x1
{
 BLOCK "StringFileInfo"
 {
  BLOCK "040904E4"
  {
   VALUE "CompanyName",      "TR4W Project (n4af / ny4i)\0"
   VALUE "FileDescription",  "TR4W (TRLOG 4 Windows) Contest Logging Application\0"
   VALUE "FileVersion",      "$vMajor.$vMinor.$vBuild.0\0"
   VALUE "InternalName",     "tr4w\0"
   VALUE "LegalCopyright",   "Free software under GNU GPL v2 or later\0"
   VALUE "OriginalFilename", "tr4w.exe\0"
   VALUE "ProductName",      "TR4W\0"
   VALUE "ProductVersion",   "$vMajor.$vMinor.$vBuild\0"
  }
 }
 BLOCK "VarFileInfo"
 {
  VALUE "Translation", 0x0409, 1252
 }
}
"@

# CRLF EXPLICITLY, not whatever this script file happens to be saved with. The
# here-string above carries THIS file's line endings, so an LF-saved
# FullBuild.ps1 silently emitted an LF .rc -- which Lint-LineEndings then failed
# the build on, on the very first run of this script. Normalising here makes the
# output independent of how the generator was saved.
$rcLines = $rc -split "`r?`n"
[System.IO.File]::WriteAllText($rcPath,
                               ($rcLines -join "`r`n") + "`r`n",
                               [System.Text.Encoding]::ASCII)
& $FPCRES -i $rcPath -o $resPath -of res 2>&1 | Out-Host
if ($LASTEXITCODE -ne 0) { Fail 'fpcres could not compile tr4w_versioninfo.rc' }
Write-Host "  tr4w_versioninfo.res ($((Get-Item $resPath).Length) bytes)"

# ---------------------------------------------------------------------------
# The application manifest.
#
# COMPILED HERE rather than shipped as a checked-in .res, because that is what
# it was: tr4w.lpr links {$R 'Win11.res'} and NOTHING rebuilt it, so editing
# W11.manifest changed nothing at all. The same shape as tr4w.cfg and tr4w.dof
# -- a source file that looks live and is not -- and it hid the fact that the
# manifest never asked for Common-Controls v6, which is why every stock control
# rendered unthemed on Windows 11.
#
# Now the .manifest is the source of record and the .res is a build artifact.
# ---------------------------------------------------------------------------
Phase 'Manifest resource'

# ONE IMPLEMENTATION, in build/Build-Manifest.ps1, because Build-App.ps1 needs
# it too: it produces an exe, and an exe that links a stale Win11.res is the
# bug this block was written to kill. Keeping a second copy here is how the two
# would drift -- and the copy that drifts is the one nobody is reading when it
# matters.
. (Join-Path $TR4W_DIR 'build\Build-Manifest.ps1')
try
   {
   $null = Build-Tr4wManifest -Tr4wDir $TR4W_DIR -FpcRes $FPCRES
   }
catch
   {
   Fail $_.Exception.Message
   }

# ---------------------------------------------------------------------------
# Lints.
# ---------------------------------------------------------------------------
if ($SkipLints)
   {
   Write-Host ''
   Write-Host 'Lints SKIPPED (-SkipLints) -- do not ship this build.' -ForegroundColor Yellow
   }
else
   {
   Phase 'Lints'
   & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $BUILD_DIR 'Run-Lints.ps1') | Out-Host
   if ($LASTEXITCODE -ne 0) { Fail "$LASTEXITCODE lint(s) failed" }
   }

if ($CheckUrls)
   {
   Phase 'Referenced URLs (network, read-only)'
   & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $BUILD_DIR 'Check-ReferencedUrls.ps1') | Out-Host
   if ($LASTEXITCODE -ne 0) { Fail "$LASTEXITCODE referenced URL(s) dead or redirected elsewhere" }
   }

# ---------------------------------------------------------------------------
# Unit tests, BEFORE the app.
# ---------------------------------------------------------------------------
if ($SkipTests)
   {
   Write-Host ''
   Write-Host 'Unit tests SKIPPED (-SkipTests) -- do not ship this build.' -ForegroundColor Yellow
   }
else
   {
   Phase 'Unit tests'

   & (Join-Path $BUILD_DIR 'Build-Tests.ps1') -Fpc $tc.FpcExe -Laz $tc.LazDir | Out-Host
   if ($LASTEXITCODE -ne 0) { Fail 'unit test build failed' }

   # Run from tr4w\test\unit: several suites resolve their data relative to the
   # BINARY (ExtractFilePath(ParamStr(0)) + 'fixtures\' and '..\..\target\'),
   # which is why fpc-build-tests.ps1 emits the exe there.
   $testExe = Join-Path $TR4W_DIR 'test\unit\tr4w_unit_tests_fpc.exe'
   if (-not (Test-Path $testExe)) { Fail "unit test binary missing at $testExe" }

   Write-Host '  running the unit tests; a progress line is printed each minute'

   Push-Location (Split-Path $testExe -Parent)
   try
      {
      $testOut = & $testExe 2>&1
      $testRc  = $LASTEXITCODE
      }
   finally
      {
      Pop-Location
      }

   $summary = $testOut | Select-String 'PASSED:' | Select-Object -Last 1
   if ($summary) { Write-Host "  $($summary.Line.Trim())" }

   if ($testRc -ne 0)
      {
      $testOut | Select-String '\[FAIL\]' | Select-Object -First 20 |
         ForEach-Object { Write-Host "  $($_.Line.Trim())" -ForegroundColor Red }
      Fail 'unit tests failed -- app build aborted'
      }

   # -----------------------------------------------------------------------
   # The CHECKED unit tests: the same suite compiled with -gt (trash locals)
   # and -gh (heaptrc). Fails on a test failure/crash, on heap corruption, on
   # a missing heaptrc summary (fail closed), and on the unfreed-block count
   # rising above its ratchet. Only with -Checked. See the header of
   # Build-Tests.ps1 for what each flag buys and why -CR is not used.
   #
   # It has its own binary (test\unit\tr4w_unit_tests_checked.exe) and its own
   # output directory, so it cannot disturb the normal test build above.
   # -----------------------------------------------------------------------
   if ($Checked)
      {
      Phase 'Unit tests (checked: -gt -gh)'
      Write-Host '  builds the checked test exe, then runs the whole suite under heaptrc;'
      Write-Host '  after "BUILD OK" a progress line is printed each minute (the run takes about half an hour on win-ci)'

      & (Join-Path $BUILD_DIR 'Build-Tests.ps1') -Checked -Run -Fpc $tc.FpcExe -Laz $tc.LazDir | Out-Host
      if ($LASTEXITCODE -ne 0) { Fail 'checked unit tests failed -- app build aborted' }
      }
   else
      {
      Write-Host ''
      Write-Host 'Checked unit tests (heaptrc) not run: they are for a release tag (-Checked).'
      }

   # -----------------------------------------------------------------------
   # The bench programs: BUILT, never run (they talk to real radios). They
   # link the same units as the tests and nothing else compiled them, so
   # bench_callsign lost its Interfaces and failed to link for weeks. Tied to
   # -SkipTests, which already means "skip the test-side steps"; no new switch.
   # -----------------------------------------------------------------------
   Phase 'Bench programs (build only)'

   & (Join-Path $BUILD_DIR 'Build-Bench.ps1') | Out-Host
   if ($LASTEXITCODE -ne 0) { Fail 'bench program build failed -- app build aborted' }
   }

# ---------------------------------------------------------------------------
# The application.
#
# LANG_ENG selects the ENG string table; VERSIONINFO_RES links the version
# resource built above.
#
# It used to select res\tr4w_eng.res as well. That file went on 2026-08-29: its
# only live resource was the application icon, and the icon is in the Lazarus
# project resource now (tr4w.res, linked by {$R *.res}), which is where a native
# LCL application keeps it. Lazarus names its icon MAINICON too, so no code
# changed.
# ---------------------------------------------------------------------------
Phase 'Application'

# The release build stages into tr4w\target, which full.nsi reads.
$STAGE_DIR = $TARGET_DIR
if (-not (Test-Path -LiteralPath $STAGE_DIR)) { New-Item -ItemType Directory -Path $STAGE_DIR -Force | Out-Null }
Write-Host "  staging  : $STAGE_DIR"

$appExe = Join-Path $STAGE_DIR 'tr4w.exe'

& (Join-Path $BUILD_DIR 'Build-App.ps1') `
      -Fpc $tc.FpcExe -Laz $tc.LazDir `
      -Defines @('LANG_ENG', 'VERSIONINFO_RES') `
      -OutExe $appExe | Out-Host

if ($LASTEXITCODE -ne 0) { Fail 'application build failed' }
if (-not (Test-Path $appExe)) { Fail "application binary missing at $appExe" }

# THE IN-PLACE BINARY HAS TO BE REFRESHED TOO, or it is a trap.
#
# Build-App.ps1 leaves its exe in build-out\app-<cpu>-<os> as tr4w_fpc.exe;
# this script overrides that with -OutExe and writes target\tr4w.exe instead.
# So a FullBuild used to clear a thousand stale OBJECT files out of build-out
# and leave the stale EXE sitting beside them, looking exactly as current as
# everything else in the directory.
#
# That is not hypothetical.  On 2026-08-31 a bench session ran the leftover
# build-out binary after a FullBuild, and its log was then read as evidence
# ABOUT THE NEW CODE -- including a diagnostic that "never fired" because it
# was not in that binary at all.  Three correct conclusions were discarded on
# the strength of it.
#
# Copying rather than deleting: running the binary in place is a normal habit,
# so make it current instead of breaking it.
$inPlaceExe = Join-Path (Join-Path (Split-Path $TR4W_DIR -Parent) "build-out\app-$Cpu-$Os") 'tr4w_fpc.exe'
Copy-Item -LiteralPath $appExe -Destination $inPlaceExe -Force
Write-Host "  refreshed in-place binary: $inPlaceExe"

$vi = (Get-Item $appExe).VersionInfo
Write-Host "  tr4w.exe $($vi.FileVersion) ($([int]((Get-Item $appExe).Length / 1KB)) KB)"

# THE .dbg IS THE RELEASE'S SYMBOLS AND HAS TO BE KEPT WITH IT.
#
# -gl -gw2 -Xg puts the line-number info in tr4w.dbg beside the exe rather than
# inside it: the exe stays 11 MB and the symbols are ~67 MB alongside (both
# measured 2026-09-27 -- this said 4.5 MB and 46 MB). That file
# is what turns an emailed "$0040DC52" into a file and a line, and it is valid
# ONLY for the exact binary it was linked with -- rebuild and the addresses in an
# operator's log become unresolvable for good.
#
# It IS put in the installer while the build is going to bench testers -- see
# -ExcludeSymbols above -- and it is ALSO attached to every GitHub release as
# tr4w-<version>.dbg, because the case that matters is a tester emailing a log
# and somebody else symbolising it: that person has the log and not the
# installer (NY4I, 2026-09-27). Two ways to use it, both proven 2026-08-15:
# hand the matching .dbg to an operator with a hard fault and have them drop it
# beside tr4w.exe, or keep it here and resolve their addresses yourself -- the
# address is identical whether the file is present or not, and a missing .dbg
# degrades to bare addresses rather than failing.
$appDbg = [System.IO.Path]::ChangeExtension($appExe, '.dbg')
if (Test-Path -LiteralPath $appDbg) {
   Write-Host ("  tr4w.dbg {0} MB -- ARCHIVE THIS WITH THE RELEASE" -f `
               [int]((Get-Item $appDbg).Length / 1MB))
} else {
   Write-Host "  tr4w.dbg MISSING -- crash reports from this build cannot be resolved" `
              -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# THE MANIFEST AS THE LOADER WILL SEE IT.
#
# Checking W11.manifest before compiling proves the SOURCE is good. It does not
# prove what ended up inside the exe, and the exe is what Windows parses. When a
# double hyphen inside an XML comment made the manifest malformed, fpcres
# compiled it happily, the presence grep found "Common-Controls" because the
# string was there regardless, 10 lints passed and 4007 tests passed -- and the
# binary would not start at all:
#
#   "The application failed to start because its side-by-side configuration is
#    incorrect."
#
# So this reads RT_MANIFEST back OUT of the linked binary, parses it, and
# requires the dependency. It is the cheapest check that can tell a build which
# runs from a build which merely links, and it is the only one here that looks at
# the artifact rather than at its inputs.
# ---------------------------------------------------------------------------
function Assert-EmbeddedManifest
   {
   param([string] $ExePath)

   Add-Type -Namespace TR4W -Name Res -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern IntPtr LoadLibraryExW(string f, IntPtr h, uint flags);
[DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr FindResourceW(IntPtr h, IntPtr name, IntPtr type);
[DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr LoadResource(IntPtr h, IntPtr res);
[DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr LockResource(IntPtr d);
[DllImport("kernel32.dll", SetLastError=true)] public static extern uint SizeofResource(IntPtr h, IntPtr res);
[DllImport("kernel32.dll", SetLastError=true)] public static extern bool FreeLibrary(IntPtr h);
'@ -ErrorAction SilentlyContinue

   $LOAD_LIBRARY_AS_DATAFILE = 0x2
   $RT_MANIFEST              = 24
   $CREATEPROCESS_MANIFEST   = 1

   $h = [TR4W.Res]::LoadLibraryExW($ExePath, [IntPtr]::Zero, $LOAD_LIBRARY_AS_DATAFILE)
   if ($h -eq [IntPtr]::Zero)
      {
      # RETURN after every Fail. Fail currently exits, so these are redundant
      # today -- and that is exactly the assumption worth not making: the
      # no-manifest case below ran on past its Fail, dereferenced a null pointer
      # and then printed "manifest verified". A check that keeps going after
      # deciding it failed is worse than no check.
      Fail "could not open $ExePath to read its manifest"
      return
      }

   try
      {
      $r = [TR4W.Res]::FindResourceW($h, [IntPtr]$CREATEPROCESS_MANIFEST, [IntPtr]$RT_MANIFEST)
      if ($r -eq [IntPtr]::Zero)
         {
         Fail "$ExePath has no application manifest -- Win11.res did not link"
         return
         }

      $size = [TR4W.Res]::SizeofResource($h, $r)
      $ptr  = [TR4W.Res]::LockResource([TR4W.Res]::LoadResource($h, $r))
      $buf  = New-Object byte[] $size
      [Runtime.InteropServices.Marshal]::Copy($ptr, $buf, 0, $size)
      $xmlText = [Text.Encoding]::UTF8.GetString($buf)
      }
   finally
      {
      [void][TR4W.Res]::FreeLibrary($h)
      }

   try
      {
      [xml]$null = $xmlText
      }
   catch
      {
      Fail ("the manifest embedded in $ExePath is not well-formed XML: " +
            "$($_.Exception.Message) -- Windows will refuse to start it")
      return
      }

   if ($xmlText -notmatch 'Common-Controls')
      {
      Fail "the manifest embedded in $ExePath does not request Common-Controls v6 -- visual styles would be off"
      return
      }

   Write-Host "  manifest verified in the binary (parses, visual styles declared)"
   }

Assert-EmbeddedManifest -ExePath $appExe


if ($vi.FileVersion -notlike "$vMajor.$vMinor.$vBuild*")
   {
   # The stamp is the one thing a user can check without running anything, and
   # a silent mismatch here means the resource did not link.
   Fail "tr4w.exe reports $($vi.FileVersion) but Version.pas says $TR4W_VERSION"
   }

# ---------------------------------------------------------------------------
# Edit QSO field round-trip.
#
# The one gate that runs the BINARY rather than reading files. It puts a probe
# value through every input control of the Edit QSO form and fails if any does
# not come back unchanged -- the class of defect the lints structurally cannot
# see, and which cost a silently truncated callsign in the contest log
# (4f0339d4). Needs no contest and no settings; takes about a second.
# ---------------------------------------------------------------------------
Phase 'Edit QSO field round-trip'

# Piped through Write-Host so it interleaves with the rest of the build log:
# this script writes to the success stream and the build writes to the host,
# and unpiped the two arrive in the wrong order.
& (Join-Path $PSScriptRoot 'test\ui\Invoke-FieldCheck.ps1') -Exe $appExe |
   ForEach-Object { Write-Host $_ }
if ($LASTEXITCODE -ne 0)
   {
   Fail 'the Edit QSO field round-trip failed -- see the report above'
   }

# ---------------------------------------------------------------------------
# TR4WServer.
# ---------------------------------------------------------------------------
if ($SkipServer)
   {
   $serverExe = $null
   Write-Host ''
   Write-Host 'TR4WServer SKIPPED (-SkipServer).' -ForegroundColor Yellow
   Write-Host '  the multi-op server is NOT in this build; do not ship it.' -ForegroundColor Yellow
   # It said "pending its LCL conversion" from 2026-08-23 to 2026-08-29. There
   # was no conversion to pend on: the server had simply acquired a path to
   # Forms through TF -> uCrashLog, and the fix was to split uCrashLog.
   #
   # AND FROM 2026-09-06 TO 2026-09-28 IT SAID SOMETHING FALSE: that skipping
   # the server skipped "the only guard on the console/LCL boundary -- the
   # server's LCL-free search path". That search path stopped being LCL-free
   # the day tr4wserver became an LCL application. Get-SearchPaths.ps1 gives
   # the Server target src\ui\lcl and the LCL units, and says so in its own
   # header ("Server -- the SAME as App for the LCL, since 2026-09-06").
   #
   # So the guard does not exist and nothing replaced it. Nothing in this build
   # catches a unit that quietly grows a Forms dependency. That is worth
   # knowing, but it is not a cost of -SkipServer, and telling an operator it
   # is makes a real gap sound like a switch they chose.
   }
else
   {
   Phase 'TR4WServer'

   $serverExe = Join-Path $SERVER_DIR 'tr4wserver.exe'

   & (Join-Path $BUILD_DIR 'Build-Server.ps1') `
         -Fpc $tc.FpcExe -Laz $tc.LazDir `
         -OutExe $serverExe | Out-Host

   if ($LASTEXITCODE -ne 0) { Fail 'tr4wserver build failed' }
   if (-not (Test-Path $serverExe)) { Fail "tr4wserver binary missing at $serverExe" }

   Write-Host "  tr4wserver.exe ($([int]((Get-Item $serverExe).Length / 1KB)) KB)"
   }

# ---------------------------------------------------------------------------
# tr4wconvert.
#
# The standalone settings converter.  It is built HERE, as an ordinary stage,
# because the INSTALLER SHIPS IT and the message setup shows an upgrading
# operator names it.  Until 2026-09-19 nothing built it as part of a release,
# so target\tr4wconvert.exe existed only on a machine where somebody had run
# build\Build-Convert.ps1 by hand -- and a file that is present only by habit
# is a file the installer cannot depend on.
#
# Unconditional rather than gated on -BuildInstaller: it is a small console
# build, an operator building from source wants the tool in target\ too, and a
# stage that runs only sometimes is a stage that rots.
# ---------------------------------------------------------------------------
Phase 'tr4wconvert'

$convertExe = Join-Path $STAGE_DIR 'tr4wconvert.exe'

& (Join-Path $BUILD_DIR 'Build-Convert.ps1') `
      -Fpc $tc.FpcExe -Laz $tc.LazDir `
      -OutExe $convertExe | Out-Host

if ($LASTEXITCODE -ne 0) { Fail 'tr4wconvert build failed' }
if (-not (Test-Path $convertExe)) { Fail "tr4wconvert binary missing at $convertExe" }

Write-Host "  tr4wconvert.exe ($([int]((Get-Item $convertExe).Length / 1KB)) KB)"

# ---------------------------------------------------------------------------
# Installer.
# ---------------------------------------------------------------------------
if ($BuildInstaller)
   {
   Phase 'Installer'

   # The makensis step lives in build\Build-Installer.ps1 (one implementation,
   # also runnable against a scratch stage). The installer reads tr4w\target
   # itself and is named tr4w_setup_<v>-x64.exe.
   $installerArgs = @{
      Version = $TR4W_VERSION
      NsisBin = $NsisBin
   }
   if ($ExcludeSymbols)           { $installerArgs['ExcludeSymbols'] = $true }
   if ($InstallerOutDir -ne '')   { $installerArgs['OutDir'] = $InstallerOutDir }

   & (Join-Path $BUILD_DIR 'Build-Installer.ps1') @installerArgs | Out-Host
   if ($LASTEXITCODE -ne 0) { Fail 'NSIS installer build failed' }
   }

Write-Host ''
Write-Host "=== BUILD SUCCESSFUL -- TR4W $TR4W_VERSION ===" -ForegroundColor Green
Write-Host "  app    : $appExe"
if ($serverExe) { Write-Host "  server : $serverExe" }
else            { Write-Host '  server : SKIPPED (-SkipServer)' -ForegroundColor Yellow }
if ($SkipTests -or $SkipLints -or $SkipServer)
   {
   Write-Host '  NOTE   : gates were skipped -- not a shippable build.' -ForegroundColor Yellow
   }
exit 0
