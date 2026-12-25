# Starts the game with its control endpoint for an agent or a script. The session plays in an
# experiment directory of its own, so nothing it does reaches the player's worlds or plugins.
#
#   (no options)        a new world in a new directory, removed when the game exits
#   -CopySave <name>    the same, starting from a copy of that save and the installed plugins
#   -Persist            keep the directory afterwards
#   -DataDir <path>     use this experiment directory, and keep it. Repeat it to continue.
#   -Reset              with -DataDir: empty the experiment first
#
# The directory is printed as WYRAM_DATA_DIR=<path>. A second process passes it to
# control.ps1 -DataDir, or lists the running sessions with dev-agent-sessions.ps1.
param(
  [ValidateSet('dev','perf')][string]$Profile = 'dev',
  [ValidateSet('minimal','summary','deep')][string]$Capture = 'minimal',
  [string]$World,
  [string]$Seed,
  [string]$CopySave,
  [switch]$Persist,
  [string]$DataDir,
  [switch]$Reset,
  # What runs the game. Tests replace it.
  [string]$Launcher = (Join-Path $PSScriptRoot 'dev.ps1')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'agent-experiment.ps1')
if ($CopySave) {
  if ($World -and $World -ne $CopySave) { throw "-CopySave $CopySave plays that save. It cannot be combined with -World $World." }
  $World = $CopySave
}
# Serialize concurrent attempts to open or reset the same kept experiment.
$lock = $null
if ($DataDir) {
  $path = [IO.Path]::GetFullPath($DataDir).TrimEnd('\', '/').ToUpperInvariant()
  $hash = [Security.Cryptography.SHA256]::Create()
  try { $key = [BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($path))) }
  finally { $hash.Dispose() }
  $lock = [Threading.Mutex]::new($false, "Local\WyramExperiment-$key")
  try {
    if (-not $lock.WaitOne(0)) { throw "Experiment is in use at $DataDir" }
  } catch [Threading.AbandonedMutexException] { } # The previous launcher died.
}
$session = $null
$previousData = $env:WYRAM_DATA_DIR
$previousPort = $env:WYRAM_CONTROL_PORT
$previousMetrics = $env:WYRAM_CLIENT_METRICS
$previousEvents = $env:WYRAM_CLIENT_EVENTS
$previousStacks = $env:WYRAM_STACKS
$global:LASTEXITCODE = 0
try {
  $session = Open-AgentExperiment -DataDirectory $DataDir -Persist:$Persist -Reset:$Reset -CopySave $CopySave -World $World
  Write-Host "WYRAM_DATA_DIR=$($session.dataDir)"
  Write-Host $(if ($session.persist) { 'This experiment is kept. Continue it with -DataDir.' } else { 'This experiment is removed when the game exits. Keep one with -Persist.' })
  $env:WYRAM_DATA_DIR = $session.dataDir
  $env:WYRAM_CONTROL_PORT = '0'
  # A capture path inherited from a different session can return stale receipts.
  $env:WYRAM_CLIENT_METRICS = $null
  $env:WYRAM_CLIENT_EVENTS = $null
  $env:WYRAM_STACKS = $null
  if ($Capture -ne 'minimal') {
    # New paths on every launch, including continued experiments.
    $directory = Join-Path $session.dataDir ('captures\' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $env:WYRAM_CLIENT_METRICS = Join-Path $directory 'frames.jsonl'
    $env:WYRAM_CLIENT_EVENTS = Join-Path $directory 'events.jsonl'
    if ($Capture -eq 'deep') { $env:WYRAM_STACKS = Join-Path $directory 'stacks.jsonl' }
    Write-Host "Capture directory $directory"
  }
  & $Launcher -Profile $Profile -World $World -Seed $Seed
} finally {
  $env:WYRAM_DATA_DIR = $previousData
  $env:WYRAM_CONTROL_PORT = $previousPort
  $env:WYRAM_CLIENT_METRICS = $previousMetrics
  $env:WYRAM_CLIENT_EVENTS = $previousEvents
  $env:WYRAM_STACKS = $previousStacks
  if ($session) { Close-AgentExperiment $session }
  if ($lock) { $lock.ReleaseMutex(); $lock.Dispose() }
}
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
