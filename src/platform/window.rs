use std::ffi::c_void;
use std::mem;

use windows::Win32::Foundation::{HWND, POINT};
use windows::Win32::Graphics::Gdi::{
    GetMonitorInfoW, MONITOR_DEFAULTTONEAREST, MONITORINFO, MonitorFromPoint,
};
use windows::Win32::System::Threading::{
    AttachThreadInput, GetCurrentProcess, GetCurrentThreadId, SetProcessWorkingSetSize,
};
use windows::Win32::UI::HiDpi::{GetDpiForMonitor, MDT_EFFECTIVE_DPI};
use windows::Win32::UI::Input::KeyboardAndMouse::{GetAsyncKeyState, VIRTUAL_KEY, VK_LBUTTON};
use windows::Win32::UI::WindowsAndMessaging::{
    BringWindowToTop, GetCursorPos, GetForegroundWindow, GetWindowThreadProcessId, IsWindow,
    SetForegroundWindow,
};

use super::{PopupAnchor, WorkArea};

/// Activates `window` even when another process owns the foreground, so that
/// the popup can close itself when it loses focus or return focus to the source.
pub fn bring_to_foreground(window: isize) -> bool {
    let window = HWND(window as *mut c_void);
    unsafe {
        if IsWindow(Some(window)).0 == 0 {
            return false;
        }
        if GetForegroundWindow() == window {
            return true;
        }
        let current_thread = GetCurrentThreadId();
        let foreground_thread = GetWindowThreadProcessId(GetForegroundWindow(), None);
        let attached = foreground_thread != 0
            && foreground_thread != current_thread
            && AttachThreadInput(current_thread, foreground_thread, true).as_bool();
        let _ = BringWindowToTop(window);
        let switched = SetForegroundWindow(window).as_bool();
        if attached {
            let _ = AttachThreadInput(current_thread, foreground_thread, false);
        }
        switched || GetForegroundWindow() == window
    }
}

/// Lets Windows page out the memory the renderer keeps while no window is
/// shown. The pages come back on demand when the popup opens again.
pub fn trim_working_set() {
    unsafe {
        let _ = SetProcessWorkingSetSize(GetCurrentProcess(), usize::MAX, usize::MAX);
    }
}

pub fn current_anchor() -> PopupAnchor {
    let mut cursor = POINT::default();
    if unsafe { GetCursorPos(&mut cursor) }.is_err() {
        cursor = POINT { x: 0, y: 0 };
    }
    PopupAnchor {
        cursor_x: cursor.x,
        cursor_y: cursor.y,
        work_area: work_area_for_point(cursor.x, cursor.y),
    }
}

pub fn work_area_for_point(x: i32, y: i32) -> WorkArea {
    let monitor = unsafe { MonitorFromPoint(POINT { x, y }, MONITOR_DEFAULTTONEAREST) };
    let mut info = MONITORINFO {
        cbSize: mem::size_of::<MONITORINFO>() as u32,
        ..Default::default()
    };

    if monitor.is_invalid() || unsafe { GetMonitorInfoW(monitor, &mut info) }.0 == 0 {
        return WorkArea {
            left: 0,
            top: 0,
            right: 1920,
            bottom: 1080,
            scale_factor: 1.0,
        };
    }

    let mut dpi_x = 96u32;
    let mut dpi_y = 96u32;
    if unsafe { GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &mut dpi_x, &mut dpi_y) }.is_err() {
        dpi_x = 96;
    }

    WorkArea {
        left: info.rcWork.left,
        top: info.rcWork.top,
        right: info.rcWork.right,
        bottom: info.rcWork.bottom,
        scale_factor: dpi_x as f32 / 96.0,
    }
}

pub fn left_button_down() -> bool {
    key_is_down(VK_LBUTTON)
}

pub(super) fn key_is_down(key: VIRTUAL_KEY) -> bool {
    unsafe { (GetAsyncKeyState(key.0 as i32) as u16 & 0x8000) != 0 }
}

pub fn cursor_is_in_rect(left: i32, top: i32, right: i32, bottom: i32) -> bool {
    let mut cursor = POINT::default();
    unsafe { GetCursorPos(&mut cursor) }.is_ok()
        && cursor.x >= left
        && cursor.x < right
        && cursor.y >= top
        && cursor.y < bottom
}
