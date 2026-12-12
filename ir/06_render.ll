; 06_render.ll -- Pure Win32 GDI + analytical SDF 32-bit DIB renderer.
; Shared by Popup (07_popup.ll), Settings (08_settings.ll), and unit tests.
; Zero Direct2D/D3D/DXGI/CRT; lazy DIB & font lifecycle drops idle memory to 0.

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

%struct.Rect = type { i32, i32, i32, i32 }
%struct.Col = type { i32, float }
; 34-entry theme palette matching ui/theme.slint
%struct.Theme = type { [34 x %struct.Col] }
; Software pixel canvas: pixels, width, height, stride, clip_l, clip_t, clip_r, clip_b
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }
; Per-DPI font cache slot: dpi + 7 HFONT slots
%struct.FontSet = type { i32, [7 x ptr] }

; LLVM intrinsics & runtime helpers
declare float @llvm.sqrt.f32(float)
declare float @llvm.fabs.f32(float)
declare float @dp_fmin(float, float)
declare float @dp_fmax(float, float)
declare float @dp_fclamp(float, float, float)
declare i32 @dp_iclamp(i32, i32, i32)
declare i32 @dp_floor_i32(float)
declare i32 @dp_ceil_i32(float)
declare i32 @dp_round_i32(float)
declare ptr @memset(ptr, i32, i64)
declare i32 @wstr_len(ptr)
declare i32 @wstr_copy(ptr, i32, ptr)

; Win32 GDI imports
declare dllimport ptr @CreateCompatibleDC(ptr)
declare dllimport i32 @DeleteDC(ptr)
declare dllimport ptr @CreateDIBSection(ptr, ptr, i32, ptr, ptr, i32)
declare dllimport ptr @SelectObject(ptr, ptr)
declare dllimport i32 @DeleteObject(ptr)
declare dllimport ptr @CreateSolidBrush(i32)
declare dllimport i32 @BitBlt(ptr, i32, i32, i32, i32, ptr, i32, i32, i32)
declare dllimport ptr @CreateFontW(i32, i32, i32, i32, i32, i32, i32, i32, i32, i32, i32, i32, i32, ptr)
declare dllimport i32 @EnumFontFamiliesExW(ptr, ptr, ptr, i64, i32)
declare dllimport i32 @GdiFlush()
declare dllimport i32 @SetBkMode(ptr, i32)
declare dllimport i32 @SetTextColor(ptr, i32)
declare dllimport i32 @SaveDC(ptr)
declare dllimport i32 @RestoreDC(ptr, i32)
declare dllimport i32 @IntersectClipRect(ptr, i32, i32, i32, i32)
declare dllimport i32 @DrawTextW(ptr, ptr, i32, ptr, i32)

; ============================================================================
; Globals & Constants
; ============================================================================

; Shared lazy DIB surface (grows on demand, freed in @render_destroy)
@g_dib_dc = internal global ptr null, align 8
@g_dib_bmp = internal global ptr null, align 8
@g_dib_old = internal global ptr null, align 8
@g_dib_bits = internal global ptr null, align 8
@g_dib_w = internal global i32 0, align 4
@g_dib_h = internal global i32 0, align 4

; Lazy multi-DPI font cache (up to 4 simultaneous DPIs, 7 slots each):
; 0: Segoe UI 14 regular
; 1: Segoe UI 14 semibold
; 2: Segoe UI 12 regular
; 3: Segoe UI 20 semibold
; 4: Icon font 16
; 5: Icon font 14
; 6: Icon font 12
@g_font_sets = internal global [4 x %struct.FontSet] zeroinitializer, align 8
@g_font_set_count = internal global i32 0, align 4

; Cached solid brushes for child EDIT controls (light/dark surface)
@g_brush_surf_light = internal global ptr null, align 8
@g_brush_surf_dark = internal global ptr null, align 8

; One-time Segoe Fluent Icons availability check
@g_icon_checked = internal global i32 0, align 4
@g_icon_fluent = internal global i32 0, align 4

@w_segoe_ui = private unnamed_addr constant [9 x i16] [i16 83, i16 101, i16 103, i16 111, i16 101, i16 32, i16 85, i16 73, i16 0], align 2
@w_fluent_icons = private unnamed_addr constant [19 x i16] [i16 83, i16 101, i16 103, i16 111, i16 101, i16 32, i16 70, i16 108, i16 117, i16 101, i16 110, i16 116, i16 32, i16 73, i16 99, i16 111, i16 110, i16 115, i16 0], align 2
@w_mdl2_icons = private unnamed_addr constant [18 x i16] [i16 83, i16 101, i16 103, i16 111, i16 101, i16 32, i16 77, i16 68, i16 76, i16 50, i16 32, i16 65, i16 115, i16 115, i16 101, i16 116, i16 115, i16 0], align 2
@w_ctrl = private unnamed_addr constant [5 x i16] [i16 67, i16 116, i16 114, i16 108, i16 0], align 2 ; "Ctrl"
@w_plus = private unnamed_addr constant [2 x i16] [i16 43, i16 0], align 2 ; "+"

; 8-point unit circle directions for smooth spinner (cos/sin at 45 deg steps)
@g_spin_dx = private unnamed_addr constant [8 x float] [float 1.0, float 0x3FE6A09E60000000, float 0.0, float 0xBFE6A09E60000000, float -1.0, float 0xBFE6A09E60000000, float 0.0, float 0x3FE6A09E60000000], align 4
@g_spin_dy = private unnamed_addr constant [8 x float] [float 0.0, float 0x3FE6A09E60000000, float 1.0, float 0x3FE6A09E60000000, float 0.0, float 0xBFE6A09E60000000, float -1.0, float 0xBFE6A09E60000000], align 4
@g_spin_alpha = private unnamed_addr constant [8 x float] [float 1.0, float 0x3FEB333340000000, float 0x3FE6666660000000, float 0x3FE19999A0000000, float 0x3FD99999A0000000, float 0x3FD3333340000000, float 0x3FC99999A0000000, float 0x3FC0000000000000], align 4

; 6 resize grip dots (in DIP offsets inside 12x12 box)
@g_grip_x = private unnamed_addr constant [6 x float] [float 9.0, float 5.0, float 9.0, float 1.0, float 5.0, float 9.0], align 4
@g_grip_y = private unnamed_addr constant [6 x float] [float 1.0, float 5.0, float 5.0, float 9.0, float 9.0, float 9.0], align 4

; ============================================================================
; Color math & SDF primitives
; ============================================================================

define dso_local i32 @render_color_to_colorref(i32 %rgb) minsize optsize {
  %r0 = lshr i32 %rgb, 16
  %r8 = and i32 %r0, 255
  %g0 = lshr i32 %rgb, 8
  %g8 = and i32 %g0, 255
  %b8 = and i32 %rgb, 255
  %bs = shl i32 %b8, 16
  %gs = shl i32 %g8, 8
  %bg = or i32 %bs, %gs
  %res = or i32 %bg, %r8
  ret i32 %res
}

