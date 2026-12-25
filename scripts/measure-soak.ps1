param(
  [ValidateSet('minimal','summary','deep')][string]$Level = 'summary',
  [ValidateRange(0,100)][int]$Warmup = 2,
  [ValidateRange(1,1000)][int]$Samples = 12,
  [Parameter(Mandatory=$true)][string]$Output
)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'measure-scene.ps1') -Scenario soak -Level $Level -Samples $Samples -Warmup $Warmup -Output $Output
