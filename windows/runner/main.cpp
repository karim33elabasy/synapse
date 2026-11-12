#include <algorithm>
#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // Open large (1440x900), never bigger than the work area, centred on it. The runner
  // scales these logical sizes by the monitor DPI, so the work area is turned into logical
  // pixels first.
  RECT work_area;
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0);
  const POINT work_corner = {work_area.left, work_area.top};
  const double scale =
      FlutterDesktopGetDpiForMonitor(::MonitorFromPoint(work_corner, MONITOR_DEFAULTTOPRIMARY)) /
      96.0;
  const LONG work_x = static_cast<LONG>(work_area.left / scale);
  const LONG work_y = static_cast<LONG>(work_area.top / scale);
  const LONG work_w = static_cast<LONG>((work_area.right - work_area.left) / scale);
  const LONG work_h = static_cast<LONG>((work_area.bottom - work_area.top) / scale);
  const LONG width = std::min<LONG>(1440, work_w * 92 / 100);
  const LONG height = std::min<LONG>(900, work_h * 92 / 100);
  Win32Window::Point origin(static_cast<unsigned int>(work_x + (work_w - width) / 2),
                            static_cast<unsigned int>(work_y + (work_h - height) / 2));
  Win32Window::Size size(static_cast<unsigned int>(width), static_cast<unsigned int>(height));
  if (!window.Create(L"SYNAPSE", origin, size)) {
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