define dso_local i32 @render_color_over(i32 %fg_rgb, float %fg_a, i32 %bg_rgb) minsize optsize {
  %a = call float @dp_fclamp(float %fg_a, float 0.0, float 1.0)
  %inv = fsub float 1.0, %a
  %fr0 = lshr i32 %fg_rgb, 16
  %fr = and i32 %fr0, 255
  %fg0 = lshr i32 %fg_rgb, 8
  %fg = and i32 %fg0, 255
  %fb = and i32 %fg_rgb, 255
  %br0 = lshr i32 %bg_rgb, 16
  %br = and i32 %br0, 255
  %bg0 = lshr i32 %bg_rgb, 8
  %bg = and i32 %bg0, 255
  %bb = and i32 %bg_rgb, 255

  %frf = sitofp i32 %fr to float
  %fgf = sitofp i32 %fg to float
  %fbf = sitofp i32 %fb to float
  %brf = sitofp i32 %br to float
  %bgf = sitofp i32 %bg to float
  %bbf = sitofp i32 %bb to float

  %r1 = fmul float %frf, %a
  %r2 = fmul float %brf, %inv
  %r3 = fadd float %r1, %r2
  %r4 = fadd float %r3, 5.000000e-01
  %ri0 = fptosi float %r4 to i32
  %ri = call i32 @dp_iclamp(i32 %ri0, i32 0, i32 255)

  %g1 = fmul float %fgf, %a
  %g2 = fmul float %bgf, %inv
  %g3 = fadd float %g1, %g2
  %g4 = fadd float %g3, 5.000000e-01
  %gi0 = fptosi float %g4 to i32
  %gi = call i32 @dp_iclamp(i32 %gi0, i32 0, i32 255)

  %b1 = fmul float %fbf, %a
  %b2 = fmul float %bbf, %inv
  %b3 = fadd float %b1, %b2
  %b4 = fadd float %b3, 5.000000e-01
  %bi0 = fptosi float %b4 to i32
  %bi = call i32 @dp_iclamp(i32 %bi0, i32 0, i32 255)

  %rs = shl i32 %ri, 16
  %gs = shl i32 %gi, 8
  %rg = or i32 %rs, %gs
  %res = or i32 %rg, %bi
  ret i32 %res
}

define dso_local i32 @render_blend_pixel(i32 %dst, i32 %rgb, float %col_a, float %cov) minsize optsize {
entry:
  %a0 = fmul float %col_a, %cov
  %a = call float @dp_fclamp(float %a0, float 0.0, float 1.0)
  %z = fcmp ole float %a, 0.0
  br i1 %z, label %ret_dst, label %chk_full
ret_dst:
  ret i32 %dst
chk_full:
  %full = fcmp oge float %a, 0x3FEFF7CEE0000000 ; 0.999
  br i1 %full, label %ret_opaque, label %blend
ret_opaque:
  %op = or i32 %rgb, -16777216
  ret i32 %op
blend:
  %out_rgb = call i32 @render_color_over(i32 %rgb, float %a, i32 %dst)
  %out = or i32 %out_rgb, -16777216
  ret i32 %out
}

define dso_local float @render_rounded_box_sdf(float %dx, float %dy, float %radius) minsize optsize {
entry:
  %px = fcmp ogt float %dx, 0.0
  %py = fcmp ogt float %dy, 0.0
  %corner = and i1 %px, %py
  br i1 %corner, label %do_corner, label %do_edge
do_corner:
  %dx2 = fmul float %dx, %dx
  %dy2 = fmul float %dy, %dy
  %sum = fadd float %dx2, %dy2
  %len = call float @llvm.sqrt.f32(float %sum)
  %r1 = fsub float %len, %radius
  ret float %r1
do_edge:
  %m = call float @dp_fmax(float %dx, float %dy)
  %r2 = fsub float %m, %radius
  ret float %r2
}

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
  %cd = call i32 @render_color_to_colorref(i32 2697513) ; #292929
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
  %cl = call i32 @render_color_to_colorref(i32 16777215) ; #ffffff
  %nl = call ptr @CreateSolidBrush(i32 %cl)
  store ptr %nl, ptr @g_brush_surf_light, align 8
  ret ptr %nl
ret_l:
  ret ptr %bl
}

; ============================================================================
; Software SDF Canvas
; ============================================================================

define dso_local void @canvas_init(ptr %c, ptr %pixels, i32 %w, i32 %h, i32 %stride) minsize optsize {
  %p0 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %p1 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 1
  %p2 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 2
  %p3 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %p4 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %p5 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %p6 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %p7 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  store ptr %pixels, ptr %p0, align 8
  store i32 %w, ptr %p1, align 4
  store i32 %h, ptr %p2, align 4
  store i32 %stride, ptr %p3, align 4
  store i32 0, ptr %p4, align 4
  store i32 0, ptr %p5, align 4
  store i32 %w, ptr %p6, align 4
  store i32 %h, ptr %p7, align 4
  ret void
}

define dso_local void @canvas_set_clip(ptr %c, i32 %l, i32 %t, i32 %r, i32 %b) minsize optsize {
  %wp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 1
  %hp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 2
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %cl = call i32 @dp_iclamp(i32 %l, i32 0, i32 %w)
  %ct = call i32 @dp_iclamp(i32 %t, i32 0, i32 %h)
  %cr = call i32 @dp_iclamp(i32 %r, i32 0, i32 %w)
  %cb = call i32 @dp_iclamp(i32 %b, i32 0, i32 %h)
  %p4 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %p5 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %p6 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %p7 = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  store i32 %cl, ptr %p4, align 4
  store i32 %ct, ptr %p5, align 4
  store i32 %cr, ptr %p6, align 4
  store i32 %cb, ptr %p7, align 4
  ret void
}

define dso_local void @canvas_reset_clip(ptr %c) minsize optsize {
  %wp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 1
  %hp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 2
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  call void @canvas_set_clip(ptr %c, i32 0, i32 0, i32 %w, i32 %h)
  ret void
}

define dso_local void @canvas_clear(ptr %c, i32 %rgb) minsize optsize {
entry:
  %pp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %wp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 1
  %hp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 2
  %sp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %pix = load ptr, ptr %pp, align 8
  %w = load i32, ptr %wp, align 4
  %h = load i32, ptr %hp, align 4
  %stride = load i32, ptr %sp, align 4
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %done, label %prep
prep:
  %packed = or i32 %rgb, -16777216
  %st64 = zext i32 %stride to i64
  br label %yloop
yloop:
  %y = phi i32 [ 0, %prep ], [ %y1, %ynext ]
  %y64 = zext i32 %y to i64
  %row_off = mul i64 %y64, %st64
  br label %xloop
xloop:
  %x = phi i32 [ 0, %yloop ], [ %x1, %xloop ]
  %x64 = zext i32 %x to i64
  %idx = add i64 %row_off, %x64
  %el = getelementptr i32, ptr %pix, i64 %idx
  store i32 %packed, ptr %el, align 4
  %x1 = add i32 %x, 1
  %xm = icmp slt i32 %x1, %w
  br i1 %xm, label %xloop, label %ynext
ynext:
  %y1 = add i32 %y, 1
  %ym = icmp slt i32 %y1, %h
  br i1 %ym, label %yloop, label %done
done:
  ret void
}

