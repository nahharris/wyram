#requires -Version 7
# Judges an existing experiment again from its raw files, by the rules it was recorded with.
param([Parameter(Mandatory=$true)][string]$Directory, [string]$Output)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'matched-lib.ps1')
$verdict = Get-MatchedVerdict ([IO.Path]::GetFullPath($Directory))
Write-MatchedSummary $verdict
if ($Output) {
  $Output = [IO.Path]::GetFullPath($Output)
  if (Test-Path -LiteralPath $Output) { throw 'Choose a new output path; existing verdicts are preserved' }
  Write-MatchedJson $Output $verdict
}
exit (Get-MatchedExitCode $verdict.verdict)
