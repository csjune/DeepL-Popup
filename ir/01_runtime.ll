; 01_runtime.ll -- Zero-CRT runtime primitives, heap allocator, growable ByteBuf,
; math helpers, UTF-8 / UTF-16 string utilities, and shared ABI types.

target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-windows-msvc"

; ============================================================================
; Shared types (verified against Windows SDK 10.0.26100.0)
; ============================================================================

%struct.Rect = type { i32, i32, i32, i32 }
%struct.Point = type { i32, i32 }
%struct.RectF = type { float, float, float, float }
%struct.WorkArea = type { i32, i32, i32, i32, float }
%struct.PopupAnchor = type { i32, i32, %struct.WorkArea }
%struct.ByteBuf = type { ptr, i32, i32 } ; data, len, cap

; MSVC floating-point sentinel required when linking without CRT
@_fltused = dso_local global i32 0, align 4

; Keep runtime builtins alive through LTO so x86-64 codegen can reference them
@llvm.compiler.used = appending global [4 x ptr] [ptr @_fltused, ptr @memset, ptr @memcpy, ptr @memmove], section "llvm.metadata"

; Standard Win64 stack probe (__chkstk) for stack frames >= 4 KB
module asm ".text"
module asm ".globl __chkstk"
module asm "__chkstk:"
module asm "  pushq %rcx"
module asm "  pushq %rax"
module asm "  cmpq $0x1000, %rax"
module asm "  leaq 24(%rsp), %rcx"
module asm "  jb .Ldp_chkstk_done"
module asm ".Ldp_chkstk_loop:"
module asm "  subq $0x1000, %rcx"
module asm "  testq %rcx, (%rcx)"
module asm "  subq $0x1000, %rax"
module asm "  cmpq $0x1000, %rax"
module asm "  ja .Ldp_chkstk_loop"
module asm ".Ldp_chkstk_done:"
module asm "  subq %rax, %rcx"
module asm "  testq %rcx, (%rcx)"
module asm "  popq %rax"
module asm "  popq %rcx"
module asm "  retq"

; ============================================================================
; Win32 kernel32 / user32 external declarations
; ============================================================================

declare dllimport ptr @GetProcessHeap()
declare dllimport ptr @HeapAlloc(ptr, i32, i64)
declare dllimport ptr @HeapReAlloc(ptr, i32, ptr, i64)
declare dllimport i32 @HeapFree(ptr, i32, ptr)
declare dllimport i32 @MultiByteToWideChar(i32, i32, ptr, i32, ptr, i32)
declare dllimport i32 @WideCharToMultiByte(i32, i32, ptr, i32, ptr, i32, ptr, ptr)
declare dllimport i32 @CharLowerBuffW(ptr, i32)

; ============================================================================
; Zero-CRT memory primitives (no-builtins prevents recursive self-calls)
; ============================================================================

define dso_local ptr @memset(ptr %dst, i32 %val, i64 %len) #0 {
entry:
  %b = trunc i32 %val to i8
  %empty = icmp eq i64 %len, 0
  br i1 %empty, label %done, label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %p = getelementptr i8, ptr %dst, i64 %i
  store i8 %b, ptr %p, align 1
  %next = add nuw i64 %i, 1
  %cont = icmp ult i64 %next, %len
  br i1 %cont, label %loop, label %done
done:
  ret ptr %dst
}

define dso_local ptr @memcpy(ptr %dst, ptr %src, i64 %len) #0 {
entry:
  %empty = icmp eq i64 %len, 0
  br i1 %empty, label %done, label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %sp = getelementptr i8, ptr %src, i64 %i
  %dp = getelementptr i8, ptr %dst, i64 %i
  %v = load i8, ptr %sp, align 1
  store i8 %v, ptr %dp, align 1
  %next = add nuw i64 %i, 1
  %cont = icmp ult i64 %next, %len
  br i1 %cont, label %loop, label %done
done:
  ret ptr %dst
}

define dso_local ptr @memmove(ptr %dst, ptr %src, i64 %len) #0 {
entry:
  %empty = icmp eq i64 %len, 0
  br i1 %empty, label %done, label %check
check:
  %di = ptrtoint ptr %dst to i64
  %si = ptrtoint ptr %src to i64
  %fwd = icmp ule i64 %di, %si
  br i1 %fwd, label %loop_fwd, label %loop_bwd
loop_fwd:
  %i = phi i64 [ 0, %check ], [ %inext, %loop_fwd ]
  %sp = getelementptr i8, ptr %src, i64 %i
  %dp = getelementptr i8, ptr %dst, i64 %i
  %v = load i8, ptr %sp, align 1
  store i8 %v, ptr %dp, align 1
  %inext = add nuw i64 %i, 1
  %fcont = icmp ult i64 %inext, %len
  br i1 %fcont, label %loop_fwd, label %done
