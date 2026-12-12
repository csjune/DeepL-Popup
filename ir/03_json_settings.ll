; 03_json_settings.ll -- UTF-8 JSON serializer & streaming parser (with \uXXXX
; surrogate pairs), atomic settings.json persistence + legacy migration, and
; Windows Credential Manager API key storage.

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.JsonCursor = type { ptr, i32, i32 }

; Runtime & i18n imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @dp_alloc_zero(i64)
declare void @dp_free(ptr)
declare void @buf_init(ptr)
declare void @buf_free(ptr)
declare i32 @buf_push_u8(ptr, i8)
declare i32 @buf_push_bytes(ptr, ptr, i32)
declare i32 @buf_push_cstr(ptr, ptr)
declare i32 @str_len(ptr)
declare i32 @str_eq(ptr, ptr)
declare i32 @str_eq_icase(ptr, ptr)
declare i32 @str_copy(ptr, i32, ptr)
declare void @str_trim_inplace(ptr)
declare i32 @wstr_copy(ptr, i32, ptr)
declare i32 @wstr_append(ptr, i32, ptr)
declare i32 @wstr_from_u32(ptr, i32, i32)
declare i32 @utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare i32 @utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare i32 @i18n_current()
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)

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

; ============================================================================
; Constants
; ============================================================================

@s_hex = private unnamed_addr constant [16 x i8] c"0123456789abcdef", align 1
@s_req_p1 = private unnamed_addr constant [10 x i8] c"{\22text\22:[\00", align 1
@s_req_p2 = private unnamed_addr constant [17 x i8] c"],\22target_lang\22:\00", align 1
@s_rbrace = private unnamed_addr constant [2 x i8] c"}\00", align 1

@s_k_translations = private unnamed_addr constant [13 x i8] c"translations\00", align 1
@s_k_text = private unnamed_addr constant [5 x i8] c"text\00", align 1
@s_k_detected = private unnamed_addr constant [25 x i8] c"detected_source_language\00", align 1
@s_k_lang = private unnamed_addr constant [5 x i8] c"lang\00", align 1
@s_k_name = private unnamed_addr constant [5 x i8] c"name\00", align 1
@s_k_usable = private unnamed_addr constant [17 x i8] c"usable_as_target\00", align 1
@s_k_message = private unnamed_addr constant [8 x i8] c"message\00", align 1

@s_k_use_free = private unnamed_addr constant [13 x i8] c"use_free_api\00", align 1
@s_k_suggested = private unnamed_addr constant [20 x i8] c"suggested_languages\00", align 1
@s_k_targets = private unnamed_addr constant [17 x i8] c"target_languages\00", align 1
@s_k_iface = private unnamed_addr constant [19 x i8] c"interface_language\00", align 1
@s_k_code = private unnamed_addr constant [5 x i8] c"code\00", align 1
@s_k_auto_target = private unnamed_addr constant [12 x i8] c"auto_target\00", align 1
@s_k_target_code = private unnamed_addr constant [21 x i8] c"target_language_code\00", align 1
@s_k_pref_code = private unnamed_addr constant [24 x i8] c"preferred_language_code\00", align 1
@s_k_sec_code = private unnamed_addr constant [24 x i8] c"secondary_language_code\00", align 1

@s_v_auto = private unnamed_addr constant [5 x i8] c"auto\00", align 1
@s_v_en = private unnamed_addr constant [3 x i8] c"en\00", align 1
@s_v_ko = private unnamed_addr constant [3 x i8] c"ko\00", align 1
@s_def_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@s_def_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1

; Pretty JSON fragments for settings.json
@s_set_h1 = private unnamed_addr constant [21 x i8] c"{\0A  \22use_free_api\22: \00", align 1
@s_true = private unnamed_addr constant [5 x i8] c"true\00", align 1
@s_false = private unnamed_addr constant [6 x i8] c"false\00", align 1
@s_null = private unnamed_addr constant [5 x i8] c"null\00", align 1
@s_set_h2 = private unnamed_addr constant [29 x i8] c",\0A  \22suggested_languages\22: [\00", align 1
@s_set_h3 = private unnamed_addr constant [26 x i8] c",\0A  \22target_languages\22: [\00", align 1
@s_set_h4 = private unnamed_addr constant [27 x i8] c",\0A  \22interface_language\22: \00", align 1
@s_set_end = private unnamed_addr constant [3 x i8] c"\0A}\00", align 1
@s_nl4 = private unnamed_addr constant [6 x i8] c"\0A    \00", align 1
@s_nl2_rb = private unnamed_addr constant [5 x i8] c"\0A  ]\00", align 1
@s_comma = private unnamed_addr constant [2 x i8] c",\00", align 1
@s_rbracket = private unnamed_addr constant [2 x i8] c"]\00", align 1
@s_lang_p1 = private unnamed_addr constant [22 x i8] c"\0A    {\0A      \22code\22: \00", align 1
@s_lang_p2 = private unnamed_addr constant [17 x i8] c",\0A      \22name\22: \00", align 1
@s_lang_p3 = private unnamed_addr constant [7 x i8] c"\0A    }\00", align 1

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

; ============================================================================
; JSON Serializer
; ============================================================================

define dso_local i32 @json_append_escaped_string(ptr %buf, ptr %utf8, i32 %len) minsize optsize {
entry:
  %u = alloca [6 x i8], align 1
  %ok0 = call i32 @buf_push_u8(ptr %buf, i8 34)
  %c0 = icmp eq i32 %ok0, 0
  br i1 %c0, label %fail, label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %done = icmp sge i32 %i, %len
  br i1 %done, label %close_q, label %read
read:
  %idx = sext i32 %i to i64
  %p = getelementptr i8, ptr %utf8, i64 %idx
  %b = load i8, ptr %p, align 1
  switch i8 %b, label %check_ctrl [
    i8 34, label %esc_q
    i8 92, label %esc_bs
    i8 8,  label %esc_b
    i8 12, label %esc_f
    i8 10, label %esc_n
    i8 13, label %esc_r
    i8 9,  label %esc_t
  ]
esc_q:  br label %emit_esc
esc_bs: br label %emit_esc
esc_b:  br label %emit_esc
esc_f:  br label %emit_esc
esc_n:  br label %emit_esc
esc_r:  br label %emit_esc
esc_t:  br label %emit_esc
emit_esc:
  %ch = phi i8 [ 34, %esc_q ], [ 92, %esc_bs ], [ 98, %esc_b ], [ 102, %esc_f ], [ 110, %esc_n ], [ 114, %esc_r ], [ 116, %esc_t ]
  %a1 = call i32 @buf_push_u8(ptr %buf, i8 92)
  %a2 = call i32 @buf_push_u8(ptr %buf, i8 %ch)
  %aok = and i32 %a1, %a2
  %af = icmp eq i32 %aok, 0
  br i1 %af, label %fail, label %next
check_ctrl:
  %is_ctrl = icmp ult i8 %b, 32
  br i1 %is_ctrl, label %emit_u00, label %emit_raw
emit_u00:
  store i8 92, ptr %u, align 1
  %u1 = getelementptr i8, ptr %u, i64 1
  store i8 117, ptr %u1, align 1
  %u2 = getelementptr i8, ptr %u, i64 2
  store i8 48, ptr %u2, align 1
  %u3 = getelementptr i8, ptr %u, i64 3
  store i8 48, ptr %u3, align 1
  %hi = lshr i8 %b, 4
  %lo = and i8 %b, 15
  %hi64 = zext i8 %hi to i64
  %lo64 = zext i8 %lo to i64
  %hp = getelementptr i8, ptr @s_hex, i64 %hi64
  %lp = getelementptr i8, ptr @s_hex, i64 %lo64
  %hc = load i8, ptr %hp, align 1
  %lc = load i8, ptr %lp, align 1
  %u4 = getelementptr i8, ptr %u, i64 4
  %u5 = getelementptr i8, ptr %u, i64 5
  store i8 %hc, ptr %u4, align 1
  store i8 %lc, ptr %u5, align 1
  %ok_u = call i32 @buf_push_bytes(ptr %buf, ptr %u, i32 6)
  %uf = icmp eq i32 %ok_u, 0
  br i1 %uf, label %fail, label %next
emit_raw:
  %ok_r = call i32 @buf_push_u8(ptr %buf, i8 %b)
  %rf = icmp eq i32 %ok_r, 0
  br i1 %rf, label %fail, label %next
next:
  %i1 = add i32 %i, 1
  br label %loop
close_q:
  %ok_e = call i32 @buf_push_u8(ptr %buf, i8 34)
  ret i32 %ok_e
fail:
  ret i32 0
}

