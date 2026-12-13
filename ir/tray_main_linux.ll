; tray_main_linux.ll -- Linux system tray host (StatusNotifierItem + DBusMenu),
; AppController orchestration, single-instance CLI/IPC, xdg-desktop-portal
; GlobalShortcuts & theme watching, and GTK3 main entry point.

%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.TranslateEvent = type { i32, i32, i32, i32, [16 x i8], ptr, [16 x i8], [256 x i16] }
%struct.LanguagesEvent = type { i32, i32, [256 x i8], i32, [256 x %struct.LangEntry] }
%struct.LmlTrayMenuItem = type { i32, i32, ptr }
%struct.IdleMsg = type { i32, i64, i64 }

; External globals from state_placement.ll
@g_api_key = external global [256 x i8]
@g_use_free_api = external global i32
@g_ui_lang = external global i32
@g_iface_lang = external global i32
@g_languages = external global [256 x %struct.LangEntry]
@g_language_count = external global i32
@g_source_text_w = external global ptr
@g_last_anchor = external global %struct.PopupAnchor
@g_startup_msg_w = external global [256 x i16]

; Runtime / i18n / JSON / Settings imports
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq(ptr, ptr)
declare i32 @lml_str_eq_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_is_blank(ptr)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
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

; Linux platform & HTTP worker imports
declare void @plat_build_tray_icon_argb_be(i32, ptr)
declare i32 @plat_ipc_try_send(ptr)
declare i32 @plat_ipc_start_server(ptr)
declare void @plat_ipc_stop_server()
declare i32 @plat_startup_is_enabled()
declare i32 @plat_startup_set_enabled(i32)
declare i32 @plat_is_apps_dark()
declare void @plat_start_theme_watch(ptr)
declare void @plat_start_global_shortcuts(ptr)
declare void @plat_start_remote_desktop()
declare i32 @plat_remote_desktop_ready()
declare i32 @plat_send_paste()
declare void @plat_stop_portals()
declare void @plat_capture_anchor(ptr)
declare ptr @plat_capture_selection()
declare i32 @plat_copy_text(ptr)

declare void @http_shutdown()
declare void @worker_start_translate(i64, ptr, ptr, ptr, i32, i32)
declare void @worker_start_languages(i64, ptr, i32)

; lml/tray Linux backend imports
declare ptr @lml_tray_linux_create(ptr, ptr, ptr, ptr, ptr)
declare void @lml_tray_linux_set_icon_argb_be(ptr, i32, i32, ptr)
declare void @lml_tray_linux_set_tooltip(ptr, ptr)
declare void @lml_tray_linux_set_menu(ptr, i32, ptr)
declare void @lml_tray_linux_destroy(ptr)

; Render / Popup / Settings UI imports
declare void @render_destroy()
declare i32 @popup_init(ptr)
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

; GTK / GLib / POSIX imports
declare void @g_set_prgname(ptr)
declare void @g_set_application_name(ptr)
declare i32 @gtk_init_check(ptr, ptr)
declare void @gtk_main()
declare void @gtk_main_quit()
declare i32 @g_idle_add(ptr, ptr)
declare i32 @g_timeout_add(i32, ptr, ptr)
declare i32 @g_source_remove(i32)
declare i32 @g_unix_signal_add(i32, ptr, ptr)
declare i64 @write(i32, ptr, i64)

; ============================================================================
; Constants & Module State
; ============================================================================

@s_app_id = private unnamed_addr constant [12 x i8] c"deepl-popup\00", align 1
@s_app_title = private unnamed_addr constant [12 x i8] c"DeepL Popup\00", align 1
@s_tray_tip_u8 = private unnamed_addr constant [28 x i8] c"DeepL Popup v0.3 \C2\B7 Ctrl+F8\00", align 1

@s_flag_help = private unnamed_addr constant [7 x i8] c"--help\00", align 1
@s_flag_h = private unnamed_addr constant [3 x i8] c"-h\00", align 1
@s_flag_ver = private unnamed_addr constant [10 x i8] c"--version\00", align 1
@s_flag_v = private unnamed_addr constant [3 x i8] c"-v\00", align 1
@s_flag_tr = private unnamed_addr constant [12 x i8] c"--translate\00", align 1
@s_flag_t = private unnamed_addr constant [3 x i8] c"-t\00", align 1
@s_flag_set = private unnamed_addr constant [11 x i8] c"--settings\00", align 1
@s_flag_quit = private unnamed_addr constant [7 x i8] c"--quit\00", align 1

@s_cmd_open = private unnamed_addr constant [5 x i8] c"open\00", align 1
@s_cmd_tr = private unnamed_addr constant [10 x i8] c"translate\00", align 1
@s_cmd_set = private unnamed_addr constant [9 x i8] c"settings\00", align 1
@s_cmd_quit = private unnamed_addr constant [5 x i8] c"quit\00", align 1