loop_bwd:
  %j = phi i64 [ %len, %check ], [ %jprev, %loop_bwd ]
  %jprev = sub i64 %j, 1
  %sp2 = getelementptr i8, ptr %src, i64 %jprev
  %dp2 = getelementptr i8, ptr %dst, i64 %jprev
  %v2 = load i8, ptr %sp2, align 1
  store i8 %v2, ptr %dp2, align 1
  %bcont = icmp ugt i64 %jprev, 0
  br i1 %bcont, label %loop_bwd, label %done
done:
  ret ptr %dst
}

; ============================================================================
; Heap allocator helpers
; ============================================================================

define dso_local ptr @dp_alloc_zero(i64 %bytes) minsize optsize {
entry:
  %heap = call ptr @GetProcessHeap()
  %sz = select i1 false, i64 1, i64 %bytes
  %is_z = icmp eq i64 %sz, 0
  %alloc_sz = select i1 %is_z, i64 1, i64 %sz
  %p = call ptr @HeapAlloc(ptr %heap, i32 8, i64 %alloc_sz) ; HEAP_ZERO_MEMORY = 8
  ret ptr %p
}

define dso_local ptr @dp_realloc(ptr %old, i64 %bytes) minsize optsize {
entry:
  %is_null = icmp eq ptr %old, null
  br i1 %is_null, label %fresh, label %grow
fresh:
  %p0 = call ptr @dp_alloc_zero(i64 %bytes)
  ret ptr %p0
grow:
  %heap = call ptr @GetProcessHeap()
  %p1 = call ptr @HeapReAlloc(ptr %heap, i32 8, ptr %old, i64 %bytes)
  ret ptr %p1
}

define dso_local void @dp_free(ptr %p) minsize optsize {
entry:
  %is_null = icmp eq ptr %p, null
  br i1 %is_null, label %done, label %do_free
do_free:
  %heap = call ptr @GetProcessHeap()
  %ok = call i32 @HeapFree(ptr %heap, i32 0, ptr %p)
  br label %done
done:
  ret void
}

; ============================================================================
; Growable ByteBuf helpers
; ============================================================================

define dso_local void @buf_init(ptr %buf) minsize optsize {
  %p0 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p1 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %p2 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 2
  store ptr null, ptr %p0, align 8
  store i32 0, ptr %p1, align 4
  store i32 0, ptr %p2, align 4
  ret void
}

define dso_local void @buf_free(ptr %buf) minsize optsize {
  %p0 = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %data = load ptr, ptr %p0, align 8
  call void @dp_free(ptr %data)
  call void @buf_init(ptr %buf)
  ret void
}

define dso_local i32 @buf_reserve(ptr %buf, i32 %additional) minsize optsize {
entry:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %p_cap = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 2
  %len = load i32, ptr %p_len, align 4
  %cap = load i32, ptr %p_cap, align 4
  %len64 = sext i32 %len to i64
  %add64 = sext i32 %additional to i64
  %need64 = add i64 %len64, %add64
  %need1 = add i64 %need64, 1 ; always leave space for NUL
  %cap64 = sext i32 %cap to i64
  %fits = icmp sle i64 %need1, %cap64
  br i1 %fits, label %ok, label %grow
grow:
  %too_big = icmp sgt i64 %need1, 67108864 ; 64 MB safety cap
  br i1 %too_big, label %fail, label %calc_cap
calc_cap:
  %dbl = mul i64 %cap64, 2
  %min_cap = icmp slt i64 %dbl, 256
  %c1 = select i1 %min_cap, i64 256, i64 %dbl
  %enough = icmp sge i64 %c1, %need1
  %new_cap64 = select i1 %enough, i64 %c1, i64 %need1
  %old = load ptr, ptr %p_data, align 8
  %new_ptr = call ptr @dp_realloc(ptr %old, i64 %new_cap64)
  %is_null = icmp eq ptr %new_ptr, null
  br i1 %is_null, label %fail, label %store_new
store_new:
  store ptr %new_ptr, ptr %p_data, align 8
  %new_cap = trunc i64 %new_cap64 to i32
  store i32 %new_cap, ptr %p_cap, align 4
  br label %ok
ok:
  ret i32 1
fail:
  ret i32 0
}

define dso_local i32 @buf_push_u8(ptr %buf, i8 %b) minsize optsize {
entry:
  %ok = call i32 @buf_reserve(ptr %buf, i32 1)
  %is_ok = icmp ne i32 %ok, 0
  br i1 %is_ok, label %write, label %fail
write:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %len = load i32, ptr %p_len, align 4
  %idx = sext i32 %len to i64
  %dst = getelementptr i8, ptr %data, i64 %idx
  store i8 %b, ptr %dst, align 1
  %next = add i32 %len, 1
  store i32 %next, ptr %p_len, align 4
  %nul_idx = sext i32 %next to i64
  %nul_p = getelementptr i8, ptr %data, i64 %nul_idx
  store i8 0, ptr %nul_p, align 1
  ret i32 1
fail:
  ret i32 0
}

