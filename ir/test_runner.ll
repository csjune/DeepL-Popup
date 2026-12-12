; test_runner.ll -- Standalone zero-CRT console test runner for DeepL-Popup LLVM IR.
; Links against 01..08 .bc + deepl-popup.res (excluding 09_tray_main.bc).

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; External functions under test
declare ptr @dp_alloc_zero(i64)
declare void @dp_free(ptr)
declare void @buf_init(ptr)
declare void @buf_free(ptr)
declare i32 @buf_push_cstr(ptr, ptr)
declare i32 @buf_push_u32_dec(ptr, i32)
declare float @dp_fmin(float, float)
declare float @dp_fmax(float, float)
declare float @dp_fclamp(float, float, float)
declare i32 @dp_iclamp(i32, i32, i32)
declare i32 @dp_floor_i32(float)
declare i32 @dp_ceil_i32(float)
declare i32 @dp_round_i32(float)
declare i32 @str_len(ptr)
declare i32 @str_eq(ptr, ptr)
declare i32 @str_eq_icase(ptr, ptr)
declare i32 @str_copy(ptr, i32, ptr)
declare void @str_trim_inplace(ptr)
declare i32 @wstr_len(ptr)
declare i32 @wstr_eq(ptr, ptr)
declare i32 @wstr_find_icase(ptr, ptr)
declare i32 @wstr_is_blank(ptr)
declare i32 @utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare i32 @utf16_to_utf8_buf(ptr, i32, ptr, i32)

declare i32 @i18n_resolve(i32)
declare i32 @i18n_current()
declare void @i18n_set(i32)
declare ptr @ui_str_w(i32, i32)
declare ptr @msg_static_w(i32, i32)
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare ptr @lang_korean_name_w(ptr)

declare i32 @json_append_escaped_string(ptr, ptr, i32)
declare i32 @json_build_translate_request(ptr, ptr, i32, ptr)
declare i32 @json_parse_translate_response(ptr, i32, ptr, ptr, i32)
declare i32 @json_parse_languages_response(ptr, i32, ptr, i32)
declare i32 @json_parse_error_message(ptr, i32, ptr, i32)
declare void @prefs_init_default(ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)
declare i32 @settings_is_valid_api_key(ptr)

declare void @lang_family(ptr, ptr, i32)
declare i32 @lang_same_family(ptr, ptr)
declare void @state_init(ptr, ptr, ptr, i32, ptr)
declare ptr @state_target_language()
declare i32 @state_add_suggested(ptr)
declare ptr @state_fallback_target(ptr)
declare void @state_clear_translations()
declare ptr @state_get_translation()
declare void @state_store_translation(ptr, ptr)
declare void @state_filter_languages(ptr, ptr, ptr, ptr, ptr)
declare i32 @place_shift_into(i32, i32, i32, i32)
declare void @place_popup(i32, i32, ptr, float, float, ptr, ptr, ptr, ptr)
declare void @place_center(ptr, float, float, ptr, ptr, ptr, ptr)

declare i32 @plat_paste_succeeded(ptr, ptr)

