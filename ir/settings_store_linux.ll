; settings_store_linux.ll -- Linux settings.json persistence
; ($XDG_CONFIG_HOME/deepl-popup/settings.json) and API key storage:
;   1. DEEPL_AUTH_KEY environment variable (highest priority)
;   2. Secret Service D-Bus (org.freedesktop.secrets -- KWallet / GNOME Keyring)
;   3. Fallback 0600 file ($XDG_CONFIG_HOME/deepl-popup/api_key)

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }

; lml/core, i18n, and portable json_settings imports
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_append(ptr, i32, ptr)
declare void @lml_str_trim_inplace(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_from_u32(ptr, i32, i32)
declare i32 @i18n_current()
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare void @prefs_init_default(ptr)
declare void @prefs_push_suggested_unique(ptr, ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)

; POSIX / libc imports
declare ptr @getenv(ptr)
declare ptr @__errno_location()
declare i32 @mkdir(ptr, i32)
declare i32 @open(ptr, i32, ...)
declare i64 @read(i32, ptr, i64)
declare i64 @write(i32, ptr, i64)
declare i32 @close(i32)
declare i32 @fchmod(i32, i32)
declare i32 @rename(ptr, ptr)
declare i32 @unlink(ptr)

; GLib / GIO / GDBus imports (Secret Service)
declare ptr @g_bus_get_sync(i32, ptr, ptr)
declare void @g_object_unref(ptr)
declare void @g_error_free(ptr)
declare ptr @g_dbus_connection_call_sync(ptr, ptr, ptr, ptr, ptr, ptr, ptr, i32, i32, ptr, ptr)
declare ptr @g_variant_new_string(ptr)
declare ptr @g_variant_new_object_path(ptr)
declare ptr @g_variant_new_boolean(i32)
declare ptr @g_variant_new_variant(ptr)
declare ptr @g_variant_new_tuple(ptr, i64)
declare ptr @g_variant_new_dict_entry(ptr, ptr)
declare ptr @g_variant_new_fixed_array(ptr, ptr, i64, i64)
declare void @g_variant_builder_init(ptr, ptr)
declare void @g_variant_builder_add_value(ptr, ptr)
declare ptr @g_variant_builder_end(ptr)
declare ptr @g_variant_get_child_value(ptr, i64)
declare ptr @g_variant_get_string(ptr, ptr)
declare ptr @g_variant_get_fixed_array(ptr, ptr, i64)
declare i64 @g_variant_n_children(ptr)
declare void @g_variant_unref(ptr)

; Paths & environment variable constants
@s_xdg_cfg = private unnamed_addr constant [16 x i8] c"XDG_CONFIG_HOME\00", align 1
@s_home = private unnamed_addr constant [5 x i8] c"HOME\00", align 1
@s_env_key = private unnamed_addr constant [15 x i8] c"DEEPL_AUTH_KEY\00", align 1
@s_dot_cfg = private unnamed_addr constant [9 x i8] c"/.config\00", align 1
@s_app_dir = private unnamed_addr constant [13 x i8] c"/deepl-popup\00", align 1
@s_set_file = private unnamed_addr constant [15 x i8] c"/settings.json\00", align 1
@s_key_file = private unnamed_addr constant [9 x i8] c"/api_key\00", align 1
@s_tmp_sfx = private unnamed_addr constant [5 x i8] c".tmp\00", align 1
@s_rel_cfg = private unnamed_addr constant [15 x i8] c"./.deepl-popup\00", align 1
@s_def_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@s_def_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
@w_err_pfx = private unnamed_addr constant [7 x i16] [i16 69, i16 114, i16 114, i16 111, i16 114, i16 32, i16 0], align 2

; Secret Service D-Bus constants
@s_ss_bus = private unnamed_addr constant [24 x i8] c"org.freedesktop.secrets\00", align 1
@s_ss_path = private unnamed_addr constant [25 x i8] c"/org/freedesktop/secrets\00", align 1
@s_ss_def_col = private unnamed_addr constant [41 x i8] c"/org/freedesktop/secrets/aliases/default\00", align 1
@s_ss_if_svc = private unnamed_addr constant [31 x i8] c"org.freedesktop.Secret.Service\00", align 1
@s_ss_if_col = private unnamed_addr constant [34 x i8] c"org.freedesktop.Secret.Collection\00", align 1
@s_ss_if_item = private unnamed_addr constant [28 x i8] c"org.freedesktop.Secret.Item\00", align 1
@s_ss_if_sess = private unnamed_addr constant [31 x i8] c"org.freedesktop.Secret.Session\00", align 1
@s_ss_m_open = private unnamed_addr constant [12 x i8] c"OpenSession\00", align 1
@s_ss_m_search = private unnamed_addr constant [12 x i8] c"SearchItems\00", align 1
@s_ss_m_unlock = private unnamed_addr constant [7 x i8] c"Unlock\00", align 1
@s_ss_m_getsec = private unnamed_addr constant [11 x i8] c"GetSecrets\00", align 1
@s_ss_m_create = private unnamed_addr constant [11 x i8] c"CreateItem\00", align 1
@s_ss_m_delete = private unnamed_addr constant [7 x i8] c"Delete\00", align 1
@s_ss_m_close = private unnamed_addr constant [6 x i8] c"Close\00", align 1
@s_ss_plain = private unnamed_addr constant [6 x i8] c"plain\00", align 1
@s_ss_empty = private unnamed_addr constant [1 x i8] c"\00", align 1
@s_ss_mime = private unnamed_addr constant [11 x i8] c"text/plain\00", align 1
@s_ss_k_svc = private unnamed_addr constant [8 x i8] c"service\00", align 1
@s_ss_v_svc = private unnamed_addr constant [12 x i8] c"DeepL-Popup\00", align 1
@s_ss_k_acc = private unnamed_addr constant [8 x i8] c"account\00", align 1
@s_ss_v_acc = private unnamed_addr constant [8 x i8] c"api-key\00", align 1
@s_ss_p_lbl = private unnamed_addr constant [34 x i8] c"org.freedesktop.Secret.Item.Label\00", align 1
@s_ss_v_lbl = private unnamed_addr constant [20 x i8] c"DeepL Popup API Key\00", align 1
@s_ss_p_att = private unnamed_addr constant [39 x i8] c"org.freedesktop.Secret.Item.Attributes\00", align 1
@vt_ss_y = private unnamed_addr constant [2 x i8] c"y\00", align 1
@vt_ss_ao = private unnamed_addr constant [3 x i8] c"ao\00", align 1
@vt_ss_ass = private unnamed_addr constant [6 x i8] c"a{ss}\00", align 1
@vt_ss_asv = private unnamed_addr constant [6 x i8] c"a{sv}\00", align 1

; ============================================================================
; Path & File Helpers
; ============================================================================

define internal void @linux_config_dir(ptr %out_dir, i32 %cap) minsize optsize {
entry:
  %xdg = call ptr @getenv(ptr @s_xdg_cfg)
  %has_x = icmp ne ptr %xdg, null
  br i1 %has_x, label %chk_x0, label %try_home
chk_x0:
  %x0 = load i8, ptr %xdg, align 1
  %x_ne = icmp ne i8 %x0, 0
  br i1 %x_ne, label %use_xdg, label %try_home
use_xdg:
  %c1 = call i32 @lml_str_copy(ptr %out_dir, i32 %cap, ptr %xdg)
  %a1 = call i32 @lml_str_append(ptr %out_dir, i32 %cap, ptr @s_app_dir)
  ret void
try_home:
  %home = call ptr @getenv(ptr @s_home)
  %has_h = icmp ne ptr %home, null
  br i1 %has_h, label %chk_h0, label %fallback
chk_h0:
  %h0 = load i8, ptr %home, align 1
  %h_ne = icmp ne i8 %h0, 0
  br i1 %h_ne, label %use_home, label %fallback
use_home:
  %c2 = call i32 @lml_str_copy(ptr %out_dir, i32 %cap, ptr %home)
  %a2 = call i32 @lml_str_append(ptr %out_dir, i32 %cap, ptr @s_dot_cfg)
  %a3 = call i32 @lml_str_append(ptr %out_dir, i32 %cap, ptr @s_app_dir)
  ret void
fallback:
  %c3 = call i32 @lml_str_copy(ptr %out_dir, i32 %cap, ptr @s_rel_cfg)
  ret void
}

define internal i32 @ensure_config_dir(ptr %dir) minsize optsize {
entry:
  %tmp = alloca [1024 x i8], align 1
  %cp = call i32 @lml_str_copy(ptr %tmp, i32 1024, ptr %dir)
  br label %scan
scan:
  %i = phi i64 [ 1, %entry ], [ %i1, %next ]
  %p = getelementptr [1024 x i8], ptr %tmp, i64 0, i64 %i
  %c = load i8, ptr %p, align 1
  %end = icmp eq i8 %c, 0
  br i1 %end, label %final_mk, label %chk_sl
chk_sl:
  %is_sl = icmp eq i8 %c, 47 ; '/'
  br i1 %is_sl, label %mk_par, label %next
mk_par:
  store i8 0, ptr %p, align 1
  %rm = call i32 @mkdir(ptr %tmp, i32 448) ; 0700
  store i8 47, ptr %p, align 1
  br label %next
next:
  %i1 = add i64 %i, 1
  %ok_i = icmp ult i64 %i1, 1023
  br i1 %ok_i, label %scan, label %final_mk
final_mk:
  %r = call i32 @mkdir(ptr %dir, i32 448) ; 0700
  %ok = icmp eq i32 %r, 0
  br i1 %ok, label %ret1, label %chk_eexist
chk_eexist:
  %ep = call ptr @__errno_location()
  %ev = load i32, ptr %ep, align 4
  %ex = icmp eq i32 %ev, 17 ; EEXIST
  %res = zext i1 %ex to i32
  ret i32 %res
ret1:
  ret i32 1
}

define internal void @format_errno_w(i32 %code, ptr %out_w, i32 %cap) minsize optsize {
entry:
  %num = alloca [16 x i16], align 2
  %a = call i32 @lml_wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_pfx)
  %b = call i32 @lml_wstr_from_u32(ptr %num, i32 16, i32 %code)
  %c = call i32 @lml_wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

define internal i32 @write_file_atomic(ptr %path, ptr %data, i32 %len, i32 %mode) minsize optsize {
entry:
  %tmp = alloca [1024 x i8], align 1
  %c1 = call i32 @lml_str_copy(ptr %tmp, i32 1024, ptr %path)
  %c2 = call i32 @lml_str_append(ptr %tmp, i32 1024, ptr @s_tmp_sfx)
  ; O_WRONLY(1)|O_CREAT(64)|O_TRUNC(512)|O_CLOEXEC(524288) = 524865
  %fd = call i32 (ptr, i32, ...) @open(ptr %tmp, i32 524865, i32 %mode)
  %fd_ok = icmp sge i32 %fd, 0
  br i1 %fd_ok, label %chmod_fd, label %ret0
chmod_fd:
  %cm = call i32 @fchmod(i32 %fd, i32 %mode)
  br label %wloop
wloop:
  %off = phi i32 [ 0, %chmod_fd ], [ %off_n, %wstep ]
  %done = icmp sge i32 %off, %len
  br i1 %done, label %close_mv, label %do_wr
do_wr:
  %o64 = zext i32 %off to i64
  %rem = sub i32 %len, %off
  %r64 = zext i32 %rem to i64
  %p = getelementptr i8, ptr %data, i64 %o64
  %n = call i64 @write(i32 %fd, ptr %p, i64 %r64)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %adv, label %chk_intr
adv:
  %n32 = trunc i64 %n to i32
  %off_a = add i32 %off, %n32
  br label %wstep
chk_intr:
  %ep = call ptr @__errno_location()
  %ev = load i32, ptr %ep, align 4
  %intr = icmp eq i32 %ev, 4
  br i1 %intr, label %wstep_r, label %fail_unlink
wstep_r:
  br label %wstep
wstep:
  %off_n = phi i32 [ %off_a, %adv ], [ %off, %wstep_r ]
  br label %wloop
close_mv:
  %cl = call i32 @close(i32 %fd)
  %rn = call i32 @rename(ptr %tmp, ptr %path)
  %rok = icmp eq i32 %rn, 0
  br i1 %rok, label %ret1, label %fail_rename
fail_rename:
  %ep_rn = call ptr @__errno_location()
  %ev_rn = load i32, ptr %ep_rn, align 4
  br label %unlink_only
fail_unlink:
  %cl2 = call i32 @close(i32 %fd)
  br label %unlink_only
unlink_only:
  %saved_err = phi i32 [ %ev_rn, %fail_rename ], [ %ev, %fail_unlink ]
  %ul = call i32 @unlink(ptr %tmp)
  %ep_fin = call ptr @__errno_location()
  store i32 %saved_err, ptr %ep_fin, align 4
  br label %ret0
ret1:
  ret i32 1
ret0:
  ret i32 0
}

; ============================================================================
; Settings JSON Load / Save
; ============================================================================

define dso_local void @settings_load_file(ptr %prefs) minsize optsize {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %chunk = alloca [4096 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  call void @prefs_init_default(ptr %prefs)
  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_set_file)
  ; O_RDONLY(0)|O_CLOEXEC(524288)
  %fd = call i32 (ptr, i32, ...) @open(ptr %file, i32 524288, i32 0)
  %ok = icmp sge i32 %fd, 0
  br i1 %ok, label %read_init, label %defaults
read_init:
  call void @lml_buf_init(ptr %buf)
  br label %rloop
rloop:
  %n = call i64 @read(i32 %fd, ptr %chunk, i64 4096)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %push, label %done_read
push:
  %n32 = trunc i64 %n to i32
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %cur = load i32, ptr %lp, align 4
  %too_big = icmp sgt i32 %cur, 4194304
  br i1 %too_big, label %abort_read, label %do_push
do_push:
  %p1 = call i32 @lml_buf_push_bytes(ptr %buf, ptr %chunk, i32 %n32)
  %pok = icmp ne i32 %p1, 0
  br i1 %pok, label %rloop, label %abort_read
abort_read:
  %cl0 = call i32 @close(i32 %fd)
  call void @lml_buf_free(ptr %buf)
  br label %defaults
done_read:
  %cl1 = call i32 @close(i32 %fd)
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp2 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %dp, align 8
  %len = load i32, ptr %lp2, align 4
  %has_d = icmp sgt i32 %len, 0
  br i1 %has_d, label %parse, label %free_def
parse:
  %pr = call i32 @settings_parse_json(ptr %data, i32 %len, ptr %prefs)
  call void @lml_buf_free(ptr %buf)
  ret void
free_def:
  call void @lml_buf_free(ptr %buf)
  br label %defaults
defaults:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret void
}

declare i32 @lml_buf_push_bytes(ptr, ptr, i32)

define dso_local i32 @settings_save_file(ptr %prefs, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %code_w = alloca [32 x i16], align 2
  %buf = alloca %struct.ByteBuf, align 8
  call void @lml_buf_init(ptr %buf)
  call void @linux_config_dir(ptr %dir, i32 1024)
  %dok = call i32 @ensure_config_dir(ptr %dir)
  %d_good = icmp ne i32 %dok, 0
  br i1 %d_good, label %serialize, label %err_dir
err_dir:
  %ep1 = call ptr @__errno_location()
  %ev1 = load i32, ptr %ep1, align 4
  call void @format_errno_w(i32 %ev1, ptr %code_w, i32 32)
  %lang1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 37, i32 %lang1, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail
serialize:
  %sok = call i32 @settings_serialize_json(ptr %prefs, ptr %buf)
  %s_good = icmp ne i32 %sok, 0
  br i1 %s_good, label %do_write, label %err_ser
err_ser:
  call void @format_errno_w(i32 12, ptr %code_w, i32 32)
  %lang2 = call i32 @i18n_current()
  %m2 = call i32 @msg_format_w(i32 38, i32 %lang2, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail
do_write:
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_set_file)
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %dp, align 8
  %len = load i32, ptr %lp, align 4
  %wok = call i32 @write_file_atomic(ptr %file, ptr %data, i32 %len, i32 384) ; 0600
  %w_good = icmp ne i32 %wok, 0
  br i1 %w_good, label %ok, label %err_wr
err_wr:
  %ep3 = call ptr @__errno_location()
  %ev3 = load i32, ptr %ep3, align 4
  call void @format_errno_w(i32 %ev3, ptr %code_w, i32 32)
  %lang3 = call i32 @i18n_current()
  %m3 = call i32 @msg_format_w(i32 39, i32 %lang3, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail
ok:
  call void @lml_buf_free(ptr %buf)
  ret i32 1
fail:
  call void @lml_buf_free(ptr %buf)
  ret i32 0
}

; ============================================================================
; Secret Service (org.freedesktop.secrets) Helpers
; ============================================================================

define internal ptr @ss_build_attrs() minsize optsize {
entry:
  %b = alloca [128 x i8], align 8
  call void @g_variant_builder_init(ptr %b, ptr @vt_ss_ass)
  %k1 = call ptr @g_variant_new_string(ptr @s_ss_k_svc)
  %v1 = call ptr @g_variant_new_string(ptr @s_ss_v_svc)
  %d1 = call ptr @g_variant_new_dict_entry(ptr %k1, ptr %v1)
  call void @g_variant_builder_add_value(ptr %b, ptr %d1)
  %k2 = call ptr @g_variant_new_string(ptr @s_ss_k_acc)
  %v2 = call ptr @g_variant_new_string(ptr @s_ss_v_acc)
  %d2 = call ptr @g_variant_new_dict_entry(ptr %k2, ptr %v2)
  call void @g_variant_builder_add_value(ptr %b, ptr %d2)
  %res = call ptr @g_variant_builder_end(ptr %b)
  ret ptr %res
}

; Opens a "plain" Secret Service session; copies object path into out_sess. Returns 1 on success.
define internal i32 @ss_open_session(ptr %conn, ptr %out_sess, i32 %cap) minsize optsize {
entry:
  %args = alloca [2 x ptr], align 8
  %va = call ptr @g_variant_new_string(ptr @s_ss_plain)
  %ve = call ptr @g_variant_new_string(ptr @s_ss_empty)
  %vv = call ptr @g_variant_new_variant(ptr %ve)
  %a0 = getelementptr [2 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [2 x ptr], ptr %args, i64 0, i64 1
  store ptr %va, ptr %a0, align 8
  store ptr %vv, ptr %a1, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 2)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr @s_ss_path, ptr @s_ss_if_svc, ptr @s_ss_m_open, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %ok = icmp ne ptr %rep, null
  br i1 %ok, label %extract, label %ret0
extract:
  %cs = call ptr @g_variant_get_child_value(ptr %rep, i64 1)
  %sp = call ptr @g_variant_get_string(ptr %cs, ptr null)
  %cp = call i32 @lml_str_copy(ptr %out_sess, i32 %cap, ptr %sp)
  call void @g_variant_unref(ptr %cs)
  call void @g_variant_unref(ptr %rep)
  %pos = icmp sgt i32 %cp, 0
  %r = zext i1 %pos to i32
  ret i32 %r
ret0:
  ret i32 0
}

define internal void @ss_close_session(ptr %conn, ptr %sess_path) minsize optsize {
entry:
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr %sess_path, ptr @s_ss_if_sess, ptr @s_ss_m_close, ptr null, ptr null, i32 0, i32 1000, ptr null, ptr null)
  %ok = icmp ne ptr %rep, null
  br i1 %ok, label %unref, label %done
unref:
  call void @g_variant_unref(ptr %rep)
  br label %done
done:
  ret void
}

; Finds existing DeepL-Popup secret item path (unlocking if needed). Returns 1 if found.
define internal i32 @ss_find_item(ptr %conn, ptr %out_item, i32 %cap) minsize optsize {
entry:
  %arg1 = alloca [1 x ptr], align 8
  %b_ao = alloca [128 x i8], align 8
  %attrs = call ptr @ss_build_attrs()
  %p0 = getelementptr [1 x ptr], ptr %arg1, i64 0, i64 0
  store ptr %attrs, ptr %p0, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %arg1, i64 1)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr @s_ss_path, ptr @s_ss_if_svc, ptr @s_ss_m_search, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %ok = icmp ne ptr %rep, null
  br i1 %ok, label %inspect, label %ret0
inspect:
  %unl = call ptr @g_variant_get_child_value(ptr %rep, i64 0)
  %nu = call i64 @g_variant_n_children(ptr %unl)
  %has_u = icmp ugt i64 %nu, 0
  br i1 %has_u, label %take_u, label %chk_locked
take_u:
  %u0 = call ptr @g_variant_get_child_value(ptr %unl, i64 0)
  %us = call ptr @g_variant_get_string(ptr %u0, ptr null)
  %cu = call i32 @lml_str_copy(ptr %out_item, i32 %cap, ptr %us)
  call void @g_variant_unref(ptr %u0)
  call void @g_variant_unref(ptr %unl)
  call void @g_variant_unref(ptr %rep)
  ret i32 1
chk_locked:
  call void @g_variant_unref(ptr %unl)
  %lck = call ptr @g_variant_get_child_value(ptr %rep, i64 1)
  %nl = call i64 @g_variant_n_children(ptr %lck)
  %has_l = icmp ugt i64 %nl, 0
  br i1 %has_l, label %try_unlock, label %free_none
try_unlock:
  %l0 = call ptr @g_variant_get_child_value(ptr %lck, i64 0)
  %ls = call ptr @g_variant_get_string(ptr %l0, ptr null)
  %cl = call i32 @lml_str_copy(ptr %out_item, i32 %cap, ptr %ls)
  call void @g_variant_unref(ptr %l0)
  call void @g_variant_unref(ptr %lck)
  call void @g_variant_unref(ptr %rep)
  ; Attempt non-interactive Unlock([out_item])
  call void @g_variant_builder_init(ptr %b_ao, ptr @vt_ss_ao)
  %vo = call ptr @g_variant_new_object_path(ptr %out_item)
  call void @g_variant_builder_add_value(ptr %b_ao, ptr %vo)
  %vao = call ptr @g_variant_builder_end(ptr %b_ao)
  store ptr %vao, ptr %p0, align 8
  %utup = call ptr @g_variant_new_tuple(ptr %arg1, i64 1)
  %urep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr @s_ss_path, ptr @s_ss_if_svc, ptr @s_ss_m_unlock, ptr %utup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %uok = icmp ne ptr %urep, null
  br i1 %uok, label %chk_u_res, label %ret0
chk_u_res:
  %uu = call ptr @g_variant_get_child_value(ptr %urep, i64 0)
  %nun = call i64 @g_variant_n_children(ptr %uu)
  call void @g_variant_unref(ptr %uu)
  call void @g_variant_unref(ptr %urep)
  %got_u = icmp ugt i64 %nun, 0
  %res = zext i1 %got_u to i32
  ret i32 %res
free_none:
  call void @g_variant_unref(ptr %lck)
  call void @g_variant_unref(ptr %rep)
  br label %ret0
ret0:
  ret i32 0
}

