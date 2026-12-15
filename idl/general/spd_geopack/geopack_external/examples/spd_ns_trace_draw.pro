;+
; Function:
;     spd_ns_trace_draw
;
; Purpose:
;     Plot field-line paths from the northern and southern trace results.
;
; Source:
;     external/IDL_GEOPACK/examples/crib_ts05_fl_tracing.pro
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_external/examples/spd_ns_trace_draw.pro $
;-

function spd_ns_trace_draw, m
  get_data, 'fline_erg_to_np', data=n
  get_data, 'fline_np_to_sp', data=s
  get_data, 'foot_n', data=fn
  get_data, 'foot_s', data=fs
  get_data, 'erg_orb_l2_pos_gsm_avg_tclip', data=erg
  get_data, 'fline_sp_to_np',data=revtrace
  get_data, 'retrace_foot_n',data=f_retrace

  n_trace = n.y[m, *, *]
  n_trace_ref = reform(n_trace, n_elements(n_trace)/3, 3)
  s_trace  = s.y[m, *, *]
  s_trace_ref = reform(s_trace, n_elements(s_trace)/3, 3)
  fn_i = fn.y[m, *]
  fs_i = fs.y[m, *]
  erg_i = erg.y[m, *]
  revtrace_i = revtrace.y[m,*,*]
  revtrace_i_ref = reform(revtrace_i, n_elements(revtrace_i)/3, 3)
  fretrace_i = f_retrace.y[m,*]
  t=time_string(erg.x[m], prec=3)
  print, t

  erg_trace_count = n_elements(n_trace_ref)/3
  store_data, 'erg_trace_xy', data={x: replicate(n.x[m],erg_trace_count), y: n_trace_ref}
  sp_trace_count = n_elements(s_trace_ref)/3
  store_data, 'sp_trace_xy',  data={x: replicate(s.x[m], sp_trace_count),  y: s_trace_ref}
  store_data, 'fn_xy', data={x: fn.x[m], y: fn_i}
  store_data, 'fs_xy', data={x: fs.x[m], y: fs_i}
  store_data, 'erg_xy', data={x: erg.x[m], y: erg_i}
  store_data,'fn_i',data={x:fn.x[m], y: fn.y[m,*]}
  revtrace_count = n_elements(revtrace_i_ref)/3
  store_data, 'rev_i',data={x:replicate(revtrace.x[m],revtrace_count), y: revtrace_i_ref}

  print,'Time: ', erg.x[m], ' ',time_string(erg.x[m])
  print,'S/C pos: ', erg_i
  print,'Trace point count, s/c to NP: ', erg_trace_count
  print,'First s/c to NP trace point: ', n_trace_ref[0,*]
  print,'Last s/c to NP trace point: ', n_trace_ref[erg_trace_count-1,*]
  print,'NP foot point: ',fn_i[*]


  print,'Trace point count, NP to SP: ', sp_trace_count
  print,'First NP to SP trace point: ', s_trace_ref[0,*]
  print,'Last NP to SP trace point: ', s_trace_ref[sp_trace_count-1,*]
  print,'SP foot point: ',fs_i[*]

  print,'Trace point count, SP to NP: ', revtrace_count
  print,'First SP to NP trace point: ', revtrace_i_ref[0,*]
  print,'Last SP to NP trace point: ', revtrace_i_ref[revtrace_count-1,*]
  print,'Retrace NP foot point: ',fretrace_i[*]

  xran = [-4, 8] & yran = [-4, 8] & vs = 'xy'
  window, 0 & wset, 0
  tplotxy, 'erg_trace_xy', versus=vs, xran=xran, yran=yran, color=spd_get_color('orange'), thick=6, title=t
  tplotxy, 'sp_trace_xy', versus=vs, color=spd_get_color('blue'), thick=2, /over
  tplotxy, 'rev_i', versus=vs, pstart=1, pstop=2,color=spd_get_color('magenta'), thick=3, /over
  tplotxy, 'fn_xy', versus=vs, color=spd_get_color('purple'), thick=4, pstart=1, /over, symsize=2
  tplotxy, 'fs_xy', versus=vs, color=spd_get_color('green'), thick=5, pstart=2, /over, symsize=2
  tplotxy, 'erg_xy', versus=vs, color=spd_get_color('black'), thick=5, pstart=4, /over, symsize=2

  window, 1 & wset,1
  xran = [0, 2] & yran = [4, 6] & vs = 'xy'
  tplotxy, 'erg_trace_xy', versus=vs, xran=xran, yran=yran, color=spd_get_color('orange'), thick=6, title=t
  tplotxy, 'sp_trace_xy', versus=vs, color=spd_get_color('blue'), thick=2, /over
  tplotxy, 'rev_i', versus=vs, pstart=1, pstop=2,color=spd_get_color('magenta'), thick=3, /over
  tplotxy, 'fn_xy', versus=vs, color=spd_get_color('purple'), thick=4, pstart=1, /over, symsize=2
  tplotxy, 'fs_xy', versus=vs, color=spd_get_color('green'), thick=5, pstart=2, /over, symsize=2
  tplotxy, 'erg_xy', versus=vs, color=spd_get_color('black'), thick=5, pstart=4, /over, symsize=2

  window, 2 & wset, 2
  xran = [-0.5, 1.0] & yran = [0.0, 0.75] & vs = 'xy'
  tplotxy, 'erg_trace_xy', versus=vs, xran=xran, yran=yran, psym=1,color=spd_get_color('orange'),thick=3, pstart=1, pstop=2,/xstyle, /ystyle
  tplotxy, 'sp_trace_xy', pstart=1,pstop=2,versus=vs, /over
  tplotxy, 'sp_trace_xy', versus=vs, color=spd_get_color('blue'), thick=2, /over
  tplotxy,'fn_i',pstart=1,pstop=2,versus=vs,color=spd_get_color('red'),/over
  tplotxy, 'rev_i', versus=vs, color=spd_get_color('magenta'), /over

  return, t
end
