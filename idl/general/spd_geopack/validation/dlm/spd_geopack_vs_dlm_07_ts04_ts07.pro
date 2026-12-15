;+
; Procedure:
;     spd_geopack_vs_dlm_07_ts04_ts07
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same external field of the TS04 (TS05) model,
;     the full model and each source selected with IOPGEN, and of the TS07D
;     model when TS07D coefficient files are found. Each case prints the DLM
;     result, the native result, their difference and AGREE or DIFFER. A
;     summary line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_07_ts04_ts07
;     spd_geopack_vs_dlm_07_ts04_ts07, ts07_file=file, ts07_tail_dir=dir
;
; Keywords:
;     ts07_file: A TS07D dynamic coefficient file (101 values), for example
;         ts07_sample_dyncoef.par of the DLM distribution ('ts07 auxiliary
;         files') or YYYY_DDD_HH_MM.par from the NASA SPDF TS07D archive.
;         A full path, or a file name in the TS07 directory. Default:
;         ts07_sample_dyncoef.par in the TS07 directory.
;     ts07_tail_dir: The TS07 directory: the unzipped TAIL_PAR files
;         (tailamebhr*.par) of the DLM distribution, for the DLM's
;         geopack_ts07_setpath. Default: the environment variable
;         GEOPACK_TS07_PATH, which the DLM also reads. The native code reads
;         its own copy of these tables from coef/. The DLM's
;         geopack_ts07_loadcoef finds the coefficient file only by its name
;         in this directory, so TS07_FILE must be there too.
;     Without a TS07 directory or coefficient file the TS07D cases are
;     skipped.
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     TS04: PARMOD is Pdyn (nPa), Dst (nT), IMF By and Bz (nT) and W1-W6.
;     Selecting only one Birkeland region (IOPB 1 or 2) or one ring current
;     (IOPR 1 or 2) is not compared: in DLM 11.2 those partial fields can
;     include a contribution from the previous call (spd_geopack_ts04
;     header).
;     TS07D: the positions are within 10 RE. Tailward of about -10 RE the
;     DLM uses the Numerical Recipes Bessel functions of the original TS07D
;     code and the two differ more.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_07_ts04_ts07.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_07_have_dlm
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
function spd_geopack_vs_dlm_07_num, value, digits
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
function spd_geopack_vs_dlm_07_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_07_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_07_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_07_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_07_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_07_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_07_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_07_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_07_summary, results, topic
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

pro spd_geopack_vs_dlm_07_ts04_ts07, ts07_file = ts07_file, ts07_tail_dir = ts07_tail_dir
  compile_opt idl2
  if ~spd_geopack_vs_dlm_07_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 07: TS04 (TS05) and TS07D models, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'The external field (nT) is computed by the DLM (geopack_ts04,'
  print, 'geopack_ts07) and the native code (spd_geopack_ts04, spd_geopack_ts07)'
  print, 'at ten GSM positions (Earth radii) with the same PARMOD and tilt.'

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
    spd_geopack_vs_dlm_07_num(tilt_dlm) + ' deg (DLM), ' + $
    spd_geopack_vs_dlm_07_num(tilt_nat) + ' deg (native).'

  ; ---- TS04: [Pdyn, Dst, By, Bz, W1, ..., W6]
  print, ''
  print, '----------------------------------------------------------------------'
  print, 'TS04: geopack_ts04 (DLM) and spd_geopack_ts04 (native)'
  print, '----------------------------------------------------------------------'
  print, 'Allowed relative difference: 1e-8. TS04 agrees to about 1e-10 relative'
  print, '(a few 1e-9 nT), the level at which spd_geopack also agrees with a'
  print, 'double-precision build of Tsyganenko''s TS04c.for.'
  pars = [[1d0, -5d0, 1d0, 2d0, 0.05d0, 0.1d0, 0.1d0, 0.1d0, 0.2d0, 0.1d0], $
    [2d0, -20d0, 2d0, -3d0, 0.3d0, 0.4d0, 0.5d0, 0.6d0, 0.7d0, 0.8d0], $
    [5d0, -100d0, -5d0, -10d0, 2d0, 3d0, 4d0, 5d0, 6d0, 7d0]]
  for k = 0, 2 do begin
    p = pars[*, k]
    ptext = 'PARMOD = [' + strjoin(strtrim(string(p, format='(g0)'), 2), ', ') + ']'
    tilts = (k eq 1) ? [!values.d_nan, -25d0, 30d0] : [!values.d_nan]
    foreach tilt, tilts do begin
      if finite(tilt) then begin
        geopack_ts04, p, x, y, z, bxd, byd, bzd, tilt=tilt
        spd_geopack_ts04, p, x, y, z, bxn, byn, bzn, tilt=tilt
        ttext = 'TILT = ' + string(tilt, format='(f0.1)') + ' deg'
      endif else begin
        geopack_ts04, p, x, y, z, bxd, byd, bzd
        spd_geopack_ts04, p, x, y, z, bxn, byn, bzn
        ttext = 'tilt from RECALC'
      endelse
      results = [results, spd_geopack_vs_dlm_07_compare('TS04, full model, ' + ptext + $
        ', ' + ttext, rows, names, [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], $
        unit='nT', show=2, tol=1d-8)]
    endforeach
  endfor
  sources = ['dipole shielding', 'tail', 'Birkeland currents (both regions)', $
    'ring current (both parts)', 'IMF interconnection']
  p = pars[*, 1]
  for iopgen = 1, 5 do begin
    geopack_ts04, p, x, y, z, bxd, byd, bzd, iopgen=iopgen
    spd_geopack_ts04, p, x, y, z, bxn, byn, bzn, iopgen=iopgen
    results = [results, spd_geopack_vs_dlm_07_compare('TS04, IOPGEN = ' + strtrim(iopgen, 2) + $
      ' (' + sources[iopgen-1] + ' only), second PARMOD', rows, names, $
      [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=1, tol=1d-8)]
  endfor

  ; ---- TS07D (optional)
  print, ''
  print, '----------------------------------------------------------------------'
  print, 'TS07D: geopack_ts07 (DLM) and spd_geopack_ts07 (native)'
  print, '----------------------------------------------------------------------'
  ; TS07 directory: keyword, else GEOPACK_TS07_PATH. Coefficient file:
  ; keyword (full path or name in that directory), else the DLM's sample.
  dir = (n_elements(ts07_tail_dir) gt 0) ? ts07_tail_dir : getenv('GEOPACK_TS07_PATH')
  if dir ne '' && ~strmatch(dir, '*' + path_sep()) then dir += path_sep()
  name = (n_elements(ts07_file) gt 0) ? file_basename(ts07_file) : 'ts07_sample_dyncoef.par'
  if dir eq '' then begin
    print, 'Skipped: TS07D needs the DLM''s tail tables (the unzipped TAIL_PAR files)'
    print, 'and a coefficient file in the same directory. Set the environment variable'
    print, 'GEOPACK_TS07_PATH to that directory, or give it here:'
    print, '  spd_geopack_vs_dlm_07_ts04_ts07, ts07_tail_dir=''.../TAIL_PAR/'', $'
    print, '    ts07_file=''ts07_sample_dyncoef.par'''
    spd_geopack_vs_dlm_07_summary, results, 'TS04 (TS07D skipped)'
    return
  endif
  if ~file_test(dir + name) then begin
    print, 'Skipped: ' + name + ' is not in ' + dir + '.'
    print, 'The DLM''s geopack_ts07_loadcoef finds the coefficient file only by name in'
    print, 'its TS07 directory; copy the file there (or give another with ts07_file)'
    print, 'and run again.'
    spd_geopack_vs_dlm_07_summary, results, 'TS04 (TS07D skipped)'
    return
  endif
  file = dir + name
  print, 'TS07 directory: ' + dir + ((n_elements(ts07_tail_dir) gt 0) ? '' : ' (GEOPACK_TS07_PATH)')
  geopack_ts07_setpath, dir
  geopack_ts07_loadcoef, name
  spd_geopack_ts07_loadcoef, file, /quiet
  print, 'Coefficient file: ' + file
  ; Positions within 10 RE (see the notes in the header).
  x7 = [-5d0, -8d0, -9d0, 6d0, 3d0, -4d0, 0.5d0, -7d0, -3d0, 5d0]
  y7 = [1d0, 0d0, -3d0, 2d0, -1d0, 5d0, 0d0, 2d0, -4d0, 0d0]
  z7 = [1d0, 3d0, -2d0, 1d0, 4d0, -1d0, 6d0, 0.5d0, 2d0, 3d0]
  rows7 = strarr(n_elements(x7))
  for i = 0, n_elements(x7)-1 do rows7[i] = 'GSM (' + $
    strjoin(string([x7[i], y7[i], z7[i]], format='(f0.2)'), ', ') + ') RE:'
  foreach pdyn, [1d0, 2d0, 4d0] do begin
    p = [pdyn, 0d0, 0d0, 0d0, 0d0, 0d0, 0d0, 0d0, 0d0, 0d0]
    geopack_ts07, p, x7, y7, z7, bxd, byd, bzd
    spd_geopack_ts07, p, x7, y7, z7, bxn, byn, bzn
    results = [results, spd_geopack_vs_dlm_07_compare('TS07D, Pdyn = ' + $
      string(pdyn, format='(f0.1)') + ' nPa, tilt from RECALC', rows7, names, $
      [[bxd], [byd], [bzd]], [[bxn], [byn], [bzn]], unit='nT', show=2, tol=1d-6, $
      note=['the DLM uses the Numerical Recipes Bessel functions of the original', $
      'TS07D code, spd_geopack exact ones; 1e-6 is allowed.'])]
  endforeach

  spd_geopack_vs_dlm_07_summary, results, 'TS04 and TS07D'
end
