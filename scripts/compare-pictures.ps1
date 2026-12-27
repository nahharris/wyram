# Draws fixed scenes in different ways and compares the pictures, or with -Time how long each pass
# takes. See docs\testing.md.
# Lists are separated by commas. Without them, everything is compared.
param([string]$Scenes, [string]$Views, [string]$Ways, [switch]$Keep, [switch]$Time)
$ErrorActionPreference = 'Stop'
if ($Time -and ($Views -or $Keep)) { throw 'Times are taken in first person and save no pictures' }
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root '.tools\pictures'
$packets = Join-Path $folder 'scenes'
$output = Join-Path $folder 'out'
$world = Join-Path $folder 'world'
$definitions = Join-Path $root 'native\crates\wyram_client\src\fixtures\scenes.json'
$names = @('WYRAM_DATA_DIR','WYRAM_CLIENT','WYRAM_SEED','WYRAM_WORLD','WYRAM_GAME_PLUGIN','WYRAM_CONTROL_PORT','CARGO_PROFILE_PERF_INCREMENTAL','WYRAM_PICTURE_SCENES_FROM','WYRAM_PICTURE_OUTPUT','WYRAM_PICTURE_SCENES','WYRAM_PICTURE_VIEWS','WYRAM_PICTURE_WAYS','WYRAM_PICTURE_KEEP')
$previous = @{}
foreach ($name in $names) {
  $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
  [Environment]::SetEnvironmentVariable($name, $null, 'Process')
}

# Starts the test program with some of its tests, next to others.
function Start-Pictures([string]$Name, [string[]]$Tests, [string]$Of) {
  $env:WYRAM_PICTURE_SCENES = if ($Of) { $Of } else { $null }
  $log = Join-Path $output $Name
  $run = Start-Process -FilePath $program -ArgumentList ($Tests + '--ignored', '--nocapture', '--test-threads=1') -WorkingDirectory $root -NoNewWindow -PassThru -RedirectStandardOutput "$log.log" -RedirectStandardError "$log.err.log"
  # Without its handle, a process that ended has no exit code.
  $null = $run.Handle
  [pscustomobject]@{ Run = $run; Log = $log }
}

$runs = @()
Push-Location $root
try {
  New-Item -ItemType Directory -Force -Path $packets, $output | Out-Null
  # The scenes stay the same as long as nothing changes that makes them.
  $inputs = git ls-files --cached --others --exclude-standard -- apps config plugins/wyram native/Cargo.lock native/crates/wyram_core native/crates/wyram_nif mix.exs mix.lock scripts/export-scenes.exs $definitions | Where-Object { Test-Path -LiteralPath $_ }
  # The game and renderer variants use the desktop default. loaded-detail uses the base packets.
  $details = @('full-detail')
  if (($Ways -split ',') -contains 'widest-detail') { $details += 'widest-detail' }
  $only = @()
  $env:WYRAM_PICTURE_WAYS = $details -join ','
  if ($Scenes) { $only = $Scenes.Split(',') }
  $made = (@($inputs) + @($inputs | git hash-object --stdin-paths)) -join "`n"
  if ($LASTEXITCODE -ne 0) { throw 'Listing the sources failed' }
  $made += (($details + $only) -join ',')
  $stamp = Join-Path $packets 'made-from.txt'
  if (-not (Test-Path -LiteralPath $stamp) -or [IO.File]::ReadAllText($stamp) -ne $made) {
    & (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram
    Get-ChildItem -LiteralPath $packets -File | Remove-Item -Force
    # Digging lasts, so each export begins in a new world.
    if (Test-Path -LiteralPath $world) { Remove-Item -LiteralPath $world -Recurse -Force }
    New-Item -ItemType Directory -Force -Path (Join-Path $world 'plugins') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'dist\wyram.wyrplug') -Destination (Join-Path $world 'plugins\wyram.wyrplug')
    $env:WYRAM_DATA_DIR = $world
    # No window opens without a client.
    $env:WYRAM_CLIENT = Join-Path $world 'none.exe'
    mix run scripts/export-scenes.exs $definitions $packets @only
    if ($LASTEXITCODE -ne 0) { throw 'Exporting the scenes failed' }
    [IO.File]::WriteAllText($stamp, $made)
  }

  # Most of the time goes into drawing, which is ten times slower in a debug build.
  $env:CARGO_PROFILE_PERF_INCREMENTAL = 'true'
  $built = cargo test --manifest-path native/Cargo.toml --profile perf --locked -p wyram_client --bin wyram_client --no-run --message-format=json-render-diagnostics
  if ($LASTEXITCODE -ne 0) { throw 'Native test build failed' }
  $program = ($built | ConvertFrom-Json | Where-Object { $_.executable } | Select-Object -Last 1).executable

  Get-ChildItem -LiteralPath $output -File | Where-Object { $_.Extension -in '.png', '.log' } | Remove-Item -Force
  $env:WYRAM_PICTURE_SCENES_FROM = $packets
  $env:WYRAM_PICTURE_OUTPUT = $output
  if ($Views) { $env:WYRAM_PICTURE_VIEWS = $Views }
  $env:WYRAM_PICTURE_WAYS = if ($Ways) { $Ways } else { $null }
  if ($Keep) { $env:WYRAM_PICTURE_KEEP = '1' }
  $all = if ($Scenes) { $Scenes.Split(',') } else { (Get-Content -Raw -LiteralPath $definitions | ConvertFrom-Json) | ForEach-Object { $_.name } }
  if ($Time) {
    # Two programs at once would slow each other down.
    $runs += Start-Pictures 'times' 'how_long_each_way_takes' (@($all) -join ',')
  } else {
    # Two programs at once keep the processor busy without needing much memory.
    foreach ($half in 0, 1) {
      $some = @(for ($i = $half; $i -lt @($all).Count; $i += 2) { @($all)[$i] })
      if ($some) { $runs += Start-Pictures "scenes-$half" 'whole_pictures_stay_the_same' ($some -join ',') }
    }
    # A whole run also shows that mistakes would be found.
    if (-not ($Scenes -or $Views -or $Ways)) {
      $runs += Start-Pictures 'mistakes' 'a_missing_chunk_is_found', 'shadows_may_move_by_one_texel_but_not_by_more', 'a_shadow_that_stays_behind_is_found', 'maps_drawn_in_parts_hold_the_same_as_whole_ones'
    }
  }
  $failed = $false
  foreach ($one in $runs) {
    $one.Run.WaitForExit()
    Get-Content -LiteralPath "$($one.Log).log"
    if ($one.Run.ExitCode -ne 0) { Get-Content -LiteralPath "$($one.Log).err.log"; $failed = $true }
  }
  if ($failed) { throw "Pictures differ or could not be drawn. They are in $output" }
  if ($Keep) { Write-Host "Pictures are in $output" }
} finally {
  foreach ($one in $runs) { if (-not $one.Run.HasExited) { $one.Run.Kill() } }
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process') }
  Pop-Location
}
