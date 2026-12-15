;+
; Procedure:
;     spd_geopack_vs_dlm_09_trace
;
; Purpose:
;     Show that the native spd_geopack code and the
;     GEOPACK DLM trace magnetic field lines to the same end points: TRACE
;     and TRACE_08 with a dipole or IGRF internal field, alone or with the
;     T89, T96, T01, TS04, TA15B or TA16 external model, in both directions,
;     standard traces to R0 and refined traces (/REFINE) to the ionosphere
;     and to the magnetic equator. Each case prints the DLM end point, the
;     native end point, their difference and AGREE or DIFFER, and compares
;     the number of points along the traced line. A summary line at the end
;     gives the number of cases that agree.
;
; Calling Sequence:
;     spd_geopack_vs_dlm_09_trace
;     spd_geopack_vs_dlm_09_trace, ta16_path=dir
;
; Keywords:
;     ta16_path: The directory with TA16_RBF.par for the DLM's
;         geopack_ta16_setpath. Without it the DLM uses the environment
;         variable GEOPACK_TA16_PATH; if that is not set either, the TA16
;         traces are skipped.
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     The DLM traces one start point per call, so each start point is
;     traced with one call of each. The start points are within 7 RE and
;     sunward of X = -15 RE. The date is in 2026, a year in which the DLM's
;     IGRF coefficients equal IGRF-14.
;     DLM 11.2 can crash IDL in a refined IGRF trace to the equator from
;     a few rare start points; the start points used
;     here are not among them.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/dlm/spd_geopack_vs_dlm_09_trace.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_vs_dlm_09_have_dlm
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
function spd_geopack_vs_dlm_09_num, value, digits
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
function spd_geopack_vs_dlm_09_compare, title, rows, names, dlm, native, $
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
      sd += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_09_num(d[i + j*n], digits)
      sv += '  ' + names[j] + ' = ' + spd_geopack_vs_dlm_09_num(v[i + j*n], digits)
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
    text = '  Largest difference: ' + spd_geopack_vs_dlm_09_num(max(diff), 2) + u + $
      ' (allowed ' + spd_geopack_vs_dlm_09_num(tol, 2) + u + ')'
  endif else begin
    ok = (total(one_nan) eq 0) && (relative le tol)
    text = '  Largest difference: ' + spd_geopack_vs_dlm_09_num(max(diff), 2) + u + $
      ', relative: ' + spd_geopack_vs_dlm_09_num(relative, 2) + $
      ' (allowed ' + spd_geopack_vs_dlm_09_num(tol, 2) + ')'
  endelse
  if total(one_nan) gt 0 then text += ', NaN in only one of the two'
  for i = 0, n_elements(note)-1 do print, ((i eq 0) ? '  Note: ' : '        ') + note[i]
  print, text + '  ->  ' + (ok ? 'AGREE' : 'DIFFER')
  return, ok
end

; Print the final verdict. Also clear IDL's floating-point flags, which some
; DLM routines set internally (for example a division by zero in T96), so
; that IDL does not print an unexplained error message after the summary.
pro spd_geopack_vs_dlm_09_summary, results, topic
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

; Keyword structure from a comma-separated list of keyword names, each set
; to 1 ('' gives !null, i.e. no keywords).
function spd_geopack_vs_dlm_09_keys, names
  compile_opt idl2
  keys = !null
  foreach name, strsplit(names, ',', /extract) do begin
    if name eq '' then continue
    keys = (keys eq !null) ? create_struct(name, 1) : create_struct(keys, name, 1)
  endforeach
  return, keys
end

; Move point P (RE) along the straight line through it with unit direction
; U to the nearer intersection with the sphere of the given radius.
function spd_geopack_vs_dlm_09_to_shell, p, u, radius
  compile_opt idl2
  b = total(p*u)
  root = sqrt(b*b - total(p*p) + radius^2)
  s = (abs(-b + root) lt abs(-b - root)) ? (-b + root) : (-b - root)
  return, p + s*u
end

