; 05_platform_http.ll -- Windows platform integration (DPI, monitors, theme/uxtheme,
; startup registry, global Ctrl+F9 hotkey, clipboard/SendInput capture & replace,
; working-set trim) and winhttp.dll DeepL API client + async workers.

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

%struct.Rect = type { i32, i32, i32, i32 }
%struct.Point = type { i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }

; Event payloads delivered to UI thread via @app_post_msg (heap allocated, freed by UI thread)
; CaptureEvent: ok, text_w (heap), source_hwnd, anchor, err_w[256]
%struct.CaptureEvent = type { i32, ptr, ptr, %struct.PopupAnchor, [256 x i16] }
; TranslateEvent: ok, err_kind, http_status, allow_switch, target_code[16], text_w (heap), detected[16], err_detail_w[256]
; err_kind: 0=none, 1=EmptyText, 2=TextTooLarge, 3=InvalidApiKey, 4=Request, 5=Api, 6=InvalidResponse
%struct.TranslateEvent = type { i32, i32, i32, i32, [16 x i8], ptr, [16 x i8], [256 x i16] }
; LanguagesEvent: ok, use_free, api_key[256], count, langs[256]
%struct.LanguagesEvent = type { i32, i32, [256 x i8], i32, [256 x %struct.LangEntry] }
; ReplaceEvent: anchor, err_w[256]
%struct.ReplaceEvent = type { %struct.PopupAnchor, [256 x i16] }

; Worker job structs
%struct.TranslateJob = type { i64, i32, i32, [16 x i8], [256 x i8], ptr } ; serial, use_free, allow_switch, target_code, api_key, source_text_w (heap copy)
%struct.LanguagesJob = type { i64, i32, [256 x i8] } ; serial, use_free, api_key
%struct.ReplaceJob = type { i64, ptr, ptr, %struct.PopupAnchor, ptr } ; serial, owner_hwnd, source_hwnd, anchor, text_w (heap copy)

; Callback to tray host (defined in 09_tray_main.ll, stubbed in test_runner.ll)
declare void @app_post_msg(i32, i64, i64)

; Runtime, i18n & JSON imports
declare ptr @memset(ptr, i32, i64)
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @memmove(ptr, ptr, i64)
declare ptr @dp_alloc_zero(i64)
declare void @dp_free(ptr)
declare void @buf_init(ptr)
declare void @buf_free(ptr)
declare i32 @buf_push_bytes(ptr, ptr, i32)
declare i64 @dp_pack_point(i32, i32)
declare i32 @str_len(ptr)
declare i32 @str_copy(ptr, i32, ptr)
declare i32 @wstr_len(ptr)
declare i32 @wstr_copy(ptr, i32, ptr)
declare i32 @wstr_append(ptr, i32, ptr)
declare i32 @wstr_from_u32(ptr, i32, i32)
declare i32 @wstr_is_blank(ptr)
declare i32 @utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare ptr @utf8_to_utf16_alloc(ptr, i32)
declare ptr @utf16_to_utf8_alloc(ptr, ptr)
declare i32 @i18n_current()
declare i32 @msg_format_w(i32, i32, ptr, ptr, i32, ptr, i32)
declare i32 @settings_is_valid_api_key(ptr)
declare i32 @json_build_translate_request(ptr, ptr, i32, ptr)
declare i32 @json_parse_translate_response(ptr, i32, ptr, ptr, i32)
declare i32 @json_parse_languages_response(ptr, i32, ptr, i32)
declare i32 @json_parse_error_message(ptr, i32, ptr, i32)

; Win32 imports (kernel32, user32, advapi32, shcore, winhttp)
declare dllimport i32 @GetLastError()
declare dllimport i64 @GetTickCount64()
declare dllimport void @Sleep(i32)
declare dllimport ptr @GetCurrentProcess()
declare dllimport i32 @GetCurrentThreadId()
declare dllimport i32 @SetProcessWorkingSetSize(ptr, i64, i64)
declare dllimport i32 @GetModuleFileNameW(ptr, ptr, i32)
declare dllimport ptr @LoadLibraryW(ptr)
declare dllimport ptr @GetProcAddress(ptr, ptr)
declare dllimport ptr @CreateThread(ptr, i64, ptr, ptr, i32, ptr)
declare dllimport ptr @CreateEventW(ptr, i32, i32, ptr)
declare dllimport i32 @SetEvent(ptr)
declare dllimport i32 @WaitForSingleObject(ptr, i32)
declare dllimport i32 @CloseHandle(ptr)
declare dllimport ptr @CreateMutexW(ptr, i32, ptr)
declare dllimport ptr @GlobalAlloc(i32, i64)
declare dllimport ptr @GlobalLock(ptr)
declare dllimport i32 @GlobalUnlock(ptr)
declare dllimport i64 @GlobalSize(ptr)
declare dllimport ptr @GlobalFree(ptr)

declare dllimport i32 @SetProcessDpiAwarenessContext(ptr)
declare dllimport i32 @GetDpiForSystem()
declare dllimport i32 @GetSystemMetricsForDpi(i32, i32)
declare dllimport i32 @GetDpiForMonitor(ptr, i32, ptr, ptr)
declare dllimport i32 @GetCursorPos(ptr)
declare dllimport ptr @MonitorFromPoint(i64, i32)
declare dllimport i32 @GetMonitorInfoW(ptr, ptr)
declare dllimport ptr @GetForegroundWindow()
declare dllimport i32 @IsWindow(ptr)
declare dllimport i32 @GetWindowThreadProcessId(ptr, ptr)
declare dllimport i32 @AttachThreadInput(i32, i32, i32)
declare dllimport i32 @BringWindowToTop(ptr)
declare dllimport i32 @SetForegroundWindow(ptr)
declare dllimport i16 @GetAsyncKeyState(i32)
declare dllimport i32 @SendInput(i32, ptr, i32)
declare dllimport i32 @RegisterHotKey(ptr, i32, i32, i32)
declare dllimport i32 @UnregisterHotKey(ptr, i32)
declare dllimport i32 @GetMessageW(ptr, ptr, i32, i32)
declare dllimport i32 @PostThreadMessageW(i32, i32, i64, i64)
declare dllimport i32 @GetClipboardSequenceNumber()
declare dllimport i32 @OpenClipboard(ptr)
declare dllimport i32 @CloseClipboard()
declare dllimport i32 @EmptyClipboard()
declare dllimport ptr @GetClipboardData(i32)
declare dllimport ptr @SetClipboardData(i32, ptr)

declare dllimport i32 @RegGetValueW(ptr, ptr, ptr, i32, ptr, ptr, ptr)
declare dllimport i32 @RegSetKeyValueW(ptr, ptr, ptr, i32, ptr, i32)
declare dllimport i32 @RegDeleteKeyValueW(ptr, ptr, ptr)
declare dllimport i32 @RegOpenKeyExW(ptr, ptr, i32, i32, ptr)
declare dllimport i32 @RegNotifyChangeKeyValue(ptr, i32, i32, ptr, i32)
declare dllimport i32 @RegCloseKey(ptr)

declare dllimport ptr @WinHttpOpen(ptr, i32, ptr, ptr, i32)
declare dllimport i32 @WinHttpSetTimeouts(ptr, i32, i32, i32, i32)
declare dllimport ptr @WinHttpConnect(ptr, ptr, i16, i32)
declare dllimport ptr @WinHttpOpenRequest(ptr, ptr, ptr, ptr, ptr, ptr, i32)
declare dllimport i32 @WinHttpAddRequestHeaders(ptr, ptr, i32, i32)
declare dllimport i32 @WinHttpSendRequest(ptr, ptr, i32, ptr, i32, i32, i64)
declare dllimport i32 @WinHttpReceiveResponse(ptr, ptr)
declare dllimport i32 @WinHttpQueryHeaders(ptr, i32, ptr, ptr, ptr, ptr)
declare dllimport i32 @WinHttpQueryDataAvailable(ptr, ptr)
declare dllimport i32 @WinHttpReadData(ptr, ptr, i32, ptr)
declare dllimport i32 @WinHttpCloseHandle(ptr)

; ============================================================================
; Constants & Globals
; ============================================================================

