;+
; Function:
;     spd_geopack_trace_field
;
; Purpose:
;     Internal total-field evaluator for native GEOPACK tracing.
;-

function spd_geopack_trace_field, p, context
  compile_opt idl2
  if context.field_status ne '' then return, dblarr(3)
  if min(finite(p)) eq 0 || max(abs(p)) eq 0d0 then begin
    context.field_status = 'invalid_field'
    return, dblarr(3)
  endif
  if context.inigrf then begin
    internal = spd_geopack_igrf_cartesian(p, context.to_geo, context.g, context.h)
  endif else begin
    r2 = total(p*p, /double)
    axial = total(p*context.dipole_axis, /double)
    internal = (context.moment/r2^2.5d0)*(r2*context.dipole_axis - 3d0*axial*p)
  endelse
  ex = 0d0
  ey = 0d0
  ez = 0d0
  ; The external model is called directly, without the public wrapper:
  ; TRACE has already validated the drivers and the tilt for this start,
  ; and CONTEXT holds the tilt in radians (converted exactly as the wrapper
  ; converts TILT), the source selectors and the TA16 coefficient version.
  ; The wrapper's per-call checks and state lookups are thus done once per
  ; trace instead of once per field evaluation. The field values are the
  ; same bits as through the wrapper.
  case context.model of
    'T89': spd_geopack_t89_field, context.kp, p[0], p[1], p[2], ex, ey, ez, ps = context.ps
    'T96': spd_geopack_t96_field, context.par, p[0], p[1], p[2], ex, ey, ez, ps = context.ps
    'T01': begin
      if context.storm then spd_geopack_t01s_field, context.par, p[0], p[1], p[2], ex, ey, ez, ps = context.ps $
        else spd_geopack_t01_field, context.par, p[0], p[1], p[2], ex, ey, ez, ps = context.ps
    end
    'TS04': spd_geopack_ts04_field, context.par, p[0], p[1], p[2], ex, ey, ez, ps = context.ps, $
      options = context.options
    'TS07': spd_geopack_ts07_field, context.options, context.par, context.ps, p[0], p[1], p[2], ex, ey, ez
    'TA15B': spd_geopack_ta15_field, 'B', context.par, context.ps, p[0], p[1], p[2], ex, ey, ez
    'TA15N': spd_geopack_ta15_field, 'N', context.par, context.ps, p[0], p[1], p[2], ex, ey, ez
    'TA16': spd_geopack_ta16_field, context.ta16version, context.par, context.ps, p[0], p[1], p[2], ex, ey, ez
    else:
  endcase
  field = internal+[ex[0], ey[0], ez[0]]
  if min(finite(field)) eq 0 then begin
    context.field_status = 'invalid_field'
    return, dblarr(3)
  endif
  if max(abs(field)) eq 0d0 then context.field_status = 'null_field'
  return, field
end

;+
; Function:
;     spd_geopack_trace_rhs
;
; Purpose:
;     Internal unit-vector right hand side; positive ds traces antiparallel to B.
;-

function spd_geopack_trace_rhs, p, scale, context
  compile_opt idl2
  b = spd_geopack_trace_field(p, context)
  if context.field_status ne '' then return, dblarr(3)
  magnitude = sqrt(total(b*b, /double))
  if ~finite(magnitude) || magnitude eq 0d0 then begin
    ; Normalize a finite nonzero vector even if squaring it over/underflows.
    b/=max(abs(b))
    magnitude = sqrt(total(b*b, /double))
  endif
  return, b*(scale/magnitude)
end

;+
; Function:
;     spd_geopack_trace_step
;
; Purpose:
;     Integrate a signed field-line step with the Runge-Kutta-Merson method.
;
; References:
;     STEP (GEOPACK-2005) and STEP_08 (Geopack-2008_dp.for) of N. A. Tsyganenko.
;-

;+
; Procedure:
;     spd_geopack_trace_check_null
;
; Purpose:
;     A reversal of the unit tangent alone can occur on a curved field line.
;     For nearly antiparallel fields on the first tangent stage, bracket the
;     zero of the projected field and examine the full field at the root.
;     This prevents repeated tiny steps across a null on its symmetry axis.
;-
pro spd_geopack_trace_check_null, p, q, context
  compile_opt idl2
  b = spd_geopack_trace_field(p, context)
  axis = b/sqrt(total(b*b, /double))
  endb = spd_geopack_trace_field(q, context)
  scale = max(abs([b, endb]))
  lo = p
  hi = q
  smallest = scale
  for n = 0, 55 do begin
    mid = (lo+hi)*0.5d0
    if array_equal(mid, lo) || array_equal(mid, hi) then break
    b = spd_geopack_trace_field(mid, context)
    if context.field_status ne '' then return
    smallest = smallest < max(abs(b))
    projection = total(b*axis, /double)
    if max(abs(b-projection*axis)) gt 1d-8*scale then return
    if projection gt 0d0 then lo = mid else hi = mid
  endfor
  if smallest le 1d-12*scale then context.field_status = 'unresolved_field'
end


function spd_geopack_trace_step, p, ds, dsmax, err, context, accepted_ds = accepted_ds
  compile_opt idl2
  for retry = 0L, 100L do begin
    scale = -ds/3d0
    r1 = spd_geopack_trace_rhs(p, scale, context)
    ; A failure at the current point ends the trace.
    if context.field_status ne '' then return, p
    r2 = spd_geopack_trace_rhs(p+r1, scale, context)
    if total(r1*r2, /double) lt -(1d0-1d-12)*scale^2 then spd_geopack_trace_check_null, p, p+r1, context
    r3 = spd_geopack_trace_rhs(p+0.5d0*(r1+r2), scale, context)
    r4 = spd_geopack_trace_rhs(p+0.375d0*(r1+3d0*r3), scale, context)
    r5 = spd_geopack_trace_rhs(p+1.5d0*(r1-3d0*r3+4d0*r4), scale, context)
    if context.field_status ne '' then begin
      ; A trial stage of a step that is then discarded must not end the trace:
      ; reaching a singular point there (e.g. the origin) only means that the
      ; step is too long. Retry with a shorter step; an unresolved null and a
      ; failure that persists after 100 reductions are final.
      if retry eq 100L || context.field_status eq 'unresolved_field' then return, p
      context.field_status = ''
      ds = (abs(ds) gt dsmax) ? (2d0*(ds ge 0d0)-1d0)*dsmax : 0.5d0*ds
      continue
    endif
    error = total(abs(r1-4.5d0*r3+4d0*r4-0.5d0*r5), /double)
    if error gt err then begin
      ds*=0.5d0
      continue
    endif
    if abs(ds) gt dsmax then begin
      ds = (2d0*(ds ge 0d0)-1d0)*dsmax
      continue
    endif
    result = p+0.5d0*(r1+4d0*r4+r5)
    accepted_ds = ds
    ; A step too short to change the position in double precision would
    ; repeat forever; report it instead of filling the point budget.
    if array_equal(result, p) then begin
      context.field_status = 'no_progress'
      return, p
    endif
    ; Step growth tests of GEOPACK STEP (|ds| < 1.33) and STEP_08 (signed
    ; ds < dsmax/1.5; a grown negative step is clipped on the next call).
    grow = abs(ds) lt 1.33d0
    if context.v08 then grow = ds lt dsmax/1.5d0
    if (error lt 0.04d0*err) && grow then ds*=1.5d0
    return, result
  endfor
  message,'Field line integration failed to converge after 100 step reductions.'
