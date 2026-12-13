; i18n_data.ll -- Interface language state, EN/KO UI & Message catalogs,
; 125 sorted KOREAN_NAMES entries with binary search, and 20 FALLBACK_LANGUAGES.

%struct.CodeNamePair = type { ptr, ptr }

declare i32 @plat_system_is_korean()
declare i32 @plat_is_linux()
declare i32 @lml_str_cmp_icase(ptr, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_from_u32(ptr, i32, i32)

; ============================================================================
; Version strings (verified by CI against deepl-popup.rc)
; ============================================================================

@s_dp_ver = dso_local constant [5 x i16] [i16 118, i16 48, i16 46, i16 51, i16 0], align 2 ; "v0.3"
@s_dp_app_ver = dso_local constant [17 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 32, i16 118, i16 48, i16 46, i16 51, i16 0], align 2 ; "DeepL Popup v0.3"
@s_dp_tray_tip = dso_local constant [27 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 32, i16 118, i16 48, i16 46, i16 51, i16 32, i16 183, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 70, i16 57, i16 0], align 2 ; "DeepL Popup v0.3 · Ctrl+F9"

; Current active UI language (0 = English, 1 = Korean)
@g_i18n_lang = internal global i32 0, align 4

define dso_local i32 @i18n_system_language() minsize optsize nounwind {
entry:
  %r = call i32 @plat_system_is_korean()
  ret i32 %r
}

; InterfaceLanguage: 0=Auto, 1=English, 2=Korean -> Language (0=EN, 1=KO)
define dso_local i32 @i18n_resolve(i32 %iface) minsize optsize nounwind {
entry:
  switch i32 %iface, label %auto [ i32 1, label %en  i32 2, label %ko ]
auto:
  %sys = call i32 @i18n_system_language()
  ret i32 %sys
en:
  ret i32 0
ko:
  ret i32 1
}

define dso_local i32 @i18n_current() minsize optsize nounwind {
  %v = load atomic i32, ptr @g_i18n_lang monotonic, align 4
  ret i32 %v
}

define dso_local void @i18n_set(i32 %lang) minsize optsize nounwind {
  %norm = icmp ne i32 %lang, 0
  %v = zext i1 %norm to i32
  store atomic i32 %v, ptr @g_i18n_lang monotonic, align 4
  ret void
}

; ============================================================================
; UI strings (28 pairs matching lang/ko/LC_MESSAGES/deepl-popup.po)
; ============================================================================

@ui_en_0 = private unnamed_addr constant [16 x i16] [i16 84, i16 97, i16 114, i16 103, i16 101, i16 116, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 0], align 2 ; UI_TARGET_LANGUAGE EN
@ui_ko_0 = private unnamed_addr constant [7 x i16] [i16 48264, i16 50669, i16 54624, i16 32, i16 50616, i16 50612, i16 0], align 2 ; UI_TARGET_LANGUAGE KO
@ui_en_1 = private unnamed_addr constant [17 x i16] [i16 83, i16 101, i16 97, i16 114, i16 99, i16 104, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 115, i16 0], align 2 ; UI_SEARCH_LANGUAGES EN
@ui_ko_1 = private unnamed_addr constant [6 x i16] [i16 50616, i16 50612, i16 32, i16 44160, i16 49353, i16 0], align 2 ; UI_SEARCH_LANGUAGES KO
@ui_en_2 = private unnamed_addr constant [10 x i16] [i16 84, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 0], align 2 ; UI_TRANSLATE EN
@ui_ko_2 = private unnamed_addr constant [3 x i16] [i16 48264, i16 50669, i16 0], align 2 ; UI_TRANSLATE KO
@ui_en_3 = private unnamed_addr constant [9 x i16] [i16 83, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 0], align 2 ; UI_SETTINGS EN
@ui_ko_3 = private unnamed_addr constant [3 x i16] [i16 49444, i16 51221, i16 0], align 2 ; UI_SETTINGS KO
@ui_en_4 = private unnamed_addr constant [6 x i16] [i16 67, i16 108, i16 111, i16 115, i16 101, i16 0], align 2 ; UI_CLOSE EN
@ui_ko_4 = private unnamed_addr constant [3 x i16] [i16 45803, i16 44592, i16 0], align 2 ; UI_CLOSE KO
@ui_en_5 = private unnamed_addr constant [33 x i16] [i16 80, i16 114, i16 101, i16 115, i16 115, i16 32, i16 83, i16 112, i16 97, i16 99, i16 101, i16 32, i16 116, i16 111, i16 32, i16 99, i16 104, i16 111, i16 111, i16 115, i16 101, i16 32, i16 97, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 0], align 2 ; UI_PRESS_SPACE EN
@ui_ko_5 = private unnamed_addr constant [21 x i16] [i16 49828, i16 54168, i16 51060, i16 49828, i16 32, i16 48148, i16 47484, i16 32, i16 45580, i16 47084, i16 32, i16 50616, i16 50612, i16 47484, i16 32, i16 49440, i16 53469, i16 54633, i16 45768, i16 45796, i16 0], align 2 ; UI_PRESS_SPACE KO
@ui_en_6 = private unnamed_addr constant [12 x i16] [i16 84, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 105, i16 111, i16 110, i16 0], align 2 ; UI_TRANSLATION EN
@ui_ko_6 = private unnamed_addr constant [6 x i16] [i16 48264, i16 50669, i16 32, i16 44208, i16 44284, i16 0], align 2 ; UI_TRANSLATION KO
@ui_en_7 = private unnamed_addr constant [10 x i16] [i16 84, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 0], align 2 ; UI_TRY_AGAIN EN
@ui_ko_7 = private unnamed_addr constant [6 x i16] [i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 0], align 2 ; UI_TRY_AGAIN KO
@ui_en_8 = private unnamed_addr constant [14 x i16] [i16 79, i16 112, i16 101, i16 110, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 0], align 2 ; UI_OPEN_SETTINGS EN
@ui_ko_8 = private unnamed_addr constant [6 x i16] [i16 49444, i16 51221, i16 32, i16 50676, i16 44592, i16 0], align 2 ; UI_OPEN_SETTINGS KO
@ui_en_9 = private unnamed_addr constant [5 x i16] [i16 67, i16 111, i16 112, i16 121, i16 0], align 2 ; UI_COPY EN
@ui_ko_9 = private unnamed_addr constant [3 x i16] [i16 48373, i16 49324, i16 0], align 2 ; UI_COPY KO
@ui_en_10 = private unnamed_addr constant [41 x i16] [i16 67, i16 111, i16 112, i16 121, i16 32, i16 116, i16 104, i16 101, i16 32, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 105, i16 111, i16 110, i16 32, i16 40, i16 99, i16 108, i16 105, i16 99, i16 107, i16 32, i16 111, i16 114, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 41, i16 0], align 2 ; UI_COPY_TIP EN
@ui_ko_10 = private unnamed_addr constant [24 x i16] [i16 53364, i16 47533, i16 32, i16 46608, i16 45716, i16 32, i16 48148, i16 47196, i16 32, i16 44032, i16 44592, i16 32, i16 53412, i16 47196, i16 32, i16 48264, i16 50669, i16 47928, i16 32, i16 48373, i16 49324, i16 54616, i16 44592, i16 0], align 2 ; UI_COPY_TIP KO
@ui_en_11 = private unnamed_addr constant [8 x i16] [i16 82, i16 101, i16 112, i16 108, i16 97, i16 99, i16 101, i16 0], align 2 ; UI_REPLACE EN
@ui_ko_11 = private unnamed_addr constant [4 x i16] [i16 48148, i16 44984, i16 44592, i16 0], align 2 ; UI_REPLACE KO
@ui_en_12 = private unnamed_addr constant [46 x i16] [i16 82, i16 101, i16 112, i16 108, i16 97, i16 99, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 40, i16 99, i16 108, i16 105, i16 99, i16 107, i16 32, i16 111, i16 114, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 41, i16 0], align 2 ; UI_REPLACE_TIP EN
@ui_ko_12 = private unnamed_addr constant [23 x i16] [i16 53364, i16 47533, i16 32, i16 46608, i16 45716, i16 32, i16 48148, i16 47196, i16 32, i16 44032, i16 44592, i16 32, i16 53412, i16 47196, i16 32, i16 50896, i16 47928, i16 32, i16 45824, i16 52404, i16 54616, i16 44592, i16 0], align 2 ; UI_REPLACE_TIP KO
@ui_en_13 = private unnamed_addr constant [20 x i16] [i16 83, i16 117, i16 103, i16 103, i16 101, i16 115, i16 116, i16 101, i16 100, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 115, i16 0], align 2 ; UI_SUGGESTED_LANGS EN
@ui_ko_13 = private unnamed_addr constant [6 x i16] [i16 52628, i16 52380, i16 32, i16 50616, i16 50612, i16 0], align 2 ; UI_SUGGESTED_LANGS KO
@ui_en_14 = private unnamed_addr constant [14 x i16] [i16 65, i16 108, i16 108, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 115, i16 0], align 2 ; UI_ALL_LANGS EN
@ui_ko_14 = private unnamed_addr constant [6 x i16] [i16 47784, i16 46304, i16 32, i16 50616, i16 50612, i16 0], align 2 ; UI_ALL_LANGS KO
@ui_en_15 = private unnamed_addr constant [21 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 32, i16 83, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 0], align 2 ; UI_SETTINGS_TITLE EN
@ui_ko_15 = private unnamed_addr constant [15 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 32, i16 49444, i16 51221, i16 0], align 2 ; UI_SETTINGS_TITLE KO
@ui_en_16 = private unnamed_addr constant [14 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 0], align 2 ; UI_API_KEY EN
@ui_ko_16 = private unnamed_addr constant [15 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 0], align 2 ; UI_API_KEY KO
@ui_en_17 = private unnamed_addr constant [19 x i16] [i16 69, i16 110, i16 116, i16 101, i16 114, i16 32, i16 121, i16 111, i16 117, i16 114, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 0], align 2 ; UI_ENTER_KEY_PH EN
@ui_ko_17 = private unnamed_addr constant [12 x i16] [i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 51077, i16 47141, i16 54616, i16 49464, i16 50836, i16 0], align 2 ; UI_ENTER_KEY_PH KO
@ui_en_18 = private unnamed_addr constant [9 x i16] [i16 65, i16 80, i16 73, i16 32, i16 112, i16 108, i16 97, i16 110, i16 0], align 2 ; UI_API_PLAN EN
@ui_ko_18 = private unnamed_addr constant [7 x i16] [i16 65, i16 80, i16 73, i16 32, i16 54540, i16 47004, i16 0], align 2 ; UI_API_PLAN KO
@ui_en_19 = private unnamed_addr constant [89 x i16] [i16 84, i16 104, i16 101, i16 32, i16 107, i16 101, i16 121, i16 32, i16 105, i16 115, i16 32, i16 115, i16 116, i16 111, i16 114, i16 101, i16 100, i16 32, i16 105, i16 110, i16 32, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 67, i16 114, i16 101, i16 100, i16 101, i16 110, i16 116, i16 105, i16 97, i16 108, i16 32, i16 77, i16 97, i16 110, i16 97, i16 103, i16 101, i16 114, i16 46, i16 32, i16 83, i16 101, i16 108, i16 101, i16 99, i16 116, i16 101, i16 100, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 105, i16 115, i16 32, i16 115, i16 101, i16 110, i16 116, i16 32, i16 116, i16 111, i16 32, i16 116, i16 104, i16 101, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 46, i16 0], align 2 ; UI_PRIVACY_NOTE EN
@ui_ko_19 = private unnamed_addr constant [58 x i16] [i16 51064, i16 51613, i16 32, i16 53412, i16 45716, i16 32, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 51088, i16 44201, i16 32, i16 51613, i16 47749, i16 32, i16 44288, i16 47532, i16 51088, i16 50640, i16 32, i16 51200, i16 51109, i16 46104, i16 44256, i16 44, i16 32, i16 49440, i16 53469, i16 54620, i16 32, i16 53581, i16 49828, i16 53944, i16 45716, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 47196, i16 32, i16 51204, i16 49569, i16 46121, i16 45768, i16 45796, i16 46, i16 0], align 2 ; UI_PRIVACY_NOTE KO
@ui_en_20 = private unnamed_addr constant [8 x i16] [i16 83, i16 116, i16 97, i16 114, i16 116, i16 117, i16 112, i16 0], align 2 ; UI_STARTUP EN
@ui_ko_20 = private unnamed_addr constant [3 x i16] [i16 49884, i16 51089, i16 0], align 2 ; UI_STARTUP KO
@ui_en_21 = private unnamed_addr constant [26 x i16] [i16 76, i16 97, i16 117, i16 110, i16 99, i16 104, i16 32, i16 97, i16 116, i16 32, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 115, i16 116, i16 97, i16 114, i16 116, i16 117, i16 112, i16 0], align 2 ; UI_LAUNCH_STARTUP EN
@ui_ko_21 = private unnamed_addr constant [19 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 49884, i16 51089, i16 32, i16 49884, i16 32, i16 51088, i16 46041, i16 32, i16 49892, i16 54665, i16 0], align 2 ; UI_LAUNCH_STARTUP KO
@ui_en_22 = private unnamed_addr constant [7 x i16] [i16 67, i16 97, i16 110, i16 99, i16 101, i16 108, i16 0], align 2 ; UI_CANCEL EN
@ui_ko_22 = private unnamed_addr constant [3 x i16] [i16 52712, i16 49548, i16 0], align 2 ; UI_CANCEL KO
@ui_en_23 = private unnamed_addr constant [5 x i16] [i16 83, i16 97, i16 118, i16 101, i16 0], align 2 ; UI_SAVE EN
@ui_ko_23 = private unnamed_addr constant [3 x i16] [i16 51200, i16 51109, i16 0], align 2 ; UI_SAVE KO
@ui_en_24 = private unnamed_addr constant [5 x i16] [i16 79, i16 112, i16 101, i16 110, i16 0], align 2 ; UI_OPEN EN
@ui_ko_24 = private unnamed_addr constant [3 x i16] [i16 50676, i16 44592, i16 0], align 2 ; UI_OPEN KO
@ui_en_25 = private unnamed_addr constant [5 x i16] [i16 81, i16 117, i16 105, i16 116, i16 0], align 2 ; UI_QUIT EN
@ui_ko_25 = private unnamed_addr constant [3 x i16] [i16 51333, i16 47308, i16 0], align 2 ; UI_QUIT KO
@ui_en_26 = private unnamed_addr constant [19 x i16] [i16 73, i16 110, i16 116, i16 101, i16 114, i16 102, i16 97, i16 99, i16 101, i16 32, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 0], align 2 ; UI_IFACE_LANG EN
@ui_ko_26 = private unnamed_addr constant [9 x i16] [i16 51064, i16 53552, i16 54168, i16 51060, i16 49828, i16 32, i16 50616, i16 50612, i16 0], align 2 ; UI_IFACE_LANG KO
@ui_en_27 = private unnamed_addr constant [7 x i16] [i16 83, i16 121, i16 115, i16 116, i16 101, i16 109, i16 0], align 2 ; UI_SYSTEM EN
@ui_ko_27 = private unnamed_addr constant [7 x i16] [i16 49884, i16 49828, i16 53596, i16 32, i16 49444, i16 51221, i16 0], align 2 ; UI_SYSTEM KO
@ui_en_19_linux = private unnamed_addr constant [104 x i16] [i16 84, i16 104, i16 101, i16 32, i16 107, i16 101, i16 121, i16 32, i16 105, i16 115, i16 32, i16 115, i16 116, i16 111, i16 114, i16 101, i16 100, i16 32, i16 105, i16 110, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 121, i16 115, i16 116, i16 101, i16 109, i16 32, i16 107, i16 101, i16 121, i16 114, i16 105, i16 110, i16 103, i16 32, i16 40, i16 111, i16 114, i16 32, i16 97, i16 32, i16 108, i16 111, i16 99, i16 97, i16 108, i16 32, i16 48, i16 54, i16 48, i16 48, i16 32, i16 102, i16 105, i16 108, i16 101, i16 41, i16 46, i16 32, i16 83, i16 101, i16 108, i16 101, i16 99, i16 116, i16 101, i16 100, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 105, i16 115, i16 32, i16 115, i16 101, i16 110, i16 116, i16 32, i16 116, i16 111, i16 32, i16 116, i16 104, i16 101, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 46, i16 0], align 2 ; UI_PRIVACY_NOTE EN Linux
@ui_ko_19_linux = private unnamed_addr constant [60 x i16] [i16 51064, i16 51613, i16 32, i16 53412, i16 45716, i16 32, i16 49884, i16 49828, i16 53596, i16 32, i16 53412, i16 47553, i16 40, i16 46608, i16 45716, i16 32, i16 47196, i16 52972, i16 32, i16 49444, i16 51221, i16 32, i16 54028, i16 51068, i16 41, i16 50640, i16 32, i16 51200, i16 51109, i16 46104, i16 44256, i16 44, i16 32, i16 49440, i16 53469, i16 54620, i16 32, i16 53581, i16 49828, i16 53944, i16 45716, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 47196, i16 32, i16 51204, i16 49569, i16 46121, i16 45768, i16 45796, i16 46, i16 0], align 2 ; UI_PRIVACY_NOTE KO Linux
@ui_en_21_linux = private unnamed_addr constant [16 x i16] [i16 76, i16 97, i16 117, i16 110, i16 99, i16 104, i16 32, i16 97, i16 116, i16 32, i16 108, i16 111, i16 103, i16 105, i16 110, i16 0], align 2 ; UI_LAUNCH_STARTUP EN Linux
@ui_ko_21_linux = private unnamed_addr constant [12 x i16] [i16 47196, i16 44536, i16 51064, i16 32, i16 49884, i16 32, i16 51088, i16 46041, i16 32, i16 49892, i16 54665, i16 0], align 2 ; UI_LAUNCH_STARTUP KO Linux
@g_ui_en = private unnamed_addr constant [28 x ptr] [ptr @ui_en_0, ptr @ui_en_1, ptr @ui_en_2, ptr @ui_en_3, ptr @ui_en_4, ptr @ui_en_5, ptr @ui_en_6, ptr @ui_en_7, ptr @ui_en_8, ptr @ui_en_9, ptr @ui_en_10, ptr @ui_en_11, ptr @ui_en_12, ptr @ui_en_13, ptr @ui_en_14, ptr @ui_en_15, ptr @ui_en_16, ptr @ui_en_17, ptr @ui_en_18, ptr @ui_en_19, ptr @ui_en_20, ptr @ui_en_21, ptr @ui_en_22, ptr @ui_en_23, ptr @ui_en_24, ptr @ui_en_25, ptr @ui_en_26, ptr @ui_en_27], align 8
@g_ui_ko = private unnamed_addr constant [28 x ptr] [ptr @ui_ko_0, ptr @ui_ko_1, ptr @ui_ko_2, ptr @ui_ko_3, ptr @ui_ko_4, ptr @ui_ko_5, ptr @ui_ko_6, ptr @ui_ko_7, ptr @ui_ko_8, ptr @ui_ko_9, ptr @ui_ko_10, ptr @ui_ko_11, ptr @ui_ko_12, ptr @ui_ko_13, ptr @ui_ko_14, ptr @ui_ko_15, ptr @ui_ko_16, ptr @ui_ko_17, ptr @ui_ko_18, ptr @ui_ko_19, ptr @ui_ko_20, ptr @ui_ko_21, ptr @ui_ko_22, ptr @ui_ko_23, ptr @ui_ko_24, ptr @ui_ko_25, ptr @ui_ko_26, ptr @ui_ko_27], align 8
@w_empty_str = private unnamed_addr constant [1 x i16] [i16 0], align 2

define dso_local ptr @ui_str_w(i32 %id, i32 %lang) minsize optsize nounwind {
entry:
  %oob = icmp uge i32 %id, 28
  br i1 %oob, label %empty, label %chk_lin
empty:
  ret ptr @w_empty_str
chk_lin:
  %is_ko = icmp ne i32 %lang, 0
  %lin = call i32 @plat_is_linux()
  %is_lin = icmp ne i32 %lin, 0
  br i1 %is_lin, label %lin_override, label %lookup
lin_override:
  %is_19 = icmp eq i32 %id, 19
  br i1 %is_19, label %ret_19, label %chk_21
ret_19:
  %p19 = select i1 %is_ko, ptr @ui_ko_19_linux, ptr @ui_en_19_linux
  ret ptr %p19
chk_21:
  %is_21 = icmp eq i32 %id, 21
  br i1 %is_21, label %ret_21, label %lookup
ret_21:
  %p21 = select i1 %is_ko, ptr @ui_ko_21_linux, ptr @ui_en_21_linux
  ret ptr %p21
lookup:
  %tbl = select i1 %is_ko, ptr @g_ui_ko, ptr @g_ui_en
  %idx = zext i32 %id to i64
  %slot = getelementptr ptr, ptr %tbl, i64 %idx
  %p = load ptr, ptr %slot, align 8
  ret ptr %p
}

; ============================================================================
; Static Messages (IDs 0..28)
; ============================================================================

@msg_en_0 = private unnamed_addr constant [28 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 116, i16 101, i16 120, i16 116, i16 0], align 2 ; MSG_TRANSLATE_FAILED_TITLE EN
@msg_ko_0 = private unnamed_addr constant [16 x i16] [i16 53581, i16 49828, i16 53944, i16 47484, i16 32, i16 48264, i16 50669, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 0], align 2 ; MSG_TRANSLATE_FAILED_TITLE KO
@msg_en_1 = private unnamed_addr constant [25 x i16] [i16 67, i16 104, i16 101, i16 99, i16 107, i16 32, i16 121, i16 111, i16 117, i16 114, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 0], align 2 ; MSG_CHECK_API_KEY_TITLE EN
@msg_ko_1 = private unnamed_addr constant [22 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 54869, i16 51064, i16 54616, i16 49464, i16 50836, i16 0], align 2 ; MSG_CHECK_API_KEY_TITLE KO
@msg_en_2 = private unnamed_addr constant [30 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 117, i16 115, i16 97, i16 103, i16 101, i16 32, i16 108, i16 105, i16 109, i16 105, i16 116, i16 32, i16 114, i16 101, i16 97, i16 99, i16 104, i16 101, i16 100, i16 0], align 2 ; MSG_QUOTA_REACHED_TITLE EN
@msg_ko_2 = private unnamed_addr constant [24 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 49324, i16 50857, i16 32, i16 54620, i16 46020, i16 50640, i16 32, i16 46020, i16 45804, i16 54664, i16 49845, i16 45768, i16 45796, i16 0], align 2 ; MSG_QUOTA_REACHED_TITLE KO
@msg_en_3 = private unnamed_addr constant [22 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 103, i16 101, i16 116, i16 32, i16 116, i16 104, i16 101, i16 32, i16 116, i16 101, i16 120, i16 116, i16 0], align 2 ; MSG_CAPTURE_FAILED_TITLE EN
@msg_ko_3 = private unnamed_addr constant [16 x i16] [i16 53581, i16 49828, i16 53944, i16 47484, i16 32, i16 44032, i16 51256, i16 50732, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 0], align 2 ; MSG_CAPTURE_FAILED_TITLE KO
@msg_en_4 = private unnamed_addr constant [23 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 114, i16 101, i16 113, i16 117, i16 105, i16 114, i16 101, i16 100, i16 0], align 2 ; MSG_API_KEY_REQUIRED_TITLE EN
@msg_ko_4 = private unnamed_addr constant [22 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 44032, i16 32, i16 54596, i16 50836, i16 54633, i16 45768, i16 45796, i16 0], align 2 ; MSG_API_KEY_REQUIRED_TITLE KO
@msg_en_5 = private unnamed_addr constant [21 x i16] [i16 83, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 32, i16 117, i16 110, i16 97, i16 118, i16 97, i16 105, i16 108, i16 97, i16 98, i16 108, i16 101, i16 0], align 2 ; MSG_HOTKEY_UNAVAIL_TITLE EN
@msg_ko_5 = private unnamed_addr constant [16 x i16] [i16 45800, i16 52629, i16 53412, i16 47484, i16 32, i16 49324, i16 50857, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 0], align 2 ; MSG_HOTKEY_UNAVAIL_TITLE KO
@msg_en_6 = private unnamed_addr constant [21 x i16] [i16 78, i16 111, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 105, i16 115, i16 32, i16 115, i16 101, i16 108, i16 101, i16 99, i16 116, i16 101, i16 100, i16 46, i16 0], align 2 ; MSG_NO_SELECTED_TEXT EN
@msg_ko_6 = private unnamed_addr constant [15 x i16] [i16 49440, i16 53469, i16 54620, i16 32, i16 53581, i16 49828, i16 53944, i16 44032, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_NO_SELECTED_TEXT KO
@msg_en_7 = private unnamed_addr constant [70 x i16] [i16 84, i16 104, i16 101, i16 32, i16 115, i16 101, i16 108, i16 101, i16 99, i16 116, i16 101, i16 100, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 105, i16 115, i16 32, i16 116, i16 111, i16 111, i16 32, i16 108, i16 111, i16 110, i16 103, i16 46, i16 32, i16 83, i16 112, i16 108, i16 105, i16 116, i16 32, i16 105, i16 116, i16 32, i16 117, i16 112, i16 32, i16 97, i16 110, i16 100, i16 32, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 32, i16 105, i16 116, i16 32, i16 105, i16 110, i16 32, i16 112, i16 97, i16 114, i16 116, i16 115, i16 46, i16 0], align 2 ; MSG_TEXT_TOO_LONG EN
@msg_ko_7 = private unnamed_addr constant [33 x i16] [i16 49440, i16 53469, i16 54620, i16 32, i16 53581, i16 49828, i16 53944, i16 44032, i16 32, i16 45320, i16 47924, i16 32, i16 44609, i16 45768, i16 45796, i16 46, i16 32, i16 45908, i16 32, i16 51687, i16 44172, i16 32, i16 45208, i16 45600, i16 49436, i16 32, i16 48264, i16 50669, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_TEXT_TOO_LONG KO
@msg_en_8 = private unnamed_addr constant [63 x i16] [i16 73, i16 110, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 44, i16 32, i16 99, i16 104, i16 101, i16 99, i16 107, i16 32, i16 116, i16 104, i16 97, i16 116, i16 32, i16 116, i16 104, i16 101, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 97, i16 110, i16 100, i16 32, i16 112, i16 108, i16 97, i16 110, i16 32, i16 40, i16 70, i16 114, i16 101, i16 101, i16 47, i16 80, i16 114, i16 111, i16 41, i16 32, i16 109, i16 97, i16 116, i16 99, i16 104, i16 46, i16 0], align 2 ; MSG_INVALID_API_KEY EN
@msg_ko_8 = private unnamed_addr constant [40 x i16] [i16 49444, i16 51221, i16 50640, i16 49436, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 50752, i16 32, i16 65, i16 80, i16 73, i16 32, i16 54540, i16 47004, i16 40, i16 70, i16 114, i16 101, i16 101, i16 47, i16 80, i16 114, i16 111, i16 41, i16 51060, i16 32, i16 47582, i16 45716, i16 51648, i16 32, i16 54869, i16 51064, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_INVALID_API_KEY KO
@msg_en_9 = private unnamed_addr constant [63 x i16] [i16 84, i16 111, i16 111, i16 32, i16 109, i16 97, i16 110, i16 121, i16 32, i16 114, i16 101, i16 113, i16 117, i16 101, i16 115, i16 116, i16 115, i16 32, i16 105, i16 110, i16 32, i16 97, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 32, i16 116, i16 105, i16 109, i16 101, i16 46, i16 32, i16 84, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 32, i16 105, i16 110, i16 32, i16 97, i16 32, i16 102, i16 101, i16 119, i16 32, i16 109, i16 105, i16 110, i16 117, i16 116, i16 101, i16 115, i16 46, i16 0], align 2 ; MSG_TOO_MANY_REQUESTS EN
@msg_ko_9 = private unnamed_addr constant [39 x i16] [i16 45800, i16 44592, i16 44036, i16 50640, i16 32, i16 45320, i16 47924, i16 32, i16 47566, i16 51008, i16 32, i16 50836, i16 52397, i16 51012, i16 32, i16 48372, i16 45256, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 47751, i16 32, i16 48516, i16 32, i16 54980, i16 50640, i16 32, i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_TOO_MANY_REQUESTS KO
@msg_en_10 = private unnamed_addr constant [61 x i16] [i16 89, i16 111, i16 117, i16 39, i16 118, i16 101, i16 32, i16 117, i16 115, i16 101, i16 100, i16 32, i16 117, i16 112, i16 32, i16 121, i16 111, i16 117, i16 114, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 113, i16 117, i16 111, i16 116, i16 97, i16 32, i16 102, i16 111, i16 114, i16 32, i16 116, i16 104, i16 105, i16 115, i16 32, i16 98, i16 105, i16 108, i16 108, i16 105, i16 110, i16 103, i16 32, i16 112, i16 101, i16 114, i16 105, i16 111, i16 100, i16 46, i16 0], align 2 ; MSG_QUOTA_EXCEEDED EN
@msg_ko_10 = private unnamed_addr constant [36 x i16] [i16 51060, i16 48264, i16 32, i16 44208, i16 51228, i16 32, i16 51452, i16 44592, i16 51032, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 49324, i16 50857, i16 47049, i16 51012, i16 32, i16 47784, i16 46160, i16 32, i16 49324, i16 50857, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_QUOTA_EXCEEDED KO
@msg_en_11 = private unnamed_addr constant [56 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 114, i16 101, i16 97, i16 100, i16 32, i16 116, i16 104, i16 101, i16 32, i16 114, i16 101, i16 115, i16 112, i16 111, i16 110, i16 115, i16 101, i16 32, i16 102, i16 114, i16 111, i16 109, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 46, i16 32, i16 84, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 32, i16 108, i16 97, i16 116, i16 101, i16 114, i16 46, i16 0], align 2 ; MSG_UNREADABLE_RESPONSE EN
@msg_ko_11 = private unnamed_addr constant [34 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 51025, i16 45813, i16 51012, i16 32, i16 51069, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 45208, i16 51473, i16 50640, i16 32, i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_UNREADABLE_RESPONSE KO
@msg_en_12 = private unnamed_addr constant [38 x i16] [i16 83, i16 101, i16 108, i16 101, i16 99, i16 116, i16 32, i16 115, i16 111, i16 109, i16 101, i16 32, i16 116, i16 101, i16 120, i16 116, i16 44, i16 32, i16 116, i16 104, i16 101, i16 110, i16 32, i16 112, i16 114, i16 101, i16 115, i16 115, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 70, i16 57, i16 46, i16 0], align 2 ; MSG_PLACEHOLDER EN
@msg_ko_12 = private unnamed_addr constant [27 x i16] [i16 53581, i16 49828, i16 53944, i16 47484, i16 32, i16 49440, i16 53469, i16 54620, i16 32, i16 45796, i16 51020, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 70, i16 57, i16 47484, i16 32, i16 45572, i16 47476, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_PLACEHOLDER KO
@msg_en_13 = private unnamed_addr constant [39 x i16] [i16 69, i16 110, i16 116, i16 101, i16 114, i16 32, i16 121, i16 111, i16 117, i16 114, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 116, i16 111, i16 32, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 46, i16 0], align 2 ; MSG_ENTER_KEY_TO_TRANSLATE EN
@msg_ko_13 = private unnamed_addr constant [29 x i16] [i16 48264, i16 50669, i16 54616, i16 47140, i16 47732, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 51077, i16 47141, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_ENTER_KEY_TO_TRANSLATE KO
@msg_en_14 = private unnamed_addr constant [26 x i16] [i16 69, i16 110, i16 116, i16 101, i16 114, i16 32, i16 121, i16 111, i16 117, i16 114, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 46, i16 0], align 2 ; MSG_ENTER_API_KEY EN
@msg_ko_14 = private unnamed_addr constant [23 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 51077, i16 47141, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_ENTER_API_KEY KO
@msg_en_15 = private unnamed_addr constant [41 x i16] [i16 84, i16 104, i16 101, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 99, i16 111, i16 110, i16 116, i16 97, i16 105, i16 110, i16 115, i16 32, i16 105, i16 110, i16 118, i16 97, i16 108, i16 105, i16 100, i16 32, i16 99, i16 104, i16 97, i16 114, i16 97, i16 99, i16 116, i16 101, i16 114, i16 115, i16 46, i16 0], align 2 ; MSG_API_KEY_INVALID_CHARS EN
@msg_ko_15 = private unnamed_addr constant [34 x i16] [i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 50640, i16 32, i16 49324, i16 50857, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 45716, i16 32, i16 47928, i16 51088, i16 44032, i16 32, i16 54252, i16 54632, i16 46104, i16 50612, i16 32, i16 51080, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_API_KEY_INVALID_CHARS KO
@msg_en_16 = private unnamed_addr constant [31 x i16] [i16 84, i16 104, i16 101, i16 32, i16 99, i16 108, i16 105, i16 112, i16 98, i16 111, i16 97, i16 114, i16 100, i16 32, i16 105, i16 115, i16 110, i16 39, i16 116, i16 32, i16 97, i16 118, i16 97, i16 105, i16 108, i16 97, i16 98, i16 108, i16 101, i16 46, i16 0], align 2 ; MSG_CLIPBOARD_UNAVAILABLE EN
@msg_ko_16 = private unnamed_addr constant [18 x i16] [i16 53364, i16 47549, i16 48372, i16 46300, i16 47484, i16 32, i16 49324, i16 50857, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_CLIPBOARD_UNAVAILABLE KO
@msg_en_17 = private unnamed_addr constant [33 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 102, i16 105, i16 110, i16 100, i16 32, i16 116, i16 104, i16 101, i16 32, i16 97, i16 99, i16 116, i16 105, i16 118, i16 101, i16 32, i16 119, i16 105, i16 110, i16 100, i16 111, i16 119, i16 46, i16 0], align 2 ; MSG_NO_ACTIVE_WINDOW EN
@msg_ko_17 = private unnamed_addr constant [16 x i16] [i16 54876, i16 49457, i16 32, i16 52285, i16 51012, i16 32, i16 52286, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_NO_ACTIVE_WINDOW KO
@msg_en_18 = private unnamed_addr constant [26 x i16] [i16 84, i16 104, i16 101, i16 32, i16 115, i16 101, i16 108, i16 101, i16 99, i16 116, i16 105, i16 111, i16 110, i16 32, i16 105, i16 115, i16 110, i16 39, i16 116, i16 32, i16 116, i16 101, i16 120, i16 116, i16 46, i16 0], align 2 ; MSG_SELECTION_NOT_TEXT EN
@msg_ko_18 = private unnamed_addr constant [19 x i16] [i16 49440, i16 53469, i16 54620, i16 32, i16 45236, i16 50857, i16 51060, i16 32, i16 53581, i16 49828, i16 53944, i16 44032, i16 32, i16 50500, i16 45785, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_SELECTION_NOT_TEXT KO
@msg_en_19 = private unnamed_addr constant [64 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 103, i16 101, i16 116, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 101, i16 108, i16 101, i16 99, i16 116, i16 101, i16 100, i16 32, i16 116, i16 101, i16 120, i16 116, i16 46, i16 32, i16 83, i16 101, i16 108, i16 101, i16 99, i16 116, i16 32, i16 115, i16 111, i16 109, i16 101, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 97, i16 110, i16 100, i16 32, i16 116, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 46, i16 0], align 2 ; MSG_SELECTION_UNAVAILABLE EN
@msg_ko_19 = private unnamed_addr constant [43 x i16] [i16 49440, i16 53469, i16 54620, i16 32, i16 53581, i16 49828, i16 53944, i16 47484, i16 32, i16 44032, i16 51256, i16 50724, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 53581, i16 49828, i16 53944, i16 47484, i16 32, i16 49440, i16 53469, i16 54620, i16 32, i16 45796, i16 51020, i16 32, i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 54616, i16 49464, i16 50836, i16 46, i16 0], align 2 ; MSG_SELECTION_UNAVAILABLE KO
@msg_en_20 = private unnamed_addr constant [53 x i16] [i16 84, i16 104, i16 101, i16 114, i16 101, i16 39, i16 115, i16 32, i16 110, i16 111, i16 32, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 105, i16 111, i16 110, i16 32, i16 116, i16 111, i16 32, i16 114, i16 101, i16 112, i16 108, i16 97, i16 99, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 119, i16 105, i16 116, i16 104, i16 46, i16 0], align 2 ; MSG_NO_TRANS_TO_REPLACE EN
@msg_ko_20 = private unnamed_addr constant [19 x i16] [i16 50896, i16 47928, i16 51012, i16 32, i16 45824, i16 52404, i16 54624, i16 32, i16 48264, i16 50669, i16 47928, i16 51060, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_NO_TRANS_TO_REPLACE KO
@msg_en_21 = private unnamed_addr constant [71 x i16] [i16 84, i16 104, i16 101, i16 32, i16 119, i16 105, i16 110, i16 100, i16 111, i16 119, i16 32, i16 119, i16 105, i16 116, i16 104, i16 32, i16 116, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 119, i16 97, i16 115, i16 32, i16 99, i16 108, i16 111, i16 115, i16 101, i16 100, i16 44, i16 32, i16 115, i16 111, i16 32, i16 105, i16 116, i16 32, i16 99, i16 97, i16 110, i16 39, i16 116, i16 32, i16 98, i16 101, i16 32, i16 114, i16 101, i16 112, i16 108, i16 97, i16 99, i16 101, i16 100, i16 46, i16 0], align 2 ; MSG_SOURCE_WIN_CLOSED EN
@msg_ko_21 = private unnamed_addr constant [26 x i16] [i16 50896, i16 47928, i16 51060, i16 32, i16 51080, i16 45912, i16 32, i16 52285, i16 51060, i16 32, i16 45803, i16 54784, i16 49436, i16 32, i16 45824, i16 52404, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_SOURCE_WIN_CLOSED KO
@msg_en_22 = private unnamed_addr constant [59 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 115, i16 119, i16 105, i16 116, i16 99, i16 104, i16 32, i16 98, i16 97, i16 99, i16 107, i16 32, i16 116, i16 111, i16 32, i16 116, i16 104, i16 101, i16 32, i16 119, i16 105, i16 110, i16 100, i16 111, i16 119, i16 32, i16 119, i16 105, i16 116, i16 104, i16 32, i16 116, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 116, i16 101, i16 120, i16 116, i16 46, i16 0], align 2 ; MSG_SOURCE_WIN_UNREACHABLE EN
@msg_ko_22 = private unnamed_addr constant [23 x i16] [i16 50896, i16 47928, i16 51060, i16 32, i16 51080, i16 45912, i16 32, i16 52285, i16 51004, i16 47196, i16 32, i16 46028, i16 50500, i16 44032, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_SOURCE_WIN_UNREACHABLE KO
@msg_en_23 = private unnamed_addr constant [60 x i16] [i16 84, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 116, i16 101, i16 120, i16 116, i16 32, i16 99, i16 97, i16 110, i16 39, i16 116, i16 32, i16 98, i16 101, i16 32, i16 101, i16 100, i16 105, i16 116, i16 101, i16 100, i16 44, i16 32, i16 115, i16 111, i16 32, i16 105, i16 116, i16 32, i16 99, i16 97, i16 110, i16 39, i16 116, i16 32, i16 98, i16 101, i16 32, i16 114, i16 101, i16 112, i16 108, i16 97, i16 99, i16 101, i16 100, i16 46, i16 0], align 2 ; MSG_SOURCE_READ_ONLY EN
@msg_ko_23 = private unnamed_addr constant [27 x i16] [i16 50896, i16 47928, i16 51008, i16 32, i16 54200, i16 51665, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 51004, i16 48064, i16 47196, i16 32, i16 45824, i16 52404, i16 54624, i16 32, i16 49688, i16 32, i16 50630, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_SOURCE_READ_ONLY KO
@msg_en_24 = private unnamed_addr constant [63 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 115, i16 101, i16 110, i16 100, i16 32, i16 107, i16 101, i16 121, i16 115, i16 116, i16 114, i16 111, i16 107, i16 101, i16 115, i16 32, i16 116, i16 111, i16 32, i16 116, i16 104, i16 101, i16 32, i16 119, i16 105, i16 110, i16 100, i16 111, i16 119, i16 32, i16 119, i16 105, i16 116, i16 104, i16 32, i16 116, i16 104, i16 101, i16 32, i16 111, i16 114, i16 105, i16 103, i16 105, i16 110, i16 97, i16 108, i16 32, i16 116, i16 101, i16 120, i16 116, i16 46, i16 0], align 2 ; MSG_KEYBOARD_INPUT_FAILED EN
@msg_ko_24 = private unnamed_addr constant [27 x i16] [i16 50896, i16 47928, i16 51060, i16 32, i16 51080, i16 45912, i16 32, i16 52285, i16 50640, i16 32, i16 53412, i16 32, i16 51077, i16 47141, i16 51012, i16 32, i16 48372, i16 45236, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_KEYBOARD_INPUT_FAILED KO
@msg_en_25 = private unnamed_addr constant [47 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 99, i16 104, i16 97, i16 110, i16 103, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 108, i16 97, i16 117, i16 110, i16 99, i16 104, i16 32, i16 97, i16 116, i16 32, i16 115, i16 116, i16 97, i16 114, i16 116, i16 117, i16 112, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 46, i16 0], align 2 ; MSG_LAUNCH_STARTUP_FAILED EN
@msg_ko_25 = private unnamed_addr constant [26 x i16] [i16 49884, i16 51089, i16 32, i16 49884, i16 32, i16 51088, i16 46041, i16 32, i16 49892, i16 54665, i16 32, i16 49444, i16 51221, i16 51012, i16 32, i16 48148, i16 44984, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_LAUNCH_STARTUP_FAILED KO
@msg_en_26 = private unnamed_addr constant [59 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 67, i16 114, i16 101, i16 100, i16 101, i16 110, i16 116, i16 105, i16 97, i16 108, i16 32, i16 77, i16 97, i16 110, i16 97, i16 103, i16 101, i16 114, i16 32, i16 114, i16 101, i16 116, i16 117, i16 114, i16 110, i16 101, i16 100, i16 32, i16 97, i16 110, i16 32, i16 105, i16 110, i16 118, i16 97, i16 108, i16 105, i16 100, i16 32, i16 99, i16 114, i16 101, i16 100, i16 101, i16 110, i16 116, i16 105, i16 97, i16 108, i16 46, i16 0], align 2 ; MSG_INVALID_CREDENTIAL EN
@msg_ko_26 = private unnamed_addr constant [42 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 51088, i16 44201, i16 32, i16 51613, i16 47749, i16 32, i16 44288, i16 47532, i16 51088, i16 44032, i16 32, i16 50732, i16 48148, i16 47476, i16 51648, i16 32, i16 50506, i16 51008, i16 32, i16 51088, i16 44201, i16 32, i16 51613, i16 47749, i16 51012, i16 32, i16 48152, i16 54872, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_INVALID_CREDENTIAL KO
@msg_en_27 = private unnamed_addr constant [36 x i16] [i16 84, i16 104, i16 101, i16 32, i16 115, i16 97, i16 118, i16 101, i16 100, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 105, i16 115, i16 32, i16 105, i16 110, i16 118, i16 97, i16 108, i16 105, i16 100, i16 46, i16 0], align 2 ; MSG_STORED_KEY_INVALID EN
@msg_ko_27 = private unnamed_addr constant [31 x i16] [i16 51200, i16 51109, i16 46108, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 44032, i16 32, i16 50732, i16 48148, i16 47476, i16 51648, i16 32, i16 50506, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_STORED_KEY_INVALID KO
@msg_en_28 = private unnamed_addr constant [28 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 117, i16 115, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 99, i16 108, i16 105, i16 112, i16 98, i16 111, i16 97, i16 114, i16 100, i16 46, i16 0], align 2 ; MSG_CLIPBOARD_FAILED_PLAIN EN
@msg_ko_28 = private unnamed_addr constant [18 x i16] [i16 53364, i16 47549, i16 48372, i16 46300, i16 47484, i16 32, i16 49324, i16 50857, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 0], align 2 ; MSG_CLIPBOARD_FAILED_PLAIN KO
@g_msg_en = private unnamed_addr constant [29 x ptr] [ptr @msg_en_0, ptr @msg_en_1, ptr @msg_en_2, ptr @msg_en_3, ptr @msg_en_4, ptr @msg_en_5, ptr @msg_en_6, ptr @msg_en_7, ptr @msg_en_8, ptr @msg_en_9, ptr @msg_en_10, ptr @msg_en_11, ptr @msg_en_12, ptr @msg_en_13, ptr @msg_en_14, ptr @msg_en_15, ptr @msg_en_16, ptr @msg_en_17, ptr @msg_en_18, ptr @msg_en_19, ptr @msg_en_20, ptr @msg_en_21, ptr @msg_en_22, ptr @msg_en_23, ptr @msg_en_24, ptr @msg_en_25, ptr @msg_en_26, ptr @msg_en_27, ptr @msg_en_28], align 8
@g_msg_ko = private unnamed_addr constant [29 x ptr] [ptr @msg_ko_0, ptr @msg_ko_1, ptr @msg_ko_2, ptr @msg_ko_3, ptr @msg_ko_4, ptr @msg_ko_5, ptr @msg_ko_6, ptr @msg_ko_7, ptr @msg_ko_8, ptr @msg_ko_9, ptr @msg_ko_10, ptr @msg_ko_11, ptr @msg_ko_12, ptr @msg_ko_13, ptr @msg_ko_14, ptr @msg_ko_15, ptr @msg_ko_16, ptr @msg_ko_17, ptr @msg_ko_18, ptr @msg_ko_19, ptr @msg_ko_20, ptr @msg_ko_21, ptr @msg_ko_22, ptr @msg_ko_23, ptr @msg_ko_24, ptr @msg_ko_25, ptr @msg_ko_26, ptr @msg_ko_27, ptr @msg_ko_28], align 8

define dso_local ptr @msg_static_w(i32 %id, i32 %lang) minsize optsize nounwind {
entry:
  %oob = icmp uge i32 %id, 29
  br i1 %oob, label %empty, label %lookup
empty:
  ret ptr @w_empty_str
lookup:
  %is_ko = icmp ne i32 %lang, 0
  %tbl = select i1 %is_ko, ptr @g_msg_ko, ptr @g_msg_en
  %idx = zext i32 %id to i64
  %slot = getelementptr ptr, ptr %tbl, i64 %idx
  %p = load ptr, ptr %slot, align 8
  ret ptr %p
}

; ============================================================================
; Formatted Messages (IDs 30..41)
; ============================================================================

@fmt_conn_en = private unnamed_addr constant [46 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 99, i16 111, i16 110, i16 110, i16 101, i16 99, i16 116, i16 32, i16 116, i16 111, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 46, i16 32, i16 84, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 32, i16 108, i16 97, i16 116, i16 101, i16 114, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_conn_ko = private unnamed_addr constant [35 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 50640, i16 32, i16 50672, i16 44208, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 45208, i16 51473, i16 50640, i16 32, i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 54616, i16 49464, i16 50836, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_server_en = private unnamed_addr constant [19 x i16] [i16 84, i16 114, i16 121, i16 32, i16 97, i16 103, i16 97, i16 105, i16 110, i16 32, i16 108, i16 97, i16 116, i16 101, i16 114, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_server_ko = private unnamed_addr constant [16 x i16] [i16 45208, i16 51473, i16 50640, i16 32, i16 45796, i16 49884, i16 32, i16 49884, i16 46020, i16 54616, i16 49464, i16 50836, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_rollback_en = private unnamed_addr constant [53 x i16] [i16 32, i16 84, i16 104, i16 101, i16 32, i16 112, i16 114, i16 101, i16 118, i16 105, i16 111, i16 117, i16 115, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 32, i16 99, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 98, i16 101, i16 32, i16 114, i16 101, i16 115, i16 116, i16 111, i16 114, i16 101, i16 100, i16 32, i16 101, i16 105, i16 116, i16 104, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_rollback_ko = private unnamed_addr constant [21 x i16] [i16 32, i16 51060, i16 51204, i16 32, i16 49444, i16 51221, i16 46020, i16 32, i16 48373, i16 50896, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_hk_reg_en = private unnamed_addr constant [97 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 114, i16 101, i16 103, i16 105, i16 115, i16 116, i16 101, i16 114, i16 32, i16 116, i16 104, i16 101, i16 32, i16 67, i16 116, i16 114, i16 108, i16 43, i16 70, i16 57, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 46, i16 32, i16 67, i16 104, i16 101, i16 99, i16 107, i16 32, i16 119, i16 104, i16 101, i16 116, i16 104, i16 101, i16 114, i16 32, i16 97, i16 110, i16 111, i16 116, i16 104, i16 101, i16 114, i16 32, i16 97, i16 112, i16 112, i16 44, i16 32, i16 115, i16 117, i16 99, i16 104, i16 32, i16 97, i16 115, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 44, i16 32, i16 105, i16 115, i16 32, i16 117, i16 115, i16 105, i16 110, i16 103, i16 32, i16 105, i16 116, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_hk_reg_ko = private unnamed_addr constant [56 x i16] [i16 67, i16 116, i16 114, i16 108, i16 43, i16 70, i16 57, i16 32, i16 45800, i16 52629, i16 53412, i16 47484, i16 32, i16 46321, i16 47197, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 46, i16 32, i16 45796, i16 47480, i16 32, i16 50545, i16 40, i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 46321, i16 41, i16 51060, i16 32, i16 49324, i16 50857, i16 32, i16 51473, i16 51064, i16 51648, i16 32, i16 54869, i16 51064, i16 54616, i16 49464, i16 50836, i16 46, i16 32, i16 40, i16 0], align 2
@fmt_hk_thr_en = private unnamed_addr constant [39 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 115, i16 116, i16 97, i16 114, i16 116, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 32, i16 108, i16 105, i16 115, i16 116, i16 101, i16 110, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_hk_thr_ko = private unnamed_addr constant [25 x i16] [i16 45800, i16 52629, i16 53412, i16 32, i16 44048, i16 51648, i16 32, i16 49828, i16 47112, i16 46300, i16 47484, i16 32, i16 49884, i16 51089, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_hk_init_en = private unnamed_addr constant [44 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 105, i16 110, i16 105, i16 116, i16 105, i16 97, i16 108, i16 105, i16 122, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 104, i16 111, i16 114, i16 116, i16 99, i16 117, i16 116, i16 32, i16 108, i16 105, i16 115, i16 116, i16 101, i16 110, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_hk_init_ko = private unnamed_addr constant [23 x i16] [i16 45800, i16 52629, i16 53412, i16 32, i16 52488, i16 44592, i16 54868, i16 32, i16 51025, i16 45813, i16 51012, i16 32, i16 48155, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_clip_en = private unnamed_addr constant [29 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 117, i16 115, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 99, i16 108, i16 105, i16 112, i16 98, i16 111, i16 97, i16 114, i16 100, i16 58, i16 32, i16 0], align 2
@fmt_clip_ko = private unnamed_addr constant [19 x i16] [i16 53364, i16 47549, i16 48372, i16 46300, i16 47484, i16 32, i16 49324, i16 50857, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_set_dir_en = private unnamed_addr constant [38 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 99, i16 114, i16 101, i16 97, i16 116, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 32, i16 102, i16 111, i16 108, i16 100, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_set_dir_ko = private unnamed_addr constant [19 x i16] [i16 49444, i16 51221, i16 32, i16 54260, i16 45908, i16 47484, i16 32, i16 47564, i16 46308, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_set_ser_en = private unnamed_addr constant [43 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 112, i16 114, i16 101, i16 112, i16 97, i16 114, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 32, i16 102, i16 111, i16 114, i16 32, i16 115, i16 97, i16 118, i16 105, i16 110, i16 103, i16 58, i16 32, i16 0], align 2
@fmt_set_ser_ko = private unnamed_addr constant [25 x i16] [i16 49444, i16 51221, i16 51012, i16 32, i16 51200, i16 51109, i16 54624, i16 32, i16 54805, i16 49885, i16 51004, i16 47196, i16 32, i16 48148, i16 44984, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_set_save_en = private unnamed_addr constant [29 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 115, i16 97, i16 118, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 115, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 58, i16 32, i16 0], align 2
@fmt_set_save_ko = private unnamed_addr constant [17 x i16] [i16 49444, i16 51221, i16 51012, i16 32, i16 51200, i16 51109, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_key_read_en = private unnamed_addr constant [60 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 114, i16 101, i16 97, i16 100, i16 32, i16 116, i16 104, i16 101, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 102, i16 114, i16 111, i16 109, i16 32, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 67, i16 114, i16 101, i16 100, i16 101, i16 110, i16 116, i16 105, i16 97, i16 108, i16 32, i16 77, i16 97, i16 110, i16 97, i16 103, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_key_read_ko = private unnamed_addr constant [41 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 51088, i16 44201, i16 32, i16 51613, i16 47749, i16 32, i16 44288, i16 47532, i16 51088, i16 50640, i16 49436, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 51069, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@fmt_key_store_en = private unnamed_addr constant [58 x i16] [i16 67, i16 111, i16 117, i16 108, i16 100, i16 110, i16 39, i16 116, i16 32, i16 115, i16 97, i16 118, i16 101, i16 32, i16 116, i16 104, i16 101, i16 32, i16 65, i16 80, i16 73, i16 32, i16 107, i16 101, i16 121, i16 32, i16 116, i16 111, i16 32, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 67, i16 114, i16 101, i16 100, i16 101, i16 110, i16 116, i16 105, i16 97, i16 108, i16 32, i16 77, i16 97, i16 110, i16 97, i16 103, i16 101, i16 114, i16 58, i16 32, i16 0], align 2
@fmt_key_store_ko = private unnamed_addr constant [42 x i16] [i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 32, i16 51088, i16 44201, i16 32, i16 51613, i16 47749, i16 32, i16 44288, i16 47532, i16 51088, i16 50640, i16 32, i16 65, i16 80, i16 73, i16 32, i16 51064, i16 51613, i16 32, i16 53412, i16 47484, i16 32, i16 51200, i16 51109, i16 54616, i16 51648, i16 32, i16 47803, i16 54664, i16 49845, i16 45768, i16 45796, i16 58, i16 32, i16 0], align 2
@w_rparen = private unnamed_addr constant [2 x i16] [i16 41, i16 0], align 2
@w_http_pfx = private unnamed_addr constant [6 x i16] [i16 72, i16 84, i16 84, i16 80, i16 32, i16 0], align 2
@w_comma_http = private unnamed_addr constant [8 x i16] [i16 44, i16 32, i16 72, i16 84, i16 84, i16 80, i16 32, i16 0], align 2

; Formats any message ID (0..28 static, 30..41 parameterized) into `out_buf` (UTF-16).
define dso_local i32 @msg_format_w(i32 %id, i32 %lang, ptr %arg1, ptr %arg2, i32 %status, ptr %out_buf, i32 %out_cap) minsize optsize nounwind {
entry:
  %num = alloca [16 x i16], align 2
  %is_ko = icmp ne i32 %lang, 0
  %is_static = icmp ult i32 %id, 29
  br i1 %is_static, label %do_static, label %dispatch

do_static:
  %sp = call ptr @msg_static_w(i32 %id, i32 %lang)
  %sn = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %sp)
  ret i32 %sn

dispatch:
  switch i32 %id, label %unknown [
    i32 30, label %m_conn
    i32 31, label %m_server
    i32 32, label %m_rollback
    i32 33, label %m_hk_reg
    i32 34, label %m_hk_thr
    i32 35, label %m_hk_init
    i32 36, label %m_clip
    i32 37, label %m_set_dir
    i32 38, label %m_set_ser
    i32 39, label %m_set_save
    i32 40, label %m_key_read
    i32 41, label %m_key_store
  ]

m_conn:
  %p30 = select i1 %is_ko, ptr @fmt_conn_ko, ptr @fmt_conn_en
  %n30a = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %p30)
  %n30b = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %arg1)
  %n30c = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr @w_rparen)
  ret i32 %n30c

m_server:
  %p31 = select i1 %is_ko, ptr @fmt_server_ko, ptr @fmt_server_en
  %n31a = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %p31)
  %a1_len = call i32 @lml_wstr_len(ptr %arg1)
  %has_a1 = icmp sgt i32 %a1_len, 0
  br i1 %has_a1, label %m_server_msg, label %m_server_plain
m_server_msg:
  %n31b = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %arg1)
  %n31c = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr @w_comma_http)
  br label %m_server_num
m_server_plain:
  %n31d = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr @w_http_pfx)
  br label %m_server_num
m_server_num:
  %nn = call i32 @lml_wstr_from_u32(ptr %num, i32 16, i32 %status)
  %n31e = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %num)
  %n31f = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr @w_rparen)
  ret i32 %n31f

m_rollback:
  %p32 = select i1 %is_ko, ptr @fmt_rollback_ko, ptr @fmt_rollback_en
  %n32a = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %arg1)
  %n32b = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %p32)
  %n32c = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %arg2)
  ret i32 %n32c

m_hk_reg:
  %p33 = select i1 %is_ko, ptr @fmt_hk_reg_ko, ptr @fmt_hk_reg_en
  %n33a = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %p33)
  %n33b = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %arg1)
  %n33c = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr @w_rparen)
  ret i32 %n33c

m_hk_thr:
  %p34 = select i1 %is_ko, ptr @fmt_hk_thr_ko, ptr @fmt_hk_thr_en
  br label %pfx_arg1
m_hk_init:
  %p35 = select i1 %is_ko, ptr @fmt_hk_init_ko, ptr @fmt_hk_init_en
  br label %pfx_arg1
m_clip:
  %c_len = call i32 @lml_wstr_len(ptr %arg1)
  %c_empty = icmp eq i32 %c_len, 0
  br i1 %c_empty, label %m_clip_plain, label %m_clip_err
m_clip_plain:
  %cp = call ptr @msg_static_w(i32 28, i32 %lang)
  %cn = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %cp)
  ret i32 %cn
m_clip_err:
  %p36 = select i1 %is_ko, ptr @fmt_clip_ko, ptr @fmt_clip_en
  br label %pfx_arg1
m_set_dir:
  %p37 = select i1 %is_ko, ptr @fmt_set_dir_ko, ptr @fmt_set_dir_en
  br label %pfx_arg1
m_set_ser:
  %p38 = select i1 %is_ko, ptr @fmt_set_ser_ko, ptr @fmt_set_ser_en
  br label %pfx_arg1
m_set_save:
  %p39 = select i1 %is_ko, ptr @fmt_set_save_ko, ptr @fmt_set_save_en
  br label %pfx_arg1
m_key_read:
  %p40 = select i1 %is_ko, ptr @fmt_key_read_ko, ptr @fmt_key_read_en
  br label %pfx_arg1
m_key_store:
  %p41 = select i1 %is_ko, ptr @fmt_key_store_ko, ptr @fmt_key_store_en
  br label %pfx_arg1

pfx_arg1:
  %pfx = phi ptr [ %p34, %m_hk_thr ], [ %p35, %m_hk_init ], [ %p36, %m_clip_err ],
                 [ %p37, %m_set_dir ], [ %p38, %m_set_ser ], [ %p39, %m_set_save ],
                 [ %p40, %m_key_read ], [ %p41, %m_key_store ]
  %na = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr %pfx)
  %nb = call i32 @lml_wstr_append(ptr %out_buf, i32 %out_cap, ptr %arg1)
  ret i32 %nb

unknown:
  %u = call i32 @lml_wstr_copy(ptr %out_buf, i32 %out_cap, ptr @w_empty_str)
  ret i32 %u
}

; ============================================================================
; KOREAN_NAMES (126 entries, strictly sorted by lowercase ASCII code)
; ============================================================================

@kn_c_0 = private unnamed_addr constant [4 x i8] [i8 97, i8 99, i8 101, i8 0], align 1 ; "ace"
@kn_n_0 = private unnamed_addr constant [4 x i16] [i16 50500, i16 52404, i16 50612, i16 0], align 2 ; "아체어"
@kn_c_1 = private unnamed_addr constant [3 x i8] [i8 97, i8 102, i8 0], align 1 ; "af"
@kn_n_1 = private unnamed_addr constant [7 x i16] [i16 50500, i16 54532, i16 47532, i16 52856, i16 49828, i16 50612, i16 0], align 2 ; "아프리칸스어"
@kn_c_2 = private unnamed_addr constant [3 x i8] [i8 97, i8 110, i8 0], align 1 ; "an"
@kn_n_2 = private unnamed_addr constant [5 x i16] [i16 50500, i16 46972, i16 44260, i16 50612, i16 0], align 2 ; "아라곤어"
@kn_c_3 = private unnamed_addr constant [3 x i8] [i8 97, i8 114, i8 0], align 1 ; "ar"
@kn_n_3 = private unnamed_addr constant [4 x i16] [i16 50500, i16 46989, i16 50612, i16 0], align 2 ; "아랍어"
@kn_c_4 = private unnamed_addr constant [3 x i8] [i8 97, i8 115, i8 0], align 1 ; "as"
@kn_n_4 = private unnamed_addr constant [4 x i16] [i16 50500, i16 49340, i16 50612, i16 0], align 2 ; "아삼어"
@kn_c_5 = private unnamed_addr constant [3 x i8] [i8 97, i8 121, i8 0], align 1 ; "ay"
@kn_n_5 = private unnamed_addr constant [6 x i16] [i16 50500, i16 51060, i16 47560, i16 46972, i16 50612, i16 0], align 2 ; "아이마라어"
@kn_c_6 = private unnamed_addr constant [3 x i8] [i8 97, i8 122, i8 0], align 1 ; "az"
@kn_n_6 = private unnamed_addr constant [8 x i16] [i16 50500, i16 51228, i16 47476, i16 48148, i16 51060, i16 51092, i16 50612, i16 0], align 2 ; "아제르바이잔어"
@kn_c_7 = private unnamed_addr constant [3 x i8] [i8 98, i8 97, i8 0], align 1 ; "ba"
@kn_n_7 = private unnamed_addr constant [6 x i16] [i16 48148, i16 49884, i16 53412, i16 47476, i16 50612, i16 0], align 2 ; "바시키르어"
@kn_c_8 = private unnamed_addr constant [3 x i8] [i8 98, i8 101, i8 0], align 1 ; "be"
@kn_n_8 = private unnamed_addr constant [6 x i16] [i16 48296, i16 46972, i16 47336, i16 49828, i16 50612, i16 0], align 2 ; "벨라루스어"
@kn_c_9 = private unnamed_addr constant [3 x i8] [i8 98, i8 103, i8 0], align 1 ; "bg"
@kn_n_9 = private unnamed_addr constant [6 x i16] [i16 48520, i16 44032, i16 47532, i16 50500, i16 50612, i16 0], align 2 ; "불가리아어"
@kn_c_10 = private unnamed_addr constant [4 x i8] [i8 98, i8 104, i8 111, i8 0], align 1 ; "bho"
@kn_n_10 = private unnamed_addr constant [6 x i16] [i16 48372, i16 51648, i16 54392, i16 47532, i16 50612, i16 0], align 2 ; "보지푸리어"
@kn_c_11 = private unnamed_addr constant [3 x i8] [i8 98, i8 110, i8 0], align 1 ; "bn"
@kn_n_11 = private unnamed_addr constant [4 x i16] [i16 48309, i16 44264, i16 50612, i16 0], align 2 ; "벵골어"
@kn_c_12 = private unnamed_addr constant [3 x i8] [i8 98, i8 114, i8 0], align 1 ; "br"
@kn_n_12 = private unnamed_addr constant [6 x i16] [i16 48652, i16 47476, i16 53440, i16 45684, i16 50612, i16 0], align 2 ; "브르타뉴어"
@kn_c_13 = private unnamed_addr constant [3 x i8] [i8 98, i8 115, i8 0], align 1 ; "bs"
@kn_n_13 = private unnamed_addr constant [6 x i16] [i16 48372, i16 49828, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "보스니아어"
@kn_c_14 = private unnamed_addr constant [3 x i8] [i8 99, i8 97, i8 0], align 1 ; "ca"
@kn_n_14 = private unnamed_addr constant [6 x i16] [i16 52852, i16 53448, i16 47336, i16 45264, i16 50612, i16 0], align 2 ; "카탈루냐어"
@kn_c_15 = private unnamed_addr constant [4 x i8] [i8 99, i8 101, i8 98, i8 0], align 1 ; "ceb"
@kn_n_15 = private unnamed_addr constant [6 x i16] [i16 49464, i16 48512, i16 50500, i16 45432, i16 50612, i16 0], align 2 ; "세부아노어"
@kn_c_16 = private unnamed_addr constant [4 x i8] [i8 99, i8 107, i8 98, i8 0], align 1 ; "ckb"
@kn_n_16 = private unnamed_addr constant [10 x i16] [i16 53216, i16 47476, i16 46300, i16 50612, i16 40, i16 49548, i16 46972, i16 45768, i16 41, i16 0], align 2 ; "쿠르드어(소라니)"
@kn_c_17 = private unnamed_addr constant [3 x i8] [i8 99, i8 115, i8 0], align 1 ; "cs"
@kn_n_17 = private unnamed_addr constant [4 x i16] [i16 52404, i16 53076, i16 50612, i16 0], align 2 ; "체코어"
@kn_c_18 = private unnamed_addr constant [3 x i8] [i8 99, i8 121, i8 0], align 1 ; "cy"
@kn_n_18 = private unnamed_addr constant [5 x i16] [i16 50920, i16 51068, i16 49828, i16 50612, i16 0], align 2 ; "웨일스어"
@kn_c_19 = private unnamed_addr constant [3 x i8] [i8 100, i8 97, i8 0], align 1 ; "da"
@kn_n_19 = private unnamed_addr constant [5 x i16] [i16 45940, i16 47560, i16 53356, i16 50612, i16 0], align 2 ; "덴마크어"
@kn_c_20 = private unnamed_addr constant [3 x i8] [i8 100, i8 101, i8 0], align 1 ; "de"
@kn_n_20 = private unnamed_addr constant [4 x i16] [i16 46021, i16 51068, i16 50612, i16 0], align 2 ; "독일어"
@kn_c_21 = private unnamed_addr constant [6 x i8] [i8 100, i8 101, i8 45, i8 99, i8 104, i8 0], align 1 ; "de-ch"
@kn_n_21 = private unnamed_addr constant [9 x i16] [i16 46021, i16 51068, i16 50612, i16 40, i16 49828, i16 50948, i16 49828, i16 41, i16 0], align 2 ; "독일어(스위스)"
@kn_c_22 = private unnamed_addr constant [6 x i8] [i8 100, i8 101, i8 45, i8 100, i8 101, i8 0], align 1 ; "de-de"
@kn_n_22 = private unnamed_addr constant [4 x i16] [i16 46021, i16 51068, i16 50612, i16 0], align 2 ; "독일어"
@kn_c_23 = private unnamed_addr constant [3 x i8] [i8 101, i8 108, i8 0], align 1 ; "el"
@kn_n_23 = private unnamed_addr constant [5 x i16] [i16 44536, i16 47532, i16 49828, i16 50612, i16 0], align 2 ; "그리스어"
@kn_c_24 = private unnamed_addr constant [3 x i8] [i8 101, i8 110, i8 0], align 1 ; "en"
@kn_n_24 = private unnamed_addr constant [3 x i16] [i16 50689, i16 50612, i16 0], align 2 ; "영어"
@kn_c_25 = private unnamed_addr constant [6 x i8] [i8 101, i8 110, i8 45, i8 103, i8 98, i8 0], align 1 ; "en-gb"
@kn_n_25 = private unnamed_addr constant [7 x i16] [i16 50689, i16 50612, i16 40, i16 50689, i16 44397, i16 41, i16 0], align 2 ; "영어(영국)"
@kn_c_26 = private unnamed_addr constant [6 x i8] [i8 101, i8 110, i8 45, i8 117, i8 115, i8 0], align 1 ; "en-us"
@kn_n_26 = private unnamed_addr constant [7 x i16] [i16 50689, i16 50612, i16 40, i16 48120, i16 44397, i16 41, i16 0], align 2 ; "영어(미국)"
@kn_c_27 = private unnamed_addr constant [3 x i8] [i8 101, i8 111, i8 0], align 1 ; "eo"
@kn_n_27 = private unnamed_addr constant [7 x i16] [i16 50640, i16 49828, i16 54168, i16 46976, i16 53664, i16 50612, i16 0], align 2 ; "에스페란토어"
@kn_c_28 = private unnamed_addr constant [3 x i8] [i8 101, i8 115, i8 0], align 1 ; "es"
@kn_n_28 = private unnamed_addr constant [5 x i16] [i16 49828, i16 54168, i16 51064, i16 50612, i16 0], align 2 ; "스페인어"
@kn_c_29 = private unnamed_addr constant [7 x i8] [i8 101, i8 115, i8 45, i8 52, i8 49, i8 57, i8 0], align 1 ; "es-419"
@kn_n_29 = private unnamed_addr constant [14 x i16] [i16 49828, i16 54168, i16 51064, i16 50612, i16 40, i16 46972, i16 54004, i16 32, i16 50500, i16 47700, i16 47532, i16 52852, i16 41, i16 0], align 2 ; "스페인어(라틴 아메리카)"
@kn_c_30 = private unnamed_addr constant [6 x i8] [i8 101, i8 115, i8 45, i8 101, i8 115, i8 0], align 1 ; "es-es"
@kn_n_30 = private unnamed_addr constant [5 x i16] [i16 49828, i16 54168, i16 51064, i16 50612, i16 0], align 2 ; "스페인어"
@kn_c_31 = private unnamed_addr constant [3 x i8] [i8 101, i8 116, i8 0], align 1 ; "et"
@kn_n_31 = private unnamed_addr constant [7 x i16] [i16 50640, i16 49828, i16 53664, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "에스토니아어"
@kn_c_32 = private unnamed_addr constant [3 x i8] [i8 101, i8 117, i8 0], align 1 ; "eu"
@kn_n_32 = private unnamed_addr constant [5 x i16] [i16 48148, i16 49828, i16 53356, i16 50612, i16 0], align 2 ; "바스크어"
@kn_c_33 = private unnamed_addr constant [3 x i8] [i8 102, i8 97, i8 0], align 1 ; "fa"
@kn_n_33 = private unnamed_addr constant [6 x i16] [i16 54168, i16 47476, i16 49884, i16 50500, i16 50612, i16 0], align 2 ; "페르시아어"
@kn_c_34 = private unnamed_addr constant [3 x i8] [i8 102, i8 105, i8 0], align 1 ; "fi"
@kn_n_34 = private unnamed_addr constant [5 x i16] [i16 54592, i16 46976, i16 46300, i16 50612, i16 0], align 2 ; "핀란드어"
@kn_c_35 = private unnamed_addr constant [3 x i8] [i8 102, i8 114, i8 0], align 1 ; "fr"
@kn_n_35 = private unnamed_addr constant [5 x i16] [i16 54532, i16 46993, i16 49828, i16 50612, i16 0], align 2 ; "프랑스어"
@kn_c_36 = private unnamed_addr constant [6 x i8] [i8 102, i8 114, i8 45, i8 99, i8 97, i8 0], align 1 ; "fr-ca"
@kn_n_36 = private unnamed_addr constant [10 x i16] [i16 54532, i16 46993, i16 49828, i16 50612, i16 40, i16 52880, i16 45208, i16 45796, i16 41, i16 0], align 2 ; "프랑스어(캐나다)"
@kn_c_37 = private unnamed_addr constant [6 x i8] [i8 102, i8 114, i8 45, i8 102, i8 114, i8 0], align 1 ; "fr-fr"
@kn_n_37 = private unnamed_addr constant [5 x i16] [i16 54532, i16 46993, i16 49828, i16 50612, i16 0], align 2 ; "프랑스어"
@kn_c_38 = private unnamed_addr constant [3 x i8] [i8 103, i8 97, i8 0], align 1 ; "ga"
@kn_n_38 = private unnamed_addr constant [6 x i16] [i16 50500, i16 51068, i16 47004, i16 46300, i16 50612, i16 0], align 2 ; "아일랜드어"
@kn_c_39 = private unnamed_addr constant [3 x i8] [i8 103, i8 108, i8 0], align 1 ; "gl"
@kn_n_39 = private unnamed_addr constant [6 x i16] [i16 44040, i16 47532, i16 49884, i16 50500, i16 50612, i16 0], align 2 ; "갈리시아어"
@kn_c_40 = private unnamed_addr constant [3 x i8] [i8 103, i8 110, i8 0], align 1 ; "gn"
@kn_n_40 = private unnamed_addr constant [5 x i16] [i16 44284, i16 46972, i16 45768, i16 50612, i16 0], align 2 ; "과라니어"
@kn_c_41 = private unnamed_addr constant [4 x i8] [i8 103, i8 111, i8 109, i8 0], align 1 ; "gom"
@kn_n_41 = private unnamed_addr constant [4 x i16] [i16 53080, i16 52856, i16 50612, i16 0], align 2 ; "콘칸어"
@kn_c_42 = private unnamed_addr constant [3 x i8] [i8 103, i8 117, i8 0], align 1 ; "gu"
@kn_n_42 = private unnamed_addr constant [6 x i16] [i16 44396, i16 51088, i16 46972, i16 53944, i16 50612, i16 0], align 2 ; "구자라트어"
@kn_c_43 = private unnamed_addr constant [3 x i8] [i8 104, i8 97, i8 0], align 1 ; "ha"
@kn_n_43 = private unnamed_addr constant [5 x i16] [i16 54616, i16 50864, i16 49324, i16 50612, i16 0], align 2 ; "하우사어"
@kn_c_44 = private unnamed_addr constant [3 x i8] [i8 104, i8 101, i8 0], align 1 ; "he"
@kn_n_44 = private unnamed_addr constant [5 x i16] [i16 55176, i16 48652, i16 47532, i16 50612, i16 0], align 2 ; "히브리어"
@kn_c_45 = private unnamed_addr constant [3 x i8] [i8 104, i8 105, i8 0], align 1 ; "hi"
@kn_n_45 = private unnamed_addr constant [4 x i16] [i16 55180, i16 46356, i16 50612, i16 0], align 2 ; "힌디어"
@kn_c_46 = private unnamed_addr constant [3 x i8] [i8 104, i8 114, i8 0], align 1 ; "hr"
@kn_n_46 = private unnamed_addr constant [7 x i16] [i16 53356, i16 47196, i16 50500, i16 54000, i16 50500, i16 50612, i16 0], align 2 ; "크로아티아어"
@kn_c_47 = private unnamed_addr constant [3 x i8] [i8 104, i8 116, i8 0], align 1 ; "ht"
@kn_n_47 = private unnamed_addr constant [9 x i16] [i16 50500, i16 51060, i16 54000, i16 32, i16 53356, i16 47532, i16 50732, i16 50612, i16 0], align 2 ; "아이티 크리올어"
@kn_c_48 = private unnamed_addr constant [3 x i8] [i8 104, i8 117, i8 0], align 1 ; "hu"
@kn_n_48 = private unnamed_addr constant [5 x i16] [i16 54749, i16 44032, i16 47532, i16 50612, i16 0], align 2 ; "헝가리어"
@kn_c_49 = private unnamed_addr constant [3 x i8] [i8 104, i8 121, i8 0], align 1 ; "hy"
@kn_n_49 = private unnamed_addr constant [7 x i16] [i16 50500, i16 47476, i16 47700, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "아르메니아어"
@kn_c_50 = private unnamed_addr constant [3 x i8] [i8 105, i8 100, i8 0], align 1 ; "id"
@kn_n_50 = private unnamed_addr constant [7 x i16] [i16 51064, i16 46020, i16 45348, i16 49884, i16 50500, i16 50612, i16 0], align 2 ; "인도네시아어"
@kn_c_51 = private unnamed_addr constant [3 x i8] [i8 105, i8 103, i8 0], align 1 ; "ig"
@kn_n_51 = private unnamed_addr constant [5 x i16] [i16 51060, i16 44536, i16 48372, i16 50612, i16 0], align 2 ; "이그보어"
@kn_c_52 = private unnamed_addr constant [3 x i8] [i8 105, i8 115, i8 0], align 1 ; "is"
@kn_n_52 = private unnamed_addr constant [7 x i16] [i16 50500, i16 51060, i16 49836, i16 46976, i16 46300, i16 50612, i16 0], align 2 ; "아이슬란드어"
@kn_c_53 = private unnamed_addr constant [3 x i8] [i8 105, i8 116, i8 0], align 1 ; "it"
@kn_n_53 = private unnamed_addr constant [6 x i16] [i16 51060, i16 53448, i16 47532, i16 50500, i16 50612, i16 0], align 2 ; "이탈리아어"
@kn_c_54 = private unnamed_addr constant [3 x i8] [i8 106, i8 97, i8 0], align 1 ; "ja"
@kn_n_54 = private unnamed_addr constant [4 x i16] [i16 51068, i16 48376, i16 50612, i16 0], align 2 ; "일본어"
@kn_c_55 = private unnamed_addr constant [3 x i8] [i8 106, i8 118, i8 0], align 1 ; "jv"
@kn_n_55 = private unnamed_addr constant [4 x i16] [i16 51088, i16 48148, i16 50612, i16 0], align 2 ; "자바어"
@kn_c_56 = private unnamed_addr constant [3 x i8] [i8 107, i8 97, i8 0], align 1 ; "ka"
@kn_n_56 = private unnamed_addr constant [5 x i16] [i16 51312, i16 51648, i16 50500, i16 50612, i16 0], align 2 ; "조지아어"
@kn_c_57 = private unnamed_addr constant [3 x i8] [i8 107, i8 107, i8 0], align 1 ; "kk"
@kn_n_57 = private unnamed_addr constant [5 x i16] [i16 52852, i16 51088, i16 55120, i16 50612, i16 0], align 2 ; "카자흐어"
@kn_c_58 = private unnamed_addr constant [4 x i8] [i8 107, i8 109, i8 114, i8 0], align 1 ; "kmr"
@kn_n_58 = private unnamed_addr constant [11 x i16] [i16 53216, i16 47476, i16 46300, i16 50612, i16 40, i16 53216, i16 47476, i16 47564, i16 51648, i16 41, i16 0], align 2 ; "쿠르드어(쿠르만지)"
@kn_c_59 = private unnamed_addr constant [3 x i8] [i8 107, i8 111, i8 0], align 1 ; "ko"
@kn_n_59 = private unnamed_addr constant [4 x i16] [i16 54620, i16 44397, i16 50612, i16 0], align 2 ; "한국어"
@kn_c_60 = private unnamed_addr constant [3 x i8] [i8 107, i8 121, i8 0], align 1 ; "ky"
@kn_n_60 = private unnamed_addr constant [6 x i16] [i16 53412, i16 47476, i16 44592, i16 49828, i16 50612, i16 0], align 2 ; "키르기스어"
@kn_c_61 = private unnamed_addr constant [3 x i8] [i8 108, i8 97, i8 0], align 1 ; "la"
@kn_n_61 = private unnamed_addr constant [4 x i16] [i16 46972, i16 54004, i16 50612, i16 0], align 2 ; "라틴어"
@kn_c_62 = private unnamed_addr constant [3 x i8] [i8 108, i8 98, i8 0], align 1 ; "lb"
@kn_n_62 = private unnamed_addr constant [7 x i16] [i16 47337, i16 49480, i16 48512, i16 47476, i16 53356, i16 50612, i16 0], align 2 ; "룩셈부르크어"
@kn_c_63 = private unnamed_addr constant [4 x i8] [i8 108, i8 109, i8 111, i8 0], align 1 ; "lmo"
@kn_n_63 = private unnamed_addr constant [6 x i16] [i16 47212, i16 48148, i16 47476, i16 46300, i16 50612, i16 0], align 2 ; "롬바르드어"
@kn_c_64 = private unnamed_addr constant [3 x i8] [i8 108, i8 110, i8 0], align 1 ; "ln"
@kn_n_64 = private unnamed_addr constant [5 x i16] [i16 47553, i16 44040, i16 46972, i16 50612, i16 0], align 2 ; "링갈라어"
@kn_c_65 = private unnamed_addr constant [3 x i8] [i8 108, i8 116, i8 0], align 1 ; "lt"
@kn_n_65 = private unnamed_addr constant [7 x i16] [i16 47532, i16 53804, i16 50500, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "리투아니아어"
@kn_c_66 = private unnamed_addr constant [3 x i8] [i8 108, i8 118, i8 0], align 1 ; "lv"
@kn_n_66 = private unnamed_addr constant [6 x i16] [i16 46972, i16 53944, i16 48708, i16 50500, i16 50612, i16 0], align 2 ; "라트비아어"
@kn_c_67 = private unnamed_addr constant [4 x i8] [i8 109, i8 97, i8 105, i8 0], align 1 ; "mai"
@kn_n_67 = private unnamed_addr constant [6 x i16] [i16 47560, i16 51060, i16 54008, i16 47532, i16 50612, i16 0], align 2 ; "마이틸리어"
@kn_c_68 = private unnamed_addr constant [3 x i8] [i8 109, i8 103, i8 0], align 1 ; "mg"
@kn_n_68 = private unnamed_addr constant [6 x i16] [i16 47568, i16 46972, i16 44032, i16 49884, i16 50612, i16 0], align 2 ; "말라가시어"
@kn_c_69 = private unnamed_addr constant [3 x i8] [i8 109, i8 105, i8 0], align 1 ; "mi"
@kn_n_69 = private unnamed_addr constant [5 x i16] [i16 47560, i16 50724, i16 47532, i16 50612, i16 0], align 2 ; "마오리어"
@kn_c_70 = private unnamed_addr constant [3 x i8] [i8 109, i8 107, i8 0], align 1 ; "mk"
@kn_n_70 = private unnamed_addr constant [7 x i16] [i16 47560, i16 52992, i16 46020, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "마케도니아어"
@kn_c_71 = private unnamed_addr constant [3 x i8] [i8 109, i8 108, i8 0], align 1 ; "ml"
@kn_n_71 = private unnamed_addr constant [6 x i16] [i16 47568, i16 46972, i16 50564, i16 46988, i16 50612, i16 0], align 2 ; "말라얄람어"
@kn_c_72 = private unnamed_addr constant [3 x i8] [i8 109, i8 110, i8 0], align 1 ; "mn"
@kn_n_72 = private unnamed_addr constant [4 x i16] [i16 47805, i16 44264, i16 50612, i16 0], align 2 ; "몽골어"
@kn_c_73 = private unnamed_addr constant [3 x i8] [i8 109, i8 114, i8 0], align 1 ; "mr"
@kn_n_73 = private unnamed_addr constant [5 x i16] [i16 47560, i16 46972, i16 54000, i16 50612, i16 0], align 2 ; "마라티어"
@kn_c_74 = private unnamed_addr constant [3 x i8] [i8 109, i8 115, i8 0], align 1 ; "ms"
@kn_n_74 = private unnamed_addr constant [5 x i16] [i16 47568, i16 47112, i16 51060, i16 50612, i16 0], align 2 ; "말레이어"
@kn_c_75 = private unnamed_addr constant [3 x i8] [i8 109, i8 116, i8 0], align 1 ; "mt"
@kn_n_75 = private unnamed_addr constant [4 x i16] [i16 47792, i16 53440, i16 50612, i16 0], align 2 ; "몰타어"
@kn_c_76 = private unnamed_addr constant [3 x i8] [i8 109, i8 121, i8 0], align 1 ; "my"
@kn_n_76 = private unnamed_addr constant [4 x i16] [i16 48260, i16 47560, i16 50612, i16 0], align 2 ; "버마어"
@kn_c_77 = private unnamed_addr constant [3 x i8] [i8 110, i8 98, i8 0], align 1 ; "nb"
@kn_n_77 = private unnamed_addr constant [11 x i16] [i16 45432, i16 47476, i16 50920, i16 51060, i16 50612, i16 40, i16 48372, i16 53356, i16 47792, i16 41, i16 0], align 2 ; "노르웨이어(보크몰)"
@kn_c_78 = private unnamed_addr constant [3 x i8] [i8 110, i8 101, i8 0], align 1 ; "ne"
@kn_n_78 = private unnamed_addr constant [4 x i16] [i16 45348, i16 54036, i16 50612, i16 0], align 2 ; "네팔어"
@kn_c_79 = private unnamed_addr constant [3 x i8] [i8 110, i8 108, i8 0], align 1 ; "nl"
@kn_n_79 = private unnamed_addr constant [6 x i16] [i16 45348, i16 45916, i16 46976, i16 46300, i16 50612, i16 0], align 2 ; "네덜란드어"
@kn_c_80 = private unnamed_addr constant [3 x i8] [i8 111, i8 99, i8 0], align 1 ; "oc"
@kn_n_80 = private unnamed_addr constant [4 x i16] [i16 50724, i16 53356, i16 50612, i16 0], align 2 ; "오크어"
@kn_c_81 = private unnamed_addr constant [3 x i8] [i8 111, i8 109, i8 0], align 1 ; "om"
@kn_n_81 = private unnamed_addr constant [5 x i16] [i16 50724, i16 47196, i16 47784, i16 50612, i16 0], align 2 ; "오로모어"
@kn_c_82 = private unnamed_addr constant [3 x i8] [i8 112, i8 97, i8 0], align 1 ; "pa"
@kn_n_82 = private unnamed_addr constant [5 x i16] [i16 54144, i16 51088, i16 48652, i16 50612, i16 0], align 2 ; "펀자브어"
@kn_c_83 = private unnamed_addr constant [4 x i8] [i8 112, i8 97, i8 103, i8 0], align 1 ; "pag"
@kn_n_83 = private unnamed_addr constant [6 x i16] [i16 54049, i16 44032, i16 49884, i16 45212, i16 50612, i16 0], align 2 ; "팡가시난어"
@kn_c_84 = private unnamed_addr constant [4 x i8] [i8 112, i8 97, i8 109, i8 0], align 1 ; "pam"
@kn_n_84 = private unnamed_addr constant [5 x i16] [i16 54044, i16 54049, i16 44032, i16 50612, i16 0], align 2 ; "팜팡가어"
@kn_c_85 = private unnamed_addr constant [3 x i8] [i8 112, i8 108, i8 0], align 1 ; "pl"
@kn_n_85 = private unnamed_addr constant [5 x i16] [i16 54260, i16 46976, i16 46300, i16 50612, i16 0], align 2 ; "폴란드어"
@kn_c_86 = private unnamed_addr constant [4 x i8] [i8 112, i8 114, i8 115, i8 0], align 1 ; "prs"
@kn_n_86 = private unnamed_addr constant [4 x i16] [i16 45796, i16 47532, i16 50612, i16 0], align 2 ; "다리어"
@kn_c_87 = private unnamed_addr constant [3 x i8] [i8 112, i8 115, i8 0], align 1 ; "ps"
@kn_n_87 = private unnamed_addr constant [5 x i16] [i16 54028, i16 49800, i16 53664, i16 50612, i16 0], align 2 ; "파슈토어"
@kn_c_88 = private unnamed_addr constant [3 x i8] [i8 112, i8 116, i8 0], align 1 ; "pt"
@kn_n_88 = private unnamed_addr constant [6 x i16] [i16 54252, i16 47476, i16 53804, i16 44040, i16 50612, i16 0], align 2 ; "포르투갈어"
@kn_c_89 = private unnamed_addr constant [6 x i8] [i8 112, i8 116, i8 45, i8 98, i8 114, i8 0], align 1 ; "pt-br"
@kn_n_89 = private unnamed_addr constant [11 x i16] [i16 54252, i16 47476, i16 53804, i16 44040, i16 50612, i16 40, i16 48652, i16 46972, i16 51656, i16 41, i16 0], align 2 ; "포르투갈어(브라질)"
@kn_c_90 = private unnamed_addr constant [6 x i8] [i8 112, i8 116, i8 45, i8 112, i8 116, i8 0], align 1 ; "pt-pt"
@kn_n_90 = private unnamed_addr constant [12 x i16] [i16 54252, i16 47476, i16 53804, i16 44040, i16 50612, i16 40, i16 54252, i16 47476, i16 53804, i16 44040, i16 41, i16 0], align 2 ; "포르투갈어(포르투갈)"
@kn_c_91 = private unnamed_addr constant [3 x i8] [i8 113, i8 117, i8 0], align 1 ; "qu"
@kn_n_91 = private unnamed_addr constant [5 x i16] [i16 52992, i16 52628, i16 50500, i16 50612, i16 0], align 2 ; "케추아어"
@kn_c_92 = private unnamed_addr constant [3 x i8] [i8 114, i8 111, i8 0], align 1 ; "ro"
@kn_n_92 = private unnamed_addr constant [6 x i16] [i16 47336, i16 47560, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "루마니아어"
@kn_c_93 = private unnamed_addr constant [3 x i8] [i8 114, i8 117, i8 0], align 1 ; "ru"
@kn_n_93 = private unnamed_addr constant [5 x i16] [i16 47084, i16 49884, i16 50500, i16 50612, i16 0], align 2 ; "러시아어"
@kn_c_94 = private unnamed_addr constant [3 x i8] [i8 115, i8 97, i8 0], align 1 ; "sa"
@kn_n_94 = private unnamed_addr constant [7 x i16] [i16 49328, i16 49828, i16 53356, i16 47532, i16 53944, i16 50612, i16 0], align 2 ; "산스크리트어"
@kn_c_95 = private unnamed_addr constant [4 x i8] [i8 115, i8 99, i8 110, i8 0], align 1 ; "scn"
@kn_n_95 = private unnamed_addr constant [6 x i16] [i16 49884, i16 52832, i16 47532, i16 50500, i16 50612, i16 0], align 2 ; "시칠리아어"
@kn_c_96 = private unnamed_addr constant [3 x i8] [i8 115, i8 107, i8 0], align 1 ; "sk"
@kn_n_96 = private unnamed_addr constant [7 x i16] [i16 49836, i16 47196, i16 48148, i16 53412, i16 50500, i16 50612, i16 0], align 2 ; "슬로바키아어"
@kn_c_97 = private unnamed_addr constant [3 x i8] [i8 115, i8 108, i8 0], align 1 ; "sl"
@kn_n_97 = private unnamed_addr constant [7 x i16] [i16 49836, i16 47196, i16 48288, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "슬로베니아어"
@kn_c_98 = private unnamed_addr constant [3 x i8] [i8 115, i8 113, i8 0], align 1 ; "sq"
@kn_n_98 = private unnamed_addr constant [6 x i16] [i16 50508, i16 48148, i16 45768, i16 50500, i16 50612, i16 0], align 2 ; "알바니아어"
@kn_c_99 = private unnamed_addr constant [3 x i8] [i8 115, i8 114, i8 0], align 1 ; "sr"
@kn_n_99 = private unnamed_addr constant [6 x i16] [i16 49464, i16 47476, i16 48708, i16 50500, i16 50612, i16 0], align 2 ; "세르비아어"
@kn_c_100 = private unnamed_addr constant [3 x i8] [i8 115, i8 116, i8 0], align 1 ; "st"
@kn_n_100 = private unnamed_addr constant [4 x i16] [i16 49548, i16 53664, i16 50612, i16 0], align 2 ; "소토어"
@kn_c_101 = private unnamed_addr constant [3 x i8] [i8 115, i8 117, i8 0], align 1 ; "su"
@kn_n_101 = private unnamed_addr constant [4 x i16] [i16 49692, i16 45796, i16 50612, i16 0], align 2 ; "순다어"
@kn_c_102 = private unnamed_addr constant [3 x i8] [i8 115, i8 118, i8 0], align 1 ; "sv"
@kn_n_102 = private unnamed_addr constant [5 x i16] [i16 49828, i16 50920, i16 45940, i16 50612, i16 0], align 2 ; "스웨덴어"
@kn_c_103 = private unnamed_addr constant [3 x i8] [i8 115, i8 119, i8 0], align 1 ; "sw"
@kn_n_103 = private unnamed_addr constant [6 x i16] [i16 49828, i16 50752, i16 55184, i16 47532, i16 50612, i16 0], align 2 ; "스와힐리어"
@kn_c_104 = private unnamed_addr constant [3 x i8] [i8 116, i8 97, i8 0], align 1 ; "ta"
@kn_n_104 = private unnamed_addr constant [4 x i16] [i16 53440, i16 48128, i16 50612, i16 0], align 2 ; "타밀어"
@kn_c_105 = private unnamed_addr constant [3 x i8] [i8 116, i8 101, i8 0], align 1 ; "te"
@kn_n_105 = private unnamed_addr constant [5 x i16] [i16 53588, i16 47336, i16 44396, i16 50612, i16 0], align 2 ; "텔루구어"
@kn_c_106 = private unnamed_addr constant [3 x i8] [i8 116, i8 103, i8 0], align 1 ; "tg"
@kn_n_106 = private unnamed_addr constant [5 x i16] [i16 53440, i16 51648, i16 53356, i16 50612, i16 0], align 2 ; "타지크어"
@kn_c_107 = private unnamed_addr constant [3 x i8] [i8 116, i8 104, i8 0], align 1 ; "th"
@kn_n_107 = private unnamed_addr constant [4 x i16] [i16 53468, i16 44397, i16 50612, i16 0], align 2 ; "태국어"
@kn_c_108 = private unnamed_addr constant [3 x i8] [i8 116, i8 107, i8 0], align 1 ; "tk"
@kn_n_108 = private unnamed_addr constant [6 x i16] [i16 53804, i16 47476, i16 53356, i16 47704, i16 50612, i16 0], align 2 ; "투르크멘어"
@kn_c_109 = private unnamed_addr constant [3 x i8] [i8 116, i8 108, i8 0], align 1 ; "tl"
@kn_n_109 = private unnamed_addr constant [6 x i16] [i16 53440, i16 44040, i16 47196, i16 44536, i16 50612, i16 0], align 2 ; "타갈로그어"
@kn_c_110 = private unnamed_addr constant [3 x i8] [i8 116, i8 110, i8 0], align 1 ; "tn"
@kn_n_110 = private unnamed_addr constant [5 x i16] [i16 52768, i16 50752, i16 45208, i16 50612, i16 0], align 2 ; "츠와나어"
@kn_c_111 = private unnamed_addr constant [3 x i8] [i8 116, i8 114, i8 0], align 1 ; "tr"
@kn_n_111 = private unnamed_addr constant [6 x i16] [i16 53888, i16 47476, i16 53412, i16 50696, i16 50612, i16 0], align 2 ; "튀르키예어"
@kn_c_112 = private unnamed_addr constant [3 x i8] [i8 116, i8 115, i8 0], align 1 ; "ts"
@kn_n_112 = private unnamed_addr constant [4 x i16] [i16 52509, i16 44032, i16 50612, i16 0], align 2 ; "총가어"
@kn_c_113 = private unnamed_addr constant [3 x i8] [i8 116, i8 116, i8 0], align 1 ; "tt"
@kn_n_113 = private unnamed_addr constant [5 x i16] [i16 53440, i16 53440, i16 47476, i16 50612, i16 0], align 2 ; "타타르어"
@kn_c_114 = private unnamed_addr constant [3 x i8] [i8 117, i8 107, i8 0], align 1 ; "uk"
@kn_n_114 = private unnamed_addr constant [7 x i16] [i16 50864, i16 53356, i16 46972, i16 51060, i16 45208, i16 50612, i16 0], align 2 ; "우크라이나어"
@kn_c_115 = private unnamed_addr constant [3 x i8] [i8 117, i8 114, i8 0], align 1 ; "ur"
@kn_n_115 = private unnamed_addr constant [5 x i16] [i16 50864, i16 47476, i16 46160, i16 50612, i16 0], align 2 ; "우르두어"
@kn_c_116 = private unnamed_addr constant [3 x i8] [i8 117, i8 122, i8 0], align 1 ; "uz"
@kn_n_116 = private unnamed_addr constant [6 x i16] [i16 50864, i16 51592, i16 48288, i16 53356, i16 50612, i16 0], align 2 ; "우즈베크어"
@kn_c_117 = private unnamed_addr constant [3 x i8] [i8 118, i8 105, i8 0], align 1 ; "vi"
@kn_n_117 = private unnamed_addr constant [5 x i16] [i16 48288, i16 53944, i16 45224, i16 50612, i16 0], align 2 ; "베트남어"
@kn_c_118 = private unnamed_addr constant [3 x i8] [i8 119, i8 111, i8 0], align 1 ; "wo"
@kn_n_118 = private unnamed_addr constant [5 x i16] [i16 50900, i16 47196, i16 54532, i16 50612, i16 0], align 2 ; "월로프어"
@kn_c_119 = private unnamed_addr constant [3 x i8] [i8 120, i8 104, i8 0], align 1 ; "xh"
@kn_n_119 = private unnamed_addr constant [4 x i16] [i16 53076, i16 49324, i16 50612, i16 0], align 2 ; "코사어"
@kn_c_120 = private unnamed_addr constant [3 x i8] [i8 121, i8 105, i8 0], align 1 ; "yi"
@kn_n_120 = private unnamed_addr constant [5 x i16] [i16 51060, i16 46356, i16 49884, i16 50612, i16 0], align 2 ; "이디시어"
@kn_c_121 = private unnamed_addr constant [4 x i8] [i8 121, i8 117, i8 101, i8 0], align 1 ; "yue"
@kn_n_121 = private unnamed_addr constant [4 x i16] [i16 44305, i16 46181, i16 50612, i16 0], align 2 ; "광둥어"
@kn_c_122 = private unnamed_addr constant [3 x i8] [i8 122, i8 104, i8 0], align 1 ; "zh"
@kn_n_122 = private unnamed_addr constant [4 x i16] [i16 51473, i16 44397, i16 50612, i16 0], align 2 ; "중국어"
@kn_c_123 = private unnamed_addr constant [8 x i8] [i8 122, i8 104, i8 45, i8 104, i8 97, i8 110, i8 115, i8 0], align 1 ; "zh-hans"
@kn_n_123 = private unnamed_addr constant [8 x i16] [i16 51473, i16 44397, i16 50612, i16 40, i16 44036, i16 52404, i16 41, i16 0], align 2 ; "중국어(간체)"
@kn_c_124 = private unnamed_addr constant [8 x i8] [i8 122, i8 104, i8 45, i8 104, i8 97, i8 110, i8 116, i8 0], align 1 ; "zh-hant"
@kn_n_124 = private unnamed_addr constant [8 x i16] [i16 51473, i16 44397, i16 50612, i16 40, i16 48264, i16 52404, i16 41, i16 0], align 2 ; "중국어(번체)"
@kn_c_125 = private unnamed_addr constant [3 x i8] [i8 122, i8 117, i8 0], align 1 ; "zu"
@kn_n_125 = private unnamed_addr constant [4 x i16] [i16 51460, i16 47336, i16 50612, i16 0], align 2 ; "줄루어"
@g_korean_names = dso_local constant [126 x %struct.CodeNamePair] [
  %struct.CodeNamePair { ptr @kn_c_0, ptr @kn_n_0 },
  %struct.CodeNamePair { ptr @kn_c_1, ptr @kn_n_1 },
  %struct.CodeNamePair { ptr @kn_c_2, ptr @kn_n_2 },
  %struct.CodeNamePair { ptr @kn_c_3, ptr @kn_n_3 },
  %struct.CodeNamePair { ptr @kn_c_4, ptr @kn_n_4 },
  %struct.CodeNamePair { ptr @kn_c_5, ptr @kn_n_5 },
  %struct.CodeNamePair { ptr @kn_c_6, ptr @kn_n_6 },
  %struct.CodeNamePair { ptr @kn_c_7, ptr @kn_n_7 },
  %struct.CodeNamePair { ptr @kn_c_8, ptr @kn_n_8 },
  %struct.CodeNamePair { ptr @kn_c_9, ptr @kn_n_9 },
  %struct.CodeNamePair { ptr @kn_c_10, ptr @kn_n_10 },
  %struct.CodeNamePair { ptr @kn_c_11, ptr @kn_n_11 },
  %struct.CodeNamePair { ptr @kn_c_12, ptr @kn_n_12 },
  %struct.CodeNamePair { ptr @kn_c_13, ptr @kn_n_13 },
  %struct.CodeNamePair { ptr @kn_c_14, ptr @kn_n_14 },
  %struct.CodeNamePair { ptr @kn_c_15, ptr @kn_n_15 },
  %struct.CodeNamePair { ptr @kn_c_16, ptr @kn_n_16 },
  %struct.CodeNamePair { ptr @kn_c_17, ptr @kn_n_17 },
  %struct.CodeNamePair { ptr @kn_c_18, ptr @kn_n_18 },
  %struct.CodeNamePair { ptr @kn_c_19, ptr @kn_n_19 },
  %struct.CodeNamePair { ptr @kn_c_20, ptr @kn_n_20 },
  %struct.CodeNamePair { ptr @kn_c_21, ptr @kn_n_21 },
  %struct.CodeNamePair { ptr @kn_c_22, ptr @kn_n_22 },
  %struct.CodeNamePair { ptr @kn_c_23, ptr @kn_n_23 },
  %struct.CodeNamePair { ptr @kn_c_24, ptr @kn_n_24 },
  %struct.CodeNamePair { ptr @kn_c_25, ptr @kn_n_25 },
  %struct.CodeNamePair { ptr @kn_c_26, ptr @kn_n_26 },
  %struct.CodeNamePair { ptr @kn_c_27, ptr @kn_n_27 },
  %struct.CodeNamePair { ptr @kn_c_28, ptr @kn_n_28 },
  %struct.CodeNamePair { ptr @kn_c_29, ptr @kn_n_29 },
  %struct.CodeNamePair { ptr @kn_c_30, ptr @kn_n_30 },
  %struct.CodeNamePair { ptr @kn_c_31, ptr @kn_n_31 },
  %struct.CodeNamePair { ptr @kn_c_32, ptr @kn_n_32 },
  %struct.CodeNamePair { ptr @kn_c_33, ptr @kn_n_33 },
  %struct.CodeNamePair { ptr @kn_c_34, ptr @kn_n_34 },
  %struct.CodeNamePair { ptr @kn_c_35, ptr @kn_n_35 },
  %struct.CodeNamePair { ptr @kn_c_36, ptr @kn_n_36 },
  %struct.CodeNamePair { ptr @kn_c_37, ptr @kn_n_37 },
  %struct.CodeNamePair { ptr @kn_c_38, ptr @kn_n_38 },
  %struct.CodeNamePair { ptr @kn_c_39, ptr @kn_n_39 },
  %struct.CodeNamePair { ptr @kn_c_40, ptr @kn_n_40 },
  %struct.CodeNamePair { ptr @kn_c_41, ptr @kn_n_41 },
  %struct.CodeNamePair { ptr @kn_c_42, ptr @kn_n_42 },
  %struct.CodeNamePair { ptr @kn_c_43, ptr @kn_n_43 },
  %struct.CodeNamePair { ptr @kn_c_44, ptr @kn_n_44 },
  %struct.CodeNamePair { ptr @kn_c_45, ptr @kn_n_45 },
  %struct.CodeNamePair { ptr @kn_c_46, ptr @kn_n_46 },
  %struct.CodeNamePair { ptr @kn_c_47, ptr @kn_n_47 },
  %struct.CodeNamePair { ptr @kn_c_48, ptr @kn_n_48 },
  %struct.CodeNamePair { ptr @kn_c_49, ptr @kn_n_49 },
  %struct.CodeNamePair { ptr @kn_c_50, ptr @kn_n_50 },
  %struct.CodeNamePair { ptr @kn_c_51, ptr @kn_n_51 },
  %struct.CodeNamePair { ptr @kn_c_52, ptr @kn_n_52 },
  %struct.CodeNamePair { ptr @kn_c_53, ptr @kn_n_53 },
  %struct.CodeNamePair { ptr @kn_c_54, ptr @kn_n_54 },
  %struct.CodeNamePair { ptr @kn_c_55, ptr @kn_n_55 },
  %struct.CodeNamePair { ptr @kn_c_56, ptr @kn_n_56 },
  %struct.CodeNamePair { ptr @kn_c_57, ptr @kn_n_57 },
  %struct.CodeNamePair { ptr @kn_c_58, ptr @kn_n_58 },
  %struct.CodeNamePair { ptr @kn_c_59, ptr @kn_n_59 },
  %struct.CodeNamePair { ptr @kn_c_60, ptr @kn_n_60 },
  %struct.CodeNamePair { ptr @kn_c_61, ptr @kn_n_61 },
  %struct.CodeNamePair { ptr @kn_c_62, ptr @kn_n_62 },
  %struct.CodeNamePair { ptr @kn_c_63, ptr @kn_n_63 },
  %struct.CodeNamePair { ptr @kn_c_64, ptr @kn_n_64 },
  %struct.CodeNamePair { ptr @kn_c_65, ptr @kn_n_65 },
  %struct.CodeNamePair { ptr @kn_c_66, ptr @kn_n_66 },
  %struct.CodeNamePair { ptr @kn_c_67, ptr @kn_n_67 },
  %struct.CodeNamePair { ptr @kn_c_68, ptr @kn_n_68 },
  %struct.CodeNamePair { ptr @kn_c_69, ptr @kn_n_69 },
  %struct.CodeNamePair { ptr @kn_c_70, ptr @kn_n_70 },
  %struct.CodeNamePair { ptr @kn_c_71, ptr @kn_n_71 },
  %struct.CodeNamePair { ptr @kn_c_72, ptr @kn_n_72 },
  %struct.CodeNamePair { ptr @kn_c_73, ptr @kn_n_73 },
  %struct.CodeNamePair { ptr @kn_c_74, ptr @kn_n_74 },
  %struct.CodeNamePair { ptr @kn_c_75, ptr @kn_n_75 },
  %struct.CodeNamePair { ptr @kn_c_76, ptr @kn_n_76 },
  %struct.CodeNamePair { ptr @kn_c_77, ptr @kn_n_77 },
  %struct.CodeNamePair { ptr @kn_c_78, ptr @kn_n_78 },
  %struct.CodeNamePair { ptr @kn_c_79, ptr @kn_n_79 },
  %struct.CodeNamePair { ptr @kn_c_80, ptr @kn_n_80 },
  %struct.CodeNamePair { ptr @kn_c_81, ptr @kn_n_81 },
  %struct.CodeNamePair { ptr @kn_c_82, ptr @kn_n_82 },
  %struct.CodeNamePair { ptr @kn_c_83, ptr @kn_n_83 },
  %struct.CodeNamePair { ptr @kn_c_84, ptr @kn_n_84 },
  %struct.CodeNamePair { ptr @kn_c_85, ptr @kn_n_85 },
  %struct.CodeNamePair { ptr @kn_c_86, ptr @kn_n_86 },
  %struct.CodeNamePair { ptr @kn_c_87, ptr @kn_n_87 },
  %struct.CodeNamePair { ptr @kn_c_88, ptr @kn_n_88 },
  %struct.CodeNamePair { ptr @kn_c_89, ptr @kn_n_89 },
  %struct.CodeNamePair { ptr @kn_c_90, ptr @kn_n_90 },
  %struct.CodeNamePair { ptr @kn_c_91, ptr @kn_n_91 },
  %struct.CodeNamePair { ptr @kn_c_92, ptr @kn_n_92 },
  %struct.CodeNamePair { ptr @kn_c_93, ptr @kn_n_93 },
  %struct.CodeNamePair { ptr @kn_c_94, ptr @kn_n_94 },
  %struct.CodeNamePair { ptr @kn_c_95, ptr @kn_n_95 },
  %struct.CodeNamePair { ptr @kn_c_96, ptr @kn_n_96 },
  %struct.CodeNamePair { ptr @kn_c_97, ptr @kn_n_97 },
  %struct.CodeNamePair { ptr @kn_c_98, ptr @kn_n_98 },
  %struct.CodeNamePair { ptr @kn_c_99, ptr @kn_n_99 },
  %struct.CodeNamePair { ptr @kn_c_100, ptr @kn_n_100 },
  %struct.CodeNamePair { ptr @kn_c_101, ptr @kn_n_101 },
  %struct.CodeNamePair { ptr @kn_c_102, ptr @kn_n_102 },
  %struct.CodeNamePair { ptr @kn_c_103, ptr @kn_n_103 },
  %struct.CodeNamePair { ptr @kn_c_104, ptr @kn_n_104 },
  %struct.CodeNamePair { ptr @kn_c_105, ptr @kn_n_105 },
  %struct.CodeNamePair { ptr @kn_c_106, ptr @kn_n_106 },
  %struct.CodeNamePair { ptr @kn_c_107, ptr @kn_n_107 },
  %struct.CodeNamePair { ptr @kn_c_108, ptr @kn_n_108 },
  %struct.CodeNamePair { ptr @kn_c_109, ptr @kn_n_109 },
  %struct.CodeNamePair { ptr @kn_c_110, ptr @kn_n_110 },
  %struct.CodeNamePair { ptr @kn_c_111, ptr @kn_n_111 },
  %struct.CodeNamePair { ptr @kn_c_112, ptr @kn_n_112 },
  %struct.CodeNamePair { ptr @kn_c_113, ptr @kn_n_113 },
  %struct.CodeNamePair { ptr @kn_c_114, ptr @kn_n_114 },
  %struct.CodeNamePair { ptr @kn_c_115, ptr @kn_n_115 },
  %struct.CodeNamePair { ptr @kn_c_116, ptr @kn_n_116 },
  %struct.CodeNamePair { ptr @kn_c_117, ptr @kn_n_117 },
  %struct.CodeNamePair { ptr @kn_c_118, ptr @kn_n_118 },
  %struct.CodeNamePair { ptr @kn_c_119, ptr @kn_n_119 },
  %struct.CodeNamePair { ptr @kn_c_120, ptr @kn_n_120 },
  %struct.CodeNamePair { ptr @kn_c_121, ptr @kn_n_121 },
  %struct.CodeNamePair { ptr @kn_c_122, ptr @kn_n_122 },
  %struct.CodeNamePair { ptr @kn_c_123, ptr @kn_n_123 },
  %struct.CodeNamePair { ptr @kn_c_124, ptr @kn_n_124 },
  %struct.CodeNamePair { ptr @kn_c_125, ptr @kn_n_125 }
], align 8
@g_korean_names_count = dso_local constant i32 126, align 4

define dso_local ptr @lang_korean_name_w(ptr %code_utf8) minsize optsize nounwind {
entry:
  %is_null = icmp eq ptr %code_utf8, null
  br i1 %is_null, label %not_found, label %loop
loop:
  %lo = phi i32 [ 0, %entry ], [ %lo_next, %go_right ], [ %lo, %go_left ]
  %hi = phi i32 [ 126, %entry ], [ %hi, %go_right ], [ %mid, %go_left ]
  %done = icmp sge i32 %lo, %hi
  br i1 %done, label %not_found, label %probe
probe:
  %diff = sub i32 %hi, %lo
  %half = lshr i32 %diff, 1
  %mid = add i32 %lo, %half
  %mid64 = sext i32 %mid to i64
  %entry_p = getelementptr %struct.CodeNamePair, ptr @g_korean_names, i64 %mid64
  %key_p = getelementptr %struct.CodeNamePair, ptr %entry_p, i32 0, i32 0
  %key = load ptr, ptr %key_p, align 8
  %cmp = call i32 @lml_str_cmp_icase(ptr %key, ptr %code_utf8)
  %is_eq = icmp eq i32 %cmp, 0
  br i1 %is_eq, label %found, label %branch
branch:
  %is_lt = icmp slt i32 %cmp, 0
  br i1 %is_lt, label %go_right, label %go_left
go_right:
  %lo_next = add i32 %mid, 1
  br label %loop
go_left:
  br label %loop
found:
  %val_p = getelementptr %struct.CodeNamePair, ptr %entry_p, i32 0, i32 1
  %val = load ptr, ptr %val_p, align 8
  ret ptr %val
not_found:
  ret ptr null
}

; ============================================================================
; FALLBACK_LANGUAGES (20 entries)
; ============================================================================

@fb_c_0 = private unnamed_addr constant [3 x i8] [i8 75, i8 79, i8 0], align 1 ; "KO"
@fb_n_0 = private unnamed_addr constant [7 x i8] [i8 75, i8 111, i8 114, i8 101, i8 97, i8 110, i8 0], align 1 ; "Korean"
@fb_c_1 = private unnamed_addr constant [6 x i8] [i8 69, i8 78, i8 45, i8 85, i8 83, i8 0], align 1 ; "EN-US"
@fb_n_1 = private unnamed_addr constant [19 x i8] [i8 69, i8 110, i8 103, i8 108, i8 105, i8 115, i8 104, i8 32, i8 40, i8 65, i8 109, i8 101, i8 114, i8 105, i8 99, i8 97, i8 110, i8 41, i8 0], align 1 ; "English (American)"
@fb_c_2 = private unnamed_addr constant [6 x i8] [i8 69, i8 78, i8 45, i8 71, i8 66, i8 0], align 1 ; "EN-GB"
@fb_n_2 = private unnamed_addr constant [18 x i8] [i8 69, i8 110, i8 103, i8 108, i8 105, i8 115, i8 104, i8 32, i8 40, i8 66, i8 114, i8 105, i8 116, i8 105, i8 115, i8 104, i8 41, i8 0], align 1 ; "English (British)"
@fb_c_3 = private unnamed_addr constant [3 x i8] [i8 74, i8 65, i8 0], align 1 ; "JA"
@fb_n_3 = private unnamed_addr constant [9 x i8] [i8 74, i8 97, i8 112, i8 97, i8 110, i8 101, i8 115, i8 101, i8 0], align 1 ; "Japanese"
@fb_c_4 = private unnamed_addr constant [8 x i8] [i8 90, i8 72, i8 45, i8 72, i8 65, i8 78, i8 83, i8 0], align 1 ; "ZH-HANS"
@fb_n_4 = private unnamed_addr constant [21 x i8] [i8 67, i8 104, i8 105, i8 110, i8 101, i8 115, i8 101, i8 32, i8 40, i8 83, i8 105, i8 109, i8 112, i8 108, i8 105, i8 102, i8 105, i8 101, i8 100, i8 41, i8 0], align 1 ; "Chinese (Simplified)"
@fb_c_5 = private unnamed_addr constant [8 x i8] [i8 90, i8 72, i8 45, i8 72, i8 65, i8 78, i8 84, i8 0], align 1 ; "ZH-HANT"
@fb_n_5 = private unnamed_addr constant [22 x i8] [i8 67, i8 104, i8 105, i8 110, i8 101, i8 115, i8 101, i8 32, i8 40, i8 84, i8 114, i8 97, i8 100, i8 105, i8 116, i8 105, i8 111, i8 110, i8 97, i8 108, i8 41, i8 0], align 1 ; "Chinese (Traditional)"
@fb_c_6 = private unnamed_addr constant [3 x i8] [i8 68, i8 69, i8 0], align 1 ; "DE"
@fb_n_6 = private unnamed_addr constant [7 x i8] [i8 71, i8 101, i8 114, i8 109, i8 97, i8 110, i8 0], align 1 ; "German"
@fb_c_7 = private unnamed_addr constant [3 x i8] [i8 70, i8 82, i8 0], align 1 ; "FR"
@fb_n_7 = private unnamed_addr constant [7 x i8] [i8 70, i8 114, i8 101, i8 110, i8 99, i8 104, i8 0], align 1 ; "French"
@fb_c_8 = private unnamed_addr constant [3 x i8] [i8 69, i8 83, i8 0], align 1 ; "ES"
@fb_n_8 = private unnamed_addr constant [8 x i8] [i8 83, i8 112, i8 97, i8 110, i8 105, i8 115, i8 104, i8 0], align 1 ; "Spanish"
@fb_c_9 = private unnamed_addr constant [3 x i8] [i8 73, i8 84, i8 0], align 1 ; "IT"
@fb_n_9 = private unnamed_addr constant [8 x i8] [i8 73, i8 116, i8 97, i8 108, i8 105, i8 97, i8 110, i8 0], align 1 ; "Italian"
@fb_c_10 = private unnamed_addr constant [6 x i8] [i8 80, i8 84, i8 45, i8 66, i8 82, i8 0], align 1 ; "PT-BR"
@fb_n_10 = private unnamed_addr constant [23 x i8] [i8 80, i8 111, i8 114, i8 116, i8 117, i8 103, i8 117, i8 101, i8 115, i8 101, i8 32, i8 40, i8 66, i8 114, i8 97, i8 122, i8 105, i8 108, i8 105, i8 97, i8 110, i8 41, i8 0], align 1 ; "Portuguese (Brazilian)"
@fb_c_11 = private unnamed_addr constant [6 x i8] [i8 80, i8 84, i8 45, i8 80, i8 84, i8 0], align 1 ; "PT-PT"
@fb_n_11 = private unnamed_addr constant [22 x i8] [i8 80, i8 111, i8 114, i8 116, i8 117, i8 103, i8 117, i8 101, i8 115, i8 101, i8 32, i8 40, i8 69, i8 117, i8 114, i8 111, i8 112, i8 101, i8 97, i8 110, i8 41, i8 0], align 1 ; "Portuguese (European)"
@fb_c_12 = private unnamed_addr constant [3 x i8] [i8 78, i8 76, i8 0], align 1 ; "NL"
@fb_n_12 = private unnamed_addr constant [6 x i8] [i8 68, i8 117, i8 116, i8 99, i8 104, i8 0], align 1 ; "Dutch"
@fb_c_13 = private unnamed_addr constant [3 x i8] [i8 80, i8 76, i8 0], align 1 ; "PL"
@fb_n_13 = private unnamed_addr constant [7 x i8] [i8 80, i8 111, i8 108, i8 105, i8 115, i8 104, i8 0], align 1 ; "Polish"
@fb_c_14 = private unnamed_addr constant [3 x i8] [i8 82, i8 85, i8 0], align 1 ; "RU"
@fb_n_14 = private unnamed_addr constant [8 x i8] [i8 82, i8 117, i8 115, i8 115, i8 105, i8 97, i8 110, i8 0], align 1 ; "Russian"
@fb_c_15 = private unnamed_addr constant [3 x i8] [i8 85, i8 75, i8 0], align 1 ; "UK"
@fb_n_15 = private unnamed_addr constant [10 x i8] [i8 85, i8 107, i8 114, i8 97, i8 105, i8 110, i8 105, i8 97, i8 110, i8 0], align 1 ; "Ukrainian"
@fb_c_16 = private unnamed_addr constant [3 x i8] [i8 84, i8 82, i8 0], align 1 ; "TR"
@fb_n_16 = private unnamed_addr constant [8 x i8] [i8 84, i8 117, i8 114, i8 107, i8 105, i8 115, i8 104, i8 0], align 1 ; "Turkish"
@fb_c_17 = private unnamed_addr constant [3 x i8] [i8 83, i8 86, i8 0], align 1 ; "SV"
@fb_n_17 = private unnamed_addr constant [8 x i8] [i8 83, i8 119, i8 101, i8 100, i8 105, i8 115, i8 104, i8 0], align 1 ; "Swedish"
@fb_c_18 = private unnamed_addr constant [3 x i8] [i8 68, i8 65, i8 0], align 1 ; "DA"
@fb_n_18 = private unnamed_addr constant [7 x i8] [i8 68, i8 97, i8 110, i8 105, i8 115, i8 104, i8 0], align 1 ; "Danish"
@fb_c_19 = private unnamed_addr constant [3 x i8] [i8 73, i8 68, i8 0], align 1 ; "ID"
@fb_n_19 = private unnamed_addr constant [11 x i8] [i8 73, i8 110, i8 100, i8 111, i8 110, i8 101, i8 115, i8 105, i8 97, i8 110, i8 0], align 1 ; "Indonesian"
@g_fallback_langs = dso_local constant [20 x %struct.CodeNamePair] [
  %struct.CodeNamePair { ptr @fb_c_0, ptr @fb_n_0 },
  %struct.CodeNamePair { ptr @fb_c_1, ptr @fb_n_1 },
  %struct.CodeNamePair { ptr @fb_c_2, ptr @fb_n_2 },
  %struct.CodeNamePair { ptr @fb_c_3, ptr @fb_n_3 },
  %struct.CodeNamePair { ptr @fb_c_4, ptr @fb_n_4 },
  %struct.CodeNamePair { ptr @fb_c_5, ptr @fb_n_5 },
  %struct.CodeNamePair { ptr @fb_c_6, ptr @fb_n_6 },
  %struct.CodeNamePair { ptr @fb_c_7, ptr @fb_n_7 },
  %struct.CodeNamePair { ptr @fb_c_8, ptr @fb_n_8 },
  %struct.CodeNamePair { ptr @fb_c_9, ptr @fb_n_9 },
  %struct.CodeNamePair { ptr @fb_c_10, ptr @fb_n_10 },
  %struct.CodeNamePair { ptr @fb_c_11, ptr @fb_n_11 },
  %struct.CodeNamePair { ptr @fb_c_12, ptr @fb_n_12 },
  %struct.CodeNamePair { ptr @fb_c_13, ptr @fb_n_13 },
  %struct.CodeNamePair { ptr @fb_c_14, ptr @fb_n_14 },
  %struct.CodeNamePair { ptr @fb_c_15, ptr @fb_n_15 },
  %struct.CodeNamePair { ptr @fb_c_16, ptr @fb_n_16 },
  %struct.CodeNamePair { ptr @fb_c_17, ptr @fb_n_17 },
  %struct.CodeNamePair { ptr @fb_c_18, ptr @fb_n_18 },
  %struct.CodeNamePair { ptr @fb_c_19, ptr @fb_n_19 }
], align 8
@g_fallback_langs_count = dso_local constant i32 20, align 4
