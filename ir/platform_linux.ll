; platform_linux.ll -- DeepL-Popup Linux platform adapter built on
; lml/fs, lml-ext/linux, lml-ext/portal, and lml-ext/wayland:
;   - Locale detection (LC_ALL / LC_MESSAGES / LANG)
;   - Embedded 32x32 "딮" tray icon ARGB32 big-endian renderer (dark/light)
;   - Single-instance Unix socket IPC wired to GLib main loop (via lml-ext/linux)
;   - XDG Autostart .desktop management (via lml-ext/linux)
;   - Portal Settings / GlobalShortcuts / RemoteDesktop v2 (via lml-ext/portal)
;   - GDK3 monitor work area & cursor anchor capture
;   - Wayland data-control + RemoteDesktop Ctrl+C / KDE Klipper / GTK3 clipboard

%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.GdkRect = type { i32, i32, i32, i32 }
%struct.ByteBuf = type { ptr, i32, i32 }

; lml/core & lml/fs imports
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_append(ptr, i32, ptr)
declare i32 @lml_wstr_is_blank(ptr)
declare ptr @lml_utf8_to_utf16_alloc(ptr, i32)
declare ptr @lml_utf16_to_utf8_alloc(ptr, ptr)

declare i32 @lml_fs_mkdir_p(ptr, i32)
declare i32 @lml_fs_remove(ptr)
declare i32 @lml_fs_read_file(ptr, ptr, i32, ptr)
declare i32 @lml_fs_write_file_atomic(ptr, ptr, i32, i32, ptr)
declare i32 @lml_fs_get_env(ptr, ptr, i32)
declare i32 @lml_fs_user_config_dir(ptr, i32)

; lml-ext/linux imports
declare i32 @lml_linux_ipc_try_send(ptr, ptr)
declare i32 @lml_linux_ipc_listen(ptr, ptr, i32)
declare i32 @lml_linux_ipc_accept_cmd(i32, ptr, i32, i32)
declare void @lml_linux_ipc_close(i32, ptr)
declare i32 @lml_linux_startup_is_enabled(ptr)
declare i32 @lml_linux_startup_set_enabled(ptr, ptr, i32)

; lml-ext/portal imports
declare i32 @lml_portal_color_scheme_dark()
declare void @lml_portal_watch_color_scheme(ptr, ptr)
declare void @lml_portal_shortcuts_start(ptr, ptr, ptr, ptr, ptr)
declare void @lml_portal_rd_start(ptr, ptr, ptr)
declare i32 @lml_portal_rd_is_ready()
declare i32 @lml_portal_rd_send_key(i32, i32)
declare void @lml_portal_rd_release_modifiers()
declare i32 @lml_portal_rd_send_ctrl_key(i32)
declare void @lml_portal_stop()

; lml-ext/wayland imports
declare ptr @lml_wl_clipboard_read_u8(i32, ptr)
declare ptr @lml_wl_clipboard_capture_trigger_u8(ptr, ptr, i32, ptr, ptr)

; POSIX libc
declare i32 @usleep(i32)

; GLib / GIO / GDBus imports (IPC GLib watch + KDE Klipper D-Bus)
declare ptr @g_bus_get_sync(i32, ptr, ptr)
declare void @g_object_unref(ptr)
declare void @g_free(ptr)
declare ptr @g_io_channel_unix_new(i32)
declare void @g_io_channel_unref(ptr)
declare i32 @g_io_add_watch(ptr, i32, ptr, ptr)
declare i32 @g_source_remove(i32)
declare ptr @g_dbus_connection_call_sync(ptr, ptr, ptr, ptr, ptr, ptr, ptr, i32, i32, ptr, ptr)
declare ptr @g_variant_new_string(ptr)
declare ptr @g_variant_new_tuple(ptr, i64)
declare ptr @g_variant_get_child_value(ptr, i64)
declare ptr @g_variant_get_string(ptr, ptr)
declare i64 @g_variant_n_children(ptr)
declare void @g_variant_unref(ptr)

; GDK / GTK clipboard & monitor imports
declare ptr @gdk_display_get_default()
declare ptr @gdk_display_get_default_seat(ptr)
declare ptr @gdk_seat_get_pointer(ptr)
declare void @gdk_device_get_position(ptr, ptr, ptr, ptr)
declare ptr @gdk_display_get_monitor_at_point(ptr, i32, i32)
declare ptr @gdk_display_get_primary_monitor(ptr)
declare ptr @gdk_display_get_monitor(ptr, i32)
declare void @gdk_monitor_get_workarea(ptr, ptr)
declare ptr @gtk_clipboard_get(ptr)
declare ptr @gtk_clipboard_wait_for_text(ptr)
declare void @gtk_clipboard_set_text(ptr, ptr, i32)
declare void @gtk_clipboard_store(ptr)

