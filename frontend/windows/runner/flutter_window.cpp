#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <optional>
#include <string>
#include <thread>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

namespace {
constexpr const char kWindowFrameChannel[] = "omninest/window_frame";
constexpr const char kSetFrameHiddenMethod[] = "setFrameHidden";
constexpr const char kSetWindowFullscreenMethod[] = "setWindowFullscreen";
constexpr const char kApplyWindowChromeMethod[] = "applyWindowChrome";
constexpr const char kWindowActionMethod[] = "windowAction";
constexpr const char kSaveWindowPlacementMethod[] = "saveWindowPlacement";
constexpr const char kRestoreWindowPlacementMethod[] = "restoreWindowPlacement";
constexpr const char kVerifyWindowFrameMethod[] = "verifyWindowFrame";
constexpr const char kShowWindowMethod[] = "showWindow";
constexpr const char kIsWindowFullscreenMethod[] = "isWindowFullscreen";
constexpr const char kFinishTrayMenuPopupMethod[] = "finishTrayMenuPopup";
constexpr const char kRequestAppExitMethod[] = "requestAppExit";
constexpr const char kSetThemeBrightnessMethod[] = "setThemeBrightness";
constexpr const char kHiddenArgument[] = "hidden";
constexpr const char kFullscreenArgument[] = "fullscreen";
constexpr const char kActionArgument[] = "action";
constexpr const char kIsDarkArgument[] = "isDark";
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  window_frame_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), kWindowFrameChannel,
          &flutter::StandardMethodCodec::GetInstance());
  window_frame_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == kSetThemeBrightnessMethod) {
          std::optional<bool> is_dark;
          if (const auto* raw_bool = std::get_if<bool>(call.arguments())) {
            is_dark = *raw_bool;
          } else if (const auto* arguments =
                         std::get_if<flutter::EncodableMap>(call.arguments())) {
            const auto entry =
                arguments->find(flutter::EncodableValue(kIsDarkArgument));
            if (entry != arguments->end()) {
              if (const auto* value = std::get_if<bool>(&entry->second)) {
                is_dark = *value;
              }
            }
          }
          if (!is_dark.has_value()) {
            result->Error("bad_args", "isDark bool argument is required");
            return;
          }
          SetThemeBrightness(*is_dark);
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (call.method_name() == kApplyWindowChromeMethod) {
          const auto* arguments =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (arguments == nullptr) {
            result->Error("bad_args", "chrome arguments are required");
            return;
          }
          const auto hidden_entry =
              arguments->find(flutter::EncodableValue(kHiddenArgument));
          const auto fullscreen_entry =
              arguments->find(flutter::EncodableValue(kFullscreenArgument));
          if (hidden_entry == arguments->end() ||
              fullscreen_entry == arguments->end()) {
            result->Error("bad_args", "hidden and fullscreen are required");
            return;
          }
          const auto* hidden = std::get_if<bool>(&hidden_entry->second);
          const auto* fullscreen =
              std::get_if<bool>(&fullscreen_entry->second);
          if (hidden == nullptr || fullscreen == nullptr) {
            result->Error("bad_args", "hidden and fullscreen must be bool");
            return;
          }
          ApplyWindowChrome(*hidden, *fullscreen);
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (call.method_name() == kWindowActionMethod) {
          const auto* arguments =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (arguments == nullptr) {
            result->Error("bad_args", "action argument is required");
            return;
          }
          const auto action_entry =
              arguments->find(flutter::EncodableValue(kActionArgument));
          if (action_entry == arguments->end()) {
            result->Error("bad_args", "action argument is required");
            return;
          }
          const auto* action = std::get_if<std::string>(&action_entry->second);
          if (action == nullptr) {
            result->Error("bad_args", "action argument must be a string");
            return;
          }
          HWND hwnd = GetHandle();
          if (hwnd == nullptr) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          WPARAM command = 0;
          if (*action == "minimize") {
            command = SC_MINIMIZE;
          } else if (*action == "maximize") {
            command = SC_MAXIMIZE;
          } else if (*action == "restore") {
            command = SC_RESTORE;
          } else {
            result->Error("bad_args", "unsupported window action");
            return;
          }
          // 走原生 WM_SYSCOMMAND，触发 DWM 硬件加速的最大化/还原/最小化动画。
          ::PostMessage(hwnd, WM_SYSCOMMAND, command, 0);
          result->Success(flutter::EncodableValue(true));
          return;
        }
        if (call.method_name() != kSetFrameHiddenMethod) {
          if (call.method_name() == kShowWindowMethod) {
            // ShowWindowAsync may be silently dropped for a window created
            // hidden; show synchronously here on the UI thread instead.
            HWND hwnd = GetHandle();
            if (hwnd != nullptr) {
              ::ShowWindow(hwnd, SW_SHOW);
              ::SetForegroundWindow(hwnd);
            }
            result->Success(flutter::EncodableValue(hwnd != nullptr));
            return;
          }
          if (call.method_name() == kIsWindowFullscreenMethod) {
            result->Success(flutter::EncodableValue(window_fullscreen_));
            return;
          }
          if (call.method_name() == kFinishTrayMenuPopupMethod) {
            // KB135788: after TrackPopupMenu returns, the menu owner window
            // must receive a WM_NULL, otherwise the next tray click can
            // dismiss the freshly opened menu immediately.
            HWND hwnd = GetHandle();
            if (hwnd != nullptr) {
              ::PostMessage(hwnd, WM_NULL, 0, 0);
            }
            result->Success(flutter::EncodableValue(hwnd != nullptr));
            return;
          }
          if (call.method_name() == kRequestAppExitMethod) {
            exiting_ = true;
            HWND hwnd = GetHandle();
            if (hwnd != nullptr) {
              // 立即隐藏窗口消除关窗等待期的“未响应”视觉残留。
              ::ShowWindow(hwnd, SW_HIDE);
            }
            // 分离看门狗线程：若 Flutter 引擎/插件析构在 1.5s 内仍未退出主循环，
            // 直接强制结束进程，避免后台僵尸进程锁死单实例互斥体。
            std::thread([] {
              ::Sleep(1500);
              ::TerminateProcess(::GetCurrentProcess(), 0);
            }).detach();
            if (hwnd != nullptr) {
              // 投递 WM_CLOSE 并由 exiting_ 短路直通 DestroyWindow -> WM_DESTROY -> PostQuitMessage(0)。
              ::PostMessage(hwnd, WM_CLOSE, 0, 0);
            } else {
              ::PostQuitMessage(0);
            }
            result->Success(flutter::EncodableValue(true));
            return;
          }
          if (call.method_name() == kSaveWindowPlacementMethod) {
            SaveWindowPlacement();
            result->Success(flutter::EncodableValue(true));
            return;
          }
          if (call.method_name() == kRestoreWindowPlacementMethod) {
            RestoreWindowPlacement();
            result->Success(flutter::EncodableValue(true));
            return;
          }
          if (call.method_name() == kVerifyWindowFrameMethod) {
            result->Success(flutter::EncodableValue(VerifyWindowFrame()));
            return;
          }
          if (call.method_name() == kSetWindowFullscreenMethod) {
            const auto* arguments =
                std::get_if<flutter::EncodableMap>(call.arguments());
            if (arguments == nullptr) {
              result->Error("bad_args", "fullscreen argument is required");
              return;
            }
            const auto fullscreen_entry =
                arguments->find(flutter::EncodableValue(kFullscreenArgument));
            if (fullscreen_entry == arguments->end()) {
              result->Error("bad_args", "fullscreen argument is required");
              return;
            }
            const auto* fullscreen =
                std::get_if<bool>(&fullscreen_entry->second);
            if (fullscreen == nullptr) {
              result->Error("bad_args", "fullscreen argument must be a bool");
              return;
            }
            SetWindowFullscreen(*fullscreen);
            result->Success(flutter::EncodableValue(true));
            return;
          }
          result->NotImplemented();
          return;
        }
        const auto* arguments =
            std::get_if<flutter::EncodableMap>(call.arguments());
        if (arguments == nullptr) {
          result->Error("bad_args", "hidden argument is required");
          return;
        }
        const auto hidden_entry =
            arguments->find(flutter::EncodableValue(kHiddenArgument));
        if (hidden_entry == arguments->end()) {
          result->Error("bad_args", "hidden argument is required");
          return;
        }
        const auto* hidden = std::get_if<bool>(&hidden_entry->second);
        if (hidden == nullptr) {
          result->Error("bad_args", "hidden argument must be a bool");
          return;
        }
        SetWindowFrameHidden(*hidden);
        result->Success(flutter::EncodableValue(true));
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // The window starts hidden (see Win32Window::Show) and is shown by
  // window_manager after Dart applies the remembered geometry. The template's
  // next-frame auto-show must be removed here, otherwise it re-hides the
  // window with SW_HIDE right after Dart shows it. ForceRedraw keeps a frame
  // pending so the first paint is ready when the window is revealed.
  RefreshTaskbarAutoHideState();
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (window_frame_channel_) {
    window_frame_channel_->SetMethodCallHandler(nullptr);
    window_frame_channel_.reset();
  }
  ResetSizingBrush();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::CaptureNormalStylesIfNecessary() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || normal_window_style_captured_) {
    return;
  }
  normal_window_style_ = GetWindowLongPtr(hwnd, GWL_STYLE);
  normal_window_ex_style_ = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
  normal_window_style_captured_ = true;
}

