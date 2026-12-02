use super::{PopupAnchor, SelectionCapture, WorkArea};
use crate::messages::Message;

pub struct HotkeyListener;

pub fn start_hotkey_listener<F>(_on_hotkey: F) -> Result<HotkeyListener, String>
where
    F: Fn(Result<SelectionCapture, String>) + Send + 'static,
{
    Err("The global Ctrl+F9 hotkey is supported only on Windows.".to_owned())
}

pub fn replace_selected_text(
    _owner_window: isize,
    _source_window: isize,
    _text: &str,
) -> Result<(), String> {
    Err("Replacing selected text is supported only on Windows.".to_owned())
}

pub fn copy_text(_owner_window: isize, _text: &str) -> Result<(), String> {
    Err("Clipboard copy is supported only on Windows.".to_owned())
}

pub fn show_tray_menu() -> Result<(), String> {
    Err("The tray menu is supported only on Windows.".to_owned())
}

pub fn bring_to_foreground(_window: isize) -> bool {
    false
}

pub fn trim_working_set() {}

pub fn current_anchor() -> PopupAnchor {
    PopupAnchor {
        cursor_x: 0,
        cursor_y: 0,
        work_area: work_area_for_point(0, 0),
    }
}

pub fn work_area_for_point(_x: i32, _y: i32) -> WorkArea {
    WorkArea {
        left: 0,
        top: 0,
        right: 1920,
        bottom: 1080,
        scale_factor: 1.0,
    }
}

pub fn left_button_down() -> bool {
    false
}

pub fn cursor_is_in_rect(_left: i32, _top: i32, _right: i32, _bottom: i32) -> bool {
    true
}

pub fn windows_app_dark_mode() -> bool {
    false
}

pub fn windows_system_dark_mode() -> bool {
    false
}

pub fn set_menu_dark_mode(_dark: bool) {}

pub fn watch_theme_changes<F>(_on_change: F)
where
    F: Fn() + Send + 'static,
{
}

pub fn launch_at_startup() -> bool {
    false
}

pub fn small_icon_size() -> i32 {
    16
}

pub fn set_launch_at_startup(_enabled: bool) -> Result<(), String> {
    Err(Message::LaunchAtStartupUnsupported.text())
}
