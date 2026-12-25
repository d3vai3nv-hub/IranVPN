#ifndef IRANVPN_DESKTOP_INTEGRATION_H_
#define IRANVPN_DESKTOP_INTEGRATION_H_
#include <windows.h>
#include <shellapi.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>
#include <memory>
#include <optional>

class DesktopIntegration {
 public:
  DesktopIntegration(HWND window, flutter::BinaryMessenger* messenger);
  ~DesktopIntegration();
  std::optional<LRESULT> HandleMessage(UINT message, WPARAM wparam, LPARAM lparam);
 private:
  void Show();
  void AddTray();
  bool ReadPreference(const wchar_t* name) const;
  bool WritePreference(const wchar_t* name, bool value);
  bool HasAutostart() const;
  bool SetAutostart(bool value);
  std::wstring Command() const;
  HWND window_;
  NOTIFYICONDATAW tray_{};
  UINT taskbar_created_ = 0;
  bool tray_ready_ = false, force_exit_ = false, persian_ = true;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};
#endif