; Loads API key from Secret Service. Returns 1 if found, 0 if not found/unavailable.
define internal i32 @ss_load_key(ptr %out_u8, i32 %cap) minsize optsize {
entry:
  %sess = alloca [256 x i8], align 1
  %item = alloca [256 x i8], align 1
  %b_ao = alloca [128 x i8], align 8
  %args = alloca [2 x ptr], align 8
  %nbytes = alloca i64, align 8
  %conn = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %find, label %ret0
find:
  %found = call i32 @ss_find_item(ptr %conn, ptr %item, i32 256)
  %fok = icmp ne i32 %found, 0
  br i1 %fok, label %open_s, label %close_conn0
open_s:
  %sok = call i32 @ss_open_session(ptr %conn, ptr %sess, i32 256)
  %sb = icmp ne i32 %sok, 0
  br i1 %sb, label %get_sec, label %close_conn0
get_sec:
  call void @g_variant_builder_init(ptr %b_ao, ptr @vt_ss_ao)
  %vi = call ptr @g_variant_new_object_path(ptr %item)
  call void @g_variant_builder_add_value(ptr %b_ao, ptr %vi)
  %vao = call ptr @g_variant_builder_end(ptr %b_ao)
  %vs = call ptr @g_variant_new_object_path(ptr %sess)
  %a0 = getelementptr [2 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [2 x ptr], ptr %args, i64 0, i64 1
  store ptr %vao, ptr %a0, align 8
  store ptr %vs, ptr %a1, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 2)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr @s_ss_path, ptr @s_ss_if_svc, ptr @s_ss_m_getsec, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  call void @ss_close_session(ptr %conn, ptr %sess)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %parse_sec, label %close_conn0
parse_sec:
  ; rep = (a{o(oayays)}) -> child[0] = dict -> child[0] = {o, (o, ay, ay, s)} -> val = child[1] -> secret = child[2]
  %dict = call ptr @g_variant_get_child_value(ptr %rep, i64 0)
  %nd = call i64 @g_variant_n_children(ptr %dict)
  %has_d = icmp ugt i64 %nd, 0
  br i1 %has_d, label %read_ent, label %free_rep0
read_ent:
  %ent = call ptr @g_variant_get_child_value(ptr %dict, i64 0)
  %sec_tup = call ptr @g_variant_get_child_value(ptr %ent, i64 1)
  %val_ay = call ptr @g_variant_get_child_value(ptr %sec_tup, i64 2)
  store i64 0, ptr %nbytes, align 8
  %raw = call ptr @g_variant_get_fixed_array(ptr %val_ay, ptr %nbytes, i64 1)
  %nb = load i64, ptr %nbytes, align 8
  %has_b = icmp ugt i64 %nb, 0
  %has_r = icmp ne ptr %raw, null
  %good = and i1 %has_b, %has_r
  br i1 %good, label %copy_sec, label %free_ent0
copy_sec:
  %cap1 = sub i32 %cap, 1
  %cap64 = sext i32 %cap1 to i64
  %lt = icmp ult i64 %nb, %cap64
  %cn = select i1 %lt, i64 %nb, i64 %cap64
  %cm = call ptr @memcpy(ptr %out_u8, ptr %raw, i64 %cn)
  %np = getelementptr i8, ptr %out_u8, i64 %cn
  store i8 0, ptr %np, align 1
  call void @lml_str_trim_inplace(ptr %out_u8)
  call void @g_variant_unref(ptr %val_ay)
  call void @g_variant_unref(ptr %sec_tup)
  call void @g_variant_unref(ptr %ent)
  call void @g_variant_unref(ptr %dict)
  call void @g_variant_unref(ptr %rep)
  call void @g_object_unref(ptr %conn)
  %fl = call i32 @lml_str_len(ptr %out_u8)
  %fpos = icmp sgt i32 %fl, 0
  %res = zext i1 %fpos to i32
  ret i32 %res
free_ent0:
  call void @g_variant_unref(ptr %val_ay)
  call void @g_variant_unref(ptr %sec_tup)
  call void @g_variant_unref(ptr %ent)
  br label %free_rep0
free_rep0:
  call void @g_variant_unref(ptr %dict)
  call void @g_variant_unref(ptr %rep)
  br label %close_conn0
close_conn0:
  call void @g_object_unref(ptr %conn)
  br label %ret0
ret0:
  ret i32 0
}

