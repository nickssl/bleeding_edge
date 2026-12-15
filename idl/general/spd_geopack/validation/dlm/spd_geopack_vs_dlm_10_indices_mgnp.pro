;+
; Procedure:
;     spd_geopack_vs_dlm_10_indices_mgnp
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM give the same solar wind driving indices (GETB, GETN,
;     GETG, GETG /STORM, GETSYMHC) for a series of five-minute samples, and
;     the same magnetopause points, distances and inside/outside flags
;     (T96_MGNP, SHUETAL_MGNP and their _08 versions). Each case prints the
;     DLM result, the native result, their difference and AGREE or DIFFER. A
;     summary line at the end gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_10_indices_mgnp
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Differences documented in the native headers, and how they are handled:
;     - GETG: the DLM returns a negative G1 when IMF By < 0; the native
;       G1 is non-negative. The series here has By > 0.
;     - GETSYMHC: the native index averages seven samples centered on each
;       sample, the DLM the current and six preceding samples, so the DLM
;       value is the native value three samples (15 minutes) earlier. The
;       two series are compared with that shift.
;     - Magnetopause points on the X axis are compared separately with a
;       tolerance of 1e-6 RE: there GEOPACK computes the distance of the
;       boundary from the axis as A*sqrt(ARG) with ARG near 0, so rounding
;       in ARG gives a few 1e-7 RE in the DLM where the native result is 0.
;     - GETW is not compared: the native W1-W6 follow Tsyganenko's
;       Prepare_input_4.f (density times 1.16 and the TS04c.for fit
;       parameters), the DLM uses the rounded published parameters without
;       the 1.16 factor (spd_geopack_getw header).
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_10_indices_mgnp.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_10_have_dlm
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
function spd_geopack_vs_dlm_10_num, value, digits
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
function spd_geopack_vs_dlm_10_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_10_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_10_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_10_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_10_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_10_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_10_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_10_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_10_summary, results, topic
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