@w_mutex_name = private unnamed_addr constant [32 x i16] [i16 76, i16 111, i16 99, i16 97, i16 108, i16 92, i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 46, i16 83, i16 105, i16 110, i16 103, i16 108, i16 101, i16 73, i16 110, i16 115, i16 116, i16 97, i16 110, i16 99, i16 101, i16 0], align 2
@w_personalize = private unnamed_addr constant [61 x i16] [i16 83, i16 111, i16 102, i16 116, i16 119, i16 97, i16 114, i16 101, i16 92, i16 77, i16 105, i16 99, i16 114, i16 111, i16 115, i16 111, i16 102, i16 116, i16 92, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 92, i16 67, i16 117, i16 114, i16 114, i16 101, i16 110, i16 116, i16 86, i16 101, i16 114, i16 115, i16 105, i16 111, i16 110, i16 92, i16 84, i16 104, i16 101, i16 109, i16 101, i16 115, i16 92, i16 80, i16 101, i16 114, i16 115, i16 111, i16 110, i16 97, i16 108, i16 105, i16 122, i16 101, i16 0], align 2
@w_apps_light = private unnamed_addr constant [18 x i16] [i16 65, i16 112, i16 112, i16 115, i16 85, i16 115, i16 101, i16 76, i16 105, i16 103, i16 104, i16 116, i16 84, i16 104, i16 101, i16 109, i16 101, i16 0], align 2
@w_sys_light = private unnamed_addr constant [21 x i16] [i16 83, i16 121, i16 115, i16 116, i16 101, i16 109, i16 85, i16 115, i16 101, i16 115, i16 76, i16 105, i16 103, i16 104, i16 116, i16 84, i16 104, i16 101, i16 109, i16 101, i16 0], align 2
@w_uxtheme = private unnamed_addr constant [12 x i16] [i16 117, i16 120, i16 116, i16 104, i16 101, i16 109, i16 101, i16 46, i16 100, i16 108, i16 108, i16 0], align 2
@w_run_key = private unnamed_addr constant [46 x i16] [i16 83, i16 111, i16 102, i16 116, i16 119, i16 97, i16 114, i16 101, i16 92, i16 77, i16 105, i16 99, i16 114, i16 111, i16 115, i16 111, i16 102, i16 116, i16 92, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 92, i16 67, i16 117, i16 114, i16 114, i16 101, i16 110, i16 116, i16 86, i16 101, i16 114, i16 115, i16 105, i16 111, i16 110, i16 92, i16 82, i16 117, i16 110, i16 0], align 2
@w_approved_key = private unnamed_addr constant [71 x i16] [i16 83, i16 111, i16 102, i16 116, i16 119, i16 97, i16 114, i16 101, i16 92, i16 77, i16 105, i16 99, i16 114, i16 111, i16 115, i16 111, i16 102, i16 116, i16 92, i16 87, i16 105, i16 110, i16 100, i16 111, i16 119, i16 115, i16 92, i16 67, i16 117, i16 114, i16 114, i16 101, i16 110, i16 116, i16 86, i16 101, i16 114, i16 115, i16 105, i16 111, i16 110, i16 92, i16 69, i16 120, i16 112, i16 108, i16 111, i16 114, i16 101, i16 114, i16 92, i16 83, i16 116, i16 97, i16 114, i16 116, i16 117, i16 112, i16 65, i16 112, i16 112, i16 114, i16 111, i16 118, i16 101, i16 100, i16 92, i16 82, i16 117, i16 110, i16 0], align 2
@w_startup_val = private unnamed_addr constant [12 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2
@w_quote = private unnamed_addr constant [2 x i16] [i16 34, i16 0], align 2
@w_err_pfx = private unnamed_addr constant [7 x i16] [i16 69, i16 114, i16 114, i16 111, i16 114, i16 32, i16 0], align 2

; WinHTTP UTF-16 constants
@w_ua = private unnamed_addr constant [18 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 45, i16 80, i16 111, i16 112, i16 117, i16 112, i16 47, i16 48, i16 46, i16 50, i16 46, i16 48, i16 0], align 2 ; "DeepL-Popup/0.2.0"
@w_host_free = private unnamed_addr constant [19 x i16] [i16 97, i16 112, i16 105, i16 45, i16 102, i16 114, i16 101, i16 101, i16 46, i16 100, i16 101, i16 101, i16 112, i16 108, i16 46, i16 99, i16 111, i16 109, i16 0], align 2 ; "api-free.deepl.com"
@w_host_pro = private unnamed_addr constant [14 x i16] [i16 97, i16 112, i16 105, i16 46, i16 100, i16 101, i16 101, i16 112, i16 108, i16 46, i16 99, i16 111, i16 109, i16 0], align 2 ; "api.deepl.com"
@w_verb_post = private unnamed_addr constant [5 x i16] [i16 80, i16 79, i16 83, i16 84, i16 0], align 2
@w_verb_get = private unnamed_addr constant [4 x i16] [i16 71, i16 69, i16 84, i16 0], align 2
@w_path_translate = private unnamed_addr constant [14 x i16] [i16 47, i16 118, i16 50, i16 47, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 0], align 2 ; "/v2/translate"
@w_path_langs = private unnamed_addr constant [38 x i16] [i16 47, i16 118, i16 51, i16 47, i16 108, i16 97, i16 110, i16 103, i16 117, i16 97, i16 103, i16 101, i16 115, i16 63, i16 114, i16 101, i16 115, i16 111, i16 117, i16 114, i16 99, i16 101, i16 61, i16 116, i16 114, i16 97, i16 110, i16 115, i16 108, i16 97, i16 116, i16 101, i16 95, i16 116, i16 101, i16 120, i16 116, i16 0], align 2 ; "/v3/languages?resource=translate_text"
@w_hdr_auth_pfx = private unnamed_addr constant [31 x i16] [i16 65, i16 117, i16 116, i16 104, i16 111, i16 114, i16 105, i16 122, i16 97, i16 116, i16 105, i16 111, i16 110, i16 58, i16 32, i16 68, i16 101, i16 101, i16 112, i16 76, i16 45, i16 65, i16 117, i16 116, i16 104, i16 45, i16 75, i16 101, i16 121, i16 32, i16 0], align 2 ; "Authorization: DeepL-Auth-Key "
@w_hdr_ct_json = private unnamed_addr constant [33 x i16] [i16 13, i16 10, i16 67, i16 111, i16 110, i16 116, i16 101, i16 110, i16 116, i16 45, i16 84, i16 121, i16 112, i16 101, i16 58, i16 32, i16 97, i16 112, i16 112, i16 108, i16 105, i16 99, i16 97, i16 116, i16 105, i16 111, i16 110, i16 47, i16 106, i16 115, i16 111, i16 110, i16 0], align 2 ; "\r\nContent-Type: application/json"

; Module state
@g_instance_mutex = internal global ptr null, align 8
@g_ux_loaded = internal global i32 0, align 4
@g_ux_set_mode = internal global ptr null, align 8
@g_ux_flush = internal global ptr null, align 8
@g_ux_applied = internal global i32 0, align 4 ; 0=unset, 1=light, 2=dark
@g_winhttp_session = internal global ptr null, align 8

; Hotkey listener state
@g_hk_thread = internal global ptr null, align 8
@g_hk_tid = internal global i32 0, align 4
@g_hk_ready_ev = internal global ptr null, align 8
@g_hk_ok = internal global i32 0, align 4
@g_hk_err_code = internal global i32 0, align 4

; ============================================================================
; Single Instance, DPI, Monitor, Working Set
; ============================================================================

define dso_local i32 @plat_single_instance_acquire() minsize optsize {
entry:
  %h = call ptr @CreateMutexW(ptr null, i32 0, ptr @w_mutex_name)
  %is_null = icmp eq ptr %h, null
  br i1 %is_null, label %fail, label %chk
chk:
  %le = call i32 @GetLastError()
  %exists = icmp eq i32 %le, 183 ; ERROR_ALREADY_EXISTS
  br i1 %exists, label %dup, label %ok
dup:
  %c = call i32 @CloseHandle(ptr %h)
  ret i32 0
ok:
  store ptr %h, ptr @g_instance_mutex, align 8
  ret i32 1
fail:
  ret i32 1 ; don't block startup if mutex API fails unexpectedly
}

define dso_local void @plat_enable_dpi() minsize optsize {
  %r = call i32 @SetProcessDpiAwarenessContext(ptr inttoptr (i64 -4 to ptr)) ; PER_MONITOR_AWARE_V2
  ret void
}

define dso_local i32 @plat_small_icon_size() minsize optsize {
  %dpi = call i32 @GetDpiForSystem()
  %sz = call i32 @GetSystemMetricsForDpi(i32 49, i32 %dpi) ; SM_CXSMICON = 49
  %ok = icmp sgt i32 %sz, 0
  %r = select i1 %ok, i32 %sz, i32 16
  ret i32 %r
}

define dso_local void @plat_work_area_for_point(i32 %x, i32 %y, ptr %out_area) minsize optsize {
entry:
  %mi = alloca [40 x i8], align 4
  %dx = alloca i32, align 4
  %dy = alloca i32, align 4
  %pt = call i64 @dp_pack_point(i32 %x, i32 %y)
  %mon = call ptr @MonitorFromPoint(i64 %pt, i32 2) ; MONITOR_DEFAULTTONEAREST = 2
  %z = call ptr @memset(ptr %mi, i32 0, i64 40)
  store i32 40, ptr %mi, align 4
  %mon_ok = icmp ne ptr %mon, null
  br i1 %mon_ok, label %get_info, label %fallback
get_info:
  %ok = call i32 @GetMonitorInfoW(ptr %mon, ptr %mi)
  %info_ok = icmp ne i32 %ok, 0
  br i1 %info_ok, label %get_dpi, label %fallback
get_dpi:
  store i32 96, ptr %dx, align 4
  store i32 96, ptr %dy, align 4
  %hr = call i32 @GetDpiForMonitor(ptr %mon, i32 0, ptr %dx, ptr %dy) ; MDT_EFFECTIVE_DPI = 0
  %dpi_ok = icmp eq i32 %hr, 0
  %dpi0 = load i32, ptr %dx, align 4
  %dpi = select i1 %dpi_ok, i32 %dpi0, i32 96
  %df = sitofp i32 %dpi to float
  %scale = fdiv float %df, 9.600000e+01
  ; MONITORINFO.rcWork is at offset 20 (4 x i32)
  %pl = getelementptr i8, ptr %mi, i64 20
  %pt2 = getelementptr i8, ptr %mi, i64 24
  %pr = getelementptr i8, ptr %mi, i64 28
  %pb = getelementptr i8, ptr %mi, i64 32
  %l = load i32, ptr %pl, align 4
  %t = load i32, ptr %pt2, align 4
  %r = load i32, ptr %pr, align 4
  %b = load i32, ptr %pb, align 4
  %o0 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 0
  %o1 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 1
  %o2 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 2
  %o3 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 3
  %o4 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 4
  store i32 %l, ptr %o0, align 4
  store i32 %t, ptr %o1, align 4
  store i32 %r, ptr %o2, align 4
  store i32 %b, ptr %o3, align 4
  store float %scale, ptr %o4, align 4
  ret void
fallback:
  %f0 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 0
  %f1 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 1
  %f2 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 2
  %f3 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 3
  %f4 = getelementptr %struct.WorkArea, ptr %out_area, i32 0, i32 4
  store i32 0, ptr %f0, align 4
  store i32 0, ptr %f1, align 4
  store i32 1920, ptr %f2, align 4
  store i32 1080, ptr %f3, align 4
  store float 1.0, ptr %f4, align 4
  ret void
}

define dso_local void @plat_current_anchor(ptr %out_anchor) minsize optsize {
  %pt = alloca %struct.Point, align 4
  store i32 0, ptr %pt, align 4
  %py = getelementptr %struct.Point, ptr %pt, i32 0, i32 1
  store i32 0, ptr %py, align 4
  %ok = call i32 @GetCursorPos(ptr %pt)
  %x = load i32, ptr %pt, align 4
  %y = load i32, ptr %py, align 4
  %ax = getelementptr %struct.PopupAnchor, ptr %out_anchor, i32 0, i32 0
  %ay = getelementptr %struct.PopupAnchor, ptr %out_anchor, i32 0, i32 1
  %aa = getelementptr %struct.PopupAnchor, ptr %out_anchor, i32 0, i32 2
  store i32 %x, ptr %ax, align 4
  store i32 %y, ptr %ay, align 4
  call void @plat_work_area_for_point(i32 %x, i32 %y, ptr %aa)
  ret void
}

define dso_local i32 @plat_key_is_down(i32 %vk) minsize optsize {
  %s = call i16 @GetAsyncKeyState(i32 %vk)
  %down = icmp slt i16 %s, 0
  %r = zext i1 %down to i32
  ret i32 %r
}

define dso_local i32 @plat_left_button_down() minsize optsize {
  %r = call i32 @plat_key_is_down(i32 1) ; VK_LBUTTON
  ret i32 %r
}

define dso_local i32 @plat_cursor_is_in_rect(i32 %l, i32 %t, i32 %r, i32 %b) minsize optsize {
entry:
  %pt = alloca %struct.Point, align 4
  %ok = call i32 @GetCursorPos(ptr %pt)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %chk, label %ret0
chk:
  %x = load i32, ptr %pt, align 4
  %py = getelementptr %struct.Point, ptr %pt, i32 0, i32 1
  %y = load i32, ptr %py, align 4
  %c1 = icmp sge i32 %x, %l
  %c2 = icmp slt i32 %x, %r
  %c3 = icmp sge i32 %y, %t
  %c4 = icmp slt i32 %y, %b
  %cx = and i1 %c1, %c2
  %cy = and i1 %c3, %c4
  %inside = and i1 %cx, %cy
  %res = zext i1 %inside to i32
  ret i32 %res
ret0:
  ret i32 0
}

define dso_local i32 @plat_bring_to_foreground(ptr %hwnd) minsize optsize {
entry:
  %valid = call i32 @IsWindow(ptr %hwnd)
  %is_v = icmp ne i32 %valid, 0
  br i1 %is_v, label %chk_fg, label %ret0
chk_fg:
  %fg = call ptr @GetForegroundWindow()
  %already = icmp eq ptr %fg, %hwnd
  br i1 %already, label %ret1, label %switch_fg
switch_fg:
  %cur_tid = call i32 @GetCurrentThreadId()
  %fg_tid = call i32 @GetWindowThreadProcessId(ptr %fg, ptr null)
  %has_fg = icmp ne i32 %fg_tid, 0
  %diff_t = icmp ne i32 %fg_tid, %cur_tid
  %try_att = and i1 %has_fg, %diff_t
  br i1 %try_att, label %do_att, label %do_set
do_att:
  %att_r = call i32 @AttachThreadInput(i32 %cur_tid, i32 %fg_tid, i32 1)
  br label %do_set
do_set:
  %attached = phi i32 [ %att_r, %do_att ], [ 0, %switch_fg ]
  %bt = call i32 @BringWindowToTop(ptr %hwnd)
  %sf = call i32 @SetForegroundWindow(ptr %hwnd)
  %was_att = icmp ne i32 %attached, 0
  br i1 %was_att, label %do_det, label %finish
do_det:
  %det = call i32 @AttachThreadInput(i32 %cur_tid, i32 %fg_tid, i32 0)
  br label %finish
finish:
  %fg2 = call ptr @GetForegroundWindow()
  %ok1 = icmp ne i32 %sf, 0
  %ok2 = icmp eq ptr %fg2, %hwnd
  %ok = or i1 %ok1, %ok2
  %res = zext i1 %ok to i32
  ret i32 %res
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local void @plat_trim_working_set() minsize optsize {
  %p = call ptr @GetCurrentProcess()
  %r = call i32 @SetProcessWorkingSetSize(ptr %p, i64 -1, i64 -1)
  ret void
}

; ============================================================================
; Theme Detection, uxtheme Dark Menu (cached, leak-free) & Watcher Thread
; ============================================================================

define internal i32 @personalize_is_zero(ptr %val_name) minsize optsize {
  %val = alloca i32, align 4
  %vtype = alloca i32, align 4
  %vsz = alloca i32, align 4
  store i32 1, ptr %val, align 4
  store i32 0, ptr %vtype, align 4
  store i32 4, ptr %vsz, align 4
  ; HKEY_CURRENT_USER = 0x80000001, RRF_RT_REG_DWORD = 16
  %r = call i32 @RegGetValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_personalize, ptr %val_name, i32 16, ptr %vtype, ptr %val, ptr %vsz)
  %ok = icmp eq i32 %r, 0
  %vt = load i32, ptr %vtype, align 4
  %is_dw = icmp eq i32 %vt, 4 ; REG_DWORD = 4
  %v = load i32, ptr %val, align 4
  %is_z = icmp eq i32 %v, 0
  %a = and i1 %ok, %is_dw
  %b = and i1 %a, %is_z
  %res = zext i1 %b to i32
  ret i32 %res
}

define dso_local i32 @plat_apps_dark_mode() minsize optsize {
  %r = call i32 @personalize_is_zero(ptr @w_apps_light)
  ret i32 %r
}

define dso_local i32 @plat_system_dark_mode() minsize optsize {
  %r = call i32 @personalize_is_zero(ptr @w_sys_light)
  ret i32 %r
}

define dso_local void @plat_set_menu_dark_mode(i32 %dark) minsize optsize {
entry:
  %is_dark = icmp ne i32 %dark, 0
  %target = select i1 %is_dark, i32 2, i32 1
  %prev = load i32, ptr @g_ux_applied, align 4
  %same = icmp eq i32 %prev, %target
  br i1 %same, label %done, label %ensure_ux
ensure_ux:
  %loaded = load i32, ptr @g_ux_loaded, align 4
  %has_l = icmp ne i32 %loaded, 0
  br i1 %has_l, label %apply, label %do_load
do_load:
  store i32 1, ptr @g_ux_loaded, align 4
  %hm = call ptr @LoadLibraryW(ptr @w_uxtheme)
  %hm_ok = icmp ne ptr %hm, null
  br i1 %hm_ok, label %resolve, label %apply
resolve:
  %f1 = call ptr @GetProcAddress(ptr %hm, ptr inttoptr (i64 135 to ptr))
  %f2 = call ptr @GetProcAddress(ptr %hm, ptr inttoptr (i64 136 to ptr))
  store ptr %f1, ptr @g_ux_set_mode, align 8
  store ptr %f2, ptr @g_ux_flush, align 8
  br label %apply
apply:
  %fn_mode = load ptr, ptr @g_ux_set_mode, align 8
  %has_m = icmp ne ptr %fn_mode, null
  br i1 %has_m, label %call_m, label %chk_f
call_m:
  %arg = select i1 %is_dark, i32 2, i32 3 ; FORCE_DARK=2, FORCE_LIGHT=3
  %mr = call i32 %fn_mode(i32 %arg)
  br label %chk_f
chk_f:
  %fn_flush = load ptr, ptr @g_ux_flush, align 8
  %has_f = icmp ne ptr %fn_flush, null
  br i1 %has_f, label %call_f, label %save
call_f:
  call void %fn_flush()
  br label %save
save:
  store i32 %target, ptr @g_ux_applied, align 4
  br label %done
done:
  ret void
}

define internal i32 @theme_watcher_proc(ptr %param) minsize optsize {
entry:
  %key = alloca ptr, align 8
  store ptr null, ptr %key, align 8
  ; KEY_NOTIFY = 0x10
  %r = call i32 @RegOpenKeyExW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_personalize, i32 0, i32 16, ptr %key)
  %ok = icmp eq i32 %r, 0
  br i1 %ok, label %loop, label %ret0
loop:
  %k = load ptr, ptr %key, align 8
  ; REG_NOTIFY_CHANGE_LAST_SET = 4
  %nr = call i32 @RegNotifyChangeKeyValue(ptr %k, i32 0, i32 4, ptr null, i32 0)
  %nok = icmp eq i32 %nr, 0
  br i1 %nok, label %notify, label %close
notify:
  call void @app_post_msg(i32 1, i64 0, i64 0)
  br label %loop
close:
  %cl = call i32 @RegCloseKey(ptr %k)
  br label %ret0
ret0:
  ret i32 0
}