declare i32 @render_color_to_colorref(i32)
declare i32 @render_blend_pixel(i32, i32, float, float)
declare float @render_rounded_box_sdf(float, float, float)
declare void @theme_build(ptr, i32)
declare i32 @theme_rgb(ptr, i32)
declare ptr @render_get_font(i32, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @canvas_clear(ptr, i32)
declare void @canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @canvas_draw_spinner(ptr, float, float, float, float, i32, i32)
declare void @canvas_draw_resize_grip(ptr, float, float, float, i32)
declare void @render_destroy()

; Win32 console & resource imports
declare dllimport ptr @GetStdHandle(i32)
declare dllimport i32 @WriteFile(ptr, ptr, i32, ptr, ptr)
declare dllimport void @ExitProcess(i32)
declare dllimport ptr @GetModuleHandleW(ptr)
declare dllimport ptr @LoadImageW(ptr, ptr, i32, i32, i32, i32)
declare dllimport i32 @DestroyIcon(ptr)

; ============================================================================
; Stubs for 09_tray_main.ll callbacks
; ============================================================================

define dso_local void @app_post_msg(i32 %k, i64 %w, i64 %l) { ret void }
define dso_local void @app_on_popup_hide() { ret void }
define dso_local void @app_on_popup_settings() { ret void }
define dso_local void @app_on_popup_language_selected(ptr %c) { ret void }
define dso_local void @app_on_popup_copy() { ret void }
define dso_local void @app_on_popup_replace() { ret void }
define dso_local void @app_on_popup_retry() { ret void }
define dso_local void @app_on_settings_save(ptr %k, i32 %f, i32 %s, i32 %i) { ret void }
define dso_local void @app_on_settings_cancel() { ret void }

; ============================================================================
; Test Harness Globals & Constants
; ============================================================================

@g_pass = internal global i32 0, align 4
@g_fail = internal global i32 0, align 4
@g_prefs_a = internal global %struct.Preferences zeroinitializer, align 4
@g_prefs_b = internal global %struct.Preferences zeroinitializer, align 4
@g_langs_tmp = internal global [16 x %struct.LangEntry] zeroinitializer, align 2

@s_ok_pfx = private unnamed_addr constant [8 x i8] c"  PASS \00", align 1
@s_fail_pfx = private unnamed_addr constant [8 x i8] c"  FAIL \00", align 1
@s_nl = private unnamed_addr constant [3 x i8] c"\0D\0A\00", align 1
@s_sum1 = private unnamed_addr constant [10 x i8] c"Summary: \00", align 1
@s_sum2 = private unnamed_addr constant [10 x i8] c" passed, \00", align 1
@s_sum3 = private unnamed_addr constant [10 x i8] c" failed\0D\0A\00", align 1

; Test names
@t_math = private unnamed_addr constant [13 x i8] c"runtime_math\00", align 1
@t_utf = private unnamed_addr constant [14 x i8] c"utf8_utf16_rt\00", align 1
@t_i18n = private unnamed_addr constant [18 x i8] c"i18n_tables_en_ko\00", align 1
@t_kn = private unnamed_addr constant [18 x i8] c"korean_lang_names\00", align 1
@t_json_tr = private unnamed_addr constant [21 x i8] c"json_translate_parse\00", align 1
@t_json_lg = private unnamed_addr constant [21 x i8] c"json_languages_parse\00", align 1
@t_json_er = private unnamed_addr constant [19 x i8] c"json_error_extract\00", align 1
@t_set_rt = private unnamed_addr constant [24 x i8] c"settings_json_roundtrip\00", align 1
@t_set_leg = private unnamed_addr constant [24 x i8] c"settings_legacy_migrate\00", align 1
@t_apikey = private unnamed_addr constant [19 x i8] c"api_key_validation\00", align 1
@t_state = private unnamed_addr constant [24 x i8] c"state_lang_cache_filter\00", align 1
@t_place = private unnamed_addr constant [20 x i8] c"placement_fit_clamp\00", align 1
@t_paste = private unnamed_addr constant [21 x i8] c"paste_verify_helpers\00", align 1
@t_render = private unnamed_addr constant [21 x i8] c"render_sdf_dib_smoke\00", align 1
@t_rsrc = private unnamed_addr constant [19 x i8] c"embedded_ico_rsrcs\00", align 1

; Test data
@d_hello_ko = private unnamed_addr constant [16 x i8] c"Hello \ED\95\9C\EA\B5\AD\EC\96\B4\00", align 1 ; "Hello 한국어"
@d_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@d_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
@d_engb = private unnamed_addr constant [6 x i8] c"en-gb\00", align 1
@d_zh = private unnamed_addr constant [8 x i8] c"ZH-HANS\00", align 1
@d_zz = private unnamed_addr constant [8 x i8] c"ZZ-NOPE\00", align 1
@d_ja = private unnamed_addr constant [3 x i8] c"JA\00", align 1
@d_de = private unnamed_addr constant [3 x i8] c"DE\00", align 1
@w_ko_name = private unnamed_addr constant [4 x i16] [i16 54620, i16 44397, i16 50612, i16 0], align 2 ; "한국어"
@w_ko_sub = private unnamed_addr constant [3 x i16] [i16 54620, i16 44397, i16 0], align 2 ; "한국"
@w_arg1 = private unnamed_addr constant [4 x i16] [i16 102, i16 111, i16 111, i16 0], align 2 ; "foo"
@w_arg2 = private unnamed_addr constant [4 x i16] [i16 98, i16 97, i16 114, i16 0], align 2 ; "bar"

@d_tr_json = private unnamed_addr constant [82 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22text\22:\22Hi \5CuD83D\5CuDE00\5Cnok\22}]}\00", align 1
@d_tr_exp = private unnamed_addr constant [11 x i8] c"Hi \F0\9F\98\80\0Aok\00", align 1
@d_en = private unnamed_addr constant [3 x i8] c"EN\00", align 1

