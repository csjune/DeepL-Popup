; settings.ll -- Settings window (DeepLPopupSettings).
; 430x482 DIP floating card with DWM rounded corners, themed password EDIT,
; Free/Pro segmented control, startup ToggleSwitch, Interface language SelectBox,
; validation/error banner, version label, and full keyboard/mouse navigation.

%struct.Rect = type { i32, i32, i32, i32 }
%struct.RectF = type { float, float, float, float }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; Control rects (physical px):
; 0: close, 1: key_box, 2: seg_free, 3: seg_pro, 4: toggle, 5: select_box,
; 6: btn_cancel, 7: btn_save, 8: dropdown_box
%struct.SettingsRects = type { [9 x %struct.RectF] }

; External version string from i18n_data.ll
@s_dp_app_ver = external constant [19 x i16]

; Callbacks into tray_main.ll (stubbed in test_runner.ll)
declare void @app_on_settings_save(ptr, i32, i32, i32)
declare void @app_on_settings_cancel()

; Runtime / i18n / placement / platform / render imports
declare ptr @memset(ptr, i32, i64)
declare float @lml_fmax(float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_floor_f32_to_i32_saturating(float)
declare i32 @lml_ceil_f32_to_i32_saturating(float)
declare i32 @lml_round_f32_to_i32_saturating(float)
declare i32 @lml_str_len(ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare void @lml_str_trim_inplace(ptr)
declare i32 @i18n_current()
declare ptr @ui_str_w(i32, i32)
declare void @place_center(ptr, float, float, ptr, ptr, ptr, ptr)
declare i32 @plat_bring_to_foreground(ptr)
declare i32 @plat_key_is_down(i32)
declare void @secure_zero_mem(ptr, i64)

declare i32 @lml_color_to_colorref(i32)
declare i32 @theme_rgb(ptr, i32)
declare ptr @theme_get(i32)
declare ptr @theme_brush_surface(i32)
declare void @lml_canvas_set_clip(ptr, i32, i32, i32, i32)
declare void @lml_canvas_reset_clip(ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare ptr @render_get_font(i32, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @render_end_frame(ptr, i32, i32)
declare void @render_measure_text(ptr, i32, i32, ptr, i32, ptr, ptr)
declare void @render_draw_text(ptr, i32, i32, ptr, i32, i32, i32, i32, i32, i32)
declare void @render_draw_glyph(ptr, i32, i32, i16, i32, i32, i32, i32, i32)
declare void @render_draw_focus_ring(ptr, ptr, float, float, float, float, float)
declare void @render_draw_action_button(ptr, ptr, ptr, float, i32, float, float, float, float, ptr, i16, i32, i32, i32, i32, i32)
declare void @render_draw_icon_button(ptr, ptr, ptr, float, i32, float, float, float, float, i16, i32, i32, i32)
declare void @render_draw_toggle_switch(ptr, ptr, ptr, float, i32, float, float, float, float, ptr, i32, i32, i32, i32)

; Win32 imports
declare dllimport i16 @RegisterClassW(ptr)
declare dllimport ptr @CreateWindowExW(i32, ptr, ptr, i32, i32, i32, i32, i32, ptr, ptr, ptr, ptr)
declare dllimport i32 @ShowWindow(ptr, i32)
declare dllimport i32 @SetWindowPos(ptr, ptr, i32, i32, i32, i32, i32)
declare dllimport i32 @MoveWindow(ptr, i32, i32, i32, i32, i32)
declare dllimport i32 @GetClientRect(ptr, ptr)
declare dllimport i32 @InvalidateRect(ptr, ptr, i32)
declare dllimport i32 @UpdateWindow(ptr)
declare dllimport ptr @BeginPaint(ptr, ptr)
declare dllimport i32 @EndPaint(ptr, ptr)
declare dllimport i64 @DefWindowProcW(ptr, i32, i64, i64)
declare dllimport i64 @CallWindowProcW(ptr, ptr, i32, i64, i64)
declare dllimport i64 @SetWindowLongPtrW(ptr, i32, i64)
declare dllimport i64 @SendMessageW(ptr, i32, i64, i64)
declare dllimport i32 @SetWindowTextW(ptr, ptr)
declare dllimport i32 @GetWindowTextW(ptr, ptr, i32)
declare dllimport i32 @GetWindowTextLengthW(ptr)
declare dllimport ptr @SetFocus(ptr)
declare dllimport ptr @GetFocus()
declare dllimport ptr @SetCapture(ptr)
declare dllimport i32 @ReleaseCapture()
declare dllimport i32 @TrackMouseEvent(ptr)
declare dllimport ptr @LoadCursorW(ptr, ptr)
declare dllimport ptr @SetCursor(ptr)
declare dllimport ptr @LoadIconW(ptr, ptr)
declare dllimport i32 @GetDpiForWindow(ptr)
declare dllimport i32 @SetBkColor(ptr, i32)
declare dllimport i32 @SetBkMode(ptr, i32)
declare dllimport i32 @SetTextColor(ptr, i32)
declare dllimport ptr @SelectObject(ptr, ptr)
declare dllimport i32 @DrawTextW(ptr, ptr, i32, ptr, i32)
declare dllimport ptr @GetDC(ptr)
declare dllimport i32 @ReleaseDC(ptr, ptr)
declare i32 @lml_dwm_apply_window(ptr, i32, i32, i32)

; ============================================================================
; Constants & Module State
; ============================================================================

@w_set_class = private unnamed_addr constant [19 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 83, i16 101, i16 116, i16 116, i16 105, i16 110, i16 103, i16 115, i16 0], align 2 ; "DeepLPopupSettings"
@w_edit_cls = private unnamed_addr constant [5 x i16] [i16 69, i16 68, i16 73, i16 84, i16 0], align 2
@w_empty = private unnamed_addr constant [1 x i16] [i16 0], align 2
@w_free = private unnamed_addr constant [5 x i16] [i16 70, i16 114, i16 101, i16 101, i16 0], align 2 ; "Free"
@w_pro = private unnamed_addr constant [4 x i16] [i16 80, i16 114, i16 111, i16 0], align 2 ; "Pro"
@w_english = private unnamed_addr constant [8 x i16] [i16 69, i16 110, i16 103, i16 108, i16 105, i16 115, i16 104, i16 0], align 2 ; "English"
@w_korean = private unnamed_addr constant [4 x i16] [i16 54620, i16 44397, i16 50612, i16 0], align 2 ; "한국어"

@g_set_hwnd = internal global ptr null, align 8
@g_key_edit = internal global ptr null, align 8
@g_orig_key_proc = internal global ptr null, align 8
@g_set_dark = internal global i32 0, align 4
@g_set_dpi = internal global i32 96, align 4
@g_set_visible = internal global i32 0, align 4
@g_set_in_show = internal global i32 0, align 4

; Form model
@g_free_api = internal global i32 1, align 4
@g_launch_startup = internal global i32 0, align 4
@g_iface_idx = internal global i32 0, align 4 ; 0=System, 1=English, 2=Korean
@g_set_msg_w = internal global [512 x i16] zeroinitializer, align 2

; Interaction state
@g_srects = internal global %struct.SettingsRects zeroinitializer, align 4
@g_slayout_w = internal global i32 0, align 4
@g_slayout_h = internal global i32 0, align 4
@g_slayout_dpi = internal global i32 0, align 4
@g_slayout_lang = internal global i32 -1, align 4
@g_shover = internal global i32 0, align 4 ; 1=close, 2=free, 3=pro, 4=toggle, 5=select, 6=cancel, 7=save, 10..12=dropdown opt 0..2
@g_spress = internal global i32 0, align 4
@g_sfocus = internal global i32 0, align 4 ; 0=key_edit, 2=free, 3=pro, 4=toggle, 5=select, 6=cancel, 7=save, 1=close
@g_dd_open = internal global i32 0, align 4
@g_stracking = internal global i32 0, align 4

; ============================================================================
; Helpers
; ============================================================================

define internal void @set_apply_dwm(ptr %hwnd, i32 %dark) noinline nounwind {
entry:
  %d = icmp ne i32 %dark, 0
  %brgb = select i1 %d, i32 4079166, i32 15066597
  %r = call i32 @lml_dwm_apply_window(ptr %hwnd, i32 %dark, i32 2, i32 %brgb)
  ret void
}

define internal float @set_scale(i32 %dpi) nounwind {
  %d = call i32 @lml_iclamp(i32 %dpi, i32 96, i32 384)
  %df = sitofp i32 %d to float
  %s = fdiv float %df, 9.600000e+01
  ret float %s
}

define internal void @s_rectf(ptr %rf, float %l, float %t, float %r, float %b) nounwind {
  %p0 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 0
  %p1 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 1
  %p2 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 2
  %p3 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 3
  store float %l, ptr %p0, align 4
  store float %t, ptr %p1, align 4
  store float %r, ptr %p2, align 4
  store float %b, ptr %p3, align 4
  ret void
}

define internal i32 @s_pt_in(ptr %rf, float %x, float %y) nounwind {
  %p0 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 0
  %p1 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 1
  %p2 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 2
  %p3 = getelementptr %struct.RectF, ptr %rf, i64 0, i32 3
  %l = load float, ptr %p0, align 4
  %t = load float, ptr %p1, align 4
  %r = load float, ptr %p2, align 4
  %b = load float, ptr %p3, align 4
  %c1 = fcmp oge float %x, %l
  %c2 = fcmp olt float %x, %r
  %c3 = fcmp oge float %y, %t
  %c4 = fcmp olt float %y, %b
  %a1 = and i1 %c1, %c2
  %a2 = and i1 %c3, %c4
  %ok = and i1 %a1, %a2
  %res = zext i1 %ok to i32
  ret i32 %res
}

define internal ptr @iface_option_w(i32 %idx, i32 %lang) nounwind {
entry:
  switch i32 %idx, label %opt0 [
    i32 1, label %opt1
    i32 2, label %opt2
  ]
opt0:
  %sys = call ptr @ui_str_w(i32 27, i32 %lang) ; "System" / "시스템 설정"
  ret ptr %sys
opt1:
  ret ptr @w_english
opt2:
  ret ptr @w_korean
}

define internal void @invalidate_settings() nounwind {
entry:
  %h = load ptr, ptr @g_set_hwnd, align 8
  %ok = icmp ne ptr %h, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  %r = call i32 @InvalidateRect(ptr %h, ptr null, i32 0)
  br label %done
done:
  ret void
}

define internal void @trigger_save() nounwind {
entry:
  %kw = alloca [256 x i16], align 2
  %ku8 = alloca [256 x i8], align 1
  %was_dd = load i32, ptr @g_dd_open, align 4
  call void @settings_close_dropdown()
  %had_dd = icmp ne i32 %was_dd, 0
  br i1 %had_dd, label %inv_dd, label %read_key
inv_dd:
  call void @invalidate_settings()
  br label %read_key
read_key:
  %ke = load ptr, ptr @g_key_edit, align 8
  %gl = call i32 @GetWindowTextW(ptr %ke, ptr %kw, i32 256)
  %u8l = call i32 @lml_utf16_to_utf8_buf(ptr %kw, i32 %gl, ptr %ku8, i32 256)
  call void @lml_str_trim_inplace(ptr %ku8)
  %fr = load i32, ptr @g_free_api, align 4
  %st = load i32, ptr @g_launch_startup, align 4
  %il = load i32, ptr @g_iface_idx, align 4
  call void @app_on_settings_save(ptr %ku8, i32 %fr, i32 %st, i32 %il)
  call void @secure_zero_mem(ptr %kw, i64 512)
  call void @secure_zero_mem(ptr %ku8, i64 256)
  ret void
}

; ============================================================================
; Layout Computation
; ============================================================================

define internal void @settings_compute_layout(i32 %w, i32 %h, i32 %dpi) nounwind {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %s = call float @set_scale(i32 %dpi)
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %lang = call i32 @i18n_current()
  %dc = call ptr @GetDC(ptr null)

  %pad_x = fmul float 2.400000e+01, %s
  %cont_r = fsub float %wf, %pad_x

  ; 0: Close button (32x32, top 16, right-aligned)
  %c_sz = fmul float 3.200000e+01, %s
  %c_t = fmul float 1.600000e+01, %s
  %c_b = fadd float %c_t, %c_sz
  %c_l = fsub float %cont_r, %c_sz
  %r0 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0
  call void @s_rectf(ptr %r0, float %c_l, float %c_t, float %cont_r, float %c_b)

  ; 1: Key TextField (y = 88..120)
  %k_t = fmul float 8.800000e+01, %s
  %k_b = fmul float 1.200000e+02, %s
  %r1 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1
  call void @s_rectf(ptr %r1, float %pad_x, float %k_t, float %cont_r, float %k_b)

  ; 2 & 3: Free / Pro segmented buttons (y = 160..192, width 68 each)
  %sg_t = fmul float 1.600000e+02, %s
  %sg_b = fmul float 1.920000e+02, %s
  %sg_w = fmul float 6.800000e+01, %s
  %fr_r = fadd float %pad_x, %sg_w
  %pr_r = fadd float %fr_r, %sg_w
  %r2 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2
  %r3 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3
  call void @s_rectf(ptr %r2, float %pad_x, float %sg_t, float %fr_r, float %sg_b)
  call void @s_rectf(ptr %r3, float %fr_r, float %sg_t, float %pr_r, float %sg_b)

  ; 4: ToggleSwitch (y = 276..308, full content width)
  %tg_t = fmul float 2.760000e+02, %s
  %tg_b = fmul float 3.080000e+02, %s
  %r4 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4
  call void @s_rectf(ptr %r4, float %pad_x, float %tg_t, float %cont_r, float %tg_b)

  ; 5: SelectBox (y = 346..382, width 180)
  %sb_t = fmul float 3.460000e+02, %s
  %sb_b = fmul float 3.820000e+02, %s
  %sb_w = fmul float 1.800000e+02, %s
  %sb_r = fadd float %pad_x, %sb_w
  %r5 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5
  call void @s_rectf(ptr %r5, float %pad_x, float %sb_t, float %sb_r, float %sb_b)

  ; 8: Dropdown popup overlay for SelectBox (3 options * 32 + 8 padding = 104, positioned cleanly inside card)
  %dd_h = fmul float 1.040000e+02, %s
  %dd_t = fmul float 3.700000e+02, %s
  %dd_b = fadd float %dd_t, %dd_h
  %r8 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8
  call void @s_rectf(ptr %r8, float %pad_x, float %dd_t, float %sb_r, float %dd_b)

  ; 6 & 7: Cancel & Save ActionButtons (y = h - 24 - 36 .. h - 24, gap 8)
  %btn_h = fmul float 3.600000e+01, %s
  %ft_b = fsub float %hf, %pad_x
  %ft_t = fsub float %ft_b, %btn_h
  %btn_ex = fmul float 2.800000e+01, %s
  %min_bw = fmul float 7.200000e+01, %s
  %gap8 = fmul float 8.0, %s

  %w_sv = call ptr @ui_str_w(i32 23, i32 %lang) ; "Save"
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_sv, i32 0, ptr %tw, ptr %th)
  %sv_tw = load i32, ptr %tw, align 4
  %sv_wf = sitofp i32 %sv_tw to float
  %sv_w0 = fadd float %sv_wf, %btn_ex
  %sv_w = call float @lml_fmax(float %sv_w0, float %min_bw)
  %sv_l = fsub float %cont_r, %sv_w
  %r7 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7
  call void @s_rectf(ptr %r7, float %sv_l, float %ft_t, float %cont_r, float %ft_b)

  %w_cn = call ptr @ui_str_w(i32 22, i32 %lang) ; "Cancel"
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_cn, i32 0, ptr %tw, ptr %th)
  %cn_tw = load i32, ptr %tw, align 4
  %cn_wf = sitofp i32 %cn_tw to float
  %cn_w0 = fadd float %cn_wf, %btn_ex
  %cn_w = call float @lml_fmax(float %cn_w0, float %min_bw)
  %cn_r = fsub float %sv_l, %gap8
  %cn_l = fsub float %cn_r, %cn_w
  %r6 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6
  call void @s_rectf(ptr %r6, float %cn_l, float %ft_t, float %cn_r, float %ft_b)

  %rdc = call i32 @ReleaseDC(ptr null, ptr %dc)
  ret void
}

define internal void @settings_ensure_layout(i32 %w, i32 %h, i32 %dpi) noinline nounwind {
entry:
  %lang = call i32 @i18n_current()
  %cw = load i32, ptr @g_slayout_w, align 4
  %ch = load i32, ptr @g_slayout_h, align 4
  %cd = load i32, ptr @g_slayout_dpi, align 4
  %cl = load i32, ptr @g_slayout_lang, align 4
  %ok1 = icmp eq i32 %cw, %w
  %ok2 = icmp eq i32 %ch, %h
  %ok3 = icmp eq i32 %cd, %dpi
  %ok4 = icmp eq i32 %cl, %lang
  %a = and i1 %ok1, %ok2
  %b = and i1 %ok3, %ok4
  %fresh = and i1 %a, %b
  br i1 %fresh, label %done, label %recompute
recompute:
  call void @settings_compute_layout(i32 %w, i32 %h, i32 %dpi)
  store i32 %w, ptr @g_slayout_w, align 4
  store i32 %h, ptr @g_slayout_h, align 4
  store i32 %dpi, ptr @g_slayout_dpi, align 4
  store i32 %lang, ptr @g_slayout_lang, align 4
  br label %done
done:
  ret void
}

define internal void @settings_sync_layout_now() noinline nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  %sh = load ptr, ptr @g_set_hwnd, align 8
  %has = icmp ne ptr %sh, null
  br i1 %has, label %go, label %done
go:
  %gr = call i32 @GetClientRect(ptr %sh, ptr %rc)
  %wp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %ok1 = icmp sgt i32 %w, 0
  %ok2 = icmp sgt i32 %h, 0
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %do_lay, label %done
do_lay:
  %dpi = load i32, ptr @g_set_dpi, align 4
  call void @settings_ensure_layout(i32 %w, i32 %h, i32 %dpi)
  br label %done
done:
  ret void
}

define internal void @sync_key_edit_bounds() noinline nounwind {
entry:
  %ke = load ptr, ptr @g_key_edit, align 8
  %has = icmp ne ptr %ke, null
  br i1 %has, label %pos, label %done
pos:
  %dpi = load i32, ptr @g_set_dpi, align 4
  %s = call float @set_scale(i32 %dpi)
  %kl = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 0), align 4
  %kt = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 1), align 4
  %kr = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 2), align 4
  %kb = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 3), align 4
  %px = fmul float 8.0, %s
  %py = fmul float 6.0, %s
  %el = fadd float %kl, %px
  %et = fadd float %kt, %py
  %er = fsub float %kr, %px
  %eb = fsub float %kb, %py
  %li = call i32 @lml_round_f32_to_i32_saturating(float %el)
  %ti = call i32 @lml_round_f32_to_i32_saturating(float %et)
  %ri = call i32 @lml_round_f32_to_i32_saturating(float %er)
  %bi = call i32 @lml_round_f32_to_i32_saturating(float %eb)
  %ew0 = sub i32 %ri, %li
  %eh0 = sub i32 %bi, %ti
  %ew = call i32 @lml_iclamp(i32 %ew0, i32 20, i32 2000)
  %eh = call i32 @lml_iclamp(i32 %eh0, i32 12, i32 200)
  %f0 = call ptr @render_get_font(i32 0, i32 %dpi)
  %fi = ptrtoint ptr %f0 to i64
  %sf = call i64 @SendMessageW(ptr %ke, i32 48, i64 %fi, i64 0)
  %mw = call i32 @MoveWindow(ptr %ke, i32 %li, i32 %ti, i32 %ew, i32 %eh, i32 1)
  br label %done