define dso_local void @plat_watch_theme_changes() minsize optsize {
  %h = call ptr @CreateThread(ptr null, i64 0, ptr @theme_watcher_proc, ptr null, i32 0, ptr null)
  %ok = icmp ne ptr %h, null
  br i1 %ok, label %close_h, label %done
close_h:
  %c = call i32 @CloseHandle(ptr %h)
  br label %done
done:
  ret void
}

; ============================================================================
; Launch at Windows Startup (Run + StartupApproved\Run)
; ============================================================================

define dso_local i32 @plat_launch_at_startup() minsize optsize {
entry:
  %sz = alloca i32, align 4
  %appr = alloca [12 x i8], align 1
  %asz = alloca i32, align 4
  store i32 0, ptr %sz, align 4
  ; RRF_RT_REG_SZ = 2
  %r1 = call i32 @RegGetValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_run_key, ptr @w_startup_val, i32 2, ptr null, ptr null, ptr %sz)
  %ok1 = icmp eq i32 %r1, 0
  %more1 = icmp eq i32 %r1, 234 ; ERROR_MORE_DATA
  %reg = or i1 %ok1, %more1
  br i1 %reg, label %chk_appr, label %ret0
chk_appr:
  store i32 12, ptr %asz, align 4
  ; RRF_RT_REG_BINARY = 8
  %r2 = call i32 @RegGetValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_approved_key, ptr @w_startup_val, i32 8, ptr null, ptr %appr, ptr %asz)
  %r2_ok = icmp eq i32 %r2, 0
  br i1 %r2_ok, label %chk_byte, label %ret1
chk_byte:
  %as = load i32, ptr %asz, align 4
  %has_b = icmp ugt i32 %as, 0
  br i1 %has_b, label %chk_bit, label %ret1
chk_bit:
  %b0 = load i8, ptr %appr, align 1
  %bit = and i8 %b0, 1
  %enabled = icmp eq i8 %bit, 0
  %res = zext i1 %enabled to i32
  ret i32 %res
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @plat_set_launch_at_startup(i32 %enabled, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %exe_w = alloca [520 x i16], align 2
  %cmd_w = alloca [540 x i16], align 2
  %c1 = call i32 @RegDeleteKeyValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_approved_key, ptr @w_startup_val)
  %c1_ok = icmp eq i32 %c1, 0
  %c1_nf = icmp eq i32 %c1, 2 ; ERROR_FILE_NOT_FOUND
  %cleared = or i1 %c1_ok, %c1_nf
  br i1 %cleared, label %chk_en, label %fail
chk_en:
  %en = icmp ne i32 %enabled, 0
  br i1 %en, label %do_enable, label %do_disable
do_disable:
  %c2 = call i32 @RegDeleteKeyValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_run_key, ptr @w_startup_val)
  %c2_ok = icmp eq i32 %c2, 0
  %c2_nf = icmp eq i32 %c2, 2
  %rem = or i1 %c2_ok, %c2_nf
  br i1 %rem, label %ok, label %fail
do_enable:
  %n = call i32 @GetModuleFileNameW(ptr null, ptr %exe_w, i32 520)
  %n_gt = icmp ugt i32 %n, 0
  %n_lt = icmp ult i32 %n, 518
  %n_ok = and i1 %n_gt, %n_lt
  br i1 %n_ok, label %write_reg, label %fail
write_reg:
  %q1 = call i32 @wstr_copy(ptr %cmd_w, i32 540, ptr @w_quote)
  %q2 = call i32 @wstr_append(ptr %cmd_w, i32 540, ptr %exe_w)
  %q3 = call i32 @wstr_append(ptr %cmd_w, i32 540, ptr @w_quote)
  %chars1 = add i32 %q3, 1
  %bytes = mul i32 %chars1, 2
  ; REG_SZ = 1
  %w = call i32 @RegSetKeyValueW(ptr inttoptr (i64 2147483649 to ptr), ptr @w_run_key, ptr @w_startup_val, i32 1, ptr %cmd_w, i32 %bytes)
  %w_ok = icmp eq i32 %w, 0
  br i1 %w_ok, label %ok, label %fail
