<#
.SYNOPSIS
  Stops when tr4w\target\TRMASTER.DTA is too old to release.

.DESCRIPTION
  Every package carries the tracked TRMASTER.DTA (the installer, the tarballs, the app bundle
  and the file beside them). The release build runs this first, so a release cannot go out
  with an old one. The date is the VERyyyymmdd call that the build of the file writes into it.

.PARAMETER MaxDays
  The oldest age that may be released, in days.

.EXAMPLE
  pwsh -File tr4w\build\Assert-FreshTrmaster.ps1
#>
param(
   [string] $File = (Join-Path $PSScriptRoot '..\target\TRMASTER.DTA'),
   [int] $MaxDays = 7
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $File).ProviderPath)
$text = [System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($bytes)
$newest = [regex]::Matches($text, 'VER(20\d{6})') |
   ForEach-Object { $_.Groups[1].Value } | Sort-Object | Select-Object -Last 1
if (-not $newest)
   {
   Write-Output "TRMASTER.DTA has no VERyyyymmdd call, so its age is unknown: $File"
   exit 1
   }

$made = [datetime]::ParseExact($newest, 'yyyyMMdd', [cultureinfo]::InvariantCulture)
$age = ([datetime]::UtcNow.Date - $made).Days
if ($age -gt $MaxDays)
   {
   Write-Output "TRMASTER.DTA is $age days old ($newest); a release takes one of at most $MaxDays days."
   Write-Output 'Run tr4w\tools\trmaster\build_trmaster.cmd, copy the result to tr4w\target\TRMASTER.DTA,'
   Write-Output 'commit it, and tag again.'
   exit 1
   }

Write-Output "TRMASTER.DTA is from $newest ($age day(s) old) -- OK"
exit 0
