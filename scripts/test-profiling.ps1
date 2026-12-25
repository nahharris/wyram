param([ValidateSet('dev','perf')][string]$Profile='perf')
$ErrorActionPreference='Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
. (Join-Path $PSScriptRoot 'control-client.ps1')
$run=Join-Path $PWD ('.tools\graphical-session-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$env:WYRAM_DATA_DIR=Join-Path $run 'source'
$env:WYRAM_EXPERIMENT_ROOT=Join-Path $run 'experiments'
$env:WYRAM_CLIENT=$null
$env:WYRAM_CLIENT_METRICS=$null
$env:WYRAM_NEAR_VIEW_RADIUS='3'
$env:WYRAM_DISTANT_RINGS='3'
$env:ERL_FLAGS='+S 4:4 +sbwt none'
$exe = if ($Profile -eq 'perf') { 'perf' } else {'debug'}
$expect = Join-Path $PWD "native\target\$exe\wyram_client.exe"
$proc=Start-Process -FilePath powershell.exe -WindowStyle Hidden -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File scripts/dev-agent.ps1 -Profile $Profile -Seed 2026 -Capture deep -Persist" -RedirectStandardOutput "$run\out.log" -RedirectStandardError "$run\err.log"
function Get-Reply($command) { Invoke-ControlRequest $data ([pscustomobject]$command) 'profile-test' | ConvertFrom-Json }
function Find-OwnedWindow {
  foreach ($app in @(Get-Process -Name wyram_client -ErrorAction SilentlyContinue)) {
    if ($app.Path -ne $expect -or $app.StartTime -lt $proc.StartTime -or !$app.MainWindowHandle.ToInt64()) {continue}
    $node = $app.Id
    for ($i=0; $i -lt 12 -and $node; $i++) {
      $node=(Get-CimInstance Win32_Process -Filter "ProcessId=$node").ParentProcessId
      if ($node -eq $proc.Id) { return $app }
    }
  }
}
Write-Output "Run folder $run"
$deadline=[DateTime]::UtcNow.AddSeconds(180)
try {
  do {
    if ($proc.HasExited) { Get-Content "$run\err.log" -Tail 15; throw 'Game ended early' }
    if ([DateTime]::UtcNow -gt $deadline) {throw 'Timeout waiting for endpoint and window'}
    Start-Sleep -Milliseconds 500
    $agent = @(Get-AgentSessions)
    if ($agent.Count -eq 1) {$data=$agent[0].dataDir}
    if ($data -and (Test-Path -LiteralPath "$data\control.json")) {
      $client=Find-OwnedWindow
      if ($client) {$state=Get-Reply @{op='status'}}
    }
  } until ($client -and $state.player.grounded -and $state.player.input_sequence -gt 0)
  $session = Get-Reply @{op='session'}
  if ($session.profile -ne $Profile -or $session.mode -ne 'interactive') {throw 'Wrong session'}
  $session | ConvertTo-Json -Compress
  function Save-Result($name,$value) {
    $value | ConvertTo-Json -Depth 32 -Compress | Set-Content -LiteralPath (Join-Path $run "$name.json") -Encoding utf8
  }
  Save-Result session $session
  $stacks=Get-Reply @{op='stacks';workload='known';duration_ms=800}
  Save-Result stacks $stacks
  $profile=Get-Reply @{op='profile';owner='workload';duration_ms=250}
  Save-Result profile $profile
  if (@($profile.gc.events | Where-Object { $_.time_us -lt $profile.time_us -or $_.time_us -gt ($profile.time_us + $profile.elapsed_us) }).Count) { throw 'GC clock outside capture' }
  $null=Get-Reply @{op='capture';focus='packets'}
  Start-Sleep -Milliseconds 500
  $inputs=Get-Reply @{op='trace';kind='step_input'}
  Save-Result step_input $inputs
  if (!$inputs.events.Count) {throw 'No input reached a step'}
  $null=Get-Reply @{op='capture';focus='abilities'}
  Start-Sleep -Milliseconds 300
  $null=Get-Reply @{op='capture';focus='off'}
  $steps=Get-Reply @{op='trace';kind='abilities'}
  Save-Result abilities $steps
  $seam=Get-Reply @{op='set_block';x=-1;y=1005;z=0;block='wyram:stone'}
  $sweep=Get-Reply @{op='sweep';from=@(0.5,1005.0,0.5);by=@(-1,0,0);radius=0.25;height=0.75}
  Save-Result sweep $sweep
  $denied=Get-Reply @{op='player_edit';x=123456;y=4;z=90;block=0}
  Save-Result rejected (Get-Reply @{op='edit';event=$denied.event})
  # Keep the floor one chunk below the edited block so removing it empties its mesh.
  $floor=Get-Reply @{op='set_block';x=0;y=991;z=3;block='wyram:stone'}
  $move=Get-Reply @{op='teleport';x=0.5;y=994.0;z=3.5;yaw=0;pitch=0}
  if (!$floor.ok -or !$move.ok) { throw 'Could not prepare the view' }
  Start-Sleep -Seconds 2
  $edit=Get-Reply @{op='player_edit';x=0;y=993;z=0;block='wyram:stone'}
  if (!$edit.ok) { throw "Player edit refused $($edit.error)" }
  $deadline=[DateTime]::UtcNow.AddSeconds(12)
  do {
    Start-Sleep -Milliseconds 200
    $receipt=Get-Reply @{op='edit';event=$edit.event}
    if ($receipt.presentation -is [ValueType] -and !$frame.ok) {
      $frame=Get-Reply @{op='frame';frame_id=$receipt.presentation}
    }
  } until (($receipt.persistence -eq 'saved' -and $frame.ok) -or [DateTime]::UtcNow -gt $deadline)
  Save-Result receipt $receipt
  Save-Result frame $frame
  $packets=Get-Reply @{op='packets';kind='input'}
  Save-Result packets $packets
  if (!$profile.ok -or !$profile.gc.completed -or !$steps.events.Count) {throw 'Missing process or ability evidence'}
  if (!$seam.ok -or $sweep.outcome -ne 'blocked' -or $sweep.contacts[0].revision -ne $seam.revision) {throw 'Missing collision evidence'}
  if ($denied.error -ne 'out_of_reach' -or $receipt.persistence -ne 'saved' -or !$frame.ok -or !$packets.events.Count) {throw 'Missing edit, frame or input evidence'}
  if ($frame.frame.frame_id -ne $receipt.presentation -or $frame.gpu.frame_id -ne $receipt.presentation) { throw 'Wrong frame attribution' }
  $remove=Get-Reply @{op='player_edit';x=0;y=993;z=0;block=0}
  if (!$remove.ok) { throw "Player removal refused $($remove.error)" }
  $deadline=[DateTime]::UtcNow.AddSeconds(12)
  do {
    Start-Sleep -Milliseconds 200
    $empty=Get-Reply @{op='edit';event=$remove.event}
  } until ($empty.presentation_kind -eq 'present_empty' -or [DateTime]::UtcNow -gt $deadline)
  Save-Result removal $empty
  if ($receipt.presentation_kind -ne 'present' -or $empty.presentation_kind -ne 'present_empty' -or
      $empty.presentation -le $receipt.presentation -or $empty.revision -le $receipt.revision) { throw 'Missing or obsolete mesh removal' }
  Write-Host "Last block removed on frame $($empty.presentation)."
  if (!$stacks.engine.known.recovered -or !$stacks.native.samples) {throw 'Missing CPU stack evidence'}
  [xml]$graph = Get-Content -LiteralPath $stacks.files.flame_graph -Raw
  # Optimized builds can inline chunk_mesh::layers into MeshJob::build.
  if (!$graph.svg -or $graph.OuterXml -notmatch 'known_mesh' -or $graph.OuterXml -notmatch 'MeshJob::build|chunk_mesh') { throw 'Native mesh path not symbolized in flame graph' }
  Write-Host "Region $($receipt.owner) saved revision $($receipt.revision), presented on frame $($receipt.presentation)."
  Write-Host "GPU $($frame.gpu.status), $($frame.frame.passes.Count) passes. CPU samples $($stacks.engine.samples) engine, $($stacks.native.samples) native."
} finally {
  if ($client -and !$client.HasExited) { [void]$client.CloseMainWindow() }
  if (!$proc.WaitForExit(25000)) { taskkill.exe /PID $proc.Id /T /F | Out-Null }
}
if ($proc.ExitCode) {throw 'Game exited abnormally'}
