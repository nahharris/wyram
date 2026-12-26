param([string]$Output, [string]$Plugin, [ValidateSet('flight','woodland')][string]$Scene = 'flight')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Output) { $Output = Join-Path $root ('bench\results\world-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.json') }
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw 'Choose a new output path; existing results are preserved' }
$run = Join-Path $root ('.tools\world-run\' + [guid]::NewGuid().ToString('N'))
$names = @('WYRAM_DATA_DIR','WYRAM_CLIENT','WYRAM_CLIENT_METRICS','WYRAM_WORLD_RUN_OUTPUT','WYRAM_NEAR_VIEW_RADIUS','WYRAM_DISTANT_RINGS','WYRAM_SEED','WYRAM_WORLD','WYRAM_GAME_PLUGIN','WYRAM_CONTROL_PORT','WYRAM_FRUSTUM_CULLING','WYRAM_CHUNK_PROTOCOL','WYRAM_MESH_UPLOAD_LIMIT','ELIXIR_ERL_OPTIONS')
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
Push-Location $root
try {
  if (-not $Plugin) {
    & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram
    $Plugin = Join-Path $root 'dist\wyram.wyrplug'
  }
  cargo build --manifest-path native/Cargo.toml --profile perf --locked -p wyram_client
  if ($LASTEXITCODE -ne 0) { throw 'Native client build failed' }
  mix compile
  if ($LASTEXITCODE -ne 0) { throw 'Engine build failed' }
  New-Item -ItemType Directory -Force -Path (Join-Path $run 'plugins') | Out-Null
  Copy-Item -LiteralPath $Plugin -Destination (Join-Path $run 'plugins\wyram.wyrplug')
  # Frames that wait for the screen would hide how long they take.
  [IO.File]::WriteAllText((Join-Path $run 'client.json'), '{"vsync": false}')
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
  $env:WYRAM_DATA_DIR = $run
  $env:WYRAM_CLIENT = Join-Path $root 'native\target\perf\wyram_client.exe'
  $env:WYRAM_CLIENT_METRICS = Join-Path $run 'frames.jsonl'
  $env:WYRAM_WORLD_RUN_OUTPUT = $Output
  $env:ELIXIR_ERL_OPTIONS = '-noinput +B d'
  mix run --no-start --no-compile bench/world_route.exs $Scene.ToLowerInvariant()
  if ($LASTEXITCODE -ne 0) { throw 'World run failed' }
} finally {
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process') }
  Pop-Location
}
