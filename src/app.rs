//! What the popup, the settings window and the tray do.

use std::cell::Cell;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread;
use std::time::Duration;

use slint::{ComponentHandle, LogicalSize, ModelRc, Timer, TimerMode, VecModel};

use crate::deepl::{self, TranslateError, Translation};
use crate::i18n::{self, InterfaceLanguage, Language};
use crate::languages::{self, TargetLanguage};
use crate::messages::Message;
use crate::placement;
use crate::platform::{self, PopupAnchor, SelectionCapture};
use crate::settings::{self, Preferences};
use crate::state::{self, AppState};
use crate::{MainWindow, SettingsWindow, TrayIcon};

pub const LOST_FOCUS_CLOSE_DELAY: Duration = Duration::from_millis(50);
const OUTSIDE_CLICK_POLL_INTERVAL: Duration = Duration::from_millis(45);
/// Lets the hidden window finish its last frame before memory is released.
const TRIM_DELAY: Duration = Duration::from_millis(500);

thread_local! {
    // Runs only while the popup is open; see `sync_watchers`.
    static OUTSIDE_CLICK_TIMER: Timer = Timer::default();
}

/// Handle to the app that UI callbacks and request threads share.
#[derive(Clone)]
pub struct App {
    popup: slint::Weak<MainWindow>,
    settings: slint::Weak<SettingsWindow>,
    tray: slint::Weak<TrayIcon>,
    state: Arc<Mutex<AppState>>,
    request_serial: Arc<AtomicU64>,
    languages_serial: Arc<AtomicU64>,
}

impl App {
    pub fn new(
        popup: &MainWindow,
        settings: &SettingsWindow,
        tray: &TrayIcon,
        state: AppState,
    ) -> Self {
        Self {
            popup: popup.as_weak(),
            settings: settings.as_weak(),
            tray: tray.as_weak(),
            state: Arc::new(Mutex::new(state)),
            request_serial: Arc::new(AtomicU64::new(0)),
            languages_serial: Arc::new(AtomicU64::new(0)),
        }
    }