end

;+
; Function:
;     spd_geopack_trace_arc
;
; Purpose:
;     Integrate a complete signed arc, including all accepted adaptive substeps.
;     Used during event refinement so a rejected/halved trial is never mistaken
;     for reaching the originally requested midpoint.
;-

function spd_geopack_trace_arc, p0, distance, err, context
  compile_opt idl2
  p = double(p0)
  remaining = double(distance)
  for iteration = 0L, 9999L do begin
    if abs(remaining) le 1d-12 then return, p
    step = remaining
    p = spd_geopack_trace_step(p, step, abs(remaining), err, context, accepted_ds = accepted)
    if context.field_status ne '' then return, p
    remaining-=accepted
  endfor
  message,'Refined field line substeps failed to cover the requested arc.'
end

;+
; Function:
;     spd_geopack_trace_beyond
;
; Purpose:
;     Outer stops of standard and refined traces other than RLIM: X > 20 RE and
;     Y^2+Z^2 > 1600 RE^2 (GEOPACK TRACE and TRACE_08), and X < -30 RE for
;     TS07, whose tail expansion diverges there (GEOPACK 11.2 only warns).
;-
function spd_geopack_trace_beyond, p, context
  compile_opt idl2
  return, p[0] gt 20d0 || (p[1]*p[1])+(p[2]*p[2]) gt 1600d0 || $
    (context.model eq 'TS07' && p[0] lt -30d0)
end

;+
; Function:
;     spd_geopack_trace_probe
;
; Purpose:
;     Radius reached after a short arc in the signed direction SIGN_DIR.
;     Classifies a launch where the field is tangent to the sphere through
;     the start (a radial maximum, a minimum or an inflection).
;-
function spd_geopack_trace_probe, p, sign_dir, r, dsmax, err, context
  compile_opt idl2
  q = spd_geopack_trace_arc(p, sign_dir*((1d-3*r) < dsmax), err, context)
  if context.field_status ne '' then return, !values.d_nan
  return, sqrt(total(q*q, /double))
end

;+
; Function:
;     spd_geopack_trace_refined
;
; Purpose:
;     Refined tracing stops at the first event along the chosen field-line branch.
;     The equator used by GEOPACK is the outward radial turning point (r.B=0).
;-

;+
; Function:
;     spd_geopack_trace_event_value
;
; Purpose:
;     Signed distance from an event along a refined trace at point Q:
;     r.B for the equator (zero where the radial field changes sign),
;     r - LEVEL for the ionosphere and RLIM, and +1/-1 outside/inside the
;     outer box (spd_geopack_trace_beyond) for 'model_limit'.
;-
function spd_geopack_trace_event_value, q, kind, level, context
  compile_opt idl2
  case kind of
    'equator': return, total(q*spd_geopack_trace_field(q, context), /double)
    'model_limit': return, spd_geopack_trace_beyond(q, context) ? 1d0 : -1d0
    else: return, sqrt(total(q*q, /double))-level
  endcase
end

;+
; Function:
;     spd_geopack_trace_intersect
;
; Purpose:
;     Locate an event on the signed arc actually accepted by the Merson integrator.
;     The bracket is expressed as fractions of that arc, measured from its start.
;
; Notes:
;     Every trial point is a real integration of the field line from the
;     start of the step to that fraction of the arc (spd_geopack_trace_arc),
;     so the located point lies on the integrated field line; only the
;     choice of trial fractions differs between the methods below.
;     For the smooth events (ionosphere, RLIM, equator) the root is found
;     with the Illinois variant of regula falsi, which converges
;     superlinearly from both ends; a bisection step is taken whenever an
;     update fails to halve the bracket twice in a row, so the worst case
;     is no slower than bisection. This needs far fewer arc integrations
;     than plain bisection (typically 5-8 instead of about 30). The search
;     stops when the bracket is at most 5e-10 RE of arc long (the original
;     criterion), or, for the radius events, when the point is within
;     1e-12 RE of the target radius. The box limit ('model_limit') is a step
;     function and keeps plain bisection.
;-
function spd_geopack_trace_intersect, p, arc, first, last, kind, level, positive, err, context, fraction
  compile_opt idl2
  lo = first
  hi = last
  smooth = kind ne 'model_limit'
  if smooth then begin
    ; Values at both ends of the bracket. A zero value is the event itself.
    qa = (lo eq 0d0) ? p : spd_geopack_trace_arc(p, arc*lo, err, context)
    if context.field_status ne '' then return, qa
    fa = spd_geopack_trace_event_value(qa, kind, level, context)
    if context.field_status ne '' then return, qa
    if fa eq 0d0 then begin
      fraction = lo
      return, qa
    endif
    qb = spd_geopack_trace_arc(p, arc*hi, err, context)
    if context.field_status ne '' then return, qb
    fb = spd_geopack_trace_event_value(qb, kind, level, context)
    if context.field_status ne '' then return, qb
    if fb eq 0d0 then begin
      fraction = hi
      return, qb
    endif
    ; Without a sign change between the ends, fall back to bisection.
    smooth = (fa gt 0d0) ne (fb gt 0d0)
  endif
  if ~smooth then begin
    ; Bisection: LO keeps the side where (value > 0) equals POSITIVE.
    repeat begin
      fraction = (lo+hi)*0.5d0
      q = spd_geopack_trace_arc(p, arc*fraction, err, context)
      if context.field_status ne '' then return, q
      value = spd_geopack_trace_event_value(q, kind, level, context)
      if context.field_status ne '' then return, q
      if value eq 0d0 then return, q
      if ((value gt 0d0) eq positive) then lo = fraction else hi = fraction
    endrep until abs(arc)*(hi-lo) le 5d-10
    return, q
  endif
  ; Illinois method on [lo, hi] with values fa, fb of opposite sign.
  radius_event = kind ne 'equator'
  side = 0
  slow = 0
  for iteration = 0L, 199L do begin
    width = hi-lo
    fraction = (lo*fb - hi*fa)/(fb - fa)
    ; Two slow updates in a row, or a trial outside the open bracket: bisect.
    if slow ge 2 || ~finite(fraction) || fraction le lo || fraction ge hi then begin
      fraction = (lo+hi)*0.5d0
      slow = 0
    endif
    q = spd_geopack_trace_arc(p, arc*fraction, err, context)
    if context.field_status ne '' then return, q
    value = spd_geopack_trace_event_value(q, kind, level, context)
    if context.field_status ne '' then return, q
    if value eq 0d0 then return, q
    if (value gt 0d0) eq (fb gt 0d0) then begin
      ; The root is in [lo, fraction]; halve the stale end value if this
      ; side moved twice in a row (the Illinois modification).
      hi = fraction
      fb = value
      if side eq -1 then fa*=0.5d0
      side = -1
    endif else begin
      lo = fraction
      fa = value
      if side eq 1 then fb*=0.5d0
      side = 1
    endelse
    slow = (hi-lo gt 0.5d0*width) ? slow+1 : 0
    if abs(arc)*(hi-lo) le 5d-10 then return, q
    if radius_event && abs(value) le 1d-12 then return, q
  endfor
  return, q
