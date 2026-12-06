#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Only one UI process is allowed: multiple instances share the same SQLite
  // file and can block each other during long transactions.
  HANDLE instance_mutex =
      ::CreateMutexW(nullptr, TRUE, L"StudentScoreApp_SingleInstance");
  if (instance_mutex != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND existing = ::FindWindowW(nullptr, L"\u5B66\u751F\u6210\u7EE9\u7BA1\u7406\u7CFB\u7EDF");
    if (existing != nullptr) {
      ::ShowWindow(existing, SW_RESTORE);
      ::SetForegroundWindow(existing);
    }
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  // Stability overrides for the Windows embedder:
  // - Impeller is disabled so the app uses the mature Skia/ANGLE path,
  //   avoiding random access violations seen with some GPU drivers.
  // - The stable IAccessible implementation is selected instead of the
  //   experimental IAccessibleEx implementation used by default on Win11.
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);
  project.set_accessibility_mode(flutter::AccessibilityMode::IAccessible);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1440, 900);
  // Window title: "Student Score Management System" in Chinese (escaped to
  // keep this source file ASCII-only, so MSVC codepage 936 cannot corrupt it).
  if (!window.Create(L"\u5B66\u751F\u6210\u7EE9\u7BA1\u7406\u7CFB\u7EDF", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
