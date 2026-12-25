; popup.ll -- Main translation popup window (DeepLPopupMain) and owned
; floating language picker menu (DeepLPopupLangMenu).
; Uses pure GDI/SDF rendering from render.ll + themed native Win32 EDIT
; controls for selectable result text and full Korean IME language search.

%struct.Rect = type { i32, i32, i32, i32 }
%struct.RectF = type { float, float, float, float }
%struct.Point = type { i32, i32 }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }

; Popup computed hit rects (in physical px)
; 0: tab, 1: btn_settings, 2: btn_close, 3: btn_trigger, 4: result_box,
; 5: btn_copy, 6: btn_replace, 7: btn_retry, 8: btn_open_settings, 9: grip
%struct.PopupRects = type { [10 x %struct.RectF] }

; Virtual row in language picker: kind (0=header, 1=lang), index (0=sug/1=all or lang_idx)
%struct.MenuRow = type { i32, i32 }

; Shared state from state_placement.ll
@g_languages = external global [256 x %struct.LangEntry]
@g_language_count = external global i32

; Callbacks into tray_main.ll (stubbed in test_runner.ll)
declare void @app_on_popup_hide()
declare void @app_on_popup_settings()
declare void @app_on_popup_language_selected(ptr)
declare void @app_on_popup_copy()
declare void @app_on_popup_replace()
declare void @app_on_popup_retry()

; Runtime / i18n / state / placement / platform / render imports
declare ptr @memset(ptr, i32, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare float @lml_fmin(float, float)
declare float @lml_fmax(float, float)
declare float @lml_fclamp(float, float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_round_f32_to_i32_saturating(float)
declare i32 @lml_str_eq_ascii_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @i18n_current()
declare ptr @ui_str_w(i32, i32)
declare ptr @msg_static_w(i32, i32)
declare ptr @state_target_language()
declare void @state_filter_languages(ptr, ptr, ptr, ptr, ptr)
declare void @place_popup(i32, i32, ptr, float, float, ptr, ptr, ptr, ptr)
declare i32 @place_shift_into(i32, i32, i32, i32)
declare void @plat_work_area_for_point(i32, i32, ptr)
declare i32 @plat_bring_to_foreground(ptr)
declare i32 @plat_left_button_down()
declare i32 @plat_key_is_down(i32)
declare i32 @plat_cursor_is_in_rect(i32, i32, i32, i32)

declare i32 @lml_color_to_colorref(i32)
declare i32 @lml_color_over(i32, float, i32)
declare i32 @theme_rgb(ptr, i32)
declare float @theme_a(ptr, i32)
declare ptr @theme_get(i32)
declare ptr @theme_brush_surface(i32)
declare void @lml_canvas_set_clip(ptr, i32, i32, i32, i32)
declare void @lml_canvas_reset_clip(ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rect(ptr, float, float, float, float, i32, float)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @canvas_draw_spinner(ptr, float, float, float, float, i32, i32)
declare void @canvas_draw_resize_grip(ptr, float, float, float, i32)
declare ptr @render_get_font(i32, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @render_end_frame(ptr, i32, i32)
declare void @render_measure_text(ptr, i32, i32, ptr, i32, ptr, ptr)
declare void @render_draw_text(ptr, i32, i32, ptr, i32, i32, i32, i32, i32, i32)
declare void @render_draw_glyph(ptr, i32, i32, i16, i32, i32, i32, i32, i32)
declare void @render_draw_focus_ring(ptr, ptr, float, float, float, float, float)
declare void @render_draw_action_button(ptr, ptr, ptr, float, i32, float, float, float, float, ptr, i16, i32, i32, i32, i32, i32)
declare void @render_draw_icon_button(ptr, ptr, ptr, float, i32, float, float, float, float, i16, i32, i32, i32)
declare void @render_measure_tooltip(ptr, float, i32, ptr, ptr, float, float, i32, i32, i32, i32, ptr)
declare void @render_paint_tooltip_surface(ptr, ptr, ptr, float, i32, ptr, ptr, i32, i32)
declare i32 @render_measure_toast(ptr, float, i32, ptr, i32, i32, ptr)
declare void @render_paint_toast_surface(ptr, ptr, ptr, float, i32, ptr, i32, i32)

; Win32 imports
declare dllimport i16 @RegisterClassW(ptr)
declare dllimport ptr @CreateWindowExW(i32, ptr, ptr, i32, i32, i32, i32, i32, ptr, ptr, ptr, ptr)
declare dllimport i32 @ShowWindow(ptr, i32)
declare dllimport i32 @SetWindowPos(ptr, ptr, i32, i32, i32, i32, i32)
declare dllimport i32 @MoveWindow(ptr, i32, i32, i32, i32, i32)
declare dllimport i32 @GetClientRect(ptr, ptr)
declare dllimport i32 @GetWindowRect(ptr, ptr)
declare dllimport i32 @ClientToScreen(ptr, ptr)
declare dllimport i32 @ScreenToClient(ptr, ptr)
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
declare dllimport ptr @GetForegroundWindow()
declare dllimport ptr @SetCapture(ptr)
declare dllimport i32 @ReleaseCapture()
declare dllimport i64 @SetTimer(ptr, i64, i32, ptr)
declare dllimport i32 @KillTimer(ptr, i64)
declare dllimport i32 @TrackMouseEvent(ptr)
declare dllimport ptr @LoadCursorW(ptr, ptr)
declare dllimport ptr @SetCursor(ptr)
declare dllimport ptr @LoadIconW(ptr, ptr)
declare dllimport i32 @GetDpiForWindow(ptr)
declare dllimport i32 @SetBkColor(ptr, i32)
declare dllimport i32 @SetBkMode(ptr, i32)
declare dllimport i32 @SetTextColor(ptr, i32)
declare dllimport ptr @SelectObject(ptr, ptr)
declare dllimport i32 @SaveDC(ptr)
declare dllimport i32 @RestoreDC(ptr, i32)
declare dllimport i32 @IntersectClipRect(ptr, i32, i32, i32, i32)
declare dllimport i32 @DrawTextW(ptr, ptr, i32, ptr, i32)
declare dllimport ptr @GetDC(ptr)
declare dllimport i32 @ReleaseDC(ptr, ptr)
declare i32 @lml_dwm_apply_window(ptr, i32, i32, i32)
declare dllimport i32 @SetLayeredWindowAttributes(ptr, i32, i8, i32)

; ============================================================================
; Constants & Module State
; ============================================================================

@w_popup_class = private unnamed_addr constant [15 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 77, i16 97, i16 105, i16 110, i16 0], align 2 ; "DeepLPopupMain"
@w_menu_class = private unnamed_addr constant [19 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 76, i16 97, i16 110, i16 103, i16 77, i16 101, i16 110, i16 117, i16 0], align 2 ; "DeepLPopupLangMenu"
@w_overlay_class = private unnamed_addr constant [18 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 80, i16 111, i16 112, i16 117, i16 112, i16 79, i16 118, i16 101, i16 114, i16 108, i16 97, i16 121, i16 0], align 2 ; "DeepLPopupOverlay"
@w_popup_title = private unnamed_addr constant [12 x i16] [i16 68, i16 101, i16 101, i16 112, i16 76, i16 32, i16 80, i16 111, i16 112, i16 117, i16 112, i16 0], align 2 ; "DeepL Popup"
@w_edit_cls = private unnamed_addr constant [5 x i16] [i16 69, i16 68, i16 73, i16 84, i16 0], align 2 ; "EDIT"
@w_empty = private unnamed_addr constant [1 x i16] [i16 0], align 2
@w_key_c = private unnamed_addr constant [2 x i16] [i16 67, i16 0], align 2 ; "C"
@w_key_r = private unnamed_addr constant [2 x i16] [i16 82, i16 0], align 2 ; "R"

; Handles & Window State
@g_hinst = internal global ptr null, align 8
@g_popup_hwnd = internal global ptr null, align 8
@g_result_edit = internal global ptr null, align 8
@g_orig_result_proc = internal global ptr null, align 8
@g_menu_hwnd = internal global ptr null, align 8
@g_search_edit = internal global ptr null, align 8
@g_orig_search_proc = internal global ptr null, align 8
@g_toast_hwnd = internal global ptr null, align 8
@g_tip_hwnd = internal global ptr null, align 8
@g_tip_hover_id = internal global i32 0, align 4

@g_dark_mode = internal global i32 0, align 4
@g_dpi = internal global i32 96, align 4
@g_visible = internal global i32 0, align 4
@g_in_show = internal global i32 0, align 4
@g_menu_open = internal global i32 0, align 4

; Popup View Model
@g_result_w = internal global ptr null, align 8 ; heap UTF-16
@g_has_result = internal global i32 0, align 4
@g_loading = internal global i32 0, align 4
@g_show_spinner = internal global i32 0, align 4
@g_spin_step = internal global i32 0, align 4
@g_err_visible = internal global i32 0, align 4
@g_err_show_settings = internal global i32 0, align 4
@g_err_title_w = internal global [256 x i16] zeroinitializer, align 2
@g_err_msg_w = internal global [512 x i16] zeroinitializer, align 2
@g_toast_w = internal global [256 x i16] zeroinitializer, align 2
@g_sel_code = internal global [16 x i8] zeroinitializer, align 1
@g_sel_name_w = internal global [64 x i16] zeroinitializer, align 2

; Popup Interaction State
@g_rects = internal global %struct.PopupRects zeroinitializer, align 4
@g_layout_dirty = internal global i32 1, align 4
@g_layout_w = internal global i32 0, align 4
@g_layout_h = internal global i32 0, align 4
@g_layout_dpi = internal global i32 0, align 4
@g_layout_lang = internal global i32 -1, align 4
@g_err_title_h = internal global i32 0, align 4
@g_err_msg_h = internal global i32 0, align 4
@g_hover_id = internal global i32 0, align 4
@g_press_id = internal global i32 0, align 4
@g_focus_id = internal global i32 0, align 4 ; 0=none, 1..7
@g_tip_ready = internal global i32 0, align 4
@g_tracking_mouse = internal global i32 0, align 4
@g_was_lbtn_down = internal global i32 0, align 4

; Language Menu State
@g_search_w = internal global [128 x i16] zeroinitializer, align 2
@g_rec_idxs = internal global [16 x i32] zeroinitializer, align 4
@g_rec_cnt = internal global i32 0, align 4
@g_all_idxs = internal global [256 x i32] zeroinitializer, align 4
@g_all_cnt = internal global i32 0, align 4
@g_rows = internal global [280 x %struct.MenuRow] zeroinitializer, align 4
@g_row_cnt = internal global i32 0, align 4
@g_menu_scroll = internal global float 0.0, align 4
@g_menu_hover_row = internal global i32 -1, align 4
@g_menu_focus_row = internal global i32 -1, align 4
@g_menu_tracking = internal global i32 0, align 4
@g_menu_scroll_drag = internal global i32 0, align 4
@g_menu_drag_start_y = internal global float 0.0, align 4
@g_menu_drag_start_sc = internal global float 0.0, align 4
@g_menu_thumb_hover = internal global i32 0, align 4
@g_ignore_search_chg = internal global i32 0, align 4

; ============================================================================
; Helpers: DWM, Geometry, Hit Testing, CRLF Formatting
; ============================================================================

; Normalize bare \n and bare \r to \r\n (preserving existing \r\n) into a fresh
; heap-allocated UTF-16 buffer for Win32 multiline EDIT controls.
define dso_local ptr @popup_format_crlf_alloc(ptr %src_w) nounwind {
entry:
  %is_null = icmp eq ptr %src_w, null
  br i1 %is_null, label %ret_null, label %cnt_loop
cnt_loop:
  %ci = phi i64 [ 0, %entry ], [ %ci_n, %cnt_step ]
  %clen = phi i64 [ 0, %entry ], [ %clen_n, %cnt_step ]
  %cp = getelementptr i16, ptr %src_w, i64 %ci
  %ch = load i16, ptr %cp, align 2
  %cend = icmp eq i16 %ch, 0
  br i1 %cend, label %alloc, label %cnt_ch
cnt_ch:
  %is_lf = icmp eq i16 %ch, 10
  br i1 %is_lf, label %cnt_lf, label %cnt_chk_cr
cnt_lf:
  %ci_lf = add nuw i64 %ci, 1
  %cl_lf = add nuw i64 %clen, 2
  br label %cnt_step
cnt_chk_cr:
  %is_cr = icmp eq i16 %ch, 13
  br i1 %is_cr, label %cnt_cr, label %cnt_reg
cnt_cr:
  %ci1 = add nuw i64 %ci, 1
  %np = getelementptr i16, ptr %src_w, i64 %ci1
  %nch = load i16, ptr %np, align 2
  %is_crlf = icmp eq i16 %nch, 10
  %ci_cr = select i1 %is_crlf, i64 2, i64 1
  %ci_crn = add nuw i64 %ci, %ci_cr
  %cl_cr = add nuw i64 %clen, 2
  br label %cnt_step
cnt_reg:
  %ci_r = add nuw i64 %ci, 1
  %cl_r = add nuw i64 %clen, 1
  br label %cnt_step
cnt_step:
  %ci_n = phi i64 [ %ci_lf, %cnt_lf ], [ %ci_crn, %cnt_cr ], [ %ci_r, %cnt_reg ]
  %clen_n = phi i64 [ %cl_lf, %cnt_lf ], [ %cl_cr, %cnt_cr ], [ %cl_r, %cnt_reg ]
  br label %cnt_loop
alloc:
  %u1 = add nuw i64 %clen, 1
  %bytes = mul nuw i64 %u1, 2
  %dst = call ptr @lml_alloc_zero(i64 %bytes)
  %dok = icmp ne ptr %dst, null
  br i1 %dok, label %wr_loop, label %ret_null
wr_loop:
  %wi = phi i64 [ 0, %alloc ], [ %wi_n, %wr_step ]
  %wo = phi i64 [ 0, %alloc ], [ %wo_n, %wr_step ]
  %wp = getelementptr i16, ptr %src_w, i64 %wi
  %wch = load i16, ptr %wp, align 2
  %wend = icmp eq i16 %wch, 0
  br i1 %wend, label %done, label %wr_ch
wr_ch:
  %w_lf = icmp eq i16 %wch, 10
  br i1 %w_lf, label %wr_emit_crlf_1, label %wr_chk_cr
wr_chk_cr:
  %w_cr = icmp eq i16 %wch, 13
  br i1 %w_cr, label %wr_cr, label %wr_reg
wr_cr:
  %wi1 = add nuw i64 %wi, 1
  %wnp = getelementptr i16, ptr %src_w, i64 %wi1
  %wnch = load i16, ptr %wnp, align 2
  %w_crlf = icmp eq i16 %wnch, 10
  %adv = select i1 %w_crlf, i64 2, i64 1
  %wi_cr = add nuw i64 %wi, %adv
  br label %wr_emit_crlf
wr_emit_crlf_1:
  %wi_lf = add nuw i64 %wi, 1
  br label %wr_emit_crlf
wr_emit_crlf:
  %wi_c = phi i64 [ %wi_cr, %wr_cr ], [ %wi_lf, %wr_emit_crlf_1 ]
  %dp0 = getelementptr i16, ptr %dst, i64 %wo
  store i16 13, ptr %dp0, align 2
  %wo1 = add nuw i64 %wo, 1
  %dp1 = getelementptr i16, ptr %dst, i64 %wo1
  store i16 10, ptr %dp1, align 2
  %wo_c = add nuw i64 %wo, 2
  br label %wr_step
wr_reg:
  %dpr = getelementptr i16, ptr %dst, i64 %wo
  store i16 %wch, ptr %dpr, align 2
  %wi_r = add nuw i64 %wi, 1
  %wo_r = add nuw i64 %wo, 1
  br label %wr_step
wr_step:
  %wi_n = phi i64 [ %wi_c, %wr_emit_crlf ], [ %wi_r, %wr_reg ]
  %wo_n = phi i64 [ %wo_c, %wr_emit_crlf ], [ %wo_r, %wr_reg ]
  br label %wr_loop
done:
  %dp_end = getelementptr i16, ptr %dst, i64 %wo
  store i16 0, ptr %dp_end, align 2
  ret ptr %dst
ret_null:
  ret ptr null
}

define internal void @apply_dwm_style(ptr %hwnd, i32 %dark) noinline nounwind {
entry:
  %d = icmp ne i32 %dark, 0
  %brgb = select i1 %d, i32 4079166, i32 15066597 ; #3e3e3e vs #e5e5e5
  %r = call i32 @lml_dwm_apply_window(ptr %hwnd, i32 %dark, i32 2, i32 %brgb)
  ret void
}

define internal float @scale_from_dpi(i32 %dpi) nounwind {
  %d = call i32 @lml_iclamp(i32 %dpi, i32 96, i32 384)
  %df = sitofp i32 %d to float
  %s = fdiv float %df, 9.600000e+01
  ret float %s
}

define internal void @set_rectf(ptr %rf, float %l, float %t, float %r, float %b) nounwind {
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

define internal i32 @pt_in_rectf(ptr %rf, float %x, float %y) nounwind {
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

define internal i32 @actions_enabled() nounwind {
  %hr = load i32, ptr @g_has_result, align 4
  %ld = load i32, ptr @g_loading, align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %ok1 = icmp ne i32 %hr, 0
  %ok2 = icmp eq i32 %ld, 0
  %ok3 = icmp eq i32 %ev, 0
  %a = and i1 %ok1, %ok2
  %b = and i1 %a, %ok3
  %r = zext i1 %b to i32
  ret i32 %r
}

define internal void @invalidate_popup() nounwind {
entry:
  %h = load ptr, ptr @g_popup_hwnd, align 8
  %ok = icmp ne ptr %h, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  %r = call i32 @InvalidateRect(ptr %h, ptr null, i32 0)
  br label %done
done:
  ret void
}

define internal void @invalidate_menu() nounwind {
entry:
  %h = load ptr, ptr @g_menu_hwnd, align 8
  %ok = icmp ne ptr %h, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  %r = call i32 @InvalidateRect(ptr %h, ptr null, i32 0)
  br label %done
done:
  ret void
}

; ============================================================================
; Popup Layout Calculation
; ============================================================================

define internal void @popup_compute_layout(i32 %w, i32 %h, i32 %dpi) nounwind {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %pad = fmul float 1.200000e+01, %s
  %gap = fmul float 1.200000e+01, %s
  %lang = call i32 @i18n_current()
  %dc = call ptr @GetDC(ptr null)

  ; Header row: y = pad, h = 48 * s
  %hdr_h = fmul float 4.800000e+01, %s
  %hdr_b = fadd float %pad, %hdr_h

  ; 0: TabStrip ("Translate")
  %w_tr = call ptr @ui_str_w(i32 2, i32 %lang)
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %w_tr, i32 0, ptr %tw, ptr %th)
  %tr_tw = load i32, ptr %tw, align 4
  %tr_twf = sitofp i32 %tr_tw to float
  ; padding 5 + 12 + icon 20 + gap 6 + text + 12 + 5 = text + 60
  %tab_ex = fmul float 6.000000e+01, %s
  %tab_w = fadd float %tr_twf, %tab_ex
  %tab_r = fadd float %pad, %tab_w
  %r0 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0
  call void @set_rectf(ptr %r0, float %pad, float %pad, float %tab_r, float %hdr_b)

  ; 1 & 2: Close & Settings IconButtons (32x32, gap 16 between)
  %ib_sz = fmul float 3.200000e+01, %s
  %ib_y0 = fmul float 8.0, %s ; (48 - 32)/2 = 8
  %ib_t = fadd float %pad, %ib_y0
  %ib_b = fadd float %ib_t, %ib_sz
  %cls_r = fsub float %wf, %pad
  %cls_l = fsub float %cls_r, %ib_sz
  %r2 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2
  call void @set_rectf(ptr %r2, float %cls_l, float %ib_t, float %cls_r, float %ib_b)

  %ib_gap = fmul float 1.600000e+01, %s
  %set_r = fsub float %cls_l, %ib_gap
  %set_l = fsub float %set_r, %ib_sz
  %r1 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1
  call void @set_rectf(ptr %r1, float %set_l, float %ib_t, float %set_r, float %ib_b)

  ; 3: DropdownTrigger (y = hdr_b + gap, h = 40 * s)
  %trig_t = fadd float %hdr_b, %gap
  %trig_h = fmul float 4.000000e+01, %s
  %trig_b = fadd float %trig_t, %trig_h
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr @g_sel_name_w, i32 0, ptr %tw, ptr %th)
  %sn_w = load i32, ptr %tw, align 4
  %sn_wf = sitofp i32 %sn_w to float
  %trig_ex = fmul float 5.000000e+01, %s ; 12 + 6 + 20 + 12
  %trig_w0 = fadd float %sn_wf, %trig_ex
  %trig_min = fmul float 1.200000e+02, %s
  %pad2 = fmul float %pad, 2.0
  %trig_max = fsub float %wf, %pad2
  %trig_w1 = call float @lml_fmax(float %trig_w0, float %trig_min)
  %trig_w = call float @lml_fmin(float %trig_w1, float %trig_max)
  %trig_r = fadd float %pad, %trig_w
  %r3 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3
  call void @set_rectf(ptr %r3, float %pad, float %trig_t, float %trig_r, float %trig_b)

  ; 5 & 6: Footer buttons Copy & Replace (h = 36 * s, bottom = hf - pad)
  %btn_h = fmul float 3.600000e+01, %s
  %foot_b = fsub float %hf, %pad
  %foot_t = fsub float %foot_b, %btn_h
  %btn_ex = fmul float 5.600000e+01, %s ; 12 + 20 + 10 + 12 + 2

  %w_cp = call ptr @ui_str_w(i32 9, i32 %lang)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_cp, i32 0, ptr %tw, ptr %th)
  %cp_tw = load i32, ptr %tw, align 4
  %cp_wf = sitofp i32 %cp_tw to float
  %cp_w = fadd float %cp_wf, %btn_ex
  %cp_r = fadd float %pad, %cp_w
  %r5 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5
  call void @set_rectf(ptr %r5, float %pad, float %foot_t, float %cp_r, float %foot_b)

  %w_rp = call ptr @ui_str_w(i32 11, i32 %lang)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_rp, i32 0, ptr %tw, ptr %th)
  %rp_tw = load i32, ptr %tw, align 4
  %rp_wf = sitofp i32 %rp_tw to float
  %rp_w = fadd float %rp_wf, %btn_ex
  %rp_r = fsub float %wf, %pad
  %rp_l = fsub float %rp_r, %rp_w
  %r6 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6
  call void @set_rectf(ptr %r6, float %rp_l, float %foot_t, float %rp_r, float %foot_b)

  ; 4: Result Box (between trigger and footer)
  %res_t = fadd float %trig_b, %gap
  %res_b = fsub float %foot_t, %gap
  %res_r = fsub float %wf, %pad
  %r4 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4
  call void @set_rectf(ptr %r4, float %pad, float %res_t, float %res_r, float %res_b)

  ; 7 & 8: Error mode buttons (Try again, Open settings)
  %err_vis = load i32, ptr @g_err_visible, align 4
  %is_err = icmp ne i32 %err_vis, 0
  br i1 %is_err, label %calc_err, label %clear_err

clear_err:
  %r7z = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7
  %r8z = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8
  call void @set_rectf(ptr %r7z, float 0.0, float 0.0, float 0.0, float 0.0)
  call void @set_rectf(ptr %r8z, float 0.0, float 0.0, float 0.0, float 0.0)
  br label %grip

calc_err:
  %area_t = fadd float %trig_b, %gap
  %area_b = fsub float %hf, %pad
  %area_w = fsub float %wf, %pad2
  %max_mw0 = call i32 @lml_round_f32_to_i32_saturating(float %area_w)
  %max_mw = call i32 @lml_iclamp(i32 %max_mw0, i32 1, i32 4000)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr @g_err_title_w, i32 %max_mw, ptr %tw, ptr %th)
  %et_h = load i32, ptr %th, align 4
  store i32 %et_h, ptr @g_err_title_h, align 4
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr @g_err_msg_w, i32 %max_mw, ptr %tw, ptr %th)
  %em_h = load i32, ptr %th, align 4
  store i32 %em_h, ptr @g_err_msg_h, align 4
  %et_hf = sitofp i32 %et_h to float
  %em_hf = sitofp i32 %em_h to float
  %g4 = fmul float 4.0, %s
  %g8 = fmul float 8.0, %s
  %blk0 = fadd float %et_hf, %g4
  %blk1 = fadd float %blk0, %em_hf
  %blk2 = fadd float %blk1, %g8
  %blk_h = fadd float %blk2, %btn_h
  %area_h = fsub float %area_b, %area_t
  %top_off0 = fsub float %area_h, %blk_h
  %top_off = fmul float %top_off0, 5.000000e-01
  %blk_t0 = fadd float %area_t, %top_off
  %blk_t = call float @lml_fmax(float %blk_t0, float %area_t)
  %eb_t = fadd float %blk_t, %blk2
  %eb_b = fadd float %eb_t, %btn_h

  %noic_ex = fmul float 2.800000e+01, %s
  %w_try = call ptr @ui_str_w(i32 7, i32 %lang)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_try, i32 0, ptr %tw, ptr %th)
  %try_tw = load i32, ptr %tw, align 4
  %try_wf = sitofp i32 %try_tw to float
  %try_w = fadd float %try_wf, %noic_ex

  %show_os = load i32, ptr @g_err_show_settings, align 4
  %has_os = icmp ne i32 %show_os, 0
  br i1 %has_os, label %two_err_btns, label %one_err_btn

