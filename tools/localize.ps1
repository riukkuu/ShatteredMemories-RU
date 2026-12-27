<#
Applies the Russian localization patch (localization\ru) to the player's own extracted PAL files:

  powershell -ExecutionPolicy Bypass -File tools\localize.ps1 -Dir gamedata\extracted\DATA

Only the bytes of the two compressed Russian string tables in files\data.arc and of the compressed FontEUR
payload inside sys\main.dol are written, at the same offsets and sizes as on the PAL disc. The files are checked
by SHA1 first: a file that is neither the pristine PAL one nor the already localized one is left untouched.
Steps: check all files, write, check the result. Exit codes: 0 applied or already applied, 1 not applied.
#>
param([Parameter(Mandatory = $true)][string]$Dir, [string]$Patch = '')
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
if (-not $Patch) { $Patch = Join-Path (Split-Path -Parent $PSScriptRoot) 'localization\ru\patch.json' }
function Fail([string]$why) { [Console]::Out.WriteLine($why); [Console]::Out.Flush(); exit 1 }
function Sha1([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA1).Hash.ToLowerInvariant() }

if (-not (Test-Path -LiteralPath $Patch -PathType Leaf)) { Fail "Русификатор не найден: $Patch" }
$manifest = Get-Content -LiteralPath $Patch -Raw -Encoding UTF8 | ConvertFrom-Json
$here = Split-Path -Parent (Resolve-Path -LiteralPath $Patch).ProviderPath
if (-not (Test-Path -LiteralPath $Dir -PathType Container)) { Fail "Папка с файлами игры не найдена: $Dir" }
$Dir = (Resolve-Path -LiteralPath $Dir).ProviderPath

# 1. check every file before anything is written
$plan = @()
foreach ($f in $manifest.files) {
    $path = Join-Path $Dir ($f.path -replace '/', '\')
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Fail "Нет файла $($f.path). Извлеките диск заново и повторите установку." }
    $item = Get-Item -LiteralPath $path
    if ($item.Length -ne [int64]$f.size) { Fail "Файл $($f.path) не того размера: это не PAL-диск SHLPA4 или файл повреждён. Ничего не изменено." }
    $sha = Sha1 $path
    if ($sha -eq $f.patched_sha1) { $plan += @{ f = $f; path = $path; todo = $false }; continue }
    if ($sha -ne $f.vanilla_sha1) { Fail "Файл $($f.path) не от PAL-диска SHLPA4 (или уже изменён чем-то другим). Ничего не изменено." }
    foreach ($w in $f.writes) {
        $blob = Join-Path $here $w.blob
        if (-not (Test-Path -LiteralPath $blob -PathType Leaf)) { Fail "Повреждён русификатор: нет файла $($w.blob)." }
        if ((Get-Item -LiteralPath $blob).Length -ne [int64]$w.size) { Fail "Повреждён русификатор: размер $($w.blob) не совпадает." }
        if ([int64]$w.offset -lt 0 -or [int64]$w.offset + [int64]$w.size -gt [int64]$f.size) { Fail "Повреждён русификатор: запись выходит за пределы $($f.path)." }
    }
    $plan += @{ f = $f; path = $path; todo = $true }
}

# 2. write and check the result
$changed = 0
foreach ($p in $plan) {
    if (-not $p.todo) { continue }
    $f = $p.f
    try { $fs = [IO.File]::Open($p.path, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::Read) }
    catch { Fail "Не удалось открыть $($f.path) для записи ($($_.Exception.Message)). Возможно, игра запущена: закройте её и повторите установку." }
    try {
        foreach ($w in $f.writes) {
            $bytes = [IO.File]::ReadAllBytes((Join-Path $here $w.blob))
            [void]$fs.Seek([int64]$w.offset, [IO.SeekOrigin]::Begin)
            $fs.Write($bytes, 0, $bytes.Length)
        }
        $fs.Flush($true)
    } finally { $fs.Dispose() }
    if ((Sha1 $p.path) -ne $f.patched_sha1) { Fail "После записи хеш $($f.path) не совпал. Извлеките диск заново и повторите установку." }
    $changed++
}
if ($changed) { [Console]::Out.WriteLine("локализация: русский текст и шрифт применены (файлов изменено: $changed)") }
else { [Console]::Out.WriteLine('локализация: уже применена') }
exit 0
