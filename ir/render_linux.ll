; render_linux.ll -- Linux Cairo/Pango rendering backend paired with portable
; lml/gfx SDF canvas (render.ll). Renders custom Fluent widgets via lml/gfx
; directly into a Cairo RGB24 image surface, overlays crisp PangoCairo text
; (UTF-16 -> UTF-8) and crisp Cairo vector icons for the 9 UI glyphs.

%struct.Canvas = type { ptr, i32, i32, i32, i32, i32, i32, i32 }

; lml/core & lml/gfx imports
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare i32 @lml_iclamp(i32, i32, i32)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_utf16_to_utf8_buf(ptr, i32, ptr, i32)
declare void @lml_canvas_init(ptr, ptr, i32, i32, i32)

; Cairo imports
declare ptr @cairo_image_surface_create(i32, i32, i32)
declare ptr @cairo_image_surface_get_data(ptr)
declare i32 @cairo_image_surface_get_stride(ptr)
declare void @cairo_surface_flush(ptr)
declare void @cairo_surface_mark_dirty(ptr)
declare void @cairo_surface_destroy(ptr)
declare ptr @cairo_create(ptr)
declare void @cairo_destroy(ptr)
declare void @cairo_save(ptr)
declare void @cairo_restore(ptr)
declare void @cairo_translate(ptr, double, double)
declare void @cairo_scale(ptr, double, double)
declare void @cairo_set_source_rgb(ptr, double, double, double)
declare void @cairo_set_source_rgba(ptr, double, double, double, double)
declare void @cairo_set_source_surface(ptr, ptr, double, double)
declare void @cairo_set_operator(ptr, i32)
declare void @cairo_paint(ptr)
declare void @cairo_rectangle(ptr, double, double, double, double)
declare void @cairo_clip(ptr)
declare void @cairo_new_sub_path(ptr)
declare void @cairo_new_path(ptr)
declare void @cairo_close_path(ptr)
declare void @cairo_arc(ptr, double, double, double, double, double)
declare void @cairo_move_to(ptr, double, double)
declare void @cairo_line_to(ptr, double, double)
declare void @cairo_set_line_width(ptr, double)
declare void @cairo_set_line_cap(ptr, i32)
declare void @cairo_set_line_join(ptr, i32)
declare void @cairo_stroke(ptr)
declare void @cairo_fill(ptr)

; Pango / PangoCairo / GObject imports
declare ptr @pango_cairo_create_layout(ptr)
declare void @pango_cairo_show_layout(ptr, ptr)
declare ptr @pango_font_description_new()
declare void @pango_font_description_free(ptr)
declare void @pango_font_description_set_family(ptr, ptr)
declare void @pango_font_description_set_weight(ptr, i32)
declare void @pango_font_description_set_absolute_size(ptr, double)
declare void @pango_layout_set_font_description(ptr, ptr)
declare void @pango_layout_set_text(ptr, ptr, i32)
declare void @pango_layout_set_width(ptr, i32)
declare void @pango_layout_set_wrap(ptr, i32)
declare void @pango_layout_set_alignment(ptr, i32)
declare void @pango_layout_set_ellipsize(ptr, i32)
declare void @pango_layout_get_pixel_size(ptr, ptr, ptr)
declare void @g_object_unref(ptr)

@s_font_sans = private unnamed_addr constant [5 x i8] c"Sans\00", align 1

; Backing Cairo RGB24 surface reused across frames
@g_surf = internal global ptr null, align 8
@g_cr = internal global ptr null, align 8
@g_surf_w = internal global i32 0, align 4
@g_surf_h = internal global i32 0, align 4
@g_surf_scale = internal global i32 1, align 4

; 1x1 measurement surface for off-paint text measurements (when cr == null)
@g_meas_surf = internal global ptr null, align 8
@g_meas_cr = internal global ptr null, align 8

; ============================================================================
; Frame & Resource Lifecycle
; ============================================================================

define internal ptr @ensure_meas_cr() minsize optsize {
entry:
  %c = load ptr, ptr @g_meas_cr, align 8
  %ok = icmp ne ptr %c, null
  br i1 %ok, label %ret_c, label %mk
mk:
  %s = call ptr @cairo_image_surface_create(i32 1, i32 1, i32 1) ; CAIRO_FORMAT_RGB24 = 1
  %nc = call ptr @cairo_create(ptr %s)
  store ptr %s, ptr @g_meas_surf, align 8
  store ptr %nc, ptr @g_meas_cr, align 8
  ret ptr %nc
ret_c:
  ret ptr %c
}

define dso_local ptr @render_get_font(i32 %font_id, i32 %dpi) minsize optsize {
entry:
  ret ptr null
}

