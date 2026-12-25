; state_placement.ll -- Pure domain state (AppState), target language
; preparation/dedupe/sorting/fallback/search, translation cache, and
; window placement / menu fitting math.

%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.CodeNamePair = type { ptr, ptr }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.CacheEntry = type { [16 x i8], ptr }

@g_fallback_langs = external constant [20 x %struct.CodeNamePair]
@g_fallback_langs_count = external constant i32

declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare void @lml_free(ptr)
declare float @lml_fmax(float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_round_f32_to_i32_saturating(float)
declare i8 @lml_ascii_lower(i8)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq_ascii_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_eq(ptr, ptr)
declare i32 @lml_wstr_cmp(ptr, ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_find_bmp_icase(ptr, ptr)
declare void @lml_wstr_trim_inplace(ptr)
declare i32 @lml_utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare ptr @lang_korean_name_w(ptr)

; ============================================================================
; AppState Globals (UI thread owned)
; ============================================================================

@g_api_key = dso_local global [256 x i8] zeroinitializer, align 1
@g_use_free_api = dso_local global i32 1, align 4
@g_ui_lang = dso_local global i32 0, align 4
@g_iface_lang = dso_local global i32 0, align 4
@g_languages = dso_local global [256 x %struct.LangEntry] zeroinitializer, align 2
@g_language_count = dso_local global i32 0, align 4
@g_suggested = dso_local global [6 x [16 x i8]] zeroinitializer, align 1
@g_suggested_count = dso_local global i32 0, align 4

@g_source_text_w = dso_local global ptr null, align 8
@g_source_window = dso_local global ptr null, align 8
@g_cache = dso_local global [32 x %struct.CacheEntry] zeroinitializer, align 8
@g_cache_count = dso_local global i32 0, align 4

@g_last_anchor = dso_local global %struct.PopupAnchor zeroinitializer, align 4
@g_startup_msg_w = dso_local global [256 x i16] zeroinitializer, align 2

@s_ko_def = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@s_enus_def = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
@s_en_fam = private unnamed_addr constant [3 x i8] c"en\00", align 1
@s_de_code = private unnamed_addr constant [3 x i8] c"DE\00", align 1
@s_engb_code = private unnamed_addr constant [6 x i8] c"EN-GB\00", align 1

; ============================================================================
; Language Helpers
; ============================================================================

define dso_local void @lang_family(ptr %code, ptr %out, i32 %cap) nounwind {
entry:
  %bad = icmp sle i32 %cap, 0
  br i1 %bad, label %done, label %chk
chk:
  %is_null = icmp eq ptr %code, null
  br i1 %is_null, label %nul0, label %loop
nul0:
  store i8 0, ptr %out, align 1
  ret void
loop:
  %i = phi i32 [ 0, %chk ], [ %i1, %store ]
  %max = sub i32 %cap, 1
  %at_max = icmp sge i32 %i, %max
  br i1 %at_max, label %finish, label %read
read:
  %idx = zext i32 %i to i64
  %sp = getelementptr i8, ptr %code, i64 %idx
  %c = load i8, ptr %sp, align 1
  %is_end = icmp eq i8 %c, 0
  %is_dash = icmp eq i8 %c, 45
  %stop = or i1 %is_end, %is_dash
  br i1 %stop, label %finish, label %store
store:
  %lo = call i8 @lml_ascii_lower(i8 %c)
  %dp = getelementptr i8, ptr %out, i64 %idx
  store i8 %lo, ptr %dp, align 1
  %i1 = add i32 %i, 1
  br label %loop
finish:
  %fidx = zext i32 %i to i64
  %fp = getelementptr i8, ptr %out, i64 %fidx
  store i8 0, ptr %fp, align 1
  br label %done
done:
  ret void
}

define dso_local i32 @lang_same_family(ptr %left, ptr %right) nounwind {
entry:
  %fl = alloca [16 x i8], align 1
  %fr = alloca [16 x i8], align 1
  call void @lang_family(ptr %left, ptr %fl, i32 16)
  call void @lang_family(ptr %right, ptr %fr, i32 16)
  %b0 = load i8, ptr %fl, align 1
  %empty = icmp eq i8 %b0, 0
  br i1 %empty, label %ret0, label %cmp
cmp:
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %fl, ptr %fr)
  ret i32 %eq
ret0:
  ret i32 0
}

define dso_local void @lang_populate_display(ptr %entry_p, i32 %ui_lang) nounwind {
entry:
  %p_code = getelementptr %struct.LangEntry, ptr %entry_p, i32 0, i32 0
  %p_name = getelementptr %struct.LangEntry, ptr %entry_p, i32 0, i32 1
  %p_disp = getelementptr %struct.LangEntry, ptr %entry_p, i32 0, i32 2
  %is_ko = icmp ne i32 %ui_lang, 0
  br i1 %is_ko, label %try_ko, label %use_en
try_ko:
  %ko = call ptr @lang_korean_name_w(ptr %p_code)
  %found = icmp ne ptr %ko, null
  br i1 %found, label %copy_ko, label %use_en
copy_ko:
  %n1 = call i32 @lml_wstr_copy(ptr %p_disp, i32 64, ptr %ko)
  ret void
use_en:
  %elen = call i32 @lml_str_len(ptr %p_name)
  %n2 = call i32 @lml_utf8_to_utf16_buf(ptr %p_name, i32 %elen, ptr %p_disp, i32 64)
  ret void
}

define dso_local i32 @lang_prepare(ptr %list, i32 %count, i32 %ui_lang) nounwind {
entry:
  %tmp = alloca %struct.LangEntry, align 2
  %empty = icmp sle i32 %count, 0
  br i1 %empty, label %ret0, label %pop_loop
ret0:
  ret i32 0

pop_loop:
  %pi = phi i32 [ 0, %entry ], [ %pi1, %pop_loop ]
  %pidx = sext i32 %pi to i64
  %ep = getelementptr %struct.LangEntry, ptr %list, i64 %pidx
  call void @lang_populate_display(ptr %ep, i32 %ui_lang)
  %pi1 = add i32 %pi, 1
  %pmore = icmp slt i32 %pi1, %count
  br i1 %pmore, label %pop_loop, label %dedupe_init

dedupe_init:
  br label %d_outer
d_outer:
  %di = phi i32 [ 0, %dedupe_init ], [ %di1, %d_next ]
  %kept = phi i32 [ 0, %dedupe_init ], [ %kept_n, %d_next ]
  %d_done = icmp sge i32 %di, %count
  br i1 %d_done, label %sort_init, label %d_inner_start
d_inner_start:
  %didx = sext i32 %di to i64
  %cur = getelementptr %struct.LangEntry, ptr %list, i64 %didx
  %cur_disp = getelementptr %struct.LangEntry, ptr %cur, i32 0, i32 2
  br label %d_inner
d_inner:
  %dj = phi i32 [ 0, %d_inner_start ], [ %dj1, %d_inner_next ]
  %not_found = icmp sge i32 %dj, %kept
  br i1 %not_found, label %d_push, label %d_cmp
d_cmp:
  %djidx = sext i32 %dj to i64
  %ex = getelementptr %struct.LangEntry, ptr %list, i64 %djidx
  %ex_disp = getelementptr %struct.LangEntry, ptr %ex, i32 0, i32 2
  %same = call i32 @lml_wstr_eq(ptr %ex_disp, ptr %cur_disp)
  %is_same = icmp ne i32 %same, 0
  br i1 %is_same, label %d_dup, label %d_inner_next
d_inner_next:
  %dj1 = add i32 %dj, 1
  br label %d_inner
d_dup:
  %c_code = getelementptr %struct.LangEntry, ptr %cur, i32 0, i32 0
  %e_code = getelementptr %struct.LangEntry, ptr %ex, i32 0, i32 0
  %clen = call i32 @lml_str_len(ptr %c_code)
  %elen = call i32 @lml_str_len(ptr %e_code)
  %shorter = icmp slt i32 %clen, %elen
  br i1 %shorter, label %d_replace, label %d_next_same
d_replace:
  %m1 = call ptr @memcpy(ptr %ex, ptr %cur, i64 208)
  br label %d_next_same
d_next_same:
  br label %d_next
d_push:
  %need_cp = icmp ne i32 %kept, %di
  br i1 %need_cp, label %d_copy, label %d_inc
d_copy:
  %kidx = sext i32 %kept to i64
  %dst = getelementptr %struct.LangEntry, ptr %list, i64 %kidx
  %m2 = call ptr @memcpy(ptr %dst, ptr %cur, i64 208)
  br label %d_inc
d_inc:
  %kept1 = add i32 %kept, 1
  br label %d_next
d_next:
  %kept_n = phi i32 [ %kept, %d_next_same ], [ %kept1, %d_inc ]
  %di1 = add i32 %di, 1
  br label %d_outer

sort_init:
  %le1 = icmp sle i32 %kept, 1
  br i1 %le1, label %done, label %s_outer
s_outer:
  %si = phi i32 [ 1, %sort_init ], [ %si1, %s_placed ]
  %s_end = icmp sge i32 %si, %kept
  br i1 %s_end, label %done, label %s_take
s_take:
  %sidx = sext i32 %si to i64
  %sp = getelementptr %struct.LangEntry, ptr %list, i64 %sidx
  %mc = call ptr @memcpy(ptr %tmp, ptr %sp, i64 208)
  %tmp_disp = getelementptr %struct.LangEntry, ptr %tmp, i32 0, i32 2
  br label %s_inner
s_inner:
  %sj = phi i32 [ %si, %s_take ], [ %sj_prev, %s_shift ]
  %at0 = icmp sle i32 %sj, 0
  br i1 %at0, label %s_place, label %s_cmp
s_cmp:
  %sj_prev = sub i32 %sj, 1
  %p_idx = sext i32 %sj_prev to i64
  %prev_p = getelementptr %struct.LangEntry, ptr %list, i64 %p_idx
  %prev_disp = getelementptr %struct.LangEntry, ptr %prev_p, i32 0, i32 2
  %cmp_r = call i32 @lml_wstr_cmp(ptr %prev_disp, ptr %tmp_disp)
  %gt = icmp sgt i32 %cmp_r, 0
  br i1 %gt, label %s_shift, label %s_place
s_shift:
  %j_idx = sext i32 %sj to i64
  %j_p = getelementptr %struct.LangEntry, ptr %list, i64 %j_idx
  %ms = call ptr @memcpy(ptr %j_p, ptr %prev_p, i64 208)
  br label %s_inner
s_place:
  %pl_idx = sext i32 %sj to i64
  %pl_p = getelementptr %struct.LangEntry, ptr %list, i64 %pl_idx
  %mp = call ptr @memcpy(ptr %pl_p, ptr %tmp, i64 208)
  br label %s_placed
s_placed:
  %si1 = add i32 %si, 1
  br label %s_outer
done:
  ret i32 %kept
}

define dso_local i32 @lang_find_index(ptr %list, i32 %count, ptr %code) nounwind {
entry:
  %bad = icmp sle i32 %count, 0
  br i1 %bad, label %not_found, label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %end = icmp sge i32 %i, %count
  br i1 %end, label %not_found, label %cmp
cmp:
  %idx = sext i32 %i to i64
  %ep = getelementptr %struct.LangEntry, ptr %list, i64 %idx
  %cp = getelementptr %struct.LangEntry, ptr %ep, i32 0, i32 0
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %cp, ptr %code)
  %found_b = icmp ne i32 %eq, 0
  br i1 %found_b, label %found, label %next
next:
  %i1 = add i32 %i, 1
  br label %loop
found:
  ret i32 %i
not_found:
  ret i32 -1
}

