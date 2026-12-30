# The game suite holds everything that needs the engine and the client together.
param([ValidateSet('all', 'engine', 'game', 'native')][string]$Suite = 'all')
$ErrorActionPreference = 'Stop'

$engine = $Suite -in 'all', 'engine'
$game = $Suite -in 'all', 'game'
$root = Split-Path -Parent $PSScriptRoot
if ($engine) {
  $testData = Join-Path $root ('.tools\test-run\' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path (Join-Path $testData 'plugins') | Out-Null
  & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name test_terrain
  & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name test_addon
  & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name test_creature
}
if ($engine -or $game) { & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram }
if ($engine) {
  & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name example
  & (Join-Path $PSScriptRoot 'test-plugin-archive.ps1')
  & (Join-Path $PSScriptRoot 'test-plugin-profiles.ps1')
  & (Join-Path $PSScriptRoot 'test-dev-plugin.ps1')
}

if ($game) {
  & (Join-Path $PSScriptRoot 'test-dev-agent.ps1')
  & (Join-Path $PSScriptRoot 'test-control-adapters.ps1')
  # Both clients must be built before the 240s startup waits. Perf opens a copy
  # of the dev session's save, so keep both sessions in this checkout.
  & (Join-Path $PSScriptRoot 'test-dev-profile.ps1')
  & (Join-Path $PSScriptRoot 'test-dev-exit.ps1')
  & (Join-Path $PSScriptRoot 'test-agent-session.ps1')
}

if ($engine) {
  & (Join-Path $PSScriptRoot 'test-playground.ps1')
  Copy-Item -LiteralPath (Join-Path $root 'dist\test_terrain.wyrplug') -Destination (Join-Path $testData 'plugins\test_terrain.wyrplug') -Force
  Copy-Item -LiteralPath (Join-Path $root 'dist\test_addon.wyrplug') -Destination (Join-Path $testData 'plugins\test_addon.wyrplug') -Force
  & (Join-Path $PSScriptRoot 'test-plugin-upgrade.ps1')
}

if ($game) { & (Join-Path $PSScriptRoot 'test-wyram-smoke.ps1') }

if ($engine) {
  & (Join-Path $PSScriptRoot 'test-submerged.ps1')
  & (Join-Path $PSScriptRoot 'test-plugin-ability.ps1')
  $env:WYRAM_DATA_DIR = $testData
  $env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
  mix test
  if ($LASTEXITCODE -ne 0) { throw 'ExUnit failed' }
}

if ($Suite -in 'all', 'native') {
  cargo test --manifest-path native/Cargo.toml --workspace --locked
  if ($LASTEXITCODE -ne 0) { throw 'Rust tests failed' }
}

if ($engine) {
  & (Join-Path $PSScriptRoot 'test-benchmark.ps1')
  elixir (Join-Path $PSScriptRoot 'test-soak.exs')
  if ($LASTEXITCODE) { throw 'Soak checks failed' }
  pwsh -NoProfile -File (Join-Path $PSScriptRoot 'test-matched-judge.ps1')
  if ($LASTEXITCODE) { throw 'Matched comparison checks failed' }
}

if ($game) {
  cargo run --manifest-path native/Cargo.toml -p wyram_client --locked -- --validate-models .tools/character-models.json
  if ($LASTEXITCODE -ne 0) { throw 'Original character model import failed' }
}