end


;+
; Function:
;     spd_geopack_trace_refined_launch
;
; Purpose:
;     Classify the start of a refined trace. Returns 1 if the trace
;     continues (with SIGN_DIR, RADIAL = r.B, R and the first step DS set),
;     or 0 if it ends at the start: then STATUS holds the reason, or
;     CONTEXT.FIELD_STATUS a field failure. Used by the single-line and the
;     batch refined tracers.
;-
function spd_geopack_trace_refined_launch, p, direction, context, r0, rlim, dsmax, tolerance, $
  bounded, equator, status, sign_dir, radial, r, ds
  compile_opt idl2
  r = sqrt(total(p*p, /double))
  ; Refined traces use the outer stops of standard traces (see
  ; spd_geopack_trace_beyond): the GEOPACK box X <= 20 RE, Y^2+Z^2 <= 1600
  ; RE^2, and X >= -30 RE for TS07, whose tail expansion diverges beyond.
  ; T01, TS04 and TA16 remain smooth beyond their fitted X = -15 RE and are
  ; traced through, as TRACE_08 and GEOPACK 11.2 do.
  status = ''
  if bounded && r gt rlim then status = 'outer_limit'
  if bounded && spd_geopack_trace_beyond(p, context) then status = 'model_limit'
  if status ne '' then return, 0
  ; Classify the start only after the checks that need no field.
  b = spd_geopack_trace_field(p, context)
  if context.field_status ne '' then begin
    ; A start below the shell where the field is undefined (the origin) is inside.
    if r lt r0 && ~equator then begin
      context.field_status = ''
      status = 'inside_target'
    endif
    return, 0
  endif
  bmag = sqrt(total(b*b, /double))
  radial = total(p*b, /double)
  ; Positive ds runs antiparallel to B, so sign_dir*radial < 0 is outward.
  sign_dir = double(direction)
  tangent = abs(radial) le 1d-12*r*bmag
  if equator then begin
    if tangent then begin
      ; Only a radial maximum is the equator; from a minimum or an
      ; inflection, continue in the direction in which r increases.
      plus = spd_geopack_trace_probe(p, 1d0, r, dsmax, tolerance, context)
      minus = spd_geopack_trace_probe(p, -1d0, r, dsmax, tolerance, context)
      if context.field_status ne '' then return, 0
      if plus le r && minus le r then begin
        status = 'equator'
        return, 0
      endif
      sign_dir = (plus ge minus) ? 1d0 : -1d0
      radial = 0d0
    endif else sign_dir = 1d0-2d0*(radial gt 0d0)
  endif else if r le r0+1d-10 then begin
    ; At or inside the target shell, stop only if the trace heads inward or
    ; along the shell; an outward trace (e.g. from a footpoint to its
    ; conjugate) proceeds.
    if sign_dir*radial ge 0d0 || tangent then begin
      status = (abs(r-r0) le 1d-10) ? 'ionosphere' : 'inside_target'
      return, 0
    endif
  endif
  if bounded && r ge rlim then begin
    leaves = sign_dir*radial lt 0d0 && ~tangent
    if tangent then leaves = spd_geopack_trace_probe(p, sign_dir, r, dsmax, tolerance, context) ge rlim
    if context.field_status ne '' then return, 0
    if leaves then begin
      status = 'outer_limit'
      return, 0
    endif
  endif
  ; Bound spatial error along the whole refined path as well as in the last step.
  ds = sign_dir*(0.5d0 < dsmax)
  return, 1
end