define dso_local ptr @render_begin_frame(i32 %w, i32 %h, i32 %dpi, ptr %out_canvas) minsize optsize {
entry:
  %bad1 = icmp sle i32 %w, 0
  %bad2 = icmp sle i32 %h, 0
  %bad = or i1 %bad1, %bad2
  br i1 %bad, label %ret_null, label %chk_cur
chk_cur:
  %s0 = load ptr, ptr @g_surf, align 8
  %cw = load i32, ptr @g_surf_w, align 4
  %ch = load i32, ptr @g_surf_h, align 4
  %ok0 = icmp ne ptr %s0, null
  %okw = icmp eq i32 %cw, %w
  %okh = icmp eq i32 %ch, %h
  %a1 = and i1 %ok0, %okw
  %reuse = and i1 %a1, %okh
  br i1 %reuse, label %prep, label %recreate
recreate:
  %c_old = load ptr, ptr @g_cr, align 8
  %has_co = icmp ne ptr %c_old, null
  br i1 %has_co, label %del_co, label %chk_so
del_co:
  call void @cairo_destroy(ptr %c_old)
  store ptr null, ptr @g_cr, align 8
  br label %chk_so
chk_so:
  %has_so = icmp ne ptr %s0, null
  br i1 %has_so, label %del_so, label %mk_new
del_so:
  call void @cairo_surface_destroy(ptr %s0)
  store ptr null, ptr @g_surf, align 8
  br label %mk_new
mk_new:
  %ns = call ptr @cairo_image_surface_create(i32 1, i32 %w, i32 %h) ; RGB24
  %nc = call ptr @cairo_create(ptr %ns)
  store ptr %ns, ptr @g_surf, align 8
  store ptr %nc, ptr @g_cr, align 8
  store i32 %w, ptr @g_surf_w, align 4
  store i32 %h, ptr @g_surf_h, align 4
  br label %prep
prep:
  %d_cl = call i32 @lml_iclamp(i32 %dpi, i32 96, i32 384)
  %sf0 = sdiv i32 %d_cl, 96
  %sf = call i32 @lml_iclamp(i32 %sf0, i32 1, i32 4)
  store i32 %sf, ptr @g_surf_scale, align 4
  %surf = load ptr, ptr @g_surf, align 8
  %cr = load ptr, ptr @g_cr, align 8
  call void @cairo_surface_flush(ptr %surf)
  %px = call ptr @cairo_image_surface_get_data(ptr %surf)
  %sb = call i32 @cairo_image_surface_get_stride(ptr %surf)
  %sp = ashr i32 %sb, 2
  call void @lml_canvas_init(ptr %out_canvas, ptr %px, i32 %w, i32 %h, i32 %sp)
  ret ptr %cr
ret_null:
  ret ptr null
}

define dso_local void @render_end_frame(ptr %dst_cr, i32 %w, i32 %h) minsize optsize {
entry:
  %surf = load ptr, ptr @g_surf, align 8
  %ok1 = icmp ne ptr %surf, null
  %ok2 = icmp ne ptr %dst_cr, null
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %blit, label %done
blit:
  call void @cairo_surface_mark_dirty(ptr %surf)
  %sf = load i32, ptr @g_surf_scale, align 4
  %sfd = sitofp i32 %sf to double
  %inv = fdiv double 1.0, %sfd
  call void @cairo_save(ptr %dst_cr)
  call void @cairo_scale(ptr %dst_cr, double %inv, double %inv)
  call void @cairo_set_source_surface(ptr %dst_cr, ptr %surf, double 0.0, double 0.0)
  call void @cairo_paint(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)
  br label %done
done:
  ret void
}

; Blits backing surface into an RGBA transparent GTK window with anti-aliased
; rounded corners and a 1px crisp border.
define dso_local void @render_end_frame_rounded(ptr %dst_cr, i32 %w, i32 %h, double %rad, i32 %border_rgb) minsize optsize {
entry:
  %surf = load ptr, ptr @g_surf, align 8
  %ok1 = icmp ne ptr %surf, null
  %ok2 = icmp ne ptr %dst_cr, null
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %draw, label %done
draw:
  call void @cairo_surface_mark_dirty(ptr %surf)
  %sf = load i32, ptr @g_surf_scale, align 4
  %sfd = sitofp i32 %sf to double
  %inv = fdiv double 1.0, %sfd
  %wd = sitofp i32 %w to double
  %hd = sitofp i32 %h to double

  ; Clear destination to fully transparent
  call void @cairo_save(ptr %dst_cr)
  call void @cairo_set_operator(ptr %dst_cr, i32 0) ; CAIRO_OPERATOR_CLEAR
  call void @cairo_paint(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)

  ; Clip to rounded rectangle and paint backing surface (scaled 1/sf for 1:1 HiDPI)
  call void @cairo_save(ptr %dst_cr)
  call void @cairo_new_sub_path(ptr %dst_cr)
  %xr = fsub double %wd, %rad
  %yb = fsub double %hd, %rad
  call void @cairo_arc(ptr %dst_cr, double %xr, double %rad, double %rad, double -1.5707963267948966, double 0.0)
  call void @cairo_arc(ptr %dst_cr, double %xr, double %yb, double %rad, double 0.0, double 1.5707963267948966)
  call void @cairo_arc(ptr %dst_cr, double %rad, double %yb, double %rad, double 1.5707963267948966, double 3.141592653589793)
  call void @cairo_arc(ptr %dst_cr, double %rad, double %rad, double %rad, double 3.141592653589793, double 4.71238898038469)
  call void @cairo_close_path(ptr %dst_cr)
  call void @cairo_clip(ptr %dst_cr)
  call void @cairo_scale(ptr %dst_cr, double %inv, double %inv)
  call void @cairo_set_source_surface(ptr %dst_cr, ptr %surf, double 0.0, double 0.0)
  call void @cairo_paint(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)

  ; 1px outer card border (inset 0.5px)
  call void @cairo_save(ptr %dst_cr)
  %r8 = lshr i32 %border_rgb, 16
  %rv = and i32 %r8, 255
  %g8 = lshr i32 %border_rgb, 8
  %gv = and i32 %g8, 255
  %bv = and i32 %border_rgb, 255
  %rd0 = sitofp i32 %rv to double
  %gd0 = sitofp i32 %gv to double
  %bd0 = sitofp i32 %bv to double
  %rd = fdiv double %rd0, 2.550000e+02
  %gd = fdiv double %gd0, 2.550000e+02
  %bd = fdiv double %bd0, 2.550000e+02
  call void @cairo_set_source_rgb(ptr %dst_cr, double %rd, double %gd, double %bd)
  call void @cairo_set_line_width(ptr %dst_cr, double 1.0)
  %rb = fsub double %rad, 5.000000e-01
  %x0 = fadd double 5.000000e-01, %rb
  %y0 = fadd double 5.000000e-01, %rb
  %x1 = fsub double %wd, %x0
  %y1 = fsub double %hd, %y0
  call void @cairo_new_sub_path(ptr %dst_cr)
  call void @cairo_arc(ptr %dst_cr, double %x1, double %y0, double %rb, double -1.5707963267948966, double 0.0)
  call void @cairo_arc(ptr %dst_cr, double %x1, double %y1, double %rb, double 0.0, double 1.5707963267948966)
  call void @cairo_arc(ptr %dst_cr, double %x0, double %y1, double %rb, double 1.5707963267948966, double 3.141592653589793)
  call void @cairo_arc(ptr %dst_cr, double %x0, double %y0, double %rb, double 3.141592653589793, double 4.71238898038469)
  call void @cairo_close_path(ptr %dst_cr)
  call void @cairo_stroke(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)
  br label %done
done:
  ret void
}