pro spd_geopack_vs_dlm_10_indices_mgnp
  compile_opt idl2
  if ~spd_geopack_vs_dlm_10_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 10: solar wind indices and magnetopause, DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'

  ; ---- Solar wind driving indices from a series of five-minute samples.
  n = 48L
  seed = 2026L
  nsw = 1d0 + 9d0*randomu(seed, n, /double)
  vsw = 300d0 + 350d0*randomu(seed, n, /double)
  by = 0.5d0 + 5.5d0*randomu(seed, n, /double)
  bz = -6d0 + 12d0*randomu(seed, n, /double)
  symh = -80d0*randomu(seed, n, /double)
  pdyn = 1.94d-6*nsw*vsw^2
  rows = strarr(n)
  for i = 0, n-1 do rows[i] = 'sample ' + strtrim(i, 2) + ' (' + strtrim(5*i, 2) + ' min):'
  print, ''
  print, 'Input: ' + strtrim(n, 2) + ' five-minute samples (4 hours) of solar wind density'
  print, '(1-10 cm^-3), speed (300-650 km/s), IMF By (0.5-6 nT), IMF Bz (-6 to +6 nT)'
  print, 'and SYM-H (-80 to 0 nT), from a fixed random seed. The samples printed are'
  print, 'the first ones after the averaging window is full.'

  geopack_getb, nsw, vsw, by, bz, xd
  spd_geopack_getb, nsw, vsw, by, bz, xn
  results = [results, spd_geopack_vs_dlm_10_compare( $
    'GETB: B-index (geopack_getb and spd_geopack_getb)', rows[6:*], 'B-index', $
    xd[6:*], xn[6:*], show=3)]
  results = [results, spd_geopack_vs_dlm_10_compare( $
    '  GETB, the first six samples (window not yet full)', rows[0:5], 'B-index', $
    xd[0:5], xn[0:5], show=0, tol=0d0, /absolute)]

  geopack_getn, vsw, by, bz, xd
  spd_geopack_getn, vsw, by, bz, xn
  results = [results, spd_geopack_vs_dlm_10_compare( $
    'GETN: N-index (geopack_getn and spd_geopack_getn)', rows[6:*], 'N-index', $
    xd[6:*], xn[6:*], show=3)]
  results = [results, spd_geopack_vs_dlm_10_compare( $
    '  GETN, the first six samples (window not yet full)', rows[0:5], 'N-index', $
    xd[0:5], xn[0:5], show=0, tol=0d0, /absolute)]

  geopack_getg, vsw, by, bz, xd
  spd_geopack_getg, vsw, by, bz, xn
  results = [results, spd_geopack_vs_dlm_10_compare( $
    'GETG: T01 indices G1 and G2 (geopack_getg and spd_geopack_getg), IMF By > 0', $
    rows[12:*], ['G1', 'G2'], xd[12:*, *], xn[12:*, *], show=3, $
    note=['for By < 0 the DLM returns a negative G1 (a DLM error), so this', $
    'series has By > 0.'])]
  results = [results, spd_geopack_vs_dlm_10_compare( $
    '  GETG, the first twelve samples (window not yet full)', rows[0:11], ['G1', 'G2'], $
    xd[0:11, *], xn[0:11, *], show=0, tol=0d0, /absolute)]

  geopack_getg, nsw, vsw, bz, xd, /storm
  spd_geopack_getg, nsw, vsw, bz, xn, /storm
  results = [results, spd_geopack_vs_dlm_10_compare( $
    'GETG /STORM: storm-time T01 indices G2 and G3', rows[12:*], ['G2', 'G3'], $
    xd[12:*, *], xn[12:*, *], show=3)]

  geopack_getsymhc, symh, pdyn, xd
  spd_geopack_getsymhc, symh, pdyn, xn
  m = n - 3
  shifted = strarr(m - 6)
  for i = 3, m - 4 do shifted[i-3] = 'native sample ' + strtrim(i, 2) + ', DLM sample ' + $
    strtrim(i + 3, 2) + ':'
  results = [results, spd_geopack_vs_dlm_10_compare( $
    'GETSYMHC: pressure-corrected SYM-H (geopack_getsymhc and spd_geopack_getsymhc)', $
    shifted, 'SymHc', xd[6:n-1], xn[3:n-4], unit='nT', show=3, $
    note=['the native index is centered on its sample, the DLM''s trails it by three', $
    'samples (15 min), so DLM sample i+3 is compared with native sample i.'])]

  print, ''
  print, 'GETW (TS04 W1-W6) is not compared: spd_geopack follows Tsyganenko''s'
  print, 'Prepare_input_4.f (density times 1.16, TS04c.for fit parameters), the DLM'
  print, 'uses the rounded published parameters without the 1.16 factor.'

  ; ---- Magnetopause models.
  print, ''
  print, '----------------------------------------------------------------------'
  print, 'Magnetopause: T96_MGNP and SHUETAL_MGNP, 2005 and 2008 families'
  print, '----------------------------------------------------------------------'
  print, 'For each position the routines return the nearby magnetopause point'
  print, '(xm, ym, zm in RE), the distance to it (RE) and ID = +1 inside, -1 outside.'
  x = [10d0, 8d0, 12d0, 0d0, -10d0, -30d0, 5d0, -5d0, 9.5d0, 15d0]
  y = [0d0, 5d0, 1d0, 14d0, 10d0, -20d0, -8d0, 0d0, -2d0, 3d0]
  z = [0d0, 2d0, -1d0, 3d0, -8d0, 5d0, 6d0, 18d0, 1d0, -4d0]
  prows = strarr(n_elements(x))
  for i = 0, n_elements(x)-1 do prows[i] = 'position (' + $
    strjoin(string([x[i], y[i], z[i]], format='(f0.2)'), ', ') + ') RE:'
  geopack_recalc, 2026, 81, 12, 0, 0
  spd_geopack_recalc, 2026, 81, 12, 0, 0
  geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
  spd_geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
  ; Speed mode (density, speed) and pressure mode (pressure, negative speed).
  inputs = [{label:'density 5 cm^-3, speed 450 km/s', xn:5d0, v:450d0}, $
    {label:'pressure 4 nPa (speed < 0 selects pressure)', xn:4d0, v:-1d0}]
  foreach suffix, ['', '_08'] do begin
    ; The DLM's 2005 routines refuse to run after RECALC_08 and the 2008
    ; routines after RECALC, so the DLM's matching RECALC is called again.
    if suffix eq '' then geopack_recalc, 2026, 81, 12, 0, 0 $
    else geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
    foreach in, inputs do begin
      foreach model, ['t96', 'shuetal'] do begin
        dlm = 'geopack_' + model + '_mgnp' + suffix
        nat = 'spd_' + dlm
        ; The DLM needs one solar wind value per position.
        np = n_elements(x)
        xn_pd = replicate(in.xn, np)
        vel = replicate(in.v, np)
        bzimf = replicate(-5d0, np)
        if model eq 't96' then begin
          call_procedure, dlm, xn_pd, vel, x, y, z, xmd, ymd, zmd, distd, idd
          call_procedure, nat, xn_pd, vel, x, y, z, xmn, ymn, zmn, distn, idn
          extra = ''
        endif else begin
          call_procedure, dlm, xn_pd, vel, bzimf, x, y, z, xmd, ymd, zmd, distd, idd
          call_procedure, nat, xn_pd, vel, bzimf, x, y, z, xmn, ymn, zmn, distn, idn
          extra = ', IMF Bz = -5 nT'
        endelse
        ; Off the X axis, then the point on the X axis (index 0) on its own.
        k = lindgen(np - 1) + 1
        mnames = ['xm', 'ym', 'zm', 'dist', 'ID']
        results = [results, spd_geopack_vs_dlm_10_compare(dlm + ' and ' + nat + ', ' + $
          in.label + extra, prows[k], mnames, $
          [[xmd[k]], [ymd[k]], [zmd[k]], [distd[k]], [idd[k]]], $
          [[xmn[k]], [ymn[k]], [zmn[k]], [distn[k]], [idn[k]]], show=2, digits=10)]
        results = [results, spd_geopack_vs_dlm_10_compare('  the same, at a position on the X axis', $
          prows[0], mnames, [xmd[0], ymd[0], zmd[0], distd[0], idd[0]], $
          [xmn[0], ymn[0], zmn[0], distn[0], idn[0]], digits=10, tol=1d-6, /absolute, $
          note=['on the X axis the boundary distance from the axis is A*sqrt(ARG) with ARG', $
          'near 0 (GEOPACK T96_MGNP_08), so rounding to 1e-16 in ARG gives up to', $
          'about 1e-6 RE; the DLM returns a few 1e-7 RE instead of 0. 1e-6 RE is allowed.'])]
      endforeach
    endforeach
  endforeach

  spd_geopack_vs_dlm_10_summary, results, 'indices and magnetopause'
end
