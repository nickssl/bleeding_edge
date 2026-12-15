;+
; Procedure:
;     spd_geopack_vs_dlm_05_t89
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same external field of the T89 model, for every
;     activity level IOPT 1-7 with the tilt of RECALC, and for several tilts
;     given with the TILT keyword. Each case prints the DLM result, the
;     native result, their difference and AGREE or DIFFER. A summary line at
;     the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_05_t89
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_05_t89.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_05_have_dlm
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
function spd_geopack_vs_dlm_05_num, value, digits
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
function spd_geopack_vs_dlm_05_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_05_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_05_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_05_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_05_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_05_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_05_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_05_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_05_summary, results, topic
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

pro spd_geopack_vs_dlm_05_t89
  compile_opt idl2
  if ~spd_geopack_vs_dlm_05_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 05: T89 external field model, DLM versus native'
  print, '======================================================================'
  print, 'The T89 external field (nT) is computed by geopack_t89 (DLM) and'
  print, 'spd_geopack_t89 (native) at ten GSM positions (Earth radii). IOPT selects'
  print, 'the activity level (1: Kp = 0, 0+ ... 7: Kp >= 6-).'

  x = [-5d0, -8d0, -10d0, 6d0, 3d0, -4d0, 0.5d0, -12d0, -14d0, 8d0]
  y = [1d0, 0d0, -3d0, 2d0, -1d0, 5d0, 0d0, 2d0, -4d0, 0d0]
  z = [1d0, 3d0, -2d0, 1d0, 4d0, -1d0, 6d0, 0.5d0, 2d0, 3d0]
  rows = strarr(n_elements(x))
  for i = 0, n_elements(x)-1 do rows[i] = 'GSM (' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'
  names = ['Bx', 'By', 'Bz']

  geopack_recalc, 2026, 344, 18, 45, 30, tilt=tilt_dlm
  spd_geopack_recalc, 2026, 344, 18, 45, 30, tilt=tilt_nat
  print, ''
  print, 'RECALC for year 2026, day of year 344, 18:45:30 UT: tilt ' + $
    spd_geopack_vs_dlm_05_num(tilt_dlm) + ' deg (DLM), ' + $
    spd_geopack_vs_dlm_05_num(tilt_nat) + ' deg (native).'
  print, 'The models use this tilt when no TILT keyword is given.'

  for iopt = 1, 7 do begin
    geopack_t89, iopt, x, y, z, bxd, byd, bzd
    spd_geopack_t89, iopt, x, y, z, bxn, byn, bzn
    results = [results, spd_geopack_vs_dlm_05_compare( $
      'T89, IOPT = ' + strtrim(iopt, 2) + ', tilt from RECALC', rows, names, $
      [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2)]
  endfor

  foreach tilt, [-30d0, 0d0, 12.5d0, 35d0] do begin
    geopack_t89, 4, x, y, z, bxd, byd, bzd, tilt=tilt
    spd_geopack_t89, 4, x, y, z, bxn, byn, bzn, tilt=tilt
    results = [results, spd_geopack_vs_dlm_05_compare( $
      'T89, IOPT = 4, TILT = ' + string(tilt, format='(f0.1)') + ' deg', rows, names, $
      [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2)]
  endforeach

  spd_geopack_vs_dlm_05_summary, results, 'T89'
end
