// On-screen notices: see notice.h.
#include "core/notice.h"

#include <windows.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <mutex>

#include "core/log.h"
#include "core/png.h"

namespace shsm {
namespace {
std::mutex g_mu;
std::string g_text;
std::chrono::steady_clock::time_point g_until{};
NoticeMask g_mask;      // the last notice mask built (one notice at a time)
NoticeMask g_fps_mask;  // the FPS counter's last mask

// The FPS counter's state (guarded by g_fps_mu): when the last frames were shown.
std::mutex g_fps_mu;
std::vector<std::chrono::steady_clock::time_point> g_frames;
std::chrono::steady_clock::time_point g_fps_built{};
std::string g_fps_text;
// Whether the counter is on: read from SHSM_SHOW_FPS once, then kept here, so that the present thread never
// calls getenv while the window thread changes the variable (F10).
std::atomic<bool> g_fps_on{false};
std::atomic<bool> g_fps_known{false};

std::wstring widen(const std::string& s) {
  std::wstring w(s.size(), L'\0');
  const int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), int(s.size()), w.data(), int(w.size()));
  w.resize(n > 0 ? size_t(n) : 0);
  return w;
}

void build(NoticeMask& m, const std::string& text, int pic_h, int th) {
  m = {};
  m.text = text;
  m.pic_h = pic_h;
  const int r = std::max(1, int(std::lround(th / 20.0)));  // outline radius
  const std::wstring wt = widen(text);
  HDC dc = CreateCompatibleDC(nullptr);
  HFONT font = CreateFontW(-th, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
                           CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH | FF_SWISS, L"Segoe UI Semibold");
  HGDIOBJ old_font = SelectObject(dc, font);
  SIZE sz{};
  GetTextExtentPoint32W(dc, wt.c_str(), int(wt.size()), &sz);
  const int tw = std::max<int>(1, sz.cx), tl = std::max<int>(1, sz.cy);
  m.w = tw + 2 * r + 2;
  m.h = tl + 2 * r + 2;
  BITMAPINFO bi{};
  bi.bmiHeader.biSize = sizeof bi.bmiHeader;
  bi.bmiHeader.biWidth = m.w;
  bi.bmiHeader.biHeight = -m.h;  // top-down
  bi.bmiHeader.biPlanes = 1;
  bi.bmiHeader.biBitCount = 32;
  bi.bmiHeader.biCompression = BI_RGB;
  void* bits = nullptr;
  HBITMAP bmp = CreateDIBSection(dc, &bi, DIB_RGB_COLORS, &bits, nullptr, 0);
  if (!bmp || !bits) {
    SelectObject(dc, old_font);
    DeleteObject(font);
    DeleteDC(dc);
    m.w = m.h = 0;
    return;
  }
  HGDIOBJ old_bmp = SelectObject(dc, bmp);
  std::memset(bits, 0, size_t(m.w) * m.h * 4);
  SetBkMode(dc, TRANSPARENT);
  SetTextColor(dc, RGB(255, 255, 255));
  TextOutW(dc, r + 1, r + 1, wt.c_str(), int(wt.size()));
  GdiFlush();
  const uint32_t* px = static_cast<const uint32_t*>(bits);
  std::vector<uint8_t> on(size_t(m.w) * m.h);
  for (size_t i = 0; i < on.size(); ++i) on[i] = ((px[i] >> 8) & 0xFF) >= 110;  // green channel, threshold
  m.px.assign(on.size(), 0);
  for (int y = 0; y < m.h; ++y)
    for (int x = 0; x < m.w; ++x) {
      const size_t i = size_t(y) * m.w + x;
      if (on[i]) {
        m.px[i] = 2;
        continue;
      }
      bool edge = false;  // within the outline radius of a text pixel
      for (int dy = -r; dy <= r && !edge; ++dy)
        for (int dx = -r; dx <= r && !edge; ++dx) {
          const int xx = x + dx, yy = y + dy;
          if (dx * dx + dy * dy <= r * r + r && xx >= 0 && yy >= 0 && xx < m.w && yy < m.h && on[size_t(yy) * m.w + xx])
            edge = true;
        }
      if (edge) m.px[i] = 1;
    }
  SelectObject(dc, old_bmp);
  DeleteObject(bmp);
  SelectObject(dc, old_font);
  DeleteObject(font);
  DeleteDC(dc);
}
}  // namespace

