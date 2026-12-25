; test_runner_linux.ll -- Standalone Linux console unit test runner for DeepL-Popup.
; Links against lml/core, lml/json, lml/gfx, lml/http, lml/tray, lml/test,
; and DeepL-Popup portable + Linux IR modules (excluding tray_main_linux.ll).

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; External functions under test
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_floor_f32_to_i32_saturating(float)
declare i32 @lml_ceil_f32_to_i32_saturating(float)
declare i32 @lml_round_f32_to_i32_saturating(float)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq(ptr, ptr)
declare i32 @lml_str_eq_ascii_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_eq(ptr, ptr)
declare i32 @lml_wstr_find_bmp_icase(ptr, ptr)
declare i32 @lml_utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)

declare i32 @i18n_resolve(i32)
declare i32 @i18n_current()
declare void @i18n_set(i32)
declare ptr @ui_str_w(i32, i32)
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare ptr @lang_korean_name_w(ptr)

declare i32 @json_parse_translate_response(ptr, i32, ptr, ptr, i32)
declare i32 @json_parse_languages_response(ptr, i32, ptr, i32)
declare i32 @json_parse_error_message(ptr, i32, ptr, i32)
declare void @prefs_init_default(ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)
declare i32 @settings_is_valid_api_key(ptr)
declare void @settings_load_file(ptr)
declare i32 @settings_save_file(ptr, ptr, i32)
declare i32 @settings_load_api_key(ptr, i32, ptr, i32)

declare i32 @lang_same_family(ptr, ptr)
declare void @state_init(ptr, ptr, ptr, i32, ptr)
declare ptr @state_target_language()
declare ptr @state_fallback_target(ptr)
declare void @state_clear_translations()
declare ptr @state_get_translation()
declare void @state_store_translation(ptr, ptr)
declare void @state_filter_languages(ptr, ptr, ptr, ptr, ptr)
declare i32 @place_shift_into(i32, i32, i32, i32)
declare void @place_popup(i32, i32, ptr, float, float, ptr, ptr, ptr, ptr)
declare void @place_center(ptr, float, float, ptr, ptr, ptr, ptr)

declare i32 @plat_is_linux()
declare void @plat_build_tray_icon_argb_be(i32, ptr)