define dso_local void @canvas_fill_rect(ptr %c, float %rl, float %rt, float %rr, float %rb, i32 %rgb, float %col_a) minsize optsize {
entry:
  %rw = fsub float %rr, %rl
  %rh = fsub float %rb, %rt
  %bad1 = fcmp ole float %rw, 0.0
  %bad2 = fcmp ole float %rh, 0.0
  %bad3 = fcmp ole float %col_a, 0.0
  %b12 = or i1 %bad1, %bad2
  %bad = or i1 %b12, %bad3
  br i1 %bad, label %done, label %bounds
bounds:
  %clp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %ctp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %crp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %cbp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  %cl = load i32, ptr %clp, align 4
  %ct = load i32, ptr %ctp, align 4
  %cr = load i32, ptr %crp, align 4
  %cb = load i32, ptr %cbp, align 4
  %fx0 = call i32 @dp_floor_i32(float %rl)
  %fy0 = call i32 @dp_floor_i32(float %rt)
  %fx1 = call i32 @dp_ceil_i32(float %rr)
  %fy1 = call i32 @dp_ceil_i32(float %rb)
  %x0 = call i32 @dp_iclamp(i32 %fx0, i32 %cl, i32 %cr)
  %y0 = call i32 @dp_iclamp(i32 %fy0, i32 %ct, i32 %cb)
  %x1 = call i32 @dp_iclamp(i32 %fx1, i32 %cl, i32 %cr)
  %y1 = call i32 @dp_iclamp(i32 %fy1, i32 %ct, i32 %cb)
  %okx = icmp slt i32 %x0, %x1
  %oky = icmp slt i32 %y0, %y1
  %ok = and i1 %okx, %oky
  br i1 %ok, label %prep, label %done
prep:
  %pp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %sp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %pix = load ptr, ptr %pp, align 8
  %stride = load i32, ptr %sp, align 4
  %st64 = zext i32 %stride to i64
  br label %yloop
yloop:
  %y = phi i32 [ %y0, %prep ], [ %y_next, %ynext ]
  %yf = sitofp i32 %y to float
  %yf1 = fadd float %yf, 1.0
  %ymin = call float @dp_fmin(float %yf1, float %rb)
  %ymax = call float @dp_fmax(float %yf, float %rt)
  %cy0 = fsub float %ymin, %ymax
  %cy = call float @dp_fclamp(float %cy0, float 0.0, float 1.0)
  %y64 = zext i32 %y to i64
  %row_off = mul i64 %y64, %st64
  br label %xloop
xloop:
  %x = phi i32 [ %x0, %yloop ], [ %x_next, %xloop ]
  %xf = sitofp i32 %x to float
  %xf1 = fadd float %xf, 1.0
  %xmin = call float @dp_fmin(float %xf1, float %rr)
  %xmax = call float @dp_fmax(float %xf, float %rl)
  %cx0 = fsub float %xmin, %xmax
  %cx = call float @dp_fclamp(float %cx0, float 0.0, float 1.0)
  %cov = fmul float %cx, %cy
  %x64 = zext i32 %x to i64
  %idx = add i64 %row_off, %x64
  %el = getelementptr i32, ptr %pix, i64 %idx
  %dst = load i32, ptr %el, align 4
  %bl = call i32 @render_blend_pixel(i32 %dst, i32 %rgb, float %col_a, float %cov)
  store i32 %bl, ptr %el, align 4
  %x_next = add i32 %x, 1
  %xmore = icmp slt i32 %x_next, %x1
  br i1 %xmore, label %xloop, label %ynext
ynext:
  %y_next = add i32 %y, 1
  %ymore = icmp slt i32 %y_next, %y1
  br i1 %ymore, label %yloop, label %done
done:
  ret void
}

define dso_local void @canvas_fill_rrect(ptr %c, float %rl, float %rt, float %rr, float %rb, float %radius, i32 %rgb, float %col_a) minsize optsize {
entry:
  %rw = fsub float %rr, %rl
  %rh = fsub float %rb, %rt
  %bad1 = fcmp ole float %rw, 0.0
  %bad2 = fcmp ole float %rh, 0.0
  %bad3 = fcmp ole float %col_a, 0.0
  %b12 = or i1 %bad1, %bad2
  %bad = or i1 %b12, %bad3
  br i1 %bad, label %done, label %bounds
bounds:
  %hx = fmul float %rw, 5.000000e-01
  %hy = fmul float %rh, 5.000000e-01
  %cx = fadd float %rl, %hx
  %cy = fadd float %rt, %hy
  %hmin = call float @dp_fmin(float %hx, float %hy)
  %r = call float @dp_fclamp(float %radius, float 0.0, float %hmin)
  %hxr = fsub float %hx, %r
  %hyr = fsub float %hy, %r

  %clp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %ctp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %crp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %cbp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  %cl = load i32, ptr %clp, align 4
  %ct = load i32, ptr %ctp, align 4
  %cr = load i32, ptr %crp, align 4
  %cb = load i32, ptr %cbp, align 4

  %rlm = fsub float %rl, 1.0
  %rtm = fsub float %rt, 1.0
  %rrp = fadd float %rr, 1.0
  %rbp = fadd float %rb, 1.0
  %fx0 = call i32 @dp_floor_i32(float %rlm)
  %fy0 = call i32 @dp_floor_i32(float %rtm)
  %fx1 = call i32 @dp_ceil_i32(float %rrp)
  %fy1 = call i32 @dp_ceil_i32(float %rbp)
  %x0 = call i32 @dp_iclamp(i32 %fx0, i32 %cl, i32 %cr)
  %y0 = call i32 @dp_iclamp(i32 %fy0, i32 %ct, i32 %cb)
  %x1 = call i32 @dp_iclamp(i32 %fx1, i32 %cl, i32 %cr)
  %y1 = call i32 @dp_iclamp(i32 %fy1, i32 %ct, i32 %cb)
  %okx = icmp slt i32 %x0, %x1
  %oky = icmp slt i32 %y0, %y1
  %ok = and i1 %okx, %oky
  br i1 %ok, label %prep, label %done
prep:
  %pp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %sp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %pix = load ptr, ptr %pp, align 8
  %stride = load i32, ptr %sp, align 4
  %st64 = zext i32 %stride to i64
  br label %yloop
yloop:
  %y = phi i32 [ %y0, %prep ], [ %y_next, %ynext ]
  %yf = sitofp i32 %y to float
  %py = fadd float %yf, 5.000000e-01
  %py_cy = fsub float %py, %cy
  %ady = call float @llvm.fabs.f32(float %py_cy)
  %dy = fsub float %ady, %hyr
  %y64 = zext i32 %y to i64
  %row_off = mul i64 %y64, %st64
  br label %xloop
xloop:
  %x = phi i32 [ %x0, %yloop ], [ %x_next, %xnext ]
  %xf = sitofp i32 %x to float
  %px = fadd float %xf, 5.000000e-01
  %px_cx = fsub float %px, %cx
  %adx = call float @llvm.fabs.f32(float %px_cx)
  %dx = fsub float %adx, %hxr
  %sd = call float @render_rounded_box_sdf(float %dx, float %dy, float %r)
  %cov0 = fsub float 5.000000e-01, %sd
  %cov = call float @dp_fclamp(float %cov0, float 0.0, float 1.0)
  %vis = fcmp ogt float %cov, 0.0
  br i1 %vis, label %put_px, label %xnext
put_px:
  %x64 = zext i32 %x to i64
  %idx = add i64 %row_off, %x64
  %el = getelementptr i32, ptr %pix, i64 %idx
  %dst = load i32, ptr %el, align 4
  %bl = call i32 @render_blend_pixel(i32 %dst, i32 %rgb, float %col_a, float %cov)
  store i32 %bl, ptr %el, align 4
  br label %xnext
xnext:
  %x_next = add i32 %x, 1
  %xmore = icmp slt i32 %x_next, %x1
  br i1 %xmore, label %xloop, label %ynext
ynext:
  %y_next = add i32 %y, 1
  %ymore = icmp slt i32 %y_next, %y1
  br i1 %ymore, label %yloop, label %done
done:
  ret void
}

