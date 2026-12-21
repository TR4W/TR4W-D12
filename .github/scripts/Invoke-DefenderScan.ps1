<#
.SYNOPSIS
   Scan the Windows release with Microsoft Defender: the installer, and every
   program and DLL inside it (issue 448).

.DESCRIPTION
   Defender quarantined tr4wconvert.exe from the published 5.1.16 installer. The
   VirusTotal step had passed that installer: it scans the installer as one file
   and blocks only at a threshold of engines. An operator's Defender sees the
   unpacked files, so this unpacks the installer and scans each of them.

   ONE DETECTION FAILS. There is no threshold: any detected file is one an
   operator would lose.

   IT FAILS CLOSED. MpCmdRun exits 2 for a detection AND for a file it could not
   open, so its words are read too. A file counts as clean only on exit 0 with
   "found no threats". A required program that is missing after unpacking fails:
   real-time protection may have taken it.

   -DisableRemediation reports and removes nothing, and ignores the machine's
   exclusion list, so an excluded build directory cannot hide a detection.

   A PASS IS NOT A PROMISE. It holds for these signatures on this day.

.PARAMETER InstallerPath
   The installer to check.
.PARAMETER SelfTest
   Prove that a detection fails the check, that a clean package passes and that a
   missing program fails. It uses the harmless EICAR test file, inside a zip, so
   that real-time protection does not take it first.
