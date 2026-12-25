param([Parameter(Mandatory=$true)][string]$Package)
$ErrorActionPreference = 'Stop'
$package = (Get-Item -LiteralPath $Package).FullName
$files = @('wyram_client.exe', 'wyram.ico', 'wyram.png', 'LICENSE', 'FONT-LICENSE.txt', 'run.ps1')
$entries = Get-ChildItem -LiteralPath $package -Force -Name
if (Compare-Object ($files + @('engine', 'plugins')) $entries -CaseSensitive) {
  throw "Unexpected Windows package contents in $package - found $entries"
}
$plugins = Get-ChildItem -LiteralPath (Join-Path $package 'plugins') -Force -Name
if (($plugins -join ',') -cne 'wyram.wyrplug') { throw "Expected only wyram.wyrplug, found $plugins" }
foreach ($file in $files + @('plugins\wyram.wyrplug', 'engine\bin\wyram.bat')) {
  if ((Get-Item -LiteralPath (Join-Path $package $file)).Length -le 0) { throw "Empty package file $file" }
}
$engine = [WildcardPattern]::Escape((Join-Path $package 'engine'))
foreach ($file in @('erts-*\bin\erl.exe', 'lib\wyram_engine-*\priv\native\*.dll')) {
  if (!(Test-Path -Path "$engine\$file" -PathType Leaf)) { throw "Missing packaged engine component $file" }
}

# Keep worlds, control data and model exports outside both copies of the package.
$data = Join-Path (Split-Path -Parent $PSScriptRoot) ('dist\release-smoke\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $data 'plugins') | Out-Null
Copy-Item -LiteralPath (Join-Path $package 'plugins\wyram.wyrplug') -Destination (Join-Path $data 'plugins')
$names = @('WYRAM_DATA_DIR', 'WYRAM_CLIENT', 'WYRAM_CONTROL_PORT', 'WYRAM_PACKAGE_CHECK', 'WYRAM_WORLD', 'WYRAM_SEED', 'WYRAM_GAME_PLUGIN')
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name) }
Push-Location -LiteralPath $data
try {
  $env:WYRAM_DATA_DIR = $data
  $env:WYRAM_WORLD = $null
  $env:WYRAM_SEED = $null
  $env:WYRAM_GAME_PLUGIN = $null
  $env:WYRAM_CONTROL_PORT = '0'
  # Suppress the interactive window. Run the shipped client headlessly below.
  $env:WYRAM_CLIENT = Join-Path $data 'missing.exe'
  $env:WYRAM_PACKAGE_CHECK = Join-Path $PSScriptRoot 'test-package.exs'
  & (Join-Path $package 'engine\bin\wyram.bat') eval 'Code.require_file(System.get_env(~s(WYRAM_PACKAGE_CHECK)))'
  if ($LASTEXITCODE -ne 0) { throw "Packaged engine smoke test failed in $package" }

  & (Join-Path $package 'wyram_client.exe') --validate-models (Join-Path $data 'character-models.json')
  if ($LASTEXITCODE -ne 0) { throw "Packaged client model import failed in $package" }
} finally {
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name]) }
  Pop-Location
}
