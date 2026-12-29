// Per-title constants of the disc the runtime boots (PAL SHLPA4 or NTSC-U R5WEA4): facts from the disc's
// partition table, the DATA partition's TMD and the game's code (docs/DISCOVERY.md). The values are
// generated into generated/title_values.h from tools/recomp/config/<title>/title.txt by shsm_recomp
// (shsm::title::<name>); the addresses the runtime needs are in title_symbols.h. Only the window title is
// the same for every disc.
#pragma once
#include <cstdint>

#include "title_values.h"

namespace shsm::title {
constexpr const char* kWindowTitle = "Silent Hill: Shattered Memories";
}  // namespace shsm::title
