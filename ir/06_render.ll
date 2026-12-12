; 06_render.ll -- DeepL-Popup theme palette, spinner/grip, and Fluent widget
; renderers built on top of lml/gfx (SDF canvas, DIB, multi-DPI FontCache).

%struct.Rect = type { i32, i32, i32, i32 }
%struct.Col = type { i32, float }
%struct.Theme = type { [34 x %struct.Col] }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }
%struct.LmlDib = type { ptr, ptr, ptr, ptr, i32, i32 }
%struct.LmlFontSpec = type { ptr, float, i32 }
%struct.LmlFontSet = type { i32, [8 x ptr] }
%struct.LmlFontCache = type { i32, i32, [4 x %struct.LmlFontSet] }

; lml/core & lml/gfx imports
declare float @lml_fmin(float, float)
declare float @lml_fmax(float, float)
declare float @lml_fclamp(float, float, float)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_floor_i32(float)
declare i32 @lml_ceil_i32(float)
declare i32 @lml_round_i32(float)
declare i32 @lml_wstr_len(ptr)

declare i32 @lml_color_to_colorref(i32)
declare i32 @lml_color_over(i32, float, i32)
declare i32 @lml_blend_pixel(i32, i32, float, float)
declare float @lml_rounded_box_sdf(float, float, float)
declare void @lml_canvas_init(ptr, ptr, i32, i32, i32)
declare void @lml_canvas_set_clip(ptr, i32, i32, i32, i32)
declare void @lml_canvas_reset_clip(ptr)
declare void @lml_canvas_clear(ptr, i32)
declare void @lml_canvas_fill_rect(ptr, float, float, float, float, i32, float)
declare void @lml_canvas_fill_rrect(ptr, float, float, float, float, float, i32, float)
declare void @lml_canvas_stroke_rrect(ptr, float, float, float, float, float, float, i32, float)
declare void @lml_canvas_fill_circle(ptr, float, float, float, i32, float)
declare i32 @lml_dib_ensure(ptr, i32, i32, i32)
declare void @lml_dib_begin_canvas(ptr, ptr, i32, i32)
declare i32 @lml_dib_present(ptr, ptr, i32, i32)
declare void @lml_dib_destroy(ptr)
declare ptr @lml_font_cache_get(ptr, ptr, i32, ptr, i32, i32)
declare void @lml_font_cache_destroy(ptr)

; Win32 GDI imports (for brush & custom text widgets)
declare dllimport ptr @SelectObject(ptr, ptr)
declare dllimport i32 @DeleteObject(ptr)
declare dllimport ptr @CreateSolidBrush(i32)
declare dllimport i32 @SetBkMode(ptr, i32)
declare dllimport i32 @SetTextColor(ptr, i32)
declare dllimport i32 @SaveDC(ptr)
declare dllimport i32 @RestoreDC(ptr, i32)
declare dllimport i32 @IntersectClipRect(ptr, i32, i32, i32, i32)
declare dllimport i32 @DrawTextW(ptr, ptr, i32, ptr, i32)

; Module state (lml/gfx contexts + child EDIT surface brushes)
@g_dib = internal global %struct.LmlDib zeroinitializer, align 8
@g_font_cache = internal global %struct.LmlFontCache zeroinitializer, align 8
@g_brush_surf_light = internal global ptr null, align 8
@g_brush_surf_dark = internal global ptr null, align 8

; 7 UI font specifications (null => Segoe UI, inttoptr 1 => auto icon font)
@g_font_specs = private unnamed_addr constant [7 x %struct.LmlFontSpec] [
  %struct.LmlFontSpec { ptr null, float 1.400000e+01, i32 400 },
  %struct.LmlFontSpec { ptr null, float 1.400000e+01, i32 600 },
  %struct.LmlFontSpec { ptr null, float 1.200000e+01, i32 400 },
  %struct.LmlFontSpec { ptr null, float 2.000000e+01, i32 600 },
  %struct.LmlFontSpec { ptr inttoptr (i64 1 to ptr), float 1.600000e+01, i32 400 },
  %struct.LmlFontSpec { ptr inttoptr (i64 1 to ptr), float 1.400000e+01, i32 400 },
  %struct.LmlFontSpec { ptr inttoptr (i64 1 to ptr), float 1.200000e+01, i32 400 }
], align 8

@w_ctrl = private unnamed_addr constant [5 x i16] [i16 67, i16 116, i16 114, i16 108, i16 0], align 2
@w_plus = private unnamed_addr constant [2 x i16] [i16 43, i16 0], align 2

@g_spin_dx = private unnamed_addr constant [8 x float] [float 1.0, float 0x3FE6A09E60000000, float 0.0, float 0xBFE6A09E60000000, float -1.0, float 0xBFE6A09E60000000, float 0.0, float 0x3FE6A09E60000000], align 4
@g_spin_dy = private unnamed_addr constant [8 x float] [float 0.0, float 0x3FE6A09E60000000, float 1.0, float 0x3FE6A09E60000000, float 0.0, float 0xBFE6A09E60000000, float -1.0, float 0xBFE6A09E60000000], align 4
@g_spin_alpha = private unnamed_addr constant [8 x float] [float 1.0, float 0x3FEB333340000000, float 0x3FE6666660000000, float 0x3FE19999A0000000, float 0x3FD99999A0000000, float 0x3FD3333340000000, float 0x3FC99999A0000000, float 0x3FC0000000000000], align 4

@g_grip_x = private unnamed_addr constant [6 x float] [float 9.0, float 5.0, float 9.0, float 1.0, float 5.0, float 9.0], align 4
@g_grip_y = private unnamed_addr constant [6 x float] [float 1.0, float 5.0, float 5.0, float 9.0, float 9.0, float 9.0], align 4

; ============================================================================
; Theme palette matching ui/theme.slint
; ============================================================================

define internal void @theme_set(ptr %pal, i32 %idx, i32 %rgb, float %a) minsize optsize {
  %i64 = zext i32 %idx to i64
  %cp = getelementptr %struct.Theme, ptr %pal, i64 0, i32 0, i64 %i64, i32 0
  %ap = getelementptr %struct.Theme, ptr %pal, i64 0, i32 0, i64 %i64, i32 1
  store i32 %rgb, ptr %cp, align 4
  store float %a, ptr %ap, align 4
  ret void
}