; ============================================================================
; AppState Management
; ============================================================================

define internal void @load_fallback_into_state(i32 %ui_lang) nounwind {
entry:
  %n = load i32, ptr @g_fallback_langs_count, align 4
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %loop ]
  %idx = sext i32 %i to i64
  %pair = getelementptr %struct.CodeNamePair, ptr @g_fallback_langs, i64 %idx
  %p0 = getelementptr %struct.CodeNamePair, ptr %pair, i32 0, i32 0
  %p1 = getelementptr %struct.CodeNamePair, ptr %pair, i32 0, i32 1
  %code = load ptr, ptr %p0, align 8
  %name = load ptr, ptr %p1, align 8
  %slot = getelementptr %struct.LangEntry, ptr @g_languages, i64 %idx
  %z = call ptr @memset(ptr %slot, i32 0, i64 208)
  %sc = getelementptr %struct.LangEntry, ptr %slot, i32 0, i32 0
  %sn = getelementptr %struct.LangEntry, ptr %slot, i32 0, i32 1
  %r1 = call i32 @lml_str_copy(ptr %sc, i32 16, ptr %code)
  %r2 = call i32 @lml_str_copy(ptr %sn, i32 64, ptr %name)
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %n
  br i1 %more, label %loop, label %prep
prep:
  %kept = call i32 @lang_prepare(ptr @g_languages, i32 %n, i32 %ui_lang)
  store i32 %kept, ptr @g_language_count, align 4
  ret void
}

