; 09_tray_main.ll -- System tray host (DeepLPopupTrayWindow, Shell_NotifyIconW,
; TaskbarCreated recovery, dark/light localized context menu, idle memory trim),
; AppController orchestration, and zero-CRT WinMainCRTStartup.

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

%struct.Point = type { i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.CaptureEvent = type { i32, ptr, ptr, %struct.PopupAnchor, [256 x i16] }
%struct.TranslateEvent = type { i32, i32, i32, i32, [16 x i8], ptr, [16 x i8], [256 x i16] }
%struct.LanguagesEvent = type { i32, i32, [256 x i8], i32, [256 x %struct.LangEntry] }
%struct.ReplaceEvent = type { %struct.PopupAnchor, [256 x i16] }

; External globals from 02_i18n_data.ll and 04_state_placement.ll
@s_dp_tray_tip = external constant [27 x i16]
@g_api_key = external global [256 x i8]
@g_use_free_api = external global i32
@g_ui_lang = external global i32
@g_iface_lang = external global i32
@g_languages = external global [256 x %struct.LangEntry]
@g_language_count = external global i32
@g_source_text_w = external global ptr
@g_source_window = external global ptr
@g_last_anchor = external global %struct.PopupAnchor
@g_startup_msg_w = external global [256 x i16]

; Runtime / i18n / JSON / Settings imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare void @dp_free(ptr)
declare i32 @str_len(ptr)
declare i32 @str_eq(ptr, ptr)
declare i32 @str_eq_icase(ptr, ptr)
declare i32 @str_copy(ptr, i32, ptr)
declare i32 @wstr_len(ptr)
declare i32 @wstr_copy(ptr, i32, ptr)
declare i32 @wstr_is_blank(ptr)
declare i32 @i18n_resolve(i32)
declare i32 @i18n_current()
declare void @i18n_set(i32)
declare ptr @ui_str_w(i32, i32)
declare ptr @msg_static_w(i32, i32)
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)

declare void @settings_load_file(ptr)
declare i32 @settings_save_file(ptr, ptr, i32)
declare i32 @settings_is_valid_api_key(ptr)
declare i32 @settings_load_api_key(ptr, i32, ptr, i32)
declare i32 @settings_save_api_key(ptr, ptr, i32)

; State imports
declare i32 @lang_same_family(ptr, ptr)
declare i32 @lang_find_index(ptr, i32, ptr)
declare void @state_init(ptr, ptr, ptr, i32, ptr)
declare void @state_set_language(i32)
declare void @state_set_languages(ptr, i32)
declare ptr @state_target_language()
declare i32 @state_add_suggested(ptr)
declare ptr @state_fallback_target(ptr)
declare void @state_clear_translations()
declare void @state_set_source(ptr, ptr)
declare void @state_clear_source()
declare ptr @state_get_translation()
declare void @state_store_translation(ptr, ptr)
declare void @state_snapshot_preferences(ptr)

; Platform & worker imports
declare i32 @plat_single_instance_acquire()
declare void @plat_enable_dpi()
declare i32 @plat_small_icon_size()
declare void @plat_current_anchor(ptr)
declare void @plat_trim_working_set()
declare i32 @plat_apps_dark_mode()
declare i32 @plat_system_dark_mode()
declare void @plat_set_menu_dark_mode(i32)
declare void @plat_watch_theme_changes()
declare i32 @plat_launch_at_startup()
declare i32 @plat_set_launch_at_startup(i32, ptr, i32)
declare i32 @plat_copy_text(ptr, ptr, ptr, i32)
declare i32 @plat_start_hotkey_listener(ptr, i32)
declare void @plat_stop_hotkey_listener()
declare void @worker_start_translate(i64, ptr, ptr, ptr, i32, i32)
declare void @worker_start_languages(i64, ptr, i32)
declare void @worker_start_replace(i64, ptr, ptr, ptr, ptr)

; Render / Popup / Settings UI imports
declare void @render_destroy()
declare i32 @popup_init(ptr)
declare ptr @popup_hwnd()
declare i32 @popup_is_visible()
declare void @popup_set_dark_mode(i32)
declare void @popup_refresh_languages()
declare void @popup_set_loading(i32)
declare void @popup_set_result(ptr, i32)
declare void @popup_set_error(ptr, ptr, i32)
declare void @popup_clear_error()
declare void @popup_set_toast(ptr)
declare void @popup_show(ptr)
declare void @popup_hide()
declare void @popup_detach_fonts()
declare i32 @settings_win_init(ptr)
declare i32 @settings_win_is_visible()
declare void @settings_win_set_dark_mode(i32)
declare void @settings_win_set_message(ptr)
declare void @settings_win_show(ptr, ptr, i32, i32, i32, ptr)
declare void @settings_win_hide()
declare void @settings_win_detach_fonts()

; Win32 imports
declare dllimport void @ExitProcess(i32)
declare dllimport ptr @GetModuleHandleW(ptr)
declare dllimport ptr @LoadImageW(ptr, ptr, i32, i32, i32, i32)
declare dllimport i32 @DestroyIcon(ptr)
declare dllimport i16 @RegisterClassW(ptr)
declare dllimport ptr @CreateWindowExW(i32, ptr, ptr, i32, i32, i32, i32, i32, ptr, ptr, ptr, ptr)
declare dllimport i32 @DestroyWindow(ptr)
declare dllimport i64 @DefWindowProcW(ptr, i32, i64, i64)
declare dllimport i32 @GetMessageW(ptr, ptr, i32, i32)
declare dllimport i32 @TranslateMessage(ptr)
declare dllimport i64 @DispatchMessageW(ptr)
declare dllimport i32 @PostMessageW(ptr, i32, i64, i64)
declare dllimport void @PostQuitMessage(i32)
declare dllimport i32 @RegisterWindowMessageW(ptr)
declare dllimport i32 @ChangeWindowMessageFilterEx(ptr, i32, i32, ptr)
declare dllimport i64 @SetTimer(ptr, i64, i32, ptr)
declare dllimport i32 @KillTimer(ptr, i64)
declare dllimport i32 @SetForegroundWindow(ptr)
declare dllimport i32 @GetCursorPos(ptr)
declare dllimport ptr @CreatePopupMenu()
declare dllimport i32 @AppendMenuW(ptr, i32, i64, ptr)
declare dllimport i32 @TrackPopupMenu(ptr, i32, i32, i32, i32, ptr, ptr)
declare dllimport i32 @DestroyMenu(ptr)
declare dllimport i32 @Shell_NotifyIconW(i32, ptr)