done:
  ret void
}

; Focus cycle order: 0 (key_edit) -> 2 (free) -> 3 (pro) -> 4 (toggle) -> 5 (select) -> 6 (cancel) -> 7 (save) -> 1 (close)
@g_focus_order = private unnamed_addr constant [8 x i32] [i32 0, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7, i32 1], align 4

define internal void @settings_advance_focus(i32 %back) nounwind {
entry:
  %cur = load i32, ptr @g_sfocus, align 4
  br label %find
find:
  %i = phi i32 [ 0, %entry ], [ %i1, %fnext ]
  %i64 = zext i32 %i to i64
  %fp = getelementptr [8 x i32], ptr @g_focus_order, i64 0, i64 %i64
  %v = load i32, ptr %fp, align 4
  %eq = icmp eq i32 %v, %cur
  br i1 %eq, label %step, label %fnext
fnext:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 8
  br i1 %more, label %find, label %step_def
step_def:
  br label %step
step:
  %pos = phi i32 [ %i, %find ], [ 0, %step_def ]
  %is_b = icmp ne i32 %back, 0
  %d = select i1 %is_b, i32 -1, i32 1
  %n0 = add i32 %pos, %d
  %n1 = add i32 %n0, 8
  %ni = srem i32 %n1, 8
  %n64 = zext i32 %ni to i64
  %np = getelementptr [8 x i32], ptr @g_focus_order, i64 0, i64 %n64
  %nid = load i32, ptr %np, align 4
  store i32 %nid, ptr @g_sfocus, align 4
  %is_ed = icmp eq i32 %nid, 0
  br i1 %is_ed, label %foc_ed, label %foc_win
foc_ed:
  %ke = load ptr, ptr @g_key_edit, align 8
  %sf1 = call ptr @SetFocus(ptr %ke)
  br label %inv
foc_win:
  %sh = load ptr, ptr @g_set_hwnd, align 8
  %sf2 = call ptr @SetFocus(ptr %sh)
  br label %inv
inv:
  call void @invalidate_settings()
  ret void
}

