; http_linux_app.ll -- DeepL API client & background pthread workers on Linux
; using lml/http (OpenSSL 3 + POSIX sockets) and g_idle_add for UI dispatch.

%struct.ByteBuf = type { ptr, i32, i32 }
%struct.LmlHttpSession = type { ptr }
%struct.LangEntry = type { [16 x i8], [64 x i8], [64 x i16] }

; Event payloads delivered to UI thread via @app_post_msg (heap allocated, freed by UI thread)
; TranslateEvent: ok, err_kind, http_status, allow_switch, target_code[16], text_w (heap), detected[16], err_detail_w[256]
; err_kind: 0=none, 1=EmptyText, 2=TextTooLarge, 3=InvalidApiKey, 4=Request, 5=Api, 6=InvalidResponse
%struct.TranslateEvent = type { i32, i32, i32, i32, [16 x i8], ptr, [16 x i8], [256 x i16] }
; LanguagesEvent: ok, use_free, api_key[256], count, langs[256]
%struct.LanguagesEvent = type { i32, i32, [256 x i8], i32, [256 x %struct.LangEntry] }

%struct.TranslateJob = type { i64, i32, i32, [16 x i8], [256 x i8], ptr }
%struct.LanguagesJob = type { i64, i32, [256 x i8] }

; UI-thread message callback (defined in tray_main_linux.ll)
declare void @app_post_msg(i32, i64, i64)

; lml/core, json_settings, lml/http imports
declare ptr @memcpy(ptr, ptr, i64)
declare ptr @lml_alloc_zero(i64)
declare void @lml_free(ptr)
declare void @lml_buf_init(ptr)
declare void @lml_buf_free(ptr)
declare i32 @lml_str_copy(ptr, i32, ptr)
declare i32 @lml_str_append(ptr, i32, ptr)
declare i32 @lml_wstr_len(ptr)
declare i32 @lml_wstr_copy(ptr, i32, ptr)
declare i32 @lml_wstr_append(ptr, i32, ptr)
declare i32 @lml_wstr_from_u32(ptr, i32, i32)
declare i32 @lml_wstr_is_blank(ptr)
declare i32 @lml_utf8_to_utf16_buf(ptr, i32, ptr, i32)
declare ptr @lml_utf8_to_utf16_alloc(ptr, i32)
declare ptr @lml_utf16_to_utf8_alloc(ptr, ptr)
declare i32 @settings_is_valid_api_key(ptr)
declare i32 @json_build_translate_request(ptr, ptr, i32, ptr)
declare i32 @json_parse_translate_response(ptr, i32, ptr, ptr, i32)
declare i32 @json_parse_languages_response(ptr, i32, ptr, i32)
declare i32 @json_parse_error_message(ptr, i32, ptr, i32)
declare void @lml_http_session_init(ptr)
declare void @lml_http_session_close(ptr)
declare i32 @lml_http_request_u8(ptr, ptr, ptr, ptr, i16, i32, ptr, ptr, ptr, i32, i32, ptr, ptr, ptr)

; POSIX pthread imports
declare i32 @pthread_create(ptr, ptr, ptr, ptr)
declare i32 @pthread_detach(i64)

; DeepL endpoints & headers
@g_http_sess = internal global %struct.LmlHttpSession zeroinitializer, align 8
@s_ua = private unnamed_addr constant [18 x i8] c"DeepL-Popup/0.3.0\00", align 1
@s_host_free = private unnamed_addr constant [19 x i8] c"api-free.deepl.com\00", align 1
@s_host_pro = private unnamed_addr constant [14 x i8] c"api.deepl.com\00", align 1
@s_verb_get = private unnamed_addr constant [4 x i8] c"GET\00", align 1
@s_verb_post = private unnamed_addr constant [5 x i8] c"POST\00", align 1
@s_path_translate = private unnamed_addr constant [14 x i8] c"/v2/translate\00", align 1
@s_path_langs = private unnamed_addr constant [38 x i8] c"/v3/languages?resource=translate_text\00", align 1
@s_hdr_auth = private unnamed_addr constant [31 x i8] c"Authorization: DeepL-Auth-Key \00", align 1
@s_hdr_ct_json = private unnamed_addr constant [35 x i8] c"\0D\0AContent-Type: application/json\0D\0A\00", align 1
@w_err_pfx_h = private unnamed_addr constant [7 x i16] [i16 69, i16 114, i16 114, i16 111, i16 114, i16 32, i16 0], align 2

