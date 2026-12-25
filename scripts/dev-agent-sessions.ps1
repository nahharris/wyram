# Lists running agent sessions, one JSON object a line. dataDir is the session's
# WYRAM_DATA_DIR. endpoint says whether its control.json is there yet.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'agent-experiment.ps1')
foreach ($session in Get-AgentSessions) {
  [pscustomobject]@{
    dataDir = $session.dataDir
    endpoint = Test-Path -LiteralPath (Join-Path $session.dataDir 'control.json')
    persist = $session.persist
    world = $session.world
    copiedSave = $session.copiedSave
    launcherPid = $session.launcherPid
  } | ConvertTo-Json -Compress
}