define internal void @canonicalize_append_if_known(ptr %dst, ptr %p_cnt, ptr %code) nounwind {
entry:
  %lcnt = load i32, ptr @g_language_count, align 4
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %code)
  %found = icmp sge i32 %idx, 0
  br i1 %found, label %chk_dup, label %done
chk_dup:
  %idx64 = sext i32 %idx to i64
  %canon = getelementptr %struct.LangEntry, ptr @g_languages, i64 %idx64, i32 0
  %cnt = load i32, ptr %p_cnt, align 4
  %full = icmp sge i32 %cnt, 6
  br i1 %full, label %done, label %loop
loop:
  %i = phi i32 [ 0, %chk_dup ], [ %i1, %next ]
  %end = icmp sge i32 %i, %cnt
  br i1 %end, label %push, label %cmp
cmp:
  %i64 = sext i32 %i to i64
  %slot = getelementptr [16 x i8], ptr %dst, i64 %i64
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %slot, ptr %canon)
  %is_dup = icmp ne i32 %eq, 0
  br i1 %is_dup, label %done, label %next
next:
  %i1 = add i32 %i, 1
  br label %loop
push:
  %c64 = sext i32 %cnt to i64
  %dslot = getelementptr [16 x i8], ptr %dst, i64 %c64
  %r = call i32 @lml_str_copy(ptr %dslot, i32 16, ptr %canon)
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr %p_cnt, align 4
  br label %done
done:
  ret void
}

define dso_local void @state_canonicalize_suggested() nounwind {
entry:
  %tmp = alloca [6 x [16 x i8]], align 1
  %ncnt = alloca i32, align 4
  %zt = call ptr @memset(ptr %tmp, i32 0, i64 96)
  store i32 0, ptr %ncnt, align 4
  %old_cnt0 = load i32, ptr @g_suggested_count, align 4
  %old_cnt = call i32 @lml_iclamp(i32 %old_cnt0, i32 0, i32 6)
  %has_old = icmp sgt i32 %old_cnt, 0
  br i1 %has_old, label %loop, label %chk_empty
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %loop ]
  %slot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %i
  call void @canonicalize_append_if_known(ptr %tmp, ptr %ncnt, ptr %slot)
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %old_cnt
  br i1 %more, label %loop, label %chk_empty
chk_empty:
  %c1 = load i32, ptr %ncnt, align 4
  %z1 = icmp eq i32 %c1, 0
  br i1 %z1, label %try_defaults, label %commit
try_defaults:
  call void @canonicalize_append_if_known(ptr %tmp, ptr %ncnt, ptr @s_ko_def)
  call void @canonicalize_append_if_known(ptr %tmp, ptr %ncnt, ptr @s_enus_def)
  %c2 = load i32, ptr %ncnt, align 4
  %z2 = icmp eq i32 %c2, 0
  br i1 %z2, label %try_first, label %commit
try_first:
  %lcnt = load i32, ptr @g_language_count, align 4
  %has_l = icmp sgt i32 %lcnt, 0
  br i1 %has_l, label %push_first, label %commit
push_first:
  %first_code = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i32 0, i32 0, i32 0
  call void @canonicalize_append_if_known(ptr %tmp, ptr %ncnt, ptr %first_code)
  br label %commit
commit:
  %fin = load i32, ptr %ncnt, align 4
  %m = call ptr @memcpy(ptr @g_suggested, ptr %tmp, i64 96)
  store i32 %fin, ptr @g_suggested_count, align 4
  ret void
}

