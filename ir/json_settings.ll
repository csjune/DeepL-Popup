; json_settings.ll -- Portable UTF-8 JSON serializer & streaming parser (with
; \uXXXX surrogate pairs), settings.json schema parser/serializer, and API key
; validation. OS-specific file & credential storage live in settings_store_*.ll.

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.JsonCursor = type { ptr, i32, i32 }

; Runtime imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare void @lml_buf_init(ptr)
declare void @lml_buf_clear(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_buf_reserve_additional(ptr, i32)
declare i32 @lml_buf_push_cstr(ptr, ptr)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq(ptr, ptr)
declare i32 @lml_str_eq_ascii_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare void @lml_str_trim_inplace(ptr)
declare i32 @lml_json_append_escaped_string(ptr, ptr, i32)
declare void @lml_json_init(ptr, ptr, i32)
declare i32 @lml_json_peek_byte(ptr)
declare void @lml_json_advance_byte(ptr)
declare void @lml_json_skip_ws(ptr)
declare i32 @lml_json_parse_string_append_to_buf(ptr, ptr)
declare i32 @lml_json_match_literal(ptr, ptr)
declare i32 @lml_json_parse_bool(ptr, ptr)
declare i32 @lml_json_skip_value(ptr, i32)
; ============================================================================
; Constants
; ============================================================================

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


; ============================================================================
; Internal Helpers
; ============================================================================

define dso_local void @secure_zero_mem(ptr %p, i64 %n) noinline nounwind {
entry:
  %bad = icmp eq ptr %p, null
  %z = icmp eq i64 %n, 0
  %skip = or i1 %bad, %z
  br i1 %skip, label %done, label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %loop ]
  %bp = getelementptr i8, ptr %p, i64 %i
  store volatile i8 0, ptr %bp, align 1
  %i1 = add nuw i64 %i, 1
  %more = icmp ult i64 %i1, %n
  br i1 %more, label %loop, label %done
done:
  ret void
}

; Parse a JSON string into a reusable ByteBuf and copy up to cap-1 bytes into
; dst on a valid UTF-8 boundary. Long values are truncated rather than failing
; the parse; if dst is null or cap <= 0, the string is still validated/consumed.
define internal i32 @json_read_str_into(ptr %jc, ptr %scratch, ptr %dst, i32 %cap) noinline nounwind {
entry:
  call void @lml_buf_clear(ptr %scratch)
  %ok = call i32 @lml_json_parse_string_append_to_buf(ptr %jc, ptr %scratch)
  %ok_b = icmp ne i32 %ok, 0
  br i1 %ok_b, label %chk_dst, label %ret0
chk_dst:
  %no_dst = icmp eq ptr %dst, null
  %no_cap = icmp sle i32 %cap, 0
  %skip_cp = or i1 %no_dst, %no_cap
  br i1 %skip_cp, label %ret1, label %load_buf
load_buf:
  %p_data = getelementptr %struct.ByteBuf, ptr %scratch, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %scratch, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %blen = load i32, ptr %p_len, align 4
  %empty_d = icmp eq ptr %data, null
  %empty_l = icmp sle i32 %blen, 0
  %is_empty = or i1 %empty_d, %empty_l
  br i1 %is_empty, label %store_empty, label %calc_cn
store_empty:
  store i8 0, ptr %dst, align 1
  ret i32 1
calc_cn:
  %maxb = sub i32 %cap, 1
  %fits = icmp sle i32 %blen, %maxb
  %cn0 = select i1 %fits, i32 %blen, i32 %maxb
  br label %utf8_back
utf8_back:
  %cn = phi i32 [ %cn0, %calc_cn ], [ %cn_dec, %utf8_dec ]
  %trunc = icmp slt i32 %cn, %blen
  %pos = icmp sgt i32 %cn, 0
  %chk = and i1 %trunc, %pos
  br i1 %chk, label %utf8_chk, label %do_copy
utf8_chk:
  %c64 = sext i32 %cn to i64
  %bp = getelementptr i8, ptr %data, i64 %c64
  %b = load i8, ptr %bp, align 1
  %m = and i8 %b, -64
  %is_cont = icmp eq i8 %m, -128
  br i1 %is_cont, label %utf8_dec, label %do_copy
utf8_dec:
  %cn_dec = sub i32 %cn, 1
  br label %utf8_back
do_copy:
  %has_n = icmp sgt i32 %cn, 0
  br i1 %has_n, label %cp_bytes, label %nul_end
cp_bytes:
  %n64 = sext i32 %cn to i64
  %mc = call ptr @memcpy(ptr %dst, ptr %data, i64 %n64)
  br label %nul_end
nul_end:
  %f64 = sext i32 %cn to i64
  %fp = getelementptr i8, ptr %dst, i64 %f64
  store i8 0, ptr %fp, align 1
  br label %ret1
ret1:
  ret i32 1
ret0:
  ret i32 0
}

; Restore ByteBuf length and maintain NUL-termination invariant when data != null.
define internal void @buf_restore_len(ptr %buf, i32 %target_len) noinline nounwind {
entry:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %p_cap = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 2
  store i32 %target_len, ptr %p_len, align 4
  %data = load ptr, ptr %p_data, align 8
  %cap = load i32, ptr %p_cap, align 4
  %has_d = icmp ne ptr %data, null
  %ge0 = icmp sge i32 %target_len, 0
  %lt_cap = icmp slt i32 %target_len, %cap
  %ok_b = and i1 %ge0, %lt_cap
  %can_nul = and i1 %has_d, %ok_b
  br i1 %can_nul, label %nul, label %done
nul:
  %idx = zext i32 %target_len to i64
  %np = getelementptr i8, ptr %data, i64 %idx
  store i8 0, ptr %np, align 1
  br label %done
done:
  ret void
}