one_err_btn:
  %ol0 = fsub float %wf, %try_w
  %ol = fmul float %ol0, 5.000000e-01
  %or = fadd float %ol, %try_w
  %r7o = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7
  %r8o = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8
  call void @set_rectf(ptr %r7o, float %ol, float %eb_t, float %or, float %eb_b)
  call void @set_rectf(ptr %r8o, float 0.0, float 0.0, float 0.0, float 0.0)
  br label %grip

two_err_btns:
  %w_os = call ptr @ui_str_w(i32 8, i32 %lang)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %w_os, i32 0, ptr %tw, ptr %th)
  %os_tw = load i32, ptr %tw, align 4
  %os_wf = sitofp i32 %os_tw to float
  %os_w = fadd float %os_wf, %noic_ex
  %tot0 = fadd float %try_w, %g8
  %tot = fadd float %tot0, %os_w
  %sl0 = fsub float %wf, %tot
  %sl = fmul float %sl0, 5.000000e-01
  %sr = fadd float %sl, %try_w
  %osl = fadd float %sr, %g8
  %osr = fadd float %osl, %os_w
  %r7t = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7
  %r8t = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8
  call void @set_rectf(ptr %r7t, float %sl, float %eb_t, float %sr, float %eb_b)
  call void @set_rectf(ptr %r8t, float %osl, float %eb_t, float %osr, float %eb_b)
  br label %grip

grip:
  ; 9: ResizeGrip (bottom-right 14x14 DIP hit zone)
  %gr_sz = fmul float 1.400000e+01, %s
  %gr_l = fsub float %wf, %gr_sz
  %gr_t = fsub float %hf, %gr_sz
  %r9 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 9
  call void @set_rectf(ptr %r9, float %gr_l, float %gr_t, float %wf, float %hf)

  %rdc = call i32 @ReleaseDC(ptr null, ptr %dc)
  ret void
}

define internal void @popup_mark_layout_dirty() nounwind {
  store i32 1, ptr @g_layout_dirty, align 4
  ret void
}

define internal void @popup_ensure_layout(i32 %w, i32 %h, i32 %dpi) noinline nounwind {
entry:
  %lang = call i32 @i18n_current()
  %dirty = load i32, ptr @g_layout_dirty, align 4
  %cw = load i32, ptr @g_layout_w, align 4
  %ch = load i32, ptr @g_layout_h, align 4
  %cd = load i32, ptr @g_layout_dpi, align 4
  %cl = load i32, ptr @g_layout_lang, align 4
  %ok0 = icmp eq i32 %dirty, 0
  %ok1 = icmp eq i32 %cw, %w
  %ok2 = icmp eq i32 %ch, %h
  %ok3 = icmp eq i32 %cd, %dpi
  %ok4 = icmp eq i32 %cl, %lang
  %a = and i1 %ok0, %ok1
  %b = and i1 %ok2, %ok3
  %ab = and i1 %a, %b
  %fresh = and i1 %ab, %ok4
  br i1 %fresh, label %done, label %recompute
recompute:
  call void @popup_compute_layout(i32 %w, i32 %h, i32 %dpi)
  store i32 %w, ptr @g_layout_w, align 4
  store i32 %h, ptr @g_layout_h, align 4
  store i32 %dpi, ptr @g_layout_dpi, align 4
  store i32 %lang, ptr @g_layout_lang, align 4
  store i32 0, ptr @g_layout_dirty, align 4
  br label %done
done:
  ret void
}

define internal void @popup_sync_layout_now() noinline nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has = icmp ne ptr %ph, null
  br i1 %has, label %go, label %done
go:
  %gr = call i32 @GetClientRect(ptr %ph, ptr %rc)
  %wp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %ok1 = icmp sgt i32 %w, 0
  %ok2 = icmp sgt i32 %h, 0
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %do_lay, label %done
do_lay:
  %dpi = load i32, ptr @g_dpi, align 4
  call void @popup_ensure_layout(i32 %w, i32 %h, i32 %dpi)
  br label %done
done:
  ret void
}

; ============================================================================
; Click-Through Owned Overlays (Toast & Tooltip -- never clipped by result EDIT)
; ============================================================================

define internal void @apply_overlay_dwm(ptr %hwnd, i32 %dark, i32 %is_tip) nounwind {
entry:
  %d = icmp ne i32 %dark, 0
  %tip_b = icmp ne i32 %is_tip, 0
  %trgb = select i1 %d, i32 11119017, i32 13882323 ; #a9a9a9 vs #d3d3d3
  %brgb = select i1 %tip_b, i32 %trgb, i32 -2 ; DWMWA_COLOR_NONE
  %r = call i32 @lml_dwm_apply_window(ptr %hwnd, i32 %dark, i32 3, i32 %brgb)
  ret void
}

define internal ptr @ensure_overlay_hwnd(ptr %slot_ptr) nounwind {
entry:
  %cur = load ptr, ptr %slot_ptr, align 8
  %has = icmp ne ptr %cur, null
  br i1 %has, label %ret_cur, label %create
create:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %hi = load ptr, ptr @g_hinst, align 8
  ; WS_EX_TOPMOST(8)|WS_EX_TOOLWINDOW(128)|WS_EX_TRANSPARENT(32)|WS_EX_LAYERED(524288)|WS_EX_NOACTIVATE(134217728) = 134742184
  ; WS_POPUP = -2147483648
  %nh = call ptr @CreateWindowExW(i32 134742184, ptr @w_overlay_class, ptr @w_empty, i32 -2147483648, i32 0, i32 0, i32 1, i32 1, ptr %ph, ptr null, ptr %hi, ptr null)
  %ok = icmp ne ptr %nh, null
  br i1 %ok, label %init_lwa, label %ret_null
init_lwa:
  %la = call i32 @SetLayeredWindowAttributes(ptr %nh, i32 0, i8 -1, i32 2) ; LWA_ALPHA = 2, alpha = 255
  store ptr %nh, ptr %slot_ptr, align 8
  ret ptr %nh
ret_cur:
  ret ptr %cur
ret_null:
  ret ptr null
}

define internal i32 @tip_spec_for_id(i32 %hov, i32 %lang, float %s, ptr %out_txt, ptr %out_key, ptr %out_ax, ptr %out_ay, ptr %out_ar, ptr %out_ab) nounwind {
entry:
  %off8 = fmul float 8.0, %s
  switch i32 %hov, label %none [
    i32 1, label %t_set
    i32 3, label %t_trig
    i32 4, label %t_cp
    i32 5, label %t_rp
  ]
t_set:
  %sr = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 2), align 4
  %sb = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 3), align 4
  %sy = fadd float %sb, %off8
  %ws = call ptr @ui_str_w(i32 3, i32 %lang)
  store ptr %ws, ptr %out_txt, align 8
  store ptr null, ptr %out_key, align 8
  store float %sr, ptr %out_ax, align 4
  store float %sy, ptr %out_ay, align 4
  store i32 1, ptr %out_ar, align 4
  store i32 0, ptr %out_ab, align 4
  ret i32 1
t_trig:
  %tl = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 0), align 4
  %tb = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 3), align 4
  %ty = fadd float %tb, %off8
  %wt = call ptr @ui_str_w(i32 5, i32 %lang)
  store ptr %wt, ptr %out_txt, align 8
  store ptr null, ptr %out_key, align 8
  store float %tl, ptr %out_ax, align 4
  store float %ty, ptr %out_ay, align 4
  store i32 0, ptr %out_ar, align 4
  store i32 0, ptr %out_ab, align 4
  ret i32 1
t_cp:
  %cl = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 0), align 4
  %ct = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 1), align 4
  %cy = fsub float %ct, %off8
  %wc = call ptr @ui_str_w(i32 10, i32 %lang)
  store ptr %wc, ptr %out_txt, align 8
  store ptr @w_key_c, ptr %out_key, align 8
  store float %cl, ptr %out_ax, align 4
  store float %cy, ptr %out_ay, align 4
  store i32 0, ptr %out_ar, align 4
  store i32 1, ptr %out_ab, align 4
  ret i32 1
t_rp:
  %rr = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 2), align 4
  %rt = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 1), align 4
  %ry = fsub float %rt, %off8
  %wr = call ptr @ui_str_w(i32 12, i32 %lang)
  store ptr %wr, ptr %out_txt, align 8
  store ptr @w_key_r, ptr %out_key, align 8
  store float %rr, ptr %out_ax, align 4
  store float %ry, ptr %out_ay, align 4
  store i32 1, ptr %out_ar, align 4
  store i32 1, ptr %out_ab, align 4
  ret i32 1
none:
  ret i32 0
}

define internal void @overlay_paint(ptr %hwnd) nounwind {
entry:
  %ps = alloca [72 x i8], align 8
  %rc = alloca %struct.Rect, align 4
  %canvas = alloca %struct.Canvas, align 8
  %txt_p = alloca ptr, align 8
  %key_p = alloca ptr, align 8
  %ax_p = alloca float, align 4
  %ay_p = alloca float, align 4
  %ar_p = alloca i32, align 4
  %ab_p = alloca i32, align 4

  %hdc = call ptr @BeginPaint(ptr %hwnd, ptr %ps)
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %wp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %dark = load i32, ptr @g_dark_mode, align 4

  %memdc = call ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %canvas)
  %ok_dc = icmp ne ptr %memdc, null
  br i1 %ok_dc, label %draw, label %finish
draw:
  %pal = call ptr @theme_get(i32 %dark)
  %th = load ptr, ptr @g_toast_hwnd, align 8
  %is_toast = icmp eq ptr %hwnd, %th
  br i1 %is_toast, label %draw_toast, label %draw_tip
draw_toast:
  call void @render_paint_toast_surface(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, ptr @g_toast_w, i32 %w, i32 %h)
  br label %blit
draw_tip:
  %lang = call i32 @i18n_current()
  %hov = load i32, ptr @g_tip_hover_id, align 4
  %ok_sp = call i32 @tip_spec_for_id(i32 %hov, i32 %lang, float %s, ptr %txt_p, ptr %key_p, ptr %ax_p, ptr %ay_p, ptr %ar_p, ptr %ab_p)
  %has_sp = icmp ne i32 %ok_sp, 0
  br i1 %has_sp, label %do_tip, label %blit
do_tip:
  %tw_s = load ptr, ptr %txt_p, align 8
  %kw_s = load ptr, ptr %key_p, align 8
  call void @render_paint_tooltip_surface(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, ptr %tw_s, ptr %kw_s, i32 %w, i32 %h)
  br label %blit
blit:
  call void @render_end_frame(ptr %hdc, i32 %w, i32 %h)
  br label %finish
finish:
  %ep = call i32 @EndPaint(ptr %hwnd, ptr %ps)
  ret void
}

define internal i64 @overlay_wnd_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  switch i32 %msg, label %def [
    i32 15,  label %o_paint
    i32 20,  label %ret1
    i32 132, label %ret_httrans
    i32 33,  label %ret_noact
  ]
o_paint:
  call void @overlay_paint(ptr %hwnd)
  ret i64 0
ret1:
  ret i64 1
ret_httrans:
  ret i64 -1 ; HTTRANSPARENT
ret_noact:
  ret i64 3 ; MA_NOACTIVATE
def:
  %dr = call i64 @DefWindowProcW(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %dr
}

define internal void @popup_sync_toast_overlay() noinline nounwind {
entry:
  %prc = alloca %struct.Rect, align 4
  %trc = alloca %struct.Rect, align 4
  %pt = alloca %struct.Point, align 4
  %vis = load i32, ptr @g_visible, align 4
  %t0 = load i16, ptr @g_toast_w, align 2
  %v_ok = icmp ne i32 %vis, 0
  %t_ok = icmp ne i16 %t0, 0
  %show = and i1 %v_ok, %t_ok
  br i1 %show, label %do_show, label %do_hide
do_hide:
  %th0 = load ptr, ptr @g_toast_hwnd, align 8
  %has0 = icmp ne ptr %th0, null
  br i1 %has0, label %hide_w, label %done
hide_w:
  %hw = call i32 @ShowWindow(ptr %th0, i32 0)
  br label %done
do_show:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_p = icmp ne ptr %ph, null
  br i1 %has_p, label %meas, label %done
meas:
  %gr = call i32 @GetClientRect(ptr %ph, ptr %prc)
  %pwp = getelementptr %struct.Rect, ptr %prc, i64 0, i32 2
  %php = getelementptr %struct.Rect, ptr %prc, i64 0, i32 3
  %pw = load i32, ptr %pwp, align 4
  %ph_i = load i32, ptr %php, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %dc = call ptr @GetDC(ptr null)
  %mok = call i32 @render_measure_toast(ptr %dc, float %s, i32 %dpi, ptr @g_toast_w, i32 %pw, i32 %ph_i, ptr %trc)
  %rdc = call i32 @ReleaseDC(ptr null, ptr %dc)
  %is_mok = icmp ne i32 %mok, 0
  br i1 %is_mok, label %pos, label %do_hide
pos:
  %tl = load i32, ptr %trc, align 4
  %ttp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 1
  %trp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 2
  %tbp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 3
  %tt = load i32, ptr %ttp, align 4
  %tr = load i32, ptr %trp, align 4
  %tb = load i32, ptr %tbp, align 4
  %bw = sub i32 %tr, %tl
  %bh = sub i32 %tb, %tt
  %bw_ok = icmp sgt i32 %bw, 0
  %bh_ok = icmp sgt i32 %bh, 0
  %b_ok = and i1 %bw_ok, %bh_ok
  br i1 %b_ok, label %place_toast, label %do_hide
place_toast:
  store i32 %tl, ptr %pt, align 4
  %ptyp = getelementptr %struct.Point, ptr %pt, i64 0, i32 1
  store i32 %tt, ptr %ptyp, align 4
  %cs = call i32 @ClientToScreen(ptr %ph, ptr %pt)
  %sx = load i32, ptr %pt, align 4
  %sy = load i32, ptr %ptyp, align 4
  %th = call ptr @ensure_overlay_hwnd(ptr @g_toast_hwnd)
  %has_th = icmp ne ptr %th, null
  br i1 %has_th, label %show_w, label %done
show_w:
  %dk = load i32, ptr @g_dark_mode, align 4
  call void @apply_overlay_dwm(ptr %th, i32 %dk, i32 0)
  %sp = call i32 @SetWindowPos(ptr %th, ptr inttoptr (i64 -1 to ptr), i32 %sx, i32 %sy, i32 %bw, i32 %bh, i32 80) ; SWP_NOACTIVATE|SWP_SHOWWINDOW
  %ir = call i32 @InvalidateRect(ptr %th, ptr null, i32 0)
  %uw = call i32 @UpdateWindow(ptr %th)
  br label %done
done:
  ret void
}