; ============================================================================
; Constants & State
; ============================================================================

; Embedded 32x32 "딮" alpha mask (extracted from assets/tray-dark.ico)
@g_tray_mask = private unnamed_addr constant [1024 x i8] c"\00\00\9F\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\9F\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\9F\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\CF\80\80\80\80\80\80\80\80\80\80\80\80\80\80\80\50\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\9F\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\B7\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\28\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\9F\00\00\00\00\00\00\80\FF\BF\00\00\00\00\9F\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\9F\00\00\00\00\00\00\80\FF\BF\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\40\80\60\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\18\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\40\30\00\00\00\00\00\00\60\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\BF\00\00\00\00\00\00\60\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\BF\00\00\00\00\00\00\00\00\00\00\00\BF\FF\80\00\00\00\00\00\00\00\00\00\00\20\FF\FF\40\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\BF\FF\80\00\00\00\00\00\00\00\00\00\00\20\FF\FF\40\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\BF\FF\80\00\00\00\00\00\00\00\00\00\00\20\FF\FF\40\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\BF\FF\80\00\00\00\00\00\00\00\00\00\00\20\FF\FF\40\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\60\80\80\80\60\00\00\00\00\00\00\30\80\80\80\80\20\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\00\80\FF\BF\00\00\00\00\00\00\60\FF\DF\00\00\00\00\00\00\00\00\00\00\00\00\00\18\40\40\40\40\40\40\9F\FF\CF\40\40\40\40\40\40\87\FF\E7\40\40\40\40\40\40\30\00\00\00\00\00\00\60\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\BF\00\00\00\00\00\00\60\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\FF\BF\00\00", align 1

@s_lc_all = private unnamed_addr constant [7 x i8] c"LC_ALL\00", align 1
@s_lc_msg = private unnamed_addr constant [12 x i8] c"LC_MESSAGES\00", align 1
@s_lang_env = private unnamed_addr constant [5 x i8] c"LANG\00", align 1
@s_app_id = private unnamed_addr constant [12 x i8] c"deepl-popup\00", align 1
@s_app_name = private unnamed_addr constant [12 x i8] c"DeepL Popup\00", align 1
@s_dp_dir = private unnamed_addr constant [13 x i8] c"/deepl-popup\00", align 1
@s_rd_tok_file = private unnamed_addr constant [10 x i8] c"/rd_token\00", align 1

@s_gs_id = private unnamed_addr constant [15 x i8] c"translate_text\00", align 1
@s_gs_desc = private unnamed_addr constant [24 x i8] c"Translate selected text\00", align 1
@s_gs_trig = private unnamed_addr constant [8 x i8] c"CTRL+F8\00", align 1

@s_klip_bus = private unnamed_addr constant [16 x i8] c"org.kde.klipper\00", align 1
@s_klip_path = private unnamed_addr constant [9 x i8] c"/klipper\00", align 1
@s_klip_iface = private unnamed_addr constant [24 x i8] c"org.kde.klipper.klipper\00", align 1
@s_klip_get = private unnamed_addr constant [21 x i8] c"getClipboardContents\00", align 1
@s_klip_set = private unnamed_addr constant [21 x i8] c"setClipboardContents\00", align 1

; Module globals
@g_ipc_fd = internal global i32 -1, align 4
@g_ipc_watch = internal global i32 0, align 4
@g_ipc_cb = internal global ptr null, align 8
@g_ipc_path = internal global [108 x i8] zeroinitializer, align 1
@g_theme_cb = internal global ptr null, align 8
@g_gs_cb = internal global ptr null, align 8

; ============================================================================
; OS Identity & System Locale
; ============================================================================

define dso_local i32 @plat_is_linux() minsize optsize nounwind {
entry:
  ret i32 1
}

define internal i32 @env_starts_ko(ptr %name) minsize optsize nounwind {
entry:
  %v = alloca [64 x i8], align 1
  %ok = call i32 @lml_fs_get_env(ptr %name, ptr %v, i32 64)
  %has = icmp ne i32 %ok, 0
  br i1 %has, label %chk, label %ret_neg
chk:
  %c0 = load i8, ptr %v, align 1
  %empty = icmp eq i8 %c0, 0
  br i1 %empty, label %ret_neg, label %chk2
chk2:
  %p1 = getelementptr [64 x i8], ptr %v, i64 0, i64 1
  %c1 = load i8, ptr %p1, align 1
  %k_lo = icmp eq i8 %c0, 107 ; 'k'
  %k_hi = icmp eq i8 %c0, 75  ; 'K'
  %is_k = or i1 %k_lo, %k_hi
  %o_lo = icmp eq i8 %c1, 111 ; 'o'
  %o_hi = icmp eq i8 %c1, 79  ; 'O'
  %is_o = or i1 %o_lo, %o_hi
  %ko = and i1 %is_k, %is_o
  %r = zext i1 %ko to i32
  ret i32 %r
ret_neg:
  ret i32 -1
}