define dso_local i32 @buf_push_bytes(ptr %buf, ptr %src, i32 %n) minsize optsize {
entry:
  %empty = icmp sle i32 %n, 0
  br i1 %empty, label %ok, label %reserve
reserve:
  %ok_r = call i32 @buf_reserve(ptr %buf, i32 %n)
  %is_ok = icmp ne i32 %ok_r, 0
  br i1 %is_ok, label %copy, label %fail
copy:
  %p_data = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 0
  %p_len = getelementptr %struct.ByteBuf, ptr %buf, i32 0, i32 1
  %data = load ptr, ptr %p_data, align 8
  %len = load i32, ptr %p_len, align 4
  %idx = sext i32 %len to i64
  %dst = getelementptr i8, ptr %data, i64 %idx
  %n64 = sext i32 %n to i64
  %c = call ptr @memcpy(ptr %dst, ptr %src, i64 %n64)
  %next = add i32 %len, %n
  store i32 %next, ptr %p_len, align 4
  %nul_idx = sext i32 %next to i64
  %nul_p = getelementptr i8, ptr %data, i64 %nul_idx
  store i8 0, ptr %nul_p, align 1
  br label %ok
ok:
  ret i32 1
fail:
  ret i32 0
}

define dso_local i32 @buf_push_cstr(ptr %buf, ptr %s) minsize optsize {
entry:
  %n = call i32 @str_len(ptr %s)
  %r = call i32 @buf_push_bytes(ptr %buf, ptr %s, i32 %n)
  ret i32 %r
}

define dso_local i32 @buf_push_u32_dec(ptr %buf, i32 %v) minsize optsize {
entry:
  %tmp = alloca [16 x i8], align 1
  %is_z = icmp eq i32 %v, 0
  br i1 %is_z, label %zero, label %loop
zero:
  %r0 = call i32 @buf_push_u8(ptr %buf, i8 48)
  ret i32 %r0
loop:
  %cur = phi i32 [ %v, %entry ], [ %q, %loop ]
  %cnt = phi i32 [ 0, %entry ], [ %cnt1, %loop ]
  %q = udiv i32 %cur, 10
  %rem = urem i32 %cur, 10
  %ch = add i32 %rem, 48
  %ch8 = trunc i32 %ch to i8
  %idx = sext i32 %cnt to i64
  %p = getelementptr i8, ptr %tmp, i64 %idx
  store i8 %ch8, ptr %p, align 1
  %cnt1 = add i32 %cnt, 1
  %more = icmp ne i32 %q, 0
  br i1 %more, label %loop, label %emit
emit:
  %j = phi i32 [ %cnt1, %loop ], [ %jprev, %emit_next ]
  %jprev = sub i32 %j, 1
  %jidx = sext i32 %jprev to i64
  %jp = getelementptr i8, ptr %tmp, i64 %jidx
  %b = load i8, ptr %jp, align 1
  %ok = call i32 @buf_push_u8(ptr %buf, i8 %b)
  %ok_i = icmp ne i32 %ok, 0
  br i1 %ok_i, label %emit_next, label %fail
emit_next:
  %more2 = icmp sgt i32 %jprev, 0
  br i1 %more2, label %emit, label %done
done:
  ret i32 1
fail:
  ret i32 0
}

; ============================================================================
; Math & geometry helpers
; ============================================================================

define dso_local float @dp_fmin(float %a, float %b) minsize optsize {
  %lt = fcmp olt float %a, %b
  %r = select i1 %lt, float %a, float %b
  ret float %r
}

define dso_local float @dp_fmax(float %a, float %b) minsize optsize {
  %gt = fcmp ogt float %a, %b
  %r = select i1 %gt, float %a, float %b
  ret float %r
}

define dso_local float @dp_fclamp(float %v, float %lo, float %hi) minsize optsize {
  %a = call float @dp_fmax(float %v, float %lo)
  %b = call float @dp_fmin(float %a, float %hi)
  ret float %b
}

define dso_local i32 @dp_iclamp(i32 %v, i32 %lo, i32 %hi) minsize optsize {
  %lt = icmp slt i32 %v, %lo
  %a = select i1 %lt, i32 %lo, i32 %v
  %gt = icmp sgt i32 %a, %hi
  %b = select i1 %gt, i32 %hi, i32 %a
  ret i32 %b
}

define dso_local i32 @dp_floor_i32(float %x) minsize optsize {
  %ti = fptosi float %x to i32
  %tf = sitofp i32 %ti to float
  %gt = fcmp ogt float %tf, %x
  %adj = select i1 %gt, i32 -1, i32 0
  %r = add i32 %ti, %adj
  ret i32 %r
}

define dso_local i32 @dp_ceil_i32(float %x) minsize optsize {
  %ti = fptosi float %x to i32
  %tf = sitofp i32 %ti to float
  %lt = fcmp olt float %tf, %x
  %adj = select i1 %lt, i32 1, i32 0
  %r = add i32 %ti, %adj
  ret i32 %r
}

define dso_local i32 @dp_round_i32(float %x) minsize optsize {
  %neg = fcmp olt float %x, 0.0
  %half = select i1 %neg, float -5.000000e-01, float 5.000000e-01
  %s = fadd float %x, %half
  %r = fptosi float %s to i32
  ret i32 %r
}