@d_lg_json = private unnamed_addr constant [164 x i8] c"[{\22lang\22:\22ko\22,\22name\22:\22Korean\22,\22usable_as_target\22:true},{\22lang\22:\22xx\22,\22name\22:\22Bad\22,\22usable_as_target\22:false},{\22lang\22:\22ja\22,\22name\22:\22Japanese\22,\22usable_as_target\22:true}]\00", align 1
@d_err_json = private unnamed_addr constant [30 x i8] c"{\22message\22:\22Quota exceeded!\22}\00", align 1
@d_err_exp = private unnamed_addr constant [16 x i8] c"Quota exceeded!\00", align 1
@d_leg_json = private unnamed_addr constant [136 x i8] c"{\22use_free_api\22:false,\22auto_target\22:false,\22target_language_code\22:\22JA\22,\22preferred_language_code\22:\22KO\22,\22secondary_language_code\22:\22EN-US\22}\00", align 1

@d_key_ok = private unnamed_addr constant [16 x i8] c"abc-123-xyz:fx!\00", align 1
@d_key_sp = private unnamed_addr constant [8 x i8] c"abc def\00", align 1
@d_key_nl = private unnamed_addr constant [8 x i8] c"abc\0Adef\00", align 1
@d_key_emp = private unnamed_addr constant [1 x i8] c"\00", align 1
@d_api_dummy = private unnamed_addr constant [10 x i8] c"test-key!\00", align 1

@w_paste_a = private unnamed_addr constant [15 x i16] [i16 32, i16 104, i16 105, i16 13, i16 10, i16 119, i16 111, i16 114, i16 108, i16 100, i16 32, i16 33, i16 33, i16 10, i16 0], align 2 ; " hi\r\nworld !!\n"
@w_paste_b = private unnamed_addr constant [9 x i16] [i16 104, i16 105, i16 10, i16 119, i16 111, i16 114, i16 108, i16 100, i16 0], align 2 ; "hi\nworld"
@w_paste_c = private unnamed_addr constant [5 x i16] [i16 110, i16 111, i16 112, i16 101, i16 0], align 2 ; "nope"
@w_cached_txt = private unnamed_addr constant [5 x i16] [i16 68, i16 111, i16 110, i16 101, i16 0], align 2 ; "Done"

define internal void @print_cstr(ptr %s) {
  %wr = alloca i32, align 4
  %h = call ptr @GetStdHandle(i32 -11) ; STD_OUTPUT_HANDLE
  %n = call i32 @str_len(ptr %s)
  %r = call i32 @WriteFile(ptr %h, ptr %s, i32 %n, ptr %wr, ptr null)
  ret void
}

define internal void @record(ptr %name, i32 %ok) {
entry:
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %pass, label %fail
pass:
  %p = load i32, ptr @g_pass, align 4
  %p1 = add i32 %p, 1
  store i32 %p1, ptr @g_pass, align 4
  call void @print_cstr(ptr @s_ok_pfx)
  call void @print_cstr(ptr %name)
  call void @print_cstr(ptr @s_nl)
  ret void
fail:
  %f = load i32, ptr @g_fail, align 4
  %f1 = add i32 %f, 1
  store i32 %f1, ptr @g_fail, align 4
  call void @print_cstr(ptr @s_fail_pfx)
  call void @print_cstr(ptr %name)
  call void @print_cstr(ptr @s_nl)
  ret void
}

; ============================================================================
; Individual Test Suites
; ============================================================================

