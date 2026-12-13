; platform_linux.ll -- Linux desktop platform layer:
;   - Locale detection (LC_ALL/LC_MESSAGES/LANG)
;   - Embedded 32x32 "딮" tray icon ARGB32 big-endian renderer (dark/light)
;   - Single-instance Unix socket IPC server & CLI client (--translate/--settings/--quit)
;   - XDG Autostart .desktop management
;   - xdg-desktop-portal Settings (dark/light theme detection + live watch)
;   - xdg-desktop-portal GlobalShortcuts (Ctrl+F8 registration + Activated/Deactivated)
;   - xdg-desktop-portal RemoteDesktop v2 (Ctrl+C selection capture & Ctrl+V replace)
;   - Wayland/X11 selection capture (Primary Selection -> RemoteDesktop Ctrl+C -> Clipboard) & copy
;   - GDK cursor & monitor work area anchor capture

%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.GdkRect = type { i32, i32, i32, i32 }
%struct.ByteBuf = type { ptr, i32, i32 }
%struct.PollFd = type { i32, i16, i16 }
%struct.WlMessage = type { ptr, ptr, ptr }
%struct.WlInterface = type { ptr, i32, i32, ptr, i32, ptr }
%struct.WlOfferSlot = type { ptr, i32, [64 x i8] }
; 0: seat_name, 1: has_seat, 2: ext_name, 3: has_ext, 4: wlr_name, 5: wlr_ver, 6: has_wlr,
; 7: offer_cnt, 8: prim_offer, 9: sel_offer, 10: sel_changed, 11: slots[8]
%struct.WlCapState = type { i32, i32, i32, i32, i32, i32, i32, i32, ptr, ptr, i32, [8 x %struct.WlOfferSlot] }

; lml/core imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_buf_push_u8(ptr, i8)
declare i32 @lml_buf_push_bytes(ptr, ptr, i32)
declare i32 @lml_buf_push_cstr(ptr, ptr)
declare i32 @lml_buf_push_u32_dec(ptr, i32)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_append(ptr, i32, ptr)
declare i32 @lml_wstr_is_blank(ptr)
declare ptr @lml_utf8_to_utf16_alloc(ptr, i32)
declare ptr @lml_utf16_to_utf8_alloc(ptr, ptr)

; POSIX / libc imports
declare ptr @getenv(ptr)
declare i32 @getuid()
declare i32 @access(ptr, i32)
declare i32 @mkdir(ptr, i32)
declare i32 @open(ptr, i32, ...)
declare i64 @read(i32, ptr, i64)
declare i64 @write(i32, ptr, i64)
declare i32 @close(i32)
declare i32 @unlink(ptr)
declare i64 @readlink(ptr, ptr, i64)
declare i32 @socket(i32, i32, i32)
declare i32 @bind(i32, ptr, i32)
declare i32 @listen(i32, i32)
declare i32 @accept4(i32, ptr, ptr, i32)
declare i32 @connect(i32, ptr, i32)
declare i32 @pipe(ptr)
declare i32 @poll(ptr, i64, i32)
declare i32 @usleep(i32)

; Wayland client imports (ext_data_control_v1 + zwlr_data_control_v1)
@wl_registry_interface = external constant %struct.WlInterface
@wl_seat_interface = external constant %struct.WlInterface
declare ptr @wl_display_connect(ptr)
declare void @wl_display_disconnect(ptr)
declare i32 @wl_display_roundtrip(ptr)
declare i32 @wl_display_flush(ptr)
declare i32 @wl_display_get_fd(ptr)
declare i32 @wl_display_dispatch(ptr)
declare i32 @wl_display_dispatch_pending(ptr)
declare ptr @wl_proxy_marshal_flags(ptr, i32, ptr, i32, i32, ...)
declare i32 @wl_proxy_add_listener(ptr, ptr, ptr)
declare void @wl_proxy_destroy(ptr)

; GLib / GIO / GDBus imports
declare ptr @g_bus_get_sync(i32, ptr, ptr)
declare void @g_object_unref(ptr)
declare void @g_free(ptr)
declare ptr @g_io_channel_unix_new(i32)
declare void @g_io_channel_unref(ptr)
declare i32 @g_io_add_watch(ptr, i32, ptr, ptr)
declare i32 @g_timeout_add(i32, ptr, ptr)
declare i32 @g_source_remove(i32)
declare ptr @g_dbus_connection_call_sync(ptr, ptr, ptr, ptr, ptr, ptr, ptr, i32, i32, ptr, ptr)
declare void @g_dbus_connection_call(ptr, ptr, ptr, ptr, ptr, ptr, ptr, i32, i32, ptr, ptr, ptr)
declare i32 @g_dbus_connection_signal_subscribe(ptr, ptr, ptr, ptr, ptr, ptr, i32, ptr, ptr, ptr)
declare void @g_dbus_connection_signal_unsubscribe(ptr, i32)
declare ptr @g_variant_new_string(ptr)
declare ptr @g_variant_new_object_path(ptr)
declare ptr @g_variant_new_int32(i32)
declare ptr @g_variant_new_uint32(i32)
declare ptr @g_variant_new_variant(ptr)
declare ptr @g_variant_new_tuple(ptr, i64)
declare ptr @g_variant_new_dict_entry(ptr, ptr)
declare void @g_variant_builder_init(ptr, ptr)
declare void @g_variant_builder_add_value(ptr, ptr)
declare ptr @g_variant_builder_end(ptr)
declare ptr @g_variant_get_child_value(ptr, i64)
declare ptr @g_variant_get_variant(ptr)
declare i32 @g_variant_get_uint32(ptr)
declare ptr @g_variant_get_string(ptr, ptr)
declare i32 @g_variant_is_of_type(ptr, ptr)
declare ptr @g_variant_lookup_value(ptr, ptr, ptr)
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
@s_xdg_rt = private unnamed_addr constant [16 x i8] c"XDG_RUNTIME_DIR\00", align 1
@s_xdg_cfg = private unnamed_addr constant [16 x i8] c"XDG_CONFIG_HOME\00", align 1
@s_home = private unnamed_addr constant [5 x i8] c"HOME\00", align 1
@s_sock_sfx = private unnamed_addr constant [18 x i8] c"/deepl-popup.sock\00", align 1
@s_tmp_sock_pfx = private unnamed_addr constant [18 x i8] c"/tmp/deepl-popup-\00", align 1
@s_dot_sock = private unnamed_addr constant [6 x i8] c".sock\00", align 1

@s_dot_cfg = private unnamed_addr constant [9 x i8] c"/.config\00", align 1
@s_autostart_dir = private unnamed_addr constant [11 x i8] c"/autostart\00", align 1
@s_desktop_file = private unnamed_addr constant [21 x i8] c"/deepl-popup.desktop\00", align 1
@s_proc_exe = private unnamed_addr constant [15 x i8] c"/proc/self/exe\00", align 1
@s_desktop_hdr = private unnamed_addr constant [82 x i8] c"[Desktop Entry]\0AType=Application\0AName=DeepL Popup\0AComment=Quick DeepL translator\0A\00", align 1
@s_desktop_exec = private unnamed_addr constant [7 x i8] c"Exec=\22\00", align 1
@s_desktop_ftr = private unnamed_addr constant [41 x i8] c"\22\0ATerminal=false\0AX-GNOME-Autostart=true\0A\00", align 1

@s_wl_dpy_env = private unnamed_addr constant [16 x i8] c"WAYLAND_DISPLAY\00", align 1
@s_wl_seat = private unnamed_addr constant [8 x i8] c"wl_seat\00", align 1
@s_ext_mgr = private unnamed_addr constant [28 x i8] c"ext_data_control_manager_v1\00", align 1
@s_ext_dev = private unnamed_addr constant [27 x i8] c"ext_data_control_device_v1\00", align 1
@s_ext_off = private unnamed_addr constant [26 x i8] c"ext_data_control_offer_v1\00", align 1
@s_wlr_mgr = private unnamed_addr constant [29 x i8] c"zwlr_data_control_manager_v1\00", align 1
@s_wlr_dev = private unnamed_addr constant [28 x i8] c"zwlr_data_control_device_v1\00", align 1
@s_wlr_off = private unnamed_addr constant [27 x i8] c"zwlr_data_control_offer_v1\00", align 1
@s_wl_m_cs = private unnamed_addr constant [19 x i8] c"create_data_source\00", align 1
@s_wl_m_gd = private unnamed_addr constant [16 x i8] c"get_data_device\00", align 1
@s_wl_m_des = private unnamed_addr constant [8 x i8] c"destroy\00", align 1
@s_wl_m_ss = private unnamed_addr constant [14 x i8] c"set_selection\00", align 1
@s_wl_m_sps = private unnamed_addr constant [22 x i8] c"set_primary_selection\00", align 1
@s_wl_m_rcv = private unnamed_addr constant [8 x i8] c"receive\00", align 1
@s_wl_e_do = private unnamed_addr constant [11 x i8] c"data_offer\00", align 1
@s_wl_e_sel = private unnamed_addr constant [10 x i8] c"selection\00", align 1
@s_wl_e_fin = private unnamed_addr constant [9 x i8] c"finished\00", align 1
@s_wl_e_pri = private unnamed_addr constant [18 x i8] c"primary_selection\00", align 1
@s_wl_e_off = private unnamed_addr constant [6 x i8] c"offer\00", align 1
@s_wl_sig_n = private unnamed_addr constant [2 x i8] c"n\00", align 1
@s_wl_sig_no = private unnamed_addr constant [3 x i8] c"no\00", align 1
@s_wl_sig_qo = private unnamed_addr constant [3 x i8] c"?o\00", align 1
@s_wl_sig_sh = private unnamed_addr constant [3 x i8] c"sh\00", align 1
@s_wl_sig_s = private unnamed_addr constant [2 x i8] c"s\00", align 1
@s_mime_utf8 = private unnamed_addr constant [25 x i8] c"text/plain;charset=utf-8\00", align 1
@s_mime_u8str = private unnamed_addr constant [12 x i8] c"UTF8_STRING\00", align 1
@s_mime_plain = private unnamed_addr constant [11 x i8] c"text/plain\00", align 1
@s_klip_bus = private unnamed_addr constant [16 x i8] c"org.kde.klipper\00", align 1
@s_klip_path = private unnamed_addr constant [9 x i8] c"/klipper\00", align 1
@s_klip_iface = private unnamed_addr constant [24 x i8] c"org.kde.klipper.klipper\00", align 1
@s_klip_get = private unnamed_addr constant [21 x i8] c"getClipboardContents\00", align 1
@s_klip_set = private unnamed_addr constant [21 x i8] c"setClipboardContents\00", align 1

; Wayland ext_data_control_v1 & zwlr_data_control_v1 interface descriptors
@g_wl_null_types = private unnamed_addr constant [2 x ptr] [ptr null, ptr null], align 8
@g_wl_off_reqs = private unnamed_addr constant [2 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_m_rcv, ptr @s_wl_sig_sh, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_m_des, ptr @s_v_empty, ptr @g_wl_null_types }
], align 8
@g_wl_off_evts = private unnamed_addr constant [1 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_e_off, ptr @s_wl_sig_s, ptr @g_wl_null_types }
], align 8
@g_ext_off_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_ext_off, i32 1, i32 2, ptr @g_wl_off_reqs, i32 1, ptr @g_wl_off_evts
}, align 8
@g_wlr_off_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_wlr_off, i32 2, i32 2, ptr @g_wl_off_reqs, i32 1, ptr @g_wl_off_evts
}, align 8

@g_ext_off_types = private unnamed_addr constant [1 x ptr] [ptr @g_ext_off_iface], align 8
@g_wlr_off_types = private unnamed_addr constant [1 x ptr] [ptr @g_wlr_off_iface], align 8
@g_wl_dev_reqs = private unnamed_addr constant [3 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_m_ss, ptr @s_wl_sig_qo, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_m_des, ptr @s_v_empty, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_m_sps, ptr @s_wl_sig_qo, ptr @g_wl_null_types }
], align 8
@g_ext_dev_evts = private unnamed_addr constant [4 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_e_do, ptr @s_wl_sig_n, ptr @g_ext_off_types },
  %struct.WlMessage { ptr @s_wl_e_sel, ptr @s_wl_sig_qo, ptr @g_ext_off_types },
  %struct.WlMessage { ptr @s_wl_e_fin, ptr @s_v_empty, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_e_pri, ptr @s_wl_sig_qo, ptr @g_ext_off_types }
], align 8
@g_wlr_dev_evts = private unnamed_addr constant [4 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_e_do, ptr @s_wl_sig_n, ptr @g_wlr_off_types },
  %struct.WlMessage { ptr @s_wl_e_sel, ptr @s_wl_sig_qo, ptr @g_wlr_off_types },
  %struct.WlMessage { ptr @s_wl_e_fin, ptr @s_v_empty, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_e_pri, ptr @s_wl_sig_qo, ptr @g_wlr_off_types }
], align 8
@g_ext_dev_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_ext_dev, i32 1, i32 3, ptr @g_wl_dev_reqs, i32 4, ptr @g_ext_dev_evts
}, align 8
@g_wlr_dev_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_wlr_dev, i32 2, i32 3, ptr @g_wl_dev_reqs, i32 4, ptr @g_wlr_dev_evts
}, align 8