define internal i32 @settings_hit_test(float %x, float %y) noinline nounwind {
entry:
  %dd = load i32, ptr @g_dd_open, align 4
  %is_dd = icmp ne i32 %dd, 0
  br i1 %is_dd, label %chk_dd, label %chk_ctrls

chk_dd:
  %r8 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8
  %in8 = call i32 @s_pt_in(ptr %r8, float %x, float %y)
  %is8 = icmp ne i32 %in8, 0
  br i1 %is8, label %dd_row, label %ret0
dd_row:
  %dpi = load i32, ptr @g_set_dpi, align 4
  %s = call float @set_scale(i32 %dpi)
  %dt = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8, i32 1), align 4
  %pad4 = fmul float 4.0, %s
  %row_h = fmul float 3.200000e+01, %s
  %ry0 = fsub float %y, %dt
  %ry = fsub float %ry0, %pad4
  %rf = fdiv float %ry, %row_h
  %ri = fptosi float %rf to i32
  %rc = call i32 @lml_iclamp(i32 %ri, i32 0, i32 2)
  %id = add i32 %rc, 10
  ret i32 %id

chk_ctrls:
  %r0 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0
  %h0 = call i32 @s_pt_in(ptr %r0, float %x, float %y)
  %i0 = icmp ne i32 %h0, 0
  br i1 %i0, label %ret1, label %c1
ret1:
  ret i32 1
c1:
  %r1 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1
  %h1 = call i32 @s_pt_in(ptr %r1, float %x, float %y)
  %i1 = icmp ne i32 %h1, 0
  br i1 %i1, label %ret9, label %c2
ret9:
  ret i32 9 ; key_box padding -> focus key_edit
c2:
  %r2 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2
  %h2 = call i32 @s_pt_in(ptr %r2, float %x, float %y)
  %i2 = icmp ne i32 %h2, 0
  br i1 %i2, label %ret2, label %c3
ret2:
  ret i32 2
c3:
  %r3 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3
  %h3 = call i32 @s_pt_in(ptr %r3, float %x, float %y)
  %i3 = icmp ne i32 %h3, 0
  br i1 %i3, label %ret3, label %c4
ret3:
  ret i32 3
c4:
  %r4 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4
  %h4 = call i32 @s_pt_in(ptr %r4, float %x, float %y)
  %i4 = icmp ne i32 %h4, 0
  br i1 %i4, label %ret4, label %c5
ret4:
  ret i32 4
c5:
  %r5 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5
  %h5 = call i32 @s_pt_in(ptr %r5, float %x, float %y)
  %i5 = icmp ne i32 %h5, 0
  br i1 %i5, label %ret5, label %c6
ret5:
  ret i32 5
c6:
  %r6 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6
  %h6 = call i32 @s_pt_in(ptr %r6, float %x, float %y)
  %i6 = icmp ne i32 %h6, 0
  br i1 %i6, label %ret6, label %c7
ret6:
  ret i32 6
c7:
  %r7 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7
  %h7 = call i32 @s_pt_in(ptr %r7, float %x, float %y)
  %i7 = icmp ne i32 %h7, 0
  br i1 %i7, label %ret7, label %ret0
ret7:
  ret i32 7
ret0:
  ret i32 0
}

define internal void @settings_close_dropdown() noinline nounwind {
entry:
  store i32 0, ptr @g_dd_open, align 4
  %hv = load i32, ptr @g_shover, align 4
  %is_dd = icmp sge i32 %hv, 10
  %nhv = select i1 %is_dd, i32 0, i32 %hv
  store i32 %nhv, ptr @g_shover, align 4
  ret void
}

define internal void @settings_activate(i32 %id) noinline nounwind {
entry:
  switch i32 %id, label %done [
    i32 1,  label %do_cancel
    i32 2,  label %do_free
    i32 3,  label %do_pro
    i32 4,  label %do_toggle
    i32 5,  label %do_select
    i32 6,  label %do_cancel
    i32 7,  label %do_save
    i32 10, label %pick_dd
    i32 11, label %pick_dd
    i32 12, label %pick_dd
  ]
do_cancel:
  call void @settings_close_dropdown()
  call void @app_on_settings_cancel()
  ret void
do_free:
  store i32 1, ptr @g_free_api, align 4
  call void @invalidate_settings()
  ret void
do_pro:
  store i32 0, ptr @g_free_api, align 4
  call void @invalidate_settings()
  ret void
do_toggle:
  %cur = load i32, ptr @g_launch_startup, align 4
  %is0 = icmp eq i32 %cur, 0
  %nv = select i1 %is0, i32 1, i32 0
  store i32 %nv, ptr @g_launch_startup, align 4
  call void @invalidate_settings()
  ret void
do_select:
  %dd = load i32, ptr @g_dd_open, align 4
  %dd0 = icmp eq i32 %dd, 0
  br i1 %dd0, label %open_dd, label %close_dd_sel
open_dd:
  store i32 1, ptr @g_dd_open, align 4
  store i32 0, ptr @g_shover, align 4
  br label %sel_inv
close_dd_sel:
  call void @settings_close_dropdown()
  br label %sel_inv
sel_inv:
  call void @invalidate_settings()
  ret void
do_save:
  call void @trigger_save()
  ret void
pick_dd:
  %pick_idx = sub i32 %id, 10
  store i32 %pick_idx, ptr @g_iface_idx, align 4
  call void @settings_close_dropdown()
  call void @invalidate_settings()
  ret void
done:
  ret void
}

; ============================================================================
; Painting
; ============================================================================

