# The recompiler

`tools/recomp` reads `main.dol` and writes one C++ function per game function, plus a table for calls through
pointers. No interpreter and no code made at run time: code that was missed stops the game with a message.

- `src/ppc_decode.cpp` decoder, `src/analysis.cpp` finds functions and switch tables, `src/codegen.cpp` writes C++.
- `config/<id>/`: one folder per disc: `SHLPA4` (PAL) and `R5WEA4` (NTSC-U, USA). The generated code of each goes to
  its own folder (`generated\` for `SHLPA4`, `generated_ntsc\` for `R5WEA4`; `tools\build.ps1 -Title <id>`).
  - `analysis.txt`: hand-made corrections (data inside code, function starts).
  - `hle.txt`: functions replaced by the runtime (thread switch, debug output, DSP start).
  - `symbols.txt`: addresses of the library functions and game globals the runtime needs (including the fields the
    runtime reads inside them, such as `UiPageOffset` and `UiPhoneOffset`), and `HintTableSlot`.
  - `title.txt`: the disc's constants that are not addresses (title id, IOS, Wii Remote decryption values, DSP image
    hash); they become `shsm::title::*` in `generated*/title_values.h`.
  - `materials.txt`, `extract_sha1.txt`, `texture_hashes.txt` (the last two: file hashes of the disc and of its
    textures, hashes only).

These files hold addresses, names and hashes, never game code. Generated code uses the addresses the program is
loaded at. It checks for interrupts at the end of every loop pass.

`tools\run_ppc_tests.ps1` compares the C++ of the instructions with a model: 76,631 cases, none differ.