int notice_text_px(int pic_h) { return std::max(14, int(std::lround(pic_h * 0.03))); }
int notice_margin_px(int pic_h) { return std::max(8, int(std::lround(pic_h * 0.035))); }
// The FPS counter: 1.6 % of the picture's height (17 px at 1080 lines, 35 px at 2160), so it stays out of the way.
int fps_text_px(int pic_h) { return std::max(12, int(std::lround(pic_h * 0.016))); }
int fps_margin_px(int pic_h) { return std::max(6, int(std::lround(pic_h * 0.018))); }

void notice_show(const std::string& text, double seconds) {
  std::lock_guard<std::mutex> lk(g_mu);
  g_text = text;
  g_until = std::chrono::steady_clock::now() + std::chrono::milliseconds(int64_t(seconds * 1000));
}

std::string notice_text() {
  std::lock_guard<std::mutex> lk(g_mu);
  if (g_text.empty() || std::chrono::steady_clock::now() >= g_until) return {};
  return g_text;
}

const NoticeMask& notice_mask(const std::string& text, int pic_h) {
  // Called from one presenter thread at a time.
  if (g_mask.text != text || g_mask.pic_h != pic_h) build(g_mask, text, pic_h, notice_text_px(pic_h));
  return g_mask;
}

bool fps_on() {
  if (!g_fps_known.load(std::memory_order_acquire)) {
    const char* e = std::getenv("SHSM_SHOW_FPS");
    g_fps_on.store(e && *e == '1', std::memory_order_relaxed);
    g_fps_known.store(true, std::memory_order_release);
  }
  return g_fps_on.load(std::memory_order_relaxed);
}

void fps_toggle() {
  const bool on = !fps_on();
  g_fps_on.store(on, std::memory_order_relaxed);
  g_fps_known.store(true, std::memory_order_release);
  _putenv_s("SHSM_SHOW_FPS", on ? "1" : "0");  // kept in step for anything that reads the variable
  {
    std::lock_guard<std::mutex> lk(g_fps_mu);
    g_frames.clear();
    g_fps_text.clear();
    g_fps_built = {};
  }
  log_write(LogLevel::Info, "fps counter: %s (F10)", on ? "on" : "off");
}

void fps_frame() {
  if (!fps_on()) return;
  const auto now = std::chrono::steady_clock::now();
  std::lock_guard<std::mutex> lk(g_fps_mu);
  g_frames.push_back(now);
  // Keep the last second only: the counter averages over the frames shown in that time.
  while (!g_frames.empty() && std::chrono::duration_cast<std::chrono::milliseconds>(now - g_frames.front()).count() > 1000)
    g_frames.erase(g_frames.begin());
  // Rebuild the text about 4 times a second (a new mask costs a GDI rasterization).
  if (!g_fps_built.time_since_epoch().count() ||
      std::chrono::duration_cast<std::chrono::milliseconds>(now - g_fps_built).count() >= 250) {
    const double span = g_frames.size() > 1 ? std::chrono::duration<double>(now - g_frames.front()).count() : 0.0;
    const int fps = span > 0.05 ? int(std::lround(double(g_frames.size() - 1) / span)) : 0;
    if (fps > 0) g_fps_text = std::to_string(fps) + " FPS";
    g_fps_built = now;
  }
}