define internal void @draw_segment(ptr %dc, ptr %c, ptr %pal, float %s, i32 %dpi, float %l, float %t, float %r, float %b, ptr %lbl, i32 %checked, i32 %is_left, i32 %hov, i32 %prs, i32 %foc) noinline nounwind {
entry:
  %rad = fmul float 6.0, %s
  %half = fmul float 5.000000e-01, %s
  %li = call i32 @lml_floor_f32_to_i32_saturating(float %l)
  %ti = call i32 @lml_floor_f32_to_i32_saturating(float %t)
  %ri = call i32 @lml_ceil_f32_to_i32_saturating(float %r)
  %bi = call i32 @lml_ceil_f32_to_i32_saturating(float %b)
  call void @lml_canvas_set_clip(ptr %c, i32 %li, i32 %ti, i32 %ri, i32 %bi)

  ; Extend the square edge by radius so clipping gives flat edge on one side and rounded on the other
  %is_l = icmp ne i32 %is_left, 0
  %rl_ext = fsub float %l, %rad
  %rr_ext = fadd float %r, %rad
  %dl = select i1 %is_l, float %l, float %rl_ext
  %dr = select i1 %is_l, float %rr_ext, float %r

  %is_chk = icmp ne i32 %checked, 0
  %is_hov = icmp ne i32 %hov, 0
  %is_prs = icmp ne i32 %prs, 0
  br i1 %is_chk, label %chk_style, label %unchk_style

chk_style:
  %pbg = call i32 @theme_rgb(ptr %pal, i32 14) ; primary
  call void @lml_canvas_fill_rrect(ptr %c, float %dl, float %t, float %dr, float %b, float %rad, i32 %pbg, float 1.0)
  %fg_c = call i32 @theme_rgb(ptr %pal, i32 17) ; primary-text
  br label %draw_lbl

unchk_style:
  %bidx0 = select i1 %is_hov, i32 7, i32 6
  %bidx = select i1 %is_prs, i32 8, i32 %bidx0
  %bridx = select i1 %is_hov, i32 10, i32 9
  %bg = call i32 @theme_rgb(ptr %pal, i32 %bidx)
  %br = call i32 @theme_rgb(ptr %pal, i32 %bridx)
  call void @lml_canvas_fill_rrect(ptr %c, float %dl, float %t, float %dr, float %b, float %rad, i32 %bg, float 1.0)
  %sl = fadd float %dl, %half
  %st = fadd float %t, %half
  %sr = fsub float %dr, %half
  %sb = fsub float %b, %half
  call void @lml_canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad, float %s, i32 %br, float 1.0)
  %fg_u = call i32 @theme_rgb(ptr %pal, i32 3)
  br label %draw_lbl

draw_lbl:
  %fg = phi i32 [ %fg_c, %chk_style ], [ %fg_u, %unchk_style ]
  call void @lml_canvas_reset_clip(ptr %c)
  %fid = select i1 %is_chk, i32 1, i32 0
  %lr = call i32 @lml_round_f32_to_i32_saturating(float %l)
  %tr = call i32 @lml_round_f32_to_i32_saturating(float %t)
  %rr = call i32 @lml_round_f32_to_i32_saturating(float %r)
  %br_i = call i32 @lml_round_f32_to_i32_saturating(float %b)
  call void @render_draw_text(ptr %dc, i32 %fid, i32 %dpi, ptr %lbl, i32 %lr, i32 %tr, i32 %rr, i32 %br_i, i32 %fg, i32 2085)
  %is_fc = icmp ne i32 %foc, 0
  br i1 %is_fc, label %dfoc, label %done
dfoc:
  call void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %s)
  br label %done
done:
  ret void
}

define internal void @settings_paint(ptr %hwnd) nounwind {
entry:
  %ps = alloca [72 x i8], align 8
  %rc = alloca %struct.Rect, align 4
  %canvas = alloca %struct.Canvas, align 8

  %hdc = call ptr @BeginPaint(ptr %hwnd, ptr %ps)
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %wp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %dpi = load i32, ptr @g_set_dpi, align 4
  %s = call float @set_scale(i32 %dpi)
  %dark = load i32, ptr @g_set_dark, align 4
  %lang = call i32 @i18n_current()

  call void @settings_ensure_layout(i32 %w, i32 %h, i32 %dpi)
  %memdc = call ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %canvas)
  %ok = icmp ne ptr %memdc, null
  br i1 %ok, label %draw, label %finish

draw:
  %pal = call ptr @theme_get(i32 %dark)
  %card = call i32 @theme_rgb(ptr %pal, i32 0)
  %surf = call i32 @theme_rgb(ptr %pal, i32 1)
  %bdr = call i32 @theme_rgb(ptr %pal, i32 2)
  %txt = call i32 @theme_rgb(ptr %pal, i32 3)
  %mut = call i32 @theme_rgb(ptr %pal, i32 4)
  %dng = call i32 @theme_rgb(ptr %pal, i32 5)
  %act_bg = call i32 @theme_rgb(ptr %pal, i32 20)
  %act_br = call i32 @theme_rgb(ptr %pal, i32 21)
  %hov_bg = call i32 @theme_rgb(ptr %pal, i32 23)

  call void @lml_canvas_clear(ptr %canvas, i32 %card)
  %pad_x = fmul float 2.400000e+01, %s
  %wf = sitofp i32 %w to float
  %cont_r = fsub float %wf, %pad_x
  %px_i = call i32 @lml_round_f32_to_i32_saturating(float %pad_x)
  %cr_i = call i32 @lml_round_f32_to_i32_saturating(float %cont_r)
  %rad6 = fmul float 6.0, %s
  %rad4 = fmul float 4.0, %s
  %half = fmul float 5.000000e-01, %s

  %hov = load i32, ptr @g_shover, align 4
  %prs = load i32, ptr @g_spress, align 4
  %foc = load i32, ptr @g_sfocus, align 4

  ; Title: "Settings" (font 3 = 20px semibold, y = 16..48)
  %y16 = fmul float 1.600000e+01, %s
  %y48 = fmul float 4.800000e+01, %s
  %y16_i = call i32 @lml_round_f32_to_i32_saturating(float %y16)
  %y48_i = call i32 @lml_round_f32_to_i32_saturating(float %y48)
  %w_set = call ptr @ui_str_w(i32 3, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 3, i32 %dpi, ptr %w_set, i32 %px_i, i32 %y16_i, i32 %cr_i, i32 %y48_i, i32 %txt, i32 2084)

  ; Close IconButton (id 1)
  %c_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 0), align 4
  %c_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 1), align 4
  %c_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 2), align 4
  %c_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 3), align 4
  %c_hv = icmp eq i32 %hov, 1
  %c_pr = icmp eq i32 %prs, 1
  %c_fc = icmp eq i32 %foc, 1
  %c_hvi = zext i1 %c_hv to i32
  %c_pri = zext i1 %c_pr to i32
  %c_fci = zext i1 %c_fc to i32
  call void @render_draw_icon_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %c_l, float %c_t, float %c_r, float %c_b, i16 59153, i32 %c_hvi, i32 %c_pri, i32 %c_fci)

  ; FieldLabel: "DeepL API key" (y = 64..82)
  %y64 = fmul float 6.400000e+01, %s
  %y82 = fmul float 8.200000e+01, %s
  %y64_i = call i32 @lml_round_f32_to_i32_saturating(float %y64)
  %y82_i = call i32 @lml_round_f32_to_i32_saturating(float %y82)
  %w_ak = call ptr @ui_str_w(i32 16, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr %w_ak, i32 %px_i, i32 %y64_i, i32 %cr_i, i32 %y82_i, i32 %txt, i32 2084)

  ; Key TextField frame (rect 1)
  %k_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 0), align 4
  %k_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 1), align 4
  %k_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 2), align 4
  %k_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1, i32 3), align 4
  call void @lml_canvas_fill_rrect(ptr %canvas, float %k_l, float %k_t, float %k_r, float %k_b, float %rad6, i32 %surf, float 1.0)
  %fw = call ptr @GetFocus()
  %ke = load ptr, ptr @g_key_edit, align 8
  %k_foc = icmp eq ptr %fw, %ke
  %k_bdr = select i1 %k_foc, i32 %act_br, i32 %bdr
  %ksl = fadd float %k_l, %half
  %kst = fadd float %k_t, %half
  %ksr = fsub float %k_r, %half
  %ksb = fsub float %k_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %ksl, float %kst, float %ksr, float %ksb, float %rad6, float %s, i32 %k_bdr, float 1.0)

  ; FieldLabel: "API plan" (y = 136..154)
  %y136 = fmul float 1.360000e+02, %s
  %y154 = fmul float 1.540000e+02, %s
  %y136_i = call i32 @lml_round_f32_to_i32_saturating(float %y136)
  %y154_i = call i32 @lml_round_f32_to_i32_saturating(float %y154)
  %w_pl = call ptr @ui_str_w(i32 18, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr %w_pl, i32 %px_i, i32 %y136_i, i32 %cr_i, i32 %y154_i, i32 %txt, i32 2084)

  ; Free (id 2) & Pro (id 3) SegmentButtons
  %fr_val = load i32, ptr @g_free_api, align 4
  %is_fr = icmp ne i32 %fr_val, 0
  %fr_chk = zext i1 %is_fr to i32
  %pr_chk = select i1 %is_fr, i32 0, i32 1

  %f_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2, i32 0), align 4
  %f_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2, i32 1), align 4
  %f_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2, i32 2), align 4
  %f_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2, i32 3), align 4
  %f_hv = icmp eq i32 %hov, 2
  %f_pr = icmp eq i32 %prs, 2
  %f_fc = icmp eq i32 %foc, 2
  %f_hvi = zext i1 %f_hv to i32
  %f_pri = zext i1 %f_pr to i32
  %f_fci = zext i1 %f_fc to i32
  call void @draw_segment(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %f_l, float %f_t, float %f_r, float %f_b, ptr @w_free, i32 %fr_chk, i32 1, i32 %f_hvi, i32 %f_pri, i32 %f_fci)

  %p_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3, i32 0), align 4
  %p_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3, i32 1), align 4
  %p_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3, i32 2), align 4
  %p_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3, i32 3), align 4
  %p_hv = icmp eq i32 %hov, 3
  %p_pr = icmp eq i32 %prs, 3
  %p_fc = icmp eq i32 %foc, 3
  %p_hvi = zext i1 %p_hv to i32
  %p_pri = zext i1 %p_pr to i32
  %p_fci = zext i1 %p_fc to i32
  call void @draw_segment(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %p_l, float %p_t, float %p_r, float %p_b, ptr @w_pro, i32 %pr_chk, i32 0, i32 %p_hvi, i32 %p_pri, i32 %p_fci)

  ; Privacy notice (y = 204..242, font 2, muted, wrapped)
  %y204 = fmul float 2.040000e+02, %s
  %y242 = fmul float 2.420000e+02, %s
  %y204_i = call i32 @lml_round_f32_to_i32_saturating(float %y204)
  %y242_i = call i32 @lml_round_f32_to_i32_saturating(float %y242)
  %w_pn = call ptr @ui_str_w(i32 19, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 2, i32 %dpi, ptr %w_pn, i32 %px_i, i32 %y204_i, i32 %cr_i, i32 %y242_i, i32 %mut, i32 2064)

  ; FieldLabel: "Startup" (y = 252..270)
  %y252 = fmul float 2.520000e+02, %s
  %y270 = fmul float 2.700000e+02, %s
  %y252_i = call i32 @lml_round_f32_to_i32_saturating(float %y252)
  %y270_i = call i32 @lml_round_f32_to_i32_saturating(float %y270)
  %w_st = call ptr @ui_str_w(i32 20, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr %w_st, i32 %px_i, i32 %y252_i, i32 %cr_i, i32 %y270_i, i32 %txt, i32 2084)

  ; ToggleSwitch (id 4)
  %tg_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4, i32 0), align 4
  %tg_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4, i32 1), align 4
  %tg_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4, i32 2), align 4
  %tg_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4, i32 3), align 4
  %tg_chk = load i32, ptr @g_launch_startup, align 4
  %tg_hv = icmp eq i32 %hov, 4
  %tg_pr = icmp eq i32 %prs, 4
  %tg_fc = icmp eq i32 %foc, 4
  %tg_hvi = zext i1 %tg_hv to i32
  %tg_pri = zext i1 %tg_pr to i32
  %tg_fci = zext i1 %tg_fc to i32
  %w_ls = call ptr @ui_str_w(i32 21, i32 %lang)
  call void @render_draw_toggle_switch(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %tg_l, float %tg_t, float %tg_r, float %tg_b, ptr %w_ls, i32 %tg_chk, i32 %tg_hvi, i32 %tg_pri, i32 %tg_fci)

  ; FieldLabel: "Interface language" (y = 322..340)
  %y322 = fmul float 3.220000e+02, %s
  %y340 = fmul float 3.400000e+02, %s
  %y322_i = call i32 @lml_round_f32_to_i32_saturating(float %y322)
  %y340_i = call i32 @lml_round_f32_to_i32_saturating(float %y340)
  %w_il = call ptr @ui_str_w(i32 26, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr %w_il, i32 %px_i, i32 %y322_i, i32 %cr_i, i32 %y340_i, i32 %txt, i32 2084)

  ; SelectBox (id 5)
  %sb_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5, i32 0), align 4
  %sb_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5, i32 1), align 4
  %sb_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5, i32 2), align 4
  %sb_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5, i32 3), align 4
  %sb_hv = icmp eq i32 %hov, 5
  %sb_pr = icmp eq i32 %prs, 5
  %sb_fc = icmp eq i32 %foc, 5
  %sbg_idx0 = select i1 %sb_hv, i32 7, i32 6
  %sbg_idx = select i1 %sb_pr, i32 8, i32 %sbg_idx0
  %sbr_idx = select i1 %sb_hv, i32 10, i32 9
  %sbg = call i32 @theme_rgb(ptr %pal, i32 %sbg_idx)
  %sbr = call i32 @theme_rgb(ptr %pal, i32 %sbr_idx)
  call void @lml_canvas_fill_rrect(ptr %canvas, float %sb_l, float %sb_t, float %sb_r, float %sb_b, float %rad6, i32 %sbg, float 1.0)
  %sbsl = fadd float %sb_l, %half
  %sbst = fadd float %sb_t, %half
  %sbsr = fsub float %sb_r, %half
  %sbsb = fsub float %sb_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %sbsl, float %sbst, float %sbsr, float %sbsb, float %rad6, float %s, i32 %sbr, float 1.0)
  %p12 = fmul float 1.200000e+01, %s
  %p26 = fmul float 2.600000e+01, %s
  %p10 = fmul float 1.000000e+01, %s
  %s_tl = fadd float %sb_l, %p12
  %s_cr = fsub float %sb_r, %p10
  %s_cl = fsub float %sb_r, %p26
  %s_tli = call i32 @lml_round_f32_to_i32_saturating(float %s_tl)
  %s_cli = call i32 @lml_round_f32_to_i32_saturating(float %s_cl)
  %s_cri = call i32 @lml_round_f32_to_i32_saturating(float %s_cr)
  %s_ti = call i32 @lml_round_f32_to_i32_saturating(float %sb_t)
  %s_bi = call i32 @lml_round_f32_to_i32_saturating(float %sb_b)
  %iidx = load i32, ptr @g_iface_idx, align 4
  %opt_w = call ptr @iface_option_w(i32 %iidx, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %opt_w, i32 %s_tli, i32 %s_ti, i32 %s_cli, i32 %s_bi, i32 %txt, i32 34852)
  call void @render_draw_glyph(ptr %memdc, i32 6, i32 %dpi, i16 59149, i32 %s_cli, i32 %s_ti, i32 %s_cri, i32 %s_bi, i32 %txt)
  br i1 %sb_fc, label %sb_dfoc, label %chk_msg
