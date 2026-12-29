// The game's text and font for the chosen language: see localization.h.
#include "core/localization.h"

#include <windows.h>

#include <cstdio>
#include <cstring>
#include <filesystem>

#include "core/log.h"
#include "core/settings.h"
#include "os/title.h"

namespace shsm::loc {
namespace {
namespace fs = std::filesystem;

struct Slot {
  const char* path;       // under the DATA partition, with backslashes
  uint64_t offset;        // in that file
  uint32_t size;          // the patch slot, the same for the Russian and the original bytes
  const char* ru_blob;
  const char* en_blob;
};
// The PAL disc (SHLPA4): two compressed string tables in data.arc and the compressed FontEUR payload in main.dol.
constexpr Slot kSlotsPal[] = {
    {"files\\data.arc", 1270173696ull, 110525, "data_arc_2c238264.bin", "data_arc_2c238264_orig.bin"},
    {"files\\data.arc", 1270284288ull, 110544, "data_arc_2c238276.bin", "data_arc_2c238276_orig.bin"},
    {"sys\\main.dol", 4178008ull, 15364, "main_dol_font.bin", "main_dol_font_orig.bin"},
};
// The NTSC-U (USA) disc (R5WEA4), Metallist's dub of it: the two string tables, 17 compressed pictures of the warning and
// safety screens, and the font payload. A slot is the whole compressed stream of the clean disc; the Russian
// stream inside it is shorter and padded, so both languages fit the same bytes (localization\ru_ntsc\patch.json).
constexpr Slot kSlotsNtsc[] = {
    {"files\\data.arc", 1268871168ull, 110339, "data_arc_4ba17000.bin", "data_arc_4ba17000_orig.bin"},
    {"files\\data.arc", 1269094400ull, 111666, "data_arc_4ba4d800.bin", "data_arc_4ba4d800_orig.bin"},
    {"files\\data.arc", 1305206784ull, 7178, "data_arc_4dcbe000.bin", "data_arc_4dcbe000_orig.bin"},
    {"files\\data.arc", 1305391104ull, 16002, "data_arc_4dceb000.bin", "data_arc_4dceb000_orig.bin"},
    {"files\\data.arc", 1305423872ull, 17451, "data_arc_4dcf3000.bin", "data_arc_4dcf3000_orig.bin"},
    {"files\\data.arc", 1305458688ull, 25068, "data_arc_4dcfb800.bin", "data_arc_4dcfb800_orig.bin"},
    {"files\\data.arc", 1305569280ull, 16149, "data_arc_4dd16800.bin", "data_arc_4dd16800_orig.bin"},
    {"files\\data.arc", 1305657344ull, 30731, "data_arc_4dd2c000.bin", "data_arc_4dd2c000_orig.bin"},
    {"files\\data.arc", 1308241920ull, 43125, "data_arc_4dfa3000.bin", "data_arc_4dfa3000_orig.bin"},
    {"files\\data.arc", 1308286976ull, 44327, "data_arc_4dfae000.bin", "data_arc_4dfae000_orig.bin"},
    {"files\\data.arc", 1308377088ull, 8025, "data_arc_4dfc4000.bin", "data_arc_4dfc4000_orig.bin"},
    {"files\\data.arc", 1308655616ull, 45064, "data_arc_4e008000.bin", "data_arc_4e008000_orig.bin"},
    {"files\\data.arc", 1308702720ull, 47202, "data_arc_4e013800.bin", "data_arc_4e013800_orig.bin"},
    {"files\\data.arc", 1309063168ull, 7280, "data_arc_4e06b800.bin", "data_arc_4e06b800_orig.bin"},
    {"files\\data.arc", 1309425664ull, 66224, "data_arc_4e0c4000.bin", "data_arc_4e0c4000_orig.bin"},
    {"files\\data.arc", 1309493248ull, 51619, "data_arc_4e0d4800.bin", "data_arc_4e0d4800_orig.bin"},
    {"files\\data.arc", 1309970432ull, 74650, "data_arc_4e149000.bin", "data_arc_4e149000_orig.bin"},
    {"files\\data.arc", 1310046208ull, 57160, "data_arc_4e15b800.bin", "data_arc_4e15b800_orig.bin"},
    {"files\\data.arc", 1310160896ull, 8901, "data_arc_4e177800.bin", "data_arc_4e177800_orig.bin"},
    {"sys\\main.dol", 4169592ull, 15365, "main_dol_font.bin", "main_dol_font_orig.bin"},
};

// The patch folder of the disc the runtime was built for (localization\<name>), and its slots; null: no patch yet.
const char* patch_dir() {
  if (std::strcmp(title::kGameId, "SHLPA4") == 0) return "ru";
  if (std::strcmp(title::kGameId, "R5WEA4") == 0) return "ru_ntsc";
  return nullptr;
}
const Slot* slots(size_t* n) {
  if (std::strcmp(title::kGameId, "SHLPA4") == 0) { *n = sizeof(kSlotsPal) / sizeof(kSlotsPal[0]); return kSlotsPal; }
  if (std::strcmp(title::kGameId, "R5WEA4") == 0) { *n = sizeof(kSlotsNtsc) / sizeof(kSlotsNtsc[0]); return kSlotsNtsc; }
  *n = 0;
  return nullptr;
}

// localization\<dir> next to the project root: the exe lives in <root>\build\release (or in <root>).
fs::path find_dir(const char* sub) {
  wchar_t b[32768];
  const DWORD n = GetModuleFileNameW(nullptr, b, 32768);
  if (n && n < 32768) {
    for (fs::path d = fs::path(std::wstring(b, n)).parent_path();; d = d.parent_path()) {
      std::error_code ec;
      if (fs::exists(d / L"localization" / sub / L"patch.json", ec)) return d / L"localization" / sub;
      if (d == d.parent_path()) break;
    }
  }
  std::error_code ec;
  fs::path cwd = fs::current_path(ec);
  if (!ec && fs::exists(cwd / L"localization" / sub / L"patch.json", ec)) return cwd / L"localization" / sub;
  return {};
}

bool read_blob(const fs::path& p, uint32_t size, std::vector<uint8_t>* out) {
  FILE* f = _wfopen(p.c_str(), L"rb");
  if (!f) return false;
  out->resize(size);
  const size_t got = std::fread(out->data(), 1, size, f);
  std::fclose(f);
  return got == size;
}

const std::vector<FilePatch>& all() {
  static const std::vector<FilePatch> v = []() -> std::vector<FilePatch> {
    std::vector<FilePatch> r;
    const char* sub = patch_dir();
    size_t count = 0;
    const Slot* table = sub ? slots(&count) : nullptr;
    if (!sub || !table) {
      log_write(LogLevel::Warn, "localization: no Russian patch for %s: the game's files are used as they are", title::kGameId);
      return r;
    }
    const fs::path dir = find_dir(sub);
    if (dir.empty()) {
      log_write(LogLevel::Warn, "localization: localization/%s not found: the game's files are used as they are", sub);
      return r;
    }
    const bool en = settings::english();
    for (size_t i = 0; i < count; ++i) {
      const Slot& s = table[i];
      std::vector<uint8_t> b;
      const char* name = en ? s.en_blob : s.ru_blob;
      if (!read_blob(dir / name, s.size, &b)) {
        log_write(LogLevel::Warn, "localization: %s is missing or short: the game's files are used as they are", name);
        return std::vector<FilePatch>{};
      }
      r.push_back({s.path, s.offset, s.size, std::move(b)});
    }
    log_write(LogLevel::Info, "localization: %s text, font and pictures (%s)", en ? "original" : "Russian", dir.string().c_str());
    return r;
  }();
  return v;
}
}  // namespace

const std::vector<FilePatch>& patches() { return all(); }

void apply_dol(std::vector<uint8_t>& dol) {
  for (const FilePatch& p : all()) {
    if (p.path != "sys\\main.dol") continue;
    if (p.offset + p.size > dol.size()) continue;
    std::memcpy(dol.data() + p.offset, p.bytes.data(), p.size);
  }
}

}  // namespace shsm::loc
