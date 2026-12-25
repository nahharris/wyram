$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pack = Join-Path $PSScriptRoot 'pack-plugin.ps1'
$names = @('test_profile', 'test_profile_addon')
$developmentBuild = Join-Path $root 'test\fixtures\plugins\test_profile\_build\dev'
$previousEnv = $env:MIX_ENV
$previousBuildPath = $env:MIX_BUILD_PATH
$previousStop = $env:WYRAM_TEST_PROFILE_STOP

# Puts a development archive where the production one belongs.
function Copy-DevelopmentArchive([string]$Name) {
  New-Item -ItemType Directory -Force -Path (Join-Path $root 'dist\prod') | Out-Null
  Copy-Item -LiteralPath (Join-Path $root "dist\$Name.wyrplug") -Destination (Join-Path $root "dist\prod\$Name.wyrplug") -Force
}

try {
  # Callers that name no profile get the development package at its usual path.
  foreach ($name in $names) { & $pack -Name $name }
  foreach ($name in $names) { Copy-DevelopmentArchive $name }

  # A production pack that stops must not leave the earlier archive where a release would pick it up.
  $env:WYRAM_TEST_PROFILE_STOP = '1'
  $stopped = $false
  try { & $pack -Name test_profile -Profile prod } catch { $stopped = $true }
  $env:WYRAM_TEST_PROFILE_STOP = $previousStop
  if (-not $stopped) { throw 'Production pack reported success for a build that stopped' }
  if (Test-Path -LiteralPath (Join-Path $root 'dist\prod\test_profile.wyrplug')) { throw 'Stopped production pack left a development archive in place' }
  Copy-DevelopmentArchive test_profile

  # The profile decides the build, even when the caller's environment names development and
  # a build folder that already holds development output.
  $env:MIX_ENV = 'dev'
  $env:MIX_BUILD_PATH = $developmentBuild
  foreach ($name in $names) { & $pack -Name $name -Profile prod }
  if ($env:MIX_ENV -ne 'dev' -or $env:MIX_BUILD_PATH -ne $developmentBuild) { throw 'Production pack changed the caller''s Mix settings' }

  elixir (Join-Path $PSScriptRoot 'test-plugin-profiles.exs') (Join-Path $root 'dist') (Join-Path $root 'dist\prod')
  if ($LASTEXITCODE -ne 0) { throw 'Plugin profile separation failed' }

  # Let the real loader verify both fingerprints and activate the shipped blocks.
  $previousData = $env:WYRAM_DATA_DIR
  $previousClient = $env:WYRAM_CLIENT
  try {
    $env:WYRAM_DATA_DIR = Join-Path $root ('.tools\profile-load\' + [guid]::NewGuid().ToString('N'))
    $env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
    $plugins = Join-Path $env:WYRAM_DATA_DIR 'plugins'
    New-Item -ItemType Directory -Path $plugins -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'dist\test_terrain.wyrplug') -Destination $plugins
    foreach ($name in $names) { Copy-Item -LiteralPath (Join-Path $root "dist\prod\$name.wyrplug") -Destination $plugins }
    mix run -e 'blocks = Wyram.Engine.PluginManager.blocks(); true = is_integer(blocks[~s(test_profile:ledger)]); true = is_integer(blocks[~s(test_profile_addon:stamp)]); false = Map.has_key?(blocks, ~s(test_profile:dev_scaffold))'
    if ($LASTEXITCODE) { throw 'Failed to start with the production plugin pair' }
  } finally {
    $env:WYRAM_DATA_DIR = $previousData
    $env:WYRAM_CLIENT = $previousClient
  }
} finally {
  $env:MIX_ENV = $previousEnv
  $env:MIX_BUILD_PATH = $previousBuildPath
  $env:WYRAM_TEST_PROFILE_STOP = $previousStop
}
