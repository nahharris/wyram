param(
  [Parameter(Mandatory=$true)][ValidateSet('wyram','example','test_terrain','test_addon','test_creature','test_playground','test_profile','test_profile_addon')][string]$Name,
  [ValidateSet('dev','prod')][string]$Profile = 'dev'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$plugin = if ($Name.StartsWith('test_')) { Join-Path $root "test\fixtures\plugins\$Name" } else { Join-Path $root "plugins\$Name" }
# A development pack builds in place and writes to dist, as it always has.
# A production pack builds and stages in a folder made for this run and writes to dist\prod.
# Every BEAM in a build is packed as plugin code, and Mix reuses a build it finds, so an
# empty folder is what keeps files from an earlier or a development build out of the package.
$production = $Profile -eq 'prod'
$packs = Join-Path $root '.tools\plugin-pack'
$work = Join-Path $packs ("$Name-" + [guid]::NewGuid().ToString('N'))
$stage = if ($production) { Join-Path $work 'stage' } else { Join-Path $root ".tools\plugin-stage\$Name" }
$output = if ($production) { Join-Path $root 'dist\prod' } else { Join-Path $root 'dist' }
$destination = Join-Path $output "$Name.wyrplug"
$archive = Join-Path $output "$Name.zip"

# Mix can link a plugin's priv folder into its build. A link is removed as a link, so the
# folder it points to keeps its files.
function Remove-Unlinked([IO.DirectoryInfo]$Folder) {
  foreach ($item in $Folder.GetFileSystemInfos()) {
    $linked = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    if ($item -is [IO.DirectoryInfo] -and -not $linked) { Remove-Unlinked $item } else { $item.Delete() }
  }
  $Folder.Delete()
}
function Remove-PackFolder([string]$Path) {
  $folder = New-Object IO.DirectoryInfo ([IO.Path]::GetFullPath($Path))
  $allowed = [IO.Path]::GetFullPath($packs) + [IO.Path]::DirectorySeparatorChar
  if (-not $folder.FullName.StartsWith($allowed, [StringComparison]::OrdinalIgnoreCase)) { throw "Refusing to remove $($folder.FullName): it is outside $allowed" }
  if (-not $folder.Exists) { return }
  if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing to remove $($folder.FullName): it is a link" }
  Remove-Unlinked $folder
}

if ($production) {
  # A production pack that stops must leave nothing where a release would pick it up.
  foreach ($earlier in @($destination, $archive)) {
    if (Test-Path -LiteralPath $earlier -PathType Leaf) { Remove-Item -LiteralPath $earlier -Force }
  }
}
New-Item -ItemType Directory -Force -Path (Join-Path $stage 'ebin') | Out-Null
Get-ChildItem -LiteralPath (Join-Path $stage 'ebin') -File -Filter '*.beam' | Remove-Item -Force
$previousEnv = $env:MIX_ENV
$previousBuildPath = $env:MIX_BUILD_PATH
try {
  # The profile decides the Mix environment, whatever the caller had set.
  $env:MIX_ENV = $Profile
  if ($production) { $env:MIX_BUILD_PATH = Join-Path $work 'build' }
  Push-Location $plugin
  try {
    mix deps.get
    if ($LASTEXITCODE -ne 0) { throw 'mix deps.get failed' }
    mix compile --warnings-as-errors
    if ($LASTEXITCODE -ne 0) { throw 'plugin compilation failed' }
    mix run --no-compile --no-start (Join-Path $PSScriptRoot 'generate-plugin-manifest.exs') (Join-Path $stage 'manifest.json') (Join-Path $stage 'ebin') $Profile
    if ($LASTEXITCODE -ne 0) { throw 'plugin manifest generation failed' }
  } finally { Pop-Location }
  New-Item -ItemType Directory -Force -Path $output | Out-Null
  if (Test-Path -LiteralPath $destination) { Remove-Item -LiteralPath $destination }
  Add-Type -AssemblyName System.IO.Compression
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive }
  $zip = [IO.Compression.ZipFile]::Open($archive, [IO.Compression.ZipArchiveMode]::Create)
  try {
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $stage 'manifest.json'), 'manifest.json') | Out-Null
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $stage 'catalog.term'), 'catalog.term') | Out-Null
    foreach ($beam in Get-ChildItem -LiteralPath (Join-Path $stage 'ebin') -File -Filter '*.beam' | Sort-Object Name) {
      # ZIP names always use '/', including under Windows PowerShell 5.1.
      [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $beam.FullName, ('ebin/' + $beam.Name)) | Out-Null
    }
  } finally { $zip.Dispose() }
  Move-Item -LiteralPath $archive -Destination $destination
} finally {
  $env:MIX_ENV = $previousEnv
  $env:MIX_BUILD_PATH = $previousBuildPath
  if ($production) {
    # The folder is never used again, so one that cannot be removed only takes up space.
    try { Remove-PackFolder $work } catch { Write-Warning "Could not remove ${work}: $_" }
  }
}