;+
; Function:
;     spd_geopack_trace_refined_events
;
; Purpose:
;     Examine one accepted refined step from P to NEXTP (signed arc ARC,
;     r.B = RADIAL at P and NEXT_RADIAL at NEXTP, |P| = R) for the events
;     that end a refined trace: crossing of the target shell R0, of RLIM or
;     of the outer box, and (with /EQUATOR) the radial turning point.
;     Returns 0 if the trace continues (END_R = |NEXTP|), 1 if it ends at
;     the point EVENT with STATUS, and 2 on a field failure (in CONTEXT).
;     Used by the single-line and the batch refined tracers.
;-
function spd_geopack_trace_refined_events, p, nextp, arc, radial, next_radial, r, context, $
  r0, rlim, tolerance, bounded, equator, status, event, end_r
  compile_opt idl2
  status = ''
  ; Split at a radial extremum. Even with both step endpoints on the same
  ; side of a sphere, its first crossing may precede the turning point.
  ends = [1d0]
  ends_at_turn = [0B]
  if radial*next_radial lt 0d0 then begin
    turn = spd_geopack_trace_intersect(p, arc, 0d0, 1d0,'equator', 0d0, radial gt 0d0, tolerance, context, turn_fraction)
    if context.field_status ne '' then return, 2
    ends = [turn_fraction, 1d0]
    ends_at_turn = [1B, 0B]
  endif else if next_radial eq 0d0 then begin
    turn = nextp
    ends_at_turn[0] = 1B
  endif
  start_fraction = 0d0
  start_r = r
  start_beyond = 0b
  for segment = 0L, n_elements(ends)-1L do begin
    end_fraction = ends[segment]
    q = nextp
    if ends_at_turn[segment] then q = turn
    end_r = sqrt(total(q*q, /double))
    ; A rising trace from below the ionosphere can cross its local shell.
    ; An equator trace launched below the shell is free to continue outward.
    inbound = start_r gt r0 && end_r le r0
    ; A start on the shell (within 1e-10 RE) going outward is not a crossing.
    outbound = start_r lt r0-1d-10 && end_r ge r0 && ~equator
    hit = 2d0
    if inbound || outbound then begin
      event = spd_geopack_trace_intersect(p, arc, start_fraction, end_fraction,'ionosphere', r0, inbound, tolerance, context, hit)
      status = 'ionosphere'
    endif
    if bounded && start_r lt rlim && end_r ge rlim then begin
      candidate = spd_geopack_trace_intersect(p, arc, start_fraction, end_fraction,'outer_limit', rlim, 0B, tolerance, context, at_limit)
      if at_limit lt hit then begin
        event = candidate
        hit = at_limit
        status = 'outer_limit'
      endif
    endif
    if bounded && ~start_beyond && spd_geopack_trace_beyond(q, context) then begin
      candidate = spd_geopack_trace_intersect(p, arc, start_fraction, end_fraction,'model_limit', 0d0, 0B, tolerance, context, at_limit)
      if at_limit lt hit then begin
        event = candidate
        hit = at_limit
        status = 'model_limit'
      endif
    endif
    if context.field_status ne '' then return, 2
    if status ne '' then return, 1
    if ends_at_turn[segment] then begin
      if equator then status = 'equator'
      if end_r lt r0 && ~equator then status = 'inside_target'
      if status ne '' then begin
        event = q
        return, 1
      endif
    endif
    start_fraction = end_fraction
    start_r = end_r
    start_beyond = bounded && spd_geopack_trace_beyond(q, context)
  endfor
  return, 0
end

;+
; Function:
;     spd_geopack_trace_refined
;
; Purpose:
;     Refined tracing of one field line: stops at the first event along the
;     chosen field-line branch. The equator used by GEOPACK is the outward
;     radial turning point (r.B=0).
;-
function spd_geopack_trace_refined, p0, direction, context, r0, rlim, dsmax, err, $
  noboundary = noboundary, equator = equator, status = status
  compile_opt idl2
  p = double(p0)
  points = dblarr(10000, 3)
  points[0, *] = p
  bounded = ~keyword_set(noboundary)
  at_equator = keyword_set(equator)
  tolerance = err < 1d-6
  if ~spd_geopack_trace_refined_launch(p, direction, context, r0, rlim, dsmax, tolerance, $
    bounded, at_equator, status, sign_dir, radial, r, ds) then return, points[0:0, *]
  for j = 1L, 9999L do begin
    ; Resolve near-Earth curvature and avoid long trial stages inside the Earth.
    step_bound = dsmax < (0.1d0*r) < (abs(r-r0)+0.02d0)
    ds = sign_dir*(abs(ds) < step_bound)
    nextp = spd_geopack_trace_step(p, ds, step_bound, tolerance, context, accepted_ds = arc)
    next_radial = total(nextp*spd_geopack_trace_field(nextp, context), /double)
    if context.field_status ne '' then return, points[0:j-1L, *]
    outcome = spd_geopack_trace_refined_events(p, nextp, arc, radial, next_radial, r, context, $
      r0, rlim, tolerance, bounded, at_equator, status, event, end_r)
    if outcome eq 2 then return, points[0:j-1L, *]
    if outcome eq 1 then begin
      points[j, *] = event
      return, points[0:j, *]
    endif
    points[j, *] = nextp
    p = nextp
    r = end_r
    radial = next_radial
  endfor
  status = 'point_limit'
  return, points
end

;+
; Batch tracing
; =============
; The routines below trace many field lines side by side ("in lockstep"):
; each Runge-Kutta-Merson stage evaluates the model once for all lines that
; still need it, so the model's array code does the work of many single
; calls. Every line keeps its own step size, retry count, reversal count and
; status, and takes exactly the decisions of the single-line routines above,
; whose arithmetic is repeated element by element; the models give the same
; bits for a point alone or inside an array, so each line ends exactly
; where a single-line trace ends. Rare events (an apparent field null, the
; launch of a refined trace, and the location of a refined event) use the
; single-line routines with that line's own context.
;
; BC (batch context) holds what all lines share (model, internal field,
; frame and IGRF coefficients) and pointers to per-line tilt, PARMOD, T89
; IOPT and dipole axis. CONTEXTS is a list of the single-line contexts.
; STATUS is the per-line field status ('' while the field is valid).
;-