void FlutterWindow::ForceFlutterRedraw() {
  if (flutter_controller_) {
    flutter_controller_->ForceRedraw();
    if (flutter_controller_->view()) {
      HWND child = flutter_controller_->view()->GetNativeWindow();
      if (child != nullptr) {
        ::SetFocus(child);
      }
    }
  }
}

void FlutterWindow::SyncFlutterViewChild() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || !flutter_controller_ || !flutter_controller_->view()) {
    return;
  }
  HWND child = flutter_controller_->view()->GetNativeWindow();
  if (child == nullptr) {
    return;
  }
  RECT client = {};
  if (!GetClientRect(hwnd, &client)) {
    return;
  }
  const int width = client.right - client.left;
  const int height = client.bottom - client.top;
  if (width <= 0 || height <= 0) {
    return;
  }
  RECT child_rect = {};
  if (!GetWindowRect(child, &child_rect)) {
    return;
  }
  if (child_rect.right - child_rect.left != width ||
      child_rect.bottom - child_rect.top != height) {
    // Repaint = FALSE: the view is resized, but the compositor keeps showing
    // the previous frame until Flutter presents the next one. Repainting here
    // would ask for a paint before the engine has a frame at the new size,
    // which is what made live-resize and maximize blink black.
    MoveWindow(child, 0, 0, width, height, FALSE);
  }
}

