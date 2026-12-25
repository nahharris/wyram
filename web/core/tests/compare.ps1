# Use the packaged engine with the official plugin and a fresh world, as in scripts/package.ps1.
$ErrorActionPreference = 'Stop'
$package = Resolve-Path (Join-Path $PSScriptRoot '../../../dist/windows')
$env:WYRAM_DATA_DIR = Join-Path $PSScriptRoot ("../target/windows-" + [guid]::NewGuid().ToString("N"))
$env:WYRAM_CLIENT = Join-Path $env:WYRAM_DATA_DIR 'no-client.exe'
$env:WYRAM_CONTROL_PORT = '0'
$env:WYRAM_SEED = '2026'
$env:WYRAM_CORE_COMPARE = Join-Path $PSScriptRoot 'compare.exs'
$plugins = New-Item -ItemType Directory -Path (Join-Path $env:WYRAM_DATA_DIR 'plugins')
Copy-Item -LiteralPath (Join-Path $package 'plugins/wyram.wyrplug') -Destination $plugins.FullName
& (Join-Path $package 'engine/bin/wyram.bat') eval 'Application.ensure_all_started(:wyram_engine); Code.require_file(System.get_env(~s(WYRAM_CORE_COMPARE)))'
if ($LASTEXITCODE -ne 0) { throw 'Packaged Windows and Wasm comparison failed' }
