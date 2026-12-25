# Reads matched experiments and decides what they show. Dot-sourced by the matched-*.ps1 scripts.
# See docs/engine-profiling.md for the protocol, the evidence and the rules.
$script:MatchedVariants = @('baseline', 'candidate')
$script:MatchedLevels = @('minimal', 'summary', 'deep')

# Costs that a comparison judges. A metric's floor is added to both sides of a ratio, so that
# a drain of 0 ms against one of 1 ms is not an endless regression.
$script:MatchedMetrics = [ordered]@{
  p50_ms = 'steady_tolerance'; p95_ms = 'tail_tolerance'; mean_ms = 'steady_tolerance'
  startup_ms = 'phase_tolerance'; drain_ms = 'phase_tolerance'
}

function New-MatchedPolicy([hashtable]$Changes = @{}) {
  $policy = [ordered]@{
    primary = 'p50_ms'; confidence = 0.95; steady_tolerance = 0.05; tail_tolerance = 0.10; phase_tolerance = 0.25; phase_floor_ms = 50.0
    min_pairs = 4; min_samples = 20; max_dropped = 0; max_background_load = 0.15; budget_ms = $null; tail_budget_ms = $null
  }
  foreach ($name in $Changes.Keys) {
    if (-not $policy.Contains($name)) { throw "Unknown policy setting $name" }
    $policy[$name] = $Changes[$name]
  }
  $policy
}

# Both variants of a level run next to each other. Their order alternates and the levels rotate.
function New-MatchedSchedule([int]$Pairs, [string[]]$Levels) {
  $index = 0
  foreach ($round in 0..($Pairs - 1)) {
    $order = if ($round % 2) { 'candidate', 'baseline' } else { 'baseline', 'candidate' }
    foreach ($step in 0..($Levels.Count - 1)) {
      foreach ($variant in $order) {
        [pscustomobject]@{ index = $index; round = $round; level = $Levels[($round + $step) % $Levels.Count]; variant = $variant }
        $index++
      }
    }
  }
}

function Get-MatchedTextHash([string]$Text) { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text))).ToLowerInvariant() }
function Get-MatchedFileHash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }

# Equal JSON values have equal text, whatever the order of their keys.
function ConvertTo-MatchedCanonical([Text.Json.JsonElement]$Value, [string]$Without) {
  switch ($Value.ValueKind) {
    'Object' {
      $members = [Collections.Generic.SortedDictionary[string, string]]::new([StringComparer]::Ordinal)
      foreach ($member in $Value.EnumerateObject()) {
        if ($member.Name -cne $Without) { $members.Add((ConvertTo-Json $member.Name -Compress), (ConvertTo-MatchedCanonical $member.Value)) }
      }
      '{' + (@($members.GetEnumerator() | ForEach-Object { "$($_.Key):$($_.Value)" }) -join ',') + '}'
    }
    'Array' { '[' + (@(foreach ($item in $Value.EnumerateArray()) { ConvertTo-MatchedCanonical $item }) -join ',') + ']' }
    'String' { ConvertTo-Json $Value.GetString() -Compress }
    default { $Value.GetRawText() }
  }
}

function Read-MatchedNumber([Text.Json.JsonElement]$Value, [string]$Name) {
  if ($Value.ValueKind -ne 'Number') { throw "$Name is not a number" }
  $number = $Value.GetDouble()
  if (-not [double]::IsFinite($number) -or $number -lt 0) { throw "$Name is not a finite number from 0" }
  $number
}

# The smallest sample that is not exceeded by $Percent of them, as in bench/metrics.exs.
function Get-MatchedPercentile([double[]]$Sorted, [double]$Percent) { $Sorted[[Math]::Max(0, [Math]::Ceiling($Sorted.Count * $Percent / 100) - 1)] }
function Get-MatchedMedian([double[]]$Values) {
  $sorted = [double[]]($Values | Sort-Object); $half = [Math]::Floor($sorted.Count / 2)
  if ($sorted.Count % 2) { $sorted[$half] } else { ($sorted[$half - 1] + $sorted[$half]) / 2 }
}

