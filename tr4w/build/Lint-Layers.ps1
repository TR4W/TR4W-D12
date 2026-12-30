<#
.SYNOPSIS
   Fails the build when radio, contest or domain code comes to depend on the
   main window or on a window class, directly or through other units.

.DESCRIPTION
   WHY THIS EXISTS (issue 585). Taking the logger and the warning box out of
   MainUnit and TF cut the units that depend on the main window by nearly half.
   Nothing kept it that way: one name in one uses clause brings the whole
   dependency back, it compiles, and no test can see it.

   WHAT IS CHECKED.

   1. A unit in a guarded layer ($LAYERS) may not REACH MainUnit or a widget
      unit of the LCL ($WIDGET_UNITS) through any chain of uses clauses,
      interface or implementation. The units that still do are listed BY NAME in
      $ALLOWED, so that one cannot be swapped for another. A listed unit that no
      longer reaches either fails too: delete its row.

   2. The number of units under src, outside src\\ui, that name MainUnit THEMSELVES
      may not rise above $MAINUNIT_CEILING; when it falls, lower the ceiling.

   A radio that has something to say to the operator calls WarnOperator (see
   TRadioWarningProc in uFactoryRadioBase); the program shows it.

   HOW IT READS. Comments and strings are blanked by PascalSource.psm1 and every
   {$IFDEF} arm counts, so a dependency on one platform only is seen as well.
   The .lpr files are not read: a program names every unit by design.

   THE FLOORS. A lint that matched nothing must not pass: a built-in fixture must
   come out exact, and each layer and the whole tree have a least number of units.

   .\Lint-Layers.ps1             # the tree (Run-Lints passes the src directory)
   .\Lint-Layers.ps1 -SelfTest   # the fixture only
   .\Lint-Layers.ps1 -List       # every guarded unit that reaches, and its chain
#>
param(
   [string] $SourceDir,
   [switch] $SelfTest,
   [switch] $List
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'PascalSource.psm1') -Force
. (Join-Path $PSScriptRoot 'Get-ScanExclusions.ps1')   # Test-Tr4wScannable

if (-not $SourceDir) {
   $SourceDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'src'
}

# Folder under src -> the least number of units a real tree has there.
$LAYERS = @{
   'radioFactory'   = 100
   'contestFactory' = 200
   'domain'         = 5
}
$MIN_UNITS = 600

$WIDGET_UNITS = @('Forms', 'Controls', 'Dialogs', 'Graphics', 'StdCtrls',
                  'ExtCtrls', 'ComCtrls', 'Grids', 'Menus', 'Buttons')

# What each still needs, 2026-12-30: QuickDisplayError (LogWind) in the IC-9700 and
# TCI, Tree in HamLib, FCONTEST in the contest factory; the other two follow them.
$ALLOWED = @(
   'uRadioIcom9700',
   'uRadioTCI',
   'uRadioHamLibDirect',
   'uRadioHamLibOnly',       # through uRadioHamLibDirect
   'uRadioFactory',          # through uRadioIcom9700
   'uContestFactory'
)

$MAINUNIT_CEILING = 77

# Every unit a file names in its uses clauses.
function Get-UsedUnits
{
   param([string] $Path)

   $code = Get-PascalCodeOnlyText -Path $Path -BlankStrings
   $code = $code -replace '\{\$[^}]*\}', ' ' -replace '(?s)\(\*\$.*?\*\)', ' '
   $names = @{}
   foreach ($m in [regex]::Matches($code, '(?is)(?<![\w.&])uses\b(.*?);')) {
      # Commas may be missing between two {$IFDEF} arms, so take every name.
      foreach ($w in [regex]::Matches(($m.Groups[1].Value -replace "(?i)\bin\s+'[^']*'", ' '), '[A-Za-z_][\w.]*')) {
         $names[$w.Value.ToLowerInvariant()] = $true
      }
   }
   return @($names.Keys)
}

# Unit -> the next unit on its shortest way to a target. Walked backward from
# the targets, so the whole tree costs one pass.
function Get-ReachMap
{
   param([hashtable] $Uses, [string[]] $Targets)

   $usedBy = @{}
   foreach ($u in ($Uses.Keys | Sort-Object)) {
      foreach ($n in $Uses[$u]) {
         if (-not $usedBy.ContainsKey($n)) {
            $usedBy[$n] = New-Object System.Collections.ArrayList
         }
         [void] $usedBy[$n].Add($u)
      }
   }

   $next = @{}
   $queue = New-Object System.Collections.Queue
   foreach ($t in $Targets) {
      $queue.Enqueue($t.ToLowerInvariant())
   }
   while ($queue.Count -gt 0) {
      $n = $queue.Dequeue()
      if (-not $usedBy.ContainsKey($n)) { continue }
      foreach ($u in $usedBy[$n]) {
         if (-not $next.ContainsKey($u)) {
            $next[$u] = $n
            $queue.Enqueue($u)
         }
      }
   }
   return $next
}

function Get-Chain
{
   param([hashtable] $Next, [string[]] $Targets, [string] $Unit)

   $stop = @($Targets | ForEach-Object { $_.ToLowerInvariant() })
   $chain = @($Unit)
   $n = $Unit
   do {
      $n = $Next[$n]
      $chain += $n
   } while ($stop -notcontains $n)
   return ($chain -join ' -> ')
}

