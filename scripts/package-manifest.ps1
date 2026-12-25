param([Parameter(Mandatory=$true)][string]$Package)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'package-hash.ps1')

# Compare relative paths as well as bytes, including files that packaging tools may omit.
$root = (Get-Item -LiteralPath $Package).FullName
$files = Get-ChildItem -LiteralPath $root -Recurse -File -Force
if (!$files) { throw "Empty Windows package in $root" }
foreach ($file in $files) {
  $hash = Get-PackageFileHash $file.FullName
  "$hash  $($file.FullName.Substring($root.Length + 1))"
}