# One driver result, checked against the protocol. Throws for anything that is not a measurement.
# 'unmatched: ' starts the message if the driver measured something else instead.
function Read-MatchedResult([string]$Path, [string]$Scenario, [int]$Samples) {
  $document = [Text.Json.JsonDocument]::Parse([IO.File]::ReadAllText($Path))
  try {
    $json = $document.RootElement
    if ($json.ValueKind -ne 'Object') { throw 'the result is not an object' }
    $fields = @{}
    foreach ($member in $json.EnumerateObject()) { if ($fields.ContainsKey($member.Name)) { throw "$($member.Name) appears twice" }; $fields[$member.Name] = $member.Value }
    foreach ($name in 'scenario', 'version', 'settings', 'parity', 'startup_ms', 'samples_ms', 'drain_ms', 'dropped', 'limitations', 'details') {
      if (-not $fields.ContainsKey($name)) { throw "$name is missing" }
    }
    if ($fields.version.ValueKind -ne 'Number' -or $fields.version.GetDouble() -ne 1) { throw 'unmatched: the driver does not speak version 1' }
    if ($fields.scenario.ValueKind -ne 'String' -or $fields.scenario.GetString() -cne $Scenario) { throw "unmatched: the driver measured another scenario than $Scenario" }
    foreach ($name in 'settings', 'parity', 'details') { if ($fields[$name].ValueKind -ne 'Object') { throw "$name is not an object" } }
    if (-not @($fields.parity.EnumerateObject()).Count) { throw 'parity is empty' }
    foreach ($name in 'samples_ms', 'limitations') { if ($fields[$name].ValueKind -ne 'Array') { throw "$name is not a list" } }
    $dropped = Read-MatchedNumber $fields.dropped 'dropped'
    if ($dropped -ne [Math]::Floor($dropped)) { throw 'dropped is not an integer' }
    $values = [double[]]@(foreach ($item in $fields.samples_ms.EnumerateArray()) { Read-MatchedNumber $item 'a sample' })
    if (-not $values.Count) { throw 'there are no samples' }
    if ($values.Count -gt $Samples) { throw "unmatched: $($values.Count) samples instead of $Samples" }
    $limitations = @(foreach ($item in $fields.limitations.EnumerateArray()) { if ($item.ValueKind -ne 'String') { throw 'a limitation is not text' }; $item.GetString() })
    $quarter = [Math]::Max(1, [Math]::Floor($values.Count / 4))
    $early = Get-MatchedMedian ($values | Select-Object -First $quarter); $late = Get-MatchedMedian ($values | Select-Object -Last $quarter)
    $sorted = [double[]]::new($values.Count); $values.CopyTo($sorted, 0); [Array]::Sort($sorted)
    $p50 = Get-MatchedPercentile $sorted 50
    if ($p50 -le 0) { throw 'the median sample is below the resolution of the clock' }
    $soak = if ($Scenario -eq 'soak') {
      $state = $fields.details.GetProperty('soak').GetProperty('verdict').GetString()
      if ($state -notin 'growth','unstable','incomplete','stable_reuse') { throw 'Missing soak verdict' }
      $state
    }
    [pscustomobject]@{
      soak = $soak
      level = if ($fields.settings.TryGetProperty('level', [ref]$json) -or $fields.details.TryGetProperty('level', [ref]$json)) { $json.GetString() }
      settings = ConvertTo-MatchedCanonical $fields.settings
      # A driver may record its level as a setting. That is no other workload.
      workload = ConvertTo-MatchedCanonical $fields.settings 'level'
      parity = ConvertTo-MatchedCanonical $fields.parity
      count = $values.Count; dropped = [long]$dropped; limitations = $limitations
      drift = $late / [Math]::Max($early, 1e-9)
      p50_ms = $p50; p95_ms = Get-MatchedPercentile $sorted 95; p99_ms = Get-MatchedPercentile $sorted 99; max_ms = $sorted[-1]
      mean_ms = ($values | Measure-Object -Average).Average
      startup_ms = Read-MatchedNumber $fields.startup_ms 'startup_ms'; drain_ms = Read-MatchedNumber $fields.drain_ms 'drain_ms'
      sample_spread = ((Get-MatchedPercentile $sorted 75) - (Get-MatchedPercentile $sorted 25)) / $p50
    }
  } finally { $document.Dispose() }
}

