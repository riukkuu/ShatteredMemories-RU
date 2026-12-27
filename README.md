# Silent Hill: Shattered Memories — Russian fork for Windows

[Русская версия](README.ru.md)

**A Russian fork** of the static recompilation of Silent Hill: Shattered Memories (Wii, PAL) for Windows. It is based on
[VictorMarcinschi/ShatteredMemories](https://github.com/VictorMarcinschi/ShatteredMemories) (MIT); this fork as a whole
is distributed under GPL-3.0. The original project, with its full description, screenshots and documentation, lives
there — everything that is not listed below is its work, unchanged.

Silent Hill: Shattered Memories is a psychological horror game: Harry Mason searches a frozen town for his missing
daughter, with a flashlight, a phone and no weapons. The recompilation turns the Wii release into a native Windows
program: the game's own code is translated to C++ once and compiled on your PC, and a new runtime with Vulkan graphics,
sound, saves and modern controls takes the console's place.

## What this fork adds

- **Russian launcher**: the menu, all 15 settings with their descriptions, the controls and set-up pages, hints and
  dialogs are translated into Russian.
- **Russian localization of the game** by **Metallist** (translated text and a Cyrillic font), shipped as a small patch
  `localization\ru` (~240 KB, strings and font only, no game files). The set-up applies it to your own PAL files; it can
  also be applied by hand with `tools\localize.ps1`.
- **Russian in-game text added by the port**: the F1 controls help, the hints that name the stick, and the
  «Выйти на рабочий стол» (Quit to Desktop) line in the pause menu.
- `recomplauncher.json` translated into Russian.
- Licence: GPL-3.0 for the fork, MIT for the code taken from the original project ([LICENSE-MIT](LICENSE-MIT)).

## Screenshots

<table>
<tr>
<td><img src="screenshots/launcher_home.jpg" alt="Лаунчер: главное меню на русском"></td>
<td><img src="screenshots/game_title.jpg" alt="Титульный экран игры: «НАЧАТЬ ИГРУ»"></td>
</tr>
<tr>
<td><img src="screenshots/launcher_settings.jpg" alt="Настройки лаунчера на русском: «Задержка звука в катсценах»"></td>
<td><img src="screenshots/launcher_controls.jpg" alt="Экран управления на русском"></td>
</tr>
</table>

**No game files are included.** You need your own PAL disc (SHLPA4).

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

The game's text is translated by **Metallist** (translation and font; used and distributed with his permission). The
repository holds only the patch, not the game's files: two compressed Russian string tables for `files\data.arc` and
the compressed `FontEUR` payload for `sys\main.dol`, at the same offsets and sizes as on the PAL disc. The set-up applies
it automatically after extracting your disc; by hand:

```
powershell -ExecutionPolicy Bypass -File tools\localize.ps1 -Dir gamedata\extracted\DATA
```

Details: [localization/ru/README.md](localization/ru/README.md). The right to the translation and font stays with their
author: they are not relicensed under GPL-3.0 and are included with his permission.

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
game's Russian translation and font (`localization/ru`) are the work of Metallist, used and distributed with his
permission. The game, its name and its content belong to their owners; this project is not affiliated with them.
Tools used: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