define internal void @test_runtime() {
  %c1 = call i32 @dp_iclamp(i32 50, i32 0, i32 10)
  %c2 = call i32 @dp_floor_i32(float -1.250000e+00)
  %c3 = call i32 @dp_ceil_i32(float 1.250000e+00)
  %c4 = call i32 @dp_round_i32(float 0x4004CCCCC0000000) ; 2.6f
  %ok1 = icmp eq i32 %c1, 10
  %ok2 = icmp eq i32 %c2, -2
  %ok3 = icmp eq i32 %c3, 2
  %ok4 = icmp eq i32 %c4, 3
  %a = and i1 %ok1, %ok2
  %b = and i1 %ok3, %ok4
  %all = and i1 %a, %b
  %r = zext i1 %all to i32
  call void @record(ptr @t_math, i32 %r)

  ; UTF-8 <-> UTF-16 round-trip + wstr_find_icase
  %wbuf = alloca [64 x i16], align 2
  %u8buf = alloca [64 x i8], align 1
  %n0 = call i32 @str_len(ptr @d_hello_ko)
  %wn = call i32 @utf8_to_utf16_buf(ptr @d_hello_ko, i32 %n0, ptr %wbuf, i32 64)
  %un = call i32 @utf16_to_utf8_buf(ptr %wbuf, i32 %wn, ptr %u8buf, i32 64)
  %eq = call i32 @str_eq(ptr %u8buf, ptr @d_hello_ko)
  %pos = call i32 @wstr_find_icase(ptr %wbuf, ptr @w_ko_sub)
  %ok_u1 = icmp ne i32 %eq, 0
  %ok_u2 = icmp eq i32 %pos, 6
  %ok_u = and i1 %ok_u1, %ok_u2
  %ru = zext i1 %ok_u to i32
  call void @record(ptr @t_utf, i32 %ru)
  ret void
}

define internal void @test_i18n() {
entry:
  %out = alloca [256 x i16], align 2
  call void @i18n_set(i32 1)
  %cur = call i32 @i18n_current()
  %r_en = call i32 @i18n_resolve(i32 1)
  %r_ko = call i32 @i18n_resolve(i32 2)
  %b0 = icmp eq i32 %cur, 1
  %b1 = icmp eq i32 %r_en, 0
  %b2 = icmp eq i32 %r_ko, 1
  %ba = and i1 %b0, %b1
  %bb = and i1 %ba, %b2
  br label %ui_loop
ui_loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %ui_loop ]
  %acc = phi i1 [ %bb, %entry ], [ %acc1, %ui_loop ]
  %en_s = call ptr @ui_str_w(i32 %i, i32 0)
  %ko_s = call ptr @ui_str_w(i32 %i, i32 1)
  %el = call i32 @wstr_len(ptr %en_s)
  %kl = call i32 @wstr_len(ptr %ko_s)
  %eok = icmp sgt i32 %el, 0
  %kok = icmp sgt i32 %kl, 0
  %both = and i1 %eok, %kok
  %acc1 = and i1 %acc, %both
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 28
  br i1 %more, label %ui_loop, label %fmt_chk
fmt_chk:
  %f1 = call i32 @msg_format_w(i32 30, i32 0, ptr @w_arg1, ptr null, i32 0, ptr %out, i32 256)
  %f2 = call i32 @msg_format_w(i32 31, i32 1, ptr @w_arg1, ptr null, i32 503, ptr %out, i32 256)
  %f3 = call i32 @msg_format_w(i32 32, i32 0, ptr @w_arg1, ptr @w_arg2, i32 0, ptr %out, i32 256)
  %f1ok = icmp sgt i32 %f1, 10
  %f2ok = icmp sgt i32 %f2, 10
  %f3ok = icmp sgt i32 %f3, 10
  %fa = and i1 %f1ok, %f2ok
  %fb = and i1 %fa, %f3ok
  %fin = and i1 %acc1, %fb
  %ri = zext i1 %fin to i32
  call void @record(ptr @t_i18n, i32 %ri)

  ; Korean language names binary search
  %kn_ko = call ptr @lang_korean_name_w(ptr @d_ko)
  %kn_zh = call ptr @lang_korean_name_w(ptr @d_zh)
  %kn_zz = call ptr @lang_korean_name_w(ptr @d_zz)
  %eq_ko = call i32 @wstr_eq(ptr %kn_ko, ptr @w_ko_name)
  %k1 = icmp ne i32 %eq_ko, 0
  %k2 = icmp ne ptr %kn_zh, null
  %k3 = icmp eq ptr %kn_zz, null
  %ka = and i1 %k1, %k2
  %kb = and i1 %ka, %k3
  %rk = zext i1 %kb to i32
  call void @record(ptr @t_kn, i32 %rk)
  ret void
}