# Two-sided 95 percent points of Student's t for 1 to 30 degrees of freedom.
$script:MatchedT = 12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, 2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086, 2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042

# How many times as much $Other costs as $Base, with a 95 percent interval over the pairs. A
# pair counts once: the samples within one run depend on each other.
function Get-MatchedRatio([double[]]$Base, [double[]]$Other, [double]$Floor = 0) {
  if ($Base.Count -lt 2 -or $Base.Count -ne $Other.Count) { return $null }
  $logs = [double[]]::new($Base.Count)
  for ($i = 0; $i -lt $Base.Count; $i++) {
    if ($Base[$i] + $Floor -le 0 -or $Other[$i] + $Floor -le 0) { return $null }
    $logs[$i] = [Math]::Log(($Other[$i] + $Floor) / ($Base[$i] + $Floor))
  }
  $mean = ($logs | Measure-Object -Average).Average
  $squares = 0.0; foreach ($value in $logs) { $squares += ($value - $mean) * ($value - $mean) }
  $half = $script:MatchedT[[Math]::Min($logs.Count - 1, 30) - 1] * [Math]::Sqrt($squares / ($logs.Count - 1) / $logs.Count)
  [ordered]@{ ratio = [Math]::Exp($mean); low = [Math]::Exp($mean - $half); high = [Math]::Exp($mean + $half); pairs = $logs.Count }
}

# The whole interval has to be on one side of a limit before it counts.
function Get-MatchedClass($Ratio, [double]$Tolerance) {
  if (-not $Ratio) { 'unmeasured' }
  elseif ($Ratio.low -gt 1 + $Tolerance) { 'regressed' }
  elseif ($Ratio.high -lt 1 - $Tolerance) { 'improved' }
  elseif ($Ratio.high -le 1 + $Tolerance) { if ($Ratio.low -ge 1 - $Tolerance) { 'unchanged' } else { 'not-worse' } }
  else { 'uncertain' }
}

function New-MatchedReason([string]$Code, [string]$Detail) { [ordered]@{ code = $Code; detail = $Detail } }
function Get-MatchedFloor([string]$Metric, $Policy) { if ($Metric -in 'startup_ms', 'drain_ms') { [double]$Policy.phase_floor_ms } else { 0.0 } }

function Compare-MatchedMetrics([object[]]$Base, [object[]]$Other, $Policy) {
  $metrics = [ordered]@{}
  foreach ($name in $script:MatchedMetrics.Keys) {
    $tolerance = [double]$Policy.($script:MatchedMetrics[$name])
    $ratio = Get-MatchedRatio @($Base | ForEach-Object { $_.result.$name }) @($Other | ForEach-Object { $_.result.$name }) (Get-MatchedFloor $name $Policy)
    $entry = if ($ratio) { $ratio } else { [ordered]@{ ratio = $null; low = $null; high = $null; pairs = 0 } }
    $entry.tolerance = $tolerance; $entry.verdict = Get-MatchedClass $ratio $tolerance
    $metrics[$name] = $entry
  }
  $metrics
}