define dso_local void @canvas_stroke_rrect(ptr %c, float %rl, float %rt, float %rr, float %rb, float %radius, float %stroke_w, i32 %rgb, float %col_a) minsize optsize {
entry:
  %rw = fsub float %rr, %rl
  %rh = fsub float %rb, %rt
  %bad1 = fcmp ole float %rw, 0.0
  %bad2 = fcmp ole float %rh, 0.0
  %bad3 = fcmp ole float %stroke_w, 0.0
  %bad4 = fcmp ole float %col_a, 0.0
  %b12 = or i1 %bad1, %bad2
  %b34 = or i1 %bad3, %bad4
  %bad = or i1 %b12, %b34
  br i1 %bad, label %done, label %bounds
bounds:
  %hx = fmul float %rw, 5.000000e-01
  %hy = fmul float %rh, 5.000000e-01
  %cx = fadd float %rl, %hx
  %cy = fadd float %rt, %hy
  %hmin = call float @dp_fmin(float %hx, float %hy)
  %r = call float @dp_fclamp(float %radius, float 0.0, float %hmin)
  %hxr = fsub float %hx, %r
  %hyr = fsub float %hy, %r
  %hs = fmul float %stroke_w, 5.000000e-01
  %margin = fadd float %hs, 1.0

  %clp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %ctp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %crp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %cbp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  %cl = load i32, ptr %clp, align 4
  %ct = load i32, ptr %ctp, align 4
  %cr = load i32, ptr %crp, align 4
  %cb = load i32, ptr %cbp, align 4

  %rlm = fsub float %rl, %margin
  %rtm = fsub float %rt, %margin
  %rrp = fadd float %rr, %margin
  %rbp = fadd float %rb, %margin
  %fx0 = call i32 @dp_floor_i32(float %rlm)
  %fy0 = call i32 @dp_floor_i32(float %rtm)
  %fx1 = call i32 @dp_ceil_i32(float %rrp)
  %fy1 = call i32 @dp_ceil_i32(float %rbp)
  %x0 = call i32 @dp_iclamp(i32 %fx0, i32 %cl, i32 %cr)
  %y0 = call i32 @dp_iclamp(i32 %fy0, i32 %ct, i32 %cb)
  %x1 = call i32 @dp_iclamp(i32 %fx1, i32 %cl, i32 %cr)
  %y1 = call i32 @dp_iclamp(i32 %fy1, i32 %ct, i32 %cb)
  %okx = icmp slt i32 %x0, %x1
  %oky = icmp slt i32 %y0, %y1
  %ok = and i1 %okx, %oky
  br i1 %ok, label %prep, label %done
prep:
  %pp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %sp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %pix = load ptr, ptr %pp, align 8
  %stride = load i32, ptr %sp, align 4
  %st64 = zext i32 %stride to i64

  %s_in0 = fadd float %rl, %margin
  %s_in1 = fsub float %rr, %margin
  %c_in0 = fadd float %rl, %r
  %c_in1 = fsub float %rr, %r
  %ssx0 = call i32 @dp_ceil_i32(float %s_in0)
  %ssx1 = call i32 @dp_floor_i32(float %s_in1)
  %csx0 = call i32 @dp_ceil_i32(float %c_in0)
  %csx1 = call i32 @dp_floor_i32(float %c_in1)
  %rt_r = fadd float %rt, %r
  %rb_r = fsub float %rb, %r
  %rt_m = fadd float %rt, %margin
  %rb_m = fsub float %rb, %margin
  br label %yloop
yloop:
  %y = phi i32 [ %y0, %prep ], [ %y_next, %ynext ]
  %yf = sitofp i32 %y to float
  %py = fadd float %yf, 5.000000e-01
  %py_cy = fsub float %py, %cy
  %ady = call float @llvm.fabs.f32(float %py_cy)
  %dy = fsub float %ady, %hyr
  %y64 = zext i32 %y to i64
  %row_off = mul i64 %y64, %st64

  %st1 = fcmp oge float %py, %rt_r
  %st2 = fcmp ole float %py, %rb_r
  %is_straight = and i1 %st1, %st2
  br i1 %is_straight, label %use_straight, label %chk_corner
use_straight:
  br label %have_skip
chk_corner:
  %cn1 = fcmp oge float %py, %rt_m
  %cn2 = fcmp ole float %py, %rb_m
  %is_corner = and i1 %cn1, %cn2
  %sx0_c = select i1 %is_corner, i32 %csx0, i32 %x1
  %sx1_c = select i1 %is_corner, i32 %csx1, i32 %x1
  br label %have_skip
have_skip:
  %skip_x0 = phi i32 [ %ssx0, %use_straight ], [ %sx0_c, %chk_corner ]
  %skip_x1 = phi i32 [ %ssx1, %use_straight ], [ %sx1_c, %chk_corner ]
  %left_end = call i32 @dp_iclamp(i32 %skip_x0, i32 %x0, i32 %x1)
  %right_start = call i32 @dp_iclamp(i32 %skip_x1, i32 %left_end, i32 %x1)
  %has_left = icmp slt i32 %x0, %left_end
  br i1 %has_left, label %left_loop, label %chk_right
left_loop:
  %lx = phi i32 [ %x0, %have_skip ], [ %lx1, %lnext ]
  %lxf = sitofp i32 %lx to float
  %lpx = fadd float %lxf, 5.000000e-01
  %lpx_cx = fsub float %lpx, %cx
  %ladx = call float @llvm.fabs.f32(float %lpx_cx)
  %ldx = fsub float %ladx, %hxr
  %lsd0 = call float @render_rounded_box_sdf(float %ldx, float %dy, float %r)
  %lsd = call float @llvm.fabs.f32(float %lsd0)
  %ldist = fsub float %lsd, %hs
  %lcov0 = fsub float 5.000000e-01, %ldist
  %lcov = call float @dp_fclamp(float %lcov0, float 0.0, float 1.0)
  %lvis = fcmp ogt float %lcov, 0.0
  br i1 %lvis, label %lput, label %lnext
lput:
  %lx64 = zext i32 %lx to i64
  %lidx = add i64 %row_off, %lx64
  %lel = getelementptr i32, ptr %pix, i64 %lidx
  %ldst = load i32, ptr %lel, align 4
  %lbl = call i32 @render_blend_pixel(i32 %ldst, i32 %rgb, float %col_a, float %lcov)
  store i32 %lbl, ptr %lel, align 4
  br label %lnext
lnext:
  %lx1 = add i32 %lx, 1
  %lmore = icmp slt i32 %lx1, %left_end
  br i1 %lmore, label %left_loop, label %chk_right
chk_right:
  %has_right = icmp slt i32 %right_start, %x1
  br i1 %has_right, label %right_loop, label %ynext
right_loop:
  %rx = phi i32 [ %right_start, %chk_right ], [ %rx1, %rnext ]
  %rxf = sitofp i32 %rx to float
  %rpx = fadd float %rxf, 5.000000e-01
  %rpx_cx = fsub float %rpx, %cx
  %radx = call float @llvm.fabs.f32(float %rpx_cx)
  %rdx = fsub float %radx, %hxr
  %rsd0 = call float @render_rounded_box_sdf(float %rdx, float %dy, float %r)
  %rsd = call float @llvm.fabs.f32(float %rsd0)
  %rdist = fsub float %rsd, %hs
  %rcov0 = fsub float 5.000000e-01, %rdist
  %rcov = call float @dp_fclamp(float %rcov0, float 0.0, float 1.0)
  %rvis = fcmp ogt float %rcov, 0.0
  br i1 %rvis, label %rput, label %rnext
rput:
  %rx64 = zext i32 %rx to i64
  %ridx = add i64 %row_off, %rx64
  %rel = getelementptr i32, ptr %pix, i64 %ridx
  %rdst = load i32, ptr %rel, align 4
  %rbl = call i32 @render_blend_pixel(i32 %rdst, i32 %rgb, float %col_a, float %rcov)
  store i32 %rbl, ptr %rel, align 4
  br label %rnext
rnext:
  %rx1 = add i32 %rx, 1
  %rmore = icmp slt i32 %rx1, %x1
  br i1 %rmore, label %right_loop, label %ynext
ynext:
  %y_next = add i32 %y, 1
  %ymore = icmp slt i32 %y_next, %y1
  br i1 %ymore, label %yloop, label %done
done:
  ret void
}