define dso_local i32 @json_build_translate_request(ptr %buf, ptr %text_utf8, i32 %text_len, ptr %target_code) minsize optsize {
entry:
  %tlen = call i32 @str_len(ptr %target_code)
  %a = call i32 @buf_push_cstr(ptr %buf, ptr @s_req_p1)
  %b = call i32 @json_append_escaped_string(ptr %buf, ptr %text_utf8, i32 %text_len)
  %c = call i32 @buf_push_cstr(ptr %buf, ptr @s_req_p2)
  %d = call i32 @json_append_escaped_string(ptr %buf, ptr %target_code, i32 %tlen)
  %e = call i32 @buf_push_cstr(ptr %buf, ptr @s_rbrace)
  %ab = and i32 %a, %b
  %cd = and i32 %c, %d
  %abcd = and i32 %ab, %cd
  %all = and i32 %abcd, %e
  ret i32 %all
}

; ============================================================================
; JSON Streaming Cursor & Parser
; ============================================================================

define internal void @jc_init(ptr %jc, ptr %data, i32 %len) minsize optsize {
  %p0 = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 0
  %p1 = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 1
  %p2 = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 2
  store ptr %data, ptr %p0, align 8
  store i32 %len, ptr %p1, align 4
  store i32 0, ptr %p2, align 4
  ret void
}

define internal i32 @jc_peek(ptr %jc) minsize optsize {
entry:
  %p_pos = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 2
  %p_len = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 1
  %pos = load i32, ptr %p_pos, align 4
  %len = load i32, ptr %p_len, align 4
  %eof = icmp sge i32 %pos, %len
  br i1 %eof, label %ret_eof, label %read
read:
  %p_data = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 0
  %data = load ptr, ptr %p_data, align 8
  %idx = sext i32 %pos to i64
  %bp = getelementptr i8, ptr %data, i64 %idx
  %b = load i8, ptr %bp, align 1
  %v = zext i8 %b to i32
  ret i32 %v
ret_eof:
  ret i32 -1
}

define internal void @jc_adv(ptr %jc) minsize optsize {
  %p_pos = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 2
  %pos = load i32, ptr %p_pos, align 4
  %next = add i32 %pos, 1
  store i32 %next, ptr %p_pos, align 4
  ret void
}

define internal void @jc_skip_ws(ptr %jc) minsize optsize {
entry:
  br label %loop
loop:
  %c = call i32 @jc_peek(ptr %jc)
  %w1 = icmp eq i32 %c, 32
  %w2 = icmp eq i32 %c, 9
  %w3 = icmp eq i32 %c, 10
  %w4 = icmp eq i32 %c, 13
  %wa = or i1 %w1, %w2
  %wb = or i1 %w3, %w4
  %ws = or i1 %wa, %wb
  br i1 %ws, label %step, label %done
step:
  call void @jc_adv(ptr %jc)
  br label %loop
done:
  ret void
}

define internal i32 @hex_digit(i32 %c) minsize optsize {
entry:
  %d0 = icmp sge i32 %c, 48
  %d9 = icmp sle i32 %c, 57
  %is_d = and i1 %d0, %d9
  br i1 %is_d, label %ret_d, label %chk_lo
ret_d:
  %rd = sub i32 %c, 48
  ret i32 %rd
chk_lo:
  %la = icmp sge i32 %c, 97
  %lf = icmp sle i32 %c, 102
  %is_l = and i1 %la, %lf
  br i1 %is_l, label %ret_l, label %chk_hi
ret_l:
  %rl = sub i32 %c, 87
  ret i32 %rl
chk_hi:
  %ua = icmp sge i32 %c, 65
  %uf = icmp sle i32 %c, 70
  %is_u = and i1 %ua, %uf
  br i1 %is_u, label %ret_u, label %bad
ret_u:
  %ru = sub i32 %c, 55
  ret i32 %ru
bad:
  ret i32 -1
}

define internal i32 @jc_parse_hex4(ptr %jc, ptr %out) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %ok_d ]
  %acc = phi i32 [ 0, %entry ], [ %acc1, %ok_d ]
  %done = icmp eq i32 %i, 4
  br i1 %done, label %finish, label %step
step:
  %c = call i32 @jc_peek(ptr %jc)
  %d = call i32 @hex_digit(i32 %c)
  %bad = icmp slt i32 %d, 0
  br i1 %bad, label %fail, label %ok_d
ok_d:
  call void @jc_adv(ptr %jc)
  %sh = shl i32 %acc, 4
  %acc1 = or i32 %sh, %d
  %i1 = add i32 %i, 1
  br label %loop
finish:
  store i32 %acc, ptr %out, align 4
  ret i32 1
fail:
  ret i32 0
}

define internal i32 @buf_push_utf8_cp(ptr %buf, i32 %cp) minsize optsize {
entry:
  %b1 = icmp ule i32 %cp, 127
  br i1 %b1, label %one, label %chk2
one:
  %c1 = trunc i32 %cp to i8
  %r1 = call i32 @buf_push_u8(ptr %buf, i8 %c1)
  ret i32 %r1
chk2:
  %b2 = icmp ule i32 %cp, 2047
  br i1 %b2, label %two, label %chk3
two:
  %t0 = lshr i32 %cp, 6
  %t0o = or i32 %t0, 192
  %t1 = and i32 %cp, 63
  %t1o = or i32 %t1, 128
  %a0 = trunc i32 %t0o to i8
  %a1 = trunc i32 %t1o to i8
  %r2a = call i32 @buf_push_u8(ptr %buf, i8 %a0)
  %r2b = call i32 @buf_push_u8(ptr %buf, i8 %a1)
  %r2 = and i32 %r2a, %r2b
  ret i32 %r2
chk3:
  %b3 = icmp ule i32 %cp, 65535
  br i1 %b3, label %three, label %four
three:
  %s0 = lshr i32 %cp, 12
  %s0o = or i32 %s0, 224
  %s1 = lshr i32 %cp, 6
  %s1m = and i32 %s1, 63
  %s1o = or i32 %s1m, 128
  %s2 = and i32 %cp, 63
  %s2o = or i32 %s2, 128
  %x0 = trunc i32 %s0o to i8
  %x1 = trunc i32 %s1o to i8
  %x2 = trunc i32 %s2o to i8
  %r3a = call i32 @buf_push_u8(ptr %buf, i8 %x0)
  %r3b = call i32 @buf_push_u8(ptr %buf, i8 %x1)
  %r3c = call i32 @buf_push_u8(ptr %buf, i8 %x2)
  %r3ab = and i32 %r3a, %r3b
  %r3 = and i32 %r3ab, %r3c
  ret i32 %r3
four:
  %q0 = lshr i32 %cp, 18
  %q0m = and i32 %q0, 7
  %q0o = or i32 %q0m, 240
  %q1 = lshr i32 %cp, 12
  %q1m = and i32 %q1, 63
  %q1o = or i32 %q1m, 128
  %q2 = lshr i32 %cp, 6
  %q2m = and i32 %q2, 63
  %q2o = or i32 %q2m, 128
  %q3 = and i32 %cp, 63
  %q3o = or i32 %q3, 128
  %y0 = trunc i32 %q0o to i8
  %y1 = trunc i32 %q1o to i8
  %y2 = trunc i32 %q2o to i8
  %y3 = trunc i32 %q3o to i8
  %r4a = call i32 @buf_push_u8(ptr %buf, i8 %y0)
  %r4b = call i32 @buf_push_u8(ptr %buf, i8 %y1)
  %r4c = call i32 @buf_push_u8(ptr %buf, i8 %y2)
  %r4d = call i32 @buf_push_u8(ptr %buf, i8 %y3)
  %r4ab = and i32 %r4a, %r4b
  %r4cd = and i32 %r4c, %r4d
  %r4 = and i32 %r4ab, %r4cd
  ret i32 %r4
}