@g_ext_gd_types = private unnamed_addr constant [2 x ptr] [ptr @g_ext_dev_iface, ptr @wl_seat_interface], align 8
@g_wlr_gd_types = private unnamed_addr constant [2 x ptr] [ptr @g_wlr_dev_iface, ptr @wl_seat_interface], align 8
@g_ext_mgr_reqs = private unnamed_addr constant [3 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_m_cs, ptr @s_wl_sig_n, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_m_gd, ptr @s_wl_sig_no, ptr @g_ext_gd_types },
  %struct.WlMessage { ptr @s_wl_m_des, ptr @s_v_empty, ptr @g_wl_null_types }
], align 8
@g_wlr_mgr_reqs = private unnamed_addr constant [3 x %struct.WlMessage] [
  %struct.WlMessage { ptr @s_wl_m_cs, ptr @s_wl_sig_n, ptr @g_wl_null_types },
  %struct.WlMessage { ptr @s_wl_m_gd, ptr @s_wl_sig_no, ptr @g_wlr_gd_types },
  %struct.WlMessage { ptr @s_wl_m_des, ptr @s_v_empty, ptr @g_wl_null_types }
], align 8
@g_ext_mgr_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_ext_mgr, i32 1, i32 3, ptr @g_ext_mgr_reqs, i32 0, ptr null
}, align 8
@g_wlr_mgr_iface = private unnamed_addr constant %struct.WlInterface {
  ptr @s_wlr_mgr, i32 2, i32 3, ptr @g_wlr_mgr_reqs, i32 0, ptr null
}, align 8

@g_wl_reg_listener = private unnamed_addr constant [2 x ptr] [ptr @wl_on_reg_global, ptr @wl_on_reg_remove], align 8
@g_wl_off_listener = private unnamed_addr constant [1 x ptr] [ptr @wl_on_offer_mime], align 8
@g_wl_dev_listener = private unnamed_addr constant [4 x ptr] [ptr @wl_on_dev_offer, ptr @wl_on_dev_sel, ptr @wl_on_dev_fin, ptr @wl_on_dev_prim], align 8

; Portal D-Bus strings
@s_portal_bus = private unnamed_addr constant [31 x i8] c"org.freedesktop.portal.Desktop\00", align 1
@s_portal_path = private unnamed_addr constant [32 x i8] c"/org/freedesktop/portal/desktop\00", align 1
@s_portal_set = private unnamed_addr constant [32 x i8] c"org.freedesktop.portal.Settings\00", align 1
@s_portal_gs = private unnamed_addr constant [39 x i8] c"org.freedesktop.portal.GlobalShortcuts\00", align 1
@s_portal_req = private unnamed_addr constant [31 x i8] c"org.freedesktop.portal.Request\00", align 1
@s_m_readone = private unnamed_addr constant [8 x i8] c"ReadOne\00", align 1
@s_m_read = private unnamed_addr constant [5 x i8] c"Read\00", align 1
@s_sig_setchg = private unnamed_addr constant [15 x i8] c"SettingChanged\00", align 1
@s_ns_appear = private unnamed_addr constant [27 x i8] c"org.freedesktop.appearance\00", align 1
@s_k_scheme = private unnamed_addr constant [13 x i8] c"color-scheme\00", align 1
@s_m_csess = private unnamed_addr constant [14 x i8] c"CreateSession\00", align 1
@s_m_bshort = private unnamed_addr constant [14 x i8] c"BindShortcuts\00", align 1
@s_sig_resp = private unnamed_addr constant [9 x i8] c"Response\00", align 1
@s_sig_act = private unnamed_addr constant [10 x i8] c"Activated\00", align 1
@s_sig_deact = private unnamed_addr constant [12 x i8] c"Deactivated\00", align 1
@s_k_htok = private unnamed_addr constant [13 x i8] c"handle_token\00", align 1
@s_k_stok = private unnamed_addr constant [21 x i8] c"session_handle_token\00", align 1
@s_k_shnd = private unnamed_addr constant [15 x i8] c"session_handle\00", align 1
@s_k_desc = private unnamed_addr constant [12 x i8] c"description\00", align 1
@s_k_ptrig = private unnamed_addr constant [18 x i8] c"preferred_trigger\00", align 1
@s_v_tok_cs = private unnamed_addr constant [11 x i8] c"deepl_cs_1\00", align 1
@s_v_tok_ss = private unnamed_addr constant [11 x i8] c"deepl_ss_1\00", align 1
@s_v_tok_bs = private unnamed_addr constant [11 x i8] c"deepl_bs_1\00", align 1
@s_v_sid = private unnamed_addr constant [15 x i8] c"translate_text\00", align 1
@s_v_sdesc = private unnamed_addr constant [24 x i8] c"Translate selected text\00", align 1
@s_v_strig = private unnamed_addr constant [8 x i8] c"CTRL+F8\00", align 1
@s_v_empty = private unnamed_addr constant [1 x i8] c"\00", align 1
@vt_v = private unnamed_addr constant [2 x i8] c"v\00", align 1
@vt_u = private unnamed_addr constant [2 x i8] c"u\00", align 1
@vt_s = private unnamed_addr constant [2 x i8] c"s\00", align 1
@vt_asv = private unnamed_addr constant [6 x i8] c"a{sv}\00", align 1
@vt_gs_arr = private unnamed_addr constant [10 x i8] c"a(sa{sv})\00", align 1

; RemoteDesktop v2 portal strings
@s_portal_rd = private unnamed_addr constant [37 x i8] c"org.freedesktop.portal.RemoteDesktop\00", align 1
@s_portal_sess = private unnamed_addr constant [31 x i8] c"org.freedesktop.portal.Session\00", align 1
@s_m_seldev = private unnamed_addr constant [14 x i8] c"SelectDevices\00", align 1
@s_m_start = private unnamed_addr constant [6 x i8] c"Start\00", align 1
@s_m_nkk = private unnamed_addr constant [22 x i8] c"NotifyKeyboardKeycode\00", align 1
@s_m_close = private unnamed_addr constant [6 x i8] c"Close\00", align 1
@s_sig_closed = private unnamed_addr constant [7 x i8] c"Closed\00", align 1
@s_k_types = private unnamed_addr constant [6 x i8] c"types\00", align 1
@s_k_pmode = private unnamed_addr constant [13 x i8] c"persist_mode\00", align 1
@s_k_rtok = private unnamed_addr constant [14 x i8] c"restore_token\00", align 1
@s_k_devs = private unnamed_addr constant [8 x i8] c"devices\00", align 1
@s_v_rd_cs1 = private unnamed_addr constant [14 x i8] c"deepl_rd_cs_1\00", align 1
@s_v_rd_ss1 = private unnamed_addr constant [14 x i8] c"deepl_rd_ss_1\00", align 1
@s_v_rd_sd1 = private unnamed_addr constant [14 x i8] c"deepl_rd_sd_1\00", align 1
@s_v_rd_st1 = private unnamed_addr constant [14 x i8] c"deepl_rd_st_1\00", align 1
@s_v_rd_cs2 = private unnamed_addr constant [14 x i8] c"deepl_rd_cs_2\00", align 1
@s_v_rd_ss2 = private unnamed_addr constant [14 x i8] c"deepl_rd_ss_2\00", align 1
@s_v_rd_sd2 = private unnamed_addr constant [14 x i8] c"deepl_rd_sd_2\00", align 1
@s_v_rd_st2 = private unnamed_addr constant [14 x i8] c"deepl_rd_st_2\00", align 1
@s_dp_dir = private unnamed_addr constant [13 x i8] c"/deepl-popup\00", align 1
@s_rd_tok_file = private unnamed_addr constant [10 x i8] c"/rd_token\00", align 1

; Module globals
@g_ipc_fd = internal global i32 -1, align 4
@g_ipc_watch = internal global i32 0, align 4
@g_ipc_cb = internal global ptr null, align 8
@g_ipc_path = internal global [108 x i8] zeroinitializer, align 1

@g_portal_conn = internal global ptr null, align 8
@g_theme_sub = internal global i32 0, align 4
@g_theme_cb = internal global ptr null, align 8
@g_gs_act_sub = internal global i32 0, align 4
@g_gs_deact_sub = internal global i32 0, align 4
@g_gs_req_sub = internal global i32 0, align 4
@g_gs_fire_tm = internal global i32 0, align 4
@g_gs_cb = internal global ptr null, align 8
@g_gs_cs_req = internal global [256 x i8] zeroinitializer, align 1
@g_gs_sess = internal global [256 x i8] zeroinitializer, align 1

; RemoteDesktop session state
@g_rd_req_sub = internal global i32 0, align 4
@g_rd_cls_sub = internal global i32 0, align 4
@g_rd_cs_req = internal global [256 x i8] zeroinitializer, align 1
@g_rd_sd_req = internal global [256 x i8] zeroinitializer, align 1
@g_rd_st_req = internal global [256 x i8] zeroinitializer, align 1
@g_rd_sess = internal global [256 x i8] zeroinitializer, align 1
@g_rd_tok_used = internal global i32 0, align 4
@g_rd_retried = internal global i32 0, align 4
@g_rd_ready = internal global i32 0, align 4

; ============================================================================
; OS Identity & System Locale
; ============================================================================

define dso_local i32 @plat_is_linux() minsize optsize {
entry:
  ret i32 1
}