    fn state(&self) -> MutexGuard<'_, AppState> {
        self.state
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner())
    }

    pub fn handle_capture(
        &self,
        capture_result: Result<SelectionCapture, String>,
        fallback_anchor: PopupAnchor,
    ) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        match capture_result {
            Ok(capture) => {
                let api_key_missing = {
                    let mut state = self.state();
                    state.set_source(capture.text, capture.source_window);
                    state.api_key.trim().is_empty()
                };
                popup.set_result_text("".into());
                popup.set_has_result(false);
                popup.set_error_visible(false);
                if api_key_missing {
                    self.hide_popup();
                    self.open_settings(
                        capture.anchor,
                        Some(&Message::EnterApiKeyToTranslate.text()),
                    );
                    return;
                }
                self.show_popup(capture.anchor);
                self.begin_translation(true);
            }
            Err(error) => {
                self.request_serial.fetch_add(1, Ordering::SeqCst);
                self.state().clear_source();
                self.show_error(&Message::CaptureFailedTitle.text(), &error, false);
                self.show_popup(fallback_anchor);
            }
        }
    }

    /// Translates the current source text into the current target language.
    /// The first translation of a selection may switch the target when the text
    /// is already written in it, like the original does.
    pub fn begin_translation(&self, allow_target_switch: bool) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let request_id = self.request_serial.fetch_add(1, Ordering::SeqCst) + 1;
        let (source_text, target, api_key, use_free_api, cached) = {
            let state = self.state();
            (
                state.source_text.clone(),
                state.target_language().clone(),
                state.api_key.clone(),
                state.use_free_api,
                state.translation().map(str::to_owned),
            )
        };

        if source_text.trim().is_empty() {
            popup.set_loading(false);
            popup.set_has_result(false);
            popup.set_error_visible(false);
            popup.set_result_text("".into());
            return;
        }
        if api_key.trim().is_empty() {
            self.show_error(
                &Message::ApiKeyRequiredTitle.text(),
                &Message::EnterApiKeyToTranslate.text(),
                true,
            );
            return;
        }
        if let Some(translation) = cached {
            self.show_translation(&translation);
            return;
        }

        popup.set_error_visible(false);
        popup.set_has_result(false);
        popup.set_loading(true);

        let app = self.clone();
        thread::spawn(move || {
            let result = deepl::translate(&source_text, &target.code, &api_key, use_free_api);
            let _ = slint::invoke_from_event_loop(move || {
                app.finish_translation(request_id, &target, allow_target_switch, result);
            });
        });
    }

    fn finish_translation(
        &self,
        request_id: u64,
        target: &TargetLanguage,
        allow_target_switch: bool,
        result: Result<Translation, TranslateError>,
    ) {
        if self.request_serial.load(Ordering::SeqCst) != request_id {
            return;
        }
        match result {
            Ok(translation) => {
                if allow_target_switch
                    && let Some(source_language) = translation.detected_source_language.as_deref()
                    && languages::same_family(source_language, &target.code)
                    && let Some(preferences) = self.switch_target_away_from(source_language, target)
                {
                    save_preferences(&preferences);
                    self.refresh_language_ui();
                    self.begin_translation(false);
                    return;
                }
                self.state()
                    .store_translation(&target.code, translation.text.clone());
                self.show_translation(&translation.text);
            }
            Err(error) => {
                let presentation = error.presentation();
                self.show_error(
                    &presentation.title,
                    &presentation.description,
                    presentation.needs_settings,
                );
            }
        }
    }

    /// Makes the fallback for `source_language` the target. Returns the updated
    /// preferences when the target changed so the caller can save outside the lock.
    fn switch_target_away_from(
        &self,
        source_language: &str,
        target: &TargetLanguage,
    ) -> Option<Preferences> {
        let mut state = self.state();
        let fallback = state.fallback_target(source_language).code.clone();
        if fallback.eq_ignore_ascii_case(&target.code) {
            return None;
        }
        if state.add_suggested(&fallback) {
            Some(state.preferences())
        } else {
            None
        }
    }

    fn show_translation(&self, text: &str) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        popup.set_loading(false);
        popup.set_error_visible(false);
        popup.set_result_text(text.into());
        popup.set_has_result(true);
    }

    pub fn show_error(&self, title: &str, message: &str, needs_settings: bool) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        popup.set_loading(false);
        popup.set_has_result(false);
        popup.set_error_title(title.into());
        popup.set_error_message(message.into());
        popup.set_error_show_settings(needs_settings);
        popup.set_error_visible(true);
    }

    pub fn select_language(&self, code: &str) {
        let (changed, preferences) = {
            let mut state = self.state();
            let Some(code) = state
                .find_language(code)
                .map(|language| language.code.clone())
            else {
                return;
            };
            let changed = !state.target_language().code.eq_ignore_ascii_case(&code);
            state.add_suggested(&code);
            (changed, state.preferences())
        };
        save_preferences(&preferences);
        if let Some(popup) = self.popup.upgrade() {
            popup.set_language_search("".into());
        }
        self.refresh_language_ui();
        if changed {
            self.begin_translation(false);
        }
    }

    /// Enter in the search box picks the first language that matches.
    pub fn select_first_match(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let first_match = {
            let state = self.state();
            let (recommended, all) = state::language_items(&state, &popup.get_language_search());
            recommended.into_iter().chain(all).next()
        };
        if let Some(language) = first_match {
            popup.invoke_close_menu();
            self.select_language(&language.code);
        }
    }

    pub fn refresh_language_ui(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let (recommended, all, code, name) = {
            let state = self.state();
            let (recommended, all) = state::language_items(&state, &popup.get_language_search());
            let target = state.target_language();
            (
                recommended,
                all,
                target.code.clone(),
                target.display_name(state.language()).to_owned(),
            )
        };
        popup.set_recommended_languages(ModelRc::new(VecModel::from(recommended)));
        popup.set_all_languages(ModelRc::new(VecModel::from(all)));
        popup.set_selected_language_code(code.into());
        popup.set_selected_language_name(name.into());
    }

    pub fn copy_translation(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let Some(text) = self.state().translation().map(str::to_owned) else {
            return;
        };
        let Some(owner_window) = placement::native_window_handle(popup.window()) else {
            eprintln!("failed to copy translation: clipboard owner window is unavailable");
            return;
        };
        match platform::copy_text(owner_window, &text) {
            Ok(()) => self.hide_popup(),
            Err(error) => eprintln!("failed to copy translation: {error}"),
        }
    }

    pub fn replace_selection(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let Some(owner_window) = placement::native_window_handle(popup.window()) else {
            self.show_error(
                &Message::TranslateFailedTitle.text(),
                &Message::ClipboardUnavailable.text(),
                false,
            );
            return;
        };
        let request_id = self.request_serial.load(Ordering::SeqCst);
        let (source_window, translation, anchor) = {
            let state = self.state();
            let Some(translation) = state.translation().map(str::to_owned) else {
                return;
            };
            if state.source_window == 0 {
                return;
            }
            (state.source_window, translation, state.last_anchor)
        };

        self.hide_popup();
        let app = self.clone();
        thread::spawn(move || {
            if let Err(error) =
                platform::replace_selected_text(owner_window, source_window, &translation)
            {
                // Like the original, bring the popup back with the translation
                // and say briefly why replacing did not work.
                let _ = slint::invoke_from_event_loop(move || {
                    if app.request_serial.load(Ordering::SeqCst) != request_id {
                        return;
                    }
                    app.show_popup(anchor);
                    if let Some(popup) = app.popup.upgrade() {
                        popup.set_notification(error.into());
                    }
                });
            }
        });
    }

    /// Shows the popup from the tray, with the placeholder when nothing was selected.
    pub fn open_from_tray(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        if self.state().source_text.is_empty() {
            popup.set_error_visible(false);
            popup.set_result_text("".into());
        }
        self.show_popup(platform::current_anchor());
    }

    pub fn show_popup(&self, anchor: PopupAnchor) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        {
            let mut state = self.state();
            state.last_anchor = anchor;
            state.menu_shift = 0;
        }
        self.apply_theme();
        popup.set_menu_extra(0.0);
        popup.window().set_size(placement::popup_size());
        placement::position_popup(popup.window(), anchor);
        if let Err(error) = popup.show() {
            eprintln!("failed to show popup: {error}");
            return;
        }
        // Showing can move the window to a monitor with another scale factor,
        // which changes its physical size, so place it once more.
        placement::position_popup(popup.window(), anchor);
        placement::activate_window(popup.window());
        popup.invoke_reset_view();
        self.sync_watchers();
    }

    pub fn hide_popup(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        popup.invoke_reset_view();
        popup.set_menu_extra(0.0);
        let _ = popup.hide();
        self.sync_watchers();
    }

    pub fn close_popup_if_inactive(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        if popup.window().is_visible() && !placement::window_has_focus(popup.window()) {
            self.hide_popup();
        }
    }

    /// The language list may need more room than the card has. The window then
    /// grows with transparent space below the card and moves up if needed.
    pub fn fit_window_to_menu(&self) {
        let Some(popup) = self.popup.upgrade() else {
            return;
        };
        let window = popup.window();
        let scale_factor = window.scale_factor();
        let size = window.size().to_logical(scale_factor);
        let base_height = size.height - popup.get_menu_extra();
        let mut position = window.position();
        let work_area = placement::work_area_for_window(window);
        let fit = {
            let mut state = self.state();
            // Undo the upward shift of a previous opening first.
            position.y += std::mem::take(&mut state.menu_shift);
            let needed = if popup.get_menu_open() {
                popup.get_menu_bottom() - base_height
            } else {
                0.0
            };
            let fit = placement::fit_menu(needed, base_height, position.y, work_area, scale_factor);
            state.menu_shift = fit.shift;
            fit
        };
        position.y -= fit.shift;

        popup.set_menu_extra(fit.extra);
        window.set_position(position);
        window.set_size(LogicalSize::new(size.width, base_height + fit.extra));
    }

    /// Shows the app's own text and the language names in `language`.
    pub fn apply_interface_language(&self, language: Language) {
        i18n::set(language);
        self.state().set_language(language);
        if let Some(popup) = self.popup.upgrade() {
            popup.set_placeholder_text(Message::Placeholder.text().into());
        }
        self.refresh_language_ui();
    }

    pub fn open_settings(&self, anchor: PopupAnchor, message: Option<&str>) {
        let Some(settings_window) = self.settings.upgrade() else {
            return;
        };
        let (api_key, use_free_api, interface_language, startup_message) = {
            let state = self.state();
            (
                state.api_key.clone(),
                state.use_free_api,
                state.interface_language,
                state.startup_settings_message.clone(),
            )
        };
        let shown_message = message
            .map(str::to_owned)
            .or(startup_message)
            .unwrap_or_default();

        settings_window.set_api_key(api_key.into());
        settings_window.set_free_api(use_free_api);
        settings_window.set_interface_language(interface_language.index());
        settings_window.set_launch_at_startup(platform::launch_at_startup());
        settings_window.set_message(shown_message.into());
        self.apply_theme();
        if let Err(error) = settings_window.show() {
            eprintln!("failed to show settings window: {error}");
            return;
        }
        placement::center_in_work_area(settings_window.window(), anchor.work_area);
        placement::center_in_work_area(settings_window.window(), anchor.work_area);
        placement::activate_window(settings_window.window());
        settings_window.invoke_focus_key();
        self.sync_watchers();
    }

    pub fn hide_settings(&self) {
        if let Some(settings_window) = self.settings.upgrade() {
            let _ = settings_window.hide();
        }
        self.sync_watchers();
    }

    pub fn save_settings(
        &self,
        api_key: &str,
        free_api: bool,
        launch_at_startup: bool,
        interface_language: InterfaceLanguage,
    ) {
        let Some(settings_window) = self.settings.upgrade() else {
            return;
        };
        if api_key.is_empty() {
            settings_window.set_message(Message::EnterApiKey.text().into());
            return;
        }
        if !settings::is_valid_api_key(api_key) {
            settings_window.set_message(Message::ApiKeyInvalidChars.text().into());
            return;
        }

        let (previous, previous_api_key, candidate, credentials_changed) = {
            let state = self.state();
            let previous = state.preferences();
            let mut candidate = Preferences::new(
                free_api,
                previous.suggested_languages.clone(),
                previous.target_languages.clone(),
            );
            candidate.interface_language = interface_language;
            let credentials_changed = state.api_key != api_key || state.use_free_api != free_api;
            (
                previous,
                state.api_key.clone(),
                candidate,
                credentials_changed,
            )
        };

        if let Err(error) = candidate.save() {
            settings_window.set_message(error.into());
            return;
        }
        if api_key != previous_api_key
            && let Err(error) = settings::save_api_key(api_key)
        {
            let message = match previous.save() {
                Ok(()) => error,
                Err(rollback_error) => Message::RollbackFailed {
                    error,
                    rollback_error,
                }
                .text(),
            };
            settings_window.set_message(message.into());
            return;
        }
        if let Err(error) = platform::set_launch_at_startup(launch_at_startup) {
            let mut rollback_error = previous.save().err();
            if rollback_error.is_none()
                && api_key != previous_api_key
                && !previous_api_key.is_empty()
                && let Err(key_error) = settings::save_api_key(&previous_api_key)
            {
                rollback_error = Some(key_error);
            }
            let message = match rollback_error {
                None => error,
                Some(rollback_error) => Message::RollbackFailed {
                    error,
                    rollback_error,
                }
                .text(),
            };
            settings_window.set_message(message.into());
            return;
        }

        let (retranslate, anchor) = {
            let mut state = self.state();
            if credentials_changed {
                state.clear_translations();
            }
            state.api_key = api_key.to_owned();
            state.use_free_api = free_api;
            state.interface_language = interface_language;
            state.startup_settings_message = None;
            (
                !state.source_text.is_empty() && state.translation().is_none(),
                state.last_anchor,
            )
        };
        settings_window.set_message("".into());
        self.hide_settings();
        let language = interface_language.resolve();
        if language != i18n::current() {
            self.apply_interface_language(language);
        }
        if credentials_changed {
            self.refresh_target_languages();
        }

        if retranslate {
            self.show_popup(anchor);
            self.begin_translation(true);
        }
    }

    pub fn refresh_target_languages(&self) {
        let (api_key, use_free_api) = {
            let state = self.state();
            (state.api_key.clone(), state.use_free_api)
        };
        if api_key.trim().is_empty() {
            return;
        }

        let request_id = self.languages_serial.fetch_add(1, Ordering::SeqCst) + 1;
        let app = self.clone();
        thread::spawn(move || {
            let languages = match deepl::target_languages(&api_key, use_free_api) {
                Ok(languages) => languages,
                Err(error) => {
                    eprintln!("failed to retrieve DeepL target languages: {error}");
                    return;
                }
            };
            let _ = slint::invoke_from_event_loop(move || {
                if app.languages_serial.load(Ordering::SeqCst) != request_id {
                    return;
                }
                let preferences = {
                    let mut state = app.state();
                    if state.api_key != api_key || state.use_free_api != use_free_api {
                        return;
                    }
                    state.set_languages(languages);
                    state.preferences()
                };
                save_preferences(&preferences);
                app.refresh_language_ui();
            });
        });
    }

    /// Follows the Windows theme: the app theme for the windows and the taskbar
    /// theme for the tray icon.
    pub fn apply_theme(&self) {
        if let Some(tray) = self.tray.upgrade() {
            let dark_taskbar = platform::windows_system_dark_mode();
            // The tray menu belongs to the taskbar, so it follows the taskbar theme.
            platform::set_menu_dark_mode(dark_taskbar);
            if tray.get_dark_taskbar() != dark_taskbar {
                tray.set_dark_taskbar(dark_taskbar);
            }
            let icon_size = platform::small_icon_size();
            if tray.get_icon_size() != icon_size {
                tray.set_icon_size(icon_size);
            }
        }
        let dark_mode = platform::windows_app_dark_mode();
        if let Some(popup) = self.popup.upgrade()
            && popup.get_dark_mode() != dark_mode
        {
            popup.set_dark_mode(dark_mode);
        }
        if let Some(settings_window) = self.settings.upgrade()
            && settings_window.get_dark_mode() != dark_mode
        {
            settings_window.set_dark_mode(dark_mode);
        }
    }

    fn visible_windows(&self) -> (bool, bool) {
        let popup_visible = self
            .popup
            .upgrade()
            .is_some_and(|popup| popup.window().is_visible());
        let settings_visible = self
            .settings
            .upgrade()
            .is_some_and(|settings_window| settings_window.window().is_visible());
        (popup_visible, settings_visible)
    }

    /// Polls for outside clicks only while the popup is open. Once no window is
    /// shown, the memory the renderer keeps is released to the OS.
    fn sync_watchers(&self) {
        let (popup_visible, settings_visible) = self.visible_windows();

        if !popup_visible && !settings_visible {
            let app = self.clone();
            Timer::single_shot(TRIM_DELAY, move || {
                if app.visible_windows() == (false, false) {
                    platform::trim_working_set();
                }
            });
        }

        OUTSIDE_CLICK_TIMER.with(|timer| {
            if !popup_visible {
                timer.stop();
            } else if !timer.running() {
                // Fallback for when Windows refuses to give the popup focus: a
                // click outside the popup still closes it.
                let app = self.clone();
                let was_down = Cell::new(platform::left_button_down());
                timer.start(
                    TimerMode::Repeated,
                    OUTSIDE_CLICK_POLL_INTERVAL,
                    move || {
                        let is_down = platform::left_button_down();
                        if is_down
                            && !was_down.get()
                            && let Some(popup) = app.popup.upgrade()
                            && !placement::cursor_is_inside(popup.window())
                        {
                            app.hide_popup();
                        }
                        was_down.set(is_down);
                    },
                );
            }
        });
    }
}

fn save_preferences(preferences: &Preferences) {
    if let Err(error) = preferences.save() {
        eprintln!("failed to save preferences: {error}");
    }
}