define dso_local i64 @dp_pack_point(i32 %x, i32 %y) minsize optsize {
  %x64 = zext i32 %x to i64
  %y64 = zext i32 %y to i64
  %ysh = shl i64 %y64, 32
  %r = or i64 %x64, %ysh
  ret i64 %r
}

; ============================================================================
; UTF-8 / ASCII string helpers
; ============================================================================

define dso_local i8 @ascii_lower(i8 %c) minsize optsize {
  %ge = icmp uge i8 %c, 65
  %le = icmp ule i8 %c, 90
  %is_up = and i1 %ge, %le
  %lo = add i8 %c, 32
  %r = select i1 %is_up, i8 %lo, i8 %c
  ret i8 %r
}

define dso_local i32 @str_len(ptr %s) minsize optsize {
entry:
  %is_null = icmp eq ptr %s, null
  br i1 %is_null, label %zero, label %loop
zero:
  ret i32 0
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %idx = zext i32 %i to i64
  %p = getelementptr i8, ptr %s, i64 %idx
  %c = load i8, ptr %p, align 1
  %end = icmp eq i8 %c, 0
  %next = add i32 %i, 1
  br i1 %end, label %done, label %loop
done:
  ret i32 %i
}

define dso_local i32 @str_eq(ptr %a, ptr %b) minsize optsize {
entry:
  %an = icmp eq ptr %a, null
  %bn = icmp eq ptr %b, null
  %both = and i1 %an, %bn
  br i1 %both, label %ret1, label %chk
chk:
  %either = or i1 %an, %bn
  br i1 %either, label %ret0, label %loop
loop:
  %i = phi i64 [ 0, %chk ], [ %next, %cont ]
  %pa = getelementptr i8, ptr %a, i64 %i
  %pb = getelementptr i8, ptr %b, i64 %i
  %ca = load i8, ptr %pa, align 1
  %cb = load i8, ptr %pb, align 1
  %same = icmp eq i8 %ca, %cb
  br i1 %same, label %chk_end, label %ret0
chk_end:
  %end = icmp eq i8 %ca, 0
  br i1 %end, label %ret1, label %cont
cont:
  %next = add nuw i64 %i, 1
  br label %loop
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @str_eq_icase(ptr %a, ptr %b) minsize optsize {
entry:
  %an = icmp eq ptr %a, null
  %bn = icmp eq ptr %b, null
  %both = and i1 %an, %bn
  br i1 %both, label %ret1, label %chk
chk:
  %either = or i1 %an, %bn
  br i1 %either, label %ret0, label %loop
loop:
  %i = phi i64 [ 0, %chk ], [ %next, %cont ]
  %pa = getelementptr i8, ptr %a, i64 %i
  %pb = getelementptr i8, ptr %b, i64 %i
  %ca0 = load i8, ptr %pa, align 1
  %cb0 = load i8, ptr %pb, align 1
  %ca = call i8 @ascii_lower(i8 %ca0)
  %cb = call i8 @ascii_lower(i8 %cb0)
  %same = icmp eq i8 %ca, %cb
  br i1 %same, label %chk_end, label %ret0
chk_end:
  %end = icmp eq i8 %ca, 0
  br i1 %end, label %ret1, label %cont
cont:
  %next = add nuw i64 %i, 1
  br label %loop
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @str_cmp_icase(ptr %a, ptr %b) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %next, %cont ]
  %pa = getelementptr i8, ptr %a, i64 %i
  %pb = getelementptr i8, ptr %b, i64 %i
  %ca0 = load i8, ptr %pa, align 1
  %cb0 = load i8, ptr %pb, align 1
  %ca = call i8 @ascii_lower(i8 %ca0)
  %cb = call i8 @ascii_lower(i8 %cb0)
  %same = icmp eq i8 %ca, %cb
  br i1 %same, label %chk_end, label %diff
chk_end:
  %end = icmp eq i8 %ca, 0
  br i1 %end, label %ret_eq, label %cont
cont:
  %next = add nuw i64 %i, 1
  br label %loop
diff:
  %lt = icmp ult i8 %ca, %cb
  %r = select i1 %lt, i32 -1, i32 1
  ret i32 %r
ret_eq:
  ret i32 0
}

define dso_local i32 @str_copy(ptr %dst, i32 %cap, ptr %src) minsize optsize {
entry:
  %bad = icmp sle i32 %cap, 0
  br i1 %bad, label %ret0, label %chk_src
chk_src:
  %is_null = icmp eq ptr %src, null
  br i1 %is_null, label %write_nul0, label %loop
write_nul0:
  store i8 0, ptr %dst, align 1
  ret i32 0
loop:
  %i = phi i32 [ 0, %chk_src ], [ %next, %store_c ]
  %max = sub i32 %cap, 1
  %at_max = icmp sge i32 %i, %max
  br i1 %at_max, label %finish, label %read_c
read_c:
  %idx = zext i32 %i to i64
  %sp = getelementptr i8, ptr %src, i64 %idx
  %c = load i8, ptr %sp, align 1
  %end = icmp eq i8 %c, 0
  br i1 %end, label %finish, label %store_c
store_c:
  %dp = getelementptr i8, ptr %dst, i64 %idx
  store i8 %c, ptr %dp, align 1
  %next = add i32 %i, 1
  br label %loop
finish:
  %fidx = zext i32 %i to i64
  %fp = getelementptr i8, ptr %dst, i64 %fidx
  store i8 0, ptr %fp, align 1
  ret i32 %i
ret0:
  ret i32 0
}

