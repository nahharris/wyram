$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$data = Join-Path $root ('.tools\wyram-smoke\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $data 'plugins') | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'dist\wyram.wyrplug') -Destination (Join-Path $data 'plugins\wyram.wyrplug')
$env:WYRAM_DATA_DIR = $data
$env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
mix run scripts/test-wyram-smoke.exs
if ($LASTEXITCODE -ne 0) { throw 'Wyram plugin smoke test failed' }

cargo test --manifest-path native/Cargo.toml -p wyram_client --locked --bin wyram_client -- --ignored --exact hud::tests::packaged_survival_journey
if ($LASTEXITCODE -ne 0) { throw 'Survival HUD replay failed' }

mix run scripts/test-legacy-surface-save.exs prepare
if ($LASTEXITCODE -ne 0) { throw 'Preparing an edited legacy world failed' }
$originalWorld = $env:WYRAM_WORLD
$originalSeed = $env:WYRAM_SEED
try {
    $env:WYRAM_WORLD = 'legacy'
    mix run scripts/test-legacy-surface-save.exs reopened
    if ($LASTEXITCODE -ne 0) { throw 'Reopening the edited legacy world failed' }
    $env:WYRAM_WORLD = 'atmosphere-survey'
    $env:WYRAM_SEED = '2026'
    foreach ($visit in 'initial', 'reopened') {
        mix run scripts/survey-atmosphere.exs
        if ($LASTEXITCODE) { throw "Atmosphere survey failed on the $visit visit" }
        $env:WYRAM_WORLD = 'hydrology-survey'
        mix run scripts/survey-hydrology.exs
        if ($LASTEXITCODE) { throw "Hydrology survey failed on the $visit visit" }
        $env:WYRAM_WORLD = 'atmosphere-survey'
    }
} finally {
    $env:WYRAM_SEED = $originalSeed
    $env:WYRAM_WORLD = $originalWorld
}
