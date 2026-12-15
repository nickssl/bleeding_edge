;+
; Procedure:
;     spd_geopack_trace
;
; Purpose:
;     Trace magnetic field lines of an internal (dipole or IGRF) plus an
;     optional external field model in GSM coordinates. Replacement for
;     GEOPACK_TRACE of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_trace, xi, yi, zi, dir, par, xf, yf, zf
;
; Inputs:
;     xi, yi, zi: Start position(s) in GSM (Earth radii).
;     dir: -1 to trace along B, +1 against B.
;     par: T89 uses one integer IOPT (1-7) for all starts or one per start.
;         A nonfinite IOPT gives that start status 'invalid_input'.
;         Other models use a 10-element PARMOD or an [n,10] matrix for n starts.
;         A start whose used PARMOD entries are not finite, whose Pdyn
;         PARMOD[0] is <= 0, or (TA15B, TA15N) whose coupling index
;         PARMOD[3] is negative gets status 'invalid_input'.
;         Ignored without a model.
;
; Outputs:
;     xf, yf, zf: End position(s) (Earth radii).
;
; Keywords:
;     r0: Inner stopping radius of standard traces (Earth radii, default 1).
;         A standard trace starting below R0 and heading inward returns the
;         start as its only point with status 'inside_target'. One heading
;         outward is traced, so a footpoint (which GEOPACK interpolates
;         slightly inside R0) can be traced to its conjugate point.
;     rlim: Outer stopping radius (Earth radii, default 100 as in the DLM).
;     fline: Output [npoints,3] array of the traced positions (one start only).
;     status: Output stopping reason per start: 'inner_boundary' (reached R0),
;         'ionosphere' or 'equator' (refined target reached), 'outer_limit',
;         'model_limit', 'reversal_limit', 'point_limit' (10000 points),
;         'inside_target', 'invalid_input', 'null_field', 'invalid_field',
;         'unresolved_field' or 'no_progress' (DSMAX too small to move the
;         position in double precision). For the last five the end point is
;         NaN. Check STATUS before using an end point as a footpoint: an
;         'outer_limit', 'model_limit', 'reversal_limit' or 'point_limit'
;         end point is finite but is not on the target.
;     tilt: Dipole tilt (degrees). Default: from the last RECALC (or EPOCH).
;     igrf: Use the IGRF internal field (default: centered dipole).
;     t89, t96, t01, ts04, ts07, ta15b, ta15n, ta16: External field model (at
;         most one; default none).
;     storm: With /T01, use the storm-time T01 model.
;     iopgen, iopt, iopb, iopr: Integer source selectors of TS04. TS07
;         uses IOPGEN only (see spd_geopack_ts04 and spd_geopack_ts07).
;     noboundary: Do not stop at RLIM or at the outer limits below.
;     refine: Locate the target crossing on the integrated path.
;     ionosphere: With /REFINE, trace to r = 1.015696123 RE (about 100 km).
;     equator: With /REFINE, trace outward to the magnetic equator, where the
;         radial field component changes sign.
;     epoch: CDF_EPOCH time (milliseconds), one value or one per start.
;         A nonfinite, fill or out-of-range epoch gives status 'invalid_input',
;         as does (2008 family) a time at which the solar wind velocity of the
;         last RECALC_08 is aligned with the magnetic axis, leaving GSW undefined.
;     quiet: Suppress informational messages. Without it, the T01 storm
;         message and the TA15 extrapolation warning are printed once per call.
;     help: Print the calling sequence and return.
;
; Notes:
;     Standard traces follow GEOPACK TRACE: Runge-Kutta-Merson steps, stops at
;     r < R0, r > RLIM, X > 20 RE and Y^2 + Z^2 > 1600 RE^2. The 2008 family
;     (TRACE_08) also stops after more than four radial reversals, as the
;     current Geopack-2008_dp.for does; the legacy family has no such stop,
;     as in GEOPACK-2005 TRACE.
;     Both standard and refined traces stop at X = -30 RE with TS07 (status
;     'model_limit'), because the TS07D tail expansion diverges tailward of
;     it. This is a native choice: GEOPACK 11.2 only warns and continues.
;     T01, TS04 and TA16 are traced beyond their fitted X >= -15 RE, as in
;     TRACE_08 and the DLM.
;     Refined traces evaluate the end point on the accepted integration step.
;     A refined trace that starts on or inside the target shell stops only if
;     it heads inward. With /EQUATOR, a start where the field is tangent to
;     the sphere is the equator only if r has a maximum there.
;     R0 is ignored with /REFINE (with a warning, as in the DLM).
;     Several start points in one call (without EPOCH arrays or FLINE) are
;     traced side by side: every model evaluation covers all lines still
;     being integrated, which is several times faster than one call per
;     start for hundreds of starts. Each line takes the same steps and ends
;     at the same point, bit for bit, as when it is traced alone.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_trace.pro $
;-

