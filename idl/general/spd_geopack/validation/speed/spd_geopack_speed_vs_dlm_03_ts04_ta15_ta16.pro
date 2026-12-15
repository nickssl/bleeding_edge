;+
; Procedure:
;     spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16
;
; Purpose:
;     Compare the speed of the native spd_geopack code and the GEOPACK DLM
;     for the external field models TS04 (TS05), TA15B, TA15N and TA16:
;     many positions in one call, and one position per call. Each case runs
;     the same calculation with both, prints the time of each, the time per
;     position or per call and the ratio native/DLM, and checks that both
;     returned the same results. A table of all cases ends the output. The
;     whole run takes a few seconds.
;
; Calling Sequence:
;     spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16
;     spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16, ta16_path=dir
;
; Keywords:
;     ta16_path: The directory with TA16_RBF.par for the DLM's
;         geopack_ta16_setpath (for example 'ta16 coefficients' of the DLM
;         distribution). Without it the DLM uses the environment variable
;         GEOPACK_TA16_PATH; if that is not set either, TA16 is skipped.
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Times are wall-clock times of one run; other programs running on the
;     computer change them. The DLM model routines accept one 10-element
;     PARMOD per call, so both use one PARMOD for all positions. TS04 is
;     timed with the full model (IOPGEN = 0): the DLM's partial fields can
;     depend on the previous call (spd_geopack_ts04 header). Positions are at
;     2-12 RE and sunward of X = -15 RE; inputs come from a fixed random
;     seed. The allowed relative difference of the results is 1e-8 (see
;     validation/dlm/spd_geopack_vs_dlm_07_ts04_ts07.pro and
;     spd_geopack_vs_dlm_08_ta15_ta16.pro).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/speed/spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_speed_vs_dlm_03_have_dlm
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
function spd_geopack_speed_vs_dlm_03_time, seconds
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
pro spd_geopack_speed_vs_dlm_03_case, table, title, what, count, item, tdlm, tnat, $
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
  print, '    DLM:     ' + spd_geopack_speed_vs_dlm_03_time(tdlm) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_03_time(tdlm/count) + ' per ' + item
  print, '    Native:  ' + spd_geopack_speed_vs_dlm_03_time(tnat) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_03_time(tnat/count) + ' per ' + item
  print, '  Ratio of times native/DLM: ' + string(tnat/(tdlm > 1d-9), format='(f0.2)')
  print, '  Results: ' + (same ? 'the same' : 'NOT the same') + $
    ' (largest relative difference ' + string(relative, format='(g0.2)') + $
    ', allowed ' + string(tol, format='(g0.2)') + ')'
  table.add, {title:title, tdlm:tdlm, tnat:tnat, same:same}
end

; Print the table of all cases. Also clear IDL's floating-point flags, which
; some DLM routines set internally, so that IDL does not print an unexplained
; error message at the end.
pro spd_geopack_speed_vs_dlm_03_summary, table, topic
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

pro spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16, ta16_path = ta16_path
  compile_opt idl2
  if ~spd_geopack_speed_vs_dlm_03_have_dlm() then return
  table = list()
  print, '======================================================================'
  print, 'Speed 03: TS04, TA15B, TA15N and TA16 models, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'Each case repeats the same calculation with the DLM (geopack_*) and the'
  print, 'native code (spd_geopack_*) and prints both times.'

  have_ta16 = 1b
  if n_elements(ta16_path) gt 0 then begin
    dir = ta16_path
    if ~strmatch(dir, '*' + path_sep()) then dir += path_sep()
    geopack_ta16_setpath, dir
  endif else if getenv('GEOPACK_TA16_PATH') eq '' then have_ta16 = 0b

  ; Positions at 2-12 RE, sunward of X = -15 RE (fixed seed).
  seed = 13L
  n = 1000L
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

  p04 = [2d0, -20d0, 2d0, -3d0, 0.3d0, 0.4d0, 0.5d0, 0.6d0, 0.7d0, 0.8d0]
  p15 = [2d0, 2d0, -3d0, 1d0, 0, 0, 0, 0, 0, 0]
  p16 = [2d0, -20d0, 1d0, 2d0, 0, 0, 0, 0, 0, 0]
  models = list( $
    {dlm:'geopack_ts04', label:'TS04', par:p04, nrep:5L, ncall:1000L}, $
    {dlm:'geopack_ta15b', label:'TA15B', par:p15, nrep:5L, ncall:1000L}, $
    {dlm:'geopack_ta15n', label:'TA15N', par:p15, nrep:5L, ncall:1000L})
  if have_ta16 then models.add, {dlm:'geopack_ta16', label:'TA16', par:p16, nrep:3L, ncall:1000L}

  foreach m, models do begin
    nat = 'spd_' + m.dlm
    ; Warm-up call: the first call of each model reads its coefficients.
    call_procedure, m.dlm, m.par, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
    call_procedure, nat, m.par, -5d0, 1d0, 1d0, a, b, c, tilt=tilt
    ; Many positions in one call.
    t0 = systime(/seconds)
    for k = 0L, m.nrep-1 do call_procedure, m.dlm, m.par, x, y, z, bxd, byd, bzd, tilt=tilt
    tdlm = systime(/seconds) - t0
    t0 = systime(/seconds)
    for k = 0L, m.nrep-1 do call_procedure, nat, m.par, x, y, z, bxn, byn, bzn, tilt=tilt
    tnat = systime(/seconds) - t0
    spd_geopack_speed_vs_dlm_03_case, table, m.label + ', arrays', $
      strtrim(m.nrep, 2) + ' call' + ((m.nrep gt 1) ? 's' : '') + ' with ' + $
      strtrim(n, 2) + ' positions each', m.nrep*n, 'position', tdlm, tnat, $
      [bxd, byd, bzd], [bxn, byn, bzn], tol=1d-8
    ; One position per call.
    t0 = systime(/seconds)
    for i = 0L, m.ncall-1 do call_procedure, m.dlm, m.par, x[i mod n], y[i mod n], z[i mod n], $
      bxd, byd, bzd, tilt=tilt
    tdlm = systime(/seconds) - t0
    t0 = systime(/seconds)
    for i = 0L, m.ncall-1 do call_procedure, nat, m.par, x[i mod n], y[i mod n], z[i mod n], $
      bxn, byn, bzn, tilt=tilt
    tnat = systime(/seconds) - t0
    spd_geopack_speed_vs_dlm_03_case, table, m.label + ', one position per call', $
      strtrim(m.ncall, 2) + ' calls with one position each', m.ncall, 'call', $
      tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=1d-8
  endforeach

  if ~have_ta16 then begin
    print, ''
    print, 'TA16 skipped: the DLM''s TA16 needs its coefficient file TA16_RBF.par:'
    print, '  spd_geopack_speed_vs_dlm_03_ts04_ta15_ta16, ta16_path=''.../ta16 coefficients/'''
    print, '  (or set the environment variable GEOPACK_TA16_PATH).'
  endif
  spd_geopack_speed_vs_dlm_03_summary, table, have_ta16 ? 'TS04, TA15B, TA15N, TA16' : $
    'TS04, TA15B, TA15N (TA16 skipped)'
end