ok:
  ret i32 1
fail:
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 25, i32 %lang, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
}

; ============================================================================
; Clipboard, SendInput, Selection Capture & Replace
; ============================================================================

define internal void @fmt_err_num(i32 %code, ptr %out_w, i32 %cap) minsize optsize {
  %num = alloca [16 x i16], align 2
  %a = call i32 @wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_pfx)
  %b = call i32 @wstr_from_u32(ptr %num, i32 16, i32 %code)
  %c = call i32 @wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

define internal i32 @open_clipboard_retry(ptr %owner, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %code_w = alloca [32 x i16], align 2
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %sleep_next ]
  %ok = call i32 @OpenClipboard(ptr %owner)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %ret1, label %retry
retry:
  %le = call i32 @GetLastError()
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 20
  br i1 %more, label %sleep_next, label %fail
sleep_next:
  call void @Sleep(i32 12)
  br label %loop
fail:
  call void @fmt_err_num(i32 %le, ptr %code_w, i32 32)
  %lang = call i32 @i18n_current()
  %m = call i32 @msg_format_w(i32 36, i32 %lang, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret1:
  ret i32 1
}

; Returns heap-allocated UTF-16 string if CF_UNICODETEXT present, or null (with *out_ok = 1 if empty/no text, 0 on error).
define internal ptr @read_clipboard_text_w(ptr %out_ok) minsize optsize {
entry:
  %dummy_err = alloca [16 x i16], align 2
  %op = call i32 @open_clipboard_retry(ptr null, ptr %dummy_err, i32 16)
  %is_op = icmp ne i32 %op, 0
  br i1 %is_op, label %get_data, label %err_ret
get_data:
  %h = call ptr @GetClipboardData(i32 13) ; CF_UNICODETEXT = 13
  %has_h = icmp ne ptr %h, null
  br i1 %has_h, label %lock, label %close_none
lock:
  %ptr_u16 = call ptr @GlobalLock(ptr %h)
  %has_p = icmp ne ptr %ptr_u16, null
  br i1 %has_p, label %copy, label %close_err
copy:
  %gbytes = call i64 @GlobalSize(ptr %h)
  %units = lshr i64 %gbytes, 1
  br label %scan_nul
scan_nul:
  %si = phi i64 [ 0, %copy ], [ %si1, %scan_next ]
  %at_end = icmp uge i64 %si, %units
  br i1 %at_end, label %alloc_copy, label %scan_ch
scan_ch:
  %sp = getelementptr i16, ptr %ptr_u16, i64 %si
  %ch = load i16, ptr %sp, align 2
  %is_nul = icmp eq i16 %ch, 0
  br i1 %is_nul, label %alloc_copy, label %scan_next
scan_next:
  %si1 = add nuw i64 %si, 1
  br label %scan_nul
alloc_copy:
  %len1 = add i64 %si, 1
  %ab = mul i64 %len1, 2
  %out = call ptr @dp_alloc_zero(i64 %ab)
  %out_ok_b = icmp ne ptr %out, null
  br i1 %out_ok_b, label %do_cp, label %unlock_err
do_cp:
  %cpb = mul i64 %si, 2
  %mc = call ptr @memcpy(ptr %out, ptr %ptr_u16, i64 %cpb)
  %np = getelementptr i16, ptr %out, i64 %si
  store i16 0, ptr %np, align 2
  %ul = call i32 @GlobalUnlock(ptr %h)
  %cl = call i32 @CloseClipboard()
  store i32 1, ptr %out_ok, align 4
  ret ptr %out
unlock_err:
  %ul2 = call i32 @GlobalUnlock(ptr %h)
  br label %close_err
close_none:
  %cl0 = call i32 @CloseClipboard()
  store i32 1, ptr %out_ok, align 4
  ret ptr null
close_err:
  %cl1 = call i32 @CloseClipboard()
  br label %err_ret
err_ret:
  store i32 0, ptr %out_ok, align 4
  ret ptr null
}

