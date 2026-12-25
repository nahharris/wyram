$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$data = Join-Path $root ('.tools\submerged\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $data 'plugins') | Out-Null
$env:WYRAM_DATA_DIR = $data
$env:WYRAM_CLIENT = 'C:\missing\wyram_client.exe'

# The liquids are there first. The plugin with the thin block comes to a world that exists.
Copy-Item -LiteralPath (Join-Path $root 'dist\wyram.wyrplug') -Destination (Join-Path $data 'plugins\wyram.wyrplug')
mix run scripts/test-submerged.exs before
if ($LASTEXITCODE -ne 0) { throw 'Water before the thin block failed' }

Copy-Item -LiteralPath (Join-Path $root 'dist\example.wyrplug') -Destination (Join-Path $data 'plugins\example.wyrplug')
mix run scripts/test-submerged.exs placed
if ($LASTEXITCODE -ne 0) { throw 'Placing blocks into liquids failed' }

mix run scripts/test-submerged.exs reopened
if ($LASTEXITCODE -ne 0) { throw 'Submerged blocks after a restart failed' }