define dso_local i32 @plat_system_is_korean() minsize optsize nounwind {
entry:
  %r1 = call i32 @env_starts_ko(ptr @s_lc_all)
  %h1 = icmp sge i32 %r1, 0
  br i1 %h1, label %ret_r1, label %try2
ret_r1:
  ret i32 %r1
try2:
  %r2 = call i32 @env_starts_ko(ptr @s_lc_msg)
  %h2 = icmp sge i32 %r2, 0
  br i1 %h2, label %ret_r2, label %try3
ret_r2:
  ret i32 %r2
try3:
  %r3 = call i32 @env_starts_ko(ptr @s_lang_env)
  %h3 = icmp sge i32 %r3, 0
  %res = select i1 %h3, i32 %r3, i32 0
  ret i32 %res
}

; ============================================================================
; 32x32 "딮" Tray Icon Pixel Generator (ARGB32 Big-Endian for SNI)
; ============================================================================

define dso_local void @plat_build_tray_icon_argb_be(i32 %dark, ptr %out_4096) minsize optsize nounwind {
entry:
  %is_d = icmp ne i32 %dark, 0
  ; Dark panel -> white glyph (#FFFFFF); Light panel -> DeepL navy (#0F2B46)
  %r_col = select i1 %is_d, i8 -1, i8 15
  %g_col = select i1 %is_d, i8 -1, i8 43
  %b_col = select i1 %is_d, i8 -1, i8 70
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %loop ]
  %mp = getelementptr [1024 x i8], ptr @g_tray_mask, i64 0, i64 %i
  %a = load i8, ptr %mp, align 1
  %o = shl i64 %i, 2
  %p0 = getelementptr i8, ptr %out_4096, i64 %o
  %p1 = getelementptr i8, ptr %p0, i64 1
  %p2 = getelementptr i8, ptr %p0, i64 2
  %p3 = getelementptr i8, ptr %p0, i64 3
  %nz = icmp ne i8 %a, 0
  %rv = select i1 %nz, i8 %r_col, i8 0
  %gv = select i1 %nz, i8 %g_col, i8 0
  %bv = select i1 %nz, i8 %b_col, i8 0
  store i8 %a, ptr %p0, align 1
  store i8 %rv, ptr %p1, align 1
  store i8 %gv, ptr %p2, align 1
  store i8 %bv, ptr %p3, align 1
  %i1 = add nuw i64 %i, 1
  %more = icmp ult i64 %i1, 1024
  br i1 %more, label %loop, label %done
done:
  ret void
}

; ============================================================================
; Single-Instance & CLI Unix Socket IPC (delegated to lml-ext/linux)
; ============================================================================

define dso_local i32 @plat_ipc_try_send(ptr %cmd_u8) minsize optsize nounwind {
entry:
  %r = call i32 @lml_linux_ipc_try_send(ptr @s_app_id, ptr %cmd_u8)
  ret i32 %r
}

define internal i32 @on_ipc_readable(ptr %chan, i32 %cond, ptr %ud) minsize optsize nounwind {
entry:
  %buf = alloca [64 x i8], align 1
  %sfd = load i32, ptr @g_ipc_fd, align 4
  %ok_s = icmp sge i32 %sfd, 0
  br i1 %ok_s, label %acc, label %ret1
acc:
  %n = call i32 @lml_linux_ipc_accept_cmd(i32 %sfd, ptr %buf, i32 64, i32 50)
  %pos = icmp sgt i32 %n, 0
  br i1 %pos, label %fire, label %ret1
fire:
  %cb = load ptr, ptr @g_ipc_cb, align 8
  %hcb = icmp ne ptr %cb, null
  br i1 %hcb, label %call_cb, label %ret1
call_cb:
  call void %cb(ptr %buf)
  br label %ret1
ret1:
  ret i32 1
}

