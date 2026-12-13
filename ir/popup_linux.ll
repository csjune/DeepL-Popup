; popup_linux.ll -- Linux GTK3 + lml/gfx hybrid main translation popup window
; and Wayland-native GtkPopover language picker menu.
; Custom Fluent chrome (card, tabs, buttons, spinner, grip, tooltip, toast,
; virtual language list & scrollbar) is rendered via portable render.ll +
; render_linux.ll; selectable translated text uses native GtkTextView and
; language search uses native GtkEntry for full Wayland/X11 & Korean IME support.

%struct.Rect = type { i32, i32, i32, i32 }
%struct.RectF = type { float, float, float, float }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }

; Popup computed hit rects (in logical px, dpi = 96, scale = 1.0)
; 0: tab, 1: btn_settings, 2: btn_close, 3: btn_trigger, 4: result_box,
; 5: btn_copy, 6: btn_replace, 7: btn_retry, 8: btn_open_settings, 9: grip
%struct.PopupRects = type { [10 x %struct.RectF] }

; Virtual row in language picker: kind (0=header, 1=lang), index (0=sug/1=all or lang_idx)
%struct.MenuRow = type { i32, i32 }

; Shared state from state_placement.ll
@g_languages = external global [256 x %struct.LangEntry]
@g_language_count = external global i32

; Callbacks into tray_main_linux.ll (stubbed in test_runner_linux.ll)
declare void @app_on_popup_hide()
declare void @app_on_popup_settings()
declare void @app_on_popup_language_selected(ptr)
declare void @app_on_popup_copy()
declare void @app_on_popup_replace()
declare void @app_on_popup_retry()

