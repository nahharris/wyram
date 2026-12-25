# The agent launcher's promise: whatever a session writes, and however it ends, the player's
# data directory keeps every byte. A stand-in for dev.ps1 plays the game's part, so this needs
# no build: it writes where the engine and the staged plugin would write.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$directory = Join-Path $root ('.tools\dev-agent-test\' + [guid]::NewGuid().ToString('N'))
$source = Join-Path $directory 'player data'
$experiments = Join-Path $directory 'experiments'
$report = Join-Path $directory 'report.json'
$release = Join-Path $directory 'release'
$launcher = Join-Path $directory 'launcher.ps1'
New-Item -ItemType Directory -Force -Path (Join-Path $source 'worlds\mountains\regions'), (Join-Path $source 'worlds\default'), (Join-Path $source 'plugins') | Out-Null
[IO.File]::WriteAllText((Join-Path $source 'worlds\mountains\world.json'), 'mountains as the player left them')
[IO.File]::WriteAllText((Join-Path $source 'worlds\mountains\regions\0.bin'), 'player terrain')
[IO.File]::WriteAllText((Join-Path $source 'worlds\default\world.json'), 'the default world')
[IO.File]::WriteAllText((Join-Path $source 'plugins\wyram.wyrplug'), 'installed game')
[IO.File]::WriteAllText((Join-Path $source 'plugins\addon.wyrplug'), 'installed addon')
[IO.File]::WriteAllText((Join-Path $source 'client.json'), 'player settings')

[IO.File]::WriteAllText($launcher, @'
param([string]$Profile, [string]$World, [string]$Seed)
$ErrorActionPreference = 'Stop'
$data = $env:WYRAM_DATA_DIR
$name = if ($World) { $World } else { 'default' }
$worldDirectory = Join-Path $data "worlds\$name"
$plugins = Join-Path $data 'plugins'
function Read-Text($path) { if (Test-Path -LiteralPath $path) { [IO.File]::ReadAllText($path) } else { $null } }
[pscustomobject]@{
  data = $data
  profile = $Profile
  world = $World
  seed = $Seed
  controlPort = $env:WYRAM_CONTROL_PORT
  frames = $env:WYRAM_CLIENT_METRICS
  events = $env:WYRAM_CLIENT_EVENTS
  stacks = $env:WYRAM_STACKS
  saved = Read-Text (Join-Path $worldDirectory 'world.json')
  terrain = Read-Text (Join-Path $worldDirectory 'regions\0.bin')
  edit = Read-Text (Join-Path $worldDirectory 'edit.txt')
  plugins = @(Get-ChildItem -LiteralPath $plugins -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.Name + '=' + [IO.File]::ReadAllText($_.FullName) })
  settings = Read-Text (Join-Path $data 'client.json')
} | ConvertTo-Json | Set-Content -LiteralPath $env:WYRAM_TEST_REPORT -Encoding UTF8
# What a session writes: terrain edits, a staged plugin, settings and its control endpoint.
New-Item -ItemType Directory -Force -Path (Join-Path $worldDirectory 'regions'), $plugins | Out-Null
[IO.File]::WriteAllText((Join-Path $worldDirectory 'world.json'), 'changed by the experiment')
[IO.File]::WriteAllText((Join-Path $worldDirectory 'regions\0.bin'), 'experimental terrain')
[IO.File]::WriteAllText((Join-Path $worldDirectory 'edit.txt'), 'an edit')
[IO.File]::WriteAllText((Join-Path $plugins 'wyram.wyrplug'), 'development build')
[IO.File]::WriteAllText((Join-Path $plugins 'addon.wyrplug'), 'overwritten addon')
[IO.File]::WriteAllText((Join-Path $data 'client.json'), 'experimental settings')
[IO.File]::WriteAllText((Join-Path $data 'control.json'), '{"host":"127.0.0.1","port":4000,"token":"secret"}')
if ($env:WYRAM_TEST_HOLD) { while (-not (Test-Path -LiteralPath $env:WYRAM_TEST_HOLD)) { Start-Sleep -Milliseconds 50 } }
if ($env:WYRAM_TEST_THROW) { throw 'simulated launcher failure' }
Remove-Item -LiteralPath (Join-Path $data 'control.json')
if ($env:WYRAM_TEST_STATUS -and $env:WYRAM_TEST_STATUS -ne '0') { exit [int]$env:WYRAM_TEST_STATUS }
'@)

