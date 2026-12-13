; settings_linux.ll -- Linux GTK3 + lml/gfx Settings window (430x482).
; Floating frameless RGBA-rounded card with themed password GtkEntry,
; Free/Pro segmented buttons, Linux privacy notice, startup ToggleSwitch,
; Interface language SelectBox + overlay dropdown, validation banner,
; version label, and full keyboard/mouse navigation.

%struct.Rect = type { i32, i32, i32, i32 }
%struct.RectF = type { float, float, float, float }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; Control rects (logical px, 430x482):
; 0: close, 1: key_box, 2: seg_free, 3: seg_pro, 4: toggle, 5: select_box,
; 6: btn_cancel, 7: btn_save, 8: dropdown_box
%struct.SettingsRects = type { [9 x %struct.RectF] }

; External version string from i18n_data.ll
@s_dp_app_ver = external constant [17 x i16]

; Callbacks into tray_main_linux.ll (stubbed in test_runner_linux.ll)
declare void @app_on_settings_save(ptr, i32, i32, i32)
declare void @app_on_settings_cancel()

; Shared UI helpers from popup_linux.ll
declare void @linux_ui_ensure_css()
declare i32 @linux_ui_widget_scale(ptr)
declare void @linux_ui_setup_rgba(ptr)
declare void @linux_ui_set_cursor(ptr, i32)
declare void @linux_ui_style_entry(ptr, i32)

