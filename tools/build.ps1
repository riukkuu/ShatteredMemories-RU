# Configure and build inside the VS developer shell (clang-cl + Ninja from the VS install).
#   tools\build.ps1 [-Config Debug|Release] [-Jobs N] [-Target shsm_game] [-Tools folder] [-Title SHLPA4|R5WEA4]
# -Tools: the folder tools\toolchain.ps1 filled, instead of Visual Studio.
# -Title: the disc the game is built for: its title config (tools\recomp\config\<id>) and its translated code
# (generated\ for the PAL disc SHLPA4, generated_ntsc\ for the NTSC-U (USA) disc R5WEA4). Without it the build folder keeps
# the disc it was configured for.
param(
  [ValidateSet('Debug', 'Release', 'Trace')][string]$Config = 'Debug',
  [int]$Jobs = 6,
  [string]$Target = '',
  [string]$Tools = '',
  [ValidateSet('', 'SHLPA4', 'R5WEA4')][string]$Title = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
# CMake looks for its own files and for the project's with wildcards (file(GLOB)), where [ ] * ? are special: started from
# a folder whose name has them, it finds none of its compiler files and takes clang-cl for an unknown compiler. The build
# then goes through a junction (a folder link, no administrator rights needed) with a plain name: everything written there
# lands in the game's own folder, which stays where it is.
$realRoot = $root
if ($root -match '[\[\]\*\?]') {
  $base = if ($env:LOCALAPPDATA -and $env:LOCALAPPDATA -notmatch '[\[\]\*\?]') { Join-Path $env:LOCALAPPDATA 'ShatteredMemories' } else { Join-Path $env:SystemDrive 'ProgramData\ShatteredMemories' }
  $sha = [Security.Cryptography.SHA256]::Create()
  $tag = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToLowerInvariant()))).Replace('-', '').Substring(0, 12).ToLowerInvariant()
  $link = Join-Path $base "build-$tag"
  $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
  if ($item -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw "The build link $link is in the way: it is a real folder, not a link this script made. Delete it and run again."
  }
  if ($item -and -not (Test-Path -LiteralPath (Join-Path $link 'tools\build.ps1'))) {
    [IO.Directory]::Delete($link)  # a link left by a game folder that was moved away
    $item = $null
  }
  if (-not $item) {
    [void][IO.Directory]::CreateDirectory($base)
    # New-Item reads the target as a wildcard pattern: [ ] * ? are escaped with ` for it to take the folder itself
    $plain = $root.Replace('`', '``').Replace('[', '`[').Replace(']', '`]').Replace('*', '`*').Replace('?', '`?')
    New-Item -ItemType Junction -Path $link -Target $plain | Out-Null
  }
  if (-not (Test-Path -LiteralPath (Join-Path $link 'tools\build.ps1'))) { throw "Could not link the build folder $link to $root." }
  $root = $link
}
. (Join-Path $PSScriptRoot 'toolchain.ps1')
if ($Tools) {
  $Tools = (Resolve-Path -LiteralPath $Tools).ProviderPath
  if ($root -ne $realRoot -and $Tools.StartsWith($realRoot + '\', [StringComparison]::OrdinalIgnoreCase)) { $Tools = $root + $Tools.Substring($realRoot.Length) }
  Enter-Toolchain $Tools
} else {
  $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  if (-not $vs) { throw 'Visual Studio with the C++ tools not found.' }
  $clang = (Get-Command clang-cl -ErrorAction SilentlyContinue).Source
  if (-not $clang -or (Get-ClangMajor $clang) -lt $OldestClang) {
    Import-Module (Join-Path $vs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
    Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null
    $env:PATH = "$vs\VC\Tools\Llvm\x64\bin;$env:PATH"  # before an older clang of another program (issue 9)
  }
  # Its own CMake before any other on the PATH: one without cmcldeps.exe cannot compile the icons (RC1107, issue 11).
  $vsCMake = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
  if ((Test-Path -LiteralPath "$vsCMake\cmake.exe") -and (Test-Path -LiteralPath "$vsCMake\cmcldeps.exe")) { $env:PATH = "$vsCMake;$env:PATH" }
  $clang = (Get-Command clang-cl -ErrorAction SilentlyContinue).Source
  if (-not $clang) { throw 'clang-cl not found: Visual Studio needs its C++ Clang tools.' }
  $major = Get-ClangMajor $clang
  if ($major -lt $OldestClang) { throw "$clang is version $major; the game needs clang $OldestClang or newer (issue 9)." }
}
# For glslangValidator, which only a checkout needs: a release holds the shaders compiled. The Vulkan SDK's installer sets
# VULKAN_SDK machine-wide; shells started before the install lack it.
if (-not $env:VULKAN_SDK) { $env:VULKAN_SDK = [Environment]::GetEnvironmentVariable('VULKAN_SDK', 'Machine') }
$preset = $Config.ToLower()
# -LiteralPath: the game's folder may hold [ and ], which Push-Location would take for a wildcard pattern
Push-Location -LiteralPath $root
try {
  # Builds run below normal priority so they never starve a running game or the desktop.
  [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
  # CMake keeps the paths of the compiler it was first given: another one starts a new cache.
  $cache = "build\$preset\CMakeCache.txt"
  $compiler = (Get-Command clang-cl).Source.Replace('\', '/')
  $files = @(Get-ChildItem "build\$preset\CMakeFiles\*\CMakeCXXCompiler.cmake" -ErrorAction SilentlyContinue)
  if ((Test-Path -LiteralPath $cache) -and -not ($files | Select-String -SimpleMatch "set(CMAKE_CXX_COMPILER `"$compiler`")")) {
    Remove-Item -LiteralPath $cache
    $files | ForEach-Object { Remove-Item -LiteralPath $_.DirectoryName -Recurse -Force }
  }
  $configure = @('--preset', $preset)
  if ($Title) {
    # both discs are built into the same folder: setup and the launcher expect build\<config>\shsm_game.exe
    $genDir = if ($Title -eq 'R5WEA4') { 'generated_ntsc' } else { 'generated' }
    $configure += "-DSHSM_TITLE_CONFIG=$Title", "-DSHSM_GENERATED_DIR=$root\$genDir"
  }
  "CMake: $((Get-Command cmake).Source)"  # for setup.log
  cmake @configure
  if ($LASTEXITCODE) { throw "configure failed ($LASTEXITCODE)" }
  $buildArgs = @('--build', '--preset', $preset, '--parallel', $Jobs)
  if ($Target) { $buildArgs += @('--target', $Target) }
  cmake @buildArgs
  if ($LASTEXITCODE) { throw "build failed ($LASTEXITCODE)" }
} finally { Pop-Location }