function Get-Snapshot($path) {
  $prefix = (Resolve-Path -LiteralPath $path).Path.Length
  (Get-ChildItem -LiteralPath $path -Recurse -Force | Sort-Object FullName | ForEach-Object {
    $relative = $_.FullName.Substring($prefix)
    if ($_.PSIsContainer) { $relative } else { $relative + '=' + [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName)) }
  }) -join "`n"
}
$original = Get-Snapshot $source
function Assert-PlayerDataUntouched($case) {
  if ((Get-Snapshot $source) -ne $original) { throw "$case changed the player's data directory" }
}

function Start-Script($script, $arguments, $environment = @{}) {
  $info = New-Object Diagnostics.ProcessStartInfo
  $info.FileName = 'powershell.exe'
  $info.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot $script)`" $arguments"
  $info.WorkingDirectory = $root
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  foreach ($name in 'WYRAM_TEST_HOLD', 'WYRAM_TEST_THROW', 'WYRAM_TEST_STATUS', 'WYRAM_CONTROL_PORT', 'WYRAM_WORLD', 'WYRAM_SEED') { $info.EnvironmentVariables.Remove($name) }
  $info.EnvironmentVariables['WYRAM_DATA_DIR'] = $source
  $info.EnvironmentVariables['WYRAM_EXPERIMENT_ROOT'] = $experiments
  $info.EnvironmentVariables['WYRAM_TEST_REPORT'] = $report
  foreach ($name in $environment.Keys) { $info.EnvironmentVariables[$name] = $environment[$name] }
  $process = [Diagnostics.Process]::Start($info)
  [pscustomobject]@{ Process = $process; Stdout = $process.StandardOutput.ReadToEndAsync(); Stderr = $process.StandardError.ReadToEndAsync() }
}
function Wait-Script($started) {
  if (-not $started.Process.WaitForExit(60000)) {
    & taskkill.exe /PID $started.Process.Id /T /F | Out-Null
    throw 'Agent launcher hung'
  }
  $result = [pscustomobject]@{ ExitCode = $started.Process.ExitCode; Output = $started.Stdout.Result + $started.Stderr.Result; Data = $null }
  # The line a second process reads to find this session.
  if ($started.Stdout.Result -match '(?m)^WYRAM_DATA_DIR=(.+?)\r?$') { $result.Data = $Matches[1] }
  $started.Process.Dispose()
  $result
}
function Invoke-Agent($arguments = '', $environment = @{}) {
  if (Test-Path -LiteralPath $report) { Remove-Item -LiteralPath $report }
  Wait-Script (Start-Script 'dev-agent.ps1' "-Launcher `"$launcher`" $arguments" $environment)
}
function Read-Report { Get-Content -LiteralPath $report -Raw | ConvertFrom-Json }
function Get-Sessions { @((Wait-Script (Start-Script 'dev-agent-sessions.ps1' '')).Output -split "`r?`n" | Where-Object { $_ } | ForEach-Object { ConvertFrom-Json -InputObject $_ }) }
function Assert-NothingLeft($case) {
  $left = @(Get-ChildItem -LiteralPath $experiments -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'active' })
  if ($left.Count -ne 0) { throw "$case left experiment data behind: $($left.FullName -join ', ')" }
  if ((Get-Sessions).Count -ne 0) { throw "$case left a session announced" }
}
function Assert-Inside($path, $folder) {
  if (-not $path -or -not ([IO.Path]::GetFullPath($path)).StartsWith([IO.Path]::GetFullPath($folder) + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "$path is outside $folder" }
}

$stale = @{ WYRAM_CLIENT_METRICS='old'; WYRAM_CLIENT_EVENTS='old'; WYRAM_STACKS='old' }
foreach ($level in 'minimal','summary','deep') {
  $run = Invoke-Agent "-Capture $level" $stale
  if ($run.ExitCode) { throw "Capture failed: $($run.Output)" }
  $seen = Read-Report
  if ($level -eq 'minimal') {
    if ($seen.frames -or $seen.events) { throw 'Minimal session inherited captures' }
  } else {
    Assert-Inside $seen.frames $run.Data
    Assert-Inside $seen.events $run.Data
  }
  if ($level -eq 'deep') { Assert-Inside $seen.stacks $run.Data }
  elseif ($seen.stacks) { throw 'Session inherited a stack request' }
}

# A plain launch plays a new world in a directory of its own, and removes it afterwards.
$run = Invoke-Agent '-Profile perf -Seed 41'
if ($run.ExitCode -ne 0) { throw "Plain launch failed: $($run.Output)" }
$seen = Read-Report
Assert-Inside $run.Data $experiments
if ($seen.data -ne $run.Data) { throw 'The game ran outside the announced directory' }
if ($seen.controlPort -ne '0') { throw 'The control endpoint was not requested' }
if ($seen.profile -ne 'perf' -or $seen.seed -ne '41' -or $seen.world) { throw 'Launch options were not passed on' }
if ($seen.saved -or $seen.plugins.Count -ne 0) { throw 'A new experiment started with player worlds or plugins' }
if ($seen.settings -ne 'player settings') { throw 'The experiment did not start from the player settings' }
Assert-PlayerDataUntouched 'A plain launch'
Assert-NothingLeft 'A plain launch'

# A failing game and a failing launcher are cleaned up the same way.
$run = Invoke-Agent '' @{ WYRAM_TEST_STATUS = '7' }
if ($run.ExitCode -ne 7) { throw "The game's status was not passed on: $($run.Output)" }
Assert-PlayerDataUntouched 'A failed game'
Assert-NothingLeft 'A failed game'
$run = Invoke-Agent '' @{ WYRAM_TEST_THROW = '1' }
if ($run.ExitCode -eq 0 -or $run.Output -notmatch 'simulated launcher failure') { throw "A launcher failure was swallowed: $($run.Output)" }
Assert-PlayerDataUntouched 'A failed launcher'
Assert-NothingLeft 'A failed launcher'

# A named save is copied with the plugins it was made with. The copy takes the edits.
$run = Invoke-Agent '-CopySave mountains'
if ($run.ExitCode -ne 0) { throw "Launch on a copied save failed: $($run.Output)" }
$seen = Read-Report
if ($seen.world -ne 'mountains') { throw 'The copied save was not the world played' }
if ($seen.saved -ne 'mountains as the player left them' -or $seen.terrain -ne 'player terrain') { throw 'The save was not copied whole' }
if (($seen.plugins -join ';') -ne 'addon.wyrplug=installed addon;wyram.wyrplug=installed game') { throw 'Installed plugins did not come with the save' }
Assert-PlayerDataUntouched 'Editing a copied save'
Assert-NothingLeft 'Editing a copied save'

# A save that cannot be copied stops the launch before the game starts.
foreach ($name in 'missing', '..\mountains', 'mountains\regions') {
  $run = Invoke-Agent "-CopySave `"$name`""
  if ($run.ExitCode -eq 0 -or (Test-Path -LiteralPath $report)) { throw "Launch went ahead without save $name" }
  Assert-NothingLeft "Rejecting save $name"
}
if ((Invoke-Agent '-CopySave missing').Output -notmatch 'mountains') { throw 'The error did not name the saves that exist' }
$run = Invoke-Agent '-CopySave mountains -World default'
if ($run.ExitCode -eq 0 -or (Test-Path -LiteralPath $report)) { throw 'A copied save and another world were both accepted' }
Assert-PlayerDataUntouched 'Rejected launches'

# Kept only when asked: the directory survives, and a later launch continues from it.
$run = Invoke-Agent '-Persist -CopySave mountains'
$kept = $run.Data
if ($run.ExitCode -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $kept 'worlds\mountains\edit.txt'))) { throw "A kept experiment lost its edits: $($run.Output)" }
if ((Get-Sessions).Count -ne 0) { throw 'A finished experiment is still announced' }
$run = Invoke-Agent "-DataDir `"$kept`" -World mountains"
$seen = Read-Report
if ($run.Data -ne $kept -or $seen.edit -ne 'an edit' -or $seen.saved -ne 'changed by the experiment') { throw "A kept experiment did not continue: $($run.Output)" }
if (-not (Test-Path -LiteralPath $kept)) { throw 'A continued experiment was removed' }
$run = Invoke-Agent "-DataDir `"$kept`" -CopySave mountains"
if ($run.ExitCode -eq 0 -or (Test-Path -LiteralPath $report)) { throw 'A copy replaced an experiment world' }
$run = Invoke-Agent "-DataDir `"$kept`" -Reset -CopySave missing"
if ($run.ExitCode -eq 0 -or -not (Test-Path -LiteralPath (Join-Path $kept 'worlds\mountains\edit.txt'))) { throw 'A refused reset emptied the experiment' }
$run = Invoke-Agent "-DataDir `"$kept`" -Reset -CopySave mountains"
$seen = Read-Report
if ($run.ExitCode -ne 0 -or $seen.edit -or $seen.saved -ne 'mountains as the player left them') { throw "Reset kept earlier edits: $($run.Output)" }
Assert-PlayerDataUntouched 'Keeping, continuing and resetting'
Remove-Item -LiteralPath $kept -Recurse -Force

# A chosen directory is never the player's, and never somebody else's files.
$foreign = Join-Path $directory 'foreign'
New-Item -ItemType Directory -Force -Path $foreign | Out-Null
[IO.File]::WriteAllText((Join-Path $foreign 'notes.txt'), 'not an experiment')
foreach ($target in $source, (Join-Path $source 'experiment'), $directory, $foreign) {
  foreach ($options in '', '-Reset') {
    $run = Invoke-Agent "-DataDir `"$target`" $options"
    if ($run.ExitCode -eq 0 -or (Test-Path -LiteralPath $report)) { throw "The game ran in $target" }
  }
}
if ([IO.File]::ReadAllText((Join-Path $foreign 'notes.txt')) -ne 'not an experiment') { throw 'A foreign directory was changed' }
Assert-PlayerDataUntouched 'Rejected directories'
Assert-NothingLeft 'Rejected directories'