define internal void @popup_sync_tip_overlay() noinline nounwind {
entry:
  %prc = alloca %struct.Rect, align 4
  %trc = alloca %struct.Rect, align 4
  %pt = alloca %struct.Point, align 4
  %txt_p = alloca ptr, align 8
  %key_p = alloca ptr, align 8
  %ax_p = alloca float, align 4
  %ay_p = alloca float, align 4
  %ar_p = alloca i32, align 4
  %ab_p = alloca i32, align 4

  %vis = load i32, ptr @g_visible, align 4
  %tip = load i32, ptr @g_tip_ready, align 4
  %mo = load i32, ptr @g_menu_open, align 4
  %v_ok = icmp ne i32 %vis, 0
  %t_ok = icmp ne i32 %tip, 0
  %m_ok = icmp eq i32 %mo, 0
  %vt = and i1 %v_ok, %t_ok
  %show = and i1 %vt, %m_ok
  br i1 %show, label %chk_spec, label %do_hide
chk_spec:
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %lang = call i32 @i18n_current()
  %hov = load i32, ptr @g_hover_id, align 4
  %sp_ok = call i32 @tip_spec_for_id(i32 %hov, i32 %lang, float %s, ptr %txt_p, ptr %key_p, ptr %ax_p, ptr %ay_p, ptr %ar_p, ptr %ab_p)
  %has_sp = icmp ne i32 %sp_ok, 0
  br i1 %has_sp, label %meas, label %do_hide
do_hide:
  %tph0 = load ptr, ptr @g_tip_hwnd, align 8
  %has0 = icmp ne ptr %tph0, null
  br i1 %has0, label %hide_w, label %done
hide_w:
  %hw = call i32 @ShowWindow(ptr %tph0, i32 0)
  br label %done
meas:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_p = icmp ne ptr %ph, null
  br i1 %has_p, label %do_meas, label %done
do_meas:
  store i32 %hov, ptr @g_tip_hover_id, align 4
  %gr = call i32 @GetClientRect(ptr %ph, ptr %prc)
  %pwp = getelementptr %struct.Rect, ptr %prc, i64 0, i32 2
  %php = getelementptr %struct.Rect, ptr %prc, i64 0, i32 3
  %pw = load i32, ptr %pwp, align 4
  %ph_i = load i32, ptr %php, align 4
  %tw_s = load ptr, ptr %txt_p, align 8
  %kw_s = load ptr, ptr %key_p, align 8
  %ax = load float, ptr %ax_p, align 4
  %ay = load float, ptr %ay_p, align 4
  %ar = load i32, ptr %ar_p, align 4
  %ab = load i32, ptr %ab_p, align 4
  %dc = call ptr @GetDC(ptr null)
  call void @render_measure_tooltip(ptr %dc, float %s, i32 %dpi, ptr %tw_s, ptr %kw_s, float %ax, float %ay, i32 %ar, i32 %ab, i32 %pw, i32 %ph_i, ptr %trc)
  %rdc = call i32 @ReleaseDC(ptr null, ptr %dc)
  %tl = load i32, ptr %trc, align 4
  %ttp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 1
  %trp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 2
  %tbp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 3
  %tt = load i32, ptr %ttp, align 4
  %tr = load i32, ptr %trp, align 4
  %tb = load i32, ptr %tbp, align 4
  %bw = sub i32 %tr, %tl
  %bh = sub i32 %tb, %tt
  %bw_ok = icmp sgt i32 %bw, 0
  %bh_ok = icmp sgt i32 %bh, 0
  %b_ok = and i1 %bw_ok, %bh_ok
  br i1 %b_ok, label %place_tip, label %do_hide
place_tip:
  store i32 %tl, ptr %pt, align 4
  %ptyp = getelementptr %struct.Point, ptr %pt, i64 0, i32 1
  store i32 %tt, ptr %ptyp, align 4
  %cs = call i32 @ClientToScreen(ptr %ph, ptr %pt)
  %sx = load i32, ptr %pt, align 4
  %sy = load i32, ptr %ptyp, align 4
  %tph = call ptr @ensure_overlay_hwnd(ptr @g_tip_hwnd)
  %has_tph = icmp ne ptr %tph, null
  br i1 %has_tph, label %show_w, label %done
show_w:
  %dk = load i32, ptr @g_dark_mode, align 4
  call void @apply_overlay_dwm(ptr %tph, i32 %dk, i32 1)
  %sp = call i32 @SetWindowPos(ptr %tph, ptr inttoptr (i64 -1 to ptr), i32 %sx, i32 %sy, i32 %bw, i32 %bh, i32 80) ; SWP_NOACTIVATE|SWP_SHOWWINDOW
  %ir = call i32 @InvalidateRect(ptr %tph, ptr null, i32 0)
  %uw = call i32 @UpdateWindow(ptr %tph)
  br label %done
done:
  ret void
}

define internal void @sync_result_edit_bounds() noinline nounwind {
entry:
  %ed = load ptr, ptr @g_result_edit, align 8
  %has = icmp ne ptr %ed, null
  br i1 %has, label %check_vis, label %done
check_vis:
  %hr = load i32, ptr @g_has_result, align 4
  %ld = load i32, ptr @g_loading, align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %ok1 = icmp ne i32 %hr, 0
  %ok2 = icmp eq i32 %ld, 0
  %ok3 = icmp eq i32 %ev, 0
  %a = and i1 %ok1, %ok2
  %show = and i1 %a, %ok3
  br i1 %show, label %do_show, label %do_hide
do_show:
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %ins = fmul float 8.0, %s
  %r4 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4
  %p0 = getelementptr %struct.RectF, ptr %r4, i64 0, i32 0
  %p1 = getelementptr %struct.RectF, ptr %r4, i64 0, i32 1
  %p2 = getelementptr %struct.RectF, ptr %r4, i64 0, i32 2
  %p3 = getelementptr %struct.RectF, ptr %r4, i64 0, i32 3
  %l0 = load float, ptr %p0, align 4
  %t0 = load float, ptr %p1, align 4
  %r0 = load float, ptr %p2, align 4
  %b0 = load float, ptr %p3, align 4
  %lf = fadd float %l0, %ins
  %tf = fadd float %t0, %ins
  %rf = fsub float %r0, %ins
  %bf = fsub float %b0, %ins
  %li = call i32 @lml_round_f32_to_i32_saturating(float %lf)
  %ti = call i32 @lml_round_f32_to_i32_saturating(float %tf)
  %ri = call i32 @lml_round_f32_to_i32_saturating(float %rf)
  %bi = call i32 @lml_round_f32_to_i32_saturating(float %bf)
  %ew0 = sub i32 %ri, %li
  %eh0 = sub i32 %bi, %ti
  %ew = call i32 @lml_iclamp(i32 %ew0, i32 1, i32 4000)
  %eh = call i32 @lml_iclamp(i32 %eh0, i32 1, i32 4000)
  %f = call ptr @render_get_font(i32 0, i32 %dpi)
  %fi = ptrtoint ptr %f to i64
  %sf = call i64 @SendMessageW(ptr %ed, i32 48, i64 %fi, i64 0)
  %mw = call i32 @MoveWindow(ptr %ed, i32 %li, i32 %ti, i32 %ew, i32 %eh, i32 1)
  %sw = call i32 @ShowWindow(ptr %ed, i32 4) ; SW_SHOWNOACTIVATE
  %ir = call i32 @InvalidateRect(ptr %ed, ptr null, i32 1)
  br label %done
do_hide:
  %hw = call i32 @ShowWindow(ptr %ed, i32 0)
  br label %done
done:
  ret void
}

define internal i32 @popup_hit_test(float %x, float %y) noinline nounwind {
entry:
  %r9 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 9
  %h9 = call i32 @pt_in_rectf(ptr %r9, float %x, float %y)
  %is9 = icmp ne i32 %h9, 0
  br i1 %is9, label %ret8, label %chk_1
ret8:
  ret i32 8 ; grip
chk_1:
  %r1 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1
  %h1 = call i32 @pt_in_rectf(ptr %r1, float %x, float %y)
  %is1 = icmp ne i32 %h1, 0
  br i1 %is1, label %ret1, label %chk_2
ret1:
  ret i32 1 ; settings
chk_2:
  %r2 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2
  %h2 = call i32 @pt_in_rectf(ptr %r2, float %x, float %y)
  %is2 = icmp ne i32 %h2, 0
  br i1 %is2, label %ret2, label %chk_3
ret2:
  ret i32 2 ; close
chk_3:
  %ev = load i32, ptr @g_err_visible, align 4
  %is_err = icmp ne i32 %ev, 0
  br i1 %is_err, label %chk_err_btns, label %chk_trig
chk_trig:
  %r3 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3
  %h3 = call i32 @pt_in_rectf(ptr %r3, float %x, float %y)
  %is3 = icmp ne i32 %h3, 0
  br i1 %is3, label %ret3, label %chk_footer
ret3:
  ret i32 3 ; dropdown trigger
chk_footer:
  %en = call i32 @actions_enabled()
  %is_en = icmp ne i32 %en, 0
  br i1 %is_en, label %chk_4, label %ret0
chk_4:
  %r5 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5
  %h5 = call i32 @pt_in_rectf(ptr %r5, float %x, float %y)
  %is5 = icmp ne i32 %h5, 0
  br i1 %is5, label %ret4, label %chk_5
ret4:
  ret i32 4 ; copy
chk_5:
  %r6 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6
  %h6 = call i32 @pt_in_rectf(ptr %r6, float %x, float %y)
  %is6 = icmp ne i32 %h6, 0
  br i1 %is6, label %ret5, label %ret0
ret5:
  ret i32 5 ; replace
chk_err_btns:
  %r7 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7
  %h7 = call i32 @pt_in_rectf(ptr %r7, float %x, float %y)
  %is7 = icmp ne i32 %h7, 0
  br i1 %is7, label %ret6, label %chk_7
ret6:
  ret i32 6 ; retry
chk_7:
  %r8 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8
  %h8 = call i32 @pt_in_rectf(ptr %r8, float %x, float %y)
  %is8 = icmp ne i32 %h8, 0
  br i1 %is8, label %ret7, label %ret0
ret7:
  ret i32 7 ; open settings
ret0:
  ret i32 0
}

define internal void @popup_activate_control(i32 %id) noinline nounwind {
entry:
  switch i32 %id, label %done [
    i32 1, label %do_settings
    i32 2, label %do_close
    i32 3, label %do_trigger
    i32 4, label %do_copy
    i32 5, label %do_replace
    i32 6, label %do_retry
    i32 7, label %do_settings
  ]
do_settings:
  call void @popup_close_menu()
  call void @app_on_popup_settings()
  ret void
do_close:
  call void @app_on_popup_hide()
  ret void
do_trigger:
  %mo = load i32, ptr @g_menu_open, align 4
  %is_mo = icmp ne i32 %mo, 0
  br i1 %is_mo, label %close_m, label %open_m
close_m:
  call void @popup_close_menu()
  ret void
open_m:
  call void @popup_open_menu()
  ret void
do_copy:
  %en1 = call i32 @actions_enabled()
  %ok1 = icmp ne i32 %en1, 0
  br i1 %ok1, label %c1, label %done
c1:
  call void @app_on_popup_copy()
  ret void
do_replace:
  %en2 = call i32 @actions_enabled()
  %ok2 = icmp ne i32 %en2, 0
  br i1 %ok2, label %c2, label %done
c2:
  call void @app_on_popup_replace()
  ret void
do_retry:
  call void @app_on_popup_retry()
  ret void
done:
  ret void
}

define internal void @popup_advance_focus(i32 %back) nounwind {
entry:
  %ids = alloca [6 x i32], align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %is_err = icmp ne i32 %ev, 0
  ; Always include 1 (settings), 2 (close)
  %p0 = getelementptr [6 x i32], ptr %ids, i64 0, i64 0
  %p1 = getelementptr [6 x i32], ptr %ids, i64 0, i64 1
  store i32 1, ptr %p0, align 4
  store i32 2, ptr %p1, align 4
  br i1 %is_err, label %err_list, label %norm_list
err_list:
  %p2e = getelementptr [6 x i32], ptr %ids, i64 0, i64 2
  store i32 6, ptr %p2e, align 4
  %sos = load i32, ptr @g_err_show_settings, align 4
  %has_os = icmp ne i32 %sos, 0
  br i1 %has_os, label %err_os, label %have_cnt
err_os:
  %p3e = getelementptr [6 x i32], ptr %ids, i64 0, i64 3
  store i32 7, ptr %p3e, align 4
  br label %have_cnt
norm_list:
  %p2n = getelementptr [6 x i32], ptr %ids, i64 0, i64 2
  store i32 3, ptr %p2n, align 4
  %en = call i32 @actions_enabled()
  %has_act = icmp ne i32 %en, 0
  br i1 %has_act, label %norm_act, label %have_cnt
norm_act:
  %p3n = getelementptr [6 x i32], ptr %ids, i64 0, i64 3
  %p4n = getelementptr [6 x i32], ptr %ids, i64 0, i64 4
  store i32 4, ptr %p3n, align 4
  store i32 5, ptr %p4n, align 4
  br label %have_cnt
have_cnt:
  %cnt = phi i32 [ 3, %err_list ], [ 4, %err_os ], [ 3, %norm_list ], [ 5, %norm_act ]
  %cur = load i32, ptr @g_focus_id, align 4
  br label %find
find:
  %i = phi i32 [ 0, %have_cnt ], [ %i1, %fnext ]
  %end = icmp sge i32 %i, %cnt
  br i1 %end, label %not_found, label %fchk
fchk:
  %i64 = zext i32 %i to i64
  %ip = getelementptr [6 x i32], ptr %ids, i64 0, i64 %i64
  %v = load i32, ptr %ip, align 4
  %eq = icmp eq i32 %v, %cur
  br i1 %eq, label %found, label %fnext
fnext:
  %i1 = add i32 %i, 1
  br label %find
not_found:
  %is_b0 = icmp ne i32 %back, 0
  %last = sub i32 %cnt, 1
  %pick0 = select i1 %is_b0, i32 %last, i32 0
  br label %apply
found:
  %is_b1 = icmp ne i32 %back, 0
  %step = select i1 %is_b1, i32 -1, i32 1
  %ni0 = add i32 %i, %step
  %ni1 = add i32 %ni0, %cnt
  %pick1 = srem i32 %ni1, %cnt
  br label %apply
apply:
  %pidx = phi i32 [ %pick0, %not_found ], [ %pick1, %found ]
  %p64 = zext i32 %pidx to i64
  %pp = getelementptr [6 x i32], ptr %ids, i64 0, i64 %p64
  %nid = load i32, ptr %pp, align 4
  store i32 %nid, ptr @g_focus_id, align 4
  call void @invalidate_popup()
  ret void
}

; ============================================================================
; Popup Painting
; ============================================================================

define internal void @popup_paint(ptr %hwnd) nounwind {
entry:
  %ps = alloca [72 x i8], align 8
  %rc = alloca %struct.Rect, align 4
  %canvas = alloca %struct.Canvas, align 8

  %hdc = call ptr @BeginPaint(ptr %hwnd, ptr %ps)
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %rp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %bp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %rp, align 4
  %h = load i32, ptr %bp, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %dark = load i32, ptr @g_dark_mode, align 4
  %lang = call i32 @i18n_current()

  call void @popup_ensure_layout(i32 %w, i32 %h, i32 %dpi)
  %memdc = call ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %canvas)
  %ok_dc = icmp ne ptr %memdc, null
  br i1 %ok_dc, label %draw, label %finish

draw:
  %pal = call ptr @theme_get(i32 %dark)
  %card_rgb = call i32 @theme_rgb(ptr %pal, i32 0)
  %surf_rgb = call i32 @theme_rgb(ptr %pal, i32 1)
  %bdr_rgb = call i32 @theme_rgb(ptr %pal, i32 2)
  %txt_rgb = call i32 @theme_rgb(ptr %pal, i32 3)
  %mut_rgb = call i32 @theme_rgb(ptr %pal, i32 4)
  %act_bg = call i32 @theme_rgb(ptr %pal, i32 20)
  %act_br = call i32 @theme_rgb(ptr %pal, i32 21)
  %act_tx = call i32 @theme_rgb(ptr %pal, i32 22)

  call void @lml_canvas_clear(ptr %canvas, i32 %card_rgb)

  ; --- Header: TabStrip ---
  %r0 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0
  %t0l = load float, ptr %r0, align 4
  %t0t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 1), align 4
  %t0r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 2), align 4
  %t0b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 3), align 4
  %rad8 = fmul float 8.0, %s
  %rad6 = fmul float 6.0, %s
  %rad4 = fmul float 4.0, %s
  %half = fmul float 5.000000e-01, %s
  %tsl = fadd float %t0l, %half
  %tst = fadd float %t0t, %half
  %tsr = fsub float %t0r, %half
  %tsb = fsub float %t0b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %tsl, float %tst, float %tsr, float %tsb, float %rad8, float %s, i32 %bdr_rgb, float 1.0)

  ; Inner active tab
  %p5 = fmul float 5.0, %s
  %itl = fadd float %t0l, %p5
  %itt = fadd float %t0t, %p5
  %itr = fsub float %t0r, %p5
  %itb = fsub float %t0b, %p5
  call void @lml_canvas_fill_rrect(ptr %canvas, float %itl, float %itt, float %itr, float %itb, float %rad4, i32 %act_bg, float 1.0)
  %itsl = fadd float %itl, %half
  %itst = fadd float %itt, %half
  %itsr = fsub float %itr, %half
  %itsb = fsub float %itb, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %itsl, float %itst, float %itsr, float %itsb, float %rad4, float %s, i32 %act_br, float 1.0)

  %p12 = fmul float 1.200000e+01, %s
  %p20 = fmul float 2.000000e+01, %s
  %p6 = fmul float 6.0, %s
  %gxl = fadd float %itl, %p12
  %gxr = fadd float %gxl, %p20
  %gxl_i = call i32 @lml_round_f32_to_i32_saturating(float %gxl)
  %gxr_i = call i32 @lml_round_f32_to_i32_saturating(float %gxr)
  %itt_i = call i32 @lml_round_f32_to_i32_saturating(float %itt)
  %itb_i = call i32 @lml_round_f32_to_i32_saturating(float %itb)
  call void @render_draw_glyph(ptr %memdc, i32 4, i32 %dpi, i16 59585, i32 %gxl_i, i32 %itt_i, i32 %gxr_i, i32 %itb_i, i32 %act_tx) ; 0xE8C1
  %txl = fadd float %gxr, %p6
  %txl_i = call i32 @lml_round_f32_to_i32_saturating(float %txl)
  %itr_i = call i32 @lml_round_f32_to_i32_saturating(float %itr)
  %w_tr = call ptr @ui_str_w(i32 2, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %w_tr, i32 %txl_i, i32 %itt_i, i32 %itr_i, i32 %itb_i, i32 %act_tx, i32 2084)

  ; --- Header: Settings & Close IconButtons ---
  %hov = load i32, ptr @g_hover_id, align 4
  %prs = load i32, ptr @g_press_id, align 4
  %foc = load i32, ptr @g_focus_id, align 4

  %s_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 0), align 4
  %s_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 1), align 4
  %s_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 2), align 4
  %s_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 3), align 4
  %s_hv = icmp eq i32 %hov, 1
  %s_pr = icmp eq i32 %prs, 1
  %s_fc = icmp eq i32 %foc, 1
  %s_hvi = zext i1 %s_hv to i32
  %s_pri = zext i1 %s_pr to i32
  %s_fci = zext i1 %s_fc to i32
  call void @render_draw_icon_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %s_l, float %s_t, float %s_r, float %s_b, i16 59155, i32 %s_hvi, i32 %s_pri, i32 %s_fci) ; 0xE713

  %c_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 0), align 4
  %c_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 1), align 4
  %c_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 2), align 4
  %c_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 3), align 4
  %c_hv = icmp eq i32 %hov, 2
  %c_pr = icmp eq i32 %prs, 2
  %c_fc = icmp eq i32 %foc, 2
  %c_hvi = zext i1 %c_hv to i32
  %c_pri = zext i1 %c_pr to i32
  %c_fci = zext i1 %c_fc to i32
  call void @render_draw_icon_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %c_l, float %c_t, float %c_r, float %c_b, i16 59153, i32 %c_hvi, i32 %c_pri, i32 %c_fci) ; 0xE711

  ; --- DropdownTrigger ---
  %tr_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 0), align 4
  %tr_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 1), align 4
  %tr_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 2), align 4
  %tr_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 3), align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %mo = load i32, ptr @g_menu_open, align 4
  %is_err = icmp ne i32 %ev, 0
  %is_mo = icmp ne i32 %mo, 0
  %t_hv = icmp eq i32 %hov, 3

  br i1 %is_err, label %trig_dis, label %trig_en

trig_dis:
  %dbg = call i32 @theme_rgb(ptr %pal, i32 18)
  %da = call float @theme_a(ptr %pal, i32 18)
  call void @lml_canvas_fill_rrect(ptr %canvas, float %tr_l, float %tr_t, float %tr_r, float %tr_b, float %rad6, i32 %dbg, float %da)
  %ebg = call i32 @lml_color_over(i32 %dbg, float %da, i32 %card_rgb)
  %dt = call i32 @theme_rgb(ptr %pal, i32 19)
  %dta = call float @theme_a(ptr %pal, i32 19)
  %tfg_d = call i32 @lml_color_over(i32 %dt, float %dta, i32 %ebg)
  br label %trig_lbl

