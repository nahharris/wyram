# The local control protocol, shared by control.ps1 and mcp-server.ps1: find a session, send it
# one JSON line, return its one JSON line. The connection token stays in here. It is never
# taken from a caller, and never part of a response or an error.
. (Join-Path $PSScriptRoot 'agent-experiment.ps1')

# The named directory, or the only running agent session. Never a guess between sessions, and
# never the player's own game: that takes an explicit directory.
function Resolve-ControlDataDirectory([string]$DataDir) {
  if ($DataDir) { return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DataDir) }
  # A session that is still starting counts too. It may be the one the caller means.
  $sessions = @(Get-AgentSessions)
  if ($sessions.Count -eq 0) { throw 'No agent session is running. Start one with "mise run dev:agent", or name a data directory with -DataDir.' }
  if ($sessions.Count -gt 1) {
    throw "$($sessions.Count) agent sessions are running. Name one with -DataDir:`n$(($sessions | ForEach-Object { $_.dataDir }) -join "`n")"
  }
  $sessions[0].dataDir
}

function Read-ControlEndpoint([string]$DataDirectory) {
  $path = Join-Path $DataDirectory 'control.json'
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "No control endpoint in $DataDirectory. The session is still starting, has ended, or was started without one." }
  # A parser's own message can quote the file, and so the token.
  $endpoint = Read-AgentJson $path
  $port = $endpoint.port -as [int]
  if (-not $port -or $port -lt 1 -or $port -gt 65535 -or $endpoint.token -isnot [string] -or -not $endpoint.token) { throw "The control endpoint in $DataDirectory is unreadable." }
  [pscustomobject]@{ port = $port; token = $endpoint.token }
}

# Sends a request object and returns the response line as the engine wrote it. Label names the
# adapter, for a request that does not name its own actor.
function Invoke-ControlRequest([string]$DataDir, [pscustomobject]$Request, [string]$Label) {
  $directory = Resolve-ControlDataDirectory $DataDir
  $endpoint = Read-ControlEndpoint $directory
  $actor = if ($null -ne $Request.actor) { $Request.actor } else { $Label }
  # Names are matched without case, so that no spelling of token gets through.
  $message = $Request | Select-Object -Property * -ExcludeProperty token, actor
  $message | Add-Member -NotePropertyMembers ([ordered]@{ actor = $actor; token = $endpoint.token }) -Force
  $payload = $message | ConvertTo-Json -Depth 32 -Compress

  $tcp = [Net.Sockets.TcpClient]::new()
  try {
    try { $tcp.Connect('127.0.0.1', $endpoint.port) } catch { throw "The session in $directory does not accept connections. It may have ended." }
    $tcp.ReceiveTimeout = 5000
    $tcp.SendTimeout = 5000
    $encoding = [Text.UTF8Encoding]::new($false)
    try {
      $bytes = $encoding.GetBytes("$payload`n")
      $stream = $tcp.GetStream()
      $stream.Write($bytes, 0, $bytes.Length)
      $line = [IO.StreamReader]::new($stream, $encoding).ReadLine()
    } catch { throw 'The session did not answer in time. The command may still have run.' }
  } finally { $tcp.Dispose() }
  if (-not $line) { throw 'The session returned no response. The command may still have run.' }
  $line.Replace($endpoint.token, '[redacted]')
}

function Test-ControlSuccess([string]$Response) {
  try { (ConvertFrom-Json -InputObject $Response).ok -eq $true } catch { $false }
}
