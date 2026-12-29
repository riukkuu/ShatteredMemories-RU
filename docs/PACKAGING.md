# Releases and the set-up

A release is a zip: `ShatteredMemories.exe`, `recomplauncher.json`, the source, the compiled shaders
(`prebuilt\shaders`), `tools\setup.ps1` and the Russian localization patches (`localization\ru` for the PAL disc,
`localization\ru_ntsc` for the NTSC-U (USA) disc: translated strings, font and pictures only, applied by `tools\localize.ps1`).
It holds nothing from the game. Two discs are supported: the European one PAL (`SHLPA4`) and the American one NTSC-U
(USA, `R5WEA4`); each has its title config `tools\recomp\config\<id>` and its translated code (`generated\` for `SHLPA4`,
`generated_ntsc\` for `R5WEA4`). The set-up makes the game on the player's PC:

1. looks for Visual Studio (or its Build Tools) with C++, clang and CMake; without it, downloads the compiler (below);
2. tells the disc from the image's header (or `sys\boot.bin`, or the hash of `sys\main.dol`), extracts the disc image
   with Dolphin's tool (below), checks every file against `tools/recomp/config/<id>/extract_sha1.txt` (hashes only) and
   keeps it in `gamedata\extracted\DATA`; the disc used is written to `gamedata\title.txt`;
3. applies `localization\ru` (PAL) or `localization\ru_ntsc` (NTSC-U, USA) to the player's own `files\data.arc` and
   `sys\main.dol` (same offsets and sizes; the localized hashes are accepted by the set-up, so it is not repeated);
4. builds the recompiler and translates `main.dol` to C++ in `generated\` or `generated_ntsc\`;
5. makes `gamedata\icon.ico` from the title logo in the disc's channel banner (`shsm_recomp icon`,
   `tools/recomp/src/icon.cpp`);
6. compiles the translated code with the runtime, and that icon, to `build\release\shsm_game.exe` (`tools\build.ps1
   -Title <id>` configures the build folder for that disc: `SHSM_TITLE_CONFIG` and `SHSM_GENERATED_DIR`).

Choosing the other disc later replaces the kept files and the build (`gamedata\title.txt` tells which one is there).

A player's own HD texture pack is converted along the way ([HD_TEXTURES.md](HD_TEXTURES.md)). Neither the pack nor
`gamedata\hd_textures.bin` ever goes into a release.

`ShatteredMemories.exe` is in the release, so its file carries the project's own icon (`frontend/icon/own.ico`, drawn by
`tools/release/own_icon.py`). Its window and taskbar button show the disc's icon as soon as that is there. The game gets
the project's own icon too if the one from the disc cannot be made. `package.ps1` lets no other icon into a release.

`gamedata\ready.txt` holds the version and is written last, so a cancelled set-up never looks finished. Running the
set-up again skips what is done; with the same version it prints `progress 1 Уже собрано`. An update builds
again from the kept files, without the disc.

## The disc image

Dolphin's `DolphinTool.exe` reads it: the one of this PC (in the PATH, in Program Files, or named by the `DOLPHIN_TOOL`
variable) or, with `--fetch-dolphin-tool`, one downloaded to `buildtools\dolphin`. That is one official release from
dolphin-emu.org, named with its SHA-256 at `$DolphinRelease` in `tools\toolchain.ps1`; only that program is kept of it. It is
run as a separate program and is neither in the release nor in the repository (it is under the GPL). This project never
decrypts and contains no keys.

A wrong disc is refused before anything is downloaded. The extracted files are moved, not copied, so the set-up needs
3.5 GB for them once.

## The compiler

A PC without Visual Studio gets the compiler in `buildtools\`, in the game's folder: clang-cl, lld, CMake, Ninja, the C++
library and the Windows SDK, 130 MB to download and about 500 MB on the drive. Nothing is installed in Windows, no
administrator rights are needed, and later updates use it again.

`tools\toolchain.txt` lists every file: which of Microsoft's packages it is in, where, and its SHA-256. The packages are
zips on Microsoft's own servers (Visual Studio's and nuget.org), and `tools\toolchain.ps1` fetches only the parts it needs.
An interrupted download goes on where it stopped. None of it is in the release or the repository.

The player accepts Microsoft's two licences first: the ticks in RecompLauncher (`prepare.options`), the button in the menu,
or `--accept-msvc-license --accept-sdk-license`. Without them the set-up stops with code 2 and downloads nothing.

`python -I tools\release\toolchain_list.py` writes the list anew from the Visual Studio installed here, after an update of it.
Microsoft may remove old packages one day; a new list in a new release is the remedy.

Nobody needs the Vulkan SDK to build a release: the headers and the loader's export list are in `third_party/vulkan`. A
checkout has no `prebuilt\shaders` and needs `glslangValidator`, which is in that SDK.

## Making a release

1. Raise `VERSION`. Any change to what the set-up builds needs a new version.
2. `tools\build.ps1 -Config Release -Target shsm_frontend`
3. Try the set-up of a machine without tools, from a disc image: `tools\release\test_toolchain.ps1 -Image <file>`.
4. `tools\release\package.ps1` writes `out\ShatteredMemories-<version>-Windows-x64.zip`.

`recomplauncher.json` repeats the settings table (`runtime/core/settings.cpp`) and the action table
(`runtime/input/bindings.cpp`); change them together. Its schema: https://recomplauncher.com/schema/recomplauncher.json
