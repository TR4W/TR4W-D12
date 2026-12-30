# Invoke-Native.ps1 -- run a program and take its stdout and stderr together.
#
# UNDER WINDOWS POWERSHELL 5.1, WITH $ErrorActionPreference = 'Stop', THE FIRST
# LINE A PROGRAM WRITES TO STDERR ENDS THE SCRIPT when that stream is redirected
# (2>&1), before the exit code is looked at, and the line need not be an error
# (issue 588). PowerShell 7 does not do this, so it shows only on a machine that
# runs the script with powershell.exe.
#
# So a build script does not write "2>&1" after a program itself. It writes:
#
#    $output = Invoke-Tr4wNative { & $fpc @arguments }
#    if ($LASTEXITCODE -ne 0) { ... }
#
# THE EXIT CODE IS THE JUDGE, as before: $LASTEXITCODE is global and is the
# program's. The preference is changed for this call only, by scope. Every line
# comes back as text, as it arrives, so the output can be piped and streamed.
#
# Dot-sourced by Find-Toolchain.ps1, which every build script uses.

function Invoke-Tr4wNative([scriptblock] $Command)
   {
   $ErrorActionPreference = 'Continue'
   & $Command 2>&1 | ForEach-Object { "$_" }
   }
