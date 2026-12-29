<#
Applies a Russian localization patch (localization\ru for the PAL disc SHLPA4, a folder with "game" in its patch.json
for another disc) to the player's own extracted files:

  powershell -ExecutionPolicy Bypass -File tools\localize.ps1 -Dir gamedata\extracted\DATA [-Patch localization\ru\patch.json]

Only the bytes the patch lists (translated string tables, font) are written, at the same offsets and sizes as on that
disc. The files are checked by SHA1 first: a file that is neither the pristine disc's one nor the already localized one
is left untouched. Steps: check all files, write, check the result. Exit codes: 0 applied or already applied, 1 not applied.
#>
param([Parameter(Mandatory = $true)][string]$Dir, [string]$Patch = '')
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
if (-not $Patch) { $Patch = Join-Path (Split-Path -Parent $PSScriptRoot) 'localization\ru\patch.json' }
if (-not (Get-Command T -ErrorAction SilentlyContinue)) {
    function T([string]$ru, [string]$en) { if ("$env:SHSM_LANG" -match '^(?i)en') { $en } else { $ru } }
}
function Fail([string]$why) { [Console]::Out.WriteLine($why); [Console]::Out.Flush(); exit 1 }
function Sha1([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA1).Hash.ToLowerInvariant() }

if (-not (Test-Path -LiteralPath $Patch -PathType Leaf)) { Fail (T "Русификатор не найден: $Patch" "The Russian localization patch was not found: $Patch") }
$manifest = Get-Content -LiteralPath $Patch -Raw -Encoding UTF8 | ConvertFrom-Json
$game = if ($manifest.PSObject.Properties.Name -contains 'game') { "$($manifest.game)" } else { 'SHLPA4' }
$here = Split-Path -Parent (Resolve-Path -LiteralPath $Patch).ProviderPath
if (-not (Test-Path -LiteralPath $Dir -PathType Container)) { Fail (T "Папка с файлами игры не найдена: $Dir" "The folder with the game files was not found: $Dir") }
$Dir = (Resolve-Path -LiteralPath $Dir).ProviderPath

# The patch's own files: the Russian bytes, and the original disc's bytes that the game puts back for English
# (runtime/core/localization.cpp). A patch without the originals cannot switch the game to English.
foreach ($f in $manifest.files) {
    foreach ($w in $f.writes) {
        foreach ($name in $w.blob, $w.orig_blob) {
            if (-not $name) { Fail (T "Повреждён русификатор: у записи в $($f.path) не указаны файлы." "The localization patch is damaged: a write in $($f.path) names no files.") }
            $p = Join-Path $here $name
            if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Fail (T "Повреждён русификатор: нет файла $name." "The localization patch is damaged: $name is missing.") }
            if ((Get-Item -LiteralPath $p).Length -ne [int64]$w.size) { Fail (T "Повреждён русификатор: размер $name не совпадает." "The localization patch is damaged: the size of $name does not match.") }
        }
    }
}

# 1. check every file before anything is written
$plan = @()
foreach ($f in $manifest.files) {
    $path = Join-Path $Dir ($f.path -replace '/', '\')
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Fail (T "Нет файла $($f.path). Извлеките диск заново и повторите установку." "$($f.path) is missing. Extract the disc again and repeat the set-up.") }
    $item = Get-Item -LiteralPath $path
    if ($item.Length -ne [int64]$f.size) { Fail (T "Файл $($f.path) не того размера: это не диск $game или файл повреждён. Ничего не изменено." "$($f.path) is not the right size: this is not the disc $game, or the file is damaged. Nothing was changed.") }
    $sha = Sha1 $path
    if ($sha -eq $f.patched_sha1) { $plan += @{ f = $f; path = $path; todo = $false }; continue }
    if ($sha -ne $f.vanilla_sha1) { Fail (T "Файл $($f.path) не от диска $game (или уже изменён чем-то другим). Ничего не изменено." "$($f.path) is not from the disc $game (or was already changed by something else). Nothing was changed.") }
    foreach ($w in $f.writes) {
        $blob = Join-Path $here $w.blob
        if (-not (Test-Path -LiteralPath $blob -PathType Leaf)) { Fail (T "Повреждён русификатор: нет файла $($w.blob)." "The localization patch is damaged: $($w.blob) is missing.") }
        if ((Get-Item -LiteralPath $blob).Length -ne [int64]$w.size) { Fail (T "Повреждён русификатор: размер $($w.blob) не совпадает." "The localization patch is damaged: the size of $($w.blob) does not match.") }
        if ([int64]$w.offset -lt 0 -or [int64]$w.offset + [int64]$w.size -gt [int64]$f.size) { Fail (T "Повреждён русификатор: запись выходит за пределы $($f.path)." "The localization patch is damaged: a write goes past the end of $($f.path).") }
    }
    $plan += @{ f = $f; path = $path; todo = $true }
}

# 2. write and check the result
$changed = 0
foreach ($p in $plan) {
    if (-not $p.todo) { continue }
    $f = $p.f
    try { $fs = [IO.File]::Open($p.path, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::Read) }
    catch { Fail (T "Не удалось открыть $($f.path) для записи ($($_.Exception.Message)). Возможно, игра запущена: закройте её и повторите установку." "Could not open $($f.path) for writing ($($_.Exception.Message)). The game may be running: close it and repeat the set-up.") }
    try {
        foreach ($w in $f.writes) {
            $bytes = [IO.File]::ReadAllBytes((Join-Path $here $w.blob))
            [void]$fs.Seek([int64]$w.offset, [IO.SeekOrigin]::Begin)
            $fs.Write($bytes, 0, $bytes.Length)
        }
        $fs.Flush($true)
    } finally { $fs.Dispose() }
    if ((Sha1 $p.path) -ne $f.patched_sha1) { Fail (T "После записи хеш $($f.path) не совпал. Извлеките диск заново и повторите установку." "After writing, the hash of $($f.path) did not match. Extract the disc again and repeat the set-up.") }
    $changed++
}
if ($changed) { [Console]::Out.WriteLine((T "локализация: русская версия применена (файлов изменено: $changed)" "localization: the Russian version was applied (files changed: $changed)")) }
else { [Console]::Out.WriteLine((T 'локализация: уже применена' 'localization: already applied')) }
exit 0
