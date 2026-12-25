# One session, seen through the socket, control.ps1 and the development MCP server.
#
#   (no options)      launches its own sessions through dev-agent.ps1. A stand-in for the game
#                     answers on a real socket, so this needs no build.
#   -DataDir <path>   checks a session that is already running instead. It only reads: the
#                     requests are op=session and an operation that does not exist.
[CmdletBinding()]
param([string]$DataDir)
$ErrorActionPreference = 'Stop'
$clock = [Diagnostics.Stopwatch]::StartNew()
$root = Split-Path -Parent $PSScriptRoot
$utf8 = [Text.UTF8Encoding]::new($false)
$directory = Join-Path $root ('.tools\control-adapter-test\' + [guid]::NewGuid().ToString('N'))
$experiments = Join-Path $directory 'experiments'
$launcher = Join-Path $directory 'launcher.ps1'
$release = Join-Path $directory 'release'

$standIn = @'
param([string]$Profile, [string]$World, [string]$Seed)
$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false)
$token = [guid]::NewGuid().ToString('N')
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
$listener.Start()
$endpoint = Join-Path $env:WYRAM_DATA_DIR 'control.json'
[IO.File]::WriteAllText("$endpoint.new", (@{ host = '127.0.0.1'; port = $listener.LocalEndpoint.Port; token = $token } | ConvertTo-Json -Compress), $utf8)
Move-Item -LiteralPath "$endpoint.new" -Destination $endpoint
while (-not (Test-Path -LiteralPath $env:WYRAM_TEST_RELEASE)) {
  if (-not $listener.Pending()) { Start-Sleep -Milliseconds 20; continue }
  $client = $listener.AcceptTcpClient()
  $stream = $client.GetStream()
  $line = [IO.StreamReader]::new($stream, $utf8).ReadLine()
  [IO.File]::AppendAllText((Join-Path $env:WYRAM_DATA_DIR 'requests.log'), "$line`n", $utf8)
  $request = $line | ConvertFrom-Json
  $reply = if ($request.token -cne $token) { '{"ok":false,"error":"unauthorized"}' }
    elseif ($request.op -eq 'session') { '{"ok":true,"build":"dev","mode":"interactive","profile":"' + $Profile + '","plugins":{"wyram":"0.1.0"},"operations":["session","status"]}' }
    elseif ($request.op -eq 'status') { '{"ok":true,"name":"temp' + [char]0xEA + 'te","nested":{"a":[[[[1.5]]]]}}' }
    elseif ($request.op -eq 'leak') { '{"ok":true,"token":"' + $token + '"}' }
    elseif ($request.op -eq 'silent') { '' }
    else { '{"ok":false,"error":"invalid_request"}' }
  $bytes = $utf8.GetBytes("$reply`n")
  $stream.Write($bytes, 0, $bytes.Length)
  $client.Dispose()
}
$listener.Stop()
'@

function Write-Stage($name) { Write-Verbose ('{0,5:n1}s {1}' -f $clock.Elapsed.TotalSeconds, $name) }
function Assert($condition, $message) { if (-not $condition) { throw $message } }