define dso_local i32 @theme_rgb(ptr %pal, i32 %idx) minsize optsize {
  %i64 = zext i32 %idx to i64
  %cp = getelementptr %struct.Theme, ptr %pal, i64 0, i32 0, i64 %i64, i32 0
  %v = load i32, ptr %cp, align 4
  ret i32 %v
}

define dso_local float @theme_a(ptr %pal, i32 %idx) minsize optsize {
  %i64 = zext i32 %idx to i64
  %ap = getelementptr %struct.Theme, ptr %pal, i64 0, i32 0, i64 %i64, i32 1
  %v = load float, ptr %ap, align 4
  ret float %v
}

define dso_local void @theme_build(ptr %pal, i32 %dark) minsize optsize {
entry:
  ; Shared colors (both themes)
  call void @theme_set(ptr %pal, i32 14, i32 28873,    float 1.0) ; primary #0070c9
  call void @theme_set(ptr %pal, i32 15, i32 21417,    float 1.0) ; primary-hover #0053a9
  call void @theme_set(ptr %pal, i32 16, i32 14477,    float 1.0) ; primary-pressed #00388d
  call void @theme_set(ptr %pal, i32 17, i32 15595263, float 1.0) ; primary-text #edf6ff
  call void @theme_set(ptr %pal, i32 21, i32 28873,    float 1.0) ; active-border #0070c9
  call void @theme_set(ptr %pal, i32 32, i32 5592405,  float 1.0) ; toast-bg #555555
  call void @theme_set(ptr %pal, i32 33, i32 16777215, float 1.0) ; toast-text #ffffff

  %is_dark = icmp ne i32 %dark, 0
  br i1 %is_dark, label %dark_pal, label %light_pal

dark_pal:
  call void @theme_set(ptr %pal, i32 0,  i32 2697513,  float 1.0) ; card #292929
  call void @theme_set(ptr %pal, i32 1,  i32 2697513,  float 1.0) ; surface #292929
  call void @theme_set(ptr %pal, i32 2,  i32 4079166,  float 1.0) ; border #3e3e3e
  call void @theme_set(ptr %pal, i32 3,  i32 16119285, float 1.0) ; text #f5f5f5
  call void @theme_set(ptr %pal, i32 4,  i32 13027014, float 1.0) ; text-muted #c6c6c6
  call void @theme_set(ptr %pal, i32 5,  i32 16757415, float 1.0) ; danger #ffb2a7
  call void @theme_set(ptr %pal, i32 6,  i32 2697513,  float 1.0) ; basic-bg #292929
  call void @theme_set(ptr %pal, i32 7,  i32 4079166,  float 1.0) ; basic-bg-hover #3e3e3e
  call void @theme_set(ptr %pal, i32 8,  i32 1644825,  float 1.0) ; basic-bg-pressed #191919
  call void @theme_set(ptr %pal, i32 9,  i32 5592405,  float 1.0) ; basic-border #555555
  call void @theme_set(ptr %pal, i32 10, i32 4079166,  float 1.0) ; basic-border-hover #3e3e3e
  call void @theme_set(ptr %pal, i32 11, i32 1644825,  float 1.0) ; basic-border-pressed #191919
  call void @theme_set(ptr %pal, i32 12, i32 0,        float 0x3FC3333340000000) ; ghost-hover #00000026 (~0.15)
  call void @theme_set(ptr %pal, i32 13, i32 0,        float 2.500000e-01)       ; ghost-pressed #00000040 (0.25)
  call void @theme_set(ptr %pal, i32 18, i32 0,        float 0x3FC3333340000000) ; disabled-bg #00000026
  call void @theme_set(ptr %pal, i32 19, i32 16777215, float 0x3FD6666660000000) ; disabled-text #ffffff59 (~0.35)
  call void @theme_set(ptr %pal, i32 20, i32 14477,    float 1.0) ; active-bg #00388d
  call void @theme_set(ptr %pal, i32 22, i32 15595263, float 1.0) ; active-text #edf6ff
  call void @theme_set(ptr %pal, i32 23, i32 4079166,  float 1.0) ; item-hover #3e3e3e
  call void @theme_set(ptr %pal, i32 24, i32 16777215, float 1.0) ; focus #ffffff
  call void @theme_set(ptr %pal, i32 25, i32 11250603, float 1.0) ; scroll-thumb #ababab
  call void @theme_set(ptr %pal, i32 26, i32 16119285, float 1.0) ; scroll-thumb-hover #f5f5f5
  call void @theme_set(ptr %pal, i32 27, i32 5592405,  float 1.0) ; tooltip-bg #555555
  call void @theme_set(ptr %pal, i32 28, i32 16777215, float 1.0) ; tooltip-text #ffffff
  call void @theme_set(ptr %pal, i32 29, i32 11119017, float 1.0) ; tooltip-border #a9a9a9
  call void @theme_set(ptr %pal, i32 30, i32 4079166,  float 1.0) ; key-bg #3e3e3e
  call void @theme_set(ptr %pal, i32 31, i32 7303023,  float 1.0) ; key-border #6f6f6f
  ret void

light_pal:
  call void @theme_set(ptr %pal, i32 0,  i32 16119285, float 1.0) ; card #f5f5f5
  call void @theme_set(ptr %pal, i32 1,  i32 16777215, float 1.0) ; surface #ffffff
  call void @theme_set(ptr %pal, i32 2,  i32 15066597, float 1.0) ; border #e5e5e5
  call void @theme_set(ptr %pal, i32 3,  i32 2697513,  float 1.0) ; text #292929
  call void @theme_set(ptr %pal, i32 4,  i32 7303023,  float 1.0) ; text-muted #6f6f6f
  call void @theme_set(ptr %pal, i32 5,  i32 9843494,  float 1.0) ; danger #963326
  call void @theme_set(ptr %pal, i32 6,  i32 16777215, float 1.0) ; basic-bg #ffffff
  call void @theme_set(ptr %pal, i32 7,  i32 16119285, float 1.0) ; basic-bg-hover #f5f5f5
  call void @theme_set(ptr %pal, i32 8,  i32 15066597, float 1.0) ; basic-bg-pressed #e5e5e5
  call void @theme_set(ptr %pal, i32 9,  i32 15066597, float 1.0) ; basic-border #e5e5e5
  call void @theme_set(ptr %pal, i32 10, i32 13027014, float 1.0) ; basic-border-hover #c6c6c6
  call void @theme_set(ptr %pal, i32 11, i32 11250603, float 1.0) ; basic-border-pressed #ababab
  call void @theme_set(ptr %pal, i32 12, i32 0,        float 0x3FA99999A0000000) ; ghost-hover #0000000d (~0.05)
  call void @theme_set(ptr %pal, i32 13, i32 0,        float 0x3FB99999A0000000) ; ghost-pressed #0000001a (~0.10)
  call void @theme_set(ptr %pal, i32 18, i32 0,        float 0x3FA0000000000000) ; disabled-bg #00000008 (~0.031)
  call void @theme_set(ptr %pal, i32 19, i32 0,        float 2.500000e-01)       ; disabled-text #00000040 (0.25)
  call void @theme_set(ptr %pal, i32 20, i32 15595263, float 1.0) ; active-bg #edf6ff
  call void @theme_set(ptr %pal, i32 22, i32 21417,    float 1.0) ; active-text #0053a9
  call void @theme_set(ptr %pal, i32 23, i32 15066597, float 1.0) ; item-hover #e5e5e5
  call void @theme_set(ptr %pal, i32 24, i32 28873,    float 1.0) ; focus #0070c9
  call void @theme_set(ptr %pal, i32 25, i32 13027014, float 1.0) ; scroll-thumb #c6c6c6
  call void @theme_set(ptr %pal, i32 26, i32 11250603, float 1.0) ; scroll-thumb-hover #ababab
  call void @theme_set(ptr %pal, i32 27, i32 16777215, float 1.0) ; tooltip-bg #ffffff
  call void @theme_set(ptr %pal, i32 28, i32 1644825,  float 1.0) ; tooltip-text #191919
  call void @theme_set(ptr %pal, i32 29, i32 13882323, float 1.0) ; tooltip-border #d3d3d3
  call void @theme_set(ptr %pal, i32 30, i32 16119285, float 1.0) ; key-bg #f5f5f5
  call void @theme_set(ptr %pal, i32 31, i32 13027014, float 1.0) ; key-border #c6c6c6
  ret void
}