void FlutterWindow::SetThemeBrightness(bool is_dark) {
  const bool next_light = !is_dark;
  if (app_light_theme_.has_value() && *app_light_theme_ == next_light &&
      sizing_gap_brush_ != nullptr) {
    return;
  }
  app_light_theme_ = next_light;
  ResetSizingBrush();
  EnsureSizingGapBrush();
}

COLORREF FlutterWindow::ResolveSizingGapColor() const {
  bool light_theme = true;
  if (app_light_theme_.has_value()) {
    light_theme = *app_light_theme_;
  } else {
    DWORD light_mode = 1;
    DWORD size = sizeof(light_mode);
    RegGetValue(HKEY_CURRENT_USER,
                L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\"
                L"Personalize",
                L"AppsUseLightTheme", RRF_RT_REG_DWORD, nullptr, &light_mode,
                &size);
    light_theme = light_mode != 0;
  }
  // 与桌面皮肤 --bg 同源（quiet.css 深色 #141514 / 浅色 #ECEAE2）。
  return light_theme ? RGB(236, 234, 226) : RGB(20, 21, 20);
}

HBRUSH FlutterWindow::EnsureSizingGapBrush() {
  if (sizing_gap_brush_ == nullptr) {
    sizing_gap_brush_ = CreateSolidBrush(ResolveSizingGapColor());
  }
  return sizing_gap_brush_;
}

void FlutterWindow::ResetSizingBrush() {
  if (sizing_gap_brush_ != nullptr) {
    DeleteObject(sizing_gap_brush_);
    sizing_gap_brush_ = nullptr;
  }
}

void FlutterWindow::RefreshTaskbarAutoHideState() {
  APPBARDATA abd = {};
  abd.cbSize = sizeof(APPBARDATA);
  taskbar_auto_hide_ =
      (::SHAppBarMessage(ABM_GETSTATE, &abd) & ABS_AUTOHIDE) != 0;
  if (taskbar_auto_hide_) {
    APPBARDATA pos = {};
    pos.cbSize = sizeof(APPBARDATA);
    if (::SHAppBarMessage(ABM_GETTASKBARPOS, &pos) != 0) {
      taskbar_edge_ = pos.uEdge;
    } else {
      taskbar_edge_ = ABE_BOTTOM;
    }
  } else {
    taskbar_edge_ = ABE_BOTTOM;
  }
}