; Parse a JSON string into a reusable ByteBuf without silent truncation.
; mode=0: raw strict string (rejects embedded NUL and len >= cap; keys / enum).
; mode=1: strict BCP-47/DeepL language code (trims ASCII SP/TAB/LF/CR only,
;         requires 1 <= len < cap, [A-Za-z0-9-] chars, non-hyphen endpoints).
; Rejected values write "" into dst while still returning 1 so unknown long keys
; or abnormal language codes can be skipped cleanly without aborting the document.
; If dst is null or cap <= 0, the string is still validated/consumed.
define internal i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %dst, i32 %cap, i32 %mode) noinline nounwind {
entry:
  call void @lml_buf_clear(ptr %scratch)
  %ok = call i32 @lml_json_parse_string_append_to_buf(ptr %jc, ptr %scratch)
  %ok_b = icmp ne i32 %ok, 0
  br i1 %ok_b, label %chk_dst, label %ret0
chk_dst:
  %no_dst = icmp eq ptr %dst, null
  %no_cap = icmp sle i32 %cap, 0
  %skip_cp = or i1 %no_dst, %no_cap
  br i1 %skip_cp, label %ret1, label %load_buf
load_buf:
  %p_data = getelementptr %struct.ByteBuf, ptr %scratch, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %scratch, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %blen = load i32, ptr %p_len, align 4
  %no_data = icmp eq ptr %data, null
  %le0 = icmp sle i32 %blen, 0
  %empty = or i1 %no_data, %le0
  br i1 %empty, label %store_empty, label %chk_mode
chk_mode:
  %is_lang = icmp ne i32 %mode, 0
  br i1 %is_lang, label %trim_l, label %raw_fit

raw_fit:
  %raw_big = icmp sge i32 %blen, %cap
  br i1 %raw_big, label %store_empty, label %raw_scan
raw_scan:
  %ri = phi i32 [ 0, %raw_fit ], [ %ri1, %raw_next ]
  %rdone = icmp sge i32 %ri, %blen
  br i1 %rdone, label %copy_slice, label %raw_chk
raw_chk:
  %ri64 = zext i32 %ri to i64
  %rp = getelementptr i8, ptr %data, i64 %ri64
  %rb = load i8, ptr %rp, align 1
  %r_nul = icmp eq i8 %rb, 0
  br i1 %r_nul, label %store_empty, label %raw_next
raw_next:
  %ri1 = add i32 %ri, 1
  br label %raw_scan

trim_l:
  %st = phi i32 [ 0, %chk_mode ], [ %st1, %trim_l_inc ]
  %st_end = icmp sge i32 %st, %blen
  br i1 %st_end, label %store_empty, label %trim_l_chk
trim_l_chk:
  %st64 = zext i32 %st to i64
  %stp = getelementptr i8, ptr %data, i64 %st64
  %stb = load i8, ptr %stp, align 1
  %ls1 = icmp eq i8 %stb, 32
  %ls2 = icmp eq i8 %stb, 9
  %ls3 = icmp eq i8 %stb, 10
  %ls4 = icmp eq i8 %stb, 13
  %lsa = or i1 %ls1, %ls2
  %lsb = or i1 %ls3, %ls4
  %lws = or i1 %lsa, %lsb
  br i1 %lws, label %trim_l_inc, label %trim_r
trim_l_inc:
  %st1 = add i32 %st, 1
  br label %trim_l

trim_r:
  %en = phi i32 [ %blen, %trim_l_chk ], [ %en1, %trim_r_dec ]
  %en1 = sub i32 %en, 1
  %en_gt = icmp sgt i32 %en1, %st
  br i1 %en_gt, label %trim_r_chk, label %lang_fit
trim_r_chk:
  %en64 = zext i32 %en1 to i64
  %enp = getelementptr i8, ptr %data, i64 %en64
  %enb = load i8, ptr %enp, align 1
  %rs1 = icmp eq i8 %enb, 32
  %rs2 = icmp eq i8 %enb, 9
  %rs3 = icmp eq i8 %enb, 10
  %rs4 = icmp eq i8 %enb, 13
  %rsa = or i1 %rs1, %rs2
  %rsb = or i1 %rs3, %rs4
  %rws = or i1 %rsa, %rsb
  br i1 %rws, label %trim_r_dec, label %lang_fit
trim_r_dec:
  br label %trim_r

lang_fit:
  %llen = sub i32 %en, %st
  %l_big = icmp sge i32 %llen, %cap
  br i1 %l_big, label %store_empty, label %lang_ends
lang_ends:
  %fst64 = zext i32 %st to i64
  %fstp = getelementptr i8, ptr %data, i64 %fst64
  %fstb = load i8, ptr %fstp, align 1
  %lst_i = sub i32 %en, 1
  %lst64 = zext i32 %lst_i to i64
  %lstp = getelementptr i8, ptr %data, i64 %lst64
  %lstb = load i8, ptr %lstp, align 1
  %fst_h = icmp eq i8 %fstb, 45
  %lst_h = icmp eq i8 %lstb, 45
  %bad_ends = or i1 %fst_h, %lst_h
  br i1 %bad_ends, label %store_empty, label %lang_scan
lang_scan:
  %li = phi i32 [ %st, %lang_ends ], [ %li1, %lang_next ]
  %ldone = icmp sge i32 %li, %en
  br i1 %ldone, label %copy_slice, label %lang_chk
lang_chk:
  %li64 = zext i32 %li to i64
  %lp = getelementptr i8, ptr %data, i64 %li64
  %lb = load i8, ptr %lp, align 1
  %d0 = sub i8 %lb, 48
  %is_dig = icmp ult i8 %d0, 10
  %lo = or i8 %lb, 32
  %a0 = sub i8 %lo, 97
  %is_let = icmp ult i8 %a0, 26
  %is_hyp = icmp eq i8 %lb, 45
  %alnum = or i1 %is_dig, %is_let
  %valid_c = or i1 %alnum, %is_hyp
  br i1 %valid_c, label %lang_next, label %store_empty
lang_next:
  %li1 = add i32 %li, 1
  br label %lang_scan

copy_slice:
  %cs_st = phi i32 [ 0, %raw_scan ], [ %st, %lang_scan ]
  %cs_len = phi i32 [ %blen, %raw_scan ], [ %llen, %lang_scan ]
  %st_off = zext i32 %cs_st to i64
  %src_p = getelementptr i8, ptr %data, i64 %st_off
  %n64 = zext i32 %cs_len to i64
  %mc = call ptr @memcpy(ptr %dst, ptr %src_p, i64 %n64)
  %nul_p = getelementptr i8, ptr %dst, i64 %n64
  store i8 0, ptr %nul_p, align 1
  br label %ret1
store_empty:
  store i8 0, ptr %dst, align 1
  br label %ret1
ret1:
  ret i32 1
ret0:
  ret i32 0
}

; ============================================================================
; JSON Serializer
; ============================================================================

define dso_local i32 @json_build_translate_request(ptr %buf, ptr %text_utf8, i32 %text_len, ptr %target_code) nounwind {
entry:
  %null_buf = icmp eq ptr %buf, null
  %neg_len = icmp slt i32 %text_len, 0
  %pos_len = icmp sgt i32 %text_len, 0
  %null_txt = icmp eq ptr %text_utf8, null
  %bad_ptr = and i1 %pos_len, %null_txt
  %bad_0 = or i1 %null_buf, %neg_len
  %bad_in = or i1 %bad_0, %bad_ptr
  br i1 %bad_in, label %ret0, label %chk_res
chk_res:
  %tlen = call i32 @lml_str_len(ptr %target_code)
  %sane_len = icmp slt i32 %text_len, 134217728
  br i1 %sane_len, label %do_res, label %build
do_res:
  %e1 = add i32 %text_len, %tlen
  %e2 = add i32 %e1, 48
  %rok = call i32 @lml_buf_reserve_additional(ptr %buf, i32 %e2)
  %rf = icmp eq i32 %rok, 0
  br i1 %rf, label %ret0, label %build
build:
  %a = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_req_p1)
  %b = call i32 @lml_json_append_escaped_string(ptr %buf, ptr %text_utf8, i32 %text_len)
  %c = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_req_p2)
  %d = call i32 @lml_json_append_escaped_string(ptr %buf, ptr %target_code, i32 %tlen)
  %e = call i32 @lml_buf_push_cstr(ptr %buf, ptr @s_rbrace)
  %ab = and i32 %a, %b
  %cd = and i32 %c, %d
  %abcd = and i32 %ab, %cd
  %all = and i32 %abcd, %e
  ret i32 %all