define internal i32 @jc_parse_string(ptr %jc, ptr %out_buf) minsize optsize {
entry:
  %u1 = alloca i32, align 4
  %u2 = alloca i32, align 4
  call void @jc_skip_ws(ptr %jc)
  %q = call i32 @jc_peek(ptr %jc)
  %is_q = icmp eq i32 %q, 34
  br i1 %is_q, label %start, label %fail
start:
  call void @jc_adv(ptr %jc)
  br label %loop
loop:
  %c = call i32 @jc_peek(ptr %jc)
  %eof = icmp slt i32 %c, 0
  br i1 %eof, label %fail, label %chk_end
chk_end:
  %is_end = icmp eq i32 %c, 34
  br i1 %is_end, label %finish, label %chk_bs
chk_bs:
  call void @jc_adv(ptr %jc)
  %is_bs = icmp eq i32 %c, 92
  br i1 %is_bs, label %escape, label %emit_ch
escape:
  %e = call i32 @jc_peek(ptr %jc)
  %e_eof = icmp slt i32 %e, 0
  br i1 %e_eof, label %fail, label %esc_disp
esc_disp:
  call void @jc_adv(ptr %jc)
  switch i32 %e, label %fail [
    i32 34,  label %e_q
    i32 92,  label %e_bs
    i32 47,  label %e_sl
    i32 98,  label %e_b
    i32 102, label %e_f
    i32 110, label %e_n
    i32 114, label %e_r
    i32 116, label %e_t
    i32 117, label %e_u
  ]
e_q:  br label %e_simple
e_bs: br label %e_simple
e_sl: br label %e_simple
e_b:  br label %e_simple
e_f:  br label %e_simple
e_n:  br label %e_simple
e_r:  br label %e_simple
e_t:  br label %e_simple
e_simple:
  %eb = phi i8 [ 34, %e_q ], [ 92, %e_bs ], [ 47, %e_sl ], [ 8, %e_b ], [ 12, %e_f ], [ 10, %e_n ], [ 13, %e_r ], [ 9, %e_t ]
  %has_b0 = icmp ne ptr %out_buf, null
  br i1 %has_b0, label %push_eb, label %loop
push_eb:
  %ok_eb = call i32 @buf_push_u8(ptr %out_buf, i8 %eb)
  %eb_f = icmp eq i32 %ok_eb, 0
  br i1 %eb_f, label %fail, label %loop
e_u:
  %ok_h1 = call i32 @jc_parse_hex4(ptr %jc, ptr %u1)
  %h1f = icmp eq i32 %ok_h1, 0
  br i1 %h1f, label %fail, label %chk_surr
chk_surr:
  %cp1 = load i32, ptr %u1, align 4
  %hi_ge = icmp uge i32 %cp1, 55296
  %hi_le = icmp ule i32 %cp1, 56319
  %is_hi = and i1 %hi_ge, %hi_le
  br i1 %is_hi, label %try_lo, label %emit_cp
try_lo:
  %p_pos = getelementptr %struct.JsonCursor, ptr %jc, i32 0, i32 2
  %saved_pos = load i32, ptr %p_pos, align 4
  %n1 = call i32 @jc_peek(ptr %jc)
  %is_bs2 = icmp eq i32 %n1, 92
  br i1 %is_bs2, label %try_lo_u, label %emit_cp
try_lo_u:
  call void @jc_adv(ptr %jc)
  %n2 = call i32 @jc_peek(ptr %jc)
  %is_u2 = icmp eq i32 %n2, 117
  br i1 %is_u2, label %try_lo_hex, label %restore_pos
try_lo_hex:
  call void @jc_adv(ptr %jc)
  %ok_h2 = call i32 @jc_parse_hex4(ptr %jc, ptr %u2)
  %h2_ok = icmp ne i32 %ok_h2, 0
  br i1 %h2_ok, label %chk_lo_range, label %restore_pos
chk_lo_range:
  %cp2 = load i32, ptr %u2, align 4
  %lo_ge = icmp uge i32 %cp2, 56320
  %lo_le = icmp ule i32 %cp2, 57343
  %is_lo = and i1 %lo_ge, %lo_le
  br i1 %is_lo, label %combine_surr, label %restore_pos
combine_surr:
  %hi_sub = sub i32 %cp1, 55296
  %hi_sh = shl i32 %hi_sub, 10
  %lo_sub = sub i32 %cp2, 56320
  %comb0 = add i32 %hi_sh, %lo_sub
  %comb = add i32 %comb0, 65536
  br label %emit_cp
restore_pos:
  store i32 %saved_pos, ptr %p_pos, align 4
  br label %emit_cp
emit_cp:
  %cp_fin = phi i32 [ %cp1, %chk_surr ], [ %cp1, %try_lo ], [ %cp1, %restore_pos ], [ %comb, %combine_surr ]
  %has_bu = icmp ne ptr %out_buf, null
  br i1 %has_bu, label %push_cp, label %loop
push_cp:
  %ok_cp = call i32 @buf_push_utf8_cp(ptr %out_buf, i32 %cp_fin)
  %cpf = icmp eq i32 %ok_cp, 0
  br i1 %cpf, label %fail, label %loop
emit_ch:
  %has_b = icmp ne ptr %out_buf, null
  br i1 %has_b, label %push_raw, label %loop
push_raw:
  %cb = trunc i32 %c to i8
  %ok_raw = call i32 @buf_push_u8(ptr %out_buf, i8 %cb)
  %rf = icmp eq i32 %ok_raw, 0
  br i1 %rf, label %fail, label %loop
finish:
  call void @jc_adv(ptr %jc)
  ret i32 1
fail:
  ret i32 0
}

define internal i32 @jc_parse_string_cstr(ptr %jc, ptr %dst, i32 %cap) minsize optsize {
entry:
  %b = alloca %struct.ByteBuf, align 8
  call void @buf_init(ptr %b)
  %ok = call i32 @jc_parse_string(ptr %jc, ptr %b)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %copy, label %fail
copy:
  %p_data = getelementptr %struct.ByteBuf, ptr %b, i32 0, i32 0
  %data = load ptr, ptr %p_data, align 8
  %n = call i32 @str_copy(ptr %dst, i32 %cap, ptr %data)
  call void @buf_free(ptr %b)
  ret i32 1
fail:
  call void @buf_free(ptr %b)
  ret i32 0
}

define internal i32 @jc_match_lit(ptr %jc, ptr %lit) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %next ]
  %lp = getelementptr i8, ptr %lit, i64 %i
  %lc = load i8, ptr %lp, align 1
  %end = icmp eq i8 %lc, 0
  br i1 %end, label %ok, label %chk
chk:
  %c = call i32 @jc_peek(ptr %jc)
  %lc32 = zext i8 %lc to i32
  %same = icmp eq i32 %c, %lc32
  br i1 %same, label %next, label %fail
next:
  call void @jc_adv(ptr %jc)
  %i1 = add nuw i64 %i, 1
  br label %loop
ok:
  ret i32 1
fail:
  ret i32 0
}

define internal i32 @jc_parse_bool(ptr %jc, ptr %out) minsize optsize {
entry:
  call void @jc_skip_ws(ptr %jc)
  %c = call i32 @jc_peek(ptr %jc)
  %is_t = icmp eq i32 %c, 116
  br i1 %is_t, label %try_t, label %chk_f
try_t:
  %ok_t = call i32 @jc_match_lit(ptr %jc, ptr @s_true)
  %tok = icmp ne i32 %ok_t, 0
  br i1 %tok, label %ret_t, label %fail
ret_t:
  store i32 1, ptr %out, align 4
  ret i32 1
chk_f:
  %is_f = icmp eq i32 %c, 102
  br i1 %is_f, label %try_f, label %fail
try_f:
  %ok_f = call i32 @jc_match_lit(ptr %jc, ptr @s_false)
  %fok = icmp ne i32 %ok_f, 0
  br i1 %fok, label %ret_f, label %fail
ret_f:
  store i32 0, ptr %out, align 4
  ret i32 1
fail:
  ret i32 0
}