define dso_local void @state_init(ptr %api_key, ptr %prefs, ptr %anchor, i32 %ui_lang, ptr %startup_msg_w) nounwind {
entry:
  call void @state_clear_source()
  %r0 = call i32 @lml_str_copy(ptr @g_api_key, i32 256, ptr %api_key)
  %p_free = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 0
  %p_if = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 1
  %p_sug = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 2
  %p_scnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 3
  %p_tgts = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 4
  %p_tcnt = getelementptr %struct.Preferences, ptr %prefs, i32 0, i32 5

  %fv = load i32, ptr %p_free, align 4
  %iv = load i32, ptr %p_if, align 4
  store i32 %fv, ptr @g_use_free_api, align 4
  store i32 %iv, ptr @g_iface_lang, align 4
  store i32 %ui_lang, ptr @g_ui_lang, align 4

  %scnt0 = load i32, ptr %p_scnt, align 4
  %scnt = call i32 @lml_iclamp(i32 %scnt0, i32 0, i32 6)
  %ms = call ptr @memcpy(ptr @g_suggested, ptr %p_sug, i64 96)
  store i32 %scnt, ptr @g_suggested_count, align 4

  %tcnt0 = load i32, ptr %p_tcnt, align 4
  %tcnt = call i32 @lml_iclamp(i32 %tcnt0, i32 0, i32 256)
  %has_t = icmp sgt i32 %tcnt, 0
  br i1 %has_t, label %use_prefs_langs, label %use_fallback
use_prefs_langs:
  %t64 = sext i32 %tcnt to i64
  %tbytes = mul i64 %t64, 208
  %ml = call ptr @memcpy(ptr @g_languages, ptr %p_tgts, i64 %tbytes)
  %kept = call i32 @lang_prepare(ptr @g_languages, i32 %tcnt, i32 %ui_lang)
  store i32 %kept, ptr @g_language_count, align 4
  br label %after_langs
use_fallback:
  call void @load_fallback_into_state(i32 %ui_lang)
  br label %after_langs
after_langs:
  call void @state_canonicalize_suggested()
  %ma = call ptr @memcpy(ptr @g_last_anchor, ptr %anchor, i64 28)
  %r1 = call i32 @lml_wstr_copy(ptr @g_startup_msg_w, i32 256, ptr %startup_msg_w)
  ret void
}

define dso_local void @state_set_language(i32 %ui_lang) nounwind {
  store i32 %ui_lang, ptr @g_ui_lang, align 4
  %cnt = load i32, ptr @g_language_count, align 4
  %kept = call i32 @lang_prepare(ptr @g_languages, i32 %cnt, i32 %ui_lang)
  store i32 %kept, ptr @g_language_count, align 4
  call void @state_canonicalize_suggested()
  ret void
}

define dso_local void @state_set_languages(ptr %langs, i32 %count) nounwind {
entry:
  %has_p = icmp ne ptr %langs, null
  %pos_c = icmp sgt i32 %count, 0
  %valid = and i1 %has_p, %pos_c
  br i1 %valid, label %apply, label %done
apply:
  %clamped = call i32 @lml_iclamp(i32 %count, i32 0, i32 256)
  %c64 = sext i32 %clamped to i64
  %bytes = mul i64 %c64, 208
  %m = call ptr @memcpy(ptr @g_languages, ptr %langs, i64 %bytes)
  %ui = load i32, ptr @g_ui_lang, align 4
  %kept = call i32 @lang_prepare(ptr @g_languages, i32 %clamped, i32 %ui)
  %has_k = icmp sgt i32 %kept, 0
  br i1 %has_k, label %store_k, label %done
store_k:
  store i32 %kept, ptr @g_language_count, align 4
  call void @state_canonicalize_suggested()
  br label %done
done:
  ret void
}

define dso_local ptr @state_target_language() nounwind {
entry:
  %lcnt = load i32, ptr @g_language_count, align 4
  %scnt = load i32, ptr @g_suggested_count, align 4
  %has_s = icmp sgt i32 %scnt, 0
  br i1 %has_s, label %loop, label %first
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %slot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %i
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %slot)
  %ok = icmp sge i32 %idx, 0
  br i1 %ok, label %found, label %next
next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %scnt
  br i1 %more, label %loop, label %first
found:
  %idx64 = sext i32 %idx to i64
  %p = getelementptr %struct.LangEntry, ptr @g_languages, i64 %idx64
  ret ptr %p
first:
  ret ptr @g_languages
}

define dso_local i32 @state_is_suggested(ptr %code) nounwind {
entry:
  %scnt = load i32, ptr @g_suggested_count, align 4
  %empty = icmp sle i32 %scnt, 0
  br i1 %empty, label %ret0, label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %slot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %i
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %slot, ptr %code)
  %is_eq = icmp ne i32 %eq, 0
  br i1 %is_eq, label %ret1, label %next
next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %scnt
  br i1 %more, label %loop, label %ret0
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @state_add_suggested(ptr %code) nounwind {
entry:
  %tmp = alloca [6 x [16 x i8]], align 1
  %lcnt = load i32, ptr @g_language_count, align 4
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %code)
  %not_found = icmp slt i32 %idx, 0
  br i1 %not_found, label %ret0, label %known
known:
  %zt = call ptr @memset(ptr %tmp, i32 0, i64 96)
  %idx64 = sext i32 %idx to i64
  %canon = getelementptr %struct.LangEntry, ptr @g_languages, i64 %idx64, i32 0
  %r0 = call i32 @lml_str_copy(ptr %tmp, i32 16, ptr %canon)
  %old_cnt0 = load i32, ptr @g_suggested_count, align 4
  %old_cnt = call i32 @lml_iclamp(i32 %old_cnt0, i32 0, i32 6)
  br label %loop
loop:
  %i = phi i32 [ 0, %known ], [ %i1, %next ]
  %out_n = phi i32 [ 1, %known ], [ %out_n1, %next ]
  %d1 = icmp sge i32 %i, %old_cnt
  %d2 = icmp sge i32 %out_n, 6
  %done = or i1 %d1, %d2
  br i1 %done, label %commit, label %chk
chk:
  %slot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %i
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %slot, ptr %canon)
  %is_eq = icmp ne i32 %eq, 0
  br i1 %is_eq, label %skip, label %copy
copy:
  %dslot = getelementptr [6 x [16 x i8]], ptr %tmp, i32 0, i32 %out_n
  %r1 = call i32 @lml_str_copy(ptr %dslot, i32 16, ptr %slot)
  %out_inc = add i32 %out_n, 1
  br label %next
skip:
  br label %next
next:
  %out_n1 = phi i32 [ %out_inc, %copy ], [ %out_n, %skip ]
  %i1 = add i32 %i, 1
  br label %loop