; Saves API key to Secret Service (default collection, replace=true). Returns 1 on success.
define internal i32 @ss_save_key(ptr %key_u8, i32 %key_len) minsize optsize {
entry:
  %sess = alloca [256 x i8], align 1
  %b_props = alloca [128 x i8], align 8
  %sec_tup = alloca [4 x ptr], align 8
  %args = alloca [3 x ptr], align 8
  %conn = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %open_s, label %ret0
open_s:
  %sok = call i32 @ss_open_session(ptr %conn, ptr %sess, i32 256)
  %sb = icmp ne i32 %sok, 0
  br i1 %sb, label %build_create, label %close_c0
build_create:
  ; props a{sv}: Label + Attributes
  call void @g_variant_builder_init(ptr %b_props, ptr @vt_ss_asv)
  %kl = call ptr @g_variant_new_string(ptr @s_ss_p_lbl)
  %vl0 = call ptr @g_variant_new_string(ptr @s_ss_v_lbl)
  %vl = call ptr @g_variant_new_variant(ptr %vl0)
  %dl = call ptr @g_variant_new_dict_entry(ptr %kl, ptr %vl)
  call void @g_variant_builder_add_value(ptr %b_props, ptr %dl)
  %ka = call ptr @g_variant_new_string(ptr @s_ss_p_att)
  %va0 = call ptr @ss_build_attrs()
  %va = call ptr @g_variant_new_variant(ptr %va0)
  %da = call ptr @g_variant_new_dict_entry(ptr %ka, ptr %va)
  call void @g_variant_builder_add_value(ptr %b_props, ptr %da)
  %v_props = call ptr @g_variant_builder_end(ptr %b_props)

  ; secret (oayays)
  %vs = call ptr @g_variant_new_object_path(ptr %sess)
  %vpar = call ptr @g_variant_new_fixed_array(ptr @vt_ss_y, ptr null, i64 0, i64 1)
  %kl64 = sext i32 %key_len to i64
  %vval = call ptr @g_variant_new_fixed_array(ptr @vt_ss_y, ptr %key_u8, i64 %kl64, i64 1)
  %vmime = call ptr @g_variant_new_string(ptr @s_ss_mime)
  %s0 = getelementptr [4 x ptr], ptr %sec_tup, i64 0, i64 0
  %s1 = getelementptr [4 x ptr], ptr %sec_tup, i64 0, i64 1
  %s2 = getelementptr [4 x ptr], ptr %sec_tup, i64 0, i64 2
  %s3 = getelementptr [4 x ptr], ptr %sec_tup, i64 0, i64 3
  store ptr %vs, ptr %s0, align 8
  store ptr %vpar, ptr %s1, align 8
  store ptr %vval, ptr %s2, align 8
  store ptr %vmime, ptr %s3, align 8
  %v_sec = call ptr @g_variant_new_tuple(ptr %sec_tup, i64 4)
  %v_rep = call ptr @g_variant_new_boolean(i32 1)

  %a0 = getelementptr [3 x ptr], ptr %args, i64 0, i64 0
  %a1 = getelementptr [3 x ptr], ptr %args, i64 0, i64 1
  %a2 = getelementptr [3 x ptr], ptr %args, i64 0, i64 2
  store ptr %v_props, ptr %a0, align 8
  store ptr %v_sec, ptr %a1, align 8
  store ptr %v_rep, ptr %a2, align 8
  %tup = call ptr @g_variant_new_tuple(ptr %args, i64 3)
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr @s_ss_def_col, ptr @s_ss_if_col, ptr @s_ss_m_create, ptr %tup, ptr null, i32 0, i32 3000, ptr null, ptr null)
  call void @ss_close_session(ptr %conn, ptr %sess)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %check_created, label %close_c0
