;+
; Procedure:
;     spd_geopack_speed_vs_dlm_04_trace
;
; Purpose:
;     Compare the speed of the native spd_geopack code and the GEOPACK DLM
;     for field-line tracing (TRACE): standard traces to R0 = 1 RE and
;     refined traces to the magnetic equator (/REFINE, /EQUATOR), with the
;     dipole or IGRF internal field, alone or with the T89, T96 or TS04
;     external model. Each case traces the same field lines with both,
;     prints the time of each, the time per trace and the ratio native/DLM,
;     and checks that both found the same end points. A table of all cases
;     ends the output. The whole run takes a few seconds.
;
; Calling Sequence:
;     spd_geopack_speed_vs_dlm_04_trace
;
; Requirements:
;     The GEOPACK DLM registered in IDL (IDL_DLM_PATH or dlm_register) and
;     general/spd_geopack on the IDL path.
;
; Notes:
;     Times are wall-clock times of one run; other programs running on the
;     computer change them. The DLM traces one start point per call, so
;     both are called once per start point and direction.
;     Only cases in which the DLM gives correct results are timed:
;     - Refined traces to the ionosphere (/REFINE, /IONOSPHERE) are not
;       timed: the DLM's end points miss the 100 km shell by up to about
;       5 km (validation/dlm/spd_geopack_vs_dlm_09_trace.pro).
;     - The start points are those of spd_geopack_vs_dlm_09_trace.pro. DLM
;       11.2 can crash IDL in a refined IGRF trace to the equator from a
;       few rare start points; these are not among
;       them.
;     Standard end points must agree to 1e-9 RE. The DLM's refined
;     equator end points lie within about 1e-5 RE of the equator, the
;     native ones on it, so 1e-4 RE is allowed for them.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/validation/speed/spd_geopack_speed_vs_dlm_04_trace.pro $
;-

; Return 1 if the GEOPACK DLM can be loaded; otherwise explain and return 0.
function spd_geopack_speed_vs_dlm_04_have_dlm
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

; A time in seconds as readable text, in s, ms or microseconds.
function spd_geopack_speed_vs_dlm_04_time, seconds
  compile_opt idl2
  if seconds ge 1d0 then return, string(seconds, format='(f0.3)') + ' s'
  if seconds ge 1d-3 then return, string(seconds*1d3, format='(f0.3)') + ' ms'
  return, string(seconds*1d6, format='(f0.3)') + ' microseconds'
end

; Print one timed case and add it to TABLE (a list).
; title: what was timed. what: the repeated work, e.g. '20 calls with 1000
; positions each'. count, item: number of items and their name for the time
; per item, e.g. 20000 and 'position'. tdlm, tnat: elapsed seconds.
; dlm, native: the results of the last call of each, compared with relative
; tolerance TOL to show that both computed the same thing.
pro spd_geopack_speed_vs_dlm_04_case, table, title, what, count, item, tdlm, tnat, $
  dlm, native, tol = tol
  compile_opt idl2
  if n_elements(tol) eq 0 then tol = 1d-9
  d = double(dlm)
  v = double(native)
  diff = abs(d - v)
  both_nan = finite(d, /nan) and finite(v, /nan)
  diff[where(both_nan, /null)] = 0d0
  relative = max(diff, /nan)/(max(abs(d), /nan) > 1d-300)
  same = (total(finite(diff, /nan)) eq 0) && (relative le tol)
  print, ''
  print, title
  print, '  Work: ' + what
  print, '    DLM:     ' + spd_geopack_speed_vs_dlm_04_time(tdlm) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_04_time(tdlm/count) + ' per ' + item
  print, '    Native:  ' + spd_geopack_speed_vs_dlm_04_time(tnat) + ' in total, ' + $
    spd_geopack_speed_vs_dlm_04_time(tnat/count) + ' per ' + item
  print, '  Ratio of times native/DLM: ' + string(tnat/(tdlm > 1d-9), format='(f0.2)')
  print, '  Results: ' + (same ? 'the same' : 'NOT the same') + $
    ' (largest relative difference ' + string(relative, format='(g0.2)') + $
    ', allowed ' + string(tol, format='(g0.2)') + ')'
  table.add, {title:title, tdlm:tdlm, tnat:tnat, same:same}
end

; Print the table of all cases. Also clear IDL's floating-point flags, which
; some DLM routines set internally, so that IDL does not print an unexplained
; error message at the end.
pro spd_geopack_speed_vs_dlm_04_summary, table, topic
  compile_opt idl2
  void = check_math()
  print, ''
  print, '======================================================================'
  print, 'SUMMARY (' + topic + '): times in seconds'
  print, '======================================================================'
  print, 'case', 'DLM', 'native', 'nat/DLM', format='(a-44, a10, a10, a9)'
  foreach row, table do print, strmid(row.title, 0, 43), row.tdlm, row.tnat, $
    row.tnat/(row.tdlm > 1d-9), format='(a-44, f10.4, f10.4, f9.2)'
  nsame = 0
  foreach row, table do nsame += row.same
  print, ''
  print, 'In ' + strtrim(nsame, 2) + ' of ' + strtrim(n_elements(table), 2) + $
    ' cases the DLM and the native code returned the same results.'
  print, 'Times are wall-clock times of one run on this computer; other programs'
  print, 'running at the same time change them, so compare only large ratios.'
