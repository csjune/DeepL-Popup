use std::mem;

use windows::Win32::Foundation::{ERROR_FILE_NOT_FOUND, ERROR_MORE_DATA, ERROR_SUCCESS};
use windows::Win32::System::Registry::{
    HKEY_CURRENT_USER, REG_SZ, RRF_RT_REG_BINARY, RRF_RT_REG_SZ, RegDeleteKeyValueW, RegGetValueW,
    RegSetKeyValueW,
};
use windows::core::{PCWSTR, w};

use crate::messages::Message;

const RUN_KEY: PCWSTR = w!("Software\\Microsoft\\Windows\\CurrentVersion\\Run");
// Task Manager's startup tab marks entries disabled here without removing them from Run.
const STARTUP_APPROVED_KEY: PCWSTR =
    w!("Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run");
const STARTUP_VALUE: PCWSTR = w!("DeepL Popup");

/// Whether Windows starts the app when the user signs in.
pub fn launch_at_startup() -> bool {
    let mut size = 0u32;
    let registered = unsafe {
        RegGetValueW(
            HKEY_CURRENT_USER,
            RUN_KEY,
            STARTUP_VALUE,
            RRF_RT_REG_SZ,
            None,
            None,
            Some(&mut size),
        )
    };
    if registered != ERROR_SUCCESS && registered != ERROR_MORE_DATA {
        return false;
    }

    // The first byte is even when the entry is enabled and odd when it is disabled.
    let mut approval = [0u8; 12];
    let mut approval_size = approval.len() as u32;
    let result = unsafe {
        RegGetValueW(
            HKEY_CURRENT_USER,
            STARTUP_APPROVED_KEY,
            STARTUP_VALUE,
            RRF_RT_REG_BINARY,
            None,
            Some(approval.as_mut_ptr().cast()),
            Some(&mut approval_size),
        )
    };
    result != ERROR_SUCCESS || approval_size == 0 || approval[0] & 1 == 0
}

pub fn set_launch_at_startup(enabled: bool) -> Result<(), String> {
    let failed = || Message::LaunchAtStartupFailed.text();

    // A stale approval entry would keep the new registration disabled.
    let cleared =
        unsafe { RegDeleteKeyValueW(HKEY_CURRENT_USER, STARTUP_APPROVED_KEY, STARTUP_VALUE) };
    if cleared != ERROR_SUCCESS && cleared != ERROR_FILE_NOT_FOUND {
        return Err(failed());
    }

    if !enabled {
        let removed = unsafe { RegDeleteKeyValueW(HKEY_CURRENT_USER, RUN_KEY, STARTUP_VALUE) };
        return if removed == ERROR_SUCCESS || removed == ERROR_FILE_NOT_FOUND {
            Ok(())
        } else {
            Err(failed())
        };
    }

    let exe = std::env::current_exe().map_err(|_| failed())?;
    let command: Vec<u16> = format!("\"{}\"", exe.display())
        .encode_utf16()
        .chain(Some(0))
        .collect();
    let written = unsafe {
        RegSetKeyValueW(
            HKEY_CURRENT_USER,
            RUN_KEY,
            STARTUP_VALUE,
            REG_SZ.0,
            Some(command.as_ptr().cast()),
            (command.len() * mem::size_of::<u16>()) as u32,
        )
    };
    if written == ERROR_SUCCESS {
        Ok(())
    } else {
        Err(failed())
    }
}