;+
; Function:
;     spd_geopack_trace_bfield
;
; Purpose:
;     Total field ([k,3], nT) at positions PP ([k,3]) of lines ROWS; the
;     batch form of spd_geopack_trace_field. Lines whose STATUS is set are
;     not evaluated (zero field); failures set STATUS of that line.
;-
function spd_geopack_trace_bfield, pp, rows, bc, status
  compile_opt idl2
  k = n_elements(rows)
  field = dblarr(k, 3)
  live = where(status[rows] eq '', nlive)
  if nlive eq 0 then return, field
  ; Invalid positions: a nonfinite component, or the origin.
  px = pp[live, 0]
  py = pp[live, 1]
  pz = pp[live, 2]
  fin = finite(px) and finite(py) and finite(pz)
  ok = bytarr(nlive)
  good = where(fin, ngood)
  if ngood gt 0 then ok[good] = (abs(px[good]) gt 0d0) or (abs(py[good]) gt 0d0) or (abs(pz[good]) gt 0d0)
  bad = where(~ok, nbad)
  if nbad gt 0 then status[rows[live[bad]]] = 'invalid_field'
  use = where(ok, m)
  if m eq 0 then return, field
  sel = live[use]
  lines = rows[sel]
  x = px[use]
  y = py[use]
  z = pz[use]
  ; Internal field.
  internal = dblarr(m, 3)
  if bc.inigrf then begin
    b = spd_geopack_igrf_cartesian(transpose([[x], [y], [z]]), bc.to_geo, bc.g, bc.h)
    internal = transpose(reform(b, 3, m))
  endif else begin
    axis = (*bc.axis)[lines, *]
    r2 = (0d0 + x*x) + y*y
    r2 = r2 + z*z
    axial = (0d0 + x*axis[*, 0]) + y*axis[*, 1]
    axial = axial + z*axis[*, 2]
    factor = bc.moment/r2^2.5d0
    internal[*, 0] = factor*(r2*axis[*, 0] - 3d0*axial*x)
    internal[*, 1] = factor*(r2*axis[*, 1] - 3d0*axial*y)
    internal[*, 2] = factor*(r2*axis[*, 2] - 3d0*axial*z)
  endelse
  ; External field: one array call (per-line tilt and parameters, or the
  ; shared ones); a single line is passed as scalars, as in the
  ; single-line tracer.
  ex = 0d0
  ey = 0d0
  ez = 0d0
  if bc.model ne 'NONE' then begin
    if m eq 1 then begin
      xs = x[0] & ys = y[0] & zs = z[0]
    endif else begin
      xs = x & ys = y & zs = z
    endelse
    ps = bc.ps_shared ? bc.ps1 : ((m eq 1) ? (*bc.ps)[lines[0]] : (*bc.ps)[lines])
    if bc.par_shared then par = bc.par1 else $
      par = (m eq 1) ? reform((*bc.par)[lines[0], *], 10) : (*bc.par)[lines, *]
    case bc.model of
      'T89': begin
        kp = bc.kp_shared ? bc.kp1 : ((m eq 1) ? (*bc.kp)[lines[0]] : (*bc.kp)[lines])
        spd_geopack_t89_field, kp, xs, ys, zs, ex, ey, ez, ps = ps
      end
      'T96': spd_geopack_t96_field, par, xs, ys, zs, ex, ey, ez, ps = ps
      'T01': begin
        if bc.storm then spd_geopack_t01s_field, par, xs, ys, zs, ex, ey, ez, ps = ps $
          else spd_geopack_t01_field, par, xs, ys, zs, ex, ey, ez, ps = ps
      end
      'TS04': spd_geopack_ts04_field, par, xs, ys, zs, ex, ey, ez, ps = ps, options = bc.options
      'TA15B': spd_geopack_ta15_field, 'B', par, ps, xs, ys, zs, ex, ey, ez
      'TA15N': spd_geopack_ta15_field, 'N', par, ps, xs, ys, zs, ex, ey, ez
      else: begin
        ; TS07 and TA16 evaluate one point at a time.
        ex = dblarr(m)
        ey = dblarr(m)
        ez = dblarr(m)
        for i = 0L, m-1L do begin
          pi1 = bc.ps_shared ? bc.ps1 : (*bc.ps)[lines[i]]
          pa1 = bc.par_shared ? bc.par1 : reform((*bc.par)[lines[i], *], 10)
          if bc.model eq 'TS07' then spd_geopack_ts07_field, bc.options, pa1, pi1, x[i], y[i], z[i], fx, fy, fz $
            else spd_geopack_ta16_field, bc.ta16version, pa1, pi1, x[i], y[i], z[i], fx, fy, fz
          ex[i] = fx
          ey[i] = fy
          ez[i] = fz
        endfor
      end
    endcase
  endif
  total_field = dblarr(m, 3)
  total_field[*, 0] = internal[*, 0] + ex
  total_field[*, 1] = internal[*, 1] + ey
  total_field[*, 2] = internal[*, 2] + ez
  ; Nonfinite field: invalid; a zero field: null.
  bx = total_field[*, 0]
  by = total_field[*, 1]
  bz = total_field[*, 2]
  fin = finite(bx) and finite(by) and finite(bz)
  bad = where(~fin, nbad)
  if nbad gt 0 then begin
    status[lines[bad]] = 'invalid_field'
    total_field[bad, *] = 0d0
  endif
  good = where(fin, ngood)
  if ngood gt 0 then begin
    zero = where((abs(bx[good]) eq 0d0) and (abs(by[good]) eq 0d0) and (abs(bz[good]) eq 0d0), nzero)
    if nzero gt 0 then status[lines[good[zero]]] = 'null_field'
  endif
  field[sel, *] = total_field
  return, field
end

;+
; Function:
;     spd_geopack_trace_brhs
;
; Purpose:
;     Batch form of spd_geopack_trace_rhs: unit field direction times
;     SCALE ([k]) at positions PP ([k,3]) of lines ROWS.
;-
function spd_geopack_trace_brhs, pp, scale, rows, bc, status
  compile_opt idl2
  b = spd_geopack_trace_bfield(pp, rows, bc, status)
  k = n_elements(rows)
  out = dblarr(k, 3)
  live = where(status[rows] eq '', nlive)
  if nlive eq 0 then return, out
  bx = b[live, 0]
  by = b[live, 1]
  bz = b[live, 2]
  magnitude = sqrt(((0d0 + bx*bx) + by*by) + bz*bz)
  rescale = where(~finite(magnitude) or (magnitude eq 0d0), nrescale)
  for i = 0L, nrescale-1L do begin
    ; Normalize a finite nonzero vector even if squaring it over/underflows.
    v = reform(b[live[rescale[i]], *], 3)
    v/=max(abs(v))
    bx[rescale[i]] = v[0]
    by[rescale[i]] = v[1]
    bz[rescale[i]] = v[2]
    magnitude[rescale[i]] = sqrt(total(v*v, /double))
  endfor
  factor = scale[live]/magnitude
  out[live, 0] = bx*factor
  out[live, 1] = by*factor
  out[live, 2] = bz*factor
  return, out
end

