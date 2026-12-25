# Data directories for development agent sessions. The game writes worlds, plugins, settings
# and its control endpoint under one data directory, so an experiment that is given a
# directory of its own cannot write to the player's.
#
# <root>\<id>\             an experiment's data directory, marked by experiment.json
# <root>\active\<id>.json  a session whose launcher is running

$script:AgentExperimentMarker = 'experiment.json'

function Get-AgentExperimentRoot {
  if ($env:WYRAM_EXPERIMENT_ROOT) { return [IO.Path]::GetFullPath($env:WYRAM_EXPERIMENT_ROOT) }
  Join-Path (Split-Path -Parent $PSScriptRoot) '.tools\agent-experiments'
}

function Get-AgentPlayerDataDirectory {
  $path = if ($env:WYRAM_DATA_DIR) { $env:WYRAM_DATA_DIR } else { Join-Path $env:LOCALAPPDATA 'Wyram' }
  [IO.Path]::GetFullPath($path)
}

function Test-AgentPathOverlap([string]$First, [string]$Second) {
  $one = [IO.Path]::GetFullPath($First).TrimEnd('\', '/') + '\'
  $other = [IO.Path]::GetFullPath($Second).TrimEnd('\', '/') + '\'
  $one.StartsWith($other, [StringComparison]::OrdinalIgnoreCase) -or $other.StartsWith($one, [StringComparison]::OrdinalIgnoreCase)
}

# Never follow a junction into another save during copy, reset or cleanup.
# Walk one level at a time because Windows PowerShell can follow links with -Recurse.
function Assert-AgentDirectory([string]$Path, [switch]$Tree) {
  $directory = [IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Path))
  for ($part = $directory; $part; $part = $part.Parent) {
    if ($part.Exists -and ($part.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
      throw "Experiment path goes through a link at $($part.FullName)"
    }
  }
  if ($Tree -and $directory.Exists) {
    foreach ($item in $directory.GetFileSystemInfos()) {
      if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link inside experiment or save at $($item.FullName)" }
      if ($item -is [IO.DirectoryInfo]) { Assert-AgentDirectory $item.FullName -Tree }
    }
  }
}

function Read-AgentJson([string]$Path) {
  try { Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json } catch { $null }
}

function Write-AgentJson([string]$Path, $Value) {
  [IO.File]::WriteAllText($Path, ($Value | ConvertTo-Json -Compress), [Text.UTF8Encoding]::new($false))
}

# The identity recorded in a directory this launcher made, or nothing for any other directory.
function Get-AgentExperimentId([string]$DataDirectory) {
  $marker = Read-AgentJson (Join-Path $DataDirectory $script:AgentExperimentMarker)
  if ($marker -and $marker.id -match '\A[0-9a-f]{32}\z' -and $marker.dataDir -eq [IO.Path]::GetFullPath($DataDirectory)) { $marker.id }
}

function Remove-AgentExperimentData([string]$DataDirectory) {
  $DataDirectory = [IO.Path]::GetFullPath($DataDirectory)
  if ((Test-AgentPathOverlap $DataDirectory (Get-AgentPlayerDataDirectory)) -or
      (Test-AgentPathOverlap $DataDirectory (Join-Path (Get-AgentExperimentRoot) 'active'))) {
    throw "Refusing to remove protected data at $DataDirectory"
  }
  Assert-AgentDirectory $DataDirectory -Tree
  if (-not (Get-AgentExperimentId $DataDirectory)) { throw "$DataDirectory is not an experiment directory. It is unchanged." }
  # The native client can outlive the engine for a moment and still hold its settings open.
  foreach ($attempt in 1..20) {
    try {
      Remove-Item -LiteralPath $DataDirectory -Recurse -Force -ErrorAction Stop
      return
    } catch {
      if (-not (Test-Path -LiteralPath $DataDirectory)) { return }
      if ($attempt -eq 20) { throw }
      Start-Sleep -Milliseconds 250
    }
  }
}

# A process ID can be reused, so a session is its launcher's ID and start time together.
function Test-AgentSessionRunning($Session) {
  try {
    $process = Get-Process -Id ([int]$Session.launcherPid) -ErrorAction Stop
    $process.StartTime.ToFileTimeUtc() -eq [long]$Session.launcherStarted
  } catch { $false }
}

function Get-AgentSessions([string]$Root = (Get-AgentExperimentRoot)) {
  $active = Join-Path $Root 'active'
  if (-not (Test-Path -LiteralPath $active)) { return }
  foreach ($file in Get-ChildItem -LiteralPath $active -File -Filter '*.json') {
    $session = Read-AgentJson $file.FullName
    if ($session -and (Test-AgentSessionRunning $session)) { $session }
  }
}

# A launcher that was killed could not clean up. Its session ends here instead.
function Clear-AgentDeadSessions([string]$Root) {
  $active = Join-Path $Root 'active'
  if (-not (Test-Path -LiteralPath $active)) { return }
  foreach ($file in Get-ChildItem -LiteralPath $active -File -Filter '*.json') {
    $session = Read-AgentJson $file.FullName
    if ($session -and (Test-AgentSessionRunning $session)) { continue }
    # An unreadable entry may be one that another launcher is writing right now.
    if (-not $session -and $file.LastWriteTimeUtc -gt [DateTime]::UtcNow.AddMinutes(-1)) { continue }
    try {
      if ($session -and -not $session.persist -and $file.BaseName -match '\A[0-9a-f]{32}\z') {
        # A stale record can only refer to the disposable folder named by its own file.
        $owned = Join-Path $Root $file.BaseName
        if ($owned -eq $session.dataDir -and (Get-AgentExperimentId $owned) -eq $file.BaseName) {
          Remove-AgentExperimentData $owned
        }
      }
      Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
    } catch {
      [Console]::Error.WriteLine("Could not clear the ended experiment in $($session.dataDir): $($_.Exception.Message)")
    }
  }
}

# The files of a named save in the player's data, or an error that lists the saves it has.
function Find-AgentSave([string]$PlayerData, [string]$Name) {
  # The engine's own rule for a world name, which also keeps the copy inside the worlds folder.
  if ($Name -notmatch '\A[A-Za-z0-9_-]{1,64}\z') { throw "'$Name' is not a save name. Use letters, digits, - and _." }
  $worlds = Join-Path $PlayerData 'worlds'
  $found = @()
  if (Test-Path -LiteralPath (Join-Path $worlds "$Name\world.json") -PathType Leaf) { $found += Join-Path $worlds $Name }
  # The oldest saves are one file, which the engine imports as the world named default.
  if ($Name -eq 'default' -and (Test-Path -LiteralPath (Join-Path $worlds 'world.json') -PathType Leaf)) { $found += Join-Path $worlds 'world.json' }
  if (-not $found.Count) {
    $saves = @(Get-ChildItem -LiteralPath $worlds -Directory -ErrorAction SilentlyContinue |
      Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'world.json') -PathType Leaf } | ForEach-Object { $_.Name })
    $known = if ($saves.Count) { 'Saves there: ' + ($saves -join ', ') } else { 'It has no saves' }
    throw "No save named '$Name' in $worlds. $known."
  }
  $found
}