void FlutterWindow::PaintSizingGap(HWND hwnd, bool force) {
  if ((!sizing_move_active_ && !force) || !flutter_controller_ ||
      !flutter_controller_->view()) {
    return;
  }
  HWND child = flutter_controller_->view()->GetNativeWindow();
  if (child == nullptr) {
    return;
  }
  RECT client = {};
  RECT child_rect = {};
  if (!GetClientRect(hwnd, &client) || !GetWindowRect(child, &child_rect)) {
    return;
  }
  POINT origin = {0, 0};
  ClientToScreen(hwnd, &origin);
  const LONG covered_right = child_rect.right - origin.x;
  const LONG covered_bottom = child_rect.bottom - origin.y;
  if (covered_right >= client.right && covered_bottom >= client.bottom) {
    return;
  }
  HBRUSH brush = EnsureSizingGapBrush();
  if (brush == nullptr) {
    return;
  }
  HDC dc = GetDC(hwnd);
  if (dc == nullptr) {
    return;
  }
  // 只填子窗口没盖住的右/下两条，避免整幅客户区重绘与子窗口内容打架。
  if (covered_right < client.right) {
    RECT strip = {covered_right, 0, client.right, client.bottom};
    FillRect(dc, &strip, brush);
  }
  if (covered_bottom < client.bottom) {
    RECT strip = {0, covered_bottom, covered_right, client.bottom};
    FillRect(dc, &strip, brush);
  }
  ReleaseDC(hwnd, dc);
}

namespace {
// Win11 原生圆角与描边属性常量（兼容旧版 Windows SDK 头文件）。
constexpr DWORD kDwmwaWindowCornerPreference = 33;
constexpr DWORD kDwmwcpDefault = 0;
constexpr DWORD kDwmwcpDoNotRound = 1;
constexpr DWORD kDwmwcpRound = 2;

// Win11 给每个窗口描一条 1px 边框，深色自绘窗口上就是一圈白边。
// DWMWA_BORDER_COLOR(34) 取 DWMWA_COLOR_NONE(0xFFFFFFFE) 可关掉它；
// 恢复带框窗口时再置回 DWMWA_COLOR_DEFAULT(0xFFFFFFFF)。
constexpr DWORD kDwmwaBorderColor = 34;
constexpr DWORD kDwmColorNone = 0xFFFFFFFE;
constexpr DWORD kDwmColorDefault = 0xFFFFFFFF;

#ifndef WM_THEMECHANGED
#define WM_THEMECHANGED 0x031A
#endif

bool SetDwmBorderVisible(HWND hwnd, bool visible) {
  DWORD color = visible ? kDwmColorDefault : kDwmColorNone;
  return SUCCEEDED(
      DwmSetWindowAttribute(hwnd, kDwmwaBorderColor, &color, sizeof(color)));
}

void SetDwmCornerPreference(HWND hwnd, DWORD preference) {
  DwmSetWindowAttribute(hwnd, kDwmwaWindowCornerPreference, &preference,
                        sizeof(preference));
}

// DWMWA_BORDER_COLOR 只在 Win11 22000+ 生效，旧系统上属性写入会失败。
// 非全屏无边框态保留 {0, 0, 0, 1} 扩展帧以维持 DWM 原生阴影与最大/最小化
// 动画；全屏态使用 {0, 0, 0, 0} 彻底去掉阴影。
void ReassertFramelessBorder(HWND hwnd, bool fullscreen) {
  // 确保 Windows DWM 硬件加速的最大化/还原/最小化动画未被外部样式写入禁用。
  BOOL transitions_disabled = FALSE;
  DwmSetWindowAttribute(hwnd, DWMWA_TRANSITIONS_FORCEDISABLED,
                        &transitions_disabled, sizeof(transitions_disabled));
  SetDwmBorderVisible(hwnd, false);
  MARGINS margins = fullscreen ? MARGINS{0, 0, 0, 0} : MARGINS{0, 0, 0, 1};
  DwmExtendFrameIntoClientArea(hwnd, &margins);
  const bool square_corners = fullscreen || (!fullscreen && ::IsZoomed(hwnd));
  SetDwmCornerPreference(
      hwnd, square_corners ? kDwmwcpDoNotRound : kDwmwcpRound);
}

UINT QueryDpiForWindow(HWND hwnd) {
  using GetDpiForWindowFn = UINT(WINAPI*)(HWND);
  static const auto get_dpi_for_window = reinterpret_cast<GetDpiForWindowFn>(
      GetProcAddress(GetModuleHandleW(L"user32.dll"), "GetDpiForWindow"));
  if (get_dpi_for_window != nullptr) {
    const UINT dpi = get_dpi_for_window(hwnd);
    if (dpi > 0) {
      return dpi;
    }
  }
  return 96;
}

int QuerySystemMetricsForDpi(int index, UINT dpi) {
  using GetSystemMetricsForDpiFn = int(WINAPI*)(int, UINT);
  static const auto get_metrics_for_dpi =
      reinterpret_cast<GetSystemMetricsForDpiFn>(GetProcAddress(
          GetModuleHandleW(L"user32.dll"), "GetSystemMetricsForDpi"));
  if (get_metrics_for_dpi != nullptr) {
    return get_metrics_for_dpi(index, dpi);
  }
  return GetSystemMetrics(index);
}
}  // namespace

