;+
; Procedure:
;     spd_geopack_speed_vs_dlm_01_coordinates
;
; Purpose:
;     Compare the speed of the native spd_geopack code and the GEOPACK DLM
;     for RECALC, CONV_COORD, IGRF_GSM, IGRF_GEO and DIP. Each case runs
;     the same calculation with both, prints the time of each, the time
;     per call or per position and the ratio native/DLM, and checks that
;     both returned the same results. A table of all cases ends the output.
;     The whole run takes a few seconds.
;
; Calling Sequence:
;     spd_geopack_speed_vs_dlm_01_coordinates
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Times are wall-clock times of one run; other programs running on the
;     computer change them. The dates are in 2025-2029, where the DLM's IGRF
;     coefficients equal IGRF-14 (see
;     validation/dlm/spd_geopack_vs_dlm_01_recalc.pro), so both compute the
;     same results. Inputs come from a fixed random seed.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/speed/spd_geopack_speed_vs_dlm_01_coordinates.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_speed_vs_dlm_01_have_dlm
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
function spd_geopack_speed_vs_dlm_01_time, seconds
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
pro spd_geopack_speed_vs_dlm_01_case, table, title, what, count, item, tdlm, tnat, $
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
  print, '    DLM:     ' + spd_geopack_speed_vs_dlm_01_time(tdlm) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_01_time(tdlm/count) + ' per ' + item
  print, '    Native:  ' + spd_geopack_speed_vs_dlm_01_time(tnat) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_01_time(tnat/count) + ' per ' + item
  print, '  Ratio of times native/DLM: ' + string(tnat/(tdlm > 1d-9), format='(f0.2)')
  print, '  Results: ' + (same ? 'the same' : 'NOT the same') + $
    ' (largest relative difference ' + string(relative, format='(g0.2)') + $
    ', allowed ' + string(tol, format='(g0.2)') + ')'
  table.add, {title:title, tdlm:tdlm, tnat:tnat, same:same}
end

; Print the table of all cases. Also clear IDL's floating-point flags, which
; some DLM routines set internally, so that IDL does not print an unexplained
; error message at the end.
pro spd_geopack_speed_vs_dlm_01_summary, table, topic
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

pro spd_geopack_speed_vs_dlm_01_coordinates
  compile_opt idl2
  if ~spd_geopack_speed_vs_dlm_01_have_dlm() then return
  table = list()
  print, '======================================================================'
  print, 'Speed 01: RECALC, coordinate transformations and internal field,'
  print, 'DLM versus native'
  print, '======================================================================'
  print, 'Each case repeats the same calculation with the DLM (geopack_*) and the'
  print, 'native code (spd_geopack_*) and prints both times.'

  ; Inputs: positions at 1-10 RE in all directions (fixed seed).
  seed = 11L
  n = 20000L
  r = 1d0 + 9d0*randomu(seed, n, /double)
  th = !dpi*randomu(seed, n, /double)
  ph = 2d0*!dpi*randomu(seed, n, /double)
  x = r*sin(th)*cos(ph)
  y = r*sin(th)*sin(ph)
  z = r*cos(th)

  ; ---- RECALC: one time per call.
  ncall = 5000L
  yr = 2025L + (lindgen(ncall) mod 5)
  doy = 1L + (lindgen(ncall)*7L) mod 365L
  hr = lindgen(ncall) mod 24L
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do geopack_recalc, yr[i], doy[i], hr[i], 30, 0, tilt=td
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do spd_geopack_recalc, yr[i], doy[i], hr[i], 30, 0, tilt=tn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'RECALC, one date per call', $
    strtrim(ncall, 2) + ' calls, dates in 2025-2029', ncall, 'call', tdlm, tnat, td, tn

  geopack_recalc, 2026, 344, 18, 45, 30
  spd_geopack_recalc, 2026, 344, 18, 45, 30

  ; ---- CONV_COORD: arrays and single vectors.
  nrep = 100L
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_conv_coord, x, y, z, xd, yd, zd, /from_geo, /to_gsm
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_conv_coord, x, y, z, xn, yn, zn, /from_geo, /to_gsm
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'CONV_COORD GEO -> GSM, arrays', $
    strtrim(nrep, 2) + ' calls with ' + strtrim(n, 2) + ' vectors each', nrep*n, 'vector', $
    tdlm, tnat, [xd, yd, zd], [xn, yn, zn], tol=1d-12

  ncall = 10000L
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do geopack_conv_coord, x[i], y[i], z[i], xd, yd, zd, /from_gse, /to_sm
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do spd_geopack_conv_coord, x[i], y[i], z[i], xn, yn, zn, /from_gse, /to_sm
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'CONV_COORD GSE -> SM, one vector per call', $
    strtrim(ncall, 2) + ' calls with one vector each', ncall, 'call', $
    tdlm, tnat, [xd, yd, zd], [xn, yn, zn], tol=1d-9

  ; ---- Internal field.
  nrep = 20L
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_igrf_gsm, x, y, z, bxd, byd, bzd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_igrf_gsm, x, y, z, bxn, byn, bzn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'IGRF_GSM, arrays', $
    strtrim(nrep, 2) + ' calls with ' + strtrim(n, 2) + ' positions each', nrep*n, 'position', $
    tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=1d-12

  ncall = 10000L
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do geopack_igrf_gsm, x[i], y[i], z[i], bxd, byd, bzd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for i = 0L, ncall-1 do spd_geopack_igrf_gsm, x[i], y[i], z[i], bxn, byn, bzn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'IGRF_GSM, one position per call', $
    strtrim(ncall, 2) + ' calls with one position each', ncall, 'call', $
    tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=1d-12

  nrep = 20L
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_igrf_geo, r, th, ph, brd, btd, bpd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_igrf_geo, r, th, ph, brn, btn, bpn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'IGRF_GEO, arrays', $
    strtrim(nrep, 2) + ' calls with ' + strtrim(n, 2) + ' positions each', nrep*n, 'position', $
    tdlm, tnat, [brd, btd, bpd], [brn, btn, bpn], tol=1d-12

  nrep = 100L
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do geopack_dip, x, y, z, bxd, byd, bzd
  tdlm = systime(/seconds) - t0
  t0 = systime(/seconds)
  for k = 0L, nrep-1 do spd_geopack_dip, x, y, z, bxn, byn, bzn
  tnat = systime(/seconds) - t0
  spd_geopack_speed_vs_dlm_01_case, table, 'DIP (dipole field), arrays', $
    strtrim(nrep, 2) + ' calls with ' + strtrim(n, 2) + ' positions each', nrep*n, 'position', $
    tdlm, tnat, [bxd, byd, bzd], [bxn, byn, bzn], tol=1d-12

  spd_geopack_speed_vs_dlm_01_summary, table, 'RECALC, CONV_COORD, IGRF, DIP'
end