# While the game runs, a second process finds the session and its endpoint.
function Start-Held {
  if (Test-Path -LiteralPath $report) { Remove-Item -LiteralPath $report }
  $started = Start-Script 'dev-agent.ps1' "-Launcher `"$launcher`"" @{ WYRAM_TEST_HOLD = $release }
  $deadline = [DateTime]::UtcNow.AddSeconds(60)
  while (-not (Test-Path -LiteralPath $report)) {
    if ([DateTime]::UtcNow -gt $deadline -or $started.Process.HasExited) { throw 'The held session never started' }
    Start-Sleep -Milliseconds 50
  }
  Start-Sleep -Milliseconds 200
  $started
}
$held = Start-Held
$other = Start-Held
$sessions = Get-Sessions
if ($sessions.Count -ne 2 -or $sessions[0].dataDir -eq $sessions[1].dataDir) { throw "Two sessions were not announced apart: $($sessions | ConvertTo-Json -Compress)" }
foreach ($session in $sessions) {
  Assert-Inside $session.dataDir $experiments
  if (-not $session.endpoint) { throw 'A running session did not report its endpoint' }
  $endpoint = Get-Content -LiteralPath (Join-Path $session.dataDir 'control.json') -Raw | ConvertFrom-Json
  if ($endpoint.token -ne 'secret') { throw 'The announced directory does not hold the endpoint' }
}
# One launcher is killed outright. The next launch clears what it left.
& taskkill.exe /PID $other.Process.Id /T /F | Out-Null
$other.Process.WaitForExit()
[IO.File]::WriteAllText($release, '')
$run = Wait-Script $held
if ($run.ExitCode -ne 0) { throw "The held session failed: $($run.Output)" }
if ((Get-Sessions).Count -ne 0) { throw 'A dead session is still announced' }
$run = Invoke-Agent
if ($run.ExitCode -ne 0) { throw "Launch after a killed session failed: $($run.Output)" }
Assert-PlayerDataUntouched 'Concurrent and killed sessions'
Assert-NothingLeft 'A killed session'

Remove-Item -LiteralPath $directory -Recurse -Force
Write-Host 'Agent experiments stay out of player data (new, copied, kept, reset, failed, killed)'
