// The game's text and font for the language chosen in the launcher (settings::english).
// The Russian patch (localization/ru: Metallist's translation and font) and the original PAL bytes
// have the same sizes, so they can be swapped in memory: nothing in gamedata is changed.
//   data.arc  two compressed string tables  (read through ios/disc.cpp)
//   main.dol  compressed FontEUR payload    (read into guest memory by load_dol)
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