define internal void @test_json_settings() {
  %tb = alloca %struct.ByteBuf, align 8
  %sb = alloca %struct.ByteBuf, align 8
  %det = alloca [16 x i8], align 1
  %eu8 = alloca [128 x i8], align 1
  call void @buf_init(ptr %tb)
  call void @buf_init(ptr %sb)

  ; Translate response (including surrogate pair emoji + \n)
  %tl = call i32 @str_len(ptr @d_tr_json)
  %pok = call i32 @json_parse_translate_response(ptr @d_tr_json, i32 %tl, ptr %tb, ptr %det, i32 16)
  %dp = load ptr, ptr %tb, align 8
  %teq = call i32 @str_eq(ptr %dp, ptr @d_tr_exp)
  %deq = call i32 @str_eq(ptr %det, ptr @d_en)
  %t1 = icmp ne i32 %pok, 0
  %t2 = icmp ne i32 %teq, 0
  %t3 = icmp ne i32 %deq, 0
  %ta = and i1 %t1, %t2
  %tb_ok = and i1 %ta, %t3
  %rt = zext i1 %tb_ok to i32
  call void @record(ptr @t_json_tr, i32 %rt)
  call void @buf_free(ptr %tb)

  ; Languages response (filters usable_as_target: false)
  %ll = call i32 @str_len(ptr @d_lg_json)
  %lcnt = call i32 @json_parse_languages_response(ptr @d_lg_json, i32 %ll, ptr @g_langs_tmp, i32 16)
  %l0_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 0, i32 0
  %l1_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 1, i32 0
  %le0 = call i32 @str_eq_icase(ptr %l0_c, ptr @d_ko)
  %le1 = call i32 @str_eq_icase(ptr %l1_c, ptr @d_ja)
  %lok1 = icmp eq i32 %lcnt, 2
  %lok2 = icmp ne i32 %le0, 0
  %lok3 = icmp ne i32 %le1, 0
  %la = and i1 %lok1, %lok2
  %lb = and i1 %la, %lok3
  %rl = zext i1 %lb to i32
  call void @record(ptr @t_json_lg, i32 %rl)

  ; Error message extraction
  %el = call i32 @str_len(ptr @d_err_json)
  %en = call i32 @json_parse_error_message(ptr @d_err_json, i32 %el, ptr %eu8, i32 128)
  %eeq = call i32 @str_eq(ptr %eu8, ptr @d_err_exp)
  %re = icmp ne i32 %eeq, 0
  %rei = zext i1 %re to i32
  call void @record(ptr @t_json_er, i32 %rei)

  ; Settings round-trip
  call void @prefs_init_default(ptr @g_prefs_a)
  %afp = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 0
  %aip = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  store i32 0, ptr %afp, align 4 ; Pro
  store i32 2, ptr %aip, align 4 ; Korean
  %ser = call i32 @settings_serialize_json(ptr @g_prefs_a, ptr %sb)
  %sdata = load ptr, ptr %sb, align 8
  %slp = getelementptr %struct.ByteBuf, ptr %sb, i32 0, i32 1
  %slen = load i32, ptr %slp, align 4
  %prs = call i32 @settings_parse_json(ptr %sdata, i32 %slen, ptr @g_prefs_b)
  %bfp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 0
  %bip = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 1
  %bf = load i32, ptr %bfp, align 4
  %bi = load i32, ptr %bip, align 4
  %s_ok1 = icmp ne i32 %prs, 0
  %s_ok2 = icmp eq i32 %bf, 0
  %s_ok3 = icmp eq i32 %bi, 2
  %sa = and i1 %s_ok1, %s_ok2
  %sb2 = and i1 %sa, %s_ok3
  %rs = zext i1 %sb2 to i32
  call void @record(ptr @t_set_rt, i32 %rs)
  call void @buf_free(ptr %sb)

  ; Legacy settings migration (preferred_target_languages -> suggested_languages)
  %legl = call i32 @str_len(ptr @d_leg_json)
  %lpr = call i32 @settings_parse_json(ptr @d_leg_json, i32 %legl, ptr @g_prefs_b)
  %lsc_p = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 3
  %lsc = load i32, ptr %lsc_p, align 4
  %ls0 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 0
  %lseq = call i32 @str_eq_icase(ptr %ls0, ptr @d_ja)
  %lg1 = icmp eq i32 %lsc, 3
  %lg2 = icmp ne i32 %lseq, 0
  %lgok = and i1 %lg1, %lg2
  %rlg = zext i1 %lgok to i32
  call void @record(ptr @t_set_leg, i32 %rlg)

  ; API key validation
  %v1 = call i32 @settings_is_valid_api_key(ptr @d_key_ok)
  %v2 = call i32 @settings_is_valid_api_key(ptr @d_key_sp)
  %v3 = call i32 @settings_is_valid_api_key(ptr @d_key_nl)
  %v4 = call i32 @settings_is_valid_api_key(ptr @d_key_emp)
  %vo1 = icmp ne i32 %v1, 0
  %vo2 = icmp eq i32 %v2, 0
  %vo3 = icmp eq i32 %v3, 0
  %vo4 = icmp eq i32 %v4, 0
  %va = and i1 %vo1, %vo2
  %vb = and i1 %vo3, %vo4
  %vk = and i1 %va, %vb
  %rvk = zext i1 %vk to i32
  call void @record(ptr @t_apikey, i32 %rvk)
  ret void
}