; Runtime / i18n / state / placement / render imports
declare ptr @memset(ptr, i32, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare float @lml_fmin(float, float)
declare float @lml_fmax(float, float)
declare float @lml_fclamp(float, float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_round_i32(float)
declare i32 @lml_str_len(ptr)
declare i32 @lml_str_eq_icase(ptr, ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare ptr @lml_utf16_to_utf8_alloc(ptr, ptr)
declare i32 @i18n_current()
declare ptr @ui_str_w(i32, i32)
declare ptr @msg_static_w(i32, i32)
declare ptr @state_target_language()
declare void @state_filter_languages(ptr, ptr, ptr, ptr, ptr)
declare void @place_popup(i32, i32, ptr, float, float, ptr, ptr, ptr, ptr)

declare i32 @lml_color_over(i32, float, i32)
declare i32 @theme_rgb(ptr, i32)
declare float @theme_a(ptr, i32)
declare void @theme_build(ptr, i32)
declare void @lml_canvas_set_clip(ptr, i32, i32, i32, i32)
declare void @lml_canvas_reset_clip(ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rect(ptr, float, float, float, float, i32, float)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @canvas_draw_spinner(ptr, float, float, float, float, i32, i32)
declare void @canvas_draw_resize_grip(ptr, float, float, float, i32)
declare ptr @render_begin_frame(i32, i32, i32, ptr)
declare void @render_end_frame_rounded(ptr, i32, i32, double, i32)
declare void @render_blit_rounded_at(ptr, double, double, i32, i32, double, i32, i32)
declare void @render_clip_push(ptr, i32, i32, i32, i32)
declare void @render_clip_pop(ptr)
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

; GTK3 / GDK3 / GLib / GObject imports
declare ptr @gtk_window_new(i32)
declare void @gtk_window_set_title(ptr, ptr)
declare void @gtk_window_set_titlebar(ptr, ptr)
declare void @gtk_window_set_decorated(ptr, i32)
declare void @gtk_window_set_resizable(ptr, i32)
declare void @gtk_window_set_keep_above(ptr, i32)
declare void @gtk_window_set_skip_taskbar_hint(ptr, i32)
declare void @gtk_window_set_skip_pager_hint(ptr, i32)
declare void @gtk_window_set_type_hint(ptr, i32)
declare void @gtk_window_set_position(ptr, i32)
declare void @gtk_window_set_default_size(ptr, i32, i32)
declare void @gtk_window_set_geometry_hints(ptr, ptr, ptr, i32)
declare void @gtk_window_resize(ptr, i32, i32)
declare void @gtk_window_move(ptr, i32, i32)
declare void @gtk_window_present(ptr)
declare i32 @gtk_window_is_active(ptr)
declare void @gtk_window_begin_move_drag(ptr, i32, i32, i32, i32)
declare void @gtk_window_begin_resize_drag(ptr, i32, i32, i32, i32, i32)

declare ptr @gtk_box_new(i32, i32)
declare ptr @gtk_overlay_new()
declare void @gtk_overlay_add_overlay(ptr, ptr)
declare ptr @gtk_drawing_area_new()
declare ptr @gtk_scrolled_window_new(ptr, ptr)
declare void @gtk_scrolled_window_set_policy(ptr, i32, i32)
declare void @gtk_scrolled_window_set_shadow_type(ptr, i32)
declare ptr @gtk_scrolled_window_get_vadjustment(ptr)
declare void @gtk_adjustment_set_value(ptr, double)
declare ptr @gtk_text_view_new()
declare void @gtk_text_view_set_editable(ptr, i32)
declare void @gtk_text_view_set_cursor_visible(ptr, i32)
declare void @gtk_text_view_set_wrap_mode(ptr, i32)
declare ptr @gtk_text_view_get_buffer(ptr)
declare void @gtk_text_buffer_set_text(ptr, ptr, i32)
declare i32 @gtk_text_buffer_get_has_selection(ptr)
declare void @gtk_text_buffer_get_start_iter(ptr, ptr)
declare void @gtk_text_buffer_place_cursor(ptr, ptr)

declare ptr @gtk_popover_new(ptr)
declare void @gtk_popover_set_pointing_to(ptr, ptr)
declare void @gtk_popover_set_position(ptr, i32)
declare void @gtk_popover_set_modal(ptr, i32)
declare void @gtk_popover_set_constrain_to(ptr, i32)
declare void @gtk_popover_set_transitions_enabled(ptr, i32)
declare void @gtk_popover_popup(ptr)
declare void @gtk_popover_popdown(ptr)

declare ptr @gtk_entry_new()
declare void @gtk_entry_set_has_frame(ptr, i32)
declare void @gtk_entry_set_placeholder_text(ptr, ptr)
declare ptr @gtk_entry_get_text(ptr)
declare void @gtk_entry_set_text(ptr, ptr)

declare void @gtk_container_add(ptr, ptr)
declare void @gtk_widget_show(ptr)
declare void @gtk_widget_hide(ptr)
declare void @gtk_widget_set_size_request(ptr, i32, i32)
declare void @gtk_widget_set_app_paintable(ptr, i32)
declare void @gtk_widget_set_visual(ptr, ptr)
declare ptr @gtk_widget_get_screen(ptr)
declare ptr @gtk_widget_get_display(ptr)
declare ptr @gtk_widget_get_window(ptr)
declare i32 @gtk_widget_get_scale_factor(ptr)
declare void @gtk_widget_get_allocation(ptr, ptr)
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
declare void @gtk_widget_set_margin_bottom(ptr, i32)
declare ptr @gtk_widget_get_style_context(ptr)
declare void @gtk_style_context_add_class(ptr, ptr)
declare void @gtk_style_context_remove_class(ptr, ptr)
declare ptr @gtk_css_provider_new()
declare i32 @gtk_css_provider_load_from_data(ptr, ptr, i64, ptr)
declare void @gtk_style_context_add_provider_for_screen(ptr, ptr, i32)

declare ptr @gdk_screen_get_default()
declare ptr @gdk_screen_get_rgba_visual(ptr)
declare ptr @gdk_cursor_new_from_name(ptr, ptr)
declare void @gdk_window_set_cursor(ptr, ptr)
declare i64 @g_signal_connect_data(ptr, ptr, ptr, ptr, ptr, i32)
declare i32 @g_timeout_add(i32, ptr, ptr)
declare i32 @g_source_remove(i32)

; ============================================================================
; Constants & Module State
; ============================================================================

@s_popup_title = private unnamed_addr constant [12 x i8] c"DeepL Popup\00", align 1
@s_empty = private unnamed_addr constant [1 x i8] c"\00", align 1
@w_key_c = private unnamed_addr constant [2 x i16] [i16 67, i16 0], align 2
@w_key_r = private unnamed_addr constant [2 x i16] [i16 82, i16 0], align 2

; CSS stylesheet shared across popup & settings windows
@s_css = private unnamed_addr constant [1179 x i8] c"window.dp-transparent, window.dp-transparent.csd, window.dp-transparent decoration, window.dp-transparent .titlebar, popover.dp-popover { background-color: transparent; background-image: none; border: none; box-shadow: none; padding: 0; margin: 0; min-height: 0; min-width: 0; }\0Ascrolledwindow.dp-result, scrolledwindow.dp-result border, scrolledwindow.dp-result viewport { background-color: transparent; border: none; box-shadow: none; }\0Atextview.dp-result-light, textview.dp-result-light text { background-color: #ffffff; color: #292929; font-family: Sans; font-size: 13.5px; }\0Atextview.dp-result-dark, textview.dp-result-dark text { background-color: #292929; color: #f5f5f5; font-family: Sans; font-size: 13.5px; }\0Aentry.dp-entry-light { background-color: #ffffff; background-image: none; color: #292929; caret-color: #292929; border: none; box-shadow: none; outline: none; padding: 0 2px; min-height: 0; font-family: Sans; font-size: 13.5px; }\0Aentry.dp-entry-dark { background-color: #292929; background-image: none; color: #f5f5f5; caret-color: #f5f5f5; border: none; box-shadow: none; outline: none; padding: 0 2px; min-height: 0; font-family: Sans; font-size: 13.5px; }\0A\00", align 1

@s_cls_trans = private unnamed_addr constant [15 x i8] c"dp-transparent\00", align 1
@s_cls_pop = private unnamed_addr constant [11 x i8] c"dp-popover\00", align 1
@s_cls_res = private unnamed_addr constant [10 x i8] c"dp-result\00", align 1
@s_cls_res_l = private unnamed_addr constant [16 x i8] c"dp-result-light\00", align 1
@s_cls_res_d = private unnamed_addr constant [15 x i8] c"dp-result-dark\00", align 1
@s_cls_ent_l = private unnamed_addr constant [15 x i8] c"dp-entry-light\00", align 1
@s_cls_ent_d = private unnamed_addr constant [14 x i8] c"dp-entry-dark\00", align 1

@s_sig_draw = private unnamed_addr constant [5 x i8] c"draw\00", align 1
@s_sig_conf = private unnamed_addr constant [16 x i8] c"configure-event\00", align 1
@s_sig_del = private unnamed_addr constant [13 x i8] c"delete-event\00", align 1
@s_sig_mot = private unnamed_addr constant [20 x i8] c"motion-notify-event\00", align 1
@s_sig_lve = private unnamed_addr constant [19 x i8] c"leave-notify-event\00", align 1
@s_sig_bp = private unnamed_addr constant [19 x i8] c"button-press-event\00", align 1
@s_sig_br = private unnamed_addr constant [21 x i8] c"button-release-event\00", align 1
@s_sig_scr = private unnamed_addr constant [13 x i8] c"scroll-event\00", align 1
@s_sig_kp = private unnamed_addr constant [16 x i8] c"key-press-event\00", align 1
@s_sig_fi = private unnamed_addr constant [15 x i8] c"focus-in-event\00", align 1
@s_sig_fo = private unnamed_addr constant [16 x i8] c"focus-out-event\00", align 1
@s_sig_chg = private unnamed_addr constant [8 x i8] c"changed\00", align 1
@s_sig_cls = private unnamed_addr constant [7 x i8] c"closed\00", align 1

@s_cur_ptr = private unnamed_addr constant [8 x i8] c"pointer\00", align 1
@s_cur_nwse = private unnamed_addr constant [10 x i8] c"se-resize\00", align 1

; Shared UI state
@g_css_loaded = internal global i32 0, align 4
@g_cur_ptr = internal global ptr null, align 8
@g_cur_nwse = internal global ptr null, align 8

; Widgets
@g_popup_win = internal global ptr null, align 8
@g_popup_da = internal global ptr null, align 8
@g_overlay_da = internal global ptr null, align 8
@g_result_scroll = internal global ptr null, align 8
@g_result_view = internal global ptr null, align 8
@g_result_buf = internal global ptr null, align 8
@g_menu_popover = internal global ptr null, align 8
@g_menu_da = internal global ptr null, align 8
@g_search_entry = internal global ptr null, align 8

; Window & Theme State
@g_dark_mode = internal global i32 0, align 4
@g_visible = internal global i32 0, align 4
@g_menu_open = internal global i32 0, align 4
@g_cur_w = internal global i32 490, align 4
@g_cur_h = internal global i32 290, align 4
@g_menu_w = internal global i32 260, align 4
@g_menu_h = internal global i32 320, align 4
@g_cur_kind = internal global i32 0, align 4
@g_menu_cur_kind = internal global i32 0, align 4

; GLib timer source IDs
@g_tm_spin_delay = internal global i32 0, align 4
@g_tm_spin_tick = internal global i32 0, align 4
@g_tm_toast = internal global i32 0, align 4
@g_tm_tip = internal global i32 0, align 4
@g_tm_focus = internal global i32 0, align 4

; Popup View Model
@g_result_w = internal global ptr null, align 8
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
@g_layout_lang = internal global i32 -1, align 4
@g_hover_id = internal global i32 0, align 4
@g_press_id = internal global i32 0, align 4
@g_focus_id = internal global i32 0, align 4
@g_tip_ready = internal global i32 0, align 4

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
@g_menu_scroll_drag = internal global i32 0, align 4
@g_menu_drag_start_y = internal global float 0.0, align 4
@g_menu_drag_start_sc = internal global float 0.0, align 4
@g_menu_thumb_hover = internal global i32 0, align 4
@g_ignore_search_chg = internal global i32 0, align 4

; ============================================================================
; Shared GTK3 Helpers (also used by settings_linux.ll)
; ============================================================================

define dso_local void @linux_ui_ensure_css() minsize optsize nounwind {
entry:
  %ld = load i32, ptr @g_css_loaded, align 4
  %done_alr = icmp ne i32 %ld, 0
  br i1 %done_alr, label %done, label %load_it
load_it:
  %scr = call ptr @gdk_screen_get_default()
  %ok = icmp ne ptr %scr, null
  br i1 %ok, label %apply, label %done
apply:
  %prov = call ptr @gtk_css_provider_new()
  %r = call i32 @gtk_css_provider_load_from_data(ptr %prov, ptr @s_css, i64 -1, ptr null)
  call void @gtk_style_context_add_provider_for_screen(ptr %scr, ptr %prov, i32 600)
  store i32 1, ptr @g_css_loaded, align 4
  br label %done
done:
  ret void
}

define dso_local i32 @linux_ui_widget_scale(ptr %widget) minsize optsize nounwind {
entry:
  %ok = icmp ne ptr %widget, null
  br i1 %ok, label %get_sf, label %ret1
get_sf:
  %sf0 = call i32 @gtk_widget_get_scale_factor(ptr %widget)
  %sf = call i32 @lml_iclamp(i32 %sf0, i32 1, i32 4)
  ret i32 %sf
ret1:
  ret i32 1
}

define dso_local void @linux_ui_setup_rgba(ptr %win) minsize optsize nounwind {
entry:
  ; Attach a hidden 0x0 titlebar before decorated=0 so GTK3 Wayland negotiates
  ; client-side mode (mode=1) with KWin instead of requesting server borders.
  %tb = call ptr @gtk_box_new(i32 0, i32 0)
  call void @gtk_widget_set_size_request(ptr %tb, i32 0, i32 0)
  call void @gtk_window_set_titlebar(ptr %win, ptr %tb)
  call void @gtk_window_set_decorated(ptr %win, i32 0)
  call void @gtk_widget_set_app_paintable(ptr %win, i32 1)
  %scr = call ptr @gtk_widget_get_screen(ptr %win)
  %has_s = icmp ne ptr %scr, null
  br i1 %has_s, label %try_vis, label %add_cls
try_vis:
  %vis = call ptr @gdk_screen_get_rgba_visual(ptr %scr)
  %has_v = icmp ne ptr %vis, null
  br i1 %has_v, label %set_v, label %add_cls
set_v:
  call void @gtk_widget_set_visual(ptr %win, ptr %vis)
  br label %add_cls
add_cls:
  %ctx = call ptr @gtk_widget_get_style_context(ptr %win)
  call void @gtk_style_context_add_class(ptr %ctx, ptr @s_cls_trans)
  ret void
}

define dso_local void @linux_ui_set_cursor(ptr %widget, i32 %kind) minsize optsize nounwind {
entry:
  %gw = call ptr @gtk_widget_get_window(ptr %widget)
  %ok = icmp ne ptr %gw, null
  br i1 %ok, label %apply, label %done
apply:
  switch i32 %kind, label %cur_def [
    i32 1, label %cur_ptr
    i32 2, label %cur_nwse
  ]
cur_def:
  call void @gdk_window_set_cursor(ptr %gw, ptr null)
  ret void
cur_ptr:
  %c1 = load ptr, ptr @g_cur_ptr, align 8
  %h1 = icmp ne ptr %c1, null
  br i1 %h1, label %use1, label %mk1
mk1:
  %d1 = call ptr @gtk_widget_get_display(ptr %widget)
  %nc1 = call ptr @gdk_cursor_new_from_name(ptr %d1, ptr @s_cur_ptr)
  store ptr %nc1, ptr @g_cur_ptr, align 8
  br label %use1
use1:
  %cp = phi ptr [ %c1, %cur_ptr ], [ %nc1, %mk1 ]
  call void @gdk_window_set_cursor(ptr %gw, ptr %cp)
  ret void
cur_nwse:
  %c2 = load ptr, ptr @g_cur_nwse, align 8
  %h2 = icmp ne ptr %c2, null
  br i1 %h2, label %use2, label %mk2
mk2:
  %d2 = call ptr @gtk_widget_get_display(ptr %widget)
  %nc2 = call ptr @gdk_cursor_new_from_name(ptr %d2, ptr @s_cur_nwse)
  store ptr %nc2, ptr @g_cur_nwse, align 8
  br label %use2
use2:
  %cn = phi ptr [ %c2, %cur_nwse ], [ %nc2, %mk2 ]
  call void @gdk_window_set_cursor(ptr %gw, ptr %cn)
  ret void
done:
  ret void
}

define dso_local void @linux_ui_style_entry(ptr %entry_w, i32 %dark) minsize optsize nounwind {
entry:
  %ok = icmp ne ptr %entry_w, null
  br i1 %ok, label %apply, label %done
apply:
  %ctx = call ptr @gtk_widget_get_style_context(ptr %entry_w)
  %is_d = icmp ne i32 %dark, 0
  br i1 %is_d, label %set_d, label %set_l
set_d:
  call void @gtk_style_context_remove_class(ptr %ctx, ptr @s_cls_ent_l)
  call void @gtk_style_context_add_class(ptr %ctx, ptr @s_cls_ent_d)
  br label %done
set_l:
  call void @gtk_style_context_remove_class(ptr %ctx, ptr @s_cls_ent_d)
  call void @gtk_style_context_add_class(ptr %ctx, ptr @s_cls_ent_l)
  br label %done
done:
  ret void
}

; ============================================================================
; Internal Helpers: Timers, Geometry, Hit Testing, Redraw
; ============================================================================

define internal void @kill_timer(ptr %slot) minsize optsize nounwind {
entry:
  %id = load i32, ptr %slot, align 4
  %has = icmp ne i32 %id, 0
  br i1 %has, label %rm, label %done
rm:
  store i32 0, ptr %slot, align 4
  %r = call i32 @g_source_remove(i32 %id)
  br label %done
done:
  ret void
}

define internal void @set_rectf(ptr %rf, float %l, float %t, float %r, float %b) minsize optsize nounwind {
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

define internal i32 @pt_in_rectf(ptr %rf, float %x, float %y) minsize optsize nounwind {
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

define internal i32 @actions_enabled() minsize optsize nounwind {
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

define internal void @invalidate_popup() minsize optsize nounwind {
entry:
  %da = load ptr, ptr @g_popup_da, align 8
  %ok = icmp ne ptr %da, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  call void @gtk_widget_queue_draw(ptr %da)
  br label %done
done:
  ret void
}

define internal void @invalidate_overlay() minsize optsize nounwind {
entry:
  %da = load ptr, ptr @g_overlay_da, align 8
  %ok = icmp ne ptr %da, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  call void @gtk_widget_queue_draw(ptr %da)
  br label %done
done:
  ret void
}

define internal void @invalidate_menu() minsize optsize nounwind {
entry:
  %da = load ptr, ptr @g_menu_da, align 8
  %ok = icmp ne ptr %da, null
  br i1 %ok, label %do_inv, label %done
do_inv:
  call void @gtk_widget_queue_draw(ptr %da)
  br label %done
done:
  ret void
}

define internal void @style_result_view(i32 %dark) minsize optsize nounwind {
entry:
  %rv = load ptr, ptr @g_result_view, align 8
  %ok = icmp ne ptr %rv, null
  br i1 %ok, label %apply, label %done
apply:
  %ctx = call ptr @gtk_widget_get_style_context(ptr %rv)
  %is_d = icmp ne i32 %dark, 0
  br i1 %is_d, label %set_d, label %set_l
set_d:
  call void @gtk_style_context_remove_class(ptr %ctx, ptr @s_cls_res_l)
  call void @gtk_style_context_add_class(ptr %ctx, ptr @s_cls_res_d)
  br label %done
set_l:
  call void @gtk_style_context_remove_class(ptr %ctx, ptr @s_cls_res_d)
  call void @gtk_style_context_add_class(ptr %ctx, ptr @s_cls_res_l)
  br label %done
done:
  ret void
}

; ============================================================================
; Popup Layout Calculation (logical DIPs: dpi = 96, scale = 1.0)
; ============================================================================

define internal void @popup_compute_layout(i32 %w, i32 %h) minsize optsize nounwind {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %lang = call i32 @i18n_current()

  ; Header row: y = 12, h = 48 -> bottom = 60
  %w_tr = call ptr @ui_str_w(i32 2, i32 %lang)
  call void @render_measure_text(ptr null, i32 0, i32 96, ptr %w_tr, i32 0, ptr %tw, ptr %th)
  %tr_tw = load i32, ptr %tw, align 4
  %tr_twf = sitofp i32 %tr_tw to float
  %tab_w = fadd float %tr_twf, 6.000000e+01
  %tab_r = fadd float 1.200000e+01, %tab_w
  %r0 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0
  call void @set_rectf(ptr %r0, float 1.200000e+01, float 1.200000e+01, float %tab_r, float 6.000000e+01)

  ; 1 & 2: Settings & Close IconButtons (32x32, gap 16 between, top = 20, bot = 52)
  %cls_r = fsub float %wf, 1.200000e+01
  %cls_l = fsub float %cls_r, 3.200000e+01
  %r2 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2
  call void @set_rectf(ptr %r2, float %cls_l, float 2.000000e+01, float %cls_r, float 5.200000e+01)

  %set_r = fsub float %cls_l, 1.600000e+01
  %set_l = fsub float %set_r, 3.200000e+01
  %r1 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1
  call void @set_rectf(ptr %r1, float %set_l, float 2.000000e+01, float %set_r, float 5.200000e+01)

  ; 3: DropdownTrigger (top = 72, bot = 112)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr @g_sel_name_w, i32 0, ptr %tw, ptr %th)
  %sn_w = load i32, ptr %tw, align 4
  %sn_wf = sitofp i32 %sn_w to float
  %trig_w0 = fadd float %sn_wf, 5.000000e+01
  %trig_max = fsub float %wf, 2.400000e+01
  %trig_w1 = call float @lml_fmax(float %trig_w0, float 1.200000e+02)
  %trig_w = call float @lml_fmin(float %trig_w1, float %trig_max)
  %trig_r = fadd float 1.200000e+01, %trig_w
  %r3 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3
  call void @set_rectf(ptr %r3, float 1.200000e+01, float 7.200000e+01, float %trig_r, float 1.120000e+02)

  ; 5 & 6: Footer buttons Copy & Replace (h = 36, bottom = hf - 12)
  %foot_b = fsub float %hf, 1.200000e+01
  %foot_t = fsub float %foot_b, 3.600000e+01

  %w_cp = call ptr @ui_str_w(i32 9, i32 %lang)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_cp, i32 0, ptr %tw, ptr %th)
  %cp_tw = load i32, ptr %tw, align 4
  %cp_wf = sitofp i32 %cp_tw to float
  %cp_w = fadd float %cp_wf, 5.600000e+01
  %cp_r = fadd float 1.200000e+01, %cp_w
  %r5 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5
  call void @set_rectf(ptr %r5, float 1.200000e+01, float %foot_t, float %cp_r, float %foot_b)

  %w_rp = call ptr @ui_str_w(i32 11, i32 %lang)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_rp, i32 0, ptr %tw, ptr %th)
  %rp_tw = load i32, ptr %tw, align 4
  %rp_wf = sitofp i32 %rp_tw to float
  %rp_w = fadd float %rp_wf, 5.600000e+01
  %rp_r = fsub float %wf, 1.200000e+01
  %rp_l = fsub float %rp_r, %rp_w
  %r6 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6
  call void @set_rectf(ptr %r6, float %rp_l, float %foot_t, float %rp_r, float %foot_b)

  ; 4: Result Box (top = 124, bot = foot_t - 12)
  %res_b = fsub float %foot_t, 1.200000e+01
  %res_r = fsub float %wf, 1.200000e+01
  %r4 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4
  call void @set_rectf(ptr %r4, float 1.200000e+01, float 1.240000e+02, float %res_r, float %res_b)

  ; 7 & 8: Error mode buttons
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
  %area_b = fsub float %hf, 1.200000e+01
  %area_w = fsub float %wf, 2.400000e+01
  %max_mw = call i32 @lml_round_i32(float %area_w)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr @g_err_title_w, i32 %max_mw, ptr %tw, ptr %th)
  %et_h = load i32, ptr %th, align 4
  call void @render_measure_text(ptr null, i32 0, i32 96, ptr @g_err_msg_w, i32 %max_mw, ptr %tw, ptr %th)
  %em_h = load i32, ptr %th, align 4
  %et_hf = sitofp i32 %et_h to float
  %em_hf = sitofp i32 %em_h to float
  %blk0 = fadd float %et_hf, 4.0
  %blk1 = fadd float %blk0, %em_hf
  %blk2 = fadd float %blk1, 8.0
  %blk_h = fadd float %blk2, 3.600000e+01
  %area_h = fsub float %area_b, 1.240000e+02
  %top_off0 = fsub float %area_h, %blk_h
  %top_off = fmul float %top_off0, 5.000000e-01
  %blk_t0 = fadd float 1.240000e+02, %top_off
  %blk_t = call float @lml_fmax(float %blk_t0, float 1.240000e+02)
  %eb_t = fadd float %blk_t, %blk2
  %eb_b = fadd float %eb_t, 3.600000e+01

  %w_try = call ptr @ui_str_w(i32 7, i32 %lang)
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_try, i32 0, ptr %tw, ptr %th)
  %try_tw = load i32, ptr %tw, align 4
  %try_wf = sitofp i32 %try_tw to float
  %try_w = fadd float %try_wf, 2.800000e+01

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
  call void @render_measure_text(ptr null, i32 1, i32 96, ptr %w_os, i32 0, ptr %tw, ptr %th)
  %os_tw = load i32, ptr %tw, align 4
  %os_wf = sitofp i32 %os_tw to float
  %os_w = fadd float %os_wf, 2.800000e+01
  %tot0 = fadd float %try_w, 8.0
  %tot = fadd float %tot0, %os_w
  %sl0 = fsub float %wf, %tot
  %sl = fmul float %sl0, 5.000000e-01
  %sr = fadd float %sl, %try_w
  %osl = fadd float %sr, 8.0
  %osr = fadd float %osl, %os_w
  %r7t = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7
  %r8t = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8
  call void @set_rectf(ptr %r7t, float %sl, float %eb_t, float %sr, float %eb_b)
  call void @set_rectf(ptr %r8t, float %osl, float %eb_t, float %osr, float %eb_b)
  br label %grip

grip:
  ; 9: ResizeGrip (bottom-right 14x14 hit zone)
  %gr_l = fsub float %wf, 1.400000e+01
  %gr_t = fsub float %hf, 1.400000e+01
  %r9 = getelementptr %struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 9
  call void @set_rectf(ptr %r9, float %gr_l, float %gr_t, float %wf, float %hf)
  ret void
}

define internal void @popup_mark_layout_dirty() minsize optsize nounwind {
  store i32 1, ptr @g_layout_dirty, align 4
  ret void
}

define internal void @popup_ensure_layout(i32 %w, i32 %h) minsize optsize nounwind {
entry:
  %lang = call i32 @i18n_current()
  %dirty = load i32, ptr @g_layout_dirty, align 4
  %cw = load i32, ptr @g_layout_w, align 4
  %ch = load i32, ptr @g_layout_h, align 4
  %cl = load i32, ptr @g_layout_lang, align 4
  %ok0 = icmp eq i32 %dirty, 0
  %ok1 = icmp eq i32 %cw, %w
  %ok2 = icmp eq i32 %ch, %h
  %ok3 = icmp eq i32 %cl, %lang
  %a = and i1 %ok0, %ok1
  %b = and i1 %ok2, %ok3
  %fresh = and i1 %a, %b
  br i1 %fresh, label %done, label %recompute
recompute:
  call void @popup_compute_layout(i32 %w, i32 %h)
  store i32 %w, ptr @g_layout_w, align 4
  store i32 %h, ptr @g_layout_h, align 4
  store i32 %lang, ptr @g_layout_lang, align 4
  store i32 0, ptr @g_layout_dirty, align 4
  br label %done
done:
  ret void
}

define internal void @sync_result_view_vis() minsize optsize nounwind {
entry:
  %sc = load ptr, ptr @g_result_scroll, align 8
  %has = icmp ne ptr %sc, null
  br i1 %has, label %chk, label %done
chk:
  %en = call i32 @actions_enabled()
  %show = icmp ne i32 %en, 0
  br i1 %show, label %do_show, label %do_hide
do_show:
  call void @gtk_widget_show(ptr %sc)
  br label %done
do_hide:
  call void @gtk_widget_hide(ptr %sc)
  br label %done
done:
  ret void
}

; ============================================================================
; Tooltip & Toast Overlay Spec + Pass-Through Drawing
; ============================================================================

define internal i32 @tip_spec_for_id(i32 %hov, i32 %lang, ptr %out_txt, ptr %out_key, ptr %out_ax, ptr %out_ay, ptr %out_ar, ptr %out_ab) minsize optsize nounwind {
entry:
  switch i32 %hov, label %none [
    i32 1, label %t_set
    i32 3, label %t_trig
    i32 4, label %t_cp
    i32 5, label %t_rp
  ]
t_set:
  %sr = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 2), align 4
  %sb = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 3), align 4
  %sy = fadd float %sb, 8.0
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
  %ty = fadd float %tb, 8.0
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
  %cy = fsub float %ct, 8.0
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
  %ry = fsub float %rt, 8.0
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

define internal i32 @on_overlay_draw(ptr %widget, ptr %cr, ptr %data) minsize optsize nounwind {
entry:
  %alloc = alloca %struct.Rect, align 4
  %trc = alloca %struct.Rect, align 4
  %pal = alloca %struct.Theme, align 4
  %canvas = alloca %struct.Canvas, align 8
  %txt_p = alloca ptr, align 8
  %key_p = alloca ptr, align 8
  %ax_p = alloca float, align 4
  %ay_p = alloca float, align 4
  %ar_p = alloca i32, align 4
  %ab_p = alloca i32, align 4

  call void @gtk_widget_get_allocation(ptr %widget, ptr %alloc)
  %wp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %done, label %prep

prep:
  %sf = call i32 @linux_ui_widget_scale(ptr %widget)
  %dpi = mul i32 %sf, 96
  %scf = sitofp i32 %sf to float
  %dark = load i32, ptr @g_dark_mode, align 4
  call void @theme_build(ptr %pal, i32 %dark)

  ; 1. Toast overlay (if active)
  %t0 = load i16, ptr @g_toast_w, align 2
  %has_t = icmp ne i16 %t0, 0
  br i1 %has_t, label %draw_toast, label %chk_tip

draw_toast:
  %mok = call i32 @render_measure_toast(ptr null, float 1.0, i32 96, ptr @g_toast_w, i32 %w, i32 %h, ptr %trc)
  %is_mok = icmp ne i32 %mok, 0
  br i1 %is_mok, label %paint_toast, label %chk_tip
paint_toast:
  %tl = load i32, ptr %trc, align 4
  %ttp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 1
  %trp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 2
  %tbp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 3
  %tt = load i32, ptr %ttp, align 4
  %tr = load i32, ptr %trp, align 4
  %tb = load i32, ptr %tbp, align 4
  %bw = sub i32 %tr, %tl
  %bh = sub i32 %tb, %tt
  %bw_p = mul i32 %bw, %sf
  %bh_p = mul i32 %bh, %sf
  %tcr = call ptr @render_begin_frame(i32 %bw_p, i32 %bh_p, i32 %dpi, ptr %canvas)
  %ok_tc = icmp ne ptr %tcr, null
  br i1 %ok_tc, label %blit_toast, label %chk_tip
blit_toast:
  call void @render_paint_toast_surface(ptr %tcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, ptr @g_toast_w, i32 %bw_p, i32 %bh_p)
  %tld = sitofp i32 %tl to double
  %ttd = sitofp i32 %tt to double
  call void @render_blit_rounded_at(ptr %cr, double %tld, double %ttd, i32 %bw, i32 %bh, double 4.0, i32 0, i32 0)
  br label %chk_tip

chk_tip:
  ; 2. Tooltip overlay (if ready and menu closed)
  %tip = load i32, ptr @g_tip_ready, align 4
  %mo = load i32, ptr @g_menu_open, align 4
  %t_ok = icmp ne i32 %tip, 0
  %m_ok = icmp eq i32 %mo, 0
  %show_tip = and i1 %t_ok, %m_ok
  br i1 %show_tip, label %prep_tip, label %done

prep_tip:
  %lang = call i32 @i18n_current()
  %hov = load i32, ptr @g_hover_id, align 4
  %sp_ok = call i32 @tip_spec_for_id(i32 %hov, i32 %lang, ptr %txt_p, ptr %key_p, ptr %ax_p, ptr %ay_p, ptr %ar_p, ptr %ab_p)
  %has_sp = icmp ne i32 %sp_ok, 0
  br i1 %has_sp, label %paint_tip, label %done

paint_tip:
  %tw_s = load ptr, ptr %txt_p, align 8
  %kw_s = load ptr, ptr %key_p, align 8
  %ax = load float, ptr %ax_p, align 4
  %ay = load float, ptr %ay_p, align 4
  %ar = load i32, ptr %ar_p, align 4
  %ab = load i32, ptr %ab_p, align 4
  call void @render_measure_tooltip(ptr null, float 1.0, i32 96, ptr %tw_s, ptr %kw_s, float %ax, float %ay, i32 %ar, i32 %ab, i32 %w, i32 %h, ptr %trc)
  %pl = load i32, ptr %trc, align 4
  %ptp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 1
  %prp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 2
  %pbp = getelementptr %struct.Rect, ptr %trc, i64 0, i32 3
  %pt = load i32, ptr %ptp, align 4
  %pr = load i32, ptr %prp, align 4
  %pb = load i32, ptr %pbp, align 4
  %pw = sub i32 %pr, %pl
  %ph = sub i32 %pb, %pt
  %pw_p = mul i32 %pw, %sf
  %ph_p = mul i32 %ph, %sf
  %pcr = call ptr @render_begin_frame(i32 %pw_p, i32 %ph_p, i32 %dpi, ptr %canvas)
  %ok_pc = icmp ne ptr %pcr, null
  br i1 %ok_pc, label %blit_tip, label %done

blit_tip:
  call void @render_paint_tooltip_surface(ptr %pcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, ptr %tw_s, ptr %kw_s, i32 %pw_p, i32 %ph_p)
  %pld = sitofp i32 %pl to double
  %ptd = sitofp i32 %pt to double
  %tbdr = call i32 @theme_rgb(ptr %pal, i32 29)
  call void @render_blit_rounded_at(ptr %cr, double %pld, double %ptd, i32 %pw, i32 %ph, double 4.0, i32 1, i32 %tbdr)
  br label %done

done:
  ret i32 0
}

; ============================================================================
; Popup Hit Testing, Activation & Keyboard Focus
; ============================================================================

define internal i32 @popup_hit_test(float %x, float %y) minsize optsize nounwind {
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

define internal void @popup_activate_control(i32 %id) minsize optsize nounwind {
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

define internal void @popup_advance_focus(i32 %back) minsize optsize nounwind {
entry:
  %ids = alloca [6 x i32], align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %is_err = icmp ne i32 %ev, 0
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
; Popup Card Painting (GtkDrawingArea draw callback)
; ============================================================================

define internal i32 @on_popup_draw(ptr %widget, ptr %cr, ptr %data) minsize optsize nounwind {
entry:
  %alloc = alloca %struct.Rect, align 4
  %pal = alloca %struct.Theme, align 4
  %canvas = alloca %struct.Canvas, align 8
  %tw = alloca i32, align 4
  %th = alloca i32, align 4

  call void @gtk_widget_get_allocation(ptr %widget, ptr %alloc)
  %wp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %done, label %prep

prep:
  store i32 %w, ptr @g_cur_w, align 4
  store i32 %h, ptr @g_cur_h, align 4
  %sf = call i32 @linux_ui_widget_scale(ptr %widget)
  %dpi = mul i32 %sf, 96
  %scf = sitofp i32 %sf to float
  %pw = mul i32 %w, %sf
  %ph = mul i32 %h, %sf
  %half = fmul float 5.000000e-01, %scf
  %rad4 = fmul float 4.0, %scf
  %rad6 = fmul float 6.0, %scf
  %rad8 = fmul float 8.0, %scf
  %dark = load i32, ptr @g_dark_mode, align 4
  %lang = call i32 @i18n_current()
  call void @popup_ensure_layout(i32 %w, i32 %h)
  %memcr = call ptr @render_begin_frame(i32 %pw, i32 %ph, i32 %dpi, ptr %canvas)
  %ok_cr = icmp ne ptr %memcr, null
  br i1 %ok_cr, label %draw, label %done

draw:
  call void @theme_build(ptr %pal, i32 %dark)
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
  %t0l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 0), align 4
  %t0t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 1), align 4
  %t0r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 2), align 4
  %t0b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 0, i32 3), align 4
  %t0l = fmul float %t0l0, %scf
  %t0t = fmul float %t0t0, %scf
  %t0r = fmul float %t0r0, %scf
  %t0b = fmul float %t0b0, %scf
  %tsl = fadd float %t0l, %half
  %tst = fadd float %t0t, %half
  %tsr = fsub float %t0r, %half
  %tsb = fsub float %t0b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %tsl, float %tst, float %tsr, float %tsb, float %rad8, float %scf, i32 %bdr_rgb, float 1.0)

  ; Inner active tab
  %p5 = fmul float 5.0, %scf
  %itl = fadd float %t0l, %p5
  %itt = fadd float %t0t, %p5
  %itr = fsub float %t0r, %p5
  %itb = fsub float %t0b, %p5
  call void @lml_canvas_fill_rrect(ptr %canvas, float %itl, float %itt, float %itr, float %itb, float %rad4, i32 %act_bg, float 1.0)
  %itsl = fadd float %itl, %half
  %itst = fadd float %itt, %half
  %itsr = fsub float %itr, %half
  %itsb = fsub float %itb, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %itsl, float %itst, float %itsr, float %itsb, float %rad4, float %scf, i32 %act_br, float 1.0)

  %p12 = fmul float 1.200000e+01, %scf
  %p20 = fmul float 2.000000e+01, %scf
  %p6 = fmul float 6.0, %scf
  %gxl = fadd float %itl, %p12
  %gxr = fadd float %gxl, %p20
  %gxl_i = call i32 @lml_round_i32(float %gxl)
  %gxr_i = call i32 @lml_round_i32(float %gxr)
  %itt_i = call i32 @lml_round_i32(float %itt)
  %itb_i = call i32 @lml_round_i32(float %itb)
  call void @render_draw_glyph(ptr %memcr, i32 4, i32 %dpi, i16 59585, i32 %gxl_i, i32 %itt_i, i32 %gxr_i, i32 %itb_i, i32 %act_tx) ; 0xE8C1
  %txl = fadd float %gxr, %p6
  %txl_i = call i32 @lml_round_i32(float %txl)
  %itr_i = call i32 @lml_round_i32(float %itr)
  %w_tr = call ptr @ui_str_w(i32 2, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %w_tr, i32 %txl_i, i32 %itt_i, i32 %itr_i, i32 %itb_i, i32 %act_tx, i32 2084)

  ; --- Header: Settings & Close IconButtons ---
  %hov = load i32, ptr @g_hover_id, align 4
  %prs = load i32, ptr @g_press_id, align 4
  %foc = load i32, ptr @g_focus_id, align 4

  %s_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 0), align 4
  %s_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 1), align 4
  %s_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 2), align 4
  %s_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 1, i32 3), align 4
  %s_l = fmul float %s_l0, %scf
  %s_t = fmul float %s_t0, %scf
  %s_r = fmul float %s_r0, %scf
  %s_b = fmul float %s_b0, %scf
  %s_hv = icmp eq i32 %hov, 1
  %s_pr = icmp eq i32 %prs, 1
  %s_fc = icmp eq i32 %foc, 1
  %s_hv_i = zext i1 %s_hv to i32
  %s_pr_i = zext i1 %s_pr to i32
  %s_fc_i = zext i1 %s_fc to i32
  call void @render_draw_icon_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %s_l, float %s_t, float %s_r, float %s_b, i16 59155, i32 %s_hv_i, i32 %s_pr_i, i32 %s_fc_i)

  %c_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 0), align 4
  %c_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 1), align 4
  %c_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 2), align 4
  %c_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 2, i32 3), align 4
  %c_l = fmul float %c_l0, %scf
  %c_t = fmul float %c_t0, %scf
  %c_r = fmul float %c_r0, %scf
  %c_b = fmul float %c_b0, %scf
  %c_hv = icmp eq i32 %hov, 2
  %c_pr = icmp eq i32 %prs, 2
  %c_fc = icmp eq i32 %foc, 2
  %c_hv_i = zext i1 %c_hv to i32
  %c_pr_i = zext i1 %c_pr to i32
  %c_fc_i = zext i1 %c_fc to i32
  call void @render_draw_icon_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %c_l, float %c_t, float %c_r, float %c_b, i16 59153, i32 %c_hv_i, i32 %c_pr_i, i32 %c_fc_i)

  ; --- DropdownTrigger ---
  %tr_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 0), align 4
  %tr_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 1), align 4
  %tr_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 2), align 4
  %tr_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 3), align 4
  %tr_l = fmul float %tr_l0, %scf
  %tr_t = fmul float %tr_t0, %scf
  %tr_r = fmul float %tr_r0, %scf
  %tr_b = fmul float %tr_b0, %scf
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
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %trl_s, float %trt_s, float %trr_s, float %trb_s, float %rad6, float %scf, i32 %tbr, float 1.0)
  br label %trig_lbl