void FlutterWindow::ApplyWindowChrome(bool hidden, bool fullscreen) {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  const bool was_fullscreen = window_fullscreen_;
  CaptureNormalStylesIfNecessary();

  // Immersive fullscreen: one style write and one monitor snap. Do not split
  // into frameHidden/fullscreen steps, which rewrites caption mid-transition
  // and double-fires SetWindowPos.
  if (hidden && fullscreen) {
    if (!window_placement_saved_) {
      SaveWindowPlacement();
    }
    MONITORINFO monitor_info = {};
    monitor_info.cbSize = sizeof(MONITORINFO);
    if (!GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                        &monitor_info)) {
      return;
    }
    LONG_PTR style = normal_window_style_;
    LONG_PTR ex_style = normal_window_ex_style_;
    style &= ~(WS_CAPTION | WS_THICKFRAME | WS_BORDER | WS_DLGFRAME);
    style |= WS_POPUP;
    ex_style &= ~(WS_EX_DLGMODALFRAME | WS_EX_CLIENTEDGE | WS_EX_STATICEDGE |
                  WS_EX_WINDOWEDGE);
    // Flag before style writes so WM_NCCALCSIZE pins client == window.
    window_fullscreen_ = true;
    window_frame_hidden_ = true;
    SetWindowLongPtr(hwnd, GWL_STYLE, style);
    SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style);
    ReassertFramelessBorder(hwnd, true);
    const RECT& monitor = monitor_info.rcMonitor;
    RECT current = {};
    const bool geometry_matches =
        GetWindowRect(hwnd, &current) && current.left == monitor.left &&
        current.top == monitor.top && current.right == monitor.right &&
        current.bottom == monitor.bottom;
    if (geometry_matches) {
      // Already snapped to the monitor rect (e.g. re-entering fullscreen while
      // fullscreen): replay only the frame change. Skipping the size move
      // avoids a Flutter surface rebuild and its black-frame gap.
      SetWindowPos(hwnd, HWND_TOP, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER |
                       SWP_FRAMECHANGED | SWP_SHOWWINDOW | SWP_NOCOPYBITS);
    } else {
      // SWP_NOCOPYBITS: window position and size both change in one step, so
      // a blit would anchor the windowed frame at the monitor origin with a
      // black L-shaped growth for the uncovered regions; device testing read
      // that as a visible jump in the quiet moment after the route transition.
      // A uniform black gap for the few frames of the surface rebuild is
      // cleaner and is masked by the entry scale animation.
      SetWindowPos(hwnd, HWND_TOP, monitor.left, monitor.top,
                   monitor.right - monitor.left, monitor.bottom - monitor.top,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW |
                       SWP_NOCOPYBITS);
    }
    SyncFlutterViewChild();
    // Do not DwmFlush here: the flush blocks the platform thread (and the
    // method-channel reply) until DWM composition finishes, which can take
    // 1-2s while the Flutter surface rebuilds. ForceFlutterRedraw already
    // queues the next frame; callers must not await presentation.
    ForceFlutterRedraw();
    return;
  }

  // Windowed chrome (normal frame or frameless non-fullscreen).
  window_fullscreen_ = false;
  window_frame_hidden_ = hidden;
  if (hidden) {
    LONG_PTR style = normal_window_style_;
    // 非全屏无边框保留 WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX |
    // WS_MAXIMIZEBOX，恢复 Windows DWM 原生最大化/还原/最小化动画、
    // Snap Layouts 与 Win11 圆角；标题栏与边框由 WM_NCCALCSIZE 吞掉。
    style &= ~WS_POPUP;
    style |= (WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX);
    LONG_PTR ex_style = normal_window_ex_style_;
    ex_style &= ~(WS_EX_DLGMODALFRAME | WS_EX_CLIENTEDGE | WS_EX_STATICEDGE |
                  WS_EX_WINDOWEDGE);
    SetWindowLongPtr(hwnd, GWL_STYLE, style);
    SetWindowLongPtr(hwnd, GWL_EXSTYLE, ex_style);
    ReassertFramelessBorder(hwnd, false);
  } else {
    SetWindowLongPtr(hwnd, GWL_STYLE, normal_window_style_);
    SetWindowLongPtr(hwnd, GWL_EXSTYLE, normal_window_ex_style_);
    MARGINS margins = {0, 0, 0, 0};
    DwmExtendFrameIntoClientArea(hwnd, &margins);
    SetDwmCornerPreference(hwnd, kDwmwcpDefault);
    SetDwmBorderVisible(hwnd, true);
  }
  if ((was_fullscreen || !hidden) && window_placement_saved_) {
    RestoreWindowPlacement();
  } else {
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOOWNERZORDER |
                     SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_NOCOPYBITS);
    SyncFlutterViewChild();
    // See immersive path: never block the platform thread on DWM composition.
    ForceFlutterRedraw();
  }
}

