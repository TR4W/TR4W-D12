# Gates the build on every .lfm being streamable by the LCL.
#
# WHY A COMPILED CHECKER, when every other lint here is pure PowerShell.
#
# The question this asks -- "does this class publish this property, and is this
# a legal value for it" -- is answered correctly only by the RTTI the streaming
# loader itself consults.  A published property can be inherited through several
# ancestors, so grepping a class's own `published` block gives wrong answers in
# both directions.  So the checker is an FPC program that links the LCL and asks
# GetPropInfo / GetEnumValue, which makes it agree with the loader by
# construction rather than by care.  Source: build\lintlfm\lintlfm.lpr.
#
# WHAT IT CATCHES.  The FMX -> LCL port carries form resources between two
# component libraries whose properties only mostly overlap, and LCL streaming
# ABORTS AT THE FIRST BAD PROPERTY -- so a file with five defects costs five
# build-run-crash cycles, each one surfacing as a bare RTE 217 with no class and
# no message.  Worse, the IDE's "Fix LFM" dialog offers to REMOVE what it cannot
# resolve, which silently discards meaning (TRadioButton.GroupName is the live
# example: the LCL groups radio buttons by PARENT, so removing it fuses
# independent groups into one).
#
# FAILS CLOSED.  If FPC or the LCL units are missing this reports and exits
# non-zero rather than passing quietly -- a lint that cannot run must not look
# like a lint that found nothing.  Lint-RadioRegistry once reported
# "0 registrations, no collisions" and PASSED; that is the mistake being avoided.
#
#   powershell -File tr4w\build\Lint-LFMProperties.ps1 -SourceDir tr4w\src
#   powershell -File tr4w\build\Lint-LFMProperties.ps1 -SourceDir tr4w\src -Rebuild