check_created:
  %c_item = call ptr @g_variant_get_child_value(ptr %rep, i64 0)
  %is_p = call ptr @g_variant_get_string(ptr %c_item, ptr null)
  ; Non-"/" item path means created immediately without interactive prompt
  %b1 = getelementptr i8, ptr %is_p, i64 1
  %c1 = load i8, ptr %b1, align 1
  %created = icmp ne i8 %c1, 0
  call void @g_variant_unref(ptr %c_item)
  call void @g_variant_unref(ptr %rep)
  call void @g_object_unref(ptr %conn)
  %res = zext i1 %created to i32
  ret i32 %res
close_c0:
  call void @g_object_unref(ptr %conn)
  br label %ret0
ret0:
  ret i32 0
}

define internal void @ss_delete_key() minsize optsize {
entry:
  %item = alloca [256 x i8], align 1
  %conn = call ptr @g_bus_get_sync(i32 2, ptr null, ptr null)
  %cok = icmp ne ptr %conn, null
  br i1 %cok, label %find, label %done
find:
  %found = call i32 @ss_find_item(ptr %conn, ptr %item, i32 256)
  %fok = icmp ne i32 %found, 0
  br i1 %fok, label %del, label %unref_c
del:
  %rep = call ptr @g_dbus_connection_call_sync(ptr %conn, ptr @s_ss_bus, ptr %item, ptr @s_ss_if_item, ptr @s_ss_m_delete, ptr null, ptr null, i32 0, i32 3000, ptr null, ptr null)
  %rok = icmp ne ptr %rep, null
  br i1 %rok, label %unref_r, label %unref_c
unref_r:
  call void @g_variant_unref(ptr %rep)
  br label %unref_c
unref_c:
  call void @g_object_unref(ptr %conn)
  br label %done
done:
  ret void
}

