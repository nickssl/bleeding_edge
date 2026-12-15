;+
; Function:
;     spd_ns_trace_draw_equ
;
; Purpose:
;     Plot and compare equatorial field-line trace results.
;
; Source:
;     external/IDL_GEOPACK/examples/crib_ts05_fl_tracing_equ.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_ns_trace_draw_equ.pro $
;-

function spd_ns_trace_draw_equ, m
  get_data, 'fline_erg_to_equ', data=erg_equ
  get_data, 'fline_equ_to_np', data=equ_np
  get_data, 'foot_equ', data=fequ
  get_data, 'foot_n', data=fn
  get_data, 'erg_orb_l2_pos_gsm_avg_tclip', data=erg
  get_data, 'fline_np_to_equ',data=revtrace

  equ_trace = erg_equ.y[m, *, *]

  np_trace  = equ_np.y[m, *, *]

  fequ_i = fequ.y[m, *]
  fn_i = fn.y[m, *]
  erg_i = erg.y[m, *]
  revtrace_i = revtrace.y[m,*,*]
  t=time_string(erg.x[m], prec=3)
  print, t

  store_data, 'erg_trace_equ', data={x: erg_equ.x[m], y: equ_trace}
  store_data, 'np_trace',  data={x: equ_np.x[m],  y: np_trace}
  store_data, 'f_equ', data={x: fequ.x[m], y: fequ_i}
  store_data, 'f_np', data={x: fn.x[m], y: fn_i}
  store_data, 'erg_pos', data={x: erg.x[m], y: erg_i}
  store_data,'fequ_i',data={x:fequ.x[m], y: fequ_i}
  store_data, 'rev_i',data={x:revtrace.x[m], y: revtrace_i}


  xran = [-4, 8] & yran = [-4, 8] & vs = 'xy'
  window, 0 & wset, 0
  tplotxy, 'erg_trace_equ', versus=vs, xran=xran, yran=yran, color=spd_get_color('orange'), thick=6, title=t
  tplotxy, 'np_trace', versus=vs, color=spd_get_color('blue'), thick=2, /over
  tplotxy, 'rev_i', versus=vs, pstart=1, pstop=2,color=spd_get_color('magenta'), thick=3, /over
  tplotxy, 'fequ_i', versus=vs, color=spd_get_color('purple'), thick=4, pstart=1, /over, symsize=2
  tplotxy, 'f_np', versus=vs, color=spd_get_color('green'), thick=5, pstart=2, /over, symsize=2
  tplotxy, 'erg_pos', versus=vs, color=spd_get_color('black'), thick=5, pstart=4, /over, symsize=2

  window, 1 & wset,1
  xran = [0, 2] & yran = [4, 6] & vs = 'xy'
  tplotxy, 'erg_trace_equ', versus=vs, xran=xran, yran=yran, color=spd_get_color('orange'), thick=6, title=t
  tplotxy, 'np_trace', versus=vs, color=spd_get_color('blue'), thick=2, /over
  tplotxy, 'rev_i', versus=vs, pstart=1, pstop=2,color=spd_get_color('magenta'), thick=3, /over
  tplotxy, 'fequ_i', versus=vs, color=spd_get_color('purple'), thick=4, pstart=1, /over, symsize=2
  tplotxy, 'f_np', versus=vs, color=spd_get_color('green'), thick=5, pstart=2, /over, symsize=2
  tplotxy, 'erg_pos', versus=vs, color=spd_get_color('black'), thick=5, pstart=4, /over, symsize=2

  window, 2 & wset, 2
  xran = [-0.5, 1.0] & yran = [0.0, 0.75] & vs = 'xy'
  tplotxy, 'erg_trace_equ', versus=vs, xran=xran, yran=yran, psym=1,color=spd_get_color('orange'),thick=3, pstart=1, pstop=2,/xstyle, /ystyle
  tplotxy, 'np_trace', pstart=1,pstop=2,versus=vs,color=spd_get_color('blue'), /over
  tplotxy, 'fequ_i', versus=vs, color=spd_get_color('purple'), thick=2, /over
  tplotxy,'f_np',pstart=1,pstop=2,versus=vs,color=spd_get_color('green'),/over
  tplotxy, 'rev_i', versus=vs, color=spd_get_color('magenta'), /over


  return, t
end