define dso_local ptr @theme_brush_surface(i32 %dark) minsize optsize {
entry:
  %is_dark = icmp ne i32 %dark, 0
  br i1 %is_dark, label %dark_b, label %light_b
dark_b:
  %bd = load ptr, ptr @g_brush_surf_dark, align 8
  %has_d = icmp ne ptr %bd, null
  br i1 %has_d, label %ret_d, label %mk_d
mk_d:
  %cd = call i32 @lml_color_to_colorref(i32 2697513) ; #292929
  %nd = call ptr @CreateSolidBrush(i32 %cd)
  store ptr %nd, ptr @g_brush_surf_dark, align 8
  ret ptr %nd
ret_d:
  ret ptr %bd
light_b:
  %bl = load ptr, ptr @g_brush_surf_light, align 8
  %has_l = icmp ne ptr %bl, null
  br i1 %has_l, label %ret_l, label %mk_l
mk_l:
  %cl = call i32 @lml_color_to_colorref(i32 16777215) ; #ffffff
  %nl = call ptr @CreateSolidBrush(i32 %cl)
  store ptr %nl, ptr @g_brush_surf_light, align 8
  ret ptr %nl
ret_l:
  ret ptr %bl
}


; 8-dot circular loading spinner (step advances 0..7 clockwise)
define dso_local void @canvas_draw_spinner(ptr %c, float %cx, float %cy, float %radius, float %dot_r, i32 %step, i32 %rgb) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %loop ]
  %i64 = zext i32 %i to i64
  %px = getelementptr [8 x float], ptr @g_spin_dx, i64 0, i64 %i64
  %py = getelementptr [8 x float], ptr @g_spin_dy, i64 0, i64 %i64
  %dx0 = load float, ptr %px, align 4
  %dy0 = load float, ptr %py, align 4
  %ox = fmul float %dx0, %radius
  %oy = fmul float %dy0, %radius
  %x = fadd float %cx, %ox
  %y = fadd float %cy, %oy
  %diff = sub i32 %step, %i
  %aidx = and i32 %diff, 7
  %a64 = zext i32 %aidx to i64
  %pa = getelementptr [8 x float], ptr @g_spin_alpha, i64 0, i64 %a64
  %alpha = load float, ptr %pa, align 4
  call void @lml_canvas_fill_circle(ptr %c, float %x, float %y, float %dot_r, i32 %rgb, float %alpha)
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 8
  br i1 %more, label %loop, label %done
done:
  ret void
}

; 6-dot resize grip matching ui/components.slint ResizeGrip (12x12 DIP)
define dso_local void @canvas_draw_resize_grip(ptr %c, float %x, float %y, float %scale, i32 %rgb) minsize optsize {
entry:
  %dot = fmul float 2.0, %scale
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %loop ]
  %i64 = zext i32 %i to i64
  %gxp = getelementptr [6 x float], ptr @g_grip_x, i64 0, i64 %i64
  %gyp = getelementptr [6 x float], ptr @g_grip_y, i64 0, i64 %i64
  %gx = load float, ptr %gxp, align 4
  %gy = load float, ptr %gyp, align 4
  %gxs = fmul float %gx, %scale
  %gys = fmul float %gy, %scale
  %l = fadd float %x, %gxs
  %t = fadd float %y, %gys
  %r = fadd float %l, %dot
  %b = fadd float %t, %dot
  call void @lml_canvas_fill_rect(ptr %c, float %l, float %t, float %r, float %b, i32 %rgb, float 1.0)
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 6
  br i1 %more, label %loop, label %done
done:
  ret void
}


; ============================================================================
; Frame & Resource Lifecycle (delegated to lml/gfx)
; ============================================================================

define dso_local ptr @render_get_font(i32 %font_id, i32 %dpi) minsize optsize {
entry:
  %dcp = getelementptr %struct.LmlDib, ptr @g_dib, i64 0, i32 0
  %dc = load ptr, ptr %dcp, align 8
  %id = call i32 @lml_iclamp(i32 %font_id, i32 0, i32 6)
  %f = call ptr @lml_font_cache_get(ptr @g_font_cache, ptr %dc, i32 %dpi, ptr @g_font_specs, i32 7, i32 %id)
  ret ptr %f
}

