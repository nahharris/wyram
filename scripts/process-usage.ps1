# Prints memory and processor time of the given processes, and of the whole computer, as JSON.
param([string]$Ids = '', [switch]$Computer)
$ErrorActionPreference = 'Stop'
Add-Type -Namespace Wyram -Name Times -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll")]
public static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
'@
$idle = 0L; $kernel = 0L; $user = 0L
if (-not [Wyram.Times]::GetSystemTimes([ref]$idle, [ref]$kernel, [ref]$user)) { throw 'Processor times are unavailable' }
# Kernel time includes idle time. Both count units of 100 ns over all processors.
$report = @{ busy_s = ($kernel + $user - $idle) / 1e7; total_s = ($kernel + $user) / 1e7 }
$report.processes = @(foreach ($id in ($Ids -split ',' | Where-Object { $_ })) {
  $process = Get-Process -Id ([int]$id)
  @{ id = $process.Id; cpu_s = $process.TotalProcessorTime.TotalSeconds
    memory_mb = $process.PrivateMemorySize64 / 1MB; peak_memory_mb = $process.PeakPagedMemorySize64 / 1MB }
})
# Another game competes for the graphics card, which processor times don't show.
$report.other_games = @(Get-Process -Name wyram_client -ErrorAction SilentlyContinue | Where-Object { $report.processes.id -notcontains $_.Id }).Count
if ($Computer) {
  $report.computer = @{ cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    logical_processors = [Environment]::ProcessorCount
    memory_gb = [Math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    windows = [Environment]::OSVersion.Version.ToString() }
  $battery = Get-CimInstance Win32_Battery | Select-Object -First 1
  # Status 1 means that a laptop runs on its battery, which slows it down.
  $report.computer.on_battery = [bool]($battery -and $battery.BatteryStatus -eq 1)
}
$report | ConvertTo-Json -Compress -Depth 4