commit:
  %m = call ptr @memcpy(ptr @g_suggested, ptr %tmp, i64 96)
  store i32 %out_n, ptr @g_suggested_count, align 4
  ret i32 1
ret0:
  ret i32 0
}

define dso_local ptr @state_fallback_target(ptr %source_lang) nounwind {
entry:
  %fam = alloca [16 x i8], align 1
  %target = call ptr @state_target_language()
  %t_code = getelementptr %struct.LangEntry, ptr %target, i32 0, i32 0
  %same0 = call i32 @lang_same_family(ptr %source_lang, ptr %t_code)
  %diff0 = icmp eq i32 %same0, 0
  br i1 %diff0, label %ret_target, label %scan_sug
ret_target:
  ret ptr %target

scan_sug:
  %lcnt = load i32, ptr @g_language_count, align 4
  %scnt = load i32, ptr @g_suggested_count, align 4
  %has_s = icmp sgt i32 %scnt, 0
  br i1 %has_s, label %s_loop, label %scan_all
s_loop:
  %si = phi i32 [ 0, %scan_sug ], [ %si1, %s_next ]
  %sslot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %si
  %sidx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %sslot)
  %s_ok = icmp sge i32 %sidx, 0
  br i1 %s_ok, label %s_chk, label %s_next
s_chk:
  %sidx64 = sext i32 %sidx to i64
  %se = getelementptr %struct.LangEntry, ptr @g_languages, i64 %sidx64
  %sc = getelementptr %struct.LangEntry, ptr %se, i32 0, i32 0
  %sf = call i32 @lang_same_family(ptr %source_lang, ptr %sc)
  %s_diff = icmp eq i32 %sf, 0
  br i1 %s_diff, label %ret_se, label %s_next
ret_se:
  ret ptr %se
s_next:
  %si1 = add i32 %si, 1
  %s_more = icmp slt i32 %si1, %scnt
  br i1 %s_more, label %s_loop, label %scan_all

scan_all:
  %has_l = icmp sgt i32 %lcnt, 0
  br i1 %has_l, label %a_loop, label %fallback_hard
a_loop:
  %ai = phi i32 [ 0, %scan_all ], [ %ai1, %a_next ]
  %aidx64 = sext i32 %ai to i64
  %ae = getelementptr %struct.LangEntry, ptr @g_languages, i64 %aidx64
  %ac = getelementptr %struct.LangEntry, ptr %ae, i32 0, i32 0
  %is_s = call i32 @state_is_suggested(ptr %ac)
  %skip_s = icmp ne i32 %is_s, 0
  br i1 %skip_s, label %a_next, label %a_chk
a_chk:
  %af = call i32 @lang_same_family(ptr %source_lang, ptr %ac)
  %a_diff = icmp eq i32 %af, 0
  br i1 %a_diff, label %ret_ae, label %a_next
ret_ae:
  ret ptr %ae
a_next:
  %ai1 = add i32 %ai, 1
  %a_more = icmp slt i32 %ai1, %lcnt
  br i1 %a_more, label %a_loop, label %fallback_hard

fallback_hard:
  call void @lang_family(ptr %source_lang, ptr %fam, i32 16)
  %is_en = call i32 @lml_str_eq_ascii_icase(ptr %fam, ptr @s_en_fam)
  %en_b = icmp ne i32 %is_en, 0
  %fb_code = select i1 %en_b, ptr @s_de_code, ptr @s_engb_code
  %fb_idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %fb_code)
  %fb_ok = icmp sge i32 %fb_idx, 0
  br i1 %fb_ok, label %ret_fb, label %ret_target
ret_fb:
  %fb64 = sext i32 %fb_idx to i64
  %fbp = getelementptr %struct.LangEntry, ptr @g_languages, i64 %fb64
  ret ptr %fbp
}

; ============================================================================
; Source & Translation Cache
; ============================================================================

define dso_local void @state_clear_translations() nounwind {
entry:
  %cnt = load i32, ptr @g_cache_count, align 4
  %has = icmp sgt i32 %cnt, 0
  br i1 %has, label %loop, label %done
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %loop ]
  %p_txt = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %i, i32 1
  %txt = load ptr, ptr %p_txt, align 8
  call void @lml_free(ptr %txt)
  store ptr null, ptr %p_txt, align 8
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %cnt
  br i1 %more, label %loop, label %done
done:
  store i32 0, ptr @g_cache_count, align 4
  ret void
}

define dso_local void @state_set_source(ptr %text_w, ptr %source_hwnd) nounwind {
entry:
  %old = load ptr, ptr @g_source_text_w, align 8
  %same = icmp eq ptr %old, %text_w
  br i1 %same, label %set, label %free_old
free_old:
  call void @lml_free(ptr %old)
  br label %set
set:
  store ptr %text_w, ptr @g_source_text_w, align 8
  store ptr %source_hwnd, ptr @g_source_window, align 8
  call void @state_clear_translations()
  ret void
}

define dso_local void @state_clear_source() nounwind {
  call void @state_set_source(ptr null, ptr null)
  ret void
}

define dso_local ptr @state_get_translation() nounwind {
entry:
  %target = call ptr @state_target_language()
  %t_code = getelementptr %struct.LangEntry, ptr %target, i32 0, i32 0
  %cnt = load i32, ptr @g_cache_count, align 4
  %empty = icmp sle i32 %cnt, 0
  br i1 %empty, label %ret_null, label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %c_code = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %i, i32 0
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %c_code, ptr %t_code)
  %hit = icmp ne i32 %eq, 0
  br i1 %hit, label %found, label %next
next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %cnt
  br i1 %more, label %loop, label %ret_null
found:
  %p_txt = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %i, i32 1
  %txt = load ptr, ptr %p_txt, align 8
  ret ptr %txt
ret_null:
  ret ptr null
}

