# Development MCP server for a running agent session, over stdio. An MCP client starts it with
#
#   powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File scripts/mcp-server.ps1
#
# and optionally -DataDir <path>, the session's data directory. Without it every call goes to
# the only running session, so the server can start before the game and outlive it.
#
# Standard output carries JSON-RPC messages, one a line, and nothing else.
param([string]$DataDir)
$ErrorActionPreference = 'Stop'
$WarningPreference = $ProgressPreference = 'SilentlyContinue'
$utf8 = [Text.UTF8Encoding]::new($false)
$reader = [IO.StreamReader]::new([Console]::OpenStandardInput(), $utf8)
$writer = [IO.StreamWriter]::new([Console]::OpenStandardOutput(), $utf8)
$writer.NewLine = "`n"
$writer.AutoFlush = $true
[Console]::SetOut([Console]::Error)
. (Join-Path $PSScriptRoot 'control-client.ps1')

# 2025-03-26 is left out because it requires batches.
$protocolVersions = '2025-11-25', '2025-06-18', '2024-11-05'
$actorSchema = [ordered]@{ type = 'string'; description = 'Who is acting, for the session''s records. Defaults to mcp.' }
$tools = [object[]]@(
  [ordered]@{
    name = 'wyram_session'
    description = 'Describe the running Wyram development session: build, mode, profile, plugins and the operations that wyram_control accepts. Call this first.'
    inputSchema = [ordered]@{ type = 'object'; properties = [ordered]@{ actor = $actorSchema }; additionalProperties = $false }
    annotations = [ordered]@{ readOnlyHint = $true; openWorldHint = $false }
  },
  [ordered]@{
    name = 'wyram_control'
    description = 'Send one operation to the running Wyram development session and return its JSON response. Give the operation as op and its parameters beside it, for example {"op":"inspect","at":[0,64,0],"radius":2}. wyram_session lists the supported operations. Some of them change the world.'
    inputSchema = [ordered]@{
      type = 'object'
      properties = [ordered]@{ op = [ordered]@{ type = 'string'; description = 'An operation listed by wyram_session.' }; actor = $actorSchema }
      required = [object[]]@('op')
      additionalProperties = $true
    }
    annotations = [ordered]@{ readOnlyHint = $false; openWorldHint = $false }
  }
)

function New-RpcError([int]$Code, [string]$Message) { [ordered]@{ error = [ordered]@{ code = $Code; message = $Message } } }

function Invoke-Tool($Params) {
  $arguments = if ($null -ne $Params.arguments) { $Params.arguments } else { [pscustomobject]@{} }
  if ($arguments -isnot [pscustomobject]) { return New-RpcError -32602 'Tool arguments must be an object' }
  switch -CaseSensitive ([string]$Params.name) {
    'wyram_session' { $request = [pscustomobject]@{ op = 'session'; actor = $arguments.actor } }
    'wyram_control' { $request = $arguments }
    default { return New-RpcError -32602 "Unknown tool: $($Params.name)" }
  }
  # What the session refuses, or why it cannot be reached, is a result the model can act on.
  try {
    $text = [string](Invoke-ControlRequest $DataDir $request 'mcp')
    $failed = -not (Test-ControlSuccess $text)
  } catch {
    $text = $_.Exception.Message
    $failed = $true
  }
  [ordered]@{ result = [ordered]@{ content = [object[]]@([ordered]@{ type = 'text'; text = $text }); isError = $failed } }
}

function Invoke-Method($Message) {
  switch -CaseSensitive ($Message.method) {
    'initialize' {
      $asked = $Message.params.protocolVersion
      $version = if ($asked -in $protocolVersions) { $asked } else { $protocolVersions[0] }
      return [ordered]@{ result = [ordered]@{
          protocolVersion = $version
          capabilities = [ordered]@{ tools = [ordered]@{} }
          serverInfo = [ordered]@{ name = 'wyram-development'; version = '0.1.0' }
        } }
    }
    'ping' { return [ordered]@{ result = [ordered]@{} } }
    'tools/list' { return [ordered]@{ result = [ordered]@{ tools = $tools } } }
    'tools/call' { return Invoke-Tool $Message.params }
    default { return New-RpcError -32601 "Method not found: $($Message.method)" }
  }
}

# The answer to one line, or nothing for a message that takes none.
function Get-Answer([string]$Line) {
  $id = $answer = $null
  try { $message = ConvertFrom-Json -InputObject $Line } catch { $message = $null; $answer = New-RpcError -32700 'Parse error' }
  if (-not $answer) {
    $isObject = $message -is [pscustomobject]
    $hasId = $isObject -and $null -ne $message.PSObject.Properties['id']
    if ($hasId -and ($message.id -is [string] -or $message.id -is [ValueType] -and $message.id -isnot [bool])) { $id = $message.id }
    if ($isObject -and $message.jsonrpc -eq '2.0' -and $message.method -is [string] -and ($null -ne $id -or -not $hasId)) {
      if (-not $hasId) { return }
      $answer = try { Invoke-Method $message } catch {
        [Console]::Error.WriteLine($_.Exception.Message)
        New-RpcError -32603 'Internal error'
      }
    } else { $answer = New-RpcError -32600 'Invalid request' }
  }
  $reply = [ordered]@{ jsonrpc = '2.0'; id = $id }
  foreach ($key in $answer.Keys) { $reply[$key] = $answer[$key] }
  ConvertTo-Json -InputObject $reply -Depth 16 -Compress
}

while ($null -ne ($line = $reader.ReadLine())) {
  if (-not $line.Trim()) { continue }
  $answer = Get-Answer $line
  if ($answer) { $writer.WriteLine($answer) }
}