define internal void @test_state_and_placement() {
  %anc = alloca %struct.PopupAnchor, align 4
  %rec = alloca [16 x i32], align 4
  %all = alloca [256 x i32], align 4
  %rcnt = alloca i32, align 4
  %acnt = alloca i32, align 4
  %wa = alloca %struct.WorkArea, align 4
  %px = alloca i32, align 4
  %py = alloca i32, align 4
  %pw = alloca i32, align 4
  %ph = alloca i32, align 4

  ; lang_same_family
  %sf1 = call i32 @lang_same_family(ptr @d_enus, ptr @d_engb)
  %sf2 = call i32 @lang_same_family(ptr @d_ko, ptr @d_enus)

  ; state_init with defaults (KO, EN-US suggested; 20 fallback langs; UI=KO)
  call void @prefs_init_default(ptr @g_prefs_a)
  call void @state_init(ptr @d_api_dummy, ptr @g_prefs_a, ptr %anc, i32 1, ptr null)
  %tgt0 = call ptr @state_target_language()
  %t0_ko = call i32 @str_eq_icase(ptr %tgt0, ptr @d_ko)

  ; Fallback away from KO -> EN-US
  %fb = call ptr @state_fallback_target(ptr @d_ko)
  %fb_en = call i32 @str_eq_icase(ptr %fb, ptr @d_enus)

  ; Translation cache
  %cp = call ptr @dp_alloc_zero(i64 16)
  %w_cp = call i32 @wstr_copy_local(ptr %cp, ptr @w_cached_txt)
  call void @state_store_translation(ptr @d_ko, ptr %cp)
  %got = call ptr @state_get_translation()
  %ceq = call i32 @wstr_eq(ptr %got, ptr @w_cached_txt)
  call void @state_clear_translations()
  %got2 = call ptr @state_get_translation()
  %cclr = icmp eq ptr %got2, null

  ; Korean substring search ("한국" -> finds KO in rec)
  call void @state_filter_languages(ptr @w_ko_sub, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %rc_v = load i32, ptr %rcnt, align 4
  %f_ok = icmp eq i32 %rc_v, 1

  %o1 = icmp ne i32 %sf1, 0
  %o2 = icmp eq i32 %sf2, 0
  %o3 = icmp ne i32 %t0_ko, 0
  %o4 = icmp ne i32 %fb_en, 0
  %o5 = icmp ne i32 %ceq, 0
  %p1 = and i1 %o1, %o2
  %p2 = and i1 %o3, %o4
  %p3 = and i1 %o5, %cclr
  %p4 = and i1 %p1, %p2
  %p5 = and i1 %p3, %f_ok
  %pall = and i1 %p4, %p5
  %rst = zext i1 %pall to i32
  call void @record(ptr @t_state, i32 %rst)

  ; Placement: shift_into + place_popup + place_center
  %sh1 = call i32 @place_shift_into(i32 1800, i32 0, i32 1920, i32 490) ; -> 1430
  %sh2 = call i32 @place_shift_into(i32 -50, i32 0, i32 1920, i32 490) ; -> 0
  store i32 0, ptr %wa, align 4
  %wt = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 1
  %wr = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 2
  %wb = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 3
  %ws = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 4
  store i32 0, ptr %wt, align 4
  store i32 1920, ptr %wr, align 4
  store i32 1040, ptr %wb, align 4
  store float 1.250000e+00, ptr %ws, align 4
  call void @place_center(ptr %wa, float 4.300000e+02, float 4.820000e+02, ptr %px, ptr %py, ptr %pw, ptr %ph)
  %cw_v = load i32, ptr %pw, align 4 ; round(430 * 1.25) = 538
  call void @place_popup(i32 1900, i32 1020, ptr %wa, float 4.900000e+02, float 2.900000e+02, ptr %px, ptr %py, ptr %pw, ptr %ph)
  %px_v = load i32, ptr %px, align 4
  %pw_v = load i32, ptr %pw, align 4
  %pr_v = add i32 %px_v, %pw_v
  %pl1 = icmp eq i32 %sh1, 1430
  %pl2 = icmp eq i32 %sh2, 0
  %pl3 = icmp eq i32 %cw_v, 538
  %pl4 = icmp sle i32 %pr_v, 1920
  %pla = and i1 %pl1, %pl2
  %plb = and i1 %pl3, %pl4
  %plc = and i1 %pla, %plb
  %rpl = zext i1 %plc to i32
  call void @record(ptr @t_place, i32 %rpl)
  ret void
}

define internal i32 @wstr_copy_local(ptr %dst, ptr %src) {
entry:
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %loop ]
  %sp = getelementptr i16, ptr %src, i64 %i
  %dp = getelementptr i16, ptr %dst, i64 %i
  %c = load i16, ptr %sp, align 2
  store i16 %c, ptr %dp, align 2
  %end = icmp eq i16 %c, 0
  %i1 = add i64 %i, 1
  br i1 %end, label %done, label %loop
done:
  ret i32 1
}

