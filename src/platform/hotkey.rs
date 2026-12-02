use std::sync::mpsc;
use std::thread;
use std::time::Duration;

use windows::Win32::Foundation::{LPARAM, WPARAM};
use windows::Win32::System::Threading::GetCurrentThreadId;
use windows::Win32::UI::Input::KeyboardAndMouse::{
    MOD_CONTROL, MOD_NOREPEAT, RegisterHotKey, UnregisterHotKey, VK_F9,
};
use windows::Win32::UI::WindowsAndMessaging::{
    GetMessageW, MSG, PostThreadMessageW, WM_HOTKEY, WM_QUIT,
};

use super::SelectionCapture;
use super::clipboard::capture_selected_text;
use crate::messages::Message;

const HOTKEY_ID: i32 = 0x4450;

pub struct HotkeyListener {
    thread_id: u32,
    thread: Option<thread::JoinHandle<()>>,
}

impl Drop for HotkeyListener {
    fn drop(&mut self) {
        unsafe {
            let _ = PostThreadMessageW(self.thread_id, WM_QUIT, WPARAM(0), LPARAM(0));
        }
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

pub fn start_hotkey_listener<F>(on_hotkey: F) -> Result<HotkeyListener, String>
where
    F: Fn(Result<SelectionCapture, String>) + Send + 'static,
{
    let (ready_sender, ready_receiver) = mpsc::sync_channel(1);
    let handle = thread::Builder::new()
        .name("deepl-popup-hotkey".to_owned())
        .spawn(move || {
            let thread_id = unsafe { GetCurrentThreadId() };
            if let Err(error) = unsafe {
                RegisterHotKey(None, HOTKEY_ID, MOD_CONTROL | MOD_NOREPEAT, VK_F9.0 as u32)
            } {
                let _ = ready_sender.send(Err(Message::HotkeyRegistrationFailed {
                    error: error.to_string(),
                }
                .text()));
                return;
            }

            if ready_sender.send(Ok(thread_id)).is_err() {
                unsafe {
                    let _ = UnregisterHotKey(None, HOTKEY_ID);
                }
                return;
            }

            let mut message = MSG::default();
            loop {
                let result = unsafe { GetMessageW(&mut message, None, 0, 0) };
                if result.0 <= 0 {
                    break;
                }
                if message.message == WM_HOTKEY && message.wParam.0 == HOTKEY_ID as usize {
                    on_hotkey(capture_selected_text());
                }
            }

            unsafe {
                let _ = UnregisterHotKey(None, HOTKEY_ID);
            }
        })
        .map_err(|error| {
            Message::HotkeyThreadFailed {
                error: error.to_string(),
            }
            .text()
        })?;

    match ready_receiver.recv_timeout(Duration::from_secs(3)) {
        Ok(Ok(thread_id)) => Ok(HotkeyListener {
            thread_id,
            thread: Some(handle),
        }),
        Ok(Err(error)) => {
            let _ = handle.join();
            Err(error)
        }
        Err(error) => Err(Message::HotkeyInitFailed {
            error: error.to_string(),
        }
        .text()),
    }
}
