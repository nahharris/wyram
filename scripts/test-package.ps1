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

# The shipped client writes length-prefixed JSON before graphics initialization.
# Wait for those packets before closing stdin, since shutdown can discard queued writes.
function Read-ClientBytes([IO.Stream]$Stream, [int]$Count) {
  $bytes = [byte[]]::new($Count)
  $offset = 0
  while ($offset -lt $Count) {
    $read = $Stream.ReadAsync($bytes, $offset, $Count - $offset)
    if (!$read.Wait(30000)) { throw 'Timed out waiting for packaged client startup' }
    if (!$read.Result) { throw 'Packaged client closed its output during startup' }
    $offset += $read.Result
  }
  return ,$bytes
}
function Read-ClientPacket([IO.Stream]$Stream) {
  $prefix = Read-ClientBytes $Stream 4
  $size = [Net.IPAddress]::NetworkToHostOrder([BitConverter]::ToInt32($prefix, 0))
  if ($size -lt 1 -or $size -gt 4096) { throw "Invalid client startup packet length $size" }
  $bytes = Read-ClientBytes $Stream $size
  [Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
}

# Keep worlds, control data and requested captures outside both copies of the package.
$data = Join-Path (Split-Path -Parent $PSScriptRoot) ('dist\release-smoke\' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $data 'plugins') | Out-Null
Copy-Item -LiteralPath (Join-Path $package 'plugins\wyram.wyrplug') -Destination (Join-Path $data 'plugins')
$names = @(
  'WYRAM_DATA_DIR', 'WYRAM_CLIENT', 'WYRAM_CONTROL_PORT', 'WYRAM_PACKAGE_CHECK',
  'WYRAM_WORLD', 'WYRAM_SEED', 'WYRAM_GAME_PLUGIN', 'WYRAM_CLIENT_METRICS',
  'WYRAM_NEAR_VIEW_RADIUS', 'WYRAM_DISTANT_RINGS', 'WYRAM_CHUNK_PROTOCOL'
)
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name) }
Push-Location -LiteralPath $data
try {
  $env:WYRAM_DATA_DIR = $data
  $env:WYRAM_WORLD = $null
  $env:WYRAM_SEED = $null
  $env:WYRAM_GAME_PLUGIN = $null
  $env:WYRAM_CONTROL_PORT = '0'
  $env:WYRAM_CLIENT_METRICS = Join-Path $data 'capture.jsonl'
  $env:WYRAM_NEAR_VIEW_RADIUS = '3'
  $env:WYRAM_DISTANT_RINGS = '4'
  $env:WYRAM_CHUNK_PROTOCOL = '0'
  # Run the engine headlessly and check the shipped client separately.
  $env:WYRAM_CLIENT = Join-Path $data 'missing.exe'
  $env:WYRAM_PACKAGE_CHECK = Join-Path $PSScriptRoot 'test-package.exs'
  & (Join-Path $package 'engine\bin\wyram.bat') eval 'Code.require_file(System.get_env(~s(WYRAM_PACKAGE_CHECK)))'
  if ($LASTEXITCODE -ne 0) { throw "Packaged engine smoke test failed in $package" }

  $start = [Diagnostics.ProcessStartInfo]::new()
  $start.FileName = Join-Path $package 'wyram_client.exe'
  $start.WorkingDirectory = $data
  $start.UseShellExecute = $false
  $start.CreateNoWindow = $true
  $start.RedirectStandardInput = $start.RedirectStandardOutput = $true
  $client = [Diagnostics.Process]::Start($start)
  try {
    $output = $client.StandardOutput.BaseStream
    $packets = 1..2 | ForEach-Object { Read-ClientPacket $output }
    $view = $packets | Where-Object { $_.type -ceq 'view' }
    $protocol = $packets | Where-Object { $_.type -ceq 'capabilities' }
    if ($view.near -ne 11 -or $view.rings -ne 3) {
      throw "Unexpected packaged client view in $package - $view"
    }
    if ($protocol.chunk_protocol -ne 2) {
      throw "Unexpected packaged client capabilities in $package - $protocol"
    }
    $client.StandardInput.Close()
    if (!$client.WaitForExit(30000) -or $client.ExitCode -ne 0) { throw "Packaged client failed in $package" }
  } finally {
    if (!$client.HasExited) { $client.Kill() }
    $client.Dispose()
  }
  if ((Test-Path -LiteralPath $env:WYRAM_CLIENT_METRICS) -or (Test-Path -LiteralPath (Join-Path $data 'capture.adapter.json'))) {
    throw "Packaged client wrote development metrics in $data"
  }
  Write-Host "Checked packaged engine, plugin and client startup in $package"
} finally {
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name]) }
  Pop-Location
}
