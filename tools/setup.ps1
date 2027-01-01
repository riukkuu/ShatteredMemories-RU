<#
Makes the playable game on this PC from the player's own disc (docs/PACKAGING.md). Run by ShatteredMemories.exe
(its Set Up page, or --prepare for RecompLauncher), or by hand:

  powershell -ExecutionPolicy Bypass -File tools\setup.ps1 -Game <folder or disc image> [-Textures <HD texture pack>]

-Game is a disc image of the PAL disc (SHLPA4) or the USA disc NTSC-U (R5WEA4; ISO, RVZ, WBFS, CISO, GCZ, WIA), or its
extracted DATA partition. Dolphin's own DolphinTool.exe reads the image: the one on this PC, or with -FetchDolphinTool
one downloaded from dolphin-emu.org (20 MB, tools\toolchain.ps1). This project never decrypts and holds no keys. Without
-Game the files kept from an earlier set-up are used (a rebuild after an update).

The game is compiled with the Visual Studio of this PC when it has all that is needed, with clang 22 or newer. Otherwise
Microsoft's compiler and Windows SDK are downloaded into buildtools\ (tools\toolchain.ps1), which takes the two switches: they
say that the player has accepted Microsoft's licences, https://go.microsoft.com/fwlink/?LinkId=2327714 and https://aka.ms/WinSDKLicenseURL.

-Textures is the player's own HD texture pack for the Wii version, made for Dolphin: the .rar (or .zip, .7z) or the folder it
unpacks to. What fits this game goes to gamedata\hd_textures.bin (docs/HD_TEXTURES.md); it can be added later too.