define internal i32 @env_starts_ko(ptr %name) minsize optsize {
entry:
  %v = call ptr @getenv(ptr %name)
  %ok = icmp ne ptr %v, null
  br i1 %ok, label %chk, label %ret_neg
chk:
  %c0 = load i8, ptr %v, align 1
  %empty = icmp eq i8 %c0, 0
  br i1 %empty, label %ret_neg, label %chk2
chk2:
  %p1 = getelementptr i8, ptr %v, i64 1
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

define dso_local i32 @plat_system_is_korean() minsize optsize {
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

define dso_local void @plat_build_tray_icon_argb_be(i32 %dark, ptr %out_4096) minsize optsize {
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
; Single-Instance & CLI Unix Socket IPC
; ============================================================================

define internal void @build_ipc_sock_path(ptr %out, i32 %cap) minsize optsize {
entry:
  %ubuf = alloca %struct.ByteBuf, align 8
  %rt = call ptr @getenv(ptr @s_xdg_rt)
  %has_rt = icmp ne ptr %rt, null
  br i1 %has_rt, label %chk_rt0, label %fallback
chk_rt0:
  %c0 = load i8, ptr %rt, align 1
  %ne = icmp ne i8 %c0, 0
  br i1 %ne, label %use_rt, label %fallback
use_rt:
  %a1 = call i32 @lml_str_copy(ptr %out, i32 %cap, ptr %rt)
  %a2 = call i32 @lml_str_append(ptr %out, i32 %cap, ptr @s_sock_sfx)
  ret void
fallback:
  call void @lml_buf_init(ptr %ubuf)
  %uid = call i32 @getuid()
  %b1 = call i32 @lml_buf_push_cstr(ptr %ubuf, ptr @s_tmp_sock_pfx)
  %b2 = call i32 @lml_buf_push_u32_dec(ptr %ubuf, i32 %uid)
  %b3 = call i32 @lml_buf_push_cstr(ptr %ubuf, ptr @s_dot_sock)
  %dp = getelementptr %struct.ByteBuf, ptr %ubuf, i32 0, i32 0
  %s = load ptr, ptr %dp, align 8
  %cp = call i32 @lml_str_copy(ptr %out, i32 %cap, ptr %s)
  call void @lml_buf_free(ptr %ubuf)
  ret void
}

define dso_local i32 @plat_ipc_try_send(ptr %cmd_u8) minsize optsize {
entry:
  %sa = alloca [110 x i8], align 2
  %z = call ptr @memset(ptr %sa, i32 0, i64 110)
  store i16 1, ptr %sa, align 2 ; AF_UNIX = 1
  %sp = getelementptr i8, ptr %sa, i64 2
  call void @build_ipc_sock_path(ptr %sp, i32 108)
  ; AF_UNIX(1), SOCK_STREAM(1)|SOCK_CLOEXEC(524288) = 524289
  %fd = call i32 @socket(i32 1, i32 524289, i32 0)
  %fok = icmp sge i32 %fd, 0
  br i1 %fok, label %do_conn, label %ret0
do_conn:
  %cr = call i32 @connect(i32 %fd, ptr %sa, i32 110)
  %cok = icmp eq i32 %cr, 0
  br i1 %cok, label %do_send, label %fail_cl
do_send:
  %len = call i32 @lml_str_len(ptr %cmd_u8)
  %l64 = sext i32 %len to i64
  %wr = call i64 @write(i32 %fd, ptr %cmd_u8, i64 %l64)
  %cl1 = call i32 @close(i32 %fd)
  ret i32 1
fail_cl:
  %cl0 = call i32 @close(i32 %fd)
  br label %ret0
ret0:
  ret i32 0
}

define internal i32 @on_ipc_readable(ptr %chan, i32 %cond, ptr %ud) minsize optsize {
entry:
  %buf = alloca [64 x i8], align 1
  %pfd = alloca %struct.PollFd, align 4
  %sfd = load i32, ptr @g_ipc_fd, align 4
  %ok_s = icmp sge i32 %sfd, 0
  br i1 %ok_s, label %acc, label %ret1
acc:
  ; SOCK_NONBLOCK(2048) | SOCK_CLOEXEC(524288) = 526336
  %cfd = call i32 @accept4(i32 %sfd, ptr null, ptr null, i32 526336)
  %ok_c = icmp sge i32 %cfd, 0
  br i1 %ok_c, label %wait_rd, label %ret1
wait_rd:
  %pf_fd = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 0
  %pf_ev = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 1
  %pf_re = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 2
  store i32 %cfd, ptr %pf_fd, align 4
  store i16 1, ptr %pf_ev, align 2 ; POLLIN
  store i16 0, ptr %pf_re, align 2
  %pv = call i32 @poll(ptr %pfd, i64 1, i32 50)
  %ready = icmp sgt i32 %pv, 0
  br i1 %ready, label %rd, label %close_idle
close_idle:
  %cl0 = call i32 @close(i32 %cfd)
  br label %ret1
rd:
  %n = call i64 @read(i32 %cfd, ptr %buf, i64 63)
  %cl = call i32 @close(i32 %cfd)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %fire, label %ret1
fire:
  %np = getelementptr [64 x i8], ptr %buf, i64 0, i64 %n
  store i8 0, ptr %np, align 1
  %cb = load ptr, ptr @g_ipc_cb, align 8
  %hcb = icmp ne ptr %cb, null
  br i1 %hcb, label %call_cb, label %ret1
call_cb:
  call void %cb(ptr %buf)
  br label %ret1
ret1:
  ret i32 1 ; keep watch alive
}

define dso_local i32 @plat_ipc_start_server(ptr %on_cmd_cb) minsize optsize {
entry:
  %sa = alloca [110 x i8], align 2
  store ptr %on_cmd_cb, ptr @g_ipc_cb, align 8
  %z = call ptr @memset(ptr %sa, i32 0, i64 110)
  store i16 1, ptr %sa, align 2
  %sp = getelementptr i8, ptr %sa, i64 2
  call void @build_ipc_sock_path(ptr %sp, i32 108)
  %cp = call i32 @lml_str_copy(ptr @g_ipc_path, i32 108, ptr %sp)
  %ul = call i32 @unlink(ptr @g_ipc_path)
  ; SOCK_STREAM(1)|SOCK_CLOEXEC(524288)|SOCK_NONBLOCK(2048) = 526337
  %fd = call i32 @socket(i32 1, i32 526337, i32 0)
  %fok = icmp sge i32 %fd, 0
  br i1 %fok, label %do_bind, label %ret0
do_bind:
  %br = call i32 @bind(i32 %fd, ptr %sa, i32 110)
  %bok = icmp eq i32 %br, 0
  br i1 %bok, label %do_listen, label %fail_cl
do_listen:
  %lr = call i32 @listen(i32 %fd, i32 8)
  %lok = icmp eq i32 %lr, 0
  br i1 %lok, label %watch, label %fail_cl
watch:
  store i32 %fd, ptr @g_ipc_fd, align 4
  %ch = call ptr @g_io_channel_unix_new(i32 %fd)
  %wid = call i32 @g_io_add_watch(ptr %ch, i32 1, ptr @on_ipc_readable, ptr null) ; G_IO_IN = 1
  call void @g_io_channel_unref(ptr %ch)
  store i32 %wid, ptr @g_ipc_watch, align 4
  ret i32 1
fail_cl:
  %cl = call i32 @close(i32 %fd)
  br label %ret0
ret0:
  ret i32 0
}

define dso_local void @plat_ipc_stop_server() minsize optsize {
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
  %cl = call i32 @close(i32 %fd)
  store i32 -1, ptr @g_ipc_fd, align 4
  %ul = call i32 @unlink(ptr @g_ipc_path)
  br label %done
done:
  ret void
}

; ============================================================================
; XDG Autostart (~/.config/autostart/deepl-popup.desktop)
; ============================================================================

define internal void @build_autostart_paths(ptr %dir, i32 %dcap, ptr %file, i32 %fcap) minsize optsize {
entry:
  %xdg = call ptr @getenv(ptr @s_xdg_cfg)
  %hx = icmp ne ptr %xdg, null
  br i1 %hx, label %chk_x0, label %try_h
chk_x0:
  %x0 = load i8, ptr %xdg, align 1
  %xne = icmp ne i8 %x0, 0
  br i1 %xne, label %use_x, label %try_h
use_x:
  %c1 = call i32 @lml_str_copy(ptr %dir, i32 %dcap, ptr %xdg)
  br label %finish
try_h:
  %home = call ptr @getenv(ptr @s_home)
  %hh = icmp ne ptr %home, null
  br i1 %hh, label %use_h, label %empty
use_h:
  %c2 = call i32 @lml_str_copy(ptr %dir, i32 %dcap, ptr %home)
  %a1 = call i32 @lml_str_append(ptr %dir, i32 %dcap, ptr @s_dot_cfg)
  br label %finish
empty:
  store i8 0, ptr %dir, align 1
  store i8 0, ptr %file, align 1
  ret void
finish:
  %a2 = call i32 @lml_str_append(ptr %dir, i32 %dcap, ptr @s_autostart_dir)
  %f1 = call i32 @lml_str_copy(ptr %file, i32 %fcap, ptr %dir)
  %f2 = call i32 @lml_str_append(ptr %file, i32 %fcap, ptr @s_desktop_file)
  ret void
}

define dso_local i32 @plat_startup_is_enabled() minsize optsize {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  call void @build_autostart_paths(ptr %dir, i32 1024, ptr %file, i32 1024)
  %c0 = load i8, ptr %file, align 1
  %ok = icmp ne i8 %c0, 0
  br i1 %ok, label %chk, label %ret0
chk:
  %ac = call i32 @access(ptr %file, i32 0)
  %ex = icmp eq i32 %ac, 0
  %r = zext i1 %ex to i32
  ret i32 %r
ret0:
  ret i32 0
}

define internal void @mkdir_parents(ptr %path, i32 %mode) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i64 [ 1, %entry ], [ %i1, %next ]
  %p = getelementptr i8, ptr %path, i64 %i
  %c = load i8, ptr %p, align 1
  %is_end = icmp eq i8 %c, 0
  br i1 %is_end, label %final_mk, label %chk_sep
chk_sep:
  %is_sl = icmp eq i8 %c, 47 ; '/'
  br i1 %is_sl, label %do_sub, label %next
do_sub:
  store i8 0, ptr %p, align 1
  %m0 = call i32 @mkdir(ptr %path, i32 %mode)
  store i8 47, ptr %p, align 1
  br label %next
next:
  %i1 = add i64 %i, 1
  br label %loop
final_mk:
  %m1 = call i32 @mkdir(ptr %path, i32 %mode)
  ret void
}

; Escapes an executable path for a double-quoted Exec="..." argument per the
; freedesktop Desktop Entry Specification (string-value + quoted-arg escaping).
define internal i32 @push_desktop_exec_escaped(ptr %buf, ptr %exe) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %step ]
  %p = getelementptr i8, ptr %exe, i64 %i
  %c = load i8, ptr %p, align 1
  %done = icmp eq i8 %c, 0
  br i1 %done, label %ret1, label %chk_bs
chk_bs:
  %is_bs = icmp eq i8 %c, 92 ; '\'
  br i1 %is_bs, label %emit_bs4, label %chk_q
emit_bs4:
  %e1 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %e2 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %e3 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %e4 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %ok12 = and i32 %e1, %e2
  %ok34 = and i32 %e3, %e4
  %ok_bs = and i32 %ok12, %ok34
  br label %chk_ok
chk_q:
  %is_dq = icmp eq i8 %c, 34 ; '"'
  %is_dl = icmp eq i8 %c, 36 ; '$'
  %is_bt = icmp eq i8 %c, 96 ; '`'
  %q1 = or i1 %is_dq, %is_dl
  %need_esc = or i1 %q1, %is_bt
  br i1 %need_esc, label %emit_esc, label %emit_raw
emit_esc:
  %s1 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %s2 = call i32 @lml_buf_push_u8(ptr %buf, i8 92)
  %s3 = call i32 @lml_buf_push_u8(ptr %buf, i8 %c)
  %ok_s12 = and i32 %s1, %s2
  %ok_es = and i32 %ok_s12, %s3
  br label %chk_ok
emit_raw:
  %ok_rw = call i32 @lml_buf_push_u8(ptr %buf, i8 %c)
  br label %chk_ok
chk_ok:
  %ok = phi i32 [ %ok_bs, %emit_bs4 ], [ %ok_es, %emit_esc ], [ %ok_rw, %emit_raw ]
  %good = icmp ne i32 %ok, 0
  br i1 %good, label %step, label %ret0
step:
  %i1 = add i64 %i, 1
  br label %loop
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @plat_startup_set_enabled(i32 %enable) minsize optsize {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %exe = alloca [1024 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  call void @build_autostart_paths(ptr %dir, i32 1024, ptr %file, i32 1024)
  %c0 = load i8, ptr %file, align 1
  %ok = icmp ne i8 %c0, 0
  br i1 %ok, label %dispatch, label %ret0
dispatch:
  %en = icmp ne i32 %enable, 0
  br i1 %en, label %do_enable, label %do_disable
do_disable:
  %ul = call i32 @unlink(ptr %file)
  ret i32 1
do_enable:
  call void @mkdir_parents(ptr %dir, i32 493) ; 0755
  %n = call i64 @readlink(ptr @s_proc_exe, ptr %exe, i64 1023)
  %nok = icmp sgt i64 %n, 0
  br i1 %nok, label %write_d, label %ret0
write_d:
  %np = getelementptr [1024 x i8], ptr %exe, i64 0, i64 %n
  store i8 0, ptr %np, align 1
  call void @lml_buf_init(ptr %buf)
  %b1 = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_desktop_hdr)
  %b2 = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_desktop_exec)
  %b3 = call i32 @push_desktop_exec_escaped(ptr %buf, ptr %exe)
  %b4 = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_desktop_ftr)
  %b12 = and i32 %b1, %b2
  %b34 = and i32 %b3, %b4
  %bok = and i32 %b12, %b34
  %bgood = icmp ne i32 %bok, 0
  br i1 %bgood, label %open_d, label %fail_buf
open_d:
  ; O_WRONLY|O_CREAT|O_TRUNC|O_CLOEXEC = 524865, mode 0644 (420)
  %fd = call i32 (ptr, i32, ...) @open(ptr %file, i32 524865, i32 420)
  %fok = icmp sge i32 %fd, 0
  br i1 %fok, label %do_wr, label %fail_buf
do_wr:
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %d = load ptr, ptr %dp, align 8
  %l = load i32, ptr %lp, align 4
  %l64 = sext i32 %l to i64
  %wr = call i64 @write(i32 %fd, ptr %d, i64 %l64)
  %cl = call i32 @close(i32 %fd)
  call void @lml_buf_free(ptr %buf)
  %wok = icmp eq i64 %wr, %l64
  %res = zext i1 %wok to i32
  ret i32 %res
fail_buf:
  call void @lml_buf_free(ptr %buf)
  br label %ret0
ret0:
  ret i32 0
}

; ============================================================================
; xdg-desktop-portal Settings (Dark Mode Detection & Live Watch)
; ============================================================================

define internal ptr @ensure_portal_conn() minsize optsize {
entry:
  %c = load ptr, ptr @g_portal_conn, align 8
  %ok = icmp ne ptr %c, null
  br i1 %ok, label %ret_c, label %open
open:
  %nc = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  store ptr %nc, ptr @g_portal_conn, align 8
  ret ptr %nc
ret_c:
  ret ptr %c
}

; Unwraps 1 or 2 nested GVariant 'v' containers and returns uint32 (1 = dark).
define internal i32 @unwrap_color_scheme(ptr %v_in) minsize optsize {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %v_in, %entry ], [ %inner, %unwrap ]
  %owned = phi i32 [ 0, %entry ], [ 1, %unwrap ]
  %is_v = call i32 @g_variant_is_of_type(ptr %cur, ptr @vt_v)
  %vb = icmp ne i32 %is_v, 0
  br i1 %vb, label %unwrap, label %chk_u