#>
[CmdletBinding()]
param(
   [string]$InstallerPath = '',
   [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

# What must be there after unpacking. Everything else that is unpacked is
# scanned as well, named here or not.
$REQUIRED = @('tr4w.exe', 'tr4wconvert.exe', 'server\tr4wserver.exe')

$MAX_SIGNATURE_AGE_DAYS = 3

function Find-MpCmdRun
   {
   $platform = Join-Path $env:ProgramData 'Microsoft\Windows Defender\Platform'
   $newest = Get-ChildItem -LiteralPath $platform -Directory -ErrorAction SilentlyContinue |
             Where-Object { ($_.Name -match '^[\d.]+-\d+$') -and
                            (Test-Path -LiteralPath (Join-Path $_.FullName 'MpCmdRun.exe')) } |
             Sort-Object { [version]($_.Name -replace '-', '.' -replace '^(\d+\.\d+\.\d+\.\d+)\..*$', '$1') } |
             Select-Object -Last 1
   if ($newest) { return (Join-Path $newest.FullName 'MpCmdRun.exe') }

   $inBox = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'
   if (Test-Path -LiteralPath $inBox) { return $inBox }
   throw 'MpCmdRun.exe was not found: Microsoft Defender is not on this machine.'
   }

function Find-SevenZip
   {
   $exe = Join-Path $env:ProgramFiles '7-Zip\7z.exe'
   if (Test-Path -LiteralPath $exe) { return $exe }
   throw "7-Zip is not at $exe; it is needed to unpack the installer."
   }

# ---------------------------------------------------------------------------
# Scan one file. Status is CLEAN, DETECTED or INCOMPLETE.
# ---------------------------------------------------------------------------
function Get-DefenderVerdict
   {
   param([string]$Scanner, [string]$File, [string]$Name)

   $status = 'INCOMPLETE'
   $threat = ''
   $sha = ''
   $text = ''
   # Here only: under 'Stop', Windows PowerShell turns a line that the scanner
   # writes to stderr into an exception, and the words would be lost.
   $ErrorActionPreference = 'Continue'
   try
      {
      $sha = (Get-FileHash -LiteralPath $File -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
      $text = (& $Scanner -Scan -ScanType 3 -File $File -DisableRemediation 2>&1) -join "`n"
      $code = $LASTEXITCODE
      $found = @([regex]::Matches($text, '(?m)^Threat\s+:\s*(.+?)\s*$') | ForEach-Object { $_.Groups[1].Value })
      if ($found.Count -gt 0)
         {
         $status = 'DETECTED'
         $threat = ($found | Select-Object -Unique) -join ', '
         }
      elseif (($code -eq 0) -and ($text -match 'found no threats'))
         {
         $status = 'CLEAN'
         }
      else
         {
         $threat = "scanner exit $code"
         }
      }
   catch
      {
      $threat = $_.Exception.Message
      }

   return [pscustomobject]@{ Name = $Name; Status = $status; Threat = $threat; Sha = $sha; Output = $text }
   }

# ---------------------------------------------------------------------------
# Scan a package and what is inside it. Returns the lines that say why it
# failed; none means that it passed.
# ---------------------------------------------------------------------------
function Test-Package
   {
   param([string]$Package, [string]$WorkDir, [string[]]$Required)

   $scanner = Find-MpCmdRun
   $failures = @()
   $unpacked = Join-Path $WorkDir 'unpacked'

   $out = & (Find-SevenZip) x $Package "-o$unpacked" -y
   if ($LASTEXITCODE -ne 0)
      {
      $out | Select-Object -Last 5 | ForEach-Object { Write-Host "  $_" }
      $failures += "INCOMPLETE  $(Split-Path $Package -Leaf): could not be unpacked completely (7-Zip exit $LASTEXITCODE)"
      }

   $results = @(Get-DefenderVerdict -Scanner $scanner -File $Package -Name (Split-Path $Package -Leaf))
   $seen = @()
   if (Test-Path -LiteralPath $unpacked)
      {
      $root = (Get-Item -LiteralPath $unpacked).FullName
      foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File))
         {
         $name = $f.FullName.Substring($root.Length + 1)
         $seen += $name
         if (($f.Extension -in '.exe', '.dll', '.zip') -or ($name -in $Required))
            {
            $results += Get-DefenderVerdict -Scanner $scanner -File $f.FullName -Name $name
            }
         }
      }

   foreach ($r in $results)
      {
      Write-Host ('  {0,-10}  {1}  {2}  {3}' -f $r.Status, $r.Sha, $r.Name, $r.Threat)
      if ($r.Status -ne 'CLEAN')
         {
         if ($r.Output) { Write-Host $r.Output }
         $failures += "$($r.Status)  $($r.Name): $($r.Threat)"
         }
      }
   foreach ($name in $Required)
      {
      if ($name -notin $seen)
         {
         $failures += "MISSING  $name is not among the unpacked files (real-time protection may have removed it)"
         }
      }
   return ,$failures
   }

function New-WorkDir
   {
   $root = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
   $dir = Join-Path $root ('tr4w-defender-' + [guid]::NewGuid().ToString('N'))
   New-Item -ItemType Directory -Path $dir | Out-Null
   return $dir
   }

function New-Zip
   {
   param([string]$Path, [hashtable]$Entries)

   Add-Type -AssemblyName System.IO.Compression
   $stream = New-Object System.IO.MemoryStream
   $zip = New-Object System.IO.Compression.ZipArchive($stream, [System.IO.Compression.ZipArchiveMode]::Create, $true)
   foreach ($name in $Entries.Keys)
      {
      $entry = $zip.CreateEntry($name).Open()
      $bytes = [byte[]]$Entries[$name]
      $entry.Write($bytes, 0, $bytes.Length)
      $entry.Dispose()
      }
   $zip.Dispose()
   [System.IO.File]::WriteAllBytes($Path, $stream.ToArray())
   $stream.Dispose()
   }

function Invoke-SelfTest
   {
   $dir = New-WorkDir
   $errors = @()
   try
      {
      # In two pieces, so that this script is not itself the test file.
      $eicar = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTI' + 'VIRUS-TEST-FILE!$H+H*'
      $inner = Join-Path $dir 'inner.zip'
      New-Zip -Path $inner -Entries @{ 'eicar.com' = [Text.Encoding]::ASCII.GetBytes($eicar) }
      $plain = [Text.Encoding]::ASCII.GetBytes('nothing to find here')

      $bad = Join-Path $dir 'bad.zip'
      New-Zip -Path $bad -Entries @{ 'good.exe' = $plain; 'planted.zip' = [IO.File]::ReadAllBytes($inner) }
      $good = Join-Path $dir 'good.zip'
      New-Zip -Path $good -Entries @{ 'good.exe' = $plain }

      Write-Host 'SELF-TEST: a package holding the EICAR test file'
      $f = Test-Package -Package $bad -WorkDir (Join-Path $dir 'a') -Required @('good.exe')
      if (-not ($f -match '^DETECTED  planted\.zip: .*EICAR')) { $errors += 'a planted detection was not reported by file and threat' }
      if ($f -match 'good\.exe') { $errors += 'the clean file beside it was reported too' }

      Write-Host 'SELF-TEST: a clean package'
      $f = Test-Package -Package $good -WorkDir (Join-Path $dir 'b') -Required @('good.exe')
      if ($f.Count -ne 0) { $errors += "a clean package failed: $($f -join '; ')" }

      Write-Host 'SELF-TEST: a package with a required program missing'
      $f = Test-Package -Package $good -WorkDir (Join-Path $dir 'c') -Required @('good.exe', 'gone.exe')
      if (-not ($f -match '^MISSING  gone\.exe')) { $errors += 'a missing program was not reported' }

      Write-Host 'SELF-TEST: a file that cannot be opened'
      $v = Get-DefenderVerdict -Scanner (Find-MpCmdRun) -File (Join-Path $dir 'nofile.exe') -Name 'nofile.exe'
      if ($v.Status -ne 'INCOMPLETE') { $errors += "an unreadable file was $($v.Status)" }
      }
   finally
      {
      Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
      }

   if ($errors.Count -gt 0)
      {
      $errors | ForEach-Object { Write-Host "::error::Defender check self-test: $_" }
      exit 1
      }
   Write-Host 'SELF-TEST PASSED.'
   }

# ---------------------------------------------------------------------------

if ($SelfTest)
   {
   Invoke-SelfTest
   exit 0
   }

if (-not (Test-Path -LiteralPath $InstallerPath -PathType Leaf))
   {
   Write-Host "::error::No installer at '$InstallerPath'."
   exit 1
   }

# Newest signatures: an operator's Defender will have them. A failed update is
# tolerated only while the ones here are recent.
& (Find-MpCmdRun) -SignatureUpdate | Out-Host
$state = Get-MpComputerStatus
Write-Host ("Defender: signatures {0} ({1:u}), engine {2}, real-time protection {3}" -f
            $state.AntivirusSignatureVersion, $state.AntivirusSignatureLastUpdated,
            $state.AMEngineVersion, $state.RealTimeProtectionEnabled)
if (-not $state.AntivirusEnabled)
   {
   Write-Host '::error::Microsoft Defender Antivirus is off on this machine, so nothing was checked.'
   exit 1
   }
if ($state.AntivirusSignatureLastUpdated -lt (Get-Date).AddDays(-$MAX_SIGNATURE_AGE_DAYS))
   {
   Write-Host "::error::The Defender signatures are more than $MAX_SIGNATURE_AGE_DAYS days old and could not be updated."
   exit 1
   }

$work = New-WorkDir
try
   {
   $failures = Test-Package -Package (Get-Item -LiteralPath $InstallerPath).FullName -WorkDir $work -Required $REQUIRED
   }
finally
   {
   Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
   }

if ($failures.Count -gt 0)
   {
   $failures | ForEach-Object { Write-Host "::error::Defender check: $_" }
   exit 1
   }
Write-Host 'Defender found nothing in the installer or in the files inside it.'
exit 0