; Blits backing surface at (dx, dy) with anti-aliased rounded corners and optional 1px border
; (does NOT clear dst_cr, ideal for painting tooltips & toasts onto a transparent GtkOverlay).
define dso_local void @render_blit_rounded_at(ptr %dst_cr, double %dx, double %dy, i32 %w, i32 %h, double %rad, i32 %has_border, i32 %border_rgb) minsize optsize {
entry:
  %surf = load ptr, ptr @g_surf, align 8
  %ok1 = icmp ne ptr %surf, null
  %ok2 = icmp ne ptr %dst_cr, null
  %ok = and i1 %ok1, %ok2
  br i1 %ok, label %draw, label %done
draw:
  call void @cairo_surface_mark_dirty(ptr %surf)
  %sf = load i32, ptr @g_surf_scale, align 4
  %sfd = sitofp i32 %sf to double
  %inv = fdiv double 1.0, %sfd
  %wd = sitofp i32 %w to double
  %hd = sitofp i32 %h to double

  call void @cairo_save(ptr %dst_cr)
  call void @cairo_translate(ptr %dst_cr, double %dx, double %dy)
  call void @cairo_new_sub_path(ptr %dst_cr)
  %xr = fsub double %wd, %rad
  %yb = fsub double %hd, %rad
  call void @cairo_arc(ptr %dst_cr, double %xr, double %rad, double %rad, double -1.5707963267948966, double 0.0)
  call void @cairo_arc(ptr %dst_cr, double %xr, double %yb, double %rad, double 0.0, double 1.5707963267948966)
  call void @cairo_arc(ptr %dst_cr, double %rad, double %yb, double %rad, double 1.5707963267948966, double 3.141592653589793)
  call void @cairo_arc(ptr %dst_cr, double %rad, double %rad, double %rad, double 3.141592653589793, double 4.71238898038469)
  call void @cairo_close_path(ptr %dst_cr)
  call void @cairo_clip(ptr %dst_cr)
  call void @cairo_scale(ptr %dst_cr, double %inv, double %inv)
  call void @cairo_set_source_surface(ptr %dst_cr, ptr %surf, double 0.0, double 0.0)
  call void @cairo_paint(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)

  %hb = icmp ne i32 %has_border, 0
  br i1 %hb, label %draw_bdr, label %done
draw_bdr:
  call void @cairo_save(ptr %dst_cr)
  call void @cairo_translate(ptr %dst_cr, double %dx, double %dy)
  %r8 = lshr i32 %border_rgb, 16
  %rv = and i32 %r8, 255
  %g8 = lshr i32 %border_rgb, 8
  %gv = and i32 %g8, 255
  %bv = and i32 %border_rgb, 255
  %rd0 = sitofp i32 %rv to double
  %gd0 = sitofp i32 %gv to double
  %bd0 = sitofp i32 %bv to double
  %rd = fdiv double %rd0, 2.550000e+02
  %gd = fdiv double %gd0, 2.550000e+02
  %bd = fdiv double %bd0, 2.550000e+02
  call void @cairo_set_source_rgb(ptr %dst_cr, double %rd, double %gd, double %bd)
  call void @cairo_set_line_width(ptr %dst_cr, double 1.0)
  %rb = fsub double %rad, 5.000000e-01
  %x0 = fadd double 5.000000e-01, %rb
  %y0 = fadd double 5.000000e-01, %rb
  %x1 = fsub double %wd, %x0
  %y1 = fsub double %hd, %y0
  call void @cairo_new_sub_path(ptr %dst_cr)
  call void @cairo_arc(ptr %dst_cr, double %x1, double %y0, double %rb, double -1.5707963267948966, double 0.0)
  call void @cairo_arc(ptr %dst_cr, double %x1, double %y1, double %rb, double 0.0, double 1.5707963267948966)
  call void @cairo_arc(ptr %dst_cr, double %x0, double %y1, double %rb, double 1.5707963267948966, double 3.141592653589793)
  call void @cairo_arc(ptr %dst_cr, double %x0, double %y0, double %rb, double 3.141592653589793, double 4.71238898038469)
  call void @cairo_close_path(ptr %dst_cr)
  call void @cairo_stroke(ptr %dst_cr)
  call void @cairo_restore(ptr %dst_cr)
  br label %done
done:
  ret void
}

