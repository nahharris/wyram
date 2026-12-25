param([Parameter(Mandatory=$true)][string]$Package)
$ErrorActionPreference = 'Stop'

# Compare relative paths as well as bytes, including files that packaging tools may omit.
$root = (Get-Item -LiteralPath $Package).FullName
$files = Get-ChildItem -LiteralPath $root -Recurse -File -Force
if (!$files) { throw "Empty Windows package in $root" }
Get-FileHash -Algorithm SHA256 -LiteralPath $files.FullName | ForEach-Object {
  "$($_.Hash)  $($_.Path.Substring($root.Length + 1))"
}