@s_ver_out = private unnamed_addr constant [19 x i8] c"DeepL Popup 0.3.0\0A\00", align 1
@s_help_out = private unnamed_addr constant [244 x i8] c"DeepL Popup 0.3.0\0AUsage: deepl-popup [--translate | --settings | --quit | --version | --help]\0A  --translate, -t  Translate current primary selection or clipboard\0A  --settings       Open settings dialog\0A  --quit           Quit running instance\0A\00", align 1
@s_gtk_err = private unnamed_addr constant [47 x i8] c"deepl-popup: failed to initialize GTK display\0A\00", align 1

@w_toast_replace_en = private unnamed_addr constant [45 x i16] [i16 67, i16 111, i16 112, i16 105, i16 101, i16 100, i16 32, i16 116, i16 111, i16 32, i16 99, i16 108, i16 105, i16 112, i16 98, i16 111, i16 97, i16 114, i16 100, i16 32, i16 8212, i16 32, i16 112, i16 114, i16 101, i16 115, i16 115, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 86, i16 32, i16 116, i16 111, i16 32, i16 112, i16 97, i16 115, i16 116, i16 101, i16 46, i16 0], align 2 ; 'Copied to clipboard — press Ctrl+V to paste.'
@w_toast_replace_ko = private unnamed_addr constant [30 x i16] [i16 53364, i16 47549, i16 48372, i16 46300, i16 50640, i16 32, i16 48373, i16 49324, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 86, i16 47196, i16 32, i16 48537, i16 50668, i16 45347, i16 51004, i16 49464, i16 50836, i16 46, i16 0], align 2 ; '클립보드에 복사했습니다. Ctrl+V로 붙여넣으세요.'

@g_tray = internal global ptr null, align 8
@g_tray_px = internal global [4096 x i8] zeroinitializer, align 4
@g_dark_app = internal global i32 -1, align 4
@g_running = internal global i32 0, align 4
@g_trim_timer = internal global i32 0, align 4

; Async request serial guards (UI thread owned)
@g_req_serial = internal global i64 0, align 8
@g_langs_serial = internal global i64 0, align 8

; Static scratch buffers in .bss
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
; Cross-thread Post Helper (called from http_linux_app.ll)
; ============================================================================

define internal i32 @on_idle_msg(ptr %raw) minsize optsize nounwind {
entry:
  %pk = getelementptr %struct.IdleMsg, ptr %raw, i32 0, i32 0
  %pw = getelementptr %struct.IdleMsg, ptr %raw, i32 0, i32 1
  %pl = getelementptr %struct.IdleMsg, ptr %raw, i32 0, i32 2
  %kind = load i32, ptr %pk, align 4
  %wp = load i64, ptr %pw, align 8
  %lp = load i64, ptr %pl, align 8
  call void @lml_free(ptr %raw)

  %run = load i32, ptr @g_running, align 4
  %is_run = icmp ne i32 %run, 0
  br i1 %is_run, label %dispatch, label %drop_shutdown

drop_shutdown:
  %ev_d = inttoptr i64 %lp to ptr
  %is_tr_d = icmp eq i32 %kind, 3
  br i1 %is_tr_d, label %drop_tr, label %drop_other
drop_tr:
  %has_evd = icmp ne ptr %ev_d, null
  br i1 %has_evd, label %free_tr_txt, label %ret0
free_tr_txt:
  %tp_d = getelementptr %struct.TranslateEvent, ptr %ev_d, i32 0, i32 5
  %t_d = load ptr, ptr %tp_d, align 8
  call void @lml_free(ptr %t_d)
  call void @lml_free(ptr %ev_d)
  ret i32 0
drop_other:
  call void @lml_free(ptr %ev_d)
  ret i32 0

dispatch:
  %ev = inttoptr i64 %lp to ptr
  switch i32 %kind, label %ret0 [
    i32 3, label %on_tr
    i32 4, label %on_lg
  ]
on_tr:
  call void @app_handle_translate_done(i64 %wp, ptr %ev)
  ret i32 0
on_lg:
  call void @app_handle_languages_done(i64 %wp, ptr %ev)
  ret i32 0
ret0:
  ret i32 0
}