unwrap:
  %inner = call ptr @g_variant_get_variant(ptr %cur)
  %was_own = icmp ne i32 %owned, 0
  br i1 %was_own, label %unref_prev, label %loop
unref_prev:
  call void @g_variant_unref(ptr %cur)
  br label %loop
chk_u:
  %is_u = call i32 @g_variant_is_of_type(ptr %cur, ptr @vt_u)
  %ub = icmp ne i32 %is_u, 0
  br i1 %ub, label %read_u, label %fin_zero
read_u:
  %val = call i32 @g_variant_get_uint32(ptr %cur)
  %dark = icmp eq i32 %val, 1
  %res_d = zext i1 %dark to i32
  br label %fin
fin_zero:
  br label %fin
fin:
  %res = phi i32 [ %res_d, %read_u ], [ 0, %fin_zero ]
  %own_end = icmp ne i32 %owned, 0
  br i1 %own_end, label %unref_end, label %ret_res
unref_end:
  call void @g_variant_unref(ptr %cur)
  br label %ret_res
ret_res:
  ret i32 %res
}

define dso_local i32 @plat_is_apps_dark() minsize optsize {
entry:
  %args = alloca [2 x ptr], align 8
  %conn = call ptr @ensure_portal_conn()
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %call_p, label %ret0
call_p:
  %v1 = call ptr @g_variant_new_string(ptr @s_ns_appear)
  %v2 = call ptr @g_variant_new_string(ptr @s_k_scheme)
  %a0 = getelementptr [2 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [2 x ptr], ptr %args, i64 0, i64 1
  store ptr %v1, ptr %a0, align 8
  store ptr %v2, ptr %a1, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 2)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_set, ptr @s_m_readone, ptr %tup, ptr null, i32 0, i32 1500, ptr null, ptr null)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %parse, label %try_read
try_read:
  %v1b = call ptr @g_variant_new_string(ptr @s_ns_appear)
  %v2b = call ptr @g_variant_new_string(ptr @s_k_scheme)
  store ptr %v1b, ptr %a0, align 8
  store ptr %v2b, ptr %a1, align 8
  %tup2 = call ptr @g_variant_new_tuple(ptr %args, i64 2)
  %rep2 = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_set, ptr @s_m_read, ptr %tup2, ptr null, i32 0, i32 1500, ptr null, ptr null)
  %r2ok = icmp ne ptr %rep2, null
  br i1 %r2ok, label %parse, label %ret0
parse:
  %r = phi ptr [ %rep, %call_p ], [ %rep2, %try_read ]
  %c0 = call ptr @g_variant_get_child_value(ptr %r, i64 0)
  %dark = call i32 @unwrap_color_scheme(ptr %c0)
  call void @g_variant_unref(ptr %c0)
  call void @g_variant_unref(ptr %r)
  ret i32 %dark
ret0:
  ret i32 0
}

define internal void @on_setting_changed(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  %c0 = call ptr @g_variant_get_child_value(ptr %params, i64 0)
  %c1 = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %ns = call ptr @g_variant_get_string(ptr %c0, ptr null)
  %key = call ptr @g_variant_get_string(ptr %c1, ptr null)
  %m1 = call i32 @lml_str_eq(ptr %ns, ptr @s_ns_appear)
  %m2 = call i32 @lml_str_eq(ptr %key, ptr @s_k_scheme)
  call void @g_variant_unref(ptr %c0)
  call void @g_variant_unref(ptr %c1)
  %both = and i32 %m1, %m2
  %match = icmp ne i32 %both, 0
  br i1 %match, label %fire, label %done
fire:
  %c2 = call ptr @g_variant_get_child_value(ptr %params, i64 2)
  %dark = call i32 @unwrap_color_scheme(ptr %c2)
  call void @g_variant_unref(ptr %c2)
  %cb = load ptr, ptr @g_theme_cb, align 8
  %hcb = icmp ne ptr %cb, null
  br i1 %hcb, label %call_cb, label %done
call_cb:
  call void %cb(i32 %dark)
  br label %done
done:
  ret void
}

define dso_local void @plat_start_theme_watch(ptr %on_dark_cb) minsize optsize {
entry:
  store ptr %on_dark_cb, ptr @g_theme_cb, align 8
  %conn = call ptr @ensure_portal_conn()
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %sub, label %done
sub:
  %sid = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_set, ptr @s_sig_setchg, ptr @s_portal_path, ptr null, i32 0, ptr @on_setting_changed, ptr null, ptr null)
  store i32 %sid, ptr @g_theme_sub, align 4
  br label %done
done:
  ret void
}

; ============================================================================
; xdg-desktop-portal GlobalShortcuts (Ctrl+F8 on Wayland/KDE)
; ============================================================================

define internal void @gs_dict_str(ptr %builder, ptr %k, ptr %v) minsize optsize {
entry:
  %vk = call ptr @g_variant_new_string(ptr %k)
  %vs = call ptr @g_variant_new_string(ptr %v)
  %vv = call ptr @g_variant_new_variant(ptr %vs)
  %de = call ptr @g_variant_new_dict_entry(ptr %vk, ptr %vv)
  call void @g_variant_builder_add_value(ptr %builder, ptr %de)
  ret void
}

define internal i32 @on_gs_fire_timer(ptr %ud) minsize optsize {
entry:
  store i32 0, ptr @g_gs_fire_tm, align 4
  %cb = load ptr, ptr @g_gs_cb, align 8
  %ok = icmp ne ptr %cb, null
  br i1 %ok, label %fire, label %done
fire:
  call void %cb()
  br label %done
done:
  ret i32 0
}

define internal void @gs_cancel_fire_timer() minsize optsize {
entry:
  %t = load i32, ptr @g_gs_fire_tm, align 4
  %has = icmp ne i32 %t, 0
  br i1 %has, label %rm, label %done
rm:
  store i32 0, ptr @g_gs_fire_tm, align 4
  %r = call i32 @g_source_remove(i32 %t)
  br label %done
done:
  ret void
}

define internal void @on_gs_activated(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  %c1 = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %sid = call ptr @g_variant_get_string(ptr %c1, ptr null)
  %eq = call i32 @lml_str_eq(ptr %sid, ptr @s_v_sid)
  call void @g_variant_unref(ptr %c1)
  %match = icmp ne i32 %eq, 0
  br i1 %match, label %sched, label %done
sched:
  ; Arm a 300ms fallback timer; Deactivated (key release) accelerates it to 30ms
  ; so physical hotkey keys are released before synthetic Ctrl+C is injected.
  call void @gs_cancel_fire_timer()
  %tid = call i32 @g_timeout_add(i32 300, ptr @on_gs_fire_timer, ptr null)
  store i32 %tid, ptr @g_gs_fire_tm, align 4
  br label %done
done:
  ret void
}

define internal void @on_gs_deactivated(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  %c1 = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %sid = call ptr @g_variant_get_string(ptr %c1, ptr null)
  %eq = call i32 @lml_str_eq(ptr %sid, ptr @s_v_sid)
  call void @g_variant_unref(ptr %c1)
  %match = icmp ne i32 %eq, 0
  br i1 %match, label %chk_pend, label %done
chk_pend:
  %t = load i32, ptr @g_gs_fire_tm, align 4
  %pend = icmp ne i32 %t, 0
  br i1 %pend, label %accel, label %done
accel:
  call void @gs_cancel_fire_timer()
  %tid = call i32 @g_timeout_add(i32 30, ptr @on_gs_fire_timer, ptr null)
  store i32 %tid, ptr @g_gs_fire_tm, align 4
  br label %done
done:
  ret void
}

define internal void @gs_call_bind(ptr %conn) minsize optsize {
entry:
  %b_sopts = alloca [128 x i8], align 8
  %b_sarr = alloca [128 x i8], align 8
  %b_opts = alloca [128 x i8], align 8
  %s_tup = alloca [2 x ptr], align 8
  %args = alloca [4 x ptr], align 8

  ; Shortcut entry: ("translate_text", {"description": <...>, "preferred_trigger": <"CTRL+F8">})
  call void @g_variant_builder_init(ptr %b_sopts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_sopts, ptr @s_k_desc, ptr @s_v_sdesc)
  call void @gs_dict_str(ptr %b_sopts, ptr @s_k_ptrig, ptr @s_v_strig)
  %v_sopts = call ptr @g_variant_builder_end(ptr %b_sopts)
  %v_sid = call ptr @g_variant_new_string(ptr @s_v_sid)
  %st0 = getelementptr [2 x ptr], ptr %s_tup, i64 0, i64 0
  %st1 = getelementptr [2 x ptr], ptr %s_tup, i64 0, i64 1
  store ptr %v_sid, ptr %st0, align 8
  store ptr %v_sopts, ptr %st1, align 8
  %v_se = call ptr @g_variant_new_tuple(ptr %s_tup, i64 2)

  call void @g_variant_builder_init(ptr %b_sarr, ptr @vt_gs_arr)
  call void @g_variant_builder_add_value(ptr %b_sarr, ptr %v_se)
  %v_sarr = call ptr @g_variant_builder_end(ptr %b_sarr)

  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_htok, ptr @s_v_tok_bs)
  %v_opts = call ptr @g_variant_builder_end(ptr %b_opts)

  %v_sess = call ptr @g_variant_new_object_path(ptr @g_gs_sess)
  %v_pwin = call ptr @g_variant_new_string(ptr @s_v_empty)
  %a0 = getelementptr [4 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [4 x ptr], ptr %args, i64 0, i64 1
  %a2 = getelementptr [4 x ptr], ptr %args, i64 0, i64 2
  %a3 = getelementptr [4 x ptr], ptr %args, i64 0, i64 3
  store ptr %v_sess, ptr %a0, align 8
  store ptr %v_sarr, ptr %a1, align 8
  store ptr %v_pwin, ptr %a2, align 8
  store ptr %v_opts, ptr %a3, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 4)
  call void @g_dbus_connection_call(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_gs, ptr @s_m_bshort, ptr %tup, ptr null, i32 0, i32 10000, ptr null, ptr null, ptr null)
  ret void
}

define internal void @on_gs_request_resp(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  %c0 = call ptr @g_variant_get_child_value(ptr %params, i64 0)
  %code = call i32 @g_variant_get_uint32(ptr %c0)
  call void @g_variant_unref(ptr %c0)
  %ok = icmp eq i32 %code, 0
  br i1 %ok, label %chk_which, label %done

chk_which:
  %is_cs = call i32 @lml_str_eq(ptr %path, ptr @g_gs_cs_req)
  %cs_b = icmp ne i32 %is_cs, 0
  br i1 %cs_b, label %handle_cs, label %done

handle_cs:
  store i8 0, ptr @g_gs_cs_req, align 1
  %res_cs = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %sh_v = call ptr @g_variant_lookup_value(ptr %res_cs, ptr @s_k_shnd, ptr @vt_s)
  call void @g_variant_unref(ptr %res_cs)
  %has_sh = icmp ne ptr %sh_v, null
  br i1 %has_sh, label %save_sess, label %done
save_sess:
  %sh_s = call ptr @g_variant_get_string(ptr %sh_v, ptr null)
  %cp = call i32 @lml_str_copy(ptr @g_gs_sess, i32 256, ptr %sh_s)
  call void @g_variant_unref(ptr %sh_v)
  ; Always bind shortcuts for the new session (xdg-desktop-portal-kde requires
  ; BindShortcuts per session to activate KGlobalAccel actions; already-approved
  ; shortcuts bind silently without prompting).
  call void @gs_call_bind(ptr %conn)
  br label %done

done:
  ret void
}

define dso_local void @plat_start_global_shortcuts(ptr %on_trigger_cb) minsize optsize {
entry:
  %b_opts = alloca [128 x i8], align 8
  %arg1 = alloca [1 x ptr], align 8
  store ptr %on_trigger_cb, ptr @g_gs_cb, align 8
  %conn = call ptr @ensure_portal_conn()
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %sub, label %done
sub:
  %s1 = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_gs, ptr @s_sig_act, ptr @s_portal_path, ptr null, i32 0, ptr @on_gs_activated, ptr null, ptr null)
  store i32 %s1, ptr @g_gs_act_sub, align 4
  %s1b = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_gs, ptr @s_sig_deact, ptr @s_portal_path, ptr null, i32 0, ptr @on_gs_deactivated, ptr null, ptr null)
  store i32 %s1b, ptr @g_gs_deact_sub, align 4
  %s2 = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_req, ptr @s_sig_resp, ptr null, ptr null, i32 0, ptr @on_gs_request_resp, ptr null, ptr null)
  store i32 %s2, ptr @g_gs_req_sub, align 4

  ; Call CreateSession({"handle_token": <"deepl_cs_1">, "session_handle_token": <"deepl_ss_1">})
  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_htok, ptr @s_v_tok_cs)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_stok, ptr @s_v_tok_ss)
  %v_opts = call ptr @g_variant_builder_end(ptr %b_opts)
  %a0 = getelementptr [1 x ptr], ptr %arg1, i64 0, i64 0
  store ptr %v_opts, ptr %a0, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %arg1, i64 1)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_gs, ptr @s_m_csess, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %save_req, label %done