ret0:
  ret i32 0
}


; ============================================================================
; DeepL Response Parsers
; ============================================================================

define dso_local i32 @json_parse_translate_response(ptr %json, i32 %len, ptr %out_text_buf, ptr %out_det, i32 %det_cap) nounwind {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %scratch = alloca %struct.ByteBuf, align 8
  %no_out = icmp eq ptr %out_text_buf, null
  br i1 %no_out, label %ret0_early, label %init_out
ret0_early:
  ret i32 0
init_out:
  call void @lml_buf_init(ptr %scratch)
  %p_out_len = getelementptr %struct.ByteBuf, ptr %out_text_buf, i32 0, i32 1
  %init_len = load i32, ptr %p_out_len, align 4
  %has_det_p = icmp ne ptr %out_det, null
  %has_det_c = icmp sgt i32 %det_cap, 0
  %has_det_out = and i1 %has_det_p, %has_det_c
  br i1 %has_det_out, label %clr_det, label %init_jc
clr_det:
  store i8 0, ptr %out_det, align 1
  br label %init_jc
init_jc:
  call void @lml_json_init(ptr %jc, ptr %json, i32 %len)
  call void @lml_json_skip_ws(ptr %jc)
  %c0 = call i32 @lml_json_peek_byte(ptr %jc)
  %is_lb = icmp eq i32 %c0, 123
  br i1 %is_lb, label %obj_start, label %fail
obj_start:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %c1 = call i32 @lml_json_peek_byte(ptr %jc)
  %empty = icmp eq i32 %c1, 125
  br i1 %empty, label %fail, label %top_loop
top_loop:
  %got_tr = phi i32 [ 0, %obj_start ], [ %got_tr_n, %top_comma ]
  %ok_k = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %key, i32 64, i32 0)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %top_colon
top_colon:
  call void @lml_json_skip_ws(ptr %jc)
  %col = call i32 @lml_json_peek_byte(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %top_val, label %fail
top_val:
  call void @lml_json_advance_byte(ptr %jc)
  %is_tr = call i32 @lml_str_eq(ptr %key, ptr @s_k_translations)
  %tr_match = icmp ne i32 %is_tr, 0
  br i1 %tr_match, label %parse_tr_arr, label %skip_top_val
skip_top_val:
  %ok_sv = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %svf = icmp eq i32 %ok_sv, 0
  br i1 %svf, label %fail, label %top_next
top_next:
  %got_tr_n = phi i32 [ %got_tr, %skip_top_val ], [ 1, %arr_end ]
  call void @lml_json_skip_ws(ptr %jc)
  %sep = call i32 @lml_json_peek_byte(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %top_comma, label %top_close
top_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %top_loop
top_close:
  %is_rb = icmp eq i32 %sep, 125
  br i1 %is_rb, label %chk_eof, label %fail
chk_eof:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %eof = call i32 @lml_json_peek_byte(ptr %jc)
  %at_eof = icmp eq i32 %eof, -1
  %has_tr = icmp ne i32 %got_tr_n, 0
  %ok_all = and i1 %at_eof, %has_tr
  br i1 %ok_all, label %ret_ok, label %fail

parse_tr_arr:
  call void @buf_restore_len(ptr %out_text_buf, i32 %init_len)
  br i1 %has_det_out, label %tr_clr_det, label %tr_chk_lb
tr_clr_det:
  store i8 0, ptr %out_det, align 1
  br label %tr_chk_lb
tr_chk_lb:
  call void @lml_json_skip_ws(ptr %jc)
  %ac = call i32 @lml_json_peek_byte(ptr %jc)
  %is_arr = icmp eq i32 %ac, 91
  br i1 %is_arr, label %arr_first, label %fail
arr_first:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %oc = call i32 @lml_json_peek_byte(ptr %jc)
  %is_obj = icmp eq i32 %oc, 123
  br i1 %is_obj, label %item_start, label %fail
item_start:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %ic0 = call i32 @lml_json_peek_byte(ptr %jc)
  %iemp = icmp eq i32 %ic0, 125
  br i1 %iemp, label %fail, label %item_loop
item_loop:
  %got_text = phi i32 [ 0, %item_start ], [ %got_text_n, %item_comma ]
  %ok_ik = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %key, i32 64, i32 0)
  %ikf = icmp eq i32 %ok_ik, 0
  br i1 %ikf, label %fail, label %item_colon
item_colon:
  call void @lml_json_skip_ws(ptr %jc)
  %icol = call i32 @lml_json_peek_byte(ptr %jc)
  %iis_col = icmp eq i32 %icol, 58
  br i1 %iis_col, label %item_val, label %fail
item_val:
  call void @lml_json_advance_byte(ptr %jc)
  %is_t = call i32 @lml_str_eq(ptr %key, ptr @s_k_text)
  %t_m = icmp ne i32 %is_t, 0
  br i1 %t_m, label %val_text, label %chk_det
val_text:
  call void @buf_restore_len(ptr %out_text_buf, i32 %init_len)
  %ok_t = call i32 @lml_json_parse_string_append_to_buf(ptr %jc, ptr %out_text_buf)
  %tf = icmp eq i32 %ok_t, 0
  br i1 %tf, label %fail, label %item_after_text
item_after_text:
  br label %item_next
chk_det:
  %is_d = call i32 @lml_str_eq(ptr %key, ptr @s_k_detected)
  %d_m = icmp ne i32 %is_d, 0
  br i1 %d_m, label %val_det, label %val_skip
val_det:
  call void @lml_json_skip_ws(ptr %jc)
  %dc = call i32 @lml_json_peek_byte(ptr %jc)
  %is_null = icmp eq i32 %dc, 110
  br i1 %is_null, label %val_det_null, label %val_det_str
val_det_null:
  br i1 %has_det_out, label %val_det_clr, label %val_skip
val_det_clr:
  store i8 0, ptr %out_det, align 1
  br label %val_skip
val_det_str:
  %ok_d = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %out_det, i32 %det_cap, i32 1)
  %df = icmp eq i32 %ok_d, 0
  br i1 %df, label %fail, label %item_next
val_skip:
  %ok_sk = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %skf = icmp eq i32 %ok_sk, 0
  br i1 %skf, label %fail, label %item_next
item_next:
  %got_text_n = phi i32 [ 1, %item_after_text ], [ %got_text, %val_det_str ], [ %got_text, %val_skip ]
  call void @lml_json_skip_ws(ptr %jc)
  %isep = call i32 @lml_json_peek_byte(ptr %jc)
  %iis_c = icmp eq i32 %isep, 44
  br i1 %iis_c, label %item_comma, label %item_close