pro spd_geopack_vs_dlm_09_trace, ta16_path = ta16_path
  compile_opt idl2
  if ~spd_geopack_vs_dlm_09_have_dlm() then return
  results = []
  print, '======================================================================'
  print, 'Validation 09: field-line tracing (TRACE, TRACE_08), DLM versus native'
  print, '======================================================================'
  print, 'Lines in capital letters are printed by the DLM''s Fortran code.'
  print, 'Each field line is traced by geopack_trace (DLM) and spd_geopack_trace'
  print, '(native) from the same GSM start point (Earth radii). DIR = -1 traces'
  print, 'along B (to the northern footpoint), DIR = +1 against B (southern).'
  print, 'For standard traces both the end point and the number of points along'
  print, 'the line (FLINE) are compared. Refined traces are explained below.'

  have_ta16 = 1b
  if n_elements(ta16_path) gt 0 then begin
    dir = ta16_path
    if ~strmatch(dir, '*' + path_sep()) then dir += path_sep()
    geopack_ta16_setpath, dir
  endif else if getenv('GEOPACK_TA16_PATH') eq '' then have_ta16 = 0b

  xs = [-5d0, -6.6d0, 3d0, -4d0, 5d0]
  ys = [1d0, 0d0, 2d0, -3d0, 0d0]
  zs = [1d0, 0.5d0, 1d0, -2d0, -1d0]
  names = ['x', 'y', 'z']

  p96 = [2d0, -20d0, 2d0, -3d0, 0, 0, 0, 0, 0, 0]
  p01 = [2d0, -20d0, 2d0, -3d0, 3d0, 4d0, 0, 0, 0, 0]
  p04 = [2d0, -20d0, 2d0, -3d0, 0.3d0, 0.4d0, 0.5d0, 0.6d0, 0.7d0, 0.8d0]
  p15 = [2d0, 2d0, -3d0, 1d0, 0, 0, 0, 0, 0, 0]
  p16 = [2d0, -20d0, 1d0, 2d0, 0, 0, 0, 0, 0, 0]
  ; Each case: label, family suffix, keywords and PARMOD (IOPT for T89).
  cases = list()
  cases.add, {label:'dipole only', suffix:'', keys:'', par:0d0}
  cases.add, {label:'IGRF only', suffix:'', keys:'igrf', par:0d0}
  cases.add, {label:'IGRF + T89 (IOPT = 3)', suffix:'', keys:'igrf,t89', par:3d0}
  cases.add, {label:'IGRF + T96, PARMOD = [2, -20, 2, -3]', suffix:'', keys:'igrf,t96', par:p96}
  cases.add, {label:'IGRF + T01, PARMOD = [2, -20, 2, -3, 3, 4]', suffix:'', keys:'igrf,t01', par:p01}
  cases.add, {label:'IGRF + TS04, PARMOD = [2, -20, 2, -3, 0.3, ..., 0.8]', suffix:'', $
    keys:'igrf,ts04', par:p04}
  cases.add, {label:'IGRF + TA15B, PARMOD = [2, 2, -3, 1]', suffix:'', keys:'igrf,ta15b', par:p15}
  if have_ta16 then cases.add, {label:'IGRF + TA16, PARMOD = [2, -20, 1, 2]', suffix:'', $
    keys:'igrf,ta16', par:p16}
  cases.add, {label:'TRACE_08: IGRF + T96, PARMOD = [2, -20, 2, -3]', suffix:'_08', $
    keys:'igrf,t96', par:p96}

  ; Standard traces in both directions; refined traces to the equator
  ; outward only (DIR does not change their end point).
  modes = [{label:'standard trace to R0 = 1 RE', keys:'', dirs:'-1,1'}, $
    {label:'refined trace to the ionosphere (/REFINE, /IONOSPHERE)', keys:'refine,ionosphere', dirs:'-1,1'}, $
    {label:'refined trace to the magnetic equator (/REFINE, /EQUATOR)', keys:'refine,equator', dirs:'1'}]

  geopack_recalc, 2026, 81, 12, 0, 0
  spd_geopack_recalc, 2026, 81, 12, 0, 0
  geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
  spd_geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
  print, ''
  print, 'RECALC and RECALC_08 for year 2026, day of year 81, 12:00:00 UT.'

  print, ''
  print, 'Refined traces (/REFINE) locate the target with their own search, which'
  print, 'is not the same in the DLM and in spd_geopack, so the number of points'
  print, 'along these lines is shown but not compared. With /IONOSPHERE the target'
  print, 'is the shell r = 1.015696123 RE (100 km altitude). The DLM''s refined end'
  print, 'points lie up to about 5 km above or below that shell (a DLM error), the'
  print, 'native ones on it. To compare the footpoints, the DLM end point is'
  print, 'carried along the direction of the DLM''s own field there (internal plus'
  print, 'external model) to the shell, a straight step of at most a few km, and'
  print, 'compared with the native one.'
  shell = 1.015696123d0
  km = 6371.2d0

  foreach c, cases do begin
    ; The DLM's 2005 routines refuse to run after RECALC_08 and the 2008
    ; routines after RECALC, so the DLM's matching RECALC is called again.
    if c.suffix eq '' then geopack_recalc, 2026, 81, 12, 0, 0 $
    else geopack_recalc_08, 2026, 81, 12, 0, 0, vgse=[-400d0, 0d0, 0d0], /quiet
    dlm = 'geopack_trace' + c.suffix
    nat = 'spd_' + dlm
    print, ''
    print, '----------------------------------------------------------------------'
    print, c.label + ' (' + dlm + ' and ' + nat + ')'
    print, '----------------------------------------------------------------------'
    foreach mode, modes do begin
      keys = spd_geopack_vs_dlm_09_keys(strjoin([c.keys, mode.keys], ','))
      foreach dir, long(strsplit(mode.dirs, ',', /extract)) do begin
        n = n_elements(xs)
        ed = dblarr(n, 3)
        en = dblarr(n, 3)
        nd = lonarr(n)
        nn = lonarr(n)
        rows = strarr(n)
        for i = 0, n-1 do begin
          call_procedure, dlm, xs[i], ys[i], zs[i], dir, c.par, xf, yf, zf, fline=fl, _extra=keys
          ed[i, *] = [xf, yf, zf]
          nd[i] = (size(fl, /dimensions))[0]
          call_procedure, nat, xs[i], ys[i], zs[i], dir, c.par, xf, yf, zf, fline=fl, /quiet, _extra=keys
          en[i, *] = [xf, yf, zf]
          nn[i] = (size(fl, /dimensions))[0]
          rows[i] = 'start GSM (' + strjoin(string([xs[i], ys[i], zs[i]], format='(f0.2)'), ', ') + $
            ') RE, DIR = ' + string(dir, format='(i+0)') + ', end point:'
        endfor
        title = mode.label + ', DIR = ' + string(dir, format='(i+0)')
        case mode.keys of
          '': begin
            results = [results, spd_geopack_vs_dlm_09_compare(title, rows, names, ed, en, $
              unit='RE', show=2, tol=1d-9, /absolute)]
            same = array_equal(nd, nn)
            print, '  Number of points along each of the ' + strtrim(n, 2) + ' lines:'
            print, '    DLM:     ' + strjoin(strtrim(nd, 2), ', ')
            print, '    Native:  ' + strjoin(strtrim(nn, 2), ', ')
            print, '  ' + (same ? 'Same number of points on every line  ->  AGREE' : $
              'Different numbers of points  ->  DIFFER')
            results = [results, same]
          end
          'refine,ionosphere': begin
            hd = (sqrt(total(ed^2, 2)) - shell)*km
            hn = (sqrt(total(en^2, 2)) - shell)*km
            ; DLM end point carried along the DLM's own field (internal plus
            ; external model) onto the shell.
            external = (strsplit(c.keys, ',', /extract))[-1]
            ep = ed
            for i = 0, n-1 do begin
              p = reform(ed[i, *])
              if c.suffix eq '_08' then geopack_igrf_gsw_08, p[0], p[1], p[2], bx, by, bz $
              else if strpos(c.keys, 'igrf') ge 0 then geopack_igrf_gsm, p[0], p[1], p[2], bx, by, bz $
              else geopack_dip, p[0], p[1], p[2], bx, by, bz
              if external ne '' && external ne 'igrf' then begin
                call_procedure, 'geopack_' + external, c.par, p[0], p[1], p[2], ex, ey, ez
                bx += ex
                by += ey
                bz += ez
              endif
              u = [bx, by, bz]/sqrt(bx^2 + by^2 + bz^2)
              ep[i, *] = spd_geopack_vs_dlm_09_to_shell(p, u, shell)
            endfor
            print, ''
            print, title
            print, '  Height of each end point above the 100 km target shell (km):'
            print, '    DLM:     ' + strjoin(string(hd, format='(f0.3)'), ', ')
            print, '    Native:  ' + strjoin(string(hn, format='(f0.6)'), ', ')
            print, '  Number of points along each line (not compared): DLM ' + $
              strjoin(strtrim(nd, 2), ', ') + '; native ' + strjoin(strtrim(nn, 2), ', ')
            frows = strarr(n)
            for i = 0, n-1 do frows[i] = strmid(rows[i], 0, strlen(rows[i]) - strlen('end point:')) + $
              'footpoint on the shell:'
            results = [results, spd_geopack_vs_dlm_09_compare('  Footpoints on the 100 km shell (DLM ' + $
              'end point carried to the shell)', frows, names, ep, en, unit='RE', show=2, $
              tol=3d-5, /absolute, note=['3e-5 RE (0.2 km) is allowed; the DLM end points themselves', $
              'miss the shell by up to about 5 km.'])]
          end
          'refine,equator': begin
            print, ''
            results = [results, spd_geopack_vs_dlm_09_compare(title, rows, names, ed, en, $
              unit='RE', show=2, tol=1d-4, /absolute, note=['the DLM ends within about 1e-5 RE of ' + $
              'the point where r.B = 0, the native', 'code on it; 1e-4 RE (0.6 km) is allowed.'])]
            print, '  Number of points along each line (not compared): DLM ' + $
              strjoin(strtrim(nd, 2), ', ') + '; native ' + strjoin(strtrim(nn, 2), ', ')
          end
        endcase
      endforeach
    endforeach
  endforeach

  if ~have_ta16 then begin
    print, ''
    print, 'TA16 traces skipped: give ta16_path=''.../ta16 coefficients/'' (or set the'
    print, 'environment variable GEOPACK_TA16_PATH) to include them.'
  endif
  spd_geopack_vs_dlm_09_summary, results, 'field-line tracing'
end