define internal i32 @jc_skip_value(ptr %jc, i32 %depth) minsize optsize {
entry:
  %too_deep = icmp sgt i32 %depth, 32
  br i1 %too_deep, label %fail, label %skip
skip:
  call void @jc_skip_ws(ptr %jc)
  %c = call i32 @jc_peek(ptr %jc)
  switch i32 %c, label %skip_num [
    i32 -1,  label %fail
    i32 34,  label %skip_str
    i32 123, label %skip_obj
    i32 91,  label %skip_arr
    i32 116, label %skip_t
    i32 102, label %skip_f
    i32 110, label %skip_n
  ]
skip_str:
  %rs = call i32 @jc_parse_string(ptr %jc, ptr null)
  ret i32 %rs
skip_t:
  %rt = call i32 @jc_match_lit(ptr %jc, ptr @s_true)
  ret i32 %rt
skip_f:
  %rf = call i32 @jc_match_lit(ptr %jc, ptr @s_false)
  ret i32 %rf
skip_n:
  %rn = call i32 @jc_match_lit(ptr %jc, ptr @s_null)
  ret i32 %rn
skip_obj:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %o0 = call i32 @jc_peek(ptr %jc)
  %o_empty = icmp eq i32 %o0, 125
  br i1 %o_empty, label %obj_end, label %obj_loop
obj_loop:
  %ok_k = call i32 @jc_parse_string(ptr %jc, ptr null)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %obj_colon
obj_colon:
  call void @jc_skip_ws(ptr %jc)
  %col = call i32 @jc_peek(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %obj_val, label %fail
obj_val:
  call void @jc_adv(ptr %jc)
  %d1 = add i32 %depth, 1
  %ok_v = call i32 @jc_skip_value(ptr %jc, i32 %d1)
  %vf = icmp eq i32 %ok_v, 0
  br i1 %vf, label %fail, label %obj_next
obj_next:
  call void @jc_skip_ws(ptr %jc)
  %sep = call i32 @jc_peek(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %obj_comma, label %obj_close
obj_comma:
  call void @jc_adv(ptr %jc)
  br label %obj_loop
obj_close:
  %is_rb = icmp eq i32 %sep, 125
  br i1 %is_rb, label %obj_end, label %fail
obj_end:
  call void @jc_adv(ptr %jc)
  ret i32 1
skip_arr:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %a0 = call i32 @jc_peek(ptr %jc)
  %a_empty = icmp eq i32 %a0, 93
  br i1 %a_empty, label %arr_end, label %arr_loop
arr_loop:
  %d2 = add i32 %depth, 1
  %ok_e = call i32 @jc_skip_value(ptr %jc, i32 %d2)
  %ef = icmp eq i32 %ok_e, 0
  br i1 %ef, label %fail, label %arr_next
arr_next:
  call void @jc_skip_ws(ptr %jc)
  %asep = call i32 @jc_peek(ptr %jc)
  %ais_c = icmp eq i32 %asep, 44
  br i1 %ais_c, label %arr_comma, label %arr_close
arr_comma:
  call void @jc_adv(ptr %jc)
  br label %arr_loop
arr_close:
  %ais_rb = icmp eq i32 %asep, 93
  br i1 %ais_rb, label %arr_end, label %fail
arr_end:
  call void @jc_adv(ptr %jc)
  ret i32 1
skip_num:
  %is_minus = icmp eq i32 %c, 45
  %ge0 = icmp sge i32 %c, 48
  %le9 = icmp sle i32 %c, 57
  %is_dig = and i1 %ge0, %le9
  %valid_start = or i1 %is_minus, %is_dig
  br i1 %valid_start, label %num_loop, label %fail
num_loop:
  call void @jc_adv(ptr %jc)
  %nc = call i32 @jc_peek(ptr %jc)
  %nge = icmp sge i32 %nc, 48
  %nle = icmp sle i32 %nc, 57
  %n1 = and i1 %nge, %nle
  %n2 = icmp eq i32 %nc, 46
  %n3 = icmp eq i32 %nc, 101
  %n4 = icmp eq i32 %nc, 69
  %n5 = icmp eq i32 %nc, 43
  %n6 = icmp eq i32 %nc, 45
  %na = or i1 %n1, %n2
  %nb = or i1 %n3, %n4
  %nc2 = or i1 %n5, %n6
  %nab = or i1 %na, %nb
  %more = or i1 %nab, %nc2
  br i1 %more, label %num_loop, label %num_done
num_done:
  ret i32 1
fail:
  ret i32 0
}

; ============================================================================
; DeepL Response Parsers
; ============================================================================

define dso_local i32 @json_parse_translate_response(ptr %json, i32 %len, ptr %out_text_buf, ptr %out_det, i32 %det_cap) minsize optsize {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %has_det_out = icmp sgt i32 %det_cap, 0
  br i1 %has_det_out, label %clr_det, label %init_jc
clr_det:
  store i8 0, ptr %out_det, align 1
  br label %init_jc
init_jc:
  call void @jc_init(ptr %jc, ptr %json, i32 %len)
  call void @jc_skip_ws(ptr %jc)
  %c0 = call i32 @jc_peek(ptr %jc)
  %is_lb = icmp eq i32 %c0, 123
  br i1 %is_lb, label %obj_start, label %fail
obj_start:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %c1 = call i32 @jc_peek(ptr %jc)
  %empty = icmp eq i32 %c1, 125
  br i1 %empty, label %fail, label %top_loop
top_loop:
  %ok_k = call i32 @jc_parse_string_cstr(ptr %jc, ptr %key, i32 64)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %top_colon
top_colon:
  call void @jc_skip_ws(ptr %jc)
  %col = call i32 @jc_peek(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %top_val, label %fail
top_val:
  call void @jc_adv(ptr %jc)
  %is_tr = call i32 @str_eq(ptr %key, ptr @s_k_translations)
  %tr_match = icmp ne i32 %is_tr, 0
  br i1 %tr_match, label %parse_tr_arr, label %skip_top_val
skip_top_val:
  %ok_sv = call i32 @jc_skip_value(ptr %jc, i32 0)
  %svf = icmp eq i32 %ok_sv, 0
  br i1 %svf, label %fail, label %top_next
top_next:
  call void @jc_skip_ws(ptr %jc)
  %sep = call i32 @jc_peek(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %top_comma, label %fail
top_comma:
  call void @jc_adv(ptr %jc)
  br label %top_loop

parse_tr_arr:
  call void @jc_skip_ws(ptr %jc)
  %ac = call i32 @jc_peek(ptr %jc)
  %is_arr = icmp eq i32 %ac, 91
  br i1 %is_arr, label %arr_first, label %fail
arr_first:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %oc = call i32 @jc_peek(ptr %jc)
  %is_obj = icmp eq i32 %oc, 123
  br i1 %is_obj, label %item_start, label %fail
item_start:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %ic0 = call i32 @jc_peek(ptr %jc)
  %iemp = icmp eq i32 %ic0, 125
  br i1 %iemp, label %fail, label %item_loop
item_loop:
  %got_text = phi i32 [ 0, %item_start ], [ %got_text_n, %item_comma ]
  %ok_ik = call i32 @jc_parse_string_cstr(ptr %jc, ptr %key, i32 64)
  %ikf = icmp eq i32 %ok_ik, 0
  br i1 %ikf, label %fail, label %item_colon
item_colon:
  call void @jc_skip_ws(ptr %jc)
  %icol = call i32 @jc_peek(ptr %jc)
  %iis_col = icmp eq i32 %icol, 58
  br i1 %iis_col, label %item_val, label %fail
item_val:
  call void @jc_adv(ptr %jc)
  %is_t = call i32 @str_eq(ptr %key, ptr @s_k_text)
  %t_m = icmp ne i32 %is_t, 0
  br i1 %t_m, label %val_text, label %chk_det
val_text:
  %ok_t = call i32 @jc_parse_string(ptr %jc, ptr %out_text_buf)
  %tf = icmp eq i32 %ok_t, 0
  br i1 %tf, label %fail, label %item_after_text
item_after_text:
  br label %item_next
chk_det:
  %is_d = call i32 @str_eq(ptr %key, ptr @s_k_detected)
  %d_m = icmp ne i32 %is_d, 0
  br i1 %d_m, label %val_det, label %val_skip
val_det:
  call void @jc_skip_ws(ptr %jc)
  %dc = call i32 @jc_peek(ptr %jc)
  %is_null = icmp eq i32 %dc, 110
  br i1 %is_null, label %val_skip, label %val_det_str
val_det_str:
  %ok_d = call i32 @jc_parse_string_cstr(ptr %jc, ptr %out_det, i32 %det_cap)
  %df = icmp eq i32 %ok_d, 0
  br i1 %df, label %fail, label %item_next
val_skip:
  %ok_sk = call i32 @jc_skip_value(ptr %jc, i32 0)
  %skf = icmp eq i32 %ok_sk, 0
  br i1 %skf, label %fail, label %item_next
item_next:
  %got_text_n = phi i32 [ 1, %item_after_text ], [ %got_text, %val_det_str ], [ %got_text, %val_skip ]
  call void @jc_skip_ws(ptr %jc)
  %isep = call i32 @jc_peek(ptr %jc)
  %iis_c = icmp eq i32 %isep, 44
  br i1 %iis_c, label %item_comma, label %item_close
item_comma:
  call void @jc_adv(ptr %jc)
  br label %item_loop
item_close:
  %iis_rb = icmp eq i32 %isep, 125
  br i1 %iis_rb, label %ret_res, label %fail
ret_res:
  ret i32 %got_text_n
fail:
  ret i32 0
}

define dso_local i32 @json_parse_languages_response(ptr %json, i32 %len, ptr %out_langs, i32 %max_langs) minsize optsize {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %code = alloca [16 x i8], align 1
  %name = alloca [64 x i8], align 1
  %usable = alloca i32, align 4
  call void @jc_init(ptr %jc, ptr %json, i32 %len)
  call void @jc_skip_ws(ptr %jc)
  %c0 = call i32 @jc_peek(ptr %jc)
  %is_arr = icmp eq i32 %c0, 91
  br i1 %is_arr, label %arr_start, label %fail
arr_start:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %c1 = call i32 @jc_peek(ptr %jc)
  %empty = icmp eq i32 %c1, 93
  br i1 %empty, label %ret_zero, label %elem_loop
ret_zero:
  ret i32 0
elem_loop:
  %count = phi i32 [ 0, %arr_start ], [ %count_n, %elem_comma ]
  call void @jc_skip_ws(ptr %jc)
  %ec = call i32 @jc_peek(ptr %jc)
  %is_obj = icmp eq i32 %ec, 123
  br i1 %is_obj, label %obj_init, label %fail
obj_init:
  call void @jc_adv(ptr %jc)
  store i8 0, ptr %code, align 1
  store i8 0, ptr %name, align 1
  store i32 0, ptr %usable, align 4
  call void @jc_skip_ws(ptr %jc)
  %oc0 = call i32 @jc_peek(ptr %jc)
  %oemp = icmp eq i32 %oc0, 125
  br i1 %oemp, label %obj_done, label %field_loop
field_loop:
  %ok_k = call i32 @jc_parse_string_cstr(ptr %jc, ptr %key, i32 64)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %f_colon
f_colon:
  call void @jc_skip_ws(ptr %jc)
  %col = call i32 @jc_peek(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %f_val, label %fail
f_val:
  call void @jc_adv(ptr %jc)
  %is_l = call i32 @str_eq(ptr %key, ptr @s_k_lang)
  %m_l = icmp ne i32 %is_l, 0
  br i1 %m_l, label %v_lang, label %chk_n
v_lang:
  %ok_l = call i32 @jc_parse_string_cstr(ptr %jc, ptr %code, i32 16)
  %lf = icmp eq i32 %ok_l, 0
  br i1 %lf, label %fail, label %f_next
chk_n:
  %is_n = call i32 @str_eq(ptr %key, ptr @s_k_name)
  %m_n = icmp ne i32 %is_n, 0
  br i1 %m_n, label %v_name, label %chk_u
v_name:
  %ok_n = call i32 @jc_parse_string_cstr(ptr %jc, ptr %name, i32 64)
  %nf = icmp eq i32 %ok_n, 0
  br i1 %nf, label %fail, label %f_next
chk_u:
  %is_u = call i32 @str_eq(ptr %key, ptr @s_k_usable)
  %m_u = icmp ne i32 %is_u, 0
  br i1 %m_u, label %v_usable, label %v_skip
v_usable:
  %ok_u = call i32 @jc_parse_bool(ptr %jc, ptr %usable)
  %uf = icmp eq i32 %ok_u, 0
  br i1 %uf, label %fail, label %f_next
v_skip:
  %ok_s = call i32 @jc_skip_value(ptr %jc, i32 0)
  %sf = icmp eq i32 %ok_s, 0
  br i1 %sf, label %fail, label %f_next
f_next:
  call void @jc_skip_ws(ptr %jc)
  %fsep = call i32 @jc_peek(ptr %jc)
  %fis_c = icmp eq i32 %fsep, 44
  br i1 %fis_c, label %f_comma, label %f_close
f_comma:
  call void @jc_adv(ptr %jc)
  br label %field_loop
f_close:
  %fis_rb = icmp eq i32 %fsep, 125
  br i1 %fis_rb, label %obj_done, label %fail
obj_done:
  call void @jc_adv(ptr %jc)
  %uval = load i32, ptr %usable, align 4
  %u_ok = icmp ne i32 %uval, 0
  %room = icmp slt i32 %count, %max_langs
  %keep = and i1 %u_ok, %room
  br i1 %keep, label %try_store, label %elem_after
try_store:
  call void @str_trim_inplace(ptr %code)
  call void @str_trim_inplace(ptr %name)
  %clen = call i32 @str_len(ptr %code)
  %nlen = call i32 @str_len(ptr %name)
  %c_pos = icmp sgt i32 %clen, 0
  %n_pos = icmp sgt i32 %nlen, 0
  %non_empty = and i1 %c_pos, %n_pos
  br i1 %non_empty, label %do_store, label %elem_after
do_store:
  %cidx = sext i32 %count to i64
  %slot = getelementptr %struct.LangEntry, ptr %out_langs, i64 %cidx
  %z = call ptr @memset(ptr %slot, i32 0, i64 208)
  %sc = getelementptr %struct.LangEntry, ptr %slot, i32 0, i32 0
  %sn = getelementptr %struct.LangEntry, ptr %slot, i32 0, i32 1
  %r1 = call i32 @str_copy(ptr %sc, i32 16, ptr %code)
  %r2 = call i32 @str_copy(ptr %sn, i32 64, ptr %name)
  %count_inc = add i32 %count, 1
  br label %elem_after
elem_after:
  %count_n = phi i32 [ %count, %obj_done ], [ %count, %try_store ], [ %count_inc, %do_store ]
  call void @jc_skip_ws(ptr %jc)
  %esep = call i32 @jc_peek(ptr %jc)
  %eis_c = icmp eq i32 %esep, 44
  br i1 %eis_c, label %elem_comma, label %elem_close
elem_comma:
  call void @jc_adv(ptr %jc)
  br label %elem_loop
elem_close:
  %eis_rb = icmp eq i32 %esep, 93
  br i1 %eis_rb, label %done, label %fail
done:
  ret i32 %count_n
fail:
  ret i32 -1
}

define dso_local i32 @json_parse_error_message(ptr %json, i32 %len, ptr %out_u8, i32 %out_cap) minsize optsize {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %b = alloca %struct.ByteBuf, align 8
  %ok_cap = icmp sgt i32 %out_cap, 0
  br i1 %ok_cap, label %zero0, label %ret0
zero0:
  store i8 0, ptr %out_u8, align 1
  call void @buf_init(ptr %b)
  call void @jc_init(ptr %jc, ptr %json, i32 %len)
  call void @jc_skip_ws(ptr %jc)
  %c0 = call i32 @jc_peek(ptr %jc)
  %is_obj = icmp eq i32 %c0, 123
  br i1 %is_obj, label %start, label %cleanup0
start:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %c1 = call i32 @jc_peek(ptr %jc)
  %emp = icmp eq i32 %c1, 125
  br i1 %emp, label %cleanup0, label %loop
loop:
  %ok_k = call i32 @jc_parse_string_cstr(ptr %jc, ptr %key, i32 64)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %cleanup0, label %colon
colon:
  call void @jc_skip_ws(ptr %jc)
  %col = call i32 @jc_peek(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %val, label %cleanup0
val:
  call void @jc_adv(ptr %jc)
  %is_m = call i32 @str_eq(ptr %key, ptr @s_k_message)
  %m = icmp ne i32 %is_m, 0
  br i1 %m, label %parse_m, label %skip_v
parse_m:
  %ok_m = call i32 @jc_parse_string(ptr %jc, ptr %b)
  %mf = icmp eq i32 %ok_m, 0
  br i1 %mf, label %cleanup0, label %truncate
skip_v:
  %ok_s = call i32 @jc_skip_value(ptr %jc, i32 0)
  %sf = icmp eq i32 %ok_s, 0
  br i1 %sf, label %cleanup0, label %next
next:
  call void @jc_skip_ws(ptr %jc)
  %sep = call i32 @jc_peek(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %comma, label %cleanup0
comma:
  call void @jc_adv(ptr %jc)
  br label %loop
truncate:
  %p_data = getelementptr %struct.ByteBuf, ptr %b, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %b, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %blen = load i32, ptr %p_len, align 4
  %maxb = sub i32 %out_cap, 1
  br label %tloop
tloop:
  %bi = phi i32 [ 0, %truncate ], [ %bi1, %tstore ]
  %chars = phi i32 [ 0, %truncate ], [ %chars1, %tstore ]
  %end_b = icmp sge i32 %bi, %blen
  %end_m = icmp sge i32 %bi, %maxb
  %stop = or i1 %end_b, %end_m
  br i1 %stop, label %tdone, label %tcheck
tcheck:
  %idx = sext i32 %bi to i64
  %bp = getelementptr i8, ptr %data, i64 %idx
  %byte = load i8, ptr %bp, align 1
  %masked = and i8 %byte, -64
  %is_cont = icmp eq i8 %masked, -128
  %chars_inc = add i32 %chars, 1
  %next_chars = select i1 %is_cont, i32 %chars, i32 %chars_inc
  %over = icmp sgt i32 %next_chars, 240
  br i1 %over, label %tdone, label %tstore
tstore:
  %chars1 = phi i32 [ %next_chars, %tcheck ]
  %dp = getelementptr i8, ptr %out_u8, i64 %idx
  store i8 %byte, ptr %dp, align 1
  %bi1 = add i32 %bi, 1
  br label %tloop
tdone:
  %fidx = sext i32 %bi to i64
  %fp = getelementptr i8, ptr %out_u8, i64 %fidx
  store i8 0, ptr %fp, align 1
  call void @buf_free(ptr %b)
  ret i32 %bi
cleanup0:
  call void @buf_free(ptr %b)
  br label %ret0
ret0:
  ret i32 0
}

; ============================================================================
; Preferences Parse / Migrate / Serialize / Atomic File I/O
; ============================================================================

define dso_local void @prefs_init_default(ptr %prefs) minsize optsize {
  %z = call ptr @memset(ptr %prefs, i32 0, i64 53360)
  %p_free = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  store i32 1, ptr %p_free, align 4
  ret void
}

define internal void @prefs_push_suggested_unique(ptr %prefs, ptr %code) minsize optsize {
entry:
  %tmp = alloca [16 x i8], align 1
  %n = call i32 @str_copy(ptr %tmp, i32 16, ptr %code)
  call void @str_trim_inplace(ptr %tmp)
  %tlen = call i32 @str_len(ptr %tmp)
  %empty = icmp eq i32 %tlen, 0
  br i1 %empty, label %done, label %chk_dup
chk_dup:
  %p_cnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 3
  %cnt = load i32, ptr %p_cnt, align 4
  %full = icmp sge i32 %cnt, 6
  br i1 %full, label %done, label %loop
loop:
  %i = phi i32 [ 0, %chk_dup ], [ %i1, %loop_next ]
  %end = icmp sge i32 %i, %cnt
  br i1 %end, label %append, label %cmp
cmp:
  %slot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2, i32 %i
  %eq = call i32 @str_eq_icase(ptr %slot, ptr %tmp)
  %found = icmp ne i32 %eq, 0
  br i1 %found, label %done, label %loop_next
loop_next:
  %i1 = add i32 %i, 1
  br label %loop
append:
  %dst = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2, i32 %cnt
  %c = call i32 @str_copy(ptr %dst, i32 16, ptr %tmp)
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr %p_cnt, align 4
  br label %done
done:
  ret void
}

define dso_local i32 @settings_parse_json(ptr %json, i32 %len, ptr %prefs) minsize optsize {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %val = alloca [64 x i8], align 1
  %code = alloca [16 x i8], align 1
  %name = alloca [64 x i8], align 1
  %bval = alloca i32, align 4
  %has_auto = alloca i32, align 4
  %auto_val = alloca i32, align 4
  %leg_target = alloca [16 x i8], align 1
  %leg_pref = alloca [16 x i8], align 1
  %leg_sec = alloca [16 x i8], align 1
  store i32 0, ptr %has_auto, align 4
  store i32 0, ptr %auto_val, align 4
  store i8 0, ptr %leg_target, align 1
  store i8 0, ptr %leg_pref, align 1
  store i8 0, ptr %leg_sec, align 1

  call void @prefs_init_default(ptr %prefs)
  call void @jc_init(ptr %jc, ptr %json, i32 %len)
  call void @jc_skip_ws(ptr %jc)
  %c0 = call i32 @jc_peek(ptr %jc)
  %is_obj = icmp eq i32 %c0, 123
  br i1 %is_obj, label %start, label %fail
start:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %c1 = call i32 @jc_peek(ptr %jc)
  %emp = icmp eq i32 %c1, 125
  br i1 %emp, label %migrate, label %loop
loop:
  %ok_k = call i32 @jc_parse_string_cstr(ptr %jc, ptr %key, i32 64)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %colon
colon:
  call void @jc_skip_ws(ptr %jc)
  %col = call i32 @jc_peek(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %dispatch, label %fail
dispatch:
  call void @jc_adv(ptr %jc)
  %m_free = call i32 @str_eq(ptr %key, ptr @s_k_use_free)
  %b_free = icmp ne i32 %m_free, 0
  br i1 %b_free, label %v_free, label %chk_sug
v_free:
  %ok_f = call i32 @jc_parse_bool(ptr %jc, ptr %bval)
  %ff = icmp eq i32 %ok_f, 0
  br i1 %ff, label %fail, label %set_free
set_free:
  %fv = load i32, ptr %bval, align 4
  %pf = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  store i32 %fv, ptr %pf, align 4
  br label %next

chk_sug:
  %m_sug = call i32 @str_eq(ptr %key, ptr @s_k_suggested)
  %b_sug = icmp ne i32 %m_sug, 0
  br i1 %b_sug, label %v_sug, label %chk_tgt
v_sug:
  call void @jc_skip_ws(ptr %jc)
  %sc = call i32 @jc_peek(ptr %jc)
  %is_sa = icmp eq i32 %sc, 91
  br i1 %is_sa, label %sug_arr, label %fail
sug_arr:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %sc1 = call i32 @jc_peek(ptr %jc)
  %sa_e = icmp eq i32 %sc1, 93
  br i1 %sa_e, label %sug_end, label %sug_loop
sug_loop:
  %ok_se = call i32 @jc_parse_string_cstr(ptr %jc, ptr %code, i32 16)
  %sef = icmp eq i32 %ok_se, 0
  br i1 %sef, label %fail, label %sug_push
sug_push:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr %code)
  call void @jc_skip_ws(ptr %jc)
  %ssep = call i32 @jc_peek(ptr %jc)
  %sis_c = icmp eq i32 %ssep, 44
  br i1 %sis_c, label %sug_comma, label %sug_close
sug_comma:
  call void @jc_adv(ptr %jc)
  br label %sug_loop
sug_close:
  %sis_rb = icmp eq i32 %ssep, 93
  br i1 %sis_rb, label %sug_end, label %fail
sug_end:
  call void @jc_adv(ptr %jc)
  br label %next

chk_tgt:
  %m_tgt = call i32 @str_eq(ptr %key, ptr @s_k_targets)
  %b_tgt = icmp ne i32 %m_tgt, 0
  br i1 %b_tgt, label %v_tgt, label %chk_if
v_tgt:
  call void @jc_skip_ws(ptr %jc)
  %tc = call i32 @jc_peek(ptr %jc)
  %is_ta = icmp eq i32 %tc, 91
  br i1 %is_ta, label %tgt_arr, label %fail
tgt_arr:
  call void @jc_adv(ptr %jc)
  call void @jc_skip_ws(ptr %jc)
  %tc1 = call i32 @jc_peek(ptr %jc)
  %ta_e = icmp eq i32 %tc1, 93
  br i1 %ta_e, label %tgt_end, label %tgt_loop
tgt_loop:
  call void @jc_skip_ws(ptr %jc)
  %to = call i32 @jc_peek(ptr %jc)
  %is_to = icmp eq i32 %to, 123
  br i1 %is_to, label %tgt_obj, label %fail
tgt_obj:
  call void @jc_adv(ptr %jc)
  store i8 0, ptr %code, align 1
  store i8 0, ptr %name, align 1
  call void @jc_skip_ws(ptr %jc)
  %to0 = call i32 @jc_peek(ptr %jc)
  %to_e = icmp eq i32 %to0, 125
  br i1 %to_e, label %tgt_obj_done, label %tgt_floop
tgt_floop:
  %ok_tk = call i32 @jc_parse_string_cstr(ptr %jc, ptr %val, i32 64)
  %tkf = icmp eq i32 %ok_tk, 0
  br i1 %tkf, label %fail, label %tgt_fcol
tgt_fcol:
  call void @jc_skip_ws(ptr %jc)
  %tcol = call i32 @jc_peek(ptr %jc)
  %tis_col = icmp eq i32 %tcol, 58
  br i1 %tis_col, label %tgt_fval, label %fail
tgt_fval:
  call void @jc_adv(ptr %jc)
  %is_tc = call i32 @str_eq(ptr %val, ptr @s_k_code)
  %btc = icmp ne i32 %is_tc, 0
  br i1 %btc, label %tf_code, label %tf_chk_n
tf_code:
  %ok_tc = call i32 @jc_parse_string_cstr(ptr %jc, ptr %code, i32 16)
  %tcf = icmp eq i32 %ok_tc, 0
  br i1 %tcf, label %fail, label %tgt_fnext
tf_chk_n:
  %is_tn = call i32 @str_eq(ptr %val, ptr @s_k_name)
  %btn = icmp ne i32 %is_tn, 0
  br i1 %btn, label %tf_name, label %tf_skip
tf_name:
  %ok_tn = call i32 @jc_parse_string_cstr(ptr %jc, ptr %name, i32 64)
  %tnf = icmp eq i32 %ok_tn, 0
  br i1 %tnf, label %fail, label %tgt_fnext
tf_skip:
  %ok_ts = call i32 @jc_skip_value(ptr %jc, i32 0)
  %tsf = icmp eq i32 %ok_ts, 0
  br i1 %tsf, label %fail, label %tgt_fnext
tgt_fnext:
  call void @jc_skip_ws(ptr %jc)
  %tfsep = call i32 @jc_peek(ptr %jc)
  %tf_c = icmp eq i32 %tfsep, 44
  br i1 %tf_c, label %tgt_fcomma, label %tgt_fclose
tgt_fcomma:
  call void @jc_adv(ptr %jc)
  br label %tgt_floop
tgt_fclose:
  %tf_rb = icmp eq i32 %tfsep, 125
  br i1 %tf_rb, label %tgt_obj_done, label %fail
tgt_obj_done:
  call void @jc_adv(ptr %jc)
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5
  %tcnt = load i32, ptr %p_tcnt, align 4
  %cl = call i32 @str_len(ptr %code)
  %nl = call i32 @str_len(ptr %name)
  %t_room = icmp slt i32 %tcnt, 256
  %t_cp = icmp sgt i32 %cl, 0
  %t_np = icmp sgt i32 %nl, 0
  %t_ne = and i1 %t_cp, %t_np
  %tcan = and i1 %t_room, %t_ne
  br i1 %tcan, label %tgt_store, label %tgt_next
tgt_store:
  %tslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 4, i32 %tcnt
  %ts0 = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 0
  %ts1 = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 1
  %r1 = call i32 @str_copy(ptr %ts0, i32 16, ptr %code)
  %r2 = call i32 @str_copy(ptr %ts1, i32 64, ptr %name)
  %tcnt1 = add i32 %tcnt, 1
  store i32 %tcnt1, ptr %p_tcnt, align 4
  br label %tgt_next
tgt_next:
  call void @jc_skip_ws(ptr %jc)
  %tsep = call i32 @jc_peek(ptr %jc)
  %t_c = icmp eq i32 %tsep, 44
  br i1 %t_c, label %tgt_comma, label %tgt_close
tgt_comma:
  call void @jc_adv(ptr %jc)
  br label %tgt_loop
tgt_close:
  %t_rb = icmp eq i32 %tsep, 93
  br i1 %t_rb, label %tgt_end, label %fail
tgt_end:
  call void @jc_adv(ptr %jc)
  br label %next

chk_if:
  %m_if = call i32 @str_eq(ptr %key, ptr @s_k_iface)
  %b_if = icmp ne i32 %m_if, 0
  br i1 %b_if, label %v_if, label %chk_leg_auto
v_if:
  %ok_if = call i32 @jc_parse_string_cstr(ptr %jc, ptr %val, i32 64)
  %iff = icmp eq i32 %ok_if, 0
  br i1 %iff, label %fail, label %set_if
set_if:
  %is_en = call i32 @str_eq(ptr %val, ptr @s_v_en)
  %is_ko = call i32 @str_eq(ptr %val, ptr @s_v_ko)
  %b_ko = icmp ne i32 %is_ko, 0
  %b_en = icmp ne i32 %is_en, 0
  %iv1 = select i1 %b_ko, i32 2, i32 0
  %iv = select i1 %b_en, i32 1, i32 %iv1
  %pif = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  store i32 %iv, ptr %pif, align 4
  br label %next

chk_leg_auto:
  %m_la = call i32 @str_eq(ptr %key, ptr @s_k_auto_target)
  %b_la = icmp ne i32 %m_la, 0
  br i1 %b_la, label %v_la, label %chk_leg_tc
v_la:
  call void @jc_skip_ws(ptr %jc)
  %lac = call i32 @jc_peek(ptr %jc)
  %la_n = icmp eq i32 %lac, 110
  br i1 %la_n, label %v_skip, label %v_la_b
v_la_b:
  %ok_la = call i32 @jc_parse_bool(ptr %jc, ptr %auto_val)
  %laf = icmp eq i32 %ok_la, 0
  br i1 %laf, label %fail, label %set_la
set_la:
  store i32 1, ptr %has_auto, align 4
  br label %next

chk_leg_tc:
  %m_ltc = call i32 @str_eq(ptr %key, ptr @s_k_target_code)
  %b_ltc = icmp ne i32 %m_ltc, 0
  br i1 %b_ltc, label %v_ltc, label %chk_leg_pc
v_ltc:
  call void @jc_skip_ws(ptr %jc)
  %ltcc = call i32 @jc_peek(ptr %jc)
  %ltc_n = icmp eq i32 %ltcc, 110
  br i1 %ltc_n, label %v_skip, label %v_ltc_s
v_ltc_s:
  %ok_ltc = call i32 @jc_parse_string_cstr(ptr %jc, ptr %leg_target, i32 16)
  %ltcf = icmp eq i32 %ok_ltc, 0
  br i1 %ltcf, label %fail, label %next

chk_leg_pc:
  %m_lpc = call i32 @str_eq(ptr %key, ptr @s_k_pref_code)
  %b_lpc = icmp ne i32 %m_lpc, 0
  br i1 %b_lpc, label %v_lpc, label %chk_leg_sc
v_lpc:
  call void @jc_skip_ws(ptr %jc)
  %lpcc = call i32 @jc_peek(ptr %jc)
  %lpc_n = icmp eq i32 %lpcc, 110
  br i1 %lpc_n, label %v_skip, label %v_lpc_s
v_lpc_s:
  %ok_lpc = call i32 @jc_parse_string_cstr(ptr %jc, ptr %leg_pref, i32 16)
  %lpcf = icmp eq i32 %ok_lpc, 0
  br i1 %lpcf, label %fail, label %next

chk_leg_sc:
  %m_lsc = call i32 @str_eq(ptr %key, ptr @s_k_sec_code)
  %b_lsc = icmp ne i32 %m_lsc, 0
  br i1 %b_lsc, label %v_lsc, label %v_skip
v_lsc:
  call void @jc_skip_ws(ptr %jc)
  %lscc = call i32 @jc_peek(ptr %jc)
  %lsc_n = icmp eq i32 %lscc, 110
  br i1 %lsc_n, label %v_skip, label %v_lsc_s
v_lsc_s:
  %ok_lsc = call i32 @jc_parse_string_cstr(ptr %jc, ptr %leg_sec, i32 16)
  %lscf = icmp eq i32 %ok_lsc, 0
  br i1 %lscf, label %fail, label %next

v_skip:
  %ok_sk = call i32 @jc_skip_value(ptr %jc, i32 0)
  %skf = icmp eq i32 %ok_sk, 0
  br i1 %skf, label %fail, label %next

next:
  call void @jc_skip_ws(ptr %jc)
  %sep = call i32 @jc_peek(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %comma, label %close
comma:
  call void @jc_adv(ptr %jc)
  br label %loop
close:
  %is_rb = icmp eq i32 %sep, 125
  br i1 %is_rb, label %migrate, label %fail

migrate:
  %p_scnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 3
  %scnt0 = load i32, ptr %p_scnt, align 4
  %sc0_e = icmp eq i32 %scnt0, 0
  br i1 %sc0_e, label %mig_legacy, label %done
mig_legacy:
  %ha = load i32, ptr %has_auto, align 4
  %av = load i32, ptr %auto_val, align 4
  %ha_b = icmp ne i32 %ha, 0
  %av_z = icmp eq i32 %av, 0
  %use_lt = and i1 %ha_b, %av_z
  br i1 %use_lt, label %push_lt, label %push_ps
push_lt:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr %leg_target)
  br label %push_ps
push_ps:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr %leg_pref)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr %leg_sec)
  %scnt1 = load i32, ptr %p_scnt, align 4
  %sc1_e = icmp eq i32 %scnt1, 0
  br i1 %sc1_e, label %push_def, label %done
push_def:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  br label %done
done:
  ret i32 1
fail:
  call void @prefs_init_default(ptr %prefs)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret i32 0
}

define dso_local i32 @settings_serialize_json(ptr %prefs, ptr %out_buf) minsize optsize {
entry:
  %p_free = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  %free_v = load i32, ptr %p_free, align 4
  %ok0 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_set_h1)
  %is_f = icmp ne i32 %free_v, 0
  %bstr = select i1 %is_f, ptr @s_true, ptr @s_false
  %ok1 = call i32 @buf_push_cstr(ptr %out_buf, ptr %bstr)
  %ok2 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_set_h2)
  %p_scnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 3
  %scnt = load i32, ptr %p_scnt, align 4
  %has_s = icmp sgt i32 %scnt, 0
  br i1 %has_s, label %sug_loop, label %sug_empty
sug_loop:
  %si = phi i32 [ 0, %entry ], [ %si1, %sug_next ]
  %gt0 = icmp sgt i32 %si, 0
  br i1 %gt0, label %sug_comma, label %sug_item
sug_comma:
  %sc_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_comma)
  br label %sug_item
sug_item:
  %sn_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_nl4)
  %sslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2, i32 %si
  %slen = call i32 @str_len(ptr %sslot)
  %se_ok = call i32 @json_append_escaped_string(ptr %out_buf, ptr %sslot, i32 %slen)
  br label %sug_next
sug_next:
  %si1 = add i32 %si, 1
  %smore = icmp slt i32 %si1, %scnt
  br i1 %smore, label %sug_loop, label %sug_close
sug_close:
  %sr_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_nl2_rb)
  br label %targets
sug_empty:
  %sre_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_rbracket)
  br label %targets

