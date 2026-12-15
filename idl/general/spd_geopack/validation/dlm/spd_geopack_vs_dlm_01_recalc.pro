;+
; Procedure:
;     spd_geopack_vs_dlm_01_recalc
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same dipole tilt from RECALC and RECALC_08 and the
;     same CDF_EPOCH conversions from EPOCH. Each case prints the DLM result,
;     the native result, their difference and AGREE or DIFFER. A summary
;     line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_01_recalc
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     The test dates are in 1965-1999 and 2025-2029. For these years the
;     DLM's IGRF coefficients equal IGRF-14. For 2000-2024 the DLM
;     interpolates toward its 2005-2020 tables, which are rounded to 0.1 nT
;     (spd_geopack reads the IAGA table unchanged), so the tilts differ by up
;     to about 1e-4 degrees there. One such date is printed at the end for
;     information; it is not counted.
;     See the other spd_geopack_vs_dlm_* files for the other routines.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_01_recalc.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_01_have_dlm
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

; A number as short readable text.
function spd_geopack_vs_dlm_01_num, value, digits
  compile_opt idl2
  if n_elements(digits) eq 0 then digits = 12
  return, string(value, format='(g0.' + strtrim(digits, 2) + ')')
end

; Print one DLM-versus-native comparison and return 1 if they agree.
; dlm, native: [n,k] values (n cases, k named quantities). rows: n labels.
; A case agrees when its largest difference is at most TOL times the
; largest absolute DLM value of that case (with /ABSOLUTE: at most TOL).
; NaN in both counts as equal. DIGITS: significant digits printed.
; NOTE: text printed before the verdict.
function spd_geopack_vs_dlm_01_compare, title, rows, names, dlm, native, $
  unit = unit, tol = tol, show = show, digits = digits, note = note, $
  absolute = absolute
  compile_opt idl2
  if n_elements(unit) eq 0 then unit = ''
  if n_elements(tol) eq 0 then tol = 1d-12
  if n_elements(show) eq 0 then show = 5
  if n_elements(digits) eq 0 then digits = 12
  n = n_elements(rows)
  k = n_elements(names)
  d = double(dlm)
  v = double(native)
  u = (unit eq '') ? '' : ' ' + unit
  print, ''
  print, title
  for i = 0, (n < show) - 1 do begin
    if rows[i] ne '' then print, '  ' + rows[i]
    sd = ''
    sv = ''
    for j = 0, k-1 do begin
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_01_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_01_num(v[i + j*n], digits)
    endfor
    print, '    DLM:   ' + sd + u
    print, '    Native:' + sv + u
  endfor
  if n gt show then print, '  ... and ' + strtrim(n - show, 2) + $
    ' more cases, not printed but compared in the same way'
  both_nan = finite(d, /nan) and finite(v, /nan)
  diff = abs(d - v)
  diff[where(both_nan, /null)] = 0d0
  one_nan = finite(diff, /nan)
  diff[where(one_nan, /null)] = 0d0
  relative = 0d0
  for i = 0, n-1 do begin
    row = i + lindgen(k)*n
    relative >= max(diff[row])/(max(abs(d[row]), /nan) > 1d-300)
  endfor
  if keyword_set(absolute) then begin
    ok = (total(one_nan) eq 0) && (max(diff) le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_01_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_01_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_01_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_01_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_01_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_01_summary, results, topic
  compile_opt idl2
  n = n_elements(results)
  nok = long(total(results))
  print, ''
  if check_math() ne 0 then print, 'Floating-point exception flags were raised during these calls and are' + $
    ' now cleared;' + string(10b) + 'the values above were compared as returned.'
  print, '======================================================================'
  if nok eq n then print, 'RESULT (' + topic + '): all ' + strtrim(n, 2) + $
    ' comparisons AGREE. The native code reproduces the DLM.' $
  else print, 'RESULT (' + topic + '): ' + strtrim(n - nok, 2) + ' of ' + $
    strtrim(n, 2) + ' comparisons DIFFER (marked DIFFER above).'
  print, '======================================================================'
end

pro spd_geopack_vs_dlm_01_recalc
  compile_opt idl2
  if ~spd_geopack_vs_dlm_01_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 01: RECALC (dipole tilt) and EPOCH, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'RECALC sets the date and time of all later GEOPACK calls and returns'
  print, 'the dipole tilt angle (degrees). The same date is given to the DLM'
  print, '(geopack_recalc) and to the native code (spd_geopack_recalc).'

  ; year, day of year, hour, minute, second
  dates = [[1966, 45, 22, 10, 5], [1975, 100, 7, 30, 0], [1995, 172, 12, 0, 0], $
    [2025, 1, 0, 0, 0], [2026, 344, 18, 45, 30], [2029, 300, 3, 15, 10]]
  n = (size(dates, /dimensions))[1]
  rows = strarr(n)
  tdlm = dblarr(n)
  tnat = dblarr(n)
  for i = 0, n-1 do begin
    dt = dates[*, i]
    rows[i] = string(dt, format='("Year ", i4, ", day of year ", i3, ", ", i02, ":", i02, ":", i02, " UT")')
    geopack_recalc, dt[0], dt[1], dt[2], dt[3], dt[4], tilt=t
    tdlm[i] = t
    spd_geopack_recalc, dt[0], dt[1], dt[2], dt[3], dt[4], tilt=t
    tnat[i] = t
  endfor
  results = [results, spd_geopack_vs_dlm_01_compare( $
    '[1] Dipole tilt from geopack_recalc (DLM) and spd_geopack_recalc (native)', $
    rows, 'tilt', tdlm, tnat, unit='deg', tol=1d-12, show=n)]

  ; Same dates with the 2008 family, default solar wind and a given one.
  for case08 = 0, 1 do begin
    vgse = (case08 eq 0) ? [-400d0, 0d0, 0d0] : [-450d0, 20d0, -10d0]
    for i = 0, n-1 do begin
      dt = dates[*, i]
      geopack_recalc_08, dt[0], dt[1], dt[2], dt[3], dt[4], tilt=t, vgse=vgse, /quiet
      tdlm[i] = t
      spd_geopack_recalc_08, dt[0], dt[1], dt[2], dt[3], dt[4], tilt=t, vgse=vgse, /quiet
      tnat[i] = t
    endfor
    title = '[' + strtrim(2 + case08, 2) + '] Dipole tilt from geopack_recalc_08 and ' + $
      'spd_geopack_recalc_08, solar wind VGSE = [' + $
      strjoin(strtrim(string(vgse, format='(f0.1)'), 2), ', ') + '] km/s'
    ; A non-radial VGSE is given in GSE, and the DLM's GSE frame is turned by
    ; about 9e-11 rad (see spd_geopack_vs_dlm_02_conv_coord), hence the
    ; larger tolerance.
    if case08 eq 0 then note = [] else note = ['the GSW axis follows VGSE, which is given in GSE. GEOPACK converts', $
      'the obliquity of the ecliptic with 57.2957795 deg/rad, spd_geopack with', $
      '57.295779513, which turns the DLM''s GSE frame by about 9e-11 rad.', $
      'The tilts then differ by about 1e-9 relative, so 1e-8 is allowed here.']
    results = [results, spd_geopack_vs_dlm_01_compare(title, rows, 'tilt', $
      tdlm, tnat, unit='deg', tol=(case08 eq 0) ? 1d-12 : 1d-8, show=2, note=note)]
  endfor

  ; Calendar date form (/DATE: month and day in place of day of year).
  geopack_recalc, 2026, 12, 10, 14, 30, 0, /date, tilt=t1
  spd_geopack_recalc, 2026, 12, 10, 14, 30, 0, /date, tilt=t2
  results = [results, spd_geopack_vs_dlm_01_compare( $
    '[4] Dipole tilt with /DATE (month and day instead of day of year)', $
    '10 December 2026, 14:30:00 UT', 'tilt', t1, t2, unit='deg', tol=1d-12)]

  ; EPOCH: calendar to CDF_EPOCH milliseconds and back.
  print, ''
  print, 'EPOCH converts between calendar time and CDF_EPOCH (milliseconds since'
  print, 'year 0). Both directions are compared.'
  yr = [1970L, 1995L, 2000L, 2024L, 2026L, 2026L]
  mo = [1L, 6L, 2L, 2L, 12L, 7L]
  dy = [1L, 21L, 29L, 29L, 10L, 4L]
  hr = [0L, 12L, 23L, 6L, 14L, 9L]
  mi = [0L, 30L, 59L, 15L, 30L, 5L]
  se = [0L, 15L, 59L, 0L, 0L, 7L]
  ms = [0L, 500L, 999L, 1L, 0L, 250L]
  rows = strarr(n_elements(yr))
  foreach y, yr, i do rows[i] = string(y, mo[i], dy[i], hr[i], mi[i], se[i], ms[i], $
    format='(i4, "-", i02, "-", i02, " ", i02, ":", i02, ":", i02, ".", i03)')
  geopack_epoch, edlm, yr, mo, dy, hr, mi, se, ms, /compute_epoch
  spd_geopack_epoch, enat, yr, mo, dy, hr, mi, se, ms, /compute_epoch
  results = [results, spd_geopack_vs_dlm_01_compare( $
    '[5] Calendar time to CDF_EPOCH (/COMPUTE_EPOCH)', rows, 'epoch', $
    edlm, enat, unit='ms', tol=0d0, show=3, digits=16)]

  ; Day-of-year form of the same times.
  doy = julday(mo, dy, yr) - julday(1, 1, yr) + 1
  geopack_epoch, edlm, yr, doy, hr, mi, se, ms, /compute_epoch, /doy
  spd_geopack_epoch, enat, yr, doy, hr, mi, se, ms, /compute_epoch, /doy
  results = [results, spd_geopack_vs_dlm_01_compare( $
    '[6] Year and day of year to CDF_EPOCH (/COMPUTE_EPOCH, /DOY)', $
    rows + ' (day of year ' + strtrim(doy, 2) + ')', 'epoch', edlm, enat, $
    unit='ms', tol=0d0, show=3, digits=16)]

  ; And back to calendar components.
  geopack_epoch, edlm, y1, m1, d1, h1, n1, s1, x1, /breakdown_epoch
  spd_geopack_epoch, edlm, y2, m2, d2, h2, n2, s2, x2, /breakdown_epoch
  results = [results, spd_geopack_vs_dlm_01_compare( $
    '[7] CDF_EPOCH back to calendar components (/BREAKDOWN_EPOCH)', $
    'epoch = ' + string(edlm, format='(f0.1)') + ' ms', $
    ['year', 'month', 'day', 'hour', 'min', 'sec', 'msec'], $
    [[y1], [m1], [d1], [h1], [n1], [s1], [x1]], $
    [[y2], [m2], [d2], [h2], [n2], [s2], [x2]], tol=0d0, show=3)]

  ; Information only: a year where the DLM's IGRF table is rounded.
  geopack_recalc, 2010, 100, 7, 30, 0, tilt=t1
  spd_geopack_recalc, 2010, 100, 7, 30, 0, tilt=t2
  print, ''
  print, 'For information (not counted): year 2010, day 100, 07:30:00 UT'
  print, '    DLM:     tilt = ' + spd_geopack_vs_dlm_01_num(t1) + ' deg'
  print, '    Native:  tilt = ' + spd_geopack_vs_dlm_01_num(t2) + ' deg'
  print, '  Difference ' + spd_geopack_vs_dlm_01_num(abs(t1 - t2), 2) + $
    ' deg. Expected: the DLM''s IGRF tables for 2005-2020 are rounded to'
  print, '  0.1 nT, while spd_geopack uses the IGRF-14 coefficients as published.'

  spd_geopack_vs_dlm_01_summary, results, 'RECALC and EPOCH'
end