sb_dfoc:
  call void @render_draw_focus_ring(ptr %canvas, ptr %pal, float %sb_l, float %sb_t, float %sb_r, float %sb_b, float %s)
  br label %chk_msg

chk_msg:
  %m0 = load i16, ptr @g_set_msg_w, align 2
  %has_m = icmp ne i16 %m0, 0
  br i1 %has_m, label %draw_msg, label %draw_footer
draw_msg:
  %y386 = fmul float 3.860000e+02, %s
  %y420 = fmul float 4.200000e+02, %s
  %y386_i = call i32 @lml_round_f32_to_i32_saturating(float %y386)
  %y420_i = call i32 @lml_round_f32_to_i32_saturating(float %y420)
  call void @render_draw_text(ptr %memdc, i32 2, i32 %dpi, ptr @g_set_msg_w, i32 %px_i, i32 %y386_i, i32 %cr_i, i32 %y420_i, i32 %dng, i32 2064)
  br label %draw_footer

draw_footer:
  ; Footer version label ("DeepL Popup v0.4.1")
  %cn_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 0), align 4
  %cn_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 1), align 4
  %cn_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 2), align 4
  %cn_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 3), align 4
  %vt_i = call i32 @lml_round_f32_to_i32_saturating(float %cn_t)
  %vb_i = call i32 @lml_round_f32_to_i32_saturating(float %cn_b)
  %vr_i = call i32 @lml_round_f32_to_i32_saturating(float %cn_l)
  call void @render_draw_text(ptr %memdc, i32 2, i32 %dpi, ptr @s_dp_app_ver, i32 %px_i, i32 %vt_i, i32 %vr_i, i32 %vb_i, i32 %mut, i32 2084)

  ; Cancel button (id 6)
  %cn_hv = icmp eq i32 %hov, 6
  %cn_pr = icmp eq i32 %prs, 6
  %cn_fc = icmp eq i32 %foc, 6
  %cn_hvi = zext i1 %cn_hv to i32
  %cn_pri = zext i1 %cn_pr to i32
  %cn_fci = zext i1 %cn_fc to i32
  %w_cn = call ptr @ui_str_w(i32 22, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %cn_l, float %cn_t, float %cn_r, float %cn_b, ptr %w_cn, i16 0, i32 0, i32 1, i32 %cn_hvi, i32 %cn_pri, i32 %cn_fci)

  ; Save button (id 7, primary)
  %sv_l = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 0), align 4
  %sv_t = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 1), align 4
  %sv_r = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 2), align 4
  %sv_b = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 3), align 4
  %sv_hv = icmp eq i32 %hov, 7
  %sv_pr = icmp eq i32 %prs, 7
  %sv_fc = icmp eq i32 %foc, 7
  %sv_hvi = zext i1 %sv_hv to i32
  %sv_pri = zext i1 %sv_pr to i32
  %sv_fci = zext i1 %sv_fc to i32
  %w_sv = call ptr @ui_str_w(i32 23, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %sv_l, float %sv_t, float %sv_r, float %sv_b, ptr %w_sv, i16 0, i32 1, i32 1, i32 %sv_hvi, i32 %sv_pri, i32 %sv_fci)

  ; Interface language dropdown overlay (when open)
  %dd_o = load i32, ptr @g_dd_open, align 4
  %is_ddo = icmp ne i32 %dd_o, 0
  br i1 %is_ddo, label %draw_dd, label %blit

