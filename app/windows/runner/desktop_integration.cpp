#include "desktop_integration.h"
#include <flutter/standard_method_codec.h>
#include "resource.h"
#include <string>
#include <commdlg.h>
#include <vector>

namespace {
constexpr UINT kTrayCallback = WM_APP + 18;
constexpr wchar_t kPreferences[] = L"Software\\IranVPN\\Desktop";
constexpr wchar_t kRunKey[] = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
const Value* Lookup(const Map* args, const char* key) {
 if (!args) return nullptr;
 const auto it = args->find(Value(key));
 return it == args->end() ? nullptr : &it->second;
}
}

DesktopIntegration::DesktopIntegration(HWND window, flutter::BinaryMessenger* messenger) : window_(window) {
 taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
 AddTray();
 channel_ = std::make_unique<flutter::MethodChannel<Value>>(messenger, "iranvpn/desktop",
   &flutter::StandardMethodCodec::GetInstance());
 channel_->SetMethodCallHandler([this](const flutter::MethodCall<Value>& call,
   std::unique_ptr<flutter::MethodResult<Value>> result) {
  if (call.method_name() == "get_options") {
   result->Success(Value(Map{
    {Value("supported"), Value(true)},
    {Value("tray_available"), Value(tray_ready_)},
    {Value("minimize_to_tray"), Value(ReadPreference(L"MinimizeToTray"))},
    {Value("autostart"), Value(HasAutostart())},
   }));
   return;
  }
  if (call.method_name() == "pick_profile_file" || call.method_name() == "pick_rules_file") {
   std::vector<wchar_t> filename(32768);
   OPENFILENAMEW dialog{};
   dialog.lStructSize = sizeof(dialog); dialog.hwndOwner = window_;
   dialog.lpstrFilter = L"Profile files (*.txt;*.json;*.conf;*.yaml;*.yml)\0*.txt;*.json;*.conf;*.yaml;*.yml\0All files\0*.*\0\0";
   if (call.method_name() == "pick_rules_file") { dialog.lpstrFilter = L"Routing JSON (*.json;*.txt)\0*.json;*.txt\0All files\0*.*\0\0"; dialog.lpstrTitle = L"Import IranVPN routing rules"; }
   dialog.lpstrFile = filename.data(); dialog.nMaxFile = static_cast<DWORD>(filename.size());
   dialog.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR | OFN_DONTADDTORECENT;
   if (!GetOpenFileNameW(&dialog)) {result->Success(); return;}
   const int count = WideCharToMultiByte(CP_UTF8, 0, filename.data(), -1, nullptr, 0, nullptr, nullptr);
   if (count < 1) {result->Error("file_dialog_failed", "Windows could not read this path."); return;}
   std::vector<char> utf8(static_cast<size_t>(count));
   WideCharToMultiByte(CP_UTF8, 0, filename.data(), -1, utf8.data(), count, nullptr, nullptr);
   result->Success(Value(std::string(utf8.data()))); return;
  }
  if (call.method_name() == "set_locale") {
   const auto* language = call.arguments() ? std::get_if<std::string>(call.arguments()) : nullptr;
   if (!language || (*language != "fa" && *language != "en")) {result->Error("invalid_arguments", "Invalid language."); return;}
   persian_ = *language == "fa";
   result->Success(); return;
  }
  if (call.method_name() == "set_option") {
   const auto* args = call.arguments() ? std::get_if<Map>(call.arguments()) : nullptr;
   const auto* key_value = Lookup(args, "key");
   const auto* enabled_value = Lookup(args, "value");
   const auto* key = key_value ? std::get_if<std::string>(key_value) : nullptr;
   const auto* enabled = enabled_value ? std::get_if<bool>(enabled_value) : nullptr;
   if (!key || !enabled) {result->Error("invalid_arguments", "Expected an option and a boolean."); return;}
   bool ok = false;
   if (*key == "minimize_to_tray" && (!*enabled || tray_ready_)) ok = WritePreference(L"MinimizeToTray", *enabled);
   if (*key == "autostart") ok = SetAutostart(*enabled);
   if (!ok) {result->Error("desktop_setting_failed", "Windows could not save this option."); return;}
   result->Success(); return;
  }
  result->NotImplemented();
 });
}

DesktopIntegration::~DesktopIntegration() {
 if (tray_ready_) Shell_NotifyIconW(NIM_DELETE, &tray_);
}