trig_en:
  %bg_nh = call i32 @theme_rgb(ptr %pal, i32 6)
  %bg_hv = call i32 @theme_rgb(ptr %pal, i32 7)
  %br_nh = call i32 @theme_rgb(ptr %pal, i32 9)
  %br_hv = call i32 @theme_rgb(ptr %pal, i32 10)
  %tbg0 = select i1 %t_hv, i32 %bg_hv, i32 %bg_nh
  %tbg = select i1 %is_mo, i32 %act_bg, i32 %tbg0
  %tbr0 = select i1 %t_hv, i32 %br_hv, i32 %br_nh
  %tbr = select i1 %is_mo, i32 %act_br, i32 %tbr0
  %tfg_e = select i1 %is_mo, i32 %act_tx, i32 %txt_rgb
  call void @lml_canvas_fill_rrect(ptr %canvas, float %tr_l, float %tr_t, float %tr_r, float %tr_b, float %rad6, i32 %tbg, float 1.0)
  %trl_s = fadd float %tr_l, %half
  %trt_s = fadd float %tr_t, %half
  %trr_s = fsub float %tr_r, %half
  %trb_s = fsub float %tr_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %trl_s, float %trt_s, float %trr_s, float %trb_s, float %rad6, float %s, i32 %tbr, float 1.0)
  br label %trig_lbl

trig_lbl:
  %tfg = phi i32 [ %tfg_d, %trig_dis ], [ %tfg_e, %trig_en ]
  %ttl = fadd float %tr_l, %p12
  %ch_r = fsub float %tr_r, %p12
  %ch_l = fsub float %ch_r, %p20
  %ttr = fsub float %ch_l, %p6
  %ttl_i = call i32 @lml_round_f32_to_i32_saturating(float %ttl)
  %ttr_i = call i32 @lml_round_f32_to_i32_saturating(float %ttr)
  %trt_i = call i32 @lml_round_f32_to_i32_saturating(float %tr_t)
  %trb_i = call i32 @lml_round_f32_to_i32_saturating(float %tr_b)
  %chl_i = call i32 @lml_round_f32_to_i32_saturating(float %ch_l)
  %chr_i = call i32 @lml_round_f32_to_i32_saturating(float %ch_r)
  ; DT_LEFT|DT_VCENTER|DT_SINGLELINE|DT_NOPREFIX|DT_END_ELLIPSIS = 2084 | 32768 = 34852
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr @g_sel_name_w, i32 %ttl_i, i32 %trt_i, i32 %ttr_i, i32 %trb_i, i32 %tfg, i32 34852)
  %chev_cp = select i1 %is_mo, i16 59150, i16 59149 ; chevron-up 0xE70E / chevron-down 0xE70D
  call void @render_draw_glyph(ptr %memdc, i32 6, i32 %dpi, i16 %chev_cp, i32 %chl_i, i32 %trt_i, i32 %chr_i, i32 %trb_i, i32 %tfg)

  %t_fc = icmp eq i32 %foc, 3
  br i1 %t_fc, label %trig_foc, label %after_trig
trig_foc:
  call void @render_draw_focus_ring(ptr %canvas, ptr %pal, float %tr_l, float %tr_t, float %tr_r, float %tr_b, float %s)
  br label %after_trig

after_trig:
  br i1 %is_err, label %draw_error, label %draw_normal

draw_normal:
  ; Result box background + border
  %rb_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 0), align 4
  %rb_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 1), align 4
  %rb_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 2), align 4
  %rb_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 3), align 4
  call void @lml_canvas_fill_rrect(ptr %canvas, float %rb_l, float %rb_t, float %rb_r, float %rb_b, float %rad6, i32 %surf_rgb, float 1.0)
  %rbsl = fadd float %rb_l, %half
  %rbst = fadd float %rb_t, %half
  %rbsr = fsub float %rb_r, %half
  %rbsb = fsub float %rb_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %rbsl, float %rbst, float %rbsr, float %rbsb, float %rad6, float %s, i32 %bdr_rgb, float 1.0)

  ; Placeholder or loading dimmed text + spinner (when EDIT is hidden)
  %ld = load i32, ptr @g_loading, align 4
  %hr = load i32, ptr @g_has_result, align 4
  %is_ld = icmp ne i32 %ld, 0
  br i1 %is_ld, label %draw_loading, label %chk_placeholder

draw_loading:
  %rw_p = load ptr, ptr @g_result_w, align 8
  %has_rw = icmp ne ptr %rw_p, null
  br i1 %has_rw, label %draw_dim_txt, label %chk_spin
draw_dim_txt:
  %dim_rgb = call i32 @lml_color_over(i32 %txt_rgb, float 0x3FC99999A0000000, i32 %surf_rgb) ; 0.2 opacity
  %ins8 = fmul float 8.0, %s
  %dl = fadd float %rb_l, %ins8
  %dt_y = fadd float %rb_t, %ins8
  %dr = fsub float %rb_r, %ins8
  %db = fsub float %rb_b, %ins8
  %dl_i = call i32 @lml_round_f32_to_i32_saturating(float %dl)
  %dt_i = call i32 @lml_round_f32_to_i32_saturating(float %dt_y)
  %dr_i = call i32 @lml_round_f32_to_i32_saturating(float %dr)
  %db_i = call i32 @lml_round_f32_to_i32_saturating(float %db)
  ; DT_LEFT|DT_WORDBREAK|DT_NOPREFIX|DT_EDITCONTROL = 10256
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %rw_p, i32 %dl_i, i32 %dt_i, i32 %dr_i, i32 %db_i, i32 %dim_rgb, i32 10256)
  br label %chk_spin
chk_spin:
  %sp_vis = load i32, ptr @g_show_spinner, align 4
  %do_sp = icmp ne i32 %sp_vis, 0
  br i1 %do_sp, label %draw_sp, label %draw_footer
draw_sp:
  %cx0 = fadd float %rb_l, %rb_r
  %cy0 = fadd float %rb_t, %rb_b
  %scx = fmul float %cx0, 5.000000e-01
  %scy = fmul float %cy0, 5.000000e-01
  %srad = fmul float 1.000000e+01, %s
  %sdot = fmul float 0x40019999A0000000, %s ; 2.2f
  %step = load i32, ptr @g_spin_step, align 4
  %pri_rgb = call i32 @theme_rgb(ptr %pal, i32 14)
  call void @canvas_draw_spinner(ptr %canvas, float %scx, float %scy, float %srad, float %sdot, i32 %step, i32 %pri_rgb)
  br label %draw_footer

chk_placeholder:
  %no_res = icmp eq i32 %hr, 0
  br i1 %no_res, label %draw_ph, label %draw_footer
draw_ph:
  %ph_w = call ptr @msg_static_w(i32 12, i32 %lang) ; Placeholder
  %ins8b = fmul float 8.0, %s
  %pl = fadd float %rb_l, %ins8b
  %pt = fadd float %rb_t, %ins8b
  %pr = fsub float %rb_r, %ins8b
  %pb = fsub float %rb_b, %ins8b
  %pl_i = call i32 @lml_round_f32_to_i32_saturating(float %pl)
  %pt_i = call i32 @lml_round_f32_to_i32_saturating(float %pt)
  %pr_i = call i32 @lml_round_f32_to_i32_saturating(float %pr)
  %pb_i = call i32 @lml_round_f32_to_i32_saturating(float %pb)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %ph_w, i32 %pl_i, i32 %pt_i, i32 %pr_i, i32 %pb_i, i32 %mut_rgb, i32 2064)
  br label %draw_footer

draw_footer:
  %aen = call i32 @actions_enabled()
  ; Copy button (id 4)
  %cp_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 0), align 4
  %cp_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 1), align 4
  %cp_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 2), align 4
  %cp_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 3), align 4
  %cp_hv = icmp eq i32 %hov, 4
  %cp_pr = icmp eq i32 %prs, 4
  %cp_fc = icmp eq i32 %foc, 4
  %cp_hvi = zext i1 %cp_hv to i32
  %cp_pri = zext i1 %cp_pr to i32
  %cp_fci = zext i1 %cp_fc to i32
  %w_cp = call ptr @ui_str_w(i32 9, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %cp_l, float %cp_t, float %cp_r, float %cp_b, ptr %w_cp, i16 59592, i32 0, i32 %aen, i32 %cp_hvi, i32 %cp_pri, i32 %cp_fci) ; 0xE8C8

  ; Replace button (id 5, primary)
  %rp_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 0), align 4
  %rp_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 1), align 4
  %rp_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 2), align 4
  %rp_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 3), align 4
  %rp_hv = icmp eq i32 %hov, 5
  %rp_pr = icmp eq i32 %prs, 5
  %rp_fc = icmp eq i32 %foc, 5
  %rp_hvi = zext i1 %rp_hv to i32
  %rp_pri = zext i1 %rp_pr to i32
  %rp_fci = zext i1 %rp_fc to i32
  %w_rp = call ptr @ui_str_w(i32 11, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %rp_l, float %rp_t, float %rp_r, float %rp_b, ptr %w_rp, i16 59563, i32 1, i32 %aen, i32 %rp_hvi, i32 %rp_pri, i32 %rp_fci) ; 0xE8AB
  br label %overlays

draw_error:
  %pad_i = call i32 @lml_round_f32_to_i32_saturating(float %p12)
  %err_r = sub i32 %w, %pad_i
  %et_h = load i32, ptr @g_err_title_h, align 4
  %em_h = load i32, ptr @g_err_msg_h, align 4

  %eb_t_f = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 1), align 4
  %eb_t_i = call i32 @lml_round_f32_to_i32_saturating(float %eb_t_f)
  %g8_i = call i32 @lml_round_f32_to_i32_saturating(float %rad8)
  %g4_i = call i32 @lml_round_f32_to_i32_saturating(float %rad4)
  %em_b = sub i32 %eb_t_i, %g8_i
  %em_t = sub i32 %em_b, %em_h
  %et_b = sub i32 %em_t, %g4_i
  %et_t = sub i32 %et_b, %et_h
  %et_b2 = add i32 %et_b, 2
  %em_b2 = add i32 %em_b, 2
  ; DT_CENTER|DT_WORDBREAK|DT_NOPREFIX = 2065
  call void @render_draw_text(ptr %memdc, i32 1, i32 %dpi, ptr @g_err_title_w, i32 %pad_i, i32 %et_t, i32 %err_r, i32 %et_b2, i32 %txt_rgb, i32 2065)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr @g_err_msg_w, i32 %pad_i, i32 %em_t, i32 %err_r, i32 %em_b2, i32 %txt_rgb, i32 2065)

  ; Try again button (id 6)
  %ty_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 0), align 4
  %ty_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 1), align 4
  %ty_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 2), align 4
  %ty_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 3), align 4
  %ty_hv = icmp eq i32 %hov, 6
  %ty_pr = icmp eq i32 %prs, 6
  %ty_fc = icmp eq i32 %foc, 6
  %ty_hvi = zext i1 %ty_hv to i32
  %ty_pri = zext i1 %ty_pr to i32
  %ty_fci = zext i1 %ty_fc to i32
  %w_try = call ptr @ui_str_w(i32 7, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %ty_l, float %ty_t, float %ty_r, float %ty_b, ptr %w_try, i16 0, i32 0, i32 1, i32 %ty_hvi, i32 %ty_pri, i32 %ty_fci)

  %sos = load i32, ptr @g_err_show_settings, align 4
  %has_os = icmp ne i32 %sos, 0
  br i1 %has_os, label %draw_os_btn, label %overlays
draw_os_btn:
  %os_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 0), align 4
  %os_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 1), align 4
  %os_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 2), align 4
  %os_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 3), align 4
  %os_hv = icmp eq i32 %hov, 7
  %os_pr = icmp eq i32 %prs, 7
  %os_fc = icmp eq i32 %foc, 7
  %os_hvi = zext i1 %os_hv to i32
  %os_pri = zext i1 %os_pr to i32
  %os_fci = zext i1 %os_fc to i32
  %w_os = call ptr @ui_str_w(i32 8, i32 %lang)
  call void @render_draw_action_button(ptr %memdc, ptr %canvas, ptr %pal, float %s, i32 %dpi, float %os_l, float %os_t, float %os_r, float %os_b, ptr %w_os, i16 0, i32 0, i32 1, i32 %os_hvi, i32 %os_pri, i32 %os_fci)
  br label %overlays

overlays:
  ; ResizeGrip (bottom-right at w - 13*s, h - 13*s)
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %g13 = fmul float 1.300000e+01, %s
  %gx = fsub float %wf, %g13
  %gy = fsub float %hf, %g13
  call void @canvas_draw_resize_grip(ptr %canvas, float %gx, float %gy, float %s, i32 %mut_rgb)
  br label %blit

blit:
  call void @render_end_frame(ptr %hdc, i32 %w, i32 %h)
  br label %finish

finish:
  %ep = call i32 @EndPaint(ptr %hwnd, ptr %ps)
  ret void
}

; ============================================================================
; Subclassed Result EDIT Window Procedure
; ============================================================================

define internal i64 @result_edit_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %sel_s = alloca i32, align 4
  %sel_e = alloca i32, align 4
  switch i32 %msg, label %orig [
    i32 256, label %on_keydown
    i32 258, label %on_char
    i32 513, label %on_mousebtn
    i32 516, label %on_mousebtn
  ]

on_mousebtn:
  call void @popup_close_menu()
  br label %orig

on_keydown:
  switch i64 %wp, label %orig [
    i64 27, label %kd_esc
    i64 32, label %kd_space
    i64 13, label %kd_enter
    i64 9,  label %kd_tab
    i64 65, label %kd_a
    i64 67, label %kd_c
    i64 82, label %kd_r
  ]
kd_esc:
  call void @app_on_popup_hide()
  ret i64 0
kd_space:
  call void @popup_open_menu()
  ret i64 0
kd_enter:
  %en_e = call i32 @actions_enabled()
  %ok_e = icmp ne i32 %en_e, 0
  br i1 %ok_e, label %do_rep, label %ret0
kd_tab:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %sf = call ptr @SetFocus(ptr %ph)
  %sh = call i32 @plat_key_is_down(i32 16)
  call void @popup_advance_focus(i32 %sh)
  ret i64 0
kd_a:
  %ctrl_a = call i32 @plat_key_is_down(i32 17)
  %alt_a = call i32 @plat_key_is_down(i32 18)
  %ca_dn = icmp ne i32 %ctrl_a, 0
  %aa_up = icmp eq i32 %alt_a, 0
  %is_ca = and i1 %ca_dn, %aa_up
  br i1 %is_ca, label %do_sel_all, label %orig
do_sel_all:
  %sa = call i64 @SendMessageW(ptr %hwnd, i32 177, i64 0, i64 -1) ; EM_SETSEL 0,-1
  ret i64 0
kd_c:
  %ctrl_c = call i32 @plat_key_is_down(i32 17)
  %alt_c = call i32 @plat_key_is_down(i32 18)
  %cc_dn = icmp ne i32 %ctrl_c, 0
  %ac_up = icmp eq i32 %alt_c, 0
  %is_cc = and i1 %cc_dn, %ac_up
  br i1 %is_cc, label %chk_sel, label %orig
chk_sel:
  store i32 0, ptr %sel_s, align 4
  store i32 0, ptr %sel_e, align 4
  %ps_i = ptrtoint ptr %sel_s to i64
  %pe_i = ptrtoint ptr %sel_e to i64
  %gs = call i64 @SendMessageW(ptr %hwnd, i32 176, i64 %ps_i, i64 %pe_i) ; EM_GETSEL
  %s0 = load i32, ptr %sel_s, align 4
  %e0 = load i32, ptr %sel_e, align 4
  %empty_sel = icmp eq i32 %s0, %e0
  br i1 %empty_sel, label %do_full_copy, label %orig
do_full_copy:
  %en_c = call i32 @actions_enabled()
  %ok_c = icmp ne i32 %en_c, 0
  br i1 %ok_c, label %call_cp, label %ret0
call_cp:
  call void @app_on_popup_copy()
  ret i64 0
kd_r:
  %ctrl_r = call i32 @plat_key_is_down(i32 17)
  %alt_r = call i32 @plat_key_is_down(i32 18)
  %cr_dn = icmp ne i32 %ctrl_r, 0
  %ar_up = icmp eq i32 %alt_r, 0
  %is_cr = and i1 %cr_dn, %ar_up
  br i1 %is_cr, label %chk_rep, label %orig
chk_rep:
  %en_r = call i32 @actions_enabled()
  %ok_r = icmp ne i32 %en_r, 0
  br i1 %ok_r, label %do_rep, label %ret0
do_rep:
  call void @app_on_popup_replace()
  ret i64 0

on_char:
  %is_sp = icmp eq i64 %wp, 32
  %is_cr2 = icmp eq i64 %wp, 13
  %is_es = icmp eq i64 %wp, 27
  %is_t = icmp eq i64 %wp, 9
  %is_ca_ch = icmp eq i64 %wp, 1
  %is_cr_ch = icmp eq i64 %wp, 18
  %a = or i1 %is_sp, %is_cr2
  %b = or i1 %is_es, %is_t
  %c = or i1 %is_ca_ch, %is_cr_ch
  %ab = or i1 %a, %b
  %swallow = or i1 %ab, %c
  br i1 %swallow, label %ret0, label %orig

ret0:
  ret i64 0
orig:
  %op = load ptr, ptr @g_orig_result_proc, align 8
  %res = call i64 @CallWindowProcW(ptr %op, ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %res
}

; ============================================================================
; Main Popup Window Procedure
; ============================================================================

define internal i32 @is_popup_family_hwnd(ptr %h) nounwind {
  %p = load ptr, ptr @g_popup_hwnd, align 8
  %e = load ptr, ptr @g_result_edit, align 8
  %m = load ptr, ptr @g_menu_hwnd, align 8
  %s = load ptr, ptr @g_search_edit, align 8
  %c1 = icmp eq ptr %h, %p
  %c2 = icmp eq ptr %h, %e
  %c3 = icmp eq ptr %h, %m
  %c4 = icmp eq ptr %h, %s
  %a = or i1 %c1, %c2
  %b = or i1 %c3, %c4
  %any = or i1 %a, %b
  %nz = icmp ne ptr %h, null
  %ok = and i1 %any, %nz
  %r = zext i1 %ok to i32
  ret i32 %r
}

define internal i64 @popup_wnd_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %tme = alloca [24 x i8], align 8
  %rc = alloca %struct.Rect, align 4
  %mrc = alloca %struct.Rect, align 4

  switch i32 %msg, label %def [
    i32 15,  label %on_paint
    i32 20,  label %ret1
    i32 3,   label %on_move
    i32 5,   label %on_size
    i32 36,  label %on_minmax
    i32 132, label %on_nchittest
    i32 32,  label %on_setcursor
    i32 307, label %on_ctlcolor
    i32 312, label %on_ctlcolor
    i32 512, label %on_mousemove
    i32 675, label %on_mouseleave
    i32 513, label %on_lbuttondown
    i32 514, label %on_lbuttonup
    i32 533, label %on_capturechanged
    i32 256, label %on_keydown
    i32 6,   label %on_activate
    i32 275, label %on_timer
    i32 736, label %on_dpichanged
    i32 16,  label %on_close
  ]

on_paint:
  call void @popup_paint(ptr %hwnd)
  ret i64 0

on_move:
  call void @popup_close_menu()
  store i32 0, ptr @g_tip_ready, align 4
  %kt4m = call i32 @KillTimer(ptr %hwnd, i64 4)
  call void @popup_sync_tip_overlay()
  call void @popup_sync_toast_overlay()
  ret i64 0

on_size:
  call void @popup_close_menu()
  %cw_i = and i64 %lp, 65535
  %ch_i = lshr i64 %lp, 16
  %ch_m = and i64 %ch_i, 65535
  %cw = trunc i64 %cw_i to i32
  %ch = trunc i64 %ch_m to i32
  %dpi_s = load i32, ptr @g_dpi, align 4
  call void @popup_ensure_layout(i32 %cw, i32 %ch, i32 %dpi_s)
  call void @sync_result_edit_bounds()
  store i32 0, ptr @g_tip_ready, align 4
  %kt4s = call i32 @KillTimer(ptr %hwnd, i64 4)
  call void @popup_sync_tip_overlay()
  call void @popup_sync_toast_overlay()
  call void @invalidate_popup()
  ret i64 0

on_minmax:
  %mmi = inttoptr i64 %lp to ptr
  %dpi_m = load i32, ptr @g_dpi, align 4
  %sm = call float @scale_from_dpi(i32 %dpi_m)
  %minw_f = fmul float 4.900000e+02, %sm
  %minh_f = fmul float 2.900000e+02, %sm
  %minw = call i32 @lml_round_f32_to_i32_saturating(float %minw_f)
  %minh = call i32 @lml_round_f32_to_i32_saturating(float %minh_f)
  ; MINMAXINFO.ptMinTrackSize @ offset 24 (x: i32, y: i32)
  %px = getelementptr i8, ptr %mmi, i64 24
  %py = getelementptr i8, ptr %mmi, i64 28
  store i32 %minw, ptr %px, align 4
  store i32 %minh, ptr %py, align 4
  ret i64 0