define dso_local void @app_post_msg(i32 %kind, i64 %wp, i64 %lp) minsize optsize nounwind {
entry:
  %m = call ptr @lml_alloc_zero(i64 24)
  %ok = icmp ne ptr %m, null
  br i1 %ok, label %fill, label %drop
fill:
  %pk = getelementptr %struct.IdleMsg, ptr %m, i32 0, i32 0
  %pw = getelementptr %struct.IdleMsg, ptr %m, i32 0, i32 1
  %pl = getelementptr %struct.IdleMsg, ptr %m, i32 0, i32 2
  store i32 %kind, ptr %pk, align 4
  store i64 %wp, ptr %pw, align 8
  store i64 %lp, ptr %pl, align 8
  %id = call i32 @g_idle_add(ptr @on_idle_msg, ptr %m)
  ret void
drop:
  %ev = inttoptr i64 %lp to ptr
  %is_tr = icmp eq i32 %kind, 3
  br i1 %is_tr, label %drop_tr, label %drop_other
drop_tr:
  %has = icmp ne ptr %ev, null
  br i1 %has, label %free_t, label %done
free_t:
  %tp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 5
  %t = load ptr, ptr %tp, align 8
  call void @lml_free(ptr %t)
  call void @lml_free(ptr %ev)
  ret void
drop_other:
  call void @lml_free(ptr %ev)
  br label %done
done:
  ret void
}

; ============================================================================
; Tray Menu, Icon & Theme Helpers
; ============================================================================

define internal void @tray_rebuild_menu() minsize optsize nounwind {
entry:
  %lbl_open = alloca [128 x i8], align 1
  %lbl_set = alloca [128 x i8], align 1
  %lbl_quit = alloca [128 x i8], align 1
  %items = alloca [4 x %struct.LmlTrayMenuItem], align 8

  %tray = load ptr, ptr @g_tray, align 8
  %has = icmp ne ptr %tray, null
  br i1 %has, label %build, label %done
build:
  %lang = call i32 @i18n_current()
  %w_open = call ptr @ui_str_w(i32 24, i32 %lang) ; "Open"
  %w_set = call ptr @ui_str_w(i32 3, i32 %lang)   ; "Settings"
  %w_quit = call ptr @ui_str_w(i32 25, i32 %lang) ; "Quit"

  %lo = call i32 @lml_wstr_len(ptr %w_open)
  %ls = call i32 @lml_wstr_len(ptr %w_set)
  %lq = call i32 @lml_wstr_len(ptr %w_quit)
  %uo = call i32 @lml_utf16_to_utf8_buf(ptr %w_open, i32 %lo, ptr %lbl_open, i32 128)
  %us = call i32 @lml_utf16_to_utf8_buf(ptr %w_set, i32 %ls, ptr %lbl_set, i32 128)
  %uq = call i32 @lml_utf16_to_utf8_buf(ptr %w_quit, i32 %lq, ptr %lbl_quit, i32 128)

  ; Item 0: Open (1001)
  %i0_id = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 0, i32 0
  %i0_sp = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 0, i32 1
  %i0_lb = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 0, i32 2
  store i32 1001, ptr %i0_id, align 4
  store i32 0, ptr %i0_sp, align 4
  store ptr %lbl_open, ptr %i0_lb, align 8

  ; Item 1: Settings (1002)
  %i1_id = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 1, i32 0
  %i1_sp = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 1, i32 1
  %i1_lb = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 1, i32 2
  store i32 1002, ptr %i1_id, align 4
  store i32 0, ptr %i1_sp, align 4
  store ptr %lbl_set, ptr %i1_lb, align 8

  ; Item 2: Separator (1000)
  %i2_id = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 2, i32 0
  %i2_sp = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 2, i32 1
  %i2_lb = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 2, i32 2
  store i32 1000, ptr %i2_id, align 4
  store i32 1, ptr %i2_sp, align 4
  store ptr null, ptr %i2_lb, align 8

  ; Item 3: Quit (1003)
  %i3_id = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 3, i32 0
  %i3_sp = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 3, i32 1
  %i3_lb = getelementptr [4 x %struct.LmlTrayMenuItem], ptr %items, i64 0, i64 3, i32 2
  store i32 1003, ptr %i3_id, align 4
  store i32 0, ptr %i3_sp, align 4
  store ptr %lbl_quit, ptr %i3_lb, align 8

  call void @lml_tray_linux_set_menu(ptr %tray, i32 4, ptr %items)
  br label %done
done:
  ret void
}

define internal void @tray_update_icon(i32 %dark) minsize optsize nounwind {
entry:
  %tray = load ptr, ptr @g_tray, align 8
  %has = icmp ne ptr %tray, null
  br i1 %has, label %upd, label %done
upd:
  call void @plat_build_tray_icon_argb_be(i32 %dark, ptr @g_tray_px)
  call void @lml_tray_linux_set_icon_argb_be(ptr %tray, i32 32, i32 32, ptr @g_tray_px)
  br label %done
done:
  ret void
}

define internal void @app_apply_theme_val(i32 %dark) minsize optsize nounwind {
entry:
  %old = load i32, ptr @g_dark_app, align 4
  %chg = icmp ne i32 %dark, %old
  br i1 %chg, label %apply, label %done
apply:
  store i32 %dark, ptr @g_dark_app, align 4
  call void @popup_set_dark_mode(i32 %dark)
  call void @settings_win_set_dark_mode(i32 %dark)
  call void @tray_update_icon(i32 %dark)
  br label %done
done:
  ret void
}