targets:
  %ok3 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_set_h3)
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5
  %tcnt = load i32, ptr %p_tcnt, align 4
  %has_t = icmp sgt i32 %tcnt, 0
  br i1 %has_t, label %t_loop, label %t_empty
t_loop:
  %ti = phi i32 [ 0, %targets ], [ %ti1, %t_next ]
  %tgt0 = icmp sgt i32 %ti, 0
  br i1 %tgt0, label %t_comma, label %t_item
t_comma:
  %tc_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_comma)
  br label %t_item
t_item:
  %tp1 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_lang_p1)
  %tslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 4, i32 %ti
  %tc_ptr = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 0
  %tn_ptr = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 1
  %tclen = call i32 @str_len(ptr %tc_ptr)
  %tnlen = call i32 @str_len(ptr %tn_ptr)
  %te1 = call i32 @json_append_escaped_string(ptr %out_buf, ptr %tc_ptr, i32 %tclen)
  %tp2 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_lang_p2)
  %te2 = call i32 @json_append_escaped_string(ptr %out_buf, ptr %tn_ptr, i32 %tnlen)
  %tp3 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_lang_p3)
  br label %t_next
t_next:
  %ti1 = add i32 %ti, 1
  %tmore = icmp slt i32 %ti1, %tcnt
  br i1 %tmore, label %t_loop, label %t_close