;+
; Function:
;     spd_geopack_trace_bstep
;
; Purpose:
;     Batch form of spd_geopack_trace_step: one accepted Runge-Kutta-Merson
;     step for each line ROWS from PIN ([k,3]). DS ([k]) is updated as in
;     the single-line routine (retries, clipping to DSMAX, growth);
;     ACCEPTED returns the accepted signed step. A line whose field fails
;     keeps its position and has STATUS set.
;-
function spd_geopack_trace_bstep, pin, ds, dsmax, err, rows, bc, contexts, status, accepted = accepted
  compile_opt idl2
  k = n_elements(rows)
  result = pin
  accepted = dblarr(k)
  limit = (n_elements(dsmax) eq 1) ? replicate(dsmax[0], k) : dsmax
  retry = lonarr(k)
  pending = lindgen(k)
  npending = k
  while npending gt 0 do begin
    lines = rows[pending]
    p = pin[pending, *]
    d = ds[pending]
    scale = -d/3d0
    r1 = spd_geopack_trace_brhs(p, scale, lines, bc, status)
    ; A failure at the current point ends that line's trace.
    go = where(status[lines] eq '', ngo)
    if ngo eq 0 then break
    sub = pending[go]
    lines = rows[sub]
    p = pin[sub, *]
    d = ds[sub]
    scale = scale[go]
    r1 = r1[go, *]
    r2 = spd_geopack_trace_brhs(p+r1, scale, lines, bc, status)
    ; Nearly antiparallel first stages: examine a possible null (rare).
    dot = ((0d0 + r1[*, 0]*r2[*, 0]) + r1[*, 1]*r2[*, 1]) + r1[*, 2]*r2[*, 2]
    near = where(dot lt -(1d0-1d-12)*scale^2, nnear)
    for i = 0L, nnear-1L do begin
      line = lines[near[i]]
      context = contexts[line]
      context.field_status = status[line]
      spd_geopack_trace_check_null, reform(p[near[i], *], 3), reform(p[near[i], *]+r1[near[i], *], 3), context
      status[line] = context.field_status
    endfor
    r3 = spd_geopack_trace_brhs(p+0.5d0*(r1+r2), scale, lines, bc, status)
    r4 = spd_geopack_trace_brhs(p+0.375d0*(r1+3d0*r3), scale, lines, bc, status)
    r5 = spd_geopack_trace_brhs(p+1.5d0*(r1-3d0*r3+4d0*r4), scale, lines, bc, status)
    next = [-1L]
    failed = where(status[lines] ne '', nfailed, complement = fine, ncomplement = nfine)
    for i = 0L, nfailed-1L do begin
      ; A trial stage that reaches a point where the field is undefined only
      ; means that the step is too long: retry shorter (see the single-line
      ; routine). An unresolved null and a persistent failure are final.
      f = failed[i]
      line = lines[f]
      if retry[sub[f]] eq 100L || status[line] eq 'unresolved_field' then continue
      status[line] = ''
      dd = ds[sub[f]]
      ds[sub[f]] = (abs(dd) gt limit[sub[f]]) ? (2d0*(dd ge 0d0)-1d0)*limit[sub[f]] : 0.5d0*dd
      next = [next, sub[f]]
    endfor
    if nfine gt 0 then begin
      ; Error estimate of the Merson step, then the same decisions as the
      ; single-line routine, made for all lines at once.
      a1 = r1[fine, *]
      a3 = r3[fine, *]
      a4 = r4[fine, *]
      a5 = r5[fine, *]
      e3 = abs(a1-4.5d0*a3+4d0*a4-0.5d0*a5)
      error = ((0d0 + e3[*, 0]) + e3[*, 1]) + e3[*, 2]
      idx = sub[fine]
      dd = ds[idx]
      lim = limit[idx]
      ; Too large an error: halve the step and retry.
      big = error gt err
      w = where(big, nw)
      if nw gt 0 then begin
        ds[idx[w]] = dd[w]*0.5d0
        next = [next, idx[w]]
      endif
      ; A step longer than DSMAX: clip it and retry.
      clip = ~big and (abs(dd) gt lim)
      w = where(clip, nw)
      if nw gt 0 then begin
        ds[idx[w]] = (2d0*(dd[w] ge 0d0)-1d0)*lim[w]
        next = [next, idx[w]]
      endif
      ok = where(~big and ~clip, nok)
      if nok gt 0 then begin
        start = p[fine[ok], *]
        res = start+0.5d0*(a1[ok, *]+4d0*a4[ok, *]+a5[ok, *])
        accepted[idx[ok]] = dd[ok]
        ; A step too short to change the position in double precision.
        stuck = (res[*, 0] eq start[*, 0]) and (res[*, 1] eq start[*, 1]) and (res[*, 2] eq start[*, 2])
        w = where(stuck, nw, complement = moved, ncomplement = nmoved)
        if nw gt 0 then status[lines[fine[ok[w]]]] = 'no_progress'
        if nmoved gt 0 then begin
          result[idx[ok[moved]], *] = res[moved, *]
          ; Step growth tests of GEOPACK STEP (|ds| < 1.33) and STEP_08
          ; (signed ds < dsmax/1.5).
          dm = dd[ok[moved]]
          grow = bc.v08 ? (dm lt lim[ok[moved]]/1.5d0) : (abs(dm) lt 1.33d0)
          w = where((error[ok[moved]] lt 0.04d0*err) and grow, nw)
          if nw gt 0 then ds[idx[ok[moved[w]]]] = dm[w]*1.5d0
        endif
      endif
    endif
    npending = n_elements(next)-1L
    if npending gt 0 then begin
      pending = next[1:*]
      retry[pending] += 1L
      if max(retry[pending]) gt 100L then $
        message,'Field line integration failed to converge after 100 step reductions.'
    endif
  endwhile
  return, result
end

;+
; Function:
;     spd_geopack_trace_bbeyond
;
; Purpose:
;     Batch form of spd_geopack_trace_beyond for positions PP ([k,3]).
;-
function spd_geopack_trace_bbeyond, pp, bc
  compile_opt idl2
  out = (pp[*, 0] gt 20d0) or ((pp[*, 1]*pp[*, 1])+(pp[*, 2]*pp[*, 2]) gt 1600d0)
  if bc.model eq 'TS07' then out = out or (pp[*, 0] lt -30d0)
  return, out
end