define dso_local i32 @plat_ipc_start_server(ptr %on_cmd_cb) minsize optsize nounwind {
entry:
  store ptr %on_cmd_cb, ptr @g_ipc_cb, align 8
  %fd = call i32 @lml_linux_ipc_listen(ptr @s_app_id, ptr @g_ipc_path, i32 108)
  %ok = icmp sge i32 %fd, 0
  br i1 %ok, label %watch, label %ret0
watch:
  store i32 %fd, ptr @g_ipc_fd, align 4
  %ch = call ptr @g_io_channel_unix_new(i32 %fd)
  %wid = call i32 @g_io_add_watch(ptr %ch, i32 1, ptr @on_ipc_readable, ptr null)
  call void @g_io_channel_unref(ptr %ch)
  store i32 %wid, ptr @g_ipc_watch, align 4
  ret i32 1
ret0:
  ret i32 0
}

define dso_local void @plat_ipc_stop_server() minsize optsize nounwind {
entry:
  %wid = load i32, ptr @g_ipc_watch, align 4
  %hw = icmp ne i32 %wid, 0
  br i1 %hw, label %rm_w, label %chk_fd
rm_w:
  %sr = call i32 @g_source_remove(i32 %wid)
  store i32 0, ptr @g_ipc_watch, align 4
  br label %chk_fd
chk_fd:
  %fd = load i32, ptr @g_ipc_fd, align 4
  %hf = icmp sge i32 %fd, 0
  br i1 %hf, label %cl_fd, label %done
cl_fd:
  call void @lml_linux_ipc_close(i32 %fd, ptr @g_ipc_path)
  store i32 -1, ptr @g_ipc_fd, align 4
  br label %done
done:
  ret void
}

; ============================================================================
; XDG Autostart (delegated to lml-ext/linux)
; ============================================================================

define dso_local i32 @plat_startup_is_enabled() minsize optsize nounwind {
entry:
  %r = call i32 @lml_linux_startup_is_enabled(ptr @s_app_id)
  ret i32 %r
}

define dso_local i32 @plat_startup_set_enabled(i32 %enable) minsize optsize nounwind {
entry:
  %r = call i32 @lml_linux_startup_set_enabled(ptr @s_app_id, ptr @s_app_name, i32 %enable)
  ret i32 %r
}

; ============================================================================
; Portals: Settings / GlobalShortcuts / RemoteDesktop v2 (via lml-ext/portal)
; ============================================================================

define dso_local i32 @plat_is_apps_dark() minsize optsize nounwind {
entry:
  %r = call i32 @lml_portal_color_scheme_dark()
  ret i32 %r
}

define internal void @on_portal_theme_trampoline(i32 %dark, ptr %ud) minsize optsize nounwind {
entry:
  %cb = load ptr, ptr @g_theme_cb, align 8
  %hc = icmp ne ptr %cb, null
  br i1 %hc, label %fire, label %done
fire:
  call void %cb(i32 %dark)
  br label %done
done:
  ret void
}

define dso_local void @plat_start_theme_watch(ptr %cb) minsize optsize nounwind {
entry:
  store ptr %cb, ptr @g_theme_cb, align 8
  call void @lml_portal_watch_color_scheme(ptr @on_portal_theme_trampoline, ptr null)
  ret void
}

define internal void @on_portal_shortcut_trampoline(ptr %ud) minsize optsize nounwind {
entry:
  %cb = load ptr, ptr @g_gs_cb, align 8
  %hc = icmp ne ptr %cb, null
  br i1 %hc, label %fire, label %done
fire:
  call void %cb()
  br label %done
done:
  ret void
}

define dso_local void @plat_start_global_shortcuts(ptr %cb) minsize optsize nounwind {
entry:
  store ptr %cb, ptr @g_gs_cb, align 8
  call void @lml_portal_shortcuts_start(ptr @s_gs_id, ptr @s_gs_desc, ptr @s_gs_trig, ptr @on_portal_shortcut_trampoline, ptr null)
  ret void
}

define internal i32 @build_rd_token_paths(ptr %dir, i32 %dcap, ptr %file, i32 %fcap) minsize optsize nounwind {
entry:
  %ok = call i32 @lml_fs_user_config_dir(ptr %dir, i32 %dcap)
  %has = icmp ne i32 %ok, 0
  br i1 %has, label %finish, label %ret0
finish:
  %a1 = call i32 @lml_str_append(ptr %dir, i32 %dcap, ptr @s_dp_dir)
  %f1 = call i32 @lml_str_copy(ptr %file, i32 %fcap, ptr %dir)
  %f2 = call i32 @lml_str_append(ptr %file, i32 %fcap, ptr @s_rd_tok_file)
  ret i32 1
ret0:
  ret i32 0
}