# Reasons why the runs of one variant or level can't support any statement.
function Get-MatchedGaps([object[]]$Runs, [int]$Planned, $Inputs, $Policy) {
  $good = @($Runs | Where-Object { $_.result })
  if ($good.Count -lt $Planned) {
    $lost = @($Runs | Where-Object { -not $_.result } | ForEach-Object { "$($_.variant) round $($_.round): $($_.problem)" })
    New-MatchedReason 'missing-runs' "$($good.Count) of $Planned runs have a usable result. $($lost -join '; ')".Trim()
  }
  $short = @($good | Where-Object { $_.result.count -lt $Inputs.samples })
  if ($short) { New-MatchedReason 'missing-samples' "$($short.Count) runs have fewer than $($Inputs.samples) samples" }
  $drops = @($good | Where-Object { $_.result.dropped -gt $Policy.max_dropped })
  if ($drops) { New-MatchedReason 'dropped-samples' "$($drops.Count) runs dropped more than $($Policy.max_dropped)" }
  if ($Inputs.samples -lt $Policy.min_samples) { New-MatchedReason 'too-few-samples' "$($Inputs.samples) samples cannot show a tail; $($Policy.min_samples) are needed" }
  if ($Inputs.pairs -lt $Policy.min_pairs) { New-MatchedReason 'too-few-pairs' "$($Inputs.pairs) pairs; $($Policy.min_pairs) are needed" }
  $busy = @($Runs | Where-Object { $null -ne $_.background_load } | ForEach-Object { [double]$_.background_load })
  if ($busy.Count -ne $Runs.Count) { New-MatchedReason 'missing-load' 'background load was not measured before every launch' }
  if ($busy -and (Get-MatchedMedian $busy) -gt $Policy.max_background_load) {
    New-MatchedReason 'busy-machine' ('other programs used {0:P0} of the processor before the median run' -f (Get-MatchedMedian $busy))
  }
  if ($Runs | Where-Object { $_.other_clients -gt 0 }) { New-MatchedReason 'busy-machine' 'another game client was running' }
}

function Get-MatchedVariantSummary([object[]]$Runs) {
  $summary = [ordered]@{ runs = $Runs.Count }
  if (-not $Runs) { return $summary }
  foreach ($name in 'p50_ms', 'p95_ms', 'p99_ms', 'max_ms', 'mean_ms', 'startup_ms', 'drain_ms', 'external_ms') {
    $values = [double[]]@($Runs | ForEach-Object { if ($name -eq 'external_ms') { $_.external_ms } else { $_.result.$name } } | Where-Object { $null -ne $_ })
    if (-not $values.Count) { continue }
    $stats = $values | Measure-Object -Average -Minimum -Maximum -StandardDeviation
    $summary[$name] = [ordered]@{ median = Get-MatchedMedian $values; lowest = $stats.Minimum; highest = $stats.Maximum
      run_spread = if ($values.Count -gt 1 -and $stats.Average -gt 0) { $stats.StandardDeviation / $stats.Average } else { $null }; per_run = $values }
  }
  $summary.throughput_per_second = 1000 / $summary.mean_ms.median
  $summary.sample_spread = Get-MatchedMedian @($Runs | ForEach-Object { $_.result.sample_spread })
  $summary.late_to_early = Get-MatchedMedian @($Runs | ForEach-Object { $_.result.drift })
  $summary.dropped = ($Runs | ForEach-Object { $_.result.dropped } | Measure-Object -Sum).Sum
  $summary
}

function Test-MatchedSameBuild($Builds) {
  $texts = foreach ($variant in $script:MatchedVariants) {
    $build = $Builds.$variant
    "$($build.commit)|$($build.source_sha256)|" + (@($build.artifacts | ForEach-Object { "$($_.path)=$($_.sha256)" } | Sort-Object) -join '|')
  }
  $texts[0] -ceq $texts[1]
}