t_close:
  %tr_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_nl2_rb)
  br label %iface
t_empty:
  %tre_ok = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_rbracket)
  br label %iface

iface:
  %ok4 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_set_h4)
  %p_if = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  %ifv = load i32, ptr %p_if, align 4
  %is_en = icmp eq i32 %ifv, 1
  %is_ko = icmp eq i32 %ifv, 2
  %if_s1 = select i1 %is_ko, ptr @s_v_ko, ptr @s_v_auto
  %if_s = select i1 %is_en, ptr @s_v_en, ptr %if_s1
  %if_len = call i32 @str_len(ptr %if_s)
  %ok5 = call i32 @json_append_escaped_string(ptr %out_buf, ptr %if_s, i32 %if_len)
  %ok6 = call i32 @buf_push_cstr(ptr %out_buf, ptr @s_set_end)
  %r = and i32 %ok5, %ok6
  ret i32 %r
}

define internal void @build_settings_paths(ptr %dir_w, i32 %dir_cap, ptr %file_w, i32 %file_cap) minsize optsize {
entry:
  %n = call i32 @GetEnvironmentVariableW(ptr @w_appdata, ptr %dir_w, i32 %dir_cap)
  %gt0 = icmp ugt i32 %n, 0
  %ltc = icmp ult i32 %n, %dir_cap
  %has = and i1 %gt0, %ltc
  br i1 %has, label %with_appdata, label %fallback
with_appdata:
  %a1 = call i32 @wstr_append(ptr %dir_w, i32 %dir_cap, ptr @w_bs_appdir)
  %f1 = call i32 @wstr_copy(ptr %file_w, i32 %file_cap, ptr %dir_w)
  %f2 = call i32 @wstr_append(ptr %file_w, i32 %file_cap, ptr @w_bs_settings)
  ret void
fallback:
  store i16 0, ptr %dir_w, align 2
  %f0 = call i32 @wstr_copy(ptr %file_w, i32 %file_cap, ptr @w_settings_rel)
  ret void
}

