param([ValidateSet('dev', 'perf')][string[]]$Profiles = @('dev', 'perf'))
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$previousData = $env:WYRAM_DATA_DIR
$previousClient = $env:WYRAM_CLIENT
$previousErlOptions = $env:ELIXIR_ERL_OPTIONS
$previousWorld = $env:WYRAM_WORLD
$previousSeed = $env:WYRAM_SEED
$mixExecutable = (Get-Command mix -CommandType Application | Select-Object -First 1).Source
$probe = [pscustomobject]@{Calls=0}
function mix {
  if ($args.Count -eq 2 -and $args[0] -eq 'run' -and $args[1] -eq 'scripts/run-game.exs') {
    # Exercise real packaging/build/staging, replacing only the indefinite game run.
    if ($env:WYRAM_CLIENT -ne $expectedClient) { throw 'Launcher selected the wrong native profile' }
    if (-not (Test-Path -LiteralPath $expectedPlugin)) { throw 'Launcher did not stage the plugin' }
    if ([string]$env:WYRAM_WORLD -ne $expectedWorld -or [string]$env:WYRAM_SEED -ne $expectedSeed) { throw 'Launcher did not select the requested world' }
    if ($env:ELIXIR_ERL_OPTIONS -notmatch '(^|\s)-noinput($|\s)') { throw 'Launcher enabled the BEAM terminal reader' }
    if ($env:ELIXIR_ERL_OPTIONS -notmatch '\+B\s+d($|\s)') { throw 'Launcher enabled the BEAM break menu' }
    $probe.Calls += 1
    $global:LASTEXITCODE = 0
  } else { & $mixExecutable @args }
}
try {
  $env:WYRAM_WORLD = $null
  $env:WYRAM_SEED = $null
  $expectedWorld = 'mountains'
  $expectedSeed = '41'
  foreach ($profile in $Profiles) {
    $env:WYRAM_DATA_DIR = Join-Path $root ('.tools\dev-profile-test\' + [guid]::NewGuid().ToString('N'))
    $env:WYRAM_CLIENT = $null
    $probe.Calls = 0
    $output = if ($profile -eq 'dev') { 'debug' } else { 'perf' }
    $expectedClient = Join-Path $root "native\target\$output\wyram_client.exe"
    $expectedPlugin = Join-Path $env:WYRAM_DATA_DIR 'plugins\wyram.wyrplug'
    & (Join-Path $PSScriptRoot 'dev.ps1') -Profile $profile -World mountains -Seed 41
    if (Test-Path -LiteralPath $expectedPlugin) { throw 'Launcher left the staged plugin installed' }
    if ($env:WYRAM_WORLD -or $env:WYRAM_SEED) { throw 'Launcher did not restore the world selection' }
    if ($env:WYRAM_CLIENT) { throw 'Launcher did not restore the client environment' }
    if ($env:ELIXIR_ERL_OPTIONS -ne $previousErlOptions) { throw 'Launcher did not restore Erlang options' }
    if ($probe.Calls -ne 1) { throw 'Launcher did not invoke the game exactly once' }
  }
  if ($Profiles -contains 'dev') {
    $expectedWorld = ''
    $expectedSeed = ''
    $env:WYRAM_CLIENT = 'C:\missing\custom-client.exe'
    $expectedClient = $env:WYRAM_CLIENT
    $probe.Calls = 0
    & (Join-Path $PSScriptRoot 'dev.ps1') -Profile dev
    if ($probe.Calls -ne 1 -or $env:WYRAM_CLIENT -ne $expectedClient) { throw 'Launcher did not preserve explicit client override' }
  }
} finally {
  $env:WYRAM_DATA_DIR = $previousData
  $env:WYRAM_CLIENT = $previousClient
  $env:ELIXIR_ERL_OPTIONS = $previousErlOptions
  $env:WYRAM_WORLD = $previousWorld
  $env:WYRAM_SEED = $previousSeed
}
if ($Profiles.Count -eq 1) {
  Write-Host "Development launcher passed ($Profiles)"
} else {
  Write-Host 'Debug and optimized development launchers passed'
}
