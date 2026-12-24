# THE BUILD LOOKS WHETHER TR4W IS OPEN, SO THAT NOBODY IS ASKED (NY4I, 2026-12-24:
# "let build script be your trigger"). Agents asked him dozens of times whether
# TR4W was closed; now they start the build, and it says so when it is not.
#
# Dot-source it, then:   if (-not (Test-Tr4wClosed 'Build-App')) { exit 3 }
#
# EXIT CODE 3 IS "TR4W IS OPEN" and nothing else, and nothing was touched: call it
# before anything is deleted. A linker cannot replace a running program, and it
# says so only after a full compile, with the old units already gone.
#
# tr4w_fpc is the one the toolbar starts; tr4w is target's, which the test runners
# start too. Matched exactly: not tr4wserver, not tr4w_unit_tests. The bash runners
# (corpus, ADIF round trip, contest matrix) have test\tr4w-not-running.sh.

function Test-Tr4wClosed
   {
   param([Parameter(Mandatory)] [string] $Who)

   $open = @(Get-Process -Name 'tr4w', 'tr4w_fpc' -ErrorAction SilentlyContinue)
   if ($open.Count -eq 0) { return $true }

   Write-Host ''
   Write-Host "${Who}: TR4W IS OPEN -- nothing was built or changed."
   foreach ($p in $open)
      {
      $since = ''
      try { $since = ", since $($p.StartTime.ToString('HH:mm'))" } catch { }
      Write-Host "        $($p.ProcessName).exe (pid $($p.Id)$since) $($p.Path)"
      }
   Write-Host '        Close TR4W, then run this again.'
   return $false
   }