pro spd_geopack_trace, xi, yi, zi, dir, par, xf, yf, zf, r0 = r0, rlim = rlim, fline = fline, $
  tilt = tilt, igrf = igrf, t89 = t89, t96 = t96, t01 = t01, ts04 = ts04, ts07 = ts07, $
  ta15b = ta15b, ta15n = ta15n, ta16 = ta16, storm = storm, noboundary = noboundary, $
  refine = refine, equator = equator, ionosphere = ionosphere, epoch = epoch, quiet = quiet, $
  iopgen = iopgen, iopt = iopt, iopb = iopb, iopr = iopr, help = help, $
  dsmax = dsmax, err = err, spd_v08 = spd_v08, status = status
  compile_opt idl2
  if keyword_set(help) then begin
    print, 'spd_geopack_trace[_08],xi,yi,zi,dir,par,xf,yf,zf'
    print, 'Keywords: R0,RLIM,FLINE,TILT,IGRF,T89,T96,T01,TS04,TS07,TA15B,TA15N,TA16,'
    print, ' STORM,NOBOUNDARY,REFINE,EQUATOR,IONOSPHERE,EPOCH,QUIET,IOPGEN,IOPT,IOPB,IOPR,STATUS'
    print, ' TRACE_08 also accepts DSMAX and ERR.'
    return
  endif
  dims = spd_geopack_dims(xi, yi, zi, epoch, tilt, dir, count = n)
  if arg_present(fline) && n ne 1 then message, 'Keyword FLINE requires a single input coordinate.'
  flags = [keyword_set(t89), keyword_set(t96), keyword_set(t01), keyword_set(ts04), $
    keyword_set(ts07), keyword_set(ta15b), keyword_set(ta15n), keyword_set(ta16)]
  if total(flags) gt 1 then message, 'Choose at most one external magnetic field model.'
  names = ['T89', 'T96', 'T01', 'TS04', 'TS07', 'TA15B', 'TA15N', 'TA16']
  selected = where(flags, count)
  model = 'NONE'
  ndriver = 0l
  if count ne 0 then begin
    model = names[selected[0]]
    ; Contiguous, used entries of PAR: T89, T96, T01, TS04, TS07, TA15B/N, TA16.
    ndrivers = [1, 4, 6, 10, 1, 4, 4, 4]
    ndriver = ndrivers[selected[0]]
    if model eq 'T89' then begin
      if n_elements(par) ne 1 && n_elements(par) ne n then $
        message, 'T89 requires one IOPT or one per trace start.'
      spd_geopack_t89_check_iopt, par, /allow_missing
    endif else begin
      rows = spd_geopack_parmod_rows(par)
      if rows ne 1 && rows ne n then message, 'PARMOD requires one row or one per trace start.'
      if rows eq 1 then shared_par = reform(double(par), 10) else matrix = double(par)
      if model eq 'TA15B' || model eq 'TA15N' then begin
        index = (rows eq 1) ? shared_par[3] : matrix[*, 3]
        spd_geopack_ta15_check_index, model, index, quiet = quiet
      endif
    endelse
  endif
  ; Print once per call; the field evaluations of the trace are quiet.
  if model eq 'T01' && keyword_set(storm) && ~keyword_set(quiet) then message, /informational, $
    'T01 storm version is retained for compatibility and is no longer maintained.'
  if n_elements(r0) eq 0 then inner = 1d0 else inner = double(r0)
  ; GEOPACK 11.2 stops standard and refined traces at 100 RE unless RLIM is given.
  if n_elements(rlim) eq 0 then outer = 100d0 else outer = double(rlim)
  if n_elements(dsmax) eq 0 then begin
    maxstep = 2d0
    if keyword_set(spd_v08) then maxstep = 0.1d0
  endif else maxstep = double(dsmax)
  if n_elements(err) eq 0 then tolerance = 1d-4 else tolerance = double(err)
  if keyword_set(equator) && ~keyword_set(refine) then message, 'EQUATOR requires REFINE.'
  if keyword_set(ionosphere) && ~keyword_set(refine) then message, 'IONOSPHERE requires REFINE.'
  if keyword_set(equator) && keyword_set(ionosphere) then message, 'Choose EQUATOR or IONOSPHERE.'
  if keyword_set(refine) then begin
    if n_elements(r0) ne 0 then message, /informational, $
      'Keyword R0 is not valid for use with REFINE; it is ignored.'
    inner = 1.015696123d0
  endif
  limits = [inner, outer, maxstep, tolerance]
  if n_elements(limits) ne 4 || total(finite(limits)) ne 4 then message, 'R0, RLIM, DSMAX and ERR must be finite scalars.'
  if inner le 0d0 || outer le inner || maxstep le 0d0 || tolerance le 0d0 then $
    message, 'Require 0<R0<RLIM and positive DSMAX and ERR.'
  controls = spd_geopack_source_options(model, iopgen, iopt, iopb, iopr)
  ; The TS07 fit and the TA16 coefficient version are read once per call.
  if model eq 'TS07' then begin
    config = spd_geopack_config()
    if ~config.dynamicready then message, 'Load time-specific TS07 coefficients with SPD_GEOPACK_TS07_LOADCOEF first.'
  endif
  ta16version = 0l
  if model eq 'TA16' then ta16version = (spd_geopack_config()).ta16Version
  ox = replicate(!values.d_nan, n)
  oy = ox
  oz = ox
  reasons = replicate('invalid_input', n)
  if arg_present(fline) then fline = reform(replicate(!values.d_nan, 3), 1, 3)
  ; Several start points that share one state (no EPOCH array) and no FLINE
  ; are traced side by side (spd_geopack_trace_batch): the start checks
  ; below are the same, the lines are then integrated together, each model
  ; evaluation covering all lines, with the same result per line as a
  ; single-line trace.
  batch = n gt 1 && ~arg_present(fline) && n_elements(epoch) le 1
  if batch then begin
    batch_index = list()
    batch_contexts = list()
    batch_start = list()
    batch_dir = list()
  endif
  for i = 0l, n - 1l do begin
    direction = spd_geopack_value(dir, i)
    p = [spd_geopack_value(xi, i), spd_geopack_value(yi, i), spd_geopack_value(zi, i)]
    input_values = [p, direction]
    if n_elements(epoch) gt 0 then begin
      if spd_geopack_epoch_invalid(spd_geopack_value(epoch, i)) then continue
    endif
    if n_elements(tilt) gt 0 then input_values = [input_values, spd_geopack_value(tilt, i)]
    params = dblarr(10)
    if model eq 'T89' then params[0] = spd_geopack_value(par, i) $
    else if model ne 'NONE' then begin
      if rows eq 1 then params = shared_par else params = reform(matrix[i, *], 10)
    endif
    if ndriver lt 10 then params[ndriver : *] = 0d0
    if ndriver gt 0 then input_values = [input_values, params[0 : ndriver - 1]]
    ; Scalar FINITE avoids a spurious IEEE invalid flag from some IDL SIMD
    ; implementations when a vector contains a quiet NaN.
    valid = 1b
    foreach input_value, input_values do if ~finite(input_value) then valid = 0b
    if ~valid then continue
    ; Physically invalid drivers of one start do not stop the other starts.
    if model ne 'T89' && model ne 'NONE' then begin
      if params[0] le 0d0 then continue
      if (model eq 'TA15B' || model eq 'TA15N') && params[3] lt 0d0 then continue
    endif
    if abs(direction) ne 1d0 then message, 'DIR must be +1 or -1.'
    spd_geopack_prepare, epoch, i, v08 = spd_v08, quiet = quiet, reported = reported, /optional_gsw
    state = spd_geopack_state(v08 = spd_v08)
    ; GSW (and the tilt) are undefined where the saved wind is aligned with
    ; the magnetic axis: such a start is invalid; without EPOCH every start is.
    if ~state.gsw_valid then begin
      if n_elements(epoch) eq 0 then message, $
        'VGSE of the last RECALC_08 is aligned with the magnetic axis; GSW and the tilt are undefined.'
      continue
    endif
    angle = state.tilt * 180d0 / !dpi
    if n_elements(tilt) ne 0 then angle = spd_geopack_value(tilt, i)
    ; RECALC fixes the field coefficients and frame throughout this launch.
    frame = keyword_set(spd_v08) ? 6l : 4l
    to_geo = transpose(state.frames[*, *, 0]) # state.frames[*, *, frame]
    axis = [sin(angle * !dpi / 180d0), 0d0, cos(angle * !dpi / 180d0)]
    ; Tilt in radians, converted as the model wrappers convert TILT.
    ps = angle * (!dpi / 180d0)
    context = {model: model, par: params, tilt: angle, ps: ps, kp: long(params[0]), $
      options: controls, ta16Version: ta16version, inigrf: keyword_set(igrf), field_status: '', $
      to_geo: to_geo, g: state.g, h: state.h, dipole_axis: axis, moment: state.moment, $
      v08: keyword_set(spd_v08), storm: keyword_set(storm), quiet: keyword_set(quiet), $
      iopgen: controls[0], iopt: controls[1], iopb: controls[2], iopr: controls[3]}
    if batch then begin
      batch_index.add, i
      batch_contexts.add, context
      batch_start.add, p
      batch_dir.add, double(direction)
      continue
    endif
    points = spd_geopack_trace_engine(p, direction, context, inner, outer, maxstep, tolerance, $
      noboundary = noboundary, refine = refine, equator = equator, status = reason)
    last = (size(points, /dimensions))[0] - 1l
    if context.field_status eq '' then begin
      ox[i] = points[last, 0]
      oy[i] = points[last, 1]
      oz[i] = points[last, 2]
      reasons[i] = reason
    endif else reasons[i] = context.field_status
    if arg_present(fline) then fline = points
  endfor
  if batch then begin
    m = batch_index.count()
    if m gt 0 then begin
      ; Per-line tilt, parameters and dipole axis; shared state.
      first = batch_contexts[0]
      ps = dblarr(m)
      pars = dblarr(m, 10)
      kps = lonarr(m)
      axes = dblarr(m, 3)
      for k = 0l, m - 1l do begin
        c = batch_contexts[k]
        ps[k] = c.ps
        pars[k, *] = c.par
        kps[k] = c.kp
        axes[k, *] = c.dipole_axis
      endfor
      par_shared = 1b
      for k = 1l, m - 1l do if ~array_equal(pars[k, *], pars[0, *]) then par_shared = 0b
      bc = {model: first.model, inigrf: first.inigrf, to_geo: first.to_geo, g: first.g, h: first.h, $
        moment: first.moment, v08: first.v08, storm: first.storm, quiet: first.quiet, $
        options: first.options, ta16Version: first.ta16Version, $
        ps: ptr_new(ps), par: ptr_new(pars), kp: ptr_new(kps), axis: ptr_new(axes), $
        ps_shared: array_equal(ps, ps[0]), ps1: ps[0], par_shared: par_shared, $
        par1: reform(pars[0, *], 10), kp_shared: array_equal(kps, kps[0]), kp1: kps[0]}
      starts = reform(batch_start.toArray(), m, 3)
      resolve_routine, 'spd_geopack_trace_engine', /is_function, /no_recompile
      ends = spd_geopack_trace_batch(starts, batch_dir.toArray(), bc, batch_contexts, inner, outer, $
        maxstep, tolerance, noboundary = noboundary, refine = refine, equator = equator, $
        status = why, field_status = failure)
      ptr_free, bc.ps, bc.par, bc.kp, bc.axis
      index = batch_index.toArray()
      for k = 0l, m - 1l do begin
        i = index[k]
        if failure[k] eq '' then begin
          ox[i] = ends[k, 0]
          oy[i] = ends[k, 1]
          oz[i] = ends[k, 2]
          reasons[i] = why[k]
        endif else reasons[i] = failure[k]
      endfor
    endif
    obj_destroy, [batch_index, batch_contexts, batch_start, batch_dir]
  endif
  xf = spd_geopack_form(ox, dims)
  yf = spd_geopack_form(oy, dims)
  zf = spd_geopack_form(oz, dims)
  status = spd_geopack_form(reasons, dims)
end