std::string fps_text() {
  if (!fps_on()) return {};
  std::lock_guard<std::mutex> lk(g_fps_mu);
  // No new frame for a while (paused, loading, window hidden): no stale number.
  if (g_frames.empty() || std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - g_frames.back()).count() > 1000)
    return {};
  return g_fps_text;
}

const NoticeMask& fps_mask(const std::string& text, int pic_h) {
  if (g_fps_mask.text != text || g_fps_mask.pic_h != pic_h) build(g_fps_mask, text, pic_h, fps_text_px(pic_h));
  return g_fps_mask;
}

int selftest_notice(const std::string& dir) {
  std::filesystem::create_directories(dir);
  int fails = 0;
  for (int ph : {1080, 2160}) {
    const int pw = ph * 16 / 9;
    std::vector<uint32_t> img(size_t(pw) * ph);
    for (int y = 0; y < ph; ++y)  // a test picture: dark left, bright right, so both edges show
      for (int x = 0; x < pw; ++x) {
        const uint32_t v = uint32_t(255.0 * x / pw);
        img[size_t(y) * pw + x] = 0xFF000000u | v << 16 | (v / 2 + 40) << 8 | (255 - v);
      }
    const NoticeMask& m = notice_mask("Saved", ph);
    if (m.w <= 0 || m.h <= 0) {
      log_write(LogLevel::Error, "notice: no mask at %d lines", ph);
      ++fails;
      continue;
    }
    const int mg = notice_margin_px(ph), x0 = pw - mg - m.w, y0 = ph - mg - m.h;
    size_t text = 0, outline = 0;
    for (int y = 0; y < m.h; ++y)
      for (int x = 0; x < m.w; ++x) {
        const uint8_t v = m.px[size_t(y) * m.w + x];
        if (!v) continue;
        (v == 2 ? text : outline)++;
        img[size_t(y0 + y) * pw + x0 + x] = v == 2 ? 0xFFEBEBEBu : 0xFF0A0A0Au;
      }
    const std::string path = dir + "/notice_" + std::to_string(ph) + ".png";
    write_png_rgba(path.c_str(), uint32_t(pw), uint32_t(ph), img.data());
    log_write(LogLevel::Info, "notice: %d lines: mask %d x %d (%zu text, %zu outline pixels) at (%d, %d) -> %s", ph, m.w, m.h,
              text, outline, x0, y0, path.c_str());
    if (text == 0 || outline == 0) ++fails;
    // The FPS counter in the top-left corner, as the presenters draw it.
    const NoticeMask& fm = fps_mask("60 FPS", ph);
    if (fm.w <= 0 || fm.h <= 0) {
      log_write(LogLevel::Error, "fps counter: no mask at %d lines", ph);
      ++fails;
      continue;
    }
    size_t ftext = 0, foutline = 0;
    const int fmg = fps_margin_px(ph);
    for (int y = 0; y < fm.h; ++y)
      for (int x = 0; x < fm.w; ++x) {
        const uint8_t v = fm.px[size_t(y) * fm.w + x];
        if (!v) continue;
        (v == 2 ? ftext : foutline)++;
        img[size_t(fmg + y) * pw + fmg + x] = v == 2 ? 0xFFEBEBEBu : 0xFF0A0A0Au;
      }
    const std::string fpath = dir + "/fps_" + std::to_string(ph) + ".png";
    write_png_rgba(fpath.c_str(), uint32_t(pw), uint32_t(ph), img.data());
    log_write(LogLevel::Info, "fps counter: %d lines: mask %d x %d (%zu text, %zu outline pixels) at (%d, %d) -> %s", ph, fm.w,
              fm.h, ftext, foutline, fmg, fmg, fpath.c_str());
    if (ftext == 0 || foutline == 0) ++fails;
  }
  log_write(fails ? LogLevel::Error : LogLevel::Info, "notice self-test: %s", fails ? "FAIL" : "PASS");
  return fails ? 1 : 0;
}

}  // namespace shsm
