use std::ffi::c_void;
use std::mem;
use std::ptr;
use std::slice;
use std::thread;
use std::time::{Duration, Instant};

use windows::Win32::Foundation::{GlobalFree, HANDLE, HGLOBAL, HWND};
use windows::Win32::System::DataExchange::{
    CloseClipboard, EmptyClipboard, GetClipboardData, GetClipboardSequenceNumber, OpenClipboard,
    SetClipboardData,
};
use windows::Win32::System::Memory::{
    GMEM_MOVEABLE, GlobalAlloc, GlobalLock, GlobalSize, GlobalUnlock,
};
use windows::Win32::UI::Input::KeyboardAndMouse::{
    INPUT, INPUT_0, INPUT_KEYBOARD, KEYBD_EVENT_FLAGS, KEYBDINPUT, KEYEVENTF_KEYUP, SendInput,
    VIRTUAL_KEY, VK_C, VK_CONTROL, VK_F9, VK_V,
};
use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, IsWindow};

use super::SelectionCapture;
use super::window::{bring_to_foreground, current_anchor, key_is_down};
use crate::messages::Message;

const CF_UNICODETEXT: u32 = 13;
const CLIPBOARD_RETRY_COUNT: usize = 20;
const CLIPBOARD_RETRY_DELAY: Duration = Duration::from_millis(12);
const PASTE_CHECK_DELAY: Duration = Duration::from_millis(200);

struct ClipboardOpenGuard;

impl Drop for ClipboardOpenGuard {
    fn drop(&mut self) {
        unsafe {
            let _ = CloseClipboard();
        }
    }
}

struct GlobalMemGuard(Option<HGLOBAL>);

impl GlobalMemGuard {
    fn new(global: HGLOBAL) -> Self {
        Self(Some(global))
    }

    fn handle(&self) -> HGLOBAL {
        self.0.expect("global memory handle already transferred")
    }

    /// Transfers ownership (e.g. to the clipboard after `SetClipboardData`).
    fn into_raw(mut self) -> HGLOBAL {
        self.0
            .take()
            .expect("global memory handle already transferred")
    }
}

impl Drop for GlobalMemGuard {
    fn drop(&mut self) {
        if let Some(global) = self.0.take() {
            unsafe {
                let _ = GlobalFree(Some(global));
            }
        }
    }
}

struct GlobalLockGuard {
    global: HGLOBAL,
    ptr: *mut c_void,
}

impl GlobalLockGuard {
    fn lock(global: HGLOBAL) -> Result<Self, String> {
        let ptr = unsafe { GlobalLock(global) };
        if ptr.is_null() {
            return Err(clipboard_failed(""));
        }
        Ok(Self { global, ptr })
    }

    fn as_ptr<T>(&self) -> *const T {
        self.ptr.cast()
    }

    fn as_mut_ptr<T>(&self) -> *mut T {
        self.ptr.cast()
    }
}

impl Drop for GlobalLockGuard {
    fn drop(&mut self) {
        unsafe {
            let _ = GlobalUnlock(self.global);
        }
    }
}

pub fn capture_selected_text() -> Result<SelectionCapture, String> {
    let source_window = unsafe { GetForegroundWindow() };
    if source_window.is_invalid() {
        return Err(Message::NoActiveWindow.text());
    }
    let anchor = current_anchor();
    let sequence_number = unsafe { GetClipboardSequenceNumber() };

    wait_for_hotkey_release();
    let send_result = if key_is_down(VK_CONTROL) {
        send_key_press(VK_C)
    } else {
        send_shortcut(VK_C)
    };

    let text = send_result
        .and_then(|_| wait_for_new_clipboard_text(sequence_number, Duration::from_millis(900)))?;
    if text.trim().is_empty() {
        return Err(Message::NoSelectedText.text());
    }

    Ok(SelectionCapture {
        text,
        source_window: source_window.0 as isize,
        anchor,
    })
}

pub fn replace_selected_text(
    owner_window: isize,
    source_window: isize,
    text: &str,
) -> Result<(), String> {
    if text.is_empty() {
        return Err(Message::NoTranslationToReplace.text());
    }

    let hwnd = HWND(source_window as *mut c_void);
    if unsafe { IsWindow(Some(hwnd)) }.0 == 0 {
        return Err(Message::SourceWindowClosed.text());
    }

    set_clipboard_text(owner_window, text)?;

    if !bring_to_foreground(source_window) {
        return Err(Message::SourceWindowUnreachable.text());
    }
    thread::sleep(Duration::from_millis(90));
    send_shortcut(VK_V)?;

    // Like the original, copy once more to check that the paste replaced the
    // selection. A read-only window keeps the selection, so the copy then
    // returns the original text instead of the translation.
    thread::sleep(PASTE_CHECK_DELAY);
    send_shortcut(VK_C)?;
    thread::sleep(PASTE_CHECK_DELAY);
    match read_clipboard_text() {
        Ok(Some(copied)) if !paste_succeeded(&copied, text) => Err(Message::SourceReadOnly.text()),
        _ => Ok(()),
    }
}

/// Whether the text copied after pasting shows that the paste worked. Some
/// editors (Notepad++, VS Code) copy the whole current line when nothing is
/// selected, so the copy may contain the translation plus the rest of the line.
fn paste_succeeded(copied: &str, pasted: &str) -> bool {
    let normalize = |text: &str| text.replace("\r\n", "\n").trim().to_owned();
    let copied = normalize(copied);
    copied.is_empty() || copied.contains(&normalize(pasted))
}

pub fn copy_text(owner_window: isize, text: &str) -> Result<(), String> {
    set_clipboard_text(owner_window, text)
}

