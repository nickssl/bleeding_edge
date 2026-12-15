;+
; Procedure:
;     spd_geopack_speed_vs_dlm_02_t89_t96_t01
;
; Purpose:
;     Compare the speed of the native spd_geopack code and the GEOPACK DLM
;     for the external field models T89, T96, T01 and storm-time T01
;     (T01 /STORM): many positions in one call, and one position per call.
;     Each case runs the same calculation with both, prints the time of
;     each, the time per position or per call and the ratio native/DLM, and
;     checks that both returned the same results. A table of all cases ends
;     the output. The whole run takes a few seconds.
;
; Calling Sequence:
;     spd_geopack_speed_vs_dlm_02_t89_t96_t01
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Times are wall-clock times of one run; other programs running on the
;     computer change them. The DLM model routines accept one 10-element
;     PARMOD per call, so both use one PARMOD for all positions. Positions
;     are at 2-12 RE and sunward of X = -15 RE; inputs come from a fixed
;     random seed. Allowed relative differences of the results follow
;     validation/dlm/spd_geopack_vs_dlm_06_t96_t01.pro (T96 1e-6, T01 1e-9).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/speed/spd_geopack_speed_vs_dlm_02_t89_t96_t01.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_speed_vs_dlm_02_have_dlm
  compile_opt idl2
  catch, err
  if err ne 0 then begin
    catch, /cancel
    print, 'The GEOPACK DLM could not be loaded: ' + !error_state.msg
    print, 'Register it first, for example: dlm_register, ''/path/to/idl_geopack.dlm'''
    return, 0
  endif
  dlm_load, 'geopack'
  return, 1
end

; A time in seconds as readable text, in s, ms or microseconds.
function spd_geopack_speed_vs_dlm_02_time, seconds
  compile_opt idl2
  if seconds ge 1d0 then return, string(seconds, format='(f0.3)') + ' s'
  if seconds ge 1d-3 then return, string(seconds*1d3, format='(f0.3)') + ' ms'
  return, string(seconds*1d6, format='(f0.3)') + ' microseconds'
end

; Print one timed case and add it to TABLE (a list).
; title: what was timed. what: the repeated work, e.g. '20 calls with 1000
; positions each'. count, item: number of items and their name for the time
; per item, e.g. 20000 and 'position'. tdlm, tnat: elapsed seconds.
; dlm, native: the results of the last call of each, compared with relative
; tolerance TOL to show that both computed the same thing.
pro spd_geopack_speed_vs_dlm_02_case, table, title, what, count, item, tdlm, tnat, $
  dlm, native, tol = tol
  compile_opt idl2
  if n_elements(tol) eq 0 then tol = 1d-9
  d = double(dlm)
  v = double(native)
  diff = abs(d - v)
  both_nan = finite(d, /nan) and finite(v, /nan)
  diff[where(both_nan, /null)] = 0d0
  relative = max(diff, /nan)/(max(abs(d), /nan) > 1d-300)
  same = (total(finite(diff, /nan)) eq 0) && (relative le tol)
  print, ''
  print, title
  print, '  Work: ' + what
  print, '    DLM:     ' + spd_geopack_speed_vs_dlm_02_time(tdlm) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_02_time(tdlm/count) + ' per ' + item
  print, '    Native:  ' + spd_geopack_speed_vs_dlm_02_time(tnat) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_02_time(tnat/count) + ' per ' + item
  print, '  Ratio of times native/DLM: ' + string(tnat/(tdlm > 1d-9), format='(f0.2)')
  print, '  Results: ' + (same ? 'the same' : 'NOT the same') + $
    ' (largest relative difference ' + string(relative, format='(g0.2)') + $
    ', allowed ' + string(tol, format='(g0.2)') + ')'
  table.add, {title:title, tdlm:tdlm, tnat:tnat, same:same}
end

; Print the table of all cases. Also clear IDL's floating-point flags, which
; some DLM routines set internally, so that IDL does not print an unexplained
; error message at the end.
pro spd_geopack_speed_vs_dlm_02_summary, table, topic
  compile_opt idl2
  void = check_math()
  print, ''
  print, '======================================================================'
  print, 'SUMMARY (' + topic + '): times in seconds'
  print, '======================================================================'
  print, 'case', 'DLM', 'native', 'nat/DLM', format='(a-44, a10, a10, a9)'
  foreach row, table do print, strmid(row.title, 0, 43), row.tdlm, row.tnat, $
    row.tnat/(row.tdlm > 1d-9), format='(a-44, f10.4, f10.4, f9.2)'
  nsame = 0
  foreach row, table do nsame += row.same
  print, ''
  print, 'In ' + strtrim(nsame, 2) + ' of ' + strtrim(n_elements(table), 2) + $
    ' cases the DLM and the native code returned the same results.'
  print, 'Times are wall-clock times of one run on this computer; other programs'
  print, 'running at the same time change them, so compare only large ratios.'