# What the runs at one capture level show about the candidate.
function Compare-MatchedLevel([string]$Level, [object[]]$Runs, $Evidence) {
  $inputs = $Evidence.inputs; $policy = $Evidence.policy
  $mismatches = @(); $gaps = @()
  $sides = @{}
  foreach ($variant in $script:MatchedVariants) { $sides[$variant] = @($Runs | Where-Object { $_.variant -eq $variant -and $_.result }) }

  $strange = @($Runs | Where-Object { $_.problem -like 'unmatched: *' })
  if ($strange) { $mismatches += New-MatchedReason 'unmatched-output' $strange[0].problem.Substring(11) }
  if ($inputs.driver.baseline.sha256 -ne $inputs.driver.candidate.sha256) { $mismatches += New-MatchedReason 'driver-differs' 'use identical workload drivers for both checkouts' }
  if (@($Runs | Where-Object { $_.result } | ForEach-Object { $_.result.settings } | Sort-Object -Unique -CaseSensitive).Count -gt 1) { $mismatches += New-MatchedReason 'settings-differ' 'the runs report different settings' }
  $parity = @{}
  foreach ($variant in $script:MatchedVariants) {
    $parity[$variant] = @($sides[$variant] | ForEach-Object { $_.result.parity } | Sort-Object -Unique -CaseSensitive)
    if ($parity[$variant].Count -gt 1) { $gaps += New-MatchedReason 'parity-unstable' "the $variant produces different output from run to run" }
  }
  if ($parity.baseline.Count -eq 1 -and $parity.candidate.Count -eq 1 -and $parity.baseline[0] -cne $parity.candidate[0]) {
    $mismatches += New-MatchedReason 'parity-differs' "baseline $($parity.baseline[0]) and candidate $($parity.candidate[0])"
  }

  $gaps += @(Get-MatchedGaps $Runs (2 * $inputs.pairs) $inputs $policy)
  $rounds = @($Runs | Group-Object round)
  if ($rounds.Count -ne $inputs.pairs -or @($rounds | Where-Object {
    $_.Count -ne 2 -or ($_.Group.variant | Sort-Object) -join ',' -ne 'baseline,candidate' -or
    $_.Group[0].index -eq $_.Group[1].index -or [int]$_.Name -lt 0 -or [int]$_.Name -ge $inputs.pairs
  }).Count) { $gaps += New-MatchedReason 'incomplete-pair' 'each round needs one baseline and one candidate' }
  $first = @($Runs | Group-Object round | Where-Object Count -EQ 2 | ForEach-Object { ($_.Group | Sort-Object index)[0].variant })
  if (@($first | Where-Object { $_ -eq 'baseline' }).Count * 2 -ne $first.Count) { $gaps += New-MatchedReason 'unbalanced-order' 'one variant ran first more often, so drift of the machine counts against it' }
  foreach ($variant in $script:MatchedVariants) {
    $build = $Evidence.builds.$variant
    if (-not $build.commit) { $gaps += New-MatchedReason 'unidentified-build' "$($build.root) is not a checkout of its own" }
    if ($build.changed) { $gaps += New-MatchedReason 'build-changed' "$($build.root) changed while it was measured" }
  }
  if ($Evidence.power.start_on_battery -ne $Evidence.power.end_on_battery) { $gaps += New-MatchedReason 'power-changed' 'the computer changed between battery and mains' }

  $pairs = @($sides.baseline | Where-Object { $sides.candidate.round -contains $_.round } | Sort-Object round)
  $others = @($sides.candidate | Where-Object { $sides.baseline.round -contains $_.round } | Sort-Object round)
  $metrics = Compare-MatchedMetrics $pairs $others $policy
  $regressed = @($metrics.Keys | Where-Object { $metrics[$_].verdict -eq 'regressed' })
  $unclear = @($metrics.Keys | Where-Object { $metrics[$_].verdict -in 'uncertain', 'unmeasured' })
  $primary = $metrics[$policy.primary].verdict

  $reasons = @($mismatches) + @($gaps)
  $verdict = if ($mismatches) { 'mismatched' }
    elseif ($gaps) { 'inconclusive' }
    elseif ($regressed) { 'regressed' }
    elseif ($unclear -or $primary -eq 'not-worse') {
      $reasons += New-MatchedReason 'uncertain' "the pairs do not settle $((@($unclear) + @(if ($primary -eq 'not-worse') { $policy.primary })) -join ', ')"
      'inconclusive'
    } else { $primary }
  if ($verdict -in 'improved', 'regressed' -and (Test-MatchedSameBuild $Evidence.builds)) {
    $reasons += New-MatchedReason 'same-build-differs' "one build looks $verdict against itself, so the measurement is not trustworthy"
    $verdict = 'inconclusive'
  }
  [ordered]@{ verdict = $verdict; reasons = $reasons; regressed = $(if ($verdict -eq 'regressed') { $regressed } else { @() }); metrics = $metrics
    variants = [ordered]@{ baseline = Get-MatchedVariantSummary $sides.baseline; candidate = Get-MatchedVariantSummary $sides.candidate } }
}