item_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %item_loop
item_close:
  %iis_rb = icmp eq i32 %isep, 125
  br i1 %iis_rb, label %item_done, label %fail
item_done:
  %got_ok = icmp ne i32 %got_text_n, 0
  br i1 %got_ok, label %arr_after_first, label %fail
arr_after_first:
  call void @lml_json_advance_byte(ptr %jc)
  br label %arr_rest
arr_rest:
  call void @lml_json_skip_ws(ptr %jc)
  %asep = call i32 @lml_json_peek_byte(ptr %jc)
  %ais_c = icmp eq i32 %asep, 44
  br i1 %ais_c, label %arr_skip_elem, label %arr_close
arr_skip_elem:
  call void @lml_json_advance_byte(ptr %jc)
  %ok_ae = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %aef = icmp eq i32 %ok_ae, 0
  br i1 %aef, label %fail, label %arr_rest
arr_close:
  %ais_rb = icmp eq i32 %asep, 93
  br i1 %ais_rb, label %arr_end, label %fail
arr_end:
  call void @lml_json_advance_byte(ptr %jc)
  br label %top_next
ret_ok:
  call void @lml_buf_free(ptr %scratch)
  ret i32 1
fail:
  call void @buf_restore_len(ptr %out_text_buf, i32 %init_len)
  br i1 %has_det_out, label %fail_clr_det, label %fail_done
fail_clr_det:
  store i8 0, ptr %out_det, align 1
  br label %fail_done
fail_done:
  call void @lml_buf_free(ptr %scratch)
  ret i32 0
}

define dso_local i32 @json_parse_languages_response(ptr %json, i32 %len, ptr %out_langs, i32 %max_langs) nounwind {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %code = alloca [16 x i8], align 1
  %name = alloca [64 x i8], align 1
  %usable = alloca i32, align 4
  %scratch = alloca %struct.ByteBuf, align 8
  call void @lml_buf_init(ptr %scratch)
  call void @lml_json_init(ptr %jc, ptr %json, i32 %len)
  call void @lml_json_skip_ws(ptr %jc)
  %c0 = call i32 @lml_json_peek_byte(ptr %jc)
  %is_arr = icmp eq i32 %c0, 91
  br i1 %is_arr, label %arr_start, label %fail
arr_start:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %c1 = call i32 @lml_json_peek_byte(ptr %jc)
  %empty = icmp eq i32 %c1, 93
  br i1 %empty, label %done, label %elem_loop
elem_loop:
  %count = phi i32 [ 0, %arr_start ], [ %count_n, %elem_comma ]
  call void @lml_json_skip_ws(ptr %jc)
  %ec = call i32 @lml_json_peek_byte(ptr %jc)
  %is_obj = icmp eq i32 %ec, 123
  br i1 %is_obj, label %obj_init, label %fail
obj_init:
  call void @lml_json_advance_byte(ptr %jc)
  store i8 0, ptr %code, align 1
  store i8 0, ptr %name, align 1
  store i32 0, ptr %usable, align 4
  call void @lml_json_skip_ws(ptr %jc)
  %oc0 = call i32 @lml_json_peek_byte(ptr %jc)
  %oemp = icmp eq i32 %oc0, 125
  br i1 %oemp, label %obj_done, label %field_loop
field_loop:
  %ok_k = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %key, i32 64, i32 0)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %f_colon
f_colon:
  call void @lml_json_skip_ws(ptr %jc)
  %col = call i32 @lml_json_peek_byte(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %f_val, label %fail
f_val:
  call void @lml_json_advance_byte(ptr %jc)
  %is_l = call i32 @lml_str_eq(ptr %key, ptr @s_k_lang)
  %m_l = icmp ne i32 %is_l, 0
  br i1 %m_l, label %v_lang, label %chk_n
v_lang:
  %ok_l = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %code, i32 16, i32 1)
  %lf = icmp eq i32 %ok_l, 0
  br i1 %lf, label %fail, label %f_next
chk_n:
  %is_n = call i32 @lml_str_eq(ptr %key, ptr @s_k_name)
  %m_n = icmp ne i32 %is_n, 0
  br i1 %m_n, label %v_name, label %chk_u
v_name:
  %ok_n = call i32 @json_read_str_into(ptr %jc, ptr %scratch, ptr %name, i32 64)
  %nf = icmp eq i32 %ok_n, 0
  br i1 %nf, label %fail, label %f_next
chk_u:
  %is_u = call i32 @lml_str_eq(ptr %key, ptr @s_k_usable)
  %m_u = icmp ne i32 %is_u, 0
  br i1 %m_u, label %v_usable, label %v_skip
v_usable:
  %ok_u = call i32 @lml_json_parse_bool(ptr %jc, ptr %usable)
  %uf = icmp eq i32 %ok_u, 0
  br i1 %uf, label %fail, label %f_next
v_skip:
  %ok_s = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %sf = icmp eq i32 %ok_s, 0
  br i1 %sf, label %fail, label %f_next
f_next:
  call void @lml_json_skip_ws(ptr %jc)
  %fsep = call i32 @lml_json_peek_byte(ptr %jc)
  %fis_c = icmp eq i32 %fsep, 44
  br i1 %fis_c, label %f_comma, label %f_close
f_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %field_loop
f_close:
  %fis_rb = icmp eq i32 %fsep, 125
  br i1 %fis_rb, label %obj_done, label %fail
obj_done:
  call void @lml_json_advance_byte(ptr %jc)
  %uval = load i32, ptr %usable, align 4
  %u_ok = icmp ne i32 %uval, 0
  %has_out = icmp ne ptr %out_langs, null
  %room0 = icmp slt i32 %count, %max_langs
  %room = and i1 %has_out, %room0
  %keep = and i1 %u_ok, %room
  br i1 %keep, label %try_store, label %elem_after
try_store:
  call void @lml_str_trim_inplace(ptr %name)
  %clen = call i32 @lml_str_len(ptr %code)
  %nlen = call i32 @lml_str_len(ptr %name)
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
  %r1 = call i32 @lml_str_copy(ptr %sc, i32 16, ptr %code)
  %r2 = call i32 @lml_str_copy(ptr %sn, i32 64, ptr %name)
  %count_inc = add i32 %count, 1
  br label %elem_after
elem_after:
  %count_n = phi i32 [ %count, %obj_done ], [ %count, %try_store ], [ %count_inc, %do_store ]
  call void @lml_json_skip_ws(ptr %jc)
  %esep = call i32 @lml_json_peek_byte(ptr %jc)
  %eis_c = icmp eq i32 %esep, 44
  br i1 %eis_c, label %elem_comma, label %elem_close
elem_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %elem_loop
elem_close:
  %eis_rb = icmp eq i32 %esep, 93
  br i1 %eis_rb, label %done, label %fail