define internal void @test_platform_render_rsrc() {
  %canvas = alloca %struct.Canvas, align 8
  %pal = alloca %struct.Theme, align 4

  ; plat_paste_succeeded
  %ps1 = call i32 @plat_paste_succeeded(ptr @w_paste_a, ptr @w_paste_b)
  %ps2 = call i32 @plat_paste_succeeded(ptr @w_paste_a, ptr @w_paste_c)
  %po1 = icmp ne i32 %ps1, 0
  %po2 = icmp eq i32 %ps2, 0
  %pok = and i1 %po1, %po2
  %rp = zext i1 %pok to i32
  call void @record(ptr @t_paste, i32 %rp)

  ; Renderer color, SDF & DIB smoke test
  %cr = call i32 @render_color_to_colorref(i32 1122867) ; 0x112233 -> 0x332211 (3351057)
  %bl = call i32 @render_blend_pixel(i32 0, i32 16777215, float 1.0, float 1.0)
  %sdf_in = call float @render_rounded_box_sdf(float -5.0, float -5.0, float 4.0)
  %sdf_out = call float @render_rounded_box_sdf(float 6.0, float 8.0, float 4.0) ; 10 - 4 = 6.0
  call void @theme_build(ptr %pal, i32 1)
  %bg_dk = call i32 @theme_rgb(ptr %pal, i32 0)
  %dc = call ptr @render_begin_frame(i32 64, i32 64, i32 96, ptr %canvas)
  call void @canvas_clear(ptr %canvas, i32 %bg_dk)
  call void @canvas_fill_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, i32 28873, float 1.0)
  call void @canvas_stroke_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, float 1.0, i32 16777215, float 1.0)
  call void @canvas_draw_spinner(ptr %canvas, float 32.0, float 32.0, float 10.0, float 2.0, i32 3, i32 16777215)
  call void @canvas_draw_resize_grip(ptr %canvas, float 50.0, float 50.0, float 1.0, i32 13027014)
  %pix = load ptr, ptr %canvas, align 8
  %c_idx = getelementptr i32, ptr %pix, i64 650 ; inside filled rrect
  %c_px = load i32, ptr %c_idx, align 4
  %c_rgb = and i32 %c_px, 16777215
  ; Verify multi-DPI font cache keeps both 96 & 120 DPI HFONTs live simultaneously
  %f96a = call ptr @render_get_font(i32 0, i32 96)
  %f120 = call ptr @render_get_font(i32 0, i32 120)
  %f96b = call ptr @render_get_font(i32 0, i32 96)
  call void @render_destroy()

  %ro1 = icmp eq i32 %cr, 3351057
  %ro2 = icmp eq i32 %bl, -1
  %ro3 = fcmp olt float %sdf_in, 0.0
  %ro4 = fcmp ogt float %sdf_out, 5.0
  %ro5 = icmp ne ptr %dc, null
  %ro6 = icmp eq i32 %c_rgb, 28873
  %ro7 = icmp ne ptr %f96a, null
  %ro8 = icmp ne ptr %f120, null
  %ro9 = icmp ne ptr %f96a, %f120
  %ro10 = icmp eq ptr %f96a, %f96b
  %ra = and i1 %ro1, %ro2
  %rb = and i1 %ro3, %ro4
  %rc = and i1 %ro5, %ro6
  %rd = and i1 %ro7, %ro8
  %re = and i1 %ro9, %ro10
  %rab = and i1 %ra, %rb
  %rcd = and i1 %rc, %rd
  %rabc = and i1 %rab, %rcd
  %rall = and i1 %rabc, %re
  %rr = zext i1 %rall to i32
  call void @record(ptr @t_render, i32 %rr)

  ; Embedded .rsrc icons (1=app, 2=tray-light, 3=tray-dark)
  %hinst = call ptr @GetModuleHandleW(ptr null)
  %i1 = call ptr @LoadImageW(ptr %hinst, ptr inttoptr (i64 1 to ptr), i32 1, i32 32, i32 32, i32 0)
  %i2 = call ptr @LoadImageW(ptr %hinst, ptr inttoptr (i64 2 to ptr), i32 1, i32 16, i32 16, i32 0)
  %i3 = call ptr @LoadImageW(ptr %hinst, ptr inttoptr (i64 3 to ptr), i32 1, i32 16, i32 16, i32 0)
  %h1 = icmp ne ptr %i1, null
  %h2 = icmp ne ptr %i2, null
  %h3 = icmp ne ptr %i3, null
  %ha = and i1 %h1, %h2
  %hb = and i1 %ha, %h3
  %r1 = call i32 @DestroyIcon(ptr %i1)
  %r2 = call i32 @DestroyIcon(ptr %i2)
  %r3 = call i32 @DestroyIcon(ptr %i3)
  %ric = zext i1 %hb to i32
  call void @record(ptr @t_rsrc, i32 %ric)
  ret void
}

; ============================================================================
; Console Entry Point
; ============================================================================

define dso_local void @mainCRTStartup() {
entry:
  %sb = alloca %struct.ByteBuf, align 8
  call void @test_runtime()
  call void @test_i18n()
  call void @test_json_settings()
  call void @test_state_and_placement()
  call void @test_platform_render_rsrc()

  %p = load i32, ptr @g_pass, align 4
  %f = load i32, ptr @g_fail, align 4
  call void @buf_init(ptr %sb)
  %a1 = call i32 @buf_push_cstr(ptr %sb, ptr @s_sum1)
  %a2 = call i32 @buf_push_u32_dec(ptr %sb, i32 %p)
  %a3 = call i32 @buf_push_cstr(ptr %sb, ptr @s_sum2)
  %a4 = call i32 @buf_push_u32_dec(ptr %sb, i32 %f)
  %a5 = call i32 @buf_push_cstr(ptr %sb, ptr @s_sum3)
  %sp = load ptr, ptr %sb, align 8
  call void @print_cstr(ptr %sp)
  call void @buf_free(ptr %sb)

  %bad = icmp ne i32 %f, 0
  %code = select i1 %bad, i32 1, i32 0
  call void @ExitProcess(i32 %code)
  unreachable
}