save_req:
  %r0 = call ptr @g_variant_get_child_value(ptr %rep, i64 0)
  %rs = call ptr @g_variant_get_string(ptr %r0, ptr null)
  %cp = call i32 @lml_str_copy(ptr @g_gs_cs_req, i32 256, ptr %rs)
  call void @g_variant_unref(ptr %r0)
  call void @g_variant_unref(ptr %rep)
  br label %done
done:
  ret void
}

define internal void @gs_dict_u32(ptr %builder, ptr %k, i32 %v) minsize optsize {
entry:
  %vk = call ptr @g_variant_new_string(ptr %k)
  %vu = call ptr @g_variant_new_uint32(i32 %v)
  %vv = call ptr @g_variant_new_variant(ptr %vu)
  %de = call ptr @g_variant_new_dict_entry(ptr %vk, ptr %vv)
  call void @g_variant_builder_add_value(ptr %builder, ptr %de)
  ret void
}

; ============================================================================
; xdg-desktop-portal RemoteDesktop v2 (Ctrl+C capture & Ctrl+V replace)
; ============================================================================

define internal i32 @rd_token_path(ptr %out, i32 %cap, i32 %create_dirs) minsize optsize {
entry:
  %xdg = call ptr @getenv(ptr @s_xdg_cfg)
  %hx = icmp ne ptr %xdg, null
  br i1 %hx, label %chk_x0, label %use_home
chk_x0:
  %x0 = load i8, ptr %xdg, align 1
  %nx = icmp ne i8 %x0, 0
  br i1 %nx, label %cp_xdg, label %use_home
cp_xdg:
  %c1 = call i32 @lml_str_copy(ptr %out, i32 %cap, ptr %xdg)
  br label %mk_dir
use_home:
  %hm = call ptr @getenv(ptr @s_home)
  %hh = icmp ne ptr %hm, null
  br i1 %hh, label %cp_hm, label %fail
cp_hm:
  %c2 = call i32 @lml_str_copy(ptr %out, i32 %cap, ptr %hm)
  %c3 = call i32 @lml_str_append(ptr %out, i32 %cap, ptr @s_dot_cfg)
  br label %mk_dir
mk_dir:
  %do_mk = icmp ne i32 %create_dirs, 0
  br i1 %do_mk, label %mkdir1, label %add_sub
mkdir1:
  %m1 = call i32 @mkdir(ptr %out, i32 448) ; 0700
  br label %add_sub
add_sub:
  %c4 = call i32 @lml_str_append(ptr %out, i32 %cap, ptr @s_dp_dir)
  br i1 %do_mk, label %mkdir2, label %add_file
mkdir2:
  %m2 = call i32 @mkdir(ptr %out, i32 448) ; 0700
  br label %add_file
add_file:
  %c5 = call i32 @lml_str_append(ptr %out, i32 %cap, ptr @s_rd_tok_file)
  ret i32 1
fail:
  ret i32 0
}

define internal i32 @rd_load_token(ptr %out, i32 %cap) minsize optsize {
entry:
  %path = alloca [512 x i8], align 1
  %ok = call i32 @rd_token_path(ptr %path, i32 512, i32 0)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %do_open, label %ret0
do_open:
  %fd = call i32 (ptr, i32, ...) @open(ptr %path, i32 524288) ; O_RDONLY | O_CLOEXEC
  %fd_ok = icmp sge i32 %fd, 0
  br i1 %fd_ok, label %do_read, label %ret0
do_read:
  %max_r = sub i32 %cap, 1
  %max64 = sext i32 %max_r to i64
  %n = call i64 @read(i32 %fd, ptr %out, i64 %max64)
  %cl = call i32 @close(i32 %fd)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %trim, label %ret0
trim:
  %len0 = trunc i64 %n to i32
  br label %trim_loop
trim_loop:
  %len = phi i32 [ %len0, %trim ], [ %len1, %trim_step ]
  %gt0 = icmp sgt i32 %len, 0
  br i1 %gt0, label %chk_end, label %fin
chk_end:
  %len1 = sub i32 %len, 1
  %l64 = sext i32 %len1 to i64
  %cp = getelementptr i8, ptr %out, i64 %l64
  %ch = load i8, ptr %cp, align 1
  %is_nl = icmp eq i8 %ch, 10
  %is_cr = icmp eq i8 %ch, 13
  %is_sp = icmp eq i8 %ch, 32
  %w1 = or i1 %is_nl, %is_cr
  %ws = or i1 %w1, %is_sp
  br i1 %ws, label %trim_step, label %fin
trim_step:
  br label %trim_loop
fin:
  %f64 = sext i32 %len to i64
  %zp = getelementptr i8, ptr %out, i64 %f64
  store i8 0, ptr %zp, align 1
  ret i32 %len
ret0:
  store i8 0, ptr %out, align 1
  ret i32 0
}

define internal void @rd_save_token(ptr %tok) minsize optsize {
entry:
  %path = alloca [512 x i8], align 1
  %len = call i32 @lml_str_len(ptr %tok)
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %get_p, label %done
get_p:
  %ok = call i32 @rd_token_path(ptr %path, i32 512, i32 1)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %do_open, label %done
do_open:
  ; O_WRONLY(1) | O_CREAT(64) | O_TRUNC(512) | O_CLOEXEC(524288) = 524865, mode 0600 = 384
  %fd = call i32 (ptr, i32, ...) @open(ptr %path, i32 524865, i32 384)
  %fd_ok = icmp sge i32 %fd, 0
  br i1 %fd_ok, label %do_wr, label %done
do_wr:
  %l64 = sext i32 %len to i64
  %w = call i64 @write(i32 %fd, ptr %tok, i64 %l64)
  %cl = call i32 @close(i32 %fd)
  br label %done
done:
  ret void
}

define internal void @rd_clear_token() minsize optsize {
entry:
  %path = alloca [512 x i8], align 1
  %ok = call i32 @rd_token_path(ptr %path, i32 512, i32 0)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %do_rm, label %done
do_rm:
  %u = call i32 @unlink(ptr %path)
  br label %done
done:
  ret void
}

define internal void @rd_close_session(ptr %conn, ptr %sess_buf) minsize optsize {
entry:
  %s0 = load i8, ptr %sess_buf, align 1
  %has = icmp ne i8 %s0, 0
  br i1 %has, label %do_close, label %done
do_close:
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr %sess_buf, ptr @s_portal_sess, ptr @s_m_close, ptr null, ptr null, i32 0, i32 1000, ptr null, ptr null)
  %hr = icmp ne ptr %rep, null
  br i1 %hr, label %unref_r, label %clr
unref_r:
  call void @g_variant_unref(ptr %rep)
  br label %clr
clr:
  store i8 0, ptr %sess_buf, align 1
  br label %done
done:
  ret void
}

define internal void @on_rd_session_closed(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  store i32 0, ptr @g_rd_ready, align 4
  store i8 0, ptr @g_rd_sess, align 1
  ret void
}

define internal void @rd_begin_create_session(ptr %conn, i32 %retry_idx) minsize optsize {
entry:
  %b_opts = alloca [128 x i8], align 8
  %arg1 = alloca [1 x ptr], align 8
  %is_r = icmp ne i32 %retry_idx, 0
  %t_cs = select i1 %is_r, ptr @s_v_rd_cs2, ptr @s_v_rd_cs1
  %t_ss = select i1 %is_r, ptr @s_v_rd_ss2, ptr @s_v_rd_ss1
  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_htok, ptr %t_cs)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_stok, ptr %t_ss)
  %v_opts = call ptr @g_variant_builder_end(ptr %b_opts)
  %a0 = getelementptr [1 x ptr], ptr %arg1, i64 0, i64 0
  store ptr %v_opts, ptr %a0, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %arg1, i64 1)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_rd, ptr @s_m_csess, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %save_req, label %done
save_req:
  %r0 = call ptr @g_variant_get_child_value(ptr %rep, i64 0)
  %rs = call ptr @g_variant_get_string(ptr %r0, ptr null)
  %cp = call i32 @lml_str_copy(ptr @g_rd_cs_req, i32 256, ptr %rs)
  call void @g_variant_unref(ptr %r0)
  call void @g_variant_unref(ptr %rep)
  br label %done
done:
  ret void
}

define internal void @on_rd_request_resp(ptr %conn, ptr %sender, ptr %path, ptr %iface, ptr %sig, ptr %params, ptr %ud) minsize optsize {
entry:
  %b_opts = alloca [128 x i8], align 8
  %args2 = alloca [2 x ptr], align 8
  %args3 = alloca [3 x ptr], align 8
  %tok_buf = alloca [256 x i8], align 1

  %c0 = call ptr @g_variant_get_child_value(ptr %params, i64 0)
  %code = call i32 @g_variant_get_uint32(ptr %c0)
  call void @g_variant_unref(ptr %c0)

  %is_cs = call i32 @lml_str_eq(ptr %path, ptr @g_rd_cs_req)
  %cs_b = icmp ne i32 %is_cs, 0
  br i1 %cs_b, label %handle_cs, label %chk_sd

handle_cs:
  store i8 0, ptr @g_rd_cs_req, align 1
  %ok_cs = icmp eq i32 %code, 0
  br i1 %ok_cs, label %cs_parse, label %done
cs_parse:
  %res_cs = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %sh_v = call ptr @g_variant_lookup_value(ptr %res_cs, ptr @s_k_shnd, ptr @vt_s)
  call void @g_variant_unref(ptr %res_cs)
  %has_sh = icmp ne ptr %sh_v, null
  br i1 %has_sh, label %cs_seldev, label %done
cs_seldev:
  %sh_s = call ptr @g_variant_get_string(ptr %sh_v, ptr null)
  %cp_sh = call i32 @lml_str_copy(ptr @g_rd_sess, i32 256, ptr %sh_s)
  call void @g_variant_unref(ptr %sh_v)

  ; Subscribe to Session.Closed on the new session path
  %old_sub = load i32, ptr @g_rd_cls_sub, align 4
  %has_os = icmp ne i32 %old_sub, 0
  br i1 %has_os, label %unsub_old, label %sub_cls
unsub_old:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %old_sub)
  br label %sub_cls
sub_cls:
  %csid = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_sess, ptr @s_sig_closed, ptr @g_rd_sess, ptr null, i32 0, ptr @on_rd_session_closed, ptr null, ptr null)
  store i32 %csid, ptr @g_rd_cls_sub, align 4

  ; SelectDevices(session, {"handle_token": ..., "types": u(1=KEYBOARD), "persist_mode": u(2), ["restore_token": ...]})
  %retried = load i32, ptr @g_rd_retried, align 4
  %is_r1 = icmp ne i32 %retried, 0
  %t_sd = select i1 %is_r1, ptr @s_v_rd_sd2, ptr @s_v_rd_sd1
  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_htok, ptr %t_sd)
  call void @gs_dict_u32(ptr %b_opts, ptr @s_k_types, i32 1) ; KEYBOARD only
  call void @gs_dict_u32(ptr %b_opts, ptr @s_k_pmode, i32 2) ; PERSIST_EXPLICITLY_REVOKED
  %tlen = call i32 @rd_load_token(ptr %tok_buf, i32 256)
  %has_tok = icmp sgt i32 %tlen, 0
  ; Only use stored token on first attempt (retried == 0)
  %not_ret = icmp eq i32 %retried, 0
  %do_tok = and i1 %has_tok, %not_ret
  br i1 %do_tok, label %add_tok, label %no_tok
add_tok:
  store i32 1, ptr @g_rd_tok_used, align 4
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_rtok, ptr %tok_buf)
  br label %call_sd
no_tok:
  store i32 0, ptr @g_rd_tok_used, align 4
  br label %call_sd
call_sd:
  %v_sdopts = call ptr @g_variant_builder_end(ptr %b_opts)
  %v_sess1 = call ptr @g_variant_new_object_path(ptr @g_rd_sess)
  %a20 = getelementptr [2 x ptr], ptr %args2, i64 0, i64 0
  %a21 = getelementptr [2 x ptr], ptr %args2, i64 0, i64 1
  store ptr %v_sess1, ptr %a20, align 8
  store ptr %v_sdopts, ptr %a21, align 8
  %tup_sd = call ptr @g_variant_new_tuple(ptr %args2, i64 2)
  %rep_sd = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_rd, ptr @s_m_seldev, ptr %tup_sd, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %rok_sd = icmp ne ptr %rep_sd, null
  br i1 %rok_sd, label %save_sd, label %done
save_sd:
  %sd0 = call ptr @g_variant_get_child_value(ptr %rep_sd, i64 0)
  %sds = call ptr @g_variant_get_string(ptr %sd0, ptr null)
  %cp_sd = call i32 @lml_str_copy(ptr @g_rd_sd_req, i32 256, ptr %sds)
  call void @g_variant_unref(ptr %sd0)
  call void @g_variant_unref(ptr %rep_sd)
  br label %done