draw_dd:
  %dl = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8, i32 0), align 4
  %dt = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8, i32 1), align 4
  %dr = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8, i32 2), align 4
  %db = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8, i32 3), align 4
  ; Subtle drop shadow + surface + border
  %sh2 = fmul float 2.0, %s
  %shl = fadd float %dl, %sh2
  %sht = fadd float %dt, %sh2
  %shr = fadd float %dr, %sh2
  %shb = fadd float %db, %sh2
  call void @lml_canvas_fill_rrect(ptr %canvas, float %shl, float %sht, float %shr, float %shb, float %rad6, i32 0, float 0x3FC99999A0000000)
  call void @lml_canvas_fill_rrect(ptr %canvas, float %dl, float %dt, float %dr, float %db, float %rad6, i32 %surf, float 1.0)
  %bb_col = call i32 @theme_rgb(ptr %pal, i32 9)
  %dsl = fadd float %dl, %half
  %dst = fadd float %dt, %half
  %dsr = fsub float %dr, %half
  %dsb = fsub float %db, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %dsl, float %dst, float %dsr, float %dsb, float %rad6, float %s, i32 %bb_col, float 1.0)

  %pad4 = fmul float 4.0, %s
  %row_h = fmul float 3.200000e+01, %s
  %il_x = fadd float %dl, %pad4
  %ir_x = fsub float %dr, %pad4
  %p20 = fmul float 2.000000e+01, %s
  %p28 = fmul float 2.800000e+01, %s
  %ck_l_f = fadd float %il_x, %pad4
  %ck_r_f = fadd float %ck_l_f, %p20
  %tx_l_f = fadd float %il_x, %p28
  %ck_l = call i32 @lml_round_f32_to_i32_saturating(float %ck_l_f)
  %ck_r = call i32 @lml_round_f32_to_i32_saturating(float %ck_r_f)
  %tx_l = call i32 @lml_round_f32_to_i32_saturating(float %tx_l_f)
  %tx_r = call i32 @lml_round_f32_to_i32_saturating(float %ir_x)
  br label %dd_loop

dd_loop:
  %oi = phi i32 [ 0, %draw_dd ], [ %oi1, %dd_next ]
  %oif = sitofp i32 %oi to float
  %oy0 = fmul float %oif, %row_h
  %oy1 = fadd float %dt, %pad4
  %ot = fadd float %oy1, %oy0
  %ob = fadd float %ot, %row_h
  %ot_i = call i32 @lml_round_f32_to_i32_saturating(float %ot)
  %ob_i = call i32 @lml_round_f32_to_i32_saturating(float %ob)
  %is_sel = icmp eq i32 %oi, %iidx
  %hid = add i32 %oi, 10
  %is_hv = icmp eq i32 %hov, %hid
  br i1 %is_sel, label %dd_sel, label %dd_chkhv
dd_sel:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %il_x, float %ot, float %ir_x, float %ob, float %rad4, i32 %act_bg, float 1.0)
  call void @render_draw_glyph(ptr %memdc, i32 5, i32 %dpi, i16 59198, i32 %ck_l, i32 %ot_i, i32 %ck_r, i32 %ob_i, i32 %txt)
  br label %dd_txt
dd_chkhv:
  br i1 %is_hv, label %dd_hv, label %dd_txt
dd_hv:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %il_x, float %ot, float %ir_x, float %ob, float %rad4, i32 %hov_bg, float 1.0)
  br label %dd_txt
dd_txt:
  %ow = call ptr @iface_option_w(i32 %oi, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %ow, i32 %tx_l, i32 %ot_i, i32 %tx_r, i32 %ob_i, i32 %txt, i32 2084)
  br label %dd_next
dd_next:
  %oi1 = add i32 %oi, 1
  %more = icmp slt i32 %oi1, 3
  br i1 %more, label %dd_loop, label %blit

blit:
  call void @render_end_frame(ptr %hdc, i32 %w, i32 %h)
  br label %finish

finish:
  %ep = call i32 @EndPaint(ptr %hwnd, ptr %ps)
  ret void
}

; ============================================================================
; Subclassed API Key Password EDIT Procedure
; ============================================================================

define internal i64 @key_edit_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  switch i32 %msg, label %orig [
    i32 256, label %k_down
    i32 258, label %k_char
    i32 7,   label %k_setfocus
    i32 8,   label %k_killfocus
    i32 15,  label %k_paint
  ]
k_down:
  switch i64 %wp, label %orig [
    i64 27, label %k_esc
    i64 13, label %k_enter
    i64 9,  label %k_tab
    i64 65, label %k_a
  ]
k_esc:
  call void @app_on_settings_cancel()
  ret i64 0
k_enter:
  call void @trigger_save()
  ret i64 0
k_tab:
  %sh = call i32 @plat_key_is_down(i32 16)
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_advance_focus(i32 %sh)
  ret i64 0
k_a:
  %ctrl_ka = call i32 @plat_key_is_down(i32 17)
  %alt_ka = call i32 @plat_key_is_down(i32 18)
  %cka_dn = icmp ne i32 %ctrl_ka, 0
  %aka_up = icmp eq i32 %alt_ka, 0
  %is_cka = and i1 %cka_dn, %aka_up
  br i1 %is_cka, label %k_sel_all, label %orig
k_sel_all:
  %ksa = call i64 @SendMessageW(ptr %hwnd, i32 177, i64 0, i64 -1) ; EM_SETSEL 0,-1
  ret i64 0
k_char:
  %is_e = icmp eq i64 %wp, 27
  %is_r = icmp eq i64 %wp, 13
  %is_t = icmp eq i64 %wp, 9
  %is_ca = icmp eq i64 %wp, 1
  %a = or i1 %is_e, %is_r
  %b = or i1 %is_t, %is_ca
  %sw = or i1 %a, %b
  br i1 %sw, label %ret0, label %orig
k_setfocus:
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_close_dropdown()
  call void @invalidate_settings()
  br label %orig
k_killfocus:
  call void @invalidate_settings()
  br label %orig