Steps: find or fetch the build tools, copy the game files to gamedata\extracted\DATA, apply the Russian localization
for that disc (localization\ru for SHLPA4, localization\ru_ntsc for R5WEA4, through tools\localize.ps1: translated
strings and font, on the player's own files), build the recompiler, translate main.dol to C++ (generated\), compile
the game (build\release\shsm_game.exe) for that disc's title config (tools\recomp\config\<id>). Finished steps are not
repeated. Another disc chosen later replaces the kept files and the build.
Output: "progress <0-1> <text>" lines, "wrong-input game <reason>" when the files are not the right game, the reason
last when it stops. Exit codes: 0 done, 1 stopped, 2 a licence is not accepted.
#>
param([string]$Game = '', [string]$Textures = '', [int]$Jobs = 0, [string]$Lang = '', [switch]$AcceptMsvcLicense, [switch]$AcceptSdkLicense, [switch]$FetchDolphinTool)
$ErrorActionPreference = 'Stop'
# The player's language (settings.ini: [launcher] language, or -Lang ru|en from ShatteredMemories.exe): every line below
# goes to the Set Up page or to RecompLauncher. toolchain.ps1 and localize.ps1 read SHSM_LANG too.
if ($Lang) { $env:SHSM_LANG = $Lang.ToLowerInvariant() }
function T([string]$ru, [string]$en) { if ("$env:SHSM_LANG" -match '^(?i)en') { $en } else { $ru } }
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
$Root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $Root
$Data = Join-Path $Root 'gamedata'
$Disc = Join-Path $Data 'extracted\DATA'
$Ready = Join-Path $Data 'ready.txt'          # written last: a set-up that was cut short never looks finished
$Copied = Join-Path $Data 'extracted\complete.txt'
$TitleStamp = Join-Path $Data 'title.txt'     # which disc (SHLPA4, R5WEA4) the kept files are from
$Tools = Join-Path $Root 'buildtools'
$ConfigRoot = Join-Path $Root 'tools\recomp\config'
$Titles = @('SHLPA4', 'R5WEA4')               # PAL and NTSC-U (USA): a folder tools\recomp\config\<id> and a title config each
$GenDirs = @{ SHLPA4 = 'generated'; R5WEA4 = 'generated_ntsc' }  # the translated code of each disc (tools\build.ps1 -Title)
$Exe = Join-Path $Root 'build\release\shsm_game.exe'
$Version = (Get-Content -LiteralPath (Join-Path $Root 'VERSION') -TotalCount 1).Trim()

$script:last = ''
function Progress([double]$f, [string]$text) {
    $l = 'progress {0} {1}' -f $f.ToString('0.000', [Globalization.CultureInfo]::InvariantCulture), $text
    if ($l -ne $script:last) { $script:last = $l; [Console]::Out.WriteLine($l); [Console]::Out.Flush() }
}
function Stop-Setup([string]$why, [int]$code = 1) { [Console]::Out.WriteLine($why); [Console]::Out.Flush(); exit $code }
function Wrong-Input([string]$why, [string]$id = 'game') { [Console]::Out.WriteLine("wrong-input $id $why"); [Console]::Out.Flush(); exit 1 }
function Sha1([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA1).Hash.ToLowerInvariant() }

# What one disc needs: $Title, $Config, $want (its files), $dol, $total, $LocPatch and $AltSha (the localized hashes).
function Use-Title([string]$id) {
    $script:Title = $id
    $script:Config = Join-Path $ConfigRoot $id
    # "<sha1> <size> <path>": hashes only
    $script:want = foreach ($l in Get-Content -LiteralPath (Join-Path $Config 'extract_sha1.txt')) {
        if ($l -match '^([0-9a-fA-F]{40})\s+(\d+)\s+(.+)$') {
            [pscustomobject]@{ sha = $Matches[1].ToLowerInvariant(); size = [int64]$Matches[2]; path = $Matches[3].Trim() }
        }
    }
    $script:dol = $want | Where-Object { $_.path -eq 'sys/main.dol' } | Select-Object -First 1
    $script:total = [double](($want | Measure-Object size -Sum).Sum)
    # The Russian localization patch of this disc: a folder under localization\ whose patch.json names the disc in
    # "game" (without the field: the PAL one). The localized files are accepted as game files too, so an installed
    # set-up is not redone.
    $script:LocPatch = ''
    foreach ($d in @(Get-ChildItem -LiteralPath (Join-Path $Root 'localization') -Directory -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $p = Join-Path $d.FullName 'patch.json'
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        $m = Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json
        $g = if ($m.PSObject.Properties.Name -contains 'game') { "$($m.game)" } else { 'SHLPA4' }
        if ($g -eq $id) { $script:LocPatch = $p; break }
    }
    $script:AltSha = @{}
    if ($LocPatch) {
        $locManifest = Get-Content -LiteralPath $LocPatch -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($lf in $locManifest.files) { $AltSha[$lf.path] = @($lf.vanilla_sha1, $lf.patched_sha1) }
    }
}
function Test-GameHash($f, [string]$sha) { ($sha -eq $f.sha) -or ($AltSha.ContainsKey($f.path) -and ($AltSha[$f.path] -contains $sha)) }
function Apply-Localization([double]$at) {
    if (-not $LocPatch) { return }
    Progress $at (T 'Русская локализация' 'Russian localization')
    $ErrorActionPreference = 'Continue'
    $say = @(& powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'localize.ps1') -Dir $Disc -Patch $LocPatch 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code) { Stop-Setup (T "Русская локализация не применилась: $($say -join ' ')" "The Russian localization could not be applied: $($say -join ' ')") }
    foreach ($l in $say) { if ($l) { [Console]::Out.WriteLine($l) } }
}

# The id of a disc image, from its header: stored as it is in every format but GCZ, at 0 (ISO), 0x58 (WIA, RVZ), 0x200
# (WBFS), 0x8000 (CISO), with the Wii's magic number 0x18 after its start (Dolphin's docs/WiaAndRvz.md, WiiBrew).
# '' if it is not one.
function Get-ImageId([string]$path) {
    try {
        $head = New-Object byte[] 0x8020
        $f = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
        try { [void]$f.Read($head, 0, $head.Length) } finally { $f.Dispose() }
        foreach ($at in 0, 0x58, 0x200, 0x8000) {
            if ([BitConverter]::ToString($head, $at + 0x18, 4) -eq '5D-1C-9E-A3') { return [Text.Encoding]::ASCII.GetString($head, $at, 6) }
        }
    } catch {}
    return ''
}
# The id of an extracted DATA folder: sys\boot.bin's, else the hash of sys\main.dol against the known discs.
function Get-FolderId([string]$dir) {
    $boot = Join-Path $dir 'sys\boot.bin'
    if (Test-Path -LiteralPath $boot) { return [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($boot), 0, 6) }
    $dolPath = Join-Path $dir 'sys\main.dol'
    if (Test-Path -LiteralPath $dolPath) {
        $sha = Sha1 $dolPath
        foreach ($t in $Titles) {
            foreach ($l in Get-Content -LiteralPath (Join-Path $ConfigRoot "$t\extract_sha1.txt")) {
                if ($l -match '^([0-9a-fA-F]{40})\s+\d+\s+sys/main\.dol\s*$' -and $Matches[1].ToLowerInvariant() -eq $sha) { return $t }
            }
        }
    }
    return ''
}
# The disc the kept files (gamedata) are from; '' if there are none or they are not known.
function Get-InstalledTitle {
    if (Test-Path -LiteralPath $TitleStamp -PathType Leaf) {
        $t = (Get-Content -LiteralPath $TitleStamp -TotalCount 1).Trim()
        if ($Titles -contains $t) { return $t }
    }
    if (Test-Path -LiteralPath $Copied -PathType Leaf) {  # a set-up from before title.txt: complete.txt holds the disc's main.dol hash
        $sha = (Get-Content -LiteralPath $Copied -TotalCount 1).Trim()
        foreach ($t in $Titles) {
            foreach ($l in Get-Content -LiteralPath (Join-Path $ConfigRoot "$t\extract_sha1.txt")) {
                if ($l -match '^([0-9a-fA-F]{40})\s+\d+\s+sys/main\.dol\s*$' -and $Matches[1].ToLowerInvariant() -eq $sha) { return $t }
            }
        }
    }
    return ''
}
function Test-DiscId([string]$id) {
    if ($Titles -notcontains $id) { Wrong-Input (T "Это диск $id. Игре нужен диск Silent Hill: Shattered Memories для Wii: европейский PAL (SHLPA4) или американский NTSC-U (США, R5WEA4)." "This is the disc $id. The game needs the Wii disc of Silent Hill: Shattered Memories: the European one PAL (SHLPA4) or the American one NTSC-U (USA, R5WEA4).") }
}

# --- which disc: the one chosen now, else the kept one (a rebuild) ---
if ($Game -and -not (Test-Path -LiteralPath $Game)) { Wrong-Input (T "По пути $Game ничего нет." "There is nothing at $Game.") }
$haveFiles = (Test-Path -LiteralPath $Copied) -and (Test-Path -LiteralPath (Join-Path $Disc 'sys\main.dol'))
$keptTitle = if ($haveFiles) { Get-InstalledTitle } else { '' }
$given = ''
if ($Game -and (Test-Path -LiteralPath $Game)) {
    if (Test-Path -LiteralPath $Game -PathType Leaf) { $given = Get-ImageId $Game }
    else {
        $probe = (Resolve-Path -LiteralPath $Game).ProviderPath
        $d0 = @($probe, (Join-Path $probe 'DATA'), (Split-Path -Parent $probe)) |
            Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'sys\main.dol')) } | Select-Object -First 1
        if ($d0) { $given = Get-FolderId $d0 }
    }
}
if ($given) { Test-DiscId $given }  # a wrong disc is refused before anything is downloaded or built
$Title = if ($Titles -contains $given) { $given } elseif ($keptTitle) { $keptTitle } else { 'SHLPA4' }
if ($Titles -contains $given -and $haveFiles -and $keptTitle -and $given -ne $keptTitle) {
    # the other disc: the kept files are the set-up's own copy under gamedata, they go, and the game is built anew
    Remove-Item -LiteralPath $Ready -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $Copied -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $TitleStamp -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $Disc) { Remove-Item -LiteralPath $Disc -Recurse -Force }
    $haveFiles = $false
}
Use-Title $Title

