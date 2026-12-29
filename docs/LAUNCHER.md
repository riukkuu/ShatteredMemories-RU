# ShatteredMemories.exe

The one program a player starts. Its menus are drawn with Vulkan (`frontend/vk_ui.cpp`); the look is made of shaders
and Windows' own Bahnschrift font, with nothing from the game.

| Page | What it does |
|---|---|
| Play | starts the game and hides until it ends (Quit to Desktop in the game's main menu ends both); says why when it stopped with an error |
| Set Up | shown in place of Play until the game is built: choose the disc image or the extracted disc and, if you have one, an HD texture pack; see the progress, and if it stops, the script's last lines (the log path and the reason the compiler gave) |
| Settings | every setting with its explanation, saved at once |
| Controls | every action with its keys and controller buttons; select one and press the new input |

Mouse, keyboard, Xbox and PlayStation controllers all work in the menus. F11 switches fullscreen.

The **RU | EN** button at the top right (or the **L** key) switches the language of everything at once: the menus and
hints here, the set-up's lines and the game's text, font and pictures (the Russian localization or the original English
files of the disc). The choice is kept in `settings.ini` (`[launcher] language=ru|en`) and passed to the game at start,
so the game, its F1 page and its hints come up in the same language. Nothing is rewritten on disk for the switch: the
localization patch (`localization\ru` for the PAL disc, `localization\ru_ntsc` for the NTSC-U (USA) disc) and the original disc
bytes it replaces (`*_orig.bin`) are spliced into the files as the game reads them.

## Command line

| | |
|---|---|
| (nothing) | the menu |
| `--play [game options]` | straight into the game; the exit code is the game's |
| `--prepare --game=<folder or image> [--textures=<pack>]` | the set-up without a window, progress on standard output; `--accept-msvc-license --accept-sdk-license` let it download the compiler, `--fetch-dolphin-tool` the tool that reads a disc image ([PACKAGING.md](PACKAGING.md)) |
| `--user <folder>` | another place for settings, saves and logs |
| `--lang ru\|en` | the language for this run (menus, set-up lines and the game) |
| `--preview <folder> [--size WxH] [--lang ru\|en]` | every page as a PNG, without a window |

With `RECOMPLAUNCHER=1` in the environment the menu is skipped, as RecompLauncher has its own settings and Play button.
Exit codes: 0 closed normally, 3 the game stopped with an error, 20 not set up yet, 21 Windows could not start the game.

## Files

Everything is under `userdata\` beside the program, or `%RECOMPLAUNCHER_DATA%\user` under RecompLauncher:

| | |
|---|---|
| `settings.ini` | `[video]`, `[sound]`, `[controls]`, `[keys]`, `[pad]`, `[launcher]` (language, fullscreen); the table is in `runtime/core/settings.cpp` |
| `nand\` | the game's saves |
| `logs\game.log` | the last five runs |
| `cache\shaders.bin` | which shader variants this PC has needed, compiled again at the next start |