define dso_local void @http_shutdown() minsize optsize nounwind {
entry:
  call void @lml_http_session_close(ptr @g_http_sess)
  ret void
}

define internal void @fmt_err_num(i32 %code, ptr %out_w, i32 %cap) minsize optsize nounwind {
entry:
  %num = alloca [16 x i16], align 2
  %a = call i32 @lml_wstr_copy(ptr %out_w, i32 %cap, ptr @w_err_pfx_h)
  %b = call i32 @lml_wstr_from_u32(ptr %num, i32 16, i32 %code)
  %c = call i32 @lml_wstr_append(ptr %out_w, i32 %cap, ptr %num)
  ret void
}

define internal i32 @deepl_http_req(i32 %use_free, i32 %is_post, ptr %path_u8, ptr %api_key_u8, ptr %req_body, i32 %req_len, i32 %recv_timeout_ms, ptr %out_body, ptr %out_status, ptr %out_err) minsize optsize nounwind {
entry:
  %hdr = alloca [512 x i8], align 1
  %is_free = icmp ne i32 %use_free, 0
  %host = select i1 %is_free, ptr @s_host_free, ptr @s_host_pro
  %is_p = icmp ne i32 %is_post, 0
  %verb = select i1 %is_p, ptr @s_verb_post, ptr @s_verb_get
  %h1 = call i32 @lml_str_copy(ptr %hdr, i32 512, ptr @s_hdr_auth)
  %h2 = call i32 @lml_str_append(ptr %hdr, i32 512, ptr %api_key_u8)
  br i1 %is_p, label %add_ct, label %do_req
add_ct:
  %h3 = call i32 @lml_str_append(ptr %hdr, i32 512, ptr @s_hdr_ct_json)
  br label %do_req
do_req:
  %r = call i32 @lml_http_request_u8(ptr @g_http_sess, ptr @s_ua, ptr %verb, ptr %host, i16 443, i32 1, ptr %path_u8, ptr %hdr, ptr %req_body, i32 %req_len, i32 %recv_timeout_ms, ptr %out_body, ptr %out_status, ptr %out_err)
  ret i32 %r
}