define dso_local void @canvas_fill_circle(ptr %c, float %cx, float %cy, float %radius, i32 %rgb, float %col_a) minsize optsize {
entry:
  %bad1 = fcmp ole float %radius, 0.0
  %bad2 = fcmp ole float %col_a, 0.0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %done, label %bounds
bounds:
  %margin = fadd float %radius, 1.0
  %clp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 4
  %ctp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 5
  %crp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 6
  %cbp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 7
  %cl = load i32, ptr %clp, align 4
  %ct = load i32, ptr %ctp, align 4
  %cr = load i32, ptr %crp, align 4
  %cb = load i32, ptr %cbp, align 4
  %cxl = fsub float %cx, %margin
  %cyt = fsub float %cy, %margin
  %cxr = fadd float %cx, %margin
  %cyb = fadd float %cy, %margin
  %fx0 = call i32 @dp_floor_i32(float %cxl)
  %fy0 = call i32 @dp_floor_i32(float %cyt)
  %fx1 = call i32 @dp_ceil_i32(float %cxr)
  %fy1 = call i32 @dp_ceil_i32(float %cyb)
  %x0 = call i32 @dp_iclamp(i32 %fx0, i32 %cl, i32 %cr)
  %y0 = call i32 @dp_iclamp(i32 %fy0, i32 %ct, i32 %cb)
  %x1 = call i32 @dp_iclamp(i32 %fx1, i32 %cl, i32 %cr)
  %y1 = call i32 @dp_iclamp(i32 %fy1, i32 %ct, i32 %cb)
  %okx = icmp slt i32 %x0, %x1
  %oky = icmp slt i32 %y0, %y1
  %ok = and i1 %okx, %oky
  br i1 %ok, label %prep, label %done
prep:
  %pp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 0
  %sp = getelementptr %struct.Canvas, ptr %c, i64 0, i32 3
  %pix = load ptr, ptr %pp, align 8
  %stride = load i32, ptr %sp, align 4
  %st64 = zext i32 %stride to i64
  br label %yloop
yloop:
  %y = phi i32 [ %y0, %prep ], [ %y_next, %ynext ]
  %yf = sitofp i32 %y to float
  %py = fadd float %yf, 5.000000e-01
  %dy = fsub float %py, %cy
  %dy2 = fmul float %dy, %dy
  %y64 = zext i32 %y to i64
  %row_off = mul i64 %y64, %st64
  br label %xloop
xloop:
  %x = phi i32 [ %x0, %yloop ], [ %x_next, %xnext ]
  %xf = sitofp i32 %x to float
  %px = fadd float %xf, 5.000000e-01
  %dx = fsub float %px, %cx
  %dx2 = fmul float %dx, %dx
  %d2 = fadd float %dx2, %dy2
  %len = call float @llvm.sqrt.f32(float %d2)
  %sd = fsub float %len, %radius
  %cov0 = fsub float 5.000000e-01, %sd
  %cov = call float @dp_fclamp(float %cov0, float 0.0, float 1.0)
  %vis = fcmp ogt float %cov, 0.0
  br i1 %vis, label %put_px, label %xnext
put_px:
  %x64 = zext i32 %x to i64
  %idx = add i64 %row_off, %x64
  %el = getelementptr i32, ptr %pix, i64 %idx
  %dst = load i32, ptr %el, align 4
  %bl = call i32 @render_blend_pixel(i32 %dst, i32 %rgb, float %col_a, float %cov)
  store i32 %bl, ptr %el, align 4
  br label %xnext
xnext:
  %x_next = add i32 %x, 1
  %xmore = icmp slt i32 %x_next, %x1
  br i1 %xmore, label %xloop, label %ynext
ynext:
  %y_next = add i32 %y, 1
  %ymore = icmp slt i32 %y_next, %y1
  br i1 %ymore, label %yloop, label %done
done:
  ret void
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
  call void @canvas_fill_circle(ptr %c, float %x, float %y, float %dot_r, i32 %rgb, float %alpha)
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
  call void @canvas_fill_rect(ptr %c, float %l, float %t, float %r, float %b, i32 %rgb, float 1.0)
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 6
  br i1 %more, label %loop, label %done
done:
  ret void
}

; ============================================================================
; Lazy DIB, Fonts & Resource Lifecycle
; ============================================================================

define internal void @dib_destroy() minsize optsize {
entry:
  %dc = load ptr, ptr @g_dib_dc, align 8
  %bmp = load ptr, ptr @g_dib_bmp, align 8
  %old = load ptr, ptr @g_dib_old, align 8
  %has_dc = icmp ne ptr %dc, null
  %has_old = icmp ne ptr %old, null
  %do_sel = and i1 %has_dc, %has_old
  br i1 %do_sel, label %sel_old, label %del_bmp
sel_old:
  %s = call ptr @SelectObject(ptr %dc, ptr %old)
  br label %del_bmp
del_bmp:
  %has_bmp = icmp ne ptr %bmp, null
  br i1 %has_bmp, label %do_del_bmp, label %del_dc
do_del_bmp:
  %db = call i32 @DeleteObject(ptr %bmp)
  br label %del_dc
del_dc:
  br i1 %has_dc, label %do_del_dc, label %clear
do_del_dc:
  %dd = call i32 @DeleteDC(ptr %dc)
  br label %clear
clear:
  store ptr null, ptr @g_dib_dc, align 8
  store ptr null, ptr @g_dib_bmp, align 8
  store ptr null, ptr @g_dib_old, align 8
  store ptr null, ptr @g_dib_bits, align 8
  store i32 0, ptr @g_dib_w, align 4
  store i32 0, ptr @g_dib_h, align 4
  ret void
}