done:
  %ret_cnt = phi i32 [ 0, %arr_start ], [ %count_n, %elem_close ]
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %eof = call i32 @lml_json_peek_byte(ptr %jc)
  %at_eof = icmp eq i32 %eof, -1
  br i1 %at_eof, label %ret_ok, label %fail
ret_ok:
  call void @lml_buf_free(ptr %scratch)
  ret i32 %ret_cnt
fail:
  call void @lml_buf_free(ptr %scratch)
  ret i32 -1
}

define dso_local i32 @json_parse_error_message(ptr %json, i32 %len, ptr %out_u8, i32 %out_cap) nounwind {
entry:
  %jc = alloca %struct.JsonCursor, align 8
  %key = alloca [64 x i8], align 1
  %b = alloca %struct.ByteBuf, align 8
  %ok_p = icmp ne ptr %out_u8, null
  %ok_c = icmp sgt i32 %out_cap, 0
  %ok_cap = and i1 %ok_p, %ok_c
  br i1 %ok_cap, label %zero0, label %ret0
zero0:
  store i8 0, ptr %out_u8, align 1
  call void @lml_buf_init(ptr %b)
  call void @lml_json_init(ptr %jc, ptr %json, i32 %len)
  call void @lml_json_skip_ws(ptr %jc)
  %c0 = call i32 @lml_json_peek_byte(ptr %jc)
  %is_obj = icmp eq i32 %c0, 123
  br i1 %is_obj, label %start, label %cleanup0
start:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %c1 = call i32 @lml_json_peek_byte(ptr %jc)
  %emp = icmp eq i32 %c1, 125
  br i1 %emp, label %cleanup0, label %loop
loop:
  %ok_k = call i32 @json_read_strict_into(ptr %jc, ptr %b, ptr %key, i32 64, i32 0)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %cleanup0, label %colon
colon:
  call void @lml_json_skip_ws(ptr %jc)
  %col = call i32 @lml_json_peek_byte(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %val, label %cleanup0
val:
  call void @lml_json_advance_byte(ptr %jc)
  %is_m = call i32 @lml_str_eq(ptr %key, ptr @s_k_message)
  %m = icmp ne i32 %is_m, 0
  br i1 %m, label %parse_m, label %skip_v
parse_m:
  call void @lml_buf_clear(ptr %b)
  %ok_m = call i32 @lml_json_parse_string_append_to_buf(ptr %jc, ptr %b)
  %mf = icmp eq i32 %ok_m, 0
  br i1 %mf, label %cleanup0, label %truncate
skip_v:
  %ok_s = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %sf = icmp eq i32 %ok_s, 0
  br i1 %sf, label %cleanup0, label %next
next:
  call void @lml_json_skip_ws(ptr %jc)
  %sep = call i32 @lml_json_peek_byte(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %comma, label %cleanup0
comma:
  call void @lml_json_advance_byte(ptr %jc)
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
  br label %utf8_back
utf8_back:
  %fbi = phi i32 [ %bi, %tdone ], [ %fbi_dec, %utf8_dec ]
  %in_range = icmp slt i32 %fbi, %blen
  %pos_ok = icmp sgt i32 %fbi, 0
  %chk_cont = and i1 %in_range, %pos_ok
  br i1 %chk_cont, label %utf8_chk, label %tfinish
utf8_chk:
  %u64 = sext i32 %fbi to i64
  %up = getelementptr i8, ptr %data, i64 %u64
  %ub = load i8, ptr %up, align 1
  %um = and i8 %ub, -64
  %u_is_cont = icmp eq i8 %um, -128
  br i1 %u_is_cont, label %utf8_dec, label %tfinish
utf8_dec:
  %fbi_dec = sub i32 %fbi, 1
  br label %utf8_back
tfinish:
  %fidx = sext i32 %fbi to i64
  %fp = getelementptr i8, ptr %out_u8, i64 %fidx
  store i8 0, ptr %fp, align 1
  call void @lml_buf_free(ptr %b)
  ret i32 %fbi
cleanup0:
  call void @lml_buf_free(ptr %b)
  br label %ret0
ret0:
  ret i32 0
}

; ============================================================================
; Preferences Parse / Migrate / Serialize / Atomic File I/O
; ============================================================================

define dso_local void @prefs_init_default(ptr %prefs) nounwind {
  %z = call ptr @memset(ptr %prefs, i32 0, i64 108)
  %p_free = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  store i32 1, ptr %p_free, align 4
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5
  store i32 0, ptr %p_tcnt, align 4
  ret void
}

define dso_local void @prefs_push_suggested_unique(ptr %prefs, ptr %code) noinline nounwind {
entry:
  %tmp = alloca [16 x i8], align 1
  %n = call i32 @lml_str_copy(ptr %tmp, i32 16, ptr %code)
  call void @lml_str_trim_inplace(ptr %tmp)
  %tlen = call i32 @lml_str_len(ptr %tmp)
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
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %slot, ptr %tmp)
  %found = icmp ne i32 %eq, 0
  br i1 %found, label %done, label %loop_next
loop_next:
  %i1 = add i32 %i, 1
  br label %loop
append:
  %dst = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2, i32 %cnt
  %c = call i32 @lml_str_copy(ptr %dst, i32 16, ptr %tmp)
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr %p_cnt, align 4
  br label %done
done:
  ret void
}

define dso_local i32 @settings_parse_json(ptr %json, i32 %len, ptr %prefs) nounwind {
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
  %scratch = alloca %struct.ByteBuf, align 8
  call void @lml_buf_init(ptr %scratch)
  store i32 0, ptr %has_auto, align 4
  store i32 0, ptr %auto_val, align 4
  store i8 0, ptr %leg_target, align 1
  store i8 0, ptr %leg_pref, align 1
  store i8 0, ptr %leg_sec, align 1

  call void @prefs_init_default(ptr %prefs)
  %has_p = icmp ne ptr %json, null
  %has_3 = icmp sge i32 %len, 3
  %chk_bom = and i1 %has_p, %has_3
  br i1 %chk_bom, label %bom_test, label %init_jc
bom_test:
  %b0 = load i8, ptr %json, align 1
  %p1 = getelementptr i8, ptr %json, i64 1
  %b1 = load i8, ptr %p1, align 1
  %p2 = getelementptr i8, ptr %json, i64 2
  %b2 = load i8, ptr %p2, align 1
  %m0 = icmp eq i8 %b0, -17
  %m1 = icmp eq i8 %b1, -69
  %m2 = icmp eq i8 %b2, -65
  %m01 = and i1 %m0, %m1
  %is_bom = and i1 %m01, %m2
  %j_bom = getelementptr i8, ptr %json, i64 3
  %l_bom = sub i32 %len, 3
  %j_use = select i1 %is_bom, ptr %j_bom, ptr %json
  %l_use = select i1 %is_bom, i32 %l_bom, i32 %len
  br label %init_jc
init_jc:
  %j_in = phi ptr [ %json, %entry ], [ %j_use, %bom_test ]
  %l_in = phi i32 [ %len, %entry ], [ %l_use, %bom_test ]
  call void @lml_json_init(ptr %jc, ptr %j_in, i32 %l_in)
  call void @lml_json_skip_ws(ptr %jc)
  %c0 = call i32 @lml_json_peek_byte(ptr %jc)
  %is_obj = icmp eq i32 %c0, 123
  br i1 %is_obj, label %start, label %fail
start:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %c1 = call i32 @lml_json_peek_byte(ptr %jc)
  %emp = icmp eq i32 %c1, 125
  br i1 %emp, label %close_eof, label %loop
loop:
  %ok_k = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %key, i32 64, i32 0)
  %kf = icmp eq i32 %ok_k, 0
  br i1 %kf, label %fail, label %colon
colon:
  call void @lml_json_skip_ws(ptr %jc)
  %col = call i32 @lml_json_peek_byte(ptr %jc)
  %is_col = icmp eq i32 %col, 58
  br i1 %is_col, label %dispatch, label %fail
dispatch:
  call void @lml_json_advance_byte(ptr %jc)
  %m_free = call i32 @lml_str_eq(ptr %key, ptr @s_k_use_free)
  %b_free = icmp ne i32 %m_free, 0
  br i1 %b_free, label %v_free, label %chk_sug
v_free:
  %ok_f = call i32 @lml_json_parse_bool(ptr %jc, ptr %bval)
  %ff = icmp eq i32 %ok_f, 0
  br i1 %ff, label %fail, label %set_free
set_free:
  %fv = load i32, ptr %bval, align 4
  %pf = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  store i32 %fv, ptr %pf, align 4
  br label %next

chk_sug:
  %m_sug = call i32 @lml_str_eq(ptr %key, ptr @s_k_suggested)
  %b_sug = icmp ne i32 %m_sug, 0
  br i1 %b_sug, label %v_sug, label %chk_tgt
v_sug:
  call void @lml_json_skip_ws(ptr %jc)
  %sc = call i32 @lml_json_peek_byte(ptr %jc)
  %s_null = icmp eq i32 %sc, 110
  br i1 %s_null, label %v_skip, label %v_sug_arr
v_sug_arr:
  %is_sa = icmp eq i32 %sc, 91
  br i1 %is_sa, label %sug_arr, label %fail
sug_arr:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %sc1 = call i32 @lml_json_peek_byte(ptr %jc)
  %sa_e = icmp eq i32 %sc1, 93
  br i1 %sa_e, label %sug_end, label %sug_loop
sug_loop:
  %ok_se = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %code, i32 16, i32 1)
  %sef = icmp eq i32 %ok_se, 0
  br i1 %sef, label %fail, label %sug_push