; ============================================================================
; Constants & Module State
; ============================================================================

@w_tray_class = private unnamed_addr constant [21 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 84, i16 114, i16 97, i16 121, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 0], align 2 ; "DeepLPopupTrayWindow"
@w_app_name = private unnamed_addr constant [12 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2 ; "DeepL Popup"
@w_taskbar_created = private unnamed_addr constant [15 x i16] [i16 84, i16 97, i16 115, i16 107, i16 98, i16 97, i16 114, i16 67, i16 114, i16 101, i16 97, i16 116, i16 101, i16 100, i16 0], align 2 ; "TaskbarCreated"

@g_hinst = internal global ptr null, align 8
@g_tray_hwnd = internal global ptr null, align 8
@g_taskbar_msg = internal global i32 0, align 4
@g_tray_shown = internal global i32 0, align 4
@g_tray_icon_sz = internal global i32 0, align 4
@g_icon_light = internal global ptr null, align 8
@g_icon_dark = internal global ptr null, align 8
@g_cur_tray_icon = internal global ptr null, align 8
@g_dark_taskbar = internal global i32 -1, align 4
@g_dark_app = internal global i32 -1, align 4

; Async request serial guards (UI thread owned)
@g_req_serial = internal global i64 0, align 8
@g_langs_serial = internal global i64 0, align 8

; Static scratch buffers in .bss (avoid large stack allocas -> zero __chkstk)
@g_nid = internal global [976 x i8] zeroinitializer, align 8
@g_prefs_cur = internal global %struct.Preferences zeroinitializer, align 4
@g_prefs_prev = internal global %struct.Preferences zeroinitializer, align 4
@g_prefs_cand = internal global %struct.Preferences zeroinitializer, align 4
@g_init_key = internal global [256 x i8] zeroinitializer, align 1
@g_init_msg = internal global [256 x i16] zeroinitializer, align 2
@g_init_anchor = internal global %struct.PopupAnchor zeroinitializer, align 4
@g_scratch_err = internal global [512 x i16] zeroinitializer, align 2
@g_scratch_rb = internal global [512 x i16] zeroinitializer, align 2
@g_scratch_msg = internal global [512 x i16] zeroinitializer, align 2
@g_prev_key = internal global [256 x i8] zeroinitializer, align 1

; ============================================================================
; Cross-thread Post Helper (called from 05_platform_http.ll)
; ============================================================================

define dso_local void @app_post_msg(i32 %kind, i64 %wp, i64 %lp) minsize optsize {
entry:
  %h = load ptr, ptr @g_tray_hwnd, align 8
  %ok = icmp ne ptr %h, null
  br i1 %ok, label %post, label %done
post:
  %msg = add i32 32768, %kind ; WM_APP + kind
  %r = call i32 @PostMessageW(ptr %h, i32 %msg, i64 %wp, i64 %lp)
  br label %done
done:
  ret void
}

; ============================================================================
; Tray Icon & Context Menu
; ============================================================================

define internal void @tray_reload_icons(i32 %sz) minsize optsize {
entry:
  %cur_sz = load i32, ptr @g_tray_icon_sz, align 4
  %same = icmp eq i32 %cur_sz, %sz
  br i1 %same, label %done, label %reload
reload:
  %old_l = load ptr, ptr @g_icon_light, align 8
  %old_d = load ptr, ptr @g_icon_dark, align 8
  %hl = icmp ne ptr %old_l, null
  br i1 %hl, label %del_l, label %chk_d
del_l:
  %r1 = call i32 @DestroyIcon(ptr %old_l)
  br label %chk_d
chk_d:
  %hd = icmp ne ptr %old_d, null
  br i1 %hd, label %del_d, label %load_new
del_d:
  %r2 = call i32 @DestroyIcon(ptr %old_d)
  br label %load_new
load_new:
  %hi = load ptr, ptr @g_hinst, align 8
  ; Resource 2 = tray-light.ico, Resource 3 = tray-dark.ico, IMAGE_ICON = 1
  %nl = call ptr @LoadImageW(ptr %hi, ptr inttoptr (i64 2 to ptr), i32 1, i32 %sz, i32 %sz, i32 0)
  %nd = call ptr @LoadImageW(ptr %hi, ptr inttoptr (i64 3 to ptr), i32 1, i32 %sz, i32 %sz, i32 0)
  store ptr %nl, ptr @g_icon_light, align 8
  store ptr %nd, ptr @g_icon_dark, align 8
  store i32 %sz, ptr @g_tray_icon_sz, align 4
  br label %done
done:
  ret void
}

define internal void @tray_fill_nid(ptr %icon) minsize optsize {
  %z = call ptr @memset(ptr @g_nid, i32 0, i64 976)
  ; NOTIFYICONDATAW: cbSize@0=976, hWnd@8, uID@16=1, uFlags@20=7(NIF_MESSAGE|NIF_ICON|NIF_TIP),
  ; uCallbackMessage@24=32780(WM_APP+12), hIcon@32, szTip@40
  store i32 976, ptr @g_nid, align 4
  %h = load ptr, ptr @g_tray_hwnd, align 8
  %p8 = getelementptr i8, ptr @g_nid, i64 8
  store ptr %h, ptr %p8, align 8
  %p16 = getelementptr i8, ptr @g_nid, i64 16
  store i32 1, ptr %p16, align 4
  %p20 = getelementptr i8, ptr @g_nid, i64 20
  store i32 7, ptr %p20, align 4
  %p24 = getelementptr i8, ptr @g_nid, i64 24
  store i32 32780, ptr %p24, align 4
  %p32 = getelementptr i8, ptr @g_nid, i64 32
  store ptr %icon, ptr %p32, align 8
  %p40 = getelementptr i8, ptr @g_nid, i64 40
  %c = call i32 @wstr_copy(ptr %p40, i32 128, ptr @s_dp_tray_tip)
  ret void
}

define internal void @tray_add() minsize optsize {
  %ico = load ptr, ptr @g_cur_tray_icon, align 8
  call void @tray_fill_nid(ptr %ico)
  %r = call i32 @Shell_NotifyIconW(i32 0, ptr @g_nid) ; NIM_ADD
  %ok = icmp ne i32 %r, 0
  %v = zext i1 %ok to i32
  store i32 %v, ptr @g_tray_shown, align 4
  ret void
}

define internal void @tray_modify() minsize optsize {
entry:
  %sh = load i32, ptr @g_tray_shown, align 4
  %is_sh = icmp ne i32 %sh, 0
  br i1 %is_sh, label %do_mod, label %done
do_mod:
  %ico = load ptr, ptr @g_cur_tray_icon, align 8
  call void @tray_fill_nid(ptr %ico)
  %r = call i32 @Shell_NotifyIconW(i32 1, ptr @g_nid) ; NIM_MODIFY
  br label %done
done:
  ret void
}

define internal void @tray_remove() minsize optsize {
entry:
  %sh = load i32, ptr @g_tray_shown, align 4
  %is_sh = icmp ne i32 %sh, 0
  br i1 %is_sh, label %do_rem, label %done
do_rem:
  call void @tray_fill_nid(ptr null)
  %r = call i32 @Shell_NotifyIconW(i32 2, ptr @g_nid) ; NIM_DELETE
  store i32 0, ptr @g_tray_shown, align 4
  br label %done
done:
  ret void
}

define internal void @tray_show_menu() minsize optsize {
entry:
  %pt = alloca %struct.Point, align 4
  %anc = alloca %struct.PopupAnchor, align 4
  %th = load ptr, ptr @g_tray_hwnd, align 8
  %dark_tb = call i32 @plat_system_dark_mode()
  call void @plat_set_menu_dark_mode(i32 %dark_tb)

  %menu = call ptr @CreatePopupMenu()
  %ok = icmp ne ptr %menu, null
  br i1 %ok, label %build, label %done
build:
  %lang = call i32 @i18n_current()
  %w_open = call ptr @ui_str_w(i32 24, i32 %lang) ; "Open"
  %w_set = call ptr @ui_str_w(i32 3, i32 %lang)   ; "Settings"
  %w_quit = call ptr @ui_str_w(i32 25, i32 %lang) ; "Quit"
  ; MF_STRING = 0, MF_SEPARATOR = 2048
  %a1 = call i32 @AppendMenuW(ptr %menu, i32 0, i64 1001, ptr %w_open)
  %a2 = call i32 @AppendMenuW(ptr %menu, i32 0, i64 1002, ptr %w_set)
  %a3 = call i32 @AppendMenuW(ptr %menu, i32 2048, i64 0, ptr null)
  %a4 = call i32 @AppendMenuW(ptr %menu, i32 0, i64 1003, ptr %w_quit)

  %gc = call i32 @GetCursorPos(ptr %pt)
  %px = load i32, ptr %pt, align 4
  %pyp = getelementptr %struct.Point, ptr %pt, i64 0, i32 1
  %py = load i32, ptr %pyp, align 4
  %fg = call i32 @SetForegroundWindow(ptr %th)
  ; TPM_RETURNCMD(256) | TPM_BOTTOMALIGN(32) | TPM_RIGHTBUTTON(2) = 290
  %cmd = call i32 @TrackPopupMenu(ptr %menu, i32 290, i32 %px, i32 %py, i32 0, ptr %th, ptr null)
  %pm = call i32 @PostMessageW(ptr %th, i32 0, i64 0, i64 0) ; WM_NULL
  %dm = call i32 @DestroyMenu(ptr %menu)

  switch i32 %cmd, label %done [
    i32 1001, label %do_open
    i32 1002, label %do_settings
    i32 1003, label %do_quit
  ]
do_open:
  call void @app_open_from_tray()
  ret void
do_settings:
  call void @app_hide_popup()
  call void @plat_current_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  ret void
do_quit:
  call void @PostQuitMessage(i32 0)
  ret void
done:
  ret void
}

; ============================================================================
; AppController Logic (exact parity with src/app.rs)
; ============================================================================

define internal void @app_save_preferences_silent() minsize optsize {
  call void @state_snapshot_preferences(ptr @g_prefs_cur)
  %ok = call i32 @settings_save_file(ptr @g_prefs_cur, ptr @g_scratch_err, i32 512)
  ret void
}

define internal void @app_schedule_trim_if_idle() minsize optsize {
entry:
  %pv = call i32 @popup_is_visible()
  %sv = call i32 @settings_win_is_visible()
  %any = or i32 %pv, %sv
  %idle = icmp eq i32 %any, 0
  %th = load ptr, ptr @g_tray_hwnd, align 8
  %has_th = icmp ne ptr %th, null
  %do_arm = and i1 %idle, %has_th
  br i1 %do_arm, label %arm, label %cancel
arm:
  %st = call i64 @SetTimer(ptr %th, i64 1, i32 500, ptr null)
  ret void
cancel:
  br i1 %has_th, label %kill, label %done
kill:
  %kt = call i32 @KillTimer(ptr %th, i64 1)
  br label %done
done:
  ret void
}

define internal void @app_apply_theme() minsize optsize {
entry:
  %dark_tb = call i32 @plat_system_dark_mode()
  call void @plat_set_menu_dark_mode(i32 %dark_tb)
  %sz = call i32 @plat_small_icon_size()
  %old_sz = load i32, ptr @g_tray_icon_sz, align 4
  call void @tray_reload_icons(i32 %sz)
  %is_dtb = icmp ne i32 %dark_tb, 0
  %il = load ptr, ptr @g_icon_light, align 8
  %id = load ptr, ptr @g_icon_dark, align 8
  %pick = select i1 %is_dtb, ptr %id, ptr %il
  store ptr %pick, ptr @g_cur_tray_icon, align 8

  %old_dtb = load i32, ptr @g_dark_taskbar, align 4
  %chg_tb = icmp ne i32 %dark_tb, %old_dtb
  %chg_sz = icmp ne i32 %sz, %old_sz
  %need_mod = or i1 %chg_tb, %chg_sz
  store i32 %dark_tb, ptr @g_dark_taskbar, align 4
  br i1 %need_mod, label %mod_tray, label %chk_app
mod_tray:
  call void @tray_modify()
  br label %chk_app
chk_app:
  %dark_app = call i32 @plat_apps_dark_mode()
  %old_da = load i32, ptr @g_dark_app, align 4
  %chg_app = icmp ne i32 %dark_app, %old_da
  br i1 %chg_app, label %upd_wins, label %done
upd_wins:
  store i32 %dark_app, ptr @g_dark_app, align 4
  call void @popup_set_dark_mode(i32 %dark_app)
  call void @settings_win_set_dark_mode(i32 %dark_app)
  br label %done
done:
  ret void
}

define internal void @app_show_popup(ptr %anchor) minsize optsize {
  %m = call ptr @memcpy(ptr @g_last_anchor, ptr %anchor, i64 28)
  call void @app_apply_theme()
  call void @popup_show(ptr %anchor)
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_hide_popup() minsize optsize {
  call void @popup_hide()
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_open_settings(ptr %anchor, ptr %msg_w) minsize optsize {
entry:
  %has_m = icmp ne ptr %msg_w, null
  br i1 %has_m, label %use_m, label %chk_startup
use_m:
  br label %show
chk_startup:
  %sm0 = load i16, ptr @g_startup_msg_w, align 2
  %has_sm = icmp ne i16 %sm0, 0
  %pick_sm = select i1 %has_sm, ptr @g_startup_msg_w, ptr null
  br label %show
show:
  %shown = phi ptr [ %msg_w, %use_m ], [ %pick_sm, %chk_startup ]
  %free = load i32, ptr @g_use_free_api, align 4
  %iface = load i32, ptr @g_iface_lang, align 4
  %launch = call i32 @plat_launch_at_startup()
  call void @app_apply_theme()
  call void @settings_win_show(ptr %anchor, ptr @g_api_key, i32 %free, i32 %launch, i32 %iface, ptr %shown)
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_hide_settings() minsize optsize {
  call void @settings_win_hide()
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_open_from_tray() minsize optsize {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  %src = load ptr, ptr @g_source_text_w, align 8
  %no_src = icmp eq ptr %src, null
  br i1 %no_src, label %reset_empty, label %show
reset_empty:
  call void @popup_clear_error()
  call void @popup_set_result(ptr null, i32 0)
  br label %show
show:
  call void @plat_current_anchor(ptr %anc)
  call void @app_show_popup(ptr %anc)
  ret void
}

define internal void @app_begin_translation(i32 %allow_switch) minsize optsize {
entry:
  %s0 = load i64, ptr @g_req_serial, align 8
  %serial = add i64 %s0, 1
  store i64 %serial, ptr @g_req_serial, align 8

  %src = load ptr, ptr @g_source_text_w, align 8
  %src_bl = call i32 @wstr_is_blank(ptr %src)
  %is_bl = icmp ne i32 %src_bl, 0
  br i1 %is_bl, label %empty_src, label %chk_key

empty_src:
  call void @popup_set_result(ptr null, i32 0)
  ret void

chk_key:
  %klen = call i32 @str_len(ptr @g_api_key)
  %no_key = icmp eq i32 %klen, 0
  br i1 %no_key, label %err_no_key, label %chk_cache

err_no_key:
  %l0 = call i32 @i18n_current()
  %t0 = call ptr @msg_static_w(i32 4, i32 %l0)  ; ApiKeyRequiredTitle
  %d0 = call ptr @msg_static_w(i32 13, i32 %l0) ; EnterApiKeyToTranslate
  call void @popup_set_error(ptr %t0, ptr %d0, i32 1)
  ret void

chk_cache:
  %cached = call ptr @state_get_translation()
  %has_c = icmp ne ptr %cached, null
  br i1 %has_c, label %use_cache, label %start_worker

use_cache:
  call void @popup_set_result(ptr %cached, i32 1)
  ret void

start_worker:
  call void @popup_set_loading(i32 1)
  %tgt = call ptr @state_target_language()
  %tcode = getelementptr %struct.LangEntry, ptr %tgt, i32 0, i32 0
  %free = load i32, ptr @g_use_free_api, align 4
  call void @worker_start_translate(i64 %serial, ptr %src, ptr %tcode, ptr @g_api_key, i32 %free, i32 %allow_switch)
  ret void
}

define internal void @app_refresh_target_languages() minsize optsize {
entry:
  %klen = call i32 @str_len(ptr @g_api_key)
  %empty = icmp eq i32 %klen, 0
  br i1 %empty, label %done, label %start
start:
  %s0 = load i64, ptr @g_langs_serial, align 8
  %serial = add i64 %s0, 1
  store i64 %serial, ptr @g_langs_serial, align 8
  %free = load i32, ptr @g_use_free_api, align 4
  call void @worker_start_languages(i64 %serial, ptr @g_api_key, i32 %free)
  br label %done
done:
  ret void
}

define internal void @app_handle_capture(ptr %ev) minsize optsize {
entry:
  %okp = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 0
  %txtp = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 1
  %hwndp = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 2
  %ancp = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 3
  %errp = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 4
  %ok = load i32, ptr %okp, align 4
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %cap_ok, label %cap_err

cap_ok:
  %txt = load ptr, ptr %txtp, align 8
  %src_h = load ptr, ptr %hwndp, align 8
  call void @state_set_source(ptr %txt, ptr %src_h) ; takes ownership of txt
  call void @popup_set_result(ptr null, i32 0)
  %klen = call i32 @str_len(ptr @g_api_key)
  %no_key = icmp eq i32 %klen, 0
  br i1 %no_key, label %open_set, label %show_tr

open_set:
  call void @app_hide_popup()
  %l0 = call i32 @i18n_current()
  %m0 = call ptr @msg_static_w(i32 13, i32 %l0) ; EnterApiKeyToTranslate
  call void @app_open_settings(ptr %ancp, ptr %m0)
  call void @dp_free(ptr %ev)
  ret void

show_tr:
  call void @app_show_popup(ptr %ancp)
  call void @app_begin_translation(i32 1)
  call void @dp_free(ptr %ev)
  ret void

cap_err:
  %s0 = load i64, ptr @g_req_serial, align 8
  %s1 = add i64 %s0, 1
  store i64 %s1, ptr @g_req_serial, align 8
  call void @state_clear_source()
  %l1 = call i32 @i18n_current()
  %t1 = call ptr @msg_static_w(i32 3, i32 %l1) ; CaptureFailedTitle
  call void @popup_set_error(ptr %t1, ptr %errp, i32 0)
  call void @app_show_popup(ptr %ancp)
  call void @dp_free(ptr %ev)
  ret void
}

define internal void @app_handle_translate_done(i64 %serial, ptr %ev) minsize optsize {
entry:
  %cur = load i64, ptr @g_req_serial, align 8
  %stale = icmp ne i64 %serial, %cur
  %txtp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 5
  %txt = load ptr, ptr %txtp, align 8
  br i1 %stale, label %drop_all, label %check_ok

drop_all:
  call void @dp_free(ptr %txt)
  call void @dp_free(ptr %ev)
  ret void

check_ok:
  %okp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 0
  %ok = load i32, ptr %okp, align 4
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %tr_ok, label %tr_err

tr_ok:
  %swp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 3
  %tgtp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 4
  %detp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 6
  %sw = load i32, ptr %swp, align 4
  %allow_sw = icmp ne i32 %sw, 0
  %d0 = load i8, ptr %detp, align 1
  %has_det = icmp ne i8 %d0, 0
  %try_sw = and i1 %allow_sw, %has_det
  br i1 %try_sw, label %chk_same_fam, label %commit_tr

chk_same_fam:
  %sf = call i32 @lang_same_family(ptr %detp, ptr %tgtp)
  %is_sf = icmp ne i32 %sf, 0
  br i1 %is_sf, label %try_fallback, label %commit_tr

try_fallback:
  %fb = call ptr @state_fallback_target(ptr %detp)
  %fb_code = getelementptr %struct.LangEntry, ptr %fb, i32 0, i32 0
  %same_tgt = call i32 @str_eq_icase(ptr %fb_code, ptr %tgtp)
  %is_diff = icmp eq i32 %same_tgt, 0
  br i1 %is_diff, label %do_switch, label %commit_tr

do_switch:
  %added = call i32 @state_add_suggested(ptr %fb_code)
  %is_add = icmp ne i32 %added, 0
  br i1 %is_add, label %retranslate, label %commit_tr

retranslate:
  call void @app_save_preferences_silent()
  call void @popup_refresh_languages()
  call void @dp_free(ptr %txt)
  call void @dp_free(ptr %ev)
  call void @app_begin_translation(i32 0)
  ret void

commit_tr:
  call void @state_store_translation(ptr %tgtp, ptr %txt) ; takes ownership of txt
  call void @popup_set_result(ptr %txt, i32 1)
  call void @dp_free(ptr %ev)
  ret void

tr_err:
  ; Format error presentation (exact parity with TranslateError::presentation)
  %kp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 1
  %stp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 2
  %detwp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 7
  %kind = load i32, ptr %kp, align 4
  %status = load i32, ptr %stp, align 4
  %lang = call i32 @i18n_current()

  switch i32 %kind, label %err_inv [
    i32 1, label %err_empty
    i32 2, label %err_big
    i32 3, label %err_key
    i32 4, label %err_req
    i32 5, label %err_api
  ]
err_empty:
  %t_e = call ptr @msg_static_w(i32 0, i32 %lang) ; TranslateFailedTitle
  %m_e = call ptr @msg_static_w(i32 6, i32 %lang) ; NoSelectedText
  call void @popup_set_error(ptr %t_e, ptr %m_e, i32 0)
  br label %drop_all
err_big:
  %t_b = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_b = call ptr @msg_static_w(i32 7, i32 %lang) ; TextTooLong
  call void @popup_set_error(ptr %t_b, ptr %m_b, i32 0)
  br label %drop_all
err_key:
  %t_k = call ptr @msg_static_w(i32 1, i32 %lang) ; CheckApiKeyTitle
  %m_k = call ptr @msg_static_w(i32 8, i32 %lang) ; InvalidApiKey
  call void @popup_set_error(ptr %t_k, ptr %m_k, i32 1)
  br label %drop_all
err_req:
  %t_r = call ptr @msg_static_w(i32 0, i32 %lang)
  %fm_r = call i32 @msg_format_w(i32 30, i32 %lang, ptr %detwp, ptr null, i32 0, ptr @g_scratch_msg, i32 512)
  call void @popup_set_error(ptr %t_r, ptr @g_scratch_msg, i32 0)
  br label %drop_all
err_api:
  %is_401 = icmp eq i32 %status, 401
  %is_403 = icmp eq i32 %status, 403
  %is_auth = or i1 %is_401, %is_403
  br i1 %is_auth, label %err_key, label %chk_429
chk_429:
  %is_429 = icmp eq i32 %status, 429
  br i1 %is_429, label %api_429, label %chk_456
api_429:
  %t_429 = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_429 = call ptr @msg_static_w(i32 9, i32 %lang) ; TooManyRequests
  call void @popup_set_error(ptr %t_429, ptr %m_429, i32 0)
  br label %drop_all
chk_456:
  %is_456 = icmp eq i32 %status, 456
  br i1 %is_456, label %api_456, label %api_other
api_456:
  %t_456 = call ptr @msg_static_w(i32 2, i32 %lang) ; QuotaReachedTitle
  %m_456 = call ptr @msg_static_w(i32 10, i32 %lang) ; QuotaExceeded
  call void @popup_set_error(ptr %t_456, ptr %m_456, i32 0)
  br label %drop_all
api_other:
  %t_o = call ptr @msg_static_w(i32 0, i32 %lang)
  %fm_o = call i32 @msg_format_w(i32 31, i32 %lang, ptr %detwp, ptr null, i32 %status, ptr @g_scratch_msg, i32 512)
  call void @popup_set_error(ptr %t_o, ptr @g_scratch_msg, i32 0)
  br label %drop_all
err_inv:
  %t_i = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_i = call ptr @msg_static_w(i32 11, i32 %lang) ; UnreadableResponse
  call void @popup_set_error(ptr %t_i, ptr %m_i, i32 0)
  br label %drop_all
}

define internal void @app_handle_languages_done(i64 %serial, ptr %ev) minsize optsize {
entry:
  %cur = load i64, ptr @g_langs_serial, align 8
  %stale = icmp ne i64 %serial, %cur
  br i1 %stale, label %free_ev, label %chk_creds
chk_creds:
  %efree_p = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 1
  %ekey_p = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 2
  %ecnt_p = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 3
  %elangs_p = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 4
  %efree = load i32, ptr %efree_p, align 4
  %cfree = load i32, ptr @g_use_free_api, align 4
  %same_f = icmp eq i32 %efree, %cfree
  %same_k_i = call i32 @str_eq(ptr %ekey_p, ptr @g_api_key)
  %same_k = icmp ne i32 %same_k_i, 0
  %match = and i1 %same_f, %same_k
  br i1 %match, label %apply, label %free_ev
apply:
  %cnt = load i32, ptr %ecnt_p, align 4
  call void @state_set_languages(ptr %elangs_p, i32 %cnt)
  call void @app_save_preferences_silent()
  call void @popup_refresh_languages()
  br label %free_ev
free_ev:
  call void @dp_free(ptr %ev)
  ret void
}

define internal void @app_handle_replace_done(i64 %serial, ptr %ev) minsize optsize {
entry:
  %cur = load i64, ptr @g_req_serial, align 8
  %stale = icmp ne i64 %serial, %cur
  br i1 %stale, label %free_ev, label %show_toast
show_toast:
  %ancp = getelementptr %struct.ReplaceEvent, ptr %ev, i32 0, i32 0
  %errp = getelementptr %struct.ReplaceEvent, ptr %ev, i32 0, i32 1
  call void @app_show_popup(ptr %ancp)
  call void @popup_set_toast(ptr %errp)
  br label %free_ev
free_ev:
  call void @dp_free(ptr %ev)
  ret void
}

; ============================================================================
; UI Callbacks (invoked by 07_popup.ll and 08_settings.ll)
; ============================================================================

define dso_local void @app_on_popup_hide() minsize optsize {
  call void @app_hide_popup()
  ret void
}

define dso_local void @app_on_popup_settings() minsize optsize {
  %anc = alloca %struct.PopupAnchor, align 4
  call void @app_hide_popup()
  call void @plat_current_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  ret void
}

define dso_local void @app_on_popup_language_selected(ptr %code_u8) minsize optsize {
entry:
  %lcnt = load i32, ptr @g_language_count, align 4
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %code_u8)
  %found = icmp sge i32 %idx, 0
  br i1 %found, label %apply, label %done
apply:
  %cur = call ptr @state_target_language()
  %cur_code = getelementptr %struct.LangEntry, ptr %cur, i32 0, i32 0
  %same = call i32 @str_eq_icase(ptr %cur_code, ptr %code_u8)
  %changed = icmp eq i32 %same, 0
  %add = call i32 @state_add_suggested(ptr %code_u8)
  call void @app_save_preferences_silent()
  call void @popup_refresh_languages()
  br i1 %changed, label %retrans, label %done
retrans:
  call void @app_begin_translation(i32 0)
  br label %done
done:
  ret void
}

define dso_local void @app_on_popup_copy() minsize optsize {
entry:
  %txt = call ptr @state_get_translation()
  %has = icmp ne ptr %txt, null
  br i1 %has, label %do_copy, label %done
do_copy:
  %own = call ptr @popup_hwnd()
  %ok = call i32 @plat_copy_text(ptr %own, ptr %txt, ptr @g_scratch_err, i32 512)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %hide, label %done
hide:
  call void @app_hide_popup()
  br label %done
done:
  ret void
}

define dso_local void @app_on_popup_replace() minsize optsize {
entry:
  %txt = call ptr @state_get_translation()
  %src_w = load ptr, ptr @g_source_window, align 8
  %has_t = icmp ne ptr %txt, null
  %has_w = icmp ne ptr %src_w, null
  %ok = and i1 %has_t, %has_w
  br i1 %ok, label %do_rep, label %done
do_rep:
  %own = call ptr @popup_hwnd()
  %ser = load i64, ptr @g_req_serial, align 8
  call void @app_hide_popup()
  call void @worker_start_replace(i64 %ser, ptr %own, ptr %src_w, ptr @g_last_anchor, ptr %txt)
  br label %done
done:
  ret void
}

define dso_local void @app_on_popup_retry() minsize optsize {
  call void @app_begin_translation(i32 0)
  ret void
}

define dso_local void @app_on_settings_cancel() minsize optsize {
  call void @app_hide_settings()
  ret void
}

define dso_local void @app_on_settings_save(ptr %api_key_u8, i32 %free_api, i32 %launch_startup, i32 %iface_idx) minsize optsize {
entry:
  %lang = call i32 @i18n_current()
  %klen = call i32 @str_len(ptr %api_key_u8)
  %empty = icmp eq i32 %klen, 0
  br i1 %empty, label %err_empty, label %chk_chars
err_empty:
  %m0 = call ptr @msg_static_w(i32 14, i32 %lang) ; EnterApiKey
  call void @settings_win_set_message(ptr %m0)
  ret void
chk_chars:
  %valid = call i32 @settings_is_valid_api_key(ptr %api_key_u8)
  %is_v = icmp ne i32 %valid, 0
  br i1 %is_v, label %prep_save, label %err_chars
err_chars:
  %m1 = call ptr @msg_static_w(i32 15, i32 %lang) ; ApiKeyInvalidChars
  call void @settings_win_set_message(ptr %m1)
  ret void

prep_save:
  call void @state_snapshot_preferences(ptr @g_prefs_prev)
  %m_cp = call ptr @memcpy(ptr @g_prefs_cand, ptr @g_prefs_prev, i64 53360) ; sizeof(Preferences) <= 53360
  ; Update candidate.use_free_api (field 0) and interface_language (field 1)
  %cfp = getelementptr %struct.Preferences, ptr @g_prefs_cand, i32 0, i32 0
  %cip = getelementptr %struct.Preferences, ptr @g_prefs_cand, i32 0, i32 1
  store i32 %free_api, ptr %cfp, align 4
  store i32 %iface_idx, ptr %cip, align 4

  %pk_c = call i32 @str_copy(ptr @g_prev_key, i32 256, ptr @g_api_key)
  %key_same_i = call i32 @str_eq(ptr @g_prev_key, ptr %api_key_u8)
  %key_changed = icmp eq i32 %key_same_i, 0
  %old_free = load i32, ptr @g_use_free_api, align 4
  %free_changed = icmp ne i32 %old_free, %free_api
  %creds_changed = or i1 %key_changed, %free_changed

  ; Step 1: Save settings.json
  %s1 = call i32 @settings_save_file(ptr @g_prefs_cand, ptr @g_scratch_err, i32 512)
  %s1_ok = icmp ne i32 %s1, 0
  br i1 %s1_ok, label %step2_key, label %fail_plain

step2_key:
  br i1 %key_changed, label %save_key, label %step3_startup
save_key:
  %s2 = call i32 @settings_save_api_key(ptr %api_key_u8, ptr @g_scratch_err, i32 512)
  %s2_ok = icmp ne i32 %s2, 0
  br i1 %s2_ok, label %step3_startup, label %rb_step2
rb_step2:
  %rb2 = call i32 @settings_save_file(ptr @g_prefs_prev, ptr @g_scratch_rb, i32 512)
  %rb2_ok = icmp ne i32 %rb2, 0
  br i1 %rb2_ok, label %fail_plain, label %fail_rb

step3_startup:
  %s3 = call i32 @plat_set_launch_at_startup(i32 %launch_startup, ptr @g_scratch_err, i32 512)
  %s3_ok = icmp ne i32 %s3, 0
  br i1 %s3_ok, label %commit, label %rb_step3
rb_step3:
  %rb3a = call i32 @settings_save_file(ptr @g_prefs_prev, ptr @g_scratch_rb, i32 512)
  %rb3a_ok = icmp ne i32 %rb3a, 0
  br i1 %rb3a_ok, label %rb_step3_key, label %fail_rb
rb_step3_key:
  %pk_len = call i32 @str_len(ptr @g_prev_key)
  %had_pk = icmp sgt i32 %pk_len, 0
  %need_k_rb = and i1 %key_changed, %had_pk
  br i1 %need_k_rb, label %do_k_rb, label %fail_plain
do_k_rb:
  %rb3b = call i32 @settings_save_api_key(ptr @g_prev_key, ptr @g_scratch_rb, i32 512)
  %rb3b_ok = icmp ne i32 %rb3b, 0
  br i1 %rb3b_ok, label %fail_plain, label %fail_rb

fail_plain:
  call void @settings_win_set_message(ptr @g_scratch_err)
  ret void
fail_rb:
  %fmr = call i32 @msg_format_w(i32 32, i32 %lang, ptr @g_scratch_err, ptr @g_scratch_rb, i32 0, ptr @g_scratch_msg, i32 512)
  call void @settings_win_set_message(ptr @g_scratch_msg)
  ret void

commit:
  br i1 %creds_changed, label %clr_cache, label %store_state
clr_cache:
  call void @state_clear_translations()
  br label %store_state
store_state:
  %ck = call i32 @str_copy(ptr @g_api_key, i32 256, ptr %api_key_u8)
  store i32 %free_api, ptr @g_use_free_api, align 4
  store i32 %iface_idx, ptr @g_iface_lang, align 4
  store i16 0, ptr @g_startup_msg_w, align 2

  call void @settings_win_set_message(ptr null)
  call void @app_hide_settings()

  %new_lang = call i32 @i18n_resolve(i32 %iface_idx)
  %cur_lang = call i32 @i18n_current()
  %lang_chg = icmp ne i32 %new_lang, %cur_lang
  br i1 %lang_chg, label %apply_lang, label %after_lang
apply_lang:
  call void @i18n_set(i32 %new_lang)
  call void @state_set_language(i32 %new_lang)
  call void @popup_refresh_languages()
  br label %after_lang

after_lang:
  br i1 %creds_changed, label %ref_langs, label %chk_retrans
ref_langs:
  call void @app_refresh_target_languages()
  br label %chk_retrans

chk_retrans:
  %src = load ptr, ptr @g_source_text_w, align 8
  %has_src = icmp ne ptr %src, null
  %tr_c = call ptr @state_get_translation()
  %no_tr = icmp eq ptr %tr_c, null
  %retrans = and i1 %has_src, %no_tr
  br i1 %retrans, label %do_retrans, label %done
do_retrans:
  call void @app_show_popup(ptr @g_last_anchor)
  call void @app_begin_translation(i32 1)
  br label %done
done:
  ret void
}

; ============================================================================
; Tray Host Window Procedure
; ============================================================================

define internal i64 @tray_wnd_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) minsize optsize {
entry:
  %tbm = load i32, ptr @g_taskbar_msg, align 4
  %has_tbm = icmp ne i32 %tbm, 0
  %is_tbm = icmp eq i32 %msg, %tbm
  %recreate = and i1 %has_tbm, %is_tbm
  br i1 %recreate, label %on_taskbar, label %dispatch

on_taskbar:
  store i32 0, ptr @g_tray_shown, align 4
  call void @tray_add()
  ret i64 0

dispatch:
  switch i32 %msg, label %def [
    i32 32769, label %on_theme
    i32 26,    label %on_theme ; WM_SETTINGCHANGE
    i32 32770, label %on_capture
    i32 32771, label %on_translate
    i32 32772, label %on_languages
    i32 32773, label %on_replace
    i32 32780, label %on_tray_cb
    i32 275,   label %on_timer
    i32 2,     label %on_destroy
  ]

on_theme:
  call void @app_apply_theme()
  ret i64 0

on_capture:
  %cev = inttoptr i64 %lp to ptr
  call void @app_handle_capture(ptr %cev)
  ret i64 0

on_translate:
  %tev = inttoptr i64 %lp to ptr
  call void @app_handle_translate_done(i64 %wp, ptr %tev)
  ret i64 0

on_languages:
  %lev = inttoptr i64 %lp to ptr
  call void @app_handle_languages_done(i64 %wp, ptr %lev)
  ret i64 0

on_replace:
  %rev = inttoptr i64 %lp to ptr
  call void @app_handle_replace_done(i64 %wp, ptr %rev)
  ret i64 0

on_tray_cb:
  %ev_lo = and i64 %lp, 65535
  %is_l = icmp eq i64 %ev_lo, 514 ; WM_LBUTTONUP
  %is_r = icmp eq i64 %ev_lo, 517 ; WM_RBUTTONUP
  %is_c = icmp eq i64 %ev_lo, 123 ; WM_CONTEXTMENU
  %lr = or i1 %is_l, %is_r
  %show_m = or i1 %lr, %is_c
  br i1 %show_m, label %open_menu, label %ret0
open_menu:
  call void @tray_show_menu()
  ret i64 0

on_timer:
  %is_trim = icmp eq i64 %wp, 1
  br i1 %is_trim, label %do_trim, label %ret0
do_trim:
  %kt = call i32 @KillTimer(ptr %hwnd, i64 1)
  %pv = call i32 @popup_is_visible()
  %sv = call i32 @settings_win_is_visible()
  %any = or i32 %pv, %sv
  %still_idle = icmp eq i32 %any, 0
  br i1 %still_idle, label %free_idle, label %ret0
free_idle:
  call void @popup_detach_fonts()
  call void @settings_win_detach_fonts()
  call void @render_destroy()
  call void @plat_trim_working_set()
  ret i64 0

on_destroy:
  call void @PostQuitMessage(i32 0)
  ret i64 0

ret0:
  ret i64 0
def:
  %dr = call i64 @DefWindowProcW(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %dr
}

; ============================================================================
; Zero-CRT Windows Entry Point
; ============================================================================

define dso_local void @WinMainCRTStartup() minsize optsize {
entry:
  %wc = alloca [72 x i8], align 8
  %msg = alloca [48 x i8], align 8
  %hanc = alloca %struct.PopupAnchor, align 4

  call void @plat_enable_dpi()

  %si = call i32 @plat_single_instance_acquire()
  %is_dup = icmp eq i32 %si, 0
  br i1 %is_dup, label %exit_ok, label %chk_si_err
chk_si_err:
  %si_fail = icmp slt i32 %si, 0
  br i1 %si_fail, label %exit_err, label %load_cfg

load_cfg:
  call void @settings_load_file(ptr @g_prefs_cur)
  %ifp = getelementptr %struct.Preferences, ptr @g_prefs_cur, i32 0, i32 1
  %iface = load i32, ptr %ifp, align 4
  %lang = call i32 @i18n_resolve(i32 %iface)
  call void @i18n_set(i32 %lang)

  %k_ok = call i32 @settings_load_api_key(ptr @g_init_key, i32 256, ptr @g_init_msg, i32 256)
  %k_no_err = icmp sge i32 %k_ok, 0
  br i1 %k_no_err, label %clr_init_msg, label %init_state
clr_init_msg:
  store i16 0, ptr @g_init_msg, align 2
  br label %init_state

init_state:
  call void @plat_current_anchor(ptr @g_init_anchor)
  call void @state_init(ptr @g_init_key, ptr @g_prefs_cur, ptr @g_init_anchor, i32 %lang, ptr @g_init_msg)

  %hinst = call ptr @GetModuleHandleW(ptr null)
  store ptr %hinst, ptr @g_hinst, align 8

  ; Register and create hidden tray host window
  %z = call ptr @memset(ptr %wc, i32 0, i64 72)
  %p8 = getelementptr i8, ptr %wc, i64 8
  store ptr @tray_wnd_proc, ptr %p8, align 8
  %p24 = getelementptr i8, ptr %wc, i64 24
  store ptr %hinst, ptr %p24, align 8
  %p64 = getelementptr i8, ptr %wc, i64 64
  store ptr @w_tray_class, ptr %p64, align 8
  %atom = call i16 @RegisterClassW(ptr %wc)

  ; WS_OVERLAPPEDWINDOW = 13565952 (hidden)
  %th = call ptr @CreateWindowExW(i32 0, ptr @w_tray_class, ptr @w_app_name, i32 13565952, i32 0, i32 0, i32 0, i32 0, ptr null, ptr null, ptr %hinst, ptr null)
  %th_ok = icmp ne ptr %th, null
  br i1 %th_ok, label %init_ui, label %exit_err

init_ui:
  store ptr %th, ptr @g_tray_hwnd, align 8
  %tbm = call i32 @RegisterWindowMessageW(ptr @w_taskbar_created)
  store i32 %tbm, ptr @g_taskbar_msg, align 4
  %flt = call i32 @ChangeWindowMessageFilterEx(ptr %th, i32 %tbm, i32 1, ptr null)

  %p_ok = call i32 @popup_init(ptr %hinst)
  %s_ok = call i32 @settings_win_init(ptr %hinst)
  call void @app_apply_theme()
  call void @popup_refresh_languages()
  call void @tray_add()

  ; Start global Ctrl+F9 hotkey listener
  %hk = call i32 @plat_start_hotkey_listener(ptr @g_scratch_err, i32 512)
  %hk_ok = icmp ne i32 %hk, 0
  br i1 %hk_ok, label %start_bg, label %hk_fail

hk_fail:
  %hl = call i32 @i18n_current()
  %ht = call ptr @msg_static_w(i32 5, i32 %hl) ; HotkeyUnavailableTitle
  call void @popup_set_error(ptr %ht, ptr @g_scratch_err, i32 0)
  call void @plat_current_anchor(ptr %hanc)
  call void @app_show_popup(ptr %hanc)
  br label %start_bg

start_bg:
  call void @plat_watch_theme_changes()
  call void @app_refresh_target_languages()
  call void @app_schedule_trim_if_idle()
  br label %msg_loop

msg_loop:
  %gm = call i32 @GetMessageW(ptr %msg, ptr null, i32 0, i32 0)
  %cont = icmp sgt i32 %gm, 0
  br i1 %cont, label %disp, label %shutdown
disp:
  %tm = call i32 @TranslateMessage(ptr %msg)
  %dm = call i64 @DispatchMessageW(ptr %msg)
  br label %msg_loop

shutdown:
  call void @plat_stop_hotkey_listener()
  call void @tray_remove()
  call void @popup_detach_fonts()
  call void @settings_win_detach_fonts()
  call void @render_destroy()
  %il = load ptr, ptr @g_icon_light, align 8
  %hl1 = icmp ne ptr %il, null
  br i1 %hl1, label %dl1, label %chk_d1
dl1:
  %di1 = call i32 @DestroyIcon(ptr %il)
  br label %chk_d1
chk_d1:
  %id = load ptr, ptr @g_icon_dark, align 8
  %hd1 = icmp ne ptr %id, null
  br i1 %hd1, label %dd1, label %exit_ok
dd1:
  %di2 = call i32 @DestroyIcon(ptr %id)
  br label %exit_ok

exit_ok:
  call void @ExitProcess(i32 0)
  unreachable
exit_err:
  call void @ExitProcess(i32 1)
  unreachable
}