define dso_local void @str_trim_inplace(ptr %s) minsize optsize {
entry:
  %is_null = icmp eq ptr %s, null
  br i1 %is_null, label %done, label %find_start
find_start:
  %i = phi i32 [ 0, %entry ], [ %i1, %find_start_next ]
  %idx = zext i32 %i to i64
  %p = getelementptr i8, ptr %s, i64 %idx
  %c = load i8, ptr %p, align 1
  %is_ws = icmp ule i8 %c, 32
  %not_nul = icmp ne i8 %c, 0
  %skip = and i1 %is_ws, %not_nul
  br i1 %skip, label %find_start_next, label %found_start
find_start_next:
  %i1 = add i32 %i, 1
  br label %find_start
found_start:
  %start_p = getelementptr i8, ptr %s, i64 %idx
  %len = call i32 @str_len(ptr %start_p)
  %need_shift = icmp ugt i32 %i, 0
  br i1 %need_shift, label %shift, label %trim_end
shift:
  %n1 = add i32 %len, 1
  %n64 = zext i32 %n1 to i64
  %m = call ptr @memmove(ptr %s, ptr %start_p, i64 %n64)
  br label %trim_end
trim_end:
  %e = phi i32 [ %len, %found_start ], [ %len, %shift ], [ %eprev, %trim_step ]
  %has = icmp sgt i32 %e, 0
  br i1 %has, label %check_end, label %done
check_end:
  %eprev = sub i32 %e, 1
  %eidx = zext i32 %eprev to i64
  %ep = getelementptr i8, ptr %s, i64 %eidx
  %ec = load i8, ptr %ep, align 1
  %ews = icmp ule i8 %ec, 32
  br i1 %ews, label %trim_step, label %done
trim_step:
  store i8 0, ptr %ep, align 1
  br label %trim_end
done:
  ret void
}

; ============================================================================
; UTF-16 string helpers (NUL-terminated i16 arrays)
; ============================================================================

define dso_local i32 @wstr_len(ptr %s) minsize optsize {
entry:
  %is_null = icmp eq ptr %s, null
  br i1 %is_null, label %zero, label %loop
zero:
  ret i32 0
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %idx = zext i32 %i to i64
  %p = getelementptr i16, ptr %s, i64 %idx
  %c = load i16, ptr %p, align 2
  %end = icmp eq i16 %c, 0
  %next = add i32 %i, 1
  br i1 %end, label %done, label %loop
done:
  ret i32 %i
}

define dso_local i32 @wstr_eq(ptr %a, ptr %b) minsize optsize {
entry:
  %an = icmp eq ptr %a, null
  %bn = icmp eq ptr %b, null
  %both = and i1 %an, %bn
  br i1 %both, label %ret1, label %chk
chk:
  %either = or i1 %an, %bn
  br i1 %either, label %ret0, label %loop
loop:
  %i = phi i64 [ 0, %chk ], [ %next, %cont ]
  %pa = getelementptr i16, ptr %a, i64 %i
  %pb = getelementptr i16, ptr %b, i64 %i
  %ca = load i16, ptr %pa, align 2
  %cb = load i16, ptr %pb, align 2
  %same = icmp eq i16 %ca, %cb
  br i1 %same, label %chk_end, label %ret0
chk_end:
  %end = icmp eq i16 %ca, 0
  br i1 %end, label %ret1, label %cont
cont:
  %next = add nuw i64 %i, 1
  br label %loop
ret1:
  ret i32 1
ret0:
  ret i32 0
}

define dso_local i32 @wstr_cmp(ptr %a, ptr %b) minsize optsize {
entry:
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %next, %cont ]
  %pa = getelementptr i16, ptr %a, i64 %i
  %pb = getelementptr i16, ptr %b, i64 %i
  %ca = load i16, ptr %pa, align 2
  %cb = load i16, ptr %pb, align 2
  %same = icmp eq i16 %ca, %cb
  br i1 %same, label %chk_end, label %diff
chk_end:
  %end = icmp eq i16 %ca, 0
  br i1 %end, label %ret_eq, label %cont
cont:
  %next = add nuw i64 %i, 1
  br label %loop
diff:
  %lt = icmp ult i16 %ca, %cb
  %r = select i1 %lt, i32 -1, i32 1
  ret i32 %r
ret_eq:
  ret i32 0
}

