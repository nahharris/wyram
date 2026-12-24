param([int]$Samples = 200, [string]$Output)
$ErrorActionPreference = 'Stop'
if ($Samples -lt 40 -or $Samples -gt 5000) { throw 'Samples must be between 40 and 5000' }
$root = Split-Path -Parent $PSScriptRoot
$env:WYRAM_BENCH_SAMPLES = [string]$Samples
$env:WYRAM_BENCH_OUTPUT = if ($Output) { [IO.Path]::GetFullPath($Output) } else { $null }
Push-Location $root
try {
  # The engine doesn't start, so no game data is opened.
  mix run --no-start bench/abilities.exs
  if ($LASTEXITCODE -ne 0) { throw 'Benchmark failed' }
} finally { Pop-Location }
