# Packs a plugin and draws its models and poses into .tools\poses\<name>. See docs\testing.md.
param([Parameter(Mandatory=$true)][string]$Name)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root ".tools\poses\$Name"
& (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name $Name
New-Item -ItemType Directory -Force -Path $folder | Out-Null
Get-ChildItem -LiteralPath $folder -File -Filter '*.png' | Remove-Item -Force
$env:WYRAM_POSE_MODELS = Join-Path $folder 'characters.json'
$env:WYRAM_POSE_OUTPUT = $folder
Push-Location $root
try {
  # The engine doesn't start, so no game data is opened.
  mix run --no-start scripts/export-characters.exs (Join-Path $root "dist\$Name.wyrplug") $env:WYRAM_POSE_MODELS
  if ($LASTEXITCODE -ne 0) { throw 'Exporting the models and poses failed' }
  cargo test --manifest-path native/Cargo.toml -p wyram_client -- --ignored draw_every_animation
  if ($LASTEXITCODE -ne 0) { throw 'Drawing failed' }
} finally { Pop-Location }
Write-Host "Pictures are in $folder"
