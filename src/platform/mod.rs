#[derive(Clone, Copy, Debug)]
pub struct WorkArea {
    pub left: i32,
    pub top: i32,
    pub right: i32,
    pub bottom: i32,
    pub scale_factor: f32,
}

#[derive(Clone, Copy, Debug)]
pub struct PopupAnchor {
    pub cursor_x: i32,
    pub cursor_y: i32,
    pub work_area: WorkArea,
}

#[derive(Debug)]
pub struct SelectionCapture {
    pub text: String,
    pub source_window: isize,
    pub anchor: PopupAnchor,
}

#[cfg(windows)]
mod clipboard;
#[cfg(windows)]
mod hotkey;
#[cfg(windows)]
mod startup;
#[cfg(windows)]
mod theme;
#[cfg(windows)]
mod tray;
#[cfg(windows)]
mod window;

#[cfg(windows)]
pub use clipboard::{copy_text, replace_selected_text};
#[cfg(windows)]
pub use hotkey::start_hotkey_listener;
#[cfg(windows)]
pub use startup::{launch_at_startup, set_launch_at_startup};
#[cfg(windows)]
pub use theme::{
    set_menu_dark_mode, small_icon_size, watch_theme_changes, windows_app_dark_mode,
    windows_system_dark_mode,
};
#[cfg(windows)]
pub use tray::show_tray_menu;
#[cfg(windows)]
pub use window::{
    bring_to_foreground, current_anchor, cursor_is_in_rect, left_button_down, trim_working_set,
    work_area_for_point,
};

#[cfg(not(windows))]
mod stub;
#[cfg(not(windows))]
pub use stub::{
    bring_to_foreground, copy_text, current_anchor, cursor_is_in_rect, launch_at_startup,
    left_button_down, replace_selected_text, set_launch_at_startup, set_menu_dark_mode,
    show_tray_menu, small_icon_size, start_hotkey_listener, trim_working_set, watch_theme_changes,
    windows_app_dark_mode, windows_system_dark_mode, work_area_for_point,
};