define internal void @app_apply_theme() minsize optsize nounwind {
entry:
  %d = call i32 @plat_is_apps_dark()
  call void @app_apply_theme_val(i32 %d)
  ret void
}

; ============================================================================
; Idle Render Buffer Cleanup
; ============================================================================

define internal i32 @on_idle_trim(ptr %ud) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_trim_timer, align 4
  %pv = call i32 @popup_is_visible()
  %sv = call i32 @settings_win_is_visible()
  %any = or i32 %pv, %sv
  %idle = icmp eq i32 %any, 0
  br i1 %idle, label %free_buf, label %done
free_buf:
  call void @popup_detach_fonts()
  call void @settings_win_detach_fonts()
  call void @render_destroy()
  br label %done
done:
  ret i32 0
}

define internal void @app_schedule_trim_if_idle() minsize optsize nounwind {
entry:
  %old = load i32, ptr @g_trim_timer, align 4
  %has_old = icmp ne i32 %old, 0
  br i1 %has_old, label %cancel_old, label %chk_idle
cancel_old:
  %rm = call i32 @g_source_remove(i32 %old)
  store i32 0, ptr @g_trim_timer, align 4
  br label %chk_idle
chk_idle:
  %pv = call i32 @popup_is_visible()
  %sv = call i32 @settings_win_is_visible()
  %any = or i32 %pv, %sv
  %idle = icmp eq i32 %any, 0
  br i1 %idle, label %arm, label %done
arm:
  %tid = call i32 @g_timeout_add(i32 500, ptr @on_idle_trim, ptr null)
  store i32 %tid, ptr @g_trim_timer, align 4
  br label %done
done:
  ret void
}

; ============================================================================
; AppController Logic
; ============================================================================

define internal void @app_save_preferences_silent() minsize optsize nounwind {
entry:
  call void @state_snapshot_preferences(ptr @g_prefs_cur)
  %ok = call i32 @settings_save_file(ptr @g_prefs_cur, ptr @g_scratch_err, i32 512)
  ret void
}