on_nchittest:
  %sx0 = trunc i64 %lp to i16
  %sx = sext i16 %sx0 to i32
  %sy_s = lshr i64 %lp, 16
  %sy0 = trunc i64 %sy_s to i16
  %sy = sext i16 %sy0 to i32
  %gr_nc = call i32 @GetWindowRect(ptr %hwnd, ptr %rc)
  %wl = load i32, ptr %rc, align 4
  %wtp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 1
  %wt = load i32, ptr %wtp, align 4
  %lx = sub i32 %sx, %wl
  %ly = sub i32 %sy, %wt
  %lxf = sitofp i32 %lx to float
  %lyf = sitofp i32 %ly to float
  %r9_nc = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 9
  %in_g = call i32 @pt_in_rectf(ptr %r9_nc, float %lxf, float %lyf)
  %is_g = icmp ne i32 %in_g, 0
  br i1 %is_g, label %ret_br, label %ret_cl
ret_br:
  ret i64 17 ; HTBOTTOMRIGHT
ret_cl:
  ret i64 1 ; HTCLIENT

on_setcursor:
  %ht_i = and i64 %lp, 65535
  %is_htcl = icmp eq i64 %ht_i, 1
  br i1 %is_htcl, label %cur_cl, label %def
cur_cl:
  %hv_c = load i32, ptr @g_hover_id, align 4
  %is_grip = icmp eq i32 %hv_c, 8
  br i1 %is_grip, label %cur_nwse, label %cur_chk_hand
cur_nwse:
  %c_nw = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32642 to ptr))
  %s_nw = call ptr @SetCursor(ptr %c_nw)
  ret i64 1
cur_chk_hand:
  %is_btn = icmp sgt i32 %hv_c, 0
  %cid = select i1 %is_btn, i64 32649, i64 32512 ; IDC_HAND : IDC_ARROW
  %cid_p = inttoptr i64 %cid to ptr
  %c_ar = call ptr @LoadCursorW(ptr null, ptr %cid_p)
  %s_ar = call ptr @SetCursor(ptr %c_ar)
  ret i64 1

on_ctlcolor:
  %edc = inttoptr i64 %wp to ptr
  %dk = load i32, ptr @g_dark_mode, align 4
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

on_mousemove:
  %tr = load i32, ptr @g_tracking_mouse, align 4
  %need_tr = icmp eq i32 %tr, 0
  br i1 %need_tr, label %start_tr, label %do_hover
start_tr:
  store i32 24, ptr %tme, align 4
  %tme4 = getelementptr i8, ptr %tme, i64 4
  store i32 2, ptr %tme4, align 4 ; TME_LEAVE
  %tme8 = getelementptr i8, ptr %tme, i64 8
  store ptr %hwnd, ptr %tme8, align 8
  %tme16 = getelementptr i8, ptr %tme, i64 16
  store i32 0, ptr %tme16, align 4
  %tmr = call i32 @TrackMouseEvent(ptr %tme)
  store i32 1, ptr @g_tracking_mouse, align 4
  br label %do_hover
do_hover:
  %mx0 = trunc i64 %lp to i16
  %mx = sext i16 %mx0 to i32
  %my_s = lshr i64 %lp, 16
  %my0 = trunc i64 %my_s to i16
  %my = sext i16 %my0 to i32
  %mxf = sitofp i32 %mx to float
  %myf = sitofp i32 %my to float
  %nh = call i32 @popup_hit_test(float %mxf, float %myf)
  %oh = load i32, ptr @g_hover_id, align 4
  %chg = icmp ne i32 %nh, %oh
  br i1 %chg, label %upd_hov, label %ret0
upd_hov:
  store i32 %nh, ptr @g_hover_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %kt4 = call i32 @KillTimer(ptr %hwnd, i64 4)
  call void @popup_sync_tip_overlay()
  %has_tip = icmp eq i32 %nh, 1
  %has_t3 = icmp eq i32 %nh, 3
  %has_t4 = icmp eq i32 %nh, 4
  %has_t5 = icmp eq i32 %nh, 5
  %ta = or i1 %has_tip, %has_t3
  %tb = or i1 %has_t4, %has_t5
  %want_t = or i1 %ta, %tb
  br i1 %want_t, label %arm_tip, label %inv_hov
arm_tip:
  %st4 = call i64 @SetTimer(ptr %hwnd, i64 4, i32 500, ptr null)
  br label %inv_hov
inv_hov:
  call void @invalidate_popup()
  ret i64 0

on_mouseleave:
  store i32 0, ptr @g_tracking_mouse, align 4
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %kt4l = call i32 @KillTimer(ptr %hwnd, i64 4)
  call void @popup_sync_tip_overlay()
  call void @invalidate_popup()
  ret i64 0

on_lbuttondown:
  %sf_d = call ptr @SetFocus(ptr %hwnd)
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %kt4d = call i32 @KillTimer(ptr %hwnd, i64 4)
  call void @popup_sync_tip_overlay()
  %dx0 = trunc i64 %lp to i16
  %dx = sext i16 %dx0 to i32
  %dy_s = lshr i64 %lp, 16
  %dy0 = trunc i64 %dy_s to i16
  %dy = sext i16 %dy0 to i32
  %dxf = sitofp i32 %dx to float
  %dyf = sitofp i32 %dy to float
  %hit = call i32 @popup_hit_test(float %dxf, float %dyf)

  ; If language menu is open and user clicked anywhere except trigger, close menu first
  %mo_d = load i32, ptr @g_menu_open, align 4
  %is_mo_d = icmp ne i32 %mo_d, 0
  %not_tr = icmp ne i32 %hit, 3
  %close_first = and i1 %is_mo_d, %not_tr
  br i1 %close_first, label %close_m_click, label %chk_hit
close_m_click:
  call void @popup_close_menu()
  %is_bg_only = icmp eq i32 %hit, 0
  br i1 %is_bg_only, label %ret0, label %chk_hit

chk_hit:
  %is_bg = icmp eq i32 %hit, 0
  br i1 %is_bg, label %start_drag, label %start_press
start_drag:
  %rcp = call i32 @ReleaseCapture()
  %sd = call i64 @SendMessageW(ptr %hwnd, i32 161, i64 2, i64 0) ; WM_NCLBUTTONDOWN HTCAPTION
  ret i64 0
start_press:
  store i32 %hit, ptr @g_press_id, align 4
  %sc = call ptr @SetCapture(ptr %hwnd)
  call void @invalidate_popup()
  ret i64 0

on_lbuttonup:
  %pr_u = load i32, ptr @g_press_id, align 4
  %had_pr = icmp ne i32 %pr_u, 0
  br i1 %had_pr, label %finish_pr, label %ret0
finish_pr:
  store i32 0, ptr @g_press_id, align 4
  %rcu = call i32 @ReleaseCapture()
  %ux0 = trunc i64 %lp to i16
  %ux = sext i16 %ux0 to i32
  %uy_s = lshr i64 %lp, 16
  %uy0 = trunc i64 %uy_s to i16
  %uy = sext i16 %uy0 to i32
  %uxf = sitofp i32 %ux to float
  %uyf = sitofp i32 %uy to float
  %uhit = call i32 @popup_hit_test(float %uxf, float %uyf)
  call void @invalidate_popup()
  %match = icmp eq i32 %uhit, %pr_u
  br i1 %match, label %act_pr, label %ret0
act_pr:
  call void @popup_activate_control(i32 %pr_u)
  ret i64 0

on_capturechanged:
  %pr_cc = load i32, ptr @g_press_id, align 4
  %had_cc = icmp ne i32 %pr_cc, 0
  br i1 %had_cc, label %clr_cc, label %ret0
clr_cc:
  store i32 0, ptr @g_press_id, align 4
  call void @invalidate_popup()
  ret i64 0

on_keydown:
  switch i64 %wp, label %def [
    i64 27, label %pk_esc
    i64 9,  label %pk_tab
    i64 32, label %pk_space
    i64 13, label %pk_enter
    i64 67, label %pk_c
    i64 82, label %pk_r
  ]
pk_esc:
  %mo_e = load i32, ptr @g_menu_open, align 4
  %is_moe = icmp ne i32 %mo_e, 0
  br i1 %is_moe, label %esc_m, label %esc_p
esc_m:
  call void @popup_close_menu()
  ret i64 0
esc_p:
  call void @app_on_popup_hide()
  ret i64 0
pk_tab:
  %sh_p = call i32 @plat_key_is_down(i32 16)
  call void @popup_advance_focus(i32 %sh_p)
  ret i64 0
pk_space:
  %fc_s = load i32, ptr @g_focus_id, align 4
  %has_fcs = icmp ne i32 %fc_s, 0
  br i1 %has_fcs, label %act_fcs, label %open_m_sp
act_fcs:
  call void @popup_activate_control(i32 %fc_s)
  ret i64 0
open_m_sp:
  call void @popup_open_menu()
  ret i64 0
pk_enter:
  %fc_e = load i32, ptr @g_focus_id, align 4
  %has_fce = icmp ne i32 %fc_e, 0
  br i1 %has_fce, label %act_fce, label %ent_rep
act_fce:
  call void @popup_activate_control(i32 %fc_e)
  ret i64 0
ent_rep:
  %en_p = call i32 @actions_enabled()
  %ok_p = icmp ne i32 %en_p, 0
  br i1 %ok_p, label %pk_do_rep, label %ret0
pk_c:
  %cc = call i32 @plat_key_is_down(i32 17)
  %ac_p = call i32 @plat_key_is_down(i32 18)
  %cc_p = icmp ne i32 %cc, 0
  %ac_pu = icmp eq i32 %ac_p, 0
  %icc = and i1 %cc_p, %ac_pu
  br i1 %icc, label %pk_chk_cp, label %def
pk_chk_cp:
  %ecp = call i32 @actions_enabled()
  %ocp = icmp ne i32 %ecp, 0
  br i1 %ocp, label %pk_do_cp, label %ret0
pk_do_cp:
  call void @app_on_popup_copy()
  ret i64 0
pk_r:
  %cr = call i32 @plat_key_is_down(i32 17)
  %ar_p = call i32 @plat_key_is_down(i32 18)
  %cr_p = icmp ne i32 %cr, 0
  %ar_pu = icmp eq i32 %ar_p, 0
  %icr = and i1 %cr_p, %ar_pu
  br i1 %icr, label %pk_chk_rp, label %def
pk_chk_rp:
  %erp = call i32 @actions_enabled()
  %orp = icmp ne i32 %erp, 0
  br i1 %orp, label %pk_do_rep, label %ret0
pk_do_rep:
  call void @app_on_popup_replace()
  ret i64 0

on_activate:
  %act_lo = and i64 %wp, 65535
  %inact = icmp eq i64 %act_lo, 0
  br i1 %inact, label %arm_close, label %cancel_close
arm_close:
  %st5 = call i64 @SetTimer(ptr %hwnd, i64 5, i32 50, ptr null)
  ret i64 0
cancel_close:
  %kt5 = call i32 @KillTimer(ptr %hwnd, i64 5)
  ret i64 0

on_timer:
  switch i64 %wp, label %ret0 [
    i64 1, label %tm_spin_delay
    i64 2, label %tm_spin_tick
    i64 3, label %tm_toast
    i64 4, label %tm_tip
    i64 5, label %tm_lost_focus
    i64 6, label %tm_outside_click
  ]
tm_spin_delay:
  %k1 = call i32 @KillTimer(ptr %hwnd, i64 1)
  %ld_t = load i32, ptr @g_loading, align 4
  %still_ld = icmp ne i32 %ld_t, 0
  br i1 %still_ld, label %start_sp, label %ret0
start_sp:
  store i32 1, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_spin_step, align 4
  %s2 = call i64 @SetTimer(ptr %hwnd, i64 2, i32 90, ptr null)
  call void @invalidate_popup()
  ret i64 0
tm_spin_tick:
  %stp0 = load i32, ptr @g_spin_step, align 4
  %stp1 = add i32 %stp0, 1
  %stp2 = and i32 %stp1, 7
  store i32 %stp2, ptr @g_spin_step, align 4
  call void @invalidate_popup()
  ret i64 0
tm_toast:
  %k3 = call i32 @KillTimer(ptr %hwnd, i64 3)
  store i16 0, ptr @g_toast_w, align 2
  call void @popup_sync_toast_overlay()
  ret i64 0
tm_tip:
  %k4 = call i32 @KillTimer(ptr %hwnd, i64 4)
  store i32 1, ptr @g_tip_ready, align 4
  call void @popup_sync_tip_overlay()
  ret i64 0
tm_lost_focus:
  %k5 = call i32 @KillTimer(ptr %hwnd, i64 5)
  %vis5 = load i32, ptr @g_visible, align 4
  %is_v5 = icmp ne i32 %vis5, 0
  br i1 %is_v5, label %chk_fg, label %ret0
chk_fg:
  %fg = call ptr @GetForegroundWindow()
  %in_fam = call i32 @is_popup_family_hwnd(ptr %fg)
  %still_ours = icmp ne i32 %in_fam, 0
  br i1 %still_ours, label %ret0, label %do_hide_inact
do_hide_inact:
  call void @app_on_popup_hide()
  ret i64 0
tm_outside_click:
  %vis6 = load i32, ptr @g_visible, align 4
  %is_v6 = icmp ne i32 %vis6, 0
  br i1 %is_v6, label %poll_btn, label %ret0
poll_btn:
  %dn = call i32 @plat_left_button_down()
  %was = load i32, ptr @g_was_lbtn_down, align 4
  store i32 %dn, ptr @g_was_lbtn_down, align 4
  %pressed_now = icmp ne i32 %dn, 0
  %was_up = icmp eq i32 %was, 0
  %edge = and i1 %pressed_now, %was_up
  br i1 %edge, label %chk_out_rects, label %ret0
chk_out_rects:
  %gp = call i32 @GetWindowRect(ptr %hwnd, ptr %rc)
  %pl = load i32, ptr %rc, align 4
  %pt0p = getelementptr %struct.Rect, ptr %rc, i64 0, i32 1
  %prp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %pbp = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %pt0 = load i32, ptr %pt0p, align 4
  %pr = load i32, ptr %prp, align 4
  %pb = load i32, ptr %pbp, align 4
  %in_p = call i32 @plat_cursor_is_in_rect(i32 %pl, i32 %pt0, i32 %pr, i32 %pb)
  %is_inp = icmp ne i32 %in_p, 0
  br i1 %is_inp, label %ret0, label %chk_m_rect
chk_m_rect:
  %mo6 = load i32, ptr @g_menu_open, align 4
  %has_m6 = icmp ne i32 %mo6, 0
  br i1 %has_m6, label %chk_m_in, label %do_hide_out
chk_m_in:
  %mh6 = load ptr, ptr @g_menu_hwnd, align 8
  %gm = call i32 @GetWindowRect(ptr %mh6, ptr %mrc)
  %ml = load i32, ptr %mrc, align 4
  %mtp = getelementptr %struct.Rect, ptr %mrc, i64 0, i32 1
  %mrp = getelementptr %struct.Rect, ptr %mrc, i64 0, i32 2
  %mbp = getelementptr %struct.Rect, ptr %mrc, i64 0, i32 3
  %mt = load i32, ptr %mtp, align 4
  %mr = load i32, ptr %mrp, align 4
  %mb = load i32, ptr %mbp, align 4
  %in_m = call i32 @plat_cursor_is_in_rect(i32 %ml, i32 %mt, i32 %mr, i32 %mb)
  %is_inm = icmp ne i32 %in_m, 0
  br i1 %is_inm, label %ret0, label %do_hide_out
do_hide_out:
  call void @app_on_popup_hide()
  ret i64 0

on_dpichanged:
  call void @popup_close_menu()
  %ndpi_i = and i64 %wp, 65535
  %ndpi = trunc i64 %ndpi_i to i32
  store i32 %ndpi, ptr @g_dpi, align 4
  %in_sh = load i32, ptr @g_in_show, align 4
  %is_in_sh = icmp ne i32 %in_sh, 0
  br i1 %is_in_sh, label %ret0, label %dpi_apply
dpi_apply:
  %sug = inttoptr i64 %lp to ptr
  %sl = load i32, ptr %sug, align 4
  %stp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 1
  %srp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 2
  %sbp = getelementptr %struct.Rect, ptr %sug, i64 0, i32 3
  %st = load i32, ptr %stp, align 4
  %sr = load i32, ptr %srp, align 4
  %sb = load i32, ptr %sbp, align 4
  %sw = sub i32 %sr, %sl
  %sh = sub i32 %sb, %st
  %sp = call i32 @SetWindowPos(ptr %hwnd, ptr null, i32 %sl, i32 %st, i32 %sw, i32 %sh, i32 20) ; SWP_NOZORDER|SWP_NOACTIVATE
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @popup_sync_toast_overlay()
  call void @popup_sync_tip_overlay()
  call void @invalidate_popup()
  ret i64 0

on_close:
  call void @app_on_popup_hide()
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
; Language Picker Floating Menu (DeepLPopupLangMenu)
; ============================================================================

define internal void @menu_rebuild_rows() noinline nounwind {
entry:
  call void @state_filter_languages(ptr @g_search_w, ptr @g_rec_idxs, ptr @g_rec_cnt, ptr @g_all_idxs, ptr @g_all_cnt)
  %rc = load i32, ptr @g_rec_cnt, align 4
  %ac = load i32, ptr @g_all_cnt, align 4
  %has_rec = icmp sgt i32 %rc, 0
  br i1 %has_rec, label %add_rec_hdr, label %chk_all

add_rec_hdr:
  %r0k = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 0, i32 0
  %r0i = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 0, i32 1
  store i32 0, ptr %r0k, align 4
  store i32 0, ptr %r0i, align 4 ; Suggested header
  br label %rec_loop
rec_loop:
  %ri = phi i32 [ 0, %add_rec_hdr ], [ %ri1, %rec_loop ]
  %out_r = phi i32 [ 1, %add_rec_hdr ], [ %out_r1, %rec_loop ]
  %ri64 = zext i32 %ri to i64
  %ip = getelementptr [16 x i32], ptr @g_rec_idxs, i64 0, i64 %ri64
  %lidx = load i32, ptr %ip, align 4
  %o64 = zext i32 %out_r to i64
  %rk = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %o64, i32 0
  %rv = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %o64, i32 1
  store i32 1, ptr %rk, align 4
  store i32 %lidx, ptr %rv, align 4
  %ri1 = add i32 %ri, 1
  %out_r1 = add i32 %out_r, 1
  %rmore = icmp slt i32 %ri1, %rc
  br i1 %rmore, label %rec_loop, label %chk_all

chk_all:
  %cur_n = phi i32 [ 0, %entry ], [ %out_r1, %rec_loop ]
  %has_all = icmp sgt i32 %ac, 0
  br i1 %has_all, label %add_all_hdr, label %done_rows

add_all_hdr:
  %ah64 = zext i32 %cur_n to i64
  %ahk = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %ah64, i32 0
  %ahv = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %ah64, i32 1
  store i32 0, ptr %ahk, align 4
  store i32 1, ptr %ahv, align 4 ; All header
  %cur_n1 = add i32 %cur_n, 1
  br label %all_loop
all_loop:
  %ai = phi i32 [ 0, %add_all_hdr ], [ %ai1, %all_loop ]
  %out_a = phi i32 [ %cur_n1, %add_all_hdr ], [ %out_a1, %all_loop ]
  %ai64 = zext i32 %ai to i64
  %aip = getelementptr [256 x i32], ptr @g_all_idxs, i64 0, i64 %ai64
  %alidx = load i32, ptr %aip, align 4
  %oa64 = zext i32 %out_a to i64
  %ak = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %oa64, i32 0
  %av = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %oa64, i32 1
  store i32 1, ptr %ak, align 4
  store i32 %alidx, ptr %av, align 4
  %ai1 = add i32 %ai, 1
  %out_a1 = add i32 %out_a, 1
  %amore = icmp slt i32 %ai1, %ac
  br i1 %amore, label %all_loop, label %done_rows

done_rows:
  %tot = phi i32 [ %cur_n, %chk_all ], [ %out_a1, %all_loop ]
  store i32 %tot, ptr @g_row_cnt, align 4
  store float 0.0, ptr @g_menu_scroll, align 4
  store i32 -1, ptr @g_menu_hover_row, align 4
  store i32 -1, ptr @g_menu_focus_row, align 4
  ret void
}

