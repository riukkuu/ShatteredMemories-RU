#include "prepare.h"

#include <cstdio>
#include <cstdlib>

#include "core/settings.h"

namespace fe {
namespace st = shsm::settings;
namespace {
// The most of a failure's last lines kept for the Set Up page: the script's summary and up to three error lines.
constexpr size_t kTailLines = 5, kTailChars = 1000;

// powershell -File tools\setup.ps1 with its output on `out`; in a job of its own, so that closing this program
// (or RecompLauncher's Cancel) also ends the compilers it started.
bool start_script(const Paths& p, const std::string& game, const std::string& textures, Accepted accepted, HANDLE out, HANDLE* job, HANDLE* process) {
  auto trim = [](std::string s) {
    while (!s.empty() && (s.back() == '\\' || s.back() == '/')) s.pop_back();  // no \" at the end
    return s;
  };
  const std::string folder = trim(game), pack = trim(textures);
  std::wstring cmd = L"powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + wide(p.root) + L"\\tools\\setup.ps1\"";
  if (!folder.empty()) cmd += L" -Game \"" + wide(folder) + L"\"";
  if (!pack.empty()) cmd += L" -Textures \"" + wide(pack) + L"\"";
  if (accepted.msvc) cmd += L" -AcceptMsvcLicense";
  if (accepted.sdk) cmd += L" -AcceptSdkLicense";
  if (accepted.dolphin) cmd += L" -FetchDolphinTool";
  if (st::english()) cmd += L" -Lang en";  // the script's lines to the player (prepare.cpp's Set Up page, RecompLauncher)
  _putenv_s("SHSM_LANG", st::english() ? "en" : "ru");  // what toolchain.ps1 and localize.ps1 read, inherited by the script
  *job = CreateJobObjectW(nullptr, nullptr);
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION li{};
  li.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  SetInformationJobObject(*job, JobObjectExtendedLimitInformation, &li, sizeof li);
  SetHandleInformation(out, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  STARTUPINFOW si{sizeof si};
  si.dwFlags = STARTF_USESTDHANDLES;
  si.hStdOutput = si.hStdError = out;
  PROCESS_INFORMATION pi{};
  if (!CreateProcessW(nullptr, cmd.data(), nullptr, nullptr, TRUE, CREATE_NO_WINDOW | CREATE_SUSPENDED, nullptr, wide(p.root).c_str(), &si, &pi)) {
    CloseHandle(*job);
    *job = nullptr;
    return false;
  }
  AssignProcessToJobObject(*job, pi.hProcess);
  ResumeThread(pi.hThread);
  CloseHandle(pi.hThread);
  *process = pi.hProcess;
  return true;
}
}  // namespace

int run_prepare(const Paths& p, const std::string& game, const std::string& textures, Accepted accepted) {
  HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE), own = nullptr, job = nullptr, process = nullptr;
  if (!out || out == INVALID_HANDLE_VALUE) out = own = CreateFileW(L"NUL", GENERIC_WRITE, FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
  if (!start_script(p, game, textures, accepted, out, &job, &process)) return kExitCannotStart;
  WaitForSingleObject(process, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(process, &code);
  CloseHandle(process);
  CloseHandle(job);
  if (own) CloseHandle(own);
  return int(code);
}

void Setup::start(const Paths& p, const std::string& game, const std::string& textures, Accepted accepted) {
  stop();
  progress = at_ = 0;
  text = line_ = st::tr("Запуск", "Starting");
  tail_.clear();
  code_ = -1;
  HANDLE rd = nullptr, wr = nullptr, process = nullptr;
  SECURITY_ATTRIBUTES sa{sizeof sa, nullptr, TRUE};
  CreatePipe(&rd, &wr, &sa, 0);
  SetHandleInformation(rd, HANDLE_FLAG_INHERIT, 0);
  const bool ok = start_script(p, game, textures, accepted, wr, &job_, &process);
  CloseHandle(wr);
  if (!ok) {
    CloseHandle(rd);
    state = kFailed;
    text = st::tr("Не удалось запустить Windows PowerShell — он входит в состав Windows 10 и 11.",
                  "Windows PowerShell could not be started; it is part of Windows 10 and 11.");
    return;
  }
  state = kRunning;
  reader_ = std::thread([this, rd, process] { read(rd, process); });
}

void Setup::read(HANDLE pipe, HANDLE process) {
  std::string buf;
  char b[4096];
  DWORD n;
  while (ReadFile(pipe, b, sizeof b, &n, nullptr) && n) {
    buf.append(b, n);
    for (size_t e; (e = buf.find('\n')) != std::string::npos; buf.erase(0, e + 1)) {
      std::string l = buf.substr(0, e);
      while (!l.empty() && (l.back() == '\r' || l.back() == ' ')) l.pop_back();
      if (l.empty()) continue;
      std::lock_guard<std::mutex> lk(mu_);
      if (l.rfind("progress ", 0) == 0) {
        char* end = nullptr;
        at_ = std::strtof(l.c_str() + 9, &end);
        line_ = *end ? end + 1 : "";
        tail_.clear();  // a new step: what was printed before it did not end the run
      } else {
        // "wrong-input game <reason>": the page says the reason alone
        tail_.push_back(l.rfind("wrong-input ", 0) == 0 ? l.substr(l.find(' ', 12) + 1) : l);
        size_t total = 0;
        for (const std::string& s : tail_) total += s.size() + 1;
        while (tail_.size() > 1 && (tail_.size() > kTailLines || total > kTailChars)) {
          total -= tail_.front().size() + 1;
          tail_.erase(tail_.begin());
        }
      }
    }
  }
  CloseHandle(pipe);
  WaitForSingleObject(process, INFINITE);
  DWORD code = 1;
  GetExitCodeProcess(process, &code);
  CloseHandle(process);
  code_ = int(code & 0x7FFFFFFF);
}

bool Setup::poll() {
  if (state != kRunning) return false;
  const int code = code_;
  {
    std::lock_guard<std::mutex> lk(mu_);
    text = line_;
    progress = at_;
    if (code > 0) {
      std::string why;
      for (const std::string& s : tail_) why += (why.empty() ? "" : "\n") + s;
      text = why.empty() ? st::tr("Установка остановлена (код ", "The set-up stopped (code ") + std::to_string(code) + ")." : why;
    }
  }
  if (code < 0) return false;
  state = code ? kFailed : kDone;
  reader_.join();
  CloseHandle(job_);
  job_ = nullptr;
  return true;
}

void Setup::stop() {
  if (job_) TerminateJobObject(job_, 1);
  if (reader_.joinable()) reader_.join();
  if (job_) CloseHandle(job_);
  job_ = nullptr;
  if (state == kRunning) state = kIdle;
}
}  // namespace fe
