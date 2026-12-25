$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'package-hash.ps1')
$original = @{}
foreach ($key in 'MIX_ENV', 'MIX_BUILD_PATH') {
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

  # The staged executable must be this build's release client.
  $releaseHash = Get-PackageFileHash (Join-Path $root 'native\target\release\wyram_client.exe')
  $shippedHash = Get-PackageFileHash (Join-Path $stage 'wyram_client.exe')
  if ($releaseHash -cne $shippedHash) { throw 'The package must contain the release client' }
  elixir scripts/audit-package.exs $stage
  if ($LASTEXITCODE -ne 0) { throw 'Release isolation audit failed' }
  & (Join-Path $PSScriptRoot 'test-package.ps1') -Package $stage
} finally {
  foreach ($key in $original.Keys) { [Environment]::SetEnvironmentVariable($key, $original[$key]) }
  Pop-Location
}
