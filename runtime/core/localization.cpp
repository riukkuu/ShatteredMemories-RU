// The game's text and font for the chosen language: see localization.h.
#include "core/localization.h"

#include <windows.h>

#include <cstdio>
#include <cstring>
#include <filesystem>

#include "core/log.h"
#include "core/settings.h"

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
constexpr Slot kSlots[] = {
    {"files\\data.arc", 1270173696ull, 110525, "data_arc_2c238264.bin", "data_arc_2c238264_orig.bin"},
    {"files\\data.arc", 1270284288ull, 110544, "data_arc_2c238276.bin", "data_arc_2c238276_orig.bin"},
    {"sys\\main.dol", 4178008ull, 15364, "main_dol_font.bin", "main_dol_font_orig.bin"},
};

// localization\ru next to the project root: the exe lives in <root>\build\release (or in <root>).
fs::path find_dir() {
  wchar_t b[32768];
  const DWORD n = GetModuleFileNameW(nullptr, b, 32768);
  if (n && n < 32768) {
    for (fs::path d = fs::path(std::wstring(b, n)).parent_path();; d = d.parent_path()) {
      std::error_code ec;
      if (fs::exists(d / L"localization" / L"ru" / L"patch.json", ec)) return d / L"localization" / L"ru";
      if (d == d.parent_path()) break;
    }
  }
  std::error_code ec;
  fs::path cwd = fs::current_path(ec);
  if (!ec && fs::exists(cwd / L"localization" / L"ru" / L"patch.json", ec)) return cwd / L"localization" / L"ru";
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
    const fs::path dir = find_dir();
    if (dir.empty()) {
      log_write(LogLevel::Warn, "localization: localization/ru not found: the game's files are used as they are");
      return r;
    }
    const bool en = settings::english();
    for (const Slot& s : kSlots) {
      std::vector<uint8_t> b;
      const char* name = en ? s.en_blob : s.ru_blob;
      if (!read_blob(dir / name, s.size, &b)) {
        log_write(LogLevel::Warn, "localization: %s is missing or short: the game's files are used as they are", name);
        return std::vector<FilePatch>{};
      }
      r.push_back({s.path, s.offset, s.size, std::move(b)});
    }
    log_write(LogLevel::Info, "localization: %s text and font (%s)", en ? "original" : "Russian", dir.string().c_str());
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
