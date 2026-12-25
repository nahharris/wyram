#requires -Version 7
# What the judge may and may not conclude, from evidence written by hand. Starts no process.
# -Part runs one half, so that both can run at the same time.
param([ValidateSet('all','gaps','rules')][string]$Part = 'all')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'matched-lib.ps1')
$directory = Join-Path $root ('.tools\matched-judge-test\' + [guid]::NewGuid().ToString('N'))
$script:failures = @()

# Evidence of a sound experiment. $Cost gives the milliseconds of one sample; $Edit can spoil a
# raw result, and $Change the evidence around it.
function New-Evidence([string]$Name, [scriptblock]$Cost, [scriptblock]$Edit, [scriptblock]$Change, [string[]]$Levels = @('minimal'), [int]$Pairs = 6, [int]$Samples = 20, [hashtable]$Policy = @{}) {
  $path = Join-Path $directory $Name
  New-Item -ItemType Directory -Force -Path (Join-Path $path 'runs') | Out-Null
  $runs = foreach ($plan in New-MatchedSchedule $Pairs $Levels) {
    $run = [ordered]@{ index = $plan.index; role = 'measure'; round = $plan.round; variant = $plan.variant; level = $plan.level
      status = 'ok'; error = $null; exit_code = 0; external_ms = 5000.0; background_load = 0.02; other_clients = 0
      output = "runs/$($plan.index).json"; sha256 = $null }
    $values = foreach ($n in 0..($Samples - 1)) { [double](& $Cost $run $n) }
    $result = [ordered]@{ scenario = 'made-up'; version = 1; settings = @{ size = 8; level = $plan.level }; parity = @{ digest = 'abc'; steps = $Samples }
      startup_ms = 400.0; samples_ms = @($values); drain_ms = 0.0; dropped = 0; limitations = @('written by hand'); details = @{} }
    if ($Edit) { & $Edit $run $result }
    $file = Join-Path $path $run.output
    [IO.File]::WriteAllText($file, ($result | ConvertTo-Json -Depth 8))
    $run.sha256 = Get-MatchedFileHash $file
    $run
  }
  $build = { param($id) [ordered]@{ root = "C:\$id"; commit = $id; dirty = $false; source_sha256 = $id; artifacts = @(@{ path = 'engine'; sha256 = $id }); changed = $false } }
  $evidence = [ordered]@{ schema = 1; kind = 'wyram-matched-evidence'; scenario = 'made-up'
    inputs = [ordered]@{ warmup = 5; samples = $Samples; pairs = $Pairs; levels = $Levels; driver = @{ baseline = @{ sha256 = 'd' }; candidate = @{ sha256 = 'd' } } }
    policy = (New-MatchedPolicy $Policy); power = @{ start_on_battery = $false; end_on_battery = $false }
    builds = [ordered]@{ baseline = (& $build 'b'); candidate = (& $build 'c') }; runs = @($runs); missing = @() }
  if ($Change) { & $Change $evidence }
  [IO.File]::WriteAllText((Join-Path $path 'evidence.json'), ($evidence | ConvertTo-Json -Depth 12))
  $path
}

function Assert-Verdict([string]$Name, [string]$Expected, [string]$Reason, $Verdict) {
  $codes = @($Verdict.reasons | ForEach-Object { $_.code })
  if ($Verdict.verdict -ne $Expected -or ($Reason -and $codes -notcontains $Reason)) {
    $script:failures += "${Name}: expected $Expected $Reason but got $($Verdict.verdict) [$($codes -join ', ')]"
  }
  if ($Verdict.claim -ne ($Expected -eq 'improved')) { $script:failures += "${Name}: claim is $($Verdict.claim)" }
}
function Assert-True([string]$Name, $Condition) { if (-not $Condition) { $script:failures += $Name } }

# Two percent of run-to-run variation, different in each run, and one slower sample in ten.
$usual = { param($run, $n) (1 + 0.004 * (($run.index * 7) % 5)) * $(if ($n % 10 -eq 9) { 12 } else { 10 + 0.05 * ($n % 5) }) }
function Get-Scaled([double]$Factor) { { param($run, $n) (& $usual $run $n) * $(if ($run.variant -eq 'candidate') { $Factor } else { 1 }) }.GetNewClosure() }

$fast = Get-Scaled 0.5

try {
  if ($Part -ne 'gaps') {
  # Known answers. A judge that always declined would fail these three.
  $v = Get-MatchedVerdict (New-Evidence 'slower' (Get-Scaled 1.5)); Assert-Verdict 'slower' 'regressed' '' $v
  Assert-True 'slower: names the median' (@($v.regressed) -contains 'p50_ms')
  Assert-True 'slower: ratio near 1.5' ([Math]::Abs($v.levels.minimal.metrics.p50_ms.ratio - 1.5) -lt 0.05)
  $v = Get-MatchedVerdict (New-Evidence 'faster' (Get-Scaled 0.7) -Policy @{ budget_ms = 9; tail_budget_ms = 5 }); Assert-Verdict 'faster' 'improved' '' $v
  Assert-True 'faster: budgets' ($v.budget.baseline.p50_ms.verdict -eq 'missed' -and $v.budget.candidate.p50_ms.verdict -eq 'met' -and $v.budget.candidate.p95_ms.verdict -eq 'missed')
  Assert-True 'tail budget blocks success' (!$v.accepted -and (Get-MatchedExitCode $v) -eq 6)
  $soaked = Get-MatchedVerdict (New-Evidence 'growth' $fast {
    param($run, $r)
    $r.scenario = 'soak'
    $r.details.soak = @{ verdict = if ($run.variant -eq 'candidate') { 'growth' } else { 'stable_reuse' } }
  } { param($e) $e.scenario = 'soak' })
  Assert-True 'growing soak blocks a relative win' ($soaked.verdict -eq 'improved' -and $soaked.soak.candidate -contains 'growth' -and (Get-MatchedExitCode $soaked) -eq 6)
  Assert-True 'unchanged within budget passes' ((Get-MatchedExitCode (Get-MatchedVerdict (New-Evidence 'steady' $usual -Policy @{budget_ms = 15}))) -eq 0)
  $minimal = $v.levels.minimal
  Assert-True 'faster: variability, tail and throughput' ($minimal.variants.candidate.p50_ms.run_spread -gt 0 -and $minimal.variants.candidate.p99_ms.median -gt 0 -and
    $minimal.variants.candidate.throughput_per_second -gt $minimal.variants.baseline.throughput_per_second -and $minimal.metrics.p95_ms.tolerance -eq 0.10)
  $v = Get-MatchedVerdict (New-Evidence 'unchanged' $usual); Assert-Verdict 'unchanged' 'unchanged' '' $v
  Assert-True 'unchanged: keeps driver limitations' (@($v.limitations) -contains 'written by hand')

  }
  if ($Part -ne 'rules') {
  # A clear gain that must not be believed, one spoiled condition at a time.
  $cases = @(
    @('half the work', 'mismatched', 'parity-differs', { param($run, $r) if ($run.variant -eq 'candidate') { $r.parity.digest = 'half' } }, $null),
    @('wrong level', 'mismatched', 'unmatched-output', { param($run, $r) $r.settings.level = 'deep' }, $null),
    @('duplicate round', 'inconclusive', 'incomplete-pair', $null, { param($e) $e.runs[0].round = 1 }),
    @('other settings', 'mismatched', 'settings-differ', { param($run, $r) if ($run.variant -eq 'candidate') { $r.settings.size = 4 } }, $null),
    @('other scenario', 'mismatched', 'unmatched-output', { param($run, $r) if ($run.index -eq 4) { $r.scenario = 'another' } }, $null),
    @('other driver', 'mismatched', 'driver-differs', $null, { param($e) $e.inputs.driver.candidate.sha256 = 'x' }),
    @('changing output', 'inconclusive', 'parity-unstable', { param($run, $r) $r.parity.digest = "$($run.index)" }, $null),
    @('no parity', 'inconclusive', 'missing-runs', { param($run, $r) $r.parity = @{} }, $null),
    @('crashed run', 'inconclusive', 'missing-runs', $null, { param($e) $e.runs[3].status = 'failed'; $e.runs[3].output = $null }),
    @('interrupted', 'inconclusive', 'missing-runs', $null, { param($e) $e.runs = @($e.runs | Select-Object -First 9) }),
    @('one more lost run', 'inconclusive', 'missing-runs', $null, { param($e) $e.runs[11].status = 'planned'; $e.runs[11].output = $null }),
    @('edited raw file', 'inconclusive', 'missing-runs', $null, { param($e) $e.runs[2].sha256 = '00' }),
    @('lost samples', 'inconclusive', 'missing-samples', { param($run, $r) if ($run.index -eq 5) { $r.samples_ms = @($r.samples_ms | Select-Object -First 15) } }, $null),
    @('dropped samples', 'inconclusive', 'dropped-samples', { param($run, $r) if ($run.index -eq 5) { $r.dropped = 3 } }, $null),
    @('no drain time', 'inconclusive', 'missing-runs', { param($run, $r) $r.Remove('drain_ms') }, $null),
    @('text as number', 'inconclusive', 'missing-runs', { param($run, $r) $r.samples_ms[0] = 'NaN' }, $null),
    @('build changed', 'inconclusive', 'build-changed', $null, { param($e) $e.builds.candidate.changed = $true }),
    @('unknown build', 'inconclusive', 'unidentified-build', $null, { param($e) $e.builds.candidate.commit = $null }),
    @('one build twice', 'inconclusive', 'same-build-differs', $null, { param($e) $e.builds.candidate = $e.builds.baseline }),
    @('busy machine', 'inconclusive', 'busy-machine', $null, { param($e) $e.runs | ForEach-Object { $_.background_load = 0.6 } }),
    @('missing background', 'inconclusive', 'missing-load', $null, { param($e) $e.runs[1].background_load = $null }),
    @('second game', 'inconclusive', 'busy-machine', $null, { param($e) $e.runs[1].other_clients = 1 }),
    @('unplugged', 'inconclusive', 'power-changed', $null, { param($e) $e.power.end_on_battery = $true }),
    @('baseline always first', 'inconclusive', 'unbalanced-order', $null, { param($e) $e.runs | ForEach-Object { $_.index = $_.round * 2 + [int]($_.variant -eq 'candidate') } })
  )
  foreach ($case in $cases) {
    $v = Get-MatchedVerdict (New-Evidence $case[0] $fast $case[3] $case[4])
    Assert-Verdict $case[0] $case[1] $case[2] $v
  }
  Assert-Verdict 'few pairs' 'inconclusive' 'too-few-pairs' (Get-MatchedVerdict (New-Evidence 'few pairs' $fast -Pairs 2))
  Assert-Verdict 'few samples' 'inconclusive' 'too-few-samples' (Get-MatchedVerdict (New-Evidence 'few samples' $fast -Samples 10))
  Assert-Verdict 'no minimal' 'inconclusive' 'no-minimal-validation' (Get-MatchedVerdict (New-Evidence 'no minimal' $fast -Levels @('deep')))

  }
  if ($Part -ne 'gaps') {
  # The mean gets better, but the pairs disagree about it.
  $noisy = { param($run, $n) $f = if ($run.variant -eq 'candidate') { @(0.5, 1.3, 0.6, 1.2, 0.5, 1.1)[$run.round] } else { 1 }; (& $usual $run $n) * $f }
  Assert-Verdict 'noisy' 'inconclusive' 'uncertain' (Get-MatchedVerdict (New-Evidence 'noisy' $noisy))
  # The machine slows by four percent with every run. Alternating order cancels it.
  $drift = { param($run, $n) (10 + 0.05 * ($n % 5)) * [Math]::Pow(1.01, $run.index) }
  Assert-Verdict 'drift' 'unchanged' '' (Get-MatchedVerdict (New-Evidence 'drift' $drift))

  # Harm elsewhere outweighs a better median.
  $tail = { param($run, $n) $c = & $usual $run $n; if ($run.variant -eq 'candidate') { if ($n % 10 -eq 9) { $c * 2 } else { $c * 0.7 } } else { $c } }
  $v = Get-MatchedVerdict (New-Evidence 'worse tail' $tail); Assert-Verdict 'worse tail' 'regressed' '' $v
  Assert-True 'worse tail: named' (@($v.regressed) -contains 'p95_ms' -and @($v.regressed) -notcontains 'p50_ms')
  $v = Get-MatchedVerdict (New-Evidence 'worse startup' $fast { param($run, $r) if ($run.variant -eq 'candidate') { $r.startup_ms = 1200.0 } })
  Assert-Verdict 'worse startup' 'regressed' '' $v
  # A drain of nothing against a drain of a millisecond is not a regression.
  Assert-Verdict 'tiny drain' 'improved' '' (Get-MatchedVerdict (New-Evidence 'tiny drain' $fast { param($run, $r) if ($run.variant -eq 'candidate') { $r.drain_ms = 1.0 } }))

  # Observers. Each level costs more, and the candidate only wins by being cheaper to observe.
  $all = @('minimal', 'summary', 'deep')
  $observed = { param($run, $n) $c = & $usual $run $n
    switch ($run.level) { 'summary' { $c * 1.2 } 'deep' { $c * $(if ($run.variant -eq 'candidate') { 2 } else { 4 }) } default { $c } } }
  $v = Get-MatchedVerdict (New-Evidence 'deep only' $observed -Levels $all); Assert-Verdict 'deep only' 'unchanged' 'gain-only-under-observation' $v
  Assert-True 'deep only: rejected' ((@($v.rejected_gains) -join ',') -eq 'deep' -and $v.levels.deep.verdict -eq 'improved')
  $cost = $v.observer.baseline
  Assert-True 'observer cost grows' ([Math]::Abs($cost.summary.metrics.p50_ms.ratio - 1.2) -lt 0.05 -and [Math]::Abs($cost.deep.metrics.p50_ms.ratio - 4) -lt 0.2 -and
    $cost.deep.over_previous.ratio -gt 3 -and $cost.deep.verdict -eq 'significant')
  Assert-True 'observer changes the comparison' ($v.observer.comparison.deep.verdict -eq 'distorted' -and $v.observer.comparison.summary.verdict -eq 'consistent')
  $busy = Get-MatchedVerdict (New-Evidence 'busy observer' $observed -Levels $all -Change { param($e) $e.runs | ForEach-Object { $_.background_load = 0.6 } })
  Assert-True 'busy observer: keep delta without claiming a gain' ($busy.observer.baseline.deep.verdict -eq 'inconclusive' -and $busy.observer.baseline.deep.added_ms_per_sample -gt 25 -and !$busy.claim)
  $both = { param($run, $n) (& $fast $run $n) * $(if ($run.level -eq 'minimal') { 1 } else { 3 }) }
  $v = Get-MatchedVerdict (New-Evidence 'gain everywhere' $both -Levels $all); Assert-Verdict 'gain everywhere' 'improved' '' $v
  Assert-True 'gain everywhere: none rejected' (@($v.rejected_gains).Count -eq 0)
  $free = Get-MatchedVerdict (New-Evidence 'free observer' $usual -Levels @('minimal', 'summary'))
  Assert-True 'a free observer is within tolerance' ($free.observer.candidate.summary.verdict -eq 'within-tolerance')
  # The observer itself changed what the workload produced, at every variant alike.
  $v = Get-MatchedVerdict (New-Evidence 'observer changes output' $observed { param($run, $r) if ($run.level -eq 'deep') { $r.parity.digest = 'seen' } } -Levels $all)
  Assert-True 'no cost for different output' ($v.observer.baseline.deep.verdict -eq 'mismatched' -and $v.observer.baseline.summary.verdict -eq 'significant')
  # Losses while observing deeply say nothing about the runs without it.
  $v = Get-MatchedVerdict (New-Evidence 'deep losses' $both { param($run, $r) if ($run.level -eq 'deep') { $r.dropped = 9 } } -Levels $all); Assert-Verdict 'deep losses' 'improved' '' $v
  Assert-True 'deep losses: declined there' ($v.levels.deep.verdict -eq 'inconclusive' -and $v.observer.baseline.deep.verdict -eq 'inconclusive')

  # Six rounds of three levels put each variant first equally often, at every level.
  $plan = @(New-MatchedSchedule 6 $all)
  foreach ($level in $all) {
    $first = @($plan | Where-Object level -EQ $level | Group-Object round | ForEach-Object { ($_.Group | Sort-Object index)[0].variant } | Group-Object)
    Assert-True "schedule balanced at $level" ($first.Count -eq 2 -and $first[0].Count -eq 3)
  }
  }
} finally { if (Test-Path -LiteralPath $directory) { Remove-Item -LiteralPath $directory -Recurse -Force } }

if ($script:failures) { $script:failures | ForEach-Object { Write-Host "FAIL $_" }; throw "$($script:failures.Count) judge checks failed" }
Write-Host 'Matched judge checks passed.'