; Worker thread: Translate
define internal ptr @translate_worker_proc(ptr %job) minsize optsize nounwind {
entry:
  %u8_len = alloca i32, align 4
  %req_buf = alloca %struct.ByteBuf, align 8
  %resp_buf = alloca %struct.ByteBuf, align 8
  %txt_buf = alloca %struct.ByteBuf, align 8
  %status = alloca i32, align 4
  %net_err = alloca i32, align 4
  %srv_msg_u8 = alloca [512 x i8], align 1

  call void @lml_buf_init(ptr %req_buf)
  call void @lml_buf_init(ptr %resp_buf)
  call void @lml_buf_init(ptr %txt_buf)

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

  %ev = call ptr @lml_alloc_zero(i64 608)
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
  %tc = call i32 @lml_str_copy(ptr %e_tgt, i32 16, ptr %p_tgt)

  %bl = call i32 @lml_wstr_is_blank(ptr %src_w)
  %is_bl = icmp ne i32 %bl, 0
  br i1 %is_bl, label %err_empty, label %conv_u8
err_empty:
  store i32 1, ptr %e_kind, align 4
  br label %post_ev

conv_u8:
  %u8 = call ptr @lml_utf16_to_utf8_alloc(ptr %src_w, ptr %u8_len)
  %len = load i32, ptr %u8_len, align 4
  %too_big = icmp sgt i32 %len, 122880 ; 120 * 1024
  br i1 %too_big, label %err_big, label %chk_key
err_big:
  call void @lml_free(ptr %u8)
  store i32 2, ptr %e_kind, align 4
  br label %post_ev

chk_key:
  %kvalid = call i32 @settings_is_valid_api_key(ptr %p_key)
  %k_ok = icmp ne i32 %kvalid, 0
  br i1 %k_ok, label %build_json, label %err_key
err_key:
  call void @lml_free(ptr %u8)
  store i32 3, ptr %e_kind, align 4
  br label %post_ev

build_json:
  %bj = call i32 @json_build_translate_request(ptr %req_buf, ptr %u8, i32 %len, ptr %p_tgt)
  call void @lml_free(ptr %u8)
  %bj_ok = icmp ne i32 %bj, 0
  br i1 %bj_ok, label %do_http, label %err_inv_resp

do_http:
  %rb_data_p = getelementptr %struct.ByteBuf, ptr %req_buf, i32 0, i32 0
  %rb_len_p = getelementptr %struct.ByteBuf, ptr %req_buf, i32 0, i32 1
  %rb_data = load ptr, ptr %rb_data_p, align 8
  %rb_len = load i32, ptr %rb_len_p, align 4
  %hr = call i32 @deepl_http_req(i32 %use_free, i32 1, ptr @s_path_translate, ptr %p_key, ptr %rb_data, i32 %rb_len, i32 30000, ptr %resp_buf, ptr %status, ptr %net_err)
  %hr_ok = icmp ne i32 %hr, 0
  br i1 %hr_ok, label %chk_status, label %err_net
err_net:
  %ne = load i32, ptr %net_err, align 4
  store i32 4, ptr %e_kind, align 4
  call void @fmt_err_num(i32 %ne, ptr %e_detw, i32 256)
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
  store i32 2, ptr %e_kind, align 4
  br label %post_ev
err_api:
  store i32 5, ptr %e_kind, align 4
  store i32 %st, ptr %e_stat, align 4
  %ml = call i32 @json_parse_error_message(ptr %resp_d, i32 %resp_l, ptr %srv_msg_u8, i32 512)
  %mw = call i32 @lml_utf8_to_utf16_buf(ptr %srv_msg_u8, i32 %ml, ptr %e_detw, i32 256)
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
  %tw = call ptr @lml_utf8_to_utf16_alloc(ptr %td, i32 %tl)
  store i32 1, ptr %e_ok, align 4
  store ptr %tw, ptr %e_txt, align 8
  br label %post_ev

err_inv_resp:
  store i32 6, ptr %e_kind, align 4
  br label %post_ev

post_ev:
  %ev_lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 3, i64 %serial, i64 %ev_lp)
  br label %cleanup_no_ev
cleanup_no_ev:
  call void @lml_buf_free(ptr %req_buf)
  call void @lml_buf_free(ptr %resp_buf)
  call void @lml_buf_free(ptr %txt_buf)
  call void @lml_free(ptr %src_w)
  call void @lml_free(ptr %job)
  ret ptr null
}

