; settings_store_win.ll -- Windows settings.json persistence (%APPDATA%\DeepL Popup)
; and Windows Credential Manager API key storage.

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }

; Runtime, i18n, and portable json_settings imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare void @lml_str_trim_inplace(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_format_u32_dec(ptr, i32, i32)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare i32 @i18n_current()
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare void @secure_zero_mem(ptr, i64)
declare void @prefs_init_default(ptr)
declare void @prefs_push_suggested_unique(ptr, ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)

; Win32 imports (kernel32, advapi32)
declare dllimport i32 @GetLastError()
declare dllimport i32 @GetEnvironmentVariableW(ptr, ptr, i32)
declare dllimport i32 @CreateDirectoryW(ptr, ptr)
declare dllimport ptr @CreateFileW(ptr, i32, i32, ptr, i32, i32, ptr)
declare dllimport i32 @GetFileSizeEx(ptr, ptr)
declare dllimport i32 @ReadFile(ptr, ptr, i32, ptr, ptr)
declare dllimport i32 @WriteFile(ptr, ptr, i32, ptr, ptr)
declare dllimport i32 @CloseHandle(ptr)
declare dllimport i32 @MoveFileExW(ptr, ptr, i32)
declare dllimport i32 @DeleteFileW(ptr)
declare dllimport i32 @MultiByteToWideChar(i32, i32, ptr, i32, ptr, i32)
declare dllimport i32 @CredReadW(ptr, i32, i32, ptr)
declare dllimport i32 @CredWriteW(ptr, i32)
declare dllimport i32 @CredDeleteW(ptr, i32, i32)
declare dllimport void @CredFree(ptr)

@s_def_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@s_def_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
; UTF-16 Windows paths & Credential Manager strings
@w_appdata = private unnamed_addr constant [8 x i16] [i16 65, i16 80, i16 80, i16 68, i16 65, i16 84, i16 65, i16 0], align 2
@w_env_key = private unnamed_addr constant [15 x i16] [i16 68, i16 69, i16 69, i16 80, i16 76, i16 95, i16 65, i16 85, i16 84, i16 72, i16 95, i16 75, i16 69, i16 89, i16 0], align 2
@w_bs_appdir = private unnamed_addr constant [13 x i16] [i16 92, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2
@w_bs_settings = private unnamed_addr constant [15 x i16] [i16 92, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 46, i16 106, i16 115, i16 111, i16 110, i16 0], align 2
@w_settings_rel = private unnamed_addr constant [14 x i16] [i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 46, i16 106, i16 115, i16 111, i16 110, i16 0], align 2
@w_tmp_ext = private unnamed_addr constant [5 x i16] [i16 46, i16 116, i16 109, i16 112, i16 0], align 2
@w_cred_target = private unnamed_addr constant [25 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 47, i16 65, i16 80, i16 73, i16 32, i16 65, i16 117, i16 116, i16 104, i16 32, i16 75, i16 101, i16 121, i16 0], align 2
@w_cred_user = private unnamed_addr constant [12 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2
@w_err_code_pfx = private unnamed_addr constant [7 x i16] [i16 69, i16 114, i16 114, i16 111, i16 114, i16 32, i16 0], align 2

define internal void @build_settings_paths(ptr %dir_w, i32 %dir_cap, ptr %file_w, i32 %file_cap) nounwind {
entry:
  %n = call i32 @GetEnvironmentVariableW(ptr @w_appdata, ptr %dir_w, i32 %dir_cap)
  %gt0 = icmp ugt i32 %n, 0
  %ltc = icmp ult i32 %n, %dir_cap
  %need = add i32 %n, 32
  %fit_d = icmp ule i32 %need, %dir_cap
  %fit_f = icmp ule i32 %need, %file_cap
  %fit_1 = and i1 %gt0, %ltc
  %fit_2 = and i1 %fit_d, %fit_f
  %has = and i1 %fit_1, %fit_2
  br i1 %has, label %with_appdata, label %fallback
with_appdata:
  %a1 = call i32 @lml_wstr_append(ptr %dir_w, i32 %dir_cap, ptr @w_bs_appdir)
  %f1 = call i32 @lml_wstr_copy(ptr %file_w, i32 %file_cap, ptr %dir_w)
  %f2 = call i32 @lml_wstr_append(ptr %file_w, i32 %file_cap, ptr @w_bs_settings)
  ret void
fallback:
  store i16 0, ptr %dir_w, align 2
  %f0 = call i32 @lml_wstr_copy(ptr %file_w, i32 %file_cap, ptr @w_settings_rel)
  ret void
}

define internal void @format_win32_err_code(i32 %code, ptr %out_w, i32 %cap) nounwind {
  %num = alloca [16 x i16], align 2
  %a = call i32 @lml_wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_code_pfx)
  %b = call i32 @lml_wstr_format_u32_dec(ptr %num, i32 16, i32 %code)
  %c = call i32 @lml_wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

define dso_local void @settings_load_file(ptr %prefs) nounwind {
entry:
  %dir_w = alloca [520 x i16], align 2
  %file_w = alloca [520 x i16], align 2
  %fsize = alloca i64, align 8
  %read_n = alloca i32, align 4
  call void @prefs_init_default(ptr %prefs)
  call void @build_settings_paths(ptr %dir_w, i32 520, ptr %file_w, i32 520)
  %h = call ptr @CreateFileW(ptr %file_w, i32 -2147483648, i32 1, ptr null, i32 3, i32 128, ptr null)
  %inv = icmp eq ptr %h, inttoptr (i64 -1 to ptr)
  br i1 %inv, label %defaults, label %read_size
read_size:
  %ok_sz = call i32 @GetFileSizeEx(ptr %h, ptr %fsize)
  %sz = load i64, ptr %fsize, align 8
  %b1 = icmp ne i32 %ok_sz, 0
  %b2 = icmp sgt i64 %sz, 0
  %b3 = icmp sle i64 %sz, 4194304
  %b23 = and i1 %b2, %b3
  %valid_sz = and i1 %b1, %b23
  br i1 %valid_sz, label %alloc_read, label %close_def
alloc_read:
  %sz1 = add i64 %sz, 1
  %buf = call ptr @lml_alloc_zero(i64 %sz1)
  %bn = icmp eq ptr %buf, null
  br i1 %bn, label %close_def, label %do_read
do_read:
  store i32 0, ptr %read_n, align 4
  %sz32 = trunc i64 %sz to i32
  %ok_r = call i32 @ReadFile(ptr %h, ptr %buf, i32 %sz32, ptr %read_n, ptr null)
  %cl1 = call i32 @CloseHandle(ptr %h)
  %r_ok = icmp ne i32 %ok_r, 0
  br i1 %r_ok, label %parse_read, label %read_fail
parse_read:
  %rn = load i32, ptr %read_n, align 4
  %parsed = call i32 @settings_parse_json(ptr %buf, i32 %rn, ptr %prefs)
  call void @lml_free(ptr %buf)
  ret void
read_fail:
  call void @lml_free(ptr %buf)
  br label %defaults
close_def:
  %cl0 = call i32 @CloseHandle(ptr %h)
  br label %defaults
defaults:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret void
}

define dso_local i32 @settings_save_file(ptr %prefs, ptr %err_w, i32 %err_cap) nounwind {
entry:
  %dir_w = alloca [520 x i16], align 2
  %file_w = alloca [520 x i16], align 2
  %tmp_w = alloca [520 x i16], align 2
  %code_w = alloca [32 x i16], align 2
  %written = alloca i32, align 4
  %buf = alloca %struct.ByteBuf, align 8
  call void @lml_buf_init(ptr %buf)
  call void @build_settings_paths(ptr %dir_w, i32 520, ptr %file_w, i32 520)

  %d0 = load i16, ptr %dir_w, align 2
  %has_d = icmp ne i16 %d0, 0
  br i1 %has_d, label %mk_dir, label %serialize
mk_dir:
  %ok_d = call i32 @CreateDirectoryW(ptr %dir_w, ptr null)
  %d_ok = icmp ne i32 %ok_d, 0
  br i1 %d_ok, label %serialize, label %chk_exists
chk_exists:
  %le_d = call i32 @GetLastError()
  %already = icmp eq i32 %le_d, 183
  br i1 %already, label %serialize, label %err_dir
err_dir:
  call void @format_win32_err_code(i32 %le_d, ptr %code_w, i32 32)
  %lang_d = call i32 @i18n_current()
  %m_d = call i32 @msg_format_w(i32 37, i32 %lang_d, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail

serialize:
  %ok_ser = call i32 @settings_serialize_json(ptr %prefs, ptr %buf)
  %ser_ok = icmp ne i32 %ok_ser, 0
  br i1 %ser_ok, label %write_tmp, label %err_ser
err_ser:
  call void @format_win32_err_code(i32 14, ptr %code_w, i32 32)
  %lang_s = call i32 @i18n_current()
  %m_s = call i32 @msg_format_w(i32 38, i32 %lang_s, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail

write_tmp:
  %t1 = call i32 @lml_wstr_copy(ptr %tmp_w, i32 520, ptr %file_w)
  %t2 = call i32 @lml_wstr_append(ptr %tmp_w, i32 520, ptr @w_tmp_ext)
  %h = call ptr @CreateFileW(ptr %tmp_w, i32 1073741824, i32 0, ptr null, i32 2, i32 128, ptr null)
  %inv = icmp eq ptr %h, inttoptr (i64 -1 to ptr)
  br i1 %inv, label %err_save, label %do_write
do_write:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %len = load i32, ptr %p_len, align 4
  store i32 0, ptr %written, align 4
  %ok_w = call i32 @WriteFile(ptr %h, ptr %data, i32 %len, ptr %written, ptr null)
  %w1 = icmp ne i32 %ok_w, 0
  br i1 %w1, label %chk_wn, label %err_write_close
chk_wn:
  %wn = load i32, ptr %written, align 4
  %w2 = icmp eq i32 %wn, %len
  %cl_ok = call i32 @CloseHandle(ptr %h)
  br i1 %w2, label %do_rename, label %err_partial_del
err_write_close:
  %le_w = call i32 @GetLastError()
  %cl_err = call i32 @CloseHandle(ptr %h)
  br label %err_save_del
err_partial_del:
  br label %err_save_del
do_rename:
  %ok_mv = call i32 @MoveFileExW(ptr %tmp_w, ptr %file_w, i32 1)
  %mv_ok = icmp ne i32 %ok_mv, 0
  br i1 %mv_ok, label %ok, label %err_mv_del
err_mv_del:
  %le_mv = call i32 @GetLastError()
  br label %err_save_del
err_save_del:
  %le_m = phi i32 [ %le_w, %err_write_close ], [ 112, %err_partial_del ], [ %le_mv, %err_mv_del ]
  %del = call i32 @DeleteFileW(ptr %tmp_w)
  call void @format_win32_err_code(i32 %le_m, ptr %code_w, i32 32)
  %lang_m = call i32 @i18n_current()
  %m_m = call i32 @msg_format_w(i32 39, i32 %lang_m, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail
err_save:
  %le_o = call i32 @GetLastError()
  call void @format_win32_err_code(i32 %le_o, ptr %code_w, i32 32)
  %lang_o = call i32 @i18n_current()
  %m_o = call i32 @msg_format_w(i32 39, i32 %lang_o, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  br label %fail
ok:
  call void @lml_buf_free(ptr %buf)
  ret i32 1
fail:
  call void @lml_buf_free(ptr %buf)
  ret i32 0
}


define dso_local i32 @settings_load_api_key(ptr %out_u8, i32 %cap, ptr %err_w, i32 %err_cap) nounwind {
entry:
  %env_w = alloca [256 x i16], align 2
  %cred_pp = alloca ptr, align 8
  %code_w = alloca [32 x i16], align 2
  %bad_p = icmp eq ptr %out_u8, null
  %bad_c = icmp sle i32 %cap, 0
  %bad_out = or i1 %bad_p, %bad_c
  br i1 %bad_out, label %ret_err, label %init_out
init_out:
  store i8 0, ptr %out_u8, align 1

  %en = call i32 @GetEnvironmentVariableW(ptr @w_env_key, ptr %env_w, i32 256)
  %e1 = icmp ugt i32 %en, 0
  %e2 = icmp ult i32 %en, 256
  %has_env = and i1 %e1, %e2
  br i1 %has_env, label %use_env, label %read_cred
use_env:
  %u8n = call i32 @lml_utf16_to_utf8_buf(ptr %env_w, i32 %en, ptr %out_u8, i32 %cap)
  call void @secure_zero_mem(ptr %env_w, i64 512)
  call void @lml_str_trim_inplace(ptr %out_u8)
  %elen = call i32 @lml_str_len(ptr %out_u8)
  %epos = icmp sgt i32 %elen, 0
  br i1 %epos, label %ret1, label %read_cred

read_cred:
  store ptr null, ptr %cred_pp, align 8
  %ok_r = call i32 @CredReadW(ptr @w_cred_target, i32 1, i32 0, ptr %cred_pp)
  %rok = icmp ne i32 %ok_r, 0
  br i1 %rok, label %got_cred, label %read_err
read_err:
  %le = call i32 @GetLastError()
  %not_found = icmp eq i32 %le, 1168
  br i1 %not_found, label %ret0, label %err_read
err_read:
  call void @format_win32_err_code(i32 %le, ptr %code_w, i32 32)
  %lang1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 40, i32 %lang1, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 -1

got_cred:
  %cred = load ptr, ptr %cred_pp, align 8
  %c_null = icmp eq ptr %cred, null
  br i1 %c_null, label %err_invalid_cred, label %inspect_cred
err_invalid_cred:
  %lang2 = call i32 @i18n_current()
  %m2 = call i32 @msg_format_w(i32 26, i32 %lang2, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 -1

inspect_cred:
  %p_bsz = getelementptr i8, ptr %cred, i64 32
  %bsz = load i32, ptr %p_bsz, align 4
  %z_blob = icmp eq i32 %bsz, 0
  br i1 %z_blob, label %free_ret0, label %chk_blob
chk_blob:
  %p_blob = getelementptr i8, ptr %cred, i64 40
  %blob = load ptr, ptr %p_blob, align 8
  %b_null = icmp eq ptr %blob, null
  %max = sub i32 %cap, 1
  %too_big = icmp ugt i32 %bsz, %max
  %bad_blob = or i1 %b_null, %too_big
  br i1 %bad_blob, label %free_err_inv, label %validate_utf8
validate_utf8:
  %valid_u8 = call i32 @MultiByteToWideChar(i32 65001, i32 8, ptr %blob, i32 %bsz, ptr null, i32 0)
  %u8_bad = icmp sle i32 %valid_u8, 0
  br i1 %u8_bad, label %free_err_inv, label %copy_blob
copy_blob:
  %cn64 = zext i32 %bsz to i64
  %cp = call ptr @memcpy(ptr %out_u8, ptr %blob, i64 %cn64)
  %nul_p = getelementptr i8, ptr %out_u8, i64 %cn64
  store i8 0, ptr %nul_p, align 1
  call void @CredFree(ptr %cred)
  %raw_klen = call i32 @lml_str_len(ptr %out_u8)
  %has_knul = icmp ne i32 %raw_klen, %bsz
  br i1 %has_knul, label %err_inv_key, label %trim_key
err_inv_key:
  call void @secure_zero_mem(ptr %out_u8, i64 %cn64)
  %lang3b = call i32 @i18n_current()
  %m3b = call i32 @msg_format_w(i32 27, i32 %lang3b, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 -1
trim_key:
  call void @lml_str_trim_inplace(ptr %out_u8)
  %klen = call i32 @lml_str_len(ptr %out_u8)
  %has_k = icmp sgt i32 %klen, 0
  br i1 %has_k, label %ret1, label %ret0
free_err_inv:
  call void @CredFree(ptr %cred)
  %lang3 = call i32 @i18n_current()
  %m3 = call i32 @msg_format_w(i32 27, i32 %lang3, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 -1
free_ret0:
  call void @CredFree(ptr %cred)
  ret i32 0
ret1:
  ret i32 1
ret0:
  ret i32 0
ret_err:
  ret i32 -1
}

define dso_local i32 @settings_save_api_key(ptr %utf8, ptr %err_w, i32 %err_cap) nounwind {
entry:
  %trimmed = alloca [256 x i8], align 1
  %cred = alloca [80 x i8], align 8
  %code_w = alloca [32 x i16], align 2
  %n = call i32 @lml_str_copy(ptr %trimmed, i32 256, ptr %utf8)
  call void @lml_str_trim_inplace(ptr %trimmed)
  %len = call i32 @lml_str_len(ptr %trimmed)
  %is_z = icmp eq i32 %len, 0
  br i1 %is_z, label %do_delete, label %do_write
do_delete:
  %d = call i32 @CredDeleteW(ptr @w_cred_target, i32 1, i32 0)
  %d_ok = icmp ne i32 %d, 0
  br i1 %d_ok, label %ret_ok, label %chk_del_err
chk_del_err:
  %le_d = call i32 @GetLastError()
  %not_found = icmp eq i32 %le_d, 1168
  br i1 %not_found, label %ret_ok, label %err_cred
do_write:
  %z = call ptr @memset(ptr %cred, i32 0, i64 80)
  %p_type = getelementptr i8, ptr %cred, i64 4
  store i32 1, ptr %p_type, align 4
  %p_tgt = getelementptr i8, ptr %cred, i64 8
  store ptr @w_cred_target, ptr %p_tgt, align 8
  %p_bsz = getelementptr i8, ptr %cred, i64 32
  store i32 %len, ptr %p_bsz, align 4
  %p_blob = getelementptr i8, ptr %cred, i64 40
  store ptr %trimmed, ptr %p_blob, align 8
  %p_per = getelementptr i8, ptr %cred, i64 48
  store i32 2, ptr %p_per, align 4
  %p_usr = getelementptr i8, ptr %cred, i64 72
  store ptr @w_cred_user, ptr %p_usr, align 8
  %ok = call i32 @CredWriteW(ptr %cred, i32 0)
  %ok_b = icmp ne i32 %ok, 0
  br i1 %ok_b, label %ret_ok, label %err_write
err_write:
  %le_w = call i32 @GetLastError()
  br label %err_cred
err_cred:
  %le = phi i32 [ %le_d, %chk_del_err ], [ %le_w, %err_write ]
  call void @secure_zero_mem(ptr %trimmed, i64 256)
  call void @format_win32_err_code(i32 %le, ptr %code_w, i32 32)
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 41, i32 %lang, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret_ok:
  call void @secure_zero_mem(ptr %trimmed, i64 256)
  ret i32 1
}