k_paint:
  %op1 = load ptr, ptr @g_orig_key_proc, align 8
  %pr = call i64 @CallWindowProcW(ptr %op1, ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  %tlen = call i32 @GetWindowTextLengthW(ptr %hwnd)
  %empty = icmp eq i32 %tlen, 0
  br i1 %empty, label %draw_ph, label %ret_pr
draw_ph:
  %dc = call ptr @GetDC(ptr %hwnd)
  %has_dc = icmp ne ptr %dc, null
  br i1 %has_dc, label %do_ph, label %ret_pr
do_ph:
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %dpi = load i32, ptr @g_set_dpi, align 4
  %f = call ptr @render_get_font(i32 0, i32 %dpi)
  %old = call ptr @SelectObject(ptr %dc, ptr %f)
  %bm = call i32 @SetBkMode(ptr %dc, i32 1)
  %dk = load i32, ptr @g_set_dark, align 4
  %is_dk = icmp ne i32 %dk, 0
  %mut_rgb = select i1 %is_dk, i32 13027014, i32 7303023
  %cr = call i32 @lml_color_to_colorref(i32 %mut_rgb)
  %tc = call i32 @SetTextColor(ptr %dc, i32 %cr)
  %lang = call i32 @i18n_current()
  %ph_w = call ptr @ui_str_w(i32 17, i32 %lang) ; "Enter your API key"
  %ph_len = call i32 @lml_wstr_len(ptr %ph_w)
  %dt = call i32 @DrawTextW(ptr %dc, ptr %ph_w, i32 %ph_len, ptr %rc, i32 34852)
  %rest = call ptr @SelectObject(ptr %dc, ptr %old)
  %rd = call i32 @ReleaseDC(ptr %hwnd, ptr %dc)
  br label %ret_pr
ret_pr:
  ret i64 %pr
ret0:
  ret i64 0
orig:
  %op = load ptr, ptr @g_orig_key_proc, align 8
  %res = call i64 @CallWindowProcW(ptr %op, ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %res
}

; ============================================================================
; Settings Window Procedure
; ============================================================================

define internal i64 @settings_wnd_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %tme = alloca [24 x i8], align 8
  switch i32 %msg, label %def [
    i32 15,  label %s_paint
    i32 20,  label %ret1
    i32 5,   label %s_size
    i32 32,  label %s_setcursor
    i32 307, label %s_ctlcolor
    i32 312, label %s_ctlcolor
    i32 512, label %s_mousemove
    i32 675, label %s_mouseleave
    i32 513, label %s_lbuttondown
    i32 514, label %s_lbuttonup
    i32 533, label %s_capturechanged
    i32 256, label %s_keydown
    i32 736, label %s_dpichanged
    i32 16,  label %s_close
  ]

s_paint:
  call void @settings_paint(ptr %hwnd)
  ret i64 0

s_size:
  %cw_i = and i64 %lp, 65535
  %ch_s = lshr i64 %lp, 16
  %ch_i = and i64 %ch_s, 65535
  %cw = trunc i64 %cw_i to i32
  %ch = trunc i64 %ch_i to i32
  %dpi_s = load i32, ptr @g_set_dpi, align 4
  call void @settings_ensure_layout(i32 %cw, i32 %ch, i32 %dpi_s)
  call void @sync_key_edit_bounds()
  call void @invalidate_settings()
  ret i64 0

s_setcursor:
  %ht_i = and i64 %lp, 65535
  %is_cl = icmp eq i64 %ht_i, 1
  br i1 %is_cl, label %cur_cl, label %def
cur_cl:
  %hv = load i32, ptr @g_shover, align 4
  %is_kb = icmp eq i32 %hv, 9
  %is_b = icmp sgt i32 %hv, 0
  %cid0 = select i1 %is_b, i64 32649, i64 32512 ; IDC_HAND : IDC_ARROW
  %cid = select i1 %is_kb, i64 32513, i64 %cid0 ; IDC_IBEAM for key_box
  %cid_p = inttoptr i64 %cid to ptr
  %c = call ptr @LoadCursorW(ptr null, ptr %cid_p)
  %sc = call ptr @SetCursor(ptr %c)
  ret i64 1

s_ctlcolor:
  %edc = inttoptr i64 %wp to ptr
  %dk = load i32, ptr @g_set_dark, align 4
  %is_dk = icmp ne i32 %dk, 0
  %bg_rgb = select i1 %is_dk, i32 2697513, i32 16777215
  %fg_rgb = select i1 %is_dk, i32 16119285, i32 2697513
  %bg_cr = call i32 @lml_color_to_colorref(i32 %bg_rgb)
  %fg_cr = call i32 @lml_color_to_colorref(i32 %fg_rgb)
  %sb1 = call i32 @SetBkColor(ptr %edc, i32 %bg_cr)
  %st1 = call i32 @SetTextColor(ptr %edc, i32 %fg_cr)
  %brh = call ptr @theme_brush_surface(i32 %dk)
  %bri = ptrtoint ptr %brh to i64
  ret i64 %bri

s_mousemove:
  %tr = load i32, ptr @g_stracking, align 4
  %need_tr = icmp eq i32 %tr, 0
  br i1 %need_tr, label %arm_tr, label %do_hov
arm_tr:
  store i32 24, ptr %tme, align 4
  %t4 = getelementptr i8, ptr %tme, i64 4
  store i32 2, ptr %t4, align 4
  %t8 = getelementptr i8, ptr %tme, i64 8
  store ptr %hwnd, ptr %t8, align 8
  %t16 = getelementptr i8, ptr %tme, i64 16
  store i32 0, ptr %t16, align 4
  %tmr = call i32 @TrackMouseEvent(ptr %tme)
  store i32 1, ptr @g_stracking, align 4
  br label %do_hov
do_hov:
  %mx0 = trunc i64 %lp to i16
  %mx = sext i16 %mx0 to i32
  %my_s = lshr i64 %lp, 16
  %my0 = trunc i64 %my_s to i16
  %my = sext i16 %my0 to i32
  %mxf = sitofp i32 %mx to float
  %myf = sitofp i32 %my to float
  %nh = call i32 @settings_hit_test(float %mxf, float %myf)
  %oh = load i32, ptr @g_shover, align 4
  %chg = icmp ne i32 %nh, %oh
  br i1 %chg, label %upd_h, label %ret0
upd_h:
  store i32 %nh, ptr @g_shover, align 4
  call void @invalidate_settings()
  ret i64 0

s_mouseleave:
  store i32 0, ptr @g_stracking, align 4
  store i32 0, ptr @g_shover, align 4
  call void @invalidate_settings()
  ret i64 0

s_lbuttondown:
  %dx0 = trunc i64 %lp to i16
  %dx = sext i16 %dx0 to i32
  %dy_s = lshr i64 %lp, 16
  %dy0 = trunc i64 %dy_s to i16
  %dy = sext i16 %dy0 to i32
  %dxf = sitofp i32 %dx to float
  %dyf = sitofp i32 %dy to float
  %hit = call i32 @settings_hit_test(float %dxf, float %dyf)

  %dd = load i32, ptr @g_dd_open, align 4
  %is_dd = icmp ne i32 %dd, 0
  br i1 %is_dd, label %handle_dd_click, label %chk_hit
handle_dd_click:
  %in_opt = icmp sge i32 %hit, 10
  br i1 %in_opt, label %pick_opt, label %close_dd_only
pick_opt:
  call void @settings_activate(i32 %hit)
  ret i64 0
close_dd_only:
  call void @settings_close_dropdown()
  call void @invalidate_settings()
  ret i64 0

chk_hit:
  %is_kb_c = icmp eq i32 %hit, 9
  br i1 %is_kb_c, label %focus_key_edit, label %chk_bg
focus_key_edit:
  %ke_c = load ptr, ptr @g_key_edit, align 8
  %sf_ke = call ptr @SetFocus(ptr %ke_c)
  store i32 0, ptr @g_sfocus, align 4
  call void @invalidate_settings()
  ret i64 0
chk_bg:
  %is_bg = icmp eq i32 %hit, 0
  br i1 %is_bg, label %start_drag, label %start_pr
start_drag:
  %rcp = call i32 @ReleaseCapture()
  %sd = call i64 @SendMessageW(ptr %hwnd, i32 161, i64 2, i64 0) ; WM_NCLBUTTONDOWN HTCAPTION
  ret i64 0
start_pr:
  %sf = call ptr @SetFocus(ptr %hwnd)
  store i32 %hit, ptr @g_sfocus, align 4
  store i32 %hit, ptr @g_spress, align 4
  %scap = call ptr @SetCapture(ptr %hwnd)
  call void @invalidate_settings()
  ret i64 0

s_lbuttonup:
  %pr = load i32, ptr @g_spress, align 4
  %had = icmp ne i32 %pr, 0
  br i1 %had, label %fin_pr, label %ret0
fin_pr:
  store i32 0, ptr @g_spress, align 4
  %rcu = call i32 @ReleaseCapture()
  %ux0 = trunc i64 %lp to i16
  %ux = sext i16 %ux0 to i32
  %uy_s = lshr i64 %lp, 16
  %uy0 = trunc i64 %uy_s to i16
  %uy = sext i16 %uy0 to i32
  %uxf = sitofp i32 %ux to float
  %uyf = sitofp i32 %uy to float
  %uhit = call i32 @settings_hit_test(float %uxf, float %uyf)
  call void @invalidate_settings()
  %match = icmp eq i32 %uhit, %pr
  br i1 %match, label %act, label %ret0
act:
  call void @settings_activate(i32 %pr)
  ret i64 0

s_capturechanged:
  %pr_cc = load i32, ptr @g_spress, align 4
  %had_cc = icmp ne i32 %pr_cc, 0
  br i1 %had_cc, label %clr_scc, label %ret0
clr_scc:
  store i32 0, ptr @g_spress, align 4
  call void @invalidate_settings()
  ret i64 0

s_keydown:
  switch i64 %wp, label %def [
    i64 27, label %sk_esc
    i64 9,  label %sk_tab
    i64 32, label %sk_act
    i64 13, label %sk_act
    i64 38, label %sk_up
    i64 40, label %sk_dn
  ]
sk_esc:
  %dd_e = load i32, ptr @g_dd_open, align 4
  %is_dde = icmp ne i32 %dd_e, 0
  br i1 %is_dde, label %close_dd_e, label %do_can_e
close_dd_e:
  call void @settings_close_dropdown()
  call void @invalidate_settings()
  ret i64 0
do_can_e:
  call void @app_on_settings_cancel()
  ret i64 0
sk_tab:
  call void @settings_close_dropdown()
  %sh = call i32 @plat_key_is_down(i32 16)
  call void @settings_advance_focus(i32 %sh)
  ret i64 0
sk_act:
  %dd_a = load i32, ptr @g_dd_open, align 4
  %is_dda = icmp ne i32 %dd_a, 0
  br i1 %is_dda, label %close_dd_e, label %act_cur
act_cur:
  %fc = load i32, ptr @g_sfocus, align 4
  call void @settings_activate(i32 %fc)
  ret i64 0
sk_up:
  %dd_u = load i32, ptr @g_dd_open, align 4
  %is_ddu = icmp ne i32 %dd_u, 0
  br i1 %is_ddu, label %step_dd_up, label %def
step_dd_up:
  %iu0 = load i32, ptr @g_iface_idx, align 4
  %iu1 = add i32 %iu0, 2
  %iu2 = srem i32 %iu1, 3
  store i32 %iu2, ptr @g_iface_idx, align 4
  call void @invalidate_settings()
  ret i64 0
sk_dn:
  %dd_d = load i32, ptr @g_dd_open, align 4
  %is_ddd = icmp ne i32 %dd_d, 0
  br i1 %is_ddd, label %step_dd_dn, label %def
step_dd_dn:
  %id0 = load i32, ptr @g_iface_idx, align 4
  %id1 = add i32 %id0, 1
  %id2 = srem i32 %id1, 3
  store i32 %id2, ptr @g_iface_idx, align 4
  call void @invalidate_settings()
  ret i64 0

s_dpichanged:
  call void @settings_close_dropdown()
  %ndpi_i = and i64 %wp, 65535
  %ndpi = trunc i64 %ndpi_i to i32
  store i32 %ndpi, ptr @g_set_dpi, align 4
  %in_sh = load i32, ptr @g_set_in_show, align 4
  %is_in_sh = icmp ne i32 %in_sh, 0
  br i1 %is_in_sh, label %ret0, label %s_dpi_apply
s_dpi_apply:
  %sug = inttoptr i64 %lp to ptr
  %sl = load i32, ptr %sug, align 4
  %stp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 1
  %srp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 2
  %sbp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 3
  %st = load i32, ptr %stp, align 4
  %sr = load i32, ptr %srp, align 4
  %sb = load i32, ptr %sbp, align 4
  %sw = sub i32 %sr, %sl
  %sh_i = sub i32 %sb, %st
  %sp = call i32 @SetWindowPos(ptr %hwnd, ptr null, i32 %sl, i32 %st, i32 %sw, i32 %sh_i, i32 20)
  call void @settings_sync_layout_now()
  call void @sync_key_edit_bounds()
  call void @invalidate_settings()
  ret i64 0

s_close:
  call void @app_on_settings_cancel()
  ret i64 0

ret1:
  ret i64 1
ret0:
  ret i64 0
def:
  %dr = call i64 @DefWindowProcW(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %dr
}

; ============================================================================
; Public API (called from tray_main.ll)
; ============================================================================

define dso_local i32 @settings_win_init(ptr %hinst) nounwind {
entry:
  %wc = alloca [72 x i8], align 8
  %z = call ptr @memset(ptr %wc, i32 0, i64 72)
  store i32 3, ptr %wc, align 4
  %p8 = getelementptr i8, ptr %wc, i64 8
  store ptr @settings_wnd_proc, ptr %p8, align 8
  %p24 = getelementptr i8, ptr %wc, i64 24
  store ptr %hinst, ptr %p24, align 8
  %ico = call ptr @LoadIconW(ptr %hinst, ptr inttoptr (i64 1 to ptr))
  %p32 = getelementptr i8, ptr %wc, i64 32
  store ptr %ico, ptr %p32, align 8
  %cur = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32512 to ptr))
  %p40 = getelementptr i8, ptr %wc, i64 40
  store ptr %cur, ptr %p40, align 8
  %p64 = getelementptr i8, ptr %wc, i64 64
  store ptr @w_set_class, ptr %p64, align 8
  %a = call i16 @RegisterClassW(ptr %wc)

  %lang = call i32 @i18n_current()
  %title = call ptr @ui_str_w(i32 15, i32 %lang)
  %sh = call ptr @CreateWindowExW(i32 136, ptr @w_set_class, ptr %title, i32 -2113929216, i32 0, i32 0, i32 430, i32 482, ptr null, ptr null, ptr %hinst, ptr null)
  %ok = icmp ne ptr %sh, null
  br i1 %ok, label %mk_edit, label %ret0