define internal void @on_rd_token_cb(ptr %tok, ptr %ud) minsize optsize nounwind {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %ok = call i32 @build_rd_token_paths(ptr %dir, i32 1024, ptr %file, i32 1024)
  %has = icmp ne i32 %ok, 0
  br i1 %has, label %chk_tok, label %done
chk_tok:
  %ht = icmp ne ptr %tok, null
  br i1 %ht, label %chk_len, label %do_del
chk_len:
  %len = call i32 @lml_str_len(ptr %tok)
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %do_save, label %do_del
do_save:
  %mk = call i32 @lml_fs_mkdir_p(ptr %dir, i32 448) ; 0700
  %wr = call i32 @lml_fs_write_file_atomic(ptr %file, ptr %tok, i32 %len, i32 384, ptr null) ; 0600
  br label %done
do_del:
  %rm = call i32 @lml_fs_remove(ptr %file)
  br label %done
done:
  ret void
}

define dso_local void @plat_start_remote_desktop() minsize optsize nounwind {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  %tok = alloca [256 x i8], align 1
  store i8 0, ptr %tok, align 1
  %ok = call i32 @build_rd_token_paths(ptr %dir, i32 1024, ptr %file, i32 1024)
  %has = icmp ne i32 %ok, 0
  br i1 %has, label %try_read, label %start_null
try_read:
  call void @lml_buf_init(ptr %buf)
  %rok = call i32 @lml_fs_read_file(ptr %file, ptr %buf, i32 512, ptr null)
  %r_good = icmp ne i32 %rok, 0
  br i1 %r_good, label %chk_data, label %free_null
chk_data:
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %dp, align 8
  %len = load i32, ptr %lp, align 4
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %copy_tok, label %free_null
copy_tok:
  %cp = call i32 @lml_str_copy(ptr %tok, i32 256, ptr %data)
  call void @lml_buf_free(ptr %buf)
  call void @lml_portal_rd_start(ptr %tok, ptr @on_rd_token_cb, ptr null)
  ret void
free_null:
  call void @lml_buf_free(ptr %buf)
  br label %start_null
start_null:
  call void @lml_portal_rd_start(ptr null, ptr @on_rd_token_cb, ptr null)
  ret void
}

define dso_local i32 @plat_remote_desktop_ready() minsize optsize nounwind {
entry:
  %r = call i32 @lml_portal_rd_is_ready()
  ret i32 %r
}

define dso_local i32 @plat_send_paste() minsize optsize nounwind {
entry:
  %rdy = call i32 @lml_portal_rd_is_ready()
  %ok = icmp ne i32 %rdy, 0
  br i1 %ok, label %do_paste, label %ret0
do_paste:
  %r = call i32 @lml_portal_rd_send_ctrl_key(i32 47) ; KEY_V = 47
  ret i32 %r
ret0:
  ret i32 0
}

define dso_local void @plat_stop_portals() minsize optsize nounwind {
entry:
  call void @lml_portal_stop()
  ret void
}

; ============================================================================
; Monitor Work Area & Anchor Capture (GDK3 logical DIP coordinates)
; ============================================================================

define dso_local void @plat_work_area_for_point(i32 %x, i32 %y, ptr %out_wa) minsize optsize nounwind {
entry:
  %gr = alloca %struct.GdkRect, align 4
  %disp = call ptr @gdk_display_get_default()
  %hd = icmp ne ptr %disp, null
  br i1 %hd, label %get_mon, label %fallback
get_mon:
  %m0 = call ptr @gdk_display_get_monitor_at_point(ptr %disp, i32 %x, i32 %y)
  %hm0 = icmp ne ptr %m0, null
  br i1 %hm0, label %got_mon, label %try_prim
try_prim:
  %m1 = call ptr @gdk_display_get_primary_monitor(ptr %disp)
  %hm1 = icmp ne ptr %m1, null
  br i1 %hm1, label %got_mon, label %try_zero
try_zero:
  %m2 = call ptr @gdk_display_get_monitor(ptr %disp, i32 0)
  %hm2 = icmp ne ptr %m2, null
  br i1 %hm2, label %got_mon, label %fallback
got_mon:
  %mon = phi ptr [ %m0, %get_mon ], [ %m1, %try_prim ], [ %m2, %try_zero ]
  call void @gdk_monitor_get_workarea(ptr %mon, ptr %gr)
  %gx = load i32, ptr %gr, align 4
  %gyp = getelementptr %struct.GdkRect, ptr %gr, i64 0, i32 1
  %gwp = getelementptr %struct.GdkRect, ptr %gr, i64 0, i32 2
  %ghp = getelementptr %struct.GdkRect, ptr %gr, i64 0, i32 3
  %gy = load i32, ptr %gyp, align 4
  %gw = load i32, ptr %gwp, align 4
  %gh = load i32, ptr %ghp, align 4
  %gr_x = add i32 %gx, %gw
  %gb_y = add i32 %gy, %gh
  %p0 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 0
  %p1 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 1
  %p2 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 2
  %p3 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 3
  %p4 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 4
  store i32 %gx, ptr %p0, align 4
  store i32 %gy, ptr %p1, align 4
  store i32 %gr_x, ptr %p2, align 4
  store i32 %gb_y, ptr %p3, align 4
  store float 1.0, ptr %p4, align 4 ; GTK3 uses logical DIP coordinates
  ret void
fallback:
  %f0 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 0
  %f1 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 1
  %f2 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 2
  %f3 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 3
  %f4 = getelementptr %struct.WorkArea, ptr %out_wa, i64 0, i32 4
  store i32 0, ptr %f0, align 4
  store i32 0, ptr %f1, align 4
  store i32 1920, ptr %f2, align 4
  store i32 1080, ptr %f3, align 4
  store float 1.0, ptr %f4, align 4
  ret void
}