;+
; Function:
;     spd_geopack_trace_batch
;
; Purpose:
;     Trace many field lines side by side, standard (GEOPACK TRACE and
;     TRACE_08) or refined. P0 is [n,3], DIRECTION [n]. Returns the end
;     points [n,3]; STATUS returns the stopping reason of each line and
;     FIELD_STATUS its field failure ('' if none; with a failure the end
;     point is meaningless and the caller reports NaN). The decisions are
;     those of spd_geopack_trace_engine for one line (see Batch tracing).
;-
function spd_geopack_trace_batch, p0, direction, bc, contexts, r0, rlim, dsmax, err, $
  noboundary = noboundary, refine = refine, equator = equator, status = reason, $
  field_status = status
  compile_opt idl2
  n = (size(p0, /dimensions))[0]
  p = double(p0)
  ; Field status per line ('' while valid) and stopping reason per line.
  status = strarr(n)
  reason = strarr(n)
  bounded = ~keyword_set(noboundary)
  rows = lindgen(n)
  r = sqrt(((0d0 + p[*, 0]*p[*, 0]) + p[*, 1]*p[*, 1]) + p[*, 2]*p[*, 2])

  if keyword_set(refine) then begin
    ; ---- Refined: classify each start with the single-line launch routine.
    at_equator = keyword_set(equator)
    tolerance = err < 1d-6
    sign_dir = dblarr(n)
    radial = dblarr(n)
    ds = dblarr(n)
    active = bytarr(n)
    for i = 0L, n-1L do begin
      context = contexts[i]
      go = spd_geopack_trace_refined_launch(reform(p[i, *], 3), direction[i], context, r0, rlim, $
        dsmax, tolerance, bounded, at_equator, why, sd, rad, ri, di)
      status[i] = context.field_status
      reason[i] = why
      if go then begin
        active[i] = 1b
        sign_dir[i] = sd
        radial[i] = rad
        r[i] = ri
        ds[i] = di
      endif
    endfor
    for j = 1L, 9999L do begin
      live = where(active, nlive)
      if nlive eq 0 then break
      ; Resolve near-Earth curvature and avoid long trial stages inside the Earth.
      rl = r[live]
      bound = (dsmax < (0.1d0*rl)) < (abs(rl-r0)+0.02d0)
      dl = sign_dir[live]*(abs(ds[live]) < bound)
      pl = p[live, *]
      nextp = spd_geopack_trace_bstep(pl, dl, bound, tolerance, live, bc, contexts, status, accepted = arc)
      ds[live] = dl
      b = spd_geopack_trace_bfield(nextp, live, bc, status)
      next_radial = ((0d0 + nextp[*, 0]*b[*, 0]) + nextp[*, 1]*b[*, 1]) + nextp[*, 2]*b[*, 2]
      end_r = sqrt(((0d0 + nextp[*, 0]*nextp[*, 0]) + nextp[*, 1]*nextp[*, 1]) + nextp[*, 2]*nextp[*, 2])
      ; Lines whose step crosses nothing continue without the event routine.
      rad = radial[live]
      check = byte((rad*next_radial lt 0d0) or (next_radial eq 0d0) or $
        ((rl gt r0) and (end_r le r0)))
      if ~at_equator then check = check or ((rl lt r0-1d-10) and (end_r ge r0))
      if bounded then check = check or ((rl lt rlim) and (end_r ge rlim)) or spd_geopack_trace_bbeyond(nextp, bc)
      ; Field failure: the trace ends (the caller reports it).
      failed = status[live] ne ''
      w = where(failed, nw)
      if nw gt 0 then active[live[w]] = 0b
      ; Lines with a possible event: the single-line event routine.
      w = where(check and ~failed, nw)
      for q = 0L, nw-1L do begin
        i = w[q]
        line = live[i]
        context = contexts[line]
        outcome = spd_geopack_trace_refined_events(reform(pl[i, *], 3), reform(nextp[i, *], 3), arc[i], $
          rad[i], next_radial[i], rl[i], context, r0, rlim, tolerance, bounded, at_equator, why, event, er)
        status[line] = context.field_status
        if outcome ne 0 then begin
          active[line] = 0b
          if outcome eq 1 then begin
            reason[line] = why
            p[line, *] = event
          endif
          check[i] = 2b
          continue
        endif
        end_r[i] = er
        check[i] = 0b
      endfor
      ; All other lines advance to the end of their step.
      w = where(~failed and (check eq 0b), nw)
      if nw gt 0 then begin
        p[live[w], *] = nextp[w, *]
        r[live[w]] = end_r[w]
        radial[live[w]] = next_radial[w]
      endif
    endfor
    left = where(active, nleft)
    if nleft gt 0 then reason[left] = 'point_limit'
    return, p
  endif

  ; ---- Standard: GEOPACK TRACE / TRACE_08 for every line.
  ds = 0.5d0*direction
  nrev = lonarr(n)
  ; Launch checks that need no field come first.
  if bounded then begin
    outer = where(r gt rlim, nouter)
    if nouter gt 0 then reason[outer] = 'outer_limit'
    box = where((reason eq '') and spd_geopack_trace_bbeyond(p, bc), nbox)
    if nbox gt 0 then reason[box] = 'model_limit'
  endif
  live = where(reason eq '', nlive)
  active = bytarr(n)
  rr = dblarr(n)
  if nlive gt 0 then begin
    b = spd_geopack_trace_bfield(p[live, *], live, bc, status)
    radial = ((0d0 + p[live, 0]*b[*, 0]) + p[live, 1]*b[*, 1]) + p[live, 2]*b[*, 2]
    for i = 0L, nlive-1L do begin
      line = live[i]
      if status[line] ne '' then begin
        ; A start below R0 where the field is undefined (the origin) is inside.
        if r[line] lt r0 then begin
          status[line] = ''
          reason[line] = 'inside_target'
        endif
        continue
      endif
      ; GEOPACK sets the previous radius RR = R + AD with AD = -0.01 for an
      ; outward first step and +0.01 otherwise; below R0 only an inward
      ; start stops at once.
      ad = 0.01d0
      if radial[i]*direction[line] lt 0d0 then ad = -ad
      if r[line] lt r0 && ad gt 0d0 then begin
        reason[line] = 'inside_target'
        continue
      endif
      rr[line] = r[line]+ad
      reason[line] = 'point_limit'
      active[line] = 1b
    endfor
  endif
  previous = p
  for j = 0L, 9999L do begin
    live = where(active, nlive)
    if nlive eq 0 then break
    pl = p[live, *]
    rl = sqrt(((0d0 + pl[*, 0]*pl[*, 0]) + pl[*, 1]*pl[*, 1]) + pl[*, 2]*pl[*, 2])
    stop = bytarr(nlive)
    if bounded then begin
      outer = where(rl gt rlim, nouter)
      if nouter gt 0 then begin
        reason[live[outer]] = 'outer_limit'
        stop[outer] = 1b
      endif
      box = where(~stop and spd_geopack_trace_bbeyond(pl, bc), nbox)
      if nbox gt 0 then begin
        reason[live[box]] = 'model_limit'
        stop[box] = 1b
      endif
    endif
    rrl = rr[live]
    inner = where(~stop and (rl lt r0) and (rrl gt rl), ninner)
    for i = 0L, ninner-1L do begin
      ; Interpolate the footpoint at R0 between the last two samples.
      q = inner[i]
      line = live[q]
      fraction = (r0-rl[q])/(rrl[q]-rl[q])
      here = reform(p[line, *], 3)
      p[line, *] = here-(here-reform(previous[line, *], 3))*fraction
      reason[line] = 'inner_boundary'
      stop[q] = 1b
    endfor
    halt = where(stop, nhalt)
    if nhalt gt 0 then active[live[halt]] = 0b
    go = where(~stop, ngo)
    if ngo eq 0 then continue
    live = live[go]
    rl = rl[go]
    rrl = rrl[go]
    pl = pl[go, *]
    dirl = direction[live]
    dl = ds[live]
    ; GEOPACK-2005 TRACE resets the trial step to 1 RE inward between 3 and 5 RE.
    if ~bc.v08 then begin
      reset = where((rl lt rrl) and (rl le 5d0) and (rl ge 3d0), nreset)
      if nreset gt 0 then dl[reset] = dirl[reset]
    endif
    near = where((rl lt rrl) and (rl lt 3d0), nnear)
    if nnear gt 0 then begin
      fc = replicate(0.2d0, nnear)
      close = where(rl[near]-r0 lt 0.05d0, nclose)
      if nclose gt 0 then fc[close] = 0.05d0
      dl[near] = dirl[near]*fc*(rl[near]-r0+0.2d0)
    endif
    previous[live, *] = pl
    drp = rl-rrl
    rr[live] = rl
    nextp = spd_geopack_trace_bstep(pl, dl, dsmax, err, live, bc, contexts, status)
    ds[live] = dl
    nr = sqrt(((0d0 + nextp[*, 0]*nextp[*, 0]) + nextp[*, 1]*nextp[*, 1]) + nextp[*, 2]*nextp[*, 2])
    ; Field failure: the trace ends (the caller reports it).
    failed = status[live] ne ''
    w = where(failed, nw)
    if nw gt 0 then active[live[w]] = 0b
    w = where(~failed, nw)
    if nw gt 0 then begin
      ; Count radial reversals, advance, and (TRACE_08 only) stop after
      ; more than four reversals.
      line = live[w]
      turned = where(drp[w]*(nr[w]-rl[w]) lt 0d0, nturn)
      if nturn gt 0 then nrev[line[turned]] += 1L
      p[line, *] = nextp[w, *]
      if bc.v08 then begin
        over = where(nrev[line] gt 4, nover)
        if nover gt 0 then begin
          reason[line[over]] = 'reversal_limit'
          active[line[over]] = 0b
        endif
      endif
    endif
  endfor
  left = where(active, nleft)
  if nleft gt 0 && ~bc.quiet then for i = 0L, nleft-1L do $
    message, /informational,'Trace stopped at 10000 field line points.'
  ; The point budget of the single-line routine: lines still running after
  ; 10000 accepted steps end with status point_limit.
  return, p