sug_push:
  call void @prefs_push_suggested_unique(ptr %prefs, ptr %code)
  call void @lml_json_skip_ws(ptr %jc)
  %ssep = call i32 @lml_json_peek_byte(ptr %jc)
  %sis_c = icmp eq i32 %ssep, 44
  br i1 %sis_c, label %sug_comma, label %sug_close
sug_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %sug_loop
sug_close:
  %sis_rb = icmp eq i32 %ssep, 93
  br i1 %sis_rb, label %sug_end, label %fail
sug_end:
  call void @lml_json_advance_byte(ptr %jc)
  br label %next

chk_tgt:
  %m_tgt = call i32 @lml_str_eq(ptr %key, ptr @s_k_targets)
  %b_tgt = icmp ne i32 %m_tgt, 0
  br i1 %b_tgt, label %v_tgt, label %chk_if
v_tgt:
  call void @lml_json_skip_ws(ptr %jc)
  %tc = call i32 @lml_json_peek_byte(ptr %jc)
  %t_null = icmp eq i32 %tc, 110
  br i1 %t_null, label %v_skip, label %v_tgt_arr
v_tgt_arr:
  %is_ta = icmp eq i32 %tc, 91
  br i1 %is_ta, label %tgt_arr, label %fail
tgt_arr:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %tc1 = call i32 @lml_json_peek_byte(ptr %jc)
  %ta_e = icmp eq i32 %tc1, 93
  br i1 %ta_e, label %tgt_end, label %tgt_loop
tgt_loop:
  call void @lml_json_skip_ws(ptr %jc)
  %to = call i32 @lml_json_peek_byte(ptr %jc)
  %is_to = icmp eq i32 %to, 123
  br i1 %is_to, label %tgt_obj, label %fail
tgt_obj:
  call void @lml_json_advance_byte(ptr %jc)
  store i8 0, ptr %code, align 1
  store i8 0, ptr %name, align 1
  call void @lml_json_skip_ws(ptr %jc)
  %to0 = call i32 @lml_json_peek_byte(ptr %jc)
  %to_e = icmp eq i32 %to0, 125
  br i1 %to_e, label %tgt_obj_done, label %tgt_floop
tgt_floop:
  %ok_tk = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %val, i32 64, i32 0)
  %tkf = icmp eq i32 %ok_tk, 0
  br i1 %tkf, label %fail, label %tgt_fcol
tgt_fcol:
  call void @lml_json_skip_ws(ptr %jc)
  %tcol = call i32 @lml_json_peek_byte(ptr %jc)
  %tis_col = icmp eq i32 %tcol, 58
  br i1 %tis_col, label %tgt_fval, label %fail
tgt_fval:
  call void @lml_json_advance_byte(ptr %jc)
  %is_tc = call i32 @lml_str_eq(ptr %val, ptr @s_k_code)
  %btc = icmp ne i32 %is_tc, 0
  br i1 %btc, label %tf_code, label %tf_chk_n
tf_code:
  %ok_tc = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %code, i32 16, i32 1)
  %tcf = icmp eq i32 %ok_tc, 0
  br i1 %tcf, label %fail, label %tgt_fnext
tf_chk_n:
  %is_tn = call i32 @lml_str_eq(ptr %val, ptr @s_k_name)
  %btn = icmp ne i32 %is_tn, 0
  br i1 %btn, label %tf_name, label %tf_skip
tf_name:
  %ok_tn = call i32 @json_read_str_into(ptr %jc, ptr %scratch, ptr %name, i32 64)
  %tnf = icmp eq i32 %ok_tn, 0
  br i1 %tnf, label %fail, label %tgt_fnext
tf_skip:
  %ok_ts = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %tsf = icmp eq i32 %ok_ts, 0
  br i1 %tsf, label %fail, label %tgt_fnext
tgt_fnext:
  call void @lml_json_skip_ws(ptr %jc)
  %tfsep = call i32 @lml_json_peek_byte(ptr %jc)
  %tf_c = icmp eq i32 %tfsep, 44
  br i1 %tf_c, label %tgt_fcomma, label %tgt_fclose
tgt_fcomma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %tgt_floop
tgt_fclose:
  %tf_rb = icmp eq i32 %tfsep, 125
  br i1 %tf_rb, label %tgt_obj_done, label %fail