define internal void @format_win32_err_code(i32 %code, ptr %out_w, i32 %cap) minsize optsize {
  %num = alloca [16 x i16], align 2
  %a = call i32 @wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_code_pfx)
  %b = call i32 @wstr_from_u32(ptr %num, i32 16, i32 %code)
  %c = call i32 @wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

define dso_local void @settings_load_file(ptr %prefs) minsize optsize {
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
  %buf = call ptr @dp_alloc_zero(i64 %sz1)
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
  call void @dp_free(ptr %buf)
  ret void
read_fail:
  call void @dp_free(ptr %buf)
  br label %defaults
close_def:
  %cl0 = call i32 @CloseHandle(ptr %h)
  br label %defaults
defaults:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret void
}

define dso_local i32 @settings_save_file(ptr %prefs, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %dir_w = alloca [520 x i16], align 2
  %file_w = alloca [520 x i16], align 2
  %tmp_w = alloca [520 x i16], align 2
  %code_w = alloca [32 x i16], align 2
  %written = alloca i32, align 4
  %buf = alloca %struct.ByteBuf, align 8
  call void @buf_init(ptr %buf)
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
  %t1 = call i32 @wstr_copy(ptr %tmp_w, i32 520, ptr %file_w)
  %t2 = call i32 @wstr_append(ptr %tmp_w, i32 520, ptr @w_tmp_ext)
  %h = call ptr @CreateFileW(ptr %tmp_w, i32 1073741824, i32 0, ptr null, i32 2, i32 128, ptr null)
  %inv = icmp eq ptr %h, inttoptr (i64 -1 to ptr)
  br i1 %inv, label %err_save, label %do_write
do_write:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %len = load i32, ptr %p_len, align 4
  %ok_w = call i32 @WriteFile(ptr %h, ptr %data, i32 %len, ptr %written, ptr null)
  %cl = call i32 @CloseHandle(ptr %h)
  %wn = load i32, ptr %written, align 4
  %w1 = icmp ne i32 %ok_w, 0
  %w2 = icmp eq i32 %wn, %len
  %w_good = and i1 %w1, %w2
  br i1 %w_good, label %do_rename, label %err_save_del
do_rename:
  %ok_mv = call i32 @MoveFileExW(ptr %tmp_w, ptr %file_w, i32 1)
  %mv_ok = icmp ne i32 %ok_mv, 0
  br i1 %mv_ok, label %ok, label %err_save_del
err_save_del:
  %le_m = call i32 @GetLastError()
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
  call void @buf_free(ptr %buf)
  ret i32 1
fail:
  call void @buf_free(ptr %buf)
  ret i32 0
}

