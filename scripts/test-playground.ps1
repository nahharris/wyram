$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$previousData = $env:WYRAM_DATA_DIR
$previousClient = $env:WYRAM_CLIENT
$previousWorld = $env:WYRAM_WORLD
$mixExecutable = (Get-Command mix -CommandType Application | Select-Object -First 1).Source
$probe = [pscustomobject]@{Step=$null; Calls=0; Status=0}
function mix {
  if ($args.Count -eq 2 -and $args[0] -eq 'run' -and $args[1] -eq 'scripts/run-game.exs') {
    # Check the opened playground instead of running the game until its window closes.
    & $mixExecutable run scripts/test-playground.exs $probe.Step
    if ($LASTEXITCODE -ne 0) { throw "Playground check '$($probe.Step)' failed" }
    $probe.Calls += 1
    $global:LASTEXITCODE = $probe.Status
  } else { & $mixExecutable @args }
}
function Get-Contents([string]$Directory) {
  Get-ChildItem -LiteralPath $Directory -Recurse -File |
    Where-Object { -not $_.FullName.StartsWith((Join-Path $Directory 'playground')) } |
    ForEach-Object { $_.FullName + ' ' + [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName)) } | Out-String
}
try {
  $data = Join-Path $root ('.tools\playground-test\' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path (Join-Path $data 'worlds\playground'), (Join-Path $data 'plugins') | Out-Null
  [IO.File]::WriteAllText((Join-Path $data 'worlds\playground\world.json'), 'a normal world with the same name')
  [IO.File]::WriteAllText((Join-Path $data 'plugins\wyram.wyrplug'), 'installed plugin')
  [IO.File]::WriteAllText((Join-Path $data 'client.json'), '{}')
  $before = Get-Contents $data
  $env:WYRAM_DATA_DIR = $data
  $env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
  $env:WYRAM_WORLD = $null

  $probe.Step = 'edit'
  & (Join-Path $PSScriptRoot 'playground.ps1') -Course walls
  $probe.Step = 'edited'
  & (Join-Path $PSScriptRoot 'playground.ps1') -Course walls
  $probe.Step = 'reset'
  $probe.Status = 7
  & (Join-Path $PSScriptRoot 'playground.ps1') -Course walls -Reset
  if ($LASTEXITCODE -ne 7) { throw 'Playground launcher lost the exit status of the game' }

  if ($probe.Calls -ne 3) { throw 'Playground launcher did not start the game once per run' }
  if ((Get-Contents $data) -ne $before) { throw 'The playground changed normal game data' }
  if ($env:WYRAM_DATA_DIR -ne $data -or $env:WYRAM_WORLD) { throw 'Playground launcher did not restore the environment' }
  if (-not (Test-Path -LiteralPath (Join-Path $data 'playground\client.json'))) { throw 'The playground did not take over the client settings' }
} finally {
  $env:WYRAM_DATA_DIR = $previousData
  $env:WYRAM_CLIENT = $previousClient
  $env:WYRAM_WORLD = $previousWorld
}
$global:LASTEXITCODE = 0
Write-Host 'Playground build, edits, reset and isolation passed'