define internal i32 @dib_ensure(i32 %w, i32 %h) minsize optsize {
entry:
  %bmi = alloca [44 x i8], align 4
  %raw_bits = alloca ptr, align 8
  %cur_dc = load ptr, ptr @g_dib_dc, align 8
  %cur_w = load i32, ptr @g_dib_w, align 4
  %cur_h = load i32, ptr @g_dib_h, align 4
  %ok1 = icmp ne ptr %cur_dc, null
  %ok2 = icmp sge i32 %cur_w, %w
  %ok3 = icmp sge i32 %cur_h, %h
  %ok12 = and i1 %ok1, %ok2
  %fits = and i1 %ok12, %ok3
  br i1 %fits, label %ret1, label %recreate
recreate:
  %gtw = icmp sgt i32 %w, %cur_w
  %gth = icmp sgt i32 %h, %cur_h
  %nw = select i1 %gtw, i32 %w, i32 %cur_w
  %nh = select i1 %gth, i32 %h, i32 %cur_h
  call void @dib_destroy()
  %dc = call ptr @CreateCompatibleDC(ptr null)
  %dc_null = icmp eq ptr %dc, null
  br i1 %dc_null, label %ret0, label %create_dib
create_dib:
  %z = call ptr @memset(ptr %bmi, i32 0, i64 44)
  store i32 40, ptr %bmi, align 4
  %p4 = getelementptr i8, ptr %bmi, i64 4
  store i32 %nw, ptr %p4, align 4
  %neg_h = sub i32 0, %nh
  %p8 = getelementptr i8, ptr %bmi, i64 8
  store i32 %neg_h, ptr %p8, align 4
  %p12 = getelementptr i8, ptr %bmi, i64 12
  store i16 1, ptr %p12, align 2
  %p14 = getelementptr i8, ptr %bmi, i64 14
  store i16 32, ptr %p14, align 2
  store ptr null, ptr %raw_bits, align 8
  %bmp = call ptr @CreateDIBSection(ptr %dc, ptr %bmi, i32 0, ptr %raw_bits, ptr null, i32 0)
  %bits = load ptr, ptr %raw_bits, align 8
  %b_ok = icmp ne ptr %bmp, null
  %p_ok = icmp ne ptr %bits, null
  %both = and i1 %b_ok, %p_ok
  br i1 %both, label %bind, label %fail_dib
fail_dib:
  br i1 %b_ok, label %del_b, label %del_d
del_b:
  %db = call i32 @DeleteObject(ptr %bmp)
  br label %del_d
del_d:
  %dd = call i32 @DeleteDC(ptr %dc)
  ret i32 0
bind:
  %old = call ptr @SelectObject(ptr %dc, ptr %bmp)
  %bm = call i32 @SetBkMode(ptr %dc, i32 1) ; TRANSPARENT
  store ptr %dc, ptr @g_dib_dc, align 8
  store ptr %bmp, ptr @g_dib_bmp, align 8
  store ptr %old, ptr @g_dib_old, align 8
  store ptr %bits, ptr @g_dib_bits, align 8
  store i32 %nw, ptr @g_dib_w, align 4
  store i32 %nh, ptr @g_dib_h, align 4
  br label %ret1
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define internal i32 @enum_font_cb(ptr %lf, ptr %tm, i32 %ft, i64 %lparam) minsize optsize {
  %p = inttoptr i64 %lparam to ptr
  store i32 1, ptr %p, align 4
  ret i32 0
}

define internal ptr @resolve_icon_font_family(ptr %dc) minsize optsize {
entry:
  %lf = alloca [92 x i8], align 4
  %found = alloca i32, align 4
  %chk = load i32, ptr @g_icon_checked, align 4
  %done = icmp ne i32 %chk, 0
  br i1 %done, label %pick, label %probe
probe:
  store i32 1, ptr @g_icon_checked, align 4
  %z = call ptr @memset(ptr %lf, i32 0, i64 92)
  %csp = getelementptr i8, ptr %lf, i64 23
  store i8 1, ptr %csp, align 1
  %face = getelementptr i8, ptr %lf, i64 28
  %c = call i32 @wstr_copy(ptr %face, i32 32, ptr @w_fluent_icons)
  store i32 0, ptr %found, align 4
  %fp = ptrtoint ptr %found to i64
  %er = call i32 @EnumFontFamiliesExW(ptr %dc, ptr %lf, ptr @enum_font_cb, i64 %fp, i32 0)
  %f = load i32, ptr %found, align 4
  store i32 %f, ptr @g_icon_fluent, align 4
  br label %pick
pick:
  %fl = load i32, ptr @g_icon_fluent, align 4
  %has = icmp ne i32 %fl, 0
  %fam = select i1 %has, ptr @w_fluent_icons, ptr @w_mdl2_icons
  ret ptr %fam
}

define internal ptr @create_ui_font(ptr %family, float %dip_size, i32 %weight, i32 %dpi) minsize optsize {
  %dpif = sitofp i32 %dpi to float
  %sc = fdiv float %dpif, 9.600000e+01
  %px = fmul float %dip_size, %sc
  %ri0 = call i32 @dp_round_i32(float %px)
  %ri = call i32 @dp_iclamp(i32 %ri0, i32 1, i32 400)
  %neg = sub i32 0, %ri
  ; CLEARTYPE_QUALITY = 5, DEFAULT_CHARSET = 1
  %f = call ptr @CreateFontW(i32 %neg, i32 0, i32 0, i32 0, i32 %weight, i32 0, i32 0, i32 0, i32 1, i32 0, i32 0, i32 5, i32 0, ptr %family)
  ret ptr %f
}

define internal void @fonts_destroy_slot(i32 %slot) minsize optsize {
entry:
  %s64 = zext i32 %slot to i64
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i1, %next ]
  %i64 = zext i32 %i to i64
  %fp = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %s64, i32 1, i64 %i64
  %f = load ptr, ptr %fp, align 8
  %has = icmp ne ptr %f, null
  br i1 %has, label %del, label %next
del:
  %r = call i32 @DeleteObject(ptr %f)
  store ptr null, ptr %fp, align 8
  br label %next
next:
  %i1 = add i32 %i, 1
  %more = icmp slt i32 %i1, 7
  br i1 %more, label %loop, label %done
done:
  %dp = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %s64, i32 0
  store i32 0, ptr %dp, align 4
  ret void
}

define internal void @fonts_destroy() minsize optsize {
entry:
  br label %loop
loop:
  %s = phi i32 [ 0, %entry ], [ %s1, %loop ]
  call void @fonts_destroy_slot(i32 %s)
  %s1 = add i32 %s, 1
  %more = icmp slt i32 %s1, 4
  br i1 %more, label %loop, label %done
done:
  store i32 0, ptr @g_font_set_count, align 4
  ret void
}