define internal void @app_show_popup(ptr %anchor) minsize optsize nounwind {
entry:
  %m = call ptr @memcpy(ptr @g_last_anchor, ptr %anchor, i64 28)
  call void @app_apply_theme()
  call void @popup_show(ptr %anchor)
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_hide_popup() minsize optsize nounwind {
entry:
  call void @popup_hide()
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_open_settings(ptr %anchor, ptr %msg_w) minsize optsize nounwind {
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
  %launch = call i32 @plat_startup_is_enabled()
  call void @app_apply_theme()
  call void @settings_win_show(ptr %anchor, ptr @g_api_key, i32 %free, i32 %launch, i32 %iface, ptr %shown)
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_hide_settings() minsize optsize nounwind {
entry:
  call void @settings_win_hide()
  call void @app_schedule_trim_if_idle()
  ret void
}

define internal void @app_open_from_tray() minsize optsize nounwind {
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
  call void @plat_capture_anchor(ptr %anc)
  call void @app_show_popup(ptr %anc)
  ret void
}

define internal void @app_begin_translation(i32 %allow_switch) minsize optsize nounwind {
entry:
  %s0 = load i64, ptr @g_req_serial, align 8
  %serial = add i64 %s0, 1
  store i64 %serial, ptr @g_req_serial, align 8

  %src = load ptr, ptr @g_source_text_w, align 8
  %src_bl = call i32 @lml_wstr_is_blank(ptr %src)
  %is_bl = icmp ne i32 %src_bl, 0
  br i1 %is_bl, label %empty_src, label %chk_key

empty_src:
  call void @popup_set_result(ptr null, i32 0)
  ret void

chk_key:
  %klen = call i32 @lml_str_len(ptr @g_api_key)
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

define internal void @app_refresh_target_languages() minsize optsize nounwind {
entry:
  %klen = call i32 @lml_str_len(ptr @g_api_key)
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

define internal void @app_trigger_translate() minsize optsize nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  call void @plat_capture_anchor(ptr %anc)
  %txt = call ptr @plat_capture_selection()
  %has_t = icmp ne ptr %txt, null
  br i1 %has_t, label %cap_ok, label %cap_err

cap_ok:
  call void @state_set_source(ptr %txt, ptr null) ; takes ownership of txt
  call void @popup_set_result(ptr null, i32 0)
  %klen = call i32 @lml_str_len(ptr @g_api_key)
  %no_key = icmp eq i32 %klen, 0
  br i1 %no_key, label %open_set, label %show_tr

open_set:
  call void @app_hide_popup()
  %l0 = call i32 @i18n_current()
  %m0 = call ptr @msg_static_w(i32 13, i32 %l0) ; EnterApiKeyToTranslate
  call void @app_open_settings(ptr %anc, ptr %m0)
  ret void

show_tr:
  call void @app_show_popup(ptr %anc)
  call void @app_begin_translation(i32 1)
  ret void

cap_err:
  %s0 = load i64, ptr @g_req_serial, align 8
  %s1 = add i64 %s0, 1
  store i64 %s1, ptr @g_req_serial, align 8
  call void @state_clear_source()
  %l1 = call i32 @i18n_current()
  %t1 = call ptr @msg_static_w(i32 3, i32 %l1)  ; CaptureFailedTitle
  %d1 = call ptr @msg_static_w(i32 19, i32 %l1) ; SelectionUnavailable
  call void @popup_set_error(ptr %t1, ptr %d1, i32 0)
  call void @app_show_popup(ptr %anc)
  ret void
}

define internal void @app_handle_translate_done(i64 %serial, ptr %ev) minsize optsize nounwind {
entry:
  %cur = load i64, ptr @g_req_serial, align 8
  %stale = icmp ne i64 %serial, %cur
  %txtp = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 5
  %txt = load ptr, ptr %txtp, align 8
  br i1 %stale, label %drop_all, label %check_ok

drop_all:
  call void @lml_free(ptr %txt)
  call void @lml_free(ptr %ev)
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
  %same_tgt = call i32 @lml_str_eq_icase(ptr %fb_code, ptr %tgtp)
  %is_diff = icmp eq i32 %same_tgt, 0
  br i1 %is_diff, label %do_switch, label %commit_tr

do_switch:
  %added = call i32 @state_add_suggested(ptr %fb_code)
  %is_add = icmp ne i32 %added, 0
  br i1 %is_add, label %retranslate, label %commit_tr

retranslate:
  call void @app_save_preferences_silent()
  call void @popup_refresh_languages()
  call void @lml_free(ptr %txt)
  call void @lml_free(ptr %ev)
  call void @app_begin_translation(i32 0)
  ret void

commit_tr:
  call void @state_store_translation(ptr %tgtp, ptr %txt) ; takes ownership of txt
  call void @popup_set_result(ptr %txt, i32 1)
  call void @lml_free(ptr %ev)
  ret void

tr_err:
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
  %t_e = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_e = call ptr @msg_static_w(i32 6, i32 %lang)
  call void @popup_set_error(ptr %t_e, ptr %m_e, i32 0)
  br label %drop_all
err_big:
  %t_b = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_b = call ptr @msg_static_w(i32 7, i32 %lang)
  call void @popup_set_error(ptr %t_b, ptr %m_b, i32 0)
  br label %drop_all
err_key:
  %t_k = call ptr @msg_static_w(i32 1, i32 %lang)
  %m_k = call ptr @msg_static_w(i32 8, i32 %lang)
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
  %m_429 = call ptr @msg_static_w(i32 9, i32 %lang)
  call void @popup_set_error(ptr %t_429, ptr %m_429, i32 0)
  br label %drop_all
chk_456:
  %is_456 = icmp eq i32 %status, 456
  br i1 %is_456, label %api_456, label %api_other
api_456:
  %t_456 = call ptr @msg_static_w(i32 2, i32 %lang)
  %m_456 = call ptr @msg_static_w(i32 10, i32 %lang)
  call void @popup_set_error(ptr %t_456, ptr %m_456, i32 0)
  br label %drop_all
api_other:
  %t_o = call ptr @msg_static_w(i32 0, i32 %lang)
  %fm_o = call i32 @msg_format_w(i32 31, i32 %lang, ptr %detwp, ptr null, i32 %status, ptr @g_scratch_msg, i32 512)
  call void @popup_set_error(ptr %t_o, ptr @g_scratch_msg, i32 0)
  br label %drop_all
err_inv:
  %t_i = call ptr @msg_static_w(i32 0, i32 %lang)
  %m_i = call ptr @msg_static_w(i32 11, i32 %lang)
  call void @popup_set_error(ptr %t_i, ptr %m_i, i32 0)
  br label %drop_all
}

define internal void @app_handle_languages_done(i64 %serial, ptr %ev) minsize optsize nounwind {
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
  %same_k_i = call i32 @lml_str_eq(ptr %ekey_p, ptr @g_api_key)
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
  call void @lml_free(ptr %ev)
  ret void
}

; ============================================================================
; UI Callbacks (invoked by popup_linux.ll and settings_linux.ll)
; ============================================================================

define dso_local void @app_on_popup_hide() minsize optsize nounwind {
entry:
  call void @app_hide_popup()
  ret void
}

define dso_local void @app_on_popup_settings() minsize optsize nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  call void @app_hide_popup()
  call void @plat_capture_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  ret void
}

define dso_local void @app_on_popup_language_selected(ptr %code_u8) minsize optsize nounwind {
entry:
  %lcnt = load i32, ptr @g_language_count, align 4
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %code_u8)
  %found = icmp sge i32 %idx, 0
  br i1 %found, label %apply, label %done
apply:
  %cur = call ptr @state_target_language()
  %cur_code = getelementptr %struct.LangEntry, ptr %cur, i32 0, i32 0
  %same = call i32 @lml_str_eq_icase(ptr %cur_code, ptr %code_u8)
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

define dso_local void @app_on_popup_copy() minsize optsize nounwind {
entry:
  %txt = call ptr @state_get_translation()
  %has = icmp ne ptr %txt, null
  br i1 %has, label %do_copy, label %done
do_copy:
  %ok = call i32 @plat_copy_text(ptr %txt)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %hide, label %fail
hide:
  call void @app_hide_popup()
  ret void
fail:
  %lang = call i32 @i18n_current()
  %m = call ptr @msg_static_w(i32 28, i32 %lang) ; ClipboardFailedPlain
  call void @popup_set_toast(ptr %m)
  br label %done
done:
  ret void
}

define internal i32 @on_replace_paste_timer(ptr %ud) minsize optsize nounwind {
entry:
  %r = call i32 @plat_send_paste()
  ret i32 0
}

define dso_local void @app_on_popup_replace() minsize optsize nounwind {
entry:
  %txt = call ptr @state_get_translation()
  %has = icmp ne ptr %txt, null
  br i1 %has, label %do_copy, label %done
do_copy:
  %ok = call i32 @plat_copy_text(ptr %txt)
  %is_ok = icmp ne i32 %ok, 0
  %lang = call i32 @i18n_current()
  br i1 %is_ok, label %chk_rd, label %fail
chk_rd:
  %rd = call i32 @plat_remote_desktop_ready()
  %has_rd = icmp ne i32 %rd, 0
  br i1 %has_rd, label %auto_paste, label %show_toast
auto_paste:
  call void @app_hide_popup()
  %tid = call i32 @g_timeout_add(i32 120, ptr @on_replace_paste_timer, ptr null)
  ret void
show_toast:
  %is_ko = icmp ne i32 %lang, 0
  %tm = select i1 %is_ko, ptr @w_toast_replace_ko, ptr @w_toast_replace_en
  call void @popup_set_toast(ptr %tm)
  ret void
fail:
  %em = call ptr @msg_static_w(i32 28, i32 %lang)
  call void @popup_set_toast(ptr %em)
  br label %done
done:
  ret void
}

define dso_local void @app_on_popup_retry() minsize optsize nounwind {
entry:
  call void @app_begin_translation(i32 0)
  ret void
}

define dso_local void @app_on_settings_cancel() minsize optsize nounwind {
entry:
  call void @app_hide_settings()
  ret void
}

define dso_local void @app_on_settings_save(ptr %api_key_u8, i32 %free_api, i32 %launch_startup, i32 %iface_idx) minsize optsize nounwind {
entry:
  %lang = call i32 @i18n_current()
  %klen = call i32 @lml_str_len(ptr %api_key_u8)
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
  %m_cp = call ptr @memcpy(ptr @g_prefs_cand, ptr @g_prefs_prev, i64 53360)
  %cfp = getelementptr %struct.Preferences, ptr @g_prefs_cand, i32 0, i32 0
  %cip = getelementptr %struct.Preferences, ptr @g_prefs_cand, i32 0, i32 1
  store i32 %free_api, ptr %cfp, align 4
  store i32 %iface_idx, ptr %cip, align 4

  %pk_c = call i32 @lml_str_copy(ptr @g_prev_key, i32 256, ptr @g_api_key)
  %key_same_i = call i32 @lml_str_eq(ptr @g_prev_key, ptr %api_key_u8)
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
  %s3 = call i32 @plat_startup_set_enabled(i32 %launch_startup)
  %s3_ok = icmp ne i32 %s3, 0
  br i1 %s3_ok, label %commit, label %rb_step3
rb_step3:
  %m_st = call ptr @msg_static_w(i32 25, i32 %lang) ; LaunchStartupFailed
  %cp_st = call i32 @lml_wstr_copy(ptr @g_scratch_err, i32 512, ptr %m_st)
  %rb3a = call i32 @settings_save_file(ptr @g_prefs_prev, ptr @g_scratch_rb, i32 512)
  %rb3a_ok = icmp ne i32 %rb3a, 0
  br i1 %rb3a_ok, label %rb_step3_key, label %fail_rb
rb_step3_key:
  %pk_len = call i32 @lml_str_len(ptr @g_prev_key)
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
  %ck = call i32 @lml_str_copy(ptr @g_api_key, i32 256, ptr %api_key_u8)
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
  call void @tray_rebuild_menu()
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
; Tray, IPC, Portal & Signal Callbacks
; ============================================================================

define internal void @on_tray_activate(ptr %ud) minsize optsize nounwind {
entry:
  call void @app_open_from_tray()
  ret void
}

define internal void @on_tray_menu(i32 %id, ptr %ud) minsize optsize nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  switch i32 %id, label %done [
    i32 1001, label %do_open
    i32 1002, label %do_settings
    i32 1003, label %do_quit
  ]
do_open:
  call void @app_open_from_tray()
  ret void
do_settings:
  call void @app_hide_popup()
  call void @plat_capture_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  ret void
do_quit:
  call void @gtk_main_quit()
  ret void
done:
  ret void
}

define internal void @on_ipc_cmd(ptr %cmd_u8) minsize optsize nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  %is_tr = call i32 @lml_str_eq(ptr %cmd_u8, ptr @s_cmd_tr)
  %tr_b = icmp ne i32 %is_tr, 0
  br i1 %tr_b, label %do_tr, label %chk_set
do_tr:
  call void @app_trigger_translate()
  ret void
chk_set:
  %is_set = call i32 @lml_str_eq(ptr %cmd_u8, ptr @s_cmd_set)
  %set_b = icmp ne i32 %is_set, 0
  br i1 %set_b, label %do_set, label %chk_quit
do_set:
  call void @app_hide_popup()
  call void @plat_capture_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  ret void
chk_quit:
  %is_q = call i32 @lml_str_eq(ptr %cmd_u8, ptr @s_cmd_quit)
  %q_b = icmp ne i32 %is_q, 0
  br i1 %q_b, label %do_quit, label %do_open
do_quit:
  call void @gtk_main_quit()
  ret void
do_open:
  call void @app_open_from_tray()
  ret void
}

define internal void @on_theme_changed(i32 %dark) minsize optsize nounwind {
entry:
  call void @app_apply_theme_val(i32 %dark)
  ret void
}

define internal void @on_shortcut_triggered() minsize optsize nounwind {
entry:
  call void @app_trigger_translate()
  ret void
}

define internal i32 @on_unix_signal(ptr %ud) minsize optsize nounwind {
entry:
  call void @gtk_main_quit()
  ret i32 0
}

define internal i32 @on_startup_action(ptr %ud) minsize optsize nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  %mode = ptrtoint ptr %ud to i64
  %is_tr = icmp eq i64 %mode, 1
  br i1 %is_tr, label %do_tr, label %chk_set
do_tr:
  call void @app_trigger_translate()
  ret i32 0
chk_set:
  %is_set = icmp eq i64 %mode, 2
  br i1 %is_set, label %do_set, label %done
do_set:
  call void @plat_capture_anchor(ptr %anc)
  call void @app_open_settings(ptr %anc, ptr null)
  br label %done
done:
  ret i32 0
}

; ============================================================================
; Linux Entry Point
; ============================================================================

define dso_local i32 @main(i32 %argc, ptr %argv) minsize optsize nounwind {
entry:
  br label %arg_loop

arg_loop:
  %ai = phi i32 [ 1, %entry ], [ %ai1, %arg_next ]
  %mode = phi i32 [ 0, %entry ], [ %mode_n, %arg_next ]
  %has_a = icmp slt i32 %ai, %argc
  br i1 %has_a, label %arg_body, label %arg_done

arg_body:
  %ai64 = sext i32 %ai to i64
  %ap = getelementptr ptr, ptr %argv, i64 %ai64
  %arg = load ptr, ptr %ap, align 8
  %e_help = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_help)
  %e_h = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_h)
  %is_help = or i32 %e_help, %e_h
  %b_help = icmp ne i32 %is_help, 0
  br i1 %b_help, label %print_help, label %chk_ver

