use windows::Win32::Foundation::{HWND, LPARAM, WPARAM};
use windows::Win32::UI::WindowsAndMessaging::{
    FindWindowExW, GetWindowThreadProcessId, HWND_MESSAGE, PostMessageW, WM_APP, WM_RBUTTONUP,
};
use windows::core::w;

// Slint 1.19 creates a hidden top-level window of class `SlintSystemTrayWindow`
// (older versions used `HWND_MESSAGE`) listening for `WM_APP + 1` with `wParam == 1`.
// Re-verify if upgrading Slint or if Slint exposes a public popup-menu API.
const SLINT_TRAY_MESSAGE: u32 = WM_APP + 1;
const SLINT_TRAY_ID: usize = 1;

pub fn show_tray_menu() -> Result<(), String> {
    let current_process_id = unsafe { windows::Win32::System::Threading::GetCurrentProcessId() };

    for parent in [None, Some(HWND_MESSAGE)] {
        if let Some(window) = find_process_tray_window(parent, current_process_id) {
            return unsafe {
                PostMessageW(
                    Some(window),
                    SLINT_TRAY_MESSAGE,
                    WPARAM(SLINT_TRAY_ID),
                    LPARAM(WM_RBUTTONUP as isize),
                )
            }
            .map_err(|error| format!("Failed to send the tray menu message: {error}"));
        }
    }

    Err("Could not find the Slint tray window.".to_owned())
}

fn find_process_tray_window(parent: Option<HWND>, current_process_id: u32) -> Option<HWND> {
    let mut child_after = None;
    loop {
        let Ok(window) =
            (unsafe { FindWindowExW(parent, child_after, w!("SlintSystemTrayWindow"), None) })
        else {
            return None;
        };

        let mut process_id = 0;
        unsafe {
            GetWindowThreadProcessId(window, Some(&mut process_id));
        }
        if process_id == current_process_id {
            return Some(window);
        }

        child_after = Some(window);
    }
}