define dso_local void @state_store_translation(ptr %target_code, ptr %text_w) nounwind {
entry:
  %cnt = load i32, ptr @g_cache_count, align 4
  %has = icmp sgt i32 %cnt, 0
  br i1 %has, label %loop, label %append
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %c_code = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %i, i32 0
  %eq = call i32 @lml_str_eq_ascii_icase(ptr %c_code, ptr %target_code)
  %hit = icmp ne i32 %eq, 0
  br i1 %hit, label %replace, label %next
next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %cnt
  br i1 %more, label %loop, label %append
replace:
  %p_old = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %i, i32 1
  %old = load ptr, ptr %p_old, align 8
  %same_r = icmp eq ptr %old, %text_w
  br i1 %same_r, label %replace_done, label %replace_free
replace_free:
  call void @lml_free(ptr %old)
  store ptr %text_w, ptr %p_old, align 8
  br label %replace_done
replace_done:
  ret void
append:
  %full = icmp sge i32 %cnt, 32
  br i1 %full, label %evict, label %store_new
evict:
  %p_last = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 31, i32 1
  %last_old = load ptr, ptr %p_last, align 8
  %same_e = icmp eq ptr %last_old, %text_w
  br i1 %same_e, label %evict_store, label %evict_free
evict_free:
  call void @lml_free(ptr %last_old)
  br label %evict_store
evict_store:
  %c_last = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 31, i32 0
  %rl = call i32 @lml_str_copy(ptr %c_last, i32 16, ptr %target_code)
  store ptr %text_w, ptr %p_last, align 8
  ret void
store_new:
  %c_new = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %cnt, i32 0
  %p_new = getelementptr [32 x %struct.CacheEntry], ptr @g_cache, i32 0, i32 %cnt, i32 1
  %rn = call i32 @lml_str_copy(ptr %c_new, i32 16, ptr %target_code)
  store ptr %text_w, ptr %p_new, align 8
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr @g_cache_count, align 4
  ret void
}

define dso_local void @state_snapshot_preferences(ptr %out_prefs) nounwind {
entry:
  %p_free = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 0
  %p_if = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 1
  %p_sug = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 2
  %p_scnt = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 3
  %p_tgts = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 4
  %p_tcnt = getelementptr %struct.Preferences, ptr %out_prefs, i32 0, i32 5

  %fv = load i32, ptr @g_use_free_api, align 4
  %iv = load i32, ptr @g_iface_lang, align 4
  %scnt0 = load i32, ptr @g_suggested_count, align 4
  %scnt = call i32 @lml_iclamp(i32 %scnt0, i32 0, i32 6)
  %tcnt0 = load i32, ptr @g_language_count, align 4
  %tcnt = call i32 @lml_iclamp(i32 %tcnt0, i32 0, i32 256)
  store i32 %fv, ptr %p_free, align 4
  store i32 %iv, ptr %p_if, align 4
  store i32 %scnt, ptr %p_scnt, align 4
  store i32 %tcnt, ptr %p_tcnt, align 4
  %m1 = call ptr @memcpy(ptr %p_sug, ptr @g_suggested, i64 96)
  %has_t = icmp sgt i32 %tcnt, 0
  br i1 %has_t, label %cp_tgts, label %done
cp_tgts:
  %t64 = sext i32 %tcnt to i64
  %tbytes = mul i64 %t64, 208
  %m2 = call ptr @memcpy(ptr %p_tgts, ptr @g_languages, i64 %tbytes)
  br label %done
done:
  ret void
}

; ============================================================================
; Dropdown Language Search & Filtering
; ============================================================================

define internal i32 @lang_match_pos(ptr %entry_p, ptr %query_w, i32 %ui_lang) nounwind {
entry:
  %en_w = alloca [64 x i16], align 2
  %p_disp = getelementptr %struct.LangEntry, ptr %entry_p, i32 0, i32 2
  %dpos = call i32 @lml_wstr_find_bmp_icase(ptr %p_disp, ptr %query_w)
  %hit_d = icmp sge i32 %dpos, 0
  br i1 %hit_d, label %ret_d, label %chk_ui
ret_d:
  ret i32 %dpos
chk_ui:
  ; When UI language is English (0), display_w already holds the English name.
  %is_en = icmp eq i32 %ui_lang, 0
  br i1 %is_en, label %ret_miss, label %chk_en
ret_miss:
  ret i32 -1
chk_en:
  %p_name = getelementptr %struct.LangEntry, ptr %entry_p, i32 0, i32 1
  %nlen = call i32 @lml_str_len(ptr %p_name)
  %wn = call i32 @lml_utf8_to_utf16_buf(ptr %p_name, i32 %nlen, ptr %en_w, i32 64)
  %epos = call i32 @lml_wstr_find_bmp_icase(ptr %en_w, ptr %query_w)
  ret i32 %epos
}

define internal void @sort_matches_by_pos(ptr %idxs, ptr %poss, i32 %cnt) nounwind {
entry:
  %le1 = icmp sle i32 %cnt, 1
  br i1 %le1, label %done, label %outer
outer:
  %i = phi i32 [ 1, %entry ], [ %i1, %placed ]
  %end = icmp sge i32 %i, %cnt
  br i1 %end, label %done, label %take
take:
  %i64 = sext i32 %i to i64
  %ip = getelementptr i32, ptr %idxs, i64 %i64
  %pp = getelementptr i32, ptr %poss, i64 %i64
  %ki = load i32, ptr %ip, align 4
  %kp = load i32, ptr %pp, align 4
  br label %inner
inner:
  %j = phi i32 [ %i, %take ], [ %jprev, %shift ]
  %at0 = icmp sle i32 %j, 0
  br i1 %at0, label %place, label %cmp
cmp:
  %jprev = sub i32 %j, 1
  %jp64 = sext i32 %jprev to i64
  %ppp = getelementptr i32, ptr %poss, i64 %jp64
  %prev_p = load i32, ptr %ppp, align 4
  %gt = icmp sgt i32 %prev_p, %kp
  br i1 %gt, label %shift, label %place
shift:
  %j64 = sext i32 %j to i64
  %pip = getelementptr i32, ptr %idxs, i64 %jp64
  %prev_i = load i32, ptr %pip, align 4
  %dip = getelementptr i32, ptr %idxs, i64 %j64
  %dpp = getelementptr i32, ptr %poss, i64 %j64
  store i32 %prev_i, ptr %dip, align 4
  store i32 %prev_p, ptr %dpp, align 4
  br label %inner
place:
  %pl64 = sext i32 %j to i64
  %plip = getelementptr i32, ptr %idxs, i64 %pl64
  %plpp = getelementptr i32, ptr %poss, i64 %pl64
  store i32 %ki, ptr %plip, align 4
  store i32 %kp, ptr %plpp, align 4
  br label %placed
placed:
  %i1 = add i32 %i, 1
  br label %outer
done:
  ret void
}