define dso_local i32 @plat_copy_text(ptr %owner_hwnd, ptr %text_w, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %code_w = alloca [32 x i16], align 2
  %valid = call i32 @IsWindow(ptr %owner_hwnd)
  %is_v = icmp ne i32 %valid, 0
  br i1 %is_v, label %alloc_g, label %err_unavail
err_unavail:
  %lang0 = call i32 @i18n_current()
  %m0 = call i32 @msg_format_w(i32 16, i32 %lang0, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
alloc_g:
  %wlen = call i32 @wstr_len(ptr %text_w)
  %units = add i32 %wlen, 1
  %u64 = sext i32 %units to i64
  %bytes = mul i64 %u64, 2
  %g = call ptr @GlobalAlloc(i32 2, i64 %bytes) ; GMEM_MOVEABLE = 2
  %g_ok = icmp ne ptr %g, null
  br i1 %g_ok, label %lock_g, label %err_clip_le
lock_g:
  %dst = call ptr @GlobalLock(ptr %g)
  %d_ok = icmp ne ptr %dst, null
  br i1 %d_ok, label %fill_g, label %free_err_plain
fill_g:
  %mc = call ptr @memcpy(ptr %dst, ptr %text_w, i64 %bytes)
  %ul = call i32 @GlobalUnlock(ptr %g)
  %op = call i32 @open_clipboard_retry(ptr %owner_hwnd, ptr %err_w, i32 %err_cap)
  %op_ok = icmp ne i32 %op, 0
  br i1 %op_ok, label %empty_cb, label %free_ret0
empty_cb:
  %em = call i32 @EmptyClipboard()
  %em_ok = icmp ne i32 %em, 0
  br i1 %em_ok, label %set_cb, label %close_free_err
set_cb:
  %sc = call ptr @SetClipboardData(i32 13, ptr %g) ; transfers ownership on success
  %sc_ok = icmp ne ptr %sc, null
  br i1 %sc_ok, label %ok, label %close_free_err
ok:
  %cl = call i32 @CloseClipboard()
  ret i32 1
close_free_err:
  %le1 = call i32 @GetLastError()
  %cl1 = call i32 @CloseClipboard()
  %gf1 = call ptr @GlobalFree(ptr %g)
  call void @fmt_err_num(i32 %le1, ptr %code_w, i32 32)
  %lang1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 36, i32 %lang1, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
free_err_plain:
  %gf2 = call ptr @GlobalFree(ptr %g)
  %lang2 = call i32 @i18n_current()
  %m2 = call i32 @msg_format_w(i32 28, i32 %lang2, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
free_ret0:
  %gf3 = call ptr @GlobalFree(ptr %g)
  ret i32 0
err_clip_le:
  %le0 = call i32 @GetLastError()
  call void @fmt_err_num(i32 %le0, ptr %code_w, i32 32)
  %lang3 = call i32 @i18n_current()
  %m3 = call i32 @msg_format_w(i32 36, i32 %lang3, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
}

define internal void @fill_kbd_input(ptr %slot40, i16 %vk, i32 %flags) minsize optsize {
  %z = call ptr @memset(ptr %slot40, i32 0, i64 40)
  store i32 1, ptr %slot40, align 4 ; INPUT_KEYBOARD = 1
  %p_vk = getelementptr i8, ptr %slot40, i64 8
  %p_fl = getelementptr i8, ptr %slot40, i64 12
  store i16 %vk, ptr %p_vk, align 2
  store i32 %flags, ptr %p_fl, align 4
  ret void
}

define internal i32 @send_ctrl_shortcut(i16 %vk) minsize optsize {
  %in = alloca [160 x i8], align 8 ; 4 x INPUT (40 bytes each)
  %s0 = getelementptr i8, ptr %in, i64 0
  %s1 = getelementptr i8, ptr %in, i64 40
  %s2 = getelementptr i8, ptr %in, i64 80
  %s3 = getelementptr i8, ptr %in, i64 120
  call void @fill_kbd_input(ptr %s0, i16 17, i32 0) ; VK_CONTROL down
  call void @fill_kbd_input(ptr %s1, i16 %vk, i32 0)
  call void @fill_kbd_input(ptr %s2, i16 %vk, i32 2) ; KEYEVENTF_KEYUP
  call void @fill_kbd_input(ptr %s3, i16 17, i32 2)
  %sent = call i32 @SendInput(i32 4, ptr %in, i32 40)
  %ok = icmp eq i32 %sent, 4
  %r = zext i1 %ok to i32
  ret i32 %r
}

define internal i32 @send_single_key(i16 %vk) minsize optsize {
  %in = alloca [80 x i8], align 8 ; 2 x INPUT
  %s0 = getelementptr i8, ptr %in, i64 0
  %s1 = getelementptr i8, ptr %in, i64 40
  call void @fill_kbd_input(ptr %s0, i16 %vk, i32 0)
  call void @fill_kbd_input(ptr %s1, i16 %vk, i32 2)
  %sent = call i32 @SendInput(i32 2, ptr %in, i32 40)
  %ok = icmp eq i32 %sent, 2
  %r = zext i1 %ok to i32
  ret i32 %r
}

; Normalizes \r\n -> \n and trims whitespace into heap-allocated UTF-16 buffer.
define internal ptr @normalize_paste_str(ptr %src) minsize optsize {
entry:
  %len = call i32 @wstr_len(ptr %src)
  %l1 = add i32 %len, 1
  %l64 = sext i32 %l1 to i64
  %bytes = mul i64 %l64, 2
  %out = call ptr @dp_alloc_zero(i64 %bytes)
  %bn = icmp eq ptr %out, null
  br i1 %bn, label %ret_null, label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i_next, %step ]
  %o = phi i32 [ 0, %entry ], [ %o_next, %step ]
  %end = icmp sge i32 %i, %len
  br i1 %end, label %trim, label %read
read:
  %i64 = sext i32 %i to i64
  %sp = getelementptr i16, ptr %src, i64 %i64
  %c = load i16, ptr %sp, align 2
  %is_cr = icmp eq i16 %c, 13
  br i1 %is_cr, label %chk_lf, label %store_c
chk_lf:
  %in1 = add i32 %i, 1
  %has_n = icmp slt i32 %in1, %len
  br i1 %has_n, label %peek_lf, label %store_c
peek_lf:
  %in64 = sext i32 %in1 to i64
  %np = getelementptr i16, ptr %src, i64 %in64
  %nc = load i16, ptr %np, align 2
  %is_lf = icmp eq i16 %nc, 10
  br i1 %is_lf, label %skip_cr, label %store_c
skip_cr:
  %i_cr = add i32 %i, 1
  br label %step
store_c:
  %o64 = sext i32 %o to i64
  %dp = getelementptr i16, ptr %out, i64 %o64
  store i16 %c, ptr %dp, align 2
  %o_inc = add i32 %o, 1
  %i_inc = add i32 %i, 1
  br label %step
step:
  %i_next = phi i32 [ %i_cr, %skip_cr ], [ %i_inc, %store_c ]
  %o_next = phi i32 [ %o, %skip_cr ], [ %o_inc, %store_c ]
  br label %loop
trim:
  %end64 = sext i32 %o to i64
  %ep = getelementptr i16, ptr %out, i64 %end64
  store i16 0, ptr %ep, align 2
  ; Trim leading/trailing whitespace
  br label %trim_lead
trim_lead:
  %tl = phi i32 [ 0, %trim ], [ %tl1, %tl_adv ]
  %tl_end = icmp sge i32 %tl, %o
  br i1 %tl_end, label %set_empty, label %tl_chk
tl_chk:
  %tl64 = sext i32 %tl to i64
  %tlp = getelementptr i16, ptr %out, i64 %tl64
  %tc = load i16, ptr %tlp, align 2
  %ws = icmp ule i16 %tc, 32
  br i1 %ws, label %tl_adv, label %trim_tail_init
tl_adv:
  %tl1 = add i32 %tl, 1
  br label %trim_lead
set_empty:
  store i16 0, ptr %out, align 2
  ret ptr %out
trim_tail_init:
  br label %trim_tail
trim_tail:
  %tt = phi i32 [ %o, %trim_tail_init ], [ %tt_prev, %tt_step ]
  %tt_done = icmp sle i32 %tt, %tl
  br i1 %tt_done, label %finish_trim, label %tt_chk
tt_chk:
  %tt_prev = sub i32 %tt, 1
  %tt64 = sext i32 %tt_prev to i64
  %ttp = getelementptr i16, ptr %out, i64 %tt64
  %ttc = load i16, ptr %ttp, align 2
  %tws = icmp ule i16 %ttc, 32
  br i1 %tws, label %tt_step, label %finish_trim
tt_step:
  br label %trim_tail
finish_trim:
  %new_len = sub i32 %tt, %tl
  %need_mv = icmp sgt i32 %tl, 0
  br i1 %need_mv, label %do_mv, label %nul_fin
do_mv:
  %tl64_mv = sext i32 %tl to i64
  %src_p = getelementptr i16, ptr %out, i64 %tl64_mv
  %nl_mv = sext i32 %new_len to i64
  %mv_b = mul i64 %nl_mv, 2
  %m = call ptr @memmove(ptr %out, ptr %src_p, i64 %mv_b)
  br label %nul_fin
nul_fin:
  %nl64 = sext i32 %new_len to i64
  %fp = getelementptr i16, ptr %out, i64 %nl64
  store i16 0, ptr %fp, align 2
  ret ptr %out
ret_null:
  ret ptr null
}

; Exact parity with clipboard::paste_succeeded
define dso_local i32 @plat_paste_succeeded(ptr %copied_w, ptr %pasted_w) minsize optsize {
entry:
  %nc = call ptr @normalize_paste_str(ptr %copied_w)
  %np = call ptr @normalize_paste_str(ptr %pasted_w)
  %nc_ok = icmp ne ptr %nc, null
  %np_ok = icmp ne ptr %np, null
  %ok_p = and i1 %nc_ok, %np_ok
  br i1 %ok_p, label %check, label %cleanup1
check:
  %clen = call i32 @wstr_len(ptr %nc)
  %plen = call i32 @wstr_len(ptr %np)
  %c_emp = icmp eq i32 %clen, 0
  %p_emp = icmp eq i32 %plen, 0
  %triv = or i1 %c_emp, %p_emp
  br i1 %triv, label %cleanup1, label %search_init
search_init:
  %too_short = icmp slt i32 %clen, %plen
  br i1 %too_short, label %cleanup0, label %outer
outer:
  %lim = sub i32 %clen, %plen
  br label %oloop
oloop:
  %i = phi i32 [ 0, %outer ], [ %i1, %onext ]
  %done = icmp sgt i32 %i, %lim
  br i1 %done, label %cleanup0, label %iloop
iloop:
  %j = phi i32 [ 0, %oloop ], [ %j1, %imatch ]
  %jdone = icmp sge i32 %j, %plen
  br i1 %jdone, label %cleanup1, label %icmp_ch
icmp_ch:
  %hi = add i32 %i, %j
  %h64 = sext i32 %hi to i64
  %j64 = sext i32 %j to i64
  %hp = getelementptr i16, ptr %nc, i64 %h64
  %pp = getelementptr i16, ptr %np, i64 %j64
  %hc = load i16, ptr %hp, align 2
  %pc = load i16, ptr %pp, align 2
  %eq = icmp eq i16 %hc, %pc
  br i1 %eq, label %imatch, label %onext
imatch:
  %j1 = add i32 %j, 1
  br label %iloop
onext:
  %i1 = add i32 %i, 1
  br label %oloop
cleanup1:
  call void @dp_free(ptr %nc)
  call void @dp_free(ptr %np)
  ret i32 1
cleanup0:
  call void @dp_free(ptr %nc)
  call void @dp_free(ptr %np)
  ret i32 0
}

define internal void @capture_selected_into(ptr %ev) minsize optsize {
entry:
  %read_ok = alloca i32, align 4
  %p_ok = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 0
  %p_txt = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 1
  %p_hwnd = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 2
  %p_anc = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 3
  %p_err = getelementptr %struct.CaptureEvent, ptr %ev, i32 0, i32 4
  store i32 0, ptr %p_ok, align 4
  call void @plat_current_anchor(ptr %p_anc)

  %fg = call ptr @GetForegroundWindow()
  %fg_ok = icmp ne ptr %fg, null
  br i1 %fg_ok, label %wait_rel, label %err_no_win
err_no_win:
  %l0 = call i32 @i18n_current()
  %m0 = call i32 @msg_format_w(i32 17, i32 %l0, ptr null, ptr null, i32 0, ptr %p_err, i32 256)
  ret void

wait_rel:
  %seq0 = call i32 @GetClipboardSequenceNumber()
  %t0 = call i64 @GetTickCount64()
  %dl_rel = add i64 %t0, 500
  br label %rel_loop
rel_loop:
  %now = call i64 @GetTickCount64()
  %expired = icmp uge i64 %now, %dl_rel
  br i1 %expired, label %send_c, label %chk_keys
chk_keys:
  %kd1 = call i32 @plat_key_is_down(i32 17)  ; VK_CONTROL
  %kd2 = call i32 @plat_key_is_down(i32 120) ; VK_F9
  %held = or i32 %kd1, %kd2
  %is_held = icmp ne i32 %held, 0
  br i1 %is_held, label %rel_sleep, label %send_c
rel_sleep:
  call void @Sleep(i32 8)
  br label %rel_loop

send_c:
  %ctrl_down = call i32 @plat_key_is_down(i32 17)
  %is_cd = icmp ne i32 %ctrl_down, 0
  br i1 %is_cd, label %send_only_c, label %send_ctrl_c
send_only_c:
  %s1 = call i32 @send_single_key(i16 67) ; 'C'
  br label %after_send
send_ctrl_c:
  %s2 = call i32 @send_ctrl_shortcut(i16 67)
  br label %after_send
after_send:
  %sent = phi i32 [ %s1, %send_only_c ], [ %s2, %send_ctrl_c ]
  %sent_ok = icmp ne i32 %sent, 0
  br i1 %sent_ok, label %wait_cb, label %err_kbd
err_kbd:
  %l1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 24, i32 %l1, ptr null, ptr null, i32 0, ptr %p_err, i32 256)
  ret void

wait_cb:
  %t1 = call i64 @GetTickCount64()
  %dl_cb = add i64 %t1, 900
  br label %cb_loop
cb_loop:
  %changed = phi i32 [ 0, %wait_cb ], [ %changed_n, %cb_sleep ]
  %now2 = call i64 @GetTickCount64()
  %cb_exp = icmp uge i64 %now2, %dl_cb
  br i1 %cb_exp, label %cb_timeout, label %cb_chk
cb_chk:
  %seq = call i32 @GetClipboardSequenceNumber()
  %diff = icmp ne i32 %seq, %seq0
  br i1 %diff, label %cb_read, label %cb_sleep_same
cb_read:
  %txt = call ptr @read_clipboard_text_w(ptr %read_ok)
  %got = icmp ne ptr %txt, null
  br i1 %got, label %got_text, label %cb_sleep_ch
cb_sleep_same:
  br label %cb_sleep
cb_sleep_ch:
  br label %cb_sleep
cb_sleep:
  %changed_n = phi i32 [ %changed, %cb_sleep_same ], [ 1, %cb_sleep_ch ]
  call void @Sleep(i32 12)
  br label %cb_loop
cb_timeout:
  %l2 = call i32 @i18n_current()
  %was_ch = icmp ne i32 %changed, 0
  %mid = select i1 %was_ch, i32 18, i32 19 ; SelectionNotText : SelectionUnavailable
  %m2 = call i32 @msg_format_w(i32 %mid, i32 %l2, ptr null, ptr null, i32 0, ptr %p_err, i32 256)
  ret void

got_text:
  %blank = call i32 @wstr_is_blank(ptr %txt)
  %is_bl = icmp ne i32 %blank, 0
  br i1 %is_bl, label %err_blank, label %ok
err_blank:
  call void @dp_free(ptr %txt)
  %l3 = call i32 @i18n_current()
  %m3 = call i32 @msg_format_w(i32 6, i32 %l3, ptr null, ptr null, i32 0, ptr %p_err, i32 256)
  ret void
ok:
  store i32 1, ptr %p_ok, align 4
  store ptr %txt, ptr %p_txt, align 8
  store ptr %fg, ptr %p_hwnd, align 8
  ret void
}

; Hotkey listener thread (Ctrl+F9, MOD_CONTROL|MOD_NOREPEAT=0x4002, VK_F9=0x78)
define internal i32 @hotkey_thread_proc(ptr %param) minsize optsize {
entry:
  %msg = alloca [48 x i8], align 8
  %tid = call i32 @GetCurrentThreadId()
  store i32 %tid, ptr @g_hk_tid, align 4
  %reg = call i32 @RegisterHotKey(ptr null, i32 17488, i32 16386, i32 120) ; 0x4450
  %ok = icmp ne i32 %reg, 0
  br i1 %ok, label %reg_ok, label %reg_fail
reg_fail:
  %le = call i32 @GetLastError()
  store i32 0, ptr @g_hk_ok, align 4
  store i32 %le, ptr @g_hk_err_code, align 4
  %ev0 = load ptr, ptr @g_hk_ready_ev, align 8
  %s0 = call i32 @SetEvent(ptr %ev0)
  ret i32 0
reg_ok:
  store i32 1, ptr @g_hk_ok, align 4
  %ev1 = load ptr, ptr @g_hk_ready_ev, align 8
  %s1 = call i32 @SetEvent(ptr %ev1)
  br label %loop
loop:
  %gm = call i32 @GetMessageW(ptr %msg, ptr null, i32 0, i32 0)
  %cont = icmp sgt i32 %gm, 0
  br i1 %cont, label %dispatch, label %cleanup
dispatch:
  ; MSG.message @ 8 (i32), MSG.wParam @ 16 (i64)
  %p_m = getelementptr i8, ptr %msg, i64 8
  %p_wp = getelementptr i8, ptr %msg, i64 16
  %mval = load i32, ptr %p_m, align 4
  %wpval = load i64, ptr %p_wp, align 8
  %is_hk = icmp eq i32 %mval, 786 ; WM_HOTKEY = 0x0312
  %is_id = icmp eq i64 %wpval, 17488
  %match = and i1 %is_hk, %is_id
  br i1 %match, label %on_hk, label %loop
on_hk:
  ; sizeof(CaptureEvent) = 568 (alloc 608 for safe alignment)
  %ev = call ptr @dp_alloc_zero(i64 608)
  %has_ev = icmp ne ptr %ev, null
  br i1 %has_ev, label %do_cap, label %loop
do_cap:
  call void @capture_selected_into(ptr %ev)
  %lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 2, i64 0, i64 %lp)
  br label %loop
cleanup:
  %ur = call i32 @UnregisterHotKey(ptr null, i32 17488)
  ret i32 0
}