define dso_local ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %out_canvas) minsize optsize {
entry:
  %ok = call i32 @lml_dib_ensure(ptr @g_dib, i32 %w, i32 %h, i32 1)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %init, label %ret_null
init:
  %dcp = getelementptr %struct.LmlDib, ptr @g_dib, i64 0, i32 0
  %dc = load ptr, ptr %dcp, align 8
  %f0 = call ptr @lml_font_cache_get(ptr @g_font_cache, ptr %dc, i32 %dpi, ptr @g_font_specs, i32 7, i32 0)
  call void @lml_dib_begin_canvas(ptr @g_dib, ptr %out_canvas, i32 %w, i32 %h)
  ret ptr %dc
ret_null:
  ret ptr null
}

define dso_local void @render_end_frame(ptr %dst_hdc, i32 %w, i32 %h) minsize optsize {
entry:
  %r = call i32 @lml_dib_present(ptr @g_dib, ptr %dst_hdc, i32 %w, i32 %h)
  ret void
}

define dso_local void @render_destroy() minsize optsize {
entry:
  call void @lml_dib_destroy(ptr @g_dib)
  call void @lml_font_cache_destroy(ptr @g_font_cache)
  %bl = load ptr, ptr @g_brush_surf_light, align 8
  %hl = icmp ne ptr %bl, null
  br i1 %hl, label %dl, label %chk_d
dl:
  %r1 = call i32 @DeleteObject(ptr %bl)
  store ptr null, ptr @g_brush_surf_light, align 8
  br label %chk_d
chk_d:
  %bd = load ptr, ptr @g_brush_surf_dark, align 8
  %hd = icmp ne ptr %bd, null
  br i1 %hd, label %dd, label %done
dd:
  %r2 = call i32 @DeleteObject(ptr %bd)
  store ptr null, ptr @g_brush_surf_dark, align 8
  br label %done
done:
  ret void
}

; ============================================================================
; Text & Widget Rendering Helpers
; ============================================================================

define dso_local void @render_measure_text(ptr %dc, i32 %font_id, i32 %dpi, ptr %wstr, i32 %max_w, ptr %out_w, ptr %out_h) minsize optsize {
entry:
  %rc = alloca %struct.Rect, align 4
  %len = call i32 @lml_wstr_len(ptr %wstr)
  %empty = icmp sle i32 %len, 0
  br i1 %empty, label %zero, label %meas
zero:
  store i32 0, ptr %out_w, align 4
  store i32 0, ptr %out_h, align 4
  ret void
meas:
  %f = call ptr @render_get_font(i32 %font_id, i32 %dpi)
  %old = call ptr @SelectObject(ptr %dc, ptr %f)
  %p0 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 0
  %p1 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 1
  %p2 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %p3 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  store i32 0, ptr %p0, align 4
  store i32 0, ptr %p1, align 4
  %wrap = icmp sgt i32 %max_w, 0
  %rw = select i1 %wrap, i32 %max_w, i32 0
  store i32 %rw, ptr %p2, align 4
  store i32 0, ptr %p3, align 4
  ; wrap: DT_WORDBREAK(16)|DT_NOPREFIX(2048)|DT_CALCRECT(1024) = 3088
  ; single: DT_SINGLELINE(32)|DT_NOPREFIX(2048)|DT_CALCRECT(1024) = 3104
  %flags = select i1 %wrap, i32 3088, i32 3104
  %h = call i32 @DrawTextW(ptr %dc, ptr %wstr, i32 %len, ptr %rc, i32 %flags)
  %res_w = load i32, ptr %p2, align 4
  %res_h = load i32, ptr %p3, align 4
  store i32 %res_w, ptr %out_w, align 4
  store i32 %res_h, ptr %out_h, align 4
  %rest = call ptr @SelectObject(ptr %dc, ptr %old)
  ret void
}

define dso_local void @render_draw_text(ptr %dc, i32 %font_id, i32 %dpi, ptr %wstr, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb, i32 %flags) minsize optsize {
entry:
  %rc = alloca %struct.Rect, align 4
  %len = call i32 @lml_wstr_len(ptr %wstr)
  %ok1 = icmp sgt i32 %len, 0
  %ok2 = icmp sgt i32 %r, %l
  %ok3 = icmp sgt i32 %b, %t
  %ok12 = and i1 %ok1, %ok2
  %ok = and i1 %ok12, %ok3
  br i1 %ok, label %draw, label %done
draw:
  %f = call ptr @render_get_font(i32 %font_id, i32 %dpi)
  %old = call ptr @SelectObject(ptr %dc, ptr %f)
  %cref = call i32 @lml_color_to_colorref(i32 %rgb)
  %pc = call i32 @SetTextColor(ptr %dc, i32 %cref)
  %p0 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 0
  %p1 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 1
  %p2 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 2
  %p3 = getelementptr %struct.Rect, ptr %rc, i64 0, i32 3
  store i32 %l, ptr %p0, align 4
  store i32 %t, ptr %p1, align 4
  store i32 %r, ptr %p2, align 4
  store i32 %b, ptr %p3, align 4
  %dt = call i32 @DrawTextW(ptr %dc, ptr %wstr, i32 %len, ptr %rc, i32 %flags)
  %rest = call ptr @SelectObject(ptr %dc, ptr %old)
  br label %done
done:
  ret void
}

define dso_local void @render_draw_glyph(ptr %dc, i32 %font_id, i32 %dpi, i16 %cp, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb) minsize optsize {
entry:
  %buf = alloca [2 x i16], align 2
  %is_z = icmp eq i16 %cp, 0
  br i1 %is_z, label %done, label %draw
draw:
  store i16 %cp, ptr %buf, align 2
  %p1 = getelementptr i16, ptr %buf, i64 1
  store i16 0, ptr %p1, align 2
  ; DT_CENTER(1)|DT_VCENTER(4)|DT_SINGLELINE(32)|DT_NOPREFIX(2048) = 2085
  call void @render_draw_text(ptr %dc, i32 %font_id, i32 %dpi, ptr %buf, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb, i32 2085)
  br label %done
done:
  ret void
}