; Runtime / i18n / placement / render imports
declare float @lml_fmax(float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_floor_i32(float)
declare i32 @lml_ceil_i32(float)
declare i32 @lml_round_i32(float)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare void @lml_str_trim_inplace(ptr)
declare i32 @i18n_current()
declare ptr @ui_str_w(i32, i32)
declare void @place_center(ptr, float, float, ptr, ptr, ptr, ptr)

declare i32 @theme_rgb(ptr, i32)
declare void @theme_build(ptr, i32)
declare void @lml_canvas_set_clip(ptr, i32, i32, i32, i32)
declare void @lml_canvas_reset_clip(ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @render_end_frame_rounded(ptr, i32, i32, double, i32)
declare void @render_measure_text(ptr, i32, i32, ptr, i32, ptr, ptr)
declare void @render_draw_text(ptr, i32, i32, ptr, i32, i32, i32, i32, i32, i32)
declare void @render_draw_glyph(ptr, i32, i32, i16, i32, i32, i32, i32, i32)
declare void @render_draw_focus_ring(ptr, ptr, float, float, float, float, float)
declare void @render_draw_action_button(ptr, ptr, ptr, float, i32, float, float, float, float, ptr, i16, i32, i32, i32, i32, i32)
declare void @render_draw_icon_button(ptr, ptr, ptr, float, i32, float, float, float, float, i16, i32, i32, i32)
declare void @render_draw_toggle_switch(ptr, ptr, ptr, float, i32, float, float, float, float, ptr, i32, i32, i32, i32)

; GTK3 / GObject imports
declare ptr @gtk_window_new(i32)
declare void @gtk_window_set_title(ptr, ptr)
declare void @gtk_window_set_decorated(ptr, i32)
declare void @gtk_window_set_resizable(ptr, i32)
declare void @gtk_window_set_keep_above(ptr, i32)
declare void @gtk_window_set_skip_taskbar_hint(ptr, i32)
declare void @gtk_window_set_skip_pager_hint(ptr, i32)
declare void @gtk_window_set_type_hint(ptr, i32)
declare void @gtk_window_set_position(ptr, i32)
declare void @gtk_window_set_default_size(ptr, i32, i32)
declare void @gtk_window_move(ptr, i32, i32)
declare void @gtk_window_present(ptr)
declare void @gtk_window_begin_move_drag(ptr, i32, i32, i32, i32)

declare ptr @gtk_overlay_new()
declare void @gtk_overlay_add_overlay(ptr, ptr)
declare ptr @gtk_drawing_area_new()
declare ptr @gtk_entry_new()
declare void @gtk_entry_set_has_frame(ptr, i32)
declare void @gtk_entry_set_visibility(ptr, i32)
declare void @gtk_entry_set_placeholder_text(ptr, ptr)
declare ptr @gtk_entry_get_text(ptr)
declare void @gtk_entry_set_text(ptr, ptr)
declare void @gtk_editable_set_position(ptr, i32)

declare void @gtk_container_add(ptr, ptr)
declare void @gtk_widget_show(ptr)
declare void @gtk_widget_hide(ptr)
declare void @gtk_widget_set_size_request(ptr, i32, i32)
declare void @gtk_widget_add_events(ptr, i32)
declare void @gtk_widget_queue_draw(ptr)
declare void @gtk_widget_set_can_focus(ptr, i32)
declare void @gtk_widget_grab_focus(ptr)
declare i32 @gtk_widget_has_focus(ptr)
declare void @gtk_widget_set_halign(ptr, i32)
declare void @gtk_widget_set_valign(ptr, i32)
declare void @gtk_widget_set_margin_start(ptr, i32)
declare void @gtk_widget_set_margin_end(ptr, i32)
declare void @gtk_widget_set_margin_top(ptr, i32)
declare i64 @g_signal_connect_data(ptr, ptr, ptr, ptr, ptr, i32)

; ============================================================================
; Constants & Module State
; ============================================================================

@s_empty = private unnamed_addr constant [1 x i8] c"\00", align 1
@w_free = private unnamed_addr constant [5 x i16] [i16 70, i16 114, i16 101, i16 101, i16 0], align 2
@w_pro = private unnamed_addr constant [4 x i16] [i16 80, i16 114, i16 111, i16 0], align 2
@w_english = private unnamed_addr constant [8 x i16] [i16 69, i16 110, i16 103, i16 108, i16 105, i16 115, i16 104, i16 0], align 2
@w_korean = private unnamed_addr constant [4 x i16] [i16 54620, i16 44397, i16 50612, i16 0], align 2

@s_sig_draw = private unnamed_addr constant [5 x i8] c"draw\00", align 1
@s_sig_del = private unnamed_addr constant [13 x i8] c"delete-event\00", align 1
@s_sig_mot = private unnamed_addr constant [20 x i8] c"motion-notify-event\00", align 1
@s_sig_lve = private unnamed_addr constant [19 x i8] c"leave-notify-event\00", align 1
@s_sig_bp = private unnamed_addr constant [19 x i8] c"button-press-event\00", align 1
@s_sig_br = private unnamed_addr constant [21 x i8] c"button-release-event\00", align 1
@s_sig_kp = private unnamed_addr constant [16 x i8] c"key-press-event\00", align 1
@s_sig_fi = private unnamed_addr constant [15 x i8] c"focus-in-event\00", align 1
@s_sig_fo = private unnamed_addr constant [16 x i8] c"focus-out-event\00", align 1

; Focus cycle order: 0 (key_entry) -> 2 (free) -> 3 (pro) -> 4 (toggle) -> 5 (select) -> 6 (cancel) -> 7 (save) -> 1 (close)
@g_focus_order = private unnamed_addr constant [8 x i32] [i32 0, i32 2, i32 3, i32 4, i32 5, i32 6, i32 7, i32 1], align 4

@g_set_win = internal global ptr null, align 8
@g_set_da = internal global ptr null, align 8
@g_key_entry = internal global ptr null, align 8
@g_set_dark = internal global i32 0, align 4
@g_set_visible = internal global i32 0, align 4
@g_set_cur_kind = internal global i32 0, align 4

; Form model
@g_free_api = internal global i32 1, align 4
@g_launch_startup = internal global i32 0, align 4
@g_iface_idx = internal global i32 0, align 4
@g_set_msg_w = internal global [512 x i16] zeroinitializer, align 2

; Interaction state
@g_srects = internal global %struct.SettingsRects zeroinitializer, align 4
@g_slayout_lang = internal global i32 -1, align 4
@g_shover = internal global i32 0, align 4
@g_spress = internal global i32 0, align 4
@g_sfocus = internal global i32 0, align 4
@g_dd_open = internal global i32 0, align 4

; ============================================================================
; Helpers
; ============================================================================

define internal void @s_rectf(ptr %rf, float %l, float %t, float %r, float %b) minsize optsize nounwind {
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

define internal i32 @s_pt_in(ptr %rf, float %x, float %y) minsize optsize nounwind {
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

define internal ptr @iface_option_w(i32 %idx, i32 %lang) minsize optsize nounwind {
entry:
  switch i32 %idx, label %opt0 [
    i32 1, label %opt1
    i32 2, label %opt2
  ]
opt0:
  %sys = call ptr @ui_str_w(i32 27, i32 %lang)
  ret ptr %sys
opt1:
  ret ptr @w_english
opt2:
  ret ptr @w_korean
}

define internal void @invalidate_settings() minsize optsize nounwind {
entry:
  %da = load ptr, ptr @g_set_da, align 8
  %ok = icmp ne ptr %da, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  call void @gtk_widget_queue_draw(ptr %da)
  br label %done
done:
  ret void
}

define internal void @trigger_save() minsize optsize nounwind {
entry:
  %ku8 = alloca [256 x i8], align 1
  %ke = load ptr, ptr @g_key_entry, align 8
  %txt = call ptr @gtk_entry_get_text(ptr %ke)
  %c = call i32 @lml_str_copy(ptr %ku8, i32 256, ptr %txt)
  call void @lml_str_trim_inplace(ptr %ku8)
  %fr = load i32, ptr @g_free_api, align 4
  %st = load i32, ptr @g_launch_startup, align 4
  %il = load i32, ptr @g_iface_idx, align 4
  call void @app_on_settings_save(ptr %ku8, i32 %fr, i32 %st, i32 %il)
  ret void
}

; ============================================================================
; Layout Computation (430x482 logical px)
; ============================================================================

define internal void @settings_compute_layout() minsize optsize nounwind {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %lang = call i32 @i18n_current()

  ; cont_r = 430 - 24 = 406
  ; 0: Close button (32x32, top 16, right-aligned -> 374..406, 16..48)
  %r0 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0
  call void @s_rectf(ptr %r0, float 3.740000e+02, float 1.600000e+01, float 4.060000e+02, float 4.800000e+01)

  ; 1: Key TextField (24..406, 88..120)
  %r1 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 1
  call void @s_rectf(ptr %r1, float 2.400000e+01, float 8.800000e+01, float 4.060000e+02, float 1.200000e+02)

  ; 2 & 3: Free / Pro segmented buttons (y = 160..192, width 68 each)
  %r2 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 2
  %r3 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 3
  call void @s_rectf(ptr %r2, float 2.400000e+01, float 1.600000e+02, float 9.200000e+01, float 1.920000e+02)
  call void @s_rectf(ptr %r3, float 9.200000e+01, float 1.600000e+02, float 1.600000e+02, float 1.920000e+02)

  ; 4: ToggleSwitch (24..406, 276..308)
  %r4 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 4
  call void @s_rectf(ptr %r4, float 2.400000e+01, float 2.760000e+02, float 4.060000e+02, float 3.080000e+02)

  ; 5: SelectBox (24..204, 346..382)
  %r5 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 5
  call void @s_rectf(ptr %r5, float 2.400000e+01, float 3.460000e+02, float 2.040000e+02, float 3.820000e+02)

  ; 8: Dropdown overlay (24..204, 370..474)
  %r8 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 8
  call void @s_rectf(ptr %r8, float 2.400000e+01, float 3.700000e+02, float 2.040000e+02, float 4.740000e+02)

  ; 6 & 7: Cancel & Save ActionButtons (y = 422..458, right-aligned to 406, gap 8)
  %w_sv = call ptr @ui_str_w(i32 23, i32 %lang)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_sv, i32 0, ptr %tw, ptr %th)
  %sv_tw = load i32, ptr %tw, align 4
  %sv_wf = sitofp i32 %sv_tw to float
  %sv_w0 = fadd float %sv_wf, 2.800000e+01
  %sv_w = call float @lml_fmax(float %sv_w0, float 7.200000e+01)
  %sv_l = fsub float 4.060000e+02, %sv_w
  %r7 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7
  call void @s_rectf(ptr %r7, float %sv_l, float 4.220000e+02, float 4.060000e+02, float 4.580000e+02)

  %w_cn = call ptr @ui_str_w(i32 22, i32 %lang)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_cn, i32 0, ptr %tw, ptr %th)
  %cn_tw = load i32, ptr %tw, align 4
  %cn_wf = sitofp i32 %cn_tw to float
  %cn_w0 = fadd float %cn_wf, 2.800000e+01
  %cn_w = call float @lml_fmax(float %cn_w0, float 7.200000e+01)
  %cn_r = fsub float %sv_l, 8.0
  %cn_l = fsub float %cn_r, %cn_w
  %r6 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6
  call void @s_rectf(ptr %r6, float %cn_l, float 4.220000e+02, float %cn_r, float 4.580000e+02)

  store i32 %lang, ptr @g_slayout_lang, align 4
  ret void
}

define internal void @settings_ensure_layout() minsize optsize nounwind {
entry:
  %lang = call i32 @i18n_current()
  %cl = load i32, ptr @g_slayout_lang, align 4
  %fresh = icmp eq i32 %cl, %lang
  br i1 %fresh, label %done, label %recompute
recompute:
  call void @settings_compute_layout()
  br label %done
done:
  ret void
}

; ============================================================================
; Focus, Hit Testing & Activation
; ============================================================================

define internal void @settings_advance_focus(i32 %back) minsize optsize nounwind {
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
  br i1 %is_ed, label %foc_ed, label %foc_da
foc_ed:
  %ke = load ptr, ptr @g_key_entry, align 8
  call void @gtk_widget_grab_focus(ptr %ke)
  br label %inv
foc_da:
  %da = load ptr, ptr @g_set_da, align 8
  call void @gtk_widget_grab_focus(ptr %da)
  br label %inv
inv:
  call void @invalidate_settings()
  ret void
}

define internal i32 @settings_hit_test(float %x, float %y) minsize optsize nounwind {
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
  %ry0 = fsub float %y, 3.740000e+02
  %rf = fdiv float %ry0, 3.200000e+01
  %ri = fptosi float %rf to i32
  %rc = call i32 @lml_iclamp(i32 %ri, i32 0, i32 2)
  %id = add i32 %rc, 10
  ret i32 %id

chk_ctrls:
  %r0 = getelementptr %struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0
  %h0 = call i32 @s_pt_in(ptr %r0, float %x, float %y)
  %i0 = icmp ne i32 %h0, 0
  br i1 %i0, label %ret1, label %c2
ret1:
  ret i32 1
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

define internal void @settings_activate(i32 %id) minsize optsize nounwind {
entry:
  switch i32 %id, label %done [
    i32 1,  label %do_cancel
    i32 2,  label %do_free
    i32 3,  label %do_pro
    i32 4,  label %do_toggle
    i32 5,  label %do_select
    i32 6,  label %do_cancel
    i32 7,  label %do_save
    i32 10, label %pick0
    i32 11, label %pick1
    i32 12, label %pick2
  ]
do_cancel:
  store i32 0, ptr @g_dd_open, align 4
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
  %ndd = select i1 %dd0, i32 1, i32 0
  store i32 %ndd, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret void
do_save:
  store i32 0, ptr @g_dd_open, align 4
  call void @trigger_save()
  ret void
pick0:
  store i32 0, ptr @g_iface_idx, align 4
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret void
pick1:
  store i32 1, ptr @g_iface_idx, align 4
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret void
pick2:
  store i32 2, ptr @g_iface_idx, align 4
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret void
done:
  ret void
}

; ============================================================================
; Painting
; ============================================================================

define internal void @draw_segment(ptr %cr, ptr %c, ptr %pal, float %scf, i32 %dpi, float %l0, float %t0, float %r0, float %b0, ptr %lbl, i32 %checked, i32 %is_left, i32 %hov, i32 %prs, i32 %foc) minsize optsize nounwind {
entry:
  %l = fmul float %l0, %scf
  %t = fmul float %t0, %scf
  %r = fmul float %r0, %scf
  %b = fmul float %b0, %scf
  %rad6 = fmul float 6.0, %scf
  %half = fmul float 5.000000e-01, %scf

  %li = call i32 @lml_floor_i32(float %l)
  %ti = call i32 @lml_floor_i32(float %t)
  %ri = call i32 @lml_ceil_i32(float %r)
  %bi = call i32 @lml_ceil_i32(float %b)
  call void @lml_canvas_set_clip(ptr %c, i32 %li, i32 %ti, i32 %ri, i32 %bi)

  %is_l = icmp ne i32 %is_left, 0
  %rl_ext = fsub float %l, %rad6
  %rr_ext = fadd float %r, %rad6
  %dl = select i1 %is_l, float %l, float %rl_ext
  %dr = select i1 %is_l, float %rr_ext, float %r

  %is_chk = icmp ne i32 %checked, 0
  %is_hov = icmp ne i32 %hov, 0
  %is_prs = icmp ne i32 %prs, 0
  br i1 %is_chk, label %chk_style, label %unchk_style

chk_style:
  %pbg = call i32 @theme_rgb(ptr %pal, i32 14)
  call void @lml_canvas_fill_rrect(ptr %c, float %dl, float %t, float %dr, float %b, float %rad6, i32 %pbg, float 1.0)
  %fg_c = call i32 @theme_rgb(ptr %pal, i32 17)
  br label %draw_lbl

unchk_style:
  %bidx0 = select i1 %is_hov, i32 7, i32 6
  %bidx = select i1 %is_prs, i32 8, i32 %bidx0
  %bridx = select i1 %is_hov, i32 10, i32 9
  %bg = call i32 @theme_rgb(ptr %pal, i32 %bidx)
  %br = call i32 @theme_rgb(ptr %pal, i32 %bridx)
  call void @lml_canvas_fill_rrect(ptr %c, float %dl, float %t, float %dr, float %b, float %rad6, i32 %bg, float 1.0)
  %sl = fadd float %dl, %half
  %st = fadd float %t, %half
  %sr = fsub float %dr, %half
  %sb = fsub float %b, %half
  call void @lml_canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad6, float %scf, i32 %br, float 1.0)
  %fg_u = call i32 @theme_rgb(ptr %pal, i32 3)
  br label %draw_lbl

draw_lbl:
  %fg = phi i32 [ %fg_c, %chk_style ], [ %fg_u, %unchk_style ]
  call void @lml_canvas_reset_clip(ptr %c)
  %fid = select i1 %is_chk, i32 1, i32 0
  %lr = call i32 @lml_round_i32(float %l)
  %tr = call i32 @lml_round_i32(float %t)
  %rr = call i32 @lml_round_i32(float %r)
  %br_i = call i32 @lml_round_i32(float %b)
  call void @render_draw_text(ptr %cr, i32 %fid, i32 %dpi, ptr %lbl, i32 %lr, i32 %tr, i32 %rr, i32 %br_i, i32 %fg, i32 2085)
  %is_fc = icmp ne i32 %foc, 0
  br i1 %is_fc, label %dfoc, label %done
dfoc:
  call void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %scf)
  br label %done
done:
  ret void
}

define internal i32 @on_settings_draw(ptr %da, ptr %cr, ptr %data) minsize optsize nounwind {
entry:
  %pal = alloca %struct.Theme, align 4
  %canvas = alloca %struct.Canvas, align 8

  %sf = call i32 @linux_ui_widget_scale(ptr %da)
  %dpi = mul i32 %sf, 96
  %scf = sitofp i32 %sf to float
  %pw = mul i32 430, %sf
  %ph = mul i32 482, %sf
  %rad4 = fmul float 4.0, %scf
  %rad6 = fmul float 6.0, %scf
  %half = fmul float 5.000000e-01, %scf

  %dark = load i32, ptr @g_set_dark, align 4
  %lang = call i32 @i18n_current()
  call void @settings_ensure_layout()
  %memcr = call ptr @render_begin_frame(i32 %pw, i32 %ph, i32 %dpi, ptr %canvas)
  %ok = icmp ne ptr %memcr, null
  br i1 %ok, label %draw, label %done

draw:
  call void @theme_build(ptr %pal, i32 %dark)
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

  %hov = load i32, ptr @g_shover, align 4
  %prs = load i32, ptr @g_spress, align 4
  %foc = load i32, ptr @g_sfocus, align 4

  ; Common scaled horizontal columns
  %x24 = mul i32 24, %sf
  %x366 = mul i32 366, %sf
  %x406 = mul i32 406, %sf

  ; Title: "Settings" (y = 16..48)
  %y16 = mul i32 16, %sf
  %y48 = mul i32 48, %sf
  %w_set = call ptr @ui_str_w(i32 3, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 3, i32 %dpi, ptr %w_set, i32 %x24, i32 %y16, i32 %x366, i32 %y48, i32 %txt, i32 2084)

  ; Close IconButton (id 1)
  %c_l0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 0), align 4
  %c_t0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 1), align 4
  %c_r0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 2), align 4
  %c_b0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 0, i32 3), align 4
  %c_l = fmul float %c_l0, %scf
  %c_t = fmul float %c_t0, %scf
  %c_r = fmul float %c_r0, %scf
  %c_b = fmul float %c_b0, %scf
  %c_hv = icmp eq i32 %hov, 1
  %c_pr = icmp eq i32 %prs, 1
  %c_fc = icmp eq i32 %foc, 1
  %c_hvi = zext i1 %c_hv to i32
  %c_pri = zext i1 %c_pr to i32
  %c_fci = zext i1 %c_fc to i32
  call void @render_draw_icon_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %c_l, float %c_t, float %c_r, float %c_b, i16 59153, i32 %c_hvi, i32 %c_pri, i32 %c_fci)

  ; FieldLabel: "DeepL API key" (y = 64..82)
  %y64 = mul i32 64, %sf
  %y82 = mul i32 82, %sf
  %w_ak = call ptr @ui_str_w(i32 16, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr %w_ak, i32 %x24, i32 %y64, i32 %x406, i32 %y82, i32 %txt, i32 2084)

  ; Key TextField frame (rect 1: 24..406, 88..120)
  %f24 = fmul float 2.400000e+01, %scf
  %f406 = fmul float 4.060000e+02, %scf
  %f88 = fmul float 8.800000e+01, %scf
  %f120 = fmul float 1.200000e+02, %scf
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f24, float %f88, float %f406, float %f120, float %rad6, i32 %surf, float 1.0)
  %ke = load ptr, ptr @g_key_entry, align 8
  %k_foc_i = call i32 @gtk_widget_has_focus(ptr %ke)
  %k_foc = icmp ne i32 %k_foc_i, 0
  %k_bdr = select i1 %k_foc, i32 %act_br, i32 %bdr
  %kf_l = fadd float %f24, %half
  %kf_t = fadd float %f88, %half
  %kf_r = fsub float %f406, %half
  %kf_b = fsub float %f120, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %kf_l, float %kf_t, float %kf_r, float %kf_b, float %rad6, float %scf, i32 %k_bdr, float 1.0)

  ; FieldLabel: "API plan" (y = 136..154)
  %y136 = mul i32 136, %sf
  %y154 = mul i32 154, %sf
  %w_pl = call ptr @ui_str_w(i32 18, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr %w_pl, i32 %x24, i32 %y136, i32 %x406, i32 %y154, i32 %txt, i32 2084)

  ; Free (id 2) & Pro (id 3) SegmentButtons
  %fr_val = load i32, ptr @g_free_api, align 4
  %is_fr = icmp ne i32 %fr_val, 0
  %fr_chk = zext i1 %is_fr to i32
  %pr_chk = select i1 %is_fr, i32 0, i32 1

  %f_hv = icmp eq i32 %hov, 2
  %f_pr = icmp eq i32 %prs, 2
  %f_fc = icmp eq i32 %foc, 2
  %f_hvi = zext i1 %f_hv to i32
  %f_pri = zext i1 %f_pr to i32
  %f_fci = zext i1 %f_fc to i32
  call void @draw_segment(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float 2.400000e+01, float 1.600000e+02, float 9.200000e+01, float 1.920000e+02, ptr @w_free, i32 %fr_chk, i32 1, i32 %f_hvi, i32 %f_pri, i32 %f_fci)

  %p_hv = icmp eq i32 %hov, 3
  %p_pr = icmp eq i32 %prs, 3
  %p_fc = icmp eq i32 %foc, 3
  %p_hvi = zext i1 %p_hv to i32
  %p_pri = zext i1 %p_pr to i32
  %p_fci = zext i1 %p_fc to i32
  call void @draw_segment(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float 9.200000e+01, float 1.600000e+02, float 1.600000e+02, float 1.920000e+02, ptr @w_pro, i32 %pr_chk, i32 0, i32 %p_hvi, i32 %p_pri, i32 %p_fci)

  ; Privacy notice (y = 204..242)
  %y204 = mul i32 204, %sf
  %y242 = mul i32 242, %sf
  %w_pn = call ptr @ui_str_w(i32 19, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 2, i32 %dpi, ptr %w_pn, i32 %x24, i32 %y204, i32 %x406, i32 %y242, i32 %mut, i32 2064)

  ; FieldLabel: "Startup" (y = 252..270)
  %y252 = mul i32 252, %sf
  %y270 = mul i32 270, %sf
  %w_st = call ptr @ui_str_w(i32 20, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr %w_st, i32 %x24, i32 %y252, i32 %x406, i32 %y270, i32 %txt, i32 2084)

  ; ToggleSwitch (id 4: 24..406, 276..308)
  %tg_chk = load i32, ptr @g_launch_startup, align 4
  %tg_hv = icmp eq i32 %hov, 4
  %tg_pr = icmp eq i32 %prs, 4
  %tg_fc = icmp eq i32 %foc, 4
  %tg_hvi = zext i1 %tg_hv to i32
  %tg_pri = zext i1 %tg_pr to i32
  %tg_fci = zext i1 %tg_fc to i32
  %w_ls = call ptr @ui_str_w(i32 21, i32 %lang)
  %f276 = fmul float 2.760000e+02, %scf
  %f308 = fmul float 3.080000e+02, %scf
  call void @render_draw_toggle_switch(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %f24, float %f276, float %f406, float %f308, ptr %w_ls, i32 %tg_chk, i32 %tg_hvi, i32 %tg_pri, i32 %tg_fci)

  ; FieldLabel: "Interface language" (y = 322..340)
  %y322 = mul i32 322, %sf
  %y340 = mul i32 340, %sf
  %w_il = call ptr @ui_str_w(i32 26, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr %w_il, i32 %x24, i32 %y322, i32 %x406, i32 %y340, i32 %txt, i32 2084)

  ; SelectBox (id 5: 24..204, 346..382)
  %sb_hv = icmp eq i32 %hov, 5
  %sb_pr = icmp eq i32 %prs, 5
  %sb_fc = icmp eq i32 %foc, 5
  %sbg_idx0 = select i1 %sb_hv, i32 7, i32 6
  %sbg_idx = select i1 %sb_pr, i32 8, i32 %sbg_idx0
  %sbr_idx = select i1 %sb_hv, i32 10, i32 9
  %sbg = call i32 @theme_rgb(ptr %pal, i32 %sbg_idx)
  %sbr = call i32 @theme_rgb(ptr %pal, i32 %sbr_idx)
  %f204 = fmul float 2.040000e+02, %scf
  %f346 = fmul float 3.460000e+02, %scf
  %f382 = fmul float 3.820000e+02, %scf
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f24, float %f346, float %f204, float %f382, float %rad6, i32 %sbg, float 1.0)
  %sbs_l = fadd float %f24, %half
  %sbs_t = fadd float %f346, %half
  %sbs_r = fsub float %f204, %half
  %sbs_b = fsub float %f382, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %sbs_l, float %sbs_t, float %sbs_r, float %sbs_b, float %rad6, float %scf, i32 %sbr, float 1.0)
  %iidx = load i32, ptr @g_iface_idx, align 4
  %opt_w = call ptr @iface_option_w(i32 %iidx, i32 %lang)
  %x36 = mul i32 36, %sf
  %x178 = mul i32 178, %sf
  %x194 = mul i32 194, %sf
  %y346 = mul i32 346, %sf
  %y382 = mul i32 382, %sf
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %opt_w, i32 %x36, i32 %y346, i32 %x178, i32 %y382, i32 %txt, i32 34852)
  call void @render_draw_glyph(ptr %memcr, i32 6, i32 %dpi, i16 59149, i32 %x178, i32 %y346, i32 %x194, i32 %y382, i32 %txt)
  br i1 %sb_fc, label %sb_dfoc, label %chk_msg