# What each level adds to one build's own minimal runs, round by round.
function Measure-MatchedObserver([string]$Variant, [string[]]$Levels, [object[]]$Runs, $Evidence) {
  $policy = $Evidence.policy; $report = [ordered]@{}; $previous = 'minimal'
  $of = { param($level) @($Runs | Where-Object { $_.variant -eq $Variant -and $_.level -eq $level } | Sort-Object round) }
  $minimal = & $of 'minimal'
  foreach ($level in $Levels) {
    if ($level -eq 'minimal') { continue }
    $observed = & $of $level
    $reasons = @(Get-MatchedGaps $minimal $Evidence.inputs.pairs $Evidence.inputs $policy) + @(Get-MatchedGaps $observed $Evidence.inputs.pairs $Evidence.inputs $policy)
    $results = @(@($minimal) + @($observed) | Where-Object { $_.result } | ForEach-Object { $_.result })
    $differs = @()
    if (@($results.workload | Sort-Object -Unique -CaseSensitive).Count -gt 1) { $differs += New-MatchedReason 'settings-differ' "$level runs another workload than minimal" }
    if (@($results.parity | Sort-Object -Unique -CaseSensitive).Count -gt 1) { $differs += New-MatchedReason 'parity-differs' "$level changes what the workload produces" }
    $entry = [ordered]@{ verdict = $null; reasons = @($differs) + @($reasons) }
    # Preserve the descriptive delta on a busy computer. It cannot support a verdict.
    if (!$differs -and !@($reasons | Where-Object code -NE 'busy-machine').Count) {
      $entry.added_ms_per_sample = (Get-MatchedMedian $observed.result.p50_ms) - (Get-MatchedMedian $minimal.result.p50_ms)
      $entry.external = Get-MatchedRatio $minimal.external_ms $observed.external_ms
    }
    if ($reasons -or $differs) {
      $entry.verdict = if ($differs) { 'mismatched' } else { 'inconclusive' }
    } else {
      $entry.metrics = Compare-MatchedMetrics $minimal $observed $policy
      $before = & $of $previous
      $entry.over_previous = Get-MatchedRatio $before.result.p50_ms $observed.result.p50_ms
      $classes = @($entry.metrics.Values | ForEach-Object { $_.verdict })
      $entry.verdict = if ($classes -contains 'regressed') { 'significant' } elseif ($classes -contains 'uncertain' -or $classes -contains 'unmeasured') { 'uncertain' } else { 'within-tolerance' }
      $previous = $level
    }
    $report[$level] = $entry
  }
  $report
}

# Whether a level changes the answer: the candidate's ratio there against its minimal ratio.
function Compare-MatchedObservation([string]$Level, [object[]]$Runs, $Evidence, $Verdicts) {
  # Noise alone leaves pairs to compare. Any other reason means that some are missing or unlike.
  if (@($Verdicts[$Level], $Verdicts.minimal | ForEach-Object { $_.reasons } | Where-Object { $_.code -ne 'uncertain' })) { return [ordered]@{ verdict = 'inconclusive' } }
  $ratios = @{}
  foreach ($at in 'minimal', $Level) {
    $ratios[$at] = @(foreach ($round in 0..($Evidence.inputs.pairs - 1)) {
      $pair = @($Runs | Where-Object { $_.level -eq $at -and $_.round -eq $round } | Sort-Object variant)
      $pair[1].result.p50_ms / $pair[0].result.p50_ms
    })
  }
  $change = Get-MatchedRatio $ratios.minimal $ratios[$Level]
  $change.verdict = switch (Get-MatchedClass $change $Evidence.policy.steady_tolerance) { { $_ -in 'regressed', 'improved' } { 'distorted' } 'unchanged' { 'consistent' } default { 'uncertain' } }
  $change
}

function Get-MatchedBudget($Variants, $Policy) {
  $report = [ordered]@{}
  foreach ($variant in $script:MatchedVariants) {
    $report[$variant] = [ordered]@{}
    foreach ($limit in @(@('p50_ms', $Policy.budget_ms), @('p95_ms', $Policy.tail_budget_ms))) {
      if ($null -eq $limit[1]) { continue }
      $values = @(if ($Variants[$variant].Contains($limit[0])) { $Variants[$variant][$limit[0]].per_run })
      $within = @($values | Where-Object { $_ -le $limit[1] }).Count
      $report[$variant][$limit[0]] = [ordered]@{ budget_ms = $limit[1]; runs_within = $within; runs = $values.Count
        verdict = if (-not $values.Count) { 'unmeasured' } elseif ($within -eq $values.Count) { 'met' } elseif ($within) { 'uncertain' } else { 'missed' } }
    }
  }
  $report
}

