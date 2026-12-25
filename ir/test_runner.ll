; test_runner.ll -- Standalone console test runner for DeepL-Popup LLVM IR.
; Links against lml-pkg/lml-std + lml-pkg/lml-ext + ir/*.ll (excluding tray_main.ll) + deepl-popup.res.

%struct.Rect = type { i32, i32, i32, i32 }
%struct.ByteBuf = type { ptr, i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }
%struct.Preferences = type { i32, i32, [6 x [16 x i8]], i32, [256 x %struct.LangEntry], i32 }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; External functions under test
declare ptr @memset(ptr, i32, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_buf_push_cstr(ptr, ptr)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_floor_f32_to_i32_saturating(float)
declare i32 @lml_ceil_f32_to_i32_saturating(float)
declare i32 @lml_round_f32_to_i32_saturating(float)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_eq(ptr, ptr)
declare i32 @lml_str_eq_ascii_icase(ptr, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_format_u32_dec(ptr, i32, i32)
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

declare void @secure_zero_mem(ptr, i64)
declare i32 @json_build_translate_request(ptr, ptr, i32, ptr)
declare i32 @json_parse_translate_response(ptr, i32, ptr, ptr, i32)
declare i32 @json_parse_languages_response(ptr, i32, ptr, i32)
declare i32 @json_parse_error_message(ptr, i32, ptr, i32)
declare void @prefs_init_default(ptr)
declare i32 @settings_parse_json(ptr, i32, ptr)
declare i32 @settings_serialize_json(ptr, ptr)
declare void @settings_load_file(ptr)
declare i32 @settings_save_file(ptr, ptr, i32)
declare i32 @settings_load_api_key(ptr, i32, ptr, i32)
declare i32 @settings_is_valid_api_key(ptr)

declare i32 @lang_same_family(ptr, ptr)
declare void @state_init(ptr, ptr, ptr, i32, ptr)
declare void @state_set_language(i32)
declare ptr @state_target_language()
declare i32 @state_add_suggested(ptr)
declare ptr @state_fallback_target(ptr)
declare void @state_clear_translations()
declare void @state_set_source(ptr, ptr)
declare void @state_clear_source()
declare ptr @state_get_translation()
declare void @state_store_translation(ptr, ptr)
declare void @state_snapshot_preferences(ptr)
declare void @state_filter_languages(ptr, ptr, ptr, ptr, ptr)
declare i32 @place_shift_into(i32, i32, i32, i32)
declare void @place_popup(i32, i32, ptr, float, float, ptr, ptr, ptr, ptr)
declare void @place_center(ptr, float, float, ptr, ptr, ptr, ptr)

declare i32 @plat_paste_succeeded(ptr, ptr)
declare ptr @popup_format_crlf_alloc(ptr)
declare i32 @popup_init(ptr)
declare ptr @popup_hwnd()
declare void @popup_set_loading(i32)
declare void @popup_set_result(ptr, i32)
declare void @popup_set_error(ptr, ptr, i32)
declare void @popup_clear_error()
declare void @popup_detach_fonts()
declare i32 @settings_win_init(ptr)
declare ptr @settings_win_hwnd()
declare void @settings_win_set_message(ptr)
declare void @settings_win_detach_fonts()

declare i32 @lml_color_to_colorref(i32)
declare i32 @lml_blend_pixel(i32, i32, float, float)
declare float @lml_rounded_box_sdf(float, float, float)
declare ptr @theme_get(i32)
declare void @theme_build(ptr, i32)
declare i32 @theme_rgb(ptr, i32)
declare float @theme_a(ptr, i32)
declare ptr @render_get_font(i32, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @canvas_draw_spinner(ptr, float, float, float, float, i32, i32)
declare void @canvas_draw_resize_grip(ptr, float, float, float, i32)
declare void @render_measure_tooltip(ptr, float, i32, ptr, ptr, float, float, i32, i32, i32, i32, ptr)
declare i32 @render_measure_toast(ptr, float, i32, ptr, i32, i32, ptr)
declare void @render_destroy()

; lml/test & Win32 resource imports
declare void @lml_test_reset()
declare void @lml_test_record(ptr, i32)
declare i32 @lml_test_finish()
declare dllimport void @ExitProcess(i32)
declare dllimport ptr @GetModuleHandleW(ptr)
declare dllimport ptr @LoadImageW(ptr, ptr, i32, i32, i32, i32)
declare dllimport i32 @DestroyIcon(ptr)
declare dllimport ptr @GetDC(ptr)
declare dllimport i32 @ReleaseDC(ptr, ptr)
declare dllimport ptr @GetDlgItem(ptr, i32)
declare dllimport i64 @SendMessageW(ptr, i32, i64, i64)
declare dllimport i32 @GetWindowTextW(ptr, ptr, i32)
declare dllimport i32 @GetWindowTextLengthW(ptr)
declare dllimport i32 @DestroyWindow(ptr)
declare dllimport ptr @LoadCursorW(ptr, ptr)
declare dllimport ptr @GetCursor()
declare dllimport i32 @GetTempPathW(i32, ptr)
declare dllimport i64 @GetTickCount64()
declare dllimport i32 @CreateDirectoryW(ptr, ptr)
declare dllimport i32 @RemoveDirectoryW(ptr)
declare dllimport i32 @DeleteFileW(ptr)
declare dllimport i32 @GetFileAttributesW(ptr)
declare dllimport i32 @GetEnvironmentVariableW(ptr, ptr, i32)
declare dllimport i32 @SetEnvironmentVariableW(ptr, ptr)

@g_source_text_w = external global ptr
@g_language_count = external global i32

; ============================================================================
; Stubs for tray_main.ll callbacks
; ============================================================================

@g_cb_settings = internal global i32 0, align 4
@g_cb_replace = internal global i32 0, align 4
@g_cb_retry = internal global i32 0, align 4
@g_cb_save = internal global i32 0, align 4
@g_cb_save_iface = internal global i32 -1, align 4
@g_cb_cancel = internal global i32 0, align 4

define dso_local void @app_post_msg(i32 %k, i64 %w, i64 %l) { ret void }
define dso_local void @app_on_popup_hide() { ret void }
define dso_local void @app_on_popup_settings() {
  %n = load i32, ptr @g_cb_settings, align 4
  %n1 = add i32 %n, 1
  store i32 %n1, ptr @g_cb_settings, align 4
  ret void
}
define dso_local void @app_on_popup_language_selected(ptr %c) { ret void }
define dso_local void @app_on_popup_copy() { ret void }
define dso_local void @app_on_popup_replace() {
  %n = load i32, ptr @g_cb_replace, align 4
  %n1 = add i32 %n, 1
  store i32 %n1, ptr @g_cb_replace, align 4
  ret void
}
define dso_local void @app_on_popup_retry() {
  %n = load i32, ptr @g_cb_retry, align 4
  %n1 = add i32 %n, 1
  store i32 %n1, ptr @g_cb_retry, align 4
  ret void
}
define dso_local void @app_on_settings_save(ptr %k, i32 %f, i32 %s, i32 %i) {
  %n = load i32, ptr @g_cb_save, align 4
  %n1 = add i32 %n, 1
  store i32 %n1, ptr @g_cb_save, align 4
  store i32 %i, ptr @g_cb_save_iface, align 4
  ret void
}
define dso_local void @app_on_settings_cancel() {
  %n = load i32, ptr @g_cb_cancel, align 4
  %n1 = add i32 %n, 1
  store i32 %n1, ptr @g_cb_cancel, align 4
  ret void
}

; ============================================================================
; Test Harness Globals & Constants
; ============================================================================

@g_prefs_a = internal global %struct.Preferences zeroinitializer, align 4
@g_prefs_b = internal global %struct.Preferences zeroinitializer, align 4
@g_langs_tmp = internal global [16 x %struct.LangEntry] zeroinitializer, align 2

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
@t_json_edge = private unnamed_addr constant [16 x i8] c"json_edge_cases\00", align 1
@t_state_edge = private unnamed_addr constant [17 x i8] c"state_edge_cases\00", align 1
@t_crlf = private unnamed_addr constant [16 x i8] c"popup_crlf_norm\00", align 1
@t_theme = private unnamed_addr constant [19 x i8] c"theme_const_parity\00", align 1
@t_ren_edge = private unnamed_addr constant [19 x i8] c"render_edge_bounds\00", align 1
@t_sec_zero = private unnamed_addr constant [16 x i8] c"secure_zero_mem\00", align 1
@t_json_rb = private unnamed_addr constant [21 x i8] c"json_strict_rollback\00", align 1
@t_popup_gui = private unnamed_addr constant [16 x i8] c"popup_win32_gui\00", align 1
@t_set_io = private unnamed_addr constant [20 x i8] c"settings_io_and_env\00", align 1
@t_overlong = private unnamed_addr constant [25 x i8] c"json_overlong_lang_codes\00", align 1
@t_set_gui = private unnamed_addr constant [19 x i8] c"settings_win32_gui\00", align 1

@j_tr_bad_tail = private unnamed_addr constant [72 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22text\22:\22X\22,\22bad\22:?}]}\00", align 1
@j_tr_trunc = private unnamed_addr constant [62 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22text\22:\22X\22}\00", align 1
@j_tr_bad_after = private unnamed_addr constant [72 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22text\22:\22X\22}],\22bad\22:?}\00", align 1
@j_tr_bad_elem2 = private unnamed_addr constant [34 x i8] c"{\22translations\22:[{\22text\22:\22X\22},?]}\00", align 1
@j_tr_garb = private unnamed_addr constant [39 x i8] c"{\22translations\22:[{\22text\22:\22X\22}]}GARBAGE\00", align 1
@j_tr_multi_ok = private unnamed_addr constant [96 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22text\22:\22first\22},{\22text\22:\22second\22}],\22extra\22:1}\00", align 1
@j_tr_ctrl_det = private unnamed_addr constant [77 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22\5Cu0001EN\5Cu0007\22,\22text\22:\22ok\22}]}\00", align 1
@j_lg_empty_garb = private unnamed_addr constant [10 x i8] c"[]GARBAGE\00", align 1
@j_lg_garb = private unnamed_addr constant [63 x i8] c"[{\22lang\22:\22KO\22,\22name\22:\22Korean\22,\22usable_as_target\22:true}]GARBAGE\00", align 1
@j_set_empty_g = private unnamed_addr constant [10 x i8] c"{}GARBAGE\00", align 1
@j_set_garb = private unnamed_addr constant [30 x i8] c"{\22use_free_api\22:false}GARBAGE\00", align 1
@j_lg_ctrl_bad = private unnamed_addr constant [449 x i8] c"[{\22lang\22:\22\5Cu0001KO\5Cu0007\22,\22name\22:\22A\22,\22usable_as_target\22:true},{\22lang\22:\22KO\5Cu0001X\22,\22name\22:\22B\22,\22usable_as_target\22:true},{\22lang\22:\22EN US\22,\22name\22:\22C\22,\22usable_as_target\22:true},{\22lang\22:\22KO/BAD\22,\22name\22:\22D\22,\22usable_as_target\22:true},{\22lang\22:\22-KO\22,\22name\22:\22E\22,\22usable_as_target\22:true},{\22lang\22:\22KO-\22,\22name\22:\22F\22,\22usable_as_target\22:true},{\22lang\22:\22\5Ct EN-US \5Cr\5Cn\22,\22name\22:\22English\22,\22usable_as_target\22:true},{\22lang\22:\22es-419\22,\22name\22:\22Spanish\22,\22usable_as_target\22:true}]\00", align 1
@d_first = private unnamed_addr constant [6 x i8] c"first\00", align 1
@d_es419 = private unnamed_addr constant [7 x i8] c"es-419\00", align 1
@j_tr_dup_text = private unnamed_addr constant [52 x i8] c"{\22translations\22:[{\22text\22:\22first\22,\22text\22:\22second\22}]}\00", align 1
@j_tr_dup_empty = private unnamed_addr constant [46 x i8] c"{\22translations\22:[{\22text\22:\22first\22,\22text\22:\22\22}]}\00", align 1
@j_tr_dup_detnul = private unnamed_addr constant [97 x i8] c"{\22translations\22:[{\22detected_source_language\22:\22EN\22,\22detected_source_language\22:null,\22text\22:\22ok\22}]}\00", align 1
@j_tr_empty_arr = private unnamed_addr constant [20 x i8] c"{\22translations\22:[]}\00", align 1
@j_tr_null_det = private unnamed_addr constant [65 x i8] c"{\22translations\22:[{\22detected_source_language\22:null,\22text\22:\22ok\22}]}\00", align 1
@j_lg_overlong = private unnamed_addr constant [351 x i8] c"[{\22lang\22:\220123456789ABCDEF\22,\22name\22:\22TooLong\22,\22usable_as_target\22:true},{\22lang\22:\22KO             GARBAGE\22,\22name\22:\22TruncTrap\22,\22usable_as_target\22:true},{\22lang\22:\22EN\5Cu0000BAD\22,\22name\22:\22NulBad\22,\22usable_as_target\22:true},{\22lang\22:\220123456789ABCDE\22,\22name\22:\22Exact15\22,\22usable_as_target\22:true},{\22lang\22:\22        JA        \22,\22name\22:\22Japanese\22,\22usable_as_target\22:true}]\00", align 1
@j_set_overlong = private unnamed_addr constant [291 x i8] c"{\22suggested_languages\22:[\220123456789ABCDEF\22,\22KO             GARBAGE\22,\22EN\5Cu0000BAD\22,\220123456789ABCDE\22,\22 JA \22],\22target_languages\22:[{\22code\22:\220123456789ABCDEF\22,\22name\22:\22TooLong\22},{\22code\22:\22DE\5Cu0000X\22,\22name\22:\22NulBad\22},{\22code\22:\220123456789ABCDE\22,\22name\22:\22Exact15\22}],\22interface_language\22:\22en\5Cu0000bad\22}\00", align 1
@j_set_over_fb = private unnamed_addr constant [145 x i8] c"{\22suggested_languages\22:[\220123456789ABCDEF\22],\22auto_target\22:false,\22target_language_code\22:\220123456789ABCDEF\22,\22preferred_language_code\22:\22EN\5Cu0000X\22}\00", align 1
@d_code15 = private unnamed_addr constant [16 x i8] c"0123456789ABCDE\00", align 1
@d_empty_str = private unnamed_addr constant [1 x i8] c"\00", align 1
@j_set_nulls = private unnamed_addr constant [100 x i8] c"{\22use_free_api\22:false,\22suggested_languages\22:null,\22target_languages\22:null,\22interface_language\22:\22KO\22}\00", align 1
@j_set_ws_tgt = private unnamed_addr constant [115 x i8] c"{\22target_languages\22:[{\22code\22:\22   \22,\22name\22:\22Blank\22},{\22code\22:\22 JA \22,\22name\22:\22 Japanese \22}],\22interface_language\22:\22EN\22}\00", align 1
@d_pfx = private unnamed_addr constant [5 x i8] c"PRE:\00", align 1
@d_second = private unnamed_addr constant [7 x i8] c"second\00", align 1
@d_jp_name = private unnamed_addr constant [9 x i8] c"Japanese\00", align 1
@d_kr_name = private unnamed_addr constant [7 x i8] c"Korean\00", align 1
@d_env_key_exp = private unnamed_addr constant [16 x i8] c"env-test-key:fx\00", align 1
@w_gui_in = private unnamed_addr constant [9 x i16] [i16 97, i16 10, i16 98, i16 13, i16 99, i16 13, i16 10, i16 100, i16 0], align 2
@w_gui_exp = private unnamed_addr constant [11 x i16] [i16 97, i16 13, i16 10, i16 98, i16 13, i16 10, i16 99, i16 13, i16 10, i16 100, i16 0], align 2
@w_t_appdata = private unnamed_addr constant [8 x i16] [i16 65, i16 80, i16 80, i16 68, i16 65, i16 84, i16 65, i16 0], align 2
@w_t_env_key = private unnamed_addr constant [15 x i16] [i16 68, i16 69, i16 69, i16 80, i16 76, i16 95, i16 65, i16 85, i16 84, i16 72, i16 95, i16 75, i16 69, i16 89, i16 0], align 2
@w_t_env_val = private unnamed_addr constant [20 x i16] [i16 32, i16 32, i16 101, i16 110, i16 118, i16 45, i16 116, i16 101, i16 115, i16 116, i16 45, i16 107, i16 101, i16 121, i16 58, i16 102, i16 120, i16 32, i16 32, i16 0], align 2
@w_t_dp_pfx = private unnamed_addr constant [9 x i16] [i16 100, i16 112, i16 95, i16 116, i16 101, i16 115, i16 116, i16 95, i16 0], align 2
@w_t_appdir = private unnamed_addr constant [13 x i16] [i16 92, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2
@w_t_setjson = private unnamed_addr constant [15 x i16] [i16 92, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 46, i16 106, i16 115, i16 111, i16 110, i16 0], align 2
@w_t_tmpext = private unnamed_addr constant [5 x i16] [i16 46, i16 116, i16 109, i16 112, i16 0], align 2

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

; Edge-case test fixtures
@d_tr_longkey = private unnamed_addr constant [255 x i8] c"{\22aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\22:1,\22translations\22:[{\22bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\22:true,\22detected_source_language\22:\22EN-US-VERY-LONG-TAG-OVER-16\22,\22text\22:\22ok\22}]}\00", align 1
@d_ok_str = private unnamed_addr constant [3 x i8] c"ok\00", align 1
@d_lg_long = private unnamed_addr constant [288 x i8] c"[{\22kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk\22:0,\22lang\22:\22xxxxxxxxxxxxxxxxxxxxxxxx\22,\22name\22:\22nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn\22,\22usable_as_target\22:false},{\22lang\22:\22FR\22,\22name\22:\22French\22,\22usable_as_target\22:true}]\00", align 1
@d_fr = private unnamed_addr constant [3 x i8] c"FR\00", align 1
@d_set_bom = private unnamed_addr constant [166 x i8] c"\EF\BB\BF{\22use_free_api\22:false,\22uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu\22:[1,2],\22interface_language\22:null,\22suggested_languages\22:[\22FR\22]}\00", align 1
@d_err_ko = private unnamed_addr constant [111 x i8] c"{\22mmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmm\22:1,\22message\22:\22\ED\95\9C\EA\B8\80\ED\85\8C\EC\8A\A4\ED\8A\B8\22}\00", align 1
@d_han_u8 = private unnamed_addr constant [4 x i8] c"\ED\95\9C\00", align 1 ; "한"
@d_req_src = private unnamed_addr constant [8 x i8] c"a\22b\0Ac\5Cd\00", align 1
@d_req_exp = private unnamed_addr constant [43 x i8] c"{\22text\22:[\22a\5C\22b\5Cnc\5C\5Cd\22],\22target_lang\22:\22KO\22}\00", align 1

@w_empty_q = private unnamed_addr constant [1 x i16] [i16 0], align 2
@w_spaces_q = private unnamed_addr constant [4 x i16] [i16 32, i16 9, i16 32, i16 0], align 2
@w_jap_q = private unnamed_addr constant [4 x i16] [i16 106, i16 97, i16 112, i16 0], align 2 ; "jap"
@w_ger_q = private unnamed_addr constant [4 x i16] [i16 103, i16 101, i16 114, i16 0], align 2 ; "ger"
@w_korean_q = private unnamed_addr constant [7 x i16] [i16 107, i16 111, i16 114, i16 101, i16 97, i16 110, i16 0], align 2 ; "korean"
@w_key_c_t = private unnamed_addr constant [2 x i16] [i16 67, i16 0], align 2

@w_crlf_in1 = private unnamed_addr constant [6 x i16] [i16 97, i16 10, i16 98, i16 10, i16 99, i16 0], align 2 ; "a\nb\nc"
@w_crlf_ex1 = private unnamed_addr constant [8 x i16] [i16 97, i16 13, i16 10, i16 98, i16 13, i16 10, i16 99, i16 0], align 2 ; "a\r\nb\r\nc"
@w_crlf_in2 = private unnamed_addr constant [7 x i16] [i16 97, i16 13, i16 10, i16 98, i16 13, i16 10, i16 0], align 2 ; "a\r\nb\r\n"
@w_crlf_in3 = private unnamed_addr constant [9 x i16] [i16 97, i16 13, i16 98, i16 13, i16 10, i16 99, i16 10, i16 100, i16 0], align 2 ; "a\rb\r\nc\nd"
@w_crlf_ex3 = private unnamed_addr constant [11 x i16] [i16 97, i16 13, i16 10, i16 98, i16 13, i16 10, i16 99, i16 13, i16 10, i16 100, i16 0], align 2 ; "a\r\nb\r\nc\r\nd"
@w_crlf_in4 = private unnamed_addr constant [6 x i16] [i16 54620, i16 44544, i16 10, i16 -10179, i16 -8704, i16 0], align 2 ; "한글\n😀"
@w_crlf_ex4 = private unnamed_addr constant [7 x i16] [i16 54620, i16 44544, i16 13, i16 10, i16 -10179, i16 -8704, i16 0], align 2 ; "한글\r\n😀"

define internal void @record(ptr %name, i32 %ok) {
entry:
  call void @lml_test_record(ptr %name, i32 %ok)
  ret void
}

; ============================================================================
; Individual Test Suites
; ============================================================================

define internal void @test_runtime() {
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

  ; UTF-8 <-> UTF-16 round-trip + wstr_find_icase
  %wbuf = alloca [64 x i16], align 2
  %u8buf = alloca [64 x i8], align 1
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
  %tb = alloca %struct.ByteBuf, align 8
  %sb = alloca %struct.ByteBuf, align 8
  %det = alloca [16 x i8], align 1
  %eu8 = alloca [128 x i8], align 1
  call void @lml_buf_init(ptr %tb)
  call void @lml_buf_init(ptr %sb)

  ; Translate response (including surrogate pair emoji + \n)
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

  ; Languages response (filters usable_as_target: false)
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

  ; Error message extraction
  %el = call i32 @lml_str_len(ptr @d_err_json)
  %en = call i32 @json_parse_error_message(ptr @d_err_json, i32 %el, ptr %eu8, i32 128)
  %eeq = call i32 @lml_str_eq(ptr %eu8, ptr @d_err_exp)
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
  call void @lml_buf_free(ptr %sb)

  ; Legacy settings migration (preferred_target_languages -> suggested_languages)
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
  %t0_ko = call i32 @lml_str_eq_ascii_icase(ptr %tgt0, ptr @d_ko)

  ; Fallback away from KO -> EN-US
  %fb = call ptr @state_fallback_target(ptr @d_ko)
  %fb_en = call i32 @lml_str_eq_ascii_icase(ptr %fb, ptr @d_enus)

  ; Translation cache
  %cp = call ptr @lml_alloc_zero(i64 16)
  %w_cp = call i32 @wstr_copy_local(ptr %cp, ptr @w_cached_txt)
  call void @state_store_translation(ptr @d_ko, ptr %cp)
  %got = call ptr @state_get_translation()
  %ceq = call i32 @lml_wstr_eq(ptr %got, ptr @w_cached_txt)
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
  %cr = call i32 @lml_color_to_colorref(i32 1122867) ; 0x112233 -> 0x332211 (3351057)
  %bl = call i32 @lml_blend_pixel(i32 0, i32 16777215, float 1.0, float 1.0)
  %sdf_in = call float @lml_rounded_box_sdf(float -5.0, float -5.0, float 4.0)
  %sdf_out = call float @lml_rounded_box_sdf(float 6.0, float 8.0, float 4.0) ; 10 - 4 = 6.0
  call void @theme_build(ptr %pal, i32 1)
  %bg_dk = call i32 @theme_rgb(ptr %pal, i32 0)
  %dc = call ptr @render_begin_frame(i32 64, i32 64, i32 96, ptr %canvas)
  call void @lml_canvas_clear(ptr %canvas, i32 %bg_dk)
  call void @lml_canvas_fill_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, i32 28873, float 1.0)
  call void @lml_canvas_stroke_rrect(ptr %canvas, float 4.0, float 4.0, float 60.0, float 60.0, float 6.0, float 1.0, i32 16777215, float 1.0)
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
; Additional Edge-Case & Regression Test Suites
; ============================================================================

define internal void @test_json_edge_cases() nounwind {
entry:
  %tb = alloca %struct.ByteBuf, align 8
  %rb = alloca %struct.ByteBuf, align 8
  %eu8 = alloca [16 x i8], align 1
  call void @lml_buf_init(ptr %tb)
  call void @lml_buf_init(ptr %rb)

  ; 1. Long unknown keys (>64B) + det_cap==0 (null out_det) + long detected lang
  %ok1 = call i32 @json_parse_translate_response(ptr @d_tr_longkey, i32 254, ptr %tb, ptr null, i32 0)
  %t1d = load ptr, ptr %tb, align 8
  %t1eq = call i32 @lml_str_eq(ptr %t1d, ptr @d_ok_str)
  call void @lml_buf_free(ptr %tb)

  ; 2. Long unknown key + long lang/name on unusable entry in languages list
  %lcnt = call i32 @json_parse_languages_response(ptr @d_lg_long, i32 287, ptr @g_langs_tmp, i32 16)
  %l0_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 0, i32 0
  %l0eq = call i32 @lml_str_eq(ptr %l0_c, ptr @d_fr)

  ; 3. settings_parse_json with UTF-8 BOM + long unknown key + interface_language: null
  %sok = call i32 @settings_parse_json(ptr @d_set_bom, i32 165, ptr @g_prefs_b)
  %bfp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 0
  %bip = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 1
  %bsc = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 3
  %bs0 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 0
  %bf = load i32, ptr %bfp, align 4
  %bi = load i32, ptr %bip, align 4
  %bs_n = load i32, ptr %bsc, align 4
  %bs_eq = call i32 @lml_str_eq(ptr %bs0, ptr @d_fr)

  ; 4. json_parse_error_message UTF-8 boundary backup on small out_cap (5 -> 3 bytes "한", 3 -> 0 bytes "")
  %en5 = call i32 @json_parse_error_message(ptr @d_err_ko, i32 110, ptr %eu8, i32 5)
  %e5_eq = call i32 @lml_str_eq(ptr %eu8, ptr @d_han_u8)
  %en3 = call i32 @json_parse_error_message(ptr @d_err_ko, i32 110, ptr %eu8, i32 3)
  %e3_b0 = load i8, ptr %eu8, align 1

  ; 5. json_build_translate_request escaping + pre-reserve
  %rok = call i32 @json_build_translate_request(ptr %rb, ptr @d_req_src, i32 7, ptr @d_ko)
  %rd = load ptr, ptr %rb, align 8
  %req_eq = call i32 @lml_str_eq(ptr %rd, ptr @d_req_exp)
  call void @lml_buf_free(ptr %rb)

  %c1 = icmp ne i32 %ok1, 0
  %c2 = icmp ne i32 %t1eq, 0
  %c3 = icmp eq i32 %lcnt, 1
  %c4 = icmp ne i32 %l0eq, 0
  %c5 = icmp ne i32 %sok, 0
  %c6 = icmp eq i32 %bf, 0
  %c7 = icmp eq i32 %bi, 0
  %c8 = icmp eq i32 %bs_n, 1
  %c9 = icmp ne i32 %bs_eq, 0
  %c10 = icmp eq i32 %en5, 3
  %c11 = icmp ne i32 %e5_eq, 0
  %c12 = icmp eq i32 %en3, 0
  %c13 = icmp eq i8 %e3_b0, 0
  %c14 = icmp ne i32 %rok, 0
  %c15 = icmp ne i32 %req_eq, 0
  %g1 = and i1 %c1, %c2
  %g2 = and i1 %c3, %c4
  %g3 = and i1 %c5, %c6
  %g4 = and i1 %c7, %c8
  %g5 = and i1 %c9, %c10
  %g6 = and i1 %c11, %c12
  %g7 = and i1 %c13, %c14
  %h1 = and i1 %g1, %g2
  %h2 = and i1 %g3, %g4
  %h3 = and i1 %g5, %g6
  %h4 = and i1 %g7, %c15
  %i1 = and i1 %h1, %h2
  %i2 = and i1 %h3, %h4
  %all = and i1 %i1, %i2
  %res = zext i1 %all to i32
  call void @record(ptr @t_json_edge, i32 %res)
  ret void
}

define internal void @test_state_edge_cases() nounwind {
entry:
  %anc = alloca %struct.PopupAnchor, align 4
  %rec = alloca [16 x i32], align 4
  %all = alloca [256 x i32], align 4
  %rcnt = alloca i32, align 4
  %acnt = alloca i32, align 4
  %sb = alloca %struct.ByteBuf, align 8
  %z = call ptr @memset(ptr %anc, i32 0, i64 28)
  call void @lml_buf_init(ptr %sb)

  ; 1. Out-of-range counts in Preferences must clamp safely
  call void @prefs_init_default(ptr @g_prefs_a)
  %p_sc = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 3
  %p_tc = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 5
  store i32 99, ptr %p_sc, align 4
  store i32 -5, ptr %p_tc, align 4
  call void @state_init(ptr @d_api_dummy, ptr @g_prefs_a, ptr %anc, i32 0, ptr null) ; EN UI
  %lcnt = load i32, ptr @g_language_count, align 4

  ; 2. Promote JA, reject unknown ZZ-NOPE
  %a_ok = call i32 @state_add_suggested(ptr @d_ja)
  %a_no = call i32 @state_add_suggested(ptr @d_zz)
  %tgt = call ptr @state_target_language()
  %tgt_ja = call i32 @lml_str_eq_ascii_icase(ptr %tgt, ptr @d_ja)

  ; 3. Empty & whitespace-only filter in EN UI (rec=3, all=17, total=20)
  call void @state_filter_languages(ptr @w_empty_q, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %r0 = load i32, ptr %rcnt, align 4
  %a0 = load i32, ptr %acnt, align 4
  call void @state_filter_languages(ptr @w_spaces_q, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %r1 = load i32, ptr %rcnt, align 4
  %a1 = load i32, ptr %acnt, align 4

  ; 4. Non-empty filter in EN UI ("jap" -> rec=1, all=0; "ger" -> rec=0, all=1)
  call void @state_filter_languages(ptr @w_jap_q, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %rj = load i32, ptr %rcnt, align 4
  %aj = load i32, ptr %acnt, align 4
  call void @state_filter_languages(ptr @w_ger_q, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %rg = load i32, ptr %rcnt, align 4
  %ag = load i32, ptr %acnt, align 4

  ; 5. Switch to KO UI and verify English fallback search ("korean" matches KO in rec)
  call void @state_set_language(i32 1)
  call void @state_filter_languages(ptr @w_korean_q, ptr %rec, ptr %rcnt, ptr %all, ptr %acnt)
  %rk = load i32, ptr %rcnt, align 4
  %ak = load i32, ptr %acnt, align 4

  ; 6. Self-assignment in state_set_source & state_store_translation must NOT UAF
  %sp = call ptr @lml_alloc_zero(i64 16)
  %cs1 = call i32 @wstr_copy_local(ptr %sp, ptr @w_cached_txt)
  call void @state_set_source(ptr %sp, ptr null)
  call void @state_set_source(ptr %sp, ptr null)
  %sp_now = load ptr, ptr @g_source_text_w, align 8
  %sp_eq = call i32 @lml_wstr_eq(ptr %sp_now, ptr @w_cached_txt)

  %tp = call ptr @lml_alloc_zero(i64 16)
  %cs2 = call i32 @wstr_copy_local(ptr %tp, ptr @w_cached_txt)
  call void @state_store_translation(ptr @d_ja, ptr %tp)
  call void @state_store_translation(ptr @d_ja, ptr %tp)
  %tp_now = call ptr @state_get_translation()
  %tp_eq = call i32 @lml_wstr_eq(ptr %tp_now, ptr @w_cached_txt)
  call void @state_clear_source()

  ; 7. state_snapshot_preferences round-trips through serialize + parse
  call void @state_snapshot_preferences(ptr @g_prefs_a)
  %ser = call i32 @settings_serialize_json(ptr @g_prefs_a, ptr %sb)
  %sd = load ptr, ptr %sb, align 8
  %slp = getelementptr %struct.ByteBuf, ptr %sb, i32 0, i32 1
  %sl = load i32, ptr %slp, align 4
  %prs = call i32 @settings_parse_json(ptr %sd, i32 %sl, ptr @g_prefs_b)
  %btcp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 5
  %btc = load i32, ptr %btcp, align 4
  call void @lml_buf_free(ptr %sb)

  %o1 = icmp eq i32 %lcnt, 20
  %o2 = icmp eq i32 %a_ok, 1
  %o3 = icmp eq i32 %a_no, 0
  %o4 = icmp ne i32 %tgt_ja, 0
  %o5 = icmp eq i32 %r0, 3
  %o6 = icmp eq i32 %a0, 17
  %o7 = icmp eq i32 %r1, 3
  %o8 = icmp eq i32 %a1, 17
  %o9 = icmp eq i32 %rj, 1
  %o10 = icmp eq i32 %aj, 0
  %o11 = icmp eq i32 %rg, 0
  %o12 = icmp eq i32 %ag, 1
  %o13 = icmp eq i32 %rk, 1
  %o14 = icmp eq i32 %ak, 0
  %o15 = icmp ne i32 %sp_eq, 0
  %o16 = icmp ne i32 %tp_eq, 0
  %o17 = icmp ne i32 %ser, 0
  %o18 = icmp ne i32 %prs, 0
  %o19 = icmp eq i32 %btc, 20
  %p1 = and i1 %o1, %o2
  %p2 = and i1 %o3, %o4
  %p3 = and i1 %o5, %o6
  %p4 = and i1 %o7, %o8
  %p5 = and i1 %o9, %o10
  %p6 = and i1 %o11, %o12
  %p7 = and i1 %o13, %o14
  %p8 = and i1 %o15, %o16
  %p9 = and i1 %o17, %o18
  %q1 = and i1 %p1, %p2
  %q2 = and i1 %p3, %p4
  %q3 = and i1 %p5, %p6
  %q4 = and i1 %p7, %p8
  %q5 = and i1 %p9, %o19
  %r_a = and i1 %q1, %q2
  %r_b = and i1 %q3, %q4
  %r_ab = and i1 %r_a, %r_b
  %fin = and i1 %r_ab, %q5
  %res = zext i1 %fin to i32
  call void @record(ptr @t_state_edge, i32 %res)
  ret void
}

define internal void @test_popup_crlf() nounwind {
entry:
  %p0 = call ptr @popup_format_crlf_alloc(ptr null)
  %p_e = call ptr @popup_format_crlf_alloc(ptr @w_empty_q)
  %p1 = call ptr @popup_format_crlf_alloc(ptr @w_crlf_in1)
  %p2 = call ptr @popup_format_crlf_alloc(ptr @w_crlf_in2)
  %p3 = call ptr @popup_format_crlf_alloc(ptr @w_crlf_in3)
  %p4 = call ptr @popup_format_crlf_alloc(ptr @w_crlf_in4)

  %c0 = icmp eq ptr %p0, null
  %ce1 = icmp ne ptr %p_e, null
  %el = call i32 @lml_wstr_len(ptr %p_e)
  %ce2 = icmp eq i32 %el, 0
  %eq1 = call i32 @lml_wstr_eq(ptr %p1, ptr @w_crlf_ex1)
  %eq2 = call i32 @lml_wstr_eq(ptr %p2, ptr @w_crlf_in2)
  %eq3 = call i32 @lml_wstr_eq(ptr %p3, ptr @w_crlf_ex3)
  %eq4 = call i32 @lml_wstr_eq(ptr %p4, ptr @w_crlf_ex4)

  call void @lml_free(ptr %p_e)
  call void @lml_free(ptr %p1)
  call void @lml_free(ptr %p2)
  call void @lml_free(ptr %p3)
  call void @lml_free(ptr %p4)

  %c1 = icmp ne i32 %eq1, 0
  %c2 = icmp ne i32 %eq2, 0
  %c3 = icmp ne i32 %eq3, 0
  %c4 = icmp ne i32 %eq4, 0
  %a = and i1 %c0, %ce1
  %b = and i1 %ce2, %c1
  %c = and i1 %c2, %c3
  %ab = and i1 %a, %b
  %cd = and i1 %c, %c4
  %all = and i1 %ab, %cd
  %res = zext i1 %all to i32
  call void @record(ptr @t_crlf, i32 %res)
  ret void
}

define internal void @test_theme_and_render_edges() nounwind {
entry:
  %pal = alloca %struct.Theme, align 4
  %rc0 = alloca %struct.Rect, align 4
  %rc1 = alloca %struct.Rect, align 4
  %trc0 = alloca %struct.Rect, align 4
  %trc1 = alloca %struct.Rect, align 4
  br label %mode_loop
mode_loop:
  %dark = phi i32 [ 0, %entry ], [ %dark1, %mode_next ]
  %ok_m = phi i1 [ true, %entry ], [ %ok_s1, %mode_next ]
  call void @theme_build(ptr %pal, i32 %dark)
  %tp = call ptr @theme_get(i32 %dark)
  br label %slot_loop
slot_loop:
  %si = phi i32 [ 0, %mode_loop ], [ %si1, %slot_loop ]
  %ok_s = phi i1 [ %ok_m, %mode_loop ], [ %ok_s1, %slot_loop ]
  %r_b = call i32 @theme_rgb(ptr %pal, i32 %si)
  %r_g = call i32 @theme_rgb(ptr %tp, i32 %si)
  %a_b = call float @theme_a(ptr %pal, i32 %si)
  %a_g = call float @theme_a(ptr %tp, i32 %si)
  %eq_r = icmp eq i32 %r_b, %r_g
  %eq_a = fcmp oeq float %a_b, %a_g
  %eq_both = and i1 %eq_r, %eq_a
  %ok_s1 = and i1 %ok_s, %eq_both
  %si1 = add i32 %si, 1
  %smore = icmp slt i32 %si1, 34
  br i1 %smore, label %slot_loop, label %mode_next
mode_next:
  %dark1 = add i32 %dark, 1
  %mmore = icmp slt i32 %dark1, 2
  br i1 %mmore, label %mode_loop, label %rec_theme
rec_theme:
  ; Verify concrete sentinel colors in light (0) and dark (1) palettes so check is non-tautological
  %tl = call ptr @theme_get(i32 0)
  %td = call ptr @theme_get(i32 1)
  %l_card = call i32 @theme_rgb(ptr %tl, i32 0)
  %d_card = call i32 @theme_rgb(ptr %td, i32 0)
  %l_surf = call i32 @theme_rgb(ptr %tl, i32 1)
  %d_surf = call i32 @theme_rgb(ptr %td, i32 1)
  %l_foc = call i32 @theme_rgb(ptr %tl, i32 24)
  %d_foc = call i32 @theme_rgb(ptr %td, i32 24)
  %sc1 = icmp eq i32 %l_card, 16119285 ; #f5f5f5
  %sc2 = icmp eq i32 %d_card, 2697513  ; #292929
  %sc3 = icmp eq i32 %l_surf, 16777215 ; #ffffff
  %sc4 = icmp eq i32 %d_surf, 2697513  ; #292929
  %sc5 = icmp eq i32 %l_foc, 28873     ; #0070c9
  %sc6 = icmp eq i32 %d_foc, 16777215  ; #ffffff
  %sa = and i1 %sc1, %sc2
  %sb = and i1 %sc3, %sc4
  %sc = and i1 %sc5, %sc6
  %sab = and i1 %sa, %sb
  %sabc = and i1 %sab, %sc
  %theme_ok = and i1 %ok_s1, %sabc
  %rt = zext i1 %theme_ok to i32
  call void @record(ptr @t_theme, i32 %rt)

  ; Render edge bounds (0-width and tiny windows)
  %dc = call ptr @GetDC(ptr null)
  %m0 = call i32 @render_measure_toast(ptr %dc, float 1.0, i32 96, ptr @w_cached_txt, i32 0, i32 0, ptr %rc0)
  %m1 = call i32 @render_measure_toast(ptr %dc, float 1.0, i32 96, ptr @w_cached_txt, i32 10, i32 10, ptr %rc1)
  %r1l = load i32, ptr %rc1, align 4
  %r1t_p = getelementptr %struct.Rect, ptr %rc1, i64 0, i32 1
  %r1r_p = getelementptr %struct.Rect, ptr %rc1, i64 0, i32 2
  %r1b_p = getelementptr %struct.Rect, ptr %rc1, i64 0, i32 3
  %r1t = load i32, ptr %r1t_p, align 4
  %r1r = load i32, ptr %r1r_p, align 4
  %r1b = load i32, ptr %r1b_p, align 4

  call void @render_measure_tooltip(ptr %dc, float 1.0, i32 96, ptr @w_cached_txt, ptr @w_key_c_t, float 20.0, float 20.0, i32 0, i32 0, i32 0, i32 0, ptr %trc0)
  %t0r_p = getelementptr %struct.Rect, ptr %trc0, i64 0, i32 2
  %t0r = load i32, ptr %t0r_p, align 4
  call void @render_measure_tooltip(ptr %dc, float 1.0, i32 96, ptr @w_cached_txt, ptr @w_key_c_t, float 20.0, float 20.0, i32 0, i32 0, i32 400, i32 250, ptr %trc1)
  %t1l = load i32, ptr %trc1, align 4
  %t1t_p = getelementptr %struct.Rect, ptr %trc1, i64 0, i32 1
  %t1r_p = getelementptr %struct.Rect, ptr %trc1, i64 0, i32 2
  %t1b_p = getelementptr %struct.Rect, ptr %trc1, i64 0, i32 3
  %t1t = load i32, ptr %t1t_p, align 4
  %t1r = load i32, ptr %t1r_p, align 4
  %t1b = load i32, ptr %t1b_p, align 4
  %rdc = call i32 @ReleaseDC(ptr null, ptr %dc)
  call void @render_destroy()

  %e1 = icmp eq i32 %m0, 0
  %e2 = icmp eq i32 %m1, 1
  %e3 = icmp slt i32 %r1l, %r1r
  %e4 = icmp slt i32 %r1t, %r1b
  %e5 = icmp eq i32 %t0r, 0
  %e6 = icmp sge i32 %t1l, 0
  %e7 = icmp slt i32 %t1l, %t1r
  %e8 = icmp sle i32 %t1r, 400
  %e9 = icmp sge i32 %t1t, 0
  %e10 = icmp slt i32 %t1t, %t1b
  %e11 = icmp sle i32 %t1b, 250
  %ea = and i1 %e1, %e2
  %eb = and i1 %e3, %e4
  %ec = and i1 %e5, %e6
  %ed = and i1 %e7, %e8
  %ee = and i1 %e9, %e10
  %eab = and i1 %ea, %eb
  %ecd = and i1 %ec, %ed
  %eef = and i1 %ee, %e11
  %e14 = and i1 %eab, %ecd
  %eall = and i1 %e14, %eef
  %re = zext i1 %eall to i32
  call void @record(ptr @t_ren_edge, i32 %re)
  ret void
}

define internal void @test_secure_zero() nounwind {
entry:
  %buf = alloca [32 x i8], align 1
  %f = call ptr @memset(ptr %buf, i32 90, i64 32)
  call void @secure_zero_mem(ptr null, i64 32)
  call void @secure_zero_mem(ptr %buf, i64 0)
  %b0_pre = load i8, ptr %buf, align 1
  call void @secure_zero_mem(ptr %buf, i64 32)
  %pre_ok = icmp eq i8 %b0_pre, 90
  br label %chk_loop
chk_loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %chk_loop ]
  %acc = phi i1 [ %pre_ok, %entry ], [ %acc1, %chk_loop ]
  %bp = getelementptr [32 x i8], ptr %buf, i64 0, i64 %i
  %v = load i8, ptr %bp, align 1
  %is0 = icmp eq i8 %v, 0
  %acc1 = and i1 %acc, %is0
  %i1 = add nuw i64 %i, 1
  %more = icmp ult i64 %i1, 32
  br i1 %more, label %chk_loop, label %done
done:
  %res = zext i1 %acc1 to i32
  call void @record(ptr @t_sec_zero, i32 %res)
  ret void
}

define internal void @test_json_strict_rollback() nounwind {
entry:
  %b1 = alloca %struct.ByteBuf, align 8
  %b1_emp = alloca %struct.ByteBuf, align 8
  %b2 = alloca %struct.ByteBuf, align 8
  %b2_emp = alloca %struct.ByteBuf, align 8
  %b2_pfx = alloca %struct.ByteBuf, align 8
  %b3 = alloca %struct.ByteBuf, align 8
  %b4 = alloca %struct.ByteBuf, align 8
  %b5 = alloca %struct.ByteBuf, align 8
  %req = alloca %struct.ByteBuf, align 8
  %det = alloca [16 x i8], align 1
  call void @lml_buf_init(ptr %b1)
  call void @lml_buf_init(ptr %b1_emp)
  call void @lml_buf_init(ptr %b2)
  call void @lml_buf_init(ptr %b2_emp)
  call void @lml_buf_init(ptr %b2_pfx)
  call void @lml_buf_init(ptr %b3)
  call void @lml_buf_init(ptr %b4)
  call void @lml_buf_init(ptr %b5)
  call void @lml_buf_init(ptr %req)

  ; 1) Malformed tail after "text" & "detected_source_language" must fail, roll back length AND restore NUL
  %pp = call i32 @lml_buf_push_cstr(ptr %b1, ptr @d_pfx)
  %r1 = call i32 @json_parse_translate_response(ptr @j_tr_bad_tail, i32 71, ptr %b1, ptr %det, i32 16)
  %b1_dp = getelementptr %struct.ByteBuf, ptr %b1, i32 0, i32 0
  %b1_lp = getelementptr %struct.ByteBuf, ptr %b1, i32 0, i32 1
  %b1_d = load ptr, ptr %b1_dp, align 8
  %b1_len = load i32, ptr %b1_lp, align 4
  %eq1 = call i32 @lml_str_eq(ptr %b1_d, ptr @d_pfx)
  %det0 = load i8, ptr %det, align 1
  ; Same failure rollback starting from an empty ByteBuf (allocates on "X", must NUL-terminate at 0)
  %r1e = call i32 @json_parse_translate_response(ptr @j_tr_bad_tail, i32 71, ptr %b1_emp, ptr %det, i32 16)
  %b1e_dp = getelementptr %struct.ByteBuf, ptr %b1_emp, i32 0, i32 0
  %b1e_lp = getelementptr %struct.ByteBuf, ptr %b1_emp, i32 0, i32 1
  %b1e_d = load ptr, ptr %b1e_dp, align 8
  %b1e_len = load i32, ptr %b1e_lp, align 4
  %eq1e = call i32 @lml_str_eq(ptr %b1e_d, ptr @d_empty_str)
  %c1 = icmp eq i32 %r1, 0
  %c2_a = icmp eq i32 %b1_len, 4
  %c2_b = icmp ne i32 %eq1, 0
  %c2_c = icmp eq i32 %r1e, 0
  %c2_d = icmp eq i32 %b1e_len, 0
  %c2_e = icmp ne ptr %b1e_d, null
  %c2_f = icmp ne i32 %eq1e, 0
  %c2_ab = and i1 %c2_a, %c2_b
  %c2_cd = and i1 %c2_c, %c2_d
  %c2_ef = and i1 %c2_e, %c2_f
  %c2_0 = and i1 %c2_ab, %c2_cd
  %c2 = and i1 %c2_0, %c2_ef
  %c3 = icmp eq i8 %det0, 0

  ; 2) Duplicate "text" key replaces instead of concatenating, including when 2nd value is ""
  %r2 = call i32 @json_parse_translate_response(ptr @j_tr_dup_text, i32 51, ptr %b2, ptr %det, i32 16)
  %b2_dp = getelementptr %struct.ByteBuf, ptr %b2, i32 0, i32 0
  %b2_lp = getelementptr %struct.ByteBuf, ptr %b2, i32 0, i32 1
  %b2_d = load ptr, ptr %b2_dp, align 8
  %b2_l = load i32, ptr %b2_lp, align 4
  %eq2 = call i32 @lml_str_eq(ptr %b2_d, ptr @d_second)
  ; Duplicate "text" with 2nd = "" on empty buf -> len 0 AND data[0] == 0
  %r2e = call i32 @json_parse_translate_response(ptr @j_tr_dup_empty, i32 45, ptr %b2_emp, ptr %det, i32 16)
  %b2e_dp = getelementptr %struct.ByteBuf, ptr %b2_emp, i32 0, i32 0
  %b2e_lp = getelementptr %struct.ByteBuf, ptr %b2_emp, i32 0, i32 1
  %b2e_d = load ptr, ptr %b2e_dp, align 8
  %b2e_l = load i32, ptr %b2e_lp, align 4
  %eq2e = call i32 @lml_str_eq(ptr %b2e_d, ptr @d_empty_str)
  ; Duplicate "text" with 2nd = "" on pre-populated "PRE:" buf -> len 4 AND data == "PRE:"
  %pp2 = call i32 @lml_buf_push_cstr(ptr %b2_pfx, ptr @d_pfx)
  %r2p = call i32 @json_parse_translate_response(ptr @j_tr_dup_empty, i32 45, ptr %b2_pfx, ptr %det, i32 16)
  %b2p_dp = getelementptr %struct.ByteBuf, ptr %b2_pfx, i32 0, i32 0
  %b2p_lp = getelementptr %struct.ByteBuf, ptr %b2_pfx, i32 0, i32 1
  %b2p_d = load ptr, ptr %b2p_dp, align 8
  %b2p_l = load i32, ptr %b2p_lp, align 4
  %eq2p = call i32 @lml_str_eq(ptr %b2p_d, ptr @d_pfx)
  %c4_a = icmp eq i32 %r2, 1
  %c4_b = icmp eq i32 %r2e, 1
  %c4_c = icmp eq i32 %b2e_l, 0
  %c4_d = icmp ne ptr %b2e_d, null
  %c4_e = icmp ne i32 %eq2e, 0
  %c4_ab = and i1 %c4_a, %c4_b
  %c4_cd = and i1 %c4_c, %c4_d
  %c4_0 = and i1 %c4_ab, %c4_cd
  %c4 = and i1 %c4_0, %c4_e
  %c5_a = icmp eq i32 %b2_l, 6
  %c5_b = icmp eq i32 %r2p, 1
  %c5_c = icmp eq i32 %b2p_l, 4
  %c5_d = icmp ne i32 %eq2p, 0
  %c5_ab = and i1 %c5_a, %c5_b
  %c5_cd = and i1 %c5_c, %c5_d
  %c5 = and i1 %c5_ab, %c5_cd
  %c6 = icmp ne i32 %eq2, 0

  ; 3) Empty translations array -> 0; null detected_source_language -> 1 with empty det;
  ;    duplicate detected_source_language ("EN" then null) -> clears det; null out_text_buf -> 0
  %r3 = call i32 @json_parse_translate_response(ptr @j_tr_empty_arr, i32 19, ptr %b3, ptr %det, i32 16)
  %r4 = call i32 @json_parse_translate_response(ptr @j_tr_null_det, i32 64, ptr %b4, ptr %det, i32 16)
  %b4_dp = getelementptr %struct.ByteBuf, ptr %b4, i32 0, i32 0
  %b4_d = load ptr, ptr %b4_dp, align 8
  %eq4 = call i32 @lml_str_eq(ptr %b4_d, ptr @d_ok_str)
  %det4 = load i8, ptr %det, align 1
  %r5 = call i32 @json_parse_translate_response(ptr @j_tr_dup_detnul, i32 96, ptr %b5, ptr %det, i32 16)
  %b5_dp = getelementptr %struct.ByteBuf, ptr %b5, i32 0, i32 0
  %b5_d = load ptr, ptr %b5_dp, align 8
  %eq5 = call i32 @lml_str_eq(ptr %b5_d, ptr @d_ok_str)
  %det5 = load i8, ptr %det, align 1
  %r_nullb = call i32 @json_parse_translate_response(ptr @j_tr_null_det, i32 64, ptr null, ptr %det, i32 16)
  %c7_a = icmp eq i32 %r3, 0
  %c7_b = icmp eq i32 %r_nullb, 0
  %c7 = and i1 %c7_a, %c7_b
  %c8_a = icmp eq i32 %r4, 1
  %c8_b = icmp eq i32 %r5, 1
  %c8 = and i1 %c8_a, %c8_b
  %c9_a = icmp ne i32 %eq4, 0
  %c9_b = icmp ne i32 %eq5, 0
  %c9 = and i1 %c9_a, %c9_b
  %c10_a = icmp eq i8 %det4, 0
  %c10_b = icmp eq i8 %det5, 0
  %c10 = and i1 %c10_a, %c10_b

  ; 4) settings_parse_json: null arrays, whitespace-only target skipped + trimmed, case-insensitive interface_language
  %rs1 = call i32 @settings_parse_json(ptr @j_set_nulls, i32 99, ptr @g_prefs_a)
  %if1_p = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  %if1 = load i32, ptr %if1_p, align 4
  %fr1 = load i32, ptr @g_prefs_a, align 4
  %rs2 = call i32 @settings_parse_json(ptr @j_set_ws_tgt, i32 114, ptr @g_prefs_b)
  %if2_p = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 1
  %if2 = load i32, ptr %if2_p, align 4
  %tc2_p = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 5
  %tc2 = load i32, ptr %tc2_p, align 4
  %t0_c = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 4, i32 0, i32 0
  %t0_n = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 4, i32 0, i32 1
  %eq_tc = call i32 @lml_str_eq(ptr %t0_c, ptr @d_ja)
  %eq_tn = call i32 @lml_str_eq(ptr %t0_n, ptr @d_jp_name)

  ; 5) json_build_translate_request rejects negative length, null non-empty text, and null buf
  %rn1 = call i32 @json_build_translate_request(ptr %req, ptr @d_ok_str, i32 -1, ptr @d_ko)
  %rn2 = call i32 @json_build_translate_request(ptr %req, ptr null, i32 5, ptr @d_ko)
  %rn3 = call i32 @json_build_translate_request(ptr null, ptr @d_ok_str, i32 2, ptr @d_ko)

  ; 6) Truncated JSON, malformed trailing elements/fields, and trailing garbage must fail & roll back cleanly
  %rt_tr = call i32 @json_parse_translate_response(ptr @j_tr_trunc, i32 61, ptr %b1, ptr %det, i32 16)
  %b1_d_t1 = load ptr, ptr %b1_dp, align 8
  %b1_l_t1 = load i32, ptr %b1_lp, align 4
  %eq_t1 = call i32 @lml_str_eq(ptr %b1_d_t1, ptr @d_pfx)
  %det_t1 = load i8, ptr %det, align 1
  %rt_ba = call i32 @json_parse_translate_response(ptr @j_tr_bad_after, i32 71, ptr %b1, ptr %det, i32 16)
  %b1_d_t2 = load ptr, ptr %b1_dp, align 8
  %eq_t2 = call i32 @lml_str_eq(ptr %b1_d_t2, ptr @d_pfx)
  %rt_be = call i32 @json_parse_translate_response(ptr @j_tr_bad_elem2, i32 33, ptr %b1, ptr %det, i32 16)
  %rt_ga = call i32 @json_parse_translate_response(ptr @j_tr_garb, i32 38, ptr %b1, ptr %det, i32 16)
  %b1_d_t3 = load ptr, ptr %b1_dp, align 8
  %eq_t3 = call i32 @lml_str_eq(ptr %b1_d_t3, ptr @d_pfx)

  ; Multi-element valid response with extra top-level field succeeds with first item
  %rt_mu = call i32 @json_parse_translate_response(ptr @j_tr_multi_ok, i32 95, ptr %b3, ptr %det, i32 16)
  %b3_dp = getelementptr %struct.ByteBuf, ptr %b3, i32 0, i32 0
  %b3_d = load ptr, ptr %b3_dp, align 8
  %eq_mu = call i32 @lml_str_eq(ptr %b3_d, ptr @d_first)
  %eq_md = call i32 @lml_str_eq(ptr %det, ptr @d_en)

  ; Trailing garbage rejected by languages & settings parsers
  %rl_eg = call i32 @json_parse_languages_response(ptr @j_lg_empty_garb, i32 9, ptr @g_langs_tmp, i32 16)
  %rl_ga = call i32 @json_parse_languages_response(ptr @j_lg_garb, i32 62, ptr @g_langs_tmp, i32 16)
  %rs_eg = call i32 @settings_parse_json(ptr @j_set_empty_g, i32 9, ptr @g_prefs_a)
  %rs_ga = call i32 @settings_parse_json(ptr @j_set_garb, i32 29, ptr @g_prefs_a)
  %fr_rb = load i32, ptr @g_prefs_a, align 4 ; must have reset to default 1

  call void @lml_buf_free(ptr %b1)
  call void @lml_buf_free(ptr %b1_emp)
  call void @lml_buf_free(ptr %b2)
  call void @lml_buf_free(ptr %b2_emp)
  call void @lml_buf_free(ptr %b2_pfx)
  call void @lml_buf_free(ptr %b3)
  call void @lml_buf_free(ptr %b4)
  call void @lml_buf_free(ptr %b5)
  call void @lml_buf_free(ptr %req)

  %c11 = icmp eq i32 %rs1, 1
  %c12 = icmp eq i32 %if1, 2
  %c13 = icmp eq i32 %fr1, 0
  %c14 = icmp eq i32 %rs2, 1
  %c15 = icmp eq i32 %if2, 1
  %c16 = icmp eq i32 %tc2, 1
  %c17 = icmp ne i32 %eq_tc, 0
  %c18 = icmp ne i32 %eq_tn, 0
  %c19_a = icmp eq i32 %rn1, 0
  %c19_b = icmp eq i32 %rn3, 0
  %c19 = and i1 %c19_a, %c19_b
  %c20 = icmp eq i32 %rn2, 0
  %e1 = icmp eq i32 %rt_tr, 0
  %e2 = icmp eq i32 %b1_l_t1, 4
  %e3 = icmp ne i32 %eq_t1, 0
  %e4 = icmp eq i8 %det_t1, 0
  %e5 = icmp eq i32 %rt_ba, 0
  %e6 = icmp ne i32 %eq_t2, 0
  %e7 = icmp eq i32 %rt_be, 0
  %e8 = icmp eq i32 %rt_ga, 0
  %e9 = icmp ne i32 %eq_t3, 0
  %e10 = icmp eq i32 %rt_mu, 1
  %e11 = icmp ne i32 %eq_mu, 0
  %e12 = icmp ne i32 %eq_md, 0
  %e13 = icmp eq i32 %rl_eg, -1
  %e14 = icmp eq i32 %rl_ga, -1
  %e15 = icmp eq i32 %rs_eg, 0
  %e16 = icmp eq i32 %rs_ga, 0
  %e17 = icmp eq i32 %fr_rb, 1
  %ex1 = and i1 %e1, %e2
  %ex2 = and i1 %e3, %e4
  %ex3 = and i1 %e5, %e6
  %ex4 = and i1 %e7, %e8
  %ex5 = and i1 %e9, %e10
  %ex6 = and i1 %e11, %e12
  %ex7 = and i1 %e13, %e14
  %ex8 = and i1 %e15, %e16
  %ey1 = and i1 %ex1, %ex2
  %ey2 = and i1 %ex3, %ex4
  %ey3 = and i1 %ex5, %ex6
  %ey4 = and i1 %ex7, %ex8
  %ez1 = and i1 %ey1, %ey2
  %ez2 = and i1 %ey3, %ey4
  %ez12 = and i1 %ez1, %ez2
  %eof_ok = and i1 %ez12, %e17
  %a1 = and i1 %c1, %c2
  %a2 = and i1 %c3, %c4
  %a3 = and i1 %c5, %c6
  %a4 = and i1 %c7, %c8
  %a5 = and i1 %c9, %c10
  %a6 = and i1 %c11, %c12
  %a7 = and i1 %c13, %c14
  %a8 = and i1 %c15, %c16
  %a9 = and i1 %c17, %c18
  %a10 = and i1 %c19, %c20
  %g1 = and i1 %a1, %a2
  %g2 = and i1 %a3, %a4
  %g3 = and i1 %a5, %a6
  %g4 = and i1 %a7, %a8
  %g5 = and i1 %a9, %a10
  %h1 = and i1 %g1, %g2
  %h2 = and i1 %g3, %g4
  %h12 = and i1 %h1, %h2
  %all0 = and i1 %h12, %g5
  %all = and i1 %all0, %eof_ok
  %res = zext i1 %all to i32
  call void @record(ptr @t_json_rb, i32 %res)
  ret void
}

define internal void @test_popup_win32_gui() nounwind {
entry:
  %out_w = alloca [32 x i16], align 2
  %sel_s = alloca i32, align 4
  %sel_e = alloca i32, align 4
  %dpi_rc = alloca %struct.Rect, align 4
  %hinst = call ptr @GetModuleHandleW(ptr null)
  %init_ok = call i32 @popup_init(ptr %hinst)
  %ph = call ptr @popup_hwnd()
  %has_ph = icmp ne ptr %ph, null
  %ok_init = icmp ne i32 %init_ok, 0
  %can_run = and i1 %ok_init, %has_ph
  br i1 %can_run, label %check_edit, label %fail_early
fail_early:
  call void @record(ptr @t_popup_gui, i32 0)
  ret void

check_edit:
  %re = call ptr @GetDlgItem(ptr %ph, i32 101)
  %has_re = icmp ne ptr %re, null
  br i1 %has_re, label %run_checks, label %cleanup_fail
cleanup_fail:
  %dw0 = call i32 @DestroyWindow(ptr %ph)
  call void @record(ptr @t_popup_gui, i32 0)
  ret void

run_checks:
  ; Normalize hidden popup window to deterministic 96 DPI, 490x290
  %dr0 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 0
  %dr1 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 1
  %dr2 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 2
  %dr3 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 3
  store i32 0, ptr %dr0, align 4
  store i32 0, ptr %dr1, align 4
  store i32 490, ptr %dr2, align 4
  store i32 290, ptr %dr3, align 4
  %dr_i = ptrtoint ptr %dpi_rc to i64
  %dpi_m = call i64 @SendMessageW(ptr %ph, i32 736, i64 6291552, i64 %dr_i) ; WM_DPICHANGED 96x96

  ; 1) EM_GETLIMITTEXT (213) > 30000 after EM_SETLIMITTEXT(0,0)
  %lim = call i64 @SendMessageW(ptr %re, i32 213, i64 0, i64 0)
  %lim_ok = icmp ugt i64 %lim, 30000

  ; 2) Multiline CRLF normalization rendered as 4 real lines in Win32 EDIT
  call void @popup_set_result(ptr @w_gui_in, i32 1)
  %gn = call i32 @GetWindowTextW(ptr %re, ptr %out_w, i32 32)
  %eq_txt = call i32 @lml_wstr_eq(ptr %out_w, ptr @w_gui_exp)
  %lcnt = call i64 @SendMessageW(ptr %re, i32 186, i64 0, i64 0) ; EM_GETLINECOUNT
  %txt_ok = icmp ne i32 %eq_txt, 0
  %lines_ok = icmp eq i64 %lcnt, 4

  ; 3) >30,000-char text (35,000 chars) round-trips without truncation
  %big = call ptr @lml_alloc_zero(i64 70002) ; 35001 * 2
  %has_big = icmp ne ptr %big, null
  br i1 %has_big, label %fill_big, label %skip_big
fill_big:
  %bi = phi i64 [ 0, %run_checks ], [ %bi1, %fill_big ]
  %bp = getelementptr i16, ptr %big, i64 %bi
  store i16 65, ptr %bp, align 2 ; 'A'
  %bi1 = add nuw i64 %bi, 1
  %bmore = icmp ult i64 %bi1, 35000
  br i1 %bmore, label %fill_big, label %test_big
test_big:
  call void @popup_set_result(ptr %big, i32 1)
  %big_len = call i32 @GetWindowTextLengthW(ptr %re)
  call void @lml_free(ptr %big)
  %big_ok_v = icmp eq i32 %big_len, 35000
  br label %after_big
skip_big:
  br label %after_big
after_big:
  %big_ok = phi i1 [ %big_ok_v, %test_big ], [ false, %skip_big ]

  ; 4) EM_SETSEL + EM_GETSEL + WM_CHAR(18) swallow + WM_CAPTURECHANGED(533) safety
  %ss = call i64 @SendMessageW(ptr %re, i32 177, i64 0, i64 -1)
  store i32 0, ptr %sel_s, align 4
  store i32 0, ptr %sel_e, align 4
  %ps_i = ptrtoint ptr %sel_s to i64
  %pe_i = ptrtoint ptr %sel_e to i64
  %gs = call i64 @SendMessageW(ptr %re, i32 176, i64 %ps_i, i64 %pe_i)
  %s0 = load i32, ptr %sel_s, align 4
  %e0 = load i32, ptr %sel_e, align 4
  %sel_ok = icmp eq i32 %s0, 0
  %sel_e_ok = icmp eq i32 %e0, 35000
  %ch18 = call i64 @SendMessageW(ptr %re, i32 258, i64 18, i64 0) ; WM_CHAR Ctrl+R
  %cc = call i64 @SendMessageW(ptr %ph, i32 533, i64 0, i64 0)   ; WM_CAPTURECHANGED
  %ch_ok = icmp eq i64 %ch18, 0

  ; 5) Stale focus/hover sanitization across error -> loading -> result transitions
  store i32 0, ptr @g_cb_retry, align 4
  store i32 0, ptr @g_cb_replace, align 4
  store i32 0, ptr @g_cb_settings, align 4
  %h_arrow = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32512 to ptr))
  %h_hand = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32649 to ptr))
  %ph_i = ptrtoint ptr %ph to i64

  ; Error mode with Open Settings -> Tab x3 focuses Retry (id 6), Enter triggers retry
  call void @popup_set_error(ptr @w_cached_txt, ptr @w_cached_txt, i32 1)
  %tb1 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %tb2 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %tb3 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %en1 = call i64 @SendMessageW(ptr %ph, i32 256, i64 13, i64 0)
  %ret_c1 = load i32, ptr @g_cb_retry, align 4

  ; Transition to loading -> result must clear stale focus 6 so Enter triggers Replace, not Retry
  call void @popup_set_loading(i32 1)
  call void @popup_set_result(ptr @w_cached_txt, i32 1)
  %en2 = call i64 @SendMessageW(ptr %ph, i32 256, i64 13, i64 0)
  %ret_c2 = load i32, ptr @g_cb_retry, align 4
  %rep_c1 = load i32, ptr @g_cb_replace, align 4

  ; Hover Copy button (40, 260) -> hand cursor; popup_set_loading(1) disables Copy -> arrow cursor
  %mm_cp = call i64 @SendMessageW(ptr %ph, i32 512, i64 0, i64 17039400) ; (260<<16)|40
  %sc1 = call i64 @SendMessageW(ptr %ph, i32 32, i64 %ph_i, i64 1)
  %cur1 = call ptr @GetCursor()
  call void @popup_set_loading(i32 1)
  %sc2 = call i64 @SendMessageW(ptr %ph, i32 32, i64 %ph_i, i64 1)
  %cur2 = call ptr @GetCursor()

  ; Error mode -> Tab x4 focuses Open Settings (id 7) -> popup_clear_error + result -> Enter triggers Replace, not Settings
  call void @popup_set_error(ptr @w_cached_txt, ptr @w_cached_txt, i32 1)
  %tb4 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %tb5 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %tb6 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  %tb7 = call i64 @SendMessageW(ptr %ph, i32 256, i64 9, i64 0)
  call void @popup_clear_error()
  call void @popup_set_result(ptr @w_cached_txt, i32 1)
  %en3 = call i64 @SendMessageW(ptr %ph, i32 256, i64 13, i64 0)
  %set_c1 = load i32, ptr @g_cb_settings, align 4
  %rep_c2 = load i32, ptr @g_cb_replace, align 4

  ; Clean up hidden popup window and resources
  call void @popup_set_result(ptr null, i32 0)
  call void @popup_detach_fonts()
  call void @render_destroy()
  %dw = call i32 @DestroyWindow(ptr %ph)

  %s_ok1 = icmp eq i32 %ret_c1, 1
  %s_ok2 = icmp eq i32 %ret_c2, 1
  %s_ok3 = icmp eq i32 %rep_c1, 1
  %s_ok4 = icmp eq ptr %cur1, %h_hand
  %s_ok5 = icmp eq ptr %cur2, %h_arrow
  %s_ok6 = icmp eq i32 %set_c1, 0
  %s_ok7 = icmp eq i32 %rep_c2, 2
  %sa = and i1 %s_ok1, %s_ok2
  %sb = and i1 %s_ok3, %s_ok4
  %sc_b = and i1 %s_ok5, %s_ok6
  %sab = and i1 %sa, %sb
  %scd = and i1 %sc_b, %s_ok7
  %san_ok = and i1 %sab, %scd

  %p1 = and i1 %lim_ok, %txt_ok
  %p2 = and i1 %lines_ok, %big_ok
  %p3 = and i1 %sel_ok, %sel_e_ok
  %p12 = and i1 %p1, %p2
  %p34 = and i1 %p3, %ch_ok
  %all0 = and i1 %p12, %p34
  %all = and i1 %all0, %san_ok
  %res = zext i1 %all to i32
  call void @record(ptr @t_popup_gui, i32 %res)
  ret void
}

define internal void @test_settings_io_and_env() nounwind {
entry:
  %orig_app = alloca [520 x i16], align 2
  %orig_key = alloca [520 x i16], align 2
  %tmp_root = alloca [520 x i16], align 2
  %sub_dir = alloca [520 x i16], align 2
  %set_file = alloca [520 x i16], align 2
  %tmp_file = alloca [520 x i16], align 2
  %num_w = alloca [16 x i16], align 2
  %err_w = alloca [256 x i16], align 2
  %key_out = alloca [256 x i8], align 1

  ; Save original APPDATA & DEEPL_AUTH_KEY
  %oa_n = call i32 @GetEnvironmentVariableW(ptr @w_t_appdata, ptr %orig_app, i32 520)
  %ok_n = call i32 @GetEnvironmentVariableW(ptr @w_t_env_key, ptr %orig_key, i32 520)
  %had_app = icmp ugt i32 %oa_n, 0
  %had_key = icmp ugt i32 %ok_n, 0

  ; Build unique temp APPDATA directory: %TEMP%dp_test_<tick>
  %tp_n = call i32 @GetTempPathW(i32 480, ptr %tmp_root)
  %tp_ok = icmp ugt i32 %tp_n, 0
  br i1 %tp_ok, label %mk_dir, label %fail_early
fail_early:
  call void @record(ptr @t_set_io, i32 0)
  ret void

mk_dir:
  %tick64 = call i64 @GetTickCount64()
  %tick32 = trunc i64 %tick64 to i32
  %fn = call i32 @lml_wstr_format_u32_dec(ptr %num_w, i32 16, i32 %tick32)
  %a1 = call i32 @lml_wstr_append(ptr %tmp_root, i32 520, ptr @w_t_dp_pfx)
  %a2 = call i32 @lml_wstr_append(ptr %tmp_root, i32 520, ptr %num_w)
  %cd_ok = call i32 @CreateDirectoryW(ptr %tmp_root, ptr null)
  %se_app = call i32 @SetEnvironmentVariableW(ptr @w_t_appdata, ptr %tmp_root)

  ; Build paths for assertions & cleanup
  %c1 = call i32 @lml_wstr_copy(ptr %sub_dir, i32 520, ptr %tmp_root)
  %c2 = call i32 @lml_wstr_append(ptr %sub_dir, i32 520, ptr @w_t_appdir)
  %c3 = call i32 @lml_wstr_copy(ptr %set_file, i32 520, ptr %sub_dir)
  %c4 = call i32 @lml_wstr_append(ptr %set_file, i32 520, ptr @w_t_setjson)
  %c5 = call i32 @lml_wstr_copy(ptr %tmp_file, i32 520, ptr %set_file)
  %c6 = call i32 @lml_wstr_append(ptr %tmp_file, i32 520, ptr @w_t_tmpext)

  ; 1) Atomic settings_save_file -> settings_load_file round-trip
  call void @prefs_init_default(ptr @g_prefs_a)
  store i32 0, ptr @g_prefs_a, align 4 ; use_free_api = 0
  %p_if = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  store i32 2, ptr %p_if, align 4 ; iface_lang = 2 (ko)
  %p_s0 = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 2, i32 0
  %p_s1 = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 2, i32 1
  %p_sc = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 3
  %cs0 = call i32 @lml_str_copy(ptr %p_s0, i32 16, ptr @d_ja)
  %cs1 = call i32 @lml_str_copy(ptr %p_s1, i32 16, ptr @d_ko)
  store i32 2, ptr %p_sc, align 4
  %t0_c = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 4, i32 0, i32 0
  %t0_n = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 4, i32 0, i32 1
  %t1_c = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 4, i32 1, i32 0
  %t1_n = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 4, i32 1, i32 1
  %p_tc = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 5
  %ct0 = call i32 @lml_str_copy(ptr %t0_c, i32 16, ptr @d_ja)
  %ct1 = call i32 @lml_str_copy(ptr %t0_n, i32 64, ptr @d_jp_name)
  %ct2 = call i32 @lml_str_copy(ptr %t1_c, i32 16, ptr @d_ko)
  %ct3 = call i32 @lml_str_copy(ptr %t1_n, i32 64, ptr @d_kr_name)
  store i32 2, ptr %p_tc, align 4

  %sv_ok = call i32 @settings_save_file(ptr @g_prefs_a, ptr %err_w, i32 256)
  %attr_f = call i32 @GetFileAttributesW(ptr %set_file)
  %attr_t = call i32 @GetFileAttributesW(ptr %tmp_file)
  call void @settings_load_file(ptr @g_prefs_b)

  %b_fr = load i32, ptr @g_prefs_b, align 4
  %b_ifp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 1
  %b_if = load i32, ptr %b_ifp, align 4
  %b_scp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 3
  %b_sc = load i32, ptr %b_scp, align 4
  %b_tcp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 5
  %b_tc = load i32, ptr %b_tcp, align 4
  %b_s0 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 0
  %eq_s0 = call i32 @lml_str_eq(ptr %b_s0, ptr @d_ja)

  ; 2) settings_load_api_key env-var trim + null/zero-cap guard
  %se_k = call i32 @SetEnvironmentVariableW(ptr @w_t_env_key, ptr @w_t_env_val)
  %lk1 = call i32 @settings_load_api_key(ptr %key_out, i32 256, ptr %err_w, i32 256)
  %eq_k = call i32 @lml_str_eq(ptr %key_out, ptr @d_env_key_exp)
  %lk_null = call i32 @settings_load_api_key(ptr null, i32 256, ptr %err_w, i32 256)
  %lk_zero = call i32 @settings_load_api_key(ptr %key_out, i32 0, ptr %err_w, i32 256)

  ; Restore original environment variables & remove temp files/directories
  %rest_app_p = select i1 %had_app, ptr %orig_app, ptr null
  %rest_key_p = select i1 %had_key, ptr %orig_key, ptr null
  %ra = call i32 @SetEnvironmentVariableW(ptr @w_t_appdata, ptr %rest_app_p)
  %rk = call i32 @SetEnvironmentVariableW(ptr @w_t_env_key, ptr %rest_key_p)
  %df1 = call i32 @DeleteFileW(ptr %tmp_file)
  %df2 = call i32 @DeleteFileW(ptr %set_file)
  %rd1 = call i32 @RemoveDirectoryW(ptr %sub_dir)
  %rd2 = call i32 @RemoveDirectoryW(ptr %tmp_root)

  %k1 = icmp eq i32 %sv_ok, 1
  %k2 = icmp ne i32 %attr_f, -1
  %k3 = icmp eq i32 %attr_t, -1
  %k4 = icmp eq i32 %b_fr, 0
  %k5 = icmp eq i32 %b_if, 2
  %k6 = icmp eq i32 %b_sc, 2
  %k7 = icmp eq i32 %b_tc, 2
  %k8 = icmp ne i32 %eq_s0, 0
  %k9 = icmp eq i32 %lk1, 1
  %k10 = icmp ne i32 %eq_k, 0
  %k11 = icmp eq i32 %lk_null, -1
  %k12 = icmp eq i32 %lk_zero, -1
  %m1 = and i1 %k1, %k2
  %m2 = and i1 %k3, %k4
  %m3 = and i1 %k5, %k6
  %m4 = and i1 %k7, %k8
  %m5 = and i1 %k9, %k10
  %m6 = and i1 %k11, %k12
  %n1 = and i1 %m1, %m2
  %n2 = and i1 %m3, %m4
  %n3 = and i1 %m5, %m6
  %n12 = and i1 %n1, %n2
  %all = and i1 %n12, %n3
  %res = zext i1 %all to i32
  call void @record(ptr @t_set_io, i32 %res)
  ret void
}

define internal void @test_json_overlong_lang_codes() nounwind {
entry:
  %tb = alloca %struct.ByteBuf, align 8
  %det = alloca [16 x i8], align 1
  call void @lml_buf_init(ptr %tb)

  ; 1) Overlong detected_source_language (>15B) with non-null out_det (cap 16) is cleared, not truncated
  %r_tr = call i32 @json_parse_translate_response(ptr @d_tr_longkey, i32 254, ptr %tb, ptr %det, i32 16)
  %tbd = load ptr, ptr %tb, align 8
  %eq_tr = call i32 @lml_str_eq(ptr %tbd, ptr @d_ok_str)
  %det0 = load i8, ptr %det, align 1
  call void @lml_buf_free(ptr %tb)

  ; 2) json_parse_languages_response skips >15B, truncation-trap, and embedded-NUL codes;
  ;    keeps exact 15B and whitespace-padded <=15B codes; null out_langs safely returns 0
  %lcnt = call i32 @json_parse_languages_response(ptr @j_lg_overlong, i32 350, ptr @g_langs_tmp, i32 16)
  %l0_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 0, i32 0
  %l1_c = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 1, i32 0
  %eq_l0 = call i32 @lml_str_eq(ptr %l0_c, ptr @d_code15)
  %eq_l1 = call i32 @lml_str_eq(ptr %l1_c, ptr @d_ja)
  %lnull = call i32 @json_parse_languages_response(ptr @j_lg_overlong, i32 350, ptr null, i32 16)

  ; 3) settings_parse_json rejects >15B & embedded-NUL in suggested_languages, target_languages, interface_language
  %rs1 = call i32 @settings_parse_json(ptr @j_set_overlong, i32 290, ptr @g_prefs_a)
  %a_ifp = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 1
  %a_scp = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 3
  %a_tcp = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 5
  %a_if = load i32, ptr %a_ifp, align 4
  %a_sc = load i32, ptr %a_scp, align 4
  %a_tc = load i32, ptr %a_tcp, align 4
  %a_s0 = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 2, i32 0
  %a_s1 = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 2, i32 1
  %a_t0 = getelementptr %struct.Preferences, ptr @g_prefs_a, i32 0, i32 4, i32 0, i32 0
  %eq_as0 = call i32 @lml_str_eq(ptr %a_s0, ptr @d_code15)
  %eq_as1 = call i32 @lml_str_eq(ptr %a_s1, ptr @d_ja)
  %eq_at0 = call i32 @lml_str_eq(ptr %a_t0, ptr @d_code15)

  ; 4) When all suggested & legacy codes are overlong/NUL-corrupted, falls back to defaults (KO, EN-US)
  %rs2 = call i32 @settings_parse_json(ptr @j_set_over_fb, i32 144, ptr @g_prefs_b)
  %b_scp = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 3
  %b_sc = load i32, ptr %b_scp, align 4
  %b_s0 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 0
  %b_s1 = getelementptr %struct.Preferences, ptr @g_prefs_b, i32 0, i32 2, i32 1
  %eq_bs0 = call i32 @lml_str_eq(ptr %b_s0, ptr @d_ko)
  %eq_bs1 = call i32 @lml_str_eq(ptr %b_s1, ptr @d_enus)

  ; 5) Control chars (\u0001..\u0007), internal spaces, slashes, leading/trailing hyphens rejected;
  ;    valid ASCII whitespace-padded BCP-47 tags ("\t EN-US \r\n", "es-419") accepted
  %lctrl = call i32 @json_parse_languages_response(ptr @j_lg_ctrl_bad, i32 448, ptr @g_langs_tmp, i32 16)
  %lc0 = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 0, i32 0
  %lc1 = getelementptr [16 x %struct.LangEntry], ptr @g_langs_tmp, i64 0, i64 1, i32 0
  %eq_lc0 = call i32 @lml_str_eq(ptr %lc0, ptr @d_enus)
  %eq_lc1 = call i32 @lml_str_eq(ptr %lc1, ptr @d_es419)
  call void @lml_buf_init(ptr %tb)
  %r_cd = call i32 @json_parse_translate_response(ptr @j_tr_ctrl_det, i32 76, ptr %tb, ptr %det, i32 16)
  %tbd2 = load ptr, ptr %tb, align 8
  %eq_cd = call i32 @lml_str_eq(ptr %tbd2, ptr @d_ok_str)
  %det_cd = load i8, ptr %det, align 1
  call void @lml_buf_free(ptr %tb)

  %c1 = icmp eq i32 %r_tr, 1
  %c2 = icmp ne i32 %eq_tr, 0
  %c3 = icmp eq i8 %det0, 0
  %c4 = icmp eq i32 %lcnt, 2
  %c5 = icmp ne i32 %eq_l0, 0
  %c6 = icmp ne i32 %eq_l1, 0
  %c7 = icmp eq i32 %lnull, 0
  %c8 = icmp eq i32 %rs1, 1
  %c9 = icmp eq i32 %a_if, 0
  %c10 = icmp eq i32 %a_sc, 2
  %c11 = icmp eq i32 %a_tc, 1
  %c12 = icmp ne i32 %eq_as0, 0
  %c13 = icmp ne i32 %eq_as1, 0
  %c14 = icmp ne i32 %eq_at0, 0
  %c15 = icmp eq i32 %rs2, 1
  %c16 = icmp eq i32 %b_sc, 2
  %c17 = icmp ne i32 %eq_bs0, 0
  %c18 = icmp ne i32 %eq_bs1, 0
  %c19 = icmp eq i32 %lctrl, 2
  %c20 = icmp ne i32 %eq_lc0, 0
  %c21 = icmp ne i32 %eq_lc1, 0
  %c22 = icmp eq i32 %r_cd, 1
  %c23 = icmp ne i32 %eq_cd, 0
  %c24 = icmp eq i8 %det_cd, 0
  %p1 = and i1 %c1, %c2
  %p2 = and i1 %c3, %c4
  %p3 = and i1 %c5, %c6
  %p4 = and i1 %c7, %c8
  %p5 = and i1 %c9, %c10
  %p6 = and i1 %c11, %c12
  %p7 = and i1 %c13, %c14
  %p8 = and i1 %c15, %c16
  %p9 = and i1 %c17, %c18
  %p10 = and i1 %c19, %c20
  %p11 = and i1 %c21, %c22
  %p12 = and i1 %c23, %c24
  %q1 = and i1 %p1, %p2
  %q2 = and i1 %p3, %p4
  %q3 = and i1 %p5, %p6
  %q4 = and i1 %p7, %p8
  %q5 = and i1 %p9, %p10
  %q6 = and i1 %p11, %p12
  %r1 = and i1 %q1, %q2
  %r2 = and i1 %q3, %q4
  %r3 = and i1 %q5, %q6
  %r12 = and i1 %r1, %r2
  %all = and i1 %r12, %r3
  %res = zext i1 %all to i32
  call void @record(ptr @t_overlong, i32 %res)
  ret void
}

define internal void @test_settings_win32_gui() nounwind {
entry:
  %dpi_rc = alloca %struct.Rect, align 4
  %hinst = call ptr @GetModuleHandleW(ptr null)
  %init_ok = call i32 @settings_win_init(ptr %hinst)
  %sh = call ptr @settings_win_hwnd()
  %has_sh = icmp ne ptr %sh, null
  %ok_init = icmp ne i32 %init_ok, 0
  %can_run = and i1 %ok_init, %has_sh
  br i1 %can_run, label %check_edit, label %fail_early
fail_early:
  call void @record(ptr @t_set_gui, i32 0)
  ret void

check_edit:
  %ke = call ptr @GetDlgItem(ptr %sh, i32 201)
  %has_ke = icmp ne ptr %ke, null
  br i1 %has_ke, label %run_checks, label %cleanup_fail
cleanup_fail:
  %dw0 = call i32 @DestroyWindow(ptr %sh)
  call void @record(ptr @t_set_gui, i32 0)
  ret void

run_checks:
  store i32 0, ptr @g_cb_save, align 4
  store i32 -1, ptr @g_cb_save_iface, align 4
  store i32 0, ptr @g_cb_cancel, align 4
  %h_arrow = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32512 to ptr))
  %h_hand = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32649 to ptr))
  %sh_i = ptrtoint ptr %sh to i64

  ; Normalize hidden settings window to deterministic 96 DPI, 430x482
  %dr0 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 0
  %dr1 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 1
  %dr2 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 2
  %dr3 = getelementptr %struct.Rect, ptr %dpi_rc, i64 0, i32 3
  store i32 0, ptr %dr0, align 4
  store i32 0, ptr %dr1, align 4
  store i32 430, ptr %dr2, align 4
  store i32 482, ptr %dr3, align 4
  %dr_i = ptrtoint ptr %dpi_rc to i64
  %dpi_m = call i64 @SendMessageW(ptr %sh, i32 736, i64 6291552, i64 %dr_i) ; WM_DPICHANGED 96x96

  ; 1) Hover SelectBox top strip (80, 358) -> IDC_HAND
  %m1 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 23461968)
  %s1 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_hov_sb = call ptr @GetCursor()

  ; 2) Click SelectBox (80, 358) -> opens dropdown AND clears stale SelectBox hover -> IDC_ARROW
  %d1 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u1 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %s2 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_open_clr = call ptr @GetCursor()

  ; 3) Hover dropdown row 1 (80, 422) -> IDC_HAND, then Tab closes dropdown & resets g_shover -> IDC_ARROW
  %m2 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %s3 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_hov_dd1 = call ptr @GetCursor()
  %k_tab = call i64 @SendMessageW(ptr %sh, i32 256, i64 9, i64 0)
  %s4 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_tab = call ptr @GetCursor()

  ; 4) Re-open dropdown, hover row 2 (80, 454) -> IDC_HAND, click row 2 -> selects Korean (2) & resets hover -> IDC_ARROW
  %d2 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u2 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %m3 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 29753424)
  %s5 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_hov_dd2 = call ptr @GetCursor()
  %d3 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 29753424)
  %s6 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_pick = call ptr @GetCursor()

  ; 5) Re-open dropdown, hover row 1 (80, 422), Enter in key_edit -> trigger_save closes dropdown, resets hover, passes iface=2
  %d4 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u4 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %m4 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %k_ent = call i64 @SendMessageW(ptr %ke, i32 256, i64 13, i64 0)
  %s7 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_save = call ptr @GetCursor()
  %sv_cnt = load i32, ptr @g_cb_save, align 4
  %sv_if = load i32, ptr @g_cb_save_iface, align 4

  ; 6) Re-open dropdown, hover row 1, WM_SETFOCUS on key_edit -> closes dropdown & resets hover -> IDC_ARROW
  %d5 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u5 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %m5 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %kf = call i64 @SendMessageW(ptr %ke, i32 7, i64 0, i64 0) ; WM_SETFOCUS
  %s8 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_kfocus = call ptr @GetCursor()

  ; 7) Re-open dropdown, hover row 1, Esc closes dropdown only (no cancel, IDC_ARROW); 2nd Esc cancels
  %d6 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u6 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %m6 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %k_esc1 = call i64 @SendMessageW(ptr %sh, i32 256, i64 27, i64 0)
  %can1 = load i32, ptr @g_cb_cancel, align 4
  %s9 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_esc = call ptr @GetCursor()
  %k_esc2 = call i64 @SendMessageW(ptr %sh, i32 256, i64 27, i64 0)
  %can2 = load i32, ptr @g_cb_cancel, align 4

  ; 8) Re-open dropdown, hover row 1, click outside dropdown (on Save button 380,440) -> close_dd_only (no save, IDC_ARROW)
  %d7 = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 23461968)
  %u7 = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 23461968)
  %m7 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %d_out = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 28836220) ; (440<<16)|380
  %sv_cnt2 = load i32, ptr @g_cb_save, align 4
  %s10 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_out = call ptr @GetCursor()

  ; 9) Keyboard dropdown open/step/close + WM_DPICHANGED close + direct Save click
  ; SelectBox already has focus (5) from click; Space opens dropdown, Down steps iface 2->0, Space closes
  %k_sp1 = call i64 @SendMessageW(ptr %sh, i32 256, i64 32, i64 0)
  %k_dn = call i64 @SendMessageW(ptr %sh, i32 256, i64 40, i64 0)
  %m8 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %k_sp2 = call i64 @SendMessageW(ptr %sh, i32 256, i64 32, i64 0)
  %s11 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_sp = call ptr @GetCursor()

  ; Open dropdown, hover row 1, WM_DPICHANGED closes dropdown & resets hover -> IDC_ARROW
  %k_sp3 = call i64 @SendMessageW(ptr %sh, i32 256, i64 32, i64 0)
  %m9 = call i64 @SendMessageW(ptr %sh, i32 512, i64 0, i64 27656272)
  %dpi2 = call i64 @SendMessageW(ptr %sh, i32 736, i64 6291552, i64 %dr_i)
  %s12 = call i64 @SendMessageW(ptr %sh, i32 32, i64 %sh_i, i64 1)
  %c_after_dpi = call ptr @GetCursor()

  ; Direct Save button click (380, 440) -> invokes save with stepped iface=0
  %d_sv = call i64 @SendMessageW(ptr %sh, i32 513, i64 1, i64 28836220)
  %u_sv = call i64 @SendMessageW(ptr %sh, i32 514, i64 0, i64 28836220)
  %sv_cnt3 = load i32, ptr @g_cb_save, align 4
  %sv_if3 = load i32, ptr @g_cb_save_iface, align 4

  ; Clean up hidden settings window and resources
  call void @settings_win_set_message(ptr null)
  call void @settings_win_detach_fonts()
  call void @render_destroy()
  %dw = call i32 @DestroyWindow(ptr %sh)

  %k0a = icmp ne ptr %h_arrow, null
  %k0b = icmp ne ptr %h_hand, null
  %k0c = icmp ne ptr %h_arrow, %h_hand
  %k0ab = and i1 %k0a, %k0b
  %k0 = and i1 %k0ab, %k0c
  %k1 = icmp eq ptr %c_hov_sb, %h_hand
  %k2 = icmp eq ptr %c_open_clr, %h_arrow
  %k3 = icmp eq ptr %c_hov_dd1, %h_hand
  %k4 = icmp eq ptr %c_after_tab, %h_arrow
  %k5 = icmp eq ptr %c_hov_dd2, %h_hand
  %k6 = icmp eq ptr %c_after_pick, %h_arrow
  %k7 = icmp eq ptr %c_after_save, %h_arrow
  %k8 = icmp eq i32 %sv_cnt, 1
  %k9 = icmp eq i32 %sv_if, 2
  %k10 = icmp eq ptr %c_after_kfocus, %h_arrow
  %k11 = icmp eq i32 %can1, 0
  %k12 = icmp eq ptr %c_after_esc, %h_arrow
  %k13 = icmp eq i32 %can2, 1
  %k14 = icmp eq ptr %c_after_dpi, %h_arrow
  %k15 = icmp eq i32 %sv_cnt2, 1
  %k16 = icmp eq ptr %c_after_out, %h_arrow
  %k17 = icmp eq ptr %c_after_sp, %h_arrow
  %k18 = icmp eq i32 %sv_cnt3, 2
  %k19 = icmp eq i32 %sv_if3, 0
  %g0 = and i1 %k0, %k1
  %g1 = and i1 %k2, %k3
  %g2 = and i1 %k4, %k5
  %g3 = and i1 %k6, %k7
  %g4 = and i1 %k8, %k9
  %g5 = and i1 %k10, %k11
  %g6 = and i1 %k12, %k13
  %g7 = and i1 %k14, %k15
  %g8 = and i1 %k16, %k17
  %g9 = and i1 %k18, %k19
  %h0 = and i1 %g0, %g1
  %h1 = and i1 %g2, %g3
  %h2 = and i1 %g4, %g5
  %h3 = and i1 %g6, %g7
  %h4 = and i1 %g8, %g9
  %m01 = and i1 %h0, %h1
  %m23 = and i1 %h2, %h3
  %m03 = and i1 %m01, %m23
  %all = and i1 %m03, %h4
  %res = zext i1 %all to i32
  call void @record(ptr @t_set_gui, i32 %res)
  ret void
}

; ============================================================================
; Console Entry Point
; ============================================================================

define dso_local void @mainCRTStartup() nounwind {
entry:
  call void @lml_test_reset()
  call void @test_runtime()
  call void @test_i18n()
  call void @test_json_settings()
  call void @test_state_and_placement()
  call void @test_platform_render_rsrc()
  call void @test_json_edge_cases()
  call void @test_state_edge_cases()
  call void @test_popup_crlf()
  call void @test_theme_and_render_edges()
  call void @test_secure_zero()
  call void @test_json_strict_rollback()
  call void @test_popup_win32_gui()
  call void @test_settings_io_and_env()
  call void @test_json_overlong_lang_codes()
  call void @test_settings_win32_gui()
  %code = call i32 @lml_test_finish()
  call void @ExitProcess(i32 %code)
  unreachable
}