print_help:
  %wh = call i64 @write(i32 1, ptr @s_help_out, i64 243)
  ret i32 0

chk_ver:
  %e_ver = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_ver)
  %e_v = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_v)
  %is_ver = or i32 %e_ver, %e_v
  %b_ver = icmp ne i32 %is_ver, 0
  br i1 %b_ver, label %print_ver, label %chk_tr

print_ver:
  %wv = call i64 @write(i32 1, ptr @s_ver_out, i64 18)
  ret i32 0

chk_tr:
  %e_tr = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_tr)
  %e_t = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_t)
  %is_tr = or i32 %e_tr, %e_t
  %b_tr = icmp ne i32 %is_tr, 0
  br i1 %b_tr, label %set_tr, label %chk_set_f
set_tr:
  br label %arg_next

chk_set_f:
  %e_set = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_set)
  %b_set = icmp ne i32 %e_set, 0
  br i1 %b_set, label %set_set, label %chk_quit_f
set_set:
  br label %arg_next

chk_quit_f:
  %e_quit = call i32 @lml_str_eq(ptr %arg, ptr @s_flag_quit)
  %b_quit = icmp ne i32 %e_quit, 0
  br i1 %b_quit, label %set_quit, label %arg_next
set_quit:
  br label %arg_next

arg_next:
  %mode_n = phi i32 [ 1, %set_tr ], [ 2, %set_set ], [ 3, %set_quit ], [ %mode, %chk_quit_f ]
  %ai1 = add i32 %ai, 1
  br label %arg_loop