define dso_local void @state_filter_languages(ptr %query_w, ptr %out_rec_idxs, ptr %out_rec_cnt, ptr %out_all_idxs, ptr %out_all_cnt) nounwind {
entry:
  %q = alloca [128 x i16], align 2
  %rec_pos = alloca [6 x i32], align 4
  %all_pos = alloca [256 x i32], align 4
  %sug_mask = alloca [4 x i64], align 8
  %zm = call ptr @memset(ptr %sug_mask, i32 0, i64 32)
  %qn = call i32 @lml_wstr_copy(ptr %q, i32 128, ptr %query_w)
  call void @lml_wstr_trim_inplace(ptr %q)
  %q0 = load i16, ptr %q, align 2
  %q_empty = icmp eq i16 %q0, 0
  %ui = load i32, ptr @g_ui_lang, align 4

  %lcnt0 = load i32, ptr @g_language_count, align 4
  %lcnt = call i32 @lml_iclamp(i32 %lcnt0, i32 0, i32 256)
  %scnt0 = load i32, ptr @g_suggested_count, align 4
  %scnt = call i32 @lml_iclamp(i32 %scnt0, i32 0, i32 6)
  %has_s = icmp sgt i32 %scnt, 0
  br i1 %has_s, label %s_loop, label %s_done
s_loop:
  %si = phi i32 [ 0, %entry ], [ %si1, %s_next ]
  %rn = phi i32 [ 0, %entry ], [ %rn_next, %s_next ]
  %sslot = getelementptr [6 x [16 x i8]], ptr @g_suggested, i32 0, i32 %si
  %idx = call i32 @lang_find_index(ptr @g_languages, i32 %lcnt, ptr %sslot)
  %s_found = icmp sge i32 %idx, 0
  br i1 %s_found, label %s_mark, label %s_next_skip
s_mark:
  %w_idx = lshr i32 %idx, 6
  %w_idx64 = zext i32 %w_idx to i64
  %w_ptr = getelementptr [4 x i64], ptr %sug_mask, i64 0, i64 %w_idx64
  %b_idx = and i32 %idx, 63
  %b_idx64 = zext i32 %b_idx to i64
  %b_bit = shl i64 1, %b_idx64
  %w_old = load i64, ptr %w_ptr, align 8
  %w_new = or i64 %w_old, %b_bit
  store i64 %w_new, ptr %w_ptr, align 8
  br i1 %q_empty, label %s_keep_empty, label %s_match
s_keep_empty:
  %rn64e = sext i32 %rn to i64
  %ri_pe = getelementptr i32, ptr %out_rec_idxs, i64 %rn64e
  store i32 %idx, ptr %ri_pe, align 4
  %rn_ince = add i32 %rn, 1
  br label %s_next
s_match:
  %idx64 = sext i32 %idx to i64
  %ep = getelementptr %struct.LangEntry, ptr @g_languages, i64 %idx64
  %pos = call i32 @lang_match_pos(ptr %ep, ptr %q, i32 %ui)
  %s_hit = icmp sge i32 %pos, 0
  br i1 %s_hit, label %s_keep, label %s_next_skip
s_keep:
  %rn64 = sext i32 %rn to i64
  %ri_p = getelementptr i32, ptr %out_rec_idxs, i64 %rn64
  %rp_p = getelementptr i32, ptr %rec_pos, i64 %rn64
  store i32 %idx, ptr %ri_p, align 4
  store i32 %pos, ptr %rp_p, align 4
  %rn_inc = add i32 %rn, 1
  br label %s_next
s_next_skip:
  br label %s_next
s_next:
  %rn_next = phi i32 [ %rn_ince, %s_keep_empty ], [ %rn_inc, %s_keep ], [ %rn, %s_next_skip ]
  %si1 = add i32 %si, 1
  %s_more = icmp slt i32 %si1, %scnt
  br i1 %s_more, label %s_loop, label %s_done
s_done:
  %rec_total = phi i32 [ 0, %entry ], [ %rn_next, %s_next ]
  br i1 %q_empty, label %s_store, label %s_sort
s_sort:
  call void @sort_matches_by_pos(ptr %out_rec_idxs, ptr %rec_pos, i32 %rec_total)
  br label %s_store
s_store:
  store i32 %rec_total, ptr %out_rec_cnt, align 4

  %has_l = icmp sgt i32 %lcnt, 0
  br i1 %has_l, label %a_loop, label %a_done
a_loop:
  %ai = phi i32 [ 0, %s_store ], [ %ai1, %a_next ]
  %an = phi i32 [ 0, %s_store ], [ %an_next, %a_next ]
  %aw_idx = lshr i32 %ai, 6
  %aw_idx64 = zext i32 %aw_idx to i64
  %aw_ptr = getelementptr [4 x i64], ptr %sug_mask, i64 0, i64 %aw_idx64
  %aw_val = load i64, ptr %aw_ptr, align 8
  %ab_idx = and i32 %ai, 63
  %ab_idx64 = zext i32 %ab_idx to i64
  %ab_bit = shl i64 1, %ab_idx64
  %ab_hit = and i64 %aw_val, %ab_bit
  %skip_s = icmp ne i64 %ab_hit, 0
  br i1 %skip_s, label %a_next_skip, label %a_chk_q
a_chk_q:
  br i1 %q_empty, label %a_keep_empty, label %a_match
a_keep_empty:
  %an64e = sext i32 %an to i64
  %ai_pe = getelementptr i32, ptr %out_all_idxs, i64 %an64e
  store i32 %ai, ptr %ai_pe, align 4
  %an_ince = add i32 %an, 1
  br label %a_next
a_match:
  %aidx64 = sext i32 %ai to i64
  %aep = getelementptr %struct.LangEntry, ptr @g_languages, i64 %aidx64
  %apos = call i32 @lang_match_pos(ptr %aep, ptr %q, i32 %ui)
  %a_hit = icmp sge i32 %apos, 0
  br i1 %a_hit, label %a_keep, label %a_next_skip
a_keep:
  %an64 = sext i32 %an to i64
  %ai_p = getelementptr i32, ptr %out_all_idxs, i64 %an64
  %ap_p = getelementptr i32, ptr %all_pos, i64 %an64
  store i32 %ai, ptr %ai_p, align 4
  store i32 %apos, ptr %ap_p, align 4
  %an_inc = add i32 %an, 1
  br label %a_next
a_next_skip:
  br label %a_next
a_next:
  %an_next = phi i32 [ %an_ince, %a_keep_empty ], [ %an_inc, %a_keep ], [ %an, %a_next_skip ]
  %ai1 = add i32 %ai, 1
  %a_more = icmp slt i32 %ai1, %lcnt
  br i1 %a_more, label %a_loop, label %a_done
a_done:
  %all_total = phi i32 [ 0, %s_store ], [ %an_next, %a_next ]
  br i1 %q_empty, label %a_store, label %a_sort
a_sort:
  call void @sort_matches_by_pos(ptr %out_all_idxs, ptr %all_pos, i32 %all_total)
  br label %a_store
a_store:
  store i32 %all_total, ptr %out_all_cnt, align 4
  ret void
}

