# Runs external programs several at a time and hands the results back in the
# order they were given. Dot-source it. ONE copy, for Run-Lints and Build-Bench.
#
# Each job gets its own process and its own output files, so nothing interleaves,
# and a report reads the same however the jobs happened to finish.

# How many at once. 0 asks for the default: TR4W_BUILD_JOBS if set, else half the
# logical processors, which leaves headroom on a PC somebody is using. 1 is the
# serial switch for diagnosis.
function Get-Tr4wJobCount
   {
   param([int] $Requested = 0)

   if ($Requested -gt 0) { return $Requested }
   $fromEnv = 0
   if ([int]::TryParse($env:TR4W_BUILD_JOBS, [ref] $fromEnv) -and ($fromEnv -gt 0)) { return $fromEnv }
   return [Math]::Max(1, [int][Math]::Floor([Environment]::ProcessorCount / 2))
   }

# Windows PowerShell joins -ArgumentList with spaces and quotes nothing, so an
# argument holding a space has to be quoted here.
function ConvertTo-Tr4wArgument
   {
   param([string] $Value)

   if (($Value -ne '') -and ($Value -notmatch '[\s"]')) { return $Value }
   $escaped = $Value -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1'
   return '"' + $escaped + '"'
   }

# $Jobs: hashtables with Name, FilePath, Arguments and optionally
# WorkingDirectory. Returns one object per job, in that order: Name, ExitCode,
# Output (standard output, then standard error) and Seconds. A job that could not
# be started has ExitCode -1 and says why, so it can never read as a pass.
# -Heartbeat prints, each minute, what is still running and the last line each
# has written: a long silent run looks like a hang, and one was cancelled for it.
function Invoke-Tr4wParallel
   {
   param(
      [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]] $Jobs,
      [int] $Throttle = 0,
      [switch] $Heartbeat
   )

   $limit = Get-Tr4wJobCount -Requested $Throttle
   $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ('tr4w-parallel-' + [Guid]::NewGuid().ToString('N'))
   New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

   $states = @()
   foreach ($job in $Jobs)
      {
      $index = $states.Count
      $states += [pscustomobject]@{
         Job      = $job
         Proc     = $null
         Done     = $false
         ExitCode = -1
         Seconds  = 0.0
         Failure  = ''
         OutFile  = Join-Path $tmpDir "$index-out.txt"
         ErrFile  = Join-Path $tmpDir "$index-err.txt"
         Clock    = $null
      }
      }

   try
      {
      $next = 0
      $running = @()
      $clock = [System.Diagnostics.Stopwatch]::StartNew()
      $nextBeat = 60
      while (($next -lt $states.Count) -or ($running.Count -gt 0))
         {
         while (($next -lt $states.Count) -and ($running.Count -lt $limit))
            {
            $state = $states[$next]
            $next++
            $start = @{
               FilePath               = $state.Job.FilePath
               ArgumentList           = @($state.Job.Arguments | ForEach-Object { ConvertTo-Tr4wArgument $_ })
               NoNewWindow            = $true
               PassThru               = $true
               RedirectStandardOutput = $state.OutFile
               RedirectStandardError  = $state.ErrFile
            }
            if ($state.Job.WorkingDirectory) { $start.WorkingDirectory = $state.Job.WorkingDirectory }
            try
               {
               $state.Clock = [System.Diagnostics.Stopwatch]::StartNew()
               $state.Proc = Start-Process @start
               # TOUCH .Handle, or ExitCode reads back EMPTY under Windows
               # PowerShell 5.1, which releases the handle when the child exits.
               $null = $state.Proc.Handle
               $running += $state
               }
            catch
               {
               $state.Done = $true
               $state.Failure = "could not start $($state.Job.FilePath): $($_.Exception.Message)"
               }
            }

         if ($running.Count -gt 0)
            {
            $null = $running[0].Proc.WaitForExit(100)
            foreach ($state in $running)
               {
               if ($state.Proc.HasExited)
                  {
                  $state.Proc.WaitForExit()
                  $state.ExitCode = $state.Proc.ExitCode
                  $state.Seconds = $state.Clock.Elapsed.TotalSeconds
                  $state.Done = $true
                  }
               }
            $running = @($running | Where-Object { -not $_.Done })
            }

         if ($Heartbeat -and ($clock.Elapsed.TotalSeconds -ge $nextBeat))
            {
            $nextBeat += 60
            foreach ($state in $running)
               {
               $last = "$(Get-Content -LiteralPath $state.OutFile -Tail 1 -ErrorAction SilentlyContinue)"
               if ($last.Length -gt 80) { $last = $last.Substring(0, 80) }
               Write-Host ("  ... {0:N0} min, {1} still running; now: {2}" -f $clock.Elapsed.TotalMinutes, $state.Job.Name, $last)
               }
            }
         }

      foreach ($state in $states)
         {
         $output = @()
         foreach ($file in @($state.OutFile, $state.ErrFile))
            {
            if (Test-Path -LiteralPath $file)
               {
               # NOT Get-Content, which takes about a minute over the unit
               # suite's 800,000 lines. Default is the encoding it read with.
               $output += [IO.File]::ReadAllLines($file, [Text.Encoding]::Default)
               }
            }
         if ($state.Failure -ne '') { $output += $state.Failure }
         [pscustomobject]@{
            Name     = $state.Job.Name
            ExitCode = $state.ExitCode
            Output   = $output
            Seconds  = $state.Seconds
         }
         }
      }
   finally
      {
      # An interrupted run must not leave its children running.
      foreach ($state in $states)
         {
         if (($null -ne $state.Proc) -and (-not $state.Proc.HasExited))
            {
            Stop-Process -Id $state.Proc.Id -Force -ErrorAction SilentlyContinue
            }
         }
      Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
      }
   }