; ============================================================================
; Public API Key Load / Save (Env -> Secret Service -> 0600 file fallback)
; ============================================================================

define dso_local i32 @settings_load_api_key(ptr %out_u8, i32 %cap, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  store i8 0, ptr %out_u8, align 1

  ; 1. Environment variable DEEPL_AUTH_KEY (always highest priority)
  %env = call ptr @getenv(ptr @s_env_key)
  %has_e = icmp ne ptr %env, null
  br i1 %has_e, label %use_env, label %try_ss
use_env:
  %ce = call i32 @lml_str_copy(ptr %out_u8, i32 %cap, ptr %env)
  call void @lml_str_trim_inplace(ptr %out_u8)
  %el = call i32 @lml_str_len(ptr %out_u8)
  %ep = icmp sgt i32 %el, 0
  br i1 %ep, label %ret1, label %try_ss

try_ss:
  ; 2. Secret Service D-Bus (KWallet / GNOME Keyring)
  %ss_ok = call i32 @ss_load_key(ptr %out_u8, i32 %cap)
  %ss_b = icmp ne i32 %ss_ok, 0
  br i1 %ss_b, label %ret1, label %try_file

try_file:
  ; 3. Fallback local 0600 file
  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_key_file)
  %fd = call i32 (ptr, i32, ...) @open(ptr %file, i32 524288, i32 0)
  %fok = icmp sge i32 %fd, 0
  br i1 %fok, label %rd_file, label %ret0