define dso_local void @render_clip_push(ptr %cr, i32 %l, i32 %t, i32 %r, i32 %b) minsize optsize {
entry:
  call void @cairo_save(ptr %cr)
  %ld = sitofp i32 %l to double
  %td = sitofp i32 %t to double
  %wi = sub i32 %r, %l
  %hi = sub i32 %b, %t
  %wd = sitofp i32 %wi to double
  %hd = sitofp i32 %hi to double
  call void @cairo_rectangle(ptr %cr, double %ld, double %td, double %wd, double %hd)
  call void @cairo_clip(ptr %cr)
  ret void
}

define dso_local void @render_clip_pop(ptr %cr) minsize optsize {
entry:
  call void @cairo_restore(ptr %cr)
  ret void
}

define dso_local void @render_destroy() minsize optsize {
entry:
  %c = load ptr, ptr @g_cr, align 8
  %hc = icmp ne ptr %c, null
  br i1 %hc, label %d_c, label %chk_s
d_c:
  call void @cairo_destroy(ptr %c)
  store ptr null, ptr @g_cr, align 8
  br label %chk_s
chk_s:
  %s = load ptr, ptr @g_surf, align 8
  %hs = icmp ne ptr %s, null
  br i1 %hs, label %d_s, label %chk_mc
d_s:
  call void @cairo_surface_destroy(ptr %s)
  store ptr null, ptr @g_surf, align 8
  br label %chk_mc
chk_mc:
  %mc = load ptr, ptr @g_meas_cr, align 8
  %hmc = icmp ne ptr %mc, null
  br i1 %hmc, label %d_mc, label %chk_ms
d_mc:
  call void @cairo_destroy(ptr %mc)
  store ptr null, ptr @g_meas_cr, align 8
  br label %chk_ms
chk_ms:
  %ms = load ptr, ptr @g_meas_surf, align 8
  %hms = icmp ne ptr %ms, null
  br i1 %hms, label %d_ms, label %done
d_ms:
  call void @cairo_surface_destroy(ptr %ms)
  store ptr null, ptr @g_meas_surf, align 8
  br label %done
done:
  store i32 0, ptr @g_surf_w, align 4
  store i32 0, ptr @g_surf_h, align 4
  ret void
}

; ============================================================================
; Pango Text Measurement & Drawing
; ============================================================================

define internal ptr @make_pango_font(i32 %font_id, i32 %dpi) minsize optsize {
entry:
  %fd = call ptr @pango_font_description_new()
  call void @pango_font_description_set_family(ptr %fd, ptr @s_font_sans)
  %d_cl = call i32 @lml_iclamp(i32 %dpi, i32 96, i32 384)
  %dd = sitofp i32 %d_cl to double
  %scale = fdiv double %dd, 9.600000e+01
  switch i32 %font_id, label %f0 [
    i32 1, label %f1
    i32 2, label %f2
    i32 3, label %f3
  ]
f0:
  call void @pango_font_description_set_weight(ptr %fd, i32 400)
  %s0 = fmul double 1.350000e+01, %scale
  br label %apply_sz
f1:
  call void @pango_font_description_set_weight(ptr %fd, i32 600)
  %s1 = fmul double 1.350000e+01, %scale
  br label %apply_sz
f2:
  call void @pango_font_description_set_weight(ptr %fd, i32 400)
  %s2 = fmul double 1.150000e+01, %scale
  br label %apply_sz
f3:
  call void @pango_font_description_set_weight(ptr %fd, i32 600)
  %s3 = fmul double 1.900000e+01, %scale
  br label %apply_sz
apply_sz:
  %px = phi double [ %s0, %f0 ], [ %s1, %f1 ], [ %s2, %f2 ], [ %s3, %f3 ]
  %pango_sz = fmul double %px, 1.024000e+03 ; PANGO_SCALE = 1024
  call void @pango_font_description_set_absolute_size(ptr %fd, double %pango_sz)
  ret ptr %fd
}

define dso_local void @render_measure_text(ptr %cr_in, i32 %font_id, i32 %dpi, ptr %wstr, i32 %max_w, ptr %out_w, ptr %out_h) minsize optsize {
entry:
  %u8_stk = alloca [2048 x i8], align 1
  %wlen = call i32 @lml_wstr_len(ptr %wstr)
  %empty = icmp sle i32 %wlen, 0
  br i1 %empty, label %zero, label %prep
zero:
  store i32 0, ptr %out_w, align 4
  store i32 0, ptr %out_h, align 4
  ret void
prep:
  %has_cr = icmp ne ptr %cr_in, null
  br i1 %has_cr, label %use_cr, label %get_mcr
get_mcr:
  %mcr = call ptr @ensure_meas_cr()
  br label %use_cr
use_cr:
  %cr = phi ptr [ %cr_in, %prep ], [ %mcr, %get_mcr ]
  %u8len = call i32 @lml_utf16_to_utf8_buf(ptr %wstr, i32 %wlen, ptr %u8_stk, i32 2048)
  %lay = call ptr @pango_cairo_create_layout(ptr %cr)
  %fd = call ptr @make_pango_font(i32 %font_id, i32 %dpi)
  call void @pango_layout_set_font_description(ptr %lay, ptr %fd)
  call void @pango_layout_set_text(ptr %lay, ptr %u8_stk, i32 %u8len)
  %wrap = icmp sgt i32 %max_w, 0
  br i1 %wrap, label %set_wrap, label %meas
set_wrap:
  %mw_p = mul i32 %max_w, 1024
  call void @pango_layout_set_width(ptr %lay, i32 %mw_p)
  call void @pango_layout_set_wrap(ptr %lay, i32 2) ; PANGO_WRAP_WORD_CHAR
  br label %meas
meas:
  call void @pango_layout_get_pixel_size(ptr %lay, ptr %out_w, ptr %out_h)
  call void @pango_font_description_free(ptr %fd)
  call void @g_object_unref(ptr %lay)
  ret void
}

