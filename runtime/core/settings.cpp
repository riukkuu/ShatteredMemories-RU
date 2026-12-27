// The settings table and settings.ini (settings.h).
#include "core/settings.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>

namespace fs = std::filesystem;

namespace shsm::settings {

const std::vector<Setting>& table() {
  static const std::vector<Choice> kOnOff = {{"1", "Вкл.", "1"}, {"0", "Выкл.", "0"}};
  static const std::vector<Setting> t = {
      {"video", "resolution", "SHSM_RES_SCALE", "Разрешение",
       "В каком разрешении рисуется игра. На Wii было 640×480; «Как экран» подстраивается под монитор, вплоть до 4K.", "auto",
       {{"auto", "Как экран", "auto"}, {"native", "Wii (480 строк)", "1"}, {"720p", "720p", "720p"}, {"1080p", "1080p", "1080p"},
        {"1440p", "1440p", "1440p"}, {"4k", "4K", "4k"}}},
      {"video", "fps", "SHSM_FPS", "Частота кадров",
       "Игра отсчитывает время сама, поэтому частота выше 60 делает картинку плавнее, но не быстрее.", "60",
       {{"60", "60", "60"}, {"75", "75", "75"}, {"90", "90", "90"}, {"120", "120", "120"}, {"144", "144", "144"}, {"165", "165", "165"},
        {"240", "240", "240"}}},
      {"video", "fullscreen", "SHSM_FULLSCREEN", "Полный экран", "Игра занимает весь экран без рамки. F11 или Alt+Enter переключают во время игры.",
       "1", kOnOff},
      {"video", "smaa", "SHSM_SMAA", "Сглаживание краёв", "Убирает «ступеньки» на краях предметов (SMAA). F3 переключает во время игры.", "0", kOnOff},
      {"video", "aniso", "SHSM_ANISO", "Фильтрация текстур",
       "Сохраняет чёткость полов и стен, когда смотришь вдоль них. «Оригинал» — как на Wii.", "0",
       {{"0", "Оригинал", "0"}, {"4", "4x", "4"}, {"8", "8x", "8"}, {"16", "16x", "16"}}},
      {"video", "hd_textures", "SHSM_HD_TEXTURES", "HD-текстуры",
       "Берёт текстуры из вашего HD-пака. Если пака нет, ничего не меняется.", "1", kOnOff},
      {"video", "sharpen", "SHSM_SHARPEN", "Чёткое масштабирование",
       "Более резкая фильтрация, когда картинка растягивается на весь экран. F4 переключает во время игры.", "0",
       {{"0", "Выкл.", "0"}, {"1", "Вкл.", "30"}}},
      {"sound", "mute", "SHSM_MUTE", "Звук", "«Выкл.» полностью отключает звук и освобождает звуковое устройство.", "0", {{"0", "Вкл.", ""}, {"1", "Выкл.", "1"}}},
      {"sound", "delay", "SHSM_SOUND_DELAY", "Задержка звука в катсценах",
       "В катсценах картинка ждёт звук на задержку, которую измерила Windows. Увеличьте, если губы двигаются слишком рано, уменьшите, если слишком поздно.", "0",
       {{"-200", "на 200 мс меньше", "-200"}, {"-150", "на 150 мс меньше", "-150"}, {"-100", "на 100 мс меньше", "-100"},
        {"-50", "на 50 мс меньше", "-50"}, {"0", "Как измерено", "0"}, {"50", "на 50 мс больше", "50"},
        {"100", "на 100 мс больше", "100"}, {"150", "на 150 мс больше", "150"}, {"200", "на 200 мс больше", "200"},
        {"300", "на 300 мс больше", "300"}, {"500", "на 500 мс больше", "500"}}},
      {"controls", "prompts", "SHSM_PROMPTS", "Кнопки на подсказках",
       "В подсказках игры рисуются ваши клавиши и кнопки геймпада — или кнопки Wii Remote, как на диске.", "1",
       {{"1", "Моё управление", "1"}, {"0", "Wii Remote", "0"}}},
      {"controls", "prompts_device", "SHSM_PROMPTS_DEVICE", "Значки кнопок", "Какие значки показывать в подсказках. «Авто» выбирает по последнему использованному устройству.", "auto",
       {{"auto", "Авто", ""}, {"keyboard", "Клавиатура и мышь", "keyboard"}, {"xbox", "Xbox", "xbox"},
        {"playstation", "PlayStation", "playstation"}}},
      {"controls", "mouse_sensitivity", "SHSM_MOUSE_SENS", "Чувствительность мыши", "Насколько быстро курсор и фонарик следуют за мышью.",
       "1.00", {}, 0.25f, 4.0f, 0.05f},
      {"controls", "stick_sensitivity", "SHSM_STICK_SENS", "Чувствительность стика", "Насколько быстро курсор и фонарик следуют за правым стиком.",
       "1.00", {}, 0.25f, 4.0f, 0.05f},
      {"controls", "invert_y", "SHSM_INVERT_Y", "Инвертировать вверх/вниз", "Движение вверх опускает взгляд вниз.", "0", {{"0", "Выкл.", "0"}, {"1", "Вкл.", "1"}}},
      {"controls", "rumble", "SHSM_RUMBLE", "Вибрация", "Вибрация геймпадов Xbox и PlayStation.", "1", kOnOff},
  };
  return t;
}

const Setting* find(const std::string& section, const std::string& key) {
  for (const Setting& s : table())
    if (section == s.section && key == s.key) return &s;
  return nullptr;
}

static fs::path u8path(const std::string& s) { return fs::path(std::u8string(s.begin(), s.end())); }

bool load(const std::string& path, Values* out) {
  out->clear();
  std::ifstream f(u8path(path), std::ios::binary);
  if (!f) return false;
  std::string line, section;
  bool first = true;
  while (std::getline(f, line)) {
    if (first && line.rfind("\xEF\xBB\xBF", 0) == 0) line.erase(0, 3);  // a BOM from Notepad
    first = false;
    const auto trim = [](std::string s) {
      const size_t a = s.find_first_not_of(" \t\r"), b = s.find_last_not_of(" \t\r");
      return a == std::string::npos ? std::string() : s.substr(a, b - a + 1);
    };
    line = trim(line);
    if (line.empty() || line[0] == ';' || line[0] == '#') continue;
    if (line[0] == '[') {
      section = trim(line.substr(1, line.find(']') - 1));
      continue;
    }
    const size_t eq = line.find('=');
    if (eq != std::string::npos) (*out)[section][trim(line.substr(0, eq))] = trim(line.substr(eq + 1));
  }
  return true;
}

bool save(const std::string& path, const Values& v, std::string* err) {
  std::error_code ec;
  const fs::path p = u8path(path), tmp = u8path(path + ".tmp");
  fs::create_directories(p.parent_path(), ec);
  {
    std::ofstream f(tmp, std::ios::binary | std::ios::trunc);
    f << "; Настройки Silent Hill: Shattered Memories. Этот файл пишет лаунчер; его можно править вручную.\r\n";
    for (const auto& [sec, kv] : v) {
      f << "\r\n[" << sec << "]\r\n";
      for (const auto& [k, x] : kv) f << k << "=" << x << "\r\n";
    }
    f.flush();
    if (!f) {
      if (err) *err = "cannot write " + path;
      return false;
    }
  }
  fs::rename(tmp, p, ec);
  if (ec && err) *err = "cannot write " + path + ": " + ec.message();
  return !ec;
}

std::vector<std::pair<std::string, std::string>> to_env(const Values& v, std::vector<std::string>* notes) {
  std::vector<std::pair<std::string, std::string>> env;
  auto value = [&](const char* sec, const std::string& key, const std::string& def) {
    auto s = v.find(sec);
    if (s == v.end()) return def;
    auto k = s->second.find(key);
    return k == s->second.end() ? def : k->second;
  };
  for (const Setting& s : table()) {
    const std::string x = value(s.section, s.key, s.def);
    if (s.choices.empty()) {
      char* end = nullptr;
      float f = std::strtof(x.c_str(), &end);
      if (end == x.c_str() || !(f >= s.min && f <= s.max)) {
        if (notes) notes->push_back(std::string(s.key) + "=" + x + " is not a number from " + std::to_string(s.min) + " to " + std::to_string(s.max));
        f = std::strtof(s.def, nullptr);
      }
      char b[32];
      std::snprintf(b, sizeof b, "%.2f", f);
      env.emplace_back(s.env, b);
      continue;
    }
    const auto pick = [&](const std::string& want) {
      return std::find_if(s.choices.begin(), s.choices.end(), [&](const Choice& c) { return want == c.value; });
    };
    auto c = pick(x);
    if (c == s.choices.end()) {
      if (notes) notes->push_back(std::string(s.key) + "=" + x + " is not a choice");
      c = pick(s.def);
    }
    if (*c->env) env.emplace_back(s.env, c->env);
  }
  for (const auto& [sec, var] : {std::pair{"keys", "SHSM_KEYS"}, std::pair{"pad", "SHSM_PAD"}}) {
    std::string b;
    if (auto s = v.find(sec); s != v.end())
      for (const auto& [k, x] : s->second)
        if (!x.empty()) b += (b.empty() ? "" : ",") + k + "=" + x;
    if (!b.empty()) env.emplace_back(var, b);
  }
  return env;
}

std::string apply(const std::string& user_dir) {
  Values v;
  std::vector<std::string> notes;
  const std::string path = user_dir + "/settings.ini";
  const bool found = load(path, &v);
  std::string line = found ? "settings: " + path + ":" : "settings: no settings.ini, defaults:";
  for (const auto& [k, x] : to_env(v, &notes)) {
    const char* e = std::getenv(k.c_str());
    if (e && *e) {
      line += " (" + k + " set outside)";
      continue;
    }
    _putenv_s(k.c_str(), x.c_str());
    line += " " + k + "=" + x;
  }
  for (const std::string& n : notes) line += "; ignored: " + n;
  return line;
}

int selftest(const std::string& dir) {
  int bad = 0;
  auto check = [&](bool ok, const char* what) {
    std::printf("settings %s: %s\n", ok ? "ok  " : "FAIL", what);
    bad += !ok;
  };
  const std::string p = dir + "/settings_test.ini";
  Values v, w;
  v["video"]["resolution"] = "4k";
  v["video"]["fps"] = "120";
  v["controls"]["mouse_sensitivity"] = "1.5";
  v["keys"]["run"] = "Shift|Mouse4";
  std::string err;
  check(save(p, v, &err) && load(p, &w) && v == w, "written and read back");
  std::vector<std::string> notes;
  auto env = to_env(w, &notes);
  auto get = [&](const char* k) {
    for (auto& [a, b] : env)
      if (a == k) return b;
    return std::string("-");
  };
  check(notes.empty() && get("SHSM_RES_SCALE") == "4k" && get("SHSM_FPS") == "120" && get("SHSM_MOUSE_SENS") == "1.50" &&
            get("SHSM_KEYS") == "run=Shift|Mouse4" && get("SHSM_MUTE") == "-" && get("SHSM_FULLSCREEN") == "1",
        "values become variables, defaults fill the rest");
  v["video"]["fps"] = "9000";
  v["controls"]["mouse_sensitivity"] = "fast";
  env = to_env(v, &notes);
  check(notes.size() == 2 && get("SHSM_FPS") == "60" && get("SHSM_MOUSE_SENS") == "1.00", "bad values fall back to the default");
  bool defs = true;
  for (const Setting& s : table())
    defs &= s.choices.empty() ? std::atof(s.def) >= s.min && std::atof(s.def) <= s.max
                              : std::any_of(s.choices.begin(), s.choices.end(), [&](const Choice& c) { return std::string(c.value) == s.def; });
  check(defs, "every default is one of the choices");
  return bad ? 1 : 0;
}

}  // namespace shsm::settings
