;+
; Procedure:
;     spd_geopack_speed_vs_dlm_05_indices_mgnp
;
; Purpose:
;     Compare the speed of the native spd_geopack code and the GEOPACK DLM
;     for the solar wind driving indices (GETB, GETN, GETG, GETG /STORM,
;     GETSYMHC) over one year of five-minute samples, and for the
;     magnetopause models (T96_MGNP, SHUETAL_MGNP) at many positions. Each
;     case runs the same calculation with both, prints the time of each,
;     the time per sample or position and the ratio native/DLM, and checks
;     that both returned the same results. A table of all cases ends the
;     output. The whole run takes a few seconds.
;
; Calling Sequence:
;     spd_geopack_speed_vs_dlm_05_indices_mgnp
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Times are wall-clock times of one run; other programs running on the
;     computer change them. Inputs come from a fixed random seed. Only
;     cases in which the DLM and the native code compute the same quantity
;     are timed (see validation/dlm/spd_geopack_vs_dlm_10_indices_mgnp.pro):
;     - GETG: IMF By > 0 in the whole series, because the DLM returns a
;       negative G1 for By < 0.
;     - GETSYMHC: the native index is centered on its sample, the DLM's
;       trails by three samples, so the results are compared with that
;       shift.
;     - GETW is not timed: the native W1-W6 follow Prepare_input_4.f, which
;       the DLM does not (spd_geopack_getw header).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/speed/spd_geopack_speed_vs_dlm_05_indices_mgnp.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_speed_vs_dlm_05_have_dlm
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
function spd_geopack_speed_vs_dlm_05_time, seconds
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
pro spd_geopack_speed_vs_dlm_05_case, table, title, what, count, item, tdlm, tnat, $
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
  print, '    DLM:     ' + spd_geopack_speed_vs_dlm_05_time(tdlm) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_05_time(tdlm/count) + ' per ' + item
  print, '    Native:  ' + spd_geopack_speed_vs_dlm_05_time(tnat) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_05_time(tnat/count) + ' per ' + item
  print, '  Ratio of times native/DLM: ' + string(tnat/(tdlm > 1d-9), format='(f0.2)')
  print, '  Results: ' + (same ? 'the same' : 'NOT the same') + $
    ' (largest relative difference ' + string(relative, format='(g0.2)') + $
    ', allowed ' + string(tol, format='(g0.2)') + ')'
  table.add, {title:title, tdlm:tdlm, tnat:tnat, same:same}
end

; Print the table of all cases. Also clear IDL's floating-point flags, which
; some DLM routines set internally, so that IDL does not print an unexplained
; error message at the end.
pro spd_geopack_speed_vs_dlm_05_summary, table, topic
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