sb_dfoc:
  call void @render_draw_focus_ring(ptr %canvas, ptr %pal, float %f24, float %f346, float %f204, float %f382, float %scf)
  br label %chk_msg

chk_msg:
  %m0 = load i16, ptr @g_set_msg_w, align 2
  %has_m = icmp ne i16 %m0, 0
  br i1 %has_m, label %draw_msg, label %draw_footer
draw_msg:
  %y386 = mul i32 386, %sf
  %y420 = mul i32 420, %sf
  call void @render_draw_text(ptr %memcr, i32 2, i32 %dpi, ptr @g_set_msg_w, i32 %x24, i32 %y386, i32 %x406, i32 %y420, i32 %dng, i32 2064)
  br label %draw_footer

draw_footer:
  %cn_l0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 0), align 4
  %cn_t0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 1), align 4
  %cn_r0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 2), align 4
  %cn_b0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 6, i32 3), align 4
  %cn_l = fmul float %cn_l0, %scf
  %cn_t = fmul float %cn_t0, %scf
  %cn_r = fmul float %cn_r0, %scf
  %cn_b = fmul float %cn_b0, %scf
  %vr_i = call i32 @lml_round_i32(float %cn_l)
  %y422 = mul i32 422, %sf
  %y458 = mul i32 458, %sf
  call void @render_draw_text(ptr %memcr, i32 2, i32 %dpi, ptr @s_dp_app_ver, i32 %x24, i32 %y422, i32 %vr_i, i32 %y458, i32 %mut, i32 2084)

  ; Cancel button (id 6)
  %cn_hv = icmp eq i32 %hov, 6
  %cn_pr = icmp eq i32 %prs, 6
  %cn_fc = icmp eq i32 %foc, 6
  %cn_hvi = zext i1 %cn_hv to i32
  %cn_pri = zext i1 %cn_pr to i32
  %cn_fci = zext i1 %cn_fc to i32
  %w_cn = call ptr @ui_str_w(i32 22, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %cn_l, float %cn_t, float %cn_r, float %cn_b, ptr %w_cn, i16 0, i32 0, i32 1, i32 %cn_hvi, i32 %cn_pri, i32 %cn_fci)

  ; Save button (id 7, primary)
  %sv_l0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 0), align 4
  %sv_t0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 1), align 4
  %sv_r0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 2), align 4
  %sv_b0 = load float, ptr getelementptr (%struct.SettingsRects, ptr @g_srects, i64 0, i32 0, i64 7, i32 3), align 4
  %sv_l = fmul float %sv_l0, %scf
  %sv_t = fmul float %sv_t0, %scf
  %sv_r = fmul float %sv_r0, %scf
  %sv_b = fmul float %sv_b0, %scf
  %sv_hv = icmp eq i32 %hov, 7
  %sv_pr = icmp eq i32 %prs, 7
  %sv_fc = icmp eq i32 %foc, 7
  %sv_hvi = zext i1 %sv_hv to i32
  %sv_pri = zext i1 %sv_pr to i32
  %sv_fci = zext i1 %sv_fc to i32
  %w_sv = call ptr @ui_str_w(i32 23, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %sv_l, float %sv_t, float %sv_r, float %sv_b, ptr %w_sv, i16 0, i32 1, i32 1, i32 %sv_hvi, i32 %sv_pri, i32 %sv_fci)

  ; Interface language dropdown overlay (when open)
  %dd_o = load i32, ptr @g_dd_open, align 4
  %is_ddo = icmp ne i32 %dd_o, 0
  br i1 %is_ddo, label %draw_dd, label %blit

