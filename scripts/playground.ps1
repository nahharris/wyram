param([ValidateSet('dev','perf')][string]$Profile = 'dev', [string]$Course, [switch]$Reset)
$ErrorActionPreference = 'Stop'
$normal = if ($env:WYRAM_DATA_DIR) { $env:WYRAM_DATA_DIR } else { Join-Path $env:LOCALAPPDATA 'Wyram' }
# A data directory of its own keeps normal worlds and installed plugins out of reach.
$data = Join-Path $normal 'playground'
New-Item -ItemType Directory -Force -Path $data | Out-Null
$settings = Join-Path $normal 'client.json'
if ((Test-Path -LiteralPath $settings) -and -not (Test-Path -LiteralPath (Join-Path $data 'client.json'))) {
  Copy-Item -LiteralPath $settings -Destination $data
}
$options = @()
if ($Course) { $options += '--course', $Course }
if ($Reset) { $options += '--reset' }
$previousData = $env:WYRAM_DATA_DIR
$global:LASTEXITCODE = 0
try {
  $env:WYRAM_DATA_DIR = $data
  & (Join-Path $PSScriptRoot 'dev.ps1') -Profile $Profile -World playground -Prepare {
    mix run --no-start scripts/prepare-playground.exs @options
    if ($LASTEXITCODE -ne 0) { throw 'The playground could not be prepared' }
  }
} finally { $env:WYRAM_DATA_DIR = $previousData }
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