; ============================================================================
; API Key Validation & Windows Credential Manager
; ============================================================================

define dso_local i32 @settings_is_valid_api_key(ptr %utf8) minsize optsize {
entry:
  %is_null = icmp eq ptr %utf8, null
  br i1 %is_null, label %ret0, label %chk0
chk0:
  %b0 = load i8, ptr %utf8, align 1
  %empty = icmp eq i8 %b0, 0
  br i1 %empty, label %ret0, label %loop
loop:
  %i = phi i64 [ 0, %chk0 ], [ %i1, %next ]
  %p = getelementptr i8, ptr %utf8, i64 %i
  %b = load i8, ptr %p, align 1
  %end = icmp eq i8 %b, 0
  br i1 %end, label %ret1, label %chk_ch
chk_ch:
  %ge = icmp uge i8 %b, 33
  %le = icmp ule i8 %b, 126
  %ok = and i1 %ge, %le
  br i1 %ok, label %next, label %ret0
next:
  %i1 = add nuw i64 %i, 1
  br label %loop
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @settings_load_api_key(ptr %out_u8, i32 %cap, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %env_w = alloca [256 x i16], align 2
  %cred_pp = alloca ptr, align 8
  %code_w = alloca [32 x i16], align 2
  store i8 0, ptr %out_u8, align 1

  %en = call i32 @GetEnvironmentVariableW(ptr @w_env_key, ptr %env_w, i32 256)
  %e1 = icmp ugt i32 %en, 0
  %e2 = icmp ult i32 %en, 256
  %has_env = and i1 %e1, %e2
  br i1 %has_env, label %use_env, label %read_cred
use_env:
  %u8n = call i32 @utf16_to_utf8_buf(ptr %env_w, i32 %en, ptr %out_u8, i32 %cap)
  call void @str_trim_inplace(ptr %out_u8)
  %elen = call i32 @str_len(ptr %out_u8)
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
  br i1 %b_null, label %free_err_inv, label %validate_utf8
validate_utf8:
  %valid_u8 = call i32 @MultiByteToWideChar(i32 65001, i32 8, ptr %blob, i32 %bsz, ptr null, i32 0)
  %u8_bad = icmp sle i32 %valid_u8, 0
  br i1 %u8_bad, label %free_err_inv, label %copy_blob
copy_blob:
  %max = sub i32 %cap, 1
  %lt = icmp slt i32 %bsz, %max
  %cn = select i1 %lt, i32 %bsz, i32 %max
  %cn64 = sext i32 %cn to i64
  %cp = call ptr @memcpy(ptr %out_u8, ptr %blob, i64 %cn64)
  %nul_p = getelementptr i8, ptr %out_u8, i64 %cn64
  store i8 0, ptr %nul_p, align 1
  call void @CredFree(ptr %cred)
  ret i32 1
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
}

define dso_local i32 @settings_save_api_key(ptr %utf8, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %trimmed = alloca [256 x i8], align 1
  %cred = alloca [80 x i8], align 8
  %code_w = alloca [32 x i16], align 2
  %n = call i32 @str_copy(ptr %trimmed, i32 256, ptr %utf8)
  call void @str_trim_inplace(ptr %trimmed)
  %len = call i32 @str_len(ptr %trimmed)
  %is_z = icmp eq i32 %len, 0
  br i1 %is_z, label %do_delete, label %do_write
do_delete:
  %d = call i32 @CredDeleteW(ptr @w_cred_target, i32 1, i32 0)
  ret i32 1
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
  %le = call i32 @GetLastError()
  call void @format_win32_err_code(i32 %le, ptr %code_w, i32 32)
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 41, i32 %lang, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret_ok:
  ret i32 1
}