draw_dd:
  %f26 = fmul float 2.600000e+01, %scf
  %f372 = fmul float 3.720000e+02, %scf
  %f206 = fmul float 2.060000e+02, %scf
  %f476 = fmul float 4.760000e+02, %scf
  %f370 = fmul float 3.700000e+02, %scf
  %f474 = fmul float 4.740000e+02, %scf
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f26, float %f372, float %f206, float %f476, float %rad6, i32 0, float 0x3FC99999A0000000)
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f24, float %f370, float %f204, float %f474, float %rad6, i32 %surf, float 1.0)
  %bb_col = call i32 @theme_rgb(ptr %pal, i32 9)
  %dd_sl = fadd float %f24, %half
  %dd_st = fadd float %f370, %half
  %dd_sr = fsub float %f204, %half
  %dd_sb = fsub float %f474, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %dd_sl, float %dd_st, float %dd_sr, float %dd_sb, float %rad6, float %scf, i32 %bb_col, float 1.0)
  %f28 = fmul float 2.800000e+01, %scf
  %f200 = fmul float 2.000000e+02, %scf
  %x32 = mul i32 32, %sf
  %x52 = mul i32 52, %sf
  %x56 = mul i32 56, %sf
  %x200 = mul i32 200, %sf
  br label %dd_loop

