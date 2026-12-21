# THAT AN /EXPORT WHOSE LOG CANNOT BE OPENED FAILS, SAYS WHY, AND TOUCHES NOTHING
# (issue 313) -- against the built program, because the fault was in the order of
# its startup and only a running program has one.
#
# On a full disk SQLite could not open the log. Startup went on, missed the
# callsign (it is IN the log), logged "No callsign specified!!" and ended with
# exit code 0 and no files: a script was told the export had worked.
#
# HOW THE OPEN IS MADE TO FAIL: a FOLDER stands where SQLite puts the log's
# write-ahead file (<log>.db-wal), so the log itself is never damaged and no disk
# is filled. The full disk itself is tools\gui_test's full-disk case.
#
# Everything is a scratch copy under build-out. No window opens.
#
#   powershell -File tr4w\test\Test-ExportLogWillNotOpen.ps1

[CmdletBinding()]
param([string]$Exe)

$ErrorActionPreference = 'Stop'

if (Get-Process tr4w* -ErrorAction SilentlyContinue) {
   Write-Output 'Test-ExportLogWillNotOpen: TR4W is running -- close it first.'
   exit 2
}

$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$launcher = Join-Path $PSScriptRoot 'Run-Headless.ps1'
$corpus = Join-Path $PSScriptRoot 'corpus'
$work = Join-Path $repo 'build-out\headless\log-will-not-open'
if (Test-Path $work) {
   Remove-Item -Recurse -Force $work -Confirm:$false
}
$programLog = Join-Path $repo 'tr4w\target\tr4w.log'
$script:failures = 0

function Assert-That {
   param([string]$Name, [bool]$Ok, [string]$Saw)
   if ($Ok) {
      Write-Output "  PASS  $Name"
   }
   else {
      Write-Output "  FAIL  $Name -- $Saw"
      $script:failures++
   }
}

function Get-Files {
   param([string]$Folder)
   Get-ChildItem $Folder -Recurse -File | Where-Object { $_.Name -notmatch '-wal$|-shm$' } |
      ForEach-Object { "$($_.Name) $((Get-FileHash $_.FullName).Hash)" } | Sort-Object
}

# StationCall: a station whose own settings hold a callsign gets past the
# missing-callsign check, so it needs its own case -- it could go on and export
# a log that was never opened over the good files.
function Test-Case {
   param([string]$Name, [string]$StationCall)

   Write-Output $Name
   $folder = Join-Path $work ($Name -replace '\W', '-')
   $contest = Join-Path $folder 'contest'
   New-Item -ItemType Directory -Force $contest, (Join-Path $folder 'settings') | Out-Null
   $log = Join-Path $contest 'SAMPLE.db'
   Copy-Item (Join-Path $corpus 'na_sprint_cw_2026_ny4i\log.db') $log
   $settings = Join-Path $folder 'settings\tr4w.json'
   $json = Get-Content (Join-Path $corpus 'settings\tr4w.json') -Raw | ConvertFrom-Json
   if ($StationCall) {
      $json.settings.My | Add-Member -Force -NotePropertyName Call -NotePropertyValue $StationCall
   }
   [IO.File]::WriteAllText($settings, ($json | ConvertTo-Json -Depth 30))

   $run = @('-NoProfile', '-File', $launcher)
   if ($Exe) {
      $run += @('-Exe', $Exe)
   }
   $run += @($log, '/EXPORT', '--settings', $settings)

   $said = & powershell @run | Out-String
   Assert-That 'the log exports while it can be opened (exit 0)' ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE. $said"
   $good = @(Get-Files $contest)
   Assert-That 'it wrote an ADIF and a Cabrillo' ($good.Count -eq 3) ($good -join '; ')

   Get-ChildItem $contest -File | Where-Object { $_.Name -match '-wal$|-shm$' } | Remove-Item -Force
   New-Item -ItemType Directory "$log-wal" | Out-Null
   $before = (Get-Content $programLog | Measure-Object).Count
   $said = & powershell @run | Out-String
   $code = $LASTEXITCODE
   $logged = (Get-Content $programLog | Select-Object -Skip $before) -join "`n"
   Assert-That 'an export whose log will not open exits 2' ($code -eq 2) "exit $code"
   $now = @(Get-Files $contest)
   Assert-That 'the earlier exports and the log are unchanged, and nothing is new' `
      (($now -join '|') -eq ($good -join '|')) ($now -join '; ')
   # The launcher wraps nothing, but Out-String may: compare without line breaks.
   $flat = $said -replace '\r?\n', ''
   Assert-That 'the caller is shown the log that would not open' ($flat.Contains($log)) $said
   Assert-That 'and the reason' ($flat -match 'could not be opened: \w+: .*\w') $said
   Assert-That 'and the program log says the same, not that a callsign is missing' `
      ($logged.Contains('could not be opened') -and $logged -notmatch 'No callsign') $logged
}

Test-Case -Name 'no callsign outside the log'
Test-Case -Name 'a callsign in the station settings' -StationCall 'W1AW'

if ($script:failures -gt 0) {
   Write-Output "Test-ExportLogWillNotOpen: $($script:failures) FAILED"
   exit 1
}
Write-Output 'Test-ExportLogWillNotOpen: all passed'
exit 0
