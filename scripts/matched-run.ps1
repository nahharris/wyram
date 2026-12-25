#requires -Version 7
# Run once for preparation in each checkout, then alternate paired trials.
param(
  [Parameter(Mandatory)][string]$Baseline,
  [string]$Candidate = (Split-Path -Parent $PSScriptRoot),
  [ValidateSet('abilities','world','scene','soak')][string]$Scenario = 'abilities',
  [ValidateRange(1,100)][int]$Pairs = 4,
  [ValidateRange(1,1000)][int]$Samples = 60,
  [ValidateRange(0,1000)][int]$Warmup = 20,
  [ValidateSet('minimal','summary','deep')][string[]]$Levels = @('minimal'),
  [double]$BudgetMs,
  [double]$TailBudgetMs,
  [string]$Hypothesis = 'Measure repeatability',
  [string]$Output
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'matched-lib.ps1')
if (@($Levels | Sort-Object -Unique).Count -ne $Levels.Count) { throw 'Use each capture level once' }
if (!$Output) { $Output = Join-Path $PSScriptRoot "../bench/results/$Scenario-$([guid]::NewGuid().ToString('N'))" }
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw 'Keep each experiment in a new directory' }
$roots = @{baseline = (Resolve-Path -LiteralPath $Baseline).Path; candidate = (Resolve-Path -LiteralPath $Candidate).Path}
$drivers = @{}
$workload = switch ($Scenario) {
  'abilities' { 'bench/abilities.exs', 'bench/dense.exs' }
  'world' { 'bench/world_updates.exs' }
  default {
    'bench/scene.exs', 'bench/route_session.exs', 'bench/world_run.exs', 'bench/soak.exs'
    if ($Scenario -eq 'soak') { 'scripts/measure-scene.ps1' }
  }
}
foreach ($variant in $script:MatchedVariants) {
  $path = Join-Path $roots[$variant] "scripts/measure-$Scenario.ps1"
  $files = [ordered]@{}
  foreach ($file in @("scripts/measure-$Scenario.ps1", 'bench/metrics.exs') + @($workload)) {
    $files[$file] = Get-MatchedFileHash (Join-Path $roots[$variant] $file)
  }
  $drivers[$variant] = @{path = $path; files = $files; sha256 = Get-MatchedTextHash ($files | ConvertTo-Json -Compress)}
}
if ($Pairs % 2 -or $Pairs -lt 4 -or $Samples -lt 20) {
  Write-Warning 'This run can collect evidence only. A verdict needs an even number of at least four pairs and 20 samples per trial.'
}
New-Item -ItemType Directory -Path (Join-Path $Output 'runs') -Force | Out-Null
Write-Host "Evidence in $Output"

# Plugin packing refreshes ZIP entry times. Compare the content of every member.
function Get-ArtifactHash([string]$Path) {
  if ([IO.Path]::GetExtension($Path) -ne '.wyrplug') { return Get-MatchedFileHash $Path }
  $zip = [IO.Compression.ZipFile]::OpenRead($Path)
  try {
    $members = foreach ($entry in ($zip.Entries | Sort-Object FullName)) {
      $stream = $entry.Open()
      try { "$($entry.FullName)=$([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)))" }
      finally { $stream.Dispose() }
    }
    Get-MatchedTextHash ($members | ConvertTo-Json -Compress)
  } finally { $zip.Dispose() }
}

# Identify dirty checkouts too. Include untracked sources, excluding ignored outputs.
function Get-ExperimentBuild([string]$Root) {
  $commit = git -C $Root rev-parse HEAD
  if ($LASTEXITCODE) { throw "Cannot identify $Root" }
  $files = @(git -C $Root ls-files --modified --deleted --others --exclude-standard)
  $content = foreach ($file in ($files | Sort-Object -Unique)) {
    $path = Join-Path $Root $file
    $hash = if (Test-Path -LiteralPath $path -PathType Leaf) { Get-MatchedFileHash $path } else { 'absent' }
    "$file=$hash"
  }
  $index = git -C $Root diff --cached --binary HEAD
  $artifacts = @('_build/dev/lib/wyram_engine/priv/native/wyram_nif.dll')
  if ($Scenario -ne 'abilities') { $artifacts += 'dist/wyram.wyrplug' }
  if ($Scenario -in 'scene','soak') { $artifacts += 'native/target/perf/wyram_client.exe' }
  [ordered]@{
    root = $Root; commit = $commit; dirty = [bool]($files -or $index)
    source_sha256 = Get-MatchedTextHash (@($commit, $index, $content) | ConvertTo-Json -Compress)
    artifacts = @(foreach ($artifact in $artifacts) {
      $path = Join-Path $Root $artifact
      if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing build artifact $path" }
      @{path = $artifact; sha256 = Get-ArtifactHash $path}
    })
    changed = $false
  }
}