pro spd_geopack_speed_vs_dlm_05_indices_mgnp
  compile_opt idl2
  if ~spd_geopack_speed_vs_dlm_05_have_dlm() then return
  table = list()
  print, '======================================================================'
  print, 'Speed 05: solar wind indices and magnetopause, DLM versus native'
  print, '======================================================================'
  print, 'Each case repeats the same calculation with the DLM (geopack_*) and the'
  print, 'native code (spd_geopack_*) and prints both times.'

  ; One year of five-minute samples (fixed seed).
  seed = 15L
  n = 105120L
  nsw = 1d0 + 9d0*randomu(seed, n, /double)
  vsw = 300d0 + 350d0*randomu(seed, n, /double)
  by = 0.5d0 + 5.5d0*randomu(seed, n, /double)
  bz = -6d0 + 12d0*randomu(seed, n, /double)
  symh = -80d0*randomu(seed, n, /double)
  pdyn = 1.94d-6*nsw*vsw^2
  print, ''
  print, 'Indices: ' + strtrim(n, 2) + ' five-minute samples (one year) of density'
  print, '(1-10 cm^-3), speed (300-650 km/s), IMF By (0.5-6 nT, positive for GETG),'
  print, 'IMF Bz (-6 to +6 nT) and SYM-H (-80 to 0 nT).'

  nrep = 20L
  what = strtrim(nrep, 2) + ' calls with ' + strtrim(n, 2) + ' samples each'

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_getb, nsw, vsw, by, bz, xd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_getb, nsw, vsw, by, bz, xn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'GETB (B-index)', what, nrep*n, 'sample', $
    tdlm, tnat, xd, xn, tol=1d-12

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_getn, vsw, by, bz, xd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_getn, vsw, by, bz, xn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'GETN (N-index)', what, nrep*n, 'sample', $
    tdlm, tnat, xd, xn, tol=1d-12

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_getg, vsw, by, bz, xd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_getg, vsw, by, bz, xn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'GETG (T01 G1, G2; IMF By > 0)', what, nrep*n, $
    'sample', tdlm, tnat, xd, xn, tol=1d-12

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_getg, nsw, vsw, bz, xd, /storm
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_getg, nsw, vsw, bz, xn, /storm
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'GETG /STORM (G2, G3)', what, nrep*n, 'sample', $
    tdlm, tnat, xd, xn, tol=1d-12

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_getsymhc, symh, pdyn, xd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_getsymhc, symh, pdyn, xn
  tnat = systime(/seconds) - t0
  print, ''
  print, 'GETSYMHC: the DLM''s index trails the native one by three samples, so'
  print, 'DLM sample i+3 is compared with native sample i.'
  spd_geopack_speed_vs_dlm_05_case, table, 'GETSYMHC (pressure-corrected SYM-H)', what, $
    nrep*n, 'sample', tdlm, tnat, xd[6:n-1], xn[3:n-4], tol=1d-12

  print, ''
  print, 'GETW is not timed: spd_geopack follows Tsyganenko''s Prepare_input_4.f'
  print, '(density times 1.16, TS04c.for fit parameters), the DLM does not.'

  ; ---- Magnetopause: one solar wind value per position (the DLM needs as
  ; many as positions), positions at 2-25 RE in all directions.
  np = 20000L
  r = 2d0 + 23d0*randomu(seed, np, /double)
  th = !dpi*randomu(seed, np, /double)
  ph = 2d0*!dpi*randomu(seed, np, /double)
  x = r*sin(th)*cos(ph)
  y = r*sin(th)*sin(ph)
  z = r*cos(th)
  den = nsw[0:np-1]
  vel = vsw[0:np-1]
  bzi = bz[0:np-1]
  geopack_recalc, 2026, 81, 12, 0, 0
  spd_geopack_recalc, 2026, 81, 12, 0, 0
  print, ''
  print, 'Magnetopause: ' + strtrim(np, 2) + ' positions at 2-25 RE, each with its own'
  print, 'solar wind density, speed and IMF Bz from the series above.'
  nrep = 30L
  what = strtrim(nrep, 2) + ' calls with ' + strtrim(np, 2) + ' positions each'

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_t96_mgnp, den, vel, x, y, z, xmd, ymd, zmd, dd, idd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_t96_mgnp, den, vel, x, y, z, xmn, ymn, zmn, dn, idn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'T96_MGNP', what, nrep*np, 'position', $
    tdlm, tnat, [xmd, ymd, zmd, dd, idd], [xmn, ymn, zmn, dn, idn], tol=1d-9

  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_shuetal_mgnp, den, vel, bzi, x, y, z, xmd, ymd, zmd, dd, idd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_shuetal_mgnp, den, vel, bzi, x, y, z, xmn, ymn, zmn, dn, idn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_05_case, table, 'SHUETAL_MGNP', what, nrep*np, 'position', $
    tdlm, tnat, [xmd, ymd, zmd, dd, idd], [xmn, ymn, zmn, dn, idn], tol=1d-9

  spd_geopack_speed_vs_dlm_05_summary, table, 'indices and magnetopause'
end