define internal i32 @fonts_ensure_slot(ptr %dc, i32 %dpi_in) minsize optsize {
entry:
  %dpi = call i32 @dp_iclamp(i32 %dpi_in, i32 96, i32 384)
  %cnt = load i32, ptr @g_font_set_count, align 4
  %has_any = icmp sgt i32 %cnt, 0
  br i1 %has_any, label %scan, label %alloc_slot
scan:
  %si = phi i32 [ 0, %entry ], [ %si1, %scan_next ]
  %si64 = zext i32 %si to i64
  %dp = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %si64, i32 0
  %sdpi = load i32, ptr %dp, align 4
  %f0p = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %si64, i32 1, i64 0
  %f0 = load ptr, ptr %f0p, align 8
  %ok1 = icmp eq i32 %sdpi, %dpi
  %ok2 = icmp ne ptr %f0, null
  %hit = and i1 %ok1, %ok2
  br i1 %hit, label %ret_hit, label %scan_next
ret_hit:
  ret i32 %si
scan_next:
  %si1 = add i32 %si, 1
  %more = icmp slt i32 %si1, %cnt
  br i1 %more, label %scan, label %alloc_slot
alloc_slot:
  %has_room = icmp slt i32 %cnt, 4
  br i1 %has_room, label %take_new, label %evict0
take_new:
  %cnt1 = add i32 %cnt, 1
  store i32 %cnt1, ptr @g_font_set_count, align 4
  br label %rebuild
evict0:
  call void @fonts_destroy_slot(i32 0)
  br label %rebuild
rebuild:
  %slot = phi i32 [ %cnt, %take_new ], [ 0, %evict0 ]
  %tmp_dc = icmp eq ptr %dc, null
  br i1 %tmp_dc, label %mk_dc, label %have_dc
mk_dc:
  %ndc = call ptr @CreateCompatibleDC(ptr null)
  br label %have_dc
have_dc:
  %use_dc = phi ptr [ %dc, %rebuild ], [ %ndc, %mk_dc ]
  %icon_fam = call ptr @resolve_icon_font_family(ptr %use_dc)
  br i1 %tmp_dc, label %del_tmp, label %mk_fonts
del_tmp:
  %dd = call i32 @DeleteDC(ptr %use_dc)
  br label %mk_fonts
mk_fonts:
  %fa0 = call ptr @create_ui_font(ptr @w_segoe_ui, float 1.400000e+01, i32 400, i32 %dpi)
  %fa1 = call ptr @create_ui_font(ptr @w_segoe_ui, float 1.400000e+01, i32 600, i32 %dpi)
  %fa2 = call ptr @create_ui_font(ptr @w_segoe_ui, float 1.200000e+01, i32 400, i32 %dpi)
  %fa3 = call ptr @create_ui_font(ptr @w_segoe_ui, float 2.000000e+01, i32 600, i32 %dpi)
  %fa4 = call ptr @create_ui_font(ptr %icon_fam,   float 1.600000e+01, i32 400, i32 %dpi)
  %fa5 = call ptr @create_ui_font(ptr %icon_fam,   float 1.400000e+01, i32 400, i32 %dpi)
  %fa6 = call ptr @create_ui_font(ptr %icon_fam,   float 1.200000e+01, i32 400, i32 %dpi)
  %sl64 = zext i32 %slot to i64
  %p0 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 0
  %p1 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 1
  %p2 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 2
  %p3 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 3
  %p4 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 4
  %p5 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 5
  %p6 = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 1, i64 6
  store ptr %fa0, ptr %p0, align 8
  store ptr %fa1, ptr %p1, align 8
  store ptr %fa2, ptr %p2, align 8
  store ptr %fa3, ptr %p3, align 8
  store ptr %fa4, ptr %p4, align 8
  store ptr %fa5, ptr %p5, align 8
  store ptr %fa6, ptr %p6, align 8
  %sdp = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %sl64, i32 0
  store i32 %dpi, ptr %sdp, align 4
  ret i32 %slot
}

define dso_local ptr @render_get_font(i32 %font_id, i32 %dpi) minsize optsize {
  %dc = load ptr, ptr @g_dib_dc, align 8
  %slot = call i32 @fonts_ensure_slot(ptr %dc, i32 %dpi)
  %id = call i32 @dp_iclamp(i32 %font_id, i32 0, i32 6)
  %s64 = zext i32 %slot to i64
  %i64 = zext i32 %id to i64
  %fp = getelementptr [4 x %struct.FontSet], ptr @g_font_sets, i64 0, i64 %s64, i32 1, i64 %i64
  %f = load ptr, ptr %fp, align 8
  ret ptr %f
}

define dso_local ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %out_canvas) minsize optsize {
entry:
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %ret_null, label %ensure
ensure:
  %ok = call i32 @dib_ensure(i32 %w, i32 %h)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %init, label %ret_null
init:
  %dc = load ptr, ptr @g_dib_dc, align 8
  %bits = load ptr, ptr @g_dib_bits, align 8
  %stride = load i32, ptr @g_dib_w, align 4
  %slot = call i32 @fonts_ensure_slot(ptr %dc, i32 %dpi)
  call void @canvas_init(ptr %out_canvas, ptr %bits, i32 %w, i32 %h, i32 %stride)
  ret ptr %dc
ret_null:
  ret ptr null
}

define dso_local void @render_end_frame(ptr %dst_hdc, i32 %w, i32 %h) minsize optsize {
entry:
  %dc = load ptr, ptr @g_dib_dc, align 8
  %has = icmp ne ptr %dc, null
  br i1 %has, label %blit, label %done
blit:
  %gf = call i32 @GdiFlush()
  ; SRCCOPY = 0x00CC0020 (13369376)
  %bb = call i32 @BitBlt(ptr %dst_hdc, i32 0, i32 0, i32 %w, i32 %h, ptr %dc, i32 0, i32 0, i32 13369376)
  br label %done
done:
  ret void
}

define dso_local void @render_destroy() minsize optsize {
entry:
  call void @dib_destroy()
  call void @fonts_destroy()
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
  %len = call i32 @wstr_len(ptr %wstr)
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
  %len = call i32 @wstr_len(ptr %wstr)
  %ok1 = icmp sgt i32 %len, 0
  %ok2 = icmp sgt i32 %r, %l
  %ok3 = icmp sgt i32 %b, %t
  %ok12 = and i1 %ok1, %ok2
  %ok = and i1 %ok12, %ok3
  br i1 %ok, label %draw, label %done
draw:
  %f = call ptr @render_get_font(i32 %font_id, i32 %dpi)
  %old = call ptr @SelectObject(ptr %dc, ptr %f)
  %cref = call i32 @render_color_to_colorref(i32 %rgb)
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
  call void @canvas_stroke_rrect(ptr %c, float %fl, float %ft, float %fr, float %fb, float %rad, float %sw, i32 %rgb, float 1.0)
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
  call void @canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %dbg, float %da)
  %eff_bg = call i32 @render_color_over(i32 %dbg, float %da, i32 %card_rgb)
  %dt = call i32 @theme_rgb(ptr %pal, i32 19)
  %dta = call float @theme_a(ptr %pal, i32 19)
  %fg_dis = call i32 @render_color_over(i32 %dt, float %dta, i32 %eff_bg)
  br label %draw_content

en_style:
  br i1 %is_pri, label %pri_style, label %basic_style

pri_style:
  %pidx0 = select i1 %is_hov, i32 15, i32 14
  %pidx = select i1 %is_prs, i32 16, i32 %pidx0
  %pbg = call i32 @theme_rgb(ptr %pal, i32 %pidx)
  call void @canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %pbg, float 1.0)
  %fg_pri = call i32 @theme_rgb(ptr %pal, i32 17)
  br label %draw_content

basic_style:
  %bidx0 = select i1 %is_hov, i32 7, i32 6
  %bidx = select i1 %is_prs, i32 8, i32 %bidx0
  %bridx0 = select i1 %is_hov, i32 10, i32 9
  %bridx = select i1 %is_prs, i32 11, i32 %bridx0
  %bbg = call i32 @theme_rgb(ptr %pal, i32 %bidx)
  %bbr = call i32 @theme_rgb(ptr %pal, i32 %bridx)
  call void @canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %bbg, float 1.0)
  %half = fmul float 5.000000e-01, %scale
  %sl = fadd float %l, %half
  %st = fadd float %t, %half
  %sr = fsub float %r, %half
  %sb = fsub float %b, %half
  call void @canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad, float %scale, i32 %bbr, float 1.0)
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
  %ic_w = call i32 @dp_round_i32(float %ic_w0)
  %sp_w = call i32 @dp_round_i32(float %sp_w0)
  %ic_plus = add i32 %ic_w, %sp_w
  %extra = select i1 %has_ic, i32 %ic_plus, i32 0
  %tot_w = add i32 %lw, %extra

  %li = call i32 @dp_round_i32(float %l)
  %ti = call i32 @dp_round_i32(float %t)
  %ri = call i32 @dp_round_i32(float %r)
  %bi = call i32 @dp_round_i32(float %b)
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
  call void @canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %prgb, float %pa)
  br label %glyph
chk_hov:
  br i1 %is_hov, label %draw_hov, label %glyph