param(
   # EMPTY means DISCOVER, via Find-Toolchain.ps1 -- the same discovery every
   # other script here uses.  These used to default to C:\FPC\3.2.2\... and
   # C:\Lazarus, which is the one hardcoded toolchain that survived the move to
   # Find-Toolchain, and it hid on any machine that happens to have those paths.
   # It was found by building on a clean box whose only Pascal install is
   # Lazarus, whose FPC lives at C:\lazarus\fpc\3.2.2: every other lint
   # passed, the app and the tests built, and this one lint failed -- so the
   # whole build failed on a machine that was correctly set up.
   [string] $SourceDir = (Join-Path $PSScriptRoot '..\src'),
   [string] $Fpc       = '',
   [string] $Laz       = '',
   [switch] $Rebuild,
   # Runs the checker against built-in fixtures instead of the tree. Extending
   # this lint means extending these -- see the header of Invoke-SelfTest.
   [switch] $SelfTest
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Get-ScanExclusions.ps1')   # Test-Tr4wScannable -- IDE backup dirs are not source
. (Join-Path $PSScriptRoot 'Get-StagingDir.ps1')       # the Windows target, named once
$Cpu = $script:Tr4wCpu
$Os  = $script:Tr4wOs

# Resolve before anything uses them.  A caller may still pin either one, and a
# pin is honoured exactly as Find-Toolchain honours FPC_HOME / LAZARUS_DIR.
if ((-not $Fpc) -or (-not $Laz))
   {
   . (Join-Path $PSScriptRoot 'Find-Toolchain.ps1')
   $tc = Find-Tr4wToolchain -Fpc $Fpc -Laz $Laz -Quiet
   if ($null -eq $tc)
      {
      Write-Host "Lint-LFMProperties: no FPC + Lazarus able to target $Cpu-$Os." -ForegroundColor Red
      Write-Host '  Find-Toolchain printed every path it tried. This lint needs FPC and the'
      Write-Host '  LCL to answer the question at all -- see the header.'
      exit 2
      }
   if (-not $Fpc) { $Fpc = $tc.FpcExe }
   if (-not $Laz) { $Laz = $tc.LazDir }
   }

$toolSrc = Join-Path $PSScriptRoot 'lintlfm\lintlfm.lpr'
$toolOut = Join-Path $PSScriptRoot 'lintlfm\units'
$toolExe = Join-Path $toolOut 'lintlfm.exe'

$forms = @()

if (-not $SelfTest)
   {
   if (-not (Test-Path -LiteralPath $SourceDir))
      {
      Write-Host "Lint-LFMProperties: source directory not found: $SourceDir" -ForegroundColor Red
      exit 2
      }

   $forms = @(Get-ChildItem -LiteralPath $SourceDir -Recurse -Filter '*.lfm' -File | Where-Object { Test-Tr4wScannable $_.FullName })

   # A FLOOR, not just a pass/fail.  Zero .lfm files means the search moved or the
   # port finished, and either way "checked nothing, all good" is a lie.
   if ($forms.Count -eq 0)
      {
      Write-Host "Lint-LFMProperties: no .lfm files found under $SourceDir -- refusing to pass." -ForegroundColor Red
      Write-Host "  If the LCL forms moved, update this lint. If they are gone, delete it."
      exit 1
      }
   }

# Rebuild when the source is newer than the binary, so an edit to the checker
# cannot be masked by a stale exe.
$needBuild = $Rebuild -or
             (-not (Test-Path -LiteralPath $toolExe)) -or
             ((Get-Item -LiteralPath $toolSrc).LastWriteTime -gt
              (Get-Item -LiteralPath $toolExe).LastWriteTime)

if ($needBuild)
   {
   if (-not (Test-Path -LiteralPath $Fpc))
      {
      Write-Host "Lint-LFMProperties: FPC not found at $Fpc" -ForegroundColor Red
      Write-Host "  This lint needs FPC + the LCL to answer the question at all -- see the header."
      exit 2
      }

   $lclUnits = Join-Path $Laz "lcl\units\$Cpu-$Os"
   if (-not (Test-Path -LiteralPath $lclUnits))
      {
      Write-Host "Lint-LFMProperties: no LCL units for $Cpu-$Os at $lclUnits" -ForegroundColor Red
      exit 2
      }

   if (-not (Test-Path -LiteralPath $toolOut))
      {
      New-Item -ItemType Directory -Path $toolOut | Out-Null
      }

   $paths = @(
      $lclUnits
      Join-Path $lclUnits 'win32'
      Join-Path $Laz "components\lazutils\lib\$Cpu-$Os"
      Join-Path $Laz "packager\units\$Cpu-$Os"
      # TDateTimePicker: Lazarus prebuilds datetimectrls for x86_64 only, so
      # this is the source dir and FPC compiles it here -- the same line
      # Get-SearchPaths adds for the app.
      Join-Path $Laz "components\datetimectrls"
      # TR4W'S OWN CONTROLS.  A form may legitimately use a class this tree
      # DEFINES -- TElementPanel is the main window's status readout -- and
      # the checker cannot resolve a class it cannot link.  Source, not units:
      # these are compiled here, the same way datetimectrls above is.
      Join-Path $PSScriptRoot "..\src\ui\lcl"
      # AFTER ui\lcl, as in Get-SearchPaths: a ui\lcl unit may use a
      # platform helper kept out of the ui files (uInputCaptionWin32 ->
      # uStaticDialogCodeWindows, issue 278). Only what is named is compiled.
      Join-Path $PSScriptRoot "..\src"
   )

   $args = @("-M`delphi", "-P$Cpu", "-T$Os", '-B', "-FU$toolOut", "-o$toolExe")
   foreach ($p in $paths)
      {
      $args += "-Fu$p"
      }
   $args += $toolSrc

   Push-Location (Split-Path $toolSrc -Parent)
   try
      {
      $out = & $Fpc @args 2>&1
      $rc  = $LASTEXITCODE
      }
   finally
      {
      Pop-Location
      }

   if ($rc -ne 0)
      {
      Write-Host 'Lint-LFMProperties: the checker itself failed to build.' -ForegroundColor Red
      $out | Select-String 'Error:|Fatal:' | Select-Object -First 10 |
         ForEach-Object { Write-Host "  $($_.Line.Trim())" }
      exit 2
      }
   }

# ---------------------------------------------------------------- self test --
#
# WHY THERE ARE FIXTURES AT ALL, as of 2026-09-24.  This lint reported the
# commit that broke Preferences clean -- 46 files, 8140 properties, 676 values,
# 0 unstreamable -- because it value-checked only UNDOTTED properties, and the
# bad value was `AnchorSideRight.Side = asrLeft`.  A guard that passes what the
# real loader rejects is worse than no guard, because it is believed.
#
# `shipped_broken` is that exact shape.  Every rule this checker grows gets a
# fixture here, pass AND fail, so the same class of blind spot cannot come back
# silently.

if ($SelfTest)
   {
   $fixtures = @(
      # Legal: the real member names, and a dotted value that IS checked now.
      @{ Name = 'clean'; Expect = 0; Body = @'
object Form1: TForm
  Caption = 'Fixture'
  object btnApply: TButton
    AnchorSideRight.Control = Owner
    AnchorSideRight.Side = asrBottom
    Anchors = [akTop, akRight]
    Font.Style = [fsBold]
    Caption = 'Apply'
  end
end
'@ },

      # THE 5.0.20 DEFECT.  asrLeft and asrRight are CONSTANTS in controls.pp
      # (asrLeft = asrTop), not members of TAnchorSideReference, so an .lfm --
      # which streams an enum by NAME -- cannot carry them.
      @{ Name = 'shipped_broken'; Expect = 2; Body = @'
object Form1: TForm
  Caption = 'Fixture'
  object btnOK: TButton
    AnchorSideRight.Control = btnApply
    AnchorSideRight.Side = asrLeft
    Caption = 'OK'
  end
  object btnApply: TButton
    AnchorSideRight.Control = Owner
    AnchorSideRight.Side = asrRight
    Caption = 'Apply'
  end
end
'@ },

      # The FMX-ism this lint was written for: a real property name, the other
      # library's spelling of the value.
      @{ Name = 'bad_plain_enum'; Expect = 1; Body = @'
object Form1: TForm
  object pnlA: TPanel
    Align = Left
  end
end
'@ },

      # A mistyped ROOT name still fails hard.
      @{ Name = 'bad_root_name'; Expect = 1; Body = @'
object Form1: TForm
  object edtA: TEdit
    Captionn = 'typo'
  end
end
'@ },

      # PUBLISHED BY OUR LAZARUS, NOT BY THE 3.0 THAT UBUNTU 24.04 SHIPS.
      @{ Name = 'not_on_lazarus_3'; Expect = 1; Body = @'
object Form1: TForm
  object grdA: TStringGrid
    FocusRectVisible = False
  end
  object grdB: TDrawGrid
    FocusRectVisible = False
  end
end
'@ },

      # NOT EVERY SUB-NAME IS RTTI.  TStrings publishes no `Strings`; the name
      # comes from DefineProperties and the loader knows it.  Reporting this
      # would be the false positive the checker refuses to make, so it must
      # stay silent -- this fixture is what stopped the first version of the
      # dotted check from failing uPanadapterForm.
      @{ Name = 'defined_property'; Expect = 0; Body = @'
object Form1: TForm
  object cboA: TComboBox
    Items.Strings = (
      'one'
      'two'
    )
  end
end
'@ }
   )

   $tmp = Join-Path ([IO.Path]::GetTempPath()) ("lintlfm-selftest-" + [Guid]::NewGuid().ToString('N'))
   New-Item -ItemType Directory -Path $tmp | Out-Null
   $failed = 0
   try
      {
      foreach ($f in $fixtures)
         {
         $path = Join-Path $tmp ($f.Name + '.lfm')
         [IO.File]::WriteAllText($path, ($f.Body -replace "`r?`n", "`r`n"))
         $out = & $toolExe $path 2>&1
         $bad = -1
         $out | ForEach-Object {
            if ($_ -match 'values checked, (\d+) unstreamable') { $bad = [int]$Matches[1] }
         }
         if ($bad -ne $f.Expect)
            {
            Write-Host ("SELFTEST FAIL {0}: expected {1}, got {2}" -f $f.Name, $f.Expect, $bad) -ForegroundColor Red
            $out | ForEach-Object { Write-Host "   $_" }
            $failed++
            }
         else
            {
            Write-Host ("SELFTEST ok   {0} ({1} unstreamable)" -f $f.Name, $bad)
            }
         }
      }
   finally
      {
      Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
      }

   if ($failed -gt 0)
      {
      Write-Host "Lint-LFMProperties SELFTEST: $failed fixture(s) failed." -ForegroundColor Red
      exit 1
      }
   Write-Host ("Lint-LFMProperties SELFTEST: all {0} fixtures behaved as documented." -f $fixtures.Count)
   exit 0
   }

$result = & $toolExe @($forms.FullName) 2>&1
$rc = $LASTEXITCODE

$result | ForEach-Object { Write-Host $_ }

if ($rc -ne 0)
   {
   Write-Host ''
   Write-Host 'Lint-LFMProperties: the LCL cannot stream the above.' -ForegroundColor Red
   Write-Host 'Streaming aborts at the FIRST bad property, so expect more once these are fixed.'
   Write-Host 'Do NOT use the IDE''s "Fix LFM -> Remove all invalid properties" -- it discards'
   Write-Host 'meaning (TRadioButton.GroupName is grouping, not decoration).'
   exit 1
   }

exit 0