end

; Keyword structure from a comma-separated list of keyword names, each set
; to 1 ('' gives !null, i.e. no keywords).
function spd_geopack_speed_vs_dlm_04_keys, names
  compile_opt idl2
  keys = !null
  foreach name, strsplit(names, ',', /extract) do begin
    if name eq '' then continue
    keys = (keys eq !null) ? create_struct(name, 1) : create_struct(keys, name, 1)
  endforeach
  return, keys
end

pro spd_geopack_speed_vs_dlm_04_trace
  compile_opt idl2
  if ~spd_geopack_speed_vs_dlm_04_have_dlm() then return
  table = list()
  print, '======================================================================'
  print, 'Speed 04: field-line tracing (TRACE), DLM versus native'
  print, '======================================================================'
  print, 'Each case traces the same field lines with geopack_trace (DLM) and'
  print, 'spd_geopack_trace (native), one start point and direction per call,'
  print, 'and prints both times. Refined traces to the ionosphere are not timed'
  print, '(the DLM''s end points miss the 100 km shell by up to about 5 km).'

  xs = [-5d0, -6.6d0, 3d0, -4d0, 5d0]
  ys = [1d0, 0d0, 2d0, -3d0, 0d0]
  zs = [1d0, 0.5d0, 1d0, -2d0, -1d0]
  ns = n_elements(xs)
  p96 = [2d0, -20d0, 2d0, -3d0, 0, 0, 0, 0, 0, 0]
  p04 = [2d0, -20d0, 2d0, -3d0, 0.3d0, 0.4d0, 0.5d0, 0.6d0, 0.7d0, 0.8d0]

  geopack_recalc, 2026, 81, 12, 0, 0
  spd_geopack_recalc, 2026, 81, 12, 0, 0
  print, ''
  print, 'RECALC for year 2026, day of year 81, 12:00 UT. Start points (GSM, RE):'
  for i = 0, ns-1 do print, '  (' + strjoin(string([xs[i], ys[i], zs[i]], format='(f0.2)'), ', ') + ')'

  cases = list( $
    {label:'dipole', keys:'', par:0d0, nrep:20L}, $
    {label:'IGRF', keys:'igrf', par:0d0, nrep:10L}, $
    {label:'IGRF + T89', keys:'igrf,t89', par:3d0, nrep:6L}, $
    {label:'IGRF + T96', keys:'igrf,t96', par:p96, nrep:2L}, $
    {label:'IGRF + TS04', keys:'igrf,ts04', par:p04, nrep:2L})
  modes = [{label:'standard', keys:'', dirs:'-1,1', tol:1d-9}, $
    {label:'refined to equator', keys:'refine,equator', dirs:'1', tol:1d-4}]

  foreach mode, modes do begin
    dirs = long(strsplit(mode.dirs, ',', /extract))
    foreach c, cases do begin
      keys = spd_geopack_speed_vs_dlm_04_keys(strjoin([c.keys, mode.keys], ','))
      ; The refined equator search is slower; fewer repetitions.
      nrep = (mode.keys eq '') ? c.nrep : ((c.nrep/4) > 1)
      ntrace = nrep*ns*n_elements(dirs)
      ed = dblarr(ns*n_elements(dirs), 3)
      en = ed
      t0 = systime(/seconds)
      for k = 0L, nrep-1 do foreach dir, dirs, j do for i = 0, ns-1 do begin
        geopack_trace, xs[i], ys[i], zs[i], dir, c.par, xf, yf, zf, _extra=keys
        ed[i + j*ns, *] = [xf, yf, zf]
      endfor
      tdlm = systime(/seconds) - t0
      t0 = systime(/seconds)
      for k = 0L, nrep-1 do foreach dir, dirs, j do for i = 0, ns-1 do begin
        spd_geopack_trace, xs[i], ys[i], zs[i], dir, c.par, xf, yf, zf, /quiet, _extra=keys
        en[i + j*ns, *] = [xf, yf, zf]
      endfor
      tnat = systime(/seconds) - t0
      spd_geopack_speed_vs_dlm_04_case, table, 'TRACE ' + c.label + ', ' + mode.label, $
        strtrim(ntrace, 2) + ' traces (' + strtrim(ns, 2) + ' start points' + $
        ((n_elements(dirs) gt 1) ? ' x 2 directions' : ', DIR = +1') + ' x ' + $
        strtrim(nrep, 2) + ' repetitions)', ntrace, 'trace', tdlm, tnat, ed, en, tol=mode.tol
    endforeach
  endforeach

  spd_geopack_speed_vs_dlm_04_summary, table, 'TRACE'
end
