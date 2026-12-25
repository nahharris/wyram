# Windows PowerShell 5.1 launched by mise from pwsh can lack Get-FileHash.
function Get-PackageFileHash {
  param([string]$Path)
  $stream = [IO.File]::OpenRead($Path)
  try {
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
      return [BitConverter]::ToString($sha256.ComputeHash($stream)).Replace('-', '')
    } finally { $sha256.Dispose() }
  } finally { $stream.Dispose() }
}