rd_file:
  %cap1 = sub i32 %cap, 1
  %cap64 = sext i32 %cap1 to i64
  %n = call i64 @read(i32 %fd, ptr %out_u8, i64 %cap64)
  %cl = call i32 @close(i32 %fd)
  %pos = icmp sgt i64 %n, 0
  br i1 %pos, label %fin_file, label %ret0
fin_file:
  %np = getelementptr i8, ptr %out_u8, i64 %n
  store i8 0, ptr %np, align 1
  call void @lml_str_trim_inplace(ptr %out_u8)
  %fl = call i32 @lml_str_len(ptr %out_u8)
  %fp = icmp sgt i32 %fl, 0
  br i1 %fp, label %ret1, label %ret0
ret1:
  ret i32 1
ret0:
  store i8 0, ptr %out_u8, align 1
  ret i32 0
}

define dso_local i32 @settings_save_api_key(ptr %utf8, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %trimmed = alloca [256 x i8], align 1
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %code_w = alloca [32 x i16], align 2
  %n = call i32 @lml_str_copy(ptr %trimmed, i32 256, ptr %utf8)
  call void @lml_str_trim_inplace(ptr %trimmed)
  %len = call i32 @lml_str_len(ptr %trimmed)

  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_key_file)

  %is_z = icmp eq i32 %len, 0
  br i1 %is_z, label %do_delete, label %try_ss

do_delete:
  call void @ss_delete_key()
  %ul0 = call i32 @unlink(ptr %file)
  ret i32 1

try_ss:
  %ss_ok = call i32 @ss_save_key(ptr %trimmed, i32 %len)
  %ss_b = icmp ne i32 %ss_ok, 0
  br i1 %ss_b, label %ss_saved, label %fallback_file
ss_saved:
  ; Remove any leftover plaintext fallback file once saved in Secret Service
  %ul1 = call i32 @unlink(ptr %file)
  ret i32 1

fallback_file:
  %dok = call i32 @ensure_config_dir(ptr %dir)
  %d_good = icmp ne i32 %dok, 0
  br i1 %d_good, label %wr_file, label %err_wr
wr_file:
  %wok = call i32 @write_file_atomic(ptr %file, ptr %trimmed, i32 %len, i32 384) ; 0600
  %w_good = icmp ne i32 %wok, 0
  br i1 %w_good, label %ret1, label %err_wr
err_wr:
  %ep = call ptr @__errno_location()
  %ev = load i32, ptr %ep, align 4
  call void @format_errno_w(i32 %ev, ptr %code_w, i32 32)
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 41, i32 %lang, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret1:
  ret i32 1
}