define internal float @menu_content_h_px(float %s) nounwind {
  %rc = load i32, ptr @g_row_cnt, align 4
  %rcf = sitofp i32 %rc to float
  %rh = fmul float 3.200000e+01, %s
  %rows_h = fmul float %rcf, %rh
  %pad_b = fmul float 8.0, %s
  %tot = fadd float %rows_h, %pad_b
  ret float %tot
}

define internal void @menu_position_and_size() noinline nounwind {
entry:
  %pt = alloca %struct.Point, align 4
  %wa = alloca %struct.WorkArea, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %mh = load ptr, ptr @g_menu_hwnd, align 8
  %se = load ptr, ptr @g_search_edit, align 8
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)

  %tr_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 0), align 4
  %tr_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 2), align 4
  %tr_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 3), align 4
  %tr_w = fsub float %tr_r, %tr_l

  %off2 = fmul float 2.0, %s
  %off6 = fmul float 6.0, %s
  %lx_f = fsub float %tr_l, %off2
  %ly_f = fadd float %tr_b, %off6
  %lx = call i32 @lml_round_f32_to_i32_saturating(float %lx_f)
  %ly = call i32 @lml_round_f32_to_i32_saturating(float %ly_f)
  store i32 %lx, ptr %pt, align 4
  %pty = getelementptr %struct.Point, ptr %pt, i64 0, i32 1
  store i32 %ly, ptr %pty, align 4
  %cs = call i32 @ClientToScreen(ptr %ph, ptr %pt)
  %sx = load i32, ptr %pt, align 4
  %sy = load i32, ptr %pty, align 4

  ; Width = max(trigger_w + 4*s, 260*s)
  %w_tr = fadd float %tr_w, %off2
  %w_tr2 = fadd float %w_tr, %off2
  %w_min = fmul float 2.600000e+02, %s
  %mw_f = call float @lml_fmax(float %w_tr2, float %w_min)
  %mw = call i32 @lml_round_f32_to_i32_saturating(float %mw_f)

  ; Height = min(450*s, (14 + 48)*s + content_h)
  %ch = call float @menu_content_h_px(float %s)
  %hdr_h = fmul float 6.200000e+01, %s
  %mh_tot = fadd float %hdr_h, %ch
  %mh_cap = fmul float 4.500000e+02, %s
  %mh_min = fmul float 9.400000e+01, %s
  %mh_f0 = call float @lml_fmin(float %mh_tot, float %mh_cap)
  %mh_f = call float @lml_fmax(float %mh_f0, float %mh_min)
  %mh_i = call i32 @lml_round_f32_to_i32_saturating(float %mh_f)

  ; Clamp into monitor work area
  call void @plat_work_area_for_point(i32 %sx, i32 %sy, ptr %wa)
  %wal = load i32, ptr %wa, align 4
  %watp = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 1
  %warp = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 2
  %wabp = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 3
  %wat = load i32, ptr %watp, align 4
  %war = load i32, ptr %warp, align 4
  %wab = load i32, ptr %wabp, align 4
  %wa_h = sub i32 %wab, %wat
  %mh_cl = call i32 @lml_iclamp(i32 %mh_i, i32 60, i32 %wa_h)
  %fx = call i32 @place_shift_into(i32 %sx, i32 %wal, i32 %war, i32 %mw)
  %fy = call i32 @place_shift_into(i32 %sy, i32 %wat, i32 %wab, i32 %mh_cl)

  ; SWP_NOACTIVATE = 16, HWND_TOPMOST = -1
  %sp = call i32 @SetWindowPos(ptr %mh, ptr inttoptr (i64 -1 to ptr), i32 %fx, i32 %fy, i32 %mw, i32 %mh_cl, i32 16)

  ; Position search EDIT inside search box (outer pad 11*s left/right, top 15*s, height 32*s; icon on left 26*s)
  %ed_l_f = fmul float 3.600000e+01, %s
  %ed_t_f = fmul float 2.100000e+01, %s
  %ed_r_pad = fmul float 1.800000e+01, %s
  %ed_h_f = fmul float 2.000000e+01, %s
  %ed_l = call i32 @lml_round_f32_to_i32_saturating(float %ed_l_f)
  %ed_t = call i32 @lml_round_f32_to_i32_saturating(float %ed_t_f)
  %ed_rp = call i32 @lml_round_f32_to_i32_saturating(float %ed_r_pad)
  %ed_h = call i32 @lml_round_f32_to_i32_saturating(float %ed_h_f)
  %ed_w0 = sub i32 %mw, %ed_l
  %ed_w1 = sub i32 %ed_w0, %ed_rp
  %ed_w = call i32 @lml_iclamp(i32 %ed_w1, i32 20, i32 2000)
  %f0 = call ptr @render_get_font(i32 0, i32 %dpi)
  %fi = ptrtoint ptr %f0 to i64
  %sf = call i64 @SendMessageW(ptr %se, i32 48, i64 %fi, i64 0)
  %mw_e = call i32 @MoveWindow(ptr %se, i32 %ed_l, i32 %ed_t, i32 %ed_w, i32 %ed_h, i32 1)
  ret void
}

define internal void @menu_pick_row(i32 %row_idx) nounwind {
entry:
  %code_copy = alloca [16 x i8], align 1
  %rc = load i32, ptr @g_row_cnt, align 4
  %ok1 = icmp sge i32 %row_idx, 0
  %ok2 = icmp slt i32 %row_idx, %rc
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %chk_kind, label %done
chk_kind:
  %i64 = zext i32 %row_idx to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 0
  %vp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 1
  %k = load i32, ptr %kp, align 4
  %is_lang = icmp eq i32 %k, 1
  br i1 %is_lang, label %pick, label %done
pick:
  %lidx = load i32, ptr %vp, align 4
  %l64 = zext i32 %lidx to i64
  %code_p = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i64 0, i64 %l64, i32 0
  %c = call i32 @lml_str_copy(ptr %code_copy, i32 16, ptr %code_p)
  call void @popup_close_menu()
  call void @app_on_popup_language_selected(ptr %code_copy)
  br label %done
done:
  ret void
}

define internal void @menu_pick_focused_or_first() noinline nounwind {
entry:
  %fr = load i32, ptr @g_menu_focus_row, align 4
  %has_f = icmp sge i32 %fr, 0
  br i1 %has_f, label %pick_f, label %find_first
pick_f:
  call void @menu_pick_row(i32 %fr)
  ret void
find_first:
  %rc = load i32, ptr @g_row_cnt, align 4
  br label %loop
loop:
  %i = phi i32 [ 0, %find_first ], [ %i1, %next ]
  %end = icmp sge i32 %i, %rc
  br i1 %end, label %done, label %chk
chk:
  %i64 = zext i32 %i to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 0
  %k = load i32, ptr %kp, align 4
  %is_l = icmp eq i32 %k, 1
  br i1 %is_l, label %found, label %next
found:
  call void @menu_pick_row(i32 %i)
  ret void
next:
  %i1 = add i32 %i, 1
  br label %loop
done:
  ret void
}

define internal void @menu_step_focus(i32 %delta) noinline nounwind {
entry:
  %mrc = alloca %struct.Rect, align 4
  %rc = load i32, ptr @g_row_cnt, align 4
  %empty = icmp sle i32 %rc, 0
  br i1 %empty, label %done, label %prep
prep:
  %cur = load i32, ptr @g_menu_focus_row, align 4
  %is_dn = icmp sgt i32 %delta, 0
  %unset = icmp slt i32 %cur, 0
  %start_u = select i1 %is_dn, i32 -1, i32 %rc
  %base = select i1 %unset, i32 %start_u, i32 %cur
  br label %loop
loop:
  %pos = phi i32 [ %base, %prep ], [ %npos, %next ]
  %tries = phi i32 [ 0, %prep ], [ %t1, %next ]
  %npos0 = add i32 %pos, %delta
  %npos1 = add i32 %npos0, %rc
  %npos = srem i32 %npos1, %rc
  %n64 = zext i32 %npos to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %n64, i32 0
  %k = load i32, ptr %kp, align 4
  %is_l = icmp eq i32 %k, 1
  br i1 %is_l, label %apply, label %next
next:
  %t1 = add i32 %tries, 1
  %more = icmp slt i32 %t1, %rc
  br i1 %more, label %loop, label %done
apply:
  store i32 %npos, ptr @g_menu_focus_row, align 4
  ; Ensure row is scrolled into view
  %mh = load ptr, ptr @g_menu_hwnd, align 8
  %gr = call i32 @GetClientRect(ptr %mh, ptr %mrc)
  %hp_m = getelementptr %struct.Rect, ptr %mrc, i64 0, i32 3
  %h = load i32, ptr %hp_m, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %list_t = fmul float 5.500000e+01, %s
  %hf = sitofp i32 %h to float
  %pad_b = fmul float 7.0, %s
  %list_b = fsub float %hf, %pad_b
  %view_h = fsub float %list_b, %list_t
  %rh = fmul float 3.200000e+01, %s
  %nf = sitofp i32 %npos to float
  %ry = fmul float %nf, %rh
  %ryb = fadd float %ry, %rh
  %sc0 = load float, ptr @g_menu_scroll, align 4
  %above = fcmp olt float %ry, %sc0
  %sc1 = select i1 %above, float %ry, float %sc0
  %vis_b = fadd float %sc1, %view_h
  %below = fcmp ogt float %ryb, %vis_b
  %sc_b = fsub float %ryb, %view_h
  %sc2 = select i1 %below, float %sc_b, float %sc1
  %ch = call float @menu_content_h_px(float %s)
  %max_sc0 = fsub float %ch, %view_h
  %max_sc = call float @lml_fmax(float %max_sc0, float 0.0)
  %sc_cl = call float @lml_fclamp(float %sc2, float 0.0, float %max_sc)
  store float %sc_cl, ptr @g_menu_scroll, align 4
  call void @invalidate_menu()
  br label %done
done:
  ret void
}

; Subclassed search EDIT: supports native Korean IME + placeholder + Esc/Enter/Up/Down/Ctrl+A
define internal i64 @search_edit_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  switch i32 %msg, label %orig [
    i32 256, label %sk_down
    i32 258, label %sk_char
    i32 15,  label %sk_paint
  ]
sk_down:
  switch i64 %wp, label %orig [
    i64 27, label %sk_esc
    i64 13, label %sk_enter
    i64 9,  label %ret0
    i64 38, label %sk_up
    i64 40, label %sk_dn
    i64 65, label %sk_a
  ]
sk_esc:
  call void @popup_close_menu()
  ret i64 0
sk_enter:
  call void @menu_pick_focused_or_first()
  ret i64 0
sk_up:
  call void @menu_step_focus(i32 -1)
  ret i64 0
sk_dn:
  call void @menu_step_focus(i32 1)
  ret i64 0
sk_a:
  %ctrl_sa = call i32 @plat_key_is_down(i32 17)
  %alt_sa = call i32 @plat_key_is_down(i32 18)
  %csa_dn = icmp ne i32 %ctrl_sa, 0
  %asa_up = icmp eq i32 %alt_sa, 0
  %is_csa = and i1 %csa_dn, %asa_up
  br i1 %is_csa, label %sk_sel_all, label %orig
sk_sel_all:
  %ssa = call i64 @SendMessageW(ptr %hwnd, i32 177, i64 0, i64 -1) ; EM_SETSEL 0,-1
  ret i64 0
sk_char:
  %is_es = icmp eq i64 %wp, 27
  %is_cr = icmp eq i64 %wp, 13
  %is_tb = icmp eq i64 %wp, 9
  %is_ca = icmp eq i64 %wp, 1
  %sw0 = or i1 %is_es, %is_cr
  %sw1 = or i1 %is_tb, %is_ca
  %sw = or i1 %sw0, %sw1
  br i1 %sw, label %ret0, label %orig
sk_paint:
  %op1 = load ptr, ptr @g_orig_search_proc, align 8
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
  %dpi = load i32, ptr @g_dpi, align 4
  %f = call ptr @render_get_font(i32 0, i32 %dpi)
  %old = call ptr @SelectObject(ptr %dc, ptr %f)
  %bm = call i32 @SetBkMode(ptr %dc, i32 1)
  %dk = load i32, ptr @g_dark_mode, align 4
  %is_dk = icmp ne i32 %dk, 0
  %mut_rgb = select i1 %is_dk, i32 13027014, i32 7303023 ; #c6c6c6 vs #6f6f6f
  %cr = call i32 @lml_color_to_colorref(i32 %mut_rgb)
  %tc = call i32 @SetTextColor(ptr %dc, i32 %cr)
  %lang = call i32 @i18n_current()
  %ph_w = call ptr @ui_str_w(i32 1, i32 %lang) ; "Search languages"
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
  %op = load ptr, ptr @g_orig_search_proc, align 8
  %res = call i64 @CallWindowProcW(ptr %op, ptr %hwnd, i32 %msg, i64 %wp, i64 %lp)
  ret i64 %res
}

define internal void @menu_paint(ptr %hwnd) nounwind {
entry:
  %ps = alloca [72 x i8], align 8
  %rc = alloca %struct.Rect, align 4
  %canvas = alloca %struct.Canvas, align 8

  %hdc = call ptr @BeginPaint(ptr %hwnd, ptr %ps)
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %wp_p = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp_p = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp_p, align 4
  %h = load i32, ptr %hp_p, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %dark = load i32, ptr @g_dark_mode, align 4
  %lang = call i32 @i18n_current()

  %memdc = call ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %canvas)
  %ok_dc = icmp ne ptr %memdc, null
  br i1 %ok_dc, label %draw, label %finish

draw:
  %pal = call ptr @theme_get(i32 %dark)
  %surf = call i32 @theme_rgb(ptr %pal, i32 1)
  %txt = call i32 @theme_rgb(ptr %pal, i32 3)
  %mut = call i32 @theme_rgb(ptr %pal, i32 4)
  %act_bg = call i32 @theme_rgb(ptr %pal, i32 20)
  %act_br = call i32 @theme_rgb(ptr %pal, i32 21)
  %hov_bg = call i32 @theme_rgb(ptr %pal, i32 23)
  %bdr = call i32 @theme_rgb(ptr %pal, i32 2)

  call void @lml_canvas_clear(ptr %canvas, i32 %surf)
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float

  ; SearchBox rounded frame (l=11*s, t=15*s, r=w-11*s, b=47*s)
  %sb_l = fmul float 1.100000e+01, %s
  %sb_t = fmul float 1.500000e+01, %s
  %sb_r = fsub float %wf, %sb_l
  %sb_b = fmul float 4.700000e+01, %s
  %rad6 = fmul float 6.0, %s
  %half = fmul float 5.000000e-01, %s
  %foc_w = call ptr @GetFocus()
  %se_w = load ptr, ptr @g_search_edit, align 8
  %se_foc = icmp eq ptr %foc_w, %se_w
  %sb_bdr = select i1 %se_foc, i32 %act_br, i32 %bdr
  %sbsl = fadd float %sb_l, %half
  %sbst = fadd float %sb_t, %half
  %sbsr = fsub float %sb_r, %half
  %sbsb = fsub float %sb_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %sbsl, float %sbst, float %sbsr, float %sbsb, float %rad6, float %s, i32 %sb_bdr, float 1.0)

  ; Leading search icon (0xE721 = 59169)
  %ic_l_f = fmul float 1.500000e+01, %s
  %ic_r_f = fmul float 3.500000e+01, %s
  %ic_l = call i32 @lml_round_f32_to_i32_saturating(float %ic_l_f)
  %ic_r = call i32 @lml_round_f32_to_i32_saturating(float %ic_r_f)
  %sbt_i = call i32 @lml_round_f32_to_i32_saturating(float %sb_t)
  %sbb_i = call i32 @lml_round_f32_to_i32_saturating(float %sb_b)
  call void @render_draw_glyph(ptr %memdc, i32 5, i32 %dpi, i16 59169, i32 %ic_l, i32 %sbt_i, i32 %ic_r, i32 %sbb_i, i32 %mut)

  ; Scrollable rows viewport: y in [55*s, h - 7*s]
  %list_t = fmul float 5.500000e+01, %s
  %pad_b = fmul float 7.0, %s
  %list_b = fsub float %hf, %pad_b
  %lt_i = call i32 @lml_round_f32_to_i32_saturating(float %list_t)
  %lb_i = call i32 @lml_round_f32_to_i32_saturating(float %list_b)
  call void @lml_canvas_set_clip(ptr %canvas, i32 0, i32 %lt_i, i32 %w, i32 %lb_i)
  %saved_dc = call i32 @SaveDC(ptr %memdc)
  %icr = call i32 @IntersectClipRect(ptr %memdc, i32 0, i32 %lt_i, i32 %w, i32 %lb_i)

  %rh = fmul float 3.200000e+01, %s
  %sc = load float, ptr @g_menu_scroll, align 4
  %rcnt = load i32, ptr @g_row_cnt, align 4
  %hrow = load i32, ptr @g_menu_hover_row, align 4
  %frow = load i32, ptr @g_menu_focus_row, align 4

  %first_f = fdiv float %sc, %rh
  %first_i = fptosi float %first_f to i32
  %first = call i32 @lml_iclamp(i32 %first_i, i32 0, i32 %rcnt)
  %has_rows = icmp slt i32 %first, %rcnt
  br i1 %has_rows, label %row_loop, label %after_rows

row_loop:
  %i = phi i32 [ %first, %draw ], [ %i1, %row_next ]
  %if = sitofp i32 %i to float
  %ry0 = fmul float %if, %rh
  %ry1 = fsub float %ry0, %sc
  %rt = fadd float %list_t, %ry1
  %rb = fadd float %rt, %rh
  %past_bot = fcmp oge float %rt, %list_b
  br i1 %past_bot, label %after_rows, label %chk_top
chk_top:
  %skip_top = fcmp ole float %rb, %list_t
  br i1 %skip_top, label %row_next, label %row_draw

row_draw:
  %i64 = zext i32 %i to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 0
  %vp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 1
  %k = load i32, ptr %kp, align 4
  %v = load i32, ptr %vp, align 4
  %rt_i = call i32 @lml_round_f32_to_i32_saturating(float %rt)
  %rb_i = call i32 @lml_round_f32_to_i32_saturating(float %rb)
  %is_hdr = icmp eq i32 %k, 0
  br i1 %is_hdr, label %draw_hdr, label %draw_item

draw_hdr:
  %hl_f = fmul float 1.500000e+01, %s
  %hr_f = fsub float %wf, %hl_f
  %hl = call i32 @lml_round_f32_to_i32_saturating(float %hl_f)
  %hr = call i32 @lml_round_f32_to_i32_saturating(float %hr_f)
  %is_sug = icmp eq i32 %v, 0
  %uid = select i1 %is_sug, i32 13, i32 14
  %hw = call ptr @ui_str_w(i32 %uid, i32 %lang)
  call void @render_draw_text(ptr %memdc, i32 2, i32 %dpi, ptr %hw, i32 %hl, i32 %rt_i, i32 %hr, i32 %rb_i, i32 %mut, i32 2084)
  br label %row_next

draw_item:
  %v64 = zext i32 %v to i64
  %code_p = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i64 0, i64 %v64, i32 0
  %disp_p = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i64 0, i64 %v64, i32 2
  %eq_sel = call i32 @lml_str_eq_ascii_icase(ptr %code_p, ptr @g_sel_code)
  %is_sel = icmp ne i32 %eq_sel, 0
  %is_hv = icmp eq i32 %i, %hrow
  %is_fc = icmp eq i32 %i, %frow
  %is_hi = or i1 %is_hv, %is_fc

  %bg_l = fmul float 1.100000e+01, %s
  %bg_rp = fmul float 1.400000e+01, %s
  %bg_r = fsub float %wf, %bg_rp
  br i1 %is_sel, label %fill_sel, label %chk_hi
fill_sel:
  call void @lml_canvas_fill_rect(ptr %canvas, float %bg_l, float %rt, float %bg_r, float %rb, i32 %act_bg, float 1.0)
  br label %item_txt
chk_hi:
  br i1 %is_hi, label %fill_hi, label %item_txt
fill_hi:
  call void @lml_canvas_fill_rect(ptr %canvas, float %bg_l, float %rt, float %bg_r, float %rb, i32 %hov_bg, float 1.0)
  br label %item_txt

item_txt:
  br i1 %is_sel, label %draw_chk, label %draw_name