define dso_local void @render_draw_text(ptr %cr, i32 %font_id, i32 %dpi, ptr %wstr, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb, i32 %flags) minsize optsize {
entry:
  %u8_stk = alloca [2048 x i8], align 1
  %pw = alloca i32, align 4
  %ph = alloca i32, align 4
  %wlen = call i32 @lml_wstr_len(ptr %wstr)
  %ok0 = icmp ne ptr %cr, null
  %ok1 = icmp sgt i32 %wlen, 0
  %ok2 = icmp sgt i32 %r, %l
  %ok3 = icmp sgt i32 %b, %t
  %a1 = and i1 %ok0, %ok1
  %a2 = and i1 %ok2, %ok3
  %ok = and i1 %a1, %a2
  br i1 %ok, label %draw, label %done
draw:
  %surf = load ptr, ptr @g_surf, align 8
  %hs = icmp ne ptr %surf, null
  br i1 %hs, label %mark_d, label %mk_lay
mark_d:
  call void @cairo_surface_mark_dirty(ptr %surf)
  br label %mk_lay
mk_lay:
  %u8len = call i32 @lml_utf16_to_utf8_buf(ptr %wstr, i32 %wlen, ptr %u8_stk, i32 2048)
  %lay = call ptr @pango_cairo_create_layout(ptr %cr)
  %fd = call ptr @make_pango_font(i32 %font_id, i32 %dpi)
  call void @pango_layout_set_font_description(ptr %lay, ptr %fd)
  call void @pango_layout_set_text(ptr %lay, ptr %u8_stk, i32 %u8len)

  %box_w = sub i32 %r, %l
  %box_h = sub i32 %b, %t
  %bw_p = mul i32 %box_w, 1024

  ; DT_END_ELLIPSIS = 32768
  %f_ell = and i32 %flags, 32768
  %has_ell = icmp ne i32 %f_ell, 0
  br i1 %has_ell, label %do_ell, label %chk_wb
do_ell:
  call void @pango_layout_set_width(ptr %lay, i32 %bw_p)
  call void @pango_layout_set_ellipsize(ptr %lay, i32 3) ; PANGO_ELLIPSIZE_END
  br label %chk_ctr
chk_wb:
  ; DT_WORDBREAK = 16
  %f_wb = and i32 %flags, 16
  %has_wb = icmp ne i32 %f_wb, 0
  br i1 %has_wb, label %do_wb, label %chk_ctr
do_wb:
  call void @pango_layout_set_width(ptr %lay, i32 %bw_p)
  call void @pango_layout_set_wrap(ptr %lay, i32 2)
  br label %chk_ctr
chk_ctr:
  ; DT_CENTER = 1
  %f_ctr = and i32 %flags, 1
  %has_ctr = icmp ne i32 %f_ctr, 0
  br i1 %has_ctr, label %do_ctr, label %pos_y
do_ctr:
  call void @pango_layout_set_width(ptr %lay, i32 %bw_p)
  call void @pango_layout_set_alignment(ptr %lay, i32 1) ; PANGO_ALIGN_CENTER
  br label %pos_y
pos_y:
  store i32 0, ptr %pw, align 4
  store i32 0, ptr %ph, align 4
  call void @pango_layout_get_pixel_size(ptr %lay, ptr %pw, ptr %ph)
  %phv = load i32, ptr %ph, align 4
  ; DT_VCENTER = 4
  %f_vc = and i32 %flags, 4
  %has_vc = icmp ne i32 %f_vc, 0
  %dy0 = sub i32 %box_h, %phv
  %dy1 = sdiv i32 %dy0, 2
  %dy = select i1 %has_vc, i32 %dy1, i32 0
  %yi = add i32 %t, %dy

  call void @cairo_save(ptr %cr)
  %ld = sitofp i32 %l to double
  %td = sitofp i32 %t to double
  %wd = sitofp i32 %box_w to double
  %hd = sitofp i32 %box_h to double
  call void @cairo_rectangle(ptr %cr, double %ld, double %td, double %wd, double %hd)
  call void @cairo_clip(ptr %cr)

  %r8 = lshr i32 %rgb, 16
  %rv = and i32 %r8, 255
  %g8 = lshr i32 %rgb, 8
  %gv = and i32 %g8, 255
  %bv = and i32 %rgb, 255
  %rd0 = sitofp i32 %rv to double
  %gd0 = sitofp i32 %gv to double
  %bd0 = sitofp i32 %bv to double
  %rd = fdiv double %rd0, 2.550000e+02
  %gd = fdiv double %gd0, 2.550000e+02
  %bd = fdiv double %bd0, 2.550000e+02
  call void @cairo_set_source_rgb(ptr %cr, double %rd, double %gd, double %bd)
  %yd = sitofp i32 %yi to double
  call void @cairo_move_to(ptr %cr, double %ld, double %yd)
  call void @pango_cairo_show_layout(ptr %cr, ptr %lay)
  call void @cairo_restore(ptr %cr)

  call void @pango_font_description_free(ptr %fd)
  call void @g_object_unref(ptr %lay)
  br i1 %hs, label %do_flush, label %done
do_flush:
  call void @cairo_surface_flush(ptr %surf)
  br label %done
done:
  ret void
}