bool DesktopIntegration::ReadPreference(const wchar_t* name) const {
 DWORD value = 0, size = sizeof(value);
 return RegGetValueW(HKEY_CURRENT_USER, kPreferences, name, RRF_RT_REG_DWORD, nullptr, &value, &size) == ERROR_SUCCESS && value != 0;
}
bool DesktopIntegration::WritePreference(const wchar_t* name, bool value) {
 HKEY key = nullptr;
 if (RegCreateKeyExW(HKEY_CURRENT_USER, kPreferences, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS) return false;
 const DWORD data = value ? 1 : 0;
 const auto status = RegSetValueExW(key, name, 0, REG_DWORD, reinterpret_cast<const BYTE*>(&data), sizeof(data));
 RegCloseKey(key); return status == ERROR_SUCCESS;
}
std::wstring DesktopIntegration::Command() const {
 std::vector<wchar_t> path(32768);
 const DWORD length = GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size()));
 if (length == 0 || length >= path.size()) return L"";
 return L"\"" + std::wstring(path.data(), length) + L"\"";
}
bool DesktopIntegration::HasAutostart() const {
 wchar_t command[32768]{}; DWORD size = sizeof(command);
 if (RegGetValueW(HKEY_CURRENT_USER, kRunKey, L"IranVPN", RRF_RT_REG_SZ, nullptr, command, &size) != ERROR_SUCCESS) return false;
 return !Command().empty() && std::wstring(command) == Command();
}
bool DesktopIntegration::SetAutostart(bool value) {
 if (!value && !HasAutostart()) return true; // Never delete an entry owned by another path.
 const auto command = Command(); if (command.empty()) return false;
 HKEY key = nullptr;
 if (RegCreateKeyExW(HKEY_CURRENT_USER, kRunKey, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS) return false;
 const auto status = value
  ? RegSetValueExW(key, L"IranVPN", 0, REG_SZ, reinterpret_cast<const BYTE*>(command.c_str()), static_cast<DWORD>((command.size()+1)*sizeof(wchar_t)))
  : RegDeleteValueW(key, L"IranVPN");
 RegCloseKey(key);
 return status == ERROR_SUCCESS || (!value && status == ERROR_FILE_NOT_FOUND);
}
void DesktopIntegration::AddTray() {
 tray_.cbSize = sizeof(tray_);
 tray_.hWnd = window_; tray_.uID = 1;
 tray_.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
 tray_.uCallbackMessage = kTrayCallback;
 tray_.hIcon = LoadIconW(GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
 wcscpy_s(tray_.szTip, L"IranVPN");
 tray_ready_ = Shell_NotifyIconW(NIM_ADD, &tray_) != FALSE;
 if (tray_ready_) {tray_.uVersion = NOTIFYICON_VERSION_4; Shell_NotifyIconW(NIM_SETVERSION, &tray_);}
}
void DesktopIntegration::Show() {
 ShowWindow(window_, SW_RESTORE); SetForegroundWindow(window_);
}
std::optional<LRESULT> DesktopIntegration::HandleMessage(UINT message, WPARAM, LPARAM lparam) {
 if (message == taskbar_created_) {AddTray(); return 0;}
 if (message == WM_CLOSE && !force_exit_ && tray_ready_ && ReadPreference(L"MinimizeToTray")) {
  ShowWindow(window_, SW_HIDE); return 0;
 }
 if (message == kTrayCallback) {
  const UINT event = LOWORD(lparam);
  if (event == NIN_SELECT || event == NIN_KEYSELECT || event == WM_LBUTTONDBLCLK) {Show(); return 0;}
  if (event == WM_CONTEXTMENU || event == WM_RBUTTONUP) {
   POINT point{}; GetCursorPos(&point);
   HMENU menu = CreatePopupMenu();
   AppendMenuW(menu, MF_STRING, 1, persian_ ? L"\u0646\u0645\u0627\u06cc\u0634 IranVPN" : L"Show IranVPN");
   AppendMenuW(menu, MF_STRING, 2, persian_ ? L"\u067e\u0646\u0647\u0627\u0646 \u06a9\u0631\u062f\u0646" : L"Hide");
   AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
   AppendMenuW(menu, MF_STRING, 3, persian_ ? L"\u062e\u0631\u0648\u062c" : L"Exit");
   SetForegroundWindow(window_);
   const auto selection = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON,
     point.x, point.y, 0, window_, nullptr);
   DestroyMenu(menu);
   if (selection == 1) Show();
   if (selection == 2) ShowWindow(window_, SW_HIDE);
   if (selection == 3) {force_exit_ = true; PostMessageW(window_, WM_CLOSE, 0, 0);}
   return 0;
  }
 }
 return std::nullopt;
}