# Judges an experiment directory from its raw files alone.
function Get-MatchedVerdict([string]$Directory) {
  $evidence = Get-Content -LiteralPath (Join-Path $Directory 'evidence.json') -Raw | ConvertFrom-Json
  if ($evidence.kind -ne 'wyram-matched-evidence' -or $evidence.schema -ne 1) { throw "No matched evidence of schema 1 in $Directory" }
  $runs = @(foreach ($run in $evidence.runs) {
    if ($run.role -ne 'measure') { continue }
    $result = $null; $problem = $null
    if ($run.status -ne 'ok') { $problem = if ($run.error) { "$($run.status), $($run.error)" } else { $run.status } }
    else {
      try {
        $file = Join-Path $Directory $run.output
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'the raw result is gone' }
        if ((Get-MatchedFileHash $file) -ne $run.sha256) { throw 'the raw result changed after the run' }
        $result = Read-MatchedResult $file $evidence.scenario $evidence.inputs.samples
        if ($result.level -cne $run.level) { $result = $null; throw 'unmatched: capture level differs from plan' }
      } catch { $problem = $_.Exception.InnerException ? $_.Exception.InnerException.Message : $_.Exception.Message }
    }
    $run | Add-Member -PassThru -Force -NotePropertyMembers @{ result = $result; problem = $problem }
  })
  $levels = @($script:MatchedLevels | Where-Object { $evidence.inputs.levels -contains $_ })
  $verdicts = [ordered]@{}
  foreach ($level in $levels) { $verdicts[$level] = Compare-MatchedLevel $level @($runs | Where-Object { $_.level -eq $level }) $evidence }

  $minimal = $verdicts['minimal']
  $verdict = if ($minimal) { $minimal.verdict } else { 'inconclusive' }
  $reasons = @(if ($minimal) { $minimal.reasons } else { New-MatchedReason 'no-minimal-validation' 'nothing was measured with minimal capture' })
  $gains = @($levels | Where-Object { $_ -ne 'minimal' -and $verdicts[$_].verdict -eq 'improved' })
  $rejected = @(if ($verdict -ne 'improved') { $gains })
  if ($rejected) { $reasons += New-MatchedReason 'gain-only-under-observation' "improved only with $($rejected -join ' and ') capture" }

  $observer = $null
  if ($minimal -and $levels.Count -gt 1) {
    $observer = [ordered]@{ comparison = [ordered]@{} }
    foreach ($variant in $script:MatchedVariants) { $observer[$variant] = Measure-MatchedObserver $variant $levels $runs $evidence }
    foreach ($level in $levels) { if ($level -ne 'minimal') { $observer.comparison[$level] = Compare-MatchedObservation $level $runs $evidence $verdicts } }
  }

  $missing = @($evidence.missing)
  if (-not $observer) { $missing += 'observer cost: only one capture level was run' }
  if ($null -eq $evidence.policy.budget_ms -and $null -eq $evidence.policy.tail_budget_ms) { $missing += 'budget: none was set' }
  if ($runs | Where-Object { $_.status -eq 'ok' -and $null -eq $_.background_load }) { $missing += 'background load: not measured before every run' }
  $limitations = @($runs | Where-Object { $_.result } | ForEach-Object { $_.result.limitations } | Select-Object -Unique)
  if ($evidence.power.start_on_battery) { $limitations += 'The computer ran on its battery.' }
  foreach ($variant in $script:MatchedVariants) {
    $drift = if ($minimal) { $minimal.variants[$variant].late_to_early }
    if ($drift -and ($drift -gt 1.25 -or $drift -lt 0.8)) { $limitations += "The $variant was not steady: the last quarter of its samples took $($drift.ToString('0.00', [cultureinfo]::InvariantCulture)) times as long as the first." }
    if ($runs | Where-Object { $_.variant -eq $variant -and $_.result -and $_.external_ms -and $_.result.mean_ms * $_.result.count -gt $_.external_ms }) {
      $limitations += "Samples of the $variant overlap: together they last longer than their process. Throughput is one over the mean cost, not work per second of waiting."
    }
  }
  # A relative improvement can still miss a hard limit. Keep both answers.
  $budget = if ($minimal) { Get-MatchedBudget $minimal.variants $evidence.policy }
  $blocked = @($budget.candidate.Values | Where-Object { $_ -and $_.verdict -ne 'met' }).Count -gt 0
  $soak = if ($evidence.scenario -eq 'soak') {
    $states = [ordered]@{}
    foreach ($variant in $script:MatchedVariants) {
      $states[$variant] = @(foreach ($trial in $runs) {
        if ($trial.variant -eq $variant -and $trial.level -eq 'minimal') {
          if ($trial.result.soak) { $trial.result.soak } else { 'incomplete' }
        }
      })
    }
    if (@($states.candidate | Where-Object { $_ -ne 'stable_reuse' }).Count) { $blocked = $true }
    $states
  }
  [ordered]@{
    schema = 1; kind = 'wyram-matched-verdict'; scenario = $evidence.scenario
    verdict = $verdict; claim = $verdict -eq 'improved'; primary = $evidence.policy.primary; reasons = $reasons
    regressed = @(if ($minimal) { $minimal.regressed }); rejected_gains = $rejected
    budget = $budget; soak = $soak; accepted = !$blocked -and $verdict -in 'unchanged','improved'
    levels = $verdicts; observer = $observer; policy = $evidence.policy; inputs = $evidence.inputs
    builds = $evidence.builds; missing = $missing; limitations = $limitations
  }
}