dd_loop:
  %oi = phi i32 [ 0, %draw_dd ], [ %oi1, %dd_next ]
  %oif = sitofp i32 %oi to float
  %oy0 = fmul float %oif, 3.200000e+01
  %ot0 = fadd float 3.740000e+02, %oy0
  %ob0 = fadd float %ot0, 3.200000e+01
  %ot = fmul float %ot0, %scf
  %ob = fmul float %ob0, %scf
  %ot_i = call i32 @lml_round_i32(float %ot)
  %ob_i = call i32 @lml_round_i32(float %ob)
  %is_sel = icmp eq i32 %oi, %iidx
  %hid = add i32 %oi, 10
  %is_hv = icmp eq i32 %hov, %hid
  br i1 %is_sel, label %dd_sel, label %dd_chkhv
dd_sel:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f28, float %ot, float %f200, float %ob, float %rad4, i32 %act_bg, float 1.0)
  call void @render_draw_glyph(ptr %memcr, i32 5, i32 %dpi, i16 59198, i32 %x32, i32 %ot_i, i32 %x52, i32 %ob_i, i32 %txt)
  br label %dd_txt
dd_chkhv:
  br i1 %is_hv, label %dd_hv, label %dd_txt
dd_hv:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %f28, float %ot, float %f200, float %ob, float %rad4, i32 %hov_bg, float 1.0)
  br label %dd_txt
