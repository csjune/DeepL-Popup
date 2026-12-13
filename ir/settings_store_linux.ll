; settings_store_linux.ll -- Linux settings.json persistence
; ($XDG_CONFIG_HOME/deepl-popup/settings.json) and API key storage:
;   1. DEEPL_AUTH_KEY environment variable (highest priority)
;   2. Secret Service D-Bus via lml-ext/secret (KWallet / GNOME Keyring)
;   3. Fallback 0600 file ($XDG_CONFIG_HOME/deepl-popup/api_key)

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }

; lml/core, lml/fs, lml-ext/secret, i18n, and portable json_settings imports
declare ptr @memcpy(ptr, ptr, i64)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_append(ptr, i32, ptr)
declare void @lml_str_trim_inplace(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_from_u32(ptr, i32, i32)

declare i32 @lml_fs_mkdir_p(ptr, i32)
declare i32 @lml_fs_remove(ptr)
declare i32 @lml_fs_read_file(ptr, ptr, i32, ptr)
declare i32 @lml_fs_write_file_atomic(ptr, ptr, i32, i32, ptr)
declare i32 @lml_fs_get_env(ptr, ptr, i32)
declare i32 @lml_fs_user_config_dir(ptr, i32)

declare i32 @lml_secret_load(ptr, ptr, ptr, i32)
declare i32 @lml_secret_save(ptr, ptr, ptr, ptr, i32)
declare i32 @lml_secret_delete(ptr, ptr)

declare i32 @i18n_current()
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare void @prefs_init_default(ptr)
declare void @prefs_push_suggested_unique(ptr, ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)

; Paths, environment, and Secret Service identifiers
@s_env_key = private unnamed_addr constant [15 x i8] c"DEEPL_AUTH_KEY\00", align 1
@s_app_dir = private unnamed_addr constant [13 x i8] c"/deepl-popup\00", align 1
@s_set_file = private unnamed_addr constant [15 x i8] c"/settings.json\00", align 1
@s_key_file = private unnamed_addr constant [9 x i8] c"/api_key\00", align 1
@s_rel_cfg = private unnamed_addr constant [15 x i8] c"./.deepl-popup\00", align 1
@s_def_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@s_def_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
@s_sec_svc = private unnamed_addr constant [12 x i8] c"DeepL-Popup\00", align 1
@s_sec_acc = private unnamed_addr constant [8 x i8] c"api-key\00", align 1
@s_sec_lbl = private unnamed_addr constant [20 x i8] c"DeepL Popup API Key\00", align 1
@w_err_pfx = private unnamed_addr constant [7 x i16] [i16 69, i16 114, i16 114, i16 111, i16 114, i16 32, i16 0], align 2

; ============================================================================
; Path & Error Formatting Helpers
; ============================================================================

define internal void @linux_config_dir(ptr %out_dir, i32 %cap) minsize optsize nounwind {
entry:
  %ok = call i32 @lml_fs_user_config_dir(ptr %out_dir, i32 %cap)
  %has = icmp ne i32 %ok, 0
  br i1 %has, label %append_app, label %fallback
append_app:
  %a1 = call i32 @lml_str_append(ptr %out_dir, i32 %cap, ptr @s_app_dir)
  ret void
fallback:
  %c1 = call i32 @lml_str_copy(ptr %out_dir, i32 %cap, ptr @s_rel_cfg)
  ret void
}

define internal void @format_errno_w(i32 %code, ptr %out_w, i32 %cap) minsize optsize nounwind {
entry:
  %num = alloca [16 x i16], align 2
  %a = call i32 @lml_wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_pfx)
  %b = call i32 @lml_wstr_from_u32(ptr %num, i32 16, i32 %code)
  %c = call i32 @lml_wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

; ============================================================================
; Settings JSON Load / Save
; ============================================================================

define dso_local void @settings_load_file(ptr %prefs) minsize optsize nounwind {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  call void @prefs_init_default(ptr %prefs)
  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_set_file)
  call void @lml_buf_init(ptr %buf)
  %ok = call i32 @lml_fs_read_file(ptr %file, ptr %buf, i32 4194304, ptr null)
  %r_good = icmp ne i32 %ok, 0
  br i1 %r_good, label %chk_data, label %free_def
chk_data:
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %dp, align 8
  %len = load i32, ptr %lp, align 4
  %has_d = icmp sgt i32 %len, 0
  br i1 %has_d, label %parse, label %free_def
parse:
  %pr = call i32 @settings_parse_json(ptr %data, i32 %len, ptr %prefs)
  call void @lml_buf_free(ptr %buf)
  ret void
free_def:
  call void @lml_buf_free(ptr %buf)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret void
}