define dso_local void @plat_capture_anchor(ptr %out_anchor) minsize optsize nounwind {
entry:
  %cx = alloca i32, align 4
  %cy = alloca i32, align 4
  store i32 400, ptr %cx, align 4
  store i32 300, ptr %cy, align 4
  %disp = call ptr @gdk_display_get_default()
  %hd = icmp ne ptr %disp, null
  br i1 %hd, label %get_seat, label %fill
get_seat:
  %seat = call ptr @gdk_display_get_default_seat(ptr %disp)
  %hs = icmp ne ptr %seat, null
  br i1 %hs, label %get_ptr, label %fill
get_ptr:
  %dev = call ptr @gdk_seat_get_pointer(ptr %seat)
  %hp = icmp ne ptr %dev, null
  br i1 %hp, label %get_pos, label %fill
get_pos:
  call void @gdk_device_get_position(ptr %dev, ptr null, ptr %cx, ptr %cy)
  br label %fill
fill:
  %x = load i32, ptr %cx, align 4
  %y = load i32, ptr %cy, align 4
  %px = getelementptr %struct.PopupAnchor, ptr %out_anchor, i64 0, i32 0
  %py = getelementptr %struct.PopupAnchor, ptr %out_anchor, i64 0, i32 1
  %wa = getelementptr %struct.PopupAnchor, ptr %out_anchor, i64 0, i32 2
  store i32 %x, ptr %px, align 4
  store i32 %y, ptr %py, align 4
  call void @plat_work_area_for_point(i32 %x, i32 %y, ptr %wa)
  ret void
}

; ============================================================================
; Selection Capture & Clipboard Copy (lml-ext/wayland + KDE Klipper + GTK3)
; ============================================================================

define internal ptr @u8_to_nonblank_utf16(ptr %u8, i32 %len) minsize optsize nounwind {
entry:
  %hu = icmp ne ptr %u8, null
  %pos = icmp sgt i32 %len, 0
  %ok = and i1 %hu, %pos
  br i1 %ok, label %conv, label %ret_null
conv:
  %w = call ptr @lml_utf8_to_utf16_alloc(ptr %u8, i32 %len)
  %hw = icmp ne ptr %w, null
  br i1 %hw, label %chk_bl, label %ret_null
chk_bl:
  %bl = call i32 @lml_wstr_is_blank(ptr %w)
  %is_bl = icmp ne i32 %bl, 0
  br i1 %is_bl, label %free_w, label %ret_w
free_w:
  call void @lml_free(ptr %w)
  ret ptr null
ret_w:
  ret ptr %w
ret_null:
  ret ptr null
}

define internal ptr @read_klipper_to_utf16() minsize optsize nounwind {
entry:
  %conn = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  %hc = icmp ne ptr %conn, null
  br i1 %hc, label %call_k, label %ret_null
call_k:
  %res = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_klip_bus, ptr @s_klip_path, ptr @s_klip_iface, ptr @s_klip_get, ptr null, ptr null, i32 0, i32 1000, ptr null, ptr null)
  call void @g_object_unref(ptr %conn)
  %hr = icmp ne ptr %res, null
  br i1 %hr, label %extract, label %ret_null
extract:
  %nc = call i64 @g_variant_n_children(ptr %res)
  %has_c = icmp ugt i64 %nc, 0
  br i1 %has_c, label %get_s, label %unref_null
get_s:
  %c0 = call ptr @g_variant_get_child_value(ptr %res, i64 0)
  %s = call ptr @g_variant_get_string(ptr %c0, ptr null)
  %hs = icmp ne ptr %s, null
  br i1 %hs, label %conv, label %unref_c0
