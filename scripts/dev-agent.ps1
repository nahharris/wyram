param([ValidateSet('dev','perf')][string]$Profile = 'dev', [string]$World, [string]$Seed)
$ErrorActionPreference = 'Stop'
$env:WYRAM_CONTROL_PORT = '0'
& (Join-Path $PSScriptRoot 'dev.ps1') -Profile $Profile -World $World -Seed $Seed
