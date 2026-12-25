param(
  [ValidateSet('minimal','summary','deep')][string]$Level = 'minimal',
  [ValidateRange(0,10000)][int]$Warmup = 100,
  [ValidateRange(1,10000)][int]$Samples = 200,
  [Parameter(Mandatory=$true)][string]$Output,
  [ValidateSet('nine','questions','arrival','builtins','pair')][string]$Variant = $(if ($env:WYRAM_ABILITY_VARIANT) { $env:WYRAM_ABILITY_VARIANT } else { 'nine' })
)
$ErrorActionPreference = 'Stop'
$previous = $env:WYRAM_DENSE_OUTPUT
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw 'Choose a new evidence path' }
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Output) | Out-Null
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  $env:WYRAM_DENSE_OUTPUT = $Output
  mise exec -- mix run --no-start bench/abilities.exs $Level $Warmup $Samples $Variant
  if ($LASTEXITCODE -ne 0) { throw 'Dense movement failed' }
} finally {
  $env:WYRAM_DENSE_OUTPUT = $previous
  Pop-Location
}
