$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$original = @{}
foreach ($key in 'MIX_ENV','MIX_BUILD_PATH','WYRAM_DATA_DIR','WYRAM_CLIENT','WYRAM_CONTROL_PORT','WYRAM_CLIENT_METRICS','WYRAM_NEAR_VIEW_RADIUS','WYRAM_DISTANT_RINGS','WYRAM_REALMS_CHECK') {
  $original[$key] = [Environment]::GetEnvironmentVariable($key)
}
Push-Location $root
try {
  $env:MIX_BUILD_PATH = $null
  & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram -Profile prod

  # Ask Cargo for this build's icon output. Other profiles can leave stale copies.
  $clientAssets = cargo build --manifest-path native/Cargo.toml --release --locked -p wyram_client --message-format=json-render-diagnostics |
    ForEach-Object { ConvertFrom-Json -InputObject $_ } |
    Where-Object { $_.reason -eq 'build-script-executed' -and $_.package_id -like '*/wyram_client#*' } |
    Select-Object -ExpandProperty out_dir
  if ($LASTEXITCODE -ne 0) { throw 'Native release build failed' }
  if (-not $clientAssets) { throw 'Missing native client icon output' }
  cargo test --manifest-path native/Cargo.toml -p wyram_client --release --locked --test diagnostics
  if ($LASTEXITCODE -ne 0) { throw 'Native release isolation failed' }

  $env:MIX_ENV = 'prod'
  mix deps.get --only prod
  if ($LASTEXITCODE -ne 0) { throw 'Production dependency fetch failed' }
  mix release --overwrite
  if ($LASTEXITCODE -ne 0) { throw 'Engine release failed' }

  $stage = Join-Path $root 'dist\windows'
  $resolvedRoot = [IO.Path]::GetFullPath($root)
  $resolvedStage = [IO.Path]::GetFullPath($stage)
  if (-not $resolvedStage.StartsWith($resolvedRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Package stage escapes the workspace'
  }
  if (Test-Path -LiteralPath $resolvedStage) { Remove-Item -LiteralPath $resolvedStage -Recurse -Force }
  New-Item -ItemType Directory -Force -Path (Join-Path $stage 'plugins') | Out-Null
  Copy-Item -LiteralPath (Join-Path $root 'native\target\release\wyram_client.exe') -Destination $stage -Force
  Copy-Item -LiteralPath "$clientAssets\wyram.ico", "$clientAssets\wyram.png" -Destination $stage
  Copy-Item -LiteralPath (Join-Path $root 'dist\prod\wyram.wyrplug') -Destination (Join-Path $stage 'plugins') -Force
  Copy-Item -LiteralPath (Join-Path $root 'LICENSE') -Destination $stage -Force
  Copy-Item -LiteralPath (Join-Path $root 'native/crates/wyram_client/fonts/OFL.txt') -Destination (Join-Path $stage 'FONT-LICENSE.txt') -Force
  Copy-Item -LiteralPath (Join-Path $root '_build\prod\rel\wyram') -Destination (Join-Path $stage 'engine') -Recurse -Force
  Copy-Item -LiteralPath (Join-Path $root 'scripts\run-packaged.ps1') -Destination (Join-Path $stage 'run.ps1') -Force

  elixir scripts/audit-package.exs $stage
  if ($LASTEXITCODE -ne 0) { throw 'Release isolation audit failed' }

  $env:WYRAM_DATA_DIR = Join-Path $root ('dist\release-smoke\' + [guid]::NewGuid().ToString('N'))
  $env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
  $env:WYRAM_CONTROL_PORT = '0'
  $env:WYRAM_CLIENT_METRICS = Join-Path $env:WYRAM_DATA_DIR 'capture.jsonl'
  $env:WYRAM_NEAR_VIEW_RADIUS = '3'
  $env:WYRAM_DISTANT_RINGS = '4'
  New-Item -ItemType Directory -Force -Path (Join-Path $env:WYRAM_DATA_DIR 'plugins') | Out-Null
  Copy-Item -LiteralPath (Join-Path $stage 'plugins\wyram.wyrplug') -Destination (Join-Path $env:WYRAM_DATA_DIR 'plugins\wyram.wyrplug') -Force
  # The batch file drops exclamation marks from the code.
  $env:WYRAM_REALMS_CHECK = Join-Path $PSScriptRoot 'test-realms.exs'
  & (Join-Path $stage 'engine\bin\wyram.bat') eval 'Application.ensure_all_started(:wyram_engine); false = List.keymember?(Supervisor.which_children(Wyram.Engine.Supervisor), Wyram.Engine.Control, 0); false = Code.ensure_loaded?(Wyram.Engine.Control); false = Code.ensure_loaded?(Wyram.Engine.Trace); 11 = Wyram.Engine.ChunkStream.view_radius(); 3 = Wyram.Engine.DistantTerrain.ring_count(11); false = File.exists?(Path.join(Wyram.Engine.Paths.data_dir(), ~s(control.json))); config = Wyram.Engine.PluginManager.worldgen(); true = config.height == 2048 and config.sea_level == 0; {low, high} = Wyram.Engine.World.generation().bounds; true = {low, high} == {-1024, 1023}; stone = Map.get(Wyram.Engine.PluginManager.blocks(), ~s(wyram:stone)); true = Wyram.Engine.World.get_block(0, low, 0) == Map.get(Wyram.Engine.PluginManager.blocks(), ~s(wyram:dark_rock)); true = byte_size(Wyram.Engine.ChunkData.full(Wyram.Engine.World.get_chunk(0, -64, 0).data)) == 8192; 0 = Wyram.Engine.World.get_block(0, high, 0); {:ok, _} = Wyram.Engine.World.set_block(0, high, 0, stone); {:ok, _} = Wyram.Engine.World.set_block(0, low, 0, 0); true = Wyram.Engine.World.get_block(0, high, 0) == stone; 0 = Wyram.Engine.World.get_block(0, low, 0); {:error, :out_of_world} = Wyram.Engine.World.set_block(0, high + 1, 0, stone); {:error, :out_of_world} = Wyram.Engine.World.set_block(0, low - 1, 0, stone); :ok = Wyram.Engine.World.save(); Code.require_file(System.get_env(~s(WYRAM_REALMS_CHECK)))'
  if ($LASTEXITCODE -ne 0) { throw 'Packaged release smoke test failed' }
} finally {
  foreach ($key in $original.Keys) { [Environment]::SetEnvironmentVariable($key, $original[$key]) }
  Pop-Location
}
