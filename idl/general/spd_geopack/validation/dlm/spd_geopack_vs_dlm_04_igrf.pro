;+
; Procedure:
;     spd_geopack_vs_dlm_04_igrf
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same internal magnetic field: IGRF_GEO,
;     IGRF_GSM and DIP (2005 family) and IGRF_GEO_08, IGRF_GSW_08 and DIP_08
;     (2008 family), at two dates. Each case prints the DLM result, the
;     native result, their difference and AGREE or DIFFER. A summary line at
;     the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_04_igrf
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     The dates are in 1995 and 2026, years in which the DLM's IGRF
;     coefficients equal IGRF-14. For 2000-2024 the DLM's tables for
;     2005-2020 are rounded to 0.1 nT, which changes the field by up to
;     about 5 nT at the surface; one such case is printed at the end for
;     information and is not counted.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_04_igrf.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_04_have_dlm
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
function spd_geopack_vs_dlm_04_num, value, digits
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
function spd_geopack_vs_dlm_04_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_04_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_04_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_04_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_04_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_04_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_04_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_04_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_04_summary, results, topic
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

pro spd_geopack_vs_dlm_04_igrf
  compile_opt idl2
  if ~spd_geopack_vs_dlm_04_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 04: IGRF and dipole field, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'The field (nT) is computed by the DLM (geopack_*) and by the native code'
  print, '(spd_geopack_*) at the same points after RECALC for the same time.'

  ; Geographic spherical points: r (RE), colatitude and east longitude (deg).
  r = [1d0, 1d0, 1d0, 1.5d0, 3d0, 6.6d0, 1.02d0, 2d0]
  colat = [90d0, 108.75d0, 5d0, 45d0, 135d0, 80d0, 170d0, 60d0]
  elon = [0d0, 112.5d0, 270d0, 30d0, 200d0, 315d0, 45d0, 150d0]
  grow = strarr(n_elements(r))
  for i = 0, n_elements(r)-1 do grow[i] = 'r = ' + string(r[i], format='(f0.2)') + $
    ' RE, colatitude ' + string(colat[i], format='(f0.2)') + ' deg, east longitude ' + $
    string(elon[i], format='(f0.1)') + ' deg:'
  ; GSM (GSW) Cartesian points in RE.
  x = [1d0, -1.5d0, 3d0, -5d0, 6.6d0, 0d0, -8d0, 2d0]
  y = [0d0, 1d0, -2d0, 1d0, 0.5d0, 4d0, -3d0, -1d0]
  z = [0.5d0, -1d0, 1d0, 2d0, 1.2d0, -3d0, 1d0, 1.5d0]
  crow = strarr(n_elements(x))
  for i = 0, n_elements(x)-1 do crow[i] = '(' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'

  dates = [[1995, 172, 12, 0, 0], [2026, 344, 18, 45, 30]]
  for k = 0, 1 do begin
    dt = dates[*, k]
    when = 'year ' + strtrim(dt[0], 2) + ', day of year ' + strtrim(dt[1], 2) + ', ' + $
      string(dt[2:4], format='(i02, ":", i02, ":", i02)') + ' UT'
    foreach suffix, ['', '_08'] do begin
      print, ''
      print, '----------------------------------------------------------------------'
      print, ((suffix eq '') ? 'GEOPACK 2005 family' : 'GEOPACK 2008 family') + ', ' + when
      print, '----------------------------------------------------------------------'
      if suffix eq '' then begin
        geopack_recalc, dt[0], dt[1], dt[2], dt[3], dt[4]
        spd_geopack_recalc, dt[0], dt[1], dt[2], dt[3], dt[4]
      endif else begin
        geopack_recalc_08, dt[0], dt[1], dt[2], dt[3], dt[4], vgse=[-400d0, 0d0, 0d0], /quiet
        spd_geopack_recalc_08, dt[0], dt[1], dt[2], dt[3], dt[4], vgse=[-400d0, 0d0, 0d0], /quiet
      endelse

      ; IGRF in geographic spherical components, radians and degrees.
      dlm = 'geopack_igrf_geo' + suffix
      nat = 'spd_' + dlm
      th = colat*!dpi/180d0
      ph = elon*!dpi/180d0
      call_procedure, dlm, r, th, ph, brd, btd, bpd
      call_procedure, nat, r, th, ph, brn, btn, bpn
      results = [results, spd_geopack_vs_dlm_04_compare( $
        dlm + ' and ' + nat + ' (geographic Br, Btheta, Bphi)', grow, $
        ['Br', 'Btheta', 'Bphi'], [[brd], [btd], [bpd]], [[brn], [btn], [bpn]], $
        unit='nT', show=2)]
      tc = colat
      pc = elon
      call_procedure, dlm, r, tc, pc, brd, btd, bpd, /degree
      call_procedure, nat, r, colat, elon, brn, btn, bpn, /degree
      results = [results, spd_geopack_vs_dlm_04_compare( $
        dlm + ' and ' + nat + ', the same with /DEGREE', grow, $
        ['Br', 'Btheta', 'Bphi'], [[brd], [btd], [bpd]], [[brn], [btn], [bpn]], $
        unit='nT', show=0)]

      ; IGRF in GSM (GSW for the 2008 family) Cartesian components.
      dlm = (suffix eq '') ? 'geopack_igrf_gsm' : 'geopack_igrf_gsw_08'
      nat = 'spd_' + dlm
      frame = (suffix eq '') ? 'GSM' : 'GSW'
      call_procedure, dlm, x, y, z, bxd, byd, bzd
      call_procedure, nat, x, y, z, bxn, byn, bzn
      results = [results, spd_geopack_vs_dlm_04_compare( $
        dlm + ' and ' + nat + ' (IGRF at ' + frame + ' positions)', frame + ' ' + crow, $
        ['Bx', 'By', 'Bz'], [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2)]

      ; Centered dipole.
      dlm = 'geopack_dip' + suffix
      nat = 'spd_' + dlm
      call_procedure, dlm, x, y, z, bxd, byd, bzd
      call_procedure, nat, x, y, z, bxn, byn, bzn
      results = [results, spd_geopack_vs_dlm_04_compare( $
        dlm + ' and ' + nat + ' (dipole at ' + frame + ' positions)', frame + ' ' + crow, $
        ['Bx', 'By', 'Bz'], [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2)]
    endforeach
  endfor

  ; Information only: a year where the DLM's IGRF table is rounded.
  geopack_recalc, 2010, 1, 0, 0, 0
  spd_geopack_recalc, 2010, 1, 0, 0, 0
  geopack_igrf_geo, 1d0, 108.75d0*!dpi/180d0, 112.5d0*!dpi/180d0, a, b, c
  spd_geopack_igrf_geo, 1d0, 108.75d0*!dpi/180d0, 112.5d0*!dpi/180d0, a1, b1, c1
  print, ''
  print, 'For information (not counted): 1 January 2010, r = 1 RE, colatitude'
  print, '108.75 deg, east longitude 112.5 deg (geopack_igrf_geo, spd_geopack_igrf_geo)'
  print, '    DLM:     Br = ' + spd_geopack_vs_dlm_04_num(a) + '  Btheta = ' + $
    spd_geopack_vs_dlm_04_num(b) + '  Bphi = ' + spd_geopack_vs_dlm_04_num(c) + ' nT'
  print, '    Native:  Br = ' + spd_geopack_vs_dlm_04_num(a1) + '  Btheta = ' + $
    spd_geopack_vs_dlm_04_num(b1) + '  Bphi = ' + spd_geopack_vs_dlm_04_num(c1) + ' nT'
  print, '  Difference ' + spd_geopack_vs_dlm_04_num(sqrt((a-a1)^2 + (b-b1)^2 + (c-c1)^2), 3) + $
    ' nT. Expected: the DLM''s IGRF table for 2010 is rounded to 0.1 nT'
  print, '  (and its g(9,3) is -5.8 instead of -5.27); spd_geopack uses IGRF-14 as published.'

  spd_geopack_vs_dlm_04_summary, results, 'IGRF and dipole'
end