; ============================================================================
; Crisp Vector Icon Glyphs (replacing Windows Segoe Fluent Icons)
; Supported codepoints:
;   59585 (0xE8C1) Translate    59155 (0xE713) Settings     59153 (0xE711) Close
;   59149 (0xE70D) ChevronDown  59150 (0xE70E) ChevronUp    59592 (0xE8C8) Copy
;   59563 (0xE8AB) Replace      59169 (0xE721) Search       59198 (0xE73E) Check
; ============================================================================

define dso_local void @render_draw_glyph(ptr %cr, i32 %font_id, i32 %dpi, i16 %cp, i32 %l, i32 %t, i32 %r, i32 %b, i32 %rgb) minsize optsize {
entry:
  %ok0 = icmp ne ptr %cr, null
  %ok1 = icmp ne i16 %cp, 0
  %ok = and i1 %ok0, %ok1
  br i1 %ok, label %prep, label %done

prep:
  %surf = load ptr, ptr @g_surf, align 8
  %hs = icmp ne ptr %surf, null
  br i1 %hs, label %mk_d, label %setup
mk_d:
  call void @cairo_surface_mark_dirty(ptr %surf)
  br label %setup

setup:
  call void @cairo_save(ptr %cr)
  %r8 = lshr i32 %rgb, 16
  %rv = and i32 %r8, 255
  %g8 = lshr i32 %rgb, 8
  %gv = and i32 %g8, 255
  %bv = and i32 %rgb, 255
  %rd0 = sitofp i32 %rv to double
  %gd0 = sitofp i32 %gv to double
  %bd0 = sitofp i32 %bv to double
  %rd = fdiv double %rd0, 2.550000e+02
  %gd = fdiv double %gd0, 2.550000e+02
  %bd = fdiv double %bd0, 2.550000e+02
  call void @cairo_set_source_rgb(ptr %cr, double %rd, double %gd, double %bd)
  call void @cairo_set_line_cap(ptr %cr, i32 1)  ; CAIRO_LINE_CAP_ROUND
  call void @cairo_set_line_join(ptr %cr, i32 1) ; CAIRO_LINE_JOIN_ROUND

  %ld = sitofp i32 %l to double
  %td = sitofp i32 %t to double
  %rd_x = sitofp i32 %r to double
  %bd_y = sitofp i32 %b to double
  %cx0 = fadd double %ld, %rd_x
  %cy0 = fadd double %td, %bd_y
  %cx = fmul double %cx0, 5.000000e-01
  %cy = fmul double %cy0, 5.000000e-01

  %d_cl = call i32 @lml_iclamp(i32 %dpi, i32 96, i32 384)
  %dd = sitofp i32 %d_cl to double
  %sc = fdiv double %dd, 9.600000e+01
  %lw = fmul double 1.600000e+00, %sc
  call void @cairo_set_line_width(ptr %cr, double %lw)

  switch i16 %cp, label %finish [
    i16 59153, label %g_close
    i16 59155, label %g_settings
    i16 59149, label %g_chev_dn
    i16 59150, label %g_chev_up
    i16 59592, label %g_copy
    i16 59563, label %g_replace
    i16 59169, label %g_search
    i16 59198, label %g_check
    i16 59585, label %g_translate
  ]

g_close:
  %d5 = fmul double 5.0, %sc
  %cl1 = fsub double %cx, %d5
  %cr1 = fadd double %cx, %d5
  %ct1 = fsub double %cy, %d5
  %cb1 = fadd double %cy, %d5
  call void @cairo_move_to(ptr %cr, double %cl1, double %ct1)
  call void @cairo_line_to(ptr %cr, double %cr1, double %cb1)
  call void @cairo_move_to(ptr %cr, double %cr1, double %ct1)
  call void @cairo_line_to(ptr %cr, double %cl1, double %cb1)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_chev_dn:
  %cd_x = fmul double 4.0, %sc
  %cd_y = fmul double 2.0, %sc
  %cd_l = fsub double %cx, %cd_x
  %cd_r = fadd double %cx, %cd_x
  %cd_t = fsub double %cy, %cd_y
  %cd_b = fadd double %cy, %cd_y
  call void @cairo_move_to(ptr %cr, double %cd_l, double %cd_t)
  call void @cairo_line_to(ptr %cr, double %cx, double %cd_b)
  call void @cairo_line_to(ptr %cr, double %cd_r, double %cd_t)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_chev_up:
  %cu_x = fmul double 4.0, %sc
  %cu_y = fmul double 2.0, %sc
  %cu_l = fsub double %cx, %cu_x
  %cu_r = fadd double %cx, %cu_x
  %cu_t = fsub double %cy, %cu_y
  %cu_b = fadd double %cy, %cu_y
  call void @cairo_move_to(ptr %cr, double %cu_l, double %cu_b)
  call void @cairo_line_to(ptr %cr, double %cx, double %cu_t)
  call void @cairo_line_to(ptr %cr, double %cu_r, double %cu_b)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_check:
  %ck_x1 = fmul double 4.5, %sc
  %ck_x2 = fmul double 1.0, %sc
  %ck_x3 = fmul double 5.0, %sc
  %ck_y1 = fmul double 0.5, %sc
  %ck_y2 = fmul double 3.5, %sc
  %ck_y3 = fmul double 3.5, %sc
  %ck_p1x = fsub double %cx, %ck_x1
  %ck_p1y = fadd double %cy, %ck_y1
  %ck_p2x = fsub double %cx, %ck_x2
  %ck_p2y = fadd double %cy, %ck_y2
  %ck_p3x = fadd double %cx, %ck_x3
  %ck_p3y = fsub double %cy, %ck_y3
  call void @cairo_move_to(ptr %cr, double %ck_p1x, double %ck_p1y)
  call void @cairo_line_to(ptr %cr, double %ck_p2x, double %ck_p2y)
  call void @cairo_line_to(ptr %cr, double %ck_p3x, double %ck_p3y)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_search:
  %sr_off = fmul double 1.5, %sc
  %sr_rad = fmul double 4.2, %sc
  %sr_cx = fsub double %cx, %sr_off
  %sr_cy = fsub double %cy, %sr_off
  call void @cairo_new_sub_path(ptr %cr)
  call void @cairo_arc(ptr %cr, double %sr_cx, double %sr_cy, double %sr_rad, double 0.0, double 6.283185307179586)
  %sr_d1 = fmul double 3.0, %sc
  %sr_d2 = fmul double 5.8, %sc
  %sr_x1 = fadd double %sr_cx, %sr_d1
  %sr_y1 = fadd double %sr_cy, %sr_d1
  %sr_x2 = fadd double %cx, %sr_d2
  %sr_y2 = fadd double %cy, %sr_d2
  call void @cairo_move_to(ptr %cr, double %sr_x1, double %sr_y1)
  call void @cairo_line_to(ptr %cr, double %sr_x2, double %sr_y2)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_settings:
  ; Gear: center ring + 8 radial teeth
  %gr_in = fmul double 2.6, %sc
  %gr_out = fmul double 5.2, %sc
  %gr_t = fmul double 6.8, %sc
  call void @cairo_new_sub_path(ptr %cr)
  call void @cairo_arc(ptr %cr, double %cx, double %cy, double %gr_in, double 0.0, double 6.283185307179586)
  call void @cairo_new_sub_path(ptr %cr)
  call void @cairo_arc(ptr %cr, double %cx, double %cy, double %gr_out, double 0.0, double 6.283185307179586)
  ; Cardinal teeth (N, S, E, W)
  %g_ny1 = fsub double %cy, %gr_out
  %g_ny2 = fsub double %cy, %gr_t
  %g_sy1 = fadd double %cy, %gr_out
  %g_sy2 = fadd double %cy, %gr_t
  %g_wx1 = fsub double %cx, %gr_out
  %g_wx2 = fsub double %cx, %gr_t
  %g_ex1 = fadd double %cx, %gr_out
  %g_ex2 = fadd double %cx, %gr_t
  call void @cairo_move_to(ptr %cr, double %cx, double %g_ny1)
  call void @cairo_line_to(ptr %cr, double %cx, double %g_ny2)
  call void @cairo_move_to(ptr %cr, double %cx, double %g_sy1)
  call void @cairo_line_to(ptr %cr, double %cx, double %g_sy2)
  call void @cairo_move_to(ptr %cr, double %g_wx1, double %cy)
  call void @cairo_line_to(ptr %cr, double %g_wx2, double %cy)
  call void @cairo_move_to(ptr %cr, double %g_ex1, double %cy)
  call void @cairo_line_to(ptr %cr, double %g_ex2, double %cy)
  ; Diagonal teeth (NE, NW, SE, SW)
  %gd1 = fmul double 3.7, %sc
  %gd2 = fmul double 4.9, %sc
  %dx_p1 = fadd double %cx, %gd1
  %dx_p2 = fadd double %cx, %gd2
  %dx_m1 = fsub double %cx, %gd1
  %dx_m2 = fsub double %cx, %gd2
  %dy_p1 = fadd double %cy, %gd1
  %dy_p2 = fadd double %cy, %gd2
  %dy_m1 = fsub double %cy, %gd1
  %dy_m2 = fsub double %cy, %gd2
  call void @cairo_move_to(ptr %cr, double %dx_p1, double %dy_m1)
  call void @cairo_line_to(ptr %cr, double %dx_p2, double %dy_m2)
  call void @cairo_move_to(ptr %cr, double %dx_m1, double %dy_m1)
  call void @cairo_line_to(ptr %cr, double %dx_m2, double %dy_m2)
  call void @cairo_move_to(ptr %cr, double %dx_p1, double %dy_p1)
  call void @cairo_line_to(ptr %cr, double %dx_p2, double %dy_p2)
  call void @cairo_move_to(ptr %cr, double %dx_m1, double %dy_p1)
  call void @cairo_line_to(ptr %cr, double %dx_m2, double %dy_p2)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_copy:
  ; Two overlapping rounded document rects
  %cp_w = fmul double 8.0, %sc
  %cp_h = fmul double 10.0, %sc
  %cp_dx = fmul double 2.5, %sc
  %cp_dy = fmul double 3.5, %sc
  ; Front rect (offset down-right)
  %cp_fx = fsub double %cx, %cp_dx
  %cp_fy = fsub double %cy, %cp_dy
  call void @cairo_rectangle(ptr %cr, double %cp_fx, double %cp_fy, double %cp_w, double %cp_h)
  ; Back sheet L-corner (top-left)
  %cp_bx = fsub double %cp_fx, %cp_dx
  %cp_by = fsub double %cp_fy, %cp_dx
  %cp_bxr = fadd double %cp_bx, %cp_w
  %cp_byb = fadd double %cp_by, %cp_h
  %cp_stop_x = fsub double %cp_bxr, %cp_dx
  %cp_stop_y = fsub double %cp_byb, %cp_dx
  call void @cairo_move_to(ptr %cr, double %cp_bx, double %cp_stop_y)
  call void @cairo_line_to(ptr %cr, double %cp_bx, double %cp_by)
  call void @cairo_line_to(ptr %cr, double %cp_stop_x, double %cp_by)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_replace:
  ; Swap / replace horizontal arrows (top right-arrow, bottom left-arrow)
  %rp_x = fmul double 5.5, %sc
  %rp_y = fmul double 3.0, %sc
  %rp_a = fmul double 2.5, %sc
  %rp_l = fsub double %cx, %rp_x
  %rp_r = fadd double %cx, %rp_x
  %rp_yt = fsub double %cy, %rp_y
  %rp_yb = fadd double %cy, %rp_y
  ; Top arrow ->
  call void @cairo_move_to(ptr %cr, double %rp_l, double %rp_yt)
  call void @cairo_line_to(ptr %cr, double %rp_r, double %rp_yt)
  %rp_r_in = fsub double %rp_r, %rp_a
  %rp_yt_u = fsub double %rp_yt, %rp_a
  %rp_yt_d = fadd double %rp_yt, %rp_a
  call void @cairo_move_to(ptr %cr, double %rp_r_in, double %rp_yt_u)
  call void @cairo_line_to(ptr %cr, double %rp_r, double %rp_yt)
  call void @cairo_line_to(ptr %cr, double %rp_r_in, double %rp_yt_d)
  ; Bottom arrow <-
  call void @cairo_move_to(ptr %cr, double %rp_r, double %rp_yb)
  call void @cairo_line_to(ptr %cr, double %rp_l, double %rp_yb)
  %rp_l_in = fadd double %rp_l, %rp_a
  %rp_yb_u = fsub double %rp_yb, %rp_a
  %rp_yb_d = fadd double %rp_yb, %rp_a
  call void @cairo_move_to(ptr %cr, double %rp_l_in, double %rp_yb_u)
  call void @cairo_line_to(ptr %cr, double %rp_l, double %rp_yb)
  call void @cairo_line_to(ptr %cr, double %rp_l_in, double %rp_yb_d)
  call void @cairo_stroke(ptr %cr)
  br label %finish

g_translate:
  ; Stylized 'A' + horizontal bar (clean translation icon)
  %tr_x1 = fmul double 6.0, %sc
  %tr_x2 = fmul double 1.5, %sc
  %tr_x3 = fmul double 3.2, %sc
  %tr_y1 = fmul double 5.0, %sc
  %tr_y2 = fmul double 1.5, %sc
  %tr_ax = fsub double %cx, %tr_x3
  %tr_al = fsub double %cx, %tr_x1
  %tr_ar = fsub double %cx, %tr_x2
  %tr_at = fsub double %cy, %tr_y1
  %tr_ab = fadd double %cy, %tr_y1
  %tr_am = fadd double %cy, %tr_y2
  ; Letter A on left
  call void @cairo_move_to(ptr %cr, double %tr_al, double %tr_ab)
  call void @cairo_line_to(ptr %cr, double %tr_ax, double %tr_at)
  call void @cairo_line_to(ptr %cr, double %tr_ar, double %tr_ab)
  %tr_ml = fsub double %tr_ax, %tr_x2
  %tr_mr = fadd double %tr_ax, %tr_x2
  call void @cairo_move_to(ptr %cr, double %tr_ml, double %tr_am)
  call void @cairo_line_to(ptr %cr, double %tr_mr, double %tr_am)
  ; Character strokes on right (文-like minimal glyph)
  %tr_rl = fadd double %cx, %tr_x2
  %tr_rr = fadd double %cx, %tr_x1
  %tr_rm = fadd double %cx, %tr_x3
  %tr_rt = fsub double %cy, %tr_y2
  call void @cairo_move_to(ptr %cr, double %tr_rl, double %tr_rt)
  call void @cairo_line_to(ptr %cr, double %tr_rr, double %tr_rt)
  call void @cairo_move_to(ptr %cr, double %tr_rm, double %tr_at)
  call void @cairo_line_to(ptr %cr, double %tr_rm, double %tr_rt)
  call void @cairo_move_to(ptr %cr, double %tr_rr, double %tr_rt)
  call void @cairo_line_to(ptr %cr, double %tr_rl, double %tr_ab)
  call void @cairo_move_to(ptr %cr, double %tr_rl, double %tr_rt)
  call void @cairo_line_to(ptr %cr, double %tr_rr, double %tr_ab)
  call void @cairo_stroke(ptr %cr)
  br label %finish

finish:
  call void @cairo_restore(ptr %cr)
  br i1 %hs, label %fl, label %done
fl:
  call void @cairo_surface_flush(ptr %surf)
  br label %done
done:
  ret void
}