trig_lbl:
  %tfg = phi i32 [ %tfg_d, %trig_dis ], [ %tfg_e, %trig_en ]
  %ttl = fadd float %tr_l, %p12
  %ch_r = fsub float %tr_r, %p12
  %ch_l = fsub float %ch_r, %p20
  %ttr = fsub float %ch_l, %p6
  %ttl_i = call i32 @lml_round_i32(float %ttl)
  %ttr_i = call i32 @lml_round_i32(float %ttr)
  %trt_i = call i32 @lml_round_i32(float %tr_t)
  %trb_i = call i32 @lml_round_i32(float %tr_b)
  %chl_i = call i32 @lml_round_i32(float %ch_l)
  %chr_i = call i32 @lml_round_i32(float %ch_r)
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr @g_sel_name_w, i32 %ttl_i, i32 %trt_i, i32 %ttr_i, i32 %trb_i, i32 %tfg, i32 34852)
  %chev_cp = select i1 %is_mo, i16 59150, i16 59149
  call void @render_draw_glyph(ptr %memcr, i32 6, i32 %dpi, i16 %chev_cp, i32 %chl_i, i32 %trt_i, i32 %chr_i, i32 %trb_i, i32 %tfg)

  %t_fc = icmp eq i32 %foc, 3
  br i1 %t_fc, label %trig_foc, label %after_trig
