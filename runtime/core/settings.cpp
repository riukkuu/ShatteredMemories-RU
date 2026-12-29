// The settings table and settings.ini (settings.h).
#include "core/settings.h"

#include <algorithm>
#include <atomic>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>

namespace fs = std::filesystem;

namespace shsm::settings {

namespace {
std::atomic<bool> g_en{false};
}

bool english() { return g_en.load(std::memory_order_relaxed); }
// "en", "EN", "English", " en " ... are English; anything else is Russian.
void set_language(const std::string& lang) {
  std::string s;
  for (const char c : lang)
    if (!std::isspace(static_cast<unsigned char>(c))) s += char(std::tolower(static_cast<unsigned char>(c)));
  g_en.store(s == "en" || s == "eng" || s == "english", std::memory_order_relaxed);
}
const char* tr(const char* ru, const char* en) { return english() ? en : ru; }
const char* label(const Setting& s) { return english() ? s.label_en : s.label; }
const char* help(const Setting& s) { return english() ? s.help_en : s.help; }
const char* choice_label(const Choice& c) { return english() ? c.label_en : c.label; }

const std::vector<Setting>& table() {
  static const std::vector<Choice> kOnOff = {{"1", "Вкл.", "On", "1"}, {"0", "Выкл.", "Off", "0"}};
  static const std::vector<Setting> t = {
      {"video", "resolution", "SHSM_RES_SCALE", "Разрешение", "Resolution",
       "В каком разрешении рисуется игра. На Wii было 640×480; «Как экран» подстраивается под монитор, вплоть до 4K.",
       "What the game is drawn at. The Wii drew 640 x 480; Match Display follows your monitor, up to 4K.", "auto",
       {{"auto", "Как экран", "Match Display", "auto"}, {"native", "Wii (480 строк)", "Wii (480 lines)", "1"},
        {"720p", "720p", "720p", "720p"}, {"1080p", "1080p", "1080p", "1080p"}, {"1440p", "1440p", "1440p", "1440p"},
        {"4k", "4K", "4K", "4k"}}},
      {"video", "fps", "SHSM_FPS", "Частота кадров", "Frame Rate",
       "Игра отсчитывает время сама, поэтому частота выше 60 делает картинку плавнее, но не быстрее.",
       "The game measures time itself, so a higher rate is smoother and not faster. The Wii's is 60.", "60",
       {{"60", "60", "60", "60"}, {"75", "75", "75", "75"}, {"90", "90", "90", "90"}, {"120", "120", "120", "120"},
        {"144", "144", "144", "144"}, {"165", "165", "165", "165"}, {"240", "240", "240", "240"}}},
      {"video", "fullscreen", "SHSM_FULLSCREEN", "Полный экран", "Fullscreen",
       "Игра занимает весь экран без рамки. F11 или Alt+Enter переключают во время игры.",
       "Fills the screen without a border. F11 or Alt+Enter switches while you play.", "1", kOnOff},
      {"video", "smaa", "SHSM_SMAA", "Сглаживание краёв", "Edge Smoothing",
       "Убирает «ступеньки» на краях предметов (SMAA). F3 переключает во время игры.",
       "Smooths jagged edges in the picture (SMAA). F3 switches it while you play.", "0", kOnOff},
      {"video", "aniso", "SHSM_ANISO", "Фильтрация текстур", "Texture Filtering",
       "Сохраняет чёткость полов и стен, когда смотришь вдоль них. «Оригинал» — как на Wii.",
       "Keeps floors and walls sharp where you look along them. The Wii's own filtering is Original.", "0",
       {{"0", "Оригинал", "Original", "0"}, {"4", "4x", "4x", "4"}, {"8", "8x", "8x", "8"}, {"16", "16x", "16x", "16"}}},
      {"video", "hd_textures", "SHSM_HD_TEXTURES", "HD-текстуры", "HD Textures",
       "Берёт текстуры из вашего HD-пака. Если пака нет, ничего не меняется.",
       "Draws the textures of your own HD texture pack. Without one it changes nothing.", "1", kOnOff},
      {"video", "sharpen", "SHSM_SHARPEN", "Чёткое масштабирование", "Sharper Scaling",
       "Более резкая фильтрация, когда картинка растягивается на весь экран. F4 переключает во время игры.",
       "A sharper filter where the drawn picture and your screen differ in size. F4 switches it while you play.", "0",
       {{"0", "Выкл.", "Off", "0"}, {"1", "Вкл.", "On", "30"}}},
      {"video", "show_fps", "SHSM_SHOW_FPS", "Счётчик FPS", "FPS Counter",
       "Показывает частоту кадров в левом верхнем углу экрана. F10 переключает во время игры.",
       "Shows the frame rate in the top-left corner of the screen. F10 switches it while you play.", "0", kOnOff},
      {"sound", "mute", "SHSM_MUTE", "Звук", "Sound",
       "«Выкл.» полностью отключает звук и освобождает звуковое устройство.",
       "Off closes the sound device altogether.", "0", {{"0", "Вкл.", "On", ""}, {"1", "Выкл.", "Off", "1"}}},
      {"sound", "delay", "SHSM_SOUND_DELAY", "Задержка звука в катсценах", "Cutscene Sound Delay",
       "В катсценах картинка ждёт звук на задержку, которую измерила Windows. Увеличьте, если губы двигаются слишком рано, уменьшите, если слишком поздно.",
       "Cutscenes wait for the delay Windows measures for your device. More if lips move too early, less if they move too late.", "0",
       {{"-200", "на 200 мс меньше", "200 ms less", "-200"}, {"-150", "на 150 мс меньше", "150 ms less", "-150"},
        {"-100", "на 100 мс меньше", "100 ms less", "-100"}, {"-50", "на 50 мс меньше", "50 ms less", "-50"},
        {"0", "Как измерено", "As measured", "0"}, {"50", "на 50 мс больше", "50 ms more", "50"},
        {"100", "на 100 мс больше", "100 ms more", "100"}, {"150", "на 150 мс больше", "150 ms more", "150"},
        {"200", "на 200 мс больше", "200 ms more", "200"}, {"300", "на 300 мс больше", "300 ms more", "300"},
        {"500", "на 500 мс больше", "500 ms more", "500"}}},
      {"controls", "prompts", "SHSM_PROMPTS", "Кнопки на подсказках", "Button Pictures",
       "В подсказках игры рисуются ваши клавиши и кнопки геймпада — или кнопки Wii Remote, как на диске.",
       "The game's hints show your keys or your controller's buttons, or the Wii Remote's as on the disc.", "1",
       {{"1", "Моё управление", "My Controls", "1"}, {"0", "Wii Remote", "Wii Remote", "0"}}},
      {"controls", "prompts_device", "SHSM_PROMPTS_DEVICE", "Значки кнопок", "Pictures For",
       "Какие значки показывать в подсказках. «Авто» выбирает по последнему использованному устройству.",
       "Which button pictures the hints show. Automatic follows whatever you used last.", "auto",
       {{"auto", "Авто", "Automatic", ""}, {"keyboard", "Клавиатура и мышь", "Keyboard and Mouse", "keyboard"},
        {"xbox", "Xbox", "Xbox", "xbox"}, {"playstation", "PlayStation", "PlayStation", "playstation"}}},
      {"controls", "mouse_sensitivity", "SHSM_MOUSE_SENS", "Чувствительность мыши", "Mouse Sensitivity",
       "Насколько быстро курсор и фонарик следуют за мышью.",
       "How far the pointer and the flashlight move with the mouse.", "1.00", {}, 0.25f, 4.0f, 0.05f},
      {"controls", "stick_sensitivity", "SHSM_STICK_SENS", "Чувствительность стика", "Stick Sensitivity",
       "Насколько быстро курсор и фонарик следуют за правым стиком.",
       "How fast the right stick moves the pointer and the flashlight.", "1.00", {}, 0.25f, 4.0f, 0.05f},
      {"controls", "invert_y", "SHSM_INVERT_Y", "Инвертировать вверх/вниз", "Invert Up and Down",
       "Движение вверх опускает взгляд вниз.", "Moving up looks down.", "0", {{"0", "Выкл.", "Off", "0"}, {"1", "Вкл.", "On", "1"}}},
      {"controls", "rumble", "SHSM_RUMBLE", "Вибрация", "Rumble",
       "Вибрация геймпадов Xbox и PlayStation.", "Vibration on Xbox and PlayStation controllers.", "1", kOnOff},
  };
  return t;
}

const Setting* find(const std::string& section, const std::string& key) {
  for (const Setting& s : table())
    if (section == s.section && key == s.key) return &s;
  return nullptr;
}

// The launcher hands over paths as UTF-8 (its own strings are UTF-8 throughout), while the game's own arguments are in
// the system's ANSI code page, like every other path the runtime opens (disc, NAND, log). load/save take the launcher's
// UTF-8; apply() and the self-test, which get the game's --user argument, build native paths from it.
static fs::path u8path(const std::string& s) { return fs::path(std::u8string(s.begin(), s.end())); }

static bool load_file(const fs::path& p, Values* out) {
  out->clear();
  std::ifstream f(p, std::ios::binary);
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

bool load(const std::string& path, Values* out) { return load_file(u8path(path), out); }

static bool save_file(const fs::path& p, const std::string& shown, const Values& v, std::string* err) {
  std::error_code ec;
  fs::path tmp = p;
  tmp += ".tmp";
  fs::create_directories(p.parent_path(), ec);
  {
    std::ofstream f(tmp, std::ios::binary | std::ios::trunc);
    f << (g_en ? "; Silent Hill: Shattered Memories settings. The launcher writes this file; you can edit it by hand.\r\n"
               : "; Настройки Silent Hill: Shattered Memories. Этот файл пишет лаунчер; его можно править вручную.\r\n");
    for (const auto& [sec, kv] : v) {
      f << "\r\n[" << sec << "]\r\n";
      for (const auto& [k, x] : kv) f << k << "=" << x << "\r\n";
    }
    f.flush();
    if (!f) {
      if (err) *err = (g_en ? "cannot write " : "не удалось записать ") + shown;
      return false;
    }
  }
  fs::rename(tmp, p, ec);
  if (ec && err) *err = (g_en ? "cannot write " : "не удалось записать ") + shown + ": " + ec.message();
  return !ec;
}

bool save(const std::string& path, const Values& v, std::string* err) { return save_file(u8path(path), path, v, err); }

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
  const bool found = load_file(fs::path(user_dir) / "settings.ini", &v);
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
  // Language: SHSM_LANG wins (test runs), else [launcher] language, else Russian.
  std::string lang = "ru";
  if (auto s = v.find("launcher"); s != v.end())
    if (auto k = s->second.find("language"); k != s->second.end()) lang = k->second;
  if (const char* e = std::getenv("SHSM_LANG"); e && *e) lang = e;
  set_language(lang);
  line += " language=" + std::string(english() ? "en" : "ru");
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
  const fs::path fp = fs::path(dir) / "settings_test.ini";
  Values v, w;
  v["video"]["resolution"] = "4k";
  v["video"]["fps"] = "120";
  v["controls"]["mouse_sensitivity"] = "1.5";
  v["keys"]["run"] = "Shift|Mouse4";
  std::string err;
  check(save_file(fp, p, v, &err) && load_file(fp, &w) && v == w, "written and read back");
  std::vector<std::string> notes;
  auto env = to_env(w, &notes);
  auto get = [&](const char* k) {
    for (auto& [a, b] : env)
      if (a == k) return b;
    return std::string("-");
  };
  check(notes.empty() && get("SHSM_RES_SCALE") == "4k" && get("SHSM_FPS") == "120" && get("SHSM_MOUSE_SENS") == "1.50" &&
            get("SHSM_KEYS") == "run=Shift|Mouse4" && get("SHSM_MUTE") == "-" && get("SHSM_FULLSCREEN") == "1" &&
            get("SHSM_SHOW_FPS") == "0",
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
  bool texts = true;
  for (const Setting& s : table()) {
    texts &= s.label && *s.label && s.label_en && *s.label_en && s.help && *s.help && s.help_en && *s.help_en;
    for (const Choice& c : s.choices) texts &= c.label && *c.label && c.label_en && *c.label_en;
  }
  check(texts, "every setting and every choice has Russian and English text");
  const bool was_en = english();
  set_language("ru");
  const bool ru_ok = !english() && !std::strcmp(tr("да", "yes"), "да") && !std::strcmp(label(table()[0]), table()[0].label) &&
                     !std::strcmp(help(table()[0]), table()[0].help) && !std::strcmp(choice_label(table()[0].choices[0]), table()[0].choices[0].label);
  set_language(" EN ");  // any case and spaces
  const bool en_ok = english() && !std::strcmp(tr("да", "yes"), "yes") && !std::strcmp(label(table()[0]), table()[0].label_en) &&
                     !std::strcmp(help(table()[0]), table()[0].help_en) && !std::strcmp(choice_label(table()[0].choices[0]), table()[0].choices[0].label_en);
  set_language("de");
  const bool other_ok = !english();
  set_language(was_en ? "en" : "ru");
  check(ru_ok && en_ok && other_ok, "language switch: tr, label, help, choice_label; any case; anything else is Russian");
  return bad ? 1 : 0;
}

}  // namespace shsm::settings