function Start-Script($script, $arguments) {
  $info = [Diagnostics.ProcessStartInfo]::new()
  $info.FileName = 'powershell.exe'
  $info.Arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot $script)`" $arguments"
  # An MCP client starts the server from any folder.
  $info.WorkingDirectory = [IO.Path]::GetTempPath()
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardInput = $true
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  $info.StandardOutputEncoding = $utf8
  $info.StandardErrorEncoding = $utf8
  if (-not $DataDir) {
    $info.EnvironmentVariables['WYRAM_EXPERIMENT_ROOT'] = $experiments
    $info.EnvironmentVariables['WYRAM_DATA_DIR'] = Join-Path $directory 'player'
    $info.EnvironmentVariables['WYRAM_TEST_RELEASE'] = $release
  }
  $process = [Diagnostics.Process]::Start($info)
  [pscustomobject]@{ Process = $process; Stderr = $process.StandardError.ReadToEndAsync() }
}
function Stop-Script($started) {
  if (-not $started.Process) { return }
  if (-not $started.Process.HasExited) { & taskkill.exe /PID $started.Process.Id /T /F | Out-Null }
  $started.Process.Dispose()
  $started.Process = $null
}

function Read-Endpoint($data) { [IO.File]::ReadAllText((Join-Path $data 'control.json')) | ConvertFrom-Json }

# The protocol itself, without either adapter.
function Invoke-Socket($data, $op) {
  $endpoint = Read-Endpoint $data
  $client = [Net.Sockets.TcpClient]::new('127.0.0.1', [int]$endpoint.port)
  try {
    $client.ReceiveTimeout = 10000
    $bytes = $utf8.GetBytes((@{ op = $op; token = $endpoint.token } | ConvertTo-Json -Compress) + "`n")
    $client.GetStream().Write($bytes, 0, $bytes.Length)
    [IO.StreamReader]::new($client.GetStream(), $utf8).ReadLine()
  } finally { $client.Dispose() }
}