; FocusRing: -2 DIP outset, 2 DIP stroke, 6 DIP radius, Theme.focus
define dso_local void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %scale) minsize optsize {
  %out = fmul float 2.0, %scale
  %sw = fmul float 2.0, %scale
  %rad = fmul float 6.0, %scale
  %fl = fsub float %l, %out
  %ft = fsub float %t, %out
  %fr = fadd float %r, %out
  %fb = fadd float %b, %out
  %rgb = call i32 @theme_rgb(ptr %pal, i32 24)
  call void @lml_canvas_stroke_rrect(ptr %c, float %fl, float %ft, float %fr, float %fb, float %rad, float %sw, i32 %rgb, float 1.0)
  ret void
}

; ActionButton (height 36 DIP, radius 4 DIP, optional leading glyph + semibold 14px label)
define dso_local void @render_draw_action_button(ptr %dc, ptr %c, ptr %pal, float %scale, i32 %dpi, float %l, float %t, float %r, float %b, ptr %label_w, i16 %icon_cp, i32 %primary, i32 %enabled, i32 %hovered, i32 %pressed, i32 %focused) minsize optsize {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %rad = fmul float 4.0, %scale
  %is_en = icmp ne i32 %enabled, 0
  %is_pri = icmp ne i32 %primary, 0
  %is_hov = icmp ne i32 %hovered, 0
  %is_prs = icmp ne i32 %pressed, 0
  %card_rgb = call i32 @theme_rgb(ptr %pal, i32 0)

  br i1 %is_en, label %en_style, label %dis_style

dis_style:
  %dbg = call i32 @theme_rgb(ptr %pal, i32 18)
  %da = call float @theme_a(ptr %pal, i32 18)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %dbg, float %da)
  %eff_bg = call i32 @lml_color_over(i32 %dbg, float %da, i32 %card_rgb)
  %dt = call i32 @theme_rgb(ptr %pal, i32 19)
  %dta = call float @theme_a(ptr %pal, i32 19)
  %fg_dis = call i32 @lml_color_over(i32 %dt, float %dta, i32 %eff_bg)
  br label %draw_content

en_style:
  br i1 %is_pri, label %pri_style, label %basic_style

pri_style:
  %pidx0 = select i1 %is_hov, i32 15, i32 14
  %pidx = select i1 %is_prs, i32 16, i32 %pidx0
  %pbg = call i32 @theme_rgb(ptr %pal, i32 %pidx)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %pbg, float 1.0)
  %fg_pri = call i32 @theme_rgb(ptr %pal, i32 17)
  br label %draw_content

basic_style:
  %bidx0 = select i1 %is_hov, i32 7, i32 6
  %bidx = select i1 %is_prs, i32 8, i32 %bidx0
  %bridx0 = select i1 %is_hov, i32 10, i32 9
  %bridx = select i1 %is_prs, i32 11, i32 %bridx0
  %bbg = call i32 @theme_rgb(ptr %pal, i32 %bidx)
  %bbr = call i32 @theme_rgb(ptr %pal, i32 %bridx)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %bbg, float 1.0)
  %half = fmul float 5.000000e-01, %scale
  %sl = fadd float %l, %half
  %st = fadd float %t, %half
  %sr = fsub float %r, %half
  %sb = fsub float %b, %half
  call void @lml_canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad, float %scale, i32 %bbr, float 1.0)
  %fg_bas = call i32 @theme_rgb(ptr %pal, i32 3)
  br label %draw_content

draw_content:
  %fg = phi i32 [ %fg_dis, %dis_style ], [ %fg_pri, %pri_style ], [ %fg_bas, %basic_style ]
  ; Measure label text with font 1 (Segoe UI 14 semibold)
  call void @render_measure_text(ptr %dc, i32 1, i32 %dpi, ptr %label_w, i32 0, ptr %tw, ptr %th)
  %lw = load i32, ptr %tw, align 4
  %has_ic = icmp ne i16 %icon_cp, 0
  %ic_w0 = fmul float 2.000000e+01, %scale
  %sp_w0 = fmul float 1.000000e+01, %scale
  %ic_w = call i32 @lml_round_i32(float %ic_w0)
  %sp_w = call i32 @lml_round_i32(float %sp_w0)
  %ic_plus = add i32 %ic_w, %sp_w
  %extra = select i1 %has_ic, i32 %ic_plus, i32 0
  %tot_w = add i32 %lw, %extra

  %li = call i32 @lml_round_i32(float %l)
  %ti = call i32 @lml_round_i32(float %t)
  %ri = call i32 @lml_round_i32(float %r)
  %bi = call i32 @lml_round_i32(float %b)
  %bw = sub i32 %ri, %li
  %pad0 = sub i32 %bw, %tot_w
  %pad = sdiv i32 %pad0, 2
  %sx = add i32 %li, %pad

  br i1 %has_ic, label %draw_ic, label %draw_lbl

draw_ic:
  %ir = add i32 %sx, %ic_w
  call void @render_draw_glyph(ptr %dc, i32 4, i32 %dpi, i16 %icon_cp, i32 %sx, i32 %ti, i32 %ir, i32 %bi, i32 %fg)
  %tx_ic = add i32 %ir, %sp_w
  br label %draw_lbl

draw_lbl:
  %tx = phi i32 [ %sx, %draw_content ], [ %tx_ic, %draw_ic ]
  %tr = add i32 %tx, %lw
  %tr2 = add i32 %tr, 2
  ; DT_LEFT(0)|DT_VCENTER(4)|DT_SINGLELINE(32)|DT_NOPREFIX(2048) = 2084
  call void @render_draw_text(ptr %dc, i32 1, i32 %dpi, ptr %label_w, i32 %tx, i32 %ti, i32 %tr2, i32 %bi, i32 %fg, i32 2084)

  %is_foc = icmp ne i32 %focused, 0
  br i1 %is_foc, label %draw_foc, label %done
draw_foc:
  call void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %scale)
  br label %done
done:
  ret void
}

; IconButton (32x32 DIP ghost button with 16px glyph)
define dso_local void @render_draw_icon_button(ptr %dc, ptr %c, ptr %pal, float %scale, i32 %dpi, float %l, float %t, float %r, float %b, i16 %icon_cp, i32 %hovered, i32 %pressed, i32 %focused) minsize optsize {
entry:
  %rad = fmul float 4.0, %scale
  %is_prs = icmp ne i32 %pressed, 0
  %is_hov = icmp ne i32 %hovered, 0
  br i1 %is_prs, label %draw_prs, label %chk_hov
draw_prs:
  %prgb = call i32 @theme_rgb(ptr %pal, i32 13)
  %pa = call float @theme_a(ptr %pal, i32 13)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %prgb, float %pa)
  br label %glyph