end

pro spd_geopack_speed_vs_dlm_02_t89_t96_t01
  compile_opt idl2
  if ~spd_geopack_speed_vs_dlm_02_have_dlm() then return
  table = list()
  print, '======================================================================'
  print, 'Speed 02: T89, T96 and T01 external field models, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'Each case repeats the same calculation with the DLM (geopack_*) and the'
  print, 'native code (spd_geopack_*) and prints both times.'

  ; Positions at 2-12 RE, sunward of X = -15 RE (fixed seed).
  seed = 12L
  n = 2000L
  r = 2d0 + 10d0*randomu(seed, n, /double)
  th = !dpi*(0.1d0 + 0.8d0*randomu(seed, n, /double))
  ph = 2d0*!dpi*randomu(seed, n, /double)
  x = r*sin(th)*cos(ph)
  y = r*sin(th)*sin(ph)
  z = r*cos(th)

  geopack_recalc, 2026, 81, 12, 0, 0
  spd_geopack_recalc, 2026, 81, 12, 0, 0
  tilt = 10d0
  print, ''
  print, 'RECALC for year 2026, day of year 81, 12:00 UT; the models use TILT = 10 deg.'

  p96 = [2d0, -20d0, 2d0, -3d0, 0, 0, 0, 0, 0, 0]
  p01 = [2d0, -20d0, 2d0, -3d0, 3d0, 4d0, 0, 0, 0, 0]
  p01s = [3d0, -60d0, 2d0, -6d0, 5d0, 8d0, 0, 0, 0, 0]
  ; Warm-up calls: the first call of each model reads its coefficients.
  ; QUIET suppresses the notice that T01 /STORM is no longer maintained.
  geopack_t96, p96, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
  spd_geopack_t96, p96, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
  geopack_t01, p01, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
  spd_geopack_t01, p01, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
  spd_geopack_t01, p01s, -5d0, 1d0, 1d0, a, b, c, tilt=tilt, /storm, /quiet

  ; name, label, PARMOD (IOPT for T89), keywords, repetitions, allowed difference
  models = list( $
    {dlm:'geopack_t89', label:'T89 (IOPT = 3)', par:3d0, storm:0b, nrep:200L, ncall:20000L, tol:1d-12}, $
    {dlm:'geopack_t96', label:'T96', par:p96, storm:0b, nrep:20L, ncall:5000L, tol:1d-6}, $
    {dlm:'geopack_t01', label:'T01', par:p01, storm:0b, nrep:5L, ncall:2000L, tol:1d-9}, $
    {dlm:'geopack_t01', label:'T01 /STORM', par:p01s, storm:1b, nrep:5L, ncall:1000L, tol:1d-9})
  foreach m, models do begin
    nat = 'spd_' + m.dlm
    if m.storm then begin
      dkeys = {tilt:tilt, storm:1, quiet:1}
      nkeys = {tilt:tilt, storm:1, quiet:1}
    endif else begin
      dkeys = {tilt:tilt}
      nkeys = {tilt:tilt}
    endelse
    ; Many positions in one call.
    t0 = systime(/seconds)
    for k = 0L, m.nrep-1 do call_procedure, m.dlm, m.par, x, y, z, bxd, byd, bzd, _extra=dkeys
    tdlm = systime(/seconds) - t0
    t0 = systime(/seconds)
    for k = 0L, m.nrep-1 do call_procedure, nat, m.par, x, y, z, bxn, byn, bzn, _extra=nkeys
    tnat = systime(/seconds) - t0
    spd_geopack_speed_vs_dlm_02_case, table, m.label + ', arrays', $
      strtrim(m.nrep, 2) + ' calls with ' + strtrim(n, 2) + ' positions each', $
      m.nrep*n, 'position', tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=m.tol
    ; One position per call.
    t0 = systime(/seconds)
    for i = 0L, m.ncall-1 do call_procedure, m.dlm, m.par, x[i mod n], y[i mod n], z[i mod n], bxd, byd, bzd, _extra=dkeys
    tdlm = systime(/seconds) - t0
    t0 = systime(/seconds)
    for i = 0L, m.ncall-1 do call_procedure, nat, m.par, x[i mod n], y[i mod n], z[i mod n], bxn, byn, bzn, _extra=nkeys
    tnat = systime(/seconds) - t0
    spd_geopack_speed_vs_dlm_02_case, table, m.label + ', one position per call', $
      strtrim(m.ncall, 2) + ' calls with one position each', m.ncall, 'call', $
      tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=m.tol
  endforeach

  spd_geopack_speed_vs_dlm_02_summary, table, 'T89, T96, T01'
end
