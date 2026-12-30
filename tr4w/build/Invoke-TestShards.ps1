# Runs the unit-test suite divided among several processes. Dot-source it;
# Build-Tests.ps1 is the caller.
#
# WHY SEVERAL PROCESSES. About two thirds of the suite's wall time is waiting on
# timeouts, sockets and threads (373 s of wall for 131 s of CPU, 2026-12-29), so
# the waits can overlap.
#
# EACH PROCESS GETS ITS OWN COPY OF THE TEST DIRECTORY, test\shard-<n>: suites
# write beside the exe (ParamStr(0)), and ..\..\target still resolves from there.
#
# THE RANGES ARE FIXED, each a contiguous run of the registration order that
# starts at a named suite. Some suites use what an earlier one loaded, and a
# missing dependency does not have to fail: it can leave a test judging less,
# which only the assertion total shows. So a boundary must not move when a suite
# is added. A six-way split was tried and failed (ColumnWidthStore took an access
# violation without what came before it). MOVE OR ADD A START only after
# comparing PASSED: with a -Jobs 1 run of the same build.
#
# IT FAILS CLOSED: a process that exits non-zero or prints no summary, or a
# suite total that differs from what the program lists, fails the run.

. (Join-Path $PSScriptRoot 'Invoke-Parallel.ps1')

# The first suite of the second and each later range; the first range starts at
# the top. Balanced from the timings of 2026-12-29 (about a quarter each).
$script:Tr4wRangeStarts = @('ExternalLoggerSocket', 'ExternalLoggerEditorLayout', 'PstRotatorUdp')

# $Names divided at those suites. A start that is not listed (renamed, removed
# or out of order) leaves fewer ranges than there are starts, which the caller
# refuses.
function Split-Tr4wSuites
   {
   param([string[]] $Names)

   $ranges = @()
   $current = @()
   $next = 0
   foreach ($name in $Names)
      {
      if (($next -lt $script:Tr4wRangeStarts.Count) -and ($name -eq $script:Tr4wRangeStarts[$next]))
         {
         $ranges += ,$current
         $current = @()
         $next++
         }
      $current += $name
      }
   $ranges += ,$current
   return ,$ranges
   }