function Write-MatchedJson([string]$Path, $Value) {
  # Written beside the target first, so that stopping the script leaves whole evidence.
  $partial = "$Path.partial"
  [IO.File]::WriteAllText($partial, (ConvertTo-Json $Value -Depth 20), [Text.UTF8Encoding]::new($false))
  [IO.File]::Move($partial, $Path, $true)
}

function Write-MatchedSummary($Verdict) {
  $c = [cultureinfo]::InvariantCulture
  Write-Host "$($Verdict.scenario): $($Verdict.verdict)"
  foreach ($variant in $script:MatchedVariants) {
    foreach ($key in $Verdict.budget.$variant.Keys) {
      $b = $Verdict.budget[$variant][$key]
      Write-Host "  $variant $key budget $($b.budget_ms) ms $($b.verdict) ($($b.runs_within)/$($b.runs) within)"
    }
    if ($Verdict.soak) { Write-Host "  $variant soak $($Verdict.soak[$variant] -join ', ')" }
  }
  foreach ($reason in $Verdict.reasons) { Write-Host "  $($reason.code): $($reason.detail)" }
  foreach ($level in $Verdict.levels.Keys) {
    Write-Host "  $level capture: $($Verdict.levels[$level].verdict)"
    foreach ($name in $Verdict.levels[$level].metrics.Keys) {
      $metric = $Verdict.levels[$level].metrics[$name]
      if ($null -ne $metric.ratio) { Write-Host ([string]::Format($c, '    {0,-11}{1:0.000}x  [{2:0.000}, {3:0.000}]  {4}', $name, $metric.ratio, $metric.low, $metric.high, $metric.verdict)) }
    }
  }
  if ($Verdict.observer) {
    foreach ($variant in $script:MatchedVariants) {
      foreach ($level in $Verdict.observer[$variant].Keys) {
        $cost = $Verdict.observer[$variant][$level]
        $size = if ($cost.metrics) { [string]::Format($c, ' {0:0.00}x per sample', $cost.metrics.p50_ms.ratio) }
        Write-Host "  observing the $variant with $level capture:$size $($cost.verdict)"
      }
    }
  }
}

# PowerShell uses 1 for script errors. A budget failure blocks a relative win.
function Get-MatchedExitCode($Report) {
  if ($Report.accepted) { return 0 }
  @{ improved = 6; unchanged = 6; regressed = 3; inconclusive = 4; mismatched = 5 }[$Report.verdict]
}