# --- the player's HD texture pack ---
$Tool = Join-Path $Root 'build\release\shsm_recomp.exe'
$HdFile = Join-Path $Data 'hd_textures.bin'
$HdStamp = Join-Path $Data 'hd_textures.stamp'  # which pack and tool the file was made from
if ($Textures -and -not (Test-Path -LiteralPath $Textures)) { Wrong-Input (T "По пути $Textures ничего нет." "There is nothing at $Textures.") 'textures' }
# The pack's names are long: \\?\ lifts Windows' limit of 260 characters for a path.
function Long-Path([string]$p) { if ($p.StartsWith('\\?\')) { $p } elseif ($p.StartsWith('\\')) { '\\?\UNC\' + $p.Substring(2) } else { '\\?\' + $p } }
function Remove-Unpacked([string]$p) { if (Test-Path -LiteralPath $p) { [IO.Directory]::Delete((Long-Path $p), $true) } }
function Test-Space($item) {
    $free = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($Data)).AvailableFreeSpace
    $need = if ($item.PSIsContainer) { 10GB } else { 25GB }
    if ($free -lt $need) {
        Stop-Setup (T ('Для преобразования HD-текстур нужно {0:0} ГБ свободного места, а свободно {1:0} ГБ.' -f ($need / 1GB), ($free / 1GB)) `
                         ('The HD textures need {0:0} GB free while they are converted; {1:0} GB are free.' -f ($need / 1GB), ($free / 1GB)))
    }
}
# What the names tell, before anything is unpacked, downloaded or built. shsm_recomp looks into the files later.
function Test-Textures {
    if (-not $Textures) { return }
    $item = Get-Item -LiteralPath $Textures
    if ($item.PSIsContainer) {
        $names = @([IO.Directory]::EnumerateFiles((Long-Path $item.FullName), '*', 'AllDirectories'))
    } else {
        $ErrorActionPreference = 'Continue'
        $names = @(& "$env:SystemRoot\System32\tar.exe" -tf $item.FullName 2>$null)
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code) { Wrong-Input (T 'Windows не смогла прочитать этот архив. Распакуйте его сами и выберите папку или откажитесь от HD-текстур.' 'Windows could not read this archive. Unpack it yourself and choose the folder, or leave the HD textures out.') 'textures' }
    }
    # The disc's texture hashes (XXH64 of each texture's first level, as in Dolphin's file names). A title without
    # the list yet takes the pack's own files: shsm_recomp textures reads them and says if it is not a pack.
    $known = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $list = Join-Path $Config 'texture_hashes.txt'
    $hasList = Test-Path -LiteralPath $list -PathType Leaf
    if ($hasList) { foreach ($l in [IO.File]::ReadAllLines($list)) { if ($l[0] -ne '#') { [void]$known.Add($l) } } }
    $named = $plain = $fits = $other = 0
    foreach ($n in $names) {
        if ($n -notmatch '(?:^|[\\/])tex1_\d+x\d+_(?:m_)?([0-9a-f]{16})_(?:[0-9a-f]{16}_)?(\d{1,2})\.(\w+)$') { continue }
        if ($Matches[3] -ne 'dds') { $other++; continue }
        $named++
        if ([int]$Matches[2] -lt 4) { $plain++ } elseif (-not $hasList -or $known.Contains($Matches[1])) { $fits++ }
    }
    if (-not $named) {
        if ($other) { Wrong-Input (T 'Файлы этого HD-пака — не .dds. Установка читает паки из .dds DXT5 (BC3), а не PNG.' 'The files of this HD texture pack are not .dds files. The set-up reads packs of DXT5 (BC3) .dds files, not PNG.') 'textures' }
        Wrong-Input (T "Это не HD-пак текстур для Dolphin: в нём нет файлов с именами tex1_... Паки для версий для PlayStation 2 и PSP не подходят." 'This is not an HD texture pack for Dolphin: no file in it is named tex1_... Packs for the PlayStation 2 or PSP version do not fit.') 'textures'
    }
    if (-not $fits) { Wrong-Input (T 'Ни один файл этого HD-пака не относится к этой игре. Пак должен быть сделан для Wii-версии Silent Hill: Shattered Memories.' 'None of the files in this HD texture pack belongs to this game. It must be made for the Wii version of Silent Hill: Shattered Memories.') 'textures' }
    [Console]::Out.WriteLine((T "текстуры: $fits из $named файлов подходят этому диску; $plain — зерно плёнки или шрифты, они остаются оригинальными" "textures: $fits of $named files fit this disc; $plain are film grain or fonts, which stay original"))
}
function Import-Textures([double]$at) {
    if (-not $Textures) { return }
    $item = Get-Item -LiteralPath $Textures
    $size = if ($item.PSIsContainer) { 0 } else { $item.Length }
    $key = "$($item.FullName) $size $($item.LastWriteTimeUtc.Ticks) $(Sha1 $Tool)"
    if ((Test-Path -LiteralPath $HdFile) -and (Test-Path -LiteralPath $HdStamp) -and (Get-Content -LiteralPath $HdStamp -TotalCount 1 -Encoding utf8) -eq $key) { return }
    Test-Space $item
    $from = $item.FullName
    $tmp = Join-Path $Data 'hd_tmp'  # ours: what a cancelled run left goes first
    Remove-Unpacked $tmp
    if (-not $item.PSIsContainer) {
        Progress $at (T 'Распаковка HD-текстур' 'Unpacking the HD textures')
        New-Item -ItemType Directory -Force $tmp | Out-Null
        $ErrorActionPreference = 'Continue'
        & "$env:SystemRoot\System32\tar.exe" -xf $from -C $tmp 2>&1 | Out-Null  # Windows' own; it reads rar, zip and 7z
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($code) {
            Remove-Unpacked $tmp
            Wrong-Input (T 'Windows не смогла распаковать этот архив. Распакуйте его сами и выберите папку или откажитесь от HD-текстур.' 'Windows could not unpack this archive. Unpack it yourself and choose the folder, or leave the HD textures out.') 'textures'
        }
        $from = $tmp
    }
    Progress $at (T 'Преобразование HD-текстур' 'Converting the HD textures')
    $new = "$HdFile.new"
    $ErrorActionPreference = 'Continue'
    $said = @(& $Tool textures (Long-Path $from) $new 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Remove-Unpacked $tmp
    if ($code -eq 3) { Wrong-Input (T "Этот HD-пак текстур нельзя использовать: $($said -join ' ')" "This HD texture pack cannot be used: $($said -join ' ')") 'textures' }
    if ($code) { Stop-Setup (T "HD-текстуры не удалось преобразовать: $($said -join ' ')" "The HD textures could not be converted: $($said -join ' ')") }
    Move-Item -LiteralPath $new -Destination $HdFile -Force
    Set-Content -LiteralPath $HdStamp -Value $key -Encoding utf8
    [Console]::Out.WriteLine($said -join ' ')
}

Test-Textures

# --- already done? ---
$haveFiles = (Test-Path -LiteralPath $Copied) -and (Test-Path -LiteralPath (Join-Path $Disc 'sys\main.dol'))
# an image whose header says no id (GCZ keeps it compressed): only Dolphin's tool can tell which disc it is
$unknownImage = $Game -and (Test-Path -LiteralPath $Game -PathType Leaf) -and -not $given
if ($haveFiles -and -not $unknownImage -and (Test-Path -LiteralPath $Exe) -and (Test-Path -LiteralPath $Ready) -and
    (Get-Content -LiteralPath $Ready -TotalCount 1).Trim() -eq $Version) {
    Apply-Localization 0.5
    Import-Textures 0.5
    Progress 1 (T 'Уже собрано' 'Already built')
    exit 0
}
Remove-Item -LiteralPath $Ready -ErrorAction SilentlyContinue

# --- the dates of the source files ---
# Ninja compiles what is dated after the last build, and the dates in a release do not tell that: a file changed before the
# player's last set-up was skipped by the update. So the files whose content is not that of the last set-up are dated now; all
# of them, once, for a build from before there was a list. Files dated ahead too: a zip keeps local times without their zone,
# and west of where the release was made Ninja stops at them ("manifest 'build.ninja' still dirty", issue 9).
$Sources = Join-Path $Data 'sources.txt'  # "<SHA-256> <path>" for each file, written once the dates are right
$known = New-Object Collections.Generic.HashSet[string]
if (Test-Path -LiteralPath $Sources) { foreach ($l in [IO.File]::ReadAllLines($Sources)) { [void]$known.Add($l) } }
$built = Test-Path -LiteralPath (Join-Path $Root 'build\release')
$now = Get-Date
$list = foreach ($name in 'CMakeLists.txt', 'CMakePresets.json', 'runtime', 'launcher', 'frontend', 'third_party', 'tests', 'tools', 'prebuilt') {
    $at = Join-Path $Root $name
    if (-not (Test-Path -LiteralPath $at)) { continue }
    foreach ($f in Get-ChildItem -LiteralPath $at -Recurse -File) {
        $l = "$((Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash) $($f.FullName.Substring($Root.Length + 1))"
        if ($f.LastWriteTime -gt $now -or ($built -and -not $known.Contains($l))) { $f.LastWriteTime = $now }
        $l
    }
}
New-Item -ItemType Directory -Force $Data | Out-Null
[IO.File]::WriteAllLines($Sources, [string[]]$list)
if ($Textures -and -not (Test-Path -LiteralPath $HdFile)) { Test-Space (Get-Item -LiteralPath $Textures) }  # before the long part

# --- the disc image: what can be said about it before anything is downloaded ---
$byHand = T 'Или извлеките диск сами: в Dolphin откройте Properties, Filesystem, щёлкните правой кнопкой по Data Partition и выберите Extract Entire Partition. Затем выберите эту папку.' 'Or extract the disc yourself: in Dolphin, Properties, Filesystem, right-click Data Partition, Extract Entire Partition. Then choose that folder.'
$dolphin = $null
if ($Game -and (-not $haveFiles -or $unknownImage)) {
    if (-not (Test-Path -LiteralPath $Game)) { Wrong-Input (T "По пути $Game ничего нет." "There is nothing at $Game.") }
    if (Test-Path -LiteralPath $Game -PathType Leaf) {
        if ($env:SHSM_TOOLCHAIN -ne 'download') {
            $dolphin = @($env:DOLPHIN_TOOL, (Get-Command DolphinTool -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source),
                         "$env:ProgramFiles\Dolphin-x64\DolphinTool.exe", "$env:ProgramFiles\Dolphin\DolphinTool.exe",
                         "$env:ProgramFiles\Dolphin Emulator\DolphinTool.exe") |
                Where-Object { $_ -and (Test-Path -LiteralPath $_) -and ("$(& $_ extract --help)" -match '--partition') } |  # old ones cannot extract
                Select-Object -First 1
        }
        if (-not $dolphin -and -not $FetchDolphinTool) {
            Stop-Setup (T "Образ диска читается инструментом Dolphin, а его нет на этом ПК. Включите его загрузку (20 МБ) и снова нажмите «Установить». $byHand" "A disc image is read with Dolphin's disc tool, which is not on this PC. Turn on its download (20 MB), then press Set Up again. $byHand")
        }
    }
}

# --- 1. build tools ---
Progress 0.01 (T 'Проверка инструментов сборки' 'Checking the build tools')
. (Join-Path $PSScriptRoot 'toolchain.ps1')
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = if (Test-Path -LiteralPath $vswhere) { & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath }
$installed = $env:SHSM_TOOLCHAIN -ne 'download' -and $vs -and (Test-Path -LiteralPath "$vs\VC\Tools\Llvm\x64\bin\clang-cl.exe") -and
    (Test-Path -LiteralPath "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe") -and
    (Test-Path -LiteralPath "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe") -and
    (Test-Path -Path "${env:ProgramFiles(x86)}\Windows Kits\10\Include\*\um\windows.h") -and
    (Get-ClangMajor "$vs\VC\Tools\Llvm\x64\bin\clang-cl.exe") -ge $OldestClang
# (SHSM_TOOLCHAIN=download: as if there were none, for tools\release\test_toolchain.ps1)
# what a set-up once downloaded is used again: the same compiler, so an update compiles only what changed
$buildArgs = @()
$cmake = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
if ((Test-Toolchain $Tools) -or -not $installed) {
    if (-not (Test-Toolchain $Tools)) {
        if (-not ($AcceptMsvcLicense -and $AcceptSdkLicense)) {
            Stop-Setup (T ("Игра собирается на этом ПК компилятором C++ от Microsoft и Windows SDK. Примите их лицензии, чтобы скачать " +
                          'их (130 МБ), и снова нажмите «Установить».') `
                         ("The game is compiled on this PC, with Microsoft's C++ compiler and Windows SDK. Accept their licences to download " +
                          'them (130 MB), then press Set Up again.')) 2
        }
        try { Get-Toolchain $Tools { param($part, $text) Progress (0.01 + 0.07 * $part) $text } } catch { Stop-Setup $_.Exception.Message }
    }
    $buildArgs = '-Tools', $Tools
    $cmake = "$Tools\cmake\bin\cmake.exe"
}

# --- 2. the game files ---
if ($Game -and (-not $haveFiles -or $unknownImage)) {
    New-Item -ItemType Directory -Force $Data | Out-Null
    $free = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($Data)).AvailableFreeSpace
    if ($free -lt $total + 4GB) {
        Stop-Setup (T ('Для файлов игры и сборки нужно {0:0} ГБ свободного места, а свободно {1:0} ГБ.' -f (($total + 4GB) / 1GB), ($free / 1GB)) `
                         ('The drive needs {0:0} GB free for the game files and the build; {1:0} GB are free.' -f (($total + 4GB) / 1GB), ($free / 1GB)))
    }
    $src = $tmp = $null
    if (Test-Path -LiteralPath $Game -PathType Leaf) {
        # a disc image: Dolphin's own tool reads it, the one of this PC (checked above) or else the downloaded one
        if (-not $dolphin) {
            try { $dolphin = Get-DolphinTool (Join-Path $Tools 'dolphin') $cmake { param($part, $text) Progress (0.08 + 0.02 * $part) $text } }
            catch { Stop-Setup (T "$($_.Exception.Message) Проверьте подключение к интернету и снова нажмите «Установить». $byHand" "$($_.Exception.Message) Check the internet connection, then press Set Up again. $byHand") }
        }
        $m = & $dolphin header -i $Game | Select-String -Pattern '^Game ID:\s*(\S+)' | Select-Object -First 1
        if (-not $m) { Wrong-Input (T "Инструмент Dolphin не может прочитать этот файл как образ диска. Возможно, он повреждён или недокачан." "Dolphin's disc tool cannot read this file as a disc image. It may be damaged or cut short.") }
        $id = $m.Matches[0].Groups[1].Value
        Test-DiscId $id
        if ($id -ne $Title) {
            # the header alone did not tell the disc (GCZ): it is the other one, the kept files go and its own are used
            Remove-Item -LiteralPath $Ready -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $Copied -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $TitleStamp -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $Disc) { Remove-Item -LiteralPath $Disc -Recurse -Force }
            $haveFiles = $false
            Use-Title $id
            $Title = $id
        }
        Progress 0.10 (T 'Извлечение диска. Это может занять несколько минут' 'Extracting the disc. This can take a few minutes')
        $tmp = Join-Path $Data 'extract_tmp'  # ours: what a cancelled run left goes first
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        & $dolphin extract -i $Game -o $tmp -p DATA -q | Out-Null
        if ($LASTEXITCODE) { Wrong-Input (T "Инструмент Dolphin не смог извлечь этот образ диска (код $LASTEXITCODE). Возможно, он повреждён." "Dolphin's disc tool could not extract this disc image (code $LASTEXITCODE). It may be damaged.") }
        $src = $tmp
    } else { $src = (Resolve-Path -LiteralPath $Game).ProviderPath }
    # the folder with sys\main.dol: this one, DATA below it, or its parent (sys or files was chosen)
    $dir = @($src, (Join-Path $src 'DATA'), (Split-Path -Parent $src)) |
        Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'sys\main.dol')) } | Select-Object -First 1
    if (-not $dir) { Wrong-Input (T 'В этой папке нет sys\main.dol. Выберите извлечённый раздел Data Partition — папку, в которой есть "sys" и "files".' 'This folder has no sys\main.dol. Choose the extracted Data Partition: the folder that holds "sys" and "files".') }
    $boot = Join-Path $dir 'sys\boot.bin'
    if (Test-Path -LiteralPath $boot) { Test-DiscId ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($boot), 0, 6)) }
    if (-not (Test-GameHash $dol (Sha1 (Join-Path $dir 'sys\main.dol')))) { Wrong-Input (T "sys\main.dol не от диска $Title или был изменён." "sys\main.dol is not the one of the disc $Title, or it was changed.") }
    foreach ($f in $want) {
        $i = Get-Item -LiteralPath (Join-Path $dir $f.path) -ErrorAction SilentlyContinue
        if (-not $i -or $i.Length -ne $f.size) { Wrong-Input (T "Файла $($f.path) нет или он недокачан. Извлеките весь раздел Data Partition заново." "$($f.path) is missing or cut short. Extract the whole Data Partition again.") }
    }
    $done = 0.0
    foreach ($f in $want) {
        Progress (0.12 + 0.08 * [Math]::Round($done / $total, 2)) $(if ($tmp) { T 'Проверка файлов игры' 'Checking the game files' } else { T 'Копирование файлов игры' 'Copying the game files' })
        $to = Join-Path $Disc $f.path
        $have = Get-Item -LiteralPath $to -ErrorAction SilentlyContinue
        $haveOk = $have -and $have.Length -eq $f.size -and (Test-GameHash $f (Sha1 $to))
        if (-not $haveOk) {
            New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
            # what was extracted here is moved: no second copy of 3.5 GB
            if ($tmp) { Move-Item -LiteralPath (Join-Path $dir $f.path) -Destination $to -Force }
            else { Copy-Item -LiteralPath (Join-Path $dir $f.path) -Destination $to -Force }
            if (-not (Test-GameHash $f (Sha1 $to))) { Wrong-Input (T "Файл $($f.path) отличается от файла с диска $Title`: дамп или извлечение повреждены." "$($f.path) differs from the disc $Title's: the dump or the extraction is damaged.") }
        }
        $done += $f.size
    }
    if (Test-Path -LiteralPath (Join-Path $Data 'extract_tmp')) { Remove-Item -LiteralPath (Join-Path $Data 'extract_tmp') -Recurse -Force }
    Set-Content -LiteralPath $Copied -Value $dol.sha -Encoding ascii
    Set-Content -LiteralPath $TitleStamp -Value $Title -Encoding ascii
} elseif (-not $haveFiles) {
    Wrong-Input (T 'Файлов игры ещё нет. Выберите образ диска или извлечённый раздел Data Partition.' 'The game files are not here yet. Choose your disc image, or its extracted Data Partition.')
}

