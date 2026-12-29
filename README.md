# Silent Hill: Shattered Memories — Russian fork for Windows

[Русская версия](README.ru.md)

**A Russian fork** of the static recompilation of Silent Hill: Shattered Memories (Wii, PAL and NTSC-U) for Windows. It is based on
[VictorMarcinschi/ShatteredMemories](https://github.com/VictorMarcinschi/ShatteredMemories) (MIT); this fork as a whole
is distributed under GPL-3.0. The original project, with its full description, screenshots and documentation, lives
there — everything that is not listed below is its work, unchanged.

Silent Hill: Shattered Memories is a psychological horror game: Harry Mason searches a frozen town for his missing
daughter, with a flashlight, a phone and no weapons. The recompilation turns the Wii release into a native Windows
program: the game's own code is translated to C++ once and compiled on your PC, and a new runtime with Vulkan graphics,
sound, saves and modern controls takes the console's place.

## What this fork adds

- **Russian or English launcher, with one switch**: the **RU | EN** button at the top right (or the **L** key) changes
  the language of the menus, all 16 settings with their descriptions, the controls and set-up pages, hints and dialogs —
  and with them the game's own text and font. The choice is kept in `settings.ini` (`[launcher] language=ru|en`) and
  passed to the game at start.
- **Both Wii discs: the European one PAL (SHLPA4) and the American one NTSC-U (USA, R5WEA4)**: the launcher and the set-up
  recognise either disc image or extracted Data Partition, check its files against its own title config
  (`tools\recomp\config\<id>`) and build the game for it. The disc used is kept in `gamedata\title.txt`; choosing the
  other disc replaces the kept files and builds the game anew.
- **Russian localization of the game** by **Metallist** (translated text, a Cyrillic font and, for the NTSC-U (USA) disc,
  the translated warning screens), shipped as a small patch without any game files: `localization\ru` for the PAL disc
  (~240 KB) and `localization\ru_ntsc` for the NTSC-U (USA) disc (~1.7 MB). The set-up applies the one of your disc to your own
  files; it can also be applied by hand with `tools\localize.ps1`. English is the original text, font and screens of
  the disc: the game splices the needed bytes into its files in memory as it reads them, so the language switches
  instantly both ways.
- **FPS counter**: the "FPS Counter" setting in the launcher, or **F10** while playing; the frame rate is drawn in the
  top-left corner of the picture.
- **The port's own text in both languages**: the F1 controls help, the in-game stick hints and the
  «Выйти на рабочий стол» / "Quit to Desktop" line in the pause menu.
- `recomplauncher.json` translated into Russian, with the language and FPS counter settings added.
- Licence: GPL-3.0 for the fork, MIT for the code taken from the original project ([LICENSE-MIT](LICENSE-MIT)).

## Screenshots

<table>
<tr>
<td><img src="screenshots/launcher_home.jpg" alt="Launcher main menu in Russian"></td>
<td><img src="screenshots/launcher_settings.jpg" alt="Launcher settings in Russian: «Задержка звука в катсценах»"></td>
</tr>
<tr>
<td><img src="screenshots/game_title.jpg" alt="Game title screen: «НАЧАТЬ ИГРУ»"></td>
<td><img src="screenshots/game_menu.jpg" alt="In-game main menu in Russian: «Играть», «Настройки», «Выйти на рабочий стол»"></td>
</tr>
<tr>
<td><img src="screenshots/launcher_home_en.jpg" alt="Launcher main menu in English (the same RU | EN toggle)"></td>
<td><img src="screenshots/launcher_settings_en.jpg" alt="Launcher settings in English: FPS counter and the other 15 settings"></td>
</tr>
</table>

**No game files are included.** You need your own Wii disc of the game: the European one PAL (SHLPA4) or the American
one NTSC-U (USA, R5WEA4).

## How to play

1. Start `ShatteredMemories.exe`, open the «Установка» (Set Up) page and select your disc image (ISO, RVZ, WBFS, CISO,
   GCZ or WIA), or the folder of its extracted Data Partition.
2. Wait a few minutes: the game is compiled once on your PC. What is missing there is downloaded into the game's folder:
   Microsoft's compiler and Windows SDK (130 MB), once you have accepted their licences, and
   [Dolphin](https://dolphin-emu.org/)'s disc tool (20 MB) to read a disc image. Nothing is installed in Windows.
3. Play.

You need Windows 10 or 11 (64-bit), a processor with AVX2, a graphics card with Vulkan 1.3 and about 8 GB of space.
Settings, saves and logs are in `userdata\` beside the program ([docs/LAUNCHER.md](docs/LAUNCHER.md)).

## Russian localization

The game's text is translated by **Metallist** (translation and font). The repository holds only the patches, not the
game's files. For the European disc (`localization\ru`): two compressed Russian string tables for `files\data.arc` and
the compressed `FontEUR` payload for `sys\main.dol`, at the same offsets and sizes as on the PAL disc. For the American
disc NTSC-U (USA) (`localization\ru_ntsc`): the same kind of patch for its files, plus 17 translated warning and safety screens
inside `files\data.arc`. The set-up applies the patch of your disc automatically after extracting it; by hand:

```
powershell -ExecutionPolicy Bypass -File tools\localize.ps1 -Dir gamedata\extracted\DATA
```

Details: [localization/ru/README.md](localization/ru/README.md), [localization/ru_ntsc/README.md](localization/ru_ntsc/README.md).

## State

This is an early version of the original recompilation: the opening, the menus and the first streets run; the whole game
has not been played through yet. See [docs/STATUS.md](docs/STATUS.md).

## Documents

The documentation comes from the original project and is in English:
[Controls](docs/CONTROLS.md) · [The menu](docs/LAUNCHER.md) · [HD textures](docs/HD_TEXTURES.md) · [Status](docs/STATUS.md) ·
[How it works](docs/DISCOVERY.md) · [Releases and the set-up](docs/PACKAGING.md)

## Licence

The fork as a whole is under the GNU General Public License v3.0 ([LICENSE](LICENSE)). The original project
(VictorMarcinschi/ShatteredMemories) and the code taken from it are MIT-licensed ([LICENSE-MIT](LICENSE-MIT)). The
game's Russian translation and font (`localization/ru`, `localization/ru_ntsc`) are the work of Metallist. The game, its name and its content
belong to their owners; this project is not affiliated with them.
Tools used: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