function Copy-AgentSave([string]$PlayerData, [string]$DataDirectory, [string[]]$Save) {
  New-Item -ItemType Directory -Force -Path (Join-Path $DataDirectory 'worlds'), (Join-Path $DataDirectory 'plugins') | Out-Null
  foreach ($item in $Save) { Copy-Item -LiteralPath $item -Destination (Join-Path $DataDirectory 'worlds') -Recurse }
  # A save names the plugins it was made with, so they come along.
  Get-ChildItem -LiteralPath (Join-Path $PlayerData 'plugins') -File -Filter '*.wyrplug' -ErrorAction SilentlyContinue |
    Copy-Item -Destination (Join-Path $DataDirectory 'plugins') -Force
}

# Creates or reopens the data directory for one session and announces it. The caller ends the
# session with Close-AgentExperiment, whatever happened in between.
function Open-AgentExperiment {
  param([string]$DataDirectory, [switch]$Persist, [switch]$Reset, [string]$CopySave, [string]$World)
  $playerData = Get-AgentPlayerDataDirectory
  $root = Get-AgentExperimentRoot
  if (Test-AgentPathOverlap $root $playerData) { throw "Experiments in $root would share $playerData with the player. Set WYRAM_EXPERIMENT_ROOT elsewhere." }
  if ($Reset -and -not $DataDirectory) { throw '-Reset empties a kept experiment. Name it with -DataDir. Without -DataDir every launch starts empty.' }
  # Everything that can refuse the launch is checked before a file changes.
  $save = if ($CopySave) { Find-AgentSave $playerData $CopySave }
  foreach ($source in $save) { Assert-AgentDirectory $source -Tree }
  Assert-AgentDirectory (Join-Path $root 'active')
  New-Item -ItemType Directory -Force -Path (Join-Path $root 'active') | Out-Null
  Clear-AgentDeadSessions $root

  $id = [guid]::NewGuid().ToString('N')
  $created = $false
  if ($DataDirectory) {
    $data = [IO.Path]::GetFullPath($DataDirectory).TrimEnd('\', '/')
    if (Test-AgentPathOverlap $data (Join-Path $root 'active')) { throw "Reserved session directory in $data" }
    Assert-AgentDirectory $data -Tree
    if (Test-AgentPathOverlap $data $playerData) { throw "$data shares files with the player's data in $playerData. An experiment needs a directory of its own." }
    $existing = Get-AgentExperimentId $data
    if ((Test-Path -LiteralPath $data) -and -not $existing -and @(Get-ChildItem -LiteralPath $data -Force).Count) {
      throw "$data holds files that no experiment made. It is unchanged. Choose an empty or new directory."
    }
    if ($existing) {
      if (Get-AgentSessions $root | Where-Object { $_.id -eq $existing }) { throw "An agent session is already running in $data." }
      if ($CopySave -and -not $Reset -and (Test-Path -LiteralPath (Join-Path $data "worlds\$CopySave"))) {
        throw "The experiment already has a world named '$CopySave'. Add -Reset to replace it with the save, or leave out -CopySave to continue it."
      }
      if ($Reset) { Remove-AgentExperimentData $data } else { $id = $existing }
    }
    $keep = $true
  } else {
    $data = Join-Path $root $id
    $keep = [bool]$Persist
  }

  $session = [pscustomobject]@{
    id = $id
    dataDir = $data
    persist = $keep
    world = $World
    copiedSave = $CopySave
    launcherPid = $PID
    launcherStarted = [Diagnostics.Process]::GetCurrentProcess().StartTime.ToFileTimeUtc()
  }
  $entry = Join-Path $root "active\$id.json"
  try {
    if (-not (Test-Path -LiteralPath (Join-Path $data $script:AgentExperimentMarker))) {
      # Announced before the first file, so that a launcher killed here is still cleaned up.
      $created = $true
      Write-AgentJson $entry $session
      New-Item -ItemType Directory -Force -Path $data | Out-Null
      Write-AgentJson (Join-Path $data $script:AgentExperimentMarker) ([pscustomobject]@{ id = $id; dataDir = $data })
    } else {
      Write-AgentJson $entry $session
    }
    if ($save) { Copy-AgentSave $playerData $data $save }
    # A killed VM can leave a stale endpoint in a kept experiment.
    Remove-Item -LiteralPath (Join-Path $data 'control.json') -Force -ErrorAction SilentlyContinue
    $settings = Join-Path $playerData 'client.json'
    if ((Test-Path -LiteralPath $settings) -and -not (Test-Path -LiteralPath (Join-Path $data 'client.json'))) {
      Copy-Item -LiteralPath $settings -Destination $data
    }
  } catch {
    # A new experiment that never started leaves nothing. An existing one keeps its earlier work.
    $session.persist = $session.persist -and -not $created
    Close-AgentExperiment $session
    throw
  }
  $session
}

function Close-AgentExperiment($Session) {
  $root = Get-AgentExperimentRoot
  try {
    if ($Session.persist) { Remove-Item -LiteralPath (Join-Path $Session.dataDir 'control.json') -Force -ErrorAction SilentlyContinue }
    if (-not $Session.persist -and (Get-AgentExperimentId $Session.dataDir) -eq $Session.id) { Remove-AgentExperimentData $Session.dataDir }
    Remove-Item -LiteralPath (Join-Path $root "active\$($Session.id).json") -Force -ErrorAction SilentlyContinue
  } catch {
    # The entry stays, so the next launch tries again.
    [Console]::Error.WriteLine("Experiment data remains in $($Session.dataDir): $($_.Exception.Message)")
  }
}