dd_txt:
  %ow = call ptr @iface_option_w(i32 %oi, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %ow, i32 %x56, i32 %ot_i, i32 %x200, i32 %ob_i, i32 %txt, i32 2084)
  br label %dd_next
dd_next:
  %oi1 = add i32 %oi, 1
  %more = icmp slt i32 %oi1, 3
  br i1 %more, label %dd_loop, label %blit

blit:
  call void @render_end_frame_rounded(ptr %cr, i32 430, i32 482, double 8.0, i32 %bdr)
  br label %done

done:
  ret i32 0
}

; ============================================================================
; Event Callbacks
; ============================================================================

define internal void @set_update_cursor(ptr %da, i32 %hov) minsize optsize nounwind {
entry:
  %is_b = icmp sgt i32 %hov, 0
  %nk = zext i1 %is_b to i32
  %ok = load i32, ptr @g_set_cur_kind, align 4
  %chg = icmp ne i32 %nk, %ok
  br i1 %chg, label %set_c, label %done
set_c:
  store i32 %nk, ptr @g_set_cur_kind, align 4
  call void @linux_ui_set_cursor(ptr %da, i32 %nk)
  br label %done
done:
  ret void
}

define internal i32 @on_set_delete(ptr %win, ptr %ev, ptr %data) minsize optsize nounwind {
  call void @app_on_settings_cancel()
  ret i32 1
}

