;+
; Procedure:
;     spd_geopack_vs_dlm_02_conv_coord
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM rotate vectors between the geocentric frames in the same
;     way: CONV_COORD (GEO, MAG, GEI, SM, GSM, GSE) and CONV_COORD_08 (GEO,
;     MAG, GEI, SM, GSW, GSE), every pair of frames in both directions, and
;     CONV_COORD with one EPOCH time per vector. Each case prints the DLM
;     result, the native result, their difference and AGREE or DIFFER. A
;     summary line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_02_conv_coord
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     The test dates are in 2025-2029 and 1995, years in which the DLM's IGRF
;     coefficients equal IGRF-14 (see spd_geopack_vs_dlm_01_recalc). The
;     frames that use the dipole axis (MAG, SM, GSM, GSW) follow the IGRF.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_02_conv_coord.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_02_have_dlm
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
function spd_geopack_vs_dlm_02_num, value, digits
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
function spd_geopack_vs_dlm_02_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_02_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_02_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_02_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_02_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_02_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_02_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_02_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_02_summary, results, topic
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

pro spd_geopack_vs_dlm_02_conv_coord
  compile_opt idl2
  if ~spd_geopack_vs_dlm_02_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 02: coordinate transformations, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'Eight vectors (Earth radii) are rotated from each frame to every other'
  print, 'frame with geopack_conv_coord (DLM) and spd_geopack_conv_coord (native).'
  print, 'The first vector of each case is printed; all eight are compared.'

  x0 = [1d0, 0d0, 0d0, 3d0, -5d0, 6.6d0, -10d0, 2.5d0]
  y0 = [0d0, 1d0, 0d0, -4d0, 2d0, 0.5d0, 3d0, -7d0]
  z0 = [0d0, 0d0, 1d0, 2d0, -1d0, 1.2d0, -2d0, 4d0]
  names = ['x', 'y', 'z']

  for family = 0, 1 do begin
    if family eq 0 then begin
      frames = ['geo', 'mag', 'gei', 'sm', 'gsm', 'gse']
      geopack_recalc, 2026, 344, 18, 45, 30
      spd_geopack_recalc, 2026, 344, 18, 45, 30
      print, ''
      print, '----------------------------------------------------------------------'
      print, 'GEOPACK 2005 family: geopack_conv_coord, after RECALC for'
      print, 'year 2026, day of year 344, 18:45:30 UT'
      print, '----------------------------------------------------------------------'
      dlm_routine = 'geopack_conv_coord'
    endif else begin
      frames = ['geo', 'mag', 'gei', 'sm', 'gsw', 'gse']
      vgse = [-400d0, 0d0, 0d0]
      geopack_recalc_08, 2025, 172, 6, 0, 0, vgse=vgse, /quiet
      spd_geopack_recalc_08, 2025, 172, 6, 0, 0, vgse=vgse, /quiet
      print, ''
      print, '----------------------------------------------------------------------'
      print, 'GEOPACK 2008 family: geopack_conv_coord_08, after RECALC_08 for'
      print, 'year 2025, day of year 172, 06:00:00 UT, VGSE = [-400, 0, 0] km/s'
      print, '----------------------------------------------------------------------'
      dlm_routine = 'geopack_conv_coord_08'
    endelse
    nat_routine = 'spd_' + dlm_routine
    foreach from, frames do begin
      foreach to, frames do begin
        if from eq to then continue
        keys = create_struct('from_' + from, 1, 'to_' + to, 1)
        call_procedure, dlm_routine, x0, y0, z0, xd, yd, zd, _extra=keys
        call_procedure, nat_routine, x0, y0, z0, xn, yn, zn, _extra=keys
        title = strupcase(from) + ' -> ' + strupcase(to) + ' (' + dlm_routine + $
          ' and ' + nat_routine + ')'
        row = 'input ' + strupcase(from) + ' vector (' + $
          strjoin(string([x0[0], y0[0], z0[0]], format='(f0.2)'), ', ') + ') RE, output:'
        ; GSE: GEOPACK's RECALC converts the obliquity of the ecliptic with
        ; 57.2957795 deg/rad, spd_geopack with 57.295779513; this turns the
        ; DLM's GSE frame by about 9e-11 rad.
        is_gse = (from eq 'gse') || (to eq 'gse')
        note = is_gse ? ['GSE: GEOPACK converts the obliquity of the ecliptic to radians with', $
          '57.2957795 deg/rad, spd_geopack with 57.295779513. This turns the DLM''s', $
          'GSE frame by about 9e-11 rad, so 1e-9 is allowed for GSE.'] : []
        results = [results, spd_geopack_vs_dlm_02_compare(title, $
          [row, replicate('', n_elements(x0) - 1)], names, [[xd], [yd], [zd]], $
          [[xn], [yn], [zn]], unit='RE', tol=is_gse ? 1d-9 : 1d-12, show=1, note=note)]
      endforeach
    endforeach
  endfor

  ; One time per vector through the EPOCH keyword (2005 family).
  print, ''
  print, '----------------------------------------------------------------------'
  print, 'GEO -> GSM with EPOCH: each vector has its own time (1995 to 2029),'
  print, 'so the frames are recomputed for every vector.'
  print, '----------------------------------------------------------------------'
  yr = [1995L, 1995L, 2025L, 2025L, 2026L, 2027L, 2028L, 2029L]
  doy = [1L, 172L, 32L, 200L, 344L, 90L, 366L, 250L]
  hr = [0L, 12L, 3L, 23L, 18L, 6L, 9L, 15L]
  ep = dblarr(n_elements(yr))
  for i = 0, n_elements(yr)-1 do begin
    spd_geopack_epoch, e, yr[i], doy[i], hr[i], 0L, 0L, 0L, /compute_epoch, /doy
    ep[i] = e
  endfor
  ; The DLM's 2005 routines refuse to run after RECALC_08 until RECALC is
  ; called again.
  geopack_recalc, 2026, 344, 18, 45, 30
  geopack_conv_coord, x0, y0, z0, xd, yd, zd, /from_geo, /to_gsm, epoch=ep
  spd_geopack_conv_coord, x0, y0, z0, xn, yn, zn, /from_geo, /to_gsm, epoch=ep
  rows = strarr(n_elements(yr))
  for i = 0, n_elements(yr)-1 do rows[i] = 'GEO (' + $
    strjoin(string([x0[i], y0[i], z0[i]], format='(f0.2)'), ', ') + ') RE at year ' + $
    strtrim(yr[i], 2) + ', day of year ' + strtrim(doy[i], 2) + ', ' + $
    string(hr[i], format='(i02)') + ':00 UT, GSM:'
  results = [results, spd_geopack_vs_dlm_02_compare( $
    'GEO -> GSM, one EPOCH per vector (geopack_conv_coord, epoch=...)', rows, $
    names, [[xd], [yd], [zd]], [[xn], [yn], [zn]], unit='RE', tol=1d-12, show=3)]

  spd_geopack_vs_dlm_02_summary, results, 'coordinate transformations'
end