chk_sd:
  %is_sd = call i32 @lml_str_eq(ptr %path, ptr @g_rd_sd_req)
  %sd_b = icmp ne i32 %is_sd, 0
  br i1 %sd_b, label %handle_sd, label %chk_st

handle_sd:
  store i8 0, ptr @g_rd_sd_req, align 1
  %ok_sd = icmp eq i32 %code, 0
  br i1 %ok_sd, label %call_start, label %done
call_start:
  %ret2 = load i32, ptr @g_rd_retried, align 4
  %is_r2 = icmp ne i32 %ret2, 0
  %t_st = select i1 %is_r2, ptr @s_v_rd_st2, ptr @s_v_rd_st1
  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  call void @gs_dict_str(ptr %b_opts, ptr @s_k_htok, ptr %t_st)
  %v_stopts = call ptr @g_variant_builder_end(ptr %b_opts)
  %v_sess2 = call ptr @g_variant_new_object_path(ptr @g_rd_sess)
  %v_pwin = call ptr @g_variant_new_string(ptr @s_v_empty)
  %a30 = getelementptr [3 x ptr], ptr %args3, i64 0, i64 0
  %a31 = getelementptr [3 x ptr], ptr %args3, i64 0, i64 1
  %a32 = getelementptr [3 x ptr], ptr %args3, i64 0, i64 2
  store ptr %v_sess2, ptr %a30, align 8
  store ptr %v_pwin, ptr %a31, align 8
  store ptr %v_stopts, ptr %a32, align 8
  %tup_st = call ptr @g_variant_new_tuple(ptr %args3, i64 3)
  %rep_st = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_rd, ptr @s_m_start, ptr %tup_st, ptr null, i32 0, i32 5000, ptr null, ptr null)
  %rok_st = icmp ne ptr %rep_st, null
  br i1 %rok_st, label %save_st, label %done
save_st:
  %st0 = call ptr @g_variant_get_child_value(ptr %rep_st, i64 0)
  %sts = call ptr @g_variant_get_string(ptr %st0, ptr null)
  %cp_st = call i32 @lml_str_copy(ptr @g_rd_st_req, i32 256, ptr %sts)
  call void @g_variant_unref(ptr %st0)
  call void @g_variant_unref(ptr %rep_st)
  br label %done

chk_st:
  %is_st = call i32 @lml_str_eq(ptr %path, ptr @g_rd_st_req)
  %st_b = icmp ne i32 %is_st, 0
  br i1 %st_b, label %handle_st, label %done

handle_st:
  store i8 0, ptr @g_rd_st_req, align 1
  %ok_st = icmp eq i32 %code, 0
  br i1 %ok_st, label %st_ok, label %st_fail
st_ok:
  %res_st = call ptr @g_variant_get_child_value(ptr %params, i64 1)
  %rt_v = call ptr @g_variant_lookup_value(ptr %res_st, ptr @s_k_rtok, ptr @vt_s)
  %has_rt = icmp ne ptr %rt_v, null
  br i1 %has_rt, label %save_rt, label %chk_devs
save_rt:
  %rt_s = call ptr @g_variant_get_string(ptr %rt_v, ptr null)
  call void @rd_save_token(ptr %rt_s)
  call void @g_variant_unref(ptr %rt_v)
  br label %chk_devs
chk_devs:
  %dv_v = call ptr @g_variant_lookup_value(ptr %res_st, ptr @s_k_devs, ptr @vt_u)
  call void @g_variant_unref(ptr %res_st)
  %has_dv = icmp ne ptr %dv_v, null
  br i1 %has_dv, label %chk_kbd, label %mark_rdy
chk_kbd:
  %dv = call i32 @g_variant_get_uint32(ptr %dv_v)
  call void @g_variant_unref(ptr %dv_v)
  %has_k = and i32 %dv, 1
  %k_ok = icmp ne i32 %has_k, 0
  br i1 %k_ok, label %mark_rdy, label %done
mark_rdy:
  store i32 1, ptr @g_rd_ready, align 4
  br label %done

st_fail:
  ; If a stale stored restore_token failed, clear it and retry once without token
  %used = load i32, ptr @g_rd_tok_used, align 4
  %ret3 = load i32, ptr @g_rd_retried, align 4
  %u_b = icmp ne i32 %used, 0
  %r_b = icmp eq i32 %ret3, 0
  %do_retry = and i1 %u_b, %r_b
  br i1 %do_retry, label %retry_fresh, label %done
retry_fresh:
  store i32 1, ptr @g_rd_retried, align 4
  call void @rd_clear_token()
  call void @rd_close_session(ptr %conn, ptr @g_rd_sess)
  call void @rd_begin_create_session(ptr %conn, i32 1)
  br label %done

done:
  ret void
}

define dso_local void @plat_start_remote_desktop() minsize optsize {
entry:
  store i32 0, ptr @g_rd_ready, align 4
  store i32 0, ptr @g_rd_retried, align 4
  %conn = call ptr @ensure_portal_conn()
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %sub, label %done
sub:
  %s = call i32 @g_dbus_connection_signal_subscribe(ptr %conn, ptr @s_portal_bus, ptr @s_portal_req, ptr @s_sig_resp, ptr null, ptr null, i32 0, ptr @on_rd_request_resp, ptr null, ptr null)
  store i32 %s, ptr @g_rd_req_sub, align 4
  call void @rd_begin_create_session(ptr %conn, i32 0)
  br label %done
done:
  ret void
}

define dso_local i32 @plat_remote_desktop_ready() minsize optsize {
entry:
  %r = load i32, ptr @g_rd_ready, align 4
  ret i32 %r
}

define internal i32 @rd_send_key(i32 %keycode, i32 %state) minsize optsize {
entry:
  %b_opts = alloca [128 x i8], align 8
  %args = alloca [4 x ptr], align 8
  %rdy = load i32, ptr @g_rd_ready, align 4
  %ok_r = icmp ne i32 %rdy, 0
  br i1 %ok_r, label %chk_conn, label %ret0
chk_conn:
  %conn = load ptr, ptr @g_portal_conn, align 8
  %hc = icmp ne ptr %conn, null
  %s0 = load i8, ptr @g_rd_sess, align 1
  %hs = icmp ne i8 %s0, 0
  %ok = and i1 %hc, %hs
  br i1 %ok, label %do_call, label %ret0
do_call:
  call void @g_variant_builder_init(ptr %b_opts, ptr @vt_asv)
  %v_opts = call ptr @g_variant_builder_end(ptr %b_opts)
  %v_sess = call ptr @g_variant_new_object_path(ptr @g_rd_sess)
  %v_kc = call ptr @g_variant_new_int32(i32 %keycode)
  %v_st = call ptr @g_variant_new_uint32(i32 %state)
  %a0 = getelementptr [4 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [4 x ptr], ptr %args, i64 0, i64 1
  %a2 = getelementptr [4 x ptr], ptr %args, i64 0, i64 2
  %a3 = getelementptr [4 x ptr], ptr %args, i64 0, i64 3
  store ptr %v_sess, ptr %a0, align 8
  store ptr %v_opts, ptr %a1, align 8
  store ptr %v_kc, ptr %a2, align 8
  store ptr %v_st, ptr %a3, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 4)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_portal_bus, ptr @s_portal_path, ptr @s_portal_rd, ptr @s_m_nkk, ptr %tup, ptr null, i32 0, i32 1000, ptr null, ptr null)
  %hr = icmp ne ptr %rep, null
  br i1 %hr, label %ok_ret, label %ret0
ok_ret:
  call void @g_variant_unref(ptr %rep)
  ret i32 1
ret0:
  ret i32 0
}

define internal void @rd_release_shortcut_mods() minsize optsize {
entry:
  ; Release F8, F9, Shift, Alt, Meta, Ctrl so hotkey chord never leaks into Ctrl+C
  %k0 = call i32 @rd_send_key(i32 66, i32 0)  ; KEY_F8
  %k1 = call i32 @rd_send_key(i32 67, i32 0)  ; KEY_F9
  %k2 = call i32 @rd_send_key(i32 42, i32 0)  ; KEY_LEFTSHIFT
  %k3 = call i32 @rd_send_key(i32 54, i32 0)  ; KEY_RIGHTSHIFT
  %k4 = call i32 @rd_send_key(i32 56, i32 0)  ; KEY_LEFTALT
  %k5 = call i32 @rd_send_key(i32 100, i32 0) ; KEY_RIGHTALT
  %k6 = call i32 @rd_send_key(i32 125, i32 0) ; KEY_LEFTMETA
  %k7 = call i32 @rd_send_key(i32 126, i32 0) ; KEY_RIGHTMETA
  %k8 = call i32 @rd_send_key(i32 29, i32 0)  ; KEY_LEFTCTRL
  %k9 = call i32 @rd_send_key(i32 97, i32 0)  ; KEY_RIGHTCTRL
  ret void
}

define internal i32 @rd_send_ctrl_key(i32 %keycode) minsize optsize {
entry:
  %r1 = call i32 @rd_send_key(i32 29, i32 1) ; KEY_LEFTCTRL down
  %ok1 = icmp ne i32 %r1, 0
  br i1 %ok1, label %s2, label %ret0
s2:
  %u1 = call i32 @usleep(i32 10000)
  %r2 = call i32 @rd_send_key(i32 %keycode, i32 1)
  %u2 = call i32 @usleep(i32 10000)
  %r3 = call i32 @rd_send_key(i32 %keycode, i32 0)
  %u3 = call i32 @usleep(i32 10000)
  %r4 = call i32 @rd_send_key(i32 29, i32 0) ; KEY_LEFTCTRL up
  ret i32 %r2
ret0:
  ret i32 0
}

define dso_local i32 @plat_send_paste() minsize optsize {
entry:
  %rdy = load i32, ptr @g_rd_ready, align 4
  %ok = icmp ne i32 %rdy, 0
  br i1 %ok, label %do_paste, label %ret0
do_paste:
  %r = call i32 @rd_send_ctrl_key(i32 47) ; KEY_V = 47
  ret i32 %r
ret0:
  ret i32 0
}

define dso_local void @plat_stop_portals() minsize optsize {
entry:
  %conn = load ptr, ptr @g_portal_conn, align 8
  %hc = icmp ne ptr %conn, null
  br i1 %hc, label %unsub, label %done
unsub:
  call void @gs_cancel_fire_timer()
  store i32 0, ptr @g_rd_ready, align 4
  call void @rd_close_session(ptr %conn, ptr @g_rd_sess)
  call void @rd_close_session(ptr %conn, ptr @g_gs_sess)
  %t = load i32, ptr @g_theme_sub, align 4
  %ht = icmp ne i32 %t, 0
  br i1 %ht, label %u1, label %c2
u1:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %t)
  store i32 0, ptr @g_theme_sub, align 4
  br label %c2
c2:
  %a = load i32, ptr @g_gs_act_sub, align 4
  %ha = icmp ne i32 %a, 0
  br i1 %ha, label %u2, label %c2b
u2:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %a)
  store i32 0, ptr @g_gs_act_sub, align 4
  br label %c2b
c2b:
  %da = load i32, ptr @g_gs_deact_sub, align 4
  %hda = icmp ne i32 %da, 0
  br i1 %hda, label %u2b, label %c3
u2b:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %da)
  store i32 0, ptr @g_gs_deact_sub, align 4
  br label %c3
c3:
  %r = load i32, ptr @g_gs_req_sub, align 4
  %hr = icmp ne i32 %r, 0
  br i1 %hr, label %u3, label %c4
u3:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %r)
  store i32 0, ptr @g_gs_req_sub, align 4
  br label %c4
c4:
  %rr = load i32, ptr @g_rd_req_sub, align 4
  %hrr = icmp ne i32 %rr, 0
  br i1 %hrr, label %u4, label %c5
u4:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %rr)
  store i32 0, ptr @g_rd_req_sub, align 4
  br label %c5
c5:
  %rc = load i32, ptr @g_rd_cls_sub, align 4
  %hrc = icmp ne i32 %rc, 0
  br i1 %hrc, label %u5, label %unref
u5:
  call void @g_dbus_connection_signal_unsubscribe(ptr %conn, i32 %rc)
  store i32 0, ptr @g_rd_cls_sub, align 4
  br label %unref
unref:
  call void @g_object_unref(ptr %conn)
  store ptr null, ptr @g_portal_conn, align 8
  br label %done
done:
  ret void
}

; ============================================================================
; Monitor Work Area & Anchor Capture (GDK3 logical DIP coordinates)
; ============================================================================