# --- the Russian localization: translated strings, font and pictures, on the player's own files (localization\ru or ru_ntsc) ---
Apply-Localization 0.20

# --- 3 to 5. build ---
if ($Jobs -le 0) {  # the translated files are large: 2 GB of memory per compiler, one core left for the PC
    $mem = 0
    try { $mem = (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory / 1MB } catch {}
    if ($mem -gt 0) { $Jobs = [int][Math]::Max(1, [Math]::Min([Environment]::ProcessorCount - 1, [Math]::Floor($mem / 2))) }
    else { $Jobs = [int][Math]::Max(1, [Environment]::ProcessorCount - 1) }  # no WMI: one job per core but one
}
$log = Join-Path $Data 'setup.log'
Set-Content -LiteralPath $log -Value (T "установка $Version, потоков: $Jobs" "set-up of $Version, $Jobs jobs") -Encoding utf8
function Build([string]$target, [double]$from, [double]$to, [string]$text) {
    Progress $from $text
    $ErrorActionPreference = 'Continue'
    & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build.ps1') -Config Release -Jobs $Jobs -Target $target -Title $Title @buildArgs 2>&1 |
        ForEach-Object {
            $l = "$_"
            Add-Content -LiteralPath $log -Value $l -Encoding utf8
            if ($l -match '^\[(\d+)/(\d+)\]') { Progress ($from + ($to - $from) * [double]$Matches[1] / [double]$Matches[2]) "${text}: $($Matches[1])$(T ' из ' ' of ')$($Matches[2])" }
        }
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code) {
        $why = @(Select-String -LiteralPath $log -Pattern ': (fatal )?error|error:|LNK\d+' | Select-Object -Last 3 | ForEach-Object { $_.Line.Trim() }) -join "`n"
        # nothing that looks like an error line: the last lines of the log still tell where it stopped
        if (-not $why) { $why = @(Get-Content -LiteralPath $log -Tail 8 | Where-Object { "$_".Trim() } | Select-Object -Last 3) -join "`n" }
        # The launcher's Set Up page shows the last lines of this script: the reason goes after the summary, not before it.
        Stop-Setup (T "Сборка остановлена. Полный журнал: $log`n$why" "Building stopped. The full log is $log`n$why")
    }
}
Build 'shsm_recomp' 0.20 0.25 (T 'Сборка рекомпилятора' 'Building the recompiler')
Progress 0.25 (T 'Трансляция кода игры' 'Translating the game code')
# the game's icon, from the disc's channel banner; without it the build takes the project's own
$ErrorActionPreference = 'Continue'
& (Join-Path $Root 'build\release\shsm_recomp.exe') icon (Join-Path $Disc 'files\opening.bnr') (Join-Path $Data 'icon.ico') 2>&1 | ForEach-Object { Add-Content -LiteralPath $log -Value "$_" -Encoding utf8 }
$ErrorActionPreference = 'Stop'
$gen = Join-Path $Root $GenDirs[$Title]
$genStamp = Join-Path $gen 'complete.txt'
$tool = Join-Path $Root 'build\release\shsm_recomp.exe'
$key = "$(Sha1 $tool) $($dol.sha) $(Sha1 (Join-Path $Config 'analysis.txt')) $(Sha1 (Join-Path $Config 'hle.txt')) $(Sha1 (Join-Path $Config 'symbols.txt')) $(Sha1 (Join-Path $Config 'title.txt'))"
if (-not (Test-Path -LiteralPath $genStamp) -or (Get-Content -LiteralPath $genStamp -TotalCount 1) -ne $key) {
    if (Test-Path -LiteralPath $genStamp) { Remove-Item -LiteralPath $genStamp }
    & $tool generate (Join-Path $Disc 'sys\main.dol') (Join-Path $Config 'analysis.txt') (Join-Path $Config 'hle.txt') $gen | Add-Content -LiteralPath $log -Encoding utf8
    if ($LASTEXITCODE) { Stop-Setup (T "Трансляция кода игры остановлена (код $LASTEXITCODE). Полный журнал: $log" "Translating the game code stopped (code $LASTEXITCODE). The full log is $log") }
    Set-Content -LiteralPath $genStamp -Value $key -Encoding ascii
}
Import-Textures 0.28
Build 'shsm_game' 0.30 0.99 (T 'Компиляция игры' 'Compiling the game')
if (-not (Test-Path -LiteralPath $Exe)) { Stop-Setup (T "Сборка завершилась без $Exe. Полный журнал: $log" "The build ended without $Exe. The full log is $log") }
Set-Content -LiteralPath $Ready -Value $Version -Encoding ascii
Progress 1 (T 'Готово к игре' 'Ready to play')
exit 0