trig_foc:
  call void @render_draw_focus_ring(ptr %canvas, ptr %pal, float %tr_l, float %tr_t, float %tr_r, float %tr_b, float %scf)
  br label %after_trig

after_trig:
  br i1 %is_err, label %draw_error, label %draw_normal

draw_normal:
  %rb_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 0), align 4
  %rb_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 1), align 4
  %rb_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 2), align 4
  %rb_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 4, i32 3), align 4
  %rb_l = fmul float %rb_l0, %scf
  %rb_t = fmul float %rb_t0, %scf
  %rb_r = fmul float %rb_r0, %scf
  %rb_b = fmul float %rb_b0, %scf
  call void @lml_canvas_fill_rrect(ptr %canvas, float %rb_l, float %rb_t, float %rb_r, float %rb_b, float %rad6, i32 %surf_rgb, float 1.0)
  %rbsl = fadd float %rb_l, %half
  %rbst = fadd float %rb_t, %half
  %rbsr = fsub float %rb_r, %half
  %rbsb = fsub float %rb_b, %half
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %rbsl, float %rbst, float %rbsr, float %rbsb, float %rad6, float %scf, i32 %bdr_rgb, float 1.0)

  %ld = load i32, ptr @g_loading, align 4
  %hr = load i32, ptr @g_has_result, align 4
  %is_ld = icmp ne i32 %ld, 0
  br i1 %is_ld, label %draw_loading, label %chk_placeholder

draw_loading:
  %rw_p = load ptr, ptr @g_result_w, align 8
  %has_rw = icmp ne ptr %rw_p, null
  br i1 %has_rw, label %draw_dim_txt, label %chk_spin
draw_dim_txt:
  %dim_rgb = call i32 @lml_color_over(i32 %txt_rgb, float 0x3FC99999A0000000, i32 %surf_rgb)
  %dl = fadd float %rb_l, %rad8
  %dt_y = fadd float %rb_t, %rad8
  %dr = fsub float %rb_r, %rad8
  %db = fsub float %rb_b, %rad8
  %dl_i = call i32 @lml_round_i32(float %dl)
  %dt_i = call i32 @lml_round_i32(float %dt_y)
  %dr_i = call i32 @lml_round_i32(float %dr)
  %db_i = call i32 @lml_round_i32(float %db)
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %rw_p, i32 %dl_i, i32 %dt_i, i32 %dr_i, i32 %db_i, i32 %dim_rgb, i32 2064)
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
  %sp_r = fmul float 1.000000e+01, %scf
  %sp_t = fmul float 0x40019999A0000000, %scf
  %step = load i32, ptr @g_spin_step, align 4
  %pri_rgb = call i32 @theme_rgb(ptr %pal, i32 14)
  call void @canvas_draw_spinner(ptr %canvas, float %scx, float %scy, float %sp_r, float %sp_t, i32 %step, i32 %pri_rgb)
  br label %draw_footer

chk_placeholder:
  %no_res = icmp eq i32 %hr, 0
  br i1 %no_res, label %draw_ph, label %draw_footer
draw_ph:
  %ph_w = call ptr @msg_static_w(i32 12, i32 %lang)
  %pl = fadd float %rb_l, %rad8
  %pt = fadd float %rb_t, %rad8
  %pr = fsub float %rb_r, %rad8
  %pb = fsub float %rb_b, %rad8
  %pl_i = call i32 @lml_round_i32(float %pl)
  %pt_i = call i32 @lml_round_i32(float %pt)
  %pr_i = call i32 @lml_round_i32(float %pr)
  %pb_i = call i32 @lml_round_i32(float %pb)
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %ph_w, i32 %pl_i, i32 %pt_i, i32 %pr_i, i32 %pb_i, i32 %mut_rgb, i32 2064)
  br label %draw_footer

draw_footer:
  %aen = call i32 @actions_enabled()
  %cp_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 0), align 4
  %cp_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 1), align 4
  %cp_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 2), align 4
  %cp_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 5, i32 3), align 4
  %cp_l = fmul float %cp_l0, %scf
  %cp_t = fmul float %cp_t0, %scf
  %cp_r = fmul float %cp_r0, %scf
  %cp_b = fmul float %cp_b0, %scf
  %cp_hv = icmp eq i32 %hov, 4
  %cp_pr = icmp eq i32 %prs, 4
  %cp_fc = icmp eq i32 %foc, 4
  %cp_hvi = zext i1 %cp_hv to i32
  %cp_pri = zext i1 %cp_pr to i32
  %cp_fci = zext i1 %cp_fc to i32
  %w_cp = call ptr @ui_str_w(i32 9, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %cp_l, float %cp_t, float %cp_r, float %cp_b, ptr %w_cp, i16 59592, i32 0, i32 %aen, i32 %cp_hvi, i32 %cp_pri, i32 %cp_fci)

  %rp_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 0), align 4
  %rp_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 1), align 4
  %rp_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 2), align 4
  %rp_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 6, i32 3), align 4
  %rp_l = fmul float %rp_l0, %scf
  %rp_t = fmul float %rp_t0, %scf
  %rp_r = fmul float %rp_r0, %scf
  %rp_b = fmul float %rp_b0, %scf
  %rp_hv = icmp eq i32 %hov, 5
  %rp_pr = icmp eq i32 %prs, 5
  %rp_fc = icmp eq i32 %foc, 5
  %rp_hvi = zext i1 %rp_hv to i32
  %rp_pri = zext i1 %rp_pr to i32
  %rp_fci = zext i1 %rp_fc to i32
  %w_rp = call ptr @ui_str_w(i32 11, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %rp_l, float %rp_t, float %rp_r, float %rp_b, ptr %w_rp, i16 59563, i32 1, i32 %aen, i32 %rp_hvi, i32 %rp_pri, i32 %rp_fci)
  br label %grip

draw_error:
  %err_l = mul i32 12, %sf
  %err_r = sub i32 %pw, %err_l
  %max_mw = sub i32 %err_r, %err_l
  call void @render_measure_text(ptr %memcr, i32 1, i32 %dpi, ptr @g_err_title_w, i32 %max_mw, ptr %tw, ptr %th)
  %et_h = load i32, ptr %th, align 4
  call void @render_measure_text(ptr %memcr, i32 0, i32 %dpi, ptr @g_err_msg_w, i32 %max_mw, ptr %tw, ptr %th)
  %em_h = load i32, ptr %th, align 4

  %eb_t_f0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 1), align 4
  %eb_t_f = fmul float %eb_t_f0, %scf
  %eb_t_i = call i32 @lml_round_i32(float %eb_t_f)
  %g8 = mul i32 8, %sf
  %g4 = mul i32 4, %sf
  %g2 = mul i32 2, %sf
  %em_b = sub i32 %eb_t_i, %g8
  %em_t = sub i32 %em_b, %em_h
  %et_b = sub i32 %em_t, %g4
  %et_t = sub i32 %et_b, %et_h
  %et_b2 = add i32 %et_b, %g2
  %em_b2 = add i32 %em_b, %g2
  call void @render_draw_text(ptr %memcr, i32 1, i32 %dpi, ptr @g_err_title_w, i32 %err_l, i32 %et_t, i32 %err_r, i32 %et_b2, i32 %txt_rgb, i32 2065)
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr @g_err_msg_w, i32 %err_l, i32 %em_t, i32 %err_r, i32 %em_b2, i32 %txt_rgb, i32 2065)

  %ty_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 0), align 4
  %ty_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 1), align 4
  %ty_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 2), align 4
  %ty_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 7, i32 3), align 4
  %ty_l = fmul float %ty_l0, %scf
  %ty_t = fmul float %ty_t0, %scf
  %ty_r = fmul float %ty_r0, %scf
  %ty_b = fmul float %ty_b0, %scf
  %ty_hv = icmp eq i32 %hov, 6
  %ty_pr = icmp eq i32 %prs, 6
  %ty_fc = icmp eq i32 %foc, 6
  %ty_hvi = zext i1 %ty_hv to i32
  %ty_pri = zext i1 %ty_pr to i32
  %ty_fci = zext i1 %ty_fc to i32
  %w_try = call ptr @ui_str_w(i32 7, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %ty_l, float %ty_t, float %ty_r, float %ty_b, ptr %w_try, i16 0, i32 0, i32 1, i32 %ty_hvi, i32 %ty_pri, i32 %ty_fci)

  %sos = load i32, ptr @g_err_show_settings, align 4
  %has_os = icmp ne i32 %sos, 0
  br i1 %has_os, label %draw_os_btn, label %grip
draw_os_btn:
  %os_l0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 0), align 4
  %os_t0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 1), align 4
  %os_r0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 2), align 4
  %os_b0 = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 8, i32 3), align 4
  %os_l = fmul float %os_l0, %scf
  %os_t = fmul float %os_t0, %scf
  %os_r = fmul float %os_r0, %scf
  %os_b = fmul float %os_b0, %scf
  %os_hv = icmp eq i32 %hov, 7
  %os_pr = icmp eq i32 %prs, 7
  %os_fc = icmp eq i32 %foc, 7
  %os_hvi = zext i1 %os_hv to i32
  %os_pri = zext i1 %os_pr to i32
  %os_fci = zext i1 %os_fc to i32
  %w_os = call ptr @ui_str_w(i32 8, i32 %lang)
  call void @render_draw_action_button(ptr %memcr, ptr %canvas, ptr %pal, float %scf, i32 %dpi, float %os_l, float %os_t, float %os_r, float %os_b, ptr %w_os, i16 0, i32 0, i32 1, i32 %os_hvi, i32 %os_pri, i32 %os_fci)
  br label %grip

grip:
  %wf = sitofp i32 %pw to float
  %hf = sitofp i32 %ph to float
  %g13 = fmul float 1.300000e+01, %scf
  %gx = fsub float %wf, %g13
  %gy = fsub float %hf, %g13
  call void @canvas_draw_resize_grip(ptr %canvas, float %gx, float %gy, float %scf, i32 %mut_rgb)
  call void @render_end_frame_rounded(ptr %cr, i32 %w, i32 %h, double 8.0, i32 %bdr_rgb)
  br label %done

done:
  ret i32 0
}

; ============================================================================
; GLib Timer Callbacks
; ============================================================================

define internal i32 @on_tm_spin_tick(ptr %data) minsize optsize nounwind {
entry:
  %ld = load i32, ptr @g_loading, align 4
  %ok = icmp ne i32 %ld, 0
  br i1 %ok, label %step, label %stop
step:
  %s0 = load i32, ptr @g_spin_step, align 4
  %s1 = add i32 %s0, 1
  %s2 = and i32 %s1, 7
  store i32 %s2, ptr @g_spin_step, align 4
  call void @invalidate_popup()
  ret i32 1
stop:
  store i32 0, ptr @g_tm_spin_tick, align 4
  ret i32 0
}

define internal i32 @on_tm_spin_delay(ptr %data) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_tm_spin_delay, align 4
  %ld = load i32, ptr @g_loading, align 4
  %still = icmp ne i32 %ld, 0
  br i1 %still, label %start, label %done
start:
  store i32 1, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_spin_step, align 4
  call void @kill_timer(ptr @g_tm_spin_tick)
  %tid = call i32 @g_timeout_add(i32 90, ptr @on_tm_spin_tick, ptr null)
  store i32 %tid, ptr @g_tm_spin_tick, align 4
  call void @invalidate_popup()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_tm_toast(ptr %data) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_tm_toast, align 4
  store i16 0, ptr @g_toast_w, align 2
  call void @invalidate_overlay()
  ret i32 0
}

define internal i32 @on_tm_tip(ptr %data) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_tm_tip, align 4
  store i32 1, ptr @g_tip_ready, align 4
  call void @invalidate_overlay()
  ret i32 0
}

define internal i32 @on_tm_focus_lost(ptr %data) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_tm_focus, align 4
  %vis = load i32, ptr @g_visible, align 4
  %mo = load i32, ptr @g_menu_open, align 4
  %ok1 = icmp ne i32 %vis, 0
  %ok2 = icmp eq i32 %mo, 0
  %chk = and i1 %ok1, %ok2
  br i1 %chk, label %chk_act, label %done
chk_act:
  %win = load ptr, ptr @g_popup_win, align 8
  %act = call i32 @gtk_window_is_active(ptr %win)
  %inact = icmp eq i32 %act, 0
  br i1 %inact, label %do_hide, label %done
do_hide:
  call void @app_on_popup_hide()
  br label %done
done:
  ret i32 0
}

; ============================================================================
; Popup Event Callbacks
; ============================================================================

define internal i32 @on_popup_configure(ptr %win, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %wp = getelementptr i8, ptr %ev, i64 28
  %hp = getelementptr i8, ptr %ev, i64 32
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %cw = load i32, ptr @g_cur_w, align 4
  %ch = load i32, ptr @g_cur_h, align 4
  %chg1 = icmp ne i32 %w, %cw
  %chg2 = icmp ne i32 %h, %ch
  %chg = or i1 %chg1, %chg2
  br i1 %chg, label %upd, label %done
upd:
  store i32 %w, ptr @g_cur_w, align 4
  store i32 %h, ptr @g_cur_h, align 4
  call void @popup_ensure_layout(i32 %w, i32 %h)
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_tip)
  call void @invalidate_popup()
  call void @invalidate_overlay()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_popup_delete(ptr %win, ptr %ev, ptr %data) minsize optsize nounwind {
  call void @app_on_popup_hide()
  ret i32 1
}

define internal i32 @on_popup_focus_in(ptr %win, ptr %ev, ptr %data) minsize optsize nounwind {
  call void @kill_timer(ptr @g_tm_focus)
  ret i32 0
}