mk_edit:
  store ptr %sh, ptr @g_set_hwnd, align 8
  %dpi = call i32 @GetDpiForWindow(ptr %sh)
  %dok = icmp sgt i32 %dpi, 0
  %d0 = select i1 %dok, i32 %dpi, i32 96
  store i32 %d0, ptr @g_set_dpi, align 4
  ; WS_CHILD|WS_VISIBLE|ES_AUTOHSCROLL|ES_PASSWORD = 1342177440
  %ke = call ptr @CreateWindowExW(i32 0, ptr @w_edit_cls, ptr @w_empty, i32 1342177440, i32 32, i32 94, i32 366, i32 20, ptr %sh, ptr inttoptr (i64 201 to ptr), ptr %hinst, ptr null)
  store ptr %ke, ptr @g_key_edit, align 8
  %ke_ok = icmp ne ptr %ke, null
  br i1 %ke_ok, label %sub_ke, label %ret1
sub_ke:
  %lt_k = call i64 @SendMessageW(ptr %ke, i32 197, i64 255, i64 0) ; EM_SETLIMITTEXT 255
  %kp_i = ptrtoint ptr @key_edit_proc to i64
  %oke = call i64 @SetWindowLongPtrW(ptr %ke, i32 -4, i64 %kp_i)
  %oke_p = inttoptr i64 %oke to ptr
  store ptr %oke_p, ptr @g_orig_key_proc, align 8
  br label %ret1
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local ptr @settings_win_hwnd() nounwind {
  %h = load ptr, ptr @g_set_hwnd, align 8
  ret ptr %h
}

define dso_local i32 @settings_win_is_visible() nounwind {
  %v = load i32, ptr @g_set_visible, align 4
  ret i32 %v
}

define dso_local void @settings_win_set_dark_mode(i32 %dark) nounwind {
  store i32 %dark, ptr @g_set_dark, align 4
  %sh = load ptr, ptr @g_set_hwnd, align 8
  call void @set_apply_dwm(ptr %sh, i32 %dark)
  call void @invalidate_settings()
  %ke = load ptr, ptr @g_key_edit, align 8
  %has_ke = icmp ne ptr %ke, null
  br i1 %has_ke, label %inv_ke, label %done
inv_ke:
  %ir = call i32 @InvalidateRect(ptr %ke, ptr null, i32 1)
  br label %done
done:
  ret void
}

define dso_local void @settings_win_set_message(ptr %msg_w) nounwind {
entry:
  %has = icmp ne ptr %msg_w, null
  br i1 %has, label %cp, label %clr
cp:
  %r = call i32 @lml_wstr_copy(ptr @g_set_msg_w, i32 512, ptr %msg_w)
  br label %inv
clr:
  store i16 0, ptr @g_set_msg_w, align 2
  br label %inv
inv:
  call void @invalidate_settings()
  ret void
}

define dso_local void @settings_win_show(ptr %anchor, ptr %api_key_u8, i32 %free_api, i32 %launch_startup, i32 %iface_idx, ptr %msg_w) nounwind {
entry:
  %kw = alloca [256 x i16], align 2
  %x = alloca i32, align 4
  %y = alloca i32, align 4
  %w = alloca i32, align 4
  %h = alloca i32, align 4
  %sh = load ptr, ptr @g_set_hwnd, align 8
  %has = icmp ne ptr %sh, null
  br i1 %has, label %show, label %done
show:
  %iface_cl = call i32 @lml_iclamp(i32 %iface_idx, i32 0, i32 2)
  store i32 %free_api, ptr @g_free_api, align 4
  store i32 %launch_startup, ptr @g_launch_startup, align 4
  store i32 %iface_cl, ptr @g_iface_idx, align 4
  store i32 0, ptr @g_dd_open, align 4
  store i32 0, ptr @g_shover, align 4
  store i32 0, ptr @g_spress, align 4
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_win_set_message(ptr %msg_w)

  %klen = call i32 @lml_str_len(ptr %api_key_u8)
  %kn = call i32 @lml_utf8_to_utf16_buf(ptr %api_key_u8, i32 %klen, ptr %kw, i32 256)
  %ke = load ptr, ptr @g_key_edit, align 8
  %st = call i32 @SetWindowTextW(ptr %ke, ptr %kw)
  call void @secure_zero_mem(ptr %kw, i64 512)

  ; Update localized title
  %lang = call i32 @i18n_current()
  %ttl = call ptr @ui_str_w(i32 15, i32 %lang)
  %stt = call i32 @SetWindowTextW(ptr %sh, ptr %ttl)

  ; Center on anchor work area
  %wa = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 2
  %sfp = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 4
  %sf_wa = load float, ptr %sfp, align 4
  %dpi0 = fmul float %sf_wa, 9.600000e+01
  %dpi_i = call i32 @lml_round_f32_to_i32_saturating(float %dpi0)
  %dpi_cl = call i32 @lml_iclamp(i32 %dpi_i, i32 96, i32 384)
  store i32 %dpi_cl, ptr @g_set_dpi, align 4

  call void @place_center(ptr %wa, float 4.300000e+02, float 4.820000e+02, ptr %x, ptr %y, ptr %w, ptr %h)
  %px = load i32, ptr %x, align 4
  %py = load i32, ptr %y, align 4
  %pw = load i32, ptr %w, align 4
  %ph_i = load i32, ptr %h, align 4

  %dk = load i32, ptr @g_set_dark, align 4
  call void @set_apply_dwm(ptr %sh, i32 %dk)
  store i32 1, ptr @g_set_in_show, align 4
  %sp1 = call i32 @SetWindowPos(ptr %sh, ptr inttoptr (i64 -1 to ptr), i32 %px, i32 %py, i32 %pw, i32 %ph_i, i32 32)
  %sw = call i32 @ShowWindow(ptr %sh, i32 5)
  store i32 0, ptr @g_set_in_show, align 4
  store i32 1, ptr @g_set_visible, align 4

  %dpi2 = call i32 @GetDpiForWindow(ptr %sh)
  %d2_ok = icmp sgt i32 %dpi2, 0
  %d_fin = select i1 %d2_ok, i32 %dpi2, i32 %dpi_cl
  store i32 %d_fin, ptr @g_set_dpi, align 4

  store i32 -1, ptr @g_slayout_lang, align 4
  call void @settings_sync_layout_now()
  call void @sync_key_edit_bounds()
  %fg = call i32 @plat_bring_to_foreground(ptr %sh)
  %sf = call ptr @SetFocus(ptr %ke)
  ; Place caret at end of API key
  %kn64 = sext i32 %kn to i64
  %ss = call i64 @SendMessageW(ptr %ke, i32 177, i64 %kn64, i64 %kn64)
  call void @invalidate_settings()
  %uw = call i32 @UpdateWindow(ptr %sh)
  br label %done
done:
  ret void
}

define dso_local void @settings_win_hide() nounwind {
entry:
  %sh = load ptr, ptr @g_set_hwnd, align 8
  %has = icmp ne ptr %sh, null
  br i1 %has, label %do_hide, label %done
do_hide:
  store i32 0, ptr @g_set_visible, align 4
  store i32 0, ptr @g_dd_open, align 4
  store i32 0, ptr @g_shover, align 4
  store i32 0, ptr @g_spress, align 4
  store i32 0, ptr @g_sfocus, align 4
  store i32 0, ptr @g_stracking, align 4
  %ke = load ptr, ptr @g_key_edit, align 8
  %has_ke = icmp ne ptr %ke, null
  br i1 %has_ke, label %clr_ke, label %hide_w
clr_ke:
  %ct = call i32 @SetWindowTextW(ptr %ke, ptr @w_empty)
  br label %hide_w
hide_w:
  %hw = call i32 @ShowWindow(ptr %sh, i32 0)
  br label %done
done:
  ret void
}

define dso_local void @settings_win_detach_fonts() nounwind {
  %ke = load ptr, ptr @g_key_edit, align 8
  %has = icmp ne ptr %ke, null
  br i1 %has, label %d1, label %done
d1:
  %m1 = call i64 @SendMessageW(ptr %ke, i32 48, i64 0, i64 0)
  br label %done
done:
  ret void
}