chk_hov:
  br i1 %is_hov, label %draw_hov, label %glyph
draw_hov:
  %hrgb = call i32 @theme_rgb(ptr %pal, i32 12)
  %ha = call float @theme_a(ptr %pal, i32 12)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %hrgb, float %ha)
  br label %glyph
glyph:
  %li = call i32 @lml_round_i32(float %l)
  %ti = call i32 @lml_round_i32(float %t)
  %ri = call i32 @lml_round_i32(float %r)
  %bi = call i32 @lml_round_i32(float %b)
  %fg = call i32 @theme_rgb(ptr %pal, i32 3)
  call void @render_draw_glyph(ptr %dc, i32 4, i32 %dpi, i16 %icon_cp, i32 %li, i32 %ti, i32 %ri, i32 %bi, i32 %fg)
  %is_foc = icmp ne i32 %focused, 0
  br i1 %is_foc, label %draw_foc, label %done
draw_foc:
  call void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %scale)
  br label %done
done:
  ret void
}

; Tooltip overlay measure & surface paint (matching ui/components.slint Tip + Ctrl + <key> KeyChips)
define dso_local void @render_measure_tooltip(ptr %dc, float %scale, i32 %dpi, ptr %text_w, ptr %key_w, float %anchor_x, float %anchor_y, i32 %align_right, i32 %above, i32 %win_w, i32 %win_h, ptr %out_rect) minsize optsize {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %pad_f = fmul float 1.000000e+01, %scale
  %pad = call i32 @lml_round_i32(float %pad_f)
  %pad2 = mul i32 %pad, 2
  %max_box_f = fmul float 3.000000e+02, %scale
  %max_box = call i32 @lml_round_i32(float %max_box_f)
  %max_tw = sub i32 %max_box, %pad2

  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 0, ptr %tw, ptr %th)
  %tw0 = load i32, ptr %tw, align 4
  %needs_wrap = icmp sgt i32 %tw0, %max_tw
  br i1 %needs_wrap, label %do_wrap, label %after_meas
do_wrap:
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 %max_tw, ptr %tw, ptr %th)
  br label %after_meas
after_meas:
  %text_w_px = load i32, ptr %tw, align 4
  %text_h_px = load i32, ptr %th, align 4

  %klen = call i32 @lml_wstr_len(ptr %key_w)
  %has_key = icmp sgt i32 %klen, 0
  %chip_h_f = fmul float 2.200000e+01, %scale
  %chip_h = call i32 @lml_round_i32(float %chip_h_f)
  %gap_f = fmul float 8.0, %scale
  %gap = call i32 @lml_round_i32(float %gap_f)
  %key_extra_h = add i32 %gap, %chip_h
  %extra_h = select i1 %has_key, i32 %key_extra_h, i32 0

  %box_w0 = add i32 %text_w_px, %pad2
  %min_kw_f = fmul float 1.100000e+02, %scale
  %min_kw = call i32 @lml_round_i32(float %min_kw_f)
  %box_w_k = select i1 %has_key, i32 %min_kw, i32 0
  %w_gt = icmp sgt i32 %box_w0, %box_w_k
  %box_w = select i1 %w_gt, i32 %box_w0, i32 %box_w_k
  %box_h0 = add i32 %text_h_px, %pad2
  %box_h = add i32 %box_h0, %extra_h

  %ax = call i32 @lml_round_i32(float %anchor_x)
  %ay = call i32 @lml_round_i32(float %anchor_y)
  %is_ar = icmp ne i32 %align_right, 0
  %x_r = sub i32 %ax, %box_w
  %bx0 = select i1 %is_ar, i32 %x_r, i32 %ax
  %is_ab = icmp ne i32 %above, 0
  %y_ab = sub i32 %ay, %box_h
  %by0 = select i1 %is_ab, i32 %y_ab, i32 %ay

  %m_f = fmul float 4.0, %scale
  %m = call i32 @lml_round_i32(float %m_f)
  %max_x0 = sub i32 %win_w, %box_w
  %max_x1 = sub i32 %max_x0, %m
  %mx_ok = icmp sgt i32 %max_x1, %m
  %max_x = select i1 %mx_ok, i32 %max_x1, i32 %m
  %max_y0 = sub i32 %win_h, %box_h
  %max_y1 = sub i32 %max_y0, %m
  %my_ok = icmp sgt i32 %max_y1, %m
  %max_y = select i1 %my_ok, i32 %max_y1, i32 %m
  %bx = call i32 @lml_iclamp(i32 %bx0, i32 %m, i32 %max_x)
  %by = call i32 @lml_iclamp(i32 %by0, i32 %m, i32 %max_y)
  %br_v = add i32 %bx, %box_w
  %bb_v = add i32 %by, %box_h

  %p0 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 0
  %p1 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 1
  %p2 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 2
  %p3 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 3
  store i32 %bx, ptr %p0, align 4
  store i32 %by, ptr %p1, align 4
  store i32 %br_v, ptr %p2, align 4
  store i32 %bb_v, ptr %p3, align 4
  ret void
}

define dso_local void @render_paint_tooltip_surface(ptr %dc, ptr %c, ptr %pal, float %scale, i32 %dpi, ptr %text_w, ptr %key_w, i32 %box_w, i32 %box_h) minsize optsize {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %cw = alloca i32, align 4
  %ch = alloca i32, align 4
  %kw = alloca i32, align 4
  %kh = alloca i32, align 4
  %pw = alloca i32, align 4
  %ph = alloca i32, align 4

  %bg = call i32 @theme_rgb(ptr %pal, i32 27)
  %fg = call i32 @theme_rgb(ptr %pal, i32 28)
  call void @lml_canvas_clear(ptr %c, i32 %bg)

  %pad_f = fmul float 1.000000e+01, %scale
  %pad = call i32 @lml_round_i32(float %pad_f)
  %pad2 = mul i32 %pad, 2
  %max_tw = sub i32 %box_w, %pad2

  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 0, ptr %tw, ptr %th)
  %tw0 = load i32, ptr %tw, align 4
  %needs_wrap = icmp sgt i32 %tw0, %max_tw
  br i1 %needs_wrap, label %do_wrap, label %after_meas