function Invoke-LayersSelfTest
{
   $dir = Join-Path ([IO.Path]::GetTempPath()) ('lint-layers-' + [Guid]::NewGuid().ToString('N'))
   [void] (New-Item -ItemType Directory -Path $dir)
   $bodies = @{
      'direct'    = "unit direct; interface uses SysUtils, Forms; implementation end."
      'indirect'  = "unit indirect; interface implementation uses {`$IFDEF UNIX} BaseUnix, {`$ENDIF} Middle; end."
      'middle'    = "unit middle; interface uses Direct in 'ui\direct.pas'; implementation end."
      'mainuser'  = "unit mainuser; interface uses`r`n   (* why *) MAINUNIT; implementation end."
      'onlysays'  = "unit onlysays; interface (* uses Forms; *) // uses Forms;`r`nconst s = 'uses Forms;'; implementation end."
      'clean'     = "unit clean; interface uses SysUtils, OnlySays; implementation end."
   }
   $expected = 'direct,indirect,mainuser,middle'
   try {
      $uses = @{}
      foreach ($k in $bodies.Keys) {
         $p = Join-Path $dir ($k + '.pas')
         [IO.File]::WriteAllText($p, $bodies[$k])
         $uses[$k] = Get-UsedUnits -Path $p
      }
   }
   finally {
      Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
   }
   $next = Get-ReachMap -Uses $uses -Targets @('MainUnit', 'Forms')
   $got = (@($next.Keys) | Sort-Object) -join ','
   if ($got -ne $expected) {
      Write-Host "  self-test: expected '$expected', got '$got'"
      return $false
   }
   $chain = Get-Chain -Next $next -Targets @('MainUnit', 'Forms') -Unit 'indirect'
   if ($chain -ne 'indirect -> middle -> direct -> forms') {
      Write-Host "  self-test: wrong chain '$chain'"
      return $false
   }
   return $true
}

if (-not (Invoke-LayersSelfTest)) {
   Write-Output 'Lint-Layers: SELF-TEST FAILED -- refusing to judge the tree.'
   exit 1
}
if ($SelfTest) {
   Write-Output 'Lint-Layers: self-test OK.'
   exit 0
}

if (-not (Test-Path -LiteralPath $SourceDir -PathType Container)) {
   Write-Output "Lint-Layers: source directory not found: $SourceDir"
   exit 1
}
$root = (Resolve-Path -LiteralPath $SourceDir).ProviderPath.TrimEnd('\', '/')

$uses = @{}
$folder = @{}
foreach ($f in (Get-TR4WPascalFiles -Root $root)) {
   if ($f.Extension -ine '.pas' -or -not (Test-Tr4wScannable $f.FullName)) { continue }
   $name = $f.BaseName.ToLowerInvariant()
   $uses[$name] = Get-UsedUnits -Path $f.FullName
   $folder[$name] = ($f.FullName.Substring($root.Length + 1) -split '[\\/]')[0]
}

$failures = New-Object System.Collections.ArrayList
if ($uses.Count -lt $MIN_UNITS -or -not $uses.ContainsKey('mainunit')) {
   Write-Output ("Lint-Layers: {0} unit(s) under '{1}' (floor {2}, MainUnit among them) -- wrong -SourceDir? Refusing to report a pass." -f $uses.Count, $root, $MIN_UNITS)
   exit 1
}

$targets = @('MainUnit') + $WIDGET_UNITS
$next = Get-ReachMap -Uses $uses -Targets $targets
$allowedNow = @($ALLOWED | ForEach-Object { $_.ToLowerInvariant() })
$summary = @()

foreach ($layer in ($LAYERS.Keys | Sort-Object)) {
   $members = @($folder.Keys | Where-Object { $folder[$_] -ieq $layer } | Sort-Object)
   if ($members.Count -lt $LAYERS[$layer]) {
      [void] $failures.Add(("  {0}: only {1} unit(s) found (floor {2})." -f $layer, $members.Count, $LAYERS[$layer]))
   }
   $reaching = @($members | Where-Object { $next.ContainsKey($_) })
   $summary += ('{0} {1} of {2}' -f $layer, $reaching.Count, $members.Count)
   foreach ($u in $reaching) {
      $text = '  {0}: {1}' -f $layer, (Get-Chain -Next $next -Targets $targets -Unit $u)
      if ($allowedNow -notcontains $u) {
         [void] $failures.Add($text)
      }
      elseif ($List) {
         Write-Output $text
      }
   }
}

foreach ($u in $allowedNow) {
   if (-not $next.ContainsKey($u) -or -not $folder.ContainsKey($u)) {
      [void] $failures.Add("  ${u}: no longer reaches a window -- delete its row in `$ALLOWED.")
   }
}

$direct = @($uses.Keys | Where-Object { $folder[$_] -ine 'ui' -and $uses[$_] -contains 'mainunit' }).Count
if ($direct -gt $MAINUNIT_CEILING) {
   [void] $failures.Add(("  {0} unit(s) name MainUnit; the ceiling is {1}. The logger is in uAppLogger, wsjtx in uWSJTX, showwarning in uWarningBox." -f $direct, $MAINUNIT_CEILING))
}
elseif ($direct -lt $MAINUNIT_CEILING) {
   [void] $failures.Add(("  {0} unit(s) name MainUnit; lower `$MAINUNIT_CEILING from {1}." -f $direct, $MAINUNIT_CEILING))
}

if ($failures.Count -gt 0) {
   $failures | ForEach-Object { Write-Output $_ }
   Write-Output 'Lint-Layers: a layer that must not know a window depends on one (issue 585).'
   Write-Output '  Report the condition and let the program show it; WarnOperator in uFactoryRadioBase is the example.'
   exit 1
}

Write-Output ('Lint-Layers: {0} units read; reaching a window: {1}; naming MainUnit: {2}. All as recorded.' -f $uses.Count, ($summary -join ', '), $direct)
exit 0