define internal i32 @on_popup_focus_out(ptr %win, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %vis = load i32, ptr @g_visible, align 4
  %mo = load i32, ptr @g_menu_open, align 4
  %ok1 = icmp ne i32 %vis, 0
  %ok2 = icmp eq i32 %mo, 0
  %arm = and i1 %ok1, %ok2
  br i1 %arm, label %do_arm, label %done
do_arm:
  call void @kill_timer(ptr @g_tm_focus)
  %id = call i32 @g_timeout_add(i32 60, ptr @on_tm_focus_lost, ptr null)
  store i32 %id, ptr @g_tm_focus, align 4
  br label %done
done:
  ret i32 0
}

define internal void @popup_update_cursor(ptr %da, i32 %hov) minsize optsize nounwind {
entry:
  %is_grip = icmp eq i32 %hov, 8
  %is_btn = icmp sgt i32 %hov, 0
  %k0 = select i1 %is_btn, i32 1, i32 0
  %nk = select i1 %is_grip, i32 2, i32 %k0
  %ok = load i32, ptr @g_cur_kind, align 4
  %chg = icmp ne i32 %nk, %ok
  br i1 %chg, label %set_c, label %done
set_c:
  store i32 %nk, ptr @g_cur_kind, align 4
  call void @linux_ui_set_cursor(ptr %da, i32 %nk)
  br label %done
done:
  ret void
}

define internal i32 @on_popup_motion(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %xf = fptrunc double %xd to float
  %yf = fptrunc double %yd to float
  %nh = call i32 @popup_hit_test(float %xf, float %yf)
  call void @popup_update_cursor(ptr %da, i32 %nh)
  %oh = load i32, ptr @g_hover_id, align 4
  %chg = icmp ne i32 %nh, %oh
  br i1 %chg, label %upd_hov, label %done
upd_hov:
  store i32 %nh, ptr @g_hover_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_tip)
  call void @invalidate_overlay()
  %h1 = icmp eq i32 %nh, 1
  %h3 = icmp eq i32 %nh, 3
  %h4 = icmp eq i32 %nh, 4
  %h5 = icmp eq i32 %nh, 5
  %a = or i1 %h1, %h3
  %b = or i1 %h4, %h5
  %want = or i1 %a, %b
  br i1 %want, label %arm_tip, label %inv
arm_tip:
  %tid = call i32 @g_timeout_add(i32 500, ptr @on_tm_tip, ptr null)
  store i32 %tid, ptr @g_tm_tip, align 4
  br label %inv
inv:
  call void @invalidate_popup()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_popup_leave(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_tip)
  call void @popup_update_cursor(ptr %da, i32 0)
  call void @invalidate_overlay()
  call void @invalidate_popup()
  ret i32 0
}

define internal i32 @on_popup_btn_press(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %bp = getelementptr i8, ptr %ev, i64 52
  %btn = load i32, ptr %bp, align 4
  %is_l = icmp eq i32 %btn, 1
  br i1 %is_l, label %handle, label %ignore
handle:
  call void @gtk_widget_grab_focus(ptr %da)
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_tip)
  call void @invalidate_overlay()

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

  %hit = call i32 @popup_hit_test(float %xf, float %yf)
  %win = load ptr, ptr @g_popup_win, align 8

  %is_grip = icmp eq i32 %hit, 8
  br i1 %is_grip, label %do_resize, label %chk_bg
do_resize:
  call void @gtk_window_begin_resize_drag(ptr %win, i32 7, i32 1, i32 %rx, i32 %ry, i32 %tm) ; GDK_WINDOW_EDGE_SOUTH_EAST = 7
  ret i32 1
chk_bg:
  %is_bg = icmp eq i32 %hit, 0
  br i1 %is_bg, label %do_move, label %do_press
do_move:
  call void @gtk_window_begin_move_drag(ptr %win, i32 1, i32 %rx, i32 %ry, i32 %tm)
  ret i32 1
do_press:
  store i32 %hit, ptr @g_press_id, align 4
  call void @invalidate_popup()
  ret i32 1
ignore:
  ret i32 0
}

define internal i32 @on_popup_btn_release(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %pr = load i32, ptr @g_press_id, align 4
  %had = icmp ne i32 %pr, 0
  br i1 %had, label %finish, label %done
finish:
  store i32 0, ptr @g_press_id, align 4
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %xf = fptrunc double %xd to float
  %yf = fptrunc double %yd to float
  %uhit = call i32 @popup_hit_test(float %xf, float %yf)
  call void @invalidate_popup()
  %match = icmp eq i32 %uhit, %pr
  br i1 %match, label %act, label %done
act:
  call void @popup_activate_control(i32 %pr)
  ret i32 1
done:
  ret i32 0
}

define internal i32 @on_popup_key_press(ptr %widget, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %sp = getelementptr i8, ptr %ev, i64 24
  %kp = getelementptr i8, ptr %ev, i64 28
  %st = load i32, ptr %sp, align 4
  %kv = load i32, ptr %kp, align 4
  %ctrl_m = and i32 %st, 4
  %is_ctrl = icmp ne i32 %ctrl_m, 0
  %sh_m = and i32 %st, 1
  %sh_b = icmp ne i32 %sh_m, 0
  %sh_i = zext i1 %sh_b to i32

  switch i32 %kv, label %chk_ctrl [
    i32 65307, label %k_esc
    i32 65289, label %k_tab
    i32 65056, label %k_stab
    i32 32,    label %k_space
    i32 65293, label %k_enter
    i32 65421, label %k_enter
  ]

k_esc:
  %mo = load i32, ptr @g_menu_open, align 4
  %is_mo = icmp ne i32 %mo, 0
  br i1 %is_mo, label %esc_m, label %esc_p
esc_m:
  call void @popup_close_menu()
  ret i32 1
esc_p:
  call void @app_on_popup_hide()
  ret i32 1

k_tab:
  call void @popup_advance_focus(i32 %sh_i)
  ret i32 1

k_stab:
  call void @popup_advance_focus(i32 1)
  ret i32 1

k_space:
  %fc_s = load i32, ptr @g_focus_id, align 4
  %has_fcs = icmp ne i32 %fc_s, 0
  br i1 %has_fcs, label %act_fcs, label %open_m_sp
act_fcs:
  call void @popup_activate_control(i32 %fc_s)
  ret i32 1
open_m_sp:
  call void @popup_open_menu()
  ret i32 1

k_enter:
  %fc_e = load i32, ptr @g_focus_id, align 4
  %has_fce = icmp ne i32 %fc_e, 0
  br i1 %has_fce, label %act_fce, label %ent_rep
act_fce:
  call void @popup_activate_control(i32 %fc_e)
  ret i32 1
ent_rep:
  %en_p = call i32 @actions_enabled()
  %ok_p = icmp ne i32 %en_p, 0
  br i1 %ok_p, label %do_rep, label %ret1

chk_ctrl:
  br i1 %is_ctrl, label %ctrl_keys, label %ret0
ctrl_keys:
  %is_c1 = icmp eq i32 %kv, 99
  %is_c2 = icmp eq i32 %kv, 67
  %is_c = or i1 %is_c1, %is_c2
  br i1 %is_c, label %do_cp_chk, label %chk_r
do_cp_chk:
  %ecp = call i32 @actions_enabled()
  %ocp = icmp ne i32 %ecp, 0
  br i1 %ocp, label %do_cp, label %ret1
do_cp:
  call void @app_on_popup_copy()
  ret i32 1
chk_r:
  %is_r1 = icmp eq i32 %kv, 114
  %is_r2 = icmp eq i32 %kv, 82
  %is_r = or i1 %is_r1, %is_r2
  br i1 %is_r, label %do_rp_chk, label %ret0
do_rp_chk:
  %erp = call i32 @actions_enabled()
  %orp = icmp ne i32 %erp, 0
  br i1 %orp, label %do_rep, label %ret1
do_rep:
  call void @app_on_popup_replace()
  ret i32 1

ret1:
  ret i32 1
ret0:
  ret i32 0
}

define internal i32 @on_result_key_press(ptr %tv, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %sp = getelementptr i8, ptr %ev, i64 24
  %kp = getelementptr i8, ptr %ev, i64 28
  %st = load i32, ptr %sp, align 4
  %kv = load i32, ptr %kp, align 4
  %ctrl_m = and i32 %st, 4
  %is_ctrl = icmp ne i32 %ctrl_m, 0
  %sh_m = and i32 %st, 1
  %sh_b = icmp ne i32 %sh_m, 0
  %sh_i = zext i1 %sh_b to i32

  switch i32 %kv, label %chk_ctrl [
    i32 65307, label %rk_esc
    i32 65289, label %rk_tab
    i32 65056, label %rk_stab
    i32 32,    label %rk_space
    i32 65293, label %rk_enter
    i32 65421, label %rk_enter
  ]

rk_esc:
  call void @app_on_popup_hide()
  ret i32 1

rk_tab:
  %da1 = load ptr, ptr @g_popup_da, align 8
  call void @gtk_widget_grab_focus(ptr %da1)
  call void @popup_advance_focus(i32 %sh_i)
  ret i32 1

rk_stab:
  %da2 = load ptr, ptr @g_popup_da, align 8
  call void @gtk_widget_grab_focus(ptr %da2)
  call void @popup_advance_focus(i32 1)
  ret i32 1

rk_space:
  call void @popup_open_menu()
  ret i32 1

rk_enter:
  %en_e = call i32 @actions_enabled()
  %ok_e = icmp ne i32 %en_e, 0
  br i1 %ok_e, label %do_rep, label %ret1

chk_ctrl:
  br i1 %is_ctrl, label %ctrl_keys, label %ret0
ctrl_keys:
  %is_c1 = icmp eq i32 %kv, 99
  %is_c2 = icmp eq i32 %kv, 67
  %is_c = or i1 %is_c1, %is_c2
  br i1 %is_c, label %chk_sel, label %chk_r
chk_sel:
  %buf = load ptr, ptr @g_result_buf, align 8
  %has_sel = call i32 @gtk_text_buffer_get_has_selection(ptr %buf)
  %no_sel = icmp eq i32 %has_sel, 0
  br i1 %no_sel, label %full_cp, label %ret0
full_cp:
  %ecp = call i32 @actions_enabled()
  %ocp = icmp ne i32 %ecp, 0
  br i1 %ocp, label %do_cp, label %ret1
do_cp:
  call void @app_on_popup_copy()
  ret i32 1
chk_r:
  %is_r1 = icmp eq i32 %kv, 114
  %is_r2 = icmp eq i32 %kv, 82
  %is_r = or i1 %is_r1, %is_r2
  br i1 %is_r, label %chk_rp, label %ret0
chk_rp:
  %erp = call i32 @actions_enabled()
  %orp = icmp ne i32 %erp, 0
  br i1 %orp, label %do_rep, label %ret1
do_rep:
  call void @app_on_popup_replace()
  ret i32 1

ret1:
  ret i32 1
ret0:
  ret i32 0
}

; ============================================================================
; Language Picker Popover (GtkPopover + GtkDrawingArea + GtkEntry)
; ============================================================================

define internal void @menu_rebuild_rows() minsize optsize nounwind {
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
  store i32 0, ptr %r0i, align 4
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
  store i32 1, ptr %ahv, align 4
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

define internal float @menu_content_h_px() minsize optsize nounwind {
  %rc = load i32, ptr @g_row_cnt, align 4
  %rcf = sitofp i32 %rc to float
  %rows_h = fmul float %rcf, 3.200000e+01
  %tot = fadd float %rows_h, 8.0
  ret float %tot
}

define internal void @menu_position_and_size() minsize optsize nounwind {
entry:
  %rect = alloca %struct.Rect, align 4
  %pop = load ptr, ptr @g_menu_popover, align 8
  %mda = load ptr, ptr @g_menu_da, align 8
  %ok = icmp ne ptr %pop, null
  br i1 %ok, label %do_pos, label %done
do_pos:
  %tr_l = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 0), align 4
  %tr_t = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 1), align 4
  %tr_r = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 2), align 4
  %tr_b = load float, ptr getelementptr (%struct.PopupRects, ptr @g_rects, i64 0, i32 0, i64 3, i32 3), align 4
  %tr_w = fsub float %tr_r, %tr_l
  %tr_h = fsub float %tr_b, %tr_t

  %rx = call i32 @lml_round_i32(float %tr_l)
  %ry = call i32 @lml_round_i32(float %tr_t)
  %rw = call i32 @lml_round_i32(float %tr_w)
  %rh = call i32 @lml_round_i32(float %tr_h)
  %p0 = getelementptr %struct.Rect, ptr %rect, i64 0, i32 0
  %p1 = getelementptr %struct.Rect, ptr %rect, i64 0, i32 1
  %p2 = getelementptr %struct.Rect, ptr %rect, i64 0, i32 2
  %p3 = getelementptr %struct.Rect, ptr %rect, i64 0, i32 3
  store i32 %rx, ptr %p0, align 4
  store i32 %ry, ptr %p1, align 4
  store i32 %rw, ptr %p2, align 4
  store i32 %rh, ptr %p3, align 4
  call void @gtk_popover_set_pointing_to(ptr %pop, ptr %rect)

  ; Width = max(trigger_w + 4, 260)
  %w_tr = fadd float %tr_w, 4.0
  %mw_f = call float @lml_fmax(float %w_tr, float 2.600000e+02)
  %mw = call i32 @lml_round_i32(float %mw_f)

  ; Height = clamp(62 + content_h, 94, 420)
  %ch = call float @menu_content_h_px()
  %mh_tot = fadd float 6.200000e+01, %ch
  %mh_f0 = call float @lml_fmin(float %mh_tot, float 4.200000e+02)
  %mh_f = call float @lml_fmax(float %mh_f0, float 9.400000e+01)
  %mh = call i32 @lml_round_i32(float %mh_f)

  store i32 %mw, ptr @g_menu_w, align 4
  store i32 %mh, ptr @g_menu_h, align 4
  call void @gtk_widget_set_size_request(ptr %mda, i32 %mw, i32 %mh)
  br label %done
done:
  ret void
}