function Get-ExperimentMachine {
  & (Join-Path $PSScriptRoot 'process-usage.ps1') -Computer | ConvertFrom-Json
}

function Invoke-ExperimentTrial($Plan, [string]$Role) {
  $variant = $Plan.variant
  $run = [ordered]@{ index = $Plan.index; role = $Role; round = $Plan.round; variant = $variant; level = $Plan.level
    started = [datetime]::UtcNow.ToString('o'); status = 'failed'; error = $null; exit_code = $null
    external_ms = $null; background_load = $null; other_clients = $null
    output = "runs/$($Plan.index).json"; sha256 = $null }
  $file = Join-Path $Output $run.output
  $driver = $drivers[$variant].path
  Push-Location $roots[$variant]
  try {
    $before = & (Join-Path $PSScriptRoot 'process-usage.ps1') | ConvertFrom-Json
    Start-Sleep -Milliseconds 200
    $after = & (Join-Path $PSScriptRoot 'process-usage.ps1') | ConvertFrom-Json
    $run.other_clients = $after.other_games
    if ($after.total_s -gt $before.total_s) {
      $run.background_load = ($after.busy_s - $before.busy_s) / ($after.total_s - $before.total_s)
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    & pwsh -NoProfile -File $driver -Level $Plan.level -Warmup $Warmup -Samples $Samples -Output $file *> "$file.log"
    $run.external_ms = $timer.Elapsed.TotalMilliseconds
    $run.exit_code = $LASTEXITCODE
    if ($LASTEXITCODE) { throw "Driver failed, see $file.log" }
    $run.sha256 = Get-MatchedFileHash $file
    $run.status = 'ok'
  } catch {
    $run.error = $_.Exception.Message
  } finally {
    Pop-Location
  }
  Write-Host "$Role $($Plan.index) $variant $($Plan.level) $($run.status)"
  $run
}

$machine = Get-ExperimentMachine
$policy = New-MatchedPolicy
if ($Scenario -eq 'abilities' -and (!$env:WYRAM_ABILITY_VARIANT -or $env:WYRAM_ABILITY_VARIANT -eq 'nine')) { $policy.budget_ms = 5.0 }
if ($BudgetMs -gt 0) { $policy.budget_ms = $BudgetMs }
if ($TailBudgetMs -gt 0) { $policy.tail_budget_ms = $TailBudgetMs }
$evidence = [ordered]@{
  schema = 1; kind = 'wyram-matched-evidence'; scenario = $Scenario; hypothesis = $Hypothesis
  computer = $machine.computer; time_utc = [datetime]::UtcNow.ToString('o')
  inputs = @{warmup = $Warmup; samples = $Samples; pairs = $Pairs; levels = $Levels; driver = $drivers; erl_flags = $env:ERL_FLAGS}
  policy = $policy; power = @{ start_on_battery = $machine.computer.on_battery; end_on_battery = $null }
  builds = @{}; runs = @(); missing = @('Background load samples precede each launch and do not cover the whole run.')
}
$manifest = Join-Path $Output 'evidence.json'
foreach ($variant in $script:MatchedVariants) {
  $prepare = Invoke-ExperimentTrial @{index = "prepare-$variant"; round = -1; variant = $variant; level = $Levels[0]} 'prepare'
  $evidence.runs += $prepare
  Write-MatchedJson $manifest $evidence
  if ($prepare.status -ne 'ok') { throw $prepare.error }
  $evidence.builds[$variant] = Get-ExperimentBuild $roots[$variant]
}
foreach ($plan in New-MatchedSchedule $Pairs $Levels) {
  $evidence.runs += Invoke-ExperimentTrial $plan 'measure'
  Write-MatchedJson $manifest $evidence
}
foreach ($variant in $script:MatchedVariants) {
  $build = Get-ExperimentBuild $roots[$variant]
  $prior = $evidence.builds[$variant]
  $prior.changed = $prior.source_sha256 -ne $build.source_sha256 -or
    (($prior.artifacts.sha256 | Sort-Object) -join ',') -ne (($build.artifacts.sha256 | Sort-Object) -join ',')
}
$evidence.power.end_on_battery = (Get-ExperimentMachine).computer.on_battery
Write-MatchedJson $manifest $evidence
$verdict = Get-MatchedVerdict $Output
Write-MatchedJson (Join-Path $Output 'verdict.json') $verdict
Write-MatchedSummary $verdict
exit (Get-MatchedExitCode $verdict)
