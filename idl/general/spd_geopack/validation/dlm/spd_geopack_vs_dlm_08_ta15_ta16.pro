;+
; Procedure:
;     spd_geopack_vs_dlm_08_ta15_ta16
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same external field of the TA15B, TA15N and TA16
;     models, for several driving parameters and tilts. Each case prints the
;     DLM result, the native result, their difference and AGREE or DIFFER.
;     A summary line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_08_ta15_ta16
;     spd_geopack_vs_dlm_08_ta15_ta16, ta16_path=dir
;
; Keywords:
;     ta16_path: The directory with TA16_RBF.par for the DLM's
;         geopack_ta16_setpath (for example 'ta16 coefficients' of the DLM
;         distribution). Without it the DLM uses the environment variable
;         GEOPACK_TA16_PATH; if that is not set either, the TA16 cases are
;         skipped. The native code reads its own copy of the coefficients
;         from coef/.
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     PARMOD: TA15B and TA15N use Pdyn (nPa), IMF By and Bz (nT) and the
;     B-index or N-index (kept within 0-2); TA16 uses Pdyn, SymHc (nT),
;     N-index and IMF By. The positions are sunward of X = -15 RE, where
;     the models are valid.
;     The two agree to about 1e-11 to 2e-9 relative (a few 1e-8 nT); the
;     allowed relative difference is 1e-8.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_08_ta15_ta16.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_08_have_dlm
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
function spd_geopack_vs_dlm_08_num, value, digits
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
function spd_geopack_vs_dlm_08_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_08_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_08_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_08_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_08_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_08_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_08_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_08_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_08_summary, results, topic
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

pro spd_geopack_vs_dlm_08_ta15_ta16, ta16_path = ta16_path
  compile_opt idl2
  if ~spd_geopack_vs_dlm_08_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 08: TA15B, TA15N and TA16 models, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'The external field (nT) is computed by the DLM (geopack_ta15b,'
  print, 'geopack_ta15n, geopack_ta16) and the native code (spd_geopack_*) at ten'
  print, 'GSM positions (Earth radii) with the same PARMOD and tilt.'
  print, 'Allowed relative difference: 1e-8 (the two agree to about 1e-11 to'
  print, '2e-9 relative, a few 1e-8 nT).'

  x = [-5d0, -8d0, -10d0, 6d0, 3d0, -4d0, 0.5d0, -12d0, -14d0, 8d0]
  y = [1d0, 0d0, -3d0, 2d0, -1d0, 5d0, 0d0, 2d0, -4d0, 0d0]
  z = [1d0, 3d0, -2d0, 1d0, 4d0, -1d0, 6d0, 0.5d0, 2d0, 3d0]
  rows = strarr(n_elements(x))
  for i = 0, n_elements(x)-1 do rows[i] = 'GSM (' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'
  names = ['Bx', 'By', 'Bz']

  geopack_recalc, 2026, 81, 12, 0, 0, tilt=tilt_dlm
  spd_geopack_recalc, 2026, 81, 12, 0, 0, tilt=tilt_nat
  print, ''
  print, 'RECALC for year 2026, day of year 81, 12:00:00 UT: tilt ' + $
    spd_geopack_vs_dlm_08_num(tilt_dlm) + ' deg (DLM), ' + $
    spd_geopack_vs_dlm_08_num(tilt_nat) + ' deg (native).'

  ; TA16 coefficients for the DLM.
  have_ta16 = 1b
  if n_elements(ta16_path) gt 0 then begin
    dir = ta16_path
    if ~strmatch(dir, '*' + path_sep()) then dir += path_sep()
    geopack_ta16_setpath, dir
  endif else if getenv('GEOPACK_TA16_PATH') eq '' then have_ta16 = 0b

  ; [Pdyn, By, Bz, index] for TA15; [Pdyn, SymHc, N-index, By] for TA16.
  p15 = [[1d0, 1d0, 2d0, 0.2d0, 0, 0, 0, 0, 0, 0], $
    [2d0, 2d0, -3d0, 1d0, 0, 0, 0, 0, 0, 0], $
    [6d0, -5d0, -10d0, 1.8d0, 0, 0, 0, 0, 0, 0]]
  p16 = [[1d0, -5d0, 0.2d0, 1d0, 0, 0, 0, 0, 0, 0], $
    [2d0, -20d0, 1d0, 2d0, 0, 0, 0, 0, 0, 0], $
    [6d0, -120d0, 1.8d0, -5d0, 0, 0, 0, 0, 0, 0]]
  models = ['ta15b', 'ta15n', 'ta16']
  pnames = [['Pdyn', 'By', 'Bz', 'B-index'], ['Pdyn', 'By', 'Bz', 'N-index'], $
    ['Pdyn', 'SymHc', 'N-index', 'By']]
  foreach model, models, m do begin
    dlm = 'geopack_' + model
    nat = 'spd_' + dlm
    print, ''
    print, '----------------------------------------------------------------------'
    print, strupcase(model) + ': ' + dlm + ' (DLM) and ' + nat + ' (native)'
    print, '----------------------------------------------------------------------'
    if model eq 'ta16' && ~have_ta16 then begin
      print, 'Skipped: the DLM''s TA16 needs its coefficient file TA16_RBF.par:'
      print, '  spd_geopack_vs_dlm_08_ta15_ta16, ta16_path=''.../ta16 coefficients/'''
      print, '  (or set the environment variable GEOPACK_TA16_PATH).'
      continue
    endif
    pars = (model eq 'ta16') ? p16 : p15
    for k = 0, 2 do begin
      p = pars[*, k]
      ptext = 'PARMOD = [' + strjoin(strtrim(string(p[0:3], format='(g0)'), 2), ', ') + $
        ', 0, 0, 0, 0, 0, 0] (' + strjoin(pnames[*, m], ', ') + ')'
      tilts = (k eq 1) ? [!values.d_nan, -25d0, 30d0] : [!values.d_nan]
      foreach tilt, tilts do begin
        if finite(tilt) then begin
          call_procedure, dlm, p, x, y, z, bxd, byd, bzd, tilt=tilt
          call_procedure, nat, p, x, y, z, bxn, byn, bzn, tilt=tilt, /quiet
          ttext = 'TILT = ' + string(tilt, format='(f0.1)') + ' deg'
        endif else begin
          call_procedure, dlm, p, x, y, z, bxd, byd, bzd
          call_procedure, nat, p, x, y, z, bxn, byn, bzn, /quiet
          ttext = 'tilt from RECALC'
        endelse
        results = [results, spd_geopack_vs_dlm_08_compare(strupcase(model) + ', ' + $
          ptext + ', ' + ttext, rows, names, [[bxd], [byd], [bzd]], $
          [[bxn], [byn], [bzn]], unit='nT', show=2, tol=1d-8)]
      endforeach
    endfor
  endforeach

  spd_geopack_vs_dlm_08_summary, results, have_ta16 ? 'TA15B, TA15N, TA16' : 'TA15B, TA15N (TA16 skipped)'
end
