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
if ($Tools) {
  . (Join-Path $PSScriptRoot 'toolchain.ps1')
  $Tools = (Resolve-Path -LiteralPath $Tools).ProviderPath
  Enter-Toolchain $Tools
} else {
  $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
  if (-not $vs) { throw 'Visual Studio with the C++ tools not found.' }
  if (-not (Get-Command clang-cl -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $vs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
    Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null
  }
}
# For glslangValidator, which only a checkout needs: a release holds the shaders compiled. The Vulkan SDK's installer sets
# VULKAN_SDK machine-wide; shells started before the install lack it.
if (-not $env:VULKAN_SDK) { $env:VULKAN_SDK = [Environment]::GetEnvironmentVariable('VULKAN_SDK', 'Machine') }
$preset = $Config.ToLower()
Push-Location $root
try {
  # Builds run below normal priority so they never starve a running game or the desktop.
  [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
  # CMake keeps the paths of the compiler it was first given: another one starts a new cache.
  $cache = "build\$preset\CMakeCache.txt"
  $compiler = (Get-Command clang-cl).Source.Replace('\', '/')
  $files = @(Get-ChildItem "build\$preset\CMakeFiles\*\CMakeCXXCompiler.cmake" -ErrorAction SilentlyContinue)
  if ((Test-Path $cache) -and -not ($files | Select-String -SimpleMatch "set(CMAKE_CXX_COMPILER `"$compiler`")")) {
    Remove-Item $cache
    $files | ForEach-Object { Remove-Item -LiteralPath $_.DirectoryName -Recurse -Force }
  }
  $configure = @('--preset', $preset)
  if ($Title) {
    # both discs are built into the same folder: setup and the launcher expect build\<config>\shsm_game.exe
    $genDir = if ($Title -eq 'R5WEA4') { 'generated_ntsc' } else { 'generated' }
    $configure += "-DSHSM_TITLE_CONFIG=$Title", "-DSHSM_GENERATED_DIR=$root\$genDir"
  }
  cmake @configure
  if ($LASTEXITCODE) { throw "configure failed ($LASTEXITCODE)" }
  $buildArgs = @('--build', '--preset', $preset, '--parallel', $Jobs)
  if ($Target) { $buildArgs += @('--target', $Target) }
  cmake @buildArgs
  if ($LASTEXITCODE) { throw "build failed ($LASTEXITCODE)" }
} finally { Pop-Location }