fn wait_for_hotkey_release() {
    let deadline = Instant::now() + Duration::from_millis(500);
    while Instant::now() < deadline && (key_is_down(VK_CONTROL) || key_is_down(VK_F9)) {
        thread::sleep(Duration::from_millis(8));
    }
}

fn send_shortcut(key: VIRTUAL_KEY) -> Result<(), String> {
    let inputs = [
        keyboard_input(VK_CONTROL, KEYBD_EVENT_FLAGS(0)),
        keyboard_input(key, KEYBD_EVENT_FLAGS(0)),
        keyboard_input(key, KEYEVENTF_KEYUP),
        keyboard_input(VK_CONTROL, KEYEVENTF_KEYUP),
    ];
    send_inputs(&inputs)
}

fn send_key_press(key: VIRTUAL_KEY) -> Result<(), String> {
    let inputs = [
        keyboard_input(key, KEYBD_EVENT_FLAGS(0)),
        keyboard_input(key, KEYEVENTF_KEYUP),
    ];
    send_inputs(&inputs)
}

fn keyboard_input(key: VIRTUAL_KEY, flags: KEYBD_EVENT_FLAGS) -> INPUT {
    INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 {
            ki: KEYBDINPUT {
                wVk: key,
                dwFlags: flags,
                ..Default::default()
            },
        },
    }
}

fn send_inputs(inputs: &[INPUT]) -> Result<(), String> {
    let sent = unsafe { SendInput(inputs, mem::size_of::<INPUT>() as i32) };
    if sent == inputs.len() as u32 {
        Ok(())
    } else {
        Err(Message::KeyboardInputFailed.text())
    }
}

fn wait_for_new_clipboard_text(
    previous_sequence: u32,
    timeout: Duration,
) -> Result<String, String> {
    let deadline = Instant::now() + timeout;
    let mut clipboard_changed = false;

    while Instant::now() < deadline {
        if unsafe { GetClipboardSequenceNumber() } != previous_sequence {
            clipboard_changed = true;
            if let Ok(Some(text)) = read_clipboard_text() {
                return Ok(text);
            }
        }
        thread::sleep(Duration::from_millis(12));
    }

    if clipboard_changed {
        Err(Message::SelectionNotText.text())
    } else {
        Err(Message::SelectionUnavailable.text())
    }
}

fn open_clipboard_with_retry(owner: Option<HWND>) -> Result<ClipboardOpenGuard, String> {
    let mut last_error = None;
    for _ in 0..CLIPBOARD_RETRY_COUNT {
        match unsafe { OpenClipboard(owner) } {
            Ok(()) => return Ok(ClipboardOpenGuard),
            Err(error) => last_error = Some(error),
        }
        thread::sleep(CLIPBOARD_RETRY_DELAY);
    }
    Err(Message::ClipboardFailed {
        error: last_error
            .map(|error| error.to_string())
            .unwrap_or_default(),
    }
    .text())
}

fn read_clipboard_text() -> Result<Option<String>, String> {
    let _clipboard = open_clipboard_with_retry(None)?;
    let Ok(handle) = (unsafe { GetClipboardData(CF_UNICODETEXT) }) else {
        return Ok(None);
    };
    let global = HGLOBAL(handle.0);
    let lock = GlobalLockGuard::lock(global)?;
    let units = unsafe { GlobalSize(global) } / mem::size_of::<u16>();
    let data = unsafe { slice::from_raw_parts(lock.as_ptr::<u16>(), units) };
    let length = data.iter().position(|unit| *unit == 0).unwrap_or(units);
    Ok(Some(String::from_utf16_lossy(&data[..length])))
}

fn clipboard_failed(error: impl ToString) -> String {
    Message::ClipboardFailed {
        error: error.to_string(),
    }
    .text()
}

fn set_clipboard_text(owner_window: isize, text: &str) -> Result<(), String> {
    let owner_window = HWND(owner_window as *mut c_void);
    if unsafe { IsWindow(Some(owner_window)) }.0 == 0 {
        return Err(Message::ClipboardUnavailable.text());
    }

    let encoded: Vec<u16> = text.encode_utf16().chain(Some(0)).collect();
    let byte_count = encoded.len() * mem::size_of::<u16>();
    let bytes = unsafe { slice::from_raw_parts(encoded.as_ptr().cast::<u8>(), byte_count) };

    let global = GlobalMemGuard::new(
        unsafe { GlobalAlloc(GMEM_MOVEABLE, bytes.len()) }.map_err(clipboard_failed)?,
    );
    {
        let lock = GlobalLockGuard::lock(global.handle())?;
        unsafe {
            ptr::copy_nonoverlapping(bytes.as_ptr(), lock.as_mut_ptr::<u8>(), bytes.len());
        }
    }

    let _clipboard = open_clipboard_with_retry(Some(owner_window))?;
    unsafe { EmptyClipboard() }.map_err(clipboard_failed)?;
    unsafe { SetClipboardData(CF_UNICODETEXT, Some(HANDLE(global.handle().0))) }
        .map_err(clipboard_failed)?;
    let _ = global.into_raw();
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::paste_succeeded;

    #[test]
    fn paste_check_accepts_editors_that_copy_the_whole_line() {
        assert!(paste_succeeded("", "안녕"));
        assert!(paste_succeeded("안녕", "안녕"));
        assert!(paste_succeeded("앞 안녕 뒤\r\n", "안녕"));
        assert!(paste_succeeded("첫 줄\r\n둘째 줄\r\n", "첫 줄\n둘째 줄"));
        assert!(!paste_succeeded("Hello", "안녕"));
    }
}