define dso_local i32 @plat_start_hotkey_listener(ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %code_w = alloca [32 x i16], align 2
  store i32 0, ptr @g_hk_ok, align 4
  store i32 0, ptr @g_hk_err_code, align 4
  %ev = call ptr @CreateEventW(ptr null, i32 1, i32 0, ptr null)
  store ptr %ev, ptr @g_hk_ready_ev, align 8
  %thr = call ptr @CreateThread(ptr null, i64 0, ptr @hotkey_thread_proc, ptr null, i32 0, ptr null)
  %t_ok = icmp ne ptr %thr, null
  br i1 %t_ok, label %wait_ready, label %err_thr
err_thr:
  %le0 = call i32 @GetLastError()
  %c0 = call i32 @CloseHandle(ptr %ev)
  store ptr null, ptr @g_hk_ready_ev, align 8
  call void @fmt_err_num(i32 %le0, ptr %code_w, i32 32)
  %l0 = call i32 @i18n_current()
  %m0 = call i32 @msg_format_w(i32 34, i32 %l0, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
wait_ready:
  %wr = call i32 @WaitForSingleObject(ptr %ev, i32 3000)
  %c1 = call i32 @CloseHandle(ptr %ev)
  store ptr null, ptr @g_hk_ready_ev, align 8
  %w_ok = icmp eq i32 %wr, 0
  br i1 %w_ok, label %chk_ok, label %err_init
err_init:
  call void @fmt_err_num(i32 %wr, ptr %code_w, i32 32)
  %l1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 35, i32 %l1, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
chk_ok:
  %hk_ok = load i32, ptr @g_hk_ok, align 4
  %is_ok = icmp ne i32 %hk_ok, 0
  br i1 %is_ok, label %store_thr, label %err_reg
store_thr:
  store ptr %thr, ptr @g_hk_thread, align 8
  ret i32 1
err_reg:
  %jw = call i32 @WaitForSingleObject(ptr %thr, i32 1000)
  %ct = call i32 @CloseHandle(ptr %thr)
  %ec = load i32, ptr @g_hk_err_code, align 4
  call void @fmt_err_num(i32 %ec, ptr %code_w, i32 32)
  %l2 = call i32 @i18n_current()
  %m2 = call i32 @msg_format_w(i32 33, i32 %l2, ptr %code_w, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
}

define dso_local void @plat_stop_hotkey_listener() minsize optsize {
entry:
  %thr = load ptr, ptr @g_hk_thread, align 8
  %has = icmp ne ptr %thr, null
  br i1 %has, label %stop, label %done
stop:
  %tid = load i32, ptr @g_hk_tid, align 4
  %pm = call i32 @PostThreadMessageW(i32 %tid, i32 18, i64 0, i64 0) ; WM_QUIT = 0x12
  %w = call i32 @WaitForSingleObject(ptr %thr, i32 2000)
  %c = call i32 @CloseHandle(ptr %thr)
  store ptr null, ptr @g_hk_thread, align 8
  br label %done
done:
  ret void
}

define internal i32 @replace_selected_sync(ptr %owner_hwnd, ptr %source_hwnd, ptr %text_w, ptr %err_w, i32 %err_cap) minsize optsize {
entry:
  %read_ok = alloca i32, align 4
  %tlen = call i32 @wstr_len(ptr %text_w)
  %empty = icmp eq i32 %tlen, 0
  br i1 %empty, label %err_empty, label %chk_win
err_empty:
  %l0 = call i32 @i18n_current()
  %m0 = call i32 @msg_format_w(i32 20, i32 %l0, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
chk_win:
  %v = call i32 @IsWindow(ptr %source_hwnd)
  %is_v = icmp ne i32 %v, 0
  br i1 %is_v, label %set_cb, label %err_closed
err_closed:
  %l1 = call i32 @i18n_current()
  %m1 = call i32 @msg_format_w(i32 21, i32 %l1, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
set_cb:
  %cb_ok = call i32 @plat_copy_text(ptr %owner_hwnd, ptr %text_w, ptr %err_w, i32 %err_cap)
  %is_cb = icmp ne i32 %cb_ok, 0
  br i1 %is_cb, label %fg, label %ret0
fg:
  %fg_ok = call i32 @plat_bring_to_foreground(ptr %source_hwnd)
  %is_fg = icmp ne i32 %fg_ok, 0
  br i1 %is_fg, label %paste, label %err_unreach
err_unreach:
  %l2 = call i32 @i18n_current()
  %m2 = call i32 @msg_format_w(i32 22, i32 %l2, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
paste:
  call void @Sleep(i32 90)
  %sv = call i32 @send_ctrl_shortcut(i16 86) ; 'V'
  %sv_ok = icmp ne i32 %sv, 0
  br i1 %sv_ok, label %verify, label %err_kbd
verify:
  call void @Sleep(i32 200)
  %sc = call i32 @send_ctrl_shortcut(i16 67) ; 'C'
  %sc_ok = icmp ne i32 %sc, 0
  br i1 %sc_ok, label %read_back, label %err_kbd
err_kbd:
  %l3 = call i32 @i18n_current()
  %m3 = call i32 @msg_format_w(i32 24, i32 %l3, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
read_back:
  call void @Sleep(i32 200)
  %copied = call ptr @read_clipboard_text_w(ptr %read_ok)
  %has_cp = icmp ne ptr %copied, null
  br i1 %has_cp, label %chk_paste, label %ret1
chk_paste:
  %ps = call i32 @plat_paste_succeeded(ptr %copied, ptr %text_w)
  call void @dp_free(ptr %copied)
  %ps_ok = icmp ne i32 %ps, 0
  br i1 %ps_ok, label %ret1, label %err_ro
err_ro:
  %l4 = call i32 @i18n_current()
  %m4 = call i32 @msg_format_w(i32 23, i32 %l4, ptr null, ptr null, i32 0, ptr %err_w, i32 %err_cap)
  ret i32 0
ret1:
  ret i32 1
ret0:
  ret i32 0
}

; ============================================================================
; DeepL WinHTTP Client + Async Worker Dispatchers
; ============================================================================

define internal ptr @get_winhttp_session() minsize optsize {
entry:
  %s0 = load atomic ptr, ptr @g_winhttp_session acquire, align 8
  %has = icmp ne ptr %s0, null
  br i1 %has, label %ret_s, label %open_auto
open_auto:
  ; WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY = 4
  %s1 = call ptr @WinHttpOpen(ptr @w_ua, i32 4, ptr null, ptr null, i32 0)
  %ok1 = icmp ne ptr %s1, null
  br i1 %ok1, label %setup, label %open_def
open_def:
  ; WINHTTP_ACCESS_TYPE_DEFAULT_PROXY = 0
  %s2 = call ptr @WinHttpOpen(ptr @w_ua, i32 0, ptr null, ptr null, i32 0)
  %ok2 = icmp ne ptr %s2, null
  br i1 %ok2, label %setup, label %ret_null
setup:
  %s = phi ptr [ %s1, %open_auto ], [ %s2, %open_def ]
  %to = call i32 @WinHttpSetTimeouts(ptr %s, i32 8000, i32 8000, i32 30000, i32 30000)
  %cas = cmpxchg ptr @g_winhttp_session, ptr null, ptr %s seq_cst seq_cst
  %prev = extractvalue { ptr, i1 } %cas, 0
  %won = extractvalue { ptr, i1 } %cas, 1
  br i1 %won, label %ret_new, label %lost_race
ret_new:
  ret ptr %s
lost_race:
  %cl = call i32 @WinHttpCloseHandle(ptr %s)
  ret ptr %prev
ret_s:
  ret ptr %s0
ret_null:
  ret ptr null
}

; Performs an HTTPS request to DeepL, storing response body into `out_body` (ByteBuf) and HTTP status into `*out_status`.
; Returns 1 on HTTP response received, 0 on network/transport error (Win32 error code stored into `*out_win_err`).
define internal i32 @winhttp_request(i32 %use_free, i32 %is_post, ptr %path_w, ptr %api_key_u8, ptr %req_body, i32 %req_len, i32 %recv_timeout_ms, ptr %out_body, ptr %out_status, ptr %out_win_err) minsize optsize {
entry:
  %hdr_w = alloca [384 x i16], align 2
  %key_w = alloca [256 x i16], align 2
  %st = alloca i32, align 4
  %st_sz = alloca i32, align 4
  %avail = alloca i32, align 4
  %read_n = alloca i32, align 4
  %chunk = alloca [4096 x i8], align 1
  store i32 0, ptr %out_status, align 4
  store i32 0, ptr %out_win_err, align 4

  %sess = call ptr @get_winhttp_session()
  %s_ok = icmp ne ptr %sess, null
  br i1 %s_ok, label %connect, label %fail_le

connect:
  %is_free = icmp ne i32 %use_free, 0
  %host = select i1 %is_free, ptr @w_host_free, ptr @w_host_pro
  %conn = call ptr @WinHttpConnect(ptr %sess, ptr %host, i16 443, i32 0)
  %c_ok = icmp ne ptr %conn, null
  br i1 %c_ok, label %open_req, label %fail_le

open_req:
  %is_p = icmp ne i32 %is_post, 0
  %verb = select i1 %is_p, ptr @w_verb_post, ptr @w_verb_get
  ; WINHTTP_FLAG_SECURE = 0x00800000 (8388608)
  %req = call ptr @WinHttpOpenRequest(ptr %conn, ptr %verb, ptr %path_w, ptr null, ptr null, ptr null, i32 8388608)
  %r_ok = icmp ne ptr %req, null
  br i1 %r_ok, label %set_to, label %fail_conn

set_to:
  %to_r = call i32 @WinHttpSetTimeouts(ptr %req, i32 8000, i32 8000, i32 15000, i32 %recv_timeout_ms)
  ; Build headers: "Authorization: DeepL-Auth-Key <key>" [+ "\r\nContent-Type: application/json"]
  %klen = call i32 @str_len(ptr %api_key_u8)
  %kw = call i32 @utf8_to_utf16_buf(ptr %api_key_u8, i32 %klen, ptr %key_w, i32 256)
  %h1 = call i32 @wstr_copy(ptr %hdr_w, i32 384, ptr @w_hdr_auth_pfx)
  %h2 = call i32 @wstr_append(ptr %hdr_w, i32 384, ptr %key_w)
  %need_ct = icmp ne i32 %is_post, 0
  br i1 %need_ct, label %add_ct, label %add_hdr
add_ct:
  %h3 = call i32 @wstr_append(ptr %hdr_w, i32 384, ptr @w_hdr_ct_json)
  br label %add_hdr
add_hdr:
  ; WINHTTP_ADDREQ_FLAG_ADD | WINHTTP_ADDREQ_FLAG_REPLACE = 0xA0000000 (-1610612736)
  %ah = call i32 @WinHttpAddRequestHeaders(ptr %req, ptr %hdr_w, i32 -1, i32 -1610612736)
  %ah_ok = icmp ne i32 %ah, 0
  br i1 %ah_ok, label %send_req, label %fail_req

send_req:
  %sr = call i32 @WinHttpSendRequest(ptr %req, ptr null, i32 0, ptr %req_body, i32 %req_len, i32 %req_len, i64 0)
  %sr_ok = icmp ne i32 %sr, 0
  br i1 %sr_ok, label %recv_resp, label %fail_req

recv_resp:
  %rr = call i32 @WinHttpReceiveResponse(ptr %req, ptr null)
  %rr_ok = icmp ne i32 %rr, 0
  br i1 %rr_ok, label %query_st, label %fail_req

query_st:
  store i32 0, ptr %st, align 4
  store i32 4, ptr %st_sz, align 4
  ; WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER = 0x20000013 (536870931)
  %qh = call i32 @WinHttpQueryHeaders(ptr %req, i32 536870931, ptr null, ptr %st, ptr %st_sz, ptr null)
  %qh_ok = icmp ne i32 %qh, 0
  br i1 %qh_ok, label %read_loop, label %fail_req

read_loop:
  store i32 0, ptr %avail, align 4
  %qa = call i32 @WinHttpQueryDataAvailable(ptr %req, ptr %avail)
  %qa_ok = icmp ne i32 %qa, 0
  br i1 %qa_ok, label %chk_avail, label %fail_req
chk_avail:
  %av = load i32, ptr %avail, align 4
  %has_av = icmp ugt i32 %av, 0
  br i1 %has_av, label %do_read, label %done_ok
do_read:
  %av_gt = icmp ugt i32 %av, 4096
  %to_read = select i1 %av_gt, i32 4096, i32 %av
  store i32 0, ptr %read_n, align 4
  %rd = call i32 @WinHttpReadData(ptr %req, ptr %chunk, i32 %to_read, ptr %read_n)
  %rd_ok = icmp ne i32 %rd, 0
  br i1 %rd_ok, label %push_chunk, label %fail_req
push_chunk:
  %rn = load i32, ptr %read_n, align 4
  %has_rn = icmp ugt i32 %rn, 0
  br i1 %has_rn, label %append_b, label %done_ok
append_b:
  %pb = call i32 @buf_push_bytes(ptr %out_body, ptr %chunk, i32 %rn)
  %pb_ok = icmp ne i32 %pb, 0
  br i1 %pb_ok, label %read_loop, label %fail_req

done_ok:
  %stv = load i32, ptr %st, align 4
  store i32 %stv, ptr %out_status, align 4
  %cr1 = call i32 @WinHttpCloseHandle(ptr %req)
  %cc1 = call i32 @WinHttpCloseHandle(ptr %conn)
  ret i32 1

fail_req:
  %le_r = call i32 @GetLastError()
  store i32 %le_r, ptr %out_win_err, align 4
  %cr0 = call i32 @WinHttpCloseHandle(ptr %req)
  %cc0 = call i32 @WinHttpCloseHandle(ptr %conn)
  ret i32 0
fail_conn:
  %le_c = call i32 @GetLastError()
  store i32 %le_c, ptr %out_win_err, align 4
  %cc2 = call i32 @WinHttpCloseHandle(ptr %conn)
  ret i32 0
fail_le:
  %le_s = call i32 @GetLastError()
  store i32 %le_s, ptr %out_win_err, align 4
  ret i32 0
}

; Worker thread: Translate
define internal i32 @translate_worker_proc(ptr %job) minsize optsize {
entry:
  %u8_len = alloca i32, align 4
  %req_buf = alloca %struct.ByteBuf, align 8
  %resp_buf = alloca %struct.ByteBuf, align 8
  %txt_buf = alloca %struct.ByteBuf, align 8
  %status = alloca i32, align 4
  %win_err = alloca i32, align 4
  %srv_msg_u8 = alloca [512 x i8], align 1

  call void @buf_init(ptr %req_buf)
  call void @buf_init(ptr %resp_buf)
  call void @buf_init(ptr %txt_buf)

  %p_ser = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 1
  %p_sw = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 2
  %p_tgt = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 3
  %p_key = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 4
  %p_src = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 5
  %serial = load i64, ptr %p_ser, align 8
  %use_free = load i32, ptr %p_free, align 4
  %allow_sw = load i32, ptr %p_sw, align 4
  %src_w = load ptr, ptr %p_src, align 8

  ; sizeof(TranslateEvent) ~ 568 -> alloc 608
  %ev = call ptr @dp_alloc_zero(i64 608)
  %ev_ok = icmp ne ptr %ev, null
  br i1 %ev_ok, label %init_ev, label %cleanup_no_ev
init_ev:
  %e_ok = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 0
  %e_kind = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 1
  %e_stat = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 2
  %e_sw = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 3
  %e_tgt = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 4
  %e_txt = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 5
  %e_det = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 6
  %e_detw = getelementptr %struct.TranslateEvent, ptr %ev, i32 0, i32 7
  store i32 %allow_sw, ptr %e_sw, align 4
  %tc = call i32 @str_copy(ptr %e_tgt, i32 16, ptr %p_tgt)

  ; Validate non-blank
  %bl = call i32 @wstr_is_blank(ptr %src_w)
  %is_bl = icmp ne i32 %bl, 0
  br i1 %is_bl, label %err_empty, label %conv_u8
err_empty:
  store i32 1, ptr %e_kind, align 4 ; EmptyText
  br label %post_ev

conv_u8:
  %u8 = call ptr @utf16_to_utf8_alloc(ptr %src_w, ptr %u8_len)
  %len = load i32, ptr %u8_len, align 4
  %too_big = icmp sgt i32 %len, 122880 ; 120 * 1024
  br i1 %too_big, label %err_big, label %chk_key
err_big:
  call void @dp_free(ptr %u8)
  store i32 2, ptr %e_kind, align 4 ; TextTooLarge
  br label %post_ev

chk_key:
  %kvalid = call i32 @settings_is_valid_api_key(ptr %p_key)
  %k_ok = icmp ne i32 %kvalid, 0
  br i1 %k_ok, label %build_json, label %err_key
err_key:
  call void @dp_free(ptr %u8)
  store i32 3, ptr %e_kind, align 4 ; InvalidApiKey
  br label %post_ev

build_json:
  %bj = call i32 @json_build_translate_request(ptr %req_buf, ptr %u8, i32 %len, ptr %p_tgt)
  call void @dp_free(ptr %u8)
  %bj_ok = icmp ne i32 %bj, 0
  br i1 %bj_ok, label %do_http, label %err_inv_resp

do_http:
  %rb_data_p = getelementptr %struct.ByteBuf, ptr %req_buf, i32 0, i32 0
  %rb_len_p = getelementptr %struct.ByteBuf, ptr %req_buf, i32 0, i32 1
  %rb_data = load ptr, ptr %rb_data_p, align 8
  %rb_len = load i32, ptr %rb_len_p, align 4
  %hr = call i32 @winhttp_request(i32 %use_free, i32 1, ptr @w_path_translate, ptr %p_key, ptr %rb_data, i32 %rb_len, i32 30000, ptr %resp_buf, ptr %status, ptr %win_err)
  %hr_ok = icmp ne i32 %hr, 0
  br i1 %hr_ok, label %chk_status, label %err_net
err_net:
  %we = load i32, ptr %win_err, align 4
  store i32 4, ptr %e_kind, align 4 ; Request
  call void @fmt_err_num(i32 %we, ptr %e_detw, i32 256)
  br label %post_ev

chk_status:
  %st = load i32, ptr %status, align 4
  %s_ge = icmp sge i32 %st, 200
  %s_lt = icmp slt i32 %st, 300
  %s_ok = and i1 %s_ge, %s_lt
  %resp_dp = getelementptr %struct.ByteBuf, ptr %resp_buf, i32 0, i32 0
  %resp_lp = getelementptr %struct.ByteBuf, ptr %resp_buf, i32 0, i32 1
  %resp_d = load ptr, ptr %resp_dp, align 8
  %resp_l = load i32, ptr %resp_lp, align 4
  br i1 %s_ok, label %parse_ok, label %chk_413

chk_413:
  %is_413 = icmp eq i32 %st, 413
  br i1 %is_413, label %err_413, label %err_api
err_413:
  store i32 2, ptr %e_kind, align 4 ; TextTooLarge
  br label %post_ev
err_api:
  store i32 5, ptr %e_kind, align 4 ; Api
  store i32 %st, ptr %e_stat, align 4
  %ml = call i32 @json_parse_error_message(ptr %resp_d, i32 %resp_l, ptr %srv_msg_u8, i32 512)
  %mw = call i32 @utf8_to_utf16_buf(ptr %srv_msg_u8, i32 %ml, ptr %e_detw, i32 256)
  br label %post_ev

parse_ok:
  %pok = call i32 @json_parse_translate_response(ptr %resp_d, i32 %resp_l, ptr %txt_buf, ptr %e_det, i32 16)
  %p_good = icmp ne i32 %pok, 0
  br i1 %p_good, label %conv_res, label %err_inv_resp
conv_res:
  %tdp = getelementptr %struct.ByteBuf, ptr %txt_buf, i32 0, i32 0
  %tlp = getelementptr %struct.ByteBuf, ptr %txt_buf, i32 0, i32 1
  %td = load ptr, ptr %tdp, align 8
  %tl = load i32, ptr %tlp, align 4
  %tw = call ptr @utf8_to_utf16_alloc(ptr %td, i32 %tl)
  store i32 1, ptr %e_ok, align 4
  store ptr %tw, ptr %e_txt, align 8
  br label %post_ev

err_inv_resp:
  store i32 6, ptr %e_kind, align 4 ; InvalidResponse
  br label %post_ev

post_ev:
  %ev_lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 3, i64 %serial, i64 %ev_lp)
  br label %cleanup_no_ev
cleanup_no_ev:
  call void @buf_free(ptr %req_buf)
  call void @buf_free(ptr %resp_buf)
  call void @buf_free(ptr %txt_buf)
  call void @dp_free(ptr %src_w)
  call void @dp_free(ptr %job)
  ret i32 0
}

define dso_local void @worker_start_translate(i64 %serial, ptr %source_w, ptr %target_code, ptr %api_key, i32 %use_free, i32 %allow_switch) minsize optsize {
entry:
  %job = call ptr @dp_alloc_zero(i64 320)
  %ok = icmp ne ptr %job, null
  br i1 %ok, label %fill, label %done
fill:
  %slen = call i32 @wstr_len(ptr %source_w)
  %s1 = add i32 %slen, 1
  %s1_64 = sext i32 %s1 to i64
  %sbytes = mul i64 %s1_64, 2
  br label %alloc_src
alloc_src:
  %sc = call ptr @dp_alloc_zero(i64 %sbytes)
  %sc_ok = icmp ne ptr %sc, null
  br i1 %sc_ok, label %spawn, label %fail_job
spawn:
  %mc = call ptr @memcpy(ptr %sc, ptr %source_w, i64 %sbytes)
  %p_ser = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 1
  %p_sw = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 2
  %p_tgt = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 3
  %p_key = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 4
  %p_src = getelementptr %struct.TranslateJob, ptr %job, i32 0, i32 5
  store i64 %serial, ptr %p_ser, align 8
  store i32 %use_free, ptr %p_free, align 4
  store i32 %allow_switch, ptr %p_sw, align 4
  %r1 = call i32 @str_copy(ptr %p_tgt, i32 16, ptr %target_code)
  %r2 = call i32 @str_copy(ptr %p_key, i32 256, ptr %api_key)
  store ptr %sc, ptr %p_src, align 8
  %h = call ptr @CreateThread(ptr null, i64 0, ptr @translate_worker_proc, ptr %job, i32 0, ptr null)
  %h_ok = icmp ne ptr %h, null
  br i1 %h_ok, label %close_h, label %fail_both
close_h:
  %c = call i32 @CloseHandle(ptr %h)
  ret void
fail_both:
  call void @dp_free(ptr %sc)
  br label %fail_job
fail_job:
  call void @dp_free(ptr %job)
  br label %done
done:
  ret void
}

; Worker thread: Fetch Target Languages
define internal i32 @languages_worker_proc(ptr %job) minsize optsize {
entry:
  %resp_buf = alloca %struct.ByteBuf, align 8
  %status = alloca i32, align 4
  %win_err = alloca i32, align 4
  call void @buf_init(ptr %resp_buf)

  %p_ser = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 1
  %p_key = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 2
  %serial = load i64, ptr %p_ser, align 8
  %use_free = load i32, ptr %p_free, align 4

  %kvalid = call i32 @settings_is_valid_api_key(ptr %p_key)
  %k_ok = icmp ne i32 %kvalid, 0
  br i1 %k_ok, label %do_http, label %cleanup
do_http:
  %hr = call i32 @winhttp_request(i32 %use_free, i32 0, ptr @w_path_langs, ptr %p_key, ptr null, i32 0, i32 20000, ptr %resp_buf, ptr %status, ptr %win_err)
  %st = load i32, ptr %status, align 4
  %hr_ok = icmp ne i32 %hr, 0
  %st_ge = icmp sge i32 %st, 200
  %st_lt = icmp slt i32 %st, 300
  %st_2xx = and i1 %st_ge, %st_lt
  %h_ok = and i1 %hr_ok, %st_2xx
  br i1 %h_ok, label %parse, label %cleanup
parse:
  ; sizeof(LanguagesEvent) = 4+4+256+4+53248 = 53516 -> alloc 53600
  %ev = call ptr @dp_alloc_zero(i64 53600)
  %ev_ok = icmp ne ptr %ev, null
  br i1 %ev_ok, label %do_parse, label %cleanup
do_parse:
  %resp_dp = getelementptr %struct.ByteBuf, ptr %resp_buf, i32 0, i32 0
  %resp_lp = getelementptr %struct.ByteBuf, ptr %resp_buf, i32 0, i32 1
  %resp_d = load ptr, ptr %resp_dp, align 8
  %resp_l = load i32, ptr %resp_lp, align 4
  %e_langs = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 4
  %cnt = call i32 @json_parse_languages_response(ptr %resp_d, i32 %resp_l, ptr %e_langs, i32 256)
  %has = icmp sgt i32 %cnt, 0
  br i1 %has, label %send_ev, label %drop_ev
send_ev:
  %e_ok = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 0
  %e_free = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 1
  %e_key = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 2
  %e_cnt = getelementptr %struct.LanguagesEvent, ptr %ev, i32 0, i32 3
  store i32 1, ptr %e_ok, align 4
  store i32 %use_free, ptr %e_free, align 4
  %rk = call i32 @str_copy(ptr %e_key, i32 256, ptr %p_key)
  store i32 %cnt, ptr %e_cnt, align 4
  %lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 4, i64 %serial, i64 %lp)
  br label %cleanup
drop_ev:
  call void @dp_free(ptr %ev)
  br label %cleanup
cleanup:
  call void @buf_free(ptr %resp_buf)
  call void @dp_free(ptr %job)
  ret i32 0
}

define dso_local void @worker_start_languages(i64 %serial, ptr %api_key, i32 %use_free) minsize optsize {
entry:
  %job = call ptr @dp_alloc_zero(i64 288)
  %ok = icmp ne ptr %job, null
  br i1 %ok, label %fill, label %done
fill:
  %p_ser = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 1
  %p_key = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 2
  store i64 %serial, ptr %p_ser, align 8
  store i32 %use_free, ptr %p_free, align 4
  %rk = call i32 @str_copy(ptr %p_key, i32 256, ptr %api_key)
  %h = call ptr @CreateThread(ptr null, i64 0, ptr @languages_worker_proc, ptr %job, i32 0, ptr null)
  %h_ok = icmp ne ptr %h, null
  br i1 %h_ok, label %close_h, label %fail
close_h:
  %c = call i32 @CloseHandle(ptr %h)
  ret void
fail:
  call void @dp_free(ptr %job)
  br label %done
done:
  ret void
}

; Worker thread: Replace Selection
define internal i32 @replace_worker_proc(ptr %job) minsize optsize {
entry:
  %err_w = alloca [256 x i16], align 2
  %p_ser = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 0
  %p_own = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 1
  %p_src = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 2
  %p_anc = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 3
  %p_txt = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 4
  %serial = load i64, ptr %p_ser, align 8
  %own = load ptr, ptr %p_own, align 8
  %src = load ptr, ptr %p_src, align 8
  %txt = load ptr, ptr %p_txt, align 8
  %ok = call i32 @replace_selected_sync(ptr %own, ptr %src, ptr %txt, ptr %err_w, i32 256)
  %failed = icmp eq i32 %ok, 0
  br i1 %failed, label %post_err, label %cleanup
post_err:
  ; sizeof(ReplaceEvent) = 28 + 512 = 540 -> alloc 576
  %ev = call ptr @dp_alloc_zero(i64 576)
  %ev_ok = icmp ne ptr %ev, null
  br i1 %ev_ok, label %send_err, label %cleanup
send_err:
  %e_anc = getelementptr %struct.ReplaceEvent, ptr %ev, i32 0, i32 0
  %e_err = getelementptr %struct.ReplaceEvent, ptr %ev, i32 0, i32 1
  %ma = call ptr @memcpy(ptr %e_anc, ptr %p_anc, i64 28)
  %me = call i32 @wstr_copy(ptr %e_err, i32 256, ptr %err_w)
  %lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 5, i64 %serial, i64 %lp)
  br label %cleanup
cleanup:
  call void @dp_free(ptr %txt)
  call void @dp_free(ptr %job)
  ret i32 0
}

define dso_local void @worker_start_replace(i64 %serial, ptr %owner_hwnd, ptr %source_hwnd, ptr %anchor, ptr %text_w) minsize optsize {
entry:
  %job = call ptr @dp_alloc_zero(i64 96)
  %ok = icmp ne ptr %job, null
  br i1 %ok, label %alloc_txt, label %done
alloc_txt:
  %tlen = call i32 @wstr_len(ptr %text_w)
  %t1 = add i32 %tlen, 1
  %t64 = sext i32 %t1 to i64
  %tbytes = mul i64 %t64, 2
  %tc = call ptr @dp_alloc_zero(i64 %tbytes)
  %tc_ok = icmp ne ptr %tc, null
  br i1 %tc_ok, label %spawn, label %fail_job
spawn:
  %mt = call ptr @memcpy(ptr %tc, ptr %text_w, i64 %tbytes)
  %p_ser = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 0
  %p_own = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 1
  %p_src = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 2
  %p_anc = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 3
  %p_txt = getelementptr %struct.ReplaceJob, ptr %job, i32 0, i32 4
  store i64 %serial, ptr %p_ser, align 8
  store ptr %owner_hwnd, ptr %p_own, align 8
  store ptr %source_hwnd, ptr %p_src, align 8
  %ma = call ptr @memcpy(ptr %p_anc, ptr %anchor, i64 28)
  store ptr %tc, ptr %p_txt, align 8
  %h = call ptr @CreateThread(ptr null, i64 0, ptr @replace_worker_proc, ptr %job, i32 0, ptr null)
  %h_ok = icmp ne ptr %h, null
  br i1 %h_ok, label %close_h, label %fail_both
close_h:
  %c = call i32 @CloseHandle(ptr %h)
  ret void
fail_both:
  call void @dp_free(ptr %tc)
  br label %fail_job
fail_job:
  call void @dp_free(ptr %job)
  br label %done
done:
  ret void
}