define dso_local void @plat_work_area_for_point(i32 %x, i32 %y, ptr %out_wa) minsize optsize {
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

define dso_local void @plat_capture_anchor(ptr %out_anchor) minsize optsize {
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
; Native Wayland Data-Control (ext_data_control_v1 / zwlr_data_control_v1),
; KDE Klipper D-Bus, & GTK3 Selection Capture + Clipboard Copy
; ============================================================================

define internal void @wl_on_reg_global(ptr %data, ptr %reg, i32 %name, ptr %iface, i32 %ver) minsize optsize {
entry:
  %is_seat = call i32 @lml_str_eq(ptr %iface, ptr @s_wl_seat)
  %bs = icmp ne i32 %is_seat, 0
  br i1 %bs, label %got_seat, label %chk_ext
got_seat:
  %hs_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 1
  %hs = load i32, ptr %hs_p, align 4
  %no_s = icmp eq i32 %hs, 0
  br i1 %no_s, label %set_seat, label %done
set_seat:
  %sn_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 0
  store i32 %name, ptr %sn_p, align 4
  store i32 1, ptr %hs_p, align 4
  ret void

chk_ext:
  %is_ext = call i32 @lml_str_eq(ptr %iface, ptr @s_ext_mgr)
  %be = icmp ne i32 %is_ext, 0
  br i1 %be, label %got_ext, label %chk_wlr
got_ext:
  %en_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 2
  %he_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 3
  store i32 %name, ptr %en_p, align 4
  store i32 1, ptr %he_p, align 4
  ret void

chk_wlr:
  %is_wlr = call i32 @lml_str_eq(ptr %iface, ptr @s_wlr_mgr)
  %bw = icmp ne i32 %is_wlr, 0
  br i1 %bw, label %got_wlr, label %done
got_wlr:
  %wn_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 4
  %wv_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 5
  %hw_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 6
  %ge2 = icmp uge i32 %ver, 2
  %bind_v = select i1 %ge2, i32 2, i32 1
  store i32 %name, ptr %wn_p, align 4
  store i32 %bind_v, ptr %wv_p, align 4
  store i32 1, ptr %hw_p, align 4
  br label %done
done:
  ret void
}

define internal void @wl_on_reg_remove(ptr %data, ptr %reg, i32 %name) minsize optsize {
entry:
  ret void
}

define internal void @wl_on_offer_mime(ptr %data, ptr %offer, ptr %mime) minsize optsize {
entry:
  ; Rank text MIME types: text/plain;charset=utf-8 (3) > UTF8_STRING (2) > text/plain (1)
  %e3 = call i32 @lml_str_eq(ptr %mime, ptr @s_mime_utf8)
  %b3 = icmp ne i32 %e3, 0
  br i1 %b3, label %got_rank, label %chk2
chk2:
  %e2 = call i32 @lml_str_eq(ptr %mime, ptr @s_mime_u8str)
  %b2 = icmp ne i32 %e2, 0
  br i1 %b2, label %got_rank, label %chk1
chk1:
  %e1 = call i32 @lml_str_eq(ptr %mime, ptr @s_mime_plain)
  %b1 = icmp ne i32 %e1, 0
  br i1 %b1, label %got_rank, label %done
got_rank:
  %rank = phi i32 [ 3, %entry ], [ 2, %chk2 ], [ 1, %chk1 ]
  %cnt_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 7
  %cnt = load i32, ptr %cnt_p, align 4
  br label %find
find:
  %i = phi i32 [ 0, %got_rank ], [ %i1, %next ]
  %more = icmp slt i32 %i, %cnt
  br i1 %more, label %chk_slot, label %done
chk_slot:
  %i64 = sext i32 %i to i64
  %op = getelementptr %struct.WlCapState, ptr %data, i64 0, i32 11, i64 %i64, i32 0
  %ov = load ptr, ptr %op, align 8
  %match = icmp eq ptr %ov, %offer
  br i1 %match, label %upd, label %next
upd:
  %rp = getelementptr %struct.WlCapState, ptr %data, i64 0, i32 11, i64 %i64, i32 1
  %old_r = load i32, ptr %rp, align 4
  %better = icmp sgt i32 %rank, %old_r
  br i1 %better, label %store_m, label %done
store_m:
  store i32 %rank, ptr %rp, align 4
  %mp = getelementptr %struct.WlCapState, ptr %data, i64 0, i32 11, i64 %i64, i32 2
  %cp = call i32 @lml_str_copy(ptr %mp, i32 64, ptr %mime)
  ret void
next:
  %i1 = add i32 %i, 1
  br label %find
done:
  ret void
}

define internal void @wl_on_dev_offer(ptr %data, ptr %dev, ptr %offer) minsize optsize {
entry:
  %cnt_p = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 7
  %cnt = load i32, ptr %cnt_p, align 4
  %has_room = icmp slt i32 %cnt, 8
  br i1 %has_room, label %add, label %done
add:
  %i64 = sext i32 %cnt to i64
  %op = getelementptr %struct.WlCapState, ptr %data, i64 0, i32 11, i64 %i64, i32 0
  %rp = getelementptr %struct.WlCapState, ptr %data, i64 0, i32 11, i64 %i64, i32 1
  store ptr %offer, ptr %op, align 8
  store i32 0, ptr %rp, align 4
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr %cnt_p, align 4
  %al = call i32 @wl_proxy_add_listener(ptr %offer, ptr @g_wl_off_listener, ptr %data)
  br label %done
done:
  ret void
}

define internal void @wl_on_dev_sel(ptr %data, ptr %dev, ptr %offer) minsize optsize {
entry:
  %sp = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 9
  store ptr %offer, ptr %sp, align 8
  %nz = icmp ne ptr %offer, null
  br i1 %nz, label %mark, label %done
mark:
  %cp = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 10
  store i32 1, ptr %cp, align 4
  br label %done
done:
  ret void
}

define internal void @wl_on_dev_fin(ptr %data, ptr %dev) minsize optsize {
entry:
  ret void
}

define internal void @wl_on_dev_prim(ptr %data, ptr %dev, ptr %offer) minsize optsize {
entry:
  %pp = getelementptr %struct.WlCapState, ptr %data, i32 0, i32 8
  store ptr %offer, ptr %pp, align 8
  ret void
}

; Receives an offer's text payload as a heap-allocated NUL-terminated UTF-8 string.
define internal ptr @wl_receive_offer_u8(ptr %dpy, ptr %st, ptr %offer, i32 %ver, ptr %out_len) minsize optsize {
entry:
  %fds = alloca [2 x i32], align 4
  %pfd = alloca %struct.PollFd, align 4
  %chunk = alloca [4096 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  %nul = alloca i8, align 1
  store i8 0, ptr %nul, align 1
  %has_ol = icmp ne ptr %out_len, null
  br i1 %has_ol, label %zero_ol, label %chk_o
zero_ol:
  store i32 0, ptr %out_len, align 4
  br label %chk_o
chk_o:
  %has_o = icmp ne ptr %offer, null
  br i1 %has_o, label %find_init, label %ret_null
find_init:
  %cnt_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 7
  %cnt = load i32, ptr %cnt_p, align 4
  br label %find
find:
  %i = phi i32 [ 0, %find_init ], [ %i1, %fnext ]
  %more = icmp slt i32 %i, %cnt
  br i1 %more, label %fchk, label %ret_null
fchk:
  %i64 = sext i32 %i to i64
  %op = getelementptr %struct.WlCapState, ptr %st, i64 0, i32 11, i64 %i64, i32 0
  %ov = load ptr, ptr %op, align 8
  %eq = icmp eq ptr %ov, %offer
  br i1 %eq, label %found, label %fnext
fnext:
  %i1 = add i32 %i, 1
  br label %find
found:
  %rp = getelementptr %struct.WlCapState, ptr %st, i64 0, i32 11, i64 %i64, i32 1
  %rk = load i32, ptr %rp, align 4
  %has_m = icmp sgt i32 %rk, 0
  br i1 %has_m, label %do_pipe, label %ret_null
do_pipe:
  %mime = getelementptr %struct.WlCapState, ptr %st, i64 0, i32 11, i64 %i64, i32 2
  %pr = call i32 @pipe(ptr %fds)
  %pok = icmp eq i32 %pr, 0
  br i1 %pok, label %do_rcv, label %ret_null
do_rcv:
  %rfd = load i32, ptr %fds, align 4
  %wfd_p = getelementptr [2 x i32], ptr %fds, i64 0, i64 1
  %wfd = load i32, ptr %wfd_p, align 4
  ; offer.receive (opcode 0, sig "sh")
  %m0 = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %offer, i32 0, ptr null, i32 %ver, i32 0, ptr %mime, i32 %wfd)
  %fl = call i32 @wl_display_flush(ptr %dpy)
  %cw = call i32 @close(i32 %wfd)
  call void @lml_buf_init(ptr %buf)
  br label %rd_loop
rd_loop:
  %pf_fd = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 0
  %pf_ev = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 1
  %pf_re = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 2
  store i32 %rfd, ptr %pf_fd, align 4
  store i16 1, ptr %pf_ev, align 2 ; POLLIN
  store i16 0, ptr %pf_re, align 2
  %pv = call i32 @poll(ptr %pfd, i64 1, i32 300)
  %ready = icmp sgt i32 %pv, 0
  br i1 %ready, label %do_rd, label %done_rd
do_rd:
  %n = call i64 @read(i32 %rfd, ptr %chunk, i64 4096)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %push, label %done_rd
push:
  %n32 = trunc i64 %n to i32
  %lp0 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %cur = load i32, ptr %lp0, align 4
  %big = icmp sgt i32 %cur, 262144
  br i1 %big, label %done_rd, label %do_push
do_push:
  %pb = call i32 @lml_buf_push_bytes(ptr %buf, ptr %chunk, i32 %n32)
  %pb_ok = icmp ne i32 %pb, 0
  br i1 %pb_ok, label %rd_loop, label %done_rd
done_rd:
  %cr = call i32 @close(i32 %rfd)
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %len = load i32, ptr %lp, align 4
  %has = icmp sgt i32 %len, 0
  br i1 %has, label %add_nul, label %free_null
add_nul:
  %pn = call i32 @lml_buf_push_bytes(ptr %buf, ptr %nul, i32 1)
  %pn_ok = icmp ne i32 %pn, 0
  br i1 %pn_ok, label %ret_buf, label %free_null
ret_buf:
  br i1 %has_ol, label %st_ol, label %load_d
st_ol:
  store i32 %len, ptr %out_len, align 4
  br label %load_d
load_d:
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %data = load ptr, ptr %dp, align 8
  ret ptr %data
free_null:
  call void @lml_buf_free(ptr %buf)
  br label %ret_null
ret_null:
  ret ptr null
}

define internal ptr @wl_receive_offer(ptr %dpy, ptr %st, ptr %offer, i32 %ver) minsize optsize {
entry:
  %len = alloca i32, align 4
  %u8 = call ptr @wl_receive_offer_u8(ptr %dpy, ptr %st, ptr %offer, i32 %ver, ptr %len)
  %hu = icmp ne ptr %u8, null
  br i1 %hu, label %conv, label %ret_null
conv:
  %l = load i32, ptr %len, align 4
  %w = call ptr @lml_utf8_to_utf16_alloc(ptr %u8, i32 %l)
  call void @lml_free(ptr %u8)
  %hw = icmp ne ptr %w, null
  br i1 %hw, label %chk_blank, label %ret_null
chk_blank:
  %bl = call i32 @lml_wstr_is_blank(ptr %w)
  %is_bl = icmp ne i32 %bl, 0
  br i1 %is_bl, label %free_w_null, label %ret_w
free_w_null:
  call void @lml_free(ptr %w)
  ret ptr null
ret_w:
  ret ptr %w
ret_null:
  ret ptr null
}

define internal ptr @read_wayland_data_control(ptr %out_handled) minsize optsize {
entry:
  %st = alloca %struct.WlCapState, align 8
  %pfd = alloca %struct.PollFd, align 4
  %prev_len = alloca i32, align 4
  store i32 0, ptr %out_handled, align 4
  %env = call ptr @getenv(ptr @s_wl_dpy_env)
  %he = icmp ne ptr %env, null
  br i1 %he, label %chk_e0, label %ret_null
chk_e0:
  %e0 = load i8, ptr %env, align 1
  %ne = icmp ne i8 %e0, 0
  br i1 %ne, label %conn, label %ret_null
conn:
  %dpy = call ptr @wl_display_connect(ptr null)
  %hd = icmp ne ptr %dpy, null
  br i1 %hd, label %reg_step, label %ret_null
reg_step:
  %z = call ptr @memset(ptr %st, i32 0, i64 696)
  ; wl_display.get_registry (opcode 1, sig "n")
  %reg = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %dpy, i32 1, ptr @wl_registry_interface, i32 1, i32 0, ptr null)
  %hr = icmp ne ptr %reg, null
  br i1 %hr, label %reg_listen, label %disc_only
reg_listen:
  %rl = call i32 @wl_proxy_add_listener(ptr %reg, ptr @g_wl_reg_listener, ptr %st)
  %rt1 = call i32 @wl_display_roundtrip(ptr %dpy)
  %hs_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 1
  %he_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 3
  %hw_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 6
  %hs = load i32, ptr %hs_p, align 4
  %h_ext = load i32, ptr %he_p, align 4
  %h_wlr = load i32, ptr %hw_p, align 4
  %has_mgr = or i32 %h_ext, %h_wlr
  %ok1 = icmp ne i32 %hs, 0
  %ok2 = icmp ne i32 %has_mgr, 0
  %can_bind = and i1 %ok1, %ok2
  br i1 %can_bind, label %bind_objs, label %cleanup_reg

bind_objs:
  %sn_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 0
  %sn = load i32, ptr %sn_p, align 4
  ; wl_registry.bind (opcode 0, sig "usun")
  %seat = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %reg, i32 0, ptr @wl_seat_interface, i32 1, i32 0, i32 %sn, ptr @s_wl_seat, i32 1, ptr null)
  %use_ext = icmp ne i32 %h_ext, 0
  %en_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 2
  %wn_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 4
  %wv_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 5
  %en = load i32, ptr %en_p, align 4
  %wn = load i32, ptr %wn_p, align 4
  %wv = load i32, ptr %wv_p, align 4
  %m_name = select i1 %use_ext, i32 %en, i32 %wn
  %m_ver = select i1 %use_ext, i32 1, i32 %wv
  %m_str = select i1 %use_ext, ptr @s_ext_mgr, ptr @s_wlr_mgr
  %m_if = select i1 %use_ext, ptr @g_ext_mgr_iface, ptr @g_wlr_mgr_iface
  %d_if = select i1 %use_ext, ptr @g_ext_dev_iface, ptr @g_wlr_dev_iface
  %mgr = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %reg, i32 0, ptr %m_if, i32 %m_ver, i32 0, i32 %m_name, ptr %m_str, i32 %m_ver, ptr null)
  %ok_sm1 = icmp ne ptr %seat, null
  %ok_sm2 = icmp ne ptr %mgr, null
  %ok_sm = and i1 %ok_sm1, %ok_sm2
  br i1 %ok_sm, label %get_dev, label %cleanup_sm