declare i32 @lml_color_to_colorref(i32)
declare i32 @lml_blend_pixel(i32, i32, float, float)
declare float @lml_rounded_box_sdf(float, float, float)
declare void @theme_build(ptr, i32)
declare i32 @theme_rgb(ptr, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @canvas_draw_spinner(ptr, float, float, float, float, i32, i32)
declare void @canvas_draw_resize_grip(ptr, float, float, float, i32)
declare void @render_measure_text(ptr, i32, i32, ptr, i32, ptr, ptr)
declare void @render_destroy()

; lml/test & POSIX helpers
declare void @lml_test_reset()
declare void @lml_test_record(ptr, i32)
declare i32 @lml_test_finish()
declare ptr @getenv(ptr)
declare i32 @setenv(ptr, ptr, i32)
declare i32 @unsetenv(ptr)
declare i32 @unlink(ptr)
declare i32 @rmdir(ptr)

; ============================================================================
; Stubs for tray_main_linux.ll callbacks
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

@g_prefs_a = internal global %struct.Preferences zeroinitializer, align 4
@g_prefs_b = internal global %struct.Preferences zeroinitializer, align 4
@g_langs_tmp = internal global [16 x %struct.LangEntry] zeroinitializer, align 2
@g_icon_dark = internal global [4096 x i8] zeroinitializer, align 4
@g_icon_light = internal global [4096 x i8] zeroinitializer, align 4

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
@t_render = private unnamed_addr constant [25 x i8] c"render_linux_cairo_smoke\00", align 1
@t_plat = private unnamed_addr constant [21 x i8] c"platform_linux_smoke\00", align 1

; Test data
@d_hello_ko = private unnamed_addr constant [16 x i8] c"Hello \ED\95\9C\EA\B5\AD\EC\96\B4\00", align 1
@d_ko = private unnamed_addr constant [3 x i8] c"KO\00", align 1
@d_enus = private unnamed_addr constant [6 x i8] c"EN-US\00", align 1
@d_engb = private unnamed_addr constant [6 x i8] c"en-gb\00", align 1
@d_zh = private unnamed_addr constant [8 x i8] c"ZH-HANS\00", align 1
@d_zz = private unnamed_addr constant [8 x i8] c"ZZ-NOPE\00", align 1
@d_ja = private unnamed_addr constant [3 x i8] c"JA\00", align 1
@w_ko_name = private unnamed_addr constant [4 x i16] [i16 54620, i16 44397, i16 50612, i16 0], align 2
@w_ko_sub = private unnamed_addr constant [3 x i16] [i16 54620, i16 44397, i16 0], align 2
@w_win_word = private unnamed_addr constant [8 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 0], align 2 ; "Windows"
@w_arg1 = private unnamed_addr constant [4 x i16] [i16 102, i16 111, i16 111, i16 0], align 2
@w_arg2 = private unnamed_addr constant [4 x i16] [i16 98, i16 97, i16 114, i16 0], align 2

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
@w_cached_txt = private unnamed_addr constant [5 x i16] [i16 68, i16 111, i16 110, i16 101, i16 0], align 2

@s_env_key_name = private unnamed_addr constant [15 x i8] c"DEEPL_AUTH_KEY\00", align 1
@s_env_key_val = private unnamed_addr constant [16 x i8] c"env-test-key:fx\00", align 1
@s_env_xdg_name = private unnamed_addr constant [16 x i8] c"XDG_CONFIG_HOME\00", align 1
@s_tmp_xdg = private unnamed_addr constant [26 x i8] c"/tmp/deepl-popup-test-cfg\00", align 1
@s_tmp_app = private unnamed_addr constant [38 x i8] c"/tmp/deepl-popup-test-cfg/deepl-popup\00", align 1
@s_tmp_set = private unnamed_addr constant [52 x i8] c"/tmp/deepl-popup-test-cfg/deepl-popup/settings.json\00", align 1

define internal void @record(ptr %name, i32 %ok) {
entry:
  call void @lml_test_record(ptr %name, i32 %ok)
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

; ============================================================================
; Individual Test Suites
; ============================================================================

define internal void @test_runtime() {
entry:
  %wbuf = alloca [64 x i16], align 2
  %u8buf = alloca [64 x i8], align 1

  %c1 = call i32 @lml_iclamp(i32 50, i32 0, i32 10)
  %c2 = call i32 @lml_floor_f32_to_i32_saturating(float -1.250000e+00)
  %c3 = call i32 @lml_ceil_f32_to_i32_saturating(float 1.250000e+00)
  %c4 = call i32 @lml_round_f32_to_i32_saturating(float 0x4004CCCCC0000000) ; 2.6f
  %ok1 = icmp eq i32 %c1, 10
  %ok2 = icmp eq i32 %c2, -2
  %ok3 = icmp eq i32 %c3, 2
  %ok4 = icmp eq i32 %c4, 3
  %a = and i1 %ok1, %ok2
  %b = and i1 %ok3, %ok4
  %all = and i1 %a, %b
  %r = zext i1 %all to i32
  call void @record(ptr @t_math, i32 %r)

  %n0 = call i32 @lml_str_len(ptr @d_hello_ko)
  %wn = call i32 @lml_utf8_to_utf16_buf(ptr @d_hello_ko, i32 %n0, ptr %wbuf, i32 64)
  %un = call i32 @lml_utf16_to_utf8_buf(ptr %wbuf, i32 %wn, ptr %u8buf, i32 64)
  %eq = call i32 @lml_str_eq(ptr %u8buf, ptr @d_hello_ko)
  %pos = call i32 @lml_wstr_find_bmp_icase(ptr %wbuf, ptr @w_ko_sub)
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
  %el = call i32 @lml_wstr_len(ptr %en_s)
  %kl = call i32 @lml_wstr_len(ptr %ko_s)
  %eok = icmp sgt i32 %el, 0
  %kok = icmp sgt i32 %kl, 0
  %both = and i1 %eok, %kok
  %acc1 = and i1 %acc, %both
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 28
  br i1 %more, label %ui_loop, label %fmt_chk
fmt_chk:
  ; Verify Linux overrides for UI strings 19 & 21 do not mention "Windows"
  %u19 = call ptr @ui_str_w(i32 19, i32 0)
  %u21 = call ptr @ui_str_w(i32 21, i32 0)
  %p19 = call i32 @lml_wstr_find_bmp_icase(ptr %u19, ptr @w_win_word)
  %p21 = call i32 @lml_wstr_find_bmp_icase(ptr %u21, ptr @w_win_word)
  %l19 = icmp slt i32 %p19, 0
  %l21 = icmp slt i32 %p21, 0
  %lok = and i1 %l19, %l21

  %f1 = call i32 @msg_format_w(i32 30, i32 0, ptr @w_arg1, ptr null, i32 0, ptr %out, i32 256)
  %f2 = call i32 @msg_format_w(i32 31, i32 1, ptr @w_arg1, ptr null, i32 503, ptr %out, i32 256)
  %f3 = call i32 @msg_format_w(i32 32, i32 0, ptr @w_arg1, ptr @w_arg2, i32 0, ptr %out, i32 256)
  %f1ok = icmp sgt i32 %f1, 10
  %f2ok = icmp sgt i32 %f2, 10
  %f3ok = icmp sgt i32 %f3, 10
  %fa = and i1 %f1ok, %f2ok
  %fb = and i1 %fa, %f3ok
  %fc = and i1 %fb, %lok
  %fin = and i1 %acc1, %fc
  %ri = zext i1 %fin to i32
  call void @record(ptr @t_i18n, i32 %ri)

  %kn_ko = call ptr @lang_korean_name_w(ptr @d_ko)
  %kn_zh = call ptr @lang_korean_name_w(ptr @d_zh)
  %kn_zz = call ptr @lang_korean_name_w(ptr @d_zz)
  %eq_ko = call i32 @lml_wstr_eq(ptr %kn_ko, ptr @w_ko_name)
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
entry:
  %tb = alloca %struct.ByteBuf, align 8
  %sb = alloca %struct.ByteBuf, align 8
  %det = alloca [16 x i8], align 1
  %eu8 = alloca [128 x i8], align 1
  call void @lml_buf_init(ptr %tb)
  call void @lml_buf_init(ptr %sb)

  %tl = call i32 @lml_str_len(ptr @d_tr_json)
  %pok = call i32 @json_parse_translate_response(ptr @d_tr_json, i32 %tl, ptr %tb, ptr %det, i32 16)
  %dp = load ptr, ptr %tb, align 8
  %teq = call i32 @lml_str_eq(ptr %dp, ptr @d_tr_exp)
  %deq = call i32 @lml_str_eq(ptr %det, ptr @d_en)
  %t1 = icmp ne i32 %pok, 0
  %t2 = icmp ne i32 %teq, 0
  %t3 = icmp ne i32 %deq, 0
  %ta = and i1 %t1, %t2
  %tb_ok = and i1 %ta, %t3
  %rt = zext i1 %tb_ok to i32
  call void @record(ptr @t_json_tr, i32 %rt)
  call void @lml_buf_free(ptr %tb)

  %ll = call i32 @lml_str_len(ptr @d_lg_json)
  %lcnt = call i32 @json_parse_languages_response(ptr @d_lg_json, i32 %ll, ptr @g_langs_tmp, i32 16)
  %l0_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 0, i32 0
  %l1_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 1, i32 0
  %le0 = call i32 @lml_str_eq_ascii_icase(ptr %l0_c, ptr @d_ko)
  %le1 = call i32 @lml_str_eq_ascii_icase(ptr %l1_c, ptr @d_ja)
  %lok1 = icmp eq i32 %lcnt, 2
  %lok2 = icmp ne i32 %le0, 0
  %lok3 = icmp ne i32 %le1, 0
  %la = and i1 %lok1, %lok2
  %lb = and i1 %la, %lok3
  %rl = zext i1 %lb to i32
  call void @record(ptr @t_json_lg, i32 %rl)

  %el = call i32 @lml_str_len(ptr @d_err_json)
  %en = call i32 @json_parse_error_message(ptr @d_err_json, i32 %el, ptr %eu8, i32 128)
  %eeq = call i32 @lml_str_eq(ptr %eu8, ptr @d_err_exp)
  %re = icmp ne i32 %eeq, 0
  %rei = zext i1 %re to i32
  call void @record(ptr @t_json_er, i32 %rei)

  call void @prefs_init_default(ptr @g_prefs_a)
  %afp = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 0
  %aip = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  store i32 0, ptr %afp, align 4
  store i32 2, ptr %aip, align 4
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
  call void @lml_buf_free(ptr %sb)

  %legl = call i32 @lml_str_len(ptr @d_leg_json)
  %lpr = call i32 @settings_parse_json(ptr @d_leg_json, i32 %legl, ptr @g_prefs_b)
  %lsc_p = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 3
  %lsc = load i32, ptr %lsc_p, align 4
  %ls0 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 0
  %lseq = call i32 @lml_str_eq_ascii_icase(ptr %ls0, ptr @d_ja)
  %lg1 = icmp eq i32 %lsc, 3
  %lg2 = icmp ne i32 %lseq, 0
  %lgok = and i1 %lg1, %lg2
  %rlg = zext i1 %lgok to i32
  call void @record(ptr @t_set_leg, i32 %rlg)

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
entry:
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

  %sf1 = call i32 @lang_same_family(ptr @d_enus, ptr @d_engb)
  %sf2 = call i32 @lang_same_family(ptr @d_ko, ptr @d_enus)

  call void @prefs_init_default(ptr @g_prefs_a)
  call void @state_init(ptr @d_api_dummy, ptr @g_prefs_a, ptr %anc, i32 1, ptr null)
  %tgt0 = call ptr @state_target_language()
  %t0_ko = call i32 @lml_str_eq_ascii_icase(ptr %tgt0, ptr @d_ko)

  %fb = call ptr @state_fallback_target(ptr @d_ko)
  %fb_en = call i32 @lml_str_eq_ascii_icase(ptr %fb, ptr @d_enus)

  %cp = call ptr @lml_alloc_zero(i64 16)
  %w_cp = call i32 @wstr_copy_local(ptr %cp, ptr @w_cached_txt)
  call void @state_store_translation(ptr @d_ko, ptr %cp)
  %got = call ptr @state_get_translation()
  %ceq = call i32 @lml_wstr_eq(ptr %got, ptr @w_cached_txt)
  call void @state_clear_translations()
  %got2 = call ptr @state_get_translation()
  %cclr = icmp eq ptr %got2, null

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

  %sh1 = call i32 @place_shift_into(i32 1800, i32 0, i32 1920, i32 490)
  %sh2 = call i32 @place_shift_into(i32 -50, i32 0, i32 1920, i32 490)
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
  %cw_v = load i32, ptr %pw, align 4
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

define internal void @test_linux_render_and_platform() {
entry:
  %canvas = alloca %struct.Canvas, align 8
  %pal = alloca %struct.Theme, align 4
  %mw = alloca i32, align 4
  %mh = alloca i32, align 4
  %key_buf = alloca [256 x i8], align 1
  %err_w = alloca [256 x i16], align 2
  %old_key = alloca [256 x i8], align 1
  %old_xdg = alloca [256 x i8], align 1

  ; 1. Cairo + Pango + lml/gfx SDF smoke test
  %cr = call i32 @lml_color_to_colorref(i32 1122867)
  %bl = call i32 @lml_blend_pixel(i32 0, i32 16777215, float 1.0, float 1.0)
  %sdf_in = call float @lml_rounded_box_sdf(float -5.0, float -5.0, float 4.0)
  %sdf_out = call float @lml_rounded_box_sdf(float 6.0, float 8.0, float 4.0)
  call void @theme_build(ptr %pal, i32 1)
  %bg_dk = call i32 @theme_rgb(ptr %pal, i32 0)
  %cairo = call ptr @render_begin_frame(i32 64, i32 64, i32 96, ptr %canvas)
  call void @lml_canvas_clear(ptr %canvas, i32 %bg_dk)
  call void @lml_canvas_fill_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, i32 28873, float 1.0)
  call void @lml_canvas_stroke_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, float 1.0, i32 16777215, float 1.0)
  call void @canvas_draw_spinner(ptr %canvas, float 32.0, float 32.0, float 10.0, float 2.0, i32 3, i32 16777215)
  call void @canvas_draw_resize_grip(ptr %canvas, float 50.0, float 50.0, float 1.0, i32 13027014)
  %pix = load ptr, ptr %canvas, align 8
  %c_idx = getelementptr i32, ptr %pix, i64 650
  %c_px = load i32, ptr %c_idx, align 4
  %c_rgb = and i32 %c_px, 16777215
  store i32 0, ptr %mw, align 4
  store i32 0, ptr %mh, align 4
  call void @render_measure_text(ptr null, i32 0, i32 96, ptr @w_ko_name, i32 0, ptr %mw, ptr %mh)
  %mw_v = load i32, ptr %mw, align 4
  %mh_v = load i32, ptr %mh, align 4
  call void @render_destroy()

  %ro1 = icmp eq i32 %cr, 3351057
  %ro2 = icmp eq i32 %bl, -1
  %ro3 = fcmp olt float %sdf_in, 0.0
  %ro4 = fcmp ogt float %sdf_out, 5.0
  %ro5 = icmp ne ptr %cairo, null
  %ro6 = icmp eq i32 %c_rgb, 28873
  %ro7 = icmp sgt i32 %mw_v, 0
  %ro8 = icmp sgt i32 %mh_v, 0
  %ra = and i1 %ro1, %ro2
  %rb = and i1 %ro3, %ro4
  %rc = and i1 %ro5, %ro6
  %rd = and i1 %ro7, %ro8
  %rab = and i1 %ra, %rb
  %rcd = and i1 %rc, %rd
  %rall = and i1 %rab, %rcd
  %rr = zext i1 %rall to i32
  call void @record(ptr @t_render, i32 %rr)

  ; 2. Linux platform, embedded tray icon ARGB-BE, DEEPL_AUTH_KEY env, & XDG settings file roundtrip
  %is_lin = call i32 @plat_is_linux()
  call void @plat_build_tray_icon_argb_be(i32 1, ptr @g_icon_dark)
  call void @plat_build_tray_icon_argb_be(i32 0, ptr @g_icon_light)

  ; Pixel 0 is transparent; pixel 3 (byte offset 12) is opaque (#FFFFFF dark, #0F2B46 light)
  %d_a0 = load i8, ptr @g_icon_dark, align 1
  %d_a3p = getelementptr [4096 x i8], ptr @g_icon_dark, i64 0, i64 12
  %d_r3p = getelementptr [4096 x i8], ptr @g_icon_dark, i64 0, i64 13
  %l_r3p = getelementptr [4096 x i8], ptr @g_icon_light, i64 0, i64 13
  %l_g3p = getelementptr [4096 x i8], ptr @g_icon_light, i64 0, i64 14
  %l_b3p = getelementptr [4096 x i8], ptr @g_icon_light, i64 0, i64 15
  %d_a3 = load i8, ptr %d_a3p, align 1
  %d_r3 = load i8, ptr %d_r3p, align 1
  %l_r3 = load i8, ptr %l_r3p, align 1
  %l_g3 = load i8, ptr %l_g3p, align 1
  %l_b3 = load i8, ptr %l_b3p, align 1

  ; Save & test DEEPL_AUTH_KEY override
  %prev_k = call ptr @getenv(ptr @s_env_key_name)
  %had_pk = icmp ne ptr %prev_k, null
  br i1 %had_pk, label %save_pk, label %test_env_k
save_pk:
  %cp_pk = call i32 @lml_str_copy(ptr %old_key, i32 256, ptr %prev_k)
  br label %test_env_k
test_env_k:
  %sk1 = call i32 @setenv(ptr @s_env_key_name, ptr @s_env_key_val, i32 1)
  %lk = call i32 @settings_load_api_key(ptr %key_buf, i32 256, ptr %err_w, i32 256)
  %keq = call i32 @lml_str_eq(ptr %key_buf, ptr @s_env_key_val)
  br i1 %had_pk, label %rest_pk, label %unset_pk
rest_pk:
  %rk1 = call i32 @setenv(ptr @s_env_key_name, ptr %old_key, i32 1)
  br label %test_xdg
unset_pk:
  %uk1 = call i32 @unsetenv(ptr @s_env_key_name)
  br label %test_xdg

test_xdg:
  ; Save & test XDG_CONFIG_HOME settings.json persistence
  %prev_x = call ptr @getenv(ptr @s_env_xdg_name)
  %had_px = icmp ne ptr %prev_x, null
  br i1 %had_px, label %save_px, label %do_xdg
save_px:
  %cp_px = call i32 @lml_str_copy(ptr %old_xdg, i32 256, ptr %prev_x)
  br label %do_xdg
do_xdg:
  %sx1 = call i32 @setenv(ptr @s_env_xdg_name, ptr @s_tmp_xdg, i32 1)
  call void @prefs_init_default(ptr @g_prefs_a)
  %pa_f = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 0
  %pa_i = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  store i32 0, ptr %pa_f, align 4
  store i32 2, ptr %pa_i, align 4
  %sav = call i32 @settings_save_file(ptr @g_prefs_a, ptr %err_w, i32 256)
  call void @prefs_init_default(ptr @g_prefs_b)
  call void @settings_load_file(ptr @g_prefs_b)
  %pb_f = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 0
  %pb_i = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 1
  %lbf = load i32, ptr %pb_f, align 4
  %lbi = load i32, ptr %pb_i, align 4
  %u1 = call i32 @unlink(ptr @s_tmp_set)
  %u2 = call i32 @rmdir(ptr @s_tmp_app)
  %u3 = call i32 @rmdir(ptr @s_tmp_xdg)
  br i1 %had_px, label %rest_px, label %unset_px
rest_px:
  %rx1 = call i32 @setenv(ptr @s_env_xdg_name, ptr %old_xdg, i32 1)
  br label %finish_plat
unset_px:
  %ux1 = call i32 @unsetenv(ptr @s_env_xdg_name)
  br label %finish_plat

finish_plat:
  %po1 = icmp eq i32 %is_lin, 1
  %po2 = icmp eq i8 %d_a0, 0
  %po3 = icmp eq i8 %d_a3, -1
  %po4 = icmp eq i8 %d_r3, -1
  %po5 = icmp eq i8 %l_r3, 15
  %po6 = icmp eq i8 %l_g3, 43
  %po7 = icmp eq i8 %l_b3, 70
  %po8 = icmp eq i32 %lk, 1
  %po9 = icmp ne i32 %keq, 0
  %po10 = icmp ne i32 %sav, 0
  %po11 = icmp eq i32 %lbf, 0
  %po12 = icmp eq i32 %lbi, 2
  %q1 = and i1 %po1, %po2
  %q2 = and i1 %po3, %po4
  %q3 = and i1 %po5, %po6
  %q4 = and i1 %po7, %po8
  %q5 = and i1 %po9, %po10
  %q6 = and i1 %po11, %po12
  %qa = and i1 %q1, %q2
  %qb = and i1 %q3, %q4
  %qc = and i1 %q5, %q6
  %qab = and i1 %qa, %qb
  %qall = and i1 %qab, %qc
  %rp = zext i1 %qall to i32
  call void @record(ptr @t_plat, i32 %rp)
  ret void
}

; ============================================================================
; Console Entry Point
; ============================================================================

define dso_local i32 @main(i32 %argc, ptr %argv) {
entry:
  call void @lml_test_reset()
  call void @test_runtime()
  call void @test_i18n()
  call void @test_json_settings()
  call void @test_state_and_placement()
  call void @test_linux_render_and_platform()
  %code = call i32 @lml_test_finish()
  ret i32 %code
}