end

;+
; Function:
;     spd_geopack_trace_engine
;
; Purpose:
;     Trace one field line. Standard traces follow GEOPACK TRACE (2005
;     family) and TRACE_08 (2008 family), including their sampling, inner
;     boundary interpolation and outer limits. Refined traces are passed to
;     spd_geopack_trace_refined.
;
; References:
;     TRACE and TRACE_08 of GEOPACK (Geopack-2008_dp.for), N. A. Tsyganenko.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-11 17:52:53 -0800 (Fri, 11 Dec 2026) $
; $LastChangedRevision: 35087 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_trace_engine.pro $
;-

function spd_geopack_trace_engine, p0, direction, context, r0, rlim, dsmax, err, $
  noboundary = noboundary, refine = refine, equator = equator, status = status
  compile_opt idl2
  if keyword_set(refine) then return, spd_geopack_trace_refined(p0, direction, context, r0, rlim, dsmax, err, $
    noboundary = noboundary, equator = equator, status = status)
  points = dblarr(10001, 3)
  p = double(p0)
  ds = 0.5d0*direction
  nrev = 0L
  points[0, *] = p
  r = sqrt(total(p*p, /double))
  status = ''
  ; Launch checks that need no field come first, so that a start the trace
  ; would reject at once never evaluates a model outside its domain.
  if ~keyword_set(noboundary) then begin
    if r gt rlim then status = 'outer_limit' $
    else if spd_geopack_trace_beyond(p, context) then status = 'model_limit'
  endif
  if status eq '' then begin
    b = spd_geopack_trace_field(p, context)
    if context.field_status ne '' then begin
      ; A start below R0 where the field is undefined (the origin) is inside.
      if r lt r0 then begin
        context.field_status = ''
        status = 'inside_target'
      endif
      return, points[0:0, *]
    endif
    radial = total(p*b, /double)
    ; GEOPACK sets the previous radius RR = R + AD with AD = -0.01 for an
    ; outward first step (DIR*(r.B) < 0) and +0.01 otherwise.
    ad = 0.01d0
    if radial*direction lt 0d0 then ad = -ad
    ; Below R0, stop only if the trace heads inward (as TRACE_08, which
    ; interpolates at once when RR > R). An outward start, such as a
    ; footpoint interpolated slightly inside R0, traces to the conjugate end.
    if r lt r0 && ad gt 0d0 then begin
      status = 'inside_target'
      return, points[0:0, *]
    endif
    rr = r+ad
    previous = p
    status = 'point_limit'
    for j = 0L, 9999L do begin
      points[j, *] = p
      r = sqrt(total(p*p, /double))
      if ~keyword_set(noboundary) then begin
        if r gt rlim then begin
          status = 'outer_limit'
          break
        endif
        if spd_geopack_trace_beyond(p, context) then begin
          status = 'model_limit'
          break
        endif
      endif
      if r lt r0 && rr gt r then begin
        status = 'inner_boundary'
        fraction = (r0-r)/(rr-r)
        p-=(p-previous)*fraction
        if context.v08 then points[j, *] = p
        break
      endif
      ; GEOPACK-2005 TRACE resets the trial step to 1 RE inward between 3 and 5 RE.
      if ~context.v08 && (r lt rr) && (r le 5d0) && (r ge 3d0) then ds = direction
      if r lt rr && r lt 3d0 then begin
        fc = 0.2d0
        if r-r0 lt 0.05d0 then fc = 0.05d0
        ds = direction*fc*(r-r0+0.2d0)
      endif
      previous = p
      drp = r-rr
      rr = r
      nextp = spd_geopack_trace_step(p, ds, dsmax, err, context)
      if context.field_status ne '' then return, points[0:j, *]
      if drp*(sqrt(total(nextp*nextp, /double))-r) lt 0d0 then nrev+=1L
      p = nextp
      ; Only TRACE_08 (current Geopack-2008_dp.for) stops after more than
      ; four radial reversals; GEOPACK-2005 TRACE has no such test.
      if context.v08 && nrev gt 4 then begin
        status = 'reversal_limit'
        points[j, *] = p
        break
      endif
    endfor
  endif else j = 0L
  j = j < 9999L
  if status eq 'point_limit' && ~context.quiet then message, /informational,'Trace stopped at 10000 field line points.'
  if ~context.v08 then begin
    ; GEOPACK-2005 keeps the last sample inside R0 and appends the
    ; interpolated footpoint after it.
    points[j+1L, *] = p
    return, points[0:j+1L, *]
  endif
  points[j, *] = p
  return, points[0:j, *]
end