# Returns Output (every process's lines, process by process, then one combined
# summary), ExitCode, which is 0 only if every suite ran and passed, and
# Processes (Name, Output, ExitCode, Log) for a caller that judges each one.
# -Heaptrc is the checked build: its exit code 203 with no failed test is left to
# that caller (Test-HeaptrcRun), which knows whether the heap error was real.
function Invoke-Tr4wTestShards
   {
   param(
      [Parameter(Mandatory = $true)][string] $Exe,
      # Processes running at once; the ranges are the same whatever it is.
      [Parameter(Mandatory = $true)][int]    $AtOnce,
      [Parameter(Mandatory = $true)][string] $LogDir,
      [switch] $Heaptrc
   )

   $unit = Split-Path $Exe -Parent
   $testRoot = Split-Path $unit -Parent
   $exeName = Split-Path $Exe -Leaf

   $listed = @(& $Exe --list | ForEach-Object { "$_" })
   $listRc = $LASTEXITCODE
   $names = @($listed | Where-Object { $_ -like 'SUITE *' } | ForEach-Object { $_.Substring(6) })
   if (($listRc -ne 0) -or ($names.Count -eq 0))
      {
      return [pscustomobject]@{ Output = @($listed + "[FAIL] the test program listed no suites (exit $listRc)"); ExitCode = 1; Processes = @() }
      }

   $ranges = Split-Tr4wSuites -Names $names
   if ($ranges.Count -ne $script:Tr4wRangeStarts.Count + 1)
      {
      $why = "[FAIL] a range start in Invoke-TestShards.ps1 is not a suite the program lists, in this order: " + ($script:Tr4wRangeStarts -join ', ')
      return [pscustomobject]@{ Output = @($why); ExitCode = 1; Processes = @() }
      }
   Write-Host ("  {0} suites in {1} processes, {2} at once" -f $names.Count, $ranges.Count, [Math]::Min($AtOnce, $ranges.Count))

   if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
   Remove-Item -Path (Join-Path $LogDir 'process-*.log') -Force -ErrorAction SilentlyContinue
   $dirs = @()
   $output = New-Object System.Collections.Generic.List[string]
   $processes = @()
   $broken = $false
   $passed = 0
   $failed = 0
   $ran = 0
   try
      {
      $jobs = @()
      for ($i = 0; $i -lt $ranges.Count; $i++)
         {
         $dir = Join-Path $testRoot "shard-$i"
         if (Test-Path $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
         New-Item -ItemType Directory -Path $dir | Out-Null
         $dirs += $dir
         Copy-Item -LiteralPath $Exe -Destination $dir
         Copy-Item -Path (Join-Path $unit '*.dll') -Destination $dir
         Copy-Item -LiteralPath (Join-Path $unit 'fixtures') -Destination $dir -Recurse
         $jobs += @{
            Name             = "test process $($i + 1)"
            FilePath         = Join-Path $dir $exeName
            Arguments        = @($ranges[$i] -join ',')
            WorkingDirectory = $dir
         }
         }

      $results = @(Invoke-Tr4wParallel -Jobs $jobs -Throttle $AtOnce -Heartbeat)
      for ($i = 0; $i -lt $results.Count; $i++)
         {
         $result = $results[$i]
         $range = $ranges[$i]
         $lines = $result.Output
         $log = Join-Path $LogDir "process-$($i + 1).log"
         [IO.File]::WriteAllLines($log, [string[]] $lines, [Text.Encoding]::Default)
         $processes += [pscustomobject]@{ Name = $result.Name; Output = [string[]] $lines; ExitCode = $result.ExitCode; Log = $log }
         $heading = "$($result.Name) of $($results.Count): $($range[0]) .. $($range[-1]), $([int]$result.Seconds) s"
         Write-Host "  $heading"
         $output.Add("=== $heading ===")
         $output.AddRange([string[]] $lines)

         # -match on the array, not a pipeline: that costs seconds.
         $summary = @($lines -match '^PASSED: \d+\s+FAILED: \d+') | Select-String '^PASSED: (\d+)\s+FAILED: (\d+)' | Select-Object -Last 1
         $count = @($lines -match '^SUITES: \d+') | Select-String '^SUITES: (\d+)' | Select-Object -Last 1
         $heapOnly = $Heaptrc -and ($result.ExitCode -eq 203) -and $summary -and ($summary.Matches[0].Groups[2].Value -eq '0')
         if ($summary -and $count)
            {
            $passed += [int] $summary.Matches[0].Groups[1].Value
            $failed += [int] $summary.Matches[0].Groups[2].Value
            $ran += [int] $count.Matches[0].Groups[1].Value
            }
         if ((-not $summary) -or (-not $count) -or (($result.ExitCode -ne 0) -and (-not $heapOnly)))
            {
            $broken = $true
            $last = $lines | Select-String '^--- (.+) ---$' | Select-Object -Last 1
            $where = if ($last) { $last.Matches[0].Groups[1].Value } else { '(none started)' }
            $why = if (-not $summary) { 'no summary' } else { 'tests failed' }
            $output.Add("[FAIL] $($result.Name): exit $($result.ExitCode), $why; last suite started: $where")
            }
         }
      }
   finally
      {
      foreach ($dir in $dirs)
         {
         # What a suite leaves beside the exe for a person to read (a dump to
         # re-freeze a fixture from) goes where a serial run leaves it.
         Copy-Item -Path (Join-Path $dir '*.txt') -Destination $unit -Force -ErrorAction SilentlyContinue
         Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
         }
      }

   if ($ran -ne $names.Count)
      {
      $broken = $true
      $output.Add("[FAIL] $ran suites reported, but the program lists $($names.Count)")
      }
   $output.Add("SUITES: $ran")
   $output.Add("PASSED: $passed  FAILED: $failed")
   $exitCode = if ($broken -or ($failed -gt 0)) { 1 } else { 0 }
   return [pscustomobject]@{ Output = $output.ToArray(); ExitCode = $exitCode; Processes = $processes }
   }