draw_chk:
  %ck_l_f = fmul float 2.000000e+01, %s
  %ck_r_f = fmul float 3.800000e+01, %s
  %ck_l = call i32 @lml_round_f32_to_i32_saturating(float %ck_l_f)
  %ck_r = call i32 @lml_round_f32_to_i32_saturating(float %ck_r_f)
  call void @render_draw_glyph(ptr %memdc, i32 5, i32 %dpi, i16 59198, i32 %ck_l, i32 %rt_i, i32 %ck_r, i32 %rb_i, i32 %txt) ; 0xE73E
  br label %draw_name
draw_name:
  %nl_f = fmul float 4.400000e+01, %s
  %nr_pad = fmul float 1.800000e+01, %s
  %nr_f = fsub float %wf, %nr_pad
  %nl = call i32 @lml_round_f32_to_i32_saturating(float %nl_f)
  %nr = call i32 @lml_round_f32_to_i32_saturating(float %nr_f)
  call void @render_draw_text(ptr %memdc, i32 0, i32 %dpi, ptr %disp_p, i32 %nl, i32 %rt_i, i32 %nr, i32 %rb_i, i32 %txt, i32 34852)
  br label %row_next

row_next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %rcnt
  br i1 %more, label %row_loop, label %after_rows

after_rows:
  %rdc = call i32 @RestoreDC(ptr %memdc, i32 %saved_dc)
  call void @lml_canvas_reset_clip(ptr %canvas)

  ; Scrollbar thumb (when content_h > view_h + 1)
  %view_h = fsub float %list_b, %list_t
  %ch = call float @menu_content_h_px(float %s)
  %vh1 = fadd float %view_h, 1.0
  %need_sb = fcmp ogt float %ch, %vh1
  br i1 %need_sb, label %draw_sb, label %blit

draw_sb:
  %ratio = fdiv float %view_h, %ch
  %th0 = fmul float %view_h, %ratio
  %th_min = fmul float 2.400000e+01, %s
  %th_h = call float @lml_fmax(float %th0, float %th_min)
  %max_sc = fsub float %ch, %view_h
  %sc_rat = fdiv float %sc, %max_sc
  %avail = fsub float %view_h, %th_h
  %ty_off = fmul float %avail, %sc_rat
  %ty = fadd float %list_t, %ty_off
  %tb = fadd float %ty, %th_h
  %sb_w = fmul float 5.0, %s
  %sb_m = fmul float 5.0, %s
  %sx_r = fsub float %wf, %sb_m
  %sx_l = fsub float %sx_r, %sb_w
  %th_hv = load i32, ptr @g_menu_thumb_hover, align 4
  %th_dr = load i32, ptr @g_menu_scroll_drag, align 4
  %hi_sb = or i32 %th_hv, %th_dr
  %is_hisb = icmp ne i32 %hi_sb, 0
  %sb_idx = select i1 %is_hisb, i32 26, i32 25
  %sb_col = call i32 @theme_rgb(ptr %pal, i32 %sb_idx)
  %sb_rad = fmul float 2.500000e+00, %s
  call void @lml_canvas_fill_rrect(ptr %canvas, float %sx_l, float %ty, float %sx_r, float %tb, float %sb_rad, i32 %sb_col, float 1.0)
  br label %blit

blit:
  call void @render_end_frame(ptr %hdc, i32 %w, i32 %h)
  br label %finish

finish:
  %ep = call i32 @EndPaint(ptr %hwnd, ptr %ps)
  ret void
}

define internal i32 @menu_hit_test(ptr %hwnd, i32 %mx, i32 %my, ptr %out_on_sb) noinline nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  store i32 0, ptr %out_on_sb, align 4
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %wp_p = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %hp_p = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %w = load i32, ptr %wp_p, align 4
  %h = load i32, ptr %hp_p, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %mxf = sitofp i32 %mx to float
  %myf = sitofp i32 %my to float
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %list_t = fmul float 5.500000e+01, %s
  %pad_b = fmul float 7.0, %s
  %list_b = fsub float %hf, %pad_b
  %view_h = fsub float %list_b, %list_t
  %ch = call float @menu_content_h_px(float %s)

  %sb_zone = fmul float 1.400000e+01, %s
  %sb_l = fsub float %wf, %sb_zone
  %in_sbx1 = fcmp oge float %mxf, %sb_l
  %in_sbx2 = fcmp olt float %mxf, %wf
  %in_sbx = and i1 %in_sbx1, %in_sbx2
  %in_sby1 = fcmp oge float %myf, %list_t
  %in_sby2 = fcmp ole float %myf, %list_b
  %vh1 = fadd float %view_h, 1.0
  %has_sb = fcmp ogt float %ch, %vh1
  %s1 = and i1 %in_sbx, %in_sby1
  %s2 = and i1 %in_sby2, %has_sb
  %on_sb = and i1 %s1, %s2
  %nsbh = zext i1 %on_sb to i32
  store i32 %nsbh, ptr %out_on_sb, align 4

  %in_x1 = fcmp oge float %mxf, 0.0
  %in_x2 = fcmp olt float %mxf, %wf
  %in_x = and i1 %in_x1, %in_x2
  %in_y1 = fcmp oge float %myf, %list_t
  %in_y2 = fcmp olt float %myf, %list_b
  %in_y = and i1 %in_y1, %in_y2
  %not_sb = xor i1 %on_sb, true
  %in_xy = and i1 %in_x, %in_y
  %in_list = and i1 %in_xy, %not_sb
  br i1 %in_list, label %calc_row, label %ret_neg
calc_row:
  %sc_m = load float, ptr @g_menu_scroll, align 4
  %rel_y = fsub float %myf, %list_t
  %abs_y = fadd float %rel_y, %sc_m
  %rh = fmul float 3.200000e+01, %s
  %rf = fdiv float %abs_y, %rh
  %ri = fptosi float %rf to i32
  %rcnt = load i32, ptr @g_row_cnt, align 4
  %valid1 = icmp sge i32 %ri, 0
  %valid2 = icmp slt i32 %ri, %rcnt
  %valid = and i1 %valid1, %valid2
  br i1 %valid, label %chk_rk, label %ret_neg
chk_rk:
  %r64 = zext i32 %ri to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %r64, i32 0
  %k = load i32, ptr %kp, align 4
  %is_item = icmp eq i32 %k, 1
  %nhr = select i1 %is_item, i32 %ri, i32 -1
  ret i32 %nhr
ret_neg:
  ret i32 -1
}