define internal i32 @on_set_motion(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %xf = fptrunc double %xd to float
  %yf = fptrunc double %yd to float
  %nh = call i32 @settings_hit_test(float %xf, float %yf)
  call void @set_update_cursor(ptr %da, i32 %nh)
  %oh = load i32, ptr @g_shover, align 4
  %chg = icmp ne i32 %nh, %oh
  br i1 %chg, label %upd, label %done
upd:
  store i32 %nh, ptr @g_shover, align 4
  call void @invalidate_settings()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_set_leave(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
  store i32 0, ptr @g_shover, align 4
  call void @set_update_cursor(ptr %da, i32 0)
  call void @invalidate_settings()
  ret i32 0
}

define internal i32 @on_set_btn_press(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %bp = getelementptr i8, ptr %ev, i64 52
  %btn = load i32, ptr %bp, align 4
  %is_l = icmp eq i32 %btn, 1
  br i1 %is_l, label %handle, label %ignore
handle:
  %tp = getelementptr i8, ptr %ev, i64 20
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xrp = getelementptr i8, ptr %ev, i64 64
  %yrp = getelementptr i8, ptr %ev, i64 72
  %tm = load i32, ptr %tp, align 4
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %xrd = load double, ptr %xrp, align 8
  %yrd = load double, ptr %yrp, align 8
  %xf = fptrunc double %xd to float
  %yf = fptrunc double %yd to float
  %rx = fptosi double %xrd to i32
  %ry = fptosi double %yrd to i32
  %hit = call i32 @settings_hit_test(float %xf, float %yf)

  %dd = load i32, ptr @g_dd_open, align 4
  %is_dd = icmp ne i32 %dd, 0
  br i1 %is_dd, label %dd_clk, label %chk_hit
dd_clk:
  %in_opt = icmp sge i32 %hit, 10
  br i1 %in_opt, label %pick_opt, label %close_dd
pick_opt:
  call void @settings_activate(i32 %hit)
  ret i32 1
close_dd:
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret i32 1

chk_hit:
  %is_bg = icmp eq i32 %hit, 0
  br i1 %is_bg, label %do_move, label %do_press
do_move:
  %win = load ptr, ptr @g_set_win, align 8
  call void @gtk_window_begin_move_drag(ptr %win, i32 1, i32 %rx, i32 %ry, i32 %tm)
  ret i32 1
do_press:
  call void @gtk_widget_grab_focus(ptr %da)
  store i32 %hit, ptr @g_sfocus, align 4
  store i32 %hit, ptr @g_spress, align 4
  call void @invalidate_settings()
  ret i32 1
ignore:
  ret i32 0
}

define internal i32 @on_set_btn_release(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %pr = load i32, ptr @g_spress, align 4
  %had = icmp ne i32 %pr, 0
  br i1 %had, label %fin, label %done
fin:
  store i32 0, ptr @g_spress, align 4
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %xf = fptrunc double %xd to float
  %yf = fptrunc double %yd to float
  %uhit = call i32 @settings_hit_test(float %xf, float %yf)
  call void @invalidate_settings()
  %match = icmp eq i32 %uhit, %pr
  br i1 %match, label %act, label %done
act:
  call void @settings_activate(i32 %pr)
  ret i32 1
done:
  ret i32 0
}

define internal i32 @on_set_key_press(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %sp = getelementptr i8, ptr %ev, i64 24
  %kp = getelementptr i8, ptr %ev, i64 28
  %st = load i32, ptr %sp, align 4
  %kv = load i32, ptr %kp, align 4
  %sh_m = and i32 %st, 1
  %sh_b = icmp ne i32 %sh_m, 0
  %sh_i = zext i1 %sh_b to i32

  switch i32 %kv, label %ret0 [
    i32 65307, label %sk_esc
    i32 65289, label %sk_tab
    i32 65056, label %sk_stab
    i32 32,    label %sk_act
    i32 65293, label %sk_act
    i32 65421, label %sk_act
    i32 65362, label %sk_up
    i32 65364, label %sk_dn
  ]

sk_esc:
  %dd_e = load i32, ptr @g_dd_open, align 4
  %is_dde = icmp ne i32 %dd_e, 0
  br i1 %is_dde, label %close_dd_e, label %do_can_e
close_dd_e:
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret i32 1
do_can_e:
  call void @app_on_settings_cancel()
  ret i32 1

sk_tab:
  store i32 0, ptr @g_dd_open, align 4
  call void @settings_advance_focus(i32 %sh_i)
  ret i32 1

sk_stab:
  store i32 0, ptr @g_dd_open, align 4
  call void @settings_advance_focus(i32 1)
  ret i32 1

sk_act:
  %dd_a = load i32, ptr @g_dd_open, align 4
  %is_dda = icmp ne i32 %dd_a, 0
  br i1 %is_dda, label %close_dd_e, label %act_cur
act_cur:
  %fc = load i32, ptr @g_sfocus, align 4
  call void @settings_activate(i32 %fc)
  ret i32 1

sk_up:
  %dd_u = load i32, ptr @g_dd_open, align 4
  %is_ddu = icmp ne i32 %dd_u, 0
  br i1 %is_ddu, label %step_up, label %ret0
step_up:
  %iu0 = load i32, ptr @g_iface_idx, align 4
  %iu1 = add i32 %iu0, 2
  %iu2 = srem i32 %iu1, 3
  store i32 %iu2, ptr @g_iface_idx, align 4
  call void @invalidate_settings()
  ret i32 1

sk_dn:
  %dd_d = load i32, ptr @g_dd_open, align 4
  %is_ddd = icmp ne i32 %dd_d, 0
  br i1 %is_ddd, label %step_dn, label %ret0
step_dn:
  %id0 = load i32, ptr @g_iface_idx, align 4
  %id1 = add i32 %id0, 1
  %id2 = srem i32 %id1, 3
  store i32 %id2, ptr @g_iface_idx, align 4
  call void @invalidate_settings()
  ret i32 1

ret0:
  ret i32 0
}

define internal i32 @on_key_entry_kp(ptr %entry_w, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %sp = getelementptr i8, ptr %ev, i64 24
  %kp = getelementptr i8, ptr %ev, i64 28
  %st = load i32, ptr %sp, align 4
  %kv = load i32, ptr %kp, align 4
  %sh_m = and i32 %st, 1
  %sh_b = icmp ne i32 %sh_m, 0
  %sh_i = zext i1 %sh_b to i32

  switch i32 %kv, label %ret0 [
    i32 65307, label %ke_esc
    i32 65293, label %ke_ent
    i32 65421, label %ke_ent
    i32 65289, label %ke_tab
    i32 65056, label %ke_stab
  ]
ke_esc:
  call void @app_on_settings_cancel()
  ret i32 1
ke_ent:
  call void @trigger_save()
  ret i32 1
ke_tab:
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_advance_focus(i32 %sh_i)
  ret i32 1
ke_stab:
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_advance_focus(i32 1)
  ret i32 1
ret0:
  ret i32 0
}

define internal i32 @on_key_focus_in(ptr %entry_w, ptr %ev, ptr %data) minsize optsize nounwind {
  store i32 0, ptr @g_sfocus, align 4
  store i32 0, ptr @g_dd_open, align 4
  call void @invalidate_settings()
  ret i32 0
}

define internal i32 @on_key_focus_out(ptr %entry_w, ptr %ev, ptr %data) minsize optsize nounwind {
  call void @invalidate_settings()
  ret i32 0
}

; ============================================================================
; Public API (matching settings.ll)
; ============================================================================

define dso_local i32 @settings_win_init(ptr %hinst) minsize optsize nounwind {
entry:
  call void @linux_ui_ensure_css()
  %win = call ptr @gtk_window_new(i32 0)
  %ok = icmp ne ptr %win, null
  br i1 %ok, label %setup, label %ret0

setup:
  store ptr %win, ptr @g_set_win, align 8
  call void @gtk_window_set_decorated(ptr %win, i32 0)
  call void @gtk_window_set_resizable(ptr %win, i32 0)
  call void @gtk_window_set_keep_above(ptr %win, i32 1)
  call void @gtk_window_set_skip_taskbar_hint(ptr %win, i32 1)
  call void @gtk_window_set_skip_pager_hint(ptr %win, i32 1)
  call void @gtk_window_set_type_hint(ptr %win, i32 1) ; DIALOG
  call void @gtk_window_set_position(ptr %win, i32 1) ; GTK_WIN_POS_CENTER
  call void @gtk_window_set_default_size(ptr %win, i32 430, i32 482)
  call void @linux_ui_setup_rgba(ptr %win)

  %ov = call ptr @gtk_overlay_new()
  call void @gtk_container_add(ptr %win, ptr %ov)

  %da = call ptr @gtk_drawing_area_new()
  store ptr %da, ptr @g_set_da, align 8
  call void @gtk_widget_set_size_request(ptr %da, i32 430, i32 482)
  call void @gtk_widget_set_can_focus(ptr %da, i32 1)
  call void @gtk_widget_add_events(ptr %da, i32 2129668)
  call void @gtk_container_add(ptr %ov, ptr %da)

  %ke = call ptr @gtk_entry_new()
  store ptr %ke, ptr @g_key_entry, align 8
  call void @gtk_entry_set_has_frame(ptr %ke, i32 0)
  call void @gtk_entry_set_visibility(ptr %ke, i32 0) ; password field
  call void @gtk_widget_set_halign(ptr %ke, i32 0) ; FILL
  call void @gtk_widget_set_valign(ptr %ke, i32 1) ; START
  call void @gtk_widget_set_margin_start(ptr %ke, i32 32)
  call void @gtk_widget_set_margin_end(ptr %ke, i32 32)
  call void @gtk_widget_set_margin_top(ptr %ke, i32 93)
  call void @gtk_widget_set_size_request(ptr %ke, i32 -1, i32 22)
  call void @gtk_overlay_add_overlay(ptr %ov, ptr %ke)
  call void @linux_ui_style_entry(ptr %ke, i32 0)

  call void @gtk_widget_show(ptr %da)
  call void @gtk_widget_show(ptr %ke)
  call void @gtk_widget_show(ptr %ov)

  %s1 = call i64 @g_signal_connect_data(ptr %win, ptr @s_sig_del, ptr @on_set_delete, ptr null, ptr null, i32 0)
  %s2 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_draw, ptr @on_settings_draw, ptr null, ptr null, i32 0)
  %s3 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_mot, ptr @on_set_motion, ptr null, ptr null, i32 0)
  %s4 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_lve, ptr @on_set_leave, ptr null, ptr null, i32 0)
  %s5 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_bp, ptr @on_set_btn_press, ptr null, ptr null, i32 0)
  %s6 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_br, ptr @on_set_btn_release, ptr null, ptr null, i32 0)
  %s7 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_kp, ptr @on_set_key_press, ptr null, ptr null, i32 0)
  %s8 = call i64 @g_signal_connect_data(ptr %ke, ptr @s_sig_kp, ptr @on_key_entry_kp, ptr null, ptr null, i32 0)
  %s9 = call i64 @g_signal_connect_data(ptr %ke, ptr @s_sig_fi, ptr @on_key_focus_in, ptr null, ptr null, i32 0)
  %s10 = call i64 @g_signal_connect_data(ptr %ke, ptr @s_sig_fo, ptr @on_key_focus_out, ptr null, ptr null, i32 0)

  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @settings_win_is_visible() minsize optsize nounwind {
  %v = load i32, ptr @g_set_visible, align 4
  ret i32 %v
}