# Starting PowerShell is most of this test's time, so commands that do not depend on each other
# are started together and waited for afterwards.
function Start-Cli($json, $data) {
  $arguments = '-Json "' + $json.Replace('"', '\"') + '"'
  if ($data) { $arguments += " -DataDir `"$data`"" }
  $started = Start-Script 'control.ps1' $arguments
  $script:launched += $started
  $started | Add-Member Stdout $started.Process.StandardOutput.ReadToEndAsync() -PassThru
}
function Wait-Cli($started) {
  try {
    Assert $started.Process.WaitForExit(60000) 'control.ps1 hung'
    [pscustomobject]@{ ExitCode = $started.Process.ExitCode; Output = $started.Stdout.Result.Trim(); Errors = $started.Stderr.Result }
  } finally { Stop-Script $started }
}
function Invoke-Cli($json, $data) { Wait-Cli (Start-Cli $json $data) }

function Send-Mcp($server, $text) {
  $bytes = $utf8.GetBytes("$text`n")
  $server.Process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
  $server.Process.StandardInput.BaseStream.Flush()
}
function Read-Mcp($server) {
  $line = $server.Process.StandardOutput.ReadLineAsync()
  Assert $line.Wait(60000) 'The MCP server did not answer'
  if (-not $line.Result) {
    [void]$server.Process.WaitForExit(5000)
    throw "The MCP server closed its output: $(if ($server.Process.HasExited) { $server.Stderr.Result })"
  }
  $message = ConvertFrom-Json -InputObject $line.Result
  Assert ($message.jsonrpc -eq '2.0') "Not a JSON-RPC message: $($line.Result)"
  $message
}
function Invoke-Mcp($server, $text) { Send-Mcp $server $text; Read-Mcp $server }
function Invoke-McpTool($server, $name, $arguments = '{}') {
  $answer = Invoke-Mcp $server ('{"jsonrpc":"2.0","id":"call","method":"tools/call","params":{"name":"' + $name + '","arguments":' + $arguments + '}}')
  Assert ($answer.id -ceq 'call' -and $answer.result.content[0].type -eq 'text') "Not a tool result: $($answer | ConvertTo-Json -Depth 8 -Compress)"
  [pscustomobject]@{ Text = $answer.result.content[0].text; IsError = $answer.result.isError }
}
function Start-Mcp($data) {
  $server = Start-Script 'mcp-server.ps1' $(if ($data) { "-DataDir `"$data`"" })
  $hello = Invoke-Mcp $server '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}'
  Assert ($hello.id -eq 0 -and $hello.result.protocolVersion -eq '2025-06-18' -and $null -ne $hello.result.capabilities.tools -and $hello.result.serverInfo.name) 'Bad initialize result'
  Send-Mcp $server '{"jsonrpc":"2.0","method":"notifications/initialized"}'
  $server
}
function Close-Mcp($server) {
  $server.Process.StandardInput.Close()
  $rest = $server.Process.StandardOutput.ReadToEndAsync()
  Assert $server.Process.WaitForExit(30000) 'The MCP server outlived its input'
  Assert ($server.Process.ExitCode -eq 0) "The MCP server failed: $($server.Stderr.Result)"
  Assert (-not $rest.Result) "The MCP server wrote outside the protocol: $($rest.Result)"
}

# The same answers through all three, and no token in any of them.
function Test-Adapters($data, $select) {
  $token = (Read-Endpoint $data).token
  $cli = Start-Cli '{"op":"session"}' $select
  $refused = Start-Cli '{"op":"no_such_operation"}' $select
  $server = Start-Mcp $select
  try {
    $tools = (Invoke-Mcp $server '{"jsonrpc":"2.0","id":1,"method":"tools/list"}').result.tools
    Assert ((($tools | ForEach-Object { $_.name }) -join ',') -eq 'wyram_session,wyram_control') 'Unexpected tools'
    foreach ($tool in $tools) { Assert ($tool.description -and $tool.inputSchema.type -eq 'object') "Bad tool $($tool.name)" }

    $direct = Invoke-Socket $data 'session'
    $session = $direct | ConvertFrom-Json
    Assert ($session.ok -eq $true) "op=session failed: $direct"
    Assert ($session.build -in 'dev', 'test') "Unknown build: $direct"
    Assert ($session.mode -in 'interactive', 'headless') "Unknown mode: $direct"
    Assert ($session.profile -in 'dev', 'perf', 'unknown') "Unknown profile: $direct"
    Assert ($session.plugins -is [pscustomobject]) "No plugins: $direct"
    Assert ('session' -in $session.operations) "Session is not an advertised operation: $direct"
    $cli = Wait-Cli $cli
    $mcp = Invoke-McpTool $server 'wyram_session'
    $call = Invoke-McpTool $server 'wyram_control' '{"op":"session"}'
    Assert ($cli.ExitCode -eq 0 -and $cli.Output -ceq $direct) "The CLI disagrees: $($cli.Output) $($cli.Errors)"
    Assert (-not $mcp.IsError -and $mcp.Text -ceq $direct) "MCP disagrees: $($mcp.Text)"
    Assert ($call.Text -ceq $direct) "The generic MCP tool disagrees: $($call.Text)"

    $direct = Invoke-Socket $data 'no_such_operation'
    Assert (($direct | ConvertFrom-Json).ok -eq $false) "An unsupported operation was accepted: $direct"
    $refused = Wait-Cli $refused
    $refusedMcp = Invoke-McpTool $server 'wyram_control' '{"op":"no_such_operation"}'
    Assert ($refused.ExitCode -eq 1 -and $refused.Output -ceq $direct) "The CLI refuses differently: $($refused.Output)"
    Assert ($refusedMcp.IsError -and $refusedMcp.Text -ceq $direct) "MCP refuses differently: $($refusedMcp.Text)"

    Close-Mcp $server
    $seen = $cli.Output, $cli.Errors, $mcp.Text, $call.Text, $refused.Output, $refused.Errors, $refusedMcp.Text, $server.Stderr.Result -join "`n"
    Assert (-not $seen.Contains($token)) 'An adapter showed the connection token'
  } finally { Stop-Script $server }
}

$launched = @()
if ($DataDir) {
  Test-Adapters ([IO.Path]::GetFullPath($DataDir)) ([IO.Path]::GetFullPath($DataDir))
  Write-Host 'The running session answers alike through the socket, the CLI and MCP'
  return
}

function Start-Session {
  $known = @(Get-ChildItem -LiteralPath $experiments -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
  $started = Start-Script 'dev-agent.ps1' "-Profile perf -Launcher `"$launcher`""
  $script:launched += $started
  $script:sessions += $started
  # The launcher's output is read so that it can never fill its pipe.
  $started | Add-Member Stdout $started.Process.StandardOutput.ReadToEndAsync()
  $deadline = [DateTime]::UtcNow.AddSeconds(60)
  while ($true) {
    $data = Get-ChildItem -LiteralPath $experiments -Directory -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notin $known -and (Test-Path -LiteralPath (Join-Path $_.FullName 'control.json')) }
    if ($data) { return $data.FullName }
    if ([DateTime]::UtcNow -gt $deadline -or $started.Process.HasExited) { throw 'The session never started' }
    Start-Sleep -Milliseconds 50
  }
}
function Read-Requests($data) { @([IO.File]::ReadAllLines((Join-Path $data 'requests.log')) | ForEach-Object { ConvertFrom-Json -InputObject $_ }) }

$server = $null
$sessions = @()
New-Item -ItemType Directory -Force -Path (Join-Path $directory 'player') | Out-Null
[IO.File]::WriteAllText($launcher, $standIn)
try {
  # Without a session there is nothing to choose, and the player's own endpoint is not a fallback.
  [IO.File]::WriteAllText((Join-Path $directory 'player\control.json'), '{"port":1,"token":"player-secret"}')
  $none = Start-Cli '{"op":"status"}'
  # An unreadable endpoint is reported without showing what it holds.
  New-Item -ItemType Directory -Force -Path (Join-Path $directory 'broken') | Out-Null
  [IO.File]::WriteAllText((Join-Path $directory 'broken\control.json'), '{"port":1,"token":player-secret}')
  $broken = Start-Cli '{"op":"status"}' (Join-Path $directory 'broken')
  # The MCP server is started before the game, as an editor would, and finds it later.
  $server = Start-Mcp
  $none = Wait-Cli $none
  Assert ($none.ExitCode -eq 1 -and $none.Errors -match 'No agent session is running') "No session: $($none.Output) $($none.Errors)"
  $broken = Wait-Cli $broken
  Assert ($broken.ExitCode -eq 1 -and ($broken.Errors + $broken.Output) -notmatch 'player-secret') "Broken endpoint: $($broken.Errors)"
  $none = Invoke-McpTool $server 'wyram_session'
  Assert ($none.IsError -and $none.Text -match 'No agent session is running') "No session over MCP: $($none.Text)"

  Write-Stage 'no session'
  $first = Start-Session
  Write-Stage 'launched'
  Test-Adapters $first
  Write-Stage 'three adapters'

  # Requests are labelled with their adapter, or with the caller's own label, and always
  # carry the endpoint's token.
  $token = (Read-Endpoint $first).token
  $before = (Read-Requests $first).Count
  $commands = '{"op":"status"}', '{"op":"status","actor":"bench","token":"forged"}', '{"op":"status","Token":"forged","Actor":"cased"}', '{"op":"leak","actor":"leak"}'
  $results = @(@($commands | ForEach-Object { Start-Cli $_ }) | ForEach-Object { Wait-Cli $_ })
  Invoke-McpTool $server 'wyram_session' | Out-Null
  Invoke-McpTool $server 'wyram_control' '{"op":"status","token":"forged","radius":1.5}' | Out-Null
  Invoke-McpTool $server 'wyram_session' '{"actor":"scout"}' | Out-Null
  $requests = @(Read-Requests $first | Select-Object -Skip $before)
  Assert ((($requests | ForEach-Object { $_.actor } | Sort-Object) -join ',') -ceq 'bench,cased,cli,leak,mcp,mcp,scout') "Actors: $(($requests | ForEach-Object { $_.actor }) -join ',')"
  Assert (-not ($requests | Where-Object { $_.token -cne $token })) 'A caller replaced the token'
  Assert (@($requests | Where-Object { $_.radius -eq 1.5 }).Count -eq 1) 'An argument was lost'
  $sent = [IO.File]::ReadAllText((Join-Path $first 'requests.log'))
  Assert (-not $sent.Contains('forged')) 'A forged token was sent on'

  # Text and nesting arrive as the engine sent them, except for a token.
  $status = Invoke-Socket $first 'status'
  Assert ($results[0].Output -ceq $status) 'The CLI changed a response'
  Assert ((Invoke-McpTool $server 'wyram_control' '{"op":"status"}').Text -ceq $status) 'MCP changed a response'
  Assert ($results[3].Output -match 'redacted' -and -not $results[3].Output.Contains($token)) 'The CLI passed a token on'
  Assert (-not (Invoke-McpTool $server 'wyram_control' '{"op":"leak"}').Text.Contains($token)) 'MCP passed a token on'
  Assert (Invoke-McpTool $server 'wyram_control' '{"op":"silent"}').IsError 'An empty response passed as success'

  Write-Stage 'labels and tokens'

  # A bad message gets the JSON-RPC error for it, and the server keeps serving.
  foreach ($case in @(
      @('{"jsonrpc":', -32700),
      @('[]', -32600),
      @('7', -32600),
      @('{"jsonrpc":"2.0","id":5}', -32600),
      @('{"jsonrpc":"2.0","id":5,"method":"resources/list"}', -32601),
      @('{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"made_up"}}', -32602),
      @('{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"wyram_control","arguments":[1]}}', -32602))) {
    $answer = Invoke-Mcp $server $case[0]
    Assert ($answer.error.code -eq $case[1] -and $answer.error.message) "$($case[0]) gave $($answer | ConvertTo-Json -Compress)"
    Assert ($answer.id -eq $(if ($case[0] -match '"id":5') { 5 })) "$($case[0]) gave the wrong id"
  }
  Send-Mcp $server '{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":5}}'
  $ping = Invoke-Mcp $server '{"jsonrpc":"2.0","id":6,"method":"ping"}'
  Assert ($ping.id -eq 6 -and $ping.result -is [pscustomobject]) 'Ping failed'
  $future = Invoke-Mcp $server '{"jsonrpc":"2.0","id":7,"method":"initialize","params":{"protocolVersion":"2999-01-01"}}'
  Assert ($future.result.protocolVersion -match '\A20\d\d-\d\d-\d\d\z') 'No supported version was offered'

  # With two sessions, neither receives a request that does not name one.
  $second = Start-Session
  Write-Stage 'bad messages, second session'
  Invoke-Socket $second 'status' | Out-Null
  $counts = (Read-Requests $first).Count, (Read-Requests $second).Count
  $cli = Invoke-Cli '{"op":"session"}'
  $mcp = Invoke-McpTool $server 'wyram_session'
  Assert ($cli.ExitCode -eq 1 -and -not $cli.Output -and $cli.Errors -match '2 agent sessions are running') "Ambiguous CLI: $($cli.Output) $($cli.Errors)"
  Assert ($mcp.IsError -and $mcp.Text -match '2 agent sessions are running' -and $mcp.Text.Contains($first) -and $mcp.Text.Contains($second)) "Ambiguous MCP: $($mcp.Text)"
  Assert ((Read-Requests $first).Count -eq $counts[0] -and (Read-Requests $second).Count -eq $counts[1]) 'An ambiguous request was delivered'
  Test-Adapters $second $second
  Assert ((Read-Requests $first).Count -eq $counts[0]) 'A request reached the wrong session'

  Write-Stage 'two sessions'
  Close-Mcp $server
  [IO.File]::WriteAllText($release, '')
  foreach ($started in $sessions) {
    Assert $started.Process.WaitForExit(30000) 'A session did not end'
    Assert ($started.Process.ExitCode -eq 0) "A session failed: $($started.Stderr.Result)"
  }
} finally {
  if ($server) { Stop-Script $server }
  foreach ($started in $launched) { Stop-Script $started }
  Remove-Item -LiteralPath $directory -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host 'The socket, the CLI and MCP agree on a session (found, named, ambiguous, refused, malformed)'
