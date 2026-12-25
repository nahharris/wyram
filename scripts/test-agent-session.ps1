# Launch the real game with a deterministic port peer in place of a graphics adapter.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'control-client.ps1')
$directory = Join-Path $root ('.tools\session-test\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $directory | Out-Null
$client = Join-Path $directory 'client.exe'
rustc (Join-Path $root 'test\fixtures\session-client.rs') -o $client
if ($LASTEXITCODE) { throw 'Session client build failed' }

function Invoke-Game($request) {
  Invoke-ControlRequest $data ([pscustomobject]$request) 'smoke' | ConvertFrom-Json
}
function Wait-Until($operation, $condition) {
  $deadline = [DateTime]::UtcNow.AddSeconds(240)
  while (-not (& $condition)) {
    if ($process.HasExited) { throw "Session exited during $operation. $($stdout.Result) $($stderr.Result)" }
    if ([DateTime]::UtcNow -gt $deadline) { throw "Timed out waiting for $operation" }
    Start-Sleep -Milliseconds 100
  }
}
function Send-Input($packet) {
  $path = Join-Path $data "input-$($packet.sequence).json"
  Write-AgentJson "$path.tmp" $packet
  Move-Item -LiteralPath "$path.tmp" -Destination $path
}

foreach ($profile in 'dev', 'perf') {
  $data = Join-Path $directory $profile
  $info = [Diagnostics.ProcessStartInfo]::new()
  $info.FileName = 'powershell.exe'
  $info.Arguments = '-NoProfile -ExecutionPolicy Bypass -File scripts/dev-agent.ps1 -Profile ' + $profile + ' -DataDir "' + $data + '"'
  $info.WorkingDirectory = $root
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $info.RedirectStandardError = $true
  $info.EnvironmentVariables['WYRAM_DATA_DIR'] = Join-Path $directory 'player'
  $info.EnvironmentVariables['WYRAM_EXPERIMENT_ROOT'] = Join-Path $directory 'experiments'
  $info.EnvironmentVariables['WYRAM_CLIENT'] = $client
  $info.EnvironmentVariables.Remove('WYRAM_WORLD')
  $info.EnvironmentVariables.Remove('WYRAM_SEED')
  if ($profile -eq 'perf') {
    # Open a copy of the edit made by the first engine.
    $info.EnvironmentVariables['WYRAM_DATA_DIR'] = Join-Path $directory 'dev'
    $info.Arguments += ' -CopySave default'
  }
  $process = [Diagnostics.Process]::Start($info)
  $stdout = $process.StandardOutput.ReadToEndAsync()
  $stderr = $process.StandardError.ReadToEndAsync()
  try {
    Wait-Until 'a live endpoint' { Read-AgentJson (Join-Path $data 'control.json') }
    $endpoint = Read-ControlEndpoint $data
    if ($endpoint.token -eq $lastToken) { throw 'Session reused a token' }
    $lastToken = $endpoint.token
    $tcp = [Net.Sockets.TcpClient]::new('127.0.0.1', $endpoint.port)
    try {
      $tcp.ReceiveTimeout = 5000
      $writer = [IO.StreamWriter]::new($tcp.GetStream(), [Text.UTF8Encoding]::new($false))
      $writer.WriteLine('{"op":"status","token":"wrong"}')
      $writer.Flush()
      $response = [IO.StreamReader]::new($tcp.GetStream()).ReadLine() | ConvertFrom-Json
      if ($response.error -ne 'unauthorized') { throw 'Expected rejection without the session token' }
    } finally { $tcp.Dispose() }
    & (Join-Path $PSScriptRoot 'test-control-adapters.ps1') -DataDir $data
    Wait-Until 'grounded player' { (Invoke-Game @{op='status'}).player.grounded }
    $stall = Invoke-Game @{op='profile';owner='workload';duration_ms=300}
    if (!$stall.ok -or $stall.mailbox_us -lt 20000 -or !$stall.gc.completed) { throw 'Stall did not expose mailbox and collection evidence' }
    # The copied save already contains a block at the origin of the save test.
    $lane = if ($profile -eq 'dev') { 2 } else { 4 }
    $wall = Invoke-Game @{op='set_block';x=-1;y=1005;z=$lane;block='wyram:stone'}
    $hit = Invoke-Game @{op='sweep';from=@(0.5,1005,($lane+0.5));by=@(-1,0,0);radius=0.25;height=0.75}
    if (!$wall.ok -or $hit.outcome -ne 'blocked' -or $hit.contacts[0].revision -ne $wall.revision -or
        ($hit.contacts[0].cell -join ',') -ne "-1,1005,$lane") { throw "Wrong seam revision: $($hit | ConvertTo-Json -Compress -Depth 6)" }
    $refused = Invoke-Game @{op='player_edit';x=100000;y=100;z=0;block=0}
    if ((Invoke-Game @{op='edit';event=$refused.event}).rule -ne 'out_of_reach') { throw 'Missing player edit rule' }
    $player = (Invoke-Game @{op='status'}).player
    $packet = @{type='input'; sequence=1; epoch=$player.epoch; forward=0.0; right=0.0; yaw=0.0; pitch=0.0; running=$false; jump=$false; jump_request=1}
    Send-Input $packet
    $batch = Join-Path $data 'batch.json'
    Wait-Until 'a marked jump snapshot' { Test-Path -LiteralPath $batch }
    $shown = (Read-AgentJson $batch).characters | Where-Object { $_.id -eq 'player' }
    $packet.sequence = 2
    $packet.jump_frame = @($shown.trace_jump, $shown.sequence, 42)
    Send-Input $packet
    $query = @{op='trace'; cause=$shown.trace_jump}
    Wait-Until 'frame receipt' { (Invoke-Game $query).events.Count -eq 2 }
    $events = (Invoke-Game $query).events
    if ($events[0].outcome -ne 'takeoff' -or $events[1].frame -ne 42 -or $events[1].snapshot -ne $shown.sequence) { throw 'Broken jump trace' }
    $look = @{op='inspect'; at=@(0,1005,0); radius=0}
    if ($profile -eq 'perf' -and (Invoke-Game $look).blocks[0].name -ne 'wyram:stone') {
      throw 'The copied save lost the first edit'
    }
    $block = if ($profile -eq 'dev') { 'wyram:stone' } else { 0 }
    $commands = @(
      @{op='set_block'; x=0; y=1005; z=0; block=$block},
      @{op='set_block'; x=0; y=2000; z=0; block=0},
      @{op='set_sky'; hour=18}, @{op='set_sky'; hour=25},
      @{op='teleport'; x=0.5; y=1000; z=0.5}, @{op='teleport'; x=9999999; y=0; z=0}
    )
    $success = $true
    foreach ($command in $commands) {
      $reply = Invoke-Game $command
      $record = (Invoke-Game @{op='trace'; cause=$reply.event}).events[0]
      if ($reply.ok -ne $success -or $record.ok -ne $success -or $record.actor -ne 'smoke' -or $record.op -ne $command.op) {
        throw "Missing or incorrect intervention for $($command.op) $($reply | ConvertTo-Json -Compress)"
      }
      $success = -not $success
    }
    [IO.File]::WriteAllText((Join-Path $data 'exit'), '')
    if (-not $process.WaitForExit(30000) -or $process.ExitCode) { throw 'Failed to stop the game' }
    if (Test-Path -LiteralPath (Join-Path $data 'control.json')) { throw 'Stale session endpoint after exit' }
    $saved = Get-ChildItem -LiteralPath (Join-Path $directory 'dev\worlds\default') -Recurse -File |
      Sort-Object FullName | ForEach-Object { [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName)) }
    if ($profile -eq 'dev') { $original = $saved -join ',' }
    elseif (($saved -join ',') -ne $original) { throw 'Copy edits changed the original save' }
  } finally {
    if (-not $process.HasExited) { & taskkill.exe /PID $process.Id /T /F | Out-Null }
    $process.Dispose()
  }
  Write-Host "Launched $profile session passed authentication, adapter and jump protocol checks"
}
