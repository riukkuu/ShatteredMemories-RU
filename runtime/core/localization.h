// The game's text, font and pictures for the language chosen in the launcher (settings::english).
// The Russian patch (localization/ru for the PAL disc SHLPA4, localization/ru_ntsc for the NTSC-U (USA) disc R5WEA4:
// Metallist's translation, font and translated warning screens) and the original disc's bytes have the same
// sizes, so they can be swapped in memory: nothing in gamedata is changed.
//   data.arc  compressed string tables (and, on R5WEA4, compressed pictures)  (read through ios/disc.cpp)
//   main.dol  compressed FontEUR payload                                     (read into guest memory by load_dol)
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace shsm::loc {

// A slot of a disc file (path relative to the DATA partition, "files/data.arc" or "sys/main.dol")
// and the bytes to put there for the current language.
struct FilePatch {
  std::string path;
  uint64_t offset = 0;
  uint32_t size = 0;
  std::vector<uint8_t> bytes;
};
const std::vector<FilePatch>& patches();  // empty when localization/ru is not found

// Replaces the localization slots of a loaded main.dol image with the bytes for the current language.
void apply_dol(std::vector<uint8_t>& dol);

}  // namespace shsm::loc
