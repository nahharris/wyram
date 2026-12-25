param(
  [ValidateSet('minimal','summary','deep')][string]$Level = 'summary',
  [ValidateRange(0,100)][int]$Warmup = 1,
  [ValidateRange(1,1000)][int]$Samples = 3,
  [Parameter(Mandatory=$true)][string]$Output,
  [ValidateSet('scene','soak')][string]$Scenario = 'scene'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw 'Choose a new evidence path' }
$run = Join-Path $root ('.tools\scenes\' + [guid]::NewGuid().ToString('N'))
$names = @('WYRAM_DATA_DIR','WYRAM_CLIENT','WYRAM_CLIENT_METRICS','WYRAM_CLIENT_EVENTS','WYRAM_STACKS','WYRAM_CONTROL_PORT','WYRAM_GAME_PLUGIN','WYRAM_WORLD','WYRAM_SEED','WYRAM_NEAR_VIEW_RADIUS','WYRAM_DISTANT_RINGS','WYRAM_FRUSTUM_CULLING','WYRAM_CHUNK_PROTOCOL','WYRAM_MESH_UPLOAD_LIMIT','ELIXIR_ERL_OPTIONS')
$previous = @{}
Push-Location $root
try {
  foreach ($name in $names) {
    $previous[$name] = [Environment]::GetEnvironmentVariable($name)
    Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
  }
  mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File scripts/pack-plugin.ps1 -Name wyram
  if ($LASTEXITCODE) { throw 'Plugin build failed' }
  mise exec -- cargo build --manifest-path native/Cargo.toml --profile perf --locked -p wyram_client
  if ($LASTEXITCODE) { throw 'Native build failed' }
  New-Item -ItemType Directory -Force -Path (Join-Path $run 'plugins'),(Split-Path -Parent $Output) | Out-Null
  Copy-Item -LiteralPath 'dist\wyram.wyrplug' -Destination (Join-Path $run 'plugins')
  [IO.File]::WriteAllText((Join-Path $run 'client.json'), '{"vsync":false}')
  $env:WYRAM_DATA_DIR = $run
  $env:WYRAM_CLIENT = Join-Path $root 'native\target\perf\wyram_client.exe'
  $env:WYRAM_CLIENT_METRICS = Join-Path $run 'frames.jsonl'
  if ($Level -ne 'minimal') { $env:WYRAM_CLIENT_EVENTS = Join-Path $run 'events.jsonl' }
  if ($Level -eq 'deep') { $env:WYRAM_STACKS = Join-Path $run 'stacks.jsonl' }
  $env:WYRAM_NEAR_VIEW_RADIUS = '3'
  $env:WYRAM_DISTANT_RINGS = '3'
  $env:WYRAM_SEED = '2026'
  $env:ELIXIR_ERL_OPTIONS = '-noinput +B d'
  mise exec -- mix run --no-start bench/scene.exs $Scenario $Level $Warmup $Samples $Output
  if ($LASTEXITCODE) { throw "Scene did not complete. Raw data remains in $run" }
} finally {
  Pop-Location
  foreach ($name in $previous.Keys) {
    if ($null -eq $previous[$name]) { Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue }
    else { [Environment]::SetEnvironmentVariable($name,$previous[$name],'Process') }
  }
}