void FlutterWindow::SetWindowFrameHidden(bool hidden) {
  ApplyWindowChrome(hidden, window_fullscreen_);
}

void FlutterWindow::SetWindowFullscreen(bool fullscreen) {
  ApplyWindowChrome(window_frame_hidden_ || fullscreen, fullscreen);
}

bool FlutterWindow::VerifyWindowFrame() {
  if (!window_fullscreen_) {
    return false;
  }
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return false;
  }
  MONITORINFO monitor_info = {};
  monitor_info.cbSize = sizeof(MONITORINFO);
  if (!GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                      &monitor_info)) {
    return false;
  }
  // 2px tolerance: an extra SetWindowPos/MoveWindow for a 1px DPI residue
  // forces another Flutter surface resize and a visible black frame.
  constexpr LONG kGeometryTolerance = 2;
  auto differs = [](LONG a, LONG b) {
    const LONG delta = a > b ? a - b : b - a;
    return delta > kGeometryTolerance;
  };
  bool adjusted = false;
  const RECT& monitor = monitor_info.rcMonitor;
  RECT window_rect = {};
  if (GetWindowRect(hwnd, &window_rect) &&
      (differs(window_rect.left, monitor.left) ||
       differs(window_rect.top, monitor.top) ||
       differs(window_rect.right, monitor.right) ||
       differs(window_rect.bottom, monitor.bottom))) {
    SetWindowPos(hwnd, HWND_TOP, monitor.left, monitor.top,
                 monitor.right - monitor.left, monitor.bottom - monitor.top,
                 SWP_NOOWNERZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
    adjusted = true;
  }
  if (flutter_controller_ && flutter_controller_->view()) {
    HWND child = flutter_controller_->view()->GetNativeWindow();
    RECT client = {};
    if (child != nullptr && GetClientRect(hwnd, &client)) {
      POINT origin = {0, 0};
      ClientToScreen(hwnd, &origin);
      RECT child_rect = {};
      const LONG expected_right = origin.x + client.right;
      const LONG expected_bottom = origin.y + client.bottom;
      if (GetWindowRect(child, &child_rect) &&
          (differs(child_rect.left, origin.x) ||
           differs(child_rect.top, origin.y) ||
           differs(child_rect.right, expected_right) ||
           differs(child_rect.bottom, expected_bottom))) {
        MoveWindow(child, 0, 0, client.right, client.bottom, TRUE);
        adjusted = true;
      }
    }
  }
  if (adjusted) {
    // Geometry self-heal already re-asserted the frame; do not block on DWM.
    ForceFlutterRedraw();
  }
  return adjusted;
}

void FlutterWindow::SaveWindowPlacement() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  WINDOWPLACEMENT placement = {};
  placement.length = sizeof(WINDOWPLACEMENT);
  if (GetWindowPlacement(hwnd, &placement)) {
    saved_window_placement_ = placement;
    window_placement_saved_ = true;
  }
}