define dso_local void @settings_win_set_dark_mode(i32 %dark) minsize optsize nounwind {
  store i32 %dark, ptr @g_set_dark, align 4
  %ke = load ptr, ptr @g_key_entry, align 8
  call void @linux_ui_style_entry(ptr %ke, i32 %dark)
  call void @invalidate_settings()
  ret void
}

define dso_local void @settings_win_set_message(ptr %msg_w) minsize optsize nounwind {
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

define dso_local void @settings_win_show(ptr %anchor, ptr %api_key_u8, i32 %free_api, i32 %launch_startup, i32 %iface_idx, ptr %msg_w) minsize optsize nounwind {
entry:
  %ttl_u8 = alloca [128 x i8], align 1
  %ph_u8 = alloca [256 x i8], align 1
  %x = alloca i32, align 4
  %y = alloca i32, align 4
  %w = alloca i32, align 4
  %h = alloca i32, align 4

  %win = load ptr, ptr @g_set_win, align 8
  %has = icmp ne ptr %win, null
  br i1 %has, label %show, label %done

show:
  store i32 %free_api, ptr @g_free_api, align 4
  store i32 %launch_startup, ptr @g_launch_startup, align 4
  store i32 %iface_idx, ptr @g_iface_idx, align 4
  store i32 0, ptr @g_dd_open, align 4
  store i32 0, ptr @g_shover, align 4
  store i32 0, ptr @g_spress, align 4
  store i32 0, ptr @g_sfocus, align 4
  call void @settings_win_set_message(ptr %msg_w)

  ; Localized window title & API key placeholder
  %lang = call i32 @i18n_current()
  %ttl_w = call ptr @ui_str_w(i32 15, i32 %lang)
  %ttl_wl = call i32 @lml_wstr_len(ptr %ttl_w)
  %ttl_ul = call i32 @lml_utf16_to_utf8_buf(ptr %ttl_w, i32 %ttl_wl, ptr %ttl_u8, i32 128)
  call void @gtk_window_set_title(ptr %win, ptr %ttl_u8)

  %ph_w = call ptr @ui_str_w(i32 17, i32 %lang)
  %ph_wl = call i32 @lml_wstr_len(ptr %ph_w)
  %ph_ul = call i32 @lml_utf16_to_utf8_buf(ptr %ph_w, i32 %ph_wl, ptr %ph_u8, i32 256)
  %ke = load ptr, ptr @g_key_entry, align 8
  call void @gtk_entry_set_placeholder_text(ptr %ke, ptr %ph_u8)

  %has_k = icmp ne ptr %api_key_u8, null
  %kptr = select i1 %has_k, ptr %api_key_u8, ptr @s_empty
  call void @gtk_entry_set_text(ptr %ke, ptr %kptr)

  ; Center on anchor work area (X11) + GTK_WIN_POS_CENTER (Wayland)
  %wa = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 2
  call void @place_center(ptr %wa, float 4.300000e+02, float 4.820000e+02, ptr %x, ptr %y, ptr %w, ptr %h)
  %px = load i32, ptr %x, align 4
  %py = load i32, ptr %y, align 4
  call void @gtk_window_move(ptr %win, i32 %px, i32 %py)

  call void @settings_compute_layout()
  store i32 1, ptr @g_set_visible, align 4
  call void @gtk_widget_show(ptr %win)
  call void @gtk_window_present(ptr %win)
  call void @gtk_widget_grab_focus(ptr %ke)
  call void @gtk_editable_set_position(ptr %ke, i32 -1)
  call void @invalidate_settings()
  br label %done
done:
  ret void
}

define dso_local void @settings_win_hide() minsize optsize nounwind {
entry:
  %win = load ptr, ptr @g_set_win, align 8
  %has = icmp ne ptr %win, null
  br i1 %has, label %do_hide, label %done
do_hide:
  store i32 0, ptr @g_set_visible, align 4
  store i32 0, ptr @g_dd_open, align 4
  call void @gtk_widget_hide(ptr %win)
  br label %done
done:
  ret void
}

define dso_local void @settings_win_detach_fonts() minsize optsize nounwind {
  ret void
}
