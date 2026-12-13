; render_win.ll -- Windows GDI/DIB rendering backend (backing DIB, multi-DPI
; FontCache, DrawTextW text measure/draw, Segoe Fluent Icons glyph draw,
; and themed HBRUSH for native EDIT controls).

%struct.Rect = type { i32, i32, i32, i32 }
%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }
%struct.LmlDib = type { ptr, ptr, ptr, ptr, i32, i32 }
%struct.LmlFontSpec = type { ptr, float, i32 }
%struct.LmlFontSet = type { i32, [8 x ptr] }
%struct.LmlFontCache = type { i32, i32, [4 x %struct.LmlFontSet] }

declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_color_to_colorref(i32)
declare i32 @lml_dib_ensure(ptr, i32, i32, i32)
declare void @lml_dib_begin_canvas(ptr, ptr, i32, i32)
declare i32 @lml_dib_present(ptr, ptr, i32, i32)
declare void @lml_dib_destroy(ptr)
declare ptr @lml_font_cache_get(ptr, ptr, i32, ptr, i32, i32)
declare void @lml_font_cache_destroy(ptr)

; Win32 GDI imports
declare dllimport ptr @SelectObject(ptr, ptr)
declare dllimport i32 @DeleteObject(ptr)
declare dllimport ptr @CreateSolidBrush(i32)
declare dllimport i32 @SetTextColor(ptr, i32)
declare dllimport i32 @DrawTextW(ptr, ptr, i32, ptr, i32)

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

define dso_local ptr @theme_brush_surface(i32 %dark) minsize optsize nounwind {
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

define dso_local ptr @render_get_font(i32 %font_id, i32 %dpi) minsize optsize nounwind {
entry:
  %dcp = getelementptr %struct.LmlDib, ptr @g_dib, i64 0, i32 0
  %dc = load ptr, ptr %dcp, align 8
  %id = call i32 @lml_iclamp(i32 %font_id, i32 0, i32 6)
  %f = call ptr @lml_font_cache_get(ptr @g_font_cache, ptr %dc, i32 %dpi, ptr @g_font_specs, i32 7, i32 %id)
  ret ptr %f
}

define dso_local ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %out_canvas) minsize optsize nounwind {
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

define dso_local void @render_end_frame(ptr %dst_hdc, i32 %w, i32 %h) minsize optsize nounwind {
entry:
  %r = call i32 @lml_dib_present(ptr @g_dib, ptr %dst_hdc, i32 %w, i32 %h)
  ret void
}

define dso_local void @render_destroy() minsize optsize nounwind {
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

define dso_local void @render_measure_text(ptr %dc, i32 %font_id, i32 %dpi, ptr %wstr, i32 %max_w, ptr %out_w, ptr %out_h) minsize optsize nounwind {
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

define dso_local void @render_draw_text(ptr %dc, i32 %font_id, i32 %dpi, ptr %wstr, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb, i32 %flags) minsize optsize nounwind {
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

define dso_local void @render_draw_glyph(ptr %dc, i32 %font_id, i32 %dpi, i16 %cp, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb) minsize optsize nounwind {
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