arg_done:
  ; Single-instance IPC forwarding
  %is_m1 = icmp eq i32 %mode, 1
  %is_m2 = icmp eq i32 %mode, 2
  %is_m3 = icmp eq i32 %mode, 3
  %cmd1 = select i1 %is_m1, ptr @s_cmd_tr, ptr @s_cmd_open
  %cmd2 = select i1 %is_m2, ptr @s_cmd_set, ptr %cmd1
  %cmd = select i1 %is_m3, ptr @s_cmd_quit, ptr %cmd2

  %sent = call i32 @plat_ipc_try_send(ptr %cmd)
  %was_running = icmp ne i32 %sent, 0
  br i1 %was_running, label %exit_ok, label %chk_cold_quit

chk_cold_quit:
  br i1 %is_m3, label %exit_ok, label %init_gtk

init_gtk:
  call void @g_set_prgname(ptr @s_app_id)
  call void @g_set_application_name(ptr @s_app_title)
  %gtk_ok = call i32 @gtk_init_check(ptr null, ptr null)
  %g_ok = icmp ne i32 %gtk_ok, 0
  br i1 %g_ok, label %load_cfg, label %gtk_fail

gtk_fail:
  %we = call i64 @write(i32 2, ptr @s_gtk_err, i64 46)
  ret i32 1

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
  call void @plat_capture_anchor(ptr @g_init_anchor)
  call void @state_init(ptr @g_init_key, ptr @g_prefs_cur, ptr @g_init_anchor, i32 %lang, ptr @g_init_msg)

  ; Initialize popup and settings GTK windows
  %p_ok = call i32 @popup_init(ptr null)
  %s_ok = call i32 @settings_win_init(ptr null)
  call void @popup_refresh_languages()

  ; Create KDE / freedesktop StatusNotifierItem tray icon
  %tray = call ptr @lml_tray_linux_create(ptr @s_app_id, ptr @s_app_title, ptr @on_tray_activate, ptr @on_tray_menu, ptr null)
  store ptr %tray, ptr @g_tray, align 8
  %has_tray = icmp ne ptr %tray, null
  br i1 %has_tray, label %cfg_tray, label %init_theme