define dso_local i32 @wstr_copy(ptr %dst, i32 %cap, ptr %src) minsize optsize {
entry:
  %bad = icmp sle i32 %cap, 0
  br i1 %bad, label %ret0, label %chk_src
chk_src:
  %is_null = icmp eq ptr %src, null
  br i1 %is_null, label %nul0, label %loop
nul0:
  store i16 0, ptr %dst, align 2
  ret i32 0
loop:
  %i = phi i32 [ 0, %chk_src ], [ %next, %store_c ]
  %max = sub i32 %cap, 1
  %at_max = icmp sge i32 %i, %max
  br i1 %at_max, label %finish, label %read_c
read_c:
  %idx = zext i32 %i to i64
  %sp = getelementptr i16, ptr %src, i64 %idx
  %c = load i16, ptr %sp, align 2
  %end = icmp eq i16 %c, 0
  br i1 %end, label %finish, label %store_c
store_c:
  %dp = getelementptr i16, ptr %dst, i64 %idx
  store i16 %c, ptr %dp, align 2
  %next = add i32 %i, 1
  br label %loop
finish:
  %fidx = zext i32 %i to i64
  %fp = getelementptr i16, ptr %dst, i64 %fidx
  store i16 0, ptr %fp, align 2
  ret i32 %i
ret0:
  ret i32 0
}

define dso_local i32 @wstr_append(ptr %dst, i32 %cap, ptr %src) minsize optsize {
entry:
  %cur = call i32 @wstr_len(ptr %dst)
  %rem = sub i32 %cap, %cur
  %bad = icmp sle i32 %rem, 0
  br i1 %bad, label %done, label %append
append:
  %idx = zext i32 %cur to i64
  %dp = getelementptr i16, ptr %dst, i64 %idx
  %added = call i32 @wstr_copy(ptr %dp, i32 %rem, ptr %src)
  %tot = add i32 %cur, %added
  ret i32 %tot
done:
  ret i32 %cur
}

define dso_local i32 @wstr_from_u32(ptr %dst, i32 %cap, i32 %v) minsize optsize {
entry:
  %tmp = alloca [16 x i16], align 2
  %bad = icmp sle i32 %cap, 1
  br i1 %bad, label %ret0, label %chk_zero
chk_zero:
  %is_z = icmp eq i32 %v, 0
  br i1 %is_z, label %zero, label %loop
zero:
  store i16 48, ptr %dst, align 2
  %p1 = getelementptr i16, ptr %dst, i64 1
  store i16 0, ptr %p1, align 2
  ret i32 1
loop:
  %cur = phi i32 [ %v, %chk_zero ], [ %q, %loop ]
  %cnt = phi i32 [ 0, %chk_zero ], [ %cnt1, %loop ]
  %q = udiv i32 %cur, 10
  %rem = urem i32 %cur, 10
  %ch = add i32 %rem, 48
  %ch16 = trunc i32 %ch to i16
  %idx = sext i32 %cnt to i64
  %tp = getelementptr i16, ptr %tmp, i64 %idx
  store i16 %ch16, ptr %tp, align 2
  %cnt1 = add i32 %cnt, 1
  %more = icmp ne i32 %q, 0
  br i1 %more, label %loop, label %rev
rev:
  %max = sub i32 %cap, 1
  br label %rev_loop
rev_loop:
  %out_i = phi i32 [ 0, %rev ], [ %out1, %rev_store ]
  %in_i = phi i32 [ %cnt1, %rev ], [ %in_prev, %rev_store ]
  %done_in = icmp sle i32 %in_i, 0
  %done_out = icmp sge i32 %out_i, %max
  %stop = or i1 %done_in, %done_out
  br i1 %stop, label %finish, label %rev_store
rev_store:
  %in_prev = sub i32 %in_i, 1
  %in_idx = sext i32 %in_prev to i64
  %out_idx = sext i32 %out_i to i64
  %sp = getelementptr i16, ptr %tmp, i64 %in_idx
  %dp = getelementptr i16, ptr %dst, i64 %out_idx
  %cv = load i16, ptr %sp, align 2
  store i16 %cv, ptr %dp, align 2
  %out1 = add i32 %out_i, 1
  br label %rev_loop
finish:
  %fidx = sext i32 %out_i to i64
  %fp = getelementptr i16, ptr %dst, i64 %fidx
  store i16 0, ptr %fp, align 2
  ret i32 %out_i
ret0:
  ret i32 0
}

define dso_local i32 @wstr_is_blank(ptr %s) minsize optsize {
entry:
  %is_null = icmp eq ptr %s, null
  br i1 %is_null, label %blank, label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop_next ]
  %p = getelementptr i16, ptr %s, i64 %i
  %c = load i16, ptr %p, align 2
  %end = icmp eq i16 %c, 0
  br i1 %end, label %blank, label %check_ws
check_ws:
  %is_sp = icmp eq i16 %c, 32
  %is_tab = icmp eq i16 %c, 9
  %is_nl = icmp eq i16 %c, 10
  %is_cr = icmp eq i16 %c, 13
  %is_nbsp = icmp eq i16 %c, 160
  %is_ideog = icmp eq i16 %c, 12288 ; U+3000
  %w1 = or i1 %is_sp, %is_tab
  %w2 = or i1 %is_nl, %is_cr
  %w3 = or i1 %is_nbsp, %is_ideog
  %w12 = or i1 %w1, %w2
  %ws = or i1 %w12, %w3
  br i1 %ws, label %loop_next, label %non_blank
