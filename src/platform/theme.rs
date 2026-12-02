use std::mem;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU8, Ordering};
use std::thread;

use windows::Win32::Foundation::ERROR_SUCCESS;
use windows::Win32::System::LibraryLoader::{GetProcAddress, LoadLibraryW};
use windows::Win32::System::Registry::{
    HKEY, HKEY_CURRENT_USER, KEY_NOTIFY, REG_DWORD, REG_NOTIFY_CHANGE_LAST_SET, RRF_RT_REG_DWORD,
    RegCloseKey, RegGetValueW, RegNotifyChangeKeyValue, RegOpenKeyExW,
};
use windows::Win32::UI::HiDpi::{GetDpiForSystem, GetSystemMetricsForDpi};
use windows::Win32::UI::WindowsAndMessaging::SM_CXSMICON;
use windows::core::{PCSTR, PCWSTR, w};

const PERSONALIZE_KEY: PCWSTR =
    w!("Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize");

type SetPreferredAppModeFn = unsafe extern "system" fn(i32) -> i32;
type FlushMenuThemesFn = unsafe extern "system" fn();

struct UxThemeMenuApis {
    set_preferred_app_mode: Option<SetPreferredAppModeFn>,
    flush_menu_themes: Option<FlushMenuThemesFn>,
}

/// The size of small icons such as the tray icon, in physical pixels.
pub fn small_icon_size() -> i32 {
    unsafe { GetSystemMetricsForDpi(SM_CXSMICON, GetDpiForSystem()) }
}

/// Whether apps use the dark theme.
pub fn windows_app_dark_mode() -> bool {
    personalize_value_is_zero(w!("AppsUseLightTheme"))
}

/// Whether the taskbar and tray use the dark theme. It can differ from the app theme.
pub fn windows_system_dark_mode() -> bool {
    personalize_value_is_zero(w!("SystemUsesLightTheme"))
}

/// Makes native menus, such as the tray menu, dark or light. Windows has no
/// public API for this; Explorer and Notepad use uxtheme's unnamed exports
/// SetPreferredAppMode (ordinal 135) and FlushMenuThemes (ordinal 136).
pub fn set_menu_dark_mode(dark: bool) {
    static APPLIED_MODE: AtomicU8 = AtomicU8::new(0);
    let target_state = if dark { 2 } else { 1 };
    if APPLIED_MODE.load(Ordering::Relaxed) == target_state {
        return;
    }

    static APIS: OnceLock<UxThemeMenuApis> = OnceLock::new();
    let apis = APIS.get_or_init(|| {
        // Loaded once for the lifetime of the process so the module stays valid.
        let Ok(uxtheme) = (unsafe { LoadLibraryW(w!("uxtheme.dll")) }) else {
            return UxThemeMenuApis {
                set_preferred_app_mode: None,
                flush_menu_themes: None,
            };
        };
        unsafe {
            let set_preferred_app_mode = GetProcAddress(uxtheme, PCSTR(135 as *const u8))
                .map(|export| mem::transmute::<_, SetPreferredAppModeFn>(export));
            let flush_menu_themes = GetProcAddress(uxtheme, PCSTR(136 as *const u8))
                .map(|export| mem::transmute::<_, FlushMenuThemesFn>(export));
            UxThemeMenuApis {
                set_preferred_app_mode,
                flush_menu_themes,
            }
        }
    });

    const FORCE_DARK: i32 = 2;
    const FORCE_LIGHT: i32 = 3;
    unsafe {
        if let Some(set_preferred_app_mode) = apis.set_preferred_app_mode {
            set_preferred_app_mode(if dark { FORCE_DARK } else { FORCE_LIGHT });
        }
        if let Some(flush_menu_themes) = apis.flush_menu_themes {
            flush_menu_themes();
        }
    }
    APPLIED_MODE.store(target_state, Ordering::Relaxed);
}

fn personalize_value_is_zero(name: PCWSTR) -> bool {
    let mut value = 1u32;
    let mut value_type = Default::default();
    let mut value_size = mem::size_of::<u32>() as u32;
    let result = unsafe {
        RegGetValueW(
            HKEY_CURRENT_USER,
            PERSONALIZE_KEY,
            name,
            RRF_RT_REG_DWORD,
            Some(&mut value_type),
            Some((&mut value as *mut u32).cast()),
            Some(&mut value_size),
        )
    };

    result == ERROR_SUCCESS && value_type == REG_DWORD && value == 0
}

/// Calls `on_change` on a background thread whenever the theme settings
/// change. The thread sleeps in the registry wait, so it costs nothing in between.
pub fn watch_theme_changes<F>(on_change: F)
where
    F: Fn() + Send + 'static,
{
    let spawned = thread::Builder::new()
        .name("deepl-popup-theme".to_owned())
        .spawn(move || {
            let mut key = HKEY::default();
            let opened = unsafe {
                RegOpenKeyExW(
                    HKEY_CURRENT_USER,
                    PERSONALIZE_KEY,
                    Some(0),
                    KEY_NOTIFY,
                    &mut key,
                )
            };
            if opened != ERROR_SUCCESS {
                return;
            }
            while unsafe {
                RegNotifyChangeKeyValue(key, false, REG_NOTIFY_CHANGE_LAST_SET, None, false)
            } == ERROR_SUCCESS
            {
                on_change();
            }
            unsafe {
                let _ = RegCloseKey(key);
            }
        });
    if let Err(error) = spawned {
        eprintln!("failed to start the theme watcher: {error}");
    }
}