tgt_obj_done:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_str_trim_inplace(ptr %name)
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5
  %tcnt = load i32, ptr %p_tcnt, align 4
  %cl = call i32 @lml_str_len(ptr %code)
  %nl = call i32 @lml_str_len(ptr %name)
  %t_room = icmp slt i32 %tcnt, 256
  %t_cp = icmp sgt i32 %cl, 0
  %t_np = icmp sgt i32 %nl, 0
  %t_ne = and i1 %t_cp, %t_np
  %tcan = and i1 %t_room, %t_ne
  br i1 %tcan, label %tgt_store, label %tgt_next
tgt_store:
  %tslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 4, i32 %tcnt
  %tz = call ptr @memset(ptr %tslot, i32 0, i64 208)
  %ts0 = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 0
  %ts1 = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 1
  %r1 = call i32 @lml_str_copy(ptr %ts0, i32 16, ptr %code)
  %r2 = call i32 @lml_str_copy(ptr %ts1, i32 64, ptr %name)
  %tcnt1 = add i32 %tcnt, 1
  store i32 %tcnt1, ptr %p_tcnt, align 4
  br label %tgt_next
tgt_next:
  call void @lml_json_skip_ws(ptr %jc)
  %tsep = call i32 @lml_json_peek_byte(ptr %jc)
  %t_c = icmp eq i32 %tsep, 44
  br i1 %t_c, label %tgt_comma, label %tgt_close
tgt_comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %tgt_loop
tgt_close:
  %t_rb = icmp eq i32 %tsep, 93
  br i1 %t_rb, label %tgt_end, label %fail
tgt_end:
  call void @lml_json_advance_byte(ptr %jc)
  br label %next

chk_if:
  %m_if = call i32 @lml_str_eq(ptr %key, ptr @s_k_iface)
  %b_if = icmp ne i32 %m_if, 0
  br i1 %b_if, label %v_if, label %chk_leg_auto
v_if:
  call void @lml_json_skip_ws(ptr %jc)
  %ifc = call i32 @lml_json_peek_byte(ptr %jc)
  %if_is_null = icmp eq i32 %ifc, 110
  br i1 %if_is_null, label %v_if_null, label %v_if_str
v_if_null:
  %ok_ifn = call i32 @lml_json_match_literal(ptr %jc, ptr @s_null)
  %ifnf = icmp eq i32 %ok_ifn, 0
  br i1 %ifnf, label %fail, label %set_if_auto
set_if_auto:
  %pif0 = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  store i32 0, ptr %pif0, align 4
  br label %next
v_if_str:
  %ok_if = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %val, i32 64, i32 0)
  %iff = icmp eq i32 %ok_if, 0
  br i1 %iff, label %fail, label %set_if
set_if:
  %is_en = call i32 @lml_str_eq_ascii_icase(ptr %val, ptr @s_v_en)
  %is_ko = call i32 @lml_str_eq_ascii_icase(ptr %val, ptr @s_v_ko)
  %b_ko = icmp ne i32 %is_ko, 0
  %b_en = icmp ne i32 %is_en, 0
  %iv1 = select i1 %b_ko, i32 2, i32 0
  %iv = select i1 %b_en, i32 1, i32 %iv1
  %pif = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  store i32 %iv, ptr %pif, align 4
  br label %next

chk_leg_auto:
  %m_la = call i32 @lml_str_eq(ptr %key, ptr @s_k_auto_target)
  %b_la = icmp ne i32 %m_la, 0
  br i1 %b_la, label %v_la, label %chk_leg_tc
v_la:
  call void @lml_json_skip_ws(ptr %jc)
  %lac = call i32 @lml_json_peek_byte(ptr %jc)
  %la_n = icmp eq i32 %lac, 110
  br i1 %la_n, label %v_skip, label %v_la_b
v_la_b:
  %ok_la = call i32 @lml_json_parse_bool(ptr %jc, ptr %auto_val)
  %laf = icmp eq i32 %ok_la, 0
  br i1 %laf, label %fail, label %set_la
set_la:
  store i32 1, ptr %has_auto, align 4
  br label %next

chk_leg_tc:
  %m_ltc = call i32 @lml_str_eq(ptr %key, ptr @s_k_target_code)
  %b_ltc = icmp ne i32 %m_ltc, 0
  br i1 %b_ltc, label %v_ltc, label %chk_leg_pc
v_ltc:
  call void @lml_json_skip_ws(ptr %jc)
  %ltcc = call i32 @lml_json_peek_byte(ptr %jc)
  %ltc_n = icmp eq i32 %ltcc, 110
  br i1 %ltc_n, label %v_skip, label %v_ltc_s
v_ltc_s:
  %ok_ltc = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %leg_target, i32 16, i32 1)
  %ltcf = icmp eq i32 %ok_ltc, 0
  br i1 %ltcf, label %fail, label %next

chk_leg_pc:
  %m_lpc = call i32 @lml_str_eq(ptr %key, ptr @s_k_pref_code)
  %b_lpc = icmp ne i32 %m_lpc, 0
  br i1 %b_lpc, label %v_lpc, label %chk_leg_sc
v_lpc:
  call void @lml_json_skip_ws(ptr %jc)
  %lpcc = call i32 @lml_json_peek_byte(ptr %jc)
  %lpc_n = icmp eq i32 %lpcc, 110
  br i1 %lpc_n, label %v_skip, label %v_lpc_s
v_lpc_s:
  %ok_lpc = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %leg_pref, i32 16, i32 1)
  %lpcf = icmp eq i32 %ok_lpc, 0
  br i1 %lpcf, label %fail, label %next

chk_leg_sc:
  %m_lsc = call i32 @lml_str_eq(ptr %key, ptr @s_k_sec_code)
  %b_lsc = icmp ne i32 %m_lsc, 0
  br i1 %b_lsc, label %v_lsc, label %v_skip
v_lsc:
  call void @lml_json_skip_ws(ptr %jc)
  %lscc = call i32 @lml_json_peek_byte(ptr %jc)
  %lsc_n = icmp eq i32 %lscc, 110
  br i1 %lsc_n, label %v_skip, label %v_lsc_s
v_lsc_s:
  %ok_lsc = call i32 @json_read_strict_into(ptr %jc, ptr %scratch, ptr %leg_sec, i32 16, i32 1)
  %lscf = icmp eq i32 %ok_lsc, 0
  br i1 %lscf, label %fail, label %next

v_skip:
  %ok_sk = call i32 @lml_json_skip_value(ptr %jc, i32 0)
  %skf = icmp eq i32 %ok_sk, 0
  br i1 %skf, label %fail, label %next

next:
  call void @lml_json_skip_ws(ptr %jc)
  %sep = call i32 @lml_json_peek_byte(ptr %jc)
  %is_c = icmp eq i32 %sep, 44
  br i1 %is_c, label %comma, label %close
comma:
  call void @lml_json_advance_byte(ptr %jc)
  br label %loop
close:
  %is_rb = icmp eq i32 %sep, 125
  br i1 %is_rb, label %close_eof, label %fail