loop_next:
  %next = add nuw i64 %i, 1
  br label %loop
blank:
  ret i32 1
non_blank:
  ret i32 0
}

; Case-insensitive UTF-16 substring search (returns byte-like UTF-16 index >= 0, or -1 if not found).
; Uses CharLowerBuffW on small stack buffers (up to 127 chars), ideal for language names & queries.
define dso_local i32 @wstr_find_icase(ptr %haystack, ptr %needle) minsize optsize {
entry:
  %hbuf = alloca [128 x i16], align 2
  %nbuf = alloca [128 x i16], align 2
  %hlen = call i32 @wstr_copy(ptr %hbuf, i32 128, ptr %haystack)
  %nlen = call i32 @wstr_copy(ptr %nbuf, i32 128, ptr %needle)
  %n_empty = icmp eq i32 %nlen, 0
  br i1 %n_empty, label %ret_zero, label %lower
ret_zero:
  ret i32 0
lower:
  %lt_h = icmp slt i32 %hlen, %nlen
  br i1 %lt_h, label %not_found, label %do_lower
do_lower:
  %l1 = call i32 @CharLowerBuffW(ptr %hbuf, i32 %hlen)
  %l2 = call i32 @CharLowerBuffW(ptr %nbuf, i32 %nlen)
  %limit = sub i32 %hlen, %nlen
  br label %outer
outer:
  %i = phi i32 [ 0, %do_lower ], [ %i1, %outer_next ]
  %over = icmp sgt i32 %i, %limit
  br i1 %over, label %not_found, label %inner
inner:
  %j = phi i32 [ 0, %outer ], [ %j1, %inner_match ]
  %done_j = icmp sge i32 %j, %nlen
  br i1 %done_j, label %found, label %cmp_ch
cmp_ch:
  %hi = add i32 %i, %j
  %hidx = sext i32 %hi to i64
  %nidx = sext i32 %j to i64
  %hp = getelementptr i16, ptr %hbuf, i64 %hidx
  %np = getelementptr i16, ptr %nbuf, i64 %nidx
  %hc = load i16, ptr %hp, align 2
  %nc = load i16, ptr %np, align 2
  %eq = icmp eq i16 %hc, %nc
  br i1 %eq, label %inner_match, label %outer_next
inner_match:
  %j1 = add i32 %j, 1
  br label %inner
outer_next:
  %i1 = add i32 %i, 1
  br label %outer
found:
  ret i32 %i
not_found:
  ret i32 -1
}

; ============================================================================
; UTF-8 <-> UTF-16 conversions (CP_UTF8 = 65001)
; ============================================================================

define dso_local i32 @utf8_to_utf16_buf(ptr %utf8, i32 %utf8_len, ptr %out_w, i32 %out_cap) minsize optsize {
entry:
  %bad = icmp sle i32 %out_cap, 0
  br i1 %bad, label %ret0, label %chk
chk:
  %is_null = icmp eq ptr %utf8, null
  %is_z = icmp eq i32 %utf8_len, 0
  %empty = or i1 %is_null, %is_z
  br i1 %empty, label %empty_out, label %convert
empty_out:
  store i16 0, ptr %out_w, align 2
  ret i32 0
convert:
  %max = sub i32 %out_cap, 1
  %n = call i32 @MultiByteToWideChar(i32 65001, i32 0, ptr %utf8, i32 %utf8_len, ptr %out_w, i32 %max)
  %ok = icmp sgt i32 %n, 0
  %len = select i1 %ok, i32 %n, i32 0
  %idx = sext i32 %len to i64
  %nul_p = getelementptr i16, ptr %out_w, i64 %idx
  store i16 0, ptr %nul_p, align 2
  ret i32 %len
ret0:
  ret i32 0
}

define dso_local ptr @utf8_to_utf16_alloc(ptr %utf8, i32 %utf8_len) minsize optsize {
entry:
  %is_null = icmp eq ptr %utf8, null
  %is_z = icmp eq i32 %utf8_len, 0
  %empty = or i1 %is_null, %is_z
  br i1 %empty, label %alloc_empty, label %measure
alloc_empty:
  %e = call ptr @dp_alloc_zero(i64 2)
  ret ptr %e
measure:
  %need = call i32 @MultiByteToWideChar(i32 65001, i32 0, ptr %utf8, i32 %utf8_len, ptr null, i32 0)
  %ok = icmp sgt i32 %need, 0
  br i1 %ok, label %alloc, label %alloc_empty
alloc:
  %units = add i32 %need, 1
  %units64 = sext i32 %units to i64
  %bytes = mul i64 %units64, 2
  %buf = call ptr @dp_alloc_zero(i64 %bytes)
  %bn = icmp eq ptr %buf, null
  br i1 %bn, label %ret_null, label %fill
fill:
  %w = call i32 @MultiByteToWideChar(i32 65001, i32 0, ptr %utf8, i32 %utf8_len, ptr %buf, i32 %need)
  %widx = sext i32 %need to i64
  %np = getelementptr i16, ptr %buf, i64 %widx
  store i16 0, ptr %np, align 2
  ret ptr %buf
ret_null:
  ret ptr null
}