conv:
  %len = call i32 @lml_str_len(ptr %s)
  %w = call ptr @u8_to_nonblank_utf16(ptr %s, i32 %len)
  call void @g_variant_unref(ptr %c0)
  call void @g_variant_unref(ptr %res)
  ret ptr %w
unref_c0:
  call void @g_variant_unref(ptr %c0)
  br label %unref_null
unref_null:
  call void @g_variant_unref(ptr %res)
  br label %ret_null
ret_null:
  ret ptr null
}

define internal i32 @write_klipper_u8(ptr %u8) minsize optsize nounwind {
entry:
  %tup_a = alloca [1 x ptr], align 8
  %conn = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  %hc = icmp ne ptr %conn, null
  br i1 %hc, label %call_k, label %ret0
call_k:
  %vs = call ptr @g_variant_new_string(ptr %u8)
  store ptr %vs, ptr %tup_a, align 8
  %args = call ptr @g_variant_new_tuple(ptr %tup_a, i64 1)
  %res = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_klip_bus, ptr @s_klip_path, ptr @s_klip_iface, ptr @s_klip_set, ptr %args, ptr null, i32 0, i32 1000, ptr null, ptr null)
  %hr = icmp ne ptr %res, null
  br i1 %hr, label %unref_r, label %unref_c
unref_r:
  call void @g_variant_unref(ptr %res)
  call void @g_object_unref(ptr %conn)
  ret i32 1
unref_c:
  call void @g_object_unref(ptr %conn)
  br label %ret0
ret0:
  ret i32 0
}

define internal ptr @read_gtk_clip_to_utf16(i64 %atom_id) minsize optsize nounwind {
entry:
  %atom = inttoptr i64 %atom_id to ptr
  %cb = call ptr @gtk_clipboard_get(ptr %atom)
  %hc = icmp ne ptr %cb, null
  br i1 %hc, label %wait, label %ret_null
wait:
  %txt = call ptr @gtk_clipboard_wait_for_text(ptr %cb)
  %ht = icmp ne ptr %txt, null
  br i1 %ht, label %conv, label %ret_null
conv:
  %len = call i32 @lml_str_len(ptr %txt)
  %w = call ptr @u8_to_nonblank_utf16(ptr %txt, i32 %len)
  call void @g_free(ptr %txt)
  ret ptr %w
ret_null:
  ret ptr null
}

; Trigger callback invoked by lml-ext/wayland once the data_control listener is armed.
define internal void @on_wl_capture_trigger(ptr %ud) minsize optsize nounwind {
entry:
  store i32 1, ptr %ud, align 4
  call void @lml_portal_rd_release_modifiers()
  %r1 = call i32 @lml_portal_rd_send_key(i32 66, i32 0) ; KEY_F8
  %r2 = call i32 @lml_portal_rd_send_key(i32 67, i32 0) ; KEY_F9
  %u0 = call i32 @usleep(i32 25000)
  %cc = call i32 @lml_portal_rd_send_ctrl_key(i32 46) ; KEY_C = 46
  ret void
}

define internal void @restore_clipboard_u8(ptr %prev_u8) minsize optsize nounwind {
entry:
  %hp = icmp ne ptr %prev_u8, null
  br i1 %hp, label %try_k, label %done
try_k:
  %k_ok = call i32 @write_klipper_u8(ptr %prev_u8)
  %k_has = icmp ne i32 %k_ok, 0
  br i1 %k_has, label %done, label %try_gtk
try_gtk:
  %cb_r = call ptr @gtk_clipboard_get(ptr inttoptr (i64 69 to ptr))
  %hcb_r = icmp ne ptr %cb_r, null
  br i1 %hcb_r, label %do_gtk, label %done
do_gtk:
  call void @gtk_clipboard_set_text(ptr %cb_r, ptr %prev_u8, i32 -1)
  call void @gtk_clipboard_store(ptr %cb_r)
  br label %done
done:
  ret void
}