close_eof:
  call void @lml_json_advance_byte(ptr %jc)
  call void @lml_json_skip_ws(ptr %jc)
  %eof = call i32 @lml_json_peek_byte(ptr %jc)
  %at_eof = icmp eq i32 %eof, -1
  br i1 %at_eof, label %migrate, label %fail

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
  call void @lml_buf_free(ptr %scratch)
  ret i32 1
fail:
  call void @lml_buf_free(ptr %scratch)
  call void @prefs_init_default(ptr %prefs)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_ko)
  call void @prefs_push_suggested_unique(ptr %prefs, ptr @s_def_enus)
  ret i32 0
}

define dso_local i32 @settings_serialize_json(ptr %prefs, ptr %out_buf) nounwind {
entry:
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5
  %tcnt0 = load i32, ptr %p_tcnt, align 4
  %t_neg = icmp slt i32 %tcnt0, 0
  %t_hi = icmp sgt i32 %tcnt0, 256
  %t_cl1 = select i1 %t_neg, i32 0, i32 %tcnt0
  %tcnt = select i1 %t_hi, i32 256, i32 %t_cl1
  %est_t = mul i32 %tcnt, 80
  %est = add i32 %est_t, 256
  %rok = call i32 @lml_buf_reserve_additional(ptr %out_buf, i32 %est)
  %rf = icmp eq i32 %rok, 0
  br i1 %rf, label %fail, label %hdr

hdr:
  %p_free = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  %free_v = load i32, ptr %p_free, align 4
  %ok0 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_set_h1)
  %is_f = icmp ne i32 %free_v, 0
  %bstr = select i1 %is_f, ptr @s_true, ptr @s_false
  %ok1 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr %bstr)
  %ok2 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_set_h2)
  %ok01 = and i32 %ok0, %ok1
  %ok012 = and i32 %ok01, %ok2
  %hdr_f = icmp eq i32 %ok012, 0
  br i1 %hdr_f, label %fail, label %sug_chk

sug_chk:
  %p_scnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 3
  %scnt0 = load i32, ptr %p_scnt, align 4
  %s_neg = icmp slt i32 %scnt0, 0
  %s_hi = icmp sgt i32 %scnt0, 6
  %s_cl1 = select i1 %s_neg, i32 0, i32 %scnt0
  %scnt = select i1 %s_hi, i32 6, i32 %s_cl1
  %has_s = icmp sgt i32 %scnt, 0
  br i1 %has_s, label %sug_loop, label %sug_empty
sug_loop:
  %si = phi i32 [ 0, %sug_chk ], [ %si1, %sug_next ]
  %gt0 = icmp sgt i32 %si, 0
  br i1 %gt0, label %sug_comma, label %sug_item
sug_comma:
  %sc_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_comma)
  %sc_f = icmp eq i32 %sc_ok, 0
  br i1 %sc_f, label %fail, label %sug_item
sug_item:
  %sn_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_nl4)
  %sslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2, i32 %si
  %slen = call i32 @lml_str_len(ptr %sslot)
  %se_ok = call i32 @lml_json_append_escaped_string(ptr %out_buf, ptr %sslot, i32 %slen)
  %s_both = and i32 %sn_ok, %se_ok
  %s_f = icmp eq i32 %s_both, 0
  br i1 %s_f, label %fail, label %sug_next
sug_next:
  %si1 = add i32 %si, 1
  %smore = icmp slt i32 %si1, %scnt
  br i1 %smore, label %sug_loop, label %sug_close
sug_close:
  %sr_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_nl2_rb)
  %sr_f = icmp eq i32 %sr_ok, 0
  br i1 %sr_f, label %fail, label %targets
sug_empty:
  %sre_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_rbracket)
  %sre_f = icmp eq i32 %sre_ok, 0
  br i1 %sre_f, label %fail, label %targets

targets:
  %ok3 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_set_h3)
  %ok3_f = icmp eq i32 %ok3, 0
  br i1 %ok3_f, label %fail, label %t_chk
t_chk:
  %has_t = icmp sgt i32 %tcnt, 0
  br i1 %has_t, label %t_loop, label %t_empty
t_loop:
  %ti = phi i32 [ 0, %t_chk ], [ %ti1, %t_next ]
  %tgt0 = icmp sgt i32 %ti, 0
  br i1 %tgt0, label %t_comma, label %t_item
t_comma:
  %tc_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_comma)
  %tc_f = icmp eq i32 %tc_ok, 0
  br i1 %tc_f, label %fail, label %t_item
t_item:
  %tp1 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_lang_p1)
  %tslot = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 4, i32 %ti
  %tc_ptr = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 0
  %tn_ptr = getelementptr %struct.LangEntry, ptr %tslot, i32 0, i32 1
  %tclen = call i32 @lml_str_len(ptr %tc_ptr)
  %tnlen = call i32 @lml_str_len(ptr %tn_ptr)
  %te1 = call i32 @lml_json_append_escaped_string(ptr %out_buf, ptr %tc_ptr, i32 %tclen)
  %tp2 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_lang_p2)
  %te2 = call i32 @lml_json_append_escaped_string(ptr %out_buf, ptr %tn_ptr, i32 %tnlen)
  %tp3 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_lang_p3)
  %ta = and i32 %tp1, %te1
  %tb = and i32 %tp2, %te2
  %tab = and i32 %ta, %tb
  %t_all = and i32 %tab, %tp3
  %t_f = icmp eq i32 %t_all, 0
  br i1 %t_f, label %fail, label %t_next
t_next:
  %ti1 = add i32 %ti, 1
  %tmore = icmp slt i32 %ti1, %tcnt
  br i1 %tmore, label %t_loop, label %t_close
t_close:
  %tr_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_nl2_rb)
  %tr_f = icmp eq i32 %tr_ok, 0
  br i1 %tr_f, label %fail, label %iface
t_empty:
  %tre_ok = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_rbracket)
  %tre_f = icmp eq i32 %tre_ok, 0
  br i1 %tre_f, label %fail, label %iface

iface:
  %ok4 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_set_h4)
  %p_if = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  %ifv = load i32, ptr %p_if, align 4
  %is_en = icmp eq i32 %ifv, 1
  %is_ko = icmp eq i32 %ifv, 2
  %if_s1 = select i1 %is_ko, ptr @s_v_ko, ptr @s_v_auto
  %if_s = select i1 %is_en, ptr @s_v_en, ptr %if_s1
  %if_len = call i32 @lml_str_len(ptr %if_s)
  %ok5 = call i32 @lml_json_append_escaped_string(ptr %out_buf, ptr %if_s, i32 %if_len)
  %ok6 = call i32 @lml_buf_push_cstr(ptr %out_buf, ptr @s_set_end)
  %ok45 = and i32 %ok4, %ok5
  %r = and i32 %ok45, %ok6
  ret i32 %r
fail:
  ret i32 0
}


; ============================================================================
; API Key Validation & Windows Credential Manager
; ============================================================================

define dso_local i32 @settings_is_valid_api_key(ptr %utf8) nounwind {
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