draw_hov:
  %hrgb = call i32 @theme_rgb(ptr %pal, i32 12)
  %ha = call float @theme_a(ptr %pal, i32 12)
  call void @canvas_fill_rrect(ptr %c, float %l, float %t, float %r, float %b, float %rad, i32 %hrgb, float %ha)
  br label %glyph
glyph:
  %li = call i32 @dp_round_i32(float %l)
  %ti = call i32 @dp_round_i32(float %t)
  %ri = call i32 @dp_round_i32(float %r)
  %bi = call i32 @dp_round_i32(float %b)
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
  %pad = call i32 @dp_round_i32(float %pad_f)
  %pad2 = mul i32 %pad, 2
  %max_box_f = fmul float 3.000000e+02, %scale
  %max_box = call i32 @dp_round_i32(float %max_box_f)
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

  %klen = call i32 @wstr_len(ptr %key_w)
  %has_key = icmp sgt i32 %klen, 0
  %chip_h_f = fmul float 2.200000e+01, %scale
  %chip_h = call i32 @dp_round_i32(float %chip_h_f)
  %gap_f = fmul float 8.0, %scale
  %gap = call i32 @dp_round_i32(float %gap_f)
  %key_extra_h = add i32 %gap, %chip_h
  %extra_h = select i1 %has_key, i32 %key_extra_h, i32 0

  %box_w0 = add i32 %text_w_px, %pad2
  %min_kw_f = fmul float 1.100000e+02, %scale
  %min_kw = call i32 @dp_round_i32(float %min_kw_f)
  %box_w_k = select i1 %has_key, i32 %min_kw, i32 0
  %w_gt = icmp sgt i32 %box_w0, %box_w_k
  %box_w = select i1 %w_gt, i32 %box_w0, i32 %box_w_k
  %box_h0 = add i32 %text_h_px, %pad2
  %box_h = add i32 %box_h0, %extra_h

  %ax = call i32 @dp_round_i32(float %anchor_x)
  %ay = call i32 @dp_round_i32(float %anchor_y)
  %is_ar = icmp ne i32 %align_right, 0
  %x_r = sub i32 %ax, %box_w
  %bx0 = select i1 %is_ar, i32 %x_r, i32 %ax
  %is_ab = icmp ne i32 %above, 0
  %y_ab = sub i32 %ay, %box_h
  %by0 = select i1 %is_ab, i32 %y_ab, i32 %ay

  %m_f = fmul float 4.0, %scale
  %m = call i32 @dp_round_i32(float %m_f)
  %max_x0 = sub i32 %win_w, %box_w
  %max_x1 = sub i32 %max_x0, %m
  %mx_ok = icmp sgt i32 %max_x1, %m
  %max_x = select i1 %mx_ok, i32 %max_x1, i32 %m
  %max_y0 = sub i32 %win_h, %box_h
  %max_y1 = sub i32 %max_y0, %m
  %my_ok = icmp sgt i32 %max_y1, %m
  %max_y = select i1 %my_ok, i32 %max_y1, i32 %m
  %bx = call i32 @dp_iclamp(i32 %bx0, i32 %m, i32 %max_x)
  %by = call i32 @dp_iclamp(i32 %by0, i32 %m, i32 %max_y)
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
  call void @canvas_clear(ptr %c, i32 %bg)

  %pad_f = fmul float 1.000000e+01, %scale
  %pad = call i32 @dp_round_i32(float %pad_f)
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

  %klen = call i32 @wstr_len(ptr %key_w)
  %has_key = icmp sgt i32 %klen, 0
  br i1 %has_key, label %draw_keys, label %done

draw_keys:
  %chip_h_f = fmul float 2.200000e+01, %scale
  %chip_h = call i32 @dp_round_i32(float %chip_h_f)
  %gap_f = fmul float 8.0, %scale
  %gap = call i32 @dp_round_i32(float %gap_f)
  %rad = fmul float 4.0, %scale

  call void @render_measure_text(ptr %dc, i32 2, i32 %dpi, ptr @w_ctrl, i32 0, ptr %cw, ptr %ch)
  call void @render_measure_text(ptr %dc, i32 2, i32 %dpi, ptr %key_w, i32 0, ptr %kw, ptr %kh)
  call void @render_measure_text(ptr %dc, i32 0, i32 %dpi, ptr @w_plus, i32 0, ptr %pw, ptr %ph)
  %cpad_f = fmul float 5.0, %scale
  %cpad = call i32 @dp_round_i32(float %cpad_f)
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
  %kgap = call i32 @dp_round_i32(float %kgap_f)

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
  call void @canvas_fill_rrect(ptr %c, float %c1lf, float %c1tf, float %c1rf, float %c1bf, float %rad, i32 %kbg, float 1.0)
  call void @canvas_stroke_rrect(ptr %c, float %c1lf, float %c1tf, float %c1rf, float %c1bf, float %rad, float %scale, i32 %kbr, float 1.0)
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
  call void @canvas_fill_rrect(ptr %c, float %k2lf, float %c1tf, float %k2rf, float %c1bf, float %rad, i32 %kbg, float 1.0)
  call void @canvas_stroke_rrect(ptr %c, float %k2lf, float %c1tf, float %k2rf, float %c1bf, float %rad, float %scale, i32 %kbr, float 1.0)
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
  %len = call i32 @wstr_len(ptr %text_w)
  %empty = icmp sle i32 %len, 0
  br i1 %empty, label %ret0, label %meas
meas:
  %px_f = fmul float 1.200000e+01, %scale
  %py_f = fmul float 8.0, %scale
  %px = call i32 @dp_round_i32(float %px_f)
  %py = call i32 @dp_round_i32(float %py_f)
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
  %bot = call i32 @dp_round_i32(float %bot_f)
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
  call void @canvas_clear(ptr %c, i32 %bg)
  %px_f = fmul float 1.200000e+01, %scale
  %py_f = fmul float 8.0, %scale
  %px = call i32 @dp_round_i32(float %px_f)
  %py = call i32 @dp_round_i32(float %py_f)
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
  call void @canvas_fill_rrect(ptr %c, float %l, float %tt, float %tr, float %tb, float %rad, i32 %bg_on, float 1.0)
  %kfg_on = call i32 @theme_rgb(ptr %pal, i32 17) ; primary-text
  br label %knob

chk_off:
  %bg_idx = select i1 %is_hov, i32 7, i32 6
  %br_idx = select i1 %is_hov, i32 10, i32 9
  %bg_off = call i32 @theme_rgb(ptr %pal, i32 %bg_idx)
  %br_off = call i32 @theme_rgb(ptr %pal, i32 %br_idx)
  call void @canvas_fill_rrect(ptr %c, float %l, float %tt, float %tr, float %tb, float %rad, i32 %bg_off, float 1.0)
  %half = fmul float 5.000000e-01, %scale
  %sl = fadd float %l, %half
  %st = fadd float %tt, %half
  %sr = fsub float %tr, %half
  %sb = fsub float %tb, %half
  call void @canvas_stroke_rrect(ptr %c, float %sl, float %st, float %sr, float %sb, float %rad, float %scale, i32 %br_off, float 1.0)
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
  call void @canvas_fill_circle(ptr %c, float %kcx, float %kcy, float %kr, i32 %kfg, float 1.0)

  ; Label
  %gap = fmul float 1.000000e+01, %scale
  %lx = fadd float %tr, %gap
  %li = call i32 @dp_round_i32(float %lx)
  %ti = call i32 @dp_round_i32(float %t)
  %ri = call i32 @dp_round_i32(float %r)
  %bi = call i32 @dp_round_i32(float %b)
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