; Captures selected text:
;   1. When RemoteDesktop portal is ready: Wayland data-control trigger capture
;      (snapshot clipboard -> release shortcut keys -> Ctrl+C -> wait -> restore)
;   2. Otherwise: Wayland Primary Selection -> Wayland Clipboard
;   3. GTK/GDK Primary Selection -> KDE Klipper D-Bus -> GTK/GDK Clipboard
define dso_local ptr @plat_capture_selection() minsize optsize nounwind {
entry:
  %triggered = alloca i32, align 4
  %prev_u8 = alloca ptr, align 8
  %out_len = alloca i32, align 4

  %rd_rdy = call i32 @lml_portal_rd_is_ready()
  %use_rd = icmp ne i32 %rd_rdy, 0
  br i1 %use_rd, label %try_rd_wl, label %try_wl_prim

try_rd_wl:
  store i32 0, ptr %triggered, align 4
  store ptr null, ptr %prev_u8, align 8
  store i32 0, ptr %out_len, align 4
  %u_rd = call ptr @lml_wl_clipboard_capture_trigger_u8(ptr @on_wl_capture_trigger, ptr %triggered, i32 400, ptr %prev_u8, ptr %out_len)
  %pv = load ptr, ptr %prev_u8, align 8
  %got_rd = icmp ne ptr %u_rd, null
  br i1 %got_rd, label %rd_got, label %rd_none

rd_got:
  call void @restore_clipboard_u8(ptr %pv)
  call void @lml_free(ptr %pv)
  %rd_len = load i32, ptr %out_len, align 4
  %w_rd = call ptr @u8_to_nonblank_utf16(ptr %u_rd, i32 %rd_len)
  call void @lml_free(ptr %u_rd)
  ret ptr %w_rd

rd_none:
  call void @lml_free(ptr %pv)
  ; If RemoteDesktop trigger actually ran on Wayland and no selection arrived, do not fall back to stale clipboard
  %was_tr = load i32, ptr %triggered, align 4
  %tr_b = icmp ne i32 %was_tr, 0
  br i1 %tr_b, label %ret_null, label %try_gtk_prim

try_wl_prim:
  store i32 0, ptr %out_len, align 4
  %u_p = call ptr @lml_wl_clipboard_read_u8(i32 1, ptr %out_len)
  %hp = icmp ne ptr %u_p, null
  br i1 %hp, label %conv_wl_p, label %try_wl_sel
conv_wl_p:
  %lp = load i32, ptr %out_len, align 4
  %wp = call ptr @u8_to_nonblank_utf16(ptr %u_p, i32 %lp)
  call void @lml_free(ptr %u_p)
  %hwp = icmp ne ptr %wp, null
  br i1 %hwp, label %ret_wp, label %try_wl_sel
ret_wp:
  ret ptr %wp

try_wl_sel:
  store i32 0, ptr %out_len, align 4
  %u_s = call ptr @lml_wl_clipboard_read_u8(i32 0, ptr %out_len)
  %hs = icmp ne ptr %u_s, null
  br i1 %hs, label %conv_wl_s, label %try_gtk_prim
conv_wl_s:
  %ls = load i32, ptr %out_len, align 4
  %ws = call ptr @u8_to_nonblank_utf16(ptr %u_s, i32 %ls)
  call void @lml_free(ptr %u_s)
  %hws = icmp ne ptr %ws, null
  br i1 %hws, label %ret_ws, label %try_gtk_prim
ret_ws:
  ret ptr %ws

try_gtk_prim:
  %w2 = call ptr @read_gtk_clip_to_utf16(i64 1) ; GDK_SELECTION_PRIMARY = 0x1
  %h2 = icmp ne ptr %w2, null
  br i1 %h2, label %ret2, label %try_klip
ret2:
  ret ptr %w2
try_klip:
  %w3 = call ptr @read_klipper_to_utf16()
  %h3 = icmp ne ptr %w3, null
  br i1 %h3, label %ret3, label %try_gtk_cb
ret3:
  ret ptr %w3
try_gtk_cb:
  %w4 = call ptr @read_gtk_clip_to_utf16(i64 69) ; GDK_SELECTION_CLIPBOARD = 0x45
  ret ptr %w4
ret_null:
  ret ptr null
}

; Copies UTF-16 text to clipboard (GTK3 + KDE Klipper D-Bus so it persists across focus changes).
define dso_local i32 @plat_copy_text(ptr %text_w) minsize optsize nounwind {
entry:
  %u8len = alloca i32, align 4
  %has = icmp ne ptr %text_w, null
  br i1 %has, label %conv, label %ret0
conv:
  %u8 = call ptr @lml_utf16_to_utf8_alloc(ptr %text_w, ptr %u8len)
  %hu = icmp ne ptr %u8, null
  br i1 %hu, label %do_copy, label %ret0
do_copy:
  %len = load i32, ptr %u8len, align 4
  %cb = call ptr @gtk_clipboard_get(ptr inttoptr (i64 69 to ptr))
  %hcb = icmp ne ptr %cb, null
  br i1 %hcb, label %set_gtk, label %set_klip
set_gtk:
  call void @gtk_clipboard_set_text(ptr %cb, ptr %u8, i32 %len)
  call void @gtk_clipboard_store(ptr %cb)
  br label %set_klip
set_klip:
  %kr = call i32 @write_klipper_u8(ptr %u8)
  call void @lml_free(ptr %u8)
  ret i32 1
ret0:
  ret i32 0
}
