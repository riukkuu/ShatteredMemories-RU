<#
Makes the release zip (docs/PACKAGING.md): ShatteredMemories.exe, recomplauncher.json, the source and the set-up
script. The game itself is built on the player's PC from their own disc; nothing from the disc goes in. The shaders go in
compiled (prebuilt\shaders), so that the player's PC needs no shader compiler.

  tools\release\package.ps1 [-Out out]      writes out\ShatteredMemories-<version>-Windows-x64.zip

Only the files listed here go in. The script stops when one of them could come from the disc.
#>
param([string]$Out = 'out')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location -LiteralPath $Root
$version = (Get-Content -LiteralPath VERSION -TotalCount 1).Trim()
$name = "ShatteredMemories-$version-Windows-x64"
$exe = 'build\release\ShatteredMemories.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw "$exe is missing: tools\build.ps1 -Config Release -Target shsm_frontend" }

# Visual Studio when this PC has it; otherwise the compiler tools\toolchain.ps1 put in buildtools\.
$buildTools = @()
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = if (Test-Path -LiteralPath $vswhere) { & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath }
if (-not $vs) {
    if (Test-Path -LiteralPath 'buildtools\bin\clang-cl.exe') { $buildTools = @('-Tools', 'buildtools') }
    else { throw 'Neither Visual Studio with the C++ tools nor buildtools\ (tools\toolchain.ps1) is here.' }
}
foreach ($t in 'shsm_shaders', 'shsm_ui_shaders') {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\build.ps1 -Config Release -Target $t @buildTools | Out-Null
    if ($LASTEXITCODE) { throw "building $t failed" }
}

# localization\ru, localization\ru_ntsc: the Russian localization patches (translated strings, font and pictures only; no game files)
$top = 'recomplauncher.json', 'README.md', 'README.ru.md', 'LICENSE', 'LICENSE-MIT', 'THIRD_PARTY_NOTICES.md', 'VERSION', 'CHANGELOG.md', 'CMakeLists.txt', 'CMakePresets.json'
$dirs = 'runtime', 'launcher', 'frontend', 'third_party', 'docs', 'tests', 'tools\recomp', 'tools\gxreplay', 'tools\release', 'localization\ru', 'localization\ru_ntsc', 'screenshots'
$single = 'tools\setup.ps1', 'tools\localize.ps1', 'tools\build.ps1', 'tools\toolchain.ps1', 'tools\toolchain.txt'
$source = '.cpp', '.h', '.inc', '.c', '.ico', '.vert', '.frag', '.comp', '.glsl', '.txt', '.md', '.ps1', '.py', '.json', '.bin', '.s', '.S', '.def', '.jpg', '.png'

$stage = [IO.Path]::GetFullPath((Join-Path $Root (Join-Path $Out "stage-$version-$(Get-Date -Format yyyyMMddHHmmss)")))
$dest = Join-Path $stage $name
New-Item -ItemType Directory -Force $dest | Out-Null
$files = @($top) + @($single)
foreach ($d in $dirs) {
    foreach ($f in Get-ChildItem -LiteralPath $d -Recurse -File) {
        $rel = $f.FullName.Substring($Root.Length + 1)
        if ($rel -match '__pycache__') { continue }
        if ($f.Name -ne 'CMakeLists.txt' -and $source -notcontains $f.Extension) { throw "unexpected file in the release: $rel" }
        if ($f.Extension -eq '.ico' -and $rel -ne 'frontend\icon\own.ico') { throw "an icon that is not the project's own: $rel" }
        if ($f.Length -gt 4MB) { throw "too large to be source: $rel" }
        $files += $rel
    }
}
foreach ($rel in $files) {
    $to = Join-Path $dest $rel
    New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
    Copy-Item -LiteralPath $rel -Destination $to
}
Copy-Item -LiteralPath $exe -Destination $dest
$shaders = Join-Path $dest 'prebuilt\shaders'
New-Item -ItemType Directory -Force $shaders | Out-Null
# one header for each source of this build; materials_table.h is made on the player's PC
$shaderSrc = if (Test-Path -LiteralPath 'prebuilt\shaders') { 'prebuilt\shaders' } else { 'build\release\shaders' }
Get-ChildItem -Path "$shaderSrc\*.h" -Exclude materials_table.h | Copy-Item -Destination $shaders
$zip = Join-Path $Root (Join-Path $Out "$name.zip")
# Written entry by entry: Compress-Archive of Windows PowerShell stores the paths with backslashes, which other
# unpackers take for a part of the name.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
$archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
try {
    foreach ($f in Get-ChildItem -LiteralPath $dest -Recurse -File) {
        $entry = $f.FullName.Substring($stage.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, $entry, 'Optimal')
    }
} finally { $archive.Dispose() }
"$zip  $([Math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 1)) MB, $($files.Count + 1) files; unpacked copy in $dest"