define internal i64 @menu_wnd_proc(ptr %hwnd, i32 %msg, i64 %wp, i64 %lp) nounwind {
entry:
  %rc = alloca %struct.Rect, align 4
  %pt = alloca %struct.Point, align 4
  %on_sb = alloca i32, align 4
  %tme = alloca [24 x i8], align 8

  switch i32 %msg, label %def [
    i32 15,  label %m_paint
    i32 20,  label %ret1
    i32 307, label %m_ctlcolor
    i32 312, label %m_ctlcolor
    i32 273, label %m_command
    i32 512, label %m_mousemove
    i32 675, label %m_mouseleave
    i32 513, label %m_lbuttondown
    i32 514, label %m_lbuttonup
    i32 533, label %m_capturechanged
    i32 522, label %m_wheel
    i32 256, label %m_keydown
    i32 6,   label %m_activate
  ]

m_paint:
  call void @menu_paint(ptr %hwnd)
  ret i64 0

m_ctlcolor:
  %edc = inttoptr i64 %wp to ptr
  %dk = load i32, ptr @g_dark_mode, align 4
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

m_command:
  %hi = lshr i64 %wp, 16
  %code = and i64 %hi, 65535
  %is_chg = icmp eq i64 %code, 768 ; EN_CHANGE
  br i1 %is_chg, label %on_search_chg, label %ret0
on_search_chg:
  %ign = load i32, ptr @g_ignore_search_chg, align 4
  %is_ign = icmp ne i32 %ign, 0
  br i1 %is_ign, label %ret0, label %upd_search
upd_search:
  %se = load ptr, ptr @g_search_edit, align 8
  %gl = call i32 @GetWindowTextW(ptr %se, ptr @g_search_w, i32 128)
  call void @menu_rebuild_rows()
  call void @menu_position_and_size()
  call void @invalidate_menu()
  ret i64 0

m_mousemove:
  %tr = load i32, ptr @g_menu_tracking, align 4
  %need_tr = icmp eq i32 %tr, 0
  br i1 %need_tr, label %m_arm_tr, label %m_mm_body
m_arm_tr:
  store i32 24, ptr %tme, align 4
  %t4 = getelementptr i8, ptr %tme, i64 4
  store i32 2, ptr %t4, align 4
  %t8 = getelementptr i8, ptr %tme, i64 8
  store ptr %hwnd, ptr %t8, align 8
  %t16 = getelementptr i8, ptr %tme, i64 16
  store i32 0, ptr %t16, align 4
  %tmr = call i32 @TrackMouseEvent(ptr %tme)
  store i32 1, ptr @g_menu_tracking, align 4
  br label %m_mm_body
m_mm_body:
  %mx0 = trunc i64 %lp to i16
  %mx = sext i16 %mx0 to i32
  %my_s = lshr i64 %lp, 16
  %my0 = trunc i64 %my_s to i16
  %my = sext i16 %my0 to i32

  %drag = load i32, ptr @g_menu_scroll_drag, align 4
  %is_dr = icmp ne i32 %drag, 0
  br i1 %is_dr, label %do_scroll_drag, label %chk_sb_hov

do_scroll_drag:
  %gr = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %hp_mm = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %h = load i32, ptr %hp_mm, align 4
  %dpi = load i32, ptr @g_dpi, align 4
  %s = call float @scale_from_dpi(i32 %dpi)
  %myf = sitofp i32 %my to float
  %list_t = fmul float 5.500000e+01, %s
  %hf = sitofp i32 %h to float
  %pad_b = fmul float 7.0, %s
  %list_b = fsub float %hf, %pad_b
  %view_h = fsub float %list_b, %list_t
  %ch = call float @menu_content_h_px(float %s)
  %sy0 = load float, ptr @g_menu_drag_start_y, align 4
  %ss0 = load float, ptr @g_menu_drag_start_sc, align 4
  %dy = fsub float %myf, %sy0
  %ratio = fdiv float %view_h, %ch
  %th0 = fmul float %view_h, %ratio
  %th_min = fmul float 2.400000e+01, %s
  %th_h = call float @lml_fmax(float %th0, float %th_min)
  %avail0 = fsub float %view_h, %th_h
  %avail = call float @lml_fmax(float %avail0, float 1.0)
  %max_sc0 = fsub float %ch, %view_h
  %max_sc = call float @lml_fmax(float %max_sc0, float 0.0)
  %d_sc0 = fmul float %dy, %max_sc
  %d_sc = fdiv float %d_sc0, %avail
  %nsc0 = fadd float %ss0, %d_sc
  %nsc = call float @lml_fclamp(float %nsc0, float 0.0, float %max_sc)
  store float %nsc, ptr @g_menu_scroll, align 4
  call void @invalidate_menu()
  ret i64 0

chk_sb_hov:
  %hr_new = call i32 @menu_hit_test(ptr %hwnd, i32 %mx, i32 %my, ptr %on_sb)
  %nsbh = load i32, ptr %on_sb, align 4
  %osbh = load i32, ptr @g_menu_thumb_hover, align 4
  %hr_old = load i32, ptr @g_menu_hover_row, align 4
  store i32 %nsbh, ptr @g_menu_thumb_hover, align 4
  store i32 %hr_new, ptr @g_menu_hover_row, align 4
  %chg1 = icmp ne i32 %hr_new, %hr_old
  %chg2 = icmp ne i32 %nsbh, %osbh
  %chg = or i1 %chg1, %chg2
  br i1 %chg, label %inv_m, label %ret0
inv_m:
  call void @invalidate_menu()
  ret i64 0

m_mouseleave:
  store i32 0, ptr @g_menu_tracking, align 4
  store i32 -1, ptr @g_menu_hover_row, align 4
  store i32 0, ptr @g_menu_thumb_hover, align 4
  call void @invalidate_menu()
  ret i64 0

m_lbuttondown:
  %mx_d0 = trunc i64 %lp to i16
  %mx_d = sext i16 %mx_d0 to i32
  %my_ds = lshr i64 %lp, 16
  %my_d0 = trunc i64 %my_ds to i16
  %my_d = sext i16 %my_d0 to i32
  %hr_c = call i32 @menu_hit_test(ptr %hwnd, i32 %mx_d, i32 %my_d, ptr %on_sb)
  %th_h2 = load i32, ptr %on_sb, align 4
  store i32 %th_h2, ptr @g_menu_thumb_hover, align 4
  store i32 %hr_c, ptr @g_menu_hover_row, align 4
  %is_sb_clk = icmp ne i32 %th_h2, 0
  br i1 %is_sb_clk, label %start_sb_drag, label %chk_row_clk
start_sb_drag:
  %my_df = sitofp i32 %my_d to float
  %sc_d = load float, ptr @g_menu_scroll, align 4
  store i32 1, ptr @g_menu_scroll_drag, align 4
  store float %my_df, ptr @g_menu_drag_start_y, align 4
  store float %sc_d, ptr @g_menu_drag_start_sc, align 4
  %cap = call ptr @SetCapture(ptr %hwnd)
  call void @invalidate_menu()
  ret i64 0
chk_row_clk:
  %valid_c = icmp sge i32 %hr_c, 0
  br i1 %valid_c, label %pick_c, label %focus_se
pick_c:
  call void @menu_pick_row(i32 %hr_c)
  ret i64 0
focus_se:
  %se_f = load ptr, ptr @g_search_edit, align 8
  %sf_e = call ptr @SetFocus(ptr %se_f)
  ret i64 0

m_lbuttonup:
  %dr_u = load i32, ptr @g_menu_scroll_drag, align 4
  %was_dr = icmp ne i32 %dr_u, 0
  br i1 %was_dr, label %end_dr, label %ret0
end_dr:
  store i32 0, ptr @g_menu_scroll_drag, align 4
  %rc_u = call i32 @ReleaseCapture()
  call void @invalidate_menu()
  ret i64 0

m_capturechanged:
  %dr_cc = load i32, ptr @g_menu_scroll_drag, align 4
  %was_dcc = icmp ne i32 %dr_cc, 0
  br i1 %was_dcc, label %clr_dcc, label %ret0
clr_dcc:
  store i32 0, ptr @g_menu_scroll_drag, align 4
  call void @invalidate_menu()
  ret i64 0

m_wheel:
  %wh_s = lshr i64 %wp, 16
  %wh0 = trunc i64 %wh_s to i16
  %wh = sext i16 %wh0 to i32
  %whf = sitofp i32 %wh to float
  %notches = fdiv float %whf, 1.200000e+02
  %dpi_w = load i32, ptr @g_dpi, align 4
  %sw = call float @scale_from_dpi(i32 %dpi_w)
  %step_w = fmul float 6.400000e+01, %sw
  %delta_w = fmul float %notches, %step_w
  %sc_w = load float, ptr @g_menu_scroll, align 4
  %nsc_w = fsub float %sc_w, %delta_w

  %gr_w = call i32 @GetClientRect(ptr %hwnd, ptr %rc)
  %hp_w = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  %h_w = load i32, ptr %hp_w, align 4
  %hf_w = sitofp i32 %h_w to float
  %lt_w = fmul float 5.500000e+01, %sw
  %pb_w = fmul float 7.0, %sw
  %lb_w = fsub float %hf_w, %pb_w
  %vh_w = fsub float %lb_w, %lt_w
  %ch_w = call float @menu_content_h_px(float %sw)
  %msc0 = fsub float %ch_w, %vh_w
  %msc = call float @lml_fmax(float %msc0, float 0.0)
  %cl_w = call float @lml_fclamp(float %nsc_w, float 0.0, float %msc)
  store float %cl_w, ptr @g_menu_scroll, align 4
  ; Refresh hovered row under stationary cursor after wheel scroll
  %wx0 = trunc i64 %lp to i16
  %wx = sext i16 %wx0 to i32
  %wy_s = lshr i64 %lp, 16
  %wy0 = trunc i64 %wy_s to i16
  %wy = sext i16 %wy0 to i32
  store i32 %wx, ptr %pt, align 4
  %wpy = getelementptr %struct.Point, ptr %pt, i64 0, i32 1
  store i32 %wy, ptr %wpy, align 4
  %sc_ok = call i32 @ScreenToClient(ptr %hwnd, ptr %pt)
  %cx_w = load i32, ptr %pt, align 4
  %cy_w = load i32, ptr %wpy, align 4
  %wh_row = call i32 @menu_hit_test(ptr %hwnd, i32 %cx_w, i32 %cy_w, ptr %on_sb)
  %wh_sb = load i32, ptr %on_sb, align 4
  store i32 %wh_row, ptr @g_menu_hover_row, align 4
  store i32 %wh_sb, ptr @g_menu_thumb_hover, align 4
  call void @invalidate_menu()
  ret i64 0

m_keydown:
  switch i64 %wp, label %def [
    i64 27, label %mk_esc
    i64 13, label %mk_ent
    i64 38, label %mk_up
    i64 40, label %mk_dn
  ]
mk_esc:
  call void @popup_close_menu()
  ret i64 0
mk_ent:
  call void @menu_pick_focused_or_first()
  ret i64 0
mk_up:
  call void @menu_step_focus(i32 -1)
  ret i64 0
mk_dn:
  call void @menu_step_focus(i32 1)
  ret i64 0

m_activate:
  %alo = and i64 %wp, 65535
  %inact = icmp eq i64 %alo, 0
  br i1 %inact, label %m_arm_close, label %ret0
m_arm_close:
  %ph_m = load ptr, ptr @g_popup_hwnd, align 8
  %st5m = call i64 @SetTimer(ptr %ph_m, i64 5, i32 50, ptr null)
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

define dso_local i32 @popup_init(ptr %hinst) nounwind {
entry:
  %wc = alloca [72 x i8], align 8
  store ptr %hinst, ptr @g_hinst, align 8

  ; Register DeepLPopupMain
  %z1 = call ptr @memset(ptr %wc, i32 0, i64 72)
  store i32 3, ptr %wc, align 4 ; CS_HREDRAW | CS_VREDRAW
  %p8 = getelementptr i8, ptr %wc, i64 8
  store ptr @popup_wnd_proc, ptr %p8, align 8
  %p24 = getelementptr i8, ptr %wc, i64 24
  store ptr %hinst, ptr %p24, align 8
  %ico = call ptr @LoadIconW(ptr %hinst, ptr inttoptr (i64 1 to ptr))
  %p32 = getelementptr i8, ptr %wc, i64 32
  store ptr %ico, ptr %p32, align 8
  %cur = call ptr @LoadCursorW(ptr null, ptr inttoptr (i64 32512 to ptr))
  %p40 = getelementptr i8, ptr %wc, i64 40
  store ptr %cur, ptr %p40, align 8
  %p64 = getelementptr i8, ptr %wc, i64 64
  store ptr @w_popup_class, ptr %p64, align 8
  %a1 = call i16 @RegisterClassW(ptr %wc)

  ; Register DeepLPopupLangMenu
  %z2 = call ptr @memset(ptr %wc, i32 0, i64 72)
  store i32 3, ptr %wc, align 4
  store ptr @menu_wnd_proc, ptr %p8, align 8
  store ptr %hinst, ptr %p24, align 8
  store ptr %cur, ptr %p40, align 8
  store ptr @w_menu_class, ptr %p64, align 8
  %a2 = call i16 @RegisterClassW(ptr %wc)

  ; Register DeepLPopupOverlay (lazy-created click-through toast & tooltip windows)
  %z3 = call ptr @memset(ptr %wc, i32 0, i64 72)
  store i32 3, ptr %wc, align 4
  store ptr @overlay_wnd_proc, ptr %p8, align 8
  store ptr %hinst, ptr %p24, align 8
  store ptr %cur, ptr %p40, align 8
  store ptr @w_overlay_class, ptr %p64, align 8
  %a3 = call i16 @RegisterClassW(ptr %wc)

  ; Create main popup window (hidden)
  ; WS_EX_TOPMOST|WS_EX_TOOLWINDOW = 136; WS_POPUP|WS_CLIPCHILDREN = -2113929216
  %ph = call ptr @CreateWindowExW(i32 136, ptr @w_popup_class, ptr @w_popup_title, i32 -2113929216, i32 0, i32 0, i32 490, i32 290, ptr null, ptr null, ptr %hinst, ptr null)
  %ph_ok = icmp ne ptr %ph, null
  br i1 %ph_ok, label %mk_children, label %ret0

mk_children:
  store ptr %ph, ptr @g_popup_hwnd, align 8
  %dpi = call i32 @GetDpiForWindow(ptr %ph)
  %dpi_ok = icmp sgt i32 %dpi, 0
  %d0 = select i1 %dpi_ok, i32 %dpi, i32 96
  store i32 %d0, ptr @g_dpi, align 4

  ; Result EDIT control (hidden initially)
  ; WS_CHILD|WS_VSCROLL|ES_MULTILINE|ES_AUTOVSCROLL|ES_READONLY = 1075841092
  %re = call ptr @CreateWindowExW(i32 0, ptr @w_edit_cls, ptr @w_empty, i32 1075841092, i32 20, i32 130, i32 450, i32 100, ptr %ph, ptr inttoptr (i64 101 to ptr), ptr %hinst, ptr null)
  store ptr %re, ptr @g_result_edit, align 8
  %re_ok = icmp ne ptr %re, null
  br i1 %re_ok, label %sub_re, label %mk_menu
sub_re:
  ; Raise multiline EDIT text limit from 30,000 chars to max (EM_SETLIMITTEXT = 0x00C5 = 197)
  %lt_r = call i64 @SendMessageW(ptr %re, i32 197, i64 0, i64 0)
  %rp_i = ptrtoint ptr @result_edit_proc to i64
  %ore = call i64 @SetWindowLongPtrW(ptr %re, i32 -4, i64 %rp_i)
  %ore_p = inttoptr i64 %ore to ptr
  store ptr %ore_p, ptr @g_orig_result_proc, align 8
  br label %mk_menu

mk_menu:
  ; Owned floating language picker window
  %mh = call ptr @CreateWindowExW(i32 136, ptr @w_menu_class, ptr @w_empty, i32 -2113929216, i32 0, i32 0, i32 260, i32 320, ptr %ph, ptr null, ptr %hinst, ptr null)
  store ptr %mh, ptr @g_menu_hwnd, align 8
  %mh_ok = icmp ne ptr %mh, null
  br i1 %mh_ok, label %mk_search, label %ret1
mk_search:
  ; WS_CHILD|WS_VISIBLE|ES_AUTOHSCROLL = 1342177408
  %se = call ptr @CreateWindowExW(i32 0, ptr @w_edit_cls, ptr @w_empty, i32 1342177408, i32 36, i32 20, i32 200, i32 20, ptr %mh, ptr inttoptr (i64 102 to ptr), ptr %hinst, ptr null)
  store ptr %se, ptr @g_search_edit, align 8
  %se_ok = icmp ne ptr %se, null
  br i1 %se_ok, label %sub_se, label %ret1
sub_se:
  %sp_i = ptrtoint ptr @search_edit_proc to i64
  %ose = call i64 @SetWindowLongPtrW(ptr %se, i32 -4, i64 %sp_i)
  %ose_p = inttoptr i64 %ose to ptr
  store ptr %ose_p, ptr @g_orig_search_proc, align 8
  br label %ret1

ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local ptr @popup_hwnd() nounwind {
  %h = load ptr, ptr @g_popup_hwnd, align 8
  ret ptr %h
}

define dso_local i32 @popup_is_visible() nounwind {
  %v = load i32, ptr @g_visible, align 4
  ret i32 %v
}

define dso_local void @popup_set_dark_mode(i32 %dark) nounwind {
  store i32 %dark, ptr @g_dark_mode, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %mh = load ptr, ptr @g_menu_hwnd, align 8
  call void @apply_dwm_style(ptr %ph, i32 %dark)
  call void @apply_dwm_style(ptr %mh, i32 %dark)
  call void @popup_sync_toast_overlay()
  call void @popup_sync_tip_overlay()
  call void @invalidate_popup()
  call void @invalidate_menu()
  %re = load ptr, ptr @g_result_edit, align 8
  %has_re = icmp ne ptr %re, null
  br i1 %has_re, label %inv_re, label %chk_se
inv_re:
  %ir1 = call i32 @InvalidateRect(ptr %re, ptr null, i32 1)
  br label %chk_se
chk_se:
  %se = load ptr, ptr @g_search_edit, align 8
  %has_se = icmp ne ptr %se, null
  br i1 %has_se, label %inv_se, label %done
inv_se:
  %ir2 = call i32 @InvalidateRect(ptr %se, ptr null, i32 1)
  br label %done
done:
  ret void
}

define dso_local void @popup_refresh_languages() nounwind {
  %tgt = call ptr @state_target_language()
  %code_p = getelementptr %struct.LangEntry, ptr %tgt, i32 0, i32 0
  %disp_p = getelementptr %struct.LangEntry, ptr %tgt, i32 0, i32 2
  %c1 = call i32 @lml_str_copy(ptr @g_sel_code, i32 16, ptr %code_p)
  %c2 = call i32 @lml_wstr_copy(ptr @g_sel_name_w, i32 64, ptr %disp_p)
  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @menu_rebuild_rows()
  %mo = load i32, ptr @g_menu_open, align 4
  %is_mo = icmp ne i32 %mo, 0
  br i1 %is_mo, label %upd_m, label %inv_p
upd_m:
  call void @menu_position_and_size()
  call void @invalidate_menu()
  br label %inv_p
inv_p:
  call void @invalidate_popup()
  ret void
}

define internal i1 @popup_ctrl_is_valid(i32 %id, i32 %allow_grip) nounwind {
entry:
  switch i32 %id, label %ret_f [
    i32 1, label %ret_t
    i32 2, label %ret_t
    i32 3, label %chk_norm
    i32 4, label %chk_act
    i32 5, label %chk_act
    i32 6, label %chk_err
    i32 7, label %chk_err_s
    i32 8, label %chk_grip
  ]
chk_norm:
  %ev_n = load i32, ptr @g_err_visible, align 4
  %is_n = icmp eq i32 %ev_n, 0
  ret i1 %is_n
chk_act:
  %aen = call i32 @actions_enabled()
  %is_a = icmp ne i32 %aen, 0
  ret i1 %is_a
chk_err:
  %ev_e = load i32, ptr @g_err_visible, align 4
  %is_e = icmp ne i32 %ev_e, 0
  ret i1 %is_e
chk_err_s:
  %ev_s = load i32, ptr @g_err_visible, align 4
  %sos = load i32, ptr @g_err_show_settings, align 4
  %b1 = icmp ne i32 %ev_s, 0
  %b2 = icmp ne i32 %sos, 0
  %ok_s = and i1 %b1, %b2
  ret i1 %ok_s
chk_grip:
  %ok_g = icmp ne i32 %allow_grip, 0
  ret i1 %ok_g
ret_t:
  ret i1 true
ret_f:
  ret i1 false
}

define internal void @popup_sanitize_interactive_state() noinline nounwind {
entry:
  %foc = load i32, ptr @g_focus_id, align 4
  %has_f = icmp ne i32 %foc, 0
  br i1 %has_f, label %chk_f, label %chk_hov
chk_f:
  %f_ok = call i1 @popup_ctrl_is_valid(i32 %foc, i32 0)
  br i1 %f_ok, label %chk_hov, label %clr_f
clr_f:
  store i32 0, ptr @g_focus_id, align 4
  br label %chk_hov
chk_hov:
  %hov = load i32, ptr @g_hover_id, align 4
  %has_h = icmp ne i32 %hov, 0
  br i1 %has_h, label %chk_h, label %done
chk_h:
  %h_ok = call i1 @popup_ctrl_is_valid(i32 %hov, i32 1)
  br i1 %h_ok, label %done, label %clr_h
clr_h:
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_ph = icmp ne ptr %ph, null
  br i1 %has_ph, label %kill_t4, label %sync_tip
kill_t4:
  %k4 = call i32 @KillTimer(ptr %ph, i64 4)
  br label %sync_tip
sync_tip:
  call void @popup_sync_tip_overlay()
  br label %done
done:
  ret void
}

define dso_local void @popup_set_loading(i32 %loading) nounwind {
entry:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_ph = icmp ne ptr %ph, null
  store i32 %loading, ptr @g_loading, align 4
  %is_ld = icmp ne i32 %loading, 0
  br i1 %is_ld, label %on_ld, label %off_ld
on_ld:
  store i32 0, ptr @g_err_visible, align 4
  store i32 0, ptr @g_has_result, align 4
  store i32 0, ptr @g_show_spinner, align 4
  br i1 %has_ph, label %on_ld_t, label %sync
on_ld_t:
  %k2 = call i32 @KillTimer(ptr %ph, i64 2)
  %s1 = call i64 @SetTimer(ptr %ph, i64 1, i32 500, ptr null)
  br label %sync
off_ld:
  store i32 0, ptr @g_show_spinner, align 4
  br i1 %has_ph, label %off_ld_t, label %sync
off_ld_t:
  %k1 = call i32 @KillTimer(ptr %ph, i64 1)
  %k2b = call i32 @KillTimer(ptr %ph, i64 2)
  br label %sync
sync:
  call void @popup_sanitize_interactive_state()
  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_result(ptr %text_w, i32 %has_res) nounwind {
entry:
  %cp = call ptr @popup_format_crlf_alloc(ptr %text_w)
  %old = load ptr, ptr @g_result_w, align 8
  store i32 %has_res, ptr @g_has_result, align 4
  store i32 0, ptr @g_loading, align 4
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_err_visible, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_ph = icmp ne ptr %ph, null
  br i1 %has_ph, label %kill_t, label %set_ed
kill_t:
  %k1 = call i32 @KillTimer(ptr %ph, i64 1)
  %k2 = call i32 @KillTimer(ptr %ph, i64 2)
  br label %set_ed
set_ed:
  %re = load ptr, ptr @g_result_edit, align 8
  %has_re = icmp ne ptr %re, null
  br i1 %has_re, label %chk_cp, label %swap_buf
chk_cp:
  %cp_ok = icmp ne ptr %cp, null
  br i1 %cp_ok, label %apply_cp, label %chk_fallback
apply_cp:
  %st = call i32 @SetWindowTextW(ptr %re, ptr %cp)
  %ss = call i64 @SendMessageW(ptr %re, i32 177, i64 0, i64 0) ; EM_SETSEL 0,0 (scroll to top)
  br label %swap_buf
chk_fallback:
  %has_t = icmp ne ptr %text_w, null
  br i1 %has_t, label %apply_raw, label %clear_ed
apply_raw:
  %str = call i32 @SetWindowTextW(ptr %re, ptr %text_w)
  %ssr = call i64 @SendMessageW(ptr %re, i32 177, i64 0, i64 0)
  br label %swap_buf
clear_ed:
  %st0 = call i32 @SetWindowTextW(ptr %re, ptr @w_empty)
  br label %swap_buf
swap_buf:
  store ptr %cp, ptr @g_result_w, align 8
  call void @lml_free(ptr %old)
  call void @popup_sanitize_interactive_state()
  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_error(ptr %title_w, ptr %msg_w, i32 %show_settings) nounwind {
entry:
  call void @popup_close_menu()
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_ph = icmp ne ptr %ph, null
  br i1 %has_ph, label %kill_t, label %set_st
kill_t:
  %k1 = call i32 @KillTimer(ptr %ph, i64 1)
  %k2 = call i32 @KillTimer(ptr %ph, i64 2)
  %k4 = call i32 @KillTimer(ptr %ph, i64 4)
  br label %set_st
set_st:
  store i32 0, ptr @g_loading, align 4
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_has_result, align 4
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_press_id, align 4
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  store i32 1, ptr @g_err_visible, align 4
  store i32 %show_settings, ptr @g_err_show_settings, align 4
  %c1 = call i32 @lml_wstr_copy(ptr @g_err_title_w, i32 256, ptr %title_w)
  %c2 = call i32 @lml_wstr_copy(ptr @g_err_msg_w, i32 512, ptr %msg_w)
  call void @popup_sync_tip_overlay()
  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_clear_error() nounwind {
  store i32 0, ptr @g_err_visible, align 4
  call void @popup_sanitize_interactive_state()
  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_toast(ptr %msg_w) nounwind {
entry:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has_ph = icmp ne ptr %ph, null
  br i1 %has_ph, label %kill_t, label %chk_msg
kill_t:
  %k3 = call i32 @KillTimer(ptr %ph, i64 3)
  br label %chk_msg
chk_msg:
  %has = icmp ne ptr %msg_w, null
  br i1 %has, label %copy_m, label %clr
copy_m:
  %len = call i32 @lml_wstr_copy(ptr @g_toast_w, i32 256, ptr %msg_w)
  %nz = icmp sgt i32 %len, 0
  %arm_ok = and i1 %nz, %has_ph
  br i1 %arm_ok, label %arm, label %inv
arm:
  %s3 = call i64 @SetTimer(ptr %ph, i64 3, i32 5000, ptr null)
  br label %inv
clr:
  store i16 0, ptr @g_toast_w, align 2
  br label %inv
inv:
  call void @popup_sync_toast_overlay()
  ret void
}

define dso_local void @popup_open_menu() nounwind {
entry:
  %mo = load i32, ptr @g_menu_open, align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %skip1 = icmp ne i32 %mo, 0
  %skip2 = icmp ne i32 %ev, 0
  %skip = or i1 %skip1, %skip2
  br i1 %skip, label %done, label %open
open:
  store i32 1, ptr @g_menu_open, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %ph_o = load ptr, ptr @g_popup_hwnd, align 8
  %has_pho = icmp ne ptr %ph_o, null
  br i1 %has_pho, label %open_kt4, label %open_sync
open_kt4:
  %k4_o = call i32 @KillTimer(ptr %ph_o, i64 4)
  br label %open_sync
open_sync:
  call void @popup_sync_tip_overlay()
  store i16 0, ptr @g_search_w, align 2
  store i32 1, ptr @g_ignore_search_chg, align 4
  %se = load ptr, ptr @g_search_edit, align 8
  %st = call i32 @SetWindowTextW(ptr %se, ptr @w_empty)
  store i32 0, ptr @g_ignore_search_chg, align 4
  call void @menu_rebuild_rows()
  %dk = load i32, ptr @g_dark_mode, align 4
  %mh = load ptr, ptr @g_menu_hwnd, align 8
  call void @apply_dwm_style(ptr %mh, i32 %dk)
  call void @menu_position_and_size()
  %sw = call i32 @ShowWindow(ptr %mh, i32 5) ; SW_SHOW
  %sf = call ptr @SetFocus(ptr %se)
  call void @invalidate_popup()
  call void @invalidate_menu()
  br label %done
done:
  ret void
}

define dso_local void @popup_close_menu() noinline nounwind {
entry:
  %mo = load i32, ptr @g_menu_open, align 4
  %is_mo = icmp ne i32 %mo, 0
  br i1 %is_mo, label %close, label %done
close:
  store i32 0, ptr @g_menu_open, align 4
  store i16 0, ptr @g_search_w, align 2
  store i32 -1, ptr @g_menu_hover_row, align 4
  store i32 -1, ptr @g_menu_focus_row, align 4
  store i32 0, ptr @g_menu_tracking, align 4
  store i32 0, ptr @g_menu_thumb_hover, align 4
  %dr = load i32, ptr @g_menu_scroll_drag, align 4
  %was_dr = icmp ne i32 %dr, 0
  br i1 %was_dr, label %rel_cap, label %hide_m
rel_cap:
  store i32 0, ptr @g_menu_scroll_drag, align 4
  %rc = call i32 @ReleaseCapture()
  br label %hide_m
hide_m:
  %mh = load ptr, ptr @g_menu_hwnd, align 8
  %hw = call i32 @ShowWindow(ptr %mh, i32 0)
  %vis = load i32, ptr @g_visible, align 4
  %is_v = icmp ne i32 %vis, 0
  br i1 %is_v, label %refocus, label %inv
refocus:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %sf = call ptr @SetFocus(ptr %ph)
  br label %inv
inv:
  call void @invalidate_popup()
  br label %done
done:
  ret void
}

define dso_local void @popup_show(ptr %anchor) nounwind {
entry:
  %x = alloca i32, align 4
  %y = alloca i32, align 4
  %w = alloca i32, align 4
  %h = alloca i32, align 4
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has = icmp ne ptr %ph, null
  br i1 %has, label %do_show, label %done
do_show:
  call void @popup_close_menu()
  store i16 0, ptr @g_toast_w, align 2
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_press_id, align 4
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %k3 = call i32 @KillTimer(ptr %ph, i64 3)
  %k4 = call i32 @KillTimer(ptr %ph, i64 4)
  %k5 = call i32 @KillTimer(ptr %ph, i64 5)

  %cx = load i32, ptr %anchor, align 4
  %cyp = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 1
  %cy = load i32, ptr %cyp, align 4
  %wa = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 2
  %sfp = getelementptr %struct.WorkArea, ptr %wa, i64 0, i32 4
  %sf_wa = load float, ptr %sfp, align 4
  %dpi0 = fmul float %sf_wa, 9.600000e+01
  %dpi_i = call i32 @lml_round_f32_to_i32_saturating(float %dpi0)
  %dpi_cl = call i32 @lml_iclamp(i32 %dpi_i, i32 96, i32 384)
  store i32 %dpi_cl, ptr @g_dpi, align 4

  call void @place_popup(i32 %cx, i32 %cy, ptr %wa, float 4.900000e+02, float 2.900000e+02, ptr %x, ptr %y, ptr %w, ptr %h)
  %px = load i32, ptr %x, align 4
  %py = load i32, ptr %y, align 4
  %pw = load i32, ptr %w, align 4
  %ph_i = load i32, ptr %h, align 4

  %dk = load i32, ptr @g_dark_mode, align 4
  call void @apply_dwm_style(ptr %ph, i32 %dk)
  store i32 1, ptr @g_in_show, align 4
  %sp1 = call i32 @SetWindowPos(ptr %ph, ptr inttoptr (i64 -1 to ptr), i32 %px, i32 %py, i32 %pw, i32 %ph_i, i32 32) ; SWP_FRAMECHANGED
  %sw = call i32 @ShowWindow(ptr %ph, i32 5)
  store i32 0, ptr @g_in_show, align 4
  store i32 1, ptr @g_visible, align 4

  ; Refresh DPI after showing on target monitor
  %dpi2 = call i32 @GetDpiForWindow(ptr %ph)
  %d2_ok = icmp sgt i32 %dpi2, 0
  %d_fin = select i1 %d2_ok, i32 %dpi2, i32 %dpi_cl
  store i32 %d_fin, ptr @g_dpi, align 4

  call void @popup_mark_layout_dirty()
  call void @popup_sync_layout_now()
  call void @sync_result_edit_bounds()
  call void @popup_sync_toast_overlay()
  call void @popup_sync_tip_overlay()
  %fg = call i32 @plat_bring_to_foreground(ptr %ph)
  %sf = call ptr @SetFocus(ptr %ph)
  call void @invalidate_popup()
  %uw = call i32 @UpdateWindow(ptr %ph)

  ; Start outside-click fallback timer (45ms)
  %lb = call i32 @plat_left_button_down()
  store i32 %lb, ptr @g_was_lbtn_down, align 4
  %s6 = call i64 @SetTimer(ptr %ph, i64 6, i32 45, ptr null)
  br label %done
done:
  ret void
}

define dso_local void @popup_hide() nounwind {
entry:
  %ph = load ptr, ptr @g_popup_hwnd, align 8
  %has = icmp ne ptr %ph, null
  br i1 %has, label %do_hide, label %done
do_hide:
  call void @popup_close_menu()
  store i32 0, ptr @g_visible, align 4
  store i16 0, ptr @g_toast_w, align 2
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_press_id, align 4
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tracking_mouse, align 4
  store i32 0, ptr @g_tip_ready, align 4
  %k1 = call i32 @KillTimer(ptr %ph, i64 1)
  %k2 = call i32 @KillTimer(ptr %ph, i64 2)
  %k3 = call i32 @KillTimer(ptr %ph, i64 3)
  %k4 = call i32 @KillTimer(ptr %ph, i64 4)
  %k5 = call i32 @KillTimer(ptr %ph, i64 5)
  %k6 = call i32 @KillTimer(ptr %ph, i64 6)
  call void @popup_sync_toast_overlay()
  call void @popup_sync_tip_overlay()
  %hw = call i32 @ShowWindow(ptr %ph, i32 0)
  br label %done
done:
  ret void
}

; Clear HFONT references on child EDITs before @render_destroy deletes cached fonts
define dso_local void @popup_detach_fonts() nounwind {
  %re = load ptr, ptr @g_result_edit, align 8
  %has_re = icmp ne ptr %re, null
  br i1 %has_re, label %d1, label %c2
d1:
  %m1 = call i64 @SendMessageW(ptr %re, i32 48, i64 0, i64 0)
  br label %c2
c2:
  %se = load ptr, ptr @g_search_edit, align 8
  %has_se = icmp ne ptr %se, null
  br i1 %has_se, label %d2, label %done
d2:
  %m2 = call i64 @SendMessageW(ptr %se, i32 48, i64 0, i64 0)
  br label %done
done:
  ret void
}
