# Sends one JSON command to a running agent session and prints its JSON response. The exit code
# is 1 when the session refuses the command or cannot be reached.
#
#   -Json <object>        the command, {"op":"status"} unless given
#   -RequestFile <path>   read the command from a file instead
#   -DataDir <path>       the session's data directory. Without it, the only running session.
#
# {"op":"session"} describes the session and lists the operations it supports.
param(
  [string]$Json = '{"op":"status"}',
  [string]$RequestFile,
  [string]$DataDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'control-client.ps1')
try {
  $requestText = if ($RequestFile) { Get-Content -LiteralPath $RequestFile -Raw -Encoding UTF8 } else { $Json }
  $request = try { ConvertFrom-Json -InputObject $requestText } catch { $null }
  if ($request -isnot [pscustomobject]) { throw 'Control request must be a JSON object' }
  [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
  $response = Invoke-ControlRequest $DataDir $request 'cli'
} catch {
  [Console]::Error.WriteLine($_.Exception.Message)
  exit 1
}
Write-Output $response
if (-not (Test-ControlSuccess $response)) { exit 1 }
