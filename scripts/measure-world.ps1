# Measures repeated construction, liquid flow, drainage and demolition across a region
# boundary, without a renderer. Outcomes are verified in every cycle; a run that fails
# verification writes no result. Run after `mise run setup`.
param(
  [ValidateSet('minimal','summary','deep')][string]$Level = 'summary',
  [ValidateRange(0, 1000)][int]$Warmup = 1,
  [ValidateRange(1, 1000)][int]$Samples = 5,
  [Parameter(Mandatory=$true)][string]$Output,
  [ValidateRange(1, 6)][int]$Lanes = 4,
  [ValidateRange(100, 600000)][int]$TimeoutMs = 30000,
  [string]$Plugin
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not [IO.Path]::IsPathRooted($Output)) { throw 'Output must be an absolute path' }
$Output = [IO.Path]::GetFullPath($Output)
if ((Test-Path -LiteralPath $Output) -or (Test-Path -LiteralPath "$Output.partial")) { throw 'Choose a new output path' }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Output) | Out-Null
$runs = Join-Path $root '.tools\world-updates'
$run = Join-Path $runs ([guid]::NewGuid().ToString('N'))
$names = @('PATH','WYRAM_DATA_DIR','WYRAM_CLIENT','WYRAM_CLIENT_METRICS','WYRAM_SEED','WYRAM_WORLD','WYRAM_GAME_PLUGIN','WYRAM_CONTROL_PORT','ELIXIR_ERL_OPTIONS',
  'WYRAM_WORLD_UPDATES_OUTPUT','WYRAM_WORLD_UPDATES_LEVEL','WYRAM_WORLD_UPDATES_WARMUP','WYRAM_WORLD_UPDATES_SAMPLES','WYRAM_WORLD_UPDATES_LANES','WYRAM_WORLD_UPDATES_TIMEOUT_MS','WYRAM_WORLD_UPDATES_PLUGIN_SHA256')
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
Push-Location $root
try {
  if (-not $Plugin) {
    mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/pack-plugin.ps1 -Name wyram
    if ($LASTEXITCODE -ne 0) { throw 'Plugin packaging failed' }
    $Plugin = Join-Path $root 'dist\wyram.wyrplug'
  }
  # Every run gets its own data folder, so no world, save or setting is shared.
  New-Item -ItemType Directory -Force -Path (Join-Path $run 'plugins') | Out-Null
  Copy-Item -LiteralPath $Plugin -Destination (Join-Path $run 'plugins\wyram.wyrplug')
  foreach ($name in $names) { if ($name -ne 'PATH') { Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue } }
  $env:WYRAM_DATA_DIR = $run
  $env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
  $env:WYRAM_SEED = '174'
  $env:WYRAM_WORLD_UPDATES_OUTPUT = $Output
  $env:WYRAM_WORLD_UPDATES_LEVEL = $Level
  $env:WYRAM_WORLD_UPDATES_WARMUP = [string]$Warmup
  $env:WYRAM_WORLD_UPDATES_SAMPLES = [string]$Samples
  $env:WYRAM_WORLD_UPDATES_LANES = [string]$Lanes
  $env:WYRAM_WORLD_UPDATES_TIMEOUT_MS = [string]$TimeoutMs
  $env:WYRAM_WORLD_UPDATES_PLUGIN_SHA256 = (Get-FileHash -LiteralPath $Plugin -Algorithm SHA256).Hash.ToLowerInvariant()
  mise exec -- mix run bench/world_updates.exs
  if ($LASTEXITCODE -ne 0) { throw 'World update run failed verification or did not finish; no result was written' }
  if (-not (Test-Path -LiteralPath $Output -PathType Leaf)) { throw 'World update run wrote no result' }
  # The world is generated game data: it is kept only when a run fails, for diagnosis.
  $folder = [IO.Path]::GetFullPath($run)
  if ($folder.StartsWith([IO.Path]::GetFullPath($runs) + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    Remove-Item -LiteralPath $folder -Recurse -Force
  }
} finally {
  foreach ($name in $names) {
    if ($null -eq $previous[$name]) { Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue }
    else { [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process') }
  }
  Pop-Location
}