define internal void @menu_pick_row(i32 %row_idx) minsize optsize nounwind {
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

define internal void @menu_pick_focused_or_first() minsize optsize nounwind {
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

define internal void @menu_step_focus(i32 %delta) minsize optsize nounwind {
entry:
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
  %h = load i32, ptr @g_menu_h, align 4
  %hf = sitofp i32 %h to float
  %list_b = fsub float %hf, 7.0
  %view_h = fsub float %list_b, 5.500000e+01
  %nf = sitofp i32 %npos to float
  %ry = fmul float %nf, 3.200000e+01
  %ryb = fadd float %ry, 3.200000e+01
  %sc0 = load float, ptr @g_menu_scroll, align 4
  %above = fcmp olt float %ry, %sc0
  %sc1 = select i1 %above, float %ry, float %sc0
  %vis_b = fadd float %sc1, %view_h
  %below = fcmp ogt float %ryb, %vis_b
  %sc_b = fsub float %ryb, %view_h
  %sc2 = select i1 %below, float %sc_b, float %sc1
  %ch = call float @menu_content_h_px()
  %max_sc0 = fsub float %ch, %view_h
  %max_sc = call float @lml_fmax(float %max_sc0, float 0.0)
  %sc_cl = call float @lml_fclamp(float %sc2, float 0.0, float %max_sc)
  store float %sc_cl, ptr @g_menu_scroll, align 4
  call void @invalidate_menu()
  br label %done
done:
  ret void
}

define internal i32 @on_menu_draw(ptr %da, ptr %cr, ptr %data) minsize optsize nounwind {
entry:
  %alloc = alloca %struct.Rect, align 4
  %pal = alloca %struct.Theme, align 4
  %canvas = alloca %struct.Canvas, align 8

  call void @gtk_widget_get_allocation(ptr %da, ptr %alloc)
  %wp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 2
  %hp = getelementptr %struct.Rect, ptr %alloc, i64 0, i32 3
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %done, label %prep

prep:
  store i32 %w, ptr @g_menu_w, align 4
  store i32 %h, ptr @g_menu_h, align 4
  %sf = call i32 @linux_ui_widget_scale(ptr %da)
  %dpi = mul i32 %sf, 96
  %scf = sitofp i32 %sf to float
  %pw = mul i32 %w, %sf
  %ph = mul i32 %h, %sf
  %dark = load i32, ptr @g_dark_mode, align 4
  %lang = call i32 @i18n_current()
  %memcr = call ptr @render_begin_frame(i32 %pw, i32 %ph, i32 %dpi, ptr %canvas)
  %ok_cr = icmp ne ptr %memcr, null
  br i1 %ok_cr, label %draw, label %done

draw:
  call void @theme_build(ptr %pal, i32 %dark)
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
  %rad4 = fmul float 4.0, %scf
  %rad6 = fmul float 6.0, %scf

  ; SearchBox rounded frame (l=11, t=15, r=w-11, b=47 in logical px)
  %sb_r = fsub float %wf, 1.100000e+01
  %se = load ptr, ptr @g_search_entry, align 8
  %se_foc = call i32 @gtk_widget_has_focus(ptr %se)
  %is_sf = icmp ne i32 %se_foc, 0
  %sb_bdr = select i1 %is_sf, i32 %act_br, i32 %bdr
  %sbsr0 = fsub float %sb_r, 5.000000e-01
  %sbsl = fmul float 1.150000e+01, %scf
  %sbst = fmul float 1.550000e+01, %scf
  %sbsr = fmul float %sbsr0, %scf
  %sbsb = fmul float 4.650000e+01, %scf
  call void @lml_canvas_stroke_rrect(ptr %canvas, float %sbsl, float %sbst, float %sbsr, float %sbsb, float %rad6, float %scf, i32 %sb_bdr, float 1.0)

  ; Leading search icon (0xE721 = 59169)
  %si_l = mul i32 15, %sf
  %si_r = mul i32 35, %sf
  %si_b = mul i32 47, %sf
  call void @render_draw_glyph(ptr %memcr, i32 5, i32 %dpi, i16 59169, i32 %si_l, i32 %si_l, i32 %si_r, i32 %si_b, i32 %mut)

  ; Scrollable rows viewport: y in [55, h - 7] (logical)
  %list_b = fsub float %hf, 7.0
  %lb_i = call i32 @lml_round_i32(float %list_b)
  %cl_t = mul i32 55, %sf
  %cl_b = mul i32 %lb_i, %sf
  call void @lml_canvas_set_clip(ptr %canvas, i32 0, i32 %cl_t, i32 %pw, i32 %cl_b)
  call void @render_clip_push(ptr %memcr, i32 0, i32 %cl_t, i32 %pw, i32 %cl_b)

  %sc = load float, ptr @g_menu_scroll, align 4
  %rcnt = load i32, ptr @g_row_cnt, align 4
  %hrow = load i32, ptr @g_menu_hover_row, align 4
  %frow = load i32, ptr @g_menu_focus_row, align 4
  %has_rows = icmp sgt i32 %rcnt, 0
  br i1 %has_rows, label %row_loop, label %after_rows

row_loop:
  %i = phi i32 [ 0, %draw ], [ %i1, %row_next ]
  %if = sitofp i32 %i to float
  %ry0 = fmul float %if, 3.200000e+01
  %ry1 = fsub float %ry0, %sc
  %rt = fadd float 5.500000e+01, %ry1
  %rb = fadd float %rt, 3.200000e+01
  %skip_top = fcmp ole float %rb, 5.500000e+01
  %skip_bot = fcmp oge float %rt, %list_b
  %skip = or i1 %skip_top, %skip_bot
  br i1 %skip, label %row_next, label %row_draw

row_draw:
  %i64 = zext i32 %i to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 0
  %vp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %i64, i32 1
  %k = load i32, ptr %kp, align 4
  %v = load i32, ptr %vp, align 4
  %rt_p = fmul float %rt, %scf
  %rb_p = fmul float %rb, %scf
  %rt_i = call i32 @lml_round_i32(float %rt_p)
  %rb_i = call i32 @lml_round_i32(float %rb_p)
  %is_hdr = icmp eq i32 %k, 0
  br i1 %is_hdr, label %draw_hdr, label %draw_item

draw_hdr:
  %hr0 = sub i32 %w, 15
  %hr = mul i32 %hr0, %sf
  %is_sug = icmp eq i32 %v, 0
  %uid = select i1 %is_sug, i32 13, i32 14
  %hw = call ptr @ui_str_w(i32 %uid, i32 %lang)
  call void @render_draw_text(ptr %memcr, i32 2, i32 %dpi, ptr %hw, i32 %si_l, i32 %rt_i, i32 %hr, i32 %rb_i, i32 %mut, i32 2084)
  br label %row_next

draw_item:
  %v64 = zext i32 %v to i64
  %code_p = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i64 0, i64 %v64, i32 0
  %disp_p = getelementptr [256 x %struct.LangEntry], ptr @g_languages, i64 0, i64 %v64, i32 2
  %eq_sel = call i32 @lml_str_eq_icase(ptr %code_p, ptr @g_sel_code)
  %is_sel = icmp ne i32 %eq_sel, 0
  %is_hv = icmp eq i32 %i, %hrow
  %is_fc = icmp eq i32 %i, %frow
  %is_hi = or i1 %is_hv, %is_fc

  %bg_l = fmul float 1.100000e+01, %scf
  %bg_r0 = fsub float %wf, 1.400000e+01
  %bg_r = fmul float %bg_r0, %scf
  br i1 %is_sel, label %fill_sel, label %chk_hi
fill_sel:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %bg_l, float %rt_p, float %bg_r, float %rb_p, float %rad4, i32 %act_bg, float 1.0)
  br label %item_txt
chk_hi:
  br i1 %is_hi, label %fill_hi, label %item_txt
fill_hi:
  call void @lml_canvas_fill_rrect(ptr %canvas, float %bg_l, float %rt_p, float %bg_r, float %rb_p, float %rad4, i32 %hov_bg, float 1.0)
  br label %item_txt

item_txt:
  br i1 %is_sel, label %draw_chk, label %draw_name
draw_chk:
  %ck_l = mul i32 20, %sf
  %ck_r = mul i32 38, %sf
  call void @render_draw_glyph(ptr %memcr, i32 5, i32 %dpi, i16 59198, i32 %ck_l, i32 %rt_i, i32 %ck_r, i32 %rb_i, i32 %txt)
  br label %draw_name
draw_name:
  %nl = mul i32 44, %sf
  %nr0 = sub i32 %w, 18
  %nr = mul i32 %nr0, %sf
  call void @render_draw_text(ptr %memcr, i32 0, i32 %dpi, ptr %disp_p, i32 %nl, i32 %rt_i, i32 %nr, i32 %rb_i, i32 %txt, i32 34852)
  br label %row_next

row_next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, %rcnt
  br i1 %more, label %row_loop, label %after_rows

after_rows:
  call void @render_clip_pop(ptr %memcr)
  call void @lml_canvas_reset_clip(ptr %canvas)

  ; Scrollbar thumb
  %view_h = fsub float %list_b, 5.500000e+01
  %ch = call float @menu_content_h_px()
  %vh1 = fadd float %view_h, 1.0
  %need_sb = fcmp ogt float %ch, %vh1
  br i1 %need_sb, label %draw_sb, label %blit

draw_sb:
  %ratio = fdiv float %view_h, %ch
  %th0 = fmul float %view_h, %ratio
  %th_h = call float @lml_fmax(float %th0, float 2.400000e+01)
  %max_sc = fsub float %ch, %view_h
  %sc_rat = fdiv float %sc, %max_sc
  %avail = fsub float %view_h, %th_h
  %ty_off = fmul float %avail, %sc_rat
  %ty0 = fadd float 5.500000e+01, %ty_off
  %tb0 = fadd float %ty0, %th_h
  %sx_r0 = fsub float %wf, 5.0
  %sx_l0 = fsub float %sx_r0, 5.0
  %sx_l = fmul float %sx_l0, %scf
  %ty = fmul float %ty0, %scf
  %sx_r = fmul float %sx_r0, %scf
  %tb = fmul float %tb0, %scf
  %sbrad = fmul float 2.500000e+00, %scf
  %th_hv = load i32, ptr @g_menu_thumb_hover, align 4
  %th_dr = load i32, ptr @g_menu_scroll_drag, align 4
  %hi_sb = or i32 %th_hv, %th_dr
  %is_hisb = icmp ne i32 %hi_sb, 0
  %sb_idx = select i1 %is_hisb, i32 26, i32 25
  %sb_col = call i32 @theme_rgb(ptr %pal, i32 %sb_idx)
  call void @lml_canvas_fill_rrect(ptr %canvas, float %sx_l, float %ty, float %sx_r, float %tb, float %sbrad, i32 %sb_col, float 1.0)
  br label %blit

blit:
  call void @render_end_frame_rounded(ptr %cr, i32 %w, i32 %h, double 8.0, i32 %bdr)
  br label %done

done:
  ret i32 0
}

define internal void @menu_update_cursor(ptr %da, i32 %over_item) minsize optsize nounwind {
entry:
  %ok = load i32, ptr @g_menu_cur_kind, align 4
  %chg = icmp ne i32 %over_item, %ok
  br i1 %chg, label %set_c, label %done
set_c:
  store i32 %over_item, ptr @g_menu_cur_kind, align 4
  call void @linux_ui_set_cursor(ptr %da, i32 %over_item)
  br label %done
done:
  ret void
}

define internal i32 @on_menu_motion(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %xp = getelementptr i8, ptr %ev, i64 24
  %yp = getelementptr i8, ptr %ev, i64 32
  %xd = load double, ptr %xp, align 8
  %yd = load double, ptr %yp, align 8
  %mxf = fptrunc double %xd to float
  %myf = fptrunc double %yd to float

  %w = load i32, ptr @g_menu_w, align 4
  %h = load i32, ptr @g_menu_h, align 4
  %wf = sitofp i32 %w to float
  %hf = sitofp i32 %h to float
  %list_b = fsub float %hf, 7.0
  %view_h = fsub float %list_b, 5.500000e+01
  %ch = call float @menu_content_h_px()

  %drag = load i32, ptr @g_menu_scroll_drag, align 4
  %is_dr = icmp ne i32 %drag, 0
  br i1 %is_dr, label %do_drag, label %chk_hov

do_drag:
  %sy0 = load float, ptr @g_menu_drag_start_y, align 4
  %ss0 = load float, ptr @g_menu_drag_start_sc, align 4
  %dy = fsub float %myf, %sy0
  %ratio = fdiv float %view_h, %ch
  %th0 = fmul float %view_h, %ratio
  %th_h = call float @lml_fmax(float %th0, float 2.400000e+01)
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
  ret i32 0

chk_hov:
  %sb_l = fsub float %wf, 1.400000e+01
  %in_sbx = fcmp oge float %mxf, %sb_l
  %in_sby1 = fcmp oge float %myf, 5.500000e+01
  %in_sby2 = fcmp ole float %myf, %list_b
  %vh1 = fadd float %view_h, 1.0
  %has_sb = fcmp ogt float %ch, %vh1
  %s1 = and i1 %in_sbx, %in_sby1
  %s2 = and i1 %in_sby2, %has_sb
  %on_sb = and i1 %s1, %s2
  %nsbh = zext i1 %on_sb to i32
  %osbh = load i32, ptr @g_menu_thumb_hover, align 4
  store i32 %nsbh, ptr @g_menu_thumb_hover, align 4

  %in_list1 = fcmp oge float %myf, 5.500000e+01
  %in_list2 = fcmp olt float %myf, %list_b
  %not_sb = xor i1 %on_sb, true
  %in_l12 = and i1 %in_list1, %in_list2
  %in_list = and i1 %in_l12, %not_sb
  br i1 %in_list, label %calc_row, label %set_no_row

calc_row:
  %sc_m = load float, ptr @g_menu_scroll, align 4
  %rel_y = fsub float %myf, 5.500000e+01
  %abs_y = fadd float %rel_y, %sc_m
  %rf = fdiv float %abs_y, 3.200000e+01
  %ri = fptosi float %rf to i32
  %rcnt = load i32, ptr @g_row_cnt, align 4
  %valid1 = icmp sge i32 %ri, 0
  %valid2 = icmp slt i32 %ri, %rcnt
  %valid = and i1 %valid1, %valid2
  br i1 %valid, label %chk_rk, label %set_no_row
chk_rk:
  %r64 = zext i32 %ri to i64
  %kp = getelementptr [280 x %struct.MenuRow], ptr @g_rows, i64 0, i64 %r64, i32 0
  %k = load i32, ptr %kp, align 4
  %is_item = icmp eq i32 %k, 1
  %nhr = select i1 %is_item, i32 %ri, i32 -1
  br label %store_hr
set_no_row:
  br label %store_hr
store_hr:
  %hr_new = phi i32 [ %nhr, %chk_rk ], [ -1, %set_no_row ]
  %hr_old = load i32, ptr @g_menu_hover_row, align 4
  store i32 %hr_new, ptr @g_menu_hover_row, align 4
  %over_it = icmp sge i32 %hr_new, 0
  %ck = zext i1 %over_it to i32
  call void @menu_update_cursor(ptr %da, i32 %ck)
  %chg1 = icmp ne i32 %hr_new, %hr_old
  %chg2 = icmp ne i32 %nsbh, %osbh
  %chg = or i1 %chg1, %chg2
  br i1 %chg, label %inv, label %done
inv:
  call void @invalidate_menu()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_menu_leave(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
  store i32 -1, ptr @g_menu_hover_row, align 4
  store i32 0, ptr @g_menu_thumb_hover, align 4
  call void @menu_update_cursor(ptr %da, i32 0)
  call void @invalidate_menu()
  ret i32 0
}

define internal i32 @on_menu_btn_press(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %bp = getelementptr i8, ptr %ev, i64 52
  %btn = load i32, ptr %bp, align 4
  %is_l = icmp eq i32 %btn, 1
  br i1 %is_l, label %handle, label %ignore
handle:
  %th_h = load i32, ptr @g_menu_thumb_hover, align 4
  %is_sb = icmp ne i32 %th_h, 0
  br i1 %is_sb, label %start_drag, label %chk_row
start_drag:
  %yp = getelementptr i8, ptr %ev, i64 32
  %yd = load double, ptr %yp, align 8
  %yf = fptrunc double %yd to float
  %sc = load float, ptr @g_menu_scroll, align 4
  store i32 1, ptr @g_menu_scroll_drag, align 4
  store float %yf, ptr @g_menu_drag_start_y, align 4
  store float %sc, ptr @g_menu_drag_start_sc, align 4
  ret i32 1
chk_row:
  %hr = load i32, ptr @g_menu_hover_row, align 4
  %valid = icmp sge i32 %hr, 0
  br i1 %valid, label %pick, label %focus_se
pick:
  call void @menu_pick_row(i32 %hr)
  ret i32 1
focus_se:
  %se = load ptr, ptr @g_search_entry, align 8
  call void @gtk_widget_grab_focus(ptr %se)
  ret i32 1
ignore:
  ret i32 0
}

define internal i32 @on_menu_btn_release(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %dr = load i32, ptr @g_menu_scroll_drag, align 4
  %was = icmp ne i32 %dr, 0
  br i1 %was, label %end_dr, label %done
end_dr:
  store i32 0, ptr @g_menu_scroll_drag, align 4
  call void @invalidate_menu()
  br label %done
done:
  ret i32 0
}

define internal i32 @on_menu_scroll(ptr %da, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %dp = getelementptr i8, ptr %ev, i64 44
  %dir = load i32, ptr %dp, align 4
  switch i32 %dir, label %done [
    i32 0, label %s_up
    i32 1, label %s_dn
    i32 4, label %s_smooth
  ]
s_up:
  br label %apply
s_dn:
  br label %apply
s_smooth:
  %dyp = getelementptr i8, ptr %ev, i64 80
  %dyd = load double, ptr %dyp, align 8
  %dyf = fptrunc double %dyd to float
  %dsm = fmul float %dyf, 4.800000e+01
  br label %apply
apply:
  %delta = phi float [ -6.400000e+01, %s_up ], [ 6.400000e+01, %s_dn ], [ %dsm, %s_smooth ]
  %sc = load float, ptr @g_menu_scroll, align 4
  %nsc = fadd float %sc, %delta
  %h = load i32, ptr @g_menu_h, align 4
  %hf = sitofp i32 %h to float
  %list_b = fsub float %hf, 7.0
  %view_h = fsub float %list_b, 5.500000e+01
  %ch = call float @menu_content_h_px()
  %msc0 = fsub float %ch, %view_h
  %msc = call float @lml_fmax(float %msc0, float 0.0)
  %cl = call float @lml_fclamp(float %nsc, float 0.0, float %msc)
  store float %cl, ptr @g_menu_scroll, align 4
  call void @invalidate_menu()
  ret i32 1
done:
  ret i32 0
}

define internal void @on_search_changed(ptr %entry_w, ptr %data) minsize optsize nounwind {
entry:
  %ign = load i32, ptr @g_ignore_search_chg, align 4
  %is_ign = icmp ne i32 %ign, 0
  br i1 %is_ign, label %done, label %upd
upd:
  %txt = call ptr @gtk_entry_get_text(ptr %entry_w)
  %len = call i32 @lml_str_len(ptr %txt)
  %wlen = call i32 @lml_utf8_to_utf16_buf(ptr %txt, i32 %len, ptr @g_search_w, i32 128)
  call void @menu_rebuild_rows()
  call void @menu_position_and_size()
  call void @invalidate_menu()
  br label %done
done:
  ret void
}

define internal i32 @on_search_key_press(ptr %entry_w, ptr %ev, ptr %data) minsize optsize nounwind {
entry:
  %kp = getelementptr i8, ptr %ev, i64 28
  %kv = load i32, ptr %kp, align 4
  switch i32 %kv, label %ret0 [
    i32 65307, label %sk_esc
    i32 65293, label %sk_ent
    i32 65421, label %sk_ent
    i32 65362, label %sk_up
    i32 65364, label %sk_dn
  ]
sk_esc:
  call void @popup_close_menu()
  ret i32 1
sk_ent:
  call void @menu_pick_focused_or_first()
  ret i32 1
sk_up:
  call void @menu_step_focus(i32 -1)
  ret i32 1
sk_dn:
  call void @menu_step_focus(i32 1)
  ret i32 1
ret0:
  ret i32 0
}

define internal i32 @on_search_focus_chg(ptr %entry_w, ptr %ev, ptr %data) minsize optsize nounwind {
  call void @invalidate_menu()
  ret i32 0
}

define internal void @on_menu_closed(ptr %pop, ptr %data) minsize optsize nounwind {
entry:
  store i32 0, ptr @g_menu_open, align 4
  store i16 0, ptr @g_search_w, align 2
  store i32 0, ptr @g_menu_scroll_drag, align 4
  %vis = load i32, ptr @g_visible, align 4
  %is_v = icmp ne i32 %vis, 0
  br i1 %is_v, label %refocus, label %inv
refocus:
  %da = load ptr, ptr @g_popup_da, align 8
  call void @gtk_widget_grab_focus(ptr %da)
  br label %inv
inv:
  call void @invalidate_popup()
  ret void
}

; ============================================================================
; Public API (matching popup.ll)
; ============================================================================

define dso_local i32 @popup_init(ptr %hinst) minsize optsize nounwind {
entry:
  %geom = alloca [56 x i8], align 8
  call void @linux_ui_ensure_css()

  ; Main popup toplevel window
  %win = call ptr @gtk_window_new(i32 0) ; GTK_WINDOW_TOPLEVEL
  %ok = icmp ne ptr %win, null
  br i1 %ok, label %setup_win, label %ret0

setup_win:
  store ptr %win, ptr @g_popup_win, align 8
  call void @gtk_window_set_title(ptr %win, ptr @s_popup_title)
  call void @gtk_window_set_decorated(ptr %win, i32 0)
  call void @gtk_window_set_resizable(ptr %win, i32 1)
  call void @gtk_window_set_keep_above(ptr %win, i32 1)
  call void @gtk_window_set_skip_taskbar_hint(ptr %win, i32 1)
  call void @gtk_window_set_skip_pager_hint(ptr %win, i32 1)
  call void @gtk_window_set_type_hint(ptr %win, i32 1) ; GDK_WINDOW_TYPE_HINT_DIALOG
  call void @gtk_window_set_position(ptr %win, i32 2) ; GTK_WIN_POS_MOUSE
  call void @gtk_window_set_default_size(ptr %win, i32 490, i32 290)
  call void @linux_ui_setup_rgba(ptr %win)

  ; Min size 490x290 (GdkGeometry: min_width@0, min_height@4, GDK_HINT_MIN_SIZE=2)
  %zg = call ptr @memset(ptr %geom, i32 0, i64 56)
  store i32 490, ptr %geom, align 4
  %ghp = getelementptr i8, ptr %geom, i64 4
  store i32 290, ptr %ghp, align 4
  call void @gtk_window_set_geometry_hints(ptr %win, ptr null, ptr %geom, i32 2)

  ; Root GtkOverlay
  %ov = call ptr @gtk_overlay_new()
  call void @gtk_container_add(ptr %win, ptr %ov)

  ; Base child: main card GtkDrawingArea
  %da = call ptr @gtk_drawing_area_new()
  store ptr %da, ptr @g_popup_da, align 8
  call void @gtk_widget_set_size_request(ptr %da, i32 490, i32 290)
  call void @gtk_widget_set_can_focus(ptr %da, i32 1)
  call void @gtk_widget_add_events(ptr %da, i32 2129668)
  call void @gtk_container_add(ptr %ov, ptr %da)

  ; Overlay child 1: native GtkScrolledWindow + read-only wrapped GtkTextView
  %sc = call ptr @gtk_scrolled_window_new(ptr null, ptr null)
  store ptr %sc, ptr @g_result_scroll, align 8
  call void @gtk_scrolled_window_set_policy(ptr %sc, i32 2, i32 1) ; NEVER, AUTOMATIC
  call void @gtk_scrolled_window_set_shadow_type(ptr %sc, i32 0) ; GTK_SHADOW_NONE
  call void @gtk_widget_set_size_request(ptr %sc, i32 1, i32 1)
  call void @gtk_widget_set_halign(ptr %sc, i32 0) ; GTK_ALIGN_FILL
  call void @gtk_widget_set_valign(ptr %sc, i32 0) ; GTK_ALIGN_FILL
  call void @gtk_widget_set_margin_start(ptr %sc, i32 20)
  call void @gtk_widget_set_margin_end(ptr %sc, i32 20)
  call void @gtk_widget_set_margin_top(ptr %sc, i32 132)
  call void @gtk_widget_set_margin_bottom(ptr %sc, i32 68)
  %sctx = call ptr @gtk_widget_get_style_context(ptr %sc)
  call void @gtk_style_context_add_class(ptr %sctx, ptr @s_cls_res)

  %tv = call ptr @gtk_text_view_new()
  store ptr %tv, ptr @g_result_view, align 8
  call void @gtk_text_view_set_editable(ptr %tv, i32 0)
  call void @gtk_text_view_set_cursor_visible(ptr %tv, i32 0)
  call void @gtk_text_view_set_wrap_mode(ptr %tv, i32 3) ; GTK_WRAP_WORD_CHAR
  %buf = call ptr @gtk_text_view_get_buffer(ptr %tv)
  store ptr %buf, ptr @g_result_buf, align 8
  call void @gtk_container_add(ptr %sc, ptr %tv)
  call void @gtk_widget_show(ptr %tv)
  call void @gtk_overlay_add_overlay(ptr %ov, ptr %sc)
  call void @gtk_widget_hide(ptr %sc)

  ; Overlay tooltip & toast are painted in GtkOverlay's draw-after handler
  ; (no extra GtkDrawingArea child, so its GdkWindow never intercepts clicks).
  store ptr %ov, ptr @g_overlay_da, align 8

  call void @gtk_widget_show(ptr %da)
  call void @gtk_widget_show(ptr %ov)

  ; Language picker GtkPopover (Wayland xdg_popup native)
  %pop = call ptr @gtk_popover_new(ptr %da)
  store ptr %pop, ptr @g_menu_popover, align 8
  call void @gtk_popover_set_position(ptr %pop, i32 3) ; GTK_POS_BOTTOM
  call void @gtk_popover_set_modal(ptr %pop, i32 1)
  call void @gtk_popover_set_constrain_to(ptr %pop, i32 0) ; GTK_POPOVER_CONSTRAINT_NONE
  call void @gtk_popover_set_transitions_enabled(ptr %pop, i32 0)
  %pctx = call ptr @gtk_widget_get_style_context(ptr %pop)
  call void @gtk_style_context_add_class(ptr %pctx, ptr @s_cls_pop)

  %mov = call ptr @gtk_overlay_new()
  call void @gtk_container_add(ptr %pop, ptr %mov)

  %mda = call ptr @gtk_drawing_area_new()
  store ptr %mda, ptr @g_menu_da, align 8
  call void @gtk_widget_set_size_request(ptr %mda, i32 260, i32 320)
  call void @gtk_widget_add_events(ptr %mda, i32 2129668)
  call void @gtk_container_add(ptr %mov, ptr %mda)

  %se = call ptr @gtk_entry_new()
  store ptr %se, ptr @g_search_entry, align 8
  call void @gtk_entry_set_has_frame(ptr %se, i32 0)
  call void @gtk_widget_set_halign(ptr %se, i32 0) ; FILL
  call void @gtk_widget_set_valign(ptr %se, i32 1) ; START
  call void @gtk_widget_set_margin_start(ptr %se, i32 36)
  call void @gtk_widget_set_margin_end(ptr %se, i32 16)
  call void @gtk_widget_set_margin_top(ptr %se, i32 20)
  call void @gtk_widget_set_size_request(ptr %se, i32 -1, i32 22)
  call void @gtk_overlay_add_overlay(ptr %mov, ptr %se)

  call void @gtk_widget_show(ptr %mda)
  call void @gtk_widget_show(ptr %se)
  call void @gtk_widget_show(ptr %mov)

  ; Apply initial light theme CSS classes
  call void @style_result_view(i32 0)
  call void @linux_ui_style_entry(ptr %se, i32 0)

  ; Connect signals
  %s1 = call i64 @g_signal_connect_data(ptr %win, ptr @s_sig_conf, ptr @on_popup_configure, ptr null, ptr null, i32 0)
  %s2 = call i64 @g_signal_connect_data(ptr %win, ptr @s_sig_del, ptr @on_popup_delete, ptr null, ptr null, i32 0)
  %s3 = call i64 @g_signal_connect_data(ptr %win, ptr @s_sig_fi, ptr @on_popup_focus_in, ptr null, ptr null, i32 0)
  %s4 = call i64 @g_signal_connect_data(ptr %win, ptr @s_sig_fo, ptr @on_popup_focus_out, ptr null, ptr null, i32 0)

  %s5 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_draw, ptr @on_popup_draw, ptr null, ptr null, i32 0)
  %s6 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_mot, ptr @on_popup_motion, ptr null, ptr null, i32 0)
  %s7 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_lve, ptr @on_popup_leave, ptr null, ptr null, i32 0)
  %s8 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_bp, ptr @on_popup_btn_press, ptr null, ptr null, i32 0)
  %s9 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_br, ptr @on_popup_btn_release, ptr null, ptr null, i32 0)
  %s10 = call i64 @g_signal_connect_data(ptr %da, ptr @s_sig_kp, ptr @on_popup_key_press, ptr null, ptr null, i32 0)

  %s11 = call i64 @g_signal_connect_data(ptr %ov, ptr @s_sig_draw, ptr @on_overlay_draw, ptr null, ptr null, i32 1) ; G_CONNECT_AFTER
  %s12 = call i64 @g_signal_connect_data(ptr %tv, ptr @s_sig_kp, ptr @on_result_key_press, ptr null, ptr null, i32 0)

  %s13 = call i64 @g_signal_connect_data(ptr %pop, ptr @s_sig_cls, ptr @on_menu_closed, ptr null, ptr null, i32 0)
  %s14 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_draw, ptr @on_menu_draw, ptr null, ptr null, i32 0)
  %s15 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_mot, ptr @on_menu_motion, ptr null, ptr null, i32 0)
  %s16 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_lve, ptr @on_menu_leave, ptr null, ptr null, i32 0)
  %s17 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_bp, ptr @on_menu_btn_press, ptr null, ptr null, i32 0)
  %s18 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_br, ptr @on_menu_btn_release, ptr null, ptr null, i32 0)
  %s19 = call i64 @g_signal_connect_data(ptr %mda, ptr @s_sig_scr, ptr @on_menu_scroll, ptr null, ptr null, i32 0)

  %s20 = call i64 @g_signal_connect_data(ptr %se, ptr @s_sig_chg, ptr @on_search_changed, ptr null, ptr null, i32 0)
  %s21 = call i64 @g_signal_connect_data(ptr %se, ptr @s_sig_kp, ptr @on_search_key_press, ptr null, ptr null, i32 0)
  %s22 = call i64 @g_signal_connect_data(ptr %se, ptr @s_sig_fi, ptr @on_search_focus_chg, ptr null, ptr null, i32 0)
  %s23 = call i64 @g_signal_connect_data(ptr %se, ptr @s_sig_fo, ptr @on_search_focus_chg, ptr null, ptr null, i32 0)

  ret i32 1
