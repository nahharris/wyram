# Plays every attack of Wyram with every weapon across every change of movement, and checks that no hand and no
# weapon goes through the head on the way. The findings are in .tools\transitions. See docs\testing.md.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root '.tools\transitions'
$package = Join-Path $root 'dist\wyram.wyrplug'
& (Join-Path $PSScriptRoot 'pack-plugin.ps1') -Name wyram
New-Item -ItemType Directory -Force -Path $folder | Out-Null
Get-ChildItem -LiteralPath $folder -File | Where-Object Extension -In '.jsonl', '.tsv' | Remove-Item -Force
$env:WYRAM_TRANSITIONS = $folder
$env:WYRAM_POSE_MODELS = Join-Path $folder 'characters.json'
Push-Location $root
try {
  mix run --no-start scripts/export-characters.exs $package $env:WYRAM_POSE_MODELS
  if ($LASTEXITCODE -ne 0) { throw 'Exporting the models and poses failed' }
  mix run --no-start scripts/export-transitions.exs $package $folder
  if ($LASTEXITCODE -ne 0) { throw 'Playing the attacks failed' }
  cargo test --manifest-path native/Cargo.toml -p wyram_client --profile perf --bin wyram_client -- --ignored --nocapture list_every_clash
  if ($LASTEXITCODE -ne 0) { throw 'Something goes through the head' }
} finally { Pop-Location }
Write-Host "What touches what is in $folder"