cfg_tray:
  call void @lml_tray_linux_set_tooltip(ptr %tray, ptr @s_tray_tip_u8)
  call void @tray_rebuild_menu()
  br label %init_theme

init_theme:
  call void @app_apply_theme()

  ; Start IPC server, portal theme watcher, GlobalShortcuts, RemoteDesktop, and Unix signal handlers
  %ipc_ok = call i32 @plat_ipc_start_server(ptr @on_ipc_cmd)
  call void @plat_start_theme_watch(ptr @on_theme_changed)
  call void @plat_start_global_shortcuts(ptr @on_shortcut_triggered)
  call void @plat_start_remote_desktop()
  %sig_int = call i32 @g_unix_signal_add(i32 2, ptr @on_unix_signal, ptr null)
  %sig_term = call i32 @g_unix_signal_add(i32 15, ptr @on_unix_signal, ptr null)

  store i32 1, ptr @g_running, align 4
  call void @app_refresh_target_languages()

  ; If cold-launched with --translate or --settings, fire action once the main loop starts
  %has_start_act = or i1 %is_m1, %is_m2
  br i1 %has_start_act, label %sched_start, label %run_loop
sched_start:
  %m64 = zext i32 %mode to i64
  %mp = inttoptr i64 %m64 to ptr
  %sid = call i32 @g_idle_add(ptr @on_startup_action, ptr %mp)
  br label %run_loop

run_loop:
  call void @gtk_main()

  ; Shutdown cleanly
  store i32 0, ptr @g_running, align 4
  %tid = load i32, ptr @g_trim_timer, align 4
  %has_tid = icmp ne i32 %tid, 0
  br i1 %has_tid, label %rm_tid, label %cleanup
rm_tid:
  %rmt = call i32 @g_source_remove(i32 %tid)
  store i32 0, ptr @g_trim_timer, align 4
  br label %cleanup

cleanup:
  call void @plat_ipc_stop_server()
  call void @plat_stop_portals()
  %t_cur = load ptr, ptr @g_tray, align 8
  %t_has = icmp ne ptr %t_cur, null
  br i1 %t_has, label %free_tray, label %cleanup_rest
free_tray:
  call void @lml_tray_linux_destroy(ptr %t_cur)
  store ptr null, ptr @g_tray, align 8
  br label %cleanup_rest
cleanup_rest:
  call void @http_shutdown()
  call void @popup_detach_fonts()
  call void @settings_win_detach_fonts()
  call void @render_destroy()
  br label %exit_ok

exit_ok:
  ret i32 0
}
