;+
; Procedure:
;     spd_geopack_vs_dlm_03_sphcar
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same results for the coordinate utilities:
;     SPHCAR (spherical <-> Cartesian positions), BSPCAR and BCARSP
;     (spherical <-> Cartesian vector components), each in the 2005 and
;     2008 families and in radians and degrees, and GEODGEO_08 (geodetic
;     <-> geocentric). Each case prints the DLM result, the native result,
;     their difference and AGREE or DIFFER. A summary line at the end gives
;     the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_03_sphcar
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     These routines do not depend on the date. Angle inputs are passed to
;     the DLM as copies, because with /DEGREE the DLM converts
;     double-precision angle inputs to radians in place.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_03_sphcar.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_03_have_dlm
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
function spd_geopack_vs_dlm_03_num, value, digits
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
function spd_geopack_vs_dlm_03_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_03_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_03_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_03_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_03_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_03_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_03_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_03_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_03_summary, results, topic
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

pro spd_geopack_vs_dlm_03_sphcar
  compile_opt idl2
  if ~spd_geopack_vs_dlm_03_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 03: SPHCAR, BSPCAR, BCARSP and GEODGEO_08, DLM versus native'
  print, '======================================================================'
  print, 'Each routine is called with the same inputs in the DLM (geopack_*) and'
  print, 'in the native code (spd_geopack_*). Several inputs are compared per case;'
  print, 'the first ones are printed.'

  ; Spherical positions: radius, colatitude and longitude (degrees).
  r = [1d0, 2.5d0, 6.6d0, 10d0, 1.2d0, 4d0]
  theta_deg = [10d0, 45d0, 90d0, 120d0, 170d0, 63.5d0]
  phi_deg = [0d0, 30d0, 135d0, 200d0, 300d0, 359d0]
  theta = theta_deg*!dpi/180d0
  phi = phi_deg*!dpi/180d0
  n = n_elements(r)
  srow = strarr(n)
  for i = 0, n-1 do srow[i] = 'r = ' + string(r[i], format='(f0.2)') + $
    ' RE, colatitude ' + string(theta_deg[i], format='(f0.1)') + $
    ' deg, longitude ' + string(phi_deg[i], format='(f0.1)') + ' deg:'
  ; Cartesian positions and field vectors.
  x = [1d0, 0.3d0, -5d0, 6.6d0, -10d0, 2.5d0]
  y = [0.2d0, 1d0, 2d0, 0.5d0, 3d0, -7d0]
  z = [0.1d0, -0.4d0, -1d0, 1.2d0, -2d0, 4d0]
  bx = [120d0, -35d0, 18.5d0, -2d0, 7d0, 400d0]
  by = [-60d0, 12d0, 4d0, 33d0, -1.5d0, -250d0]
  bz = [300d0, 80d0, -65d0, 90d0, 10d0, -1000d0]
  crow = strarr(n)
  for i = 0, n-1 do crow[i] = 'position (' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'
  vrow = strarr(n)
  for i = 0, n-1 do vrow[i] = 'at (' + strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + $
    ') RE, B = (' + strjoin(string([bx[i], by[i], bz[i]], format='(f0.1)'), ', ') + ') nT:'
  brow = strarr(n)
  for i = 0, n-1 do brow[i] = 'colatitude ' + string(theta_deg[i], format='(f0.1)') + $
    ' deg, longitude ' + string(phi_deg[i], format='(f0.1)') + ' deg, (Br, Btheta, Bphi) = (' + $
    strjoin(string([bz[i], bx[i], by[i]], format='(f0.1)'), ', ') + ') nT:'

  foreach suffix, ['', '_08'] do begin
    dlm = 'geopack_sphcar' + suffix
    nat = 'spd_' + dlm
    ; Spherical -> Cartesian, radians.
    call_procedure, dlm, r, theta, phi, xd, yd, zd, /to_rect
    call_procedure, nat, r, theta, phi, xn, yn, zn, /to_rect
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', spherical -> Cartesian (/TO_RECT, radians)', srow, $
      ['x', 'y', 'z'], [[xd], [yd], [zd]], [[xn], [yn], [zn]], unit='RE', show=2)]
    ; Spherical -> Cartesian, degrees.
    tc = theta_deg
    pc = phi_deg
    call_procedure, dlm, r, tc, pc, xd, yd, zd, /to_rect, /degree
    call_procedure, nat, r, theta_deg, phi_deg, xn, yn, zn, /to_rect, /degree
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', spherical -> Cartesian (/TO_RECT, /DEGREE)', srow, $
      ['x', 'y', 'z'], [[xd], [yd], [zd]], [[xn], [yn], [zn]], unit='RE', show=1)]
    ; Cartesian -> spherical, radians and degrees. For a negative atan
    ; longitude GEOPACK adds 6.28318531 (SPHCAR) or 6.283185307 (SPHCAR_08)
    ; instead of 2 pi, which shifts longitudes in (180, 360) deg by
    ; 2.8e-9 or -1.8e-10 rad.
    turn = (suffix eq '') ? '6.28318531' : '6.283185307'
    shift = (suffix eq '') ? '2.8e-9' : '-1.8e-10'
    note = ['for longitudes between 180 and 360 deg GEOPACK adds ' + turn + ' instead', $
      'of 2 pi, which moves them by ' + shift + ' rad; spd_geopack adds 2 pi.', $
      'The sixth position, (2.50, -7.00, 4.00) RE, is such a case; 1e-9 is allowed.']
    call_procedure, dlm, x, y, z, rd, td, pd, /to_sphere
    call_procedure, nat, x, y, z, rn, tn, pn, /to_sphere
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', Cartesian -> spherical (/TO_SPHERE, radians)', crow, $
      ['r', 'theta', 'phi'], [[rd], [td], [pd]], [[rn], [tn], [pn]], unit='(RE, rad, rad)', $
      show=2, tol=1d-9, note=note)]
    call_procedure, dlm, x, y, z, rd, td, pd, /to_sphere, /degree
    call_procedure, nat, x, y, z, rn, tn, pn, /to_sphere, /degree
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', Cartesian -> spherical (/TO_SPHERE, /DEGREE)', crow, $
      ['r', 'theta', 'phi'], [[rd], [td], [pd]], [[rn], [tn], [pn]], unit='(RE, deg, deg)', $
      show=1, tol=1d-9, note='the same 2 pi constant as above; 1e-9 is allowed.')]

    ; Vector components, spherical -> Cartesian.
    dlm = 'geopack_bspcar' + suffix
    nat = 'spd_' + dlm
    call_procedure, dlm, theta, phi, bz, bx, by, xd, yd, zd
    call_procedure, nat, theta, phi, bz, bx, by, xn, yn, zn
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', vector (Br, Btheta, Bphi) -> (Bx, By, Bz), radians', brow, $
      ['Bx', 'By', 'Bz'], [[xd], [yd], [zd]], [[xn], [yn], [zn]], unit='nT', show=2)]
    tc = theta_deg
    pc = phi_deg
    call_procedure, dlm, tc, pc, bz, bx, by, xd, yd, zd, /degree
    call_procedure, nat, theta_deg, phi_deg, bz, bx, by, xn, yn, zn, /degree
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', the same with /DEGREE', brow, $
      ['Bx', 'By', 'Bz'], [[xd], [yd], [zd]], [[xn], [yn], [zn]], unit='nT', show=1)]

    ; Vector components, Cartesian -> spherical.
    dlm = 'geopack_bcarsp' + suffix
    nat = 'spd_' + dlm
    call_procedure, dlm, x, y, z, bx, by, bz, rd, td, pd
    call_procedure, nat, x, y, z, bx, by, bz, rn, tn, pn
    results = [results, spd_geopack_vs_dlm_03_compare( $
      dlm + ' and ' + nat + ', vector (Bx, By, Bz) -> (Br, Btheta, Bphi)', vrow, $
      ['Br', 'Btheta', 'Bphi'], [[rd], [td], [pd]], [[rn], [tn], [pn]], unit='nT', show=2)]
  endforeach

  ; Geodetic <-> geocentric (WGS84), 2008 family only.
  h = [0d0, 100d0, 400d0, 2000d0, 35786d0, 10d0]
  lat_deg = [0d0, 45d0, -30d0, 80d0, 5d0, -89d0]
  lat = lat_deg*!dpi/180d0
  grow = strarr(n_elements(h))
  for i = 0, n_elements(h)-1 do grow[i] = 'altitude ' + string(h[i], format='(f0.1)') + $
    ' km, geodetic latitude ' + string(lat_deg[i], format='(f0.1)') + ' deg:'
  lc = lat
  geopack_geodgeo_08, h, lc, rd, td, /to_geocentric
  spd_geopack_geodgeo_08, h, lat, rn, tn, /to_geocentric
  results = [results, spd_geopack_vs_dlm_03_compare( $
    'geopack_geodgeo_08 and spd_geopack_geodgeo_08, geodetic -> geocentric (radians)', grow, $
    ['r', 'colatitude'], [[rd], [td]], [[rn], [tn]], unit='(km, rad)', show=3)]
  lc = lat_deg
  geopack_geodgeo_08, h, lc, rd, td, /to_geocentric, /degree
  spd_geopack_geodgeo_08, h, lat_deg, rn, tn, /to_geocentric, /degree
  results = [results, spd_geopack_vs_dlm_03_compare( $
    'geopack_geodgeo_08 and spd_geopack_geodgeo_08, geodetic -> geocentric (/DEGREE)', grow, $
    ['r', 'colatitude'], [[rd], [td]], [[rn], [tn]], unit='(km, deg)', show=1)]
  ; Back: geocentric radius and colatitude -> altitude and geodetic latitude.
  rg = rn
  tg = tn*!dpi/180d0
  rrow = strarr(n_elements(rg))
  for i = 0, n_elements(rg)-1 do rrow[i] = 'r = ' + string(rg[i], format='(f0.3)') + $
    ' km, colatitude ' + string(tn[i], format='(f0.4)') + ' deg:'
  tc = tg
  geopack_geodgeo_08, rg, tc, hd, ld, /to_geodetic
  spd_geopack_geodgeo_08, rg, tg, hn, ln, /to_geodetic
  results = [results, spd_geopack_vs_dlm_03_compare( $
    'geopack_geodgeo_08 and spd_geopack_geodgeo_08, geocentric -> geodetic (radians)', rrow, $
    ['altitude', 'latitude'], [[hd], [ld]], [[hn], [ln]], unit='(km, rad)', tol=1d-8, show=3, $
    /absolute, note=['the inverse is an iteration that stops when the latitude changes by', $
    'less than 1e-6 rad (GEODGEO_08 of GEOPACK-2008), so the last digits depend', $
    'on the iteration. Allowed: 1e-8 km (0.01 mm) and 1e-8 rad (6 cm on the ground).'])]

  spd_geopack_vs_dlm_03_summary, results, 'SPHCAR, BSPCAR, BCARSP, GEODGEO_08'
end