get_dev:
  ; mgr.get_data_device (opcode 1, sig "no")
  %dev = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %mgr, i32 1, ptr %d_if, i32 %m_ver, i32 0, ptr null, ptr %seat)
  %hdev = icmp ne ptr %dev, null
  br i1 %hdev, label %dev_listen, label %cleanup_sm

dev_listen:
  %dl = call i32 @wl_proxy_add_listener(ptr %dev, ptr @g_wl_dev_listener, ptr %st)
  %rt2 = call i32 @wl_display_roundtrip(ptr %dpy)

  ; 1. When RemoteDesktop portal is active, inject Ctrl+C first so we always
  ;    capture the active selection (never fooled by a stale primary_selection).
  %rd_rdy = load i32, ptr @g_rd_ready, align 4
  %use_rd = icmp ne i32 %rd_rdy, 0
  br i1 %use_rd, label %rd_capture, label %try_prim

try_prim:
  ; 2. Fallback when RemoteDesktop is inactive: Primary Selection -> Clipboard
  %pp = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 8
  %po = load ptr, ptr %pp, align 8
  %w_prim = call ptr @wl_receive_offer(ptr %dpy, ptr %st, ptr %po, i32 %m_ver)
  %got_p = icmp ne ptr %w_prim, null
  br i1 %got_p, label %cleanup_offers, label %try_sel

rd_capture:
  store i32 1, ptr %out_handled, align 4
  ; Snapshot current clipboard text so we can restore it after capturing selection
  %sp_old = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 9
  %so_old = load ptr, ptr %sp_old, align 8
  %prev_u8 = call ptr @wl_receive_offer_u8(ptr %dpy, ptr %st, ptr %so_old, i32 %m_ver, ptr %prev_len)

  ; Reset selection-changed flag and send synthetic Ctrl+C via RemoteDesktop portal
  %chg_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 10
  store i32 0, ptr %chg_p, align 4
  call void @rd_release_shortcut_mods()
  %u0 = call i32 @usleep(i32 25000)
  %cc_ok = call i32 @rd_send_ctrl_key(i32 46) ; KEY_C = 46
  %wl_fd = call i32 @wl_display_get_fd(ptr %dpy)
  br label %wait_sel

wait_sel:
  ; Poll Wayland fd in 25ms steps up to 400ms for a new data_control selection event
  %iter = phi i32 [ 0, %rd_capture ], [ %iter1, %wait_next ]
  %dp0 = call i32 @wl_display_dispatch_pending(ptr %dpy)
  %chg_v = load i32, ptr %chg_p, align 4
  %got_new = icmp ne i32 %chg_v, 0
  br i1 %got_new, label %got_rd_sel, label %wait_poll
wait_poll:
  %done_w = icmp sge i32 %iter, 16
  br i1 %done_w, label %rd_timeout, label %do_poll
do_poll:
  %fl_w = call i32 @wl_display_flush(ptr %dpy)
  %pf_fd = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 0
  %pf_ev = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 1
  %pf_re = getelementptr %struct.PollFd, ptr %pfd, i32 0, i32 2
  store i32 %wl_fd, ptr %pf_fd, align 4
  store i16 1, ptr %pf_ev, align 2 ; POLLIN
  store i16 0, ptr %pf_re, align 2
  %pv = call i32 @poll(ptr %pfd, i64 1, i32 25)
  %has_ev = icmp sgt i32 %pv, 0
  br i1 %has_ev, label %disp_ev, label %wait_next
disp_ev:
  %dr = call i32 @wl_display_dispatch(ptr %dpy)
  br label %wait_next
wait_next:
  %iter1 = add i32 %iter, 1
  br label %wait_sel

got_rd_sel:
  %rt3 = call i32 @wl_display_roundtrip(ptr %dpy)
  %so_new = load ptr, ptr %sp_old, align 8
  %w_rd = call ptr @wl_receive_offer(ptr %dpy, ptr %st, ptr %so_new, i32 %m_ver)
  ; Restore previous clipboard text if we had one
  %had_prev = icmp ne ptr %prev_u8, null
  br i1 %had_prev, label %restore_prev, label %cleanup_offers
restore_prev:
  %k_ok = call i32 @write_klipper_u8(ptr %prev_u8)
  %k_has = icmp ne i32 %k_ok, 0
  br i1 %k_has, label %restore_done, label %restore_gtk
restore_gtk:
  %cb_r = call ptr @gtk_clipboard_get(ptr inttoptr (i64 69 to ptr))
  %hcb_r = icmp ne ptr %cb_r, null
  br i1 %hcb_r, label %do_restore_gtk, label %restore_done
do_restore_gtk:
  call void @gtk_clipboard_set_text(ptr %cb_r, ptr %prev_u8, i32 -1)
  call void @gtk_clipboard_store(ptr %cb_r)
  br label %restore_done
restore_done:
  call void @lml_free(ptr %prev_u8)
  br label %cleanup_offers

rd_timeout:
  call void @lml_free(ptr %prev_u8)
  br label %cleanup_offers

try_sel:
  ; 3. Fallback when RemoteDesktop is unavailable: read existing clipboard selection
  %sp = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 9
  %so = load ptr, ptr %sp, align 8
  %w_sel = call ptr @wl_receive_offer(ptr %dpy, ptr %st, ptr %so, i32 %m_ver)
  br label %cleanup_offers

cleanup_offers:
  %res = phi ptr [ %w_prim, %try_prim ], [ %w_rd, %got_rd_sel ], [ %w_rd, %restore_done ], [ null, %rd_timeout ], [ %w_sel, %try_sel ]
  %cnt_p = getelementptr %struct.WlCapState, ptr %st, i32 0, i32 7
  %cnt = load i32, ptr %cnt_p, align 4
  br label %des_loop
des_loop:
  %di = phi i32 [ 0, %cleanup_offers ], [ %di1, %des_next ]
  %dmore = icmp slt i32 %di, %cnt
  br i1 %dmore, label %des_one, label %des_dev
des_one:
  %di64 = sext i32 %di to i64
  %dop = getelementptr %struct.WlCapState, ptr %st, i64 0, i32 11, i64 %di64, i32 0
  %dov = load ptr, ptr %dop, align 8
  %hdov = icmp ne ptr %dov, null
  br i1 %hdov, label %do_des_o, label %des_next
do_des_o:
  ; offer.destroy (opcode 1, WL_MARSHAL_FLAG_DESTROY=1)
  %x1 = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %dov, i32 1, ptr null, i32 %m_ver, i32 1)
  br label %des_next
des_next:
  %di1 = add i32 %di, 1
  br label %des_loop
des_dev:
  ; dev.destroy (opcode 1, WL_MARSHAL_FLAG_DESTROY=1)
  %x2 = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %dev, i32 1, ptr null, i32 %m_ver, i32 1)
  br label %cleanup_sm

cleanup_sm:
  %res_f = phi ptr [ null, %bind_objs ], [ null, %get_dev ], [ %res, %des_dev ]
  %hmgr = icmp ne ptr %mgr, null
  br i1 %hmgr, label %des_mgr, label %chk_seat_d
des_mgr:
  ; mgr.destroy (opcode 2, WL_MARSHAL_FLAG_DESTROY=1)
  %x3 = call ptr (ptr, i32, ptr, i32, i32, ...) @wl_proxy_marshal_flags(ptr %mgr, i32 2, ptr null, i32 %m_ver, i32 1)
  br label %chk_seat_d
chk_seat_d:
  %hseat = icmp ne ptr %seat, null
  br i1 %hseat, label %des_seat, label %cleanup_reg
des_seat:
  call void @wl_proxy_destroy(ptr %seat)
  br label %cleanup_reg

cleanup_reg:
  %res_r = phi ptr [ null, %reg_listen ], [ %res_f, %chk_seat_d ], [ %res_f, %des_seat ]
  call void @wl_proxy_destroy(ptr %reg)
  call void @wl_display_disconnect(ptr %dpy)
  ret ptr %res_r
disc_only:
  call void @wl_display_disconnect(ptr %dpy)
  br label %ret_null
ret_null:
  ret ptr null
}

define internal ptr @read_klipper_to_utf16() minsize optsize {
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
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %mk_w, label %unref_c0
mk_w:
  %w = call ptr @lml_utf8_to_utf16_alloc(ptr %s, i32 %len)
  call void @g_variant_unref(ptr %c0)
  call void @g_variant_unref(ptr %res)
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
unref_c0:
  call void @g_variant_unref(ptr %c0)
  br label %unref_null
unref_null:
  call void @g_variant_unref(ptr %res)
  br label %ret_null
ret_null:
  ret ptr null
}

define internal i32 @write_klipper_u8(ptr %u8) minsize optsize {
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

define internal ptr @read_gtk_clip_to_utf16(i64 %atom_id) minsize optsize {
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
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %mk_w, label %free_g
mk_w:
  %w = call ptr @lml_utf8_to_utf16_alloc(ptr %txt, i32 %len)
  call void @g_free(ptr %txt)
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
free_g:
  call void @g_free(ptr %txt)
  br label %ret_null
ret_null:
  ret ptr null
}

; Captures selected text:
;   1. Wayland ext_data_control_v1 / zwlr_data_control_v1 (Primary Selection -> Clipboard)
;   2. GTK/GDK Primary Selection (X11 / focused Wayland)
;   3. KDE Klipper D-Bus (org.kde.klipper)
;   4. GTK/GDK Clipboard (X11 / GNOME)
define dso_local ptr @plat_capture_selection() minsize optsize {
entry:
  %handled = alloca i32, align 4
  %w1 = call ptr @read_wayland_data_control(ptr %handled)
  %h1 = icmp ne ptr %w1, null
  br i1 %h1, label %ret1, label %chk_h
ret1:
  ret ptr %w1
chk_h:
  ; If RemoteDesktop handled Ctrl+C capture and no new selection arrived, do not fall back to stale clipboard
  %hd = load i32, ptr %handled, align 4
  %was_h = icmp ne i32 %hd, 0
  br i1 %was_h, label %ret_null, label %try2
ret_null:
  ret ptr null
try2:
  %w2 = call ptr @read_gtk_clip_to_utf16(i64 1) ; GDK_SELECTION_PRIMARY = 0x1
  %h2 = icmp ne ptr %w2, null
  br i1 %h2, label %ret2, label %try3
ret2:
  ret ptr %w2
try3:
  %w3 = call ptr @read_klipper_to_utf16()
  %h3 = icmp ne ptr %w3, null
  br i1 %h3, label %ret3, label %try4
ret3:
  ret ptr %w3
try4:
  %w4 = call ptr @read_gtk_clip_to_utf16(i64 69) ; GDK_SELECTION_CLIPBOARD = 0x45
  ret ptr %w4
}

; Copies UTF-16 text to clipboard (GTK3 + KDE Klipper D-Bus so it persists across focus changes).
define dso_local i32 @plat_copy_text(ptr %text_w) minsize optsize {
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