; ============================================================================
; Window Placement & Menu Fit
; ============================================================================

define dso_local i32 @place_shift_into(i32 %val, i32 %start, i32 %end, i32 %size) nounwind {
entry:
  %span = sub i32 %end, %start
  %too_small = icmp slt i32 %span, %size
  br i1 %too_small, label %ret_start, label %clamp
ret_start:
  ret i32 %start
clamp:
  %hi = sub i32 %end, %size
  %r = call i32 @lml_iclamp(i32 %val, i32 %start, i32 %hi)
  ret i32 %r
}

define dso_local void @place_physical_size(ptr %area, float %log_w, float %log_h, ptr %out_w, ptr %out_h) nounwind {
  %p_sc = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 4
  %sc0 = load float, ptr %p_sc, align 4
  %sc = call float @lml_fmax(float %sc0, float 5.000000e-01)
  %wf = fmul float %log_w, %sc
  %hf = fmul float %log_h, %sc
  %w = call i32 @lml_round_f32_to_i32_saturating(float %wf)
  %h = call i32 @lml_round_f32_to_i32_saturating(float %hf)
  store i32 %w, ptr %out_w, align 4
  store i32 %h, ptr %out_h, align 4
  ret void
}

define dso_local void @place_popup(i32 %cx, i32 %cy, ptr %area, float %log_w, float %log_h, ptr %out_x, ptr %out_y, ptr %out_w, ptr %out_h) nounwind {
  call void @place_physical_size(ptr %area, float %log_w, float %log_h, ptr %out_w, ptr %out_h)
  %w = load i32, ptr %out_w, align 4
  %h = load i32, ptr %out_h, align 4
  %pl = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 0
  %pt = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 1
  %pr = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 2
  %pb = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 3
  %l = load i32, ptr %pl, align 4
  %t = load i32, ptr %pt, align 4
  %r = load i32, ptr %pr, align 4
  %b = load i32, ptr %pb, align 4
  %x = call i32 @place_shift_into(i32 %cx, i32 %l, i32 %r, i32 %w)
  %y = call i32 @place_shift_into(i32 %cy, i32 %t, i32 %b, i32 %h)
  store i32 %x, ptr %out_x, align 4
  store i32 %y, ptr %out_y, align 4
  ret void
}

define dso_local void @place_center(ptr %area, float %log_w, float %log_h, ptr %out_x, ptr %out_y, ptr %out_w, ptr %out_h) nounwind {
  call void @place_physical_size(ptr %area, float %log_w, float %log_h, ptr %out_w, ptr %out_h)
  %w = load i32, ptr %out_w, align 4
  %h = load i32, ptr %out_h, align 4
  %pl = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 0
  %pt = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 1
  %pr = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 2
  %pb = getelementptr %struct.WorkArea, ptr %area, i32 0, i32 3
  %l = load i32, ptr %pl, align 4
  %t = load i32, ptr %pt, align 4
  %r = load i32, ptr %pr, align 4
  %b = load i32, ptr %pb, align 4
  %rw = sub i32 %r, %l
  %dx0 = sub i32 %rw, %w
  %dx_pos = icmp sgt i32 %dx0, 0
  %dx = select i1 %dx_pos, i32 %dx0, i32 0
  %rh = sub i32 %b, %t
  %dy0 = sub i32 %rh, %h
  %dy_pos = icmp sgt i32 %dy0, 0
  %dy = select i1 %dy_pos, i32 %dy0, i32 0
  %hx = sdiv i32 %dx, 2
  %hy = sdiv i32 %dy, 2
  %x = add i32 %l, %hx
  %y = add i32 %t, %hy
  store i32 %x, ptr %out_x, align 4
  store i32 %y, ptr %out_y, align 4
  ret void
}
