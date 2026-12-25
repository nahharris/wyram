$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$data = Join-Path $root ('.tools\plugin-ability\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $data 'plugins') | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'dist\test_creature.wyrplug') -Destination (Join-Path $data 'plugins\test_creature.wyrplug')
$env:WYRAM_DATA_DIR = $data
$env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'
mix run scripts/test-plugin-ability.exs
if ($LASTEXITCODE -ne 0) { throw 'A packaged plugin with its own ability failed in the engine' }
