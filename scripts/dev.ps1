param([ValidateSet('dev','perf')][string]$Profile = 'dev', [string]$World, [string]$Seed, [scriptblock]$Prepare)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'development-plugin.ps1')
& (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram
cargo build --manifest-path (Join-Path $root 'native\Cargo.toml') --profile $Profile --locked -p wyram_client
if ($LASTEXITCODE -ne 0) { throw 'Native client build failed' }
$data = if ($env:WYRAM_DATA_DIR) { $env:WYRAM_DATA_DIR } else { Join-Path $env:LOCALAPPDATA 'Wyram' }
$previousClient = $env:WYRAM_CLIENT
$previousProfile = $env:WYRAM_DEV_PROFILE
$previousErlOptions = $env:ELIXIR_ERL_OPTIONS
$previousWorld = $env:WYRAM_WORLD
$previousSeed = $env:WYRAM_SEED
$gameExitCode = 0
try {
  if ($World) { $env:WYRAM_WORLD = $World }
  if ($Seed) { $env:WYRAM_SEED = $Seed }
  # No BEAM console reader/break menu: the parent shell owns terminal input.
  $env:ELIXIR_ERL_OPTIONS = "$previousErlOptions -noinput +B d"
  $output = if ($Profile -eq 'dev') { 'debug' } else { $Profile }
  $env:WYRAM_DEV_PROFILE = if ($previousClient) { 'unknown' } else { $Profile }
  if (-not $env:WYRAM_CLIENT) { $env:WYRAM_CLIENT = Join-Path $root "native\target\$output\wyram_client.exe" }
  Invoke-WithDevelopmentPlugin -Package (Join-Path $root 'dist\wyram.wyrplug') -DataDirectory $data -Run {
    if ($Prepare) { & $Prepare }
    mix run scripts/run-game.exs
    $script:gameExitCode = $LASTEXITCODE
  }
} finally {
  $env:WYRAM_CLIENT = $previousClient
  $env:WYRAM_DEV_PROFILE = $previousProfile
  $env:ELIXIR_ERL_OPTIONS = $previousErlOptions
  $env:WYRAM_WORLD = $previousWorld
  $env:WYRAM_SEED = $previousSeed
}
if ($gameExitCode -ne 0) {
  [Console]::Error.WriteLine("Game exited with status $gameExitCode")
  exit $gameExitCode
}