void FlutterWindow::RestoreWindowPlacement() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || !window_placement_saved_) {
    return;
  }
  saved_window_placement_.length = sizeof(WINDOWPLACEMENT);
  // 清洗异常 showCmd（如 SW_HIDE / SW_SHOWMINIMIZED），防止还原后窗口不可见
  // 或处于半激活状态。
  if (saved_window_placement_.showCmd != SW_SHOWMAXIMIZED &&
      saved_window_placement_.showCmd != SW_SHOWNORMAL) {
    saved_window_placement_.showCmd = SW_SHOWNORMAL;
  }
  SetWindowPlacement(hwnd, &saved_window_placement_);
  // 显式降回 HWND_NOTOPMOST 且不带 SWP_NOACTIVATE，通知 DWM 退出全屏独占
  // 并恢复前台命中与任务栏层级。
  SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER | SWP_SHOWWINDOW |
                   SWP_FRAMECHANGED | SWP_NOCOPYBITS);
  ::SetForegroundWindow(hwnd);
  window_placement_saved_ = false;
  SyncFlutterViewChild();
  ForceFlutterRedraw();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_CLOSE && exiting_) {
    ::DestroyWindow(hwnd);
    return 0;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_NCACTIVATE:
      // 失焦/聚焦的第一条消息就是它（早于 WM_ACTIVATE）。插件只在
      // title_bar_style=="hidden" 或 is_frameless 时才 return 1，而本项目
      // 的无边框走自有通道、插件状态恒为 normal/false，于是这条消息一路
      // 落到 DefWindowProc 去重绘非客户区——那圈白边正是这里画出来的。
      // 自己接管：仅重申隐藏 1px 系统描边并返回 TRUE，避免每次失焦/回焦重复调用
      // DwmExtendFrameIntoClientArea 触发 DWM 玻璃帧重建与交换链黑闪。
      if (window_frame_hidden_) {
        SetDwmBorderVisible(hwnd, false);
        return 1;
      }
      break;
    case WM_ENTERSIZEMOVE:
      // 拖边缩放走系统的模态循环，期间不再发 WM_ACTIVATE；进入/退出循环
      // 时 DWM 会重新评估帧，只在这两个边界重申，避免每步鼠标移动都做一次
      // DWM 属性写入反而拖慢缩放。
      sizing_move_active_ = true;
      if (window_frame_hidden_) {
        ReassertFramelessBorder(hwnd, window_fullscreen_);
      }
      break;
    case WM_EXITSIZEMOVE:
      sizing_move_active_ = false;
      // 未收到应用内主题下发时退出缩放后释放缓存画刷，下次缩放重新读系统注册表；
      // 已由应用显式指定主题时保留画刷以维持窗口类背景刷同步。
      if (!app_light_theme_.has_value()) {
        ResetSizingBrush();
      }
      if (window_frame_hidden_) {
        ReassertFramelessBorder(hwnd, window_fullscreen_);
      }
      SyncFlutterViewChild();
      break;
    case WM_WINDOWPOSCHANGED: {
      const auto* pos = reinterpret_cast<const WINDOWPOS*>(lparam);
      if (pos != nullptr && window_frame_hidden_ &&
          (pos->flags & SWP_FRAMECHANGED) != 0) {
        ReassertFramelessBorder(hwnd, window_fullscreen_);
      }
      break;
    }
    case WM_SETTINGCHANGE:
    case WM_DISPLAYCHANGE:
      RefreshTaskbarAutoHideState();
      break;
    case WM_ACTIVATE:
      // 仅隐藏 Win11 1px 系统描边，避免每次点击外界或切回程序都触发
      // DwmExtendFrameIntoClientArea 重建 DWM 合成帧导致偶发整窗黑闪。
      if (window_frame_hidden_) {
        SetDwmBorderVisible(hwnd, false);
      }
      break;
    case WM_DPICHANGED:
    case WM_THEMECHANGED:
    case WM_DWMCOLORIZATIONCOLORCHANGED:
      // 切换 DPI/主题会让 DWM 重绘非客户区并重置边框与扩展帧属性。
      if ((message == WM_THEMECHANGED ||
           message == WM_DWMCOLORIZATIONCOLORCHANGED) &&
          !app_light_theme_.has_value()) {
        ResetSizingBrush();
      }
      if (window_frame_hidden_) {
        ReassertFramelessBorder(hwnd, window_fullscreen_);
      }
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
    case WM_ERASEBKGND:
      // Never erase. Filling the client first turned every live-resize step
      // and every maximize/restore into a black frame: the window painted
      // black, then waited for Flutter to present. Returning handled leaves
      // the previous frame on screen until the next one is composed.
      return 1;
    case WM_NCPAINT:
      // Frameless windows have no non-client area to paint; letting
      // DefWindowProc run would redraw the frame we just removed.
      if (window_frame_hidden_) {
        return 0;
      }
      break;
    case WM_SIZE: {
      // 模态缩放循环与最大化扩窗瞬间，引擎按新尺寸出帧前先用当前主题底色
      // 填补右/下新增暴露带，消除闪黑/闪白撕裂感。
      const bool maximized_or_restored =
          wparam == SIZE_MAXIMIZED || wparam == SIZE_RESTORED;
      PaintSizingGap(hwnd, wparam == SIZE_MAXIMIZED);
      const LRESULT size_result =
          Win32Window::MessageHandler(hwnd, message, wparam, lparam);
      if (window_frame_hidden_ && !window_fullscreen_ &&
          maximized_or_restored) {
        SetDwmCornerPreference(
            hwnd, ::IsZoomed(hwnd) ? kDwmwcpDoNotRound : kDwmwcpRound);
      }
      if (window_frame_hidden_ || maximized_or_restored) {
        SyncFlutterViewChild();
        // 最大化/还原后立刻通知 Flutter 在下一个 vsync 输出新尺寸帧，
        // 避免 DWM 缩放动画收尾后滞留一两帧旧尺寸画面。
        if (maximized_or_restored && flutter_controller_) {
          flutter_controller_->ForceRedraw();
        }
      }
      return size_result;
    }
    case WM_NCHITTEST: {
      // Frameless windowed: return the eight resize grips ourselves when not
      // maximized so edges remain draggable.
      if (!window_frame_hidden_ || window_fullscreen_ || ::IsZoomed(hwnd)) {
        break;
      }
      RECT rect;
      if (!GetWindowRect(hwnd, &rect)) {
        break;
      }
      // 不用 GET_X_LPARAM：它来自 windowsx.h，本文件没有包含该头。
      POINT cursor{static_cast<short>(LOWORD(lparam)),
                   static_cast<short>(HIWORD(lparam))};
      const int scaled_grip =
          MulDiv(6, static_cast<int>(QueryDpiForWindow(hwnd)), 96);
      const int grip = scaled_grip > 4 ? scaled_grip : 4;
      const bool left = cursor.x < rect.left + grip;
      const bool right = cursor.x >= rect.right - grip;
      const bool top = cursor.y < rect.top + grip;
      const bool bottom = cursor.y >= rect.bottom - grip;
      if (top && left) return HTTOPLEFT;
      if (top && right) return HTTOPRIGHT;
      if (bottom && left) return HTBOTTOMLEFT;
      if (bottom && right) return HTBOTTOMRIGHT;
      if (left) return HTLEFT;
      if (right) return HTRIGHT;
      if (top) return HTTOP;
      if (bottom) return HTBOTTOM;
      break;
    }
    case WM_NCCALCSIZE:
      // 无边框态吞掉系统标题栏；最大化时系统会把窗口外扩一圈不可见缩放边
      // （SM_CXSIZEFRAME + SM_CXPADDEDBORDER），按当前 DPI 对 rgrc[0] 四边
      // 内缩，避免内容被显示器边缘裁切，同时保留 DWM 原生最大化动画。
      if (window_frame_hidden_ && wparam) {
        if (!window_fullscreen_ && ::IsZoomed(hwnd)) {
          auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
          const UINT dpi = QueryDpiForWindow(hwnd);
          const int frame_x = QuerySystemMetricsForDpi(SM_CXSIZEFRAME, dpi) +
                              QuerySystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
          const int frame_y = QuerySystemMetricsForDpi(SM_CYSIZEFRAME, dpi) +
                              QuerySystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
          params->rgrc[0].left += frame_x;
          params->rgrc[0].top += frame_y;
          params->rgrc[0].right -= frame_x;
          params->rgrc[0].bottom -= frame_y;

          if (taskbar_auto_hide_) {
            constexpr LONG kAutoHideInset = 2;
            switch (taskbar_edge_) {
              case ABE_LEFT:
                params->rgrc[0].left += kAutoHideInset;
                break;
              case ABE_TOP:
                params->rgrc[0].top += kAutoHideInset;
                break;
              case ABE_RIGHT:
                params->rgrc[0].right -= kAutoHideInset;
                break;
              case ABE_BOTTOM:
              default:
                params->rgrc[0].bottom -= kAutoHideInset;
                break;
            }
          }
        }
        return 0;
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