define dso_local i32 @settings_save_file(ptr %prefs, ptr %err_w, i32 %err_cap) minsize optsize nounwind {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %code_w = alloca [32 x i16], align 2
  %buf = alloca %struct.ByteBuf, align 8
  %err_code = alloca i32, align 4
  call void @lml_buf_init(ptr %buf)
  call void @linux_config_dir(ptr %dir, i32 1024)
  %dok = call i32 @lml_fs_mkdir_p(ptr %dir, i32 448) ; 0700
  %d_good = icmp ne i32 %dok, 0
  br i1 %d_good, label %serialize, label %err_dir
err_dir:
  call void @format_errno_w(i32 13, ptr %code_w, i32 32)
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
  store i32 0, ptr %err_code, align 4
  %wok = call i32 @lml_fs_write_file_atomic(ptr %file, ptr %data, i32 %len, i32 384, ptr %err_code) ; 0600
  %w_good = icmp ne i32 %wok, 0
  br i1 %w_good, label %ok, label %err_wr
err_wr:
  %ev3 = load i32, ptr %err_code, align 4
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
; Public API Key Load / Save (Env -> Secret Service -> 0600 file fallback)
; ============================================================================

define dso_local i32 @settings_load_api_key(ptr %out_u8, i32 %cap, ptr %err_w, i32 %err_cap) minsize optsize nounwind {
entry:
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %buf = alloca %struct.ByteBuf, align 8
  store i8 0, ptr %out_u8, align 1

  ; 1. Environment variable DEEPL_AUTH_KEY (highest priority)
  %he = call i32 @lml_fs_get_env(ptr @s_env_key, ptr %out_u8, i32 %cap)
  %has_e = icmp ne i32 %he, 0
  br i1 %has_e, label %chk_env, label %try_ss
chk_env:
  call void @lml_str_trim_inplace(ptr %out_u8)
  %el = call i32 @lml_str_len(ptr %out_u8)
  %ep = icmp sgt i32 %el, 0
  br i1 %ep, label %ret1, label %try_ss

try_ss:
  ; 2. Secret Service D-Bus (KWallet / GNOME Keyring)
  %ss_ok = call i32 @lml_secret_load(ptr @s_sec_svc, ptr @s_sec_acc, ptr %out_u8, i32 %cap)
  %ss_b = icmp ne i32 %ss_ok, 0
  br i1 %ss_b, label %chk_ss, label %try_file
chk_ss:
  call void @lml_str_trim_inplace(ptr %out_u8)
  %sl = call i32 @lml_str_len(ptr %out_u8)
  %sp = icmp sgt i32 %sl, 0
  br i1 %sp, label %ret1, label %try_file

try_file:
  ; 3. Fallback local 0600 file
  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_key_file)
  call void @lml_buf_init(ptr %buf)
  %rok = call i32 @lml_fs_read_file(ptr %file, ptr %buf, i32 4096, ptr null)
  %r_good = icmp ne i32 %rok, 0
  br i1 %r_good, label %fin_file, label %free_ret0
fin_file:
  %dp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %lp = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %dp, align 8
  %len = load i32, ptr %lp, align 4
  %pos = icmp sgt i32 %len, 0
  br i1 %pos, label %copy_f, label %free_ret0
copy_f:
  %cap1 = sub i32 %cap, 1
  %lt = icmp slt i32 %len, %cap1
  %cn32 = select i1 %lt, i32 %len, i32 %cap1
  %cn64 = zext i32 %cn32 to i64
  %cm = call ptr @memcpy(ptr %out_u8, ptr %data, i64 %cn64)
  %np = getelementptr i8, ptr %out_u8, i64 %cn64
  store i8 0, ptr %np, align 1
  call void @lml_buf_free(ptr %buf)
  call void @lml_str_trim_inplace(ptr %out_u8)
  %fl = call i32 @lml_str_len(ptr %out_u8)
  %fp = icmp sgt i32 %fl, 0
  br i1 %fp, label %ret1, label %ret0
free_ret0:
  call void @lml_buf_free(ptr %buf)
  br label %ret0
ret1:
  ret i32 1
ret0:
  store i8 0, ptr %out_u8, align 1
  ret i32 0
}

define dso_local i32 @settings_save_api_key(ptr %utf8, ptr %err_w, i32 %err_cap) minsize optsize nounwind {
entry:
  %trimmed = alloca [256 x i8], align 1
  %dir = alloca [1024 x i8], align 1
  %file = alloca [1024 x i8], align 1
  %code_w = alloca [32 x i16], align 2
  %err_code = alloca i32, align 4
  %n = call i32 @lml_str_copy(ptr %trimmed, i32 256, ptr %utf8)
  call void @lml_str_trim_inplace(ptr %trimmed)
  %len = call i32 @lml_str_len(ptr %trimmed)

  call void @linux_config_dir(ptr %dir, i32 1024)
  %c1 = call i32 @lml_str_copy(ptr %file, i32 1024, ptr %dir)
  %c2 = call i32 @lml_str_append(ptr %file, i32 1024, ptr @s_key_file)

  %is_z = icmp eq i32 %len, 0
  br i1 %is_z, label %do_delete, label %try_ss

do_delete:
  %sd = call i32 @lml_secret_delete(ptr @s_sec_svc, ptr @s_sec_acc)
  %ul0 = call i32 @lml_fs_remove(ptr %file)
  ret i32 1

try_ss:
  %ss_ok = call i32 @lml_secret_save(ptr @s_sec_svc, ptr @s_sec_acc, ptr @s_sec_lbl, ptr %trimmed, i32 %len)
  %ss_b = icmp ne i32 %ss_ok, 0
  br i1 %ss_b, label %ss_saved, label %fallback_file
ss_saved:
  ; Remove any leftover plaintext fallback file once saved in Secret Service
  %ul1 = call i32 @lml_fs_remove(ptr %file)
  ret i32 1

fallback_file:
  %dok = call i32 @lml_fs_mkdir_p(ptr %dir, i32 448) ; 0700
  %d_good = icmp ne i32 %dok, 0
  br i1 %d_good, label %wr_file, label %err_dir
err_dir:
  store i32 13, ptr %err_code, align 4
  br label %err_wr
wr_file:
  store i32 0, ptr %err_code, align 4
  %wok = call i32 @lml_fs_write_file_atomic(ptr %file, ptr %trimmed, i32 %len, i32 384, ptr %err_code) ; 0600
  %w_good = icmp ne i32 %wok, 0
  br i1 %w_good, label %ret1, label %err_wr
err_wr:
  %ev = load i32, ptr %err_code, align 4
  call void @format_errno_w(i32 %ev, ptr %code_w, i32 32)
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 41, i32 %lang, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret1:
  ret i32 1
}