do_wrap:
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 %max_tw, ptr %tw, ptr %th)
  br label %after_meas
after_meas:
  %text_h_px = load i32, ptr %th, align 4
  %tr = sub i32 %box_w, %pad
  %tb = add i32 %pad, %text_h_px
  %tb2 = add i32 %tb, 2
  ; DT_CENTER(1)|DT_WORDBREAK(16)|DT_NOPREFIX(2048) = 2065
  call void @render_draw_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 %pad, i32 %pad, i32 %tr, i32 %tb2, i32 %fg, i32 2065)

  %klen = call i32 @lml_wstr_len(ptr %key_w)
  %has_key = icmp sgt i32 %klen, 0
  br i1 %has_key, label %draw_keys, label %done

draw_keys:
  %chip_h_f = fmul float 2.200000e+01, %scale
  %chip_h = call i32 @lml_round_i32(float %chip_h_f)
  %gap_f = fmul float 8.0, %scale
  %gap = call i32 @lml_round_i32(float %gap_f)
  %rad = fmul float 4.0, %scale

  call void @render_measure_text(ptr %dc, i32 2, i32 %dpi, ptr @w_ctrl, i32 0, ptr %cw, ptr %ch)
  call void @render_measure_text(ptr %dc, i32 2, i32 %dpi, ptr %key_w, i32 0, ptr %kw, ptr %kh)
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr @w_plus, i32 0, ptr %pw, ptr %ph)
  %cpad_f = fmul float 5.0, %scale
  %cpad = call i32 @lml_round_i32(float %cpad_f)
  %cpad2 = mul i32 %cpad, 2
  %c_tw = load i32, ptr %cw, align 4
  %k_tw = load i32, ptr %kw, align 4
  %p_tw = load i32, ptr %pw, align 4
  %c_bw0 = add i32 %c_tw, %cpad2
  %c_lt = icmp slt i32 %c_bw0, %chip_h
  %c_bw = select i1 %c_lt, i32 %chip_h, i32 %c_bw0
  %k_bw0 = add i32 %k_tw, %cpad2
  %k_lt = icmp slt i32 %k_bw0, %chip_h
  %k_bw = select i1 %k_lt, i32 %chip_h, i32 %k_bw0
  %kgap_f = fmul float 4.0, %scale
  %kgap = call i32 @lml_round_i32(float %kgap_f)

  %row_w0 = add i32 %c_bw, %kgap
  %row_w1 = add i32 %row_w0, %p_tw
  %row_w2 = add i32 %row_w1, %kgap
  %row_w = add i32 %row_w2, %k_bw
  %rx0_off = sub i32 %box_w, %row_w
  %rx0 = sdiv i32 %rx0_off, 2
  %ry0 = add i32 %tb, %gap
  %ry1 = add i32 %ry0, %chip_h

  %kbg = call i32 @theme_rgb(ptr %pal, i32 30)
  %kbr = call i32 @theme_rgb(ptr %pal, i32 31)

  ; Chip 1: "Ctrl"
  %c1r = add i32 %rx0, %c_bw
  %c1lf = sitofp i32 %rx0 to float
  %c1tf = sitofp i32 %ry0 to float
  %c1rf = sitofp i32 %c1r to float
  %c1bf = sitofp i32 %ry1 to float
  call void @lml_canvas_fill_rrect(ptr %c, float %c1lf, float %c1tf, float %c1rf, float %c1bf, float %rad, i32 %kbg, float 1.0)
  call void @lml_canvas_stroke_rrect(ptr %c, float %c1lf, float %c1tf, float %c1rf, float %c1bf, float %rad, float %scale, i32 %kbr, float 1.0)
  call void @render_draw_text(ptr %dc, i32 2, i32 %dpi, ptr @w_ctrl, i32 %rx0, i32 %ry0, i32 %c1r, i32 %ry1, i32 %fg, i32 2085)

  ; "+"
  %pl = add i32 %c1r, %kgap
  %pr = add i32 %pl, %p_tw
  call void @render_draw_text(ptr %dc, i32 0, i32 %dpi, ptr @w_plus, i32 %pl, i32 %ry0, i32 %pr, i32 %ry1, i32 %fg, i32 2085)

  ; Chip 2: key_w
  %k2l = add i32 %pr, %kgap
  %k2r = add i32 %k2l, %k_bw
  %k2lf = sitofp i32 %k2l to float
  %k2rf = sitofp i32 %k2r to float
  call void @lml_canvas_fill_rrect(ptr %c, float %k2lf, float %c1tf, float %k2rf, float %c1bf, float %rad, i32 %kbg, float 1.0)
  call void @lml_canvas_stroke_rrect(ptr %c, float %k2lf, float %c1tf, float %k2rf, float %c1bf, float %rad, float %scale, i32 %kbr, float 1.0)
  call void @render_draw_text(ptr %dc, i32 2, i32 %dpi, ptr %key_w, i32 %k2l, i32 %ry0, i32 %k2r, i32 %ry1, i32 %fg, i32 2085)
  br label %done

done:
  ret void
}

; Toast pill overlay measure & surface paint (matching ui/popup.slint notification overlay)
define dso_local i32 @render_measure_toast(ptr %dc, float %scale, i32 %dpi, ptr %text_w, i32 %win_w, i32 %win_h, ptr %out_rect) minsize optsize {
entry:
  %tw = alloca i32, align 4
  %th = alloca i32, align 4
  %len = call i32 @lml_wstr_len(ptr %text_w)
  %empty = icmp sle i32 %len, 0
  br i1 %empty, label %ret0, label %meas
meas:
  %px_f = fmul float 1.200000e+01, %scale
  %py_f = fmul float 8.0, %scale
  %px = call i32 @lml_round_i32(float %px_f)
  %py = call i32 @lml_round_i32(float %py_f)
  %px2 = mul i32 %px, 2
  %py2 = mul i32 %py, 2
  %max_bw = sub i32 %win_w, %px2
  %max_tw = sub i32 %max_bw, %px2
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 0, ptr %tw, ptr %th)
  %tw0 = load i32, ptr %tw, align 4
  %wrap = icmp sgt i32 %tw0, %max_tw
  br i1 %wrap, label %do_wrap, label %layout