define dso_local void @worker_start_translate(i64 %serial, ptr %source_w, ptr %target_code, ptr %api_key, i32 %use_free, i32 %allow_switch) minsize optsize nounwind {
entry:
  %tid = alloca i64, align 8
  %job = call ptr @lml_alloc_zero(i64 320)
  %ok = icmp ne ptr %job, null
  br i1 %ok, label %fill, label %done
fill:
  %slen = call i32 @lml_wstr_len(ptr %source_w)
  %s1 = add i32 %slen, 1
  %s1_64 = sext i32 %s1 to i64
  %sbytes = mul i64 %s1_64, 2
  %sc = call ptr @lml_alloc_zero(i64 %sbytes)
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
  %r1 = call i32 @lml_str_copy(ptr %p_tgt, i32 16, ptr %target_code)
  %r2 = call i32 @lml_str_copy(ptr %p_key, i32 256, ptr %api_key)
  store ptr %sc, ptr %p_src, align 8
  %rc = call i32 @pthread_create(ptr %tid, ptr null, ptr @translate_worker_proc, ptr %job)
  %rc_ok = icmp eq i32 %rc, 0
  br i1 %rc_ok, label %detach, label %fail_both
detach:
  %t = load i64, ptr %tid, align 8
  %dt = call i32 @pthread_detach(i64 %t)
  ret void
fail_both:
  call void @lml_free(ptr %sc)
  br label %fail_job
fail_job:
  call void @lml_free(ptr %job)
  br label %done
done:
  ret void
}

; Worker thread: Fetch Target Languages
define internal ptr @languages_worker_proc(ptr %job) minsize optsize nounwind {
entry:
  %resp_buf = alloca %struct.ByteBuf, align 8
  %status = alloca i32, align 4
  %net_err = alloca i32, align 4
  call void @lml_buf_init(ptr %resp_buf)

  %p_ser = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 1
  %p_key = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 2
  %serial = load i64, ptr %p_ser, align 8
  %use_free = load i32, ptr %p_free, align 4

  %kvalid = call i32 @settings_is_valid_api_key(ptr %p_key)
  %k_ok = icmp ne i32 %kvalid, 0
  br i1 %k_ok, label %do_http, label %cleanup
do_http:
  %hr = call i32 @deepl_http_req(i32 %use_free, i32 0, ptr @s_path_langs, ptr %p_key, ptr null, i32 0, i32 20000, ptr %resp_buf, ptr %status, ptr %net_err)
  %st = load i32, ptr %status, align 4
  %hr_ok = icmp ne i32 %hr, 0
  %st_ge = icmp sge i32 %st, 200
  %st_lt = icmp slt i32 %st, 300
  %st_2xx = and i1 %st_ge, %st_lt
  %h_ok = and i1 %hr_ok, %st_2xx
  br i1 %h_ok, label %parse, label %cleanup
parse:
  %ev = call ptr @lml_alloc_zero(i64 53600)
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
  %ck = call i32 @lml_str_copy(ptr %e_key, i32 256, ptr %p_key)
  store i32 %cnt, ptr %e_cnt, align 4
  %ev_lp = ptrtoint ptr %ev to i64
  call void @app_post_msg(i32 4, i64 %serial, i64 %ev_lp)
  br label %cleanup
drop_ev:
  call void @lml_free(ptr %ev)
  br label %cleanup
cleanup:
  call void @lml_buf_free(ptr %resp_buf)
  call void @lml_free(ptr %job)
  ret ptr null
}

define dso_local void @worker_start_languages(i64 %serial, ptr %api_key, i32 %use_free) minsize optsize nounwind {
entry:
  %tid = alloca i64, align 8
  %job = call ptr @lml_alloc_zero(i64 288)
  %ok = icmp ne ptr %job, null
  br i1 %ok, label %fill, label %done
fill:
  %p_ser = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 0
  %p_free = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 1
  %p_key = getelementptr %struct.LanguagesJob, ptr %job, i32 0, i32 2
  store i64 %serial, ptr %p_ser, align 8
  store i32 %use_free, ptr %p_free, align 4
  %ck = call i32 @lml_str_copy(ptr %p_key, i32 256, ptr %api_key)
  %rc = call i32 @pthread_create(ptr %tid, ptr null, ptr @languages_worker_proc, ptr %job)
  %rc_ok = icmp eq i32 %rc, 0
  br i1 %rc_ok, label %detach, label %fail_job
detach:
  %t = load i64, ptr %tid, align 8
  %dt = call i32 @pthread_detach(i64 %t)
  ret void
fail_job:
  call void @lml_free(ptr %job)
  br label %done
done:
  ret void
}