ret0:
  ret i32 0
}

define dso_local ptr @popup_hwnd() minsize optsize nounwind {
  %h = load ptr, ptr @g_popup_win, align 8
  ret ptr %h
}

define dso_local i32 @popup_is_visible() minsize optsize nounwind {
  %v = load i32, ptr @g_visible, align 4
  ret i32 %v
}

define dso_local void @popup_set_dark_mode(i32 %dark) minsize optsize nounwind {
  store i32 %dark, ptr @g_dark_mode, align 4
  call void @style_result_view(i32 %dark)
  %se = load ptr, ptr @g_search_entry, align 8
  call void @linux_ui_style_entry(ptr %se, i32 %dark)
  call void @invalidate_popup()
  call void @invalidate_overlay()
  call void @invalidate_menu()
  ret void
}

define dso_local void @popup_refresh_languages() minsize optsize nounwind {
  %tgt = call ptr @state_target_language()
  %code_p = getelementptr %struct.LangEntry, ptr %tgt, i32 0, i32 0
  %disp_p = getelementptr %struct.LangEntry, ptr %tgt, i32 0, i32 2
  %c1 = call i32 @lml_str_copy(ptr @g_sel_code, i32 16, ptr %code_p)
  %c2 = call i32 @lml_wstr_copy(ptr @g_sel_name_w, i32 64, ptr %disp_p)
  call void @popup_mark_layout_dirty()
  %cw = load i32, ptr @g_cur_w, align 4
  %ch = load i32, ptr @g_cur_h, align 4
  call void @popup_ensure_layout(i32 %cw, i32 %ch)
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

define dso_local void @popup_set_loading(i32 %loading) minsize optsize nounwind {
entry:
  store i32 %loading, ptr @g_loading, align 4
  %is_ld = icmp ne i32 %loading, 0
  br i1 %is_ld, label %on_ld, label %off_ld
on_ld:
  store i32 0, ptr @g_err_visible, align 4
  store i32 0, ptr @g_has_result, align 4
  store i32 0, ptr @g_show_spinner, align 4
  call void @kill_timer(ptr @g_tm_spin_delay)
  call void @kill_timer(ptr @g_tm_spin_tick)
  %id = call i32 @g_timeout_add(i32 500, ptr @on_tm_spin_delay, ptr null)
  store i32 %id, ptr @g_tm_spin_delay, align 4
  br label %sync
off_ld:
  store i32 0, ptr @g_show_spinner, align 4
  call void @kill_timer(ptr @g_tm_spin_delay)
  call void @kill_timer(ptr @g_tm_spin_tick)
  br label %sync
sync:
  call void @popup_mark_layout_dirty()
  call void @sync_result_view_vis()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_result(ptr %text_w, i32 %has_res) minsize optsize nounwind {
entry:
  %u8_len = alloca i32, align 4
  %iter = alloca [80 x i8], align 8
  %old = load ptr, ptr @g_result_w, align 8
  call void @lml_free(ptr %old)
  store ptr null, ptr @g_result_w, align 8
  store i32 %has_res, ptr @g_has_result, align 4
  store i32 0, ptr @g_loading, align 4
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_err_visible, align 4
  call void @kill_timer(ptr @g_tm_spin_delay)
  call void @kill_timer(ptr @g_tm_spin_tick)

  %buf = load ptr, ptr @g_result_buf, align 8
  %has_t = icmp ne ptr %text_w, null
  br i1 %has_t, label %copy_t, label %clear_ed

copy_t:
  %len = call i32 @lml_wstr_len(ptr %text_w)
  %l1 = add i32 %len, 1
  %l64 = sext i32 %l1 to i64
  %bytes = mul i64 %l64, 2
  %cp = call ptr @lml_alloc_zero(i64 %bytes)
  %cp_ok = icmp ne ptr %cp, null
  br i1 %cp_ok, label %do_cp, label %clear_ed
do_cp:
  %w = call i32 @lml_wstr_copy(ptr %cp, i32 %l1, ptr %text_w)
  store ptr %cp, ptr @g_result_w, align 8
  %has_b = icmp ne ptr %buf, null
  br i1 %has_b, label %set_buf, label %sync
set_buf:
  store i32 0, ptr %u8_len, align 4
  %u8 = call ptr @lml_utf16_to_utf8_alloc(ptr %cp, ptr %u8_len)
  %u8_ok = icmp ne ptr %u8, null
  br i1 %u8_ok, label %put_u8, label %clear_ed
put_u8:
  %ul = load i32, ptr %u8_len, align 4
  call void @gtk_text_buffer_set_text(ptr %buf, ptr %u8, i32 %ul)
  call void @lml_free(ptr %u8)
  call void @gtk_text_buffer_get_start_iter(ptr %buf, ptr %iter)
  call void @gtk_text_buffer_place_cursor(ptr %buf, ptr %iter)
  %sc = load ptr, ptr @g_result_scroll, align 8
  %adj = call ptr @gtk_scrolled_window_get_vadjustment(ptr %sc)
  %has_adj = icmp ne ptr %adj, null
  br i1 %has_adj, label %rst_sc, label %sync
rst_sc:
  call void @gtk_adjustment_set_value(ptr %adj, double 0.0)
  br label %sync

clear_ed:
  %has_b2 = icmp ne ptr %buf, null
  br i1 %has_b2, label %clr_b, label %sync
clr_b:
  call void @gtk_text_buffer_set_text(ptr %buf, ptr @s_empty, i32 0)
  br label %sync

sync:
  call void @popup_mark_layout_dirty()
  call void @sync_result_view_vis()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_error(ptr %title_w, ptr %msg_w, i32 %show_settings) minsize optsize nounwind {
entry:
  call void @popup_close_menu()
  call void @kill_timer(ptr @g_tm_spin_delay)
  call void @kill_timer(ptr @g_tm_spin_tick)
  store i32 0, ptr @g_loading, align 4
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_has_result, align 4
  store i32 1, ptr @g_err_visible, align 4
  store i32 %show_settings, ptr @g_err_show_settings, align 4
  %c1 = call i32 @lml_wstr_copy(ptr @g_err_title_w, i32 256, ptr %title_w)
  %c2 = call i32 @lml_wstr_copy(ptr @g_err_msg_w, i32 512, ptr %msg_w)
  call void @popup_mark_layout_dirty()
  %cw = load i32, ptr @g_cur_w, align 4
  %ch = load i32, ptr @g_cur_h, align 4
  call void @popup_ensure_layout(i32 %cw, i32 %ch)
  call void @sync_result_view_vis()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_clear_error() minsize optsize nounwind {
  store i32 0, ptr @g_err_visible, align 4
  call void @popup_mark_layout_dirty()
  call void @sync_result_view_vis()
  call void @invalidate_popup()
  ret void
}

define dso_local void @popup_set_toast(ptr %msg_w) minsize optsize nounwind {
entry:
  call void @kill_timer(ptr @g_tm_toast)
  %has = icmp ne ptr %msg_w, null
  br i1 %has, label %copy_m, label %clr
copy_m:
  %len = call i32 @lml_wstr_copy(ptr @g_toast_w, i32 256, ptr %msg_w)
  %nz = icmp sgt i32 %len, 0
  br i1 %nz, label %arm, label %inv
arm:
  %id = call i32 @g_timeout_add(i32 5000, ptr @on_tm_toast, ptr null)
  store i32 %id, ptr @g_tm_toast, align 4
  br label %inv
clr:
  store i16 0, ptr @g_toast_w, align 2
  br label %inv
inv:
  call void @invalidate_overlay()
  ret void
}

define dso_local void @popup_open_menu() minsize optsize nounwind {
entry:
  %ph_u8 = alloca [256 x i8], align 1
  %mo = load i32, ptr @g_menu_open, align 4
  %ev = load i32, ptr @g_err_visible, align 4
  %skip1 = icmp ne i32 %mo, 0
  %skip2 = icmp ne i32 %ev, 0
  %skip = or i1 %skip1, %skip2
  br i1 %skip, label %done, label %open
open:
  store i32 1, ptr @g_menu_open, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_tip)
  call void @kill_timer(ptr @g_tm_focus)
  call void @invalidate_overlay()

  ; Update localized placeholder on search GtkEntry
  %lang = call i32 @i18n_current()
  %ph_w = call ptr @ui_str_w(i32 1, i32 %lang)
  %ph_wlen = call i32 @lml_wstr_len(ptr %ph_w)
  %ph_ulen = call i32 @lml_utf16_to_utf8_buf(ptr %ph_w, i32 %ph_wlen, ptr %ph_u8, i32 256)
  %se = load ptr, ptr @g_search_entry, align 8
  call void @gtk_entry_set_placeholder_text(ptr %se, ptr %ph_u8)

  store i16 0, ptr @g_search_w, align 2
  store i32 1, ptr @g_ignore_search_chg, align 4
  call void @gtk_entry_set_text(ptr %se, ptr @s_empty)
  store i32 0, ptr @g_ignore_search_chg, align 4

  call void @menu_rebuild_rows()
  call void @menu_position_and_size()
  %pop = load ptr, ptr @g_menu_popover, align 8
  call void @gtk_popover_popup(ptr %pop)
  call void @gtk_widget_grab_focus(ptr %se)
  call void @invalidate_popup()
  call void @invalidate_menu()
  br label %done
done:
  ret void
}

define dso_local void @popup_close_menu() minsize optsize nounwind {
entry:
  %mo = load i32, ptr @g_menu_open, align 4
  %is_mo = icmp ne i32 %mo, 0
  br i1 %is_mo, label %close, label %done
close:
  store i32 0, ptr @g_menu_open, align 4
  store i16 0, ptr @g_search_w, align 2
  store i32 0, ptr @g_menu_scroll_drag, align 4
  %pop = load ptr, ptr @g_menu_popover, align 8
  call void @gtk_popover_popdown(ptr %pop)
  %vis = load i32, ptr @g_visible, align 4
  %is_v = icmp ne i32 %vis, 0
  br i1 %is_v, label %refocus, label %inv
refocus:
  %da = load ptr, ptr @g_popup_da, align 8
  call void @gtk_widget_grab_focus(ptr %da)
  br label %inv
inv:
  call void @invalidate_popup()
  br label %done
done:
  ret void
}

define dso_local void @popup_show(ptr %anchor) minsize optsize nounwind {
entry:
  %x = alloca i32, align 4
  %y = alloca i32, align 4
  %w = alloca i32, align 4
  %h = alloca i32, align 4
  %win = load ptr, ptr @g_popup_win, align 8
  %has = icmp ne ptr %win, null
  br i1 %has, label %do_show, label %done
do_show:
  call void @popup_close_menu()
  store i16 0, ptr @g_toast_w, align 2
  store i32 0, ptr @g_hover_id, align 4
  store i32 0, ptr @g_press_id, align 4
  store i32 0, ptr @g_focus_id, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_toast)
  call void @kill_timer(ptr @g_tm_tip)
  call void @kill_timer(ptr @g_tm_focus)

  %cx = load i32, ptr %anchor, align 4
  %cyp = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 1
  %cy = load i32, ptr %cyp, align 4
  %wa = getelementptr %struct.PopupAnchor, ptr %anchor, i64 0, i32 2
  call void @place_popup(i32 %cx, i32 %cy, ptr %wa, float 4.900000e+02, float 2.900000e+02, ptr %x, ptr %y, ptr %w, ptr %h)
  %px = load i32, ptr %x, align 4
  %py = load i32, ptr %y, align 4
  %pw = load i32, ptr %w, align 4
  %ph_i = load i32, ptr %h, align 4

  store i32 %pw, ptr @g_cur_w, align 4
  store i32 %ph_i, ptr @g_cur_h, align 4
  call void @gtk_window_resize(ptr %win, i32 %pw, i32 %ph_i)
  call void @gtk_window_move(ptr %win, i32 %px, i32 %py)
  call void @popup_mark_layout_dirty()
  call void @popup_ensure_layout(i32 %pw, i32 %ph_i)
  call void @sync_result_view_vis()

  store i32 1, ptr @g_visible, align 4
  call void @gtk_widget_show(ptr %win)
  call void @gtk_window_present(ptr %win)
  %da = load ptr, ptr @g_popup_da, align 8
  call void @gtk_widget_grab_focus(ptr %da)
  call void @invalidate_popup()
  call void @invalidate_overlay()
  br label %done
done:
  ret void
}

define dso_local void @popup_hide() minsize optsize nounwind {
entry:
  %win = load ptr, ptr @g_popup_win, align 8
  %has = icmp ne ptr %win, null
  br i1 %has, label %do_hide, label %done
do_hide:
  call void @popup_close_menu()
  store i32 0, ptr @g_visible, align 4
  store i16 0, ptr @g_toast_w, align 2
  store i32 0, ptr @g_show_spinner, align 4
  store i32 0, ptr @g_tip_ready, align 4
  call void @kill_timer(ptr @g_tm_spin_delay)
  call void @kill_timer(ptr @g_tm_spin_tick)
  call void @kill_timer(ptr @g_tm_toast)
  call void @kill_timer(ptr @g_tm_tip)
  call void @kill_timer(ptr @g_tm_focus)
  call void @gtk_widget_hide(ptr %win)
  br label %done
done:
  ret void
}

define dso_local void @popup_detach_fonts() minsize optsize nounwind {
  ret void
}