define dso_local i32 @utf16_to_utf8_buf(ptr %wstr, i32 %wlen, ptr %out_u8, i32 %out_cap) minsize optsize {
entry:
  %bad = icmp sle i32 %out_cap, 0
  br i1 %bad, label %ret0, label %chk
chk:
  %is_null = icmp eq ptr %wstr, null
  %is_z = icmp eq i32 %wlen, 0
  %empty = or i1 %is_null, %is_z
  br i1 %empty, label %empty_out, label %convert
empty_out:
  store i8 0, ptr %out_u8, align 1
  ret i32 0
convert:
  %max = sub i32 %out_cap, 1
  %n = call i32 @WideCharToMultiByte(i32 65001, i32 0, ptr %wstr, i32 %wlen, ptr %out_u8, i32 %max, ptr null, ptr null)
  %ok = icmp sgt i32 %n, 0
  %len = select i1 %ok, i32 %n, i32 0
  %idx = sext i32 %len to i64
  %nul_p = getelementptr i8, ptr %out_u8, i64 %idx
  store i8 0, ptr %nul_p, align 1
  ret i32 %len
ret0:
  ret i32 0
}

define dso_local ptr @utf16_to_utf8_alloc(ptr %wstr, ptr %out_len) minsize optsize {
entry:
  %wlen = call i32 @wstr_len(ptr %wstr)
  %is_z = icmp eq i32 %wlen, 0
  br i1 %is_z, label %alloc_empty, label %measure
alloc_empty:
  %has_out0 = icmp ne ptr %out_len, null
  br i1 %has_out0, label %set_z, label %do_e
set_z:
  store i32 0, ptr %out_len, align 4
  br label %do_e
do_e:
  %e = call ptr @dp_alloc_zero(i64 1)
  ret ptr %e
measure:
  %need = call i32 @WideCharToMultiByte(i32 65001, i32 0, ptr %wstr, i32 %wlen, ptr null, i32 0, ptr null, ptr null)
  %ok = icmp sgt i32 %need, 0
  br i1 %ok, label %alloc, label %alloc_empty
alloc:
  %bytes = add i32 %need, 1
  %bytes64 = sext i32 %bytes to i64
  %buf = call ptr @dp_alloc_zero(i64 %bytes64)
  %bn = icmp eq ptr %buf, null
  br i1 %bn, label %ret_null, label %fill
fill:
  %w = call i32 @WideCharToMultiByte(i32 65001, i32 0, ptr %wstr, i32 %wlen, ptr %buf, i32 %need, ptr null, ptr null)
  %nidx = sext i32 %need to i64
  %np = getelementptr i8, ptr %buf, i64 %nidx
  store i8 0, ptr %np, align 1
  %has_out = icmp ne ptr %out_len, null
  br i1 %has_out, label %set_len, label %ret_buf
set_len:
  store i32 %need, ptr %out_len, align 4
  br label %ret_buf
ret_buf:
  ret ptr %buf
ret_null:
  ret ptr null
}

; Trim leading/trailing UTF-16 whitespace in place
define dso_local void @wstr_trim_inplace(ptr %s) minsize optsize {
entry:
  %is_null = icmp eq ptr %s, null
  br i1 %is_null, label %done, label %find_start
find_start:
  %i = phi i32 [ 0, %entry ], [ %i1, %find_start_next ]
  %idx = zext i32 %i to i64
  %p = getelementptr i16, ptr %s, i64 %idx
  %c = load i16, ptr %p, align 2
  %is_ws = icmp ule i16 %c, 32
  %not_nul = icmp ne i16 %c, 0
  %skip = and i1 %is_ws, %not_nul
  br i1 %skip, label %find_start_next, label %found_start
find_start_next:
  %i1 = add i32 %i, 1
  br label %find_start
found_start:
  %start_p = getelementptr i16, ptr %s, i64 %idx
  %len = call i32 @wstr_len(ptr %start_p)
  %need_shift = icmp ugt i32 %i, 0
  br i1 %need_shift, label %shift, label %trim_end
shift:
  %n1 = add i32 %len, 1
  %n64 = zext i32 %n1 to i64
  %bytes = mul i64 %n64, 2
  %m = call ptr @memmove(ptr %s, ptr %start_p, i64 %bytes)
  br label %trim_end
trim_end:
  %e = phi i32 [ %len, %found_start ], [ %len, %shift ], [ %eprev, %trim_step ]
  %has = icmp sgt i32 %e, 0
  br i1 %has, label %check_end, label %done
check_end:
  %eprev = sub i32 %e, 1
  %eidx = zext i32 %eprev to i64
  %ep = getelementptr i16, ptr %s, i64 %eidx
  %ec = load i16, ptr %ep, align 2
  %ews = icmp ule i16 %ec, 32
  br i1 %ews, label %trim_step, label %done
trim_step:
  store i16 0, ptr %ep, align 2
  br label %trim_end
done:
  ret void
}

attributes #0 = { minsize optsize "no-builtins" }