do_wrap:
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 %max_tw, ptr %tw, ptr %th)
  br label %layout
layout:
  %tw1 = load i32, ptr %tw, align 4
  %th1 = load i32, ptr %th, align 4
  %bw0 = add i32 %tw1, %px2
  %bw_gt = icmp sgt i32 %bw0, %max_bw
  %bw = select i1 %bw_gt, i32 %max_bw, i32 %bw0
  %bh = add i32 %th1, %py2
  %bx0 = sub i32 %win_w, %bw
  %bx = sdiv i32 %bx0, 2
  %bot_f = fmul float 6.000000e+01, %scale
  %bot = call i32 @lml_round_i32(float %bot_f)
  %by0 = sub i32 %win_h, %bot
  %by = sub i32 %by0, %bh
  %bwr = add i32 %bx, %bw
  %bhb = add i32 %by, %bh
  %p0 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 0
  %p1 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 1
  %p2 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 2
  %p3 = getelementptr %struct.Rect, ptr %out_rect, i64 0, i32 3
  store i32 %bx, ptr %p0, align 4
  store i32 %by, ptr %p1, align 4
  store i32 %bwr, ptr %p2, align 4
  store i32 %bhb, ptr %p3, align 4
  ret i32 1
ret0:
  ret i32 0
}

define dso_local void @render_paint_toast_surface(ptr %dc, ptr %c, ptr %pal, float %scale, i32 %dpi, ptr %text_w, i32 %bw, i32 %bh) minsize optsize {
entry:
  %bg = call i32 @theme_rgb(ptr %pal, i32 32)
  %fg = call i32 @theme_rgb(ptr %pal, i32 33)
  call void @lml_canvas_clear(ptr %c, i32 %bg)
  %px_f = fmul float 1.200000e+01, %scale
  %py_f = fmul float 8.0, %scale
  %px = call i32 @lml_round_i32(float %px_f)
  %py = call i32 @lml_round_i32(float %py_f)
  %tr = sub i32 %bw, %px
  %tb = sub i32 %bh, %py
  %tb2 = add i32 %tb, 2
  call void @render_draw_text(ptr %dc, i32 0, i32 %dpi, ptr %text_w, i32 %px, i32 %py, i32 %tr, i32 %tb2, i32 %fg, i32 2065)
  ret void
}

; ToggleSwitch (40x20 pill track + circle knob + 10px gap + label, matching ui/components.slint)
define dso_local void @render_draw_toggle_switch(ptr %dc, ptr %c, ptr %pal, float %scale, i32 %dpi, float %l, float %t, float %r, float %b, ptr %label_w, i32 %checked, i32 %hovered, i32 %pressed, i32 %focused) minsize optsize {
entry:
  %tw = fmul float 4.000000e+01, %scale
  %th = fmul float 2.000000e+01, %scale
  %rad = fmul float 1.000000e+01, %scale
  %h = fsub float %b, %t
  %dy0 = fsub float %h, %th
  %dy = fmul float %dy0, 5.000000e-01
  %tt = fadd float %t, %dy
  %tr = fadd float %l, %tw
  %tb = fadd float %tt, %th

  %is_chk = icmp ne i32 %checked, 0
  %is_hov = icmp ne i32 %hovered, 0
  %is_prs = icmp ne i32 %pressed, 0
  br i1 %is_chk, label %chk_on, label %chk_off

chk_on:
  %bg_on = call i32 @theme_rgb(ptr %pal, i32 14) ; primary
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %tt, float %tr, float %tb, float %rad, i32 %bg_on, float 1.0)
  %kfg_on = call i32 @theme_rgb(ptr %pal, i32 17) ; primary-text
  br label %knob

chk_off:
  %bg_idx = select i1 %is_hov, i32 7, i32 6
  %br_idx = select i1 %is_hov, i32 10, i32 9
  %bg_off = call i32 @theme_rgb(ptr %pal, i32 %bg_idx)
  %br_off = call i32 @theme_rgb(ptr %pal, i32 %br_idx)
  call void @lml_canvas_fill_rrect(ptr %c, float %l, float %tt, float %tr, float %tb, float %rad, i32 %bg_off, float 1.0)
  %half = fmul float 5.000000e-01, %scale
  %sl = fadd float %l, %half
  %st = fadd float %tt, %half
  %sr = fsub float %tr, %half
  %sb = fsub float %tb, %half
  call void @lml_canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad, float %scale, i32 %br_off, float 1.0)
  %kfg_off = call i32 @theme_rgb(ptr %pal, i32 4) ; text-muted
  br label %knob

knob:
  %kfg = phi i32 [ %kfg_on, %chk_on ], [ %kfg_off, %chk_off ]
  %kdip = select i1 %is_prs, float 7.0, float 6.0 ; radius 6 DIP (12px dia), 7 DIP when pressed
  %kr = fmul float %kdip, %scale
  %koff = fmul float 4.0, %scale
  %cx_off = fadd float %l, %koff
  %cx_l = fadd float %cx_off, %kr
  %cx_r0 = fsub float %tr, %koff
  %cx_r = fsub float %cx_r0, %kr
  %kcx = select i1 %is_chk, float %cx_r, float %cx_l
  %kcy = fadd float %tt, %rad
  call void @lml_canvas_fill_circle(ptr %c, float %kcx, float %kcy, float %kr, i32 %kfg, float 1.0)

  ; Label
  %gap = fmul float 1.000000e+01, %scale
  %lx = fadd float %tr, %gap
  %li = call i32 @lml_round_i32(float %lx)
  %ti = call i32 @lml_round_i32(float %t)
  %ri = call i32 @lml_round_i32(float %r)
  %bi = call i32 @lml_round_i32(float %b)
  %lfg = call i32 @theme_rgb(ptr %pal, i32 3)
  call void @render_draw_text(ptr %dc, i32 0, i32 %dpi, ptr %label_w, i32 %li, i32 %ti, i32 %ri, i32 %bi, i32 %lfg, i32 2084)

  %is_foc = icmp ne i32 %focused, 0
  br i1 %is_foc, label %draw_foc, label %done
draw_foc:
  call void @render_draw_focus_ring(ptr %c, ptr %pal, float %l, float %t, float %r, float %b, float %scale)
  br label %done
done:
  ret void
}
