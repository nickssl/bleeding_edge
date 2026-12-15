;+
; Procedure:
;     spd_geopack_vs_dlm_06_t96_t01
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same external field of the T96 model, the T01
;     model and the storm-time T01 model (T01 /STORM), for quiet to strongly
;     disturbed parameters and several dipole tilts. Each case prints the
;     DLM result, the native result, their difference and AGREE or DIFFER.
;     A summary line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_06_t96_t01
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     PARMOD: T96 uses Pdyn (nPa), Dst (nT), IMF By and Bz (nT). T01 also
;     uses G1 and G2, and T01 /STORM uses G2 and G3, in elements 4 and 5.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_06_t96_t01.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_06_have_dlm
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
function spd_geopack_vs_dlm_06_num, value, digits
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
function spd_geopack_vs_dlm_06_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_06_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_06_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_06_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_06_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_06_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_06_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_06_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_06_summary, results, topic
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

pro spd_geopack_vs_dlm_06_t96_t01
  compile_opt idl2
  if ~spd_geopack_vs_dlm_06_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 06: T96, T01 and storm-time T01 models, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'The external field (nT) is computed by the DLM (geopack_t96, geopack_t01)'
  print, 'and the native code (spd_geopack_t96, spd_geopack_t01) at ten GSM'
  print, 'positions (Earth radii) with the same PARMOD and tilt.'

  x = [-5d0, -8d0, -10d0, 6d0, 3d0, -4d0, 0.5d0, -12d0, -14d0, 8d0]
  y = [1d0, 0d0, -3d0, 2d0, -1d0, 5d0, 0d0, 2d0, -4d0, 0d0]
  z = [1d0, 3d0, -2d0, 1d0, 4d0, -1d0, 6d0, 0.5d0, 2d0, 3d0]
  rows = strarr(n_elements(x))
  for i = 0, n_elements(x)-1 do rows[i] = 'GSM (' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'
  names = ['Bx', 'By', 'Bz']

  geopack_recalc, 2025, 100, 6, 0, 0, tilt=tilt_dlm
  spd_geopack_recalc, 2025, 100, 6, 0, 0, tilt=tilt_nat
  print, ''
  print, 'RECALC for year 2025, day of year 100, 06:00:00 UT: tilt ' + $
    spd_geopack_vs_dlm_06_num(tilt_dlm) + ' deg (DLM), ' + $
    spd_geopack_vs_dlm_06_num(tilt_nat) + ' deg (native).'

  ; [Pdyn, Dst, By, Bz, ...] sets from quiet to disturbed.
  p96 = [[1d0, -5d0, 1d0, 2d0, 0, 0, 0, 0, 0, 0], $
    [2d0, -20d0, 2d0, -3d0, 0, 0, 0, 0, 0, 0], $
    [5d0, -100d0, -5d0, -10d0, 0, 0, 0, 0, 0, 0], $
    [8d0, -50d0, 0d0, -15d0, 0, 0, 0, 0, 0, 0]]
  p01 = [[1d0, -5d0, 1d0, 2d0, 0.5d0, 0d0, 0, 0, 0, 0], $
    [2d0, -20d0, 2d0, -3d0, 3d0, 4d0, 0, 0, 0, 0], $
    [5d0, -80d0, -5d0, -10d0, 8d0, 12d0, 0, 0, 0, 0]]
  p01s = [[3d0, -60d0, 2d0, -6d0, 5d0, 8d0, 0, 0, 0, 0], $
    [6d0, -150d0, -4d0, -15d0, 20d0, 40d0, 0, 0, 0, 0]]

  ; Tolerances (relative). T96: Tsyganenko's T96 Fortran adds 6.2831853 (a
  ; single-precision literal) and uses 3.141592654D0 in places where
  ; spd_geopack uses exact pi; the two agree to a few 1e-8 relative here.
  ; T01 and T01 /STORM agree to about 1e-11 and 3e-10 relative.
  models = [{dlm:'geopack_t96', label:'T96', storm:0b, set:'p96', tol:1d-6}, $
    {dlm:'geopack_t01', label:'T01', storm:0b, set:'p01', tol:1d-9}, $
    {dlm:'geopack_t01', label:'T01 /STORM', storm:1b, set:'p01s', tol:1d-9}]
  foreach model, models do begin
    case model.set of
      'p96': pars = p96
      'p01': pars = p01
      'p01s': pars = p01s
    endcase
    nset = (size(pars, /dimensions))[1]
    print, ''
    print, '----------------------------------------------------------------------'
    print, model.label + ': ' + model.dlm + ' (DLM) and spd_' + model.dlm + ' (native)'
    print, '----------------------------------------------------------------------'
    if model.label eq 'T96' then begin
      print, 'Allowed relative difference for T96: 1e-6. Tsyganenko''s T96 Fortran adds'
      print, '6.2831853 (a single-precision literal) and uses 3.141592654 in places where'
      print, 'spd_geopack uses exact pi; the two agree to a few 1e-8 relative.'
    endif else print, 'Allowed relative difference for ' + model.label + ': 1e-9.'
    keys = model.storm ? {storm:1} : {}
    for k = 0, nset-1 do begin
      p = pars[*, k]
      ptext = 'PARMOD = [' + strjoin(strtrim(string(p[0:5], format='(g0)'), 2), ', ') + ', 0, 0, 0, 0]'
      ; Tilt from RECALC, then two given tilts for the first set.
      tilts = (k eq 0) ? [!values.d_nan, -20d0, 28d0] : [!values.d_nan]
      foreach tilt, tilts do begin
        if finite(tilt) then begin
          call_procedure, model.dlm, p, x, y, z, bxd, byd, bzd, tilt=tilt, _extra=keys
          call_procedure, 'spd_' + model.dlm, p, x, y, z, bxn, byn, bzn, tilt=tilt, /quiet, _extra=keys
          ttext = 'TILT = ' + string(tilt, format='(f0.1)') + ' deg'
        endif else begin
          call_procedure, model.dlm, p, x, y, z, bxd, byd, bzd, _extra=keys
          call_procedure, 'spd_' + model.dlm, p, x, y, z, bxn, byn, bzn, /quiet, _extra=keys
          ttext = 'tilt from RECALC'
        endelse
        results = [results, spd_geopack_vs_dlm_06_compare( $
          model.label + ', ' + ptext + ', ' + ttext, rows, names, $
          [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2, tol=model.tol)]
      endforeach
    endfor
  endforeach

  spd_geopack_vs_dlm_06_summary, results, 'T96, T01, T01 /STORM'
end
